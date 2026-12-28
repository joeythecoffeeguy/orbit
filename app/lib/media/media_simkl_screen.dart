import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'media_providers.dart';
import 'media_widgets.dart';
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
      setState(() {
        _code = code;
        _working = false;
      });
      var signedIn = false;
      var refused = false;
      try {
        signedIn = await waitForSignIn(
          check: () => _simkl.check(code),
          interval: code.interval,
          expiresIn: code.expiresIn,
          cancelled: () => !mounted || _code != code,
        );
      } on SimklException {
        refused = true;
      }
      if (!mounted || _code != code) return;
      setState(() {
        _code = null;
        if (!signedIn) {
          _message = refused ? l10n.simklFailed : l10n.simklCodeExpired;
        }
      });
      if (signedIn) await _sync();
    } on SimklException {
      if (mounted) setState(() => _message = l10n.simklBadClient);
    } on Object {
      if (mounted) setState(() => _message = l10n.simklFailed);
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
    final code = _code;
    return MediaConnectPage(
      keys: 'simkl',
      name: 'Simkl',
      working: _working,
      connected: _simkl.connected,
      connectedLabel: l10n.simklConnected,
      how: l10n.simklHow,
      intro: l10n.simklIntro,
      fields: [
        MediaField(
          key: const ValueKey('simkl-client-id'),
          controller: _clientId,
          label: l10n.simklClientId,
        ),
      ],
      attribution: l10n.simklAttribution,
      onConnect: _connect,
      onSync: _sync,
      onDisconnect: () async {
        await _simkl.signOut();
        if (mounted) setState(() => _message = null);
      },
      code: code == null
          ? null
          : (
              code: code.userCode,
              prompt: l10n.simklEnterCode,
              openLabel: l10n.simklOpenPage,
              onOpen: () => ref.read(mediaOpenUrlProvider)(code.page),
            ),
      message: _message,
    );
  }
}
