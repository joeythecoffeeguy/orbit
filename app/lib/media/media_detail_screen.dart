import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/format.dart';
import '../ui/tokens.dart';
import 'mdblist.dart';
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
    final library = ref.watch(mediaLibraryProvider);
    final title = library.titles[widget.titleKey];
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    if (title == null) return Scaffold(appBar: AppBar());
    final versions = library.versionsOf(widget.titleKey);
    final facts = [
      if (title.year != null) '${title.year}',
      if (title.rating > 0) '★ ${title.rating.toStringAsFixed(1)}',
      if (_details?.runtimeMinutes != null)
        l10n.mediaMinutes(_details!.runtimeMinutes!),
      ...?_details?.genres.take(3),
    ].join(' · ');
    final trailers = _details?.trailers ?? const <Trailer>[];
    final cast = _details?.cast ?? const <CastMember>[];
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.only(bottom: OrbitSpacing.eight),
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: MediaArtwork(path: title.backdropPath, size: 'w780'),
          ),
          Padding(
            padding: const EdgeInsets.all(OrbitSpacing.page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title.name, style: text.headlineSmall),
                Text(
                  facts,
                  style: text.bodySmall
                      ?.copyWith(color: OrbitColors.textSecondary),
                ),
                if (_ratings.isNotEmpty) ...[
                  const SizedBox(height: OrbitSpacing.two),
                  Wrap(
                    key: const ValueKey('media-ratings'),
                    spacing: OrbitSpacing.three,
                    children: [
                      for (final rating in _ratings)
                        Text(
                          '${rating.source} ${rating.value}',
                          style: text.labelMedium,
                        ),
                    ],
                  ),
                  Text(
                    l10n.mdblistAttribution,
                    style: text.bodySmall
                        ?.copyWith(color: OrbitColors.textSecondary),
                  ),
                ],
                const SizedBox(height: OrbitSpacing.three),
                Text(
                  title.overview,
                  style: text.bodyMedium
                      ?.copyWith(color: OrbitColors.textSecondary),
                ),
                const SizedBox(height: OrbitSpacing.four),
                if (trailers.isNotEmpty) ...[
                  Text(l10n.mediaTrailers, style: text.titleSmall),
                  const SizedBox(height: OrbitSpacing.two),
                  Wrap(
                    spacing: OrbitSpacing.two,
                    children: [
                      for (final trailer in trailers)
                        ActionChip(
                          avatar: const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            trailer.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPressed: () => ref.read(mediaOpenUrlProvider)(
                            Uri.https(
                              'www.youtube.com',
                              '/watch',
                              {'v': trailer.youtubeKey},
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: OrbitSpacing.four),
                ],
                if (cast.isNotEmpty) ...[
                  Text(l10n.mediaCast, style: text.titleSmall),
                  const SizedBox(height: OrbitSpacing.two),
                  SizedBox(
                    height: 96 + MediaQuery.textScalerOf(context).scale(56),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: cast.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: OrbitSpacing.three),
                      itemBuilder: (_, index) => _CastCard(cast[index]),
                    ),
                  ),
                  const SizedBox(height: OrbitSpacing.four),
                ],
                if (versions.isEmpty)
                  Text(l10n.mediaNotInChannels, style: text.titleSmall)
                else if (title.kind == MediaKind.movie) ...[
                  Text(l10n.mediaVersions, style: text.titleSmall),
                  for (final item in versions)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.play_arrow_rounded),
                      title: Text(
                        qualityOf(item.fileName) ?? item.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                ],
              ],
            ),
          ),
          if (title.kind == MediaKind.tv)
            ..._showBody(library, title, versions),
        ],
      ),
    );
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
    final names = {for (final e in listed) e.number: e.name};
    return [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: OrbitSpacing.page),
        child: Row(
          children: [
            for (final number in _seasons)
              Padding(
                padding: const EdgeInsets.only(right: OrbitSpacing.two),
                child: ChoiceChip(
                  label: Text(l10n.mediaSeason(number)),
                  selected: number == season,
                  onSelected: (_) => _select(title.tmdbId, number),
                ),
              ),
          ],
        ),
      ),
      for (final number in numbers)
        ListTile(
          enabled: files.containsKey(number),
          leading: Text('$number'),
          title: Text(names[number] ?? files[number]!.fileName),
          subtitle: Text(
            files.containsKey(number)
                ? _sourceLine(library, files[number]!)
                : l10n.mediaNotInChannels,
          ),
          trailing: files.containsKey(number)
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    WatchedButton(item: files[number]!),
                    FixMatchButton(item: files[number]!),
                  ],
                )
              : null,
          onTap: files.containsKey(number)
              ? () => playMediaItem(context, ref, files[number]!)
              : null,
        ),
    ];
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
        borderRadius: BorderRadius.circular(OrbitRadii.medium),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MediaPersonScreen(id: person.id, name: person.name),
          ),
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
              const SizedBox(height: OrbitSpacing.two),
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
                style:
                    text.bodySmall?.copyWith(color: OrbitColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
