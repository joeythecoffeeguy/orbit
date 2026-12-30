import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';
import '../music/music_widgets.dart';
import '../music/music_theme.dart';
import '../vault/vault_service.dart';
import '../viewer/media_view.dart';
import 'live_tv.dart';
import 'live_tv_screen.dart';
import 'media_detail_screen.dart';
import 'media_downloads.dart';
import 'media_library.dart';
import 'media_models.dart';
import 'media_home_layout.dart';
import 'media_providers.dart';
import 'media_server_screens.dart';
import 'media_usenet_screen.dart';
import 'torrent_play.dart';
import 'usenet.dart';
import 'media_widgets.dart';

/// Where playback of a title from an add-on is remembered, streamed or
/// downloaded alike.
String addonNodeId(String titleKey, {int? season, int? episode}) =>
    season == null ? 'addon:$titleKey' : 'addon:$titleKey:s${season}e$episode';

/// Plays a movie or episode from an add-on or from a download, keeping
/// its place and marking it watched near the end.
class AddonPlayerScreen extends ConsumerStatefulWidget {
  const AddonPlayerScreen({
    super.key,
    required this.name,
    required this.nodeId,
    required this.open,
    this.watchKey,
  });

  final String name;
  final String nodeId;
  final String? watchKey;
  final Future<MediaStreamHandle> Function() open;

  @override
  ConsumerState<AddonPlayerScreen> createState() => _AddonPlayerScreenState();
}

class _AddonPlayerScreenState extends ConsumerState<AddonPlayerScreen> {
  bool _marked = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: MediaView(
          nodeId: widget.nodeId,
          name: widget.name,
          video: true,
          openStream: widget.open,
          onBack: () => Navigator.of(context).maybePop(),
          title: widget.name,
          onProgress: (position, duration, completed) {
            final key = widget.watchKey;
            if (key == null || _marked || duration <= Duration.zero) return;
            if (completed ||
                position.inMilliseconds >=
                    duration.inMilliseconds * watchedAt) {
              _marked = true;
              unawaited(
                ref.read(mediaLibraryProvider).setWatchedKey(key, true),
              );
            }
          },
        ),
      );
}

Future<void> _playDownload(
  BuildContext context,
  WidgetRef ref,
  MediaDownload download,
) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddonPlayerScreen(
          name: download.title,
          nodeId: download.nodeId,
          watchKey: download.watchKey,
          open: () => ref.read(liveProxyProvider).openFile(download.path),
        ),
      ),
    );

/// Lists what the add-ons offer for a movie, or for one episode of a
/// show, to play or to download.
Future<void> showTitleStreams(
  BuildContext context,
  WidgetRef ref, {
  required TitleInfo title,
  required String? imdbId,
  int? season,
  int? episode,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _StreamsSheet(
        title: title,
        imdbId: imdbId,
        season: season,
        episode: episode,
      ),
    );

class _StreamsSheet extends ConsumerStatefulWidget {
  const _StreamsSheet({
    required this.title,
    required this.imdbId,
    required this.season,
    required this.episode,
  });

  final TitleInfo title;
  final String? imdbId;
  final int? season;
  final int? episode;

  @override
  ConsumerState<_StreamsSheet> createState() => _StreamsSheetState();
}

class _StreamsSheetState extends ConsumerState<_StreamsSheet> {
  List<({LiveSource source, LiveStream stream})>? _streams;
  List<({LiveSource source, TorrentOffer torrent})> _torrents = const [];
  int _others = 0;

  /// The torrent offer a debrid link is being fetched for.
  int? _resolving;

  /// What the Usenet indexer lists, and the one being opened.
  List<UsenetRelease> _releases = const [];
  int? _opening;

  String get _nodeId => addonNodeId(
        widget.title.key,
        season: widget.season,
        episode: widget.episode,
      );

  String get _watchKey => MediaLibrary.watchKeyOf(
        widget.title.key,
        season: widget.season,
        episode: widget.episode,
      );

  String get _name => widget.season == null
      ? widget.title.name
      : '${widget.title.name} · '
          '${context.l10n.calendarEpisode(widget.season!, widget.episode!)}';

  @override
  void initState() {
    super.initState();
    final imdb = widget.imdbId;
    if (imdb == null) {
      _streams = const [];
      return;
    }
    final usenet = ref.read(usenetProvider);
    unawaited(
      usenet
          .load()
          .then(
            (_) => usenet.find(
              imdb,
              title: widget.title.name,
              season: widget.season,
              episode: widget.episode,
            ),
          )
          .then(
        (found) {
          if (mounted) setState(() => _releases = found.take(30).toList());
        },
        onError: (Object _) {},
      ),
    );
    unawaited(
      ref
          .read(liveTvProvider)
          .titleStreams(imdb, season: widget.season, episode: widget.episode)
          .then((found) {
        if (!mounted) return;
        setState(() {
          _streams = found.streams;
          _torrents = found.torrents;
          _others = found.others;
        });
        final live = ref.read(liveTvProvider);
        final kept = ref.read(mediaDownloadsProvider).forNode(_nodeId);
        if (live.autoPlay && found.streams.isNotEmpty && kept == null) {
          _play(found.streams.first.stream);
        }
      }),
    );
  }

  void _play(LiveStream stream) {
    final proxy = ref.read(liveProxyProvider);
    _playFrom(() => proxy.open(stream));
  }

  void _playFrom(Future<MediaStreamHandle> Function() open) {
    final navigator = Navigator.of(context);
    final name = _name;
    final node = _nodeId;
    final watch = _watchKey;
    final library = ref.read(mediaLibraryProvider);
    navigator.pop();
    unawaited(
      library.noteAddonPlay(
        node,
        widget.title.key,
        season: widget.season,
        episode: widget.episode,
      ),
    );
    unawaited(
      navigator
          .push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AddonPlayerScreen(
            name: name,
            nodeId: node,
            watchKey: watch,
            open: open,
          ),
        ),
      )
          .then((_) async {
        // The player saves its place while closing.
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await library.reloadPositions();
      }),
    );
  }

  Future<void> _playTorrent(int index) async {
    if (_resolving != null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _resolving = index);
    final offer = _torrents[index].torrent;
    final debrid = ref.read(debridProvider);
    final direct = ref.read(torrentPlayProvider);
    try {
      if (debrid.kind != null) {
        try {
          final stream = await debrid.resolve(offer);
          if (!mounted) return;
          _play(stream);
          return;
        } on Object {
          // Not held ready by the debrid; fetched directly when allowed.
          if (!direct.on) rethrow;
        }
      }
      final handle = await direct.open(offer);
      if (!mounted) {
        await handle.stop();
        return;
      }
      _playFrom(() async => handle);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _resolving = null);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is TorrentException
                ? torrentProblemText(l10n, error)
                : debridProblemText(l10n, error),
          ),
        ),
      );
    }
  }

  Future<void> _playRelease(int index) async {
    if (_opening != null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _opening = index);
    try {
      final handle = await ref.read(usenetProvider).open(_releases[index]);
      if (!mounted) {
        await handle.stop();
        return;
      }
      _playFrom(() async => handle);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _opening = null);
      messenger.showSnackBar(
        SnackBar(content: Text(usenetProblemText(l10n, error))),
      );
    }
  }

  Future<void> _download(LiveStream stream) async {
    final messenger = ScaffoldMessenger.of(context);
    final started = context.l10n.downloadStarted;
    await ref.read(mediaDownloadsProvider).start(
          nodeId: _nodeId,
          title: _name,
          detail: stream.name,
          stream: stream,
          posterPath: widget.title.posterPath,
          watchKey: _watchKey,
        );
    messenger.showSnackBar(SnackBar(content: Text(started)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final live = ref.watch(liveTvProvider);
    final downloads = ref.watch(mediaDownloadsProvider);
    final kept = downloads.forNode(_nodeId);
    final streams = _streams;
    final debrid = ref.watch(debridProvider).kind;
    final direct = ref.watch(torrentPlayProvider).on;
    Widget note(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 8),
          child: Text(
            text,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        );
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 20),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 10),
              child: Text(
                _name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: roundedSans(22, FontWeight.w800)
                    .copyWith(color: scheme.primary),
              ),
            ),
            if (kept != null && kept.state == DownloadState.done)
              MediaTile(
                key: const ValueKey('addon-downloaded'),
                leading: const MediaBadge(Icons.download_done_rounded),
                title: l10n.addonDownloaded,
                subtitle: mediaSize(kept.received),
                onTap: () {
                  Navigator.of(context).pop();
                  unawaited(_playDownload(context, ref, kept));
                },
              ),
            if (streams == null)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              for (final (index, found) in streams.indexed)
                MediaTile(
                  key: ValueKey('addon-stream-$index'),
                  leading: const MediaBadge(Icons.play_arrow_rounded),
                  title: found.stream.name.isEmpty
                      ? found.source.name
                      : found.stream.name.replaceAll('\n', ' · '),
                  subtitle: [
                    if (found.stream.detail.isNotEmpty) found.stream.detail,
                    found.source.name,
                  ].join('\n'),
                  subtitleLines: 4,
                  trailing: IconButton(
                    key: ValueKey('addon-download-$index'),
                    tooltip: l10n.addonDownload,
                    icon: const Icon(Icons.download_rounded),
                    onPressed: () => _download(found.stream),
                  ),
                  onTap: () => _play(found.stream),
                ),
              for (final (index, release) in _releases.indexed)
                MediaTile(
                  key: ValueKey('addon-usenet-$index'),
                  leading: const MediaBadge(Icons.newspaper_rounded),
                  title: release.title,
                  subtitle: [
                    if (release.size > 0) mediaSize(release.size),
                    l10n.usenetTitle,
                  ].join(' · '),
                  subtitleLines: 2,
                  trailing: _opening == index
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                  onTap: () => _playRelease(index),
                ),
              if (debrid != null || direct)
                for (final (index, found) in _torrents.indexed)
                  MediaTile(
                    key: ValueKey(
                      debrid != null
                          ? 'addon-debrid-$index'
                          : 'addon-torrent-$index',
                    ),
                    leading: MediaBadge(
                      debrid != null
                          ? Icons.cloud_download_rounded
                          : Icons.hub_rounded,
                    ),
                    title: found.torrent.name.isEmpty
                        ? found.source.name
                        : found.torrent.name.replaceAll('\n', ' · '),
                    subtitle: [
                      if (found.torrent.detail.isNotEmpty) found.torrent.detail,
                      '${debrid?.label ?? l10n.torrentLabel} · '
                          '${found.source.name}',
                    ].join('\n'),
                    subtitleLines: 4,
                    trailing: _resolving == index
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                    onTap: () => _playTorrent(index),
                  ),
              if (streams.isEmpty &&
                  _releases.isEmpty &&
                  ((debrid == null && !direct) || _torrents.isEmpty))
                note(
                  widget.imdbId == null
                      ? l10n.addonNoId
                      : live.findsTitles
                          ? l10n.addonNone
                          : l10n.addonNoAddons,
                ),
              if (debrid == null && !direct && _others > 0) ...[
                note(l10n.addonOthers(_others)),
                if (_torrents.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 4, 28, 8),
                    child: MediaPill(
                      key: const ValueKey('addon-debrid-setup'),
                      icon: Icons.cloud_download_rounded,
                      label: l10n.debridTitle,
                      height: 56,
                      onPressed: () {
                        final navigator = Navigator.of(context)..pop();
                        unawaited(
                          navigator.push(mediaRoute(const MediaDebridScreen())),
                        );
                      },
                    ),
                  ),
              ],
              if (streams.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 8, 28, 0),
                  child: MediaPill(
                    key: const ValueKey('addon-manage'),
                    icon: Icons.extension_rounded,
                    label: l10n.addonManage,
                    height: 56,
                    onPressed: () {
                      final navigator = Navigator.of(context)..pop();
                      unawaited(
                        navigator.push(mediaRoute(const LiveSourcesScreen())),
                      );
                    },
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// What airs for the shows in the library and the watchlist.
class MediaCalendarScreen extends ConsumerStatefulWidget {
  const MediaCalendarScreen({super.key, this.now});

  /// The day counted as today; the real one unless a test sets it.
  final DateTime? now;

  @override
  ConsumerState<MediaCalendarScreen> createState() =>
      _MediaCalendarScreenState();
}

class _MediaCalendarScreenState extends ConsumerState<MediaCalendarScreen> {
  List<CalendarEntry>? _entries;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    List<CalendarEntry>? found;
    var failed = false;
    try {
      found = await ref
          .read(mediaLibraryProvider)
          .calendar(refresh: refresh, now: widget.now);
    } on Object {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = failed;
      if (!failed) _entries = found;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final library = ref.watch(mediaLibraryProvider);
    final now = widget.now ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entries = _entries ?? const <CalendarEntry>[];
    final locale = Localizations.localeOf(context).toLanguageTag();
    String heading(DateTime date) {
      final days =
          DateTime(date.year, date.month, date.day).difference(today).inDays;
      if (days == 0) return l10n.calendarToday;
      if (days == 1) return l10n.calendarTomorrow;
      return DateFormat.MMMEd(locale).format(date);
    }

    // Rows under their day: what just aired first, then what is coming.
    final sections = <({String label, List<Widget> rows})>[];
    for (final (index, entry) in entries.indexed) {
      final past = entry.date.isBefore(today);
      final label = past ? l10n.calendarRecent : heading(entry.date);
      if (sections.isEmpty || sections.last.label != label) {
        sections.add((label: label, rows: []));
      }
      final season = entry.season;
      sections.last.rows.add(
        MediaRow(
          key: ValueKey('calendar-$index'),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 40,
              height: 58,
              child: MediaArtwork(path: entry.title.posterPath, size: 'w154'),
            ),
          ),
          title: entry.title.name,
          subtitle: [
            if (season == null)
              l10n.calendarMovie
            else
              l10n.calendarEpisode(season, entry.episode ?? 0),
            if (entry.name.isNotEmpty) entry.name,
            if (past) DateFormat.MMMd(locale).format(entry.date),
          ].join(' · '),
          trailing: library.owns(entry.title.key)
              ? const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.video_library_rounded, size: 20),
                )
              : null,
          onTap: () => Navigator.of(context).push(
            mediaRoute(MediaDetailScreen(titleKey: entry.title.key)),
          ),
        ),
      );
    }
    Widget message(String text, IconData icon) => MediaEmpty(
          icon: icon,
          message: text,
          messageKey: const ValueKey('calendar-message'),
        );
    return MediaTheme(
      child: Builder(
        builder: (context) => MediaSheetScaffold(
          title: l10n.calendarTitle,
          busy: _loading,
          actions: [
            Consumer(
              builder: (context, ref, _) {
                final notices = ref.watch(episodeNoticesProvider);
                return MusicRoundButton(
                  key: const ValueKey('calendar-notify'),
                  icon: notices.on
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_outlined,
                  tooltip: l10n.noticeToggle,
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final on = !notices.on;
                    if (on) {
                      try {
                        await FlutterForegroundTask
                            .requestNotificationPermission();
                      } on Object {
                        // Asked again by the system when one is posted.
                      }
                    }
                    await notices.setOn(on);
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(on ? l10n.noticeOn : l10n.noticeOff),
                      ),
                    );
                  },
                );
              },
            ),
            MusicRoundButton(
              key: const ValueKey('calendar-refresh'),
              icon: Icons.refresh_rounded,
              tooltip: l10n.liveRefresh,
              onPressed: () => _load(refresh: true),
            ),
          ],
          child: _failed
              ? message(l10n.calendarOffline, Icons.cloud_off_rounded)
              : !library.hasToken
                  ? message(l10n.mediaNeedToken, Icons.key_rounded)
                  : entries.isEmpty
                      ? (_loading
                          ? const SizedBox()
                          : message(
                              l10n.calendarEmpty,
                              Icons.event_busy_rounded,
                            ))
                      : ListView(
                          padding: const EdgeInsets.only(bottom: 32),
                          children: [
                            for (final section in sections) ...[
                              MediaGroupLabel(section.label),
                              MediaGroup(children: section.rows),
                            ],
                          ],
                        ),
        ),
      ),
    );
  }
}

/// The movies and episodes kept on the device, and those on their way.
class MediaDownloadsScreen extends ConsumerWidget {
  const MediaDownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final downloads = ref.watch(mediaDownloadsProvider);
    unawaited(downloads.load());
    final all = downloads.all;
    return MediaTheme(
      child: Builder(
        builder: (context) {
          return MediaSheetScaffold(
            title: l10n.downloadsTitle,
            child: all.isEmpty
                ? MediaEmpty(
                    icon: Icons.download_rounded,
                    message: l10n.downloadsEmpty,
                  )
                : ListView(
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      for (final (label, wanted) in [
                        (l10n.downloadsBusy, false),
                        (l10n.downloadsKept, true),
                      ])
                        if (all.any(
                          (d) => (d.state == DownloadState.done) == wanted,
                        )) ...[
                          MediaGroupLabel(label),
                          MediaGroup(
                            children: [
                              for (final download in all)
                                if ((download.state == DownloadState.done) ==
                                    wanted)
                                  _DownloadRow(download: download),
                            ],
                          ),
                        ],
                    ],
                  ),
          );
        },
      ),
    );
  }
}

/// One download: its poster, how far it is, and a button to remove it.
class _DownloadRow extends ConsumerWidget {
  const _DownloadRow({required this.download});

  final MediaDownload download;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final downloads = ref.read(mediaDownloadsProvider);
    final running = download.state == DownloadState.running;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MediaRow(
          key: ValueKey('download-${download.nodeId}'),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 40,
              height: 58,
              child: MediaArtwork(path: download.posterPath, size: 'w154'),
            ),
          ),
          title: download.title,
          subtitle: switch (download.state) {
            DownloadState.done => mediaSize(download.received),
            DownloadState.queued => l10n.downloadQueued,
            DownloadState.running => download.total > 0
                ? '${mediaSize(download.received)} / '
                    '${mediaSize(download.total)} · '
                    '${(download.received * 100 / download.total).floor()}%'
                : mediaSize(download.received),
            DownloadState.failed => download.problem == DownloadProblem.notAFile
                ? l10n.downloadNotAFile
                : l10n.downloadFailed,
          },
          trailing: IconButton(
            tooltip: l10n.downloadRemove,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => downloads.remove(download.id),
          ),
          onTap: switch (download.state) {
            DownloadState.done => () => _playDownload(context, ref, download),
            DownloadState.failed
                when download.problem != DownloadProblem.notAFile =>
              () => downloads.retry(download.id),
            _ => null,
          },
        ),
        if (running)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 4,
                value: download.total > 0
                    ? download.received / download.total
                    : null,
                backgroundColor: scheme.outlineVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// The movie and series lists of the add-ons, to browse and search. A
/// title opens its own page once matched on TMDB.
class MediaDiscoverScreen extends ConsumerStatefulWidget {
  const MediaDiscoverScreen({super.key});

  @override
  ConsumerState<MediaDiscoverScreen> createState() =>
      _MediaDiscoverScreenState();
}

class _MediaDiscoverScreenState extends ConsumerState<MediaDiscoverScreen> {
  ({LiveSource source, LiveCatalog catalog})? _chosen;
  String? _genre;
  String _query = '';
  List<LiveChannel> _loaded = const [];
  bool _loading = false;
  bool _more = false;
  bool _failed = false;
  int _request = 0;

  List<({LiveSource source, LiveCatalog catalog})> _lists(LiveTv live) => [
        for (final source in live.sources)
          for (final catalog in source.titleCatalogs)
            (source: source, catalog: catalog),
      ];

  @override
  void initState() {
    super.initState();
    final live = ref.read(liveTvProvider);
    unawaited(
      live.load().then((_) {
        if (!mounted) return;
        final first = _lists(live).firstOrNull;
        if (first != null) _choose(first);
      }),
    );
  }

  void _choose(({LiveSource source, LiveCatalog catalog}) list) {
    setState(() {
      _chosen = list;
      _genre = null;
    });
    unawaited(_fetch());
  }

  Future<void> _fetch({bool next = false}) async {
    final chosen = _chosen;
    if (chosen == null) return;
    final request = ++_request;
    setState(() {
      _loading = true;
      _failed = false;
      if (!next) _loaded = const [];
    });
    var found = const <LiveChannel>[];
    var failed = false;
    try {
      found = await ref.read(liveTvProvider).channels(
            chosen.source,
            chosen.catalog,
            genre: _genre,
            search: chosen.catalog.searchable ? _query : null,
            skip: next ? _loaded.length : 0,
          );
    } on Object {
      failed = true;
    }
    if (!mounted || request != _request) return;
    final known = {for (final c in _loaded) c.id};
    final fresh = [
      for (final c in found)
        if (known.add(c.id)) c,
    ];
    setState(() {
      _loading = false;
      _failed = failed;
      _loaded = [..._loaded, ...fresh];
      _more = chosen.catalog.paged && fresh.isNotEmpty;
    });
  }

  Future<void> _open(LiveChannel entry) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final notFound = context.l10n.discoverNotFound;
    setState(() => _loading = true);
    final title = await ref.read(mediaLibraryProvider).resolveAddonTitle(
          type: entry.type,
          id: entry.id,
          name: entry.name,
        );
    if (!mounted) return;
    setState(() => _loading = false);
    if (title == null) {
      messenger.showSnackBar(SnackBar(content: Text(notFound)));
      return;
    }
    await navigator.push(mediaRoute(MediaDetailScreen(titleKey: title.key)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final live = ref.watch(liveTvProvider);
    final lists = _lists(live);
    final chosen = _chosen;
    return MediaTheme(
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          Widget row(List<Widget> children) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(children: children),
              );
          var shown = _loaded;
          if (_query.isNotEmpty && !(chosen?.catalog.searchable ?? false)) {
            final needle = _query.toLowerCase();
            shown = [
              for (final c in _loaded)
                if (c.name.toLowerCase().contains(needle)) c,
            ];
          }
          return MediaSheetScaffold(
            title: l10n.discoverTitle,
            busy: _loading,
            actions: [
              MusicRoundButton(
                key: const ValueKey('discover-addons'),
                icon: Icons.extension_rounded,
                tooltip: l10n.addonManage,
                onPressed: () => Navigator.of(context)
                    .push(mediaRoute(const LiveSourcesScreen())),
              ),
            ],
            child: lists.isEmpty
                ? MediaEmpty(
                    icon: Icons.explore_rounded,
                    message: l10n.discoverEmpty,
                    messageKey: const ValueKey('discover-empty'),
                    actionIcon: Icons.extension_rounded,
                    actionLabel: l10n.addonManage,
                    onAction: () => Navigator.of(context)
                        .push(mediaRoute(const LiveSourcesScreen())),
                  )
                : CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 14),
                            row([
                              for (final (index, list) in lists.indexed)
                                MusicPillTab(
                                  key: ValueKey('discover-list-$index'),
                                  label: [
                                    list.catalog.name,
                                    if (list.catalog.type == 'movie')
                                      l10n.mediaKindMovies
                                    else
                                      l10n.mediaSeries,
                                  ].join(' · ').toUpperCase(),
                                  selected: list == chosen,
                                  onTap: () => _choose(list),
                                ),
                            ]),
                            if (chosen != null &&
                                chosen.catalog.genres.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: row([
                                  for (final genre in [
                                    null,
                                    ...chosen.catalog.genres,
                                  ])
                                    MediaChoice(
                                      label: genre ?? l10n.liveAll,
                                      selected: genre == _genre,
                                      quiet: true,
                                      onTap: () {
                                        setState(() => _genre = genre);
                                        unawaited(_fetch());
                                      },
                                    ),
                                ]),
                              ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                              child: MediaSearchField(
                                key: const ValueKey('discover-search'),
                                hint: l10n.mediaSearch,
                                onChanged: (text) {
                                  if (chosen?.catalog.searchable ?? false) {
                                    return;
                                  }
                                  setState(() => _query = text.trim());
                                },
                                onSubmitted: (text) {
                                  setState(() => _query = text.trim());
                                  if (chosen?.catalog.searchable ?? false) {
                                    unawaited(_fetch());
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_failed)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 30),
                            child: MediaEmpty(
                              icon: Icons.cloud_off_rounded,
                              message: l10n.liveOffline,
                            ),
                          ),
                        ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                        sliver: SliverGrid.builder(
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 140,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 0.52,
                          ),
                          itemCount: shown.length,
                          itemBuilder: (context, index) {
                            final entry = shown[index];
                            final picture = entry.logo;
                            return Material(
                              key: ValueKey('discover-title-$index'),
                              color: scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(22),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _open(entry),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    AspectRatio(
                                      aspectRatio: 2 / 3,
                                      child: picture == null
                                          ? const Icon(Icons.movie_rounded)
                                          : Image.network(
                                              picture,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  const Icon(
                                                Icons.movie_rounded,
                                              ),
                                            ),
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          10,
                                          6,
                                          10,
                                          6,
                                        ),
                                        child: Text(
                                          entry.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            height: 1.2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      if (_more)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(60, 0, 60, 32),
                            child: MediaPill(
                              key: const ValueKey('discover-more'),
                              icon: Icons.expand_more_rounded,
                              label: l10n.liveMore,
                              height: 56,
                              onPressed:
                                  _loading ? null : () => _fetch(next: true),
                            ),
                          ),
                        ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}
