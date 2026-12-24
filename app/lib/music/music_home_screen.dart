import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/tokens.dart';
import 'music_library.dart';
import 'music_list_screen.dart';
import 'music_models.dart';
import 'music_providers.dart';
import 'music_sources_screen.dart';
import 'music_widgets.dart';

enum _Tab { songs, albums, artists, liked }

/// The music library: songs, albums, artists and liked songs.
class MusicHomeScreen extends ConsumerStatefulWidget {
  const MusicHomeScreen({super.key});

  @override
  ConsumerState<MusicHomeScreen> createState() => _MusicHomeScreenState();
}

class _MusicHomeScreenState extends ConsumerState<MusicHomeScreen> {
  var _tab = _Tab.songs;
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(musicLibraryProvider).refresh());
  }

  @override
  void dispose() {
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
    final labels = {
      _Tab.songs: l10n.musicSongs,
      _Tab.albums: l10n.musicAlbums,
      _Tab.artists: l10n.musicArtists,
      _Tab.liked: l10n.musicLiked,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.musicTitle),
        actions: [
          IconButton(
            key: const ValueKey('music-sources'),
            tooltip: l10n.musicSources,
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _open(const MusicSourcesScreen()),
          ),
        ],
      ),
      bottomNavigationBar: const MiniPlayer(),
      body: Column(
        children: [
          if (library.busy) const LinearProgressIndicator(),
          if (library.problem)
            Padding(
              padding: const EdgeInsets.all(OrbitSpacing.page),
              child: Text(l10n.mediaTelegramProblem),
            ),
          if (library.channels.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(OrbitSpacing.eight),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n.musicEmpty, textAlign: TextAlign.center),
                      const SizedBox(height: OrbitSpacing.four),
                      FilledButton(
                        onPressed: () => _open(const MusicSourcesScreen()),
                        child: Text(l10n.mediaAddChannel),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                OrbitSpacing.page,
                OrbitSpacing.two,
                OrbitSpacing.page,
                0,
              ),
              child: TextField(
                key: const ValueKey('music-search'),
                controller: _query,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.musicSearch,
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: OrbitSpacing.page,
                vertical: OrbitSpacing.two,
              ),
              child: Row(
                children: [
                  for (final tab in _Tab.values)
                    Padding(
                      padding: const EdgeInsets.only(right: OrbitSpacing.two),
                      child: ChoiceChip(
                        key: ValueKey('music-tab-${tab.name}'),
                        label: Text(labels[tab]!),
                        showCheckmark: false,
                        selected: _tab == tab,
                        onSelected: (_) => setState(() => _tab = tab),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: library.refresh,
                child: _content(library),
              ),
            ),
          ],
        ],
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
          padding: const EdgeInsets.all(OrbitSpacing.eight),
          child: Text(
            library.busy ? '' : l10n.musicNoSongs,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
    switch (_tab) {
      case _Tab.songs || _Tab.liked:
        final found = library.search(query);
        final tracks = _tab == _Tab.songs
            ? found
            : [
                for (final track in found)
                  if (library.isLiked(track)) track,
              ];
        if (tracks.isEmpty) return empty;
        return ListView.builder(
          itemCount: tracks.length + 2,
          itemBuilder: (context, row) {
            if (row == 0) {
              return Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: OrbitSpacing.page,
                  ),
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('music-shuffle'),
                    icon: const Icon(Icons.shuffle_rounded),
                    label: Text(l10n.musicShuffle),
                    onPressed: () => ref
                        .read(musicPlayerProvider)
                        .playAll(tracks, shuffled: true),
                  ),
                ),
              );
            }
            if (row == tracks.length + 1) return const _Attribution();
            return TrackTile(tracks: tracks, index: row - 1);
          },
        );
      case _Tab.albums:
        final albums = [
          for (final album in library.albums)
            if (matches(album.name) || matches(album.artist)) album,
        ];
        if (albums.isEmpty) return empty;
        return GridView.builder(
          padding: const EdgeInsets.all(OrbitSpacing.page),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisSpacing: OrbitSpacing.three,
            crossAxisSpacing: OrbitSpacing.three,
            childAspectRatio: 0.74,
          ),
          itemCount: albums.length,
          itemBuilder: (context, index) => _AlbumCard(
            album: albums[index],
            onTap: () => _open(
              MusicListScreen(
                title: albums[index].name,
                subtitle: [
                  albums[index].artist,
                  if (albums[index].year != null) '${albums[index].year}',
                ].join(' · '),
                tracks: albums[index].tracks,
                albumId: albums[index].id,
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
          itemCount: artists.length,
          itemBuilder: (context, index) {
            final artist = artists[index];
            final name =
                artist.name.isEmpty ? l10n.musicUnknownArtist : artist.name;
            return ListTile(
              key: ValueKey('music-artist-$index'),
              leading: CircleAvatar(
                child: Text(name.characters.first.toUpperCase()),
              ),
              title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(l10n.musicSongCount(artist.tracks.length)),
              onTap: () => _open(
                MusicListScreen(title: name, tracks: artist.tracks),
              ),
            );
          },
        );
    }
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album, required this.onTap});

  final Album album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      key: ValueKey('music-album-${album.id}'),
      borderRadius: BorderRadius.circular(OrbitRadii.medium),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MusicCover(albumId: album.id, radius: OrbitRadii.medium),
          const SizedBox(height: OrbitSpacing.two),
          Text(
            album.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall,
          ),
          Text(
            album.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall?.copyWith(color: OrbitColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(OrbitSpacing.page),
        child: Text(
          context.l10n.musicAttribution,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: OrbitColors.textSecondary,
              ),
        ),
      );
}
