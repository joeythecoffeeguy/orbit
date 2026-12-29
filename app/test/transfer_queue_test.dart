import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_crypto/block_crypto.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/core_transfer/transfer.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/telegram_gateway/gateway.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/transfers/transfer_queue.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/metadata_sync.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:path/path.dart' as p;

class _ControlGateway implements TelegramGateway {
  _ControlGateway(this.inner);

  final TelegramGateway inner;
  int sendAttempts = 0;
  int downloadCalls = 0;
  int storedSends = 0;
  final List<int> sentPartNumbers = [];
  final List<int> sentByteLengths = [];
  final List<String> uploadOrder = [];
  final Set<String> _storedRemoteIds = {};
  int? failAtAttempt;
  int? floodAtAttempt;
  int floodWaitSeconds = 1;
  bool floodAlways = false;
  Future<void> Function(int attempt)? beforeSend;
  Future<void> Function(int attempt)? afterSend;

  int get storedPartCount => _storedRemoteIds.length;

  @override
  Future<String> createVaultChannel() => inner.createVaultChannel();

  @override
  Future<int> captionLengthMax() => inner.captionLengthMax();

  @override
  Future<List<PartRef>> listPartRefs(String uploadId) =>
      inner.listPartRefs(uploadId);

  @override
  Future<Uint8List> downloadRange(String remoteFileId, int offset, int limit) {
    downloadCalls++;
    return inner.downloadRange(remoteFileId, offset, limit);
  }

  @override
  Future<PartRef> sendPart(
    String uploadId,
    int partNumber,
    int partCount,
    List<int> bytes,
  ) async {
    final attempt = ++sendAttempts;
    if (!uploadOrder.contains(uploadId)) uploadOrder.add(uploadId);
    await beforeSend?.call(attempt);
    if (floodAlways || attempt == floodAtAttempt) {
      if (attempt == floodAtAttempt) floodAtAttempt = null;
      throw FloodWaitException(floodWaitSeconds);
    }
    if (attempt == failAtAttempt) {
      failAtAttempt = null;
      throw const GatewayFailure('injected transfer failure');
    }
    final ref = await inner.sendPart(uploadId, partNumber, partCount, bytes);
    storedSends++;
    _storedRemoteIds.add(ref.remoteFileId);
    sentPartNumbers.add(partNumber);
    sentByteLengths.add(bytes.length);
    await afterSend?.call(attempt);
    return ref;
  }
}

class _Harness {
  _Harness({
    required this.root,
    required this.dataDirectory,
    required this.stagingRoot,
    required this.db,
    required this.gateway,
    required this.metadataGateway,
    required this.session,
    required this.vault,
    required this.clock,
    required this.sleeps,
  });

  final Directory root;
  final Directory dataDirectory;
  final Directory stagingRoot;
  final OrbitDatabase db;
  final LocalGateway gateway;
  final LocalMetadataGateway metadataGateway;
  final VaultSession session;
  final VaultService vault;
  final HybridClock Function() clock;
  final List<Duration> sleeps;

  TransferQueue queue(
    TelegramGateway gatewayOverride, {
    Random? random,
    HybridClock Function()? clockFactory,
    int maxConcurrentJobs = 1,
    int partConcurrency = 1,
    UriStageCallback? uriStage,
    UriCancelCallback? uriCancel,
    UriReleaseCallback? uriRelease,
  }) {
    return TransferQueue(
      db: db,
      vault: vault,
      gateway: gatewayOverride,
      stagingRoot: stagingRoot,
      session: session,
      random: random,
      sleep: (duration) async {
        sleeps.add(duration);
      },
      clockFactory: clockFactory ?? clock,
      maxConcurrentJobs: maxConcurrentJobs,
      partConcurrency: partConcurrency,
      uriStage: uriStage,
      uriCancel: uriCancel,
      uriRelease: uriRelease,
    );
  }
}

Future<_Harness> _openHarness() async {
  final root = Directory.systemTemp.createTempSync('orbit-queue-');
  addTearDown(() => root.deleteSync(recursive: true));
  final appDirectory = Directory(p.join(root.path, 'app'))
    ..createSync(recursive: true);
  final dataDirectory = Directory(p.join(root.path, 'data'))
    ..createSync(recursive: true);
  final stagingRoot = Directory(p.join(root.path, 'staging'));
  final gateway = await LocalGateway.open(dataDirectory);
  final metadataGateway = LocalMetadataGateway(dataDirectory);
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final session = VaultSession.fromMasterKey(
    Uint8List.fromList(List<int>.generate(32, (i) => i + 1)),
  );
  var tick = 0;
  HybridClock clock() {
    tick++;
    return HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'queue-test',
    );
  }

  final vault = VaultService(
    db: db,
    gateway: gateway,
    metadataGateway: metadataGateway,
    session: session,
    clockFactory: clock,
    appDirectory: appDirectory,
  );
  return _Harness(
    root: root,
    dataDirectory: dataDirectory,
    stagingRoot: stagingRoot,
    db: db,
    gateway: gateway,
    metadataGateway: metadataGateway,
    session: session,
    vault: vault,
    clock: clock,
    sleeps: [],
  );
}

Uint8List _patternBytes(int length, [int seed = 1]) => Uint8List.fromList(
      List<int>.generate(length, (i) => (i * 31 + seed) % 256),
    );

File _writeSource(_Harness harness, String name, List<int> bytes) {
  final file = File(p.join(harness.root.path, name));
  file.writeAsBytesSync(bytes, flush: true);
  return file;
}

UploadJob _payload(JobRow row) {
  final decoded = jsonDecode(row.payload);
  return UploadJob.fromJson(decoded as Map<String, dynamic>);
}

Future<JobRow> _waitForJob(
  OrbitDatabase db,
  String jobId,
  bool Function(JobRow row) matches,
) async {
  final rows = await db.watchJobs().firstWhere(
        (rows) => rows.any((row) => row.id == jobId && matches(row)),
      );
  return rows.firstWhere((row) => row.id == jobId);
}

Future<List<JobRow>> _waitForAllComplete(
  OrbitDatabase db,
  List<String> ids,
) {
  return db.watchJobs().firstWhere(
        (rows) => ids.every(
          (id) => rows.any(
            (row) => row.id == id && row.state == JobState.complete.index,
          ),
        ),
      );
}

List<File> _stagedFiles(_Harness harness) {
  if (!harness.stagingRoot.existsSync()) return const <File>[];
  return harness.stagingRoot.listSync().whereType<File>().toList();
}

void main() {
  test('enqueues a 1 MiB file, completes, and reads back byte exact', () async {
    final harness = await _openHarness();
    final sourceBytes = Uint8List.fromList(
      List<int>.generate(1024 * 1024, (i) => (i * 31 + 7) & 0xff),
    );
    final source = _writeSource(harness, 'video.bin', sourceBytes);
    final gateway = _ControlGateway(harness.gateway);
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'video.bin',
      source: source,
      blockSize: 16 * 1024,
      partBlockCount: 4,
    );
    final row = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    final payload = _payload(row);

    expect(row.kind, uploadJobKind);
    expect(row.attempts, 0);
    expect(payload.name, 'video.bin');
    expect(payload.size, 1024 * 1024);
    expect(payload.blockSize, 16 * 1024);
    expect(payload.partBlockCount, 4);
    expect(payload.totalBlocks, 64);
    expect(payload.partCount, 16);
    expect(payload.partsDone, 16);
    expect(payload.bytesDone, payload.bytesTotal);
    expect(payload.error, isNull);

    final wrapped = base64Decode(payload.wrappedFileKey);
    expect(wrapped, hasLength(72));
    final rawKey = unwrapFileKey(harness.session.filewrapKey, wrapped);
    expect(rawKey, hasLength(32));
    expect(row.payload.contains(payload.wrappedFileKey), isTrue);
    expect(row.payload.contains(base64Encode(rawKey)), isFalse);

    final nodes = await harness.vault.childrenOf(null);
    expect(nodes.map((node) => node.id), [payload.nodeId]);
    expect(nodes.single.name, 'video.bin');
    expect(await harness.vault.readFileBytes(payload.nodeId), sourceBytes);
    expect(source.existsSync(), isTrue);
    expect(_stagedFiles(harness), isEmpty);

    final parts = await harness.gateway.listPartRefs(payload.uploadId);
    expect(parts, hasLength(16));
    final partFiles = Directory(
      p.join(harness.dataDirectory.path, 'gateway', 'parts'),
    ).listSync().whereType<File>();
    expect(partFiles, hasLength(16));

    const maxPartBytes = 4 * (16 * 1024 + cipherBlockOverhead);
    for (final length in gateway.sentByteLengths) {
      expect(length, lessThanOrEqualTo(maxPartBytes));
    }
  });

  test('pause stops before the next part, resume finishes without duplicates',
      () async {
    final harness = await _openHarness();
    final sourceBytes = _patternBytes(64 * 1024, 5);
    final source = _writeSource(harness, 'pause.bin', sourceBytes);
    final secondStored = Completer<void>();
    final releaseSecond = Completer<void>();
    final gateway = _ControlGateway(harness.gateway);
    gateway.afterSend = (attempt) async {
      if (attempt == 2) {
        secondStored.complete();
        await releaseSecond.future;
      }
    };
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'pause.bin',
      source: source,
      blockSize: 4096,
      partBlockCount: 2,
    );
    await secondStored.future;
    final pauseFuture = queue.pause(jobId);
    await Future<void>.delayed(Duration.zero);
    releaseSecond.complete();
    await pauseFuture;

    final pausedRow =
        (await harness.db.jobsNow()).firstWhere((row) => row.id == jobId);
    final pausedPayload = _payload(pausedRow);
    expect(pausedRow.state, JobState.paused.index);
    expect(pausedPayload.partsDone, 2);
    expect(pausedPayload.bytesDone, greaterThan(0));
    expect(gateway.sentPartNumbers, [1, 2]);
    expect(_stagedFiles(harness), hasLength(1));

    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(gateway.sentPartNumbers, [1, 2]);

    await queue.resume(jobId);
    final done = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    final donePayload = _payload(done);
    expect(gateway.sentPartNumbers, [1, 2, 3, 4, 5, 6, 7, 8]);
    expect(gateway.sentPartNumbers.toSet(), hasLength(8));
    expect(gateway.storedPartCount, 8);
    expect(donePayload.partsDone, 8);
    expect(donePayload.bytesDone, donePayload.bytesTotal);
    expect(await harness.vault.readFileBytes(donePayload.nodeId), sourceBytes);
    expect(_stagedFiles(harness), isEmpty);
    expect(
      await harness.gateway.listPartRefs(donePayload.uploadId),
      hasLength(8),
    );
  });

  test('failed send marks failed, retry resumes and skips sent parts',
      () async {
    final harness = await _openHarness();
    final sourceBytes = _patternBytes(64 * 1024, 9);
    final source = _writeSource(harness, 'retry.bin', sourceBytes);
    final gateway = _ControlGateway(harness.gateway)..failAtAttempt = 4;
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'retry.bin',
      source: source,
      blockSize: 4096,
      partBlockCount: 2,
    );
    final failed = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.failed.index,
    );
    final failedPayload = _payload(failed);
    expect(failed.state, JobState.failed.index);
    expect(failed.attempts, 1);
    expect(failedPayload.error, isNotNull);
    expect(failedPayload.error, isNotEmpty);
    expect(failedPayload.partsDone, 3);
    expect(gateway.sentPartNumbers, [1, 2, 3]);
    expect(_stagedFiles(harness), hasLength(1));

    gateway.failAtAttempt = null;
    await queue.retry(jobId);
    final done = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    final donePayload = _payload(done);
    expect(gateway.storedPartCount, 8);
    expect(gateway.sentPartNumbers, [1, 2, 3, 4, 5, 6, 7, 8]);
    expect(gateway.sentPartNumbers.toSet(), hasLength(8));
    expect(donePayload.partsDone, 8);
    expect(donePayload.error, isNull);
    expect(await harness.vault.readFileBytes(donePayload.nodeId), sourceBytes);
    expect(_stagedFiles(harness), isEmpty);
  });

  test('flood wait sleeps the requested duration once then retries', () async {
    final harness = await _openHarness();
    final sourceBytes = _patternBytes(32 * 1024, 13);
    final source = _writeSource(harness, 'flood.bin', sourceBytes);
    final gateway = _ControlGateway(harness.gateway)
      ..floodAtAttempt = 1
      ..floodWaitSeconds = 1;
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'flood.bin',
      source: source,
      blockSize: 4096,
      partBlockCount: 2,
    );
    final done = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    final payload = _payload(done);
    expect(harness.sleeps, [const Duration(seconds: 1)]);
    expect(gateway.sendAttempts, 5);
    expect(gateway.storedPartCount, 4);
    expect(gateway.sentPartNumbers, [1, 2, 3, 4]);
    expect(done.attempts, 0);
    expect(payload.error, isNull);
    expect(await harness.vault.readFileBytes(payload.nodeId), sourceBytes);
  });

  test('consecutive flood waits fail the job at the cap', () async {
    final harness = await _openHarness();
    final source = _writeSource(harness, 'flood-cap.bin', _patternBytes(4096));
    final gateway = _ControlGateway(harness.gateway)..floodAlways = true;
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'flood-cap.bin',
      source: source,
      blockSize: 4096,
      partBlockCount: 2,
    );
    final failed = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.failed.index,
    );
    expect(failed.attempts, 1);
    expect(harness.sleeps, hasLength(maxConsecutiveFloodWaits));
    expect(
      harness.sleeps.every((d) => d == const Duration(seconds: 1)),
      isTrue,
    );
    expect(gateway.sentPartNumbers, isEmpty);
    expect(_payload(failed).error, isNotEmpty);
    expect(_stagedFiles(harness), hasLength(1));
  });

  test('cancel mid job marks cancelled, deletes staging, creates no node',
      () async {
    final harness = await _openHarness();
    final source =
        _writeSource(harness, 'cancel.bin', _patternBytes(64 * 1024, 17));
    final thirdStored = Completer<void>();
    final releaseThird = Completer<void>();
    final gateway = _ControlGateway(harness.gateway);
    gateway.afterSend = (attempt) async {
      if (attempt == 3) {
        thirdStored.complete();
        await releaseThird.future;
      }
    };
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'cancel.bin',
      source: source,
      blockSize: 4096,
      partBlockCount: 2,
    );
    await thirdStored.future;
    final cancelFuture = queue.cancel(jobId);
    await Future<void>.delayed(Duration.zero);
    releaseThird.complete();
    await cancelFuture;

    final row =
        (await harness.db.jobsNow()).firstWhere((row) => row.id == jobId);
    expect(row.state, JobState.cancelled.index);
    expect(_payload(row).partsDone, 3);
    expect(gateway.sentPartNumbers, [1, 2, 3]);
    expect(await harness.vault.childrenOf(null), isEmpty);
    expect(await harness.db.allVersionsWithParts(), isEmpty);
    expect(_stagedFiles(harness), isEmpty);
  });

  test('cancel during a blocked part send returns promptly and deletes staging',
      () async {
    final harness = await _openHarness();
    final sourceBytes = _patternBytes(64 * 1024, 21);
    final source = _writeSource(harness, 'cancel-slow.bin', sourceBytes);
    final entered = Completer<void>();
    final release = Completer<void>();
    final gateway = _ControlGateway(harness.gateway);
    gateway.beforeSend = (attempt) async {
      if (attempt == 1) {
        entered.complete();
        await release.future;
      }
    };
    final queue = harness.queue(gateway);
    addTearDown(() {
      if (!release.isCompleted) release.complete();
    });
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'cancel-slow.bin',
      source: source,
      blockSize: 4096,
      partBlockCount: 2,
    );
    await entered.future;
    final watch = Stopwatch()..start();
    await queue.cancel(jobId).timeout(const Duration(seconds: 2));
    expect(watch.elapsed, lessThan(const Duration(milliseconds: 500)));

    final row =
        (await harness.db.jobsNow()).firstWhere((row) => row.id == jobId);
    expect(row.state, JobState.cancelled.index);
    expect(_stagedFiles(harness), isEmpty);
    expect(await harness.vault.childrenOf(null), isEmpty);

    release.complete();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final settled =
        (await harness.db.jobsNow()).firstWhere((row) => row.id == jobId);
    expect(settled.state, JobState.cancelled.index);
    expect(_stagedFiles(harness), isEmpty);
    expect(await harness.vault.childrenOf(null), isEmpty);
  });

  test(
      'pause during a blocked part send acknowledges and resume reuses the part',
      () async {
    final harness = await _openHarness();
    final sourceBytes = _patternBytes(64 * 1024, 23);
    final source = _writeSource(harness, 'pause-slow.bin', sourceBytes);
    final entered = Completer<void>();
    final release = Completer<void>();
    final gateway = _ControlGateway(harness.gateway);
    gateway.beforeSend = (attempt) async {
      if (attempt == 1) {
        entered.complete();
        await release.future;
      }
    };
    final queue = harness.queue(gateway);
    addTearDown(() {
      if (!release.isCompleted) release.complete();
    });
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'pause-slow.bin',
      source: source,
      blockSize: 4096,
      partBlockCount: 2,
    );
    await entered.future;
    final watch = Stopwatch()..start();
    await queue.pause(jobId).timeout(const Duration(seconds: 2));
    expect(watch.elapsed, lessThan(const Duration(milliseconds: 500)));

    var paused =
        (await harness.db.jobsNow()).firstWhere((row) => row.id == jobId);
    expect(paused.state, JobState.paused.index);
    expect(_stagedFiles(harness), hasLength(1));

    release.complete();
    paused = await _waitForJob(
      harness.db,
      jobId,
      (row) =>
          row.state == JobState.paused.index && _payload(row).partsDone >= 1,
    );
    expect(_payload(paused).partsDone, 1);
    expect(gateway.sentPartNumbers, [1]);

    await queue.resume(jobId);
    final done = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    expect(gateway.sentPartNumbers, [1, 2, 3, 4, 5, 6, 7, 8]);
    expect(gateway.sentPartNumbers.toSet(), hasLength(8));
    expect(gateway.storedPartCount, 8);
    expect(
      await harness.vault.readFileBytes(_payload(done).nodeId),
      sourceBytes,
    );
    expect(_stagedFiles(harness), isEmpty);
  });

  test('prioritize moves queued jobs ahead of earlier queued jobs', () async {
    final harness = await _openHarness();
    final bytesA = _patternBytes(16 * 1024, 3);
    final bytesB = _patternBytes(16 * 1024, 5);
    final bytesC = _patternBytes(16 * 1024, 7);
    final fileA = _writeSource(harness, 'a.bin', bytesA);
    final fileB = _writeSource(harness, 'b.bin', bytesB);
    final fileC = _writeSource(harness, 'c.bin', bytesC);
    final enteredFirst = Completer<void>();
    final releaseFirst = Completer<void>();
    final gateway = _ControlGateway(harness.gateway);
    gateway.beforeSend = (attempt) async {
      if (attempt == 1) {
        enteredFirst.complete();
        await releaseFirst.future;
      }
    };
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final idA = await queue.enqueueUpload(
      name: 'a.bin',
      source: fileA,
      blockSize: 4096,
      partBlockCount: 2,
    );
    await enteredFirst.future;
    final idB = await queue.enqueueUpload(
      name: 'b.bin',
      source: fileB,
      blockSize: 4096,
      partBlockCount: 2,
    );
    final idC = await queue.enqueueUpload(
      name: 'c.bin',
      source: fileC,
      blockSize: 4096,
      partBlockCount: 2,
    );
    final queued = await harness.db.jobsNow();
    expect(
      queued.firstWhere((row) => row.id == idB).state,
      JobState.queued.index,
    );
    expect(
      queued.firstWhere((row) => row.id == idC).state,
      JobState.queued.index,
    );

    await queue.prioritize(idB);
    await queue.prioritize(idC);
    final prioritized = await harness.db.jobsNow();
    final priorityB = _payload(
      prioritized.firstWhere((row) => row.id == idB),
    ).priority;
    final priorityC = _payload(
      prioritized.firstWhere((row) => row.id == idC),
    ).priority;
    expect(priorityC, greaterThan(priorityB));

    releaseFirst.complete();
    final rows = await _waitForAllComplete(harness.db, [idA, idB, idC]);
    String uploadOf(String id) =>
        _payload(rows.firstWhere((row) => row.id == id)).uploadId;
    expect(
      gateway.uploadOrder,
      [uploadOf(idA), uploadOf(idC), uploadOf(idB)],
    );

    for (final entry in [
      (idA, bytesA),
      (idB, bytesB),
      (idC, bytesC),
    ]) {
      final payload = _payload(rows.firstWhere((row) => row.id == entry.$1));
      expect(await harness.vault.readFileBytes(payload.nodeId), entry.$2);
    }
    expect(_stagedFiles(harness), isEmpty);
  });

  test('a new queue resumes an active job from persisted state', () async {
    final harness = await _openHarness();
    final sourceBytes = _patternBytes(64 * 1024, 21);
    final source = _writeSource(harness, 'resume.bin', sourceBytes);
    final secondStored = Completer<void>();
    final releaseSecond = Completer<void>();
    final firstGateway = _ControlGateway(harness.gateway);
    firstGateway.afterSend = (attempt) async {
      if (attempt == 2) {
        secondStored.complete();
        await releaseSecond.future;
      }
    };
    final firstQueue = harness.queue(firstGateway);

    final jobId = await firstQueue.enqueueUpload(
      name: 'resume.bin',
      source: source,
      blockSize: 4096,
      partBlockCount: 2,
    );
    await secondStored.future;
    final disposeFuture = firstQueue.dispose();
    await Future<void>.delayed(Duration.zero);
    releaseSecond.complete();
    await disposeFuture;

    final activeRow =
        (await harness.db.jobsNow()).firstWhere((row) => row.id == jobId);
    final activePayload = _payload(activeRow);
    expect(activeRow.state, JobState.active.index);
    expect(activePayload.partsDone, 2);
    expect(firstGateway.sentPartNumbers, [1, 2]);
    expect(_stagedFiles(harness), hasLength(1));

    final secondGateway = _ControlGateway(harness.gateway);
    final secondQueue = harness.queue(secondGateway);
    addTearDown(secondQueue.dispose);
    await secondQueue.start();
    final done = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    final donePayload = _payload(done);

    expect(secondGateway.sentPartNumbers, [3, 4, 5, 6, 7, 8]);
    expect(secondGateway.storedPartCount, 6);
    expect(
      await harness.gateway.listPartRefs(donePayload.uploadId),
      hasLength(8),
    );
    expect(donePayload.partsDone, 8);
    expect(await harness.vault.readFileBytes(donePayload.nodeId), sourceBytes);
    expect(_stagedFiles(harness), isEmpty);
  });

  test('enqueue rejects an empty name and trims a valid one', () async {
    final harness = await _openHarness();
    final source = _writeSource(harness, 'small.bin', _patternBytes(1024));
    final gateway = _ControlGateway(harness.gateway);
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    await expectLater(
      queue.enqueueUpload(name: '   ', source: source),
      throwsA(isA<VaultServiceException>()),
    );
    expect(await harness.db.jobsNow(), isEmpty);

    final jobId = await queue.enqueueUpload(
      name: '  spaced.bin  ',
      source: source,
      blockSize: 16,
      partBlockCount: 2,
    );
    final done = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    final payload = _payload(done);
    expect(payload.name, 'spaced.bin');
    final nodes = await harness.vault.childrenOf(null);
    expect(nodes.single.name, 'spaced.bin');
    expect(
        await harness.vault.readFileBytes(payload.nodeId), _patternBytes(1024));
  });

  test('imports upload concurrently up to the worker cap', () async {
    final harness = await _openHarness();
    final gateway = _ControlGateway(harness.gateway);
    final gate = Completer<void>();
    gateway.beforeSend = (attempt) async {
      if (attempt <= 2) await gate.future;
    };
    final queue = harness.queue(
      gateway,
      maxConcurrentJobs: 2,
      partConcurrency: 1,
    );
    addTearDown(queue.dispose);

    final contents = <String, Uint8List>{};
    final ids = <String>[];
    for (var i = 0; i < 3; i++) {
      final name = 'parallel-$i.bin';
      final bytes = _patternBytes(96 * 1024, i + 1);
      contents[name] = bytes;
      ids.add(await queue.enqueueUpload(
        name: name,
        source: _writeSource(harness, name, bytes),
      ));
    }

    for (var i = 0; i < 100 && gateway.sendAttempts < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(gateway.sendAttempts, 2);
    final whileWaiting = await harness.db.jobsNow();
    final activeIds = [
      for (final row in whileWaiting)
        if (row.state == JobState.active.index) row.id,
    ];
    final queuedIds = [
      for (final row in whileWaiting)
        if (row.state == JobState.queued.index) row.id,
    ];
    expect(activeIds, hasLength(2));
    expect(queuedIds, hasLength(1));

    gate.complete();
    for (final id in ids) {
      final done = await _waitForJob(
        harness.db,
        id,
        (row) => row.state == JobState.complete.index,
      );
      expect(done.state, JobState.complete.index);
    }
    final jobs = await harness.db.jobsNow();
    for (final row in jobs) {
      final payload = _payload(row);
      expect(
        await harness.vault.readFileBytes(payload.nodeId),
        contents[payload.name],
      );
    }
  });

  test('background staging shows the job instantly and uploads after copy',
      () async {
    final harness = await _openHarness();
    final bytes = _patternBytes(120 * 1024, 31);
    final source = _writeSource(harness, 'instant.bin', bytes);
    final gateway = _ControlGateway(harness.gateway);
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'instant.bin',
      source: source,
      stageInBackground: true,
    );
    final firstRows = await harness.db.jobsNow();
    expect(firstRows, hasLength(1));
    expect(firstRows.single.id, jobId);
    expect(firstRows.single.state, JobState.queued.index);
    expect(_payload(firstRows.single).staging, isTrue);

    final done = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    final payload = _payload(done);
    expect(payload.staging, isFalse);
    expect(payload.dedupHash, dedupHash(harness.session.dedupKey, bytes));
    expect(await harness.vault.readFileBytes(payload.nodeId), bytes);
  });

  test('cancelling a staging job stops the copy and removes temp files',
      () async {
    final harness = await _openHarness();
    final bytes = _patternBytes(4 * 1024 * 1024, 33);
    final source = _writeSource(harness, 'cancel-stage.bin', bytes);
    final gateway = _ControlGateway(harness.gateway);
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'cancel-stage.bin',
      source: source,
      stageInBackground: true,
    );
    await queue.cancel(jobId);
    final cancelled = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.cancelled.index,
    );
    expect(cancelled.state, JobState.cancelled.index);
    for (var i = 0; i < 100; i++) {
      final leftovers = harness.stagingRoot.existsSync()
          ? harness.stagingRoot.listSync()
          : const <FileSystemEntity>[];
      if (leftovers.isEmpty) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    final leftovers = harness.stagingRoot.existsSync()
        ? harness.stagingRoot.listSync()
        : const <FileSystemEntity>[];
    expect(leftovers, isEmpty);
    expect(gateway.sentPartNumbers, isEmpty);
  });

  test('startup removes staging jobs left by a dead process', () async {
    final harness = await _openHarness();
    const payload = UploadJob(
      id: 'stale-stage',
      nodeId: 'node-stale',
      uploadId: 'upload-stale',
      parentId: null,
      name: 'stale.bin',
      size: 100,
      blockSize: 16,
      partBlockCount: 2,
      totalBlocks: 7,
      wrappedFileKey: 'AAAA',
      staging: true,
    );
    await harness.db.saveJob(
      JobRow(
        id: 'stale-stage',
        kind: uploadJobKind,
        state: JobState.queued.index,
        payload: jsonEncode(payload.toJson()),
        attempts: 0,
        nextRunAt: 0,
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    final queue = harness.queue(_ControlGateway(harness.gateway));
    addTearDown(queue.dispose);
    await queue.start();
    expect(await harness.db.jobsNow(), isEmpty);
  });

  test('completion builds parity from uploaded parts with zero downloads',
      () async {
    final harness = await _openHarness();
    final bytes = _patternBytes(4096, 19);
    final source = _writeSource(harness, 'parity-upload.bin', bytes);
    final gateway = _ControlGateway(harness.gateway);
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'parity-upload.bin',
      source: source,
      blockSize: 1024,
      partBlockCount: 2,
    );
    final row = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    final payload = _payload(row);
    expect(payload.staging, isFalse);
    expect(gateway.downloadCalls, 0);
    final parity = await harness.db.parityFor('version-${payload.uploadId}');
    expect(parity, isNotNull);
    expect(parity!.shardPaths, hasLength(2));
    expect(await harness.vault.readFileBytes(payload.nodeId), bytes);
  });

  test('moving an owned cache source skips the staging copy', () async {
    final harness = await _openHarness();
    final bytes = _patternBytes(128 * 1024, 23);
    final source = _writeSource(harness, 'move-me.bin', bytes);
    final gateway = _ControlGateway(harness.gateway);
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'move-me.bin',
      source: source,
      stageInBackground: true,
      moveSource: true,
    );
    expect(source.existsSync(), isFalse);
    final row = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    final payload = _payload(row);
    expect(await harness.vault.readFileBytes(payload.nodeId), bytes);
  });

  test('a staging copy resumes after restart when its source survives',
      () async {
    final harness = await _openHarness();
    final bytes = _patternBytes(64 * 1024, 29);
    final source = _writeSource(harness, 'resume-stage.bin', bytes);
    const jobId = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
    const nodeId = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
    const uploadId = 'cccccccccccccccccccccccccccccccc';
    final payload = UploadJob(
      id: jobId,
      nodeId: nodeId,
      uploadId: uploadId,
      parentId: null,
      name: 'resume-stage.bin',
      size: bytes.length,
      blockSize: 1024,
      partBlockCount: 4,
      totalBlocks: totalBlocksFor(bytes.length, 1024),
      wrappedFileKey: base64Encode(
        wrapFileKey(
          harness.session.filewrapKey,
          Uint8List.fromList(List<int>.filled(32, 7)),
        ),
      ),
      staging: true,
      sourcePath: source.path,
    );
    await harness.db.saveJob(
      JobRow(
        id: jobId,
        kind: uploadJobKind,
        state: JobState.queued.index,
        payload: jsonEncode(payload.toJson()),
        attempts: 0,
        nextRunAt: 0,
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    harness.stagingRoot.createSync(recursive: true);
    File('${harness.stagingRoot.path}/$jobId.pending.tmp')
        .writeAsStringSync('partial', flush: true);

    final queue = harness.queue(_ControlGateway(harness.gateway));
    addTearDown(queue.dispose);
    await queue.start();
    final row = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    expect(_payload(row).staging, isFalse);
    expect(await harness.vault.readFileBytes(nodeId), bytes);
  });

  test('picked uri stages in background with progress and fused dedup hash',
      () async {
    final harness = await _openHarness();
    final bytes = _patternBytes(5 * 1024 * 1024 + 123, 41);
    final expectedHash = dedupHash(harness.session.dedupKey, bytes);
    final progress = <int>[];
    Future<String> stage({
      required String jobId,
      required String uri,
      required String destinationPath,
      required List<int> hashKey,
      required void Function(int bytes) onProgress,
    }) async {
      expect(uri, 'content://docs/picked');
      expect(hashKey, harness.session.dedupKey);
      final file = File(destinationPath);
      await file.parent.create(recursive: true);
      final raf = await file.open(mode: FileMode.write);
      try {
        await raf.writeFrom(bytes, 0, 1024 * 1024);
        onProgress(1024 * 1024);
        progress.add(1024 * 1024);
        await raf.writeFrom(bytes, 1024 * 1024, bytes.length);
        onProgress(bytes.length);
        progress.add(bytes.length);
      } finally {
        await raf.close();
      }
      return expectedHash;
    }

    final gateway = _ControlGateway(harness.gateway);
    final queue = harness.queue(
      gateway,
      uriStage: stage,
      uriCancel: (jobId) async {},
    );
    addTearDown(queue.dispose);

    final jobId = await queue.enqueuePickedUri(
      name: 'picked.bin',
      uri: 'content://docs/picked',
      size: bytes.length,
    );
    final immediate = await harness.db.jobsNow();
    expect(immediate, hasLength(1));
    final initial = _payload(immediate.single);
    expect(initial.staging, isTrue);
    expect(initial.sourceUri, 'content://docs/picked');

    final done = await _waitForJob(
      harness.db,
      jobId,
      (row) =>
          row.state == JobState.complete.index ||
          row.state == JobState.failed.index,
    ).timeout(const Duration(seconds: 10));
    final payload = _payload(done);
    if (done.state != JobState.complete.index) {
      fail('job failed: ${payload.error}');
    }
    expect(payload.staging, isFalse);
    expect(payload.sourceUri, isNull);
    expect(payload.dedupHash, expectedHash);
    expect(progress, [1024 * 1024, bytes.length]);
    expect(gateway.downloadCalls, 0);
    expect(await harness.vault.readFileBytes(payload.nodeId), bytes);
  });

  test('a picked uri staging row resumes after queue recreation', () async {
    final harness = await _openHarness();
    final bytes = _patternBytes(96 * 1024, 43);
    final expectedHash = dedupHash(harness.session.dedupKey, bytes);
    const jobId = 'dddddddddddddddddddddddddddddddd';
    const nodeId = 'eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee';
    const uploadId = 'ffffffffffffffffffffffffffffffff';
    final payload = UploadJob(
      id: jobId,
      nodeId: nodeId,
      uploadId: uploadId,
      parentId: null,
      name: 'resume-uri.bin',
      size: bytes.length,
      blockSize: 1024,
      partBlockCount: 4,
      totalBlocks: totalBlocksFor(bytes.length, 1024),
      wrappedFileKey: base64Encode(
        wrapFileKey(
          harness.session.filewrapKey,
          Uint8List.fromList(List<int>.filled(32, 9)),
        ),
      ),
      staging: true,
      sourceUri: 'content://docs/resume',
    );
    await harness.db.saveJob(
      JobRow(
        id: jobId,
        kind: uploadJobKind,
        state: JobState.queued.index,
        payload: jsonEncode(payload.toJson()),
        attempts: 0,
        nextRunAt: 0,
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    Future<String> stage({
      required String jobId,
      required String uri,
      required String destinationPath,
      required List<int> hashKey,
      required void Function(int bytes) onProgress,
    }) async {
      await File(destinationPath).writeAsBytes(bytes, flush: true);
      onProgress(bytes.length);
      return expectedHash;
    }

    final queue = harness.queue(
      _ControlGateway(harness.gateway),
      uriStage: stage,
      uriCancel: (jobId) async {},
    );
    addTearDown(queue.dispose);
    await queue.start();
    final done = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.complete.index,
    );
    expect(_payload(done).dedupHash, expectedHash);
    expect(await harness.vault.readFileBytes(nodeId), bytes);
  });

  test('cancelling a picked uri tells the native stager to stop', () async {
    final harness = await _openHarness();
    final bytes = _patternBytes(256 * 1024, 47);
    final cancelCalled = Completer<void>();
    final stageStarted = Completer<void>();
    Future<String> stage({
      required String jobId,
      required String uri,
      required String destinationPath,
      required List<int> hashKey,
      required void Function(int bytes) onProgress,
    }) async {
      await File(destinationPath).parent.create(recursive: true);
      stageStarted.complete();
      await cancelCalled.future;
      throw StateError('cancelled');
    }

    final queue = harness.queue(
      _ControlGateway(harness.gateway),
      uriStage: stage,
      uriCancel: (jobId) async {
        if (!cancelCalled.isCompleted) cancelCalled.complete();
      },
    );
    addTearDown(queue.dispose);
    final jobId = await queue.enqueuePickedUri(
      name: 'cancel-uri.bin',
      uri: 'content://docs/cancel',
      size: bytes.length,
    );
    await stageStarted.future;
    await queue.cancel(jobId);
    final cancelled = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.cancelled.index,
    );
    expect(cancelled.state, JobState.cancelled.index);
    expect(cancelCalled.isCompleted, isTrue);
    for (var i = 0; i < 100; i++) {
      if (_stagedFiles(harness).isEmpty) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(_stagedFiles(harness), isEmpty);
  });

  test('failed enqueue removes an owned cache source copy', () async {
    final harness = await _openHarness();
    final source = _writeSource(harness, 'cache-copy.bin', const [1, 2, 3]);
    final queue = harness.queue(_ControlGateway(harness.gateway));
    addTearDown(queue.dispose);

    await expectLater(
      queue.enqueueUpload(
        name: '   ',
        source: source,
        stageInBackground: true,
        moveSource: true,
      ),
      throwsA(isA<VaultServiceException>()),
    );
    expect(source.existsSync(), isFalse);
  });

  test('failed uri enqueue and background staging release persistable grant',
      () async {
    final harness = await _openHarness();
    final released = <String>[];
    Future<String> stage({
      required String jobId,
      required String uri,
      required String destinationPath,
      required List<int> hashKey,
      required void Function(int bytes) onProgress,
    }) async {
      throw StateError('copy failed');
    }

    final queue = harness.queue(
      _ControlGateway(harness.gateway),
      uriStage: stage,
      uriCancel: (jobId) async {},
      uriRelease: (uri) async => released.add(uri),
    );
    addTearDown(queue.dispose);

    await expectLater(
      queue.enqueuePickedUri(
        name: 'too-big.bin',
        uri: 'content://docs/too-big',
        size: maxUploadBytes + 1,
      ),
      throwsA(isA<VaultServiceException>()),
    );
    expect(released, ['content://docs/too-big']);

    final jobId = await queue.enqueuePickedUri(
      name: 'fail.bin',
      uri: 'content://docs/fail',
      size: 64,
    );
    final failed = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.failed.index,
    );
    expect(_payload(failed).staging, isFalse);
    expect(released, ['content://docs/too-big', 'content://docs/fail']);
  });

  test(
      'freezeForMigration waits for the active job, blocks a queued job, '
      'and thaw resumes', () async {
    final harness = await _openHarness();
    final firstBytes = _patternBytes(32 * 1024, 3);
    final secondBytes = _patternBytes(8 * 1024, 7);
    final firstSource = _writeSource(harness, 'first.bin', firstBytes);
    final secondSource = _writeSource(harness, 'second.bin', secondBytes);
    final gateway = _ControlGateway(harness.gateway);
    final firstStarted = Completer<void>();
    final releaseFirst = Completer<void>();
    gateway.beforeSend = (attempt) async {
      if (attempt == 1) {
        firstStarted.complete();
        await releaseFirst.future;
      }
    };
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final firstId = await queue.enqueueUpload(
      name: 'first.bin',
      source: firstSource,
      blockSize: 4096,
      partBlockCount: 2,
    );
    await firstStarted.future;
    var freezeDone = false;
    final freeze = queue.freezeForMigration().whenComplete(() {
      freezeDone = true;
    });
    await Future<void>.delayed(Duration.zero);
    expect(freezeDone, isFalse);

    final secondId = await queue.enqueueUpload(
      name: 'second.bin',
      source: secondSource,
      blockSize: 4096,
      partBlockCount: 2,
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(freezeDone, isFalse);
    expect(gateway.sentPartNumbers, isEmpty);
    final secondWhileFrozen =
        (await harness.db.jobsNow()).firstWhere((row) => row.id == secondId);
    expect(secondWhileFrozen.state, JobState.queued.index);

    releaseFirst.complete();
    await freeze;
    expect(freezeDone, isTrue);
    final rowsAfterFreeze = await harness.db.jobsNow();
    expect(
      rowsAfterFreeze.firstWhere((row) => row.id == firstId).state,
      JobState.paused.index,
    );
    expect(
      rowsAfterFreeze.firstWhere((row) => row.id == secondId).state,
      JobState.queued.index,
    );
    expect(gateway.sentPartNumbers, [1]);

    queue.thaw();
    final rows = await _waitForAllComplete(harness.db, [firstId, secondId]);
    final firstDone = _payload(
      rows.firstWhere((row) => row.id == firstId),
    );
    final secondDone = _payload(
      rows.firstWhere((row) => row.id == secondId),
    );
    expect(await harness.vault.readFileBytes(firstDone.nodeId), firstBytes);
    expect(await harness.vault.readFileBytes(secondDone.nodeId), secondBytes);
  });

  test('flood wait sleep aborted by freezeForMigration does not resend',
      () async {
    final harness = await _openHarness();
    final source =
        _writeSource(harness, 'flood-abort.bin', _patternBytes(4096));
    final gateway = _ControlGateway(harness.gateway)
      ..floodAtAttempt = 1
      ..floodWaitSeconds = 30;
    final queue = TransferQueue(
      db: harness.db,
      vault: harness.vault,
      gateway: gateway,
      stagingRoot: harness.stagingRoot,
      session: harness.session,
      clockFactory: harness.clock,
      maxConcurrentJobs: 1,
      partConcurrency: 1,
    );
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'flood-abort.bin',
      source: source,
      blockSize: 4096,
      partBlockCount: 2,
    );
    for (var i = 0; i < 50 && gateway.sendAttempts < 1; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(gateway.sendAttempts, 1);

    final stopwatch = Stopwatch()..start();
    await queue.freezeForMigration();
    stopwatch.stop();
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 2)));
    expect(gateway.sendAttempts, 1);
    final row = await harness.db.jobById(jobId);
    expect(row?.state, JobState.paused.index);
  });

  test('persisted upload error strips filesystem paths and URIs', () async {
    final harness = await _openHarness();
    final source = _writeSource(harness, 'sanitize.bin', _patternBytes(4096));
    final gateway = _SanitizeFailGateway(harness.gateway);
    final queue = harness.queue(gateway);
    addTearDown(queue.dispose);

    final jobId = await queue.enqueueUpload(
      name: 'sanitize.bin',
      source: source,
      blockSize: 4096,
      partBlockCount: 2,
    );
    final failed = await _waitForJob(
      harness.db,
      jobId,
      (row) => row.state == JobState.failed.index,
    );
    final error = _payload(failed).error!;
    expect(error, isNot(contains('/data/user/0/secret.bin')));
    expect(error, isNot(contains(r'C:\Users\alice\doc.txt')));
    expect(error, isNot(contains('content://com.android.providers/doc/123')));
    expect(error, contains('<path>'));
    expect(error, contains('<uri>'));
  });

  test('finalizeImport defers snapshots and flushes atomically', () async {
    final harness = await _openHarness();
    final pngBytes = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
      0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
      0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
      0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
      0x42, 0x60, 0x82,
    ]);
    final staged = _writeSource(harness, 'staged.png', pngBytes);
    final firstUpload = await uploadFile(
      plaintext: pngBytes,
      fileKey: Uint8List.fromList(List<int>.filled(32, 3)),
      wrappingKey: harness.session.filewrapKey,
      dedupSecret: harness.session.dedupKey,
      blockSize: importBlockSize,
      partBlockCount: importPartBlockCount,
      uploadId: 'u-first-00000001',
      nodeId: '00000000000000000000000000000001',
      gateway: harness.gateway,
      clockFactory: harness.clock,
    );
    final secondUpload = await uploadFile(
      plaintext: _patternBytes(128, 7),
      fileKey: Uint8List.fromList(List<int>.filled(32, 4)),
      wrappingKey: harness.session.filewrapKey,
      dedupSecret: harness.session.dedupKey,
      blockSize: importBlockSize,
      partBlockCount: importPartBlockCount,
      uploadId: 'u-second-0000002',
      nodeId: '00000000000000000000000000000002',
      gateway: harness.gateway,
      clockFactory: harness.clock,
    );

    final firstId = await harness.vault.finalizeImport(
      parentId: null,
      name: 'staged.png',
      version: firstUpload.version,
      parts: firstUpload.parts,
      clock: harness.clock(),
      stagedPlaintext: staged,
      deferSnapshot: true,
    );
    final secondId = await harness.vault.finalizeImport(
      parentId: null,
      name: 'note.bin',
      version: secondUpload.version,
      parts: secondUpload.parts,
      clock: harness.clock(),
      deferSnapshot: true,
    );

    expect(await harness.vault.readFileBytes(firstId), pngBytes);
    expect(await harness.vault.readFileBytes(secondId), _patternBytes(128, 7));
    expect(harness.vault.peekThumbnail(firstId), isNotNull);
    final sync = MetadataSync(
      gateway: harness.metadataGateway,
      metadataKey: harness.session.metadataKey,
      snapshotKey: harness.session.snapshotKey,
      vaultId: harness.session.vaultId,
    );
    expect(await sync.loadLatestSnapshot(), isNull);
    // 2 op messages posted, 0 snapshot messages posted so far.
    expect(await harness.metadataGateway.loadMessages(), hasLength(2));

    await harness.vault.flushPendingSnapshot();
    final snapshot = await sync.loadLatestSnapshot();
    expect(snapshot, isNotNull);
    expect(snapshot!.nodes.map((node) => node.id),
        containsAll([firstId, secondId]));
    expect(await harness.metadataGateway.loadMessages(), hasLength(3));

    // Clean flush is a no-op.
    await harness.vault.flushPendingSnapshot();
    expect(await harness.metadataGateway.loadMessages(), hasLength(3));
  });

  test('queue flushes deferred snapshot on freeze and dispose', () async {
    final harness = await _openHarness();
    final sync = MetadataSync(
      gateway: harness.metadataGateway,
      metadataKey: harness.session.metadataKey,
      snapshotKey: harness.session.snapshotKey,
      vaultId: harness.session.vaultId,
    );
    final first = _writeSource(harness, 'a.bin', _patternBytes(4096, 1));
    final second = _writeSource(harness, 'b.bin', _patternBytes(4096, 2));
    final firstStarted = Completer<void>();
    final releaseFirst = Completer<void>();
    final secondStarted = Completer<void>();
    final releaseSecond = Completer<void>();
    final gateway = _ControlGateway(harness.gateway);
    gateway.beforeSend = (attempt) async {
      if (attempt == 1) {
        firstStarted.complete();
        await releaseFirst.future;
      } else if (attempt == 2) {
        secondStarted.complete();
        await releaseSecond.future;
      }
    };
    final queue = harness.queue(gateway);

    final firstId = await queue.enqueueUpload(
      name: 'a.bin',
      source: first,
      blockSize: 4096,
      partBlockCount: 2,
    );
    await firstStarted.future;
    await queue.enqueueUpload(
      name: 'b.bin',
      source: second,
      blockSize: 4096,
      partBlockCount: 2,
    );
    releaseFirst.complete();
    await _waitForJob(
      harness.db,
      firstId,
      (row) => row.state == JobState.complete.index,
    );
    await secondStarted.future;
    // First job deferred snapshot because the second job was queued.
    expect(await sync.loadLatestSnapshot(), isNull);

    releaseSecond.complete();
    await queue.freezeForMigration();
    final flushed = await sync.loadLatestSnapshot();
    expect(flushed, isNotNull);
    expect(flushed!.nodes.map((node) => node.name), contains('a.bin'));

    await queue.dispose();
  });

  test('deferred snapshot persists across restart and flushes on queue start',
      () async {
    final harness = await _openHarness();
    final upload = await uploadFile(
      plaintext: _patternBytes(256, 5),
      fileKey: Uint8List.fromList(List<int>.filled(32, 8)),
      wrappingKey: harness.session.filewrapKey,
      dedupSecret: harness.session.dedupKey,
      blockSize: importBlockSize,
      partBlockCount: importPartBlockCount,
      uploadId: 'u-restart-000001',
      nodeId: '00000000000000000000000000000011',
      gateway: harness.gateway,
      clockFactory: harness.clock,
    );
    final nodeId = await harness.vault.finalizeImport(
      parentId: null,
      name: 'deferred.bin',
      version: upload.version,
      parts: upload.parts,
      clock: harness.clock(),
      deferSnapshot: true,
    );

    expect(await harness.db.getSetting('vault.pending_snapshot'), '1');
    expect(await harness.vault.hasPendingSnapshot(), isTrue);

    final sync = MetadataSync(
      gateway: harness.metadataGateway,
      metadataKey: harness.session.metadataKey,
      snapshotKey: harness.session.snapshotKey,
      vaultId: harness.session.vaultId,
    );
    expect(await sync.loadLatestSnapshot(), isNull);

    // Simulate process restart with a fresh VaultService and TransferQueue
    // over the same database and metadata gateway.
    final restartedVault = VaultService(
      db: harness.db,
      gateway: harness.gateway,
      metadataGateway: harness.metadataGateway,
      session: harness.session,
      clockFactory: harness.clock,
    );
    expect(await restartedVault.hasPendingSnapshot(), isTrue);

    final restartedQueue = TransferQueue(
      db: harness.db,
      vault: restartedVault,
      gateway: harness.gateway,
      stagingRoot: harness.stagingRoot,
      session: harness.session,
      clockFactory: harness.clock,
      snapshotFlushDelay: const Duration(milliseconds: 20),
    );
    await restartedQueue.start();

    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (await restartedVault.hasPendingSnapshot() &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(await restartedVault.hasPendingSnapshot(), isFalse);
    expect(await harness.db.getSetting('vault.pending_snapshot'), '0');
    final snapshot = await sync.loadLatestSnapshot();
    expect(snapshot, isNotNull);
    expect(snapshot!.nodes.map((node) => node.id), contains(nodeId));

    await restartedQueue.dispose();
  });

  test(
      'failed deferred snapshot flush retries with backoff without failing job',
      () async {
    final harness = await _openHarness();
    final flakyMetadata = _FlakyPostMetadataGateway(harness.metadataGateway);
    final vault = VaultService(
      db: harness.db,
      gateway: harness.gateway,
      metadataGateway: flakyMetadata,
      session: harness.session,
      clockFactory: harness.clock,
    );
    final sync = MetadataSync(
      gateway: harness.metadataGateway,
      metadataKey: harness.session.metadataKey,
      snapshotKey: harness.session.snapshotKey,
      vaultId: harness.session.vaultId,
    );

    final first = _writeSource(harness, 'a.bin', _patternBytes(4096, 1));
    final second = _writeSource(harness, 'b.bin', _patternBytes(4096, 2));
    final firstStarted = Completer<void>();
    final releaseFirst = Completer<void>();
    final secondStarted = Completer<void>();
    final releaseSecond = Completer<void>();
    final gateway = _ControlGateway(harness.gateway);
    gateway.beforeSend = (attempt) async {
      if (attempt == 1) {
        firstStarted.complete();
        await releaseFirst.future;
      } else if (attempt == 2) {
        secondStarted.complete();
        await releaseSecond.future;
      }
    };
    final queue = TransferQueue(
      db: harness.db,
      vault: vault,
      gateway: gateway,
      stagingRoot: harness.stagingRoot,
      session: harness.session,
      clockFactory: harness.clock,
      maxConcurrentJobs: 1,
      partConcurrency: 1,
      snapshotFlushDelay: const Duration(milliseconds: 80),
    );
    try {
      final firstId = await queue.enqueueUpload(
        name: 'a.bin',
        source: first,
        blockSize: 4096,
        partBlockCount: 2,
      );
      await firstStarted.future;
      final secondId = await queue.enqueueUpload(
        name: 'b.bin',
        source: second,
        blockSize: 4096,
        partBlockCount: 2,
      );

      releaseFirst.complete();
      await _waitForJob(
        harness.db,
        firstId,
        (row) => row.state == JobState.complete.index,
      );
      await secondStarted.future;
      expect(await vault.hasPendingSnapshot(), isTrue);

      // Arm failure for the next two snapshot flush attempts, then cancel and
      // release the second job so the queue becomes idle and flushes.
      flakyMetadata.failNextPosts = 2;
      final cancelFuture = queue.cancel(secondId);
      releaseSecond.complete();
      await cancelFuture;

      // Wait for the first failure and verify the obligation and completed job
      // stay intact while retry backoff runs.
      final failDeadline = DateTime.now().add(const Duration(seconds: 5));
      while (flakyMetadata.failedPostCount < 1 &&
          DateTime.now().isBefore(failDeadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(await vault.hasPendingSnapshot(), isTrue);
      expect(await harness.db.getSetting('vault.pending_snapshot'), '1');
      expect(
        (await harness.db.jobById(firstId))?.state,
        JobState.complete.index,
      );

      // Wait until the queue has retried and finally succeeded.
      final successDeadline = DateTime.now().add(const Duration(seconds: 5));
      while (await vault.hasPendingSnapshot() &&
          DateTime.now().isBefore(successDeadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(flakyMetadata.failedPostCount, 2);
      expect(flakyMetadata.attemptTimes, hasLength(3));
      expect(await vault.hasPendingSnapshot(), isFalse);
      expect(await harness.db.getSetting('vault.pending_snapshot'), '0');
      final firstRow = await harness.db.jobById(firstId);
      expect(firstRow?.state, JobState.complete.index);
      final flushed = await sync.loadLatestSnapshot();
      expect(flushed, isNotNull);
      expect(flushed!.nodes.map((node) => node.name), contains('a.bin'));
    } finally {
      if (!releaseFirst.isCompleted) releaseFirst.complete();
      if (!releaseSecond.isCompleted) releaseSecond.complete();
      await queue.dispose();
    }
  });

  test('dispose waits for in-flight start before deciding snapshot flush',
      () async {
    final harness = await _openHarness();
    final upload = await uploadFile(
      plaintext: _patternBytes(256, 9),
      fileKey: Uint8List.fromList(List<int>.filled(32, 10)),
      wrappingKey: harness.session.filewrapKey,
      dedupSecret: harness.session.dedupKey,
      blockSize: importBlockSize,
      partBlockCount: importPartBlockCount,
      uploadId: 'u-dispose-start-001',
      nodeId: '00000000000000000000000000000022',
      gateway: harness.gateway,
      clockFactory: harness.clock,
    );
    final entered = Completer<void>();
    final release = Completer<void>();
    final vault = _GatedPendingSnapshotVault(
      db: harness.db,
      gateway: harness.gateway,
      metadataGateway: harness.metadataGateway,
      session: harness.session,
      clockFactory: harness.clock,
      entered: entered,
      release: release,
    );
    final nodeId = await vault.finalizeImport(
      parentId: null,
      name: 'dispose-race.bin',
      version: upload.version,
      parts: upload.parts,
      clock: harness.clock(),
      deferSnapshot: true,
    );
    final sync = MetadataSync(
      gateway: harness.metadataGateway,
      metadataKey: harness.session.metadataKey,
      snapshotKey: harness.session.snapshotKey,
      vaultId: harness.session.vaultId,
    );
    final queue = TransferQueue(
      db: harness.db,
      vault: vault,
      gateway: harness.gateway,
      stagingRoot: harness.stagingRoot,
      session: harness.session,
      clockFactory: harness.clock,
      snapshotFlushDelay: const Duration(milliseconds: 20),
    );
    final startFuture = queue.start();
    await entered.future;
    final disposeFuture = queue.dispose();
    await pumpEventQueue();
    release.complete();

    await disposeFuture;
    await startFuture;

    expect(await vault.hasPendingSnapshot(), isFalse);
    expect(await harness.db.getSetting('vault.pending_snapshot'), '0');
    final snapshot = await sync.loadLatestSnapshot();
    expect(snapshot, isNotNull);
    expect(snapshot!.nodes.map((node) => node.id), contains(nodeId));
  });
}

class _GatedPendingSnapshotVault extends VaultService {
  _GatedPendingSnapshotVault({
    required super.db,
    required super.gateway,
    required super.metadataGateway,
    required super.session,
    required super.clockFactory,
    required this.entered,
    required this.release,
  });

  final Completer<void> entered;
  final Completer<void> release;
  bool _gatedOnce = true;

  @override
  Future<bool> hasPendingSnapshot() async {
    if (_gatedOnce) {
      _gatedOnce = false;
      if (!entered.isCompleted) entered.complete();
      await release.future;
    }
    return super.hasPendingSnapshot();
  }
}

class _FlakyPostMetadataGateway implements MutableMetadataGateway {
  _FlakyPostMetadataGateway(this._inner);

  final MutableMetadataGateway _inner;
  int failNextPosts = 0;
  int failedPostCount = 0;
  final List<DateTime> attemptTimes = [];

  @override
  Future<void> postMessage(List<int> bytes) async {
    if (failNextPosts > 0) {
      attemptTimes.add(DateTime.now());
      failNextPosts--;
      failedPostCount++;
      throw const FileSystemException('injected snapshot post failure');
    }
    if (failedPostCount > 0) {
      attemptTimes.add(DateTime.now());
    }
    await _inner.postMessage(bytes);
  }

  @override
  Future<List<Uint8List>> loadMessages() => _inner.loadMessages();

  @override
  Future<List<StoredMetadataMessage>> loadStoredMessages() =>
      _inner.loadStoredMessages();

  @override
  Future<void> deleteMessages(Iterable<String> ids) =>
      _inner.deleteMessages(ids);
}

class _SanitizeFailGateway implements TelegramGateway {
  _SanitizeFailGateway(this._inner);

  final TelegramGateway _inner;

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
    throw const GatewayFailure(
      r'open failed /data/user/0/secret.bin and C:\Users\alice\doc.txt '
      'from content://com.android.providers/doc/123',
    );
  }
}
