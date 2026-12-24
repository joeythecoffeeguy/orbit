// Ported from PixelMusic's Library screen: tinted header, pill tabs, action
// row, and album and artist cards (GPL-3.0). See
// docs/THIRD_PARTY_NOTICES.md.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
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

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(musicLibraryProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final labels = {
      _Tab.home: l10n.musicHome,
      _Tab.songs: l10n.musicSongs,
      _Tab.albums: l10n.musicAlbums,
      _Tab.artists: l10n.musicArtists,
      _Tab.playlists: l10n.musicPlaylists,
      _Tab.liked: l10n.musicLiked,
    };
    final header = Color.alphaBlend(
      scheme.primaryContainer.withOpacity(0.4),
      scheme.surface,
    );
    return Scaffold(
      backgroundColor: header,
      body: Stack(
        children: [
          Column(
            children: [
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 6, 14, 0),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: MaterialLocalizations.of(context)
                                .backButtonTooltip,
                            icon: const Icon(Icons.arrow_back_rounded),
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(
                                l10n.musicTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: roundedSans(
                                  40,
                                  FontWeight.w800,
                                  spacing: 1,
                                ).copyWith(color: scheme.primary),
                              ),
                            ),
                          ),
                          if (library.channels.isNotEmpty)
                            MusicRoundButton(
                              key: const ValueKey('music-search-toggle'),
                              icon: _searching
                                  ? Icons.close_rounded
                                  : Icons.search_rounded,
                              tooltip: l10n.musicSearch,
                              onPressed: () => setState(() {
                                _searching = !_searching;
                                if (!_searching) _query.clear();
                                // Search looks through the songs.
                                if (_searching &&
                                    (_tab == _Tab.home ||
                                        _tab == _Tab.playlists)) {
                                  _tab = _Tab.songs;
                                }
                              }),
                            ),
                          MusicRoundButton(
                            key: const ValueKey('music-sources'),
                            icon: Icons.add_rounded,
                            tooltip: l10n.musicSources,
                            onPressed: () => _open(const MusicSourcesScreen()),
                          ),
                        ],
                      ),
                    ),
                    if (library.channels.isNotEmpty)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            for (final tab in _Tab.values)
                              _PillTab(
                                key: ValueKey('music-tab-${tab.name}'),
                                label: labels[tab]!,
                                selected: _tab == tab,
                                onTap: () => setState(() => _tab = tab),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Material(
                  color: scheme.surface,
                  clipBehavior: Clip.antiAlias,
                  shape: const RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(34)),
                  ),
                  child: Column(
                    children: [
                      if (library.busy)
                        const LinearProgressIndicator(minHeight: 3),
                      if (library.tagsTotal > 0)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                          child: Row(
                            children: [
                              const SizedBox.square(
                                dimension: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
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
                      if (library.problem)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(l10n.mediaTelegramProblem),
                        ),
                      if (_searching && library.channels.isNotEmpty)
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
                                borderRadius: BorderRadius.circular(28),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      Expanded(
                        child: library.channels.isEmpty
                            ? _empty(context)
                            : RefreshIndicator(
                                onRefresh: library.refresh,
                                child: _content(library),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const Positioned(left: 0, right: 0, bottom: 0, child: MiniPlayer()),
        ],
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
        return const MusicHomeTab();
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

/// A tab drawn as a pill, filled in the accent colour when selected.
class _PillTab extends StatelessWidget {
  const _PillTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weight = selected ? FontWeight.w700 : FontWeight.w500;
    return Padding(
      padding: const EdgeInsets.all(5),
      child: Semantics(
        selected: selected,
        button: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          clipBehavior: Clip.antiAlias,
          decoration: ShapeDecoration(
            color: selected ? scheme.primary : scheme.surface,
            shape: const StadiumBorder(),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: Text(
                  label.toUpperCase(),
                  style: roundedSans(15, weight, spacing: 0.1).copyWith(
                    color: selected
                        ? scheme.onPrimary
                        : scheme.onSurface.withOpacity(0.9),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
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
