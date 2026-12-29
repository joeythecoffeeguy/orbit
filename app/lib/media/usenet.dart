import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../db/database.dart';
import '../vault/vault_service.dart';
import 'media_http.dart';
import 'range_server.dart';
import 'usenet_engine.dart';

export 'usenet_engine.dart'
    show NntpAccount, UsenetException, UsenetProblem, UsenetRelease;

/// The user's own Usenet provider and indexer. Both are kept in the
/// encrypted settings table; the password goes to the provider only and
/// the key to the indexer only.
class Usenet extends ChangeNotifier {
  Usenet({required OrbitDatabase db, HttpCall? http})
      : _db = db,
        _http = http ?? httpCall;

  static const _settingKey = 'media.usenet';

  final OrbitDatabase _db;
  final HttpCall _http;
  Future<void>? _loading;
  NntpAccount? _account;
  String _indexer = '';
  String _indexerKey = '';

  /// The provider, without its password.
  NntpAccount? get account => _account;
  String get indexer => _indexer;

  /// Whether releases can be both found and played.
  bool get ready => _account != null && _indexer.isNotEmpty;

  Future<void> load() => _loading ??= () async {
        try {
          final saved = await _db.getSetting(_settingKey);
          final json = saved == null ? null : jsonDecode(saved);
          if (json is Map) {
            final host = json['host'];
            if (host is String && host.isNotEmpty) {
              _account = NntpAccount(
                host: host,
                port: json['port'] is int ? json['port'] as int : 563,
                tls: json['tls'] != false,
                user: json['user'] is String ? json['user'] as String : '',
                password: json['pass'] is String ? json['pass'] as String : '',
                connections: json['lines'] is int ? json['lines'] as int : 8,
              );
            }
            _indexer =
                json['indexer'] is String ? json['indexer'] as String : '';
            _indexerKey = json['key'] is String ? json['key'] as String : '';
          }
        } on Object {
          // As if nothing was set up.
        }
        notifyListeners();
      }();

  Future<void> _save() async {
    final account = _account;
    await _db.setSetting(
      _settingKey,
      jsonEncode({
        if (account != null) ...{
          'host': account.host,
          'port': account.port,
          'tls': account.tls,
          'user': account.user,
          'pass': account.password,
          'lines': account.connections,
        },
        'indexer': _indexer,
        'key': _indexerKey,
      }),
    );
    notifyListeners();
  }

  /// Signs in to the provider once and keeps the account if it works.
  Future<void> connect(NntpAccount account) async {
    await load();
    final connection = await NntpConnection.open(account);
    connection.close();
    _account = account;
    await _save();
  }

  Future<void> disconnect() async {
    await load();
    _account = null;
    await _save();
  }

  static Uri? _api(String address) {
    var text = address.trim();
    if (text.isEmpty) return null;
    if (!text.contains('://')) text = 'https://$text';
    final url = Uri.tryParse(text);
    if (url == null || url.host.isEmpty || !url.scheme.startsWith('http')) {
      return null;
    }
    final path = url.path.replaceAll(RegExp(r'/+$'), '');
    return url.replace(path: path.endsWith('/api') ? path : '$path/api');
  }

  Future<List<UsenetRelease>> _ask(
    String address,
    String key,
    Map<String, String> query,
  ) async {
    final api = _api(address);
    if (api == null) throw const UsenetException(UsenetProblem.offline);
    final HttpAnswer answer;
    try {
      answer = await _http(
        api.replace(queryParameters: {...query, 'apikey': key, 'limit': '40'}),
      );
    } on Object {
      throw const UsenetException(UsenetProblem.offline);
    }
    if (answer.status == 401 || answer.status == 403) {
      throw const UsenetException(UsenetProblem.account);
    }
    if (answer.status != 200) {
      throw const UsenetException(UsenetProblem.offline);
    }
    return parseNewznab(answer.body);
  }

  /// Asks the indexer something small and keeps it if it answers.
  Future<void> setIndexer(String address, String key) async {
    await load();
    await _ask(address, key.trim(), {'t': 'search', 'q': 'test'});
    _indexer = _api(address)!.toString();
    _indexerKey = key.trim();
    await _save();
  }

  Future<void> removeIndexer() async {
    await load();
    _indexer = '';
    _indexerKey = '';
    await _save();
  }

  /// What the indexer lists for a movie or an episode.
  Future<List<UsenetRelease>> find(
    String imdbId, {
    required String title,
    int? season,
    int? episode,
  }) async {
    await load();
    if (!ready) return const [];
    final id = imdbId.replaceFirst('tt', '');
    if (season == null) {
      return _ask(_indexer, _indexerKey, {'t': 'movie', 'imdbid': id});
    }
    final byId = await _ask(_indexer, _indexerKey, {
      't': 'tvsearch',
      'imdbid': id,
      'season': '$season',
      'ep': '$episode',
    });
    if (byId.isNotEmpty) return byId;
    String two(int n) => n.toString().padLeft(2, '0');
    return _ask(_indexer, _indexerKey, {
      't': 'tvsearch',
      'q': '$title S${two(season)}E${two(episode ?? 0)}',
    });
  }

  /// Fetches the NZB of [release] and gives the player an address for the
  /// video in it.
  Future<MediaStreamHandle> open(UsenetRelease release) async {
    await load();
    final account = _account;
    if (account == null) throw const UsenetException(UsenetProblem.account);
    final HttpAnswer answer;
    try {
      answer = await _http(Uri.parse(release.nzbUrl));
    } on Object {
      throw const UsenetException(UsenetProblem.offline);
    }
    if (answer.status != 200) {
      throw const UsenetException(UsenetProblem.offline);
    }
    final nzb = parseNzb(answer.body);
    if (nzb.locked) throw const UsenetException(UsenetProblem.packed);
    final pool = NntpPool(account);
    try {
      return await serveRange(await openRelease(pool, nzb.files));
    } on UsenetException {
      pool.close();
      rethrow;
    } on Object {
      pool.close();
      throw const UsenetException(UsenetProblem.offline);
    }
  }
}
