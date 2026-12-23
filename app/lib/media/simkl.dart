/// Keeps watched marks in step with a Simkl account.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../db/database.dart';

typedef SimklReply = ({int status, String body});

/// Sends one request. A JSON [body] is sent as is; [form] is form-encoded.
typedef SimklSend = Future<SimklReply> Function(
  String method,
  Uri url, {
  String? bearer,
  String? body,
  Map<String, String>? form,
});

const _agent = 'OrbitMedia/1.0';

Future<SimklReply> simklHttp(
  String method,
  Uri url, {
  String? bearer,
  String? body,
  Map<String, String>? form,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.openUrl(method, url);
    request.headers.set(HttpHeaders.userAgentHeader, _agent);
    if (bearer != null) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearer');
    }
    if (form != null) {
      request.headers.contentType =
          ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
      request.write(Uri(queryParameters: form).query);
    } else if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(body));
    }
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

class SimklException implements Exception {
  const SimklException(this.reason, {this.terminal = false});

  final String reason;

  /// During sign-in: the code is dead and waiting longer cannot help.
  final bool terminal;

  @override
  String toString() => 'SimklException: $reason';
}

/// The code a person types at Simkl to let this app in.
typedef SimklCode = ({
  String userCode,
  String deviceCode,
  Uri page,
  Duration interval,
  Duration expiresIn,
});

/// Waits for the person to enter a sign-in code, asking [check] every
/// [interval]. True once signed in; false when the code ran out or
/// [cancelled] says to stop.
///
/// A failed check does not end the wait. The phone drops connections while
/// the person is in the browser entering the code, and the next check after
/// they come back succeeds. Only a [SimklException] marked terminal ends it.
Future<bool> waitForSignIn({
  required Future<bool> Function() check,
  required Duration interval,
  required Duration expiresIn,
  bool Function()? cancelled,
  DateTime Function() now = DateTime.now,
  Future<void> Function(Duration) wait = _sleep,
}) async {
  final deadline = now().add(expiresIn);
  var pause = interval;
  while (now().isBefore(deadline)) {
    await wait(pause);
    if (cancelled?.call() ?? false) return false;
    try {
      if (await check()) return true;
    } on SimklException catch (error) {
      if (error.terminal) rethrow;
      // Asked to slow down: the services want five seconds more each time.
      if (error.reason == 'slow_down') pause += const Duration(seconds: 5);
    } on Object {
      // No connection just now; try again after the pause.
    }
  }
  return false;
}

Future<void> _sleep(Duration time) => Future<void>.delayed(time);

/// One watched mark that Simkl has not been told about yet.
typedef SimklChange = ({String key, bool watched, int at});

/// Turns watch keys (`movie:603`, `tv:1396:s1e2`) into a history body.
/// Keys that are not a matched title are left out.
Map<String, Object?> simklHistoryBody(Iterable<SimklChange> changes) {
  final movies = <Map<String, Object?>>[];
  final shows = <String, Map<int, List<Map<String, Object?>>>>{};
  final episode = RegExp(r'^tv:(\d+):s(\d+)e(\d+)$');
  final movie = RegExp(r'^movie:(\d+)$');
  for (final change in changes) {
    final when = DateTime.fromMillisecondsSinceEpoch(change.at, isUtc: true)
        .toIso8601String();
    final film = movie.firstMatch(change.key);
    final part = episode.firstMatch(change.key);
    if (film != null) {
      movies.add({
        'ids': {'tmdb': film.group(1)},
        if (change.watched) 'watched_at': when,
      });
    } else if (part != null) {
      shows
          .putIfAbsent(part.group(1)!, () => {})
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
            // The numbers are TMDB's, which is where titles are matched.
            'use_tmdb_seasons': true,
            'seasons': [
              for (final season in show.value.entries)
                {'number': season.key, 'episodes': season.value},
            ],
          },
      ],
  };
}

/// Reads `/sync/all-items` into watch keys and when each was watched.
/// Entries without a TMDB id cannot be matched and are skipped.
Map<String, int> parseSimklWatched(String body) {
  final json = jsonDecode(body);
  final found = <String, int>{};
  if (json is! Map) return found;
  int at(Object? stamp) =>
      DateTime.tryParse(stamp is String ? stamp : '')?.millisecondsSinceEpoch ??
      DateTime.now().millisecondsSinceEpoch;
  String? tmdb(Object? entry) {
    final ids = entry is Map ? entry['ids'] : null;
    final id = ids is Map ? ids['tmdb'] : null;
    return id == null || '$id'.isEmpty ? null : '$id';
  }

  for (final entry in json['movies'] as List? ?? const []) {
    if (entry is! Map || entry['status'] != 'completed') continue;
    final id = tmdb(entry['movie']);
    if (id != null) found['movie:$id'] = at(entry['last_watched_at']);
  }
  for (final entry in [
    ...json['shows'] as List? ?? const [],
    ...json['anime'] as List? ?? const [],
  ]) {
    if (entry is! Map) continue;
    final id = tmdb(entry['show']);
    if (id == null) continue;
    for (final season in entry['seasons'] as List? ?? const []) {
      if (season is! Map) continue;
      for (final episode in season['episodes'] as List? ?? const []) {
        if (episode is! Map) continue;
        // Prefer TMDB's numbers where Simkl gives them.
        final mapped = episode['tmdb'];
        final s = mapped is Map ? mapped['season'] : season['number'];
        final e = mapped is Map ? mapped['episode'] : episode['number'];
        if (s is! int || e is! int) continue;
        found['tv:$id:s${s}e$e'] =
            at(episode['watched_at'] ?? entry['last_watched_at']);
      }
    }
  }
  return found;
}

/// An account elsewhere that keeps a watched list.
abstract class WatchSync {
  Future<void> load();
  bool get connected;

  /// Marks not sent yet.
  int get waiting;

  /// Notes a mark to send. The newest mark for a key replaces older ones.
  Future<void> queue(String key, {required bool watched});

  /// Sends what is waiting. Marks stay queued when the service is down.
  Future<void> push();

  /// What the account has as watched. Empty when nothing changed there
  /// since the last read. Removals there are not reported.
  Future<Map<String, int>> pull();
}

const _settingKey = 'media.simkl';

/// The Simkl account, its sign-in, and the marks waiting to be sent.
class SimklSync implements WatchSync {
  SimklSync(
      {required OrbitDatabase db, SimklSend? send, DateTime Function()? now})
      : _db = db,
        _send = send ?? simklHttp,
        _now = now ?? DateTime.now;

  final OrbitDatabase _db;
  final SimklSend _send;
  final DateTime Function() _now;

  String _clientId = '';
  String? _access;
  String? _refresh;
  int _expiresAt = 0;

  /// Simkl's last-activity stamp at the last full read.
  String? _activity;
  final List<SimklChange> _pending = [];
  Future<void>? _loading;

  bool get hasClientId => _clientId.isNotEmpty;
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

  Uri _url(String path, [Map<String, String> query = const {}]) =>
      Uri.https('api.simkl.com', path, {
        'client_id': _clientId,
        'app-name': 'orbit-media',
        'app-version': '1.0',
        ...query,
      });

  /// Asks Simkl for a code. A new client ID signs the old account out.
  Future<SimklCode> start(String clientId) async {
    await load();
    final id = clientId.trim();
    if (id != _clientId) {
      _clientId = id;
      _access = _refresh = _activity = null;
      await _save();
    }
    final reply = await _send(
      'POST',
      _url('/oauth2/device'),
      form: {'client_id': _clientId, 'scope': 'media:read media:write'},
    );
    final json = _json(reply);
    if (reply.status != 200 || json['device_code'] is! String) {
      throw SimklException('${json['error'] ?? reply.status}');
    }
    return (
      userCode: json['user_code'] as String,
      deviceCode: json['device_code'] as String,
      page: Uri.parse(
        (json['verification_uri_complete'] ?? json['verification_uri'])
            as String,
      ),
      interval: Duration(seconds: (json['interval'] as num?)?.toInt() ?? 5),
      expiresIn:
          Duration(seconds: (json['expires_in'] as num?)?.toInt() ?? 900),
    );
  }

  /// Checks once whether the code was entered. True when signed in; false
  /// while waiting. Simkl gives no sign of a refusal, so callers time out.
  /// Use with [waitForSignIn].
  Future<bool> check(SimklCode code) async {
    final reply = await _send(
      'POST',
      _url('/oauth2/token'),
      form: {
        'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
        'client_id': _clientId,
        'device_code': code.deviceCode,
      },
    );
    final json = _json(reply);
    if (reply.status == 200 && json['access_token'] is String) {
      await _keep(json);
      return true;
    }
    final error = json['error'];
    if (error == 'authorization_pending') return false;
    throw SimklException(
      '${error ?? reply.status}',
      terminal: const {'expired_token', 'invalid_client', 'invalid_grant'}
          .contains(error),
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
    _refresh = json['refresh_token'] as String? ?? _refresh;
    _expiresAt = _now().millisecondsSinceEpoch +
        ((json['expires_in'] as num?)?.toInt() ?? 604800) * 1000;
    await _save();
  }

  /// A token that works, renewed when it is about to run out.
  Future<String> _token({bool renew = false}) async {
    final fresh = _expiresAt - _now().millisecondsSinceEpoch > 60 * 60 * 1000;
    if (_access != null && fresh && !renew) return _access!;
    final refresh = _refresh;
    if (refresh == null) throw const SimklException('signed_out');
    final reply = await _send(
      'POST',
      _url('/oauth2/token'),
      form: {
        'grant_type': 'refresh_token',
        'client_id': _clientId,
        'refresh_token': refresh,
      },
    );
    final json = _json(reply);
    if (reply.status == 200 && json['access_token'] is String) {
      await _keep(json);
      return _access!;
    }
    if (reply.status == 400 || reply.status == 401) {
      // The grant is gone; marks stay queued for the next sign-in.
      _access = _refresh = null;
      await _save();
    }
    throw SimklException('${json['error'] ?? reply.status}');
  }

  Future<SimklReply> _call(String method, Uri url, {Object? body}) async {
    final text = body == null ? null : jsonEncode(body);
    var reply = await _send(method, url, bearer: await _token(), body: text);
    if (reply.status == 401) {
      reply = await _send(
        method,
        url,
        bearer: await _token(renew: true),
        body: text,
      );
    }
    if (reply.status < 200 || reply.status >= 300) {
      throw SimklException('${_json(reply)['error'] ?? reply.status}');
    }
    return reply;
  }

  /// Notes a mark for Simkl. The newest mark for a key replaces older ones.
  @override
  Future<void> queue(String key, {required bool watched}) async {
    await load();
    if (!connected) return;
    _pending
      ..removeWhere((p) => p.key == key)
      ..add((key: key, watched: watched, at: _now().millisecondsSinceEpoch));
    await _save();
  }

  /// Sends what is waiting. Marks stay queued when Simkl cannot be reached.
  @override
  Future<void> push() async {
    await load();
    if (!connected || _pending.isEmpty) return;
    final batch = [..._pending];
    for (final watched in [true, false]) {
      final body = simklHistoryBody(batch.where((p) => p.watched == watched));
      if (body.isEmpty) continue;
      await _call(
        'POST',
        _url(watched ? '/sync/history' : '/sync/history/remove'),
        body: body,
      );
    }
    _pending.removeWhere(batch.contains);
    await _save();
  }

  /// What Simkl has as watched and this app may not. Empty when nothing
  /// changed there since the last read. Removals at Simkl are not reported.
  @override
  Future<Map<String, int>> pull() async {
    await load();
    if (!connected) return const {};
    final activity = _json(await _call('GET', _url('/sync/activities')));
    final latest = activity['all'] as String?;
    if (latest != null && latest == _activity) return const {};
    final found = <String, int>{};
    // One kind at a time keeps each answer under Simkl's size limit.
    for (final kind in ['movies', 'shows', 'anime']) {
      final reply = await _call(
        'GET',
        _url('/sync/all-items/$kind', {
          'extended': 'full_seasons_tmdb,ids_only',
          'episode_watched_at': 'yes',
          'include_all_episodes': 'yes',
          if (_activity != null) 'date_from': _activity!,
        }),
      );
      // Nothing in the list comes back as the word null.
      if (reply.body.trim().startsWith('{')) {
        found.addAll(parseSimklWatched(reply.body));
      }
    }
    _activity = latest;
    await _save();
    return found;
  }
}
