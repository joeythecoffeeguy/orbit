import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:path/path.dart' as p;

import '../core_crypto/block_crypto.dart';
import '../core_crypto/crypto_worker.dart';
import '../core_models/models.dart';
import '../core_transfer/streaming_upload.dart';
import '../core_transfer/transfer.dart';
import '../db/database.dart';
import '../streaming_server/block_source.dart';
import '../streaming_server/stream_server.dart';
import '../telegram_gateway/gateway.dart';
import '../telegram_gateway/local_gateway.dart';
import 'metadata_sync.dart';
import 'parity.dart';
import 'parity_collector.dart';
import 'resilient_channel.dart';
import 'secret_store.dart';
import 'thumbnail_cache.dart';
import 'thumbnail_generator.dart';

export 'thumbnail_generator.dart' show maxThumbnailSourceBytes;

/// One file version is grouped into parts of 16 blocks of 256 KiB.
const int importBlockSize = 256 * 1024;
const int importPartBlockCount = 16;

/// 0.33 stored locally staged pending uploads with this part placeholder.
const String pendingUploadChatId = 'pending_upload';
const String localStagedRemotePrefix = 'local-staged:';
final RegExp _stagedJobIdPattern = RegExp(r'^[0-9a-f]{32}$');

/// The demo imports the whole file into memory, so it caps the size.
const int maxImportBytes = 32 * 1024 * 1024;
const String _pendingSnapshotSettingKey = 'vault.pending_snapshot';

const Map<String, String> _mediaContentTypes = {
  '.mp4': 'video/mp4',
  '.m4v': 'video/mp4',
  '.f4v': 'video/mp4',
  '.mov': 'video/quicktime',
  '.qt': 'video/quicktime',
  '.webm': 'video/webm',
  '.mkv': 'video/x-matroska',
  '.mk3d': 'video/x-matroska',
  '.3gp': 'video/3gpp',
  '.3g2': 'video/3gpp2',
  '.ts': 'video/mp2t',
  '.m2ts': 'video/mp2t',
  '.mts': 'video/mp2t',
  '.flv': 'video/x-flv',
  '.avi': 'video/x-msvideo',
  '.divx': 'video/x-msvideo',
  '.wmv': 'video/x-ms-wmv',
  '.asf': 'video/x-ms-asf',
  '.mpg': 'video/mpeg',
  '.mpeg': 'video/mpeg',
  '.m2v': 'video/mpeg',
  '.vob': 'video/mpeg',
  '.ogv': 'video/ogg',
  '.mka': 'audio/x-matroska',
  '.mp3': 'audio/mpeg',
  '.m4a': 'audio/mp4',
  '.m4b': 'audio/mp4',
  '.aac': 'audio/aac',
  '.wav': 'audio/wav',
  '.wave': 'audio/wav',
  '.ogg': 'audio/ogg',
  '.oga': 'audio/ogg',
  '.opus': 'audio/ogg',
  '.flac': 'audio/flac',
  '.amr': 'audio/amr',
  '.awb': 'audio/amr-wb',
};

/// MIME type for a playable audio or video file name, or null otherwise.
String? mediaContentTypeFor(String name) =>
    _mediaContentTypes[p.extension(name).toLowerCase()];

/// A running loopback stream for one file. [stop] ends the server; the file
/// key stays inside the service and is never exposed here.
class MediaStreamHandle {
  MediaStreamHandle({
    required this.url,
    required this.contentType,
    required Future<void> Function() stop,
  }) : _stop = stop;

  final String url;
  final String contentType;
  final Future<void> Function() _stop;

  Future<void> stop() => _stop();
}

class VaultServiceException implements Exception {
  const VaultServiceException(this.message);

  final String message;

  @override
  String toString() => 'VaultServiceException: $message';
}

class ExportManifest {
  const ExportManifest({
    required this.target,
    required this.exported,
    required this.skipped,
    required this.failed,
  });

  final Directory target;
  final List<String> exported;
  final List<String> skipped;
  final List<String> failed;
}

/// Owns the app data flow on top of the database, the storage gateway, and
/// the encrypted metadata channel. Every stored byte stays ciphertext until
/// [exportAll] writes plaintext into a folder the user picked.
class VaultService {
  VaultService({
    required OrbitDatabase db,
    required TelegramGateway gateway,
    required MetadataGateway metadataGateway,
    required VaultSession session,
    required HybridClock Function() clockFactory,
    Directory? appDirectory,
    Directory? vaultRoot,
    TelegramGateway? parityGateway,
    ThumbnailGenerator? thumbnailGenerator,
    int metadataCompactionThreshold = 64,
  })  : _db = db,
        _gateway = gateway,
        _parityGateway = parityGateway,
        _session = session,
        _clock = clockFactory,
        _appDirectory = appDirectory,
        _vaultRoot = vaultRoot ?? _vaultRootFor(session, appDirectory),
        _sync = _syncFor(session, metadataGateway),
        _thumbnailCache = _thumbnailCacheFor(session, appDirectory),
        _thumbnailGenerator = thumbnailGenerator ?? ThumbnailGenerator(),
        _metadataCompactionThreshold = metadataCompactionThreshold {
    if (metadataCompactionThreshold < 0) {
      throw ArgumentError.value(
        metadataCompactionThreshold,
        'metadataCompactionThreshold',
      );
    }
  }

  final OrbitDatabase _db;
  final TelegramGateway _gateway;
  final TelegramGateway? _parityGateway;
  final VaultSession _session;
  final HybridClock Function() _clock;
  final Directory? _appDirectory;
  final Directory? _vaultRoot;
  final MetadataSync _sync;
  final ThumbnailCache? _thumbnailCache;
  final ThumbnailGenerator _thumbnailGenerator;
  final Map<String, Future<ThumbnailEntry?>> _thumbnailLoads = {};
  final Map<String, int> _thumbnailGenerations = <String, int>{};
  final int _metadataCompactionThreshold;
  final Random _random = Random.secure();
  final Set<String> _appliedOpIds = <String>{};
  bool _appliedOpIdsLoaded = false;
  Future<void>? _metadataLock;
  int? _knownOpCount;
  bool _snapshotDirty = false;

  static const String appliedOpIdsSetting = 'vault.applied_op_ids_v1';
  static const int _maxPersistedAppliedOpIds = 4096;

  static MetadataSync _syncFor(
    VaultSession session,
    MetadataGateway metadataGateway,
  ) =>
      MetadataSync(
        gateway: metadataGateway,
        metadataKey: session.metadataKey,
        snapshotKey: session.snapshotKey,
        vaultId: session.vaultId,
      );

  static ThumbnailCache? _thumbnailCacheFor(
    VaultSession session,
    Directory? appDirectory,
  ) {
    if (appDirectory == null) return null;
    return ThumbnailCache(
      Directory(p.join(appDirectory.path, 'orbit', session.vaultId)),
      deriveOrbitKey(session.masterKey, 'thumb'),
    );
  }

  static Directory? _vaultRootFor(
    VaultSession session,
    Directory? appDirectory,
  ) {
    if (appDirectory == null) return null;
    return Directory(p.join(appDirectory.path, 'orbit', session.vaultId));
  }

  /// Vault root holding gateway parts and parity files, when known.
  Directory? get vaultRoot => _vaultRoot;

  /// Optional separate gateway for mirroring and deleting parity shards.
  TelegramGateway? get parityGateway => _parityGateway;

  /// Encrypted thumbnail cache under the vault folder, or null when this
  /// service has no app directory to store it in.
  ThumbnailCache? get thumbnailCache => _thumbnailCache;

  /// Rebuilds the local database from the encrypted metadata channel.
  static Future<RestoreResult> restore(
    OrbitDatabase db,
    VaultSession session,
    TelegramGateway gateway,
    MetadataGateway metadataGateway,
  ) async {
    final sync = _syncFor(session, metadataGateway);
    final result = await sync.restoreInto(db);
    if (!result.foundNothing) {
      try {
        final summary = await sync.loadSummary();
        final snapshot = summary.latestSnapshot;
        final seeded = <String>{
          if (snapshot != null) ...snapshot.appliedOpIds,
          for (final op in summary.ops) op.id,
        };
        if (seeded.isNotEmpty) {
          final list = seeded.length > _maxPersistedAppliedOpIds
              ? seeded
                  .toList()
                  .sublist(seeded.length - _maxPersistedAppliedOpIds)
              : seeded.toList();
          await db.setSetting(appliedOpIdsSetting, jsonEncode(list));
        }
      } on Object {
        // Best effort seeding; restore itself already succeeded.
      }
    }
    return result;
  }

  Future<String> createFolder(String? parentId, String name) async {
    final folderName = _checkedName(name);
    final clock = _clock();
    final id = _randomHex(16);
    await _db.saveNode(
      OrbitNode(
        id: id,
        parentId: parentId,
        name: folderName,
        kind: NodeKind.folder,
        createdClock: clock,
        updatedClock: clock,
      ),
    );
    await _appendOp(
      clock,
      OpKind.createFolder,
      nodeId: id,
      name: folderName,
      parentId: parentId,
    );
    await _saveSnapshot();
    return id;
  }

  Future<String> importFile(
    String? parentId,
    String name,
    List<int> bytes,
  ) async {
    if (bytes.length > maxImportBytes) {
      throw const VaultServiceException(
        'That file is larger than the '
        '${maxImportBytes ~/ (1024 * 1024)} MiB demo limit.',
      );
    }
    final fileName = _checkedName(name);
    final clock = _clock();
    final nodeId = _randomHex(16);
    final upload = await uploadFile(
      plaintext: bytes,
      fileKey: _randomBytes(32),
      wrappingKey: _session.filewrapKey,
      dedupSecret: _session.dedupKey,
      blockSize: importBlockSize,
      partBlockCount: importPartBlockCount,
      uploadId: _randomHex(16),
      nodeId: nodeId,
      gateway: _gateway,
      clockFactory: () => clock,
    );
    await _generateParity(upload.version, upload.parts);
    await _db.saveNodeAndVersion(
      OrbitNode(
        id: nodeId,
        parentId: parentId,
        name: fileName,
        kind: NodeKind.fileNode,
        createdClock: clock,
        updatedClock: clock,
      ),
      upload.version,
      upload.parts,
    );
    await _appendOp(
      clock,
      OpKind.putVersion,
      nodeId: nodeId,
      name: fileName,
      parentId: parentId,
      versionId: upload.version.id,
    );
    await _saveSnapshot();
    return nodeId;
  }

  /// Finalizes an already uploaded version as a live file node, mirroring
  /// [importFile]'s node, version, op, and snapshot writes. Parity is built
  /// before the node is saved so [checkStop] can abort a large finalization
  /// without leaving a half imported file behind.
  ///
  /// When [stagedPlaintext] is provided for an image, a thumbnail is generated
  /// best-effort directly from plaintext and warmed in memory. When
  /// [deferSnapshot] is true, writing the metadata snapshot is deferred until
  /// [flushPendingSnapshot] or the next non-deferred snapshot.
  Future<String> finalizeImport({
    required String? parentId,
    required String name,
    required FileVersion version,
    required List<PartRef> parts,
    required HybridClock clock,
    void Function()? checkStop,
    ParityCollection? parity,
    File? stagedPlaintext,
    bool deferSnapshot = false,
    bool expectExistingNode = false,
  }) async {
    final fileName = _checkedName(name);
    final nodeId = version.nodeId;
    try {
      checkStop?.call();
      await _generateParity(
        version,
        parts,
        checkStop: checkStop,
        collected: parity,
      );
      checkStop?.call();
    } on Object {
      await parity?.discard();
      rethrow;
    }
    var opName = fileName;
    var opParentId = parentId;
    var skippedPurged = false;
    await _db.transaction(() async {
      final existing = await _db.nodeById(nodeId);
      if (existing != null) {
        opName = existing.name;
        opParentId = existing.parentId;
        await _db.saveVersion(version, parts);
      } else if (expectExistingNode) {
        skippedPurged = true;
      } else {
        final node = OrbitNode(
          id: nodeId,
          parentId: parentId,
          name: fileName,
          kind: NodeKind.fileNode,
          createdClock: clock,
          updatedClock: clock,
        );
        await _db.saveNodeAndVersion(node, version, parts);
      }
    });
    if (skippedPurged) return nodeId;
    final cache = _thumbnailCache;
    if (stagedPlaintext != null &&
        cache != null &&
        isThumbnailImageName(fileName)) {
      try {
        final thumbGeneration = _thumbnailGenerations[nodeId] ?? 0;
        final thumb = await _thumbnailGenerator.generateFromPlaintextFile(
          name: fileName,
          file: stagedPlaintext,
        );
        if (thumb != null &&
            (_thumbnailGenerations[nodeId] ?? 0) == thumbGeneration) {
          final saved = await _db.nodeById(nodeId);
          final thumbKind = saved?.kind ?? NodeKind.fileNode.index;
          final thumbName = saved?.name ?? opName;
          final thumbPhysical = saved?.updatedPhysical ?? clock.physicalMillis;
          final thumbCounter = saved?.updatedCounter ?? clock.counter;
          final fingerprint =
              '$thumbKind:$thumbName:$thumbPhysical:$thumbCounter';
          await cache.put(
            nodeId,
            thumb.jpegBytes,
            thumb.color,
            fingerprint: fingerprint,
            cacheInMemory: true,
          );
        }
      } on Object {
        // Best effort. Never fail an import because thumbnail generation failed.
      }
    }
    await _appendOp(
      clock,
      OpKind.putVersion,
      nodeId: nodeId,
      name: opName,
      parentId: opParentId,
      versionId: version.id,
    );
    if (deferSnapshot) {
      await _withMetadataLock(() async {
        _snapshotDirty = true;
        await _db.setSetting(_pendingSnapshotSettingKey, '1');
      });
    } else {
      await _saveSnapshot();
    }
    return nodeId;
  }

  /// Packs small files into one encrypted bundle stream and imports each
  /// member as its own file node. Members stay in the order given.
  ///
  /// The concatenated plaintext is streamed through the normal block
  /// upload under one fresh bundle file key. The bundle FileVersion id is
  /// `bundle-<uploadId>` and its node id is empty, because a bundle is a
  /// stream, not a file node. Each member keeps its own FileVersion with
  /// no parts. bundle_entries maps the member version id to its offset
  /// and length in the bundle stream. Reads go through that entry.
  ///
  /// [gateway] overrides the upload gateway. The transfer queue passes
  /// its flood-wait gateway so a bundle upload retries the same way a
  /// single file upload does.
  Future<List<String>> importFilesBundled(
    List<({String? parentId, String name, List<int> bytes})> members, {
    TelegramGateway? gateway,
  }) async {
    if (members.isEmpty) return const <String>[];
    final names = [for (final member in members) _checkedName(member.name)];
    var totalBytes = 0;
    for (final member in members) {
      totalBytes += member.bytes.length;
    }
    if (totalBytes > maxImportBytes) {
      throw const VaultServiceException(
        'Those files are larger than the '
        '${maxImportBytes ~/ (1024 * 1024)} MiB bundle limit.',
      );
    }
    final memberVersionIds = [
      for (var i = 0; i < members.length; i++) 'version-${_randomHex(16)}',
    ];
    final memberNodeIds = [
      for (var i = 0; i < members.length; i++) _randomHex(16),
    ];
    final packed = packBundle([
      for (var i = 0; i < members.length; i++)
        BundleInput(
          versionId: memberVersionIds[i],
          bytes: Uint8List.fromList(members[i].bytes),
        ),
    ]);
    final bundleUploadId = _randomHex(16);
    final bundleClock = _clock();
    final upload = await _uploadBundlePlaintext(
      packedBytes: packed.bytes,
      bundleUploadId: bundleUploadId,
      bundleClock: bundleClock,
      gateway: gateway ?? _gateway,
    );
    final bundleMembers = <BundleMember>[];
    final memberClocks = <HybridClock>[];
    for (var i = 0; i < members.length; i++) {
      final clock = _clock();
      memberClocks.add(clock);
      bundleMembers.add(
        BundleMember(
          version: FileVersion(
            id: memberVersionIds[i],
            nodeId: memberNodeIds[i],
            size: members[i].bytes.length,
            blockSize: importBlockSize,
            partBlockCount: importPartBlockCount,
            totalBlocks: upload.version.totalBlocks,
            wrappedFileKey: upload.version.wrappedFileKey,
            dedupHash: dedupHash(_session.dedupKey, members[i].bytes),
            createdClock: clock,
          ),
          entry: packed.entries[i],
        ),
      );
    }
    await _generateParity(upload.version, upload.parts);
    await _db.transaction(() async {
      await _db.saveBundle(
        bundleVersion: upload.version,
        bundleParts: upload.parts,
        members: bundleMembers,
      );
      for (var i = 0; i < members.length; i++) {
        final clock = memberClocks[i];
        await _db.saveNode(
          OrbitNode(
            id: memberNodeIds[i],
            parentId: members[i].parentId,
            name: names[i],
            kind: NodeKind.fileNode,
            createdClock: clock,
            updatedClock: clock,
          ),
        );
      }
    });
    await _emitOps([
      for (var i = 0; i < members.length; i++)
        _PendingOp(
          memberClocks[i],
          OpKind.putVersion,
          nodeId: memberNodeIds[i],
          name: names[i],
          parentId: members[i].parentId,
          versionId: memberVersionIds[i],
        ),
    ]);
    await _saveSnapshot();
    return memberNodeIds;
  }

  /// Streams packed bundle plaintext to the gateway as one bundle version.
  /// The plaintext temp file is deleted on every path out.
  Future<UploadResult> _uploadBundlePlaintext({
    required Uint8List packedBytes,
    required String bundleUploadId,
    required HybridClock bundleClock,
    required TelegramGateway gateway,
  }) async {
    final root = _vaultRoot ?? Directory.systemTemp;
    final tempFile = File(p.join(root.path, 'bundle-$bundleUploadId.tmp'));
    try {
      await tempFile.parent.create(recursive: true);
      await tempFile.writeAsBytes(packedBytes);
      return await uploadFileStreaming(
        file: tempFile,
        size: packedBytes.length,
        fileKey: _randomBytes(32),
        wrappingKey: _session.filewrapKey,
        dedupSecret: _session.dedupKey,
        blockSize: importBlockSize,
        partBlockCount: importPartBlockCount,
        uploadId: bundleUploadId,
        nodeId: '',
        versionId: bundleVersionIdFor(bundleUploadId),
        gateway: gateway,
        partConcurrency: 2,
        skipPartLookupIfFresh: true,
        clockFactory: () => bundleClock,
      );
    } finally {
      try {
        if (await tempFile.exists()) await tempFile.delete();
      } on Object {
        // A leftover plaintext temp file is swept with the vault folder.
      }
    }
  }

  /// The bundled source for a member version, or null when the version is
  /// stored as a plain file.
  Future<BundledBlockSource?> _bundledSourceFor(
    FileVersion memberVersion,
  ) async {
    final row = await _db.bundleEntryForVersion(memberVersion.id);
    if (row == null) return null;
    final bundle = await _db.bundleVersionWithParts(row.bundleId);
    if (bundle == null) {
      throw const VaultServiceException('This file has no stored content.');
    }
    final bundleKey = unwrapFileKey(
      _session.filewrapKey,
      bundle.version.wrappedFileKey,
    );
    return BundledBlockSource(
      bundleParts: bundle.parts,
      bundleVersion: bundle.version,
      fileKey: bundleKey,
      gateway: _gateway,
      entry: BundleEntry(
        versionId: row.versionId,
        bundleOffset: row.bundleOffset,
        length: row.length,
      ),
    );
  }

  /// Writes Reed-Solomon parity for an uploaded version. Each part is one
  /// data shard, padded with zeros to the largest part size, and parts
  /// are grouped into stripes of [parityGroupSize] with
  /// [parityShardCount] parity shards each. A lost part is then one
  /// lost shard in its stripe. Single part versions get no parity.
  /// Parity is local segment storage for now, under
  /// `<vaultRoot>/parity/<versionId>/parity-<i>.bin`.
  /// [checkStop] aborts a pause or cancel: the partial folder is deleted and
  /// the stop is rethrown. Other failures are swallowed, and a version
  /// without a parity row simply reports honestly at repair time.
  /// Starts collecting encrypted parts for parity as an upload runs. Returns
  /// null when this version cannot need parity (fewer than two parts) or the
  /// vault has no local root.
  ParityCollection? beginParityCollection({
    required String versionId,
    required int size,
    required int blockSize,
    required int partBlockCount,
  }) {
    final root = _vaultRoot;
    if (root == null) return null;
    final totalBlocks = totalBlocksFor(size, blockSize);
    final partCount = (totalBlocks + partBlockCount - 1) ~/ partBlockCount;
    if (partCount < 2) return null;
    if (versionId.isEmpty ||
        versionId.contains('/') ||
        versionId.contains('\\') ||
        versionId == '.' ||
        versionId == '..') {
      return null;
    }
    return ParityCollection(
      root: root,
      versionId: versionId,
      partCount: partCount,
      shardSize: partBlockCount * (blockSize + cipherBlockOverhead),
      totalSize: size + totalBlocks * cipherBlockOverhead,
    );
  }

  bool _isSafeVersionId(String id) =>
      id.isNotEmpty &&
      !id.contains('/') &&
      !id.contains('\\') &&
      id != '.' &&
      id != '..';

  Future<void> _generateParity(
    FileVersion version,
    List<PartRef> parts, {
    void Function()? checkStop,
    ParityCollection? collected,
  }) async {
    validateVersionParts(version: version, parts: parts);
    final fileKey = unwrapFileKey(
      _session.filewrapKey,
      version.wrappedFileKey,
    );
    if (parts.length < 2) {
      await verifySinglePart(
        gateway: _gateway,
        version: version,
        part: parts.single,
        fileKey: fileKey,
        checkStop: checkStop,
      );
      return;
    }
    final root = _vaultRoot;
    if (root == null || !_isSafeVersionId(version.id)) {
      await _verifyVersionParts(
        version,
        parts,
        fileKey,
        verified: <int>{},
        checkStop: checkStop,
      );
      return;
    }
    await _generateMultiPartParity(
      version,
      parts,
      fileKey,
      root,
      checkStop: checkStop,
      collected: collected,
    );
  }

  Future<void> _generateMultiPartParity(
    FileVersion version,
    List<PartRef> parts,
    List<int> fileKey,
    Directory root, {
    void Function()? checkStop,
    ParityCollection? collected,
  }) async {
    final verified = <int>{};
    final captured = collected?.capturedPartNumbers ?? const <int>{};
    Directory? directory;
    var aborted = false;
    var paritySaved = false;
    try {
      final sorted = [...parts]
        ..sort((a, b) => a.partNumber.compareTo(b.partNumber));
      final geometry = parityGeometryForParts(sorted);
      directory = Directory(p.join(root.path, 'parity', version.id));
      if (collected != null) {
        final finished = await collected.finish(
          gateway: _gateway,
          sortedParts: sorted,
          checkStop: checkStop,
          onPartDownloaded: (partNumber, bytes) {
            _verifyDownloadedPart(
              version,
              sorted[partNumber - 1],
              bytes,
              fileKey,
            );
            verified.add(partNumber);
          },
        );
        checkStop?.call();
        await _db.saveParitySet(
          versionId: version.id,
          k: parityGroupSize,
          parityCount: parityShardCount,
          shardSize: finished.shardSize,
          totalSize: finished.totalSize,
          shardPaths: finished.shardPaths,
        );
        paritySaved = true;
        await _mirrorParityToGateway(version.id, root, finished.shardPaths);
        return;
      }
      final paths = await _writeDirectParity(
        version,
        sorted,
        fileKey,
        root,
        directory,
        geometry,
        verified,
        checkStop,
      );
      checkStop?.call();
      await _db.saveParitySet(
        versionId: version.id,
        k: parityGroupSize,
        parityCount: parityShardCount,
        shardSize: geometry.shardSize,
        totalSize: geometry.totalSize,
        shardPaths: paths,
      );
      paritySaved = true;
      await _mirrorParityToGateway(version.id, root, paths);
    } on PartVerificationFailure {
      aborted = true;
      rethrow;
    } on TransferCancelled {
      aborted = true;
      rethrow;
    } on TransferPaused {
      aborted = true;
      rethrow;
    } on Object {
      // Best effort parity: still verify any parts parity could not check.
      try {
        await _verifyVersionParts(
          version,
          parts,
          fileKey,
          verified: verified,
          skip: captured,
          checkStop: checkStop,
        );
      } on Object {
        aborted = true;
        rethrow;
      }
    } finally {
      if (collected != null && !paritySaved) {
        await collected.discard();
      } else if (aborted) {
        try {
          await directory?.delete(recursive: true);
        } on Object {
          // A partial parity folder without a row is unreadable and harmless.
        }
      }
    }
  }

  Future<void> _mirrorParityToGateway(
    String versionId,
    Directory root,
    List<String> shardPaths,
  ) async {
    final gateway = _parityGateway;
    if (gateway == null || shardPaths.isEmpty) return;
    if (!isSafeParityVersionId(versionId)) return;
    try {
      final uploadId = parityUploadIdFor(versionId);
      final refs = <PartRef>[];
      for (var index = 0; index < shardPaths.length; index++) {
        final relative = shardPaths[index];
        if (p.isAbsolute(relative) ||
            relative.split(p.separator).contains('..')) {
          return;
        }
        final file = File(p.join(root.path, relative));
        if (!await file.exists()) return;
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) return;
        refs.add(
          await gateway.sendPart(
            uploadId,
            index + 1,
            shardPaths.length,
            bytes,
          ),
        );
      }
      await _db.saveRemoteParity(versionId: versionId, refs: refs);
    } on Object {
      // Remote parity is an optional mirror; local parity and import stay.
    }
  }

  /// Re-reads remote parity refs from the parity gateway after a restore and
  /// caches them in the database for later repairs and purges.
  Future<List<PartRef>> rehydrateRemoteParity(String versionId) async {
    final gateway = _parityGateway;
    if (gateway == null || !isSafeParityVersionId(versionId)) {
      return const <PartRef>[];
    }
    try {
      final refs = await gateway.listPartRefs(parityUploadIdFor(versionId));
      if (refs.isEmpty) return const <PartRef>[];
      final normalized = [
        for (final ref in refs)
          PartRef(
            versionId: versionId,
            partNumber: ref.partNumber,
            chatId: ref.chatId,
            messageId: ref.messageId,
            remoteFileId: ref.remoteFileId,
            remoteUniqueId: ref.remoteUniqueId,
            offset: ref.offset,
            size: ref.size,
            blockCount: ref.blockCount,
          ),
      ];
      await _db.saveRemoteParity(versionId: versionId, refs: normalized);
      return normalized;
    } on Object {
      return const <PartRef>[];
    }
  }

  Future<List<String>> _writeDirectParity(
    FileVersion version,
    List<PartRef> sorted,
    List<int> fileKey,
    Directory root,
    Directory directory,
    ParityGeometry geometry,
    Set<int> verified,
    void Function()? checkStop,
  ) async {
    checkStop?.call();
    if (geometry.shardSize <= 0) return const <String>[];
    const codec = ReedSolomon();
    await directory.create(recursive: true);
    final paths = <String>[];
    var fileIndex = 0;
    for (final stripe in parityStripes(sorted.length, parityGroupSize)) {
      checkStop?.call();
      final shards = <Uint8List>[];
      for (final position in stripe) {
        checkStop?.call();
        final part = sorted[position];
        final bytes = await _gateway.downloadRange(
          part.remoteFileId,
          0,
          part.size,
        );
        if (bytes.length != part.size) {
          throw PartVerificationFailure(
            'version ${version.id} part ${part.partNumber} read was incomplete',
          );
        }
        _verifyDownloadedPart(version, part, bytes, fileKey);
        verified.add(part.partNumber);
        shards.add(
          bytes.length == geometry.shardSize
              ? bytes
              : padToShardSize(bytes, geometry.shardSize),
        );
      }
      final parity = codec.encode(shards, parityShardCount);
      for (final shard in parity) {
        checkStop?.call();
        final relative = p.join(
          'parity',
          version.id,
          'parity-$fileIndex.bin',
        );
        await File(p.join(root.path, relative))
            .writeAsBytes(shard, flush: true);
        paths.add(relative);
        fileIndex++;
      }
    }
    return paths;
  }

  void _verifyDownloadedPart(
    FileVersion version,
    PartRef part,
    Uint8List bytes,
    List<int> fileKey,
  ) {
    verifyPartCipherBytes(
      cipherBytes: bytes,
      fileKey: fileKey,
      blockSize: version.blockSize,
      totalBlocks: version.totalBlocks,
      fileSize: version.size,
      firstBlock: (part.partNumber - 1) * version.partBlockCount,
      blockCount: part.blockCount,
      label: 'version ${version.id} part ${part.partNumber}',
    );
  }

  Future<void> _verifyVersionParts(
    FileVersion version,
    List<PartRef> parts,
    List<int> fileKey, {
    required Set<int> verified,
    Set<int> skip = const <int>{},
    void Function()? checkStop,
  }) async {
    final sorted = [...parts]
      ..sort((a, b) => a.partNumber.compareTo(b.partNumber));
    for (final part in sorted) {
      if (verified.contains(part.partNumber) ||
          skip.contains(part.partNumber)) {
        continue;
      }
      checkStop?.call();
      await verifyStoredPart(
        gateway: _gateway,
        part: part,
        fileKey: fileKey,
        blockSize: version.blockSize,
        totalBlocks: version.totalBlocks,
        fileSize: version.size,
        firstBlock: (part.partNumber - 1) * version.partBlockCount,
        blockCount: part.blockCount,
        checkStop: checkStop,
        label: 'version ${version.id} part ${part.partNumber}',
      );
      verified.add(part.partNumber);
    }
  }

  Future<List<NodeRow>> childrenOf(String? parentId) =>
      _db.childrenOf(parentId);

  /// Every decrypted op, in log order. Rewind replays this without a local
  /// history table.
  Future<List<OrbitOp>> operations() => _sync.loadOps();

  Future<void> rename(String nodeId, String name) async {
    final node = await _nodeById(nodeId);
    if (node == null) {
      throw const VaultServiceException('That item no longer exists.');
    }
    final newName = _checkedName(name);
    if (node.name == newName) return;
    final clock = _clock();
    node.name = newName;
    node.updatedClock = clock;
    await _db.saveNode(node);
    await _appendOp(clock, OpKind.rename, nodeId: nodeId, name: newName);
    await _saveSnapshot();
    await _deleteThumbnail(nodeId);
  }

  /// Moves a live node under [newParentId] (null is vault root). Name
  /// collisions inside the destination resolve with a unique " (2)" suffix.
  Future<String> move(String nodeId, String? newParentId) async {
    final outcome =
        await _db.transaction(() => _moveLocal(nodeId, newParentId));
    await _emitOps(outcome.ops);
    await _saveSnapshot();
    if (outcome.renamed) await _deleteThumbnail(nodeId);
    return outcome.finalName;
  }

  /// Deep copies a live file or folder into [newParentId]. Returns the new
  /// root node id. Stored parts are shared; parity shard files and bundle
  /// membership are duplicated locally where present.
  Future<String> copyNode(
    String nodeId,
    String? newParentId, {
    String? name,
  }) async {
    final outcome = await _db.transaction(
      () => _copyNodeLocal(nodeId, newParentId, name: name),
    );
    for (final pair in outcome.parityCopies) {
      await _copyParity(pair.$1, pair.$2);
    }
    await _emitOps(outcome.ops);
    await _saveSnapshot();
    return outcome.nodeId;
  }

  /// Copies [nodeId] into its current parent with a unique name.
  Future<String> duplicate(String nodeId) async {
    final outcome = await _db.transaction(() async {
      final node = await _nodeById(nodeId);
      if (node == null || node.isDeleted) {
        throw const VaultServiceException('That item no longer exists.');
      }
      return _copyNodeLocal(nodeId, node.parentId);
    });
    for (final pair in outcome.parityCopies) {
      await _copyParity(pair.$1, pair.$2);
    }
    await _emitOps(outcome.ops);
    await _saveSnapshot();
    return outcome.nodeId;
  }

  Future<List<String>> moveMany(
    Iterable<String> nodeIds,
    String? newParentId,
  ) async {
    final ids = nodeIds.toList();
    if (ids.isEmpty) return const <String>[];
    final names = <String>[];
    final ops = <_PendingOp>[];
    final renamedIds = <String>[];
    await _db.transaction(() async {
      for (final id in ids) {
        final outcome = await _moveLocal(id, newParentId);
        names.add(outcome.finalName);
        ops.addAll(outcome.ops);
        if (outcome.renamed) renamedIds.add(id);
      }
    });
    await _emitOps(ops);
    await _saveSnapshot();
    for (final id in renamedIds) {
      await _deleteThumbnail(id);
    }
    return names;
  }

  Future<List<String>> copyMany(
    Iterable<String> nodeIds,
    String? newParentId,
  ) async {
    final ids = nodeIds.toList();
    if (ids.isEmpty) return const <String>[];
    final newIds = <String>[];
    final ops = <_PendingOp>[];
    final parityCopies = <(String, String)>[];
    await _db.transaction(() async {
      for (final id in ids) {
        final outcome = await _copyNodeLocal(id, newParentId);
        newIds.add(outcome.nodeId);
        ops.addAll(outcome.ops);
        parityCopies.addAll(outcome.parityCopies);
      }
    });
    for (final pair in parityCopies) {
      await _copyParity(pair.$1, pair.$2);
    }
    await _emitOps(ops);
    await _saveSnapshot();
    return newIds;
  }

  Future<void> restoreNode(String nodeId) async {
    final outcome = await _db.transaction(() async {
      final node = await _nodeById(nodeId);
      if (node == null) {
        throw const VaultServiceException('That item no longer exists.');
      }
      if (!node.isDeleted) return null;
      return _restoreLocal(node);
    });
    if (outcome == null) return;
    await _emitOps(outcome.ops);
    await _saveSnapshot();
    if (outcome.renamed) await _deleteThumbnail(nodeId);
  }

  Future<List<String>> deleteMany(Iterable<String> nodeIds) async {
    final processed = <String>[];
    final ops = <_PendingOp>[];
    await _db.transaction(() async {
      final nodes = {for (final node in await _db.allNodes()) node.id: node};
      final seen = <String>{};
      for (final id in nodeIds) {
        if (!seen.add(id)) continue;
        final node = nodes[id];
        if (node == null || node.isDeleted) continue;
        final clock = _clock();
        node.deletedClock = clock;
        node.updatedClock = clock;
        await _db.saveNode(node);
        ops.add(_PendingOp(clock, OpKind.deleteTombstone, nodeId: id));
        processed.add(id);
      }
    });
    if (processed.isEmpty) return const <String>[];
    await _emitOps(ops);
    await _saveSnapshot();
    for (final id in processed) {
      await _deleteThumbnail(id);
    }
    return processed;
  }

  Future<List<String>> restoreMany(Iterable<String> nodeIds) async {
    final restored = <String>[];
    final ops = <_PendingOp>[];
    final renamedIds = <String>[];
    await _db.transaction(() async {
      final seen = <String>{};
      for (final id in nodeIds) {
        if (!seen.add(id)) continue;
        final node = await _nodeById(id);
        if (node == null || !node.isDeleted) continue;
        final outcome = await _restoreLocal(node);
        ops.addAll(outcome.ops);
        if (outcome.renamed) renamedIds.add(id);
        restored.add(id);
      }
    });
    if (restored.isEmpty) return const <String>[];
    await _emitOps(ops);
    await _saveSnapshot();
    for (final id in renamedIds) {
      await _deleteThumbnail(id);
    }
    return restored;
  }

  Future<List<String>> purgeMany(Iterable<String> nodeIds) async {
    final nodes = await _db.allNodes();
    final byId = {for (final node in nodes) node.id: node};
    final roots = <String>{};
    final processed = <String>[];
    final seen = <String>{};
    for (final id in nodeIds) {
      if (!seen.add(id)) continue;
      final node = byId[id];
      if (node == null || !node.isDeleted) continue;
      roots.add(id);
      processed.add(id);
    }
    if (processed.isEmpty) return const <String>[];
    await _purgeSubtrees(roots, nodes);
    await _saveSnapshot();
    return processed;
  }

  /// Purges every trashed subtree root in one pass and saves one snapshot.
  Future<void> emptyTrash() async {
    final roots = await trash();
    if (roots.isEmpty) return;
    final nodes = await _db.allNodes();
    await _purgeSubtrees({for (final root in roots) root.id}, nodes);
    await _saveSnapshot();
  }

  Future<List<String>> renameMany(Map<String, String> names) async {
    if (names.isEmpty) return const <String>[];
    final result = <String>[];
    final changedIds = <String>[];
    final ops = <_PendingOp>[];
    await _db.transaction(() async {
      for (final entry in names.entries) {
        final node = await _nodeById(entry.key);
        if (node == null) {
          throw const VaultServiceException('That item no longer exists.');
        }
        final newName = _checkedName(entry.value);
        if (node.name == newName) {
          result.add(node.name);
          continue;
        }
        final clock = _clock();
        node.name = newName;
        node.updatedClock = clock;
        await _db.saveNode(node);
        ops.add(
            _PendingOp(clock, OpKind.rename, nodeId: node.id, name: newName));
        result.add(newName);
        changedIds.add(node.id);
      }
    });
    if (changedIds.isNotEmpty) {
      await _emitOps(ops);
      await _saveSnapshot();
      for (final id in changedIds) {
        await _deleteThumbnail(id);
      }
    }
    return result;
  }

  /// Encrypted metadata ops touching [nodeId], oldest first.
  Future<List<OrbitOp>> nodeHistory(String nodeId) async {
    final ops = await _sync.loadOps();
    return [
      for (final op in ops)
        if (op.nodeId == nodeId) op,
    ];
  }

  Future<StorageSummary> storageSummary() => _db.storageSummary();

  /// Deleted nodes that are the root of a deleted subtree. Purging a root
  /// removes its whole subtree, so nested tombstones are not listed.
  Future<List<OrbitNode>> trash([String? parentId]) async {
    final nodes = await _db.allNodes();
    final byId = {for (final node in nodes) node.id: node};
    final roots = <OrbitNode>[];
    for (final node in nodes) {
      if (!node.isDeleted) continue;
      if (parentId != null && node.parentId != parentId) continue;
      var ancestor = _nearestAncestor(node, byId);
      var hasDeletedAncestor = false;
      while (ancestor != null) {
        if (ancestor.isDeleted) {
          hasDeletedAncestor = true;
          break;
        }
        ancestor = _nearestAncestor(ancestor, byId);
      }
      if (!hasDeletedAncestor) roots.add(node);
    }
    roots.sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
    return roots;
  }

  Future<void> delete(String nodeId) async {
    final node = await _nodeById(nodeId);
    if (node == null) {
      throw const VaultServiceException('That item no longer exists.');
    }
    if (node.isDeleted) return;
    final clock = _clock();
    node.deletedClock = clock;
    node.updatedClock = clock;
    await _db.saveNode(node);
    await _appendOp(clock, OpKind.deleteTombstone, nodeId: nodeId);
    await _saveSnapshot();
    await _deleteThumbnail(nodeId);
  }

  /// Deletes a trashed subtree and its local ciphertext. A part stays while
  /// any other version in the database still points at it, including one in
  /// Trash, so restoring that item cannot yield a broken file. A bundle
  /// stream retires with its last member. Until then its parts stay, and
  /// only the purged member entry row goes.
  Future<void> purge(String nodeId) async {
    final node = await _nodeById(nodeId);
    if (node == null) {
      throw const VaultServiceException('That item no longer exists.');
    }
    if (!node.isDeleted) {
      throw const VaultServiceException('Only trashed items can be purged.');
    }
    final nodes = await _db.allNodes();
    await _purgeSubtrees({nodeId}, nodes);
    await _saveSnapshot();
  }

  Future<void> _purgeSubtrees(
    Set<String> rootIds,
    List<OrbitNode> nodes,
  ) async {
    if (rootIds.isEmpty) return;
    final subtree = <String>{};
    for (final rootId in rootIds) {
      subtree.addAll(_subtreeIds(rootId, nodes));
    }
    final clock = _clock();
    final versions = await _db.allVersionsWithParts();
    final purgedVersions = versions
        .where((entry) => subtree.contains(entry.version.nodeId))
        .toList();
    final purgedVersionIds = {
      for (final entry in purgedVersions) entry.version.id,
    };
    final dyingBundles =
        await _dyingBundlesFor(purgedVersions, purgedVersionIds);
    final deletedVersionIds = {
      ...purgedVersionIds,
      for (final bundle in dyingBundles) bundle.version.id,
    };
    final parityVersionIds = {
      for (final entry in [...purgedVersions, ...dyingBundles])
        if (entry.parts.length >= 2) entry.version.id,
    };
    final stillReferenced = <String>{
      for (final entry in versions)
        if (!deletedVersionIds.contains(entry.version.id))
          for (final part in entry.parts) part.remoteFileId,
    };
    final candidates = <String>{
      for (final entry in [...purgedVersions, ...dyingBundles])
        for (final part in entry.parts) part.remoteFileId,
    };

    await _db.transaction(() async {
      for (final entry in [...purgedVersions, ...dyingBundles]) {
        await (_db.delete(_db.parts)
              ..where((row) => row.versionId.equals(entry.version.id)))
            .go();
        await (_db.delete(_db.parityShards)
              ..where((row) => row.versionId.equals(entry.version.id)))
            .go();
        await (_db.delete(_db.paritySets)
              ..where((row) => row.versionId.equals(entry.version.id)))
            .go();
        await (_db.delete(_db.fileVersions)
              ..where((row) => row.id.equals(entry.version.id)))
            .go();
      }
      for (final entry in purgedVersions) {
        await (_db.delete(_db.bundleEntries)
              ..where((row) => row.versionId.equals(entry.version.id)))
            .go();
      }
      for (final bundle in dyingBundles) {
        await (_db.delete(_db.bundleEntries)
              ..where((row) => row.bundleId.equals(bundle.version.id)))
            .go();
        await (_db.delete(_db.bundles)
              ..where((row) => row.id.equals(bundle.version.id)))
            .go();
      }
      for (final id in subtree) {
        await (_db.delete(_db.favorites)..where((row) => row.nodeId.equals(id)))
            .go();
        await (_db.delete(_db.hiddenNodes)
              ..where((row) => row.nodeId.equals(id)))
            .go();
        await (_db.delete(_db.playbackPositions)
              ..where((row) => row.nodeId.equals(id)))
            .go();
        await (_db.delete(_db.nodeOcr)..where((row) => row.nodeId.equals(id)))
            .go();
        await (_db.delete(_db.nodeTags)..where((row) => row.nodeId.equals(id)))
            .go();
        await _db.deleteNode(id);
      }
    });
    for (final id in subtree) {
      await _appendOp(clock, OpKind.purge, nodeId: id);
    }
    final gateway = _gateway;
    if (gateway is LocalGateway) {
      await gateway.deleteStoredParts(candidates.difference(stillReferenced));
    }
    await _deleteParityFiles(deletedVersionIds);
    await _deleteRemoteParity(deletedVersionIds, parityVersionIds);
    for (final id in subtree) {
      await _deleteThumbnail(id);
    }
  }

  /// Removes a locally staged pending upload left by 0.33 without touching a
  /// node that already has a synced version.
  Future<void> removeLocalStagedNode(String nodeId) async {
    final versions = (await _db.allVersionsWithParts())
        .where((entry) => entry.version.nodeId == nodeId)
        .toList();
    if (versions.isEmpty) return;
    if (versions.any((entry) => !_isPendingUploadParts(entry.parts))) return;
    await _db.transaction(() async {
      for (final entry in versions) {
        await (_db.delete(_db.parts)
              ..where((row) => row.versionId.equals(entry.version.id)))
            .go();
        await (_db.delete(_db.parityShards)
              ..where((row) => row.versionId.equals(entry.version.id)))
            .go();
        await (_db.delete(_db.paritySets)
              ..where((row) => row.versionId.equals(entry.version.id)))
            .go();
        await (_db.delete(_db.fileVersions)
              ..where((row) => row.id.equals(entry.version.id)))
            .go();
      }
      await (_db.delete(_db.favorites)
            ..where((row) => row.nodeId.equals(nodeId)))
          .go();
      await (_db.delete(_db.hiddenNodes)
            ..where((row) => row.nodeId.equals(nodeId)))
          .go();
      await (_db.delete(_db.playbackPositions)
            ..where((row) => row.nodeId.equals(nodeId)))
          .go();
      await (_db.delete(_db.nodeOcr)..where((row) => row.nodeId.equals(nodeId)))
          .go();
      await (_db.delete(_db.nodeTags)
            ..where((row) => row.nodeId.equals(nodeId)))
          .go();
      await _db.deleteNode(nodeId);
    });
    await _deleteThumbnail(nodeId);
  }

  /// Bundle versions whose every member version is being purged. A bundle
  /// with a surviving entry stays, with its parts.
  Future<List<VersionWithParts>> _dyingBundlesFor(
    List<VersionWithParts> purgedVersions,
    Set<String> purgedVersionIds,
  ) async {
    final affected = <String>{};
    for (final entry in purgedVersions) {
      final row = await _db.bundleEntryForVersion(entry.version.id);
      if (row != null) affected.add(row.bundleId);
    }
    final dying = <VersionWithParts>[];
    for (final bundleId in affected) {
      final entries = await _db.bundleEntriesForBundle(bundleId);
      final survives =
          entries.any((row) => !purgedVersionIds.contains(row.versionId));
      if (survives) continue;
      final bundle = await _db.bundleVersionWithParts(bundleId);
      if (bundle != null) dying.add(bundle);
    }
    return dying;
  }

  /// Serves one live file over a loopback range server. The player seeks by
  /// requesting byte ranges, and only overlapping blocks are decrypted.
  Future<MediaStreamHandle> openMediaStream(String nodeId) async {
    final node = await _nodeById(nodeId);
    final contentType = node == null ? null : mediaContentTypeFor(node.name);
    if (contentType == null) {
      throw const VaultServiceException('This file type cannot be played.');
    }
    final entry = await _currentVersion(nodeId);
    if (entry == null) {
      throw const VaultServiceException('This file has no stored content.');
    }
    final server = LocalStreamServer(
      contentTypeOverrides: <String, String>{
        entry.version.id: contentType,
      },
    );
    try {
      await server.start();
      final bundled = await _bundledSourceFor(entry.version);
      final source = bundled ??
          _sourceForEntry(
            entry,
            unwrapFileKey(
              _session.filewrapKey,
              entry.version.wrappedFileKey,
            ),
          );
      server.registerVersion(entry.version, source);
      final versionId = entry.version.id;
      return MediaStreamHandle(
        url: server.streamUrl(versionId),
        contentType: contentType,
        stop: () async {
          server.unregisterVersion(versionId);
          await server.stop();
        },
      );
    } on Object {
      try {
        await server.stop();
      } on Object {
        // Preserve the setup failure; the socket close is best effort.
      }
      rethrow;
    }
  }

  Future<Uint8List> readFileBytes(String nodeId) async {
    final entry = await _currentVersion(nodeId);
    if (entry == null) {
      throw const VaultServiceException('This file has no stored content.');
    }
    return _readVersionBytes(entry);
  }

  /// Synchronous RAM-only peek for [nodeId]. Returns `null` on a miss
  /// without touching disk or the database.
  ThumbnailEntry? peekThumbnail(String nodeId) => _thumbnailCache?.peek(nodeId);

  /// JPEG thumbnail bytes for [nodeId], or null when none can be made.
  /// A cache hit never touches the stored file, so a broken gateway part
  /// cannot blank a row that already has a thumbnail.
  Future<Uint8List?> thumbnailFor(String nodeId) async {
    final cache = _thumbnailCache;
    if (cache == null) return null;
    final entry = await _startThumbnailLoad(cache, nodeId);
    return entry?.jpegBytes;
  }

  /// The cached thumbnail with its average color, or null on any failure.
  /// Nothing is deleted here, so a miss or a decode error leaves the
  /// stored file and the cache untouched for the next attempt.
  Future<ThumbnailEntry?> thumbnailEntryFor(
    String nodeId, {
    String? fingerprint,
  }) {
    final cache = _thumbnailCache;
    if (cache == null) return Future<ThumbnailEntry?>.value(null);
    final warm = cache.peek(nodeId, fingerprint: fingerprint);
    if (warm != null) return SynchronousFuture<ThumbnailEntry?>(warm);
    return _startThumbnailLoad(cache, nodeId);
  }

  Future<ThumbnailEntry?> _startThumbnailLoad(
    ThumbnailCache cache,
    String nodeId,
  ) {
    final inFlight = _thumbnailLoads[nodeId];
    if (inFlight != null) return inFlight;
    late final Future<ThumbnailEntry?> future;
    future = _loadThumbnail(cache, nodeId).whenComplete(() {
      if (identical(_thumbnailLoads[nodeId], future)) {
        _thumbnailLoads.remove(nodeId);
      }
    });
    _thumbnailLoads[nodeId] = future;
    return future;
  }

  Future<ThumbnailEntry?> _loadThumbnail(
    ThumbnailCache cache,
    String nodeId,
  ) async {
    final generation = _thumbnailGenerations[nodeId] ?? 0;
    try {
      final node = await _db.nodeById(nodeId);
      if (node == null || node.kind != NodeKind.fileNode.index) return null;
      final fingerprint =
          '${node.kind}:${node.name}:${node.updatedPhysical}:${node.updatedCounter}';
      final hit = await cache.get(nodeId, fingerprint: fingerprint);
      if ((_thumbnailGenerations[nodeId] ?? 0) != generation) return null;
      if (hit != null) return hit;
      final current = await _currentVersion(nodeId);
      if (current == null) return null;
      final request = ThumbnailRequest(
        nodeId: nodeId,
        name: node.name,
        versionId: current.version.id,
        size: current.version.size,
        readBytes: () => current.parts.isEmpty
            ? readFileBytes(nodeId)
            : _readVersionBytes(current),
        openStream: () async {
          final handle = await openMediaStream(nodeId);
          return ThumbnailMediaStream(url: handle.url, stop: handle.stop);
        },
      );
      final entry = await _thumbnailGenerator.generate(request);
      if (entry == null) return null;
      if ((_thumbnailGenerations[nodeId] ?? 0) != generation) return null;
      try {
        await cache.put(
          nodeId,
          entry.jpegBytes,
          entry.color,
          fingerprint: fingerprint,
          cacheInMemory: true,
        );
      } on Object {
        // A cache write failure should still show the generated thumbnail.
      }
      return entry;
    } on Object {
      return null;
    }
  }

  Future<Uint8List> _readVersionBytes(VersionWithParts entry) async {
    final bundled = await _bundledSourceFor(entry.version);
    if (bundled != null) {
      return bundled.readPlaintextRange(0, bundled.plainSize);
    }
    final fileKey = unwrapFileKey(
      _session.filewrapKey,
      entry.version.wrappedFileKey,
    );
    if (_isPendingUploadParts(entry.parts)) {
      return _sourceForEntry(entry, fileKey)
          .readPlaintextRange(0, entry.version.size);
    }
    return reassemble(
      parts: entry.parts,
      version: entry.version,
      fileKey: fileKey,
      gateway: _gateway,
    );
  }

  bool _isPendingUploadParts(List<PartRef> parts) =>
      parts.length == 1 &&
      parts.single.chatId == pendingUploadChatId &&
      parts.single.remoteFileId.startsWith(localStagedRemotePrefix);

  File _stagedEncryptedFile(PartRef part) {
    final jobId = part.remoteFileId.substring(localStagedRemotePrefix.length);
    final root = _vaultRoot;
    if (!_stagedJobIdPattern.hasMatch(jobId) || root == null) {
      throw const VaultServiceException('Staged local file is unavailable.');
    }
    return File(p.join(root.path, 'staging', '$jobId.enc'));
  }

  BlockSource _sourceForEntry(
    VersionWithParts entry,
    List<int> fileKey,
  ) {
    if (!_isPendingUploadParts(entry.parts)) {
      return GatewayBlockSource(
        parts: entry.parts,
        version: entry.version,
        fileKey: fileKey,
        gateway: _gateway,
        decryptRun: _decryptCipherRun,
      );
    }
    final nodeId = entry.version.nodeId;
    return _StagedEncryptedFileBlockSource(
      file: _stagedEncryptedFile(entry.parts.single),
      version: entry.version,
      fileKey: fileKey,
      decryptRun: _decryptCipherRun,
      resolveFallbackSource: () async {
        final current = await _currentVersion(nodeId);
        if (current == null || _isPendingUploadParts(current.parts)) {
          return null;
        }
        final bundled = await _bundledSourceFor(current.version);
        if (bundled != null) return bundled;
        return GatewayBlockSource(
          parts: current.parts,
          version: current.version,
          fileKey: unwrapFileKey(
            _session.filewrapKey,
            current.version.wrappedFileKey,
          ),
          gateway: _gateway,
          decryptRun: _decryptCipherRun,
        );
      },
    );
  }

  Future<void> _deleteParityFiles(Set<String> versionIds) async {
    final root = _vaultRoot;
    if (root == null) return;
    for (final versionId in versionIds) {
      if (versionId.contains('/') ||
          versionId.contains('\\') ||
          versionId == '.' ||
          versionId == '..') {
        continue;
      }
      try {
        final directory = Directory(p.join(root.path, 'parity', versionId));
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      } on Object {
        // Best effort. The version rows are already gone.
      }
    }
  }

  Future<void> _deleteRemoteParity(
    Set<String> deletedVersionIds,
    Set<String> parityVersionIds,
  ) async {
    final gateway = _parityGateway;
    final PartDeletionGateway? deletionGateway =
        gateway is PartDeletionGateway ? gateway as PartDeletionGateway : null;
    if (deletionGateway != null) {
      for (final versionId in parityVersionIds) {
        if (!isSafeParityVersionId(versionId)) continue;
        try {
          List<PartRef>? refs = await _db.remoteParityFor(versionId);
          if (refs == null || refs.isEmpty) {
            final listingGateway = _parityGateway;
            if (listingGateway != null) {
              refs = await listingGateway.listPartRefs(
                parityUploadIdFor(versionId),
              );
            }
          }
          if (refs != null && refs.isNotEmpty) {
            await deletionGateway.deletePartRefs(refs);
          }
        } on Object {
          // Best effort. Local cleanup and encrypted metadata still proceed.
        }
      }
    }
    for (final versionId in deletedVersionIds) {
      try {
        await _db.deleteRemoteParity(versionId);
      } on Object {
        // Best effort cleanup of an encrypted settings row.
      }
    }
  }

  Future<void> _deleteThumbnail(String nodeId) async {
    _thumbnailGenerations[nodeId] = (_thumbnailGenerations[nodeId] ?? 0) + 1;
    _thumbnailLoads.remove(nodeId);
    _thumbnailGenerator.invalidateNode(nodeId);
    final cache = _thumbnailCache;
    if (cache == null) return;
    try {
      await cache.delete(nodeId);
    } on Object {
      // Best effort. The tombstone already landed without the thumbnail.
    }
  }

  /// Writes the decrypted current version to a private temp file with an
  /// unguessable name. The caller owns the file and must delete it with
  /// [deleteTempFile] when done. [fileName] is treated as an untrusted
  /// basename; default names keep the original file extension.
  Future<File> decryptToTempFile(
    String nodeId, {
    Directory? directory,
    String? fileName,
  }) async {
    final node = await _nodeById(nodeId);
    final extension = node == null ? '' : p.extension(node.name);
    final dir = directory ?? Directory.systemTemp;
    await dir.create(recursive: true);
    final randomName = '${_randomHex(16)}$extension';
    final name =
        fileName == null ? randomName : _safeTempBaseName(fileName, randomName);
    final file = File(p.join(dir.path, name));
    await exportNodeToFile(nodeId, file);
    return file;
  }

  /// Streams one decrypted file block by block into [destination]. Any
  /// existing destination is replaced only after all blocks authenticate.
  Future<void> exportNodeToFile(String nodeId, File destination) async {
    final entry = await _currentVersion(nodeId);
    if (entry == null) {
      throw const VaultServiceException('This file has no stored content.');
    }
    final parent = destination.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }
    final temp = File(
      p.join(parent.path, '.orbit-export-${_randomHex(8)}.tmp'),
    );
    IOSink? sink;
    try {
      sink = temp.openWrite();
      await _writeVersionPlaintext(entry, sink);
      await sink.flush();
      await sink.close();
      sink = null;
      if (await destination.exists()) {
        await destination.delete();
      }
      await temp.rename(destination.path);
    } on Object {
      try {
        await sink?.close();
      } on Object {
        // Keep the original export error.
      }
      try {
        if (await temp.exists()) await temp.delete();
      } on Object {
        // Best effort cleanup of the partial temp file.
      }
      rethrow;
    }
  }

  Future<void> _writeVersionPlaintext(
    VersionWithParts entry,
    IOSink sink,
  ) async {
    final bundled = await _bundledSourceFor(entry.version);
    if (bundled != null) {
      final total = entry.version.size;
      final chunkSize = entry.version.blockSize > 0
          ? entry.version.blockSize
          : importBlockSize;
      var offset = 0;
      while (offset < total) {
        final remaining = total - offset;
        final take = remaining < chunkSize ? remaining : chunkSize;
        final chunk = await bundled.readPlaintextRange(offset, take);
        if (chunk.length != take) {
          throw StateError('short plaintext read for ${entry.version.id}');
        }
        sink.add(chunk);
        await sink.flush();
        offset += take;
      }
      return;
    }
    final fileKey = unwrapFileKey(
      _session.filewrapKey,
      entry.version.wrappedFileKey,
    );
    final source = _sourceForEntry(entry, fileKey);
    for (var index = 0; index < entry.version.totalBlocks; index++) {
      final cipher = await source.readCipherBlock(index);
      final plain = decryptBlock(
        fileKey,
        index,
        entry.version.totalBlocks,
        cipher,
      );
      sink.add(plain);
      await sink.flush();
    }
  }

  String _safeTempBaseName(String input, String fallback) {
    var name = input.replaceAll('\\', '/');
    final slash = name.lastIndexOf('/');
    if (slash >= 0) name = name.substring(slash + 1);
    name = name.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '').trim();
    if (name.isEmpty || name == '.' || name == '..') return fallback;
    return name;
  }

  /// Deletes a temp file from [decryptToTempFile], ignoring failures.
  Future<void> deleteTempFile(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on Object {
      // Best effort. A leftover temp file is swept with the system temp dir.
    }
  }

  /// Writes every live file as plaintext under [target], mirroring folder
  /// names. Existing files may be overwritten; nothing is ever deleted.
  Future<ExportManifest> exportAll(Directory target) async {
    _refuseAppDirectory(target);
    target.createSync(recursive: true);
    final manifest = ExportManifest(
      target: target,
      exported: [],
      skipped: await _hiddenPaths(),
      failed: [],
    );
    await _exportChildren(null, target, '', manifest);
    return manifest;
  }

  Future<void> _exportChildren(
    String? parentId,
    Directory directory,
    String prefix,
    ExportManifest manifest,
  ) async {
    final used = <String>{};
    for (final row in await _db.childrenOf(parentId)) {
      final name =
          _uniqueName(_safeName(row.name), used, caseInsensitive: true);
      final relative = prefix.isEmpty ? name : p.join(prefix, name);
      if (row.kind == NodeKind.folder.index) {
        final childDirectory = Directory(p.join(directory.path, name));
        try {
          childDirectory.createSync(recursive: true);
        } on FileSystemException {
          manifest.failed.add(relative);
          continue;
        }
        await _exportChildren(row.id, childDirectory, relative, manifest);
      } else {
        try {
          await exportNodeToFile(row.id, File(p.join(directory.path, name)));
          manifest.exported.add(relative);
        } on Object {
          manifest.failed.add(relative);
        }
      }
    }
  }

  /// Live nodes hidden under a trashed ancestor never enter the walk, so
  /// report them instead of dropping them silently.
  Future<List<String>> _hiddenPaths() async {
    final nodes = await _db.allNodes();
    final byId = {for (final node in nodes) node.id: node};
    final hidden = <String>[];
    for (final node in nodes) {
      if (node.isDeleted || node.kind != NodeKind.fileNode) continue;
      var ancestor = _nearestAncestor(node, byId);
      while (ancestor != null && !ancestor.isDeleted) {
        ancestor = _nearestAncestor(ancestor, byId);
      }
      if (ancestor != null) hidden.add(_pathOf(node, byId));
    }
    hidden.sort();
    return hidden;
  }

  void _refuseAppDirectory(Directory target) {
    final appDirectory = _appDirectory;
    if (appDirectory == null) return;
    final appPath = _canonicalPath(appDirectory.path);
    final targetPath = _canonicalPath(target.path);
    if (p.equals(appPath, targetPath) || p.isWithin(appPath, targetPath)) {
      throw const VaultServiceException(
        'Choose an export folder outside the Orbit app data.',
      );
    }
  }

  /// Resolves symlinks in the existing prefix of [path] and normalizes the
  /// rest, so a missing export target still gets a stable containment check.
  String _canonicalPath(String path) {
    var current = p.normalize(p.absolute(path));
    final missing = <String>[];
    while (true) {
      try {
        final resolved = File(current).resolveSymbolicLinksSync();
        return p.normalize(
          missing.isEmpty
              ? resolved
              : p.joinAll([resolved, ...missing.reversed]),
        );
      } on FileSystemException {
        final parent = p.dirname(current);
        if (parent == current) {
          return p.normalize(p.joinAll([current, ...missing.reversed]));
        }
        missing.add(p.basename(current));
        current = parent;
      }
    }
  }

  Future<VersionWithParts?> _currentVersion(String nodeId) =>
      _db.currentVersionWithParts(nodeId);

  Future<OrbitNode?> _nodeById(String nodeId) => _db.orbitNodeById(nodeId);

  Future<T> _withMetadataLock<T>(Future<T> Function() action) async {
    final previous = _metadataLock;
    final gate = Completer<void>();
    _metadataLock = gate.future;
    try {
      if (previous != null) await previous;
      return await action();
    } finally {
      gate.complete();
      if (identical(_metadataLock, gate.future)) {
        _metadataLock = null;
      }
    }
  }

  Future<void> _ensureAppliedOpIdsLoaded() async {
    if (_appliedOpIdsLoaded) return;
    final raw = await _db.getSetting(appliedOpIdsSetting);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is String && item.isNotEmpty) {
              _appliedOpIds.add(item);
            }
          }
        }
      } on FormatException {
        // Ignore corrupt persisted cache and start fresh.
      }
    }
    _appliedOpIdsLoaded = true;
  }

  Future<void> _persistAppliedOpIds() async {
    while (_appliedOpIds.length > _maxPersistedAppliedOpIds) {
      _appliedOpIds.remove(_appliedOpIds.first);
    }
    await _db.setSetting(
      appliedOpIdsSetting,
      jsonEncode(_appliedOpIds.toList(growable: false)),
    );
  }

  Future<void> _emitOps(List<_PendingOp> ops) async {
    if (ops.isEmpty) return;
    await _withMetadataLock(() async {
      for (final op in ops) {
        await _appendOpUnlocked(
          op.clock,
          op.kind,
          nodeId: op.nodeId,
          name: op.name,
          parentId: op.parentId,
          versionId: op.versionId,
        );
      }
    });
  }

  Future<void> _appendOp(
    HybridClock clock,
    OpKind kind, {
    required String nodeId,
    String? name,
    String? parentId,
    String? versionId,
  }) =>
      _withMetadataLock(
        () => _appendOpUnlocked(
          clock,
          kind,
          nodeId: nodeId,
          name: name,
          parentId: parentId,
          versionId: versionId,
        ),
      );

  Future<void> _appendOpUnlocked(
    HybridClock clock,
    OpKind kind, {
    required String nodeId,
    String? name,
    String? parentId,
    String? versionId,
  }) async {
    await _ensureAppliedOpIdsLoaded();
    final id = _randomHex(16);
    await _sync.appendOp(
      OrbitOp(
        id: id,
        clock: clock,
        deviceId: clock.deviceId,
        kind: kind,
        nodeId: nodeId,
        name: name,
        parentId: parentId,
        versionId: versionId,
      ),
    );
    _appliedOpIds.add(id);
    await _persistAppliedOpIds();
    final known = _knownOpCount;
    if (known != null) _knownOpCount = known + 1;
  }

  /// Whether a deferred metadata snapshot still needs to be published.
  Future<bool> hasPendingSnapshot() =>
      _withMetadataLock(_hasPendingSnapshotUnlocked);

  Future<bool> _hasPendingSnapshotUnlocked() async =>
      _snapshotDirty ||
      (await _db.getSetting(_pendingSnapshotSettingKey)) == '1';

  /// Writes a deferred metadata snapshot if one or more imports passed
  /// `deferSnapshot: true`. Safe to call when clean.
  Future<void> flushPendingSnapshot() => _withMetadataLock(() async {
        if (!await _hasPendingSnapshotUnlocked()) return;
        try {
          await _saveSnapshotUnlocked();
        } on Object {
          _snapshotDirty = true;
          rethrow;
        }
      });

  Future<void> _saveSnapshot() => _withMetadataLock(_saveSnapshotUnlocked);

  Future<void> _saveSnapshotUnlocked() async {
    await _ensureAppliedOpIdsLoaded();
    final opCount = await _opCount();
    final allNodes = await _db.allNodes();
    final allVersions = await _db.allVersionsWithParts();
    final pendingNodeIds = <String>{};
    final syncedNodeIds = <String>{};
    final syncedVersions = <VersionWithParts>[];
    for (final entry in allVersions) {
      if (_isPendingUploadParts(entry.parts)) {
        pendingNodeIds.add(entry.version.nodeId);
      } else {
        syncedNodeIds.add(entry.version.nodeId);
        syncedVersions.add(entry);
      }
    }
    pendingNodeIds.removeAll(syncedNodeIds);
    final syncedNodes = pendingNodeIds.isEmpty
        ? allNodes
        : [
            for (final node in allNodes)
              if (!(node.kind == NodeKind.fileNode &&
                  pendingNodeIds.contains(node.id)))
                node,
          ];
    await _sync.saveSnapshot(
      VaultSnapshot(
        nodes: syncedNodes,
        versions: syncedVersions,
        opCount: opCount,
        bundles: await _db.allBundles(),
        entries: await _db.allBundleEntries(),
        appliedOpIds: List<String>.unmodifiable(_appliedOpIds),
      ),
    );
    _snapshotDirty = false;
    await _db.setSetting(_pendingSnapshotSettingKey, '0');
    if (_metadataCompactionThreshold > 0 &&
        opCount >= _metadataCompactionThreshold) {
      ({int removed, Set<String>? remainingOpIds})? outcome;
      try {
        outcome = await _sync.compactIfApplied(_appliedOpIds);
      } on Object {
        // Compaction is maintenance. A later snapshot retries it.
      }
      final remainingOpIds = outcome?.remainingOpIds;
      if (remainingOpIds != null) {
        _knownOpCount = remainingOpIds.length;
        if (outcome!.removed > 0) {
          _appliedOpIds.retainAll(remainingOpIds);
          try {
            await _persistAppliedOpIds();
          } on Object {
            // Keep the applied set; compaction retries on the next snapshot.
          }
        }
      } else {
        // Reload op ids from what remains in the channel next time.
        _knownOpCount = null;
      }
    }
  }

  /// Counting ops means decrypting every metadata message. Do it once per
  /// service, then track appends, or every mutation is quadratic.
  Future<int> _opCount() async {
    final known = _knownOpCount;
    if (known != null) return known;
    final ops = await _sync.loadOps();
    _knownOpCount = ops.length;
    return ops.length;
  }

  OrbitNode? _nearestAncestor(OrbitNode node, Map<String, OrbitNode> byId) {
    final parentId = node.parentId;
    return parentId == null ? null : byId[parentId];
  }

  Set<String> _subtreeIds(String rootId, List<OrbitNode> nodes) {
    final children = <String, List<String>>{};
    for (final node in nodes) {
      final parentId = node.parentId;
      if (parentId != null) {
        children.putIfAbsent(parentId, () => []).add(node.id);
      }
    }
    final ids = <String>{rootId};
    final queue = <String>[rootId];
    while (queue.isNotEmpty) {
      for (final child in children[queue.removeLast()] ?? const <String>[]) {
        if (ids.add(child)) queue.add(child);
      }
    }
    return ids;
  }

  String _pathOf(OrbitNode node, Map<String, OrbitNode> byId) {
    final names = <String>[_safeName(node.name)];
    var parent = _nearestAncestor(node, byId);
    while (parent != null) {
      names.add(_safeName(parent.name));
      parent = _nearestAncestor(parent, byId);
    }
    return p.joinAll(names.reversed.toList());
  }

  Future<({String finalName, bool renamed, List<_PendingOp> ops})> _moveLocal(
    String nodeId,
    String? newParentId,
  ) async {
    final node = await _nodeById(nodeId);
    if (node == null || node.isDeleted) {
      throw const VaultServiceException('That item no longer exists.');
    }
    await _validateDestination(node, newParentId);
    final siblings = await _db.childrenOf(newParentId);
    final used = <String>{
      for (final sibling in siblings)
        if (sibling.id != nodeId) sibling.name,
    };
    final oldName = node.name;
    final finalName = _uniqueName(oldName, used);
    if (node.parentId == newParentId && finalName == oldName) {
      return (finalName: oldName, renamed: false, ops: const <_PendingOp>[]);
    }
    final clock = _clock();
    node.parentId = newParentId;
    node.name = finalName;
    node.updatedClock = clock;
    await _db.saveNode(node);
    final ops = <_PendingOp>[
      _PendingOp(clock, OpKind.move, nodeId: nodeId, parentId: newParentId),
      if (finalName != oldName)
        _PendingOp(clock, OpKind.rename, nodeId: nodeId, name: finalName),
    ];
    return (
      finalName: finalName,
      renamed: finalName != oldName,
      ops: ops,
    );
  }

  Future<void> _validateDestination(
    OrbitNode source,
    String? newParentId,
  ) async {
    if (newParentId == null) return;
    if (newParentId == source.id) {
      throw const VaultServiceException(
        'A folder cannot be placed inside itself.',
      );
    }
    final destination = await _nodeById(newParentId);
    if (destination == null ||
        destination.isDeleted ||
        destination.kind != NodeKind.folder) {
      throw const VaultServiceException(
        'Choose a live folder as the destination.',
      );
    }
    if (source.kind != NodeKind.folder) return;
    OrbitNode? current = destination;
    final seen = <String>{};
    while (current != null && seen.add(current.id)) {
      if (current.id == source.id) {
        throw const VaultServiceException(
          'A folder cannot be placed inside itself.',
        );
      }
      final parentId = current.parentId;
      if (parentId == null) break;
      current = await _nodeById(parentId);
    }
  }

  Future<
      ({
        String nodeId,
        List<_PendingOp> ops,
        List<(String, String)> parityCopies,
      })> _copyNodeLocal(
    String nodeId,
    String? newParentId, {
    String? name,
  }) async {
    final source = await _nodeById(nodeId);
    if (source == null || source.isDeleted) {
      throw const VaultServiceException('That item no longer exists.');
    }
    await _validateDestination(source, newParentId);
    final desired = name == null ? source.name : _checkedName(name);
    final siblings = await _db.childrenOf(newParentId);
    final used = {for (final sibling in siblings) sibling.name};
    final copyName = _uniqueName(desired, used);
    final ops = <_PendingOp>[];
    final parityCopies = <(String, String)>[];
    final newId = await _copySubtreeLocal(
      source,
      newParentId,
      copyName,
      _clock(),
      ops,
      parityCopies,
    );
    return (nodeId: newId, ops: ops, parityCopies: parityCopies);
  }

  Future<String> _copySubtreeLocal(
    OrbitNode source,
    String? newParentId,
    String copyName,
    HybridClock clock,
    List<_PendingOp> ops,
    List<(String, String)> parityCopies,
  ) async {
    if (source.kind == NodeKind.fileNode) {
      final current = await _db.currentVersionWithParts(source.id);
      if (current != null && _isPendingUploadParts(current.parts)) {
        throw const VaultServiceException(
          'Wait for this file to finish uploading before copying it.',
        );
      }
    }
    final newId = _randomHex(16);
    await _db.saveNode(
      OrbitNode(
        id: newId,
        parentId: newParentId,
        name: copyName,
        kind: source.kind,
        createdClock: clock,
        updatedClock: clock,
      ),
    );
    if (source.kind == NodeKind.folder) {
      ops.add(
        _PendingOp(
          clock,
          OpKind.createFolder,
          nodeId: newId,
          name: copyName,
          parentId: newParentId,
        ),
      );
      final used = <String>{};
      for (final row in await _db.childrenOf(source.id)) {
        if (row.deletedPhysical != null) continue;
        final child = await _nodeById(row.id);
        if (child == null || child.isDeleted) continue;
        final childName = _uniqueName(child.name, used);
        await _copySubtreeLocal(
          child,
          newId,
          childName,
          _clock(),
          ops,
          parityCopies,
        );
      }
      return newId;
    }

    String? newVersionId;
    final sourceEntry = await _db.currentVersionWithParts(source.id);
    if (sourceEntry != null) {
      final version = sourceEntry.version;
      newVersionId = 'version-${_randomHex(16)}';
      await _db.saveVersion(
        FileVersion(
          id: newVersionId,
          nodeId: newId,
          size: version.size,
          blockSize: version.blockSize,
          partBlockCount: version.partBlockCount,
          totalBlocks: version.totalBlocks,
          wrappedFileKey: version.wrappedFileKey,
          dedupHash: version.dedupHash,
          createdClock: version.createdClock,
        ),
        [
          for (final part in sourceEntry.parts)
            PartRef(
              versionId: newVersionId,
              partNumber: part.partNumber,
              chatId: part.chatId,
              messageId: part.messageId,
              remoteFileId: part.remoteFileId,
              remoteUniqueId: part.remoteUniqueId,
              offset: part.offset,
              size: part.size,
              blockCount: part.blockCount,
            ),
        ],
      );
      final bundleEntry = await _db.bundleEntryForVersion(version.id);
      if (bundleEntry != null) {
        await _db.saveBundleEntry(
          BundleEntryRow(
            versionId: newVersionId,
            bundleId: bundleEntry.bundleId,
            bundleOffset: bundleEntry.bundleOffset,
            length: bundleEntry.length,
          ),
        );
      }
      parityCopies.add((version.id, newVersionId));
    }
    ops.add(
      _PendingOp(
        clock,
        OpKind.putVersion,
        nodeId: newId,
        name: copyName,
        parentId: newParentId,
        versionId: newVersionId,
      ),
    );
    return newId;
  }

  Future<void> _copyParity(
    String sourceVersionId,
    String newVersionId,
  ) async {
    final root = _vaultRoot;
    if (root == null) return;
    final parity = await _db.parityFor(sourceVersionId);
    if (parity == null || parity.shardPaths.isEmpty) return;
    final targetDirectory =
        Directory(p.join(root.path, 'parity', newVersionId));
    var saved = false;
    try {
      await targetDirectory.create(recursive: true);
      final newPaths = <String>[];
      for (var i = 0; i < parity.shardPaths.length; i++) {
        final relative = parity.shardPaths[i];
        if (p.isAbsolute(relative) ||
            relative.contains('\\') ||
            p.split(relative).contains('..')) {
          return;
        }
        final source = File(p.join(root.path, relative));
        if (!await source.exists()) return;
        final newRelative = p.join('parity', newVersionId, 'parity-$i.bin');
        final target = File(p.join(root.path, newRelative));
        await target.parent.create(recursive: true);
        await source.copy(target.path);
        newPaths.add(newRelative);
      }
      await _db.saveParitySet(
        versionId: newVersionId,
        k: parity.set.k,
        parityCount: parity.set.parityCount,
        shardSize: parity.set.shardSize,
        totalSize: parity.set.totalSize,
        shardPaths: newPaths,
      );
      saved = true;
    } on Object {
      // Best effort local parity duplication; the copied file still reads.
    } finally {
      if (!saved) {
        try {
          if (await targetDirectory.exists()) {
            await targetDirectory.delete(recursive: true);
          }
        } on Object {
          // Orphan parity files for a version without a row are harmless.
        }
      }
    }
  }

  Future<({bool renamed, List<_PendingOp> ops})> _restoreLocal(
    OrbitNode node,
  ) async {
    final siblings = await _db.childrenOf(node.parentId);
    final used = {for (final sibling in siblings) sibling.name};
    final finalName = _uniqueName(node.name, used);
    final renamed = finalName != node.name;
    final clock = _clock();
    node.deletedClock = null;
    node.name = finalName;
    node.updatedClock = clock;
    await _db.saveNode(node);
    final ops = <_PendingOp>[
      _PendingOp(clock, OpKind.restore, nodeId: node.id),
      if (renamed)
        _PendingOp(clock, OpKind.rename, nodeId: node.id, name: finalName),
    ];
    return (renamed: renamed, ops: ops);
  }

  String _checkedName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const VaultServiceException('Enter a name.');
    }
    return trimmed;
  }

  String _safeName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[/\\\x00]'), '_').trim();
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') return 'untitled';
    return cleaned;
  }

  String _uniqueName(
    String name,
    Set<String> used, {
    bool caseInsensitive = false,
  }) {
    String keyOf(String value) => caseInsensitive ? value.toLowerCase() : value;
    if (used.add(keyOf(name))) return name;
    final extension = p.extension(name);
    final base = p.basenameWithoutExtension(name);
    var suffix = 2;
    var candidate = '$base ($suffix)$extension';
    while (!used.add(keyOf(candidate))) {
      suffix++;
      candidate = '$base ($suffix)$extension';
    }
    return candidate;
  }

  String _randomHex(int byteCount) {
    final buffer = StringBuffer();
    for (var i = 0; i < byteCount; i++) {
      buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  Uint8List _randomBytes(int count) => Uint8List.fromList(
        [for (var i = 0; i < count; i++) _random.nextInt(256)],
      );
}

/// Reads a 0.33 locally staged encrypted upload (`<jobId>.enc`) while its
/// upload is still pending, falling back to the synced version once present.
class _StagedEncryptedFileBlockSource implements BlockSource {
  _StagedEncryptedFileBlockSource({
    required File file,
    required this.version,
    required List<int> fileKey,
    int cacheBlocks = 64,
    BlockRunDecryptor? decryptRun,
    Future<BlockSource?> Function()? resolveFallbackSource,
  })  : _file = file,
        _fileKey = Uint8List.fromList(fileKey),
        _cacheBlocks = cacheBlocks < 1 ? 1 : cacheBlocks,
        _decryptRun = decryptRun,
        _resolveFallbackSource = resolveFallbackSource;

  final File _file;
  final FileVersion version;
  final Uint8List _fileKey;
  final int _cacheBlocks;
  final BlockRunDecryptor? _decryptRun;
  final Future<BlockSource?> Function()? _resolveFallbackSource;
  BlockSource? _fallback;
  Future<BlockSource?>? _fallbackFuture;
  final Map<int, Uint8List> _plaintextCache = <int, Uint8List>{};

  Future<BlockSource?> _resolveFallbackOnce() {
    final existing = _fallbackFuture;
    if (existing != null) return existing;
    final resolver = _resolveFallbackSource;
    if (resolver == null) return Future<BlockSource?>.value(null);
    final future = resolver().then((source) {
      _fallback = source;
      return source;
    });
    _fallbackFuture = future;
    return future;
  }

  @override
  int get plainSize => version.size;

  int get _cipherSize =>
      version.size + version.totalBlocks * cipherBlockOverhead;

  int get _cipherStride => version.blockSize + cipherBlockOverhead;

  int _cipherOffset(int blockIndex) => blockIndex * _cipherStride;

  int _cipherBlockLength(int blockIndex) {
    final plainStart = blockIndex * version.blockSize;
    final remaining = version.size - plainStart;
    final plainLength = version.size == 0
        ? 0
        : (remaining < version.blockSize ? remaining : version.blockSize);
    return plainLength + cipherBlockOverhead;
  }

  @override
  Future<Uint8List> readCipherBlock(int blockIndex) {
    final fallback = _fallback;
    if (fallback != null) return fallback.readCipherBlock(blockIndex);
    if (blockIndex < 0 || blockIndex >= version.totalBlocks) {
      throw RangeError.range(
        blockIndex,
        0,
        version.totalBlocks - 1,
        'blockIndex',
      );
    }
    return fetchCipherRange(
      _cipherOffset(blockIndex),
      _cipherBlockLength(blockIndex),
    );
  }

  Future<Uint8List> _readLocalCipherRange(int offset, int length) async {
    final raf = await _file.open();
    try {
      await raf.setPosition(offset);
      final bytes = await raf.read(length);
      if (bytes.length != length) {
        throw GatewayFailure(
          'short local cipher read: ${bytes.length} of $length bytes',
        );
      }
      return bytes;
    } finally {
      await raf.close();
    }
  }

  @override
  Future<Uint8List> fetchCipherRange(int offset, int length) async {
    final existingFallback = _fallback;
    if (existingFallback != null) {
      return existingFallback.fetchCipherRange(offset, length);
    }
    if (offset < 0) throw RangeError.value(offset, 'offset');
    if (length < 0) throw RangeError.value(length, 'length');
    if (offset + length > _cipherSize) {
      throw RangeError('cipher range out of bounds');
    }
    if (length == 0) return Uint8List(0);
    try {
      return await _readLocalCipherRange(offset, length);
    } on FileSystemException {
      final fallback = await _resolveFallbackOnce();
      if (fallback == null) rethrow;
      return fallback.fetchCipherRange(offset, length);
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

  Future<Map<int, Uint8List>> _fetchAndDecryptRun(
    int firstIndex,
    int lastIndex,
  ) async {
    final cipherStart = _cipherOffset(firstIndex);
    final cipherEnd = _cipherOffset(lastIndex) + _cipherBlockLength(lastIndex);
    final cipher =
        await _readLocalCipherRange(cipherStart, cipherEnd - cipherStart);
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
      for (var i = 0; i < expected; i++) {
        final index = firstIndex + i;
        _cachePut(index, plains[i]);
        result[index] = plains[i];
      }
      return result;
    }
    var offset = 0;
    for (var index = firstIndex; index <= lastIndex; index++) {
      final blockLen = _cipherBlockLength(index);
      final plain = decryptBlock(
        _fileKey,
        index,
        version.totalBlocks,
        Uint8List.sublistView(cipher, offset, offset + blockLen),
      );
      offset += blockLen;
      _cachePut(index, plain);
      result[index] = plain;
    }
    return result;
  }

  @override
  Future<void> prefetchRange(int start, int length) async {
    final fallback = _fallback;
    if (fallback != null) {
      await fallback.prefetchRange(start, length);
      return;
    }
    if (start < 0 ||
        length <= 0 ||
        version.size == 0 ||
        start >= version.size) {
      return;
    }
    try {
      await readPlaintextRange(start, min(length, version.size - start));
    } on Object {
      // Prefetch is best effort.
    }
  }

  @override
  Future<Uint8List> readPlaintextRange(int start, int length) async {
    final existingFallback = _fallback;
    if (existingFallback != null) {
      return existingFallback.readPlaintextRange(start, length);
    }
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
    try {
      for (var groupStart = 0;
          groupStart < indices.length;
          groupStart += _cacheBlocks) {
        final groupEnd = min(groupStart + _cacheBlocks, indices.length);
        final ready = <int, Uint8List>{};
        final missing = <int>[];
        for (var pos = groupStart; pos < groupEnd; pos++) {
          final index = indices[pos];
          final cached = _cacheGet(index);
          if (cached != null) {
            ready[index] = cached;
          } else {
            missing.add(index);
          }
        }
        var pos = 0;
        while (pos < missing.length) {
          final first = missing[pos];
          var last = first;
          while (pos + 1 < missing.length && missing[pos + 1] == last + 1) {
            pos++;
            last = missing[pos];
          }
          ready.addAll(await _fetchAndDecryptRun(first, last));
          pos++;
        }
        for (var idxPos = groupStart; idxPos < groupEnd; idxPos++) {
          final index = indices[idxPos];
          final plain = ready[index]!;
          final blockStart = index * version.blockSize;
          final from = max(start, blockStart);
          final to = min(end, blockStart + plain.length);
          if (to <= from) continue;
          out.setRange(from - start, to - start, plain, from - blockStart);
        }
      }
      return out;
    } on FileSystemException {
      final fallback = await _resolveFallbackOnce();
      if (fallback == null) rethrow;
      return fallback.readPlaintextRange(start, length);
    }
  }
}

class _PendingOp {
  const _PendingOp(
    this.clock,
    this.kind, {
    required this.nodeId,
    this.name,
    this.parentId,
    this.versionId,
  });

  final HybridClock clock;
  final OpKind kind;
  final String nodeId;
  final String? name;
  final String? parentId;
  final String? versionId;
}

int _blockCountForCipherRun({
  required int firstIndex,
  required int totalBlocks,
  required int blockSize,
  required int plainSize,
  required int cipherRunLength,
}) {
  if (cipherRunLength == 0) return 0;
  if (cipherRunLength < 0 ||
      blockSize <= 0 ||
      totalBlocks <= 0 ||
      firstIndex < 0 ||
      firstIndex >= totalBlocks) {
    throw CryptoFailure(
      'invalid cipher run geometry '
      '(firstIndex=$firstIndex, totalBlocks=$totalBlocks, '
      'blockSize=$blockSize, cipherRunLength=$cipherRunLength)',
    );
  }
  var consumed = 0;
  var blockCount = 0;
  for (var index = firstIndex; index < totalBlocks; index++) {
    final plainStart = index * blockSize;
    final remaining = plainSize - plainStart;
    if (plainSize > 0 && remaining <= 0) {
      throw CryptoFailure('cipher run exceeds file bounds at block $index');
    }
    final plainLen =
        plainSize == 0 ? 0 : (remaining < blockSize ? remaining : blockSize);
    final cipherLen = plainLen + cipherBlockOverhead;
    consumed += cipherLen;
    blockCount++;
    if (consumed == cipherRunLength) return blockCount;
    if (consumed > cipherRunLength) {
      throw CryptoFailure(
        'cipher run truncated at block $index '
        '(expected $consumed bytes, got $cipherRunLength)',
      );
    }
  }
  throw CryptoFailure(
    'cipher run length mismatch '
    '(consumed $consumed bytes through block ${totalBlocks - 1}, '
    'got $cipherRunLength)',
  );
}

Future<List<Uint8List>> _decryptCipherRun({
  required Uint8List fileKey,
  required int firstIndex,
  required int totalBlocks,
  required int blockSize,
  required int plainSize,
  required Uint8List cipherRun,
}) {
  final blockCount = _blockCountForCipherRun(
    firstIndex: firstIndex,
    totalBlocks: totalBlocks,
    blockSize: blockSize,
    plainSize: plainSize,
    cipherRunLength: cipherRun.length,
  );
  if (blockCount == 0 && cipherRun.isEmpty) {
    return Future<List<Uint8List>>.value(const <Uint8List>[]);
  }
  return CryptoWorker.instance.decryptContiguousRun(
    fileKey: fileKey,
    firstBlockIndex: firstIndex,
    blockCount: blockCount,
    totalBlocks: totalBlocks,
    blockSize: blockSize,
    fileSize: plainSize,
    cipherBytes: cipherRun,
  );
}
