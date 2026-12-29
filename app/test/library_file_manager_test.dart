import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/file_kinds.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/library/library_view_store.dart';
import 'package:orbit/main.dart';
import 'package:orbit/sharing/share_service.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/recovery_phrase.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:orbit/viewer/viewer_screen.dart';
import 'package:path/path.dart' as p;

const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

class _TestApp {
  _TestApp({
    required this.root,
    required this.store,
    required this.masterKey,
    required this.session,
    required this.db,
    required this.gateway,
    required this.metadata,
    required this.service,
  });

  final Directory root;
  final InMemorySecretStore store;
  final List<int> masterKey;
  final VaultSession session;
  final OrbitDatabase db;
  final LocalGateway gateway;
  final LocalMetadataGateway metadata;
  final VaultService service;
}

Future<_TestApp> _pumpApp(
  WidgetTester tester, {
  _TestApp? previous,
  double width = 600,
  double height = 1600,
  double textScale = 1.0,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (textScale != 1.0) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  final root =
      previous?.root ?? Directory.systemTemp.createTempSync('orbit-fm-ui-');
  final store = previous?.store ?? InMemorySecretStore();
  final masterKey =
      previous?.masterKey ?? generateMasterKey(random: Random(11));
  if (previous == null) await store.writeMasterKey(masterKey);
  final session = previous?.session ?? VaultSession.fromMasterKey(masterKey);
  final db = previous?.db ?? OrbitDatabase.memory();
  final gateway = previous?.gateway ?? await LocalGateway.open(root);
  final metadata = previous?.metadata ?? LocalMetadataGateway(root);
  if (previous == null) {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      if (root.existsSync()) root.deleteSync(recursive: true);
      db.close();
    });
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        secretStoreProvider.overrideWithValue(store),
        databaseProvider.overrideWithValue(db),
        vaultSessionProvider.overrideWith((ref) => session),
        telegramGatewayProvider.overrideWithValue(gateway),
        metadataGatewayProvider.overrideWithValue(metadata),
        appDirectoryProvider.overrideWithValue(root),
        ...overrides,
      ],
      child: const OrbitApp(),
    ),
  );
  await tester.pumpAndSettle();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OrbitApp)),
    listen: false,
  );
  return _TestApp(
    root: root,
    store: store,
    masterKey: masterKey,
    session: session,
    db: db,
    gateway: gateway,
    metadata: metadata,
    service: container.read(vaultServiceProvider),
  );
}

Future<void> _stop(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _restart(
  WidgetTester tester,
  _TestApp app, {
  double width = 600,
  double height = 1600,
}) async {
  await _stop(tester);
  await _pumpApp(tester, previous: app, width: width, height: height);
}

Future<void> _waitFor(
  WidgetTester tester,
  bool Function() condition,
) async {
  for (var i = 0; i < 100; i++) {
    if (condition()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('library navigation, sort, filter and view persist',
      (tester) async {
    var app = await _pumpApp(tester, width: 1280, height: 800);
    final docs = await app.service.createFolder(null, 'Docs');
    final nested = await app.service.createFolder(docs, 'Nested');
    final fileB = await app.service.importFile(
      docs,
      'b.txt',
      utf8.encode('b'),
    );
    final fileA = await app.service.importFile(
      docs,
      'a.png',
      base64Decode(_png),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('library-sidebar')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    expect(find.byKey(const ValueKey('library-sort-button')), findsNothing);
    expect(find.byKey(const ValueKey('library-filter-button')), findsNothing);
    expect(find.byKey(const ValueKey('library-view-toggle')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    final docsRow = find.byKey(ValueKey('row-$docs'));
    await tester.ensureVisible(docsRow);
    await tester.pumpAndSettle();
    await tester.tap(docsRow);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'Docs',
    );
    expect(find.byKey(const ValueKey('crumb-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('crumb-1')), findsOneWidget);
    expect(find.byKey(ValueKey('row-$nested')), findsOneWidget);

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'Docs',
    );

    await tester.tap(find.byKey(const ValueKey('library-sort-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-sort-name')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-sort-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-sort-descending')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ValueKey('row-$fileB')));
    await tester.pumpAndSettle();
    final yB = tester.getTopLeft(find.byKey(ValueKey('row-$fileB'))).dy;
    final yA = tester.getTopLeft(find.byKey(ValueKey('row-$fileA'))).dy;
    expect(yB, lessThan(yA));

    await tester.tap(find.byKey(const ValueKey('library-sort-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-sort-folders-first')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('library-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-filter-images')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('row-$fileA')), findsOneWidget);
    expect(find.byKey(ValueKey('row-$fileB')), findsNothing);
    expect(find.byKey(ValueKey('row-$nested')), findsOneWidget);

    var loaded = await LibraryViewStore(app.db).load();
    expect(loaded.sortField, LibrarySortField.name);
    expect(loaded.ascending, isFalse);
    expect(loaded.foldersFirst, isFalse);
    expect(loaded.typeFilter, FileFilter.images);

    await tester.tap(find.byKey(const ValueKey('library-view-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('grid-$fileA')), findsOneWidget);
    loaded = await LibraryViewStore(app.db).load();
    expect(loaded.grid, isTrue);

    await tester.tap(find.byKey(const ValueKey('library-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-filter-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('grid-$fileA')), findsOneWidget);
    expect(find.byKey(ValueKey('grid-$fileB')), findsOneWidget);
    expect(find.byKey(ValueKey('grid-$nested')), findsOneWidget);
    loaded = await LibraryViewStore(app.db).load();
    expect(loaded.folderId, docs);
    expect(loaded.grid, isTrue);

    await _restart(tester, app, width: 1280, height: 800);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'Docs',
    );
    expect(find.byKey(ValueKey('grid-$fileA')), findsOneWidget);
    expect(find.byKey(ValueKey('grid-$fileB')), findsOneWidget);
    expect(find.byKey(ValueKey('grid-$nested')), findsOneWidget);
    expect(find.byKey(const ValueKey('crumb-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('library-sidebar')), findsOneWidget);
    await _stop(tester);
  });

  testWidgets('library restores parent scroll offset after folder navigation',
      (tester) async {
    final app = await _pumpApp(tester, width: 1280, height: 800);
    final folder = await app.service.createFolder(null, 'Folder');
    for (var i = 0; i < 25; i++) {
      await app.service.createFolder(null, 'f$i');
    }
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    final folderRow = find.byKey(ValueKey('row-$folder'));
    await tester.scrollUntilVisible(
      folderRow,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(folderRow);
    await tester.pumpAndSettle();
    await tester.tap(folderRow);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    final mainScroll = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
    await tester.pumpAndSettle();
    final before = tester.state<ScrollableState>(mainScroll).position.pixels;
    expect(before, greaterThan(100));

    await tester.tap(find.byKey(ValueKey('sidebar-recent-$folder')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'Folder',
    );

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    final after = tester.state<ScrollableState>(mainScroll).position.pixels;
    expect(after, closeTo(before, 4));
    await _stop(tester);
  });

  testWidgets(
      'selection mode supports batch rename, delete undo, move and copy',
      (tester) async {
    final app = await _pumpApp(tester, width: 700, height: 1600);
    final source = await app.service.createFolder(null, 'Source');
    final dest = await app.service.createFolder(null, 'Dest');
    final a = await app.service.importFile(source, 'a.txt', utf8.encode('a'));
    final b = await app.service.importFile(source, 'b.txt', utf8.encode('b'));
    final c = await app.service.importFile(source, 'c.txt', utf8.encode('c'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$source')));
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(ValueKey('row-$a')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      '1 selected',
    );
    expect(find.byKey(const ValueKey('selection-select-all')), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('row-$b')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$c')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      '3 selected',
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'Source',
    );

    await tester.longPress(find.byKey(ValueKey('row-$a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$b')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$c')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('selection-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-rename')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('batch-rename-prefix')),
      'doc-',
    );
    await tester.enterText(
      find.byKey(const ValueKey('batch-rename-suffix')),
      '-v',
    );
    await tester.enterText(
      find.byKey(const ValueKey('batch-rename-start')),
      '5',
    );
    await tester.tap(find.byKey(const ValueKey('batch-rename-save')));
    await tester.pumpAndSettle();
    final names =
        (await app.service.childrenOf(source)).map((row) => row.name).toSet();
    expect(names, {'doc-5-v.txt', 'doc-6-v.txt', 'doc-7-v.txt'});
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing);

    await tester.longPress(find.byKey(ValueKey('row-$b')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$c')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-delete')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('delete-confirm-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('row-$b')), findsNothing);
    expect(find.byKey(ValueKey('row-$c')), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('row-$b')), findsOneWidget);
    expect(find.byKey(ValueKey('row-$c')), findsOneWidget);

    await tester.longPress(find.byKey(ValueKey('row-$a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$b')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-move')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('move-copy-picker')), findsOneWidget);
    expect(find.byKey(ValueKey('picker-folder-$dest')), findsOneWidget);
    expect(find.text('Move here'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('picker-folder-$dest')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('picker-crumb-1')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('picker-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('move-copy-picker')), findsNothing);
    expect(find.textContaining('Moved 2 items to Dest'), findsOneWidget);
    expect(find.byKey(ValueKey('row-$a')), findsNothing);
    expect(find.byKey(ValueKey('row-$b')), findsNothing);
    expect(find.byKey(ValueKey('row-$c')), findsOneWidget);
    expect(
      (await app.service.childrenOf(source)).map((row) => row.id).toSet(),
      {c},
    );
    expect(
      (await app.service.childrenOf(dest)).map((row) => row.id).toSet(),
      {a, b},
    );
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing);

    await tester.longPress(find.byKey(ValueKey('row-$c')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-copy')));
    await tester.pumpAndSettle();
    expect(find.text('Copy here'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('picker-folder-$dest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-confirm')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Copied 1 item to Dest'), findsOneWidget);
    final destChildren = await app.service.childrenOf(dest);
    expect(destChildren, hasLength(3));
    expect(
      destChildren.where((row) => row.name == 'doc-7-v.txt'),
      hasLength(1),
    );
    expect(
      (await app.service.childrenOf(source)).map((row) => row.id).toSet(),
      {c},
    );
    expect(find.byKey(ValueKey('row-$c')), findsOneWidget);
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$dest')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'Dest',
    );
    final movedA =
        (await app.service.childrenOf(dest)).firstWhere((row) => row.id == a);
    await tester.longPress(find.byKey(ValueKey('row-${movedA.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'Dest',
    );
    await _stop(tester);
  });

  testWidgets('move picker excludes folder subtrees and creates folders',
      (tester) async {
    final app = await _pumpApp(tester, width: 600, height: 1000);
    final parent = await app.service.createFolder(null, 'Parent');
    final child = await app.service.createFolder(parent, 'Child');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    final parentRow = find.byKey(ValueKey('row-$parent'));
    await tester.scrollUntilVisible(
      parentRow,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.longPress(parentRow);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-move')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('move-copy-picker')), findsOneWidget);
    expect(find.byKey(ValueKey('picker-folder-$parent')), findsNothing);
    expect(find.byKey(ValueKey('picker-folder-$child')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('picker-new-folder')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Box');
    await tester.tap(find.byKey(const ValueKey('new-folder-create')));
    await tester.pumpAndSettle();
    final box = (await app.service.childrenOf(null))
        .singleWhere((row) => row.name == 'Box');
    expect(find.byKey(ValueKey('picker-folder-${box.id}')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('picker-folder-${box.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-confirm')));
    await tester.pumpAndSettle();
    final moved = await app.service.childrenOf(box.id);
    expect(moved.map((row) => row.id), [parent]);
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing);
    await _stop(tester);
  });

  testWidgets('favorites, hidden items, compress and archive actions work',
      (tester) async {
    final app = await _pumpApp(tester, width: 600, height: 1600);
    final box = await app.service.createFolder(null, 'Box');
    final a = await app.service.importFile(box, 'a.txt', utf8.encode('a'));
    final b = await app.service.importFile(box, 'b.txt', utf8.encode('b'));
    await app.service.importFile(box, 'pic.png', base64Decode(_png));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$box')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('menu-$a')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('file-action-sheet')), findsOneWidget);
    expect(find.byKey(ValueKey('action-open-with-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('action-share-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('action-favorite-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('action-hide-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('action-history-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('menu-rename-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('menu-save-copy-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('menu-details-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('menu-delete-$a')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('action-favorite-$a')));
    await tester.pumpAndSettle();
    expect(await app.db.isFavorite(a), isTrue);
    expect(find.byKey(const ValueKey('favorites-row')), findsNothing);
    expect(find.byKey(ValueKey('favorite-item-$a')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('library-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-menu-favorites')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('favorites-screen')), findsOneWidget);
    expect(find.byKey(ValueKey('favorite-item-$a')), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('menu-$b')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('action-hide-$b')));
    await tester.pumpAndSettle();
    expect(await app.db.isHidden(b), isTrue);
    expect(find.byKey(ValueKey('row-$b')), findsNothing);
    expect(find.byKey(const ValueKey('favorites-row')), findsNothing);
    expect(find.byKey(ValueKey('favorite-item-$a')), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('category-documents')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-documents')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('category-item-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('category-item-$b')), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('library-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-menu-hidden')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('hidden-items-screen')), findsOneWidget);
    expect(find.byKey(ValueKey('hidden-item-$b')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('unhide-$b')));
    await tester.pumpAndSettle();
    expect(await app.db.isHidden(b), isFalse);
    expect(find.byKey(ValueKey('hidden-item-$b')), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('row-$box')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('row-$box')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('row-$b')), findsOneWidget);

    await tester.longPress(find.byKey(ValueKey('row-$a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$b')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-compress')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing);
    final children = await app.service.childrenOf(box);
    final zip = children.singleWhere((row) => row.name == 'archive.zip');
    expect(find.byKey(ValueKey('row-${zip.id}')), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('menu-${zip.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('action-archive-${zip.id}')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('action-archive-${zip.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('archive-screen')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('archive-back')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('menu-$a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('menu-details-$a')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('details-sheet')), findsOneWidget);
    expect(find.text('Created'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Modified'), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('menu-$a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('action-history-$a')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('history-screen')), findsOneWidget);
    expect(find.textContaining('Version added'), findsWidgets);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await _stop(tester);
  });

  testWidgets('favorites page orders favorites and opens a folder',
      (tester) async {
    final app = await _pumpApp(tester, width: 600, height: 1200);
    final alpha = await app.service.createFolder(null, 'alpha');
    final zeta = await app.service.createFolder(null, 'Zeta');
    final fileA = await app.service.importFile(
      null,
      'a.txt',
      utf8.encode('a'),
    );
    final fileB = await app.service.importFile(
      null,
      'B.txt',
      utf8.encode('b'),
    );
    await app.db.addFavorite(alpha);
    await app.db.addFavorite(zeta);
    await app.db.addFavorite(fileA);
    await app.db.addFavorite(fileB);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('favorites-row')), findsNothing);
    expect(find.byKey(ValueKey('favorite-item-$alpha')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('library-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-menu-favorites')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('favorites-screen')), findsOneWidget);
    final alphaTile = find.byKey(ValueKey('favorite-item-$alpha'));
    final zetaTile = find.byKey(ValueKey('favorite-item-$zeta'));
    final fileATile = find.byKey(ValueKey('favorite-item-$fileA'));
    final fileBTile = find.byKey(ValueKey('favorite-item-$fileB'));
    expect(alphaTile, findsOneWidget);
    expect(zetaTile, findsOneWidget);
    expect(fileATile, findsOneWidget);
    expect(fileBTile, findsOneWidget);
    expect(
      tester.getTopLeft(alphaTile).dy,
      lessThan(tester.getTopLeft(zetaTile).dy),
    );
    expect(
      tester.getTopLeft(zetaTile).dy,
      lessThan(tester.getTopLeft(fileATile).dy),
    );
    expect(
      tester.getTopLeft(fileATile).dy,
      lessThan(tester.getTopLeft(fileBTile).dy),
    );
    expect(
      find.descendant(of: alphaTile, matching: find.text('Folder')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: fileATile, matching: find.text('File')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: fileATile,
        matching: find.byTooltip('Remove from favorites'),
      ),
      findsOneWidget,
    );

    await tester.tap(alphaTile);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('favorites-screen')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'alpha',
    );
    expect(find.byKey(const ValueKey('crumb-1')), findsOneWidget);
    await _stop(tester);
  });

  testWidgets('share and open with guard plaintext and clean temp folder',
      (tester) async {
    const channel = MethodChannel('orbit/share_out');
    final calls = <MethodCall>[];
    var allow = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'shareFiles' || call.method == 'openFile') {
        return allow;
      }
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final app = await _pumpApp(tester, width: 600, height: 1200);
    final notesFolder = await app.service.createFolder(null, 'Notes');
    final note = await app.service.importFile(
      notesFolder,
      'note.txt',
      utf8.encode('hello'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$notesFolder')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('menu-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('action-share-$note')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('outbound-dialog')), findsOneWidget);
    expect(calls, isEmpty);
    await tester.tap(find.byKey(const ValueKey('outbound-cancel')));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);

    await tester.tap(find.byKey(ValueKey('menu-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('action-share-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('outbound-confirm')));
    await tester.pump();
    await _waitFor(
      tester,
      () => calls.any((call) => call.method == 'shareFiles'),
    );
    await tester.pumpAndSettle();
    expect(calls.map((call) => call.method), contains('cleanupShared'));
    expect(calls.map((call) => call.method), contains('shareFiles'));
    final shareCall = calls.singleWhere((call) => call.method == 'shareFiles');
    final args = shareCall.arguments as Map;
    final paths = (args['paths'] as List).cast<String>();
    expect(paths, hasLength(1));
    expect(p.basename(paths.single), 'note.txt');
    expect(
      p.dirname(paths.single),
      p.join(app.root.path, shareTempDirectoryName),
    );
    expect(File(paths.single).readAsStringSync(), 'hello');

    calls.clear();
    await tester.tap(find.byKey(ValueKey('menu-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('action-open-with-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('outbound-confirm')));
    await tester.pump();
    await _waitFor(
      tester,
      () => calls.any((call) => call.method == 'openFile'),
    );
    await tester.pumpAndSettle();
    expect(calls.map((call) => call.method), contains('openFile'));
    expect(calls.map((call) => call.method), isNot(contains('shareFiles')));

    await tester.tap(find.byKey(ValueKey('menu-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('menu-rename-$note')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('rename-field')),
      'renamed.txt',
    );
    await tester.tap(find.byKey(const ValueKey('rename-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('menu-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('action-history-$note')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Renamed to renamed.txt'), findsWidgets);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    allow = false;
    await tester.tap(find.byKey(ValueKey('menu-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('action-share-$note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('outbound-confirm')));
    await tester.pump();
    await _waitFor(
      tester,
      () => find
          .text('Sharing is not available right now.')
          .evaluate()
          .isNotEmpty,
    );
    expect(find.text('Sharing is not available right now.'), findsOneWidget);
    await _stop(tester);
  });

  testWidgets('drag handle moves a file onto a folder', (tester) async {
    final app = await _pumpApp(tester, width: 700, height: 1000);
    final outer = await app.service.createFolder(null, 'Outer');
    final dest = await app.service.createFolder(outer, 'Dest');
    final file = await app.service.importFile(
      outer,
      'move.txt',
      utf8.encode('move'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$outer')));
    await tester.pumpAndSettle();

    final handle = find.byKey(ValueKey('drag-$file'));
    final target = find.byKey(ValueKey('row-$dest'));
    await tester.scrollUntilVisible(
      handle,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    final start = tester.getCenter(handle);
    final end = tester.getCenter(target);
    final gesture = await tester.startGesture(start);
    await tester.pump();
    await gesture.moveTo(Offset.lerp(start, end, 0.5)!);
    await tester.pump();
    await gesture.moveTo(end);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final moved = await app.service.childrenOf(dest);
    expect(moved.map((row) => row.id), [file]);
    expect(find.byKey(ValueKey('row-$file')), findsNothing);
    await _stop(tester);
  });

  testWidgets('category pages support action sheet and batch selection',
      (tester) async {
    final app = await _pumpApp(tester, width: 390, height: 900);
    final photo1 = await app.service.importFile(
      null,
      'one.png',
      base64Decode(_png),
    );
    final photo2 = await app.service.importFile(
      null,
      'two.png',
      base64Decode(_png),
    );
    final doc1 = await app.service.importFile(
      null,
      'one.txt',
      utf8.encode('one'),
    );
    final doc2 = await app.service.importFile(
      null,
      'two.txt',
      utf8.encode('two'),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('category-images')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('category-view-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('menu-$photo1')), findsOneWidget);
    expect(find.byKey(ValueKey('menu-$photo2')), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('menu-$photo1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('file-action-sheet')), findsOneWidget);
    expect(find.byKey(ValueKey('action-share-$photo1')), findsOneWidget);
    expect(find.byKey(ValueKey('action-open-with-$photo1')), findsOneWidget);
    expect(find.byKey(ValueKey('menu-save-copy-$photo1')), findsOneWidget);
    expect(find.byKey(ValueKey('menu-rename-$photo1')), findsOneWidget);
    expect(find.byKey(ValueKey('menu-details-$photo1')), findsOneWidget);
    expect(find.byKey(ValueKey('menu-delete-$photo1')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('action-favorite-$photo1')));
    await tester.pumpAndSettle();
    expect(await app.db.isFavorite(photo1), isTrue);

    await tester.tap(find.byKey(ValueKey('menu-$photo1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('action-hide-$photo1')));
    await tester.pumpAndSettle();
    expect(await app.db.isHidden(photo1), isTrue);
    expect(find.byKey(ValueKey('category-item-$photo1')), findsNothing);
    await app.db.setHidden(photo1, false);
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('category-item-$photo1')), findsOneWidget);

    await tester.longPress(find.byKey(ValueKey('category-item-$photo1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing);

    await tester.longPress(find.byKey(ValueKey('category-item-$photo2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('category-title'))).data,
      '1 selected',
    );
    await tester.tap(find.byKey(ValueKey('category-item-$photo1')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('category-title'))).data,
      '2 selected',
    );
    await tester.tap(find.byKey(const ValueKey('selection-delete')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('delete-confirm-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-empty')), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('category-item-$photo1')), findsOneWidget);
    expect(find.byKey(ValueKey('category-item-$photo2')), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('category-documents')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-documents')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(ValueKey('category-item-$doc1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('category-item-$doc2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-compress')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing);
    final zip = (await app.service.childrenOf(null))
        .singleWhere((row) => row.name == 'archive.zip');
    expect(zip.name, 'archive.zip');
    await _stop(tester);
  });

  testWidgets('library and category survive 200 percent text', (tester) async {
    final app = await _pumpApp(
      tester,
      width: 360,
      height: 800,
      textScale: 2.0,
    );
    final folder = await app.service.createFolder(null, 'A long folder name');
    await app.service.importFile(
      folder,
      'a very long document name that ellipsizes.txt',
      utf8.encode('hello'),
    );
    final otherImage = await app.service.importFile(
      null,
      'another long image name that ellipsizes.png',
      base64Decode(_png),
    );
    await app.db.addFavorite(folder);
    await app.db.addFavorite(otherImage);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('favorites-row')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('library-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-menu-favorites')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('favorites-screen')), findsOneWidget);
    expect(find.byKey(ValueKey('favorite-item-$folder')), findsOneWidget);
    expect(find.byKey(ValueKey('favorite-item-$otherImage')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    final mainScroll = find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('collection-folders')),
      200,
      scrollable: mainScroll,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(ValueKey('row-$folder')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('selection-close')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('category-images')),
      200,
      scrollable: mainScroll,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-images')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _stop(tester);
  });

  testWidgets('wide sidebar opens favorites, hidden items, storage and tags',
      (tester) async {
    final app = await _pumpApp(tester, width: 1280, height: 900);
    final note = await app.service.importFile(
      null,
      'note.txt',
      utf8.encode('hello'),
    );
    await app.db.addFavorite(note);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('library-sidebar')), findsOneWidget);
    expect(find.byKey(ValueKey('sidebar-favorite-$note')), findsNothing);
    expect(find.byKey(ValueKey('favorite-item-$note')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('sidebar-favorites')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('favorites-screen')), findsOneWidget);
    expect(find.byKey(ValueKey('favorite-item-$note')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('favorite-remove-$note')));
    await tester.pumpAndSettle();
    expect(await app.db.isFavorite(note), isFalse);
    expect(find.byKey(ValueKey('favorite-item-$note')), findsNothing);
    expect(find.text('Removed from favorites.'), findsOneWidget);
    expect(find.text('No favorites yet'), findsOneWidget);
    expect(
      find.text('Star files and folders to find them here.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('favorites-screen')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('sidebar-hidden')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('hidden-items-screen')), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('sidebar-storage')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storage-screen')), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('sidebar-tags')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tags-screen')), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    await _stop(tester);
  });

  testWidgets('folder grid tile avoids overflow on narrow phone',
      (tester) async {
    final app = await _pumpApp(tester, width: 360, height: 800);
    final folder = await app.service.createFolder(null, 'bbb');
    final file = await app.service.importFile(
      folder,
      'coral-dawn.jpg',
      base64Decode(_png),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('row-$folder')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-view-toggle')));
    await tester.pumpAndSettle();

    expect(find.byKey(ValueKey('grid-$file')), findsOneWidget);
    expect(find.text('coral-dawn.jpg'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _stop(tester);
  });

  testWidgets('archive page opens files in viewer and folders in library',
      (tester) async {
    final app = await _pumpApp(tester, width: 412, height: 915);
    final folder = await app.service.createFolder(null, 'Archived Box');
    final file = await app.service.importFile(
      null,
      'secret-note.txt',
      utf8.encode('hello'),
    );
    await app.db.setHidden(file, true);
    await app.db.setHidden(folder, true);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('library-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-menu-hidden')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('hidden-items-screen')), findsOneWidget);
    expect(find.text('Archive'), findsOneWidget);
    expect(find.byKey(ValueKey('hidden-item-$file')), findsOneWidget);
    expect(find.byKey(ValueKey('hidden-item-$folder')), findsOneWidget);
    expect(find.text('Unarchive'), findsNWidgets(2));

    await tester.tap(find.byKey(ValueKey('hidden-item-$file')));
    await tester.pumpAndSettle();
    expect(find.byType(ViewerScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('hidden-items-screen')), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('hidden-items-screen')), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('hidden-item-$folder')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('hidden-items-screen')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'Archived Box',
    );
    await _stop(tester);
  });
}
