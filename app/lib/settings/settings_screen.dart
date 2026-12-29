import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../health/health_screen.dart';
import '../l10n/l10n.dart';
import '../library/storage_screen.dart';
import '../library/trash_screen.dart';
import '../main.dart';
import '../onboarding/telegram_signin_screen.dart';
import '../security/app_lock_store.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/format.dart';
import '../ui/gallery.dart';
import '../ui/locale_store.dart';
import '../ui/motion.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../updates/update_controller.dart';
import '../updates/update_sheet.dart';
import '../vault/secret_store.dart';
import '../vault/telegram_migration.dart';
import '../vault/vault_service.dart';
import 'backup_rules.dart';
import 'recovery_phrase_screen.dart';

const String orbitSourceUrl = 'https://github.com/SachinD6/orbit';

const double _settingsCardGap = 14.0;

final telegramBackendProvider = FutureProvider<String>((ref) async {
  final store = ref.watch(telegramCredentialStoreProvider);
  return await store.readBackend() ?? vaultBackendLocal;
});

final _settingsStorageSummaryProvider =
    StreamProvider.autoDispose<StorageSummary>((ref) async* {
  final db = ref.watch(databaseProvider);
  final vault = ref.watch(vaultServiceProvider);
  yield await vault.storageSummary();
  await for (final _ in db.tableUpdates(
    TableUpdateQuery.onAllTables([db.nodes, db.fileVersions]),
  )) {
    yield await vault.storageSummary();
  }
});

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  var _savingOcr = false;

  Future<void> _setOcrEnabled(bool enabled) async {
    if (_savingOcr) return;
    final l10n = context.l10n;
    setState(() => _savingOcr = true);
    try {
      await ref.read(ocrSettingsStoreProvider).save(enabled);
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.settingsOcrSaveFailed);
    } finally {
      if (mounted) setState(() => _savingOcr = false);
    }
  }

  String _themeLabel(AppLocalizations l10n, ThemeMode mode) => switch (mode) {
        ThemeMode.system => l10n.themeSystem,
        ThemeMode.light => l10n.themeLight,
        ThemeMode.dark => l10n.themeDark,
      };

  String _localeLabel(AppLocalizations l10n, String pref) => switch (pref) {
        'en' => l10n.languageEnglish,
        'es' => l10n.languageSpanish,
        'hi' => l10n.languageHindi,
        _ => l10n.languageSystem,
      };

  void _open(Widget page) {
    Navigator.of(context).push(OrbitPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final mode = ref.watch(themeModeProvider).valueOrNull ?? ThemeMode.system;
    final localePreference =
        ref.watch(localeProvider).valueOrNull ?? localeSystem;
    final ocrEnabled = ref.watch(ocrEnabledProvider).valueOrNull ?? false;
    final appLockSettings = ref.watch(appLockSettingsProvider).valueOrNull ??
        const AppLockSettings();
    final backupRules =
        ref.watch(backupRulesProvider).valueOrNull ?? const BackupRules();
    final telegramConnected =
        ref.watch(telegramBackendProvider).valueOrNull == vaultBackendTelegram;
    final storage = ref.watch(_settingsStorageSummaryProvider).valueOrNull;
    final update = ref.watch(updateControllerProvider);
    final backupValue = telegramConnected
        ? l10n.settingsBackupStatusConnected
        : backupRules.wifiOnly
            ? l10n.settingsBackupStatusWifi
            : l10n.settingsBackupStatusLocal;

    return ColoredBox(
      color: OrbitColors.settingsBackground,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final inset = constraints.maxWidth > 720
                  ? (constraints.maxWidth - 720) / 2
                  : 0.0;
              return ListView(
                padding: EdgeInsets.fromLTRB(
                  OrbitSpacing.page + inset,
                  10,
                  OrbitSpacing.page + inset,
                  40,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 20),
                    child: Row(
                      children: [
                        IconButton(
                          key: const ValueKey('settings-back-home'),
                          tooltip: l10n.actionBack,
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            ref.read(selectedTabProvider.notifier).state = 0;
                          },
                          icon: OrbitIcon(
                            OrbitGlyph.chevronLeft,
                            size: 24,
                            color: OrbitColors.textPrimary,
                          ),
                        ),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              l10n.tabSettings,
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                    color: OrbitColors.textPrimary,
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  ),
                  CleanGroupCard(
                    children: [
                      _SettingsRow(
                        key: const ValueKey('settings-open-storage'),
                        glyph: OrbitGlyph.storage,
                        title: l10n.storageTitle,
                        value: storage == null
                            ? null
                            : formatBytes(storage.liveBytes),
                        onTap: () => _open(const StorageScreen()),
                      ),
                      _SettingsRow(
                        key: const ValueKey('settings-trash'),
                        glyph: OrbitGlyph.trash,
                        title: l10n.settingsTrashTitle,
                        value: (storage?.trashBytes ?? 0) > 0
                            ? formatBytes(storage!.trashBytes)
                            : null,
                        onTap: () => _open(const TrashScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: _settingsCardGap),
                  CleanGroupCard(
                    children: [
                      _SettingsRow(
                        key: const ValueKey('settings-transfers'),
                        glyph: OrbitGlyph.swapVert,
                        title: l10n.transfersTitle,
                        onTap: () => ref
                            .read(transfersOpenProvider.notifier)
                            .state = true,
                      ),
                      _SettingsRow(
                        key: const ValueKey('settings-backup-nav'),
                        glyph: OrbitGlyph.cloud,
                        title: l10n.settingsBackupSection,
                        value: backupValue,
                        onTap: () => _open(const BackupSettingsScreen()),
                      ),
                      _SettingsRow(
                        key: const ValueKey('settings-vault-hero'),
                        glyph: telegramConnected
                            ? OrbitGlyph.cloudCheck
                            : OrbitGlyph.lock,
                        title: telegramConnected
                            ? l10n.restoreTelegramConnected
                            : l10n.libraryEncryptedOnPhone,
                        onTap: () => _open(const StorageScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: _settingsCardGap),
                  CleanGroupCard(
                    children: [
                      _SettingsRow(
                        key: const ValueKey('settings-appearance-nav'),
                        glyph: OrbitGlyph.contrast,
                        title: l10n.settingsAppearanceSection,
                        value: _themeLabel(l10n, mode),
                        onTap: () => _open(const AppearanceSettingsScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: _settingsCardGap),
                  CleanGroupCard(
                    children: [
                      _SettingsRow(
                        key: const ValueKey('settings-security-nav'),
                        glyph: OrbitGlyph.shield,
                        title: l10n.settingsSecuritySection,
                        value: appLockSettings.enabled
                            ? l10n.settingsSecurityLockOn
                            : l10n.settingsSecurityLockOff,
                        onTap: () => _open(const SecuritySettingsScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: _settingsCardGap),
                  CleanGroupCard(
                    children: [
                      _SettingsRow(
                        key: const ValueKey('settings-language-nav'),
                        glyph: OrbitGlyph.globe,
                        title: l10n.settingsLanguageSection,
                        value: _localeLabel(l10n, localePreference),
                        onTap: () => _open(const LanguageSettingsScreen()),
                      ),
                      _SettingsRow(
                        key: const ValueKey('settings-health'),
                        glyph: OrbitGlyph.shieldCheck,
                        title: l10n.settingsHealthTitle,
                        onTap: () => _open(const HealthScreen()),
                      ),
                      _SettingsRow(
                        key: const ValueKey('settings-about-nav'),
                        glyph: OrbitGlyph.info,
                        title: l10n.settingsAboutSection,
                        value: update.currentVersion == null
                            ? null
                            : 'v${displayOrbitVersion(update.currentVersion!)}',
                        onTap: () => _open(const AboutSettingsScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  CleanSectionLabel(l10n.settingsDataPrivacySection),
                  CleanGroupCard(
                    children: [
                      _SettingsPrivacyToggleCard(
                        switchKey: const ValueKey('settings-ocr-toggle'),
                        title: l10n.settingsOcrTitle,
                        description: l10n.settingsOcrShortSubtitle,
                        semanticsLabel: l10n.settingsOcrSemantics,
                        value: ocrEnabled,
                        busy: _savingOcr,
                        onChanged: _setOcrEnabled,
                      ),
                    ],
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

/// Appearance sub-page matching the reference layout: circular back button,
/// centered title, bordered segmented color scheme well, and two light/dark
/// accent preview cards.
class AppearanceSettingsScreen extends ConsumerStatefulWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  ConsumerState<AppearanceSettingsScreen> createState() =>
      _AppearanceSettingsScreenState();
}

class _AppearanceSettingsScreenState
    extends ConsumerState<AppearanceSettingsScreen> {
  var _savingTheme = false;
  var _savingDynamicColor = false;

  Future<void> _setThemeMode(ThemeMode mode) async {
    if (_savingTheme) return;
    if ((ref.read(themeModeProvider).valueOrNull ?? ThemeMode.system) == mode) {
      return;
    }
    final l10n = context.l10n;
    setState(() => _savingTheme = true);
    try {
      await ref.read(themeModeStoreProvider).save(mode);
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.themeSaveFailed);
    } finally {
      if (mounted) setState(() => _savingTheme = false);
    }
  }

  Future<void> _setDynamicColorEnabled(bool enabled) async {
    if (_savingDynamicColor) return;
    final current = ref.read(dynamicColorEnabledProvider).valueOrNull ?? true;
    if (current == enabled) return;
    final l10n = context.l10n;
    setState(() => _savingDynamicColor = true);
    try {
      await ref.read(dynamicColorStoreProvider).save(enabled);
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.themeSaveFailed);
    } finally {
      if (mounted) setState(() => _savingDynamicColor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final mode = ref.watch(themeModeProvider).valueOrNull ?? ThemeMode.system;
    final dynamicColorEnabled =
        ref.watch(dynamicColorEnabledProvider).valueOrNull ?? true;
    return CleanPageScaffold(
      title: l10n.settingsAppearanceSection,
      children: [
        CleanSectionLabel(l10n.settingsColorSchemeLabel),
        _ReferenceSegmentedControl<ThemeMode>(
          value: mode,
          busy: _savingTheme,
          onSelected: _setThemeMode,
          options: [
            _PillOption(
              value: ThemeMode.system,
              label: l10n.themeSystem,
              key: const ValueKey('theme-system'),
            ),
            _PillOption(
              value: ThemeMode.light,
              label: l10n.themeLight,
              key: const ValueKey('theme-light'),
            ),
            _PillOption(
              value: ThemeMode.dark,
              label: l10n.themeDark,
              key: const ValueKey('theme-dark'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        CleanSectionLabel(l10n.settingsAccentLabel),
        Row(
          children: [
            Expanded(
              child: _AccentPreviewCard(
                key: const ValueKey('accent-orbit-blue'),
                label: l10n.settingsAccentOrbitBlue,
                selected: !dynamicColorEnabled,
                lightDot: OrbitColors.accentSwatchOrbitLight,
                darkDot: OrbitColors.accentSwatchOrbitDark,
                onTap: _savingDynamicColor
                    ? null
                    : () => _setDynamicColorEnabled(false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _AccentPreviewCard(
                key: const ValueKey('accent-dynamic'),
                label: l10n.settingsAccentDynamic,
                selected: dynamicColorEnabled,
                lightDot: OrbitColors.dynamicSeed ??
                    OrbitColors.accentSwatchForestLight,
                darkDot: OrbitColors.dynamicSeed == null
                    ? OrbitColors.accentSwatchForestDark
                    : OrbitColors.accent,
                onTap: _savingDynamicColor
                    ? null
                    : () => _setDynamicColorEnabled(true),
              ),
            ),
          ],
        ),
        const SizedBox(height: _settingsCardGap),
        CleanGroupCard(
          children: [
            _SettingsPrivacyToggleCard(
              switchKey: const ValueKey('settings-dynamic-color-toggle'),
              title: l10n.settingsDynamicColorTitle,
              description: l10n.settingsDynamicColorSubtitle,
              semanticsLabel: l10n.settingsDynamicColorSemantics,
              value: dynamicColorEnabled,
              busy: _savingDynamicColor,
              onChanged: _setDynamicColorEnabled,
            ),
          ],
        ),
      ],
    );
  }
}

class _AccentPreviewCard extends StatelessWidget {
  const _AccentPreviewCard({
    super.key,
    required this.label,
    required this.selected,
    required this.lightDot,
    required this.darkDot,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color lightDot;
  final Color darkDot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor =
        selected ? OrbitColors.settingsCta : OrbitColors.settingsSegmentBorder;
    return Material(
      color: OrbitColors.settingsCard,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: AnimatedContainer(
          duration: OrbitMotion.duration(context, OrbitMotion.fast),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: borderColor,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _MiniLogoTile(
                      background: Colors.white,
                      ringColor: lightDot,
                      dotColor: OrbitColors.surfacePreviewLightInk,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MiniLogoTile(
                      background: OrbitColors.surfacePreviewDarkCanvas,
                      borderColor: Colors.white.withOpacity(0.10),
                      ringColor: darkDot,
                      dotColor: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: OrbitColors.textPrimary,
                      ),
                    ),
                  ),
                  if (selected)
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: OrbitColors.settingsCta,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: OrbitIcon(
                          OrbitGlyph.check,
                          size: 14,
                          color: OrbitColors.settingsCtaForeground,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniLogoTile extends StatelessWidget {
  const _MiniLogoTile({
    required this.background,
    required this.ringColor,
    required this.dotColor,
    this.borderColor,
  });

  final Color background;
  final Color ringColor;
  final Color dotColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
          border: borderColor == null ? null : Border.all(color: borderColor!),
        ),
        alignment: Alignment.center,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ringColor, width: 3.5),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dotColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// Language picker sub-page.
class LanguageSettingsScreen extends ConsumerStatefulWidget {
  const LanguageSettingsScreen({super.key});

  @override
  ConsumerState<LanguageSettingsScreen> createState() =>
      _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState
    extends ConsumerState<LanguageSettingsScreen> {
  var _saving = false;

  Future<void> _setLocale(String preference) async {
    if (_saving) return;
    if ((ref.read(localeProvider).valueOrNull ?? localeSystem) == preference) {
      return;
    }
    final l10n = context.l10n;
    setState(() => _saving = true);
    try {
      await ref.read(localeStoreProvider).save(preference);
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.languageSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final current = ref.watch(localeProvider).valueOrNull ?? localeSystem;
    final options = <(String value, String label, Key key)>[
      (localeSystem, l10n.languageSystem, const ValueKey('language-system')),
      ('en', l10n.languageEnglish, const ValueKey('language-en')),
      ('es', l10n.languageSpanish, const ValueKey('language-es')),
      ('hi', l10n.languageHindi, const ValueKey('language-hi')),
    ];
    return CleanPageScaffold(
      title: l10n.settingsLanguageSection,
      children: [
        CleanGroupCard(
          children: [
            for (final option in options)
              _SettingsRow(
                key: option.$3,
                glyph: null,
                title: option.$2,
                trailing: current == option.$1
                    ? OrbitIcon(
                        OrbitGlyph.checkCircle,
                        size: 20,
                        filled: true,
                        color: OrbitColors.accent,
                      )
                    : null,
                showChevron: false,
                busy: _saving && current == option.$1,
                onTap: _saving ? null : () => _setLocale(option.$1),
              ),
          ],
        ),
      ],
    );
  }
}

/// Security sub-page containing recovery phrase, local index note, app lock,
/// screenshot protection, and lock timeout.
class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  var _appLockBusy = false;
  var _screenshotBusy = false;
  var _timeoutBusy = false;

  bool get _busy => _appLockBusy || _screenshotBusy || _timeoutBusy;

  Future<void> _setAppLock(bool enabled) async {
    if (_busy) return;
    final l10n = context.l10n;
    final store = ref.read(appLockStoreProvider);
    final service = ref.read(appLockServiceProvider);
    setState(() => _appLockBusy = true);
    try {
      if (!enabled) {
        final current = await store.load();
        await store.save(current.copyWith(enabled: false));
        await service.setSecureFlag(false);
        return;
      }
      final secure = await service.isDeviceSecure();
      if (!mounted) return;
      if (!secure) {
        OrbitToast.show(context, l10n.settingsAppLockNoScreenLock);
        return;
      }
      final ok = await service.authenticate(
        title: l10n.settingsAppLockEnableTitle,
        subtitle: l10n.settingsAppLockConfirmSubtitle,
        description: l10n.settingsAppLockConfirmDescription,
      );
      if (!mounted) return;
      if (!ok) {
        OrbitToast.show(context, l10n.settingsAppLockVerifyFailed);
        return;
      }
      final current = await store.load();
      await store.save(current.copyWith(enabled: true));
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.settingsAppLockSaveFailed);
    } finally {
      if (mounted) setState(() => _appLockBusy = false);
    }
  }

  Future<void> _setScreenshot(bool enabled) async {
    if (_busy) return;
    final l10n = context.l10n;
    final store = ref.read(appLockStoreProvider);
    final service = ref.read(appLockServiceProvider);
    setState(() => _screenshotBusy = true);
    try {
      final current = await store.load();
      if (!current.enabled) return;
      await store.save(current.copyWith(screenshotProtection: enabled));
      await service.setSecureFlag(enabled);
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.settingsAppLockSaveFailed);
    } finally {
      if (mounted) setState(() => _screenshotBusy = false);
    }
  }

  Future<void> _setTimeout(int seconds) async {
    if (_busy) return;
    final l10n = context.l10n;
    final store = ref.read(appLockStoreProvider);
    setState(() => _timeoutBusy = true);
    try {
      final current = await store.load();
      await store.save(current.copyWith(timeoutSeconds: seconds));
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.settingsAppLockSaveFailed);
    } finally {
      if (mounted) setState(() => _timeoutBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final settings = ref.watch(appLockSettingsProvider).valueOrNull ??
        const AppLockSettings();
    final appLockEnabled = settings.enabled;
    final screenshotEnabled = appLockEnabled && settings.screenshotProtection;

    return CleanPageScaffold(
      title: l10n.settingsSecuritySection,
      children: [
        CleanGroupCard(
          children: [
            _SettingsRow(
              key: const ValueKey('settings-recovery-phrase'),
              glyph: OrbitGlyph.key,
              title: l10n.recoveryPhraseTitle,
              onTap: () => Navigator.of(context).push(
                OrbitPageRoute<void>(
                  builder: (_) => const RecoveryPhraseScreen(),
                ),
              ),
            ),
            _SettingsRow(
              glyph: OrbitGlyph.lock,
              title: l10n.settingsLocalIndexTitle,
              subtitle: l10n.settingsLocalIndexSubtitle,
              showChevron: false,
            ),
          ],
        ),
        const SizedBox(height: _settingsCardGap),
        CleanGroupCard(
          children: [
            _SettingsSwitchRow(
              switchKey: const ValueKey('settings-app-lock-toggle'),
              glyph: OrbitGlyph.fingerprint,
              title: l10n.settingsAppLockTitle,
              semanticsLabel: l10n.settingsAppLockTitle,
              value: appLockEnabled,
              enabled: !_busy,
              busy: _appLockBusy,
              onChanged: _setAppLock,
            ),
            _SettingsSwitchRow(
              switchKey: const ValueKey('settings-screenshot-toggle'),
              glyph: OrbitGlyph.scan,
              title: l10n.settingsBlockScreenshotsTitle,
              semanticsLabel: l10n.settingsBlockScreenshotsTitle,
              value: screenshotEnabled,
              enabled: appLockEnabled && !_busy,
              busy: _screenshotBusy,
              onChanged: _setScreenshot,
            ),
          ],
        ),
        if (appLockEnabled) ...[
          const SizedBox(height: 20),
          CleanSectionLabel(l10n.settingsLockAfter),
          _ReferenceSegmentedControl<int>(
            value: settings.timeoutSeconds,
            busy: _busy,
            onSelected: _setTimeout,
            options: [
              _PillOption(
                value: 0,
                label: l10n.settingsLockImmediately,
                key: const ValueKey('app-lock-timeout-0'),
              ),
              _PillOption(
                value: 60,
                label: l10n.settingsLockOneMinute,
                key: const ValueKey('app-lock-timeout-60'),
              ),
              _PillOption(
                value: 300,
                label: l10n.settingsLockFiveMinutes,
                key: const ValueKey('app-lock-timeout-300'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Backup & export sub-page containing Telegram backup migration, upload
/// rules, camera folder auto-import, resilient mode, and plaintext export.
class BackupSettingsScreen extends ConsumerStatefulWidget {
  const BackupSettingsScreen({super.key});

  @override
  ConsumerState<BackupSettingsScreen> createState() =>
      _BackupSettingsScreenState();
}

class _BackupSettingsScreenState extends ConsumerState<BackupSettingsScreen> {
  var _wifiBusy = false;
  var _chargingBusy = false;
  var _cameraBusy = false;
  var _migrating = false;
  var _savingResilient = false;
  var _exporting = false;

  bool get _busy =>
      _wifiBusy ||
      _chargingBusy ||
      _cameraBusy ||
      _migrating ||
      _savingResilient ||
      _exporting;

  Future<void> _connectTelegramBackup() async {
    if (_busy) return;
    final l10n = context.l10n;
    final navigator = Navigator.of(context, rootNavigator: true);
    final confirmed = await OrbitConfirmDialog.show(
      context,
      key: const ValueKey('settings-telegram-confirm-dialog'),
      confirmKey: const ValueKey('settings-telegram-confirm'),
      title: l10n.settingsTelegramConfirmTitle,
      body: l10n.settingsTelegramConfirmBody,
      confirmLabel: l10n.settingsTelegramConfirmAction,
    );
    if (!confirmed || !mounted) return;
    final store = ref.read(telegramCredentialStoreProvider);
    final support = ref.read(appDirectoryProvider);
    final authFactory = ref.read(telegramAuthFactoryProvider);
    final transportFactory = ref.read(telegramTransportFactoryProvider);
    final result = await navigator.push<TelegramSignInResult>(
      OrbitPageRoute<TelegramSignInResult>(
        builder: (_) => TelegramSignInScreen(
          credentialStore: store,
          authFactory: authFactory,
          transportFactory: transportFactory,
          supportDirectory: support,
          persistOnReady: false,
        ),
      ),
    );
    if (!mounted || result == null) return;
    final session = ref.read(vaultSessionProvider);
    final db = ref.read(databaseProvider);
    final vaultRoot = ref.read(vaultServiceProvider).vaultRoot ?? support;
    final localGateway = ref.read(telegramGatewayProvider);
    final environmentOpener = ref.read(telegramEnvironmentOpenerProvider);
    final reopen = ref.read(vaultReopenProvider);
    final queue = ref.read(transferQueueProvider);
    setState(() => _migrating = true);
    final progress =
        ValueNotifier<({int done, int total})>((done: 0, total: 0));
    var dialogOpen = true;
    final dialogClosed = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          key: const ValueKey('settings-telegram-progress-dialog'),
          title: Text(dialogContext.l10n.settingsTelegramProgressTitle),
          content: ValueListenableBuilder<({int done, int total})>(
            valueListenable: progress,
            builder: (context, value, _) {
              final l10n = context.l10n;
              final total = value.total;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.settingsTelegramProgressBody),
                  const SizedBox(height: OrbitSpacing.three),
                  LinearProgressIndicator(
                    value: total > 0 ? value.done / total : 0,
                  ),
                  const SizedBox(height: OrbitSpacing.two),
                  Text(
                    total > 0
                        ? l10n.settingsTelegramProgressCount(
                            value.done,
                            value.total,
                          )
                        : l10n.settingsTelegramProgressPreparing,
                    key: const ValueKey('settings-telegram-progress-text'),
                    style: orbitTabularStyle(
                      Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ).whenComplete(() => dialogOpen = false);
    var migrated = false;
    try {
      if (session == null) throw StateError('no vault session');
      await queue.freezeForMigration();
      await migrateLocalVaultToTelegram(
        session: session,
        db: db,
        vaultRoot: vaultRoot,
        localGateway: localGateway,
        credentialStore: store,
        credentials: TelegramAppCredentials(
          apiId: result.apiId,
          apiHash: result.apiHash,
        ),
        environmentOpener: environmentOpener,
        support: support,
        onProgress: (done, total) {
          progress.value = (done: done, total: total);
        },
      );
      migrated = true;
    } on Object {
      if (mounted) OrbitToast.show(context, l10n.settingsTelegramMigrateFailed);
    } finally {
      if (!migrated) queue.thaw();
      if (dialogOpen && navigator.mounted) navigator.pop();
      unawaited(dialogClosed.whenComplete(progress.dispose));
      if (mounted) setState(() => _migrating = false);
    }
    if (!migrated) return;
    try {
      await reopen();
    } finally {
      queue.thaw();
    }
  }

  Future<void> _saveWifi(bool value) async {
    if (_busy) return;
    final l10n = context.l10n;
    final store = ref.read(backupRulesStoreProvider);
    setState(() => _wifiBusy = true);
    try {
      final current = await store.load();
      await store.save(current.copyWith(wifiOnly: value));
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.cameraFolderSaveFailed);
    } finally {
      if (mounted) setState(() => _wifiBusy = false);
    }
  }

  Future<void> _saveCharging(bool value) async {
    if (_busy) return;
    final l10n = context.l10n;
    final store = ref.read(backupRulesStoreProvider);
    setState(() => _chargingBusy = true);
    try {
      final current = await store.load();
      await store.save(current.copyWith(chargingOnly: value));
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.cameraFolderSaveFailed);
    } finally {
      if (mounted) setState(() => _chargingBusy = false);
    }
  }

  Future<void> _removeCameraFolder(String path) async {
    if (_busy) return;
    final l10n = context.l10n;
    final confirmed = await OrbitConfirmDialog.show(
      context,
      key: const ValueKey('backup-camera-remove-dialog'),
      confirmKey: const ValueKey('backup-camera-remove-confirm'),
      title: l10n.cameraFolderRemoveConfirmTitle,
      body: l10n.cameraFolderRemoveConfirmBody(path),
      confirmLabel: l10n.settingsBackupCameraRemove,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _cameraBusy = true);
    final store = ref.read(backupRulesStoreProvider);
    try {
      final current = await store.load();
      await store.save(current.copyWith(cameraFolderPath: null));
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.cameraFolderSaveFailed);
    } finally {
      if (mounted) setState(() => _cameraBusy = false);
    }
  }

  Future<void> _pickCameraFolder() async {
    if (_busy) return;
    final l10n = context.l10n;
    final store = ref.read(backupRulesStoreProvider);
    setState(() => _cameraBusy = true);
    try {
      String? target;
      try {
        target = await FilePicker.platform.getDirectoryPath();
      } on Object {
        if (!mounted) return;
        OrbitToast.show(context, l10n.folderPickerFailed);
        return;
      }
      if (target == null || !mounted) return;
      final current = await store.load();
      await store.save(current.copyWith(cameraFolderPath: target));
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.cameraFolderSaveFailed);
    } finally {
      if (mounted) setState(() => _cameraBusy = false);
    }
  }

  Future<void> _setResilientEnabled(bool enabled) async {
    if (_savingResilient) return;
    final l10n = context.l10n;
    setState(() => _savingResilient = true);
    try {
      await ref.read(resilientModeStoreProvider).save(enabled);
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.settingsResilientSaveFailed);
    } finally {
      if (mounted) setState(() => _savingResilient = false);
    }
  }

  Future<void> _exportAll() async {
    if (_exporting) return;
    final l10n = context.l10n;
    final confirmed = await OrbitConfirmDialog.show(
      context,
      key: const ValueKey('export-confirm-dialog'),
      confirmKey: const ValueKey('export-confirm'),
      title: l10n.exportConfirmTitle,
      body: l10n.exportConfirmBody,
      confirmLabel: l10n.exportConfirmAction,
    );
    if (!confirmed || !mounted) return;
    setState(() => _exporting = true);
    try {
      String? target;
      try {
        target = await FilePicker.platform.getDirectoryPath();
      } on Object {
        if (!mounted) return;
        OrbitToast.show(context, l10n.folderPickerFailed);
        return;
      }
      if (target == null || !mounted) return;
      final manifest =
          await ref.read(vaultServiceProvider).exportAll(Directory(target));
      if (!mounted) return;
      final failed = manifest.failed.length;
      OrbitToast.show(
        context,
        failed == 0
            ? l10n.exportFailedCount(manifest.exported.length, target)
            : l10n.exportFailedPartial(manifest.exported.length, failed),
      );
    } on VaultServiceException catch (error) {
      if (!mounted) return;
      OrbitToast.show(context, error.message);
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.exportVaultFailed);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final rules =
        ref.watch(backupRulesProvider).valueOrNull ?? const BackupRules();
    final cameraPath = rules.cameraFolderPath;
    final telegramBackend = ref.watch(telegramBackendProvider);
    final telegramConnected =
        telegramBackend.valueOrNull == vaultBackendTelegram;
    final telegramAvailable = !telegramBackend.isLoading &&
        !telegramBackend.hasError &&
        !telegramConnected;
    final resilientEnabled =
        ref.watch(resilientModeEnabledProvider).valueOrNull ?? false;

    return CleanPageScaffold(
      title: l10n.settingsBackupSection,
      children: [
        CleanGroupCard(
          children: [
            _SettingsRow(
              key: const ValueKey('settings-telegram-backup'),
              glyph:
                  telegramConnected ? OrbitGlyph.cloudCheck : OrbitGlyph.cloud,
              title: telegramConnected
                  ? l10n.settingsTelegramConnectedTitle
                  : l10n.settingsTelegramBackupTitle,
              subtitle: telegramConnected
                  ? l10n.settingsTelegramConnectedSubtitle
                  : l10n.settingsTelegramBackupSubtitle,
              trailing: telegramConnected
                  ? OrbitIcon(
                      OrbitGlyph.checkCircle,
                      size: 20,
                      filled: true,
                      color: OrbitColors.success,
                    )
                  : null,
              showChevron: !telegramConnected,
              busy: _migrating,
              onTap: !telegramAvailable || _migrating
                  ? null
                  : _connectTelegramBackup,
            ),
          ],
        ),
        const SizedBox(height: _settingsCardGap),
        CleanGroupCard(
          children: [
            _SettingsSwitchRow(
              switchKey: const ValueKey('backup-wifi-only'),
              glyph: OrbitGlyph.wifi,
              title: l10n.settingsBackupWifiTitle,
              semanticsLabel: l10n.settingsBackupWifiSemantics,
              value: rules.wifiOnly,
              enabled: !_busy,
              busy: _wifiBusy,
              onChanged: _saveWifi,
            ),
            _SettingsSwitchRow(
              switchKey: const ValueKey('backup-charging-only'),
              glyph: OrbitGlyph.battery,
              title: l10n.settingsBackupChargingTitle,
              semanticsLabel: l10n.settingsBackupChargingSemantics,
              value: rules.chargingOnly,
              enabled: !_busy,
              busy: _chargingBusy,
              onChanged: _saveCharging,
            ),
            _SettingsRow(
              key: const ValueKey('backup-camera-folder'),
              glyph: OrbitGlyph.image,
              title: l10n.settingsBackupCameraTitle,
              subtitle: cameraPath ?? l10n.settingsBackupCameraNotSet,
              trailing: cameraPath == null
                  ? null
                  : TextButton(
                      key: const ValueKey('backup-camera-remove'),
                      onPressed:
                          _busy ? null : () => _removeCameraFolder(cameraPath),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      child: Text(l10n.settingsBackupCameraRemove),
                    ),
              showChevron: cameraPath == null,
              busy: _cameraBusy,
              onTap: _busy ? null : _pickCameraFolder,
            ),
          ],
        ),
        const SizedBox(height: 18),
        CleanSectionLabel(l10n.settingsResilienceSection),
        CleanGroupCard(
          children: [
            _SettingsPrivacyToggleCard(
              switchKey: const ValueKey('settings-resilient-toggle'),
              title: l10n.settingsResilientTitle,
              description: l10n.settingsResilientSubtitle,
              semanticsLabel: l10n.settingsResilientSemantics,
              value: resilientEnabled,
              busy: _savingResilient,
              onChanged: _setResilientEnabled,
            ),
          ],
        ),
        const SizedBox(height: _settingsCardGap),
        CleanGroupCard(
          children: [
            _SettingsRow(
              key: const ValueKey('settings-export'),
              glyph: OrbitGlyph.download,
              title: l10n.settingsExportTitle,
              subtitle: _exporting ? l10n.settingsExportSubtitleProgress : null,
              busy: _exporting,
              onTap: _exporting ? null : _exportAll,
            ),
          ],
        ),
      ],
    );
  }
}

/// About sub-page consolidating updates, storage info, design gallery,
/// source code link, MIT license, and Telegram API disclosure.
class AboutSettingsScreen extends ConsumerWidget {
  const AboutSettingsScreen({super.key});

  Future<void> _openUpdates(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(updateControllerProvider.notifier);
    final current = ref.read(updateControllerProvider);
    if (current.release != null && current.phase != UpdatePhase.checking) {
      await showUpdateSheet(context);
      return;
    }
    await controller.checkForUpdate();
    if (!context.mounted) return;
    final next = ref.read(updateControllerProvider);
    if (next.release != null && next.phase == UpdatePhase.available) {
      await showUpdateSheet(context);
    }
  }

  Future<void> _copySource(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: orbitSourceUrl));
    if (!context.mounted) return;
    OrbitToast.show(context, context.l10n.settingsSourceCopied);
  }

  Future<void> _showInfoSheet(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    final theme = Theme.of(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: OrbitColors.settingsCard,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: OrbitColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  body,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: OrbitColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Theme.of(context);
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final update = ref.watch(updateControllerProvider);
    return CleanPageScaffold(
      title: l10n.settingsAboutSection,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 22),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: OrbitColors.settingsCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: OrbitColors.settingsCardBorder),
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: OrbitColors.accent, width: 3.5),
                  ),
                  alignment: Alignment.center,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: OrbitColors.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Orbit',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: OrbitColors.textPrimary,
                ),
              ),
              if (update.currentVersion != null) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.settingsVersionLabel(
                    displayOrbitVersion(update.currentVersion!),
                  ),
                  style: orbitTabularStyle(
                    theme.textTheme.bodySmall?.copyWith(
                      color: OrbitColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        CleanGroupCard(
          children: [
            _SettingsRow(
              key: const ValueKey('settings-updates'),
              glyph: OrbitGlyph.download,
              title: l10n.settingsUpdatesTitle,
              subtitle: localizedUpdateTileSubtitle(l10n, update),
              value: update.currentVersion == null
                  ? null
                  : 'v${displayOrbitVersion(update.currentVersion!)}',
              showChevron: update.currentVersion == null,
              onTap: () => _openUpdates(context, ref),
            ),
            _SettingsRow(
              key: const ValueKey('settings-where-files'),
              glyph: OrbitGlyph.info,
              title: l10n.settingsWhereFilesTitle,
              onTap: () => _showInfoSheet(
                context,
                title: l10n.settingsWhereFilesTitle,
                body: l10n.settingsWhereFilesSubtitle,
              ),
            ),
            _SettingsRow(
              key: const ValueKey('settings-design-gallery'),
              glyph: OrbitGlyph.palette,
              title: l10n.settingsDesignGalleryTitle,
              onTap: () => Navigator.of(context).push(
                OrbitPageRoute<void>(
                  builder: (_) => const DesignGalleryScreen(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        CleanSectionLabel(l10n.settingsOpenSourceSection),
        CleanGroupCard(
          children: [
            _SettingsRow(
              glyph: OrbitGlyph.code,
              title: l10n.settingsSourceCodeTitle,
              subtitle: orbitSourceUrl,
              trailing: OrbitIcon(
                OrbitGlyph.copy,
                size: 18,
                color: OrbitColors.textSecondary,
              ),
              showChevron: false,
              onTap: () => _copySource(context),
            ),
            _SettingsRow(
              glyph: OrbitGlyph.balance,
              title: l10n.settingsMitTitle,
              onTap: () => _showInfoSheet(
                context,
                title: l10n.settingsMitTitle,
                body: l10n.settingsMitSubtitle,
              ),
            ),
            _SettingsRow(
              glyph: OrbitGlyph.cloud,
              title: l10n.settingsTelegramApiTitle,
              onTap: () => _showInfoSheet(
                context,
                title: l10n.settingsTelegramApiTitle,
                body: l10n.settingsTelegramApiSubtitle,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    super.key,
    required this.glyph,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.showChevron = true,
    this.busy = false,
    this.onTap,
  });

  final OrbitGlyph? glyph;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final bool showChevron;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CleanMetrics.rowMinHeight),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: CleanMetrics.rowHorizontalPadding,
          vertical: subtitle == null ? CleanMetrics.rowVerticalPadding : 14,
        ),
        child: Row(
          children: [
            if (glyph != null) ...[
              OrbitIcon(
                glyph!,
                size: 21,
                color: OrbitColors.textPrimary,
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: OrbitColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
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
    if (onTap == null || busy) return content;
    return OrbitPressable(
      includeSemantics: false,
      scale: 0.985,
      onTap: onTap,
      child: content,
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.switchKey,
    required this.glyph,
    required this.title,
    required this.semanticsLabel,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.busy = false,
  });

  final Key switchKey;
  final OrbitGlyph glyph;
  final String title;
  final String semanticsLabel;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final interactive = enabled && !busy;
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CleanMetrics.rowMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CleanMetrics.rowHorizontalPadding,
          vertical: 10,
        ),
        child: Row(
          children: [
            OrbitIcon(glyph, size: 21, color: OrbitColors.textPrimary),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w500,
                  color: OrbitColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: OrbitSpacing.two),
            Semantics(
              container: true,
              label: semanticsLabel,
              toggled: value,
              child: busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Switch(
                      key: switchKey,
                      value: value,
                      onChanged: interactive ? onChanged : null,
                      activeTrackColor: OrbitColors.settingsCta,
                      activeColor: OrbitColors.settingsCtaForeground,
                    ),
            ),
          ],
        ),
      ),
    );
    if (!interactive) return content;
    return OrbitPressable(
      includeSemantics: false,
      scale: 0.985,
      onTap: () => onChanged(!value),
      child: content,
    );
  }
}

/// Reference-style privacy toggle card: title and switch on the top row with a
/// short supporting description underneath.
class _SettingsPrivacyToggleCard extends StatelessWidget {
  const _SettingsPrivacyToggleCard({
    required this.switchKey,
    required this.title,
    required this.description,
    required this.semanticsLabel,
    required this.value,
    required this.onChanged,
    this.busy = false,
  });

  final Key switchKey;
  final String title;
  final String description;
  final String semanticsLabel;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(
        CleanMetrics.rowHorizontalPadding,
        14,
        CleanMetrics.rowHorizontalPadding,
        16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: OrbitColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: OrbitSpacing.two),
              Semantics(
                container: true,
                label: semanticsLabel,
                toggled: value,
                child: busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Switch(
                        key: switchKey,
                        value: value,
                        onChanged: busy ? null : onChanged,
                        activeTrackColor: OrbitColors.settingsCta,
                        activeColor: OrbitColors.settingsCtaForeground,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13.5,
              height: 1.42,
              color: OrbitColors.textSecondary,
            ),
          ),
        ],
      ),
    );
    if (busy) return content;
    return OrbitPressable(
      includeSemantics: false,
      scale: 0.985,
      onTap: () => onChanged(!value),
      child: content,
    );
  }
}

class _PillOption<T> {
  const _PillOption({
    required this.value,
    required this.label,
    required this.key,
  });

  final T value;
  final String label;
  final Key key;
}

class _ReferenceSegmentedControl<T> extends StatelessWidget {
  const _ReferenceSegmentedControl({
    required this.options,
    required this.value,
    required this.onSelected,
    this.busy = false,
  });

  final List<_PillOption<T>> options;
  final T value;
  final ValueChanged<T> onSelected;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
    final well = Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: OrbitColors.settingsWell,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: OrbitColors.settingsCardBorder),
      ),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: OrbitColors.settingsCard,
          borderRadius: BorderRadius.circular(13),
        ),
        child: largeText
            ? Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final option in options) _segment(context, option),
                ],
              )
            : Row(
                children: [
                  for (final option in options)
                    Expanded(child: _segment(context, option)),
                ],
              ),
      ),
    );
    if (!busy) return well;
    return Row(
      children: [
        Expanded(child: well),
        const SizedBox(width: OrbitSpacing.two),
        const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ],
    );
  }

  Widget _segment(BuildContext context, _PillOption<T> option) {
    final selected = option.value == value;
    final enabled = !busy;
    final segment = AnimatedContainer(
      duration: OrbitMotion.duration(context, OrbitMotion.fast),
      curve: OrbitMotion.emphasized,
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color:
            selected ? OrbitColors.settingsSegmentActive : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: selected
            ? Border.all(color: OrbitColors.settingsSegmentBorder)
            : null,
      ),
      child: Text(
        option.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontSize: 14.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected
                  ? OrbitColors.textPrimary
                  : OrbitColors.textSecondary,
            ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      inMutuallyExclusiveGroup: true,
      child: OrbitPressable(
        key: option.key,
        includeSemantics: false,
        scale: 0.985,
        borderRadius: BorderRadius.circular(10),
        onTap: enabled ? () => onSelected(option.value) : null,
        child: segment,
      ),
    );
  }
}
