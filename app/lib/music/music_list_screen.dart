import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/tokens.dart';
import 'music_models.dart';
import 'music_providers.dart';
import 'music_widgets.dart';

/// The songs of one album or one artist.
class MusicListScreen extends ConsumerWidget {
  const MusicListScreen({
    super.key,
    required this.title,
    required this.tracks,
    this.subtitle,
    this.albumId,
  });

  final String title;
  final String? subtitle;
  final List<Track> tracks;

  /// Set for an album, whose cover heads the page.
  final String? albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final player = ref.read(musicPlayerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      bottomNavigationBar: const MiniPlayer(),
      body: ListView.builder(
        itemCount: tracks.length + 1,
        itemBuilder: (context, row) {
          if (row > 0) return TrackTile(tracks: tracks, index: row - 1);
          return Padding(
            padding: const EdgeInsets.all(OrbitSpacing.page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (albumId != null)
                  Center(
                    child: SizedBox(
                      width: 200,
                      child: MusicCover(
                        albumId: albumId,
                        radius: OrbitRadii.medium,
                      ),
                    ),
                  ),
                const SizedBox(height: OrbitSpacing.three),
                Text(title, style: text.headlineSmall),
                Text(
                  [
                    if (subtitle != null) subtitle!,
                    l10n.musicSongCount(tracks.length),
                  ].join(' · '),
                  style: text.bodyMedium?.copyWith(
                    color: OrbitColors.textSecondary,
                  ),
                ),
                const SizedBox(height: OrbitSpacing.three),
                Row(
                  children: [
                    FilledButton.icon(
                      key: const ValueKey('music-list-play'),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(l10n.musicPlay),
                      onPressed: () => player.playAll(tracks),
                    ),
                    const SizedBox(width: OrbitSpacing.three),
                    FilledButton.tonalIcon(
                      icon: const Icon(Icons.shuffle_rounded),
                      label: Text(l10n.musicShuffle),
                      onPressed: () => player.playAll(tracks, shuffled: true),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
