import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core_models/models.dart';
import '../db/database.dart';
import '../health/health_screen.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../media/live_tv_screen.dart';
import '../media/media_providers.dart';
import '../media/media_widgets.dart';
import '../music/music_home_screen.dart';
import '../sharing/orbit_picker.dart';
import '../transfers/transfers_button.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/format.dart';
import '../ui/motion.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../vault/thumbnail_cache.dart';
import '../vault/vault_service.dart';
import '../viewer/gallery_entry.dart';
import '../viewer/viewer_screen.dart';
import 'category_screen.dart';
import 'favorites_screen.dart';
import 'hidden_items_screen.dart';
import 'library_file_actions.dart';
import 'library_sidebar.dart';
import 'library_view_store.dart';
import 'move_copy_picker.dart';
import 'recent_screen.dart' show nodeHiddenIdsProvider;
import 'rewind_screen.dart';
import 'selection_bar.dart';
import 'storage_screen.dart';
import 'tags_screen.dart';
import 'trash_screen.dart';

enum _LibraryAction {
  import,
  settings,
  newFolder,
  rewind,
  hidden,
  favorites,
  trash,
  storage,
  tags,
  health,
}

enum _SortMenuAction {
  name,
  date,
  size,
  type,
  ascending,
  descending,
  foldersFirst,
}

const _pageSize = 100;
const _prefetchRows = 20;

// About 20 list rows of scroll distance.
const _prefetchPixels = 1600;

int _compareUtf8Binary(String a, String b) {
  if (a == b) return 0;
  final aBytes = utf8.encode(a);
  final bBytes = utf8.encode(b);
  final minLen = math.min(aBytes.length, bBytes.length);
  for (var i = 0; i < minLen; i++) {
    final diff = aBytes[i] - bBytes[i];
    if (diff != 0) return diff;
  }
  return aBytes.length - bBytes.length;
}

int _compareChildRows(NodeRow a, NodeRow b) {
  final byKind = a.kind.compareTo(b.kind);
  if (byKind != 0) return byKind;
  final byName = _compareUtf8Binary(a.name, b.name);
  if (byName != 0) return byName;
  return _compareUtf8Binary(a.id, b.id);
}

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen>
    with SingleTickerProviderStateMixin {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _scrollController = ScrollController();
  late final AnimationController _folderTransition;
  late final CurvedAnimation _folderCurve;
  late final Tween<Offset> _folderOffsetTween;
  late final Animation<double> _folderOpacity;
  late final Animation<Offset> _folderOffset;
  List<NodeRow>? _cachedDisplayRows;
  List<NodeRow>? _cachedSourceRows;
  Set<String>? _cachedHiddenIds;
  bool? _cachedAtRoot;
  FileFilter? _cachedTypeFilter;
  LibrarySortField? _cachedSortField;
  bool? _cachedAscending;
  bool? _cachedFoldersFirst;
  Map<String, int>? _cachedSizes;
  StreamSubscription<List<ChildPageEntry>>? _firstPageSub;
  StreamSubscription<Set<String>>? _favoriteIdsSub;
  StreamSubscription<Set<String>>? _hiddenIdsSub;
  StreamSubscription<List<NodeRow>>? _recentNodesSub;
  List<String> _recentNodesIds = const [];
  var _staging = false;
  var _grid = false;
  var _sortField = LibrarySortField.defaultOrder;
  var _ascending = true;
  var _foldersFirst = true;
  var _typeFilter = FileFilter.all;
  List<String> _recentFolderIds = const [];
  Set<String> _favoriteIds = const {};
  Set<String> _hiddenIds = const {};
  Map<String, NodeRow> _recentNodes = const {};
  final Set<String> _selected = {};
  var _selecting = false;
  var _browsingRootFolders = false;
  var _edgeSwipeOpened = false;
  var _edgeSwipeDx = 0.0;
  var _bodySwipeOpened = false;
  var _bodySwipeDx = 0.0;
  var _drawerOpen = false;
  final Map<String, double> _scrollOffsets = {};
  double? _pendingScrollOffset;
  var _settingsLoaded = false;
  List<NodeRow> _rows = const [];
  Map<String, int> _counts = const {};
  Map<String, int> _sizes = const {};
  String? _folderParentId;
  var _started = false;
  var _firstLoading = true;
  var _firstError = false;
  var _moreLoading = false;
  var _moreError = false;
  var _hasMore = false;
  var _loadScheduled = false;
  var _folderGeneration = 0;
  var _firstPageGeneration = 0;
  var _tailRevalidationGeneration = 0;
  var _tailRevalidationInFlight = false;
  ({
    int folderGeneration,
    int firstGeneration,
    int tailGeneration,
    String? parentId,
    List<ChildPageEntry> firstPage,
    String cursor,
    int limit,
    int expectedRowCount,
  })? _pendingTailRevalidation;
  var _summaryFailed = false;
  var _summaryInFlight = false;
  var _summaryPending = false;
  Set<String> _firstPageIds = const {};
  LibrarySummary? _summary;
  final Set<String> _movingIds = {};
  final Set<String> _openingActionIds = {};
  Key? _selectionBusyKey;
  late final ThumbnailLoader _loadThumbnail;

  ScaffoldMessengerState get _messenger => _messengerKey.currentState!;

  void _toast(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    double bottomOffset = 0,
  }) {
    if (!mounted) return;
    OrbitToast.showOn(
      _messengerKey.currentState,
      message,
      actionLabel: actionLabel,
      onAction: onAction,
      bottomOffset: bottomOffset,
    );
  }

  @override
  void initState() {
    super.initState();
    ref.listenManual<int>(libraryDrawerRequestProvider, (_, __) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_openLibraryDrawer());
      });
    });
    _loadThumbnail = ref.read(vaultServiceProvider).thumbnailEntryFor;
    _folderTransition = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: 1.0,
    );
    _folderCurve = CurvedAnimation(
      parent: _folderTransition,
      curve: orbitSamsungCurve,
    );
    _folderOffsetTween = Tween<Offset>(
      begin: const Offset(0.14, 0),
      end: Offset.zero,
    );
    _folderOpacity = _folderCurve.drive(Tween<double>(begin: 0.15, end: 1.0));
    _folderOffset = _folderCurve.drive(_folderOffsetTween);
    _scrollController.addListener(_onScroll);
    final db = ref.read(databaseProvider);
    _favoriteIdsSub = db.watchFavoriteIds().listen((ids) {
      if (mounted) setState(() => _favoriteIds = ids);
    });
    _hiddenIdsSub = db.watchHiddenIds().listen((ids) {
      if (!mounted) return;
      setState(() {
        _hiddenIds = ids;
        _selected.removeWhere(ids.contains);
      });
    });
    final path = ref.read(libraryPathProvider);
    _startFolder(path.isEmpty ? null : path.last.id, notify: false);
    unawaited(_restoreSettings());
  }

  @override
  void dispose() {
    _firstPageSub?.cancel();
    _favoriteIdsSub?.cancel();
    _hiddenIdsSub?.cancel();
    _recentNodesSub?.cancel();
    _folderCurve.dispose();
    _folderTransition.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _restoreSettings() async {
    final db = ref.read(databaseProvider);
    final store = LibraryViewStore(db);
    final settings = await store.load();
    final folderPath = await liveFolderPath(db, settings.folderId);
    if (!mounted) return;
    setState(() {
      _grid = settings.grid;
      _sortField = settings.sortField;
      _ascending = settings.ascending;
      _foldersFirst = settings.foldersFirst;
      _typeFilter = settings.typeFilter;
      _recentFolderIds = [...settings.recentFolderIds];
      _settingsLoaded = true;
    });
    _resubscribeRecentNodes();
    if (folderPath.isNotEmpty) {
      ref.read(libraryViewProvider.notifier).state = settings;
      ref.read(libraryPathProvider.notifier).state = [
        for (final entry in folderPath)
          FolderCrumb(id: entry.id, name: entry.name),
      ];
    } else {
      if (settings.folderId != null) {
        _persistSettings();
      } else {
        ref.read(libraryViewProvider.notifier).state = settings;
      }
    }
  }

  void _persistSettings() {
    if (!_settingsLoaded) return;
    final settings = LibraryViewSettings(
      folderId: _folderParentId,
      grid: _grid,
      sortField: _sortField,
      ascending: _ascending,
      foldersFirst: _foldersFirst,
      typeFilter: _typeFilter,
      recentFolderIds: List.unmodifiable(_recentFolderIds),
    );
    ref.read(libraryViewProvider.notifier).state = settings;
    unawaited(
      LibraryViewStore(ref.read(databaseProvider)).save(settings),
    );
  }

  String _folderKey(String? id) => id ?? '';

  List<FolderPathEntry> _recentFolders() {
    final result = <FolderPathEntry>[];
    for (final id in _recentFolderIds) {
      final node = _recentNodes[id];
      if (node == null ||
          node.deletedPhysical != null ||
          node.kind != NodeKind.folder.index) {
        continue;
      }
      result.add(FolderPathEntry(id: node.id, name: node.name));
    }
    return result;
  }

  void _resubscribeRecentNodes() {
    if (listEquals(_recentFolderIds, _recentNodesIds)) return;
    _recentNodesIds = List.unmodifiable(_recentFolderIds);
    _recentNodesSub?.cancel();
    _recentNodesSub = null;
    if (_recentFolderIds.isEmpty) {
      _recentNodes = const {};
      return;
    }
    _recentNodesSub = ref
        .read(databaseProvider)
        .watchNodesByIds(_recentFolderIds)
        .listen((rows) {
      if (!mounted) return;
      final next = {for (final row in rows) row.id: row};
      if (mapEquals(_recentNodes, next)) return;
      setState(() => _recentNodes = next);
    });
  }

  List<NodeRow> _displayRows() {
    final atRoot = ref.read(libraryPathProvider).isEmpty;
    final cached = _cachedDisplayRows;
    if (cached != null &&
        identical(_cachedSourceRows, _rows) &&
        identical(_cachedHiddenIds, _hiddenIds) &&
        _cachedAtRoot == atRoot &&
        _cachedTypeFilter == _typeFilter &&
        _cachedSortField == _sortField &&
        _cachedAscending == _ascending &&
        _cachedFoldersFirst == _foldersFirst &&
        identical(_cachedSizes, _sizes)) {
      return cached;
    }
    var rows = [
      for (final row in _rows)
        if (!_hiddenIds.contains(row.id)) row,
    ];
    // Home shows folders only; loose files live in Recent and Categories.
    if (atRoot) {
      rows = [
        for (final row in rows)
          if (row.kind == NodeKind.folder.index) row,
      ];
    }
    if (_typeFilter != FileFilter.all) {
      rows = [
        for (final row in rows)
          if (row.kind == NodeKind.folder.index ||
              matchesFileFilter(row.name, _typeFilter))
            row,
      ];
    }
    if (_sortField != LibrarySortField.defaultOrder) {
      final settings = LibraryViewSettings(
        sortField: _sortField,
        ascending: _ascending,
        foldersFirst: _foldersFirst,
      );
      rows.sort(
        (a, b) => compareLibraryRows(
          a,
          b,
          settings,
          sizeA: _sizes[a.id],
          sizeB: _sizes[b.id],
        ),
      );
    }
    _cachedSourceRows = _rows;
    _cachedHiddenIds = _hiddenIds;
    _cachedAtRoot = atRoot;
    _cachedTypeFilter = _typeFilter;
    _cachedSortField = _sortField;
    _cachedAscending = _ascending;
    _cachedFoldersFirst = _foldersFirst;
    _cachedSizes = _sizes;
    _cachedDisplayRows = rows;
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(mediaChannelSourceProvider);
    Theme.of(context);
    final path = ref.watch(libraryPathProvider);
    final ready = ref.watch(vaultReadyProvider);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    ref.listen(libraryPathProvider, (prev, next) {
      final prevParent = (prev == null || prev.isEmpty) ? null : prev.last.id;
      final nextParent = next.isEmpty ? null : next.last.id;
      if (prevParent == nextParent) return;
      if (_selecting) {
        // System back while selecting exits selection instead of leaving the
        // folder, even though the shell handles back for folder navigation.
        _endSelection();
        ref.read(libraryPathProvider.notifier).state =
            prev ?? const <FolderCrumb>[];
        return;
      }
      _startFolder(nextParent, notify: true);
      _playFolderTransition(
        forward: next.length > (prev?.length ?? 0),
      );
    });
    final visibleRows = _displayRows();
    final recent = _recentFolders();
    final isHome = path.isEmpty && !_selecting && !_browsingRootFolders;
    final l10n = context.l10n;
    final slivers = <Widget>[
      _header(context, path, visibleRows, wide: wide),
      if (path.isNotEmpty)
        SliverToBoxAdapter(child: _breadcrumbs(context, path)),
      if (isHome && ready.isLoading)
        SliverToBoxAdapter(child: _homeSummarySkeleton(context)),
      if (isHome && ready.hasError)
        SliverToBoxAdapter(
          child: CleanEmptyCard(
            key: const ValueKey('library-vault-error'),
            glyph: OrbitGlyph.alert,
            title: l10n.libraryVaultOpenFailed,
            body: l10n.bootstrapFailureVaultRead,
          ),
        ),
      if (isHome && ready.hasValue) ..._homeExtras(context, summary: _summary),
      if (!isHome && (visibleRows.isNotEmpty || _typeFilter != FileFilter.all))
        SliverToBoxAdapter(child: _viewBar(context)),
      if (!isHome)
        ..._content(
          context,
          ready: ready,
          rows: visibleRows,
          isRoot: isHome,
        ),
      if (!isHome) _footerSliver(context),
      const SliverToBoxAdapter(child: SizedBox(height: 96)),
    ];
    return PopScope(
      canPop: !_selecting && !(_browsingRootFolders && path.isEmpty),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selecting) {
          if (path.isEmpty) _endSelection();
          return;
        }
        if (_browsingRootFolders && path.isEmpty) {
          setState(() => _browsingRootFolders = false);
          _playFolderTransition(forward: false);
        }
      },
      child: ScaffoldMessenger(
        key: _messengerKey,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton:
              _selecting || isHome ? null : _subfolderFabBar(context),
          bottomNavigationBar: AnimatedSwitcher(
            duration: orbitFade(context),
            transitionBuilder: (child, animation) {
              final offset = Tween<Offset>(
                begin: const Offset(0, 0.25),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              );
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(position: offset, child: child),
              );
            },
            child: _selecting
                ? FileSelectionBar(
                    actions: _selectionActions(context),
                    busyKey: _selectionBusyKey,
                  )
                : const SizedBox.shrink(),
          ),
          body: SafeArea(
            top: false,
            child: wide
                ? Row(
                    children: [
                      LibrarySidebar(
                        mediaCard: _mediaNavCard('sidebar-', (go) => go()),
                        onImport: () => unawaited(_importFile()),
                        onOpenSettings: () =>
                            ref.read(selectedTabProvider.notifier).state = 2,
                        recentFolders: recent,
                        currentFolderId: _folderParentId,
                        browsingFolders:
                            _browsingRootFolders && _folderParentId == null,
                        storageSummary: _storageSummaryLabel(),
                        onOpenFolder: _openFolderById,
                        onOpenFolders: _openRootFolders,
                        onOpenFavorites: _openFavorites,
                        onOpenCategories: _goRoot,
                        onOpenHidden: _openHiddenItems,
                        onOpenStorage: _openStorage,
                        onOpenTags: _openTags,
                        onOpenTrash: _openTrash,
                        onOpenHealth: _openHealth,
                        onOpenRewind:
                            _folderParentId != null ? _openRewind : null,
                      ),
                      Expanded(
                        child: _wrapFolderTransition(
                          CustomScrollView(
                            controller: _scrollController,
                            slivers: slivers,
                          ),
                        ),
                      ),
                    ],
                  )
                : Stack(
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onHorizontalDragStart: isHome
                            ? (_) {
                                _bodySwipeOpened = false;
                                _edgeSwipeOpened = false;
                                _bodySwipeDx = 0.0;
                                _edgeSwipeDx = 0.0;
                              }
                            : null,
                        onHorizontalDragUpdate: isHome
                            ? (details) {
                                if (_bodySwipeOpened || _edgeSwipeOpened) {
                                  return;
                                }
                                _bodySwipeDx += details.delta.dx;
                                if (_bodySwipeDx > 52) {
                                  _bodySwipeOpened = true;
                                  HapticFeedback.selectionClick();
                                  unawaited(_openLibraryDrawer());
                                }
                              }
                            : null,
                        onHorizontalDragEnd: isHome
                            ? (details) {
                                if (_bodySwipeOpened || _edgeSwipeOpened) {
                                  return;
                                }
                                final vx = details.velocity.pixelsPerSecond.dx;
                                if (_bodySwipeDx > 28 && vx > 320) {
                                  _bodySwipeOpened = true;
                                  HapticFeedback.selectionClick();
                                  unawaited(_openLibraryDrawer());
                                }
                              }
                            : null,
                        child: _wrapFolderTransition(
                          CustomScrollView(
                            controller: _scrollController,
                            slivers: slivers,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: 36,
                        child: GestureDetector(
                          key: const ValueKey('library-drawer-edge-swipe'),
                          behavior: HitTestBehavior.translucent,
                          onHorizontalDragStart: (_) {
                            _edgeSwipeOpened = false;
                            _bodySwipeOpened = false;
                            _edgeSwipeDx = 0.0;
                            _bodySwipeDx = 0.0;
                          },
                          onHorizontalDragUpdate: (details) {
                            if (_edgeSwipeOpened || _bodySwipeOpened) return;
                            _edgeSwipeDx += details.delta.dx;
                            if (_edgeSwipeDx > 36) {
                              _edgeSwipeOpened = true;
                              HapticFeedback.selectionClick();
                              unawaited(_openLibraryDrawer());
                            }
                          },
                          onHorizontalDragEnd: (details) {
                            if (_edgeSwipeOpened || _bodySwipeOpened) return;
                            final vx = details.velocity.pixelsPerSecond.dx;
                            if (_edgeSwipeDx > 20 && vx > 240) {
                              _edgeSwipeOpened = true;
                              HapticFeedback.selectionClick();
                              unawaited(_openLibraryDrawer());
                            }
                          },
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _subfolderFabBar(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 48,
          height: 48,
          child: FloatingActionButton.small(
            key: const ValueKey('new-folder-fab'),
            heroTag: 'library-new-folder',
            tooltip: l10n.libraryNewFolder,
            backgroundColor: OrbitColors.settingsSubtleButton,
            foregroundColor: OrbitColors.textPrimary,
            elevation: 0,
            focusElevation: 0,
            hoverElevation: 0,
            highlightElevation: 0,
            shape: CircleBorder(
              side: BorderSide(color: OrbitColors.settingsCardBorder),
            ),
            onPressed: _newFolder,
            child: const OrbitIcon(OrbitGlyph.folderPlus, size: 20),
          ),
        ),
        const SizedBox(width: 10),
        FloatingActionButton.extended(
          key: const ValueKey('import-fab'),
          heroTag: 'library-import',
          tooltip: l10n.libraryImportTooltip,
          backgroundColor: OrbitColors.settingsCta,
          foregroundColor: OrbitColors.settingsCtaForeground,
          elevation: 0,
          focusElevation: 0,
          hoverElevation: 0,
          highlightElevation: 0,
          shape: const StadiumBorder(),
          extendedPadding: const EdgeInsets.symmetric(horizontal: 18),
          extendedIconLabelSpacing: 6,
          onPressed: _staging ? null : _importFile,
          icon: _staging
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: OrbitColors.settingsCtaForeground,
                  ),
                )
              : const OrbitIcon(OrbitGlyph.add, size: 20),
          label: Text(l10n.libraryImport),
        ),
      ],
    );
  }

  // Folder navigation resets paging, then the first page reloads through
  // watchChildrenPageWithMeta. Later pages are appended on scroll and carry
  // their own counts and sizes, so no growing IN watchers are needed.
  void _startFolder(String? parentId, {required bool notify}) {
    if (_started && _folderParentId == parentId) return;
    if (_started) {
      _selecting = false;
      _selected.clear();
      _selectionBusyKey = null;
      if (_scrollController.hasClients) {
        _scrollOffsets[_folderKey(_folderParentId)] = _scrollController.offset;
      }
    }
    _started = true;
    _folderParentId = parentId;
    if (parentId != null) {
      final next = [
        parentId,
        ..._recentFolderIds.where((id) => id != parentId),
      ];
      if (next.length > 6) next.removeRange(6, next.length);
      _recentFolderIds = next;
    }
    _resubscribeRecentNodes();
    _pendingScrollOffset = _scrollOffsets[_folderKey(parentId)] ?? 0;
    _folderGeneration++;
    _firstPageGeneration++;
    _firstPageSub?.cancel();
    _firstPageSub = null;
    if (notify && mounted) {
      setState(_resetPaging);
    } else {
      _resetPaging();
    }
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _persistSettings();
    final generation = _folderGeneration;
    _firstPageSub = ref
        .read(databaseProvider)
        .watchChildrenPageWithMeta(parentId, limit: _pageSize)
        .listen(
      (page) {
        if (mounted && generation == _folderGeneration) {
          _applyFirstPage(page);
        }
      },
      onError: (Object _) {
        if (mounted && generation == _folderGeneration) {
          setState(() => _firstError = true);
        }
      },
    );
  }

  void _resetPaging() {
    _tailRevalidationGeneration++;
    _pendingTailRevalidation = null;
    _rows = const [];
    _counts = const {};
    _sizes = const {};
    _summary = null;
    _summaryFailed = false;
    _summaryPending = false;
    _firstPageIds = const {};
    _firstLoading = true;
    _firstError = false;
    _moreLoading = false;
    _moreError = false;
    _hasMore = false;
  }

  void _applyFirstPage(List<ChildPageEntry> page) {
    _firstPageGeneration++;
    _tailRevalidationGeneration++;
    final pageRows = [for (final entry in page) entry.row];
    final pageIds = {for (final row in pageRows) row.id};
    final previousFirstPageIds = _firstPageIds;
    final hasMore = page.length >= _pageSize;
    final preserved = <NodeRow>[];
    if (hasMore && pageRows.isNotEmpty) {
      final seen = <String>{...pageIds};
      final lastRow = pageRows.last;
      for (final row in _rows) {
        if (!seen.add(row.id)) continue;
        if (previousFirstPageIds.contains(row.id) &&
            _compareChildRows(row, lastRow) <= 0) {
          continue;
        }
        preserved.add(row);
      }
    }
    final rows = [...pageRows, ...preserved];
    if (preserved.isNotEmpty) rows.sort(_compareChildRows);
    setState(() {
      final previousCounts = _counts;
      final previousSizes = _sizes;
      _rows = rows;
      _counts = {
        for (final entry in page)
          if (entry.childCount != null) entry.row.id: entry.childCount!,
        for (final row in preserved)
          if (previousCounts[row.id] != null) row.id: previousCounts[row.id]!,
      };
      _sizes = {
        for (final entry in page)
          if (entry.size != null) entry.row.id: entry.size!,
        for (final row in preserved)
          if (previousSizes[row.id] != null) row.id: previousSizes[row.id]!,
      };
      _firstPageIds = pageIds;
      _hasMore = hasMore;
      _firstLoading = false;
      _firstError = false;
      _moreLoading = false;
      _moreError = false;
    });
    if (preserved.isNotEmpty && pageRows.isNotEmpty) {
      _scheduleTailRevalidation(
        folderGeneration: _folderGeneration,
        firstGeneration: _firstPageGeneration,
        tailGeneration: _tailRevalidationGeneration,
        parentId: _folderParentId,
        firstPage: page,
        cursor: childrenPageCursorOf(pageRows.last),
        limit: preserved.length,
        expectedRowCount: rows.length,
      );
    } else {
      _pendingTailRevalidation = null;
    }
    if (_folderParentId == null) _loadSummary();
    _scheduleScrollRestore();
  }

  void _scheduleTailRevalidation({
    required int folderGeneration,
    required int firstGeneration,
    required int tailGeneration,
    required String? parentId,
    required List<ChildPageEntry> firstPage,
    required String cursor,
    required int limit,
    required int expectedRowCount,
  }) {
    _pendingTailRevalidation = (
      folderGeneration: folderGeneration,
      firstGeneration: firstGeneration,
      tailGeneration: tailGeneration,
      parentId: parentId,
      firstPage: firstPage,
      cursor: cursor,
      limit: limit,
      expectedRowCount: expectedRowCount,
    );
    if (_tailRevalidationInFlight) return;
    _tailRevalidationInFlight = true;
    unawaited(_drainTailRevalidations());
  }

  Future<void> _drainTailRevalidations() async {
    try {
      while (_pendingTailRevalidation != null) {
        final request = _pendingTailRevalidation!;
        _pendingTailRevalidation = null;
        if (!mounted ||
            request.folderGeneration != _folderGeneration ||
            request.firstGeneration != _firstPageGeneration ||
            request.tailGeneration != _tailRevalidationGeneration) {
          continue;
        }
        List<ChildPageEntry> tail;
        try {
          tail = await ref.read(databaseProvider).childrenPageWithMeta(
                request.parentId,
                limit: request.limit,
                afterKindNameId: request.cursor,
              );
        } on Object {
          if (!mounted ||
              request.folderGeneration != _folderGeneration ||
              request.firstGeneration != _firstPageGeneration ||
              request.tailGeneration != _tailRevalidationGeneration ||
              _moreLoading ||
              _rows.length != request.expectedRowCount) {
            continue;
          }
          final firstPage = request.firstPage;
          setState(() {
            _rows = [for (final entry in firstPage) entry.row];
            _counts = {
              for (final entry in firstPage)
                if (entry.childCount != null) entry.row.id: entry.childCount!,
            };
            _sizes = {
              for (final entry in firstPage)
                if (entry.size != null) entry.row.id: entry.size!,
            };
            _hasMore = firstPage.length >= _pageSize;
            _moreError = true;
          });
          continue;
        }
        if (!mounted ||
            request.folderGeneration != _folderGeneration ||
            request.firstGeneration != _firstPageGeneration ||
            request.tailGeneration != _tailRevalidationGeneration ||
            _moreLoading ||
            _rows.length != request.expectedRowCount) {
          continue;
        }
        final firstPage = request.firstPage;
        final tailRows = [for (final entry in tail) entry.row];
        setState(() {
          _rows = [
            for (final entry in firstPage) entry.row,
            ...tailRows,
          ];
          _counts = {
            for (final entry in firstPage)
              if (entry.childCount != null) entry.row.id: entry.childCount!,
            for (final entry in tail)
              if (entry.childCount != null) entry.row.id: entry.childCount!,
          };
          _sizes = {
            for (final entry in firstPage)
              if (entry.size != null) entry.row.id: entry.size!,
            for (final entry in tail)
              if (entry.size != null) entry.row.id: entry.size!,
          };
          _hasMore = tail.length >= request.limit;
          _moreError = false;
        });
        _scheduleScrollRestore();
      }
    } finally {
      _tailRevalidationInFlight = false;
      if (_pendingTailRevalidation != null && mounted) {
        _tailRevalidationInFlight = true;
        unawaited(_drainTailRevalidations());
      } else if (mounted &&
          _hasMore &&
          !_moreLoading &&
          !_moreError &&
          _scrollController.hasClients &&
          _scrollController.position.extentAfter <= _prefetchPixels) {
        _scheduleLoadMore();
      }
    }
  }

  void _loadSummary({bool retry = false}) {
    if (retry && _summaryFailed && _summary == null) {
      setState(() => _summaryFailed = false);
    }
    if (_summaryInFlight) {
      _summaryPending = true;
      return;
    }
    _summaryInFlight = true;
    _summaryPending = false;
    unawaited(_refreshSummary());
  }

  Future<void> _refreshSummary() async {
    try {
      while (true) {
        final generation = _folderGeneration;
        try {
          final summary = await ref.read(databaseProvider).librarySummary();
          if (!mounted ||
              generation != _folderGeneration ||
              _folderParentId != null) {
            return;
          }
          setState(() {
            _summary = summary;
            _summaryFailed = false;
          });
        } on Object {
          if (!mounted ||
              generation != _folderGeneration ||
              _folderParentId != null) {
            return;
          }
          setState(() => _summaryFailed = true);
        }
        if (!_summaryPending) return;
        _summaryPending = false;
      }
    } finally {
      _summaryInFlight = false;
      if (_summaryPending && mounted && _folderParentId == null) {
        _summaryPending = false;
        _loadSummary();
      }
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_started) {
      _scrollOffsets[_folderKey(_folderParentId)] = _scrollController.offset;
    }
    if (_scrollController.position.extentAfter <= _prefetchPixels) {
      _scheduleLoadMore();
    }
  }

  void _scheduleScrollRestore() {
    final pending = _pendingScrollOffset;
    if (pending == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final currentPending = _pendingScrollOffset;
      if (currentPending == null) return;
      final max = _scrollController.position.maxScrollExtent;
      final target = currentPending.clamp(0.0, max);
      if ((_scrollController.offset - target).abs() > 0.5) {
        _scrollController.jumpTo(target);
      }
      if (_hasMore && currentPending > max + 0.5) {
        // More pages load on scroll; keep the target until it is reachable.
      } else {
        _pendingScrollOffset = null;
      }
    });
  }

  void _maybePrefetch({
    required int loadedIndex,
    required int loadedCount,
    required bool isLastVisible,
  }) {
    if (isLastVisible || loadedIndex >= loadedCount - _prefetchRows) {
      _scheduleLoadMore();
    }
  }

  void _scheduleLoadMore() {
    if (_loadScheduled ||
        _moreLoading ||
        _moreError ||
        _tailRevalidationInFlight ||
        !_hasMore ||
        _rows.isEmpty) {
      return;
    }
    _loadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadScheduled = false;
      _loadNextPage();
    });
  }

  Future<void> _loadNextPage() async {
    if (_moreLoading ||
        _moreError ||
        _tailRevalidationInFlight ||
        !_hasMore ||
        _rows.isEmpty) {
      return;
    }
    final parentId = _folderParentId;
    final cursor = childrenPageCursorOf(_rows.last);
    final folderGeneration = _folderGeneration;
    final firstGeneration = _firstPageGeneration;
    setState(() => _moreLoading = true);
    try {
      final page = await ref.read(databaseProvider).childrenPageWithMeta(
            parentId,
            limit: _pageSize,
            afterKindNameId: cursor,
          );
      if (!mounted ||
          folderGeneration != _folderGeneration ||
          firstGeneration != _firstPageGeneration) {
        return;
      }
      setState(() {
        _rows = [..._rows, for (final entry in page) entry.row];
        _counts = {
          ..._counts,
          for (final entry in page)
            if (entry.childCount != null) entry.row.id: entry.childCount!,
        };
        _sizes = {
          ..._sizes,
          for (final entry in page)
            if (entry.size != null) entry.row.id: entry.size!,
        };
        _hasMore = page.length >= _pageSize;
        _moreLoading = false;
        _moreError = false;
      });
      _scheduleScrollRestore();
    } on Object {
      if (!mounted || folderGeneration != _folderGeneration) return;
      setState(() {
        _moreLoading = false;
        _moreError = true;
      });
    }
  }

  void _retryLoadMore() {
    setState(() => _moreError = false);
    _loadNextPage();
  }

  Widget _footerSliver(BuildContext context) {
    if (_moreError && _hasMore) {
      return SliverToBoxAdapter(
        child: InkWell(
          key: const ValueKey('library-load-more-error'),
          onTap: _retryLoadMore,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: OrbitSpacing.three),
            child: Text(
              context.l10n.libraryLoadMoreFailed,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: OrbitColors.textSecondary),
            ),
          ),
        ),
      );
    }
    if (!_moreLoading) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return const SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: OrbitSpacing.three),
        child: Center(
          child: SizedBox(
            key: ValueKey('library-loading-more'),
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
    );
  }

  Widget _header(
    BuildContext context,
    List<FolderCrumb> path,
    List<NodeRow> visible, {
    required bool wide,
  }) {
    final l10n = context.l10n;
    final isHome = path.isEmpty && !_selecting && !_browsingRootFolders;
    if (isHome) {
      return SliverToBoxAdapter(child: _homeHeader(context, wide: wide));
    }
    final title = _selecting
        ? l10n.selectionCount(_selected.length)
        : path.isEmpty
            ? l10n.homeFoldersTitle
            : path.last.name;
    final allSelected = visible.isNotEmpty &&
        visible.every((row) => _selected.contains(row.id));
    return SliverAppBar(
      pinned: true,
      centerTitle: true,
      toolbarHeight: 56,
      backgroundColor: OrbitColors.settingsBackground,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      flexibleSpace: DecoratedBox(
        decoration: BoxDecoration(
          color: OrbitColors.settingsBackground,
          border: Border(
            bottom: BorderSide(color: OrbitColors.settingsDivider),
          ),
        ),
        child: const SizedBox.expand(),
      ),
      leading: _selecting
          ? IconButton(
              key: const ValueKey('selection-close'),
              tooltip: l10n.actionCloseSelection,
              onPressed: _endSelection,
              icon: const OrbitIcon(OrbitGlyph.close),
            )
          : Padding(
              padding: const EdgeInsets.only(left: OrbitSpacing.two),
              child: Center(
                child: CleanCircleButton(
                  glyph: OrbitGlyph.chevronLeft,
                  tooltip: l10n.actionBack,
                  onPressed: path.isEmpty
                      ? () {
                          setState(() => _browsingRootFolders = false);
                          _playFolderTransition(forward: false);
                        }
                      : () => _jumpTo(path, path.length - 1),
                ),
              ),
            ),
      leadingWidth: 64,
      titleSpacing: OrbitSpacing.two,
      title: Semantics(
        identifier: 'library-title',
        header: true,
        child: Text(
          title,
          key: const ValueKey('library-title'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: cleanTitleStyle(context),
        ),
      ),
      actions: [
        if (_selecting) ...[
          TextButton(
            key: const ValueKey('selection-select-all'),
            onPressed: _toggleSelectAll,
            child: Text(
              allSelected ? l10n.actionClearAll : l10n.actionSelectAll,
            ),
          ),
          const SizedBox(width: OrbitSpacing.two),
        ] else ...[
          const TransfersButton(),
          if (!wide) ...[
            const SizedBox(width: OrbitSpacing.two),
            _drawerMenuButton(context),
          ],
          const SizedBox(width: OrbitSpacing.page),
        ],
      ],
    );
  }

  // Plain top row: drawer at left, actions at right. No title block.
  Widget _homeHeader(BuildContext context, {required bool wide}) {
    final l10n = context.l10n;
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        OrbitSpacing.two,
        topInset + OrbitSpacing.two,
        OrbitSpacing.two,
        OrbitSpacing.two,
      ),
      child: Row(
        children: [
          if (!wide) _drawerMenuButton(context),
          const Spacer(),
          IconButton(
            key: const ValueKey('new-folder-fab'),
            tooltip: l10n.libraryNewFolder,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
            onPressed: _newFolder,
            icon: OrbitIcon(
              OrbitGlyph.folderPlus,
              size: 24,
              color: OrbitColors.textPrimary,
            ),
          ),
          IconButton(
            key: const ValueKey('import-fab'),
            tooltip: l10n.libraryImportTooltip,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
            onPressed: _staging ? null : _importFile,
            icon: _staging
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: OrbitColors.textPrimary,
                    ),
                  )
                : OrbitIcon(
                    OrbitGlyph.add,
                    size: 24,
                    color: OrbitColors.textPrimary,
                  ),
          ),
          const TransfersButton(),
        ],
      ),
    );
  }

  Widget _drawerMenuButton(BuildContext context) {
    final l10n = context.l10n;
    return MergeSemantics(
      child: Semantics(
        identifier: 'library-more',
        label: l10n.libraryOptionsTooltip,
        button: true,
        child: IconButton(
          key: const ValueKey('library-more'),
          tooltip: l10n.libraryOptionsTooltip,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          padding: EdgeInsets.zero,
          onPressed: () {
            HapticFeedback.selectionClick();
            unawaited(_openLibraryDrawer());
          },
          icon: OrbitIcon(
            OrbitGlyph.menu,
            size: 24,
            color: OrbitColors.textPrimary,
          ),
        ),
      ),
    );
  }

  String? _storageSummaryLabel() {
    final summary = _summary;
    if (summary == null) return null;
    // otherBytes already includes appsBytes (see LibrarySummary in database.dart).
    final total = summary.imagesBytes +
        summary.videosBytes +
        summary.audioBytes +
        summary.documentsBytes +
        summary.otherBytes;
    return formatBytes(total);
  }

  Future<void> _openLibraryDrawer() async {
    if (_drawerOpen) return;
    _drawerOpen = true;
    try {
      await _showLibraryDrawerDialog();
    } finally {
      _drawerOpen = false;
      _bodySwipeOpened = false;
      _edgeSwipeOpened = false;
      _bodySwipeDx = 0.0;
      _edgeSwipeDx = 0.0;
    }
  }

  /// The Media, Live TV and Music rows; null in a vault without channels.
  Widget? _mediaNavCard(String prefix, void Function(VoidCallback) run) {
    if (ref.read(mediaChannelSourceProvider) == null) return null;
    void push(Widget screen) =>
        unawaited(Navigator.of(context).push(mediaRoute<void>(screen)));
    return LibraryNavMediaCard(
      keyPrefix: prefix,
      onOpenMedia: () =>
          run(() => ref.read(selectedTabProvider.notifier).state = 3),
      onOpenLiveTv: () => run(() => push(const LiveTvScreen())),
      onOpenMusic: () => run(() => push(const MusicHomeScreen())),
    );
  }

  Future<void> _showLibraryDrawerDialog() async {
    final l10n = context.l10n;
    final recent = _recentFolders();
    final storageLabel = _storageSummaryLabel();
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withOpacity(OrbitColors.isDark ? 0.68 : 0.34),
      transitionDuration:
          disableAnimations ? Duration.zero : const Duration(milliseconds: 260),
      pageBuilder: (dialogContext, _, __) {
        final screenWidth = MediaQuery.sizeOf(dialogContext).width;
        final drawerWidth = (screenWidth * 0.80).clamp(260.0, 324.0);
        final stackedActions =
            MediaQuery.textScalerOf(dialogContext).scale(14) > 20 ||
                drawerWidth < 280;

        void runAction(VoidCallback action) {
          Navigator.of(dialogContext).pop();
          action();
        }

        final mediaCard = _mediaNavCard('drawer-', runAction);

        final importAction = LibraryNavActionTile(
          key: const ValueKey('library-menu-import'),
          glyph: OrbitGlyph.add,
          label: l10n.libraryImport,
          primary: true,
          onTap: () => runAction(() => _onLibraryMenu(_LibraryAction.import)),
        );
        final newFolderAction = LibraryNavActionTile(
          key: const ValueKey('library-menu-new-folder'),
          glyph: OrbitGlyph.folderPlus,
          label: l10n.libraryNewFolder,
          onTap: () =>
              runAction(() => _onLibraryMenu(_LibraryAction.newFolder)),
        );

        return Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            key: const ValueKey('library-drawer'),
            width: drawerWidth,
            height: double.infinity,
            child: _DismissibleDrawerPanel(
              onDismiss: () => Navigator.of(dialogContext).pop(),
              child: Material(
                color: OrbitColors.settingsBackground,
                elevation: 0,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(28),
                  ),
                  side: BorderSide(color: OrbitColors.settingsCardBorder),
                ),
                child: SafeArea(
                  right: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: CleanCircleButton(
                                  glyph: OrbitGlyph.close,
                                  tooltip: l10n.actionCancel,
                                  size: 36,
                                  iconSize: 17,
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(),
                                ),
                              ),
                            ),
                            if (stackedActions) ...[
                              importAction,
                              const SizedBox(height: 8),
                              newFolderAction,
                            ] else
                              Row(
                                children: [
                                  Expanded(child: importAction),
                                  const SizedBox(width: 8),
                                  Expanded(child: newFolderAction),
                                ],
                              ),
                            if (mediaCard != null) ...[
                              LibraryNavSectionLabel(l10n.navWatchListen),
                              mediaCard,
                            ],
                            LibraryNavSectionLabel(l10n.homeCollectionsTitle),
                            LibraryNavCollectionsCard(
                              foldersKey:
                                  const ValueKey('library-menu-folders'),
                              onOpenFolders: () => runAction(_openRootFolders),
                              foldersSelected: _browsingRootFolders &&
                                  _folderParentId == null,
                              favoritesKey:
                                  const ValueKey('library-menu-favorites'),
                              onOpenFavorites: () => runAction(
                                () => _onLibraryMenu(_LibraryAction.favorites),
                              ),
                              hiddenKey: const ValueKey('library-menu-hidden'),
                              onOpenHidden: () => runAction(
                                () => _onLibraryMenu(_LibraryAction.hidden),
                              ),
                              tagsKey: const ValueKey('library-menu-tags'),
                              onOpenTags: () => runAction(
                                () => _onLibraryMenu(_LibraryAction.tags),
                              ),
                              trashKey: const ValueKey('library-menu-trash'),
                              onOpenTrash: () => runAction(
                                () => _onLibraryMenu(_LibraryAction.trash),
                              ),
                              showChevron: true,
                            ),
                            LibraryNavSectionLabel(l10n.utilitiesTitle),
                            LibraryNavUtilitiesCard(
                              rewindKey: _folderParentId != null
                                  ? const ValueKey('library-menu-rewind')
                                  : null,
                              onOpenRewind: _folderParentId != null
                                  ? () => runAction(
                                        () => _onLibraryMenu(
                                          _LibraryAction.rewind,
                                        ),
                                      )
                                  : null,
                              storageKey:
                                  const ValueKey('library-menu-storage'),
                              onOpenStorage: () => runAction(
                                () => _onLibraryMenu(_LibraryAction.storage),
                              ),
                              storageSummary: storageLabel,
                              healthKey: const ValueKey('library-menu-health'),
                              onOpenHealth: () => runAction(
                                () => _onLibraryMenu(_LibraryAction.health),
                              ),
                              showChevron: true,
                            ),
                            if (recent.isNotEmpty) ...[
                              LibraryNavSectionLabel(l10n.sidebarRecentFolders),
                              LibraryNavRecentFoldersCard(
                                recentFolders: recent,
                                currentFolderId: _folderParentId,
                                keyPrefix: 'drawer-recent-',
                                showChevron: true,
                                onOpenFolder: (id) =>
                                    runAction(() => _openFolderById(id)),
                              ),
                            ],
                          ],
                        ),
                      ),
                      LibraryNavFooter(
                        settingsKey: const ValueKey('library-menu-settings'),
                        onOpenSettings: () => runAction(
                          () => _onLibraryMenu(_LibraryAction.settings),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (dialogContext, animation, _, child) {
        if (disableAnimations) return child;
        final curved = animation.drive(
          CurveTween(curve: OrbitMotion.emphasizedDecelerate),
        );
        final offset = Tween<Offset>(
          begin: const Offset(-1, 0),
          end: Offset.zero,
        ).animate(curved);
        return FadeTransition(
          opacity: Tween<double>(begin: 0.7, end: 1.0).animate(curved),
          child: SlideTransition(position: offset, child: child),
        );
      },
    );
  }

  void _onLibraryMenu(_LibraryAction action) {
    switch (action) {
      case _LibraryAction.import:
        _importFile();
      case _LibraryAction.settings:
        ref.read(selectedTabProvider.notifier).state = 2;
      case _LibraryAction.newFolder:
        _newFolder();
      case _LibraryAction.rewind:
        _openRewind();
      case _LibraryAction.hidden:
        _openHiddenItems();
      case _LibraryAction.favorites:
        _openFavorites();
      case _LibraryAction.trash:
        _openTrash();
      case _LibraryAction.storage:
        _openStorage();
      case _LibraryAction.tags:
        _openTags();
      case _LibraryAction.health:
        _openHealth();
    }
  }

  List<Widget> _homeExtras(
    BuildContext context, {
    required LibrarySummary? summary,
  }) {
    final l10n = context.l10n;
    final recent = SliverToBoxAdapter(
      child: _RecentSection(
        loadThumbnail: _loadThumbnail,
        onOpenFile: _openFile,
        onViewAll: () => ref.read(selectedTabProvider.notifier).state = 1,
      ),
    );
    if (summary == null && !_summaryFailed) {
      return [
        recent,
        SliverToBoxAdapter(child: _homeSummarySkeleton(context)),
      ];
    }
    if (summary == null && _summaryFailed) {
      return [
        recent,
        SliverToBoxAdapter(
          child: CleanEmptyCard(
            key: const ValueKey('library-summary-error'),
            glyph: OrbitGlyph.alert,
            title: l10n.libraryLoadFailed,
            body: l10n.categoryLoadFailedBody,
            primaryLabel: l10n.actionRetry,
            primaryKey: const ValueKey('library-summary-retry'),
            onPrimary: () => _loadSummary(retry: true),
          ),
        ),
        SliverToBoxAdapter(child: _collectionsSection(context)),
        SliverToBoxAdapter(child: _utilitiesSection(context)),
      ];
    }
    return [
      recent,
      SliverToBoxAdapter(child: _categoryStrip(context, summary!)),
      SliverToBoxAdapter(child: _collectionsSection(context)),
      SliverToBoxAdapter(child: _utilitiesSection(context)),
    ];
  }

  Widget _homeSummarySkeleton(BuildContext context) {
    return const ExcludeSemantics(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          OrbitSpacing.page,
          OrbitSpacing.four,
          OrbitSpacing.page,
          OrbitSpacing.two,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OrbitSkeleton(width: 112, height: 22),
            SizedBox(height: OrbitSpacing.three),
            OrbitSkeleton(height: 94, radius: 24),
            SizedBox(height: OrbitSpacing.three),
            OrbitSkeleton(height: 94, radius: 24),
          ],
        ),
      ),
    );
  }

  Widget _categoryStrip(BuildContext context, LibrarySummary summary) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    Widget entry({
      required String name,
      required OrbitGlyph glyph,
      required String label,
      required int bytes,
      required int count,
      required FileFilter filter,
      String? pageLabel,
    }) {
      return Semantics(
        identifier: 'category-$name',
        child: OrbitPressable(
          key: ValueKey('category-$name'),
          borderRadius: BorderRadius.circular(OrbitRadii.medium),
          semanticLabel: l10n.libraryCategorySemantics(
            label,
            l10n.itemsCount(count),
            pageLabel ?? label,
          ),
          onTap: () => _openCategory(filter),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: OrbitColors.homeCard,
              borderRadius: BorderRadius.circular(OrbitRadii.medium),
              border: Border.all(color: OrbitColors.homeCardBorder),
            ),
            child: ExcludeSemantics(
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: OrbitColors.homeCardIcon,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: OrbitColors.homeCardBorder,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: OrbitIcon(
                      glyph,
                      size: 18,
                      color: OrbitColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: OrbitSpacing.two),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: OrbitColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatBytes(bytes),
                          style: orbitTabularStyle(
                            theme.textTheme.bodySmall?.copyWith(
                              fontSize: 13,
                              color: OrbitColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final entries = [
      entry(
        name: 'images',
        glyph: pinnedCategoryGlyph(FileFilter.images),
        label: localizedFilterLabel(FileFilter.images, l10n),
        count: summary.images,
        bytes: summary.imagesBytes,
        filter: FileFilter.images,
      ),
      entry(
        name: 'videos',
        glyph: pinnedCategoryGlyph(FileFilter.videos),
        label: localizedFilterLabel(FileFilter.videos, l10n),
        count: summary.videos,
        bytes: summary.videosBytes,
        filter: FileFilter.videos,
      ),
      entry(
        name: 'audio',
        glyph: pinnedCategoryGlyph(FileFilter.audio),
        label: localizedFilterLabel(FileFilter.audio, l10n),
        count: summary.audio,
        bytes: summary.audioBytes,
        filter: FileFilter.audio,
      ),
      entry(
        name: 'documents',
        glyph: pinnedCategoryGlyph(FileFilter.documents),
        label: localizedFilterLabel(FileFilter.documents, l10n),
        count: summary.documents,
        bytes: summary.documentsBytes,
        filter: FileFilter.documents,
      ),
      // Apps is an .apk lens over Other until it gets its own filter.
      entry(
        name: 'apps',
        glyph: OrbitGlyph.grid,
        label: l10n.homeCategoryApps,
        count: summary.apps,
        bytes: summary.appsBytes,
        filter: FileFilter.other,
        pageLabel: localizedFilterLabel(FileFilter.other, l10n),
      ),
      entry(
        name: 'other',
        glyph: pinnedCategoryGlyph(FileFilter.other),
        label: localizedFilterLabel(FileFilter.other, l10n),
        count: summary.other,
        bytes: summary.otherBytes,
        filter: FileFilter.other,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHomeSectionHeader(context, l10n.homeCategoriesTitle),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            OrbitSpacing.page,
            0,
            OrbitSpacing.page,
            OrbitSpacing.two,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              const gap = 10.0;
              final columns = constraints.maxWidth >= 552 ? 4 : 2;
              final entryWidth =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: 10,
                children: [
                  for (final item in entries)
                    SizedBox(width: entryWidth, child: item),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _collectionsSection(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: OrbitSpacing.one),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHomeSectionHeader(context, l10n.homeCollectionsTitle),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: OrbitSpacing.page),
            child: CleanGroupCard(
              color: OrbitColors.homeCard,
              borderColor: OrbitColors.homeCardBorder,
              dividerColor: OrbitColors.homeCardDivider,
              children: [
                CleanRow(
                  key: const ValueKey('collection-folders'),
                  glyph: OrbitGlyph.folder,
                  title: l10n.homeFoldersTitle,
                  onTap: _openRootFolders,
                ),
                CleanRow(
                  key: const ValueKey('collection-favorites'),
                  glyph: OrbitGlyph.star,
                  title: l10n.favoritesTitle,
                  onTap: _openFavorites,
                ),
                CleanRow(
                  key: const ValueKey('collection-safe-folder'),
                  glyph: OrbitGlyph.lock,
                  title: l10n.homeSafeFolder,
                  onTap: () => _toast(l10n.homeSafeFolderSoon),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _utilitiesSection(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: OrbitSpacing.one),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHomeSectionHeader(context, l10n.utilitiesTitle),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: OrbitSpacing.page),
            child: CleanGroupCard(
              color: OrbitColors.homeCard,
              borderColor: OrbitColors.homeCardBorder,
              dividerColor: OrbitColors.homeCardDivider,
              children: [
                CleanRow(
                  key: const ValueKey('collection-trash'),
                  glyph: OrbitGlyph.trash,
                  title: l10n.settingsTrashTitle,
                  onTap: _openTrash,
                ),
                CleanRow(
                  key: const ValueKey('collection-storage'),
                  glyph: OrbitGlyph.storage,
                  title: l10n.storageTitle,
                  onTap: _openStorage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _breadcrumbs(BuildContext context, List<FolderCrumb> path) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: OrbitSpacing.four),
        itemCount: path.length + 1,
        separatorBuilder: (context, index) => OrbitIcon(
          OrbitGlyph.chevronRight,
          size: 18,
          color: OrbitColors.textSecondary,
        ),
        itemBuilder: (context, index) {
          final label = index == 0 ? l10n.tabLibrary : path[index - 1].name;
          final selected = index == path.length;
          return Center(
            child: SizedBox(
              height: 48,
              child: InkWell(
                key: ValueKey('crumb-$index'),
                borderRadius: BorderRadius.circular(OrbitRadii.full),
                onTap: selected ? null : () => _jumpTo(path, index),
                child: Center(
                  child: Container(
                    height: 34,
                    constraints: const BoxConstraints(maxWidth: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: selected
                          ? OrbitColors.settingsCta
                          : OrbitColors.settingsCard,
                      borderRadius: BorderRadius.circular(OrbitRadii.full),
                      border: Border.all(
                        color: selected
                            ? Colors.transparent
                            : OrbitColors.settingsCardBorder,
                      ),
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: selected
                              ? OrbitColors.settingsCtaForeground
                              : OrbitColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _viewBar(BuildContext context) {
    final l10n = context.l10n;
    final activeSort = _sortField != LibrarySortField.defaultOrder;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        OrbitSpacing.page,
        OrbitSpacing.three,
        OrbitSpacing.page,
        OrbitSpacing.two,
      ),
      child: Row(
        children: [
          const Spacer(),
          const SizedBox(width: OrbitSpacing.two),
          Container(
            decoration: BoxDecoration(
              color: OrbitColors.settingsCard,
              borderRadius: BorderRadius.circular(OrbitRadii.full),
              border: Border.all(color: OrbitColors.settingsCardBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 48,
                  height: 48,
                  child: PopupMenuButton<_SortMenuAction>(
                    key: const ValueKey('library-sort-button'),
                    tooltip: l10n.librarySortTooltip,
                    padding: EdgeInsets.zero,
                    icon: OrbitIcon(
                      OrbitGlyph.sort,
                      size: 20,
                      color: activeSort
                          ? OrbitColors.accent
                          : OrbitColors.textPrimary,
                    ),
                    onSelected: _onSortMenu,
                    itemBuilder: (context) => [
                      _sortItem(
                        const ValueKey('library-sort-name'),
                        l10n.libraryRenameNameLabel,
                        LibrarySortField.name,
                        OrbitGlyph.sort,
                      ),
                      _sortItem(
                        const ValueKey('library-sort-date'),
                        l10n.librarySortDate,
                        LibrarySortField.date,
                        OrbitGlyph.recent,
                      ),
                      _sortItem(
                        const ValueKey('library-sort-size'),
                        l10n.detailsSize,
                        LibrarySortField.size,
                        OrbitGlyph.search,
                      ),
                      _sortItem(
                        const ValueKey('library-sort-type'),
                        l10n.detailsType,
                        LibrarySortField.type,
                        OrbitGlyph.tag,
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        key: const ValueKey('library-sort-ascending'),
                        value: _SortMenuAction.ascending,
                        child: _checkRow(
                          _ascending,
                          l10n.librarySortAscending,
                        ),
                      ),
                      PopupMenuItem(
                        key: const ValueKey('library-sort-descending'),
                        value: _SortMenuAction.descending,
                        child: _checkRow(
                          !_ascending,
                          l10n.librarySortDescending,
                        ),
                      ),
                      PopupMenuItem(
                        key: const ValueKey('library-sort-folders-first'),
                        value: _SortMenuAction.foldersFirst,
                        child: _checkRow(
                          _foldersFirst,
                          l10n.librarySortFoldersFirst,
                        ),
                      ),
                    ],
                  ),
                ),
                _pillDivider(),
                SizedBox(
                  width: 48,
                  height: 48,
                  child: PopupMenuButton<FileFilter>(
                    key: const ValueKey('library-filter-button'),
                    tooltip: l10n.libraryFilterTooltip,
                    padding: EdgeInsets.zero,
                    icon: OrbitIcon(
                      OrbitGlyph.filter,
                      size: 20,
                      color: _typeFilter == FileFilter.all
                          ? OrbitColors.textPrimary
                          : OrbitColors.accent,
                    ),
                    onSelected: _setTypeFilter,
                    itemBuilder: (context) => [
                      for (final filter in FileFilter.values)
                        PopupMenuItem(
                          key: ValueKey('library-filter-${filter.name}'),
                          value: filter,
                          child: _checkRow(
                            _typeFilter == filter,
                            localizedFilterLabel(filter, l10n),
                          ),
                        ),
                    ],
                  ),
                ),
                _pillDivider(),
                IconButton(
                  key: const ValueKey('library-view-toggle'),
                  tooltip: _grid
                      ? l10n.libraryShowListTooltip
                      : l10n.libraryShowGridTooltip,
                  constraints:
                      const BoxConstraints.tightFor(width: 48, height: 48),
                  padding: EdgeInsets.zero,
                  onPressed: _toggleView,
                  icon: OrbitIcon(
                    _grid ? OrbitGlyph.list : OrbitGlyph.grid,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillDivider() {
    return Container(
      width: 1,
      height: 18,
      color: OrbitColors.settingsDivider,
    );
  }

  PopupMenuItem<_SortMenuAction> _sortItem(
    Key key,
    String label,
    LibrarySortField field,
    OrbitGlyph glyph,
  ) {
    return PopupMenuItem(
      key: key,
      value: switch (field) {
        LibrarySortField.name => _SortMenuAction.name,
        LibrarySortField.date => _SortMenuAction.date,
        LibrarySortField.size => _SortMenuAction.size,
        LibrarySortField.type => _SortMenuAction.type,
        LibrarySortField.defaultOrder => _SortMenuAction.name,
      },
      child: Row(
        children: [
          OrbitIcon(
            _sortField == field ? OrbitGlyph.check : glyph,
            size: 20,
            color: _sortField == field
                ? OrbitColors.accent
                : OrbitColors.textSecondary,
          ),
          const SizedBox(width: OrbitSpacing.three),
          Text(label),
        ],
      ),
    );
  }

  Widget _checkRow(bool checked, String label) {
    return Row(
      children: [
        SizedBox(
          width: 20,
          child: checked
              ? OrbitIcon(
                  OrbitGlyph.check,
                  size: 20,
                  color: OrbitColors.accent,
                )
              : null,
        ),
        const SizedBox(width: OrbitSpacing.three),
        Text(label),
      ],
    );
  }

  void _onSortMenu(_SortMenuAction action) {
    setState(() {
      switch (action) {
        case _SortMenuAction.name:
          _sortField = LibrarySortField.name;
        case _SortMenuAction.date:
          _sortField = LibrarySortField.date;
        case _SortMenuAction.size:
          _sortField = LibrarySortField.size;
        case _SortMenuAction.type:
          _sortField = LibrarySortField.type;
        case _SortMenuAction.ascending:
          _ascending = true;
          if (_sortField == LibrarySortField.defaultOrder) {
            _sortField = LibrarySortField.name;
          }
        case _SortMenuAction.descending:
          _ascending = false;
          if (_sortField == LibrarySortField.defaultOrder) {
            _sortField = LibrarySortField.name;
          }
        case _SortMenuAction.foldersFirst:
          _foldersFirst = !_foldersFirst;
          if (_sortField == LibrarySortField.defaultOrder) {
            _sortField = LibrarySortField.name;
          }
      }
    });
    _persistSettings();
  }

  void _setTypeFilter(FileFilter filter) {
    setState(() => _typeFilter = filter);
    _persistSettings();
  }

  void _toggleView() {
    setState(() => _grid = !_grid);
    _persistSettings();
  }

  List<Widget> _content(
    BuildContext context, {
    required AsyncValue<void> ready,
    required List<NodeRow> rows,
    required bool isRoot,
  }) {
    Widget message(String text) => SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(OrbitSpacing.six),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: OrbitColors.textSecondary),
            ),
          ),
        );

    final l10n = context.l10n;
    if (ready.hasError) {
      return [message(l10n.libraryVaultOpenFailed)];
    }
    if (ready.isLoading) {
      return [SliverToBoxAdapter(child: _loadingSkeleton())];
    }
    if (_firstError) {
      return [message(l10n.libraryLoadFailed)];
    }
    if (_firstLoading) {
      return [SliverToBoxAdapter(child: _loadingSkeleton())];
    }
    if (rows.isEmpty) {
      // The root home sections above already explain the empty vault, so
      // the folder empty state only renders inside folders.
      if (isRoot) {
        return [const SliverToBoxAdapter(child: SizedBox.shrink())];
      }
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: OrbitEmptyState(
              glyph: OrbitGlyph.folder,
              title: l10n.libraryEmptyTitle,
              body: l10n.libraryEmptyBody,
              secondaryLabel: l10n.libraryNewFolder,
              onSecondary: _newFolder,
            ),
          ),
        ),
      ];
    }
    if (_grid) {
      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            OrbitSpacing.page,
            OrbitSpacing.two,
            OrbitSpacing.page,
            OrbitSpacing.four,
          ),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 204,
              mainAxisSpacing: OrbitSpacing.three,
              crossAxisSpacing: OrbitSpacing.three,
              childAspectRatio: 0.92,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                _maybePrefetch(
                  loadedIndex: index,
                  loadedCount: _rows.length,
                  isLastVisible: index == rows.length - 1,
                );
                return _gridTile(
                  context,
                  rows[index],
                  _counts,
                  _sizes,
                );
              },
              childCount: rows.length,
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.only(bottom: OrbitSpacing.four),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              _maybePrefetch(
                loadedIndex: index,
                loadedCount: _rows.length,
                isLastVisible: index == rows.length - 1,
              );
              return _row(
                context,
                rows[index],
                _counts,
                _sizes,
                index: index,
                total: rows.length,
              );
            },
            childCount: rows.length,
          ),
        ),
      ),
    ];
  }

  Widget _loadingSkeleton() {
    return ExcludeSemantics(
      child: Padding(
        key: const ValueKey('library-loading-skeleton'),
        padding: const EdgeInsets.fromLTRB(
          OrbitSpacing.three,
          OrbitSpacing.two,
          OrbitSpacing.three,
          OrbitSpacing.four,
        ),
        child: Column(
          children: [
            for (var i = 0; i < 6; i++)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: OrbitSpacing.two,
                ),
                child: Row(
                  children: [
                    const OrbitSkeleton(
                      width: 44,
                      height: 44,
                      radius: OrbitRadii.tile,
                    ),
                    const SizedBox(width: OrbitSpacing.three),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          OrbitSkeleton(
                            width: 150.0 + (i % 3) * 24,
                            height: 12,
                          ),
                          const SizedBox(height: OrbitSpacing.two),
                          const OrbitSkeleton(width: 96, height: 10),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _busyIndicator(NodeRow row) {
    return Padding(
      padding: const EdgeInsets.all(OrbitSpacing.two),
      child: SizedBox(
        key: ValueKey('busy-${row.id}'),
        width: 18,
        height: 18,
        child: const CircularProgressIndicator(strokeWidth: 2),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    NodeRow row,
    Map<String, int> counts,
    Map<String, int> sizes, {
    required int index,
    required int total,
  }) {
    final theme = Theme.of(context);
    final folder = row.kind == NodeKind.folder.index;
    final selected = _selected.contains(row.id);
    final busy =
        _movingIds.contains(row.id) || _openingActionIds.contains(row.id);
    final isFirst = index == 0;
    final isLast = index == total - 1;
    final radius = BorderRadius.vertical(
      top: Radius.circular(isFirst ? CleanMetrics.cardRadius : 0.0),
      bottom: Radius.circular(isLast ? CleanMetrics.cardRadius : 0.0),
    );
    final rimColor = OrbitColors.homeCardBorder;
    Widget child = CustomPaint(
      foregroundPainter: _GroupedRowBorderPainter(
        color: rimColor,
        topRadius: isFirst ? CleanMetrics.cardRadius : 0.0,
        bottomRadius: isLast ? CleanMetrics.cardRadius : 0.0,
        isFirst: isFirst,
        isLast: isLast,
      ),
      child: AnimatedContainer(
        duration: orbitFade(context),
        decoration: BoxDecoration(
          color: selected
              ? OrbitColors.accentSoft.withOpacity(0.85)
              : OrbitColors.homeCard,
          borderRadius: radius,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => _openRow(row),
                onLongPress: () {
                  if (_selecting) {
                    _toggleSelected(row);
                  } else {
                    _enterSelection(row);
                  }
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 62),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      14,
                      9,
                      6,
                      9,
                    ),
                    child: Row(
                      children: [
                        if (_selecting) ...[
                          Checkbox(
                            key: ValueKey('select-check-${row.id}'),
                            value: selected,
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onChanged: (_) => _toggleSelected(row),
                          ),
                          const SizedBox(width: OrbitSpacing.one),
                        ],
                        _leadingTile(row, folder, size: 42),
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
                                  height: 1.28,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _subtitle(row, folder, counts, sizes),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: orbitTabularStyle(
                                  theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 12.5,
                                    color: OrbitColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!_selecting && busy)
                          _busyIndicator(row)
                        else ...[
                          if (!_selecting) _dragHandle(row),
                          if (!_selecting) _rowMenu(row),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              if (!isLast)
                CleanDivider(indent: 70, color: OrbitColors.homeCardDivider),
            ],
          ),
        ),
      ),
    );
    if (folder) {
      child = _folderDropTarget(row, child, borderRadius: radius);
    }
    return Padding(
      key: ValueKey('row-${row.id}'),
      padding: const EdgeInsets.symmetric(horizontal: OrbitSpacing.page),
      child: child,
    );
  }

  Widget _gridTile(
    BuildContext context,
    NodeRow row,
    Map<String, int> counts,
    Map<String, int> sizes,
  ) {
    final theme = Theme.of(context);
    final folder = row.kind == NodeKind.folder.index;
    final selected = _selected.contains(row.id);
    final busy =
        _movingIds.contains(row.id) || _openingActionIds.contains(row.id);
    final radius = BorderRadius.circular(20);
    Widget child = AnimatedContainer(
      key: ValueKey('grid-${row.id}'),
      duration: orbitFade(context),
      decoration: BoxDecoration(
        color: selected
            ? OrbitColors.accentSoft.withOpacity(0.85)
            : OrbitColors.settingsCard,
        borderRadius: radius,
        border: Border.all(
          color: selected ? OrbitColors.accent : OrbitColors.settingsCardBorder,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openRow(row),
          onLongPress: () {
            if (_selecting) {
              _toggleSelected(row);
            } else {
              _enterSelection(row);
            }
          },
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: LayoutBuilder(
                  builder: (context, tileConstraints) {
                    final narrow = tileConstraints.maxWidth < 126;
                    final tileSize = narrow ? 42.0 : 48.0;
                    final showDrag =
                        !_selecting && tileConstraints.maxWidth >= 142;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _leadingTile(row, folder, size: tileSize),
                            const Spacer(),
                            if (busy)
                              _busyIndicator(row)
                            else ...[
                              if (showDrag) _dragHandle(row, compact: true),
                              if (!_selecting) _rowMenu(row, compact: narrow),
                            ],
                          ],
                        ),
                        const SizedBox(height: OrbitSpacing.two),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Flexible(
                                child: Text(
                                  row.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _subtitle(row, folder, counts, sizes),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              if (_selecting)
                Positioned(
                  top: 6,
                  left: 6,
                  child: IgnorePointer(
                    child: SizedBox(
                      key: ValueKey('select-check-${row.id}'),
                      width: 22,
                      height: 22,
                      child: AnimatedSwitcher(
                        duration: orbitFade(context),
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(
                          scale: animation,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        ),
                        child: OrbitIcon(
                          selected ? OrbitGlyph.checkCircle : OrbitGlyph.circle,
                          key: ValueKey(selected),
                          color: selected
                              ? OrbitColors.accent
                              : OrbitColors.textSecondary,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (folder) {
      child = _folderDropTarget(row, child, borderRadius: radius);
    }
    return child;
  }

  Widget _folderDropTarget(
    NodeRow folder,
    Widget child, {
    BorderRadius? borderRadius,
  }) {
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) =>
          details.data.isNotEmpty && details.data != folder.id,
      onAcceptWithDetails: (details) => _moveDragged(details.data, folder),
      builder: (context, candidateData, rejectedData) {
        if (candidateData.isEmpty) return child;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius:
                borderRadius ?? BorderRadius.circular(OrbitRadii.large),
            border: Border.all(color: OrbitColors.accent, width: 1.5),
          ),
          child: child,
        );
      },
    );
  }

  Widget _dragHandle(NodeRow row, {bool compact = false}) {
    return Draggable<String>(
      key: ValueKey('drag-${row.id}'),
      data: row.id,
      onDragStarted: () {
        HapticFeedback.selectionClick();
      },
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: OrbitColors.surfaceRaised,
            borderRadius: BorderRadius.circular(OrbitRadii.small),
            border: Border.all(color: OrbitColors.accent),
          ),
          child: Text(
            row.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.35,
        child: OrbitIcon(OrbitGlyph.dragHandle, size: compact ? 16 : 18),
      ),
      child: Tooltip(
        message: context.l10n.libraryDragToMoveHint,
        child: Padding(
          padding: EdgeInsets.all(compact ? 1 : 2),
          child: OrbitIcon(
            OrbitGlyph.dragHandle,
            size: compact ? 15 : 16,
            color: OrbitColors.textSecondary.withOpacity(0.28),
          ),
        ),
      ),
    );
  }

  Future<void> _moveDragged(String draggedId, NodeRow folder) async {
    if (_movingIds.contains(draggedId)) return;
    final l10n = context.l10n;
    setState(() {
      _movingIds.add(draggedId);
      _movingIds.add(folder.id);
    });
    try {
      await ref.read(vaultServiceProvider).move(draggedId, folder.id);
      if (!mounted) return;
      HapticFeedback.selectionClick();
      _toast(l10n.libraryMovedToFolder(folder.name));
    } on VaultServiceException catch (error) {
      if (!mounted) return;
      _toast(
        error.message.isEmpty ? l10n.libraryMoveFailed : error.message,
      );
    } on Object {
      if (!mounted) return;
      _toast(l10n.libraryMoveFailed);
    } finally {
      if (mounted) {
        setState(() {
          _movingIds.remove(draggedId);
          _movingIds.remove(folder.id);
        });
      }
    }
  }

  Widget _leadingTile(NodeRow row, bool folder, {double size = 44}) {
    if (folder) {
      return ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: OrbitColors.homeCardIcon,
            borderRadius: BorderRadius.circular(OrbitRadii.tile),
            border: Border.all(color: OrbitColors.homeCardBorder),
          ),
          alignment: Alignment.center,
          child: OrbitIcon(
            OrbitGlyph.folder,
            size: size * 0.48,
            color: OrbitColors.textPrimary,
          ),
        ),
      );
    }
    return FileTile(
      nodeId: row.id,
      name: row.name,
      size: size,
      loadThumbnail: _loadThumbnail,
    );
  }

  Widget _rowMenu(NodeRow row, {bool compact = false}) {
    final l10n = context.l10n;
    return IconButton(
      key: ValueKey('menu-${row.id}'),
      tooltip: l10n.libraryMoreActionsTooltip(row.name),
      padding: compact ? EdgeInsets.zero : null,
      constraints:
          compact ? const BoxConstraints.tightFor(width: 34, height: 34) : null,
      icon: OrbitIcon(
        OrbitGlyph.more,
        size: 20,
        color: OrbitColors.textSecondary,
      ),
      onPressed: () => _openActions(row),
    );
  }

  Future<void> _openActions(NodeRow row) async {
    await openNodeActionSheet(
      context: context,
      ref: ref,
      messenger: _messenger,
      row: row,
      size: _sizes[row.id],
      itemCount: _counts[row.id],
      archiveParentId: _folderParentId,
      loadThumbnail: _loadThumbnail,
      onBusy: (busy) {
        if (!mounted) return;
        setState(() {
          if (busy) {
            _openingActionIds.add(row.id);
          } else {
            _openingActionIds.remove(row.id);
          }
        });
      },
    );
  }

  ValueChanged<bool> _selectionBusy(String name) {
    final key = ValueKey(name);
    return (busy) {
      if (!mounted) return;
      if (busy) {
        setState(() => _selectionBusyKey = key);
      } else if (_selectionBusyKey == key) {
        setState(() => _selectionBusyKey = null);
      }
    };
  }

  void _enterSelection(NodeRow row) {
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
    _messengerKey.currentState?.removeCurrentSnackBar();
    setState(() {
      _selecting = true;
      _selected.add(row.id);
      _selectionBusyKey = null;
    });
  }

  void _endSelection() {
    if (!mounted) return;
    if (_selecting || _selected.isNotEmpty || _selectionBusyKey != null) {
      setState(() {
        _selecting = false;
        _selected.clear();
        _selectionBusyKey = null;
      });
    }
  }

  void _toggleSelected(NodeRow row) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_selected.add(row.id)) _selected.remove(row.id);
    });
  }

  void _toggleSelectAll() {
    HapticFeedback.selectionClick();
    final visible = _displayRows();
    final allSelected = visible.isNotEmpty &&
        visible.every((row) => _selected.contains(row.id));
    setState(() {
      if (allSelected) {
        _selected.clear();
      } else {
        _selected.addAll([for (final row in visible) row.id]);
      }
    });
  }

  List<NodeRow> _selectedRows() => [
        for (final row in _rows)
          if (_selected.contains(row.id) && !_hiddenIds.contains(row.id)) row,
      ];

  List<SelectionAction> _selectionActions(BuildContext context) {
    final l10n = context.l10n;
    final rows = _selectedRows();
    final single = rows.length == 1;
    final allFavorite =
        rows.isNotEmpty && rows.every((row) => _favoriteIds.contains(row.id));
    return [
      if (single)
        SelectionAction(
          key: const ValueKey('selection-details'),
          icon: Icons.info_outline,
          glyph: OrbitGlyph.info,
          label: l10n.actionDetails,
          onTap: _showSelectionDetails,
        ),
      if (single && rows.first.kind == NodeKind.fileNode.index)
        SelectionAction(
          key: const ValueKey('selection-save-copy'),
          icon: Icons.download_outlined,
          glyph: OrbitGlyph.download,
          label: l10n.librarySaveCopy,
          onTap: _saveSelectionCopy,
        ),
      SelectionAction(
        key: const ValueKey('selection-move'),
        icon: Icons.drive_file_move_outlined,
        glyph: OrbitGlyph.move,
        label: l10n.actionMove,
        onTap: () => _moveSelection(moving: true),
      ),
      SelectionAction(
        key: const ValueKey('selection-copy'),
        icon: Icons.copy_outlined,
        glyph: OrbitGlyph.copy,
        label: l10n.actionCopy,
        onTap: () => _moveSelection(moving: false),
      ),
      SelectionAction(
        key: const ValueKey('selection-rename'),
        icon: Icons.edit_outlined,
        glyph: OrbitGlyph.edit,
        label: l10n.actionRename,
        onTap: _renameSelection,
      ),
      SelectionAction(
        key: const ValueKey('selection-share'),
        icon: Icons.ios_share_rounded,
        glyph: OrbitGlyph.share,
        label: l10n.actionShare,
        onTap: _shareSelection,
      ),
      SelectionAction(
        key: const ValueKey('selection-favorite'),
        icon: allFavorite ? Icons.star_rounded : Icons.star_border_rounded,
        glyph: OrbitGlyph.star,
        filledGlyph: allFavorite,
        label: l10n.actionFavorite,
        onTap: () => _favoriteSelection(allFavorite),
      ),
      SelectionAction(
        key: const ValueKey('selection-hide'),
        icon: Icons.archive_outlined,
        glyph: OrbitGlyph.archive,
        label: l10n.actionHide,
        onTap: _hideSelection,
      ),
      SelectionAction(
        key: const ValueKey('selection-compress'),
        icon: Icons.archive_outlined,
        glyph: OrbitGlyph.archive,
        label: l10n.actionCompress,
        onTap: _compressSelection,
      ),
      SelectionAction(
        key: const ValueKey('selection-delete'),
        icon: Icons.delete_outline,
        glyph: OrbitGlyph.trash,
        label: l10n.actionDelete,
        danger: true,
        onTap: _deleteSelection,
      ),
    ];
  }

  Future<void> _moveSelection({required bool moving}) async {
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    final outcome = await Navigator.of(context).push<MoveCopyOutcome>(
      OrbitPageRoute(
        builder: (_) => MoveCopyPicker(
          nodeIds: [for (final row in rows) row.id],
          moving: moving,
        ),
      ),
    );
    if (!mounted || outcome == null) return;
    if (outcome.success) {
      _endSelection();
      _toast(outcome.message);
    } else {
      _toast(outcome.message, bottomOffset: OrbitToast.barClearance);
    }
  }

  Future<void> _renameSelection() async {
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    if (rows.length == 1) {
      await renameNodeWithDialog(
        context,
        ref,
        _messenger,
        rows.single,
        onRenamed: () {
          if (mounted) _endSelection();
        },
        onBusy: _selectionBusy('selection-rename'),
        bottomOffset: OrbitToast.barClearance,
      );
      return;
    }
    final ok = await batchRenameNodes(
      context,
      ref,
      _messenger,
      rows,
      onBusy: _selectionBusy('selection-rename'),
      bottomOffset: OrbitToast.barClearance,
    );
    if (ok && mounted) _endSelection();
  }

  Future<void> _shareSelection() async {
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    final ok = await shareNodes(
      context,
      ref,
      _messenger,
      rows,
      onBusy: _selectionBusy('selection-share'),
      bottomOffset: OrbitToast.barClearance,
    );
    if (ok && mounted) _endSelection();
  }

  Future<void> _saveSelectionCopy() async {
    final rows = _selectedRows();
    if (rows.length != 1) return;
    await saveCopyNode(
      context,
      ref,
      _messenger,
      rows.single,
      onBusy: _selectionBusy('selection-save-copy'),
      bottomOffset: OrbitToast.barClearance,
    );
  }

  Future<void> _showSelectionDetails() async {
    final rows = _selectedRows();
    if (rows.length != 1) return;
    final row = rows.single;
    final location = await locationForParent(ref, row.parentId, context.l10n);
    if (!mounted) return;
    showDetailsSheet(
      context,
      row: row,
      size: _sizes[row.id],
      itemCount: _counts[row.id],
      location: location,
      loadThumbnail: _loadThumbnail,
    );
  }

  Future<void> _favoriteSelection(bool allFavorite) async {
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    await setFavoriteNodes(
      ref,
      _messenger,
      [for (final row in rows) row.id],
      !allFavorite,
      context.l10n,
      onBusy: _selectionBusy('selection-favorite'),
      bottomOffset: OrbitToast.barClearance,
    );
    if (mounted) _endSelection();
  }

  Future<void> _hideSelection() async {
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    final ok = await hideNodes(
      ref,
      _messenger,
      rows,
      context.l10n,
      onBusy: _selectionBusy('selection-hide'),
      bottomOffset: OrbitToast.barClearance,
    );
    if (ok && mounted) _endSelection();
  }

  Future<void> _compressSelection() async {
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    final ok = await compressNodes(
      ref,
      _messenger,
      rows,
      context.l10n,
      parentId: _folderParentId,
      onBusy: _selectionBusy('selection-compress'),
      bottomOffset: OrbitToast.barClearance,
    );
    if (ok && mounted) _endSelection();
  }

  Future<void> _deleteSelection() async {
    final rows = _selectedRows();
    if (rows.isEmpty) return;
    final ok = await deleteNodes(
      context,
      ref,
      _messenger,
      rows,
      onBusy: _selectionBusy('selection-delete'),
      bottomOffset: OrbitToast.barClearance,
    );
    if (ok && mounted) _endSelection();
  }

  String _subtitle(
    NodeRow row,
    bool folder,
    Map<String, int> counts,
    Map<String, int> sizes,
  ) {
    final l10n = context.l10n;
    if (folder) {
      final count = counts[row.id];
      if (count == null) return l10n.commonFolder;
      return l10n.itemsCount(count);
    }
    final size = sizes[row.id];
    final date = relativeDate(row.updatedPhysical, l10n: l10n);
    return size == null ? date : '${formatBytes(size)} · $date';
  }

  void _openRow(NodeRow row) {
    if (_selecting) {
      _toggleSelected(row);
      return;
    }
    HapticFeedback.selectionClick();
    if (row.kind == NodeKind.folder.index) {
      final path = ref.read(libraryPathProvider);
      ref.read(libraryPathProvider.notifier).state = [
        ...path,
        FolderCrumb(id: row.id, name: row.name),
      ];
    } else {
      _openFile(row);
    }
  }

  void _jumpTo(List<FolderCrumb> path, int index) {
    if (index >= path.length) return;
    if (_selecting) _endSelection();
    ref.read(libraryPathProvider.notifier).state = path.sublist(0, index);
  }

  Future<void> _openFolderById(String folderId) async {
    if (_selecting) _endSelection();
    final entries = await liveFolderPath(ref.read(databaseProvider), folderId);
    if (!mounted) return;
    if (entries.isEmpty) {
      _toast(context.l10n.libraryFolderUnavailable);
      return;
    }
    ref.read(libraryPathProvider.notifier).state = [
      for (final entry in entries) FolderCrumb(id: entry.id, name: entry.name),
    ];
  }

  void _playFolderTransition({required bool forward}) {
    if (!mounted) return;
    _folderOffsetTween.begin = Offset(forward ? 0.14 : -0.12, 0);
    if (MediaQuery.of(context).disableAnimations) {
      _folderTransition.value = 1.0;
      return;
    }
    _folderTransition.forward(from: 0.0);
  }

  Widget _wrapFolderTransition(Widget child) {
    return FadeTransition(
      opacity: _folderOpacity,
      child: SlideTransition(
        position: _folderOffset,
        child: child,
      ),
    );
  }

  void _openRootFolders() {
    if (_selecting) _endSelection();
    final path = ref.read(libraryPathProvider);
    if (path.isNotEmpty) {
      ref.read(libraryPathProvider.notifier).state = const [];
    }
    setState(() => _browsingRootFolders = true);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _playFolderTransition(forward: path.isEmpty);
  }

  void _openTrash() {
    if (_selecting) _endSelection();
    Navigator.of(context).push(
      OrbitPageRoute<void>(
        builder: (context) => const TrashScreen(),
      ),
    );
  }

  void _openHealth() {
    if (_selecting) _endSelection();
    Navigator.of(context).push(
      OrbitPageRoute<void>(
        builder: (context) => const HealthScreen(),
      ),
    );
  }

  void _goRoot() {
    if (_selecting) _endSelection();
    final wasBrowsing = _browsingRootFolders;
    if (_browsingRootFolders) setState(() => _browsingRootFolders = false);
    if (wasBrowsing && ref.read(libraryPathProvider).isEmpty) {
      _playFolderTransition(forward: false);
    }
    ref.read(libraryPathProvider.notifier).state = const [];
  }

  Future<void> _openFavorites() async {
    if (_selecting) _endSelection();
    final folderId = await Navigator.of(context).push<String>(
      OrbitPageRoute(builder: (context) => const FavoritesScreen()),
    );
    if (!mounted || folderId == null) return;
    await _openFolderById(folderId);
  }

  Future<void> _openHiddenItems() async {
    if (_selecting) _endSelection();
    final folderId = await Navigator.of(context).push<String>(
      OrbitPageRoute(builder: (context) => const HiddenItemsScreen()),
    );
    if (!mounted || folderId == null) return;
    await _openFolderById(folderId);
  }

  void _openStorage() {
    Navigator.of(context).push(
      OrbitPageRoute(builder: (context) => const StorageScreen()),
    );
  }

  void _openTags() {
    Navigator.of(context).push(
      OrbitPageRoute(builder: (context) => const TagsScreen()),
    );
  }

  void _openCategory(FileFilter filter) {
    if (_selecting) _endSelection();
    Navigator.of(context).push(
      OrbitPageRoute<void>(
        builder: (context) => CategoryScreen(filter: filter),
      ),
    );
  }

  void _openFile(NodeRow row, {String? heroTag}) {
    final images = [
      for (final candidate in _displayRows())
        if (candidate.kind == NodeKind.fileNode.index &&
            isThumbnailImageName(candidate.name))
          GalleryEntry(nodeId: candidate.id, name: candidate.name),
    ];
    final index = images.indexWhere((entry) => entry.nodeId == row.id);
    final gallery = index < 0 ? null : images;
    Navigator.of(context).push<bool>(
      OrbitPageRoute(
        builder: (context) => ViewerScreen(
          nodeId: row.id,
          name: row.name,
          gallery: gallery,
          initialIndex: index < 0 ? 0 : index,
          heroTag: heroTag,
        ),
      ),
    );
  }

  void _openRewind() {
    final path = ref.read(libraryPathProvider);
    Navigator.of(context).push(
      OrbitPageRoute(
        builder: (context) => RewindScreen(
          folderId: path.isEmpty ? null : path.last.id,
          folderName: path.isEmpty ? context.l10n.tabLibrary : path.last.name,
        ),
      ),
    );
  }

  Future<void> _importFile() async {
    if (_staging) return;
    final l10n = context.l10n;
    setState(() => _staging = true);
    try {
      List<PickedDocument>? native;
      try {
        native = await ref.read(orbitPickerProvider).pick();
      } on MissingPluginException {
        native = null;
      } on PlatformException {
        if (mounted) _toast(l10n.libraryFilePickerFailed);
        return;
      }
      if (!mounted) return;
      if (native != null) {
        await _enqueueNativeDocuments(native, l10n);
        return;
      }
      FilePickerResult? result;
      try {
        result = await FilePicker.platform.pickFiles(
          withData: false,
          allowMultiple: true,
        );
      } on Object {
        if (mounted) _toast(l10n.libraryFilePickerFailed);
        return;
      }
      if (!mounted) return;
      await _enqueuePickedFiles(result, l10n);
    } finally {
      if (mounted) setState(() => _staging = false);
    }
  }

  Future<void> _enqueueNativeDocuments(
    List<PickedDocument> documents,
    AppLocalizations l10n,
  ) async {
    if (documents.isEmpty) return;
    final path = ref.read(libraryPathProvider);
    final parentId = path.isEmpty ? null : path.last.id;
    final queue = ref.read(transferQueueProvider);
    var added = 0;
    String? firstFailure;
    for (final document in documents) {
      try {
        final stagedPath = document.stagedPath;
        if (stagedPath != null) {
          await queue.enqueueUpload(
            parentId: parentId,
            name: document.name,
            source: File(stagedPath),
            stageInBackground: true,
            moveSource: true,
          );
        } else {
          await queue.enqueuePickedUri(
            parentId: parentId,
            name: document.name,
            uri: document.uri,
            size: document.size,
          );
        }
        added++;
      } on VaultServiceException catch (error) {
        firstFailure ??= error.message;
      } on StateError catch (error) {
        firstFailure ??= error.message.toString();
      } on Object {
        firstFailure ??= l10n.shareAddFailed;
      }
    }
    _finishImport(added, documents.length, firstFailure, l10n);
  }

  Future<void> _enqueuePickedFiles(
    FilePickerResult? result,
    AppLocalizations l10n,
  ) async {
    final picked = [
      for (final file in result?.files ?? const <PlatformFile>[])
        if (file.path != null) file,
    ];
    if (picked.isEmpty) {
      if (result != null && result.files.isNotEmpty) {
        _toast(l10n.libraryCouldNotReadFile);
      }
      return;
    }
    final path = ref.read(libraryPathProvider);
    final parentId = path.isEmpty ? null : path.last.id;
    final queue = ref.read(transferQueueProvider);
    var added = 0;
    String? firstFailure;
    for (final file in picked) {
      try {
        await queue.enqueueUpload(
          parentId: parentId,
          name: file.name,
          source: File(file.path!),
          stageInBackground: true,
          moveSource: true,
        );
        added++;
      } on VaultServiceException catch (error) {
        firstFailure ??= error.message;
      } on StateError catch (error) {
        firstFailure ??= error.message.toString();
      } on Object {
        firstFailure ??= l10n.shareAddFailed;
      }
    }
    _finishImport(added, picked.length, firstFailure, l10n);
  }

  void _finishImport(
    int added,
    int total,
    String? firstFailure,
    AppLocalizations l10n,
  ) {
    if (!mounted) return;
    if (added == 0) {
      _toast(
        firstFailure == null || firstFailure.isEmpty
            ? l10n.shareAddFailed
            : firstFailure,
      );
      return;
    }
    HapticFeedback.mediumImpact();
    final message = added == 1
        ? l10n.addedToTransfers
        : added == total
            ? l10n.libraryAddedFiles(added)
            : l10n.libraryAddedSomeFiles(added, total);
    final combined = firstFailure == null
        ? message
        : '$message ${firstFailure.isEmpty ? l10n.shareAddFailed : firstFailure}';
    _toast(
      combined,
      actionLabel: l10n.actionView,
      onAction: () {
        ref.read(transfersOpenProvider.notifier).state = true;
      },
    );
  }

  Future<void> _newFolder() async {
    final l10n = context.l10n;
    final path = ref.read(libraryPathProvider);
    final parentId = path.isEmpty ? null : path.last.id;
    final created = await showNewFolderDialog(
      context: context,
      onCreate: (name) =>
          ref.read(vaultServiceProvider).createFolder(parentId, name),
    );
    if (!created || !mounted) return;
    if (parentId == null && !_browsingRootFolders) {
      _toast(
        l10n.libraryFolderCreated,
        actionLabel: l10n.actionView,
        onAction: _openRootFolders,
      );
    } else {
      _toast(l10n.libraryFolderCreated);
    }
  }
}

class _GroupedRowBorderPainter extends CustomPainter {
  const _GroupedRowBorderPainter({
    required this.color,
    required this.topRadius,
    required this.bottomRadius,
    required this.isFirst,
    required this.isLast,
  });

  final Color color;
  final double topRadius;
  final double bottomRadius;
  final bool isFirst;
  final bool isLast;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    const inset = 0.5;
    const left = inset;
    const top = inset;
    final right = size.width - inset;
    final bottom = size.height - inset;

    if (isFirst && isLast) {
      final rrect = RRect.fromLTRBAndCorners(
        left,
        top,
        right,
        bottom,
        topLeft: Radius.circular(topRadius),
        topRight: Radius.circular(topRadius),
        bottomLeft: Radius.circular(bottomRadius),
        bottomRight: Radius.circular(bottomRadius),
      );
      canvas.drawRRect(rrect, paint);
      return;
    }

    final path = Path();
    if (isFirst) {
      final r = topRadius.clamp(0.0, size.height / 2);
      path
        ..moveTo(left, size.height)
        ..lineTo(left, top + r)
        ..arcToPoint(
          Offset(left + r, top),
          radius: Radius.circular(r),
        )
        ..lineTo(right - r, top)
        ..arcToPoint(
          Offset(right, top + r),
          radius: Radius.circular(r),
        )
        ..lineTo(right, size.height);
    } else if (isLast) {
      final r = bottomRadius.clamp(0.0, size.height / 2);
      path
        ..moveTo(left, 0)
        ..lineTo(left, bottom - r)
        ..arcToPoint(
          Offset(left + r, bottom),
          radius: Radius.circular(r),
          clockwise: false,
        )
        ..lineTo(right - r, bottom)
        ..arcToPoint(
          Offset(right, bottom - r),
          radius: Radius.circular(r),
          clockwise: false,
        )
        ..lineTo(right, 0);
    } else {
      path
        ..moveTo(left, 0)
        ..lineTo(left, size.height)
        ..moveTo(right, 0)
        ..lineTo(right, size.height);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_GroupedRowBorderPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.topRadius != topRadius ||
      oldDelegate.bottomRadius != bottomRadius ||
      oldDelegate.isFirst != isFirst ||
      oldDelegate.isLast != isLast;
}

Widget _buildHomeSectionHeader(
  BuildContext context,
  String title, {
  VoidCallback? onViewAll,
}) {
  final theme = Theme.of(context);
  return Padding(
    padding: EdgeInsets.fromLTRB(
      OrbitSpacing.page,
      OrbitSpacing.four,
      onViewAll != null ? OrbitSpacing.page - 6 : OrbitSpacing.page,
      OrbitSpacing.two,
    ),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.0,
                color: OrbitColors.textSecondary,
              ),
            ),
          ),
        ),
        if (onViewAll != null)
          InkWell(
            key: const ValueKey('home-recent-view-all'),
            borderRadius: BorderRadius.circular(OrbitRadii.full),
            onTap: onViewAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                widthFactor: 1,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.l10n.homeViewAll,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: OrbitColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      OrbitIcon(
                        OrbitGlyph.chevronRight,
                        size: 15,
                        color: OrbitColors.textSecondary.withOpacity(0.8),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _RecentSection extends ConsumerWidget {
  const _RecentSection({
    required this.loadThumbnail,
    required this.onOpenFile,
    required this.onViewAll,
  });

  final ThumbnailLoader loadThumbnail;
  final void Function(NodeRow row, {String? heroTag}) onOpenFile;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final files = ref.watch(recentFilesProvider);
    final hidden =
        ref.watch(nodeHiddenIdsProvider).valueOrNull ?? const <String>{};
    final loaded = files.valueOrNull ?? const <NodeRow>[];
    final rows = [
      for (final row in loaded)
        if (!hidden.contains(row.id)) row,
    ].take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHomeSectionHeader(
          context,
          l10n.tabRecent,
          onViewAll: onViewAll,
        ),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              OrbitSpacing.page,
              OrbitSpacing.one,
              OrbitSpacing.page,
              OrbitSpacing.two,
            ),
            child: Row(
              children: [
                OrbitIcon(
                  OrbitGlyph.recent,
                  size: 24,
                  color: OrbitColors.textSecondary,
                ),
                const SizedBox(width: OrbitSpacing.three),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.recentEmptyTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.recentEmptyBody,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: OrbitColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: OrbitSpacing.one),
            child: _RecentCarousel(
              rows: rows,
              loadThumbnail: loadThumbnail,
              onOpenFile: onOpenFile,
            ),
          ),
      ],
    );
  }
}

Widget _buildRecentCard(
  BuildContext context,
  NodeRow row, {
  required double width,
  required double height,
  required double cornerRadius,
  required ThumbnailLoader loadThumbnail,
  required void Function(NodeRow row, {String? heroTag}) onOpenFile,
  required Widget label,
}) {
  final isVideo = matchesFileFilter(row.name, FileFilter.videos);
  final isImage = matchesFileFilter(row.name, FileFilter.images);
  final radius = BorderRadius.all(Radius.circular(cornerRadius));
  return OrbitPressable(
    key: ValueKey('home-recent-${row.id}'),
    borderRadius: radius,
    semanticLabel: row.name,
    onTap: () => onOpenFile(
      row,
      heroTag: isThumbnailImageName(row.name) ? 'home-recent-${row.id}' : null,
    ),
    child: SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: OrbitColors.homeCard),
          ExcludeSemantics(
            child: ThumbnailImage(
              nodeId: row.id,
              name: row.name,
              width: width,
              height: height,
              borderRadius: cornerRadius,
              loadThumbnail: loadThumbnail,
              heroTag: 'home-recent-${row.id}',
            ),
          ),
          if (OrbitColors.isDark && !isImage && !isVideo)
            IgnorePointer(
              child: ColoredBox(color: Colors.black.withOpacity(0.10)),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 68,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.72),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 11,
            child: ExcludeSemantics(child: label),
          ),
        ],
      ),
    ),
  );
}

/// Material 3 multi-browse style horizontal carousel for Home's Recent strip.
/// Cards approaching the leading or trailing viewport edge smoothly narrow
/// into rounded pills while their inner imagery stays un-squished with a
/// subtle parallax shift. Snaps gently to item slots and collapses to a plain
/// horizontal row when reduced motion is enabled.
class _RecentCarousel extends StatefulWidget {
  const _RecentCarousel({
    required this.rows,
    required this.loadThumbnail,
    required this.onOpenFile,
  });

  final List<NodeRow> rows;
  final ThumbnailLoader loadThumbnail;
  final void Function(NodeRow row, {String? heroTag}) onOpenFile;

  @override
  State<_RecentCarousel> createState() => _RecentCarouselState();
}

class _RecentCarouselState extends State<_RecentCarousel> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Text _labelText(BuildContext context, String name) {
    return Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            height: 1.2,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    return LayoutBuilder(
      builder: (context, constraints) {
        const edgePadding = OrbitSpacing.page;
        const gap = 8.0;
        const maxRadius = 22.0;
        final viewportWidth = constraints.maxWidth;
        final usable = math.max(0.0, viewportWidth - 2 * edgePadding);
        final double largeExtent;
        final double cardHeight;
        if (viewportWidth > 520) {
          largeExtent = 168.0;
          cardHeight = 190.0;
        } else if (viewportWidth >= 380) {
          largeExtent = ((usable - 2 * gap - 38.0) / 2).clamp(146.0, 172.0);
          cardHeight = 180.0;
        } else if (viewportWidth >= 340) {
          largeExtent = ((usable - 2 * gap - 32.0) / 2).clamp(134.0, 152.0);
          cardHeight = 172.0;
        } else {
          largeExtent = ((usable - 2 * gap - 24.0) / 2).clamp(118.0, 140.0);
          cardHeight = 162.0;
        }
        final itemStride = largeExtent + gap;
        final rows = widget.rows;

        if (disableAnimations || rows.length <= 2) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: edgePadding,
              vertical: 2,
            ),
            child: Row(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(maxRadius),
                      border: Border.all(color: OrbitColors.homeCardBorder),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(maxRadius),
                      child: _buildRecentCard(
                        context,
                        rows[i],
                        width: largeExtent,
                        height: cardHeight,
                        cornerRadius: maxRadius,
                        loadThumbnail: widget.loadThumbnail,
                        onOpenFile: widget.onOpenFile,
                        label: _labelText(context, rows[i].name),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }

        const leftClip = edgePadding;
        final rightClip = viewportWidth - edgePadding;
        final maxScroll = math.max(
          0.0,
          (rows.length - 1) * itemStride +
              largeExtent +
              2 * edgePadding -
              viewportWidth,
        );
        final contentWidth = viewportWidth + maxScroll;
        final physics = _RecentCarouselSnapPhysics(
          itemStride: itemStride,
          parent: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
        );

        // Hoist static card widgets (including ThumbnailImage) outside the
        // scroll AnimatedBuilder so scrolling never rebuilds or re-fetches
        // thumbnails. Only the label opacity leaf listens to scroll ticks.
        final cachedCards = [
          for (var i = 0; i < rows.length; i++)
            RepaintBoundary(
              child: _buildRecentCard(
                context,
                rows[i],
                width: largeExtent,
                height: cardHeight,
                cornerRadius: maxRadius,
                loadThumbnail: widget.loadThumbnail,
                onOpenFile: widget.onOpenFile,
                label: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, labelChild) {
                    final scrollOffset = _controller.hasClients
                        ? _controller.offset.clamp(0.0, maxScroll)
                        : 0.0;
                    final rawLeft = edgePadding + i * itemStride - scrollOffset;
                    final visLeft = math.max(rawLeft, leftClip);
                    final visRight = math.min(rawLeft + largeExtent, rightClip);
                    final visWidth = visRight - visLeft;
                    final labelOpacity =
                        ((visWidth - 78.0) / 40.0).clamp(0.0, 1.0);
                    return Opacity(
                      opacity: labelOpacity >= 0.999 ? 1.0 : labelOpacity,
                      child: labelChild,
                    );
                  },
                  child: _labelText(context, rows[i].name),
                ),
              ),
            ),
        ];

        return SizedBox(
          height: cardHeight + 4,
          child: SingleChildScrollView(
            key: const ValueKey('home-recent-carousel'),
            controller: _controller,
            scrollDirection: Axis.horizontal,
            physics: physics,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final offset = _controller.hasClients
                    ? _controller.offset.clamp(0.0, maxScroll)
                    : 0.0;
                return SizedBox(
                  width: contentWidth,
                  height: cardHeight + 4,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var i = 0; i < rows.length; i++)
                        _buildSlot(
                          index: i,
                          row: rows[i],
                          card: cachedCards[i],
                          offset: offset,
                          edgePadding: edgePadding,
                          itemStride: itemStride,
                          largeExtent: largeExtent,
                          cardHeight: cardHeight,
                          leftClip: leftClip,
                          rightClip: rightClip,
                          maxRadius: maxRadius,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildSlot({
    required int index,
    required NodeRow row,
    required Widget card,
    required double offset,
    required double edgePadding,
    required double itemStride,
    required double largeExtent,
    required double cardHeight,
    required double leftClip,
    required double rightClip,
    required double maxRadius,
  }) {
    final rawLeft = edgePadding + index * itemStride - offset;
    final rawRight = rawLeft + largeExtent;
    final visLeft = math.max(rawLeft, leftClip);
    final visRight = math.min(rawRight, rightClip);
    final visWidth = visRight - visLeft;
    final hidden = visWidth <= 1.0;
    final clampedWidth = hidden ? largeExtent : visWidth;
    final cornerRadius = hidden ? maxRadius : math.min(maxRadius, visWidth / 2);
    final rawOpacity = hidden ? 0.0 : (visWidth / 24.0).clamp(0.0, 1.0);
    // Keep exact 1.0 so RenderOpacity skips saveLayer on fully visible cards
    // without remounting ThumbnailImage across the threshold.
    final cardOpacity = rawOpacity >= 0.999 ? 1.0 : rawOpacity;
    final fullCenter = rawLeft + largeExtent / 2;
    final visCenter = (visLeft + visRight) / 2;
    final parallax = (visCenter - fullCenter) * 0.35;
    final minInnerLeft = math.min(0.0, clampedWidth - largeExtent);
    final centeredInnerLeft = (clampedWidth - largeExtent) / 2;
    final innerLeft =
        hidden ? 0.0 : (centeredInnerLeft + parallax).clamp(minInnerLeft, 0.0);

    return Positioned(
      key: ValueKey('recent-slot-${row.id}'),
      left: hidden ? 0.0 : offset + visLeft,
      top: 2,
      width: clampedWidth,
      height: cardHeight,
      child: Offstage(
        offstage: hidden,
        child: Opacity(
          opacity: cardOpacity,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(cornerRadius),
              border: Border.all(color: OrbitColors.homeCardBorder),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(cornerRadius),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned(
                    left: innerLeft,
                    top: 0,
                    width: largeExtent,
                    height: cardHeight,
                    child: card,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentCarouselSnapPhysics extends ScrollPhysics {
  const _RecentCarouselSnapPhysics({
    required this.itemStride,
    super.parent,
  });

  final double itemStride;

  @override
  _RecentCarouselSnapPhysics applyTo(ScrollPhysics? ancestor) {
    return _RecentCarouselSnapPhysics(
      itemStride: itemStride,
      parent: buildParent(ancestor),
    );
  }

  double _targetPixels(
    ScrollMetrics position,
    Tolerance tolerance,
    double velocity,
  ) {
    var page = position.pixels / itemStride;
    if (velocity < -tolerance.velocity) {
      page -= 0.45;
    } else if (velocity > tolerance.velocity) {
      page += 0.45;
    }
    final snapped = page.roundToDouble() * itemStride;
    return snapped.clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final target = _targetPixels(position, tolerance, velocity);
    if (target == position.pixels) return null;
    return ScrollSpringSimulation(
      OrbitMotion.springGentle,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}

class _DismissibleDrawerPanel extends StatefulWidget {
  const _DismissibleDrawerPanel({
    required this.onDismiss,
    required this.child,
  });

  final VoidCallback onDismiss;
  final Widget child;

  @override
  State<_DismissibleDrawerPanel> createState() =>
      _DismissibleDrawerPanelState();
}

class _DismissibleDrawerPanelState extends State<_DismissibleDrawerPanel> {
  double _dragX = 0.0;
  bool _dismissing = false;

  void _onDragUpdate(DragUpdateDetails details) {
    if (_dismissing) return;
    final next = (_dragX + details.delta.dx).clamp(-320.0, 0.0);
    if (next == _dragX) return;
    setState(() => _dragX = next);
  }

  void _onDragEnd(DragEndDetails details) {
    if (_dismissing) return;
    final vx = details.velocity.pixelsPerSecond.dx;
    if (_dragX < -72 || vx < -420) {
      _dismissing = true;
      widget.onDismiss();
      return;
    }
    setState(() => _dragX = 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      onHorizontalDragCancel: () {
        if (!_dismissing && _dragX != 0.0) setState(() => _dragX = 0.0);
      },
      child: AnimatedContainer(
        duration: _dragX == 0.0
            ? OrbitMotion.duration(context, OrbitMotion.fast)
            : Duration.zero,
        curve: OrbitMotion.emphasizedDecelerate,
        transform: Matrix4.translationValues(_dragX, 0, 0),
        child: widget.child,
      ),
    );
  }
}
