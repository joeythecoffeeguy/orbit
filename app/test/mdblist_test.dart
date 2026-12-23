import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/media/mdblist.dart';
import 'package:orbit/media/media_models.dart';
import 'package:orbit/media/simkl.dart';

void main() {
  late OrbitDatabase db;
  final sent = <({String method, Uri url, String? body})>[];
  var watchedAt = 'a';

  Future<SimklReply> server(
    String method,
    Uri url, {
    required Map<String, String> headers,
    String? body,
  }) async {
    sent.add((method: method, url: url, body: body));
    if (url.queryParameters['apikey'] != 'good') {
      return (status: 401, body: '{"error":"Invalid API key"}');
    }
    Object answer = const <String, Object?>{};
    switch (url.path) {
      case '/user':
        answer = {'username': 'joey'};
      case '/sync/last_activities':
        answer = {'watched_at': watchedAt, 'episode_watched_at': 'b'};
      case '/sync/watched':
        answer = url.queryParameters['cursor'] == null
            ? {
                'movies': [
                  {'tmdb': 603, 'last_watched_at': '2026-11-30T10:00:00Z'},
                  {'tmdb': null},
                ],
                'shows': [
                  {'tmdb': 1396},
                ],
                'episodes': <Object>[],
                'pagination': {'next_cursor': 'next'},
              }
            : {
                'movies': <Object>[],
                'episodes': [
                  {
                    'tmdb': 62085,
                    'show': 1396,
                    'season': 1,
                    'episode': 2,
                    'last_watched_at': '2026-11-29T10:00:00Z',
                  },
                ],
                'pagination': {'next_cursor': null},
              };
      case '/tmdb/movie/603/':
        answer = {
          'ratings': [
            {'source': 'imdb', 'value': 8.7},
            {'source': 'tomatoes', 'value': 83},
            {'source': 'metacritic', 'value': 73.0},
            {'source': 'tmdb', 'value': 82},
            {'source': 'letterboxd', 'value': null},
          ],
        };
    }
    return (status: 200, body: jsonEncode(answer));
  }

  setUp(() {
    db = OrbitDatabase.memory();
    sent.clear();
    watchedAt = 'a';
  });
  tearDown(() => db.close());

  MdbListSync sync() => MdbListSync(db: db, send: server);

  test('a key is checked before it is kept', () async {
    final mdblist = sync();
    await expectLater(mdblist.connect('bad'), throwsA(isA<SimklException>()));
    expect(mdblist.connected, isFalse);
    expect(await mdblist.connect(' good '), 'joey');
    final later = sync();
    await later.load();
    expect(later.connected, isTrue);
    await later.signOut();
    expect(later.connected, isFalse);
  });

  test('marks are sent once, watched and removed apart', () async {
    final mdblist = sync();
    await mdblist.queue('movie:603', watched: true);
    expect(mdblist.waiting, 0);
    await mdblist.connect('good');
    await mdblist.queue('movie:603', watched: true);
    await mdblist.queue('tv:1396:s1e2', watched: false);
    sent.clear();
    await mdblist.push();
    expect(
      [for (final s in sent) s.url.path],
      ['/sync/watched', '/sync/watched/remove'],
    );
    expect((jsonDecode(sent.first.body!) as Map)['movies'][0]['ids'], {
      'tmdb': 603,
    });
    expect(mdblist.waiting, 0);
  });

  test('pull follows pages and waits for a change at MDBList', () async {
    final mdblist = sync();
    await mdblist.connect('good');
    final first = await mdblist.pull();
    expect(first.keys.toSet(), {'movie:603', 'tv:1396:s1e2'});
    expect(
      first['tv:1396:s1e2'],
      DateTime.utc(2026, 11, 29, 10).millisecondsSinceEpoch,
    );
    sent.clear();
    expect(await mdblist.pull(), isEmpty);
    expect(sent, hasLength(1));
    watchedAt = 'c';
    expect(await mdblist.pull(), isNotEmpty);
  });

  test('ratings are named, tidy and asked once per title', () async {
    final mdblist = sync();
    expect(await mdblist.ratings(MediaKind.movie, 603), isEmpty);
    await mdblist.connect('good');
    sent.clear();
    final ratings = await mdblist.ratings(MediaKind.movie, 603);
    expect(
      [for (final r in ratings) '${r.source} ${r.value}'],
      ['IMDb 8.7', 'Rotten Tomatoes 83%', 'Metacritic 73'],
    );
    await mdblist.ratings(MediaKind.movie, 603);
    expect(sent, hasLength(1));
    // A title MDBList does not know gives nothing rather than an error.
    expect(await mdblist.ratings(MediaKind.tv, 1), isEmpty);
  });
}
