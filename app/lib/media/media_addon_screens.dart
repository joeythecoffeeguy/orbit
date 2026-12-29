import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';
import '../music/music_widgets.dart';
import '../music/music_theme.dart';
import '../ui/format.dart';
import '../vault/vault_service.dart';
import '../viewer/media_view.dart';
import 'live_tv.dart';
import 'live_tv_screen.dart';
import 'media_detail_screen.dart';
import 'media_downloads.dart';
import 'media_library.dart';
import 'media_models.dart';
import 'media_providers.dart';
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
  int _others = 0;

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
    unawaited(
      ref
          .read(liveTvProvider)
          .titleStreams(imdb, season: widget.season, episode: widget.episode)
          .then((found) {
        if (!mounted) return;
        setState(() {
          _streams = found.streams;
          _others = found.others;
        });
      }),
    );
  }

  void _play(LiveStream stream) {
    final navigator = Navigator.of(context);
    final proxy = ref.read(liveProxyProvider);
    final name = _name;
    final node = _nodeId;
    final watch = _watchKey;
    navigator.pop();
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => AddonPlayerScreen(
            name: name,
            nodeId: node,
            watchKey: watch,
            open: () => proxy.open(stream),
          ),
        ),
      ),
    );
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
                subtitle: formatBytes(kept.received),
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
              if (streams.isEmpty)
                note(
                  widget.imdbId == null
                      ? l10n.addonNoId
                      : live.findsTitles
                          ? l10n.addonNone
                          : l10n.addonNoAddons,
                ),
              if (_others > 0) note(l10n.addonOthers(_others)),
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

    final children = <Widget>[];
    String? last;
    var pastShown = false;
    for (final (index, entry) in entries.indexed) {
      final past = entry.date.isBefore(today);
      if (past && !pastShown) {
        pastShown = true;
        children.add(MediaSectionTitle(l10n.calendarRecent));
      }
      final label = heading(entry.date);
      if (!past && label != last) {
        last = label;
        children.add(MediaSectionTitle(label));
      }
      final season = entry.season;
      final owned = library.owns(entry.title.key);
      children.add(
        MediaTile(
          key: ValueKey('calendar-$index'),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 44,
              height: 62,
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
          trailing: owned ? const Icon(Icons.video_library_rounded) : null,
          onTap: () => Navigator.of(context).push(
            mediaRoute(MediaDetailScreen(titleKey: entry.title.key)),
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    Widget message(String text) => Center(
          child: Padding(
            padding: const EdgeInsets.all(36),
            child: Text(
              text,
              key: const ValueKey('calendar-message'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        );
    return MediaTheme(
      child: Builder(
        builder: (context) => MediaSheetScaffold(
          title: l10n.calendarTitle,
          busy: _loading,
          actions: [
            MusicRoundButton(
              key: const ValueKey('calendar-refresh'),
              icon: Icons.refresh_rounded,
              tooltip: l10n.liveRefresh,
              onPressed: () => _load(refresh: true),
            ),
          ],
          child: _failed
              ? message(l10n.calendarOffline)
              : !library.hasToken
                  ? message(l10n.mediaNeedToken)
                  : entries.isEmpty
                      ? (_loading
                          ? const SizedBox()
                          : message(l10n.calendarEmpty))
                      : ListView(
                          padding: const EdgeInsets.only(top: 10, bottom: 32),
                          children: children,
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
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          return MediaSheetScaffold(
            title: l10n.downloadsTitle,
            child: all.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(36),
                      child: Text(
                        l10n.downloadsEmpty,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.only(top: 18, bottom: 32),
                    children: [
                      for (final download in all)
                        MediaTile(
                          key: ValueKey('download-${download.nodeId}'),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: 44,
                              height: 62,
                              child: MediaArtwork(
                                path: download.posterPath,
                                size: 'w154',
                              ),
                            ),
                          ),
                          title: download.title,
                          subtitle: switch (download.state) {
                            DownloadState.done =>
                              formatBytes(download.received),
                            DownloadState.queued => l10n.downloadQueued,
                            DownloadState.running => download.total > 0
                                ? '${formatBytes(download.received)} / '
                                    '${formatBytes(download.total)} · '
                                    '${(download.received * 100 / download.total).floor()}%'
                                : formatBytes(download.received),
                            DownloadState.failed =>
                              download.problem == DownloadProblem.notAFile
                                  ? l10n.downloadNotAFile
                                  : l10n.downloadFailed,
                          },
                          subtitleLines: 2,
                          trailing: IconButton(
                            tooltip: l10n.downloadRemove,
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () => downloads.remove(download.id),
                          ),
                          onTap: switch (download.state) {
                            DownloadState.done => () =>
                                _playDownload(context, ref, download),
                            DownloadState.failed
                                when download.problem !=
                                    DownloadProblem.notAFile =>
                              () => downloads.retry(download.id),
                            _ => null,
                          },
                        ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}
