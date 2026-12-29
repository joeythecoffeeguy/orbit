import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../core_models/models.dart';
import '../db/database.dart';
import '../l10n/l10n.dart';
import '../sharing/share_service.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/format.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import 'image_details.dart';

/// Actions offered from the viewer overflow and details sheets.
enum ViewerAction {
  rename,
  details,
  saveCopy,
  share,
  openWith,
  history,
  delete
}

/// Metadata loaded from the database for the viewer details sheet.
class ViewerItemMetadata {
  const ViewerItemMetadata({
    required this.location,
    this.size,
    this.createdMillis,
    this.updatedMillis,
  });

  final String location;
  final int? size;
  final int? createdMillis;
  final int? updatedMillis;
}

/// Reads size, dates and ancestor location for [nodeId]. Missing rows and
/// errors fall back to the root label so the viewer stays usable.
Future<ViewerItemMetadata> loadViewerItemMetadata(
  OrbitDatabase db,
  String nodeId, {
  required String rootLabel,
}) async {
  try {
    final node = await db.nodeById(nodeId);
    if (node == null) return ViewerItemMetadata(location: rootLabel);
    final version = await db.currentVersionWithParts(nodeId);
    final names = <String>[];
    final seen = <String>{nodeId};
    String? parentId = node.parentId;
    while (parentId != null && seen.add(parentId)) {
      final parent = await db.nodeById(parentId);
      if (parent == null) break;
      names.insert(0, parent.name);
      parentId = parent.parentId;
    }
    return ViewerItemMetadata(
      location: [rootLabel, ...names].join(' / '),
      size: version?.version.size,
      createdMillis: node.createdPhysical,
      updatedMillis: node.updatedPhysical,
    );
  } on Object {
    return ViewerItemMetadata(location: rootLabel);
  }
}

/// Floating overflow card anchored under the viewer's top actions.
///
/// Calm OLED card in the Settings language on light/non-media surfaces, or
/// fixed dark [OrbitViewerColors] chrome when [dark] is true so the menu
/// over photos and video stays dark even when the app theme is light.
class ViewerOverflowMenu extends StatelessWidget {
  const ViewerOverflowMenu({
    super.key,
    required this.dark,
  });

  /// Uses fixed [OrbitViewerColors] dark surfaces over dark media even when
  /// the app theme is light.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bg = dark ? OrbitViewerColors.menu : OrbitColors.settingsCard;
    final border =
        dark ? OrbitViewerColors.divider : OrbitColors.settingsCardBorder;
    final dividerColor = dark ? OrbitViewerColors.divider : null;
    final fg = dark ? OrbitViewerColors.text : OrbitColors.textPrimary;
    final dangerFg = dark ? OrbitViewerColors.danger : OrbitColors.danger;
    void select(ViewerAction action) => Navigator.of(context).pop(action);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(CleanMetrics.cardRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        key: const ValueKey('viewer-actions-sheet'),
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CleanMetrics.cardRadius),
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: 256,
            maxWidth: 288,
            maxHeight: MediaQuery.sizeOf(context).height * 0.68,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _OverflowMenuRow(
                  key: const ValueKey('viewer-action-details'),
                  glyph: OrbitGlyph.details,
                  title: l10n.actionDetails,
                  color: fg,
                  onTap: () => select(ViewerAction.details),
                ),
                _OverflowMenuRow(
                  key: const ValueKey('viewer-action-rename'),
                  glyph: OrbitGlyph.edit,
                  title: l10n.actionRename,
                  color: fg,
                  onTap: () => select(ViewerAction.rename),
                ),
                CleanDivider(color: dividerColor),
                _OverflowMenuRow(
                  key: const ValueKey('viewer-action-save'),
                  glyph: OrbitGlyph.download,
                  title: l10n.librarySaveCopy,
                  color: fg,
                  onTap: () => select(ViewerAction.saveCopy),
                ),
                _OverflowMenuRow(
                  key: const ValueKey('viewer-action-share'),
                  glyph: OrbitGlyph.share,
                  title: l10n.actionShare,
                  color: fg,
                  onTap: () => select(ViewerAction.share),
                ),
                _OverflowMenuRow(
                  key: const ValueKey('viewer-action-open'),
                  glyph: OrbitGlyph.openInNew,
                  title: l10n.actionOpenWith,
                  color: fg,
                  onTap: () => select(ViewerAction.openWith),
                ),
                _OverflowMenuRow(
                  key: const ValueKey('viewer-action-history'),
                  glyph: OrbitGlyph.history,
                  title: l10n.actionHistory,
                  color: fg,
                  onTap: () => select(ViewerAction.history),
                ),
                CleanDivider(color: dividerColor),
                _OverflowMenuRow(
                  key: const ValueKey('viewer-action-delete'),
                  glyph: OrbitGlyph.trash,
                  title: l10n.actionDelete,
                  color: dangerFg,
                  onTap: () => select(ViewerAction.delete),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OverflowMenuRow extends StatelessWidget {
  const _OverflowMenuRow({
    super.key,
    required this.glyph,
    required this.title,
    required this.color,
    required this.onTap,
  });

  final OrbitGlyph glyph;
  final String title;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CleanMetrics.rowMinHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CleanMetrics.rowHorizontalPadding,
            vertical: CleanMetrics.rowVerticalPadding - 3,
          ),
          child: Row(
            children: [
              OrbitIcon(glyph, size: CleanMetrics.glyphSize, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Details sheet with a preview, date headline, file facts, and rename.
class ViewerDetailsSheet extends StatelessWidget {
  const ViewerDetailsSheet({
    super.key,
    required this.name,
    required this.metadata,
    required this.isImage,
    this.dimensions,
    this.nodeId,
    this.loadThumbnail,
  });

  final String name;
  final Future<ViewerItemMetadata> metadata;
  final bool isImage;
  final Future<ImageDimensions?>? dimensions;
  final String? nodeId;
  final ThumbnailLoader? loadThumbnail;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const ValueKey('viewer-details-sheet'),
        padding: const EdgeInsets.fromLTRB(
          OrbitSpacing.four,
          OrbitSpacing.one,
          OrbitSpacing.four,
          OrbitSpacing.six,
        ),
        child: FutureBuilder<ViewerItemMetadata>(
          future: metadata,
          builder: (context, snapshot) {
            final data = snapshot.data;
            final extension = p.extension(name).replaceFirst('.', '');
            final format = extension.isEmpty
                ? mimeTypeForName(name)
                : '${extension.toUpperCase()} · ${mimeTypeForName(name)}';
            final size = data?.size;
            final created = data?.createdMillis;
            final modified = data?.updatedMillis;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CleanGroupCard(
                  dividers: false,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                      child: Row(
                        children: [
                          if (nodeId != null && loadThumbnail != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: ThumbnailImage(
                                nodeId: nodeId!,
                                name: name,
                                width: 54,
                                height: 54,
                                borderRadius: 12,
                                loadThumbnail: loadThumbnail,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(
                                    name,
                                    key: const ValueKey('viewer-details-name'),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: OrbitColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  data?.location ?? l10n.tabLibrary,
                                  key:
                                      const ValueKey('viewer-details-location'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: OrbitColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          CleanCircleButton(
                            key: const ValueKey('viewer-details-rename'),
                            glyph: OrbitGlyph.edit,
                            tooltip: l10n.actionRename,
                            size: 36,
                            iconSize: 16,
                            onPressed: () => Navigator.of(context).pop(true),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: OrbitSpacing.four),
                CleanGroupCard(
                  children: [
                    _DetailRow(
                      label: l10n.viewerDetailsFormat,
                      valueKey: const ValueKey('viewer-details-format'),
                      value: format,
                    ),
                    _DetailRow(
                      label: l10n.detailsSize,
                      valueKey: const ValueKey('viewer-details-size'),
                      value: size == null ? '—' : formatBytes(size),
                    ),
                    if (isImage)
                      _DetailRow(
                        label: l10n.viewerDetailsDimensions,
                        valueKey: const ValueKey('viewer-details-dimensions'),
                        future: dimensions,
                        readingLabel: l10n.viewerDetailsReading,
                        unavailableLabel: l10n.viewerDetailsUnavailable,
                      ),
                    _DetailRow(
                      label: l10n.detailsCreated,
                      valueKey: const ValueKey('viewer-details-created'),
                      value: created == null
                          ? '—'
                          : formatFullDate(created, l10n: l10n),
                    ),
                    _DetailRow(
                      label: l10n.detailsModified,
                      valueKey: const ValueKey('viewer-details-modified'),
                      value: modified == null
                          ? '—'
                          : formatFullDate(modified, l10n: l10n),
                    ),
                  ],
                ),
                const SizedBox(height: OrbitSpacing.three),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      OrbitIcon(
                        OrbitGlyph.lock,
                        size: 15,
                        color: OrbitColors.textSecondary,
                      ),
                      const SizedBox(width: OrbitSpacing.two),
                      Expanded(
                        child: Text(
                          l10n.detailsEncryptedBeforeStorage,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: OrbitColors.textSecondary,
                          ),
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
    );
  }
}

/// One label-and-value line inside the details [CleanGroupCard].
///
/// The value stays a plain keyed [Text] so existing tests can read it
/// directly; image dimensions arrive through [future] when supplied.
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.valueKey,
    this.value,
    this.future,
    this.readingLabel = '',
    this.unavailableLabel = '',
  });

  final String label;
  final Key valueKey;
  final String? value;
  final Future<ImageDimensions?>? future;
  final String readingLabel;
  final String unavailableLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valueStyle = orbitTabularStyle(
      theme.textTheme.bodyMedium?.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        color: OrbitColors.textPrimary,
      ),
    );
    Widget valueText(String text) => Text(
          text,
          key: valueKey,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: valueStyle,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: CleanMetrics.rowHorizontalPadding,
        vertical: 12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: OrbitColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: future == null
                ? valueText(value ?? '—')
                : FutureBuilder<ImageDimensions?>(
                    future: future,
                    builder: (context, dimsSnapshot) {
                      final dims = dimsSnapshot.data;
                      final text =
                          dimsSnapshot.connectionState == ConnectionState.done
                              ? (dims == null
                                  ? unavailableLabel
                                  : '${dims.width} × ${dims.height} px')
                              : readingLabel;
                      return valueText(text);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Timeline sheet over the encrypted metadata ops touching one node.
class ViewerHistorySheet extends StatelessWidget {
  const ViewerHistorySheet({
    super.key,
    required this.name,
    required this.history,
  });

  final String name;
  final Future<List<OrbitOp>> history;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Padding(
          key: const ValueKey('viewer-history-sheet'),
          padding: const EdgeInsets.fromLTRB(
            OrbitSpacing.four,
            OrbitSpacing.one,
            OrbitSpacing.four,
            OrbitSpacing.six,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.actionHistory,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: OrbitColors.textPrimary,
                ),
              ),
              const SizedBox(height: OrbitSpacing.one),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: OrbitColors.textSecondary,
                ),
              ),
              const SizedBox(height: OrbitSpacing.four),
              Flexible(
                child: FutureBuilder<List<OrbitOp>>(
                  future: history,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Text(
                        l10n.rewindLoadFailed,
                        style: theme.textTheme.bodyMedium,
                      );
                    }
                    final ops = snapshot.data;
                    if (ops == null) {
                      return const OrbitLoadingBlock();
                    }
                    if (ops.isEmpty) {
                      return Text(
                        l10n.rewindEmptyTitle,
                        style: theme.textTheme.bodyMedium,
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: ops.length,
                      separatorBuilder: (_, __) => const SizedBox.shrink(),
                      itemBuilder: (context, index) => _HistoryRow(
                        op: ops[index],
                        last: index == ops.length - 1,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.op, required this.last});

  final OrbitOp op;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final (glyph, label) = _historyLabel(op, l10n);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: OrbitColors.settingsSubtleButton,
                shape: BoxShape.circle,
                border: Border.all(color: OrbitColors.settingsCardBorder),
              ),
              alignment: Alignment.center,
              child: OrbitIcon(
                glyph,
                size: 17,
                color: OrbitColors.textPrimary,
              ),
            ),
            if (!last)
              Container(
                width: 2,
                height: 28,
                color: OrbitColors.settingsDivider,
              ),
          ],
        ),
        const SizedBox(width: OrbitSpacing.three),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 5, bottom: OrbitSpacing.three),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatFullDate(op.clock.physicalMillis, l10n: l10n),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  (OrbitGlyph, String) _historyLabel(OrbitOp op, AppLocalizations l10n) {
    switch (op.kind) {
      case OpKind.createFolder:
        return (OrbitGlyph.folder, l10n.historyOpFolderCreated);
      case OpKind.putVersion:
        return (
          OrbitGlyph.image,
          op.name == null
              ? l10n.historyOpFileAdded
              : l10n.historyOpAdded(op.name!),
        );
      case OpKind.rename:
        return (
          OrbitGlyph.edit,
          op.name == null
              ? l10n.historyOpRenamed
              : l10n.historyOpRenamedTo(op.name!),
        );
      case OpKind.move:
        return (OrbitGlyph.folder, l10n.historyOpMoved);
      case OpKind.deleteTombstone:
        return (OrbitGlyph.trash, l10n.historyOpMovedToTrash);
      case OpKind.restore:
        return (OrbitGlyph.restore, l10n.historyOpRestoredFromTrash);
      case OpKind.purge:
        return (OrbitGlyph.trash, l10n.historyOpDeletedPermanently);
    }
  }
}
