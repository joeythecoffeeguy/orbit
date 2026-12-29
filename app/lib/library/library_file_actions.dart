import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../core_models/models.dart';
import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../sharing/share_service.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/format.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../vault/vault_service.dart';
import 'archive_screen.dart';
import 'archive_service.dart';
import 'favorites_store.dart';
import 'node_history_screen.dart';

final shareServiceProvider = Provider<ShareService>((ref) => ShareService());

final archiveServiceProvider = Provider<ArchiveService>(
  (ref) => ArchiveService(
    db: ref.watch(databaseProvider),
    vault: ref.watch(vaultServiceProvider),
  ),
);

enum FileAction {
  rename,
  details,
  saveCopy,
  delete,
  openWith,
  share,
  favorite,
  hide,
  history,
  archive,
}

void _toast(
  ScaffoldMessengerState? messenger,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  double bottomOffset = 0,
}) {
  if (messenger == null || !messenger.mounted) return;
  OrbitToast.showOn(
    messenger,
    message,
    actionLabel: actionLabel,
    onAction: onAction,
    bottomOffset: bottomOffset,
  );
}

/// Formats the ancestor folder path of [folderId] relative to the vault root.
String vaultLocationFor(
  String? folderId,
  Map<String, NodeRow> nodesById,
  AppLocalizations l10n,
) {
  final parts = <String>[];
  var current = folderId;
  final seen = <String>{};
  while (current != null && seen.add(current)) {
    final node = nodesById[current];
    if (node == null) break;
    parts.insert(0, node.name);
    current = node.parentId;
  }
  return parts.isEmpty
      ? l10n.settingsVaultSection
      : l10n.commonVaultPath(parts.join(' / '));
}

Future<String> locationForParent(
  WidgetRef ref,
  String? parentId,
  AppLocalizations l10n,
) async {
  final db = ref.read(databaseProvider);
  final nodes = await db.ancestorNodesFor([parentId]);
  return vaultLocationFor(parentId, nodes, l10n);
}

Future<void> openNodeActionSheet({
  required BuildContext context,
  required WidgetRef ref,
  required ScaffoldMessengerState messenger,
  required NodeRow row,
  int? size,
  int? itemCount,
  String? location,
  String? archiveParentId,
  ThumbnailLoader? loadThumbnail,
  ValueChanged<bool>? onBusy,
  VoidCallback? onChanged,
  bool useNodeActionKeys = false,
  Key detailsSheetKey = const ValueKey('details-sheet'),
  Key deleteDialogKey = const ValueKey('delete-confirm-dialog'),
  Key outboundDialogKey = const ValueKey('outbound-dialog'),
  Key outboundConfirmKey = const ValueKey('outbound-confirm'),
  Key outboundCancelKey = const ValueKey('outbound-cancel'),
  String? outboundBody,
}) async {
  final l10n = context.l10n;
  final db = ref.read(databaseProvider);
  onBusy?.call(true);
  final bool favorite;
  final String resolvedLocation;
  try {
    final favoriteFuture = FavoritesStore(db).isFavorite(row.id);
    final locationFuture = location != null
        ? Future<String>.value(location)
        : locationForParent(ref, row.parentId, l10n);
    favorite = await favoriteFuture;
    resolvedLocation = await locationFuture;
  } finally {
    onBusy?.call(false);
  }
  if (!context.mounted) return;
  final action = await showModalBottomSheet<FileAction>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _FileActionSheet(
      row: row,
      favorite: favorite,
      size: size,
      itemCount: itemCount,
      location: resolvedLocation,
      loadThumbnail: loadThumbnail,
      useNodeActionKeys: useNodeActionKeys,
    ),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case FileAction.rename:
      await renameNodeWithDialog(
        context,
        ref,
        messenger,
        row,
        onRenamed: onChanged,
        onBusy: onBusy,
      );
    case FileAction.details:
      showDetailsSheet(
        context,
        row: row,
        size: size,
        itemCount: itemCount,
        location: resolvedLocation,
        loadThumbnail: loadThumbnail,
        sheetKey: detailsSheetKey,
      );
    case FileAction.saveCopy:
      await saveCopyNode(context, ref, messenger, row, onBusy: onBusy);
    case FileAction.delete:
      final ok = await deleteNodes(
        context,
        ref,
        messenger,
        [row],
        dialogKey: deleteDialogKey,
        onBusy: onBusy,
        onRestored: onChanged,
      );
      if (ok) onChanged?.call();
    case FileAction.openWith:
      await openWithNode(
        context,
        ref,
        messenger,
        row,
        onBusy: onBusy,
        dialogKey: outboundDialogKey,
        confirmKey: outboundConfirmKey,
        cancelKey: outboundCancelKey,
        body: outboundBody,
      );
    case FileAction.share:
      await shareNodes(
        context,
        ref,
        messenger,
        [row],
        onBusy: onBusy,
        dialogKey: outboundDialogKey,
        confirmKey: outboundConfirmKey,
        cancelKey: outboundCancelKey,
        body: outboundBody,
      );
    case FileAction.favorite:
      onBusy?.call(true);
      try {
        await toggleFavoriteNode(ref, messenger, row.id, l10n);
        onChanged?.call();
      } finally {
        onBusy?.call(false);
      }
    case FileAction.hide:
      final ok = await hideNodes(
        ref,
        messenger,
        [row],
        l10n,
        onBusy: onBusy,
        onUndone: onChanged,
      );
      if (ok) onChanged?.call();
    case FileAction.history:
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        OrbitPageRoute(
          builder: (_) => NodeHistoryScreen(nodeId: row.id, name: row.name),
        ),
      );
    case FileAction.archive:
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        OrbitPageRoute(
          builder: (_) => ArchiveScreen(
            nodeId: row.id,
            name: row.name,
            parentId: archiveParentId,
          ),
        ),
      );
  }
}

class _FileActionSheet extends StatelessWidget {
  const _FileActionSheet({
    required this.row,
    required this.favorite,
    required this.location,
    this.size,
    this.itemCount,
    this.loadThumbnail,
    this.useNodeActionKeys = false,
  });

  final NodeRow row;
  final bool favorite;
  final int? size;
  final int? itemCount;
  final String location;
  final ThumbnailLoader? loadThumbnail;
  final bool useNodeActionKeys;

  Key _actionKey(FileAction action, String defaultKey) => useNodeActionKeys
      ? ValueKey('node-action-${action.name}')
      : ValueKey(defaultKey);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final folder = row.kind == NodeKind.folder.index;
    final file = !folder;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    final meta = folder
        ? (itemCount == null ? l10n.commonFolder : l10n.itemsCount(itemCount!))
        : [
            if (size != null) formatBytes(size!),
            relativeDate(row.updatedPhysical, l10n: l10n),
          ].join(' · ');
    final quickActions = <Widget>[
      if (file)
        _actionRow(
          context,
          key: _actionKey(FileAction.openWith, 'action-open-with-${row.id}'),
          glyph: OrbitGlyph.openInNew,
          label: l10n.actionOpenWith,
          action: FileAction.openWith,
        ),
      if (file)
        _actionRow(
          context,
          key: _actionKey(FileAction.share, 'action-share-${row.id}'),
          glyph: OrbitGlyph.share,
          label: l10n.actionShare,
          action: FileAction.share,
        ),
      if (file)
        _actionRow(
          context,
          key: _actionKey(FileAction.saveCopy, 'menu-save-copy-${row.id}'),
          glyph: OrbitGlyph.download,
          label: l10n.librarySaveCopy,
          action: FileAction.saveCopy,
        ),
    ];
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          key: const ValueKey('file-action-sheet'),
          padding: const EdgeInsets.fromLTRB(
            OrbitSpacing.four,
            OrbitSpacing.one,
            OrbitSpacing.four,
            OrbitSpacing.six,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CleanGroupCard(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(OrbitSpacing.four),
                    child: Row(
                      children: [
                        if (folder)
                          TypeTile(name: row.name, folder: true, size: 52)
                        else
                          FileTile(
                            nodeId: row.id,
                            name: row.name,
                            size: 52,
                            loadThumbnail: loadThumbnail,
                          ),
                        const SizedBox(width: OrbitSpacing.three),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                row.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: OrbitColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                meta,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: orbitTabularStyle(
                                  theme.textTheme.bodySmall?.copyWith(
                                    color: OrbitColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                location,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: OrbitColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (quickActions.isNotEmpty) ...[
                const SizedBox(height: 12),
                CleanGroupCard(children: quickActions),
              ],
              const SizedBox(height: 12),
              CleanGroupCard(
                children: [
                  _actionRow(
                    context,
                    key: _actionKey(
                      FileAction.favorite,
                      'action-favorite-${row.id}',
                    ),
                    glyph: OrbitGlyph.star,
                    label: favorite ? l10n.favoriteRemove : l10n.favoriteAdd,
                    action: FileAction.favorite,
                    filled: favorite,
                  ),
                  _actionRow(
                    context,
                    key: _actionKey(FileAction.rename, 'menu-rename-${row.id}'),
                    glyph: OrbitGlyph.edit,
                    label: l10n.actionRename,
                    action: FileAction.rename,
                  ),
                  _actionRow(
                    context,
                    key: _actionKey(
                      FileAction.details,
                      'menu-details-${row.id}',
                    ),
                    glyph: OrbitGlyph.info,
                    label: l10n.actionDetails,
                    action: FileAction.details,
                  ),
                  _actionRow(
                    context,
                    key: _actionKey(
                      FileAction.history,
                      'action-history-${row.id}',
                    ),
                    glyph: OrbitGlyph.history,
                    label: l10n.actionHistory,
                    action: FileAction.history,
                  ),
                  if (file && isZipName(row.name))
                    _actionRow(
                      context,
                      key: _actionKey(
                        FileAction.archive,
                        'action-archive-${row.id}',
                      ),
                      glyph: OrbitGlyph.openInNew,
                      label: l10n.libraryBrowseArchive,
                      action: FileAction.archive,
                    ),
                  _actionRow(
                    context,
                    key: _actionKey(FileAction.hide, 'action-hide-${row.id}'),
                    glyph: OrbitGlyph.archive,
                    label: l10n.libraryHideFromLibrary,
                    action: FileAction.hide,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CleanGroupCard(
                children: [
                  _actionRow(
                    context,
                    key: _actionKey(FileAction.delete, 'menu-delete-${row.id}'),
                    glyph: OrbitGlyph.trash,
                    label: l10n.actionDelete,
                    action: FileAction.delete,
                    danger: true,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionRow(
    BuildContext context, {
    required Key key,
    required OrbitGlyph glyph,
    required String label,
    required FileAction action,
    bool danger = false,
    bool filled = false,
  }) {
    final color = danger ? OrbitColors.danger : OrbitColors.textPrimary;
    return CleanRow(
      key: key,
      leading: OrbitIcon(glyph, size: 21, color: color, filled: filled),
      title: label,
      destructive: danger,
      showChevron: false,
      onTap: () => Navigator.of(context).pop(action),
    );
  }
}

Future<void> renameNodeWithDialog(
  BuildContext context,
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  NodeRow row, {
  VoidCallback? onRenamed,
  ValueChanged<bool>? onBusy,
  double bottomOffset = 0,
}) async {
  final l10n = context.l10n;
  var edited = row.name;
  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.actionRename),
      content: TextFormField(
        key: const ValueKey('rename-field'),
        initialValue: row.name,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(labelText: l10n.libraryRenameNameLabel),
        onChanged: (value) => edited = value,
        onFieldSubmitted: (value) => Navigator.of(dialogContext).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          key: const ValueKey('rename-save'),
          onPressed: () => Navigator.of(dialogContext).pop(edited),
          child: Text(l10n.actionRename),
        ),
      ],
    ),
  );
  if (name == null || name.trim().isEmpty || !context.mounted) return;
  onBusy?.call(true);
  try {
    await ref.read(vaultServiceProvider).rename(row.id, name);
    _toast(messenger, l10n.libraryRenamed, bottomOffset: bottomOffset);
    onRenamed?.call();
  } on VaultServiceException catch (error) {
    _toast(
      messenger,
      error.message.isEmpty ? l10n.libraryRenameFailed : error.message,
      bottomOffset: bottomOffset,
    );
  } on Object {
    _toast(messenger, l10n.libraryRenameFailed, bottomOffset: bottomOffset);
  } finally {
    onBusy?.call(false);
  }
}

class _BatchRenameValues {
  const _BatchRenameValues({
    required this.prefix,
    required this.suffix,
    required this.numbering,
    required this.start,
  });

  final String prefix;
  final String suffix;
  final bool numbering;
  final int start;
}

class _BatchRenameDialog extends StatefulWidget {
  const _BatchRenameDialog({required this.count});

  final int count;

  @override
  State<_BatchRenameDialog> createState() => _BatchRenameDialogState();
}

class _BatchRenameDialogState extends State<_BatchRenameDialog> {
  final _prefix = TextEditingController();
  final _suffix = TextEditingController();
  final _start = TextEditingController(text: '1');
  var _numbering = true;

  @override
  void dispose() {
    _prefix.dispose();
    _suffix.dispose();
    _start.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.batchRenameTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.batchSelected(widget.count)),
            const SizedBox(height: OrbitSpacing.three),
            TextFormField(
              key: const ValueKey('batch-rename-prefix'),
              controller: _prefix,
              autofocus: true,
              decoration: InputDecoration(labelText: l10n.batchPrefixLabel),
            ),
            const SizedBox(height: OrbitSpacing.two),
            TextFormField(
              key: const ValueKey('batch-rename-suffix'),
              controller: _suffix,
              decoration: InputDecoration(labelText: l10n.batchSuffixLabel),
            ),
            SwitchListTile(
              key: const ValueKey('batch-rename-numbering'),
              contentPadding: EdgeInsets.zero,
              value: _numbering,
              title: Text(l10n.batchAddNumbering),
              onChanged: (value) => setState(() => _numbering = value),
            ),
            if (_numbering)
              TextFormField(
                key: const ValueKey('batch-rename-start'),
                controller: _start,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.batchStartAtLabel),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          key: const ValueKey('batch-rename-save'),
          onPressed: () => Navigator.of(context).pop(
            _BatchRenameValues(
              prefix: _prefix.text,
              suffix: _suffix.text,
              numbering: _numbering,
              start: int.tryParse(_start.text.trim()) ?? 1,
            ),
          ),
          child: Text(l10n.actionRename),
        ),
      ],
    );
  }
}

Future<bool> batchRenameNodes(
  BuildContext context,
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  List<NodeRow> rows, {
  ValueChanged<bool>? onBusy,
  double bottomOffset = 0,
}) async {
  if (rows.isEmpty) return false;
  final l10n = context.l10n;
  final values = await showDialog<_BatchRenameValues>(
    context: context,
    builder: (_) => _BatchRenameDialog(count: rows.length),
  );
  if (values == null || !context.mounted) return false;
  final names = <String, String>{};
  var number = values.start;
  for (final row in rows) {
    final folder = row.kind == NodeKind.folder.index;
    final ext = folder ? '' : p.extension(row.name);
    final stem = folder ? row.name : p.basenameWithoutExtension(row.name);
    final body = values.numbering ? '$number' : stem;
    names[row.id] = '${values.prefix}$body${values.suffix}$ext';
    number++;
  }
  onBusy?.call(true);
  try {
    await ref.read(vaultServiceProvider).renameMany(names);
    _toast(
      messenger,
      rows.length == 1
          ? l10n.libraryRenamed
          : l10n.batchRenamedMany(rows.length),
      bottomOffset: bottomOffset,
    );
    return true;
  } on VaultServiceException catch (error) {
    _toast(
      messenger,
      error.message.isEmpty ? l10n.batchRenameFailed : error.message,
      bottomOffset: bottomOffset,
    );
  } on Object {
    _toast(messenger, l10n.batchRenameFailed, bottomOffset: bottomOffset);
  } finally {
    onBusy?.call(false);
  }
  return false;
}

void showDetailsSheet(
  BuildContext context, {
  required NodeRow row,
  required String location,
  int? size,
  int? itemCount,
  ThumbnailLoader? loadThumbnail,
  Key sheetKey = const ValueKey('details-sheet'),
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _DetailsSheet(
      row: row,
      size: size,
      itemCount: itemCount,
      location: location,
      loadThumbnail: loadThumbnail,
      sheetKey: sheetKey,
    ),
  );
}

String _fileTypeLabel(String name, AppLocalizations l10n) {
  final ext = p.extension(name).replaceFirst('.', '').toLowerCase();
  if (ext.isEmpty) return l10n.commonFile;
  return l10n.detailsFileType(ext.toUpperCase());
}

class _DetailsSheet extends StatelessWidget {
  const _DetailsSheet({
    required this.row,
    required this.size,
    required this.itemCount,
    required this.location,
    this.loadThumbnail,
    this.sheetKey = const ValueKey('details-sheet'),
  });

  final NodeRow row;
  final int? size;
  final int? itemCount;
  final String location;
  final ThumbnailLoader? loadThumbnail;
  final Key sheetKey;

  @override
  Widget build(BuildContext context) {
    final folder = row.kind == NodeKind.folder.index;
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final rows = <(OrbitGlyph, String, String)>[
      (
        folder ? OrbitGlyph.folder : OrbitGlyph.file,
        l10n.detailsType,
        folder ? l10n.commonFolder : _fileTypeLabel(row.name, l10n),
      ),
      (
        OrbitGlyph.pieChart,
        l10n.detailsSize,
        folder
            ? (itemCount == null ? '—' : l10n.itemsCount(itemCount!))
            : (size == null ? '—' : formatBytes(size!)),
      ),
      (OrbitGlyph.folder, l10n.detailsLocation, location),
      (
        OrbitGlyph.add,
        l10n.detailsCreated,
        formatFullDate(row.createdPhysical, l10n: l10n),
      ),
      (
        OrbitGlyph.recent,
        l10n.detailsModified,
        formatFullDate(row.updatedPhysical, l10n: l10n),
      ),
      (
        OrbitGlyph.lock,
        l10n.detailsStored,
        l10n.detailsEncryptedBeforeStorage,
      ),
    ];
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: sheetKey,
        padding: const EdgeInsets.fromLTRB(
          OrbitSpacing.four,
          OrbitSpacing.one,
          OrbitSpacing.four,
          OrbitSpacing.six,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l10n.actionDetails,
                textAlign: TextAlign.center,
                style: cleanTitleStyle(context),
              ),
            ),
            const SizedBox(height: 12),
            CleanGroupCard(
              children: [
                Padding(
                  padding: const EdgeInsets.all(OrbitSpacing.four),
                  child: Row(
                    children: [
                      if (folder)
                        TypeTile(name: row.name, folder: true, size: 48)
                      else
                        FileTile(
                          nodeId: row.id,
                          name: row.name,
                          size: 48,
                          loadThumbnail: loadThumbnail,
                        ),
                      const SizedBox(width: OrbitSpacing.three),
                      Expanded(
                        child: Text(
                          row.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: OrbitColors.textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            CleanGroupCard(
              children: [
                for (final entry in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CleanMetrics.rowHorizontalPadding,
                      vertical: 14,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OrbitIcon(
                          entry.$1,
                          size: 20,
                          color: OrbitColors.textSecondary,
                        ),
                        const SizedBox(width: 14),
                        Text(
                          entry.$2,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: OrbitColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: OrbitSpacing.four),
                        Expanded(
                          child: Text(
                            entry.$3,
                            textAlign: TextAlign.end,
                            style: orbitTabularStyle(
                              theme.textTheme.bodyMedium?.copyWith(
                                color: OrbitColors.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> saveCopyNode(
  BuildContext context,
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  NodeRow row, {
  ValueChanged<bool>? onBusy,
  double bottomOffset = 0,
}) async {
  final l10n = context.l10n;
  String? target;
  try {
    target = await FilePicker.platform.getDirectoryPath(
      dialogTitle: l10n.librarySaveCopyDialogTitle,
    );
  } on Object {
    _toast(messenger, l10n.folderPickerFailed, bottomOffset: bottomOffset);
    return false;
  }
  if (target == null || target.isEmpty) return false;
  onBusy?.call(true);
  try {
    final safeName = p.basename(row.name);
    var destination = File(p.join(target, safeName));
    var suffix = 1;
    while (await destination.exists()) {
      final stem = p.basenameWithoutExtension(safeName);
      final ext = p.extension(safeName);
      destination = File(p.join(target, '$stem ($suffix)$ext'));
      suffix++;
    }
    await ref.read(vaultServiceProvider).exportNodeToFile(
          row.id,
          destination,
        );
    _toast(
      messenger,
      l10n.librarySaved(p.basename(destination.path)),
      bottomOffset: bottomOffset,
    );
    return true;
  } on VaultServiceException catch (error) {
    _toast(
      messenger,
      error.message.isEmpty ? l10n.librarySaveFailed : error.message,
      bottomOffset: bottomOffset,
    );
  } on Object {
    _toast(messenger, l10n.librarySaveFailed, bottomOffset: bottomOffset);
  } finally {
    onBusy?.call(false);
  }
  return false;
}

/// Shared move-to-trash confirmation used by every library delete path.
Future<bool> confirmDeleteNodes(
  BuildContext context,
  List<NodeRow> rows, {
  Key dialogKey = const ValueKey('delete-confirm-dialog'),
}) async {
  if (rows.isEmpty) return false;
  final l10n = context.l10n;
  return OrbitConfirmDialog.show(
    context,
    key: dialogKey,
    confirmKey: const ValueKey('delete-confirm'),
    cancelKey: const ValueKey('delete-cancel'),
    title: l10n.deleteConfirmTitle,
    body: rows.length == 1
        ? l10n.deleteConfirmSingleBody(rows.first.name)
        : l10n.deleteConfirmManyBody(rows.length),
    confirmLabel: l10n.deleteConfirmAction,
    destructive: true,
  );
}

Future<bool> deleteNodes(
  BuildContext context,
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  List<NodeRow> rows, {
  ValueChanged<bool>? onBusy,
  double bottomOffset = 0,
  Key dialogKey = const ValueKey('delete-confirm-dialog'),
  VoidCallback? onRestored,
}) async {
  if (rows.isEmpty) return false;
  if (!await confirmDeleteNodes(context, rows, dialogKey: dialogKey)) {
    return false;
  }
  if (!context.mounted) return false;
  final l10n = context.l10n;
  final service = ref.read(vaultServiceProvider);
  final ids = [for (final row in rows) row.id];
  onBusy?.call(true);
  try {
    final processed = await service.deleteMany(ids);
    if (processed.isEmpty) {
      _toast(messenger, l10n.libraryDeleteFailed, bottomOffset: bottomOffset);
      return false;
    }
    if (processed.length == 1) {
      final row = rows.firstWhere(
        (candidate) => candidate.id == processed.first,
        orElse: () => rows.first,
      );
      _toast(
        messenger,
        l10n.movedToTrash,
        actionLabel: l10n.actionUndo,
        onAction: () => _undoRestore(
          service,
          messenger,
          [row],
          l10n,
          onRestored: onRestored,
        ),
        bottomOffset: bottomOffset,
      );
    } else {
      _toast(
        messenger,
        l10n.movedCountToTrash(processed.length),
        actionLabel: l10n.actionUndo,
        onAction: () => _undoRestore(
          service,
          messenger,
          [
            for (final row in rows)
              if (processed.contains(row.id)) row,
          ],
          l10n,
          onRestored: onRestored,
        ),
        bottomOffset: bottomOffset,
      );
    }
    return true;
  } on Object {
    _toast(messenger, l10n.libraryDeleteFailed, bottomOffset: bottomOffset);
    return false;
  } finally {
    onBusy?.call(false);
  }
}

Future<void> _undoRestore(
  VaultService service,
  ScaffoldMessengerState messenger,
  List<NodeRow> rows,
  AppLocalizations l10n, {
  VoidCallback? onRestored,
}) async {
  try {
    final restored = await service.restoreMany([for (final r in rows) r.id]);
    if (!messenger.mounted) return;
    if (restored.length == 1) {
      final row = rows.firstWhere(
        (candidate) => candidate.id == restored.first,
        orElse: () => rows.first,
      );
      _toast(messenger, l10n.libraryRestored(row.name));
    } else {
      _toast(messenger, l10n.restoredCountItems(restored.length));
    }
    onRestored?.call();
  } on VaultServiceException catch (error) {
    _toast(
      messenger,
      error.message.isEmpty ? l10n.libraryRestoreFailed : error.message,
    );
  } on Object {
    _toast(messenger, l10n.libraryRestoreFailed);
  }
}

Future<bool> hideNodes(
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  List<NodeRow> rows,
  AppLocalizations l10n, {
  ValueChanged<bool>? onBusy,
  double bottomOffset = 0,
  VoidCallback? onUndone,
}) async {
  if (rows.isEmpty) return false;
  final store = HiddenStore(ref.read(databaseProvider));
  onBusy?.call(true);
  try {
    for (final row in rows) {
      await store.hide(row.id);
    }
    _toast(
      messenger,
      rows.length == 1
          ? l10n.hiddenFromLibrary
          : l10n.hiddenCountItems(rows.length),
      actionLabel: l10n.actionUndo,
      onAction: () async {
        for (final row in rows) {
          await store.show(row.id);
        }
        onUndone?.call();
      },
      bottomOffset: bottomOffset,
    );
    return true;
  } on Object {
    _toast(messenger, l10n.libraryHideFailed, bottomOffset: bottomOffset);
    return false;
  } finally {
    onBusy?.call(false);
  }
}

Future<bool> toggleFavoriteNode(
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  String nodeId,
  AppLocalizations l10n, {
  double bottomOffset = 0,
}) async {
  final store = FavoritesStore(ref.read(databaseProvider));
  try {
    final favorite = await store.toggleFavorite(nodeId);
    _toast(
      messenger,
      favorite ? l10n.favoriteAdded : l10n.favoriteRemoved,
      bottomOffset: bottomOffset,
    );
    return favorite;
  } on Object {
    _toast(messenger, l10n.favoriteUpdateFailed, bottomOffset: bottomOffset);
    return false;
  }
}

Future<bool> setFavoriteNodes(
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  Iterable<String> nodeIds,
  bool favorite,
  AppLocalizations l10n, {
  ValueChanged<bool>? onBusy,
  double bottomOffset = 0,
}) async {
  final store = FavoritesStore(ref.read(databaseProvider));
  onBusy?.call(true);
  try {
    for (final id in nodeIds) {
      await store.setFavorite(id, favorite);
    }
    _toast(
      messenger,
      favorite ? l10n.favoriteAdded : l10n.favoriteRemoved,
      bottomOffset: bottomOffset,
    );
    return true;
  } on Object {
    _toast(messenger, l10n.favoriteUpdateFailed, bottomOffset: bottomOffset);
    return false;
  } finally {
    onBusy?.call(false);
  }
}

Future<bool> _confirmOutbound(
  BuildContext context, {
  required bool share,
  required int count,
  Key dialogKey = const ValueKey('outbound-dialog'),
  Key confirmKey = const ValueKey('outbound-confirm'),
  Key cancelKey = const ValueKey('outbound-cancel'),
  String? body,
}) async {
  final l10n = context.l10n;
  return OrbitConfirmDialog.show(
    context,
    key: dialogKey,
    confirmKey: confirmKey,
    cancelKey: cancelKey,
    title: share
        ? (count == 1 ? l10n.shareOutsideTitle : l10n.shareCountTitle(count))
        : l10n.openOutsideTitle,
    body: body ?? l10n.outboundConfirmBody,
    confirmLabel: share ? l10n.actionShare : l10n.actionOpen,
    destructive: true,
  );
}

/// Clears any prior plaintext copies before writing new share/open-with files.
Future<Directory> prepareShareDirectory(
  WidgetRef ref,
  ShareService share,
) async {
  try {
    await share.cleanupShared();
  } on Object {
    // Native cleanup is best effort; still clear the app-side temp folder.
  }
  final appDir = ref.read(appDirectoryProvider);
  final tempDir = Directory(p.join(appDir.path, shareTempDirectoryName));
  try {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  } on Object {
    // Fall through and try to recreate the directory.
  }
  await tempDir.create(recursive: true);
  return tempDir;
}

/// Deduplicates filenames case-insensitively within a share temp batch.
String uniqueTempFileName(String rawName, Set<String> usedLower) {
  final base = p.basename(rawName).trim();
  final safe = base.isEmpty || base == '.' || base == '..' ? 'file' : base;
  final stem = p.basenameWithoutExtension(safe);
  final ext = p.extension(safe);
  var candidate = safe;
  var suffix = 2;
  while (!usedLower.add(candidate.toLowerCase())) {
    candidate = '$stem ($suffix)$ext';
    suffix++;
  }
  return candidate;
}

Future<void> _deleteTempFilesQuietly(
  VaultService vault,
  List<File> files,
) async {
  for (final file in files) {
    try {
      await vault.deleteTempFile(file);
    } on Object {
      // Best effort cleanup; next share and startup sweep clear leftovers.
    }
  }
}

Future<void> _showOutboundError(
  ScaffoldMessengerState messenger,
  Object error,
  String fallback, {
  double bottomOffset = 0,
}) async {
  String message = fallback;
  if (error is ShareException) {
    message = error.message;
  } else if (error is VaultServiceException) {
    message = error.message;
  }
  _toast(
    messenger,
    message.isEmpty ? fallback : message,
    bottomOffset: bottomOffset,
  );
}

Future<bool> shareNodes(
  BuildContext context,
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  List<NodeRow> rows, {
  ValueChanged<bool>? onBusy,
  double bottomOffset = 0,
  Key dialogKey = const ValueKey('outbound-dialog'),
  Key confirmKey = const ValueKey('outbound-confirm'),
  Key cancelKey = const ValueKey('outbound-cancel'),
  String? body,
}) async {
  final l10n = context.l10n;
  final files = [
    for (final row in rows)
      if (row.kind == NodeKind.fileNode.index) row,
  ];
  if (files.isEmpty) {
    _toast(messenger, l10n.shareSelectFiles, bottomOffset: bottomOffset);
    return false;
  }
  if (!await _confirmOutbound(
    context,
    share: true,
    count: files.length,
    dialogKey: dialogKey,
    confirmKey: confirmKey,
    cancelKey: cancelKey,
    body: body,
  )) {
    return false;
  }
  final share = ref.read(shareServiceProvider);
  final vault = ref.read(vaultServiceProvider);
  onBusy?.call(true);
  final created = <File>[];
  try {
    final tempDir = await prepareShareDirectory(ref, share);
    final out = <ShareFile>[];
    final usedNames = <String>{};
    for (final row in files) {
      final file = await vault.decryptToTempFile(
        row.id,
        directory: tempDir,
        fileName: uniqueTempFileName(row.name, usedNames),
      );
      created.add(file);
      out.add(
        ShareFile(path: file.path, mimeType: mimeTypeForName(row.name)),
      );
    }
    final shared = await share.shareFiles(out);
    if (!shared) {
      await _deleteTempFilesQuietly(vault, created);
      _toast(messenger, l10n.shareUnavailable, bottomOffset: bottomOffset);
      return false;
    }
    return true;
  } on Object catch (error) {
    await _deleteTempFilesQuietly(vault, created);
    await _showOutboundError(
      messenger,
      error,
      l10n.shareFilesFailed,
      bottomOffset: bottomOffset,
    );
    return false;
  } finally {
    onBusy?.call(false);
  }
}

Future<bool> openWithNode(
  BuildContext context,
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  NodeRow row, {
  ValueChanged<bool>? onBusy,
  double bottomOffset = 0,
  Key dialogKey = const ValueKey('outbound-dialog'),
  Key confirmKey = const ValueKey('outbound-confirm'),
  Key cancelKey = const ValueKey('outbound-cancel'),
  String? body,
}) async {
  if (row.kind != NodeKind.fileNode.index) return false;
  final l10n = context.l10n;
  if (!await _confirmOutbound(
    context,
    share: false,
    count: 1,
    dialogKey: dialogKey,
    confirmKey: confirmKey,
    cancelKey: cancelKey,
    body: body,
  )) {
    return false;
  }
  final share = ref.read(shareServiceProvider);
  final vault = ref.read(vaultServiceProvider);
  onBusy?.call(true);
  File? created;
  try {
    final tempDir = await prepareShareDirectory(ref, share);
    final file = await vault.decryptToTempFile(
      row.id,
      directory: tempDir,
      fileName: row.name,
    );
    created = file;
    final opened = await share.openFile(
      ShareFile(path: file.path, mimeType: mimeTypeForName(row.name)),
    );
    if (!opened) {
      await _deleteTempFilesQuietly(vault, [file]);
      _toast(messenger, l10n.openFileNoApp, bottomOffset: bottomOffset);
      return false;
    }
    return true;
  } on Object catch (error) {
    if (created != null) await _deleteTempFilesQuietly(vault, [created]);
    await _showOutboundError(
      messenger,
      error,
      l10n.openFileFailed,
      bottomOffset: bottomOffset,
    );
    return false;
  } finally {
    onBusy?.call(false);
  }
}

/// Shared new-folder dialog with an inline busy spinner on Create.
Future<bool> showNewFolderDialog({
  required BuildContext context,
  required Future<void> Function(String name) onCreate,
}) async {
  final created = await showDialog<bool>(
    context: context,
    builder: (_) => _NewFolderDialog(onCreate: onCreate),
  );
  return created ?? false;
}

class _NewFolderDialog extends StatefulWidget {
  const _NewFolderDialog({required this.onCreate});

  final Future<void> Function(String name) onCreate;

  @override
  State<_NewFolderDialog> createState() => _NewFolderDialogState();
}

class _NewFolderDialogState extends State<_NewFolderDialog> {
  final _controller = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onCreate(name);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on VaultServiceException catch (error) {
      if (!mounted) return;
      final fallback = context.l10n.libraryFolderCreateFailed;
      setState(() {
        _busy = false;
        _error = error.message.isEmpty ? fallback : error.message;
      });
    } on Object {
      if (!mounted) return;
      final fallback = context.l10n.libraryFolderCreateFailed;
      setState(() {
        _busy = false;
        _error = fallback;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(l10n.libraryNewFolder),
        content: TextField(
          key: const ValueKey('new-folder-field'),
          controller: _controller,
          autofocus: true,
          enabled: !_busy,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l10n.libraryFolderNameLabel,
            errorText: _error,
          ),
          onSubmitted: (_) => _submit(),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: Text(l10n.actionCancel),
          ),
          OrbitBusyButton(
            key: const ValueKey('new-folder-create'),
            busy: _busy,
            onPressed: _submit,
            child: Text(l10n.actionCreate),
          ),
        ],
      ),
    );
  }
}

Future<bool> compressNodes(
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  List<NodeRow> rows,
  AppLocalizations l10n, {
  required String? parentId,
  ValueChanged<bool>? onBusy,
  double bottomOffset = 0,
}) async {
  if (rows.isEmpty) return false;
  onBusy?.call(true);
  try {
    final service = ref.read(archiveServiceProvider);
    final newId = await service.createZipFromNodes(
      [for (final row in rows) row.id],
      parentId: parentId,
    );
    final created = await ref.read(databaseProvider).nodeById(newId);
    _toast(
      messenger,
      l10n.compressCreated(created?.name ?? 'archive.zip'),
      bottomOffset: bottomOffset,
    );
    return true;
  } on FormatException catch (error) {
    _toast(messenger, error.message, bottomOffset: bottomOffset);
  } on VaultServiceException catch (error) {
    _toast(
      messenger,
      error.message.isEmpty ? l10n.compressFailed : error.message,
      bottomOffset: bottomOffset,
    );
  } on Object {
    _toast(messenger, l10n.compressFailed, bottomOffset: bottomOffset);
  } finally {
    onBusy?.call(false);
  }
  return false;
}
