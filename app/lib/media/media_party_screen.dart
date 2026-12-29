import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'channel_source.dart';
import 'media_player_screen.dart';
import 'media_providers.dart';
import 'media_widgets.dart';
import 'watch_party.dart';

/// Start or join a watch party in one of the user's Telegram groups.
class MediaPartyScreen extends ConsumerStatefulWidget {
  const MediaPartyScreen({super.key});

  @override
  ConsumerState<MediaPartyScreen> createState() => _PartyScreenState();
}

class _PartyScreenState extends ConsumerState<MediaPartyScreen> {
  List<MediaChat>? _chats;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    List<MediaChat> chats;
    try {
      chats = await ref.read(mediaLibraryProvider).source.listChats();
    } on Object {
      chats = const [];
    }
    if (mounted) setState(() => _chats = chats);
  }

  Future<void> _join(MediaChat chat) async {
    final l10n = context.l10n;
    final party = ref.read(watchPartyProvider);
    final library = ref.read(mediaLibraryProvider);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      final state = await party.join(chat.id, chat.title);
      if (state == null) {
        message = l10n.partyNone;
      } else {
        final item = library.items
            .where(
              (i) => i.chatId == state.chatId && i.messageId == state.messageId,
            )
            .firstOrNull;
        if (item == null) {
          await party.leave();
          message = l10n.partyMissing(state.title);
        } else {
          unawaited(
            navigator.push<void>(
              MaterialPageRoute<void>(
                builder: (_) => MediaPlayerScreen(item: item),
              ),
            ),
          );
        }
      }
    } on Object {
      message = l10n.mediaTelegramProblem;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final party = ref.watch(watchPartyProvider);
    final chats = _chats;
    final muted =
        theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    return MediaSheetScaffold(
      title: l10n.partyTitle,
      busy: _busy || chats == null,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(0, 18, 0, 32),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: MediaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.partyAbout, style: muted),
                  if (party.role != PartyRole.none) ...[
                    const SizedBox(height: 14),
                    Text(
                      party.role == PartyRole.host
                          ? l10n.partyHosting(party.chatTitle)
                          : l10n.partyWith(party.chatTitle),
                      key: const ValueKey('party-status'),
                      style: theme.textTheme.titleMedium,
                    ),
                    if (party.role == PartyRole.host) ...[
                      const SizedBox(height: 6),
                      Text(l10n.partyHostNote, style: muted),
                    ],
                    const SizedBox(height: 14),
                    MediaPill(
                      key: const ValueKey('party-leave'),
                      icon: Icons.logout_rounded,
                      label: l10n.partyLeave,
                      height: 56,
                      onPressed: () => unawaited(party.leave()),
                    ),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _message!,
                      key: const ValueKey('party-message'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (chats != null && chats.isEmpty)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Text(l10n.partyNoGroups, style: muted),
            ),
          if (party.role == PartyRole.none)
            for (final (index, chat) in (chats ?? const <MediaChat>[]).indexed)
              MediaTile(
                key: ValueKey('party-chat-$index'),
                leading: const MediaBadge(Icons.groups_rounded),
                title: chat.title,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      key: ValueKey('party-join-$index'),
                      onPressed: _busy ? null : () => _join(chat),
                      child: Text(l10n.partyJoin),
                    ),
                    TextButton(
                      key: ValueKey('party-host-$index'),
                      onPressed: _busy
                          ? null
                          : () {
                              setState(() => _message = null);
                              unawaited(party.host(chat.id, chat.title));
                            },
                      child: Text(l10n.partyHost),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
