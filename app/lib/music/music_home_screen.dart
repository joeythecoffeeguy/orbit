// Ported from PixelMusic's Library screen: tinted header, pill tabs, action
// row, and album and artist cards (GPL-3.0). See
// docs/THIRD_PARTY_NOTICES.md.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../media/media_widgets.dart';
import 'music_accounts_screen.dart';
import 'music_home_tab.dart';
import 'music_library.dart';
import 'music_list_screen.dart';
import 'music_models.dart';
import 'music_playlists.dart';
import 'music_providers.dart';
import 'music_sources_screen.dart';
import 'music_theme.dart';
import 'music_widgets.dart';

enum _Tab { home, songs, albums, artists, playlists, liked }

/// Music: Home, then the library as songs, albums, artists, playlists and
/// liked songs.
class MusicHomeScreen extends StatelessWidget {
  const MusicHomeScreen({super.key});

  @override
  Widget build(BuildContext context) => const MusicTheme(child: _Library());
}

class _Library extends ConsumerStatefulWidget {
  const _Library();

  @override
  ConsumerState<_Library> createState() => _LibraryState();
}

class _LibraryState extends ConsumerState<_Library> {
  var _tab = _Tab.home;
  var _searching = false;
  final _query = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(musicLibraryProvider).refresh());
  }

  @override
  void dispose() {
    _typing?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _open(Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  void _go(String id) {
    switch (id) {
      case 'music-tab-home':
        setState(() {
          _searching = false;
          _query.clear();
          _tab = _Tab.home;
        });
      case 'music-search-toggle':
        setState(() {
          _searching = !_searching;
          if (!_searching) _query.clear();
          // Search looks through the songs.
          if (_tab == _Tab.home || _tab == _Tab.playlists) _tab = _Tab.songs;
        });
      case 'music-nav-library':
        setState(() {
          _searching = false;
          _query.clear();
          if (_tab == _Tab.home || _tab == _Tab.playlists) _tab = _Tab.songs;
        });
      case 'music-tab-playlists':
        setState(() {
          _searching = false;
          _query.clear();
          _tab = _Tab.playlists;
        });
      default:
        _open(const MusicAccountsScreen());
    }
  }

  /// Back on the left, add sources on the right.
  Widget _topButtons() {
    final l10n = context.l10n;
    return Row(
      children: [
        MusicRoundButton(
          key: const ValueKey('music-back'),
          icon: Icons.arrow_back_rounded,
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const Spacer(),
        MusicRoundButton(
          key: const ValueKey('music-sources'),
          icon: Icons.add_rounded,
          tooltip: l10n.musicSources,
          onPressed: () => _open(const MusicSourcesScreen()),
        ),
      ],
    );
  }

  /// The newest albums, as the banner over Home.
  Widget _hero(MusicLibrary library) {
    final l10n = context.l10n;
    final player = ref.read(musicPlayerProvider);
    int newest(Album album) =>
        album.tracks.fold(0, (latest, t) => t.date > latest ? t.date : latest);
    final albums = [
      for (final album in library.albums)
        if (album.name.isNotEmpty) album,
    ]..sort((a, b) => newest(b) - newest(a));
    final top = MediaQuery.paddingOf(context).top;
    if (albums.isEmpty) {
      return Padding(
        padding: EdgeInsets.fromLTRB(14, top + 6, 14, 0),
        child: _topButtons(),
      );
    }
    return Stack(
      children: [
        MediaHero(
          key: const ValueKey('music-hero'),
          playLabel: l10n.musicPlay,
          height: 430 + top,
          items: [
            for (final album in albums.take(5))
              MediaHeroItem(
                art: FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox.square(
                    dimension: 320,
                    child: MusicCover(cover: album.cover, radius: 0),
                  ),
                ),
                tag: l10n.heroNewMusic,
                title: album.name,
                meta: [
                  l10n.heroAlbum,
                  if (album.artist.isNotEmpty) album.artist,
                  if (album.year != null) '${album.year}',
                ].join(' · '),
                detail: l10n.musicSongCount(album.tracks.length),
                onOpen: () => _open(
                  MusicListScreen(
                    title: album.name,
                    subtitle: album.artist,
                    tracks: album.tracks,
                    cover: album.cover,
                  ),
                ),
                onPlay: () => player.playAll(album.tracks),
                secondIcon: Icons.shuffle_rounded,
                secondLabel: l10n.musicShuffle,
                onSecond: () => player.playAll(album.tracks, shuffled: true),
              ),
          ],
        ),
        Positioned(left: 14, right: 14, top: top + 6, child: _topButtons()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(musicLibraryProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final home = _tab == _Tab.home && !_searching;
    final shelves = {
      _Tab.songs: l10n.musicSongs,
      _Tab.albums: l10n.musicAlbums,
      _Tab.artists: l10n.musicArtists,
      _Tab.liked: l10n.musicLiked,
    };
    final hasMusic = library.channels.isNotEmpty;
    return Scaffold(
      backgroundColor: scheme.surface,
      extendBody: true,
      body: Stack(
        children: [
          Padding(
            // Lists end above the bar floating over the bottom.
            padding: const EdgeInsets.only(bottom: 70),
            child: Column(
              children: [
                if (!home)
                  SafeArea(
                    bottom: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                          child: _topButtons(),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                          child: Text(
                            _searching
                                ? l10n.navSearch
                                : _tab == _Tab.playlists
                                    ? l10n.musicPlaylists
                                    : l10n.tabLibrary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: roundedSans(40, FontWeight.w800)
                                .copyWith(color: scheme.onSurface),
                          ),
                        ),
                        if (hasMusic && _tab != _Tab.playlists)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                            child: Row(
                              children: [
                                for (final entry in shelves.entries)
                                  MusicPillTab(
                                    key: ValueKey(
                                      'music-tab-${entry.key.name}',
                                    ),
                                    label: entry.value,
                                    selected: _tab == entry.key,
                                    onTap: () =>
                                        setState(() => _tab = entry.key),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                if (library.busy) const LinearProgressIndicator(minHeight: 3),
                if (library.tagsTotal > 0 && !home)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Row(
                      children: [
                        const SizedBox.square(
                          dimension: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.musicReadingTags(
                              library.tagsRead,
                              library.tagsTotal,
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (library.problem && !home)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(l10n.mediaTelegramProblem),
                  ),
                if (_searching && hasMusic)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: TextField(
                      key: const ValueKey('music-search'),
                      controller: _query,
                      autofocus: true,
                      // Wait for a pause in typing before searching.
                      onChanged: (_) {
                        _typing?.cancel();
                        _typing = Timer(
                          const Duration(milliseconds: 250),
                          () {
                            if (mounted) setState(() {});
                          },
                        );
                      },
                      decoration: InputDecoration(
                        hintText: l10n.musicSearch,
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: scheme.surfaceContainerHigh,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(color: scheme.outlineVariant),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: !hasMusic
                      ? Column(
                          children: [
                            if (home)
                              SafeArea(
                                bottom: false,
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(14, 6, 14, 0),
                                  child: _topButtons(),
                                ),
                              ),
                            Expanded(child: _empty(context)),
                          ],
                        )
                      : MediaQuery.removePadding(
                          context: context,
                          removeTop: true,
                          child: RefreshIndicator(
                            onRefresh: library.refresh,
                            child: _content(library),
                          ),
                        ),
                ),
              ],
            ),
          ),
          // The safe area here ends at the bar, so this sits right above it.
          const Positioned(left: 0, right: 0, bottom: 0, child: MiniPlayer()),
        ],
      ),
      // Notices at the foot of the page appear above the bar.
      bottomNavigationBar: MediaFloatingNav(
        selected: _searching
            ? 'music-search-toggle'
            : switch (_tab) {
                _Tab.home => 'music-tab-home',
                _Tab.playlists => 'music-tab-playlists',
                _ => 'music-nav-library',
              },
        items: [
          MediaNavItem(
            id: 'music-tab-home',
            icon: Icons.home_rounded,
            label: l10n.musicHome,
          ),
          MediaNavItem(
            id: 'music-search-toggle',
            icon: Icons.search_rounded,
            label: l10n.navSearch,
          ),
          MediaNavItem(
            id: 'music-nav-library',
            icon: Icons.library_music_rounded,
            label: l10n.tabLibrary,
          ),
          MediaNavItem(
            id: 'music-tab-playlists',
            icon: Icons.queue_music_rounded,
            label: l10n.musicPlaylists,
          ),
          MediaNavItem(
            id: 'music-me',
            icon: Icons.account_circle_rounded,
            label: l10n.navMe,
          ),
        ],
        onTap: _go,
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.musicEmpty, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => _open(const MusicSourcesScreen()),
              child: Text(l10n.mediaAddChannel),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(MusicLibrary library) {
    final l10n = context.l10n;
    final query = _query.text.trim().toLowerCase();
    bool matches(String text) => text.toLowerCase().contains(query);
    final empty = ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            library.busy ? '' : l10n.musicNoSongs,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
    switch (_tab) {
      case _Tab.home:
        return MusicHomeTab(header: _hero(library));
      case _Tab.playlists:
        return const PlaylistsTab();
      case _Tab.songs || _Tab.liked:
        final found = library.search(query);
        final tracks = _tab == _Tab.songs
            ? found
            : [
                for (final track in found)
                  if (library.isLiked(track)) track,
              ];
        // A search of all songs also looks on YouTube Music.
        final online = _tab == _Tab.songs && query.length >= 2
            ? ref.watch(ytSearchProvider(query)).valueOrNull ?? const <Track>[]
            : const <Track>[];
        if (tracks.isEmpty && online.isEmpty) return empty;
        final own = tracks.isEmpty ? 0 : tracks.length + 1;
        final extra = online.isEmpty ? 0 : online.length + 1;
        return ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: miniPlayerRoom),
          itemCount: own + extra + 1,
          itemBuilder: (context, row) {
            if (row < own) {
              if (row == 0) {
                return MusicActionRow(
                  onShuffle: () => ref
                      .read(musicPlayerProvider)
                      .playAll(tracks, shuffled: true),
                  onPlay: () => ref.read(musicPlayerProvider).playAll(tracks),
                );
              }
              return TrackTile(tracks: tracks, index: row - 1);
            }
            final at = row - own;
            if (at >= extra) return const _Attribution();
            if (at == 0) {
              return Padding(
                key: const ValueKey('music-yt-results'),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                child: Text(
                  l10n.musicFromYouTube,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              );
            }
            return TrackTile(tracks: online, index: at - 1);
          },
        );
      case _Tab.albums:
        final albums = [
          for (final album in library.albums)
            if (matches(album.name) || matches(album.artist)) album,
        ];
        if (albums.isEmpty) return empty;
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, miniPlayerRoom),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 260,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            // A 3:2 cover above an 84 point label, as PixelMusic sizes it.
            mainAxisExtent: 204,
          ),
          itemCount: albums.length,
          itemBuilder: (context, index) => AlbumCard(
            album: albums[index],
            onTap: () => _open(
              MusicListScreen(
                title: albums[index].name,
                subtitle: [
                  albums[index].artist,
                  if (albums[index].year != null) '${albums[index].year}',
                ].join(' · '),
                tracks: albums[index].tracks,
                cover: albums[index].cover,
              ),
            ),
          ),
        );
      case _Tab.artists:
        final artists = [
          for (final artist in library.artists)
            if (matches(artist.name)) artist,
        ];
        if (artists.isEmpty) return empty;
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, miniPlayerRoom),
          itemCount: artists.length,
          itemBuilder: (context, index) {
            final artist = artists[index];
            final name =
                artist.name.isEmpty ? l10n.musicUnknownArtist : artist.name;
            return _ArtistCard(
              key: ValueKey('music-artist-$index'),
              name: name,
              count: l10n.musicSongCount(artist.tracks.length),
              onTap: () => _open(
                MusicListScreen(title: name, tracks: artist.tracks),
              ),
            );
          },
        );
    }
  }
}

/// Shuffle and Play as one split button, joined by small inner corners.
class MusicActionRow extends StatelessWidget {
  const MusicActionRow({
    super.key,
    required this.onShuffle,
    required this.onPlay,
  });

  final VoidCallback onShuffle;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    const outer = Radius.circular(26);
    const inner = Radius.circular(8);
    Widget half({
      required Key key,
      required IconData icon,
      required String label,
      required VoidCallback onPressed,
      required Color color,
      required Color onColor,
      required BorderRadius radius,
    }) =>
        FilledButton.icon(
          key: key,
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: onColor,
            elevation: 4,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: radius),
            textStyle: roundedSans(16, FontWeight.w500, spacing: 0.1),
          ),
          icon: Icon(icon, size: 20),
          label: Text(label),
          onPressed: onPressed,
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Row(
        children: [
          half(
            key: const ValueKey('music-shuffle'),
            icon: Icons.shuffle_rounded,
            label: l10n.musicShuffle,
            onPressed: onShuffle,
            color: scheme.tertiaryContainer,
            onColor: scheme.onTertiaryContainer,
            radius: const BorderRadius.horizontal(left: outer, right: inner),
          ),
          const SizedBox(width: 8),
          half(
            key: const ValueKey('music-play-all'),
            icon: Icons.play_arrow_rounded,
            label: l10n.musicPlay,
            onPressed: onPlay,
            color: scheme.secondaryContainer,
            onColor: scheme.onSecondaryContainer,
            radius: const BorderRadius.horizontal(left: inner, right: outer),
          ),
        ],
      ),
    );
  }
}

/// An album as a card in the colours of its own cover, the cover fading
/// into the label below it.
class AlbumCard extends ConsumerWidget {
  const AlbumCard({super.key, required this.album, required this.onTap});

  final Album album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = ref
            .watch(albumSchemeProvider((album.cover, theme.brightness)))
            .valueOrNull ??
        theme.colorScheme;
    final base = scheme.primaryContainer;
    final onBase = scheme.onPrimaryContainer;
    return Material(
      key: ValueKey('music-album-${album.id}'),
      color: base,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MusicCover(cover: album.cover, radius: 0, aspectRatio: 1.5),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [base.withOpacity(0), base],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 84,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      album.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: roundedSans(18, FontWeight.w700, spacing: 0.15)
                          .copyWith(color: onBase),
                    ),
                    Text(
                      album.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: onBase.withOpacity(0.85)),
                    ),
                    Text(
                      context.l10n.musicSongCount(album.tracks.length),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: onBase.withOpacity(0.7)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArtistCard extends StatelessWidget {
  const _ArtistCard({
    super.key,
    required this.name,
    required this.count,
    required this.onTap,
  });

  final String name;
  final String count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: scheme.surfaceContainerLow,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.person_rounded,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: roundedSans(18, FontWeight.w700, spacing: 0.15)
                            .copyWith(color: scheme.onSurface),
                      ),
                      Text(
                        count,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        context.l10n.musicAttribution,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}
