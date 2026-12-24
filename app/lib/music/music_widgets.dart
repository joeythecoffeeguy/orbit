import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/tokens.dart';
import 'music_metadata.dart';
import 'music_models.dart';
import 'music_now_playing_screen.dart';
import 'music_providers.dart';

/// `3:07` for a song, `1:02:45` for a long mix.
String formatTrackTime(Duration time) {
  final seconds = time.inSeconds;
  final two = (seconds % 60).toString().padLeft(2, '0');
  if (seconds < 3600) return '${seconds ~/ 60}:$two';
  final minutes = (seconds ~/ 60 % 60).toString().padLeft(2, '0');
  return '${seconds ~/ 3600}:$minutes:$two';
}

/// An album cover, or a plain tile when the album is unknown or has none.
class MusicCover extends StatelessWidget {
  const MusicCover({super.key, required this.albumId, this.radius});

  final String? albumId;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: OrbitColors.surfaceRaised,
      child: Center(
        child: Icon(Icons.music_note_rounded, color: OrbitColors.textSecondary),
      ),
    );
    final id = albumId;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius ?? OrbitRadii.small),
      child: AspectRatio(
        aspectRatio: 1,
        child: id == null
            ? placeholder
            : Image.network(
                coverUrl(id),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder,
              ),
      ),
    );
  }
}

/// One song in a list. Tapping it plays [tracks] from this song on.
class TrackTile extends ConsumerWidget {
  const TrackTile({super.key, required this.tracks, required this.index});

  final List<Track> tracks;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = tracks[index];
    final l10n = context.l10n;
    final isCurrent = ref.watch(
      musicPlayerProvider.select((p) => p.current?.id == track.id),
    );
    final artist =
        track.artist.isEmpty ? l10n.musicUnknownArtist : track.artist;
    final album = track.album;
    return ListTile(
      key: ValueKey('music-track-${track.id}'),
      leading: SizedBox(width: 48, child: MusicCover(albumId: track.albumId)),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: isCurrent
            ? TextStyle(color: Theme.of(context).colorScheme.primary)
            : null,
      ),
      subtitle: Text(
        album == null ? artist : '$artist · $album',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: track.durationSeconds > 0
          ? Text(formatTrackTime(Duration(seconds: track.durationSeconds)))
          : null,
      onTap: () => ref.read(musicPlayerProvider).playAll(tracks, start: index),
    );
  }
}

/// What is playing, pinned to the bottom of the music screens.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(musicPlayerProvider);
    final track = player.current;
    if (track == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final total = player.duration.inMilliseconds;
    return Material(
      key: const ValueKey('music-mini'),
      color: OrbitColors.surfaceRaised,
      child: SafeArea(
        top: false,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const MusicNowPlayingScreen(),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                minHeight: 2,
                value: total <= 0
                    ? 0
                    : (player.position.inMilliseconds / total).clamp(0.0, 1.0),
              ),
              ListTile(
                leading: SizedBox(
                  width: 44,
                  child: MusicCover(albumId: track.albumId),
                ),
                title: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  player.failed
                      ? l10n.musicCannotPlay
                      : track.artist.isEmpty
                          ? l10n.musicUnknownArtist
                          : track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: const ValueKey('music-mini-toggle'),
                      tooltip:
                          player.playing ? l10n.musicPause : l10n.musicPlay,
                      icon: Icon(
                        player.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      onPressed: player.toggle,
                    ),
                    IconButton(
                      tooltip: l10n.musicNext,
                      icon: const Icon(Icons.skip_next_rounded),
                      onPressed: player.next,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
