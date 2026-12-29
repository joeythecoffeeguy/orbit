import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/ocr/ocr_service.dart';
import 'package:orbit/ocr/ocr_settings.dart';
import 'package:orbit/ocr/tagging.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sqlcipher_host.dart';

HybridClock _clock(int tick) => HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'ocr-store-test',
    );

OrbitNode _node(
  String id,
  String name, {
  String? parentId,
  NodeKind kind = NodeKind.fileNode,
  bool deleted = false,
}) {
  final clock = _clock(id.hashCode & 0xffff);
  final node = OrbitNode(
    id: id,
    parentId: parentId,
    name: name,
    kind: kind,
    createdClock: clock,
    updatedClock: clock,
  );
  if (deleted) node.deletedClock = clock;
  return node;
}

Future<({OrbitDatabase db, VaultService service})> _vault() async {
  final root = Directory.systemTemp.createTempSync('orbit-ocr-vault-');
  addTearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final gateway = await LocalGateway.open(root);
  final session = VaultSession.fromMasterKey(
    Uint8List.fromList(List<int>.generate(32, (index) => index + 1)),
  );
  var tick = 0;
  HybridClock clock() => _clock(++tick);
  final service = VaultService(
    db: db,
    gateway: gateway,
    metadataGateway: LocalMetadataGateway(root),
    session: session,
    clockFactory: clock,
    appDirectory: root,
  );
  return (db: db, service: service);
}

void main() {
  ensureHostSqlCipherForTests();

  test('schema v4 migrates to v7 with OCR and tag tables', () async {
    final dir = await Directory.systemTemp.createTemp('orbit-ocr-mig-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/orbit.sqlite');
    final created = OrbitDatabase(NativeDatabase(file));
    await created.saveNode(_node('node-1', 'scan.png'));
    await created.close();

    final raw = sqlite3.open(file.path);
    raw.execute('DROP INDEX IF EXISTS node_tags_tag');
    raw.execute('DROP TABLE node_tags');
    raw.execute('DROP TABLE node_ocr');
    raw.execute('DROP TABLE favorites');
    raw.execute('DROP TABLE hidden_nodes');
    raw.execute('DROP TABLE recent_searches');
    raw.execute('DROP TABLE playback_positions');
    raw.execute('PRAGMA user_version = 4');
    raw.dispose();

    final migrated = OrbitDatabase(NativeDatabase(file));
    expect(migrated.schemaVersion, 7);
    expect(
      (await migrated.childrenOf(null)).map((row) => row.name),
      ['scan.png'],
    );
    await migrated.saveOcr(
      nodeId: 'node-1',
      versionId: 'version-1',
      text: 'electricity bill',
      updatedAt: 42,
    );
    expect((await migrated.ocrFor('node-1'))!.text, 'electricity bill');
    await migrated.upsertTags(
      'node-1',
      [(tag: 'Invoices', source: 'user', createdAt: 1)],
    );
    expect((await migrated.tagsFor('node-1')).single.tag, 'invoices');
    await migrated.close();

    final check = sqlite3.open(file.path);
    final version =
        check.select('PRAGMA user_version').single.values.first as int;
    check.dispose();
    expect(version, 7);
  });

  test('saveOcr and tags round trip, normalize, and cap', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);

    await db.saveOcr(
      nodeId: 'n1',
      versionId: 'v1',
      text: 'hello',
      updatedAt: 10,
    );
    var row = await db.ocrFor('n1');
    expect(row!.text, 'hello');
    expect(row.content, 'hello');
    expect(row.versionId, 'v1');
    expect(row.updatedAt, 10);

    await db.saveOcr(
      nodeId: 'n1',
      versionId: 'v2',
      text: 'z' * (maxOcrTextChars + 100),
      updatedAt: 20,
    );
    row = await db.ocrFor('n1');
    expect(row!.versionId, 'v2');
    expect(row.text.length, maxOcrTextChars);
    expect(await db.ocrFor('missing'), isNull);

    await db.upsertTags('n1', [
      (tag: '  Invoices ', source: 'user', createdAt: 2),
      (tag: 'invoices', source: 'auto', createdAt: 3),
      (tag: '', source: 'user', createdAt: 4),
      (tag: 'a' * 40, source: 'user', createdAt: 5),
    ]);
    var tags = await db.tagsFor('n1');
    expect(tags.map((entry) => entry.tag), ['invoices', 'a' * 32]);
    expect(tags.first.source, 'user');
    expect(tags.first.createdAt, 2);

    await db.upsertTags('n1', [
      (tag: 'INVOICES', source: 'auto', createdAt: 9),
    ]);
    tags = await db.tagsFor('n1');
    final updated = tags.singleWhere((entry) => entry.tag == 'invoices');
    expect(updated.source, 'auto');
    expect(updated.createdAt, 9);

    await db.upsertTags('n2', [
      for (var i = 0; i < 40; i++)
        (tag: 'Tag $i', source: 'user', createdAt: i),
    ]);
    final capped = await db.tagsFor('n2');
    expect(capped.length, maxTagsPerNode);
    expect(capped.first.tag, 'tag 0');
    expect(capped.last.tag, 'tag 31');

    await db.replaceTags('n1', [
      (tag: 'Only', source: 'user', createdAt: 1),
    ]);
    expect((await db.tagsFor('n1')).map((entry) => entry.tag), ['only']);
  });

  test('combined search matches names, tags, and OCR text while hiding trash',
      () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);

    await db.saveNode(_node('folder', 'Photos', kind: NodeKind.folder));
    await db.saveNode(_node('photo', 'beach.jpg', parentId: 'folder'));
    await db.saveNode(_node('bill', 'scan001.png', parentId: 'folder'));
    await db.saveNode(_node('passport', 'document.pdf'));
    await db.saveNode(_node('deleted', 'deleted.txt', deleted: true));
    await db.saveNode(
      _node('old', 'Old', kind: NodeKind.folder, deleted: true),
    );
    await db.saveNode(_node('hidden', 'hidden.txt', parentId: 'old'));

    await db.saveOcr(
      nodeId: 'bill',
      versionId: 'v1',
      text: 'Electricity bill March 2024',
      updatedAt: 1,
    );
    await db.upsertTags(
      'bill',
      [(tag: 'utilities', source: 'user', createdAt: 1)],
    );
    await db.saveOcr(
      nodeId: 'passport',
      versionId: 'v1',
      text: 'PASSPORT NUMBER',
      updatedAt: 1,
    );
    for (final id in const ['deleted', 'hidden']) {
      await db.saveOcr(
        nodeId: id,
        versionId: 'v1',
        text: 'electricity',
        updatedAt: 1,
      );
      await db.upsertTags(
        id,
        [(tag: 'utilities', source: 'user', createdAt: 1)],
      );
    }

    expect(
      (await db.searchByTextOrTags('pho')).map((row) => row.name),
      ['Photos'],
    );
    expect(
      (await db.searchByTextOrTags('bea')).map((row) => row.name),
      ['beach.jpg'],
    );
    expect(
      (await db.searchByTextOrTags('utilities')).map((row) => row.name),
      ['scan001.png'],
    );
    expect(
      (await db.searchByTextOrTags('ELECTRICITY')).map((row) => row.name),
      ['scan001.png'],
    );
    expect(
      (await db.searchByTextOrTags('passport')).map((row) => row.name),
      ['document.pdf'],
    );
    expect(await db.searchByTextOrTags('   '), isEmpty);
    expect(await db.searchByTextOrTags('utilities', limit: 0), isEmpty);
    expect(
      await db.searchByTextOrTags('utilities', limit: 1),
      hasLength(1),
    );
    expect(await db.searchByTextOrTags('report"2'), isEmpty);
  });

  test('combined search escapes LIKE wildcards in OCR and tags', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    await db.saveNode(_node('pct', 'pct.png'));
    await db.saveNode(_node('x', 'x.png'));
    await db.saveOcr(
      nodeId: 'pct',
      versionId: 'v1',
      text: '100% pure',
      updatedAt: 1,
    );
    await db.saveOcr(
      nodeId: 'x',
      versionId: 'v1',
      text: '100X pure',
      updatedAt: 1,
    );
    expect(
      (await db.searchByTextOrTags('100%')).map((row) => row.name),
      ['pct.png'],
    );
    await db.upsertTags('x', [(tag: 'a_b', source: 'user', createdAt: 1)]);
    expect(await db.searchByTextOrTags('a_b'), hasLength(1));
    expect(await db.searchByTextOrTags('a%b'), isEmpty);
  });

  test('trash and restore keep OCR/tags; purge cascades over the subtree',
      () async {
    final vault = await _vault();
    final folder = await vault.service.createFolder(null, 'Folder');
    final child = await vault.service.importFile(
      folder,
      'note.png',
      utf8.encode('x'),
    );
    final other = await vault.service.importFile(
      null,
      'other.png',
      utf8.encode('y'),
    );
    for (final id in [folder, child, other]) {
      await vault.db.saveOcr(
        nodeId: id,
        versionId: 'v-$id',
        text: 'text-$id',
        updatedAt: 1,
      );
      await vault.db.upsertTags(
        id,
        [(tag: 'keep', source: 'user', createdAt: 1)],
      );
    }

    await vault.service.delete(child);
    expect(await vault.db.ocrFor(child), isNotNull);
    expect((await vault.db.tagsFor(child)).single.tag, 'keep');
    await vault.service.restoreNode(child);
    expect(await vault.db.ocrFor(child), isNotNull);
    expect((await vault.db.tagsFor(child)).single.tag, 'keep');

    await vault.service.delete(folder);
    await vault.service.purge(folder);
    expect(await vault.db.ocrFor(folder), isNull);
    expect(await vault.db.ocrFor(child), isNull);
    expect(await vault.db.tagsFor(folder), isEmpty);
    expect(await vault.db.tagsFor(child), isEmpty);
    expect(await vault.db.ocrFor(other), isNotNull);
    expect((await vault.db.tagsFor(other)).single.tag, 'keep');
  });

  test('OCR setting defaults off and persists in settings table', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final store = OcrSettingsStore(db);
    expect(await store.load(), isFalse);

    await store.save(true);
    expect(await store.load(), isTrue);
    expect(await store.watch().first, isTrue);

    await store.save(false);
    expect(await store.load(), isFalse);
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ocrEnabledSettingsKey,
            value: 'garbage',
          ),
        );
    expect(await store.load(), isFalse);
  });
}
