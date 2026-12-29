import 'package:flutter/services.dart';

import 'thumbnail_cache.dart';

const String thumbnailChannelName = 'orbit/thumbnails';
const int maxThumbnailStreamUrlLength = 2048;
const int maxMediaThumbnailBytes = 512 * 1024;
const int maxImageThumbnailSourceBytes = 16 * 1024 * 1024;
const Duration defaultMediaThumbnailTimeout = Duration(seconds: 10);

const Set<String> _loopbackHosts = {'127.0.0.1', 'localhost', '::1'};

/// True when [url] is a bounded http(s) URL for a local loopback stream.
bool isLoopbackStreamUrl(String url) {
  if (url.isEmpty || url.length > maxThumbnailStreamUrlLength) return false;
  if (url.codeUnits.any((code) => code <= 0x20 || code == 0x7f)) return false;
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  if (uri.userInfo.isNotEmpty) return false;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return false;
  final host = uri.host.toLowerCase();
  return _loopbackHosts.contains(host);
}

/// Native media thumbnail extraction over a loopback file stream.
abstract class MediaThumbnailExtractor {
  Future<ThumbnailEntry?> extractVideoFrame(String url);

  Future<ThumbnailEntry?> extractAudioArtwork(String url);

  Future<ThumbnailEntry?> extractImageThumbnail({
    String? path,
    Uint8List? bytes,
  }) async =>
      null;
}

/// Turns the native map payload into a bounded [ThumbnailEntry].
ThumbnailEntry? parseThumbnailPayload(Object? payload) {
  if (payload is! Map) return null;
  final rawJpeg = payload['jpeg'];
  final Uint8List jpeg;
  if (rawJpeg is Uint8List) {
    jpeg = rawJpeg;
  } else if (rawJpeg is List) {
    if (rawJpeg.isEmpty || rawJpeg.length > maxMediaThumbnailBytes) {
      return null;
    }
    jpeg = Uint8List(rawJpeg.length);
    for (var index = 0; index < rawJpeg.length; index++) {
      final value = rawJpeg[index];
      if (value is! int || value < 0 || value > 255) return null;
      jpeg[index] = value;
    }
  } else {
    return null;
  }
  if (jpeg.isEmpty || jpeg.length > maxMediaThumbnailBytes) return null;
  final rawColor = payload['color'];
  if (rawColor is! List || rawColor.length != 3) return null;
  final color = <int>[];
  for (final value in rawColor) {
    if (value is! int || value < 0 || value > 255) return null;
    color.add(value);
  }
  return ThumbnailEntry(color: color, jpegBytes: jpeg);
}

class MediaThumbnailBridge implements MediaThumbnailExtractor {
  MediaThumbnailBridge({
    MethodChannel? channel,
    this.timeout = defaultMediaThumbnailTimeout,
  }) : _channel = channel ?? const MethodChannel(thumbnailChannelName);

  final MethodChannel _channel;
  final Duration timeout;

  @override
  Future<ThumbnailEntry?> extractVideoFrame(String url) =>
      _extract('videoThumbnail', url);

  @override
  Future<ThumbnailEntry?> extractAudioArtwork(String url) =>
      _extract('audioArtwork', url);

  @override
  Future<ThumbnailEntry?> extractImageThumbnail({
    String? path,
    Uint8List? bytes,
  }) async {
    final Map<String, Object?> args;
    if (path != null && path.isNotEmpty) {
      args = <String, Object?>{'path': path};
    } else if (bytes != null &&
        bytes.isNotEmpty &&
        bytes.length <= maxImageThumbnailSourceBytes) {
      args = <String, Object?>{'bytes': bytes};
    } else {
      return null;
    }
    try {
      final payload = await _channel
          .invokeMethod<Object?>('imageThumbnail', args)
          .timeout(timeout);
      return parseThumbnailPayload(payload);
    } on Object {
      return null;
    }
  }

  Future<ThumbnailEntry?> _extract(String method, String url) async {
    if (!isLoopbackStreamUrl(url)) return null;
    try {
      final payload = await _channel.invokeMethod<Object?>(
          method, <String, Object?>{'url': url}).timeout(timeout);
      return parseThumbnailPayload(payload);
    } on Object {
      return null;
    }
  }
}
