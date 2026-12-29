import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/media/channel_source.dart';
import 'package:orbit/media/media_extras.dart';
import 'package:orbit/media/media_models.dart';
import 'package:orbit/media/media_providers.dart';
import 'package:orbit/music/audio_tags.dart';
import 'package:orbit/music/lyrics.dart';
import 'package:orbit/music/music_library.dart';
import 'package:orbit/music/music_metadata.dart';
import 'package:orbit/music/music_models.dart';
import 'package:orbit/music/music_player.dart';
import 'package:orbit/music/music_providers.dart';
import 'package:orbit/music/music_theme.dart';
import 'package:orbit/music/playlist_import.dart';
import 'package:orbit/music/ytmusic.dart';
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

final _spotifyPage = '<html><script id="__NEXT_DATA__" '
    'type="application/json">${jsonEncode({
      'props': {
        'pageProps': {
          'state': {
            'data': {
              'entity': {
                'name': 'Coastal',
                'trackList': [
                  {'title': 'Harbour (Remastered)', 'subtitle': 'Otto Brandt'},
                  {'title': 'Ember', 'subtitle': 'Sena Okoye'},
                ],
              },
            },
          },
        },
      },
    })}</script></html>';

String _sha1(String text) => sha1.convert(utf8.encode(text)).toString();

RangeRead _reader(Uint8List bytes) => (start, length) async =>
    Uint8List.sublistView(bytes, start, min(start + length, bytes.length));

class _FakeSource implements MediaChannelSource, MusicSource {
  _FakeSource(this.songs);

  final List<Track> songs;
  final opened = <String>[];
  final closed = <String>[];

  /// Titles that cannot be opened.
  final broken = <String>{};

  /// What each song's file says, by the title Telegram gave.
  final tags = <String, AudioTags>{};

  @override
  Future<AudioTags?> readTags(Track track) async => tags[track.title];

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

  test('song files give their own title, artist, album and cover', () async {
    // Three seconds of tone tagged with ffmpeg, each with a 766 byte cover
    // except the Opus file, which has none.
    for (final name in ['a23.mp3', 'a.flac', 'a.m4a', 'a.opus']) {
      final bytes = File('test/fixtures/music/$name').readAsBytesSync();
      final tags = await readAudioTags(_reader(bytes), bytes.length);
      expect(tags?.title, 'Low Tide', reason: name);
      expect(tags?.artist, 'Mira Vale', reason: name);
      expect(tags?.album, 'Shoreline', reason: name);
      expect(tags?.year, 2019, reason: name);
      expect(tags?.picture?.length, name == 'a.opus' ? null : 766,
          reason: name);
    }
    // Not a song, and a song cut short: no tags, no crash.
    final noise = Uint8List.fromList(List.generate(4000, (i) => i % 251));
    expect(await readAudioTags(_reader(noise), noise.length), isNull);
    final cut = File('test/fixtures/music/a.flac').readAsBytesSync();
    await readAudioTags(_reader(Uint8List.sublistView(cut, 0, 300)), 300);
  });

  test('tags in the files name albums and save covers', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final art = Directory.systemTemp.createTempSync('orbit-art');
    addTearDown(() => art.deleteSync(recursive: true));
    final source = _FakeSource([
      _track(1, 'lowtide_final', artist: ''),
      _track(2, 'Harbour'),
      _track(3, 'Night Bus', artist: 'Otto Brandt'),
    ])
      ..tags['lowtide_final'] = AudioTags(
        title: 'Low Tide',
        artist: 'Mira Vale',
        album: 'Shoreline',
        year: 2019,
        picture: Uint8List.fromList([1, 2, 3]),
      )
      ..tags['Harbour'] = const AudioTags(album: 'Shoreline');
    final asked = <String>[];
    final held = <String?>[];
    MusicLibrary open() => MusicLibrary(
          db: db,
          source: source,
          fetch: (url) async {
            asked.add(url.queryParameters['query']!);
            return _answer(const []);
          },
          wait: (_) async {},
          artDirectory: () async => art,
          hold: (text) async => held.add(text),
        );
    final library = open();
    await library.addChannel(const MusicChannel(chatId: 1, title: 'Mixtapes'));
    await library.readTags();
    // The app is kept alive while files are read, and let go after.
    expect(held.first, isNotNull);
    expect(held.last, isNull);
    await library.lookUpAlbums();

    final album = library.albums.single;
    expect(album.name, 'Shoreline');
    expect(album.artist, 'Mira Vale');
    expect([for (final t in album.tracks) t.title], ['Harbour', 'Low Tide']);
    expect(File(album.cover.file!).readAsBytesSync(), [1, 2, 3]);
    // Only the song whose file named no album is asked about elsewhere.
    expect(asked.single, contains('Night Bus'));

    final reopened = open();
    await reopened.load();
    expect(reopened.albums.single.cover.file, album.cover.file);
    await reopened.removeChannel(1);
    expect(art.listSync(), isEmpty);
  });

  test('playlists, plays and mixes are kept', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final songs = [
      for (var i = 1; i <= 40; i++) _track(i, 'Song $i'),
    ];
    MusicLibrary open() => MusicLibrary(
          db: db,
          source: _FakeSource(songs),
          fetch: (url) async => throw const MediaHttpException(0),
          wait: (_) async {},
          now: () => DateTime(2026, 12, 24, 9),
        );
    final library = open();
    await library.addChannel(const MusicChannel(chatId: 1, title: 'Mixtapes'));
    await library.readTags();

    final evenings = await library.createPlaylist('Evenings');
    expect(await library.addToPlaylist(evenings, songs[2]), isTrue);
    expect(await library.addToPlaylist(evenings, songs[2]), isFalse);
    await library.addToPlaylist(evenings, songs[0]);
    await library.renamePlaylist(evenings, 'Late');

    for (var i = 0; i < 6; i++) {
      await library.recordPlay(songs[7]);
    }
    await library.recordPlay(songs[3]);
    await library.setLiked(songs[7], true);
    expect([for (final t in library.recentlyPlayed) t.title],
        ['Song 4', 'Song 8']);
    expect(library.dailyMix, hasLength(30));
    expect(library.dailyMix.first.title, 'Song 8');
    expect(library.yourMix, hasLength(40));

    final reopened = open();
    await reopened.load();
    final late = reopened.playlists.single;
    expect(late.name, 'Late');
    expect([for (final t in reopened.tracksOf(late)) t.title],
        ['Song 3', 'Song 1']);
    expect(reopened.recentlyPlayed.first.title, 'Song 4');
    expect([for (final t in reopened.dailyMix) t.id],
        [for (final t in library.dailyMix) t.id]);
    await reopened.removeFromPlaylist(late, songs[2]);
    await reopened.deletePlaylist(late);
    expect(reopened.playlists, isEmpty);
  });

  test('lyrics are read timed or plain', () {
    final timed = parseLyrics(jsonEncode({
      'plainLyrics': 'one\ntwo',
      'syncedLyrics': '[00:12.50] one\n[01:02.00][02:10.00] two\n[00:20] ',
    }))!;
    expect(timed.synced, isTrue);
    expect([for (final l in timed.lines) l.text], ['one', '', 'two', 'two']);
    expect(timed.lines.first.at, const Duration(milliseconds: 12500));
    expect(timed.lineAt(const Duration(seconds: 5)), -1);
    expect(timed.lineAt(const Duration(seconds: 70)), 2);
    final plain = parseLyrics(jsonEncode({'plainLyrics': 'one\ntwo'}))!;
    expect(plain.synced, isFalse);
    expect(plain.lines, hasLength(2));
    expect(parseLyrics(jsonEncode({'instrumental': true})), isNull);
    expect(parseLyrics('<html>'), isNull);
    expect(
      parseLyricsSearch(jsonEncode([
        {'plainLyrics': 'plain'},
        {'syncedLyrics': '[00:01.00] timed'},
      ]))!
          .synced,
      isTrue,
    );
    expect(parseLyricsSearch('[]'), isNull);
    final url = lyricsUrl(_track(1, 'Low Tide'));
    expect(url.queryParameters['track_name'], 'Low Tide');
    expect(url.queryParameters['duration'], '200');
  });

  test('playlist links are recognised and their songs matched', () async {
    expect(
      parsePlaylistLink('https://open.spotify.com/intl-de/album/abc123?si=x')!
          .url
          .toString(),
      'https://open.spotify.com/embed/album/abc123',
    );
    final youtube = parsePlaylistLink(
      'https://music.youtube.com/watch?v=xyz&list=PL_abc-123',
    )!;
    expect(youtube.site, PlaylistSite.youtube);
    expect(youtube.url.queryParameters['list'], 'PL_abc-123');
    expect(parsePlaylistLink('https://example.com/playlist/abc'), isNull);
    expect(parsePlaylistLink('https://open.spotify.com/track/abc'), isNull);
    expect(parsePlaylistLink('lowtide'), isNull);

    final spotify = parseImportedPlaylist(PlaylistSite.spotify, _spotifyPage)!;
    expect(spotify.name, 'Coastal');
    expect(spotify.songs.first.guesses.single.title, 'Harbour (Remastered)');

    final page = 'x<script>var ytInitialData = ${jsonEncode({
          'metadata': {
            'playlistMetadataRenderer': {'title': 'Videos'},
          },
          'contents': [
            {
              'lockupViewModel': {
                'metadata': {
                  'lockupMetadataViewModel': {
                    'title': {
                      'content': 'Mira Vale - Low Tide (Official Video)',
                    },
                    'metadata': {
                      'contentMetadataViewModel': {
                        'metadataRows': [
                          {
                            'metadataParts': [
                              {
                                'text': {'content': 'MiraValeVEVO'},
                              },
                            ],
                          },
                        ],
                      },
                    },
                  },
                },
              },
            },
            {
              'playlistVideoRenderer': {
                'title': {
                  'runs': [
                    {'text': 'Night Bus'},
                  ],
                },
                'shortBylineText': {
                  'runs': [
                    {'text': 'Otto Brandt - Topic'},
                  ],
                },
              },
            },
            {
              'playlistVideoRenderer': {
                'title': {
                  'runs': [
                    {'text': 'Somebody Else - Their Song'},
                  ],
                },
              },
            },
          ],
        })};</script>';
    final videos = parseImportedPlaylist(PlaylistSite.youtube, page)!;
    expect(videos.name, 'Videos');
    expect(videos.songs, hasLength(3));
    expect(parseImportedPlaylist(PlaylistSite.youtube, '<html>'), isNull);
    expect(parseImportedPlaylist(PlaylistSite.spotify, '<html>'), isNull);

    expect(matchKey('Low Tide (feat. Someone) [Live]'), 'low tide');
    expect(matchKey("Don't Stop — Now"), 'don t stop now');

    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final library = MusicLibrary(
      db: db,
      source: _FakeSource([
        _track(1, 'Low Tide'),
        _track(2, 'Night Bus', artist: 'Otto Brandt'),
        _track(3, 'Night Bus', artist: 'Another Band'),
      ]),
      fetch: (url) async => throw const MediaHttpException(0),
      wait: (_) async {},
    );
    await library.addChannel(const MusicChannel(chatId: 1, title: 'Mixtapes'));
    await library.readTags();
    final matched = library.matchImported(videos.songs);
    expect([for (final t in matched.found) t.messageId], [1, 2]);
    expect(matched.missing, ['Somebody Else - Their Song']);
  });

  test('YouTube Music playlists and likes sync into playlists', () async {
    const cookies = 'SID=a; SAPISID=secret/abc; HSID=b';
    expect(cookieValue(cookies, 'SAPISID'), 'secret/abc');
    expect(cookieValue(cookies, 'APISID'), isNull);
    // The time, then SHA-1 of "time SAPISID origin".
    expect(
      sapisidHash(cookies, DateTime.fromMillisecondsSinceEpoch(1700000000000)),
      'SAPISIDHASH 1700000000_'
      '${_sha1('1700000000 secret/abc https://music.youtube.com')}',
    );
    expect(sapisidHash('SID=a', DateTime(2026)), isNull);

    Map<String, Object?> row(String title, String artist) => {
          'musicResponsiveListItemRenderer': {
            'playlistItemData': {'videoId': 'v-$title'},
            'fixedColumns': [
              {
                'musicResponsiveListItemFixedColumnRenderer': {
                  'text': {
                    'runs': [
                      {'text': '3:22'},
                    ],
                  },
                },
              },
            ],
            'flexColumns': [
              for (final text in [title, artist])
                {
                  'musicResponsiveListItemFlexColumnRenderer': {
                    'text': {
                      'runs': [
                        {'text': text},
                      ],
                    },
                  },
                },
            ],
          },
        };
    Map<String, Object?> tile(String name, String id) => {
          'musicTwoRowItemRenderer': {
            'title': {
              'runs': [
                {'text': name},
              ],
            },
            'navigationEndpoint': {
              'browseEndpoint': {'browseId': id},
            },
          },
        };
    var signedIn = true;
    var roadTrip = [row('Night Bus', 'Otto Brandt'), row('Ember', 'Sena')];
    final asked = <String>[];
    Future<String> post(
        Uri url, Map<String, String> headers, String body) async {
      expect(headers['Cookie'], cookies);
      expect(headers['Authorization'], startsWith('SAPISIDHASH '));
      final request = jsonDecode(body) as Map<String, dynamic>;
      final id = (request['browseId'] ?? request['continuation']) as String;
      asked.add(id);
      if (!signedIn) {
        return jsonEncode({
          'responseContext': {
            'serviceTrackingParams': [
              {
                'params': [
                  {'key': 'logged_in', 'value': '0'},
                ],
              },
            ],
          },
        });
      }
      return jsonEncode(switch (id) {
        'FEmusic_liked_playlists' => {
            'items': [
              tile('New playlist', 'FEnew'),
              tile('Liked Music', 'VLLM'),
              tile('Road Trip', 'VLPLroad'),
            ],
          },
        'VLLM' => {
            'musicPlaylistShelfRenderer': {
              'contents': [
                row('Low Tide', 'Mira Vale & Friends'),
                {
                  'continuationItemRenderer': {
                    'continuationEndpoint': {
                      'continuationCommand': {'token': 'more-likes'},
                    },
                  },
                },
              ],
            },
            // Suggestions outside the shelf are not part of the playlist.
            'related': [row('Harbour', 'Mira Vale')],
          },
        'more-likes' => {
            'continuationItems': [row('Otto Brandt - Night Bus', '')],
          },
        'VLPLroad' => {
            'musicPlaylistShelfRenderer': {'contents': roadTrip},
          },
        _ => <String, Object?>{},
      });
    }

    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    MusicLibrary open() => MusicLibrary(
          db: db,
          source: _FakeSource([
            _track(1, 'Low Tide'),
            _track(2, 'Harbour'),
            _track(3, 'Night Bus', artist: 'Otto Brandt'),
          ]),
          fetch: (url) async => throw const MediaHttpException(0),
          wait: (_) async {},
          post: post,
        );
    final library = open();
    await library.addChannel(const MusicChannel(chatId: 1, title: 'Mixtapes'));
    await library.readTags();
    expect(library.ytConnected, isFalse);
    await library.connectYtMusic(cookies);

    final first = await library.syncYtMusic(likedName: 'Liked on YouTube');
    expect(
        asked, ['FEmusic_liked_playlists', 'VLLM', 'more-likes', 'VLPLroad']);
    expect(first, (playlists: 2, found: 3, total: 4));
    expect(
      {
        for (final p in library.playlists)
          p.name: [for (final t in library.tracksOf(p)) t.title],
      },
      {
        'Liked on YouTube': ['Low Tide', 'Night Bus'],
        // Ember is not in the library, so it streams from YouTube.
        'Road Trip': ['Night Bus', 'Ember'],
      },
    );
    expect(library.playlists.last.total, 2);
    final ember = library.tracksOf(library.playlists.last).last;
    expect(ember.isRemote, isTrue);
    expect(ember.id, 'yt:v-Ember');
    expect(ember.durationSeconds, 202);
    expect(ember.cover.url, 'https://i.ytimg.com/vi/v-Ember/hqdefault.jpg');
    expect(library.songs, hasLength(3), reason: 'not part of the library');

    // A stream address is taken only from YouTube's own servers.
    String player(List<Map<String, Object?>> formats) => jsonEncode({
          'streamingData': {'adaptiveFormats': formats},
        });
    expect(
      parseYtStream(
        player([
          {'mimeType': 'video/mp4', 'url': 'https://a.googlevideo.com/v'},
          {
            'mimeType': 'audio/webm; codecs="opus"',
            'bitrate': 160000,
            'url': 'https://a.googlevideo.com/opus',
          },
          {
            'mimeType': 'audio/mp4; codecs="mp4a.40.2"',
            'bitrate': 128000,
            'url': 'https://a.googlevideo.com/aac',
          },
          {
            'mimeType': 'audio/mp4',
            'bitrate': 999999,
            'signatureCipher': 's=x'
          },
          {
            'mimeType': 'audio/mp4',
            'bitrate': 999999,
            'url': 'https://evil.example/aac',
          },
        ]),
      ),
      'https://a.googlevideo.com/aac',
    );
    expect(parseYtStream(player(const [])), isNull);
    expect(parseYtStream('{"playabilityStatus":{"status":"ERROR"}}'), isNull);
    // Each client is asked in turn, as one visitor; YouTube's reason is
    // kept when none is given a stream.
    final clients = <String>[];
    Future<String> answer(
        Uri url, Map<String, String> headers, String body) async {
      if (url.path.endsWith('/visitor_id')) {
        return jsonEncode({
          'responseContext': {'visitorData': 'CgtVisitor'},
        });
      }
      final client =
          ((jsonDecode(body) as Map)['context'] as Map)['client'] as Map;
      clients.add('${client['clientName']} ${client['clientVersion']}');
      expect(headers['X-Goog-Visitor-Id'], 'CgtVisitor');
      expect(client['visitorData'], 'CgtVisitor');
      if (client['clientVersion'] == '1.02') {
        return jsonEncode({
          'playabilityStatus': {'status': 'LOGIN_REQUIRED', 'reason': 'Nope'},
        });
      }
      return player([
        {'mimeType': 'audio/mp4', 'url': 'https://a.googlevideo.com/aac'},
      ]);
    }

    expect(await YtStreams(post: answer).url('x'),
        'https://a.googlevideo.com/aac');
    expect(clients, ['VISIONOS 1.02', 'VISIONOS 1.06']);
    await expectLater(
      YtStreams(
        post: (url, headers, body) async => jsonEncode({
          'playabilityStatus': {'reason': 'Sign in to confirm'},
        }),
      ).url('x'),
      throwsA(
        isA<YtMusicException>()
            .having((e) => e.reason, 'reason', 'Sign in to confirm'),
      ),
    );

    // A second sync updates in place; a playlist made here is left alone.
    await library.createPlaylist('Mine');
    roadTrip = [row('Harbour', 'Mira Vale')];
    await library.syncYtMusic(likedName: 'Liked on YouTube');
    expect(library.playlists, hasLength(3));
    expect(
      library
          .tracksOf(library.playlists.firstWhere((p) => p.name == 'Road Trip'))
          .single
          .title,
      'Harbour',
    );

    // The sign-in survives a restart, and is refused once Google ends it.
    final reopened = open();
    await reopened.load();
    expect(reopened.ytConnected, isTrue);
    signedIn = false;
    await expectLater(
      reopened.syncYtMusic(likedName: 'Liked on YouTube'),
      throwsA(
        isA<YtMusicException>().having((e) => e.signedOut, 'signedOut', true),
      ),
    );
    expect(reopened.ytSyncing, isFalse);
    expect(reopened.playlists, hasLength(3), reason: 'nothing is lost');
    expect(
      reopened.tracksOf(reopened.playlists.first).first.title,
      'Low Tide',
    );

    await reopened.disconnectYtMusic();
    expect(reopened.ytConnected, isFalse);
    expect([for (final p in reopened.playlists) p.name], ['Mine']);
    final again = open();
    await again.load();
    expect(again.ytConnected, isFalse);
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

  test('YouTube Music search and radio give songs to play', () async {
    final search = {
      'musicResponsiveListItemRenderer': {
        'playlistItemData': {'videoId': 'abc'},
        'flexColumns': [
          for (final text in ['Ember', 'Mira Vale • Shoreline • 3:38'])
            {
              'musicResponsiveListItemFlexColumnRenderer': {
                'text': {
                  'runs': [
                    {'text': text},
                  ],
                },
              },
            },
        ],
      },
    };
    final found = parseYtSearch(search).single;
    expect(found.videoId, 'abc');
    expect(found.seconds, 218);
    expect(found.song.guesses.first, (title: 'Ember', artist: 'Mira Vale'));

    Map<String, Object?> runs(String text) => {
          'runs': [
            {'text': text},
          ],
        };
    final radio = parseYtRadio({
      'contents': [
        {
          'playlistPanelVideoRenderer': {
            'videoId': 'abc',
            'title': runs('Ember'),
            'longBylineText': runs('Mira Vale • Shoreline • 2024'),
            'lengthText': runs('3:38'),
          },
        },
        {
          'playlistPanelVideoRenderer': {
            'videoId': 'def',
            'title': runs('Low Tide'),
            'longBylineText': runs('Mira Vale, Ana & Co • Shoreline'),
            'lengthText': runs('1:02:03'),
          },
        },
        {
          'playlistPanelVideoRenderer': {'title': runs('No video')},
        },
      ],
    });
    expect([for (final s in radio) s.videoId], ['abc', 'def']);
    expect(radio.last.seconds, 3723);
    expect(radio.last.song.guesses.first.artist, 'Mira Vale');

    // A song the library has plays from Telegram, not from YouTube.
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final library = MusicLibrary(
      db: db,
      source: _FakeSource([_track(1, 'Low Tide'), _track(2, 'Harbour')]),
      fetch: (url) async => _answer(const []),
      wait: (_) async {},
    );
    addTearDown(library.dispose);
    await library.addChannel(const MusicChannel(chatId: 1, title: 'Mixtapes'));
    await library.lookUpAlbums();
    expect(library.fromYouTube(radio.last).isRemote, isFalse);
    final ember = library.fromYouTube(radio.first);
    expect(ember.id, 'yt:abc');
    // Liking a YouTube song keeps it.
    await library.setLiked(ember, true);
    expect(library.liked.map((t) => t.id), contains('yt:abc'));
    expect(library.search('low').single.title, 'Low Tide');
    await expectLater(
      ytSearch('x', post: (url, headers, body) async => 'no'),
      throwsA(isA<YtMusicException>()),
    );
  });

  test('a YouTube song streams from YouTube, the rest from Telegram', () async {
    const remote = Track(
      chatId: 0,
      messageId: 0,
      fileName: '',
      title: 'Ember',
      size: 0,
      videoId: 'abc',
    );
    final songs = [_track(1, 'One'), remote];
    final source = _FakeSource(songs);
    final engine = _FakeEngine();
    final asked = <String>[];
    final started = <String>[];
    final player = MusicPlayer(source: source, engine: engine)
      ..onStarted = ((track) => started.add(track.id))
      ..openRemote = (track) async {
        asked.add(track.videoId!);
        return MediaStreamHandle(
          url: 'https://a.googlevideo.com/aac',
          contentType: 'audio/mp4',
          stop: () async {},
        );
      };
    addTearDown(player.dispose);

    await player.playAll(songs);
    await engine.send(const MusicEnded());
    expect(source.opened, ['One']);
    expect(asked, ['abc']);
    expect(engine.played, ['One', 'Ember']);
    expect(started, ['music:1:1', 'yt:abc']);

    // A YouTube stream that breaks is asked for once more as a new
    // visitor, then given up on with the player's reason.
    var rerolled = 0;
    player.onRemoteFailed = () => rerolled++;
    await engine.send(const MusicFailed(reason: 'Stream refused (403)'));
    expect(asked, ['abc', 'abc']);
    expect(rerolled, 1);
    expect(player.failed, isFalse);
    await engine.send(const MusicFailed(reason: 'Stream refused (403)'));
    expect(asked, ['abc', 'abc']);
    expect(player.failed, isTrue);
    expect(player.failReason, 'Stream refused (403)');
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
        musicArtDirectoryProvider.overrideWithValue(null),
        ytMusicSignInProvider.overrideWithValue(() async => 'SAPISID=x'),
        ytMusicPostProvider.overrideWithValue((url, headers, body) async {
          if (url.path.endsWith('/search')) {
            return jsonEncode({
              'musicResponsiveListItemRenderer': {
                'playlistItemData': {'videoId': 'abc'},
                'flexColumns': [
                  for (final text in ['Tidewater', 'Ana Sol • 3:38'])
                    {
                      'musicResponsiveListItemFlexColumnRenderer': {
                        'text': {
                          'runs': [
                            {'text': text},
                          ],
                        },
                      },
                    },
                ],
              },
            });
          }
          if (url.path.endsWith('/player')) {
            return jsonEncode({
              'streamingData': {
                'adaptiveFormats': [
                  {
                    'mimeType': 'audio/mp4',
                    'url': 'https://a.googlevideo.com/aac',
                  },
                ],
              },
            });
          }
          final id = (jsonDecode(body) as Map)['browseId'];
          if (id == 'FEmusic_liked_playlists') {
            return jsonEncode({
              'musicTwoRowItemRenderer': {
                'title': {
                  'runs': [
                    {'text': 'Morning'},
                  ],
                },
                'navigationEndpoint': {
                  'browseEndpoint': {'browseId': 'VLPLmorning'},
                },
              },
            });
          }
          if (id != 'VLPLmorning') return '{}';
          return jsonEncode({
            'musicResponsiveListItemRenderer': {
              'flexColumns': [
                for (final text in ['Low Tide', 'Mira Vale'])
                  {
                    'musicResponsiveListItemFlexColumnRenderer': {
                      'text': {
                        'runs': [
                          {'text': text},
                        ],
                      },
                    },
                  },
              ],
            },
          });
        }),
        mediaTextFetchProvider.overrideWithValue((url) async {
          if (url.host == 'lrclib.net') {
            return jsonEncode({
              'syncedLyrics': '[00:01.00] Out with the tide\n'
                  '[00:30.00] Back with the moon',
            });
          }
          if (url.host == 'open.spotify.com') return _spotifyPage;
          throw const MediaHttpException(0);
        }),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-media')));
    await tester.pumpAndSettle();
    // Music lives in the side menu.
    await tester.tap(find.byKey(const ValueKey('media-menu')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('drawer-music')));
    await tester.tap(find.byKey(const ValueKey('drawer-music')));
    await tester.pumpAndSettle();

    // Nothing yet: add the channel.
    expect(find.byKey(const ValueKey('music-search')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('music-sources')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('music-chat-1')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Home opens first, with today's mix; nothing was played yet.
    expect(find.byKey(const ValueKey('music-daily-mix')), findsOneWidget);
    expect(find.byKey(const ValueKey('music-recent-0')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('music-nav-library')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('music-tab-songs')));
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

    await tester.ensureVisible(
      find.byKey(const ValueKey('music-tab-artists')),
    );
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
    await tester.tap(find.byKey(const ValueKey('music-lyrics')));
    await pumpAWhile();
    expect(find.text('Out with the tide'), findsOneWidget);
    expect(find.text('Back with the moon'), findsOneWidget);
    await tester.tapAt(const Offset(200, 40));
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

    // A long press adds the song to a new playlist.
    await tester.longPress(find.byKey(const ValueKey('music-track-music:1:1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('music-menu-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('music-add-new')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('music-playlist-name')),
      'Evenings',
    );
    await tester.tap(find.byKey(const ValueKey('music-playlist-save')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('music-tab-playlists')),
    );
    await tester.tap(find.byKey(const ValueKey('music-tab-playlists')));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('music-playlist-Evenings')), findsOneWidget);

    // A Spotify link becomes a playlist of the songs the library has.
    await tester.tap(find.byKey(const ValueKey('music-playlist-import')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('music-import-link')),
      'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M?si=abc',
    );
    await tester.tap(find.byKey(const ValueKey('music-import-run')));
    await tester.pumpAndSettle();
    expect(find.text('Found 1 of 2 songs in your library'), findsOneWidget);
    expect(find.text('Sena Okoye - Ember'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('music-import-done')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('music-playlist-Coastal')),
      findsOneWidget,
    );

    // Signing in to YouTube Music syncs its playlists.
    await tester.tap(find.byKey(const ValueKey('music-accounts')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('music-yt-sign-in')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('music-yt-connected')), findsOneWidget);
    expect(
      find.text('1 playlists synced. 1 of 1 songs are in your library.'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('music-playlist-Morning')), findsOneWidget);

    // Home now remembers what was played.
    await tester.ensureVisible(find.byKey(const ValueKey('music-tab-home')));
    await tester.tap(find.byKey(const ValueKey('music-tab-home')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('music-recent-0')), findsOneWidget);

    // Searching also looks on YouTube Music; a result streams from there.
    await tester.tap(find.byKey(const ValueKey('music-search-toggle')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('music-search')), 'tide');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Low Tide'), findsWidgets);
    expect(find.text('Harbour'), findsNothing);
    expect(find.byKey(const ValueKey('music-yt-results')), findsOneWidget);
    await tester.tap(find.text('Tidewater'));
    await tester.pumpAndSettle();
    expect(engine.played.last, 'Tidewater');
    await stopUi(tester);
  });
}
