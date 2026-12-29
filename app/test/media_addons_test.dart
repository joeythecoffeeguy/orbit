import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/media/channel_source.dart';
import 'package:orbit/media/live_proxy.dart';
import 'package:orbit/media/live_tv.dart';
import 'package:orbit/media/media_collections.dart';
import 'package:orbit/media/media_downloads.dart';
import 'package:orbit/media/media_library.dart';
import 'package:orbit/media/media_models.dart';
import 'package:orbit/media/tmdb_client.dart';
import 'package:orbit/vault/vault_service.dart';

class _NoSource implements MediaChannelSource {
  @override
  Future<List<MediaChat>> listChats() async => const [];

  @override
  Future<List<PublicChat>> searchPublic(String query) async => const [];

  @override
  Future<List<MediaItem>> fetchMedia(int chatId, {String? username}) async =>
      const [];

  @override
  Future<MediaStreamHandle> openStream(MediaItem item) =>
      throw UnimplementedError();
}

void main() {
  test('an add-on that only finds streams for titles is accepted', () {
    LiveSource parse(Map<String, dynamic> json, String link) =>
        parseManifest(json, addonBase(link)!, link);
    final source = parse(
      ({
        'name': 'Finder',
        'resources': [
          'meta',
          {
            'name': 'stream',
            'types': ['movie', 'series'],
            'idPrefixes': ['tt'],
          },
        ],
        'types': ['movie', 'series', 'other'],
        'catalogs': [
          {'type': 'movie', 'id': 'top', 'name': 'Top'},
        ],
      }),
      'https://finder.example.org/manifest.json',
    );
    expect(source.isLive, isFalse);
    expect(source.streamsFor('movie'), isTrue);
    expect(source.streamsFor('series'), isTrue);
    expect(source.streamsFor('tv'), isFalse);
    final again = LiveSource.fromJson(
      (jsonDecode(jsonEncode(source.toJson())) as Map).cast<String, dynamic>(),
    );
    expect(again.streamsFor('series'), isTrue);

    // One that answers to other ids only is not asked about IMDb titles.
    final other = parse(
      ({
        'name': 'Anime',
        'resources': ['stream'],
        'types': ['series'],
        'idPrefixes': ['kitsu:'],
        'catalogs': <Object>[],
      }),
      'https://anime.example.org/manifest.json',
    );
    expect(other.streamsFor('series'), isFalse);

    // Lists of titles alone are kept for the Discover page.
    final lists = parse(
      {
        'name': 'Lists',
        'resources': ['catalog'],
        'catalogs': [
          {'type': 'movie', 'id': 'top', 'name': 'Top'},
          {'type': 'other', 'id': 'misc', 'name': 'Misc'},
        ],
      },
      'https://lists.example.org/manifest.json',
    );
    expect(lists.titleCatalogs.single.name, 'Top');
    expect(lists.isLive, isFalse);
    expect(lists.streamsFor('movie'), isFalse);
    expect(
      LiveSource.fromJson(
        (jsonDecode(jsonEncode(lists.toJson())) as Map).cast<String, dynamic>(),
      ).titleCatalogs.single.id,
      'top',
    );

    // Nothing for live TV, titles or lists: not a source.
    expect(
      () => parse(
        {
          'name': 'Nothing',
          'resources': ['catalog'],
          'catalogs': [
            {'type': 'other', 'id': 'misc', 'name': 'Misc'},
          ],
        },
        'https://nothing.example.org/manifest.json',
      ),
      throwsA(isA<LiveTvException>()),
    );
  });

  test('add-ons are asked for a movie and for an episode', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final asked = <String>[];
    Future<String> fetch(Uri url) async {
      final path = Uri.decodeFull(url.path);
      if (path.endsWith('/manifest.json')) {
        return jsonEncode({
          'name': url.host,
          'resources': ['stream'],
          'types': ['movie', 'series'],
          'catalogs': <Object>[],
        });
      }
      asked.add('${url.host}$path');
      if (url.host == 'down.example.org') throw const HttpException('down');
      return jsonEncode({
        'streams': [
          {
            'name': '1080p',
            'url': 'https://files.example.org/a.mp4',
            'behaviorHints': {'filename': 'A.Film.1080p.mkv'},
          },
          {'name': 'again', 'url': 'https://files.example.org/a.mp4'},
          {'name': 'torrent', 'infoHash': 'abc'},
          if (url.host == 'two.example.org')
            {'name': '2160p', 'url': 'https://files.example.org/b.mp4'},
        ],
      });
    }

    final live = LiveTv(db: db, fetch: fetch);
    addTearDown(live.dispose);
    expect(live.findsTitles, isFalse);
    for (final host in ['one', 'two', 'down']) {
      await live.addLink('https://$host.example.org/manifest.json');
    }
    expect(live.findsTitles, isTrue);
    expect(live.liveSources, isEmpty);

    final movie = await live.titleStreams('tt0000001');
    expect(movie.streams.map((s) => s.stream.name), ['2160p', '1080p']);
    expect(movie.streams.last.stream.fileName, 'A.Film.1080p.mkv');
    expect(movie.streams.first.source.name, 'two.example.org');
    expect(movie.others, 2);
    expect(asked, contains('one.example.org/stream/movie/tt0000001.json'));

    // Best picture first is the default and can be switched off.
    expect(streamPicture(const LiveStream(url: 'u', name: 'WEB 4K HDR')), 5);
    expect(streamPicture(const LiveStream(url: 'u', name: 'x1080px')), 0);
    await live.setOptions(bestFirst: false, autoPlay: true);
    final reopened = LiveTv(db: db, fetch: fetch);
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.bestFirst, isFalse);
    expect(reopened.autoPlay, isTrue);

    await live.titleStreams('tt0000002', season: 2, episode: 5);
    expect(asked, contains('two.example.org/stream/series/tt0000002:2:5.json'));
  });

  test('the calendar lists what airs for shows and the watchlist', () async {
    expect(
      parseAirings(MediaKind.tv, {
        'last_episode_to_air': {
          'air_date': '2026-03-01',
          'season_number': 2,
          'episode_number': 3,
          'name': 'Before',
        },
        'next_episode_to_air': {
          'air_date': '2026-03-08',
          'season_number': 2,
          'episode_number': 4,
          'name': 'After',
        },
      }).map((a) => '${a.date.day} s${a.season}e${a.episode} ${a.name}'),
      ['1 s2e3 Before', '8 s2e4 After'],
    );
    expect(parseAirings(MediaKind.tv, {'next_episode_to_air': null}), isEmpty);

    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    var calls = 0;
    Future<Map<String, dynamic>> tmdb(Uri url, Map<String, String> _) async {
      calls++;
      if (url.path.endsWith('/tv/7')) {
        return {
          'last_episode_to_air': {
            'air_date': '2026-01-01',
            'season_number': 1,
            'episode_number': 1,
          },
          'next_episode_to_air': {
            'air_date': '2026-03-12',
            'season_number': 1,
            'episode_number': 9,
            'name': 'Finale',
          },
        };
      }
      if (url.path.endsWith('/movie/9')) return {'release_date': '2026-03-11'};
      return {'results': <Object>[]};
    }

    final library = MediaLibrary(
      db: db,
      source: _NoSource(),
      tmdb: (token) => TmdbClient(token: token, fetch: tmdb),
    );
    addTearDown(library.dispose);
    final now = DateTime(2026, 3, 10, 15);
    expect(await library.calendar(now: now), isNull);
    await library.setToken('token');
    library
      ..remember(const TitleInfo(tmdbId: 7, kind: MediaKind.tv, name: 'Show'))
      ..remember(
        const TitleInfo(tmdbId: 9, kind: MediaKind.movie, name: 'Film'),
      );
    await library.setWatchlist('tv:7', true);
    await library.setWatchlist('movie:9', true);
    calls = 0;
    final entries = (await library.calendar(now: now))!;
    // The January episode is too long ago to list.
    expect(
      entries.map((e) => '${e.title.name} ${e.date.day} ${e.episode}'),
      ['Film 11 null', 'Show 12 9'],
    );
    expect(calls, 2);
    // Kept for a while, then asked again on demand.
    await library.calendar(now: now);
    expect(calls, 2);
    await library.calendar(now: now, refresh: true);
    expect(calls, 4);
  });

  test('an add-on title is matched on TMDB and offered where it was left',
      () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final asked = <String>[];
    Future<Map<String, dynamic>> tmdb(Uri url, Map<String, String> _) async {
      asked.add(url.path.substring(3));
      if (url.path.contains('/find/')) {
        return {
          'movie_results': <Object>[],
          'tv_results': [
            {'id': 7, 'name': 'Show', 'first_air_date': '2024-05-01'},
          ],
        };
      }
      if (url.path.endsWith('/movie/5')) return {'id': 5, 'title': 'Film'};
      if (url.path.contains('/search/')) {
        return {
          'results': [
            {'id': 6, 'title': 'Named'},
          ],
        };
      }
      return {'results': <Object>[]};
    }

    final library = MediaLibrary(
      db: db,
      source: _NoSource(),
      tmdb: (token) => TmdbClient(token: token, fetch: tmdb),
    );
    addTearDown(library.dispose);
    Future<String?> resolve(String type, String id) async =>
        (await library.resolveAddonTitle(type: type, id: id, name: 'Named'))
            ?.key;
    expect(await resolve('series', 'tt123'), isNull);
    await library.setToken('token');
    asked.clear();
    // An IMDb id filed under the other kind is still found.
    expect(await resolve('movie', 'tt123:1:2'), 'tv:7');
    expect(asked.single, 'find/tt123');
    expect(await resolve('movie', 'tmdb:5'), 'movie:5');
    expect(await resolve('movie', 'custom-9'), 'movie:6');
    expect(library.titles['tv:7']!.year, 2024);

    // Started from an add-on and left part-way: offered again.
    const node = 'addon:tv:7:s1e2';
    await library.noteAddonPlay(node, 'tv:7', season: 1, episode: 2);
    await db.savePlaybackPosition(node, 60000, 1);
    await library.reloadPositions();
    final resume = library.continueWatching.single;
    expect(resume.item.chatId, addonChat);
    expect(resume.item.titleKey, 'tv:7');
    expect(resume.item.episode, 2);
    expect(resume.positionMs, 60000);
    // Once watched it is no longer offered.
    await library.setWatchedKey('tv:7:s1e2', true);
    expect(library.continueWatching, isEmpty);
  });

  test('collections gather titles from TMDB and from add-on lists', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final asked = <String>[];
    Future<Map<String, dynamic>> tmdb(Uri url, Map<String, String> _) async {
      asked.add('${url.path.substring(3)}?${url.query}');
      Map<String, Object> film(int id, String name) =>
          {'id': id, 'title': name};
      if (url.path.endsWith('/search/collection')) {
        return {
          'results': [
            {'id': 40, 'name': 'Tide Collection'},
          ],
        };
      }
      if (url.path.endsWith('/collection/40')) {
        return {
          'parts': [film(1, 'Tide'), film(2, 'Tide Two')],
        };
      }
      if (url.path.endsWith('/genre/tv/list')) {
        return {
          'genres': [
            {'id': 18, 'name': 'Drama'},
          ],
        };
      }
      if (url.path.endsWith('/discover/tv')) {
        return {
          'results': [
            {'id': 3, 'name': 'Harbour'},
          ],
        };
      }
      if (url.path.endsWith('/list/77')) {
        return {
          'items': [
            {'id': 4, 'title': 'Listed', 'media_type': 'movie'},
            {'id': 5, 'name': 'Listed Show', 'media_type': 'tv'},
          ],
        };
      }
      return {'results': <Object>[]};
    }

    final library = MediaLibrary(
      db: db,
      source: _NoSource(),
      tmdb: (token) => TmdbClient(token: token, fetch: tmdb),
    );
    addTearDown(library.dispose);
    await library.setToken('token');
    final live = LiveTv(
      db: db,
      fetch: (url) async => url.path.endsWith('manifest.json')
          ? jsonEncode({
              'name': 'Lists',
              'resources': ['catalog'],
              'catalogs': [
                {'type': 'movie', 'id': 'top', 'name': 'Top films'},
              ],
            })
          : jsonEncode({
              'metas': [
                {'id': 'tt9', 'type': 'movie', 'name': 'From add-on'},
              ],
            }),
    );
    addTearDown(live.dispose);
    final source =
        await live.addLink('https://lists.example.org/manifest.json');
    MediaCollections open() =>
        MediaCollections(db: db, library: library, live: live);
    final collections = open();
    addTearDown(collections.dispose);

    final client = library.tmdb!;
    expect((await client.searchCollections('tide')).single.id, 40);
    expect((await client.genres(MediaKind.tv)).single.name, 'Drama');

    const series = MediaCollection(
      id: 'series:40',
      name: 'Tide Collection',
      kind: CollectionKind.series,
      tmdbId: 40,
    );
    const drama = MediaCollection(
      id: 'genre:tv:18',
      name: 'Drama',
      kind: CollectionKind.genre,
      tmdbId: 18,
      media: MediaKind.tv,
    );
    const listed = MediaCollection(
      id: 'list:77',
      name: 'List',
      kind: CollectionKind.list,
      tmdbId: 77,
    );
    final addon = MediaCollection(
      id: 'addon:top',
      name: 'Top films',
      kind: CollectionKind.addon,
      sourceId: source.id,
      catalogType: 'movie',
      catalogId: 'top',
    );
    for (final c in [series, drama, listed, addon]) {
      await collections.add(c);
    }
    expect(
      (await collections.items(series)).map((i) => i.title!.name),
      ['Tide', 'Tide Two'],
    );
    expect((await collections.items(drama)).single.title!.key, 'tv:3');
    expect(asked.last, contains('with_genres=18'));
    expect(
      (await collections.items(listed)).map((i) => i.title!.key),
      ['movie:4', 'tv:5'],
    );
    expect((await collections.items(addon)).single.entry!.id, 'tt9');
    // Titles are remembered so their pages can open.
    expect(library.titles['movie:2']!.name, 'Tide Two');

    await collections.moveUp('addon:top');
    await collections.remove('series:40');
    final reopened = open();
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(
      reopened.all.map((c) => c.id),
      ['genre:tv:18', 'addon:top', 'list:77'],
    );
    expect(reopened.all[1].catalogId, 'top');
  });

  test('profiles keep their own marks and can be locked', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    MediaLibrary open() => MediaLibrary(
          db: db,
          source: _NoSource(),
          tmdb: (token) => TmdbClient(
            token: token,
            fetch: (url, _) async => {'results': <Object>[]},
          ),
        );
    final library = open();
    addTearDown(library.dispose);
    await library.load();
    library.remember(
      const TitleInfo(tmdbId: 1, kind: MediaKind.movie, name: 'Film'),
    );
    await library.setWatchlist('movie:1', true);
    await library.setWatchedKey('movie:1', true);
    expect(library.profiles.single.id, mainProfile);

    final kid = await library.addProfile('Kid');
    await library.setProfilePin(kid.id, '1234');
    expect(library.checkProfilePin(kid.id, '0000'), isFalse);
    expect(library.checkProfilePin(kid.id, '1234'), isTrue);
    expect(library.profiles.last.pin, isNot(contains('1234')));

    await library.switchProfile(kid.id);
    expect(library.activeProfile, kid.id);
    expect(library.inWatchlist('movie:1'), isFalse);
    expect(library.isWatchedKey('movie:1'), isFalse);
    await library.setWatchedKey('movie:2', true);
    // The profile in use cannot be removed.
    await library.removeProfile(kid.id);
    expect(library.profiles, hasLength(2));

    // A restart comes back to the same profile with its marks.
    final again = open();
    addTearDown(again.dispose);
    await again.load();
    expect(again.activeProfile, kid.id);
    expect(again.isWatchedKey('movie:2'), isTrue);
    expect(again.isWatchedKey('movie:1'), isFalse);
    await again.switchProfile(mainProfile);
    expect(again.isWatchedKey('movie:1'), isTrue);
    expect(again.inWatchlist('movie:1'), isTrue);
    expect(again.isWatchedKey('movie:2'), isFalse);

    await again.renameProfile(kid.id, 'Sam');
    expect(again.profiles.last.name, 'Sam');
    expect(again.checkProfilePin(kid.id, '1234'), isTrue);
    await again.setProfilePin(kid.id, '');
    expect(again.profiles.last.pin, isNull);
    await again.removeProfile(kid.id);
    final last = open();
    addTearDown(last.dispose);
    await last.load();
    expect(last.profiles.single.id, mainProfile);
    expect(last.isWatchedKey('movie:1'), isTrue);
  });

  test('downloads keep a file, carry on, and refuse playlists', () async {
    final folder = await Directory.systemTemp.createTemp('orbit-dl');
    addTearDown(() => folder.delete(recursive: true));
    final body = List<int>.generate(200000, (i) => i % 251);
    final ranges = <String?>[];
    var cutAt = 80000;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final reply = request.response;
      if (request.uri.path == '/list.m3u8') {
        reply.headers.contentType = ContentType('application', 'x-mpegurl');
        reply.write('#EXTM3U\n');
        await reply.close();
        return;
      }
      final range = request.headers.value('range');
      reply.headers.contentType = ContentType.binary;
      ranges.add(range);
      expect(request.headers.value('x-pass'), 'yes');
      var from = 0;
      if (range != null) {
        from = int.parse(range.substring(6, range.length - 1));
        reply.statusCode = 206;
      }
      if (cutAt > 0) {
        // The connection drops part of the way through.
        final socket = await reply.detachSocket(writeHeaders: false);
        socket.add(
          utf8.encode(
            'HTTP/1.1 200 OK\r\ncontent-type: application/octet-stream\r\n'
            'content-length: ${body.length - from}\r\n\r\n',
          ),
        );
        socket.add(body.sublist(from, cutAt));
        await socket.flush();
        cutAt = 0;
        socket.destroy();
        return;
      }
      reply.contentLength = body.length - from;
      reply.add(body.sublist(from));
      await reply.close();
    });
    final base = 'http://127.0.0.1:${server.port}';
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final held = <String?>[];
    MediaDownloads open() => MediaDownloads(
          db: db,
          directory: () async => folder,
          hold: (text) async => held.add(text),
        );
    final downloads = open();
    final download = await downloads.start(
      nodeId: 'addon:movie:1',
      title: 'Film',
      detail: '1080p',
      stream: LiveStream(
        url: '$base/film.mkv',
        headers: const {'x-pass': 'yes'},
      ),
      watchKey: 'movie:1',
    );
    await downloads.idle();
    expect(download.state, DownloadState.failed);
    expect(download.problem, DownloadProblem.offline);
    expect(download.path, endsWith('.mkv'));
    expect(await File(download.path).length(), 80000);
    expect(held, ['Film', null]);

    // Trying again asks only for the rest.
    await downloads.retry(download.id);
    await downloads.idle();
    expect(download.state, DownloadState.done);
    expect(ranges, [null, 'bytes=80000-']);
    expect(await File(download.path).readAsBytes(), body);
    expect(download.received, body.length);
    expect(downloads.forNode('addon:movie:1'), same(download));

    // A stream in pieces is not a file to keep.
    final pieces = await downloads.start(
      nodeId: 'addon:movie:2',
      title: 'Other',
      detail: '',
      stream: LiveStream(url: '$base/list.m3u8'),
    );
    await downloads.idle();
    expect(pieces.problem, DownloadProblem.notAFile);
    expect(File(pieces.path).existsSync(), isFalse);

    // The list survives a restart, and the kept file plays over the relay.
    downloads.dispose();
    final reopened = open();
    await reopened.load();
    await reopened.idle();
    final kept = reopened.forNode('addon:movie:1')!;
    expect(kept.state, DownloadState.done);
    expect(kept.watchKey, 'movie:1');
    final proxy = LiveProxy();
    addTearDown(proxy.close);
    final handle = await proxy.openFile(kept.path);
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final request = await client.getUrl(Uri.parse(handle.url));
    request.headers.set('range', 'bytes=100-199');
    final answer = await request.close();
    expect(answer.statusCode, 206);
    expect(answer.headers.value('content-range'), 'bytes 100-199/200000');
    expect(await answer.expand((c) => c).toList(), body.sublist(100, 200));
    await handle.stop();

    await reopened.remove(kept.id);
    expect(File(kept.path).existsSync(), isFalse);
    expect(reopened.forNode('addon:movie:1'), isNull);
    reopened.dispose();
  });
}
