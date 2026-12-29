import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../vault/vault_service.dart';

/// A file that arrives in pieces and can be read from any place.
abstract class RangeSource {
  int get length;
  String get name;

  /// The bytes from [start] up to, not including, [end].
  Stream<List<int>> read(int start, int end);
  Future<void> close();
}

String _typeOf(String name) {
  final dot = name.lastIndexOf('.');
  return switch (dot < 0 ? '' : name.substring(dot + 1).toLowerCase()) {
    'mkv' => 'video/x-matroska',
    'mp4' || 'm4v' || 'mov' => 'video/mp4',
    'webm' => 'video/webm',
    'avi' => 'video/x-msvideo',
    'ts' || 'm2ts' => 'video/mp2t',
    'mp3' => 'audio/mpeg',
    'flac' => 'audio/flac',
    'm4a' || 'aac' => 'audio/mp4',
    'ogg' || 'opus' => 'audio/ogg',
    'wav' => 'audio/wav',
    _ => 'application/octet-stream',
  };
}

/// Gives the player a [RangeSource] as an address on the device itself,
/// behind a random token, answering range requests so it can seek.
Future<MediaStreamHandle> serveRange(RangeSource source) async {
  final random = Random.secure();
  final token = [
    for (var i = 0; i < 24; i++) random.nextInt(36).toRadixString(36),
  ].join();
  final type = _typeOf(source.name);
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final reply = request.response;
    try {
      final parts = request.uri.pathSegments;
      if (parts.isEmpty || parts.first != token) {
        reply.statusCode = HttpStatus.notFound;
        return;
      }
      final length = source.length;
      var start = 0;
      var end = length;
      final range = RegExp(r'^bytes=(\d*)-(\d*)$')
          .firstMatch(request.headers.value(HttpHeaders.rangeHeader) ?? '');
      if (range != null) {
        final from = int.tryParse(range.group(1)!);
        final to = int.tryParse(range.group(2)!);
        if (from == null && to != null) {
          start = max(0, length - to);
        } else if (from != null) {
          start = from;
          if (to != null) end = min(length, to + 1);
        }
        if (start >= end) {
          reply.statusCode = HttpStatus.requestedRangeNotSatisfiable;
          reply.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$length');
          return;
        }
        reply.statusCode = HttpStatus.partialContent;
        reply.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-${end - 1}/$length',
        );
      }
      reply.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
      reply.headers.set(HttpHeaders.contentTypeHeader, type);
      reply.contentLength = end - start;
      if (request.method == 'HEAD') return;
      await reply.addStream(source.read(start, end));
    } on Object {
      // The player went away, or the pieces stopped coming; the player
      // reports it.
    } finally {
      try {
        await reply.close();
      } on Object {
        // Already closed by the other side.
      }
    }
  });
  return MediaStreamHandle(
    url: 'http://127.0.0.1:${server.port}/$token/stream',
    contentType: type,
    stop: () async {
      await server.close(force: true);
      await source.close();
    },
  );
}
