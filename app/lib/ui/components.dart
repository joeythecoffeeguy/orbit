import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../vault/thumbnail_cache.dart';
import 'format.dart';
import 'motion.dart';
import 'orbit_icons.dart';
import 'theme.dart';
import 'tokens.dart';

/// Rounded tonal icon badge used in cards, lists, and settings rows.
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    this.icon,
    this.glyph,
    required this.color,
    this.size = 40,
    this.iconSize,
    this.filled = false,
  }) : assert(icon != null || glyph != null, 'IconBadge needs icon or glyph');

  final IconData? icon;
  final OrbitGlyph? glyph;
  final Color color;
  final double size;
  final double? iconSize;

  /// Solid accent tile instead of a quiet neutral surface.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final radius = BorderRadius.circular(size * 0.34);
    final background = filled
        ? OrbitColors.accent
        : color.withOpacity(OrbitColors.isDark ? 0.20 : 0.10);
    final foreground = filled ? OrbitColors.onAccent : color;
    final glyph = this.glyph;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          borderRadius: radius,
        ),
        child: glyph != null
            ? Center(
                child: OrbitIcon(
                  glyph,
                  size: iconSize ?? size * 0.5,
                  color: foreground,
                ),
              )
            : Icon(
                icon,
                size: iconSize ?? size * 0.5,
                color: foreground,
              ),
      ),
    );
  }
}

/// Compact file/folder tile used before names when no raster thumbnail exists.
class TypeTile extends StatelessWidget {
  const TypeTile({
    super.key,
    required this.name,
    this.folder = false,
    this.size = 44,
    this.monochrome = false,
  });

  final String name;
  final bool folder;
  final double size;
  final bool monochrome;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final visual = fileVisual(name, folder: folder);
    final radius = BorderRadius.circular(OrbitRadii.tile);
    final tint = monochrome
        ? OrbitColors.textSecondary
        : (folder ? OrbitColors.accent : visual.tint);
    final background = monochrome
        ? OrbitColors.settingsSubtleButton
        : (folder
            ? OrbitColors.accentSoft
            : tint.withOpacity(OrbitColors.isDark ? 0.18 : 0.10));
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          borderRadius: radius,
        ),
        child: OrbitIcon(
          visual.glyph,
          size: size * (monochrome ? 0.39 : 0.48),
          color: tint,
        ),
      ),
    );
  }
}

/// Loads one thumbnail entry for a node id. Screens pass the vault service
/// method here, which keeps this widget free of provider lookups.
typedef ThumbnailLoader = Future<ThumbnailEntry?> Function(String nodeId);

/// A [size]dp image tile. While the loader is running, returns null, or
/// fails it shows the type tile icon. Once the entry lands the average
/// color fills the tile behind the decoded JPEG.
class ThumbnailImage extends StatefulWidget {
  const ThumbnailImage({
    super.key,
    required this.nodeId,
    required this.name,
    this.size = 48,
    this.width,
    this.height,
    this.borderRadius,
    this.loadThumbnail,
    this.onAspectRatio,
    this.heroTag,
    this.monochromeFallback = false,
  });

  final String nodeId;
  final String name;
  final double size;
  final double? width;
  final double? height;
  final double? borderRadius;
  final ThumbnailLoader? loadThumbnail;
  final ValueChanged<double>? onAspectRatio;
  final String? heroTag;
  final bool monochromeFallback;

  double get tileWidth => width ?? size;
  double get tileHeight => height ?? size;

  @override
  State<ThumbnailImage> createState() => _ThumbnailImageState();
}

/// File tile that shows a thumbnail or generated cover whenever available and
/// falls back to a themed [TypeTile]. Folders always use the folder tile.
class FileTile extends StatelessWidget {
  const FileTile({
    super.key,
    required this.nodeId,
    required this.name,
    this.folder = false,
    this.size = 44,
    this.width,
    this.height,
    this.loadThumbnail,
    this.heroTag,
    this.monochromeFallback = false,
  });

  final String nodeId;
  final String name;
  final bool folder;
  final double size;
  final double? width;
  final double? height;
  final ThumbnailLoader? loadThumbnail;
  final String? heroTag;
  final bool monochromeFallback;

  @override
  Widget build(BuildContext context) {
    final tileWidth = width ?? size;
    final tileHeight = height ?? size;
    if (folder) {
      return SizedBox(
        width: tileWidth,
        height: tileHeight,
        child: Center(
          child: TypeTile(
            name: name,
            folder: true,
            size: size,
            monochrome: monochromeFallback,
          ),
        ),
      );
    }
    return ThumbnailImage(
      nodeId: nodeId,
      name: name,
      size: size,
      width: tileWidth,
      height: tileHeight,
      loadThumbnail: loadThumbnail,
      heroTag: heroTag,
      monochromeFallback: monochromeFallback,
    );
  }
}

class _ThumbnailImageState extends State<ThumbnailImage> {
  ThumbnailEntry? _syncEntry;
  var _failed = false;
  var _generation = 0;
  ThumbnailEntry? _reportedEntry;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ThumbnailImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.nodeId != widget.nodeId ||
        oldWidget.name != widget.name ||
        oldWidget.loadThumbnail != widget.loadThumbnail) {
      _load();
    }
  }

  void _load() {
    final generation = ++_generation;
    _syncEntry = null;
    _failed = false;
    final loader = widget.loadThumbnail;
    if (loader == null) return;
    final Future<ThumbnailEntry?> future;
    try {
      future = loader(widget.nodeId);
    } on Object {
      _failed = true;
      return;
    }
    var async = false;
    void apply(ThumbnailEntry? entry, bool failed) {
      if (!mounted || generation != _generation) return;
      if (async) {
        setState(() {
          _syncEntry = entry;
          _failed = failed;
        });
      } else {
        _syncEntry = entry;
        _failed = failed;
      }
    }

    future.then(
      (entry) => apply(entry, false),
      onError: (Object _) => apply(null, true),
    );
    async = true;
  }

  void _reportAspectRatio(ThumbnailEntry entry) {
    if (identical(entry, _reportedEntry)) return;
    _reportedEntry = entry;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final callback = widget.onAspectRatio;
      if (callback == null) return;
      final ratio = jpegAspectRatio(entry.jpegBytes);
      if (ratio != null) callback(ratio);
    });
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final entry = _failed ? null : _syncEntry;
    if (entry != null) _reportAspectRatio(entry);
    return Semantics(
      container: true,
      label: widget.name,
      child: entry == null ? _placeholder(context) : _entryTile(context, entry),
    );
  }

  Widget _placeholder(BuildContext context) {
    final width = widget.tileWidth;
    final height = widget.tileHeight;
    if (width == height) {
      return TypeTile(
        name: widget.name,
        size: width,
        monochrome: widget.monochromeFallback,
      );
    }
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: widget.monochromeFallback
            ? OrbitColors.settingsSubtleButton
            : OrbitColors.surface,
        borderRadius:
            BorderRadius.circular(widget.borderRadius ?? OrbitRadii.tile),
      ),
      alignment: Alignment.center,
      child: TypeTile(
        name: widget.name,
        size: height,
        monochrome: widget.monochromeFallback,
      ),
    );
  }

  Widget _entryTile(BuildContext context, ThumbnailEntry entry) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final tileWidth = widget.width ?? widget.size;
    final tileHeight = widget.height ?? widget.size;
    final cacheWidth = (tileWidth * dpr).round();
    final radius = BorderRadius.circular(
      widget.borderRadius ?? OrbitRadii.tile,
    );
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final tile = Container(
      width: tileWidth,
      height: tileHeight,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _averageColor(entry.color),
        borderRadius: radius,
      ),
      foregroundDecoration: widget.borderRadius == 0
          ? null
          : BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: OrbitColors.hairline.withOpacity(0.5)),
            ),
      child: Image.memory(
        entry.jpegBytes,
        width: tileWidth,
        height: tileHeight,
        cacheWidth: cacheWidth > 0 && cacheWidth < 256 ? cacheWidth : null,
        gaplessPlayback: true,
        fit: BoxFit.cover,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || reduceMotion) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: OrbitMotion.duration(context, OrbitMotion.fast),
            curve: Curves.easeOut,
            child: child,
          );
        },
        errorBuilder: (context, error, stackTrace) => _placeholder(context),
      ),
    );
    final heroTag = widget.heroTag;
    if (heroTag == null) return tile;
    return Hero(tag: heroTag, child: tile);
  }

  Color? _averageColor(List<int> rgb) {
    if (rgb.length != 3) return null;
    int channel(int value) => value.clamp(0, 255).toInt();
    return Color.fromARGB(
      255,
      channel(rgb[0]),
      channel(rgb[1]),
      channel(rgb[2]),
    );
  }
}

/// Grouped One UI focus block with a subtle hairline rim and no shadow.
class OrbitCard extends StatelessWidget {
  const OrbitCard({
    super.key,
    required this.child,
    this.color,
    this.padding,
  }) : _sliver = false;

  const OrbitCard.sliver({
    super.key,
    required Widget sliver,
    this.color,
  })  : child = sliver,
        padding = null,
        _sliver = true;

  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry? padding;
  final bool _sliver;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final radius = BorderRadius.circular(OrbitRadii.large);
    final rimOpacity = OrbitColors.isDark ? 0.55 : 0.65;
    final side =
        BorderSide(color: OrbitColors.hairline.withOpacity(rimOpacity));
    final backgroundColor = color ?? OrbitColors.surfaceRaised;
    if (_sliver) {
      return DecoratedSliver(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: radius,
        ),
        sliver: DecoratedSliver(
          decoration: ShapeDecoration(
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: side,
            ),
          ),
          sliver: child,
        ),
      );
    }
    final content =
        padding == null ? child : Padding(padding: padding!, child: child);
    return Material(
      color: backgroundColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: side,
      ),
      child: content,
    );
  }
}

/// Hairline divider for grouped rows, inset to line up with row text after a
/// leading tile.
class OrbitRowDivider extends StatelessWidget {
  const OrbitRowDivider({super.key, this.indent = 72});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent),
      child: const Divider(height: 1, thickness: 1),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        OrbitSpacing.four,
        OrbitSpacing.section,
        OrbitSpacing.four,
        OrbitSpacing.two,
      ),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 12,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w700,
              color: OrbitColors.textSecondary,
            ),
      ),
    );
  }
}

/// Large screen title with an optional trailing action and back affordance.
class PageTitle extends StatelessWidget {
  const PageTitle(
    this.title, {
    super.key,
    this.trailing,
    this.onBack,
    this.subtitle,
  });

  final String title;
  final Widget? trailing;
  final VoidCallback? onBack;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detail = subtitle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        OrbitSpacing.page,
        OrbitSpacing.four,
        OrbitSpacing.page,
        OrbitSpacing.two,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (onBack != null) ...[
            Material(
              color: OrbitColors.surfaceRaised,
              shape: CircleBorder(
                side: BorderSide(color: OrbitColors.hairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: IconButton(
                tooltip: context.l10n.actionBack,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onBack!();
                },
                icon: const OrbitIcon(OrbitGlyph.back, size: 21),
              ),
            ),
            const SizedBox(width: OrbitSpacing.three),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.displaySmall,
                ),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      color: OrbitColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: OrbitSpacing.three),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class OrbitEmptyState extends StatelessWidget {
  const OrbitEmptyState({
    super.key,
    this.icon,
    this.glyph,
    required this.title,
    required this.body,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.iconColor,
  }) : assert(icon != null || glyph != null,
            'OrbitEmptyState needs icon or glyph');

  final IconData? icon;
  final OrbitGlyph? glyph;
  final String title;
  final String body;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = primaryLabel;
    final secondary = secondaryLabel;
    final tint = iconColor ?? OrbitColors.accent;
    final glyph = this.glyph;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: OrbitSpacing.six,
            vertical: OrbitSpacing.eight,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: tint.withOpacity(OrbitColors.isDark ? 0.18 : 0.10),
                  shape: BoxShape.circle,
                ),
                child: glyph != null
                    ? Center(
                        child: OrbitIcon(glyph, size: 28, color: tint),
                      )
                    : Icon(icon, size: 28, color: tint),
              ),
              const SizedBox(height: OrbitSpacing.four),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: OrbitSpacing.two),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  body,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: OrbitColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ),
              if (primary != null || secondary != null) ...[
                const SizedBox(height: OrbitSpacing.five),
                Wrap(
                  spacing: OrbitSpacing.three,
                  runSpacing: OrbitSpacing.three,
                  alignment: WrapAlignment.center,
                  children: [
                    if (primary != null)
                      FilledButton(
                        onPressed: onPrimary,
                        child: Text(primary),
                      ),
                    if (secondary != null)
                      OutlinedButton(
                        onPressed: onSecondary,
                        child: Text(secondary),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Flat app background. No aurora glows or gradients.
class OrbitBackdrop extends StatelessWidget {
  const OrbitBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return ColoredBox(color: OrbitColors.background, child: child);
  }
}

/// Tactile scale-in press target with light haptic feedback. Used for hero
/// and category cards where press scale gives clearer feedback than a ripple.
class OrbitPressable extends StatefulWidget {
  const OrbitPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.borderRadius,
    this.customBorder,
    this.semanticLabel,
    this.includeSemantics = true,
    this.haptic = true,
    this.scale = 0.975,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;
  final ShapeBorder? customBorder;
  final String? semanticLabel;
  final bool includeSemantics;
  final bool haptic;
  final double scale;

  @override
  State<OrbitPressable> createState() => _OrbitPressableState();
}

class _OrbitPressableState extends State<OrbitPressable>
    with SingleTickerProviderStateMixin {
  // Press amount, 0 resting to 1 pressed. Unbounded so the spring can
  // overshoot slightly on press and release, which is what makes the
  // settle feel alive instead of mechanical.
  late final AnimationController _controller =
      AnimationController.unbounded(vsync: this);
  var _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    _pressed = value;
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = value ? 1 : 0;
      return;
    }
    _controller.animateWith(
      SpringSimulation(
        OrbitMotion.springSnappy,
        _controller.value,
        value ? 1 : 0,
        0,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final onLongPress = widget.onLongPress;
    final enabled = onTap != null || onLongPress != null;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final borderRadius =
        widget.customBorder == null ? widget.borderRadius : null;
    final content = AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final amount = _controller.value.clamp(-0.08, 1.08);
        final scale =
            !enabled || reduceMotion ? 1.0 : 1 - (1 - widget.scale) * amount;
        return Transform.scale(scale: scale, child: child);
      },
      child: Material(
        type: MaterialType.transparency,
        borderRadius: borderRadius,
        shape: widget.customBorder,
        clipBehavior: (borderRadius == null && widget.customBorder == null)
            ? Clip.none
            : Clip.antiAlias,
        child: InkWell(
          borderRadius: borderRadius,
          customBorder: widget.customBorder,
          onTap: onTap == null
              ? null
              : () {
                  if (widget.haptic) HapticFeedback.selectionClick();
                  onTap();
                },
          onLongPress: onLongPress == null
              ? null
              : () {
                  if (widget.haptic) HapticFeedback.mediumImpact();
                  onLongPress();
                },
          onHighlightChanged: _setPressed,
          child: widget.child,
        ),
      ),
    );
    // RenderMetaData participates in hit tests where RenderTransform does not.
    if (!widget.includeSemantics) return MetaData(child: content);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: content,
    );
  }
}

class OrbitPhotoTile extends StatelessWidget {
  const OrbitPhotoTile({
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
  final double? cellWidth;
  final double? cellHeight;
  final ValueChanged<double>? onAspectRatio;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final radius = BorderRadius.circular(OrbitRadii.gridTile);
    final animDuration = OrbitMotion.duration(context, OrbitMotion.fast);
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
          borderRadius: OrbitRadii.gridTile,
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
          scale: selected ? 0.92 : 1.0,
          duration: animDuration,
          curve: OrbitMotion.emphasizedDecelerate,
          child: child,
        ),
      );
    }
    return Stack(
      children: [
        GestureDetector(
          onLongPress: onLongPress,
          child: OrbitPressable(
            borderRadius: radius,
            scale: 0.94,
            haptic: false,
            semanticLabel: name,
            onTap: onTap,
            child: child,
          ),
        ),
        if (selected)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: OrbitColors.accent, width: 2.5),
                ),
              ),
            ),
          ),
        if (selecting)
          Positioned(
            top: 8,
            right: 8,
            child: IgnorePointer(
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: OrbitIcon(
                  selected ? OrbitGlyph.checkCircle : OrbitGlyph.circle,
                  key: ValueKey('select-check-$nodeId'),
                  size: 22,
                  filled: selected,
                  color:
                      selected ? OrbitColors.accent : OrbitColors.textSecondary,
                ),
              ),
            ),
          )
        else if (bytes != null)
          Positioned(
            top: 8,
            right: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.58),
                  borderRadius: BorderRadius.circular(OrbitRadii.full),
                ),
                child: Text(
                  formatBytes(bytes!),
                  style: orbitTabularStyle(
                    Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          height: 1.15,
                        ),
                  ),
                ),
              ),
            ),
          ),
        if (isVideo)
          Positioned(
            left: 8,
            bottom: 8,
            child: IgnorePointer(
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.52),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const OrbitIcon(
                  OrbitGlyph.play,
                  color: Colors.white,
                  size: 15,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Callers pass a [height] that grows with the text scale.
class OrbitFilterTabs extends StatelessWidget implements PreferredSizeWidget {
  const OrbitFilterTabs({
    super.key,
    required this.active,
    required this.onSelect,
    this.height = 48,
  });

  static const baseHeight = 48.0;

  final FileFilter active;
  final ValueChanged<FileFilter> onSelect;
  final double height;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    const filters = FileFilter.values;
    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: OrbitSpacing.page,
          vertical: 6,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < filters.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              _buildPill(context, theme, l10n, filters[i]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPill(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
    FileFilter filter,
  ) {
    final isActive = filter == active;
    final label = localizedFilterLabel(filter, l10n);
    return Center(
      child: Semantics(
        button: true,
        selected: isActive,
        label: label,
        child: AnimatedContainer(
          duration: OrbitMotion.duration(context, OrbitMotion.medium),
          curve: OrbitMotion.emphasizedDecelerate,
          constraints: const BoxConstraints(minHeight: 36),
          decoration: BoxDecoration(
            color: isActive ? OrbitColors.accent : OrbitColors.surfaceRaised,
            borderRadius: BorderRadius.circular(OrbitRadii.full),
            border: Border.all(
              color: isActive ? Colors.transparent : OrbitColors.hairline,
            ),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: OrbitColors.accent.withOpacity(
                        OrbitColors.isDark ? 0.28 : 0.24,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : const [],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('timeline-tab-${filter.name}'),
              customBorder: const StadiumBorder(),
              onTap: () {
                HapticFeedback.selectionClick();
                onSelect(filter);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Center(
                  widthFactor: 1.0,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: isActive
                          ? OrbitColors.onAccent
                          : OrbitColors.textSecondary,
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

class OrbitDateHeader extends StatelessWidget {
  const OrbitDateHeader({
    super.key,
    required this.label,
    required this.allSelected,
    required this.onToggle,
    this.textKey,
  });

  final String label;
  final bool allSelected;
  final VoidCallback onToggle;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          OrbitSpacing.five,
          OrbitSpacing.four,
          OrbitSpacing.two,
          OrbitSpacing.two,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                key: textKey,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: OrbitColors.textPrimary,
                ),
              ),
            ),
            IconButton(
              key: ValueKey('section-select-$label'),
              tooltip: context.l10n.actionSelectAll,
              onPressed: onToggle,
              icon: OrbitIcon(
                allSelected ? OrbitGlyph.checkCircle : OrbitGlyph.circle,
                size: 26,
                filled: allSelected,
                color:
                    allSelected ? OrbitColors.accent : OrbitColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TimelineSection {
  const TimelineSection(this.key, this.date);

  final GlobalKey key;
  final DateTime date;
}

const _scrubTrackExtent = 180.0;

class OrbitTimelineScroll extends StatefulWidget {
  const OrbitTimelineScroll({
    super.key,
    required this.controller,
    required this.sections,
    required this.topOffset,
    required this.labelFor,
    required this.child,
  });

  final ScrollController controller;
  final List<TimelineSection> sections;
  final double topOffset;
  final String Function(DateTime date) labelFor;
  final Widget child;

  @override
  State<OrbitTimelineScroll> createState() => _OrbitTimelineScrollState();
}

class _OrbitTimelineScrollState extends State<OrbitTimelineScroll> {
  static const _labelInterval = Duration(milliseconds: 80);
  Timer? _hideTimer;
  Timer? _labelTimer;
  final ValueNotifier<bool> _visible = ValueNotifier(false);
  final ValueNotifier<String?> _label = ValueNotifier(null);
  DateTime? _lastLabelUpdate;
  var _pendingFromDrag = false;

  @override
  void dispose() {
    _hideTimer?.cancel();
    _labelTimer?.cancel();
    _visible.dispose();
    _label.dispose();
    super.dispose();
  }

  void _show() {
    if (!_visible.value) _visible.value = true;
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) _visible.value = false;
    });
  }

  void _updateLabel({bool fromDrag = false}) {
    if (widget.sections.isEmpty) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final viewportTop = box.localToGlobal(Offset.zero).dy;
    var current = widget.sections.first;
    for (final section in widget.sections) {
      final header =
          section.key.currentContext?.findRenderObject() as RenderBox?;
      if (header == null || !header.hasSize) continue;
      final top = header.localToGlobal(Offset.zero).dy - viewportTop;
      if (top <= widget.topOffset + 4) current = section;
    }
    final label = widget.labelFor(current.date);
    final previous = _label.value;
    if (label != previous) {
      if (fromDrag && previous != null) {
        HapticFeedback.selectionClick();
      }
      _label.value = label;
    }
  }

  void _requestLabelUpdate({bool fromDrag = false}) {
    if (fromDrag) _pendingFromDrag = true;
    final now = DateTime.now();
    final last = _lastLabelUpdate;
    if (last == null || now.difference(last) >= _labelInterval) {
      _labelTimer?.cancel();
      _labelTimer = null;
      _lastLabelUpdate = now;
      final drag = _pendingFromDrag;
      _pendingFromDrag = false;
      _updateLabel(fromDrag: drag);
      return;
    }
    if (_labelTimer != null) return;
    _labelTimer = Timer(_labelInterval - now.difference(last), () {
      _labelTimer = null;
      if (!mounted) return;
      _lastLabelUpdate = DateTime.now();
      final drag = _pendingFromDrag;
      _pendingFromDrag = false;
      _updateLabel(fromDrag: drag);
    });
  }

  void _onDrag(DragUpdateDetails details) {
    _show();
    final controller = widget.controller;
    if (!controller.hasClients) return;
    final max = controller.position.maxScrollExtent;
    if (max <= 0) return;
    final target =
        (controller.offset + details.delta.dy / _scrubTrackExtent * max)
            .clamp(0.0, max)
            .toDouble();
    controller.jumpTo(target);
    _requestLabelUpdate(fromDrag: true);
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification) {
      _show();
      _requestLabelUpdate();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final showPill = widget.sections.length >= 2;
    final fallbackLabel = widget.sections.isEmpty
        ? ''
        : widget.labelFor(widget.sections.first.date);
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _onScrollNotification,
          child: widget.child,
        ),
        if (showPill)
          Positioned(
            right: 8,
            top: 0,
            bottom: 0,
            child: Center(
              child: ValueListenableBuilder<bool>(
                valueListenable: _visible,
                builder: (context, visible, _) => AnimatedOpacity(
                  opacity: visible ? 1 : 0,
                  duration: OrbitMotion.duration(context, OrbitMotion.fast),
                  curve: OrbitMotion.emphasizedDecelerate,
                  child: IgnorePointer(
                    ignoring: !visible,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: _onDrag,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: OrbitColors.surfaceRaised.withOpacity(0.94),
                          borderRadius: BorderRadius.circular(OrbitRadii.full),
                          border: Border.all(color: OrbitColors.hairline),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.18),
                              blurRadius: 12,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OrbitIcon(
                              OrbitGlyph.chevronUp,
                              size: 16,
                              color: OrbitColors.textPrimary,
                            ),
                            ValueListenableBuilder<String?>(
                              valueListenable: _label,
                              builder: (context, label, _) => Text(
                                label ?? fallbackLabel,
                                style: orbitTabularStyle(
                                  Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: OrbitColors.textPrimary,
                                      ),
                                ),
                              ),
                            ),
                            OrbitIcon(
                              OrbitGlyph.chevronDown,
                              size: 16,
                              color: OrbitColors.textPrimary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One proportional category slice rendered inside [OrbitStorageDial].
class OrbitStorageSegment {
  const OrbitStorageSegment({required this.bytes, required this.color});

  final int bytes;
  final Color color;
}

/// Precision 260-degree open-bottom radial dial displaying total vault storage
/// broken down by category with rounded glowing arcs and subtle dial ticks.
class OrbitStorageDial extends StatelessWidget {
  const OrbitStorageDial({
    super.key,
    required this.totalBytes,
    required this.segments,
    this.size = 94,
    this.totalKey,
  });

  final int totalBytes;
  final List<OrbitStorageSegment> segments;
  final double size;
  final Key? totalKey;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isDark = OrbitColors.isDark;
    final trackColor =
        isDark ? OrbitColors.surface : OrbitColors.hairline.withOpacity(0.65);
    final tickColor = OrbitColors.hairline.withOpacity(isDark ? 0.55 : 0.72);
    final duration = OrbitMotion.duration(context, OrbitMotion.slow);
    final fontSize = (size * 0.145).clamp(13.0, 17.0).toDouble();

    return SizedBox(
      width: size,
      height: size * 0.90,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: duration,
        curve: OrbitMotion.emphasizedDecelerate,
        builder: (context, progress, _) => CustomPaint(
          painter: _StorageDialPainter(
            totalBytes: totalBytes,
            segments: segments,
            progress: progress,
            trackColor: trackColor,
            tickColor: tickColor,
            isDark: isDark,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  size * 0.21,
                  size * 0.06,
                  size * 0.21,
                  size * 0.02,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatBytes(totalBytes),
                    key: totalKey,
                    maxLines: 1,
                    style: orbitTabularStyle(
                      Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: fontSize,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: OrbitColors.textPrimary,
                          ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 2,
                child: ExcludeSemantics(
                  child: OrbitIcon(
                    OrbitGlyph.shieldCheck,
                    size: (size * 0.16).clamp(14.0, 18.0).toDouble(),
                    filled: true,
                    color: OrbitColors.accent,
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

class _StorageDialPainter extends CustomPainter {
  const _StorageDialPainter({
    required this.totalBytes,
    required this.segments,
    required this.progress,
    required this.trackColor,
    required this.tickColor,
    required this.isDark,
  });

  final int totalBytes;
  final List<OrbitStorageSegment> segments;
  final double progress;
  final Color trackColor;
  final Color tickColor;
  final bool isDark;

  static const double _startAngle = 140 * math.pi / 180;
  static const double _sweepTotal = 260 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.5;
    final center = Offset(size.width / 2, size.height * 0.54);
    final radius = math.min(size.width, size.height) / 2 - stroke / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Subtle radial dial ticks inside the 260-degree arc.
    final tickPaint = Paint()
      ..color = tickColor
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    const tickCount = 13;
    final outerTick = radius - 9.0;
    final innerTick = outerTick - 2.6;
    for (var i = 0; i < tickCount; i++) {
      final angle = _startAngle + _sweepTotal * (i / (tickCount - 1));
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);
      canvas.drawLine(
        Offset(center.dx + cosA * innerTick, center.dy + sinA * innerTick),
        Offset(center.dx + cosA * outerTick, center.dy + sinA * outerTick),
        tickPaint,
      );
    }

    // Recessed track arc.
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawArc(rect, _startAngle, _sweepTotal, false, trackPaint);

    final active = [
      for (final segment in segments)
        if (segment.bytes > 0) segment,
    ];
    if (active.isEmpty || totalBytes <= 0 || progress <= 0) return;

    final gap = active.length > 1 ? 0.25 : 0.0;
    final usable = math.max(0.0, _sweepTotal - gap * (active.length - 1));
    final minSweep = math.min(0.08, usable / active.length);
    final raw = [
      for (final segment in active)
        math.max(minSweep, usable * (segment.bytes / totalBytes)),
    ];
    final sum = raw.fold<double>(0, (a, b) => a + b);
    final scale = sum > 0 ? usable / sum : 0.0;

    var cursor = _startAngle;
    for (var i = 0; i < active.length; i++) {
      final fullSweep = raw[i] * scale;
      final sweep = fullSweep * progress;
      if (sweep > 0.001) {
        final glowPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke + 4.0
          ..strokeCap = StrokeCap.round
          ..color = active[i].color.withOpacity(isDark ? 0.20 : 0.12);
        canvas.drawArc(rect, cursor, sweep, false, glowPaint);

        final arcPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = active[i].color;
        canvas.drawArc(rect, cursor, sweep, false, arcPaint);
      }
      cursor += fullSweep + gap;
    }
  }

  @override
  bool shouldRepaint(_StorageDialPainter oldDelegate) =>
      oldDelegate.totalBytes != totalBytes ||
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.tickColor != tickColor ||
      oldDelegate.isDark != isDark ||
      oldDelegate.segments.length != segments.length ||
      _segmentsChanged(oldDelegate.segments, segments);

  static bool _segmentsChanged(
    List<OrbitStorageSegment> a,
    List<OrbitStorageSegment> b,
  ) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].bytes != b[i].bytes || a[i].color != b[i].color) return true;
    }
    return false;
  }
}
