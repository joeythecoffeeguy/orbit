import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core_models/models.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/format.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../vault/vault_service.dart';
import 'library_file_actions.dart' show vaultLocationFor;

class TrashScreen extends ConsumerStatefulWidget {
  const TrashScreen({super.key});

  @override
  ConsumerState<TrashScreen> createState() => _TrashScreenState();
}

class _TrashEntry {
  const _TrashEntry({
    required this.node,
    required this.location,
    this.size,
  });

  final OrbitNode node;
  final String location;
  final int? size;

  String get id => node.id;
  String get name => node.name;
  int get deletedMillis => node.deletedClock?.physicalMillis ?? 0;
}

class _TrashScreenState extends ConsumerState<TrashScreen> {
  static const _emptyBusyKey = '__empty__';
  static const _batchConfirmKey = '__batch__';

  List<_TrashEntry>? _entries;
  Object? _loadError;
  var _loading = true;
  var _generation = 0;
  final Set<String> _selected = <String>{};
  final Map<String, String> _busy = <String, String>{};
  final Set<String> _confirming = <String>{};
  String? _batchBusy;

  void _toast(String message) {
    OrbitToast.showOn(
      ScaffoldMessenger.of(context),
      message,
      bottomOffset: _selected.isNotEmpty ? OrbitToast.barClearance : 0,
    );
  }

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<List<_TrashEntry>> _loadTrash() async {
    final service = ref.read(vaultServiceProvider);
    final db = ref.read(databaseProvider);
    final items = await service.trash();
    if (items.isEmpty) return const <_TrashEntry>[];
    if (!mounted) return const <_TrashEntry>[];
    final l10n = context.l10n;
    final byId = await db.ancestorNodesFor(
      items.map((node) => node.parentId),
    );
    final fileIds = [
      for (final node in items)
        if (node.kind == NodeKind.fileNode) node.id,
    ];
    final sizes = fileIds.isEmpty
        ? const <String, int>{}
        : await db.watchLatestSizesOf(fileIds).first;
    return [
      for (final node in items)
        _TrashEntry(
          node: node,
          location: vaultLocationFor(node.parentId, byId, l10n),
          size: node.kind == NodeKind.fileNode ? sizes[node.id] : null,
        ),
    ];
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final entries = await _loadTrash();
      if (!mounted || generation != _generation) return;
      setState(() {
        _entries = entries;
        _loading = false;
        _loadError = null;
        final ids = {for (final entry in entries) entry.id};
        _selected.removeWhere((id) => !ids.contains(id));
      });
    } on Object catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _entries = null;
        _loading = false;
        _loadError = error;
      });
    }
  }

  void _toggleSelected(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  void _clearSelection() {
    if (_selected.isEmpty) return;
    setState(_selected.clear);
  }

  bool _allSelected(List<_TrashEntry> entries) =>
      entries.isNotEmpty &&
      entries.every((entry) => _selected.contains(entry.id));

  void _toggleSelectAll(List<_TrashEntry> entries) {
    setState(() {
      if (_allSelected(entries)) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll([for (final entry in entries) entry.id]);
      }
    });
  }

  List<_TrashEntry> _selectedEntries() {
    final entries = _entries ?? const <_TrashEntry>[];
    return [
      for (final entry in entries)
        if (_selected.contains(entry.id)) entry,
    ];
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final entries = _entries;
    final selecting = _selected.isNotEmpty;
    final emptyBusy = _busy.containsKey(_emptyBusyKey);
    final batchBusy = _batchBusy != null;
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selected.isNotEmpty) _clearSelection();
      },
      child: ColoredBox(
        color: OrbitColors.settingsBackground,
        child: Scaffold(
          key: const ValueKey('trash-screen'),
          backgroundColor: Colors.transparent,
          bottomNavigationBar: selecting ? _batchBar(context) : null,
          body: SafeArea(
            bottom: !selecting,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final inset = cleanContentInset(constraints.maxWidth);
                return Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        OrbitSpacing.page + inset,
                        10,
                        OrbitSpacing.page + inset,
                        14,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: CleanMetrics.headerHeight,
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: selecting
                                  ? CleanCircleButton(
                                      key: const ValueKey('selection-close'),
                                      glyph: OrbitGlyph.close,
                                      tooltip: l10n.actionCloseSelection,
                                      onPressed: _clearSelection,
                                    )
                                  : CleanCircleButton(
                                      glyph: OrbitGlyph.chevronLeft,
                                      tooltip: l10n.actionBack,
                                      onPressed: () =>
                                          Navigator.of(context).maybePop(),
                                    ),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: selecting ? 92 : 56,
                              ),
                              child: Semantics(
                                header: true,
                                child: Text(
                                  selecting
                                      ? l10n.selectionCount(_selected.length)
                                      : l10n.settingsTrashTitle,
                                  key: selecting
                                      ? const ValueKey('trash-selection-count')
                                      : null,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: selecting
                                      ? orbitTabularStyle(
                                          cleanTitleStyle(context),
                                        )
                                      : cleanTitleStyle(context),
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: selecting
                                  ? TextButton(
                                      key: const ValueKey(
                                        'selection-select-all',
                                      ),
                                      onPressed:
                                          entries == null || entries.isEmpty
                                              ? null
                                              : () => _toggleSelectAll(entries),
                                      child: Text(
                                        entries != null && _allSelected(entries)
                                            ? l10n.actionClearAll
                                            : l10n.actionSelectAll,
                                        style: TextStyle(
                                          color: OrbitColors.accent,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    )
                                  : (entries != null && entries.isNotEmpty)
                                      ? _emptyTrashButton(
                                          l10n,
                                          emptyBusy: emptyBusy,
                                          batchBusy: batchBusy,
                                        )
                                      : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: _loading
                          ? const Center(
                              child: OrbitLoadingBlock(
                                key: ValueKey('trash-loading'),
                              ),
                            )
                          : _loadError != null
                              ? _errorBody(context)
                              : entries == null || entries.isEmpty
                                  ? CleanEmptyCard(
                                      key: const ValueKey('trash-empty-state'),
                                      glyph: OrbitGlyph.trash,
                                      title: l10n.trashEmptyTitle,
                                      body: l10n.trashEmptyBody,
                                    )
                                  : CustomScrollView(
                                      key: const ValueKey('trash-content'),
                                      slivers: [
                                        SliverPadding(
                                          padding: EdgeInsets.fromLTRB(
                                            OrbitSpacing.page + inset,
                                            2,
                                            OrbitSpacing.page + inset,
                                            0,
                                          ),
                                          sliver: SliverToBoxAdapter(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                10,
                                                0,
                                                4,
                                                10,
                                              ),
                                              child: Text(
                                                l10n.itemsCount(entries.length),
                                                key: const ValueKey(
                                                  'trash-count',
                                                ),
                                                style: orbitTabularStyle(
                                                  Theme.of(context)
                                                      .textTheme
                                                      .bodyMedium
                                                      ?.copyWith(
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color: OrbitColors
                                                            .textSecondary,
                                                      ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        CleanSliverList(
                                          padding: EdgeInsets.fromLTRB(
                                            OrbitSpacing.page + inset,
                                            0,
                                            OrbitSpacing.page + inset,
                                            36,
                                          ),
                                          dividerIndent: 72,
                                          itemCount: entries.length,
                                          itemBuilder: (context, index) => _row(
                                            context,
                                            entries[index],
                                          ),
                                        ),
                                      ],
                                    ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyTrashButton(
    AppLocalizations l10n, {
    required bool emptyBusy,
    required bool batchBusy,
  }) {
    return SizedBox(
      width: 48,
      height: 48,
      child: Material(
        color: OrbitColors.settingsSubtleButton,
        shape: CircleBorder(
          side: BorderSide(color: OrbitColors.settingsCardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: IconButton(
          key: const ValueKey('trash-empty'),
          tooltip: l10n.trashEmptyAction,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          padding: EdgeInsets.zero,
          onPressed: emptyBusy || batchBusy ? null : _emptyTrash,
          icon: emptyBusy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : OrbitIcon(
                  OrbitGlyph.trash,
                  size: 20,
                  color: OrbitColors.textPrimary,
                ),
        ),
      ),
    );
  }

  Widget _errorBody(BuildContext context) {
    final l10n = context.l10n;
    return CleanEmptyCard(
      key: const ValueKey('trash-error-view'),
      glyph: OrbitGlyph.alert,
      iconColor: OrbitColors.danger,
      title: l10n.trashLoadFailed,
      body: l10n.trashEmptyBody,
      primaryKey: const ValueKey('trash-retry'),
      primaryLabel: l10n.actionRetry,
      onPrimary: () {
        setState(() {
          _loading = true;
          _loadError = null;
        });
        _reload();
      },
    );
  }

  Widget _batchBar(BuildContext context) {
    final l10n = context.l10n;
    final busy = _batchBusy != null;
    return Container(
      key: const ValueKey('selection-bar'),
      decoration: BoxDecoration(
        color: OrbitColors.settingsCard,
        border: Border(
          top: BorderSide(color: OrbitColors.settingsCardBorder),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: OrbitSpacing.three,
            vertical: OrbitSpacing.two,
          ),
          child: Row(
            children: [
              TextButton.icon(
                key: const ValueKey('trash-batch-restore'),
                onPressed: busy ? null : _restoreSelected,
                icon: _batchBusy == 'restore'
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const OrbitIcon(OrbitGlyph.restore, size: 19),
                label: Text(l10n.actionRestore),
              ),
              TextButton.icon(
                key: const ValueKey('trash-batch-purge'),
                onPressed: busy ? null : _purgeSelected,
                style: TextButton.styleFrom(
                  foregroundColor: OrbitColors.danger,
                ),
                icon: _batchBusy == 'purge'
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const OrbitIcon(OrbitGlyph.trash, size: 19),
                label: Text(l10n.trashPurge),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, _TrashEntry entry) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final node = entry.node;
    final folder = node.kind == NodeKind.folder;
    final selected = _selected.contains(node.id);
    final loadThumbnail = ref.read(vaultServiceProvider).thumbnailEntryFor;
    final busyAction = _busy[node.id];
    final emptyBusy = _busy.containsKey(_emptyBusyKey);
    final busy = busyAction != null || _batchBusy != null || emptyBusy;
    final sizeLabel = folder
        ? l10n.commonFolder
        : (entry.size == null ? '—' : formatBytes(entry.size!));
    return Material(
      key: ValueKey('trash-row-${node.id}'),
      type: MaterialType.transparency,
      child: Ink(
        color: selected ? OrbitColors.accentSoft : Colors.transparent,
        child: InkWell(
          onLongPress: busy ? null : () => _toggleSelected(node.id),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              OrbitSpacing.two,
              OrbitSpacing.three,
              OrbitSpacing.three,
              OrbitSpacing.two,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      label: node.name,
                      child: Checkbox(
                        key: ValueKey('trash-check-${node.id}'),
                        value: selected,
                        onChanged:
                            busy ? null : (_) => _toggleSelected(node.id),
                      ),
                    ),
                    const SizedBox(width: OrbitSpacing.one),
                    if (folder)
                      TypeTile(name: node.name, folder: true, size: 44)
                    else
                      FileTile(
                        nodeId: node.id,
                        name: node.name,
                        size: 44,
                        loadThumbnail: loadThumbnail,
                      ),
                    const SizedBox(width: OrbitSpacing.three),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            node.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: OrbitColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$sizeLabel · ${l10n.trashDeletedOn(formatFullDate(entry.deletedMillis, l10n: l10n))}',
                            style: orbitTabularStyle(
                              theme.textTheme.bodySmall?.copyWith(
                                color: OrbitColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            entry.location,
                            maxLines: 2,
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
                const SizedBox(height: OrbitSpacing.one),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: OrbitSpacing.one,
                  children: [
                    TextButton.icon(
                      key: ValueKey('trash-restore-${node.id}'),
                      onPressed: busy ? null : () => _restore(entry),
                      icon: busyAction == 'restore'
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const OrbitIcon(OrbitGlyph.restore, size: 18),
                      label: Text(l10n.actionRestore),
                    ),
                    TextButton.icon(
                      key: ValueKey('trash-purge-${node.id}'),
                      onPressed: busy ? null : () => _purge(entry),
                      style: TextButton.styleFrom(
                        foregroundColor: OrbitColors.danger,
                      ),
                      icon: busyAction == 'purge'
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const OrbitIcon(OrbitGlyph.trash, size: 18),
                      label: Text(l10n.trashPurge),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _restore(_TrashEntry entry) async {
    if (_busy.containsKey(entry.id) || _batchBusy != null) return;
    final l10n = context.l10n;
    setState(() => _busy[entry.id] = 'restore');
    try {
      await ref.read(vaultServiceProvider).restoreNode(entry.id);
      if (!mounted) return;
      setState(() => _selected.remove(entry.id));
      _toast(l10n.libraryRestored(entry.name));
    } on VaultServiceException catch (error) {
      if (mounted) _toast(error.message);
    } on Object {
      if (mounted) _toast(l10n.libraryRestoreFailed);
    } finally {
      if (mounted) {
        setState(() => _busy.remove(entry.id));
        await _reload();
      }
    }
  }

  Future<void> _purge(_TrashEntry entry) async {
    if (_busy.containsKey(entry.id) ||
        _confirming.contains(entry.id) ||
        _batchBusy != null) {
      return;
    }
    final l10n = context.l10n;
    _confirming.add(entry.id);
    final confirmed = await OrbitConfirmDialog.show(
      context,
      key: const ValueKey('trash-purge-dialog'),
      confirmKey: const ValueKey('trash-purge-confirm'),
      cancelKey: const ValueKey('trash-purge-cancel'),
      title: l10n.trashDeleteConfirmTitle,
      body: l10n.trashDeleteConfirmBody(entry.name),
      confirmLabel: l10n.actionDelete,
      destructive: true,
    );
    _confirming.remove(entry.id);
    if (!confirmed || !mounted) return;
    setState(() => _busy[entry.id] = 'purge');
    try {
      await ref.read(vaultServiceProvider).purge(entry.id);
      if (!mounted) return;
      setState(() => _selected.remove(entry.id));
      _toast(l10n.trashDeleted(entry.name));
    } on VaultServiceException catch (error) {
      if (mounted) _toast(error.message);
    } on Object {
      if (mounted) _toast(l10n.trashPurgeFailed);
    } finally {
      if (mounted) {
        setState(() => _busy.remove(entry.id));
        await _reload();
      }
    }
  }

  Future<void> _emptyTrash() async {
    if (_busy.containsKey(_emptyBusyKey) ||
        _confirming.contains(_emptyBusyKey)) {
      return;
    }
    final l10n = context.l10n;
    final count = _entries?.length ?? 0;
    _confirming.add(_emptyBusyKey);
    final confirmed = await OrbitConfirmDialog.show(
      context,
      key: const ValueKey('trash-empty-dialog'),
      confirmKey: const ValueKey('trash-empty-confirm'),
      cancelKey: const ValueKey('trash-empty-cancel'),
      title: l10n.trashEmptyConfirmTitle,
      body: l10n.trashEmptyConfirmBody(l10n.itemsCount(count)),
      confirmLabel: l10n.trashEmptyAction,
      destructive: true,
    );
    _confirming.remove(_emptyBusyKey);
    if (!confirmed || !mounted) return;
    setState(() => _busy[_emptyBusyKey] = 'empty');
    try {
      await ref.read(vaultServiceProvider).emptyTrash();
      if (!mounted) return;
      setState(_selected.clear);
      _toast(l10n.trashEmptied);
    } on VaultServiceException catch (error) {
      if (mounted) _toast(error.message);
    } on Object {
      if (mounted) _toast(l10n.trashEmptyFailed);
    } finally {
      if (mounted) {
        setState(() => _busy.remove(_emptyBusyKey));
        await _reload();
      }
    }
  }

  Future<void> _restoreSelected() async {
    if (_batchBusy != null) return;
    final entries = _selectedEntries();
    if (entries.isEmpty) return;
    final l10n = context.l10n;
    setState(() => _batchBusy = 'restore');
    try {
      await ref.read(vaultServiceProvider).restoreMany([
        for (final entry in entries) entry.id,
      ]);
      if (!mounted) return;
      _toast(
        entries.length == 1
            ? l10n.libraryRestored(entries.single.name)
            : l10n.restoredCountItems(entries.length),
      );
      setState(_selected.clear);
    } on VaultServiceException catch (error) {
      if (mounted) _toast(error.message);
    } on Object {
      if (mounted) _toast(l10n.libraryRestoreFailed);
    } finally {
      if (mounted) {
        setState(() => _batchBusy = null);
        await _reload();
      }
    }
  }

  Future<void> _purgeSelected() async {
    if (_batchBusy != null || _confirming.contains(_batchConfirmKey)) return;
    final entries = _selectedEntries();
    if (entries.isEmpty) return;
    final l10n = context.l10n;
    _confirming.add(_batchConfirmKey);
    final confirmed = await OrbitConfirmDialog.show(
      context,
      key: const ValueKey('trash-batch-purge-dialog'),
      confirmKey: const ValueKey('trash-batch-purge-confirm'),
      cancelKey: const ValueKey('trash-batch-purge-cancel'),
      title: l10n.trashDeleteConfirmTitle,
      body: entries.length == 1
          ? l10n.trashDeleteConfirmBody(entries.single.name)
          : l10n.trashPurgeSelectedBody(entries.length),
      confirmLabel: l10n.actionDelete,
      destructive: true,
    );
    _confirming.remove(_batchConfirmKey);
    if (!confirmed || !mounted) return;
    setState(() => _batchBusy = 'purge');
    try {
      await ref.read(vaultServiceProvider).purgeMany([
        for (final entry in entries) entry.id,
      ]);
      if (!mounted) return;
      _toast(
        entries.length == 1
            ? l10n.trashDeleted(entries.single.name)
            : l10n.trashDeletedCount(entries.length),
      );
      setState(_selected.clear);
    } on VaultServiceException catch (error) {
      if (mounted) _toast(error.message);
    } on Object {
      if (mounted) _toast(l10n.trashPurgeFailed);
    } finally {
      if (mounted) {
        setState(() => _batchBusy = null);
        await _reload();
      }
    }
  }
}
