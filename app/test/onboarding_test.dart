import 'dart:convert';
import 'dart:math';
import 'dart:ui' show SemanticsFlag;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/vault/recovery_phrase.dart';
import 'package:orbit/vault/secret_store.dart';

import 'bootstrap_harness.dart';
import 'telegram_signin_harness.dart';
import 'ui_harness.dart';

Future<void> _openRestore(WidgetTester tester) async {
  final restore = find.byKey(const ValueKey('restore-instead'));
  await tester.ensureVisible(restore);
  await tester.pumpAndSettle();
  await tester.tap(restore);
  await tester.pumpAndSettle();
  expect(
      find.byKey(const ValueKey('restore-telegram-sign-in')), findsOneWidget);
}

Future<void> _enterRestorePhrase(WidgetTester tester, String phrase) async {
  await tester.enterText(find.byKey(const ValueKey('restore-phrase')), phrase);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
}

Future<void> _submitRestore(WidgetTester tester) async {
  final submit = find.byKey(const ValueKey('restore-vault-submit'));
  await tester.ensureVisible(submit);
  await tester.pumpAndSettle();
  await tester.tap(submit);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('welcome shows the brand, promise and two clear actions',
      (tester) async {
    await pumpBootstrap(
      tester,
      store: InMemorySecretStore(),
      support: tempSupport(),
    );

    expect(find.byKey(const ValueKey('welcome-logo')), findsOneWidget);
    expect(find.text('Orbit'), findsOneWidget);
    expect(
      find.text('Save your files privately in your own Telegram account. '
          'Everything stays encrypted.'),
      findsOneWidget,
    );
    expect(find.text('No Orbit account. No Orbit server.'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);

    final primary = find.byKey(const ValueKey('telegram-sign-in'));
    expect(primary, findsOneWidget);
    final primarySize = tester.getSize(primary);
    expect(primarySize.height, greaterThanOrEqualTo(48));
    expect(primarySize.width, greaterThanOrEqualTo(472));
    expect(
      find.descendant(
        of: primary,
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
      findsOneWidget,
    );
    expect(find.text('Sign in with Telegram'), findsOneWidget);

    final restore = find.byKey(const ValueKey('restore-instead'));
    expect(restore, findsOneWidget);
    expect(tester.getSize(restore).height, greaterThanOrEqualTo(48));
    expect(tester.widget(restore), isA<TextButton>());
    expect(find.text('Restore vault'), findsOneWidget);

    expect(find.byKey(const ValueKey('create-vault')), findsNothing);
    for (final removed in const [
      'Keep on this phone only',
      'Create vault',
      'Optional. Only for Telegram backup.',
      'Encrypted on this phone',
      'Backs up to your own Telegram channel',
      'Works fully offline',
    ]) {
      expect(find.text(removed), findsNothing, reason: removed);
    }
    expect(find.textContaining('API'), findsNothing);

    await stopApp(tester);
  });

  testWidgets(
      'Telegram sign-in asks to create or restore before creating a vault',
      (tester) async {
    final support = tempSupport();
    final store = InMemorySecretStore();
    final harness = TelegramSignInHarness();
    addTearDown(harness.dispose);
    final opener = await pumpBootstrap(
      tester,
      store: store,
      support: support,
      telegramCredentialStore: harness.credentials,
      telegramAuthFactory: harness.authFactory,
      telegramTransportFactory: harness.transportFactory,
    );

    await tester.tap(find.byKey(const ValueKey('telegram-sign-in')));
    await tester.pumpAndSettle();
    await driveTelegramSignIn(tester);

    expect(
        find.byKey(const ValueKey('telegram-confirm-title')), findsOneWidget);
    expect(find.text("You're connected"), findsOneWidget);
    expect(find.text('Create new vault'), findsOneWidget);
    expect(find.text('Restore existing vault'), findsOneWidget);
    expect(find.text('Start fresh.'), findsOneWidget);
    expect(find.text('Use your 24-word recovery phrase.'), findsOneWidget);
    expect(await store.exists(), isFalse);
    expect(find.byKey(const ValueKey('category-images')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('telegram-create-vault')));
    await settleOpen(tester, opener);

    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    expect(await store.exists(), isTrue);
    expect(await harness.credentials.readBackend(), vaultBackendTelegram);
    expect(await harness.credentials.readChatId(), isNull);
    expect(find.byKey(const ValueKey('phrase-title')), findsNothing);
    expect(find.byKey(const ValueKey('saved-phrase')), findsNothing);
    expect(find.byKey(const ValueKey('confirm-word-0')), findsNothing);
    expect(find.text('Save your recovery phrase'), findsNothing);

    await stopApp(tester);

    // The saved key skips onboarding on the next launch.
    await pumpBootstrap(tester, store: store, support: support);
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    expect(find.byKey(const ValueKey('telegram-sign-in')), findsNothing);

    await stopApp(tester);
  });

  testWidgets('a failed key write stays on Telegram confirmation with an error',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = TelegramSignInHarness();
    addTearDown(harness.dispose);
    await pumpBootstrap(
      tester,
      store: _FailingSecretStore(),
      support: tempSupport(),
      telegramCredentialStore: harness.credentials,
      telegramAuthFactory: harness.authFactory,
      telegramTransportFactory: harness.transportFactory,
    );

    await tester.tap(find.byKey(const ValueKey('telegram-sign-in')));
    await tester.pumpAndSettle();
    await driveTelegramSignIn(tester);
    await tester.tap(find.byKey(const ValueKey('telegram-create-vault')));
    await tester.pumpAndSettle();

    expect(find.text('Could not create the vault. Try again.'), findsOneWidget);
    expect(find.byKey(const ValueKey('telegram-create-vault')), findsOneWidget);
    final errorNode = tester.getSemantics(
      find.byKey(const ValueKey('create-error')),
    );
    expect(errorNode.hasFlag(SemanticsFlag.isLiveRegion), isTrue);

    semantics.dispose();
    await stopApp(tester);
  });

  testWidgets('restore rejects wrong counts, unknown words and bad checksums',
      (tester) async {
    final store = InMemorySecretStore();
    await pumpBootstrap(
      tester,
      store: store,
      support: tempSupport(),
    );
    await _openRestore(tester);
    expect(find.text('Restore a vault'), findsOneWidget);

    await _enterRestorePhrase(tester, 'abandon');
    await _submitRestore(tester);
    expect(
      find.text(
          'A recovery phrase has 24 words. Check the count and try again.'),
      findsOneWidget,
    );

    await _enterRestorePhrase(
      tester,
      [...List.filled(23, 'abandon'), 'notaword'].join(' '),
    );
    await _submitRestore(tester);
    expect(
      find.text('One of those words is not in the recovery word list.'),
      findsOneWidget,
    );

    await _enterRestorePhrase(tester, List.filled(24, 'abandon').join(' '));
    await _submitRestore(tester);
    expect(
      find.text('Those words do not form a valid recovery phrase.'),
      findsOneWidget,
    );
    expect(await store.exists(), isFalse);
    expect(find.text('Restore a vault'), findsOneWidget);

    await stopApp(tester);
  });

  testWidgets(
      'restore with no local vault data says not found instead of opening empty',
      (tester) async {
    final key = generateMasterKey(random: Random(9));
    final phrase = encodePhrase(key);
    final store = InMemorySecretStore();
    final opener = await pumpBootstrap(
      tester,
      store: store,
      support: tempSupport(),
    );

    await _openRestore(tester);
    await _enterRestorePhrase(tester, phrase);
    await tester.tap(find.byKey(const ValueKey('restore-vault-submit')));
    await settleOpen(tester, opener);

    expect(
      find.byKey(const ValueKey('bootstrap-failure-title')),
      findsOneWidget,
    );
    expect(
      find.text(
        'No vault data was found on this device for this phrase. If this '
        'vault was backed up to Telegram, choose Start over, connect '
        'Telegram first, then restore.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('category-images')), findsNothing);
    expect(await store.readMasterKey(), key);

    await stopApp(tester);
  });

  testWidgets('phrase restore keeps a stored telegram backend', (tester) async {
    final key = generateMasterKey(random: Random(21));
    final phrase = encodePhrase(key);
    final telegram = InMemoryTelegramCredentialStore();
    await telegram.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      chatId: '555',
      backend: vaultBackendTelegram,
    );
    final opener = await pumpBootstrap(
      tester,
      store: InMemorySecretStore(),
      support: tempSupport(),
      telegramCredentialStore: telegram,
    );

    await _openRestore(tester);
    await _enterRestorePhrase(tester, phrase);
    await tester.tap(find.byKey(const ValueKey('restore-vault-submit')));
    await settleOpen(tester, opener);

    expect(await telegram.readBackend(), vaultBackendTelegram);
    expect(await telegram.readChatId(), '555');

    await stopApp(tester);
  });

  testWidgets('phrase restore with no credentials saves the local backend',
      (tester) async {
    final key = generateMasterKey(random: Random(22));
    final phrase = encodePhrase(key);
    final telegram = InMemoryTelegramCredentialStore();
    final opener = await pumpBootstrap(
      tester,
      store: InMemorySecretStore(),
      support: tempSupport(),
      telegramCredentialStore: telegram,
    );

    await _openRestore(tester);
    await _enterRestorePhrase(tester, phrase);
    await tester.tap(find.byKey(const ValueKey('restore-vault-submit')));
    await settleOpen(tester, opener);

    expect(await telegram.readBackend(), vaultBackendLocal);

    await stopApp(tester);
  });

  testWidgets(
      'backing out of Telegram confirmation keeps restore local and leaves '
      'backend unset', (tester) async {
    final support = tempSupport();
    final key = generateMasterKey(random: Random(37));
    final phrase = encodePhrase(key);
    final seedStore = InMemorySecretStore();
    await seedStore.writeMasterKey(key);
    await pumpBootstrap(
      tester,
      store: seedStore,
      support: support,
      telegramCredentialStore: InMemoryTelegramCredentialStore(),
    );
    await readVaultService(tester).importFile(
      null,
      'local.txt',
      utf8.encode('kept'),
    );
    await tester.pumpAndSettle();
    await stopApp(tester);
    await seedStore.deleteMasterKey();

    final harness = TelegramSignInHarness();
    addTearDown(harness.dispose);
    final opener = await pumpBootstrap(
      tester,
      store: InMemorySecretStore(),
      support: support,
      telegramCredentialStore: harness.credentials,
      telegramAuthFactory: harness.authFactory,
      telegramTransportFactory: harness.transportFactory,
    );

    await tester.tap(find.byKey(const ValueKey('telegram-sign-in')));
    await tester.pumpAndSettle();
    await driveTelegramSignIn(tester);
    expect(
      find.byKey(const ValueKey('telegram-confirm-title')),
      findsOneWidget,
    );
    expect(harness.credentials.values, isEmpty);

    await tester.tap(find.byKey(const ValueKey('telegram-confirm-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('telegram-sign-in')), findsOneWidget);
    expect(harness.credentials.values, isEmpty);
    expect(await harness.credentials.readBackend(), isNull);

    await _openRestore(tester);
    await _enterRestorePhrase(tester, phrase);
    await tester.tap(find.byKey(const ValueKey('restore-vault-submit')));
    await settleOpen(tester, opener);

    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    expect(find.text('local.txt'), findsWidgets);
    expect(await harness.credentials.readBackend(), vaultBackendLocal);
    expect(find.byKey(const ValueKey('telegram-sign-in')), findsNothing);

    await stopApp(tester);
  });

  testWidgets('creating a Telegram vault clears a stored chat id',
      (tester) async {
    final harness = TelegramSignInHarness();
    addTearDown(harness.dispose);
    await harness.credentials.saveCredentials(
      apiId: testTelegramApiId,
      apiHash: testTelegramApiHash,
      chatId: '555',
      backend: vaultBackendTelegram,
    );
    final opener = await pumpBootstrap(
      tester,
      store: InMemorySecretStore(),
      support: tempSupport(),
      telegramCredentialStore: harness.credentials,
      telegramAuthFactory: harness.authFactory,
      telegramTransportFactory: harness.transportFactory,
    );

    await tester.tap(find.byKey(const ValueKey('telegram-sign-in')));
    await tester.pumpAndSettle();
    await driveTelegramSignIn(tester);
    await tester.tap(find.byKey(const ValueKey('telegram-create-vault')));
    await settleOpen(tester, opener);

    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    expect(
      await harness.credentials.readBackend(),
      vaultBackendTelegram,
    );
    expect(await harness.credentials.readChatId(), isNull);

    await stopApp(tester);
  });

  testWidgets('the flow survives 200 percent text without overflow',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpBootstrap(
      tester,
      store: InMemorySecretStore(),
      support: tempSupport(),
    );
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final signIn = find.byKey(const ValueKey('telegram-sign-in'));
    await tester.ensureVisible(signIn);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await _openRestore(tester);
    expect(find.text('Restore a vault'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final back = find.byKey(const ValueKey('restore-back'));
    await tester.ensureVisible(back);
    await tester.pumpAndSettle();
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('telegram-sign-in')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await stopApp(tester);
  });

  testWidgets('settings reveals the recovery phrase only after an explicit tap',
      (tester) async {
    final clipboard = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final ui = await startUi(tester);
    final key = ui.session.masterKey;
    final phrase = encodePhrase(key);
    key.fillRange(0, key.length, 0);

    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-security-nav')));
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('settings-recovery-phrase'));
    expect(tile, findsOneWidget);
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(find.text('Recovery phrase'), findsWidgets);
    expect(
      find.text('Anyone with these 24 words can read your vault. Keep them '
          'private and never share them.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('show-recovery-phrase')), findsOneWidget);
    expect(find.byKey(const ValueKey('recovery-word-0')), findsNothing);
    expect(find.text(phrase), findsNothing);

    await tester.tap(find.byKey(const ValueKey('show-recovery-phrase')));
    await tester.pumpAndSettle();

    final words = phrase.split(' ');
    for (var i = 0; i < words.length; i++) {
      expect(
        tester.widget<Text>(find.byKey(ValueKey('recovery-word-$i'))).data,
        words[i],
      );
    }
    expect(find.byKey(const ValueKey('show-recovery-phrase')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('copy-recovery-phrase')));
    await tester.pumpAndSettle();
    expect(clipboard, [phrase]);

    await tester.tap(find.byKey(const ValueKey('hide-recovery-phrase')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recovery-word-0')), findsNothing);
    expect(find.byKey(const ValueKey('show-recovery-phrase')), findsOneWidget);

    await stopUi(tester);
  });
}

class _FailingSecretStore extends InMemorySecretStore {
  @override
  Future<void> writeMasterKey(List<int> key) async {
    throw const SecretStoreError('write failed');
  }
}
