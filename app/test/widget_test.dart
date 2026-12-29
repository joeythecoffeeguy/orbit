import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/main.dart';
import 'package:orbit/vault/recovery_phrase.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:path/path.dart' as p;

import 'bootstrap_harness.dart';
import 'telegram_signin_harness.dart';

Future<void> _pumpLibrary(WidgetTester tester) async {
  final store = InMemorySecretStore();
  final key = generateMasterKey(random: Random(5));
  await store.writeMasterKey(key);
  await pumpBootstrap(tester, store: store, support: tempSupport());
}

Future<void> _createFolder(WidgetTester tester, String name) async {
  await tester.tap(find.byKey(const ValueKey('library-more')));
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const ValueKey('library-menu-new-folder')),
  );
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), name);
  await tester.tap(find.text('Create'));
  await tester.pumpAndSettle();
}

Future<void> _openSettingsTab(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('library-more')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('library-menu-settings')));
  await tester.pumpAndSettle();
}

Future<void> _openLibraryTab(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('settings-back-home')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('onboarding signs in to Telegram and creates a vault',
      (tester) async {
    final store = InMemorySecretStore();
    final harness = TelegramSignInHarness();
    addTearDown(harness.dispose);

    final opener = await pumpBootstrap(
      tester,
      store: store,
      support: tempSupport(),
      telegramCredentialStore: harness.credentials,
      telegramAuthFactory: harness.authFactory,
      telegramTransportFactory: harness.transportFactory,
    );

    expect(
      find.text('Save your files privately in your own Telegram account. '
          'Everything stays encrypted.'),
      findsOneWidget,
    );
    expect(find.text('Save your recovery phrase'), findsNothing);
    expect(find.byKey(const ValueKey('phrase-word-0')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('telegram-sign-in')));
    await tester.pumpAndSettle();
    await driveTelegramSignIn(tester);
    expect(find.text("You're connected"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('telegram-create-vault')));
    await settleOpen(tester, opener);

    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    expect(await store.exists(), isTrue);
    expect(find.text('Save your recovery phrase'), findsNothing);

    await stopApp(tester);
  });

  testWidgets(
      'restore with a valid phrase and no local data stores the key and says not found',
      (tester) async {
    final store = InMemorySecretStore();
    final key = generateMasterKey(random: Random(9));
    final phrase = encodePhrase(key);

    final opener = await pumpBootstrap(
      tester,
      store: store,
      support: tempSupport(),
    );

    await tester.ensureVisible(find.byKey(const ValueKey('restore-instead')));
    await tester.tap(find.byKey(const ValueKey('restore-instead')));
    await tester.pumpAndSettle();
    expect(find.text('Restore a vault'), findsOneWidget);

    await tester.enterText(
        find.byKey(const ValueKey('restore-phrase')), phrase);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.tap(find.text('Restore vault'));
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

  testWidgets('restore rejects a phrase with a broken checksum',
      (tester) async {
    final store = InMemorySecretStore();

    await pumpBootstrap(tester, store: store, support: tempSupport());
    await tester.ensureVisible(find.byKey(const ValueKey('restore-instead')));
    await tester.tap(find.byKey(const ValueKey('restore-instead')));
    await tester.pumpAndSettle();

    final words = List.filled(24, 'abandon');
    await tester.enterText(
      find.byKey(const ValueKey('restore-phrase')),
      words.join(' '),
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.tap(find.text('Restore vault'));
    await tester.pumpAndSettle();

    expect(
      find.text('Those words do not form a valid recovery phrase.'),
      findsOneWidget,
    );
    expect(await store.exists(), isFalse);

    await stopApp(tester);
  });

  testWidgets('library shows its home sections with an unlocked session',
      (tester) async {
    await _pumpLibrary(tester);

    expect(find.text('Library'), findsNothing);
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    expect(find.byKey(const ValueKey('import-fab')), findsOneWidget);
    expect(find.text('New folder'), findsNothing);

    await stopApp(tester);
  });

  testWidgets('a fresh database rebuilds from the local metadata store',
      (tester) async {
    final support = tempSupport();
    final store = InMemorySecretStore();
    final key = generateMasterKey(random: Random(21));
    await store.writeMasterKey(key);
    final session = VaultSession.fromMasterKey(key);

    await pumpBootstrap(tester, store: store, support: support);
    await readVaultService(tester)
        .importFile(null, 'kept.txt', utf8.encode('kept'));
    await tester.pumpAndSettle();
    expect(find.text('kept.txt'), findsWidgets);
    await stopApp(tester);

    final dbFile = File(
      p.join(support.path, 'orbit', session.vaultId, 'orbit.sqlite'),
    );
    expect(dbFile.existsSync(), isTrue);
    dbFile.deleteSync();
    for (final suffix in ['-journal', '-wal', '-shm']) {
      final file = File('${dbFile.path}$suffix');
      if (file.existsSync()) file.deleteSync();
    }

    await pumpBootstrap(tester, store: store, support: support);

    expect(find.text('kept.txt'), findsWidgets);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(OrbitApp)),
      listen: false,
    );
    final secondDb = container.read(databaseProvider);
    expect(await secondDb.allNodes(), hasLength(1));

    await stopApp(tester);
  });

  testWidgets('new folder dialog creates a row', (tester) async {
    await _pumpLibrary(tester);

    await _createFolder(tester, 'Photos');

    final rows = await readVaultService(tester).childrenOf(null);
    expect(rows, hasLength(1));
    expect(find.byKey(ValueKey('row-${rows.single.id}')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(ValueKey('row-${rows.single.id}')),
        matching: find.text('Photos'),
      ),
      findsOneWidget,
    );

    await stopApp(tester);
  });

  testWidgets('delete moves a folder to Trash and restore returns it',
      (tester) async {
    await _pumpLibrary(tester);
    await _createFolder(tester, 'Archive');
    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    expect(find.text('Archive'), findsOneWidget);

    await tester.tap(find.byTooltip('More actions for Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('delete-confirm-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Archive'), findsNothing);

    await _openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-trash')));
    await tester.pumpAndSettle();
    expect(find.text('Trash'), findsOneWidget);
    expect(find.text('Archive'), findsOneWidget);

    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Trash is empty.'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await _openLibraryTab(tester);
    await tester.pumpAndSettle();
    expect(find.text('Archive'), findsOneWidget);

    await stopApp(tester);
  });

  testWidgets('a text file previews and deletes to Trash', (tester) async {
    await _pumpLibrary(tester);
    final noteId = await readVaultService(tester)
        .importFile(null, 'notes.txt', utf8.encode('hello orbit'));
    await tester.pumpAndSettle();
    expect(find.text('notes.txt'), findsWidgets);

    await tester.tap(find.byKey(ValueKey('home-recent-$noteId')));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsOneWidget);
    expect(
      tester.widget<SelectableText>(find.byType(SelectableText)).data,
      'hello orbit',
    );
    expect(find.byKey(const ValueKey('viewer-more')), findsOneWidget);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const ValueKey('viewer-delete-confirm-action')));
    await tester.pumpAndSettle();
    expect(find.text('notes.txt'), findsNothing);

    await _openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-trash')));
    await tester.pumpAndSettle();
    expect(find.text('notes.txt'), findsOneWidget);

    await stopApp(tester);
  });

  testWidgets('an image previews with its name as the semantic label',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpLibrary(tester);
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
      '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
    final pixelId =
        await readVaultService(tester).importFile(null, 'pixel.png', png);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('home-recent-$pixelId')));
    await tester.pumpAndSettle();
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.semanticLabel, 'pixel.png');
    expect(find.text('Preview not available yet'), findsNothing);

    semantics.dispose();
    await stopApp(tester);
  });
}
