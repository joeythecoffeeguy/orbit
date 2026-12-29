import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/metadata_sync.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:path/path.dart' as p;

import 'sqlcipher_host.dart';

Uint8List _key(int seed) =>
    Uint8List.fromList(List<int>.generate(32, (i) => (i + seed) % 256));

HybridClock Function() _clock() {
  var tick = 0;
  return () {
    tick++;
    return HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'compact-test',
    );
  };
}

HybridClock Function() _clockFor(String device, int base) {
  var tick = 0;
  return () {
    tick++;
    return HybridClock(
      physicalMillis: base + tick,
      counter: tick,
      deviceId: device,
    );
  };
}

void main() {
  test('metadata sync compacts applied ops and older snapshots', () async {
    final gateway = InMemoryMetadataGateway();
    final sync = MetadataSync(
      gateway: gateway,
      metadataKey: _key(1),
      snapshotKey: _key(2),
      vaultId: 'vault-compact',
    );
    OrbitOp op(String id, int tick) => OrbitOp(
          id: id,
          clock: HybridClock(
            physicalMillis: 1700000000000 + tick,
            counter: tick,
            deviceId: 'compact-test',
          ),
          deviceId: 'compact-test',
          kind: OpKind.createFolder,
          nodeId: 'node-$id',
          name: id,
          parentId: null,
        );
    final node = OrbitNode(
      id: 'node-a',
      parentId: null,
      name: 'Docs',
      kind: NodeKind.folder,
      createdClock: const HybridClock(
        physicalMillis: 1700000000001,
        counter: 1,
        deviceId: 'compact-test',
      ),
      updatedClock: const HybridClock(
        physicalMillis: 1700000000001,
        counter: 1,
        deviceId: 'compact-test',
      ),
    );

    await sync.appendOp(op('a', 1));
    await sync.appendOp(op('b', 2));
    await sync.saveSnapshot(
      VaultSnapshot(
        nodes: [node],
        versions: const [],
        opCount: 2,
        appliedOpIds: const ['a', 'b'],
      ),
    );
    await sync.saveSnapshot(
      VaultSnapshot(
        nodes: [node],
        versions: const [],
        opCount: 2,
        appliedOpIds: const ['a', 'b'],
      ),
    );
    await sync.appendOp(op('c', 3));
    expect(gateway.messageCount, 5);

    expect(await sync.compact(), 3);
    expect(gateway.messageCount, 2);
    expect((await sync.loadOps()).map((entry) => entry.id), ['c']);
    expect((await sync.loadLatestSnapshot())!.appliedOpIds, ['a', 'b']);

    await sync.saveSnapshot(
      VaultSnapshot(
        nodes: [node],
        versions: const [],
        opCount: 1,
        appliedOpIds: const ['c'],
      ),
    );
    expect(await sync.compact(), 2);
    expect(gateway.messageCount, 1);
    expect(await sync.loadOps(), isEmpty);
    expect((await sync.loadLatestSnapshot())!.nodes.single.id, 'node-a');
  });

  test('two devices sharing a channel do not compact unseen remote ops',
      () async {
    ensureHostSqlCipherForTests();
    final root = Directory.systemTemp.createTempSync('orbit-compact-two-');
    addTearDown(() => root.deleteSync(recursive: true));
    final dataDirectory = Directory(p.join(root.path, 'data'))
      ..createSync(recursive: true);
    final appA = Directory(p.join(root.path, 'app-a'))
      ..createSync(recursive: true);
    final appB = Directory(p.join(root.path, 'app-b'))
      ..createSync(recursive: true);
    final gateway = await LocalGateway.open(dataDirectory);
    final metadata = LocalMetadataGateway(dataDirectory);
    final session = VaultSession.fromMasterKey(_key(13));
    final dbA = OrbitDatabase.memory();
    final dbB = OrbitDatabase.memory();
    addTearDown(() async {
      await dbA.close();
      await dbB.close();
    });
    final clockA = _clockFor('device-a', 1700000000000);
    final clockB = _clockFor('device-b', 1700000005000);
    final serviceA = VaultService(
      db: dbA,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clockA,
      appDirectory: appA,
      metadataCompactionThreshold: 4,
    );
    final serviceB = VaultService(
      db: dbB,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clockB,
      appDirectory: appB,
      metadataCompactionThreshold: 0,
    );

    final deviceAFolder = await serviceA.createFolder(null, 'Device A');
    final deviceBNames = <String>[];
    for (var i = 1; i <= 5; i++) {
      final name = 'B$i';
      deviceBNames.add(name);
      await serviceB.createFolder(null, name);
    }
    final messagesBefore = (await metadata.loadStoredMessages()).length;

    await serviceA.rename(deviceAFolder, 'Device A2');
    for (var i = 1; i <= 3; i++) {
      await serviceA.createFolder(null, 'A-extra-$i');
    }

    // Device A reaches its threshold but must not prune B's ops or snapshots.
    final stored = await metadata.loadStoredMessages();
    expect(stored.length, greaterThanOrEqualTo(messagesBefore));
    final sync = MetadataSync(
      gateway: metadata,
      metadataKey: session.metadataKey,
      snapshotKey: session.snapshotKey,
      vaultId: session.vaultId,
    );
    final ops = await sync.loadOps();
    final bOps = ops
        .where((op) => op.deviceId == 'device-b')
        .map((op) => op.name)
        .toSet();
    expect(bOps, containsAll(deviceBNames));

    final freshDb = OrbitDatabase.memory();
    addTearDown(freshDb.close);
    await VaultService.restore(freshDb, session, gateway, metadata);
    final restored = VaultService(
      db: freshDb,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clockA,
      appDirectory: appA,
    );
    final names =
        (await restored.childrenOf(null)).map((node) => node.name).toSet();
    expect(names, containsAll(['Device A2', ...deviceBNames]));
  });

  test('vault service compacts at the threshold and restore still matches',
      () async {
    ensureHostSqlCipherForTests();
    final root = Directory.systemTemp.createTempSync('orbit-compact-');
    addTearDown(() => root.deleteSync(recursive: true));
    final appDirectory = Directory(p.join(root.path, 'app'))
      ..createSync(recursive: true);
    final gateway = await LocalGateway.open(root);
    final metadata = LocalMetadataGateway(root);
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final session = VaultSession.fromMasterKey(_key(9));
    final clock = _clock();
    final vault = VaultService(
      db: db,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clock,
      appDirectory: appDirectory,
      metadataCompactionThreshold: 4,
    );

    final folderId = await vault.createFolder(null, 'Docs');
    final bytes = Uint8List.fromList(
      List<int>.generate(3000, (i) => (i * 11) % 251),
    );
    final noteId = await vault.importFile(folderId, 'note.txt', bytes);
    await vault.rename(noteId, 'renamed.txt');
    await vault.rename(folderId, 'Documents');

    // Four ops reached the threshold. Old ops and old snapshots are gone.
    final afterCompact = await metadata.loadStoredMessages();
    expect(afterCompact.length, lessThanOrEqualTo(2));
    expect(await vault.operations(), isEmpty);

    final freshDb = OrbitDatabase.memory();
    addTearDown(freshDb.close);
    await VaultService.restore(freshDb, session, gateway, metadata);
    final restored = VaultService(
      db: freshDb,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clock,
      appDirectory: appDirectory,
      metadataCompactionThreshold: 4,
    );
    final rootChildren = await restored.childrenOf(null);
    expect(rootChildren.single.name, 'Documents');
    final docsChildren = await restored.childrenOf(folderId);
    expect(docsChildren.single.name, 'renamed.txt');
    expect(await restored.readFileBytes(noteId), bytes);

    // New ops after compaction survive and replay against the kept snapshot.
    await restored.delete(noteId);
    expect(await restored.childrenOf(folderId), isEmpty);
    final freshDb2 = OrbitDatabase.memory();
    addTearDown(freshDb2.close);
    await VaultService.restore(freshDb2, session, gateway, metadata);
    final restored2 = VaultService(
      db: freshDb2,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clock,
      appDirectory: appDirectory,
    );
    expect((await restored2.childrenOf(null)).single.name, 'Documents');
    expect(await restored2.childrenOf(folderId), isEmpty);
  });

  test('persisted applied op IDs survive service restart and still compact',
      () async {
    ensureHostSqlCipherForTests();
    final root = Directory.systemTemp.createTempSync('orbit-compact-restart-');
    addTearDown(() => root.deleteSync(recursive: true));
    final appDirectory = Directory(p.join(root.path, 'app'))
      ..createSync(recursive: true);
    final gateway = await LocalGateway.open(root);
    final metadata = LocalMetadataGateway(root);
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final session = VaultSession.fromMasterKey(_key(21));
    final clock = _clock();

    final beforeRestart = VaultService(
      db: db,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clock,
      appDirectory: appDirectory,
      metadataCompactionThreshold: 4,
    );
    await beforeRestart.createFolder(null, 'One');
    await beforeRestart.createFolder(null, 'Two');
    await beforeRestart.createFolder(null, 'Three');
    expect((await beforeRestart.operations()).length, 3);

    // Simulate app restart with a fresh VaultService over the same database.
    final afterRestart = VaultService(
      db: db,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clock,
      appDirectory: appDirectory,
      metadataCompactionThreshold: 4,
    );
    await afterRestart.createFolder(null, 'Four');

    final remaining = await metadata.loadStoredMessages();
    expect(remaining.length, lessThanOrEqualTo(2));
    expect(await afterRestart.operations(), isEmpty);

    // Also verify restore() seeds applied op IDs for compaction.
    final restoredDb = OrbitDatabase.memory();
    addTearDown(restoredDb.close);
    await VaultService.restore(restoredDb, session, gateway, metadata);
    final afterRestore = VaultService(
      db: restoredDb,
      gateway: gateway,
      metadataGateway: metadata,
      session: session,
      clockFactory: clock,
      appDirectory: appDirectory,
      metadataCompactionThreshold: 2,
    );
    await afterRestore.createFolder(null, 'Five');
    await afterRestore.createFolder(null, 'Six');
    expect(await afterRestore.operations(), isEmpty);
  });

  test('vault service compaction reads stored metadata in a single pass',
      () async {
    ensureHostSqlCipherForTests();
    final root = Directory.systemTemp.createTempSync('orbit-compact-once-');
    addTearDown(() => root.deleteSync(recursive: true));
    final appDirectory = Directory(p.join(root.path, 'app'))
      ..createSync(recursive: true);
    final gateway = await LocalGateway.open(root);
    final innerMetadata = LocalMetadataGateway(root);
    final counting = _CountingMetadataGateway(innerMetadata);
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final session = VaultSession.fromMasterKey(_key(33));
    final clockA = _clockFor('device-a', 1700000000000);
    final clockB = _clockFor('device-b', 1700000005000);

    final serviceA = VaultService(
      db: db,
      gateway: gateway,
      metadataGateway: counting,
      session: session,
      clockFactory: clockA,
      appDirectory: appDirectory,
      metadataCompactionThreshold: 4,
    );
    await serviceA.createFolder(null, 'One');
    await serviceA.createFolder(null, 'Two');
    await serviceA.createFolder(null, 'Three');

    final loadsBeforeCompact = counting.loadStoredCalls;
    await serviceA.createFolder(null, 'Four');
    expect(counting.loadStoredCalls - loadsBeforeCompact, 1);
    expect(await serviceA.operations(), isEmpty);
    expect((await innerMetadata.loadStoredMessages()).length,
        lessThanOrEqualTo(2));

    // Seed an unseen op from another device; hitting the threshold again must
    // still scan the log only once and preserve the unseen remote op.
    final remoteDb = OrbitDatabase.memory();
    addTearDown(remoteDb.close);
    final remote = VaultService(
      db: remoteDb,
      gateway: gateway,
      metadataGateway: innerMetadata,
      session: session,
      clockFactory: clockB,
      appDirectory: appDirectory,
      metadataCompactionThreshold: 0,
    );
    await remote.createFolder(null, 'Remote');

    await serviceA.createFolder(null, 'A1');
    await serviceA.createFolder(null, 'A2');
    await serviceA.createFolder(null, 'A3');
    final loadsBeforeSkip = counting.loadStoredCalls;
    await serviceA.createFolder(null, 'A4');
    expect(counting.loadStoredCalls - loadsBeforeSkip, 1);
    final ops = await serviceA.operations();
    expect(ops.any((op) => op.name == 'Remote'), isTrue);
  });

  test('compaction retains applied op IDs after delete failure and retries',
      () async {
    ensureHostSqlCipherForTests();
    final root = Directory.systemTemp.createTempSync('orbit-compact-retry-');
    addTearDown(() => root.deleteSync(recursive: true));
    final appDirectory = Directory(p.join(root.path, 'app'))
      ..createSync(recursive: true);
    final gateway = await LocalGateway.open(root);
    final innerMetadata = LocalMetadataGateway(root);
    final flaky = _FlakyDeleteMetadataGateway(innerMetadata);
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final session = VaultSession.fromMasterKey(_key(41));
    final clock = _clock();

    final service = VaultService(
      db: db,
      gateway: gateway,
      metadataGateway: flaky,
      session: session,
      clockFactory: clock,
      appDirectory: appDirectory,
      metadataCompactionThreshold: 3,
    );

    await service.createFolder(null, 'One');
    await service.createFolder(null, 'Two');
    // Fail deletion when the 3rd op triggers compaction.
    flaky.failDeletes = true;
    await service.createFolder(null, 'Three');
    expect(flaky.deleteAttempts, 1);
    expect((await service.operations()).length, 3);

    // Once deletion works again, the next snapshot compacts all applied ops
    // (proving _appliedOpIds was retained across the failed delete).
    flaky.failDeletes = false;
    await service.createFolder(null, 'Four');
    expect(flaky.deleteAttempts, 2);
    expect(await service.operations(), isEmpty);
    expect((await innerMetadata.loadStoredMessages()).length,
        lessThanOrEqualTo(2));
  });
}

class _FlakyDeleteMetadataGateway implements MutableMetadataGateway {
  _FlakyDeleteMetadataGateway(this._inner);

  final MutableMetadataGateway _inner;
  bool failDeletes = false;
  int deleteAttempts = 0;

  @override
  Future<void> postMessage(List<int> bytes) => _inner.postMessage(bytes);

  @override
  Future<List<Uint8List>> loadMessages() => _inner.loadMessages();

  @override
  Future<List<StoredMetadataMessage>> loadStoredMessages() =>
      _inner.loadStoredMessages();

  @override
  Future<void> deleteMessages(Iterable<String> ids) async {
    deleteAttempts++;
    if (failDeletes) {
      throw const FileSystemException('injected delete failure');
    }
    await _inner.deleteMessages(ids);
  }
}

class _CountingMetadataGateway implements MutableMetadataGateway {
  _CountingMetadataGateway(this._inner);

  final MutableMetadataGateway _inner;
  int loadStoredCalls = 0;

  @override
  Future<void> postMessage(List<int> bytes) => _inner.postMessage(bytes);

  @override
  Future<List<Uint8List>> loadMessages() => _inner.loadMessages();

  @override
  Future<List<StoredMetadataMessage>> loadStoredMessages() {
    loadStoredCalls++;
    return _inner.loadStoredMessages();
  }

  @override
  Future<void> deleteMessages(Iterable<String> ids) =>
      _inner.deleteMessages(ids);
}
