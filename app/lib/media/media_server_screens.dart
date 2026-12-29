import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../music/music_theme.dart';
import '../music/music_widgets.dart';
import 'debrid.dart';
import 'media_addon_screens.dart';
import 'media_providers.dart';
import 'media_servers.dart';
import 'media_widgets.dart';

String _serverProblem(AppLocalizations l10n, Object error) =>
    switch (error is ServerException ? error.problem : ServerProblem.offline) {
      ServerProblem.address => l10n.serverBadAddress,
      ServerProblem.signIn => l10n.serverRefused,
      ServerProblem.offline => l10n.serverOffline,
    };

/// What to tell the user when a debrid request fails.
String debridProblemText(AppLocalizations l10n, Object error) =>
    switch (error is DebridException ? error.problem : DebridProblem.offline) {
      DebridProblem.key => l10n.debridBadKey,
      DebridProblem.notReady => l10n.debridNotReady,
      DebridProblem.noFile => l10n.debridNoFile,
      DebridProblem.offline => l10n.debridOffline,
    };

/// The user's Jellyfin, Emby and Plex servers, and a form to add one.
class MediaServersScreen extends ConsumerStatefulWidget {
  const MediaServersScreen({super.key});

  @override
  ConsumerState<MediaServersScreen> createState() => _ServersState();
}

class _ServersState extends ConsumerState<MediaServersScreen> {
  final _address = TextEditingController();
  final _user = TextEditingController();
  final _secret = TextEditingController();
  ServerKind _kind = ServerKind.jellyfin;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _address.dispose();
    _user.dispose();
    _secret.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final l10n = context.l10n;
    final servers = ref.read(mediaServersProvider);
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      if (_kind == ServerKind.plex) {
        await servers.addPlex(_address.text, _secret.text);
      } else {
        await servers.signIn(_kind, _address.text, _user.text, _secret.text);
      }
      _secret.clear();
    } on Object catch (error) {
      message = _serverProblem(l10n, error);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final servers = ref.watch(mediaServersProvider);
    final plex = _kind == ServerKind.plex;
    return MediaSheetScaffold(
      title: l10n.serversTitle,
      busy: _busy,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(0, 18, 0, 32),
        children: [
          for (final (index, server) in servers.servers.indexed)
            MediaTile(
              key: ValueKey('server-$index'),
              leading: const MediaBadge(Icons.dns_rounded),
              title: server.name,
              subtitle: '${server.kind.label} · ${Uri.parse(server.url).host}',
              trailing: IconButton(
                key: ValueKey('server-remove-$index'),
                tooltip: l10n.mediaRemove,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => servers.remove(server.id),
              ),
              onTap: () => Navigator.of(context).push(
                mediaRoute<void>(ServerBrowseScreen(server: server)),
              ),
            ),
          MediaSectionTitle(l10n.serverAdd),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: MediaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final kind in ServerKind.values)
                        MusicPillTab(
                          key: ValueKey('server-kind-${kind.name}'),
                          label: kind.label,
                          selected: kind == _kind,
                          onTap: () => setState(() => _kind = kind),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  KeyedSubtree(
                    key: const ValueKey('server-address'),
                    child: MediaField(
                      controller: _address,
                      label: l10n.serverAddress,
                    ),
                  ),
                  if (!plex) ...[
                    const SizedBox(height: 10),
                    KeyedSubtree(
                      key: const ValueKey('server-user'),
                      child: MediaField(
                        controller: _user,
                        label: l10n.serverUser,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  KeyedSubtree(
                    key: const ValueKey('server-secret'),
                    child: MediaField(
                      controller: _secret,
                      label: plex ? l10n.serverPlexToken : l10n.serverPassword,
                      obscure: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    plex ? l10n.serverPlexNote : l10n.serverPasswordNote,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _message!,
                      key: const ValueKey('server-message'),
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 14),
                  MediaPill(
                    key: const ValueKey('server-add'),
                    icon: Icons.add_rounded,
                    label: l10n.serverAdd,
                    accent: true,
                    height: 56,
                    onPressed: _busy ? null : _add,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void _playServerItem(
  BuildContext context,
  WidgetRef ref,
  MediaServer server,
  ServerItem item,
  String name,
) {
  final stream = ref.read(mediaServersProvider).stream(server, item);
  if (stream == null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.l10n.serverNoFile)));
    return;
  }
  final proxy = ref.read(liveProxyProvider);
  unawaited(
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AddonPlayerScreen(
          name: name,
          nodeId: 'server:${server.id}:${item.id}',
          open: () => proxy.open(stream),
        ),
      ),
    ),
  );
}

/// The movies and shows of one server, a library at a time.
class ServerBrowseScreen extends ConsumerStatefulWidget {
  const ServerBrowseScreen({super.key, required this.server});

  final MediaServer server;

  @override
  ConsumerState<ServerBrowseScreen> createState() => _BrowseState();
}

class _BrowseState extends ConsumerState<ServerBrowseScreen> {
  final _search = TextEditingController();
  List<ServerLibrary>? _libraries;
  String? _library;
  List<ServerItem> _items = const [];
  bool _busy = true;
  bool _more = false;
  String? _message;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final libraries =
          await ref.read(mediaServersProvider).libraries(widget.server);
      if (!mounted) return;
      setState(() => _libraries = libraries);
      if (libraries.isEmpty) {
        setState(() => _busy = false);
      } else {
        await _load(libraries.first.id);
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _libraries = const [];
        _message = _serverProblem(context.l10n, error);
      });
    }
  }

  Future<void> _load(String library, {bool next = false}) async {
    final run = ++_run;
    setState(() {
      _busy = true;
      _message = null;
      _library = library;
      if (!next) _items = const [];
    });
    try {
      final found = await ref.read(mediaServersProvider).items(
            widget.server,
            library,
            search: _search.text,
            start: next ? _items.length : 0,
          );
      if (!mounted || run != _run) return;
      setState(() {
        _busy = false;
        _items = [..._items, ...found];
        _more = found.length >= MediaServers.pageSize;
      });
    } on Object catch (error) {
      if (!mounted || run != _run) return;
      setState(() {
        _busy = false;
        _message = _serverProblem(context.l10n, error);
      });
    }
  }

  void _open(ServerItem item) {
    if (item.kind == ServerItemKind.show) {
      unawaited(
        Navigator.of(context).push(
          mediaRoute<void>(ServerShowScreen(server: widget.server, show: item)),
        ),
      );
    } else {
      _playServerItem(context, ref, widget.server, item, item.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final libraries = _libraries ?? const <ServerLibrary>[];
    final library = _library;
    return MediaSheetScaffold(
      title: widget.server.name,
      busy: _busy,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (libraries.length > 1)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                    child: Row(
                      children: [
                        for (final (index, entry) in libraries.indexed)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: MusicPillTab(
                              key: ValueKey('server-library-$index'),
                              label: entry.name,
                              selected: entry.id == library,
                              onTap: () => _load(entry.id),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (library != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                    child: MediaSearchField(
                      key: const ValueKey('server-search'),
                      controller: _search,
                      hint: l10n.mediaSearch,
                      onSubmitted: (_) => _load(library),
                    ),
                  ),
                if (_message != null ||
                    (!_busy && _items.isEmpty && _libraries != null))
                  Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(
                      _message ?? l10n.serverEmpty,
                      key: const ValueKey('server-note'),
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 132,
                mainAxisSpacing: 12,
                crossAxisSpacing: 10,
                childAspectRatio: 0.52,
              ),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                return InkWell(
                  key: ValueKey('server-item-$index'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _open(item),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: _Poster(item.image),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: roundedSans(13, FontWeight.w600),
                      ),
                      Text(
                        item.year == null ? '' : '${item.year}',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (_more && library != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
                child: MediaPill(
                  key: const ValueKey('server-more'),
                  icon: Icons.expand_more_rounded,
                  label: l10n.liveMore,
                  height: 56,
                  onPressed: _busy ? null : () => _load(library, next: true),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster(this.url);

  final String? url;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.movie_rounded, color: scheme.onSurfaceVariant),
      ),
    );
    final address = url;
    if (address == null) return SizedBox.expand(child: placeholder);
    return Image.network(
      address,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

/// The episodes of one show on a server.
class ServerShowScreen extends ConsumerStatefulWidget {
  const ServerShowScreen({super.key, required this.server, required this.show});

  final MediaServer server;
  final ServerItem show;

  @override
  ConsumerState<ServerShowScreen> createState() => _ShowState();
}

class _ShowState extends ConsumerState<ServerShowScreen> {
  List<ServerItem>? _episodes;
  String? _message;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final found = await ref
          .read(mediaServersProvider)
          .episodes(widget.server, widget.show);
      if (mounted) setState(() => _episodes = found);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _episodes = const [];
        _message = _serverProblem(context.l10n, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final episodes = _episodes;
    String label(ServerItem e) => e.season == null || e.episode == null
        ? ''
        : l10n.calendarEpisode(e.season!, e.episode!);
    return MediaSheetScaffold(
      title: widget.show.name,
      busy: episodes == null,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(0, 18, 0, 32),
        children: [
          if (_message != null || (episodes != null && episodes.isEmpty))
            Padding(
              padding: const EdgeInsets.all(28),
              child: Text(
                _message ?? l10n.serverEmpty,
                key: const ValueKey('server-note'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final (index, episode)
              in (episodes ?? const <ServerItem>[]).indexed)
            MediaTile(
              key: ValueKey('server-episode-$index'),
              leading: const MediaBadge(Icons.play_arrow_rounded),
              title: episode.name,
              subtitle: label(episode),
              onTap: () => _playServerItem(
                context,
                ref,
                widget.server,
                episode,
                '${widget.show.name} · ${label(episode)}',
              ),
            ),
        ],
      ),
    );
  }
}

/// The user's debrid account: which service, and its key.
class MediaDebridScreen extends ConsumerStatefulWidget {
  const MediaDebridScreen({super.key});

  @override
  ConsumerState<MediaDebridScreen> createState() => _DebridState();
}

class _DebridState extends ConsumerState<MediaDebridScreen> {
  final _key = TextEditingController();
  DebridKind _kind = DebridKind.realDebrid;
  bool _busy = false;
  String? _message;
  bool _failed = false;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _message = null;
    });
    String message;
    var failed = false;
    try {
      final name = await ref.read(debridProvider).connect(_kind, _key.text);
      _key.clear();
      message = l10n.debridConnected(name);
    } on Object catch (error) {
      failed = true;
      message = debridProblemText(l10n, error);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
      _failed = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final debrid = ref.watch(debridProvider);
    final current = debrid.kind;
    final muted =
        theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    return MediaSheetScaffold(
      title: l10n.debridTitle,
      busy: _busy,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 32),
        children: [
          MediaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.debridAbout, style: muted),
                const SizedBox(height: 14),
                if (current != null) ...[
                  Text(
                    l10n.debridUsing(current.label),
                    key: const ValueKey('debrid-current'),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 14),
                  MediaPill(
                    key: const ValueKey('debrid-disconnect'),
                    icon: Icons.link_off_rounded,
                    label: l10n.debridDisconnect,
                    height: 56,
                    onPressed: () {
                      setState(() => _message = null);
                      unawaited(debrid.disconnect());
                    },
                  ),
                ] else ...[
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final kind in DebridKind.values)
                        MusicPillTab(
                          key: ValueKey('debrid-kind-${kind.name}'),
                          label: kind.label,
                          selected: kind == _kind,
                          onTap: () => setState(() => _kind = kind),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  KeyedSubtree(
                    key: const ValueKey('debrid-key'),
                    child: MediaField(
                      controller: _key,
                      label: l10n.debridKeyLabel,
                      obscure: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  MediaPill(
                    key: const ValueKey('debrid-connect'),
                    icon: Icons.link_rounded,
                    label: l10n.debridConnect,
                    accent: true,
                    height: 56,
                    onPressed: _busy ? null : _connect,
                  ),
                ],
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _message!,
                    key: const ValueKey('debrid-message'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: _failed ? scheme.error : scheme.onSurface,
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
