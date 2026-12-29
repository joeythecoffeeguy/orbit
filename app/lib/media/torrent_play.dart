import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../db/database.dart';
import '../vault/vault_service.dart';
import 'live_tv.dart';
import 'range_server.dart';

enum TorrentProblem {
  /// Nobody answered with what the torrent holds.
  noPeers,

  /// Nothing in the torrent can be played.
  noFile,

  /// The engine cannot run on this device.
  unavailable,
}

class TorrentException implements Exception {
  const TorrentException(this.problem);
  final TorrentProblem problem;
}

/// The file of a torrent being fetched for playing.
class TorrentFile {
  const TorrentFile({
    required this.id,
    required this.path,
    required this.length,
    required this.name,
  });

  final int id;
  final String path;
  final int length;
  final String name;
}

/// The engine that fetches torrents. On Android it is libtorrent, in the
/// app's own process.
abstract class TorrentBackend {
  Future<TorrentFile> start({
    required String infoHash,
    int? fileIndex,
    String? fileName,
    List<String> trackers,
  });

  /// Completes once the bytes from [offset] on are on the device.
  Future<void> ensure(int id, int offset, int length);
  Future<void> stop(int id);
}

class ChannelTorrentBackend implements TorrentBackend {
  static const _channel = MethodChannel('orbit/torrent');

  @override
  Future<TorrentFile> start({
    required String infoHash,
    int? fileIndex,
    String? fileName,
    List<String> trackers = const [],
  }) async {
    try {
      final answer = await _channel.invokeMapMethod<String, Object?>('start', {
        'hash': infoHash,
        'index': fileIndex,
        'name': fileName,
        'trackers': trackers,
      });
      return TorrentFile(
        id: answer!['id']! as int,
        path: answer['path']! as String,
        length: (answer['length']! as num).toInt(),
        name: answer['name']! as String,
      );
    } on PlatformException catch (error) {
      throw TorrentException(
        switch (error.code) {
          'metadata' => TorrentProblem.noPeers,
          'nofile' => TorrentProblem.noFile,
          _ => TorrentProblem.unavailable,
        },
      );
    } on MissingPluginException {
      throw const TorrentException(TorrentProblem.unavailable);
    }
  }

  @override
  Future<void> ensure(int id, int offset, int length) => _channel
      .invokeMethod<void>('ensure', {'id': id, 'offset': offset, 'n': length});

  @override
  Future<void> stop(int id) async {
    try {
      await _channel.invokeMethod<void>('stop', {'id': id});
    } on Object {
      // Nothing left to stop.
    }
  }
}

const _base32 = 'abcdefghijklmnopqrstuvwxyz234567';

/// An info hash as 40 hex digits; add-ons also give it as 32 letters.
String hexInfoHash(String hash) {
  final text = hash.toLowerCase();
  if (text.length != 32) return text;
  var bits = BigInt.zero;
  for (final unit in text.codeUnits) {
    bits =
        (bits << 5) | BigInt.from(_base32.indexOf(String.fromCharCode(unit)));
  }
  return bits.toRadixString(16).padLeft(40, '0');
}

class _TorrentSource implements RangeSource {
  _TorrentSource(this._backend, this._file);

  static const _step = 512 * 1024;

  final TorrentBackend _backend;
  final TorrentFile _file;

  @override
  int get length => _file.length;

  @override
  String get name => _file.name;

  @override
  Stream<List<int>> read(int start, int end) async* {
    RandomAccessFile? opened;
    try {
      var at = start;
      while (at < end) {
        final count = min(_step, end - at);
        await _backend.ensure(_file.id, at, count);
        opened ??= await File(_file.path).open();
        await opened.setPosition(at);
        final bytes = await opened.read(count);
        if (bytes.isEmpty) throw const FileSystemException('Short read');
        yield bytes;
        at += bytes.length;
      }
    } finally {
      await opened?.close();
    }
  }

  @override
  Future<void> close() => _backend.stop(_file.id);
}

/// Playing torrents straight from other people, without a debrid account.
/// Off until the user turns it on: everyone sharing the torrent sees the
/// device's address.
class TorrentPlay extends ChangeNotifier {
  TorrentPlay({required OrbitDatabase db, TorrentBackend? backend})
      : _db = db,
        _backend = backend ?? ChannelTorrentBackend();

  static const _settingKey = 'media.torrents';

  final OrbitDatabase _db;
  final TorrentBackend _backend;
  Future<void>? _loading;
  bool _on = false;

  bool get on => _on;

  Future<void> load() => _loading ??= () async {
        try {
          _on = await _db.getSetting(_settingKey) == 'on';
        } on Object {
          // Stays off.
        }
        notifyListeners();
      }();

  Future<void> setOn(bool on) async {
    await load();
    _on = on;
    notifyListeners();
    await _db.setSetting(_settingKey, on ? 'on' : 'off');
  }

  /// Starts fetching [offer] and gives the player an address for it. The
  /// pieces are deleted again when the player stops.
  Future<MediaStreamHandle> open(TorrentOffer offer) async {
    final file = await _backend.start(
      infoHash: hexInfoHash(offer.infoHash),
      fileIndex: offer.fileIndex,
      fileName: offer.fileName,
      trackers: offer.trackers,
    );
    try {
      return await serveRange(_TorrentSource(_backend, file));
    } on Object {
      await _backend.stop(file.id);
      rethrow;
    }
  }
}
