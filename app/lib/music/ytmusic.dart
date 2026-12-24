import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'playlist_import.dart';

const _origin = 'https://music.youtube.com';
const _client = {
  'clientName': 'WEB_REMIX',
  'clientVersion': '1.20241106.01.00',
  'hl': 'en',
};

/// The id YouTube Music lists liked songs under.
const ytMusicLikedId = 'LM';

/// Sends a JSON request and returns the answer's text.
typedef JsonPost = Future<String> Function(
  Uri url,
  Map<String, String> headers,
  String body,
);

class YtMusicException implements Exception {
  const YtMusicException({this.signedOut = false, this.reason});

  /// What YouTube said, when it said why.
  final String? reason;

  /// The saved sign-in no longer works; the person has to sign in again.
  final bool signedOut;

  @override
  String toString() => 'YtMusicException(signedOut: $signedOut)';
}

Future<String> httpJsonPost(
  Uri url,
  Map<String, String> headers,
  String body,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.postUrl(url);
    headers.forEach(request.headers.set);
    request.add(utf8.encode(body));
    final response = await request.close().timeout(const Duration(seconds: 25));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const YtMusicException(signedOut: true);
    }
    if (response.statusCode != HttpStatus.ok) throw const YtMusicException();
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 25))) {
      bytes.add(chunk);
      if (bytes.length > 16 * 1024 * 1024) throw const YtMusicException();
    }
    return utf8.decode(bytes.takeBytes(), allowMalformed: true);
  } on YtMusicException {
    rethrow;
  } on Object {
    throw const YtMusicException();
  } finally {
    client.close(force: true);
  }
}

/// Opens Google's sign-in page and returns the YouTube cookies, or null
/// when the person backs out.
typedef YtMusicSignIn = Future<String?> Function();

Future<String?> ytMusicSignIn() =>
    const MethodChannel('orbit/ytmusic').invokeMethod<String>('signIn');

/// The value of one cookie in a `Cookie` header.
String? cookieValue(String cookies, String name) {
  for (final part in cookies.split(';')) {
    final at = part.indexOf('=');
    if (at > 0 && part.substring(0, at).trim() == name) {
      return part.substring(at + 1).trim();
    }
  }
  return null;
}

/// The `Authorization` header YouTube expects next to its cookies: a hash
/// of the time, the SAPISID cookie and the site.
String? sapisidHash(String cookies, DateTime now) {
  final sapisid = cookieValue(cookies, 'SAPISID') ??
      cookieValue(cookies, '__Secure-3PAPISID');
  if (sapisid == null) return null;
  final time = now.millisecondsSinceEpoch ~/ 1000;
  return 'SAPISIDHASH ${time}_${sha1.convert(utf8.encode('$time $sapisid $_origin'))}';
}

typedef YtPlaylist = ({String id, String name});

void _walk(Object? node, String key, void Function(Map<dynamic, dynamic>) on) {
  if (node is List) {
    for (final child in node) {
      _walk(child, key, on);
    }
  } else if (node is Map) {
    node.forEach((name, value) {
      if (name == key && value is Map) {
        on(value);
      } else {
        _walk(value, key, on);
      }
    });
  }
}

String? _runs(Object? text) {
  if (text is! Map) return null;
  final runs = text['runs'];
  if (runs is! List) return null;
  return runs
      .whereType<Map<dynamic, dynamic>>()
      .map((run) => run['text'])
      .whereType<String>()
      .join();
}

bool _signedOut(Map<dynamic, dynamic> json) {
  var out = false;
  final services = (json['responseContext'] as Map?)?['serviceTrackingParams'];
  if (services is List) {
    for (final service in services.whereType<Map<dynamic, dynamic>>()) {
      final params = service['params'];
      if (params is! List) continue;
      for (final param in params.whereType<Map<dynamic, dynamic>>()) {
        if (param['key'] == 'logged_in' && param['value'] == '0') out = true;
      }
    }
  }
  return out;
}

/// The playlists on the account's library page.
List<YtPlaylist> parseYtLibrary(Map<dynamic, dynamic> json) {
  final found = <YtPlaylist>[];
  _walk(json, 'musicTwoRowItemRenderer', (item) {
    final id = ((item['navigationEndpoint'] as Map?)?['browseEndpoint']
        as Map?)?['browseId'];
    final name = _runs(item['title']);
    if (id is! String || !id.startsWith('VL') || name == null) return;
    final bare = id.substring(2);
    // Liked songs are synced on their own; "episodes for later" is not music.
    if (bare == ytMusicLikedId || bare == 'SE') return;
    if (!found.any((p) => p.id == bare)) found.add((id: bare, name: name));
  });
  return found;
}

/// A playlist's song, with what is needed to stream it.
typedef YtSong = ({ImportedSong song, String? videoId, int seconds});

/// `3:22` or `1:02:03` as seconds; 0 when it is neither.
int _seconds(String? text) {
  if (text == null || !RegExp(r'^\d+(:\d+)+$').hasMatch(text)) return 0;
  return text.split(':').fold(0, (sum, part) => sum * 60 + int.parse(part));
}

YtSong? _song(Map<dynamic, dynamic> item) {
  final columns = item['flexColumns'];
  if (columns is! List || columns.isEmpty) return null;
  String? column(int index) => index >= columns.length
      ? null
      : _runs(
          ((columns[index]
                  as Map?)?['musicResponsiveListItemFlexColumnRenderer']
              as Map?)?['text'],
        );
  final title = column(0);
  if (title == null || title.isEmpty) return null;
  // The second column reads "Artists" in a playlist and
  // "Artists • Album • 3:38" in search results.
  final details = (column(1) ?? '').split(' • ');
  final artists = details.first;
  final timed = details.length > 1 ? _seconds(details.last) : 0;
  final artist = artists.split(RegExp(r',| & ')).first.trim();
  final fixed = item['fixedColumns'];
  final length = fixed is List && fixed.isNotEmpty
      ? _runs(
          ((fixed.first as Map?)?['musicResponsiveListItemFixedColumnRenderer']
              as Map?)?['text'],
        )
      : null;
  final videoId = (item['playlistItemData'] as Map?)?['videoId'];
  return (
    videoId: videoId is String ? videoId : null,
    seconds: timed > 0 ? timed : _seconds(length),
    song: (
      label: artists.isEmpty ? title : '$artists - $title',
      guesses: [
        (title: title, artist: artist),
        // Uploaded videos keep "Artist - Song" in the title.
        if (title.contains(' - ')) ...[
          (
            title: title.substring(title.indexOf(' - ') + 3),
            artist: title.substring(0, title.indexOf(' - ')),
          ),
        ],
      ],
    ),
  );
}

/// One page of a playlist: its songs and the token for the next page.
({List<YtSong> songs, String? next}) parseYtPlaylistPage(
  Map<dynamic, dynamic> json, {
  required bool first,
}) {
  // The first page also lists suggestions; only the shelf is the playlist.
  Object? scope = json;
  if (first) {
    Map<dynamic, dynamic>? shelf;
    _walk(json, 'musicPlaylistShelfRenderer', (found) => shelf ??= found);
    scope = shelf ?? json;
  }
  final songs = <YtSong>[];
  _walk(scope, 'musicResponsiveListItemRenderer', (item) {
    final song = _song(item);
    if (song != null) songs.add(song);
  });
  String? next;
  _walk(scope, 'continuationCommand', (command) {
    final token = command['token'];
    if (token is String) next ??= token;
  });
  _walk(scope, 'nextContinuationData', (data) {
    final token = data['continuation'];
    if (token is String) next ??= token;
  });
  return (songs: songs, next: next);
}

/// Reads the signed-in account's YouTube Music library.
class YtMusicClient {
  YtMusicClient({
    required this.cookies,
    JsonPost post = httpJsonPost,
    DateTime Function() now = DateTime.now,
  })  : _post = post,
        _now = now;

  final String cookies;
  final JsonPost _post;
  final DateTime Function() _now;

  Future<Map<dynamic, dynamic>> _browse(Map<String, Object?> body) async {
    final authorization = sapisidHash(cookies, _now());
    if (authorization == null) throw const YtMusicException(signedOut: true);
    final text = await _post(
      Uri.parse('$_origin/youtubei/v1/browse?prettyPrint=false'),
      {
        'Cookie': cookies,
        'Authorization': authorization,
        'Origin': _origin,
        'X-Origin': _origin,
        'X-Goog-AuthUser': '0',
        'Content-Type': 'application/json',
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
            'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36',
      },
      jsonEncode({
        'context': {'client': _client},
        ...body,
      }),
    );
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw const YtMusicException();
    }
    if (json is! Map) throw const YtMusicException();
    if (_signedOut(json)) throw const YtMusicException(signedOut: true);
    return json;
  }

  Future<List<YtPlaylist>> playlists() async =>
      parseYtLibrary(await _browse({'browseId': 'FEmusic_liked_playlists'}));

  /// The songs of one playlist, up to about two thousand.
  Future<List<YtSong>> songs(String playlistId) async {
    var page = parseYtPlaylistPage(
      await _browse({'browseId': 'VL$playlistId'}),
      first: true,
    );
    final songs = [...page.songs];
    for (var pages = 1; page.next != null && pages < 20; pages++) {
      page = parseYtPlaylistPage(
        await _browse({'continuation': page.next}),
        first: false,
      );
      if (page.songs.isEmpty) break;
      songs.addAll(page.songs);
    }
    return songs;
  }
}

/// An app YouTube serves streams to. The values are the ones the Flow
/// project measured as working; a stream must be fetched with the user
/// agent of the client that asked for it.
typedef _StreamClient = ({
  String id,
  String userAgent,
  Map<String, Object> client,
});

/// Asked in order until one gives a stream. Apple's Vision Pro app comes
/// first: it is served without proof of being the real app, which the
/// Android VR app has needed since August 2026.
const List<_StreamClient> _streamClients = [
  (
    id: '101',
    userAgent: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) '
        'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15',
    client: {
      'clientName': 'VISIONOS',
      'clientVersion': '1.02',
      'osName': 'visionOS',
      'osVersion': '26.5.23O471',
      'deviceMake': 'Apple',
      'deviceModel': 'RealityDevice17,1',
    },
  ),
  (
    id: '101',
    userAgent: 'com.google.visionosyoutube/1.06 (RealityDevice14,1; U; '
        'CPU visionOS 27_2 like Mac OS X; en_US) gzip',
    client: {
      'clientName': 'VISIONOS',
      'clientVersion': '1.06',
      'osName': 'visionOS',
      'osVersion': '27.2',
      'deviceMake': 'Apple',
      'deviceModel': 'RealityDevice14,1',
    },
  ),
  (
    id: '28',
    userAgent: 'com.google.android.apps.youtube.vr.oculus/1.65.10 '
        '(Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip',
    client: {
      'clientName': 'ANDROID_VR',
      'clientVersion': '1.65.10',
      'osName': 'Android',
      'osVersion': '12L',
      'deviceMake': 'Oculus',
      'deviceModel': 'Quest 3',
      'androidSdkVersion': '32',
    },
  ),
];

/// The audio stream in a YouTube player answer: AAC when offered, since
/// every phone plays it, else the best other audio. Null when the answer
/// has no stream that can be played as it is.
String? parseYtStream(String body) {
  final Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    return null;
  }
  if (json is! Map) return null;
  final formats = (json['streamingData'] as Map?)?['adaptiveFormats'];
  if (formats is! List) return null;
  Map<dynamic, dynamic>? best;
  int rank(Map<dynamic, dynamic> format) =>
      ((format['mimeType'] as String).startsWith('audio/mp4') ? 1 << 30 : 0) +
      (format['bitrate'] as int? ?? 0);
  for (final format in formats.whereType<Map<dynamic, dynamic>>()) {
    final mime = format['mimeType'];
    final url = format['url'];
    if (mime is! String || !mime.startsWith('audio/') || url is! String) {
      continue;
    }
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        !uri.host.endsWith('.googlevideo.com')) {
      continue;
    }
    if (best == null || rank(format) > rank(best)) best = format;
  }
  return best?['url'] as String?;
}

/// Why a YouTube player answer has no stream, in YouTube's words.
String? parseYtRefusal(String body) {
  try {
    final status = (jsonDecode(body) as Map)['playabilityStatus'] as Map?;
    final reason = status?['reason'] ?? status?['status'];
    return reason is String ? reason : null;
  } on Object {
    return null;
  }
}

/// Finds where YouTube streams a song from.
///
/// YouTube serves a visitor, an anonymous identity it hands out, and after
/// a while may stop serving one part-way through songs; [reroll] then asks
/// for a new one.
class YtStreams {
  YtStreams({JsonPost post = httpJsonPost}) : _post = post;

  final JsonPost _post;
  String? _visitor;

  Map<String, String> _headers(_StreamClient client) => {
        'Content-Type': 'application/json',
        'User-Agent': client.userAgent,
        'X-Goog-Api-Format-Version': '1',
        'X-YouTube-Client-Name': client.id,
        'X-YouTube-Client-Version': client.client['clientVersion']! as String,
        'X-Origin': 'https://www.youtube.com',
        'Referer': 'https://www.youtube.com/',
      };

  Future<String?> _mint() async {
    final client = _streamClients.first;
    try {
      final answer = jsonDecode(
        await _post(
          Uri.parse(
            'https://www.youtube.com/youtubei/v1/visitor_id?prettyPrint=false',
          ),
          _headers(client),
          jsonEncode({
            'context': {
              'client': {...client.client, 'gl': 'US', 'hl': 'en'},
            },
          }),
        ),
      );
      final visitor =
          ((answer as Map)['responseContext'] as Map?)?['visitorData'];
      return visitor is String && visitor.startsWith('Cg') ? visitor : null;
    } on Object {
      // Streams are still asked for, without an identity.
      return null;
    }
  }

  /// Forgets the visitor, so the next song is asked for as a new one.
  void reroll() => _visitor = null;

  /// The audio address of [videoId]. It lasts a few hours, so it is asked
  /// for each time a song starts. Throws with YouTube's reason when no
  /// client is given a stream.
  Future<String> url(String videoId) async {
    final visitor = _visitor ??= await _mint();
    String? reason;
    for (final client in _streamClients) {
      final String body;
      try {
        body = await _post(
          Uri.parse(
            'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
          ),
          {
            ..._headers(client),
            if (visitor != null) 'X-Goog-Visitor-Id': visitor,
          },
          jsonEncode({
            'context': {
              'client': {
                ...client.client,
                'gl': 'US',
                'hl': 'en',
                if (visitor != null) 'visitorData': visitor,
              },
            },
            'videoId': videoId,
            'contentCheckOk': true,
            'racyCheckOk': true,
          }),
        );
      } on YtMusicException {
        reason ??= 'YouTube could not be reached';
        continue;
      }
      final url = parseYtStream(body);
      if (url != null) return url;
      reason = parseYtRefusal(body) ?? reason ?? 'YouTube gave no stream';
    }
    throw YtMusicException(reason: reason);
  }
}

const _webClient = {'client': _client};
const _webHeaders = {
  'Content-Type': 'application/json',
  'Origin': _origin,
  'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
      'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36',
};

Map<dynamic, dynamic> _decode(String text) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException {
    throw const YtMusicException();
  }
  if (json is! Map) throw const YtMusicException();
  return json;
}

/// The songs in a YouTube Music search answer.
List<YtSong> parseYtSearch(Map<dynamic, dynamic> json) {
  final songs = <YtSong>[];
  _walk(json, 'musicResponsiveListItemRenderer', (item) {
    final song = _song(item);
    if (song != null && song.videoId != null) songs.add(song);
  });
  return songs;
}

/// Songs on YouTube Music matching [query]. Needs no account.
Future<List<YtSong>> ytSearch(String query,
        {JsonPost post = httpJsonPost}) async =>
    parseYtSearch(
      _decode(
        await post(
          Uri.parse('$_origin/youtubei/v1/search?prettyPrint=false'),
          _webHeaders,
          jsonEncode({
            'context': _webClient,
            'query': query,
            // Songs only.
            'params': 'EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D',
          }),
        ),
      ),
    );

/// The songs of a radio queue.
List<YtSong> parseYtRadio(Map<dynamic, dynamic> json) {
  final songs = <YtSong>[];
  _walk(json, 'playlistPanelVideoRenderer', (item) {
    final videoId = item['videoId'];
    final title = _runs(item['title']);
    if (videoId is! String || title == null || title.isEmpty) return;
    // "Artists • Album • Year".
    final artists = (_runs(item['longBylineText']) ?? '').split(' • ').first;
    songs.add(
      (
        videoId: videoId,
        seconds: _seconds(_runs(item['lengthText'])),
        song: (
          label: artists.isEmpty ? title : '$artists - $title',
          guesses: [
            (
              title: title,
              artist: artists.split(RegExp(r',| & ')).first.trim()
            ),
          ],
        ),
      ),
    );
  });
  return songs;
}

/// The radio YouTube Music builds around one song: that song, then ones
/// like it. Needs no account.
Future<List<YtSong>> ytRadio(String videoId,
        {JsonPost post = httpJsonPost}) async =>
    parseYtRadio(
      _decode(
        await post(
          Uri.parse('$_origin/youtubei/v1/next?prettyPrint=false'),
          _webHeaders,
          jsonEncode({
            'context': _webClient,
            'videoId': videoId,
            'playlistId': 'RDAMVM$videoId',
            'isAudioOnly': true,
          }),
        ),
      ),
    );
