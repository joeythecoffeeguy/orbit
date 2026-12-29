import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:path/path.dart' as p;

import '../core_crypto/block_crypto.dart';
import '../core_crypto/hmac_sha256.dart';
import '../core_models/models.dart';
import '../core_transfer/streaming_upload.dart';
import '../core_transfer/transfer.dart';
import '../db/database.dart';
import '../telegram_gateway/gateway.dart';
import '../vault/parity_collector.dart';
import '../vault/secret_store.dart';
import '../vault/vault_service.dart';

/// Job kind stored in the jobs table for uploads.
const String uploadJobKind = 'upload';

/// Upper guard on one upload source, kept for the local staging copy.
const int maxUploadBytes = 4 * 1024 * 1024 * 1024;

// shortcut: Telegram allows at most 4000 parts per upload. The default 256 KiB
// blocks grouped 16 per part stay near 1024 parts at the 4 GiB cap, so raising
// the cap needs a matching part size review.
const int maxUploadParts = 4000;

const int maxConsecutiveFloodWaits = 5;
const int maxCompletedJobs = 50;
const Duration backupGatePollInterval = Duration(seconds: 5);

/// How long pause and cancel wait for the active part to settle before they
/// acknowledge and persist the new state themselves. One part send can block
/// for minutes on a slow network, so the user must not wait for it.
const Duration transferStopGrace = Duration(milliseconds: 150);
const int _copyChunkBytes = 256 * 1024;

const Object _unset = Object();

/// Copies one picked content URI into a staging temp file and returns the
/// lowercase hex HMAC-SHA256 of the plaintext read. Implemented on Android by
/// the native picker bridge; tests can inject a fake.
typedef UriStageCallback = Future<String> Function({
  required String jobId,
  required String uri,
  required String destinationPath,
  required List<int> hashKey,
  required void Function(int bytes) onProgress,
});

/// Asks the native stager to stop copying one job.
typedef UriCancelCallback = Future<void> Function(String jobId);

/// Releases the persistable read grant for one abandoned content URI.
typedef UriReleaseCallback = Future<void> Function(String uri);

/// Upload job payload stored as JSON in [JobRow.payload].
///
/// [wrappedFileKey] is base64 of wrapFileKey(session.filewrapKey, fileKey).
/// The raw file key is never stored.
class UploadJob {
  const UploadJob({
    required this.id,
    required this.nodeId,
    required this.uploadId,
    required this.parentId,
    required this.name,
    required this.size,
    required this.blockSize,
    required this.partBlockCount,
    required this.totalBlocks,
    required this.wrappedFileKey,
    this.dedupHash,
    this.partsDone = 0,
    this.bytesDone = 0,
    this.priority = 0,
    this.error,
    this.waitReason,
    this.staging = false,
    this.sourcePath,
    this.sourceUri,
    this.uploadStarted = false,
    this.localNodeCommitted = false,
  });

  factory UploadJob.fromJson(Map<String, Object?> json) {
    final size = _jsonInt(json, 'size');
    final blockSize = _jsonInt(json, 'blockSize');
    final partBlockCount = _jsonInt(json, 'partBlockCount');
    final totalBlocks = _jsonInt(json, 'totalBlocks');
    if (size < 0 || blockSize <= 0 || partBlockCount <= 0 || totalBlocks <= 0) {
      throw const FormatException('invalid upload job dimensions');
    }
    return UploadJob(
      id: _jsonString(json, 'id'),
      nodeId: _jsonString(json, 'nodeId'),
      uploadId: _jsonString(json, 'uploadId'),
      parentId: _jsonOptionalString(json, 'parentId'),
      name: _jsonString(json, 'name'),
      size: size,
      blockSize: blockSize,
      partBlockCount: partBlockCount,
      totalBlocks: totalBlocks,
      wrappedFileKey: _jsonString(json, 'wrappedFileKey'),
      dedupHash: _jsonOptionalString(json, 'dedupHash'),
      partsDone: _jsonOptionalInt(json, 'partsDone') ?? 0,
      bytesDone: _jsonOptionalInt(json, 'bytesDone') ?? 0,
      priority: _jsonOptionalInt(json, 'priority') ?? 0,
      error: _jsonOptionalString(json, 'error'),
      waitReason: _jsonOptionalString(json, 'waitReason'),
      staging: _jsonOptionalBool(json, 'staging') ?? false,
      sourcePath: _jsonOptionalString(json, 'sourcePath'),
      sourceUri: _jsonOptionalString(json, 'sourceUri'),
      uploadStarted: _jsonOptionalBool(json, 'uploadStarted') ?? true,
      localNodeCommitted:
          (_jsonOptionalBool(json, 'localNodeCommitted') ?? false) ||
              json['stage'] == 'encryptedLocal' ||
              json['stage'] == 'uploading',
    );
  }

  final String id;
  final String nodeId;
  final String uploadId;
  final String? parentId;
  final String name;
  final int size;
  final int blockSize;
  final int partBlockCount;
  final int totalBlocks;
  final String wrappedFileKey;
  final String? dedupHash;
  final int partsDone;
  final int bytesDone;
  final int priority;
  final String? error;
  final String? waitReason;

  /// True while the source is still copying into private staging. Such rows
  /// are visible in the UI but never claimed by a worker.
  final bool staging;

  /// Source file used while [staging] is true, kept so a staging copy can
  /// resume after the process is recreated. Cleared once staging finishes.
  final String? sourcePath;

  /// Android content URI staged by the native picker bridge, kept so a copy
  /// can resume after process recreation. Cleared once staging finishes.
  final String? sourceUri;

  /// Set by 0.33 jobs once part transmission started. Missing in older
  /// payloads defaults to true so restart lists existing parts.
  final bool uploadStarted;

  /// True when a 0.33 job already saved a local pending_upload node, so a
  /// purge before completion is not undone by completion.
  final bool localNodeCommitted;

  int get partCount => (totalBlocks + partBlockCount - 1) ~/ partBlockCount;
  int get bytesTotal => size + totalBlocks * cipherBlockOverhead;

  UploadJob copyWith({
    String? name,
    int? partsDone,
    int? bytesDone,
    int? priority,
    Object? dedupHash = _unset,
    Object? error = _unset,
    Object? waitReason = _unset,
    bool? staging,
    Object? sourcePath = _unset,
    Object? sourceUri = _unset,
    bool? uploadStarted,
    bool? localNodeCommitted,
  }) {
    return UploadJob(
      id: id,
      nodeId: nodeId,
      uploadId: uploadId,
      parentId: parentId,
      name: name ?? this.name,
      size: size,
      blockSize: blockSize,
      partBlockCount: partBlockCount,
      totalBlocks: totalBlocks,
      wrappedFileKey: wrappedFileKey,
      dedupHash:
          identical(dedupHash, _unset) ? this.dedupHash : dedupHash as String?,
      partsDone: partsDone ?? this.partsDone,
      bytesDone: bytesDone ?? this.bytesDone,
      priority: priority ?? this.priority,
      error: identical(error, _unset) ? this.error : error as String?,
      waitReason: identical(waitReason, _unset)
          ? this.waitReason
          : waitReason as String?,
      staging: staging ?? this.staging,
      sourcePath: identical(sourcePath, _unset)
          ? this.sourcePath
          : sourcePath as String?,
      sourceUri:
          identical(sourceUri, _unset) ? this.sourceUri : sourceUri as String?,
      uploadStarted: uploadStarted ?? this.uploadStarted,
      localNodeCommitted: localNodeCommitted ?? this.localNodeCommitted,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'nodeId': nodeId,
        'uploadId': uploadId,
        'parentId': parentId,
        'name': name,
        'size': size,
        'blockSize': blockSize,
        'partBlockCount': partBlockCount,
        'totalBlocks': totalBlocks,
        'wrappedFileKey': wrappedFileKey,
        'dedupHash': dedupHash,
        'partsDone': partsDone,
        'bytesDone': bytesDone,
        'priority': priority,
        'error': error,
        'waitReason': waitReason,
        if (staging) 'staging': true,
        if (sourcePath != null) 'sourcePath': sourcePath,
        if (sourceUri != null) 'sourceUri': sourceUri,
        'uploadStarted': uploadStarted,
        if (localNodeCommitted) 'localNodeCommitted': true,
      };
}

String _jsonString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String) return value;
  throw FormatException('missing string "$key"');
}

String? _jsonOptionalString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null || value is String) return value as String?;
  throw FormatException('"$key" is not a string');
}

int _jsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  throw FormatException('missing int "$key"');
}

int? _jsonOptionalInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null || value is int) return value as int?;
  throw FormatException('"$key" is not an int');
}

bool? _jsonOptionalBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null || value is bool) return value as bool?;
  throw FormatException('"$key" is not a bool');
}

UploadJob _decodePayload(String payload) {
  final decoded = jsonDecode(payload);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('job payload is not an object');
  }
  return UploadJob.fromJson(decoded);
}

class _RunningJob {
  _RunningJob({required this.row, required this.payload});

  JobRow row;
  UploadJob payload;
  bool pauseRequested = false;
  bool cancelRequested = false;
  bool progressWriteQueued = false;
  bool progressDirty = false;
  Future<void> progressWrites = Future<void>.value();
  Object? progressError;
  final Completer<void> stopped = Completer<void>();
}

class _QueuedCandidate {
  _QueuedCandidate(this.row, this.payload);

  final JobRow row;
  final UploadJob? payload;

  int get priority => payload?.priority ?? 0;
}

/// One staged small file waiting for its bundle to fill or flush. The job
/// row and staged file already exist, so a crash before the flush leaves a
/// normal queued job that the next queue uploads on its own.
class _PendingBundleMember {
  const _PendingBundleMember({
    required this.jobId,
    required this.parentId,
    required this.name,
    required this.size,
  });

  final String jobId;
  final String? parentId;
  final String name;
  final int size;
}

class _QueueDigestSink implements Sink<crypto.Digest> {
  crypto.Digest? value;

  @override
  void add(crypto.Digest data) {
    value = data;
  }

  @override
  void close() {}
}

class _PendingSleep {
  _PendingSleep(this.completer);

  final Completer<bool> completer;
  Timer? timer;

  void cancel() {
    timer?.cancel();
    if (!completer.isCompleted) completer.complete(false);
  }
}

/// Runs upload jobs one at a time over a persisted jobs table.
///
/// The vault session supplies the wrapping and dedup keys. The session object
/// is only held in memory; persisted job payloads carry the wrapped file key.
///
/// Queue order is priority descending, then createdAt, then id. [prioritize]
/// and [resume] move a job to the front by bumping its payload priority.
///
/// Small files at the standard import geometry are staged into a pending
/// bundle keyed by parent instead of uploading one by one. The bundle
/// flushes when it reaches [_bundleMaxBytes], when the queue sits idle for
/// [_bundleIdleDelay], or on [flushBundles]. A null threshold disables
/// bundling. Jobs enqueued at a custom block geometry keep the individual
/// upload path, because the bundle stream fixes the standard geometry.
class TransferQueue {
  TransferQueue({
    required OrbitDatabase db,
    required VaultService vault,
    required TelegramGateway gateway,
    required Directory stagingRoot,
    required VaultSession session,
    Random? random,
    Future<void> Function(Duration)? sleep,
    HybridClock Function()? clockFactory,
    Future<bool> Function()? canRunWorker,
    String? Function()? waitReason,
    int? bundleThresholdBytes = 64 * 1024,
    int bundleMaxBytes = 16 * 1024 * 1024,
    Duration bundleIdleDelay = const Duration(seconds: 2),
    int maxConcurrentJobs = 3,
    int partConcurrency = 2,
    Duration snapshotFlushDelay = TransferQueue.snapshotFlushDelay,
    UriStageCallback? uriStage,
    UriCancelCallback? uriCancel,
    UriReleaseCallback? uriRelease,
  })  : _db = db,
        _vault = vault,
        _gateway = gateway,
        _stagingRoot = stagingRoot,
        _session = session,
        _random = random ?? Random.secure(),
        _injectedSleep = sleep,
        _clock = clockFactory ?? _defaultClockFactory(),
        _canRunWorker = canRunWorker,
        _waitReason = waitReason,
        _bundleThresholdBytes = bundleThresholdBytes,
        _bundleMaxBytes = bundleMaxBytes,
        _bundleIdleDelay = bundleIdleDelay,
        _maxConcurrentJobs = maxConcurrentJobs,
        _partConcurrency = partConcurrency,
        _snapshotFlushDelay = snapshotFlushDelay,
        _uriStage = uriStage,
        _uriCancel = uriCancel,
        _uriRelease = uriRelease {
    if (bundleThresholdBytes != null && bundleThresholdBytes < 0) {
      throw ArgumentError.value(
        bundleThresholdBytes,
        'bundleThresholdBytes',
        'must not be negative',
      );
    }
    if (bundleMaxBytes <= 0) {
      throw ArgumentError.value(
        bundleMaxBytes,
        'bundleMaxBytes',
        'must be positive',
      );
    }
    if (maxConcurrentJobs <= 0) {
      throw ArgumentError.value(maxConcurrentJobs, 'maxConcurrentJobs');
    }
    if (partConcurrency <= 0) {
      throw ArgumentError.value(partConcurrency, 'partConcurrency');
    }
    if (snapshotFlushDelay < Duration.zero) {
      throw ArgumentError.value(snapshotFlushDelay, 'snapshotFlushDelay');
    }
  }

  final OrbitDatabase _db;
  final VaultService _vault;
  final TelegramGateway _gateway;
  final Directory _stagingRoot;
  final VaultSession _session;
  final Random _random;
  final Future<void> Function(Duration)? _injectedSleep;
  final HybridClock Function() _clock;
  final Future<bool> Function()? _canRunWorker;
  final String? Function()? _waitReason;
  final int? _bundleThresholdBytes;
  final int _bundleMaxBytes;
  final Duration _bundleIdleDelay;
  final int _maxConcurrentJobs;
  final int _partConcurrency;
  final UriStageCallback? _uriStage;
  final UriCancelCallback? _uriCancel;
  final UriReleaseCallback? _uriRelease;

  final Map<String?, List<_PendingBundleMember>> _pendingBundles = {};
  final Map<String?, Timer> _bundleIdleTimers = {};
  final Set<String> _bundledJobIds = {};
  final Set<String> _bundleInFlight = {};
  final Set<String> _cancelledBundleJobIds = {};
  Future<void> _bundleChain = Future<void>.value();

  final List<_PendingSleep> _sleepTimers = [];
  static const Duration snapshotFlushDelay = Duration(seconds: 2);
  static const Duration _maxSnapshotFlushBackoff = Duration(seconds: 60);
  final Duration _snapshotFlushDelay;
  Timer? _snapshotFlushTimer;
  bool _snapshotFlushPending = false;
  int _snapshotFlushRetries = 0;
  Future<void>? _snapshotFlushInFlight;
  Future<void>? _serial;
  Future<void>? _startFuture;
  Future<void>? _disposeFuture;
  Future<void>? _pumpFuture;
  bool _disposed = false;
  bool _frozen = false;
  bool _pumpRunning = false;
  bool _kickRequested = false;
  final Map<String, _RunningJob> _runningJobs = {};
  final Set<Future<void>> _workerFutures = {};
  final Map<String, Future<void>> _stagingTasks = {};
  final Set<String> _stagingCancelled = {};
  final Set<String> _freezePausedJobIds = {};
  int _lastCreatedAt = 0;

  late final _FloodWaitGateway _floodGateway = _FloodWaitGateway(
    _gateway,
    _sleep,
    maxConsecutiveFloodWaits,
    isFrozen: () => _frozen,
  );

  /// Jobs ordered by createdAt then id.
  Stream<List<JobRow>> watchJobs() => _db.watchJobs();

  Future<List<JobRow>> jobsNow() => _db.jobsNow();

  /// Stops claiming or sending new work and waits for active jobs and bundle
  /// flushes to settle, so a migration can snapshot without concurrent writes.
  Future<void> freezeForMigration() async {
    if (_disposed || _frozen) return;
    _frozen = true;
    _cancelSnapshotFlushTimer();
    _cancelSleepTimers();
    final pump = _pumpFuture;
    if (pump != null) {
      try {
        await pump;
      } on Object {
        // Worker failures surface on the worker futures below.
      }
    }
    while (_workerFutures.isNotEmpty) {
      final pending = [..._workerFutures];
      await Future.wait(
        pending.map(
          (future) => future.then<void>(
            (_) {},
            onError: (Object _, StackTrace __) {},
          ),
        ),
      );
    }
    while (_stagingTasks.isNotEmpty) {
      final pending = [..._stagingTasks.values];
      await Future.wait(
        pending.map(
          (future) => future.then<void>(
            (_) {},
            onError: (Object _, StackTrace __) {},
          ),
        ),
      );
    }
    while (true) {
      final chain = _bundleChain;
      await chain;
      if (identical(chain, _bundleChain)) break;
    }
    await _flushPendingSnapshotNow();
  }

  /// Resumes queued work and any jobs paused by [freezeForMigration].
  void thaw() {
    if (!_frozen) return;
    _frozen = false;
    final paused = [..._freezePausedJobIds];
    _freezePausedJobIds.clear();
    if (_disposed) return;
    if (paused.isNotEmpty) unawaited(_resumeAfterFreeze(paused));
    for (final parentId in _pendingBundles.keys.toList()) {
      _queueClaimedFlush(parentId);
    }
    if (_snapshotFlushPending) _scheduleSnapshotFlush();
    _kick();
  }

  Future<void> _resumeAfterFreeze(List<String> jobIds) async {
    for (final jobId in jobIds) {
      try {
        await resume(jobId);
      } on Object {
        // The job may have been cancelled or removed while frozen.
      }
    }
  }

  /// Loads persisted jobs, resets crash-left active jobs to queued, and
  /// starts the processing loop.
  Future<void> start() {
    if (_disposed) {
      return Future<void>.error(StateError('TransferQueue is disposed'));
    }
    final existing = _startFuture;
    if (existing != null) return existing;
    final future = _synchronized(_start).then((_) {
      if (!_disposed) _kick();
    });
    _startFuture = future;
    return future;
  }

  Future<void> _start() async {
    final rows = await _db.jobsNow();
    final stagedIds = <String>{};
    final resumable = <({String jobId, File source, UploadJob payload})>[];
    final resumableUri = <({String jobId, String uri, UploadJob payload})>[];
    var maxCreated = _lastCreatedAt;
    for (final row in rows) {
      if (row.createdAt > maxCreated) maxCreated = row.createdAt;
      final payload = _tryDecodePayload(row.payload);
      if (payload != null && payload.staging) {
        // A move or native copy that finished just before a crash leaves a
        // complete pending file. 0.33 may also have finished encrypting into
        // <jobId>.enc before updating the row.
        final pending = _pendingFile(row.id);
        final encrypted = _encryptedFile(row.id);
        final hasPending =
            await pending.exists() && await pending.length() == payload.size;
        final hasEncrypted = await encrypted.exists() &&
            await encrypted.length() == payload.bytesTotal;
        if (hasPending || hasEncrypted) {
          await _deleteFileQuietly(File('${pending.path}.tmp'));
          await _releaseUri(payload.sourceUri);
          final ready = payload.copyWith(
            staging: false,
            sourcePath: null,
            sourceUri: null,
            bytesDone: 0,
            partsDone: 0,
          );
          await _db.updateJob(
            row.copyWith(
              state: JobState.queued.index,
              payload: jsonEncode(ready.toJson()),
              updatedAt: _nowMillis(),
            ),
          );
          stagedIds.add(row.id);
          continue;
        }
        // Otherwise resume from a still-present local source or URI.
        final sourcePath = payload.sourcePath;
        if (sourcePath != null) {
          final source = File(sourcePath);
          if (await source.exists() && await source.length() == payload.size) {
            stagedIds.add(row.id);
            resumable.add((jobId: row.id, source: source, payload: payload));
            continue;
          }
        }
        final sourceUri = payload.sourceUri;
        if (sourceUri != null && _uriStage != null) {
          stagedIds.add(row.id);
          resumableUri.add(
            (jobId: row.id, uri: sourceUri, payload: payload),
          );
          continue;
        }
        await _releaseUri(sourceUri);
        if (payload.localNodeCommitted) {
          try {
            await _vault.removeLocalStagedNode(payload.nodeId);
          } on Object {
            // Best effort cleanup of a 0.33 pending node.
          }
        }
        await _db.deleteJob(row.id);
        await _deleteStagingFiles(row.id);
        continue;
      }
      if (row.state != JobState.complete.index &&
          row.state != JobState.cancelled.index) {
        stagedIds.add(row.id);
      }
      if (row.state == JobState.active.index) {
        // Crash recovery returns active rows to the queue.
        final reset = row.copyWith(
          state: JobState.queued.index,
          updatedAt: _nowMillis(),
        );
        await _db.updateJob(reset);
      }
    }
    _lastCreatedAt = maxCreated;
    await _cleanStaging(stagedIds);
    for (final item in resumable) {
      _launchStagingTask(item.jobId, item.source, item.payload);
    }
    for (final item in resumableUri) {
      _launchUriStagingTask(item.jobId, item.uri, item.payload);
    }
    var pendingSnapshot = false;
    try {
      pendingSnapshot = await _vault.hasPendingSnapshot();
    } on Object {
      // Best effort recovery check; a later upload or flush retries.
    }
    if (pendingSnapshot) {
      _snapshotFlushPending = true;
      _scheduleSnapshotFlush();
    }
  }

  Future<void> _cleanStaging(Set<String> stagedIds) async {
    if (!await _stagingRoot.exists()) return;
    await for (final entity in _stagingRoot.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (name.endsWith('.tmp')) {
        await _deleteFileQuietly(entity);
        continue;
      }
      if (!name.endsWith('.pending') && !name.endsWith('.enc')) continue;
      final suffix = name.endsWith('.pending') ? '.pending' : '.enc';
      final id = name.substring(0, name.length - suffix.length);
      if (!stagedIds.contains(id)) await _deleteFileQuietly(entity);
    }
  }

  /// Stages [source] into private storage, persists a queued job, and
  /// returns its id. With [stageInBackground] the job row appears at once and
  /// the copy and upload continue without blocking the caller.
  Future<String> enqueueUpload({
    String? parentId,
    required String name,
    required File source,
    int blockSize = importBlockSize,
    int partBlockCount = importPartBlockCount,
    bool stageInBackground = false,
    bool moveSource = false,
  }) async {
    try {
      return await _enqueueUpload(
        parentId: parentId,
        name: name,
        source: source,
        blockSize: blockSize,
        partBlockCount: partBlockCount,
        stageInBackground: stageInBackground,
        moveSource: moveSource,
      );
    } on Object {
      // moveSource marks an Orbit-owned cache copy, so a failed enqueue
      // removes it instead of leaving another plaintext file behind.
      if (moveSource) await _deleteFileQuietly(source);
      rethrow;
    }
  }

  Future<String> _enqueueUpload({
    String? parentId,
    required String name,
    required File source,
    required int blockSize,
    required int partBlockCount,
    required bool stageInBackground,
    required bool moveSource,
  }) async {
    _ensureUsable();
    final fileName = name.trim();
    if (fileName.isEmpty) {
      throw const VaultServiceException('Enter a name.');
    }
    if (blockSize <= 0) {
      throw ArgumentError.value(blockSize, 'blockSize');
    }
    if (partBlockCount <= 0) {
      throw ArgumentError.value(partBlockCount, 'partBlockCount');
    }
    if (!await source.exists()) {
      throw const VaultServiceException('That file no longer exists.');
    }
    final size = await source.length();
    if (size > maxUploadBytes) {
      throw const VaultServiceException(
        'That file is larger than the '
        '${maxUploadBytes ~/ (1024 * 1024 * 1024)} GiB limit.',
      );
    }
    final totalBlocks = totalBlocksFor(size, blockSize);
    final partCount = (totalBlocks + partBlockCount - 1) ~/ partBlockCount;
    if (partCount > maxUploadParts) {
      throw const VaultServiceException(
        'That file needs more than $maxUploadParts parts. Use a larger block size.',
      );
    }
    final jobId = _randomHex(16);
    final uploadId = _randomHex(16);
    final nodeId = _randomHex(16);
    final fileKey = Uint8List.fromList(
      [for (var i = 0; i < 32; i++) _random.nextInt(256)],
    );
    final wrappedFileKey =
        base64Encode(wrapFileKey(_session.filewrapKey, fileKey));
    await start();
    // A picker or share source already lives in Orbit's private cache. Move it
    // straight into staging when possible, saving a full read and write.
    var moved = false;
    if (moveSource) {
      try {
        final target = _pendingFile(jobId);
        await target.parent.create(recursive: true);
        await source.rename(target.path);
        moved = await target.exists();
      } on FileSystemException {
        moved = false;
      }
    }
    final payload = UploadJob(
      id: jobId,
      nodeId: nodeId,
      uploadId: uploadId,
      parentId: parentId,
      name: fileName,
      size: size,
      blockSize: blockSize,
      partBlockCount: partBlockCount,
      totalBlocks: totalBlocks,
      wrappedFileKey: wrappedFileKey,
      staging: !moved,
      sourcePath: moved ? null : source.path,
    );
    try {
      await _insertQueuedJob(jobId, payload);
    } catch (_) {
      if (moved) {
        try {
          await _pendingFile(jobId).rename(source.path);
        } on Object {
          await _deleteStagingFiles(jobId);
        }
      }
      rethrow;
    }
    if (moved) {
      await _promoteStagedJob(jobId, payload);
      return jobId;
    }
    if (stageInBackground) {
      _launchStagingTask(
        jobId,
        source,
        payload,
        deleteSource: moveSource,
      );
      return jobId;
    }
    final staged = _stageQueuedJob(
      jobId: jobId,
      source: source,
      payload: payload,
    );
    try {
      await staged;
      if (moveSource) await _deleteFileQuietly(source);
      return jobId;
    } catch (_) {
      await _synchronized(() async {
        final rows = await _db.jobsNow();
        if (_findJob(rows, jobId) != null) await _db.deleteJob(jobId);
      });
      _stagingCancelled.remove(jobId);
      await _deleteStagingFiles(jobId);
      rethrow;
    }
  }

  /// Queues one Android content URI from the native document picker. The job
  /// row and progress appear at once while the native bridge copies directly
  /// into staging with a 1 MiB buffer and computes the dedup hash in the same
  /// pass, so upload can start with no pre-hash wait.
  Future<String> enqueuePickedUri({
    String? parentId,
    required String name,
    required String uri,
    required int size,
    bool stageInBackground = true,
  }) async {
    try {
      return await _enqueuePickedUri(
        parentId: parentId,
        name: name,
        uri: uri,
        size: size,
        stageInBackground: stageInBackground,
      );
    } on Object {
      await _releaseUri(uri);
      rethrow;
    }
  }

  Future<String> _enqueuePickedUri({
    String? parentId,
    required String name,
    required String uri,
    required int size,
    required bool stageInBackground,
  }) async {
    _ensureUsable();
    final fileName = name.trim();
    if (fileName.isEmpty) {
      throw const VaultServiceException('Enter a name.');
    }
    if (uri.isEmpty) {
      throw const VaultServiceException('That file could not be opened.');
    }
    if (size < 0) {
      throw const VaultServiceException('That file size could not be read.');
    }
    if (size > maxUploadBytes) {
      throw const VaultServiceException(
        'That file is larger than the '
        '${maxUploadBytes ~/ (1024 * 1024 * 1024)} GiB limit.',
      );
    }
    const blockSize = importBlockSize;
    const partBlockCount = importPartBlockCount;
    final totalBlocks = totalBlocksFor(size, blockSize);
    final partCount = (totalBlocks + partBlockCount - 1) ~/ partBlockCount;
    if (partCount > maxUploadParts) {
      throw const VaultServiceException(
        'That file needs more than $maxUploadParts parts. Use a larger block size.',
      );
    }
    final jobId = _randomHex(16);
    final uploadId = _randomHex(16);
    final nodeId = _randomHex(16);
    final fileKey = Uint8List.fromList(
      [for (var i = 0; i < 32; i++) _random.nextInt(256)],
    );
    final wrappedFileKey =
        base64Encode(wrapFileKey(_session.filewrapKey, fileKey));
    final payload = UploadJob(
      id: jobId,
      nodeId: nodeId,
      uploadId: uploadId,
      parentId: parentId,
      name: fileName,
      size: size,
      blockSize: blockSize,
      partBlockCount: partBlockCount,
      totalBlocks: totalBlocks,
      wrappedFileKey: wrappedFileKey,
      staging: true,
      sourceUri: uri,
    );
    await start();
    await _insertQueuedJob(jobId, payload);
    if (stageInBackground) {
      _launchUriStagingTask(jobId, uri, payload);
      return jobId;
    }
    final staged = _stageUriJob(jobId, uri, payload);
    try {
      await staged;
      return jobId;
    } catch (_) {
      await _synchronized(() async {
        final rows = await _db.jobsNow();
        if (_findJob(rows, jobId) != null) await _db.deleteJob(jobId);
      });
      _stagingCancelled.remove(jobId);
      await _deleteStagingFiles(jobId);
      rethrow;
    }
  }

  void _launchStagingTask(
    String jobId,
    File source,
    UploadJob payload, {
    bool deleteSource = false,
  }) {
    late final Future<void> tracked;
    tracked = _stageQueuedJob(
      jobId: jobId,
      source: source,
      payload: payload,
    ).catchError((Object error, StackTrace stack) async {
      await _markStagingFailed(jobId, error);
    }).whenComplete(() async {
      if (identical(_stagingTasks[jobId], tracked)) {
        _stagingTasks.remove(jobId);
      }
      _stagingCancelled.remove(jobId);
      if (deleteSource) await _deleteFileQuietly(source);
    });
    _stagingTasks[jobId] = tracked;
  }

  Future<void> _insertQueuedJob(String jobId, UploadJob payload) {
    return _synchronized(() async {
      final createdAt = _nextCreatedAt();
      await _db.saveJob(
        JobRow(
          id: jobId,
          kind: uploadJobKind,
          state: JobState.queued.index,
          payload: jsonEncode(payload.toJson()),
          attempts: 0,
          nextRunAt: 0,
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );
    });
  }

  Future<void> _stageQueuedJob({
    required String jobId,
    required File source,
    required UploadJob payload,
  }) async {
    final target = _pendingFile(jobId);
    final temp = File('${target.path}.tmp');
    await target.parent.create(recursive: true);
    final input = await source.open();
    RandomAccessFile? output;
    final hmac = startNativeHmacSha256(_session.dedupKey);
    String? stagedHash;
    var copied = 0;
    var lastPersist = DateTime.now();
    try {
      final writer = await temp.open(mode: FileMode.write);
      output = writer;
      final buffer = Uint8List(_copyChunkBytes);
      while (true) {
        if (_disposed || _stagingCancelled.contains(jobId)) {
          await writer.close();
          output = null;
          await _deleteFileQuietly(temp);
          return;
        }
        final read = await input.readInto(buffer);
        if (read == 0) break;
        await writer.writeFrom(buffer, 0, read);
        // Fuse the dedup hash into the copy so uploads can start sending parts
        // immediately instead of hashing the whole file in a second pass.
        hmac?.add(Uint8List.sublistView(buffer, 0, read));
        copied += read;
        final now = DateTime.now();
        if (now.difference(lastPersist).inMilliseconds >= 100) {
          lastPersist = now;
          await _persistStagingProgress(jobId, payload, copied);
        }
      }
      await writer.close();
      output = null;
      if (hmac != null) stagedHash = _hexFromBytes(hmac.finish());
      if (await temp.length() != payload.size) {
        throw const VaultServiceException(
          'That file changed while it was being added.',
        );
      }
      if (_disposed || _stagingCancelled.contains(jobId)) {
        await _deleteFileQuietly(temp);
        return;
      }
      await temp.rename(target.path);
    } on Object {
      final pendingOutput = output;
      if (pendingOutput != null) await pendingOutput.close();
      await _deleteFileQuietly(temp);
      rethrow;
    } finally {
      await input.close();
      if (stagedHash == null) hmac?.close();
    }
    final ready =
        stagedHash == null ? payload : payload.copyWith(dedupHash: stagedHash);
    await _promoteStagedJob(jobId, ready);
  }

  Future<void> _launchUriStagingTask(
    String jobId,
    String uri,
    UploadJob payload,
  ) {
    final staged = _stageUriJob(jobId, uri, payload);
    late final Future<void> tracked;
    tracked = staged.catchError((Object error, StackTrace stack) async {
      await _markStagingFailed(jobId, error);
    }).whenComplete(() {
      if (identical(_stagingTasks[jobId], tracked)) {
        _stagingTasks.remove(jobId);
      }
      _stagingCancelled.remove(jobId);
    });
    _stagingTasks[jobId] = tracked;
    return staged;
  }

  Future<void> _stageUriJob(
    String jobId,
    String uri,
    UploadJob payload,
  ) async {
    final stage = _uriStage;
    if (stage == null) {
      throw StateError('Native document staging is unavailable.');
    }
    final target = _pendingFile(jobId);
    final temp = File('${target.path}.tmp');
    await target.parent.create(recursive: true);
    final pendingWrites = <Future<void>>[];
    var lastPersist = DateTime.fromMillisecondsSinceEpoch(0);
    var lastCopied = 0;
    final String hash;
    try {
      hash = await stage(
        jobId: jobId,
        uri: uri,
        destinationPath: temp.path,
        hashKey: _session.dedupKey,
        onProgress: (copied) {
          lastCopied = copied;
          final now = DateTime.now();
          if (copied < payload.size &&
              now.difference(lastPersist).inMilliseconds < 250) {
            return;
          }
          lastPersist = now;
          final write = _persistStagingProgress(jobId, payload, copied);
          pendingWrites.add(write);
        },
      );
    } on Object {
      if (_disposed || _stagingCancelled.contains(jobId)) {
        await _deleteStagingFiles(jobId);
        return;
      }
      await _deleteStagingFiles(jobId);
      rethrow;
    }
    if (lastCopied > 0) {
      pendingWrites.add(_persistStagingProgress(jobId, payload, lastCopied));
    }
    if (pendingWrites.isNotEmpty) {
      await Future.wait(pendingWrites);
    }
    if (_disposed || _stagingCancelled.contains(jobId)) {
      await _deleteStagingFiles(jobId);
      return;
    }
    if (await temp.length() != payload.size) {
      await _deleteStagingFiles(jobId);
      throw const VaultServiceException(
        'That file changed while it was being added.',
      );
    }
    await temp.rename(target.path);
    await _promoteStagedJob(
      jobId,
      payload.copyWith(dedupHash: hash),
    );
  }

  Future<void> _promoteStagedJob(String jobId, UploadJob payload) async {
    await _releaseUri(payload.sourceUri);
    final ready = payload.copyWith(
      staging: false,
      sourcePath: null,
      sourceUri: null,
      bytesDone: 0,
      partsDone: 0,
    );
    var queued = false;
    await _synchronized(() async {
      final rows = await _db.jobsNow();
      final row = _findJob(rows, jobId);
      if (row == null) return;
      if (JobState.values[row.state] == JobState.cancelled) return;
      await _db.updateJob(
        row.copyWith(
          state: JobState.queued.index,
          payload: jsonEncode(ready.toJson()),
          updatedAt: _nowMillis(),
        ),
      );
      queued = true;
    });
    if (!queued) {
      await _deleteStaged(jobId);
      return;
    }
    if (_eligibleForBundle(
      payload.size,
      payload.blockSize,
      payload.partBlockCount,
    )) {
      _addToPendingBundle(
        _PendingBundleMember(
          jobId: jobId,
          parentId: payload.parentId,
          name: payload.name,
          size: payload.size,
        ),
      );
      return;
    }
    _kick();
  }

  Future<void> _persistStagingProgress(
    String jobId,
    UploadJob payload,
    int copied,
  ) async {
    if (_disposed || _stagingCancelled.contains(jobId)) return;
    final total = payload.bytesTotal;
    final scaled = payload.size <= 0
        ? 0
        : (copied * total / payload.size).round().clamp(0, total);
    final progress = payload.copyWith(bytesDone: scaled);
    await _synchronized(() async {
      final row = await _db.jobById(jobId);
      if (row == null || JobState.values[row.state] != JobState.queued) return;
      await _db.updateJob(
        row.copyWith(
          payload: jsonEncode(progress.toJson()),
          updatedAt: _nowMillis(),
        ),
      );
    });
  }

  Future<void> _markStagingFailed(String jobId, Object error) async {
    await _deleteStagingFiles(jobId);
    await _synchronized(() async {
      final rows = await _db.jobsNow();
      final row = _findJob(rows, jobId);
      if (row == null) return;
      final state = JobState.values[row.state];
      if (state == JobState.cancelled || state == JobState.complete) return;
      final payload = _tryDecodePayload(row.payload);
      if (payload == null) return;
      await _releaseUri(payload.sourceUri);
      final failed = payload.copyWith(
        staging: false,
        sourcePath: null,
        sourceUri: null,
        bytesDone: 0,
        partsDone: 0,
        error: _shortError(error),
      );
      await _db.updateJob(
        row.copyWith(
          state: JobState.failed.index,
          payload: jsonEncode(failed.toJson()),
          attempts: row.attempts + 1,
          updatedAt: _nowMillis(),
        ),
      );
    });
  }

  bool _eligibleForBundle(int size, int blockSize, int partBlockCount) {
    final threshold = _bundleThresholdBytes;
    return threshold != null &&
        size <= threshold &&
        size <= _bundleMaxBytes &&
        blockSize == importBlockSize &&
        partBlockCount == importPartBlockCount;
  }

  /// Stages [member] in its parent pending bundle. A member that would
  /// push the pending bundle past the cap flushes the current bundle
  /// first, so a new bundle starts with that member. Claiming happens
  /// here, synchronously, so the split never depends on flush timing.
  void _addToPendingBundle(_PendingBundleMember member) {
    final key = member.parentId;
    var pending = _pendingBundles[key];
    if (pending != null &&
        pending.isNotEmpty &&
        _pendingBundleBytes(pending) + member.size > _bundleMaxBytes) {
      _queueClaimedFlush(key);
      pending = null;
    }
    pending ??= _pendingBundles.putIfAbsent(
      key,
      () => <_PendingBundleMember>[],
    );
    pending.add(member);
    _bundledJobIds.add(member.jobId);
    _scheduleBundleIdleFlush(key);
    if (_pendingBundleBytes(pending) >= _bundleMaxBytes) {
      _queueClaimedFlush(key);
    }
  }

  int _pendingBundleBytes(List<_PendingBundleMember> members) {
    var total = 0;
    for (final member in members) {
      total += member.size;
    }
    return total;
  }

  void _scheduleBundleIdleFlush(String? parentId) {
    _bundleIdleTimers.remove(parentId)?.cancel();
    _bundleIdleTimers[parentId] = Timer(_bundleIdleDelay, () {
      _bundleIdleTimers.remove(parentId);
      _queueClaimedFlush(parentId);
    });
  }

  List<_PendingBundleMember> _claimPendingBundle(String? parentId) {
    _bundleIdleTimers.remove(parentId)?.cancel();
    return _pendingBundles.remove(parentId) ?? const <_PendingBundleMember>[];
  }

  void _queueClaimedFlush(String? parentId) {
    if (_frozen) return;
    final claimed = _claimPendingBundle(parentId);
    if (claimed.isEmpty) return;
    _chainBundleFlush(claimed);
  }

  void _chainBundleFlush(List<_PendingBundleMember> claimed) {
    // A failed flush marks its jobs failed inside _flushClaimedBundle. The
    // chain swallows anything past that so later flushes still run.
    _bundleChain = _bundleChain
        .then((_) => _flushClaimedBundle(claimed))
        .onError((Object _, StackTrace __) {});
  }

  /// Uploads every pending bundle now and waits for those uploads. Bundles
  /// already claimed by an earlier trigger finish first.
  Future<void> flushBundles() async {
    _ensureUsable();
    for (final key in _pendingBundles.keys.toList()) {
      _queueClaimedFlush(key);
    }
    await _bundleChain;
  }

  /// Removes [jobId] from its pending bundle. Returns false when the job
  /// is not pending, either because it already claimed for a flush or was
  /// never bundled.
  bool _removePendingMember(String jobId) {
    for (final entry in _pendingBundles.entries) {
      final index = entry.value.indexWhere((member) => member.jobId == jobId);
      if (index < 0) continue;
      entry.value.removeAt(index);
      _bundledJobIds.remove(jobId);
      if (entry.value.isEmpty) {
        _pendingBundles.remove(entry.key);
        _bundleIdleTimers.remove(entry.key)?.cancel();
      }
      return true;
    }
    return false;
  }

  Future<void> _flushClaimedBundle(
    List<_PendingBundleMember> members,
  ) async {
    final jobIds = [for (final member in members) member.jobId];
    _bundleInFlight.addAll(jobIds);
    var deferred = false;
    try {
      if (!await _waitWhileBundleGateOpen()) {
        deferred = true;
      } else {
        final inputs = <({String? parentId, String name, List<int> bytes})>[];
        final inputJobIds = <String>[];
        for (final member in members) {
          // A cancel during this flush drops the member before it is read.
          // A member already read is still uploaded but never completed.
          if (_cancelledBundleJobIds.contains(member.jobId)) continue;
          final bytes = await _pendingFile(member.jobId).readAsBytes();
          if (bytes.length != member.size) {
            throw StateError(
              'staged file for bundle member ${member.jobId} changed size',
            );
          }
          inputs.add(
            (parentId: member.parentId, name: member.name, bytes: bytes),
          );
          inputJobIds.add(member.jobId);
        }
        if (_frozen) {
          deferred = true;
        } else {
          final activeInputs =
              <({String? parentId, String name, List<int> bytes})>[];
          for (var i = 0; i < inputJobIds.length; i++) {
            if (_cancelledBundleJobIds.contains(inputJobIds[i])) continue;
            activeInputs.add(inputs[i]);
          }
          if (activeInputs.isNotEmpty) {
            await _vault.importFilesBundled(
              activeInputs,
              gateway: _floodGateway,
            );
            _snapshotFlushPending = false;
            _snapshotFlushRetries = 0;
            _cancelSnapshotFlushTimer();
          }
          await _synchronized(() async {
            final rows = await _db.jobsNow();
            for (final member in members) {
              await _completeBundledJob(rows, member.jobId);
            }
          });
          for (final member in members) {
            await _deleteStaged(member.jobId);
          }
          await _pruneCompleteJobs();
        }
      }
    } on Object catch (error) {
      await _synchronized(() async {
        final rows = await _db.jobsNow();
        for (final member in members) {
          await _failBundledJob(rows, member.jobId, error);
        }
      });
    } finally {
      final cancelled = Set<String>.of(_cancelledBundleJobIds);
      _bundleInFlight.removeAll(jobIds);
      _bundledJobIds.removeAll(jobIds);
      _cancelledBundleJobIds.removeAll(jobIds);
      if (deferred) _restoreDeferredBundle(members, cancelled);
    }
  }

  void _restoreDeferredBundle(
    List<_PendingBundleMember> members,
    Set<String> cancelled,
  ) {
    for (final member in members) {
      if (cancelled.contains(member.jobId)) continue;
      _pendingBundles
          .putIfAbsent(member.parentId, () => <_PendingBundleMember>[])
          .add(member);
      _bundledJobIds.add(member.jobId);
    }
  }

  Future<void> _completeBundledJob(
    List<JobRow> rows,
    String jobId,
  ) async {
    final row = _findJob(rows, jobId);
    if (row == null) return;
    if (JobState.values[row.state] == JobState.cancelled ||
        JobState.values[row.state] == JobState.complete) {
      return;
    }
    final payload = _decodePayload(row.payload);
    final completed = payload.copyWith(
      partsDone: payload.partCount,
      bytesDone: payload.bytesTotal,
      error: null,
    );
    await _db.updateJob(
      row.copyWith(
        state: JobState.complete.index,
        payload: jsonEncode(completed.toJson()),
        updatedAt: _nowMillis(),
      ),
    );
  }

  Future<void> _failBundledJob(
    List<JobRow> rows,
    String jobId,
    Object error,
  ) async {
    final row = _findJob(rows, jobId);
    if (row == null) return;
    final state = JobState.values[row.state];
    if (state == JobState.cancelled || state == JobState.complete) return;
    UploadJob payload;
    try {
      payload = _decodePayload(row.payload);
    } on Object {
      return;
    }
    final failed = payload.copyWith(error: _shortError(error));
    await _db.updateJob(
      row.copyWith(
        state: JobState.failed.index,
        payload: jsonEncode(failed.toJson()),
        attempts: row.attempts + 1,
        updatedAt: _nowMillis(),
      ),
    );
  }

  /// The backup gate for a bundle flush. Unlike a single job the gate is
  /// checked once here instead of before every part, and no wait reason is
  /// persisted on the member jobs.
  Future<bool> _waitWhileBundleGateOpen() async {
    while (!_disposed) {
      if (_frozen) return false;
      final canRun = _canRunWorker;
      if (canRun == null) return true;
      bool allowed;
      try {
        allowed = await canRun();
      } on Object {
        allowed = false;
      }
      if (_frozen) return false;
      if (allowed) return true;
      final slept = await _sleep(backupGatePollInterval);
      if (!slept) {
        if (_frozen) return false;
        throw const TransferCancelled();
      }
    }
    throw const TransferCancelled();
  }

  /// Marks an active job paused and waits briefly for it to stop. When a part
  /// send is blocked, the paused state is persisted after [transferStopGrace]
  /// so the UI never waits for the network.
  Future<void> pause(String jobId) async {
    _ensureUsable();
    final active = _runningJobs[jobId];
    if (active != null) {
      active.pauseRequested = true;
      if (await _waitForStop(active.stopped.future)) return;
      await _forcePause(active);
      return;
    }
    await _synchronized(() async {
      final row = _findJob(await _db.jobsNow(), jobId);
      if (row == null) throw StateError('Unknown job $jobId');
      if (row.state == JobState.paused.index) return;
      throw StateError('Only an active job can be paused.');
    });
  }

  /// Requeues a paused job at the front of the queue.
  Future<void> resume(String jobId) async {
    _ensureUsable();
    final active = _runningJobs[jobId];
    if (active != null && active.pauseRequested) {
      // A paused part may still be in flight. Wait for it before reusing the
      // upload so the same part number is never sent twice.
      await active.stopped.future;
    }
    await _synchronized(() async {
      final rows = await _db.jobsNow();
      final row = _findJob(rows, jobId);
      if (row == null) throw StateError('Unknown job $jobId');
      if (row.state != JobState.paused.index) {
        throw StateError('Only a paused job can be resumed.');
      }
      final payload = _decodePayload(row.payload)
          .copyWith(priority: _nextPriority(rows), waitReason: null);
      // Resume requeues the job with the highest priority.
      final queued = row.copyWith(
        state: JobState.queued.index,
        payload: jsonEncode(payload.toJson()),
        updatedAt: _nowMillis(),
      );
      await _db.updateJob(queued);
    });
    _kick();
  }

  /// Requeues a failed job so its existing gateway parts are reused.
  Future<void> retry(String jobId) async {
    _ensureUsable();
    await _synchronized(() async {
      final rows = await _db.jobsNow();
      final row = _findJob(rows, jobId);
      if (row == null) throw StateError('Unknown job $jobId');
      if (row.state != JobState.failed.index) {
        throw StateError('Only a failed job can be retried.');
      }
      final payload = _decodePayload(row.payload).copyWith(error: null);
      final queued = row.copyWith(
        state: JobState.queued.index,
        payload: jsonEncode(payload.toJson()),
        updatedAt: _nowMillis(),
      );
      await _db.updateJob(queued);
    });
    _kick();
  }

  /// Cancels a job, deletes its staged file, and acknowledges without waiting
  /// for a blocked part send. A job in a bundle flush finishes that flush, but
  /// its member is never completed and it stops being read immediately.
  Future<void> cancel(String jobId) async {
    _ensureUsable();
    if (_stagingTasks.containsKey(jobId)) {
      _stagingCancelled.add(jobId);
      final cancelUri = _uriCancel;
      if (cancelUri != null) unawaited(cancelUri(jobId));
      await _deleteStagingFiles(jobId);
    }
    _removePendingMember(jobId);
    final active = _runningJobs[jobId];
    if (active != null) {
      active.cancelRequested = true;
      if (await _waitForStop(active.stopped.future)) return;
      await _forceCancel(active);
      return;
    }
    if (_bundleInFlight.contains(jobId)) {
      _cancelledBundleJobIds.add(jobId);
      await _synchronized(() => _markBundleMemberCancelled(jobId));
      await _deleteStaged(jobId);
      return;
    }
    await _synchronized(() async {
      final rows = await _db.jobsNow();
      final row = _findJob(rows, jobId);
      if (row == null) throw StateError('Unknown job $jobId');
      final state = JobState.values[row.state];
      if (state == JobState.cancelled) return;
      if (state == JobState.complete) {
        throw StateError('A completed job cannot be cancelled.');
      }
      final payload = _tryDecodePayload(row.payload);
      await _releaseUri(payload?.sourceUri);
      await _db.updateJob(
        row.copyWith(
          state: JobState.cancelled.index,
          updatedAt: _nowMillis(),
        ),
      );
      await _deleteStaged(jobId);
      if (payload != null) await _removeLocalNodeIfStaged(payload);
    });
  }

  Future<void> _removeLocalNodeIfStaged(UploadJob payload) async {
    if (!payload.localNodeCommitted) return;
    try {
      await _vault.removeLocalStagedNode(payload.nodeId);
    } on Object {
      // Best effort cleanup of a 0.33 pending node.
    }
  }

  Future<void> _markBundleMemberCancelled(String jobId) async {
    final row = _findJob(await _db.jobsNow(), jobId);
    if (row == null) return;
    final state = JobState.values[row.state];
    if (state == JobState.cancelled || state == JobState.complete) return;
    await _db.updateJob(
      row.copyWith(
        state: JobState.cancelled.index,
        updatedAt: _nowMillis(),
      ),
    );
  }

  Future<bool> _waitForStop(Future<void> stopped) async {
    final result = Completer<bool>();
    final timer = Timer(transferStopGrace, () {
      if (!result.isCompleted) result.complete(false);
    });
    final settled = stopped.then((_) {
      if (result.isCompleted) return;
      timer.cancel();
      result.complete(true);
    });
    final stoppedInTime = await result.future;
    unawaited(settled);
    return stoppedInTime;
  }

  bool _isActive(_RunningJob running) =>
      identical(_runningJobs[running.payload.id], running);

  Future<void> _forcePause(_RunningJob running) async {
    if (!_isActive(running) ||
        running.stopped.isCompleted ||
        running.cancelRequested) {
      return;
    }
    running.payload = running.payload.copyWith(waitReason: null);
    running.row = running.row.copyWith(
      state: JobState.paused.index,
      payload: jsonEncode(running.payload.toJson()),
      updatedAt: _nowMillis(),
    );
    await _synchronized(() async {
      if (!_isActive(running) ||
          running.cancelRequested ||
          running.stopped.isCompleted) {
        return;
      }
      await _db.updateJob(running.row);
    });
  }

  Future<void> _forceCancel(_RunningJob running) async {
    if (!_isActive(running) || running.stopped.isCompleted) return;
    running.row = running.row.copyWith(
      state: JobState.cancelled.index,
      payload: jsonEncode(running.payload.toJson()),
      updatedAt: _nowMillis(),
    );
    await _deleteStaged(running.payload.id);
    await _removeLocalNodeIfStaged(running.payload);
    await _synchronized(() async {
      if (!_isActive(running) || running.stopped.isCompleted) return;
      await _db.updateJob(running.row);
    });
  }

  /// Moves a queued job ahead of the other queued jobs. A pending bundle
  /// member leaves its bundle and uploads on its own first.
  Future<void> prioritize(String jobId) async {
    _ensureUsable();
    await _synchronized(() async {
      _removePendingMember(jobId);
      final rows = await _db.jobsNow();
      final row = _findJob(rows, jobId);
      if (row == null) throw StateError('Unknown job $jobId');
      if (row.state != JobState.queued.index) {
        throw StateError('Only a queued job can be prioritized.');
      }
      final payload =
          _decodePayload(row.payload).copyWith(priority: _nextPriority(rows));
      await _db.updateJob(
        row.copyWith(
          payload: jsonEncode(payload.toJson()),
          updatedAt: _nowMillis(),
        ),
      );
    });
    _kick();
  }

  /// Stops the loop and pending waits. An active job stays active in the
  /// database so the next queue start recovers and resumes it.
  Future<void> dispose() {
    final existing = _disposeFuture;
    if (existing != null) return existing;
    final future = _disposeInternal();
    _disposeFuture = future;
    return future;
  }

  Future<void> _disposeInternal() async {
    if (!_disposed) {
      _disposed = true;
      for (final timer in _bundleIdleTimers.values) {
        timer.cancel();
      }
      _bundleIdleTimers.clear();
      _cancelSnapshotFlushTimer();
      _cancelSleepTimers();
    }
    final startFuture = _startFuture;
    if (startFuture != null) {
      await startFuture.catchError((_) {});
    }
    await _pumpFuture;
    final workers = [..._workerFutures];
    if (workers.isNotEmpty) {
      await Future.wait(workers.map((future) => future.catchError((_) {})));
    }
    _stagingCancelled.addAll(_stagingTasks.keys);
    final cancelUri = _uriCancel;
    if (cancelUri != null) {
      for (final jobId in _stagingTasks.keys) {
        unawaited(cancelUri(jobId));
      }
    }
    final staging = [..._stagingTasks.values];
    if (staging.isNotEmpty) {
      await Future.wait(staging.map((future) => future.catchError((_) {})));
    }
    if (_snapshotFlushPending) {
      await _flushPendingSnapshotNow();
    } else {
      final inflight = _snapshotFlushInFlight;
      if (inflight != null) await inflight;
    }
  }

  void _kick() {
    if (_disposed || _frozen) return;
    _kickRequested = true;
    if (_pumpRunning) return;
    _pumpRunning = true;
    _pumpFuture = _pumpLoop().whenComplete(() {
      _pumpRunning = false;
      if (_kickRequested && !_disposed) {
        _kickRequested = false;
        _kick();
      }
    });
  }

  Future<void> _pumpLoop() async {
    while (!_disposed) {
      _kickRequested = false;
      final claimed = await _synchronized(_claimNextJobs);
      if (claimed.isEmpty) {
        if (_snapshotFlushPending &&
            _snapshotFlushRetries == 0 &&
            _runningJobs.isEmpty &&
            _bundleInFlight.isEmpty &&
            _pendingBundles.isEmpty) {
          unawaited(_flushPendingSnapshotNow());
        }
        break;
      }
      for (final running in claimed) {
        final future = _processJob(running);
        _workerFutures.add(future);
        unawaited(future.whenComplete(() => _workerFutures.remove(future)));
      }
      if (claimed.length < _maxConcurrentJobs) continue;
    }
  }

  Future<List<_RunningJob>> _claimNextJobs() async {
    if (_disposed || _frozen) return const [];
    final slots = _maxConcurrentJobs - _runningJobs.length;
    if (slots <= 0) return const [];
    final rows = await _db.jobsNow();
    if (_disposed || _frozen) return const [];
    final candidates = <_QueuedCandidate>[];
    for (final row in rows) {
      if (row.state != JobState.queued.index) continue;
      UploadJob? payload;
      try {
        payload = _decodePayload(row.payload);
      } on Object {
        payload = null;
      }
      candidates.add(_QueuedCandidate(row, payload));
    }
    candidates.sort((a, b) {
      final byPriority = b.priority.compareTo(a.priority);
      if (byPriority != 0) return byPriority;
      final byCreated = a.row.createdAt.compareTo(b.row.createdAt);
      if (byCreated != 0) return byCreated;
      return a.row.id.compareTo(b.row.id);
    });
    final claimed = <_RunningJob>[];
    for (final candidate in candidates) {
      if (_disposed || _frozen) break;
      if (claimed.length >= slots) break;
      final payload = candidate.payload;
      if (payload == null) {
        await _db.updateJob(
          candidate.row.copyWith(
            state: JobState.failed.index,
            attempts: candidate.row.attempts + 1,
            updatedAt: _nowMillis(),
          ),
        );
        continue;
      }
      // Staging rows and pending bundle members never run alone.
      if (payload.staging || _bundledJobIds.contains(payload.id)) continue;
      final active = candidate.row.copyWith(
        state: JobState.active.index,
        updatedAt: _nowMillis(),
      );
      await _db.updateJob(active);
      final running = _RunningJob(row: active, payload: payload);
      _runningJobs[payload.id] = running;
      claimed.add(running);
    }
    return claimed;
  }

  Future<void> _processJob(_RunningJob running) async {
    final job = running.payload;
    try {
      await _waitWhileGateClosed(running);
      final wrapped = base64Decode(job.wrappedFileKey);
      final fileKey = unwrapFileKey(_session.filewrapKey, wrapped);
      final parity = _vault.beginParityCollection(
        versionId: 'version-${job.uploadId}',
        size: job.size,
        blockSize: job.blockSize,
        partBlockCount: job.partBlockCount,
      );
      var parityHandedOff = false;
      try {
        final encFile = _encryptedFile(job.id);
        final pendingFile = _pendingFile(job.id);
        final encComplete =
            await encFile.exists() && await encFile.length() == job.bytesTotal;
        final usePreEncrypted = !await pendingFile.exists() && encComplete;
        String? effectiveDedup = job.dedupHash;
        if (usePreEncrypted && effectiveDedup == null) {
          effectiveDedup = await _computeCipherDedupHash(encFile, job, fileKey);
          running.payload = running.payload.copyWith(dedupHash: effectiveDedup);
          await _synchronized(() async {
            if (!_isActive(running)) return;
            running.row = running.row.copyWith(
              payload: jsonEncode(running.payload.toJson()),
              updatedAt: _nowMillis(),
            );
            await _db.updateJob(running.row);
          });
        }
        final jobGateway = _ParityTapGateway(
          _BackupGateGateway(
            _floodGateway,
            () => _waitWhileGateClosed(running),
          ),
          parity,
        );
        final UploadResult result;
        try {
          result = usePreEncrypted
              ? await uploadPreEncryptedFile(
                  encryptedFile: encFile,
                  plainSize: job.size,
                  fileKey: fileKey,
                  wrappingKey: _session.filewrapKey,
                  dedupHash: effectiveDedup!,
                  blockSize: job.blockSize,
                  partBlockCount: job.partBlockCount,
                  uploadId: job.uploadId,
                  nodeId: job.nodeId,
                  partConcurrency: _partConcurrency,
                  skipPartLookup: false,
                  gateway: jobGateway,
                  clockFactory: _clock,
                  onProgress: (progress) =>
                      _scheduleProgress(running, progress),
                  shouldPause: () => running.pauseRequested || _frozen,
                  shouldCancel: () => running.cancelRequested || _disposed,
                )
              : await uploadFileStreaming(
                  file: pendingFile,
                  size: job.size,
                  fileKey: fileKey,
                  wrappingKey: _session.filewrapKey,
                  dedupSecret: _session.dedupKey,
                  blockSize: job.blockSize,
                  partBlockCount: job.partBlockCount,
                  uploadId: job.uploadId,
                  nodeId: job.nodeId,
                  dedupHash: job.dedupHash,
                  onDedupHash: (hash) => _persistDedupHash(running, hash),
                  partConcurrency: _partConcurrency,
                  skipPartLookupIfFresh: !job.uploadStarted,
                  gateway: jobGateway,
                  clockFactory: _clock,
                  onProgress: (progress) =>
                      _scheduleProgress(running, progress),
                  shouldPause: () => running.pauseRequested || _frozen,
                  shouldCancel: () => running.cancelRequested || _disposed,
                );
        } on Object {
          await parity?.discard();
          rethrow;
        }
        await _awaitProgress(running);
        _checkStop(running);
        parityHandedOff = true;
        final deferSnapshot = await _hasMoreUploadWork(job.id);
        await _vault.finalizeImport(
          parentId: job.parentId,
          name: job.name,
          version: result.version,
          parts: result.parts,
          clock: _clock(),
          checkStop: () => _checkStop(running),
          parity: parity,
          stagedPlaintext: await pendingFile.exists() ? pendingFile : null,
          deferSnapshot: deferSnapshot,
          expectExistingNode: job.localNodeCommitted,
        );
        if (deferSnapshot) {
          _snapshotFlushPending = true;
          _scheduleSnapshotFlush();
        } else {
          _snapshotFlushPending = false;
          _snapshotFlushRetries = 0;
          _cancelSnapshotFlushTimer();
        }
      } finally {
        if (!parityHandedOff) await parity?.discard();
      }
      running.payload = running.payload.copyWith(
        partsDone: job.partCount,
        bytesDone: job.bytesTotal,
        error: null,
      );
      await _deleteStaged(job.id);
      await _synchronized(() async {
        final completed = running.row.copyWith(
          state: JobState.complete.index,
          payload: jsonEncode(running.payload.toJson()),
          updatedAt: _nowMillis(),
        );
        running.row = completed;
        await _db.updateJob(completed);
      });
      await _pruneCompleteJobs();
    } on TransferPaused {
      final frozenPause = _frozen && !running.pauseRequested;
      await running.progressWrites;
      running.payload = running.payload.copyWith(waitReason: null);
      await _synchronized(() async {
        final paused = running.row.copyWith(
          state: JobState.paused.index,
          payload: jsonEncode(running.payload.toJson()),
          updatedAt: _nowMillis(),
        );
        running.row = paused;
        await _db.updateJob(paused);
      });
      if (frozenPause) _freezePausedJobIds.add(job.id);
    } on TransferCancelled {
      await running.progressWrites;
      if (!_disposed || running.cancelRequested) {
        await _deleteStaged(job.id);
        await _markCancelled(running);
      }
      // Otherwise leave the active row and staged file for the next queue.
    } on Object catch (error) {
      await running.progressWrites;
      if (running.cancelRequested) {
        await _deleteStaged(job.id);
        await _markCancelled(running);
      } else {
        await _markFailed(running, error);
      }
    } finally {
      if (_isActive(running)) _runningJobs.remove(running.payload.id);
      if (!running.stopped.isCompleted) running.stopped.complete();
      if (!_disposed) _kick();
    }
  }

  void _checkStop(_RunningJob running) {
    if (running.cancelRequested || _disposed) throw const TransferCancelled();
    if (running.pauseRequested) throw const TransferPaused();
  }

  Future<void> _waitWhileGateClosed(_RunningJob running) async {
    while (true) {
      if (running.cancelRequested || _disposed) {
        throw const TransferCancelled();
      }
      if (running.pauseRequested) throw const TransferPaused();
      if (_frozen) throw const TransferPaused();
      final canRun = _canRunWorker;
      if (canRun == null) return;
      bool allowed;
      try {
        allowed = await canRun();
      } on Object {
        allowed = false;
      }
      if (_frozen) throw const TransferPaused();
      if (allowed) {
        if (running.payload.waitReason != null ||
            running.row.state == JobState.queued.index) {
          await _persistGateState(running, JobState.active, null);
        }
        return;
      }
      final reason = _gateReason();
      if (running.payload.waitReason != reason ||
          running.row.state != JobState.queued.index) {
        await _persistGateState(running, JobState.queued, reason);
      }
      final slept = await _sleep(backupGatePollInterval);
      if (!slept) {
        if (_frozen) throw const TransferPaused();
        throw const TransferCancelled();
      }
    }
  }

  String _gateReason() {
    String? reason;
    try {
      reason = _waitReason?.call();
    } on Object {
      reason = null;
    }
    if (reason == null || reason.isEmpty) {
      return 'Waiting for backup conditions.';
    }
    return reason;
  }

  Future<void> _persistGateState(
    _RunningJob running,
    JobState state,
    String? waitReason,
  ) async {
    running.payload = running.payload.copyWith(waitReason: waitReason);
    await _synchronized(() async {
      final updated = running.row.copyWith(
        state: state.index,
        payload: jsonEncode(running.payload.toJson()),
        updatedAt: _nowMillis(),
      );
      running.row = updated;
      await _db.updateJob(updated);
    });
  }

  void _scheduleProgress(_RunningJob running, UploadProgress progress) {
    final partsDone = progress.partsDone > running.payload.partsDone
        ? progress.partsDone
        : running.payload.partsDone;
    final bytesDone = progress.bytesDone > running.payload.bytesDone
        ? progress.bytesDone
        : running.payload.bytesDone;
    running.payload = running.payload.copyWith(
      partsDone: partsDone,
      bytesDone: bytesDone,
    );
    _queueProgressWrite(running);
  }

  Future<void> _persistDedupHash(_RunningJob running, String hash) async {
    if (running.payload.dedupHash == hash) return;
    running.payload = running.payload.copyWith(dedupHash: hash);
    await _synchronized(() async {
      if (!_isActive(running)) return;
      final updated = running.row.copyWith(
        payload: jsonEncode(running.payload.toJson()),
        updatedAt: _nowMillis(),
      );
      running.row = updated;
      await _db.updateJob(updated);
    });
  }

  /// Coalesces progress bursts into one database write at a time. A slow
  /// phone writes the newest payload instead of replaying every part.
  void _queueProgressWrite(_RunningJob running) {
    if (running.cancelRequested) return;
    running.progressDirty = true;
    if (running.progressWriteQueued) return;
    running.progressWriteQueued = true;
    running.progressWrites = running.progressWrites.then((_) async {
      try {
        while (running.progressDirty && _isActive(running)) {
          running.progressDirty = false;
          final payload = running.payload;
          await _synchronized(() async {
            if (!_isActive(running)) return;
            final updated = running.row.copyWith(
              payload: jsonEncode(
                payload
                    .copyWith(waitReason: running.payload.waitReason)
                    .toJson(),
              ),
              updatedAt: _nowMillis(),
            );
            running.row = updated;
            await _db.updateJob(updated);
          });
        }
      } on Object catch (error) {
        running.progressDirty = false;
        running.progressError ??= error;
      } finally {
        running.progressWriteQueued = false;
      }
    });
  }

  Future<void> _awaitProgress(_RunningJob running) async {
    await running.progressWrites;
    final error = running.progressError;
    if (error != null) {
      running.progressError = null;
      throw error;
    }
  }

  Future<void> _markCancelled(_RunningJob running) async {
    await _releaseUri(running.payload.sourceUri);
    await _removeLocalNodeIfStaged(running.payload);
    await _synchronized(() async {
      final cancelled = running.row.copyWith(
        state: JobState.cancelled.index,
        payload: jsonEncode(running.payload.toJson()),
        updatedAt: _nowMillis(),
      );
      running.row = cancelled;
      await _db.updateJob(cancelled);
    });
  }

  Future<void> _markFailed(_RunningJob running, Object error) async {
    running.payload = running.payload.copyWith(error: _shortError(error));
    await _synchronized(() async {
      final failed = running.row.copyWith(
        state: JobState.failed.index,
        payload: jsonEncode(running.payload.toJson()),
        attempts: running.row.attempts + 1,
        updatedAt: _nowMillis(),
      );
      running.row = failed;
      await _db.updateJob(failed);
    });
  }

  Future<void> _pruneCompleteJobs() async {
    await _synchronized(() async {
      final rows = await _db.jobsNow();
      final complete =
          rows.where((row) => row.state == JobState.complete.index).toList()
            ..sort((a, b) {
              final byUpdated = b.updatedAt.compareTo(a.updatedAt);
              if (byUpdated != 0) return byUpdated;
              return b.id.compareTo(a.id);
            });
      for (final row in complete.skip(maxCompletedJobs)) {
        await _db.deleteJob(row.id);
      }
    });
  }

  File _pendingFile(String jobId) =>
      File(p.join(_stagingRoot.path, '$jobId.pending'));

  File _encryptedFile(String jobId) =>
      File(p.join(_stagingRoot.path, '$jobId.enc'));

  Future<void> _deleteStaged(String jobId) async {
    await _deleteFileQuietly(_pendingFile(jobId));
    await _deleteFileQuietly(_encryptedFile(jobId));
  }

  Future<void> _deleteStagingFiles(String jobId) async {
    await _deleteFileQuietly(_pendingFile(jobId));
    await _deleteFileQuietly(File('${_pendingFile(jobId).path}.tmp'));
    await _deleteFileQuietly(_encryptedFile(jobId));
    await _deleteFileQuietly(File('${_encryptedFile(jobId).path}.tmp'));
  }

  Future<String> _computeCipherDedupHash(
    File encFile,
    UploadJob payload,
    List<int> fileKey,
  ) async {
    final sink = _QueueDigestSink();
    final input = crypto.Hmac(crypto.sha256, _session.dedupKey)
        .startChunkedConversion(sink);
    final raf = await encFile.open();
    try {
      for (var i = 0; i < payload.totalBlocks; i++) {
        final plainLen =
            plainBlockLengthFor(payload.size, payload.blockSize, i);
        final cipher = await raf.read(plainLen + cipherBlockOverhead);
        if (cipher.length != plainLen + cipherBlockOverhead) {
          throw StateError('encrypted staging file ended at block $i');
        }
        input.add(decryptBlock(fileKey, i, payload.totalBlocks, cipher));
      }
    } finally {
      await raf.close();
    }
    input.close();
    final digest = sink.value;
    if (digest == null) {
      throw StateError('dedup hash was not produced');
    }
    return _hexFromBytes(digest.bytes);
  }

  Future<void> _deleteFileQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // A leftover staging file is harmless; cancel retries deletion.
    }
  }

  Future<void> _releaseUri(String? uri) async {
    final release = _uriRelease;
    if (release == null || uri == null || uri.isEmpty) return;
    try {
      await release(uri);
    } on Object {
      // A missing or already released grant is harmless.
    }
  }

  JobRow? _findJob(List<JobRow> rows, String id) {
    for (final row in rows) {
      if (row.id == id) return row;
    }
    return null;
  }

  int _nextPriority(List<JobRow> rows) {
    var highest = 0;
    for (final row in rows) {
      final payload = _tryDecodePayload(row.payload);
      final priority = payload?.priority ?? 0;
      if (priority > highest) highest = priority;
    }
    return highest + 1;
  }

  UploadJob? _tryDecodePayload(String payload) {
    try {
      return _decodePayload(payload);
    } on Object {
      return null;
    }
  }

  static final RegExp _uriPattern = RegExp(r'(?:content|file)://[^\s]+');
  static final RegExp _windowsPathPattern = RegExp(r'[A-Za-z]:\\[^\s]*');
  static final RegExp _unixPathPattern = RegExp(r'/(?:[^\s/]+/)+[^\s/]*');
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  String _shortError(Object error) {
    final raw = switch (error) {
      GatewayFailure(:final message) => message,
      FloodWaitException(:final waitSeconds) =>
        'Telegram asked to wait ${waitSeconds}s.',
      _ => error.toString(),
    };
    final cleaned = raw
        .replaceAll(_uriPattern, '<uri>')
        .replaceAll(_windowsPathPattern, '<path>')
        .replaceAll(_unixPathPattern, '<path>')
        .replaceAll(_whitespacePattern, ' ')
        .trim();
    final safe = cleaned.isEmpty ? 'Transfer failed.' : cleaned;
    if (safe.length <= 160) return safe;
    return safe.substring(0, 160);
  }

  int _nowMillis() => DateTime.now().millisecondsSinceEpoch;

  int _nextCreatedAt() {
    final now = _nowMillis();
    _lastCreatedAt = now > _lastCreatedAt ? now : _lastCreatedAt + 1;
    return _lastCreatedAt;
  }

  String _hexFromBytes(List<int> bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  String _randomHex(int byteCount) {
    final buffer = StringBuffer();
    for (var i = 0; i < byteCount; i++) {
      buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  void _ensureUsable() {
    if (_disposed) throw StateError('TransferQueue is disposed');
  }

  Future<T> _synchronized<T>(Future<T> Function() action) async {
    final previous = _serial;
    final gate = Completer<void>();
    _serial = gate.future;
    try {
      if (previous != null) await previous;
      return await action();
    } finally {
      gate.complete();
      if (identical(_serial, gate.future)) {
        _serial = null;
      }
    }
  }

  Future<bool> _sleep(Duration duration) async {
    final injected = _injectedSleep;
    if (injected != null) {
      await injected(duration);
      return !_disposed && !_frozen;
    }
    final pending = _PendingSleep(Completer<bool>());
    pending.timer = Timer(duration, () {
      _sleepTimers.remove(pending);
      if (!pending.completer.isCompleted) pending.completer.complete(true);
    });
    _sleepTimers.add(pending);
    return pending.completer.future;
  }

  void _cancelSleepTimers() {
    for (final pending in List<_PendingSleep>.of(_sleepTimers)) {
      pending.cancel();
    }
    _sleepTimers.clear();
  }

  Future<bool> _hasMoreUploadWork(String currentJobId) async {
    if (_runningJobs.length > 1) return true;
    if (_pendingBundles.isNotEmpty || _bundleInFlight.isNotEmpty) return true;
    final rows = await _db.jobsNow();
    for (final row in rows) {
      if (row.id == currentJobId) continue;
      if (row.state != JobState.queued.index) continue;
      final payload = _tryDecodePayload(row.payload);
      if (payload == null || payload.staging) continue;
      return true;
    }
    return false;
  }

  void _scheduleSnapshotFlush({Duration? delay}) {
    if (_disposed || _frozen) return;
    _snapshotFlushTimer?.cancel();
    _snapshotFlushTimer = Timer(delay ?? _snapshotFlushDelay, () {
      _snapshotFlushTimer = null;
      unawaited(_flushPendingSnapshotNow());
    });
  }

  Duration _nextSnapshotRetryDelay(int attempt) {
    final factor = 1 << attempt.clamp(0, 6);
    final candidate = _snapshotFlushDelay * factor;
    return candidate > _maxSnapshotFlushBackoff
        ? _maxSnapshotFlushBackoff
        : candidate;
  }

  void _cancelSnapshotFlushTimer() {
    _snapshotFlushTimer?.cancel();
    _snapshotFlushTimer = null;
  }

  Future<void> _flushPendingSnapshotNow() {
    _cancelSnapshotFlushTimer();
    final previous = _snapshotFlushInFlight;
    final next = () async {
      if (previous != null) await previous;
      try {
        await _vault.flushPendingSnapshot();
        _snapshotFlushPending = false;
        _snapshotFlushRetries = 0;
      } on Object {
        _snapshotFlushPending = true;
        if (!_disposed && !_frozen) {
          final delay = _nextSnapshotRetryDelay(_snapshotFlushRetries);
          if (_snapshotFlushRetries < 6) _snapshotFlushRetries++;
          _scheduleSnapshotFlush(delay: delay);
        }
      }
    }();
    _snapshotFlushInFlight = next;
    return next.whenComplete(() {
      if (identical(_snapshotFlushInFlight, next)) {
        _snapshotFlushInFlight = null;
      }
    });
  }
}

HybridClock Function() _defaultClockFactory() {
  final random = Random.secure();
  final deviceId = [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
  var lastMillis = 0;
  var counter = 0;
  return () {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now > lastMillis) {
      lastMillis = now;
      counter = 0;
    } else {
      counter++;
    }
    return HybridClock(
      physicalMillis: lastMillis,
      counter: counter,
      deviceId: deviceId,
    );
  };
}

class _ParityTapGateway implements TelegramGateway {
  _ParityTapGateway(this._inner, this._collection);

  final TelegramGateway _inner;
  final ParityCollection? _collection;

  @override
  Future<PartRef> sendPart(
    String uploadId,
    int partNumber,
    int partCount,
    List<int> bytes,
  ) async {
    final collection = _collection;
    Future<void>? parityQueued;
    if (collection != null) {
      parityQueued = collection.addPart(
        partNumber,
        bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
      );
    }
    try {
      return await _inner.sendPart(uploadId, partNumber, partCount, bytes);
    } finally {
      if (parityQueued != null) await parityQueued;
    }
  }

  @override
  Future<String> createVaultChannel() => _inner.createVaultChannel();

  @override
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) =>
      _inner.downloadRange(remoteFileId, offset, limit);

  @override
  Future<int> captionLengthMax() => _inner.captionLengthMax();

  @override
  Future<List<PartRef>> listPartRefs(String uploadId) =>
      _inner.listPartRefs(uploadId);
}

class _BackupGateGateway implements TelegramGateway {
  _BackupGateGateway(this._inner, this._waitWhileClosed);

  final TelegramGateway _inner;
  final Future<void> Function() _waitWhileClosed;

  @override
  Future<String> createVaultChannel() => _inner.createVaultChannel();

  @override
  Future<int> captionLengthMax() => _inner.captionLengthMax();

  @override
  Future<List<PartRef>> listPartRefs(String uploadId) =>
      _inner.listPartRefs(uploadId);

  @override
  Future<Uint8List> downloadRange(String remoteFileId, int offset, int limit) =>
      _inner.downloadRange(remoteFileId, offset, limit);

  @override
  Future<PartRef> sendPart(
    String uploadId,
    int partNumber,
    int partCount,
    List<int> bytes,
  ) async {
    await _waitWhileClosed();
    return _inner.sendPart(uploadId, partNumber, partCount, bytes);
  }
}

class _FloodWaitGateway implements TelegramGateway {
  _FloodWaitGateway(
    this._inner,
    this._sleep,
    this._maxConsecutiveWaits, {
    required bool Function() isFrozen,
  }) : _isFrozen = isFrozen;

  final TelegramGateway _inner;
  final Future<bool> Function(Duration) _sleep;
  final int _maxConsecutiveWaits;
  final bool Function() _isFrozen;
  DateTime? _floodWaitUntil;

  @override
  Future<String> createVaultChannel() => _inner.createVaultChannel();

  @override
  Future<int> captionLengthMax() => _inner.captionLengthMax();

  @override
  Future<List<PartRef>> listPartRefs(String uploadId) =>
      _inner.listPartRefs(uploadId);

  @override
  Future<Uint8List> downloadRange(String remoteFileId, int offset, int limit) =>
      _inner.downloadRange(remoteFileId, offset, limit);

  @override
  Future<PartRef> sendPart(
    String uploadId,
    int partNumber,
    int partCount,
    List<int> bytes,
  ) async {
    var consecutiveWaits = 0;
    while (true) {
      final until = _floodWaitUntil;
      if (until != null) {
        final remaining = until.difference(DateTime.now());
        if (remaining > Duration.zero) {
          final completed = await _sleep(remaining);
          if (!completed) {
            if (_isFrozen()) throw const TransferPaused();
            throw const TransferCancelled();
          }
          if (identical(_floodWaitUntil, until)) {
            _floodWaitUntil = null;
          }
        } else {
          _floodWaitUntil = null;
        }
      }
      try {
        return await _inner.sendPart(uploadId, partNumber, partCount, bytes);
      } on FloodWaitException catch (error) {
        consecutiveWaits++;
        if (consecutiveWaits > _maxConsecutiveWaits) rethrow;
        final wait = Duration(seconds: error.waitSeconds);
        final candidate = DateTime.now().add(wait);
        final current = _floodWaitUntil;
        final target = (current == null || candidate.isAfter(current))
            ? candidate
            : current;
        _floodWaitUntil = target;
        final completed = await _sleep(wait);
        if (!completed) {
          if (_isFrozen()) throw const TransferPaused();
          throw const TransferCancelled();
        }
        if (identical(_floodWaitUntil, target)) {
          _floodWaitUntil = null;
        }
      }
    }
  }
}
