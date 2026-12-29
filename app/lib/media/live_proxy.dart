import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../vault/vault_service.dart';
import 'live_tv.dart';

final _uriAttribute = RegExp(r'URI="([^"]+)"');

/// Rewrites the addresses in an HLS playlist with [wrap], resolving them
/// against [base] first, so the player keeps asking the relay.
String rewritePlaylist(String body, Uri base, String Function(Uri) wrap) {
  String through(String address) {
    if (address.startsWith('data:')) return address;
    return wrap(base.resolve(address));
  }

  return const LineSplitter().convert(body).map((line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return line;
    if (trimmed.startsWith('#')) {
      return line.replaceAllMapped(
        _uriAttribute,
        (m) => 'URI="${through(m.group(1)!)}"',
      );
    }
    return through(trimmed);
  }).join('\n');
}

class _Session {
  _Session(this.headers, {this.file});

  final Map<String, String> headers;

  /// A file on this device served in place of a stream.
  final File? file;
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..idleTimeout = const Duration(seconds: 30);

  /// Asks for [url], following redirects by hand so the headers go along
  /// and the final address is known.
  Future<(HttpClientResponse, Uri)> get(Uri url, {String? range}) async {
    for (var hop = 0; hop < 6; hop++) {
      final request = await client.getUrl(url);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.userAgentHeader, LiveProxy.userAgent);
      headers.forEach(request.headers.set);
      if (range != null) request.headers.set(HttpHeaders.rangeHeader, range);
      final response =
          await request.close().timeout(const Duration(seconds: 30));
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (response.isRedirect && location != null) {
        await response.drain<void>();
        url = url.resolve(location);
        continue;
      }
      return (response, url);
    }
    throw const HttpException('Too many redirects');
  }
}

/// A relay on this device between the player and a live stream. The player
/// only opens addresses on the device itself, so the relay fetches the
/// stream with the headers its source asks for and points the addresses
/// inside HLS playlists back at itself.
class LiveProxy {
  static const userAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/126.0 Mobile Safari/537.36';
  static const _playlistLimit = 4 * 1024 * 1024;

  HttpServer? _server;
  Future<HttpServer>? _starting;
  final _sessions = <String, _Session>{};
  final _random = Random.secure();

  Future<HttpServer> _start() => _starting ??= () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        _server = server;
        server.listen((request) => unawaited(_serve(request)));
        return server;
      }();

  String _wrap(String token, Uri url, {String? name}) {
    final port = _server!.port;
    final address = base64Url.encode(utf8.encode('$url')).replaceAll('=', '');
    final last = name ??
        (url.pathSegments.lastOrNull ?? '')
            .replaceAll(RegExp('[^A-Za-z0-9._-]'), '');
    final file = last.isEmpty
        ? 'stream'
        : last.length > 60
            ? last.substring(last.length - 60)
            : last;
    return 'http://127.0.0.1:$port/$token/$address/$file';
  }

  static bool _isPlaylist(HttpClientResponse response, List<int> start) {
    final type = response.headers.contentType?.mimeType.toLowerCase() ?? '';
    if (type.contains('mpegurl')) return true;
    final head = utf8.decode(
      start.length > 16 ? start.sublist(0, 16) : start,
      allowMalformed: true,
    );
    return head.trimLeft().startsWith('#EXTM3U');
  }

  /// Opens [stream] and returns the address the player should use. Stopping
  /// the handle ends the relay for this stream.
  Future<MediaStreamHandle> open(LiveStream stream) async {
    final url = Uri.parse(stream.url);
    await _start();
    final token = List.generate(24, (_) => _random.nextInt(16))
        .map((n) => n.toRadixString(16))
        .join();
    final session = _Session(stream.headers);
    _sessions[token] = session;
    Future<void> stop() async {
      _sessions.remove(token);
      session.client.close(force: true);
    }

    try {
      // The player picks how to read a stream from the end of its address,
      // so look at what the stream is before naming it.
      final (response, _) = await session.get(url);
      if (response.statusCode >= 400) {
        await response.drain<void>();
        throw const LiveTvException(LiveTvProblem.offline);
      }
      final first = await response.first.timeout(const Duration(seconds: 30));
      final playlist = _isPlaylist(response, first);
      final type = response.headers.contentType?.mimeType.toLowerCase() ?? '';
      final named = stream.fileName?.replaceAll(RegExp('[^A-Za-z0-9._-]'), '');
      return MediaStreamHandle(
        url: _wrap(
          token,
          url,
          name: playlist
              ? 'index.m3u8'
              : named == null || named.isEmpty
                  ? null
                  : named,
        ),
        contentType: playlist
            ? 'application/vnd.apple.mpegurl'
            : type.startsWith('video/')
                ? type
                : 'video/mp2t',
        stop: stop,
      );
    } on Object {
      await stop();
      throw const LiveTvException(LiveTvProblem.offline);
    }
  }

  /// Serves a file on this device to the player.
  Future<MediaStreamHandle> openFile(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw const LiveTvException(LiveTvProblem.offline);
    }
    await _start();
    final token = List.generate(24, (_) => _random.nextInt(16))
        .map((n) => n.toRadixString(16))
        .join();
    final session = _Session(const {}, file: file);
    _sessions[token] = session;
    final name = path.split('/').last.replaceAll(RegExp('[^A-Za-z0-9._-]'), '');
    return MediaStreamHandle(
      url: 'http://127.0.0.1:${_server!.port}/$token/file/$name',
      contentType: 'video/mp4',
      stop: () async {
        _sessions.remove(token);
        session.client.close(force: true);
      },
    );
  }

  static final _range = RegExp(r'^bytes=(\d*)-(\d*)$');

  Future<void> _serveFile(HttpRequest request, File file) async {
    final reply = request.response;
    final length = await file.length();
    var start = 0;
    var end = length - 1;
    final asked = request.headers.value(HttpHeaders.rangeHeader);
    final match = asked == null ? null : _range.firstMatch(asked.trim());
    if (match != null) {
      final from = int.tryParse(match.group(1)!);
      final to = int.tryParse(match.group(2)!);
      if (from == null && to != null) {
        start = length - to < 0 ? 0 : length - to;
      } else {
        start = from ?? 0;
        if (to != null && to < end) end = to;
      }
      if (start > end || start >= length) {
        reply.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        reply.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$length');
        return;
      }
      reply.statusCode = HttpStatus.partialContent;
      reply.headers
          .set(HttpHeaders.contentRangeHeader, 'bytes $start-$end/$length');
    }
    reply.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
    reply.contentLength = end - start + 1;
    await reply.addStream(file.openRead(start, end + 1));
  }

  Future<void> _serve(HttpRequest request) async {
    final reply = request.response;
    try {
      final parts = request.uri.pathSegments;
      final session = parts.length < 3 ? null : _sessions[parts[0]];
      if (request.method != 'GET' || session == null) {
        reply.statusCode = HttpStatus.forbidden;
        return;
      }
      final file = session.file;
      if (file != null) {
        await _serveFile(request, file);
        return;
      }
      final target = Uri.parse(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (target.scheme != 'http' && target.scheme != 'https') {
        reply.statusCode = HttpStatus.badRequest;
        return;
      }
      final (upstream, landed) = await session.get(
        target,
        range: request.headers.value(HttpHeaders.rangeHeader),
      );
      reply.statusCode = upstream.statusCode;
      final body = StreamIterator(upstream);
      final first = await body.moveNext() ? body.current : const <int>[];
      if (upstream.statusCode < 300 && _isPlaylist(upstream, first)) {
        final bytes = BytesBuilder(copy: false)..add(first);
        while (await body.moveNext()) {
          bytes.add(body.current);
          if (bytes.length > _playlistLimit) {
            throw const HttpException('Playlist too large');
          }
        }
        final text = rewritePlaylist(
          utf8.decode(bytes.takeBytes(), allowMalformed: true),
          landed,
          (url) => _wrap(parts[0], url),
        );
        reply.headers.contentType =
            ContentType('application', 'vnd.apple.mpegurl', charset: 'utf-8');
        reply.add(utf8.encode(text));
        return;
      }
      for (final name in const [
        HttpHeaders.contentTypeHeader,
        HttpHeaders.contentRangeHeader,
        HttpHeaders.acceptRangesHeader,
      ]) {
        final value = upstream.headers.value(name);
        if (value != null) reply.headers.set(name, value);
      }
      if (upstream.contentLength >= 0) {
        reply.contentLength = upstream.contentLength;
      }
      reply.add(first);
      while (await body.moveNext()) {
        reply.add(body.current);
        await reply.flush();
      }
    } on Object {
      // The player went away, or the stream did; the player reports it.
      try {
        reply.statusCode = HttpStatus.badGateway;
      } on Object {
        // The answer had already started.
      }
    } finally {
      try {
        await reply.close();
      } on Object {
        // Already closed by the other side.
      }
    }
  }

  Future<void> close() async {
    for (final session in _sessions.values) {
      session.client.close(force: true);
    }
    _sessions.clear();
    await _server?.close(force: true);
    _server = null;
    _starting = null;
  }
}
