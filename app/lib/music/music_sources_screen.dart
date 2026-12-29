import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../media/channel_source.dart';
import '../media/media_providers.dart';
import '../media/media_storage_screen.dart';
import '../media/media_widgets.dart' show mediaRoute;
import '../ui/orbit_feedback.dart';
import '../ui/tokens.dart';
import 'music_models.dart';
import 'music_providers.dart';
import 'music_theme.dart';

/// The music channels in use, and a picker for more.
class MusicSourcesScreen extends ConsumerStatefulWidget {
  const MusicSourcesScreen({super.key});

  @override
  ConsumerState<MusicSourcesScreen> createState() => _MusicSourcesScreenState();
}

class _MusicSourcesScreenState extends ConsumerState<MusicSourcesScreen> {
  Future<List<MediaChat>>? _chats;
  Future<List<PublicChat>>? _found;
  final _query = TextEditingController();

  MediaChannelSource get _source => ref.read(mediaChannelSourceProvider)!;

  @override
  void initState() {
    super.initState();
    _chats = _source.listChats();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search() {
    final query = _query.text.trim();
    if (query.isEmpty) return;
    setState(() => _found = _source.searchPublic(query));
  }

  void _add(MediaChat chat, {String? username}) {
    unawaited(
      ref.read(musicLibraryProvider).addChannel(
            MusicChannel(
                chatId: chat.id, title: chat.title, username: username),
          ),
    );
  }

  Future<void> _remove(MusicChannel channel) async {
    final l10n = context.l10n;
    final confirmed = await OrbitConfirmDialog.show(
      context,
      title: l10n.mediaRemoveChannelTitle,
      body: l10n.musicRemoveSourceBody,
      confirmLabel: l10n.mediaRemove,
    );
    if (confirmed) {
      await ref.read(musicLibraryProvider).removeChannel(channel.chatId);
    }
  }

  @override
  Widget build(BuildContext context) =>
      MusicTheme(child: Builder(builder: _page));

  Widget _page(BuildContext context) {
    final library = ref.watch(musicLibraryProvider);
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final added = {for (final c in library.channels) c.chatId};
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.musicSources),
        actions: [
          IconButton(
            key: const ValueKey('music-storage'),
            tooltip: l10n.storageTitle,
            icon: const Icon(Icons.cloud_rounded),
            onPressed: () => unawaited(
              Navigator.of(context).push(
                mediaRoute<void>(const MediaStorageScreen()),
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<List<MediaChat>>(
        future: _chats,
        builder: (context, snapshot) => ListView(
          children: [
            if (library.busy) const LinearProgressIndicator(),
            for (final channel in library.channels)
              ListTile(
                title: Text(channel.title),
                subtitle: Text(
                  l10n.musicSongCount(
                    library.tracks
                        .where((t) => t.chatId == channel.chatId)
                        .length,
                  ),
                ),
                trailing: IconButton(
                  tooltip: l10n.mediaRemove,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => _remove(channel),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(OrbitSpacing.page),
              child: TextField(
                key: const ValueKey('music-public-query'),
                controller: _query,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  labelText: l10n.mediaSearchPublic,
                  suffixIcon: IconButton(
                    tooltip: l10n.mediaSearchPublic,
                    icon: const Icon(Icons.search_rounded),
                    onPressed: _search,
                  ),
                ),
              ),
            ),
            if (_found != null)
              FutureBuilder<List<PublicChat>>(
                future: _found,
                builder: (context, found) {
                  if (found.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator();
                  }
                  if (found.hasError) {
                    return ListTile(title: Text(l10n.mediaTelegramProblem));
                  }
                  final results = found.data!;
                  if (results.isEmpty) {
                    return ListTile(title: Text(l10n.mediaNoResults));
                  }
                  return Column(
                    children: [
                      for (final chat in results)
                        ListTile(
                          title: Text(chat.title),
                          subtitle: Text('@${chat.username}'),
                          trailing: Icon(
                            added.contains(chat.id)
                                ? Icons.check_rounded
                                : Icons.add_rounded,
                          ),
                          onTap: library.busy || added.contains(chat.id)
                              ? null
                              : () => _add(
                                    (id: chat.id, title: chat.title),
                                    username: chat.username,
                                  ),
                        ),
                    ],
                  );
                },
              ),
            Padding(
              padding: const EdgeInsets.all(OrbitSpacing.page),
              child: Text(l10n.mediaAddChannel, style: text.titleMedium),
            ),
            if (snapshot.hasError)
              ListTile(title: Text(l10n.mediaTelegramProblem))
            else if (!snapshot.hasData)
              const Center(child: CircularProgressIndicator())
            else
              for (final chat in snapshot.data!)
                if (!added.contains(chat.id))
                  ListTile(
                    key: ValueKey('music-chat-${chat.id}'),
                    title: Text(chat.title),
                    trailing: const Icon(Icons.add_rounded),
                    onTap: library.busy ? null : () => _add(chat),
                  ),
          ],
        ),
      ),
    );
  }
}
