import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import 'components.dart';
import 'motion.dart';
import 'orbit_icons.dart';
import 'theme.dart';
import 'tokens.dart';

/// Shared "calm" surface language introduced by the Settings redesign
/// (0.31.3) and reused across Home, the library pages, the viewer sheets, and
/// menus so every screen reads as one product:
///
/// * a true-black (dark) or quiet canvas page with a centered 20sp title and a
///   circular 44dp back button ([CleanPageHeader]),
/// * grouped content inside 24dp focus-block cards with a hairline rim and
///   inset dividers ([CleanGroupCard], [CleanSliverCard], [CleanSliverList]),
/// * quiet sentence-case section labels ([CleanSectionLabel]),
/// * single-line rows with a monochrome 21dp glyph, a 15.5sp title, optional
///   subtitle, value, trailing widget, and chevron ([CleanRow]).
///
/// Prefer these over bespoke cards, tinted icon tiles, and uppercase labels.
abstract final class CleanMetrics {
  static const double cardRadius = 24;
  static const double rowHorizontalPadding = 18;
  static const double rowVerticalPadding = 15;
  static const double rowMinHeight = 58;
  static const double glyphSize = 21;
  static const double headerHeight = 48;
  static const double maxContentWidth = 720;
}

/// Horizontal inset that centers content at [CleanMetrics.maxContentWidth].
double cleanContentInset(double maxWidth) =>
    maxWidth > CleanMetrics.maxContentWidth
        ? (maxWidth - CleanMetrics.maxContentWidth) / 2
        : 0.0;

/// Circular subtle button used for back and header actions.
/// Keeps the visual rim at [size] while guaranteeing at least a 48×48dp hit target.
class CleanCircleButton extends StatelessWidget {
  const CleanCircleButton({
    super.key,
    required this.glyph,
    required this.tooltip,
    required this.onPressed,
    this.size = 44,
    this.iconSize = 20,
    this.filled = false,
  });

  final OrbitGlyph glyph;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final hitSize = math.max(48.0, size);
    return SizedBox(
      width: hitSize,
      height: hitSize,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          fixedSize: Size.square(hitSize),
          minimumSize: Size.square(hitSize),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed!();
              },
        icon: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: OrbitColors.settingsSubtleButton,
            shape: BoxShape.circle,
            border: Border.all(color: OrbitColors.settingsCardBorder),
          ),
          alignment: Alignment.center,
          child: OrbitIcon(
            glyph,
            size: iconSize,
            filled: filled,
            color: OrbitColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

/// Centered-title header with a circular back button and optional trailing
/// actions, matching the Settings sub-pages.
class CleanPageHeader extends StatelessWidget {
  const CleanPageHeader({
    super.key,
    required this.title,
    this.titleKey,
    this.backKey,
    this.onBack,
    this.showBack = true,
    this.actions = const [],
    this.padding,
  });

  final String title;
  final Key? titleKey;
  final Key? backKey;
  final VoidCallback? onBack;
  final bool showBack;
  final List<Widget> actions;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sidePad = 56.0 * (actions.length > 1 ? actions.length : 1);
    return Padding(
      padding: padding ??
          const EdgeInsets.fromLTRB(
              OrbitSpacing.page, 10, OrbitSpacing.page, 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CleanMetrics.headerHeight),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (showBack)
              Align(
                alignment: Alignment.centerLeft,
                child: CleanCircleButton(
                  key: backKey,
                  glyph: OrbitGlyph.chevronLeft,
                  tooltip: l10n.actionBack,
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                ),
              ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: sidePad),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  key: titleKey,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: cleanTitleStyle(context),
                ),
              ),
            ),
            if (actions.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < actions.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      actions[i],
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 20sp / w700 page title used by [CleanPageHeader].
TextStyle? cleanTitleStyle(BuildContext context) =>
    Theme.of(context).textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: OrbitColors.textPrimary,
        );

/// Full page scaffold: canvas background, [CleanPageHeader], and a centered
/// scrolling body. Use [body] for custom scroll views, or [children] for a
/// simple padded list.
class CleanPageScaffold extends StatelessWidget {
  const CleanPageScaffold({
    super.key,
    required this.title,
    this.titleKey,
    this.backKey,
    this.actions = const [],
    this.children,
    this.body,
    this.floatingActionButton,
    this.bottomBar,
    this.showBack = true,
  }) : assert(children != null || body != null);

  final String title;
  final Key? titleKey;
  final Key? backKey;
  final List<Widget> actions;
  final List<Widget>? children;
  final Widget? body;
  final Widget? floatingActionButton;
  final Widget? bottomBar;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: OrbitColors.settingsBackground,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: bottomBar,
        body: SafeArea(
          bottom: bottomBar == null,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final inset = cleanContentInset(constraints.maxWidth);
              return Column(
                children: [
                  CleanPageHeader(
                    title: title,
                    titleKey: titleKey,
                    backKey: backKey,
                    actions: actions,
                    showBack: showBack,
                    padding: EdgeInsets.fromLTRB(
                      OrbitSpacing.page + inset,
                      10,
                      OrbitSpacing.page + inset,
                      14,
                    ),
                  ),
                  Expanded(
                    child: body ??
                        ListView(
                          padding: EdgeInsets.fromLTRB(
                            OrbitSpacing.page + inset,
                            4,
                            OrbitSpacing.page + inset,
                            36,
                          ),
                          children: children!,
                        ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Focus-block card grouping rows with inset hairline dividers.
class CleanGroupCard extends StatelessWidget {
  const CleanGroupCard({
    super.key,
    required this.children,
    this.padding,
    this.dividers = true,
    this.color,
    this.borderColor,
    this.dividerColor,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final bool dividers;
  final Color? color;
  final Color? borderColor;
  final Color? dividerColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? OrbitColors.settingsCard,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CleanMetrics.cardRadius),
        side: BorderSide(color: borderColor ?? OrbitColors.settingsCardBorder),
      ),
      child: Padding(
        padding: padding ?? EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0 && dividers) CleanDivider(color: dividerColor),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Calm focus-block sliver matching [CleanGroupCard] for lazy list timelines.
class CleanSliverCard extends StatelessWidget {
  const CleanSliverCard({
    super.key,
    required this.sliver,
    this.color,
    this.borderColor,
  });

  final Widget sliver;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final radius = BorderRadius.circular(CleanMetrics.cardRadius);
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: color ?? OrbitColors.settingsCard,
        borderRadius: radius,
      ),
      sliver: DecoratedSliver(
        decoration: ShapeDecoration(
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: borderColor ?? OrbitColors.settingsCardBorder,
            ),
          ),
        ),
        sliver: sliver,
      ),
    );
  }
}

/// Padded [CleanSliverCard] backed by a lazy [SliverList.builder] that
/// interleaves [CleanDivider]s and clips first/last rows to the 24dp card
/// corners so selection tints and ink ripples never bleed outside the rim.
class CleanSliverList extends StatelessWidget {
  const CleanSliverList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.padding = EdgeInsets.zero,
    this.dividerIndent = CleanMetrics.rowHorizontalPadding,
    this.dividerColor,
    this.color,
    this.borderColor,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsetsGeometry padding;
  final double dividerIndent;
  final Color? dividerColor;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    if (itemCount <= 0) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    const cardRadius = Radius.circular(CleanMetrics.cardRadius);
    return SliverPadding(
      padding: padding,
      sliver: CleanSliverCard(
        color: color,
        borderColor: borderColor,
        sliver: SliverList.builder(
          itemCount: itemCount * 2 - 1,
          itemBuilder: (context, index) {
            if (index.isOdd) {
              return CleanDivider(indent: dividerIndent, color: dividerColor);
            }
            final itemIndex = index ~/ 2;
            final isFirst = itemIndex == 0;
            final isLast = itemIndex == itemCount - 1;
            final borderRadius = isFirst || isLast
                ? BorderRadius.vertical(
                    top: isFirst ? cardRadius : Radius.zero,
                    bottom: isLast ? cardRadius : Radius.zero,
                  )
                : BorderRadius.zero;
            return Material(
              type: MaterialType.transparency,
              borderRadius: isFirst || isLast ? borderRadius : null,
              clipBehavior: isFirst || isLast ? Clip.antiAlias : Clip.none,
              child: itemBuilder(context, itemIndex),
            );
          },
        ),
      ),
    );
  }
}

/// Inset hairline divider used between rows inside a [CleanGroupCard].
class CleanDivider extends StatelessWidget {
  const CleanDivider({
    super.key,
    this.indent = CleanMetrics.rowHorizontalPadding,
    this.color,
  });

  final double indent;
  final Color? color;

  @override
  Widget build(BuildContext context) => Divider(
        height: 1,
        thickness: 1,
        indent: indent,
        endIndent: CleanMetrics.rowHorizontalPadding,
        color: color ?? OrbitColors.settingsDivider,
      );
}

/// Quiet sentence-case section label placed above a [CleanGroupCard].
class CleanSectionLabel extends StatelessWidget {
  const CleanSectionLabel(this.label, {super.key, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: OrbitColors.textSecondary,
          ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 4, 10),
      child: trailing == null
          ? text
          : Row(children: [Expanded(child: text), trailing!]),
    );
  }
}

/// Settings-style row: monochrome glyph, title, optional subtitle, value,
/// trailing widget, and chevron when tappable.
class CleanRow extends StatelessWidget {
  const CleanRow({
    super.key,
    required this.title,
    this.glyph,
    this.leading,
    this.subtitle,
    this.value,
    this.trailing,
    this.showChevron = true,
    this.busy = false,
    this.destructive = false,
    this.onTap,
    this.onLongPress,
  });

  final String title;
  final OrbitGlyph? glyph;
  final Widget? leading;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final bool showChevron;
  final bool busy;
  final bool destructive;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = destructive ? OrbitColors.danger : OrbitColors.textPrimary;
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CleanMetrics.rowMinHeight),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: CleanMetrics.rowHorizontalPadding,
          vertical: subtitle == null ? CleanMetrics.rowVerticalPadding - 3 : 12,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 14),
            ] else if (glyph != null) ...[
              OrbitIcon(glyph!, size: CleanMetrics.glyphSize, color: fg),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: fg,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: OrbitColors.textSecondary,
                        height: 1.38,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (busy)
              const Padding(
                padding: EdgeInsets.only(left: OrbitSpacing.two),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else ...[
              if (value != null) ...[
                const SizedBox(width: OrbitSpacing.two),
                Text(
                  value!,
                  style: orbitTabularStyle(
                    theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 14.5,
                      color: OrbitColors.textSecondary,
                    ),
                  ),
                ),
              ],
              if (trailing != null) ...[
                const SizedBox(width: OrbitSpacing.two),
                trailing!,
              ],
              if (onTap != null && showChevron) ...[
                const SizedBox(width: 6),
                OrbitIcon(
                  OrbitGlyph.chevronRight,
                  size: 18,
                  color: OrbitColors.textSecondary.withOpacity(0.75),
                ),
              ],
            ],
          ],
        ),
      ),
    );
    if ((onTap == null && onLongPress == null) || busy) {
      return content;
    }
    return OrbitPressable(
      includeSemantics: false,
      scale: 0.985,
      onTap: onTap,
      onLongPress: onLongPress,
      child: content,
    );
  }
}

/// Shared inline error banner with live-region semantics for forms and flows.
class CleanInlineError extends StatelessWidget {
  const CleanInlineError({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(OrbitSpacing.three),
        decoration: BoxDecoration(
          color: OrbitColors.danger.withOpacity(0.08),
          borderRadius: BorderRadius.circular(OrbitRadii.medium),
          border: Border.all(color: OrbitColors.danger.withOpacity(0.24)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: OrbitIcon(
                OrbitGlyph.alert,
                size: 18,
                color: OrbitColors.danger,
              ),
            ),
            const SizedBox(width: OrbitSpacing.two),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: OrbitColors.danger),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Quiet empty state inside a [CleanGroupCard] with a monochrome 21dp glyph
/// instead of a large tinted circle blob.
class CleanEmptyCard extends StatelessWidget {
  const CleanEmptyCard({
    super.key,
    this.glyph,
    this.icon,
    required this.title,
    required this.body,
    this.primaryLabel,
    this.onPrimary,
    this.primaryKey,
    this.secondaryLabel,
    this.onSecondary,
    this.iconColor,
  }) : assert(glyph != null || icon != null);

  final OrbitGlyph? glyph;
  final IconData? icon;
  final String title;
  final String body;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final Key? primaryKey;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = iconColor ?? OrbitColors.textSecondary;
    return Center(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.symmetric(
          horizontal: OrbitSpacing.page,
          vertical: OrbitSpacing.three,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: CleanGroupCard(
            dividers: false,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: OrbitColors.settingsSubtleButton,
                    shape: BoxShape.circle,
                    border: Border.all(color: OrbitColors.settingsCardBorder),
                  ),
                  alignment: Alignment.center,
                  child: glyph != null
                      ? OrbitIcon(
                          glyph!,
                          size: CleanMetrics.glyphSize,
                          color: fg,
                        )
                      : Icon(
                          icon,
                          size: CleanMetrics.glyphSize,
                          color: fg,
                        ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: OrbitColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  color: OrbitColors.textSecondary,
                  height: 1.45,
                ),
              ),
              if (primaryLabel != null || secondaryLabel != null) ...[
                const SizedBox(height: 20),
                Wrap(
                  spacing: OrbitSpacing.two,
                  runSpacing: OrbitSpacing.two,
                  alignment: WrapAlignment.center,
                  children: [
                    if (primaryLabel != null)
                      FilledButton(
                        key: primaryKey,
                        style: FilledButton.styleFrom(
                          backgroundColor: OrbitColors.settingsCta,
                          foregroundColor: OrbitColors.settingsCtaForeground,
                          disabledBackgroundColor:
                              OrbitColors.settingsSubtleButton,
                          disabledForegroundColor: OrbitColors.textSecondary,
                          shape: const StadiumBorder(),
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 11,
                          ),
                        ),
                        onPressed: onPrimary,
                        child: Text(primaryLabel!),
                      ),
                    if (secondaryLabel != null)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: OrbitColors.settingsSubtleButton,
                          foregroundColor: OrbitColors.textPrimary,
                          disabledForegroundColor: OrbitColors.textSecondary,
                          side: BorderSide(
                            color: OrbitColors.settingsCardBorder,
                          ),
                          shape: const StadiumBorder(),
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 11,
                          ),
                        ),
                        onPressed: onSecondary,
                        child: Text(secondaryLabel!),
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

/// Consistent calm pill search field matching [CleanGroupCard] surfaces.
class CleanSearchField extends StatelessWidget {
  const CleanSearchField({
    super.key,
    this.fieldKey,
    this.clearKey,
    required this.controller,
    this.focusNode,
    this.autofocus = false,
    required this.hintText,
    required this.hasQuery,
    this.focused = false,
    this.gradient,
    required this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.clearTooltip,
  });

  final Key? fieldKey;
  final Key? clearKey;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final String hintText;
  final bool hasQuery;
  final bool focused;
  final Gradient? gradient;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final String? clearTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedContainer(
      duration: OrbitMotion.duration(context, OrbitMotion.fast),
      constraints: const BoxConstraints(minHeight: 48),
      padding: EdgeInsets.only(
        left: 14,
        right: hasQuery && onClear != null ? 0 : 14,
      ),
      decoration: BoxDecoration(
        color: gradient == null ? OrbitColors.settingsCard : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(OrbitRadii.full),
        border: Border.all(
          color: focused
              ? OrbitColors.settingsSegmentBorder
              : gradient != null
                  ? OrbitColors.accent.withOpacity(0.35)
                  : OrbitColors.settingsCardBorder,
        ),
      ),
      child: Row(
        children: [
          OrbitIcon(
            OrbitGlyph.search,
            size: 19,
            color: OrbitColors.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: fieldKey,
              controller: controller,
              focusNode: focusNode,
              autofocus: autofocus,
              textInputAction: TextInputAction.search,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 15,
                color: OrbitColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 15,
                  color: OrbitColors.textSecondary,
                ),
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 11),
              ),
              onChanged: onChanged,
              onSubmitted: onSubmitted,
            ),
          ),
          if (hasQuery && onClear != null)
            IconButton(
              key: clearKey,
              tooltip: clearTooltip ?? context.l10n.searchClearTooltip,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              padding: EdgeInsets.zero,
              onPressed: () {
                HapticFeedback.selectionClick();
                onClear!();
              },
              icon: OrbitIcon(
                OrbitGlyph.close,
                size: 17,
                color: OrbitColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
