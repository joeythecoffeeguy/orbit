import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/format.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import 'category_screen.dart';
import 'trash_screen.dart';

class StorageScreen extends ConsumerStatefulWidget {
  const StorageScreen({super.key});

  @override
  ConsumerState<StorageScreen> createState() => _StorageScreenState();
}

class _StorageData {
  const _StorageData({
    required this.summary,
    required this.counts,
  });

  final StorageSummary summary;
  final LibrarySummary counts;
}

class _StorageScreenState extends ConsumerState<StorageScreen> {
  late Future<_StorageData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_StorageData> _load() async {
    final vault = ref.read(vaultServiceProvider);
    final db = ref.read(databaseProvider);
    final summary = await vault.storageSummary();
    final counts = await db.librarySummary();
    return _StorageData(
      summary: summary,
      counts: counts,
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    return CleanPageScaffold(
      key: const ValueKey('storage-screen'),
      title: l10n.storageTitle,
      body: FutureBuilder<_StorageData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _errorBody(context);
          final data = snapshot.data;
          if (data == null) {
            return const Center(
              child: OrbitLoadingBlock(
                key: ValueKey('storage-loading'),
              ),
            );
          }
          final summary = data.summary;
          if (data.counts.files == 0 &&
              data.counts.folders == 0 &&
              summary.trashBytes == 0) {
            return CleanEmptyCard(
              key: const ValueKey('storage-empty'),
              glyph: OrbitGlyph.pieChart,
              title: l10n.storageEmptyTitle,
              body: l10n.storageEmptyBody,
            );
          }
          return LayoutBuilder(
            builder: (context, constraints) {
              final inset = cleanContentInset(constraints.maxWidth);
              final pagePadding = EdgeInsets.symmetric(
                horizontal: OrbitSpacing.page + inset,
              );
              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      OrbitSpacing.page + inset,
                      4,
                      OrbitSpacing.page + inset,
                      0,
                    ),
                    sliver: SliverList.list(
                      children: [
                        _overviewCard(context, data),
                        const SizedBox(height: 14),
                        _trashCard(context, summary),
                        const SizedBox(height: 22),
                        CleanSectionLabel(l10n.storageByCategory),
                        _categoryCard(context, summary),
                        const SizedBox(height: 22),
                        CleanSectionLabel(l10n.storageByFolder),
                      ],
                    ),
                  ),
                  _folderSliver(context, data, pagePadding),
                  const SliverToBoxAdapter(child: SizedBox(height: 36)),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _errorBody(BuildContext context) {
    final l10n = context.l10n;
    return CleanEmptyCard(
      key: const ValueKey('storage-error'),
      glyph: OrbitGlyph.alert,
      iconColor: OrbitColors.danger,
      title: l10n.storageLoadFailed,
      body: l10n.storageEmptyBody,
      primaryKey: const ValueKey('storage-retry'),
      primaryLabel: l10n.actionRetry,
      onPrimary: _reload,
    );
  }

  Color _categoryColor(String key) => switch (key) {
        'images' => OrbitColors.accent,
        'videos' => OrbitColors.accent.withOpacity(0.76),
        'audio' => OrbitColors.accent.withOpacity(0.56),
        'documents' => OrbitColors.accent.withOpacity(0.38),
        _ => OrbitColors.textSecondary.withOpacity(0.45),
      };

  Widget _overviewCard(BuildContext context, _StorageData data) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final summary = data.summary;
    final segments = <OrbitStorageSegment>[
      OrbitStorageSegment(
        bytes: summary.categoryBytes['images'] ?? 0,
        color: _categoryColor('images'),
      ),
      OrbitStorageSegment(
        bytes: summary.categoryBytes['videos'] ?? 0,
        color: _categoryColor('videos'),
      ),
      OrbitStorageSegment(
        bytes: summary.categoryBytes['audio'] ?? 0,
        color: _categoryColor('audio'),
      ),
      OrbitStorageSegment(
        bytes: summary.categoryBytes['documents'] ?? 0,
        color: _categoryColor('documents'),
      ),
      OrbitStorageSegment(
        bytes: summary.categoryBytes['other'] ?? 0,
        color: _categoryColor('other'),
      ),
    ];
    final dial = OrbitStorageDial(
      totalBytes: summary.liveBytes,
      segments: segments,
      size: 132,
      totalKey: const ValueKey('storage-total'),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          dial,
          const SizedBox(height: 12),
          Text(
            l10n.storageStoredInVault,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13.5,
              color: OrbitColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${l10n.filesCount(data.counts.files)} · '
            '${l10n.foldersCount(data.counts.folders)}',
            textAlign: TextAlign.center,
            style: orbitTabularStyle(
              theme.textTheme.titleMedium?.copyWith(
                fontSize: 15.5,
                color: OrbitColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trashCard(BuildContext context, StorageSummary summary) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return CleanGroupCard(
      key: const ValueKey('storage-trash'),
      children: [
        CleanRow(
          glyph: OrbitGlyph.trash,
          title: l10n.storageInTrash,
          subtitle: l10n.storageInTrashSubtitle,
          onTap: () async {
            await Navigator.of(context).push(
              OrbitPageRoute<void>(builder: (_) => const TrashScreen()),
            );
            if (mounted) _reload();
          },
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatBytes(summary.trashBytes),
                key: const ValueKey('storage-trash-size'),
                style: orbitTabularStyle(
                  theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: OrbitColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              OrbitIcon(
                OrbitGlyph.chevronRight,
                size: 18,
                color: OrbitColors.textSecondary,
              ),
            ],
          ),
          showChevron: false,
        ),
      ],
    );
  }

  Future<void> _openCategory(BuildContext context, FileFilter filter) async {
    HapticFeedback.selectionClick();
    await Navigator.of(context).push(
      OrbitPageRoute<void>(
        builder: (_) => CategoryScreen(filter: filter),
      ),
    );
    if (mounted) _reload();
  }

  void _openFolder(BuildContext context, FolderCrumb? crumb) {
    HapticFeedback.selectionClick();
    ref.read(libraryPathProvider.notifier).state =
        crumb == null ? const [] : [crumb];
    ref.read(selectedTabProvider.notifier).state = 0;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Widget _categoryCard(BuildContext context, StorageSummary summary) {
    final l10n = context.l10n;
    final categories = [
      ('images', l10n.filterImages, FileFilter.images),
      ('videos', l10n.filterVideos, FileFilter.videos),
      ('audio', l10n.filterAudio, FileFilter.audio),
      ('documents', l10n.filterDocuments, FileFilter.documents),
      ('other', l10n.filterOther, FileFilter.other),
    ];
    return CleanGroupCard(
      dividers: false,
      children: [
        for (var i = 0; i < categories.length; i++) ...[
          if (i > 0) const CleanDivider(indent: 34),
          InkWell(
            key: ValueKey('storage-category-${categories[i].$1}'),
            onTap: () => _openCategory(context, categories[i].$3),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CleanMetrics.rowHorizontalPadding,
                  vertical: 14,
                ),
                child: _breakdownRow(
                  context,
                  label: categories[i].$2,
                  bytes: summary.categoryBytes[categories[i].$1] ?? 0,
                  total: summary.liveBytes,
                  color: _categoryColor(categories[i].$1),
                  showDot: true,
                  showPercent: true,
                  showChevron: true,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _breakdownRow(
    BuildContext context, {
    required String label,
    required int bytes,
    required int total,
    Color? color,
    bool showDot = false,
    bool showFolder = false,
    bool showPercent = false,
    bool showChevron = false,
  }) {
    final theme = Theme.of(context);
    final fillColor = color ?? OrbitColors.accent;
    final percent = total > 0 ? ((bytes / total) * 100).round() : 0;
    return Row(
      children: [
        if (showDot) ...[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: bytes > 0 ? fillColor : OrbitColors.settingsDivider,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
        ] else if (showFolder) ...[
          OrbitIcon(
            OrbitGlyph.folder,
            size: 19,
            color: OrbitColors.textSecondary,
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: OrbitColors.textPrimary,
            ),
          ),
        ),
        if (showPercent && bytes > 0) ...[
          const SizedBox(width: OrbitSpacing.two),
          Text(
            '$percent%',
            style: orbitTabularStyle(
              theme.textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                color: OrbitColors.textSecondary.withOpacity(0.75),
              ),
            ),
          ),
        ],
        const SizedBox(width: 10),
        Text(
          formatBytes(bytes),
          style: orbitTabularStyle(
            theme.textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              fontWeight: bytes > 0 ? FontWeight.w600 : FontWeight.w400,
              color: bytes > 0
                  ? OrbitColors.textPrimary
                  : OrbitColors.textSecondary,
            ),
          ),
        ),
        if (showChevron) ...[
          const SizedBox(width: 4),
          OrbitIcon(
            OrbitGlyph.chevronRight,
            size: 18,
            color: OrbitColors.textSecondary.withOpacity(0.75),
          ),
        ],
      ],
    );
  }

  Widget _folderSliver(
    BuildContext context,
    _StorageData data,
    EdgeInsetsGeometry padding,
  ) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final summary = data.summary;
    final folders = summary.topLevelFolders;
    final hasRoot = summary.rootBytes > 0;
    final totalCount = folders.length + (hasRoot ? 1 : 0);
    if (totalCount == 0) {
      return SliverPadding(
        padding: padding,
        sliver: SliverToBoxAdapter(
          child: CleanGroupCard(
            dividers: false,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CleanMetrics.rowHorizontalPadding,
                  vertical: 16,
                ),
                child: Text(
                  l10n.storageNoLiveFolders,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: OrbitColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return CleanSliverList(
      padding: padding,
      dividerIndent: 49,
      itemCount: totalCount,
      itemBuilder: (context, index) {
        if (index < folders.length) {
          final folder = folders[index];
          return InkWell(
            key: ValueKey('storage-folder-${folder.id}'),
            onTap: () => _openFolder(
              context,
              FolderCrumb(id: folder.id, name: folder.row.name),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CleanMetrics.rowHorizontalPadding,
                  vertical: 14,
                ),
                child: _breakdownRow(
                  context,
                  label: folder.row.name,
                  bytes: folder.bytes,
                  total: summary.liveBytes,
                  showFolder: true,
                  showChevron: true,
                ),
              ),
            ),
          );
        }
        return InkWell(
          key: const ValueKey('storage-folder-root'),
          onTap: () => _openFolder(context, null),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CleanMetrics.rowHorizontalPadding,
                vertical: 14,
              ),
              child: _breakdownRow(
                context,
                label: l10n.storageVaultRoot,
                bytes: summary.rootBytes,
                total: summary.liveBytes,
                showFolder: true,
                showChevron: true,
              ),
            ),
          ),
        );
      },
    );
  }
}
