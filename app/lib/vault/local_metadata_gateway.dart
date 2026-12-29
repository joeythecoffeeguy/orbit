import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'metadata_sync.dart';

const String _metadataDirectoryName = 'metadata';
const int _sequenceDigits = 12;

/// Local stand-in for the vault metadata channel. Each message is one
/// encrypted op or snapshot, written as `metadata/<seq>.bin`.
class LocalMetadataGateway implements MetadataGateway, MutableMetadataGateway {
  LocalMetadataGateway(this.root);

  final Directory root;
  int? _cachedNextSequence;

  Directory get _directory =>
      Directory(p.join(root.path, _metadataDirectoryName));

  @override
  Future<void> postMessage(List<int> bytes) async {
    if (Platform.isAndroid) {
      await _postMessageAsync(bytes);
      return;
    }
    _directory.createSync(recursive: true);
    final sequence = _nextSequence();
    final name = _nameFor(sequence);
    final temp = File(p.join(_directory.path, '$name.tmp'));
    try {
      temp.writeAsBytesSync(bytes, flush: true);
      temp.renameSync(p.join(_directory.path, name));
      _cachedNextSequence = sequence + 1;
    } on FileSystemException {
      _deleteQuietly(temp);
      rethrow;
    }
  }

  Future<void> _postMessageAsync(List<int> bytes) async {
    await _directory.create(recursive: true);
    final sequence = await _nextSequenceAsync();
    final name = _nameFor(sequence);
    final temp = File(p.join(_directory.path, '$name.tmp'));
    try {
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(p.join(_directory.path, name));
      _cachedNextSequence = sequence + 1;
    } on FileSystemException {
      await _deleteQuietlyAsync(temp);
      rethrow;
    }
  }

  @override
  Future<List<Uint8List>> loadMessages() async => [
        for (final message in await loadStoredMessages()) message.bytes,
      ];

  @override
  Future<List<StoredMetadataMessage>> loadStoredMessages() async {
    if (Platform.isAndroid) {
      if (!await _directory.exists()) return [];
      final names = <String>[];
      await for (final entity in _directory.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (_sequenceOf(name) != null) names.add(name);
      }
      names.sort();
      final stored = <StoredMetadataMessage>[];
      for (final name in names) {
        final bytes = await File(p.join(_directory.path, name)).readAsBytes();
        stored.add(StoredMetadataMessage(id: name, bytes: bytes));
      }
      return stored;
    }
    if (!_directory.existsSync()) return [];
    final names = _messageFiles().map((file) => p.basename(file.path)).toList()
      ..sort();
    return [
      for (final name in names)
        StoredMetadataMessage(
          id: name,
          bytes: File(p.join(_directory.path, name)).readAsBytesSync(),
        ),
    ];
  }

  @override
  Future<void> deleteMessages(Iterable<String> ids) async {
    var deleted = false;
    try {
      for (final id in ids) {
        if (p.basename(id) != id || _sequenceOf(id) == null) continue;
        final file = File(p.join(_directory.path, id));
        if (Platform.isAndroid) {
          try {
            await file.delete();
            deleted = true;
          } on PathNotFoundException {
            // Already deleted; treat as removed.
          }
        } else {
          try {
            file.deleteSync();
            deleted = true;
          } on PathNotFoundException {
            // Already deleted; treat as removed.
          }
        }
      }
    } finally {
      if (deleted) _cachedNextSequence = null;
    }
  }

  int _nextSequence() {
    final cached = _cachedNextSequence;
    if (cached != null) {
      final name = _nameFor(cached);
      if (!File(p.join(_directory.path, name)).existsSync()) return cached;
      _cachedNextSequence = null;
    }
    var highest = -1;
    for (final file in _messageFiles()) {
      final sequence = _sequenceOf(p.basename(file.path));
      if (sequence != null && sequence > highest) highest = sequence;
    }
    final next = highest + 1;
    _cachedNextSequence = next;
    return next;
  }

  Future<int> _nextSequenceAsync() async {
    final cached = _cachedNextSequence;
    if (cached != null) {
      final name = _nameFor(cached);
      if (!await File(p.join(_directory.path, name)).exists()) return cached;
      _cachedNextSequence = null;
    }
    var highest = -1;
    if (await _directory.exists()) {
      await for (final entity in _directory.list()) {
        if (entity is! File) continue;
        final sequence = _sequenceOf(p.basename(entity.path));
        if (sequence != null && sequence > highest) highest = sequence;
      }
    }
    final next = highest + 1;
    _cachedNextSequence = next;
    return next;
  }

  List<File> _messageFiles() => [
        for (final entity in _directory.listSync())
          if (entity is File && _sequenceOf(p.basename(entity.path)) != null)
            entity,
      ];

  int? _sequenceOf(String name) {
    if (!name.endsWith('.bin')) return null;
    return int.tryParse(name.substring(0, name.length - '.bin'.length));
  }

  String _nameFor(int sequence) =>
      '${sequence.toString().padLeft(_sequenceDigits, '0')}.bin';

  void _deleteQuietly(File file) {
    try {
      if (file.existsSync()) file.deleteSync();
    } on FileSystemException {
      // The next sequence reuses this number and overwrites the temp file.
    }
  }

  Future<void> _deleteQuietlyAsync(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // The next sequence reuses this number and overwrites the temp file.
    }
  }
}
