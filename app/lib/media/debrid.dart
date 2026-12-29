import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../db/database.dart';
import 'live_tv.dart';
import 'media_extras.dart';
import 'media_http.dart';

/// The services that turn a torrent offer into a plain web link.
enum DebridKind {
  realDebrid('Real-Debrid'),
  premiumize('Premiumize');

  const DebridKind(this.label);
  final String label;
}

enum DebridProblem {
  /// The service refused the key.
  key,

  /// The service does not hold this torrent ready to play.
  notReady,

  /// Nothing in the torrent can be played.
  noFile,
  offline,
}

class DebridException implements Exception {
  const DebridException(this.problem);
  final DebridProblem problem;
}

final _video = RegExp(
  r'\.(mkv|mp4|m4v|avi|mov|webm|ts|m2ts|wmv|mpg|mpeg)$',
  caseSensitive: false,
);

/// The user's own debrid account. The key is kept in the encrypted settings
/// table and is sent to that service only.
class Debrid extends ChangeNotifier {
  Debrid({required OrbitDatabase db, HttpCall? http})
      : _db = db,
        _http = http ?? httpCall;

  static const _settingKey = 'media.debrid';
  static const _real = 'https://api.real-debrid.com/rest/1.0';
  static const _premiumize = 'https://www.premiumize.me/api';

  final OrbitDatabase _db;
  final HttpCall _http;
  Future<void>? _loading;
  DebridKind? _kind;
  String _key = '';

  /// The service in use; null when none is set up.
  DebridKind? get kind => _key.isEmpty ? null : _kind;

  Future<void> load() => _loading ??= () async {
        try {
          final saved = await _db.getSetting(_settingKey);
          if (saved == null) return;
          final json = jsonDecode(saved);
          if (json is! Map) return;
          _kind = DebridKind.values.asNameMap()[json['kind']];
          _key = _kind != null && json['key'] is String
              ? json['key'] as String
              : '';
        } on Object {
          // As if none was set up.
        }
        notifyListeners();
      }();

  /// Checks [key] with the service and keeps it. Gives the account's name.
  Future<String> connect(DebridKind kind, String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) throw const DebridException(DebridProblem.key);
    final name = await _account(kind, trimmed);
    _kind = kind;
    _key = trimmed;
    await _db.setSetting(
      _settingKey,
      jsonEncode({'kind': kind.name, 'key': trimmed}),
    );
    notifyListeners();
    return name;
  }

  Future<void> disconnect() async {
    _key = '';
    _kind = null;
    await _db.setSetting(_settingKey, '{}');
    notifyListeners();
  }

  Future<Object?> _ask(
    Uri url, {
    String method = 'GET',
    String? key,
    Map<String, String>? form,
  }) async {
    final HttpAnswer answer;
    try {
      answer = await _http(
        url,
        method: method,
        headers: {
          if (key != null) 'Authorization': 'Bearer $key',
          if (form != null) 'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: form == null ? null : formBody(form),
      );
    } on MediaHttpException {
      throw const DebridException(DebridProblem.offline);
    }
    if (answer.status == 401 || answer.status == 403) {
      throw const DebridException(DebridProblem.key);
    }
    if (answer.status >= 400) {
      throw const DebridException(DebridProblem.notReady);
    }
    if (answer.body.trim().isEmpty) return null;
    try {
      return jsonDecode(answer.body);
    } on FormatException {
      throw const DebridException(DebridProblem.offline);
    }
  }

  Future<String> _account(DebridKind kind, String key) async {
    switch (kind) {
      case DebridKind.realDebrid:
        final user = await _ask(Uri.parse('$_real/user'), key: key);
        if (user is! Map || user['username'] is! String) {
          throw const DebridException(DebridProblem.key);
        }
        return user['username'] as String;
      case DebridKind.premiumize:
        final info = await _ask(
          Uri.parse('$_premiumize/account/info'),
          method: 'POST',
          key: key,
          form: {'apikey': key},
        );
        if (info is! Map || info['status'] != 'success') {
          throw const DebridException(DebridProblem.key);
        }
        return '${info['customer_id'] ?? ''}';
    }
  }

  /// A plain link for [torrent], when the service holds it ready.
  Future<LiveStream> resolve(TorrentOffer torrent) async {
    await load();
    final kind = this.kind;
    if (kind == null) throw const DebridException(DebridProblem.key);
    final magnet = 'magnet:?xt=urn:btih:${torrent.infoHash}';
    final found = switch (kind) {
      DebridKind.realDebrid => await _realDebrid(torrent, magnet),
      DebridKind.premiumize => await _fromPremiumize(torrent, magnet),
    };
    return LiveStream(
      url: found.url,
      name: torrent.name,
      detail: torrent.detail,
      fileName: found.name,
    );
  }

  /// The file a torrent offer means: the one it numbers, else the one it
  /// names, else the largest video.
  static int _pick(
    TorrentOffer torrent,
    List<({String path, int bytes})> files,
  ) {
    final index = torrent.fileIndex;
    if (index != null && index >= 0 && index < files.length) return index;
    final wanted = torrent.fileName?.toLowerCase();
    var best = -1;
    for (final (i, file) in files.indexed) {
      if (wanted != null && file.path.toLowerCase().endsWith(wanted)) return i;
      if (!_video.hasMatch(file.path)) continue;
      if (best < 0 || file.bytes > files[best].bytes) best = i;
    }
    return best;
  }

  Future<({String url, String name})> _realDebrid(
    TorrentOffer torrent,
    String magnet,
  ) async {
    final key = _key;
    final added = await _ask(
      Uri.parse('$_real/torrents/addMagnet'),
      method: 'POST',
      key: key,
      form: {'magnet': magnet},
    );
    final id = added is Map ? added['id'] : null;
    if (id is! String || id.isEmpty) {
      throw const DebridException(DebridProblem.notReady);
    }
    final info = Uri.parse('$_real/torrents/info/$id');
    var kept = false;
    try {
      var state = await _ask(info, key: key);
      if (state is! Map) throw const DebridException(DebridProblem.notReady);
      final listed = [
        for (final file in state['files'] as List? ?? const [])
          if (file is Map)
            (
              id: file['id'],
              path: '${file['path'] ?? ''}',
              bytes: file['bytes'] is int ? file['bytes'] as int : 0,
            ),
      ];
      final at = _pick(
        torrent,
        [for (final file in listed) (path: file.path, bytes: file.bytes)],
      );
      if (at < 0) throw const DebridException(DebridProblem.noFile);
      if (state['status'] == 'waiting_files_selection') {
        await _ask(
          Uri.parse('$_real/torrents/selectFiles/$id'),
          method: 'POST',
          key: key,
          form: {'files': '${listed[at].id}'},
        );
        state = await _ask(info, key: key);
      }
      final links = state is Map ? state['links'] as List? ?? const [] : [];
      if (state is! Map || state['status'] != 'downloaded' || links.isEmpty) {
        throw const DebridException(DebridProblem.notReady);
      }
      final open = await _ask(
        Uri.parse('$_real/unrestrict/link'),
        method: 'POST',
        key: key,
        form: {'link': '${links.first}'},
      );
      final url = open is Map ? open['download'] : null;
      if (url is! String || !url.startsWith('http')) {
        throw const DebridException(DebridProblem.notReady);
      }
      kept = true;
      return (url: url, name: '${open is Map ? open['filename'] ?? '' : ''}');
    } finally {
      // A torrent that is not ready is not left to download unasked.
      if (!kept) {
        try {
          await _ask(
            Uri.parse('$_real/torrents/delete/$id'),
            method: 'DELETE',
            key: key,
          );
        } on DebridException {
          // The service clears it in time.
        }
      }
    }
  }

  Future<({String url, String name})> _fromPremiumize(
    TorrentOffer torrent,
    String magnet,
  ) async {
    final answer = await _ask(
      Uri.parse('$_premiumize/transfer/directdl'),
      method: 'POST',
      key: _key,
      form: {'src': magnet, 'apikey': _key},
    );
    if (answer is! Map || answer['status'] != 'success') {
      throw const DebridException(DebridProblem.notReady);
    }
    final content = [
      for (final file in answer['content'] as List? ?? const [])
        if (file is Map && file['link'] is String) file,
    ];
    final at = _pick(torrent, [
      for (final file in content)
        (
          path: '${file['path'] ?? ''}',
          bytes: file['size'] is int ? file['size'] as int : 0,
        ),
    ]);
    if (at < 0) throw const DebridException(DebridProblem.noFile);
    final path = '${content[at]['path'] ?? ''}';
    return (
      url: content[at]['link'] as String,
      name: path.split('/').last,
    );
  }
}
