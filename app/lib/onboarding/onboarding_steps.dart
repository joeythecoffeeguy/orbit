import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../ui/clean_surfaces.dart';
import '../ui/motion.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import 'onboarding_theme.dart';

class WelcomeStep extends StatefulWidget {
  const WelcomeStep({
    super.key,
    required this.onTelegramSignIn,
    required this.onRestore,
    this.onCreateVault,
    this.saving = false,
    this.error,
  });

  final VoidCallback onTelegramSignIn;
  final VoidCallback onRestore;

  /// E2E builds only. Normal builds never expose local-only vault creation.
  final VoidCallback? onCreateVault;
  final bool saving;
  final String? error;

  @override
  State<WelcomeStep> createState() => _WelcomeStepState();
}

class _WelcomeStepState extends State<WelcomeStep>
    with SingleTickerProviderStateMixin {
  static const _assets = [
    'assets/onboarding/vault_core.jpg',
    'assets/onboarding/channel_bridge.jpg',
    'assets/onboarding/recovery_key.jpg',
  ];

  final _controller = PageController();
  late final AnimationController _entrance;
  int _page = 0;
  bool _entered = false;
  double? _cachedStageSize;
  int? _cachedCacheWidth;
  bool? _cachedIsDark;
  List<Widget> _cachedSlides = const [];

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final stageSize = textScale >= 1.6 ? 210.0 : 296.0;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = (stageSize * dpr).round().clamp(1, 2048);
    final isDark = OrbitColors.isDark;
    if (_cachedStageSize != stageSize ||
        _cachedCacheWidth != cacheWidth ||
        _cachedIsDark != isDark) {
      _cachedStageSize = stageSize;
      _cachedCacheWidth = cacheWidth;
      _cachedIsDark = isDark;
      _cachedSlides = [
        for (var i = 0; i < _assets.length; i++)
          _buildCachedSlide(
            index: i,
            size: stageSize,
            cacheWidth: cacheWidth,
            isDark: isDark,
          ),
      ];
      for (final asset in _assets) {
        precacheImage(
          ResizeImage(AssetImage(asset), width: cacheWidth),
          context,
        );
      }
    }
    if (!_entered) {
      _entered = true;
      if (MediaQuery.of(context).disableAnimations) {
        _entrance.value = 1.0;
      } else {
        _entrance.forward(from: 0.0);
      }
    }
  }

  Widget _buildCachedSlide({
    required int index,
    required double size,
    required int cacheWidth,
    required bool isDark,
  }) {
    final image = Image.asset(
      _assets[index],
      width: size,
      height: size,
      cacheWidth: cacheWidth,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
    );
    final framed = isDark
        ? ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const RadialGradient(
              colors: [Colors.white, Colors.white, Colors.transparent],
              stops: [0.0, 0.72, 1.0],
            ).createShader(rect),
            child: image,
          )
        : Container(
            width: size * 0.92,
            height: size * 0.92,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(36),
            ),
            child: image,
          );
    final cached = RepaintBoundary(child: framed);
    return index == 0
        ? KeyedSubtree(key: const ValueKey('welcome-logo'), child: cached)
        : cached;
  }

  @override
  void dispose() {
    _controller.dispose();
    _entrance.dispose();
    super.dispose();
  }

  void _jumpTo(int index) {
    HapticFeedback.selectionClick();
    if (MediaQuery.of(context).disableAnimations) {
      _controller.jumpToPage(index);
    } else {
      _controller.animateToPage(
        index,
        duration: OrbitMotion.medium,
        curve: OrbitMotion.emphasizedDecelerate,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final stageSize = textScale >= 1.6 ? 210.0 : 296.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quiet tracked brand eyebrow.
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'ORBIT',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 3.4,
                    color: OrbitColors.textSecondary.withOpacity(0.72),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '0${_page + 1} / 0${_assets.length}',
                maxLines: 1,
                style: orbitTabularStyle(
                  textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.8,
                    color: OrbitColors.textSecondary.withOpacity(0.55),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Spacer(flex: 2),
        // Bespoke 3D renders with damped spring entrance + live 3D swipe tilt.
        SizedBox(
          height: stageSize,
          child: AnimatedBuilder(
            animation: Listenable.merge([_controller, _entrance]),
            builder: (context, child) {
              final rawPhase = _controller.hasClients &&
                      _controller.position.hasContentDimensions
                  ? (_controller.page ?? _page.toDouble())
                  : _page.toDouble();
              final phase = rawPhase.clamp(0.0, 2.0);
              final enter = disableAnimations
                  ? 1.0
                  : Curves.easeOutCubic.transform(_entrance.value);
              return Stack(
                alignment: Alignment.center,
                children: [
                  // Soft localized sapphire halo beneath the 3D render.
                  IgnorePointer(
                    child: Container(
                      width: stageSize * 0.86,
                      height: stageSize * 0.86,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            OrbitColors.settingsCta.withOpacity(
                              (OrbitColors.isDark ? 0.16 : 0.0) * enter,
                            ),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.72],
                        ),
                      ),
                    ),
                  ),
                  for (var i = 0; i < _assets.length; i++)
                    _build3DSlide(
                      index: i,
                      phase: phase,
                      enter: enter,
                      size: stageSize,
                      disableAnimations: disableAnimations,
                      slide: _cachedSlides[i],
                    ),
                  child!,
                ],
              );
            },
            child: PageView(
              key: const ValueKey('welcome-carousel'),
              controller: _controller,
              physics: const BouncingScrollPhysics(),
              onPageChanged: (index) => setState(() => _page = index),
              children: const [
                SizedBox.expand(),
                SizedBox.expand(),
                SizedBox.expand(),
              ],
            ),
          ),
        ),
        const Spacer(flex: 2),
        AnimatedSwitcher(
          duration: disableAnimations ? Duration.zero : OrbitMotion.fast,
          layoutBuilder: (currentChild, previousChildren) => Stack(
            alignment: Alignment.centerLeft,
            children: [
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          ),
          child: Column(
            key: ValueKey('welcome-copy-$_page'),
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text(
                  switch (_page) {
                    0 => 'Orbit',
                    1 => l10n.welcomeSlide2Title,
                    _ => l10n.welcomeSlide3Title,
                  },
                  key: _page == 0 ? const ValueKey('welcome-wordmark') : null,
                  textAlign: TextAlign.left,
                  style: textTheme.displaySmall?.copyWith(
                    fontSize: _page == 0 ? 40 : 32,
                    fontWeight: FontWeight.w700,
                    letterSpacing: _page == 0 ? -1.4 : -0.9,
                    height: 1.08,
                    color: OrbitColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                switch (_page) {
                  0 => l10n.welcomeTagline,
                  1 => l10n.welcomeSlide2Body,
                  _ => l10n.welcomeSlide3Body,
                },
                textAlign: TextAlign.left,
                style: textTheme.bodyLarge?.copyWith(
                  color: OrbitColors.textSecondary,
                  fontSize: 15,
                  height: 1.48,
                ),
              ),
              if (_page == 0) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.welcomeNoAccount,
                  textAlign: TextAlign.left,
                  style: textTheme.labelMedium?.copyWith(
                    color: OrbitColors.textSecondary.withOpacity(0.72),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        // Clear, unmistakable slide indicator dots above the primary CTA.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _assets.length; i++)
              Semantics(
                button: true,
                selected: _page == i,
                label: l10n.welcomeSlideIndicator(i + 1, _assets.length),
                child: GestureDetector(
                  onTap: () => _jumpTo(i),
                  behavior: HitTestBehavior.opaque,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    child: Center(
                      child: AnimatedContainer(
                        duration: disableAnimations
                            ? Duration.zero
                            : OrbitMotion.fast,
                        curve: OrbitMotion.emphasizedDecelerate,
                        width: _page == i ? 26 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _page == i
                              ? OrbitColors.settingsCta
                              : OrbitColors.textSecondary.withOpacity(0.32),
                          borderRadius: BorderRadius.circular(OrbitRadii.full),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        _PrimaryButton(
          key: const ValueKey('telegram-sign-in'),
          label: l10n.welcomeTelegramSignIn,
          busy: widget.saving,
          onPressed: widget.saving ? null : widget.onTelegramSignIn,
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            key: const ValueKey('restore-instead'),
            onPressed: widget.saving ? null : widget.onRestore,
            style: TextButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              foregroundColor: OrbitColors.textSecondary,
              disabledForegroundColor: OrbitColors.textSecondary,
              shape: const StadiumBorder(),
            ),
            child: Text(
              l10n.welcomeRestoreVault,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        if (widget.onCreateVault != null) ...[
          const SizedBox(height: OrbitSpacing.two),
          _PrimaryButton(
            key: const ValueKey('create-vault'),
            label: l10n.welcomeCreateVault,
            busyLabel: l10n.welcomeCreatingVault,
            busy: widget.saving,
            onPressed: widget.saving ? null : widget.onCreateVault,
          ),
        ],
        if (widget.error != null) ...[
          const SizedBox(height: OrbitSpacing.three),
          CleanInlineError(
            key: const ValueKey('create-error'),
            text: widget.error!,
          ),
        ],
        const SizedBox(height: OrbitSpacing.two),
      ],
    );
  }

  Widget _build3DSlide({
    required int index,
    required double phase,
    required double enter,
    required double size,
    required bool disableAnimations,
    required Widget slide,
  }) {
    final delta = (index - phase).clamp(-1.5, 1.5);
    final absDelta = delta.abs();
    if (absDelta >= 1.15) return const SizedBox.shrink();

    if (disableAnimations) {
      if (absDelta >= 0.5) return const SizedBox.shrink();
      return IgnorePointer(child: slide);
    }

    final opacity = (1.0 - absDelta * 1.15).clamp(0.0, 1.0) * enter;
    final scale = (1.0 - absDelta * 0.18) * (0.88 + 0.12 * enter);
    final translateX = delta * size * 0.34;
    final translateY = (1.0 - enter) * 18.0 + absDelta * 10.0;
    final rotateY = -delta * 0.56 + (1.0 - enter) * 0.18;
    final rotateX = absDelta * -0.10;

    return IgnorePointer(
      child: Opacity(
        opacity: opacity,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0014)
            ..translate(translateX, translateY)
            ..scale(scale)
            ..rotateY(rotateY)
            ..rotateX(rotateX),
          child: slide,
        ),
      ),
    );
  }
}

class TelegramConfirmStep extends StatelessWidget {
  const TelegramConfirmStep({
    super.key,
    required this.onBack,
    required this.onCreateVault,
    required this.onRestoreExisting,
    this.saving = false,
    this.error,
  });

  final VoidCallback onBack;
  final VoidCallback onCreateVault;
  final VoidCallback onRestoreExisting;
  final bool saving;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: CleanCircleButton(
            key: const ValueKey('telegram-confirm-back'),
            glyph: OrbitGlyph.back,
            tooltip: l10n.restoreBackTooltip,
            onPressed: saving ? null : onBack,
          ),
        ),
        const Spacer(flex: 1),
        Semantics(
          header: true,
          child: Text(
            l10n.telegramConfirmTitle,
            key: const ValueKey('telegram-confirm-title'),
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.7,
              color: OrbitColors.textPrimary,
            ),
          ),
        ),
        const Spacer(flex: 2),
        _PrimaryButton(
          key: const ValueKey('telegram-create-vault'),
          label: l10n.telegramCreateVault,
          busyLabel: l10n.telegramCreatingVault,
          busy: saving,
          onPressed: saving ? null : onCreateVault,
        ),
        const SizedBox(height: OrbitSpacing.two),
        Text(
          l10n.telegramCreateVaultHelper,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(
            color: OrbitColors.textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: OrbitSpacing.four),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            key: const ValueKey('telegram-restore-existing'),
            onPressed: saving ? null : onRestoreExisting,
            style: _subtleOutlinedStyle(),
            child: Text(l10n.telegramRestoreExisting),
          ),
        ),
        const SizedBox(height: OrbitSpacing.two),
        Text(
          l10n.telegramRestoreExistingHelper,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(
            color: OrbitColors.textSecondary,
            height: 1.4,
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: OrbitSpacing.three),
          CleanInlineError(
            key: const ValueKey('create-error'),
            text: error!,
          ),
        ],
        const SizedBox(height: OrbitSpacing.four),
      ],
    );
  }
}

ButtonStyle _subtleOutlinedStyle() => OutlinedButton.styleFrom(
      minimumSize: const Size(0, 50),
      backgroundColor: OrbitColors.settingsSubtleButton,
      foregroundColor: OrbitColors.textPrimary,
      disabledForegroundColor: OrbitColors.textSecondary,
      side: BorderSide(color: OrbitColors.settingsCardBorder),
      shape: const StadiumBorder(),
      elevation: 0,
    );

class RestoreStep extends StatelessWidget {
  const RestoreStep({
    super.key,
    required this.controller,
    required this.saving,
    required this.error,
    required this.onBack,
    required this.onRestore,
    this.telegramConnected = false,
    this.onTelegramSignIn,
  });

  final TextEditingController controller;
  final bool saving;
  final String? error;
  final VoidCallback onBack;
  final VoidCallback onRestore;
  final bool telegramConnected;
  final Future<void> Function()? onTelegramSignIn;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: CleanCircleButton(
            key: const ValueKey('restore-back'),
            glyph: OrbitGlyph.back,
            tooltip: l10n.restoreBackTooltip,
            onPressed: saving ? null : onBack,
          ),
        ),
        const SizedBox(height: OrbitSpacing.four),
        Semantics(
          header: true,
          child: Text(
            l10n.restoreTitle,
            key: const ValueKey('restore-title'),
            style: textTheme.headlineSmall?.copyWith(
              color: OrbitColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: OrbitSpacing.two),
        Text(
          telegramConnected
              ? l10n.restoreTelegramConnectedDetail
              : l10n.restoreSubtitle,
          style: textTheme.bodyLarge?.copyWith(
            color: OrbitColors.textSecondary,
            height: 1.42,
          ),
        ),
        const SizedBox(height: OrbitSpacing.four),
        TextField(
          key: const ValueKey('restore-phrase'),
          controller: controller,
          autofocus: true,
          minLines: 4,
          maxLines: 8,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.none,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: l10n.recoveryPhraseTitle,
            helperText: l10n.restorePhraseHelper,
            filled: true,
            fillColor: OrbitColors.settingsCard,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(OrbitRadii.large),
              borderSide: BorderSide(color: OrbitColors.settingsCardBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(OrbitRadii.large),
              borderSide:
                  BorderSide(color: OrbitColors.settingsCta, width: 1.5),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: OrbitSpacing.three),
          CleanInlineError(
            key: const ValueKey('restore-error'),
            text: error!,
          ),
        ],
        const Spacer(),
        const SizedBox(height: OrbitSpacing.four),
        _PrimaryButton(
          key: const ValueKey('restore-vault-submit'),
          label: l10n.welcomeRestoreVault,
          busyLabel: l10n.restoringVault,
          busy: saving,
          onPressed: saving ? null : onRestore,
        ),
        const SizedBox(height: OrbitSpacing.one),
        TextButton(
          onPressed: saving ? null : onBack,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 48),
            foregroundColor: OrbitColors.textSecondary,
          ),
          child: Text(l10n.actionBack),
        ),
        if (onTelegramSignIn != null) ...[
          const SizedBox(height: OrbitSpacing.three),
          CleanGroupCard(
            dividers: false,
            padding: const EdgeInsets.all(OrbitSpacing.four),
            children: [
              if (!telegramConnected) ...[
                Text(
                  l10n.restoreTelegramConnectDetail,
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: OrbitColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: OrbitSpacing.three),
              ],
              OutlinedButton(
                key: const ValueKey('restore-telegram-sign-in'),
                onPressed: saving ? null : onTelegramSignIn,
                style: _subtleOutlinedStyle(),
                child: Text(
                  telegramConnected
                      ? l10n.restoreTelegramConnected
                      : l10n.restoreTelegramConnect,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    super.key,
    required this.label,
    this.busyLabel,
    this.busy = false,
    required this.onPressed,
  });

  final String label;
  final String? busyLabel;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return SizedBox(
      width: double.infinity,
      child: OrbitBusyButton(
        busy: busy,
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          backgroundColor: OrbitColors.settingsCta,
          foregroundColor: OrbitColors.settingsCtaForeground,
          disabledBackgroundColor: OrbitColors.settingsSubtleButton,
          disabledForegroundColor: OrbitColors.textSecondary,
          elevation: 0,
          shape: const StadiumBorder(),
        ),
        child: Text(
          busy ? (busyLabel ?? label) : label,
          textAlign: TextAlign.center,
          style: busy
              ? null
              : const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                ),
        ),
      ),
    );
  }
}
