import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_crypto/block_cipher.dart';
import 'package:orbit/core_crypto/block_crypto.dart';
import 'package:orbit/core_crypto/crypto_worker.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/core_transfer/transfer.dart';
import 'package:orbit/telegram_gateway/fake_gateway.dart';
import 'package:orbit/telegram_gateway/gateway.dart';
import 'package:orbit/vault/metadata_sync.dart';
import 'package:orbit/vault/parity.dart';

Uint8List _bytes(int length, [int seed = 17]) => Uint8List.fromList(
      List<int>.generate(length, (i) => (i * 31 + seed) % 256),
    );

class _RecordingRangeGateway implements TelegramGateway {
  _RecordingRangeGateway(this.inner);

  final TelegramGateway inner;
  final List<({String id, int offset, int limit})> calls = [];

  @override
  Future<String> createVaultChannel() => inner.createVaultChannel();

  @override
  Future<int> captionLengthMax() => inner.captionLengthMax();

  @override
  Future<List<PartRef>> listPartRefs(String uploadId) =>
      inner.listPartRefs(uploadId);

  @override
  Future<PartRef> sendPart(
    String uploadId,
    int partNumber,
    int partCount,
    List<int> bytes,
  ) =>
      inner.sendPart(uploadId, partNumber, partCount, bytes);

  @override
  Future<Uint8List> downloadRange(String remoteFileId, int offset, int limit) {
    calls.add((id: remoteFileId, offset: offset, limit: limit));
    return inner.downloadRange(remoteFileId, offset, limit);
  }
}

HybridClock Function() _clockFactory() {
  var tick = 0;
  return () {
    tick++;
    return HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'worker-test',
    );
  };
}

void main() {
  group('CryptoWorker (forceIsolate: true)', () {
    late CryptoWorker worker;

    setUp(() {
      worker = CryptoWorker.forTesting(forceIsolate: true);
    });

    tearDown(() async {
      await worker.dispose();
    });

    test('encryptPartBlocks matches inline encryptBlock and handles empty file',
        () async {
      final key = _bytes(32, 3);
      const blockSize = 64;
      final plain = _bytes(200, 9);
      final totalBlocks = totalBlocksFor(plain.length, blockSize);

      final workerCipher = await worker.encryptPartBlocks(
        fileKey: key,
        firstBlockIndex: 0,
        totalBlocks: totalBlocks,
        blockSize: blockSize,
        plaintext: plain,
      );

      final expected = BytesBuilder(copy: false);
      final chunks = chunkPlaintext(plain, blockSize);
      for (var i = 0; i < chunks.length; i++) {
        expected.add(encryptBlock(key, i, totalBlocks, chunks[i]));
      }
      expect(workerCipher, expected.takeBytes());

      final emptyCipher = await worker.encryptPartBlocks(
        fileKey: key,
        firstBlockIndex: 0,
        totalBlocks: 1,
        blockSize: blockSize,
        plaintext: Uint8List(0),
      );
      expect(emptyCipher, encryptBlock(key, 0, 1, Uint8List(0)));
    });

    test('decryptRangeBlocks round-trips sparse and contiguous blocks',
        () async {
      final key = _bytes(32, 13);
      const blockSize = 32;
      final plain = _bytes(140, 21);
      final chunks = chunkPlaintext(plain, blockSize);
      final totalBlocks = chunks.length;
      final cipherBlocks = [
        for (var i = 0; i < totalBlocks; i++)
          encryptBlock(key, i, totalBlocks, chunks[i]),
      ];

      final sparse = await worker.decryptRangeBlocks(
        fileKey: key,
        totalBlocks: totalBlocks,
        blockIndices: const [0, 2, 4],
        cipherBlocks: [cipherBlocks[0], cipherBlocks[2], cipherBlocks[4]],
      );
      expect(sparse, [chunks[0], chunks[2], chunks[4]]);

      final all = await worker.decryptRangeBlocks(
        fileKey: key,
        totalBlocks: totalBlocks,
        blockIndices: [for (var i = 0; i < totalBlocks; i++) i],
        cipherBlocks: cipherBlocks,
      );
      expect(all, chunks);
    });

    test('decryptContiguousRun decrypts run and rejects tamper', () async {
      final key = _bytes(32, 29);
      const blockSize = 64;
      final plain = _bytes(280, 41);
      final chunks = chunkPlaintext(plain, blockSize);
      final totalBlocks = chunks.length;
      final fullCipher = await worker.encryptPartBlocks(
        fileKey: key,
        firstBlockIndex: 0,
        totalBlocks: totalBlocks,
        blockSize: blockSize,
        plaintext: plain,
      );

      const stride = blockSize + cipherBlockOverhead;
      final runCipher =
          Uint8List.sublistView(fullCipher, stride, fullCipher.length);
      final decoded = await worker.decryptContiguousRun(
        fileKey: key,
        firstBlockIndex: 1,
        blockCount: totalBlocks - 1,
        totalBlocks: totalBlocks,
        blockSize: blockSize,
        fileSize: plain.length,
        cipherBytes: runCipher,
      );
      expect(decoded, chunks.sublist(1));

      final tampered = Uint8List.fromList(runCipher)..[10] ^= 0xff;
      await expectLater(
        worker.decryptContiguousRun(
          fileKey: key,
          firstBlockIndex: 1,
          blockCount: totalBlocks - 1,
          totalBlocks: totalBlocks,
          blockSize: blockSize,
          fileSize: plain.length,
          cipherBytes: tampered,
        ),
        throwsA(isA<CryptoFailure>()),
      );
    });

    test('verifyPartCipherBlocks throws PartVerificationFailure on tamper',
        () async {
      final key = _bytes(32, 47);
      const blockSize = 64;
      final plain = _bytes(220, 53);
      final totalBlocks = totalBlocksFor(plain.length, blockSize);
      final cipher = await worker.encryptPartBlocks(
        fileKey: key,
        firstBlockIndex: 0,
        totalBlocks: totalBlocks,
        blockSize: blockSize,
        plaintext: plain,
      );

      await worker.verifyPartCipherBlocks(
        cipherBytes: cipher,
        fileKey: key,
        blockSize: blockSize,
        totalBlocks: totalBlocks,
        fileSize: plain.length,
        firstBlock: 0,
        blockCount: totalBlocks,
        allBlocks: true,
        label: 'test part',
      );

      final tampered = Uint8List.fromList(cipher)..[cipher.length - 1] ^= 0x01;
      await expectLater(
        worker.verifyPartCipherBlocks(
          cipherBytes: tampered,
          fileKey: key,
          blockSize: blockSize,
          totalBlocks: totalBlocks,
          fileSize: plain.length,
          firstBlock: 0,
          blockCount: totalBlocks,
          allBlocks: true,
          label: 'test part',
        ),
        throwsA(isA<PartVerificationFailure>()),
      );

      await expectLater(
        worker.verifyPartCipherBlocks(
          cipherBytes: Uint8List.sublistView(cipher, 0, cipher.length - 1),
          fileKey: key,
          blockSize: blockSize,
          totalBlocks: totalBlocks,
          fileSize: plain.length,
          firstBlock: 0,
          blockCount: totalBlocks,
          allBlocks: true,
          label: 'test part',
        ),
        throwsA(isA<PartVerificationFailure>()),
      );
    });

    test('encodeParityStripe matches direct ReedSolomon.encode', () async {
      final shards = [
        for (var i = 0; i < parityGroupSize; i++) _bytes(1024, i * 19 + 5),
      ];
      final direct = const ReedSolomon().encode(shards, parityShardCount);
      final offloaded = await worker.encodeParityStripe(
        shards: shards,
        parityCount: parityShardCount,
      );
      expect(offloaded, direct);
    });

    test('sealMetadataPayload matches DartXchacha20 and round-trips', () async {
      final key = _bytes(32, 61);
      final nonce = _bytes(metadataNonceLength, 71);
      final aad = Uint8List.fromList(utf8.encode('vault-id\x01'));
      final plaintext = Uint8List.fromList(
        utf8.encode(jsonEncode({'t': 'snapshot', 'opCount': 42})),
      );

      final sealed = await worker.sealMetadataPayload(
        key: key,
        nonce: nonce,
        aad: aad,
        plaintext: plaintext,
      );

      final dartBox = const DartXchacha20.poly1305Aead().encryptSync(
        plaintext,
        secretKey: SecretKeyData(key),
        nonce: nonce,
        aad: aad,
      );
      expect(sealed, dartBox.concatenation());

      final opened = defaultBlockCipher.open(
        key: key,
        nonce: Uint8List.sublistView(sealed, 0, metadataNonceLength),
        aad: aad,
        ciphertext: Uint8List.sublistView(sealed, metadataNonceLength),
      );
      expect(opened, plaintext);
    });

    test('supports concurrent requests and restart after dispose', () async {
      final key = _bytes(32, 83);
      const blockSize = 32;
      final inputs = [
        for (var i = 0; i < 6; i++) _bytes(64 + i * 11, i * 17 + 1),
      ];
      final results = await Future.wait([
        for (final plain in inputs)
          worker.encryptPartBlocks(
            fileKey: key,
            firstBlockIndex: 0,
            totalBlocks: totalBlocksFor(plain.length, blockSize),
            blockSize: blockSize,
            plaintext: plain,
          ),
      ]);
      for (var i = 0; i < inputs.length; i++) {
        final decoded = await worker.decryptContiguousRun(
          fileKey: key,
          firstBlockIndex: 0,
          blockCount: totalBlocksFor(inputs[i].length, blockSize),
          totalBlocks: totalBlocksFor(inputs[i].length, blockSize),
          blockSize: blockSize,
          fileSize: inputs[i].length,
          cipherBytes: results[i],
        );
        final builder = BytesBuilder(copy: false);
        for (final chunk in decoded) {
          builder.add(chunk);
        }
        expect(builder.takeBytes(), inputs[i]);
      }

      await worker.dispose();

      final afterRestart = await worker.encodeParityStripe(
        shards: [_bytes(128, 1), _bytes(128, 2)],
        parityCount: 1,
      );
      expect(
        afterRestart,
        const ReedSolomon().encode([_bytes(128, 1), _bytes(128, 2)], 1),
      );
    });
  });

  group('batched downloadRangeFromParts / reassemble', () {
    test('reassemble fetches a multi-block single-part file in one range call',
        () async {
      final fake = FakeGateway();
      final masterKey = _bytes(32, 91);
      final fileKey = _bytes(32, 97);
      final plain = _bytes(500, 101);
      const blockSize = 64;
      const partBlockCount = 16;

      final upload = await uploadFile(
        plaintext: plain,
        fileKey: fileKey,
        wrappingKey: deriveOrbitKey(masterKey, 'filewrap'),
        dedupSecret: deriveOrbitKey(masterKey, 'dedup'),
        blockSize: blockSize,
        partBlockCount: partBlockCount,
        uploadId: 'batched-single',
        nodeId: 'node-1',
        gateway: fake,
        clockFactory: _clockFactory(),
      );
      expect(upload.parts, hasLength(1));
      expect(upload.version.totalBlocks, 8);

      final recording = _RecordingRangeGateway(fake);
      final back = await reassemble(
        parts: upload.parts,
        version: upload.version,
        fileKey: fileKey,
        gateway: recording,
      );
      expect(back, plain);
      expect(recording.calls, hasLength(1));
      expect(recording.calls.single.offset, 0);
      expect(recording.calls.single.limit, upload.parts.single.size);

      // Single-block range still fetches only that one block.
      recording.calls.clear();
      final slice = await downloadRangeFromParts(
        parts: upload.parts,
        version: upload.version,
        fileKey: fileKey,
        gateway: recording,
        start: 0,
        length: 10,
      );
      expect(slice, plain.sublist(0, 10));
      expect(recording.calls, hasLength(1));
      expect(recording.calls.single.offset, 0);
      expect(recording.calls.single.limit, blockSize + cipherBlockOverhead);
    });

    test('multi-part reassemble batches once per part', () async {
      final fake = FakeGateway();
      final masterKey = _bytes(32, 103);
      final fileKey = _bytes(32, 107);
      final plain = _bytes(500, 109);
      const blockSize = 64;
      const partBlockCount = 3;

      final upload = await uploadFile(
        plaintext: plain,
        fileKey: fileKey,
        wrappingKey: deriveOrbitKey(masterKey, 'filewrap'),
        dedupSecret: deriveOrbitKey(masterKey, 'dedup'),
        blockSize: blockSize,
        partBlockCount: partBlockCount,
        uploadId: 'batched-multi',
        nodeId: 'node-2',
        gateway: fake,
        clockFactory: _clockFactory(),
      );
      expect(upload.parts, hasLength(3));
      expect(upload.version.totalBlocks, 8);

      final recording = _RecordingRangeGateway(fake);
      final back = await reassemble(
        parts: upload.parts,
        version: upload.version,
        fileKey: fileKey,
        gateway: recording,
      );
      expect(back, plain);
      expect(recording.calls, hasLength(3));
      expect(
        recording.calls.map((c) => c.limit).toList(),
        upload.parts.map((p) => p.size).toList(),
      );
    });
  });

  group('MetadataSync byte compatibility', () {
    test('defaultBlockCipher and DartXchacha20 are mutually readable',
        () async {
      final metadataKey = _bytes(32, 11);
      final snapshotKey = _bytes(32, 22);
      const vaultId = 'compat-vault';
      final aad = Uint8List.fromList([
        ...utf8.encode(vaultId),
        metadataFormatVersion,
      ]);
      const dartCipher = DartXchacha20.poly1305Aead();
      final gateway = InMemoryMetadataGateway();

      // Seed one op encrypted by pure-Dart DartXchacha20.
      final opJson = {
        't': 'op',
        'id': 'op-legacy',
        'k': OpKind.createFolder.index,
        'node': 'node-legacy',
        'device': 'dev-old',
        'clock': [1700000000001, 1, 'dev-old'],
        'name': 'Legacy',
      };
      final legacyBox = dartCipher.encryptSync(
        utf8.encode(jsonEncode(opJson)),
        secretKey: SecretKeyData(metadataKey),
        nonce: List<int>.filled(metadataNonceLength, 7),
        aad: aad,
      );
      await gateway.postMessage(legacyBox.concatenation());

      final sync = MetadataSync(
        gateway: gateway,
        metadataKey: metadataKey,
        snapshotKey: snapshotKey,
        vaultId: vaultId,
        random: Random(42),
      );
      final ops = await sync.loadOps();
      expect(ops, hasLength(1));
      expect(ops.single.id, 'op-legacy');
      expect(ops.single.name, 'Legacy');

      // Append op + save snapshot via MetadataSync (defaultBlockCipher).
      await sync.appendOp(
        const OrbitOp(
          id: 'op-new',
          clock: HybridClock(
            physicalMillis: 1700000000002,
            counter: 2,
            deviceId: 'dev-new',
          ),
          deviceId: 'dev-new',
          kind: OpKind.createFolder,
          nodeId: 'node-new',
          name: 'New',
        ),
      );
      await sync.saveSnapshot(
        const VaultSnapshot(
          nodes: [],
          versions: [],
          opCount: 2,
          appliedOpIds: ['op-legacy', 'op-new'],
        ),
      );

      final messages = await gateway.loadMessages();
      expect(messages, hasLength(3));

      // Verify pure-Dart DartXchacha20 decrypts MetadataSync's new op & snap.
      final newOpBox = SecretBox.fromConcatenation(
        messages[1],
        nonceLength: metadataNonceLength,
        macLength: metadataMacLength,
      );
      final newOpDecoded = jsonDecode(
        utf8.decode(
          dartCipher.decryptSync(
            newOpBox,
            secretKey: SecretKeyData(metadataKey),
            aad: aad,
          ),
        ),
      ) as Map<String, dynamic>;
      expect(newOpDecoded['id'], 'op-new');

      final snapBox = SecretBox.fromConcatenation(
        messages[2],
        nonceLength: metadataNonceLength,
        macLength: metadataMacLength,
      );
      final snapRaw = Uint8List.fromList(
        dartCipher.decryptSync(
          snapBox,
          secretKey: SecretKeyData(snapshotKey),
          aad: aad,
        ),
      );
      final snapJsonBytes = isSnapshotMagic(snapRaw)
          ? gzip.decode(snapRaw.sublist(snapshotGzipMagic.length))
          : snapRaw;
      final snapDecoded =
          jsonDecode(utf8.decode(snapJsonBytes)) as Map<String, dynamic>;
      expect(snapDecoded['t'], 'snapshot');
      expect(snapDecoded['opCount'], 2);
      expect(snapDecoded['appliedOps'], ['op-legacy', 'op-new']);

      // Verify MetadataSync also handles wrong-key/corrupt message cleanly.
      final badGateway = InMemoryMetadataGateway();
      await badGateway.postMessage(Uint8List(12));
      final badSync = MetadataSync(
        gateway: badGateway,
        metadataKey: metadataKey,
        snapshotKey: snapshotKey,
        vaultId: vaultId,
      );
      await expectLater(
        badSync.loadOps(),
        throwsA(isA<MetadataFormatError>()),
      );
    });
  });
}
