import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core_models/models.dart';
import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../viewer/viewer_screen.dart';
import 'favorites_store.dart';

/// Lists archived nodes with tap-to-open and a one-tap Unarchive action.
/// Folder rows pop with the folder id so the Library can open it.
class HiddenItemsScreen extends ConsumerStatefulWidget {
  const HiddenItemsScreen({super.key});

  @override
  ConsumerState<HiddenItemsScreen> createState() => _HiddenItemsScreenState();
}

class _HiddenItemsScreenState extends ConsumerState<HiddenItemsScreen> {
  StreamSubscription<List<NodeRow>>? _nodesSub;
  List<NodeRow> _nodes = const [];
  var _nodesLoaded = false;
  final Set<String> _unhiding = <String>{};

  bool get _loaded => _nodesLoaded;

  @override
  void initState() {
    super.initState();
    final db = ref.read(databaseProvider);
    _nodesSub = db.watchHiddenNodes().listen((rows) {
      if (!mounted) return;
      setState(() {
        _nodes = rows;
        _nodesLoaded = true;
      });
    });
  }

  @override
  void dispose() {
    _nodesSub?.cancel();
    super.dispose();
  }

  void _openRow(NodeRow row) {
    HapticFeedback.selectionClick();
    if (row.kind == NodeKind.folder.index) {
      Navigator.of(context).pop(row.id);
      return;
    }
    Navigator.of(context).push(
      OrbitPageRoute<void>(
        builder: (context) => ViewerScreen(nodeId: row.id, name: row.name),
      ),
    );
  }

  Future<void> _unhide(NodeRow row) async {
    if (_unhiding.contains(row.id)) return;
    HapticFeedback.selectionClick();
    final l10n = context.l10n;
    setState(() => _unhiding.add(row.id));
    try {
      await HiddenStore(ref.read(databaseProvider)).show(row.id);
      if (!mounted) return;
      OrbitToast.show(context, l10n.hiddenItemShown(row.name));
    } on Object {
      if (mounted) OrbitToast.show(context, l10n.hiddenUnhideFailed);
    } finally {
      if (mounted) setState(() => _unhiding.remove(row.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final loadThumbnail = ref.read(vaultServiceProvider).thumbnailEntryFor;
    final items = _nodes;
    return CleanPageScaffold(
      key: const ValueKey('hidden-items-screen'),
      title: l10n.hiddenItemsTitle,
      body: !_loaded
          ? const Center(
              child: OrbitLoadingBlock(key: ValueKey('hidden-loading')),
            )
          : items.isEmpty
              ? CleanEmptyCard(
                  key: const ValueKey('hidden-empty'),
                  glyph: OrbitGlyph.archive,
                  title: l10n.hiddenEmptyTitle,
                  body: l10n.hiddenEmptyBody,
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final inset = cleanContentInset(constraints.maxWidth);
                    return CustomScrollView(
                      key: const ValueKey('hidden-content'),
                      slivers: [
                        CleanSliverList(
                          padding: EdgeInsets.fromLTRB(
                            OrbitSpacing.page + inset,
                            4,
                            OrbitSpacing.page + inset,
                            36,
                          ),
                          dividerIndent: 74,
                          itemCount: items.length,
                          itemBuilder: (context, index) => _row(
                            context,
                            items[index],
                            loadThumbnail,
                          ),
                        ),
                      ],
                    );
                  },
                ),
    );
  }

  Widget _row(
    BuildContext context,
    NodeRow row,
    ThumbnailLoader loadThumbnail,
  ) {
    final l10n = context.l10n;
    final folder = row.kind == NodeKind.folder.index;
    final unhiding = _unhiding.contains(row.id);
    return Material(
      key: ValueKey('hidden-item-${row.id}'),
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => _openRow(row),
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(minHeight: CleanMetrics.rowMinHeight + 2),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              CleanMetrics.rowHorizontalPadding - 2,
              10,
              OrbitSpacing.two,
              10,
            ),
            child: Row(
              children: [
                if (folder)
                  TypeTile(name: row.name, folder: true, size: 44)
                else
                  FileTile(
                    nodeId: row.id,
                    name: row.name,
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
                        row.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: OrbitColors.textPrimary,
                                ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        folder ? l10n.commonFolder : l10n.hiddenItemSubtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: OrbitColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: OrbitSpacing.two),
                TextButton(
                  key: ValueKey('unhide-${row.id}'),
                  onPressed: unhiding ? null : () => _unhide(row),
                  child: unhiding
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.hiddenUnhideButton),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
