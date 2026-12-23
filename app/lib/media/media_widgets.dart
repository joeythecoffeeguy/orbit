import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/orbit_icons.dart';
import '../ui/tokens.dart';
import 'media_models.dart';
import 'media_providers.dart';
import 'tmdb_client.dart';

/// Artwork from TMDB, or a calm block while it is missing.
class MediaArtwork extends StatelessWidget {
  const MediaArtwork({super.key, required this.path, this.size = 'w342'});

  final String? path;
  final String size;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: OrbitColors.surfaceRaised,
      child: Center(
        child: OrbitIcon(OrbitGlyph.play, color: OrbitColors.textSecondary),
      ),
    );
    final url = tmdbImageUrl(path, size: size);
    if (url == null) return placeholder;
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

/// Poster, name and year. A title that is not in the library is dimmed.
class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.title,
    required this.owned,
    required this.onTap,
    this.watched = false,
  });

  static const width = 128.0;

  final TitleInfo title;
  final bool owned;
  final bool watched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final year = title.year?.toString() ?? '';
    return Semantics(
      button: true,
      label: owned ? title.name : '${title.name}, ${l10n.mediaNotAdded}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(OrbitRadii.medium),
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(OrbitRadii.tile),
                child: SizedBox(
                  height: 188,
                  width: width,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(
                        opacity: owned ? 1 : 0.32,
                        child: MediaArtwork(path: title.posterPath),
                      ),
                      if (watched)
                        Positioned(
                          right: OrbitSpacing.two,
                          top: OrbitSpacing.two,
                          child: Icon(
                            Icons.check_circle_rounded,
                            color: OrbitColors.success,
                            semanticLabel: l10n.mediaWatched,
                          ),
                        ),
                      if (!owned)
                        Positioned(
                          left: OrbitSpacing.two,
                          bottom: OrbitSpacing.two,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: OrbitColors.toastBackground,
                              borderRadius:
                                  BorderRadius.circular(OrbitSpacing.two),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: OrbitSpacing.two,
                                vertical: OrbitSpacing.one,
                              ),
                              child: Text(
                                l10n.mediaNotAdded,
                                style: text.labelSmall?.copyWith(
                                  color: OrbitColors.toastForeground,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: OrbitSpacing.two),
              Text(
                title.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall?.copyWith(
                  color: owned
                      ? OrbitColors.textPrimary
                      : OrbitColors.textSecondary,
                ),
              ),
              Text(
                year,
                style:
                    text.bodySmall?.copyWith(color: OrbitColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ticks or unticks one movie or episode.
class WatchedButton extends ConsumerWidget {
  const WatchedButton({super.key, required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(mediaLibraryProvider);
    final watched = library.isWatched(item);
    final l10n = context.l10n;
    return IconButton(
      tooltip: watched ? l10n.mediaMarkUnwatched : l10n.mediaMarkWatched,
      icon: Icon(
        watched
            ? Icons.check_circle_rounded
            : Icons.check_circle_outline_rounded,
        color: watched ? OrbitColors.success : null,
      ),
      onPressed: () => library.setWatched(item, !watched),
    );
  }
}

String formatRemaining(AppLocalizations l10n, int milliseconds) {
  final minutes = (milliseconds / 60000).ceil();
  return l10n.mediaTimeLeft(
    minutes >= 60
        ? '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m'
        : '${minutes}m',
  );
}
