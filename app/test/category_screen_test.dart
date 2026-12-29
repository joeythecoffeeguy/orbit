import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/library/category_screen.dart';
import 'package:orbit/ui/format.dart';
import 'package:orbit/ui/orbit_icons.dart';
import 'package:orbit/vault/media_thumbnail_bridge.dart';
import 'package:orbit/viewer/gallery_entry.dart';
import 'package:orbit/viewer/viewer_screen.dart';

import 'sqlcipher_host.dart';
import 'ui_harness.dart';

const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

Future<Uint8List> _pngBytes(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..color = const ui.Color(0xFF3366CC);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    paint,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('image encode failed');
    return Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  } finally {
    image.dispose();
    picture.dispose();
  }
}

HybridClock _clock(int physical, {int? counter, String device = 'cat-test'}) =>
    HybridClock(
      physicalMillis: physical,
      counter: counter ?? physical,
      deviceId: device,
    );

OrbitNode _node(
  String id,
  String name,
  NodeKind kind, {
  String? parentId,
  int physical = 1,
  int? counter,
  String? device,
  bool deleted = false,
}) {
  final clock =
      _clock(physical, counter: counter, device: device ?? 'cat-test');
  return OrbitNode(
    id: id,
    parentId: parentId,
    name: name,
    kind: kind,
    createdClock: clock,
    updatedClock: clock,
    deletedClock: deleted ? clock : null,
  );
}

FileVersion _version(String id, String nodeId, int size, int created) =>
    FileVersion(
      id: id,
      nodeId: nodeId,
      size: size,
      blockSize: 16,
      partBlockCount: 1,
      totalBlocks: 1,
      wrappedFileKey: Uint8List(56),
      dedupHash: 'hash-$id',
      createdClock: _clock(created),
    );

NodeRow _row(
  String id,
  String name,
  int physical, {
  String ext = '.png',
  int kind = 1,
}) =>
    NodeRow(
      id: id,
      name: name,
      kind: kind,
      createdPhysical: physical,
      createdCounter: physical,
      createdDevice: 'cat-test',
      updatedPhysical: physical,
      updatedCounter: physical,
      updatedDevice: 'cat-test',
      ext: ext,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  ensureHostSqlCipherForTests();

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

  test('category entries group into weekday dated headings', () {
    int at(int daysAgo, int hour) => DateTime(
          2026,
          12,
          18 - daysAgo,
          hour,
        ).millisecondsSinceEpoch;
    final entries = [
      CategoryFileEntry(row: _row('a', 'a.png', at(0, 9)), size: 1),
      CategoryFileEntry(row: _row('b', 'b.png', at(0, 8)), size: 2),
      CategoryFileEntry(row: _row('c', 'c.png', at(1, 9)), size: 3),
      CategoryFileEntry(row: _row('d', 'd.png', at(2, 9)), size: 4),
      CategoryFileEntry(row: _row('e', 'e.png', at(5, 9)), size: 5),
    ];

    final groups = groupCategoryEntriesByDate(entries);
    expect(groups.map((group) => group.label), [
      'Fri, 18 Dec',
      'Thu, 17 Dec',
      'Wed, 16 Dec',
      'Sun, 13 Dec',
    ]);
    expect(groups.map((group) => group.entries.length), [2, 1, 1, 1]);
    expect(groups.first.entries.map((entry) => entry.row.id), ['a', 'b']);
  });

  test('category query filters live files, hides trashed trees and adds sizes',
      () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    await db.saveNodes([
      _node('photos', 'Photos', NodeKind.folder, physical: 50),
      _node('trash', 'Trash', NodeKind.folder, physical: 51, deleted: true),
      _node('nested', 'Nested', NodeKind.folder,
          parentId: 'trash', physical: 52),
      _node('img-old', 'old.png', NodeKind.fileNode,
          parentId: 'photos', physical: 1000),
      _node('img-mid', 'mid.JPG', NodeKind.fileNode,
          parentId: 'photos', physical: 2000),
      _node('img-new', 'new.webp', NodeKind.fileNode, physical: 3000),
      _node('img-trashed', 'gone.png', NodeKind.fileNode,
          physical: 9000, deleted: true),
      _node('img-hidden', 'hidden.png', NodeKind.fileNode,
          parentId: 'trash', physical: 8000),
      _node('img-deep', 'deep.png', NodeKind.fileNode,
          parentId: 'nested', physical: 7000),
      _node('fake-folder', 'folder.png', NodeKind.folder, physical: 6000),
      _node('doc', 'notes.txt', NodeKind.fileNode,
          parentId: 'photos', physical: 3500),
      _node('clip', 'clip.mp4', NodeKind.fileNode, physical: 2500),
      _node('song', 'song.mp3', NodeKind.fileNode, physical: 700),
      _node('data', 'data.bin', NodeKind.fileNode, physical: 800),
      _node('noext', 'README', NodeKind.fileNode, physical: 900),
    ]);
    await db.saveVersion(_version('v-old', 'img-old', 111, 10), const []);
    await db.saveVersion(_version('v-mid-1', 'img-mid', 50, 10), const []);
    await db.saveVersion(_version('v-mid-2', 'img-mid', 222, 20), const []);
    await db.saveVersion(_version('v-new', 'img-new', 333, 10), const []);

    final images = await db.watchCategoryFiles(FileFilter.images).first;
    expect(
        images.map((entry) => entry.row.id), ['img-new', 'img-mid', 'img-old']);
    expect(images.map((entry) => entry.size), [333, 222, 111]);
    expect(images.every((entry) => entry.row.kind == 1), isTrue);

    expect(
      (await db.watchCategoryFiles(FileFilter.videos).first)
          .map((entry) => entry.row.id),
      ['clip'],
    );
    expect(
      (await db.watchCategoryFiles(FileFilter.audio).first)
          .map((entry) => entry.row.id),
      ['song'],
    );
    expect(
      (await db.watchCategoryFiles(FileFilter.documents).first)
          .map((entry) => entry.row.id),
      ['doc'],
    );
    expect(
      (await db.watchCategoryFiles(FileFilter.other).first)
          .map((entry) => entry.row.id),
      ['noext', 'data'],
    );
    final all = await db.watchCategoryFiles(FileFilter.all).first;
    expect(
      all.map((entry) => entry.row.id),
      [
        'doc',
        'img-new',
        'clip',
        'img-mid',
        'img-old',
        'noext',
        'data',
        'song',
      ],
    );
    final nullFilter = await db.watchCategoryFiles(null).first;
    expect(
      nullFilter.map((entry) => entry.row.id),
      all.map((entry) => entry.row.id),
    );
    expect(
      (await db.watchCategoryFiles(FileFilter.images, limit: 2).first)
          .map((entry) => entry.row.id),
      ['img-new', 'img-mid'],
    );
  });

  test('category query tie-breaks by counter, device and id', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    await db.saveNodes([
      _node('counter-low', 'a.png', NodeKind.fileNode,
          physical: 5000, counter: 1, device: 'z'),
      _node('counter-high', 'b.png', NodeKind.fileNode,
          physical: 5000, counter: 2, device: 'a'),
      _node('device-low', 'c.png', NodeKind.fileNode,
          physical: 5000, counter: 1, device: 'a'),
      _node('id-b', 'd.png', NodeKind.fileNode,
          physical: 5000, counter: 3, device: 'same'),
      _node('id-a', 'e.png', NodeKind.fileNode,
          physical: 5000, counter: 3, device: 'same'),
    ]);

    final images = await db.watchCategoryFiles(FileFilter.images).first;
    expect(
      images.map((entry) => entry.row.id),
      ['id-a', 'id-b', 'counter-high', 'counter-low', 'device-low'],
    );
  });

  test('category query scans past a full candidate page of hidden files',
      () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    await db.saveNodes([
      _node('trash', 'Trash', NodeKind.folder, physical: 1, deleted: true),
      _node('ancient', 'ancient.png', NodeKind.fileNode, physical: 1000),
      for (var i = 0; i < 1005; i++)
        _node(
          'hidden-$i',
          'hidden-$i.png',
          NodeKind.fileNode,
          parentId: 'trash',
          physical: 2000 + i,
        ),
    ]);

    final images = await db.watchCategoryFiles(FileFilter.images).first;
    expect(images.map((entry) => entry.row.id), ['ancient']);
  });

  testWidgets('category tile opens image page and viewer gets gallery',
      (tester) async {
    final app = await startUi(tester, width: 390, height: 900);
    final trips = await app.service.createFolder(null, 'Trips');
    final older = await app.service.importFile(
      trips,
      'older.png',
      base64Decode(_png),
    );
    final newer = await app.service.importFile(
      null,
      'newer.png',
      base64Decode(_png),
    );
    final doc = await app.service.importFile(
      null,
      'notes.txt',
      utf8.encode('hello'),
    );
    await app.service.importFile(null, 'clip.mp4', utf8.encode('video'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('category-images')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('category-title'))).data,
      'Images',
    );
    expect(find.byKey(const ValueKey('category-count')), findsNothing);
    expect(find.byKey(ValueKey('category-item-$older')), findsOneWidget);
    expect(find.byKey(ValueKey('category-item-$newer')), findsOneWidget);
    expect(find.byKey(ValueKey('category-item-$doc')), findsNothing);
    expect(find.text('notes.txt'), findsNothing);
    expect(find.text('clip.mp4'), findsNothing);
    expect(find.text('Trips'), findsNothing);

    await tester.tap(find.byKey(ValueKey('category-item-$newer')));
    await tester.pumpAndSettle();
    var viewer = tester.widget<ViewerScreen>(find.byType(ViewerScreen));
    expect(viewer.nodeId, newer);
    expect(viewer.gallery, [
      GalleryEntry(nodeId: newer, name: 'newer.png'),
      GalleryEntry(nodeId: older, name: 'older.png'),
    ]);
    expect(viewer.initialIndex, 0);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('category-item-$older')));
    await tester.pumpAndSettle();
    viewer = tester.widget<ViewerScreen>(find.byType(ViewerScreen));
    expect(viewer.nodeId, older);
    expect(viewer.initialIndex, 1);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsNothing);
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);

    await stopUi(tester);
  });

  testWidgets('empty category page offers a way back to library',
      (tester) async {
    final app = await startUi(tester);
    await app.service.importFile(null, 'notes.txt', utf8.encode('hello'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('category-images')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-empty')), findsOneWidget);
    expect(find.text('No images yet'), findsOneWidget);
    expect(find.text('Back to library'), findsOneWidget);

    await tester.tap(find.text('Back to library'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsNothing);
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);

    await stopUi(tester);
  });

  testWidgets('video, audio, document and other pages open their files',
      (tester) async {
    final app = await startUi(tester, width: 390, height: 900);
    final video = await app.service.importFile(
      null,
      'clip.mp4',
      utf8.encode('video'),
    );
    final audio = await app.service.importFile(
      null,
      'song.mp3',
      utf8.encode('audio'),
    );
    final doc = await app.service.importFile(
      null,
      'notes.txt',
      utf8.encode('hello'),
    );
    final other = await app.service.importFile(
      null,
      'data.bin',
      utf8.encode('binary'),
    );
    await tester.pumpAndSettle();

    Future<void> openCategory(String name) async {
      await tester.ensureVisible(find.byKey(ValueKey('category-$name')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('category-$name')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('category-page')), findsOneWidget);
    }

    Future<void> backToLibrary() async {
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    }

    await openCategory('videos');
    await tester.tap(find.byKey(const ValueKey('category-view-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('clip.mp4'), findsOneWidget);
    expect(find.byKey(ValueKey('category-item-$video')), findsOneWidget);
    expect(find.text('notes.txt'), findsNothing);
    await backToLibrary();

    // The home strip has no Audio card anymore, so open the page directly.
    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const CategoryScreen(filter: FileFilter.audio),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('category-view-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('category-item-$audio')), findsOneWidget);
    expect(find.text('song.mp3'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is OrbitIcon && widget.glyph == OrbitGlyph.play,
      ),
      findsOneWidget,
    );
    await backToLibrary();

    await openCategory('other');
    await tester.tap(find.byKey(const ValueKey('category-view-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('category-item-$other')), findsOneWidget);
    expect(find.text('data.bin'), findsOneWidget);
    expect(find.text('clip.mp4'), findsNothing);
    await backToLibrary();

    await openCategory('documents');
    await tester.tap(find.byKey(const ValueKey('category-view-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('category-item-$doc')), findsOneWidget);
    expect(find.text('notes.txt'), findsOneWidget);
    expect(
      find.text(
        categoryDateHeading(DateTime.now().millisecondsSinceEpoch),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(ValueKey('category-item-$doc')));
    await tester.pumpAndSettle();
    final viewer = tester.widget<ViewerScreen>(find.byType(ViewerScreen));
    expect(viewer.nodeId, doc);
    expect(viewer.gallery, isNull);
    expect(
      tester.widget<SelectableText>(find.byType(SelectableText)).data,
      'hello',
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await backToLibrary();

    await stopUi(tester);
  });

  testWidgets('category pages show date sections', (tester) async {
    final app = await startUi(tester, width: 390, height: 900);
    final now = DateTime.now().millisecondsSinceEpoch;
    final old = now - const Duration(days: 3).inMilliseconds;
    await app.db.saveNodes([
      _node('old-img', 'old.png', NodeKind.fileNode, physical: old),
      _node('old-vid', 'old.mp4', NodeKind.fileNode, physical: old),
      _node('old-doc', 'old.txt', NodeKind.fileNode, physical: old),
      _node('old-bin', 'old.bin', NodeKind.fileNode, physical: old),
      _node('new-doc', 'new.txt', NodeKind.fileNode, physical: now),
    ]);
    await app.db
        .saveVersion(_version('v-old-img', 'old-img', 100, old), const []);
    await app.db
        .saveVersion(_version('v-old-vid', 'old-vid', 300, old), const []);
    await app.db
        .saveVersion(_version('v-old-doc', 'old-doc', 200, old), const []);
    await app.db
        .saveVersion(_version('v-old-bin', 'old-bin', 400, old), const []);
    await app.db
        .saveVersion(_version('v-new-doc', 'new-doc', 50, now), const []);
    await tester.pumpAndSettle();
    final heading = categoryDateHeading(old);
    expect(heading, isNot('Today'));
    expect(heading, isNot('Yesterday'));

    Future<void> checkCategory(
      String name,
      List<String> expectedHeadings,
    ) async {
      await tester.ensureVisible(find.byKey(ValueKey('category-$name')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('category-$name')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('category-count')),
        findsNothing,
        reason: name,
      );
      for (final label in expectedHeadings) {
        expect(find.text(label), findsOneWidget, reason: '$name $label');
      }
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }

    await checkCategory('images', [heading]);
    await checkCategory('videos', [heading]);
    await checkCategory(
      'documents',
      [categoryDateHeading(now), heading],
    );
    await checkCategory('other', [heading]);

    await stopUi(tester);
  });

  testWidgets('category pages survive 200 percent text without overflow',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await startUi(tester, width: 360, height: 800);
    await app.service.importFile(
      null,
      'a long photo name that should ellipsize.png',
      base64Decode(_png),
    );
    await app.service.importFile(
      null,
      'a long video name that should ellipsize.mp4',
      utf8.encode('video'),
    );
    await app.service.importFile(
      null,
      'a long audio name that should ellipsize.mp3',
      utf8.encode('audio'),
    );
    await app.service.importFile(
      null,
      'a long document name that should ellipsize.txt',
      utf8.encode('hello'),
    );
    await app.service.importFile(
      null,
      'a long other name that should ellipsize.bin',
      utf8.encode('binary'),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (final name in const [
      'images',
      'videos',
      'documents',
      'other',
    ]) {
      final tile = find.byKey(ValueKey('category-$name'));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('category-page')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: name);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'back from $name');
    }

    await stopUi(tester);
  });

  testWidgets('photos pill switches filters and swipe follows', (tester) async {
    final app = await startUi(tester, width: 390, height: 900);
    final photo = await app.service.importFile(
      null,
      'photo.png',
      base64Decode(_png),
    );
    final video = await app.service.importFile(
      null,
      'clip.mp4',
      utf8.encode('video'),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('category-images')));
    await tester.tap(find.byKey(const ValueKey('category-images')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('category-item-$photo')), findsOneWidget);
    expect(find.byKey(const ValueKey('timeline-tab-all')), findsNothing);
    expect(find.byKey(const ValueKey('timeline-tab-videos')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('timeline-tab-videos')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('category-title'))).data,
      'Videos',
    );
    expect(find.byKey(ValueKey('category-item-$video')), findsOneWidget);
    expect(find.byKey(ValueKey('category-item-$photo')), findsNothing);

    await tester.drag(
      find.byType(PageView),
      const Offset(360, 0),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('category-title'))).data,
      'Images',
    );
    expect(find.byKey(ValueKey('category-item-$photo')), findsOneWidget);

    expect(find.byKey(const ValueKey('timeline-tab-audio')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('photo-filter-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('photo-menu-audio')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('category-title'))).data,
      'Audio',
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsNothing);
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);

    await stopUi(tester);
  });

  testWidgets('section select picks the section and the scrubber scrolls',
      (tester) async {
    final app = await startUi(tester, width: 390, height: 900);
    final now = DateTime.now().millisecondsSinceEpoch;
    final old = now - const Duration(days: 3).inMilliseconds;
    await app.db.saveNodes([
      _node('new-img', 'new.png', NodeKind.fileNode, physical: now),
      for (var i = 0; i < 30; i++)
        _node(
          'old-img-$i',
          'old-$i.png',
          NodeKind.fileNode,
          physical: old - i,
        ),
    ]);
    await tester.pumpAndSettle();

    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const CategoryScreen(filter: FileFilter.images),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final heading = categoryDateHeading(now);
    expect(find.byKey(ValueKey('section-select-$heading')), findsNothing);
    await tester.longPress(
      find.byKey(const ValueKey('category-item-old-img-0')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('section-select-$heading')));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('select-check-new-img')),
      findsOneWidget,
    );

    final scrollView = find.descendant(
      of: find.byKey(const ValueKey('category-page')),
      matching: find.byType(CustomScrollView),
    );
    await tester.drag(scrollView, const Offset(0, -350));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    final oldDate = DateTime.fromMillisecondsSinceEpoch(old);
    final pillLabel =
        '${categoryDateHeading(old).split(' ').last} ${oldDate.year}';
    expect(find.text(pillLabel), findsOneWidget);
    final scrollable = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const ValueKey('category-filter-images')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final before = scrollable.position.pixels;
    expect(before, greaterThan(0));
    await tester.drag(find.text(pillLabel), const Offset(0, 150));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, greaterThan(before));

    await stopUi(tester);
  });

  testWidgets('category grid tiles are uniform squares', (tester) async {
    final app = await startUi(tester, width: 390, height: 900);
    final portraitBytes = await tester.runAsync<Uint8List>(
      () => _pngBytes(8, 16),
    );
    final landscapeBytes = await tester.runAsync<Uint8List>(
      () => _pngBytes(16, 8),
    );
    expect(portraitBytes, isNotNull);
    expect(landscapeBytes, isNotNull);
    final portrait = await app.service.importFile(
      null,
      'portrait.png',
      portraitBytes!,
    );
    final landscape = await app.service.importFile(
      null,
      'landscape.png',
      landscapeBytes!,
    );
    await tester.runAsync(() async {
      await app.service.thumbnailFor(portrait);
      await app.service.thumbnailFor(landscape);
    });
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('category-images')));
    await tester.pumpAndSettle();

    final portraitTile = find.byKey(ValueKey('category-item-$portrait'));
    final landscapeTile = find.byKey(ValueKey('category-item-$landscape'));
    expect(portraitTile, findsOneWidget);
    expect(landscapeTile, findsOneWidget);
    final portraitSize = tester.getSize(portraitTile);
    final landscapeSize = tester.getSize(landscapeTile);
    expect(portraitSize.height, closeTo(portraitSize.width, 0.01));
    expect(landscapeSize.height, closeTo(landscapeSize.width, 0.01));
    expect(landscapeSize.width, closeTo(portraitSize.width, 0.01));

    await tester.tap(portraitTile);
    await tester.pumpAndSettle();
    final viewer = tester.widget<ViewerScreen>(find.byType(ViewerScreen));
    expect(viewer.nodeId, portrait);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.longPress(landscapeTile);
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('select-check-$landscape')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await stopUi(tester);
  });

  testWidgets('category timeline pins date headers in grid and list modes',
      (tester) async {
    final app = await startUi(tester, width: 390, height: 700);
    final now = DateTime.now().millisecondsSinceEpoch;
    final old = now - const Duration(days: 2).inMilliseconds;
    await app.db.saveNodes([
      _node('new-img', 'new.png', NodeKind.fileNode, physical: now),
      for (var i = 0; i < 40; i++)
        _node(
          'old-img-$i',
          'old-$i.png',
          NodeKind.fileNode,
          physical: old - i,
        ),
    ]);
    await tester.pumpAndSettle();

    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const CategoryScreen(filter: FileFilter.images),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final oldHeading = categoryDateHeading(old);
    final scrollView = find.descendant(
      of: find.byKey(const ValueKey('category-page')),
      matching: find.byType(CustomScrollView),
    );

    await tester.fling(scrollView, const Offset(0, -900), 1200);
    await tester.pumpAndSettle();
    final gridHeader = find.byKey(ValueKey('category-date-$oldHeading'));
    expect(gridHeader, findsOneWidget);
    final gridTop = tester.getTopLeft(gridHeader).dy;
    expect(gridTop, greaterThan(40));
    expect(gridTop, lessThan(230));

    await tester.tap(find.byKey(const ValueKey('category-view-toggle')));
    await tester.pumpAndSettle();
    await tester.fling(scrollView, const Offset(0, -600), 800);
    await tester.pumpAndSettle();
    final listHeader = find.byKey(ValueKey('category-date-$oldHeading'));
    expect(listHeader, findsOneWidget);
    final listTop = tester.getTopLeft(listHeader).dy;
    expect(listTop, greaterThan(40));
    expect(listTop, lessThan(230));
    expect(tester.takeException(), isNull);

    await stopUi(tester);
  });

  testWidgets('masonry grid packs each column without vertical gaps',
      (tester) async {
    final app = await startUi(tester, width: 390, height: 900);
    final sizes = <(int, int)>[
      (16, 8),
      (8, 16),
      (16, 16),
      (10, 16),
      (16, 10),
      (12, 16),
    ];
    final bytes = <Uint8List>[];
    for (final (width, height) in sizes) {
      final encoded =
          await tester.runAsync<Uint8List>(() => _pngBytes(width, height));
      bytes.add(encoded!);
    }
    final ids = <String>[];
    for (var i = 0; i < bytes.length; i++) {
      ids.add(
        await app.service.importFile(null, 'tile-$i.png', bytes[i]),
      );
    }
    await tester.runAsync(() async {
      for (final id in ids) {
        await app.service.thumbnailFor(id);
      }
    });
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('category-images')));
    await tester.pumpAndSettle();

    final columns = <int, List<Rect>>{};
    for (final id in ids) {
      final rect = tester.getRect(find.byKey(ValueKey('category-item-$id')));
      columns.putIfAbsent(rect.left.round(), () => []).add(rect);
    }
    var stacked = 0;
    for (final tiles in columns.values) {
      tiles.sort((a, b) => a.top.compareTo(b.top));
      for (var i = 1; i < tiles.length; i++) {
        stacked++;
        expect(
          tiles[i].top - tiles[i - 1].bottom,
          closeTo(1, 0.01),
          reason: 'tiles should touch across the 1dp grid gap',
        );
        expect(tiles[i].width, closeTo(tiles[i - 1].width, 0.01));
      }
    }
    expect(stacked, greaterThanOrEqualTo(2));
    expect(tester.takeException(), isNull);
    await stopUi(tester);
  });

  testWidgets('category tab switch under reduced motion avoids Duration.zero',
      (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final app = await startUi(tester, width: 390, height: 900);
    await app.service.importFile(null, 'photo.png', base64Decode(_png));
    await app.service.importFile(null, 'clip.mp4', utf8.encode('video'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('category-images')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('timeline-tab-videos')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('category-title'))).data,
      'Videos',
    );
    await stopUi(tester);
  });
}
