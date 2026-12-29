import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core_models/models.dart';
import '../core_sync/op_log.dart';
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
import 'rewind_view.dart';

class RewindScreen extends ConsumerStatefulWidget {
  const RewindScreen({
    super.key,
    required this.folderId,
    required this.folderName,
  });

  final String? folderId;
  final String folderName;

  @override
  ConsumerState<RewindScreen> createState() => _RewindScreenState();
}

class _RewindScreenState extends ConsumerState<RewindScreen> {
  var _ops = const <OrbitOp>[];
  var _current = const <String, OrbitNode>{};
  var _latestRenames = const <String, HybridClock>{};
  List<OrbitOp>? _cachedOps;
  double? _cachedPosition;
  String? _cachedFolderId;
  RewindView? _cachedView;
  var _loaded = false;
  var _failed = false;
  var _position = 1.0;
  var _startMillis = 0;
  var _endMillis = 0;
  final Set<String> _pending = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final service = ref.read(vaultServiceProvider);
      final ops = await service.operations();
      final nodes = await ref.read(databaseProvider).allNodes();
      if (!mounted) return;
      final start = ops.isEmpty
          ? 0
          : ops.map((op) => op.clock.physicalMillis).reduce(min);
      final latest = ops.isEmpty
          ? start
          : ops.map((op) => op.clock.physicalMillis).reduce(max);
      final latestRenames = <String, HybridClock>{};
      for (final op in ops) {
        if (op.kind != OpKind.rename) continue;
        final known = latestRenames[op.nodeId];
        if (known == null || op.clock > known) {
          latestRenames[op.nodeId] = op.clock;
        }
      }
      setState(() {
        _ops = ops;
        _current = {for (final node in nodes) node.id: node};
        _latestRenames = latestRenames;
        _cachedView = null;
        _startMillis = start;
        _endMillis = max(DateTime.now().millisecondsSinceEpoch, latest);
        _position = 1;
        _loaded = true;
        _failed = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loaded = true;
        _failed = true;
      });
    }
  }

  RewindView _computeView() {
    if (_cachedView != null &&
        identical(_cachedOps, _ops) &&
        _cachedPosition == _position &&
        _cachedFolderId == widget.folderId) {
      return _cachedView!;
    }
    final bound = _clockAt(_millisAt(_position));
    final now = _clockAt(_endMillis);
    final nodes = OpReducer.replayTo(_ops, bound);
    final folder = widget.folderId == null ? null : nodes[widget.folderId];
    String? restoreNameFor(OrbitNode? historical) {
      final live = historical == null ? null : _current[historical.id];
      if (historical == null || live == null || live.isDeleted) return null;
      final latest = _latestRenames[historical.id];
      if (latest == null || latest >= now) return null;
      return live.name == historical.name ? null : historical.name;
    }

    final entries = <RewindEntry>[
      for (final node in nodes.values)
        if (node.parentId == widget.folderId)
          () {
            final live = _current[node.id];
            final gone = live == null || live.isDeleted;
            return RewindEntry(
              node: node,
              goneNow: gone,
              restoreName: gone ? null : restoreNameFor(node),
            );
          }(),
    ]..sort((a, b) {
        final byKind = a.node.kind.index.compareTo(b.node.kind.index);
        if (byKind != 0) return byKind;
        final byName =
            a.node.name.toLowerCase().compareTo(b.node.name.toLowerCase());
        return byName != 0 ? byName : a.node.id.compareTo(b.node.id);
      });
    final view = RewindView(
      folderName: folder?.name ?? '',
      folderRestoreName: restoreNameFor(folder),
      entries: entries,
    );
    _cachedOps = _ops;
    _cachedPosition = _position;
    _cachedFolderId = widget.folderId;
    _cachedView = view;
    return view;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    return CleanPageScaffold(
      title: l10n.rewindTitle,
      body: LayoutBuilder(
        builder: (context, constraints) => _body(
          context,
          cleanContentInset(constraints.maxWidth),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, double inset) {
    final l10n = context.l10n;
    if (_failed) {
      return CleanEmptyCard(
        glyph: OrbitGlyph.alert,
        iconColor: OrbitColors.danger,
        title: l10n.rewindTitle,
        body: l10n.rewindLoadFailed,
        primaryLabel: l10n.actionTryAgain,
        onPrimary: () {
          setState(() {
            _loaded = false;
            _failed = false;
          });
          _load();
        },
      );
    }
    if (!_loaded) return const Center(child: OrbitLoadingBlock());
    if (_ops.isEmpty) {
      return CleanEmptyCard(
        glyph: OrbitGlyph.history,
        title: l10n.rewindEmptyTitle,
        body: l10n.rewindEmptyBody,
      );
    }
    final loadThumbnail = ref.read(vaultServiceProvider).thumbnailEntryFor;
    final view = _computeView();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, view, inset),
        Expanded(
          child: view.entries.isEmpty
              ? CleanEmptyCard(
                  glyph: OrbitGlyph.history,
                  title: l10n.rewindTitle,
                  body: l10n.rewindNothingAtTime,
                )
              : CustomScrollView(
                  slivers: [
                    CleanSliverList(
                      padding: EdgeInsets.fromLTRB(
                        OrbitSpacing.page + inset,
                        2,
                        OrbitSpacing.page + inset,
                        OrbitSpacing.three,
                      ),
                      dividerIndent: 74,
                      itemCount: view.entries.length,
                      itemBuilder: (context, index) => _row(
                        context,
                        view.entries[index],
                        loadThumbnail,
                      ),
                    ),
                  ],
                ),
        ),
        _timeline(context, inset),
      ],
    );
  }

  Widget _header(BuildContext context, RewindView view, double inset) {
    final name = view.folderName.isEmpty ? widget.folderName : view.folderName;
    final folderId = widget.folderId;
    final pending = folderId != null && _pending.contains(folderId);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        OrbitSpacing.page + inset,
        4,
        OrbitSpacing.page + inset,
        0,
      ),
      child: CleanSectionLabel(
        name,
        trailing: view.folderRestoreName != null && folderId != null
            ? TextButton(
                onPressed: pending
                    ? null
                    : () => _rename(folderId, view.folderRestoreName!),
                child: pending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(context.l10n.rewindRestoreName),
              )
            : null,
      ),
    );
  }

  Widget _row(
    BuildContext context,
    RewindEntry entry,
    ThumbnailLoader loadThumbnail,
  ) {
    final folder = entry.node.kind == NodeKind.folder;
    final theme = Theme.of(context);
    final actions = _actions(context, entry);
    final row = Padding(
      key: entry.goneNow ? null : ValueKey(entry.node.id),
      padding: const EdgeInsets.fromLTRB(
        CleanMetrics.rowHorizontalPadding - 2,
        12,
        OrbitSpacing.three,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (folder)
                TypeTile(name: entry.node.name, folder: true, size: 44)
              else
                FileTile(
                  nodeId: entry.node.id,
                  name: entry.node.name,
                  size: 44,
                  loadThumbnail: loadThumbnail,
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.node.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: OrbitColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      folder
                          ? context.l10n.commonFolder
                          : context.l10n.commonFile,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: OrbitColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (actions != null) ...[
            const SizedBox(height: OrbitSpacing.one),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: OrbitSpacing.one,
              children: actions,
            ),
          ],
        ],
      ),
    );
    return entry.goneNow
        ? Opacity(
            key: ValueKey(entry.node.id),
            opacity: 0.68,
            child: row,
          )
        : row;
  }

  List<Widget>? _actions(BuildContext context, RewindEntry entry) {
    final l10n = context.l10n;
    final pending = _pending.contains(entry.node.id);
    if (entry.goneNow) {
      return [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: OrbitColors.settingsSubtleButton,
            borderRadius: BorderRadius.circular(OrbitRadii.full),
            border: Border.all(color: OrbitColors.settingsCardBorder),
          ),
          child: Text(
            l10n.rewindDeleted,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: OrbitColors.textSecondary,
                ),
          ),
        ),
        TextButton.icon(
          onPressed: pending ? null : () => _restore(entry.node),
          icon: pending
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const OrbitIcon(OrbitGlyph.restore, size: 18),
          label: Text(l10n.actionRestore),
        ),
      ];
    }
    final name = entry.restoreName;
    if (name == null) return null;
    return [
      TextButton.icon(
        onPressed: pending ? null : () => _rename(entry.node.id, name),
        icon: pending
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const OrbitIcon(OrbitGlyph.history, size: 18),
        label: Text(l10n.rewindRestoreName),
      ),
    ];
  }

  Widget _timeline(BuildContext context, double inset) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        OrbitSpacing.page + inset,
        OrbitSpacing.two,
        OrbitSpacing.page + inset,
        OrbitSpacing.four,
      ),
      child: CleanGroupCard(
        dividers: false,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OrbitIcon(
                OrbitGlyph.history,
                size: CleanMetrics.glyphSize,
                color: OrbitColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  _formatTime(_millisAt(_position)),
                  style: orbitTabularStyle(
                    Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: OrbitColors.textPrimary,
                        ),
                  ),
                ),
              ),
            ],
          ),
          Slider(
            value: _position,
            onChanged: (value) => setState(() => _position = value),
            semanticFormatterCallback: (value) => _formatTime(_millisAt(value)),
          ),
        ],
      ),
    );
  }

  int _millisAt(double position) {
    if (_endMillis <= _startMillis) return _endMillis;
    final span = _endMillis - _startMillis;
    return _startMillis + (span * position).round();
  }

  HybridClock _clockAt(int millis) => HybridClock(
        physicalMillis: millis,
        counter: 1 << 30,
        deviceId: '~',
      );

  Future<void> _restore(OrbitNode node) async {
    if (_pending.contains(node.id)) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    setState(() => _pending.add(node.id));
    try {
      await ref.read(vaultServiceProvider).restoreNode(node.id);
      OrbitToast.showOn(messenger, l10n.libraryRestored(node.name));
    } on VaultServiceException catch (error) {
      OrbitToast.showOn(messenger, error.message);
    } on Object {
      OrbitToast.showOn(messenger, l10n.libraryRestoreFailed);
    }
    if (!mounted) return;
    await _load();
    if (mounted) setState(() => _pending.remove(node.id));
  }

  Future<void> _rename(String nodeId, String name) async {
    if (_pending.contains(nodeId)) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    setState(() => _pending.add(nodeId));
    try {
      await ref.read(vaultServiceProvider).rename(nodeId, name);
      OrbitToast.showOn(messenger, l10n.rewindRenamedTo(name));
    } on VaultServiceException catch (error) {
      OrbitToast.showOn(messenger, error.message);
    } on Object {
      OrbitToast.showOn(messenger, l10n.rewindRenameFailed);
    }
    if (!mounted) return;
    await _load();
    if (mounted) setState(() => _pending.remove(nodeId));
  }

  String _formatTime(int millis) => formatFullDate(millis, l10n: context.l10n);
}
