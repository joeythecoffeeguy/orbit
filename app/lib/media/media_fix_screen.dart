import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../music/music_widgets.dart';
import 'media_models.dart';
import 'media_providers.dart';
import 'media_widgets.dart';
import 'title_parser.dart';
import 'tmdb_client.dart';

/// Opens [MediaFixScreen] for one file.
class FixMatchButton extends StatelessWidget {
  const FixMatchButton({super.key, required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: context.l10n.mediaFixMatch,
        icon: const Icon(Icons.edit_rounded),
        onPressed: () => Navigator.of(context).push(
          mediaRoute<void>(MediaFixScreen(item: item)),
        ),
      );
}

/// Picks the movie or show a file belongs to, by hand.
class MediaFixScreen extends ConsumerStatefulWidget {
  const MediaFixScreen({super.key, required this.item});

  final MediaItem item;

  @override
  ConsumerState<MediaFixScreen> createState() => _MediaFixScreenState();
}

class _MediaFixScreenState extends ConsumerState<MediaFixScreen> {
  late final ParsedTitle _parsed =
      parseMedia(widget.item.fileName, widget.item.caption);
  late final _query = TextEditingController(text: _parsed.title);
  late final _season = TextEditingController(
    text: '${widget.item.season ?? _parsed.season ?? ''}',
  );
  late final _episode = TextEditingController(
    text: '${widget.item.episode ?? _parsed.episode ?? ''}',
  );
  late MediaKind _kind = widget.item.season != null || _parsed.isEpisode
      ? MediaKind.tv
      : MediaKind.movie;
  List<TitleInfo>? _results;
  String? _message;
  bool _busy = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    if (_query.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _search());
    }
  }

  @override
  void dispose() {
    _query.dispose();
    _season.dispose();
    _episode.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _query.text.trim();
    if (!mounted || query.isEmpty) return;
    final request = ++_request;
    final l10n = context.l10n;
    final library = ref.read(mediaLibraryProvider);
    setState(() {
      _busy = true;
      _message = null;
    });
    List<TitleInfo>? results;
    String? message;
    try {
      results = await library.searchTitles(_kind, query);
      if (results == null) {
        message = l10n.mediaNeedToken;
      } else if (results.isEmpty) {
        message = l10n.mediaNoResults;
      }
    } on TmdbException catch (error) {
      message = error.badToken ? l10n.mediaBadToken : l10n.mediaOffline;
    }
    // A later search has already replaced this one.
    if (!mounted || request != _request) return;
    setState(() {
      _busy = false;
      _results = results;
      _message = message;
    });
  }

  Future<void> _pick(TitleInfo title) async {
    final season = int.tryParse(_season.text.trim());
    final episode = int.tryParse(_episode.text.trim());
    if (title.kind == MediaKind.tv && (season == null || episode == null)) {
      setState(() => _message = context.l10n.mediaNeedEpisode);
      return;
    }
    final navigator = Navigator.of(context);
    await ref.read(mediaLibraryProvider).fixMatch(
          widget.item,
          title,
          season: season,
          episode: episode,
        );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final results = _results ?? const <TitleInfo>[];
    final caption = widget.item.caption.trim();
    void choose(MediaKind kind) {
      if (kind == _kind) return;
      setState(() {
        _kind = kind;
        _results = null;
      });
      _search();
    }

    const side = EdgeInsets.symmetric(horizontal: 14);
    return MediaSheetScaffold(
      title: l10n.mediaFixMatch,
      busy: _busy,
      child: ListView(
        padding: const EdgeInsets.only(top: 18, bottom: 32),
        children: [
          Padding(
            padding: side,
            child: MediaCard(
              child: Row(
                children: [
                  const MediaBadge(Icons.movie_rounded),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.item.fileName,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (caption.isNotEmpty)
                          Text(
                            caption,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 8, 9, 4),
            child: Row(
              children: [
                MusicPillTab(
                  key: const ValueKey('media-fix-movie'),
                  label: l10n.mediaKindMovies.toUpperCase(),
                  selected: _kind == MediaKind.movie,
                  onTap: () => choose(MediaKind.movie),
                ),
                MusicPillTab(
                  key: const ValueKey('media-fix-tv'),
                  label: l10n.mediaKindTv.toUpperCase(),
                  selected: _kind == MediaKind.tv,
                  onTap: () => choose(MediaKind.tv),
                ),
              ],
            ),
          ),
          Padding(
            padding: side,
            child: MediaSearchField(
              key: const ValueKey('media-fix-query'),
              controller: _query,
              hint: l10n.mediaSearchTitle,
              onSubmitted: (_) => _search(),
            ),
          ),
          if (_kind == MediaKind.tv)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Row(
                children: [
                  Expanded(
                    child: MediaField(
                      controller: _season,
                      label: l10n.mediaSeasonField,
                      number: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MediaField(
                      controller: _episode,
                      label: l10n.mediaEpisodeField,
                      number: true,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                _message!,
                style:
                    theme.textTheme.bodyMedium?.copyWith(color: scheme.error),
              ),
            ),
          for (final title in results)
            MediaTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 52,
                  height: 76,
                  child: MediaArtwork(path: title.posterPath),
                ),
              ),
              title: title.name,
              subtitle: title.year?.toString(),
              trailing: const Padding(
                padding: EdgeInsets.only(right: 10),
                child: Icon(Icons.check_rounded),
              ),
              onTap: () => _pick(title),
            ),
        ],
      ),
    );
  }
}
