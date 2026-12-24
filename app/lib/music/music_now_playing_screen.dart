import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/tokens.dart';
import 'music_player.dart';
import 'music_providers.dart';
import 'music_widgets.dart';

/// The current song full screen: cover, position and the queue controls.
class MusicNowPlayingScreen extends ConsumerStatefulWidget {
  const MusicNowPlayingScreen({super.key});

  @override
  ConsumerState<MusicNowPlayingScreen> createState() =>
      _MusicNowPlayingScreenState();
}

class _MusicNowPlayingScreenState extends ConsumerState<MusicNowPlayingScreen> {
  /// Where the thumb is while it is being dragged.
  double? _dragMs;

  @override
  Widget build(BuildContext context) {
    final player = ref.watch(musicPlayerProvider);
    final library = ref.watch(musicLibraryProvider);
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final track = player.current;
    if (track == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.musicNoSongs)),
      );
    }
    final liked = library.isLiked(track);
    final total = player.duration.inMilliseconds.toDouble();
    final at = (_dragMs ?? player.position.inMilliseconds.toDouble())
        .clamp(0.0, total <= 0 ? 0.0 : total);
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            key: const ValueKey('music-like'),
            tooltip: liked ? l10n.musicUnlike : l10n.musicLike,
            icon: Icon(
              liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: liked ? scheme.primary : null,
            ),
            onPressed: () => library.setLiked(track, !liked),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: OrbitSpacing.six),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: MusicCover(
                      albumId: track.albumId,
                      radius: OrbitRadii.large,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: OrbitSpacing.five),
              Text(
                track.title,
                key: const ValueKey('music-now-title'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: text.headlineSmall,
              ),
              const SizedBox(height: OrbitSpacing.one),
              Text(
                [
                  track.artist.isEmpty ? l10n.musicUnknownArtist : track.artist,
                  if (track.album != null) track.album!,
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  color: OrbitColors.textSecondary,
                ),
              ),
              if (player.failed)
                Padding(
                  padding: const EdgeInsets.only(top: OrbitSpacing.two),
                  child: Text(
                    l10n.musicCannotPlay,
                    style: text.bodyMedium?.copyWith(color: scheme.error),
                  ),
                ),
              const SizedBox(height: OrbitSpacing.three),
              Slider(
                key: const ValueKey('music-seek'),
                value: at,
                max: total <= 0 ? 1 : total,
                onChanged: total <= 0
                    ? null
                    : (value) => setState(() => _dragMs = value),
                onChangeEnd: (value) {
                  setState(() => _dragMs = null);
                  player.seek(Duration(milliseconds: value.round()));
                },
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: OrbitSpacing.four),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(formatTrackTime(Duration(milliseconds: at.round()))),
                    Text(formatTrackTime(player.duration)),
                  ],
                ),
              ),
              const SizedBox(height: OrbitSpacing.two),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    key: const ValueKey('music-shuffle-toggle'),
                    tooltip: l10n.musicShuffle,
                    isSelected: player.shuffle,
                    color: player.shuffle ? scheme.primary : null,
                    icon: const Icon(Icons.shuffle_rounded),
                    onPressed: player.toggleShuffle,
                  ),
                  IconButton(
                    key: const ValueKey('music-previous'),
                    tooltip: l10n.musicPrevious,
                    iconSize: 36,
                    icon: const Icon(Icons.skip_previous_rounded),
                    onPressed: player.previous,
                  ),
                  IconButton.filled(
                    key: const ValueKey('music-toggle'),
                    tooltip: player.playing ? l10n.musicPause : l10n.musicPlay,
                    iconSize: 44,
                    icon: player.buffering && !player.playing
                        ? const SizedBox.square(
                            dimension: 44,
                            child: Padding(
                              padding: EdgeInsets.all(8),
                              child: CircularProgressIndicator(strokeWidth: 3),
                            ),
                          )
                        : Icon(
                            player.playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                    onPressed: player.toggle,
                  ),
                  IconButton(
                    key: const ValueKey('music-next'),
                    tooltip: l10n.musicNext,
                    iconSize: 36,
                    icon: const Icon(Icons.skip_next_rounded),
                    onPressed: player.next,
                  ),
                  IconButton(
                    key: const ValueKey('music-repeat'),
                    tooltip: l10n.musicRepeat,
                    isSelected: player.repeat != RepeatMode.off,
                    color:
                        player.repeat != RepeatMode.off ? scheme.primary : null,
                    icon: Icon(
                      player.repeat == RepeatMode.one
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded,
                    ),
                    onPressed: player.cycleRepeat,
                  ),
                ],
              ),
              const SizedBox(height: OrbitSpacing.six),
            ],
          ),
        ),
      ),
    );
  }
}
