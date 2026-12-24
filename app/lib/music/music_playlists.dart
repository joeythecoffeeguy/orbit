// Playlist cards and the cover collage follow PixelMusic's (GPL-3.0). See
// docs/THIRD_PARTY_NOTICES.md.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../media/media_providers.dart';
import 'music_accounts_screen.dart';
import 'music_list_screen.dart';
import 'music_models.dart';
import 'music_providers.dart';
import 'music_theme.dart';
import 'music_widgets.dart';
import 'playlist_import.dart';

/// Asks for a playlist's name; null when cancelled or left empty.
Future<String?> askPlaylistName(BuildContext context, {String initial = ''}) {
  final l10n = context.l10n;
  final name = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(initial.isEmpty ? l10n.musicNewPlaylist : l10n.musicRename),
      content: TextField(
        key: const ValueKey('music-playlist-name'),
        controller: name,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: l10n.musicPlaylistName),
        onSubmitted: (value) => Navigator.of(dialog).pop(value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          key: const ValueKey('music-playlist-save'),
          onPressed: () => Navigator.of(dialog).pop(name.text.trim()),
          child: Text(initial.isEmpty ? l10n.musicCreate : l10n.musicRename),
        ),
      ],
    ),
  ).then((value) => value == null || value.isEmpty ? null : value);
}

/// What can be done with one song: add it to a playlist and, inside a
/// playlist, take it out.
void showTrackMenu(
  BuildContext context,
  WidgetRef ref,
  Track track, {
  VoidCallback? onRemove,
}) {
  final l10n = context.l10n;
  final theme = Theme.of(context);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => Theme(
      data: theme,
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('music-menu-add'),
              leading: const Icon(Icons.playlist_add_rounded),
              title: Text(l10n.musicAddToPlaylist),
              onTap: () {
                Navigator.of(sheet).pop();
                showAddToPlaylist(context, ref, track);
              },
            ),
            ListTile(
              key: const ValueKey('music-menu-radio'),
              leading: const Icon(Icons.sensors_rounded),
              title: Text(l10n.musicStartRadio),
              onTap: () {
                Navigator.of(sheet).pop();
                startRadio(context, ref, track);
              },
            ),
            if (onRemove != null)
              ListTile(
                key: const ValueKey('music-menu-remove'),
                leading: const Icon(Icons.playlist_remove_rounded),
                title: Text(l10n.musicRemoveFromPlaylist),
                onTap: () {
                  Navigator.of(sheet).pop();
                  onRemove();
                },
              ),
          ],
        ),
      ),
    ),
  );
}

/// Plays [track], then songs like it chosen by YouTube Music.
Future<void> startRadio(
    BuildContext context, WidgetRef ref, Track track) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final player = ref.read(musicPlayerProvider);
  final songs = await ytRadioFor(ref, track);
  if (songs.length < 2) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.musicRadioFailed)));
    return;
  }
  await player.playAll(songs);
}

void showAddToPlaylist(BuildContext context, WidgetRef ref, Track track) {
  final l10n = context.l10n;
  final theme = Theme.of(context);
  final library = ref.read(musicLibraryProvider);
  final messenger = ScaffoldMessenger.of(context);
  Future<void> add(Playlist playlist) async {
    final added = await library.addToPlaylist(playlist, track);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          added
              ? l10n.musicAddedTo(playlist.name)
              : l10n.musicAlreadyIn(playlist.name),
        ),
      ),
    );
  }

  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => Theme(
      data: theme,
      child: SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              key: const ValueKey('music-add-new'),
              leading: const Icon(Icons.add_rounded),
              title: Text(l10n.musicNewPlaylist),
              onTap: () async {
                Navigator.of(sheet).pop();
                final name = await askPlaylistName(context);
                if (name != null) await add(await library.createPlaylist(name));
              },
            ),
            for (final playlist in library.playlists)
              ListTile(
                key: ValueKey('music-add-${playlist.id}'),
                leading: const Icon(Icons.queue_music_rounded),
                title: Text(playlist.name),
                subtitle: Text(l10n.musicSongCount(playlist.trackIds.length)),
                onTap: () {
                  Navigator.of(sheet).pop();
                  add(playlist);
                },
              ),
          ],
        ),
      ),
    ),
  );
}

/// Up to four covers of a playlist's songs as one square.
class PlaylistCollage extends StatelessWidget {
  const PlaylistCollage({super.key, required this.tracks, this.radius = 14});

  final List<Track> tracks;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final covers = <Cover>[];
    for (final track in tracks) {
      final cover = track.cover;
      if (!cover.isEmpty && !covers.contains(cover)) covers.add(cover);
      if (covers.length == 4) break;
    }
    if (covers.length < 4) {
      return MusicCover(cover: covers.firstOrNull, radius: radius);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: 1,
        child: GridView.count(
          crossAxisCount: 2,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            for (final cover in covers) MusicCover(cover: cover, radius: 0),
          ],
        ),
      ),
    );
  }
}

/// Asks for a Spotify or YouTube playlist link, reads the playlist and makes
/// a playlist of the songs the library has.
Future<void> showPlaylistImport(BuildContext context, WidgetRef ref) =>
    showDialog<void>(
      context: context,
      builder: (_) => Theme(data: Theme.of(context), child: const _Import()),
    );

class _Import extends ConsumerStatefulWidget {
  const _Import();

  @override
  ConsumerState<_Import> createState() => _ImportState();
}

class _ImportState extends ConsumerState<_Import> {
  final _link = TextEditingController();
  var _busy = false;
  String? _error;
  ({String name, int found, int total, List<String> missing})? _result;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final l10n = context.l10n;
    final link = parsePlaylistLink(_link.text);
    if (link == null) {
      setState(() => _error = l10n.musicImportBadLink);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    ImportedPlaylist? playlist;
    try {
      playlist = parseImportedPlaylist(
        link.site,
        await ref.read(mediaTextFetchProvider)(link.url),
      );
    } on Object {
      playlist = null;
    }
    if (!mounted) return;
    if (playlist == null || playlist.songs.isEmpty) {
      setState(() {
        _busy = false;
        _error = l10n.musicImportFailed;
      });
      return;
    }
    final library = ref.read(musicLibraryProvider);
    final matched = library.matchImported(playlist.songs);
    final name = playlist.name.isEmpty ? l10n.musicNewPlaylist : playlist.name;
    if (matched.found.isNotEmpty) {
      await library.createPlaylist(name, matched.found);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = (
        name: name,
        found: matched.found.length,
        total: playlist!.songs.length,
        missing: matched.missing,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final result = _result;
    if (result != null) {
      return AlertDialog(
        title: Text(result.name),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.musicImportResult(result.found, result.total),
                key: const ValueKey('music-import-result'),
              ),
              if (result.missing.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  l10n.musicImportMissing,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final label in result.missing)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            label,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            key: const ValueKey('music-import-done'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.musicDone),
          ),
        ],
      );
    }
    return AlertDialog(
      title: Text(l10n.musicImportTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.musicImportBody),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('music-import-link'),
            controller: _link,
            enabled: !_busy,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              hintText: l10n.musicImportHint,
              errorText: _error,
              errorMaxLines: 3,
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: LinearProgressIndicator(),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          key: const ValueKey('music-import-run'),
          onPressed: _busy ? null : _run,
          child: Text(l10n.musicImport),
        ),
      ],
    );
  }
}

/// The Playlists tab: make or import one, then the playlists as cards.
class PlaylistsTab extends ConsumerWidget {
  const PlaylistsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(musicLibraryProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget action({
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: radius),
            textStyle: roundedSans(16, FontWeight.w500, spacing: 0.1),
          ),
          icon: Icon(icon, size: 20),
          label: Text(label),
          onPressed: onPressed,
        );
    const outer = Radius.circular(26);
    const inner = Radius.circular(8);
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: miniPlayerRoom),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              action(
                key: const ValueKey('music-playlist-new'),
                icon: Icons.add_rounded,
                label: l10n.musicNewPlaylist,
                color: scheme.tertiaryContainer,
                onColor: scheme.onTertiaryContainer,
                radius:
                    const BorderRadius.horizontal(left: outer, right: inner),
                onPressed: () async {
                  final name = await askPlaylistName(context);
                  if (name != null) await library.createPlaylist(name);
                },
              ),
              action(
                key: const ValueKey('music-playlist-import'),
                icon: Icons.link_rounded,
                label: l10n.musicImport,
                color: scheme.secondaryContainer,
                onColor: scheme.onSecondaryContainer,
                radius:
                    const BorderRadius.horizontal(left: inner, right: outer),
                onPressed: () => showPlaylistImport(context, ref),
              ),
              action(
                key: const ValueKey('music-accounts'),
                icon: Icons.account_circle_rounded,
                label: l10n.musicYtMusic,
                color: scheme.primaryContainer,
                onColor: scheme.onPrimaryContainer,
                radius: const BorderRadius.all(outer),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const MusicAccountsScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (library.playlists.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(l10n.musicNoPlaylists, textAlign: TextAlign.center),
          ),
        for (final playlist in library.playlists)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Material(
              color: scheme.surfaceContainerLow,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              child: InkWell(
                key: ValueKey('music-playlist-${playlist.name}'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PlaylistScreen(id: playlist.id),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 64,
                        child: PlaylistCollage(
                          tracks: library.tracksOf(playlist),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              playlist.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: roundedSans(17, FontWeight.w600)
                                  .copyWith(color: scheme.onSurface),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              playlist.total == null
                                  ? l10n.musicSongCount(
                                      library.tracksOf(playlist).length,
                                    )
                                  : l10n.musicImportResult(
                                      library.tracksOf(playlist).length,
                                      playlist.total!,
                                    ),
                              maxLines: 2,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurface.withOpacity(0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One playlist's songs, with rename and delete.
class PlaylistScreen extends ConsumerWidget {
  const PlaylistScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(musicLibraryProvider);
    final l10n = context.l10n;
    final playlist = library.playlists.where((p) => p.id == id).firstOrNull;
    if (playlist == null) return const SizedBox.shrink();
    final tracks = library.tracksOf(playlist);
    return MusicListScreen(
      title: playlist.name,
      tracks: tracks,
      onRemove: (index) => library.removeFromPlaylist(playlist, tracks[index]),
      actions: [
        PopupMenuButton<String>(
          key: const ValueKey('music-playlist-menu'),
          onSelected: (choice) async {
            if (choice == 'rename') {
              final name =
                  await askPlaylistName(context, initial: playlist.name);
              if (name != null) await library.renamePlaylist(playlist, name);
            } else {
              final navigator = Navigator.of(context);
              await library.deletePlaylist(playlist);
              navigator.pop();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'rename', child: Text(l10n.musicRename)),
            PopupMenuItem(
              key: const ValueKey('music-playlist-delete'),
              value: 'delete',
              child: Text(l10n.musicDeletePlaylist),
            ),
          ],
        ),
      ],
    );
  }
}
