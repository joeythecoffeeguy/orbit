import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';
import '../vault/recovery_phrase.dart';
import '../vault/secret_store.dart';
import 'onboarding_steps.dart';
import 'onboarding_theme.dart';
import 'telegram_signin_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.secretStore,
    required this.onVaultCreated,
    this.telegramCredentialStore,
    this.telegramAuthFactory,
    this.telegramTransportFactory,
    this.supportDirectory,
  });

  final SecretStore secretStore;
  final void Function(VaultSession, VaultOpenIntent) onVaultCreated;
  final TelegramCredentialStore? telegramCredentialStore;
  final TelegramAuthFactory? telegramAuthFactory;
  final TelegramTransportFactory? telegramTransportFactory;
  final Directory? supportDirectory;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

enum OnboardingStep { welcome, restore, telegramConfirm }

const bool _orbitE2E = bool.fromEnvironment('ORBIT_E2E') ||
    String.fromEnvironment('ORBIT_E2E') == '1';

class _OnboardingScreenState extends State<OnboardingScreen> {
  TelegramSignInResult? _pendingTelegram;
  final TextEditingController _restoreInput = TextEditingController();

  var _step = OnboardingStep.welcome;
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _restoreInput.dispose();
    super.dispose();
  }

  void _goTo(OnboardingStep next, {bool forward = false}) {
    if (_saving || next == _step) return;
    if (forward) HapticFeedback.lightImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _step = next;
      _error = null;
      if (next == OnboardingStep.welcome) _pendingTelegram = null;
    });
  }

  Future<void> _startLocalCreate() {
    _pendingTelegram = null;
    return _createVault();
  }

  Future<TelegramSignInResult?> _pushTelegramSignIn() {
    return Navigator.of(context).push<TelegramSignInResult>(
      OrbitPageRoute<TelegramSignInResult>(
        builder: (_) => TelegramSignInScreen(
          credentialStore:
              widget.telegramCredentialStore ?? TelegramCredentialStore(),
          authFactory: widget.telegramAuthFactory,
          transportFactory: widget.telegramTransportFactory,
          supportDirectory: widget.supportDirectory,
          persistOnReady: false,
        ),
      ),
    );
  }

  Future<void> _openTelegramSignIn() async {
    if (_saving) return;
    final result = await _pushTelegramSignIn();
    if (!mounted || result == null) return;
    _pendingTelegram = result;
    _goTo(OnboardingStep.telegramConfirm, forward: true);
  }

  Future<void> _connectTelegramForRestore() async {
    if (_saving) return;
    final result = await _pushTelegramSignIn();
    if (!mounted || result == null) return;
    setState(() => _pendingTelegram = result);
  }

  void _back() {
    if (_saving) return;
    switch (_step) {
      case OnboardingStep.welcome:
        break;
      case OnboardingStep.restore:
      case OnboardingStep.telegramConfirm:
        _goTo(OnboardingStep.welcome);
    }
  }

  Future<void> _createVault() async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    final masterKey = generateMasterKey();
    try {
      await widget.secretStore.writeMasterKey(masterKey);
      await _saveBackendForVault(VaultOpenIntent.createNew);
      if (!mounted) return;
      widget.onVaultCreated(
        VaultSession.fromMasterKey(masterKey),
        VaultOpenIntent.createNew,
      );
      if (mounted) setState(() => _saving = false);
    } on Object {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = context.l10n.onboardingCreateFailed;
      });
    } finally {
      masterKey.fillRange(0, masterKey.length, 0);
    }
  }

  Future<void> _restoreVault() async {
    if (_saving) return;
    final Uint8List key;
    try {
      key = decodePhrase(_restoreInput.text);
    } on RecoveryPhraseError catch (error) {
      setState(() => _error = _restoreMessage(error.kind, context.l10n));
      return;
    } on Object {
      setState(
        () => _error = context.l10n.onboardingPhraseReadFailed,
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.secretStore.writeMasterKey(key);
      await _saveBackendForVault(VaultOpenIntent.restoreFromPhrase);
      if (!mounted) return;
      widget.onVaultCreated(
        VaultSession.fromMasterKey(key),
        VaultOpenIntent.restoreFromPhrase,
      );
      if (mounted) setState(() => _saving = false);
    } on Object {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = context.l10n.onboardingSaveKeyFailed;
      });
    } finally {
      key.fillRange(0, key.length, 0);
    }
  }

  String _restoreMessage(
    RecoveryPhraseErrorKind kind,
    AppLocalizations l10n,
  ) =>
      switch (kind) {
        RecoveryPhraseErrorKind.wrongWordCount =>
          l10n.restoreErrorWrongWordCount,
        RecoveryPhraseErrorKind.unknownWord => l10n.restoreErrorUnknownWord,
        RecoveryPhraseErrorKind.badChecksum => l10n.restoreErrorBadChecksum,
      };

  Future<void> _saveBackendForVault(VaultOpenIntent intent) async {
    final store = widget.telegramCredentialStore;
    var telegram = _pendingTelegram;
    if (telegram == null &&
        store != null &&
        await store.readBackend() == vaultBackendTelegram) {
      final credentials = await store.readCredentials();
      if (credentials != null) {
        telegram = TelegramSignInResult(
          apiId: credentials.apiId,
          apiHash: credentials.apiHash,
          chatId: await store.readChatId(),
        );
      }
    }
    if (telegram != null) {
      final credentialStore = store ?? TelegramCredentialStore();
      await credentialStore.saveCredentials(
        apiId: telegram.apiId,
        apiHash: telegram.apiHash,
        chatId: intent == VaultOpenIntent.createNew ? null : telegram.chatId,
        backend: vaultBackendTelegram,
      );
      if (intent == VaultOpenIntent.createNew) {
        await credentialStore.clearChatId();
      }
    } else if (store != null) {
      await store.saveBackend(vaultBackendLocal);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: orbitOverlayStyle(dark: OrbitColors.isDark).copyWith(
        systemNavigationBarColor: OrbitColors.settingsBackground,
      ),
      child: Theme(
        data: orbitOnboardingTheme(),
        child: PopScope<Object?>(
          canPop: _step == OnboardingStep.welcome && !_saving,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _back();
          },
          child: Scaffold(
            backgroundColor: OrbitColors.settingsBackground,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: OrbitSpacing.five,
                        vertical: OrbitSpacing.five,
                      ),
                      sliver: SliverFillRemaining(
                        hasScrollBody: false,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: math.max(
                                0.0,
                                constraints.maxHeight - OrbitSpacing.five * 2,
                              ),
                              maxWidth: 520,
                            ),
                            child: AnimatedSwitcher(
                              duration: OrbitMotion.duration(
                                context,
                                OrbitMotion.medium,
                              ),
                              switchInCurve: OrbitMotion.emphasizedDecelerate,
                              switchOutCurve: OrbitMotion.emphasizedAccelerate,
                              layoutBuilder: (current, previous) => Stack(
                                alignment: Alignment.topCenter,
                                children: [
                                  ...previous,
                                  if (current != null) current,
                                ],
                              ),
                              transitionBuilder: (child, animation) {
                                if (reduceMotion) return child;
                                return FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.025),
                                      end: Offset.zero,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                );
                              },
                              child: KeyedSubtree(
                                key: ValueKey(_step),
                                child: _buildStep(),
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
          ),
        ),
      ),
    );
  }

  Widget _buildStep() => switch (_step) {
        OnboardingStep.welcome => WelcomeStep(
            onTelegramSignIn: _openTelegramSignIn,
            onRestore: () => _goTo(OnboardingStep.restore, forward: true),
            onCreateVault: _orbitE2E ? _startLocalCreate : null,
            saving: _saving,
            error: _error,
          ),
        OnboardingStep.telegramConfirm => TelegramConfirmStep(
            onBack: _back,
            onCreateVault: _createVault,
            onRestoreExisting: () =>
                _goTo(OnboardingStep.restore, forward: true),
            saving: _saving,
            error: _error,
          ),
        OnboardingStep.restore => RestoreStep(
            controller: _restoreInput,
            saving: _saving,
            error: _error,
            onBack: _back,
            onRestore: _restoreVault,
            telegramConnected: _pendingTelegram != null,
            onTelegramSignIn: _connectTelegramForRestore,
          ),
      };
}
