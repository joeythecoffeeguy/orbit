// Ported from PixelMusic's song row, mini player and cover handling
// (GPL-3.0). See docs/THIRD_PARTY_NOTICES.md.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'music_metadata.dart';
import 'music_models.dart';
import 'music_now_playing_screen.dart';
import 'music_playlists.dart';
import 'music_providers.dart';
import 'music_theme.dart';

/// Room lists leave at the bottom for the floating mini player.
const miniPlayerRoom = 96.0;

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
  const MusicCover({
    super.key,
    required this.cover,
    this.radius = 10,
    this.aspectRatio = 1,
  });

  final Cover? cover;
  final double radius;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.music_note_rounded, color: scheme.onSurfaceVariant),
      ),
    );
    final file = cover?.file;
    final id = cover?.albumId;
    final url = cover?.url ?? (id == null ? null : coverUrl(id));
    final online = url == null
        ? placeholder
        : Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => placeholder,
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: file == null
            ? online
            : Image.file(
                File(file),
                fit: BoxFit.cover,
                // Small rows do not need the full picture in memory.
                cacheWidth: 600,
                errorBuilder: (_, __, ___) => online,
              ),
      ),
    );
  }
}

/// A round filled button, as in PixelMusic's headers.
class MusicRoundButton extends StatelessWidget {
  const MusicRoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton.filled(
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: scheme.surfaceContainerHigh,
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      icon: Icon(icon),
      onPressed: onPressed,
    );
  }
}

/// One song in a list. Tapping it plays [tracks] from this song on. The row
/// turns into a pill in the accent colour while its song plays.
class TrackTile extends ConsumerWidget {
  const TrackTile({
    super.key,
    required this.tracks,
    required this.index,
    this.onRemove,
  });

  final List<Track> tracks;
  final int index;

  /// Set inside a playlist: takes this song out of it.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = tracks[index];
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isCurrent = ref.watch(
      musicPlayerProvider.select((p) => p.current?.id == track.id),
    );
    final liked = ref.watch(
      musicLibraryProvider.select((library) => library.isLiked(track)),
    );
    final content = isCurrent ? scheme.onPrimaryContainer : scheme.onSurface;
    final artist =
        track.artist.isEmpty ? l10n.musicUnknownArtist : track.artist;
    final album = track.album;
    const move = Duration(milliseconds: 250);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: AnimatedContainer(
        duration: move,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color:
              isCurrent ? scheme.primaryContainer : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(isCurrent ? 50 : 22),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('music-track-${track.id}'),
            onTap: () =>
                ref.read(musicPlayerProvider).playAll(tracks, start: index),
            onLongPress: () =>
                showTrackMenu(context, ref, track, onRemove: onRemove),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 50,
                    child: MusicCover(
                      cover: track.cover,
                      radius: isCurrent ? 50 : 10,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontVariations: const [
                              FontVariation('wght', 600),
                              FontVariation('ROND', 100),
                            ],
                            color: content,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          track.isRemote
                              ? '$artist · YouTube'
                              : album == null
                                  ? artist
                                  : '$artist · $album',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: content.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox.square(
                    dimension: 36,
                    child: IconButton.filled(
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      tooltip: liked ? l10n.musicUnlike : l10n.musicLike,
                      style: IconButton.styleFrom(
                        backgroundColor: isCurrent
                            ? scheme.onPrimaryContainer
                            : scheme.surfaceContainerHigh,
                        foregroundColor:
                            isCurrent ? scheme.primaryContainer : content,
                      ),
                      icon: Icon(
                        liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                      ),
                      onPressed: () => ref
                          .read(musicLibraryProvider)
                          .setLiked(track, !liked),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What is playing, as a pill floating above the bottom of the screen in
/// the colours of the song's cover.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(musicPlayerProvider);
    final track = player.current;
    if (track == null) return const SizedBox.shrink();
    return MusicTheme(
      cover: track.cover,
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          final scheme = Theme.of(context).colorScheme;
          Widget button({
            required IconData icon,
            required String tooltip,
            required VoidCallback onPressed,
            required Color color,
            required Color iconColor,
            double corner = 18,
            Key? key,
          }) =>
              Tooltip(
                message: tooltip,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 36,
                  height: 36,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(corner),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      key: key,
                      onTap: onPressed,
                      child: Icon(icon, size: 22, color: iconColor),
                    ),
                  ),
                ),
              );
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Material(
                key: const ValueKey('music-mini'),
                color: scheme.primaryContainer,
                elevation: 3,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      fullscreenDialog: true,
                      builder: (_) => const MusicNowPlayingScreen(),
                    ),
                  ),
                  child: SizedBox(
                    height: 64,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 10, right: 12),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: MusicCover(
                              cover: track.cover,
                              radius: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: roundedSans(
                                    15,
                                    FontWeight.w600,
                                    spacing: -0.2,
                                  ).copyWith(color: scheme.onPrimaryContainer),
                                ),
                                Text(
                                  player.failed
                                      ? l10n.musicCannotPlay
                                      : track.artist.isEmpty
                                          ? l10n.musicUnknownArtist
                                          : track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      roundedSans(13, FontWeight.w400).copyWith(
                                    color: scheme.onPrimaryContainer
                                        .withOpacity(0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          button(
                            icon: Icons.skip_previous_rounded,
                            tooltip: l10n.musicPrevious,
                            onPressed: player.previous,
                            color: scheme.onPrimary,
                            iconColor: scheme.primary,
                          ),
                          const SizedBox(width: 8),
                          button(
                            key: const ValueKey('music-mini-toggle'),
                            icon: player.playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            tooltip: player.playing
                                ? l10n.musicPause
                                : l10n.musicPlay,
                            onPressed: player.toggle,
                            color: scheme.primary,
                            iconColor: scheme.onPrimary,
                            corner: player.playing ? 10 : 18,
                          ),
                          const SizedBox(width: 8),
                          button(
                            icon: Icons.skip_next_rounded,
                            tooltip: l10n.musicNext,
                            onPressed: player.next,
                            color: scheme.onPrimary,
                            iconColor: scheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A tab drawn as a pill, filled in the accent colour when selected.
class MusicPillTab extends StatelessWidget {
  const MusicPillTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weight = selected ? FontWeight.w700 : FontWeight.w500;
    return Padding(
      padding: const EdgeInsets.all(5),
      child: Semantics(
        selected: selected,
        button: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          clipBehavior: Clip.antiAlias,
          decoration: ShapeDecoration(
            color: selected ? scheme.primary : scheme.surface,
            shape: const StadiumBorder(),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: Text(
                  label.toUpperCase(),
                  style: roundedSans(15, weight, spacing: 0.1).copyWith(
                    color: selected
                        ? scheme.onPrimary
                        : scheme.onSurface.withOpacity(0.9),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
