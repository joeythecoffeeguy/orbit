import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/core_transfer/transfer.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/library/favorites_store.dart';
import 'package:orbit/library/search_history_store.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/playback_store.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'sqlcipher_host.dart';

class _Harness {
  const _Harness({
    required this.root,
    required this.appDirectory,
    required this.dataDirectory,
    required this.db,
    required this.gateway,
    required this.metadataGateway,
    required this.session,
    required this.clock,
    required this.service,
  });

  final Directory root;
  final Directory appDirectory;
  final Directory dataDirectory;
  final OrbitDatabase db;
  final LocalGateway gateway;
  final LocalMetadataGateway metadataGateway;
  final VaultSession session;
  final HybridClock Function() clock;
  final VaultService service;
}

Future<_Harness> _harness() async {
  final root = Directory.systemTemp.createTempSync('orbit-fm-');
  addTearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  final appDirectory = Directory(p.join(root.path, 'app'))..createSync();
  final dataDirectory = Directory(p.join(root.path, 'data'))..createSync();
  final gateway = await LocalGateway.open(dataDirectory);
  final metadataGateway = LocalMetadataGateway(dataDirectory);
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final session = VaultSession.fromMasterKey(
    Uint8List.fromList(List<int>.generate(32, (index) => index + 1)),
  );
  var tick = 0;
  HybridClock clock() {
    tick++;
    return HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'fm-test',
    );
  }

  return _Harness(
    root: root,
    appDirectory: appDirectory,
    dataDirectory: dataDirectory,
    db: db,
    gateway: gateway,
    metadataGateway: metadataGateway,
    session: session,
    clock: clock,
    service: VaultService(
      db: db,
      gateway: gateway,
      metadataGateway: metadataGateway,
      session: session,
      clockFactory: clock,
      appDirectory: appDirectory,
      vaultRoot: dataDirectory,
    ),
  );
}

Uint8List _pattern(int length, [int seed = 1]) => Uint8List.fromList(
      List<int>.generate(length, (i) => (i * 37 + seed * 11) % 256),
    );

Future<String> _namesOf(VaultService service, String? parentId) async =>
    (await service.childrenOf(parentId)).map((row) => row.name).join(',');

void main() {
  ensureHostSqlCipherForTests();

  test('schema v5 migrates to v7 and preserves existing rows', () async {
    final dir = await Directory.systemTemp.createTemp('orbit-v5-mig-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/orbit.sqlite');
    const clock = HybridClock(
      physicalMillis: 1700000000000,
      counter: 1,
      deviceId: 'mig-test',
    );
    final created = OrbitDatabase(NativeDatabase(file));
    await created.saveNode(
      OrbitNode(
        id: 'node-1',
        parentId: null,
        name: 'kept.txt',
        kind: NodeKind.fileNode,
        createdClock: clock,
        updatedClock: clock,
      ),
    );
    await created.close();

    final raw = sqlite3.open(file.path);
    raw.execute('DROP TABLE favorites');
    raw.execute('DROP TABLE hidden_nodes');
    raw.execute('DROP TABLE recent_searches');
    raw.execute('DROP TABLE playback_positions');
    raw.execute('PRAGMA user_version = 5');
    raw.dispose();

    final migrated = OrbitDatabase(NativeDatabase(file));
    addTearDown(migrated.close);
    expect(migrated.schemaVersion, 7);
    expect((await migrated.childrenOf(null)).single.name, 'kept.txt');
    await migrated.addFavorite('node-1', createdAt: 7);
    expect(await migrated.favoriteIds(), {'node-1'});
    await migrated.setHidden('node-1', true);
    expect(await migrated.hiddenIds(), {'node-1'});
    await migrated.addRecentSearch('kept', 9);
    expect((await migrated.recentSearches(5)).single.query, 'kept');
    await migrated.savePlaybackPosition('node-1', 1200, 11);
    expect((await migrated.playbackPositionFor('node-1'))!.positionMs, 1200);
    await migrated.close();

    final check = sqlite3.open(file.path);
    final tables = {
      for (final row in check.select(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      ))
        row['name'] as String,
    };
    final version =
        check.select('PRAGMA user_version').single.values.first as int;
    check.dispose();
    expect(version, 7);
    expect(
      tables,
      containsAll([
        'favorites',
        'hidden_nodes',
        'recent_searches',
        'playback_positions',
      ]),
    );
  });

  test('favorites, hidden, recent search, playback, and tag DAO round trip',
      () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);

    expect(await db.isFavorite('a'), isFalse);
    await db.addFavorite('a', createdAt: 10);
    await db.addFavorite('b', createdAt: 20);
    expect(await db.isFavorite('a'), isTrue);
    expect(await db.favoriteIds(), {'a', 'b'});
    expect(await db.watchFavoriteIds().first, {'a', 'b'});
    expect(await db.toggleFavorite('a'), isFalse);
    expect(await db.favoriteIds(), {'b'});
    await db.removeFavorite('b');
    expect(await db.favoriteIds(), isEmpty);

    await db.setHidden('n1', true);
    await db.setHidden('n2', true);
    expect(await db.isHidden('n1'), isTrue);
    expect(await db.hiddenIds(), {'n1', 'n2'});
    expect(await db.watchHiddenIds().first, {'n1', 'n2'});
    await db.setHidden('n1', false);
    expect(await db.isHidden('n1'), isFalse);

    await db.addRecentSearch('  brunch ', 10);
    await db.addRecentSearch('dinner', 15);
    await db.addRecentSearch('brunch', 20);
    await db.addRecentSearch('   ', 30);
    var recent = await db.recentSearches(10);
    expect(recent.map((row) => row.query), ['brunch', 'dinner']);
    expect(recent.first.usedAt, 20);
    expect((await db.recentSearches(1)).single.query, 'brunch');
    expect(await db.recentSearches(0), isEmpty);
    await db.clearRecentSearches();
    expect(await db.recentSearches(10), isEmpty);

    await db.savePlaybackPosition('n1', 1234, 50);
    var playback = await db.playbackPositionFor('n1');
    expect(playback!.positionMs, 1234);
    expect(playback.updatedAt, 50);
    await db.savePlaybackPosition('n1', 2000, 60);
    expect((await db.playbackPositionFor('n1'))!.positionMs, 2000);
    await db.deletePlaybackPosition('n1');
    expect(await db.playbackPositionFor('n1'), isNull);
    expect(
      () => db.savePlaybackPosition('n1', -1, 70),
      throwsArgumentError,
    );

    await db.upsertTags('n1', [
      (tag: 'Invoices', source: 'user', createdAt: 1),
      (tag: 'tax', source: 'user', createdAt: 2),
    ]);
    await db.upsertTags('n2', [
      (tag: 'invoices', source: 'auto', createdAt: 3),
    ]);
    await db.upsertTags('n3', [
      (tag: 'invoices', source: 'user', createdAt: 4),
      (tag: 'bills', source: 'user', createdAt: 5),
    ]);
    var tags = await db.allTags();
    expect(tags.map((tag) => '${tag.tag}:${tag.count}'), [
      'invoices:3',
      'bills:1',
      'tax:1',
    ]);
    expect(await db.renameTag('invoices', 'bills'), 3);
    tags = await db.allTags();
    expect(tags.map((tag) => '${tag.tag}:${tag.count}'), [
      'bills:3',
      'tax:1',
    ]);
    expect((await db.tagsFor('n3')).map((row) => row.tag), ['bills']);
    expect(await db.tagsForNodes(['n1', 'n2']), hasLength(3));
    expect(await db.deleteTag('tax'), 1);
    expect((await db.allTags()).map((tag) => tag.tag), ['bills']);
    expect(await db.deleteTag('missing'), 0);
    expect(() => db.renameTag('bills', '  '), throwsArgumentError);
  });

  test('watchFavoriteNodes joins live nodes and watchNodesByIds scopes ids',
      () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    const clock = HybridClock(
      physicalMillis: 1700000000000,
      counter: 1,
      deviceId: 'fav-test',
    );
    OrbitNode node(String id, String name, {bool deleted = false}) => OrbitNode(
          id: id,
          parentId: null,
          name: name,
          kind: NodeKind.fileNode,
          createdClock: clock,
          updatedClock: clock,
          deletedClock: deleted ? clock : null,
        );
    await db.saveNode(node('live', 'live.txt'));
    await db.saveNode(node('deleted', 'deleted.txt', deleted: true));
    expect(
      (await db.watchNodesByIds(['live', 'deleted', 'missing']).first)
          .map((row) => row.id)
          .toSet(),
      {'live', 'deleted'},
    );
    expect(await db.watchNodesByIds(const []).first, isEmpty);

    await db.addFavorite('live', createdAt: 1);
    await db.addFavorite('deleted', createdAt: 2);
    await db.addFavorite('missing', createdAt: 3);
    expect(
      (await db.watchFavoriteNodes().first).map((row) => row.id),
      ['live'],
    );
    await db.removeFavorite('live');
    expect(await db.watchFavoriteNodes().first, isEmpty);
  });

  test('store wrappers survive watch and restart semantics', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final favorites = FavoritesStore(db);
    final hidden = HiddenStore(db);
    final history = SearchHistoryStore(db);
    final playback = PlaybackPositionStore(db);

    await favorites.add('a');
    expect(await favorites.contains('a'), isTrue);
    expect(await favorites.watch().first, {'a'});
    expect(await favorites.toggle('a'), isFalse);
    await favorites.setFavorite('a', true);
    expect(await favorites.ids(), {'a'});

    await hidden.hide('b');
    expect(await hidden.isHidden('b'), isTrue);
    expect(await hidden.watch().first, {'b'});
    expect(await hidden.toggle('b'), isFalse);
    await hidden.show('b');
    expect(await hidden.ids(), isEmpty);

    await history.add('cats', usedAt: 3);
    await history.add('dogs', usedAt: 4);
    expect(await history.recentQueries(limit: 1), ['dogs']);
    expect((await history.recentSearches()).first.query, 'dogs');
    await history.clear();
    expect(await history.recentSearches(), isEmpty);

    await playback.save('c', 4321, updatedAt: 9);
    expect(await playback.positionMsFor('c'), 4321);
    expect((await playback.positionFor('c'))!.updatedAt, 9);
    await playback.clear('c');
    expect(await playback.positionMsFor('c'), isNull);
  });

  test('move resolves collisions, keeps flags, and rejects cycles', () async {
    final harness = await _harness();
    final service = harness.service;
    final dest = await service.createFolder(null, 'Dest');
    await service.importFile(dest, 'note.txt', utf8.encode('existing'));
    final source = await service.importFile(
      null,
      'note.txt',
      utf8.encode('moved bytes'),
    );
    await harness.db.addFavorite(source, createdAt: 5);
    await harness.db.setHidden(source, true);

    expect(await service.move(source, dest), 'note (2).txt');
    expect(await _namesOf(service, dest), 'note (2).txt,note.txt');
    expect((await harness.db.nodeById(source))!.name, 'note (2).txt');
    expect(await service.readFileBytes(source), utf8.encode('moved bytes'));
    expect(await harness.db.isFavorite(source), isTrue);
    expect(await harness.db.isHidden(source), isTrue);
    expect(await service.move(source, dest), 'note (2).txt');

    final parent = await service.createFolder(null, 'Parent');
    final child = await service.createFolder(parent, 'Child');
    await expectLater(
      service.move(parent, parent),
      throwsA(isA<VaultServiceException>()),
    );
    await expectLater(
      service.move(parent, child),
      throwsA(isA<VaultServiceException>()),
    );
    final file = await service.importFile(null, 'f.txt', utf8.encode('x'));
    await expectLater(
      service.move(file, file),
      throwsA(isA<VaultServiceException>()),
    );

    final names = await service.moveMany([source, file], dest);
    expect(names, ['note (2).txt', 'f.txt']);
    expect(await _namesOf(service, dest), 'f.txt,note (2).txt,note.txt');
    final history = await service.nodeHistory(source);
    expect(history.map((op) => op.kind), contains(OpKind.move));
    expect(history.map((op) => op.kind), contains(OpKind.rename));
    expect(history.every((op) => op.nodeId == source), isTrue);
  });

  test('copyNode deep copies folders, shares parts, and survives restore',
      () async {
    final harness = await _harness();
    final service = harness.service;
    final photos = await service.createFolder(null, 'Photos');
    final bytes = _pattern(300 * 1024, 2);
    final fileId = await service.importFile(photos, 'camera.bin', bytes);
    final noteId = await service.importFile(
      photos,
      'note.txt',
      utf8.encode('notes'),
    );

    final dest = await service.createFolder(null, 'Backup');
    final copiedFolder = await service.copyNode(photos, dest);
    expect(await _namesOf(service, dest), 'Photos');
    final copiedFile = (await service.childrenOf(copiedFolder))
        .singleWhere((row) => row.name == 'camera.bin');
    final copiedNote = (await service.childrenOf(copiedFolder))
        .singleWhere((row) => row.name == 'note.txt');
    expect(copiedFile.id, isNot(fileId));
    expect(await service.readFileBytes(copiedFile.id), bytes);
    expect(await service.readFileBytes(copiedNote.id), utf8.encode('notes'));

    final originalVersion = await harness.db.currentVersionWithParts(fileId);
    final copiedVersion =
        await harness.db.currentVersionWithParts(copiedFile.id);
    expect(copiedVersion!.version.id, isNot(originalVersion!.version.id));
    expect(copiedVersion.version.wrappedFileKey,
        originalVersion.version.wrappedFileKey);
    expect(copiedVersion.version.dedupHash, originalVersion.version.dedupHash);
    expect(copiedVersion.version.createdClock,
        originalVersion.version.createdClock);
    expect(
      copiedVersion.parts.map((part) => part.remoteFileId),
      originalVersion.parts.map((part) => part.remoteFileId),
    );
    expect(copiedVersion.parts.first.versionId, copiedVersion.version.id);

    await service.delete(fileId);
    await service.purge(fileId);
    expect(await service.readFileBytes(copiedFile.id), bytes);

    final duplicateId = await service.duplicate(noteId);
    expect(duplicateId, isNot(noteId));
    expect(await _namesOf(service, photos), 'note (2).txt,note.txt');
    expect(await service.readFileBytes(duplicateId), utf8.encode('notes'));
    final renamedCopy =
        await service.copyNode(noteId, photos, name: 'note.txt');
    expect((await harness.db.nodeById(renamedCopy))!.name, 'note (3).txt');

    final copyIntoRoot = await service.copyNode(photos, null);
    expect(
      (await harness.db.nodeById(copyIntoRoot))!.name,
      'Photos (2)',
    );
    final nestedCopy = await service.childrenOf(copyIntoRoot);
    expect(nestedCopy.map((row) => row.name), [
      'note (2).txt',
      'note (3).txt',
      'note.txt',
    ]);
    await expectLater(
      service.copyNode(photos, photos),
      throwsA(isA<VaultServiceException>()),
    );

    final restoredDb = OrbitDatabase.memory();
    addTearDown(restoredDb.close);
    await VaultService.restore(
      restoredDb,
      harness.session,
      harness.gateway,
      harness.metadataGateway,
    );
    final restored = VaultService(
      db: restoredDb,
      gateway: harness.gateway,
      metadataGateway: harness.metadataGateway,
      session: harness.session,
      clockFactory: harness.clock,
      appDirectory: harness.appDirectory,
      vaultRoot: harness.dataDirectory,
    );
    expect(
      (await restored.childrenOf(dest)).map((row) => row.id),
      [copiedFolder],
    );
    final restoredChildren = await restored.childrenOf(copiedFolder);
    expect(restoredChildren.map((row) => row.name), ['camera.bin', 'note.txt']);
    expect(
      await restored.readFileBytes(
        restoredChildren.singleWhere((row) => row.name == 'camera.bin').id,
      ),
      bytes,
    );
  });

  test('copy duplicates local parity and bundle membership', () async {
    final harness = await _harness();
    final service = harness.service;
    final plain = _pattern(1000, 9);
    final upload = await uploadFile(
      plaintext: plain,
      fileKey: Uint8List.fromList(List<int>.generate(32, (i) => i + 5)),
      wrappingKey: harness.session.filewrapKey,
      dedupSecret: harness.session.dedupKey,
      blockSize: 128,
      partBlockCount: 2,
      uploadId: 'parity-copy',
      nodeId: 'node-parity-copy',
      gateway: harness.gateway,
      clockFactory: harness.clock,
    );
    final originalId = await service.finalizeImport(
      parentId: null,
      name: 'multi.bin',
      version: upload.version,
      parts: upload.parts,
      clock: harness.clock(),
    );
    final originalParity = await harness.db.parityFor(upload.version.id);
    expect(originalParity, isNotNull);
    expect(originalParity!.shardPaths, hasLength(2));

    final copiedId = await service.copyNode(originalId, null);
    final copiedVersion = await harness.db.currentVersionWithParts(copiedId);
    final copiedParity = await harness.db.parityFor(copiedVersion!.version.id);
    expect(copiedParity, isNotNull);
    expect(copiedParity!.set.shardSize, originalParity.set.shardSize);
    expect(copiedParity.shardPaths, [
      p.join('parity', copiedVersion.version.id, 'parity-0.bin'),
      p.join('parity', copiedVersion.version.id, 'parity-1.bin'),
    ]);
    for (var i = 0; i < 2; i++) {
      final originalFile = File(
          p.join(harness.dataDirectory.path, originalParity.shardPaths[i]));
      final copiedFile =
          File(p.join(harness.dataDirectory.path, copiedParity.shardPaths[i]));
      expect(copiedFile.existsSync(), isTrue);
      expect(copiedFile.readAsBytesSync(), originalFile.readAsBytesSync());
    }
    expect(await service.readFileBytes(copiedId), plain);

    final bundleIds = await service.importFilesBundled([
      (parentId: null, name: 'one.txt', bytes: utf8.encode('alpha')),
      (parentId: null, name: 'two.txt', bytes: utf8.encode('beta')),
    ]);
    final bundledCopy = await service.copyNode(bundleIds.first, null);
    expect(await service.readFileBytes(bundledCopy), utf8.encode('alpha'));
    final originalEntry = await harness.db.bundleEntryForVersion(
      (await harness.db.currentVersionWithParts(bundleIds.first))!.version.id,
    );
    final copiedEntry = await harness.db.bundleEntryForVersion(
      (await harness.db.currentVersionWithParts(bundledCopy))!.version.id,
    );
    expect(copiedEntry, isNotNull);
    expect(copiedEntry!.bundleId, originalEntry!.bundleId);
    expect(copiedEntry.bundleOffset, originalEntry.bundleOffset);
    expect(copiedEntry.length, originalEntry.length);

    await service.delete(bundleIds.first);
    await service.purge(bundleIds.first);
    expect(await service.readFileBytes(bundledCopy), utf8.encode('alpha'));
  });

  test('batch move, copy, delete, restore, purge, rename, and empty trash',
      () async {
    final harness = await _harness();
    final service = harness.service;
    final dest = await service.createFolder(null, 'Dest');
    final a = await service.importFile(null, 'a.txt', utf8.encode('a'));
    final b = await service.importFile(null, 'b.txt', utf8.encode('b'));
    final moved = await service.moveMany([a, b], dest);
    expect(moved, ['a.txt', 'b.txt']);

    final copies = await service.copyMany([a, b], dest);
    expect(copies, hasLength(2));
    expect(await _namesOf(service, dest), 'a (2).txt,a.txt,b (2).txt,b.txt');

    final renamed = await service.renameMany({
      a: 'alpha.txt',
      copies.first: 'gamma.txt',
    });
    expect(renamed, ['alpha.txt', 'gamma.txt']);
    expect((await harness.db.nodeById(a))!.name, 'alpha.txt');

    final gone = await service.importFile(null, 'gone.txt', utf8.encode('g'));
    final deleted = await service.deleteMany([a, gone, gone, 'missing']);
    expect(deleted, [a, gone]);
    expect(await service.trash(), hasLength(2));

    await service.purge(gone);
    // Restore collision: a new live alpha.txt now takes the old name.
    await service.importFile(dest, 'alpha.txt', utf8.encode('new'));
    final restored = await service.restoreMany([a, a, 'missing']);
    expect(restored, [a]);
    expect((await harness.db.nodeById(a))!.name, 'alpha (2).txt');
    expect((await harness.db.nodeById(a))!.deletedPhysical, isNull);

    await service.delete(b);
    final purged = await service.purgeMany([b, a]);
    expect(purged, [b]);
    expect(await harness.db.nodeById(b), isNull);
    expect(await harness.db.nodeById(a), isNotNull);

    final trashA = await service.importFile(null, 't1.txt', utf8.encode('t1'));
    final trashFolder = await service.createFolder(null, 'TrashFolder');
    final nested = await service.importFile(
      trashFolder,
      'nested.bin',
      _pattern(1024),
    );
    await service.delete(trashA);
    await service.delete(trashFolder);
    expect(await service.trash(), hasLength(2));
    final kept = await service.importFile(null, 'kept.txt', utf8.encode('k'));
    await service.emptyTrash();
    expect(await service.trash(), isEmpty);
    expect(await harness.db.nodeById(trashA), isNull);
    expect(await harness.db.nodeById(trashFolder), isNull);
    expect(await harness.db.nodeById(nested), isNull);
    expect(await service.readFileBytes(kept), utf8.encode('k'));
  });

  test('purge cleans favorites, hidden, playback, OCR, and tags', () async {
    final harness = await _harness();
    final service = harness.service;
    final id =
        await service.importFile(null, 'clean.txt', utf8.encode('clean'));
    await harness.db.addFavorite(id, createdAt: 1);
    await harness.db.setHidden(id, true);
    await harness.db.savePlaybackPosition(id, 999, 2);
    await harness.db.saveOcr(nodeId: id, text: 'text', updatedAt: 3);
    await harness.db.upsertTags(
      id,
      [(tag: 'keep', source: 'user', createdAt: 4)],
    );

    await service.delete(id);
    expect(await harness.db.isFavorite(id), isTrue);
    expect(await harness.db.isHidden(id), isTrue);
    expect((await harness.db.playbackPositionFor(id))!.positionMs, 999);
    await service.restoreNode(id);
    expect(await harness.db.isFavorite(id), isTrue);

    await service.delete(id);
    await service.purge(id);
    expect(await harness.db.isFavorite(id), isFalse);
    expect(await harness.db.isHidden(id), isFalse);
    expect(await harness.db.playbackPositionFor(id), isNull);
    expect(await harness.db.ocrFor(id), isNull);
    expect(await harness.db.tagsFor(id), isEmpty);
  });

  test('storageSummary counts live, trash, categories, folders, and duplicates',
      () async {
    final harness = await _harness();
    final service = harness.service;
    final photos = await service.createFolder(null, 'Photos');
    final docs = await service.createFolder(null, 'Docs');
    final gone = await service.createFolder(null, 'Gone');
    final imageBytes = _pattern(120, 3);
    final a = await service.importFile(photos, 'a.jpg', imageBytes);
    final b = await service.importFile(
      photos,
      'b.jpg',
      Uint8List.fromList(imageBytes),
    );
    await service.importFile(docs, 'doc.pdf', _pattern(300, 4));
    await service.importFile(null, 'song.mp3', _pattern(50, 5));
    final trashFile = await service.importFile(
      null,
      'old.bin',
      _pattern(70, 6),
    );
    await service.delete(trashFile);
    await service.importFile(gone, 'hidden.txt', _pattern(30, 7));
    await service.delete(gone);

    final summary = await service.storageSummary();
    expect(summary.liveBytes, 120 + 120 + 300 + 50);
    expect(summary.trashBytes, 70 + 30);
    expect(summary.plaintextBytes, 120 + 120 + 300 + 50 + 70 + 30);
    expect(summary.liveCiphertextBytes, summary.liveBytes + 4 * 40);
    expect(summary.trashCiphertextBytes, summary.trashBytes + 2 * 40);
    expect(summary.imagesBytes, 240);
    expect(summary.videosBytes, 0);
    expect(summary.audioBytes, 50);
    expect(summary.documentsBytes, 300);
    expect(summary.otherBytes, 0);
    expect(summary.categoryBytes['images'], 240);
    expect(summary.folderBytes, {'Photos': 240, 'Docs': 300});
    expect(summary.rootBytes, 50);
    expect(summary.largestFiles, hasLength(4));
    expect(summary.largestFiles.first.row.name, 'doc.pdf');
    expect(summary.largestFiles.first.size, 300);
    expect(summary.largestFiles.last.row.name, 'song.mp3');
    expect(summary.duplicateGroups, hasLength(1));
    final group = summary.duplicateGroups.single;
    expect(group.size, 120);
    expect(group.files.map((file) => file.row.id).toSet(), {a, b});
    expect(group.wastedBytes, 120);
    expect(await harness.db.storageSummary().then((s) => s.trashBytes), 100);
  });

  test('streaming export and temp names stay byte exact and sanitized',
      () async {
    final harness = await _harness();
    final service = harness.service;
    final bytes = _pattern(600 * 1024 + 100, 8);
    final id = await service.importFile(null, 'movie.bin', bytes);
    final outDir = Directory(p.join(harness.root.path, 'out'))
      ..createSync(recursive: true);
    final exported = File(p.join(outDir.path, 'exported.bin'));
    await service.exportNodeToFile(id, exported);
    expect(exported.readAsBytesSync(), bytes);

    final target = Directory(p.join(harness.root.path, 'tree-export'));
    final manifest = await service.exportAll(target);
    expect(manifest.failed, isEmpty);
    expect(
      File(p.join(target.path, 'movie.bin')).readAsBytesSync(),
      bytes,
    );

    final tempDir = Directory(p.join(harness.root.path, 'tmp'))..createSync();
    final named = await service.decryptToTempFile(
      id,
      directory: tempDir,
      fileName: '../evil/dir/movie.bin',
    );
    expect(p.dirname(named.path), tempDir.path);
    expect(p.basename(named.path), 'movie.bin');
    expect(named.readAsBytesSync(), bytes);

    final defaultNamed = await service.decryptToTempFile(
      id,
      directory: tempDir,
    );
    expect(p.extension(defaultNamed.path), '.bin');
    expect(p.basename(defaultNamed.path), isNot('movie.bin'));
    expect(defaultNamed.readAsBytesSync(), bytes);
  });
}
