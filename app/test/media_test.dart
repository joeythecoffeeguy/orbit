import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/media/channel_source.dart';
import 'package:orbit/media/media_library.dart';
import 'package:orbit/media/media_models.dart';
import 'package:orbit/media/media_providers.dart';
import 'package:orbit/media/simkl.dart';
import 'package:orbit/media/title_parser.dart';
import 'package:orbit/media/tmdb_client.dart';
import 'package:orbit/music/music_theme.dart';
import 'package:orbit/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:orbit/viewer/media_tracks.dart';

import 'ui_harness.dart';

class _FakeSource implements MediaChannelSource {
  _FakeSource(this.videos);

  final List<MediaItem> videos;

  @override
  Future<List<MediaChat>> listChats() async => [(id: 1, title: 'Film Club')];

  @override
  Future<List<PublicChat>> searchPublic(String query) async =>
      [(id: 2, title: 'Open Reels', username: 'openreels')];

  @override
  Future<List<MediaItem>> fetchMedia(int chatId, {String? username}) async =>
      videos;

  @override
  Future<MediaStreamHandle> openStream(MediaItem item) =>
      throw UnimplementedError();
}

const _video = MediaItem(
  chatId: 1,
  messageId: 10,
  fileName: 'The.Salt.Road.2026.1080p.mkv',
  size: 100,
);

Future<Map<String, dynamic>> _fakeTmdb(
  Uri url,
  Map<String, String> headers,
) async {
  final movie = url.path.contains('movie');
  Map<String, Object?> title(int id, String name) => {
        'id': id,
        movie ? 'title' : 'name': name,
        movie ? 'release_date' : 'first_air_date': '2026-01-01',
      };
  if (url.path.contains('search')) {
    return {
      'results': [title(1, 'The Salt Road')],
    };
  }
  return {
    'results': movie
        ? [title(1, 'The Salt Road'), title(2, 'Northbound')]
        : <Object>[],
  };
}

void main() {
  group('parseTitle', () {
    test('reads a movie with year and quality', () {
      final parsed = parseTitle('The.Salt.Road.2026.1080p.WEB-DL.x264.mkv');
      expect(parsed.title, 'The Salt Road');
      expect(parsed.year, 2026);
      expect(parsed.quality, '1080p');
      expect(parsed.isEpisode, isFalse);
    });

    test('reads season and episode in both spellings', () {
      for (final name in [
        'Quiet_Signal_S02E05_720p.mp4',
        'Quiet Signal 2x05'
      ]) {
        final parsed = parseTitle(name);
        expect(parsed.title, 'Quiet Signal');
        expect((parsed.season, parsed.episode), (2, 5));
      }
    });

    test('keeps a year that is the title', () {
      final parsed = parseTitle('1917.2019.2160p.mkv');
      expect(parsed.title, '1917');
      expect(parsed.year, 2019);
      expect(parsed.quality, '4K');
    });

    test('falls back to the caption for a generic filename', () {
      expect(
          parseMedia('video.mp4', 'Low Tide (2024)\nmore').title, 'Low Tide');
    });
  });

  test('videoFromMessage takes videos and video files only', () {
    Map<String, dynamic> document(String name, String mime) => {
          'id': 5,
          'content': {
            '@type': 'messageDocument',
            'document': {
              'file_name': name,
              'mime_type': mime,
              'document': {'id': 3, 'size': 10},
            },
          },
        };
    expect(
      videoFromMessage(1, document('a.mkv', ''))?.item.fileName,
      'a.mkv',
    );
    expect(videoFromMessage(1, document('a.zip', 'application/zip')), isNull);
  });

  test('refresh matches videos, keeps missing trending titles and persists',
      () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    MediaLibrary open() => MediaLibrary(
          db: db,
          source: _FakeSource([_video]),
          tmdb: (token) => TmdbClient(token: token, fetch: _fakeTmdb),
        );
    final library = open();
    await library.setToken('token');
    await library.addChannel(
      const MediaChannel(chatId: 1, title: 'Film Club', kind: MediaKind.movie),
    );

    expect(library.problem, isNull);
    expect(library.owns('movie:1'), isTrue);
    expect(library.owns('movie:2'), isFalse);
    expect(
      library.rowTitles(DiscoverRow.trendingMovies).map((t) => t.name),
      ['The Salt Road', 'Northbound'],
    );

    // What the Movies tab lists, what Play starts, and the watchlist.
    expect(library.owned(MediaKind.movie).single.name, 'The Salt Road');
    expect(library.owned(MediaKind.tv), isEmpty);
    expect(library.nextToPlay('movie:1')!.messageId, 10);
    expect(library.nextToPlay('movie:2'), isNull);
    await library.setWatchlist('movie:2', true);
    expect(library.watchlist.single.name, 'Northbound');

    final reopened = open();
    await reopened.load();
    expect(reopened.inWatchlist('movie:2'), isTrue);
    await reopened.setWatchlist('movie:2', false);
    expect(reopened.watchlist, isEmpty);
    expect(reopened.versionsOf('movie:1').single.messageId, 10);
    expect(reopened.channels.single.title, 'Film Club');
  });

  test('a TV channel still matches the movies posted in it', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    MediaItem file(int id, String name) => MediaItem(
          chatId: 1,
          messageId: id,
          fileName: name,
          caption: '',
          size: 1,
          date: id,
          durationSeconds: 0,
        );
    final searched = <String>[];
    final library = MediaLibrary(
      db: db,
      source: _FakeSource([
        file(1, 'Catch.Me.If.You.Can.2002.1080p.BluRay.x264.YIFY.mp4'),
        file(2, 'the.bricklayer.2023.1080p.web.dl.dd5.1.hevc.x265.rmteam.mkv'),
        file(3, 'Season Finale.mkv'),
        file(4, 'The Salt Road.avi'),
        file(5, 'e0880c9232061e58c0ae70e630ab9e8e'),
      ]),
      tmdb: (token) => TmdbClient(
        token: token,
        fetch: (url, headers) {
          if (url.path.startsWith('/3/search/')) {
            searched.add('${url.pathSegments.last}:'
                '${url.queryParameters['query']}');
          }
          return _fakeTmdb(url, headers);
        },
      ),
    );
    await library.setToken('token');
    await library.addChannel(
      const MediaChannel(chatId: 1, title: 'Mixed', kind: MediaKind.tv),
    );

    expect(searched, everyElement(startsWith('movie:')));
    // No year: taken only on an exact name. The hash is never searched.
    expect(searched, isNot(contains(contains('e0880c'))));
    expect(
      library.unmatched.map((i) => i.messageId),
      unorderedEquals([3, 5]),
    );
  });

  test('fixMatch files a video by hand and survives a refresh', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    MediaLibrary open() => MediaLibrary(
          db: db,
          source: _FakeSource(const [
            MediaItem(
              chatId: 1,
              messageId: 7,
              fileName: 'video.mp4',
              caption: '',
              size: 1,
              date: 1,
              durationSeconds: 0,
            ),
          ]),
          tmdb: (token) => TmdbClient(token: token, fetch: _fakeTmdb),
        );
    final library = open();
    await library.setToken('token');
    await library.addChannel(
      const MediaChannel(chatId: 1, title: 'Mixed', kind: MediaKind.tv),
    );
    expect(library.unmatched, hasLength(1));

    final found = await library.searchTitles(MediaKind.tv, 'salt');
    await library.fixMatch(
      library.unmatched.single,
      found!.single,
      season: 2,
      episode: 3,
    );
    await library.refresh();

    final reopened = open();
    await reopened.load();
    final item = reopened.versionsOf('tv:1').single;
    expect((item.season, item.episode), (2, 3));
    expect(reopened.unmatched, isEmpty);
  });

  test('tracks are named by language, without release site adverts', () {
    String name(String? language, String? label) => MediaTrack(
          index: 0,
          groupIndex: 0,
          trackIndex: 0,
          selected: false,
          language: language,
          label: label,
        ).displayName;

    expect(name('ta', 'www.TamilBlasters.me'), 'Tamil');
    expect(name('eng', 'www.TamilBlasters.me'), 'English');
    expect(name('en-US', 'SDH'), 'English · SDH');
    expect(name('en', 'English 5.1'), 'English 5.1');
    expect(name('und', 'Commentary'), 'Commentary');
    expect(name('und', '@moviechannel'), 'Track 1');
  });

  test('watching an episode offers the next one', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    MediaItem episode(int id, String name) => MediaItem(
          chatId: 1,
          messageId: id,
          fileName: name,
          size: 1,
          durationSeconds: 1000,
        );
    MediaLibrary open() => MediaLibrary(
          db: db,
          source: _FakeSource([
            episode(2, 'Salt.Road.S01E02.mkv'),
            episode(1, 'Salt.Road.S01E01.mkv'),
            episode(3, 'Salt.Road.S02E01.mkv'),
          ]),
          tmdb: (token) => TmdbClient(token: token, fetch: _fakeTmdb),
        );
    final library = open();
    await library.setToken('token');
    await library.addChannel(
      const MediaChannel(chatId: 1, title: 'Shows', kind: MediaKind.tv),
    );
    MediaItem at(int id) => library.items.firstWhere((i) => i.messageId == id);

    expect(library.nextEpisode(at(1))?.messageId, 2);
    expect(library.nextEpisode(at(2))?.messageId, 3);
    expect(library.nextEpisode(at(3)), isNull);
    expect(library.continueWatching, isEmpty);

    await library.setWatched(at(1), true);
    final up = library.continueWatching.single;
    expect((up.item.messageId, up.positionMs), (2, 0));

    final reopened = open();
    await reopened.load();
    expect(reopened.isWatched(at(1)), isTrue);
    await reopened.setWatched(at(1), false);
    expect(reopened.continueWatching, isEmpty);
  });

  test('watched marks go to Simkl and come back from it', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final posted = <String>[];
    Future<SimklReply> simkl(
      String method,
      Uri url, {
      String? bearer,
      String? body,
      Map<String, String>? form,
    }) async {
      Object answer = const <String, Object?>{};
      switch (url.path) {
        case '/oauth2/device':
          answer = {
            'device_code': 'd',
            'user_code': 'CODE',
            'verification_uri': 'https://simkl.com/pin',
          };
        case '/oauth2/token':
          answer = {'access_token': 'a', 'refresh_token': 'r'};
        case '/sync/activities':
          answer = {'all': 'now'};
        case '/sync/all-items/shows':
          final show = jsonDecode(posted.first)['shows'][0];
          answer = {
            'shows': [
              {
                'show': {'ids': show['ids']},
                'seasons': [
                  {
                    'number': 1,
                    'episodes': [
                      {'number': 1},
                      {'number': 2},
                    ],
                  },
                ],
              },
            ],
          };
        case '/sync/history':
          posted.add(body!);
      }
      return (status: 200, body: jsonEncode(answer));
    }

    final account = SimklSync(db: db, send: simkl);
    final library = MediaLibrary(
      db: db,
      source: _FakeSource([
        const MediaItem(
          chatId: 1,
          messageId: 1,
          fileName: 'Salt.Road.S01E01.mkv',
          size: 1,
          durationSeconds: 1000,
        ),
        const MediaItem(
          chatId: 1,
          messageId: 2,
          fileName: 'Salt.Road.S01E02.mkv',
          size: 1,
          durationSeconds: 1000,
        ),
      ]),
      tmdb: (token) => TmdbClient(token: token, fetch: _fakeTmdb),
      simkl: account,
    );
    await library.setToken('token');
    await library.addChannel(
      const MediaChannel(chatId: 1, title: 'Shows', kind: MediaKind.tv),
    );
    await account.check(await account.start('id'));
    MediaItem at(int id) => library.items.firstWhere((i) => i.messageId == id);

    await library.setWatched(at(1), true);
    await pumpEventQueue();
    expect(posted, hasLength(1));
    expect(account.waiting, 0);

    // Simkl also has episode 2, watched somewhere else.
    expect(library.isWatched(at(2)), isFalse);
    expect(await library.syncWith(account), 1);
    expect(library.isWatched(at(2)), isTrue);
  });

  test('public usernames come from names, handles and links', () {
    for (final input in [
      'openreels',
      '@openreels',
      't.me/openreels',
      'https://t.me/openreels/',
    ]) {
      expect(publicUsername(input), 'openreels', reason: input);
    }
    expect(publicUsername('open reels'), isNull);
  });

  testWidgets('a local vault has no Media tab', (tester) async {
    await startUi(tester, width: 400);
    expect(find.byKey(const ValueKey('tab-media')), findsNothing);
    await stopUi(tester);
  });

  testWidgets('a Telegram source adds the Media tab', (tester) async {
    await startUi(
      tester,
      width: 400,
      overrides: [
        mediaChannelSourceProvider.overrideWithValue(_FakeSource(const [])),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-media')));
    await tester.pumpAndSettle();
    expect(find.text('No channels yet'), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('the calendar, downloads and add-on streams open from Media',
      (tester) async {
    await startUi(
      tester,
      width: 400,
      overrides: [
        mediaChannelSourceProvider.overrideWithValue(_FakeSource([_video])),
        musicPaletteLoaderProvider.overrideWithValue((c, b) async => null),
        mediaLibraryProvider.overrideWith(
          (ref) => MediaLibrary(
            db: ref.watch(databaseProvider),
            source: _FakeSource([_video]),
            tmdb: (token) => TmdbClient(token: token, fetch: _fakeTmdb),
          ),
        ),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-media')));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const ValueKey('media-channels'))),
    );
    final library = container.read(mediaLibraryProvider);
    await library.setToken('token');
    await library.addChannel(
      const MediaChannel(chatId: 1, title: 'Film Club', kind: MediaKind.movie),
    );
    await library.setWatchlist('movie:2', true);
    await tester.pumpAndSettle();

    // The watchlist's movie has a release day in the fake TMDB.
    await tester.tap(find.byKey(const ValueKey('media-nav-library')));
    await tester.pumpAndSettle();
    final calendar = find.byKey(const ValueKey('media-calendar'));
    await tester.ensureVisible(calendar);
    await tester.tap(calendar);
    await tester.pumpAndSettle();
    expect(find.text('Calendar'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('calendar-message')).evaluate().length +
          find.byKey(const ValueKey('calendar-0')).evaluate().length,
      1,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Discover has nothing to list until an add-on brings lists.
    await tester.tap(find.byKey(const ValueKey('media-nav-search')));
    await tester.pumpAndSettle();
    final discover = find.byKey(const ValueKey('media-discover'));
    await tester.ensureVisible(discover);
    await tester.tap(discover);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('discover-empty')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Collections open from the top of the Library page.
    await tester.tap(find.byKey(const ValueKey('media-nav-library')));
    await tester.pumpAndSettle();
    final collections = find.byKey(const ValueKey('media-collections'));
    await tester.tap(collections);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('collection-search')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final downloads = find.byKey(const ValueKey('media-downloads'));
    await tester.ensureVisible(downloads);
    await tester.tap(downloads);
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing downloaded yet'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // With no add-on, a title's streams point at where to add one.
    final movies = find.byKey(const ValueKey('media-tab-movies'));
    await tester.ensureVisible(movies);
    await tester.tap(movies);
    await tester.pumpAndSettle();
    await tester.tap(find.text('The Salt Road').last);
    await tester.pumpAndSettle();
    final streams = find.byKey(const ValueKey('media-addon-streams'));
    await tester.ensureVisible(streams);
    await tester.tap(streams);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('addon-manage')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('addon-manage')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('live-link')), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('the Media tab lists titles and keeps a watchlist',
      (tester) async {
    await startUi(
      tester,
      width: 400,
      overrides: [
        mediaChannelSourceProvider.overrideWithValue(_FakeSource([_video])),
        musicPaletteLoaderProvider.overrideWithValue((c, b) async => null),
        mediaLibraryProvider.overrideWith(
          (ref) => MediaLibrary(
            db: ref.watch(databaseProvider),
            source: _FakeSource([_video]),
            tmdb: (token) => TmdbClient(token: token, fetch: _fakeTmdb),
          ),
        ),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-media')));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const ValueKey('media-channels'))),
    );
    final library = container.read(mediaLibraryProvider);
    await library.setToken('token');
    await library.addChannel(
      const MediaChannel(chatId: 1, title: 'Film Club', kind: MediaKind.movie),
    );
    await tester.pumpAndSettle();

    // Home shows the rows; a title the library lacks is marked.
    expect(find.text('The Salt Road'), findsWidgets);
    expect(find.text('Not added'), findsWidgets);
    expect(find.byKey(const ValueKey('media-hero')), findsOneWidget);

    // The Library page's Movies tab lists only what is owned.
    await tester.tap(find.byKey(const ValueKey('media-nav-library')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('media-tab-watchlist')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('media-tab-movies')));
    await tester.pumpAndSettle();
    expect(find.text('The Salt Road'), findsOneWidget);
    expect(find.text('Northbound'), findsNothing);

    // A movie's page plays it and can put it on the watchlist.
    await tester.tap(find.text('The Salt Road'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('media-play-title')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('media-watchlist')));
    await tester.pumpAndSettle();
    expect(library.inWatchlist('movie:1'), isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('media-tab-watchlist')),
    );
    await tester.tap(find.byKey(const ValueKey('media-tab-watchlist')));
    await tester.pumpAndSettle();
    expect(find.text('The Salt Road'), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('public channels can be searched from the channel screen',
      (tester) async {
    await startUi(
      tester,
      width: 400,
      overrides: [
        mediaChannelSourceProvider.overrideWithValue(_FakeSource(const [])),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-media')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('media-channels')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('media-public-query')),
      'reels',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Open Reels'), findsOneWidget);
    expect(find.text('@openreels'), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('Live TV lists the channels of an added add-on', (tester) async {
    Future<String> fetch(Uri url) async {
      if (url.path.endsWith('/manifest.json')) {
        return jsonEncode({
          'name': 'Example Live',
          'resources': ['catalog', 'stream'],
          'catalogs': [
            {'type': 'tv', 'id': 'news', 'name': 'News'},
          ],
        });
      }
      if (url.path.contains('/catalog/tv/news')) {
        return jsonEncode({
          'metas': [
            {'id': 'ch:1', 'type': 'tv', 'name': 'Harbour News'},
          ],
        });
      }
      return jsonEncode({'streams': <Object>[]});
    }

    await startUi(
      tester,
      width: 400,
      overrides: [
        mediaChannelSourceProvider.overrideWithValue(_FakeSource(const [])),
        mediaTextFetchProvider.overrideWithValue(fetch),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-media')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('media-live')));
    await tester.tap(find.byKey(const ValueKey('media-live')));
    await tester.pumpAndSettle();

    // Nothing added yet: the page asks for a source.
    await tester.tap(find.byKey(const ValueKey('live-add-first')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('live-link')),
      'https://addon.example.org/manifest.json',
    );
    await tester.tap(find.byKey(const ValueKey('live-add')));
    await tester.pumpAndSettle();
    expect(find.text('Example Live'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Without a picture the tile shows the initials; the name is under it.
    expect(find.text('Harbour News'), findsOneWidget);
    expect(find.text('HN'), findsOneWidget);
    // A channel with nothing to play says so and stays on the page.
    await tester.tap(find.byKey(const ValueKey('live-channel-0')));
    await tester.pumpAndSettle();
    expect(
      find.text('This channel has no stream the app can play right now.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Favourite'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('live-favourites')), findsOneWidget);
    await stopUi(tester);
  });
}
