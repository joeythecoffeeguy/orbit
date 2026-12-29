import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core_models/models.dart';
import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../ocr/tagging.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/format.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../viewer/gallery_entry.dart';
import '../viewer/viewer_screen.dart';
import 'library_file_actions.dart' show vaultLocationFor;

class TagsScreen extends ConsumerStatefulWidget {
  const TagsScreen({super.key});

  @override
  ConsumerState<TagsScreen> createState() => _TagsScreenState();
}

class _TaggedFile {
  const _TaggedFile({
    required this.row,
    required this.location,
    this.size,
  });

  final NodeRow row;
  final String location;
  final int? size;
}

class _TagsScreenState extends ConsumerState<TagsScreen> {
  final _searchController = TextEditingController();
  late Stream<List<TagCount>> _tagsStream;
  var _query = '';
  final Map<String, String> _busy = <String, String>{};
  final Set<String> _confirming = <String>{};

  @override
  void initState() {
    super.initState();
    _tagsStream = ref.read(databaseProvider).watchAllTags();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reloadTags() {
    setState(() {
      _tagsStream = ref.read(databaseProvider).watchAllTags();
    });
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  Future<void> _renameTag(TagCount tag) async {
    if (_busy.containsKey(tag.tag) ||
        _confirming.contains('rename:${tag.tag}')) {
      return;
    }
    final l10n = context.l10n;
    final oldTag = tag.tag;
    var edited = oldTag;
    _confirming.add('rename:$oldTag');
    final renamed = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.tagsRenameTitle),
        content: TextFormField(
          key: const ValueKey('tag-rename-field'),
          initialValue: oldTag,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(labelText: l10n.tagsTagNameLabel),
          onChanged: (value) => edited = value,
          onFieldSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const ValueKey('tag-rename-save'),
            onPressed: () => Navigator.of(dialogContext).pop(edited),
            child: Text(l10n.actionRename),
          ),
        ],
      ),
    );
    _confirming.remove('rename:$oldTag');
    if (renamed == null || !mounted) return;
    final normalized = normalizeTag(renamed);
    if (normalized.isEmpty) {
      OrbitToast.show(context, l10n.tagsNameEmpty);
      return;
    }
    setState(() => _busy[oldTag] = 'rename');
    try {
      final changed =
          await ref.read(databaseProvider).renameTag(oldTag, normalized);
      if (!mounted) return;
      OrbitToast.show(
        context,
        changed > 0 ? l10n.tagsRenamed : l10n.tagsNothingToRename,
      );
      _reloadTags();
    } on ArgumentError {
      if (mounted) OrbitToast.show(context, l10n.tagsNameEmpty);
    } on Object {
      if (mounted) OrbitToast.show(context, l10n.tagsRenameFailed);
    } finally {
      if (mounted) setState(() => _busy.remove(oldTag));
    }
  }

  Future<void> _deleteTag(TagCount tag) async {
    if (_busy.containsKey(tag.tag) ||
        _confirming.contains('delete:${tag.tag}')) {
      return;
    }
    final l10n = context.l10n;
    _confirming.add('delete:${tag.tag}');
    final confirmed = await OrbitConfirmDialog.show(
      context,
      key: const ValueKey('tag-delete-dialog'),
      confirmKey: const ValueKey('tag-delete-confirm'),
      cancelKey: const ValueKey('tag-delete-cancel'),
      title: l10n.tagsDeleteConfirmTitle,
      body: l10n.tagsDeleteConfirmBody(l10n.filesCount(tag.count)),
      confirmLabel: l10n.actionDelete,
      destructive: true,
    );
    _confirming.remove('delete:${tag.tag}');
    if (!confirmed || !mounted) return;
    setState(() => _busy[tag.tag] = 'delete');
    try {
      await ref.read(databaseProvider).deleteTag(tag.tag);
      if (!mounted) return;
      OrbitToast.show(context, l10n.tagsDeleted);
      _reloadTags();
    } on Object {
      if (mounted) OrbitToast.show(context, l10n.tagsDeleteFailed);
    } finally {
      if (mounted) setState(() => _busy.remove(tag.tag));
    }
  }

  Future<List<_TaggedFile>> _loadTagFiles(
    String rawTag,
    AppLocalizations l10n,
  ) async {
    final db = ref.read(databaseProvider);
    final rows = await db.liveNodesByTag(rawTag);
    final byId = await db.ancestorNodesFor(rows.map((row) => row.parentId));
    final fileIds = [
      for (final row in rows)
        if (row.kind == NodeKind.fileNode.index) row.id,
    ];
    final sizes = fileIds.isEmpty
        ? const <String, int>{}
        : await db.watchLatestSizesOf(fileIds).first;
    return [
      for (final row in rows)
        _TaggedFile(
          row: row,
          location: vaultLocationFor(row.parentId, byId, l10n),
          size: sizes[row.id],
        ),
    ];
  }

  void _openTag(TagCount tag) {
    final l10n = context.l10n;
    final future = _loadTagFiles(tag.tag, l10n);
    final loadThumbnail = ref.read(vaultServiceProvider).thumbnailEntryFor;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              OrbitSpacing.four,
              OrbitSpacing.four,
              OrbitSpacing.four,
              OrbitSpacing.four,
            ),
            child: Column(
              key: const ValueKey('tag-files-sheet'),
              mainAxisSize: MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tagsFilesSheetTitle(tag.tag),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: OrbitSpacing.one),
                Text(
                  l10n.filesCount(tag.count),
                  style: orbitTabularStyle(
                    Theme.of(sheetContext).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: OrbitSpacing.three),
                Expanded(
                  child: FutureBuilder<List<_TaggedFile>>(
                    future: future,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Padding(
                          key: const ValueKey('tag-files-error'),
                          padding: const EdgeInsets.all(OrbitSpacing.four),
                          child: Text(l10n.tagsFilesLoadFailed),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(
                          child: OrbitLoadingBlock(
                            key: ValueKey('tag-files-loading'),
                          ),
                        );
                      }
                      final files = snapshot.data!;
                      if (files.isEmpty) {
                        return Padding(
                          key: const ValueKey('tag-files-empty'),
                          padding: const EdgeInsets.all(OrbitSpacing.four),
                          child: Text(l10n.tagsFilesEmpty),
                        );
                      }
                      final images = <GalleryEntry>[
                        for (final file in files)
                          if (file.row.kind == NodeKind.fileNode.index &&
                              matchesFileFilter(
                                file.row.name,
                                FileFilter.images,
                              ))
                            GalleryEntry(
                              nodeId: file.row.id,
                              name: file.row.name,
                            ),
                      ];
                      final galleryIndex = <String, int>{
                        for (var i = 0; i < images.length; i++)
                          images[i].nodeId: i,
                      };
                      return ListView.builder(
                        key: const ValueKey('tag-files-content'),
                        itemCount: files.length,
                        itemBuilder: (context, index) {
                          final file = files[index];
                          final row = file.row;
                          final folder = row.kind == NodeKind.folder.index;
                          final imageIndex = galleryIndex[row.id];
                          return Padding(
                            key: ValueKey('tag-file-${row.id}'),
                            padding: const EdgeInsets.only(
                              bottom: OrbitSpacing.two,
                            ),
                            child: InkWell(
                              borderRadius:
                                  BorderRadius.circular(OrbitRadii.medium),
                              onTap: () {
                                if (folder) {
                                  Navigator.of(sheetContext).pop();
                                  if (mounted) {
                                    Navigator.of(this.context).pop(row);
                                  }
                                  return;
                                }
                                Navigator.of(sheetContext).push(
                                  OrbitPageRoute<void>(
                                    builder: (context) => ViewerScreen(
                                      nodeId: row.id,
                                      name: row.name,
                                      gallery:
                                          imageIndex != null ? images : null,
                                      initialIndex: imageIndex ?? 0,
                                    ),
                                  ),
                                );
                              },
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 60),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: OrbitSpacing.one,
                                    vertical: OrbitSpacing.two - 2,
                                  ),
                                  child: Row(
                                    children: [
                                      if (folder)
                                        TypeTile(
                                          name: row.name,
                                          folder: true,
                                          size: 44,
                                        )
                                      else
                                        FileTile(
                                          nodeId: row.id,
                                          name: row.name,
                                          size: 44,
                                          loadThumbnail: loadThumbnail,
                                        ),
                                      const SizedBox(width: OrbitSpacing.three),
                                      Expanded(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              row.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(sheetContext)
                                                  .textTheme
                                                  .titleSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              file.location,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(sheetContext)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: OrbitColors
                                                        .textSecondary,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              folder
                                                  ? l10n.commonFolder
                                                  : (file.size == null
                                                      ? '—'
                                                      : formatBytes(
                                                          file.size!)),
                                              style: orbitTabularStyle(
                                                Theme.of(sheetContext)
                                                    .textTheme
                                                    .bodySmall,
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
                        },
                      );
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

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    return CleanPageScaffold(
      key: const ValueKey('tags-screen'),
      title: l10n.ocrTagsLabel,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final inset = cleanContentInset(constraints.maxWidth);
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  OrbitSpacing.page + inset,
                  2,
                  OrbitSpacing.page + inset,
                  12,
                ),
                child: CleanSearchField(
                  fieldKey: const ValueKey('tags-search-field'),
                  clearKey: const ValueKey('tags-search-clear'),
                  controller: _searchController,
                  hintText: l10n.tagsSearchHint,
                  hasQuery: _query.isNotEmpty,
                  clearTooltip: l10n.searchClearTooltip,
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                  onClear: _clearSearch,
                ),
              ),
              Expanded(
                child: StreamBuilder<List<TagCount>>(
                  stream: _tagsStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return CleanEmptyCard(
                        key: const ValueKey('tags-error'),
                        glyph: OrbitGlyph.alert,
                        iconColor: OrbitColors.danger,
                        title: l10n.tagsLoadFailed,
                        body: l10n.tagsEmptyBody,
                        primaryKey: const ValueKey('tags-retry'),
                        primaryLabel: l10n.actionRetry,
                        onPrimary: _reloadTags,
                      );
                    }
                    final tags = snapshot.data;
                    if (tags == null) {
                      return const Center(
                        child: OrbitLoadingBlock(
                          key: ValueKey('tags-loading'),
                        ),
                      );
                    }
                    if (tags.isEmpty) {
                      return CleanEmptyCard(
                        key: const ValueKey('tags-empty'),
                        glyph: OrbitGlyph.tag,
                        title: l10n.tagsEmptyTitle,
                        body: l10n.tagsEmptyBody,
                      );
                    }
                    final filtered = [
                      for (final tag in tags)
                        if (_query.isEmpty || tag.tag.contains(_query)) tag,
                    ];
                    if (filtered.isEmpty) {
                      return CleanEmptyCard(
                        key: const ValueKey('tags-no-matches'),
                        glyph: OrbitGlyph.searchOff,
                        title: l10n.tagsNoMatchesTitle,
                        body: l10n.tagsNoMatchesBody,
                      );
                    }
                    return CustomScrollView(
                      key: const ValueKey('tags-content'),
                      slivers: [
                        CleanSliverList(
                          padding: EdgeInsets.fromLTRB(
                            OrbitSpacing.page + inset,
                            2,
                            OrbitSpacing.page + inset,
                            36,
                          ),
                          dividerIndent: 52,
                          itemCount: filtered.length,
                          itemBuilder: (context, index) =>
                              _tagRow(context, filtered[index]),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _tagRow(BuildContext context, TagCount tag) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final busyAction = _busy[tag.tag];
    final busy = busyAction != null;
    return Material(
      key: ValueKey('tag-row-${tag.tag}'),
      type: MaterialType.transparency,
      child: InkWell(
        onTap: busy ? null : () => _openTag(tag),
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(minHeight: CleanMetrics.rowMinHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              CleanMetrics.rowHorizontalPadding,
              10,
              OrbitSpacing.two,
              10,
            ),
            child: Row(
              children: [
                OrbitIcon(
                  OrbitGlyph.tag,
                  size: CleanMetrics.glyphSize,
                  color: OrbitColors.textPrimary,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tag.tag,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w500,
                          color: OrbitColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.filesCount(tag.count),
                        style: orbitTabularStyle(
                          theme.textTheme.bodySmall?.copyWith(
                            color: OrbitColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: ValueKey('tag-rename-${tag.tag}'),
                  tooltip: l10n.tagsRenameTitle,
                  onPressed: busy ? null : () => _renameTag(tag),
                  icon: busyAction == 'rename'
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : OrbitIcon(
                          OrbitGlyph.edit,
                          size: 19,
                          color: OrbitColors.textSecondary,
                        ),
                ),
                IconButton(
                  key: ValueKey('tag-delete-${tag.tag}'),
                  tooltip: l10n.tagsDeleteTooltip,
                  onPressed: busy ? null : () => _deleteTag(tag),
                  icon: busyAction == 'delete'
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : OrbitIcon(
                          OrbitGlyph.trash,
                          size: 19,
                          color: OrbitColors.danger,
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
