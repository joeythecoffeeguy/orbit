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
    // The shell is remounted after app lock, while the selected tab lives in
    // the parent scope. Seed the visited set so the restored tab is built.
    _visitedTabs.add(ref.read(selectedTabProvider));
    // Tabs selected from elsewhere (Recent View all, onboarding) bypass
    // _select, so visited tracking has to follow the provider itself.
    ref.listenManual<int>(selectedTabProvider, (_, next) {
      if (_visitedTabs.add(next)) setState(() {});
    });
  }

  void _browseLibrary() => _select(0);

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
    final pathEmpty = ref.watch(libraryPathProvider.select((p) => p.isEmpty));
    final transfersOpen = ref.watch(transfersOpenProvider);
    final showUpdateBanner = ref.watch(
      updateControllerProvider.select((state) => state.showBanner),
    );
    final wide = MediaQuery.sizeOf(context).width >= 720;
    // Media reads Telegram channels, so a local vault does not offer it.
    final hasMedia = ref.watch(mediaChannelSourceProvider) != null;
    final tabs = [
      const LibraryScreen(),
      if (_visitedTabs.contains(1))
        RecentScreen(onBrowseLibrary: _browseLibrary)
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
    ];
    final tabViewport = _TabViewport(
      index: index,
      active: !transfersOpen,
      children: tabs,
    );
    // Keep tabs mounted under Transfers so returning never reloads state or thumbnails.
    final screen = Stack(
      children: [
        Positioned.fill(
          child: Offstage(
            offstage: transfersOpen,
            child: tabViewport,
          ),
        ),
        if (transfersOpen) const Positioned.fill(child: _TransfersOverlay()),
      ],
    );
    final rimBorder = Border.all(color: OrbitColors.settingsCardBorder);
    final dockShadows = [
      BoxShadow(
        color: Colors.black.withOpacity(OrbitColors.isDark ? 0.45 : 0.06),
        blurRadius: 20,
        offset: const Offset(0, 6),
      ),
    ];
    final railGlass = Container(
      decoration: BoxDecoration(
        color: OrbitColors.settingsCard,
        borderRadius: const BorderRadius.all(Radius.circular(OrbitRadii.nav)),
        border: rimBorder,
        boxShadow: dockShadows,
      ),
      clipBehavior: Clip.antiAlias,
      child: NavigationRail(
        backgroundColor: Colors.transparent,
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
                    child: screen,
                  ),
                ),
              ),
            ],
          )
        : screen;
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
    final scaffold = ColoredBox(
      color: OrbitColors.settingsBackground,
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
                              OrbitColors.settingsBackground.withOpacity(0.0),
                              OrbitColors.settingsBackground,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
        // Media has its own bar; the menu button there leads back.
        bottomNavigationBar: wide || (index == 3 && !transfersOpen)
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(56, 4, 56, 12),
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
                          const Expanded(child: _NavSearchButton()),
                          if (hasMedia) ...[
                            const SizedBox(width: 10),
                            _NavMediaButton(
                              onMedia: index == 3,
                              onTap: () => _select(index == 3 ? 0 : 3),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
    return PopScope(
      canPop: !transfersOpen && (index != 0 ? wide : pathEmpty),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (transfersOpen) {
          ref.read(transfersOpenProvider.notifier).state = false;
          return;
        }
        if (!wide && index != 0) {
          ref.read(selectedTabProvider.notifier).state = 0;
          return;
        }
        if (index != 0 || pathEmpty) return;
        final path = ref.read(libraryPathProvider);
        ref.read(libraryPathProvider.notifier).state =
            path.sublist(0, path.length - 1);
      },
      child: scaffold,
    );
  }
}

/// Opens Media from the dock, and leads back to the library from there.
class _NavMediaButton extends StatelessWidget {
  const _NavMediaButton({required this.onMedia, required this.onTap});

  final bool onMedia;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      label: onMedia ? l10n.tabLibrary : l10n.tabMedia,
      button: true,
      child: OrbitPressable(
        key: const ValueKey('tab-media'),
        customBorder: const CircleBorder(),
        includeSemantics: false,
        scale: 0.95,
        onTap: onTap,
        child: Ink(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: OrbitColors.homeCard,
            shape: BoxShape.circle,
            border: Border.all(color: OrbitColors.homeCardBorder),
          ),
          child: Center(
            child: OrbitIcon(
              onMedia ? OrbitGlyph.library : OrbitGlyph.play,
              size: 22,
              color: OrbitColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _NavSearchButton extends ConsumerWidget {
  const _NavSearchButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Theme.of(context);
    return Semantics(
      label: context.l10n.librarySearchTooltip,
      button: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(OrbitRadii.full),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(
                OrbitColors.isDark ? 0.45 : 0.06,
              ),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: OrbitPressable(
          key: const ValueKey('nav-search'),
          customBorder: const StadiumBorder(),
          includeSemantics: false,
          scale: 0.97,
          onTap: () async {
            final folder = await Navigator.of(context).push<NodeRow>(
              OrbitPageRoute<NodeRow>(
                builder: (_) => const SearchScreen(),
              ),
            );
            if (folder == null || !context.mounted) return;
            await revealFolder(ref, folder.id);
            ref.read(selectedTabProvider.notifier).state = 0;
          },
          // Ink, not Container: the pressable's InkWell splash must paint
          // over this fill instead of hiding underneath it.
          child: Ink(
            height: 56,
            decoration: BoxDecoration(
              color: OrbitColors.homeCard,
              borderRadius: BorderRadius.circular(OrbitRadii.full),
              border: Border.all(color: OrbitColors.homeCardBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  OrbitIcon(
                    OrbitGlyph.search,
                    size: 22,
                    color: OrbitColors.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.l10n.searchHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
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
                color: OrbitColors.settingsCard,
                borderRadius: radius,
                border: Border.all(color: OrbitColors.settingsCardBorder),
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

class _TabViewport extends StatefulWidget {
  const _TabViewport({
    required this.index,
    required this.active,
    required this.children,
  });

  final int index;
  final bool active;
  final List<Widget> children;

  @override
  State<_TabViewport> createState() => _TabViewportState();
}

class _TabViewportState extends State<_TabViewport>
    with SingleTickerProviderStateMixin {
  static const _slideDuration = Duration(milliseconds: 300);
  // M3 fade-through split: outgoing fades over the first 90 ms, incoming
  // fades in over the remaining 210 ms while scaling up from 0.95.
  static const _fadeDuration = Duration(milliseconds: 300);
  static const _fadeThroughReducedDuration = Duration(milliseconds: 120);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _slideDuration,
    value: 1,
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed && _outgoingIndex != null) {
        setState(() => _outgoingIndex = null);
      }
    });

  int? _outgoingIndex;
  // Where the outgoing tab starts, in pages. Captured from its visual
  // position when a switch retargets mid-flight, so the new slide begins
  // where the pages actually are instead of snapping.
  double _outgoingStart = 0;
  double _direction = 1;
  bool _fadeThrough = false;

  double get _eased =>
      OrbitMotion.emphasizedDecelerate.transform(_controller.value);

  void _snap() {
    _outgoingIndex = null;
    _fadeThrough = false;
    _controller.value = 1;
  }

  // Visual offset of [slot] in pages under the current transition state.
  // [currentTarget] is the tab the running transition is heading to.
  double _visualOffset(int slot, int currentTarget) {
    final e = _eased;
    if (slot == currentTarget) {
      return _fadeThrough ? 0.0 : _direction * (1 - e);
    }
    if (slot == _outgoingIndex) {
      return _fadeThrough
          ? 0.0
          : _outgoingStart + (-_direction - _outgoingStart) * e;
    }
    return _direction * 2;
  }

  @override
  void didUpdateWidget(covariant _TabViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) {
      if (!widget.active && _controller.value < 1) _snap();
      return;
    }
    if (!widget.active) {
      _snap();
      return;
    }
    final reduce =
        OrbitMotion.duration(context, _slideDuration) == Duration.zero;
    final settled = _controller.value >= 1;
    final start = _visualOffset(oldWidget.index, oldWidget.index);
    final distance = (widget.index - oldWidget.index).abs();
    _direction = widget.index > oldWidget.index ? 1.0 : -1.0;
    _outgoingIndex = oldWidget.index;
    _outgoingStart = start;
    if (reduce) {
      // Reduced motion keeps a short fade-through. No slide, no scale.
      _fadeThrough = true;
      _controller.duration = _fadeThroughReducedDuration;
    } else {
      // Adjacent switches slide like a pager. Jumping over a tab from rest
      // fade-throughs instead of flashing the tab in between. A switch that
      // retargets a running slide stays a slide, whatever the distance.
      _fadeThrough = distance > 1 && settled;
      _controller.duration = _fadeThrough ? _fadeDuration : _slideDuration;
    }
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final transitioning =
                _controller.value < 1 && _outgoingIndex != null;
            return Stack(
              fit: StackFit.expand,
              children: [
                for (var i = 0; i < widget.children.length; i++)
                  _buildSlot(
                    slot: i,
                    child: widget.children[i],
                    transitioning: transitioning,
                    width: width,
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildSlot({
    required int slot,
    required Widget child,
    required bool transitioning,
    required double width,
  }) {
    final isCurrent = slot == widget.index;
    final visible = isCurrent || (transitioning && slot == _outgoingIndex);
    final t = _controller.value;
    final fadeIn = const Interval(
      0.3,
      1,
      curve: OrbitMotion.emphasizedDecelerate,
    ).transform(t);
    final fadeOut = const Interval(
      0,
      0.3,
      curve: OrbitMotion.emphasizedAccelerate,
    ).transform(t);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final opacity = !transitioning || !_fadeThrough
        ? 1.0
        : isCurrent
            ? fadeIn
            : 1 - fadeOut;
    final scale = transitioning && _fadeThrough && isCurrent && !reduceMotion
        ? 0.95 + 0.05 * fadeIn
        : 1.0;
    // Same wrapper hierarchy in every state. Changing the root widget type
    // between idle and transitioning would destroy the tab's State, losing
    // scroll position, selection, and in-page view mode on every switch.
    return Transform.scale(
      scale: scale,
      child: Transform.translate(
        offset: Offset(_visualOffset(slot, widget.index) * width, 0),
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: TickerMode(
            enabled: widget.active && visible,
            child: Offstage(
              offstage: !visible,
              child: IgnorePointer(
                ignoring: !isCurrent,
                child: ExcludeSemantics(
                  excluding: !isCurrent,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TransfersOverlay extends StatelessWidget {
  const _TransfersOverlay();

  @override
  Widget build(BuildContext context) {
    final duration = OrbitMotion.duration(context, OrbitMotion.medium);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: OrbitMotion.emphasizedDecelerate,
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
    final cacheSize = (44 * MediaQuery.devicePixelRatioOf(context)).round();
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(OrbitRadii.medium),
        child: Image.asset(
          'assets/img/logo.png',
          width: 44,
          height: 44,
          cacheWidth: cacheSize,
          cacheHeight: cacheSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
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
          color: OrbitColors.settingsCard,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: OrbitColors.settingsCardBorder),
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
