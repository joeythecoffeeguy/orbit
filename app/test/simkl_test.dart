import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/media/simkl.dart';

typedef _Sent = ({
  String method,
  Uri url,
  String? bearer,
  String? body,
  Map<String, String>? form,
});

class _FakeSimkl {
  final sent = <_Sent>[];
  bool approved = false;
  int tokens = 0;
  bool rejectFirstToken = false;
  String activity = '2026-12-01T00:00:00Z';

  Future<SimklReply> call(
    String method,
    Uri url, {
    String? bearer,
    String? body,
    Map<String, String>? form,
  }) async {
    sent.add(
        (method: method, url: url, bearer: bearer, body: body, form: form));
    SimklReply ok(Object json) => (status: 200, body: jsonEncode(json));
    switch (url.path) {
      case '/oauth2/device':
        if (form!['client_id'] != 'good') {
          return (status: 401, body: '{"error":"invalid_client"}');
        }
        return ok({
          'device_code': 'dev',
          'user_code': 'BDWP-HQPK',
          'verification_uri': 'https://simkl.com/pin',
          'verification_uri_complete': 'https://simkl.com/pin?user_code=BDWP',
          'expires_in': 900,
          'interval': 5,
        });
      case '/oauth2/token':
        if (form!['grant_type'] != 'refresh_token' && !approved) {
          return (status: 400, body: '{"error":"authorization_pending"}');
        }
        tokens++;
        return ok({
          'access_token': 'at$tokens',
          'refresh_token': 'rt',
          'expires_in': 604800,
        });
      case '/sync/activities':
        if (rejectFirstToken && bearer == 'at1') {
          return (status: 401, body: '{}');
        }
        return ok({'all': activity});
      case '/sync/all-items/movies':
        return ok({
          'movies': [
            {
              'status': 'completed',
              'last_watched_at': '2026-11-30T10:00:00Z',
              'movie': {
                'ids': {'simkl': 1, 'tmdb': '603'},
              },
            },
            {
              'status': 'plantowatch',
              'movie': {
                'ids': {'tmdb': '604'},
              },
            },
          ],
        });
      case '/sync/all-items/shows':
        return ok({
          'shows': [
            {
              'status': 'watching',
              'show': {
                'ids': {'tmdb': '1396'},
              },
              'seasons': [
                {
                  'number': 1,
                  'episodes': [
                    {'number': 2, 'watched_at': '2026-11-29T10:00:00Z'},
                    {
                      'number': 9,
                      'tmdb': {'season': 2, 'episode': 1},
                    },
                  ],
                },
              ],
            },
            {
              'show': {
                'ids': {'simkl': 5},
              },
              'seasons': [],
            },
          ],
        });
      case '/sync/all-items/anime':
        return (status: 200, body: 'null');
      default:
        return ok({
          'not_found': {'movies': [], 'shows': [], 'episodes': []},
        });
    }
  }
}

void main() {
  late OrbitDatabase db;
  late _FakeSimkl server;
  var now = DateTime.utc(2026, 12, 23, 12);

  setUp(() {
    db = OrbitDatabase.memory();
    server = _FakeSimkl();
    now = DateTime.utc(2026, 12, 23, 12);
  });
  tearDown(() => db.close());

  SimklSync sync() => SimklSync(db: db, send: server.call, now: () => now);

  Future<SimklSync> connected() async {
    final simkl = sync();
    final code = await simkl.start('good');
    server.approved = true;
    expect(await simkl.check(code), isTrue);
    return simkl;
  }

  test('history bodies use TMDB ids and TMDB numbering', () {
    final body = simklHistoryBody([
      (key: 'movie:603', watched: true, at: 0),
      (key: 'tv:1396:s1e2', watched: true, at: 1000),
      (key: 'tv:1396:s1e3', watched: true, at: 2000),
      (key: 'media:5:9', watched: true, at: 0),
    ]);
    expect(body['movies'], [
      {
        'ids': {'tmdb': '603'},
        'watched_at': '1970-01-01T00:00:00.000Z',
      },
    ]);
    final show = (body['shows']! as List).single as Map;
    expect(show['ids'], {'tmdb': '1396'});
    expect(show['use_tmdb_seasons'], isTrue);
    final season = (show['seasons'] as List).single as Map;
    expect(season['number'], 1);
    expect([for (final e in season['episodes'] as List) e['number']], [2, 3]);
    expect(simklHistoryBody(const []), isEmpty);
  });

  test('sign-in waits for the code, then stays signed in', () async {
    final simkl = sync();
    await expectLater(simkl.start('bad'), throwsA(isA<SimklException>()));

    final code = await simkl.start('good');
    expect(code.userCode, 'BDWP-HQPK');
    expect(code.page.host, 'simkl.com');
    expect(server.sent.last.form!['scope'], 'media:read media:write');
    expect(server.sent.last.url.queryParameters['app-name'], 'orbit-media');

    expect(await simkl.check(code), isFalse);
    expect(simkl.connected, isFalse);
    server.approved = true;
    expect(await simkl.check(code), isTrue);

    final later = sync();
    await later.load();
    expect(later.connected, isTrue);
    expect(later.hasClientId, isTrue);
  });

  test('waiting for a code survives dropped connections', () async {
    var time = DateTime.utc(2026);
    final pauses = <Duration>[];
    Future<void> wait(Duration pause) async {
      pauses.add(pause);
      time = time.add(pause);
    }

    // Pending, then the phone drops the connection, then told to slow
    // down, then approved.
    final answers = <Object>[
      false,
      const FormatException('socket closed'),
      const SimklException('slow_down'),
      true,
    ];
    var asked = 0;
    Future<bool> check() async {
      final answer = answers[asked++];
      if (answer is bool) return answer;
      throw answer;
    }

    expect(
      await waitForSignIn(
        check: check,
        interval: const Duration(seconds: 5),
        expiresIn: const Duration(minutes: 15),
        now: () => time,
        wait: wait,
      ),
      isTrue,
    );
    expect(asked, 4);
    expect([for (final p in pauses) p.inSeconds], [5, 5, 5, 10]);

    // A dead code ends the wait at once.
    await expectLater(
      waitForSignIn(
        check: () async =>
            throw const SimklException('expired_token', terminal: true),
        interval: const Duration(seconds: 5),
        expiresIn: const Duration(minutes: 15),
        now: () => time,
        wait: wait,
      ),
      throwsA(isA<SimklException>()),
    );

    // Never approved: gives up when the code runs out.
    var polls = 0;
    expect(
      await waitForSignIn(
        check: () async {
          polls++;
          return false;
        },
        interval: const Duration(seconds: 5),
        expiresIn: const Duration(seconds: 20),
        now: () => time,
        wait: wait,
      ),
      isFalse,
    );
    expect(polls, 4);

    // Leaving the screen stops the checks.
    expect(
      await waitForSignIn(
        check: () async => fail('checked after leaving'),
        interval: const Duration(seconds: 5),
        expiresIn: const Duration(minutes: 15),
        cancelled: () => true,
        now: () => time,
        wait: wait,
      ),
      isFalse,
    );
  });

  test('marks are queued, sent once, and kept when Simkl is down', () async {
    final simkl = await connected();
    await simkl.queue('movie:603', watched: true);
    await simkl.queue('tv:1396:s1e2', watched: false);
    await simkl.queue('movie:603', watched: false);
    await simkl.queue('movie:11', watched: true);
    expect(simkl.waiting, 3);

    final down = SimklSync(
      db: db,
      send: (method, url, {bearer, body, form}) async =>
          (status: 503, body: ''),
      now: () => now,
    );
    await expectLater(down.push(), throwsA(isA<SimklException>()));
    expect(down.waiting, 3);

    server.sent.clear();
    await simkl.push();
    expect(simkl.waiting, 0);
    final paths = [for (final s in server.sent) s.url.path];
    expect(paths, ['/sync/history', '/sync/history/remove']);
    expect(server.sent.first.bearer, 'at1');
    final removed = jsonDecode(server.sent.last.body!) as Map;
    expect((removed['movies'] as List).single, {
      'ids': {'tmdb': '603'},
    });
    await simkl.push();
    expect(server.sent, hasLength(2));
  });

  test('nothing is queued or read while signed out', () async {
    final simkl = sync();
    await simkl.queue('movie:603', watched: true);
    expect(simkl.waiting, 0);
    expect(await simkl.pull(), isEmpty);
    expect(server.sent, isEmpty);
  });

  test('pull reads watched items once per change at Simkl', () async {
    final simkl = await connected();
    final first = await simkl.pull();
    expect(first.keys.toSet(), {'movie:603', 'tv:1396:s1e2', 'tv:1396:s2e1'});
    expect(
      first['movie:603'],
      DateTime.utc(2026, 11, 30, 10).millisecondsSinceEpoch,
    );
    final full = server.sent
        .firstWhere((s) => s.url.path == '/sync/all-items/shows')
        .url
        .queryParameters;
    expect(full['extended'], 'full_seasons_tmdb,ids_only');
    expect(full.containsKey('date_from'), isFalse);

    server.sent.clear();
    expect(await simkl.pull(), isEmpty);
    expect([for (final s in server.sent) s.url.path], ['/sync/activities']);

    server.activity = '2026-12-20T00:00:00Z';
    await simkl.pull();
    final delta = server.sent
        .firstWhere((s) => s.url.path == '/sync/all-items/movies')
        .url
        .queryParameters;
    expect(delta['date_from'], '2026-12-01T00:00:00Z');
  });

  test('an old or refused token is renewed', () async {
    final simkl = await connected();
    now = now.add(const Duration(days: 8));
    await simkl.pull();
    expect(server.tokens, 2);
    expect(
      server.sent.firstWhere((s) => s.url.path == '/sync/activities').bearer,
      'at2',
    );

    final other = _FakeSimkl()..rejectFirstToken = true;
    final db2 = OrbitDatabase.memory();
    addTearDown(db2.close);
    final refused = SimklSync(db: db2, send: other.call, now: () => now);
    final code = await refused.start('good');
    other.approved = true;
    await refused.check(code);
    expect(await refused.pull(), isNotEmpty);
    expect(other.tokens, 2);
  });

  test('signing out forgets the account and the queue', () async {
    final simkl = await connected();
    await simkl.queue('movie:603', watched: true);
    await simkl.signOut();
    expect(simkl.connected, isFalse);
    expect(simkl.waiting, 0);
    final later = sync();
    await later.load();
    expect(later.connected, isFalse);
  });
}
