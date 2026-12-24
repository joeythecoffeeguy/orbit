import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'media_detail_screen.dart';
import 'media_fix_screen.dart';
import 'media_models.dart';
import 'media_providers.dart';
import 'media_widgets.dart';
import 'tmdb_client.dart';

/// Finds a movie or show on TMDB and says whether the channels have it, and
/// finds files by name or caption.
class MediaSearchScreen extends ConsumerStatefulWidget {
  const MediaSearchScreen({super.key});

  @override
  ConsumerState<MediaSearchScreen> createState() => _MediaSearchScreenState();
}

class _MediaSearchScreenState extends ConsumerState<MediaSearchScreen> {
  String _query = '';
  List<TitleInfo> _titles = const [];
  String? _message;
  bool _busy = false;
  int _request = 0;

  Future<void> _search(String input) async {
    final query = input.trim();
    if (query.isEmpty) return;
    final request = ++_request;
    final l10n = context.l10n;
    final library = ref.read(mediaLibraryProvider);
    setState(() {
      _query = query;
      _busy = true;
      _message = null;
    });
    var titles = <TitleInfo>[];
    String? message;
    try {
      for (final kind in MediaKind.values) {
        titles.addAll(await library.searchTitles(kind, query) ?? const []);
      }
      if (!library.hasToken) message = l10n.mediaNeedToken;
    } on TmdbException catch (error) {
      message = error.badToken ? l10n.mediaBadToken : l10n.mediaOffline;
    }
    if (!mounted || request != _request) return;
    // Without TMDB the titles already in the library can still be found.
    if (titles.isEmpty) {
      titles = [
        for (final title in library.titles.values)
          if (title.name.toLowerCase().contains(query.toLowerCase())) title,
      ];
    }
    // What can be played comes first.
    titles = [
      ...titles.where((t) => library.owns(t.key)),
      ...titles.where((t) => !library.owns(t.key)),
    ];
    for (final title in titles) {
      library.remember(title);
    }
    setState(() {
      _busy = false;
      _titles = titles;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(mediaLibraryProvider);
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final needle = _query.toLowerCase();
    final files = needle.isEmpty
        ? const <MediaItem>[]
        : library.items
            .where(
              (i) => '${i.fileName} ${i.caption}'
                  .toLowerCase()
                  .replaceAll(RegExp(r'[._]'), ' ')
                  .contains(needle),
            )
            .take(50)
            .toList();
    final scheme = Theme.of(context).colorScheme;
    return MediaSheetScaffold(
      busy: _busy,
      header: MediaSearchField(
        key: const ValueKey('media-search-query'),
        hint: l10n.mediaSearch,
        autofocus: true,
        onSubmitted: _search,
      ),
      child: ListView(
        padding: const EdgeInsets.only(top: 18, bottom: 32),
        children: [
          if (_message != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                _message!,
                style: text.bodyMedium?.copyWith(color: scheme.error),
              ),
            ),
          if (_query.isEmpty)
            Padding(
              padding: const EdgeInsets.all(40),
              child: Icon(
                Icons.search_rounded,
                size: 64,
                color: scheme.onSurfaceVariant.withOpacity(0.4),
              ),
            ),
          if (_query.isNotEmpty && !_busy && _titles.isEmpty && files.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(l10n.mediaNoResults, textAlign: TextAlign.center),
            ),
          for (final title in _titles)
            Opacity(
              opacity: library.owns(title.key) ? 1 : 0.6,
              child: MediaTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 52,
                    height: 76,
                    child: MediaArtwork(path: title.posterPath),
                  ),
                ),
                title: title.name,
                subtitle: [
                  if (title.year != null) '${title.year}',
                  title.kind == MediaKind.movie
                      ? l10n.mediaKindMovies
                      : l10n.mediaKindTv,
                  library.owns(title.key)
                      ? l10n.mediaInChannels
                      : l10n.mediaNotAdded,
                ].join(' · '),
                trailing: const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.chevron_right_rounded),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MediaDetailScreen(titleKey: title.key),
                  ),
                ),
              ),
            ),
          if (files.isNotEmpty) ...[
            MediaSectionTitle(l10n.mediaYourFiles),
            for (final item in files)
              MediaTile(
                leading: const MediaBadge(Icons.play_arrow_rounded),
                title: item.fileName,
                trailing: FixMatchButton(item: item),
                onTap: () => playMediaItem(context, ref, item),
              ),
          ],
        ],
      ),
    );
  }
}
