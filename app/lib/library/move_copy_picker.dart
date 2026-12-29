import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core_models/models.dart';
import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/tokens.dart';
import '../vault/vault_service.dart';
import 'library_file_actions.dart';

class MoveCopyOutcome {
  const MoveCopyOutcome({required this.success, required this.message});

  final bool success;
  final String message;
}

class PickerCrumb {
  const PickerCrumb({required this.id, required this.name});

  final String id;
  final String name;
}

/// Folder destination picker used for batch move and copy. Only live,
/// non-hidden folders are listed; when moving, selected folders and their
/// subtrees are excluded so a folder cannot land inside itself.
class MoveCopyPicker extends ConsumerStatefulWidget {
  const MoveCopyPicker({
    super.key,
    required this.nodeIds,
    required this.moving,
  });

  final List<String> nodeIds;
  final bool moving;

  @override
  ConsumerState<MoveCopyPicker> createState() => _MoveCopyPickerState();
}

class _MoveCopyPickerState extends ConsumerState<MoveCopyPicker> {
  List<PickerCrumb> _path = const [];
  Set<String> _blocked = const {};
  Set<String> _hidden = const {};
  StreamSubscription<Set<String>>? _hiddenSub;
  late Stream<List<NodeRow>> _childrenStream;
  var _blockedReady = false;
  var _busy = false;

  String? get _destinationId => _path.isEmpty ? null : _path.last.id;

  @override
  void initState() {
    super.initState();
    final db = ref.read(databaseProvider);
    _childrenStream = db.watchChildrenOf(_destinationId);
    _hiddenSub = db.watchHiddenIds().listen((ids) {
      if (mounted) setState(() => _hidden = ids);
    });
    _loadBlocked();
  }

  void _refreshChildrenStream() {
    _childrenStream =
        ref.read(databaseProvider).watchChildrenOf(_destinationId);
  }

  @override
  void dispose() {
    _hiddenSub?.cancel();
    super.dispose();
  }

  Future<void> _loadBlocked() async {
    if (!widget.moving) {
      if (mounted) setState(() => _blockedReady = true);
      return;
    }
    final db = ref.read(databaseProvider);
    final blocked = <String>{};
    for (final id in widget.nodeIds) {
      final row = await db.nodeById(id);
      if (row == null || row.kind != NodeKind.folder.index) continue;
      if (!blocked.add(row.id)) continue;
      final queue = <String>[row.id];
      while (queue.isNotEmpty) {
        final current = queue.removeLast();
        final children = await db.childrenOf(current);
        for (final child in children) {
          if (child.kind != NodeKind.folder.index) continue;
          if (blocked.add(child.id)) queue.add(child.id);
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _blocked = blocked;
      _blockedReady = true;
    });
  }

  Future<void> _newFolder() async {
    await showNewFolderDialog(
      context: context,
      onCreate: (name) =>
          ref.read(vaultServiceProvider).createFolder(_destinationId, name),
    );
  }

  Future<void> _confirm() async {
    if (_busy) return;
    final l10n = context.l10n;
    setState(() => _busy = true);
    final service = ref.read(vaultServiceProvider);
    final destination = _destinationId;
    final destinationName = _path.isEmpty ? l10n.tabLibrary : _path.last.name;
    try {
      if (widget.moving) {
        await service.moveMany(widget.nodeIds, destination);
      } else {
        await service.copyMany(widget.nodeIds, destination);
      }
      if (!mounted) return;
      final count = widget.nodeIds.length;
      final message = widget.moving
          ? (count == 1
              ? l10n.pickerMovedOne(destinationName)
              : l10n.pickerMovedMany(count, destinationName))
          : (count == 1
              ? l10n.pickerCopiedOne(destinationName)
              : l10n.pickerCopiedMany(count, destinationName));
      Navigator.of(context).pop(
        MoveCopyOutcome(success: true, message: message),
      );
    } on VaultServiceException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      Navigator.of(context).pop(
        MoveCopyOutcome(success: false, message: error.message),
      );
    } on Object {
      if (!mounted) return;
      setState(() => _busy = false);
      Navigator.of(context).pop(
        MoveCopyOutcome(
          success: false,
          message:
              widget.moving ? l10n.pickerMoveFailed : l10n.pickerCopyFailed,
        ),
      );
    }
  }

  void _openFolder(NodeRow folder) {
    if (_busy) return;
    setState(() {
      _path = [
        ..._path,
        PickerCrumb(id: folder.id, name: folder.name),
      ];
      _refreshChildrenStream();
    });
  }

  void _jumpTo(int index) {
    if (_busy || index >= _path.length) return;
    setState(() {
      _path = _path.sublist(0, index);
      _refreshChildrenStream();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final moving = widget.moving;
    final destinationName = _path.isEmpty ? l10n.tabLibrary : _path.last.name;
    return PopScope(
      canPop: !_busy,
      child: ColoredBox(
        color: OrbitColors.settingsBackground,
        child: Scaffold(
          key: const ValueKey('move-copy-picker'),
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(
              children: [
                CleanPageHeader(
                  title:
                      moving ? l10n.pickerMoveToTitle : l10n.pickerCopyToTitle,
                  onBack: _busy ? () {} : null,
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: OrbitSpacing.page,
                    ),
                    child: Row(
                      children: [
                        _crumb(l10n.tabLibrary, 0, selected: _path.isEmpty),
                        for (var i = 0; i < _path.length; i++) ...[
                          Center(
                            child: OrbitIcon(
                              OrbitGlyph.chevronRight,
                              size: 16,
                              color: OrbitColors.textSecondary,
                            ),
                          ),
                          _crumb(
                            _path[i].name,
                            i + 1,
                            selected: i == _path.length - 1,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    OrbitSpacing.page,
                    12,
                    OrbitSpacing.page,
                    12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          destinationName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: OrbitColors.textPrimary,
                                  ),
                        ),
                      ),
                      const SizedBox(width: OrbitSpacing.two),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: OutlinedButton.icon(
                          key: const ValueKey('picker-new-folder'),
                          onPressed: _busy ? null : _newFolder,
                          icon:
                              const OrbitIcon(OrbitGlyph.folderPlus, size: 18),
                          label: Text(l10n.libraryNewFolder),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _blockedReady
                      ? StreamBuilder<List<NodeRow>>(
                          stream: _childrenStream,
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return CleanEmptyCard(
                                glyph: OrbitGlyph.alert,
                                iconColor: OrbitColors.danger,
                                title: l10n.pickerLoadFailed,
                                body: l10n.pickerLoadFailed,
                                primaryLabel: l10n.actionTryAgain,
                                onPrimary: () =>
                                    setState(_refreshChildrenStream),
                              );
                            }
                            if (!snapshot.hasData) {
                              return const Center(child: OrbitLoadingBlock());
                            }
                            final folders = [
                              for (final row in snapshot.data!)
                                if (row.kind == NodeKind.folder.index &&
                                    !_hidden.contains(row.id) &&
                                    !(moving && _blocked.contains(row.id)))
                                  row,
                            ]..sort(
                                (a, b) => a.name.toLowerCase().compareTo(
                                      b.name.toLowerCase(),
                                    ),
                              );
                            if (folders.isEmpty) {
                              return Center(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.all(OrbitSpacing.six),
                                  child: Text(
                                    l10n.pickerNoFolders,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: OrbitColors.textSecondary,
                                        ),
                                  ),
                                ),
                              );
                            }
                            return CustomScrollView(
                              slivers: [
                                CleanSliverList(
                                  padding: const EdgeInsets.fromLTRB(
                                    OrbitSpacing.page,
                                    0,
                                    OrbitSpacing.page,
                                    16,
                                  ),
                                  itemCount: folders.length,
                                  itemBuilder: (context, index) {
                                    final folder = folders[index];
                                    return CleanRow(
                                      key: ValueKey(
                                        'picker-folder-${folder.id}',
                                      ),
                                      leading: TypeTile(
                                        name: folder.name,
                                        folder: true,
                                        size: 36,
                                      ),
                                      title: folder.name,
                                      onTap: _busy
                                          ? null
                                          : () => _openFolder(folder),
                                    );
                                  },
                                ),
                              ],
                            );
                          },
                        )
                      : const Center(child: OrbitLoadingBlock()),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    OrbitSpacing.page,
                    4,
                    OrbitSpacing.page,
                    16,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: OrbitBusyButton(
                      key: const ValueKey('picker-confirm'),
                      busy: _busy,
                      onPressed: _confirm,
                      expanded: true,
                      child: Text(
                        moving ? l10n.pickerMoveHere : l10n.pickerCopyHere,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _crumb(String label, int index, {required bool selected}) {
    final disabled = selected || _busy;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: selected
              ? OrbitColors.settingsSegmentActive
              : OrbitColors.settingsWell,
          shape: StadiumBorder(
            side: BorderSide(
              color: selected
                  ? OrbitColors.settingsSegmentBorder
                  : OrbitColors.settingsCardBorder,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('picker-crumb-$index'),
            onTap: disabled ? null : () => _jumpTo(index),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 160,
                minHeight: 48,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: selected
                              ? OrbitColors.textPrimary
                              : OrbitColors.textSecondary,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
