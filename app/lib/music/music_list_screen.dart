// Laid out after PixelMusic's album and artist pages (GPL-3.0). See
// docs/THIRD_PARTY_NOTICES.md.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'music_home_screen.dart';
import 'music_models.dart';
import 'music_providers.dart';
import 'music_theme.dart';
import 'music_widgets.dart';

/// The songs of one album or one artist. An album's page takes the colours
/// of its cover.
class MusicListScreen extends StatelessWidget {
  const MusicListScreen({
    super.key,
    required this.title,
    required this.tracks,
    this.subtitle,
    this.cover,
    this.actions = const [],
    this.onRemove,
  });

  final String title;
  final String? subtitle;
  final List<Track> tracks;

  /// Set for an album, whose cover heads the page.
  final Cover? cover;

  /// Buttons at the end of the header.
  final List<Widget> actions;

  /// Set for a playlist: takes the song at an index out of it.
  final void Function(int index)? onRemove;

  @override
  Widget build(BuildContext context) => MusicTheme(
        cover: cover,
        child: Builder(builder: _page),
      );

  Widget _page(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final header = Color.alphaBlend(
      scheme.primaryContainer.withOpacity(0.4),
      scheme.surface,
    );
    return Scaffold(
      backgroundColor: header,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 14, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip:
                            MaterialLocalizations.of(context).backButtonTooltip,
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      if (cover != null) ...[
                        SizedBox(
                          width: 84,
                          child: MusicCover(cover: cover, radius: 18),
                        ),
                        const SizedBox(width: 14),
                      ] else
                        const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: roundedSans(28, FontWeight.w800)
                                  .copyWith(color: scheme.primary),
                            ),
                            Text(
                              [
                                if (subtitle != null) subtitle!,
                                l10n.musicSongCount(tracks.length),
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ...actions,
                    ],
                  ),
                ),
                Expanded(
                  child: Material(
                    color: scheme.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: const RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(34)),
                    ),
                    child: Consumer(
                      builder: (context, ref, _) => ListView.builder(
                        padding: const EdgeInsets.only(
                          top: 12,
                          bottom: miniPlayerRoom,
                        ),
                        itemCount: tracks.length + 1,
                        itemBuilder: (context, row) {
                          if (row > 0) {
                            return TrackTile(
                              tracks: tracks,
                              index: row - 1,
                              onRemove: onRemove == null
                                  ? null
                                  : () => onRemove!(row - 1),
                            );
                          }
                          final player = ref.read(musicPlayerProvider);
                          return MusicActionRow(
                            onShuffle: () =>
                                player.playAll(tracks, shuffled: true),
                            onPlay: () => player.playAll(tracks),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Positioned(left: 0, right: 0, bottom: 0, child: MiniPlayer()),
        ],
      ),
    );
  }
}
