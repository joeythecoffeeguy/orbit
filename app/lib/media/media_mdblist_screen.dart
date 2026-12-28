import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'mdblist.dart';
import 'media_providers.dart';
import 'media_widgets.dart';

/// Connects an MDBList account by its API key.
class MediaMdbListScreen extends ConsumerStatefulWidget {
  const MediaMdbListScreen({super.key});

  @override
  ConsumerState<MediaMdbListScreen> createState() => _MediaMdbListScreenState();
}

class _MediaMdbListScreenState extends ConsumerState<MediaMdbListScreen> {
  final _key = TextEditingController();
  bool _working = false;
  String? _message;

  MdbListSync get _mdblist => ref.read(mediaLibraryProvider).mdblist;

  @override
  void initState() {
    super.initState();
    unawaited(
      _mdblist.load().then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final l10n = context.l10n;
    setState(() {
      _working = true;
      _message = null;
    });
    try {
      await _mdblist.connect(_key.text);
      _key.clear();
      if (mounted) await _sync();
    } on Object {
      if (mounted) setState(() => _message = l10n.mdblistBadKey);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _sync() async {
    final l10n = context.l10n;
    setState(() {
      _working = true;
      _message = null;
    });
    final added = await ref.read(mediaLibraryProvider).syncWith(_mdblist);
    if (!mounted) return;
    setState(() {
      _working = false;
      _message = added == null ? l10n.mdblistFailed : l10n.simklSynced(added);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return MediaConnectPage(
      keys: 'mdblist',
      name: 'MDBList',
      working: _working,
      connected: _mdblist.connected,
      connectedLabel: l10n.mdblistConnected,
      how: l10n.mdblistHow,
      intro: l10n.mdblistIntro,
      fields: [
        MediaField(
          key: const ValueKey('mdblist-key'),
          controller: _key,
          label: l10n.mdblistKey,
          obscure: true,
        ),
      ],
      attribution: l10n.mdblistAttribution,
      onConnect: _connect,
      onSync: _sync,
      onDisconnect: () async {
        await _mdblist.signOut();
        if (mounted) setState(() => _message = null);
      },
      message: _message,
    );
  }
}
