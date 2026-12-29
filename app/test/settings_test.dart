import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/main.dart';
import 'package:orbit/ocr/ocr_settings.dart';
import 'package:orbit/settings/settings_screen.dart';
import 'package:orbit/telegram_gateway/fake_gateway.dart';
import 'package:orbit/transfers/transfer_queue.dart';
import 'package:orbit/ui/theme_store.dart';
import 'package:orbit/vault/metadata_sync.dart';
import 'package:orbit/vault/resilient_channel.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_environment.dart';
import 'package:orbit/ui/tokens.dart';
import 'package:path/path.dart' as p;

import 'telegram_signin_harness.dart';
import 'ui_harness.dart';

class _TrackingTransferQueue extends TransferQueue {
  _TrackingTransferQueue({
    required super.db,
    required super.vault,
    required super.gateway,
    required super.stagingRoot,
    required super.session,
  });

  int freezes = 0;
  int thaws = 0;

  @override
  Future<void> freezeForMigration() async {
    freezes++;
    await super.freezeForMigration();
  }

  @override
  void thaw() {
    thaws++;
    super.thaw();
  }
}

class _DelayedBackendStore extends InMemoryTelegramCredentialStore {
  final Completer<String?> backend = Completer<String?>();

  @override
  Future<String?> readBackend() => backend.future;
}

void main() {
  testWidgets('settings groups actions and opens Trash and Health',
      (tester) async {
    await startUi(tester);

    await openSettingsTab(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settings-trash')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-open-storage')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('settings-appearance-nav')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-security-nav')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-backup-nav')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-language-nav')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-about-nav')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('settings-trash')));
    await tester.pumpAndSettle();
    expect(find.text('Trash is empty.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('settings-security-nav')));
    await tester.pumpAndSettle();
    expect(find.text('Recovery phrase'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('settings-recovery-phrase')),
      findsOneWidget,
    );
    expect(find.text('Local index'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-health')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-health')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('settings-health')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('health-ring')), findsOneWidget);
    expect(find.text('Nothing to check yet.'), findsOneWidget);
    expect(find.text('Scan again'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('settings-about-nav')));
    await tester.pumpAndSettle();
    expect(find.text('Where files live'), findsOneWidget);
    expect(find.text('Design gallery'), findsOneWidget);
    expect(find.text('Telegram API'), findsOneWidget);
    expect(find.text('Source code'), findsOneWidget);
    expect(find.text('MIT license'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-export')), findsOneWidget);
    expect(find.text('Export decrypted'), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets(
      'Telegram backup tile invites local vaults and cancel keeps local',
      (tester) async {
    final store = InMemoryTelegramCredentialStore();
    await startUi(tester, telegramCredentialStore: store);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('settings-telegram-backup'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Back up to Telegram'), findsOneWidget);
    expect(
      find.text(
        'Store encrypted files in your own private channel. '
        'Same recovery phrase.',
      ),
      findsOneWidget,
    );

    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-telegram-confirm-dialog')),
      findsOneWidget,
    );
    expect(find.text('Back up to Telegram?'), findsOneWidget);
    expect(
      find.textContaining('create a private channel'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-telegram-confirm-dialog')),
      findsNothing,
    );
    expect(await store.readBackend(), isNull);
    expect(store.values, isEmpty);

    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-telegram-confirm')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('telegram-credentials-submit')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('telegram-back')));
    await tester.pumpAndSettle();
    expect(await store.readBackend(), isNull);
    expect(store.values, isEmpty);
    await stopUi(tester);
  });

  testWidgets('Telegram backend shows connected and disables migration',
      (tester) async {
    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      chatId: '777',
      backend: vaultBackendTelegram,
    );
    await startUi(tester, telegramCredentialStore: store);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('settings-telegram-backup'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Telegram backup connected'), findsOneWidget);
    expect(
      find.text(
        'Encrypted files are stored in your own private Telegram channel.',
      ),
      findsOneWidget,
    );

    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-telegram-confirm-dialog')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('telegram-credentials-submit')),
      findsNothing,
    );
    await stopUi(tester);
  });

  testWidgets(
      'Telegram backup in settings migrates then asks bootstrap to reopen',
      (tester) async {
    final store = InMemoryTelegramCredentialStore();
    final harness = TelegramSignInHarness();
    addTearDown(harness.dispose);
    var reopened = 0;
    final target = FakeGateway(chatId: 'tg-settings');
    final metadata = InMemoryMetadataGateway();
    await startUi(
      tester,
      telegramCredentialStore: store,
      overrides: [
        telegramAuthFactoryProvider.overrideWithValue(harness.authFactory),
        telegramTransportFactoryProvider
            .overrideWithValue(harness.transportFactory),
        telegramEnvironmentOpenerProvider.overrideWithValue(({
          required support,
          required session,
          required root,
          required credentials,
          required chatId,
        }) async {
          expect(chatId, isNull);
          return TelegramGatewayBundle(
            gateway: target,
            buildMetadata: (_) => metadata,
          );
        }),
        vaultReopenProvider.overrideWithValue(() async {
          reopened++;
        }),
      ],
    );
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('settings-telegram-backup'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-telegram-confirm')));
    await tester.pumpAndSettle();
    await driveTelegramSignIn(tester);
    await tester.pumpAndSettle();

    expect(reopened, 1);
    expect(await store.readBackend(), vaultBackendTelegram);
    expect(await store.readPendingRestore(), isTrue);
    expect(await store.readChatId(), 'tg-settings');
    expect(await store.readParityChatId(), isNull);
    expect(
      find.byKey(const ValueKey('settings-telegram-progress-dialog')),
      findsNothing,
    );
    await stopUi(tester);
  });

  testWidgets('migration failure keeps the local vault and shows next step',
      (tester) async {
    final store = InMemoryTelegramCredentialStore();
    final harness = TelegramSignInHarness();
    addTearDown(harness.dispose);
    _TrackingTransferQueue? queue;
    var reopened = 0;
    await startUi(
      tester,
      telegramCredentialStore: store,
      overrides: [
        transferQueueProvider.overrideWith((ref) {
          final session = ref.watch(vaultSessionProvider)!;
          final support = ref.watch(appDirectoryProvider);
          final created = _TrackingTransferQueue(
            db: ref.watch(databaseProvider),
            vault: ref.watch(vaultServiceProvider),
            gateway: ref.watch(telegramGatewayProvider),
            stagingRoot: Directory(
              p.join(support.path, 'orbit', session.vaultId, 'staging'),
            ),
            session: session,
          );
          ref.onDispose(created.dispose);
          unawaited(created.start());
          queue = created;
          return created;
        }),
        telegramAuthFactoryProvider.overrideWithValue(harness.authFactory),
        telegramTransportFactoryProvider
            .overrideWithValue(harness.transportFactory),
        telegramEnvironmentOpenerProvider.overrideWithValue(({
          required support,
          required session,
          required root,
          required credentials,
          required chatId,
        }) async {
          throw const GatewayFailure('offline');
        }),
        vaultReopenProvider.overrideWithValue(() async {
          reopened++;
        }),
      ],
    );
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('settings-telegram-backup'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-telegram-confirm')));
    await tester.pumpAndSettle();
    await driveTelegramSignIn(tester);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Could not back up to Telegram. Your vault is still local on this '
        'phone. Check your connection and try again.',
      ),
      findsOneWidget,
    );
    expect(reopened, 0);
    expect(await store.readBackend(), isNull);
    expect(await store.readPendingRestore(), isFalse);
    expect(queue!.freezes, 1);
    expect(queue!.thaws, 1);
    await stopUi(tester);
  });

  testWidgets(
      'migration finishing after Settings unmounts still reopens the vault',
      (tester) async {
    final store = InMemoryTelegramCredentialStore();
    final harness = TelegramSignInHarness();
    addTearDown(harness.dispose);
    final migrationGate = Completer<void>();
    var reopened = 0;
    final target = FakeGateway(chatId: 'tg-unmount');
    final metadata = InMemoryMetadataGateway();
    await startUi(
      tester,
      telegramCredentialStore: store,
      overrides: [
        telegramAuthFactoryProvider.overrideWithValue(harness.authFactory),
        telegramTransportFactoryProvider
            .overrideWithValue(harness.transportFactory),
        telegramEnvironmentOpenerProvider.overrideWithValue(({
          required support,
          required session,
          required root,
          required credentials,
          required chatId,
        }) async {
          await migrationGate.future;
          return TelegramGatewayBundle(
            gateway: target,
            buildMetadata: (_) => metadata,
          );
        }),
        vaultReopenProvider.overrideWithValue(() async {
          reopened++;
        }),
      ],
    );
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('settings-telegram-backup'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-telegram-confirm')));
    await tester.pumpAndSettle();
    await driveTelegramSignIn(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Preparing your backup...'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    migrationGate.complete();
    for (var i = 0; i < 40 && reopened == 0; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(reopened, 1);
    expect(tester.takeException(), isNull);
    await stopUi(tester);
  });

  testWidgets('Telegram backup tile is disabled while backend state loads',
      (tester) async {
    final store = _DelayedBackendStore();
    await startUi(tester, telegramCredentialStore: store);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('settings-telegram-backup'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-telegram-confirm-dialog')),
      findsNothing,
    );

    store.backend.complete(vaultBackendLocal);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-telegram-confirm-dialog')),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await stopUi(tester);
  });

  testWidgets('Telegram backup tile is disabled when backend lookup fails',
      (tester) async {
    await startUi(
      tester,
      overrides: [
        telegramBackendProvider.overrideWith((ref) async {
          throw StateError('backend unavailable');
        }),
      ],
    );
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('settings-telegram-backup'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-telegram-confirm-dialog')),
      findsNothing,
    );
    await stopUi(tester);
  });

  testWidgets('appearance switches dark and light and persists',
      (tester) async {
    addTearDown(() => setOrbitDarkMode(false));
    final app = await startUi(tester);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-appearance-nav')));
    await tester.pumpAndSettle();
    expect(find.text('Color scheme'), findsOneWidget);
    expect(OrbitColors.isDark, isFalse);
    expect(await ThemeModeStore(app.db).load(), ThemeMode.system);

    await tester.tap(find.byKey(const ValueKey('theme-dark')));
    await tester.pumpAndSettle();
    expect(OrbitColors.isDark, isTrue);
    expect(await ThemeModeStore(app.db).load(), ThemeMode.dark);
    final settingsContext = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(settingsContext).brightness, Brightness.dark);
    expect(OrbitColors.settingsBackground, const Color(0xFF000000));
    expect(OrbitColors.settingsCard, const Color(0xFF0D0E11));
    expect(OrbitColors.surfaceRaised, const Color(0xFF1D2026));

    await tester.tap(find.byKey(const ValueKey('theme-light')));
    await tester.pumpAndSettle();
    expect(OrbitColors.isDark, isFalse);
    expect(await ThemeModeStore(app.db).load(), ThemeMode.light);
    final lightContext = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(lightContext).brightness, Brightness.light);
    expect(OrbitColors.surfaceRaised, const Color(0xFFFFFFFF));
    await stopUi(tester);
  });

  testWidgets('on-device OCR toggle defaults off and persists opt-in',
      (tester) async {
    final app = await startUi(tester);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('settings-ocr-toggle'));
    await tester.scrollUntilVisible(
      toggle,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(toggle, findsOneWidget);
    expect(find.text('On-device OCR'), findsOneWidget);
    expect(find.textContaining('on this phone'), findsWidgets);
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(await OcrSettingsStore(app.db).load(), isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(await OcrSettingsStore(app.db).load(), isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(await OcrSettingsStore(app.db).load(), isFalse);
    await stopUi(tester);
  });
  testWidgets('export asks for confirmation before choosing a folder',
      (tester) async {
    await startUi(tester);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();

    final export = find.byKey(const ValueKey('settings-export'));
    await tester.scrollUntilVisible(
      export,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(export);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('export-confirm-dialog')), findsOneWidget);
    expect(find.text('Export decrypted files?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-confirm-dialog')), findsNothing);
    await stopUi(tester);
  });

  testWidgets('Resilient mode toggle defaults off and persists opt-in',
      (tester) async {
    final app = await startUi(tester);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('settings-resilient-toggle'));
    await tester.scrollUntilVisible(
      toggle,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(toggle, findsOneWidget);
    expect(find.text('Resilient mode'), findsOneWidget);
    expect(
        find.textContaining('second private Telegram channel'), findsWidgets);
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(await ResilientModeStore(app.db).load(), isFalse);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(await ResilientModeStore(app.db).load(), isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(await ResilientModeStore(app.db).load(), isFalse);
    await stopUi(tester);
  });

  testWidgets('dynamic color toggle defaults on, toggles, and persists',
      (tester) async {
    addTearDown(() {
      setOrbitDynamicSeed(null);
      setOrbitDarkMode(false);
    });
    final app = await startUi(tester);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-appearance-nav')));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('settings-dynamic-color-toggle'));
    expect(toggle, findsOneWidget);
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(await DynamicColorStore(app.db).load(), isTrue);

    await tester.tap(find.byKey(const ValueKey('accent-orbit-blue')));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(await DynamicColorStore(app.db).load(), isFalse);

    await tester.tap(find.byKey(const ValueKey('accent-dynamic')));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(await DynamicColorStore(app.db).load(), isTrue);
    await stopUi(tester);
  });

  testWidgets('vault status hero opens storage screen', (tester) async {
    await startUi(tester);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();

    final hero = find.byKey(const ValueKey('settings-vault-hero'));
    expect(hero, findsOneWidget);
    await tester.tap(hero);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storage-screen')), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('Open Storage button opens storage screen', (tester) async {
    await startUi(tester);
    await openSettingsTab(tester);
    await tester.pumpAndSettle();

    final button = find.byKey(const ValueKey('settings-open-storage'));
    expect(button, findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storage-screen')), findsOneWidget);
    await stopUi(tester);
  });
}
