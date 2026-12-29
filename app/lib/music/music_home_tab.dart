// Ported from PixelMusic's Home screen: the Your Mix header, the Daily Mix
// card and Recently Played pills (GPL-3.0). See
// docs/THIRD_PARTY_NOTICES.md.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'music_list_screen.dart';
import 'music_models.dart';
import 'music_providers.dart';
import 'music_theme.dart';
import 'music_widgets.dart';

/// Home: a mix of the whole library, today's mix and what was played last.
class MusicHomeTab extends ConsumerWidget {
  const MusicHomeTab({super.key, this.header});

  /// Shown above everything else, scrolling with it.
  final Widget? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(musicLibraryProvider);
    final player = ref.read(musicPlayerProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final daily = library.dailyMix;
    final recent = library.recentlyPlayed;
    if (daily.isEmpty) {
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          if (header != null) header!,
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              library.busy ? '' : l10n.musicNoSongs,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: miniPlayerRoom),
      children: [
        if (header != null) header!,
        SizedBox(
          height: 224,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 24, left: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.musicYourMix,
                        style: roundedSans(64, FontWeight.w800, height: 0.97)
                            .copyWith(
                          color: scheme.onSurface,
                          fontVariations: const [
                            FontVariation('wght', 760),
                            FontVariation('ROND', 100),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 8, top: 6),
                        child: Text(
                          l10n.musicSongCount(library.tracks.length),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurface.withOpacity(0.7),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Tooltip(
                      message: l10n.musicShuffle,
                      child: Material(
                        color: scheme.tertiaryContainer,
                        elevation: 3,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: const ValueKey('music-your-mix'),
                          onTap: () => player.playAll(library.yourMix),
                          child: SizedBox.square(
                            dimension: 96,
                            child: Icon(
                              Icons.shuffle_rounded,
                              size: 36,
                              color: scheme.onTertiaryContainer,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _DailyMix(songs: daily),
        ),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.musicRecentlyPlayed,
                    style: roundedSans(22, FontWeight.w600)
                        .copyWith(color: scheme.onSurface),
                  ),
                ),
                SizedBox(
                  width: 64,
                  height: 40,
                  child: IconButton.filled(
                    key: const ValueKey('music-recent-play'),
                    tooltip: l10n.musicPlay,
                    style: IconButton.styleFrom(
                      backgroundColor: scheme.surfaceContainerHigh,
                      foregroundColor: scheme.secondary,
                    ),
                    iconSize: 18,
                    icon: const Icon(Icons.play_arrow_rounded),
                    onPressed: () => player.playAll(recent),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            // Two rows of 58 point pills, 8 apart.
            height: 124,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: (recent.length + 1) ~/ 2,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, column) => Column(
                children: [
                  _RecentPill(tracks: recent, index: column * 2),
                  const SizedBox(height: 8),
                  if (column * 2 + 1 < recent.length)
                    _RecentPill(tracks: recent, index: column * 2 + 1),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The Daily Mix card: a gradient header with three covers, the first songs
/// and a button to the whole mix.
class _DailyMix extends ConsumerWidget {
  const _DailyMix({required this.songs});

  final List<Track> songs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final player = ref.read(musicPlayerProvider);
    final shown = songs.take(4).toList();
    final covers = songs.take(3).toList();
    return Material(
      color: scheme.surfaceContainer,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      child: Column(
        children: [
          InkWell(
            key: const ValueKey('music-daily-mix'),
            onTap: () => player.playAll(songs),
            child: Container(
              height: 80,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [scheme.primary, scheme.tertiary],
                ),
              ),
              padding: const EdgeInsets.only(left: 22, right: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.musicDailyMix,
                          style: roundedSans(22, FontWeight.w800, spacing: 1)
                              .copyWith(color: scheme.onPrimary),
                        ),
                        Text(
                          l10n.musicBasedOnHistory,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onPrimary.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 48.0 + 32 * (covers.length - 1),
                    height: 52,
                    child: Stack(
                      children: [
                        for (var i = 0; i < covers.length; i++)
                          Positioned(
                            left: 32.0 * i,
                            top: 2,
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: scheme.surface,
                                  width: 2,
                                ),
                                borderRadius:
                                    BorderRadius.circular(i == 1 ? 24 : 16),
                              ),
                              child: MusicCover(
                                cover: covers[i].cover,
                                radius: i == 1 ? 22 : 14,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < shown.length; i++)
            TrackTile(tracks: songs, index: i),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                key: const ValueKey('music-daily-all'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(10),
                      bottom: Radius.circular(60),
                    ),
                  ),
                  textStyle: roundedSans(16, FontWeight.w500),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MusicListScreen(
                      title: l10n.musicDailyMix,
                      tracks: songs,
                    ),
                  ),
                ),
                child: Text(l10n.musicSeeAll),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A recently played song as a pill; squarer while it plays.
class _RecentPill extends ConsumerWidget {
  const _RecentPill({required this.tracks, required this.index});

  final List<Track> tracks;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = tracks[index];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isCurrent = ref.watch(
      musicPlayerProvider.select((p) => p.current?.id == track.id),
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: 184,
      height: 58,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(isCurrent ? 14 : 29),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('music-recent-$index'),
          onTap: () =>
              ref.read(musicPlayerProvider).playAll(tracks, start: index),
          child: Padding(
            padding: const EdgeInsets.only(left: 10, right: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 38,
                  child: MusicCover(cover: track.cover, radius: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onPrimaryContainer.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
