import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/media_thumbnail_bridge.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/thumbnail_cache.dart';
import 'package:orbit/vault/thumbnail_generator.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:path/path.dart' as p;

ThumbnailEntry _entry({int color = 1}) => ThumbnailEntry(
      color: [color, color, color],
      jpegBytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, color]),
    );

void _expectJpegCover(ThumbnailEntry? entry) {
  expect(entry, isNotNull);
  expect(entry!.color, hasLength(3));
  for (final channel in entry.color) {
    expect(channel, inInclusiveRange(0, 255));
  }
  expect(entry.color, isNot(const [0, 0, 0]));
  expect(entry.jpegBytes.length, greaterThan(16));
  expect(entry.jpegBytes[0], 0xFF);
  expect(entry.jpegBytes[1], 0xD8);
  final decoded = img.decodeJpg(entry.jpegBytes);
  expect(decoded, isNotNull);
  expect(decoded!.width, thumbnailTargetSize);
  expect(decoded.height, thumbnailTargetSize);
}

Future<void> _waitFor(bool Function() condition) async {
  for (var attempt = 0; attempt < 1000; attempt++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  fail('condition was not met in time');
}

class _FakeMedia extends MediaThumbnailExtractor {
  _FakeMedia({
    this.video,
    this.audio,
    this.image,
    this.videoHandler,
    this.imageHandler,
  });

  ThumbnailEntry? video;
  ThumbnailEntry? audio;
  ThumbnailEntry? image;
  Future<ThumbnailEntry?> Function(String url)? videoHandler;
  Future<ThumbnailEntry?> Function({String? path, Uint8List? bytes})?
      imageHandler;
  final List<String> videoUrls = [];
  final List<String> audioUrls = [];
  final List<String?> imagePaths = [];
  final List<Uint8List?> imageBytesList = [];

  @override
  Future<ThumbnailEntry?> extractVideoFrame(String url) {
    videoUrls.add(url);
    return videoHandler != null ? videoHandler!(url) : Future.value(video);
  }

  @override
  Future<ThumbnailEntry?> extractAudioArtwork(String url) {
    audioUrls.add(url);
    return Future.value(audio);
  }

  @override
  Future<ThumbnailEntry?> extractImageThumbnail({
    String? path,
    Uint8List? bytes,
  }) {
    imagePaths.add(path);
    imageBytesList.add(bytes);
    return imageHandler != null
        ? imageHandler!(path: path, bytes: bytes)
        : Future.value(image);
  }
}

class _FakePdfRenderer implements PdfThumbnailRenderer {
  _FakePdfRenderer({this.result, this.error});

  ThumbnailEntry? result;
  Object? error;
  final List<Uint8List> renderedBytes = [];
  final List<String> names = [];

  @override
  Future<ThumbnailEntry?> render(Uint8List bytes, String name) async {
    renderedBytes.add(bytes);
    names.add(name);
    if (error != null) throw error!;
    return result;
  }
}

class _StreamTracker {
  int stops = 0;

  Future<ThumbnailMediaStream> open() async {
    return ThumbnailMediaStream(
      url: 'http://127.0.0.1:4321/stream/file',
      stop: () async {
        stops++;
      },
    );
  }
}

ThumbnailRequest _request({
  String nodeId = 'node-a',
  required String name,
  String versionId = 'v1',
  int size = 32,
  Future<Uint8List> Function()? readBytes,
  Future<ThumbnailMediaStream> Function()? openStream,
}) {
  return ThumbnailRequest(
    nodeId: nodeId,
    name: name,
    versionId: versionId,
    size: size,
    readBytes: readBytes ?? () async => Uint8List.fromList([1, 2, 3, 4]),
    openStream: openStream ??
        () async => ThumbnailMediaStream(
              url: 'http://127.0.0.1:1/x',
              stop: () async {},
            ),
  );
}

ThumbnailGenerator _generator({
  MediaThumbnailExtractor? mediaExtractor,
  ThumbnailImageDecoder? imageDecoder,
  PdfThumbnailRenderer? pdfRenderer,
  ThumbnailTaskRunner? taskRunner,
  int maxSourceBytes = maxThumbnailSourceBytes,
  int maxConcurrency = 2,
}) {
  return ThumbnailGenerator(
    mediaExtractor: mediaExtractor,
    imageDecoder: imageDecoder,
    pdfRenderer: pdfRenderer,
    taskRunner: taskRunner ?? runThumbnailTaskInline,
    maxSourceBytes: maxSourceBytes,
    maxConcurrency: maxConcurrency,
  );
}

Uint8List _zipBytes(Map<String, List<int>> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    archive.add(ArchiveFile.bytes(entry.key, entry.value));
  }
  return ZipEncoder().encodeBytes(archive);
}

class _VaultHarness {
  const _VaultHarness({
    required this.appDirectory,
    required this.dataDirectory,
    required this.db,
    required this.session,
    required this.service,
  });

  final Directory appDirectory;
  final Directory dataDirectory;
  final OrbitDatabase db;
  final VaultSession session;
  final VaultService service;
}

Future<_VaultHarness> _vaultHarness(ThumbnailGenerator generator) async {
  final root = Directory.systemTemp.createTempSync('orbit-thumbgen-');
  addTearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  final appDirectory = Directory(p.join(root.path, 'app'))
    ..createSync(recursive: true);
  final dataDirectory = Directory(p.join(root.path, 'data'))
    ..createSync(recursive: true);
  final gateway = await LocalGateway.open(dataDirectory);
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
      deviceId: 'thumbgen-test',
    );
  }

  final service = VaultService(
    db: db,
    gateway: gateway,
    metadataGateway: LocalMetadataGateway(dataDirectory),
    session: session,
    clockFactory: clock,
    appDirectory: appDirectory,
    thumbnailGenerator: generator,
  );
  return _VaultHarness(
    appDirectory: appDirectory,
    dataDirectory: dataDirectory,
    db: db,
    session: session,
    service: service,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('thumbnail kinds', () {
    test('classifies images, media, pdf, archives, documents, and others', () {
      expect(thumbnailKindForName('photo.heic'), ThumbnailKind.image);
      expect(thumbnailKindForName('photo.HEIF'), ThumbnailKind.image);
      expect(thumbnailKindForName('clip.mp4'), ThumbnailKind.video);
      expect(thumbnailKindForName('track.mp3'), ThumbnailKind.audio);
      expect(thumbnailKindForName('doc.pdf'), ThumbnailKind.pdf);
      expect(thumbnailKindForName('bundle.zip'), ThumbnailKind.archive);
      expect(thumbnailKindForName('bundle.tar.gz'), ThumbnailKind.archive);
      expect(thumbnailKindForName('notes.txt'), ThumbnailKind.document);
      expect(thumbnailKindForName('report.docx'), ThumbnailKind.document);
      expect(thumbnailKindForName('.env'), ThumbnailKind.document);
      expect(thumbnailKindForName('data.bin'), ThumbnailKind.other);
      expect(isZipArchiveName('bundle.zip'), isTrue);
      expect(isZipArchiveName('bundle.tar'), isFalse);
      expect(isThumbnailImageName('photo.heic'), isTrue);
    });
  });

  group('generated covers', () {
    test('document text card is deterministic, decodable, and content-based',
        () async {
      final generator = _generator();
      final bytes = Uint8List.fromList(
        utf8.encode('Project contract\nSecond line\nThird line'),
      );
      final first = await generator.generate(
        _request(
          name: 'report.txt',
          size: bytes.length,
          readBytes: () async => bytes,
        ),
      );
      _expectJpegCover(first);

      final second = await _generator().generate(
        _request(
          nodeId: 'node-b',
          name: 'report.txt',
          size: bytes.length,
          readBytes: () async => bytes,
        ),
      );
      expect(second!.jpegBytes, first!.jpegBytes);
      expect(second.color, first.color);

      final otherBytes = Uint8List.fromList(utf8.encode('Different content'));
      final other = await generator.generate(
        _request(
          nodeId: 'node-c',
          name: 'report.txt',
          size: otherBytes.length,
          readBytes: () async => otherBytes,
        ),
      );
      expect(other!.jpegBytes, isNot(equals(first.jpegBytes)));
    });

    test('empty or corrupt documents fall back to an extension cover',
        () async {
      final generator = _generator();
      var reads = 0;
      final empty = await generator.generate(
        _request(
          name: 'empty.txt',
          size: 0,
          readBytes: () async {
            reads++;
            return Uint8List(0);
          },
        ),
      );
      _expectJpegCover(empty);
      expect(reads, 0);

      final corrupt = await generator.generate(
        _request(
          nodeId: 'corrupt',
          name: 'broken.docx',
          size: 3,
          readBytes: () async {
            reads++;
            return Uint8List.fromList([1, 2, 3]);
          },
        ),
      );
      _expectJpegCover(corrupt);
      expect(reads, 1);
    });

    test('document size cap returns a cover without reading bytes', () async {
      var reads = 0;
      final generator = _generator(maxSourceBytes: 8);
      final oversize = await generator.generate(
        _request(
          name: 'big.md',
          size: 9,
          readBytes: () async {
            reads++;
            return Uint8List(9);
          },
        ),
      );
      _expectJpegCover(oversize);
      expect(reads, 0);

      final mismatched = await generator.generate(
        _request(
          nodeId: 'mismatch',
          name: 'big.md',
          size: 8,
          readBytes: () async {
            reads++;
            return Uint8List(9);
          },
        ),
      );
      _expectJpegCover(mismatched);
      expect(reads, 1);
    });

    test('zip archive lists entries and falls back on corrupt or oversize zip',
        () async {
      final generator = _generator();
      final zip = _zipBytes({
        'readme.txt': utf8.encode('hello'),
        'src/main.dart': utf8.encode('void main() {}'),
      });
      final first = await generator.generate(
        _request(
          name: 'bundle.zip',
          size: zip.length,
          readBytes: () async => zip,
        ),
      );
      _expectJpegCover(first);
      final second = await _generator().generate(
        _request(
          nodeId: 'node-b',
          name: 'bundle.zip',
          size: zip.length,
          readBytes: () async => zip,
        ),
      );
      expect(second!.jpegBytes, first!.jpegBytes);

      final corruptBytes = Uint8List.fromList(utf8.encode('not a zip'));
      final corrupt = await generator.generate(
        _request(
          nodeId: 'corrupt',
          name: 'bundle.zip',
          size: corruptBytes.length,
          readBytes: () async => corruptBytes,
        ),
      );
      _expectJpegCover(corrupt);
      expect(corrupt!.jpegBytes, isNot(equals(first.jpegBytes)));

      var reads = 0;
      final capped = _generator(maxSourceBytes: 4);
      final oversize = await capped.generate(
        _request(
          nodeId: 'oversize',
          name: 'big.zip',
          size: 5,
          readBytes: () async {
            reads++;
            return zip;
          },
        ),
      );
      _expectJpegCover(oversize);
      expect(reads, 0);

      final tar = await capped.generate(
        _request(
          nodeId: 'tar',
          name: 'archive.tar.gz',
          size: 5,
          readBytes: () async {
            reads++;
            return zip;
          },
        ),
      );
      _expectJpegCover(tar);
      expect(reads, 0);
    });

    test('audio without artwork gets a deterministic gradient cover', () async {
      final media = _FakeMedia();
      final generator = _generator(mediaExtractor: media);
      final tracker = _StreamTracker();
      final first = await generator.generate(
        _request(
          name: 'song.mp3',
          size: 100,
          openStream: tracker.open,
        ),
      );
      _expectJpegCover(first);
      expect(media.audioUrls, ['http://127.0.0.1:4321/stream/file']);
      expect(tracker.stops, 1);

      final secondTracker = _StreamTracker();
      final second = await _generator(mediaExtractor: _FakeMedia()).generate(
        _request(
          nodeId: 'node-b',
          name: 'song.mp3',
          size: 100,
          openStream: secondTracker.open,
        ),
      );
      expect(second!.jpegBytes, first!.jpegBytes);
      expect(second.color, first.color);
      expect(secondTracker.stops, 1);
    });

    test('audio uses embedded artwork when the bridge returns it', () async {
      final artwork = _entry(color: 9);
      final media = _FakeMedia(audio: artwork);
      final tracker = _StreamTracker();
      final result = await _generator(mediaExtractor: media).generate(
        _request(
          name: 'song.flac',
          size: 50,
          openStream: tracker.open,
        ),
      );
      expect(identical(result, artwork), isTrue);
      expect(tracker.stops, 1);
    });

    test('video uses the extracted frame and falls back when it fails',
        () async {
      final frame = _entry(color: 12);
      final media = _FakeMedia(video: frame);
      final tracker = _StreamTracker();
      final extracted = await _generator(mediaExtractor: media).generate(
        _request(
          name: 'clip.mp4',
          size: 100,
          openStream: tracker.open,
        ),
      );
      expect(identical(extracted, frame), isTrue);
      expect(tracker.stops, 1);
      expect(media.videoUrls, ['http://127.0.0.1:4321/stream/file']);

      final failing = _FakeMedia(
        videoHandler: (url) async => throw StateError('codec unsupported'),
      );
      final failTracker = _StreamTracker();
      final fallback = await _generator(mediaExtractor: failing).generate(
        _request(
          nodeId: 'node-b',
          name: 'clip.mp4',
          size: 100,
          openStream: failTracker.open,
        ),
      );
      _expectJpegCover(fallback);
      expect(failTracker.stops, 1);

      final noStream = await _generator(mediaExtractor: _FakeMedia()).generate(
        _request(
          nodeId: 'node-c',
          name: 'clip.mp4',
          size: 100,
          openStream: () async => throw const FileSystemException('offline'),
        ),
      );
      _expectJpegCover(noStream);
    });

    test('other binaries use deterministic covers and read no bytes', () async {
      var reads = 0;
      final generator = _generator();
      final first = await generator.generate(
        _request(
          name: 'data.bin',
          size: 1 << 40,
          readBytes: () async {
            reads++;
            return Uint8List(0);
          },
        ),
      );
      _expectJpegCover(first);
      expect(reads, 0);

      final second = await _generator().generate(
        _request(
          nodeId: 'node-b',
          name: 'data.bin',
          size: 10,
          readBytes: () async {
            reads++;
            return Uint8List(0);
          },
        ),
      );
      expect(second!.jpegBytes, first!.jpegBytes);
      expect(second.color, first.color);
      expect(reads, 0);

      final different = await generator.generate(
        _request(
          nodeId: 'node-c',
          name: 'other.dat',
          size: 10,
          readBytes: () async {
            reads++;
            return Uint8List(0);
          },
        ),
      );
      expect(different!.jpegBytes, isNot(equals(first.jpegBytes)));
      expect(reads, 0);
    });

    test('default isolate runner produces sendable covers', () async {
      final generator = ThumbnailGenerator();
      final binary = await generator.generate(
        _request(name: 'isolated.bin', size: 10),
      );
      _expectJpegCover(binary);

      final documentBytes = Uint8List.fromList(utf8.encode('hello'));
      final document = await generator.generate(
        _request(
          nodeId: 'isolated-doc',
          name: 'isolated.txt',
          size: documentBytes.length,
          readBytes: () async => documentBytes,
        ),
      );
      _expectJpegCover(document);

      final zip = _zipBytes({
        'readme.txt': utf8.encode('hello'),
      });
      final archive = await generator.generate(
        _request(
          nodeId: 'isolated-zip',
          name: 'isolated.zip',
          size: zip.length,
          readBytes: () async => zip,
        ),
      );
      _expectJpegCover(archive);
    });
  });

  group('pdf thumbnails', () {
    test('fake renderer receives in-memory bytes and its entry is returned',
        () async {
      final result = _entry(color: 21);
      final renderer = _FakePdfRenderer(result: result);
      final bytes = Uint8List.fromList(utf8.encode('%PDF-1.4 fake'));
      var reads = 0;
      final entry = await _generator(pdfRenderer: renderer).generate(
        _request(
          name: 'doc.pdf',
          size: bytes.length,
          readBytes: () async {
            reads++;
            return bytes;
          },
        ),
      );
      expect(identical(entry, result), isTrue);
      expect(reads, 1);
      expect(renderer.renderedBytes.single, bytes);
      expect(renderer.names.single, 'doc.pdf');
    });

    test('null, throwing, or oversize PDFs fall back to a generated cover',
        () async {
      final bytes = Uint8List.fromList(utf8.encode('%PDF-1.4 fake'));
      final nullRenderer = _FakePdfRenderer();
      final fallback = await _generator(pdfRenderer: nullRenderer).generate(
        _request(
          name: 'locked.pdf',
          size: bytes.length,
          readBytes: () async => bytes,
        ),
      );
      _expectJpegCover(fallback);
      expect(nullRenderer.renderedBytes, hasLength(1));

      final throwing = _FakePdfRenderer(error: StateError('password'));
      final thrownFallback = await _generator(pdfRenderer: throwing).generate(
        _request(
          nodeId: 'node-b',
          name: 'locked.pdf',
          size: bytes.length,
          readBytes: () async => bytes,
        ),
      );
      _expectJpegCover(thrownFallback);
      expect(throwing.renderedBytes, hasLength(1));

      var reads = 0;
      final oversizeRenderer = _FakePdfRenderer(result: _entry(color: 5));
      const cap = 4;
      final oversize = await _generator(
        pdfRenderer: oversizeRenderer,
        maxSourceBytes: cap,
      ).generate(
        _request(
          nodeId: 'node-c',
          name: 'huge.pdf',
          size: cap + 1,
          readBytes: () async {
            reads++;
            return bytes;
          },
        ),
      );
      _expectJpegCover(oversize);
      expect(reads, 0);
      expect(oversizeRenderer.renderedBytes, isEmpty);
    });
  });

  group('caching and concurrency', () {
    test('negative cache is keyed by node id and version id', () async {
      var attempts = 0;
      final generator = _generator(imageDecoder: (bytes) async => null);
      Future<Uint8List> failingRead() async {
        attempts++;
        throw const FileSystemException('broken');
      }

      final first = await generator.generate(
        _request(
          nodeId: 'abc',
          name: 'photo.png',
          versionId: 'v1',
          size: 10,
          readBytes: failingRead,
        ),
      );
      final second = await generator.generate(
        _request(
          nodeId: 'abc',
          name: 'photo.png',
          versionId: 'v1',
          size: 10,
          readBytes: failingRead,
        ),
      );
      expect(first, isNull);
      expect(second, isNull);
      expect(attempts, 1);

      var versionTwoAttempts = 0;
      Future<Uint8List> failingVersionTwo() async {
        versionTwoAttempts++;
        throw const FileSystemException('broken');
      }

      final third = await generator.generate(
        _request(
          nodeId: 'abc',
          name: 'photo.png',
          versionId: 'v2',
          size: 10,
          readBytes: failingVersionTwo,
        ),
      );
      expect(third, isNull);
      expect(versionTwoAttempts, 1);

      generator.invalidateNode('abc');
      var retries = 0;
      final recovered = await generator.generate(
        _request(
          nodeId: 'abc',
          name: 'photo.png',
          versionId: 'v2',
          size: 10,
          readBytes: () async {
            retries++;
            return Uint8List.fromList([1, 2, 3]);
          },
        ),
      );
      expect(retries, 1);
      _expectJpegCover(recovered);
    });

    test('single-flight shares one read and decode per node', () async {
      var reads = 0;
      var decodes = 0;
      final release = Completer<void>();
      final generator = _generator(
        imageDecoder: (bytes) async {
          decodes++;
          await release.future;
          return _entry(color: 7);
        },
      );
      Future<Uint8List> read() async {
        reads++;
        return Uint8List.fromList([1, 2, 3, 4]);
      }

      final first = generator.generate(
        _request(
          nodeId: 'same',
          name: 'pic.png',
          size: 4,
          readBytes: read,
        ),
      );
      final second = generator.generate(
        _request(
          nodeId: 'same',
          name: 'pic.png',
          size: 4,
          readBytes: read,
        ),
      );
      await _waitFor(() => decodes == 1);
      expect(reads, 1);
      expect(decodes, 1);
      release.complete();
      final results = await Future.wait([first, second]);
      expect(identical(results[0], results[1]), isTrue);
      expect(reads, 1);
      expect(decodes, 1);
    });

    test(
        'invalidateNode drops in-flight entry so rename starts a fresh load '
        'without old completion evicting it', () async {
      var decodes = 0;
      final firstRelease = Completer<void>();
      final secondRelease = Completer<void>();
      final generator = _generator(
        imageDecoder: (bytes) async {
          final attempt = ++decodes;
          if (attempt == 1) {
            await firstRelease.future;
            return _entry(color: 1);
          }
          await secondRelease.future;
          return _entry(color: 2);
        },
      );

      final first = generator.generate(
        _request(
          nodeId: 'same-rename',
          name: 'pic.png',
          size: 4,
          readBytes: () async => Uint8List.fromList([1, 2, 3, 4]),
        ),
      );
      await _waitFor(() => decodes == 1);

      generator.invalidateNode('same-rename');
      final second = generator.generate(
        _request(
          nodeId: 'same-rename',
          name: 'renamed.png',
          size: 4,
          readBytes: () async => Uint8List.fromList([1, 2, 3, 4]),
        ),
      );
      await _waitFor(() => decodes == 2);
      expect(identical(first, second), isFalse);

      // Completing the invalidated first future must not evict the new entry.
      firstRelease.complete();
      final firstResult = await first;
      expect(firstResult?.color, [1, 1, 1]);

      final third = generator.generate(
        _request(
          nodeId: 'same-rename',
          name: 'renamed.png',
          size: 4,
          readBytes: () async => Uint8List.fromList([1, 2, 3, 4]),
        ),
      );
      expect(identical(second, third), isTrue);

      secondRelease.complete();
      final results = await Future.wait([second, third]);
      expect(results[0]?.color, [2, 2, 2]);
      expect(identical(results[0], results[1]), isTrue);
      expect(decodes, 2);
    });

    test('bounded concurrency caps active generations and drains the queue',
        () async {
      final started = <int>[];
      final completed = <int>{};
      final gates = {
        for (var index = 0; index < 5; index++)
          index: Completer<ThumbnailEntry?>(),
      };
      var active = 0;
      var peak = 0;
      final generator = _generator(
        maxConcurrency: 2,
        imageDecoder: (bytes) async {
          final id = bytes[0];
          active++;
          if (active > peak) peak = active;
          started.add(id);
          try {
            return await gates[id]!.future;
          } finally {
            active--;
          }
        },
      );
      final futures = <Future<ThumbnailEntry?>>[];
      for (var index = 0; index < 5; index++) {
        futures.add(
          generator.generate(
            _request(
              nodeId: 'node-$index',
              name: 'pic.png',
              size: 1,
              readBytes: () async => Uint8List.fromList([index]),
            ),
          ),
        );
      }
      await _waitFor(() => started.length == 2);
      expect(peak, 2);

      while (started.length < 5) {
        final next = started.firstWhere((id) => !completed.contains(id));
        completed.add(next);
        gates[next]!.complete(_entry(color: next));
        final expected = started.length + 1;
        if (expected <= 5) {
          await _waitFor(
              () => started.length >= expected || completed.length == 5);
        }
      }
      for (var index = 0; index < 5; index++) {
        if (!completed.contains(index)) {
          completed.add(index);
          gates[index]!.complete(_entry(color: index));
        }
      }
      final results = await Future.wait(futures);
      expect(results.whereType<ThumbnailEntry>().length, 5);
      expect(peak, lessThanOrEqualTo(2));
    });

    test('waiter queue serves most recently requested tile first (LIFO)',
        () async {
      final started = <int>[];
      final gates = {
        for (var index = 0; index < 4; index++)
          index: Completer<ThumbnailEntry?>(),
      };
      final generator = _generator(
        maxConcurrency: 1,
        imageDecoder: (bytes) async {
          final id = bytes[0];
          started.add(id);
          return gates[id]!.future;
        },
      );
      final futures = [
        for (var index = 0; index < 4; index++)
          generator.generate(
            _request(
              nodeId: 'lifo-$index',
              name: 'pic.png',
              size: 1,
              readBytes: () async => Uint8List.fromList([index]),
            ),
          ),
      ];
      await _waitFor(() => started.length == 1);
      expect(started, [0]);

      gates[0]!.complete(_entry(color: 0));
      await _waitFor(() => started.length == 2);
      gates[3]!.complete(_entry(color: 3));
      await _waitFor(() => started.length == 3);
      gates[2]!.complete(_entry(color: 2));
      await _waitFor(() => started.length == 4);
      gates[1]!.complete(_entry(color: 1));

      await Future.wait(futures);
      expect(started, [0, 3, 2, 1]);
    });
  });

  group('generateFromPlaintextFile', () {
    test('uses native extractor path for images and falls back on null/error',
        () async {
      final dir = Directory.systemTemp.createTempSync('orbit-plain-thumb-');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final source = img.Image(width: 64, height: 32);
      img.fill(source, color: img.ColorRgb8(20, 120, 220));
      final png = img.encodePng(source);
      final imageFile = File(p.join(dir.path, 'photo.png'))
        ..writeAsBytesSync(png);
      final textFile = File(p.join(dir.path, 'note.txt'))
        ..writeAsStringSync('hello');

      final nativeEntry = _entry(color: 42);
      final media = _FakeMedia(image: nativeEntry);
      final nativeResult =
          await _generator(mediaExtractor: media).generateFromPlaintextFile(
        name: 'photo.png',
        file: imageFile,
      );
      expect(identical(nativeResult, nativeEntry), isTrue);
      expect(media.imagePaths, [imageFile.path]);

      final throwingMedia = _FakeMedia(
        imageHandler: ({path, bytes}) async => throw StateError('boom'),
      );
      final fallback = await _generator(mediaExtractor: throwingMedia)
          .generateFromPlaintextFile(
        name: 'photo.png',
        file: imageFile,
      );
      expect(fallback, isNotNull);
      expect(fallback!.jpegBytes[0], 0xFF);
      expect(fallback.jpegBytes[1], 0xD8);

      final nonImage = await _generator(mediaExtractor: media)
          .generateFromPlaintextFile(name: 'note.txt', file: textFile);
      expect(nonImage, isNull);

      final missing = await _generator().generateFromPlaintextFile(
        name: 'missing.png',
        file: File(p.join(dir.path, 'missing.png')),
      );
      expect(missing, isNull);

      final oversize = await _generator(maxSourceBytes: 4)
          .generateFromPlaintextFile(name: 'photo.png', file: imageFile);
      expect(oversize, isNull);
    });
  });

  group('image decode path', () {
    test('decodes at 256 px and preserves average color', () async {
      final source = img.Image(width: 400, height: 200);
      img.fill(source, color: img.ColorRgb8(220, 40, 20));
      final png = img.encodePng(source);
      final entry = await _generator().generate(
        _request(
          name: 'photo.png',
          size: png.length,
          readBytes: () async => png,
        ),
      );
      expect(entry, isNotNull);
      expect(entry!.jpegBytes[0], 0xFF);
      expect(entry.jpegBytes[1], 0xD8);
      expect(entry.color, const [220, 40, 20]);
      final decoded = img.decodeJpg(entry.jpegBytes);
      expect(decoded, isNotNull);
      expect(decoded!.width, 256);
      expect(decoded.height, 128);
    });

    test('corrupt image bytes fall back to a generated cover', () async {
      final entry = await _generator().generate(
        _request(
          name: 'broken.jpg',
          size: 4,
          readBytes: () async => Uint8List.fromList([1, 2, 3, 4]),
        ),
      );
      _expectJpegCover(entry);
    });
  });

  group('vault service thumbnails', () {
    test('rename invalidates the cached thumbnail and regenerates by kind',
        () async {
      final harness = await _vaultHarness(_generator());
      final nodeId = await harness.service.importFile(
        null,
        'note.txt',
        utf8.encode('hello\nworld'),
      );
      final first = await harness.service.thumbnailFor(nodeId);
      expect(first, isNotNull);
      final cacheFile = harness.service.thumbnailCache!.fileFor(nodeId);
      expect(cacheFile.existsSync(), isTrue);

      await harness.service.rename(nodeId, 'note.bin');
      expect(cacheFile.existsSync(), isFalse);

      final parts = Directory(
        p.join(harness.dataDirectory.path, 'gateway', 'parts'),
      );
      for (final file in parts.listSync().whereType<File>()) {
        file.deleteSync();
      }
      final second = await harness.service.thumbnailFor(nodeId);
      expect(second, isNotNull);
      expect(second![0], 0xFF);
      expect(second[1], 0xD8);
      expect(second, isNot(equals(first)));
      expect(cacheFile.existsSync(), isTrue);
    });

    test('cache entry rejects a node name changed outside VaultService',
        () async {
      final harness = await _vaultHarness(_generator());
      final nodeId = await harness.service.importFile(
        null,
        'note.txt',
        utf8.encode('alpha beta'),
      );
      final first = await harness.service.thumbnailFor(nodeId);
      expect(first, isNotNull);

      final node = await harness.db.orbitNodeById(nodeId);
      expect(node, isNotNull);
      node!.name = 'note.bin';
      await harness.db.saveNode(node);

      final second = await harness.service.thumbnailFor(nodeId);
      expect(second, isNotNull);
      expect(second, isNot(equals(first)));
    });
  });
}
