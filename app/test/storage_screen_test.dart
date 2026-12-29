import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/library/category_screen.dart';
import 'package:orbit/library/storage_screen.dart';
import 'package:orbit/library/trash_screen.dart';
import 'package:orbit/ui/format.dart';
import 'package:orbit/vault/media_thumbnail_bridge.dart';

import 'ui_harness.dart';

Future<void> _openStorage(WidgetTester tester) async {
  Navigator.of(tester.element(find.byType(Scaffold).first)).push(
    MaterialPageRoute<void>(builder: (_) => const StorageScreen()),
  );
  await tester.pumpAndSettle();
}

Finder get _storageScrollable => find.descendant(
      of: find.byKey(const ValueKey('storage-screen')),
      matching: find.byType(Scrollable),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel(thumbnailChannelName),
      (call) async => null,
    );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel(thumbnailChannelName),
      null,
    );
  });

  testWidgets(
      'storage screen renders summary, categories, and folders without lists',
      (tester) async {
    final app = await startUi(tester);
    final photos = await app.service.createFolder(null, 'Photos');
    final docs = await app.service.createFolder(null, 'Docs');
    final imageBytes = List<int>.filled(120, 7);
    await app.service.importFile(photos, 'a.jpg', imageBytes);
    await app.service.importFile(photos, 'b.jpg', imageBytes);
    await app.service.importFile(
      docs,
      'doc.pdf',
      List<int>.filled(300, 9),
    );
    await app.service.importFile(
      null,
      'song.mp3',
      List<int>.filled(50, 10),
    );
    final gone = await app.service.importFile(
      null,
      'old.bin',
      List<int>.filled(70, 11),
    );
    await app.service.delete(gone);
    final summary = await app.service.storageSummary();
    await tester.pumpAndSettle();
    await _openStorage(tester);

    expect(find.byKey(const ValueKey('storage-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('storage-total')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('storage-total'))).data,
      formatBytes(summary.liveBytes),
    );
    expect(find.textContaining('4 files'), findsOneWidget);
    expect(find.textContaining('2 folders'), findsOneWidget);
    expect(find.byKey(const ValueKey('storage-trash')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('storage-trash-size')))
          .data,
      formatBytes(summary.trashBytes),
    );
    for (final category in const [
      'images',
      'videos',
      'audio',
      'documents',
      'other',
    ]) {
      expect(
        find.byKey(ValueKey('storage-category-$category')),
        findsOneWidget,
      );
    }

    await tester.scrollUntilVisible(
      find.byKey(ValueKey('storage-folder-$photos')),
      200,
      scrollable: _storageScrollable,
    );
    expect(find.byKey(ValueKey('storage-folder-$photos')), findsOneWidget);
    expect(find.byKey(ValueKey('storage-folder-$docs')), findsOneWidget);
    expect(find.byKey(const ValueKey('storage-folder-root')), findsOneWidget);
    expect(find.byKey(const ValueKey('storage-largest')), findsNothing);
    expect(find.byKey(const ValueKey('storage-duplicates')), findsNothing);

    await stopUi(tester);
  });

  testWidgets('storage screen shows an empty state on a fresh vault',
      (tester) async {
    await startUi(tester);
    await _openStorage(tester);

    expect(find.byKey(const ValueKey('storage-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('storage-empty')), findsOneWidget);
    expect(find.text('No storage used yet'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await stopUi(tester);
  });

  testWidgets('storage screen lays out at 200 percent text scale',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await startUi(tester);
    final folder = await app.service.createFolder(
      null,
      'A very long folder name for scaling checks',
    );
    await app.service.importFile(
      folder,
      'a long file name for storage scaling.txt',
      List<int>.filled(2048, 3),
    );
    await app.service.importFile(
      folder,
      'a long file name for storage scaling copy.txt',
      List<int>.filled(2048, 4),
    );
    await tester.pumpAndSettle();
    await _openStorage(tester);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('storage-folder-$folder')),
      300,
      scrollable: _storageScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('storage-folder-$folder')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await stopUi(tester);
  });

  testWidgets('tapping a category opens CategoryScreen', (tester) async {
    final app = await startUi(tester);
    await app.service.importFile(null, 'a.jpg', List<int>.filled(120, 7));
    await tester.pumpAndSettle();
    await _openStorage(tester);

    await tester.tap(find.byKey(const ValueKey('storage-category-images')));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryScreen), findsOneWidget);

    await stopUi(tester);
  });

  testWidgets('tapping a folder opens it in the Library', (tester) async {
    final app = await startUi(tester);
    final photos = await app.service.createFolder(null, 'Photos');
    await app.service.importFile(photos, 'a.jpg', List<int>.filled(120, 7));
    await tester.pumpAndSettle();
    await _openStorage(tester);

    await tester.scrollUntilVisible(
      find.byKey(ValueKey('storage-folder-$photos')),
      200,
      scrollable: _storageScrollable,
    );
    await tester.tap(find.byKey(ValueKey('storage-folder-$photos')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storage-screen')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('library-title'))).data,
      'Photos',
    );

    await stopUi(tester);
  });

  testWidgets('tapping In Trash opens the Trash screen', (tester) async {
    final app = await startUi(tester);
    final gone = await app.service.importFile(
      null,
      'old.bin',
      List<int>.filled(70, 11),
    );
    await app.service.delete(gone);
    await tester.pumpAndSettle();
    await _openStorage(tester);

    await tester.tap(find.byKey(const ValueKey('storage-trash')));
    await tester.pumpAndSettle();
    expect(find.byType(TrashScreen), findsOneWidget);

    await stopUi(tester);
  });

  testWidgets('storage screen refreshes totals after returning from Trash',
      (tester) async {
    final app = await startUi(tester);
    final keep = await app.service.importFile(
      null,
      'keep.bin',
      List<int>.filled(100, 1),
    );
    expect(keep, isNotEmpty);
    final gone = await app.service.importFile(
      null,
      'gone.bin',
      List<int>.filled(70, 2),
    );
    await app.service.delete(gone);
    final before = await app.service.storageSummary();
    await tester.pumpAndSettle();
    await _openStorage(tester);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('storage-trash-size')))
          .data,
      formatBytes(before.trashBytes),
    );

    await tester.tap(find.byKey(const ValueKey('storage-trash')));
    await tester.pumpAndSettle();
    expect(find.byType(TrashScreen), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('trash-purge-$gone')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trash-purge-confirm')));
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    final after = await app.service.storageSummary();
    expect(after.trashBytes, 0);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('storage-trash-size')))
          .data,
      formatBytes(0),
    );

    await stopUi(tester);
  });
}
