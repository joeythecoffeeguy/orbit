import 'dart:async';
import 'dart:convert';
import 'dart:ffi';

import '../tdlib_spike/tdlib_ffi.dart';
import 'gateway.dart';
import 'tdlib_auth.dart';
import 'tdlib_isolate_transport.dart';

/// Wraps one [TdJsonClient] handle as a [TdlibTransport].
///
/// [receive] must run on one isolate only. Concurrent receives from two
/// threads are forbidden by the TDLib C interface, so the receive loop owner
/// picks a single isolate and never shares this object across isolates.
class TdJsonTransport implements TdlibTransport {
  TdJsonTransport({TdJsonClient? client}) : _client = client ?? TdJsonClient() {
    _handle = _client.create();
    if (_handle == nullptr) {
      throw StateError('tdlib client create returned nullptr');
    }
  }

  final TdJsonClient _client;
  late final Pointer<Void> _handle;
  bool _closed = false;

  /// True while the underlying client handle exists. Tests fake this getter
  /// on their own transport doubles instead of constructing this class.
  bool get isAvailable => !_closed && _handle != nullptr;

  @override
  void send(String request) {
    if (!isAvailable) throw StateError('tdlib client is unavailable');
    _client.send(_handle, request);
  }

  @override
  String? receive({double timeoutSeconds = 0.05}) {
    if (!isAvailable) return null;
    return _client.receive(_handle, timeoutSeconds: timeoutSeconds);
  }

  @override
  String? execute(String request) => _client.execute(request);

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    if (_handle != nullptr) {
      _client.destroy(_handle);
    }
  }
}

/// Polls [transport.receive] and emits decoded JSON objects.
///
/// Receives are non-blocking so the UI isolate is never held for a receive
/// timeout. Queued messages drain in small bursts, yielding to the event
/// loop between bursts so a chat list sync does not starve frames. Run this
/// only from the one isolate that owns receiving, per [TdJsonTransport].
Stream<Map<String, dynamic>> tdlibDecodedUpdates(
  TdlibTransport transport, {
  Duration pollInterval = const Duration(milliseconds: 10),
  int maxQueuedEvents = 1024,
}) {
  if (maxQueuedEvents <= 0) {
    throw ArgumentError.value(maxQueuedEvents, 'maxQueuedEvents');
  }
  const burst = 16;
  Timer? timer;
  var cancelled = false;
  var yieldScheduled = false;
  var dispatchScheduled = false;
  var sequence = 0;
  // File progress updates coalesce per file so bursts stay small; other
  // updates keep FIFO order under the queue cap.
  final pending = <Object, Map<String, dynamic>>{};
  late final StreamController<Map<String, dynamic>> controller;

  void dispatch() {
    if (cancelled || !controller.hasListener || controller.isPaused) return;
    var sent = 0;
    while (sent < burst && pending.isNotEmpty && !controller.isPaused) {
      final key = pending.keys.first;
      controller.add(pending.remove(key)!);
      sent++;
    }
    if (pending.isNotEmpty && !controller.isPaused && !dispatchScheduled) {
      dispatchScheduled = true;
      Future<void>.delayed(Duration.zero, () {
        dispatchScheduled = false;
        dispatch();
      });
    }
  }

  void enqueue(Map<String, dynamic> decoded) {
    final key = _progressCoalesceKey(decoded) ?? ++sequence;
    pending[key] = decoded;
  }

  void drain() {
    if (cancelled || yieldScheduled) return;
    var processed = 0;
    while (processed < burst && !cancelled) {
      if (pending.length >= maxQueuedEvents) break;
      final raw = _receiveQuietly(transport);
      if (raw == null) break;
      processed++;
      final decoded = _tryDecode(raw);
      if (decoded == null) continue;
      enqueue(decoded);
    }
    dispatch();
    if (processed == burst && !cancelled) {
      yieldScheduled = true;
      Future<void>.delayed(Duration.zero, () {
        yieldScheduled = false;
        drain();
      });
    }
  }

  controller = StreamController<Map<String, dynamic>>(
    onListen: () {
      timer = Timer.periodic(pollInterval, (_) => drain());
      drain();
    },
    onResume: () {
      dispatch();
      drain();
    },
    onCancel: () {
      cancelled = true;
      timer?.cancel();
      pending.clear();
    },
  );
  return controller.stream;
}

Object? _progressCoalesceKey(Map<String, dynamic> message) {
  if (message['@extra'] != null) return null;
  final type = message['@type'];
  if (type == 'updateFile') {
    final file = _asMap(message['file']);
    final id = _asInt(file?['id']);
    return id == 0 ? null : 'file:$id';
  }
  if (type == 'file') {
    final id = _asInt(message['id']);
    return id == 0 ? null : 'file:$id';
  }
  return null;
}

String? _receiveQuietly(TdlibTransport transport) {
  try {
    return transport.receive(timeoutSeconds: 0);
  } on Object {
    return null;
  }
}

Map<String, dynamic>? _tryDecode(String raw) {
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  } on FormatException {
    return null;
  }
}

/// Sends one decoded request object. Production wiring encodes it to JSON
/// and hands it to a transport.
typedef TdlibRequestSender = void Function(Map<String, Object?> request);

/// Progress snapshot for one local file id, parsed from a TDLib file object.
class TdlibFileProgress {
  const TdlibFileProgress({
    required this.localId,
    required this.size,
    required this.expectedSize,
    required this.downloadOffset,
    required this.downloadedPrefixSize,
    required this.downloadedSize,
    this.uploadedSize = 0,
    required this.remoteId,
    required this.remoteUniqueId,
    required this.isDownloadingCompleted,
    required this.isDownloadingActive,
    required this.isUploadingCompleted,
  });

  factory TdlibFileProgress.fromFileJson(Map<String, dynamic> file) {
    final local = _asMap(file['local']) ?? const <String, dynamic>{};
    final remote = _asMap(file['remote']) ?? const <String, dynamic>{};
    return TdlibFileProgress(
      localId: _asInt(file['id']),
      size: _asInt(file['size']),
      expectedSize: _asInt(file['expected_size']),
      downloadOffset: _asInt(local['download_offset']),
      downloadedPrefixSize: _asInt(local['downloaded_prefix_size']),
      downloadedSize: _asInt(local['downloaded_size']),
      uploadedSize: _asInt(remote['uploaded_size']),
      remoteId: _asString(remote['id']),
      remoteUniqueId: _asString(remote['unique_id']),
      isDownloadingCompleted: _asBool(local['is_downloading_completed']) ||
          _asBool(remote['is_downloading_completed']),
      isDownloadingActive: _asBool(local['is_downloading_active']),
      isUploadingCompleted: _asBool(remote['is_uploading_completed']),
    );
  }

  /// Local int32 file id. Never persisted as a durable reference.
  final int localId;
  final int size;
  final int expectedSize;

  /// Offset the current download starts from. [downloadedPrefixSize] is
  /// measured from this offset.
  final int downloadOffset;
  final int downloadedPrefixSize;
  final int downloadedSize;
  final int uploadedSize;
  final String remoteId;
  final String remoteUniqueId;
  final bool isDownloadingCompleted;
  final bool isDownloadingActive;
  final bool isUploadingCompleted;
}

/// Routes decoded TDLib JSON between request futures and update listeners.
class UpdateRouter {
  UpdateRouter(
    Stream<Map<String, dynamic>> source, {
    required TdlibRequestSender sender,
    Duration requestTimeout = const Duration(seconds: 30),
  })  : _sender = sender,
        _requestTimeout = requestTimeout {
    _subscription = source.listen(handleDecoded);
  }

  /// Wires a transport receive loop and a JSON sender in one call.
  factory UpdateRouter.fromTransport(TdlibTransport transport) {
    return UpdateRouter(
      tdlibDecodedUpdates(transport),
      sender: (request) => transport.send(jsonEncode(request)),
    );
  }

  /// Wires a background [TdlibIsolateSession] receive stream and sender.
  factory UpdateRouter.fromIsolate(TdlibIsolateSession session) {
    return UpdateRouter(
      session.decodedUpdates,
      sender: session.sendMap,
    );
  }

  final TdlibRequestSender _sender;
  final Duration _requestTimeout;
  final Map<String, _PendingRequest> _pending = {};
  final Map<int, TdlibFileProgress> _fileProgress = {};
  final List<_FileWaiter> _waiters = [];
  final StreamController<Map<String, dynamic>> _updates =
      StreamController<Map<String, dynamic>>.broadcast();
  late final StreamSubscription<Map<String, dynamic>> _subscription;
  int _counter = 0;
  bool _closed = false;

  /// Decoded objects that did not complete a pending request.
  Stream<Map<String, dynamic>> get updates => _updates.stream;

  /// Latest parsed progress per local file id.
  Map<int, TdlibFileProgress> get fileProgress =>
      Map<int, TdlibFileProgress>.unmodifiable(_fileProgress);

  TdlibFileProgress? fileProgressFor(int localId) => _fileProgress[localId];

  /// Sends [request] with a fresh `@extra` and completes when the matching
  /// response arrives. Flood errors complete with [FloodWaitException];
  /// other errors complete with a sanitized [GatewayFailure]. Unanswered
  /// requests time out after the router's request timeout.
  Future<Map<String, dynamic>> sendRequest(
    Map<String, Object?> request,
  ) {
    if (_closed) {
      return Future<Map<String, dynamic>>.error(
        const GatewayFailure('update router is closed'),
      );
    }
    final extra = 'orbit-${++_counter}';
    final copy = Map<String, Object?>.from(request)..['@extra'] = extra;
    final pending = _PendingRequest(Completer<Map<String, dynamic>>());
    _pending[extra] = pending;
    pending.timer = Timer(_requestTimeout, () => _expirePending(extra));
    _sendOrFail(extra, copy, pending.completer);
    return pending.completer.future;
  }

  void _expirePending(String extra) {
    final pending = _pending.remove(extra);
    if (pending == null || pending.completer.isCompleted) return;
    pending.completer.completeError(
      const GatewayFailure('tdlib request timed out'),
    );
  }

  void _sendOrFail(
    String extra,
    Map<String, Object?> copy,
    Completer<Map<String, dynamic>> completer,
  ) {
    try {
      _sender(copy);
    } on Object {
      final pending = _pending.remove(extra);
      pending?.timer?.cancel();
      if (!completer.isCompleted) {
        completer.completeError(
          const GatewayFailure('tdlib transport send failed'),
        );
      }
    }
  }

  /// Routes one decoded object. Responses complete their pending request;
  /// everything else is broadcast on [updates].
  void handleDecoded(Map<String, dynamic> message) {
    if (_closed) return;
    if (message['@type'] == 'updateFile') _recordFile(message);
    if (message['@type'] == 'file') {
      _storeProgress(TdlibFileProgress.fromFileJson(message));
    }
    final extra = message['@extra'];
    final pending = extra is String ? _pending.remove(extra) : null;
    if (pending != null) {
      pending.timer?.cancel();
      _completePending(pending.completer, message);
      return;
    }
    _updates.add(message);
  }

  void _completePending(
    Completer<Map<String, dynamic>> completer,
    Map<String, dynamic> message,
  ) {
    if (completer.isCompleted) return;
    if (message['@type'] == 'error') {
      completer.completeError(tdlibExceptionForError(message));
    } else {
      completer.complete(message);
    }
  }

  void _recordFile(Map<String, dynamic> message) {
    final file = _asMap(message['file']);
    if (file == null) return;
    _storeProgress(TdlibFileProgress.fromFileJson(file));
  }

  static const int maxFileProgressEntries = 2000;

  void _storeProgress(TdlibFileProgress progress) {
    _fileProgress.remove(progress.localId);
    _fileProgress[progress.localId] = progress;
    while (_fileProgress.length > maxFileProgressEntries) {
      _fileProgress.remove(_fileProgress.keys.first);
    }
    for (final waiter in [..._waiters]) {
      _satisfyWaiter(waiter, progress);
    }
  }

  void _satisfyWaiter(_FileWaiter waiter, TdlibFileProgress progress) {
    if (waiter.localId != progress.localId || !waiter.test(progress)) return;
    if (waiter.completer.isCompleted) return;
    waiter.completer.complete(progress);
  }

  /// Completes with the first progress for [localId] matching [test], using
  /// the cached snapshot when it already matches.
  Future<TdlibFileProgress> waitForFileProgress(
    int localId,
    bool Function(TdlibFileProgress progress) test, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final cached = _fileProgress[localId];
    if (cached != null && test(cached)) return cached;
    final waiter = _FileWaiter(localId, test, Completer<TdlibFileProgress?>());
    _waiters.add(waiter);
    try {
      final result = await waiter.completer.future.timeout(timeout);
      return result!;
    } on TimeoutException {
      throw const GatewayFailure('timed out waiting for file progress');
    } finally {
      _waiters.remove(waiter);
    }
  }

  /// Waits for the first progress update for [localId] matching [test] (using
  /// the cached snapshot when it already matches), or returns `null` when
  /// [timeout] elapses. Always cancels its timer and removes its waiter on
  /// completion. Throws [GatewayFailure] if the router is closed while waiting.
  Future<TdlibFileProgress?> awaitFileProgress(
    int localId,
    bool Function(TdlibFileProgress progress) test, {
    required Duration timeout,
  }) async {
    final cached = _fileProgress[localId];
    if (cached != null && test(cached)) return cached;
    if (_closed) {
      throw const GatewayFailure('update router is closed');
    }
    final waiter = _FileWaiter(localId, test, Completer<TdlibFileProgress?>());
    _waiters.add(waiter);
    final timer = Timer(timeout, () {
      if (!waiter.completer.isCompleted) {
        waiter.completer.complete(null);
      }
    });
    try {
      return await waiter.completer.future;
    } finally {
      timer.cancel();
      _waiters.remove(waiter);
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _subscription.cancel();
    for (final pending in _pending.values) {
      pending.timer?.cancel();
      if (!pending.completer.isCompleted) {
        pending.completer
            .completeError(const GatewayFailure('update router closed'));
      }
    }
    _pending.clear();
    for (final waiter in _waiters) {
      if (!waiter.completer.isCompleted) {
        waiter.completer
            .completeError(const GatewayFailure('update router closed'));
      }
    }
    _waiters.clear();
    await _updates.close();
  }
}

class _PendingRequest {
  _PendingRequest(this.completer);

  final Completer<Map<String, dynamic>> completer;
  Timer? timer;
}

class _FileWaiter {
  _FileWaiter(this.localId, this.test, this.completer);

  final int localId;
  final bool Function(TdlibFileProgress progress) test;
  final Completer<TdlibFileProgress?> completer;
}

final RegExp _floodPattern = RegExp(r'FLOOD_(?:PREMIUM_)?WAIT_(\d+)');
final RegExp _windowsPathPattern = RegExp(r'[A-Za-z]:\\[^\s]*');
final RegExp _unixPathPattern = RegExp(r'/(?:[^\s/]+/)+[^\s/]*');
final RegExp _whitespacePattern = RegExp(r'\s+');

/// Maps one TDLib error object to the exception callers branch on.
///
/// Flood errors carry seconds in the message. Other errors keep only the
/// code and a truncated, path-free slice of the server message.
Exception tdlibExceptionForError(Map<String, dynamic> error) {
  final code = _asInt(error['code']);
  if (code == 420) return FloodWaitException(_floodSeconds(error));
  final message = _sanitizeServerMessage(_asString(error['message']));
  return GatewayFailure('tdlib error $code: $message');
}

int _floodSeconds(Map<String, dynamic> error) {
  final match = _floodPattern.firstMatch(_asString(error['message']));
  final parsed = match == null ? 0 : int.tryParse(match.group(1)!) ?? 0;
  if (parsed < 0) return 0;
  return parsed > 86400 ? 86400 : parsed;
}

String _sanitizeServerMessage(String message) {
  var cleaned = message.replaceAll(_windowsPathPattern, '<path>');
  cleaned = cleaned.replaceAll(_unixPathPattern, '<path>');
  cleaned = cleaned.replaceAll(_whitespacePattern, ' ').trim();
  if (cleaned.isEmpty) cleaned = '(no message)';
  return cleaned.length > 120 ? cleaned.substring(0, 120) : cleaned;
}

Map<String, dynamic>? _asMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : null;

int _asInt(Object? value) => value is int ? value : 0;

String _asString(Object? value) => value is String ? value : '';

bool _asBool(Object? value) => value is bool ? value : false;
