import 'dart:async';
import 'dart:collection';
import 'dart:io' show File, Platform;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';

import '../core_models/file_kinds.dart';
import '../viewer/document_preview.dart';
import 'media_thumbnail_bridge.dart';
import 'thumbnail_cache.dart';

/// Byte-read thumbnail sources larger than this keep a generated cover.
const int maxThumbnailSourceBytes = 16 * 1024 * 1024;

/// Side length of generated covers and target thumbnail box.
const int thumbnailTargetSize = 256;

const int _maxCachedFailures = 512;

const Set<String> _zipArchiveExtensions = {'.zip', '.jar', '.apk', '.war'};

const Set<String> _archiveExtensions = {
  ..._zipArchiveExtensions,
  '.tar',
  '.gz',
  '.tgz',
  '.bz2',
  '.xz',
  '.7z',
  '.rar',
};

enum ThumbnailKind { image, video, audio, pdf, document, archive, other }

ThumbnailKind thumbnailKindForName(String name) {
  final extension = p.extension(name).toLowerCase();
  if (photoExtensions.contains(extension)) return ThumbnailKind.image;
  if (videoExtensions.contains(extension)) return ThumbnailKind.video;
  if (audioExtensions.contains(extension)) return ThumbnailKind.audio;
  if (extension == '.pdf') return ThumbnailKind.pdf;
  if (_archiveExtensions.contains(extension)) return ThumbnailKind.archive;
  if (documentExtensions.contains(extension) || isTextPreviewName(name)) {
    return ThumbnailKind.document;
  }
  return ThumbnailKind.other;
}

bool isZipArchiveName(String name) =>
    _zipArchiveExtensions.contains(p.extension(name).toLowerCase());

typedef ThumbnailImageDecoder = Future<ThumbnailEntry?> Function(
  Uint8List bytes,
);

typedef ThumbnailTaskRunner = Future<T> Function<T>(
  Future<T> Function() task,
);

Future<T> runThumbnailTaskInIsolate<T>(Future<T> Function() task) =>
    Isolate.run(task);

Future<T> runThumbnailTaskInline<T>(Future<T> Function() task) => task();

class ThumbnailMediaStream {
  const ThumbnailMediaStream({required this.url, required this.stop});

  final String url;
  final Future<void> Function() stop;
}

/// One node's version and the only two ways generation may reach its bytes.
class ThumbnailRequest {
  const ThumbnailRequest({
    required this.nodeId,
    required this.name,
    required this.versionId,
    required this.size,
    required this.readBytes,
    required this.openStream,
  });

  final String nodeId;
  final String name;
  final String versionId;
  final int size;
  final Future<Uint8List> Function() readBytes;
  final Future<ThumbnailMediaStream> Function() openStream;
}

abstract class PdfThumbnailRenderer {
  Future<ThumbnailEntry?> render(Uint8List bytes, String name);
}

/// Renders page 1 from in-memory PDF bytes, with no plaintext temp file.
/// pdfrx runs PDFium work on its background worker, so its lifecycle stays on
/// the root isolate.
class PdfrxThumbnailRenderer implements PdfThumbnailRenderer {
  const PdfrxThumbnailRenderer({this.taskRunner});

  final ThumbnailTaskRunner? taskRunner;

  @override
  Future<ThumbnailEntry?> render(Uint8List bytes, String name) async {
    PdfDocument? document;
    PdfImage? rendered;
    try {
      document = await PdfDocument.openData(
        bytes,
        sourceName: 'thumb:$name',
        firstAttemptByEmptyPassword: true,
      );
      final pages = document.pages;
      if (pages.isEmpty) return null;
      final page = pages.first;
      if (page.width <= 0 || page.height <= 0) return null;
      final longest = math.max(page.width, page.height);
      final scale = thumbnailTargetSize / longest;
      rendered = await page.render(
        fullWidth: math.max(1.0, page.width * scale),
        fullHeight: math.max(1.0, page.height * scale),
      );
      if (rendered == null) return null;
      final width = rendered.width;
      final height = rendered.height;
      if (width <= 0 || height <= 0) return null;
      final pixels = rendered.pixels;
      if (pixels.length < width * height * 4) return null;
      final rgba = _pdfPixelsToRgba(pixels, width, height, rendered.format);
      final runner = taskRunner ?? runThumbnailTaskInline;
      try {
        return await runner(
          () async => _encodeRgbaJpegEntry(rgba, width, height),
        );
      } on Object {
        return _encodeRgbaJpegEntry(rgba, width, height);
      }
    } on Object {
      return null;
    } finally {
      try {
        rendered?.dispose();
      } on Object {
        // A failed render can already have released its page buffer.
      }
      if (document != null) {
        try {
          await document.dispose();
        } on Object {
          // The document may already be closed by pdfrx on open failure.
        }
      }
    }
  }
}

ThumbnailEntry _encodeRgbaJpegEntry(Uint8List rgba, int width, int height) {
  final image = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return ThumbnailEntry(
    color: averageColorOf(rgba, width, height),
    jpegBytes: img.encodeJpg(image, quality: 75),
  );
}

Uint8List _pdfPixelsToRgba(
  Uint8List pixels,
  int width,
  int height,
  ui.PixelFormat format,
) {
  final byteCount = width * height * 4;
  final rgba = Uint8List(byteCount);
  if (format == ui.PixelFormat.bgra8888) {
    for (var index = 0; index < byteCount; index += 4) {
      rgba[index] = pixels[index + 2];
      rgba[index + 1] = pixels[index + 1];
      rgba[index + 2] = pixels[index];
      rgba[index + 3] = pixels[index + 3];
    }
  } else {
    rgba.setRange(0, byteCount, pixels);
  }
  return rgba;
}

/// Decodes raster image bytes at 256 px using the Flutter image codec.
Future<ThumbnailEntry?> decodeImageThumbnail(
  Uint8List bytes, {
  ThumbnailTaskRunner? taskRunner,
}) async {
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: thumbnailTargetSize,
  );
  ui.Image? image;
  try {
    final frame = await codec.getNextFrame();
    image = frame.image;
    final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (rgba == null) return null;
    final width = image.width;
    final height = image.height;
    final raw = Uint8List.fromList(
      rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes),
    );
    final runner = taskRunner ?? runThumbnailTaskInline;
    try {
      return await runner(() async => _encodeRgbaJpegEntry(raw, width, height));
    } on Object {
      return _encodeRgbaJpegEntry(raw, width, height);
    }
  } finally {
    image?.dispose();
    codec.dispose();
  }
}

/// Unified thumbnail backend. One bounded queue caps heavy generation,
/// identical node ids share a single in-flight future, and failed versions
/// stay negative-cached until their version id changes.
class ThumbnailGenerator {
  ThumbnailGenerator({
    MediaThumbnailExtractor? mediaExtractor,
    ThumbnailImageDecoder? imageDecoder,
    PdfThumbnailRenderer? pdfRenderer,
    ThumbnailTaskRunner? taskRunner,
    this.maxSourceBytes = maxThumbnailSourceBytes,
    int maxConcurrency = 2,
  })  : _mediaExtractor = mediaExtractor ?? MediaThumbnailBridge(),
        _mediaEnabled = mediaExtractor != null || Platform.isAndroid,
        _taskRunner = taskRunner ?? runThumbnailTaskInIsolate,
        _maxConcurrency = maxConcurrency < 1 ? 1 : maxConcurrency {
    if (maxSourceBytes < 0) {
      throw ArgumentError.value(
          maxSourceBytes, 'maxSourceBytes', 'must be >= 0');
    }
    _imageDecoder = imageDecoder ??
        (bytes) => decodeImageThumbnail(bytes, taskRunner: _taskRunner);
    _pdfRenderer =
        pdfRenderer ?? PdfrxThumbnailRenderer(taskRunner: _taskRunner);
  }

  final int maxSourceBytes;
  final MediaThumbnailExtractor _mediaExtractor;
  final bool _mediaEnabled;
  late final ThumbnailImageDecoder _imageDecoder;
  late final PdfThumbnailRenderer _pdfRenderer;
  final ThumbnailTaskRunner _taskRunner;
  final int _maxConcurrency;
  final Map<String, Future<ThumbnailEntry?>> _inFlight = {};
  final Map<String, Object?> _failures = {};
  final Queue<Completer<void>> _waiters = Queue<Completer<void>>();
  int _active = 0;

  /// Clears negative and in-flight entries for [nodeId], e.g. after a rename
  /// changes kind.
  void invalidateNode(String nodeId) {
    _inFlight.remove(nodeId);
    final prefix = '$nodeId:';
    _failures.removeWhere((key, _) => key.startsWith(prefix));
  }

  /// Generates an image thumbnail directly from a plaintext [file] on disk
  /// without decrypting from the gateway. Returns `null` for non-image files,
  /// oversized files, or on any failure.
  Future<ThumbnailEntry?> generateFromPlaintextFile({
    required String name,
    required File file,
  }) async {
    if (thumbnailKindForName(name) != ThumbnailKind.image) return null;
    try {
      final length = await file.length();
      if (length <= 0 || length > maxSourceBytes) return null;
      if (_mediaEnabled) {
        try {
          final native =
              await _mediaExtractor.extractImageThumbnail(path: file.path);
          if (native != null) return native;
        } on Object {
          // Fall through to the Dart codec decode path.
        }
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > maxSourceBytes) return null;
      return await _imageDecoder(bytes);
    } on Object {
      return null;
    }
  }

  Future<ThumbnailEntry?> generate(ThumbnailRequest request) {
    final existing = _inFlight[request.nodeId];
    if (existing != null) return existing;
    final failureKey = '${request.nodeId}:${request.versionId}';
    if (_failures.containsKey(failureKey)) {
      return Future<ThumbnailEntry?>.value(null);
    }
    late final Future<ThumbnailEntry?> future;
    future = _schedule(() async {
      try {
        return await _generate(request);
      } on Object {
        return null;
      }
    }).then((entry) {
      if (entry == null) {
        _rememberFailure(failureKey);
      } else {
        _failures.remove(failureKey);
      }
      return entry;
    }).whenComplete(() {
      if (identical(_inFlight[request.nodeId], future)) {
        _inFlight.remove(request.nodeId);
      }
    });
    _inFlight[request.nodeId] = future;
    return future;
  }

  Future<ThumbnailEntry?> _generate(ThumbnailRequest request) {
    final kind = thumbnailKindForName(request.name);
    return switch (kind) {
      ThumbnailKind.image => _generateImage(request),
      ThumbnailKind.video => _generateMedia(request, video: true),
      ThumbnailKind.audio => _generateMedia(request, video: false),
      ThumbnailKind.pdf => _generatePdf(request),
      ThumbnailKind.document => _generateDocument(request),
      ThumbnailKind.archive => _generateArchive(request),
      ThumbnailKind.other => _cover(request.name, ThumbnailKind.other),
    };
  }

  Future<ThumbnailEntry?> _generateImage(ThumbnailRequest request) async {
    if (request.size <= 0 || request.size > maxSourceBytes) {
      return _cover(request.name, ThumbnailKind.image);
    }
    final Uint8List bytes;
    try {
      bytes = await request.readBytes();
    } on Object {
      return null;
    }
    if (bytes.length > maxSourceBytes) {
      return _cover(request.name, ThumbnailKind.image);
    }
    if (_mediaEnabled) {
      try {
        final native =
            await _mediaExtractor.extractImageThumbnail(bytes: bytes);
        if (native != null) return native;
      } on Object {
        // Fall through to the Dart codec decode path.
      }
    }
    try {
      final entry = await _imageDecoder(bytes);
      if (entry != null) return entry;
    } on Object {
      // Fall through to the generated cover.
    }
    return _cover(request.name, ThumbnailKind.image);
  }

  Future<ThumbnailEntry?> _generateMedia(
    ThumbnailRequest request, {
    required bool video,
  }) async {
    final kind = video ? ThumbnailKind.video : ThumbnailKind.audio;
    if (request.size <= 0 || !_mediaEnabled) {
      return _cover(request.name, kind);
    }
    ThumbnailMediaStream? stream;
    try {
      stream = await request.openStream();
      final entry = video
          ? await _mediaExtractor.extractVideoFrame(stream.url)
          : await _mediaExtractor.extractAudioArtwork(stream.url);
      if (entry != null) return entry;
    } on Object {
      // Fall through to the generated cover.
    } finally {
      final active = stream;
      if (active != null) {
        try {
          await active.stop();
        } on Object {
          // Stopping an already closed loopback stream is harmless.
        }
      }
    }
    return _cover(request.name, kind);
  }

  Future<ThumbnailEntry?> _generatePdf(ThumbnailRequest request) async {
    final name = request.name;
    if (request.size <= 0 || request.size > maxSourceBytes) {
      return _cover(name, ThumbnailKind.pdf);
    }
    final Uint8List bytes;
    try {
      bytes = await request.readBytes();
    } on Object {
      return null;
    }
    if (bytes.length > maxSourceBytes) {
      return _cover(name, ThumbnailKind.pdf);
    }
    try {
      final entry = await _pdfRenderer.render(bytes, name);
      if (entry != null) return entry;
    } on Object {
      // Password protected, corrupt, or unsupported PDFs get the PDF cover.
    }
    return _cover(name, ThumbnailKind.pdf);
  }

  Future<ThumbnailEntry?> _generateDocument(ThumbnailRequest request) async {
    final name = request.name;
    if (request.size <= 0 || request.size > maxSourceBytes) {
      return _cover(name, ThumbnailKind.document);
    }
    final Uint8List bytes;
    try {
      bytes = await request.readBytes();
    } on Object {
      return null;
    }
    if (bytes.length > maxSourceBytes) {
      return _cover(name, ThumbnailKind.document);
    }
    try {
      return await _taskRunner(
        () async => buildDocumentCoverEntry(name, bytes),
      );
    } on Object {
      return buildDocumentCoverEntry(name, bytes);
    }
  }

  Future<ThumbnailEntry?> _generateArchive(ThumbnailRequest request) async {
    final name = request.name;
    if (request.size <= 0 ||
        request.size > maxSourceBytes ||
        !isZipArchiveName(name)) {
      return _cover(name, ThumbnailKind.archive);
    }
    final Uint8List bytes;
    try {
      bytes = await request.readBytes();
    } on Object {
      return null;
    }
    if (bytes.length > maxSourceBytes) {
      return _cover(name, ThumbnailKind.archive);
    }
    try {
      return await _taskRunner(
        () async => buildArchiveCoverEntry(name, bytes),
      );
    } on Object {
      return buildArchiveCoverEntry(name, bytes);
    }
  }

  Future<ThumbnailEntry> _cover(String name, ThumbnailKind kind) async {
    try {
      return await _taskRunner(
        () async => buildThumbnailCoverEntry(name, kind),
      );
    } on Object {
      return buildThumbnailCoverEntry(name, kind);
    }
  }

  Future<void> _acquire() async {
    if (_active < _maxConcurrency) {
      _active++;
      return;
    }
    final waiter = Completer<void>();
    _waiters.add(waiter);
    await waiter.future;
  }

  void _release() {
    if (_waiters.isNotEmpty) {
      // Serve the most recently requested (visible) tile first.
      _waiters.removeLast().complete();
    } else {
      _active--;
    }
  }

  Future<T> _schedule<T>(Future<T> Function() task) async {
    await _acquire();
    try {
      return await task();
    } finally {
      _release();
    }
  }

  void _rememberFailure(String key) {
    _failures[key] = true;
    while (_failures.length > _maxCachedFailures) {
      _failures.remove(_failures.keys.first);
    }
  }
}

// Generated covers live below as pure top-level functions so Isolate.run can
// send them their name, kind, and bytes without capturing generator state.

class _CoverPalette {
  const _CoverPalette(this.start, this.end);

  final List<int> start;
  final List<int> end;
}

const Map<ThumbnailKind, List<_CoverPalette>> _coverPalettes = {
  ThumbnailKind.image: [
    _CoverPalette([0x0E, 0x9A, 0x8A], [0x0A, 0x5C, 0x55]),
    _CoverPalette([0x2F, 0x80, 0xED], [0x1E, 0x3A, 0x8A]),
  ],
  ThumbnailKind.video: [
    _CoverPalette([0x4F, 0x46, 0xE5], [0x23, 0x1B, 0x6B]),
    _CoverPalette([0x7C, 0x3A, 0xED], [0x3B, 0x1B, 0x6B]),
  ],
  ThumbnailKind.audio: [
    _CoverPalette([0xDB, 0x27, 0x7D], [0x6B, 0x21, 0xA8]),
    _CoverPalette([0xE0, 0x5A, 0x3A], [0x7A, 0x1E, 0x4E]),
  ],
  ThumbnailKind.pdf: [
    _CoverPalette([0xDC, 0x26, 0x2E], [0x7F, 0x1D, 0x1D]),
    _CoverPalette([0xD9, 0x5A, 0x1F], [0x7A, 0x2A, 0x12]),
  ],
  ThumbnailKind.document: [
    _CoverPalette([0x2F, 0x80, 0xED], [0x1E, 0x40, 0x8A]),
    _CoverPalette([0x0E, 0x84, 0x9A], [0x0B, 0x4A, 0x5C]),
  ],
  ThumbnailKind.archive: [
    _CoverPalette([0xB4, 0x7A, 0x1F], [0x5C, 0x3A, 0x0E]),
    _CoverPalette([0x9A, 0x6B, 0x1F], [0x4E, 0x32, 0x0E]),
  ],
  ThumbnailKind.other: [
    _CoverPalette([0x47, 0x55, 0x69], [0x1E, 0x28, 0x37]),
    _CoverPalette([0x37, 0x5A, 0x66], [0x18, 0x2C, 0x33]),
  ],
};

int _stableHash(String value) {
  var hash = 0x811c9dc5;
  for (final unit in value.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}

_CoverPalette _paletteFor(String name, ThumbnailKind kind) {
  final palettes = _coverPalettes[kind]!;
  return palettes[_stableHash(name) % palettes.length];
}

img.Image _gradientImage(String name, ThumbnailKind kind) {
  final palette = _paletteFor(name, kind);
  const size = thumbnailTargetSize;
  final image = img.Image(width: size, height: size);
  final start = palette.start;
  final end = palette.end;
  for (var y = 0; y < size; y++) {
    final ty = y / (size - 1);
    for (var x = 0; x < size; x++) {
      final tx = x / (size - 1);
      final t = tx * 0.45 + ty * 0.55;
      image.setPixelRgb(
        x,
        y,
        (start[0] + (end[0] - start[0]) * t).round(),
        (start[1] + (end[1] - start[1]) * t).round(),
        (start[2] + (end[2] - start[2]) * t).round(),
      );
    }
  }
  return image;
}

String thumbnailBadgeFor(String name) {
  final extension = p.extension(name).toLowerCase();
  if (extension.length > 1) {
    final badge = extension.substring(1).toUpperCase();
    return badge.length > 8 ? badge.substring(0, 8) : badge;
  }
  final base =
      p.basename(name).replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
  if (base.isEmpty) return 'FILE';
  return base.substring(0, math.min(4, base.length));
}

ThumbnailEntry buildThumbnailCoverEntry(String name, ThumbnailKind kind) {
  switch (kind) {
    case ThumbnailKind.audio:
      return _audioCoverEntry(name);
    case ThumbnailKind.video:
      return _videoCoverEntry(name);
    case ThumbnailKind.archive:
    case ThumbnailKind.image:
    case ThumbnailKind.pdf:
    case ThumbnailKind.document:
    case ThumbnailKind.other:
      return _extensionCoverEntry(name, kind);
  }
}

ThumbnailEntry buildDocumentCoverEntry(String name, Uint8List bytes) {
  final preview = buildDocumentPreview(name, bytes);
  final lines = _previewLines(preview.text);
  if (lines.isEmpty) return _extensionCoverEntry(name, ThumbnailKind.document);
  final palette = _paletteFor(name, ThumbnailKind.document);
  final image = _gradientImage(name, ThumbnailKind.document);
  _drawPagePanel(image);
  final badge = preview.badge.isEmpty ? thumbnailBadgeFor(name) : preview.badge;
  final badgeFont = _badgeFont(badge, maxWidth: 140, allowLarge: false);
  _drawBadgePill(
    image,
    badge,
    x: 44,
    y: 38,
    maxWidth: 140,
    font: badgeFont,
    background: img.ColorRgb8(
      palette.start[0],
      palette.start[1],
      palette.start[2],
    ),
  );
  final ink = img.ColorRgb8(38, 46, 60);
  var y = 88;
  for (final line in lines) {
    final fitted = _fitText(
      _printable(line, replacement: ' ').trim(),
      img.arial14,
      160,
    );
    if (fitted.isEmpty) continue;
    img.drawString(image, fitted, font: img.arial14, x: 46, y: y, color: ink);
    y += _lineHeight(img.arial14) + 4;
  }
  return _entryFromImage(image);
}

ThumbnailEntry buildArchiveCoverEntry(String name, Uint8List bytes) {
  final entries = _zipEntries(bytes);
  if (entries == null || entries.isEmpty) {
    return _extensionCoverEntry(name, ThumbnailKind.archive);
  }
  final palette = _paletteFor(name, ThumbnailKind.archive);
  final image = _gradientImage(name, ThumbnailKind.archive);
  _drawPagePanel(image);
  final badge = thumbnailBadgeFor(name);
  final badgeFont = _badgeFont(badge, maxWidth: 140, allowLarge: false);
  _drawBadgePill(
    image,
    badge,
    x: 44,
    y: 38,
    maxWidth: 140,
    font: badgeFont,
    background: img.ColorRgb8(
      palette.start[0],
      palette.start[1],
      palette.start[2],
    ),
  );
  final ink = img.ColorRgb8(38, 46, 60);
  var y = 88;
  for (final entry in entries) {
    final fitted = _fitText(
      _printable(entry, replacement: '?'),
      img.arial14,
      160,
    );
    img.drawString(image, fitted, font: img.arial14, x: 46, y: y, color: ink);
    y += _lineHeight(img.arial14) + 4;
  }
  return _entryFromImage(image);
}

List<String>? _zipEntries(Uint8List bytes) {
  try {
    final archive = ZipDecoder().decodeBytes(bytes);
    final entries = <String>[];
    for (final file in archive.files) {
      final raw = file.name.replaceAll('\\', '/').trim();
      if (raw.isEmpty) continue;
      final trimmed =
          raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
      if (trimmed.isEmpty) continue;
      entries.add(trimmed);
      if (entries.length >= 6) break;
    }
    return entries;
  } on Object {
    return null;
  }
}

List<String> _previewLines(String? text) {
  if (text == null || text.trim().isEmpty) return const <String>[];
  final lines = <String>[];
  for (final raw in text.split(RegExp(r'\r?\n'))) {
    final cleaned = _printable(raw, replacement: ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) continue;
    lines.add(cleaned);
    if (lines.length >= 6) break;
  }
  return lines;
}

void _drawPagePanel(img.Image image) {
  img.fillRect(
    image,
    x1: 35,
    y1: 28,
    x2: 227,
    y2: 236,
    color: img.ColorRgba8(0, 0, 0, 45),
    radius: 18,
  );
  img.fillRect(
    image,
    x1: 32,
    y1: 24,
    x2: 224,
    y2: 232,
    color: img.ColorRgba8(249, 250, 252, 255),
    radius: 18,
  );
}

ThumbnailEntry _extensionCoverEntry(String name, ThumbnailKind kind) {
  final image = _gradientImage(name, kind);
  final badge = thumbnailBadgeFor(name);
  final font = _badgeFont(badge, maxWidth: 180);
  final fitted = _fitText(badge, font, 180);
  img.fillRect(
    image,
    x1: 48,
    y1: 76,
    x2: 208,
    y2: 184,
    color: img.ColorRgba8(0, 0, 0, 40),
    radius: 22,
  );
  _drawCenteredText(
    image,
    fitted,
    font,
    130,
    img.ColorRgba8(255, 255, 255, 255),
  );
  final base = _printable(
    p.basenameWithoutExtension(name),
    replacement: '?',
  ).trim();
  if (base.isNotEmpty) {
    final caption = _fitText(base, img.arial14, 212);
    _drawCenteredText(
      image,
      caption,
      img.arial14,
      216,
      img.ColorRgba8(255, 255, 255, 220),
    );
  }
  return _entryFromImage(image);
}

ThumbnailEntry _audioCoverEntry(String name) {
  final image = _gradientImage(name, ThumbnailKind.audio);
  final ink = img.ColorRgba8(255, 255, 255, 235);
  img.fillCircle(
    image,
    x: 96,
    y: 156,
    radius: 18,
    color: ink,
    antialias: true,
  );
  img.fillCircle(
    image,
    x: 164,
    y: 142,
    radius: 18,
    color: ink,
    antialias: true,
  );
  img.drawLine(
    image,
    x1: 112,
    y1: 152,
    x2: 112,
    y2: 82,
    color: ink,
    thickness: 8,
    antialias: true,
  );
  img.drawLine(
    image,
    x1: 180,
    y1: 138,
    x2: 180,
    y2: 68,
    color: ink,
    thickness: 8,
    antialias: true,
  );
  img.drawLine(
    image,
    x1: 112,
    y1: 82,
    x2: 180,
    y2: 68,
    color: ink,
    thickness: 12,
    antialias: true,
  );
  return _entryFromImage(image);
}

ThumbnailEntry _videoCoverEntry(String name) {
  final image = _gradientImage(name, ThumbnailKind.video);
  img.fillCircle(
    image,
    x: 128,
    y: 124,
    radius: 48,
    color: img.ColorRgba8(255, 255, 255, 32),
    antialias: true,
  );
  img.fillPolygon(
    image,
    vertices: [
      img.Point(110, 98),
      img.Point(110, 150),
      img.Point(158, 124),
    ],
    color: img.ColorRgba8(255, 255, 255, 235),
  );
  return _entryFromImage(image);
}

void _drawBadgePill(
  img.Image image,
  String badge, {
  required int x,
  required int y,
  required int maxWidth,
  required img.BitmapFont font,
  required img.Color background,
}) {
  final fitted = _fitText(badge, font, maxWidth - 24);
  final textWidth = _textWidth(font, fitted);
  final width = math.min(maxWidth, textWidth + 24);
  final height = _lineHeight(font) + 12;
  img.fillRect(
    image,
    x1: x,
    y1: y,
    x2: x + width,
    y2: y + height,
    color: background,
    radius: 10,
  );
  final textX = x + (width - textWidth) ~/ 2;
  final textY = y + (height - _lineHeight(font)) ~/ 2;
  img.drawString(
    image,
    fitted,
    font: font,
    x: textX,
    y: textY,
    color: img.ColorRgba8(255, 255, 255, 255),
  );
}

void _drawCenteredText(
  img.Image image,
  String text,
  img.BitmapFont font,
  int centerY,
  img.Color color,
) {
  final width = _textWidth(font, text);
  final x = math.max(0, (image.width - width) ~/ 2);
  final y = centerY - _lineHeight(font) ~/ 2;
  img.drawString(image, text, font: font, x: x, y: y, color: color);
}

img.BitmapFont _badgeFont(
  String badge, {
  required int maxWidth,
  bool allowLarge = true,
}) {
  if (allowLarge && _textWidth(img.arial48, badge) <= maxWidth) {
    return img.arial48;
  }
  if (_textWidth(img.arial24, badge) <= maxWidth) return img.arial24;
  return img.arial14;
}

int _textWidth(img.BitmapFont font, String text) {
  var width = 0;
  for (final unit in text.codeUnits) {
    width += font.characters[unit]?.xAdvance ?? font.base ~/ 2;
  }
  return width;
}

int _lineHeight(img.BitmapFont font) =>
    font.lineHeight > 0 ? font.lineHeight : math.max(14, font.size);

String _fitText(String text, img.BitmapFont font, int maxWidth) {
  if (text.isEmpty || _textWidth(font, text) <= maxWidth) return text;
  const ellipsis = '...';
  final ellipsisWidth = _textWidth(font, ellipsis);
  if (ellipsisWidth >= maxWidth) return ellipsis;
  final out = StringBuffer();
  var width = 0;
  for (final unit in text.codeUnits) {
    final charWidth = font.characters[unit]?.xAdvance ?? font.base ~/ 2;
    if (width + charWidth + ellipsisWidth > maxWidth) break;
    out.writeCharCode(unit);
    width += charWidth;
  }
  return '$out...';
}

String _printable(String input, {required String replacement}) {
  final out = StringBuffer();
  for (final unit in input.codeUnits) {
    if (unit >= 0x20 && unit <= 0x7e) {
      out.writeCharCode(unit);
    } else {
      out.write(replacement);
    }
  }
  return out.toString();
}

ThumbnailEntry _entryFromImage(img.Image image) {
  return ThumbnailEntry(
    color: _averageColorOfImage(image),
    jpegBytes: img.encodeJpg(image, quality: 75),
  );
}

List<int> _averageColorOfImage(img.Image image) {
  final total = image.width * image.height;
  if (total <= 0) return const [0, 0, 0];
  var red = 0;
  var green = 0;
  var blue = 0;
  var count = 0;
  for (var pixel = 0; pixel < total; pixel += 16) {
    final point = image.getPixel(pixel % image.width, pixel ~/ image.width);
    red += point.r.toInt();
    green += point.g.toInt();
    blue += point.b.toInt();
    count++;
  }
  if (count == 0) return const [0, 0, 0];
  return [red ~/ count, green ~/ count, blue ~/ count];
}
