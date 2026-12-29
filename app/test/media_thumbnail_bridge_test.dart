import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/vault/media_thumbnail_bridge.dart';
import 'package:orbit/vault/thumbnail_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(thumbnailChannelName);
  late List<MethodCall> calls;
  late Future<Object?> Function(MethodCall call) handler;

  setUp(() {
    calls = <MethodCall>[];
    handler = (call) async => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return handler(call);
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('accepts only bounded loopback http(s) URLs', () {
    for (final url in const [
      'http://127.0.0.1:4321/stream/abc',
      'https://localhost:9/x',
      'http://[::1]:8080/x',
      'HTTP://LOCALHOST:123/file',
    ]) {
      expect(isLoopbackStreamUrl(url), isTrue, reason: url);
    }
    final longUrl = 'http://127.0.0.1:1/${'a' * maxThumbnailStreamUrlLength}';
    for (final url in [
      '',
      'http://example.com/x',
      'http://127.0.0.1.evil.com/x',
      'http://127.0.0.2:123/x',
      'http://user@127.0.0.1:123/x',
      'file:///etc/passwd',
      'ftp://127.0.0.1/x',
      'http://127.0.0.1:1/a b',
      'http://127.0.0.1:1/\n',
      longUrl,
    ]) {
      expect(isLoopbackStreamUrl(url), isFalse, reason: url);
    }
  });

  test('rejects non-loopback URLs without touching the platform channel',
      () async {
    final bridge = MediaThumbnailBridge();

    expect(await bridge.extractVideoFrame('http://example.com/x'), isNull);
    expect(await bridge.extractAudioArtwork('file:///etc/passwd'), isNull);
    expect(calls, isEmpty);
  });

  test('video thumbnail returns bounded jpeg bytes and average color',
      () async {
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
    handler = (call) async => <String, Object?>{
          'jpeg': jpeg,
          'color': <int>[10, 20, 30],
        };
    final bridge = MediaThumbnailBridge();
    final entry = await bridge.extractVideoFrame('http://127.0.0.1:4321/v');

    expect(entry, isNotNull);
    expect(entry!.jpegBytes, jpeg);
    expect(entry.color, const [10, 20, 30]);
    expect(calls, hasLength(1));
    expect(calls.single.method, 'videoThumbnail');
    expect(calls.single.arguments, <String, Object?>{
      'url': 'http://127.0.0.1:4321/v',
    });
  });

  test('audio artwork accepts list bytes and typed color arrays', () async {
    handler = (call) async => <String, Object?>{
          'jpeg': <int>[1, 2, 3, 4],
          'color': Int32List.fromList([5, 6, 7]),
        };
    final bridge = MediaThumbnailBridge();
    final entry = await bridge.extractAudioArtwork('http://localhost:99/a');

    expect(entry, isNotNull);
    expect(entry!.jpegBytes, const [1, 2, 3, 4]);
    expect(entry.color, const [5, 6, 7]);
    expect(calls.single.method, 'audioArtwork');
  });

  test('malformed native payloads read as null', () async {
    final bridge = MediaThumbnailBridge();
    final payloads = <Object?>[
      null,
      'not a map',
      <String, Object?>{},
      <String, Object?>{
        'jpeg': Uint8List(0),
        'color': <int>[1, 2, 3]
      },
      <String, Object?>{
        'jpeg': Uint8List.fromList([1, 2]),
        'color': <int>[1, 2],
      },
      <String, Object?>{
        'jpeg': Uint8List.fromList([1, 2]),
        'color': <int>[1, 2, 300],
      },
      <String, Object?>{
        'jpeg': 'nope',
        'color': <int>[1, 2, 3]
      },
      <String, Object?>{
        'jpeg': Uint8List(maxMediaThumbnailBytes + 1),
        'color': <int>[1, 2, 3],
      },
    ];
    for (final payload in payloads) {
      handler = (call) async => payload;
      expect(
        await bridge.extractVideoFrame('http://127.0.0.1:1/v'),
        isNull,
        reason: '$payload',
      );
    }
  });

  test('platform errors and timeouts read as null', () async {
    final bridge = MediaThumbnailBridge(
      timeout: const Duration(milliseconds: 40),
    );
    handler = (call) async => throw PlatformException(code: 'bad_url');
    expect(await bridge.extractVideoFrame('http://127.0.0.1:1/v'), isNull);

    handler = (call) async => throw MissingPluginException();
    expect(await bridge.extractAudioArtwork('http://127.0.0.1:1/a'), isNull);

    final pending = Completer<Object?>();
    handler = (call) => pending.future;
    final timedOut = await bridge.extractVideoFrame('http://127.0.0.1:1/slow');
    expect(timedOut, isNull);
    pending.complete(null);
  });

  test('default MediaThumbnailExtractor.extractImageThumbnail returns null',
      () async {
    final extractor = _DefaultExtractor();
    expect(
      await extractor.extractImageThumbnail(path: '/data/user/0/app/img.jpg'),
      isNull,
    );
    expect(
      await extractor.extractImageThumbnail(bytes: Uint8List.fromList([1, 2])),
      isNull,
    );
  });

  test('imageThumbnail sends path or bounded bytes over the channel', () async {
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);
    handler = (call) async => <String, Object?>{
          'jpeg': jpeg,
          'color': <int>[1, 2, 3],
        };
    final bridge = MediaThumbnailBridge();

    final fromPath =
        await bridge.extractImageThumbnail(path: '/app/cache/photo.jpg');
    expect(fromPath, isNotNull);
    expect(fromPath!.jpegBytes, jpeg);
    expect(calls.last.method, 'imageThumbnail');
    expect(calls.last.arguments, <String, Object?>{
      'path': '/app/cache/photo.jpg',
    });

    final sourceBytes = Uint8List.fromList([9, 8, 7]);
    final fromBytes = await bridge.extractImageThumbnail(bytes: sourceBytes);
    expect(fromBytes, isNotNull);
    expect(calls.last.method, 'imageThumbnail');
    expect(calls.last.arguments, <String, Object?>{'bytes': sourceBytes});
  });

  test('imageThumbnail rejects empty or oversized inputs without channel call',
      () async {
    final bridge = MediaThumbnailBridge();
    expect(await bridge.extractImageThumbnail(), isNull);
    expect(await bridge.extractImageThumbnail(path: ''), isNull);
    expect(await bridge.extractImageThumbnail(bytes: Uint8List(0)), isNull);
    expect(
      await bridge.extractImageThumbnail(
        bytes: Uint8List(maxImageThumbnailSourceBytes + 1),
      ),
      isNull,
    );
    expect(calls, isEmpty);
  });

  test('imageThumbnail handles platform errors and timeouts as null', () async {
    final bridge = MediaThumbnailBridge(
      timeout: const Duration(milliseconds: 40),
    );
    handler = (call) async => throw PlatformException(code: 'bad_path');
    expect(await bridge.extractImageThumbnail(path: '/outside/a.jpg'), isNull);

    final pending = Completer<Object?>();
    handler = (call) => pending.future;
    expect(
      await bridge.extractImageThumbnail(path: '/app/cache/slow.jpg'),
      isNull,
    );
    pending.complete(null);
  });
}

class _DefaultExtractor extends MediaThumbnailExtractor {
  @override
  Future<ThumbnailEntry?> extractVideoFrame(String url) async => null;

  @override
  Future<ThumbnailEntry?> extractAudioArtwork(String url) async => null;
}
