import 'dart:typed_data';

import '../core_crypto/block_crypto.dart';
import '../core_crypto/crypto_worker.dart';
import '../core_models/models.dart';
import '../telegram_gateway/gateway.dart';

class UploadResult {
  const UploadResult({required this.version, required this.parts});

  final FileVersion version;
  final List<PartRef> parts;
}

/// A stored part did not match the expected geometry or failed decryption.
class PartVerificationFailure extends GatewayFailure {
  const PartVerificationFailure(super.message);
}

/// Single parts up to this size verify every block instead of just the first
/// and last block.
const int maxSinglePartVerifyBytes = 8 * 1024 * 1024;
const int _maxSinglePartVerifyBlocks = 1024;

/// Plaintext byte length of [blockIndex] in a file of [fileSize] bytes.
int plainBlockLengthFor(int fileSize, int blockSize, int blockIndex) {
  if (fileSize == 0) return 0;
  final start = blockIndex * blockSize;
  final remaining = fileSize - start;
  if (remaining <= 0) return 0;
  return remaining > blockSize ? blockSize : remaining;
}

/// Ciphertext byte length of one part holding [blockCount] blocks starting
/// at [firstBlock].
int partCipherLengthFor({
  required int size,
  required int blockSize,
  required int firstBlock,
  required int blockCount,
}) {
  var total = 0;
  for (var block = firstBlock; block < firstBlock + blockCount; block++) {
    total += plainBlockLengthFor(size, blockSize, block) + cipherBlockOverhead;
  }
  return total;
}

/// Checks an existing gateway part header against the expected part shape.
void validateReusedPartRef({
  required PartRef part,
  required int partNumber,
  required int expectedSize,
  required int expectedBlockCount,
}) {
  if (part.partNumber != partNumber) {
    throw PartVerificationFailure(
      'existing part number ${part.partNumber} is not $partNumber',
    );
  }
  if (part.size != expectedSize) {
    throw PartVerificationFailure(
      'existing part $partNumber has size ${part.size}, expected $expectedSize',
    );
  }
  if (part.blockCount != 0 && part.blockCount != expectedBlockCount) {
    throw PartVerificationFailure(
      'existing part $partNumber has ${part.blockCount} blocks, '
      'expected $expectedBlockCount',
    );
  }
}

/// Checks every part ref covers the file version geometry in order.
void validateVersionParts({
  required FileVersion version,
  required List<PartRef> parts,
}) {
  if (version.blockSize <= 0 || version.partBlockCount <= 0) {
    throw const PartVerificationFailure('invalid version block geometry');
  }
  final totalBlocks = totalBlocksFor(version.size, version.blockSize);
  if (version.totalBlocks != totalBlocks) {
    throw PartVerificationFailure(
      'version ${version.id} block count ${version.totalBlocks} does not '
      'match size ${version.size}',
    );
  }
  final expectedPartCount =
      (totalBlocks + version.partBlockCount - 1) ~/ version.partBlockCount;
  if (parts.length != expectedPartCount) {
    throw PartVerificationFailure(
      'version ${version.id} has ${parts.length} parts, '
      'expected $expectedPartCount',
    );
  }
  final byNumber = <int, PartRef>{};
  for (final part in parts) {
    if (byNumber.containsKey(part.partNumber)) {
      throw PartVerificationFailure(
        'version ${version.id} has duplicate part ${part.partNumber}',
      );
    }
    byNumber[part.partNumber] = part;
  }
  var offset = 0;
  for (var index = 0; index < expectedPartCount; index++) {
    offset +=
        _validateVersionPartAt(version, byNumber, index, offset, totalBlocks);
  }
}

int _validateVersionPartAt(
  FileVersion version,
  Map<int, PartRef> byNumber,
  int index,
  int offset,
  int totalBlocks,
) {
  final number = index + 1;
  final part = byNumber[number];
  if (part == null) {
    throw PartVerificationFailure(
      'version ${version.id} is missing part $number',
    );
  }
  final firstBlock = index * version.partBlockCount;
  final remaining = totalBlocks - firstBlock;
  final blockCount =
      remaining < version.partBlockCount ? remaining : version.partBlockCount;
  final length = partCipherLengthFor(
    size: version.size,
    blockSize: version.blockSize,
    firstBlock: firstBlock,
    blockCount: blockCount,
  );
  if (part.offset != offset ||
      part.size != length ||
      part.blockCount != blockCount) {
    throw PartVerificationFailure(
      'version ${version.id} part $number geometry does not match',
    );
  }
  return length;
}

/// Downloads and authenticates representative blocks of one stored part.
///
/// Always checks the first and last block of the part. When [expectedPlain]
/// is given, decrypted blocks are also compared with the source plaintext.
Future<void> verifyStoredPart({
  required TelegramGateway gateway,
  required PartRef part,
  required List<int> fileKey,
  required int blockSize,
  required int totalBlocks,
  required int fileSize,
  required int firstBlock,
  required int blockCount,
  bool allBlocks = false,
  void Function()? checkStop,
  Future<Uint8List> Function(int blockIndex)? expectedPlain,
  String? label,
}) async {
  final name = label ?? 'part ${part.partNumber}';
  if (blockCount <= 0 ||
      firstBlock < 0 ||
      firstBlock + blockCount > totalBlocks) {
    throw PartVerificationFailure('$name has invalid block geometry');
  }
  for (final relative in _blocksToVerify(blockCount, allBlocks)) {
    checkStop?.call();
    await _verifyStoredBlock(
      gateway: gateway,
      part: part,
      fileKey: fileKey,
      blockSize: blockSize,
      totalBlocks: totalBlocks,
      fileSize: fileSize,
      firstBlock: firstBlock,
      relative: relative,
      expectedPlain: expectedPlain,
      label: name,
    );
  }
}

Future<void> _verifyStoredBlock({
  required TelegramGateway gateway,
  required PartRef part,
  required List<int> fileKey,
  required int blockSize,
  required int totalBlocks,
  required int fileSize,
  required int firstBlock,
  required int relative,
  required Future<Uint8List> Function(int blockIndex)? expectedPlain,
  required String label,
}) async {
  final blockIndex = firstBlock + relative;
  final plainLength = plainBlockLengthFor(fileSize, blockSize, blockIndex);
  final cipherLength = plainLength + cipherBlockOverhead;
  final offset = relative * (blockSize + cipherBlockOverhead);
  final cipher = await gateway.downloadRange(
    part.remoteFileId,
    offset,
    cipherLength,
  );
  if (cipher.length != cipherLength) {
    throw PartVerificationFailure('$label block $relative is incomplete');
  }
  final plain = _decryptVerifiedBlock(
    fileKey,
    blockIndex,
    totalBlocks,
    cipher,
    '$label block $relative',
  );
  if (expectedPlain == null) return;
  final expected = await expectedPlain(blockIndex);
  if (!_sameBytes(plain, expected)) {
    throw PartVerificationFailure(
        '$label block $relative does not match source');
  }
}

/// Authenticates representative blocks from a full part ciphertext in memory.
void verifyPartCipherBytes({
  required Uint8List cipherBytes,
  required List<int> fileKey,
  required int blockSize,
  required int totalBlocks,
  required int fileSize,
  required int firstBlock,
  required int blockCount,
  bool allBlocks = false,
  String? label,
}) {
  final name = label ?? 'part';
  if (blockCount <= 0 ||
      firstBlock < 0 ||
      firstBlock + blockCount > totalBlocks) {
    throw PartVerificationFailure('$name has invalid block geometry');
  }
  final expectedLength = partCipherLengthFor(
    size: fileSize,
    blockSize: blockSize,
    firstBlock: firstBlock,
    blockCount: blockCount,
  );
  if (cipherBytes.length != expectedLength) {
    throw PartVerificationFailure(
      '$name has ${cipherBytes.length} bytes, expected $expectedLength',
    );
  }
  for (final relative in _blocksToVerify(blockCount, allBlocks)) {
    final blockIndex = firstBlock + relative;
    final plainLength = plainBlockLengthFor(fileSize, blockSize, blockIndex);
    final cipherLength = plainLength + cipherBlockOverhead;
    final offset = relative * (blockSize + cipherBlockOverhead);
    _decryptVerifiedBlock(
      fileKey,
      blockIndex,
      totalBlocks,
      Uint8List.sublistView(cipherBytes, offset, offset + cipherLength),
      '$name block $relative',
    );
  }
}

/// Verifies a single-part version: every block for bounded parts, otherwise
/// the first and last block.
Future<void> verifySinglePart({
  required TelegramGateway gateway,
  required FileVersion version,
  required PartRef part,
  required List<int> fileKey,
  void Function()? checkStop,
}) async {
  checkStop?.call();
  final verifyAll = part.blockCount <= _maxSinglePartVerifyBlocks &&
      part.size <= maxSinglePartVerifyBytes;
  if (part.size <= maxSinglePartVerifyBytes) {
    final bytes = await gateway.downloadRange(part.remoteFileId, 0, part.size);
    if (bytes.length != part.size) {
      throw const PartVerificationFailure('single part read was incomplete');
    }
    await CryptoWorker.instance.verifyPartCipherBlocks(
      cipherBytes: bytes,
      fileKey: fileKey,
      blockSize: version.blockSize,
      totalBlocks: version.totalBlocks,
      fileSize: version.size,
      firstBlock: 0,
      blockCount: part.blockCount,
      allBlocks: verifyAll,
      label: 'version ${version.id} part ${part.partNumber}',
    );
    return;
  }
  await verifyStoredPart(
    gateway: gateway,
    part: part,
    fileKey: fileKey,
    blockSize: version.blockSize,
    totalBlocks: version.totalBlocks,
    fileSize: version.size,
    firstBlock: 0,
    blockCount: part.blockCount,
    checkStop: checkStop,
    label: 'version ${version.id} part ${part.partNumber}',
  );
}

Uint8List _decryptVerifiedBlock(
  List<int> fileKey,
  int blockIndex,
  int totalBlocks,
  List<int> cipher,
  String label,
) {
  try {
    return decryptBlock(fileKey, blockIndex, totalBlocks, cipher);
  } on Object {
    throw PartVerificationFailure('$label failed authentication');
  }
}

List<int> _blocksToVerify(int blockCount, bool allBlocks) {
  if (allBlocks || blockCount <= 2) {
    return [for (var i = 0; i < blockCount; i++) i];
  }
  return [0, blockCount - 1];
}

bool _sameBytes(List<int> left, List<int> right) {
  if (left.length != right.length) return false;
  for (var i = 0; i < left.length; i++) {
    if (left[i] != right[i]) return false;
  }
  return true;
}

/// Upload plaintext through [gateway] as encrypted blocks grouped in parts.
///
/// Idempotent resume: parts the gateway already lists for [uploadId] are
/// skipped, never resent. Encryption is deterministic for a given
/// [fileKey], so a retry with the same arguments reproduces the same
/// ciphertext for the parts it still has to send. A mid-upload failure
/// propagates and already sent parts stay in storage.
///
/// [fileKey] is the per-file key. [wrappingKey] and [dedupSecret] come
/// from the master key through deriveOrbitKey with the filewrap and
/// dedup labels. The wrapping key must never derive from the file key.
/// The dedup secret must stay constant across the vault or equal
/// content under different file keys will never match.
Future<UploadResult> uploadFile({
  required List<int> plaintext,
  required List<int> fileKey,
  required List<int> wrappingKey,
  required List<int> dedupSecret,
  required int blockSize,
  required int partBlockCount,
  required String uploadId,
  required String nodeId,
  required TelegramGateway gateway,
  required HybridClock Function() clockFactory,
}) async {
  final plainTextBytes = Uint8List.fromList(plaintext);
  final plainBlocks = chunkPlaintext(plainTextBytes, blockSize);
  final totalBlocks = plainBlocks.length;
  final cipherBlocks = [
    for (var i = 0; i < totalBlocks; i++)
      encryptBlock(fileKey, i, totalBlocks, plainBlocks[i]),
  ];
  final version = _buildVersion(
    uploadId: uploadId,
    nodeId: nodeId,
    plainTextBytes: plainTextBytes,
    fileKey: fileKey,
    blockSize: blockSize,
    partBlockCount: partBlockCount,
    totalBlocks: totalBlocks,
    dedupSecret: dedupSecret,
    wrappingKey: wrappingKey,
    clockFactory: clockFactory,
  );
  final parts = await _sendParts(
    gateway: gateway,
    uploadId: uploadId,
    versionId: version.id,
    cipherBlocks: cipherBlocks,
    partBlockCount: partBlockCount,
    fileKey: fileKey,
    blockSize: blockSize,
    totalBlocks: totalBlocks,
    plainTextBytes: plainTextBytes,
  );
  return UploadResult(version: version, parts: parts);
}

FileVersion _buildVersion({
  required String uploadId,
  required String nodeId,
  required Uint8List plainTextBytes,
  required List<int> fileKey,
  required int blockSize,
  required int partBlockCount,
  required int totalBlocks,
  required List<int> dedupSecret,
  required List<int> wrappingKey,
  required HybridClock Function() clockFactory,
}) {
  return FileVersion(
    id: 'version-$uploadId',
    nodeId: nodeId,
    size: plainTextBytes.length,
    blockSize: blockSize,
    partBlockCount: partBlockCount,
    totalBlocks: totalBlocks,
    wrappedFileKey: wrapFileKey(wrappingKey, fileKey),
    dedupHash: dedupHash(dedupSecret, plainTextBytes),
    createdClock: clockFactory(),
  );
}

Future<List<PartRef>> _sendParts({
  required TelegramGateway gateway,
  required String uploadId,
  required String versionId,
  required List<Uint8List> cipherBlocks,
  required int partBlockCount,
  required List<int> fileKey,
  required int blockSize,
  required int totalBlocks,
  required Uint8List plainTextBytes,
}) async {
  final grouped = splitBlocksIntoParts(cipherBlocks, partBlockCount);
  final existing = await gateway.listPartRefs(uploadId);
  final existingByNumber = {for (final r in existing) r.partNumber: r};
  final refs = <PartRef>[];
  var offset = 0;
  for (var i = 0; i < grouped.length; i++) {
    final partBytes = _concat(grouped[i]);
    final ref = await _sendOrReusePart(
      gateway: gateway,
      uploadId: uploadId,
      partIndex: i,
      partCount: grouped.length,
      partBytes: partBytes,
      versionId: versionId,
      offset: offset,
      firstBlock: i * partBlockCount,
      blockCount: grouped[i].length,
      existing: existingByNumber[i + 1],
      fileKey: fileKey,
      blockSize: blockSize,
      totalBlocks: totalBlocks,
      plainTextBytes: plainTextBytes,
    );
    refs.add(ref);
    offset += partBytes.length;
  }
  return refs;
}

Future<PartRef> _sendOrReusePart({
  required TelegramGateway gateway,
  required String uploadId,
  required int partIndex,
  required int partCount,
  required Uint8List partBytes,
  required String versionId,
  required int offset,
  required int firstBlock,
  required int blockCount,
  required PartRef? existing,
  required List<int> fileKey,
  required int blockSize,
  required int totalBlocks,
  required Uint8List plainTextBytes,
}) async {
  final partNumber = partIndex + 1;
  if (existing != null) {
    await _verifyExistingUploadPart(
      gateway: gateway,
      existing: existing,
      partNumber: partNumber,
      partSize: partBytes.length,
      blockCount: blockCount,
      firstBlock: firstBlock,
      fileKey: fileKey,
      blockSize: blockSize,
      totalBlocks: totalBlocks,
      plainTextBytes: plainTextBytes,
    );
  }
  final sent = existing ??
      await gateway.sendPart(uploadId, partNumber, partCount, partBytes);
  return PartRef(
    versionId: versionId,
    partNumber: partNumber,
    chatId: sent.chatId,
    messageId: sent.messageId,
    remoteFileId: sent.remoteFileId,
    remoteUniqueId: sent.remoteUniqueId,
    offset: offset,
    size: partBytes.length,
    blockCount: blockCount,
  );
}

Future<void> _verifyExistingUploadPart({
  required TelegramGateway gateway,
  required PartRef existing,
  required int partNumber,
  required int partSize,
  required int blockCount,
  required int firstBlock,
  required List<int> fileKey,
  required int blockSize,
  required int totalBlocks,
  required Uint8List plainTextBytes,
}) async {
  validateReusedPartRef(
    part: existing,
    partNumber: partNumber,
    expectedSize: partSize,
    expectedBlockCount: blockCount,
  );
  await verifyStoredPart(
    gateway: gateway,
    part: existing,
    fileKey: fileKey,
    blockSize: blockSize,
    totalBlocks: totalBlocks,
    fileSize: plainTextBytes.length,
    firstBlock: firstBlock,
    blockCount: blockCount,
    expectedPlain: (blockIndex) async {
      final start = blockIndex * blockSize;
      final length = plainBlockLengthFor(
        plainTextBytes.length,
        blockSize,
        blockIndex,
      );
      return Uint8List.sublistView(plainTextBytes, start, start + length);
    },
    label: 'existing part $partNumber',
  );
}

Uint8List _concat(List<Uint8List> chunks) {
  final builder = BytesBuilder(copy: false);
  for (final chunk in chunks) {
    builder.add(chunk);
  }
  return builder.takeBytes();
}

/// Download and decrypt a plaintext range from stored parts.
/// Only cipher blocks overlapping the range are fetched from the gateway.
/// Consecutive needed blocks within the same part are batched into one
/// `gateway.downloadRange` call.
Future<Uint8List> downloadRangeFromParts({
  required List<PartRef> parts,
  required FileVersion version,
  required List<int> fileKey,
  required TelegramGateway gateway,
  required int start,
  required int length,
}) async {
  if (start < 0) throw RangeError.value(start, 'start');
  if (length < 0) throw RangeError.value(length, 'length');
  final needed = blockIndicesOverlapping(
    start,
    length,
    version.blockSize,
    version.size,
  );
  if (needed.isEmpty) {
    return decryptRange(
      getCipherBlock: (_) => throw StateError('unexpected block fetch'),
      fileKey: fileKey,
      start: start,
      length: length,
      blockSize: version.blockSize,
      totalPlainSize: version.size,
    );
  }
  final fetched = await _fetchCipherBlocksBatched(
    parts: parts,
    version: version,
    gateway: gateway,
    blockIndices: needed,
  );
  final keyBytes = fileKey is Uint8List ? fileKey : Uint8List.fromList(fileKey);
  final cipherBlocks = [for (final index in needed) fetched[index]!];
  final plainBlocks = await CryptoWorker.instance.decryptRangeBlocks(
    fileKey: keyBytes,
    totalBlocks: totalBlocksFor(version.size, version.blockSize),
    blockIndices: needed,
    cipherBlocks: cipherBlocks,
  );
  final rawEnd = start + length;
  final end = rawEnd > version.size ? version.size : rawEnd;
  if (end <= start) return Uint8List(0);
  final out = Uint8List(end - start);
  for (var i = 0; i < needed.length; i++) {
    final index = needed[i];
    final plain = plainBlocks[i];
    final blockStart = index * version.blockSize;
    final from = start > blockStart ? start - blockStart : 0;
    var to = end - blockStart;
    if (to > plain.length) to = plain.length;
    if (to <= from) continue;
    out.setRange(
      blockStart + from - start,
      blockStart + to - start,
      plain,
      from,
    );
  }
  return out;
}

/// Reassemble the whole file byte exact from its parts.
Future<Uint8List> reassemble({
  required List<PartRef> parts,
  required FileVersion version,
  required List<int> fileKey,
  required TelegramGateway gateway,
}) {
  return downloadRangeFromParts(
    parts: parts,
    version: version,
    fileKey: fileKey,
    gateway: gateway,
    start: 0,
    length: version.size,
  );
}

Future<Map<int, Uint8List>> _fetchCipherBlocksBatched({
  required List<PartRef> parts,
  required FileVersion version,
  required TelegramGateway gateway,
  required List<int> blockIndices,
}) async {
  final fetched = <int, Uint8List>{};
  final stride = version.blockSize + cipherBlockOverhead;
  var pos = 0;
  while (pos < blockIndices.length) {
    final firstIndex = blockIndices[pos];
    final firstOffset = firstIndex * stride;
    final part = _partContaining(parts, firstOffset);
    final runIntraOffset = firstOffset - part.offset;
    var runLength = _cipherBlockLength(version, firstIndex);
    final runBlocks = <({int index, int offsetInRun, int length})>[
      (index: firstIndex, offsetInRun: 0, length: runLength),
    ];
    var lastIndex = firstIndex;
    pos++;
    while (pos < blockIndices.length) {
      final nextIndex = blockIndices[pos];
      if (nextIndex != lastIndex + 1) break;
      final nextOffset = nextIndex * stride;
      if (nextOffset < part.offset || nextOffset >= part.offset + part.size) {
        break;
      }
      final nextLength = _cipherBlockLength(version, nextIndex);
      if (nextOffset - part.offset != runIntraOffset + runLength) break;
      runBlocks.add(
        (index: nextIndex, offsetInRun: runLength, length: nextLength),
      );
      runLength += nextLength;
      lastIndex = nextIndex;
      pos++;
    }
    final runBytes = await gateway.downloadRange(
      part.remoteFileId,
      runIntraOffset,
      runLength,
    );
    for (final entry in runBlocks) {
      final sliceStart = entry.offsetInRun;
      if (sliceStart >= runBytes.length) {
        fetched[entry.index] = Uint8List(0);
      } else {
        final sliceEnd = sliceStart + entry.length;
        fetched[entry.index] = Uint8List.sublistView(
          runBytes,
          sliceStart,
          sliceEnd > runBytes.length ? runBytes.length : sliceEnd,
        );
      }
    }
  }
  return fetched;
}

int _cipherBlockLength(FileVersion version, int blockIndex) {
  final plain = _plainBlockLength(version, blockIndex);
  return plain + cipherBlockOverhead;
}

int _plainBlockLength(FileVersion version, int blockIndex) {
  if (version.size == 0) return 0;
  final start = blockIndex * version.blockSize;
  final end = start + version.blockSize;
  return end > version.size ? version.size - start : version.blockSize;
}

PartRef _partContaining(List<PartRef> parts, int cipherOffset) {
  for (final part in parts) {
    if (cipherOffset >= part.offset && cipherOffset < part.offset + part.size) {
      return part;
    }
  }
  throw GatewayFailure('no part contains cipher offset $cipherOffset');
}
