// The lyrics sheet follows PixelMusic's (GPL-3.0): the sung line bold, the
// rest dimmed, tap a line to jump to it. See docs/THIRD_PARTY_NOTICES.md.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../media/media_extras.dart';
import '../media/media_providers.dart';
import 'lyrics.dart';
import 'music_models.dart';
import 'music_providers.dart';
import 'music_theme.dart';

/// The lyrics of the song with this id; null when LRCLIB has none.
final lyricsProvider = FutureProvider.family<Lyrics?, String>((ref, id) async {
  final player = ref.read(musicPlayerProvider);
  final Track? track = player.queue.where((t) => t.id == id).firstOrNull;
  if (track == null || track.title.isEmpty || track.artist.isEmpty) return null;
  final fetch = ref.read(mediaTextFetchProvider);
  try {
    final exact = parseLyrics(await fetch(lyricsUrl(track)));
    if (exact != null) return exact;
  } on MediaHttpException catch (error) {
    // 404 is LRCLIB's "no such song"; a search may still find it.
    if (error.status != 404) rethrow;
  }
  return parseLyricsSearch(await fetch(lyricsSearchUrl(track)));
});

void showLyrics(BuildContext context) {
  final theme = Theme.of(context);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: theme.colorScheme.surfaceContainerLow,
    builder: (_) => Theme(
      data: theme,
      child: const FractionallySizedBox(
        heightFactor: 0.86,
        child: _LyricsSheet(),
      ),
    ),
  );
}

class _LyricsSheet extends ConsumerStatefulWidget {
  const _LyricsSheet();

  @override
  ConsumerState<_LyricsSheet> createState() => _LyricsSheetState();
}

class _LyricsSheetState extends ConsumerState<_LyricsSheet> {
  var _keys = <GlobalKey>[];
  var _shown = -1;

  void _follow(int line) {
    if (line == _shown || line < 0 || line >= _keys.length) return;
    _shown = line;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _keys[line].currentContext;
      if (target == null || !mounted) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.35,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final track = ref.watch(musicPlayerProvider.select((p) => p.current));
    if (track == null) return const SizedBox.shrink();
    final lyrics = ref.watch(lyricsProvider(track.id));
    Widget message(String text) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              text,
              key: const ValueKey('music-lyrics-none'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: roundedSans(18, FontWeight.w600)
                    .copyWith(color: scheme.onSurface),
              ),
              Text(
                track.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        Expanded(
          child: lyrics.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => message(l10n.musicNoLyrics),
            data: (found) {
              if (found == null) return message(l10n.musicNoLyrics);
              if (_keys.length != found.lines.length) {
                _keys = [for (final _ in found.lines) GlobalKey()];
                _shown = -1;
              }
              final current = found.lineAt(
                ref.watch(musicPlayerProvider.select((p) => p.position)),
              );
              _follow(current);
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < found.lines.length; i++)
                      InkWell(
                        key: _keys[i],
                        borderRadius: BorderRadius.circular(12),
                        onTap: found.lines[i].at == null
                            ? null
                            : () => ref
                                .read(musicPlayerProvider)
                                .seek(found.lines[i].at!),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Text(
                            found.lines[i].text.isEmpty
                                ? '♪'
                                : found.lines[i].text,
                            key: ValueKey('music-lyric-$i'),
                            style: roundedSans(
                              24,
                              i == current || !found.synced
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              height: 1.25,
                            ).copyWith(
                              color: i == current || !found.synced
                                  ? scheme.onSurface
                                  : scheme.onSurface.withOpacity(0.45),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    Text(
                      l10n.musicLyricsAttribution,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
