import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import 'components.dart';
import 'format.dart';
import 'motion.dart';
import 'orbit_icons.dart';
import 'tokens.dart';

/// Time label for a row under a dated section heading.
String timelineTimeLabel(int millis, AppLocalizations l10n) {
  final time = DateTime.fromMillisecondsSinceEpoch(millis);
  final now = DateTime.now();
  final sameDay =
      time.year == now.year && time.month == now.month && time.day == now.day;
  return sameDay ? formatClock(time) : relativeDate(millis, l10n: l10n);
}

/// Height for the compact pinned date header, growing with text scale.
double timelineDateHeaderExtent(BuildContext context) {
  final scaled = MediaQuery.textScalerOf(context).scale(20);
  return (scaled * 1.35 + 20).clamp(60.0, 120.0).toDouble();
}

/// Pinned, compact date heading shared by the Recent and Category timelines.
SliverPersistentHeader buildTimelineDateHeader({
  required GlobalKey headerKey,
  required String label,
  required Key textKey,
  required bool allSelected,
  required bool selecting,
  required VoidCallback onToggle,
  required double extent,
}) {
  return SliverPersistentHeader(
    pinned: true,
    delegate: _TimelineDateHeaderDelegate(
      headerKey: headerKey,
      label: label,
      textKey: textKey,
      allSelected: allSelected,
      selecting: selecting,
      onToggle: onToggle,
      extent: extent,
      dark: OrbitColors.isDark,
      backgroundColor: OrbitColors.settingsBackground,
    ),
  );
}

class _TimelineDateHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _TimelineDateHeaderDelegate({
    required this.headerKey,
    required this.label,
    required this.textKey,
    required this.allSelected,
    required this.selecting,
    required this.onToggle,
    required this.extent,
    required this.dark,
    required this.backgroundColor,
  });

  final GlobalKey headerKey;
  final String label;
  final Key textKey;
  final bool allSelected;
  final bool selecting;
  final VoidCallback onToggle;
  final double extent;
  final bool dark;
  final Color backgroundColor;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return SizedBox.expand(
      key: headerKey,
      child: Semantics(
        header: true,
        child: ColoredBox(
          color: backgroundColor,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: overlapsContent
                  ? Border(
                      bottom: BorderSide(color: OrbitColors.settingsDivider),
                    )
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: OrbitSpacing.page,
                end: OrbitSpacing.one,
              ),
              child: Row(
                children: [
                  if (selecting)
                    IconButton(
                      key: ValueKey('section-select-$label'),
                      tooltip: l10n.actionSelectAll,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      onPressed: onToggle,
                      icon: TimelineSelectionCheck(
                        selected: allSelected,
                        overMedia: false,
                        size: 22,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      label,
                      key: textKey,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 15.5,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: OrbitColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _TimelineDateHeaderDelegate oldDelegate) =>
      oldDelegate.headerKey != headerKey ||
      oldDelegate.label != label ||
      oldDelegate.textKey != textKey ||
      oldDelegate.allSelected != allSelected ||
      oldDelegate.selecting != selecting ||
      oldDelegate.extent != extent ||
      oldDelegate.dark != dark ||
      oldDelegate.backgroundColor != backgroundColor;
}

/// Circle check indicator used for section, row and tile selection.
class TimelineSelectionCheck extends StatelessWidget {
  const TimelineSelectionCheck({
    super.key,
    required this.selected,
    this.size = 22,
    this.overMedia = false,
  });

  final bool selected;
  final double size;
  final bool overMedia;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final bg = selected
        ? OrbitColors.accent
        : overMedia
            ? Colors.transparent
            : OrbitColors.settingsCard;
    final border = selected
        ? OrbitColors.accent
        : overMedia
            ? OrbitViewerColors.text.withOpacity(0.85)
            : OrbitColors.textSecondary.withOpacity(0.45);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(
          color: border,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: selected
          ? OrbitIcon(
              OrbitGlyph.check,
              size: size * 0.65,
              color: OrbitColors.onAccent,
            )
          : null,
    );
  }
}

/// Restrained masonry/grid media tile with crisp selection checkmark and
/// optional explicit [tileSize] to skip per-tile [LayoutBuilder] overhead.
class CleanPhotoTile extends StatelessWidget {
  const CleanPhotoTile({
    super.key,
    required this.nodeId,
    required this.name,
    required this.loadThumbnail,
    required this.onTap,
    required this.onLongPress,
    this.bytes,
    this.isVideo = false,
    this.selecting = false,
    this.selected = false,
    this.aspectRatio = 1.0,
    this.tileSize,
    this.cellWidth,
    this.cellHeight,
    this.onAspectRatio,
    this.heroTag,
  });

  final String nodeId;
  final String name;
  final ThumbnailLoader loadThumbnail;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final int? bytes;
  final bool isVideo;
  final bool selecting;
  final bool selected;
  final double aspectRatio;
  final double? tileSize;
  final double? cellWidth;
  final double? cellHeight;
  final ValueChanged<double>? onAspectRatio;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    const radius = BorderRadius.zero;
    final animDuration = OrbitMotion.duration(context, OrbitMotion.fast);
    final explicitSize = tileSize;
    if (explicitSize != null) {
      return _tile(context, radius, animDuration, explicitSize, explicitSize);
    }
    final width = cellWidth;
    final height = cellHeight;
    if (width != null && height != null) {
      return _tile(context, radius, animDuration, width, height);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.maxWidth;
        final clamped = aspectRatio.clamp(0.5, 2.0).toDouble();
        return _tile(context, radius, animDuration, size, size / clamped);
      },
    );
  }

  Widget _tile(
    BuildContext context,
    BorderRadius radius,
    Duration animDuration,
    double size,
    double height,
  ) {
    Widget child = SizedBox(
      width: size,
      height: height,
      child: ExcludeSemantics(
        child: ThumbnailImage(
          nodeId: nodeId,
          name: name,
          size: size,
          height: height,
          borderRadius: 0,
          loadThumbnail: loadThumbnail,
          onAspectRatio: onAspectRatio,
          heroTag: heroTag,
        ),
      ),
    );
    if (selecting || selected) {
      child = AnimatedPadding(
        duration: animDuration,
        curve: OrbitMotion.emphasizedDecelerate,
        padding: EdgeInsets.all(selected ? 4 : 0),
        child: AnimatedScale(
          scale: selected ? 0.93 : 1.0,
          duration: animDuration,
          curve: OrbitMotion.emphasizedDecelerate,
          child: child,
        ),
      );
    }
    return Semantics(
      selected: selected,
      child: Stack(
        children: [
          OrbitPressable(
            borderRadius: radius,
            scale: 0.96,
            haptic: false,
            semanticLabel: name,
            onTap: onTap,
            onLongPress: onLongPress,
            child: child,
          ),
          if (selected)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: OrbitColors.accent, width: 2),
                  ),
                ),
              ),
            ),
          if (selecting)
            Positioned(
              top: 6,
              left: 6,
              child: IgnorePointer(
                child: TimelineSelectionCheck(
                  key: ValueKey('select-check-$nodeId'),
                  selected: selected,
                  size: 21,
                  overMedia: true,
                ),
              ),
            ),
          if (isVideo)
            Positioned(
              left: 6,
              bottom: 6,
              child: IgnorePointer(
                child: Stack(
                  children: [
                    Positioned(
                      left: 1,
                      top: 1,
                      child: OrbitIcon(
                        OrbitGlyph.play,
                        color: OrbitViewerColors.chrome.withOpacity(0.75),
                        size: 15,
                      ),
                    ),
                    const OrbitIcon(
                      OrbitGlyph.play,
                      color: OrbitViewerColors.text,
                      size: 15,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
