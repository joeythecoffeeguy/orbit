import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sqlcipher_host.dart';

HybridClock _clock() => const HybridClock(
      physicalMillis: 1700000000000,
      counter: 1,
      deviceId: 'parity-db-test',
    );

OrbitNode _node() => OrbitNode(
      id: 'node-1',
      parentId: null,
      name: 'kept.txt',
      kind: NodeKind.fileNode,
      createdClock: _clock(),
      updatedClock: _clock(),
    );

void main() {
  ensureHostSqlCipherForTests();

  test('parity set rows round trip and replace', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);

    await db.saveParitySet(
      versionId: 'version-1',
      k: 4,
      parityCount: 2,
      shardSize: 128,
      totalSize: 300,
      shardPaths: const ['parity/version-1/parity-0.bin'],
    );
    var stored = await db.parityFor('version-1');
    expect(stored, isNotNull);
    expect(stored!.set.k, 4);
    expect(stored.set.parityCount, 2);
    expect(stored.set.shardSize, 128);
    expect(stored.set.totalSize, 300);
    expect(stored.shardPaths, ['parity/version-1/parity-0.bin']);

    await db.saveParitySet(
      versionId: 'version-1',
      k: 4,
      parityCount: 2,
      shardSize: 64,
      totalSize: 300,
      shardPaths: const [
        'parity/version-1/parity-0.bin',
        'parity/version-1/parity-1.bin',
      ],
    );
    stored = await db.parityFor('version-1');
    expect(stored!.set.shardSize, 64);
    expect(stored.shardPaths, [
      'parity/version-1/parity-0.bin',
      'parity/version-1/parity-1.bin',
    ]);
    expect(await db.parityFor('missing'), isNull);
  });

  test('a v1 shaped file migrates to v2 with parity tables empty', () async {
    final dir = await Directory.systemTemp.createTemp('orbit-parity-mig-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/orbit.sqlite');

    final created = OrbitDatabase(NativeDatabase(file));
    await created.saveNode(_node());
    await created.saveVersion(
      FileVersion(
        id: 'version-1',
        nodeId: 'node-1',
        size: 10,
        blockSize: 16,
        partBlockCount: 1,
        totalBlocks: 1,
        wrappedFileKey: Uint8List.fromList(List.generate(56, (i) => i)),
        dedupHash: 'dedup',
        createdClock: _clock(),
      ),
      const [
        PartRef(
          versionId: 'version-1',
          partNumber: 1,
          chatId: 'chat',
          messageId: 1,
          remoteFileId: 'remote-1',
          remoteUniqueId: 'unique-1',
          offset: 0,
          size: 50,
          blockCount: 1,
        ),
      ],
    );
    await created.close();

    // Roll the file back to the exact v1 shape: v1 tables only, no parity
    // tables, user_version 1. Schema v2 is additive, so this is a v1 file.
    final raw = sqlite3.open(file.path);
    raw.execute('DROP TABLE node_tags');
    raw.execute('DROP TABLE node_ocr');
    raw.execute('DROP TABLE favorites');
    raw.execute('DROP TABLE hidden_nodes');
    raw.execute('DROP TABLE recent_searches');
    raw.execute('DROP TABLE playback_positions');
    raw.execute('DROP TABLE parity_shards');
    raw.execute('DROP TABLE parity_sets');
    raw.execute('DROP INDEX IF EXISTS nodes_parent_kind_name');
    raw.execute('DROP INDEX IF EXISTS nodes_kind_updated');
    raw.execute('DROP INDEX IF EXISTS file_versions_node_created');
    raw.execute('DROP INDEX IF EXISTS parts_version_number');
    raw.execute('DROP INDEX IF EXISTS nodes_live_kind_ext');
    raw.execute('DROP INDEX IF EXISTS nodes_live_kind_ext_updated');
    raw.execute('DROP INDEX IF EXISTS file_versions_node_created_size');
    raw.execute('DROP INDEX IF EXISTS nodes_trashed');
    raw.execute('ALTER TABLE nodes DROP COLUMN ext');
    raw.execute('PRAGMA user_version = 1');
    raw.dispose();

    final migrated = OrbitDatabase(NativeDatabase(file));
    expect(migrated.schemaVersion, 7);
    expect(
      (await migrated.childrenOf(null)).map((row) => row.name),
      ['kept.txt'],
    );
    expect(await migrated.ocrFor('node-1'), isNull);
    final version = await migrated.versionWithParts('version-1');
    expect(version!.parts.single.remoteFileId, 'remote-1');
    expect(await migrated.parityFor('version-1'), isNull);
    await migrated.saveParitySet(
      versionId: 'version-1',
      k: 4,
      parityCount: 2,
      shardSize: 50,
      totalSize: 50,
      shardPaths: const ['parity/version-1/parity-0.bin'],
    );
    expect((await migrated.parityFor('version-1'))!.set.shardSize, 50);
    await migrated.close();

    final check = sqlite3.open(file.path);
    final userVersion =
        check.select('PRAGMA user_version').single.values.first as int;
    check.dispose();
    expect(userVersion, 7);
  });
}
