import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/tokens.dart';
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
          MaterialPageRoute<void>(builder: (_) => MediaFixScreen(item: item)),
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
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: OrbitColors.textSecondary);
    final results = _results ?? const <TitleInfo>[];
    Widget number(TextEditingController controller, String label) => Expanded(
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: label),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.mediaFixMatch)),
      body: ListView(
        padding: const EdgeInsets.all(OrbitSpacing.page),
        children: [
          Text(widget.item.fileName, style: text.titleSmall),
          if (widget.item.caption.trim().isNotEmpty)
            Text(
              widget.item.caption.trim(),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: muted,
            ),
          const SizedBox(height: OrbitSpacing.four),
          SegmentedButton<MediaKind>(
            segments: [
              ButtonSegment(
                value: MediaKind.movie,
                label: Text(l10n.mediaKindMovies),
              ),
              ButtonSegment(value: MediaKind.tv, label: Text(l10n.mediaKindTv)),
            ],
            selected: {_kind},
            onSelectionChanged: (selected) {
              setState(() {
                _kind = selected.single;
                _results = null;
              });
              _search();
            },
          ),
          const SizedBox(height: OrbitSpacing.three),
          TextField(
            key: const ValueKey('media-fix-query'),
            controller: _query,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              labelText: l10n.mediaSearchTitle,
              suffixIcon: IconButton(
                tooltip: l10n.mediaSearchTitle,
                icon: const Icon(Icons.search_rounded),
                onPressed: _search,
              ),
            ),
          ),
          if (_kind == MediaKind.tv) ...[
            const SizedBox(height: OrbitSpacing.three),
            Row(
              children: [
                number(_season, l10n.mediaSeasonField),
                const SizedBox(width: OrbitSpacing.three),
                number(_episode, l10n.mediaEpisodeField),
              ],
            ),
          ],
          const SizedBox(height: OrbitSpacing.three),
          if (_busy) const LinearProgressIndicator(),
          if (_message != null)
            Text(
              _message!,
              style: text.bodyMedium?.copyWith(color: OrbitColors.warning),
            ),
          for (final title in results)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: SizedBox(
                width: 40,
                height: 56,
                child: MediaArtwork(path: title.posterPath),
              ),
              title: Text(title.name),
              subtitle: Text(title.year?.toString() ?? ''),
              onTap: () => _pick(title),
            ),
        ],
      ),
    );
  }
}
