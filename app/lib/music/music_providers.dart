import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../media/channel_source.dart';
import '../media/media_providers.dart';
import 'music_library.dart';
import 'music_player.dart';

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
  ),
);

/// Talks to the playback service; replaced in tests.
final musicEngineProvider =
    Provider<MusicEngine>((ref) => ServiceMusicEngine());

final musicPlayerProvider = ChangeNotifierProvider<MusicPlayer>(
  (ref) => MusicPlayer(
    source: _source(ref),
    engine: ref.watch(musicEngineProvider),
  ),
);
