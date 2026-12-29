import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/library/rewind_view.dart';
import 'package:orbit/library/search_screen.dart';
import 'package:orbit/main.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/recovery_phrase.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';

class _App {
  const _App({
    required this.db,
    required this.session,
    required this.service,
  });

  final OrbitDatabase db;
  final VaultSession session;
  final VaultService service;
}

Future<_App> _start(
  WidgetTester tester, {
  HybridClock Function()? clock,
}) async {
  tester.view.physicalSize = const Size(600, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final root = Directory.systemTemp.createTempSync('orbit-search-');
  addTearDown(() => root.deleteSync(recursive: true));
  final store = InMemorySecretStore();
  final key = generateMasterKey(random: Random(7));
  await store.writeMasterKey(key);
  final session = VaultSession.fromMasterKey(key);
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final gateway = await LocalGateway.open(root);
  final metadataGateway = LocalMetadataGateway(root);
  final overrides = <Override>[
    secretStoreProvider.overrideWithValue(store),
    databaseProvider.overrideWithValue(db),
    vaultSessionProvider.overrideWith((ref) => session),
    telegramGatewayProvider.overrideWithValue(gateway),
    metadataGatewayProvider.overrideWithValue(metadataGateway),
    appDirectoryProvider.overrideWithValue(root),
    if (clock != null) deviceClockProvider.overrideWithValue(clock),
  ];
  await tester.pumpWidget(
    ProviderScope(overrides: overrides, child: const OrbitApp()),
  );
  await tester.pumpAndSettle();
  return _App(
    db: db,
    session: session,
    service: ProviderScope.containerOf(
      tester.element(find.byType(OrbitApp)),
      listen: false,
    ).read(vaultServiceProvider),
  );
}

class _Vault {
  const _Vault({required this.db, required this.service});

  final OrbitDatabase db;
  final VaultService service;
}

Future<_Vault> _vault() async {
  final root = Directory.systemTemp.createTempSync('orbit-rewind-');
  addTearDown(() => root.deleteSync(recursive: true));
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final gateway = await LocalGateway.open(root);
  final session = VaultSession.fromMasterKey(
    List<int>.generate(32, (index) => index + 1),
  );
  var tick = 0;
  HybridClock clock() {
    tick++;
    return HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'rewind-test',
    );
  }

  return _Vault(
    db: db,
    service: VaultService(
      db: db,
      gateway: gateway,
      metadataGateway: LocalMetadataGateway(root),
      session: session,
      clockFactory: clock,
      appDirectory: root,
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const ValueKey('search-field')), text);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

Future<void> _openSearch(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('nav-search')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('search matches prefixes and case, and survives FTS input',
      (tester) async {
    final app = await _start(tester);
    await app.service.createFolder(null, 'Photos');
    await app.service.importFile(null, 'phone.txt', utf8.encode('x'));
    await app.service.importFile(null, 'report"2024.txt', utf8.encode('x'));
    await tester.pumpAndSettle();
    await _openSearch(tester);

    expect(find.text('Search your vault'), findsOneWidget);
    await _search(tester, 'pho');
    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('phone.txt'), findsOneWidget);
    expect(find.text('report"2024.txt'), findsNothing);

    await _search(tester, 'PHO');
    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('phone.txt'), findsOneWidget);

    await _search(tester, 'report"2');
    expect(find.text('report"2024.txt'), findsOneWidget);
    expect(find.text('Photos'), findsNothing);

    await _search(tester, 'foo OR');
    expect(find.text('No matches.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('search clears and a file result has no chevron', (tester) async {
    final app = await _start(tester);
    await app.service.importFile(null, 'note.txt', utf8.encode('hello'));
    await tester.pumpAndSettle();
    await _openSearch(tester);

    await _search(tester, 'note');
    expect(find.text('note.txt'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    expect(find.byKey(const ValueKey('search-clear')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('Search your vault'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('search-field')))
          .controller!
          .text,
      isEmpty,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('tapping a search result folder opens it in the library',
      (tester) async {
    final app = await _start(tester);
    final docs = await app.service.createFolder(null, 'Docs');
    await app.service.importFile(docs, 'note.txt', utf8.encode('hello'));
    await tester.pumpAndSettle();
    await _openSearch(tester);

    await _search(tester, 'doc');
    await tester.tap(find.text('Docs'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('search-field')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'Docs',
    );
    expect(find.text('note.txt'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('tapping a search result file opens the viewer', (tester) async {
    final app = await _start(tester);
    await app.service.importFile(null, 'note.txt', utf8.encode('hello'));
    await tester.pumpAndSettle();
    await _openSearch(tester);

    await _search(tester, 'note');
    await tester.tap(find.text('note.txt'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<SelectableText>(find.byType(SelectableText)).data,
      'hello',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('deleting from the library offers Undo and restores the row',
      (tester) async {
    final app = await _start(tester);
    await app.service.createFolder(null, 'Archive');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More actions for Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Move to Trash?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delete-confirm')));
    await _settle(tester);
    expect(find.text('Archive'), findsNothing);
    expect(find.text('Moved to Trash.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await _settle(tester);
    await _settle(tester);
    expect(find.text('Archive'), findsOneWidget);
    expect(await app.service.childrenOf(null), hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('deleting from the viewer offers Undo and restores the row',
      (tester) async {
    final app = await _start(tester);
    final noteId =
        await app.service.importFile(null, 'notes.txt', utf8.encode('hello'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('home-recent-$noteId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Move to Trash?'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('viewer-delete-confirm-action')),
    );
    await _settle(tester);
    expect(find.text('notes.txt'), findsNothing);
    expect(find.text('Moved to Trash.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await _settle(tester);
    await _settle(tester);
    expect(find.text('notes.txt'), findsWidgets);
    expect(await app.service.childrenOf(null), hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  test('rewind replays old names and ghosts, then restores them', () async {
    final vault = await _vault();
    final docs = await vault.service.createFolder(null, 'Docs');
    final alpha = await vault.service.createFolder(docs, 'Alpha');
    final gone = await vault.service.importFile(
      docs,
      'gone.txt',
      utf8.encode('gone'),
    );
    final bound = (await vault.service.operations()).last.clock;
    await vault.service.rename(alpha, 'Beta');
    await vault.service.delete(gone);
    await vault.service.rename(docs, 'Docs 2');

    final ops = await vault.service.operations();
    final now = HybridClock(
      physicalMillis: ops.last.clock.physicalMillis + 1000,
      counter: 0,
      deviceId: '~',
    );

    final view = rewindView(
      ops: ops,
      folderId: docs,
      bound: bound,
      current: await _current(vault.db),
      now: now,
    );
    expect(view.folderName, 'Docs');
    expect(view.folderRestoreName, 'Docs');
    final alphaRow = view.entries.singleWhere((row) => row.node.id == alpha);
    expect(alphaRow.node.name, 'Alpha');
    expect(alphaRow.goneNow, isFalse);
    expect(alphaRow.restoreName, 'Alpha');
    final goneRow = view.entries.singleWhere((row) => row.node.id == gone);
    expect(goneRow.goneNow, isTrue);
    expect(goneRow.restoreName, isNull);

    await vault.service.restoreNode(gone);
    expect(
      (await vault.service.childrenOf(docs)).map((row) => row.id),
      contains(gone),
    );
    final restored = rewindView(
      ops: ops,
      folderId: docs,
      bound: bound,
      current: await _current(vault.db),
      now: now,
    );
    expect(
      restored.entries.singleWhere((row) => row.node.id == gone).goneNow,
      isFalse,
    );

    final before = (await vault.service.operations()).length;
    await vault.service.rename(docs, 'Docs');
    final after = await vault.service.operations();
    expect(after.length, before + 1);
    expect(
      after
          .where((op) => op.nodeId == docs && op.kind == OpKind.rename)
          .last
          .name,
      'Docs',
    );
    expect((await _current(vault.db))[docs]!.name, 'Docs');
  });

  testWidgets('rewind restores a ghost and an old name', (tester) async {
    final base = DateTime.now().millisecondsSinceEpoch - 120000;
    var tick = 0;
    HybridClock clock() {
      tick++;
      return HybridClock(
        physicalMillis: base + tick * 10000,
        counter: 0,
        deviceId: 'rewind-widget',
      );
    }

    final app = await _start(tester, clock: clock);
    final docs = await app.service.createFolder(null, 'Docs');
    final alpha = await app.service.createFolder(docs, 'Alpha');
    final gone = await app.service.importFile(
      docs,
      'gone.txt',
      utf8.encode('gone'),
    );
    await app.service.rename(alpha, 'Beta');
    await app.service.delete(gone);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Docs'));
    await tester.pumpAndSettle();
    final before = (await app.service.operations()).length;

    await tester.tap(find.byKey(const ValueKey('library-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-menu-rewind')));
    await tester.pumpAndSettle();
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('gone.txt'), findsOneWidget);
    expect(find.text('Deleted'), findsOneWidget);

    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(0.2);
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
    await tester.tap(find.text('Restore name'));
    await tester.pumpAndSettle();
    expect(
      (await _current(app.db))[alpha]!.name,
      'Alpha',
    );

    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(
      (await app.service.childrenOf(docs)).map((row) => row.id),
      contains(gone),
    );
    expect((await app.service.operations()).length, before + 2);
    expect(find.text('Deleted'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('search persists recent queries and clears them', (tester) async {
    final app = await _start(tester);
    await app.service.importFile(null, 'notes.txt', utf8.encode('hello'));
    await tester.pumpAndSettle();
    await _openSearch(tester);

    await _search(tester, 'notes');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('You might be looking for'), findsOneWidget);
    expect(find.text('notes'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await _openSearch(tester);
    expect(find.text('notes'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('search-recent-clear')));
    await tester.pumpAndSettle();
    expect(find.text('notes'), findsNothing);
    expect(await app.db.recentSearches(), isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('search scopes to a folder, filters types, and shows paths',
      (tester) async {
    final app = await _start(tester);
    final docs = await app.service.createFolder(null, 'Docs');
    final report = await app.service.importFile(
      docs,
      'report.txt',
      utf8.encode('data'),
    );
    final rootReport = await app.service.importFile(
      null,
      'report.txt',
      utf8.encode('root'),
    );
    final photo = await app.service.importFile(
      docs,
      'photo.png',
      utf8.encode('png'),
    );
    await tester.pumpAndSettle();

    Navigator.of(tester.element(find.byType(Scaffold).first)).push(
      MaterialPageRoute<void>(
        builder: (_) => SearchScreen(scopeFolderId: docs, scopeName: 'Docs'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('search-scope-vault')), findsNothing);
    expect(find.byKey(const ValueKey('search-scope-folder')), findsOneWidget);

    await _search(tester, 'report');
    expect(find.byKey(ValueKey('search-result-$report')), findsOneWidget);
    expect(find.byKey(ValueKey('search-result-$rootReport')), findsOneWidget);
    expect(find.text('2 results'), findsOneWidget);
    expect(find.text('Vault / Docs'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('search-scope-folder')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('search-result-$report')), findsOneWidget);
    expect(find.byKey(ValueKey('search-result-$rootReport')), findsNothing);
    expect(find.text('1 result'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('search-scope-folder')));
    await tester.pumpAndSettle();
    await _search(tester, 'photo');
    expect(find.byKey(ValueKey('search-result-$photo')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('search-filter-images')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('search-result-$photo')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('search-filter-documents')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('search-result-$photo')), findsNothing);
    expect(find.text('No matches.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('search filters by date and size', (tester) async {
    final baseNow = DateTime.now().millisecondsSinceEpoch;
    var nowMillis = baseNow - const Duration(days: 10).inMilliseconds;
    var tick = 0;
    HybridClock clock() {
      tick++;
      return HybridClock(
        physicalMillis: nowMillis,
        counter: tick,
        deviceId: 'filter-clock',
      );
    }

    final app = await _start(tester, clock: clock);
    final oldFile = await app.service.importFile(
      null,
      'alpha-old.txt',
      utf8.encode('old'),
    );
    nowMillis = baseNow;
    final newFile = await app.service.importFile(
      null,
      'alpha-new.txt',
      utf8.encode('new'),
    );
    final bigFile = await app.service.importFile(
      null,
      'alpha-big.bin',
      List<int>.filled(1024 * 1024 + 1, 1),
    );
    await tester.pumpAndSettle();
    await _openSearch(tester);

    await _search(tester, 'alpha');
    expect(find.byKey(ValueKey('search-result-$oldFile')), findsOneWidget);
    expect(find.byKey(ValueKey('search-result-$newFile')), findsOneWidget);
    expect(find.byKey(ValueKey('search-result-$bigFile')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('search-date-today')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('search-result-$oldFile')), findsNothing);
    expect(find.byKey(ValueKey('search-result-$newFile')), findsOneWidget);
    expect(find.byKey(ValueKey('search-result-$bigFile')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('search-size-large')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('search-result-$newFile')), findsNothing);
    expect(find.byKey(ValueKey('search-result-$bigFile')), findsOneWidget);
    expect(find.text('1 result'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('search-size-any')));
    await tester.tap(find.byKey(const ValueKey('search-date-any')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('search-result-$oldFile')), findsOneWidget);
    expect(find.byKey(ValueKey('search-result-$newFile')), findsOneWidget);
    expect(find.byKey(ValueKey('search-result-$bigFile')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('search actions rename, favorite, hide, and batch delete',
      (tester) async {
    final app = await _start(tester);
    final note = await app.service.importFile(
      null,
      'note.txt',
      utf8.encode('hello'),
    );
    final other = await app.service.importFile(
      null,
      'note2.txt',
      utf8.encode('world'),
    );
    await tester.pumpAndSettle();
    await _openSearch(tester);
    await _search(tester, 'note');
    expect(find.byKey(ValueKey('search-result-$note')), findsOneWidget);
    expect(find.byKey(ValueKey('search-result-$other')), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('search-menu-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-action-details')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('node-details-sheet')), findsOneWidget);
    Navigator.of(
      tester.element(find.byKey(const ValueKey('node-details-sheet'))),
    ).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('search-menu-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-action-rename')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('rename-field')),
      'note-renamed.txt',
    );
    await tester.tap(find.byKey(const ValueKey('rename-save')));
    await _settle(tester);
    await _settle(tester);
    expect(find.text('note-renamed.txt'), findsOneWidget);
    expect((await app.db.nodeById(note))?.name, 'note-renamed.txt');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('search-menu-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-action-favorite')));
    await _settle(tester);
    expect(find.text('Added to favorites.'), findsOneWidget);
    expect(await app.db.isFavorite(note), isTrue);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.longPress(
      find.byKey(ValueKey('search-result-$other')),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.byKey(const ValueKey('selection-bar')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('selection-select-all')));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('search-batch-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Move to Trash?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delete-confirm')));
    await _settle(tester);
    await _settle(tester);
    expect(find.text('Moved 2 items to Trash.'), findsOneWidget);
    expect(find.byKey(ValueKey('search-result-$note')), findsNothing);
    expect(find.byKey(ValueKey('search-result-$other')), findsNothing);

    await tester.tap(find.text('Undo'));
    await _settle(tester);
    await _settle(tester);
    expect(find.byKey(ValueKey('search-result-$note')), findsOneWidget);
    expect(find.byKey(ValueKey('search-result-$other')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('search-menu-$other')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-action-hide')));
    await _settle(tester);
    expect(find.byKey(ValueKey('search-result-$other')), findsNothing);
    expect(find.byKey(ValueKey('search-result-$note')), findsOneWidget);
    expect(await app.db.isHidden(other), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('folder-scoped search displays This folder switch label',
      (tester) async {
    final app = await _start(tester);
    final folder = await app.service.createFolder(null, 'Trips');
    await app.service.importFile(folder, 'plan.txt', utf8.encode('hello'));
    await tester.pumpAndSettle();

    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SearchScreen(
          scopeFolderId: folder,
          scopeName: 'Trips',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('search-scope-folder')), findsOneWidget);
    expect(find.text('This folder'), findsOneWidget);
    expect(find.text('Search by name only'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

Future<Map<String, OrbitNode>> _current(OrbitDatabase db) async => {
      for (final node in await db.allNodes()) node.id: node,
    };
