import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/tokens.dart';
import 'media_providers.dart';
import 'simkl.dart';

/// Connects a Simkl account and keeps watched marks in step with it.
class MediaSimklScreen extends ConsumerStatefulWidget {
  const MediaSimklScreen({super.key});

  @override
  ConsumerState<MediaSimklScreen> createState() => _MediaSimklScreenState();
}

class _MediaSimklScreenState extends ConsumerState<MediaSimklScreen> {
  final _clientId = TextEditingController();
  SimklCode? _code;
  Timer? _poll;
  bool _working = false;
  String? _message;

  SimklSync get _simkl => ref.read(mediaLibraryProvider).simkl;

  @override
  void initState() {
    super.initState();
    unawaited(
      _simkl.load().then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    _clientId.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final l10n = context.l10n;
    setState(() {
      _working = true;
      _message = null;
    });
    try {
      final code = await _simkl.start(_clientId.text);
      if (!mounted) return;
      final deadline = DateTime.now().add(code.expiresIn);
      setState(() => _code = code);
      _poll?.cancel();
      _poll = Timer.periodic(code.interval, (timer) async {
        if (DateTime.now().isAfter(deadline)) {
          timer.cancel();
          if (mounted) {
            setState(() {
              _code = null;
              _message = l10n.simklCodeExpired;
            });
          }
          return;
        }
        try {
          if (!await _simkl.check(code)) return;
          timer.cancel();
          if (!mounted) return;
          setState(() => _code = null);
          await _sync();
        } on Object {
          timer.cancel();
          if (mounted) {
            setState(() {
              _code = null;
              _message = l10n.simklFailed;
            });
          }
        }
      });
    } on Object {
      if (mounted) setState(() => _message = l10n.simklBadClient);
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
    final added = await ref.read(mediaLibraryProvider).syncWith(_simkl);
    if (!mounted) return;
    setState(() {
      _working = false;
      _message = added == null ? l10n.simklFailed : l10n.simklSynced(added);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final simkl = _simkl;
    final code = _code;
    final quiet = text.bodySmall?.copyWith(color: OrbitColors.textSecondary);
    return Scaffold(
      appBar: AppBar(title: const Text('Simkl')),
      body: ListView(
        padding: const EdgeInsets.all(OrbitSpacing.page),
        children: [
          if (_working) const LinearProgressIndicator(),
          if (simkl.connected) ...[
            Text(l10n.simklConnected, style: text.titleMedium),
            const SizedBox(height: OrbitSpacing.two),
            Text(l10n.simklHow, style: quiet),
            const SizedBox(height: OrbitSpacing.four),
            FilledButton(
              key: const ValueKey('simkl-sync'),
              onPressed: _working ? null : _sync,
              child: Text(l10n.simklSyncNow),
            ),
            TextButton(
              key: const ValueKey('simkl-disconnect'),
              onPressed: () async {
                await simkl.signOut();
                if (mounted) setState(() => _message = null);
              },
              child: Text(l10n.simklDisconnect),
            ),
          ] else if (code != null) ...[
            Text(l10n.simklEnterCode, style: text.bodyMedium),
            const SizedBox(height: OrbitSpacing.four),
            SelectableText(
              code.userCode,
              key: const ValueKey('simkl-code'),
              textAlign: TextAlign.center,
              style: text.displaySmall,
            ),
            const SizedBox(height: OrbitSpacing.four),
            FilledButton(
              onPressed: () => ref.read(mediaOpenUrlProvider)(code.page),
              child: Text(l10n.simklOpenPage),
            ),
          ] else ...[
            Text(l10n.simklIntro, style: text.bodyMedium),
            const SizedBox(height: OrbitSpacing.four),
            TextField(
              key: const ValueKey('simkl-client-id'),
              controller: _clientId,
              decoration: InputDecoration(labelText: l10n.simklClientId),
            ),
            const SizedBox(height: OrbitSpacing.four),
            FilledButton(
              key: const ValueKey('simkl-connect'),
              onPressed: _working ? null : _connect,
              child: Text(l10n.simklConnect),
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: OrbitSpacing.four),
            Text(_message!, key: const ValueKey('simkl-message')),
          ],
          const SizedBox(height: OrbitSpacing.six),
          Text(l10n.simklAttribution, style: quiet),
        ],
      ),
    );
  }
}
