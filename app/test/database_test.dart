import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';

import 'sqlcipher_host.dart';

int _sequence = 0;

HybridClock _clock() {
  _sequence++;
  return HybridClock(
    physicalMillis: 1700000000000 + _sequence,
    counter: _sequence,
    deviceId: 'db-test',
  );
}

OrbitNode _node(
  String id,
  String name, {
  String? parentId,
  NodeKind kind = NodeKind.folder,
}) {
  final clock = _clock();
  return OrbitNode(
    id: id,
    parentId: parentId,
    name: name,
    kind: kind,
    createdClock: clock,
    updatedClock: clock,
  );
}

void main() {
  ensureHostSqlCipherForTests();
  late OrbitDatabase db;

  setUp(() {
    db = OrbitDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  test('children are folders first, then case-insensitive names', () async {
    await db.saveNode(_node('root-z', 'zeta'));
    await db.saveNode(_node('root-a', 'Alpha'));
    await db.saveNode(_node('root-f', 'beta', kind: NodeKind.fileNode));
    await db.saveNode(_node('root-b', 'bravo', kind: NodeKind.fileNode));
    await db.saveNode(_node('hidden', 'gone', parentId: 'root-a'));

    final root = await db.childrenOf(null);
    expect(
      root.map((row) => row.name).toList(),
      ['Alpha', 'zeta', 'beta', 'bravo'],
    );

    final child = await db.childrenOf('root-a');
    expect(child.map((row) => row.name), ['gone']);
  });

  test('search by prefix is case insensitive and skips tombstones', () async {
    await db.saveNode(_node('photos', 'Photos'));
    await db.saveNode(_node('phone', 'phone.txt', kind: NodeKind.fileNode));
    await db.saveNode(_node('memo', 'Memo.txt', kind: NodeKind.fileNode));

    final lower = await db.searchByName('pho');
    expect(lower.map((row) => row.name), ['Photos', 'phone.txt']);

    final upper = await db.searchByName('PHO');
    expect(upper.map((row) => row.name), ['Photos', 'phone.txt']);

    final tombstoned = await db.searchByName('mem');
    expect(tombstoned, hasLength(1));
    final deleted = _node('memo', 'Memo.txt', kind: NodeKind.fileNode)
      ..deletedClock = _clock();
    await db.saveNode(deleted);
    expect(await db.searchByName('mem'), isEmpty);
  });

  test('search doubles quotes instead of changing the query grammar', () async {
    await db.saveNode(_node('quote', 'report"2024'));
    await db.saveNode(_node('apostrophe', "O'Brien"));

    expect(await db.searchByName('report"2'), hasLength(1));
    expect(await db.searchByName("O'Br"), hasLength(1));
  });

  test('FTS follows insert, update, and delete', () async {
    await db.saveNode(_node('camera', 'Camera.bin', kind: NodeKind.fileNode));
    expect(await db.searchByName('cam'), hasLength(1));

    final renamed = _node('camera', 'Video.mp4', kind: NodeKind.fileNode);
    await db.saveNode(renamed);
    expect(await db.searchByName('cam'), isEmpty);
    expect(await db.searchByName('vid'), hasLength(1));

    await db.deleteNode('camera');
    expect(await db.searchByName('vid'), isEmpty);
    expect(await db.childrenOf(null), isEmpty);
  });

  test('version and part refs round trip', () async {
    final version = FileVersion(
      id: 'version-1',
      nodeId: 'file-1',
      size: 100,
      blockSize: 16,
      partBlockCount: 2,
      totalBlocks: 7,
      wrappedFileKey: Uint8List.fromList(List.generate(56, (i) => i)),
      dedupHash: 'dedup',
      createdClock: _clock(),
    );
    final refs = [
      const PartRef(
        versionId: 'version-1',
        partNumber: 2,
        chatId: 'chat',
        messageId: 22,
        remoteFileId: 'remote-2',
        remoteUniqueId: 'unique-2',
        offset: 60,
        size: 56,
        blockCount: 1,
      ),
      const PartRef(
        versionId: 'version-1',
        partNumber: 1,
        chatId: 'chat',
        messageId: 11,
        remoteFileId: 'remote-1',
        remoteUniqueId: 'unique-1',
        offset: 0,
        size: 60,
        blockCount: 1,
      ),
    ];

    await db.saveVersion(version, refs);
    final stored = await db.versionWithParts('version-1');
    expect(stored, isNotNull);
    expect(stored!.version.id, version.id);
    expect(stored.version.wrappedFileKey, version.wrappedFileKey);
    expect(stored.parts.map((p) => p.partNumber), [1, 2]);
    expect(stored.parts.first.remoteFileId, 'remote-1');
  });

  test('a file database keeps its FTS index across close and reopen', () async {
    final dir = await Directory.systemTemp.createTemp('orbit-db-test');
    final file = File('${dir.path}/orbit.sqlite');
    final keyHex =
        databaseKeyFor(Uint8List.fromList(List.generate(32, (i) => i + 1)));
    try {
      final first = OrbitDatabase.at(file, databaseKeyHex: keyHex);
      await first.saveNode(_node('photos', 'Photos'));
      expect(await first.searchByName('pho'), hasLength(1));
      await first.close();

      final reopened = OrbitDatabase.at(file, databaseKeyHex: keyHex);
      final rows = await reopened.searchByName('pho');
      expect(rows.map((row) => row.name), ['Photos']);
      expect(
          (await reopened.childrenOf(null)).map((row) => row.name), ['Photos']);
      await reopened.close();
    } finally {
      await dir.delete(recursive: true);
    }
  }, skip: hostSqlCipherSkipReason);

  test('librarySummary uses indexed extensions and hides trashed subtrees',
      () async {
    HybridClock at(int physical) => HybridClock(
          physicalMillis: physical,
          counter: physical,
          deviceId: 'summary-test',
        );
    OrbitNode node(
      String id,
      String name,
      NodeKind kind, {
      String? parentId,
      int physical = 1,
      bool deleted = false,
    }) {
      final clock = at(physical);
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

    await db.saveNodes([
      node('photos', 'Photos', NodeKind.folder),
      node('img', 'Sunset.PNG', NodeKind.fileNode,
          parentId: 'photos', physical: 2),
      node('doc', 'Plan.TXT', NodeKind.fileNode,
          parentId: 'photos', physical: 3),
      node('clip', 'clip.mp4', NodeKind.fileNode, physical: 4),
      node('fake-folder', 'folder.png', NodeKind.folder, physical: 5),
      node('trashed', 'Old', NodeKind.folder, physical: 6, deleted: true),
      node('hidden', 'hidden.jpg', NodeKind.fileNode,
          parentId: 'trashed', physical: 7),
      node('nested-folder', 'Nested', NodeKind.folder,
          parentId: 'trashed', physical: 8),
      node('deep', 'deep.pdf', NodeKind.fileNode,
          parentId: 'nested-folder', physical: 9),
      node('apk', 'app.apk', NodeKind.fileNode, physical: 10),
    ]);

    await db.saveVersion(
      FileVersion(
        id: 'v-clip',
        nodeId: 'clip',
        size: 123,
        blockSize: 16,
        partBlockCount: 1,
        totalBlocks: 1,
        wrappedFileKey: Uint8List(56),
        dedupHash: 'h-clip',
        createdClock: at(10),
      ),
      const [],
    );
    await db.saveVersion(
      FileVersion(
        id: 'v-apk',
        nodeId: 'apk',
        size: 456,
        blockSize: 16,
        partBlockCount: 1,
        totalBlocks: 1,
        wrappedFileKey: Uint8List(56),
        dedupHash: 'h-apk',
        createdClock: at(11),
      ),
      const [],
    );

    final summary = await db.librarySummary();
    expect(summary.files, 4);
    expect(summary.folders, 2);
    expect(summary.images, 1);
    expect(summary.videos, 1);
    expect(summary.documents, 1);
    expect(summary.other, 1);
    expect(summary.apps, 1);
    expect(summary.videosBytes, 123);
    expect(summary.appsBytes, 456);
    expect(summary.otherBytes, 456);

    final children = await db.childrenPageWithMeta(
      null,
      limit: 10,
      afterKindNameId: null,
    );
    final photos = children.singleWhere((entry) => entry.row.id == 'photos');
    expect(photos.childCount, 2);
    expect(photos.size, isNull);
    final clip = children.singleWhere((entry) => entry.row.id == 'clip');
    expect(clip.size, 123);
    expect(clip.childCount, isNull);
  });

  test('recent files keep searching past a full page of trashed files',
      () async {
    HybridClock clock(int physical) => HybridClock(
          physicalMillis: physical,
          counter: physical,
          deviceId: 'recent-test',
        );
    final nodes = <OrbitNode>[
      OrbitNode(
        id: 'trash',
        parentId: null,
        name: 'Trash',
        kind: NodeKind.folder,
        createdClock: clock(1),
        updatedClock: clock(1),
        deletedClock: clock(5000),
      ),
      OrbitNode(
        id: 'ancient',
        parentId: null,
        name: 'ancient.txt',
        kind: NodeKind.fileNode,
        createdClock: clock(1000),
        updatedClock: clock(1000),
      ),
      for (var i = 0; i < 1005; i++)
        OrbitNode(
          id: 'hidden-$i',
          parentId: 'trash',
          name: 'hidden-$i.txt',
          kind: NodeKind.fileNode,
          createdClock: clock(2000 + i),
          updatedClock: clock(2000 + i),
        ),
    ];
    await db.saveNodes(nodes);
    final recent = await db.watchRecentFiles().first;
    expect(recent.map((row) => row.id), ['ancient']);
  });

  test('bounded search caps broad prefixes and keeps selective order',
      () async {
    for (var i = 0; i < 6; i++) {
      await db.saveNode(
        _node('file-$i', 'alpha-$i.txt', kind: NodeKind.fileNode),
      );
    }
    await db.saveNode(_node('only', 'alphabet.txt', kind: NodeKind.fileNode));
    final all = await db.searchByName('alpha');
    expect(all, hasLength(7));
    final capped = await db.searchByName('alpha', limit: 3);
    expect(capped, hasLength(3));
    expect(
      capped.map((row) => row.name),
      all.take(3).map((row) => row.name),
    );
    final selective = await db.searchByName('alphab', limit: 10);
    expect(selective.map((row) => row.name), ['alphabet.txt']);
  });

  test('latest size follows the full hybrid clock when physical times tie',
      () async {
    const clock = HybridClock(
      physicalMillis: 1700000000000,
      counter: 1,
      deviceId: 'size-test',
    );
    await db.saveNode(
      OrbitNode(
        id: 'sized',
        parentId: null,
        name: 'sized.bin',
        kind: NodeKind.fileNode,
        createdClock: clock,
        updatedClock: clock,
      ),
    );
    for (final entry in [(1, 100), (2, 200)]) {
      await db.saveVersion(
        FileVersion(
          id: 'v-${entry.$1}',
          nodeId: 'sized',
          size: entry.$2,
          blockSize: 16,
          partBlockCount: 1,
          totalBlocks: 1,
          wrappedFileKey: Uint8List(56),
          dedupHash: 'h-${entry.$1}',
          createdClock: HybridClock(
            physicalMillis: 1700000000000,
            counter: entry.$1,
            deviceId: 'size-test',
          ),
        ),
        const [],
      );
    }
    final sizes = await db.watchLatestSizesOf(const ['sized']).first;
    expect(sizes, {'sized': 200});
  });

  test('chunked IN queries handle more than 500 ids', () async {
    const total = 520;
    final parentIds = <String>[];
    final fileIds = <String>[];
    final nodes = <OrbitNode>[];
    for (var i = 0; i < total; i++) {
      final pid = 'folder-$i';
      final fid = 'file-$i';
      parentIds.add(pid);
      fileIds.add(fid);
      nodes.add(_node(pid, 'Folder $i'));
      nodes.add(
          _node(fid, 'file-$i.txt', parentId: pid, kind: NodeKind.fileNode));
    }
    await db.saveNodes(nodes);
    for (var i = 0; i < total; i++) {
      await db.saveVersion(
        FileVersion(
          id: 'ver-$i',
          nodeId: fileIds[i],
          size: i + 1,
          blockSize: 16,
          partBlockCount: 1,
          totalBlocks: 1,
          wrappedFileKey: Uint8List(56),
          dedupHash: 'hash-$i',
          createdClock: _clock(),
        ),
        const [],
      );
      await db.upsertTags(
        fileIds[i],
        [(tag: 'batch', source: 'user', createdAt: i)],
      );
    }

    final counts = await db.watchChildCountsOf(parentIds).first;
    expect(counts, hasLength(total));
    expect(counts['folder-0'], 1);
    expect(counts['folder-519'], 1);

    final sizes = await db.watchLatestSizesOf(fileIds).first;
    expect(sizes, hasLength(total));
    expect(sizes['file-0'], 1);
    expect(sizes['file-519'], 520);

    final tags = await db.tagsForNodes(fileIds);
    expect(tags, hasLength(total));
    expect(tags.first.nodeId, 'file-0');
  });

  test('ancestorNodesFor walks deep chains past 32 levels', () async {
    const depth = 35;
    final nodes = <OrbitNode>[
      for (var i = 0; i < depth; i++)
        _node(
          'deep-$i',
          'Folder $i',
          parentId: i == 0 ? null : 'deep-${i - 1}',
        ),
    ];
    await db.saveNodes(nodes);

    final ancestors = await db.ancestorNodesFor(['deep-${depth - 1}']);
    expect(ancestors, hasLength(depth));
    expect(ancestors.keys, contains('deep-0'));
    expect(ancestors.keys, contains('deep-${depth - 1}'));
  });

  test('ancestorNodesFor terminates on cyclic parent links', () async {
    await db.saveNodes([
      _node('cycle-a', 'A', parentId: 'cycle-b'),
      _node('cycle-b', 'B', parentId: 'cycle-a'),
    ]);

    final ancestors = await db.ancestorNodesFor(['cycle-a']);
    expect(ancestors.keys, unorderedEquals(['cycle-a', 'cycle-b']));
  });

  test('toggleFavorite flips state and jobById returns matching row', () async {
    await db.saveNode(_node('fav', 'fav.txt', kind: NodeKind.fileNode));
    expect(await db.isFavorite('fav'), isFalse);
    expect(await db.toggleFavorite('fav', createdAt: 100), isTrue);
    expect(await db.isFavorite('fav'), isTrue);
    expect(await db.toggleFavorite('fav', createdAt: 200), isFalse);
    expect(await db.isFavorite('fav'), isFalse);

    expect(await db.jobById('missing'), isNull);
    const row = JobRow(
      id: 'job-1',
      kind: 'upload',
      state: 0,
      payload: '{}',
      attempts: 0,
      nextRunAt: 0,
      createdAt: 10,
      updatedAt: 10,
    );
    await db.saveJob(row);
    expect(
      await db.jobById('job-1'),
      row.copyWith(priority: const Value(0), staging: const Value(0)),
    );
  });
}
