import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:xml/xml.dart';

import '../db/database.dart';
import '../music/audio_tags.dart';
import '../music/music_models.dart';
import '../vault/vault_service.dart';
import 'channel_source.dart';
import 'media_models.dart';
import 'range_server.dart';

/// The kinds of storage a person can connect.
enum StorageKind { smb, webdav, synology, dropbox, onedrive, gdrive }

enum StorageProblem { offline, denied, notFound, needsKey, expired, noBrowser }

class StorageException implements Exception {
  const StorageException(this.problem);

  final StorageProblem problem;

  @override
  String toString() => 'StorageException(${problem.name})';
}

/// A file or folder in a storage. [ref] is whatever finds it again there:
/// a path, or the service's own id.
class StorageEntry {
  const StorageEntry({
    required this.ref,
    required this.name,
    required this.folder,
    this.size = 0,
    this.modified = 0,
  });

  final String ref;
  final String name;
  final bool folder;
  final int size;

  /// Seconds since 1970, or 0 when the storage does not say.
  final int modified;
}

/// One connected storage. [config] holds its address and sign-in; it is
/// kept only in the encrypted settings table.
class StorageAccount {
  const StorageAccount({
    required this.id,
    required this.kind,
    required this.name,
    required this.config,
  });

  final int id;
  final StorageKind kind;
  final String name;
  final Map<String, String> config;
}

/// A folder of a storage that feeds the library, as a channel does.
class StorageFolder {
  const StorageFolder({
    required this.chatId,
    required this.account,
    required this.ref,
    required this.name,
  });

  final int chatId;
  final int account;
  final String ref;
  final String name;
}

/// Storage folders take channel ids from here up, far from Telegram's.
const storageChatBase = 7000000000000000;

bool isStorageChat(int chatId) => chatId >= storageChatBase;

const storageVideoExtensions = [
  '.mkv',
  '.mp4',
  '.m4v',
  '.webm',
  '.mov',
  '.avi',
  '.ts',
  '.m2ts',
];

const storageAudioExtensions = [
  '.mp3',
  '.flac',
  '.m4a',
  '.aac',
  '.ogg',
  '.opus',
  '.wav',
];

/// The web addresses the cloud services answer at; replaced in tests.
class StorageEndpoints {
  const StorageEndpoints({
    this.googleAuth = 'https://accounts.google.com/o/oauth2/v2/auth',
    this.googleToken = 'https://oauth2.googleapis.com/token',
    this.googleApi = 'https://www.googleapis.com/drive/v3',
    this.microsoftLogin =
        'https://login.microsoftonline.com/common/oauth2/v2.0',
    this.graph = 'https://graph.microsoft.com/v1.0',
    this.dropboxAuth = 'https://www.dropbox.com/oauth2/authorize',
    this.dropboxApi = 'https://api.dropboxapi.com',
    this.dropboxContent = 'https://content.dropboxapi.com',
  });

  final String googleAuth;
  final String googleToken;
  final String googleApi;
  final String microsoftLogin;
  final String graph;
  final String dropboxAuth;
  final String dropboxApi;
  final String dropboxContent;
}

typedef _Answer = ({int status, String body});

HttpClient _client(bool insecure) {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  // A home NAS often signs its own certificate; only when the person
  // allowed it for that storage.
  if (insecure) client.badCertificateCallback = (_, __, ___) => true;
  return client;
}

Future<_Answer> _call(
  Uri url, {
  String method = 'GET',
  Map<String, String> headers = const {},
  String? body,
  bool insecure = false,
}) async {
  final client = _client(insecure);
  try {
    final request = await client.openUrl(method, url);
    headers.forEach(request.headers.set);
    if (body != null) request.add(utf8.encode(body));
    final response = await request.close().timeout(const Duration(seconds: 30));
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 30))) {
      bytes.add(chunk);
      if (bytes.length > 32 * 1024 * 1024) break;
    }
    return (
      status: response.statusCode,
      body: utf8.decode(bytes.takeBytes(), allowMalformed: true),
    );
  } on Object {
    throw const StorageException(StorageProblem.offline);
  } finally {
    client.close(force: true);
  }
}

Never _fail(int status) => throw StorageException(
      switch (status) {
        401 || 403 => StorageProblem.denied,
        404 || 409 => StorageProblem.notFound,
        _ => StorageProblem.offline,
      },
    );

/// The bytes of [url] from [start] up to, not including, [end].
Stream<List<int>> _range(
  Uri url,
  int start,
  int end, {
  String method = 'GET',
  Map<String, String> headers = const {},
  bool insecure = false,
}) async* {
  final client = _client(insecure);
  try {
    final HttpClientResponse response;
    try {
      final request = await client.openUrl(method, url);
      headers.forEach(request.headers.set);
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-${end - 1}');
      response = await request.close().timeout(const Duration(seconds: 30));
    } on Object {
      throw const StorageException(StorageProblem.offline);
    }
    if (response.statusCode >= 400) _fail(response.statusCode);
    // A server that ignores ranges sends the whole file: skip to the start.
    var skip = response.statusCode == HttpStatus.partialContent ? 0 : start;
    var left = end - start;
    await for (final chunk in response.timeout(const Duration(seconds: 60))) {
      var piece = chunk;
      if (skip > 0) {
        if (piece.length <= skip) {
          skip -= piece.length;
          continue;
        }
        piece = piece.sublist(skip);
        skip = 0;
      }
      if (piece.length >= left) {
        yield piece.sublist(0, left);
        return;
      }
      left -= piece.length;
      yield piece;
    }
  } finally {
    client.close(force: true);
  }
}

Map<String, dynamic> _json(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
  } on Object {
    // Not what the service promised.
  }
  return const {};
}

int _seconds(Object? iso) => iso is String
    ? (DateTime.tryParse(iso)?.millisecondsSinceEpoch ?? 0) ~/ 1000
    : 0;

String _form(Map<String, String> fields) => fields.entries
    .map(
      (e) => '${Uri.encodeQueryComponent(e.key)}='
          '${Uri.encodeQueryComponent(e.value)}',
    )
    .join('&');

/// Lists and reads one storage.
abstract class StorageBackend {
  /// What is in the folder [ref]; the top of the storage for ''.
  Future<List<StorageEntry>> list(String ref);

  /// The bytes of the file [ref] from [start] up to, not including, [end].
  Stream<List<int>> read(String ref, int start, int end);

  Future<void> close() async {}
}

String _basic(String user, String pass) =>
    'Basic ${base64Encode(utf8.encode('$user:$pass'))}';

/// WebDAV, which Alist, Nextcloud and most NAS boxes speak.
class WebDavBackend extends StorageBackend {
  WebDavBackend(this.config);

  final Map<String, String> config;

  bool get _insecure => config['insecure'] == '1';

  Uri get _base {
    final url = config['url'] ?? '';
    return Uri.parse(url.endsWith('/') ? url : '$url/');
  }

  Map<String, String> get _headers => {
        if ((config['user'] ?? '').isNotEmpty)
          HttpHeaders.authorizationHeader:
              _basic(config['user']!, config['pass'] ?? ''),
      };

  Uri _at(String ref) => ref.isEmpty ? _base : _base.resolve(ref);

  @override
  Future<List<StorageEntry>> list(String ref) async {
    final url = _at(ref);
    final answer = await _call(
      url,
      method: 'PROPFIND',
      insecure: _insecure,
      headers: {
        ..._headers,
        'Depth': '1',
        HttpHeaders.contentTypeHeader: 'application/xml',
      },
      body: '<?xml version="1.0"?><d:propfind xmlns:d="DAV:"><d:prop>'
          '<d:resourcetype/><d:getcontentlength/><d:getlastmodified/>'
          '</d:prop></d:propfind>',
    );
    if (answer.status >= 400) _fail(answer.status);
    final XmlDocument document;
    try {
      document = XmlDocument.parse(answer.body);
    } on Object {
      throw const StorageException(StorageProblem.notFound);
    }
    String trim(String path) =>
        path.endsWith('/') ? path.substring(0, path.length - 1) : path;
    final self = trim(url.path);
    final entries = <StorageEntry>[];
    for (final node in document.descendantElements) {
      if (node.name.local != 'response') continue;
      String? text(String name) => node.descendantElements
          .where((e) => e.name.local == name)
          .firstOrNull
          ?.innerText
          .trim();
      final href = text('href');
      if (href == null || href.isEmpty) continue;
      final path = Uri.tryParse(href)?.path ?? href;
      if (trim(path) == self) continue;
      final segments = trim(path).split('/');
      final String name;
      try {
        name = Uri.decodeComponent(segments.last);
      } on Object {
        continue;
      }
      if (name.isEmpty || name.startsWith('.')) continue;
      final folder =
          node.descendantElements.any((e) => e.name.local == 'collection');
      var modified = 0;
      try {
        final stamp = text('getlastmodified');
        if (stamp != null && stamp.isNotEmpty) {
          modified = HttpDate.parse(stamp).millisecondsSinceEpoch ~/ 1000;
        }
      } on Object {
        // Left at 0.
      }
      entries.add(
        StorageEntry(
          ref: folder ? '${trim(path)}/' : path,
          name: name,
          folder: folder,
          size: int.tryParse(text('getcontentlength') ?? '') ?? 0,
          modified: modified,
        ),
      );
    }
    return entries;
  }

  @override
  Stream<List<int>> read(String ref, int start, int end) =>
      _range(_at(ref), start, end, headers: _headers, insecure: _insecure);
}

/// A Synology NAS, through its own File Station.
class SynologyBackend extends StorageBackend {
  SynologyBackend(this.config);

  final Map<String, String> config;
  String? _sid;

  bool get _insecure => config['insecure'] == '1';

  Uri _api(String file, Map<String, String> query) {
    final url = config['url'] ?? '';
    final base = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
    return Uri.parse('$base/webapi/$file').replace(queryParameters: query);
  }

  Future<String> _login() async {
    final known = _sid;
    if (known != null) return known;
    for (final file in ['entry.cgi', 'auth.cgi']) {
      final answer = await _call(
        _api(file, {
          'api': 'SYNO.API.Auth',
          'version': '3',
          'method': 'login',
          'account': config['user'] ?? '',
          'passwd': config['pass'] ?? '',
          'session': 'FileStation',
          'format': 'sid',
        }),
        insecure: _insecure,
      );
      final sid = _json(answer.body)['data'];
      if (sid is Map && sid['sid'] is String) {
        return _sid = sid['sid'] as String;
      }
    }
    throw const StorageException(StorageProblem.denied);
  }

  @override
  Future<List<StorageEntry>> list(String ref) async {
    final sid = await _login();
    final answer = await _call(
      _api('entry.cgi', {
        'api': 'SYNO.FileStation.List',
        'version': '2',
        'method': ref.isEmpty ? 'list_share' : 'list',
        if (ref.isNotEmpty) 'folder_path': ref,
        'additional': '["size","time"]',
        '_sid': sid,
      }),
      insecure: _insecure,
    );
    final json = _json(answer.body);
    if (json['success'] != true) {
      _sid = null;
      throw const StorageException(StorageProblem.notFound);
    }
    final data = json['data'];
    final rows = data is Map ? data[ref.isEmpty ? 'shares' : 'files'] : null;
    return [
      if (rows is List)
        for (final row in rows)
          if (row is Map && row['path'] is String && row['name'] is String)
            StorageEntry(
              ref: row['path'] as String,
              name: row['name'] as String,
              folder: row['isdir'] == true,
              size: switch (row['additional']) {
                {'size': final int size} => size,
                _ => 0,
              },
              modified: switch (row['additional']) {
                {'time': {'mtime': final int time}} => time,
                _ => 0,
              },
            ),
    ];
  }

  @override
  Stream<List<int>> read(String ref, int start, int end) async* {
    final sid = await _login();
    yield* _range(
      _api('entry.cgi', {
        'api': 'SYNO.FileStation.Download',
        'version': '2',
        'method': 'download',
        'path': ref,
        'mode': 'open',
        '_sid': sid,
      }),
      start,
      end,
      insecure: _insecure,
    );
  }
}

/// A Windows or NAS share. The phone's own SMB client does the work.
class SmbBackend extends StorageBackend {
  SmbBackend(this.config, {MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('orbit/smb');

  final Map<String, String> config;
  final MethodChannel _channel;

  Map<String, Object?> _args(String path) => {
        'host': config['host'] ?? '',
        'share': config['share'] ?? '',
        'user': config['user'] ?? '',
        'pass': config['pass'] ?? '',
        'domain': config['domain'] ?? '',
        'path': path,
      };

  Future<T?> _invoke<T>(String method, Map<String, Object?> args) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (error) {
      throw StorageException(
        switch (error.code) {
          'denied' => StorageProblem.denied,
          'missing' => StorageProblem.notFound,
          _ => StorageProblem.offline,
        },
      );
    } on MissingPluginException {
      throw const StorageException(StorageProblem.offline);
    }
  }

  @override
  Future<List<StorageEntry>> list(String ref) async {
    final rows = await _invoke<List<Object?>>('list', _args(ref));
    return [
      for (final row in rows ?? const [])
        if (row is Map && row['name'] is String)
          StorageEntry(
            ref: ref.isEmpty ? row['name'] as String : '$ref\\${row['name']}',
            name: row['name'] as String,
            folder: row['folder'] == true,
            size: row['size'] is int ? row['size'] as int : 0,
            modified: row['modified'] is int ? row['modified'] as int : 0,
          ),
    ];
  }

  @override
  Stream<List<int>> read(String ref, int start, int end) async* {
    const step = 1024 * 1024;
    var at = start;
    while (at < end) {
      final bytes = await _invoke<Uint8List>('read', {
        ..._args(ref),
        'offset': at,
        'length': min(step, end - at),
      });
      if (bytes == null || bytes.isEmpty) return;
      at += bytes.length;
      yield bytes;
    }
  }

  @override
  Future<void> close() async {
    try {
      await _channel.invokeMethod<void>('close', _args(''));
    } on Object {
      // Nothing was open.
    }
  }
}

/// A cloud service signed in to with OAuth. Keeps the access token fresh
/// and hands new tokens to [save].
abstract class _OAuthBackend extends StorageBackend {
  _OAuthBackend(this.config, this.endpoints, this.save);

  final Map<String, String> config;
  final StorageEndpoints endpoints;
  final Future<void> Function(Map<String, String> config) save;
  Future<String>? _refreshing;

  Uri get tokenUrl;

  Map<String, String> get refreshFields;

  Future<String> token() async {
    final expires = int.tryParse(config['expires'] ?? '') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final access = config['access'] ?? '';
    if (access.isNotEmpty && now < expires - 60) return access;
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
  }

  Future<String> _refresh() async {
    final refresh = config['refresh'] ?? '';
    if (refresh.isEmpty) throw const StorageException(StorageProblem.expired);
    final answer = await _call(
      tokenUrl,
      method: 'POST',
      headers: {
        HttpHeaders.contentTypeHeader: 'application/x-www-form-urlencoded',
      },
      body: _form({
        'grant_type': 'refresh_token',
        'refresh_token': refresh,
        ...refreshFields,
      }),
    );
    final json = _json(answer.body);
    final access = json['access_token'];
    if (access is! String) {
      // The sign-in was taken back, or ran out.
      throw const StorageException(StorageProblem.expired);
    }
    applyTokens(config, json);
    await save(config);
    return access;
  }

  Future<Map<String, String>> auth() async =>
      {HttpHeaders.authorizationHeader: 'Bearer ${await token()}'};
}

/// Writes the tokens of a token answer into [config].
void applyTokens(Map<String, String> config, Map<String, dynamic> json) {
  final access = json['access_token'];
  if (access is String) config['access'] = access;
  final refresh = json['refresh_token'];
  if (refresh is String && refresh.isNotEmpty) config['refresh'] = refresh;
  final life = json['expires_in'];
  final seconds = life is int ? life : int.tryParse('$life') ?? 3600;
  config['expires'] =
      '${DateTime.now().millisecondsSinceEpoch ~/ 1000 + seconds}';
}

class GoogleDriveBackend extends _OAuthBackend {
  GoogleDriveBackend(super.config, super.endpoints, super.save);

  /// The folder of files other people shared.
  static const shared = 'shared-with-me';

  @override
  Uri get tokenUrl => Uri.parse(endpoints.googleToken);

  @override
  Map<String, String> get refreshFields => {
        'client_id': config['client'] ?? '',
        if ((config['secret'] ?? '').isNotEmpty)
          'client_secret': config['secret']!,
      };

  @override
  Future<List<StorageEntry>> list(String ref) async {
    final entries = <StorageEntry>[];
    String? page;
    do {
      final answer = await _call(
        Uri.parse('${endpoints.googleApi}/files').replace(
          queryParameters: {
            'q': ref == shared
                ? 'sharedWithMe and trashed=false'
                : "'${ref.isEmpty ? 'root' : ref}' in parents and trashed=false",
            'fields': 'nextPageToken,files(id,name,mimeType,size,modifiedTime)',
            'pageSize': '1000',
            'orderBy': 'folder,name',
            'supportsAllDrives': 'true',
            'includeItemsFromAllDrives': 'true',
            if (page != null) 'pageToken': page,
          },
        ),
        headers: await auth(),
      );
      if (answer.status >= 400) _fail(answer.status);
      final json = _json(answer.body);
      final files = json['files'];
      if (files is List) {
        for (final file in files) {
          if (file is! Map || file['id'] is! String) continue;
          final folder =
              file['mimeType'] == 'application/vnd.google-apps.folder';
          // Docs and Sheets have no bytes to play.
          if (!folder && file['size'] == null) continue;
          entries.add(
            StorageEntry(
              ref: file['id'] as String,
              name: '${file['name'] ?? ''}',
              folder: folder,
              size: int.tryParse('${file['size']}') ?? 0,
              modified: _seconds(file['modifiedTime']),
            ),
          );
        }
      }
      page = json['nextPageToken'] is String
          ? json['nextPageToken'] as String
          : null;
    } while (page != null && entries.length < 20000);
    return entries;
  }

  @override
  Stream<List<int>> read(String ref, int start, int end) async* {
    yield* _range(
      Uri.parse('${endpoints.googleApi}/files/$ref').replace(
        queryParameters: {'alt': 'media', 'supportsAllDrives': 'true'},
      ),
      start,
      end,
      headers: await auth(),
    );
  }
}

class OneDriveBackend extends _OAuthBackend {
  OneDriveBackend(super.config, super.endpoints, super.save);

  static const scope = 'Files.Read.All offline_access';

  final _links = <String, ({String url, DateTime at})>{};

  @override
  Uri get tokenUrl => Uri.parse('${endpoints.microsoftLogin}/token');

  @override
  Map<String, String> get refreshFields =>
      {'client_id': config['client'] ?? '', 'scope': scope};

  @override
  Future<List<StorageEntry>> list(String ref) async {
    final entries = <StorageEntry>[];
    Uri? next = Uri.parse(
      '${endpoints.graph}/me/drive/${ref.isEmpty ? 'root' : 'items/$ref'}'
      '/children',
    ).replace(
      queryParameters: {
        r'$top': '200',
        r'$select': 'id,name,size,folder,file,lastModifiedDateTime',
      },
    );
    while (next != null && entries.length < 20000) {
      final answer = await _call(next, headers: await auth());
      if (answer.status >= 400) _fail(answer.status);
      final json = _json(answer.body);
      final rows = json['value'];
      if (rows is List) {
        for (final row in rows) {
          if (row is! Map || row['id'] is! String) continue;
          entries.add(
            StorageEntry(
              ref: row['id'] as String,
              name: '${row['name'] ?? ''}',
              folder: row['folder'] != null,
              size: row['size'] is int ? row['size'] as int : 0,
              modified: _seconds(row['lastModifiedDateTime']),
            ),
          );
        }
      }
      final link = json['@odata.nextLink'];
      next = link is String ? Uri.tryParse(link) : null;
    }
    return entries;
  }

  /// The address the file's bytes come from; it needs no sign-in and
  /// lasts about an hour.
  Future<String> _link(String ref) async {
    final known = _links[ref];
    if (known != null &&
        DateTime.now().difference(known.at) < const Duration(minutes: 30)) {
      return known.url;
    }
    final answer = await _call(
      Uri.parse('${endpoints.graph}/me/drive/items/$ref'),
      headers: await auth(),
    );
    if (answer.status >= 400) _fail(answer.status);
    final url = _json(answer.body)['@microsoft.graph.downloadUrl'];
    if (url is! String) throw const StorageException(StorageProblem.notFound);
    _links[ref] = (url: url, at: DateTime.now());
    return url;
  }

  @override
  Stream<List<int>> read(String ref, int start, int end) async* {
    yield* _range(Uri.parse(await _link(ref)), start, end);
  }
}

class DropboxBackend extends _OAuthBackend {
  DropboxBackend(super.config, super.endpoints, super.save);

  @override
  Uri get tokenUrl => Uri.parse('${endpoints.dropboxApi}/oauth2/token');

  @override
  Map<String, String> get refreshFields =>
      {'client_id': config['client'] ?? ''};

  @override
  Future<List<StorageEntry>> list(String ref) async {
    final entries = <StorageEntry>[];
    String? cursor;
    var more = true;
    while (more && entries.length < 20000) {
      final answer = await _call(
        Uri.parse(
          '${endpoints.dropboxApi}/2/files/list_folder'
          '${cursor == null ? '' : '/continue'}',
        ),
        method: 'POST',
        headers: {
          ...await auth(),
          HttpHeaders.contentTypeHeader: 'application/json',
        },
        body: jsonEncode(
          cursor == null ? {'path': ref, 'limit': 2000} : {'cursor': cursor},
        ),
      );
      if (answer.status >= 400) _fail(answer.status);
      final json = _json(answer.body);
      final rows = json['entries'];
      if (rows is List) {
        for (final row in rows) {
          if (row is! Map || row['path_lower'] is! String) continue;
          entries.add(
            StorageEntry(
              ref: row['path_lower'] as String,
              name: '${row['name'] ?? ''}',
              folder: row['.tag'] == 'folder',
              size: row['size'] is int ? row['size'] as int : 0,
              modified: _seconds(row['server_modified']),
            ),
          );
        }
      }
      more = json['has_more'] == true && json['cursor'] is String;
      cursor = more ? json['cursor'] as String : null;
    }
    return entries;
  }

  @override
  Stream<List<int>> read(String ref, int start, int end) async* {
    // A header carries plain ASCII only.
    final arg = jsonEncode({'path': ref}).replaceAllMapped(
      RegExp(r'[^\x20-\x7e]'),
      (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}',
    );
    yield* _range(
      Uri.parse('${endpoints.dropboxContent}/2/files/download'),
      start,
      end,
      method: 'POST',
      headers: {...await auth(), 'Dropbox-API-Arg': arg},
    );
  }
}

String _randomText(int length) {
  const letters =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  final random = Random.secure();
  return [
    for (var i = 0; i < length; i++) letters[random.nextInt(letters.length)],
  ].join();
}

String _challenge(String verifier) =>
    base64UrlEncode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');

Future<Map<String, dynamic>> _tokenCall(
  Uri url,
  Map<String, String> fields,
) async {
  final answer = await _call(
    url,
    method: 'POST',
    headers: {
      HttpHeaders.contentTypeHeader: 'application/x-www-form-urlencoded',
    },
    body: _form(fields),
  );
  return _json(answer.body);
}

/// Signs in to Google in the browser. The browser comes back to an address
/// on the phone itself, which only this sign-in listens on.
Future<Map<String, String>> googleSignIn({
  required String client,
  required String secret,
  required Future<void> Function(Uri url) open,
  StorageEndpoints endpoints = const StorageEndpoints(),
  Duration wait = const Duration(minutes: 5),
}) async {
  if (client.isEmpty) throw const StorageException(StorageProblem.needsKey);
  final verifier = _randomText(64);
  final state = _randomText(24);
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final redirect = 'http://127.0.0.1:${server.port}';
  try {
    final code = Completer<String>();
    server.listen((request) async {
      final query = request.uri.queryParameters;
      final good = query['state'] == state && query['code'] != null;
      request.response
        ..headers.contentType = ContentType.html
        ..write(
          '<html><body style="font-family:sans-serif;padding:2em">'
          '${good ? 'Signed in. Go back to Orbit.' : 'Sign-in did not finish.'}'
          '</body></html>',
        );
      await request.response.close();
      if (good && !code.isCompleted) code.complete(query['code']);
    });
    await open(
      Uri.parse(endpoints.googleAuth).replace(
        queryParameters: {
          'client_id': client,
          'redirect_uri': redirect,
          'response_type': 'code',
          'scope': 'https://www.googleapis.com/auth/drive.readonly',
          'code_challenge': _challenge(verifier),
          'code_challenge_method': 'S256',
          'access_type': 'offline',
          'prompt': 'consent',
          'state': state,
        },
      ),
    );
    final String got;
    try {
      got = await code.future.timeout(wait);
    } on TimeoutException {
      throw const StorageException(StorageProblem.denied);
    }
    final json = await _tokenCall(Uri.parse(endpoints.googleToken), {
      'grant_type': 'authorization_code',
      'code': got,
      'client_id': client,
      if (secret.isNotEmpty) 'client_secret': secret,
      'redirect_uri': redirect,
      'code_verifier': verifier,
    });
    if (json['access_token'] is! String) {
      throw const StorageException(StorageProblem.denied);
    }
    final config = {'client': client, 'secret': secret};
    applyTokens(config, json);
    return config;
  } finally {
    await server.close(force: true);
  }
}

/// The address on the phone itself that Dropbox sends the browser back to.
/// It is registered with the Dropbox app, so the port cannot change.
const dropboxRedirect = 'http://localhost:53682/';

HttpServer? _dropboxWaiting;

/// What the browser shows once sign-in is over: it hands the person back
/// to Orbit by itself, with a button in case the browser will not.
String _returnPage(bool good) {
  const back = 'intent://signin#Intent;scheme=orbitmedia;'
      'package=com.joeythecoffeeguy.orbit;end';
  return '<html><head><meta name="viewport" content="width=device-width">'
      '</head><body style="font-family:sans-serif;padding:2em;'
      'text-align:center">'
      '<p>${good ? 'Signed in.' : 'Sign-in did not finish.'}</p>'
      '<p><a href="$back" style="display:inline-block;padding:14px 28px;'
      'border-radius:28px;background:#1a56db;color:#fff;'
      'text-decoration:none">Back to Orbit</a></p>'
      '${good ? '<script>location.href="$back";</script>' : ''}'
      '</body></html>';
}

/// Signs in to Dropbox in the browser, which comes back to
/// [dropboxRedirect] and from there to Orbit. Nothing is typed.
Future<Map<String, String>> dropboxSignIn({
  required String client,
  required Future<void> Function(Uri url) open,
  StorageEndpoints endpoints = const StorageEndpoints(),
  Duration wait = const Duration(minutes: 5),
  int port = 53682,
}) async {
  if (client.isEmpty) throw const StorageException(StorageProblem.needsKey);
  final verifier = _randomText(64);
  final state = _randomText(24);
  // An earlier try that was given up on still holds the port.
  await _dropboxWaiting?.close(force: true);
  final servers = <HttpServer>[];
  try {
    final code = Completer<String>();
    // The browser may look for "localhost" at either address.
    for (final address in [
      InternetAddress.loopbackIPv4,
      InternetAddress.loopbackIPv6,
    ]) {
      try {
        servers.add(await HttpServer.bind(address, port));
      } on Object {
        if (servers.isEmpty && address == InternetAddress.loopbackIPv6) {
          throw const StorageException(StorageProblem.offline);
        }
      }
    }
    if (servers.isEmpty) throw const StorageException(StorageProblem.offline);
    _dropboxWaiting = servers.first;
    final redirect = port == 53682
        ? dropboxRedirect
        : 'http://localhost:${servers.first.port}/';
    for (final server in servers) {
      server.listen((request) async {
        final query = request.uri.queryParameters;
        final good = query['state'] == state && query['code'] != null;
        // Other pages the browser asks for, such as an icon, are not it.
        final answer = query.containsKey('state') || query.containsKey('error');
        request.response.headers.contentType = ContentType.html;
        if (answer) request.response.write(_returnPage(good));
        await request.response.close();
        if (code.isCompleted) return;
        if (good) {
          code.complete(query['code']);
        } else if (answer) {
          code.completeError(const StorageException(StorageProblem.denied));
        }
      });
    }
    await open(
      Uri.parse(endpoints.dropboxAuth).replace(
        queryParameters: {
          'client_id': client,
          'response_type': 'code',
          'redirect_uri': redirect,
          'code_challenge': _challenge(verifier),
          'code_challenge_method': 'S256',
          'token_access_type': 'offline',
          'state': state,
        },
      ),
    );
    final String got;
    try {
      got = await code.future.timeout(wait);
    } on TimeoutException {
      throw const StorageException(StorageProblem.denied);
    }
    final json = await _tokenCall(
      Uri.parse('${endpoints.dropboxApi}/oauth2/token'),
      {
        'grant_type': 'authorization_code',
        'code': got,
        'client_id': client,
        'redirect_uri': redirect,
        'code_verifier': verifier,
      },
    );
    if (json['access_token'] is! String) {
      throw const StorageException(StorageProblem.denied);
    }
    final config = {'client': client};
    applyTokens(config, json);
    return config;
  } finally {
    // Leave the page a moment to reach the browser.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    for (final server in servers) {
      await server.close(force: true);
    }
    if (servers.contains(_dropboxWaiting)) _dropboxWaiting = null;
  }
}

/// A OneDrive sign-in under way: the person opens [url] on any device and
/// types [code] there, while [wait] asks Microsoft whether they have.
class OneDriveSignIn {
  OneDriveSignIn._(
    this.client,
    this.endpoints,
    this.code,
    this.url,
    this._device,
    this._interval,
    this._life,
  );

  final String client;
  final StorageEndpoints endpoints;
  final String code;
  final Uri url;
  final String _device;
  final int _interval;
  final int _life;
  var _stopped = false;

  static Future<OneDriveSignIn> begin(
    String client, {
    StorageEndpoints endpoints = const StorageEndpoints(),
  }) async {
    if (client.isEmpty) throw const StorageException(StorageProblem.needsKey);
    final json = await _tokenCall(
      Uri.parse('${endpoints.microsoftLogin}/devicecode'),
      {'client_id': client, 'scope': OneDriveBackend.scope},
    );
    final device = json['device_code'];
    final code = json['user_code'];
    final url = json['verification_uri'];
    if (device is! String || code is! String || url is! String) {
      throw const StorageException(StorageProblem.needsKey);
    }
    return OneDriveSignIn._(
      client,
      endpoints,
      code,
      Uri.parse(url),
      device,
      json['interval'] is int ? json['interval'] as int : 5,
      json['expires_in'] is int ? json['expires_in'] as int : 900,
    );
  }

  void stop() => _stopped = true;

  Future<Map<String, String>> wait({Duration? every}) async {
    final until = DateTime.now().add(Duration(seconds: _life));
    while (!_stopped && DateTime.now().isBefore(until)) {
      await Future<void>.delayed(every ?? Duration(seconds: _interval));
      final json = await _tokenCall(
        Uri.parse('${endpoints.microsoftLogin}/token'),
        {
          'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
          'client_id': client,
          'device_code': _device,
        },
      );
      if (json['access_token'] is String) {
        final config = {'client': client};
        applyTokens(config, json);
        return config;
      }
      final error = json['error'];
      if (error != 'authorization_pending' && error != 'slow_down') break;
    }
    throw const StorageException(StorageProblem.denied);
  }
}

/// A file in a storage, served to the player piece by piece.
class _StorageFile implements RangeSource {
  _StorageFile(this._backend, this._ref, this.name, this.length);

  final StorageBackend _backend;
  final String _ref;

  @override
  final String name;

  @override
  final int length;

  @override
  Stream<List<int>> read(int start, int end) => _backend.read(_ref, start, end);

  @override
  Future<void> close() async {}
}

typedef StorageBackendFactory = StorageBackend Function(
  StorageAccount account,
  Future<void> Function(Map<String, String> config) save,
);

/// The storages a person connected and the folders that feed the library.
/// Everything is kept in the encrypted settings table and sent only to the
/// storage it belongs to.
class MediaStorage extends ChangeNotifier {
  MediaStorage({
    required OrbitDatabase db,
    this.endpoints = const StorageEndpoints(),
    StorageBackendFactory? backends,
  })  : _db = db,
        _make = backends;

  static const _settingKey = 'media.storage';

  /// How deep below an added folder files are looked for.
  static const depth = 8;

  final OrbitDatabase _db;
  final StorageEndpoints endpoints;
  final StorageBackendFactory? _make;
  final _accounts = <StorageAccount>[];
  final _folders = <StorageFolder>[];
  final _keys = <String, String>{};
  final _open = <int, StorageBackend>{};
  final _index = <int, Map<int, List<Object?>>>{};
  Future<void>? _loading;

  List<StorageAccount> get accounts => List.unmodifiable(_accounts);
  List<StorageFolder> get folders => List.unmodifiable(_folders);

  /// A sign-in key the person saved, such as `gdrive.client`.
  String key(String name) => _keys[name] ?? '';

  Future<void> load() => _loading ??= () async {
        try {
          final saved = await _db.getSetting(_settingKey);
          final json = saved == null ? null : jsonDecode(saved);
          if (json is! Map) return;
          final accounts = json['accounts'];
          if (accounts is List) {
            for (final row in accounts) {
              if (row is! Map || row['id'] is! int) continue;
              final kind = StorageKind.values
                  .where((k) => k.name == row['kind'])
                  .firstOrNull;
              final config = row['config'];
              if (kind == null || config is! Map) continue;
              _accounts.add(
                StorageAccount(
                  id: row['id'] as int,
                  kind: kind,
                  name: '${row['name'] ?? ''}',
                  config: {
                    for (final e in config.entries) '${e.key}': '${e.value}',
                  },
                ),
              );
            }
          }
          final folders = json['folders'];
          if (folders is List) {
            for (final row in folders) {
              if (row is! Map ||
                  row['chat'] is! int ||
                  row['account'] is! int) {
                continue;
              }
              _folders.add(
                StorageFolder(
                  chatId: row['chat'] as int,
                  account: row['account'] as int,
                  ref: '${row['ref'] ?? ''}',
                  name: '${row['name'] ?? ''}',
                ),
              );
            }
          }
          final keys = json['keys'];
          if (keys is Map) {
            for (final e in keys.entries) {
              _keys['${e.key}'] = '${e.value}';
            }
          }
        } on Object {
          // As if nothing was connected.
        }
        notifyListeners();
      }();

  Future<void> _save() => _db.setSetting(
        _settingKey,
        jsonEncode({
          'accounts': [
            for (final account in _accounts)
              {
                'id': account.id,
                'kind': account.kind.name,
                'name': account.name,
                'config': account.config,
              },
          ],
          'folders': [
            for (final folder in _folders)
              {
                'chat': folder.chatId,
                'account': folder.account,
                'ref': folder.ref,
                'name': folder.name,
              },
          ],
          'keys': _keys,
        }),
      );

  Future<void> setKey(String name, String value) async {
    await load();
    _keys[name] = value.trim();
    await _save();
  }

  StorageBackend _backend(StorageAccount account) => _open[account.id] ??= () {
        Future<void> save(Map<String, String> config) => _save();
        final custom = _make;
        if (custom != null) return custom(account, save);
        return switch (account.kind) {
          StorageKind.webdav => WebDavBackend(account.config),
          StorageKind.synology => SynologyBackend(account.config),
          StorageKind.smb => SmbBackend(account.config),
          StorageKind.gdrive =>
            GoogleDriveBackend(account.config, endpoints, save),
          StorageKind.onedrive =>
            OneDriveBackend(account.config, endpoints, save),
          StorageKind.dropbox =>
            DropboxBackend(account.config, endpoints, save),
        };
      }();

  /// Connects a storage after checking that its top folder can be read.
  Future<StorageAccount> connect(
    StorageKind kind,
    String name,
    Map<String, String> config,
  ) async {
    await load();
    final id = _accounts.fold(0, (top, a) => max(top, a.id)) + 1;
    final account = StorageAccount(
      id: id,
      kind: kind,
      name: name,
      config: Map.of(config),
    );
    try {
      await _backend(account).list('');
    } on Object {
      unawaited(_open.remove(id)?.close());
      rethrow;
    }
    _accounts.add(account);
    await _save();
    notifyListeners();
    return account;
  }

  /// Forgets a storage. Completes with the ids of its folders, for the
  /// libraries to drop.
  Future<List<int>> disconnect(int accountId) async {
    await load();
    final gone = [
      for (final folder in _folders)
        if (folder.account == accountId) folder.chatId,
    ];
    _accounts.removeWhere((a) => a.id == accountId);
    _folders.removeWhere((f) => f.account == accountId);
    unawaited(_open.remove(accountId)?.close());
    for (final chat in gone) {
      _index.remove(chat);
      await _db.setSetting('$_settingKey.index.$chat', '{}');
    }
    await _save();
    notifyListeners();
    return gone;
  }

  Future<List<StorageEntry>> list(StorageAccount account, String ref) async {
    final entries = await _backend(account).list(ref);
    return entries
      ..sort((a, b) {
        if (a.folder != b.folder) return a.folder ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }

  /// Makes a folder feed the library. Completes with its channel id.
  Future<int> addFolder(StorageAccount account, String ref, String name) async {
    await load();
    final known = _folders
        .where((f) => f.account == account.id && f.ref == ref)
        .firstOrNull;
    if (known != null) return known.chatId;
    final chat =
        _folders.fold(storageChatBase, (top, f) => max(top, f.chatId)) + 1;
    _folders.add(
      StorageFolder(chatId: chat, account: account.id, ref: ref, name: name),
    );
    await _save();
    notifyListeners();
    return chat;
  }

  /// A steady number for a file, in place of a message id.
  static int fileNumber(String ref) {
    final bytes = sha1.convert(utf8.encode(ref)).bytes;
    var number = 0;
    for (var i = 0; i < 6; i++) {
      number = number * 256 + bytes[i];
    }
    return number + 1;
  }

  Future<Map<int, List<Object?>>> _indexOf(int chat) async {
    final known = _index[chat];
    if (known != null) return known;
    final index = <int, List<Object?>>{};
    try {
      final saved = await _db.getSetting('$_settingKey.index.$chat');
      final json = saved == null ? null : jsonDecode(saved);
      if (json is Map) {
        for (final e in json.entries) {
          final number = int.tryParse('${e.key}');
          if (number != null && e.value is List) {
            index[number] = e.value as List;
          }
        }
      }
    } on Object {
      // Rebuilt at the next scan.
    }
    return _index[chat] = index;
  }

  /// Every file under a folder whose name ends in one of [extensions],
  /// with the folders it sits in.
  Future<List<({StorageEntry file, String path})>> _scan(
    int chat,
    List<String> extensions,
  ) async {
    await load();
    final folder = _folders.where((f) => f.chatId == chat).firstOrNull;
    final account = _accounts.where((a) => a.id == folder?.account).firstOrNull;
    if (folder == null || account == null) return const [];
    final backend = _backend(account);
    final found = <({StorageEntry file, String path})>[];
    final queue = [(ref: folder.ref, path: '', level: 0)];
    var listed = 0;
    while (queue.isNotEmpty && found.length < 20000 && listed < 3000) {
      final here = queue.removeAt(0);
      listed++;
      final List<StorageEntry> entries;
      try {
        entries = await backend.list(here.ref);
      } on StorageException {
        // The top folder must answer; one below it may be closed to us.
        if (here.level == 0) rethrow;
        continue;
      }
      for (final entry in entries) {
        if (entry.folder) {
          if (here.level < depth) {
            queue.add(
              (
                ref: entry.ref,
                path: here.path.isEmpty
                    ? entry.name
                    : '${here.path} ${entry.name}',
                level: here.level + 1,
              ),
            );
          }
        } else if (extensions.any(entry.name.toLowerCase().endsWith) &&
            entry.size > 0) {
          found.add((file: entry, path: here.path));
        }
      }
    }
    final index = await _indexOf(chat);
    for (final (:file, path: _) in found) {
      index[fileNumber(file.ref)] = [file.ref, file.size, file.name];
    }
    await _db.setSetting(
      '$_settingKey.index.$chat',
      jsonEncode({for (final e in index.entries) '${e.key}': e.value}),
    );
    return found;
  }

  Future<List<MediaItem>> fetchMedia(int chat) async => [
        for (final (:file, :path) in await _scan(chat, storageVideoExtensions))
          MediaItem(
            chatId: chat,
            messageId: fileNumber(file.ref),
            fileName: file.name,
            // The folders often name the show when the file does not.
            caption: path,
            size: file.size,
            date: file.modified,
          ),
      ];

  Future<List<Track>> fetchTracks(int chat) async => [
        for (final (:file, path: _)
            in await _scan(chat, storageAudioExtensions))
          () {
            final parsed = parseTrackName(file.name);
            return Track(
              chatId: chat,
              messageId: fileNumber(file.ref),
              fileName: file.name,
              title: parsed.title,
              artist: parsed.artist,
              size: file.size,
              date: file.modified,
            );
          }(),
      ];

  Future<_StorageFile> _file(int chat, int number, String name) async {
    await load();
    final folder = _folders.where((f) => f.chatId == chat).firstOrNull;
    final account = _accounts.where((a) => a.id == folder?.account).firstOrNull;
    final row = (await _indexOf(chat))[number];
    if (account == null ||
        row == null ||
        row.length < 2 ||
        row[0] is! String ||
        row[1] is! int) {
      throw const StorageException(StorageProblem.notFound);
    }
    return _StorageFile(
      _backend(account),
      row[0]! as String,
      name,
      row[1]! as int,
    );
  }

  Future<MediaStreamHandle> open(int chat, int number, String name) async =>
      serveRange(await _file(chat, number, name));

  /// How long a video plays, from its header. Zero when it does not say.
  Future<int> videoSeconds(MediaItem item) async {
    try {
      final file = await _file(item.chatId, item.messageId, item.fileName);
      return await readMp4Seconds(
        (start, length) async {
          final bytes = BytesBuilder(copy: false);
          final end = min(start + length, file.length);
          if (start >= end) return Uint8List(0);
          await for (final chunk in file.read(start, end)) {
            bytes.add(chunk);
          }
          return bytes.takeBytes();
        },
        file.length,
      );
    } on Object {
      return 0;
    }
  }

  Future<AudioTags?> readTags(Track track) async {
    final file = await _file(track.chatId, track.messageId, track.fileName);
    return readAudioTags(
      (start, length) async {
        final bytes = BytesBuilder(copy: false);
        final end = min(start + length, file.length);
        if (start >= end) return Uint8List(0);
        await for (final chunk in file.read(start, end)) {
          bytes.add(chunk);
        }
        return bytes.takeBytes();
      },
      file.length,
    );
  }
}

/// Telegram's channels and the connected storages, as one source.
class CombinedSource
    implements MediaChannelSource, MusicSource, MediaLengthSource {
  CombinedSource(this.telegram, this.storage);

  final MediaChannelSource telegram;
  final MediaStorage storage;

  @override
  Future<List<MediaChat>> listChats() => telegram.listChats();

  @override
  Future<List<PublicChat>> searchPublic(String query) =>
      telegram.searchPublic(query);

  @override
  Future<List<MediaItem>> fetchMedia(int chatId, {String? username}) =>
      isStorageChat(chatId)
          ? storage.fetchMedia(chatId)
          : telegram.fetchMedia(chatId, username: username);

  @override
  Future<MediaStreamHandle> openStream(MediaItem item) =>
      isStorageChat(item.chatId)
          ? storage.open(item.chatId, item.messageId, item.fileName)
          : telegram.openStream(item);

  @override
  Future<int> videoSeconds(MediaItem item) async =>
      isStorageChat(item.chatId) ? storage.videoSeconds(item) : 0;

  @override
  Future<List<Track>> fetchTracks(int chatId, {String? username}) =>
      isStorageChat(chatId)
          ? storage.fetchTracks(chatId)
          : (telegram as MusicSource).fetchTracks(chatId, username: username);

  @override
  Future<MediaStreamHandle> openTrack(Track track) =>
      isStorageChat(track.chatId)
          ? storage.open(track.chatId, track.messageId, track.fileName)
          : (telegram as MusicSource).openTrack(track);

  @override
  Future<AudioTags?> readTags(Track track) => isStorageChat(track.chatId)
      ? storage.readTags(track)
      : (telegram as MusicSource).readTags(track);
}
