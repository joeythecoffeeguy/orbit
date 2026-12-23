/// Keeps watched marks in step with an MDBList account and reads its ratings.
library;

import 'dart:async';
import 'dart:convert';

import '../db/database.dart';
import 'media_models.dart';
import 'simkl.dart';
import 'trakt.dart';

/// One outside rating of a title, ready to show: `IMDb`, `8.7`.
typedef MdbRating = ({String source, String value});

const _sources = {
  'imdb': 'IMDb',
  'tomatoes': 'Rotten Tomatoes',
  'popcorn': 'RT audience',
  'tomatoesaudience': 'RT audience',
  'metacritic': 'Metacritic',
  'letterboxd': 'Letterboxd',
  'trakt': 'Trakt',
};

/// Reads the ratings of a title. Sources without a value are left out, and
/// so is TMDB, which the page already shows.
List<MdbRating> parseMdbRatings(String body) {
  final json = jsonDecode(body);
  final found = <MdbRating>[];
  for (final entry
      in (json is Map ? json['ratings'] : null) as List? ?? const []) {
    if (entry is! Map) continue;
    final source = _sources[entry['source']];
    final value = entry['value'];
    if (source == null || value is! num || value <= 0) continue;
    if (found.any((r) => r.source == source)) continue;
    final percent = source.startsWith('R');
    final text = value == value.roundToDouble()
        ? '${value.round()}'
        : value.toStringAsFixed(1);
    found.add((source: source, value: percent ? '$text%' : text));
  }
  return found;
}

/// Reads one page of `/sync/watched?extended=ids_only` into watch keys and
/// when each was watched.
Map<String, int> parseMdbWatched(Map<String, dynamic> json) {
  final found = <String, int>{};
  int at(Object? stamp) =>
      DateTime.tryParse(stamp is String ? stamp : '')?.millisecondsSinceEpoch ??
      DateTime.now().millisecondsSinceEpoch;
  for (final movie in json['movies'] as List? ?? const []) {
    if (movie is! Map || movie['tmdb'] is! int) continue;
    found['movie:${movie['tmdb']}'] = at(movie['last_watched_at']);
  }
  for (final episode in json['episodes'] as List? ?? const []) {
    if (episode is! Map) continue;
    final show = episode['show'];
    final s = episode['season'];
    final e = episode['episode'];
    if (show is! int || s is! int || e is! int) continue;
    found['tv:$show:s${s}e$e'] = at(episode['last_watched_at']);
  }
  return found;
}

const _settingKey = 'media.mdblist';

/// The MDBList account, by its API key, and the marks waiting to be sent.
class MdbListSync implements WatchSync {
  MdbListSync({
    required OrbitDatabase db,
    TraktSend? send,
    DateTime Function()? now,
  })  : _db = db,
        _send = send ?? traktHttp,
        _now = now ?? DateTime.now;

  final OrbitDatabase _db;
  final TraktSend _send;
  final DateTime Function() _now;

  String _key = '';

  /// MDBList's watched stamps at the last read.
  String? _activity;
  final List<SimklChange> _pending = [];
  final Map<String, Future<List<MdbRating>>> _ratings = {};
  Future<void>? _loading;

  @override
  bool get connected => _key.isNotEmpty;
  @override
  int get waiting => _pending.length;

  @override
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final raw = await _db.getSetting(_settingKey);
    if (raw == null) return;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    _key = json['key'] as String? ?? '';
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
          'key': _key,
          'activity': _activity,
          'pending': [
            for (final p in _pending)
              {'key': p.key, 'watched': p.watched, 'at': p.at},
          ],
        }),
      );

  Future<Map<String, dynamic>> _call(
    String method,
    String path, {
    Map<String, String> query = const {},
    Object? body,
    String? key,
  }) async {
    final reply = await _send(
      method,
      Uri.https('api.mdblist.com', path, {'apikey': key ?? _key, ...query}),
      headers: const {},
      body: body == null ? null : jsonEncode(body),
    );
    if (reply.status < 200 || reply.status >= 300) {
      throw SimklException('${reply.status}');
    }
    final json = jsonDecode(reply.body);
    return json is Map<String, dynamic> ? json : const {};
  }

  /// Checks [key] with MDBList and keeps it. Gives the account's name.
  Future<String> connect(String key) async {
    await load();
    final trimmed = key.trim();
    final user = await _call('GET', '/user', key: trimmed);
    _key = trimmed;
    _activity = null;
    _ratings.clear();
    await _save();
    return user['username'] as String? ?? '';
  }

  Future<void> signOut() async {
    _key = '';
    _activity = null;
    _pending.clear();
    _ratings.clear();
    await _save();
  }

  /// Ratings from other sites for one title. Empty when signed out or when
  /// MDBList cannot be reached. Asked once per title while the app is open.
  Future<List<MdbRating>> ratings(MediaKind kind, int tmdbId) async {
    await load();
    if (!connected) return const [];
    final type = kind == MediaKind.movie ? 'movie' : 'show';
    return _ratings['$type:$tmdbId'] ??= () async {
      try {
        final reply = await _send(
          'GET',
          Uri.https(
              'api.mdblist.com', '/tmdb/$type/$tmdbId/', {'apikey': _key}),
          headers: const {},
        );
        if (reply.status != 200) throw SimklException('${reply.status}');
        return parseMdbRatings(reply.body);
      } on Object {
        unawaited(Future(() => _ratings.remove('$type:$tmdbId')));
        return const <MdbRating>[];
      }
    }();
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
    for (final watched in [true, false]) {
      // MDBList takes the same body as Trakt: TMDB ids and TMDB numbering.
      final body = traktHistoryBody(batch.where((p) => p.watched == watched));
      if (body.isEmpty) continue;
      await _call(
        'POST',
        watched ? '/sync/watched' : '/sync/watched/remove',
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
    final activity = await _call('GET', '/sync/last_activities');
    final latest =
        '${activity['watched_at']} ${activity['episode_watched_at']}';
    if (latest == _activity) return const {};
    final found = <String, int>{};
    String? cursor;
    // Fifty pages of a thousand is far past any real watched list.
    for (var page = 0; page < 50; page++) {
      final json = await _call(
        'GET',
        '/sync/watched',
        query: {
          'extended': 'ids_only',
          'limit': '1000',
          if (cursor != null) 'cursor': cursor,
        },
      );
      found.addAll(parseMdbWatched(json));
      final pagination = json['pagination'];
      cursor = pagination is Map ? pagination['next_cursor'] as String? : null;
      if (cursor == null || cursor.isEmpty) break;
    }
    _activity = latest;
    await _save();
    return found;
  }
}
