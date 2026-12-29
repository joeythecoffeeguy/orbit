import 'dart:async';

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
import 'library_file_actions.dart' show vaultLocationFor;
import 'recent_screen.dart';
import 'search_history_store.dart';

enum _DateFilter { any, today, week }

enum _SizeFilter { any, small, large }

const int _searchLimit = 200;
const int _largeFileBytes = 1024 * 1024;

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({
    super.key,
    this.scopeFolderId,
    this.scopeName,
  });

  /// When set, the "This folder" scope limits results to this folder subtree.
  final String? scopeFolderId;
  final String? scopeName;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  late final AnimationController _debounce;
  var _focused = false;
  var _results = const <NodeRow>[];
  var _nodesById = const <String, NodeRow>{};
  var _sizes = const <String, int>{};
  var _truncated = false;
  var _query = '';
  var _answered = true;
  var _failed = false;
  var _request = 0;
  var _pendingRequest = 0;
  var _recentQueries = <String>[];
  var _clearingRecent = false;
  var _lastUsedAt = 0;
  var _folderScoped = false;
  var _filtersOpen = true;
  var _filter = FileFilter.all;
  var _dateFilter = _DateFilter.any;
  var _sizeFilter = _SizeFilter.any;
  final Set<String> _selected = <String>{};
  Key? _selectionBusyKey;
  var _selectionActionInFlight = false;
  var _actionMenuInFlight = false;
  String? _busyNodeId;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    _debounce = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    )..addStatusListener(_onDebounceStatus);
    _loadRecent();
  }

  @override
  void dispose() {
    _debounce.removeStatusListener(_onDebounceStatus);
    _debounce.dispose();
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    try {
      final queries = await SearchHistoryStore(
        ref.read(databaseProvider),
      ).recentQueries(limit: 5);
      if (!mounted) return;
      setState(() {
        _recentQueries = queries;
      });
    } on Object {
      // Keep whatever recent list is already in memory.
    }
  }

  void _rememberQuery(String value) {
    final query = value.trim();
    if (query.isEmpty) return;
    final updated = <String>[
      query,
      ..._recentQueries.where((item) => item != query),
    ];
    if (updated.length > 5) {
      updated.removeRange(5, updated.length);
    }
    setState(() => _recentQueries = updated);
    final now = DateTime.now().millisecondsSinceEpoch;
    _lastUsedAt = now > _lastUsedAt ? now : _lastUsedAt + 1;
    unawaited(
      SearchHistoryStore(ref.read(databaseProvider)).add(
        query,
        usedAt: _lastUsedAt,
      ),
    );
  }

  Future<void> _clearRecent() async {
    if (_clearingRecent) return;
    setState(() => _clearingRecent = true);
    try {
      await SearchHistoryStore(ref.read(databaseProvider)).clear();
    } on Object {
      // Clearing the visible list is enough for this session.
    }
    if (!mounted) return;
    setState(() {
      _recentQueries = <String>[];
      _clearingRecent = false;
    });
  }

  void _useQuery(String query) {
    HapticFeedback.selectionClick();
    _controller.text = query;
    _controller.selection = TextSelection.collapsed(offset: query.length);
    _onChanged(query);
  }

  void _onFocusChanged() {
    if (_focused == _focusNode.hasFocus) return;
    setState(() => _focused = _focusNode.hasFocus);
  }

  void _onChanged(String value) {
    final query = value.trim();
    final request = ++_request;
    _pendingRequest = request;
    _debounce.stop();
    setState(() {
      _query = query;
      _results = const [];
      _nodesById = const {};
      _sizes = const {};
      _truncated = false;
      _answered = query.isEmpty;
      _failed = false;
    });
    if (query.isEmpty) {
      _debounce.value = 0;
      return;
    }
    _debounce.forward(from: 0);
  }

  void _onDebounceStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_query.isEmpty) return;
    final request = _pendingRequest;
    if (request != _request) return;
    _search(_query, request);
  }

  void _submit(String value) {
    _rememberQuery(value);
    HapticFeedback.selectionClick();
    if (_query.isEmpty) return;
    _debounce.stop();
    final request = ++_request;
    _pendingRequest = request;
    setState(() {
      _answered = false;
      _failed = false;
    });
    _search(_query, request);
  }

  Future<void> _search(String query, int request) async {
    try {
      final db = ref.read(databaseProvider);
      final rows = await db.searchByTextOrTags(query, limit: _searchLimit);
      final nodesById = await db.ancestorNodesFor(
        rows.map((row) => row.parentId),
      );
      final ids = [
        for (final row in rows)
          if (row.kind == NodeKind.fileNode.index) row.id,
      ];
      final sizes = ids.isEmpty
          ? const <String, int>{}
          : await db.watchLatestSizesOf(ids).first;
      if (!mounted || request != _request) return;
      final rowIds = {for (final row in rows) row.id};
      setState(() {
        _results = rows;
        _nodesById = nodesById;
        _sizes = sizes;
        _truncated = rows.length >= _searchLimit;
        _answered = true;
        _failed = false;
        _selected.removeWhere((id) => !rowIds.contains(id));
      });
    } on Object {
      if (!mounted || request != _request) return;
      setState(() {
        _failed = true;
        _answered = true;
      });
    }
  }

  Future<void> _reloadResults() async {
    final query = _query;
    if (query.isEmpty) return;
    final request = ++_request;
    _pendingRequest = request;
    await _search(query, request);
  }

  List<NodeRow> _filteredResults(Set<String> hidden) {
    final scopeId = _folderScoped ? widget.scopeFolderId : null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [
      for (final row in _results)
        if (!hidden.contains(row.id) &&
            _matchesScope(row, scopeId) &&
            _matchesType(row) &&
            _matchesDate(row, today) &&
            _matchesSize(row))
          row,
    ];
  }

  void _pruneSelectedForHidden(Set<String> hidden) {
    if (_selected.isEmpty) return;
    final visibleIds = {
      for (final row in _filteredResults(hidden)) row.id,
    };
    if (_selected.any((id) => !visibleIds.contains(id))) {
      setState(() => _selected.removeWhere((id) => !visibleIds.contains(id)));
    }
  }

  void _updateFilter(VoidCallback change) {
    setState(() {
      change();
      if (_selected.isNotEmpty) {
        final hidden =
            ref.read(nodeHiddenIdsProvider).valueOrNull ?? const <String>{};
        final visibleIds = {
          for (final row in _filteredResults(hidden)) row.id,
        };
        _selected.removeWhere((id) => !visibleIds.contains(id));
      }
    });
  }

  List<NodeRow> _currentVisible() {
    final hidden =
        ref.read(nodeHiddenIdsProvider).valueOrNull ?? const <String>{};
    return _filteredResults(hidden);
  }

  bool _matchesScope(NodeRow row, String? folderId) {
    if (folderId == null) return true;
    var parentId = row.parentId;
    final seen = <String>{};
    while (parentId != null && seen.add(parentId)) {
      if (parentId == folderId) return true;
      parentId = _nodesById[parentId]?.parentId;
    }
    return false;
  }

  bool _matchesType(NodeRow row) {
    if (_filter == FileFilter.all) return true;
    if (row.kind == NodeKind.folder.index) return false;
    return matchesFileFilter(row.name, _filter);
  }

  bool _matchesDate(NodeRow row, DateTime today) {
    if (_dateFilter == _DateFilter.any) return true;
    final time = DateTime.fromMillisecondsSinceEpoch(row.updatedPhysical);
    final day = DateTime(time.year, time.month, time.day);
    final days = today.difference(day).inDays;
    return switch (_dateFilter) {
      _DateFilter.any => true,
      _DateFilter.today => days == 0,
      _DateFilter.week => days >= 0 && days <= 6,
    };
  }

  bool _matchesSize(NodeRow row) {
    if (_sizeFilter == _SizeFilter.any) return true;
    if (row.kind == NodeKind.folder.index) return false;
    final size = _sizes[row.id];
    if (size == null) return false;
    return switch (_sizeFilter) {
      _SizeFilter.any => true,
      _SizeFilter.small => size < _largeFileBytes,
      _SizeFilter.large => size >= _largeFileBytes,
    };
  }

  void _toggleSelected(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  void _toggleSelectAll() {
    final visible = _currentVisible();
    final ids = [for (final row in visible) row.id];
    final allSelected =
        ids.isNotEmpty && ids.every((id) => _selected.contains(id));
    HapticFeedback.selectionClick();
    setState(() {
      if (allSelected) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(ids);
      }
    });
  }

  List<NodeRow> _selectedRows() {
    final visible = _currentVisible();
    return [
      for (final row in visible)
        if (_selected.contains(row.id)) row,
    ];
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
    const key = ValueKey('search-batch-delete');
    try {
      final ok = await deleteNodeRows(
        context,
        ref,
        rows,
        onChanged: _reloadResults,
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
    const key = ValueKey('search-batch-share');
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
    const key = ValueKey('search-batch-favorite');
    setState(() => _selectionBusyKey = key);
    try {
      final ok = await toggleFavoriteNodeRows(context, ref, rows);
      if (ok && mounted) setState(_selected.clear);
    } finally {
      _selectionActionInFlight = false;
      if (mounted) setState(() => _selectionBusyKey = null);
    }
  }

  Future<void> _batchHide() async {
    if (_selectionActionInFlight || _selectionBusyKey != null) return;
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    _selectionActionInFlight = true;
    const key = ValueKey('search-batch-hide');
    setState(() => _selectionBusyKey = key);
    try {
      final ok = await hideNodeRows(
        context,
        ref,
        rows,
        onChanged: _reloadResults,
      );
      if (ok && mounted) setState(_selected.clear);
    } finally {
      _selectionActionInFlight = false;
      if (mounted) setState(() => _selectionBusyKey = null);
    }
  }

  Future<void> _openMenu(NodeRow row) async {
    if (_actionMenuInFlight) return;
    _actionMenuInFlight = true;
    final location = vaultLocationFor(row.parentId, _nodesById, context.l10n);
    final size = row.kind == NodeKind.fileNode.index ? _sizes[row.id] : null;
    try {
      await showNodeActions(
        context,
        ref,
        row: row,
        location: location,
        size: size,
        loadThumbnail: ref.read(vaultServiceProvider).thumbnailEntryFor,
        onChanged: _reloadResults,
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

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    ref.listen<AsyncValue<Set<String>>>(
      nodeHiddenIdsProvider,
      (_, next) =>
          _pruneSelectedForHidden(next.valueOrNull ?? const <String>{}),
    );
    final loadThumbnail = ref.read(vaultServiceProvider).thumbnailEntryFor;
    final hidden =
        ref.watch(nodeHiddenIdsProvider).valueOrNull ?? const <String>{};
    final visible = _filteredResults(hidden);
    final selecting = _selected.isNotEmpty;
    final allSelected = selecting &&
        visible.isNotEmpty &&
        visible.every((row) => _selected.contains(row.id));
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selected.isNotEmpty) {
          setState(_selected.clear);
        }
      },
      child: ColoredBox(
        color: OrbitColors.settingsBackground,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          bottomNavigationBar: selecting ? _selectionBar(context) : null,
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
                        10,
                      ),
                      child: selecting
                          ? ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: CleanMetrics.headerHeight,
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: CleanCircleButton(
                                      key: const ValueKey('selection-close'),
                                      glyph: OrbitGlyph.close,
                                      tooltip: l10n.actionCloseSelection,
                                      onPressed: () =>
                                          setState(_selected.clear),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 92,
                                    ),
                                    child: Semantics(
                                      header: true,
                                      child: Text(
                                        l10n.selectionCount(_selected.length),
                                        key: const ValueKey(
                                          'search-selection-count',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: orbitTabularStyle(
                                          cleanTitleStyle(context),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      key: const ValueKey(
                                        'selection-select-all',
                                      ),
                                      onPressed: visible.isEmpty
                                          ? null
                                          : _toggleSelectAll,
                                      child: Text(
                                        allSelected
                                            ? l10n.actionClearAll
                                            : l10n.actionSelectAll,
                                        style: TextStyle(
                                          color: OrbitColors.accent,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Align(
                              alignment: Alignment.centerLeft,
                              child: IconButton(
                                tooltip: l10n.actionBack,
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                                icon: OrbitIcon(
                                  OrbitGlyph.chevronLeft,
                                  size: 26,
                                  color: OrbitColors.textPrimary,
                                ),
                              ),
                            ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: inset),
                        child:
                            _body(context, visible, loadThumbnail, selecting),
                      ),
                    ),
                    if (!selecting)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          OrbitSpacing.page + inset,
                          8,
                          OrbitSpacing.page + inset,
                          12,
                        ),
                        child: CleanSearchField(
                          fieldKey: const ValueKey('search-field'),
                          clearKey: const ValueKey('search-clear'),
                          controller: _controller,
                          focusNode: _focusNode,
                          autofocus: true,
                          hintText: l10n.searchHint,
                          hasQuery: _query.isNotEmpty,
                          focused: _focused,
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              OrbitColors.accent.withOpacity(0.38),
                              OrbitColors.accentSoft,
                            ],
                          ),
                          onChanged: _onChanged,
                          onSubmitted: _submit,
                          clearTooltip: l10n.searchClearTooltip,
                          onClear: () {
                            _controller.clear();
                            _onChanged('');
                          },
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

  Widget _selectionBar(BuildContext context) {
    final l10n = context.l10n;
    final busy = _selectionBusyKey != null;
    Widget actionButton(
      Key key,
      OrbitGlyph glyph,
      String label,
      VoidCallback onPressed,
    ) {
      final isBusy = _selectionBusyKey == key;
      return TextButton.icon(
        key: key,
        onPressed: busy ? null : onPressed,
        icon: isBusy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : OrbitIcon(glyph, size: 19),
        label: Text(label),
      );
    }

    return Container(
      key: const ValueKey('selection-bar'),
      decoration: BoxDecoration(
        color: OrbitColors.settingsCard,
        border: Border(top: BorderSide(color: OrbitColors.settingsCardBorder)),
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
              actionButton(
                const ValueKey('search-batch-delete'),
                OrbitGlyph.trash,
                l10n.actionDelete,
                _batchDelete,
              ),
              actionButton(
                const ValueKey('search-batch-share'),
                OrbitGlyph.share,
                l10n.actionShare,
                _batchShare,
              ),
              actionButton(
                const ValueKey('search-batch-favorite'),
                OrbitGlyph.star,
                l10n.actionFavorite,
                _batchFavorite,
              ),
              actionButton(
                const ValueKey('search-batch-hide'),
                OrbitGlyph.archive,
                l10n.actionHide,
                _batchHide,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    List<NodeRow> filtered,
    ThumbnailLoader loadThumbnail,
    bool selecting,
  ) {
    final l10n = context.l10n;
    if (_query.isEmpty) {
      final theme = Theme.of(context);
      return ListView(
        padding: const EdgeInsets.only(bottom: OrbitSpacing.four),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              OrbitSpacing.page,
              16,
              OrbitSpacing.page,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.searchSuggestionsTitle,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: OrbitColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    if (_recentQueries.isNotEmpty)
                      TextButton(
                        key: const ValueKey('search-recent-clear'),
                        onPressed: _clearingRecent ? null : _clearRecent,
                        child: _clearingRecent
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(l10n.actionClear),
                      ),
                  ],
                ),
                if (_recentQueries.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final query in _recentQueries) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(OrbitRadii.full),
                        onTap: () => _useQuery(query),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Container(
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: OrbitColors.settingsSubtleButton,
                              borderRadius:
                                  BorderRadius.circular(OrbitRadii.full),
                              border: Border.all(
                                color: OrbitColors.settingsCardBorder,
                              ),
                            ),
                            child: Text(
                              query,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 15,
                                color: OrbitColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ],
            ),
          ),
          _filtersSection(context),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              OrbitSpacing.page,
              OrbitSpacing.five,
              OrbitSpacing.page,
              OrbitSpacing.four,
            ),
            child: CleanEmptyCard(
              key: const ValueKey('search-empty'),
              glyph: OrbitGlyph.search,
              title: l10n.searchEmptyTitle,
              body: l10n.searchEmptyBody,
            ),
          ),
        ],
      );
    }
    if (_failed) {
      return Column(
        children: [
          Expanded(
            child: CleanEmptyCard(
              glyph: OrbitGlyph.searchOff,
              title: l10n.searchFailedTitle,
              body: l10n.searchFailedBody,
              primaryLabel: l10n.actionTryAgain,
              onPrimary: _reloadResults,
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        _filtersSection(context),
        if (_answered && _results.isNotEmpty)
          _resultInfo(context, filtered.length),
        Expanded(
          child: !_answered
              ? const Center(
                  child: OrbitLoadingBlock(key: ValueKey('search-loading')),
                )
              : filtered.isEmpty
                  ? CleanEmptyCard(
                      glyph: OrbitGlyph.searchOff,
                      title: l10n.searchNoMatchesTitle,
                      body: l10n.searchNoMatchesBody,
                    )
                  : CustomScrollView(
                      key: const ValueKey('search-content'),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        CleanSliverList(
                          padding: const EdgeInsets.fromLTRB(
                            OrbitSpacing.page,
                            OrbitSpacing.two,
                            OrbitSpacing.page,
                            OrbitSpacing.six,
                          ),
                          dividerIndent: 74,
                          itemCount: filtered.length,
                          itemBuilder: (context, index) => _row(
                            context,
                            filtered[index],
                            loadThumbnail,
                            selecting,
                            filtered,
                          ),
                        ),
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _cleanChoiceChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    return ChoiceChip(
      key: key,
      label: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? OrbitColors.accent : OrbitColors.textSecondary,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      backgroundColor: OrbitColors.settingsCard,
      selectedColor: OrbitColors.accentSoft,
      side: BorderSide(
        color: selected
            ? OrbitColors.accent.withOpacity(OrbitColors.isDark ? 0.34 : 0.28)
            : OrbitColors.settingsCardBorder,
      ),
      shape: const StadiumBorder(),
      onSelected: (_) => onSelected(),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _filtersSection(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        OrbitSpacing.page,
        18,
        OrbitSpacing.page,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _filtersOpen,
            child: InkWell(
              borderRadius: BorderRadius.circular(OrbitRadii.full),
              onTap: () => setState(() => _filtersOpen = !_filtersOpen),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.searchFiltersTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: OrbitColors.textPrimary,
                          ),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _filtersOpen ? 0 : 0.5,
                        duration:
                            OrbitMotion.duration(context, OrbitMotion.fast),
                        child: OrbitIcon(
                          OrbitGlyph.chevronDown,
                          size: 20,
                          color: OrbitColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_filtersOpen) ...[
            if (widget.scopeFolderId != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.searchThisFolder,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: 15,
                              color: OrbitColors.textPrimary,
                            ),
                          ),
                          if (widget.scopeName != null &&
                              widget.scopeName!.isNotEmpty)
                            Text(
                              widget.scopeName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: OrbitColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Switch(
                      key: const ValueKey('search-scope-folder'),
                      value: _folderScoped,
                      onChanged: (value) =>
                          _updateFilter(() => _folderScoped = value),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            _filterBar(context),
          ],
        ],
      ),
    );
  }

  Widget _filterBar(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: OrbitSpacing.one,
            runSpacing: 2,
            children: [
              for (final filter in FileFilter.values)
                _cleanChoiceChip(
                  key: ValueKey('search-filter-${filter.name}'),
                  label: localizedFilterLabel(filter, l10n),
                  selected: _filter == filter,
                  onSelected: () => _updateFilter(() => _filter = filter),
                ),
            ],
          ),
          Wrap(
            spacing: OrbitSpacing.one,
            runSpacing: 2,
            children: [
              for (final date in _DateFilter.values)
                _cleanChoiceChip(
                  key: ValueKey('search-date-${date.name}'),
                  label: _dateFilterLabel(date, l10n),
                  selected: _dateFilter == date,
                  onSelected: () => _updateFilter(() => _dateFilter = date),
                ),
              for (final size in _SizeFilter.values)
                _cleanChoiceChip(
                  key: ValueKey('search-size-${size.name}'),
                  label: _sizeFilterLabel(size, l10n),
                  selected: _sizeFilter == size,
                  onSelected: () => _updateFilter(() => _sizeFilter = size),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _dateFilterLabel(_DateFilter filter, AppLocalizations l10n) =>
      switch (filter) {
        _DateFilter.any => l10n.searchDateAny,
        _DateFilter.today => l10n.categoryToday,
        _DateFilter.week => l10n.searchDateWeek,
      };

  String _sizeFilterLabel(_SizeFilter filter, AppLocalizations l10n) =>
      switch (filter) {
        _SizeFilter.any => l10n.searchSizeAny,
        _SizeFilter.small => l10n.searchSizeSmall,
        _SizeFilter.large => l10n.searchSizeLarge,
      };

  Widget _resultInfo(BuildContext context, int count) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        OrbitSpacing.four,
        OrbitSpacing.one,
        OrbitSpacing.four,
        OrbitSpacing.one,
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: OrbitSpacing.two,
        runSpacing: OrbitSpacing.one,
        children: [
          Text(
            l10n.searchResultsCount(count),
            key: const ValueKey('search-count'),
            style: orbitTabularStyle(
              theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_truncated)
            Text(
              l10n.searchFirstResultsHint,
              key: const ValueKey('search-limit-hint'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: OrbitColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    NodeRow row,
    ThumbnailLoader loadThumbnail,
    bool selecting,
    List<NodeRow> visible,
  ) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final folder = row.kind == NodeKind.folder.index;
    final selected = _selected.contains(row.id);
    final location = vaultLocationFor(row.parentId, _nodesById, l10n);
    final busy = _busyNodeId == row.id;
    final size = folder ? null : _sizes[row.id];
    final meta = folder
        ? relativeDate(row.updatedPhysical, l10n: l10n)
        : '${size == null ? '—' : formatBytes(size)} · '
            '${relativeDate(row.updatedPhysical, l10n: l10n)}';
    Widget tile = folder
        ? TypeTile(name: row.name, folder: true, size: 44)
        : FileTile(
            nodeId: row.id,
            name: row.name,
            size: 44,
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
              key: ValueKey('search-check-${row.id}'),
              selected: selected,
            ),
          ),
        ],
      );
    }
    return Semantics(
      key: ValueKey('search-result-${row.id}'),
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          color: selected ? OrbitColors.accentSoft : Colors.transparent,
          child: InkWell(
            onTap: () {
              if (selecting) {
                _toggleSelected(row.id);
                return;
              }
              HapticFeedback.selectionClick();
              _rememberQuery(_query);
              if (folder) {
                Navigator.of(context).pop(row);
              } else {
                _openFile(row, visible);
              }
            },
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
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: OrbitColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: OrbitSpacing.two),
                              Flexible(
                                child: Text(
                                  meta,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: orbitTabularStyle(
                                    theme.textTheme.bodySmall?.copyWith(
                                      color: OrbitColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (!selecting && folder)
                      OrbitIcon(
                        OrbitGlyph.chevronRight,
                        size: 18,
                        color: OrbitColors.textSecondary.withOpacity(0.75),
                      ),
                    if (!selecting)
                      IconButton(
                        key: ValueKey('search-menu-${row.id}'),
                        tooltip: l10n.libraryMoreActionsTooltip(row.name),
                        onPressed: busy ? null : () => _openMenu(row),
                        icon: busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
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

  void _openFile(NodeRow row, List<NodeRow> visible) {
    final images = <GalleryEntry>[
      for (final result in visible)
        if (result.kind != NodeKind.folder.index &&
            matchesFileFilter(result.name, FileFilter.images))
          GalleryEntry(nodeId: result.id, name: result.name),
    ];
    final index = images.indexWhere((entry) => entry.nodeId == row.id);
    final isImage = index >= 0;
    Navigator.of(context).push(
      OrbitPageRoute<void>(
        builder: (context) => ViewerScreen(
          nodeId: row.id,
          name: row.name,
          gallery: isImage ? images : null,
          initialIndex: isImage ? index : 0,
        ),
      ),
    );
  }
}
