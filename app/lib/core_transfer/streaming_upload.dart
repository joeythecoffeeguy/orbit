import 'dart:async';
import 'dart:convert' show ByteConversionSink;
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

import '../core_crypto/block_crypto.dart';
import '../core_crypto/crypto_worker.dart';
import '../core_crypto/hmac_sha256.dart';
import '../core_models/models.dart';
import '../telegram_gateway/gateway.dart';
import 'transfer.dart';

const int _dedupChunkBytes = 256 * 1024;

class TransferPaused implements Exception {
  const TransferPaused();

  @override
  String toString() => 'TransferPaused';
}

class TransferCancelled implements Exception {
  const TransferCancelled();

  @override
  String toString() => 'TransferCancelled';
}

class UploadProgress {
  const UploadProgress({
    required this.partsDone,
    required this.partCount,
    required this.bytesDone,
    required this.bytesTotal,
  });

  final int partsDone;
  final int partCount;
  final int bytesDone;
  final int bytesTotal;
}

/// Upload [file] as encrypted parts without holding the whole file in memory.
///
/// Memory stays bounded to one part: each part reads only its own plaintext
/// blocks through a [RandomAccessFile], encrypts them, and sends them. The
/// dedup hash is computed in one streaming HMAC pass that checks the pause
/// and cancel flags between chunks.
///
/// Resume is idempotent: parts the gateway already lists for [uploadId] are
/// reused and never read or sent again. [onProgress] fires after every part,
/// including reused parts. [shouldCancel] and [shouldPause] are checked before
/// each part and between blocks; they throw [TransferCancelled] and
/// [TransferPaused]. Pass [dedupHash] from a previous attempt to skip the
/// whole-file hash on resume; [onDedupHash] reports the hash once it is known
/// so callers can persist it for the next resume.
/// [versionId] overrides the default `version-<uploadId>` id. Bundle
/// uploads pass `bundle-<uploadId>` so the bundle stream is addressable
/// apart from any member file version.
Future<UploadResult> uploadFileStreaming({
  required File file,
  required int size,
  required List<int> fileKey,
  required List<int> wrappingKey,
  required List<int> dedupSecret,
  required int blockSize,
  required int partBlockCount,
  required String uploadId,
  required String nodeId,
  String? versionId,
  String? dedupHash,
  FutureOr<void> Function(String dedupHash)? onDedupHash,
  int partConcurrency = 1,
  bool skipPartLookupIfFresh = false,
  bool skipPartLookup = false,
  required TelegramGateway gateway,
  required HybridClock Function() clockFactory,
  void Function(UploadProgress)? onProgress,
  bool Function()? shouldPause,
  bool Function()? shouldCancel,
}) async {
  if (versionId != null && versionId.isEmpty) {
    throw ArgumentError.value(versionId, 'versionId', 'must not be empty');
  }
  _validateRequest(size: size, partBlockCount: partBlockCount);
  if (partConcurrency <= 0) {
    throw ArgumentError.value(partConcurrency, 'partConcurrency');
  }
  _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
  final actualLength = await file.length();
  if (actualLength != size) {
    throw ArgumentError.value(
      size,
      'size',
      'does not match file length $actualLength',
    );
  }
  final totalBlocks = totalBlocksFor(size, blockSize);
  final partCount = (totalBlocks + partBlockCount - 1) ~/ partBlockCount;
  final effectiveVersionId = versionId ?? 'version-$uploadId';
  final bytesTotal = size + totalBlocks * cipherBlockOverhead;
  final freshLookupSkipped =
      skipPartLookup || (skipPartLookupIfFresh && dedupHash == null);
  var dedup = dedupHash;
  if (dedup == null) {
    dedup = await _streamingDedupHash(
      file,
      dedupSecret,
      shouldPause: shouldPause,
      shouldCancel: shouldCancel,
    );
    final reportDedup = onDedupHash;
    if (reportDedup != null) await reportDedup(dedup);
  }
  _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
  final existing = freshLookupSkipped
      ? const <PartRef>[]
      : await gateway.listPartRefs(uploadId);
  _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
  final existingByNumber = {
    for (final ref in existing) ref.partNumber: ref,
  };
  final parts = await _uploadParts(
    file: file,
    fileKey: fileKey,
    blockSize: blockSize,
    partBlockCount: partBlockCount,
    size: size,
    totalBlocks: totalBlocks,
    partCount: partCount,
    bytesTotal: bytesTotal,
    versionId: effectiveVersionId,
    uploadId: uploadId,
    gateway: gateway,
    existingByNumber: existingByNumber,
    onProgress: onProgress,
    shouldPause: shouldPause,
    shouldCancel: shouldCancel,
    partConcurrency: partConcurrency,
  );
  final version = FileVersion(
    id: effectiveVersionId,
    nodeId: nodeId,
    size: size,
    blockSize: blockSize,
    partBlockCount: partBlockCount,
    totalBlocks: totalBlocks,
    wrappedFileKey: wrapFileKey(wrappingKey, fileKey),
    dedupHash: dedup,
    createdClock: clockFactory(),
  );
  return UploadResult(version: version, parts: parts);
}

/// Uploads an already-encrypted [encryptedFile] without re-encrypting or
/// re-hashing. Each part's exact ciphertext slice is read in 256 KiB chunks
/// with pause/cancel checks between chunks.
Future<UploadResult> uploadPreEncryptedFile({
  required File encryptedFile,
  required int plainSize,
  required List<int> fileKey,
  required List<int> wrappingKey,
  required String dedupHash,
  required int blockSize,
  required int partBlockCount,
  required String uploadId,
  required String nodeId,
  String? versionId,
  int partConcurrency = 1,
  bool skipPartLookup = false,
  required TelegramGateway gateway,
  required HybridClock Function() clockFactory,
  void Function(UploadProgress)? onProgress,
  bool Function()? shouldPause,
  bool Function()? shouldCancel,
}) async {
  if (versionId != null && versionId.isEmpty) {
    throw ArgumentError.value(versionId, 'versionId', 'must not be empty');
  }
  _validateRequest(size: plainSize, partBlockCount: partBlockCount);
  if (blockSize <= 0) {
    throw ArgumentError.value(blockSize, 'blockSize');
  }
  if (partConcurrency <= 0) {
    throw ArgumentError.value(partConcurrency, 'partConcurrency');
  }
  _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
  final totalBlocks = totalBlocksFor(plainSize, blockSize);
  final expectedCipherTotal = plainSize + totalBlocks * cipherBlockOverhead;
  final actualLength = await encryptedFile.length();
  if (actualLength != expectedCipherTotal) {
    throw ArgumentError.value(
      actualLength,
      'encryptedFile',
      'expected $expectedCipherTotal encrypted bytes, got $actualLength',
    );
  }
  final partCount = (totalBlocks + partBlockCount - 1) ~/ partBlockCount;
  final effectiveVersionId = versionId ?? 'version-$uploadId';
  final existing =
      skipPartLookup ? const <PartRef>[] : await gateway.listPartRefs(uploadId);
  _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
  final existingByNumber = {
    for (final ref in existing) ref.partNumber: ref,
  };
  final metrics = _buildPartMetrics(
    size: plainSize,
    blockSize: blockSize,
    partBlockCount: partBlockCount,
    totalBlocks: totalBlocks,
    partCount: partCount,
  );
  final parts = await _runPartWorkers(
    metrics: metrics,
    partCount: partCount,
    bytesTotal: expectedCipherTotal,
    versionId: effectiveVersionId,
    existingByNumber: existingByNumber,
    partConcurrency: partConcurrency,
    onProgress: onProgress,
    shouldPause: shouldPause,
    shouldCancel: shouldCancel,
    reusePart: (metric, existingRef) async {
      validateReusedPartRef(
        part: existingRef,
        partNumber: metric.partNumber,
        expectedSize: metric.partLength,
        expectedBlockCount: metric.blockCount,
      );
      await verifyStoredPart(
        gateway: gateway,
        part: existingRef,
        fileKey: fileKey,
        blockSize: blockSize,
        totalBlocks: totalBlocks,
        fileSize: plainSize,
        firstBlock: metric.firstBlock,
        blockCount: metric.blockCount,
        checkStop: () => _checkStop(
          shouldCancel: shouldCancel,
          shouldPause: shouldPause,
        ),
        label: 'existing part ${existingRef.partNumber}',
      );
      return existingRef;
    },
    sendPart: (metric) => _sendPreEncryptedPart(
      encryptedFile: encryptedFile,
      cipherOffset: metric.offset,
      cipherLength: metric.partLength,
      uploadId: uploadId,
      partNumber: metric.partNumber,
      partCount: partCount,
      gateway: gateway,
      shouldPause: shouldPause,
      shouldCancel: shouldCancel,
    ),
  );
  final version = FileVersion(
    id: effectiveVersionId,
    nodeId: nodeId,
    size: plainSize,
    blockSize: blockSize,
    partBlockCount: partBlockCount,
    totalBlocks: totalBlocks,
    wrappedFileKey: wrapFileKey(wrappingKey, fileKey),
    dedupHash: dedupHash,
    createdClock: clockFactory(),
  );
  return UploadResult(version: version, parts: parts);
}

typedef _PartMetric = ({
  int firstBlock,
  int blockCount,
  int partNumber,
  int partLength,
  int offset,
});

List<_PartMetric> _buildPartMetrics({
  required int size,
  required int blockSize,
  required int partBlockCount,
  required int totalBlocks,
  required int partCount,
}) {
  final metrics = <_PartMetric>[];
  var offset = 0;
  for (var partIndex = 0; partIndex < partCount; partIndex++) {
    final firstBlock = partIndex * partBlockCount;
    final remainingBlocks = totalBlocks - firstBlock;
    final blockCount =
        remainingBlocks < partBlockCount ? remainingBlocks : partBlockCount;
    final partLength = _partCipherLength(
      size: size,
      blockSize: blockSize,
      firstBlock: firstBlock,
      blockCount: blockCount,
    );
    metrics.add((
      firstBlock: firstBlock,
      blockCount: blockCount,
      partNumber: partIndex + 1,
      partLength: partLength,
      offset: offset,
    ));
    offset += partLength;
  }
  return metrics;
}

Future<List<PartRef>> _runPartWorkers({
  required List<_PartMetric> metrics,
  required int partCount,
  required int bytesTotal,
  required String versionId,
  required Map<int, PartRef> existingByNumber,
  required int partConcurrency,
  required void Function(UploadProgress)? onProgress,
  required bool Function()? shouldPause,
  required bool Function()? shouldCancel,
  required Future<PartRef> Function(_PartMetric metric, PartRef existingRef)
      reusePart,
  required Future<PartRef> Function(_PartMetric metric) sendPart,
}) async {
  final byNumber = <int, PartRef>{};
  final workers = partConcurrency < partCount ? partConcurrency : partCount;
  var next = 0;
  var completed = 0;
  var bytesDone = 0;
  var aborted = false;
  Object? firstError;
  StackTrace? firstStack;

  Future<void> worker() async {
    while (true) {
      if (aborted) return;
      _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
      if (next >= metrics.length) return;
      final metric = metrics[next++];
      final partNumber = metric.partNumber;
      try {
        final existingRef = existingByNumber[partNumber];
        final source = existingRef != null
            ? await reusePart(metric, existingRef)
            : await sendPart(metric);
        final ref = PartRef(
          versionId: versionId,
          partNumber: partNumber,
          chatId: source.chatId,
          messageId: source.messageId,
          remoteFileId: source.remoteFileId,
          remoteUniqueId: source.remoteUniqueId,
          offset: metric.offset,
          size: metric.partLength,
          blockCount: metric.blockCount,
        );
        byNumber[partNumber] = ref;
        completed++;
        bytesDone += metric.partLength;
        onProgress?.call(
          UploadProgress(
            partsDone: completed,
            partCount: partCount,
            bytesDone: bytesDone,
            bytesTotal: bytesTotal,
          ),
        );
      } on Object catch (error, stack) {
        if (!aborted) {
          aborted = true;
          firstError = error;
          firstStack = stack;
        }
        return;
      }
    }
  }

  await Future.wait([for (var i = 0; i < workers; i++) worker()]);
  if (firstError != null) {
    Error.throwWithStackTrace(firstError!, firstStack!);
  }
  _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
  return [for (var n = 1; n <= partCount; n++) byNumber[n]!];
}

Future<PartRef> _sendPreEncryptedPart({
  required File encryptedFile,
  required int cipherOffset,
  required int cipherLength,
  required String uploadId,
  required int partNumber,
  required int partCount,
  required TelegramGateway gateway,
  required bool Function()? shouldPause,
  required bool Function()? shouldCancel,
}) async {
  final partBytes = Uint8List(cipherLength);
  final raf = await encryptedFile.open();
  try {
    await raf.setPosition(cipherOffset);
    var filled = 0;
    var remaining = cipherLength;
    while (remaining > 0) {
      _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
      final chunkTarget =
          remaining < _dedupChunkBytes ? remaining : _dedupChunkBytes;
      var chunkFilled = 0;
      while (chunkFilled < chunkTarget) {
        final read = await raf.readInto(
          partBytes,
          filled + chunkFilled,
          filled + chunkTarget,
        );
        if (read <= 0) {
          throw StateError(
            'encrypted file ended during part $partNumber read',
          );
        }
        chunkFilled += read;
      }
      filled += chunkTarget;
      remaining -= chunkTarget;
    }
  } finally {
    await raf.close();
  }
  _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
  return gateway.sendPart(uploadId, partNumber, partCount, partBytes);
}

void _checkStop({
  bool Function()? shouldPause,
  bool Function()? shouldCancel,
}) {
  if (shouldCancel?.call() ?? false) throw const TransferCancelled();
  if (shouldPause?.call() ?? false) throw const TransferPaused();
}

void _validateRequest({
  required int size,
  required int partBlockCount,
}) {
  if (size < 0) {
    throw ArgumentError.value(size, 'size', 'must not be negative');
  }
  if (partBlockCount <= 0) {
    throw ArgumentError.value(partBlockCount, 'partBlockCount');
  }
}

Future<List<PartRef>> _uploadParts({
  required File file,
  required List<int> fileKey,
  required int blockSize,
  required int partBlockCount,
  required int size,
  required int totalBlocks,
  required int partCount,
  required int bytesTotal,
  required String versionId,
  required String uploadId,
  required TelegramGateway gateway,
  required Map<int, PartRef> existingByNumber,
  required void Function(UploadProgress)? onProgress,
  required bool Function()? shouldPause,
  required bool Function()? shouldCancel,
  required int partConcurrency,
}) {
  final metrics = _buildPartMetrics(
    size: size,
    blockSize: blockSize,
    partBlockCount: partBlockCount,
    totalBlocks: totalBlocks,
    partCount: partCount,
  );
  return _runPartWorkers(
    metrics: metrics,
    partCount: partCount,
    bytesTotal: bytesTotal,
    versionId: versionId,
    existingByNumber: existingByNumber,
    partConcurrency: partConcurrency,
    onProgress: onProgress,
    shouldPause: shouldPause,
    shouldCancel: shouldCancel,
    reusePart: (metric, existingRef) async {
      await _verifyExistingPart(
        gateway: gateway,
        file: file,
        existing: existingRef,
        fileKey: fileKey,
        blockSize: blockSize,
        size: size,
        totalBlocks: totalBlocks,
        firstBlock: metric.firstBlock,
        blockCount: metric.blockCount,
        partLength: metric.partLength,
        shouldPause: shouldPause,
        shouldCancel: shouldCancel,
      );
      return existingRef;
    },
    sendPart: (metric) => _sendEncryptedPart(
      file: file,
      fileKey: fileKey,
      blockSize: blockSize,
      size: size,
      totalBlocks: totalBlocks,
      firstBlock: metric.firstBlock,
      blockCount: metric.blockCount,
      uploadId: uploadId,
      partNumber: metric.partNumber,
      partCount: partCount,
      gateway: gateway,
      shouldPause: shouldPause,
      shouldCancel: shouldCancel,
    ),
  );
}

Future<void> _verifyExistingPart({
  required TelegramGateway gateway,
  required File file,
  required PartRef existing,
  required List<int> fileKey,
  required int blockSize,
  required int size,
  required int totalBlocks,
  required int firstBlock,
  required int blockCount,
  required int partLength,
  required bool Function()? shouldPause,
  required bool Function()? shouldCancel,
}) async {
  validateReusedPartRef(
    part: existing,
    partNumber: existing.partNumber,
    expectedSize: partLength,
    expectedBlockCount: blockCount,
  );
  await verifyStoredPart(
    gateway: gateway,
    part: existing,
    fileKey: fileKey,
    blockSize: blockSize,
    totalBlocks: totalBlocks,
    fileSize: size,
    firstBlock: firstBlock,
    blockCount: blockCount,
    checkStop: () => _checkStop(
      shouldCancel: shouldCancel,
      shouldPause: shouldPause,
    ),
    expectedPlain: (blockIndex) => _readPlainBlock(
      file,
      size,
      blockSize,
      blockIndex,
    ),
    label: 'existing part ${existing.partNumber}',
  );
}

Future<Uint8List> _readPlainBlock(
  File file,
  int size,
  int blockSize,
  int blockIndex,
) async {
  final length = plainBlockLengthFor(size, blockSize, blockIndex);
  if (length == 0) return Uint8List(0);
  final raf = await file.open();
  try {
    await raf.setPosition(blockIndex * blockSize);
    final bytes = await raf.read(length);
    if (bytes.length != length) {
      throw const PartVerificationFailure(
        'source file ended during verification',
      );
    }
    return bytes;
  } finally {
    await raf.close();
  }
}

Future<PartRef> _sendEncryptedPart({
  required File file,
  required List<int> fileKey,
  required int blockSize,
  required int size,
  required int totalBlocks,
  required int firstBlock,
  required int blockCount,
  required String uploadId,
  required int partNumber,
  required int partCount,
  required TelegramGateway gateway,
  required bool Function()? shouldPause,
  required bool Function()? shouldCancel,
}) async {
  final partPlainLength = _partPlainLength(
    size: size,
    blockSize: blockSize,
    firstBlock: firstBlock,
    blockCount: blockCount,
  );
  final plainBytes = Uint8List(partPlainLength);
  final raf = await file.open();
  try {
    // Parts are contiguous: read into one buffer while still checking
    // cancel/pause flags at least once per 256 KiB chunk.
    await raf.setPosition(firstBlock * blockSize);
    var plainOffset = 0;
    var remaining = partPlainLength;
    while (remaining > 0) {
      _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
      final chunkTarget =
          remaining < _dedupChunkBytes ? remaining : _dedupChunkBytes;
      var chunkFilled = 0;
      while (chunkFilled < chunkTarget) {
        final read = await raf.readInto(
          plainBytes,
          plainOffset + chunkFilled,
          plainOffset + chunkTarget,
        );
        if (read <= 0) {
          final failedBlock = firstBlock + (plainOffset ~/ blockSize);
          throw StateError('file ended before block $failedBlock');
        }
        chunkFilled += read;
      }
      plainOffset += chunkTarget;
      remaining -= chunkTarget;
    }
  } finally {
    await raf.close();
  }
  _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
  final keyBytes = fileKey is Uint8List ? fileKey : Uint8List.fromList(fileKey);
  final partBytes = await CryptoWorker.instance.encryptPartBlocks(
    fileKey: keyBytes,
    firstBlockIndex: firstBlock,
    totalBlocks: totalBlocks,
    blockSize: blockSize,
    plaintext: plainBytes,
  );
  _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
  return gateway.sendPart(uploadId, partNumber, partCount, partBytes);
}

int _partPlainLength({
  required int size,
  required int blockSize,
  required int firstBlock,
  required int blockCount,
}) {
  var total = 0;
  for (var block = firstBlock; block < firstBlock + blockCount; block++) {
    total += _plainBlockLength(size, blockSize, block);
  }
  return total;
}

int _partCipherLength({
  required int size,
  required int blockSize,
  required int firstBlock,
  required int blockCount,
}) {
  var total = 0;
  for (var block = firstBlock; block < firstBlock + blockCount; block++) {
    total += _plainBlockLength(size, blockSize, block) + cipherBlockOverhead;
  }
  return total;
}

int _plainBlockLength(int size, int blockSize, int blockIndex) {
  if (size == 0) return 0;
  final start = blockIndex * blockSize;
  final remaining = size - start;
  return remaining > blockSize ? blockSize : remaining;
}

Future<String> _streamingDedupHash(
  File file,
  List<int> secret, {
  bool Function()? shouldPause,
  bool Function()? shouldCancel,
}) async {
  final native = startNativeHmacSha256(secret);
  crypto.Hmac? fallback;
  _DigestSink? sink;
  ByteConversionSink? input;
  if (native == null) {
    fallback = crypto.Hmac(crypto.sha256, secret);
    sink = _DigestSink();
    input = fallback.startChunkedConversion(sink);
  }
  try {
    final raf = await file.open();
    try {
      final buffer = Uint8List(_dedupChunkBytes);
      var chunks = 0;
      while (true) {
        _checkStop(shouldCancel: shouldCancel, shouldPause: shouldPause);
        final read = await raf.readInto(buffer);
        if (read == 0) break;
        if (native != null) {
          native.add(Uint8List.sublistView(buffer, 0, read));
        } else {
          input!.add(Uint8List.sublistView(buffer, 0, read));
        }
        chunks++;
        // File reads yield, but a cached read can complete without a frame.
        // Give the event loop a turn at least once per MiB of hashing.
        if (chunks % 4 == 0) {
          await Future<void>.delayed(Duration.zero);
        }
      }
    } finally {
      await raf.close();
    }
    final Uint8List digestBytes;
    if (native != null) {
      digestBytes = native.finish();
    } else {
      input!.close();
      final digest = sink!.value;
      if (digest == null) {
        throw StateError('dedup hash was not produced');
      }
      digestBytes = Uint8List.fromList(digest.bytes);
    }
    final buffer = StringBuffer();
    for (final byte in digestBytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  } finally {
    native?.close();
  }
}

class _DigestSink implements Sink<crypto.Digest> {
  crypto.Digest? value;

  @override
  void add(crypto.Digest data) {
    value = data;
  }

  @override
  void close() {}
}
