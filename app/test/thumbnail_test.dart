import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_crypto/block_cipher.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/ui/components.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/thumbnail_cache.dart';
import 'package:orbit/vault/thumbnail_generator.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:path/path.dart' as p;

import 'ui_harness.dart';

const _nodeId = '0123456789abcdef0123456789abcdef';

bool _containsBytes(List<int> haystack, List<int> needle) {
  for (var start = 0; start + needle.length <= haystack.length; start++) {
    var matches = true;
    for (var offset = 0; offset < needle.length; offset++) {
      if (haystack[start + offset] != needle[offset]) {
        matches = false;
        break;
      }
    }
    if (matches) return true;
  }
  return false;
}

Uint8List _jpegLikePayload() => Uint8List.fromList([
      0xFF,
      0xD8,
      0xFF,
      0xE0,
      0x00,
      0x10,
      ...utf8.encode('JFIF'),
      0x00,
      0x01,
      0x01,
      ...List<int>.generate(64, (index) => (index * 7) % 256),
    ]);

Uint8List _jpegBytesWithSize(int width, int height) {
  int high(int value) => (value >> 8) & 0xFF;
  int low(int value) => value & 0xFF;
  return Uint8List.fromList([
    0xFF,
    0xD8,
    0xFF,
    0xE0,
    0x00,
    0x10,
    ...utf8.encode('JFIF'),
    0x00,
    0x01,
    0x01,
    0x00,
    0x00,
    0x01,
    0x00,
    0x01,
    0x00,
    0x00,
    0xFF,
    0xC0,
    0x00,
    0x0B,
    0x08,
    high(height),
    low(height),
    high(width),
    low(width),
    0x01,
    0x01,
    0x11,
    0x00,
  ]);
}

Future<Uint8List> _encodedImageBytes(
  ui.ImageByteFormat format, {
  int width = 8,
  int height = 8,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..color = const ui.Color(0xFF3366CC);
  canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), paint);
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  try {
    final data = await image.toByteData(format: format);
    if (data == null) throw StateError('image encode failed');
    return Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  } finally {
    image.dispose();
    picture.dispose();
  }
}

class _Harness {
  const _Harness({
    required this.root,
    required this.appDirectory,
    required this.dataDirectory,
    required this.db,
    required this.gateway,
    required this.session,
    required this.service,
  });

  final Directory root;
  final Directory appDirectory;
  final Directory dataDirectory;
  final OrbitDatabase db;
  final LocalGateway gateway;
  final VaultSession session;
  final VaultService service;
}

Future<_Harness> _harness() async {
  final root = Directory.systemTemp.createTempSync('orbit-thumb-');
  addTearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  final appDirectory = Directory(p.join(root.path, 'app-support'))
    ..createSync(recursive: true);
  final dataDirectory = Directory(p.join(root.path, 'demo'))
    ..createSync(recursive: true);
  final gateway = await LocalGateway.open(dataDirectory);
  final metadataGateway = LocalMetadataGateway(dataDirectory);
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final session = VaultSession.fromMasterKey(
    Uint8List.fromList(List<int>.generate(32, (index) => index + 1)),
  );
  var tick = 0;
  HybridClock clock() {
    tick++;
    return HybridClock(
      physicalMillis: 1700000000000 + tick,
      counter: tick,
      deviceId: 'device-test',
    );
  }

  return _Harness(
    root: root,
    appDirectory: appDirectory,
    dataDirectory: dataDirectory,
    db: db,
    gateway: gateway,
    session: session,
    service: VaultService(
      db: db,
      gateway: gateway,
      metadataGateway: metadataGateway,
      session: session,
      clockFactory: clock,
      appDirectory: appDirectory,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('thumbnail cache', () {
    late Directory root;
    late ThumbnailCache cache;

    setUp(() {
      root = Directory.systemTemp.createTempSync('orbit-thumb-cache-');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });
      cache = ThumbnailCache(
        root,
        Uint8List.fromList(List<int>.generate(32, (index) => index + 9)),
      );
    });

    test('put and get round trip the color and jpeg bytes', () async {
      final jpeg = _jpegLikePayload();

      await cache.put(_nodeId, jpeg, const [12, 34, 56]);

      final entry = await cache.get(_nodeId);
      expect(entry, isNotNull);
      expect(entry!.color, [12, 34, 56]);
      expect(entry.jpegBytes, jpeg);

      final stored = File(
        p.join(root.path, 'cache', 'thumbs', '$_nodeId.thumb'),
      );
      expect(stored.existsSync(), isTrue);
      final storedBytes = stored.readAsBytesSync();
      expect(_containsBytes(storedBytes, utf8.encode('JFIF')), isFalse);
      expect(storedBytes.length, greaterThan(jpeg.length + 24 + 16));
    });

    test('a tampered thumb file reads as a miss', () async {
      await cache.put(_nodeId, _jpegLikePayload(), const [1, 2, 3]);
      expect(cache.peek(_nodeId), isNull);
      final file = cache.fileFor(_nodeId);
      final stored = file.readAsBytesSync();
      stored[stored.length - 1] ^= 0xFF;
      file.writeAsBytesSync(stored, flush: true);

      expect(await cache.get(_nodeId), isNull);
    });

    test('cacheInMemory warms RAM for peek and respects fingerprints',
        () async {
      final jpeg = _jpegBytesWithSize(32, 16);
      await cache.put(
        _nodeId,
        jpeg,
        const [10, 20, 30],
        fingerprint: 'fp-1',
        cacheInMemory: true,
      );

      final hit = cache.peek(_nodeId, fingerprint: 'fp-1');
      expect(hit, isNotNull);
      expect(hit!.jpegBytes, jpeg);
      expect(hit.color, [10, 20, 30]);
      expect(hit.aspectRatio, closeTo(2.0, 0.001));
      // Subsequent access returns the cached value.
      expect(hit.aspectRatio, closeTo(2.0, 0.001));
      expect(cache.peek(_nodeId, fingerprint: 'fp-2'), isNull);
      expect(cache.peek('not-a-node-id'), isNull);

      final noSof = ThumbnailEntry(
        color: const [0, 0, 0],
        jpegBytes: Uint8List.fromList([1, 2, 3]),
      );
      expect(noSof.aspectRatio, 1.0);
    });

    test('invalid node ids throw ArgumentError', () async {
      const badIds = [
        '',
        'abc',
        '../secret',
        '0123456789ABCDEF0123456789ABCDEF',
        '0123456789abcdef0123456789abcdeg',
      ];
      for (final badId in badIds) {
        await expectLater(
          cache.put(badId, _jpegLikePayload(), const [0, 0, 0]),
          throwsArgumentError,
        );
        await expectLater(cache.get(badId), throwsArgumentError);
      }
    });

    test('delete removes the file and stays quiet when it is gone', () async {
      await cache.put(_nodeId, _jpegLikePayload(), const [9, 9, 9]);
      expect(cache.fileFor(_nodeId).existsSync(), isTrue);

      await cache.delete(_nodeId);

      expect(cache.fileFor(_nodeId).existsSync(), isFalse);
      expect(await cache.get(_nodeId), isNull);
      await cache.delete(_nodeId);
    });

    test('concurrent get and delete cannot resurrect a deleted entry',
        () async {
      final jpeg = _jpegLikePayload();
      await cache.put(_nodeId, jpeg, const [1, 2, 3]);
      expect(cache.peek(_nodeId), isNull);

      Future<void>? deleteFuture;
      late final ThumbnailCache racing;
      racing = ThumbnailCache(
        root,
        Uint8List.fromList(List<int>.generate(32, (index) => index + 9)),
        cipher: _HookBlockCipher(
          defaultBlockCipher,
          onOpen: () {
            deleteFuture = racing.delete(_nodeId);
          },
        ),
      );

      final entry = await racing.get(_nodeId);
      await deleteFuture;

      expect(entry, isNull);
      expect(racing.peek(_nodeId), isNull);
      expect(racing.fileFor(_nodeId).existsSync(), isFalse);
    });

    test('concurrent put and delete cannot recreate a deleted file', () async {
      Future<void>? deleteFuture;
      late final ThumbnailCache racing;
      racing = ThumbnailCache(
        root,
        Uint8List.fromList(List<int>.generate(32, (index) => index + 9)),
        cipher: _HookBlockCipher(
          defaultBlockCipher,
          onSeal: () {
            deleteFuture = racing.delete(_nodeId);
          },
        ),
      );

      await racing.put(
        _nodeId,
        _jpegLikePayload(),
        const [4, 5, 6],
        cacheInMemory: true,
      );
      await deleteFuture;

      expect(racing.peek(_nodeId), isNull);
      expect(racing.fileFor(_nodeId).existsSync(), isFalse);
    });

    test('average color of a known 2x2 image samples the first pixel', () {
      final rgba = Uint8List.fromList([
        255, 0, 0, 255, //
        0, 255, 0, 255,
        0, 0, 255, 255,
        255, 255, 255, 255,
      ]);

      expect(averageColorOf(rgba, 2, 2), [255, 0, 0]);
    });

    test('average color samples every 16th pixel', () {
      final rgba = Uint8List.fromList([
        for (var pixel = 0; pixel < 32; pixel++) ...[
          if (pixel == 0) 255 else 0,
          if (pixel == 16) 255 else 0,
          0,
          255,
        ],
      ]);

      expect(averageColorOf(rgba, 32, 1), [127, 127, 0]);
    });

    test('heic and heif count as image names', () {
      expect(isThumbnailImageName('photo.heic'), isTrue);
      expect(isThumbnailImageName('photo.HEIF'), isTrue);
    });

    test('jpeg aspect ratio reads the frame size from the header', () {
      expect(jpegAspectRatio(_jpegBytesWithSize(16, 8)), closeTo(2.0, 0.001));
      expect(jpegAspectRatio(_jpegBytesWithSize(8, 16)), closeTo(0.5, 0.001));
    });

    test('jpeg aspect ratio is null for garbage and truncated bytes', () {
      expect(jpegAspectRatio(Uint8List.fromList([1, 2, 3])), isNull);
      expect(jpegAspectRatio(Uint8List(0)), isNull);
      expect(
        jpegAspectRatio(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xC0, 0x00])),
        isNull,
      );
      final truncated = _jpegBytesWithSize(16, 8).sublist(0, 12);
      expect(jpegAspectRatio(truncated), isNull);
    });
  });

  group('vault service thumbnails', () {
    test('makes a jpeg from a tiny png and then serves the cache', () async {
      final harness = await _harness();
      expect(harness.service.thumbnailCache, isNotNull);
      final png = await _encodedImageBytes(ui.ImageByteFormat.png);
      final nodeId = await harness.service.importFile(null, 'tiny.png', png);

      final first = await harness.service.thumbnailFor(nodeId);

      expect(first, isNotNull);
      expect(first!.length, greaterThan(2));
      expect(first[0], 0xFF);
      expect(first[1], 0xD8);
      final cacheFile = File(
        p.join(
          harness.appDirectory.path,
          'orbit',
          harness.session.vaultId,
          'cache',
          'thumbs',
          '$nodeId.thumb',
        ),
      );
      expect(cacheFile.existsSync(), isTrue);
      expect(
        _containsBytes(cacheFile.readAsBytesSync(), utf8.encode('JFIF')),
        isFalse,
      );

      final noteId = await harness.service.importFile(
        null,
        'note.txt',
        utf8.encode('hello'),
      );
      final noteThumb = await harness.service.thumbnailFor(noteId);
      expect(noteThumb, isNotNull);
      expect(noteThumb!.length, greaterThan(2));
      expect(noteThumb[0], 0xFF);
      expect(noteThumb[1], 0xD8);
      final noteCache = harness.service.thumbnailCache!.fileFor(noteId);
      expect(noteCache.existsSync(), isTrue);
      expect(
        _containsBytes(noteCache.readAsBytesSync(), utf8.encode('JFIF')),
        isFalse,
      );

      final parts = Directory(
        p.join(harness.dataDirectory.path, 'gateway', 'parts'),
      );
      for (final file in parts.listSync().whereType<File>()) {
        file.deleteSync();
      }
      expect(await harness.service.thumbnailFor(nodeId), first);
      expect(harness.service.peekThumbnail(nodeId), isNotNull);
      final syncFuture = harness.service.thumbnailEntryFor(nodeId);
      expect(syncFuture, isA<SynchronousFuture<ThumbnailEntry?>>());
      expect((await syncFuture)?.jpegBytes, first);

      await harness.service.delete(nodeId);
      expect(cacheFile.existsSync(), isFalse);
      expect(harness.service.peekThumbnail(nodeId), isNull);
    });

    test('an unknown node has no thumbnail', () async {
      final harness = await _harness();

      expect(
        await harness.service.thumbnailFor('f' * 32),
        isNull,
      );
    });

    test('corrupt images and unknown binaries still get generated covers',
        () async {
      final harness = await _harness();
      final brokenId = await harness.service.importFile(
        null,
        'broken.png',
        [1, 2, 3, 4],
      );
      final broken = await harness.service.thumbnailFor(brokenId);
      expect(broken, isNotNull);
      expect(broken![0], 0xFF);
      expect(broken[1], 0xD8);
      expect(
        harness.service.thumbnailCache!.fileFor(brokenId).existsSync(),
        isTrue,
      );

      final binaryId = await harness.service.importFile(
        null,
        'blob.bin',
        [9, 8, 7, 6],
      );
      final parts = Directory(
        p.join(harness.dataDirectory.path, 'gateway', 'parts'),
      );
      for (final file in parts.listSync().whereType<File>()) {
        file.deleteSync();
      }
      final binary = await harness.service.thumbnailFor(binaryId);
      expect(binary, isNotNull);
      expect(binary![0], 0xFF);
      expect(binary[1], 0xD8);
    });
  });

  group('thumbnail widget', () {
    testWidgets('shows the placeholder tile first, then the image',
        (tester) async {
      // MemoryImage sniffs the codec, so PNG bytes prove decoding here.
      // The service test above proves the cached bytes are real JPEG.
      final jpeg = await tester.runAsync<Uint8List>(
        () => _encodedImageBytes(ui.ImageByteFormat.png),
      );
      expect(jpeg, isNotNull);
      final completer = Completer<ThumbnailEntry?>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ThumbnailImage(
              nodeId: _nodeId,
              name: 'photo.png',
              loadThumbnail: (_) => completer.future,
            ),
          ),
        ),
      );

      expect(find.byType(TypeTile), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('photo.png'), findsOneWidget);
      semantics.dispose();

      completer.complete(
        ThumbnailEntry(color: const [51, 102, 204], jpegBytes: jpeg!),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Image), findsOneWidget);
      expect(find.byType(TypeTile), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a row at 200 percent text does not overflow', (tester) async {
      final jpeg = await tester.runAsync<Uint8List>(
        () => _encodedImageBytes(ui.ImageByteFormat.png),
      );
      expect(jpeg, isNotNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: Row(
                  children: [
                    ThumbnailImage(
                      nodeId: _nodeId,
                      name: 'a very long photo file name.png',
                      loadThumbnail: (_) async => ThumbnailEntry(
                        color: const [51, 102, 204],
                        jpegBytes: jpeg!,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'a very long photo file name.png',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Image), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('library and recent rows show the thumbnail image',
        (tester) async {
      final app = await startUi(tester);
      final png = await tester.runAsync<Uint8List>(
        () => _encodedImageBytes(ui.ImageByteFormat.png),
      );
      expect(png, isNotNull);
      final photo = await app.service.importFile(null, 'tiny.png', png!);
      // Codec work needs the real event loop in a widget test. Warming the
      // cache here leaves the rows to prove the cache-hit display path,
      // which the service test above covers for generation.
      final warmed = await tester.runAsync<Uint8List?>(
        () => app.service.thumbnailFor(photo),
      );
      expect(warmed, isNotNull);
      expect(warmed![0], 0xFF);
      expect(warmed[1], 0xD8);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('category-images')));
      await tester.pumpAndSettle();
      final row = find.byKey(ValueKey('category-item-$photo'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.byType(Image)),
        findsOneWidget,
      );

      await openRecentTab(tester);
      await tester.pumpAndSettle();

      final recent = find.byKey(ValueKey('recent-file-$photo'));
      expect(recent, findsOneWidget);
      expect(
        find.descendant(of: recent, matching: find.byType(Image)),
        findsOneWidget,
      );

      await stopUi(tester);
    });

    test('rename invalidates an in-flight thumbnail before it warms the cache',
        () async {
      final harness = await _harness();
      final staleJpeg = _jpegBytesWithSize(8, 8);
      final freshJpeg = _jpegBytesWithSize(16, 16);
      final entered = Completer<void>();
      final gate = Completer<void>();
      final generator = _GatedThumbnailGenerator(
        staleEntry: ThumbnailEntry(
          color: const [1, 2, 3],
          jpegBytes: staleJpeg,
        ),
        freshEntry: ThumbnailEntry(
          color: const [4, 5, 6],
          jpegBytes: freshJpeg,
        ),
        entered: entered,
        gate: gate,
      );
      final service = VaultService(
        db: harness.db,
        gateway: harness.gateway,
        metadataGateway: LocalMetadataGateway(harness.dataDirectory),
        session: harness.session,
        clockFactory: () => const HybridClock(
          physicalMillis: 1700000001000,
          counter: 1,
          deviceId: 'thumb-race-test',
        ),
        appDirectory: harness.appDirectory,
        thumbnailGenerator: generator,
      );
      final nodeId = await service.importFile(null, 'photo.png', [1, 2, 3, 4]);

      final firstFuture = service.thumbnailEntryFor(nodeId);
      await entered.future;
      await service.rename(nodeId, 'renamed.png');
      gate.complete();

      expect(await firstFuture, isNull);
      expect(service.peekThumbnail(nodeId), isNull);

      final fresh = await service.thumbnailEntryFor(nodeId);
      expect(fresh, isNotNull);
      expect(fresh!.color, [4, 5, 6]);
      expect(fresh.jpegBytes, freshJpeg);
      expect(generator.generatedNames, ['photo.png', 'renamed.png']);
    });
  });
}

class _GatedThumbnailGenerator extends ThumbnailGenerator {
  _GatedThumbnailGenerator({
    required this.staleEntry,
    required this.freshEntry,
    required this.entered,
    required this.gate,
  });

  final ThumbnailEntry staleEntry;
  final ThumbnailEntry freshEntry;
  final Completer<void> entered;
  Completer<void>? gate;
  final List<String> generatedNames = [];

  @override
  Future<ThumbnailEntry?> generate(ThumbnailRequest request) async {
    generatedNames.add(request.name);
    final currentGate = gate;
    if (currentGate != null) {
      gate = null;
      if (!entered.isCompleted) entered.complete();
      await currentGate.future;
      return staleEntry;
    }
    return freshEntry;
  }
}

class _HookBlockCipher implements BlockCipher {
  const _HookBlockCipher(
    this._inner, {
    this.onSeal,
    this.onOpen,
  });

  final BlockCipher _inner;
  final void Function()? onSeal;
  final void Function()? onOpen;

  @override
  String get name => _inner.name;

  @override
  Uint8List seal({
    required List<int> key,
    required List<int> nonce,
    required List<int> aad,
    required List<int> plaintext,
    List<int> prefix = const <int>[],
  }) {
    onSeal?.call();
    return _inner.seal(
      key: key,
      nonce: nonce,
      aad: aad,
      plaintext: plaintext,
      prefix: prefix,
    );
  }

  @override
  Uint8List open({
    required List<int> key,
    required List<int> nonce,
    required List<int> aad,
    required List<int> ciphertext,
  }) {
    onOpen?.call();
    return _inner.open(
      key: key,
      nonce: nonce,
      aad: aad,
      ciphertext: ciphertext,
    );
  }
}
