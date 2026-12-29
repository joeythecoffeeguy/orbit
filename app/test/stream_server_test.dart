import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_crypto/block_crypto.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/core_transfer/transfer.dart';
import 'package:orbit/streaming_server/block_source.dart';
import 'package:orbit/streaming_server/stream_server.dart';
import 'package:orbit/telegram_gateway/fake_gateway.dart';
import 'package:orbit/telegram_gateway/gateway.dart';

final Uint8List _fileKey =
    Uint8List.fromList(List<int>.generate(32, (i) => i * 3 + 2));
final Uint8List _masterKey =
    Uint8List.fromList(List<int>.generate(32, (i) => 200 - i));
final Uint8List _wrappingKey = deriveOrbitKey(_masterKey, 'filewrap');
final Uint8List _dedupSecret = deriveOrbitKey(_masterKey, 'dedup');
var _clockCounter = 0;

HybridClock _clock() {
  _clockCounter++;
  return HybridClock(
    physicalMillis: 1700000000000 + _clockCounter,
    counter: _clockCounter,
    deviceId: 'stream-test',
  );
}

Uint8List _plain() {
  final random = Random(1234);
  return Uint8List.fromList(
    List<int>.generate(1000, (_) => random.nextInt(256)),
  );
}

Future<(UploadResult, _CountingGateway)> _seedUpload() async {
  final gateway = _CountingGateway(FakeGateway());
  final result = await uploadFile(
    plaintext: _plain(),
    fileKey: _fileKey,
    wrappingKey: _wrappingKey,
    dedupSecret: _dedupSecret,
    blockSize: 16,
    partBlockCount: 2,
    uploadId: 'up-stream-1',
    nodeId: 'node-1',
    gateway: gateway,
    clockFactory: _clock,
  );
  return (result, gateway);
}

GatewayBlockSource _register(
  LocalStreamServer server,
  UploadResult result,
  _CountingGateway gateway,
) {
  final source = GatewayBlockSource(
    parts: result.parts,
    version: result.version,
    fileKey: _fileKey,
    gateway: gateway,
  );
  server.registerVersion(result.version, source);
  return source;
}

Future<_HttpResult> _request(
  String method,
  String url, {
  String? range,
  String? host,
}) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl(method, Uri.parse(url));
    if (range != null) {
      request.headers.set(HttpHeaders.rangeHeader, range);
    }
    if (host != null) {
      request.headers.set(HttpHeaders.hostHeader, host);
    }
    final response = await request.close();
    return _HttpResult(
      statusCode: response.statusCode,
      headers: response.headers,
      body: await _readBody(response),
    );
  } finally {
    client.close(force: true);
  }
}

Future<Uint8List> _readBody(HttpClientResponse response) async {
  final builder = BytesBuilder(copy: false);
  await for (final chunk in response) {
    builder.add(chunk);
  }
  return builder.takeBytes();
}

void main() {
  late LocalStreamServer server;

  setUp(() async {
    server = LocalStreamServer();
    await server.start();
  });

  tearDown(() async {
    await server.stop();
  });

  test('serves the full file and single ranges byte exact', () async {
    final (result, gateway) = await _seedUpload();
    _register(server, result, gateway);
    final plain = _plain();
    final url = server.streamUrl(result.version.id);

    final full = await _request('GET', url);
    expect(full.statusCode, 200);
    expect(full.body, plain);
    expect(full.headers.contentLength, plain.length);
    expect(full.headers.value(HttpHeaders.acceptRangesHeader), 'bytes');
    expect(full.headers.contentType?.mimeType, 'video/mp4');

    final cases = <(String, int, int)>[
      ('bytes=10-29', 10, 20),
      ('bytes=990-', 990, 10),
      ('bytes=-15', 985, 15),
    ];
    for (final (header, start, length) in cases) {
      final response = await _request('GET', url, range: header);
      expect(response.statusCode, 206, reason: header);
      expect(
        response.body,
        plain.sublist(start, start + length),
        reason: header,
      );
      expect(response.headers.contentLength, length, reason: header);
      expect(
        response.headers.value(HttpHeaders.contentRangeHeader),
        'bytes $start-${start + length - 1}/1000',
        reason: header,
      );
    }
  });

  test('rejects a wrong token, unknown version, and multiple ranges', () async {
    final (result, gateway) = await _seedUpload();
    _register(server, result, gateway);

    final wrongToken = '${server.baseUrl}/v/${'0' * 64}/${result.version.id}';
    expect((await _request('GET', wrongToken)).statusCode, 403);

    final unknown = '${server.baseUrl}/v/${server.token}/missing-version';
    expect((await _request('GET', unknown)).statusCode, 404);

    final multiple = await _request(
      'GET',
      server.streamUrl(result.version.id),
      range: 'bytes=0-9,20-29',
    );
    expect(multiple.statusCode, 416);
    expect(
      multiple.headers.value(HttpHeaders.contentRangeHeader),
      'bytes */1000',
    );
    expect(multiple.body, isEmpty);
  });

  test('a range fetches only the blocks it overlaps', () async {
    final (result, gateway) = await _seedUpload();
    _register(server, result, gateway);
    gateway.reads.clear();

    final response = await _request(
      'GET',
      server.streamUrl(result.version.id),
      range: 'bytes=10-29',
    );
    expect(response.statusCode, 206);
    // Both overlapped blocks live in the same part, so one contiguous
    // ciphertext read covers them instead of one gateway call per block.
    expect(gateway.reads.length, 1);
    expect(gateway.reads.single.offset, 0);
    expect(gateway.reads.single.limit, 112);
  });

  test('HEAD returns headers and no body', () async {
    final (result, gateway) = await _seedUpload();
    _register(server, result, gateway);
    final url = server.streamUrl(result.version.id);

    final head = await _request('HEAD', url);
    expect(head.statusCode, 200);
    expect(head.body, isEmpty);
    expect(head.headers.contentLength, 1000);
    expect(head.headers.value(HttpHeaders.acceptRangesHeader), 'bytes');

    final ranged = await _request('HEAD', url, range: 'bytes=-15');
    expect(ranged.statusCode, 206);
    expect(ranged.body, isEmpty);
    expect(
      ranged.headers.value(HttpHeaders.contentRangeHeader),
      'bytes 985-999/1000',
    );
  });

  test('a large open ended range streams in bounded chunks', () async {
    final gateway = _CountingGateway(FakeGateway());
    final plain = Uint8List.fromList(
      List<int>.generate(4096, (i) => (i * 7) % 251),
    );
    final result = await uploadFile(
      plaintext: plain,
      fileKey: _fileKey,
      wrappingKey: _wrappingKey,
      dedupSecret: _dedupSecret,
      blockSize: 512,
      partBlockCount: 2,
      uploadId: 'up-stream-large',
      nodeId: 'node-1',
      gateway: gateway,
      clockFactory: _clock,
    );
    final streaming = LocalStreamServer(
      streamThresholdBytes: 512,
      streamChunkBytes: 512,
    );
    _register(streaming, result, gateway);
    await streaming.start();
    try {
      final url = streaming.streamUrl(result.version.id);
      final full = await _request('GET', url);
      expect(full.statusCode, 200);
      expect(full.body, plain);
      final open = await _request('GET', url, range: 'bytes=100-');
      expect(open.statusCode, 206);
      expect(open.body, plain.sublist(100));
      expect(
        open.headers.value(HttpHeaders.contentRangeHeader),
        'bytes 100-4095/4096',
      );
    } finally {
      await streaming.stop();
    }
  });

  test('content type override map wins over the default', () async {
    final (result, gateway) = await _seedUpload();
    final custom = LocalStreamServer(
      contentTypeOverrides: <String, String>{
        result.version.id: 'video/webm',
      },
    );
    _register(custom, result, gateway);
    await custom.start();
    try {
      final response = await _request(
        'GET',
        custom.streamUrl(result.version.id),
      );
      expect(response.headers.contentType?.mimeType, 'video/webm');
    } finally {
      await custom.stop();
    }
  });

  test('block source reads a block and spans a part boundary', () async {
    final (result, gateway) = await _seedUpload();
    final source = GatewayBlockSource(
      parts: result.parts,
      version: result.version,
      fileKey: _fileKey,
      gateway: gateway,
    );
    final plain = _plain();

    final first = await source.readCipherBlock(0);
    expect(
      decryptBlock(_fileKey, 0, result.version.totalBlocks, first),
      plain.sublist(0, 16),
    );

    final second = await source.readCipherBlock(1);
    final third = await source.readCipherBlock(2);
    final joined = <int>[...second, ...third];
    const from = 20;
    final length = second.length + 10;
    gateway.reads.clear();
    final across = await source.fetchCipherRange(56 + from, length);
    expect(across, joined.sublist(from, from + length));
    expect(gateway.reads.length, 2);
  });

  test('a read larger than the plaintext block cache stays byte exact',
      () async {
    final (result, gateway) = await _seedUpload();
    final source = GatewayBlockSource(
      parts: result.parts,
      version: result.version,
      fileKey: _fileKey,
      gateway: gateway,
      cacheBlocks: 2,
    );
    final plain = await source.readPlaintextRange(0, result.version.size);
    expect(plain, _plain());
    gateway.reads.clear();
    expect(await source.readPlaintextRange(0, result.version.size), plain);
    expect(gateway.reads, isNotEmpty);
  });

  test('stop clears token and version registrations', () async {
    final (result, gateway) = await _seedUpload();
    _register(server, result, gateway);
    final oldToken = server.token;
    await server.stop();

    expect(server.token, isEmpty);
    expect(server.isRunning, isFalse);
    await server.start();
    expect(server.token, isNotEmpty);
    expect(server.token, isNot(oldToken));
    final staleTokenUrl = '${server.baseUrl}/v/$oldToken/${result.version.id}';
    expect((await _request('GET', staleTokenUrl)).statusCode, 403);
    expect(
      (await _request('GET', server.streamUrl(result.version.id))).statusCode,
      404,
    );
  });

  test('a short gateway read is rejected', () async {
    final gateway = _ShortGateway();
    final result = await uploadFile(
      plaintext: _plain(),
      fileKey: _fileKey,
      wrappingKey: _wrappingKey,
      dedupSecret: _dedupSecret,
      blockSize: 16,
      partBlockCount: 2,
      uploadId: 'up-short-read',
      nodeId: 'node-1',
      gateway: gateway,
      clockFactory: _clock,
    );
    final source = GatewayBlockSource(
      parts: result.parts,
      version: result.version,
      fileKey: _fileKey,
      gateway: gateway,
    );
    await expectLater(
      source.readCipherBlock(0),
      throwsA(isA<GatewayFailure>()),
    );
  });

  test('sets security headers on success and error responses', () async {
    final (result, gateway) = await _seedUpload();
    _register(server, result, gateway);

    final ok = await _request('GET', server.streamUrl(result.version.id));
    final forbidden = await _request(
      'GET',
      '${server.baseUrl}/v/${'0' * 64}/${result.version.id}',
    );
    final notFound = await _request(
      'GET',
      '${server.baseUrl}/v/${server.token}/missing',
    );
    final badRange = await _request(
      'GET',
      server.streamUrl(result.version.id),
      range: 'bytes=5000-6000',
    );

    for (final response in [ok, forbidden, notFound, badRange]) {
      expect(response.headers.value('cache-control'), 'no-store');
      expect(response.headers.value('x-content-type-options'), 'nosniff');
      expect(response.headers.value('referrer-policy'), 'no-referrer');
    }
  });

  test('rejects non-loopback Host headers and allows localhost', () async {
    final (result, gateway) = await _seedUpload();
    _register(server, result, gateway);
    final url = server.streamUrl(result.version.id);

    final allowed =
        await _request('GET', url, host: 'localhost:${server.port}');
    expect(allowed.statusCode, 200);

    final badHost = await _request('GET', url, host: 'evil.example');
    expect(badHost.statusCode, 403);
    expect(badHost.headers.value('cache-control'), 'no-store');

    final wrongPort = await _request(
      'GET',
      url,
      host: '127.0.0.1:${server.port + 1}',
    );
    expect(wrongPort.statusCode, 403);
  });

  test('returns 503 when concurrent request limit is reached', () async {
    final inner = FakeGateway();
    final upload = await uploadFile(
      plaintext: _plain(),
      fileKey: _fileKey,
      wrappingKey: _wrappingKey,
      dedupSecret: _dedupSecret,
      blockSize: 16,
      partBlockCount: 2,
      uploadId: 'up-concurrency',
      nodeId: 'node-1',
      gateway: inner,
      clockFactory: _clock,
    );
    final gate = Completer<void>();
    final entered = Completer<void>();
    final blocking = _BlockingGateway(inner, gate, entered);
    final limited = LocalStreamServer(maxConcurrentRequests: 1);
    final source = GatewayBlockSource(
      parts: upload.parts,
      version: upload.version,
      fileKey: _fileKey,
      gateway: blocking,
    );
    limited.registerVersion(upload.version, source);
    await limited.start();
    try {
      final url = limited.streamUrl(upload.version.id);
      final first = _request('GET', url);
      await entered.future;

      final overflow = await _request('GET', url);
      expect(overflow.statusCode, HttpStatus.serviceUnavailable);
      expect(overflow.headers.value('cache-control'), 'no-store');

      gate.complete();
      final firstResult = await first;
      expect(firstResult.statusCode, 200);

      final after = await _request('GET', url);
      expect(after.statusCode, 200);
    } finally {
      if (!gate.isCompleted) gate.complete();
      await limited.stop();
    }
  });

  test('concurrent EOF seek does not block behind a slow bytes=0- read',
      () async {
    final inner = FakeGateway();
    final plain = _plain();
    final upload = await uploadFile(
      plaintext: plain,
      fileKey: _fileKey,
      wrappingKey: _wrappingKey,
      dedupSecret: _dedupSecret,
      blockSize: 16,
      partBlockCount: 2,
      uploadId: 'up-seek-unblock',
      nodeId: 'node-1',
      gateway: inner,
      clockFactory: _clock,
    );
    final slowFirstGate = Completer<void>();
    final slowFirstEntered = Completer<void>();
    final firstPartId = upload.parts.first.remoteFileId;
    final lastPartId = upload.parts.last.remoteFileId;
    expect(firstPartId, isNot(lastPartId));

    final gateway = _SelectiveBlockingGateway(
      inner,
      blockRemoteFileId: firstPartId,
      gate: slowFirstGate,
      entered: slowFirstEntered,
    );
    final source = GatewayBlockSource(
      parts: upload.parts,
      version: upload.version,
      fileKey: _fileKey,
      gateway: gateway,
    );
    final serverForSeek = LocalStreamServer(
      streamThresholdBytes: 32,
      streamChunkBytes: 32,
    );
    serverForSeek.registerVersion(upload.version, source);
    await serverForSeek.start();
    try {
      final url = serverForSeek.streamUrl(upload.version.id);
      final slowStart = _request('GET', url, range: 'bytes=0-');
      await slowFirstEntered.future;

      final eof = await _request('GET', url, range: 'bytes=990-');
      expect(eof.statusCode, 206);
      expect(eof.body, plain.sublist(990));
      expect(slowFirstGate.isCompleted, isFalse);

      slowFirstGate.complete();
      final full = await slowStart;
      expect(full.statusCode, 206);
      expect(full.body, plain);
    } finally {
      if (!slowFirstGate.isCompleted) slowFirstGate.complete();
      await serverForSeek.stop();
    }
  });

  test(
      'pipelined streaming prefetches next chunk and aborts cleanly on disconnect',
      () async {
    final plain = Uint8List.fromList(
      List<int>.generate(4096, (i) => (i * 13 + 5) % 256),
    );
    final recording = _RecordingBlockSource(plain);
    final streaming = LocalStreamServer(
      streamThresholdBytes: 512,
      streamChunkBytes: 512,
    );
    final version = FileVersion(
      id: 'ver-pipeline',
      nodeId: 'node-pipeline',
      size: plain.length,
      blockSize: 512,
      partBlockCount: 2,
      totalBlocks: 8,
      wrappedFileKey: Uint8List(72),
      dedupHash: '0' * 64,
      createdClock: _clock(),
    );
    streaming.registerVersion(version, recording);
    await streaming.start();
    final secondGate = Completer<void>();
    try {
      final url = streaming.streamUrl(version.id);
      final full = await _request('GET', url);
      expect(full.statusCode, 200);
      expect(full.body, plain);
      expect(recording.prefetchCalls, isNotEmpty);
      expect(recording.prefetchCalls.first, (512, 512));

      // Verify abrupt client disconnect stops streaming without unhandled errors.
      recording.readCalls.clear();
      recording.prefetchCalls.clear();
      final secondEntered = Completer<void>();
      recording.gateOffset = 512;
      recording.entered = secondEntered;
      recording.gate = secondGate;
      final socket = await Socket.connect(
        InternetAddress.loopbackIPv4,
        streaming.port,
      );
      socket.write(
        'GET /v/${streaming.token}/${version.id} HTTP/1.1\r\n'
        'Host: 127.0.0.1:${streaming.port}\r\n'
        'Connection: close\r\n\r\n',
      );
      await socket.flush();
      await socket.first;
      await secondEntered.future;
      final readsAtDisconnect = recording.readCalls.length;
      final prefetchesAtDisconnect = recording.prefetchCalls.length;
      socket.destroy();
      await pumpEventQueue();
      secondGate.complete();
      await streaming.stop();
      expect(recording.readCalls.length, lessThan(8));
      expect(recording.readCalls.length, readsAtDisconnect);
      expect(recording.prefetchCalls.length, prefetchesAtDisconnect);
    } finally {
      if (!secondGate.isCompleted) secondGate.complete();
      recording.gate = null;
      await streaming.stop();
    }
  });

  test('stop destroys detached sockets and blocks post-shutdown reads',
      () async {
    final plain = Uint8List.fromList(
      List<int>.generate(4096, (i) => (i * 17 + 3) % 256),
    );
    final recording = _RecordingBlockSource(plain);
    final streaming = LocalStreamServer(
      streamThresholdBytes: 512,
      streamChunkBytes: 512,
    );
    final version = FileVersion(
      id: 'ver-stop-detached',
      nodeId: 'node-stop-detached',
      size: plain.length,
      blockSize: 512,
      partBlockCount: 2,
      totalBlocks: 8,
      wrappedFileKey: Uint8List(72),
      dedupHash: '1' * 64,
      createdClock: _clock(),
    );
    streaming.registerVersion(version, recording);
    await streaming.start();
    final blockedGate = Completer<void>();
    final readEntered = Completer<void>();
    recording.gateOffset = 512;
    recording.entered = readEntered;
    recording.gate = blockedGate;
    final socket = await Socket.connect(
      InternetAddress.loopbackIPv4,
      streaming.port,
    );
    final closed = Completer<void>();
    socket.listen(
      (_) {},
      onDone: () {
        if (!closed.isCompleted) closed.complete();
      },
      onError: (Object _) {
        if (!closed.isCompleted) closed.complete();
      },
    );
    try {
      socket.write(
        'GET /v/${streaming.token}/${version.id} HTTP/1.1\r\n'
        'Host: 127.0.0.1:${streaming.port}\r\n'
        'Connection: close\r\n\r\n',
      );
      await socket.flush();
      await readEntered.future;
      final readsAtStop = recording.readCalls.length;
      final prefetchesAtStop = recording.prefetchCalls.length;

      await streaming.stop();
      await closed.future.timeout(const Duration(seconds: 5));

      blockedGate.complete();
      await pumpEventQueue();
      expect(recording.readCalls.length, readsAtStop);
      expect(recording.prefetchCalls.length, prefetchesAtStop);
    } finally {
      if (!blockedGate.isCompleted) blockedGate.complete();
      recording.gate = null;
      socket.destroy();
      await streaming.stop();
    }
  });

  test('GatewayBlockSource invokes decryptRun for multi-block fills', () async {
    final (result, gateway) = await _seedUpload();
    final plain = _plain();
    final runCalls = <(int, int, int)>[];
    final source = GatewayBlockSource(
      parts: result.parts,
      version: result.version,
      fileKey: _fileKey,
      gateway: gateway,
      decryptRun: ({
        required Uint8List fileKey,
        required int firstIndex,
        required int totalBlocks,
        required int blockSize,
        required int plainSize,
        required Uint8List cipherRun,
      }) async {
        runCalls.add((firstIndex, totalBlocks, cipherRun.length));
        final out = <Uint8List>[];
        var offset = 0;
        var index = firstIndex;
        while (offset < cipherRun.length) {
          final plainStart = index * blockSize;
          final rem = plainSize - plainStart;
          final plainLen = rem < blockSize ? rem : blockSize;
          final cipherLen = plainLen + cipherBlockOverhead;
          out.add(
            decryptBlock(
              fileKey,
              index,
              totalBlocks,
              Uint8List.sublistView(cipherRun, offset, offset + cipherLen),
            ),
          );
          offset += cipherLen;
          index++;
        }
        return out;
      },
    );

    final bytes = await source.readPlaintextRange(10, 80);
    expect(bytes, plain.sublist(10, 90));
    expect(runCalls, hasLength(1));
    expect(runCalls.single.$1, 0);
    expect(runCalls.single.$2, result.version.totalBlocks);
  });

  test('prefetchRange swallows errors and clears in-flight state', () async {
    final inner = FakeGateway();
    final plain = _plain();
    final upload = await uploadFile(
      plaintext: plain,
      fileKey: _fileKey,
      wrappingKey: _wrappingKey,
      dedupSecret: _dedupSecret,
      blockSize: 16,
      partBlockCount: 2,
      uploadId: 'up-prefetch-err',
      nodeId: 'node-1',
      gateway: inner,
      clockFactory: _clock,
    );
    final flaky = _FailOnceGateway(inner);
    final source = GatewayBlockSource(
      parts: upload.parts,
      version: upload.version,
      fileKey: _fileKey,
      gateway: flaky,
    );

    await source.prefetchRange(0, 32);
    expect(flaky.failures, 1);

    final recovered = await source.readPlaintextRange(0, 32);
    expect(recovered, plain.sublist(0, 32));
  });

  test(
      'foreground read joining a failing wider prefetch retries only its own blocks',
      () async {
    final inner = FakeGateway();
    final plain = _plain();
    final upload = await uploadFile(
      plaintext: plain,
      fileKey: _fileKey,
      wrappingKey: _wrappingKey,
      dedupSecret: _dedupSecret,
      blockSize: 16,
      partBlockCount: 2,
      uploadId: 'up-scoped-retry',
      nodeId: 'node-1',
      gateway: inner,
      clockFactory: _clock,
    );
    final firstGate = Completer<void>();
    final firstEntered = Completer<void>();
    final gateway = _ScopedRetryGateway(
      inner,
      gate: firstGate,
      entered: firstEntered,
    );
    final source = GatewayBlockSource(
      parts: upload.parts,
      version: upload.version,
      fileKey: _fileKey,
      gateway: gateway,
    );

    // Start a wider prefetch spanning multiple blocks (0..3 -> 2 parts).
    final prefetchFuture = source.prefetchRange(0, 64);
    await firstEntered.future;

    // Foreground read for only block 0 joins the in-flight prefetch.
    final foregroundFuture = source.readPlaintextRange(0, 16);
    await pumpEventQueue();

    // Let the wider prefetch fail; foreground should retry ONLY block 0 and succeed.
    firstGate.complete();
    await prefetchFuture;
    final bytes = await foregroundFuture;
    expect(bytes, plain.sublist(0, 16));
    expect(gateway.calls, hasLength(2));
    expect(gateway.calls.last.limit, 16 + cipherBlockOverhead);

    // If the scoped retry also fails, the foreground read propagates the error.
    final alwaysFailGate = Completer<void>();
    final alwaysFailEntered = Completer<void>();
    final failingGateway = _ScopedRetryGateway(
      inner,
      gate: alwaysFailGate,
      entered: alwaysFailEntered,
      failRetry: true,
    );
    final failingSource = GatewayBlockSource(
      parts: upload.parts,
      version: upload.version,
      fileKey: _fileKey,
      gateway: failingGateway,
    );
    final failingPrefetch = failingSource.prefetchRange(0, 64);
    await alwaysFailEntered.future;
    final failingForeground = failingSource.readPlaintextRange(0, 16);
    await pumpEventQueue();
    alwaysFailGate.complete();
    await failingPrefetch;
    await expectLater(failingForeground, throwsA(isA<GatewayFailure>()));
    expect(failingGateway.calls, hasLength(2));
  });
}

class _ScopedRetryGateway extends FakeGateway {
  _ScopedRetryGateway(
    this._inner, {
    required this.gate,
    required this.entered,
    this.failRetry = false,
  });

  final FakeGateway _inner;
  final Completer<void> gate;
  final Completer<void> entered;
  final bool failRetry;
  final List<({String id, int offset, int limit})> calls = [];

  @override
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) async {
    calls.add((id: remoteFileId, offset: offset, limit: limit));
    if (calls.length == 1) {
      if (!entered.isCompleted) entered.complete();
      await gate.future;
      throw const GatewayFailure('wider prefetch failed');
    }
    if (failRetry) {
      throw const GatewayFailure('scoped retry failed');
    }
    return _inner.downloadRange(remoteFileId, offset, limit);
  }
}

class _SelectiveBlockingGateway extends FakeGateway {
  _SelectiveBlockingGateway(
    this._inner, {
    required this.blockRemoteFileId,
    required this.gate,
    required this.entered,
  });

  final FakeGateway _inner;
  final String blockRemoteFileId;
  final Completer<void> gate;
  final Completer<void> entered;

  @override
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) async {
    if (remoteFileId == blockRemoteFileId) {
      if (!entered.isCompleted) entered.complete();
      await gate.future;
    }
    return _inner.downloadRange(remoteFileId, offset, limit);
  }
}

class _FailOnceGateway extends FakeGateway {
  _FailOnceGateway(this._inner);

  final FakeGateway _inner;
  int failures = 0;

  @override
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) async {
    if (failures == 0) {
      failures++;
      throw const GatewayFailure('transient prefetch error');
    }
    return _inner.downloadRange(remoteFileId, offset, limit);
  }
}

class _RecordingBlockSource implements BlockSource {
  _RecordingBlockSource(this._plain);

  final Uint8List _plain;
  final List<(int, int)> readCalls = <(int, int)>[];
  final List<(int, int)> prefetchCalls = <(int, int)>[];
  int? gateOffset;
  Completer<void>? entered;
  Completer<void>? gate;

  @override
  int get plainSize => _plain.length;

  @override
  Future<Uint8List> readCipherBlock(int blockIndex) =>
      throw UnsupportedError('unused');

  @override
  Future<Uint8List> fetchCipherRange(int offset, int length) =>
      throw UnsupportedError('unused');

  @override
  Future<Uint8List> readPlaintextRange(int start, int length) async {
    readCalls.add((start, length));
    if (gateOffset == start && gate != null) {
      final enteredCompleter = entered;
      if (enteredCompleter != null && !enteredCompleter.isCompleted) {
        enteredCompleter.complete();
      }
      await gate!.future;
    }
    final end = min(start + length, _plain.length);
    return Uint8List.sublistView(_plain, start, end);
  }

  @override
  Future<void> prefetchRange(int start, int length) async {
    prefetchCalls.add((start, length));
    if (start == 512) {
      throw StateError('simulated prefetch failure');
    }
  }
}

class _BlockingGateway extends FakeGateway {
  _BlockingGateway(this._inner, this._gate, this._entered);

  final FakeGateway _inner;
  final Completer<void> _gate;
  final Completer<void> _entered;

  @override
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) async {
    if (!_entered.isCompleted) _entered.complete();
    await _gate.future;
    return _inner.downloadRange(remoteFileId, offset, limit);
  }
}

class _CountingGateway implements TelegramGateway {
  _CountingGateway(this._inner);

  final FakeGateway _inner;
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

class _ShortGateway extends FakeGateway {
  @override
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) async {
    final bytes = await super.downloadRange(remoteFileId, offset, limit);
    return Uint8List.sublistView(bytes, 0, bytes.length - 1);
  }
}

class _HttpResult {
  const _HttpResult({
    required this.statusCode,
    required this.headers,
    required this.body,
  });

  final int statusCode;
  final HttpHeaders headers;
  final Uint8List body;
}
