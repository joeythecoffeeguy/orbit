import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'media_providers.dart';
import 'media_widgets.dart';
import 'simkl.dart';
import 'trakt.dart';

/// Connects a Trakt account and keeps watched marks in step with it.
class MediaTraktScreen extends ConsumerStatefulWidget {
  const MediaTraktScreen({super.key});

  @override
  ConsumerState<MediaTraktScreen> createState() => _MediaTraktScreenState();
}

class _MediaTraktScreenState extends ConsumerState<MediaTraktScreen> {
  final _clientId = TextEditingController();
  final _secret = TextEditingController();
  SimklCode? _code;
  bool _working = false;
  String? _message;

  TraktSync get _simkl => ref.read(mediaLibraryProvider).trakt;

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
    _secret.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final l10n = context.l10n;
    setState(() {
      _working = true;
      _message = null;
    });
    try {
      final code = await _simkl.start(_clientId.text, _secret.text);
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
          _message = refused ? l10n.traktFailed : l10n.simklCodeExpired;
        }
      });
      if (signedIn) await _sync();
    } on SimklException {
      if (mounted) setState(() => _message = l10n.traktBadClient);
    } on Object {
      if (mounted) setState(() => _message = l10n.traktFailed);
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
      _message = added == null ? l10n.traktFailed : l10n.simklSynced(added);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final code = _code;
    return MediaConnectPage(
      keys: 'trakt',
      name: 'Trakt',
      working: _working,
      connected: _simkl.connected,
      connectedLabel: l10n.traktConnected,
      how: l10n.traktHow,
      intro: l10n.traktIntro,
      fields: [
        MediaField(
          key: const ValueKey('trakt-client-id'),
          controller: _clientId,
          label: l10n.simklClientId,
        ),
        MediaField(
          key: const ValueKey('trakt-secret'),
          controller: _secret,
          label: l10n.traktSecret,
          obscure: true,
        ),
      ],
      attribution: l10n.traktAttribution,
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
              prompt: '${l10n.traktEnterCode}\n${code.page}',
              openLabel: l10n.traktOpenPage,
              onOpen: () => ref.read(mediaOpenUrlProvider)(code.page),
            ),
      message: _message,
    );
  }
}
