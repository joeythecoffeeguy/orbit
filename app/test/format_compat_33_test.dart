import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_crypto/block_crypto.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/core_transfer/streaming_upload.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/transfers/transfer_queue.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/metadata_sync.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:path/path.dart' as p;

Uint8List _bytes(int length, int seed) {
  final out = Uint8List(length);
  var state = (seed * 0x9E3779B1) & 0xFFFFFFFF;
  for (var i = 0; i < length; i += 4) {
    state = (state ^ (state << 13)) & 0xFFFFFFFF;
    state = (state ^ (state >> 17)) & 0xFFFFFFFF;
    state = (state ^ (state << 5)) & 0xFFFFFFFF;
    final remaining = length - i;
    for (var j = 0; j < (remaining < 4 ? remaining : 4); j++) {
      out[i + j] = (state >> (j * 8)) & 0xFF;
    }
  }
  return out;
}

class _Harness {
  _Harness({
    required this.root,
    required this.appDirectory,
    required this.db,
    required this.gateway,
    required this.session,
    required this.vault,
    required this.clock,
  });

  final Directory root;
  final Directory appDirectory;
  final OrbitDatabase db;
  final LocalGateway gateway;
  final VaultSession session;
  final VaultService vault;
  final HybridClock Function() clock;
}

Future<_Harness> _openHarness() async {
  final root = Directory.systemTemp.createTempSync('orbit-compat-33-');
  addTearDown(() => root.deleteSync(recursive: true));
  final appDirectory = Directory(p.join(root.path, 'app'))
    ..createSync(recursive: true);
  final dataDirectory = Directory(p.join(root.path, 'data'))
    ..createSync(recursive: true);
  final gateway = await LocalGateway.open(dataDirectory);
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final session = VaultSession.fromMasterKey(
    Uint8List.fromList(List<int>.generate(32, (i) => i + 7)),
  );
  var tick = 0;
  HybridClock clock() {
    tick++;
    return HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'compat-33',
    );
  }

  final vault = VaultService(
    db: db,
    gateway: gateway,
    metadataGateway: LocalMetadataGateway(dataDirectory),
    session: session,
    clockFactory: clock,
    appDirectory: appDirectory,
  );
  return _Harness(
    root: root,
    appDirectory: appDirectory,
    db: db,
    gateway: gateway,
    session: session,
    vault: vault,
    clock: clock,
  );
}

Future<({int statusCode, Uint8List body})> _httpRange(
  String url,
  String range,
) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse(url));
    request.headers.set(HttpHeaders.rangeHeader, range);
    final response = await request.close();
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response) {
      builder.add(chunk);
    }
    return (statusCode: response.statusCode, body: builder.takeBytes());
  } finally {
    client.close(force: true);
  }
}

Future<String> _uploadAndFinalize({
  required _Harness harness,
  required String name,
  required Uint8List bytes,
  required int partBlockCount,
  required String uploadId,
  required String nodeId,
}) async {
  final temp = File(p.join(harness.root.path, 'src-$uploadId.bin'));
  await temp.writeAsBytes(bytes, flush: true);
  try {
    final result = await uploadFileStreaming(
      file: temp,
      size: bytes.length,
      fileKey: Uint8List.fromList(
        List<int>.generate(32, (i) => (i + uploadId.codeUnitAt(0)) & 0xFF),
      ),
      wrappingKey: harness.session.filewrapKey,
      dedupSecret: harness.session.dedupKey,
      blockSize: importBlockSize,
      partBlockCount: partBlockCount,
      uploadId: uploadId,
      nodeId: nodeId,
      skipPartLookupIfFresh: true,
      gateway: harness.gateway,
      clockFactory: harness.clock,
    );
    return harness.vault.finalizeImport(
      parentId: null,
      name: name,
      version: result.version,
      parts: result.parts,
      clock: harness.clock(),
    );
  } finally {
    if (await temp.exists()) await temp.delete();
  }
}

void main() {
  test('reads mixed 4 MiB and 32 MiB part geometries and streams ranges',
      () async {
    final harness = await _openHarness();
    final legacyBytes = _bytes(5 * 1024 * 1024 + 77, 11);
    final wideBytes = _bytes(11 * 1024 * 1024 + 321, 12);

    final legacyId = await _uploadAndFinalize(
      harness: harness,
      name: 'legacy.mp4',
      bytes: legacyBytes,
      partBlockCount: 16,
      uploadId: '00000000000000000000000000000011',
      nodeId: '20000000000000000000000000000011',
    );
    final wideId = await _uploadAndFinalize(
      harness: harness,
      name: 'wide.mp4',
      bytes: wideBytes,
      partBlockCount: 128,
      uploadId: '00000000000000000000000000000012',
      nodeId: '20000000000000000000000000000012',
    );

    final legacyVersion = await harness.db.currentVersionWithParts(legacyId);
    expect(legacyVersion!.parts, hasLength(2));
    final wideVersion = await harness.db.currentVersionWithParts(wideId);
    expect(wideVersion!.version.partBlockCount, 128);
    expect(wideVersion.parts, hasLength(1));
    expect(wideVersion.parts.single.size, greaterThan(10 * 1024 * 1024));

    expect(await harness.vault.readFileBytes(legacyId), legacyBytes);
    expect(await harness.vault.readFileBytes(wideId), wideBytes);

    for (final (nodeId, expected) in [
      (legacyId, legacyBytes),
      (wideId, wideBytes),
    ]) {
      final stream = await harness.vault.openMediaStream(nodeId);
      addTearDown(stream.stop);
      final response = await _httpRange(stream.url, 'bytes=4096-12287');
      expect(response.statusCode, HttpStatus.partialContent);
      expect(response.body, expected.sublist(4096, 12288));
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('reads a 32 MiB bundle stream created by 0.33', () async {
    final harness = await _openHarness();
    final first = _bytes(9 * 1024 * 1024 + 13, 21);
    final second = _bytes(8 * 1024 * 1024 + 29, 22);
    const firstVersionId = 'version-bundle-first';
    const secondVersionId = 'version-bundle-second';
    const firstNodeId = '30000000000000000000000000000001';
    const secondNodeId = '30000000000000000000000000000002';
    final packed = packBundle([
      BundleInput(versionId: firstVersionId, bytes: first),
      BundleInput(versionId: secondVersionId, bytes: second),
    ]);
    final temp = File(p.join(harness.root.path, 'bundle.tmp'));
    await temp.writeAsBytes(packed.bytes, flush: true);
    final clock = harness.clock();
    final upload = await uploadFileStreaming(
      file: temp,
      size: packed.bytes.length,
      fileKey: Uint8List.fromList(List<int>.generate(32, (i) => i + 3)),
      wrappingKey: harness.session.filewrapKey,
      dedupSecret: harness.session.dedupKey,
      blockSize: importBlockSize,
      partBlockCount: 128,
      uploadId: '00000000000000000000000000000021',
      nodeId: '',
      versionId: bundleVersionIdFor('00000000000000000000000000000021'),
      skipPartLookupIfFresh: true,
      gateway: harness.gateway,
      clockFactory: () => clock,
    );
    await temp.delete();
    expect(upload.version.partBlockCount, 128);
    expect(upload.parts, hasLength(1));
    expect(upload.parts.single.size, greaterThan(16 * 1024 * 1024));

    FileVersion memberVersion(
      String id,
      String nodeId,
      int size,
      List<int> bytes,
    ) =>
        FileVersion(
          id: id,
          nodeId: nodeId,
          size: size,
          blockSize: importBlockSize,
          partBlockCount: 128,
          totalBlocks: upload.version.totalBlocks,
          wrappedFileKey: upload.version.wrappedFileKey,
          dedupHash: dedupHash(harness.session.dedupKey, bytes),
          createdClock: clock,
        );
    final members = [
      BundleMember(
        version: memberVersion(
          firstVersionId,
          firstNodeId,
          first.length,
          first,
        ),
        entry: packed.entries[0],
      ),
      BundleMember(
        version: memberVersion(
          secondVersionId,
          secondNodeId,
          second.length,
          second,
        ),
        entry: packed.entries[1],
      ),
    ];
    await harness.db.saveBundle(
      bundleVersion: upload.version,
      bundleParts: upload.parts,
      members: members,
    );
    await harness.db.saveNodes([
      OrbitNode(
        id: firstNodeId,
        parentId: null,
        name: 'first.mp4',
        kind: NodeKind.fileNode,
        createdClock: clock,
        updatedClock: clock,
      ),
      OrbitNode(
        id: secondNodeId,
        parentId: null,
        name: 'second.mp4',
        kind: NodeKind.fileNode,
        createdClock: clock,
        updatedClock: clock,
      ),
    ]);

    expect(await harness.vault.readFileBytes(firstNodeId), first);
    expect(await harness.vault.readFileBytes(secondNodeId), second);
    final stream = await harness.vault.openMediaStream(secondNodeId);
    addTearDown(stream.stop);
    final response = await _httpRange(stream.url, 'bytes=8192-16383');
    expect(response.statusCode, HttpStatus.partialContent);
    expect(response.body, second.sublist(8192, 16384));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('reads and streams a pending local staged file from 0.33', () async {
    final harness = await _openHarness();
    final plain = _bytes(700 * 1024 + 5, 31);
    final fileKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 9));
    const jobId = '40000000000000000000000000000001';
    const nodeId = '40000000000000000000000000000002';
    const versionId = 'version-pending-local';
    final totalBlocks = totalBlocksFor(plain.length, importBlockSize);
    final cipher = BytesBuilder(copy: false);
    for (var index = 0; index < totalBlocks; index++) {
      final start = index * importBlockSize;
      final end = min(start + importBlockSize, plain.length);
      cipher.add(
        encryptBlock(
          fileKey,
          index,
          totalBlocks,
          Uint8List.sublistView(plain, start, end),
        ),
      );
    }
    final stagedDir = Directory(
      p.join(
        harness.appDirectory.path,
        'orbit',
        harness.session.vaultId,
        'staging',
      ),
    )..createSync(recursive: true);
    await File(p.join(stagedDir.path, '$jobId.enc'))
        .writeAsBytes(cipher.takeBytes(), flush: true);

    final clock = harness.clock();
    final version = FileVersion(
      id: versionId,
      nodeId: nodeId,
      size: plain.length,
      blockSize: importBlockSize,
      partBlockCount: 128,
      totalBlocks: totalBlocks,
      wrappedFileKey: wrapFileKey(harness.session.filewrapKey, fileKey),
      dedupHash: dedupHash(harness.session.dedupKey, plain),
      createdClock: clock,
    );
    final part = PartRef(
      versionId: versionId,
      partNumber: 1,
      chatId: pendingUploadChatId,
      messageId: 0,
      remoteFileId: '$localStagedRemotePrefix$jobId',
      remoteUniqueId: '',
      offset: 0,
      size: plain.length + totalBlocks * cipherBlockOverhead,
      blockCount: totalBlocks,
    );
    await harness.db.saveNodeAndVersion(
      OrbitNode(
        id: nodeId,
        parentId: null,
        name: 'pending.mp4',
        kind: NodeKind.fileNode,
        createdClock: clock,
        updatedClock: clock,
      ),
      version,
      [part],
    );

    expect(await harness.vault.readFileBytes(nodeId), plain);
    final stream = await harness.vault.openMediaStream(nodeId);
    addTearDown(stream.stop);
    final response = await _httpRange(stream.url, 'bytes=1000-5000');
    expect(response.statusCode, HttpStatus.partialContent);
    expect(response.body, plain.sublist(1000, 5001));
  });

  test('0.33 encryptedLocal queue job resumes and keeps its existing node',
      () async {
    final harness = await _openHarness();
    final plain = _bytes(300 * 1024 + 9, 41);
    final fileKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 13));
    const jobId = '50000000000000000000000000000001';
    const nodeId = '50000000000000000000000000000002';
    const versionId = 'version-encrypted-local';
    final totalBlocks = totalBlocksFor(plain.length, importBlockSize);
    final cipher = BytesBuilder(copy: false);
    for (var index = 0; index < totalBlocks; index++) {
      final start = index * importBlockSize;
      final end = min(start + importBlockSize, plain.length);
      cipher.add(
        encryptBlock(
          fileKey,
          index,
          totalBlocks,
          Uint8List.sublistView(plain, start, end),
        ),
      );
    }
    final stagingDir = Directory(
      p.join(
        harness.appDirectory.path,
        'orbit',
        harness.session.vaultId,
        'staging',
      ),
    )..createSync(recursive: true);
    await File(p.join(stagingDir.path, '$jobId.enc'))
        .writeAsBytes(cipher.takeBytes(), flush: true);

    final clock = harness.clock();
    final version = FileVersion(
      id: versionId,
      nodeId: nodeId,
      size: plain.length,
      blockSize: importBlockSize,
      partBlockCount: importPartBlockCount,
      totalBlocks: totalBlocks,
      wrappedFileKey: wrapFileKey(harness.session.filewrapKey, fileKey),
      dedupHash: dedupHash(harness.session.dedupKey, plain),
      createdClock: clock,
    );
    final part = PartRef(
      versionId: versionId,
      partNumber: 1,
      chatId: pendingUploadChatId,
      messageId: 0,
      remoteFileId: '$localStagedRemotePrefix$jobId',
      remoteUniqueId: '',
      offset: 0,
      size: plain.length + totalBlocks * cipherBlockOverhead,
      blockCount: totalBlocks,
    );
    await harness.db.saveNodeAndVersion(
      OrbitNode(
        id: nodeId,
        parentId: null,
        name: 'encrypted-local.bin',
        kind: NodeKind.fileNode,
        createdClock: clock,
        updatedClock: clock,
      ),
      version,
      [part],
    );
    await harness.db.saveJob(
      JobRow(
        id: jobId,
        kind: uploadJobKind,
        state: JobState.queued.index,
        payload: jsonEncode({
          'id': jobId,
          'nodeId': nodeId,
          'uploadId': '00000000000000000000000000000051',
          'parentId': null,
          'name': 'encrypted-local.bin',
          'size': plain.length,
          'blockSize': importBlockSize,
          'partBlockCount': importPartBlockCount,
          'totalBlocks': totalBlocks,
          'wrappedFileKey': base64Encode(
            wrapFileKey(harness.session.filewrapKey, fileKey),
          ),
          'dedupHash': null,
          'partsDone': 0,
          'bytesDone': 0,
          'priority': 0,
          'staging': false,
          'stage': 'encryptedLocal',
          'uploadStarted': true,
          'localNodeCommitted': true,
        }),
        attempts: 0,
        nextRunAt: 0,
        createdAt: 1,
        updatedAt: 1,
      ),
    );

    final queue = TransferQueue(
      db: harness.db,
      vault: harness.vault,
      gateway: harness.gateway,
      stagingRoot: stagingDir,
      session: harness.session,
      clockFactory: harness.clock,
      bundleThresholdBytes: null,
    );
    addTearDown(queue.dispose);
    await queue.start();
    for (var attempt = 0; attempt < 200; attempt++) {
      final row = await harness.db.jobById(jobId);
      if (row?.state == JobState.complete.index) break;
      if (row?.state == JobState.failed.index) {
        fail('job failed: ${row!.payload}');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect((await harness.db.jobById(jobId))?.state, JobState.complete.index);
    expect(await harness.vault.readFileBytes(nodeId), plain);
  });

  test('cancelling a migrated 0.33 local staged job removes its pending node',
      () async {
    final harness = await _openHarness();
    const jobId = '60000000000000000000000000000001';
    const nodeId = '60000000000000000000000000000002';
    const versionId = 'version-pending-cancel';
    final fileKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 17));
    final clock = harness.clock();
    final version = FileVersion(
      id: versionId,
      nodeId: nodeId,
      size: 128,
      blockSize: importBlockSize,
      partBlockCount: importPartBlockCount,
      totalBlocks: 1,
      wrappedFileKey: wrapFileKey(harness.session.filewrapKey, fileKey),
      dedupHash: 'dedup',
      createdClock: clock,
    );
    const part = PartRef(
      versionId: versionId,
      partNumber: 1,
      chatId: pendingUploadChatId,
      messageId: 0,
      remoteFileId: '$localStagedRemotePrefix$jobId',
      remoteUniqueId: '',
      offset: 0,
      size: 128 + cipherBlockOverhead,
      blockCount: 1,
    );
    await harness.db.saveNodeAndVersion(
      OrbitNode(
        id: nodeId,
        parentId: null,
        name: 'pending-cancel.bin',
        kind: NodeKind.fileNode,
        createdClock: clock,
        updatedClock: clock,
      ),
      version,
      [part],
    );
    await harness.db.saveJob(
      JobRow(
        id: jobId,
        kind: uploadJobKind,
        state: JobState.queued.index,
        payload: jsonEncode({
          'id': jobId,
          'nodeId': nodeId,
          'uploadId': '00000000000000000000000000000061',
          'parentId': null,
          'name': 'pending-cancel.bin',
          'size': 128,
          'blockSize': importBlockSize,
          'partBlockCount': importPartBlockCount,
          'totalBlocks': 1,
          'wrappedFileKey': base64Encode(
            wrapFileKey(harness.session.filewrapKey, fileKey),
          ),
          'stage': 'encryptedLocal',
          'localNodeCommitted': true,
        }),
        attempts: 0,
        nextRunAt: 0,
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    final stagingDir = Directory(
      p.join(
        harness.appDirectory.path,
        'orbit',
        harness.session.vaultId,
        'staging',
      ),
    )..createSync(recursive: true);
    final queue = TransferQueue(
      db: harness.db,
      vault: harness.vault,
      gateway: harness.gateway,
      stagingRoot: stagingDir,
      session: harness.session,
      clockFactory: harness.clock,
      bundleThresholdBytes: null,
    );
    addTearDown(queue.dispose);
    await queue.cancel(jobId);
    expect(await harness.db.nodeById(nodeId), isNull);
    expect(
      (await harness.db.jobById(jobId))?.state,
      JobState.cancelled.index,
    );
  });

  test('restore drops pending_upload snapshot rows and keeps synced nodes',
      () async {
    final harness = await _openHarness();
    final metadataKey =
        Uint8List.fromList(List<int>.generate(32, (i) => i + 31));
    final snapshotKey =
        Uint8List.fromList(List<int>.generate(32, (i) => i + 53));
    final sync = MetadataSync(
      gateway: InMemoryMetadataGateway(),
      metadataKey: metadataKey,
      snapshotKey: snapshotKey,
      vaultId: harness.session.vaultId,
      random: Random(1),
    );
    final clock = harness.clock();
    final pendingNode = OrbitNode(
      id: '70000000000000000000000000000001',
      parentId: null,
      name: 'pending.bin',
      kind: NodeKind.fileNode,
      createdClock: clock,
      updatedClock: clock,
    );
    final syncedNode = OrbitNode(
      id: '70000000000000000000000000000002',
      parentId: null,
      name: 'synced.bin',
      kind: NodeKind.fileNode,
      createdClock: clock,
      updatedClock: clock,
    );
    final wrappedKey = wrapFileKey(
      harness.session.filewrapKey,
      Uint8List.fromList(List<int>.generate(32, (i) => i + 71)),
    );
    final pendingVersion = FileVersion(
      id: 'version-pending-snap',
      nodeId: pendingNode.id,
      size: 128,
      blockSize: importBlockSize,
      partBlockCount: importPartBlockCount,
      totalBlocks: 1,
      wrappedFileKey: wrappedKey,
      dedupHash: 'pending',
      createdClock: clock,
    );
    final syncedVersion = FileVersion(
      id: 'version-synced-snap',
      nodeId: syncedNode.id,
      size: 256,
      blockSize: importBlockSize,
      partBlockCount: importPartBlockCount,
      totalBlocks: 1,
      wrappedFileKey: wrappedKey,
      dedupHash: 'synced',
      createdClock: clock,
    );
    await sync.saveSnapshot(
      VaultSnapshot(
        nodes: [pendingNode, syncedNode],
        versions: [
          VersionWithParts(
            version: pendingVersion,
            parts: [
              PartRef(
                versionId: pendingVersion.id,
                partNumber: 1,
                chatId: pendingUploadChatId,
                messageId: 0,
                remoteFileId:
                    '${localStagedRemotePrefix}70000000000000000000000000000009',
                remoteUniqueId: '',
                offset: 0,
                size: 128 + cipherBlockOverhead,
                blockCount: 1,
              ),
            ],
          ),
          VersionWithParts(
            version: syncedVersion,
            parts: [
              PartRef(
                versionId: syncedVersion.id,
                partNumber: 1,
                chatId: localChatId,
                messageId: 1,
                remoteFileId: 'remote-synced',
                remoteUniqueId: 'remote-unique-synced',
                offset: 0,
                size: 256 + cipherBlockOverhead,
                blockCount: 1,
              ),
            ],
          ),
        ],
        opCount: 2,
      ),
    );
    final result = await sync.restoreInto(harness.db);
    expect(result.nodes, 1);
    expect(result.versions, 1);
    expect(await harness.db.nodeById(pendingNode.id), isNull);
    expect(await harness.db.nodeById(syncedNode.id), isNotNull);
    expect(await harness.db.currentVersionWithParts(pendingNode.id), isNull);
    expect(await harness.db.currentVersionWithParts(syncedNode.id), isNotNull);
  });
}
