import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart';
import '../main.dart';
import '../media/channel_source.dart';
import '../media/media_providers.dart';
import '../transfers/foreground_service.dart';
import '../vault/vault_service.dart';
import 'music_library.dart';
import 'music_models.dart';
import 'music_player.dart';
import 'ytmusic.dart';

MusicSource _source(Ref ref) {
  final source = ref.watch(mediaChannelSourceProvider);
  if (source is! MusicSource) throw StateError('Music needs a Telegram vault');
  return source as MusicSource;
}

final musicLibraryProvider = ChangeNotifierProvider<MusicLibrary>(
  (ref) => MusicLibrary(
    db: ref.watch(databaseProvider),
    source: _source(ref),
    fetch: ref.watch(mediaTextFetchProvider),
    artDirectory: ref.watch(musicArtDirectoryProvider),
    post: ref.watch(ytMusicPostProvider),
    hold: ref.watch(musicBackgroundHoldProvider),
    progressText: fallbackLocalizations().musicReadingTags,
  ),
);

/// Keeps the app reading song details after it leaves the screen, behind
/// a notification; replaced in tests.
final musicBackgroundHoldProvider = Provider<BackgroundHold>(
  (ref) => (text) => text == null
      ? releaseForeground('music')
      : holdForeground(
          'music',
          title: fallbackLocalizations().musicSyncNotification,
          text: text,
        ),
);

/// Songs on YouTube Music for a search, without the ones the library has.
final ytSearchProvider =
    FutureProvider.autoDispose.family<List<Track>, String>((ref, query) async {
  final library = ref.read(musicLibraryProvider);
  try {
    final found = await ytSearch(query, post: ref.watch(ytMusicPostProvider));
    final seen = <String>{};
    return [
      for (final song in found.map(library.fromYouTube))
        if (song.isRemote && seen.add(song.id)) song,
    ];
  } on Object {
    // Offline, or YouTube answered something else: only the library shows.
    return const [];
  }
});

/// The radio YouTube Music builds around [track]: the song, then ones like
/// it. A song from Telegram is looked up on YouTube first. Empty when there
/// is none.
Future<List<Track>> ytRadioFor(WidgetRef ref, Track track) async {
  final post = ref.read(ytMusicPostProvider);
  final library = ref.read(musicLibraryProvider);
  try {
    var videoId = track.videoId;
    if (videoId == null) {
      final found = await ytSearch(
        '${track.artist} ${track.title}'.trim(),
        post: post,
      );
      videoId = found.firstOrNull?.videoId;
    }
    if (videoId == null) return const [];
    final songs = (await ytRadio(videoId, post: post)).map(library.fromYouTube);
    final seen = {track.id};
    return [
      track,
      for (final song in songs)
        if (seen.add(song.id)) song,
    ];
  } on Object {
    return const [];
  }
}

Future<Directory> _artDirectory() async =>
    Directory('${(await getApplicationSupportDirectory()).path}/music_art');

/// Where covers read from song files are kept; replaced in tests.
final musicArtDirectoryProvider =
    Provider<Future<Directory> Function()?>((ref) => _artDirectory);

/// Talks to the playback service; replaced in tests.
final musicEngineProvider =
    Provider<MusicEngine>((ref) => ServiceMusicEngine());

final musicPlayerProvider = ChangeNotifierProvider<MusicPlayer>(
  (ref) => MusicPlayer(
    source: _source(ref),
    engine: ref.watch(musicEngineProvider),
  )
    ..onStarted = ref.read(musicLibraryProvider).recordPlay
    ..onRemoteFailed = ref.read(ytStreamsProvider).reroll
    ..openRemote = (track) async => MediaStreamHandle(
          url: await ref.read(ytStreamsProvider).url(track.videoId!),
          contentType: 'audio/mp4',
          stop: () async {},
        ),
);

/// Finds YouTube's stream addresses.
final ytStreamsProvider = Provider<YtStreams>(
  (ref) => YtStreams(post: ref.watch(ytMusicPostProvider)),
);

/// Talks to YouTube Music; replaced in tests.
final ytMusicPostProvider = Provider<JsonPost>((ref) => httpJsonPost);

/// Shows Google's sign-in page; replaced in tests.
final ytMusicSignInProvider = Provider<YtMusicSignIn>((ref) => ytMusicSignIn);
