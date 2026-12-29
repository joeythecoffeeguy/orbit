import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../music/music_theme.dart';
import '../music/music_widgets.dart';
import '../vault/playback_store.dart';
import '../viewer/media_view.dart';
import 'live_proxy.dart';
import 'live_tv.dart';
import 'media_providers.dart';
import 'media_server_screens.dart';
import 'media_widgets.dart';

String _problemText(BuildContext context, Object error) {
  final l10n = context.l10n;
  return switch (error is LiveTvException ? error.problem : null) {
    LiveTvProblem.needsLink => l10n.liveNeedsLink,
    LiveTvProblem.offline => l10n.liveOffline,
    _ => l10n.liveUnreadable,
  };
}

/// Live channels from the add-ons and playlists the user added.
class LiveTvScreen extends ConsumerStatefulWidget {
  const LiveTvScreen({super.key});

  @override
  ConsumerState<LiveTvScreen> createState() => _LiveTvScreenState();
}

class _LiveTvScreenState extends ConsumerState<LiveTvScreen> {
  static const _favourites = '';

  /// The chosen source's id, or [_favourites].
  String? _sourceId;
  LiveCatalog? _catalog;

  /// Every list of the add-on shown as one.
  bool _all = false;
  String? _genre;
  String? _group;
  String _query = '';
  final _search = TextEditingController();

  /// What an add-on catalog has answered so far.
  List<LiveChannel> _loaded = const [];
  bool _loading = false;
  bool _more = false;
  String? _message;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    final live = ref.read(liveTvProvider);
    unawaited(
      live.load().then((_) {
        if (!mounted) return;
        final first = live.liveSources.firstOrNull;
        if (first != null) _choose(first.id);
      }),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _choose(String sourceId) {
    final source = ref.read(liveTvProvider).sourceOf(sourceId);
    setState(() {
      _sourceId = sourceId;
      _all = (source?.catalogs.length ?? 0) > 1;
      _catalog = _all ? null : source?.catalogs.firstOrNull;
      _genre = null;
      _group = null;
      _query = '';
      _search.clear();
    });
    unawaited(_fetch());
  }

  /// Reads the chosen add-on catalog from the start, or its next page.
  Future<void> _fetch({bool next = false}) async {
    final source = ref.read(liveTvProvider).sourceOf(_sourceId ?? '');
    final catalog = _catalog;
    final request = ++_request;
    if (source == null || !source.isAddon || (catalog == null && !_all)) {
      setState(() {
        _loaded = const [];
        _loading = false;
        _more = false;
        _message = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _message = null;
      if (!next) _loaded = const [];
    });
    var found = const <LiveChannel>[];
    String? message;
    try {
      final live = ref.read(liveTvProvider);
      found = catalog == null
          ? await live.everything(source)
          : await live.channels(
              source,
              catalog,
              genre: _genre,
              search: catalog.searchable ? _query : null,
              skip: next ? _loaded.length : 0,
            );
    } on Object catch (error) {
      if (mounted) message = _problemText(context, error);
    }
    if (!mounted || request != _request) return;
    final known = {for (final c in _loaded) c.id};
    final fresh = [
      for (final c in found)
        if (known.add(c.id)) c,
    ];
    setState(() {
      _loading = false;
      _loaded = [..._loaded, ...fresh];
      _more = catalog != null && catalog.paged && fresh.isNotEmpty;
      _message = message;
    });
  }

  Future<void> _play(LiveSource source, LiveChannel channel) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _loading = true);
    var streams = const <LiveStream>[];
    String? problem;
    try {
      streams = await ref.read(liveTvProvider).streams(source, channel);
      if (streams.isEmpty) problem = l10n.liveNoStream;
    } on Object catch (error) {
      if (mounted) problem = _problemText(context, error);
    }
    if (!mounted) return;
    setState(() => _loading = false);
    if (problem != null) {
      messenger.showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => LivePlayerScreen(name: channel.name, streams: streams),
      ),
    );
  }

  Future<void> _openSources() async {
    await Navigator.of(context).push(
      mediaRoute<void>(const LiveSourcesScreen()),
    );
    if (!mounted) return;
    final live = ref.read(liveTvProvider);
    if (_sourceId == null || live.sourceOf(_sourceId!) == null) {
      final first = live.liveSources.firstOrNull;
      if (first != null) {
        _choose(first.id);
      } else {
        setState(() => _sourceId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(liveTvProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sources = live.liveSources;
    final favourites = live.favourites;
    final showFavourites = _sourceId == _favourites;
    final source = showFavourites ? null : live.sourceOf(_sourceId ?? '');

    // What to list, each channel with the source that plays it.
    var shown = <({LiveSource source, LiveChannel channel})>[];
    if (showFavourites) {
      shown = favourites;
    } else if (source != null && source.isAddon) {
      shown = [for (final c in _loaded) (source: source, channel: c)];
    } else if (source != null) {
      shown = [
        for (final c in source.channels)
          if (_group == null || c.group == _group) (source: source, channel: c),
      ];
    }
    final searchesRemotely =
        source != null && source.isAddon && (_catalog?.searchable ?? false);
    if (_query.isNotEmpty && !searchesRemotely) {
      final needle = _query.toLowerCase();
      shown = [
        for (final entry in shown)
          if (entry.channel.name.toLowerCase().contains(needle)) entry,
      ];
    }

    Widget row(List<Widget> children) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(children: children),
        );
    final genres = _catalog?.genres ?? const <String>[];
    final groups =
        source != null && !source.isAddon ? source.groups : const <String>[];

    return MediaSheetScaffold(
      title: l10n.liveTitle,
      busy: _loading,
      actions: [
        MusicRoundButton(
          key: const ValueKey('live-sources'),
          icon: Icons.add_rounded,
          tooltip: l10n.liveSources,
          onPressed: _openSources,
        ),
      ],
      child: sources.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(24, 56, 24, 32),
              children: [
                Icon(
                  Icons.live_tv_rounded,
                  size: 72,
                  color: scheme.onSurfaceVariant.withOpacity(0.5),
                ),
                const SizedBox(height: 18),
                Text(
                  l10n.liveEmpty,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 24),
                MediaPill(
                  key: const ValueKey('live-add-first'),
                  icon: Icons.add_rounded,
                  label: l10n.liveAddSource,
                  accent: true,
                  height: 64,
                  onPressed: _openSources,
                ),
              ],
            )
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 14),
                      if (sources.length > 1 || favourites.isNotEmpty)
                        row([
                          if (favourites.isNotEmpty)
                            MusicPillTab(
                              key: const ValueKey('live-favourites'),
                              label: l10n.liveFavourites.toUpperCase(),
                              selected: showFavourites,
                              onTap: () => _choose(_favourites),
                            ),
                          for (final s in sources)
                            MusicPillTab(
                              label: s.name.toUpperCase(),
                              selected: s.id == _sourceId,
                              onTap: () => _choose(s.id),
                            ),
                        ]),
                      if (source != null && source.catalogs.length > 1)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: row([
                            _Choice(
                              key: const ValueKey('live-everything'),
                              label: l10n.liveEverything,
                              selected: _all,
                              onTap: () {
                                setState(() {
                                  _all = true;
                                  _catalog = null;
                                  _genre = null;
                                });
                                unawaited(_fetch());
                              },
                            ),
                            for (final catalog in source.catalogs)
                              _Choice(
                                label: catalog.name,
                                selected: catalog == _catalog,
                                onTap: () {
                                  setState(() {
                                    _all = false;
                                    _catalog = catalog;
                                    _genre = null;
                                  });
                                  unawaited(_fetch());
                                },
                              ),
                          ]),
                        ),
                      if (genres.isNotEmpty || groups.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: row([
                            _Choice(
                              label: l10n.liveAll,
                              selected: _genre == null && _group == null,
                              quiet: true,
                              onTap: () {
                                setState(() => _genre = _group = null);
                                if (genres.isNotEmpty) unawaited(_fetch());
                              },
                            ),
                            for (final genre in genres)
                              _Choice(
                                label: genre,
                                selected: genre == _genre,
                                quiet: true,
                                onTap: () {
                                  setState(() => _genre = genre);
                                  unawaited(_fetch());
                                },
                              ),
                            for (final group in groups)
                              _Choice(
                                label: group,
                                selected: group == _group,
                                quiet: true,
                                onTap: () => setState(() => _group = group),
                              ),
                          ]),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                        child: MediaSearchField(
                          key: const ValueKey('live-search'),
                          controller: _search,
                          hint: l10n.liveSearch,
                          onChanged: searchesRemotely
                              ? null
                              : (text) => setState(() => _query = text.trim()),
                          onSubmitted: (text) {
                            setState(() => _query = text.trim());
                            if (searchesRemotely) unawaited(_fetch());
                          },
                        ),
                      ),
                      if (_message != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                          child: Text(
                            _message!,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: scheme.error),
                          ),
                        ),
                      if (shown.isEmpty && !_loading && _message == null)
                        Padding(
                          padding: const EdgeInsets.all(40),
                          child: Center(child: Text(l10n.liveNothing)),
                        ),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                  sliver: SliverLayoutBuilder(
                    builder: (context, box) {
                      // Pictures are 16:9 whatever the width of a column.
                      const gap = 10.0;
                      final columns =
                          (box.crossAxisExtent / 190).floor().clamp(2, 8);
                      final width =
                          (box.crossAxisExtent - gap * (columns - 1)) / columns;
                      return SliverGrid.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: gap,
                          mainAxisSpacing: gap,
                          mainAxisExtent: width * 9 / 16 +
                              18 +
                              MediaQuery.textScalerOf(context).scale(34),
                        ),
                        itemCount: shown.length,
                        itemBuilder: (context, index) {
                          final entry = shown[index];
                          return _ChannelCard(
                            key: ValueKey('live-channel-$index'),
                            channel: entry.channel,
                            favourite:
                                live.isFavourite(entry.source, entry.channel),
                            onTap: () => _play(entry.source, entry.channel),
                            onFavourite: () => live.toggleFavourite(
                              entry.source,
                              entry.channel,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(60, 0, 60, 32),
                    child: _more && !showFavourites
                        ? MediaPill(
                            key: const ValueKey('live-more'),
                            icon: Icons.expand_more_rounded,
                            label: l10n.liveMore,
                            height: 56,
                            onPressed:
                                _loading ? null : () => _fetch(next: true),
                          )
                        : const SizedBox(height: 8),
                  ),
                ),
              ],
            ),
    );
  }
}

/// A small pill for choosing a list or a group.
class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.quiet = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Second-level choices are drawn lighter than the lists above them.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = selected
        ? (quiet ? scheme.secondaryContainer : scheme.primaryContainer)
        : scheme.onSurface.withOpacity(quiet ? 0.06 : 0.11);
    final foreground = selected
        ? (quiet ? scheme.onSecondaryContainer : scheme.onPrimaryContainer)
        : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: background,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              label,
              style:
                  roundedSans(14, FontWeight.w700).copyWith(color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}

/// A channel's picture and name, with a heart for favourites. A channel
/// without a picture, or whose picture will not load, gets its name on a
/// coloured tile.
class _ChannelCard extends StatelessWidget {
  const _ChannelCard({
    super.key,
    required this.channel,
    required this.favourite,
    required this.onTap,
    required this.onFavourite,
  });

  final LiveChannel channel;
  final bool favourite;
  final VoidCallback onTap;
  final VoidCallback onFavourite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // The same channel always gets the same colour.
    final hue = (channel.name.hashCode % 360).toDouble();
    final top = HSLColor.fromAHSL(1, hue, 0.45, 0.36).toColor();
    final bottom = HSLColor.fromAHSL(1, (hue + 40) % 360, 0.5, 0.2).toColor();
    final named = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [top, bottom],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            channel.name,
            maxLines: 3,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: roundedSans(15, FontWeight.w800)
                .copyWith(color: Colors.white, height: 1.15),
          ),
        ),
      ),
    );
    final logo = channel.logo;
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onFavourite,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (logo == null)
                    named
                  else
                    ColoredBox(
                      color: scheme.surfaceContainerHighest,
                      child: Padding(
                        padding: EdgeInsets.all(channel.wide ? 0 : 10),
                        child: Image.network(
                          logo,
                          // Some picture hosts refuse anything that does
                          // not look like a browser.
                          headers: const {'User-Agent': LiveProxy.userAgent},
                          fit: channel.wide ? BoxFit.cover : BoxFit.contain,
                          errorBuilder: (_, __, ___) => named,
                        ),
                      ),
                    ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Material(
                      color: Colors.black.withOpacity(0.45),
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onFavourite,
                        child: Tooltip(
                          message: context.l10n.liveFavourite,
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              favourite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 18,
                              color: favourite
                                  ? scheme.tertiaryFixedDim
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Text(
                  channel.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                    height: 1.25,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The sources in use, and the form to add one by link or from a file.
class LiveSourcesScreen extends ConsumerStatefulWidget {
  const LiveSourcesScreen({super.key});

  @override
  ConsumerState<LiveSourcesScreen> createState() => _LiveSourcesScreenState();
}

class _LiveSourcesScreenState extends ConsumerState<LiveSourcesScreen> {
  final _link = TextEditingController();
  bool _working = false;
  String? _message;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(LiveTv live) action) async {
    setState(() {
      _working = true;
      _message = null;
    });
    String? message;
    try {
      await action(ref.read(liveTvProvider));
    } on Object catch (error) {
      if (mounted) message = _problemText(context, error);
    }
    if (!mounted) return;
    setState(() {
      _working = false;
      _message = message;
    });
  }

  Future<void> _addLink() async {
    if (_link.text.trim().isEmpty) return;
    await _run((live) async {
      await live.addLink(_link.text);
      _link.clear();
    });
  }

  Future<void> _addFile() async {
    FilePickerResult? picked;
    try {
      picked = await FilePicker.platform.pickFiles(withData: true);
    } on Object {
      picked = null;
    }
    final file = picked?.files.firstOrNull;
    final bytes = file?.bytes;
    if (file == null || bytes == null || !mounted) return;
    await _run(
      (live) =>
          live.addFile(utf8.decode(bytes, allowMalformed: true), file.name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(liveTvProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return MediaSheetScaffold(
      title: l10n.liveSources,
      busy: _working,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (live.sources.isNotEmpty) ...[
            MediaGroupLabel(l10n.sourcesYours),
            MediaGroup(
              children: [
                for (final source in live.sources)
                  MediaRow(
                    key: ValueKey('live-source-${source.id}'),
                    icon: source.isAddon
                        ? Icons.extension_rounded
                        : Icons.playlist_play_rounded,
                    title: source.name,
                    subtitle: source.isAddon
                        ? l10n.liveCatalogCount(
                            source.catalogs.length +
                                source.titleCatalogs.length,
                          )
                        : l10n.liveChannelCount(source.channels.length),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (source.link != null)
                          IconButton(
                            tooltip: l10n.liveRefresh,
                            icon: const Icon(Icons.refresh_rounded),
                            onPressed: _working
                                ? null
                                : () =>
                                    _run((live) => live.addLink(source.link!)),
                          ),
                        IconButton(
                          tooltip: l10n.mediaRemove,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => live.remove(source.id),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (live.findsTitles) ...[
            MediaGroupLabel(l10n.sourcesStreams),
            MediaGroup(
              children: [
                MediaRow(
                  key: const ValueKey('addon-debrid'),
                  icon: Icons.cloud_download_rounded,
                  title: l10n.debridTitle,
                  value: ref.watch(debridProvider).kind?.label ??
                      l10n.debridNotSet,
                  onTap: () => Navigator.of(context)
                      .push(mediaRoute<void>(const MediaDebridScreen())),
                ),
                MediaSwitchRow(
                  key: const ValueKey('addon-best-first'),
                  icon: Icons.high_quality_rounded,
                  title: l10n.addonBestFirst,
                  value: live.bestFirst,
                  onChanged: (on) => live.setOptions(bestFirst: on),
                ),
                MediaSwitchRow(
                  key: const ValueKey('addon-auto-play'),
                  icon: Icons.play_arrow_rounded,
                  title: l10n.addonAutoPlay,
                  value: live.autoPlay,
                  onChanged: (on) => live.setOptions(autoPlay: on),
                ),
              ],
            ),
          ],
          MediaGroupLabel(l10n.liveAddSource),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MediaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MediaField(
                        key: const ValueKey('live-link'),
                        controller: _link,
                        label: l10n.liveLinkLabel,
                      ),
                      const SizedBox(height: 12),
                      MediaPill(
                        key: const ValueKey('live-add'),
                        icon: Icons.add_link_rounded,
                        label: l10n.liveAdd,
                        accent: true,
                        height: 54,
                        onPressed: _working ? null : _addLink,
                      ),
                      const SizedBox(height: 10),
                      MediaPill(
                        key: const ValueKey('live-file'),
                        icon: Icons.folder_open_rounded,
                        label: l10n.liveChooseFile,
                        height: 54,
                        onPressed: _working ? null : _addFile,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    l10n.liveFileHint,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 14),
                  MediaCard(
                    color: scheme.errorContainer,
                    child: Text(
                      _message!,
                      key: const ValueKey('live-message'),
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: scheme.onErrorContainer),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Live streams have no place to come back to, so nothing is remembered.
class _NoResume extends PlaybackPositionStore {
  _NoResume(super.db);

  @override
  Future<void> save(String nodeId, int positionMs, {int? updatedAt}) async {}

  @override
  Future<void> savePlaybackPosition(
    String nodeId,
    int positionMs,
    int updatedAt,
  ) async {}

  @override
  Future<PlaybackPositionRow?> positionFor(String nodeId) async => null;

  @override
  Future<PlaybackPositionRow?> playbackPositionFor(String nodeId) async => null;

  @override
  Future<int?> positionMsFor(String nodeId) async => null;
}

/// Plays a channel through the relay. When a stream fails it moves on to
/// the channel's next one by itself; the pill at the top does the same by
/// hand.
class LivePlayerScreen extends ConsumerStatefulWidget {
  const LivePlayerScreen({
    super.key,
    required this.name,
    required this.streams,
  });

  final String name;
  final List<LiveStream> streams;

  @override
  ConsumerState<LivePlayerScreen> createState() => _LivePlayerScreenState();
}

class _LivePlayerScreenState extends ConsumerState<LivePlayerScreen> {
  int _index = 0;

  /// False for one frame between streams: there is one native player, so
  /// the old view has to let go before the new one asks for it.
  bool _showing = true;
  bool _controls = true;

  void _go(int index) {
    if (!mounted || index >= widget.streams.length) return;
    setState(() => _showing = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _index = index;
        _showing = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stream = widget.streams[_index];
    final total = widget.streams.length;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_showing)
            MediaView(
              key: ValueKey(_index),
              nodeId: 'live:${stream.url.hashCode}',
              name: widget.name,
              video: true,
              playbackStore: _NoResume(ref.watch(databaseProvider)),
              openStream: () => ref.read(liveProxyProvider).open(stream),
              onControlsVisibilityChanged: (visible) {
                if (mounted && visible != _controls) {
                  setState(() => _controls = visible);
                }
              },
              // The last stream keeps its error on screen.
              onFailed: () => _go(_index + 1),
            )
          else
            const Center(child: CircularProgressIndicator()),
          if (total > 1 && _controls)
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 56),
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('live-next-stream'),
                    onPressed: () => _go((_index + 1) % total),
                    icon: const Icon(Icons.skip_next_rounded),
                    label: Text(
                      '${l10n.liveStreamOf(_index + 1, total)} · '
                      '${l10n.liveNextStream}',
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
