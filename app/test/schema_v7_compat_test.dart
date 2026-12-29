import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/file_kinds.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sqlcipher_host.dart';

String _testKeyHex() =>
    databaseKeyFor(Uint8List.fromList(List<int>.generate(32, (i) => i + 7)));

HybridClock _clock(int tick) => HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'schema-v7-test',
    );

OrbitNode _node(
  String id,
  String name,
  NodeKind kind, {
  int tick = 1,
}) {
  final clock = _clock(tick);
  return OrbitNode(
    id: id,
    parentId: null,
    name: name,
    kind: kind,
    createdClock: clock,
    updatedClock: clock,
  );
}

JobRow _job(String id, String payload, int createdAt) => JobRow(
      id: id,
      kind: 'upload',
      state: JobState.queued.index,
      payload: payload,
      attempts: 0,
      nextRunAt: 0,
      createdAt: createdAt,
      updatedAt: createdAt,
    );

const _v7Indexes = [
  'nodes_live_kind_cat_updated',
  'nodes_live_kind_updated',
  'nodes_deleted_physical',
  'jobs_claim_order',
  'file_versions_dedup_hash',
  'parts_remote_file_id',
  'bundle_entries_bundle_id',
];

void main() {
  ensureHostSqlCipherForTests();

  test('schema v6 database migrates to v7 and keeps 0.33 vaults readable',
      () async {
    final dir = Directory.systemTemp.createTempSync('orbit-v6-v7-compat-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/orbit.sqlite');
    final keyHex = _testKeyHex();

    final created = OrbitDatabase.at(file, databaseKeyHex: keyHex);
    await created.saveNodes([
      _node('folder-1', 'Photos', NodeKind.folder, tick: 1),
      _node('img-1', 'a.png', NodeKind.fileNode, tick: 2),
      _node('vid-1', 'clip.mp4', NodeKind.fileNode, tick: 3),
      _node('doc-1', 'note.pdf', NodeKind.fileNode, tick: 4),
      _node('other-1', 'blob.bin', NodeKind.fileNode, tick: 5),
    ]);
    await created.saveJob(_job('j-prio', '{"priority":7}', 1));
    await created.saveJob(
      _job('j-stage', '{"priority":3,"staging":true}', 2),
    );
    await created.saveJob(_job('j-plain', '{}', 3));
    await created.close();

    // Simulate a v6 database from 0.32 by removing the additive v7 schema.
    final raw = sqlite3.open(file.path);
    raw.execute('PRAGMA key = "x\'$keyHex\'"');
    for (final index in _v7Indexes) {
      raw.execute('DROP INDEX IF EXISTS $index');
    }
    raw.execute('ALTER TABLE nodes DROP COLUMN category');
    raw.execute('ALTER TABLE jobs DROP COLUMN priority');
    raw.execute('ALTER TABLE jobs DROP COLUMN staging');
    raw.execute('PRAGMA user_version = 6');
    raw.dispose();

    final migrated = OrbitDatabase.at(file, databaseKeyHex: keyHex);
    expect(migrated.schemaVersion, 7);

    final folder = await migrated.nodeById('folder-1');
    final image = await migrated.nodeById('img-1');
    final video = await migrated.nodeById('vid-1');
    final doc = await migrated.nodeById('doc-1');
    final other = await migrated.nodeById('other-1');
    expect(folder!.category, -1);
    expect(image!.category, FileCategory.images.index);
    expect(video!.category, FileCategory.videos.index);
    expect(doc!.category, FileCategory.documents.index);
    expect(other!.category, FileCategory.other.index);

    final priorityJob = await migrated.jobById('j-prio');
    expect(priorityJob!.priority, 7);
    expect(priorityJob.staging, 0);
    final stageJob = await migrated.jobById('j-stage');
    expect(stageJob!.priority, 3);
    expect(stageJob.staging, 1);
    final plainJob = await migrated.jobById('j-plain');
    expect(plainJob!.priority, 0);
    expect(plainJob.staging, 0);

    // New 0.32-side writes still populate the v7 columns for future updates.
    await migrated
        .saveNode(_node('img-2', 'b.JPG', NodeKind.fileNode, tick: 6));
    await migrated.saveJob(_job('j-new', '{"priority":9}', 4));
    final savedImage = await migrated.nodeById('img-2');
    expect(savedImage!.category, FileCategory.images.index);
    final savedJob = await migrated.jobById('j-new');
    expect(savedJob!.priority, 9);
    expect(savedJob.staging, 0);
    await migrated.close();

    final check = sqlite3.open(file.path);
    check.execute('PRAGMA key = "x\'$keyHex\'"');
    final version =
        check.select('PRAGMA user_version').single.values.first as int;
    final indexes = {
      for (final row in check.select(
        "SELECT name FROM sqlite_master WHERE type = 'index'",
      ))
        row['name'] as String,
    };
    check.dispose();

    expect(version, 7);
    expect(indexes, containsAll(_v7Indexes));
  }, skip: hostSqlCipherSkipReason);
}
