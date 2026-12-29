import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/orbit_feedback.dart';
import '../music/music_theme.dart';
import '../music/music_widgets.dart';
import 'channel_source.dart';
import 'media_models.dart';
import 'media_providers.dart';
import 'media_storage_screen.dart';
import 'media_widgets.dart';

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
    final theme = Theme.of(context);
    final kind = await showModalBottomSheet<MediaKind>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => Theme(
        data: theme,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  chat.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: roundedSans(22, FontWeight.w800),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: MediaPill(
                        key: const ValueKey('media-kind-movie'),
                        icon: Icons.movie_rounded,
                        label: l10n.mediaKindMovies,
                        stacked: true,
                        accent: true,
                        onPressed: () => Navigator.pop(sheet, MediaKind.movie),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: MediaPill(
                        key: const ValueKey('media-kind-tv'),
                        icon: Icons.tv_rounded,
                        label: l10n.mediaKindTv,
                        stacked: true,
                        onPressed: () => Navigator.pop(sheet, MediaKind.tv),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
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
    final added = {for (final c in library.channels) c.chatId};
    const add = Padding(
      padding: EdgeInsets.only(right: 10),
      child: Icon(Icons.add_rounded),
    );
    return MediaSheetScaffold(
      title: l10n.mediaChannels,
      busy: library.busy,
      actions: [
        MusicRoundButton(
          key: const ValueKey('channels-storage'),
          icon: Icons.cloud_rounded,
          tooltip: l10n.storageTitle,
          onPressed: () => unawaited(
            Navigator.of(context).push(
              mediaRoute<void>(const MediaStorageScreen()),
            ),
          ),
        ),
      ],
      child: FutureBuilder<List<MediaChat>>(
        future: _chats,
        builder: (context, snapshot) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            if (library.channels.isNotEmpty) ...[
              MediaGroupLabel(l10n.channelsYours),
              MediaGroup(
                children: [
                  for (final channel in library.channels)
                    MediaRow(
                      key: ValueKey('media-source-${channel.chatId}'),
                      icon: channel.kind == MediaKind.movie
                          ? Icons.movie_rounded
                          : Icons.tv_rounded,
                      title: channel.title,
                      subtitle:
                          '${channel.kind == MediaKind.movie ? l10n.mediaKindMovies : l10n.mediaKindTv}'
                          ' · ${l10n.mediaFileCount(library.items.where((i) => i.chatId == channel.chatId).length)}',
                      trailing: IconButton(
                        tooltip: l10n.mediaRemove,
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => _remove(channel),
                      ),
                    ),
                ],
              ),
            ],
            MediaGroupLabel(l10n.mediaSearchPublic),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: MediaSearchField(
                key: const ValueKey('media-public-query'),
                controller: _query,
                hint: l10n.mediaSearchPublic,
                onSubmitted: (_) => _search(),
              ),
            ),
            if (_found != null)
              FutureBuilder<List<PublicChat>>(
                future: _found,
                builder: (context, found) {
                  if (found.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator(minHeight: 2);
                  }
                  final results = found.data;
                  if (found.hasError || results == null || results.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        found.hasError
                            ? l10n.mediaTelegramProblem
                            : l10n.mediaNoResults,
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  return MediaGroup(
                    children: [
                      for (final chat in results)
                        MediaRow(
                          icon: Icons.public_rounded,
                          title: chat.title,
                          subtitle: '@${chat.username}',
                          trailing: added.contains(chat.id)
                              ? const Padding(
                                  padding: EdgeInsets.only(right: 10),
                                  child: Icon(Icons.check_rounded),
                                )
                              : add,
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
            MediaGroupLabel(l10n.mediaAddChannel),
            if (snapshot.hasError)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.mediaTelegramProblem,
                  textAlign: TextAlign.center,
                ),
              )
            else if (!snapshot.hasData)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              MediaGroup(
                children: [
                  for (final chat in snapshot.data!)
                    if (!added.contains(chat.id))
                      MediaRow(
                        icon: Icons.forum_rounded,
                        title: chat.title,
                        trailing: add,
                        onTap: library.busy ? null : () => _add(chat),
                      ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
