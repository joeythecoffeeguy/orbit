import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'cipher_loader_stub.dart'
    if (dart.library.ui) 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart'
    show openCipherOnAndroid;
import 'package:sqlite3/open.dart' show OperatingSystem, open;
import 'package:sqlite3/sqlite3.dart' show Database, sqlite3;

import '../core_crypto/block_crypto.dart';
import '../core_models/file_kinds.dart';
import '../core_models/models.dart';
import '../ocr/ocr_service.dart' show maxOcrTextChars;
import '../ocr/tagging.dart';

part 'database.g.dart';

/// Opening or converting the local database failed in a way the bootstrap
/// failure screen can show. Messages never contain key material.
class DatabaseEncryptionError implements Exception {
  const DatabaseEncryptionError(this.message);

  final String message;

  @override
  String toString() => 'DatabaseEncryptionError: $message';
}

/// The SQLCipher key for [masterKey], as 64 lowercase hex characters.
///
/// Derivation is [deriveOrbitKey] with the label `database`, so the database
/// key differs from the master key and from every other derived key.
/// SQLCipher accepts a passphrase, which it stretches with PBKDF2, or a raw
/// key written as a hex blob literal, `x'<hex>'`. The raw form is used (see
/// [_keySetup]) because the derived bytes already are a full entropy 32 byte
/// key, which removes passphrase and PBKDF2 ambiguity between platforms.
/// Only this derived hex reaches the cipher. The master key itself is never
/// written to disk or logs.
String databaseKeyFor(List<int> masterKey) {
  if (masterKey.length != 32) {
    throw ArgumentError.value(masterKey.length, 'masterKey');
  }
  final derived = deriveOrbitKey(masterKey, 'database');
  return derived.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

@DataClassName('NodeRow')
@TableIndex(name: 'nodes_parent_id', columns: {#parentId})
@TableIndex(name: 'nodes_name', columns: {#name})
@TableIndex(
  name: 'nodes_parent_kind_name',
  columns: {#parentId, #kind, #name, #id},
)
@TableIndex(
  name: 'nodes_kind_updated',
  columns: {#kind, #updatedPhysical, #updatedCounter, #updatedDevice, #id},
)
class Nodes extends Table {
  TextColumn get id => text()();
  TextColumn get parentId => text().nullable()();
  TextColumn get name => text()();
  IntColumn get kind => integer()();
  IntColumn get createdPhysical => integer()();
  IntColumn get createdCounter => integer()();
  TextColumn get createdDevice => text()();
  IntColumn get updatedPhysical => integer()();
  IntColumn get updatedCounter => integer()();
  TextColumn get updatedDevice => text()();
  IntColumn get deletedPhysical => integer().nullable()();
  IntColumn get deletedCounter => integer().nullable()();
  TextColumn get deletedDevice => text().nullable()();

  /// Lowercase extension with leading dot for files, empty for folders.
  /// Maintained on every node write so category counts use an index instead
  /// of scanning every row and calling lower(name).
  TextColumn get ext => text().withDefault(const Constant(''))();

  /// Category index kept for schema v7 compatibility with 0.33 vaults:
  /// `-1` for folders, or [FileCategory.index] for files.
  IntColumn get category => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('FileVersionRow')
@TableIndex(
  name: 'file_versions_node_created',
  columns: {#nodeId, #createdPhysical, #createdCounter, #createdDevice},
)
class FileVersions extends Table {
  TextColumn get id => text()();
  TextColumn get nodeId => text()();
  IntColumn get size => integer()();
  IntColumn get blockSize => integer()();
  IntColumn get partBlockCount => integer()();
  IntColumn get totalBlocks => integer()();
  BlobColumn get wrappedFileKey => blob()();
  TextColumn get dedupHash => text()();
  IntColumn get createdPhysical => integer()();
  IntColumn get createdCounter => integer()();
  TextColumn get createdDevice => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PartRow')
@TableIndex(
  name: 'parts_version_number',
  columns: {#versionId, #partNumber},
)
class Parts extends Table {
  TextColumn get id => text()();
  TextColumn get versionId => text()();
  IntColumn get partNumber => integer()();
  TextColumn get chatId => text()();
  IntColumn get messageId => integer()();
  TextColumn get remoteFileId => text()();
  TextColumn get remoteUniqueId => text()();
  IntColumn get offset => integer()();
  IntColumn get size => integer()();
  IntColumn get blockCount => integer()();
  TextColumn get bundleId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BundleRow')
class Bundles extends Table {
  TextColumn get id => text()();
  IntColumn get size => integer()();
  IntColumn get blockSize => integer()();
  IntColumn get totalBlocks => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BundleEntryRow')
class BundleEntries extends Table {
  TextColumn get versionId => text()();
  TextColumn get bundleId => text()();
  IntColumn get bundleOffset => integer()();
  IntColumn get length => integer()();

  @override
  Set<Column> get primaryKey => {versionId, bundleId};
}

@DataClassName('OpRow')
class Ops extends Table {
  TextColumn get id => text()();
  IntColumn get physical => integer()();
  IntColumn get counter => integer()();
  TextColumn get deviceId => text()();
  IntColumn get kind => integer()();
  BlobColumn get payload => blob()();
  IntColumn get appliedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('JobRow')
class Jobs extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  IntColumn get state => integer()();
  TextColumn get payload => text()();
  IntColumn get attempts => integer()();
  IntColumn get nextRunAt => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  /// Schema v7 compatibility columns for 0.33 vaults, populated from the
  /// JSON payload on writes.
  IntColumn get priority => integer().nullable()();
  IntColumn get staging => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CacheBlockRow')
class CacheBlocks extends Table {
  TextColumn get partId => text()();
  IntColumn get blockIndex => integer()();
  TextColumn get filePath => text()();
  IntColumn get size => integer()();
  IntColumn get lastAccessedAt => integer()();

  @override
  Set<Column> get primaryKey => {partId, blockIndex};
}

@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DataClassName('ParitySetRow')
class ParitySets extends Table {
  TextColumn get versionId => text()();
  IntColumn get k => integer()();
  IntColumn get parityCount => integer()();
  IntColumn get shardSize => integer()();
  IntColumn get totalSize => integer()();

  @override
  Set<Column> get primaryKey => {versionId};
}

@DataClassName('ParityShardRow')
class ParityShards extends Table {
  TextColumn get versionId => text()();
  IntColumn get shardIndex => integer()();
  TextColumn get path => text()();

  @override
  Set<Column> get primaryKey => {versionId, shardIndex};
}

@DataClassName('NodeOcrRow')
class NodeOcr extends Table {
  TextColumn get nodeId => text()();
  TextColumn get versionId => text().nullable()();
  // Named `content` in Dart so the getter does not shadow drift's text()
  // builder; the SQL column stays `text`.
  TextColumn get content => text().named('text')();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {nodeId};
}

extension NodeOcrRowText on NodeOcrRow {
  String get text => content;
}

@DataClassName('NodeTagRow')
@TableIndex(name: 'node_tags_tag', columns: {#tag})
class NodeTags extends Table {
  TextColumn get nodeId => text()();
  TextColumn get tag => text()();
  TextColumn get source => text()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {nodeId, tag};
}

@DataClassName('FavoriteRow')
class Favorites extends Table {
  TextColumn get nodeId => text()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {nodeId};
}

@DataClassName('HiddenNodeRow')
class HiddenNodes extends Table {
  TextColumn get nodeId => text()();

  @override
  Set<Column> get primaryKey => {nodeId};
}

@DataClassName('RecentSearchRow')
class RecentSearchEntries extends Table {
  @override
  String get tableName => 'recent_searches';

  TextColumn get query => text()();
  IntColumn get usedAt => integer()();

  @override
  Set<Column> get primaryKey => {query};
}

@DataClassName('PlaybackPositionRow')
class PlaybackPositions extends Table {
  TextColumn get nodeId => text()();
  IntColumn get positionMs => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {nodeId};
}

/// One paged folder row with the metadata the Library row shows: child count
/// for folders, newest version size for files. Fetching these with the page
/// removes the separate counts and sizes watchers and their IN lists.
class ChildPageEntry {
  const ChildPageEntry({required this.row, this.childCount, this.size});

  final NodeRow row;
  final int? childCount;
  final int? size;
}

/// One live file row in a category page with its newest version size.
class CategoryFileEntry {
  const CategoryFileEntry({required this.row, this.size});

  final NodeRow row;
  final int? size;
}

/// Live node counts and current-version bytes across the whole vault for
/// the Library home. [apps] and [appsBytes] cover `.apk` files only; they
/// stay part of [other] and [otherBytes], so Apps is an extra lens over
/// that subset rather than its own category.
class LibrarySummary {
  const LibrarySummary({
    required this.files,
    required this.folders,
    required this.images,
    required this.videos,
    required this.audio,
    required this.documents,
    required this.apps,
    required this.imagesBytes,
    required this.videosBytes,
    required this.audioBytes,
    required this.documentsBytes,
    required this.otherBytes,
    required this.appsBytes,
  });

  final int files;
  final int folders;
  final int images;
  final int videos;
  final int audio;
  final int documents;
  final int apps;
  final int imagesBytes;
  final int videosBytes;
  final int audioBytes;
  final int documentsBytes;
  final int otherBytes;
  final int appsBytes;

  int get other {
    final rest = files - images - videos - audio - documents;
    return rest < 0 ? 0 : rest;
  }
}

/// One tag with how many nodes currently carry it.
class TagCount {
  const TagCount({required this.tag, required this.count});

  final String tag;
  final int count;

  int get nodeCount => count;
}

/// One file row with its current version plaintext size.
class StorageFileEntry {
  const StorageFileEntry({required this.row, required this.size});

  final NodeRow row;
  final int size;

  String get id => row.id;
  String get name => row.name;
}

/// Files sharing one dedup hash on their current version.
class DuplicateGroup {
  const DuplicateGroup({
    required this.dedupHash,
    required this.size,
    required this.files,
  });

  final String dedupHash;
  final int size;
  final List<StorageFileEntry> files;

  String get hash => dedupHash;
  int get count => files.length;
  int get wastedBytes => size * (files.length - 1);
  int get reclaimableBytes => wastedBytes;
  List<String> get nodeIds => [for (final file in files) file.row.id];
}

/// Live bytes stored under one top-level folder.
class FolderStorage {
  const FolderStorage({required this.row, required this.bytes});

  final NodeRow row;
  final int bytes;

  String get id => row.id;
  String get name => row.name;
}

/// Storage numbers for the dashboard and duplicate finder. Category and
/// top-level folder bytes cover live files; trash is reported separately.
class StorageSummary {
  const StorageSummary({
    required this.liveBytes,
    required this.trashBytes,
    required this.liveCiphertextBytes,
    required this.trashCiphertextBytes,
    required this.categoryBytes,
    required this.topLevelFolders,
    required this.rootBytes,
    required this.largestFiles,
    required this.duplicateGroups,
  });

  final int liveBytes;
  final int trashBytes;
  final int liveCiphertextBytes;
  final int trashCiphertextBytes;

  /// Live bytes per [FileCategory.name] key, always with all five keys.
  final Map<String, int> categoryBytes;
  final List<FolderStorage> topLevelFolders;
  final int rootBytes;
  final List<StorageFileEntry> largestFiles;
  final List<DuplicateGroup> duplicateGroups;

  int get plaintextBytes => liveBytes + trashBytes;
  int get ciphertextBytes => liveCiphertextBytes + trashCiphertextBytes;
  int get totalBytes => plaintextBytes;
  int get totalPlaintextBytes => plaintextBytes;
  int get totalCiphertextBytes => ciphertextBytes;
  int get livePlaintextBytes => liveBytes;
  int get trashPlaintextBytes => trashBytes;

  int get imagesBytes => categoryBytes['images'] ?? 0;
  int get videosBytes => categoryBytes['videos'] ?? 0;
  int get audioBytes => categoryBytes['audio'] ?? 0;
  int get documentsBytes => categoryBytes['documents'] ?? 0;
  int get otherBytes => categoryBytes['other'] ?? 0;

  Map<String, int> get folderBytes => {
        for (final folder in topLevelFolders) folder.name: folder.bytes,
      };
  Map<String, int> get folderBytesById => {
        for (final folder in topLevelFolders) folder.id: folder.bytes,
      };
}

class VersionWithParts {
  const VersionWithParts({required this.version, required this.parts});

  final FileVersion version;
  final List<PartRef> parts;
}

/// One member of a bundle stream. [version] is the member file's own
/// version row with no parts of its own. [entry] maps that version id to
/// its offset and length inside the bundle plaintext.
class BundleMember {
  const BundleMember({required this.version, required this.entry});

  final FileVersion version;
  final BundleEntry entry;
}

class VersionParity {
  const VersionParity({required this.set, required this.shardPaths});

  final ParitySetRow set;
  final List<String> shardPaths;
}

const _cursorSep = '\u001f';

/// Encodes [row]'s (kind, name, id) tuple as the cursor for the next
/// [OrbitDatabase.childrenPage] call.
String childrenPageCursorOf(NodeRow row) =>
    '${row.kind}$_cursorSep${row.name}$_cursorSep${row.id}';

@DriftDatabase(
  tables: [
    Nodes,
    FileVersions,
    Parts,
    Bundles,
    BundleEntries,
    Ops,
    Jobs,
    CacheBlocks,
    Settings,
    ParitySets,
    ParityShards,
    NodeOcr,
    NodeTags,
    Favorites,
    HiddenNodes,
    RecentSearchEntries,
    PlaybackPositions,
  ],
)
class OrbitDatabase extends _$OrbitDatabase {
  OrbitDatabase(super.executor);

  factory OrbitDatabase.memory() {
    _ensureCipherLoader();
    return OrbitDatabase(NativeDatabase.memory());
  }

  /// Opens [file] encrypted with SQLCipher under [databaseKeyHex].
  ///
  /// A plaintext file left by an older build is converted in place first
  /// (see [_migratePlaintext]). A file that is neither empty, plaintext
  /// SQLite, nor a readable SQLCipher database fails through the cipher on
  /// first use.
  factory OrbitDatabase.at(File file, {required String databaseKeyHex}) {
    _checkDatabaseKeyHex(databaseKeyHex);
    _ensureCipherLoader();
    _migratePlaintextFileIfNeeded(file, databaseKeyHex);
    if (Platform.isAndroid) {
      return OrbitDatabase(
        NativeDatabase.createInBackground(
          file,
          setup: _keySetup(databaseKeyHex),
          isolateSetup: _androidCipherIsolateSetup,
        ),
      );
    }
    return OrbitDatabase(
      NativeDatabase(file, setup: _keySetup(databaseKeyHex)),
    );
  }

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          for (final statement in _ftsStatements) {
            await customStatement(statement);
          }
          for (final statement in _partialIndexStatements) {
            await customStatement(statement);
          }
          for (final statement in _performanceIndexStatements) {
            await customStatement(statement);
          }
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(paritySets);
            await m.createTable(parityShards);
          }
          if (from < 4) {
            await m.addColumn(nodes, nodes.ext);
            await _backfillNodeExtensions();
            // v3 indexes lacked trailing tie-break columns. v4 is still
            // unshipped, so replace them in the same step.
            await customStatement(
                'DROP INDEX IF EXISTS nodes_parent_kind_name');
            await customStatement('DROP INDEX IF EXISTS nodes_kind_updated');
            await m.createIndex(nodesParentKindName);
            await m.createIndex(nodesKindUpdated);
            await m.createIndex(fileVersionsNodeCreated);
            await m.createIndex(partsVersionNumber);
            for (final statement in _partialIndexStatements) {
              await customStatement(statement);
            }
          }
          if (from < 5) {
            await m.createTable(nodeOcr);
            await m.createTable(nodeTags);
            await m.createIndex(nodeTagsTag);
          }
          if (from < 6) {
            await m.createTable(favorites);
            await m.createTable(hiddenNodes);
            await m.createTable(recentSearchEntries);
            await m.createTable(playbackPositions);
          }
          if (from < 7) {
            if (!await _tableHasColumn('nodes', 'category')) {
              await m.addColumn(nodes, nodes.category);
            }
            if (!await _tableHasColumn('jobs', 'priority')) {
              await m.addColumn(jobs, jobs.priority);
            }
            if (!await _tableHasColumn('jobs', 'staging')) {
              await m.addColumn(jobs, jobs.staging);
            }
            await _backfillNodeCategories();
            await _backfillJobColumns();
          }
        },
        beforeOpen: (details) async {
          for (final statement in _performanceIndexStatements) {
            await customStatement(statement);
          }
        },
      );

  Future<bool> _tableHasColumn(String table, String column) async {
    final rows = await customSelect('PRAGMA table_info($table)').get();
    for (final row in rows) {
      if (row.read<String>('name') == column) return true;
    }
    return false;
  }

  Future<List<NodeRow>> childrenOf(String? parentId) {
    final filter = parentId == null ? 'parent_id IS NULL' : 'parent_id = ?';
    return customSelect(
      'SELECT * FROM nodes WHERE $filter AND deleted_physical IS NULL '
      'ORDER BY kind ASC, name ASC, id ASC',
      variables: parentId == null ? const [] : [Variable.withString(parentId)],
      readsFrom: {nodes},
    ).map((row) => nodes.map(row.data)).get();
  }

  Stream<List<NodeRow>> watchChildrenOf(String? parentId) {
    final filter = parentId == null ? 'parent_id IS NULL' : 'parent_id = ?';
    return customSelect(
      'SELECT * FROM nodes WHERE $filter AND deleted_physical IS NULL '
      'ORDER BY kind ASC, name ASC, id ASC',
      variables: parentId == null ? const [] : [Variable.withString(parentId)],
      readsFrom: {nodes},
    ).map((row) => nodes.map(row.data)).watch();
  }

  /// One page of children ordered like [childrenOf], after the cursor tuple
  /// in [afterKindNameId] (see [childrenPageCursorOf]; a plain row id also
  /// works and is resolved to its tuple). Cursor paging on (kind, name, id)
  /// rather than OFFSET, so inserts before the cursor do not shift later
  /// pages, and the nodes_parent_kind_name index serves the order.
  Future<List<NodeRow>> childrenPage(
    String? parentId, {
    required int limit,
    required String? afterKindNameId,
  }) async {
    _checkPageLimit(limit);
    final cursor = await _resolveChildrenCursor(afterKindNameId);
    final query = _childrenPageQuery(parentId, limit, cursor);
    return customSelect(
      query.sql,
      variables: query.variables,
      readsFrom: {nodes},
    ).map((row) => nodes.map(row.data)).get();
  }

  /// [childrenPage] as a stream, for the first page plus reloads when the
  /// nodes table changes.
  Stream<List<NodeRow>> watchChildrenPage(
    String? parentId, {
    required int limit,
    String? afterKindNameId,
  }) async* {
    _checkPageLimit(limit);
    final cursor = await _resolveChildrenCursor(afterKindNameId);
    final query = _childrenPageQuery(parentId, limit, cursor);
    yield* customSelect(
      query.sql,
      variables: query.variables,
      readsFrom: {nodes},
    ).map((row) => nodes.map(row.data)).watch();
  }

  /// One page of children with folder child counts and file sizes included.
  Future<List<ChildPageEntry>> childrenPageWithMeta(
    String? parentId, {
    required int limit,
    required String? afterKindNameId,
  }) async {
    _checkPageLimit(limit);
    final cursor = await _resolveChildrenCursor(afterKindNameId);
    final query = _childrenPageWithMetaQuery(parentId, limit, cursor);
    final rows = await customSelect(
      query.sql,
      variables: query.variables,
      readsFrom: {nodes, fileVersions},
    ).get();
    return [for (final row in rows) _childEntryFromRow(row)];
  }

  /// [childrenPageWithMeta] as a stream, for the first page plus reloads when
  /// nodes or file versions change.
  Stream<List<ChildPageEntry>> watchChildrenPageWithMeta(
    String? parentId, {
    required int limit,
    String? afterKindNameId,
  }) async* {
    _checkPageLimit(limit);
    final cursor = await _resolveChildrenCursor(afterKindNameId);
    final query = _childrenPageWithMetaQuery(parentId, limit, cursor);
    yield* customSelect(
      query.sql,
      variables: query.variables,
      readsFrom: {nodes, fileVersions},
    ).map((row) => _childEntryFromRow(row)).watch();
  }

  ChildPageEntry _childEntryFromRow(QueryRow row) => ChildPageEntry(
        row: nodes.map(row.data),
        childCount: row.readNullable<int>('child_count'),
        size: row.readNullable<int>('size'),
      );

  ({String sql, List<Variable<Object>> variables}) _childrenPageWithMetaQuery(
    String? parentId,
    int limit,
    ({int kind, String name, String id})? cursor,
  ) {
    final parentFilter =
        parentId == null ? 'n.parent_id IS NULL' : 'n.parent_id = ?';
    final variables = <Variable<Object>>[
      if (parentId != null) Variable.withString(parentId),
    ];
    var where = '$parentFilter AND n.deleted_physical IS NULL';
    if (cursor != null) {
      where += ' AND (n.kind, n.name, n.id) > (?, ?, ?)';
      variables.addAll([
        Variable.withInt(cursor.kind),
        Variable.withString(cursor.name),
        Variable.withString(cursor.id),
      ]);
    }
    variables.add(Variable.withInt(limit));
    return (
      sql: 'SELECT n.*, '
          'CASE WHEN n.kind = 0 THEN ('
          'SELECT COUNT(*) FROM nodes c '
          'WHERE c.parent_id = n.id AND c.deleted_physical IS NULL'
          ') ELSE NULL END AS child_count, '
          'CASE WHEN n.kind = 1 THEN ('
          'SELECT fv.size FROM file_versions fv WHERE fv.node_id = n.id '
          'ORDER BY fv.created_physical DESC, fv.created_counter DESC, '
          'fv.created_device DESC LIMIT 1'
          ') ELSE NULL END AS size '
          'FROM nodes n WHERE $where '
          'ORDER BY n.kind ASC, n.name ASC, n.id ASC LIMIT ?',
      variables: variables,
    );
  }

  void _checkPageLimit(int limit) {
    if (limit <= 0) throw ArgumentError.value(limit, 'limit');
  }

  Future<({int kind, String name, String id})?> _resolveChildrenCursor(
    String? cursor,
  ) async {
    if (cursor == null) return null;
    final firstSep = cursor.indexOf(_cursorSep);
    if (firstSep < 0) {
      final row = await (select(nodes)..where((t) => t.id.equals(cursor)))
          .getSingleOrNull();
      if (row == null) {
        throw ArgumentError.value(cursor, 'afterKindNameId', 'unknown cursor');
      }
      return (kind: row.kind, name: row.name, id: row.id);
    }
    final lastSep = cursor.lastIndexOf(_cursorSep);
    final kind = int.tryParse(cursor.substring(0, firstSep));
    if (lastSep <= firstSep || kind == null) {
      throw ArgumentError.value(cursor, 'afterKindNameId', 'malformed cursor');
    }
    return (
      kind: kind,
      name: cursor.substring(firstSep + 1, lastSep),
      id: cursor.substring(lastSep + 1),
    );
  }

  ({String sql, List<Variable<Object>> variables}) _childrenPageQuery(
    String? parentId,
    int limit,
    ({int kind, String name, String id})? cursor,
  ) {
    final parentFilter =
        parentId == null ? 'parent_id IS NULL' : 'parent_id = ?';
    final variables = <Variable<Object>>[
      if (parentId != null) Variable.withString(parentId),
    ];
    var where = '$parentFilter AND deleted_physical IS NULL';
    if (cursor != null) {
      where += ' AND (kind, name, id) > (?, ?, ?)';
      variables.addAll([
        Variable.withInt(cursor.kind),
        Variable.withString(cursor.name),
        Variable.withString(cursor.id),
      ]);
    }
    variables.add(Variable.withInt(limit));
    return (
      sql: 'SELECT * FROM nodes WHERE $where '
          'ORDER BY kind ASC, name ASC, id ASC LIMIT ?',
      variables: variables,
    );
  }

  static const int _recentPageCandidates = 1000;
  static const int _recentVisibleLimit = 200;
  static const int _recentMaxScan = 10000;

  /// The newest visible files, newest first, capped at 200. Candidates come
  /// from the (kind, updated) index; trashed ancestors are checked in batched
  /// levels (a handful of IN queries) instead of one select per row per level.
  /// Extra candidate pages load only when trashed files hide the first page.
  Stream<List<NodeRow>> watchRecentFiles() {
    final rows = customSelect(
      'SELECT * FROM nodes WHERE kind = ? AND deleted_physical IS NULL '
      'ORDER BY updated_physical DESC, updated_counter DESC, '
      'updated_device DESC, id ASC LIMIT $_recentPageCandidates',
      variables: [Variable.withInt(NodeKind.fileNode.index)],
      readsFrom: {nodes},
    ).map((row) => nodes.map(row.data)).watch();
    return rows.asyncMap(_visibleRecent);
  }

  Future<List<NodeRow>> _recentCandidates(int offset) {
    return customSelect(
      'SELECT * FROM nodes WHERE kind = ? AND deleted_physical IS NULL '
      'ORDER BY updated_physical DESC, updated_counter DESC, '
      'updated_device DESC, id ASC LIMIT $_recentPageCandidates OFFSET ?',
      variables: [
        Variable.withInt(NodeKind.fileNode.index),
        Variable.withInt(offset),
      ],
      readsFrom: {nodes},
    ).map((row) => nodes.map(row.data)).get();
  }

  Future<List<NodeRow>> _visibleRecent(List<NodeRow> rows) async {
    final visible = <NodeRow>[];
    var candidates = rows;
    var offset = 0;
    while (candidates.isNotEmpty) {
      final batch = await _visibleBatch(candidates);
      for (final row in batch) {
        if (visible.length >= _recentVisibleLimit) return visible;
        visible.add(row);
      }
      if (candidates.length < _recentPageCandidates ||
          offset >= _recentMaxScan) {
        break;
      }
      offset += candidates.length;
      candidates = await _recentCandidates(offset);
    }
    return visible;
  }

  Future<List<NodeRow>> _visibleBatch(List<NodeRow> rows) async {
    if (rows.isEmpty) return const <NodeRow>[];
    final alive = List<bool>.filled(rows.length, true);
    final current = [for (final row in rows) row.parentId];
    final seen = [
      for (final row in rows) <String>{row.id}
    ];
    final parents = <String, ({String? parentId, bool deleted})?>{};
    var depth = 0;
    var pending = true;
    while (pending && depth < 32) {
      final missing = <String>{};
      for (var i = 0; i < rows.length; i++) {
        if (!alive[i]) continue;
        final parentId = current[i];
        if (parentId == null) continue;
        if (!seen[i].add(parentId)) {
          alive[i] = false;
          continue;
        }
        if (!parents.containsKey(parentId)) missing.add(parentId);
      }
      if (missing.isNotEmpty) await _loadParents(missing, parents);
      pending = false;
      for (var i = 0; i < rows.length; i++) {
        if (!alive[i]) continue;
        final parentId = current[i];
        if (parentId == null) continue;
        final info = parents[parentId];
        if (info == null || info.deleted) {
          alive[i] = false;
          continue;
        }
        current[i] = info.parentId;
        if (info.parentId != null) pending = true;
      }
      depth++;
    }
    if (depth >= 32) {
      for (var i = 0; i < rows.length; i++) {
        if (alive[i] && current[i] != null) alive[i] = false;
      }
    }
    return [
      for (var i = 0; i < rows.length; i++)
        if (alive[i]) rows[i],
    ];
  }

  Future<void> _loadParents(
    Set<String> ids,
    Map<String, ({String? parentId, bool deleted})?> parents,
  ) async {
    final list = ids.toList(growable: false);
    for (var start = 0; start < list.length; start += 500) {
      final end = start + 500 < list.length ? start + 500 : list.length;
      final chunk = list.sublist(start, end);
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await customSelect(
        'SELECT id, parent_id, deleted_physical FROM nodes '
        'WHERE id IN ($placeholders)',
        variables: [for (final id in chunk) Variable.withString(id)],
        readsFrom: {nodes},
      ).get();
      for (final row in rows) {
        parents[row.read<String>('id')] = (
          parentId: row.readNullable<String>('parent_id'),
          deleted: row.readNullable<int>('deleted_physical') != null,
        );
      }
      for (final id in chunk) {
        parents.putIfAbsent(id, () => null);
      }
    }
  }

  static const int _categoryPageCandidates = 1000;
  static const int _categoryMaxScan = 10000;
  static const int _categoryMaxLimit = 1000;

  /// Live files in one category across the whole vault, newest first, capped
  /// at [limit] visible rows. A null filter (or [FileFilter.all]) returns
  /// every live file. Candidates come from the live (kind, ext) index in pages
  /// of 1000, and trashed ancestors are filtered with [_visibleBatch] so files
  /// inside trashed folders stay hidden. Sizes come from the newest version
  /// row and update the stream too.
  Stream<List<CategoryFileEntry>> watchCategoryFiles(
    FileFilter? filter, {
    int limit = 500,
  }) {
    if (limit <= 0) throw ArgumentError.value(limit, 'limit');
    final capped = limit > _categoryMaxLimit ? _categoryMaxLimit : limit;
    final query = _categoryFilesQuery(filter, _categoryPageCandidates, 0);
    final rows = customSelect(
      query.sql,
      variables: query.variables,
      readsFrom: {nodes, fileVersions},
    ).map(_categoryEntryFromRow).watch();
    return rows.asyncMap(
      (candidates) => _visibleCategoryFiles(candidates, filter, capped),
    );
  }

  CategoryFileEntry _categoryEntryFromRow(QueryRow row) => CategoryFileEntry(
        row: nodes.map(row.data),
        size: row.readNullable<int>('size'),
      );

  Future<List<CategoryFileEntry>> _categoryCandidates(
    FileFilter? filter,
    int offset,
  ) async {
    final query = _categoryFilesQuery(filter, _categoryPageCandidates, offset);
    final rows = await customSelect(
      query.sql,
      variables: query.variables,
      readsFrom: {nodes, fileVersions},
    ).get();
    return [for (final row in rows) _categoryEntryFromRow(row)];
  }

  Future<List<CategoryFileEntry>> _visibleCategoryFiles(
    List<CategoryFileEntry> candidates,
    FileFilter? filter,
    int limit,
  ) async {
    final visible = <CategoryFileEntry>[];
    var page = candidates;
    var offset = 0;
    while (page.isNotEmpty) {
      final alive = await _visibleBatch([for (final e in page) e.row]);
      final aliveIds = {for (final row in alive) row.id};
      for (final entry in page) {
        if (!aliveIds.contains(entry.row.id)) continue;
        if (visible.length >= limit) return visible;
        visible.add(entry);
      }
      if (page.length < _categoryPageCandidates || offset >= _categoryMaxScan) {
        break;
      }
      offset += page.length;
      if (offset >= _categoryMaxScan) break;
      page = await _categoryCandidates(filter, offset);
    }
    return visible;
  }

  List<String> _extensionsForFilter(FileFilter? filter) => switch (filter) {
        null || FileFilter.all => const <String>[],
        FileFilter.images => photoExtensions.toList()..sort(),
        FileFilter.videos => videoExtensions.toList()..sort(),
        FileFilter.audio => audioExtensions.toList()..sort(),
        FileFilter.documents => documentExtensions.toList()..sort(),
        FileFilter.other => {
            ...photoExtensions,
            ...videoExtensions,
            ...audioExtensions,
            ...documentExtensions,
          }.toList()
            ..sort(),
      };

  ({String sql, List<Variable<Object>> variables}) _categoryFilesQuery(
    FileFilter? filter,
    int limit,
    int offset,
  ) {
    final variables = <Variable<Object>>[
      Variable.withInt(NodeKind.fileNode.index),
    ];
    var extClause = '';
    final extensions = _extensionsForFilter(filter);
    if (extensions.isNotEmpty) {
      final placeholders = List.filled(extensions.length, '?').join(', ');
      final operator = filter == FileFilter.other ? 'NOT IN' : 'IN';
      extClause = ' AND n.ext $operator ($placeholders)';
      variables
          .addAll([for (final ext in extensions) Variable.withString(ext)]);
    }
    variables.addAll([
      Variable.withInt(limit),
      Variable.withInt(offset),
    ]);
    return (
      sql: 'SELECT n.*, ('
          'SELECT fv.size FROM file_versions fv WHERE fv.node_id = n.id '
          'ORDER BY fv.created_physical DESC, fv.created_counter DESC, '
          'fv.created_device DESC LIMIT 1'
          ') AS size '
          'FROM nodes n WHERE n.kind = ? AND n.deleted_physical IS NULL'
          '$extClause '
          'ORDER BY n.updated_physical DESC, n.updated_counter DESC, '
          'n.updated_device DESC, n.id ASC LIMIT ? OFFSET ?',
      variables: variables,
    );
  }

  static const int _inClauseBatchSize = 500;

  /// Live child counts for the given folders in batched queries.
  Stream<Map<String, int>> watchChildCountsOf(List<String> parentIds) {
    if (parentIds.isEmpty) {
      return Stream<Map<String, int>>.value(const <String, int>{});
    }
    final unique = parentIds.toSet().toList(growable: false);
    if (unique.length <= _inClauseBatchSize) {
      final placeholders = List.filled(unique.length, '?').join(', ');
      return customSelect(
        'SELECT parent_id, COUNT(*) AS child_count FROM nodes '
        'WHERE parent_id IN ($placeholders) AND deleted_physical IS NULL '
        'GROUP BY parent_id',
        variables: [for (final id in unique) Variable.withString(id)],
        readsFrom: {nodes},
      ).watch().map((rows) {
        final counts = {for (final id in unique) id: 0};
        for (final row in rows) {
          counts[row.read<String>('parent_id')] = row.read<int>('child_count');
        }
        return counts;
      });
    }
    return customSelect('SELECT 1', readsFrom: {nodes})
        .watch()
        .asyncMap((_) => _childCountsOf(unique));
  }

  Future<Map<String, int>> _childCountsOf(List<String> ids) async {
    final counts = {for (final id in ids) id: 0};
    for (var start = 0; start < ids.length; start += _inClauseBatchSize) {
      final end = start + _inClauseBatchSize < ids.length
          ? start + _inClauseBatchSize
          : ids.length;
      final chunk = ids.sublist(start, end);
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await customSelect(
        'SELECT parent_id, COUNT(*) AS child_count FROM nodes '
        'WHERE parent_id IN ($placeholders) AND deleted_physical IS NULL '
        'GROUP BY parent_id',
        variables: [for (final id in chunk) Variable.withString(id)],
        readsFrom: {nodes},
      ).get();
      for (final row in rows) {
        counts[row.read<String>('parent_id')] = row.read<int>('child_count');
      }
    }
    return counts;
  }

  /// Size of the newest stored version per node, in batched queries. One
  /// correlated seek per id on the v4 version index avoids scanning and
  /// grouping every version in the vault, and breaks clock ties the same way
  /// as currentVersionWithParts.
  Stream<Map<String, int>> watchLatestSizesOf(List<String> nodeIds) {
    if (nodeIds.isEmpty) {
      return Stream<Map<String, int>>.value(const <String, int>{});
    }
    final unique = nodeIds.toSet().toList(growable: false);
    if (unique.length <= _inClauseBatchSize) {
      final placeholders = List.filled(unique.length, '?').join(', ');
      return customSelect(
        'SELECT n.id AS node_id, ('
        'SELECT fv.size FROM file_versions fv WHERE fv.node_id = n.id '
        'ORDER BY fv.created_physical DESC, fv.created_counter DESC, '
        'fv.created_device DESC LIMIT 1'
        ') AS size FROM nodes n WHERE n.id IN ($placeholders)',
        variables: [for (final id in unique) Variable.withString(id)],
        readsFrom: {nodes, fileVersions},
      ).watch().map((rows) {
        final sizes = <String, int>{};
        for (final row in rows) {
          final size = row.readNullable<int>('size');
          if (size != null) sizes[row.read<String>('node_id')] = size;
        }
        return sizes;
      });
    }
    return customSelect('SELECT 1', readsFrom: {nodes, fileVersions})
        .watch()
        .asyncMap((_) => _latestSizesOf(unique));
  }

  Future<Map<String, int>> _latestSizesOf(List<String> ids) async {
    final sizes = <String, int>{};
    for (var start = 0; start < ids.length; start += _inClauseBatchSize) {
      final end = start + _inClauseBatchSize < ids.length
          ? start + _inClauseBatchSize
          : ids.length;
      final chunk = ids.sublist(start, end);
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await customSelect(
        'SELECT n.id AS node_id, ('
        'SELECT fv.size FROM file_versions fv WHERE fv.node_id = n.id '
        'ORDER BY fv.created_physical DESC, fv.created_counter DESC, '
        'fv.created_device DESC LIMIT 1'
        ') AS size FROM nodes n WHERE n.id IN ($placeholders)',
        variables: [for (final id in chunk) Variable.withString(id)],
        readsFrom: {nodes, fileVersions},
      ).get();
      for (final row in rows) {
        final size = row.readNullable<int>('size');
        if (size != null) sizes[row.read<String>('node_id')] = size;
      }
    }
    return sizes;
  }

  /// One-shot live file and folder counts plus current-version bytes for
  /// the Library home. Totals come from a grouped scan over (kind, ext)
  /// for live rows, each file contributing its newest version size through
  /// the same correlated seek [watchLatestSizesOf] uses. When any
  /// tombstones exist, live descendants of trashed folders are counted
  /// once through the parent index and subtracted, so the common no-trash
  /// case never walks the whole tree. Extension categories match the UI
  /// filters, and `.apk` files also feed the separate apps totals.
  Future<LibrarySummary> librarySummary() async {
    const latestSize =
        '(SELECT fv.size FROM file_versions fv WHERE fv.node_id = n.id '
        'ORDER BY fv.created_physical DESC, fv.created_counter DESC, '
        'fv.created_device DESC LIMIT 1)';
    final totalsRows = await customSelect(
      'SELECT n.kind AS kind, n.ext AS ext, COUNT(*) AS c, '
      'COALESCE(SUM($latestSize), 0) AS b FROM nodes n '
      'WHERE n.deleted_physical IS NULL GROUP BY n.kind, n.ext',
      readsFrom: {nodes, fileVersions},
    ).get();
    var files = 0;
    var folders = 0;
    var images = 0;
    var videos = 0;
    var audio = 0;
    var documents = 0;
    var apps = 0;
    var imagesBytes = 0;
    var videosBytes = 0;
    var audioBytes = 0;
    var documentsBytes = 0;
    var otherBytes = 0;
    var appsBytes = 0;
    void addRow(int kind, String ext, int count, int bytes, int sign) {
      if (kind == NodeKind.folder.index) {
        folders += sign * count;
        return;
      }
      files += sign * count;
      switch (categoryForExtension(ext)) {
        case FileCategory.images:
          images += sign * count;
          imagesBytes += sign * bytes;
        case FileCategory.videos:
          videos += sign * count;
          videosBytes += sign * bytes;
        case FileCategory.audio:
          audio += sign * count;
          audioBytes += sign * bytes;
        case FileCategory.documents:
          documents += sign * count;
          documentsBytes += sign * bytes;
        case FileCategory.other:
          otherBytes += sign * bytes;
      }
      if (ext == '.apk') {
        apps += sign * count;
        appsBytes += sign * bytes;
      }
    }

    void addRows(List<QueryRow> rows, int sign) {
      for (final row in rows) {
        addRow(
          row.read<int>('kind'),
          row.read<String>('ext'),
          row.read<int>('c'),
          row.read<int>('b'),
          sign,
        );
      }
    }

    addRows(totalsRows, 1);
    final hiddenRows = await customSelect(
      'WITH RECURSIVE hidden(id) AS ('
      'SELECT n.id FROM nodes n JOIN nodes t ON n.parent_id = t.id '
      'WHERE t.deleted_physical IS NOT NULL '
      'UNION '
      'SELECT n.id FROM nodes n JOIN hidden h ON n.parent_id = h.id'
      ') '
      'SELECT n.kind AS kind, n.ext AS ext, COUNT(*) AS c, '
      'COALESCE(SUM($latestSize), 0) AS b FROM nodes n '
      'WHERE n.id IN (SELECT id FROM hidden) '
      'AND n.deleted_physical IS NULL '
      'GROUP BY n.kind, n.ext',
      readsFrom: {nodes, fileVersions},
    ).get();
    addRows(hiddenRows, -1);
    int live(int value) => value < 0 ? 0 : value;
    return LibrarySummary(
      files: live(files),
      folders: live(folders),
      images: live(images),
      videos: live(videos),
      audio: live(audio),
      documents: live(documents),
      apps: live(apps),
      imagesBytes: live(imagesBytes),
      videosBytes: live(videosBytes),
      audioBytes: live(audioBytes),
      documentsBytes: live(documentsBytes),
      otherBytes: live(otherBytes),
      appsBytes: live(appsBytes),
    );
  }

  /// FTS5 prefix search. Embedded quotes are doubled so user input cannot
  /// change the query grammar; the trailing star makes the last token a prefix.
  ///
  /// With [limit], only the first 1,000 FTS matches are joined to node rows
  /// before sorting and limiting, so a broad two-character prefix stays
  /// interactive instead of sorting every match in the vault. Selective
  /// prefixes return the same rows and order with or without [limit].
  Future<List<NodeRow>> searchByName(String prefix, {int? limit}) async {
    final term = prefix.trim();
    if (term.isEmpty) return const <NodeRow>[];
    if (limit != null && limit <= 0) return const <NodeRow>[];
    final query = '"${term.replaceAll('"', '""')}"*';
    if (limit != null) {
      return customSelect(
        'SELECT n.* FROM ('
        'SELECT n2.rowid AS rowid FROM nodes_fts '
        'JOIN nodes n2 ON n2.rowid = nodes_fts.rowid '
        'WHERE nodes_fts MATCH ? AND n2.deleted_physical IS NULL '
        'LIMIT 1000'
        ') f JOIN nodes n ON n.rowid = f.rowid '
        'ORDER BY n.kind ASC, n.name COLLATE NOCASE ASC, n.id ASC LIMIT ?',
        variables: [
          Variable.withString(query),
          Variable.withInt(limit),
        ],
        readsFrom: {nodes},
      ).map((row) => nodes.map(row.data)).get();
    }
    return customSelect(
      'SELECT n.* FROM nodes n '
      'JOIN nodes_fts f ON f.rowid = n.rowid '
      'WHERE nodes_fts MATCH ? AND n.deleted_physical IS NULL '
      'ORDER BY n.kind ASC, n.name COLLATE NOCASE ASC, n.id ASC',
      variables: [Variable.withString(query)],
      readsFrom: {nodes},
    ).map((row) => nodes.map(row.data)).get();
  }

  /// Case-insensitive combined search over live names (FTS prefix), tag
  /// values, and stored OCR text. Name matches keep [searchByName]'s prefix
  /// behavior; tag and OCR matches are substring LIKE matches on file nodes.
  /// Candidate rows are capped per source and hidden descendants of trashed
  /// folders are filtered out before applying [limit].
  Future<List<NodeRow>> searchByTextOrTags(
    String query, {
    int limit = 200,
  }) async {
    final term = query.trim();
    if (term.isEmpty || limit <= 0) return const <NodeRow>[];
    final fts = '"${term.replaceAll('"', '""')}"*';
    final like = _likeContainsPattern(term);
    final rows = await customSelect(
      'SELECT n.* FROM nodes n '
      'WHERE n.deleted_physical IS NULL AND ('
      'n.rowid IN (SELECT nodes_fts.rowid FROM nodes_fts '
      'WHERE nodes_fts MATCH ? LIMIT $_combinedSearchCandidates) '
      'OR (n.kind = ? AND n.id IN (SELECT node_id FROM node_tags '
      "WHERE tag LIKE ? ESCAPE '\\' LIMIT $_combinedTagCandidates)) "
      'OR (n.kind = ? AND n.id IN (SELECT node_id FROM node_ocr '
      "WHERE text LIKE ? ESCAPE '\\' LIMIT $_combinedOcrCandidates))"
      ') '
      'ORDER BY n.kind ASC, n.name COLLATE NOCASE ASC, n.id ASC LIMIT ?',
      variables: [
        Variable.withString(fts),
        Variable.withInt(NodeKind.fileNode.index),
        Variable.withString(like),
        Variable.withInt(NodeKind.fileNode.index),
        Variable.withString(like),
        Variable.withInt(_combinedSearchCandidates),
      ],
      readsFrom: {nodes, nodeOcr, nodeTags},
    ).map((row) => nodes.map(row.data)).get();
    final visible = await _visibleBatch(rows);
    return visible.take(limit).toList();
  }

  Future<void> saveOcr({
    required String nodeId,
    String? versionId,
    required String text,
    required int updatedAt,
  }) {
    final bounded = truncateText(text, maxOcrTextChars);
    return into(nodeOcr).insertOnConflictUpdate(
      NodeOcrCompanion.insert(
        nodeId: nodeId,
        versionId: Value(versionId),
        content: bounded,
        updatedAt: updatedAt,
      ),
    );
  }

  Future<NodeOcrRow?> ocrFor(String nodeId) {
    return (select(nodeOcr)..where((row) => row.nodeId.equals(nodeId)))
        .getSingleOrNull();
  }

  Future<List<NodeTagRow>> tagsFor(String nodeId) {
    return (select(nodeTags)
          ..where((row) => row.nodeId.equals(nodeId))
          ..orderBy([
            (row) => OrderingTerm.asc(row.createdAt),
            (row) => OrderingTerm.asc(row.tag),
          ]))
        .get();
  }

  /// Replaces every tag on [nodeId] with the normalized, deduplicated set.
  Future<void> replaceTags(
    String nodeId,
    Iterable<({String tag, String source, int createdAt})> tags,
  ) {
    final entries = _normalizedTagEntries(tags);
    return transaction(() async {
      await (delete(nodeTags)..where((row) => row.nodeId.equals(nodeId))).go();
      await _insertTagEntries(nodeId, entries);
    });
  }

  /// Adds or updates tags on [nodeId] up to [maxTagsPerNode] total tags.
  Future<void> upsertTags(
    String nodeId,
    Iterable<({String tag, String source, int createdAt})> tags,
  ) async {
    final entries = _normalizedTagEntries(tags);
    if (entries.isEmpty) return;
    await transaction(() async {
      final existing = await (select(nodeTags)
            ..where((row) => row.nodeId.equals(nodeId)))
          .get();
      final names = {for (final row in existing) row.tag};
      final accepted = <({String tag, String source, int createdAt})>[];
      for (final entry in entries) {
        if (!names.contains(entry.tag)) {
          if (names.length >= maxTagsPerNode) continue;
          names.add(entry.tag);
        }
        accepted.add(entry);
      }
      await _insertTagEntries(nodeId, accepted);
    });
  }

  Future<void> _insertTagEntries(
    String nodeId,
    List<({String tag, String source, int createdAt})> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      for (final entry in entries) {
        b.insert(
          nodeTags,
          NodeTagsCompanion.insert(
            nodeId: nodeId,
            tag: entry.tag,
            source: entry.source,
            createdAt: entry.createdAt,
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  Future<void> saveNode(OrbitNode node) =>
      into(nodes).insertOnConflictUpdate(_nodeCompanion(node));

  Future<void> deleteNode(String id) =>
      (delete(nodes)..where((row) => row.id.equals(id))).go();

  Future<void> saveVersion(FileVersion version, List<PartRef> refs) =>
      _saveVersionRows(version, refs);

  /// Saves [node] and its [version] with [refs] in one transaction so watchers
  /// fire once.
  Future<void> saveNodeAndVersion(
    OrbitNode node,
    FileVersion version,
    List<PartRef> refs,
  ) {
    return transaction(() async {
      await saveNode(node);
      await _saveVersionRows(version, refs);
    });
  }

  Future<void> _saveVersionRows(
    FileVersion version,
    List<PartRef> refs, {
    String? bundleId,
  }) {
    return transaction(() async {
      await into(fileVersions)
          .insertOnConflictUpdate(_versionCompanion(version));
      await (delete(parts)..where((row) => row.versionId.equals(version.id)))
          .go();
      await batch((b) {
        for (final ref in refs) {
          b.insert(
            parts,
            _partCompanion(version.id, ref, bundleId: bundleId),
            mode: InsertMode.insertOrReplace,
          );
        }
      });
    });
  }

  Future<VersionWithParts?> versionWithParts(String versionId) async {
    final row = await (select(fileVersions)
          ..where((table) => table.id.equals(versionId)))
        .getSingleOrNull();
    if (row == null) return null;
    return VersionWithParts(
      version: _toVersion(row),
      parts: await _partsForVersion(versionId),
    );
  }

  Future<List<VersionWithParts>> allVersionsWithParts() async {
    final rows = await select(fileVersions).get();
    if (rows.isEmpty) return const [];
    final partRows = await (select(parts)
          ..orderBy([
            (table) => OrderingTerm.asc(table.versionId),
            (table) => OrderingTerm.asc(table.partNumber),
          ]))
        .get();
    final byVersion = <String, List<PartRef>>{};
    for (final row in partRows) {
      byVersion.putIfAbsent(row.versionId, () => []).add(_toPart(row));
    }
    return [
      for (final row in rows)
        VersionWithParts(
          version: _toVersion(row),
          parts: byVersion[row.id] ?? const <PartRef>[],
        ),
    ];
  }

  /// Saves one bundle stream and every member version in one transaction.
  ///
  /// The bundles row id is the bundle FileVersion id, so bundle_entries and
  /// the bundle part rows all key off that one id. Member versions are
  /// saved with no parts. Their bytes live only in the bundle parts.
  Future<void> saveBundle({
    required FileVersion bundleVersion,
    required List<PartRef> bundleParts,
    required List<BundleMember> members,
  }) {
    return transaction(() async {
      await _saveVersionRows(
        bundleVersion,
        bundleParts,
        bundleId: bundleVersion.id,
      );
      await into(bundles).insertOnConflictUpdate(
        BundlesCompanion.insert(
          id: bundleVersion.id,
          size: bundleVersion.size,
          blockSize: bundleVersion.blockSize,
          totalBlocks: bundleVersion.totalBlocks,
        ),
      );
      for (final member in members) {
        await _saveVersionRows(member.version, const <PartRef>[]);
      }
      await batch((b) {
        for (final member in members) {
          b.insert(
            bundleEntries,
            BundleEntriesCompanion.insert(
              versionId: member.entry.versionId,
              bundleId: bundleVersion.id,
              bundleOffset: member.entry.bundleOffset,
              length: member.entry.length,
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      });
    });
  }

  /// The bundle entry for one member version, or null when that version is
  /// stored as a plain file.
  Future<BundleEntryRow?> bundleEntryForVersion(String versionId) {
    return (select(bundleEntries)
          ..where((table) => table.versionId.equals(versionId)))
        .getSingleOrNull();
  }

  /// Every member entry of one bundle, in bundle offset order.
  Future<List<BundleEntryRow>> bundleEntriesForBundle(String bundleId) {
    return (select(bundleEntries)
          ..where((table) => table.bundleId.equals(bundleId))
          ..orderBy([(table) => OrderingTerm.asc(table.bundleOffset)]))
        .get();
  }

  /// The bundle FileVersion and its parts, keyed by the bundles row id.
  Future<VersionWithParts?> bundleVersionWithParts(String bundleId) async {
    final row = await (select(bundles)
          ..where((table) => table.id.equals(bundleId)))
        .getSingleOrNull();
    if (row == null) return null;
    return versionWithParts(bundleId);
  }

  /// Replaces the parity set and shard rows for one version. Paths are
  /// stored relative to the vault root that holds the parity files.
  Future<void> saveParitySet({
    required String versionId,
    required int k,
    required int parityCount,
    required int shardSize,
    required int totalSize,
    required List<String> shardPaths,
  }) {
    return transaction(() async {
      await into(paritySets).insertOnConflictUpdate(
        ParitySetsCompanion.insert(
          versionId: versionId,
          k: k,
          parityCount: parityCount,
          shardSize: shardSize,
          totalSize: totalSize,
        ),
      );
      await (delete(parityShards)
            ..where((row) => row.versionId.equals(versionId)))
          .go();
      await batch((b) {
        for (var i = 0; i < shardPaths.length; i++) {
          b.insert(
            parityShards,
            ParityShardsCompanion.insert(
              versionId: versionId,
              shardIndex: i,
              path: shardPaths[i],
            ),
          );
        }
      });
    });
  }

  Future<VersionParity?> parityFor(String versionId) async {
    final set = await (select(paritySets)
          ..where((table) => table.versionId.equals(versionId)))
        .getSingleOrNull();
    if (set == null) return null;
    final rows = await (select(parityShards)
          ..where((table) => table.versionId.equals(versionId))
          ..orderBy([(table) => OrderingTerm.asc(table.shardIndex)]))
        .get();
    return VersionParity(
      set: set,
      shardPaths: [for (final row in rows) row.path],
    );
  }

  /// Settings key prefix for the remote parity refs of one version. Stored in
  /// the existing settings table so no schema change is needed.
  static const String remoteParitySettingsKeyPrefix = 'remote_parity_v1:';

  static String remoteParitySettingsKey(String versionId) =>
      '$remoteParitySettingsKeyPrefix$versionId';

  /// Persists the parity gateway references for [versionId] as minimal JSON.
  Future<void> saveRemoteParity({
    required String versionId,
    required List<PartRef> refs,
  }) async {
    if (!_isSafeRemoteParityVersionId(versionId)) {
      throw ArgumentError.value(versionId, 'versionId');
    }
    final entries = <Map<String, Object?>>[];
    for (final ref in refs) {
      if (ref.partNumber < 1 ||
          ref.messageId < 0 ||
          ref.offset < 0 ||
          ref.size < 0 ||
          ref.blockCount < 0 ||
          ref.chatId.isEmpty ||
          ref.remoteFileId.isEmpty) {
        throw ArgumentError.value(ref.partNumber, 'refs');
      }
      entries.add({
        'partNumber': ref.partNumber,
        'chatId': ref.chatId,
        'messageId': ref.messageId,
        'remoteFileId': ref.remoteFileId,
        'remoteUniqueId': ref.remoteUniqueId,
        'offset': ref.offset,
        'size': ref.size,
        'blockCount': ref.blockCount,
      });
    }
    await into(settings).insertOnConflictUpdate(
      SettingsCompanion.insert(
        key: remoteParitySettingsKey(versionId),
        value: jsonEncode(entries),
      ),
    );
  }

  /// Parsed remote parity refs for [versionId], or null when absent/corrupt.
  Future<List<PartRef>?> remoteParityFor(String versionId) async {
    if (!_isSafeRemoteParityVersionId(versionId)) return null;
    final row = await (select(settings)
          ..where(
              (table) => table.key.equals(remoteParitySettingsKey(versionId))))
        .getSingleOrNull();
    if (row == null) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(row.value);
    } on FormatException {
      return null;
    }
    if (decoded is! List) return null;
    final refs = <PartRef>[];
    final seenNumbers = <int>{};
    for (final item in decoded) {
      if (item is! Map) return null;
      final partNumber = item['partNumber'];
      final chatId = item['chatId'];
      final messageId = item['messageId'];
      final remoteFileId = item['remoteFileId'];
      final remoteUniqueId = item['remoteUniqueId'];
      final offset = item['offset'];
      final size = item['size'];
      final blockCount = item['blockCount'];
      if (partNumber is! int ||
          partNumber < 1 ||
          !seenNumbers.add(partNumber) ||
          chatId is! String ||
          chatId.isEmpty ||
          messageId is! int ||
          messageId < 0 ||
          remoteFileId is! String ||
          remoteFileId.isEmpty ||
          remoteUniqueId is! String ||
          offset is! int ||
          offset < 0 ||
          size is! int ||
          size < 0 ||
          blockCount is! int ||
          blockCount < 0) {
        return null;
      }
      refs.add(
        PartRef(
          versionId: versionId,
          partNumber: partNumber,
          chatId: chatId,
          messageId: messageId,
          remoteFileId: remoteFileId,
          remoteUniqueId: remoteUniqueId,
          offset: offset,
          size: size,
          blockCount: blockCount,
        ),
      );
    }
    refs.sort((a, b) => a.partNumber.compareTo(b.partNumber));
    return refs;
  }

  Future<void> deleteRemoteParity(String versionId) async {
    if (!_isSafeRemoteParityVersionId(versionId)) return;
    await (delete(settings)
          ..where(
              (table) => table.key.equals(remoteParitySettingsKey(versionId))))
        .go();
  }

  Future<String?> getSetting(String key) async {
    final row = await (select(settings)
          ..where((table) => table.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) =>
      into(settings).insertOnConflictUpdate(
        SettingsCompanion.insert(key: key, value: value),
      );

  Future<List<OrbitNode>> allNodes() async =>
      (await select(nodes).get()).map(_toNode).toList();

  Future<bool> hasAnyNodes() async {
    final rows = await customSelect(
      'SELECT 1 FROM nodes LIMIT 1',
      readsFrom: {nodes},
    ).get();
    return rows.isNotEmpty;
  }

  Future<NodeRow?> nodeById(String id) =>
      (select(nodes)..where((table) => table.id.equals(id))).getSingleOrNull();

  /// Ancestor rows for [parentIds], fetched iteratively in batches of 500
  /// until each chain reaches the root or a missing parent. Cycles terminate
  /// because ids already in the result are not fetched again.
  Future<Map<String, NodeRow>> ancestorNodesFor(
    Iterable<String?> parentIds,
  ) async {
    final result = <String, NodeRow>{};
    var pending = <String>{
      for (final id in parentIds)
        if (id != null) id,
    };
    while (pending.isNotEmpty) {
      final batch = [
        for (final id in pending)
          if (!result.containsKey(id)) id,
      ];
      if (batch.isEmpty) break;
      for (var start = 0; start < batch.length; start += _inClauseBatchSize) {
        final end = start + _inClauseBatchSize < batch.length
            ? start + _inClauseBatchSize
            : batch.length;
        final chunk = batch.sublist(start, end);
        final rows =
            await (select(nodes)..where((table) => table.id.isIn(chunk))).get();
        for (final row in rows) {
          result[row.id] = row;
        }
      }
      final next = <String>{};
      for (final id in batch) {
        final parentId = result[id]?.parentId;
        if (parentId != null && !result.containsKey(parentId)) {
          next.add(parentId);
        }
      }
      pending = next;
    }
    return result;
  }

  Future<OrbitNode?> orbitNodeById(String id) async {
    final row = await nodeById(id);
    return row == null ? null : _toNode(row);
  }

  /// The newest stored version for [nodeId], with its parts sorted by part
  /// number. Uses the file_versions_node_created index instead of scanning
  /// every version in the vault.
  Future<VersionWithParts?> currentVersionWithParts(String nodeId) async {
    final row = await (select(fileVersions)
          ..where((table) => table.nodeId.equals(nodeId))
          ..orderBy([
            (table) => OrderingTerm.desc(table.createdPhysical),
            (table) => OrderingTerm.desc(table.createdCounter),
            (table) => OrderingTerm.desc(table.createdDevice),
          ])
          ..limit(1))
        .getSingleOrNull();
    if (row == null) return null;
    return VersionWithParts(
      version: _toVersion(row),
      parts: await _partsForVersion(row.id),
    );
  }

  Future<List<BundleRow>> allBundles() => select(bundles).get();

  Future<List<BundleEntryRow>> allBundleEntries() =>
      select(bundleEntries).get();

  Future<void> saveSnapshotState({
    required Iterable<OrbitNode> snapshotNodes,
    required Iterable<VersionWithParts> versions,
    Iterable<BundleRow> bundles = const <BundleRow>[],
    Iterable<BundleEntryRow> entries = const <BundleEntryRow>[],
  }) {
    return transaction(() async {
      for (final node in snapshotNodes) {
        await saveNode(node);
      }
      for (final entry in versions) {
        await saveVersion(entry.version, entry.parts);
      }
      for (final bundle in bundles) {
        await into(this.bundles).insertOnConflictUpdate(
          BundlesCompanion.insert(
            id: bundle.id,
            size: bundle.size,
            blockSize: bundle.blockSize,
            totalBlocks: bundle.totalBlocks,
          ),
        );
      }
      for (final entry in entries) {
        await into(bundleEntries).insertOnConflictUpdate(
          BundleEntriesCompanion.insert(
            versionId: entry.versionId,
            bundleId: entry.bundleId,
            bundleOffset: entry.bundleOffset,
            length: entry.length,
          ),
        );
      }
    });
  }

  Future<void> saveNodes(Iterable<OrbitNode> values) async {
    await batch((b) {
      for (final node in values) {
        b.insertAllOnConflictUpdate(nodes, [_nodeCompanion(node)]);
      }
    });
  }

  Future<List<PartRef>> _partsForVersion(String versionId) async {
    final rows = await (select(parts)
          ..where((table) => table.versionId.equals(versionId))
          ..orderBy([(table) => OrderingTerm.asc(table.partNumber)]))
        .get();
    return rows.map(_toPart).toList();
  }

  /// Persists a transfer job. Its state column holds [JobState.index].
  Future<void> saveJob(JobRow job) =>
      into(jobs).insertOnConflictUpdate(_normalizeJobRow(job));

  Future<void> updateJob(JobRow job) =>
      into(jobs).insertOnConflictUpdate(_normalizeJobRow(job));

  Future<void> deleteJob(String id) =>
      (delete(jobs)..where((row) => row.id.equals(id))).go();

  Future<void> _backfillNodeCategories() async {
    await customStatement(
      'UPDATE nodes SET category = -1 WHERE kind = 0 AND category IS NULL',
    );
    Future<void> updateCategory(
      FileCategory category,
      Set<String> extensions,
    ) async {
      final list = extensions.toList()..sort();
      final placeholders = List.filled(list.length, '?').join(', ');
      await customStatement(
        'UPDATE nodes SET category = ? '
        'WHERE kind != 0 AND category IS NULL AND ext IN ($placeholders)',
        [category.index, ...list],
      );
    }

    await updateCategory(FileCategory.images, photoExtensions);
    await updateCategory(FileCategory.videos, videoExtensions);
    await updateCategory(FileCategory.audio, audioExtensions);
    await updateCategory(FileCategory.documents, documentExtensions);
    await customStatement(
      'UPDATE nodes SET category = ? WHERE kind != 0 AND category IS NULL',
      [FileCategory.other.index],
    );
  }

  Future<void> _backfillJobColumns() async {
    while (true) {
      final rows = await customSelect(
        'SELECT id, payload, priority, staging FROM jobs '
        'WHERE priority IS NULL OR staging IS NULL '
        'ORDER BY id ASC LIMIT $_inClauseBatchSize',
        readsFrom: {jobs},
      ).get();
      if (rows.isEmpty) break;
      await batch((b) {
        for (final row in rows) {
          final parsed = _jobColumnsFromPayload(row.read<String>('payload'));
          b.update(
            jobs,
            JobsCompanion(
              priority: Value(
                row.readNullable<int>('priority') ?? parsed.priority,
              ),
              staging: Value(
                row.readNullable<int>('staging') ?? parsed.staging,
              ),
            ),
            where: (table) => table.id.equals(row.read<String>('id')),
          );
        }
      });
    }
  }

  Future<void> _backfillNodeExtensions() async {
    final rows = await select(nodes).get();
    final updates = <(String, String)>[];
    for (final row in rows) {
      final ext = indexedExtensionFor(row.name, row.kind);
      if (row.ext != ext) updates.add((row.id, ext));
    }
    if (updates.isEmpty) return;
    await batch((batch) {
      for (final update in updates) {
        batch.update(
          nodes,
          NodesCompanion(ext: Value(update.$2)),
          where: (table) => table.id.equals(update.$1),
        );
      }
    });
  }

  Future<List<JobRow>> jobsNow() => _orderedJobs().get();

  Future<JobRow?> jobById(String id) =>
      (select(jobs)..where((row) => row.id.equals(id))).getSingleOrNull();

  Stream<List<JobRow>> watchJobs() => _orderedJobs().watch();

  SimpleSelectStatement<$JobsTable, JobRow> _orderedJobs() => select(jobs)
    ..orderBy([
      (row) => OrderingTerm.asc(row.createdAt),
      (row) => OrderingTerm.asc(row.id),
    ]);

  Future<void> addFavorite(String nodeId, {int? createdAt}) {
    return into(favorites).insertOnConflictUpdate(
      FavoritesCompanion.insert(
        nodeId: nodeId,
        createdAt: createdAt ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> removeFavorite(String nodeId) =>
      (delete(favorites)..where((row) => row.nodeId.equals(nodeId))).go();

  Future<bool> toggleFavorite(String nodeId, {int? createdAt}) {
    return transaction(() async {
      if (await isFavorite(nodeId)) {
        await removeFavorite(nodeId);
        return false;
      }
      await addFavorite(nodeId, createdAt: createdAt);
      return true;
    });
  }

  Future<bool> isFavorite(String nodeId) async {
    final row = await (select(favorites)
          ..where((table) => table.nodeId.equals(nodeId)))
        .getSingleOrNull();
    return row != null;
  }

  Future<Set<String>> favoriteIds() async => {
        for (final row in await select(favorites).get()) row.nodeId,
      };

  Stream<Set<String>> watchFavoriteIds() => select(favorites)
      .watch()
      .map((rows) => {for (final row in rows) row.nodeId});

  /// Favorite nodes joined to their live node rows; deleted favorites are
  /// skipped.
  Stream<List<NodeRow>> watchFavoriteNodes() {
    final query = select(favorites).join([
      innerJoin(nodes, nodes.id.equalsExp(favorites.nodeId)),
    ])
      ..where(nodes.deletedPhysical.isNull());
    return query.watch().map(
          (rows) => [
            for (final row in rows) row.readTable(nodes),
          ],
        );
  }

  /// Live rows for a small set of node ids, used by sidebar lookups without
  /// subscribing to the whole nodes table.
  Stream<List<NodeRow>> watchNodesByIds(List<String> ids) {
    final unique = ids.toSet().toList(growable: false);
    if (unique.isEmpty) {
      return Stream<List<NodeRow>>.value(const <NodeRow>[]);
    }
    return (select(nodes)..where((row) => row.id.isIn(unique))).watch();
  }

  Future<void> setHidden(String nodeId, bool hidden) async {
    if (hidden) {
      await into(hiddenNodes).insertOnConflictUpdate(
        HiddenNodesCompanion.insert(nodeId: nodeId),
      );
    } else {
      await (delete(hiddenNodes)..where((row) => row.nodeId.equals(nodeId)))
          .go();
    }
  }

  Future<bool> isHidden(String nodeId) async {
    final row = await (select(hiddenNodes)
          ..where((table) => table.nodeId.equals(nodeId)))
        .getSingleOrNull();
    return row != null;
  }

  Future<Set<String>> hiddenIds() async => {
        for (final row in await select(hiddenNodes).get()) row.nodeId,
      };

  Stream<Set<String>> watchHiddenIds() => select(hiddenNodes)
      .watch()
      .map((rows) => {for (final row in rows) row.nodeId});

  /// Live nodes currently hidden from the library, ordered by kind and name.
  Stream<List<NodeRow>> watchHiddenNodes() {
    final query = select(nodes).join([
      innerJoin(hiddenNodes, hiddenNodes.nodeId.equalsExp(nodes.id)),
    ])
      ..where(nodes.deletedPhysical.isNull())
      ..orderBy([
        OrderingTerm.asc(nodes.kind),
        OrderingTerm.asc(nodes.name),
      ]);
    return query.watch().map(
          (rows) => [for (final row in rows) row.readTable(nodes)],
        );
  }

  Future<void> addRecentSearch(String query, int usedAt) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    await into(recentSearchEntries).insertOnConflictUpdate(
      RecentSearchEntriesCompanion.insert(query: trimmed, usedAt: usedAt),
    );
  }

  Future<List<RecentSearchRow>> recentSearches([int limit = 20]) async {
    if (limit <= 0) return const <RecentSearchRow>[];
    return (select(recentSearchEntries)
          ..orderBy([
            (table) => OrderingTerm.desc(table.usedAt),
            (table) => OrderingTerm.asc(table.query),
          ])
          ..limit(limit))
        .get();
  }

  Future<void> clearRecentSearches() => delete(recentSearchEntries).go();

  Future<void> savePlaybackPosition(
    String nodeId,
    int positionMs,
    int updatedAt,
  ) {
    if (positionMs < 0) {
      throw ArgumentError.value(positionMs, 'positionMs');
    }
    return into(playbackPositions).insertOnConflictUpdate(
      PlaybackPositionsCompanion.insert(
        nodeId: nodeId,
        positionMs: positionMs,
        updatedAt: updatedAt,
      ),
    );
  }

  Future<PlaybackPositionRow?> playbackPositionFor(String nodeId) {
    return (select(playbackPositions)
          ..where((table) => table.nodeId.equals(nodeId)))
        .getSingleOrNull();
  }

  Future<void> deletePlaybackPosition(String nodeId) =>
      (delete(playbackPositions)..where((row) => row.nodeId.equals(nodeId)))
          .go();

  Future<List<TagCount>> allTags() async {
    final rows = await customSelect(
      'SELECT tag, COUNT(*) AS c FROM node_tags '
      'GROUP BY tag ORDER BY c DESC, tag ASC',
      readsFrom: {nodeTags},
    ).get();
    return [
      for (final row in rows)
        TagCount(
          tag: row.read<String>('tag'),
          count: row.read<int>('c'),
        ),
    ];
  }

  Stream<List<TagCount>> watchAllTags() => customSelect(
        'SELECT tag, COUNT(*) AS c FROM node_tags '
        'GROUP BY tag ORDER BY c DESC, tag ASC',
        readsFrom: {nodeTags},
      ).watch().map(
            (rows) => [
              for (final row in rows)
                TagCount(
                  tag: row.read<String>('tag'),
                  count: row.read<int>('c'),
                ),
            ],
          );

  /// Renames every normalized [oldTag] row to [newTag]. Nodes that already
  /// carry [newTag] drop the old row instead of violating the primary key.
  Future<int> renameTag(String oldTag, String newTag) async {
    final from = normalizeTag(oldTag);
    final to = normalizeTag(newTag);
    if (from.isEmpty) return 0;
    if (to.isEmpty) {
      throw ArgumentError.value(newTag, 'newTag');
    }
    if (from == to) return 0;
    return transaction(() async {
      final rows =
          await (select(nodeTags)..where((row) => row.tag.equals(from))).get();
      if (rows.isEmpty) return 0;
      await batch((batch) {
        for (final row in rows) {
          batch.insert(
            nodeTags,
            NodeTagsCompanion.insert(
              nodeId: row.nodeId,
              tag: to,
              source: row.source,
              createdAt: row.createdAt,
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      });
      await (delete(nodeTags)..where((row) => row.tag.equals(from))).go();
      return rows.length;
    });
  }

  Future<int> deleteTag(String tag) async {
    final normalized = normalizeTag(tag);
    if (normalized.isEmpty) return 0;
    return (delete(nodeTags)..where((row) => row.tag.equals(normalized))).go();
  }

  Future<List<NodeTagRow>> tagsForNodes(Iterable<String> nodeIds) async {
    final ids = nodeIds.toSet().toList(growable: false);
    if (ids.isEmpty) return const <NodeTagRow>[];
    final results = <NodeTagRow>[];
    for (var start = 0; start < ids.length; start += _inClauseBatchSize) {
      final end = start + _inClauseBatchSize < ids.length
          ? start + _inClauseBatchSize
          : ids.length;
      final chunk = ids.sublist(start, end);
      final rows = await (select(nodeTags)
            ..where((row) => row.nodeId.isIn(chunk))
            ..orderBy([
              (row) => OrderingTerm.asc(row.nodeId),
              (row) => OrderingTerm.asc(row.tag),
            ]))
          .get();
      results.addAll(rows);
    }
    if (ids.length > _inClauseBatchSize) {
      results.sort((a, b) {
        final byNode = a.nodeId.compareTo(b.nodeId);
        return byNode != 0 ? byNode : a.tag.compareTo(b.tag);
      });
    }
    return results;
  }

  /// Live nodes carrying [rawTag], normalized like stored tags and ordered by
  /// lowercase name then id.
  Future<List<NodeRow>> liveNodesByTag(String rawTag) async {
    final tag = normalizeTag(rawTag);
    if (tag.isEmpty) return const <NodeRow>[];
    final query = select(nodes).join([
      innerJoin(nodeTags, nodeTags.nodeId.equalsExp(nodes.id)),
    ])
      ..where(nodeTags.tag.equals(tag) & nodes.deletedPhysical.isNull());
    final joined = await query.get();
    final rows = [for (final row in joined) row.readTable(nodes)];
    rows.sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
    return rows;
  }

  Future<void> saveBundleEntry(BundleEntryRow entry) =>
      into(bundleEntries).insertOnConflictUpdate(
        BundleEntriesCompanion.insert(
          versionId: entry.versionId,
          bundleId: entry.bundleId,
          bundleOffset: entry.bundleOffset,
          length: entry.length,
        ),
      );

  /// Current-version storage numbers for the dashboard. Effective trash
  /// includes live descendants of tombstoned folders so those bytes are not
  /// counted twice as live storage.
  Future<StorageSummary> storageSummary() async {
    final nodeRows = await select(nodes).get();
    final versionRows = await select(fileVersions).get();
    final byId = {for (final row in nodeRows) row.id: row};

    bool newerVersion(FileVersionRow candidate, FileVersionRow current) {
      final physical = candidate.createdPhysical.compareTo(
        current.createdPhysical,
      );
      if (physical != 0) return physical > 0;
      final counter = candidate.createdCounter.compareTo(
        current.createdCounter,
      );
      if (counter != 0) return counter > 0;
      return candidate.createdDevice.compareTo(current.createdDevice) > 0;
    }

    final latest = <String, FileVersionRow>{};
    for (final row in versionRows) {
      final current = latest[row.nodeId];
      if (current == null || newerVersion(row, current)) {
        latest[row.nodeId] = row;
      }
    }

    final trashMemo = <String, bool>{};
    bool inTrash(NodeRow row) {
      final cached = trashMemo[row.id];
      if (cached != null) return cached;
      final chain = <String>[];
      final seen = <String>{};
      var current = row;
      var result = false;
      while (true) {
        final known = trashMemo[current.id];
        if (known != null) {
          result = known;
          break;
        }
        chain.add(current.id);
        if (current.deletedPhysical != null) {
          result = true;
          break;
        }
        final parentId = current.parentId;
        if (parentId == null) break;
        final parent = byId[parentId];
        if (parent == null || !seen.add(current.id)) break;
        current = parent;
      }
      for (final id in chain) {
        trashMemo[id] = result;
      }
      return result;
    }

    int cipherBytesFor(FileVersionRow? version) => version == null
        ? 0
        : version.size + version.totalBlocks * cipherBlockOverhead;

    final categoryBytes = <String, int>{
      for (final category in FileCategory.values) category.name: 0,
    };
    final rootFolders = <FolderStorage>[];
    final folderBytes = <String, int>{};
    for (final row in nodeRows) {
      if (row.kind == NodeKind.folder.index &&
          row.parentId == null &&
          row.deletedPhysical == null) {
        folderBytes[row.id] = 0;
      }
    }

    var liveBytes = 0;
    var trashBytes = 0;
    var liveCiphertextBytes = 0;
    var trashCiphertextBytes = 0;
    var rootBytes = 0;
    final liveEntries = <StorageFileEntry>[];
    final duplicateBuckets = <String, List<StorageFileEntry>>{};

    for (final row in nodeRows) {
      if (row.kind != NodeKind.fileNode.index) continue;
      final version = latest[row.id];
      final size = version?.size ?? 0;
      final cipherBytes = cipherBytesFor(version);
      if (inTrash(row)) {
        trashBytes += size;
        trashCiphertextBytes += cipherBytes;
        continue;
      }
      liveBytes += size;
      liveCiphertextBytes += cipherBytes;
      final entry = StorageFileEntry(row: row, size: size);
      liveEntries.add(entry);
      final category = categoryForExtension(row.ext);
      categoryBytes[category.name] = categoryBytes[category.name]! + size;

      var top = row;
      final seen = <String>{};
      while (true) {
        final parentId = top.parentId;
        if (parentId == null) break;
        final parent = byId[parentId];
        if (parent == null || !seen.add(parent.id)) {
          top = row;
          break;
        }
        top = parent;
      }
      if (top.id == row.id) {
        rootBytes += size;
      } else if (folderBytes.containsKey(top.id)) {
        folderBytes[top.id] = folderBytes[top.id]! + size;
      } else if (top.kind == NodeKind.folder.index) {
        folderBytes[top.id] = (folderBytes[top.id] ?? 0) + size;
      }

      final hash = version?.dedupHash;
      if (hash != null && hash.isNotEmpty) {
        duplicateBuckets.putIfAbsent(hash, () => []).add(entry);
      }
    }

    for (final row in nodeRows) {
      if (row.kind == NodeKind.folder.index &&
          row.parentId == null &&
          row.deletedPhysical == null) {
        rootFolders.add(
          FolderStorage(row: row, bytes: folderBytes[row.id] ?? 0),
        );
      }
    }
    rootFolders.sort((a, b) {
      final byBytes = b.bytes.compareTo(a.bytes);
      if (byBytes != 0) return byBytes;
      final byName =
          a.row.name.toLowerCase().compareTo(b.row.name.toLowerCase());
      return byName != 0 ? byName : a.row.id.compareTo(b.row.id);
    });

    liveEntries.sort((a, b) {
      final bySize = b.size.compareTo(a.size);
      if (bySize != 0) return bySize;
      final byName =
          a.row.name.toLowerCase().compareTo(b.row.name.toLowerCase());
      return byName != 0 ? byName : a.row.id.compareTo(b.row.id);
    });
    final largestFiles =
        liveEntries.length > 20 ? liveEntries.sublist(0, 20) : liveEntries;

    final duplicateGroups = <DuplicateGroup>[];
    for (final bucket in duplicateBuckets.entries) {
      if (bucket.value.length < 2) continue;
      final files = [...bucket.value]..sort((a, b) {
          final byName =
              a.row.name.toLowerCase().compareTo(b.row.name.toLowerCase());
          return byName != 0 ? byName : a.row.id.compareTo(b.row.id);
        });
      duplicateGroups.add(
        DuplicateGroup(
          dedupHash: bucket.key,
          size: files.first.size,
          files: List.unmodifiable(files),
        ),
      );
    }
    duplicateGroups.sort((a, b) {
      final byWaste = b.wastedBytes.compareTo(a.wastedBytes);
      return byWaste != 0 ? byWaste : a.dedupHash.compareTo(b.dedupHash);
    });

    return StorageSummary(
      liveBytes: liveBytes,
      trashBytes: trashBytes,
      liveCiphertextBytes: liveCiphertextBytes,
      trashCiphertextBytes: trashCiphertextBytes,
      categoryBytes: categoryBytes,
      topLevelFolders: rootFolders,
      rootBytes: rootBytes,
      largestFiles: largestFiles,
      duplicateGroups: duplicateGroups,
    );
  }
}

NodesCompanion _nodeCompanion(OrbitNode node) {
  final ext = indexedExtensionFor(node.name, node.kind.index);
  return NodesCompanion.insert(
    id: node.id,
    parentId: Value(node.parentId),
    name: node.name,
    kind: node.kind.index,
    createdPhysical: node.createdClock.physicalMillis,
    createdCounter: node.createdClock.counter,
    createdDevice: node.createdClock.deviceId,
    updatedPhysical: node.updatedClock.physicalMillis,
    updatedCounter: node.updatedClock.counter,
    updatedDevice: node.updatedClock.deviceId,
    deletedPhysical: Value(node.deletedClock?.physicalMillis),
    deletedCounter: Value(node.deletedClock?.counter),
    deletedDevice: Value(node.deletedClock?.deviceId),
    ext: Value(ext),
    category: Value(categoryIndexForNode(ext, node.kind.index)),
  );
}

({int priority, int staging}) _jobColumnsFromPayload(String payload) {
  try {
    final decoded = jsonDecode(payload);
    if (decoded is! Map) return (priority: 0, staging: 0);
    final rawPriority = decoded['priority'];
    final priority = rawPriority is int ? rawPriority : 0;
    final rawStaging = decoded['staging'];
    final staging = rawStaging == true ? 1 : 0;
    return (priority: priority, staging: staging);
  } on FormatException {
    return (priority: 0, staging: 0);
  }
}

JobRow _normalizeJobRow(JobRow job) {
  if (job.priority != null && job.staging != null) return job;
  final parsed = _jobColumnsFromPayload(job.payload);
  return job.copyWith(
    priority: Value(job.priority ?? parsed.priority),
    staging: Value(job.staging ?? parsed.staging),
  );
}

FileVersionsCompanion _versionCompanion(FileVersion version) =>
    FileVersionsCompanion.insert(
      id: version.id,
      nodeId: version.nodeId,
      size: version.size,
      blockSize: version.blockSize,
      partBlockCount: version.partBlockCount,
      totalBlocks: version.totalBlocks,
      wrappedFileKey: version.wrappedFileKey,
      dedupHash: version.dedupHash,
      createdPhysical: version.createdClock.physicalMillis,
      createdCounter: version.createdClock.counter,
      createdDevice: version.createdClock.deviceId,
    );

PartsCompanion _partCompanion(
  String versionId,
  PartRef part, {
  String? bundleId,
}) =>
    PartsCompanion.insert(
      id: '$versionId:${part.partNumber}',
      versionId: versionId,
      partNumber: part.partNumber,
      chatId: part.chatId,
      messageId: part.messageId,
      remoteFileId: part.remoteFileId,
      remoteUniqueId: part.remoteUniqueId,
      offset: part.offset,
      size: part.size,
      blockCount: part.blockCount,
      bundleId: Value(bundleId),
    );

OrbitNode _toNode(NodeRow row) {
  final deletedPhysical = row.deletedPhysical;
  return OrbitNode(
    id: row.id,
    parentId: row.parentId,
    name: row.name,
    kind: NodeKind.values[row.kind],
    createdClock: HybridClock(
      physicalMillis: row.createdPhysical,
      counter: row.createdCounter,
      deviceId: row.createdDevice,
    ),
    updatedClock: HybridClock(
      physicalMillis: row.updatedPhysical,
      counter: row.updatedCounter,
      deviceId: row.updatedDevice,
    ),
    deletedClock: deletedPhysical == null
        ? null
        : HybridClock(
            physicalMillis: deletedPhysical,
            counter: row.deletedCounter!,
            deviceId: row.deletedDevice!,
          ),
  );
}

FileVersion _toVersion(FileVersionRow row) => FileVersion(
      id: row.id,
      nodeId: row.nodeId,
      size: row.size,
      blockSize: row.blockSize,
      partBlockCount: row.partBlockCount,
      totalBlocks: row.totalBlocks,
      wrappedFileKey: row.wrappedFileKey,
      dedupHash: row.dedupHash,
      createdClock: HybridClock(
        physicalMillis: row.createdPhysical,
        counter: row.createdCounter,
        deviceId: row.createdDevice,
      ),
    );

PartRef _toPart(PartRow row) => PartRef(
      versionId: row.versionId,
      partNumber: row.partNumber,
      chatId: row.chatId,
      messageId: row.messageId,
      remoteFileId: row.remoteFileId,
      remoteUniqueId: row.remoteUniqueId,
      offset: row.offset,
      size: row.size,
      blockCount: row.blockCount,
    );

bool _isSafeRemoteParityVersionId(String versionId) {
  if (versionId.isEmpty ||
      versionId.length > 64 ||
      versionId == '.' ||
      versionId.contains('..') ||
      versionId.contains('/') ||
      versionId.contains('\\')) {
    return false;
  }
  for (final unit in versionId.codeUnits) {
    if (unit < 0x20 || unit == 0x7f) return false;
  }
  return true;
}

const int _combinedSearchCandidates = 1000;
const int _combinedTagCandidates = 500;
const int _combinedOcrCandidates = 500;

String _likeContainsPattern(String term) {
  final escaped = term
      .replaceAll('\\', '\\\\')
      .replaceAll('%', '\\%')
      .replaceAll('_', '\\_');
  return '%$escaped%';
}

List<({String tag, String source, int createdAt})> _normalizedTagEntries(
  Iterable<({String tag, String source, int createdAt})> tags,
) {
  final seen = <String>{};
  final result = <({String tag, String source, int createdAt})>[];
  for (final entry in tags) {
    final tag = normalizeTag(entry.tag);
    if (tag.isEmpty || !seen.add(tag)) continue;
    final source = entry.source.trim();
    result.add((
      tag: tag,
      source: source.isEmpty ? 'user' : source,
      createdAt: entry.createdAt,
    ));
    if (result.length >= maxTagsPerNode) break;
  }
  return result;
}

const _ftsStatements = <String>[
  "CREATE VIRTUAL TABLE IF NOT EXISTS nodes_fts USING fts5("
      "name, content='nodes', content_rowid='rowid')",
  'CREATE TRIGGER IF NOT EXISTS nodes_ai AFTER INSERT ON nodes BEGIN '
      'INSERT INTO nodes_fts(rowid, name) VALUES (new.rowid, new.name); END',
  'CREATE TRIGGER IF NOT EXISTS nodes_ad AFTER DELETE ON nodes BEGIN '
      'INSERT INTO nodes_fts(nodes_fts, rowid, name) '
      "VALUES ('delete', old.rowid, old.name); END",
  'CREATE TRIGGER IF NOT EXISTS nodes_au AFTER UPDATE ON nodes BEGIN '
      'INSERT INTO nodes_fts(nodes_fts, rowid, name) '
      "VALUES ('delete', old.rowid, old.name); "
      'INSERT INTO nodes_fts(rowid, name) VALUES (new.rowid, new.name); END',
];

const _partialIndexStatements = <String>[
  'CREATE INDEX IF NOT EXISTS nodes_live_kind_ext ON nodes (kind, ext) '
      'WHERE deleted_physical IS NULL',
  'CREATE INDEX IF NOT EXISTS nodes_trashed ON nodes (id) '
      'WHERE deleted_physical IS NOT NULL',
];

const _performanceIndexStatements = <String>[
  'CREATE INDEX IF NOT EXISTS nodes_live_kind_ext_updated ON nodes '
      '(kind, ext, updated_physical DESC, updated_counter DESC, '
      'updated_device DESC, id ASC) WHERE deleted_physical IS NULL',
  'CREATE INDEX IF NOT EXISTS file_versions_node_created_size '
      'ON file_versions (node_id, created_physical DESC, '
      'created_counter DESC, created_device DESC, size)',
  'CREATE INDEX IF NOT EXISTS nodes_live_kind_cat_updated ON nodes '
      '(kind, category, updated_physical DESC, updated_counter DESC, '
      'updated_device DESC, id ASC) WHERE deleted_physical IS NULL',
  'CREATE INDEX IF NOT EXISTS nodes_live_kind_updated ON nodes '
      '(kind, updated_physical DESC, updated_counter DESC, '
      'updated_device DESC, id ASC) WHERE deleted_physical IS NULL',
  'CREATE INDEX IF NOT EXISTS nodes_deleted_physical ON nodes '
      '(deleted_physical, id) WHERE deleted_physical IS NOT NULL',
  'CREATE INDEX IF NOT EXISTS jobs_claim_order ON jobs '
      '(state, staging, priority DESC, created_at ASC, id ASC)',
  'CREATE INDEX IF NOT EXISTS file_versions_dedup_hash ON file_versions '
      "(dedup_hash) WHERE dedup_hash != ''",
  'CREATE INDEX IF NOT EXISTS parts_remote_file_id ON parts (remote_file_id)',
  'CREATE INDEX IF NOT EXISTS bundle_entries_bundle_id ON bundle_entries '
      '(bundle_id)',
];

final _databaseKeyHexPattern = RegExp(r'^[0-9a-f]+$');

void _checkDatabaseKeyHex(String databaseKeyHex) {
  if (databaseKeyHex.length != 64 ||
      !_databaseKeyHexPattern.hasMatch(databaseKeyHex)) {
    throw ArgumentError('databaseKeyHex must be 64 lowercase hex characters');
  }
}

bool _cipherLoaderInstalled = false;

/// Points the sqlite3 loader at SQLCipher on Android, where the default
/// `libsqlite3.so` name does not exist in an APK built with
/// `sqlcipher_flutter_libs`. Other platforms load the bundled cipher through
/// the sqlite3 package defaults. Runs before any database is opened here,
/// and drift opens lazily, so the override always lands first.
void _androidCipherIsolateSetup() {
  open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
}

void _ensureCipherLoader() {
  if (_cipherLoaderInstalled) return;
  _cipherLoaderInstalled = true;
  if (Platform.isAndroid) {
    open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
  }
}

/// Sets the raw SQLCipher key on every open. Throws when the loaded library
/// has no cipher at all, because plain SQLite silently ignores `PRAGMA key`
/// and would otherwise leave a readable database behind.
DatabaseSetup _keySetup(String databaseKeyHex) {
  return (db) {
    db.execute('PRAGMA key = "x\'$databaseKeyHex\'"');
    if (db.select('PRAGMA cipher_version').isEmpty) {
      throw const DatabaseEncryptionError(
        'SQLCipher is not available on this device',
      );
    }
    // Keep sorts and CTE scratch tables in RAM, and give the page cache
    // 16 MiB so library and recent scans stay warm across watch emissions.
    db.execute('PRAGMA busy_timeout = 5000');
    db.execute('PRAGMA journal_mode = WAL');
    db.execute('PRAGMA synchronous = NORMAL');
    db.execute('PRAGMA temp_store = MEMORY');
    db.execute('PRAGMA cache_size = -16000');
  };
}

void _migratePlaintextFileIfNeeded(File file, String databaseKeyHex) {
  if (!file.existsSync()) return;
  final length = file.lengthSync();
  if (length == 0) return;
  if (length < 16) {
    throw const DatabaseEncryptionError('The local database file is damaged');
  }
  final raf = file.openSync();
  final List<int> header;
  try {
    header = raf.readSync(16);
  } finally {
    raf.closeSync();
  }
  if (!_isPlaintextSqliteHeader(header)) return;
  _migratePlaintext(file, databaseKeyHex);
}

bool _isPlaintextSqliteHeader(List<int> header) {
  const magic = 'SQLite format 3';
  if (header.length < magic.length) return false;
  for (var i = 0; i < magic.length; i++) {
    if (header[i] != magic.codeUnitAt(i)) return false;
  }
  return true;
}

class _PlainSchema {
  const _PlainSchema({
    required this.tables,
    required this.indexes,
    required this.virtualTables,
    required this.triggers,
    required this.columnsByTable,
    required this.rowidByTable,
    required this.countsByTable,
    required this.userVersion,
  });

  final List<({String name, String sql})> tables;
  final List<({String name, String sql})> indexes;
  final List<({String name, String sql})> virtualTables;
  final List<({String name, String sql})> triggers;
  final Map<String, List<String>> columnsByTable;
  final Map<String, bool> rowidByTable;
  final Map<String, int> countsByTable;
  final int userVersion;
}

_PlainSchema _readPlainSchema(String path) {
  final db = sqlite3.open(path);
  try {
    final virtualNames = <String>{};
    final tables = <({String name, String sql})>[];
    final indexes = <({String name, String sql})>[];
    final virtualTables = <({String name, String sql})>[];
    final triggers = <({String name, String sql})>[];
    final rows = db.select(
      'SELECT type, name, sql FROM sqlite_master '
      'WHERE sql IS NOT NULL ORDER BY rowid',
    );
    for (final row in rows) {
      final entry = (name: row['name'] as String, sql: row['sql'] as String);
      final type = row['type'] as String;
      if (entry.sql.toUpperCase().startsWith('CREATE VIRTUAL TABLE')) {
        virtualTables.add(entry);
        virtualNames.add(entry.name);
      } else if (type == 'table') {
        tables.add(entry);
      } else if (type == 'index') {
        indexes.add(entry);
      } else if (type == 'trigger') {
        triggers.add(entry);
      }
    }
    bool isShadow(String name) =>
        virtualNames.any((v) => name != v && name.startsWith('${v}_'));
    final regular = [
      for (final table in tables)
        if (!isShadow(table.name)) table,
    ];
    final withoutRowid = {
      for (final row in db.select('PRAGMA table_list'))
        if (row['wr'] == 1) row['name'] as String,
    };
    final columnsByTable = <String, List<String>>{};
    final rowidByTable = <String, bool>{};
    final countsByTable = <String, int>{};
    for (final table in regular) {
      columnsByTable[table.name] = [
        for (final row in db.select(
          'PRAGMA table_info(${_quoteLiteral(table.name)})',
        ))
          row['name'] as String,
      ];
      rowidByTable[table.name] = !withoutRowid.contains(table.name);
      countsByTable[table.name] = db
          .select('SELECT COUNT(*) AS c FROM ${_quoteIdent(table.name)}')
          .single
          .values
          .first as int;
    }
    final userVersion =
        db.select('PRAGMA user_version').single.values.first as int;
    return _PlainSchema(
      tables: regular,
      indexes: indexes,
      virtualTables: virtualTables,
      triggers: triggers,
      columnsByTable: columnsByTable,
      rowidByTable: rowidByTable,
      countsByTable: countsByTable,
      userVersion: userVersion,
    );
  } finally {
    db.dispose();
  }
}

/// Test seam around the atomic replace in [_migratePlaintext].
typedef DatabaseMigrationReplace = void Function(File temp, File target);

/// Failure-injection hook for database migration tests. Production leaves
/// this null and uses [File.renameSync].
DatabaseMigrationReplace? debugDatabaseMigrationReplace;

/// Converts a plaintext database to SQLCipher in place.
///
/// The plaintext file is attached as `plain_db` (with an empty key, so the
/// cipher does not try to decrypt it with the main key) to a fresh encrypted
/// `.migrating` file, every regular table is copied with its rowids, indexes,
/// FTS virtual tables, and triggers are recreated, and FTS indexes are
/// rebuilt from their content tables. Shadow tables of virtual tables are
/// never copied, since creating the virtual table recreates them. The
/// encrypted temp file is verified by row count, atomically renamed over the
/// original, verified again, and only then are the old sidecars scrubbed.
/// On failure before the replace the original and the temp file are kept so
/// the next open can retry; [DatabaseEncryptionError] is thrown.
void _migratePlaintext(File file, String databaseKeyHex) {
  final tempFile = File('${file.path}.migrating');
  _deleteDatabaseFiles(tempFile);
  Database? encDb;
  try {
    final schema = _readPlainSchema(file.path);
    encDb = sqlite3.open(tempFile.path);
    encDb.execute('PRAGMA key = "x\'$databaseKeyHex\'"');
    if (encDb.select('PRAGMA cipher_version').isEmpty) {
      throw const DatabaseEncryptionError(
        'SQLCipher is not available on this device',
      );
    }
    encDb.execute(
      'ATTACH DATABASE ${_quoteLiteral(file.path)} AS plain_db KEY \'\'',
    );
    for (final table in schema.tables) {
      encDb.execute(table.sql);
    }
    for (final table in schema.tables) {
      encDb.execute(
        _copyStatement(
          table.name,
          schema.columnsByTable[table.name]!,
          schema.rowidByTable[table.name]!,
        ),
      );
    }
    for (final virtual in schema.virtualTables) {
      encDb.execute(virtual.sql);
      if (_isExternalContentFts(virtual.sql)) {
        encDb.execute(
          "INSERT INTO ${_quoteIdent(virtual.name)}"
          "(${_quoteIdent(virtual.name)}) VALUES('rebuild')",
        );
      }
    }
    for (final index in schema.indexes) {
      encDb.execute(index.sql);
    }
    for (final trigger in schema.triggers) {
      encDb.execute(trigger.sql);
    }
    encDb.execute('PRAGMA user_version = ${schema.userVersion}');
    _checkEncryptedRowCounts(encDb, schema);
    encDb.execute('DETACH DATABASE plain_db');
    encDb.dispose();
    encDb = null;
    final replace = debugDatabaseMigrationReplace ??
        (File temp, File target) => temp.renameSync(target.path);
    replace(tempFile, file);
    _verifyEncryptedDatabase(file, databaseKeyHex, schema);
    _scrubAndDeleteSidecars(file);
    try {
      _deleteSidecars(tempFile);
    } on Object {
      // Sidecars of the temp name are harmless after a successful replace.
    }
  } on Object catch (error) {
    encDb?.dispose();
    if (error is DatabaseEncryptionError) rethrow;
    throw const DatabaseEncryptionError(
      'The local database could not be encrypted',
    );
  }
}

void _checkEncryptedRowCounts(Database db, _PlainSchema schema) {
  for (final entry in schema.countsByTable.entries) {
    final count = db
        .select('SELECT COUNT(*) AS c FROM ${_quoteIdent(entry.key)}')
        .single
        .values
        .first as int;
    if (count != entry.value) {
      throw const DatabaseEncryptionError(
        'The local database could not be encrypted',
      );
    }
  }
}

void _verifyEncryptedDatabase(
  File file,
  String databaseKeyHex,
  _PlainSchema schema,
) {
  final db = sqlite3.open(file.path);
  try {
    db.execute('PRAGMA key = "x\'$databaseKeyHex\'"');
    if (db.select('PRAGMA cipher_version').isEmpty) {
      throw const DatabaseEncryptionError(
        'SQLCipher is not available on this device',
      );
    }
    _checkEncryptedRowCounts(db, schema);
  } finally {
    db.dispose();
  }
}

String _copyStatement(String table, List<String> columns, bool withRowid) {
  final names = [
    if (withRowid) 'rowid',
    ...columns.map(_quoteIdent),
  ].join(', ');
  final selected = [
    if (withRowid) 'rowid',
    ...columns.map(_quoteIdent),
  ].join(', ');
  return 'INSERT INTO main.${_quoteIdent(table)}($names) '
      'SELECT $selected FROM plain_db.${_quoteIdent(table)}';
}

bool _isExternalContentFts(String sql) {
  final upper = sql.toUpperCase();
  return upper.contains('FTS5') && upper.contains('CONTENT=');
}

String _quoteIdent(String name) => '"${name.replaceAll('"', '""')}"';

String _quoteLiteral(String value) => "'${value.replaceAll("'", "''")}'";

const _sidecarSuffixes = ['-journal', '-wal', '-shm'];

void _deleteSidecars(File file) {
  for (final suffix in _sidecarSuffixes) {
    final sidecar = File('${file.path}$suffix');
    if (sidecar.existsSync()) sidecar.deleteSync();
  }
}

/// Best effort scrub and unlink of plaintext journal sidecars after the
/// encrypted database is confirmed at the live path.
void _scrubAndDeleteSidecars(File file) {
  for (final suffix in _sidecarSuffixes) {
    final sidecar = File('${file.path}$suffix');
    if (!sidecar.existsSync()) continue;
    _overwriteWithZeros(sidecar);
    try {
      sidecar.deleteSync();
    } on Object {
      // Best effort only. The encrypted database is already confirmed.
    }
  }
}

void _deleteDatabaseFiles(File file) {
  _deleteSidecars(file);
  if (file.existsSync()) file.deleteSync();
}

/// Best effort scrub of a plaintext database about to be replaced.
void _overwriteWithZeros(File file) {
  try {
    final length = file.lengthSync();
    if (length == 0) return;
    final zeros = List<int>.filled(8192, 0);
    final raf = file.openSync(mode: FileMode.write);
    try {
      var remaining = length;
      while (remaining > 0) {
        final chunk = remaining > zeros.length ? zeros.length : remaining;
        raf.writeFromSync(zeros, 0, chunk);
        remaining -= chunk;
      }
      raf.flushSync();
    } finally {
      raf.closeSync();
    }
  } on Object {
    // Best effort only. Callers delete the scrubbed file or sidecar after.
  }
}
