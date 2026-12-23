import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/media/simkl.dart';
import 'package:orbit/media/trakt.dart';

typedef _Sent = ({
  String method,
  Uri url,
  Map<String, String> headers,
  Map<String, dynamic> body,
});

class _FakeTrakt {
  final sent = <_Sent>[];
  int pollStatus = 400;
  int tokens = 0;
  String moviesWatchedAt = '2026-12-01T00:00:00.000Z';

  Future<SimklReply> call(
    String method,
    Uri url, {
    required Map<String, String> headers,
    String? body,
  }) async {
    final json = body == null
        ? const <String, dynamic>{}
        : jsonDecode(body) as Map<String, dynamic>;
    sent.add((method: method, url: url, headers: headers, body: json));
    SimklReply ok(Object answer) => (status: 200, body: jsonEncode(answer));
    Map<String, Object> token() => {
          'access_token': 'at${++tokens}',
          'refresh_token': 'rt$tokens',
          'expires_in': 604800,
        };
    switch ('${url.host}${url.path}') {
      case 'auth.trakt.tv/oauth/device/code':
        if (json['client_id'] != 'good') {
          return (status: 401, body: '{"error":"invalid_client"}');
        }
        return ok({
          'device_code': 'dev',
          'user_code': 'A1B2C3D4',
          'verification_url': 'https://auth.trakt.tv/activate',
          'expires_in': 600,
          'interval': 5,
        });
      case 'auth.trakt.tv/oauth/device/token':
        return pollStatus == 200 ? ok(token()) : (status: pollStatus, body: '');
      case 'auth.trakt.tv/oauth/token':
        // A refresh token works once.
        if (json['refresh_token'] != 'rt$tokens') {
          return (status: 400, body: '{"error":"invalid_grant"}');
        }
        return ok(token());
      case 'api.trakt.tv/sync/last_activities':
        return ok({
          'all': 'x',
          'movies': {'watched_at': moviesWatchedAt},
          'episodes': {'watched_at': '2026-12-01T00:00:00.000Z'},
        });
      case 'api.trakt.tv/sync/watched/movies':
        return ok([
          {
            'plays': 1,
            'last_watched_at': '2026-11-30T10:00:00.000Z',
            'movie': {
              'ids': {'trakt': 1, 'tmdb': 603},
            },
          },
          {
            'movie': {
              'ids': {'trakt': 2, 'tmdb': null},
            },
          },
        ]);
      case 'api.trakt.tv/sync/watched/shows':
        return ok([
          {
            'last_watched_at': '2026-11-29T10:00:00.000Z',
            'show': {
              'ids': {'tmdb': 1396},
            },
            'seasons': [
              {
                'number': 1,
                'episodes': [
                  {'number': 2, 'last_watched_at': '2026-11-28T10:00:00.000Z'},
                  {'number': 3},
                ],
              },
            ],
          },
        ]);
      default:
        return ok({
          'added': {'movies': 1, 'episodes': 0},
        });
    }
  }
}

void main() {
  late OrbitDatabase db;
  late _FakeTrakt server;
  var now = DateTime.utc(2026, 12, 23, 12);

  setUp(() {
    db = OrbitDatabase.memory();
    server = _FakeTrakt();
    now = DateTime.utc(2026, 12, 23, 12);
  });
  tearDown(() => db.close());

  TraktSync sync() => TraktSync(db: db, send: server.call, now: () => now);

  Future<TraktSync> connected({String secret = ''}) async {
    final trakt = sync();
    final code = await trakt.start('good', secret);
    server.pollStatus = 200;
    expect(await trakt.check(code), isTrue);
    return trakt;
  }

  test('history bodies use whole-number TMDB ids', () {
    final body = traktHistoryBody([
      (key: 'movie:603', watched: true, at: 0),
      (key: 'tv:1396:s1e2', watched: false, at: 0),
      (key: 'media:5:9', watched: true, at: 0),
    ]);
    expect(body['movies'], [
      {
        'ids': {'tmdb': 603},
        'watched_at': '1970-01-01T00:00:00.000Z',
      },
    ]);
    expect(body['shows'], [
      {
        'ids': {'tmdb': 1396},
        'seasons': [
          {
            'number': 1,
            'episodes': [
              {'number': 2},
            ],
          },
        ],
      },
    ]);
  });

  test('sign-in waits, sends the secret only when given, and stays', () async {
    final trakt = sync();
    await expectLater(trakt.start('bad', ''), throwsA(isA<SimklException>()));

    final code = await trakt.start('good', '');
    expect(code.userCode, 'A1B2C3D4');
    expect(code.page.host, 'auth.trakt.tv');
    expect(server.sent.last.headers['trakt-api-key'], 'good');
    expect(server.sent.last.headers['trakt-api-version'], '2');

    expect(await trakt.check(code), isFalse);
    expect(server.sent.last.body.containsKey('client_secret'), isFalse);
    server.pollStatus = 429;
    await expectLater(
      trakt.check(code),
      throwsA(
        isA<SimklException>()
            .having((e) => e.reason, 'reason', 'slow_down')
            .having((e) => e.terminal, 'terminal', isFalse),
      ),
    );
    server.pollStatus = 503;
    await expectLater(
      trakt.check(code),
      throwsA(
          isA<SimklException>().having((e) => e.terminal, 'terminal', isFalse)),
    );
    server.pollStatus = 418;
    await expectLater(
      trakt.check(code),
      throwsA(
          isA<SimklException>().having((e) => e.terminal, 'terminal', isTrue)),
    );
    expect(trakt.connected, isFalse);

    final withSecret = await connected(secret: 'shh');
    expect(server.sent.last.body['client_secret'], 'shh');
    expect(withSecret.connected, isTrue);
    final later = sync();
    await later.load();
    expect(later.connected, isTrue);
  });

  test('marks are sent once with the account token', () async {
    final trakt = await connected();
    await trakt.queue('movie:603', watched: true);
    await trakt.queue('movie:603', watched: true);
    expect(trakt.waiting, 1);
    server.sent.clear();
    await trakt.push();
    expect(trakt.waiting, 0);
    final call = server.sent.single;
    expect('${call.url.host}${call.url.path}', 'api.trakt.tv/sync/history');
    expect(call.headers['Authorization'], 'Bearer at1');
    await trakt.push();
    expect(server.sent, hasLength(1));
  });

  test('pull reads watched items once per change at Trakt', () async {
    final trakt = await connected();
    final first = await trakt.pull();
    expect(first.keys.toSet(), {'movie:603', 'tv:1396:s1e2', 'tv:1396:s1e3'});
    expect(
      first['tv:1396:s1e2'],
      DateTime.utc(2026, 11, 28, 10).millisecondsSinceEpoch,
    );
    expect(
      first['tv:1396:s1e3'],
      DateTime.utc(2026, 11, 29, 10).millisecondsSinceEpoch,
    );

    server.sent.clear();
    expect(await trakt.pull(), isEmpty);
    expect(server.sent, hasLength(1));

    server.moviesWatchedAt = '2026-12-20T00:00:00.000Z';
    expect(await trakt.pull(), isNotEmpty);
  });

  test('renewal keeps the new single-use refresh token', () async {
    final trakt = await connected();
    now = now.add(const Duration(days: 8));
    await trakt.pull();
    expect(server.tokens, 2);
    now = now.add(const Duration(days: 8));
    server.moviesWatchedAt = 'later';
    // Two calls at once must share one renewal.
    await Future.wait([trakt.pull(), trakt.push()]);
    expect(server.tokens, 3);

    final later = sync();
    await later.load();
    now = now.add(const Duration(days: 8));
    await later.pull();
    expect(server.tokens, 4);
  });
}
