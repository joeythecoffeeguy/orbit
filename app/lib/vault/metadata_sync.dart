import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../core_crypto/block_cipher.dart';
import '../core_crypto/crypto_worker.dart';
import '../core_models/models.dart';
import '../core_sync/op_log.dart';
import '../db/database.dart';

const int metadataFormatVersion = 1;
const int metadataNonceLength = 24;
const int metadataMacLength = 16;

/// Magic header for a single gzip-compressed snapshot payload (`"OZ\x01\x00"`).
/// Legacy plain-JSON snapshots start with `{` (`0x7B`), never `0x4F`.
const List<int> snapshotGzipMagic = <int>[0x4F, 0x5A, 0x01, 0x00];

/// Magic header for a chunked gzip-compressed snapshot payload (`"OZ\x02\x00"`).
/// Followed by: `snapshotId(16) || chunkIndex(u32 BE) || chunkCount(u32 BE) ||
/// opCount(u32 BE) || gzipSlice`.
const List<int> snapshotChunkMagic = <int>[0x4F, 0x5A, 0x02, 0x00];

/// Total header length in bytes for a chunked snapshot plaintext message.
const int snapshotChunkHeaderBytes = 4 + 16 + 4 + 4 + 4;

/// Returns true when [bytes] starts with either [snapshotGzipMagic] or
/// [snapshotChunkMagic].
bool isSnapshotMagic(Uint8List bytes) =>
    _startsWith(bytes, snapshotGzipMagic) ||
    _startsWith(bytes, snapshotChunkMagic);

bool _startsWith(Uint8List bytes, List<int> prefix) {
  if (bytes.length < prefix.length) return false;
  for (var i = 0; i < prefix.length; i++) {
    if (bytes[i] != prefix[i]) return false;
  }
  return true;
}

bool _bytesEqual(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String _toHex(Uint8List bytes) {
  final buffer = StringBuffer();
  for (final byte in bytes) {
    buffer.write(byte.toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

class MetadataFormatError implements Exception {
  const MetadataFormatError(this.message);

  final String message;

  @override
  String toString() => 'MetadataFormatError: $message';
}

/// Metadata transport. A live implementation would post to the vault channel;
/// [InMemoryMetadataGateway] stands in for it in tests.
abstract class MetadataGateway {
  Future<void> postMessage(List<int> bytes);

  Future<List<Uint8List>> loadMessages();
}

/// One stored metadata message with an opaque gateway id that can be
/// passed back to [MutableMetadataGateway.deleteMessages].
class StoredMetadataMessage {
  const StoredMetadataMessage({required this.id, required this.bytes});

  final String? id;
  final Uint8List bytes;
}

/// A [MetadataGateway] that can list stable ids and delete messages, which
/// lets [MetadataSync.compact] prune logs after a snapshot.
abstract interface class MutableMetadataGateway implements MetadataGateway {
  Future<List<StoredMetadataMessage>> loadStoredMessages();

  Future<void> deleteMessages(Iterable<String> ids);
}

class InMemoryMetadataGateway
    implements MetadataGateway, MutableMetadataGateway {
  final List<StoredMetadataMessage> _messages = [];
  var _nextId = 0;

  int get messageCount => _messages.length;

  @override
  Future<void> postMessage(List<int> bytes) async {
    _messages.add(
      StoredMetadataMessage(
        id: 'memory-${_nextId++}',
        bytes: Uint8List.fromList(bytes),
      ),
    );
  }

  @override
  Future<List<Uint8List>> loadMessages() async =>
      [for (final message in _messages) Uint8List.fromList(message.bytes)];

  @override
  Future<List<StoredMetadataMessage>> loadStoredMessages() async => [
        for (final message in _messages)
          StoredMetadataMessage(
            id: message.id,
            bytes: Uint8List.fromList(message.bytes),
          ),
      ];

  @override
  Future<void> deleteMessages(Iterable<String> ids) async {
    final remove = ids.toSet();
    _messages.removeWhere((message) => remove.contains(message.id));
  }
}

class VaultSnapshot {
  const VaultSnapshot({
    required this.nodes,
    required this.versions,
    required this.opCount,
    this.bundles = const <BundleRow>[],
    this.entries = const <BundleEntryRow>[],
    this.appliedOpIds = const <String>[],
  });

  final List<OrbitNode> nodes;
  final List<VersionWithParts> versions;
  final int opCount;

  /// Bundle stream rows and member entries. Empty in snapshots written
  /// before bundling shipped, and parsed as empty for those files.
  final List<BundleRow> bundles;
  final List<BundleEntryRow> entries;

  /// Op ids reflected in this snapshot. Compaction deletes exactly these
  /// ops from a mutable gateway, never a concurrent op it might not have
  /// seen.
  final List<String> appliedOpIds;
}

class RestoreResult {
  const RestoreResult({
    required this.nodes,
    required this.versions,
    required this.ops,
    required this.hasSnapshot,
  });

  final int nodes;
  final int versions;
  final int ops;
  final bool hasSnapshot;

  bool get foundNothing => ops == 0 && !hasSnapshot;
}

/// Append-only encrypted metadata log plus compacted snapshots.
///
/// Ops use the metadata key, snapshots use the snapshot key, and both bind the
/// vault id and format version as AAD. Supports single `"t":"op"` entries,
/// batched `"t":"ops"` entries, legacy plain-JSON snapshots, single gzipped
/// snapshots (`OZ\x01\x00`), and chunked gzipped snapshots (`OZ\x02\x00`).
class MetadataSync {
  MetadataSync({
    required MetadataGateway gateway,
    required List<int> metadataKey,
    required List<int> snapshotKey,
    required String vaultId,
    int maxSnapshotChunkBytes = 4 * 1024 * 1024,
    bool compressSnapshots = true,
    Random? random,
  })  : _gateway = gateway,
        _metadataKey = Uint8List.fromList(metadataKey),
        _snapshotKey = Uint8List.fromList(snapshotKey),
        _vaultId = vaultId,
        _maxSnapshotChunkBytes = maxSnapshotChunkBytes,
        _compressSnapshots = compressSnapshots,
        _random = random ?? Random.secure() {
    if (metadataKey.length != 32 || snapshotKey.length != 32) {
      throw ArgumentError('metadata and snapshot keys must be 32 bytes');
    }
    if (maxSnapshotChunkBytes <= 0) {
      throw ArgumentError.value(
        maxSnapshotChunkBytes,
        'maxSnapshotChunkBytes',
        'must be positive',
      );
    }
  }

  final MetadataGateway _gateway;
  final Uint8List _metadataKey;
  final Uint8List _snapshotKey;
  final String _vaultId;
  final int _maxSnapshotChunkBytes;
  final bool _compressSnapshots;
  final Random _random;

  late final Uint8List _aad = Uint8List.fromList([
    ...utf8.encode(_vaultId),
    metadataFormatVersion,
  ]);

  Future<void> appendOp(OrbitOp op) async {
    final message = _encrypt(_opToJson(op), _metadataKey);
    await _gateway.postMessage(message);
  }

  /// Appends [ops] to the log. Empty lists are ignored, single-op lists use
  /// the exact legacy `"t":"op"` message format, and larger batches pack all
  /// ops into one `"t":"ops"` message.
  Future<void> appendOpsBatch(List<OrbitOp> ops) async {
    if (ops.isEmpty) return;
    if (ops.length == 1) {
      return appendOp(ops.single);
    }
    final payload = <String, Object?>{
      't': 'ops',
      'ops': [for (final op in ops) _opToJson(op)],
    };
    final plaintext = Uint8List.fromList(utf8.encode(jsonEncode(payload)));
    final message = await CryptoWorker.instance.sealMetadataPayload(
      key: _metadataKey,
      nonce: _nextNonce(),
      aad: _aad,
      plaintext: plaintext,
    );
    await _gateway.postMessage(message);
  }

  Future<List<OrbitOp>> loadOps() async =>
      (await _loadAll(parseSnapshots: false)).ops;

  Future<void> saveSnapshot(VaultSnapshot snapshot) async {
    if (snapshot.opCount < 0 || snapshot.opCount > 0xFFFFFFFF) {
      throw ArgumentError.value(
        snapshot.opCount,
        'snapshot.opCount',
        'must fit in an unsigned 32-bit integer',
      );
    }
    final jsonBytes =
        Uint8List.fromList(utf8.encode(jsonEncode(_snapshotToJson(snapshot))));
    if (!_compressSnapshots && jsonBytes.length <= _maxSnapshotChunkBytes) {
      final message = await CryptoWorker.instance.sealMetadataPayload(
        key: _snapshotKey,
        nonce: _nextNonce(),
        aad: _aad,
        plaintext: jsonBytes,
      );
      await _gateway.postMessage(message);
      return;
    }

    final compressed = Uint8List.fromList(gzip.encode(jsonBytes));
    if (compressed.length <= _maxSnapshotChunkBytes) {
      final payload = Uint8List(snapshotGzipMagic.length + compressed.length);
      payload.setRange(0, snapshotGzipMagic.length, snapshotGzipMagic);
      payload.setRange(snapshotGzipMagic.length, payload.length, compressed);
      final message = await CryptoWorker.instance.sealMetadataPayload(
        key: _snapshotKey,
        nonce: _nextNonce(),
        aad: _aad,
        plaintext: payload,
      );
      await _gateway.postMessage(message);
      return;
    }

    final chunkCount = (compressed.length + _maxSnapshotChunkBytes - 1) ~/
        _maxSnapshotChunkBytes;
    final snapshotId = Uint8List(16);
    for (var i = 0; i < snapshotId.length; i++) {
      snapshotId[i] = _random.nextInt(256);
    }
    for (var chunkIndex = 0; chunkIndex < chunkCount; chunkIndex++) {
      final start = chunkIndex * _maxSnapshotChunkBytes;
      final end = min(start + _maxSnapshotChunkBytes, compressed.length);
      final sliceLength = end - start;
      final payload = Uint8List(snapshotChunkHeaderBytes + sliceLength);
      payload.setRange(0, snapshotChunkMagic.length, snapshotChunkMagic);
      payload.setRange(4, 20, snapshotId);
      final header =
          ByteData.sublistView(payload, 20, snapshotChunkHeaderBytes);
      header.setUint32(0, chunkIndex, Endian.big);
      header.setUint32(4, chunkCount, Endian.big);
      header.setUint32(8, snapshot.opCount, Endian.big);
      payload.setRange(
          snapshotChunkHeaderBytes, payload.length, compressed, start);
      final message = await CryptoWorker.instance.sealMetadataPayload(
        key: _snapshotKey,
        nonce: _nextNonce(),
        aad: _aad,
        plaintext: payload,
      );
      await _gateway.postMessage(message);
    }
  }

  Future<VaultSnapshot?> loadLatestSnapshot() async =>
      (await _loadAll(parseOps: false)).latestSnapshot;

  Future<({List<OrbitOp> ops, VaultSnapshot? latestSnapshot})>
      loadSummary() async {
    final loaded = await _loadAll();
    return (ops: loaded.ops, latestSnapshot: loaded.latestSnapshot);
  }

  /// Deletes ops listed in the latest snapshot, every older snapshot, and
  /// orphaned incomplete chunk sets strictly older than the latest complete
  /// snapshot. Returns the number of stored messages removed. Gateways without
  /// stable message ids are left untouched.
  Future<int> compact() async => (await _compactMessages()).removed;

  /// Compacts in a single decrypt pass only when every stored op id is already
  /// present in [appliedOpIds]. Returns the count removed and the remaining op
  /// ids (or null when the gateway is immutable).
  Future<({int removed, Set<String>? remainingOpIds})> compactIfApplied(
    Set<String> appliedOpIds,
  ) =>
      _compactMessages(requireAllOpsIn: appliedOpIds);

  Future<({int removed, Set<String>? remainingOpIds})> _compactMessages({
    Set<String>? requireAllOpsIn,
  }) async {
    final gateway = _gateway;
    if (gateway is! MutableMetadataGateway) {
      return (removed: 0, remainingOpIds: null);
    }
    final stored = await gateway.loadStoredMessages();
    final opMessages = <({StoredMetadataMessage message, List<OrbitOp> ops})>[];
    final snapshotDecoder = _SnapshotLogDecoder(parseSnapshots: true);
    for (var i = 0; i < stored.length; i++) {
      final message = stored[i];
      final metadataBytes = _tryDecryptBytes(message.bytes, _metadataKey);
      if (metadataBytes != null) {
        final metadata = _decodeJsonObject(metadataBytes);
        opMessages.add((message: message, ops: _parseMetadataOps(metadata)));
        continue;
      }
      final snapshotBytes = _tryDecryptBytes(message.bytes, _snapshotKey);
      if (snapshotBytes == null) {
        throw const MetadataFormatError('message failed authentication');
      }
      snapshotDecoder.add(
        snapshotBytes,
        messageIndex: i,
        messageId: message.id,
      );
    }
    final allOpIds = {
      for (final entry in opMessages)
        for (final op in entry.ops) op.id,
    };
    if (requireAllOpsIn != null && !allOpIds.every(requireAllOpsIn.contains)) {
      return (removed: 0, remainingOpIds: allOpIds);
    }
    final snapshots = snapshotDecoder.completeSnapshots;
    if (snapshots.isEmpty) {
      return (removed: 0, remainingOpIds: allOpIds);
    }
    final latest = snapshots.last;
    final applied = latest.snapshot.appliedOpIds.toSet();
    final unseenOpIds = {
      for (final id in allOpIds)
        if (!applied.contains(id)) id,
    };
    final remove = <String>{
      for (final entry in opMessages)
        if (entry.message.id != null &&
            entry.ops.isNotEmpty &&
            entry.ops.every((op) => applied.contains(op.id)))
          entry.message.id!,
      for (final entry in snapshots)
        if (!identical(entry, latest) &&
            !entry.snapshot.appliedOpIds.any(unseenOpIds.contains) &&
            !(unseenOpIds.isNotEmpty && entry.snapshot.appliedOpIds.isEmpty))
          ...entry.messageIds,
      for (final id in snapshotDecoder.orphanedIncompleteMessageIds(
        olderThanIndex: latest.completionIndex,
      ))
        id,
    };
    if (remove.isEmpty) {
      return (removed: 0, remainingOpIds: allOpIds);
    }
    await gateway.deleteMessages(remove);
    final remainingOpIds = {
      for (final entry in opMessages)
        if (entry.message.id == null || !remove.contains(entry.message.id))
          for (final op in entry.ops) op.id,
    };
    return (removed: remove.length, remainingOpIds: remainingOpIds);
  }

  /// Writes the latest snapshot and then replays the whole op log through
  /// [OpReducer]. The full log is still on the channel in Phase 1, so replaying
  /// from the start keeps field clocks correct without compacting history.
  Future<RestoreResult> restoreInto(OrbitDatabase db) async {
    final loaded = await _loadAll();
    final snapshot = loaded.latestSnapshot;
    var snapshotNodes = snapshot?.nodes ?? const <OrbitNode>[];
    var snapshotVersions = snapshot?.versions ?? const <VersionWithParts>[];
    if (snapshot != null) {
      final pendingNodeIds = <String>{};
      final syncedNodeIds = <String>{};
      for (final entry in snapshotVersions) {
        if (_isPendingUploadParts(entry.parts)) {
          pendingNodeIds.add(entry.version.nodeId);
        } else {
          syncedNodeIds.add(entry.version.nodeId);
        }
      }
      pendingNodeIds.removeAll(syncedNodeIds);
      snapshotVersions = snapshotVersions
          .where((entry) => !_isPendingUploadParts(entry.parts))
          .toList(growable: false);
      if (pendingNodeIds.isNotEmpty) {
        snapshotNodes = snapshotNodes
            .where(
              (node) => !(node.kind == NodeKind.fileNode &&
                  pendingNodeIds.contains(node.id)),
            )
            .toList(growable: false);
      }
      await db.saveSnapshotState(
        snapshotNodes: snapshotNodes,
        versions: snapshotVersions,
        bundles: snapshot.bundles,
        entries: snapshot.entries,
      );
    }
    final reducer = OpReducer();
    if (snapshot != null) reducer.seed(snapshotNodes);
    final ordered = [...loaded.ops]..sort((a, b) => a.clock.compareTo(b.clock));
    for (final op in ordered) {
      reducer.apply(op);
    }
    await db.saveNodes(reducer.nodes.values);
    return RestoreResult(
      nodes: reducer.nodes.length,
      versions: snapshotVersions.length,
      ops: loaded.ops.length,
      hasSnapshot: snapshot != null,
    );
  }

  bool _isPendingUploadParts(List<PartRef> parts) =>
      parts.length == 1 &&
      parts.single.chatId == 'pending_upload' &&
      parts.single.remoteFileId.startsWith('local-staged:');

  Future<_LoadedMetadata> _loadAll({
    bool parseOps = true,
    bool parseSnapshots = true,
  }) async {
    final messages = await _gateway.loadMessages();
    final ops = <OrbitOp>[];
    final snapshotDecoder = _SnapshotLogDecoder(parseSnapshots: parseSnapshots);
    for (var i = 0; i < messages.length; i++) {
      final message = messages[i];
      final metadataBytes = _tryDecryptBytes(message, _metadataKey);
      if (metadataBytes != null) {
        final metadata = _decodeJsonObject(metadataBytes);
        if (parseOps) {
          ops.addAll(_parseMetadataOps(metadata));
        } else {
          _validateMetadataOpType(metadata);
        }
        continue;
      }
      final snapshotBytes = _tryDecryptBytes(message, _snapshotKey);
      if (snapshotBytes == null) {
        throw const MetadataFormatError('message failed authentication');
      }
      snapshotDecoder.add(snapshotBytes, messageIndex: i);
    }
    // Gateways return messages oldest first, so the last completed snapshot
    // is the newest even after compaction resets opCount to the smaller
    // remaining-log length.
    final snapshots = snapshotDecoder.completeSnapshots;
    return _LoadedMetadata(
      ops: ops,
      latestSnapshot: snapshots.isEmpty ? null : snapshots.last.snapshot,
    );
  }

  Uint8List _nextNonce() {
    final nonce = Uint8List(metadataNonceLength);
    for (var i = 0; i < metadataNonceLength; i++) {
      nonce[i] = _random.nextInt(256);
    }
    return nonce;
  }

  Uint8List _encrypt(Map<String, Object?> payload, Uint8List key) {
    final nonce = _nextNonce();
    return defaultBlockCipher.seal(
      key: key,
      nonce: nonce,
      aad: _aad,
      plaintext: utf8.encode(jsonEncode(payload)),
      prefix: nonce,
    );
  }

  Uint8List? _tryDecryptBytes(Uint8List message, Uint8List key) {
    if (message.length < metadataNonceLength + metadataMacLength) {
      return null;
    }
    try {
      return defaultBlockCipher.open(
        key: key,
        nonce: Uint8List.sublistView(message, 0, metadataNonceLength),
        aad: _aad,
        ciphertext: Uint8List.sublistView(message, metadataNonceLength),
      );
    } on CryptoFailure {
      return null;
    } on ArgumentError {
      return null;
    }
  }
}

class _LoadedMetadata {
  const _LoadedMetadata({required this.ops, this.latestSnapshot});

  final List<OrbitOp> ops;
  final VaultSnapshot? latestSnapshot;
}

class _CompletedSnapshot {
  _CompletedSnapshot({
    required this.snapshot,
    required this.messageIds,
    required this.completionIndex,
  });

  final VaultSnapshot snapshot;
  final List<String> messageIds;
  final int completionIndex;
}

class _ChunkedSnapshotAccumulator {
  _ChunkedSnapshotAccumulator({
    required this.chunkCount,
    required this.opCount,
    required this.lastMessageIndex,
  });

  final int chunkCount;
  final int opCount;
  final Map<int, Uint8List> chunks = <int, Uint8List>{};
  final List<String> messageIds = <String>[];
  int lastMessageIndex;
  bool completed = false;
  _CompletedSnapshot? completedEntry;
}

class _SnapshotLogDecoder {
  _SnapshotLogDecoder({required this.parseSnapshots});

  final bool parseSnapshots;
  final List<_CompletedSnapshot> completeSnapshots = <_CompletedSnapshot>[];
  final Map<String, _ChunkedSnapshotAccumulator> _accumulators =
      <String, _ChunkedSnapshotAccumulator>{};

  void add(
    Uint8List plain, {
    required int messageIndex,
    String? messageId,
  }) {
    if (_startsWith(plain, snapshotGzipMagic)) {
      if (!parseSnapshots) return;
      final json = _decodeGzipJson(
        Uint8List.sublistView(plain, snapshotGzipMagic.length),
      );
      if (json['t'] != 'snapshot') {
        throw const MetadataFormatError('snapshot key carried a non-snapshot');
      }
      completeSnapshots.add(
        _CompletedSnapshot(
          snapshot: _snapshotFromJson(json),
          messageIds: [if (messageId != null) messageId],
          completionIndex: messageIndex,
        ),
      );
      return;
    }
    if (_startsWith(plain, snapshotChunkMagic)) {
      _addChunk(plain, messageIndex: messageIndex, messageId: messageId);
      return;
    }
    final json = _decodeJsonObject(plain);
    if (json['t'] != 'snapshot') {
      throw const MetadataFormatError('snapshot key carried a non-snapshot');
    }
    if (parseSnapshots) {
      completeSnapshots.add(
        _CompletedSnapshot(
          snapshot: _snapshotFromJson(json),
          messageIds: [if (messageId != null) messageId],
          completionIndex: messageIndex,
        ),
      );
    }
  }

  void _addChunk(
    Uint8List plain, {
    required int messageIndex,
    String? messageId,
  }) {
    if (plain.length < snapshotChunkHeaderBytes) {
      throw const MetadataFormatError('chunked snapshot header is truncated');
    }
    final snapshotIdHex = _toHex(Uint8List.sublistView(plain, 4, 20));
    final header = ByteData.sublistView(plain, 20, snapshotChunkHeaderBytes);
    final chunkIndex = header.getUint32(0, Endian.big);
    final chunkCount = header.getUint32(4, Endian.big);
    final opCount = header.getUint32(8, Endian.big);
    if (chunkCount < 1) {
      throw const MetadataFormatError('snapshot chunkCount must be positive');
    }
    if (chunkIndex >= chunkCount) {
      throw const MetadataFormatError('snapshot chunkIndex out of range');
    }
    final chunkData = Uint8List.sublistView(plain, snapshotChunkHeaderBytes);
    final acc = _accumulators.putIfAbsent(
      snapshotIdHex,
      () => _ChunkedSnapshotAccumulator(
        chunkCount: chunkCount,
        opCount: opCount,
        lastMessageIndex: messageIndex,
      ),
    );
    if (acc.chunkCount != chunkCount || acc.opCount != opCount) {
      throw const MetadataFormatError('conflicting chunked snapshot header');
    }
    final existing = acc.chunks[chunkIndex];
    if (existing != null) {
      if (!_bytesEqual(existing, chunkData)) {
        throw const MetadataFormatError('conflicting duplicate snapshot chunk');
      }
      if (messageId != null) {
        acc.messageIds.add(messageId);
        acc.completedEntry?.messageIds.add(messageId);
      }
      return;
    }
    acc.chunks[chunkIndex] = chunkData;
    if (messageIndex > acc.lastMessageIndex) {
      acc.lastMessageIndex = messageIndex;
    }
    if (messageId != null) acc.messageIds.add(messageId);
    if (!parseSnapshots ||
        acc.completed ||
        acc.chunks.length != acc.chunkCount) {
      return;
    }
    acc.completed = true;
    final builder = BytesBuilder(copy: false);
    for (var i = 0; i < acc.chunkCount; i++) {
      builder.add(acc.chunks[i]!);
    }
    final json = _decodeGzipJson(builder.takeBytes());
    if (json['t'] != 'snapshot') {
      throw const MetadataFormatError('snapshot key carried a non-snapshot');
    }
    final snapshot = _snapshotFromJson(json);
    if (snapshot.opCount != acc.opCount) {
      throw const MetadataFormatError(
        'snapshot opCount does not match chunk header',
      );
    }
    final entry = _CompletedSnapshot(
      snapshot: snapshot,
      messageIds: List<String>.from(acc.messageIds),
      completionIndex: messageIndex,
    );
    acc.completedEntry = entry;
    completeSnapshots.add(entry);
  }

  Iterable<String> orphanedIncompleteMessageIds({
    required int olderThanIndex,
  }) sync* {
    for (final acc in _accumulators.values) {
      if (!acc.completed && acc.lastMessageIndex < olderThanIndex) {
        yield* acc.messageIds;
      }
    }
  }
}

Map<String, Object?> _decodeJsonObject(Uint8List plain) {
  try {
    final decoded = jsonDecode(utf8.decode(plain));
    if (decoded is Map<String, dynamic>) return decoded;
    throw const MetadataFormatError('payload is not a JSON object');
  } on FormatException {
    throw const MetadataFormatError('payload is not valid JSON');
  }
}

Map<String, Object?> _decodeGzipJson(Uint8List compressed) {
  final List<int> decoded;
  try {
    decoded = gzip.decode(compressed);
  } on FormatException {
    throw const MetadataFormatError('snapshot gzip payload is invalid');
  } on IOException {
    throw const MetadataFormatError('snapshot gzip payload is invalid');
  }
  final bytes = decoded is Uint8List ? decoded : Uint8List.fromList(decoded);
  return _decodeJsonObject(bytes);
}

void _validateMetadataOpType(Map<String, Object?> metadata) {
  final type = metadata['t'];
  if (type == 'op') return;
  if (type == 'ops') {
    _list(metadata, 'ops');
    return;
  }
  throw const MetadataFormatError('metadata key carried a non-op');
}

List<OrbitOp> _parseMetadataOps(Map<String, Object?> metadata) {
  final type = metadata['t'];
  if (type == 'op') {
    return <OrbitOp>[_opFromJson(metadata)];
  }
  if (type == 'ops') {
    final rawOps = _list(metadata, 'ops');
    return <OrbitOp>[
      for (final raw in rawOps) _opFromJson(_object(raw, 'op')),
    ];
  }
  throw const MetadataFormatError('metadata key carried a non-op');
}

Map<String, Object?> _opToJson(OrbitOp op) => {
      't': 'op',
      'id': op.id,
      'k': op.kind.index,
      'node': op.nodeId,
      'device': op.deviceId,
      'clock': _clockToJson(op.clock),
      if (op.name != null) 'name': op.name,
      if (op.parentId != null) 'parent': op.parentId,
      if (op.versionId != null) 'version': op.versionId,
    };

OrbitOp _opFromJson(Map<String, Object?> json) {
  final kindIndex = _int(json, 'k');
  if (kindIndex < 0 || kindIndex >= OpKind.values.length) {
    throw const MetadataFormatError('unknown op kind');
  }
  return OrbitOp(
    id: _string(json, 'id'),
    clock: _clockFromJson(json['clock']),
    deviceId: _string(json, 'device'),
    kind: OpKind.values[kindIndex],
    nodeId: _string(json, 'node'),
    name: _optionalString(json, 'name'),
    parentId: _optionalString(json, 'parent'),
    versionId: _optionalString(json, 'version'),
  );
}

Map<String, Object?> _snapshotToJson(VaultSnapshot snapshot) => {
      't': 'snapshot',
      'opCount': snapshot.opCount,
      'nodes': [for (final node in snapshot.nodes) _nodeToJson(node)],
      'versions': [
        for (final entry in snapshot.versions) _versionToJson(entry),
      ],
      if (snapshot.bundles.isNotEmpty)
        'bundles': [
          for (final bundle in snapshot.bundles) _bundleToJson(bundle)
        ],
      if (snapshot.entries.isNotEmpty)
        'entries': [for (final entry in snapshot.entries) _entryToJson(entry)],
      if (snapshot.appliedOpIds.isNotEmpty) 'appliedOps': snapshot.appliedOpIds,
    };

VaultSnapshot _snapshotFromJson(Map<String, Object?> json) => VaultSnapshot(
      opCount: _nonNegativeInt(json, 'opCount'),
      nodes: [
        for (final raw in _list(json, 'nodes'))
          _nodeFromJson(_object(raw, 'node')),
      ],
      versions: [
        for (final raw in _list(json, 'versions'))
          _versionFromJson(_object(raw, 'version')),
      ],
      bundles: [
        for (final raw in _optionalList(json, 'bundles'))
          _bundleFromJson(_object(raw, 'bundle')),
      ],
      entries: [
        for (final raw in _optionalList(json, 'entries'))
          _entryFromJson(_object(raw, 'entry')),
      ],
      appliedOpIds: [
        for (final raw in _optionalList(json, 'appliedOps'))
          raw is String
              ? raw
              : throw const MetadataFormatError('applied op id is not text'),
      ],
    );

Map<String, Object?> _bundleToJson(BundleRow bundle) => {
      'id': bundle.id,
      'size': bundle.size,
      'block': bundle.blockSize,
      'total': bundle.totalBlocks,
    };

BundleRow _bundleFromJson(Map<String, Object?> json) => BundleRow(
      id: _string(json, 'id'),
      size: _nonNegativeInt(json, 'size'),
      blockSize: _positiveInt(json, 'block'),
      totalBlocks: _positiveInt(json, 'total'),
    );

Map<String, Object?> _entryToJson(BundleEntryRow entry) => {
      'version': entry.versionId,
      'bundle': entry.bundleId,
      'off': entry.bundleOffset,
      'length': entry.length,
    };

BundleEntryRow _entryFromJson(Map<String, Object?> json) => BundleEntryRow(
      versionId: _string(json, 'version'),
      bundleId: _string(json, 'bundle'),
      bundleOffset: _nonNegativeInt(json, 'off'),
      length: _nonNegativeInt(json, 'length'),
    );

List<Object?> _optionalList(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return const <Object?>[];
  if (value is List<Object?>) return value;
  throw MetadataFormatError('missing list "$key"');
}

Map<String, Object?> _nodeToJson(OrbitNode node) => {
      'id': node.id,
      'parent': node.parentId,
      'name': node.name,
      'kind': node.kind.index,
      'created': _clockToJson(node.createdClock),
      'updated': _clockToJson(node.updatedClock),
      if (node.deletedClock != null)
        'deleted': _clockToJson(node.deletedClock!),
    };

OrbitNode _nodeFromJson(Map<String, Object?> json) {
  final kindIndex = _int(json, 'kind');
  if (kindIndex < 0 || kindIndex >= NodeKind.values.length) {
    throw const MetadataFormatError('unknown node kind');
  }
  final deleted = json['deleted'];
  return OrbitNode(
    id: _string(json, 'id'),
    parentId: _optionalString(json, 'parent'),
    name: _string(json, 'name'),
    kind: NodeKind.values[kindIndex],
    createdClock: _clockFromJson(json['created']),
    updatedClock: _clockFromJson(json['updated']),
    deletedClock: deleted == null ? null : _clockFromJson(deleted),
  );
}

Map<String, Object?> _versionToJson(VersionWithParts entry) {
  final version = entry.version;
  return {
    'id': version.id,
    'node': version.nodeId,
    'size': version.size,
    'block': version.blockSize,
    'partBlock': version.partBlockCount,
    'total': version.totalBlocks,
    'key': base64Encode(version.wrappedFileKey),
    'dedup': version.dedupHash,
    'clock': _clockToJson(version.createdClock),
    'parts': [
      for (final part in entry.parts)
        {
          'n': part.partNumber,
          'chat': part.chatId,
          'msg': part.messageId,
          'rfile': part.remoteFileId,
          'runique': part.remoteUniqueId,
          'off': part.offset,
          'size': part.size,
          'blocks': part.blockCount,
        },
    ],
  };
}

VersionWithParts _versionFromJson(Map<String, Object?> json) {
  final wrappedKey = _base64(json, 'key');
  // XChaCha20-Poly1305 wrapped 32-byte key: nonce (24) + key (32) + tag (16).
  if (wrappedKey.length != 72) {
    throw const MetadataFormatError('wrappedFileKey must be 72 bytes');
  }
  final version = FileVersion(
    id: _string(json, 'id'),
    nodeId: _string(json, 'node'),
    size: _nonNegativeInt(json, 'size'),
    blockSize: _positiveInt(json, 'block'),
    partBlockCount: _positiveInt(json, 'partBlock'),
    totalBlocks: _positiveInt(json, 'total'),
    wrappedFileKey: wrappedKey,
    dedupHash: _string(json, 'dedup'),
    createdClock: _clockFromJson(json['clock']),
  );
  return VersionWithParts(
    version: version,
    parts: [
      for (final raw in _list(json, 'parts'))
        _partFromJson(version.id, _object(raw, 'part')),
    ],
  );
}

PartRef _partFromJson(String versionId, Map<String, Object?> json) => PartRef(
      versionId: versionId,
      partNumber: _positiveInt(json, 'n'),
      chatId: _string(json, 'chat'),
      messageId: _int(json, 'msg'),
      remoteFileId: _string(json, 'rfile'),
      remoteUniqueId: _string(json, 'runique'),
      offset: _nonNegativeInt(json, 'off'),
      size: _nonNegativeInt(json, 'size'),
      blockCount: _nonNegativeInt(json, 'blocks'),
    );

List<Object> _clockToJson(HybridClock clock) => [
      clock.physicalMillis,
      clock.counter,
      clock.deviceId,
    ];

HybridClock _clockFromJson(Object? raw) {
  if (raw is! List || raw.length != 3) {
    throw const MetadataFormatError('clock must be three items');
  }
  final physical = raw[0];
  final counter = raw[1];
  final device = raw[2];
  if (physical is! int || counter is! int || device is! String) {
    throw const MetadataFormatError('clock items are not typed');
  }
  if (physical < 0 || counter < 0) {
    throw const MetadataFormatError('clock values must not be negative');
  }
  return HybridClock(
    physicalMillis: physical,
    counter: counter,
    deviceId: device,
  );
}

String _string(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String) return value;
  throw MetadataFormatError('missing string "$key"');
}

String? _optionalString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null || value is String) return value as String?;
  throw MetadataFormatError('"$key" is not a string');
}

int _int(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  throw MetadataFormatError('missing int "$key"');
}

int _nonNegativeInt(Map<String, Object?> json, String key) {
  final value = _int(json, key);
  if (value < 0) {
    throw MetadataFormatError('"$key" must not be negative');
  }
  return value;
}

int _positiveInt(Map<String, Object?> json, String key) {
  final value = _int(json, key);
  if (value <= 0) {
    throw MetadataFormatError('"$key" must be positive');
  }
  return value;
}

List<Object?> _list(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is List<Object?>) return value;
  throw MetadataFormatError('missing list "$key"');
}

Map<String, Object?> _object(Object? raw, String label) {
  if (raw is Map<String, dynamic>) return raw;
  throw MetadataFormatError('$label is not an object');
}

Uint8List _base64(Map<String, Object?> json, String key) {
  try {
    return Uint8List.fromList(base64Decode(_string(json, key)));
  } on FormatException {
    throw MetadataFormatError('"$key" is not valid base64');
  }
}
