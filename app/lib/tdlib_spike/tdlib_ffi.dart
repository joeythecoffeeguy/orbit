import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

typedef _CreateNative = Pointer<Void> Function();
typedef _Create = Pointer<Void> Function();

typedef _SendNative = Void Function(Pointer<Void>, Pointer<Char>);
typedef _Send = void Function(Pointer<Void>, Pointer<Char>);

typedef _ReceiveNative = Pointer<Char> Function(Pointer<Void>, Double);
typedef _Receive = Pointer<Char> Function(Pointer<Void>, double);

typedef _ExecuteNative = Pointer<Char> Function(Pointer<Void>, Pointer<Char>);
typedef _Execute = Pointer<Char> Function(Pointer<Void>, Pointer<Char>);

typedef _DestroyNative = Void Function(Pointer<Void>);
typedef _Destroy = void Function(Pointer<Void>);

typedef _MallocNative = Pointer<Void> Function(IntPtr);
typedef _Malloc = Pointer<Void> Function(int);

typedef _FreeNative = Void Function(Pointer<Void>);
typedef _Free = void Function(Pointer<Void>);

typedef _MemchrNative = Pointer<Void> Function(Pointer<Void>, Int32, IntPtr);
typedef _Memchr = Pointer<Void> Function(Pointer<Void>, int, int);

/// Thin binding of the TDLib JSON client C interface.
///
/// The five exports are declared in `td/telegram/td_json_client.h`.
class TdJsonClient {
  TdJsonClient({String libraryPath = 'libtdjson.so'}) {
    final library = DynamicLibrary.open(libraryPath);
    final libc = DynamicLibrary.process();
    _create = library.lookupFunction<_CreateNative, _Create>(
      'td_json_client_create',
    );
    _send = library.lookupFunction<_SendNative, _Send>('td_json_client_send');
    _receive = library.lookupFunction<_ReceiveNative, _Receive>(
      'td_json_client_receive',
    );
    _execute = library.lookupFunction<_ExecuteNative, _Execute>(
      'td_json_client_execute',
    );
    _destroy = library.lookupFunction<_DestroyNative, _Destroy>(
      'td_json_client_destroy',
    );
    _malloc = libc.lookupFunction<_MallocNative, _Malloc>('malloc');
    _free = libc.lookupFunction<_FreeNative, _Free>('free');
    _Memchr? memchr;
    try {
      memchr = libc.lookupFunction<_MemchrNative, _Memchr>('memchr');
    } on ArgumentError {
      memchr = null;
    } on UnsupportedError {
      memchr = null;
    }
    _memchr = memchr;
  }

  /// Sanity bound on a single TDLib C string. TDLib returns NUL-terminated
  /// strings but exposes no allocation length, so a corrupt buffer could
  /// otherwise be scanned far past its end. Chat objects and chat lists run
  /// past 8 KiB, so this is still generous while keeping the worst-case
  /// overread bounded. A missing terminator throws instead of hanging.
  static const int maxStringBytes = 8 * 1024 * 1024;

  late final _Create _create;
  late final _Send _send;
  late final _Receive _receive;
  late final _Execute _execute;
  late final _Destroy _destroy;
  late final _Malloc _malloc;
  late final _Free _free;
  late final _Memchr? _memchr;

  Pointer<Void> create() => _create();

  void send(Pointer<Void> client, String request) {
    final buffer = _alloc(request);
    try {
      _send(client, buffer);
    } finally {
      _free(buffer.cast<Void>());
    }
  }

  /// Returns null when TDLib produces nothing within [timeoutSeconds].
  String? receive(Pointer<Void> client, {double timeoutSeconds = 1.0}) {
    final result = _receive(client, timeoutSeconds);
    return result == nullptr ? null : _read(result);
  }

  /// Runs one of the few synchronous requests. The client may be null.
  String? execute(String request) {
    final buffer = _alloc(request);
    try {
      final result = _execute(nullptr, buffer);
      return result == nullptr ? null : _read(result);
    } finally {
      _free(buffer.cast<Void>());
    }
  }

  void destroy(Pointer<Void> client) => _destroy(client);

  /// Sends setTdlibParameters with placeholder credentials and returns the
  /// first raw update or response string, bounded by [maxReads] reads.
  String? sendTdlibParameters(
    Pointer<Void> client, {
    int apiId = 0,
    String apiHash = '',
    String databaseDirectory = '',
    int maxReads = 8,
    double timeoutSeconds = 2.0,
  }) {
    final directory = databaseDirectory.isEmpty
        ? '${Directory.systemTemp.path}/orbit-tdlib-spike'
        : databaseDirectory;
    send(
      client,
      jsonEncode({
        '@type': 'setTdlibParameters',
        'use_test_dc': false,
        'database_directory': directory,
        'files_directory': '$directory/files',
        'database_encryption_key': '',
        'use_file_database': false,
        'use_chat_info_database': false,
        'use_message_database': false,
        'use_secret_chats': false,
        'api_id': apiId,
        'api_hash': apiHash,
        'system_language_code': 'en',
        'device_model': 'Orbit TDLib spike',
        'system_version': Platform.operatingSystemVersion,
        'application_version': '1.0.0',
      }),
    );
    for (var i = 0; i < maxReads; i++) {
      final update = receive(client, timeoutSeconds: timeoutSeconds);
      if (update != null) return update;
    }
    return null;
  }

  Pointer<Char> _alloc(String text) {
    final bytes = utf8.encode(text);
    final raw = _malloc(bytes.length + 1);
    if (raw == nullptr) {
      throw StateError('could not allocate TDLib request buffer');
    }
    final buffer = raw.cast<Char>();
    final units = buffer.cast<Uint8>().asTypedList(bytes.length + 1);
    units.setRange(0, bytes.length, bytes);
    units[bytes.length] = 0;
    return buffer;
  }

  String _read(Pointer<Char> pointer) {
    final bytes = pointer.cast<Uint8>();
    final memchr = _memchr;
    final int length;
    if (memchr != null) {
      final hit = memchr(pointer.cast<Void>(), 0, maxStringBytes);
      if (hit == nullptr) {
        throw StateError(
          'TDLib string has no terminator within $maxStringBytes bytes',
        );
      }
      length = hit.address - pointer.address;
    } else {
      length = _chunkedNulLength(bytes, maxStringBytes);
    }
    return utf8.decode(bytes.asTypedList(length), allowMalformed: true);
  }
}

int _chunkedNulLength(Pointer<Uint8> bytes, int maxBytes) {
  const chunkSize = 64 * 1024;
  var offset = 0;
  while (offset < maxBytes) {
    final remaining = maxBytes - offset;
    final len = remaining < chunkSize ? remaining : chunkSize;
    final index = (bytes + offset).asTypedList(len).indexOf(0);
    if (index >= 0) return offset + index;
    offset += len;
  }
  throw StateError('TDLib string has no terminator within $maxBytes bytes');
}

/// Length in bytes of a NUL terminated buffer, up to [maxBytes] or
/// [available]. Throws [StateError] when no terminator is found.
int nulTerminatedLength(
  int Function(int index) byteAt, {
  required int maxBytes,
  required int available,
}) {
  const chunk = 4096;
  final limit = available < maxBytes ? available : maxBytes;
  var offset = 0;
  while (offset < limit) {
    final end = offset + chunk < limit ? offset + chunk : limit;
    for (var i = offset; i < end; i++) {
      if (byteAt(i) == 0) return i;
    }
    offset = end;
  }
  throw StateError('TDLib string has no terminator within $maxBytes bytes');
}
