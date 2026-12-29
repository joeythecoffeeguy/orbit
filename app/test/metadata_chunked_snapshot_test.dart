import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_crypto/block_cipher.dart';
import 'package:orbit/core_crypto/block_crypto.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/vault/metadata_sync.dart';

Uint8List _key(int seed) =>
    Uint8List.fromList(List<int>.generate(32, (i) => (i + seed) % 256));

HybridClock _clock(int tick, [String device = 'dev-chunk']) => HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: device,
    );

OrbitOp _op(String id, int tick, {String? name}) => OrbitOp(
      id: id,
      clock: _clock(tick),
      deviceId: 'dev-chunk',
      kind: OpKind.createFolder,
      nodeId: 'node-$id',
      name: name ?? 'Folder $id',
      parentId: null,
    );

OrbitNode _node(int index, {String? prefix}) => OrbitNode(
      id: '${prefix ?? "n"}-${index.toString().padLeft(5, '0')}',
      parentId: index == 0 ? null : '${prefix ?? "n"}-00000',
      name: 'item-${index.toString().padLeft(5, '0')}-payload.bin',
      kind: index == 0 ? NodeKind.folder : NodeKind.fileNode,
      createdClock: _clock(index + 1),
      updatedClock: _clock(index + 1),
    );

VersionWithParts _versionWithParts(int index, Uint8List wrappingKey) {
  final fileKey = _key(index);
  final versionId = 'version-${index.toString().padLeft(4, '0')}';
  final nodeId = 'n-${index.toString().padLeft(5, '0')}';
  final version = FileVersion(
    id: versionId,
    nodeId: nodeId,
    size: 4096 * (index + 1),
    blockSize: 256 * 1024,
    partBlockCount: 16,
    totalBlocks: 1,
    wrappedFileKey: wrapFileKey(wrappingKey, fileKey),
    dedupHash: sha256Hex(utf8.encode('dedup-$index')),
    createdClock: _clock(index + 1),
  );
  final part = PartRef(
    versionId: versionId,
    partNumber: 1,
    chatId: '-1001234567890',
    messageId: 1000 + index,
    remoteFileId: 'remote-file-id-${index.toString().padLeft(4, '0')}',
    remoteUniqueId: 'remote-unique-id-${index.toString().padLeft(4, '0')}',
    offset: 0,
    size: 4096 * (index + 1) + cipherBlockOverhead,
    blockCount: 1,
  );
  return VersionWithParts(version: version, parts: [part]);
}

Uint8List _aadFor(String vaultId) => Uint8List.fromList([
      ...utf8.encode(vaultId),
      metadataFormatVersion,
    ]);

Uint8List _decryptRaw(
  Uint8List message,
  Uint8List key,
  String vaultId,
) =>
    defaultBlockCipher.open(
      key: key,
      nonce: Uint8List.sublistView(message, 0, metadataNonceLength),
      aad: _aadFor(vaultId),
      ciphertext: Uint8List.sublistView(message, metadataNonceLength),
    );

void main() {
  test('legacy plain JSON snapshot and single op restore alongside new format',
      () async {
    final metadataKey = _key(1);
    final snapshotKey = _key(2);
    const vaultId = 'vault-legacy-mix';
    final gateway = InMemoryMetadataGateway();

    final legacySync = MetadataSync(
      gateway: gateway,
      metadataKey: metadataKey,
      snapshotKey: snapshotKey,
      vaultId: vaultId,
      compressSnapshots: false,
      random: Random(1),
    );
    final modernSync = MetadataSync(
      gateway: gateway,
      metadataKey: metadataKey,
      snapshotKey: snapshotKey,
      vaultId: vaultId,
      random: Random(2),
    );

    await legacySync.appendOp(_op('legacy-1', 1, name: 'Legacy Folder'));
    await legacySync.saveSnapshot(
      VaultSnapshot(
        nodes: [_node(0, prefix: 'legacy')],
        versions: const [],
        opCount: 1,
        appliedOpIds: const ['legacy-1'],
      ),
    );
    final rawLegacy = await gateway.loadMessages();
    final legacySnapPlain = _decryptRaw(rawLegacy[1], snapshotKey, vaultId);
    expect(legacySnapPlain.first, 0x7B);
    expect(isSnapshotMagic(legacySnapPlain), isFalse);

    await modernSync.appendOpsBatch([
      _op('new-2', 2, name: 'Batch A'),
      _op('new-3', 3, name: 'Batch B'),
    ]);
    await modernSync.saveSnapshot(
      VaultSnapshot(
        nodes: [_node(0, prefix: 'legacy'), _node(1, prefix: 'modern')],
        versions: const [],
        opCount: 3,
        appliedOpIds: const ['legacy-1', 'new-2', 'new-3'],
      ),
    );

    final rawAll = await gateway.loadMessages();
    final modernSnapPlain = _decryptRaw(rawAll[3], snapshotKey, vaultId);
    expect(modernSnapPlain.sublist(0, 4), snapshotGzipMagic);
    expect(isSnapshotMagic(modernSnapPlain), isTrue);

    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final result = await modernSync.restoreInto(db);
    expect(result.hasSnapshot, isTrue);
    expect(result.ops, 3);
    expect(result.nodes, 5);
  });

  test('appendOpsBatch handles empty, single, and 25-op batch compaction rules',
      () async {
    final metadataKey = _key(3);
    final snapshotKey = _key(4);
    const vaultId = 'vault-batch-ops';
    final gateway = InMemoryMetadataGateway();
    final sync = MetadataSync(
      gateway: gateway,
      metadataKey: metadataKey,
      snapshotKey: snapshotKey,
      vaultId: vaultId,
      random: Random(3),
    );

    await sync.appendOpsBatch(const []);
    expect(gateway.messageCount, 0);

    await sync.appendOpsBatch([_op('single-0', 0)]);
    expect(gateway.messageCount, 1);
    final singlePlain = jsonDecode(
      utf8.decode(
        _decryptRaw(
            (await gateway.loadMessages()).single, metadataKey, vaultId),
      ),
    ) as Map<String, dynamic>;
    expect(singlePlain['t'], 'op');

    final batch = [for (var i = 1; i <= 25; i++) _op('b-$i', i)];
    await sync.appendOpsBatch(batch);
    expect(gateway.messageCount, 2);

    final batchPlain = jsonDecode(
      utf8.decode(
        _decryptRaw((await gateway.loadMessages())[1], metadataKey, vaultId),
      ),
    ) as Map<String, dynamic>;
    expect(batchPlain['t'], 'ops');
    expect((batchPlain['ops'] as List), hasLength(25));

    final restoredOps = await sync.loadOps();
    expect(restoredOps.map((o) => o.id), [
      'single-0',
      for (var i = 1; i <= 25; i++) 'b-$i',
    ]);

    // Only 24 of 25 ops applied -> batched message MUST be retained.
    final partialApplied = [
      'single-0',
      for (var i = 1; i <= 24; i++) 'b-$i',
    ];
    await sync.saveSnapshot(
      VaultSnapshot(
        nodes: [_node(0)],
        versions: const [],
        opCount: 25,
        appliedOpIds: partialApplied,
      ),
    );
    expect(await sync.compact(), 1); // Only 'single-0' is removed.
    expect(gateway.messageCount, 2);
    expect((await sync.loadOps()), hasLength(25));

    // All 25 ops applied -> batched message and old snapshot are removed.
    final allApplied = [for (var i = 1; i <= 25; i++) 'b-$i'];
    await sync.saveSnapshot(
      VaultSnapshot(
        nodes: [_node(0)],
        versions: const [],
        opCount: 25,
        appliedOpIds: allApplied,
      ),
    );
    expect(await sync.compact(), 2);
    expect(gateway.messageCount, 1);
    expect(await sync.loadOps(), isEmpty);
  });

  test('single gzipped snapshot OZ\\x01\\x00 round-trips cleanly', () async {
    final metadataKey = _key(5);
    final snapshotKey = _key(6);
    const vaultId = 'vault-gzip-single';
    final gateway = InMemoryMetadataGateway();
    final sync = MetadataSync(
      gateway: gateway,
      metadataKey: metadataKey,
      snapshotKey: snapshotKey,
      vaultId: vaultId,
      random: Random(5),
    );
    final wrappingKey = _key(99);
    final snapshot = VaultSnapshot(
      nodes: [for (var i = 0; i < 20; i++) _node(i)],
      versions: [
        for (var i = 1; i <= 5; i++) _versionWithParts(i, wrappingKey)
      ],
      opCount: 20,
      appliedOpIds: [for (var i = 0; i < 20; i++) 'op-$i'],
    );
    await sync.saveSnapshot(snapshot);
    expect(gateway.messageCount, 1);

    final plain = _decryptRaw(
      (await gateway.loadMessages()).single,
      snapshotKey,
      vaultId,
    );
    expect(plain.sublist(0, 4), snapshotGzipMagic);
    expect(isSnapshotMagic(plain), isTrue);

    final loaded = await sync.loadLatestSnapshot();
    expect(loaded, isNotNull);
    expect(loaded!.opCount, 20);
    expect(loaded.nodes, hasLength(20));
    expect(loaded.versions, hasLength(5));
    expect(loaded.appliedOpIds, snapshot.appliedOpIds);
  });

  test('multi-chunk gzipped snapshot OZ\\x02\\x00 round-trips 120 nodes',
      () async {
    final metadataKey = _key(7);
    final snapshotKey = _key(8);
    const vaultId = 'vault-gzip-chunked';
    final gateway = InMemoryMetadataGateway();
    final sync = MetadataSync(
      gateway: gateway,
      metadataKey: metadataKey,
      snapshotKey: snapshotKey,
      vaultId: vaultId,
      maxSnapshotChunkBytes: 2048,
      random: Random(7),
    );
    final wrappingKey = _key(88);
    final nodes = [for (var i = 0; i < 120; i++) _node(i)];
    final versions = [
      for (var i = 1; i <= 119; i++) _versionWithParts(i, wrappingKey),
    ];
    final snapshot = VaultSnapshot(
      nodes: nodes,
      versions: versions,
      opCount: 120,
      appliedOpIds: [for (var i = 0; i < 120; i++) 'op-$i'],
    );

    await sync.saveSnapshot(snapshot);
    final messages = await gateway.loadMessages();
    expect(messages.length, greaterThan(2));

    for (var i = 0; i < messages.length; i++) {
      final plain = _decryptRaw(messages[i], snapshotKey, vaultId);
      expect(plain.sublist(0, 4), snapshotChunkMagic);
      expect(isSnapshotMagic(plain), isTrue);
      final header = ByteData.sublistView(plain, 20, snapshotChunkHeaderBytes);
      expect(header.getUint32(0, Endian.big), i);
      expect(header.getUint32(4, Endian.big), messages.length);
      expect(header.getUint32(8, Endian.big), 120);
      expect(plain.length - snapshotChunkHeaderBytes, lessThanOrEqualTo(2048));
    }

    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final result = await sync.restoreInto(db);
    expect(result.hasSnapshot, isTrue);
    expect(result.nodes, 120);
    expect(result.versions, 119);
    expect(await db.allNodes(), hasLength(120));
    expect(await db.allVersionsWithParts(), hasLength(119));
  });

  test(
      'incomplete mid-crash chunk set falls back and next compaction cleans '
      'up orphaned chunks', () async {
    final metadataKey = _key(9);
    final snapshotKey = _key(10);
    const vaultId = 'vault-crash-chunks';
    final gateway = InMemoryMetadataGateway();
    final sync = MetadataSync(
      gateway: gateway,
      metadataKey: metadataKey,
      snapshotKey: snapshotKey,
      vaultId: vaultId,
      maxSnapshotChunkBytes: 512,
      random: Random(9),
    );
    final wrappingKey = _key(77);

    // Snapshot #1 (complete).
    await sync.saveSnapshot(
      VaultSnapshot(
        nodes: [for (var i = 0; i < 40; i++) _node(i, prefix: 's1')],
        versions: [
          for (var i = 1; i <= 10; i++) _versionWithParts(i, wrappingKey),
        ],
        opCount: 10,
        appliedOpIds: const ['op-1'],
      ),
    );
    final snap1Count = gateway.messageCount;
    expect(snap1Count, greaterThan(1));

    // Snapshot #2 (drop its final chunk to simulate mid-upload crash).
    final beforeSnap2 =
        (await gateway.loadStoredMessages()).map((m) => m.id!).toSet();
    await sync.saveSnapshot(
      VaultSnapshot(
        nodes: [for (var i = 0; i < 40; i++) _node(i, prefix: 's2')],
        versions: [
          for (var i = 1; i <= 15; i++) _versionWithParts(i, wrappingKey),
        ],
        opCount: 20,
        appliedOpIds: const ['op-1', 'op-2'],
      ),
    );
    final snap2Ids = (await gateway.loadStoredMessages())
        .map((m) => m.id!)
        .where((id) => !beforeSnap2.contains(id))
        .toList();
    expect(snap2Ids.length, greaterThan(1));
    await gateway.deleteMessages([snap2Ids.last]);

    // Must gracefully fall back to complete snapshot #1.
    final fallback = await sync.loadLatestSnapshot();
    expect(fallback, isNotNull);
    expect(fallback!.opCount, 10);
    expect(fallback.nodes.first.id, startsWith('s1-'));

    // Concurrent/newer incomplete snapshot #2 is NOT prematurely deleted before
    // a newer complete snapshot lands.
    expect(await sync.compact(), 0);

    // Snapshot #3 completes strictly after snapshot #2's orphaned chunks.
    await sync.saveSnapshot(
      VaultSnapshot(
        nodes: [for (var i = 0; i < 40; i++) _node(i, prefix: 's3')],
        versions: [
          for (var i = 1; i <= 20; i++) _versionWithParts(i, wrappingKey),
        ],
        opCount: 30,
        appliedOpIds: const ['op-1', 'op-2', 'op-3'],
      ),
    );
    final latestBeforeCompact = await sync.loadLatestSnapshot();
    expect(latestBeforeCompact!.opCount, 30);

    final orphanedCount = snap2Ids.length - 1;
    final removed = await sync.compact();
    expect(removed, snap1Count + orphanedCount);

    final afterCompact = await sync.loadLatestSnapshot();
    expect(afterCompact, isNotNull);
    expect(afterCompact!.opCount, 30);
    expect(afterCompact.nodes.first.id, startsWith('s3-'));
  });

  test('chunked snapshot rejects conflicting duplicate header and bytes',
      () async {
    final metadataKey = _key(11);
    final snapshotKey = _key(12);
    const vaultId = 'vault-chunk-conflict';
    final gateway = InMemoryMetadataGateway();
    final sync = MetadataSync(
      gateway: gateway,
      metadataKey: metadataKey,
      snapshotKey: snapshotKey,
      vaultId: vaultId,
    );

    Future<void> postChunk({
      required List<int> id,
      required int index,
      required int count,
      required int opCount,
      required List<int> data,
    }) async {
      final payload = Uint8List(snapshotChunkHeaderBytes + data.length);
      payload.setRange(0, 4, snapshotChunkMagic);
      payload.setRange(4, 20, id);
      final header =
          ByteData.sublistView(payload, 20, snapshotChunkHeaderBytes);
      header.setUint32(0, index, Endian.big);
      header.setUint32(4, count, Endian.big);
      header.setUint32(8, opCount, Endian.big);
      payload.setRange(snapshotChunkHeaderBytes, payload.length, data);
      final sealed = defaultBlockCipher.seal(
        key: snapshotKey,
        nonce: Uint8List(metadataNonceLength)
          ..fillRange(0, metadataNonceLength, index + 1),
        aad: _aadFor(vaultId),
        plaintext: payload,
        prefix: Uint8List(metadataNonceLength)
          ..fillRange(0, metadataNonceLength, index + 1),
      );
      await gateway.postMessage(sealed);
    }

    final snapshotId = List<int>.filled(16, 0xAB);
    await postChunk(
        id: snapshotId, index: 0, count: 2, opCount: 5, data: [1, 2]);
    await postChunk(
        id: snapshotId, index: 1, count: 3, opCount: 5, data: [3, 4]);
    await expectLater(
      sync.loadLatestSnapshot(),
      throwsA(isA<MetadataFormatError>()),
    );
  });

  test('reports gzip compression ratio for a 10,000-node synthetic snapshot',
      () {
    final nodes = <Map<String, Object?>>[
      for (var i = 0; i < 10000; i++)
        {
          'id': 'n-${i.toString().padLeft(5, '0')}',
          'parent': i == 0 ? null : 'n-${(i ~/ 10).toString().padLeft(5, '0')}',
          'name': 'file_${i.toString().padLeft(5, '0')}.jpg',
          'kind': i < 1000 ? 0 : 1,
          'created': [1700000000000 + i, i, 'device-bench'],
          'updated': [1700000000000 + i, i, 'device-bench'],
        },
    ];
    final jsonBytes = utf8.encode(jsonEncode({
      't': 'snapshot',
      'opCount': 10000,
      'nodes': nodes,
      'versions': const <Object?>[],
    }));
    final gzipBytes = gzip.encode(jsonBytes);
    final ratio = jsonBytes.length / gzipBytes.length;
    // ignore: avoid_print
    print(
      'bench snapshot_compress nodes=10000 '
      'raw_bytes=${jsonBytes.length} '
      'gzip_bytes=${gzipBytes.length} '
      'ratio=${ratio.toStringAsFixed(2)}x',
    );
    expect(gzipBytes.length, lessThan(jsonBytes.length));
  });
}
