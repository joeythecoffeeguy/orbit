import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/library/category_screen.dart';
import 'package:orbit/viewer/gallery_entry.dart';
import 'package:orbit/viewer/viewer_screen.dart';

import 'ui_harness.dart';

const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

void main() {
  testWidgets('category page and viewer chrome fit 200 percent text',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await startUi(tester, width: 360, height: 900);
    final png = base64Decode(_png);
    await app.service.importFile(null, 'first.png', png);
    final second = await app.service.importFile(null, 'second.png', png);
    await app.service.importFile(null, 'clip.mp4', utf8.encode('video'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (final name in const [
      'images',
      'videos',
      'audio',
      'apps',
      'documents',
      'other',
    ]) {
      expect(find.byKey(ValueKey('category-$name')), findsOneWidget);
    }

    final imagesCard = find.byKey(const ValueKey('category-images'));
    await tester.ensureVisible(imagesCard);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(imagesCard) + const Offset(24, 24));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-title')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-count')), findsNothing);
    final heading = categoryDateHeading(DateTime.now().millisecondsSinceEpoch);
    expect(find.text(heading), findsOneWidget);
    expect(
      find.byKey(ValueKey('category-date-$heading')),
      findsOneWidget,
    );
    expect(find.byKey(ValueKey('category-item-$second')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(ValueKey('category-item-$second')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('viewer-page-indicator')), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.semanticLabel == 'second.png',
      ),
      findsOneWidget,
    );
    final prev = find.byKey(const ValueKey('viewer-prev'));
    final next = find.byKey(const ValueKey('viewer-next'));
    expect(prev, findsOneWidget);
    expect(next, findsOneWidget);

    for (final finder in [
      prev,
      next,
      find.byKey(const ValueKey('viewer-page-indicator')),
      find.byTooltip('Back'),
      find.byTooltip('Delete'),
    ]) {
      final rect = tester.getRect(finder);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
      expect(rect.bottom, lessThanOrEqualTo(900));
    }

    final image = find.byWidgetPredicate(
      (widget) => widget is Image && widget.semanticLabel == 'second.png',
    );
    await tester.tap(image);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(image);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final reset = find.byKey(const ValueKey('viewer-reset-zoom'));
    expect(reset, findsOneWidget);
    expect(tester.getSize(reset).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(reset).height, greaterThanOrEqualTo(48));

    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await stopUi(tester);
  });

  testWidgets('viewer prev and next navigate and announce page changes',
      (tester) async {
    final app = await startUi(tester, width: 390, height: 800);
    final png = base64Decode(_png);
    final entries = <GalleryEntry>[];
    for (final name in const ['one.png', 'two.png', 'three.png']) {
      final id = await app.service.importFile(null, name, png);
      entries.add(GalleryEntry(nodeId: id, name: name));
    }
    await tester.pumpAndSettle();

    final announcements = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
      SystemChannels.accessibility,
      (message) async {
        if (message is Map && message['type'] == 'announce') {
          final data = message['data'];
          if (data is Map && data['message'] is String) {
            announcements.add(data['message'] as String);
          }
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(
        SystemChannels.accessibility,
        null,
      ),
    );
    final semantics = tester.ensureSemantics();

    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ViewerScreen(
            nodeId: entries[0].nodeId,
            name: entries[0].name,
            gallery: entries,
            initialIndex: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 of 3'), findsOneWidget);
    expect(find.bySemanticsLabel('Image 1 of 3, one.png'), findsOneWidget);
    final prev = find.byKey(const ValueKey('viewer-prev'));
    final next = find.byKey(const ValueKey('viewer-next'));
    expect(tester.getSize(prev).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(next).height, greaterThanOrEqualTo(48));
    expect(tester.widget<IconButton>(prev).onPressed, isNull);

    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('2 of 3'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.semanticLabel == 'two.png',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Image 2 of 3, two.png'), findsOneWidget);
    expect(announcements, contains('Image 2 of 3, two.png'));

    await tester.tap(prev);
    await tester.pumpAndSettle();
    expect(find.text('1 of 3'), findsOneWidget);
    expect(announcements, contains('Image 1 of 3, one.png'));
    semantics.dispose();
    await stopUi(tester);
  });

  testWidgets('category wide rows fit a two column grid on phones',
      (tester) async {
    final app = await startUi(tester, width: 390, height: 900);
    await app.service.importFile(null, 'pixel.png', base64Decode(_png));
    await app.service.importFile(null, 'notes.txt', utf8.encode('hello'));
    await tester.pumpAndSettle();
    final rects = <String, Rect>{};
    for (final name in const [
      'images',
      'videos',
      'audio',
      'apps',
      'documents',
      'other',
    ]) {
      final finder = find.byKey(ValueKey('category-$name'));
      expect(finder, findsOneWidget, reason: name);
      rects[name] = tester.getRect(finder);
    }
    expect(rects['images']!.top, rects['videos']!.top);
    expect(rects['audio']!.top, rects['documents']!.top);
    expect(rects['apps']!.top, rects['other']!.top);
    expect(rects['audio']!.top, greaterThan(rects['images']!.top));
    expect(rects['apps']!.top, greaterThan(rects['audio']!.top));
    expect(rects['audio']!.left, rects['images']!.left);
    expect(rects['apps']!.left, rects['images']!.left);
    expect(rects['documents']!.left, rects['videos']!.left);
    expect(rects['other']!.left, rects['videos']!.left);
    expect(rects['videos']!.width, closeTo(rects['images']!.width, 0.1));
    expect(
      rects.values.every((rect) => rect.left >= 16 && rect.right <= 390),
      isTrue,
    );

    final semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel('Images, 1 item. Opens the Images page.'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Videos, 0 items. Opens the Videos page.'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Audio, 0 items. Opens the Audio page.'),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.header == true,
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
    await stopUi(tester);
  });
}
