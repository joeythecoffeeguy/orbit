import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../core_crypto/crypto_worker.dart';
import '../core_models/models.dart';
import '../telegram_gateway/gateway.dart';
import 'parity.dart';

/// Builds parity shards while parts are uploaded, so finalizing an import no
/// longer downloads the whole file back from the gateway.
///
/// Completed stripes are encoded and written as soon as their parts arrive.
/// Parts uploaded concurrently can finish out of order; a small reorder
/// buffer holds them until the stripe is contiguous. [finish] downloads only
/// parts that were never captured, such as parts reused from an earlier
/// interrupted upload.
class ParityCollection {
  ParityCollection({
    required Directory root,
    required this.versionId,
    required this.partCount,
    required this.shardSize,
    required this.totalSize,
  })  : _root = root,
        _directory = Directory(p.join(root.path, 'parity', versionId));

  final Directory _root;
  final Directory _directory;
  final String versionId;
  final int partCount;
  final int shardSize;
  final int totalSize;

  final List<String> _paths = [];
  final Map<int, Uint8List> _pending = {};
  final Set<int> _captured = <int>{};
  Future<void> _chain = Future<void>.value();
  int _nextPart = 1;
  int _fileIndex = 0;
  bool _closed = false;
  bool _overflowed = false;
  Object? _error;

  /// Part numbers captured in memory during this upload, not downloaded at
  /// finish time.
  Set<int> get capturedPartNumbers => Set<int>.unmodifiable(_captured);

  /// Maximum number of out-of-order parts held in memory. A slow first part
  /// must not let the other worker race ahead and retain hundreds of 4 MiB
  /// parts, which is what caused out-of-memory failures on large files.
  static const int _maxBufferedParts = 4;

  /// Captures one newly encrypted part. It must stay unmodified by the caller.
  /// Returns a future when a stripe was queued for encoding so the caller
  /// can apply backpressure and keep at most one stripe per job in flight.
  ///
  /// If one part lags more than [_maxBufferedParts] parts behind, capture is
  /// abandoned and buffered bytes are dropped. [finish] then downloads the
  /// remaining parts once, keeping memory flat instead of retaining the file.
  Future<void>? addPart(int partNumber, Uint8List bytes) {
    if (_closed || _overflowed || _error != null) return null;
    if (partNumber < 1 || partNumber > partCount) return null;
    if (bytes.length > shardSize) {
      _error = StateError('part $partNumber exceeds parity shard size');
      return null;
    }
    if (partNumber > _nextPart + _maxBufferedParts) {
      _overflowed = true;
      _pending.clear();
      _captured.clear();
      return null;
    }
    if (_pending.containsKey(partNumber)) return null;
    _pending[partNumber] = bytes;
    _captured.add(partNumber);
    return _drainReadyStripes();
  }

  Future<void>? _drainReadyStripes() {
    Future<void>? queued;
    while (!_closed && _nextPart <= partCount) {
      final end = min(_nextPart + parityGroupSize - 1, partCount);
      var complete = true;
      for (var part = _nextPart; part <= end; part++) {
        if (!_pending.containsKey(part)) {
          complete = false;
          break;
        }
      }
      if (!complete) return queued;
      final shards = <Uint8List>[];
      for (var part = _nextPart; part <= end; part++) {
        final bytes = _pending.remove(part)!;
        shards.add(
          bytes.length == shardSize ? bytes : padToShardSize(bytes, shardSize),
        );
      }
      _nextPart = end + 1;
      queued = _enqueueStripe(shards);
    }
    return queued;
  }

  Future<void> _enqueueStripe(List<Uint8List> shards) {
    _chain = _chain.then((_) async {
      if (_closed || _error != null) return;
      final parity = await _encode(shards);
      if (_closed || _error != null) return;
      await _writeParity(parity);
    }).catchError((Object error) {
      _error ??= error;
    });
    return _chain;
  }

  Future<List<Uint8List>> _encode(List<Uint8List> shards) {
    return CryptoWorker.instance.encodeParityStripe(
      shards: shards,
      parityCount: parityShardCount,
    );
  }

  Future<void> _writeParity(List<Uint8List> parity) async {
    await _directory.create(recursive: true);
    for (final shard in parity) {
      final relative = p.join('parity', versionId, 'parity-$_fileIndex.bin');
      _fileIndex++;
      await File(p.join(_root.path, relative)).writeAsBytes(shard);
      _paths.add(relative);
    }
  }

  /// Finishes every remaining stripe, downloading only parts not captured
  /// during the upload. Returns the parity shard paths and geometry.
  Future<({List<String> shardPaths, int shardSize, int totalSize})> finish({
    required TelegramGateway gateway,
    required List<PartRef> sortedParts,
    void Function()? checkStop,
    void Function(int partNumber, Uint8List bytes)? onPartDownloaded,
  }) async {
    await _chain;
    final backgroundError = _error;
    if (backgroundError != null) throw backgroundError;
    if (sortedParts.length != partCount) {
      throw StateError('part count changed during upload');
    }
    checkStop?.call();
    while (_nextPart <= partCount) {
      final end = min(_nextPart + parityGroupSize - 1, partCount);
      final shards = <Uint8List>[];
      for (var part = _nextPart; part <= end; part++) {
        checkStop?.call();
        var bytes = _pending.remove(part);
        if (bytes == null) {
          final ref = sortedParts[part - 1];
          bytes = await gateway.downloadRange(
            ref.remoteFileId,
            0,
            ref.size,
          );
          if (bytes.length != ref.size) {
            throw StateError('short part read');
          }
          onPartDownloaded?.call(part, bytes);
        }
        shards.add(
          bytes.length == shardSize ? bytes : padToShardSize(bytes, shardSize),
        );
      }
      _nextPart = end + 1;
      final parity = await _encode(shards);
      await _writeParity(parity);
    }
    _closed = true;
    _pending.clear();
    return (
      shardPaths: List<String>.unmodifiable(_paths),
      shardSize: shardSize,
      totalSize: totalSize,
    );
  }

  /// Deletes parity shards written by this attempt. Best effort.
  Future<void> discard() async {
    _closed = true;
    _pending.clear();
    try {
      await _chain;
    } on Object {
      // The directory delete below still runs.
    }
    try {
      if (await _directory.exists()) {
        await _directory.delete(recursive: true);
      }
    } on Object {
      // A partial parity folder without a DB row is unreadable and harmless.
    }
  }
}
