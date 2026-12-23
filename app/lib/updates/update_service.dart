import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const String updateChannelName = 'orbit/updater';
const String updateLatestReleaseUrl =
    'https://api.github.com/repos/joeythecoffeeguy/orbit/releases/latest';

const int _maxReleaseBytes = 1024 * 1024;
const int _maxApkBytes = 256 * 1024 * 1024;
const int _downloadSlackBytes = 1024;
const Set<String> _allowedUpdateHosts = {
  'github.com',
  'api.github.com',
  'objects.githubusercontent.com',
  'release-assets.githubusercontent.com',
  'github-releases.githubusercontent.com',
};
const Set<int> _redirectStatusCodes = {301, 302, 303, 307, 308};

final RegExp _sha256Pattern = RegExp(r'^[0-9a-f]{64}$');

bool _isAllowedUpdateUri(Uri uri) {
  if (!uri.isScheme('https')) return false;
  if (uri.userInfo.isNotEmpty) return false;
  return _allowedUpdateHosts.contains(uri.host.toLowerCase());
}

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => 'UpdateException: $message';
}

/// Semver value with build metadata ignored and pre-release precedence.
class OrbitVersion implements Comparable<OrbitVersion> {
  const OrbitVersion(this.major, this.minor, this.patch,
      [this.preRelease = '']);

  final int major;
  final int minor;
  final int patch;
  final String preRelease;

  static const int _maxPreReleaseLength = 64;
  static final RegExp _preReleasePattern =
      RegExp(r'^[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*$');

  static OrbitVersion? parse(String input) {
    var value = input.trim();
    if (value.startsWith('v') || value.startsWith('V')) {
      value = value.substring(1);
    }
    final plus = value.indexOf('+');
    if (plus >= 0) value = value.substring(0, plus);
    String preRelease = '';
    final dash = value.indexOf('-');
    if (dash >= 0) {
      preRelease = value.substring(dash + 1);
      value = value.substring(0, dash);
      if (preRelease.length > _maxPreReleaseLength ||
          !_preReleasePattern.hasMatch(preRelease)) {
        return null;
      }
    }
    final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)$').firstMatch(value);
    if (match == null) return null;
    final major = int.tryParse(match.group(1)!);
    final minor = int.tryParse(match.group(2)!);
    final patch = int.tryParse(match.group(3)!);
    if (major == null || minor == null || patch == null) return null;
    return OrbitVersion(major, minor, patch, preRelease);
  }

  String get canonical =>
      '$major.$minor.$patch${preRelease.isEmpty ? '' : '-$preRelease'}';

  @override
  int compareTo(OrbitVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    if (preRelease == other.preRelease) return 0;
    if (preRelease.isEmpty) return 1;
    if (other.preRelease.isEmpty) return -1;
    final left = preRelease.split('.');
    final right = other.preRelease.split('.');
    final count = left.length < right.length ? left.length : right.length;
    for (var i = 0; i < count; i++) {
      final a = left[i];
      final b = right[i];
      final aNumber = int.tryParse(a);
      final bNumber = int.tryParse(b);
      if (aNumber != null && bNumber != null) {
        final cmp = aNumber.compareTo(bNumber);
        if (cmp != 0) return cmp;
      } else if (aNumber != null) {
        return -1;
      } else if (bNumber != null) {
        return 1;
      } else {
        final cmp = a.compareTo(b);
        if (cmp != 0) return cmp;
      }
    }
    return left.length.compareTo(right.length);
  }

  bool operator >(OrbitVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is OrbitVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch, preRelease);
}

/// One parsed GitHub release with APK download details.
class UpdateRelease {
  const UpdateRelease({
    required this.version,
    required this.tagName,
    required this.name,
    required this.body,
    required this.assetName,
    required this.downloadUrl,
    this.expectedSha256,
    this.assetSize,
  });

  final String version;
  final String tagName;
  final String name;
  final String body;
  final String assetName;
  final Uri downloadUrl;
  final String? expectedSha256;
  final int? assetSize;

  static UpdateRelease parse(Map<String, dynamic> json) {
    final tagName = _string(json['tag_name']);
    final name = _string(json['name']);
    final parsed = _versionFrom(tagName) ?? _versionFrom(name);
    if (parsed == null) {
      throw const UpdateException('Release version could not be read.');
    }
    final body = _string(json['body']);
    final assets = <Map<String, dynamic>>[];
    final rawAssets = json['assets'];
    if (rawAssets is List) {
      for (final item in rawAssets) {
        if (item is Map) assets.add(Map<String, dynamic>.from(item));
      }
    }
    Map<String, dynamic>? asset;
    for (final candidate in assets) {
      if (_string(candidate['name']) == 'Orbit.apk') {
        asset = candidate;
        break;
      }
    }
    if (asset == null) {
      for (final candidate in assets) {
        if (_string(candidate['name']).toLowerCase().endsWith('.apk')) {
          asset = candidate;
          break;
        }
      }
    }
    if (asset == null) {
      throw const UpdateException('Release has no APK asset.');
    }
    final assetName = _string(asset['name']);
    final url = _string(asset['browser_download_url']);
    final downloadUri = Uri.tryParse(url);
    if (url.isEmpty || downloadUri == null) {
      throw const UpdateException('Release APK has no download link.');
    }
    if (!_isAllowedUpdateUri(downloadUri)) {
      throw const UpdateException('Release APK download link is not allowed.');
    }
    final digest = _shaFromDigest(asset['digest']) ??
        _shaFromBody(body, assetName: assetName);
    if (digest == null) {
      throw const UpdateException('Release APK has no SHA-256 checksum.');
    }
    final size = asset['size'];
    return UpdateRelease(
      version: parsed.canonical,
      tagName: tagName.isNotEmpty ? tagName : 'v${parsed.canonical}',
      name: name.isNotEmpty ? name : tagName,
      body: body,
      assetName: assetName,
      downloadUrl: downloadUri,
      expectedSha256: digest,
      assetSize: size is num && size > 0 ? size.toInt() : null,
    );
  }

  static String _string(Object? value) => value is String ? value.trim() : '';

  static OrbitVersion? _versionFrom(String text) {
    if (text.isEmpty) return null;
    final direct = OrbitVersion.parse(text);
    if (direct != null) return direct;
    final match = RegExp(
      r'[vV]?(\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?)',
    ).firstMatch(text);
    return match == null ? null : OrbitVersion.parse(match.group(1)!);
  }

  static String? _shaFromDigest(Object? raw) {
    if (raw is! String) return null;
    final match = RegExp(
      r'^sha256:([0-9a-fA-F]{64})$',
      caseSensitive: false,
    ).firstMatch(raw.trim());
    return match?.group(1)?.toLowerCase();
  }

  static String? _shaFromBody(String body, {String? assetName}) {
    final trimmedName = assetName?.trim();
    final target = (trimmedName != null && trimmedName.isNotEmpty)
        ? RegExp.escape(trimmedName)
        : r'Orbit\.apk';
    final match = RegExp(
      'SHA-256 of\\s+`$target`\\s*[:.]?\\s*`?([0-9a-fA-F]{64})`?',
      caseSensitive: false,
    ).firstMatch(body);
    return match?.group(1)?.toLowerCase();
  }
}

/// Minimal streaming response so tests can inject a fake HTTP client.
class UpdateHttpResponse {
  const UpdateHttpResponse({
    required this.statusCode,
    required this.body,
    this.contentLength,
    this.close,
  });

  final int statusCode;
  final Stream<List<int>> body;
  final int? contentLength;
  final void Function()? close;
}

abstract class UpdateHttpClient {
  Future<UpdateHttpResponse> get(
    Uri uri, {
    Map<String, String> headers = const {},
  });
}

class IoUpdateHttpClient implements UpdateHttpClient {
  const IoUpdateHttpClient();

  static const Duration _connectionTimeout = Duration(seconds: 15);
  static const Duration _idleTimeout = Duration(seconds: 30);
  static const int _maxRedirects = 5;

  @override
  Future<UpdateHttpResponse> get(
    Uri uri, {
    Map<String, String> headers = const {},
  }) async {
    final client = HttpClient()
      ..connectionTimeout = _connectionTimeout
      ..idleTimeout = _idleTimeout;
    try {
      var current = uri;
      for (var redirects = 0;; redirects++) {
        final request = await client.getUrl(current);
        request.followRedirects = false;
        headers.forEach((key, value) => request.headers.set(key, value));
        final response = await request.close();
        if (_redirectStatusCodes.contains(response.statusCode)) {
          final location = response.headers.value(HttpHeaders.locationHeader);
          try {
            await response.drain<void>();
          } on Object {
            // Draining the redirect body is best effort.
          }
          if (location == null || location.trim().isEmpty) {
            throw const UpdateException('Request redirect was not valid.');
          }
          final next = current.resolve(location.trim());
          if (!_isAllowedUpdateUri(next)) {
            throw const UpdateException(
              'Request redirected to an untrusted host.',
            );
          }
          if (redirects >= _maxRedirects) {
            throw const UpdateException('Too many request redirects.');
          }
          current = next;
          continue;
        }
        return UpdateHttpResponse(
          statusCode: response.statusCode,
          contentLength:
              response.contentLength >= 0 ? response.contentLength : null,
          body: response,
          close: () => client.close(force: true),
        );
      }
    } on Object {
      client.close(force: true);
      rethrow;
    }
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

class UpdateService {
  UpdateService({
    UpdateHttpClient? httpClient,
    Future<Directory> Function()? temporaryDirectory,
    MethodChannel? channel,
    this.latestReleaseUrl = updateLatestReleaseUrl,
    this.streamTimeout = const Duration(seconds: 30),
    this.maxDownloadDuration = const Duration(minutes: 15),
  })  : _http = httpClient ?? const IoUpdateHttpClient(),
        _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory,
        _channel = channel ?? const MethodChannel(updateChannelName);

  static const String channelName = updateChannelName;
  static const Map<String, String> _releaseHeaders = {
    'Accept': 'application/vnd.github+json',
    'User-Agent': 'Orbit',
  };

  final UpdateHttpClient _http;
  final Future<Directory> Function() _temporaryDirectory;
  final MethodChannel _channel;
  final String latestReleaseUrl;
  final Duration streamTimeout;
  final Duration maxDownloadDuration;

  Future<String?> getCurrentVersion() async {
    try {
      final value = await _channel.invokeMethod<String>('getVersionName');
      if (value == null) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> canInstallPackages() async {
    try {
      final value = await _channel.invokeMethod<bool>('canInstallPackages');
      return value ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openInstallPermissionSettings() async {
    try {
      final value =
          await _channel.invokeMethod<bool>('openInstallPermissionSettings');
      return value ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> installApk(String path) async {
    final value = await _channel.invokeMethod<bool>(
      'installApk',
      {'path': path},
    );
    return value ?? false;
  }

  Future<UpdateRelease?> checkForUpdate(String currentVersion) async {
    final current = OrbitVersion.parse(currentVersion);
    if (current == null) {
      throw const UpdateException('Current app version is not valid.');
    }
    final releaseUri = Uri.tryParse(latestReleaseUrl);
    if (releaseUri == null || !_isAllowedUpdateUri(releaseUri)) {
      throw const UpdateException('Release check URL is not allowed.');
    }
    UpdateHttpResponse? response;
    try {
      response = await _http.get(
        releaseUri,
        headers: _releaseHeaders,
      );
      if (response.statusCode != 200) {
        throw UpdateException(
          'Release check failed with status ${response.statusCode}.',
        );
      }
      final contentLength = response.contentLength;
      if (contentLength != null && contentLength > _maxReleaseBytes) {
        throw const UpdateException('Release response is too large.');
      }
      final rawBytes = await _readReleaseBody(response.body);
      final decoded = jsonDecode(utf8.decode(rawBytes));
      if (decoded is! Map) {
        throw const UpdateException('Release response is not valid.');
      }
      final release = UpdateRelease.parse(Map<String, dynamic>.from(decoded));
      final releaseVersion = OrbitVersion.parse(release.version);
      if (releaseVersion == null) {
        throw const UpdateException('Release version could not be read.');
      }
      return releaseVersion > current ? release : null;
    } on FormatException {
      throw const UpdateException('Release response is not valid.');
    } on TimeoutException {
      throw const UpdateException('Release check timed out.');
    } finally {
      response?.close?.call();
    }
  }

  Future<List<int>> _readReleaseBody(Stream<List<int>> body) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in body.timeout(streamTimeout)) {
      if (chunk.isEmpty) continue;
      if (builder.length + chunk.length > _maxReleaseBytes) {
        throw const UpdateException('Release response is too large.');
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  Future<File> download(
    UpdateRelease release, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final expected = release.expectedSha256?.trim().toLowerCase();
    if (expected == null || !_sha256Pattern.hasMatch(expected)) {
      throw const UpdateException('Update checksum is missing or invalid.');
    }
    if (!_isAllowedUpdateUri(release.downloadUrl)) {
      throw const UpdateException('Update download link is not allowed.');
    }
    final version = OrbitVersion.parse(release.version);
    if (version == null) {
      throw const UpdateException('Update version is not valid.');
    }
    final assetSize = release.assetSize;
    if (assetSize != null && (assetSize <= 0 || assetSize > _maxApkBytes)) {
      throw const UpdateException('Update file size is not valid.');
    }
    final root = await _temporaryDirectory();
    final directory = Directory(p.join(root.path, 'updates'));
    await directory.create(recursive: true);
    final target =
        File(p.join(directory.path, 'Orbit-${version.canonical}.apk'));
    if (!p.isWithin(
      p.canonicalize(directory.path),
      p.canonicalize(target.path),
    )) {
      throw const UpdateException('Update path is not valid.');
    }

    if (await target.exists()) {
      if (await _fileDigest(target) == expected) {
        final size = await target.length();
        onProgress?.call(size, size);
        return target;
      }
      await _deleteQuietly(target);
    }

    final partial = File('${target.path}.part');
    await _deleteQuietly(partial);
    UpdateHttpResponse? response;
    IOSink? sink;
    var received = 0;
    final maxBytes = assetSize != null
        ? (assetSize + _downloadSlackBytes > _maxApkBytes
            ? _maxApkBytes
            : assetSize + _downloadSlackBytes)
        : _maxApkBytes;
    int? total = assetSize;
    final digestSink = _DigestSink();
    final hash = sha256.startChunkedConversion(digestSink);
    try {
      response = await _http.get(
        release.downloadUrl,
        headers: const {'User-Agent': 'Orbit'},
      );
      if (response.statusCode != 200) {
        throw UpdateException(
          'Download failed with status ${response.statusCode}.',
        );
      }
      final contentLength = response.contentLength;
      if (contentLength != null && contentLength > maxBytes) {
        throw const UpdateException('The update file is too large.');
      }
      if (contentLength != null &&
          assetSize != null &&
          contentLength != assetSize) {
        throw const UpdateException('The update file size did not match.');
      }
      total = contentLength ?? total;
      sink = partial.openWrite();
      final stopwatch = Stopwatch()..start();
      final iterator = StreamIterator<List<int>>(response.body);
      try {
        while (true) {
          final remaining = maxDownloadDuration - stopwatch.elapsed;
          if (remaining <= Duration.zero) {
            throw const UpdateException('Download timed out.');
          }
          final wait = remaining < streamTimeout ? remaining : streamTimeout;
          final hasNext = await iterator.moveNext().timeout(wait);
          if (!hasNext) break;
          final chunk = iterator.current;
          if (chunk.isEmpty) continue;
          if (received + chunk.length > maxBytes) {
            throw const UpdateException('The update file is too large.');
          }
          sink.add(chunk);
          hash.add(chunk);
          received += chunk.length;
          onProgress?.call(received, total);
        }
      } finally {
        await iterator.cancel();
      }
      await sink.flush();
      await sink.close();
      sink = null;
      hash.close();
      final digest = digestSink.value?.toString();
      if (digest == null) {
        throw const UpdateException('Could not verify the update.');
      }
      if (digest != expected) {
        throw const UpdateException(
          'The update file did not match its checksum.',
        );
      }
      if (assetSize != null && received != assetSize) {
        throw const UpdateException('The update file size did not match.');
      }
      if (contentLength != null && received != contentLength) {
        throw const UpdateException('The update file size did not match.');
      }
      if (await target.exists()) await _deleteQuietly(target);
      await partial.rename(target.path);
      if (total == null || total != received) {
        onProgress?.call(received, total);
      }
      return target;
    } on Object catch (error) {
      try {
        await sink?.close();
      } on Object {
        // Best effort cleanup before deleting the partial file.
      }
      await _deleteQuietly(partial);
      await _deleteQuietly(target);
      if (error is UpdateException) rethrow;
      throw UpdateException('Download failed: $error');
    } finally {
      response?.close?.call();
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // A leftover temp file must not mask the original failure.
    }
  }

  Future<String> _fileDigest(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }
}
