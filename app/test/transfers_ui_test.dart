import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/main.dart';
import 'package:orbit/telegram_gateway/gateway.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/transfers/transfer_queue.dart';
import 'package:orbit/transfers/transfer_ui.dart';
import 'package:orbit/ui/format.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/recovery_phrase.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:path/path.dart' as p;

class _SlowGateway implements TelegramGateway {
  _SlowGateway(this.inner);

  final TelegramGateway inner;
  int attempts = 0;
  int? failAtAttempt;
  Future<void> Function(int attempt)? beforeSend;
  final List<String> uploadOrder = [];

  @override
  Future<String> createVaultChannel() => inner.createVaultChannel();

  @override
  Future<int> captionLengthMax() => inner.captionLengthMax();

  @override
  Future<List<PartRef>> listPartRefs(String uploadId) =>
      inner.listPartRefs(uploadId);

  @override
  Future<Uint8List> downloadRange(String remoteFileId, int offset, int limit) =>
      inner.downloadRange(remoteFileId, offset, limit);

  @override
  Future<PartRef> sendPart(
    String uploadId,
    int partNumber,
    int partCount,
    List<int> bytes,
  ) async {
    final attempt = ++attempts;
    if (!uploadOrder.contains(uploadId)) uploadOrder.add(uploadId);
    await beforeSend?.call(attempt);
    if (attempt == failAtAttempt) {
      failAtAttempt = null;
      throw const GatewayFailure('injected transfer failure');
    }
    return inner.sendPart(uploadId, partNumber, partCount, bytes);
  }
}

class _Ui {
  const _Ui({
    required this.root,
    required this.db,
    required this.slow,
    required this.service,
    required this.queue,
    required this.app,
  });

  final Directory root;
  final OrbitDatabase db;
  final _SlowGateway slow;
  final VaultService service;
  final TransferQueue queue;
  final Widget app;
}

Future<_Ui> _createUi(WidgetTester tester) async {
  tester.view.physicalSize = const Size(600, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final root = Directory.systemTemp.createTempSync('orbit-transfers-ui-');
  addTearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  final store = InMemorySecretStore();
  final key = generateMasterKey(random: Random(23));
  await store.writeMasterKey(key);
  final session = VaultSession.fromMasterKey(key);
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final gateway = await LocalGateway.open(root);
  final metadata = LocalMetadataGateway(root);
  var tick = 0;
  HybridClock clock() {
    tick++;
    return HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'transfers-ui-test',
    );
  }

  final slow = _SlowGateway(gateway);
  final stagingRoot = Directory(
    p.join(root.path, 'orbit', session.vaultId, 'staging'),
  );
  final service = VaultService(
    db: db,
    gateway: slow,
    metadataGateway: metadata,
    session: session,
    clockFactory: clock,
    appDirectory: root,
  );
  final queue = TransferQueue(
    db: db,
    vault: service,
    gateway: slow,
    stagingRoot: stagingRoot,
    session: session,
    clockFactory: clock,
    maxConcurrentJobs: 1,
    partConcurrency: 1,
  );
  await tester.runAsync(() async {
    await queue.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  addTearDown(() {
    unawaited(queue.dispose());
  });
  final app = ProviderScope(
    overrides: [
      secretStoreProvider.overrideWithValue(store),
      databaseProvider.overrideWithValue(db),
      vaultSessionProvider.overrideWith((ref) => session),
      telegramGatewayProvider.overrideWithValue(slow),
      metadataGatewayProvider.overrideWithValue(metadata),
      appDirectoryProvider.overrideWithValue(root),
      vaultServiceProvider.overrideWithValue(service),
      transferQueueProvider.overrideWithValue(queue),
      deviceClockProvider.overrideWithValue(clock),
    ],
    child: const OrbitApp(),
  );
  return _Ui(
    root: root,
    db: db,
    slow: slow,
    service: service,
    queue: queue,
    app: app,
  );
}

Future<void> _pumpUi(WidgetTester tester, _Ui ui) async {
  await tester.pumpWidget(ui.app);
  await tester.pumpAndSettle();
}

Uint8List _patternBytes(int length, [int seed = 1]) => Uint8List.fromList(
      List<int>.generate(length, (i) => (i * 31 + seed) & 0xff),
    );

Future<String> _enqueue(
  WidgetTester tester,
  _Ui ui,
  String name,
  List<int> bytes,
) async {
  final file = File(p.join(ui.root.path, name));
  file.writeAsBytesSync(bytes, flush: true);
  late String jobId;
  await tester.runAsync(() async {
    jobId = await ui.queue.enqueueUpload(
      name: name,
      source: file,
      blockSize: 4096,
      partBlockCount: 2,
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  return jobId;
}

UploadJob _payload(JobRow row) {
  final decoded = jsonDecode(row.payload);
  return UploadJob.fromJson(decoded as Map<String, dynamic>);
}

/// Drives real file and gateway work in short slices, then pumps the widget
/// tree so fake-async drift streams and controls observe each step.
Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (true) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    if (condition()) return;
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for widget state');
    }
  }
}

Future<void> _settleReal(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 30)),
  );
  await tester.pump();
}

Future<JobRow> _jobNow(
  WidgetTester tester,
  OrbitDatabase db,
  String jobId,
) async {
  final rows = await tester.runAsync(() => db.jobsNow());
  return rows!.firstWhere((row) => row.id == jobId);
}

Future<void> _stopUi(WidgetTester tester, _Ui ui) async {
  var disposed = false;
  unawaited(ui.queue.dispose().whenComplete(() => disposed = true));
  await _pumpUntil(tester, () => disposed);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  test('part map caps segments at 40 and merges parts', () {
    const payload = UploadJob(
      id: 'job-50',
      nodeId: 'node-50',
      uploadId: 'upload-50',
      parentId: null,
      name: 'many.bin',
      size: 100,
      blockSize: 1,
      partBlockCount: 1,
      totalBlocks: 50,
      wrappedFileKey: 'a2V5',
      partsDone: 25,
    );
    final row = JobRow(
      id: 'job-50',
      kind: uploadJobKind,
      state: JobState.active.index,
      payload: jsonEncode(payload.toJson()),
      attempts: 0,
      nextRunAt: 0,
      createdAt: 1,
      updatedAt: 1,
    );
    final view = transferJobFromRow(row)!;
    final segments = partSegmentStates(view);
    expect(view.job.partCount, 50);
    expect(segments, hasLength(40));
    expect(segments.where((s) => s == PartSegmentState.done), hasLength(20));
    expect(segments[20], PartSegmentState.current);
    expect(segments.skip(21), everyElement(PartSegmentState.pending));
  });

  testWidgets('running upload appears in Transfers and completes byte exact',
      (tester) async {
    final ui = await _createUi(tester);
    final firstGate = Completer<void>();
    final secondGate = Completer<void>();
    ui.slow.beforeSend = (attempt) async {
      if (attempt == 1) await firstGate.future;
      if (attempt == 2) await secondGate.future;
    };
    final bytes = _patternBytes(32 * 1024, 3);
    final jobId = await _enqueue(tester, ui, 'movie.bin', bytes);
    await _pumpUi(tester, ui);
    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    await _pumpUntil(
      tester,
      () => find.text('Uploading').evaluate().isNotEmpty,
    );
    expect(find.text('movie.bin'), findsOneWidget);
    expect(find.text('0 of 4 parts'), findsOneWidget);
    expect(find.text('Uploading'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(ValueKey('transfer-speed-$jobId'))).data,
      'Estimating',
    );

    firstGate.complete();
    await _pumpUntil(
      tester,
      () => find.text('1 of 4 parts').evaluate().isNotEmpty,
    );
    await _settleReal(tester);
    await tester.pumpAndSettle();
    expect(find.text('1 of 4 parts'), findsOneWidget);
    final progressed = await _jobNow(tester, ui.db, jobId);
    final payload = _payload(progressed);
    expect(
      find.text(
        '${formatBytes(payload.bytesDone)} of '
        '${formatBytes(payload.bytesTotal)}',
      ),
      findsOneWidget,
    );
    final speed = tester
        .widget<Text>(find.byKey(ValueKey('transfer-speed-$jobId')))
        .data!;
    expect(speed, isNot('Estimating'));
    expect(speed, contains('/s'));
    expect(speed, contains('left'));

    secondGate.complete();
    await _pumpUntil(
      tester,
      () => find.text('Complete').evaluate().isNotEmpty,
    );
    await _settleReal(tester);
    await tester.pumpAndSettle();
    expect(find.text('movie.bin'), findsOneWidget);
    expect(find.text('Complete'), findsOneWidget);
    expect(find.text('4 of 4 parts'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.byKey(ValueKey('transfer-pause-$jobId')), findsNothing);
    expect(find.byKey(ValueKey('transfer-cancel-$jobId')), findsNothing);

    final done = await _jobNow(tester, ui.db, jobId);
    final doneJob = _payload(done);
    final nodes = await tester.runAsync(() => ui.service.childrenOf(null));
    final node = nodes!.singleWhere((row) => row.name == 'movie.bin');
    expect(node.id, doneJob.nodeId);
    final stored = await tester.runAsync(
      () => ui.service.readFileBytes(node.id),
    );
    expect(stored, bytes);
    await _stopUi(tester, ui);
  });

  testWidgets('pause and resume controls update job state', (tester) async {
    final ui = await _createUi(tester);
    final gate = Completer<void>();
    ui.slow.beforeSend = (attempt) async {
      if (attempt == 2) await gate.future;
    };
    final bytes = _patternBytes(32 * 1024, 5);
    final jobId = await _enqueue(tester, ui, 'pause.bin', bytes);
    await _pumpUi(tester, ui);
    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    await _pumpUntil(
      tester,
      () => find.text('1 of 4 parts').evaluate().isNotEmpty,
    );
    expect(find.text('pause.bin'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('transfer-pause-$jobId')));
    await tester.pump();
    gate.complete();
    await _pumpUntil(
      tester,
      () => find.text('Paused').evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);
    expect(find.byKey(ValueKey('transfer-resume-$jobId')), findsOneWidget);
    expect(find.byKey(ValueKey('transfer-pause-$jobId')), findsNothing);
    expect((await _jobNow(tester, ui.db, jobId)).state, JobState.paused.index);

    await tester.tap(find.byKey(const ValueKey('transfers-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('transfer-pill')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('transfer-resume-$jobId')));
    await tester.pump();
    await _pumpUntil(
      tester,
      () => find.text('Complete').evaluate().isNotEmpty,
    );
    await _settleReal(tester);
    await tester.pumpAndSettle();
    expect(find.text('Complete'), findsOneWidget);
    final done = await _jobNow(tester, ui.db, jobId);
    final stored = await tester.runAsync(
      () => ui.service.readFileBytes(_payload(done).nodeId),
    );
    expect(stored, bytes);
    await _stopUi(tester, ui);
  });

  testWidgets('pause shows pending feedback before a blocked part finishes',
      (tester) async {
    final ui = await _createUi(tester);
    final gate = Completer<void>();
    ui.slow.beforeSend = (attempt) async {
      if (attempt == 1) await gate.future;
    };
    final jobId = await _enqueue(
      tester,
      ui,
      'pending-pause.bin',
      _patternBytes(32 * 1024, 21),
    );
    await _pumpUi(tester, ui);
    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    await _pumpUntil(
      tester,
      () => find.text('Uploading').evaluate().isNotEmpty,
    );

    await tester.tap(find.byKey(ValueKey('transfer-pause-$jobId')));
    await tester.pump();
    expect(find.text('Pausing…'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(ValueKey('transfer-pause-$jobId')),
          )
          .onPressed,
      isNull,
    );

    gate.complete();
    await _pumpUntil(
      tester,
      () => find.text('Paused').evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(find.text('Pausing…'), findsNothing);
    expect((await _jobNow(tester, ui.db, jobId)).state, JobState.paused.index);
    await _stopUi(tester, ui);
  });

  testWidgets('cancel shows pending feedback before a blocked part finishes',
      (tester) async {
    final ui = await _createUi(tester);
    final gate = Completer<void>();
    ui.slow.beforeSend = (attempt) async {
      if (attempt == 1) await gate.future;
    };
    final jobId = await _enqueue(
      tester,
      ui,
      'pending-cancel.bin',
      _patternBytes(32 * 1024, 23),
    );
    await _pumpUi(tester, ui);
    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    await _pumpUntil(
      tester,
      () => find.text('Uploading').evaluate().isNotEmpty,
    );

    await tester.tap(find.byKey(ValueKey('transfer-cancel-$jobId')));
    await tester.pumpAndSettle();
    expect(find.text('Cancel upload?'), findsOneWidget);
    await tester.tap(
      find.byKey(ValueKey('transfer-cancel-confirm-$jobId')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('Cancelling…'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(
            find.byKey(ValueKey('transfer-cancel-$jobId')),
          )
          .onPressed,
      isNull,
    );

    gate.complete();
    await _pumpUntil(
      tester,
      () => find.text('Nothing in transit').evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(find.text('Cancelling…'), findsNothing);
    expect(
      (await _jobNow(tester, ui.db, jobId)).state,
      JobState.cancelled.index,
    );
    await _stopUi(tester, ui);
  });

  testWidgets('failed job shows its error and retries through the UI',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final ui = await _createUi(tester);
    ui.slow.failAtAttempt = 1;
    final bytes = _patternBytes(32 * 1024, 7);
    final jobId = await _enqueue(tester, ui, 'retry.bin', bytes);
    await _pumpUi(tester, ui);
    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    await _pumpUntil(
      tester,
      () => find.text('Failed').evaluate().isNotEmpty,
    );
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('injected transfer failure'), findsOneWidget);
    expect(find.byKey(ValueKey('transfer-retry-$jobId')), findsOneWidget);
    expect(find.byKey(ValueKey('transfer-cancel-$jobId')), findsOneWidget);
    expect(find.bySemanticsLabel('Retry upload of retry.bin'), findsOneWidget);
    expect(find.bySemanticsLabel('Cancel upload of retry.bin'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(ValueKey('transfer-retry-$jobId'))).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byKey(ValueKey('transfer-cancel-$jobId'))).height,
      greaterThanOrEqualTo(48),
    );

    await tester.tap(find.byKey(ValueKey('transfer-retry-$jobId')));
    await tester.pump();
    await _pumpUntil(
      tester,
      () => find.text('Complete').evaluate().isNotEmpty,
    );
    await _settleReal(tester);
    await tester.pumpAndSettle();
    expect(find.text('Complete'), findsOneWidget);
    final done = await _jobNow(tester, ui.db, jobId);
    expect(done.state, JobState.complete.index);
    final stored = await tester.runAsync(
      () => ui.service.readFileBytes(_payload(done).nodeId),
    );
    expect(stored, bytes);
    semantics.dispose();
    await _stopUi(tester, ui);
  });

  testWidgets('cancel control marks job cancelled and removes it',
      (tester) async {
    final ui = await _createUi(tester);
    final gate = Completer<void>();
    ui.slow.beforeSend = (attempt) async {
      if (attempt == 1) await gate.future;
    };
    final jobId = await _enqueue(
      tester,
      ui,
      'cancel.bin',
      _patternBytes(32 * 1024, 9),
    );
    await _pumpUi(tester, ui);
    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    await _pumpUntil(
      tester,
      () =>
          find.text('cancel.bin').evaluate().isNotEmpty &&
          find.text('Uploading').evaluate().isNotEmpty,
    );
    expect(find.text('cancel.bin'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('transfer-cancel-$jobId')));
    await tester.pumpAndSettle();
    expect(find.text('Cancel upload?'), findsOneWidget);
    await tester.tap(
      find.byKey(ValueKey('transfer-cancel-confirm-$jobId')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    gate.complete();
    await _pumpUntil(
      tester,
      () => find.text('Nothing in transit').evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(
        (await _jobNow(tester, ui.db, jobId)).state, JobState.cancelled.index);
    expect(find.text('cancel.bin'), findsNothing);
    final nodes = await tester.runAsync(() => ui.service.childrenOf(null));
    expect(nodes, isEmpty);
    await _stopUi(tester, ui);
  });

  testWidgets('prioritize control reorders queued jobs', (tester) async {
    final ui = await _createUi(tester);
    final gate = Completer<void>();
    ui.slow.beforeSend = (attempt) async {
      if (attempt == 1) await gate.future;
    };
    final idA =
        await _enqueue(tester, ui, 'a.bin', _patternBytes(8 * 1024, 11));
    final idB =
        await _enqueue(tester, ui, 'b.bin', _patternBytes(8 * 1024, 13));
    final idC =
        await _enqueue(tester, ui, 'c.bin', _patternBytes(8 * 1024, 15));
    await _pumpUi(tester, ui);

    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    await _pumpUntil(
      tester,
      () => find.text('Waiting').evaluate().length == 2,
    );
    double cardTop(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('transfer-job-$id'))).dy;
    expect(cardTop(idB), lessThan(cardTop(idC)));

    await tester.tap(find.byKey(ValueKey('transfer-prioritize-$idC')));
    await tester.pump();
    await _pumpUntil(
      tester,
      () =>
          find.byKey(ValueKey('transfer-job-$idC')).evaluate().isNotEmpty &&
          cardTop(idC) < cardTop(idB),
    );
    await tester.pumpAndSettle();
    expect(cardTop(idC), lessThan(cardTop(idB)));
    final priorityB = _payload(await _jobNow(tester, ui.db, idB)).priority;
    final priorityC = _payload(await _jobNow(tester, ui.db, idC)).priority;
    expect(priorityC, greaterThan(priorityB));

    gate.complete();
    await _pumpUntil(
      tester,
      () => find.text('Complete').evaluate().length == 3,
    );
    await _settleReal(tester);
    await tester.pumpAndSettle();
    final uploadIds = <String, String>{};
    for (final id in [idA, idB, idC]) {
      uploadIds[id] = _payload(await _jobNow(tester, ui.db, id)).uploadId;
    }
    expect(
      ui.slow.uploadOrder,
      [uploadIds[idA], uploadIds[idC], uploadIds[idB]],
    );
    await _stopUi(tester, ui);
  });

  testWidgets('progress pill shows active work, opens Transfers, then hides',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final ui = await _createUi(tester);
    final gate = Completer<void>();
    ui.slow.beforeSend = (attempt) async {
      if (attempt == 2) await gate.future;
    };
    final idA = await _enqueue(
      tester,
      ui,
      'one.bin',
      _patternBytes(32 * 1024, 17),
    );
    final idB = await _enqueue(
      tester,
      ui,
      'two.bin',
      _patternBytes(32 * 1024, 19),
    );
    await _pumpUi(tester, ui);

    await _pumpUntil(
      tester,
      () => find.text('Uploading 2 files · 13%').evaluate().isNotEmpty,
    );
    final pill = find.byKey(const ValueKey('transfer-pill'));
    expect(pill, findsOneWidget);
    expect(find.text('Uploading 2 files · 13%'), findsOneWidget);
    expect(find.bySemanticsLabel('Uploading 2 files · 13%'), findsOneWidget);
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(48));

    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('transfer-pill')), findsNothing);
    expect(find.text('one.bin'), findsOneWidget);
    expect(find.text('two.bin'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('transfers-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('transfer-pill')), findsOneWidget);

    gate.complete();
    await _pumpUntil(
      tester,
      () => find.byKey(const ValueKey('transfer-pill')).evaluate().isEmpty,
    );
    await _settleReal(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('transfer-pill')), findsNothing);
    expect(find.textContaining('Uploading'), findsNothing);
    final rows = await tester.runAsync(() => ui.db.jobsNow());
    expect(
      rows!
          .where((row) => row.id == idA || row.id == idB)
          .every((row) => row.state == JobState.complete.index),
      isTrue,
    );
    semantics.dispose();
    await _stopUi(tester, ui);
  });

  testWidgets('empty transfers state browses the library', (tester) async {
    final ui = await _createUi(tester);
    await _pumpUi(tester, ui);
    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing in transit'), findsOneWidget);
    expect(find.text('Browse library'), findsOneWidget);

    await tester.tap(find.text('Browse library'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    await _stopUi(tester, ui);
  });

  testWidgets('paired transfer action buttons fit at 200 percent text scale',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final ui = await _createUi(tester);
    tester.view.physicalSize = const Size(360, 800);
    ui.slow.failAtAttempt = 1;
    final id = await _enqueue(
      tester,
      ui,
      'big.bin',
      _patternBytes(32 * 1024, 9),
    );
    await _pumpUi(tester, ui);

    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    await _pumpUntil(
      tester,
      () => find.byKey(ValueKey('transfer-retry-$id')).evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(ValueKey('transfer-retry-$id')), findsOneWidget);
    expect(find.byKey(ValueKey('transfer-cancel-$id')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _stopUi(tester, ui);
  });
}
