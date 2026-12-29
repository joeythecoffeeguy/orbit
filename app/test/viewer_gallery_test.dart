import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/main.dart';
import 'package:orbit/vault/thumbnail_cache.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:orbit/viewer/gallery_entry.dart';
import 'package:orbit/viewer/viewer_screen.dart';

import 'ui_harness.dart';

const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

Future<List<GalleryEntry>> _importGallery(UiApp app) async {
  const names = ['one.png', 'two.png', 'three.png'];
  final entries = <GalleryEntry>[];
  for (final name in names) {
    final id = await app.service.importFile(
      null,
      name,
      base64Decode(_png),
    );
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

Finder _imageNamed(String name) => find.byWidgetPredicate(
      (widget) => widget is Image && widget.semanticLabel == name,
    );

void main() {
  testWidgets('swipes left and right through gallery images', (tester) async {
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

    expect(find.byKey(const ValueKey('viewer-pager')), findsOneWidget);
    expect(find.byKey(const ValueKey('viewer-page-indicator')), findsOneWidget);
    expect(_imageNamed('one.png'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('viewer-pager')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    expect(_imageNamed('two.png'), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('viewer-pager')),
      const Offset(400, 0),
    );
    await tester.pumpAndSettle();
    expect(_imageNamed('one.png'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);

    await stopUi(tester);
  });

  testWidgets('zoomed page locks swipe and reset zoom unlocks it',
      (tester) async {
    final app = await startUi(tester);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();

    await _openViewer(
      tester,
      ViewerScreen(
        nodeId: entries[1].nodeId,
        name: entries[1].name,
        gallery: entries,
        initialIndex: 1,
      ),
    );

    expect(_imageNamed('two.png'), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget);

    final image = _imageNamed('two.png');
    expect(image, findsOneWidget);
    await tester.tap(image);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(image);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('viewer-reset-zoom')), findsOneWidget);
    final zoomed = tester.widgetList<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    expect(
      zoomed.any(
        (viewer) =>
            (viewer.transformationController?.value.getMaxScaleOnAxis() ?? 1) >
            1.01,
      ),
      isTrue,
    );
    expect(
      tester
          .widget<PageView>(find.byKey(const ValueKey('viewer-pager')))
          .physics,
      isA<NeverScrollableScrollPhysics>(),
    );

    await tester.drag(
      find.byKey(const ValueKey('viewer-pager')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    expect(_imageNamed('two.png'), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('viewer-reset-zoom')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-reset-zoom')), findsNothing);
    expect(
      tester
          .widget<PageView>(find.byKey(const ValueKey('viewer-pager')))
          .physics,
      isNot(isA<NeverScrollableScrollPhysics>()),
    );

    await tester.drag(
      find.byKey(const ValueKey('viewer-pager')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    expect(_imageNamed('three.png'), findsOneWidget);
    expect(find.text('3 of 3'), findsOneWidget);

    await stopUi(tester);
  });

  testWidgets('prev and next controls navigate and respect ends and zoom',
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

    final prev = find.byKey(const ValueKey('viewer-prev'));
    final next = find.byKey(const ValueKey('viewer-next'));
    expect(prev, findsOneWidget);
    expect(next, findsOneWidget);
    expect(tester.getSize(prev).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(prev).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(next).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(next).height, greaterThanOrEqualTo(48));
    expect(tester.widget<IconButton>(prev).onPressed, isNull);
    expect(tester.widget<IconButton>(next).onPressed, isNotNull);

    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(_imageNamed('two.png'), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget);
    expect(tester.widget<IconButton>(prev).onPressed, isNotNull);
    expect(tester.widget<IconButton>(next).onPressed, isNotNull);

    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(_imageNamed('three.png'), findsOneWidget);
    expect(find.text('3 of 3'), findsOneWidget);
    expect(tester.widget<IconButton>(next).onPressed, isNull);

    await tester.tap(prev);
    await tester.pumpAndSettle();
    expect(_imageNamed('two.png'), findsOneWidget);

    final image = _imageNamed('two.png');
    await tester.tap(image);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(image);
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(prev).onPressed, isNull);
    expect(tester.widget<IconButton>(next).onPressed, isNull);
    final reset = find.byKey(const ValueKey('viewer-reset-zoom'));
    expect(reset, findsOneWidget);
    expect(tester.getSize(reset).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(reset).height, greaterThanOrEqualTo(48));

    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(prev).onPressed, isNotNull);
    expect(tester.widget<IconButton>(next).onPressed, isNotNull);

    await stopUi(tester);
  });

  testWidgets('single image viewer hides gallery navigation', (tester) async {
    final app = await startUi(tester);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();

    await _openViewer(
      tester,
      ViewerScreen(
        nodeId: entries[0].nodeId,
        name: entries[0].name,
        gallery: [entries[0]],
        initialIndex: 0,
      ),
    );

    expect(find.byKey(const ValueKey('viewer-prev')), findsNothing);
    expect(find.byKey(const ValueKey('viewer-next')), findsNothing);
    expect(find.byKey(const ValueKey('viewer-page-indicator')), findsNothing);
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await stopUi(tester);
  });

  testWidgets('matches initial image by node id and deletes with undo',
      (tester) async {
    final app = await startUi(tester);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();

    await _openViewer(
      tester,
      ViewerScreen(
        nodeId: entries[2].nodeId,
        name: entries[2].name,
        gallery: entries,
        initialIndex: 0,
      ),
    );
    expect(_imageNamed('three.png'), findsOneWidget);
    expect(find.text('3 of 3'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-delete-confirm')), findsOneWidget);
    expect(find.text('Move to Trash?'), findsOneWidget);
    expect(
      find.text('three.png will be moved to Trash. You can restore it later.'),
      findsOneWidget,
    );
    await tester
        .tap(find.byKey(const ValueKey('viewer-delete-confirm-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-delete-confirm')), findsNothing);
    expect(find.text('3 of 3'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('viewer-delete-confirm-action')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('viewer-pager')), findsOneWidget);
    expect(_imageNamed('three.png'), findsNothing);
    expect(_imageNamed('two.png'), findsOneWidget);
    expect(find.text('2 of 2'), findsOneWidget);
    expect(find.text('Moved to Trash.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    for (var i = 0; i < 50; i++) {
      if (find.text('Restored three.png.').evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Restored three.png.'), findsOneWidget);
    expect(await app.service.readFileBytes(entries[2].nodeId), isNotEmpty);

    await stopUi(tester);
  });

  testWidgets(
      'progressive thumbnail placeholder preserves semanticLabel contract and swaps to full-res image',
      (tester) async {
    final app = await startUi(tester);
    final entries = await _importGallery(app);
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(OrbitApp)),
      listen: false,
    );
    final completers = <String, Completer<Uint8List>>{
      for (final entry in entries) entry.nodeId: Completer<Uint8List>(),
    };
    final requestedIds = <String>[];
    final fakeService = _ProgressiveVaultService(
      db: app.db,
      gateway: app.gateway,
      metadataGateway: container.read(metadataGatewayProvider),
      session: app.session,
      clockFactory: container.read(deviceClockProvider),
      appDirectory: container.read(appDirectoryProvider),
      bytesCompleters: completers,
      thumbnails: {
        entries[0].nodeId: ThumbnailEntry(
          color: const [120, 120, 120],
          jpegBytes: base64Decode(_png),
        ),
      },
      onReadFileBytes: requestedIds.add,
    );

    final heroTag = 'hero-${entries[0].nodeId}';
    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ProviderScope(
            overrides: [vaultServiceProvider.overrideWithValue(fakeService)],
            child: ViewerScreen(
              nodeId: entries[0].nodeId,
              name: entries[0].name,
              gallery: entries,
              initialIndex: 0,
              heroTag: heroTag,
            ),
          ),
        ),
      ),
    );

    // Mid-transition frame: placeholder Hero renders immediately, semanticLabel
    // is NOT hijacked, and only the current image is requested.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(_imageNamed(entries[0].name), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.semanticLabel == null,
      ),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == heroTag,
      ),
      findsWidgets,
    );
    expect(requestedIds, [entries[0].nodeId]);

    // After the route transition completes, neighbor preload begins.
    await tester.pump(const Duration(milliseconds: 450));
    expect(requestedIds, contains(entries[1].nodeId));

    // Completing full-res decryption swaps cleanly to the semantic full-res image.
    final fullBytes = base64Decode(_png);
    for (final completer in completers.values) {
      completer.complete(fullBytes);
    }
    await tester.pumpAndSettle();

    final fullImageFinder = _imageNamed(entries[0].name);
    expect(fullImageFinder, findsOneWidget);
    final fullImage = tester.widget<Image>(fullImageFinder);
    expect(fullImage.gaplessPlayback, isTrue);
    final resized = fullImage.image as ResizeImage;
    expect(resized.width, lessThanOrEqualTo(2048));
    expect(resized.height, lessThanOrEqualTo(2048));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == heroTag,
      ),
      findsOneWidget,
    );

    await stopUi(tester);
  });

  testWidgets(
      'vertical drag-to-dismiss transforms smoothly, keeps Opacity mounted, resets, and dismisses',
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

    final pager = find.byKey(const ValueKey('viewer-pager'));
    Finder ancestorOpacity() => find.ancestor(
          of: pager,
          matching: find.byType(Opacity),
        );
    double maxVerticalTranslate() {
      final transforms = tester.widgetList<Transform>(
        find.ancestor(
          of: pager,
          matching: find.byType(Transform),
        ),
      );
      var maxY = 0.0;
      for (final transform in transforms) {
        final y = transform.transform.getTranslation().y;
        if (y.abs() > maxY.abs()) maxY = y;
      }
      return maxY;
    }

    // Idle state keeps Opacity mounted at 1.0 (no saveLayer) with zero offset.
    expect(ancestorOpacity(), findsOneWidget);
    expect(tester.widget<Opacity>(ancestorOpacity()).opacity, 1.0);
    expect(maxVerticalTranslate(), 0);

    // Small downward drag below threshold translates and fades smoothly.
    final start = tester.getCenter(pager);
    final shortDrag = await tester.startGesture(start);
    await shortDrag.moveBy(const Offset(0, 20));
    await tester.pump();
    await shortDrag.moveBy(const Offset(0, 20));
    await tester.pump();
    await shortDrag.moveBy(const Offset(0, 20));
    await tester.pump();

    expect(maxVerticalTranslate(), closeTo(60, 0.5));
    expect(ancestorOpacity(), findsOneWidget);
    expect(tester.widget<Opacity>(ancestorOpacity()).opacity, lessThan(1.0));

    // Releasing below threshold springs back to zero and restores opacity 1.0.
    await shortDrag.up();
    await tester.pumpAndSettle();
    expect(find.byType(ViewerScreen), findsOneWidget);
    expect(_imageNamed('one.png'), findsOneWidget);
    expect(maxVerticalTranslate(), 0);
    expect(ancestorOpacity(), findsOneWidget);
    expect(tester.widget<Opacity>(ancestorOpacity()).opacity, 1.0);

    // Downward drag past threshold dismisses the viewer route.
    final dismissDrag = await tester.startGesture(start);
    for (var i = 0; i < 8; i++) {
      await dismissDrag.moveBy(const Offset(0, 30));
      await tester.pump();
    }
    await dismissDrag.up();
    await tester.pumpAndSettle();

    expect(find.byType(ViewerScreen), findsNothing);

    await stopUi(tester);
  });

  testWidgets(
      'vertical drag-to-dismiss preserves current gallery page across opacity threshold',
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

    final pager = find.byKey(const ValueKey('viewer-pager'));
    Finder ancestorOpacity() => find.ancestor(
          of: pager,
          matching: find.byType(Opacity),
        );

    expect(_imageNamed('one.png'), findsOneWidget);
    await tester.drag(pager, const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(_imageNamed('two.png'), findsOneWidget);
    expect(_imageNamed('one.png'), findsNothing);
    expect(find.text('2 of 3'), findsOneWidget);
    expect(tester.widget<Opacity>(ancestorOpacity()).opacity, 1.0);

    // Drag down past the 0.001 progress threshold.
    final start = tester.getCenter(pager);
    final drag = await tester.startGesture(start);
    await drag.moveBy(const Offset(0, 20));
    await tester.pump();
    await drag.moveBy(const Offset(0, 20));
    await tester.pump();

    expect(tester.widget<Opacity>(ancestorOpacity()).opacity, lessThan(1.0));
    expect(_imageNamed('two.png'), findsOneWidget);
    expect(_imageNamed('one.png'), findsNothing);
    expect(find.text('2 of 3'), findsOneWidget);

    // Release below dismissal threshold and verify page stays on two.png.
    await drag.up();
    await tester.pumpAndSettle();

    expect(tester.widget<Opacity>(ancestorOpacity()).opacity, 1.0);
    expect(_imageNamed('two.png'), findsOneWidget);
    expect(_imageNamed('one.png'), findsNothing);
    expect(find.text('2 of 3'), findsOneWidget);

    await stopUi(tester);
  });
}

class _ProgressiveVaultService extends VaultService {
  _ProgressiveVaultService({
    required super.db,
    required super.gateway,
    required super.metadataGateway,
    required super.session,
    required super.clockFactory,
    super.appDirectory,
    required this.bytesCompleters,
    required this.thumbnails,
    required this.onReadFileBytes,
  });

  final Map<String, Completer<Uint8List>> bytesCompleters;
  final Map<String, ThumbnailEntry> thumbnails;
  final ValueChanged<String> onReadFileBytes;

  @override
  Future<Uint8List> readFileBytes(String nodeId) {
    onReadFileBytes(nodeId);
    return bytesCompleters[nodeId]?.future ?? super.readFileBytes(nodeId);
  }

  @override
  ThumbnailEntry? peekThumbnail(String nodeId) => thumbnails[nodeId];
}
