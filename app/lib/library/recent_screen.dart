import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core_models/models.dart';
import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/clean_surfaces.dart';
import '../ui/clean_timeline.dart';
import '../ui/components.dart';
import '../ui/format.dart';
import '../ui/motion.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../viewer/gallery_entry.dart';
import '../viewer/viewer_screen.dart';
import 'favorites_store.dart';
import 'library_file_actions.dart';
import 'selection_bar.dart';

/// Live hidden-node ids. Recent and Search filter rows through this stream so
/// hiding an item removes it from both lists right away.
final nodeHiddenIdsProvider = StreamProvider.autoDispose<Set<String>>(
  (ref) => ref.watch(databaseProvider).watchHiddenIds(),
);

class _RecentIdsKey {
  const _RecentIdsKey(this.ids);

  final List<String> ids;

  @override
  bool operator ==(Object other) =>
      other is _RecentIdsKey && _listEquals(ids, other.ids);

  @override
  int get hashCode => Object.hashAll(ids);
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

final _recentSizesProvider =
    StreamProvider.autoDispose.family<Map<String, int>, _RecentIdsKey>(
  (ref, key) => ref.watch(databaseProvider).watchLatestSizesOf(key.ids),
);

/// Opens the shared action sheet with the legacy `node-action-*` /
/// `node-details-sheet` / `delete-dialog` / `plaintext-*` keys used by
/// Recent and Search tests.
Future<void> showNodeActions(
  BuildContext context,
  WidgetRef ref, {
  required NodeRow row,
  required String location,
  required int? size,
  required ThumbnailLoader? loadThumbnail,
  VoidCallback? onChanged,
  ValueChanged<bool>? onBusy,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  await openNodeActionSheet(
    context: context,
    ref: ref,
    messenger: messenger,
    row: row,
    location: location,
    size: size,
    archiveParentId: row.parentId,
    loadThumbnail: loadThumbnail,
    onBusy: onBusy,
    onChanged: onChanged,
    useNodeActionKeys: true,
    detailsSheetKey: const ValueKey('node-details-sheet'),
    deleteDialogKey: const ValueKey('delete-dialog'),
    outboundDialogKey: const ValueKey('plaintext-dialog'),
    outboundConfirmKey: const ValueKey('plaintext-confirm'),
    outboundCancelKey: const ValueKey('plaintext-cancel'),
    outboundBody: l10n.recentShareConfirmBody,
  );
}

Future<bool> shareNodeRows(
  BuildContext context,
  WidgetRef ref,
  List<NodeRow> rows, {
  ValueChanged<bool>? onBusy,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  return shareNodes(
    context,
    ref,
    messenger,
    rows,
    onBusy: onBusy,
    dialogKey: const ValueKey('plaintext-dialog'),
    confirmKey: const ValueKey('plaintext-confirm'),
    cancelKey: const ValueKey('plaintext-cancel'),
    body: l10n.recentShareConfirmBody,
  );
}

Future<bool> deleteNodeRows(
  BuildContext context,
  WidgetRef ref,
  List<NodeRow> rows, {
  VoidCallback? onChanged,
  ValueChanged<bool>? onBusy,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await deleteNodes(
    context,
    ref,
    messenger,
    rows,
    onBusy: onBusy,
    dialogKey: const ValueKey('delete-dialog'),
    onRestored: onChanged,
  );
  if (ok) onChanged?.call();
  return ok;
}

Future<bool> toggleFavoriteNodeRows(
  BuildContext context,
  WidgetRef ref,
  List<NodeRow> rows, {
  VoidCallback? onChanged,
  ValueChanged<bool>? onBusy,
}) async {
  if (rows.isEmpty) return false;
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final store = FavoritesStore(ref.read(databaseProvider));
  onBusy?.call(true);
  try {
    final current = await store.favoriteIds();
    final remove = rows.every((row) => current.contains(row.id));
    final ok = await setFavoriteNodes(
      ref,
      messenger,
      [for (final row in rows) row.id],
      !remove,
      l10n,
    );
    if (ok) onChanged?.call();
    return ok;
  } on Object {
    OrbitToast.showOn(messenger, l10n.favoriteUpdateFailed);
    return false;
  } finally {
    onBusy?.call(false);
  }
}

Future<bool> hideNodeRows(
  BuildContext context,
  WidgetRef ref,
  List<NodeRow> rows, {
  VoidCallback? onChanged,
  ValueChanged<bool>? onBusy,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await hideNodes(
    ref,
    messenger,
    rows,
    context.l10n,
    onBusy: onBusy,
    onUndone: onChanged,
  );
  if (ok) onChanged?.call();
  return ok;
}

class RecentGroup {
  const RecentGroup(this.title, this.rows);

  final String title;
  final List<NodeRow> rows;
}

/// Groups newest-first files by calendar day, newest day first.
List<RecentGroup> groupRecentFiles(
  List<NodeRow> rows, {
  AppLocalizations? l10n,
}) {
  final strings = l10n ?? fallbackLocalizations();
  final byDay = <DateTime, List<NodeRow>>{};
  final order = <DateTime>[];
  for (final row in rows) {
    final time = DateTime.fromMillisecondsSinceEpoch(row.updatedPhysical);
    final day = DateTime(time.year, time.month, time.day);
    if (!byDay.containsKey(day)) {
      byDay[day] = [];
      order.add(day);
    }
    byDay[day]!.add(row);
  }
  return [
    for (final day in order)
      RecentGroup(
        formatTimelineDate(day.millisecondsSinceEpoch, l10n: strings),
        byDay[day]!,
      ),
  ];
}

class RecentScreen extends ConsumerStatefulWidget {
  const RecentScreen({super.key, this.onBrowseLibrary});

  final VoidCallback? onBrowseLibrary;

  @override
  ConsumerState<RecentScreen> createState() => _RecentScreenState();
}

class _RecentScreenState extends ConsumerState<RecentScreen> {
  static const _heroExtent = 230.0;

  final _scrollController = ScrollController();
  final _headerKeys = <String, GlobalKey>{};
  final _collapsed = ValueNotifier<bool>(false);
  final Set<String> _selected = <String>{};
  Key? _selectionBusyKey;
  var _selectionActionInFlight = false;
  var _actionMenuInFlight = false;
  String? _busyNodeId;
  var _grid = true;
  var _isDragging = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _collapsed.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final collapsed = _scrollController.offset >= _heroExtent - 24;
    if (_collapsed.value != collapsed) {
      _collapsed.value = collapsed;
    }
  }

  void _pruneSelected(List<NodeRow>? rows, Set<String> hidden) {
    if (_selected.isEmpty || rows == null) return;
    final visibleIds = {
      for (final row in rows)
        if (!hidden.contains(row.id)) row.id,
    };
    if (_selected.any((id) => !visibleIds.contains(id))) {
      setState(() => _selected.removeWhere((id) => !visibleIds.contains(id)));
    }
  }

  GlobalKey _headerKeyFor(String label) =>
      _headerKeys.putIfAbsent(label, GlobalKey.new);

  void _toggleSection(List<NodeRow> rows) {
    HapticFeedback.selectionClick();
    setState(() {
      final ids = [for (final row in rows) row.id];
      if (ids.every(_selected.contains)) {
        _selected.removeAll(ids);
      } else {
        _selected.addAll(ids);
      }
    });
  }

  void _onRowTap(
    NodeRow row,
    List<GalleryEntry> gallery,
    Map<String, int> galleryIndex,
    bool selecting,
  ) {
    if (selecting) {
      _toggleSelected(row.id);
      return;
    }
    HapticFeedback.selectionClick();
    final imageIndex = galleryIndex[row.id];
    Navigator.of(context).push(
      OrbitPageRoute<void>(
        builder: (context) => ViewerScreen(
          nodeId: row.id,
          name: row.name,
          gallery: imageIndex != null ? gallery : null,
          initialIndex: imageIndex ?? 0,
          heroTag: imageIndex != null ? 'recent-${row.id}' : null,
        ),
      ),
    );
  }

  List<NodeRow> _visibleRows(
    AsyncValue<List<NodeRow>> files,
    Set<String> hidden,
  ) {
    final rows = files.valueOrNull;
    if (rows == null) return const <NodeRow>[];
    return [
      for (final row in rows)
        if (!hidden.contains(row.id)) row,
    ];
  }

  List<NodeRow> _selectedRows() {
    final files = ref.read(recentFilesProvider);
    final hidden =
        ref.read(nodeHiddenIdsProvider).valueOrNull ?? const <String>{};
    final rows = _visibleRows(files, hidden);
    return [
      for (final row in rows)
        if (_selected.contains(row.id)) row,
    ];
  }

  void _toggleSelected(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  void _clearSelection() {
    if (_selected.isEmpty) return;
    setState(() {
      _selected.clear();
      _selectionBusyKey = null;
      _selectionActionInFlight = false;
    });
  }

  bool _allSelected(List<NodeRow> rows) =>
      rows.isNotEmpty && rows.every((row) => _selected.contains(row.id));

  void _toggleSelectAll(List<NodeRow> rows) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_allSelected(rows)) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll([for (final row in rows) row.id]);
      }
    });
  }

  Future<void> _openMenu(NodeRow row) async {
    if (_actionMenuInFlight) return;
    _actionMenuInFlight = true;
    setState(() => _busyNodeId = row.id);
    try {
      final l10n = context.l10n;
      final db = ref.read(databaseProvider);
      final nodes = await db.ancestorNodesFor([row.parentId]);
      final location = vaultLocationFor(row.parentId, nodes, l10n);
      final size = row.kind == NodeKind.fileNode.index
          ? (await db.watchLatestSizesOf([row.id]).first)[row.id]
          : null;
      if (!mounted) return;
      await showNodeActions(
        context,
        ref,
        row: row,
        location: location,
        size: size,
        loadThumbnail: ref.read(vaultServiceProvider).thumbnailEntryFor,
        onBusy: (busy) {
          if (!mounted) return;
          setState(() => _busyNodeId = busy ? row.id : null);
        },
      );
    } finally {
      _actionMenuInFlight = false;
      if (mounted && _busyNodeId == row.id) {
        setState(() => _busyNodeId = null);
      }
    }
  }

  void _setSelectionBusy(Key key, bool busy) {
    if (!mounted) return;
    setState(() => _selectionBusyKey = busy ? key : null);
  }

  Future<void> _batchDelete() async {
    if (_selectionActionInFlight || _selectionBusyKey != null) return;
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    _selectionActionInFlight = true;
    const key = ValueKey('recent-batch-delete');
    try {
      final ok = await deleteNodeRows(
        context,
        ref,
        rows,
        onBusy: (busy) => _setSelectionBusy(key, busy),
      );
      if (ok && mounted) setState(_selected.clear);
    } finally {
      _selectionActionInFlight = false;
    }
  }

  Future<void> _batchShare() async {
    if (_selectionActionInFlight || _selectionBusyKey != null) return;
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    _selectionActionInFlight = true;
    const key = ValueKey('recent-batch-share');
    try {
      final ok = await shareNodeRows(
        context,
        ref,
        rows,
        onBusy: (busy) => _setSelectionBusy(key, busy),
      );
      if (ok && mounted) setState(_selected.clear);
    } finally {
      _selectionActionInFlight = false;
    }
  }

  Future<void> _batchFavorite() async {
    if (_selectionActionInFlight || _selectionBusyKey != null) return;
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    _selectionActionInFlight = true;
    const key = ValueKey('recent-batch-favorite');
    try {
      final ok = await toggleFavoriteNodeRows(
        context,
        ref,
        rows,
        onBusy: (busy) => _setSelectionBusy(key, busy),
      );
      if (ok && mounted) setState(_selected.clear);
    } finally {
      _selectionActionInFlight = false;
    }
  }

  Future<void> _batchHide() async {
    if (_selectionActionInFlight || _selectionBusyKey != null) return;
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    _selectionActionInFlight = true;
    const key = ValueKey('recent-batch-hide');
    try {
      final ok = await hideNodeRows(
        context,
        ref,
        rows,
        onBusy: (busy) => _setSelectionBusy(key, busy),
      );
      if (ok && mounted) setState(_selected.clear);
    } finally {
      _selectionActionInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    ref.listen<AsyncValue<List<NodeRow>>>(
      recentFilesProvider,
      (_, next) => _pruneSelected(
        next.valueOrNull,
        ref.read(nodeHiddenIdsProvider).valueOrNull ?? const <String>{},
      ),
    );
    ref.listen<AsyncValue<Set<String>>>(
      nodeHiddenIdsProvider,
      (_, next) => _pruneSelected(
        ref.read(recentFilesProvider).valueOrNull,
        next.valueOrNull ?? const <String>{},
      ),
    );
    final files = ref.watch(recentFilesProvider);
    final hidden =
        ref.watch(nodeHiddenIdsProvider).valueOrNull ?? const <String>{};
    final rows = _visibleRows(files, hidden);
    final selecting = _selected.isNotEmpty;
    final loadThumbnail = ref.read(vaultServiceProvider).thumbnailEntryFor;
    final sizes = ref
            .watch(
              _recentSizesProvider(
                _RecentIdsKey(rows.map((row) => row.id).toList()),
              ),
            )
            .valueOrNull ??
        const <String, int>{};
    final groups = groupRecentFiles(rows, l10n: l10n);
    const pinnedExtent = 60.0;
    final sections = [
      for (final group in groups)
        TimelineSection(
          _headerKeyFor(group.title),
          DateTime.fromMillisecondsSinceEpoch(group.rows.first.updatedPhysical),
        ),
    ];
    final titleText =
        selecting ? l10n.selectionCount(_selected.length) : l10n.tabRecent;
    final titleKey = selecting
        ? const ValueKey('recent-selection-count')
        : const ValueKey('recent-title');
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selected.isNotEmpty) {
          _clearSelection();
        }
      },
      child: ColoredBox(
        color: OrbitColors.settingsBackground,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          bottomNavigationBar: selecting
              ? OrbitScrollVisibility(
                  visible: !_isDragging,
                  child: _selectionBar(context),
                )
              : null,
          body: SafeArea(
            top: false,
            child: OrbitTimelineScroll(
              controller: _scrollController,
              sections: sections,
              topOffset: pinnedExtent + timelineDateHeaderExtent(context),
              labelFor: (date) =>
                  '${monthShort(l10n, date.month)} ${date.year}',
              child: OrbitScrollActivityTracker(
                onDraggingChanged: (dragging) {
                  if (_isDragging == dragging || !mounted) return;
                  if (_selected.isNotEmpty) {
                    setState(() => _isDragging = dragging);
                  } else {
                    _isDragging = dragging;
                  }
                },
                child: LayoutBuilder(
                  builder: (context, constraints) => CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: _heroExtent,
                          child: Center(
                            child: ValueListenableBuilder<bool>(
                              valueListenable: _collapsed,
                              builder: (context, collapsed, _) => Semantics(
                                header: true,
                                child: Text(
                                  titleText,
                                  key: collapsed ? null : titleKey,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: cleanTitleStyle(context)
                                      ?.copyWith(fontSize: 42),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (selecting) ...[
                        SliverAppBar(
                          pinned: true,
                          automaticallyImplyLeading: false,
                          toolbarHeight: 60,
                          titleSpacing: 0,
                          backgroundColor: OrbitColors.settingsBackground,
                          surfaceTintColor: Colors.transparent,
                          scrolledUnderElevation: 0,
                          leading: IconButton(
                            key: const ValueKey('selection-close'),
                            tooltip: l10n.actionCloseSelection,
                            icon: OrbitIcon(
                              OrbitGlyph.close,
                              size: 24,
                              color: OrbitColors.textPrimary,
                            ),
                            onPressed: _clearSelection,
                          ),
                          title: ValueListenableBuilder<bool>(
                            valueListenable: _collapsed,
                            builder: (context, collapsed, _) {
                              if (!collapsed) return const SizedBox.shrink();
                              return Semantics(
                                header: true,
                                child: Text(
                                  titleText,
                                  key: titleKey,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: orbitTabularStyle(
                                    cleanTitleStyle(context),
                                  ),
                                ),
                              );
                            },
                          ),
                          actions: [
                            TextButton(
                              key: const ValueKey('selection-select-all'),
                              onPressed: rows.isEmpty
                                  ? null
                                  : () => _toggleSelectAll(rows),
                              child: Text(
                                _allSelected(rows)
                                    ? l10n.actionClearAll
                                    : l10n.actionSelectAll,
                                style: TextStyle(
                                  color: OrbitColors.accent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        SliverAppBar(
                          pinned: true,
                          automaticallyImplyLeading: false,
                          toolbarHeight: 60,
                          titleSpacing: 0,
                          backgroundColor: OrbitColors.settingsBackground,
                          surfaceTintColor: Colors.transparent,
                          scrolledUnderElevation: 0,
                          leading: IconButton(
                            key: const ValueKey('recent-back-home'),
                            tooltip: l10n.actionBack,
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              ref.read(selectedTabProvider.notifier).state = 0;
                            },
                            icon: OrbitIcon(
                              OrbitGlyph.chevronLeft,
                              size: 24,
                              color: OrbitColors.textPrimary,
                            ),
                          ),
                          title: ValueListenableBuilder<bool>(
                            valueListenable: _collapsed,
                            builder: (context, collapsed, _) {
                              if (!collapsed) return const SizedBox.shrink();
                              return Semantics(
                                header: true,
                                child: Text(
                                  titleText,
                                  key: titleKey,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: cleanTitleStyle(context),
                                ),
                              );
                            },
                          ),
                          actions: [
                            _trailingActions(
                              showViewToggle: rows.isNotEmpty,
                            ),
                          ],
                        ),
                      ],
                      ..._body(
                        context,
                        files,
                        rows,
                        groups,
                        sizes,
                        loadThumbnail,
                        selecting,
                        constraints.maxWidth,
                      ),
                      const SliverToBoxAdapter(
                        child: SizedBox(height: 112),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _trailingActions({required bool showViewToggle}) {
    final l10n = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showViewToggle)
          IconButton(
            key: const ValueKey('recent-view-toggle'),
            icon: OrbitIcon(
              _grid ? OrbitGlyph.list : OrbitGlyph.library,
              size: 22,
              color: OrbitColors.textPrimary,
            ),
            tooltip: _grid
                ? l10n.libraryShowListTooltip
                : l10n.libraryShowGridTooltip,
            onPressed: () => setState(() => _grid = !_grid),
          ),
        const _RecentTransfersButton(),
      ],
    );
  }

  Widget _selectionBar(BuildContext context) {
    final l10n = context.l10n;
    return FileSelectionBar(
      busyKey: _selectionBusyKey,
      actions: [
        SelectionAction(
          key: const ValueKey('recent-batch-delete'),
          icon: Icons.delete_outline_rounded,
          glyph: OrbitGlyph.trash,
          label: l10n.actionDelete,
          danger: true,
          onTap: _batchDelete,
        ),
        SelectionAction(
          key: const ValueKey('recent-batch-share'),
          icon: Icons.ios_share_rounded,
          glyph: OrbitGlyph.share,
          label: l10n.actionShare,
          onTap: _batchShare,
        ),
        SelectionAction(
          key: const ValueKey('recent-batch-favorite'),
          icon: Icons.star_border_rounded,
          glyph: OrbitGlyph.star,
          label: l10n.actionFavorite,
          onTap: _batchFavorite,
        ),
        SelectionAction(
          key: const ValueKey('recent-batch-hide'),
          icon: Icons.archive_outlined,
          glyph: OrbitGlyph.archive,
          label: l10n.actionHide,
          onTap: _batchHide,
        ),
      ],
    );
  }

  List<Widget> _body(
    BuildContext context,
    AsyncValue<List<NodeRow>> files,
    List<NodeRow> rows,
    List<RecentGroup> groups,
    Map<String, int> sizes,
    ThumbnailLoader loadThumbnail,
    bool selecting,
    double width,
  ) {
    final l10n = context.l10n;
    if (files.hasError) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: CleanEmptyCard(
            key: const ValueKey('recent-error'),
            glyph: OrbitGlyph.alert,
            iconColor: OrbitColors.danger,
            title: l10n.recentLoadFailed,
            body: l10n.recentLoadFailed,
            primaryLabel: l10n.actionTryAgain,
            onPrimary: () => ref.invalidate(recentFilesProvider),
          ),
        ),
      ];
    }
    if (files.valueOrNull == null) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: OrbitLoadingBlock()),
        ),
      ];
    }
    if (rows.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: CleanEmptyCard(
            key: const ValueKey('recent-empty'),
            glyph: OrbitGlyph.recent,
            title: l10n.recentEmptyTitle,
            body: l10n.recentEmptyBody,
            primaryLabel: widget.onBrowseLibrary == null
                ? null
                : l10n.recentBrowseLibrary,
            onPrimary: widget.onBrowseLibrary,
          ),
        ),
      ];
    }
    final gallery = <GalleryEntry>[
      for (final row in rows)
        if (row.kind == NodeKind.fileNode.index &&
            matchesFileFilter(row.name, FileFilter.images))
          GalleryEntry(nodeId: row.id, name: row.name),
    ];
    final galleryIndex = <String, int>{
      for (var i = 0; i < gallery.length; i++) gallery[i].nodeId: i,
    };
    return _grid
        ? _gridSlivers(
            context,
            groups,
            sizes,
            loadThumbnail,
            gallery,
            galleryIndex,
            selecting,
            width,
          )
        : _listSlivers(
            context,
            groups,
            sizes,
            loadThumbnail,
            gallery,
            galleryIndex,
            selecting,
          );
  }

  Widget _header(BuildContext context, RecentGroup group) {
    return buildTimelineDateHeader(
      headerKey: _headerKeyFor(group.title),
      label: group.title,
      textKey: ValueKey('recent-group-${group.title}'),
      allSelected: group.rows.every((row) => _selected.contains(row.id)),
      selecting: _selected.isNotEmpty,
      onToggle: () => _toggleSection(group.rows),
      extent: timelineDateHeaderExtent(context),
    );
  }

  Widget _gridSliver(
    BuildContext context,
    RecentGroup group,
    int columns,
    double tileSize,
    double spacing,
    Map<String, int> sizes,
    ThumbnailLoader loadThumbnail,
    List<GalleryEntry> gallery,
    Map<String, int> galleryIndex,
    bool selecting,
  ) {
    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: spacing,
        crossAxisSpacing: spacing,
        childAspectRatio: 1,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final row = group.rows[index];
          return CleanPhotoTile(
            key: ValueKey('recent-file-${row.id}'),
            nodeId: row.id,
            name: row.name,
            bytes: sizes[row.id],
            tileSize: tileSize,
            isVideo: matchesFileFilter(row.name, FileFilter.videos),
            loadThumbnail: loadThumbnail,
            heroTag: 'recent-${row.id}',
            selecting: selecting,
            selected: _selected.contains(row.id),
            onTap: () => _onRowTap(row, gallery, galleryIndex, selecting),
            onLongPress: () => _toggleSelected(row.id),
          );
        },
        childCount: group.rows.length,
      ),
    );
  }

  List<Widget> _gridSlivers(
    BuildContext context,
    List<RecentGroup> groups,
    Map<String, int> sizes,
    ThumbnailLoader loadThumbnail,
    List<GalleryEntry> gallery,
    Map<String, int> galleryIndex,
    bool selecting,
    double width,
  ) {
    final columns = width >= 900
        ? 6
        : width >= 640
            ? 5
            : width >= 340
                ? 4
                : 3;
    const spacing = 1.0;
    final tileSize = (width - (columns - 1) * spacing) / columns;
    return [
      for (final group in groups) ...[
        _header(context, group),
        _gridSliver(
          context,
          group,
          columns,
          tileSize,
          spacing,
          sizes,
          loadThumbnail,
          gallery,
          galleryIndex,
          selecting,
        ),
      ],
    ];
  }

  List<Widget> _listSlivers(
    BuildContext context,
    List<RecentGroup> groups,
    Map<String, int> sizes,
    ThumbnailLoader loadThumbnail,
    List<GalleryEntry> gallery,
    Map<String, int> galleryIndex,
    bool selecting,
  ) {
    return [
      for (final group in groups) ...[
        _header(context, group),
        CleanSliverList(
          padding: const EdgeInsets.fromLTRB(
            OrbitSpacing.page,
            0,
            OrbitSpacing.page,
            OrbitSpacing.three,
          ),
          dividerIndent: 74,
          itemCount: group.rows.length,
          itemBuilder: (context, index) {
            final row = group.rows[index];
            return _row(
              context,
              row,
              sizes[row.id],
              loadThumbnail,
              gallery,
              galleryIndex,
              selecting,
            );
          },
        ),
      ],
    ];
  }

  Widget _row(
    BuildContext context,
    NodeRow row,
    int? size,
    ThumbnailLoader loadThumbnail,
    List<GalleryEntry> gallery,
    Map<String, int> galleryIndex,
    bool selecting,
  ) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final folder = row.kind == NodeKind.folder.index;
    final selected = _selected.contains(row.id);
    final busy = _busyNodeId == row.id;
    Widget tile = folder
        ? TypeTile(name: row.name, folder: true, size: 44)
        : ThumbnailImage(
            nodeId: row.id,
            name: row.name,
            size: 44,
            borderRadius: OrbitRadii.small,
            loadThumbnail: loadThumbnail,
          );
    if (selecting) {
      tile = Stack(
        clipBehavior: Clip.none,
        children: [
          tile,
          Positioned(
            right: -5,
            bottom: -5,
            child: TimelineSelectionCheck(
              key: ValueKey('recent-check-${row.id}'),
              selected: selected,
            ),
          ),
        ],
      );
    }
    final time = timelineTimeLabel(row.updatedPhysical, l10n);
    final meta =
        !folder && size != null ? '${formatBytes(size)} · $time' : time;
    return Semantics(
      key: ValueKey('recent-file-${row.id}'),
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          color: selected ? OrbitColors.accentSoft : Colors.transparent,
          child: InkWell(
            onTap: () => _onRowTap(row, gallery, galleryIndex, selecting),
            onLongPress: () => _toggleSelected(row.id),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CleanMetrics.rowMinHeight + 2,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CleanMetrics.rowHorizontalPadding - 2,
                  10,
                  OrbitSpacing.two,
                  10,
                ),
                child: Row(
                  children: [
                    tile,
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: OrbitColors.textPrimary,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 2),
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
                        ],
                      ),
                    ),
                    if (!selecting)
                      IconButton(
                        key: ValueKey('recent-menu-${row.id}'),
                        tooltip: l10n.libraryMoreActionsTooltip(row.name),
                        onPressed: busy ? null : () => _openMenu(row),
                        icon: busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : OrbitIcon(
                                OrbitGlyph.more,
                                size: 19,
                                color: OrbitColors.textSecondary,
                              ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentTransfersButton extends ConsumerWidget {
  const _RecentTransfersButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final active = ref.watch(
      transferJobsProvider.select((async) {
        final jobs = async.valueOrNull;
        if (jobs == null) return 0;
        var count = 0;
        for (final row in jobs) {
          if (row.state == JobState.active.index ||
              row.state == JobState.queued.index ||
              row.state == JobState.paused.index ||
              row.state == JobState.failed.index) {
            count++;
          }
        }
        return count;
      }),
    );
    return Semantics(
      label: l10n.transfersTitle,
      button: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton(
            key: const ValueKey('open-transfers'),
            tooltip: l10n.transfersTitle,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(transfersOpenProvider.notifier).state = true;
            },
            icon: OrbitIcon(
              OrbitGlyph.swapVert,
              size: 22,
              color: OrbitColors.textPrimary,
            ),
          ),
          if (active > 0)
            Positioned(
              top: 0,
              right: 0,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(transfersOpenProvider.notifier).state = true;
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: OrbitColors.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    active > 99 ? '99+' : '$active',
                    style: TextStyle(
                      color: OrbitColors.onAccent,
                      fontSize: 11,
                      height: 1,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
