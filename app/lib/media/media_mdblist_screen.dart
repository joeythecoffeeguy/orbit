import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/tokens.dart';
import 'mdblist.dart';
import 'media_providers.dart';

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
    final text = Theme.of(context).textTheme;
    final quiet = text.bodySmall?.copyWith(color: OrbitColors.textSecondary);
    return Scaffold(
      appBar: AppBar(title: const Text('MDBList')),
      body: ListView(
        padding: const EdgeInsets.all(OrbitSpacing.page),
        children: [
          if (_working) const LinearProgressIndicator(),
          if (_mdblist.connected) ...[
            Text(l10n.mdblistConnected, style: text.titleMedium),
            const SizedBox(height: OrbitSpacing.two),
            Text(l10n.mdblistHow, style: quiet),
            const SizedBox(height: OrbitSpacing.four),
            FilledButton(
              key: const ValueKey('mdblist-sync'),
              onPressed: _working ? null : _sync,
              child: Text(l10n.simklSyncNow),
            ),
            TextButton(
              key: const ValueKey('mdblist-disconnect'),
              onPressed: () async {
                await _mdblist.signOut();
                if (mounted) setState(() => _message = null);
              },
              child: Text(l10n.simklDisconnect),
            ),
          ] else ...[
            Text(l10n.mdblistIntro, style: text.bodyMedium),
            const SizedBox(height: OrbitSpacing.four),
            TextField(
              key: const ValueKey('mdblist-key'),
              controller: _key,
              obscureText: true,
              decoration: InputDecoration(labelText: l10n.mdblistKey),
            ),
            const SizedBox(height: OrbitSpacing.four),
            FilledButton(
              key: const ValueKey('mdblist-connect'),
              onPressed: _working ? null : _connect,
              child: Text(l10n.simklConnect),
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: OrbitSpacing.four),
            Text(_message!, key: const ValueKey('mdblist-message')),
          ],
          const SizedBox(height: OrbitSpacing.six),
          Text(l10n.mdblistAttribution, style: quiet),
        ],
      ),
    );
  }
}
