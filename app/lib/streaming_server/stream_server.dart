import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../core_models/models.dart';
import 'block_source.dart';
import 'range_parser.dart';

/// Loopback HTTP server that serves decrypted byte ranges with HTTP 206.
///
/// Plaintext lives only in memory for the duration of a response. Requests
/// are never logged. The session token gates every path.
class LocalStreamServer {
  LocalStreamServer({
    Map<String, String> contentTypeOverrides = const <String, String>{},
    this.streamThresholdBytes = 2 * 1024 * 1024,
    this.streamChunkBytes = 1024 * 1024,
    this.maxConcurrentRequests = defaultMaxConcurrentRequests,
  })  : assert(streamThresholdBytes > 0),
        assert(streamChunkBytes > 0),
        assert(maxConcurrentRequests > 0),
        _contentTypeOverrides = Map.unmodifiable(contentTypeOverrides);

  static const String defaultContentType = 'video/mp4';
  static const int defaultMaxConcurrentRequests = 16;

  /// Responses longer than this stream chunk by chunk instead of buffering
  /// the whole range. Keeps a 4 GB open-ended range from exhausting memory.
  final int streamThresholdBytes;
  final int streamChunkBytes;
  final int maxConcurrentRequests;

  final Map<String, String> _contentTypeOverrides;
  final Map<String, _StreamRegistration> _versions =
      <String, _StreamRegistration>{};
  final Map<Socket, void Function()> _activeStreams =
      <Socket, void Function()>{};
  HttpServer? _server;
  bool _stopped = false;
  String _token = '';
  int _inFlight = 0;

  bool get isRunning => _server != null;

  int get port => _server?.port ?? 0;

  String get baseUrl => 'http://127.0.0.1:$port';

  String get token => _token;

  String streamUrl(String versionId) =>
      '$baseUrl/v/$_token/${Uri.encodeComponent(versionId)}';

  Future<void> start() async {
    if (_server != null) return;
    _stopped = false;
    _token = _newToken();
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server!.listen(_handleRequest);
  }

  Future<void> stop() async {
    _stopped = true;
    final server = _server;
    _server = null;
    _token = '';
    _versions.clear();
    final active = _activeStreams.entries.toList();
    _activeStreams.clear();
    for (final entry in active) {
      entry.value();
      entry.key.destroy();
    }
    if (server != null) {
      await server.close(force: true);
    }
  }

  void registerVersion(FileVersion version, BlockSource source) {
    _versions[version.id] = _StreamRegistration(
      version: version,
      source: source,
    );
  }

  /// Compares every byte so a wrong prefix does not return early.
  bool _tokensMatch(String candidate, String expected) {
    if (expected.isEmpty) return false;
    if (candidate.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < expected.length; i++) {
      diff |= candidate.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }
    return diff == 0;
  }

  bool _isAllowedHostHeader(List<String>? values) {
    if (values == null || values.isEmpty) return true;
    if (values.length != 1) return false;
    return _isAllowedHost(values.single);
  }

  bool _isAllowedHost(String host) {
    final normalized = host.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    if (normalized == '127.0.0.1' ||
        normalized == 'localhost' ||
        normalized == '[::1]') {
      return true;
    }
    final currentPort = port;
    return currentPort > 0 &&
        (normalized == '127.0.0.1:$currentPort' ||
            normalized == 'localhost:$currentPort' ||
            normalized == '[::1]:$currentPort');
  }

  void _applySecurityHeaders(HttpResponse response) {
    response.headers.set('Cache-Control', 'no-store');
    response.headers.set('X-Content-Type-Options', 'nosniff');
    response.headers.set('Referrer-Policy', 'no-referrer');
  }

  void unregisterVersion(String versionId) {
    _versions.remove(versionId);
  }

  String _newToken() {
    final random = Random.secure();
    return [
      for (var i = 0; i < 32; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    _applySecurityHeaders(response);
    if (_inFlight >= maxConcurrentRequests) {
      await _sendText(request, HttpStatus.serviceUnavailable);
      return;
    }
    _inFlight++;
    try {
      final registration = await _resolve(request);
      if (registration == null) return;
      await _serve(request, response, registration);
    } catch (_) {
      await _failQuietly(response);
    } finally {
      _inFlight--;
    }
  }

  Future<_StreamRegistration?> _resolve(HttpRequest request) async {
    final response = request.response;
    if (!_isAllowedHostHeader(request.headers[HttpHeaders.hostHeader])) {
      await _sendText(request, HttpStatus.forbidden);
      return null;
    }
    if (request.method != 'GET' && request.method != 'HEAD') {
      response.headers.set(HttpHeaders.allowHeader, 'GET, HEAD');
      await _sendText(request, HttpStatus.methodNotAllowed);
      return null;
    }
    final segments = request.uri.pathSegments;
    if (segments.length != 3 || segments[0] != 'v') {
      await _sendText(request, HttpStatus.notFound);
      return null;
    }
    if (!_tokensMatch(segments[1], _token)) {
      await _sendText(request, HttpStatus.forbidden);
      return null;
    }
    final registration = _versions[segments[2]];
    if (registration == null) {
      await _sendText(request, HttpStatus.notFound);
      return null;
    }
    return registration;
  }

  Future<void> _serve(
    HttpRequest request,
    HttpResponse response,
    _StreamRegistration registration,
  ) async {
    final totalSize = registration.version.size;
    ByteRange? range;
    try {
      range = parseRangeHeader(
        request.headers.value(HttpHeaders.rangeHeader),
        totalSize,
      );
    } on RangeNotSatisfiable {
      await _sendUnsatisfiable(response, totalSize);
      return;
    }
    final start = range?.start ?? 0;
    final length = range?.length ?? totalSize;
    final contentType = _contentTypeFor(registration.version.id);
    if (request.method == 'HEAD') {
      _writeHeaders(
        response,
        range == null ? HttpStatus.ok : HttpStatus.partialContent,
        contentType,
        length,
        range: range,
        totalSize: totalSize,
      );
      await response.close();
      return;
    }
    final status = range == null ? HttpStatus.ok : HttpStatus.partialContent;
    if (length > streamThresholdBytes) {
      await _streamPlaintext(
        request,
        response,
        registration,
        start,
        length,
        status,
        contentType,
        range,
        totalSize,
      );
      return;
    }
    final body = await _plaintextOrFail(
      request,
      response,
      registration,
      start,
      length,
    );
    if (body == null) return;
    _writeHeaders(
      response,
      status,
      contentType,
      body.length,
      range: range,
      totalSize: totalSize,
    );
    response.add(body);
    await response.close();
  }

  Future<void> _streamPlaintext(
    HttpRequest request,
    HttpResponse response,
    _StreamRegistration registration,
    int start,
    int length,
    int status,
    String contentType,
    ByteRange? range,
    int totalSize,
  ) async {
    _writeHeaders(
      response,
      status,
      contentType,
      length,
      range: range,
      totalSize: totalSize,
    );
    // Send each decrypted chunk as soon as it is ready and wait for the
    // socket to drain. Without backpressure a paused or seeking player lets
    // the server decrypt and buffer the rest of the file in memory.
    // Detach the raw TCP socket so reading EOF/RST detects abrupt client
    // disconnects immediately even while idle between chunks, and race
    // flush() against disconnect so a peer RST can never hang forever.
    response.persistentConnection = false;
    response.bufferOutput = false;
    final Socket socket;
    try {
      socket = await response.detachSocket(writeHeaders: true);
    } catch (_) {
      return;
    }
    if (_stopped || _server == null) {
      socket.destroy();
      return;
    }
    var clientClosed = false;
    final disconnected = Completer<void>();
    void markClosed() {
      if (clientClosed) return;
      clientClosed = true;
      if (!disconnected.isCompleted) disconnected.complete();
    }

    _activeStreams[socket] = markClosed;
    final readSub = socket.listen(
      (_) {},
      onDone: markClosed,
      onError: (Object _) => markClosed(),
      cancelOnError: true,
    );
    socket.done.then(
      (_) => markClosed(),
      onError: (Object _) => markClosed(),
    );
    var offset = start;
    var remaining = length;
    try {
      while (remaining > 0 && !clientClosed && !_stopped) {
        final take =
            remaining < streamChunkBytes ? remaining : streamChunkBytes;
        final chunk =
            await registration.source.readPlaintextRange(offset, take);
        if (clientClosed || _stopped) break;
        if (chunk.length != take) {
          throw StateError('short plaintext read');
        }
        final nextOffset = offset + take;
        final nextRemaining = remaining - take;
        if (nextRemaining > 0 && !clientClosed && !_stopped) {
          final nextTake = nextRemaining < streamChunkBytes
              ? nextRemaining
              : streamChunkBytes;
          registration.source.prefetchRange(nextOffset, nextTake).ignore();
        }
        socket.add(chunk);
        final flushFuture = socket.flush().catchError((Object _) {
          markClosed();
        });
        await Future.any<void>([flushFuture, disconnected.future]);
        offset = nextOffset;
        remaining = nextRemaining;
      }
      if (!clientClosed && !_stopped) {
        final closeFuture = socket.close().catchError((Object _) {});
        await Future.any<void>([closeFuture, disconnected.future]);
      }
    } catch (_) {
      markClosed();
    } finally {
      _activeStreams.remove(socket);
      await readSub.cancel();
      if (clientClosed || _stopped) {
        socket.destroy();
      }
    }
  }

  Future<Uint8List?> _plaintextOrFail(
    HttpRequest request,
    HttpResponse response,
    _StreamRegistration registration,
    int start,
    int length,
  ) async {
    try {
      return await registration.source.readPlaintextRange(start, length);
    } catch (_) {
      await _sendText(request, HttpStatus.internalServerError);
      return null;
    }
  }

  void _writeHeaders(
    HttpResponse response,
    int status,
    String contentType,
    int contentLength, {
    required ByteRange? range,
    required int totalSize,
  }) {
    response.statusCode = status;
    response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
    response.headers.set(HttpHeaders.contentTypeHeader, contentType);
    response.headers.contentLength = contentLength;
    if (range != null) {
      response.headers.set(
        HttpHeaders.contentRangeHeader,
        buildContentRange(range.start, range.endInclusive, totalSize),
      );
    }
  }

  String _contentTypeFor(String versionId) =>
      _contentTypeOverrides[versionId] ?? defaultContentType;

  Future<void> _sendUnsatisfiable(
    HttpResponse response,
    int totalSize,
  ) async {
    response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
    response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
    response.headers.set(
      HttpHeaders.contentRangeHeader,
      buildUnsatisfiedContentRange(totalSize),
    );
    response.headers.contentLength = 0;
    await response.close();
  }

  Future<void> _sendText(HttpRequest request, int status) async {
    final response = request.response;
    response.statusCode = status;
    response.headers.contentType = ContentType.text;
    if (request.method != 'HEAD') {
      response.write(status == HttpStatus.internalServerError
          ? 'read failed'
          : 'request rejected');
    }
    await response.close();
  }

  Future<void> _failQuietly(HttpResponse response) async {
    try {
      response.statusCode = HttpStatus.internalServerError;
      await response.close();
    } catch (_) {
      return;
    }
  }
}

class _StreamRegistration {
  const _StreamRegistration({required this.version, required this.source});

  final FileVersion version;
  final BlockSource source;
}
