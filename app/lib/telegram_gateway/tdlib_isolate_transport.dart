import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../tdlib_spike/tdlib_ffi.dart';

typedef _MallocNative = Pointer<Void> Function(IntPtr);
typedef _Malloc = Pointer<Void> Function(int);

typedef _FreeNative = Void Function(Pointer<Void>);
typedef _Free = void Function(Pointer<Void>);

/// Background isolate session owning TDLib's blocking `td_json_client_receive`
/// loop so the UI isolate never polls at 100 Hz.
///
/// Per the TDLib C contract, `td_json_client_receive` runs exclusively on the
/// spawned isolate while `td_json_client_send` and `td_json_client_execute`
/// run safely on the caller isolate without waiting for the receive timeout.
/// `td_json_client_destroy` runs only after the receive isolate has exited.
class TdlibIsolateSession {
  TdlibIsolateSession._({
    required Stream<Map<String, dynamic>> decodedUpdates,
    required void Function(Map<String, dynamic> request) send,
    required Future<void> Function() close,
    String? Function(String request)? execute,
  })  : _decodedUpdates = decodedUpdates,
        _send = send,
        _close = close,
        _execute = execute;

  /// Creates a test session backed by an arbitrary stream and callbacks
  /// without loading `libtdjson.so`.
  @visibleForTesting
  factory TdlibIsolateSession.fromStream(
    Stream<Map<String, dynamic>> updates, {
    required void Function(Map<String, dynamic> request) send,
    Future<void> Function()? onClose,
    String? Function(String request)? execute,
  }) {
    return TdlibIsolateSession._(
      decodedUpdates: updates,
      send: send,
      close: onClose ?? () async {},
      execute: execute,
    );
  }

  /// Spawns a dedicated isolate that blocks in `td_json_client_receive` with
  /// [receiveTimeoutSeconds] (default `0.5` s), decodes JSON, transfers
  /// `filePart.data` bytes as [TransferableTypedData], and coalesces bursts of
  /// `updateFile` progress events per file ID while preserving completed state.
  static Future<TdlibIsolateSession> spawn({
    String libraryPath = 'libtdjson.so',
    double receiveTimeoutSeconds = 0.5,
  }) async {
    if (receiveTimeoutSeconds <= 0) {
      throw ArgumentError.value(
        receiveTimeoutSeconds,
        'receiveTimeoutSeconds',
      );
    }
    final client = TdJsonClient(libraryPath: libraryPath);
    final handle = client.create();
    if (handle == nullptr) {
      throw StateError('tdlib client create returned nullptr');
    }
    final libc = DynamicLibrary.process();
    final malloc = libc.lookupFunction<_MallocNative, _Malloc>('malloc');
    final free = libc.lookupFunction<_FreeNative, _Free>('free');
    final rawFlag = malloc(1);
    if (rawFlag == nullptr) {
      client.destroy(handle);
      throw StateError('could not allocate TDLib stop flag');
    }
    final stopFlag = rawFlag.cast<Uint8>()..value = 0;

    final updatesPort = ReceivePort();
    final exitPort = ReceivePort();
    final controller = StreamController<Map<String, dynamic>>();
    var closed = false;
    var resourcesFreed = false;
    Future<void>? closeFuture;

    void freeNative() {
      if (resourcesFreed) return;
      resourcesFreed = true;
      client.destroy(handle);
      free(stopFlag.cast<Void>());
    }

    updatesPort.listen((message) {
      if (controller.isClosed) return;
      if (message is Map<String, dynamic>) {
        controller.add(message);
      } else if (message is Map) {
        controller.add(Map<String, dynamic>.from(message));
      }
    });

    final Isolate isolate;
    try {
      isolate = await Isolate.spawn<_IsolateConfig>(
        _receiveLoopEntry,
        _IsolateConfig(
          sendPort: updatesPort.sendPort,
          libraryPath: libraryPath,
          handleAddress: handle.address,
          stopFlagAddress: stopFlag.address,
          receiveTimeoutSeconds: receiveTimeoutSeconds,
        ),
        onExit: exitPort.sendPort,
        debugName: 'orbit-tdlib-receive',
      );
    } catch (_) {
      updatesPort.close();
      exitPort.close();
      unawaited(controller.close());
      freeNative();
      rethrow;
    }

    void sendMap(Map<String, dynamic> request) {
      if (closed) {
        throw StateError('tdlib isolate session is closed');
      }
      client.send(handle, jsonEncode(request));
    }

    String? execute(String request) => client.execute(request);

    Future<void> close() {
      if (closeFuture != null) return closeFuture!;
      closed = true;
      stopFlag.value = 1;
      try {
        // Wake td_json_client_receive promptly when TDLib is initialized.
        client.send(handle, '{"@type":"close"}');
      } on Object {
        // Best effort only; the stop flag stops the loop on timeout.
      }
      closeFuture = () async {
        var exitedCleanly = false;
        try {
          exitedCleanly = await awaitTdlibIsolateExit(
            exitPort,
            onTimeoutKill: () => isolate.kill(priority: Isolate.immediate),
          );
        } finally {
          updatesPort.close();
          exitPort.close();
          await closeTdlibController(controller);
          if (exitedCleanly) {
            freeNative();
          }
        }
      }();
      return closeFuture!;
    }

    return TdlibIsolateSession._(
      decodedUpdates: controller.stream,
      send: sendMap,
      close: close,
      execute: execute,
    );
  }

  final Stream<Map<String, dynamic>> _decodedUpdates;
  final void Function(Map<String, dynamic> request) _send;
  final Future<void> Function() _close;
  final String? Function(String request)? _execute;
  bool _closed = false;

  /// True once [close] has been invoked.
  bool get isClosed => _closed;

  /// Decoded TDLib JSON objects received on the background isolate.
  ///
  /// For `filePart` responses whose `data` is a non-empty base64 string,
  /// `data` is pre-decoded into a [TransferableTypedData].
  Stream<Map<String, dynamic>> get decodedUpdates => _decodedUpdates;

  /// Encodes and sends [request] directly to TDLib without waiting for the
  /// blocking receive isolate.
  void sendMap(Map<String, dynamic> request) {
    if (_closed) {
      throw StateError('tdlib isolate session is closed');
    }
    _send(request);
  }

  /// Runs a synchronous TDLib `execute` request, when supported.
  String? execute(String request) => _execute?.call(request);

  /// Stops the background receive isolate and destroys the TDLib client
  /// handle after the receive isolate exits.
  Future<void> close() {
    _closed = true;
    return _close();
  }
}

class _IsolateConfig {
  const _IsolateConfig({
    required this.sendPort,
    required this.libraryPath,
    required this.handleAddress,
    required this.stopFlagAddress,
    required this.receiveTimeoutSeconds,
  });

  final SendPort sendPort;
  final String libraryPath;
  final int handleAddress;
  final int stopFlagAddress;
  final double receiveTimeoutSeconds;
}

const int _maxBurstMessages = 64;

void _receiveLoopEntry(_IsolateConfig config) {
  final client = TdJsonClient(libraryPath: config.libraryPath);
  final handle = Pointer<Void>.fromAddress(config.handleAddress);
  final stopFlag = Pointer<Uint8>.fromAddress(config.stopFlagAddress);
  final sendPort = config.sendPort;
  final pending = <Object, Map<String, dynamic>>{};
  var sequence = 0;

  void flushPending() {
    if (pending.isEmpty) return;
    for (final message in pending.values) {
      sendPort.send(message);
    }
    pending.clear();
  }

  void handleRaw(String raw) {
    final decoded = _tryDecodeObject(raw);
    if (decoded == null) return;
    final prepared = prepareTdlibMessageForTransfer(decoded);
    final flushNow = coalesceTdlibUpdate(pending, prepared, ++sequence);
    if (flushNow) {
      flushPending();
    }
  }

  while (stopFlag.value == 0) {
    final first = client.receive(
      handle,
      timeoutSeconds: config.receiveTimeoutSeconds,
    );
    if (first == null) continue;
    handleRaw(first);
    // Drain any immediately queued messages so rapid progress bursts coalesce
    // before crossing the isolate boundary.
    var drained = 1;
    while (drained < _maxBurstMessages && stopFlag.value == 0) {
      final next = client.receive(handle, timeoutSeconds: 0.0);
      if (next == null) break;
      handleRaw(next);
      drained++;
    }
    flushPending();
  }
}

Map<String, dynamic>? _tryDecodeObject(String raw) {
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  } on FormatException {
    return null;
  }
}

/// Pre-decodes base64 `filePart.data` into a [TransferableTypedData] so the
/// UI isolate avoids base64 decoding and byte copying.
@visibleForTesting
Map<String, dynamic> prepareTdlibMessageForTransfer(
  Map<String, dynamic> decoded,
) {
  if (decoded['@type'] == 'filePart') {
    final data = decoded['data'];
    if (data is String && data.isNotEmpty) {
      final bytes = _tryDecodeBase64(data);
      if (bytes != null) {
        return Map<String, dynamic>.of(decoded)
          ..['data'] = TransferableTypedData.fromList([bytes]);
      }
    }
  }
  return decoded;
}

/// Inserts [decoded] into [pending], coalescing `updateFile` progress events
/// per file ID when they carry no `@extra`.
///
/// Returns `true` when the caller should flush [pending] immediately so
/// completed upload/download states are never overwritten by a later event
/// in the same burst.
@visibleForTesting
bool coalesceTdlibUpdate(
  Map<Object, Map<String, dynamic>> pending,
  Map<String, dynamic> decoded,
  int sequence,
) {
  final key = _updateCoalesceKey(decoded) ?? sequence;
  pending[key] = decoded;
  return isCompletedFileUpdate(decoded);
}

/// True when [message] is an `updateFile` reporting completed upload or
/// download state.
@visibleForTesting
bool isCompletedFileUpdate(Map<String, dynamic> message) {
  if (message['@type'] != 'updateFile') return false;
  final file = message['file'];
  if (file is! Map) return false;
  final local = file['local'];
  final remote = file['remote'];
  final localDone = local is Map && local['is_downloading_completed'] == true;
  final remoteDownDone =
      remote is Map && remote['is_downloading_completed'] == true;
  final remoteUpDone =
      remote is Map && remote['is_uploading_completed'] == true;
  return localDone || remoteDownDone || remoteUpDone;
}

Object? _updateCoalesceKey(Map<String, dynamic> message) {
  if (message['@extra'] != null) return null;
  if (message['@type'] != 'updateFile') return null;
  final file = message['file'];
  if (file is! Map) return null;
  final id = file['id'];
  return id is int && id != 0 ? 'file:$id' : null;
}

Uint8List? _tryDecodeBase64(String data) {
  final padding = (4 - data.length % 4) % 4;
  final normalized = padding == 0 ? data : '$data${'=' * padding}';
  try {
    return base64Decode(normalized);
  } on FormatException {
    return null;
  }
}

/// Closes [controller], awaiting only when a listener is attached so closing
/// an unlistened single-subscription controller never hangs.
@visibleForTesting
Future<void> closeTdlibController(
  StreamController<Map<String, dynamic>> controller,
) async {
  if (controller.isClosed) return;
  if (controller.hasListener) {
    await controller.close();
  } else {
    unawaited(controller.close());
  }
}

/// Waits for [exitPort] to emit an exit message once, binding
/// [ReceivePort.first] a single time so both graceful and forced-kill waits
/// share the same future.
@visibleForTesting
Future<bool> awaitTdlibIsolateExit(
  ReceivePort exitPort, {
  required void Function() onTimeoutKill,
  Duration gracefulTimeout = const Duration(seconds: 3),
  Duration killTimeout = const Duration(seconds: 1),
}) async {
  final exitFuture = exitPort.first;
  try {
    await exitFuture.timeout(gracefulTimeout);
    return true;
  } on TimeoutException {
    onTimeoutKill();
    try {
      await exitFuture.timeout(killTimeout);
      return true;
    } on TimeoutException {
      return false;
    }
  }
}
