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

/// Lists live favorites with a one-tap unfavorite action. Folder rows pop
/// with the folder id so the Library can open it.
class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  StreamSubscription<List<NodeRow>>? _favoritesSub;
  List<NodeRow> _nodes = const [];
  var _loaded = false;
  final Set<String> _removing = <String>{};

  @override
  void initState() {
    super.initState();
    _favoritesSub =
        ref.read(databaseProvider).watchFavoriteNodes().listen((rows) {
      if (!mounted) return;
      final sorted = [...rows]..sort((a, b) {
          final byKind = a.kind.compareTo(b.kind);
          if (byKind != 0) return byKind;
          final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          return byName != 0 ? byName : a.id.compareTo(b.id);
        });
      setState(() {
        _nodes = sorted;
        _loaded = true;
      });
    });
  }

  @override
  void dispose() {
    _favoritesSub?.cancel();
    super.dispose();
  }

  Future<void> _removeFavorite(NodeRow row) async {
    if (_removing.contains(row.id)) return;
    HapticFeedback.selectionClick();
    final l10n = context.l10n;
    setState(() => _removing.add(row.id));
    try {
      await FavoritesStore(ref.read(databaseProvider)).removeFavorite(row.id);
      if (!mounted) return;
      OrbitToast.show(context, l10n.favoriteRemoved);
    } on Object {
      if (mounted) OrbitToast.show(context, l10n.favoriteUpdateFailed);
    } finally {
      if (mounted) setState(() => _removing.remove(row.id));
    }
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

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final loadThumbnail = ref.read(vaultServiceProvider).thumbnailEntryFor;
    final items = _nodes;
    return CleanPageScaffold(
      key: const ValueKey('favorites-screen'),
      title: l10n.favoritesTitle,
      body: !_loaded
          ? const Center(
              child: OrbitLoadingBlock(key: ValueKey('favorites-loading')),
            )
          : items.isEmpty
              ? CleanEmptyCard(
                  key: const ValueKey('favorites-empty'),
                  glyph: OrbitGlyph.star,
                  title: l10n.favoritesEmptyTitle,
                  body: l10n.favoritesEmptyBody,
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final inset = cleanContentInset(constraints.maxWidth);
                    return CustomScrollView(
                      key: const ValueKey('favorites-content'),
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
    final removing = _removing.contains(row.id);
    return Material(
      key: ValueKey('favorite-item-${row.id}'),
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
                        folder ? l10n.commonFolder : l10n.commonFile,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: OrbitColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                MergeSemantics(
                  child: Semantics(
                    identifier: 'favorite-remove-${row.id}',
                    label: l10n.favoriteRemove,
                    button: true,
                    child: IconButton(
                      key: ValueKey('favorite-remove-${row.id}'),
                      tooltip: l10n.favoriteRemove,
                      onPressed: removing ? null : () => _removeFavorite(row),
                      icon: removing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const OrbitIcon(
                              OrbitGlyph.star,
                              size: 21,
                              filled: true,
                            ),
                      color: OrbitColors.accent,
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
}
