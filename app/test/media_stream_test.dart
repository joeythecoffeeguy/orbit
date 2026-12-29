import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_crypto/block_crypto.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/core_transfer/transfer.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/streaming_server/block_source.dart';
import 'package:orbit/telegram_gateway/fake_gateway.dart';
import 'package:orbit/telegram_gateway/gateway.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/metadata_sync.dart';
import 'package:orbit/vault/recovery_phrase.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';

class _Harness {
  const _Harness({required this.service, required this.gateway});

  final VaultService service;
  final _CountingGateway gateway;
}

Future<_Harness> _harness() async {
  final root = Directory.systemTemp.createTempSync('orbit-media-');
  addTearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  final local = await LocalGateway.open(root);
  final gateway = _CountingGateway(local);
  final metadata = LocalMetadataGateway(root);
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final session = VaultSession.fromMasterKey(
    Uint8List.fromList(List<int>.generate(32, (index) => index + 1)),
  );
  var tick = 0;
  HybridClock clock() {
    tick++;
    return HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'media-test',
    );
  }

  return _Harness(
    service: VaultService(
      db: db,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clock,
    ),
    gateway: gateway,
  );
}

Future<_Response> _get(String url, {String? range}) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl('GET', Uri.parse(url));
    if (range != null) {
      request.headers.set(HttpHeaders.rangeHeader, range);
    }
    final response = await request.close();
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response) {
      builder.add(chunk);
    }
    return _Response(
      statusCode: response.statusCode,
      headers: response.headers,
      body: builder.takeBytes(),
    );
  } finally {
    client.close(force: true);
  }
}

void main() {
  test('openMediaStream serves byte ranges and fetches only overlapping blocks',
      () async {
    final harness = await _harness();
    final plain = Uint8List.fromList(
      List<int>.generate(
        importBlockSize + 4096,
        (index) => (index * 17 + 3) % 256,
      ),
    );
    final nodeId = await harness.service.importFile(null, 'clip.mp4', plain);
    final handle = await harness.service.openMediaStream(nodeId);
    addTearDown(handle.stop);

    expect(handle.contentType, 'video/mp4');
    expect(handle.url, startsWith('http://127.0.0.1:'));

    harness.gateway.reads.clear();
    final first = await _get(handle.url, range: 'bytes=0-9');
    expect(first.statusCode, 206);
    expect(first.body, plain.sublist(0, 10));
    expect(first.headers.contentType?.mimeType, 'video/mp4');
    expect(
      first.headers.value(HttpHeaders.contentRangeHeader),
      'bytes 0-9/${plain.length}',
    );
    expect(harness.gateway.reads, hasLength(1));
    expect(harness.gateway.reads.single.offset, 0);
    expect(
      harness.gateway.reads.single.limit,
      importBlockSize + cipherBlockOverhead,
    );

    const start = importBlockSize + 10;
    const end = importBlockSize + 73;
    harness.gateway.reads.clear();
    final second = await _get(handle.url, range: 'bytes=$start-$end');
    expect(second.statusCode, 206);
    expect(second.body, plain.sublist(start, end + 1));
    expect(
      second.headers.value(HttpHeaders.contentRangeHeader),
      'bytes $start-$end/${plain.length}',
    );
    expect(harness.gateway.reads, hasLength(1));
    expect(
      harness.gateway.reads.single.offset,
      importBlockSize + cipherBlockOverhead,
    );
    expect(
      harness.gateway.reads.single.limit,
      4096 + cipherBlockOverhead,
    );

    // Re-reading the same range is served from the plaintext block cache
    // with no gateway call and no second decrypt.
    harness.gateway.reads.clear();
    final cached = await _get(handle.url, range: 'bytes=$start-$end');
    expect(cached.statusCode, 206);
    expect(cached.body, plain.sublist(start, end + 1));
    expect(harness.gateway.reads, isEmpty);

    await handle.stop();
    Object? failure;
    try {
      await _get(handle.url);
    } on Object catch (error) {
      failure = error;
    }
    expect(failure, isNotNull);
    await handle.stop();
  });

  test('openMediaStream serves audio with its content type', () async {
    final harness = await _harness();
    final bytes = Uint8List.fromList(List<int>.generate(500, (i) => i % 256));
    final nodeId = await harness.service.importFile(null, 'track.mp3', bytes);
    final handle = await harness.service.openMediaStream(nodeId);
    addTearDown(handle.stop);

    expect(handle.contentType, 'audio/mpeg');
    final response = await _get(handle.url, range: 'bytes=10-59');
    expect(response.statusCode, 206);
    expect(response.headers.contentType?.mimeType, 'audio/mpeg');
    expect(response.body, bytes.sublist(10, 60));
  });

  test('media content types follow the file extension', () {
    const expected = <String, String>{
      'clip.mp4': 'video/mp4',
      'clip.M4V': 'video/mp4',
      'clip.mov': 'video/quicktime',
      'clip.webm': 'video/webm',
      'clip.mkv': 'video/x-matroska',
      'clip.3gp': 'video/3gpp',
      'clip.ts': 'video/mp2t',
      'clip.flv': 'video/x-flv',
      'clip.avi': 'video/x-msvideo',
      'clip.wmv': 'video/x-ms-wmv',
      'clip.mpg': 'video/mpeg',
      'clip.ogv': 'video/ogg',
      'track.mka': 'audio/x-matroska',
      'track.amr': 'audio/amr',
      'track.mp3': 'audio/mpeg',
      'track.m4a': 'audio/mp4',
      'track.aac': 'audio/aac',
      'track.wav': 'audio/wav',
      'track.ogg': 'audio/ogg',
      'track.opus': 'audio/ogg',
      'track.flac': 'audio/flac',
    };
    expected.forEach((name, type) {
      expect(mediaContentTypeFor(name), type, reason: name);
    });
    expect(mediaContentTypeFor('notes.txt'), isNull);
    expect(mediaContentTypeFor('no extension'), isNull);
  });

  test('openMediaStream rejects a missing node', () async {
    final harness = await _harness();
    await expectLater(
      harness.service.openMediaStream('missing-node'),
      throwsA(isA<VaultServiceException>()),
    );
  });

  test('restored vault streams every range of a multi-part video', () async {
    final masterKey = generateMasterKey(random: Random(5));
    final session = VaultSession.fromMasterKey(masterKey);
    final dbA = OrbitDatabase.memory();
    final dbB = OrbitDatabase.memory();
    addTearDown(() async {
      await dbA.close();
      await dbB.close();
    });
    final metadata = InMemoryMetadataGateway();
    final gateway = FakeGateway();
    var tick = 0;
    HybridClock clock() {
      tick++;
      return HybridClock(
        physicalMillis: 1700000000000 + tick,
        counter: tick,
        deviceId: 'restore-video-test',
      );
    }

    final serviceA = VaultService(
      db: dbA,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clock,
    );
    final plain = Uint8List.fromList(
      List<int>.generate(
        9 * 1024 * 1024 + 123,
        (i) => (i * 31 + 7) % 256,
      ),
    );
    final nodeId = await serviceA.importFile(null, 'clip.mp4', plain);

    final restored = await MetadataSync(
      gateway: metadata,
      metadataKey: session.metadataKey,
      snapshotKey: session.snapshotKey,
      vaultId: session.vaultId,
      random: Random(77),
    ).restoreInto(dbB);
    expect(restored.foundNothing, isFalse);

    final restoredVersion = await dbB.currentVersionWithParts(nodeId);
    expect(restoredVersion, isNotNull);
    expect(restoredVersion!.parts.length, greaterThan(1));
    final serviceB = VaultService(
      db: dbB,
      gateway: gateway,
      metadataGateway: metadata,
      session: VaultSession.fromMasterKey(masterKey),
      clockFactory: clock,
    );
    final handle = await serviceB.openMediaStream(nodeId);
    addTearDown(handle.stop);

    final first = await _get(handle.url, range: 'bytes=0-1023');
    expect(first.statusCode, 206);
    expect(first.body, plain.sublist(0, 1024));
    const midStart = 300 * 1024;
    final middle = await _get(
      handle.url,
      range: 'bytes=$midStart-${midStart + 65535}',
    );
    expect(middle.statusCode, 206);
    expect(middle.body, plain.sublist(midStart, midStart + 65536));
    // Cross the 4 MiB part boundary.
    const partStart = 4 * 1024 * 1024 - 4096;
    final crossing = await _get(
      handle.url,
      range: 'bytes=$partStart-${partStart + 8191}',
    );
    expect(crossing.statusCode, 206);
    expect(crossing.body, plain.sublist(partStart, partStart + 8192));
    final lastStart = plain.length - 100;
    final last = await _get(handle.url, range: 'bytes=$lastStart-');
    expect(last.statusCode, 206);
    expect(last.body, plain.sublist(lastStart));
  });

  test('BundledBlockSource batches contiguous reads and caches plaintext',
      () async {
    final inner = FakeGateway();
    final gateway = _CountingLocalGateway(inner);
    final fileKey =
        Uint8List.fromList(List<int>.generate(32, (index) => index + 9));
    final masterKey =
        Uint8List.fromList(List<int>.generate(32, (index) => 99 - index));
    final wrappingKey = deriveOrbitKey(masterKey, 'filewrap');
    final dedupSecret = deriveOrbitKey(masterKey, 'dedup');
    final payload = Uint8List.fromList(
      List<int>.generate(256, (index) => (index * 11 + 3) % 256),
    );
    final upload = await uploadFile(
      plaintext: payload,
      fileKey: fileKey,
      wrappingKey: wrappingKey,
      dedupSecret: dedupSecret,
      blockSize: 32,
      partBlockCount: 8,
      uploadId: 'up-bundled-batched',
      nodeId: 'bundle-node',
      gateway: gateway,
      clockFactory: () => const HybridClock(
        physicalMillis: 1700000000000,
        counter: 1,
        deviceId: 'media-test',
      ),
    );
    final source = BundledBlockSource(
      bundleParts: upload.parts,
      bundleVersion: upload.version,
      fileKey: fileKey,
      gateway: gateway,
      entry: const BundleEntry(
        versionId: 'member-v1',
        bundleOffset: 16,
        length: 128,
      ),
    );

    gateway.reads.clear();
    final first = await source.readPlaintextRange(0, 128);
    expect(first, payload.sublist(16, 144));
    // All overlapping blocks live in one part, so delegation to
    // GatewayBlockSource.readPlaintextRange issues a single contiguous read.
    expect(gateway.reads, hasLength(1));

    // Re-reading the same range is served from the bundle's plaintext cache.
    gateway.reads.clear();
    final cached = await source.readPlaintextRange(0, 128);
    expect(cached, payload.sublist(16, 144));
    expect(gateway.reads, isEmpty);
  });
}

class _CountingLocalGateway implements TelegramGateway {
  _CountingLocalGateway(this._inner);

  final TelegramGateway _inner;
  final List<_ReadCall> reads = <_ReadCall>[];

  @override
  Future<String> createVaultChannel() => _inner.createVaultChannel();

  @override
  Future<PartRef> sendPart(
    String uploadId,
    int partNumber,
    int partCount,
    List<int> bytes,
  ) =>
      _inner.sendPart(uploadId, partNumber, partCount, bytes);

  @override
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) {
    reads.add(_ReadCall(remoteFileId, offset, limit));
    return _inner.downloadRange(remoteFileId, offset, limit);
  }

  @override
  Future<int> captionLengthMax() => _inner.captionLengthMax();

  @override
  Future<List<PartRef>> listPartRefs(String uploadId) =>
      _inner.listPartRefs(uploadId);
}

class _CountingGateway implements TelegramGateway {
  _CountingGateway(this._inner);

  final LocalGateway _inner;
  final List<_ReadCall> reads = <_ReadCall>[];

  @override
  Future<String> createVaultChannel() => _inner.createVaultChannel();

  @override
  Future<PartRef> sendPart(
    String uploadId,
    int partNumber,
    int partCount,
    List<int> bytes,
  ) =>
      _inner.sendPart(uploadId, partNumber, partCount, bytes);

  @override
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) {
    reads.add(_ReadCall(remoteFileId, offset, limit));
    return _inner.downloadRange(remoteFileId, offset, limit);
  }

  @override
  Future<int> captionLengthMax() => _inner.captionLengthMax();

  @override
  Future<List<PartRef>> listPartRefs(String uploadId) =>
      _inner.listPartRefs(uploadId);
}

class _ReadCall {
  const _ReadCall(this.remoteFileId, this.offset, this.limit);

  final String remoteFileId;
  final int offset;
  final int limit;
}

class _Response {
  const _Response({
    required this.statusCode,
    required this.headers,
    required this.body,
  });

  final int statusCode;
  final HttpHeaders headers;
  final Uint8List body;
}
