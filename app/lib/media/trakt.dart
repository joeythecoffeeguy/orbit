/// Keeps watched marks in step with a Trakt account.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../db/database.dart';
import 'simkl.dart';

/// Sends one JSON request to Trakt.
typedef TraktSend = Future<SimklReply> Function(
  String method,
  Uri url, {
  required Map<String, String> headers,
  String? body,
});

Future<SimklReply> traktHttp(
  String method,
  Uri url, {
  required Map<String, String> headers,
  String? body,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.openUrl(method, url);
    request.headers.set(HttpHeaders.userAgentHeader, 'OrbitMedia/1.0');
    request.headers.contentType = ContentType.json;
    headers.forEach(request.headers.set);
    if (body != null) request.add(utf8.encode(body));
    final response = await request.close().timeout(const Duration(seconds: 30));
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 30))) {
      bytes.add(chunk);
    }
    return (
      status: response.statusCode,
      body: utf8.decode(bytes.takeBytes(), allowMalformed: true),
    );
  } finally {
    client.close(force: true);
  }
}

/// Turns watch keys (`movie:603`, `tv:1396:s1e2`) into a history body.
/// Keys that are not a matched title are left out.
Map<String, Object?> traktHistoryBody(Iterable<SimklChange> changes) {
  final movies = <Map<String, Object?>>[];
  final shows = <int, Map<int, List<Map<String, Object?>>>>{};
  final episode = RegExp(r'^tv:(\d+):s(\d+)e(\d+)$');
  final movie = RegExp(r'^movie:(\d+)$');
  for (final change in changes) {
    final when = DateTime.fromMillisecondsSinceEpoch(change.at, isUtc: true)
        .toIso8601String();
    final film = movie.firstMatch(change.key);
    final part = episode.firstMatch(change.key);
    if (film != null) {
      movies.add({
        'ids': {'tmdb': int.parse(film.group(1)!)},
        if (change.watched) 'watched_at': when,
      });
    } else if (part != null) {
      shows
          .putIfAbsent(int.parse(part.group(1)!), () => {})
          .putIfAbsent(int.parse(part.group(2)!), () => [])
          .add({
        'number': int.parse(part.group(3)!),
        if (change.watched) 'watched_at': when,
      });
    }
  }
  return {
    if (movies.isNotEmpty) 'movies': movies,
    if (shows.isNotEmpty)
      'shows': [
        for (final show in shows.entries)
          {
            'ids': {'tmdb': show.key},
            'seasons': [
              for (final season in show.value.entries)
                {'number': season.key, 'episodes': season.value},
            ],
          },
      ],
  };
}

/// Reads `/sync/watched/movies` or `/sync/watched/shows` into watch keys and
/// when each was watched. Entries without a TMDB id are skipped.
Map<String, int> parseTraktWatched(String body) {
  final json = jsonDecode(body);
  final found = <String, int>{};
  if (json is! List) return found;
  int at(Object? stamp) =>
      DateTime.tryParse(stamp is String ? stamp : '')?.millisecondsSinceEpoch ??
      DateTime.now().millisecondsSinceEpoch;
  Object? tmdb(Object? entry) {
    final ids = entry is Map ? entry['ids'] : null;
    return ids is Map ? ids['tmdb'] : null;
  }

  for (final entry in json) {
    if (entry is! Map) continue;
    final film = tmdb(entry['movie']);
    if (film != null) found['movie:$film'] = at(entry['last_watched_at']);
    final show = tmdb(entry['show']);
    if (show == null) continue;
    for (final season in entry['seasons'] as List? ?? const []) {
      if (season is! Map) continue;
      for (final episode in season['episodes'] as List? ?? const []) {
        if (episode is! Map) continue;
        final s = season['number'];
        final e = episode['number'];
        if (s is! int || e is! int) continue;
        found['tv:$show:s${s}e$e'] =
            at(episode['last_watched_at'] ?? entry['last_watched_at']);
      }
    }
  }
  return found;
}

const _settingKey = 'media.trakt';

/// The Trakt account, its sign-in, and the marks waiting to be sent.
class TraktSync implements WatchSync {
  TraktSync({
    required OrbitDatabase db,
    TraktSend? send,
    DateTime Function()? now,
  })  : _db = db,
        _send = send ?? traktHttp,
        _now = now ?? DateTime.now;

  final OrbitDatabase _db;
  final TraktSend _send;
  final DateTime Function() _now;

  String _clientId = '';
  String _secret = '';
  String? _access;
  String? _refresh;
  int _expiresAt = 0;

  /// Trakt's watched stamps at the last read, movies then episodes.
  String? _activity;
  final List<SimklChange> _pending = [];
  Future<void>? _loading;

  @override
  bool get connected => _refresh != null;
  @override
  int get waiting => _pending.length;

  @override
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final raw = await _db.getSetting(_settingKey);
    if (raw == null) return;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    _clientId = json['clientId'] as String? ?? '';
    _secret = json['secret'] as String? ?? '';
    _access = json['access'] as String?;
    _refresh = json['refresh'] as String?;
    _expiresAt = json['expiresAt'] as int? ?? 0;
    _activity = json['activity'] as String?;
    _pending.addAll([
      for (final p in json['pending'] as List? ?? const [])
        (
          key: p['key'] as String,
          watched: p['watched'] as bool,
          at: p['at'] as int,
        ),
    ]);
  }

  Future<void> _save() => _db.setSetting(
        _settingKey,
        jsonEncode({
          'clientId': _clientId,
          'secret': _secret,
          'access': _access,
          'refresh': _refresh,
          'expiresAt': _expiresAt,
          'activity': _activity,
          'pending': [
            for (final p in _pending)
              {'key': p.key, 'watched': p.watched, 'at': p.at},
          ],
        }),
      );

  Map<String, String> get _headers => {
        'trakt-api-key': _clientId,
        'trakt-api-version': '2',
      };

  Map<String, Object?> get _app => {
        'client_id': _clientId,
        if (_secret.isNotEmpty) 'client_secret': _secret,
      };

  Future<SimklReply> _auth(String path, Map<String, Object?> body) => _send(
        'POST',
        Uri.https('auth.trakt.tv', path),
        headers: _headers,
        body: jsonEncode(body),
      );

  /// Asks Trakt for a code. New app details sign the old account out.
  Future<SimklCode> start(String clientId, String secret) async {
    await load();
    final id = clientId.trim();
    if (id != _clientId || secret.trim() != _secret) {
      _clientId = id;
      _secret = secret.trim();
      _access = _refresh = _activity = null;
      await _save();
    }
    final reply = await _auth('/oauth/device/code', {'client_id': _clientId});
    final json = _json(reply);
    if (reply.status != 200 || json['device_code'] is! String) {
      throw SimklException('${json['error'] ?? reply.status}');
    }
    return (
      userCode: json['user_code'] as String,
      deviceCode: json['device_code'] as String,
      page: Uri.parse(json['verification_url'] as String),
      interval: Duration(seconds: (json['interval'] as num?)?.toInt() ?? 5),
      expiresIn:
          Duration(seconds: (json['expires_in'] as num?)?.toInt() ?? 600),
    );
  }

  /// Checks once whether the code was entered. True when signed in; false
  /// while waiting. Throws when the code was refused or ran out.
  Future<bool> check(SimklCode code) async {
    final reply = await _auth(
      '/oauth/device/token',
      {'code': code.deviceCode, ..._app},
    );
    final json = _json(reply);
    if (reply.status == 200 && json['access_token'] is String) {
      await _keep(json);
      return true;
    }
    // 400 is still waiting.
    if (reply.status == 400) return false;
    if (reply.status == 429) throw const SimklException('slow_down');
    // Unknown code, already used, ran out, or refused.
    throw SimklException(
      '${reply.status}',
      terminal: const {404, 409, 410, 418}.contains(reply.status),
    );
  }

  Future<void> signOut() async {
    _access = _refresh = _activity = null;
    _expiresAt = 0;
    _pending.clear();
    await _save();
  }

  Map<String, dynamic> _json(SimklReply reply) {
    try {
      final json = jsonDecode(reply.body);
      return json is Map<String, dynamic> ? json : const {};
    } on FormatException {
      return const {};
    }
  }

  Future<void> _keep(Map<String, dynamic> json) async {
    _access = json['access_token'] as String;
    // Trakt's refresh tokens work once; the new one replaces the old.
    _refresh = json['refresh_token'] as String? ?? _refresh;
    _expiresAt = _now().millisecondsSinceEpoch +
        ((json['expires_in'] as num?)?.toInt() ?? 604800) * 1000;
    await _save();
  }

  Future<void>? _renewing;

  /// A token that works, renewed when it is about to run out.
  Future<String> _token({bool renew = false}) async {
    final fresh = _expiresAt - _now().millisecondsSinceEpoch > 60 * 60 * 1000;
    if (_access == null || !fresh || renew) {
      // One renewal at a time: a second would spend a used refresh token.
      await (_renewing ??= _renew().whenComplete(() => _renewing = null));
    }
    return _access!;
  }

  Future<void> _renew() async {
    final refresh = _refresh;
    if (refresh == null) throw const SimklException('signed_out');
    final reply = await _auth('/oauth/token', {
      'refresh_token': refresh,
      'grant_type': 'refresh_token',
      'redirect_uri': 'urn:ietf:wg:oauth:2.0:oob',
      ..._app,
    });
    final json = _json(reply);
    if (reply.status == 200 && json['access_token'] is String) {
      await _keep(json);
      return;
    }
    if (reply.status == 400 || reply.status == 401) {
      // The grant is gone; marks stay queued for the next sign-in.
      _access = _refresh = null;
      await _save();
    }
    throw SimklException('${json['error'] ?? reply.status}');
  }

  Future<SimklReply> _call(String method, String path, {Object? body}) async {
    final text = body == null ? null : jsonEncode(body);
    Future<SimklReply> go(String token) => _send(
          method,
          Uri.https('api.trakt.tv', path),
          headers: {..._headers, 'Authorization': 'Bearer $token'},
          body: text,
        );
    var reply = await go(await _token());
    if (reply.status == 401) reply = await go(await _token(renew: true));
    if (reply.status < 200 || reply.status >= 300) {
      throw SimklException('${reply.status}');
    }
    return reply;
  }

  @override
  Future<void> queue(String key, {required bool watched}) async {
    await load();
    if (!connected) return;
    _pending
      ..removeWhere((p) => p.key == key)
      ..add((key: key, watched: watched, at: _now().millisecondsSinceEpoch));
    await _save();
  }

  @override
  Future<void> push() async {
    await load();
    if (!connected || _pending.isEmpty) return;
    final batch = [..._pending];
    var wrote = false;
    for (final watched in [true, false]) {
      final body = traktHistoryBody(batch.where((p) => p.watched == watched));
      if (body.isEmpty) continue;
      // Trakt takes one write a second.
      if (wrote) await Future<void>.delayed(const Duration(milliseconds: 1100));
      wrote = true;
      await _call(
        'POST',
        watched ? '/sync/history' : '/sync/history/remove',
        body: body,
      );
    }
    _pending.removeWhere(batch.contains);
    await _save();
  }

  @override
  Future<Map<String, int>> pull() async {
    await load();
    if (!connected) return const {};
    final activity = _json(await _call('GET', '/sync/last_activities'));
    String? stamp(String kind) {
      final part = activity[kind];
      return part is Map ? part['watched_at'] as String? : null;
    }

    final latest = '${stamp('movies')} ${stamp('episodes')}';
    if (latest == _activity) return const {};
    final found = <String, int>{};
    for (final kind in ['movies', 'shows']) {
      found.addAll(
        parseTraktWatched((await _call('GET', '/sync/watched/$kind')).body),
      );
    }
    _activity = latest;
    await _save();
    return found;
  }
}
