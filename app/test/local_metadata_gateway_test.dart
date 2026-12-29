import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/metadata_sync.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:path/path.dart' as p;

Directory _tempRoot() {
  final directory = Directory.systemTemp.createTempSync('orbit-metadata-');
  addTearDown(() => directory.deleteSync(recursive: true));
  return directory;
}

void main() {
  test('messages load in post order with zero padded file names', () async {
    final root = _tempRoot();
    final gateway = LocalMetadataGateway(root);
    await gateway.postMessage([0, 1, 2]);
    await gateway.postMessage([3, 4, 5]);
    await gateway.postMessage([6, 7, 8]);

    final messages = await gateway.loadMessages();
    expect(messages, hasLength(3));
    expect(messages[0], [0, 1, 2]);
    expect(messages[1], [3, 4, 5]);
    expect(messages[2], [6, 7, 8]);

    final names = Directory(p.join(root.path, 'metadata'))
        .listSync()
        .whereType<File>()
        .map((file) => p.basename(file.path))
        .toList()
      ..sort();
    expect(names, [
      '000000000000.bin',
      '000000000001.bin',
      '000000000002.bin',
    ]);
  });

  test('a re-opened gateway sees every message', () async {
    final root = _tempRoot();
    final first = LocalMetadataGateway(root);
    await first.postMessage([1]);
    await first.postMessage([2]);

    final second = LocalMetadataGateway(root);
    expect(await second.loadMessages(), [
      [1],
      [2],
    ]);
    await second.postMessage([3]);
    expect(await first.loadMessages(), [
      [1],
      [2],
      [3],
    ]);
  });

  test('a failed post leaves no half message', () async {
    final root = _tempRoot();
    final metadataDirectory = Directory(p.join(root.path, 'metadata'))
      ..createSync(recursive: true);
    final created = Process.runSync('chmod', ['500', metadataDirectory.path]);
    if (created.exitCode != 0) return;
    try {
      final probe = File(p.join(metadataDirectory.path, 'probe'));
      try {
        probe.writeAsStringSync('x');
        probe.deleteSync();
        return; // Permissions are not enforced (for example as root).
      } on FileSystemException {
        // Writes are blocked, so the post below must fail.
      }
      final gateway = LocalMetadataGateway(root);
      await expectLater(
          gateway.postMessage([1, 2, 3]), throwsA(isA<FileSystemException>()));
      expect(await gateway.loadMessages(), isEmpty);
    } finally {
      Process.runSync('chmod', ['700', metadataDirectory.path]);
    }
  });

  test('encrypted metadata writes no plaintext names under the root', () async {
    final root = _tempRoot();
    final gateway = LocalMetadataGateway(root);
    final session = VaultSession.fromMasterKey(
      Uint8List.fromList(List<int>.generate(32, (index) => index + 1)),
    );
    final sync = MetadataSync(
      gateway: gateway,
      metadataKey: session.metadataKey,
      snapshotKey: session.snapshotKey,
      vaultId: 'vault-test',
    );
    const clock = HybridClock(
      physicalMillis: 1700000000000,
      counter: 1,
      deviceId: 'device-test',
    );
    await sync.appendOp(
      const OrbitOp(
        id: 'op-1',
        clock: clock,
        deviceId: 'device-test',
        kind: OpKind.createFolder,
        nodeId: 'node-1',
        name: 'private-tax-return',
      ),
    );
    await sync.saveSnapshot(
      const VaultSnapshot(nodes: [], versions: [], opCount: 1),
    );

    final files = root.listSync(recursive: true).whereType<File>().toList();
    expect(files.length, greaterThanOrEqualTo(2));
    for (final file in files) {
      final text = latin1.decode(file.readAsBytesSync());
      expect(text, isNot(contains('private-tax-return')));
      expect(text, isNot(contains('node-1')));
    }
    final reloaded = await gateway.loadMessages();
    expect(reloaded, hasLength(2));
  });

  test('deleteMessages ignores missing files and removes stored messages',
      () async {
    final root = _tempRoot();
    final gateway = LocalMetadataGateway(root);
    await gateway.postMessage([1]);
    await gateway.postMessage([2]);
    final stored = await gateway.loadStoredMessages();
    expect(stored, hasLength(2));

    // Already-missing sequence id is treated as removed.
    await gateway.deleteMessages(['000000000099.bin']);
    expect(await gateway.loadStoredMessages(), hasLength(2));

    // Normal delete removes the target message.
    await gateway.deleteMessages([stored.first.id!]);
    expect(await gateway.loadStoredMessages(), hasLength(1));
  });

  test('deleteMessages propagates filesystem errors on read-only directory',
      () async {
    final root = _tempRoot();
    final gateway = LocalMetadataGateway(root);
    await gateway.postMessage([1]);
    final stored = await gateway.loadStoredMessages();
    expect(stored, hasLength(1));

    final metadataDirectory = Directory(p.join(root.path, 'metadata'));
    final chmod = Process.runSync('chmod', ['500', metadataDirectory.path]);
    if (chmod.exitCode != 0) {
      markTestSkipped('chmod 500 failed');
      return;
    }
    try {
      final probe = File(p.join(metadataDirectory.path, 'probe'));
      try {
        probe.writeAsStringSync('x');
        probe.deleteSync();
        markTestSkipped('filesystem permissions are not enforced');
        return;
      } on FileSystemException {
        // Directory is non-writable, so deletion must fail.
      }
      await expectLater(
        gateway.deleteMessages([stored.last.id!]),
        throwsA(isA<FileSystemException>()),
      );
      expect(await gateway.loadStoredMessages(), hasLength(1));
    } finally {
      Process.runSync('chmod', ['700', metadataDirectory.path]);
    }
  });
}
