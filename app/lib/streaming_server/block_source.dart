import 'dart:async';
import 'dart:collection';
import 'dart:math';
import 'dart:typed_data';

import '../core_crypto/block_crypto.dart';
import '../core_models/models.dart';
import '../telegram_gateway/gateway.dart';

/// Decrypts one contiguous ciphertext run starting at [firstIndex] and returns
/// the plaintext blocks in index order.
typedef BlockRunDecryptor = Future<List<Uint8List>> Function({
  required Uint8List fileKey,
  required int firstIndex,
  required int totalBlocks,
  required int blockSize,
  required int plainSize,
  required Uint8List cipherRun,
});

/// Reads ciphertext for one file version and decrypts requested plaintext
/// ranges. Only blocks overlapping the request are fetched from the gateway.
abstract interface class BlockSource {
  int get plainSize;

  Future<Uint8List> readCipherBlock(int blockIndex);

  Future<Uint8List> fetchCipherRange(int offset, int length);

  Future<Uint8List> readPlaintextRange(int start, int length);

  /// Best-effort warm-up for upcoming plaintext bytes. Implementations must
  /// not block foreground reads or fail callers.
  Future<void> prefetchRange(int start, int length);
}

/// [BlockSource] backed by an uploaded version and its gateway parts.
///
/// Plaintext blocks are decrypted once and kept in a small LRU so sequential
/// range reads and small seeks never fetch or decrypt the same block again.
/// Missing blocks are fetched as one contiguous ciphertext run per part, so
/// small range reads become one gateway call instead of one per block.
/// In-flight fetches are deduplicated per block so independent seeks never
/// queue behind an unrelated slow range read.
class GatewayBlockSource implements BlockSource {
  GatewayBlockSource({
    required List<PartRef> parts,
    required this.version,
    required List<int> fileKey,
    required TelegramGateway gateway,
    int cacheBlocks = 64,
    BlockRunDecryptor? decryptRun,
  })  : _parts = [...parts]..sort((a, b) => a.offset.compareTo(b.offset)),
        _fileKey = Uint8List.fromList(fileKey),
        _gateway = gateway,
        _cacheBlocks = cacheBlocks < 1 ? 1 : cacheBlocks,
        _decryptRun = decryptRun;

  final FileVersion version;
  final List<PartRef> _parts;
  final Uint8List _fileKey;
  final TelegramGateway _gateway;
  final int _cacheBlocks;
  final BlockRunDecryptor? _decryptRun;
  final LinkedHashMap<int, Uint8List> _plaintextCache =
      LinkedHashMap<int, Uint8List>();
  final Map<int, Future<Uint8List>> _inFlight = <int, Future<Uint8List>>{};

  @override
  int get plainSize => version.size;

  int get _cipherSize =>
      version.size + version.totalBlocks * cipherBlockOverhead;

  int get _cipherStride => version.blockSize + cipherBlockOverhead;

  @override
  Future<Uint8List> readCipherBlock(int blockIndex) {
    if (blockIndex < 0 || blockIndex >= version.totalBlocks) {
      throw RangeError.range(
        blockIndex,
        0,
        version.totalBlocks - 1,
        'blockIndex',
      );
    }
    final offset = _cipherOffset(blockIndex);
    return fetchCipherRange(offset, _cipherBlockLength(blockIndex));
  }

  int _cipherOffset(int blockIndex) => blockIndex * _cipherStride;

  int _cipherBlockLength(int blockIndex) {
    final plainStart = blockIndex * version.blockSize;
    final remaining = version.size - plainStart;
    final plainLength =
        remaining < version.blockSize ? remaining : version.blockSize;
    return plainLength + cipherBlockOverhead;
  }

  int _findPartIndex(int offset) {
    var low = 0;
    var high = _parts.length - 1;
    var found = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (_parts[mid].offset <= offset) {
        found = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return found;
  }

  @override
  Future<Uint8List> fetchCipherRange(int offset, int length) async {
    _checkCipherRange(offset, length);
    if (length == 0) return Uint8List(0);
    final chunks = <Uint8List>[];
    final end = offset + length;
    var cursor = offset;
    while (cursor < end) {
      final index = _findPartIndex(cursor);
      if (index < 0) {
        throw GatewayFailure('parts do not cover cipher offset $cursor');
      }
      final part = _parts[index];
      final partEnd = part.offset + part.size;
      if (partEnd <= cursor) {
        throw GatewayFailure('parts do not cover cipher offset $cursor');
      }
      if (part.offset > cursor) {
        throw GatewayFailure('parts do not cover cipher offset $cursor');
      }
      final take = min(partEnd, end) - cursor;
      final chunk = await _gateway.downloadRange(
        part.remoteFileId,
        cursor - part.offset,
        take,
      );
      if (chunk.length != take) {
        throw GatewayFailure(
          'short cipher read: ${chunk.length} of $take bytes',
        );
      }
      chunks.add(chunk);
      cursor += take;
    }
    if (chunks.length == 1) return chunks.single;
    final out = Uint8List(length);
    var at = 0;
    for (final chunk in chunks) {
      out.setRange(at, at + chunk.length, chunk);
      at += chunk.length;
    }
    return out;
  }

  void _checkCipherRange(int offset, int length) {
    if (offset < 0) throw RangeError.value(offset, 'offset');
    if (length < 0) throw RangeError.value(length, 'length');
    if (offset + length > _cipherSize) {
      throw RangeError('cipher range out of bounds');
    }
  }

  void _cachePut(int blockIndex, Uint8List plain) {
    _plaintextCache.remove(blockIndex);
    _plaintextCache[blockIndex] = plain;
    while (_plaintextCache.length > _cacheBlocks) {
      _plaintextCache.remove(_plaintextCache.keys.first);
    }
  }

  Uint8List? _cacheGet(int blockIndex) {
    final value = _plaintextCache.remove(blockIndex);
    if (value == null) return null;
    _plaintextCache[blockIndex] = value;
    return value;
  }

  Map<int, Future<Uint8List>> _startRun(int firstIndex, int lastIndex) {
    final completers = <int, Completer<Uint8List>>{
      for (var index = firstIndex; index <= lastIndex; index++)
        index: Completer<Uint8List>(),
    };
    final futures = <int, Future<Uint8List>>{};
    for (final entry in completers.entries) {
      final future = entry.value.future;
      _inFlight[entry.key] = future;
      futures[entry.key] = future;
    }
    unawaited(
      _runAndComplete(firstIndex, lastIndex, completers, futures),
    );
    return futures;
  }

  Future<void> _runAndComplete(
    int firstIndex,
    int lastIndex,
    Map<int, Completer<Uint8List>> completers,
    Map<int, Future<Uint8List>> futures,
  ) async {
    try {
      final decrypted = await _fetchAndDecryptRun(firstIndex, lastIndex);
      for (final entry in completers.entries) {
        final plain = decrypted[entry.key];
        if (plain != null) {
          entry.value.complete(plain);
        } else {
          entry.value.completeError(
            StateError('decrypted block ${entry.key} missing after fill'),
          );
        }
      }
    } catch (error, stackTrace) {
      for (final completer in completers.values) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
    } finally {
      for (final entry in futures.entries) {
        if (identical(_inFlight[entry.key], entry.value)) {
          _inFlight.remove(entry.key);
        }
      }
    }
  }

  Future<Map<int, Uint8List>> _fetchAndDecryptRun(
    int firstIndex,
    int lastIndex,
  ) async {
    final cipherStart = _cipherOffset(firstIndex);
    final cipherEnd = _cipherOffset(lastIndex) + _cipherBlockLength(lastIndex);
    final cipher = await fetchCipherRange(
      cipherStart,
      cipherEnd - cipherStart,
    );
    final result = <int, Uint8List>{};
    final decryptRun = _decryptRun;
    if (decryptRun != null) {
      final plains = await decryptRun(
        fileKey: _fileKey,
        firstIndex: firstIndex,
        totalBlocks: version.totalBlocks,
        blockSize: version.blockSize,
        plainSize: version.size,
        cipherRun: cipher,
      );
      final expected = lastIndex - firstIndex + 1;
      if (plains.length != expected) {
        throw StateError(
          'decryptRun returned ${plains.length} blocks for run of $expected',
        );
      }
      for (var i = 0; i < expected; i++) {
        final index = firstIndex + i;
        final plain = plains[i];
        _cachePut(index, plain);
        result[index] = plain;
      }
      return result;
    }
    var offset = 0;
    for (var index = firstIndex; index <= lastIndex; index++) {
      final blockLength = _cipherBlockLength(index);
      final block = Uint8List.sublistView(
        cipher,
        offset,
        offset + blockLength,
      );
      offset += blockLength;
      final plain = decryptBlock(
        _fileKey,
        index,
        version.totalBlocks,
        block,
      );
      _cachePut(index, plain);
      result[index] = plain;
      // A 256 KiB block decrypt can take several milliseconds on weak
      // phones. Yield between blocks so playback controls and the frame
      // pipeline keep talking while a range fills.
      if (index != lastIndex) await Future<void>.delayed(Duration.zero);
    }
    return result;
  }

  @override
  Future<void> prefetchRange(int start, int length) async {
    if (start < 0 ||
        length <= 0 ||
        version.size == 0 ||
        start >= version.size) {
      return;
    }
    final end = min(start + length, version.size);
    final indices = blockIndicesOverlapping(
      start,
      end - start,
      version.blockSize,
      version.size,
    );
    if (indices.isEmpty) return;
    final capped = indices.length > _cacheBlocks
        ? indices.sublist(0, _cacheBlocks)
        : indices;
    final pending = <Future<Uint8List>>[];
    var pos = 0;
    while (pos < capped.length) {
      final index = capped[pos];
      if (_plaintextCache.containsKey(index) || _inFlight.containsKey(index)) {
        pos++;
        continue;
      }
      var runEnd = index;
      while (pos + 1 < capped.length &&
          capped[pos + 1] == runEnd + 1 &&
          !_plaintextCache.containsKey(runEnd + 1) &&
          !_inFlight.containsKey(runEnd + 1)) {
        pos++;
        runEnd = capped[pos];
      }
      final started = _startRun(index, runEnd);
      pending.addAll(started.values);
      pos++;
    }
    if (pending.isEmpty) return;
    try {
      await Future.wait(pending);
    } catch (_) {
      // Prefetch is best effort; foreground reads retry and surface errors.
    }
  }

  @override
  Future<Uint8List> readPlaintextRange(int start, int length) async {
    if (start < 0) throw ArgumentError.value(start, 'start');
    if (length < 0) throw ArgumentError.value(length, 'length');
    if (start > version.size) {
      throw RangeError.range(start, 0, version.size, 'start');
    }
    if (length == 0 || version.size == 0) return Uint8List(0);
    final end = min(start + length, version.size);
    final indices = blockIndicesOverlapping(
      start,
      end - start,
      version.blockSize,
      version.size,
    );
    if (indices.isEmpty) return Uint8List(0);
    final out = Uint8List(end - start);
    // Fill and copy in cache-sized groups so a request larger than the cache
    // (for example a tiny file spanning many small test blocks) never evicts
    // blocks it still needs before copying them out.
    for (var groupStart = 0;
        groupStart < indices.length;
        groupStart += _cacheBlocks) {
      final groupEnd = min(groupStart + _cacheBlocks, indices.length);
      final missing = <int>[];
      final ready = <int, Uint8List>{};
      for (var pos = groupStart; pos < groupEnd; pos++) {
        final index = indices[pos];
        final cached = _cacheGet(index);
        if (cached == null) {
          missing.add(index);
        } else {
          ready[index] = cached;
        }
      }
      if (missing.isNotEmpty) {
        final fill = _fillMissing(missing);
        final entries = fill.pending.entries.toList(growable: false);
        try {
          final plains = await Future.wait(
            entries.map((entry) => entry.value),
          );
          for (var i = 0; i < entries.length; i++) {
            ready[entries[i].key] = plains[i];
          }
        } catch (_) {
          if (!fill.joinedExisting) rethrow;
          // At least one block joined a pre-existing fill (for example a
          // wider prefetch that failed on an out-of-range block). Retry only
          // the blocks still missing for this foreground range once.
          final retryMissing = <int>[];
          for (var pos = groupStart; pos < groupEnd; pos++) {
            final index = indices[pos];
            if (ready.containsKey(index)) continue;
            final cached = _cacheGet(index);
            if (cached != null) {
              ready[index] = cached;
            } else {
              retryMissing.add(index);
            }
          }
          if (retryMissing.isNotEmpty) {
            final retryFill = _fillMissing(retryMissing);
            final retryEntries =
                retryFill.pending.entries.toList(growable: false);
            final retryPlains = await Future.wait(
              retryEntries.map((entry) => entry.value),
            );
            for (var i = 0; i < retryEntries.length; i++) {
              ready[retryEntries[i].key] = retryPlains[i];
            }
          }
        }
      }
      for (var pos = groupStart; pos < groupEnd; pos++) {
        final index = indices[pos];
        final plain = ready[index];
        if (plain == null) {
          throw StateError('decrypted block $index missing after fill');
        }
        final blockStart = index * version.blockSize;
        final from = max(start, blockStart);
        final to = min(end, blockStart + plain.length);
        if (to <= from) continue;
        out.setRange(from - start, to - start, plain, from - blockStart);
      }
    }
    return out;
  }

  ({Map<int, Future<Uint8List>> pending, bool joinedExisting}) _fillMissing(
    List<int> missing,
  ) {
    final pending = <int, Future<Uint8List>>{};
    var joinedExisting = false;
    var pos = 0;
    while (pos < missing.length) {
      final index = missing[pos];
      final existing = _inFlight[index];
      if (existing != null) {
        pending[index] = existing;
        joinedExisting = true;
        pos++;
        continue;
      }
      var runEnd = index;
      while (pos + 1 < missing.length &&
          missing[pos + 1] == runEnd + 1 &&
          !_inFlight.containsKey(runEnd + 1)) {
        pos++;
        runEnd = missing[pos];
      }
      pending.addAll(_startRun(index, runEnd));
      pos++;
    }
    return (pending: pending, joinedExisting: joinedExisting);
  }
}

/// [BlockSource] for one bundle member. The member has no cipher stream of
/// its own. A plaintext range maps to the member entry range inside the
/// bundle stream, so only the overlapping bundle blocks are decrypted.
/// Cipher level reads have no member meaning and are rejected.
class BundledBlockSource implements BlockSource {
  BundledBlockSource({
    required List<PartRef> bundleParts,
    required FileVersion bundleVersion,
    required List<int> fileKey,
    required TelegramGateway gateway,
    required BundleEntry entry,
  })  : _bundle = GatewayBlockSource(
          parts: bundleParts,
          version: bundleVersion,
          fileKey: fileKey,
          gateway: gateway,
        ),
        _entry = entry;

  final GatewayBlockSource _bundle;
  final BundleEntry _entry;

  @override
  int get plainSize => _entry.length;

  @override
  Future<Uint8List> readCipherBlock(int blockIndex) {
    throw UnsupportedError(
      'a bundle member has no cipher block stream of its own',
    );
  }

  @override
  Future<Uint8List> fetchCipherRange(int offset, int length) {
    throw UnsupportedError(
      'a bundle member has no cipher block stream of its own',
    );
  }

  @override
  Future<void> prefetchRange(int start, int length) async {
    if (start < 0 || length <= 0 || start >= _entry.length) return;
    final effectiveLength = min(length, _entry.length - start);
    await _bundle.prefetchRange(
      _entry.bundleOffset + start,
      effectiveLength,
    );
  }

  @override
  Future<Uint8List> readPlaintextRange(int start, int length) async {
    if (start < 0 || length < 0) {
      throw ArgumentError('bundle member range must not be negative');
    }
    if (start > _entry.length) {
      throw RangeError.range(start, 0, _entry.length, 'start');
    }
    var effectiveLength = length;
    if (start + effectiveLength > _entry.length) {
      effectiveLength = _entry.length - start;
    }
    if (effectiveLength == 0) return Uint8List(0);
    return _bundle.readPlaintextRange(
      _entry.bundleOffset + start,
      effectiveLength,
    );
  }
}
