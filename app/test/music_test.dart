import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/media/channel_source.dart';
import 'package:orbit/media/media_extras.dart';
import 'package:orbit/media/media_models.dart';
import 'package:orbit/media/media_providers.dart';
import 'package:orbit/music/music_library.dart';
import 'package:orbit/music/music_metadata.dart';
import 'package:orbit/music/music_models.dart';
import 'package:orbit/music/music_player.dart';
import 'package:orbit/music/music_providers.dart';
import 'package:orbit/music/music_theme.dart';
import 'package:orbit/vault/vault_service.dart';

import 'ui_harness.dart';

Track _track(int id, String title, {String artist = 'Mira Vale'}) => Track(
      chatId: 1,
      messageId: id,
      fileName: '$title.mp3',
      title: title,
      artist: artist,
      size: 100,
      durationSeconds: 200,
      date: id,
    );

class _FakeSource implements MediaChannelSource, MusicSource {
  _FakeSource(this.songs);

  final List<Track> songs;
  final opened = <String>[];
  final closed = <String>[];

  /// Titles that cannot be opened.
  final broken = <String>{};

  @override
  Future<List<MediaChat>> listChats() async => [(id: 1, title: 'Mixtapes')];

  @override
  Future<List<PublicChat>> searchPublic(String query) async => const [];

  @override
  Future<List<MediaItem>> fetchMedia(int chatId, {String? username}) async =>
      const [];

  @override
  Future<MediaStreamHandle> openStream(MediaItem item) =>
      throw UnimplementedError();

  @override
  Future<List<Track>> fetchTracks(int chatId, {String? username}) async =>
      songs;

  @override
  Future<MediaStreamHandle> openTrack(Track track) async {
    if (broken.contains(track.title)) throw StateError('gone');
    opened.add(track.title);
    return MediaStreamHandle(
      url: 'http://127.0.0.1:1/${track.messageId}',
      contentType: 'audio/mpeg',
      stop: () async => closed.add(track.title),
    );
  }
}

class _FakeEngine implements MusicEngine {
  void Function(MusicEvent event)? listener;
  final played = <String>[];
  final calls = <String>[];

  @override
  set onEvent(void Function(MusicEvent event)? value) => listener = value;

  @override
  Future<bool> play({
    required String url,
    required String title,
    required String artist,
    String? artUrl,
  }) async {
    played.add(title);
    return true;
  }

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> resume() async => calls.add('resume');

  @override
  Future<void> seek(Duration position) async =>
      calls.add('seek ${position.inSeconds}');

  @override
  Future<void> stop() async => calls.add('stop');

  Future<void> send(MusicEvent event) async {
    listener?.call(event);
    await pumpEventQueue();
  }
}

String _answer(List<Map<String, Object?>> releases, {int score = 100}) =>
    jsonEncode({
      'recordings': [
        {'score': score, 'title': 'x', 'releases': releases},
      ],
    });

Map<String, Object?> _release(
  String id,
  String title,
  String type, {
  String? date,
  List<String> secondary = const [],
  String status = 'Official',
}) =>
    {
      'title': title,
      'status': status,
      if (date != null) 'date': date,
      'release-group': {
        'id': id,
        'title': title,
        'primary-type': type,
        'secondary-types': secondary,
      },
    };

void main() {
  test('file names give artist and title', () {
    expect(
      parseTrackName('Mira Vale - Low Tide.mp3'),
      (artist: 'Mira Vale', title: 'Low Tide'),
    );
    expect(
      parseTrackName('03. Mira_Vale - Low_Tide (320kbps) [@mixtapes].flac'),
      (artist: 'Mira Vale', title: 'Low Tide'),
    );
    expect(parseTrackName('Low Tide.m4a'), (artist: '', title: 'Low Tide'));
    expect(
      parseTrackName('Mira Vale - Low Tide - Live.mp3'),
      (artist: 'Mira Vale', title: 'Low Tide - Live'),
    );
  });

  test('songs are read from music messages and audio files', () {
    final tagged = audioFromMessage(1, {
      'id': 7,
      'date': 50,
      'content': {
        '@type': 'messageAudio',
        'audio': {
          'duration': 187,
          'title': 'Low Tide',
          'performer': 'Mira Vale',
          'file_name': 'track07.mp3',
          'audio': {'id': 3, 'size': 4000},
        },
      },
    })!;
    expect(tagged.track.title, 'Low Tide');
    expect(tagged.track.artist, 'Mira Vale');
    expect(tagged.track.durationSeconds, 187);
    expect(tagged.track.id, 'music:1:7');

    final file = audioFromMessage(1, {
      'id': 8,
      'content': {
        '@type': 'messageDocument',
        'document': {
          'file_name': 'Mira Vale - Harbour.flac',
          'mime_type': 'application/octet-stream',
          'document': {'id': 4, 'size': 9000},
        },
      },
    })!;
    expect(file.track.title, 'Harbour');
    expect(file.track.artist, 'Mira Vale');

    // Videos, voice notes and other files are not songs.
    expect(
      audioFromMessage(1, {
        'id': 9,
        'content': {
          '@type': 'messageDocument',
          'document': {
            'file_name': 'film.mkv',
            'mime_type': 'video/x-matroska',
            'document': {'id': 5, 'size': 9000},
          },
        },
      }),
      isNull,
    );
    expect(
      audioFromMessage(1, {
        'id': 10,
        'content': {'@type': 'messageVoiceNote'},
      }),
      isNull,
    );
  });

  test('the studio album wins over singles and compilations', () {
    final match = parseAlbumMatch(
      _answer([
        _release('single', 'Low Tide', 'Single', date: '2019-03-01'),
        _release(
          'hits',
          'Best Of',
          'Album',
          date: '2018',
          secondary: ['Compilation'],
        ),
        _release('later', 'Shoreline (Deluxe)', 'Album', date: '2021-01-01'),
        _release('album', 'Shoreline', 'Album', date: '2019-06-14'),
        _release(
          'boot',
          'Bootleg',
          'Album',
          date: '2010',
          status: 'Bootleg',
        ),
      ]),
    );
    expect(match, (album: 'Shoreline', albumId: 'album', year: 2019));
    expect(coverUrl('album'), contains('/release-group/album/front'));

    // A weak match is no match.
    expect(
      parseAlbumMatch(
        _answer([_release('a', 'A', 'Album', date: '2019')], score: 60),
      ),
      isNull,
    );
    expect(parseAlbumMatch('not json'), isNull);
    expect(
      parseAlbumMatch(_answer([_release('a', 'A', 'Album')])),
      (album: 'A', albumId: 'a', year: null),
    );
    expect(
      albumLookupUrl('Mira "V" Vale', 'Low Tide').queryParameters['query'],
      'recording:"Low Tide" AND artist:"Mira  V  Vale"',
    );
  });

  test('the library groups songs, looks up albums once and persists', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final asked = <String>[];
    Future<String> fetch(Uri url) async {
      final query = url.queryParameters['query']!;
      asked.add(query);
      if (query.contains('Harbour')) return _answer(const []);
      return _answer([_release('album', 'Shoreline', 'Album', date: '2019')]);
    }

    MusicLibrary open() => MusicLibrary(
          db: db,
          source: _FakeSource([
            _track(1, 'Low Tide'),
            _track(2, 'Low Tide'),
            _track(3, 'Harbour'),
            _track(4, 'Untitled', artist: ''),
          ]),
          fetch: fetch,
          wait: (_) async {},
        );
    final library = open();
    await library.addChannel(const MusicChannel(chatId: 1, title: 'Mixtapes'));
    await library.lookUpAlbums();

    // The same song posted twice is asked about once; a song with no
    // artist is not asked about at all.
    expect(asked, hasLength(2));
    expect(library.albums.single.name, 'Shoreline');
    expect(library.albums.single.tracks, hasLength(2));
    expect(library.albums.single.year, 2019);
    expect([for (final a in library.artists) a.name], ['Mira Vale', '']);
    expect(library.songs.first.title, 'Harbour');
    expect(library.search('shore'), hasLength(2));
    expect(library.recent.first.messageId, 4);

    await library.setLiked(library.songs.first, true);
    expect(library.liked.single.title, 'Harbour');

    final reopened = open();
    await reopened.refresh();
    await reopened.lookUpAlbums();
    expect(asked, hasLength(2), reason: 'answers are kept');
    expect(reopened.albums.single.tracks, hasLength(2));
    expect(reopened.liked.single.title, 'Harbour');

    await reopened.removeChannel(1);
    expect(reopened.tracks, isEmpty);
  });

  test('a busy album service leaves songs to be asked about later', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    var down = true;
    final library = MusicLibrary(
      db: db,
      source: _FakeSource([_track(1, 'Low Tide')]),
      fetch: (url) async {
        if (down) throw const MediaHttpException(503);
        return _answer([_release('album', 'Shoreline', 'Album')]);
      },
      wait: (_) async {},
    );
    await library.addChannel(const MusicChannel(chatId: 1, title: 'Mixtapes'));
    await library.lookUpAlbums();
    expect(library.tracks.single.lookedUp, isFalse);

    down = false;
    await library.lookUpAlbums();
    expect(library.tracks.single.album, 'Shoreline');
  });

  test('the queue moves on by itself and follows the controls', () async {
    final songs = [_track(1, 'One'), _track(2, 'Two'), _track(3, 'Three')];
    final source = _FakeSource(songs);
    final engine = _FakeEngine();
    final player = MusicPlayer(source: source, engine: engine);
    addTearDown(player.dispose);

    await player.playAll(songs, start: 1);
    expect(engine.played, ['Two']);
    expect(player.current!.title, 'Two');

    await engine.send(
      const MusicState(
        playing: true,
        buffering: false,
        position: Duration(seconds: 10),
        duration: Duration(seconds: 200),
      ),
    );
    expect(player.playing, isTrue);
    expect(player.position, const Duration(seconds: 10));

    // Past the first seconds, previous restarts the song.
    await player.previous();
    expect(engine.calls.last, 'seek 0');
    expect(player.current!.title, 'Two');
    // At the start, it goes back one.
    await player.previous();
    expect(player.current!.title, 'One');
    expect(source.closed, ['Two']);

    // A song ending starts the next; so does the lock-screen button.
    await engine.send(const MusicEnded());
    expect(player.current!.title, 'Two');
    await engine.send(const MusicSkip(forward: true));
    expect(player.current!.title, 'Three');

    // The end of the queue stops, unless repeating.
    player.cycleRepeat();
    expect(player.repeat, RepeatMode.all);
    await engine.send(const MusicEnded());
    expect(player.current!.title, 'One');
    player.cycleRepeat();
    expect(player.repeat, RepeatMode.one);
    await engine.send(const MusicEnded());
    expect(player.current!.title, 'One');
    player.cycleRepeat();
    await player.playAll(songs, start: 2);
    await engine.send(const MusicEnded());
    expect(player.current, isNull);
    expect(engine.calls.last, 'stop');
    expect(source.closed.last, 'Three');
  });

  test('a song that will not open is skipped', () async {
    final songs = [_track(1, 'One'), _track(2, 'Two'), _track(3, 'Three')];
    final source = _FakeSource(songs)..broken.add('Two');
    final engine = _FakeEngine();
    final player = MusicPlayer(source: source, engine: engine);
    addTearDown(player.dispose);

    await player.playAll(songs);
    await engine.send(const MusicEnded());
    expect(player.current!.title, 'Three');
    expect(engine.played, ['One', 'Three']);

    // When nothing opens, playback stops and says so.
    source.broken.addAll(['One', 'Three']);
    await player.playAll(songs);
    expect(player.failed, isTrue);
    expect(player.playing, isFalse);
  });

  test('shuffle keeps the current song and mixes the rest', () async {
    final songs = [for (var i = 1; i <= 8; i++) _track(i, 'Song $i')];
    final player = MusicPlayer(
      source: _FakeSource(songs),
      engine: _FakeEngine(),
      random: Random(4),
    );
    addTearDown(player.dispose);

    await player.playAll(songs, start: 2);
    player.toggleShuffle();
    expect(player.current!.title, 'Song 3');
    expect(player.queue.sublist(0, 3), songs.sublist(0, 3));
    expect(player.queue.toSet(), songs.toSet());
    expect(player.queue, isNot(songs));

    await player.playAll(songs, shuffled: true);
    expect(player.index, 0);
    expect(player.queue.toSet(), songs.toSet());
  });

  testWidgets('songs play from the Music screen', (tester) async {
    final source = _FakeSource([
      _track(1, 'Low Tide'),
      _track(2, 'Harbour', artist: 'Otto Brandt'),
    ]);
    final engine = _FakeEngine();
    await startUi(
      tester,
      width: 400,
      overrides: [
        mediaChannelSourceProvider.overrideWithValue(source),
        musicEngineProvider.overrideWithValue(engine),
        musicPaletteLoaderProvider.overrideWithValue((id, brightness) async {
          return null;
        }),
        mediaTextFetchProvider.overrideWithValue(
          (url) async => throw const MediaHttpException(0),
        ),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-media')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('media-music')));
    await tester.pumpAndSettle();

    // Nothing yet: add the channel.
    expect(find.byKey(const ValueKey('music-search')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('music-sources')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('music-chat-1')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Harbour'), findsOneWidget);
    expect(find.text('Low Tide'), findsOneWidget);
    expect(find.byKey(const ValueKey('music-mini')), findsNothing);

    await tester.tap(find.text('Low Tide'));
    await tester.pumpAndSettle();
    expect(engine.played, ['Low Tide']);
    expect(find.byKey(const ValueKey('music-mini')), findsOneWidget);
    engine.listener!(
      const MusicState(
        playing: true,
        buffering: false,
        position: Duration(seconds: 5),
        duration: Duration(seconds: 200),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('music-tab-artists')));
    await tester.pumpAndSettle();
    expect(find.text('Otto Brandt'), findsOneWidget);

    // The full player shows the song and likes it. Its seek bar keeps
    // moving while the song plays, so the screen never settles.
    Future<void> pumpAWhile() async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    await tester.tap(find.byKey(const ValueKey('music-mini')));
    await pumpAWhile();
    expect(find.byKey(const ValueKey('music-now-title')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('music-like')));
    await pumpAWhile();
    await tester.tap(find.byKey(const ValueKey('music-queue')));
    await pumpAWhile();
    expect(find.byKey(const ValueKey('music-queue-1')), findsOneWidget);
    await tester.tapAt(const Offset(200, 40));
    await pumpAWhile();
    await tester.tap(find.byKey(const ValueKey('music-close')));
    await pumpAWhile();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('music-tab-liked')));
    await tester.tap(find.byKey(const ValueKey('music-tab-liked')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('music-track-music:1:1')), findsOneWidget);
    expect(find.byKey(const ValueKey('music-track-music:1:2')), findsNothing);
    await stopUi(tester);
  });
}
