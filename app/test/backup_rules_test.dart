import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/main.dart';
import 'package:orbit/settings/backup_rules.dart';
import 'package:orbit/telegram_gateway/gateway.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/transfers/transfer_queue.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:path/path.dart' as p;

import 'ui_harness.dart';

void main() {
  group('BackupRules JSON', () {
    test('defaults when fields are missing or input is empty', () {
      expect(BackupRules.fromJson({}), const BackupRules());
      expect(BackupRules.decode(null), const BackupRules());
      expect(BackupRules.decode(''), const BackupRules());
      expect(BackupRules.decode('{}'), const BackupRules());
      expect(BackupRules.decode('not json'), const BackupRules());
      expect(BackupRules.decode('[1,2]'), const BackupRules());
    });

    test('round trips every field', () {
      const rules = BackupRules(
        wifiOnly: true,
        chargingOnly: true,
        cameraFolderPath: '/photos/camera',
      );
      expect(BackupRules.decode(rules.encode()), rules);
      expect(
        BackupRules.fromJson(rules.toJson()),
        rules,
      );
    });

    test('copyWith can clear the camera folder', () {
      const rules = BackupRules(cameraFolderPath: '/photos');
      expect(rules.copyWith(cameraFolderPath: null).cameraFolderPath, isNull);
      expect(rules.copyWith(wifiOnly: true).cameraFolderPath, '/photos');
    });
  });

  group('BackupRulesStore', () {
    test('persists through the settings table across store instances',
        () async {
      final db = OrbitDatabase.memory();
      addTearDown(db.close);
      final store = BackupRulesStore(db);
      expect(await store.load(), const BackupRules());

      const saved = BackupRules(
        wifiOnly: true,
        cameraFolderPath: '/dcim',
      );
      await store.save(saved);
      expect(await BackupRulesStore(db).load(), saved);
    });

    test('watch emits saved rules', () async {
      final db = OrbitDatabase.memory();
      addTearDown(db.close);
      final store = BackupRulesStore(db);
      final emitted = store.watch().firstWhere((r) => r.wifiOnly);
      await store.save(const BackupRules(wifiOnly: true));
      expect(await emitted, const BackupRules(wifiOnly: true));
    });
  });

  group('platformBackupBlockReason', () {
    test('disabled rules stay open even when plugin checks fail', () async {
      var calls = 0;
      final reason = await platformBackupBlockReason(
        const BackupRules(),
        checkConnectivity: () async {
          calls++;
          throw StateError('no plugin');
        },
        batteryState: () async {
          calls++;
          throw StateError('no plugin');
        },
      );
      expect(reason, isNull);
      expect(calls, 0);
    });

    test('wifiOnly requires a wifi result and fails closed on errors',
        () async {
      const rules = BackupRules(wifiOnly: true);
      expect(
        await platformBackupBlockReason(
          rules,
          checkConnectivity: () async => [ConnectivityResult.mobile],
        ),
        'Waiting for Wi-Fi.',
      );
      expect(
        await platformBackupBlockReason(
          rules,
          checkConnectivity: () async => [ConnectivityResult.none],
        ),
        'Waiting for Wi-Fi.',
      );
      expect(
        await platformBackupBlockReason(
          rules,
          checkConnectivity: () async {
            throw StateError('down');
          },
        ),
        'Waiting for Wi-Fi.',
      );
      expect(
        await platformBackupBlockReason(
          rules,
          checkConnectivity: () async =>
              [ConnectivityResult.wifi, ConnectivityResult.mobile],
        ),
        isNull,
      );
    });

    test('chargingOnly requires charging or full and fails closed', () async {
      const rules = BackupRules(chargingOnly: true);
      expect(
        await platformBackupBlockReason(
          rules,
          batteryState: () async => BatteryState.discharging,
        ),
        'Waiting for charging.',
      );
      expect(
        await platformBackupBlockReason(
          rules,
          batteryState: () async {
            throw StateError('down');
          },
        ),
        'Waiting for charging.',
      );
      expect(
        await platformBackupBlockReason(
          rules,
          batteryState: () async => BatteryState.charging,
        ),
        isNull,
      );
      expect(
        await platformBackupBlockReason(
          rules,
          batteryState: () async => BatteryState.full,
        ),
        isNull,
      );
    });

    test('disabled wifi rule ignores a missing wifi connection', () async {
      expect(
        await platformBackupBlockReason(
          const BackupRules(chargingOnly: true),
          checkConnectivity: () async => [ConnectivityResult.mobile],
          batteryState: () async => BatteryState.charging,
        ),
        isNull,
      );
    });
  });

  group('BackupScanner', () {
    test('finds media to depth 3, filters others, handles missing dir',
        () async {
      final db = OrbitDatabase.memory();
      addTearDown(db.close);
      final root = Directory.systemTemp.createTempSync('orbit-scan-');
      addTearDown(() => root.deleteSync(recursive: true));
      File media(String rel) {
        final file = File(p.join(root.path, rel));
        file.parent.createSync(recursive: true);
        file.writeAsBytesSync([1, 2, 3], flush: true);
        return file;
      }

      final atRoot = media('a.jpg');
      final depth1 = media(p.join('sub', 'b.PNG'));
      final depth2 = media(p.join('sub', 'd1', 'c.mp4'));
      final depth3 = media(p.join('sub', 'd1', 'd2', 'd.mov'));
      media(p.join('sub', 'd1', 'd2', 'd3', 'deep.jpg'));
      media('notes.txt');
      media(p.join('sub', 'song.mp3'));

      final scanner = BackupScanner(db);
      final found = await scanner.scan(root.path);
      expect(
        found.map((f) => f.path).toSet(),
        {atRoot.path, depth1.path, depth2.path, depth3.path},
      );
      expect(await scanner.scan(p.join(root.path, 'missing')), isEmpty);
      expect(await scanner.scan(atRoot.path), isEmpty);
    });

    test('skips seen files and finds changed or new files again', () async {
      final db = OrbitDatabase.memory();
      addTearDown(db.close);
      final root = Directory.systemTemp.createTempSync('orbit-scan-seen-');
      addTearDown(() => root.deleteSync(recursive: true));
      final file = File(p.join(root.path, 'one.jpg'));
      file.writeAsBytesSync([1], flush: true);

      final scanner = BackupScanner(db);
      final first = await scanner.scan(root.path);
      expect(first, hasLength(1));
      await scanner.markSeenAll(first);
      expect(await scanner.scan(root.path), isEmpty);

      file.writeAsBytesSync([1, 2, 3, 4], flush: true);
      await file.setLastModified(
        DateTime.fromMillisecondsSinceEpoch(
          first.single.modifiedMillis + 60000,
          isUtc: true,
        ),
      );
      expect(await scanner.scan(root.path), hasLength(1));
    });

    test('seen set is capped at the newest 5000 entries', () async {
      final db = OrbitDatabase.memory();
      addTearDown(db.close);
      final scanner = BackupScanner(db);
      await scanner.markSeenAll([
        for (var i = 0; i <= maxCameraSeenEntries; i++)
          ScannedCameraFile(
            file: File('/camera/photo-$i.jpg'),
            size: 1,
            modifiedMillis: i,
          ),
      ]);

      final raw = await readSetting(db, cameraSeenSettingsKey);
      final decoded = jsonDecode(raw!) as List;
      expect(decoded, hasLength(maxCameraSeenEntries));

      final seen = await scanner.loadSeen();
      final keys = {for (final e in seen) e.key};
      expect(
        keys,
        contains(
          ScannedCameraFile(
            file: File('/camera/photo-$maxCameraSeenEntries.jpg'),
            size: 1,
            modifiedMillis: maxCameraSeenEntries,
          ).key,
        ),
      );
      expect(
        keys,
        isNot(contains(
          ScannedCameraFile(
            file: File('/camera/photo-0.jpg'),
            size: 1,
            modifiedMillis: 0,
          ).key,
        )),
      );
    });

    test('importer marks seen only after a successful enqueue', () async {
      final db = OrbitDatabase.memory();
      addTearDown(db.close);
      final root = Directory.systemTemp.createTempSync('orbit-import-');
      addTearDown(() => root.deleteSync(recursive: true));
      for (final name in ['good.jpg', 'bad.jpg']) {
        File(p.join(root.path, name)).writeAsBytesSync([1], flush: true);
      }
      final scanner = BackupScanner(db);
      final enqueued = <String>[];
      final importer = CameraBackupImporter(
        scanner: scanner,
        enqueue: (file, name) async {
          if (name == 'bad.jpg') throw StateError('staging failed');
          enqueued.add(name);
          return 'job-$name';
        },
      );

      expect(await importer.importNew(root.path), 1);
      expect(enqueued, ['good.jpg']);
      final remaining = await scanner.scan(root.path);
      expect(remaining.map((f) => f.name), ['bad.jpg']);
    });
  });

  group('TransferQueue backup gate', () {
    test('blocks job start in queued state, then resumes when open', () async {
      final harness = await _openGateHarness();
      var allowed = false;
      const reason = 'Waiting for Wi-Fi.';
      final gateway = _ControlGateway(harness.gateway);
      final queue = harness.gatedQueue(
        gateway,
        canRunWorker: () async => allowed,
        waitReason: () => reason,
      );
      addTearDown(queue.dispose);
      final source =
          _writeSource(harness, 'gated.bin', _patternBytes(32 * 1024));

      final jobId = await queue.enqueueUpload(
        name: 'gated.bin',
        source: source,
        blockSize: 4096,
        partBlockCount: 2,
      );
      final waiting = await _waitForJob(
        harness.db,
        jobId,
        (row) =>
            row.state == JobState.queued.index &&
            _payload(row).waitReason == reason,
      );
      expect(waiting.state, JobState.queued.index);
      expect(gateway.sentPartNumbers, isEmpty);
      expect(harness.sleeps, contains(backupGatePollInterval));

      allowed = true;
      final done = await _waitForJob(
        harness.db,
        jobId,
        (row) => row.state == JobState.complete.index,
      );
      expect(_payload(done).waitReason, isNull);
      expect(gateway.sentPartNumbers, [1, 2, 3, 4]);
    });

    test('gate closing mid-upload pauses sending, not the job', () async {
      final harness = await _openGateHarness();
      var allowed = true;
      const reason = 'Waiting for charging.';
      final gateway = _ControlGateway(harness.gateway);
      gateway.afterSend = (attempt) async {
        if (attempt == 1) allowed = false;
      };
      final queue = harness.gatedQueue(
        gateway,
        canRunWorker: () async => allowed,
        waitReason: () => reason,
      );
      addTearDown(queue.dispose);
      final source =
          _writeSource(harness, 'mid.bin', _patternBytes(32 * 1024, 7));

      final jobId = await queue.enqueueUpload(
        name: 'mid.bin',
        source: source,
        blockSize: 4096,
        partBlockCount: 2,
      );
      await _waitForJob(
        harness.db,
        jobId,
        (row) =>
            row.state == JobState.queued.index &&
            _payload(row).waitReason == reason &&
            _payload(row).partsDone == 1,
      );
      expect(gateway.sentPartNumbers, [1]);

      allowed = true;
      final done = await _waitForJob(
        harness.db,
        jobId,
        (row) => row.state == JobState.complete.index,
      );
      expect(_payload(done).waitReason, isNull);
      expect(gateway.sentPartNumbers, [1, 2, 3, 4]);
      expect(await harness.vault.readFileBytes(_payload(done).nodeId),
          _patternBytes(32 * 1024, 7));
    });

    test('manual pause wins over a closed gate', () async {
      final harness = await _openGateHarness();
      var allowed = true;
      const reason = 'Waiting for Wi-Fi.';
      final gateway = _ControlGateway(harness.gateway);
      gateway.afterSend = (attempt) async {
        if (attempt == 1) allowed = false;
      };
      final queue = harness.gatedQueue(
        gateway,
        canRunWorker: () async => allowed,
        waitReason: () => reason,
      );
      addTearDown(queue.dispose);
      final source = _writeSource(
          harness, 'pause-gated.bin', _patternBytes(32 * 1024, 11));

      final jobId = await queue.enqueueUpload(
        name: 'pause-gated.bin',
        source: source,
        blockSize: 4096,
        partBlockCount: 2,
      );
      await _waitForJob(
        harness.db,
        jobId,
        (row) =>
            row.state == JobState.queued.index &&
            _payload(row).waitReason == reason,
      );

      await queue.pause(jobId);
      final paused =
          (await harness.db.jobsNow()).firstWhere((row) => row.id == jobId);
      expect(paused.state, JobState.paused.index);
      expect(_payload(paused).waitReason, isNull);
      expect(gateway.sentPartNumbers, [1]);

      allowed = true;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final stillPaused =
          (await harness.db.jobsNow()).firstWhere((row) => row.id == jobId);
      expect(stillPaused.state, JobState.paused.index);
      expect(gateway.sentPartNumbers, [1]);

      await queue.resume(jobId);
      await _waitForJob(
        harness.db,
        jobId,
        (row) => row.state == JobState.complete.index,
      );
      expect(gateway.sentPartNumbers, [1, 2, 3, 4]);
    });
  });

  testWidgets('backup switches persist and camera row shows set and unset',
      (tester) async {
    final app = await startUi(tester);
    final store = BackupRulesStore(app.db);

    await openSettingsTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-backup-nav')));
    await tester.pumpAndSettle();

    expect(find.text('Backup'), findsOneWidget);
    expect(find.text('Wi-Fi only'), findsOneWidget);
    expect(find.text('Charging only'), findsOneWidget);
    expect(find.text('Camera folder'), findsOneWidget);
    expect(find.text('Not set'), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-camera-remove')), findsNothing);
    expect(
      tester
          .widget<Switch>(find.byKey(const ValueKey('backup-wifi-only')))
          .value,
      isFalse,
    );

    await tester.ensureVisible(find.byKey(const ValueKey('backup-wifi-only')));
    await tester.tap(find.byKey(const ValueKey('backup-wifi-only')));
    await tester.pumpAndSettle();
    expect((await store.load()).wifiOnly, isTrue);
    expect(
      tester
          .widget<Switch>(find.byKey(const ValueKey('backup-wifi-only')))
          .value,
      isTrue,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('backup-charging-only')),
    );
    await tester.tap(find.byKey(const ValueKey('backup-charging-only')));
    await tester.pumpAndSettle();
    expect((await store.load()).chargingOnly, isTrue);

    await store.save(
      (await store.load()).copyWith(cameraFolderPath: '/photos/camera'),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('backup-camera-remove')),
    );
    expect(find.text('/photos/camera'), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-camera-remove')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('backup-camera-remove')));
    await tester.pumpAndSettle();
    expect(find.text('Remove camera folder?'), findsOneWidget);
    expect(
      find.text('/photos/camera will stop importing automatically.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((await store.load()).cameraFolderPath, '/photos/camera');

    await tester.tap(find.byKey(const ValueKey('backup-camera-remove')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('backup-camera-remove-confirm')),
    );
    await tester.pumpAndSettle();
    expect((await store.load()).cameraFolderPath, isNull);
    expect(find.text('Not set'), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-camera-remove')), findsNothing);

    await stopUi(tester);
  });
}

class _ControlGateway implements TelegramGateway {
  _ControlGateway(this.inner);

  final TelegramGateway inner;
  final List<int> sentPartNumbers = [];
  Future<void> Function(int attempt)? afterSend;
  var _attempts = 0;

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
    final attempt = ++_attempts;
    final ref = await inner.sendPart(uploadId, partNumber, partCount, bytes);
    sentPartNumbers.add(partNumber);
    await afterSend?.call(attempt);
    return ref;
  }
}

class _GateHarness {
  _GateHarness({
    required this.root,
    required this.db,
    required this.gateway,
    required this.session,
    required this.vault,
    required this.clock,
    required this.sleeps,
    required this.stagingRoot,
  });

  final Directory root;
  final OrbitDatabase db;
  final LocalGateway gateway;
  final VaultSession session;
  final VaultService vault;
  final HybridClock Function() clock;
  final List<Duration> sleeps;
  final Directory stagingRoot;

  TransferQueue gatedQueue(
    TelegramGateway gatewayOverride, {
    required Future<bool> Function() canRunWorker,
    required String? Function() waitReason,
  }) {
    return TransferQueue(
      db: db,
      vault: vault,
      gateway: gatewayOverride,
      stagingRoot: stagingRoot,
      session: session,
      sleep: (duration) async {
        sleeps.add(duration);
        await Future<void>.delayed(Duration.zero);
      },
      clockFactory: clock,
      partConcurrency: 1,
      canRunWorker: canRunWorker,
      waitReason: waitReason,
    );
  }
}

Future<_GateHarness> _openGateHarness() async {
  final root = Directory.systemTemp.createTempSync('orbit-gate-');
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
      deviceId: 'gate-test',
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
  return _GateHarness(
    root: root,
    db: db,
    gateway: gateway,
    session: session,
    vault: vault,
    clock: clock,
    sleeps: [],
    stagingRoot: stagingRoot,
  );
}

Uint8List _patternBytes(int length, [int seed = 1]) => Uint8List.fromList(
      List<int>.generate(length, (i) => (i * 31 + seed) % 256),
    );

File _writeSource(_GateHarness harness, String name, List<int> bytes) {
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
