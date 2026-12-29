import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../db/database.dart';
import 'live_proxy.dart';
import 'live_tv.dart';

enum DownloadState { queued, running, done, failed }

/// Why a download stopped.
enum DownloadProblem { offline, notAFile }

/// A movie or episode kept on the device from an add-on's stream.
class MediaDownload {
  MediaDownload({
    required this.id,
    required this.title,
    required this.detail,
    required this.url,
    required this.path,
    required this.nodeId,
    this.headers = const {},
    this.posterPath,
    this.watchKey,
    this.received = 0,
    this.total = 0,
    this.state = DownloadState.queued,
    this.problem,
  });

  final String id;
  final String title;

  /// The episode, or what the add-on called the stream.
  final String detail;
  final String url;
  final Map<String, String> headers;
  final String path;

  /// Where playback is remembered; the same as when streaming the title.
  final String nodeId;
  final String? posterPath;
  final String? watchKey;
  int received;
  int total;
  DownloadState state;
  DownloadProblem? problem;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'detail': detail,
        'url': url,
        if (headers.isNotEmpty) 'headers': headers,
        'path': path,
        'node': nodeId,
        if (posterPath != null) 'poster': posterPath,
        if (watchKey != null) 'watch': watchKey,
        'received': received,
        'total': total,
        'state': state.name,
        if (problem != null) 'problem': problem!.name,
      };

  static MediaDownload fromJson(Map<String, dynamic> json) => MediaDownload(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        detail: json['detail'] as String? ?? '',
        url: json['url'] as String,
        headers: {
          for (final entry in (json['headers'] as Map? ?? const {}).entries)
            '${entry.key}': '${entry.value}',
        },
        path: json['path'] as String,
        nodeId: json['node'] as String,
        posterPath: json['poster'] as String?,
        watchKey: json['watch'] as String?,
        received: json['received'] as int? ?? 0,
        total: json['total'] as int? ?? 0,
        state: DownloadState.values.byName(json['state'] as String),
        problem: json['problem'] == null
            ? null
            : DownloadProblem.values.byName(json['problem'] as String),
      );
}

final _unsafe = RegExp('[^A-Za-z0-9]');
final _ending = RegExp(r'\.([A-Za-z0-9]{2,4})$');

/// Downloads add-on streams that are plain files, one at a time, picking
/// up where they stopped. A stream that is a playlist of pieces rather
/// than a file cannot be kept and says so.
class MediaDownloads extends ChangeNotifier {
  MediaDownloads({
    required OrbitDatabase db,
    required Future<Directory> Function() directory,
    Future<void> Function(String? text)? hold,
  })  : _db = db,
        _directory = directory,
        _hold = hold;

  static const _setting = 'media.downloads';

  final OrbitDatabase _db;
  final Future<Directory> Function() _directory;

  /// Keeps the app alive while downloading; null text lets go.
  final Future<void> Function(String? text)? _hold;
  final _list = <MediaDownload>[];
  Future<void>? _loading;
  Future<void>? _working;
  HttpClient? _client;
  bool _disposed = false;

  List<MediaDownload> get all => List.unmodifiable(_list);

  Future<void> load() => _loading ??= () async {
        final raw = await _db.getSetting(_setting);
        if (raw != null) {
          for (final entry in jsonDecode(raw) as List) {
            final download =
                MediaDownload.fromJson((entry as Map).cast<String, dynamic>());
            // Whatever was under way when the app closed carries on.
            if (download.state == DownloadState.running) {
              download.state = DownloadState.queued;
            }
            _list.add(download);
          }
        }
        _notify();
        _work();
      }();

  Future<void> _save() => _db.setSetting(
        _setting,
        jsonEncode([for (final download in _list) download.toJson()]),
      );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// The finished or running download remembered under [nodeId].
  MediaDownload? forNode(String nodeId) =>
      _list.where((d) => d.nodeId == nodeId).firstOrNull;

  /// Queues [stream] to be kept for [nodeId], replacing an earlier try.
  Future<MediaDownload> start({
    required String nodeId,
    required String title,
    required String detail,
    required LiveStream stream,
    String? posterPath,
    String? watchKey,
  }) async {
    await load();
    final earlier = forNode(nodeId);
    if (earlier != null) await remove(earlier.id);
    final folder = await _directory();
    await folder.create(recursive: true);
    final name = stream.fileName ?? Uri.parse(stream.url).path;
    final ending = _ending.firstMatch(name)?.group(1)?.toLowerCase() ?? 'mp4';
    final id = '${nodeId.replaceAll(_unsafe, '_')}_'
        '${DateTime.now().millisecondsSinceEpoch}';
    final download = MediaDownload(
      id: id,
      title: title,
      detail: detail,
      url: stream.url,
      headers: stream.headers,
      path: '${folder.path}/$id.$ending',
      nodeId: nodeId,
      posterPath: posterPath,
      watchKey: watchKey,
    );
    _list.insert(0, download);
    await _save();
    _notify();
    _work();
    return download;
  }

  Future<void> retry(String id) async {
    final download = _list.where((d) => d.id == id).firstOrNull;
    if (download == null || download.state != DownloadState.failed) return;
    download
      ..state = DownloadState.queued
      ..problem = null;
    await _save();
    _notify();
    _work();
  }

  /// Forgets a download and deletes its file.
  Future<void> remove(String id) async {
    final download = _list.where((d) => d.id == id).firstOrNull;
    if (download == null) return;
    _list.remove(download);
    if (download.state == DownloadState.running) {
      _client?.close(force: true);
    }
    try {
      await File(download.path).delete();
    } on Object {
      // Nothing had been written yet.
    }
    await _save();
    _notify();
  }

  void _work() => _working ??= () async {
        var held = false;
        // Lets the future be stored before the work can finish.
        await Future<void>.value();
        try {
          while (!_disposed) {
            final next =
                _list.where((d) => d.state == DownloadState.queued).firstOrNull;
            if (next == null) break;
            held = true;
            await _hold?.call(next.title);
            await _run(next);
          }
        } finally {
          if (held) await _hold?.call(null);
          _working = null;
        }
      }();

  /// Waits until nothing is queued or running.
  Future<void> idle() async {
    while (_working != null) {
      await _working;
    }
  }

  Future<void> _run(MediaDownload download) async {
    download.state = DownloadState.running;
    _notify();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    _client = client;
    IOSink? sink;
    try {
      final file = File(download.path);
      var have = await file.exists() ? await file.length() : 0;
      var url = Uri.parse(download.url);
      late HttpClientResponse response;
      for (var hop = 0;; hop++) {
        if (hop == 6) throw const HttpException('Too many redirects');
        final request = await client.getUrl(url);
        request.followRedirects = false;
        request.headers.set(HttpHeaders.userAgentHeader, LiveProxy.userAgent);
        download.headers.forEach(request.headers.set);
        if (have > 0) {
          request.headers.set(HttpHeaders.rangeHeader, 'bytes=$have-');
        }
        response = await request.close().timeout(const Duration(seconds: 30));
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (response.isRedirect && location != null) {
          await response.drain<void>();
          url = url.resolve(location);
          continue;
        }
        break;
      }
      if (response.statusCode == HttpStatus.requestedRangeNotSatisfiable &&
          have > 0) {
        // The whole file was already here.
        await response.drain<void>();
        download
          ..received = have
          ..total = have
          ..state = DownloadState.done;
        return;
      }
      if (response.statusCode >= 400) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final type = response.headers.contentType?.mimeType.toLowerCase() ?? '';
      if (response.statusCode != HttpStatus.partialContent) have = 0;
      final length = response.contentLength;
      download
        ..received = have
        ..total = length >= 0 ? have + length : 0;
      sink = file.openWrite(mode: have > 0 ? FileMode.append : FileMode.write);
      var first = true;
      var told = DateTime.now();
      await for (final chunk in response.timeout(const Duration(seconds: 60))) {
        if (first) {
          first = false;
          final head = utf8.decode(
            chunk.length > 16 ? chunk.sublist(0, 16) : chunk,
            allowMalformed: true,
          );
          if (have == 0 &&
              (type.contains('mpegurl') ||
                  type == 'text/html' ||
                  head.trimLeft().startsWith('#EXTM3U'))) {
            throw const _NotAFile();
          }
        }
        if (!_list.contains(download)) return;
        sink.add(chunk);
        download.received += chunk.length;
        final now = DateTime.now();
        if (now.difference(told) > const Duration(milliseconds: 700)) {
          told = now;
          _notify();
        }
      }
      await sink.flush();
      download.state = DownloadState.done;
      if (download.total == 0) download.total = download.received;
    } on _NotAFile {
      download
        ..state = DownloadState.failed
        ..problem = DownloadProblem.notAFile;
    } on Object {
      if (_list.contains(download)) {
        download
          ..state = DownloadState.failed
          ..problem = DownloadProblem.offline;
      }
    } finally {
      try {
        await sink?.close();
      } on Object {
        // The file went away with the download.
      }
      client.close(force: true);
      _client = null;
      if (download.problem == DownloadProblem.notAFile) {
        try {
          await File(download.path).delete();
        } on Object {
          // Nothing was written.
        }
      }
      if (!_disposed) {
        await _save();
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _client?.close(force: true);
    super.dispose();
  }
}

class _NotAFile implements Exception {
  const _NotAFile();
}
