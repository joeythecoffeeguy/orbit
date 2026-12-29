import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/main.dart';
import 'package:orbit/ui/format.dart';

import 'sqlcipher_host.dart';
import 'ui_harness.dart';

int _sequence = 0;

HybridClock _clock() {
  _sequence++;
  return HybridClock(
    physicalMillis: 1700000000000 + _sequence,
    counter: _sequence,
    deviceId: 'paging-test',
  );
}

OrbitNode _node(
  String id,
  String name, {
  String? parentId,
  NodeKind kind = NodeKind.folder,
  bool deleted = false,
}) {
  final clock = _clock();
  final node = OrbitNode(
    id: id,
    parentId: parentId,
    name: name,
    kind: kind,
    createdClock: clock,
    updatedClock: clock,
  );
  if (deleted) node.deletedClock = _clock();
  return node;
}

Future<void> _until(bool Function() check) async {
  for (var i = 0; i < 200 && !check(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  if (!check()) fail('condition was not met in time');
}

void main() {
  ensureHostSqlCipherForTests();

  group('childrenPage', () {
    late OrbitDatabase db;

    setUp(() {
      db = OrbitDatabase.memory();
    });

    tearDown(() async {
      await db.close();
    });

    // Folders first, then case-sensitive (binary) names, then id.
    const expectedIds = [
      'f-alpha',
      'f-beta',
      'f-zeta',
      'file-10',
      'file-apple-cap',
      'file-banana',
      'file-apple-lower',
      'dup-a',
      'dup-b',
      'file-zebra',
    ];

    Future<void> seedMixedFolder() async {
      await db.saveNode(_node('parent', 'parent'));
      await db.saveNode(_node('f-zeta', 'zeta', parentId: 'parent'));
      await db.saveNode(_node('f-alpha', 'Alpha', parentId: 'parent'));
      await db.saveNode(_node('f-beta', 'Beta', parentId: 'parent'));
      await db.saveNode(
        _node('file-zebra', 'zebra.txt',
            parentId: 'parent', kind: NodeKind.fileNode),
      );
      await db.saveNode(
        _node('dup-b', 'dup.txt', parentId: 'parent', kind: NodeKind.fileNode),
      );
      await db.saveNode(
        _node('file-apple-lower', 'apple.txt',
            parentId: 'parent', kind: NodeKind.fileNode),
      );
      await db.saveNode(
        _node('file-banana', 'Banana.txt',
            parentId: 'parent', kind: NodeKind.fileNode),
      );
      await db.saveNode(
        _node('file-apple-cap', 'Apple.txt',
            parentId: 'parent', kind: NodeKind.fileNode),
      );
      await db.saveNode(
        _node('file-10', '10.txt', parentId: 'parent', kind: NodeKind.fileNode),
      );
      await db.saveNode(
        _node('dup-a', 'dup.txt', parentId: 'parent', kind: NodeKind.fileNode),
      );
      await db.saveNode(
        _node(
          'gone',
          '0-gone.txt',
          parentId: 'parent',
          kind: NodeKind.fileNode,
          deleted: true,
        ),
      );
    }

    test('pages are disjoint, ordered, and union to childrenOf', () async {
      await seedMixedFolder();

      final all = await db.childrenOf('parent');
      expect(all.map((row) => row.id).toList(), expectedIds);

      final seen = <String>[];
      String? cursor;
      var pages = 0;
      while (true) {
        final page = await db.childrenPage(
          'parent',
          limit: 3,
          afterKindNameId: cursor,
        );
        pages++;
        if (page.isEmpty) break;
        seen.addAll(page.map((row) => row.id));
        cursor = childrenPageCursorOf(page.last);
        if (pages > 20) fail('paging did not terminate');
      }

      expect(pages, 5);
      expect(seen, expectedIds);
      expect(seen.toSet(), hasLength(seen.length));

      final empty = await db.childrenPage(
        'parent',
        limit: 3,
        afterKindNameId: cursor,
      );
      expect(empty, isEmpty);
    });

    test('a plain row id works as the cursor', () async {
      await seedMixedFolder();

      final page = await db.childrenPage(
        'parent',
        limit: 2,
        afterKindNameId: 'f-beta',
      );
      expect(page.map((row) => row.id).toList(), ['f-zeta', 'file-10']);
    });

    test('root and empty folders page correctly', () async {
      await seedMixedFolder();

      final root = await db.childrenPage(null, limit: 1, afterKindNameId: null);
      expect(root.map((row) => row.id).toList(), ['parent']);

      final afterRoot = await db.childrenPage(
        null,
        limit: 1,
        afterKindNameId: childrenPageCursorOf(root.single),
      );
      expect(afterRoot, isEmpty);

      expect(
        await db.childrenPage('f-alpha', limit: 10, afterKindNameId: null),
        isEmpty,
      );
    });

    test('a non-positive limit is rejected', () async {
      await expectLater(
        db.childrenPage('parent', limit: 0, afterKindNameId: null),
        throwsArgumentError,
      );
    });

    test('watchChildrenPage reloads the first page on insert', () async {
      await seedMixedFolder();

      final emissions = <List<String>>[];
      final sub = db.watchChildrenPage('parent', limit: 3).listen((rows) {
        emissions.add(rows.map((row) => row.id).toList());
      });
      addTearDown(sub.cancel);

      await _until(() => emissions.isNotEmpty);
      expect(emissions.first, ['f-alpha', 'f-beta', 'f-zeta']);

      await db.saveNode(_node('f-aardvark', 'Aardvark', parentId: 'parent'));

      await _until(() => emissions.length >= 2);
      expect(emissions.last, ['f-aardvark', 'f-alpha', 'f-beta']);
    });
  });

  testWidgets('library loads pages on scroll without duplicates',
      (tester) async {
    final app = await startUi(tester);
    await app.db.saveNode(_node('wide', 'Wide'));
    for (var i = 0; i < 250; i++) {
      final padded = i.toString().padLeft(3, '0');
      await app.db.saveNode(
        _node(
          'w$padded',
          'file-$padded.txt',
          parentId: 'wide',
          kind: NodeKind.fileNode,
        ),
      );
    }
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('row-wide')));
    await tester.pumpAndSettle();

    // Only the first page is loaded on open.
    expect(find.byKey(const ValueKey('row-w000')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-w150')), findsNothing);
    expect(find.byKey(const ValueKey('row-w249')), findsNothing);

    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-w100')));
    expect(find.byKey(const ValueKey('row-w100')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-w099')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('row-w099'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const ValueKey('row-w100'))).dy),
    );
    expect(find.byKey(const ValueKey('row-w150')), findsNothing);
    expect(find.byKey(const ValueKey('row-w249')), findsNothing);

    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-w200')));
    expect(find.byKey(const ValueKey('row-w200')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-w199')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('row-w199'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const ValueKey('row-w200'))).dy),
    );

    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-w249')));
    expect(find.byKey(const ValueKey('row-w249')), findsOneWidget);

    // Folder navigation resets paging to the first page.
    await _scrollUpUntil(tester, find.byKey(const ValueKey('crumb-0')));
    await tester.tap(find.byKey(const ValueKey('crumb-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('row-wide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('row-w000')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-w150')), findsNothing);

    await stopUi(tester);
  });

  testWidgets(
      'first-page refresh with Unicode boundary keeps SQLite binary order without duplicates',
      (tester) async {
    final app = await startUi(tester);
    await app.db.saveNode(_node('unicode-wide', 'Unicode'));
    // 99 ASCII files + 1 fullwidth Ａ.txt (U+FF21, UTF-8 EF BC A1) = page 1.
    for (var i = 0; i < 99; i++) {
      final padded = i.toString().padLeft(3, '0');
      await app.db.saveNode(
        _node(
          'u$padded',
          'file-$padded.txt',
          parentId: 'unicode-wide',
          kind: NodeKind.fileNode,
        ),
      );
    }
    await app.db.saveNode(
      _node(
        'u-fullwidth',
        '\uFF21.txt',
        parentId: 'unicode-wide',
        kind: NodeKind.fileNode,
      ),
    );
    // 120 emoji files (U+1F600, UTF-8 F0 9F 98 80) = pages 2 and 3.
    // Under UTF-16 compareTo, 0xD83D < 0xFF21 wrongly sorts emoji before Ａ.
    for (var i = 0; i < 120; i++) {
      final padded = i.toString().padLeft(3, '0');
      await app.db.saveNode(
        _node(
          'u-emoji-$padded',
          '\u{1F600}$padded.txt',
          parentId: 'unicode-wide',
          kind: NodeKind.fileNode,
        ),
      );
    }
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('row-unicode-wide')));
    await tester.pumpAndSettle();

    // Load page 2 (so Ａ.txt and emoji 000..098 are loaded).
    await _scrollDownUntil(
        tester, find.byKey(const ValueKey('row-u-emoji-000')));
    expect(find.byKey(const ValueKey('row-u-fullwidth')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-u-emoji-000')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('row-u-fullwidth'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('row-u-emoji-000'))).dy,
      ),
    );

    // Insert a file on page 1 so Ａ.txt shifts into the retained tail.
    await app.db.saveNode(
      _node(
        'u-new',
        'file-000a.txt',
        parentId: 'unicode-wide',
        kind: NodeKind.fileNode,
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    // Ａ.txt must still appear before 😀000.txt (UTF-8 binary order).
    await _scrollUpUntil(tester, find.byKey(const ValueKey('row-u-fullwidth')));
    await _scrollDownUntil(
        tester, find.byKey(const ValueKey('row-u-emoji-000')));
    expect(find.byKey(const ValueKey('row-u-fullwidth')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-u-emoji-000')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('row-u-fullwidth'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('row-u-emoji-000'))).dy,
      ),
    );

    // Load page 3; _rows.last must be the real SQLite cursor so no duplicates appear.
    await _scrollDownUntil(
        tester, find.byKey(const ValueKey('row-u-emoji-100')));
    expect(find.byKey(const ValueKey('row-u-emoji-099')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-u-emoji-100')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('row-u-emoji-099'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('row-u-emoji-100'))).dy,
      ),
    );

    await _scrollDownUntil(
        tester, find.byKey(const ValueKey('row-u-emoji-119')));
    expect(find.byKey(const ValueKey('row-u-emoji-119')), findsOneWidget);

    await stopUi(tester);
  });

  testWidgets(
      'deleting or moving a page-2 item revalidates retained tail and updates counts and sizes',
      (tester) async {
    final app = await startUi(tester);
    await app.db.saveNode(_node('reval', 'Revalidate'));
    await app.db.saveNode(_node('other', 'Other'));

    // 120 folders (100 on page 1, 20 on page 2).
    for (var i = 0; i < 120; i++) {
      final padded = i.toString().padLeft(3, '0');
      await app.db.saveNode(
        _node('f$padded', 'folder-$padded', parentId: 'reval'),
      );
    }
    await app.db.saveNode(
      _node('f110-child-1', 'one.txt',
          parentId: 'f110', kind: NodeKind.fileNode),
    );

    // 30 files on page 2 (total 150 items in 'reval').
    for (var i = 0; i < 30; i++) {
      final padded = i.toString().padLeft(3, '0');
      await app.db.saveNode(
        _node(
          'x$padded',
          'file-$padded.txt',
          parentId: 'reval',
          kind: NodeKind.fileNode,
        ),
      );
    }
    await app.db.saveVersion(
      FileVersion(
        id: 'ver-x000-1',
        nodeId: 'x000',
        size: 1024,
        blockSize: 1024,
        partBlockCount: 1,
        totalBlocks: 1,
        wrappedFileKey: Uint8List(48),
        dedupHash: 'dedup-x000-1',
        createdClock: _clock(),
      ),
      const [],
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('row-reval')));
    await tester.pumpAndSettle();

    // Load page 2 rows.
    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-x029')));
    expect(find.byKey(const ValueKey('row-x029')), findsOneWidget);

    await _scrollUpUntil(tester, find.byKey(const ValueKey('row-f105')));
    expect(find.byKey(const ValueKey('row-f105')), findsOneWidget);
    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-f110')));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('row-f110')),
        matching: find.textContaining('1 item'),
      ),
      findsOneWidget,
    );
    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-x000')));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('row-x000')),
        matching: find.textContaining(formatBytes(1024)),
      ),
      findsOneWidget,
    );
    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-x010')));
    expect(find.byKey(const ValueKey('row-x010')), findsOneWidget);

    // Mutate page-2 items: delete f105, move x010, add child to f110, update x000 size.
    await app.db.saveNode(
      _node('f105', 'folder-105', parentId: 'reval', deleted: true),
    );
    await app.db.saveNode(
      _node(
        'x010',
        'file-010.txt',
        parentId: 'other',
        kind: NodeKind.fileNode,
      ),
    );
    await app.db.saveNode(
      _node('f110-child-2', 'two.txt',
          parentId: 'f110', kind: NodeKind.fileNode),
    );
    await app.db.saveVersion(
      FileVersion(
        id: 'ver-x000-2',
        nodeId: 'x000',
        size: 4096,
        blockSize: 1024,
        partBlockCount: 1,
        totalBlocks: 4,
        wrappedFileKey: Uint8List(48),
        dedupHash: 'dedup-x000-2',
        createdClock: _clock(),
      ),
      const [],
    );

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    // Deleted and moved page-2 rows must be gone after tail revalidation.
    expect(find.byKey(const ValueKey('row-x010')), findsNothing);
    await _scrollUpUntil(tester, find.byKey(const ValueKey('row-f104')));
    expect(find.byKey(const ValueKey('row-f104')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-f105')), findsNothing);

    // Folder count and file size on page 2 must reflect the fresh DB values.
    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-f110')));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('row-f110')),
        matching: find.textContaining('2 items'),
      ),
      findsOneWidget,
    );
    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-x000')));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('row-x000')),
        matching: find.textContaining(formatBytes(4096)),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('row-x010')), findsNothing);

    await stopUi(tester);
  });

  testWidgets(
      'failed tail revalidation drops stale rows and exposes retryable error',
      (tester) async {
    final db = _FailingTailDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await startUi(
      tester,
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    await db.saveNode(_node('reval-fail', 'RevalFail'));
    for (var i = 0; i < 120; i++) {
      final padded = i.toString().padLeft(3, '0');
      await db.saveNode(
        _node('rf$padded', 'folder-$padded', parentId: 'reval-fail'),
      );
    }
    for (var i = 0; i < 10; i++) {
      final padded = i.toString().padLeft(3, '0');
      await db.saveNode(
        _node(
          'rx$padded',
          'file-$padded.txt',
          parentId: 'reval-fail',
          kind: NodeKind.fileNode,
        ),
      );
    }
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('collection-folders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('row-reval-fail')));
    await tester.pumpAndSettle();

    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-rx009')));
    expect(find.byKey(const ValueKey('row-rx009')), findsOneWidget);

    db.failNextTailRevalidation = true;
    await db.saveNode(
      _node('rf-new', 'folder-000a', parentId: 'reval-fail'),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(db.failedTailCalls, 1);
    expect(find.byKey(const ValueKey('row-rx009')), findsNothing);
    await _scrollDownUntil(
      tester,
      find.byKey(const ValueKey('library-load-more-error')),
    );
    expect(
      find.byKey(const ValueKey('library-load-more-error')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('library-load-more-error')));
    await tester.pumpAndSettle();

    await _scrollDownUntil(tester, find.byKey(const ValueKey('row-rx009')));
    expect(find.byKey(const ValueKey('row-rx009')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('library-load-more-error')),
      findsNothing,
    );

    await stopUi(tester);
  });
}

class _FailingTailDatabase extends OrbitDatabase {
  _FailingTailDatabase(super.executor);

  bool failNextTailRevalidation = false;
  int failedTailCalls = 0;

  @override
  Future<List<ChildPageEntry>> childrenPageWithMeta(
    String? parentId, {
    required int limit,
    required String? afterKindNameId,
  }) async {
    if (failNextTailRevalidation && afterKindNameId != null) {
      failNextTailRevalidation = false;
      failedTailCalls++;
      throw StateError('injected tail revalidation failure');
    }
    return super.childrenPageWithMeta(
      parentId,
      limit: limit,
      afterKindNameId: afterKindNameId,
    );
  }
}

Future<void> _scrollDownUntil(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 30 && !tester.any(finder); attempt++) {
    await tester.drag(
      find.byType(CustomScrollView),
      const Offset(0, -1200),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _scrollUpUntil(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 30 && !tester.any(finder); attempt++) {
    await tester.drag(
      find.byType(CustomScrollView),
      const Offset(0, 1200),
    );
    await tester.pumpAndSettle();
  }
}
