import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../db/database.dart';
import 'live_tv.dart';
import 'media_extras.dart';
import 'media_http.dart';

/// The kinds of home media server Orbit can browse.
enum ServerKind {
  jellyfin('Jellyfin'),
  emby('Emby'),
  plex('Plex');

  const ServerKind(this.label);
  final String label;
}

enum ServerProblem {
  /// The address is not a web address.
  address,

  /// The server refused the name, password or token.
  signIn,
  offline,
}

class ServerException implements Exception {
  const ServerException(this.problem);
  final ServerProblem problem;
}

/// One server the user signed in to.
class MediaServer {
  const MediaServer({
    required this.id,
    required this.kind,
    required this.name,
    required this.url,
    required this.token,
    this.userId = '',
  });

  final String id;
  final ServerKind kind;
  final String name;

  /// The server's address, without a slash at the end.
  final String url;
  final String token;

  /// The signed-in user, on Jellyfin and Emby.
  final String userId;

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind.name,
        'name': name,
        'url': url,
        'token': token,
        'userId': userId,
      };

  static MediaServer? fromJson(Object? json) {
    if (json is! Map) return null;
    final kind = ServerKind.values.asNameMap()[json['kind']];
    final id = json['id'], url = json['url'], token = json['token'];
    if (kind == null || id is! String || url is! String || token is! String) {
      return null;
    }
    return MediaServer(
      id: id,
      kind: kind,
      name: '${json['name'] ?? kind.label}',
      url: url,
      token: token,
      userId: '${json['userId'] ?? ''}',
    );
  }
}

typedef ServerLibrary = ({String id, String name});

enum ServerItemKind { movie, show, episode }

/// A movie, a show, or one episode, as a server lists it.
class ServerItem {
  const ServerItem({
    required this.id,
    required this.kind,
    required this.name,
    this.year,
    this.season,
    this.episode,
    this.image,
    this.part,
  });

  final String id;
  final ServerItemKind kind;
  final String name;
  final int? year;
  final int? season;
  final int? episode;

  /// The poster's address.
  final String? image;

  /// On Plex, the path of the file to play.
  final String? part;
}

String _clean(String address) {
  var text = address.trim();
  while (text.endsWith('/')) {
    text = text.substring(0, text.length - 1);
  }
  final uri = Uri.tryParse(text);
  if (uri == null ||
      !(uri.isScheme('http') || uri.isScheme('https')) ||
      uri.host.isEmpty) {
    throw const ServerException(ServerProblem.address);
  }
  return text;
}

int? _int(Object? value) => value is int ? value : null;

/// The user's media servers. Addresses and tokens are kept in the encrypted
/// settings table and are sent to that server only.
class MediaServers extends ChangeNotifier {
  MediaServers({required OrbitDatabase db, HttpCall? http, Random? random})
      : _db = db,
        _http = http ?? httpCall,
        _random = random ?? Random.secure();

  static const _settingKey = 'media.servers';
  static const pageSize = 200;

  final OrbitDatabase _db;
  final HttpCall _http;
  final Random _random;
  final List<MediaServer> _servers = [];
  String _device = '';
  Future<void>? _loading;

  List<MediaServer> get servers => List.unmodifiable(_servers);

  String _newId() => List.generate(
        16,
        (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();

  Future<void> load() => _loading ??= () async {
        try {
          final saved = await _db.getSetting(_settingKey);
          final json = saved == null ? null : jsonDecode(saved);
          if (json is Map) {
            _device = '${json['device'] ?? ''}';
            for (final raw in json['servers'] as List? ?? const []) {
              final server = MediaServer.fromJson(raw);
              if (server != null) _servers.add(server);
            }
          }
        } on Object {
          // As if there were none.
        }
        if (_device.isEmpty) _device = _newId();
        notifyListeners();
      }();

  Future<void> _save() async {
    notifyListeners();
    await _db.setSetting(
      _settingKey,
      jsonEncode({
        'device': _device,
        'servers': [for (final server in _servers) server.toJson()],
      }),
    );
  }

  Map<String, String> _headers(ServerKind kind, String token) {
    if (kind == ServerKind.plex) {
      return {
        'Accept': 'application/json',
        'X-Plex-Token': token,
        'X-Plex-Client-Identifier': _device,
        'X-Plex-Product': 'Orbit Media',
      };
    }
    final identity = 'MediaBrowser Client="Orbit Media", Device="Android", '
        'DeviceId="$_device", Version="1"'
        '${token.isEmpty ? '' : ', Token="$token"'}';
    return {
      'Accept': 'application/json',
      // Jellyfin reads the first, Emby the second.
      if (kind == ServerKind.jellyfin) 'Authorization': identity,
      if (kind == ServerKind.emby) 'X-Emby-Authorization': identity,
    };
  }

  Future<Map<Object?, Object?>> _ask(
    ServerKind kind,
    String token,
    Uri url, {
    Object? post,
  }) async {
    final HttpAnswer answer;
    try {
      answer = await _http(
        url,
        method: post == null ? 'GET' : 'POST',
        headers: {
          ..._headers(kind, token),
          if (post != null) 'Content-Type': 'application/json',
        },
        body: post == null ? null : jsonEncode(post),
      );
    } on MediaHttpException {
      throw const ServerException(ServerProblem.offline);
    }
    if (answer.status == 401 || answer.status == 403) {
      throw const ServerException(ServerProblem.signIn);
    }
    if (answer.status != 200) {
      throw const ServerException(ServerProblem.offline);
    }
    try {
      final json = jsonDecode(answer.body);
      if (json is Map) return json;
    } on FormatException {
      // Not one of these servers.
    }
    throw const ServerException(ServerProblem.offline);
  }

  Future<Map<Object?, Object?>> _get(
    MediaServer server,
    String path, [
    Map<String, String> query = const {},
  ]) =>
      _ask(
        server.kind,
        server.token,
        Uri.parse('${server.url}$path').replace(
          queryParameters: query.isEmpty ? null : query,
        ),
      );

  /// Signs in to a Jellyfin or Emby server with a name and password. The
  /// password is not kept; the server's token is.
  Future<MediaServer> signIn(
    ServerKind kind,
    String address,
    String user,
    String password,
  ) async {
    assert(kind != ServerKind.plex);
    await load();
    final url = _clean(address);
    final answer = await _ask(
      kind,
      '',
      Uri.parse('$url/Users/AuthenticateByName'),
      post: {'Username': user.trim(), 'Pw': password},
    );
    final token = answer['AccessToken'];
    final account = answer['User'];
    final userId = account is Map ? account['Id'] : null;
    if (token is! String || userId is! String) {
      throw const ServerException(ServerProblem.signIn);
    }
    var name = Uri.parse(url).host;
    try {
      final info = await _ask(kind, token, Uri.parse('$url/System/Info'));
      if (info['ServerName'] is String) name = info['ServerName'] as String;
    } on ServerException {
      // The address is name enough.
    }
    return _add(
      MediaServer(
        id: _newId(),
        kind: kind,
        name: name,
        url: url,
        token: token,
        userId: userId,
      ),
    );
  }

  /// Adds a Plex server by its address and an X-Plex-Token.
  Future<MediaServer> addPlex(String address, String token) async {
    await load();
    final url = _clean(address);
    final trimmed = token.trim();
    if (trimmed.isEmpty) throw const ServerException(ServerProblem.signIn);
    final root = await _ask(ServerKind.plex, trimmed, Uri.parse('$url/'));
    final container = root['MediaContainer'];
    final name = container is Map ? container['friendlyName'] : null;
    return _add(
      MediaServer(
        id: _newId(),
        kind: ServerKind.plex,
        name: name is String ? name : Uri.parse(url).host,
        url: url,
        token: trimmed,
      ),
    );
  }

  Future<MediaServer> _add(MediaServer server) async {
    _servers
      ..removeWhere((s) => s.kind == server.kind && s.url == server.url)
      ..add(server);
    await _save();
    return server;
  }

  Future<void> remove(String id) async {
    _servers.removeWhere((s) => s.id == id);
    await _save();
  }

  static List<Map<Object?, Object?>> _plexList(
    Map<Object?, Object?> json,
    String field,
  ) {
    final container = json['MediaContainer'];
    return [
      for (final raw
          in (container is Map ? container[field] : null) as List? ?? const [])
        if (raw is Map) raw,
    ];
  }

  /// The movie and show libraries of [server].
  Future<List<ServerLibrary>> libraries(MediaServer server) async {
    if (server.kind == ServerKind.plex) {
      return [
        for (final raw in _plexList(
          await _get(server, '/library/sections'),
          'Directory',
        ))
          if (raw['type'] == 'movie' || raw['type'] == 'show')
            (id: '${raw['key']}', name: '${raw['title'] ?? ''}'),
      ];
    }
    final json = await _get(server, '/Users/${server.userId}/Views');
    return [
      for (final raw in json['Items'] as List? ?? const [])
        if (raw is Map &&
            const {'movies', 'tvshows', 'mixed', null}
                .contains(raw['CollectionType']))
          (id: '${raw['Id']}', name: '${raw['Name'] ?? ''}'),
    ];
  }

  ServerItem? _plexItem(MediaServer server, Map<Object?, Object?> raw) {
    final kind = switch (raw['type']) {
      'movie' => ServerItemKind.movie,
      'show' => ServerItemKind.show,
      'episode' => ServerItemKind.episode,
      _ => null,
    };
    final id = raw['ratingKey'];
    if (kind == null || id == null) return null;
    String? part;
    final media = raw['Media'];
    if (media is List && media.isNotEmpty && media.first is Map) {
      final parts = (media.first as Map)['Part'];
      if (parts is List && parts.isNotEmpty && parts.first is Map) {
        final key = (parts.first as Map)['key'];
        if (key is String && key.startsWith('/')) part = key;
      }
    }
    final thumb = raw['thumb'];
    return ServerItem(
      id: '$id',
      kind: kind,
      name: '${raw['title'] ?? ''}',
      year: _int(raw['year']),
      season: _int(raw['parentIndex']),
      episode: _int(raw['index']),
      image: thumb is String && thumb.startsWith('/')
          ? '${server.url}$thumb?X-Plex-Token=${server.token}'
          : null,
      part: part,
    );
  }

  ServerItem? _embyItem(MediaServer server, Object? raw) {
    if (raw is! Map) return null;
    final kind = switch (raw['Type']) {
      'Movie' => ServerItemKind.movie,
      'Series' => ServerItemKind.show,
      'Episode' => ServerItemKind.episode,
      _ => null,
    };
    final id = raw['Id'];
    if (kind == null || id is! String) return null;
    final tags = raw['ImageTags'];
    return ServerItem(
      id: id,
      kind: kind,
      name: '${raw['Name'] ?? ''}',
      year: _int(raw['ProductionYear']),
      season: _int(raw['ParentIndexNumber']),
      episode: _int(raw['IndexNumber']),
      image: tags is Map && tags['Primary'] != null
          ? '${server.url}/Items/$id/Images/Primary?maxWidth=320'
          : null,
    );
  }

  /// The movies and shows of one library, by name; [search] narrows them.
  /// [start] is how many to pass over, for the next page of [pageSize].
  Future<List<ServerItem>> items(
    MediaServer server,
    String library, {
    String search = '',
    int start = 0,
  }) async {
    final query = search.trim();
    if (server.kind == ServerKind.plex) {
      final json = await _get(server, '/library/sections/$library/all', {
        'X-Plex-Container-Start': '$start',
        'X-Plex-Container-Size': '$pageSize',
        if (query.isNotEmpty) 'title': query,
      });
      return [
        for (final raw in _plexList(json, 'Metadata'))
          if (_plexItem(server, raw) case final item?) item,
      ];
    }
    final json = await _get(server, '/Users/${server.userId}/Items', {
      'ParentId': library,
      'Recursive': 'true',
      'IncludeItemTypes': 'Movie,Series',
      'SortBy': 'SortName',
      'StartIndex': '$start',
      'Limit': '$pageSize',
      if (query.isNotEmpty) 'SearchTerm': query,
    });
    return [
      for (final raw in json['Items'] as List? ?? const [])
        if (_embyItem(server, raw) case final item?) item,
    ];
  }

  /// Every episode of [show], in order.
  Future<List<ServerItem>> episodes(MediaServer server, ServerItem show) async {
    final List<ServerItem> found;
    if (server.kind == ServerKind.plex) {
      found = [
        for (final raw in _plexList(
          await _get(server, '/library/metadata/${show.id}/allLeaves'),
          'Metadata',
        ))
          if (_plexItem(server, raw) case final item?) item,
      ];
    } else {
      final json = await _get(
        server,
        '/Shows/${show.id}/Episodes',
        {'UserId': server.userId},
      );
      found = [
        for (final raw in json['Items'] as List? ?? const [])
          if (_embyItem(server, raw) case final item?) item,
      ];
    }
    return found.where((e) => e.kind == ServerItemKind.episode).toList();
  }

  /// The file behind a movie or an episode, as it is on the server.
  LiveStream? stream(MediaServer server, ServerItem item) {
    if (item.kind == ServerItemKind.show) return null;
    if (server.kind == ServerKind.plex) {
      final part = item.part;
      if (part == null) return null;
      return LiveStream(
        url: '${server.url}$part?X-Plex-Token=${server.token}',
        name: item.name,
      );
    }
    return LiveStream(
      url: '${server.url}/Videos/${item.id}/stream'
          '?static=true&api_key=${server.token}',
      name: item.name,
    );
  }
}
