import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/settings/backup_rules.dart';
import 'package:orbit/viewer/gallery_entry.dart';
import 'package:orbit/viewer/viewer_actions.dart';
import 'package:orbit/viewer/viewer_preferences.dart';
import 'package:orbit/viewer/viewer_screen.dart';

import 'ui_harness.dart';

const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

Finder _imageNamed(String name) => find.byWidgetPredicate(
      (widget) => widget is Image && widget.semanticLabel == name,
    );

Future<List<GalleryEntry>> _importGallery(UiApp app) async {
  final entries = <GalleryEntry>[];
  for (final name in const ['one.png', 'two.png', 'three.png']) {
    final id = await app.service.importFile(null, name, base64Decode(_png));
    entries.add(GalleryEntry(nodeId: id, name: name));
  }
  return entries;
}

Future<void> _openViewer(
  WidgetTester tester,
  ViewerScreen viewer,
) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
  unawaited(
    navigator.push<void>(
      MaterialPageRoute<void>(builder: (_) => viewer),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('viewer preferences round-trip and corrupt values fall back', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final store = ViewerPreferencesStore(db);
    expect((await store.load()).showFilmstrip, isTrue);
    expect((await store.load()).autoPlayVideo, isTrue);
    expect((await store.load()).loopVideo, isFalse);

    await store.save(
      const ViewerPreferences(
        showFilmstrip: false,
        autoPlayVideo: false,
        loopVideo: true,
      ),
    );
    final loaded = await store.load();
    expect(loaded.showFilmstrip, isFalse);
    expect(loaded.autoPlayVideo, isFalse);
    expect(loaded.loopVideo, isTrue);

    await writeSetting(db, ViewerPreferencesStore.settingsKey, '{broken');
    final fallback = await store.load();
    expect(fallback.showFilmstrip, isTrue);
    expect(fallback.autoPlayVideo, isTrue);
    expect(fallback.loopVideo, isFalse);
  });

  testWidgets('filmstrip, favorite, and bottom settings work together',
      (tester) async {
    final app = await startUi(tester);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();
    await _openViewer(
      tester,
      ViewerScreen(
        nodeId: entries[0].nodeId,
        name: entries[0].name,
        gallery: entries,
        initialIndex: 0,
      ),
    );

    expect(find.byKey(const ValueKey('viewer-filmstrip')), findsOneWidget);
    for (final entry in entries) {
      expect(
          find.byKey(ValueKey('viewer-film-${entry.nodeId}')), findsOneWidget);
    }

    await tester.tap(find.byKey(ValueKey('viewer-film-${entries[2].nodeId}')));
    await tester.pumpAndSettle();
    expect(find.text('3 of 3'), findsOneWidget);
    expect(_imageNamed('three.png'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('viewer-favorite')));
    await tester.pumpAndSettle();
    expect(await app.db.isFavorite(entries[2].nodeId), isTrue);
    expect(find.byTooltip('Remove favorite'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('viewer-settings-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-settings-sheet')), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('viewer-settings-filmstrip')),
        matching: find.byType(Switch),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('viewer-settings-loop')),
        matching: find.byType(Switch),
      ),
    );
    await tester.pumpAndSettle();

    final saved = await ViewerPreferencesStore(app.db).load();
    expect(saved.showFilmstrip, isFalse);
    expect(saved.loopVideo, isTrue);
    await tester.tapAt(const Offset(20, 40));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-filmstrip')), findsNothing);
    await stopUi(tester);
  });

  testWidgets('drag down dismisses an image and a short drag snaps back',
      (tester) async {
    final app = await startUi(tester);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();
    await _openViewer(
      tester,
      ViewerScreen(
        nodeId: entries[0].nodeId,
        name: entries[0].name,
        gallery: entries,
        initialIndex: 0,
      ),
    );

    await tester.drag(
      find.byKey(const ValueKey('viewer-pager')),
      const Offset(0, 60),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ViewerScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('viewer-filmstrip')), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('viewer-pager')),
      const Offset(0, 320),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ViewerScreen), findsNothing);
    await stopUi(tester);
  });

  testWidgets('zoomed image stays open on a downward drag', (tester) async {
    final app = await startUi(tester);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();
    await _openViewer(
      tester,
      ViewerScreen(
        nodeId: entries[0].nodeId,
        name: entries[0].name,
        gallery: entries,
        initialIndex: 0,
      ),
    );
    final image = _imageNamed('one.png');
    await tester.tap(image);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(image);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-reset-zoom')), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('viewer-pager')),
      const Offset(0, 360),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ViewerScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('viewer-reset-zoom')), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('overflow opens as an anchored menu and dismisses outside',
      (tester) async {
    final app = await startUi(tester);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();
    await _openViewer(
      tester,
      ViewerScreen(
        nodeId: entries[0].nodeId,
        name: entries[0].name,
        gallery: entries,
        initialIndex: 0,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('viewer-more')));
    await tester.pumpAndSettle();
    expect(find.byType(ViewerOverflowMenu), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byKey(const ValueKey('viewer-actions-sheet')), findsOneWidget);
    await tester.tapAt(const Offset(24, 420));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-actions-sheet')), findsNothing);
    expect(find.byKey(const ValueKey('viewer-back')), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('details rename button opens the rename dialog', (tester) async {
    final app = await startUi(tester);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();
    await _openViewer(
      tester,
      ViewerScreen(
        nodeId: entries[0].nodeId,
        name: entries[0].name,
        gallery: entries,
        initialIndex: 0,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('viewer-details')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-details-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('viewer-details-rename')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rename-field')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('rename-field')),
      'renamed.png',
    );
    await tester.tap(find.byKey(const ValueKey('rename-save')));
    await tester.pumpAndSettle();
    expect(_imageNamed('renamed.png'), findsOneWidget);
    expect((await app.db.nodeById(entries[0].nodeId))!.name, 'renamed.png');
    await stopUi(tester);
  });

  testWidgets('viewer chrome and settings fit a 320dp phone at 200 percent',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await startUi(tester, width: 320, height: 640);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();
    await _openViewer(
      tester,
      ViewerScreen(
        nodeId: entries[0].nodeId,
        name: entries[0].name,
        gallery: entries,
        initialIndex: 0,
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('viewer-settings-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-settings-sheet')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await stopUi(tester);
  });

  testWidgets('drag up opens details and short upward drag snaps back',
      (tester) async {
    final app = await startUi(tester);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();
    await _openViewer(
      tester,
      ViewerScreen(
        nodeId: entries[0].nodeId,
        name: entries[0].name,
        gallery: entries,
        initialIndex: 0,
      ),
    );

    await tester.drag(
      find.byKey(const ValueKey('viewer-pager')),
      const Offset(0, -60),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-details-sheet')), findsNothing);
    expect(find.byType(ViewerScreen), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('viewer-pager')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-details-sheet')), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets(
      'thumbnail stays mounted during full image crossfade instead of dropping immediately',
      (tester) async {
    final app = await startUi(tester);
    final id = await app.service.importFile(
      null,
      'photo.png',
      base64Decode(_png),
    );
    await tester.runAsync(() => app.service.thumbnailFor(id));
    await tester.pumpAndSettle();

    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ViewerScreen(
            nodeId: id,
            name: 'photo.png',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    final thumbFinder = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.excludeFromSemantics &&
          widget.image is MemoryImage,
    );
    expect(thumbFinder, findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(_imageNamed('photo.png'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await stopUi(tester);
  });
}
