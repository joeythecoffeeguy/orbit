import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../core_models/models.dart';
import '../db/database.dart';
import '../settings/backup_rules.dart';
import '../ui/format.dart';

/// Client-side sort orders for library rows and category entries.
enum LibrarySortField { defaultOrder, name, date, size, type }

class LibraryViewSettings {
  const LibraryViewSettings({
    this.folderId,
    this.grid = false,
    this.sortField = LibrarySortField.defaultOrder,
    this.ascending = true,
    this.foldersFirst = true,
    this.typeFilter = FileFilter.all,
    this.recentFolderIds = const [],
  });

  final String? folderId;
  final bool grid;
  final LibrarySortField sortField;
  final bool ascending;
  final bool foldersFirst;
  final FileFilter typeFilter;
  final List<String> recentFolderIds;

  LibraryViewSettings copyWith({
    Object? folderId = _unset,
    bool? grid,
    LibrarySortField? sortField,
    bool? ascending,
    bool? foldersFirst,
    FileFilter? typeFilter,
    List<String>? recentFolderIds,
  }) {
    return LibraryViewSettings(
      folderId:
          identical(folderId, _unset) ? this.folderId : folderId as String?,
      grid: grid ?? this.grid,
      sortField: sortField ?? this.sortField,
      ascending: ascending ?? this.ascending,
      foldersFirst: foldersFirst ?? this.foldersFirst,
      typeFilter: typeFilter ?? this.typeFilter,
      recentFolderIds: recentFolderIds ?? this.recentFolderIds,
    );
  }

  Map<String, Object?> toJson() => {
        'folderId': folderId,
        'grid': grid,
        'sortField': sortField.name,
        'ascending': ascending,
        'foldersFirst': foldersFirst,
        'typeFilter': typeFilter.name,
        'recentFolderIds': recentFolderIds,
      };

  static LibraryViewSettings fromJson(Map<String, Object?> json) {
    LibrarySortField sort = LibrarySortField.defaultOrder;
    for (final value in LibrarySortField.values) {
      if (value.name == json['sortField']) sort = value;
    }
    FileFilter filter = FileFilter.all;
    for (final value in FileFilter.values) {
      if (value.name == json['typeFilter']) filter = value;
    }
    final recent = json['recentFolderIds'];
    return LibraryViewSettings(
      folderId: json['folderId'] is String ? json['folderId'] as String : null,
      grid: json['grid'] == true,
      sortField: sort,
      ascending: json['ascending'] != false,
      foldersFirst: json['foldersFirst'] != false,
      typeFilter: filter,
      recentFolderIds: recent is List
          ? [
              for (final id in recent)
                if (id is String) id
            ]
          : const [],
    );
  }
}

const Object _unset = Object();

/// Persists the library's last folder, view mode, sort and filter choices in
/// the encrypted settings table under one versioned key.
class LibraryViewStore {
  LibraryViewStore(this._db);

  static const String settingsKey = 'library_view_v1';

  final OrbitDatabase _db;

  Future<LibraryViewSettings> load() async {
    final raw = await readSetting(_db, settingsKey);
    if (raw == null || raw.isEmpty) return const LibraryViewSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        return LibraryViewSettings.fromJson(decoded);
      }
      if (decoded is Map) {
        return LibraryViewSettings.fromJson(
          {for (final entry in decoded.entries) '${entry.key}': entry.value},
        );
      }
    } on Object {
      // Corrupt settings fall back to defaults instead of blocking startup.
    }
    return const LibraryViewSettings();
  }

  Future<void> save(LibraryViewSettings settings) =>
      writeSetting(_db, settingsKey, jsonEncode(settings.toJson()));
}

final libraryViewProvider = StateProvider<LibraryViewSettings>(
  (ref) => const LibraryViewSettings(),
);

/// Width over height per node, learned from thumbnail JPEG headers so grid
/// tiles can size to each image without a schema change.
final thumbnailAspectProvider = StateProvider<Map<String, double>>(
  (ref) => const {},
);

final Map<StateController<Map<String, double>>, Map<String, double>>
    _pendingAspectUpdates = {};
var _aspectFlushScheduled = false;

void rememberThumbnailAspect(WidgetRef ref, String nodeId, double ratio) {
  final notifier = ref.read(thumbnailAspectProvider.notifier);
  final pending = _pendingAspectUpdates.putIfAbsent(notifier, () => {});
  final stored = pending[nodeId] ?? notifier.state[nodeId];
  if (stored != null && (stored - ratio).abs() <= 0.01) return;
  pending[nodeId] = ratio;
  if (_aspectFlushScheduled) return;
  _aspectFlushScheduled = true;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _aspectFlushScheduled = false;
    final updates = _pendingAspectUpdates.entries.toList();
    _pendingAspectUpdates.clear();
    for (final update in updates) {
      final notifier = update.key;
      if (!notifier.mounted) continue;
      final next = {...notifier.state};
      var changed = false;
      for (final entry in update.value.entries) {
        final existing = next[entry.key];
        if (existing != null && (existing - entry.value).abs() <= 0.01) {
          continue;
        }
        next[entry.key] = entry.value;
        changed = true;
      }
      if (!changed) continue;
      while (next.length > 1024) {
        next.remove(next.keys.first);
      }
      notifier.state = next;
    }
  });
  // If called during post-frame callbacks, request the next frame so the
  // queued flush runs even when nothing else schedules a frame.
  WidgetsBinding.instance.ensureVisualUpdate();
}

/// Live, non-deleted folder path leading to [folderId]. Returns an empty path
/// when the folder (or any ancestor) is gone.
Future<List<FolderPathEntry>> liveFolderPath(
  OrbitDatabase db,
  String? folderId,
) async {
  if (folderId == null) return const [];
  final entries = <FolderPathEntry>[];
  final seen = <String>{};
  String? current = folderId;
  while (current != null && seen.add(current)) {
    final node = await db.orbitNodeById(current);
    if (node == null || node.isDeleted || node.kind != NodeKind.folder) {
      return const [];
    }
    entries.insert(0, FolderPathEntry(id: node.id, name: node.name));
    current = node.parentId;
  }
  return entries;
}

class FolderPathEntry {
  const FolderPathEntry({required this.id, required this.name});

  final String id;
  final String name;
}

int compareLibraryRows(
  NodeRow a,
  NodeRow b,
  LibraryViewSettings settings, {
  int? sizeA,
  int? sizeB,
}) {
  final aFolder = a.kind == NodeKind.folder.index;
  final bFolder = b.kind == NodeKind.folder.index;
  if (settings.foldersFirst && aFolder != bFolder) {
    return aFolder ? -1 : 1;
  }
  if (settings.sortField == LibrarySortField.defaultOrder) {
    final byKind = a.kind.compareTo(b.kind);
    if (byKind != 0) return byKind;
    final byName = a.name.compareTo(b.name);
    return byName != 0 ? byName : a.id.compareTo(b.id);
  }
  int byField;
  switch (settings.sortField) {
    case LibrarySortField.defaultOrder:
      byField = a.name.compareTo(b.name);
    case LibrarySortField.name:
      byField = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (byField == 0) byField = a.name.compareTo(b.name);
    case LibrarySortField.date:
      byField = a.updatedPhysical.compareTo(b.updatedPhysical);
      if (byField == 0) byField = a.updatedCounter.compareTo(b.updatedCounter);
      if (byField == 0) byField = a.updatedDevice.compareTo(b.updatedDevice);
    case LibrarySortField.size:
      byField = (sizeA ?? -1).compareTo(sizeB ?? -1);
    case LibrarySortField.type:
      byField = p
          .extension(a.name)
          .toLowerCase()
          .compareTo(p.extension(b.name).toLowerCase());
  }
  if (byField != 0) return settings.ascending ? byField : -byField;
  final tieName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
  if (tieName != 0) return tieName;
  return a.id.compareTo(b.id);
}

List<CategoryFileEntry> sortCategoryEntries(
  List<CategoryFileEntry> entries,
  LibraryViewSettings settings,
) {
  if (settings.sortField == LibrarySortField.defaultOrder) return entries;
  final sizes = {for (final entry in entries) entry.row.id: entry.size};
  final sorted = [...entries];
  sorted.sort(
    (a, b) => compareLibraryRows(
      a.row,
      b.row,
      settings,
      sizeA: sizes[a.row.id],
      sizeB: sizes[b.row.id],
    ),
  );
  return sorted;
}
