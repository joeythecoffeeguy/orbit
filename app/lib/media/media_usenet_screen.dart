import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'media_providers.dart';
import 'media_widgets.dart';
import 'torrent_play.dart';
import 'usenet.dart';

String usenetProblemText(AppLocalizations l10n, Object error) =>
    switch (error is UsenetException ? error.problem : UsenetProblem.offline) {
      UsenetProblem.account => l10n.usenetBadAccount,
      UsenetProblem.offline => l10n.usenetOffline,
      UsenetProblem.missing => l10n.usenetMissing,
      UsenetProblem.packed => l10n.usenetPacked,
      UsenetProblem.noFile => l10n.usenetNoFile,
    };

String torrentProblemText(AppLocalizations l10n, Object error) =>
    switch (error is TorrentException
        ? error.problem
        : TorrentProblem.unavailable) {
      TorrentProblem.noPeers => l10n.torrentNoPeers,
      TorrentProblem.noFile => l10n.torrentNoFile,
      TorrentProblem.unavailable => l10n.torrentUnavailable,
    };

/// The user's Usenet provider, which holds the files, and their indexer,
/// which finds them.
class MediaUsenetScreen extends ConsumerStatefulWidget {
  const MediaUsenetScreen({super.key});

  @override
  ConsumerState<MediaUsenetScreen> createState() => _UsenetState();
}

class _UsenetState extends ConsumerState<MediaUsenetScreen> {
  final _host = TextEditingController();
  final _port = TextEditingController(text: '563');
  final _user = TextEditingController();
  final _password = TextEditingController();
  final _lines = TextEditingController(text: '8');
  final _indexer = TextEditingController();
  final _key = TextEditingController();
  bool _tls = true;
  bool _busy = false;
  String? _message;
  bool _failed = false;

  @override
  void dispose() {
    for (final field in [
      _host,
      _port,
      _user,
      _password,
      _lines,
      _indexer,
      _key,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _try(Future<void> Function() work, String done) async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _message = null;
    });
    var message = done;
    var failed = false;
    try {
      await work();
    } on Object catch (error) {
      failed = true;
      message = usenetProblemText(l10n, error);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
      _failed = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final usenet = ref.watch(usenetProvider);
    final account = usenet.account;
    Widget field(String id, Widget child) => Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: KeyedSubtree(key: ValueKey(id), child: child),
        );
    Widget button(String id, IconData icon, String label, VoidCallback? run) =>
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: MediaPill(
            key: ValueKey(id),
            icon: icon,
            label: label,
            accent: true,
            height: 54,
            onPressed: _busy ? null : run,
          ),
        );
    return MediaSheetScaffold(
      title: l10n.usenetTitle,
      busy: _busy,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          MediaGroupLabel(l10n.usenetProvider),
          if (account != null)
            MediaGroup(
              note: l10n.usenetProviderNote,
              children: [
                MediaRow(
                  key: const ValueKey('usenet-current'),
                  icon: Icons.dns_rounded,
                  title: account.host,
                  subtitle: l10n.usenetLines(account.connections),
                  trailing: IconButton(
                    key: const ValueKey('usenet-disconnect'),
                    tooltip: l10n.debridDisconnect,
                    icon: const Icon(Icons.link_off_rounded),
                    onPressed: () => unawaited(usenet.disconnect()),
                  ),
                ),
              ],
            )
          else
            MediaGroup(
              note: l10n.usenetProviderNote,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    field(
                      'usenet-host',
                      MediaField(controller: _host, label: l10n.usenetHost),
                    ),
                    field(
                      'usenet-port',
                      MediaField(
                        controller: _port,
                        label: l10n.usenetPort,
                        number: true,
                      ),
                    ),
                    field(
                      'usenet-user',
                      MediaField(controller: _user, label: l10n.usenetUser),
                    ),
                    field(
                      'usenet-pass',
                      MediaField(
                        controller: _password,
                        label: l10n.usenetPassword,
                        obscure: true,
                      ),
                    ),
                    field(
                      'usenet-lines',
                      MediaField(
                        controller: _lines,
                        label: l10n.usenetConnections,
                        number: true,
                      ),
                    ),
                    MediaSwitchRow(
                      key: const ValueKey('usenet-tls'),
                      icon: Icons.lock_rounded,
                      title: l10n.usenetTls,
                      value: _tls,
                      onChanged: (on) => setState(() => _tls = on),
                    ),
                    button(
                      'usenet-connect',
                      Icons.link_rounded,
                      l10n.debridConnect,
                      () => _try(
                        () => usenet.connect(
                          NntpAccount(
                            host: _host.text.trim(),
                            port: int.tryParse(_port.text.trim()) ?? 563,
                            tls: _tls,
                            user: _user.text.trim(),
                            password: _password.text,
                            connections: (int.tryParse(_lines.text.trim()) ?? 8)
                                .clamp(1, 30),
                          ),
                        ),
                        l10n.usenetConnected,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          MediaGroupLabel(l10n.usenetIndexer),
          if (usenet.indexer.isNotEmpty)
            MediaGroup(
              note: l10n.usenetIndexerNote,
              children: [
                MediaRow(
                  key: const ValueKey('usenet-indexer-current'),
                  icon: Icons.travel_explore_rounded,
                  title: Uri.parse(usenet.indexer).host,
                  trailing: IconButton(
                    key: const ValueKey('usenet-indexer-remove'),
                    tooltip: l10n.debridDisconnect,
                    icon: const Icon(Icons.link_off_rounded),
                    onPressed: () => unawaited(usenet.removeIndexer()),
                  ),
                ),
              ],
            )
          else
            MediaGroup(
              note: l10n.usenetIndexerNote,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    field(
                      'usenet-indexer',
                      MediaField(
                        controller: _indexer,
                        label: l10n.usenetIndexerAddress,
                      ),
                    ),
                    field(
                      'usenet-key',
                      MediaField(
                        controller: _key,
                        label: l10n.debridKeyLabel,
                        obscure: true,
                      ),
                    ),
                    button(
                      'usenet-indexer-add',
                      Icons.add_rounded,
                      l10n.usenetIndexerAdd,
                      () => _try(
                        () => usenet.setIndexer(_indexer.text, _key.text),
                        l10n.usenetIndexerAdded,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 16, 28, 0),
              child: Text(
                _message!,
                key: const ValueKey('usenet-message'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _failed ? scheme.error : scheme.onSurface,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
