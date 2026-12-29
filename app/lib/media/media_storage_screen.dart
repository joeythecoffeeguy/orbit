import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../music/music_models.dart';
import '../music/music_providers.dart';
import 'media_models.dart';
import 'media_providers.dart';
import 'media_widgets.dart';
import 'storage.dart';

/// Sign-in keys built into this app, used when the person saved none.
/// They identify the app to the service and are not secrets.
const _builtInKeys = <String, String>{
  'dropbox.client': 'kydbxjf6x2nfsm8',
};

/// Kinds shown in the list but not open yet: their sign-in is waiting on
/// the app being registered with the service.
const _comingSoon = {StorageKind.onedrive, StorageKind.gdrive};

String storageProblemText(AppLocalizations l10n, Object error) =>
    switch (error is StorageException ? error.problem : null) {
      StorageProblem.denied => l10n.storageDenied,
      StorageProblem.notFound => l10n.storageNotFound,
      StorageProblem.needsKey => l10n.storageNeedsKey,
      StorageProblem.expired => l10n.storageExpired,
      StorageProblem.noBrowser => l10n.storageNoBrowser,
      _ => l10n.storageOffline,
    };

String storageKindName(AppLocalizations l10n, StorageKind kind) =>
    switch (kind) {
      StorageKind.smb => l10n.storageSmb,
      StorageKind.webdav => l10n.storageWebdav,
      StorageKind.synology => l10n.storageSynology,
      StorageKind.dropbox => 'Dropbox',
      StorageKind.onedrive => 'OneDrive',
      StorageKind.gdrive => 'Google Drive',
    };

IconData _kindIcon(StorageKind kind) => switch (kind) {
      StorageKind.smb => Icons.lan_rounded,
      StorageKind.webdav => Icons.public_rounded,
      StorageKind.synology => Icons.dns_rounded,
      StorageKind.dropbox => Icons.inventory_2_rounded,
      StorageKind.onedrive => Icons.cloud_rounded,
      StorageKind.gdrive => Icons.add_to_drive_rounded,
    };

/// The storages a person connected, and the kinds they can add.
class MediaStorageScreen extends ConsumerStatefulWidget {
  const MediaStorageScreen({super.key});

  @override
  ConsumerState<MediaStorageScreen> createState() => _MediaStorageScreenState();
}

class _MediaStorageScreenState extends ConsumerState<MediaStorageScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(
      ref.read(mediaStorageProvider).load().then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  void _open(Widget screen) =>
      unawaited(Navigator.of(context).push(mediaRoute<void>(screen)));

  var _signingIn = false;
  String? _problem;

  /// One tap: the browser opens Dropbox's own sign-in and comes back here.
  Future<void> _dropbox() async {
    final l10n = context.l10n;
    final storage = ref.read(mediaStorageProvider);
    setState(() {
      _signingIn = true;
      _problem = null;
    });
    try {
      final config = await dropboxSignIn(
        client: _builtInKeys['dropbox.client'] ?? '',
        open: ref.read(storageOpenPageProvider),
        endpoints: storage.endpoints,
      );
      final taken = storage.accounts.map((a) => a.name).toSet();
      var name = 'Dropbox';
      for (var n = 2; taken.contains(name); n++) {
        name = 'Dropbox $n';
      }
      final account = await storage.connect(StorageKind.dropbox, name, config);
      if (!mounted) return;
      setState(() => _signingIn = false);
      _open(StorageBrowseScreen(account: account, folder: '', title: name));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _signingIn = false;
        _problem = storageProblemText(l10n, error);
      });
    }
  }

  Future<void> _disconnect(StorageAccount account) async {
    final storage = ref.read(mediaStorageProvider);
    final library = ref.read(mediaLibraryProvider);
    final music = ref.read(musicLibraryProvider);
    for (final chat in await storage.disconnect(account.id)) {
      await library.removeChannel(chat);
      await music.removeChannel(chat);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final storage = ref.watch(mediaStorageProvider);
    Widget add(StorageKind kind) {
      final soon = _comingSoon.contains(kind);
      return Opacity(
        opacity: soon ? 0.5 : 1,
        child: MediaRow(
          key: ValueKey('storage-add-${kind.name}'),
          icon: _kindIcon(kind),
          title: storageKindName(l10n, kind),
          value: soon ? l10n.storageSoon : null,
          trailing: soon ? const SizedBox.shrink() : null,
          onTap: soon || _signingIn
              ? null
              : kind == StorageKind.dropbox
                  ? () => unawaited(_dropbox())
                  : () => _open(StorageConnectScreen(kind: kind)),
        ),
      );
    }

    return MediaSheetScaffold(
      title: l10n.storageTitle,
      busy: _signingIn,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (_signingIn || _problem != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Text(
                _problem ?? l10n.storageWaiting,
                key: const ValueKey('storage-status'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: _problem != null
                          ? Theme.of(context).colorScheme.error
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          if (storage.accounts.isNotEmpty) ...[
            MediaGroupLabel(l10n.storageConnected),
            MediaGroup(
              children: [
                for (final account in storage.accounts)
                  MediaRow(
                    key: ValueKey('storage-account-${account.id}'),
                    icon: _kindIcon(account.kind),
                    title: account.name,
                    subtitle: '${storageKindName(l10n, account.kind)} · '
                        '${l10n.storageFolderCount(
                      storage.folders
                          .where((f) => f.account == account.id)
                          .length,
                    )}',
                    trailing: IconButton(
                      key: ValueKey('storage-remove-${account.id}'),
                      tooltip: l10n.debridDisconnect,
                      icon: const Icon(Icons.link_off_rounded),
                      onPressed: () => unawaited(_disconnect(account)),
                    ),
                    onTap: () => _open(
                      StorageBrowseScreen(
                        account: account,
                        folder: '',
                        title: account.name,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          MediaGroupLabel(l10n.storageNetwork),
          MediaGroup(
            children: [
              add(StorageKind.smb),
              add(StorageKind.webdav),
              add(StorageKind.synology),
            ],
          ),
          MediaGroupLabel(l10n.storageCloud),
          MediaGroup(
            note: l10n.storageNote,
            children: [
              add(StorageKind.dropbox),
              add(StorageKind.onedrive),
              add(StorageKind.gdrive),
            ],
          ),
        ],
      ),
    );
  }
}

/// Where a storage's address and sign-in are entered.
class StorageConnectScreen extends ConsumerStatefulWidget {
  const StorageConnectScreen({super.key, required this.kind});

  final StorageKind kind;

  @override
  ConsumerState<StorageConnectScreen> createState() =>
      _StorageConnectScreenState();
}

class _StorageConnectScreenState extends ConsumerState<StorageConnectScreen> {
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _share = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _domain = TextEditingController();
  final _client = TextEditingController();
  final _secret = TextEditingController();
  var _insecure = false;
  var _busy = false;
  var _failed = false;
  String? _message;
  OneDriveSignIn? _onedrive;

  StorageKind get _kind => widget.kind;

  @override
  void initState() {
    super.initState();
    final storage = ref.read(mediaStorageProvider);
    unawaited(
      storage.load().then((_) {
        if (!mounted) return;
        String key(String name) {
          final saved = storage.key(name);
          return _builtInKeys[name] ?? saved;
        }

        _client.text = key('${_kind.name}.client');
        _secret.text = key('${_kind.name}.secret');
      }),
    );
  }

  @override
  void dispose() {
    _onedrive?.stop();
    for (final field in [
      _name,
      _address,
      _share,
      _user,
      _pass,
      _domain,
      _client,
      _secret,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _try(Future<void> Function() work) async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      await work();
    } on Object catch (error) {
      message = storageProblemText(l10n, error);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message ?? _message;
      _failed = message != null;
    });
  }

  String _named(String fallback) =>
      _name.text.trim().isEmpty ? fallback : _name.text.trim();

  Future<void> _finish(String name, Map<String, String> config) async {
    final account =
        await ref.read(mediaStorageProvider).connect(_kind, name, config);
    if (!mounted) return;
    unawaited(
      Navigator.of(context).pushReplacement(
        mediaRoute<void>(
          StorageBrowseScreen(account: account, folder: '', title: name),
        ),
      ),
    );
  }

  /// Whether the app brings its own key for this kind, so none is asked.
  bool get _keyBuiltIn => _builtInKeys.containsKey('${_kind.name}.client');

  Future<void> _saveKeys() async {
    if (_keyBuiltIn) return;
    final storage = ref.read(mediaStorageProvider);
    await storage.setKey('${_kind.name}.client', _client.text);
    if (_kind == StorageKind.gdrive) {
      await storage.setKey('${_kind.name}.secret', _secret.text);
    }
  }

  Future<void> _connect() async {
    final l10n = context.l10n;
    final open = ref.read(storageOpenPageProvider);
    final client = _client.text.trim();
    switch (_kind) {
      case StorageKind.webdav || StorageKind.synology:
        final url = _address.text.trim();
        await _finish(_named(Uri.tryParse(url)?.host ?? url), {
          'url': url,
          'user': _user.text.trim(),
          'pass': _pass.text,
          if (_insecure) 'insecure': '1',
        });
      case StorageKind.smb:
        final host = _address.text.trim();
        final share = _share.text.trim();
        await _finish(_named('$host/$share'), {
          'host': host,
          'share': share,
          'user': _user.text.trim(),
          'pass': _pass.text,
          'domain': _domain.text.trim(),
        });
      case StorageKind.gdrive:
        await _saveKeys();
        setState(() => _message = l10n.storageWaiting);
        await _finish(
          _named('Google Drive'),
          await googleSignIn(
            client: client,
            secret: _secret.text.trim(),
            open: open,
            endpoints: ref.read(mediaStorageProvider).endpoints,
          ),
        );
      case StorageKind.onedrive:
        await _saveKeys();
        final signIn = await OneDriveSignIn.begin(
          client,
          endpoints: ref.read(mediaStorageProvider).endpoints,
        );
        _onedrive?.stop();
        _onedrive = signIn;
        if (!mounted) return;
        setState(() => _message = l10n.storageDeviceCode(signIn.code));
        await _finish(_named('OneDrive'), await signIn.wait());
      case StorageKind.dropbox:
        await _saveKeys();
        setState(() => _message = l10n.storageWaiting);
        await _finish(
          _named('Dropbox'),
          await dropboxSignIn(
            client: client,
            open: open,
            endpoints: ref.read(mediaStorageProvider).endpoints,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget field(String id, TextEditingController controller, String label,
            {bool obscure = false}) =>
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: KeyedSubtree(
            key: ValueKey(id),
            child: MediaField(
              controller: controller,
              label: label,
              obscure: obscure,
            ),
          ),
        );
    final cloud = _kind == StorageKind.gdrive ||
        _kind == StorageKind.onedrive ||
        _kind == StorageKind.dropbox;
    final onedrive = _onedrive;
    return MediaSheetScaffold(
      title: storageKindName(l10n, _kind),
      busy: _busy,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          MediaGroup(
            note: switch (_kind) {
              StorageKind.gdrive => l10n.storageKeyGoogle,
              StorageKind.onedrive => l10n.storageKeyOnedrive,
              _ => l10n.storageNote,
            },
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  field('storage-name', _name, l10n.storageName),
                  if (!cloud)
                    field(
                      'storage-address',
                      _address,
                      switch (_kind) {
                        StorageKind.smb => l10n.storageHost,
                        StorageKind.synology => l10n.storageNasAddress,
                        _ => l10n.storageAddress,
                      },
                    ),
                  if (_kind == StorageKind.smb)
                    field('storage-share', _share, l10n.storageShare),
                  if (!cloud) ...[
                    field('storage-user', _user, l10n.usenetUser),
                    field(
                      'storage-pass',
                      _pass,
                      l10n.usenetPassword,
                      obscure: true,
                    ),
                  ],
                  if (_kind == StorageKind.smb)
                    field('storage-domain', _domain, l10n.storageDomain),
                  if (_kind == StorageKind.webdav ||
                      _kind == StorageKind.synology)
                    MediaSwitchRow(
                      key: const ValueKey('storage-insecure'),
                      icon: Icons.gpp_maybe_rounded,
                      title: l10n.storageInsecure,
                      subtitle: l10n.storageInsecureNote,
                      value: _insecure,
                      onChanged: (on) => setState(() => _insecure = on),
                    ),
                  if (cloud && !_keyBuiltIn)
                    field(
                      'storage-client',
                      _client,
                      _kind == StorageKind.dropbox
                          ? l10n.storageAppKey
                          : l10n.storageClientId,
                    ),
                  if (_kind == StorageKind.gdrive)
                    field(
                      'storage-secret',
                      _secret,
                      l10n.storageClientSecret,
                      obscure: true,
                    ),
                  if (onedrive != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                      child: MediaPill(
                        key: const ValueKey('storage-open-page'),
                        icon: Icons.open_in_new_rounded,
                        label: l10n.storageOpenPage,
                        height: 50,
                        onPressed: () => unawaited(
                          ref.read(storageOpenPageProvider)(onedrive.url),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: MediaPill(
                      key: const ValueKey('storage-connect'),
                      icon: cloud ? Icons.login_rounded : Icons.link_rounded,
                      label: cloud ? l10n.storageSignIn : l10n.debridConnect,
                      accent: true,
                      height: 54,
                      onPressed: _busy ? null : () => unawaited(_try(_connect)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: SelectableText(
                _message!,
                key: const ValueKey('storage-message'),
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

enum _AddAs { movies, series, music }

/// The folders of a storage. Any of them can be added to the library.
class StorageBrowseScreen extends ConsumerStatefulWidget {
  const StorageBrowseScreen({
    super.key,
    required this.account,
    required this.folder,
    required this.title,
  });

  final StorageAccount account;

  /// What finds this folder in the storage; '' for its top.
  final String folder;
  final String title;

  @override
  ConsumerState<StorageBrowseScreen> createState() =>
      _StorageBrowseScreenState();
}

class _StorageBrowseScreenState extends ConsumerState<StorageBrowseScreen> {
  List<StorageEntry>? _entries;
  Object? _error;
  String? _added;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final storage = ref.read(mediaStorageProvider);
      final entries = await storage.list(widget.account, widget.folder);
      if (!mounted) return;
      setState(() {
        _entries = [
          // Google keeps what others shared outside "My Drive".
          if (widget.account.kind == StorageKind.gdrive &&
              widget.folder.isEmpty)
            const StorageEntry(
              ref: GoogleDriveBackend.shared,
              name: 'Shared with me',
              folder: true,
            ),
          ...entries,
        ];
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _add() async {
    final l10n = context.l10n;
    final picked = await showMediaChoice<_AddAs?>(
      context,
      title: l10n.storageAddAs,
      options: [
        (_AddAs.movies, l10n.mediaKindMovies),
        (_AddAs.series, l10n.mediaSeries),
        (_AddAs.music, l10n.musicTitle),
      ],
      selected: null,
    );
    if (picked == null || !mounted) return;
    final chat = await ref
        .read(mediaStorageProvider)
        .addFolder(widget.account, widget.folder, widget.title);
    // Reading a large folder takes a while; it goes on behind this page.
    if (picked == _AddAs.music) {
      unawaited(
        ref
            .read(musicLibraryProvider)
            .addChannel(MusicChannel(chatId: chat, title: widget.title)),
      );
    } else {
      unawaited(
        ref.read(mediaLibraryProvider).addChannel(
              MediaChannel(
                chatId: chat,
                title: widget.title,
                kind: picked == _AddAs.movies ? MediaKind.movie : MediaKind.tv,
              ),
            ),
      );
    }
    if (mounted) setState(() => _added = l10n.storageAdded(widget.title));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final entries = _entries;
    final error = _error;
    return MediaSheetScaffold(
      title: widget.title,
      busy: entries == null && error == null,
      child: Column(
        children: [
          Expanded(
            child: error != null
                ? MediaEmpty(
                    key: const ValueKey('storage-problem'),
                    icon: Icons.cloud_off_rounded,
                    message: storageProblemText(l10n, error),
                  )
                : entries == null
                    ? const SizedBox.shrink()
                    : entries.isEmpty
                        ? MediaEmpty(
                            icon: Icons.folder_open_rounded,
                            message: l10n.storageEmptyFolder,
                          )
                        : ListView(
                            padding: const EdgeInsets.only(top: 8, bottom: 16),
                            children: [
                              MediaGroup(
                                children: [
                                  for (final (index, entry) in entries.indexed)
                                    MediaRow(
                                      key: ValueKey('storage-entry-$index'),
                                      icon: entry.folder
                                          ? Icons.folder_rounded
                                          : Icons.insert_drive_file_rounded,
                                      title: entry.name,
                                      subtitle: entry.folder
                                          ? null
                                          : mediaSize(entry.size),
                                      onTap: !entry.folder
                                          ? null
                                          : () => unawaited(
                                                Navigator.of(context).push(
                                                  mediaRoute<void>(
                                                    StorageBrowseScreen(
                                                      account: widget.account,
                                                      folder: entry.ref,
                                                      title: entry.name,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                    ),
                                ],
                              ),
                            ],
                          ),
          ),
          if (_added != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                _added!,
                key: const ValueKey('storage-added'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          // The very top of a cloud drive or NAS is too much to read whole.
          if (error == null &&
              (widget.folder.isNotEmpty ||
                  widget.account.kind == StorageKind.smb ||
                  widget.account.kind == StorageKind.webdav))
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                child: MediaPill(
                  key: const ValueKey('storage-add-folder'),
                  icon: Icons.add_rounded,
                  label: l10n.storageAddFolder,
                  accent: true,
                  height: 54,
                  onPressed: entries == null ? null : () => unawaited(_add()),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
