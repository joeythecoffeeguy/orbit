import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/ui/clean_surfaces.dart';
import 'package:orbit/library/recent_screen.dart';
import 'package:orbit/main.dart';
import 'package:orbit/sharing/share_service.dart';
import 'package:orbit/ui/format.dart';
import 'package:orbit/ui/orbit_icons.dart';
import 'package:path/path.dart' as p;

import 'ui_harness.dart';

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

NodeRow _row(String id, String name, DateTime time) {
  final millis = time.millisecondsSinceEpoch;
  return NodeRow(
    id: id,
    name: name,
    kind: NodeKind.fileNode.index,
    createdPhysical: millis,
    createdCounter: 0,
    createdDevice: 'test',
    updatedPhysical: millis,
    updatedCounter: 0,
    updatedDevice: 'test',
    ext: '.txt',
  );
}

OrbitNode _node(String id, String name, DateTime time) {
  final clock = HybridClock(
    physicalMillis: time.millisecondsSinceEpoch,
    counter: 0,
    deviceId: 'test',
  );
  return OrbitNode(
    id: id,
    parentId: null,
    name: name,
    kind: NodeKind.fileNode,
    createdClock: clock,
    updatedClock: clock,
  );
}

void main() {
  test('recent files group by calendar day, newest first', () {
    final now = DateTime(2026, 12, 14, 12);
    final groups = groupRecentFiles(
      [
        _row('a', 'new.txt', now.subtract(const Duration(hours: 1))),
        _row('b', 'old.txt', now.subtract(const Duration(hours: 3))),
        _row('c', 'yesterday.txt', now.subtract(const Duration(days: 1))),
        _row('d', 'earlier.txt', now.subtract(const Duration(days: 4))),
      ],
    );
    expect(
      groups.map((group) => group.title),
      ['Mon, 14 Dec', 'Sun, 13 Dec', 'Thu, 10 Dec'],
    );
    expect(groups.first.rows.map((row) => row.id), ['a', 'b']);
    expect(groups[1].rows.map((row) => row.id), ['c']);
    expect(groups.last.rows.map((row) => row.id), ['d']);
  });

  testWidgets('recent tab orders by update time and opens the viewer',
      (tester) async {
    final app = await startUi(tester);
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    final today = await app.service.importFile(
      null,
      'today-new.txt',
      utf8.encode('fresh'),
    );
    await app.db.saveNodes([
      _node('today-old', 'today-old.txt', dayStart),
      _node(
        'yesterday',
        'yesterday.txt',
        dayStart.subtract(const Duration(hours: 1)),
      ),
      _node(
        'earlier',
        'earlier.txt',
        dayStart.subtract(const Duration(days: 4)),
      ),
    ]);
    await tester.pumpAndSettle();

    await openRecentTab(tester);
    await tester.pumpAndSettle();

    String labelFor(DateTime day) =>
        formatTimelineDate(day.millisecondsSinceEpoch);
    expect(
      find.byKey(ValueKey('recent-group-${labelFor(dayStart)}')),
      findsOneWidget,
    );
    expect(
      find.byKey(
        ValueKey(
          'recent-group-${labelFor(dayStart.subtract(const Duration(days: 1)))}',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(
        ValueKey(
          'recent-group-${labelFor(dayStart.subtract(const Duration(days: 4)))}',
        ),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('recent-view-toggle')));
    await tester.pumpAndSettle();

    final todayY =
        tester.getTopLeft(find.byKey(ValueKey('recent-file-$today'))).dy;
    final oldY = tester
        .getTopLeft(find.byKey(const ValueKey('recent-file-today-old')))
        .dy;
    final yesterdayY = tester
        .getTopLeft(find.byKey(const ValueKey('recent-file-yesterday')))
        .dy;
    final earlierY =
        tester.getTopLeft(find.byKey(const ValueKey('recent-file-earlier'))).dy;
    expect(todayY, lessThan(oldY));
    expect(oldY, lessThan(yesterdayY));
    expect(yesterdayY, lessThan(earlierY));

    await tester.tap(find.byKey(ValueKey('recent-file-$today')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SelectableText>(find.byType(SelectableText)).data,
      'fresh',
    );

    await stopUi(tester);
  });

  testWidgets('recent empty state browses back to the library', (tester) async {
    await startUi(tester);

    await openRecentTab(tester);
    await tester.pumpAndSettle();
    expect(find.text('No recent files'), findsOneWidget);

    await tester.tap(find.text('Browse Library'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);

    await stopUi(tester);
  });

  testWidgets('recent list groups rows in day cards with size and time',
      (tester) async {
    final app = await startUi(tester, width: 390, height: 700);
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    final id = await app.service.importFile(
      null,
      'today.txt',
      utf8.encode('fresh'),
    );
    await app.db.saveNodes([
      _node(
        'yesterday',
        'yesterday.txt',
        dayStart.subtract(const Duration(hours: 1)),
      ),
    ]);
    await tester.pumpAndSettle();
    await openRecentTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recent-view-toggle')));
    await tester.pumpAndSettle();

    expect(find.byType(CleanSliverCard), findsNWidgets(2));
    expect(
      find.descendant(
        of: find.byType(CleanSliverCard),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Material && widget.type == MaterialType.transparency,
        ),
      ),
      findsWidgets,
    );
    expect(find.textContaining('5 B · '), findsOneWidget);
    expect(find.byKey(ValueKey('recent-menu-$id')), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is OrbitIcon && widget.glyph == OrbitGlyph.more,
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);

    await stopUi(tester);
  });

  testWidgets('recent menu shows details, toggles favorite, and hides a row',
      (tester) async {
    final app = await startUi(tester);
    final id = await app.service.importFile(
      null,
      'notes.txt',
      utf8.encode('hello'),
    );
    await tester.pumpAndSettle();
    await openRecentTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recent-view-toggle')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('recent-menu-$id')));
    await tester.pumpAndSettle();
    expect(find.text('Open with'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('node-action-details')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('node-details-sheet')), findsOneWidget);
    Navigator.of(
      tester.element(find.byKey(const ValueKey('node-details-sheet'))),
    ).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('recent-menu-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-action-history')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('history-screen')), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('recent-menu-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-action-favorite')));
    await _settle(tester);
    expect(find.text('Added to favorites.'), findsOneWidget);
    expect(await app.db.isFavorite(id), isTrue);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('recent-menu-$id')));
    await tester.pumpAndSettle();
    expect(find.text('Remove from favorites'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('node-action-hide')));
    await _settle(tester);
    expect(find.byKey(ValueKey('recent-file-$id')), findsNothing);
    expect(find.text('No recent files'), findsOneWidget);
    expect(await app.db.isHidden(id), isTrue);

    await stopUi(tester);
  });

  testWidgets(
      'recent long-press selection batch favorites, deletes with Undo, and hides',
      (tester) async {
    final app = await startUi(tester);
    final a = await app.service.importFile(
      null,
      'a.txt',
      utf8.encode('a'),
    );
    final b = await app.service.importFile(
      null,
      'b.txt',
      utf8.encode('b'),
    );
    await tester.pumpAndSettle();
    await openRecentTab(tester);
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(ValueKey('recent-file-$a')));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.byKey(ValueKey('select-check-$a')), findsOneWidget);
    expect(find.byKey(const ValueKey('selection-bar')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('selection-select-all')));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('selection-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recent-batch-favorite')));
    await _settle(tester);
    expect(find.text('Added to favorites.'), findsOneWidget);
    expect(await app.db.isFavorite(a), isTrue);
    expect(await app.db.isFavorite(b), isTrue);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(ValueKey('recent-file-$a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-select-all')));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('recent-batch-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Move to Trash?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delete-confirm')));
    await _settle(tester);
    expect(find.text('Moved 2 items to Trash.'), findsOneWidget);
    expect(find.byKey(ValueKey('recent-file-$a')), findsNothing);
    expect(find.byKey(ValueKey('recent-file-$b')), findsNothing);
    await tester.tap(find.text('Undo'));
    await _settle(tester);
    expect(find.byKey(ValueKey('recent-file-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('recent-file-$b')), findsOneWidget);
    expect(await app.service.childrenOf(null), hasLength(2));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(ValueKey('recent-file-$a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('selection-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recent-batch-hide')));
    await _settle(tester);
    expect(find.byKey(ValueKey('recent-file-$a')), findsNothing);
    expect(find.byKey(ValueKey('recent-file-$b')), findsOneWidget);
    expect(await app.db.isHidden(a), isTrue);

    await stopUi(tester);
  });

  testWidgets('recent share confirms plaintext and decrypts to orbit-tmp',
      (tester) async {
    const channel = MethodChannel('orbit/share_out');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    final app = await startUi(tester);
    final id = await app.service.importFile(
      null,
      'notes.txt',
      utf8.encode('hello'),
    );
    await tester.pumpAndSettle();
    await openRecentTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recent-view-toggle')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('recent-menu-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-action-share')));
    await tester.pumpAndSettle();
    expect(find.text('Share outside Orbit?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plaintext-cancel')));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);

    await tester.tap(find.byKey(ValueKey('recent-menu-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-action-share')));
    await tester.pumpAndSettle();
    expect(find.text('Share outside Orbit?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plaintext-confirm')));
    await _settle(tester);
    expect(
      calls.map((call) => call.method).toList(),
      ['cleanupShared', 'shareFiles'],
    );
    final args = calls.last.arguments as Map<Object?, Object?>;
    final paths = (args['paths'] as List<Object?>).cast<String>();
    expect(paths, hasLength(1));
    expect(p.basename(paths.single), 'notes.txt');
    final appDir = ProviderScope.containerOf(
      tester.element(find.byType(OrbitApp)),
      listen: false,
    ).read(appDirectoryProvider);
    expect(
        p.dirname(paths.single), p.join(appDir.path, shareTempDirectoryName));
    final file = File(paths.single);
    expect(file.existsSync(), isTrue);
    expect(file.readAsStringSync(), 'hello');

    await stopUi(tester);
  });

  testWidgets('recent has no filter tabs', (tester) async {
    final app = await startUi(tester);
    final photo = await app.service.importFile(
      null,
      'photo.png',
      utf8.encode('img'),
    );
    await tester.pumpAndSettle();

    await openRecentTab(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('recent-file-$photo')), findsOneWidget);
    expect(find.byKey(const ValueKey('timeline-tab-images')), findsNothing);
    expect(find.byKey(const ValueKey('category-page')), findsNothing);

    await stopUi(tester);
  });
}
