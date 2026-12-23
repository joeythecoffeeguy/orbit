import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/orbit_feedback.dart';
import '../ui/tokens.dart';
import 'channel_source.dart';
import 'media_models.dart';
import 'media_providers.dart';

/// The sources in use, and a picker for joined channels and groups.
class MediaChannelsScreen extends ConsumerStatefulWidget {
  const MediaChannelsScreen({super.key});

  @override
  ConsumerState<MediaChannelsScreen> createState() =>
      _MediaChannelsScreenState();
}

class _MediaChannelsScreenState extends ConsumerState<MediaChannelsScreen> {
  Future<List<MediaChat>>? _chats;
  Future<List<PublicChat>>? _found;
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search() {
    final query = _query.text.trim();
    if (query.isEmpty) return;
    setState(() {
      _found = ref.read(mediaLibraryProvider).source.searchPublic(query);
    });
  }

  @override
  void initState() {
    super.initState();
    _chats = ref.read(mediaLibraryProvider).source.listChats();
  }

  Future<void> _add(MediaChat chat, {String? username}) async {
    final l10n = context.l10n;
    final kind = await showModalBottomSheet<MediaKind>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(chat.title)),
            ListTile(
              title: Text(l10n.mediaKindMovies),
              onTap: () => Navigator.pop(sheet, MediaKind.movie),
            ),
            ListTile(
              title: Text(l10n.mediaKindTv),
              onTap: () => Navigator.pop(sheet, MediaKind.tv),
            ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;
    unawaited(
      ref.read(mediaLibraryProvider).addChannel(
            MediaChannel(
              chatId: chat.id,
              title: chat.title,
              kind: kind,
              username: username,
            ),
          ),
    );
  }

  Future<void> _remove(MediaChannel channel) async {
    final l10n = context.l10n;
    final confirmed = await OrbitConfirmDialog.show(
      context,
      title: l10n.mediaRemoveChannelTitle,
      body: l10n.mediaRemoveChannelBody,
      confirmLabel: l10n.mediaRemove,
    );
    if (confirmed) {
      await ref.read(mediaLibraryProvider).removeChannel(channel.chatId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(mediaLibraryProvider);
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final added = {for (final c in library.channels) c.chatId};
    return Scaffold(
      appBar: AppBar(title: Text(l10n.mediaChannels)),
      body: FutureBuilder<List<MediaChat>>(
        future: _chats,
        builder: (context, snapshot) => ListView(
          children: [
            if (library.busy) const LinearProgressIndicator(),
            for (final channel in library.channels)
              ListTile(
                title: Text(channel.title),
                subtitle: Text(
                  '${channel.kind == MediaKind.movie ? l10n.mediaKindMovies : l10n.mediaKindTv}'
                  ' · ${l10n.mediaFileCount(library.items.where((i) => i.chatId == channel.chatId).length)}',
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
                key: const ValueKey('media-public-query'),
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
