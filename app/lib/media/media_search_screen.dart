import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/tokens.dart';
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
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const ValueKey('media-search-query'),
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
          decoration: InputDecoration(hintText: l10n.mediaSearch),
        ),
      ),
      body: ListView(
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.all(OrbitSpacing.page),
              child: Text(
                _message!,
                style: text.bodyMedium?.copyWith(color: OrbitColors.warning),
              ),
            ),
          if (_query.isNotEmpty && !_busy && _titles.isEmpty && files.isEmpty)
            ListTile(title: Text(l10n.mediaNoResults)),
          for (final title in _titles)
            ListTile(
              leading: SizedBox(
                width: 40,
                height: 56,
                child: MediaArtwork(path: title.posterPath),
              ),
              title: Text(title.name),
              subtitle: Text(
                [
                  if (title.year != null) '${title.year}',
                  title.kind == MediaKind.movie
                      ? l10n.mediaKindMovies
                      : l10n.mediaKindTv,
                  library.owns(title.key)
                      ? l10n.mediaInChannels
                      : l10n.mediaNotAdded,
                ].join(' · '),
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MediaDetailScreen(titleKey: title.key),
                ),
              ),
            ),
          if (files.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.all(OrbitSpacing.page),
              child: Text(l10n.mediaYourFiles, style: text.titleMedium),
            ),
            for (final item in files)
              ListTile(
                title: Text(item.fileName),
                trailing: FixMatchButton(item: item),
                onTap: () => playMediaItem(context, ref, item),
              ),
          ],
        ],
      ),
    );
  }
}
