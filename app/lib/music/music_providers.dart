import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../main.dart';
import '../media/channel_source.dart';
import '../media/media_providers.dart';
import '../vault/vault_service.dart';
import 'music_library.dart';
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
  ),
);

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
    ..openRemote = (track) async => MediaStreamHandle(
          url: await ytStreamUrl(
            track.videoId!,
            post: ref.read(ytMusicPostProvider),
          ),
          contentType: 'audio/mp4',
          stop: () async {},
        ),
);

/// Talks to YouTube Music; replaced in tests.
final ytMusicPostProvider = Provider<JsonPost>((ref) => httpJsonPost);

/// Shows Google's sign-in page; replaced in tests.
final ytMusicSignInProvider = Provider<YtMusicSignIn>((ref) => ytMusicSignIn);
