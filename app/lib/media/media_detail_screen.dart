import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../music/music_theme.dart';
import '../music/music_widgets.dart';
import '../ui/format.dart';
import 'mdblist.dart';
import 'media_addon_screens.dart';
import 'media_extras.dart';
import 'media_fix_screen.dart';
import 'media_library.dart';
import 'media_models.dart';
import 'media_person_screen.dart';
import 'media_player_screen.dart';
import 'media_providers.dart';
import 'media_widgets.dart';
import 'title_parser.dart';

/// Plays one channel video in Orbit's player.
Future<void> playMediaItem(
  BuildContext context,
  WidgetRef ref,
  MediaItem item,
) async {
  final library = ref.read(mediaLibraryProvider);
  final title = library.titles[item.titleKey];
  if (item.chatId == addonChat && title != null) {
    final details = await library.detailsFor(title.key);
    if (!context.mounted) return;
    await showTitleStreams(
      context,
      ref,
      title: title,
      imdbId: details?.imdbId,
      season: item.season,
      episode: item.episode,
    );
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => MediaPlayerScreen(item: item)),
  );
  // The player saves its position while closing, so read on the next turn.
  await Future<void>.delayed(const Duration(milliseconds: 200));
  await library.reloadPositions();
}

/// One movie or show: artwork, facts, and what can be played.
class MediaDetailScreen extends ConsumerStatefulWidget {
  const MediaDetailScreen({super.key, required this.titleKey});

  final String titleKey;

  @override
  ConsumerState<MediaDetailScreen> createState() => _MediaDetailScreenState();
}

class _MediaDetailScreenState extends ConsumerState<MediaDetailScreen> {
  /// The context below [MediaTheme], where its colours and type apply.
  late BuildContext _inner;

  List<int> _seasons = const [];
  int? _season;
  final Map<int, List<EpisodeInfo>> _episodes = {};
  TitleDetails? _details;
  List<MdbRating> _ratings = const [];

  @override
  void initState() {
    super.initState();
    final library = ref.read(mediaLibraryProvider);
    final title = library.titles[widget.titleKey];
    if (title?.kind == MediaKind.tv) unawaited(_loadSeasons(title!.tmdbId));
    if (title != null) {
      unawaited(
        library.mdblist.ratings(title.kind, title.tmdbId).then((ratings) {
          if (mounted && ratings.isNotEmpty) setState(() => _ratings = ratings);
        }),
      );
    }
    unawaited(
      library.detailsFor(widget.titleKey).then((details) {
        if (mounted && details != null) setState(() => _details = details);
      }),
    );
  }

  Future<void> _loadSeasons(int showId) async {
    final library = ref.read(mediaLibraryProvider);
    final owned = {
      for (final i in library.versionsOf(widget.titleKey))
        if (i.season != null) i.season!,
    };
    var seasons = owned.toList()..sort();
    try {
      final all = await library.tmdb?.seasons(showId);
      if (all != null && all.isNotEmpty) seasons = all;
    } on Object {
      // Offline: the seasons in the library are still listed.
    }
    if (!mounted || seasons.isEmpty) return;
    setState(() => _seasons = seasons);
    await _select(
      showId,
      seasons.firstWhere(owned.contains, orElse: () => seasons.first),
    );
  }

  Future<void> _select(int showId, int season) async {
    setState(() => _season = season);
    if (_episodes.containsKey(season)) return;
    try {
      final list =
          await ref.read(mediaLibraryProvider).tmdb?.episodes(showId, season);
      if (mounted && list != null) setState(() => _episodes[season] = list);
    } on Object {
      // Offline: the episodes in the library are still listed.
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = ref.watch(mediaLibraryProvider).titles[widget.titleKey];
    return MediaTheme(
      posterPath: title?.posterPath,
      child: Builder(
        builder: (context) =>
            title == null ? Scaffold(appBar: AppBar()) : _page(context, title),
      ),
    );
  }

  void _openTrailer(Trailer trailer) => ref.read(mediaOpenUrlProvider)(
        Uri.https('www.youtube.com', '/watch', {'v': trailer.youtubeKey}),
      );

  Widget _page(BuildContext context, TitleInfo title) {
    _inner = context;
    final library = ref.watch(mediaLibraryProvider);
    final theme = Theme.of(_inner);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final versions = library.versionsOf(widget.titleKey);
    final show = title.kind == MediaKind.tv;
    final next = library.nextToPlay(widget.titleKey);
    final listed = library.inWatchlist(widget.titleKey);
    final trailers = _details?.trailers ?? const <Trailer>[];
    final watchlist = MusicRoundButton(
      key: const ValueKey('media-watchlist'),
      icon: listed ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      tooltip: l10n.mediaWatchlist,
      onPressed: () => library.setWatchlist(widget.titleKey, !listed),
    );
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(
                scheme.primaryContainer.withOpacity(0.75),
                scheme.surface,
              ),
              scheme.surface,
            ],
            stops: const [0, 0.7],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 40),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                child: Row(
                  children: [
                    MusicRoundButton(
                      icon: show
                          ? Icons.arrow_back_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      tooltip:
                          MaterialLocalizations.of(context).backButtonTooltip,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          show ? title.name : l10n.mediaMovie,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: show
                              ? roundedSans(28, FontWeight.w800)
                                  .copyWith(color: scheme.primary)
                              : roundedSans(20, FontWeight.w600)
                                  .copyWith(color: scheme.primary),
                        ),
                      ),
                    ),
                    if (show) watchlist,
                    if (!show && versions.isNotEmpty) ...[
                      FixMatchButton(item: versions.first),
                      WatchedButton(item: versions.first),
                    ],
                  ],
                ),
              ),
              if (show)
                ..._showHeader(library, title, next)
              else
                ..._movieHeader(title, next, trailers, watchlist: listed),
              if (show) ..._showBody(library, title, versions),
              ..._about(title, trailers, showOverview: show),
              if (!show && versions.isNotEmpty) ..._versions(library, versions),
            ],
          ),
        ),
      ),
    );
  }

  String _facts(TitleInfo title) {
    final l10n = context.l10n;
    return [
      if (title.year != null) '${title.year}',
      if (_details?.runtimeMinutes != null)
        l10n.mediaMinutes(_details!.runtimeMinutes!),
      ...?_details?.genres.take(2),
    ].join(' · ');
  }

  Widget _chips(TitleInfo title, {String? quality}) => Wrap(
        key: const ValueKey('media-ratings'),
        spacing: 8,
        runSpacing: 8,
        children: [
          if (title.rating > 0)
            MediaChip('★ ${title.rating.toStringAsFixed(1)}'),
          for (final rating in _ratings)
            MediaChip('${rating.source} ${rating.value}'),
          if (quality != null) MediaChip(quality),
        ],
      );

  List<Widget> _movieHeader(
    TitleInfo title,
    MediaItem? next,
    List<Trailer> trailers, {
    required bool watchlist,
  }) {
    final theme = Theme.of(_inner);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final library = ref.read(mediaLibraryProvider);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: AspectRatio(
              aspectRatio: 1.1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(40),
                child: MediaArtwork(
                  path: title.backdropPath ?? title.posterPath,
                  size: 'w780',
                ),
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 22, 28, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title.name,
              style: roundedSans(32, FontWeight.w800)
                  .copyWith(color: scheme.primary, height: 1.1),
            ),
            const SizedBox(height: 4),
            Text(
              _facts(title),
              style: theme.textTheme.bodyLarge
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            _chips(
              title,
              quality: next == null ? null : qualityOf(next.fileName),
            ),
            if (_ratings.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.mdblistAttribution,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
        child: Row(
          children: [
            SizedBox(
              width: 92,
              child: MediaPill(
                key: const ValueKey('media-trailer'),
                icon: Icons.play_circle_outline_rounded,
                label: l10n.mediaTrailer,
                stacked: true,
                onPressed: trailers.isEmpty
                    ? null
                    : () => _openTrailer(trailers.first),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MediaPill(
                key: const ValueKey('media-play-title'),
                icon: Icons.play_arrow_rounded,
                label: l10n.mediaPlay,
                accent: true,
                onPressed: next == null
                    ? null
                    : () => playMediaItem(context, ref, next),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 92,
              child: MediaPill(
                key: const ValueKey('media-watchlist'),
                icon: watchlist
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                label: l10n.mediaWatchlist,
                stacked: true,
                onPressed: () =>
                    library.setWatchlist(widget.titleKey, !watchlist),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: MediaPill(
          key: const ValueKey('media-addon-streams'),
          icon: Icons.extension_rounded,
          label: l10n.addonFindStreams,
          height: 56,
          onPressed: () => showTitleStreams(
            _inner,
            ref,
            title: title,
            imdbId: _details?.imdbId,
          ),
        ),
      ),
      if (next == null)
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 12, 28, 0),
          child: Text(
            l10n.mediaNotInChannels,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 0),
        child: Text(
          title.overview,
          style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
        ),
      ),
    ];
  }

  List<Widget> _showHeader(
    MediaLibrary library,
    TitleInfo title,
    MediaItem? next,
  ) {
    final theme = Theme.of(_inner);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final episodes = [
      for (final item in library.versionsOf(widget.titleKey))
        if (item.episode != null) item,
    ];
    final started = library.resumeOf(widget.titleKey) != null;
    final label = next == null
        ? l10n.mediaNotInChannels
        : next.season == null || next.episode == null
            ? l10n.mediaPlay
            : started
                ? l10n.mediaContinueEpisode(next.season!, next.episode!)
                : l10n.mediaPlayEpisode(next.season!, next.episode!);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: SizedBox(
                width: 96,
                height: 138,
                child: MediaArtwork(path: title.posterPath),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _facts(title),
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  _chips(title),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: MediaPill(
                          key: const ValueKey('media-play-title'),
                          icon: Icons.play_arrow_rounded,
                          label: label,
                          accent: true,
                          height: 54,
                          onPressed: next == null
                              ? null
                              : () => playMediaItem(context, ref, next),
                        ),
                      ),
                      if (episodes.length > 1) ...[
                        const SizedBox(width: 8),
                        // A random episode, for shows watched in any order.
                        MusicRoundButton(
                          key: const ValueKey('media-shuffle'),
                          icon: Icons.shuffle_rounded,
                          tooltip: l10n.musicShuffle,
                          onPressed: () => playMediaItem(
                            context,
                            ref,
                            episodes[Random().nextInt(episodes.length)],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ];
  }

  /// Overview for a show, then trailers and cast.
  List<Widget> _about(
    TitleInfo title,
    List<Trailer> trailers, {
    required bool showOverview,
  }) {
    final theme = Theme.of(_inner);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final cast = _details?.cast ?? const <CastMember>[];
    Widget heading(String label) => Padding(
          padding: const EdgeInsets.fromLTRB(28, 22, 28, 10),
          child: Text(
            label,
            style: roundedSans(21, FontWeight.w800)
                .copyWith(color: scheme.primary),
          ),
        );
    // The first trailer already has its own pill on a movie's page.
    final more = showOverview ? trailers : trailers.skip(1).toList();
    return [
      if (showOverview && title.overview.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 20, 28, 0),
          child: Text(
            title.overview,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
          ),
        ),
      if (more.isNotEmpty) ...[
        heading(l10n.mediaTrailers),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final trailer in more)
                ActionChip(
                  avatar: const Icon(Icons.play_arrow_rounded),
                  shape: const StadiumBorder(),
                  label: Text(
                    trailer.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () => _openTrailer(trailer),
                ),
            ],
          ),
        ),
      ],
      if (cast.isNotEmpty) ...[
        heading(l10n.mediaCast),
        SizedBox(
          height: 88 + 8 + MediaQuery.textScalerOf(context).scale(40),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            itemCount: cast.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, index) => _CastCard(cast[index]),
          ),
        ),
      ],
    ];
  }

  /// Every copy of a movie, as rounded tiles.
  List<Widget> _versions(MediaLibrary library, List<MediaItem> versions) {
    final theme = Theme.of(_inner);
    final scheme = theme.colorScheme;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 22, 28, 10),
        child: Text(
          context.l10n.mediaVersions,
          style:
              roundedSans(21, FontWeight.w800).copyWith(color: scheme.primary),
        ),
      ),
      for (final item in versions)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Material(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
              leading: const Icon(Icons.play_arrow_rounded),
              title: Text(
                qualityOf(item.fileName) ?? item.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${item.fileName}\n${_sourceLine(library, item)}',
              ),
              isThreeLine: true,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WatchedButton(item: item),
                  FixMatchButton(item: item),
                ],
              ),
              onTap: () => playMediaItem(context, ref, item),
            ),
          ),
        ),
    ];
  }

  String _sourceLine(MediaLibrary library, MediaItem item) {
    final channel = library.channels
        .where((c) => c.chatId == item.chatId)
        .map((c) => c.title)
        .firstOrNull;
    return [formatBytes(item.size), if (channel != null) channel].join(' · ');
  }

  List<Widget> _showBody(
    MediaLibrary library,
    TitleInfo title,
    List<MediaItem> versions,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(_inner);
    final scheme = theme.colorScheme;
    final season = _season;
    if (season == null) return const [];
    // Largest first, so the first file seen per episode is the best copy.
    final files = <int, MediaItem>{};
    for (final item in versions) {
      if (item.season == season && item.episode != null) {
        files.putIfAbsent(item.episode!, () => item);
      }
    }
    final listed = _episodes[season] ?? const <EpisodeInfo>[];
    final numbers = {...listed.map((e) => e.number), ...files.keys}.toList()
      ..sort();
    final info = {for (final e in listed) e.number: e};
    final resume = library.resumeOf(widget.titleKey);
    return [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
        child: Row(
          children: [
            for (final number in _seasons)
              MusicPillTab(
                key: ValueKey('media-season-$number'),
                label: l10n.mediaSeason(number),
                selected: number == season,
                onTap: () => _select(title.tmdbId, number),
              ),
          ],
        ),
      ),
      Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(40),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 10),
          child: Column(
            children: [
              for (final number in numbers)
                _EpisodeTile(
                  key: ValueKey('media-episode-$number'),
                  number: number,
                  info: info[number],
                  item: files[number],
                  resume: resume != null && resume.item.id == files[number]?.id
                      ? resume
                      : null,
                  source: files.containsKey(number)
                      ? _sourceLine(library, files[number]!)
                      : l10n.mediaNotInChannels,
                  onStreams: () => showTitleStreams(
                    _inner,
                    ref,
                    title: title,
                    imdbId: _details?.imdbId,
                    season: season,
                    episode: number,
                  ),
                ),
            ],
          ),
        ),
      ),
    ];
  }
}

/// One episode as a rounded tile; the one being watched is a filled pill
/// with its progress, like the playing song in Music.
class _EpisodeTile extends ConsumerWidget {
  const _EpisodeTile({
    super.key,
    required this.number,
    required this.info,
    required this.item,
    required this.resume,
    required this.source,
    required this.onStreams,
  });

  /// Looks for the episode in the add-ons.
  final VoidCallback onStreams;

  final int number;
  final EpisodeInfo? info;
  final MediaItem? item;
  final Resume? resume;
  final String source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final file = item;
    final current = resume != null;
    final foreground = current ? scheme.onPrimary : scheme.onSurface;
    final total = (file?.durationSeconds ?? 0) * 1000;
    final position = resume?.positionMs ?? 0;
    final minutes =
        info?.runtimeMinutes ?? (total > 0 ? (total / 60000).round() : null);
    final detail = current && position > 0 && total > 0
        ? formatRemaining(l10n, total - position)
        : file == null
            ? source
            : [
                if (minutes != null) l10n.mediaMinutes(minutes),
                source,
              ].join(' · ');
    final name = info?.name ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: file == null ? 0.6 : 1,
        child: Material(
          color: current ? scheme.primary : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(current ? 36 : 24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: file == null
                ? onStreams
                : () => playMediaItem(context, ref, file),
            onLongPress: file == null ? null : onStreams,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(current ? 26 : 16),
                    child: SizedBox(
                      width: 104,
                      height: 60,
                      child: MediaArtwork(path: info?.stillPath, size: 'w300'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$number · ${name.isEmpty ? file?.fileName ?? '' : name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: foreground.withOpacity(0.75),
                          ),
                        ),
                        if (current && position > 0 && total > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: LinearProgressIndicator(
                                value: position / total,
                                minHeight: 5,
                                color: foreground,
                                backgroundColor: foreground.withOpacity(0.2),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (current)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Icon(Icons.play_arrow_rounded, color: foreground),
                    )
                  else if (file == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Icon(Icons.extension_rounded, size: 20),
                    )
                  else ...[
                    WatchedButton(item: file),
                    FixMatchButton(item: file),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A cast member's photo, name and role. Opens what else they were in.
class _CastCard extends StatelessWidget {
  const _CastCard(this.person);

  final CastMember person;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: '${person.name}, ${person.character}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => Navigator.of(context).push(
          mediaRoute<void>(MediaPersonScreen(id: person.id, name: person.name)),
        ),
        child: SizedBox(
          width: 96,
          child: Column(
            children: [
              ClipOval(
                child: SizedBox.square(
                  dimension: 88,
                  child: MediaArtwork(path: person.photoPath, size: 'w185'),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                person.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelMedium,
              ),
              Text(
                person.character,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
