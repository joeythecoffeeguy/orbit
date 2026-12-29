import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_crypto/block_crypto.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/core_transfer/transfer.dart';
import 'package:orbit/telegram_gateway/fake_gateway.dart';
import 'package:orbit/telegram_gateway/gateway.dart';

final _fileKey = Uint8List.fromList(List<int>.generate(32, (i) => i * 3 + 2));
final _masterKey = Uint8List.fromList(List<int>.generate(32, (i) => 200 - i));
final _wrappingKey = deriveOrbitKey(_masterKey, 'filewrap');
final _dedupSecret = deriveOrbitKey(_masterKey, 'dedup');
var _counter = 0;

HybridClock _clock() {
  _counter++;
  return HybridClock(
    physicalMillis: 1700000000000 + _counter,
    counter: _counter,
    deviceId: 'test-device',
  );
}

Uint8List _plain(int length) {
  final random = Random(1234);
  return Uint8List.fromList(
    List<int>.generate(length, (_) => random.nextInt(256)),
  );
}

class _CorruptReadGateway implements TelegramGateway {
  _CorruptReadGateway(this.inner);

  final TelegramGateway inner;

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
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) async {
    final bytes = await inner.downloadRange(remoteFileId, offset, limit);
    if (bytes.isEmpty) return bytes;
    return Uint8List.fromList(bytes)..[0] ^= 0xff;
  }
}

class _WrongGeometryGateway implements TelegramGateway {
  _WrongGeometryGateway(this.inner);

  final TelegramGateway inner;

  @override
  Future<String> createVaultChannel() => inner.createVaultChannel();

  @override
  Future<int> captionLengthMax() => inner.captionLengthMax();

  @override
  Future<List<PartRef>> listPartRefs(String uploadId) async {
    final refs = await inner.listPartRefs(uploadId);
    return [
      for (final ref in refs)
        PartRef(
          versionId: ref.versionId,
          partNumber: ref.partNumber,
          chatId: ref.chatId,
          messageId: ref.messageId,
          remoteFileId: ref.remoteFileId,
          remoteUniqueId: ref.remoteUniqueId,
          offset: ref.offset,
          size: ref.size,
          blockCount: 99,
        ),
    ];
  }

  @override
  Future<PartRef> sendPart(
    String uploadId,
    int partNumber,
    int partCount,
    List<int> bytes,
  ) =>
      inner.sendPart(uploadId, partNumber, partCount, bytes);

  @override
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) =>
      inner.downloadRange(remoteFileId, offset, limit);
}

Future<UploadResult> _upload(
  TelegramGateway gateway,
  Uint8List plain, {
  String uploadId = 'up-1',
}) {
  return uploadFile(
    plaintext: plain,
    fileKey: _fileKey,
    wrappingKey: _wrappingKey,
    dedupSecret: _dedupSecret,
    blockSize: 16,
    partBlockCount: 2,
    uploadId: uploadId,
    nodeId: 'node-1',
    gateway: gateway,
    clockFactory: _clock,
  );
}

void main() {
  test('upload through fake gateway and reassemble byte exact', () async {
    final gateway = FakeGateway();
    final plain = _plain(100);
    final result = await _upload(gateway, plain);
    expect(result.version.size, 100);
    expect(result.version.totalBlocks, 7);
    expect(result.parts.length, 4);
    expect(await gateway.captionLengthMax(), 1024);
    final back = await reassemble(
      parts: result.parts,
      version: result.version,
      fileKey: _fileKey,
      gateway: gateway,
    );
    expect(back, plain);
    final slice = await downloadRangeFromParts(
      parts: result.parts,
      version: result.version,
      fileKey: _fileKey,
      gateway: gateway,
      start: 10,
      length: 20,
    );
    expect(slice, plain.sublist(10, 30));
  });

  test('wrapped key unwraps to file key and dedup matches across keys',
      () async {
    final gateway = FakeGateway();
    final plain = _plain(64);
    final first = await _upload(gateway, plain, uploadId: 'up-dedup-1');
    expect(unwrapFileKey(_wrappingKey, first.version.wrappedFileKey), _fileKey);
    final otherKey = Uint8List.fromList(List<int>.generate(32, (i) => 90 + i));
    final second = await uploadFile(
      plaintext: plain,
      fileKey: otherKey,
      wrappingKey: _wrappingKey,
      dedupSecret: _dedupSecret,
      blockSize: 16,
      partBlockCount: 2,
      uploadId: 'up-dedup-2',
      nodeId: 'node-2',
      gateway: gateway,
      clockFactory: _clock,
    );
    expect(second.version.dedupHash, first.version.dedupHash);
    expect(second.version.wrappedFileKey, isNot(first.version.wrappedFileKey));
  });

  test('empty file round trips', () async {
    final gateway = FakeGateway();
    final result = await _upload(gateway, Uint8List(0));
    final back = await reassemble(
      parts: result.parts,
      version: result.version,
      fileKey: _fileKey,
      gateway: gateway,
    );
    expect(back, isEmpty);
  });

  test('kill after sends then resume with same uploadId, no duplicates',
      () async {
    final gateway = FakeGateway()..failAfterSends = 1;
    final plain = _plain(100);
    await expectLater(
      _upload(gateway, plain),
      throwsA(isA<GatewayFailure>()),
    );
    expect(gateway.storedPartCount, 1);

    gateway.failAfterSends = null;
    final result = await _upload(gateway, plain);
    expect(result.parts.length, 4);
    expect(gateway.storedPartCount, 4);
    final listed = await gateway.listPartRefs('up-1');
    expect(listed.length, 4);
    final back = await reassemble(
      parts: result.parts,
      version: result.version,
      fileKey: _fileKey,
      gateway: gateway,
    );
    expect(back, plain);
  });

  test('resume rejects a corrupt existing part before sending the rest',
      () async {
    final inner = FakeGateway()..failAfterSends = 1;
    final plain = _plain(100);
    await expectLater(
      _upload(inner, plain),
      throwsA(isA<GatewayFailure>()),
    );
    expect(inner.storedPartCount, 1);

    inner.failAfterSends = null;
    await expectLater(
      _upload(_CorruptReadGateway(inner), plain),
      throwsA(isA<GatewayFailure>()),
    );
    expect(inner.storedPartCount, 1);
  });

  test('resume rejects an existing part with mismatched block count', () async {
    final inner = FakeGateway()..failAfterSends = 1;
    final plain = _plain(100);
    await expectLater(
      _upload(inner, plain),
      throwsA(isA<GatewayFailure>()),
    );
    inner.failAfterSends = null;
    await expectLater(
      _upload(_WrongGeometryGateway(inner), plain),
      throwsA(isA<GatewayFailure>()),
    );
    expect(inner.storedPartCount, 1);
  });

  test('duplicate send returns existing ref without storing twice', () async {
    final gateway = FakeGateway();
    final first = await gateway.sendPart('up-x', 1, 2, [1, 2, 3]);
    final again = await gateway.sendPart('up-x', 1, 2, [1, 2, 3]);
    expect(again.remoteFileId, first.remoteFileId);
    expect(gateway.storedPartCount, 1);
  });

  test('flood wait surfaces with waitSeconds 7', () async {
    final gateway = FakeGateway()..floodNextSend = true;
    await expectLater(
      _upload(gateway, _plain(40)),
      throwsA(
        isA<FloodWaitException>().having(
          (e) => e.waitSeconds,
          'waitSeconds',
          7,
        ),
      ),
    );
    // One shot only. The retry succeeds.
    final result = await _upload(gateway, _plain(40));
    expect(result.parts, isNotEmpty);
  });

  test('downloadRangeFromParts rejects negative start and length', () async {
    final gateway = FakeGateway();
    final plain = _plain(64);
    final result = await _upload(gateway, plain);

    await expectLater(
      downloadRangeFromParts(
        parts: result.parts,
        version: result.version,
        fileKey: _fileKey,
        gateway: gateway,
        start: -1,
        length: 10,
      ),
      throwsA(isA<RangeError>()),
    );
    await expectLater(
      downloadRangeFromParts(
        parts: result.parts,
        version: result.version,
        fileKey: _fileKey,
        gateway: gateway,
        start: 0,
        length: -5,
      ),
      throwsA(isA<RangeError>()),
    );
  });
}
