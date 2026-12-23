import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db/database.dart';
import 'l10n/l10n.dart';
import 'library/library_screen.dart';
import 'library/recent_screen.dart';
import 'library/search_screen.dart';
import 'library/transfers_screen.dart';
import 'main.dart';
import 'media/media_home_screen.dart';
import 'media/media_providers.dart';
import 'settings/settings_screen.dart';
import 'transfers/transfer_ui.dart';
import 'ui/components.dart';
import 'ui/motion.dart';
import 'ui/orbit_icons.dart';
import 'ui/theme.dart';
import 'ui/tokens.dart';
import 'updates/update_controller.dart';
import 'updates/update_sheet.dart';

/// Three bottom tabs: Library, Recent, Settings. Transfers opens over the
/// current tab from the top bar or the progress pill so it stays one tap
/// away without taking a permanent bottom bar seat.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  // Build each tab on first visit and keep it alive afterwards. Settings and
  // Recent then add zero startup queries, while returning to a tab stays
  // instant with its scroll position and loaded pages intact.
  final Set<int> _visitedTabs = {0};

  @override
  void initState() {
    super.initState();
    // Tabs selected from elsewhere (Recent View all, onboarding) bypass
    // _select, so visited tracking has to follow the provider itself.
    ref.listenManual<int>(selectedTabProvider, (_, next) {
      if (_visitedTabs.add(next)) setState(() {});
    });
  }

  void _select(int index) {
    final transfersOpen = ref.read(transfersOpenProvider);
    if (!transfersOpen && ref.read(selectedTabProvider) == index) return;
    HapticFeedback.selectionClick();
    _visitedTabs.add(index);
    if (transfersOpen) ref.read(transfersOpenProvider.notifier).state = false;
    ref.read(selectedTabProvider.notifier).state = index;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final index = ref.watch(selectedTabProvider);
    final path = ref.watch(libraryPathProvider);
    final transfersOpen = ref.watch(transfersOpenProvider);
    final showUpdateBanner = ref.watch(
      updateControllerProvider.select((state) => state.showBanner),
    );
    final wide = MediaQuery.sizeOf(context).width >= 720;
    // Media reads Telegram channels, so a local vault does not offer it.
    final hasMedia = ref.watch(mediaChannelSourceProvider) != null;
    final tabStack = IndexedStack(
      index: index,
      children: [
        const LibraryScreen(),
        if (_visitedTabs.contains(1))
          RecentScreen(onBrowseLibrary: () => _select(0))
        else
          const SizedBox.shrink(),
        if (_visitedTabs.contains(2))
          const SettingsScreen()
        else
          const SizedBox.shrink(),
        if (hasMedia)
          if (_visitedTabs.contains(3))
            const MediaHomeScreen()
          else
            const SizedBox.shrink(),
      ],
    );
    // Keep the tab stack mounted under Transfers so opening it and coming
    // back never reloads page one, counts, sizes, or thumbnail state.
    final screen = Stack(
      children: [
        Positioned.fill(
          child: Offstage(
            offstage: transfersOpen,
            child: TickerMode(enabled: !transfersOpen, child: tabStack),
          ),
        ),
        if (transfersOpen) const Positioned.fill(child: _TransfersOverlay()),
      ],
    );
    final navSegments = [
      (
        key: 'library',
        glyph: OrbitGlyph.library,
        label: l10n.tabLibrary,
      ),
      (
        key: 'recent',
        glyph: OrbitGlyph.recent,
        label: l10n.tabRecent,
      ),
      (
        key: 'settings',
        glyph: OrbitGlyph.settings,
        label: l10n.tabSettings,
      ),
      if (hasMedia)
        (
          key: 'media',
          glyph: OrbitGlyph.play,
          label: l10n.tabMedia,
        ),
    ];
    final rimOpacity = OrbitColors.isDark ? 0.65 : 0.75;
    final railGlass = Container(
      decoration: BoxDecoration(
        color: OrbitColors.surfaceRaised,
        borderRadius: const BorderRadius.all(Radius.circular(OrbitRadii.nav)),
        border: Border.all(
          color: OrbitColors.hairline.withOpacity(rimOpacity),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(OrbitColors.isDark ? 0.28 : 0.07),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: NavigationRail(
        selectedIndex: index,
        onDestinationSelected: _select,
        leading: const Padding(
          padding: EdgeInsets.fromLTRB(0, 14, 0, 8),
          child: _OrbitMark(),
        ),
        destinations: [
          NavigationRailDestination(
            icon: const OrbitIcon(
              OrbitGlyph.library,
              key: ValueKey('rail-library'),
              size: 22,
            ),
            selectedIcon: const OrbitIcon(
              OrbitGlyph.library,
              size: 22,
              filled: true,
            ),
            label: Text(l10n.tabLibrary),
          ),
          NavigationRailDestination(
            icon: const OrbitIcon(
              OrbitGlyph.recent,
              key: ValueKey('rail-recent'),
              size: 22,
            ),
            selectedIcon: const OrbitIcon(
              OrbitGlyph.recent,
              size: 22,
              filled: true,
            ),
            label: Text(l10n.tabRecent),
          ),
          NavigationRailDestination(
            icon: const OrbitIcon(
              OrbitGlyph.settings,
              key: ValueKey('rail-settings'),
              size: 22,
            ),
            selectedIcon: const OrbitIcon(
              OrbitGlyph.settings,
              size: 22,
              filled: true,
            ),
            label: Text(l10n.tabSettings),
          ),
          if (hasMedia)
            NavigationRailDestination(
              icon: const OrbitIcon(
                OrbitGlyph.play,
                key: ValueKey('rail-media'),
                size: 22,
              ),
              selectedIcon: const OrbitIcon(
                OrbitGlyph.play,
                size: 22,
                filled: true,
              ),
              label: Text(l10n.tabMedia),
            ),
        ],
      ),
    );
    final body = wide
        ? Row(
            children: [
              SafeArea(
                right: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
                  child: railGlass,
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: _TabTransition(index: index, child: screen),
                  ),
                ),
              ),
            ],
          )
        : _TabTransition(index: index, child: screen);
    final navRadius = BorderRadius.circular(OrbitRadii.nav);
    final navGlass = Container(
      decoration: BoxDecoration(
        color: OrbitColors.surfaceRaised,
        borderRadius: navRadius,
        border: Border.all(
          color: OrbitColors.hairline.withOpacity(rimOpacity),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(OrbitColors.isDark ? 0.30 : 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 62,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              for (var i = 0; i < navSegments.length; i++)
                Flexible(
                  flex: i == index ? 3 : 2,
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: navSegments[i].label,
                    child: InkWell(
                      key: ValueKey('tab-${navSegments[i].key}'),
                      customBorder: const StadiumBorder(),
                      onTap: () => _select(i),
                      child: Center(
                        child: AnimatedContainer(
                          duration: OrbitMotion.duration(
                            context,
                            OrbitMotion.medium,
                          ),
                          curve: OrbitMotion.emphasizedDecelerate,
                          height: 46,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                          ),
                          decoration: BoxDecoration(
                            color: i == index
                                ? OrbitColors.accentSoft
                                : Colors.transparent,
                            borderRadius:
                                BorderRadius.circular(OrbitRadii.full),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                OrbitIcon(
                                  navSegments[i].glyph,
                                  size: 23,
                                  filled: i == index,
                                  color: i == index
                                      ? OrbitColors.accent
                                      : OrbitColors.textSecondary,
                                ),
                                if (i == index) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    navSegments[i].label,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          color: OrbitColors.accent,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0.1,
                                        ),
                                  ),
                                ],
                              ],
                            ),
                          ),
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
    final mainBody = wide
        ? SafeArea(
            top: false,
            bottom: false,
            child: Column(
              children: [
                Expanded(child: body),
                if (!transfersOpen)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: const _TransferPill(),
                    ),
                  ),
              ],
            ),
          )
        : body;
    final scaffoldBody = showUpdateBanner
        ? Column(
            children: [
              const _UpdateBanner(),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: mainBody,
                ),
              ),
            ],
          )
        : mainBody;
    final scaffold = OrbitBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: wide
            ? scaffoldBody
            : Stack(
                children: [
                  Positioned.fill(child: scaffoldBody),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 22,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              OrbitColors.background.withOpacity(0.0),
                              OrbitColors.background,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: wide
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!transfersOpen) const _TransferPill(),
                      if (!transfersOpen)
                        const SizedBox(height: OrbitSpacing.one),
                      Row(
                        children: [
                          Expanded(child: navGlass),
                          const SizedBox(width: 12),
                          const _NavSearchButton(),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
    return PopScope(
      canPop: !transfersOpen && (index != 0 || path.isEmpty),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (transfersOpen) {
          ref.read(transfersOpenProvider.notifier).state = false;
          return;
        }
        if (index != 0 || path.isEmpty) return;
        ref.read(libraryPathProvider.notifier).state =
            path.sublist(0, path.length - 1);
      },
      child: scaffold,
    );
  }
}

class _NavSearchButton extends ConsumerStatefulWidget {
  const _NavSearchButton();

  @override
  ConsumerState<_NavSearchButton> createState() => _NavSearchButtonState();
}

class _NavSearchButtonState extends ConsumerState<_NavSearchButton> {
  var _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    return Semantics(
      label: context.l10n.librarySearchTooltip,
      button: true,
      child: AnimatedScale(
        scale: _pressed && !disableAnimations ? 0.92 : 1.0,
        duration: OrbitMotion.duration(context, OrbitMotion.fast),
        curve: OrbitMotion.emphasizedDecelerate,
        child: Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            color: OrbitColors.surfaceRaised,
            shape: BoxShape.circle,
            border: Border.all(
              color: OrbitColors.hairline.withOpacity(
                OrbitColors.isDark ? 0.65 : 0.75,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(
                  OrbitColors.isDark ? 0.30 : 0.08,
                ),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const ValueKey('nav-search'),
              customBorder: const CircleBorder(),
              onHighlightChanged: _setPressed,
              onTap: () async {
                HapticFeedback.selectionClick();
                final folder = await Navigator.of(context).push<NodeRow>(
                  MaterialPageRoute<NodeRow>(
                    builder: (_) => const SearchScreen(),
                  ),
                );
                if (folder == null || !context.mounted) return;
                await revealFolder(ref, folder.id);
                ref.read(selectedTabProvider.notifier).state = 0;
              },
              child: SizedBox.expand(
                child: Center(
                  child: OrbitIcon(
                    OrbitGlyph.search,
                    size: 25,
                    color: OrbitColors.textPrimary,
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

class _UpdateBanner extends ConsumerWidget {
  const _UpdateBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(updateControllerProvider);
    final release = state.release;
    if (!state.showBanner || release == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final radius = BorderRadius.circular(OrbitRadii.large);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          OrbitSpacing.page,
          OrbitSpacing.two,
          OrbitSpacing.page,
          OrbitSpacing.two,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: OrbitColors.surfaceRaised,
                borderRadius: radius,
                border: Border.all(
                  color: OrbitColors.hairline.withOpacity(
                    OrbitColors.isDark ? 0.55 : 0.65,
                  ),
                ),
              ),
              child: Material(
                type: MaterialType.transparency,
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const ValueKey('update-banner'),
                  borderRadius: radius,
                  onTap: () => showUpdateSheet(context),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final largeText =
                          MediaQuery.textScalerOf(context).scale(14) > 19;
                      final stacked = constraints.maxWidth < 360 || largeText;
                      final badge = IconBadge(
                        glyph: OrbitGlyph.download,
                        color: OrbitColors.accent,
                        size: 32,
                      );
                      final title = Text(
                        l10n.updateBannerTitle(release.version),
                        style: theme.textTheme.titleSmall,
                      );
                      final updateButton = TextButton(
                        key: const ValueKey('update-now'),
                        onPressed: () => showUpdateSheet(context),
                        child: Text(l10n.actionUpdate),
                      );
                      final dismissButton = IconButton(
                        key: const ValueKey('update-dismiss'),
                        tooltip: l10n.updateBannerDismissTooltip,
                        onPressed: () => ref
                            .read(updateControllerProvider.notifier)
                            .dismissBanner(),
                        icon: const OrbitIcon(OrbitGlyph.close, size: 20),
                      );
                      if (stacked) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(
                            OrbitSpacing.three,
                            OrbitSpacing.two,
                            OrbitSpacing.one,
                            OrbitSpacing.one,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  badge,
                                  const SizedBox(width: OrbitSpacing.two),
                                  Expanded(child: title),
                                ],
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [updateButton, dismissButton],
                              ),
                            ],
                          ),
                        );
                      }
                      return ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            OrbitSpacing.three,
                            OrbitSpacing.one,
                            OrbitSpacing.one,
                            OrbitSpacing.one,
                          ),
                          child: Row(
                            children: [
                              badge,
                              const SizedBox(width: OrbitSpacing.two),
                              Expanded(child: title),
                              updateButton,
                              dismissButton,
                            ],
                          ),
                        ),
                      );
                    },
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

class _TabTransition extends StatefulWidget {
  const _TabTransition({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_TabTransition> createState() => _TabTransitionState();
}

class _TabTransitionState extends State<_TabTransition>
    with SingleTickerProviderStateMixin {
  static const _transitionDuration = Duration(milliseconds: 220);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _transitionDuration,
    value: 1,
  );
  double _direction = 1.0;

  @override
  void didUpdateWidget(covariant _TabTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    _direction = widget.index > oldWidget.index ? 1.0 : -1.0;
    final duration = OrbitMotion.duration(context, _transitionDuration);
    _controller.duration = duration;
    if (duration == Duration.zero) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = OrbitMotion.emphasizedDecelerate.transform(_controller.value);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(_direction * 10.0 * (1.0 - t), 0),
            child: child,
          ),
        );
      },
    );
  }
}

class _TransfersOverlay extends StatelessWidget {
  const _TransfersOverlay();

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.of(context).disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 240);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(24 * (1 - value), 0),
          child: child,
        ),
      ),
      child: const TransfersScreen(),
    );
  }
}

class _OrbitMark extends StatelessWidget {
  const _OrbitMark();

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return ExcludeSemantics(
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: OrbitColors.accent,
          borderRadius: BorderRadius.circular(OrbitRadii.medium),
        ),
        child: OrbitIcon(
          OrbitGlyph.lock,
          size: 22,
          color: OrbitColors.onAccent,
        ),
      ),
    );
  }
}

class _TransferPill extends ConsumerWidget {
  const _TransferPill();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(transferJobsProvider).valueOrNull;
    if (rows == null) return const SizedBox.shrink();
    final info = transferPillInfo(rows);
    if (info == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final label = l10n.transfersPillLabel(info.count, info.percent);
    void open() {
      HapticFeedback.selectionClick();
      ref.read(transfersOpenProvider.notifier).state = true;
    }

    final radius = BorderRadius.circular(OrbitRadii.large);
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(OrbitSpacing.four, 0, OrbitSpacing.four, 0),
      child: Semantics(
        container: true,
        button: true,
        label: label,
        hint: l10n.transfersPillHint,
        excludeSemantics: true,
        onTap: open,
        child: Material(
          color: OrbitColors.surfaceRaised,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: OrbitColors.hairline.withOpacity(
                OrbitColors.isDark ? 0.55 : 0.65,
              ),
            ),
          ),
          child: InkWell(
            key: const ValueKey('transfer-pill'),
            onTap: open,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: OrbitColors.accentSoft,
                            borderRadius:
                                BorderRadius.circular(OrbitRadii.small),
                          ),
                          child: OrbitIcon(
                            OrbitGlyph.upload,
                            size: 17,
                            color: OrbitColors.accent,
                          ),
                        ),
                        const SizedBox(width: OrbitSpacing.three),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: orbitTabularStyle(
                              Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontSize: 13),
                            ),
                          ),
                        ),
                        OrbitIcon(
                          OrbitGlyph.chevronRight,
                          size: 20,
                          color: OrbitColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(OrbitRadii.full),
                    child: LinearProgressIndicator(
                      value: info.progress,
                      minHeight: 2.5,
                      backgroundColor: OrbitColors.hairline,
                      color: OrbitColors.accent,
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
}
