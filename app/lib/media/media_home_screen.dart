import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/components.dart';
import '../ui/orbit_icons.dart';
import '../music/music_home_screen.dart';
import '../ui/tokens.dart';
import 'media_channels_screen.dart';
import 'media_detail_screen.dart';
import 'media_review_screen.dart';
import 'media_search_screen.dart';
import 'media_mdblist_screen.dart';
import 'media_simkl_screen.dart';
import 'media_trakt_screen.dart';
import 'media_library.dart';
import 'media_providers.dart';
import 'media_models.dart';
import 'media_widgets.dart';
import 'tmdb_client.dart';

/// Continue watching, then trending, popular and recently added rows.
class MediaHomeScreen extends ConsumerStatefulWidget {
  const MediaHomeScreen({super.key});

  @override
  ConsumerState<MediaHomeScreen> createState() => _MediaHomeScreenState();
}

class _MediaHomeScreenState extends ConsumerState<MediaHomeScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(mediaLibraryProvider).refresh());
  }

  void _open(Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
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
  Widget build(BuildContext context) {
    final library = ref.watch(mediaLibraryProvider);
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final problem = switch (library.problem) {
      MediaProblem.noToken => l10n.mediaNeedToken,
      MediaProblem.badToken => l10n.mediaBadToken,
      MediaProblem.offline => l10n.mediaOffline,
      MediaProblem.telegram => l10n.mediaTelegramProblem,
      null => null,
    };
    final rows = [
      (l10n.mediaTrendingMovies, library.rowTitles(DiscoverRow.trendingMovies)),
      (l10n.mediaTrendingSeries, library.rowTitles(DiscoverRow.trendingSeries)),
      (l10n.mediaPopularMovies, library.rowTitles(DiscoverRow.popularMovies)),
      (l10n.mediaPopularSeries, library.rowTitles(DiscoverRow.popularSeries)),
      (l10n.mediaRecentlyAdded, library.recentlyAdded),
    ];
    final unmatched = library.unmatched;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: library.refresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 120),
          children: [
            Padding(
              padding: const EdgeInsets.all(OrbitSpacing.page),
              child: Row(
                children: [
                  Expanded(
                    child: Text(l10n.tabMedia, style: text.headlineMedium),
                  ),
                  IconButton(
                    key: const ValueKey('media-search'),
                    tooltip: l10n.mediaSearch,
                    icon: const Icon(Icons.search_rounded),
                    onPressed: () => _open(const MediaSearchScreen()),
                  ),
                  IconButton(
                    tooltip: l10n.mediaTokenTitle,
                    icon: const Icon(Icons.key_rounded),
                    onPressed: _editToken,
                  ),
                  PopupMenuButton<Widget>(
                    key: const ValueKey('media-sync'),
                    tooltip: l10n.mediaSync,
                    icon: const Icon(Icons.sync_rounded),
                    onSelected: _open,
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: MediaSimklScreen(),
                        child: Text('Simkl'),
                      ),
                      PopupMenuItem(
                        value: MediaTraktScreen(),
                        child: Text('Trakt'),
                      ),
                      PopupMenuItem(
                        value: MediaMdbListScreen(),
                        child: Text('MDBList'),
                      ),
                    ],
                  ),
                  IconButton(
                    key: const ValueKey('media-channels'),
                    tooltip: l10n.mediaChannels,
                    icon: const OrbitIcon(OrbitGlyph.add),
                    onPressed: () => _open(const MediaChannelsScreen()),
                  ),
                ],
              ),
            ),
            if (library.busy) const LinearProgressIndicator(),
            ListTile(
              key: const ValueKey('media-music'),
              leading: const Icon(Icons.library_music_rounded),
              title: Text(l10n.musicTitle),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _open(const MusicHomeScreen()),
            ),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.all(OrbitSpacing.page),
                child: Text(
                  problem,
                  style: text.bodyMedium?.copyWith(color: OrbitColors.warning),
                ),
              ),
            if (library.channels.isEmpty)
              OrbitEmptyState(
                glyph: OrbitGlyph.play,
                title: l10n.mediaEmptyTitle,
                body: l10n.mediaEmptyBody,
                primaryLabel: l10n.mediaAddChannel,
                onPrimary: () => _open(const MediaChannelsScreen()),
              ),
            if (library.continueWatching.isNotEmpty)
              _ContinueRow(library: library),
            if (unmatched.isNotEmpty)
              ListTile(
                key: const ValueKey('media-review'),
                leading: const Icon(Icons.folder_rounded),
                title: Text(l10n.mediaForReview),
                subtitle: Text(l10n.mediaFileCount(unmatched.length)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _open(const MediaReviewScreen()),
              ),
            for (final (label, titles) in rows)
              if (titles.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    OrbitSpacing.page,
                    OrbitSpacing.section,
                    OrbitSpacing.page,
                    OrbitSpacing.three,
                  ),
                  child: Text(label, style: text.titleLarge),
                ),
                SizedBox(
                  height: 188 + 8 + MediaQuery.textScalerOf(context).scale(44),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: OrbitSpacing.page,
                    ),
                    itemCount: titles.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: OrbitSpacing.three),
                    itemBuilder: (_, index) => PosterCard(
                      title: titles[index],
                      owned: library.owns(titles[index].key),
                      watched: library.isTitleWatched(titles[index].key),
                      onTap: () => _open(
                        MediaDetailScreen(titleKey: titles[index].key),
                      ),
                    ),
                  ),
                ),
              ],
            Padding(
              padding: const EdgeInsets.all(OrbitSpacing.page),
              child: Text(
                tmdbAttribution,
                style:
                    text.bodySmall?.copyWith(color: OrbitColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContinueRow extends ConsumerWidget {
  const _ContinueRow({required this.library});

  final MediaLibrary library;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    const white = Colors.white;
    return SizedBox(
      height: 160,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: OrbitSpacing.page),
        itemCount: library.continueWatching.length,
        separatorBuilder: (_, __) => const SizedBox(width: OrbitSpacing.three),
        itemBuilder: (context, index) {
          final (:item, :positionMs, updatedAt: _) =
              library.continueWatching[index];
          final TitleInfo? title = library.titles[item.titleKey];
          final total = item.durationSeconds * 1000;
          return InkWell(
            onTap: () => playMediaItem(context, ref, item),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(OrbitRadii.medium),
              child: SizedBox(
                width: 286,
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
                        ),
                      ),
                    ),
                    Positioned(
                      left: OrbitSpacing.three,
                      right: OrbitSpacing.three,
                      bottom: OrbitSpacing.three,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (item.season != null)
                            Text(
                              'S${item.season} E${item.episode}',
                              style: text.labelSmall?.copyWith(color: white),
                            ),
                          Text(
                            title?.name ?? item.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium?.copyWith(color: white),
                          ),
                          if (positionMs == 0)
                            Text(
                              context.l10n.mediaUpNext,
                              style: text.labelSmall?.copyWith(color: white),
                            )
                          else if (total > 0) ...[
                            Text(
                              formatRemaining(context.l10n, total - positionMs),
                              style: text.labelSmall?.copyWith(color: white),
                            ),
                            const SizedBox(height: OrbitSpacing.two),
                            LinearProgressIndicator(
                              value: positionMs / total,
                              minHeight: 3,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
