import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/clean_surfaces.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';

/// Full-screen lock shown instead of the app shell while Orbit is locked.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  var _authenticating = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_authenticate());
    });
  }

  Future<void> _authenticate() async {
    if (_authenticating) return;
    setState(() {
      _authenticating = true;
      _failed = false;
    });
    final l10n = context.l10n;
    var ok = false;
    try {
      ok = await ref.read(appLockServiceProvider).authenticate(
            title: l10n.lockUnlockTitle,
            subtitle: l10n.lockSubtitle,
            description: l10n.lockDescription,
          );
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _authenticating = false;
      _failed = !ok;
    });
    if (ok) widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: orbitOverlayStyle(dark: OrbitColors.isDark).copyWith(
        systemNavigationBarColor: OrbitColors.settingsBackground,
      ),
      child: Scaffold(
        key: const ValueKey('app-lock-screen'),
        backgroundColor: OrbitColors.settingsBackground,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(OrbitSpacing.five),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: CleanGroupCard(
                  dividers: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: OrbitSpacing.five,
                    vertical: OrbitSpacing.six,
                  ),
                  children: [
                    Center(
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: OrbitColors.settingsSubtleButton,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: OrbitColors.settingsCardBorder,
                          ),
                        ),
                        child: OrbitIcon(
                          OrbitGlyph.lock,
                          size: 28,
                          color: OrbitColors.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: OrbitSpacing.four),
                    Text(
                      'Orbit',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontSize: 28,
                        letterSpacing: -0.6,
                        color: OrbitColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: OrbitSpacing.three),
                    Text(
                      l10n.lockSubtitle,
                      key: const ValueKey('app-lock-title'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: OrbitColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: OrbitSpacing.two),
                    Text(
                      l10n.lockScreenBody,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: OrbitColors.textSecondary,
                        height: 1.42,
                      ),
                    ),
                    if (_failed) ...[
                      const SizedBox(height: OrbitSpacing.four),
                      CleanInlineError(
                        key: const ValueKey('app-lock-error'),
                        text: l10n.lockAuthCanceled,
                      ),
                    ],
                    const SizedBox(height: OrbitSpacing.five),
                    SizedBox(
                      width: double.infinity,
                      child: OrbitBusyButton(
                        key: const ValueKey('app-lock-unlock'),
                        busy: _authenticating,
                        onPressed: _authenticating ? null : _authenticate,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          backgroundColor: OrbitColors.settingsCta,
                          foregroundColor: OrbitColors.settingsCtaForeground,
                          disabledBackgroundColor:
                              OrbitColors.settingsSubtleButton,
                          disabledForegroundColor: OrbitColors.textSecondary,
                          elevation: 0,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          l10n.actionUnlock,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
