import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../core_crypto/block_cipher.dart';
import '../core_models/file_kinds.dart';

/// Raster image names that get a decoded thumbnail.
const Set<String> thumbnailImageExtensions = photoExtensions;

bool isThumbnailImageName(String name) =>
    thumbnailImageExtensions.contains(p.extension(name).toLowerCase());

/// One decrypted thumbnail. [color] is three RGB bytes used as the
/// placeholder behind the image while it decodes.
class ThumbnailEntry {
  ThumbnailEntry({required this.color, required this.jpegBytes});

  final List<int> color;
  final Uint8List jpegBytes;
  double? _aspectRatio;

  List<int> get averageColorRgb => color;
  Uint8List get jpeg => jpegBytes;

  /// Cached JPEG width-over-height ratio, defaulting to `1.0` when [jpegBytes]
  /// does not carry a readable start-of-frame segment.
  double get aspectRatio => _aspectRatio ??= jpegAspectRatio(jpegBytes) ?? 1.0;
}

/// Average RGB over every 16th pixel in [rgba]. Short buffers sample only
/// the pixels that are present, and an empty image averages to black.
List<int> averageColorOf(Uint8List rgba, int width, int height) {
  if (width <= 0 || height <= 0) return const [0, 0, 0];
  final available = rgba.length ~/ 4;
  final total = width * height;
  final limit = total < available ? total : available;
  var red = 0;
  var green = 0;
  var blue = 0;
  var count = 0;
  for (var pixel = 0; pixel < limit; pixel += 16) {
    final offset = pixel * 4;
    red += rgba[offset];
    green += rgba[offset + 1];
    blue += rgba[offset + 2];
    count++;
  }
  if (count == 0) return const [0, 0, 0];
  return [red ~/ count, green ~/ count, blue ~/ count];
}

bool _isExcludedFrameMarker(int marker) =>
    marker == 0xC4 || marker == 0xC8 || marker == 0xCC;

bool _isStartOfFrameMarker(int marker) =>
    marker >= 0xC0 && marker <= 0xCF && !_isExcludedFrameMarker(marker);

/// Width over height from the first start-of-frame segment, or null when
/// [bytes] is not a complete enough JPEG to carry one.
double? jpegAspectRatio(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
  var pos = 2;
  while (pos < bytes.length) {
    if (bytes[pos] != 0xFF) return null;
    while (pos < bytes.length && bytes[pos] == 0xFF) {
      pos++;
    }
    if (pos >= bytes.length) return null;
    final marker = bytes[pos];
    pos++;
    if (marker == 0xD9 || marker == 0xDA) return null;
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD8)) continue;
    if (pos + 2 > bytes.length) return null;
    final segmentLength = (bytes[pos] << 8) | bytes[pos + 1];
    if (segmentLength < 2) return null;
    if (_isStartOfFrameMarker(marker)) {
      if (segmentLength < 7 || pos + 7 > bytes.length) return null;
      final height = (bytes[pos + 3] << 8) | bytes[pos + 4];
      final width = (bytes[pos + 5] << 8) | bytes[pos + 6];
      if (width == 0 || height == 0) return null;
      return width / height;
    }
    pos += segmentLength;
  }
  return null;
}

/// On-device thumbnail store. Each file is nonce(24) || ciphertext || tag
/// under the cache key, with the label plus node id as AAD, so a tampered
/// or transplanted file fails authentication and reads as a miss. File
/// work is synchronous like LocalGateway, because widget tests drive the
/// library without a real event loop and thumbnails are only a few KiB.
class ThumbnailCache {
  ThumbnailCache(this.root, List<int> cacheKey, {BlockCipher? cipher})
      : _key = Uint8List.fromList(cacheKey),
        _cipher = cipher {
    if (cacheKey.length != 32) {
      throw ArgumentError.value(
          cacheKey.length, 'cacheKey', 'must be 32 bytes');
    }
  }

  final Directory root;
  final Uint8List _key;
  final BlockCipher? _cipher;
  final Random _random = Random.secure();

  // Decoded-entry LRU. Reusing the same ThumbnailEntry keeps the jpegBytes
  // identity stable, so Flutter's image cache hits on rebuilds and scrolling
  // back does not repeat file IO and decryption.
  static const int _memoryEntryLimit = 500;
  static const int _memoryBytesLimit = 16 * 1024 * 1024;
  final Map<String, ThumbnailEntry> _entries = {};
  int _entriesBytes = 0;
  // Fingerprints stay in memory so a name or kind change invalidates a cached
  // entry even when the rename happened outside VaultService.
  final Map<String, String> _fingerprints = {};
  final Map<String, Future<void>> _nodeLocks = {};
  final Map<String, int> _nodeGenerations = {};

  static final RegExp _nodeIdPattern = RegExp(r'^[0-9a-f]{32}$');

  Directory get directory => Directory(p.join(root.path, 'cache', 'thumbs'));

  BlockCipher get _blockCipher => _cipher ?? defaultBlockCipher;

  File fileFor(String nodeId) {
    _validateNodeId(nodeId);
    return File(p.join(directory.path, '$nodeId.thumb'));
  }

  /// Sharded cache path written by 0.33 builds, read for compatibility.
  File _shardedFileFor(String nodeId) {
    _validateNodeId(nodeId);
    return File(
      p.join(directory.path, nodeId.substring(0, 2), '$nodeId.thumb'),
    );
  }

  /// Returns the cached RAM entry for [nodeId] without touching disk or the
  /// database. Returns `null` on a miss, invalid id, or conflicting
  /// [fingerprint].
  ThumbnailEntry? peek(String nodeId, {String? fingerprint}) {
    if (!_nodeIdPattern.hasMatch(nodeId)) return null;
    if (!_fingerprintMatches(nodeId, fingerprint)) return null;
    final cached = _entries.remove(nodeId);
    if (cached == null) return null;
    _entries[nodeId] = cached;
    _rememberFingerprint(nodeId, fingerprint);
    return cached;
  }

  Future<void> put(
    String nodeId,
    Uint8List jpegBytes,
    List<int> averageColorRgb, {
    String? fingerprint,
    bool cacheInMemory = false,
  }) async {
    _validateNodeId(nodeId);
    if (averageColorRgb.length != 3) {
      throw ArgumentError.value(
        averageColorRgb.length,
        'averageColorRgb',
        'must be 3 RGB bytes',
      );
    }
    for (final value in averageColorRgb) {
      if (value < 0 || value > 255) {
        throw ArgumentError.value(value, 'averageColorRgb', 'must be 0 to 255');
      }
    }
    final generation = _generationOf(nodeId);
    final payload = Uint8List(3 + jpegBytes.length);
    payload.setAll(0, averageColorRgb);
    payload.setAll(3, jpegBytes);

    await _withNodeLock(nodeId, () async {
      if (_generationOf(nodeId) != generation) return;
      final nonce = Uint8List.fromList(
        List<int>.generate(24, (_) => _random.nextInt(256)),
      );
      final sealed = _blockCipher.seal(
        key: _key,
        nonce: nonce,
        aad: _aadFor(nodeId),
        plaintext: payload,
      );
      if (_generationOf(nodeId) != generation) return;
      final stored = Uint8List(nonce.length + sealed.length);
      stored.setAll(0, nonce);
      stored.setAll(nonce.length, sealed);

      final target = fileFor(nodeId);
      final temp = File('${target.path}.tmp-${_randomHex()}');
      if (Platform.isAndroid) {
        if (!await directory.exists()) {
          await directory.create(recursive: true);
        }
        try {
          await temp.writeAsBytes(stored);
          if (_generationOf(nodeId) != generation) {
            await _deleteTempAsync(temp);
            return;
          }
          await temp.rename(target.path);
        } on Object {
          await _deleteTempAsync(temp);
          rethrow;
        }
      } else {
        directory.createSync(recursive: true);
        try {
          temp.writeAsBytesSync(stored, flush: true);
          if (_generationOf(nodeId) != generation) {
            _deleteTempSync(temp);
            return;
          }
          temp.renameSync(target.path);
        } on Object {
          _deleteTempSync(temp);
          rethrow;
        }
      }
      if (_generationOf(nodeId) != generation) {
        await _dropEntry(nodeId);
        return;
      }
      try {
        final sharded = _shardedFileFor(nodeId);
        if (Platform.isAndroid) {
          if (await sharded.exists()) await sharded.delete();
        } else if (sharded.existsSync()) {
          sharded.deleteSync();
        }
      } on Object {
        // Best effort cleanup of the old 0.33 cache copy.
      }
      if (fingerprint != null) {
        _fingerprints[nodeId] = fingerprint;
      } else {
        _fingerprints.remove(nodeId);
      }
      if (cacheInMemory) {
        _remember(
          nodeId,
          ThumbnailEntry(
            color: List<int>.unmodifiable(averageColorRgb),
            jpegBytes: jpegBytes,
          ),
        );
      } else {
        _removeFromMemory(nodeId);
      }
    });
  }

  Future<ThumbnailEntry?> get(
    String nodeId, {
    String? fingerprint,
  }) async {
    _validateNodeId(nodeId);
    final generation = _generationOf(nodeId);
    return _withNodeLock(nodeId, () async {
      if (_generationOf(nodeId) != generation) return null;
      if (!_fingerprintMatches(nodeId, fingerprint)) {
        await _dropEntry(nodeId);
        return null;
      }
      final cached = _entries.remove(nodeId);
      if (cached != null) {
        _entries[nodeId] = cached;
        _rememberFingerprint(nodeId, fingerprint);
        return cached;
      }
      final file = fileFor(nodeId);
      final sharded = _shardedFileFor(nodeId);
      final Uint8List stored;
      try {
        if (Platform.isAndroid) {
          final source = await file.exists()
              ? file
              : (await sharded.exists() ? sharded : null);
          if (source == null) return null;
          stored = await source.readAsBytes();
        } else {
          final source = file.existsSync()
              ? file
              : (sharded.existsSync() ? sharded : null);
          if (source == null) return null;
          stored = source.readAsBytesSync();
        }
      } on Object {
        return null;
      }
      if (_generationOf(nodeId) != generation) return null;
      if (stored.length < 24 + 16 + 3) return null;
      try {
        final plain = _blockCipher.open(
          key: _key,
          nonce: Uint8List.sublistView(stored, 0, 24),
          aad: _aadFor(nodeId),
          ciphertext: Uint8List.sublistView(stored, 24),
        );
        if (_generationOf(nodeId) != generation) return null;
        if (plain.length < 3) return null;
        final entry = ThumbnailEntry(
          color: plain.sublist(0, 3),
          jpegBytes: Uint8List.fromList(plain.sublist(3)),
        );
        _rememberFingerprint(nodeId, fingerprint);
        _remember(nodeId, entry);
        return entry;
      } on Object {
        return null;
      }
    });
  }

  bool _fingerprintMatches(String nodeId, String? expected) {
    if (expected == null) return true;
    final stored = _fingerprints[nodeId];
    return stored == null || stored == expected;
  }

  void _rememberFingerprint(String nodeId, String? fingerprint) {
    if (fingerprint != null) {
      _fingerprints[nodeId] = fingerprint;
    }
  }

  void _removeFromMemory(String nodeId) {
    final removed = _entries.remove(nodeId);
    if (removed != null) _entriesBytes -= removed.jpegBytes.length;
  }

  void _remember(String nodeId, ThumbnailEntry entry) {
    _removeFromMemory(nodeId);
    if (entry.jpegBytes.length > _memoryBytesLimit) return;
    _entries[nodeId] = entry;
    _entriesBytes += entry.jpegBytes.length;
    while (_entries.length > _memoryEntryLimit ||
        _entriesBytes > _memoryBytesLimit) {
      _removeFromMemory(_entries.keys.first);
    }
  }

  int _generationOf(String nodeId) => _nodeGenerations[nodeId] ?? 0;

  int _bumpGeneration(String nodeId) {
    final next = _generationOf(nodeId) + 1;
    _nodeGenerations[nodeId] = next;
    return next;
  }

  Future<T> _withNodeLock<T>(
    String nodeId,
    Future<T> Function() action,
  ) {
    final previous = _nodeLocks[nodeId];
    final gate = Completer<void>();
    final lock = gate.future;
    _nodeLocks[nodeId] = lock;

    Future<T> run() async {
      try {
        if (previous != null) await previous;
        return await action();
      } finally {
        gate.complete();
        if (identical(_nodeLocks[nodeId], lock)) {
          _nodeLocks.remove(nodeId);
        }
      }
    }

    return run();
  }

  Future<void> _deleteTempAsync(File temp) async {
    try {
      if (await temp.exists()) await temp.delete();
    } on Object {
      // Best effort. A leftover temp file holds only ciphertext.
    }
  }

  void _deleteTempSync(File temp) {
    try {
      if (temp.existsSync()) temp.deleteSync();
    } on Object {
      // Best effort. A leftover temp file holds only ciphertext.
    }
  }

  Future<void> delete(String nodeId) async {
    _validateNodeId(nodeId);
    _removeFromMemory(nodeId);
    _fingerprints.remove(nodeId);
    _bumpGeneration(nodeId);
    await _withNodeLock(nodeId, () => _dropEntry(nodeId));
  }

  Future<void> _dropEntry(String nodeId) async {
    _removeFromMemory(nodeId);
    _fingerprints.remove(nodeId);
    for (final file in [fileFor(nodeId), _shardedFileFor(nodeId)]) {
      try {
        if (Platform.isAndroid) {
          if (await file.exists()) await file.delete();
        } else {
          if (file.existsSync()) file.deleteSync();
        }
      } on Object {
        // Quiet by design. A missing or locked cache file is stale data,
        // never a reason to fail the vault operation that dropped it.
      }
    }
  }

  Uint8List _aadFor(String nodeId) => Uint8List.fromList([
        ...utf8.encode('orbit-thumb-v1'),
        ...utf8.encode(nodeId),
      ]);

  void _validateNodeId(String nodeId) {
    if (!_nodeIdPattern.hasMatch(nodeId)) {
      throw ArgumentError.value(nodeId, 'nodeId', 'must be 32 lowercase hex');
    }
  }

  String _randomHex() {
    final buffer = StringBuffer();
    for (var i = 0; i < 8; i++) {
      buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
