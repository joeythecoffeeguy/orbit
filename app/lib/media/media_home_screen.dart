import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../main.dart';
import '../music/music_home_screen.dart';
import '../music/music_theme.dart';
import '../music/music_widgets.dart';
import 'live_tv_screen.dart';
import 'media_addon_screens.dart';
import 'media_channels_screen.dart';
import 'media_collections.dart';
import 'media_detail_screen.dart';
import 'media_review_screen.dart';
import 'media_search_screen.dart';
import 'media_mdblist_screen.dart';
import 'media_simkl_screen.dart';
import 'media_trakt_screen.dart';
import 'media_library.dart';
import 'media_player_options_screen.dart';
import 'media_home_layout.dart';
import 'media_party_screen.dart';
import 'media_providers.dart';
import 'watch_party.dart';
import 'media_server_screens.dart';
import '../viewer/player_options.dart';
import 'media_models.dart';
import 'media_widgets.dart';
import 'tmdb_client.dart';

/// Continue watching, then trending, popular and recently added rows.
class MediaHomeScreen extends ConsumerStatefulWidget {
  const MediaHomeScreen({super.key});

  @override
  ConsumerState<MediaHomeScreen> createState() => _MediaHomeScreenState();
}

enum _Tab { home, movies, series, watchlist }

class _MediaHomeScreenState extends ConsumerState<MediaHomeScreen> {
  /// The context below [MediaTheme], where its colours and type apply.
  late BuildContext _inner;

  var _tab = _Tab.home;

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

  Future<void> _editToken() async {
    final l10n = context.l10n;
    final controller = TextEditingController();
    final token = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.mediaTokenTitle),
        content: TextField(
          controller: controller,
          obscureText: true,
          decoration: InputDecoration(labelText: l10n.mediaTokenLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(l10n.mediaCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, controller.text),
            child: Text(l10n.mediaSave),
          ),
        ],
      ),
    );
    if (token == null || token.trim().isEmpty || !mounted) return;
    await ref.read(mediaLibraryProvider).setToken(token);
  }

  @override
  Widget build(BuildContext context) =>
      MediaTheme(child: Builder(builder: _page));

  Widget _page(BuildContext context) {
    _inner = context;
    final library = ref.watch(mediaLibraryProvider);
    final l10n = context.l10n;
    final theme = Theme.of(_inner);
    final scheme = theme.colorScheme;
    final unmatched = library.unmatched;
    final tabs = {
      _Tab.home: l10n.musicHome,
      _Tab.movies: l10n.mediaKindMovies,
      _Tab.series: l10n.mediaSeriesTab,
      if (library.watchlist.isNotEmpty) _Tab.watchlist: l10n.mediaWatchlist,
    };
    final tab = tabs.containsKey(_tab) ? _tab : _Tab.home;
    return ColoredBox(
      color: mediaHeaderColor(scheme),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              child: Row(
                children: [
                  if (MediaQuery.sizeOf(context).width < 720) ...[
                    MusicRoundButton(
                      key: const ValueKey('media-menu'),
                      icon: Icons.menu_rounded,
                      tooltip: l10n.tabLibrary,
                      onPressed: () {
                        ref.read(selectedTabProvider.notifier).state = 0;
                        ref.read(libraryDrawerRequestProvider.notifier).state++;
                      },
                    ),
                    const SizedBox(width: 10),
                  ] else
                    const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.tabMedia,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: roundedSans(28, FontWeight.w700)
                          .copyWith(color: scheme.onSurface),
                    ),
                  ),
                  MusicRoundButton(
                    key: const ValueKey('media-search'),
                    icon: Icons.search_rounded,
                    tooltip: l10n.mediaSearch,
                    onPressed: () => _open(const MediaSearchScreen()),
                  ),
                  PopupMenuButton<Object>(
                    key: const ValueKey('media-sync'),
                    tooltip: l10n.mediaSync,
                    onSelected: (choice) =>
                        choice is Widget ? _open(choice) : _editToken(),
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: MediaSimklScreen(),
                        child: Text('Simkl'),
                      ),
                      const PopupMenuItem(
                        value: MediaTraktScreen(),
                        child: Text('Trakt'),
                      ),
                      const PopupMenuItem(
                        value: MediaMdbListScreen(),
                        child: Text('MDBList'),
                      ),
                      PopupMenuItem(
                        key: const ValueKey('media-token'),
                        value: 0,
                        child: Text(l10n.mediaTokenTitle),
                      ),
                    ],
                    // Drawn as the other round buttons; the menu opens it.
                    child: IgnorePointer(
                      child: MusicRoundButton(
                        icon: Icons.sync_rounded,
                        tooltip: l10n.mediaSync,
                        onPressed: () {},
                      ),
                    ),
                  ),
                  MusicRoundButton(
                    key: const ValueKey('media-channels'),
                    icon: Icons.add_rounded,
                    tooltip: l10n.mediaChannels,
                    onPressed: () => _open(const MediaChannelsScreen()),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  for (final entry in tabs.entries)
                    MusicPillTab(
                      key: ValueKey('media-tab-${entry.key.name}'),
                      label: entry.value,
                      selected: tab == entry.key,
                      onTap: () => setState(() => _tab = entry.key),
                    ),
                  if (unmatched.isNotEmpty)
                    MusicPillTab(
                      key: const ValueKey('media-review'),
                      label: '${l10n.mediaForReview} · ${unmatched.length}',
                      selected: false,
                      onTap: () => _open(const MediaReviewScreen()),
                    ),
                  MusicPillTab(
                    key: const ValueKey('media-live'),
                    label: l10n.liveTitle,
                    selected: false,
                    onTap: () => _open(const LiveTvScreen()),
                  ),
                  MusicPillTab(
                    key: const ValueKey('media-discover'),
                    label: l10n.discoverTitle,
                    selected: false,
                    onTap: () => _open(const MediaDiscoverScreen()),
                  ),
                  MusicPillTab(
                    key: const ValueKey('media-calendar'),
                    label: l10n.calendarTitle,
                    selected: false,
                    onTap: () => _open(const MediaCalendarScreen()),
                  ),
                  MusicPillTab(
                    key: const ValueKey('media-downloads'),
                    label: l10n.downloadsTitle,
                    selected: false,
                    onTap: () => _open(const MediaDownloadsScreen()),
                  ),
                  MusicPillTab(
                    key: const ValueKey('media-profiles'),
                    label: l10n.profilesTitle,
                    selected: false,
                    onTap: () => _open(const MediaProfilesScreen()),
                  ),
                  MusicPillTab(
                    key: const ValueKey('media-servers'),
                    label: l10n.serversTitle,
                    selected: false,
                    onTap: () => _open(const MediaServersScreen()),
                  ),
                  if (ref.watch(watchPartyProvider).available)
                    MusicPillTab(
                      key: const ValueKey('media-party'),
                      label: l10n.partyTitle,
                      selected:
                          ref.watch(watchPartyProvider).role != PartyRole.none,
                      onTap: () => _open(const MediaPartyScreen()),
                    ),
                  MusicPillTab(
                    key: const ValueKey('media-layout'),
                    label: l10n.layoutTitle,
                    selected: false,
                    onTap: () => _open(const MediaHomeLayoutScreen()),
                  ),
                  MusicPillTab(
                    key: const ValueKey('media-playback'),
                    label: l10n.playerOptionsTitle,
                    selected: false,
                    onTap: () => _open(const MediaPlayerOptionsScreen()),
                  ),
                  MusicPillTab(
                    key: const ValueKey('media-music'),
                    label: l10n.musicTitle,
                    selected: false,
                    onTap: () => _open(const MusicHomeScreen()),
                  ),
                ],
              ),
            ),
            if (library.busy) const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 6),
            Expanded(
              child: Material(
                color: scheme.surface,
                clipBehavior: Clip.antiAlias,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(40)),
                ),
                child: RefreshIndicator(
                  onRefresh: library.refresh,
                  child: switch (tab) {
                    _Tab.home => _home(library),
                    _Tab.movies =>
                      _grid(library, library.owned(MediaKind.movie)),
                    _Tab.series => _grid(library, library.owned(MediaKind.tv)),
                    _Tab.watchlist => _grid(library, library.watchlist),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openTitle(TitleInfo title) =>
      _open(MediaDetailScreen(titleKey: title.key));

  Widget _grid(MediaLibrary library, List<TitleInfo> titles) {
    if (titles.isEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(40),
            child: Text(
              context.l10n.mediaNothingHere,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }
    return PosterGrid(
      titles: titles,
      library: library,
      onOpen: _openTitle,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 120),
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
    final cardWidth = layout.posterWidth;
    return ListView(
      padding: const EdgeInsets.only(top: 14, bottom: 120),
      children: [
        if (problem != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 8),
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
          if (titles.isNotEmpty) ...[
            _SectionTitle(
              label,
              onSeeAll: () => _open(
                _AllTitlesScreen(label: label, titles: titles),
              ),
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
        if (layout.shows(HomeRow.collections))
          for (final collection in ref.watch(mediaCollectionsProvider).all)
            CollectionRow(collection: collection, width: cardWidth),
        Padding(
          padding: const EdgeInsets.fromLTRB(60, 18, 60, 0),
          child: MediaPill(
            key: const ValueKey('media-collections'),
            icon: Icons.view_carousel_rounded,
            label: l10n.collectionsTitle,
            height: 52,
            onPressed: () => _open(const MediaCollectionsScreen()),
          ),
        ),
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
}

/// A row's heading, with See all when the row can be opened in full.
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
