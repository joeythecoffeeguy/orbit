import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../main.dart';
import '../music/music_theme.dart';
import '../music/music_widgets.dart';
import '../viewer/player_options.dart';
import 'live_tv_screen.dart';
import 'media_addon_screens.dart';
import 'media_channels_screen.dart';
import 'media_collections.dart';
import 'media_detail_screen.dart';
import 'media_home_layout.dart';
import 'media_library.dart';
import 'media_models.dart';
import 'media_providers.dart';
import 'media_review_screen.dart';
import 'media_search_screen.dart';
import 'media_server_screens.dart';
import 'media_settings_screen.dart';
import 'media_widgets.dart';
import 'tmdb_client.dart';

/// Media: a home page under a banner, a search and discover page and the
/// library, switched from a bar floating over the bottom.
class MediaHomeScreen extends ConsumerStatefulWidget {
  const MediaHomeScreen({super.key});

  @override
  ConsumerState<MediaHomeScreen> createState() => _MediaHomeScreenState();
}

enum _Page { home, search, library }

enum _Shelf { all, movies, series, watchlist }

enum _Chart { trending, popular, recent }

enum _Sort { newest, name }

class _MediaHomeScreenState extends ConsumerState<MediaHomeScreen> {
  /// The context below [MediaTheme], where its colours and type apply.
  late BuildContext _inner;

  var _page = _Page.home;
  var _shelf = _Shelf.all;
  var _chart = _Chart.trending;
  var _kind = MediaKind.movie;
  var _ownedOnly = false;
  var _sort = _Sort.newest;

  @override
  void initState() {
    super.initState();
    final library = ref.read(mediaLibraryProvider);
    final notices = ref.read(episodeNoticesProvider);
    unawaited(
      library.refresh().then((_) async {
        if (!mounted) return;
        await notices.check(
          (now) => library.calendar(now: now),
          context.l10n,
        );
      }),
    );
    // Ready before the first video starts.
    unawaited(PlayerOptions.load(() => ref.read(databaseProvider)));
  }

  void _open(Widget screen) {
    Navigator.of(context).push(mediaRoute<void>(screen));
  }

  void _openTitle(TitleInfo title) =>
      _open(MediaDetailScreen(titleKey: title.key));

  @override
  Widget build(BuildContext context) =>
      MediaTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    _inner = context;
    final library = ref.watch(mediaLibraryProvider);
    final l10n = context.l10n;
    final scheme = Theme.of(_inner).colorScheme;
    final me = library.profiles
        .where((profile) => profile.id == library.activeProfile)
        .firstOrNull
        ?.name
        .trim();
    return ColoredBox(
      color: scheme.surface,
      child: Stack(
        children: [
          Positioned.fill(
            child: Material(
              color: scheme.surface,
              child: switch (_page) {
                _Page.home => RefreshIndicator(
                    onRefresh: library.refresh,
                    child: _home(library),
                  ),
                _Page.search => _discover(library),
                _Page.library => _shelves(library),
              },
            ),
          ),
          if (library.busy)
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: SafeArea(child: LinearProgressIndicator(minHeight: 2)),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: MediaFloatingNav(
              selected: switch (_page) {
                _Page.home => 'media-nav-home',
                _Page.search => 'media-nav-search',
                _Page.library => 'media-nav-library',
              },
              items: [
                MediaNavItem(
                  id: 'media-nav-home',
                  icon: Icons.home_rounded,
                  label: l10n.musicHome,
                ),
                MediaNavItem(
                  id: 'media-nav-search',
                  icon: Icons.search_rounded,
                  label: l10n.navSearch,
                ),
                MediaNavItem(
                  id: 'media-nav-library',
                  icon: Icons.video_library_rounded,
                  label: l10n.tabLibrary,
                ),
                MediaNavItem(
                  id: 'media-live',
                  icon: Icons.live_tv_rounded,
                  label: l10n.liveTitle,
                ),
                MediaNavItem(
                  id: 'media-me',
                  icon: Icons.account_circle_rounded,
                  label: l10n.navMe,
                  avatar: me == null || me.isEmpty
                      ? null
                      : me.characters.first.toUpperCase(),
                ),
              ],
              onTap: (id) => switch (id) {
                'media-nav-home' => setState(() => _page = _Page.home),
                'media-nav-search' => setState(() => _page = _Page.search),
                'media-nav-library' => setState(() => _page = _Page.library),
                'media-live' => _open(const LiveTvScreen()),
                _ => _open(const MediaProfilesScreen()),
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Menu on the left, add channels and settings on the right.
  Widget _topButtons() {
    final l10n = context.l10n;
    return Row(
      children: [
        if (MediaQuery.sizeOf(context).width < 720)
          MusicRoundButton(
            key: const ValueKey('media-menu'),
            icon: Icons.menu_rounded,
            tooltip: l10n.tabLibrary,
            onPressed: () {
              ref.read(selectedTabProvider.notifier).state = 0;
              ref.read(libraryDrawerRequestProvider.notifier).state++;
            },
          ),
        const Spacer(),
        MusicRoundButton(
          key: const ValueKey('media-channels'),
          icon: Icons.add_rounded,
          tooltip: l10n.mediaChannels,
          onPressed: () => _open(const MediaChannelsScreen()),
        ),
        MusicRoundButton(
          key: const ValueKey('media-settings'),
          icon: Icons.tune_rounded,
          tooltip: l10n.settingsTitle,
          onPressed: () => _open(const MediaSettingsScreen()),
        ),
      ],
    );
  }

  Widget _row(MediaLibrary library, String label, List<TitleInfo> titles) {
    final cardWidth = ref.watch(mediaHomeLayoutProvider).posterWidth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          label,
          onSeeAll: () => _open(_AllTitlesScreen(label: label, titles: titles)),
        ),
        SizedBox(
          height: PosterCard.posterHeight(cardWidth) +
              7 +
              MediaQuery.textScalerOf(context).scale(44),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: titles.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, index) => PosterCard(
              width: cardWidth,
              title: titles[index],
              owned: library.owns(titles[index].key),
              watched: library.isTitleWatched(titles[index].key),
              onTap: () => _openTitle(titles[index]),
            ),
          ),
        ),
      ],
    );
  }

  Widget _home(MediaLibrary library) {
    final l10n = context.l10n;
    final theme = Theme.of(_inner);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final problem = switch (library.problem) {
      MediaProblem.noToken => l10n.mediaNeedToken,
      MediaProblem.badToken => l10n.mediaBadToken,
      MediaProblem.offline => l10n.mediaOffline,
      MediaProblem.telegram => l10n.mediaTelegramProblem,
      null => null,
    };
    final layout = ref.watch(mediaHomeLayoutProvider);
    final rows = [
      if (layout.shows(HomeRow.trendingMovies))
        (
          l10n.mediaTrendingMovies,
          library.rowTitles(DiscoverRow.trendingMovies),
        ),
      if (layout.shows(HomeRow.trendingSeries))
        (
          l10n.mediaTrendingSeries,
          library.rowTitles(DiscoverRow.trendingSeries),
        ),
      if (layout.shows(HomeRow.popularMovies))
        (l10n.mediaPopularMovies, library.rowTitles(DiscoverRow.popularMovies)),
      if (layout.shows(HomeRow.popularSeries))
        (l10n.mediaPopularSeries, library.rowTitles(DiscoverRow.popularSeries)),
      if (layout.shows(HomeRow.recentlyAdded))
        (l10n.mediaRecentlyAdded, library.recentlyAdded),
    ];
    // The banner: what is new in the channels, or else what is trending.
    final fresh = library.recentlyAdded;
    final pool = fresh.isNotEmpty
        ? fresh
        : library.rowTitles(DiscoverRow.trendingMovies);
    bool hasArt(TitleInfo title) =>
        title.backdropPath != null || title.posterPath != null;
    // Titles with a picture come first.
    final featured = [
      ...pool.where(hasArt),
      ...pool.where((title) => !hasArt(title)),
    ].take(6).toList();
    final top = MediaQuery.paddingOf(context).top;
    return ListView(
      padding: const EdgeInsets.only(bottom: mediaNavRoom),
      children: [
        if (featured.isEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(14, top + 6, 14, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _topButtons(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
                  child: Text(
                    l10n.tabMedia,
                    style: roundedSans(40, FontWeight.w800)
                        .copyWith(color: scheme.onSurface),
                  ),
                ),
              ],
            ),
          )
        else
          Stack(
            children: [
              MediaHero(
                key: const ValueKey('media-hero'),
                playLabel: l10n.mediaPlay,
                height: 470 + top,
                items: [
                  for (final title in featured)
                    MediaHeroItem(
                      art: MediaArtwork(
                        path: title.backdropPath ?? title.posterPath,
                        size: 'w780',
                      ),
                      tag: fresh.isNotEmpty
                          ? l10n.heroNew
                          : l10n.discoverTrending,
                      title: title.name,
                      meta: [
                        if (title.kind == MediaKind.movie)
                          l10n.mediaMovie
                        else
                          l10n.mediaSeries,
                        if (title.year != null) '${title.year}',
                        if (title.rating > 0)
                          '★ ${title.rating.toStringAsFixed(1)}',
                      ].join(' · '),
                      onOpen: () => _openTitle(title),
                      onPlay: () => _openTitle(title),
                      secondIcon: library.inWatchlist(title.key)
                          ? Icons.check_rounded
                          : Icons.add_rounded,
                      secondLabel: l10n.mediaWatchlist,
                      onSecond: () => unawaited(
                        library.setWatchlist(
                          title.key,
                          !library.inWatchlist(title.key),
                        ),
                      ),
                    ),
                ],
              ),
              Positioned(
                left: 14,
                right: 14,
                top: top + 6,
                child: _topButtons(),
              ),
            ],
          ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
            child: Text(
              problem,
              style: text.bodyMedium?.copyWith(color: scheme.error),
            ),
          ),
        if (library.channels.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 40, 32, 24),
            child: Column(
              children: [
                Icon(Icons.movie_rounded, size: 56, color: scheme.primary),
                const SizedBox(height: 16),
                Text(
                  l10n.mediaEmptyTitle,
                  textAlign: TextAlign.center,
                  style: text.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.mediaEmptyBody,
                  textAlign: TextAlign.center,
                  style:
                      text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => _open(const MediaChannelsScreen()),
                  child: Text(l10n.mediaAddChannel),
                ),
              ],
            ),
          ),
        if (library.continueWatching.isNotEmpty &&
            layout.shows(HomeRow.continueWatching)) ...[
          _SectionTitle(l10n.mediaContinueWatching),
          _ContinueRow(library: library),
        ],
        for (final (label, titles) in rows)
          if (titles.isNotEmpty) _row(library, label, titles),
        if (layout.shows(HomeRow.collections))
          for (final collection in ref.watch(mediaCollectionsProvider).all)
            CollectionRow(collection: collection, width: layout.posterWidth),
        Padding(
          padding: const EdgeInsets.all(22),
          child: Text(
            tmdbAttribution,
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }

  Widget _bigTitle(String label, {bool thin = false}) => Text(
        label,
        style: roundedSans(40, thin ? FontWeight.w500 : FontWeight.w800)
            .copyWith(color: Theme.of(_inner).colorScheme.onSurface),
      );

  /// The search box, then lists to browse chosen from three boxes.
  Widget _discover(MediaLibrary library) {
    final l10n = context.l10n;
    final theme = Theme.of(_inner);
    final scheme = theme.colorScheme;
    final movies = _kind == MediaKind.movie;
    final kinds = [
      (MediaKind.movie, l10n.mediaKindMovies),
      (MediaKind.tv, l10n.mediaSeries),
    ];
    final charts = [
      (_Chart.trending, l10n.discoverTrending),
      (_Chart.popular, l10n.discoverPopular),
      (_Chart.recent, l10n.mediaRecentlyAdded),
    ];
    final shows = [
      (false, l10n.discoverEverything),
      (true, l10n.discoverOwned),
    ];
    var titles = switch (_chart) {
      _Chart.trending => library.rowTitles(
          movies ? DiscoverRow.trendingMovies : DiscoverRow.trendingSeries,
        ),
      _Chart.popular => library.rowTitles(
          movies ? DiscoverRow.popularMovies : DiscoverRow.popularSeries,
        ),
      _Chart.recent => [
          for (final title in library.recentlyAdded)
            if (title.kind == _kind) title,
        ],
    };
    if (_ownedOnly) {
      titles = [
        for (final title in titles)
          if (library.owns(title.key)) title,
      ];
    }
    String labelOf<T>(List<(T, String)> options, T value) =>
        options.firstWhere((option) => option.$1 == value).$2;
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, box) {
          const gap = 12.0;
          final inner = box.maxWidth - 36;
          final columns = (inner / 130).floor().clamp(2, 8);
          final width = (inner - gap * (columns - 1)) / columns;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _bigTitle(l10n.navSearch),
                      const SizedBox(height: 12),
                      Material(
                        key: const ValueKey('media-search'),
                        color: scheme.surfaceContainerHigh,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(color: scheme.outlineVariant),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _open(const MediaSearchScreen()),
                          child: SizedBox(
                            height: 54,
                            child: Row(
                              children: [
                                const SizedBox(width: 16),
                                Icon(
                                  Icons.search_rounded,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    l10n.mediaSearch,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      _bigTitle(l10n.discoverTitle, thin: true),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            MediaDrop(
                              key: const ValueKey('discover-kind'),
                              label: labelOf(kinds, _kind),
                              onTap: () async {
                                final picked = await showMediaChoice(
                                  _inner,
                                  title: l10n.discoverShow,
                                  options: kinds,
                                  selected: _kind,
                                );
                                if (picked != null && mounted) {
                                  setState(() => _kind = picked);
                                }
                              },
                            ),
                            MediaDrop(
                              key: const ValueKey('discover-chart'),
                              label: labelOf(charts, _chart),
                              onTap: () async {
                                final picked = await showMediaChoice(
                                  _inner,
                                  title: l10n.discoverList,
                                  options: charts,
                                  selected: _chart,
                                );
                                if (picked != null && mounted) {
                                  setState(() => _chart = picked);
                                }
                              },
                            ),
                            MediaDrop(
                              key: const ValueKey('discover-owned'),
                              label: labelOf(shows, _ownedOnly),
                              onTap: () async {
                                final picked = await showMediaChoice(
                                  _inner,
                                  title: l10n.discoverFrom,
                                  options: shows,
                                  selected: _ownedOnly,
                                );
                                if (picked != null && mounted) {
                                  setState(() => _ownedOnly = picked);
                                }
                              },
                            ),
                            MediaDrop(
                              key: const ValueKey('media-discover'),
                              label: l10n.addonManage,
                              icon: Icons.chevron_right_rounded,
                              onTap: () => _open(const MediaDiscoverScreen()),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          l10n.discoverDimmed,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (titles.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: mediaNavRoom),
                    child: MediaEmpty(
                      icon: Icons.explore_rounded,
                      message: library.hasToken
                          ? l10n.mediaNothingHere
                          : l10n.mediaNeedToken,
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, mediaNavRoom),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: gap,
                      mainAxisSpacing: 14,
                      mainAxisExtent: PosterCard.posterHeight(width) +
                          7 +
                          MediaQuery.textScalerOf(context).scale(44),
                    ),
                    itemCount: titles.length,
                    itemBuilder: (_, index) => PosterCard(
                      key: ValueKey('discover-$index'),
                      width: width,
                      title: titles[index],
                      owned: library.owns(titles[index].key),
                      watched: library.isTitleWatched(titles[index].key),
                      onTap: () => _openTitle(titles[index]),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// What the channels hold, as rows or as one grid.
  Widget _shelves(MediaLibrary library) {
    final l10n = context.l10n;
    final scheme = Theme.of(_inner).colorScheme;
    final unmatched = library.unmatched;
    final sorts = [
      (_Sort.newest, l10n.sortNewest),
      (_Sort.name, l10n.sortName),
    ];
    List<TitleInfo> sorted(List<TitleInfo> titles) => [...titles]..sort(
        (a, b) => _sort == _Sort.name
            ? a.name.toLowerCase().compareTo(b.name.toLowerCase())
            : (b.year ?? 0) - (a.year ?? 0),
      );
    final movies = sorted(library.owned(MediaKind.movie));
    final series = sorted(library.owned(MediaKind.tv));
    final labels = {
      _Shelf.all: l10n.liveAll,
      _Shelf.movies: l10n.mediaKindMovies,
      _Shelf.series: l10n.mediaSeriesTab,
      if (library.watchlist.isNotEmpty || _shelf == _Shelf.watchlist)
        _Shelf.watchlist: l10n.mediaWatchlist,
    };
    Widget grid(List<TitleInfo> titles) => titles.isEmpty
        ? ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(40),
                child: Text(
                  l10n.mediaNothingHere,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          )
        : PosterGrid(
            titles: titles,
            library: library,
            onOpen: _openTitle,
            padding: const EdgeInsets.fromLTRB(18, 8, 18, mediaNavRoom),
          );
    Widget action(String id, IconData icon, String tip, Widget screen) =>
        IconButton(
          key: ValueKey(id),
          tooltip: tip,
          icon: Icon(icon, size: 26, color: scheme.onSurfaceVariant),
          onPressed: () => _open(screen),
        );
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 8, 0),
            child: Row(
              children: [
                Expanded(child: _bigTitle(l10n.tabLibrary)),
                action(
                  'media-collections',
                  Icons.view_carousel_rounded,
                  l10n.collectionsTitle,
                  const MediaCollectionsScreen(),
                ),
                action(
                  'media-calendar',
                  Icons.calendar_month_rounded,
                  l10n.calendarTitle,
                  const MediaCalendarScreen(),
                ),
                action(
                  'media-downloads',
                  Icons.download_rounded,
                  l10n.downloadsTitle,
                  const MediaDownloadsScreen(),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                for (final entry in labels.entries)
                  MusicPillTab(
                    key: ValueKey('media-tab-${entry.key.name}'),
                    label: entry.value,
                    selected: _shelf == entry.key,
                    onTap: () => setState(() => _shelf = entry.key),
                  ),
                MusicPillTab(
                  key: const ValueKey('media-servers'),
                  label: l10n.serversTitle,
                  selected: false,
                  onTap: () => _open(const MediaServersScreen()),
                ),
                if (unmatched.isNotEmpty)
                  MusicPillTab(
                    key: const ValueKey('media-review'),
                    label: '${l10n.mediaForReview} · ${unmatched.length}',
                    selected: false,
                    onTap: () => _open(const MediaReviewScreen()),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
            child: MediaDrop(
              key: const ValueKey('library-sort'),
              label: sorts.firstWhere((sort) => sort.$1 == _sort).$2,
              onTap: () async {
                final picked = await showMediaChoice(
                  _inner,
                  title: l10n.sortBy,
                  options: sorts,
                  selected: _sort,
                );
                if (picked != null && mounted) setState(() => _sort = picked);
              },
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: library.refresh,
              child: switch (_shelf) {
                _Shelf.all => movies.isEmpty && series.isEmpty
                    ? grid(const [])
                    : ListView(
                        padding: const EdgeInsets.only(bottom: mediaNavRoom),
                        children: [
                          if (movies.isNotEmpty)
                            _row(library, l10n.mediaKindMovies, movies),
                          if (series.isNotEmpty)
                            _row(library, l10n.mediaSeriesTab, series),
                          for (final collection
                              in ref.watch(mediaCollectionsProvider).all)
                            CollectionRow(
                              collection: collection,
                              width: ref
                                  .watch(mediaHomeLayoutProvider)
                                  .posterWidth,
                            ),
                        ],
                      ),
                _Shelf.movies => grid(movies),
                _Shelf.series => grid(series),
                _Shelf.watchlist => grid(sorted(library.watchlist)),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label, {this.onSeeAll});

  final String label;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 16, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: roundedSans(21, FontWeight.w800)
                  .copyWith(color: scheme.onSurface),
            ),
          ),
          if (onSeeAll != null)
            Material(
              color: scheme.secondaryContainer,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onSeeAll,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Text(
                    context.l10n.mediaSeeAll,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSecondaryContainer,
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

/// Every title of one home row.
class _AllTitlesScreen extends ConsumerWidget {
  const _AllTitlesScreen({required this.label, required this.titles});

  final String label;
  final List<TitleInfo> titles;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MediaSheetScaffold(
        title: label,
        child: PosterGrid(
          titles: titles,
          library: ref.watch(mediaLibraryProvider),
          onOpen: (title) => Navigator.of(context).push(
            mediaRoute<void>(MediaDetailScreen(titleKey: title.key)),
          ),
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 32),
        ),
      );
}

/// What was left part-watched, as large cards with a play pill.
class _ContinueRow extends ConsumerWidget {
  const _ContinueRow({required this.library});

  final MediaLibrary library;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    const white = Colors.white;
    final width = (MediaQuery.sizeOf(context).width - 36).clamp(240.0, 420.0);
    return SizedBox(
      height: 206,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: library.continueWatching.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final (:item, :positionMs, updatedAt: _) =
              library.continueWatching[index];
          final TitleInfo? title = library.titles[item.titleKey];
          final total = item.durationSeconds * 1000;
          final left = positionMs == 0
              ? context.l10n.mediaUpNext
              : total > 0
                  ? formatRemaining(context.l10n, total - positionMs)
                  : null;
          return ClipRRect(
            key: ValueKey('media-continue-$index'),
            borderRadius: BorderRadius.circular(32),
            child: SizedBox(
              width: width,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MediaArtwork(path: title?.backdropPath, size: 'w780'),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black87],
                        stops: [0.2, 1],
                      ),
                    ),
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: () => playMediaItem(context, ref, item),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 18,
                    child: IgnorePointer(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [
                                    if (item.season != null)
                                      'S${item.season} · E${item.episode}',
                                    if (left != null) left,
                                  ].join(' · '),
                                  style: text.labelMedium?.copyWith(
                                    color: white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  title?.name ?? item.fileName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: roundedSans(24, FontWeight.w800)
                                      .copyWith(color: white),
                                ),
                                if (positionMs > 0 && total > 0) ...[
                                  const SizedBox(height: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(9),
                                    child: LinearProgressIndicator(
                                      value: positionMs / total,
                                      minHeight: 6,
                                      color: scheme.primary,
                                      backgroundColor: Colors.white24,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          DecoratedBox(
                            decoration: ShapeDecoration(
                              color: scheme.tertiaryFixedDim,
                              shape: const StadiumBorder(),
                            ),
                            child: SizedBox(
                              width: 74,
                              height: 54,
                              child: Icon(
                                Icons.play_arrow_rounded,
                                size: 32,
                                color: scheme.onTertiaryFixed,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
