import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/updates/update_controller.dart';
import 'package:orbit/updates/update_service.dart';
import 'package:orbit/updates/update_sheet.dart';
import 'package:path/path.dart' as p;

import 'ui_harness.dart';

// Restores the real dart:io client in tests that use a local HttpServer.
class _RealHttpOverrides extends HttpOverrides {}

class FakeHttpClient implements UpdateHttpClient {
  FakeHttpClient(this.handler);

  final Future<UpdateHttpResponse> Function(
    Uri uri,
    Map<String, String> headers,
  ) handler;
  final List<Uri> requests = [];
  final List<Map<String, String>> requestHeaders = [];

  @override
  Future<UpdateHttpResponse> get(
    Uri uri, {
    Map<String, String> headers = const {},
  }) {
    requests.add(uri);
    requestHeaders.add(Map<String, String>.from(headers));
    return handler(uri, headers);
  }
}

UpdateHttpResponse jsonResponse(Map<String, dynamic> json) {
  final bytes = utf8.encode(jsonEncode(json));
  return UpdateHttpResponse(
    statusCode: 200,
    contentLength: bytes.length,
    body: Stream<List<int>>.value(bytes),
  );
}

Map<String, dynamic> releaseJson({
  String tag = 'v0.19.0',
  String name = 'Orbit 0.19.0',
  String body = '# Orbit 0.19.0\n\n- Faster sync',
  String digest =
      'sha256:0000000000000000000000000000000000000000000000000000000000000000',
  String downloadUrl =
      'https://github.com/SachinD6/orbit/releases/download/v0.19.0/Orbit.apk',
  List<Map<String, dynamic>>? assets,
}) {
  return {
    'tag_name': tag,
    'name': name,
    'body': body,
    'assets': assets ??
        [
          {
            'name': 'Orbit.apk',
            'browser_download_url': downloadUrl,
            'size': 4,
            'digest': digest,
          },
        ],
  };
}

UpdateRelease makeRelease({
  String version = '0.19.0',
  String body = '# Orbit 0.19.0\n\n- Faster sync',
}) {
  return UpdateRelease(
    version: version,
    tagName: 'v$version',
    name: 'Orbit $version',
    body: body,
    assetName: 'Orbit.apk',
    downloadUrl: Uri.parse(
      'https://github.com/SachinD6/orbit/releases/download/v$version/Orbit.apk',
    ),
    expectedSha256: 'a' * 64,
    assetSize: 100,
  );
}

class FakeUpdateService extends UpdateService {
  FakeUpdateService({
    this.version = '0.18.0',
    this.release,
    this.checkError,
    this.downloadError,
    this.installError,
    this.allowed = true,
    String? filePath,
  }) : _filePath = filePath;

  String? version;
  UpdateRelease? release;
  Object? checkError;
  Object? downloadError;
  Object? installError;
  bool allowed;
  String? _filePath;
  String get filePath => _filePath ??= p.join(
        Directory.systemTemp.createTempSync('orbit-update-fake-').path,
        'Orbit-0.19.0.apk',
      );
  int checkCalls = 0;
  int downloadCalls = 0;
  int installCalls = 0;
  int openSettingsCalls = 0;
  final List<String> installedPaths = [];

  @override
  Future<String?> getCurrentVersion() async => version;

  @override
  Future<UpdateRelease?> checkForUpdate(String currentVersion) async {
    checkCalls++;
    final error = checkError;
    if (error != null) throw error;
    return release;
  }

  @override
  Future<File> download(
    UpdateRelease release, {
    void Function(int received, int? total)? onProgress,
  }) async {
    downloadCalls++;
    onProgress?.call(50, 100);
    final error = downloadError;
    if (error != null) throw error;
    onProgress?.call(100, 100);
    final file = File(filePath);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(const [1]);
    return file;
  }

  @override
  Future<bool> canInstallPackages() async => allowed;

  @override
  Future<bool> openInstallPermissionSettings() async {
    openSettingsCalls++;
    return true;
  }

  @override
  Future<bool> installApk(String path) async {
    installCalls++;
    final error = installError;
    if (error != null) throw error;
    installedPaths.add(path);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('version parsing and comparison', () {
    test('accepts v prefix and ignores build metadata', () {
      final older = OrbitVersion.parse('0.18.0')!;
      final newer = OrbitVersion.parse('v0.19.0')!;
      expect(newer > older, isTrue);
      expect(older.compareTo(newer), lessThan(0));
      expect(
        OrbitVersion.parse('0.19.0+abc123'),
        equals(OrbitVersion.parse('v0.19.0')),
      );
      expect(
        OrbitVersion.parse('0.19.0-beta')!
            .compareTo(OrbitVersion.parse('0.19.0')!),
        lessThan(0),
      );
      expect(OrbitVersion.parse('nightly'), isNull);
      expect(OrbitVersion.parse('1.2'), isNull);
    });

    test('rejects unsafe pre-release strings', () {
      expect(OrbitVersion.parse('0.19.0-rc.1')?.canonical, '0.19.0-rc.1');
      for (final value in [
        '0.19.0-../escape',
        '0.19.0-..',
        '0.19.0-rc/1',
        r'0.19.0-rc\1',
        '0.19.0-',
        '0.19.0-a..b',
        '0.19.0-${'a' * 65}',
      ]) {
        expect(OrbitVersion.parse(value), isNull, reason: value);
      }
    });
  });

  group('release parsing and version checks', () {
    test('fetches latest release with required headers and digest', () async {
      final digest = 'A' * 64;
      final client = FakeHttpClient(
        (uri, headers) async =>
            jsonResponse(releaseJson(digest: 'sha256:$digest')),
      );
      final service = UpdateService(httpClient: client);
      final release = await service.checkForUpdate('0.18.0');

      expect(release, isNotNull);
      expect(release!.version, '0.19.0');
      expect(release.tagName, 'v0.19.0');
      expect(release.expectedSha256, digest.toLowerCase());
      expect(release.assetName, 'Orbit.apk');
      expect(client.requests.single.toString(), updateLatestReleaseUrl);
      expect(
        client.requestHeaders.single['Accept'],
        'application/vnd.github+json',
      );
      expect(client.requestHeaders.single['User-Agent'], 'Orbit');
    });

    test('falls back to body sha256 and selects Orbit.apk', () async {
      final digest = 'b' * 64;
      final client = FakeHttpClient(
        (uri, headers) async => jsonResponse(
          releaseJson(
            body: '# Orbit 0.19.0\n\nSHA-256 of `Orbit.apk`. `$digest`',
            assets: [
              {
                'name': 'Other.apk',
                'browser_download_url':
                    'https://github.com/SachinD6/orbit/releases/download/v0.19.0/Other.apk',
                'size': 10,
              },
              {
                'name': 'Orbit.apk',
                'browser_download_url':
                    'https://github.com/SachinD6/orbit/releases/download/v0.19.0/Orbit.apk',
                'size': 20,
              },
            ],
          ),
        ),
      );
      final release =
          await UpdateService(httpClient: client).checkForUpdate('0.18.0');
      expect(release!.expectedSha256, digest);
      expect(release.assetName, 'Orbit.apk');
      expect(
        release.downloadUrl.toString(),
        'https://github.com/SachinD6/orbit/releases/download/v0.19.0/Orbit.apk',
      );
    });

    test('falls back to the first apk asset', () async {
      final client = FakeHttpClient(
        (uri, headers) async => jsonResponse(
          releaseJson(
            assets: [
              {
                'name': 'notes.txt',
                'browser_download_url':
                    'https://github.com/SachinD6/orbit/releases/download/v0.19.0/notes.txt',
              },
              {
                'name': 'Custom.apk',
                'browser_download_url':
                    'https://github.com/SachinD6/orbit/releases/download/v0.19.0/Custom.apk',
                'digest': 'sha256:${'c' * 64}',
              },
              {
                'name': 'Later.apk',
                'browser_download_url':
                    'https://github.com/SachinD6/orbit/releases/download/v0.19.0/Later.apk',
              },
            ],
          ),
        ),
      );
      final release =
          await UpdateService(httpClient: client).checkForUpdate('0.18.0');
      expect(release!.assetName, 'Custom.apk');
    });

    test('rejects release without digest or secure download host', () async {
      final missingDigest = FakeHttpClient(
        (uri, headers) async => jsonResponse(releaseJson(digest: '')),
      );
      await expectLater(
        UpdateService(httpClient: missingDigest).checkForUpdate('0.18.0'),
        throwsA(isA<UpdateException>()),
      );

      for (final url in [
        'http://github.com/SachinD6/orbit/releases/download/v0.19.0/Orbit.apk',
        'https://example.test/Orbit.apk',
        'https://github.com.evil.test/Orbit.apk',
      ]) {
        final badHost = FakeHttpClient(
          (uri, headers) async => jsonResponse(releaseJson(downloadUrl: url)),
        );
        await expectLater(
          UpdateService(httpClient: badHost).checkForUpdate('0.18.0'),
          throwsA(isA<UpdateException>()),
          reason: url,
        );
      }
    });

    test('rejects release bodies over 1 MiB and times out stalled streams',
        () async {
      final oversizedBytes = List<int>.filled(1024 * 1024 + 1, 0x20);
      final oversized = FakeHttpClient(
        (uri, headers) async => UpdateHttpResponse(
          statusCode: 200,
          contentLength: oversizedBytes.length,
          body: Stream<List<int>>.value(oversizedBytes),
        ),
      );
      await expectLater(
        UpdateService(httpClient: oversized).checkForUpdate('0.18.0'),
        throwsA(isA<UpdateException>()),
      );

      final stalledBody = StreamController<List<int>>();
      addTearDown(stalledBody.close);
      final stalled = FakeHttpClient(
        (uri, headers) async => UpdateHttpResponse(
          statusCode: 200,
          body: stalledBody.stream,
        ),
      );
      final service = UpdateService(
        httpClient: stalled,
        streamTimeout: const Duration(milliseconds: 50),
      );
      await expectLater(
        service.checkForUpdate('0.18.0'),
        throwsA(isA<UpdateException>()),
      );
    });

    test('ignores older and equal versions', () async {
      final client = FakeHttpClient(
        (uri, headers) async => jsonResponse(releaseJson()),
      );
      final service = UpdateService(httpClient: client);
      expect(await service.checkForUpdate('0.19.0'), isNull);
      expect(await service.checkForUpdate('0.20.0'), isNull);
      expect((await service.checkForUpdate('0.18.0'))!.version, '0.19.0');
    });

    test('errors on missing asset, unparsable version, and bad status',
        () async {
      final missingAsset = FakeHttpClient(
        (uri, headers) async => jsonResponse(
          releaseJson(assets: [
            {
              'name': 'notes.txt',
              'browser_download_url': 'https://example.test/notes.txt',
            },
          ]),
        ),
      );
      await expectLater(
        UpdateService(httpClient: missingAsset).checkForUpdate('0.18.0'),
        throwsA(isA<UpdateException>()),
      );

      final badVersion = FakeHttpClient(
        (uri, headers) async =>
            jsonResponse(releaseJson(tag: 'nightly', name: 'Nightly')),
      );
      await expectLater(
        UpdateService(httpClient: badVersion).checkForUpdate('0.18.0'),
        throwsA(isA<UpdateException>()),
      );

      final badStatus = FakeHttpClient(
        (uri, headers) async => UpdateHttpResponse(
          statusCode: 500,
          body: Stream<List<int>>.value(utf8.encode('oops')),
        ),
      );
      await expectLater(
        UpdateService(httpClient: badStatus).checkForUpdate('0.18.0'),
        throwsA(isA<UpdateException>()),
      );
    });

    test('rejects untrusted latestReleaseUrl before making a request',
        () async {
      final client = FakeHttpClient(
        (uri, headers) async => throw StateError('unexpected request'),
      );
      for (final url in const [
        'http://api.github.com/repos/SachinD6/orbit/releases/latest',
        'https://evil.example/releases/latest',
        'https://user:pass@api.github.com/repos/SachinD6/orbit/releases/latest',
        'not a valid uri :::',
      ]) {
        await expectLater(
          UpdateService(httpClient: client, latestReleaseUrl: url)
              .checkForUpdate('0.18.0'),
          throwsA(isA<UpdateException>()),
          reason: url,
        );
      }
      expect(client.requests, isEmpty);
    });

    test('matches body sha256 against the selected asset name', () async {
      final otherDigest = 'd' * 64;
      final selectedDigest = 'e' * 64;
      final mismatchClient = FakeHttpClient(
        (uri, headers) async => jsonResponse(
          releaseJson(
            body: 'SHA-256 of `Orbit.apk`: `$otherDigest`',
            assets: [
              {
                'name': 'Orbit-arm64.apk',
                'browser_download_url':
                    'https://github.com/SachinD6/orbit/releases/download/v0.19.0/Orbit-arm64.apk',
                'size': 10,
              },
            ],
          ),
        ),
      );
      await expectLater(
        UpdateService(httpClient: mismatchClient).checkForUpdate('0.18.0'),
        throwsA(isA<UpdateException>()),
      );

      final matchingClient = FakeHttpClient(
        (uri, headers) async => jsonResponse(
          releaseJson(
            body:
                'SHA-256 of `Orbit.apk`: `$otherDigest`\nSHA-256 of `Orbit-arm64.apk`: `$selectedDigest`',
            assets: [
              {
                'name': 'Orbit-arm64.apk',
                'browser_download_url':
                    'https://github.com/SachinD6/orbit/releases/download/v0.19.0/Orbit-arm64.apk',
                'size': 10,
              },
            ],
          ),
        ),
      );
      final release = await UpdateService(httpClient: matchingClient)
          .checkForUpdate('0.18.0');
      expect(release!.assetName, 'Orbit-arm64.apk');
      expect(release.expectedSha256, selectedDigest);
    });
  });

  group('download', () {
    late Directory temp;

    UpdateRelease buildRelease({
      String version = '0.19.0',
      bool omitSha = false,
      String? expectedSha256,
      String downloadUrl =
          'https://github.com/SachinD6/orbit/releases/download/v0.19.0/Orbit.apk',
      int? assetSize = 100,
    }) {
      return UpdateRelease(
        version: version,
        tagName: 'v$version',
        name: 'Orbit $version',
        body: '',
        assetName: 'Orbit.apk',
        downloadUrl: Uri.parse(downloadUrl),
        expectedSha256: omitSha ? null : (expectedSha256 ?? 'a' * 64),
        assetSize: assetSize,
      );
    }

    setUp(() {
      temp = Directory.systemTemp.createTempSync('orbit-update-test-');
    });

    tearDown(() {
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });

    test('streams with progress and verifies sha256', () async {
      final bytes = List<int>.generate(100 * 1024, (i) => i % 251);
      final digest = sha256.convert(bytes).toString();
      final chunks = [
        bytes.sublist(0, 40000),
        bytes.sublist(40000, 80000),
        bytes.sublist(80000),
      ];
      final client = FakeHttpClient(
        (uri, headers) async => UpdateHttpResponse(
          statusCode: 200,
          contentLength: bytes.length,
          body: Stream<List<int>>.fromIterable(chunks),
        ),
      );
      final service = UpdateService(
        httpClient: client,
        temporaryDirectory: () async => temp,
      );
      final release = buildRelease(
        expectedSha256: digest,
        assetSize: bytes.length,
      );
      final received = <int>[];
      final totals = <int?>[];
      final file = await service.download(
        release,
        onProgress: (got, total) {
          received.add(got);
          totals.add(total);
        },
      );

      expect(
        file.path,
        p.join(temp.path, 'updates', 'Orbit-0.19.0.apk'),
      );
      expect(await file.readAsBytes(), bytes);
      expect(received, [40000, 80000, bytes.length]);
      expect(totals, [bytes.length, bytes.length, bytes.length]);

      await service.download(release, onProgress: (got, total) {});
      expect(client.requests, hasLength(1));
    });

    test('deletes the file on sha256 mismatch', () async {
      final bytes = utf8.encode('not the expected bytes');
      final client = FakeHttpClient(
        (uri, headers) async => UpdateHttpResponse(
          statusCode: 200,
          contentLength: bytes.length,
          body: Stream<List<int>>.value(bytes),
        ),
      );
      final service = UpdateService(
        httpClient: client,
        temporaryDirectory: () async => temp,
      );
      final release = buildRelease(
        expectedSha256: '0' * 64,
        assetSize: bytes.length,
      );

      await expectLater(
        service.download(release),
        throwsA(isA<UpdateException>()),
      );
      final target = File(p.join(temp.path, 'updates', 'Orbit-0.19.0.apk'));
      expect(target.existsSync(), isFalse);
      expect(File('${target.path}.part').existsSync(), isFalse);
    });

    test('rejects missing digest, unsafe links, and malicious versions',
        () async {
      final client = FakeHttpClient(
        (uri, headers) async => throw StateError('unexpected request'),
      );
      final service = UpdateService(
        httpClient: client,
        temporaryDirectory: () async => temp,
      );
      final invalid = [
        buildRelease(omitSha: true),
        buildRelease(expectedSha256: 'not-a-sha'),
        buildRelease(
          downloadUrl:
              'http://github.com/SachinD6/orbit/releases/download/v0.19.0/Orbit.apk',
        ),
        buildRelease(
          downloadUrl: 'https://example.test/Orbit.apk',
        ),
        buildRelease(
          downloadUrl: 'https://github.com.evil.test/Orbit.apk',
        ),
        buildRelease(version: '0.19.0-../escape'),
        buildRelease(version: '0.19.0-..'),
      ];
      for (final release in invalid) {
        await expectLater(
          service.download(release),
          throwsA(isA<UpdateException>()),
          reason: release.version,
        );
      }
      expect(client.requests, isEmpty);
      expect(
        Directory(p.join(temp.path, 'updates')).existsSync(),
        isFalse,
      );
    });

    test('rejects oversized, mismatched, and timed out downloads', () async {
      final bytes = List<int>.generate(100, (i) => i % 97);
      final digest = sha256.convert(bytes).toString();
      final target = File(p.join(temp.path, 'updates', 'Orbit-0.19.0.apk'));

      final metadataClient = FakeHttpClient(
        (uri, headers) async => throw StateError('unexpected request'),
      );
      await expectLater(
        UpdateService(
          httpClient: metadataClient,
          temporaryDirectory: () async => temp,
        ).download(
          buildRelease(
            expectedSha256: digest,
            assetSize: 256 * 1024 * 1024 + 1,
          ),
        ),
        throwsA(isA<UpdateException>()),
      );
      expect(metadataClient.requests, isEmpty);

      final mismatchClient = FakeHttpClient(
        (uri, headers) async => UpdateHttpResponse(
          statusCode: 200,
          body: Stream<List<int>>.value(bytes),
        ),
      );
      await expectLater(
        UpdateService(
          httpClient: mismatchClient,
          temporaryDirectory: () async => temp,
        ).download(
          buildRelease(
            expectedSha256: digest,
            assetSize: bytes.length + 1,
          ),
        ),
        throwsA(isA<UpdateException>()),
      );
      expect(target.existsSync(), isFalse);
      expect(File('${target.path}.part').existsSync(), isFalse);

      final capClient = FakeHttpClient(
        (uri, headers) async => UpdateHttpResponse(
          statusCode: 200,
          body: Stream<List<int>>.value(List<int>.filled(4096, 1)),
        ),
      );
      await expectLater(
        UpdateService(
          httpClient: capClient,
          temporaryDirectory: () async => temp,
        ).download(
          buildRelease(expectedSha256: digest, assetSize: 4),
        ),
        throwsA(isA<UpdateException>()),
      );
      expect(target.existsSync(), isFalse);

      final stalledBody = StreamController<List<int>>();
      addTearDown(stalledBody.close);
      final timeoutClient = FakeHttpClient(
        (uri, headers) async => UpdateHttpResponse(
          statusCode: 200,
          contentLength: 4,
          body: stalledBody.stream,
        ),
      );
      await expectLater(
        UpdateService(
          httpClient: timeoutClient,
          temporaryDirectory: () async => temp,
          streamTimeout: const Duration(milliseconds: 50),
        ).download(
          buildRelease(expectedSha256: digest, assetSize: 4),
        ),
        throwsA(isA<UpdateException>()),
      );
      expect(target.existsSync(), isFalse);
      expect(File('${target.path}.part').existsSync(), isFalse);

      final slowController = StreamController<List<int>>();
      addTearDown(slowController.close);
      final dripTimer = Timer.periodic(
        const Duration(milliseconds: 15),
        (_) {
          if (!slowController.isClosed) slowController.add(const [1]);
        },
      );
      addTearDown(dripTimer.cancel);
      final deadlineClient = FakeHttpClient(
        (uri, headers) async => UpdateHttpResponse(
          statusCode: 200,
          contentLength: 100,
          body: slowController.stream,
        ),
      );
      await expectLater(
        UpdateService(
          httpClient: deadlineClient,
          temporaryDirectory: () async => temp,
          streamTimeout: const Duration(seconds: 5),
          maxDownloadDuration: const Duration(milliseconds: 60),
        ).download(
          buildRelease(expectedSha256: digest, assetSize: 100),
        ),
        throwsA(isA<UpdateException>()),
      );
      dripTimer.cancel();
      expect(target.existsSync(), isFalse);
      expect(File('${target.path}.part').existsSync(), isFalse);
    });

    test('real http client streams from a local server', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      final bytes = List<int>.generate(4096, (i) => i % 97);
      server.listen((request) async {
        request.response.statusCode = 200;
        request.response.contentLength = bytes.length;
        request.response.add(bytes);
        await request.response.close();
      });
      final received = await HttpOverrides.runWithHttpOverrides(() async {
        final response = await const IoUpdateHttpClient().get(
          Uri.parse('http://127.0.0.1:${server.port}/Orbit.apk'),
        );
        try {
          expect(response.statusCode, 200);
          expect(response.contentLength, bytes.length);
          final result = <int>[];
          await for (final chunk in response.body) {
            result.addAll(chunk);
          }
          return result;
        } finally {
          response.close?.call();
        }
      }, _RealHttpOverrides());
      expect(received, bytes);
    });

    test('real http client rejects redirects to untrusted hosts', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((request) async {
        request.response.statusCode = 302;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          'https://evil.example/Orbit.apk',
        );
        await request.response.close();
      });
      await expectLater(
        HttpOverrides.runWithHttpOverrides(
          () => const IoUpdateHttpClient().get(
            Uri.parse('http://127.0.0.1:${server.port}/Orbit.apk'),
          ),
          _RealHttpOverrides(),
        ),
        throwsA(isA<UpdateException>()),
      );
    });
  });

  group('platform channel helpers', () {
    const channel = MethodChannel(updateChannelName);

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('current version returns null for missing plugin and platform errors',
        () async {
      final service = UpdateService();
      expect(await service.getCurrentVersion(), isNull);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'ERR');
      });
      expect(await service.getCurrentVersion(), isNull);
    });

    test('calls native methods and propagates install failures', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'getVersionName' => '0.18.0',
          'canInstallPackages' => false,
          'openInstallPermissionSettings' => true,
          'installApk' => true,
          _ => null,
        };
      });
      final service = UpdateService();
      expect(await service.getCurrentVersion(), '0.18.0');
      expect(await service.canInstallPackages(), isFalse);
      expect(await service.openInstallPermissionSettings(), isTrue);
      expect(await service.installApk('/tmp/update.apk'), isTrue);
      expect(
        calls.map((call) => call.method).toList(),
        [
          'getVersionName',
          'canInstallPackages',
          'openInstallPermissionSettings',
          'installApk',
        ],
      );
      expect(calls.last.arguments, {'path': '/tmp/update.apk'});

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'INSTALL_FAILED');
      });
      await expectLater(
        service.installApk('/tmp/update.apk'),
        throwsA(isA<PlatformException>()),
      );
    });
  });

  group('UpdateController', () {
    ProviderContainer makeContainer(FakeUpdateService service) {
      final container = ProviderContainer(
        overrides: [updateServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('transitions available to downloading, ready, and installing',
        () async {
      final service = FakeUpdateService(release: makeRelease());
      final container = makeContainer(service);
      final phases = <UpdatePhase>[];
      container.listen<UpdateState>(
        updateControllerProvider,
        (previous, next) => phases.add(next.phase),
      );
      final controller = container.read(updateControllerProvider.notifier);

      await controller.checkForUpdate();
      var state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.available);
      expect(state.release?.version, '0.19.0');
      expect(state.currentVersion, '0.18.0');
      expect(state.showBanner, isTrue);

      await controller.startUpdate();
      state = container.read(updateControllerProvider);
      expect(service.downloadCalls, 1);
      expect(service.installCalls, 1);
      expect(service.installedPaths, [service.filePath]);
      expect(state.phase, UpdatePhase.installing);
      expect(
        phases,
        containsAllInOrder([
          UpdatePhase.checking,
          UpdatePhase.available,
          UpdatePhase.downloading,
          UpdatePhase.readyToInstall,
          UpdatePhase.installing,
        ]),
      );

      await controller.onAppResumed();
      expect(
        container.read(updateControllerProvider).phase,
        UpdatePhase.readyToInstall,
      );
    });

    test('waits for install permission and auto-continues on resume', () async {
      final service = FakeUpdateService(
        release: makeRelease(),
        allowed: false,
      );
      final container = makeContainer(service);
      final controller = container.read(updateControllerProvider.notifier);
      await controller.checkForUpdate();
      await controller.startUpdate();

      var state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.awaitingPermission);
      expect(service.openSettingsCalls, 1);
      expect(service.installCalls, 0);

      await controller.onAppResumed();
      expect(
        container.read(updateControllerProvider).phase,
        UpdatePhase.awaitingPermission,
      );

      service.allowed = true;
      await controller.onAppResumed();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.installing);
      expect(service.installCalls, 1);
      expect(service.installedPaths, [service.filePath]);
    });

    test('handles check and download errors and retries', () async {
      final service = FakeUpdateService(
        checkError: const UpdateException('offline'),
      );
      final container = makeContainer(service);
      final controller = container.read(updateControllerProvider.notifier);
      await controller.checkForUpdate();
      var state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.error);
      expect(
        updateTileSubtitle(state),
        "Couldn't check for updates. Tap to retry.",
      );

      service.checkError = null;
      service.release = makeRelease();
      await controller.retry();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.available);

      service.downloadError = const UpdateException('checksum mismatch');
      await controller.startUpdate();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.error);
      expect(state.error, 'checksum mismatch');
      expect(state.apkPath, isNull);

      service.downloadError = null;
      await controller.retry();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.installing);
      expect(service.installCalls, 1);
    });

    test('handles install failure and retries the downloaded apk', () async {
      final service = FakeUpdateService(
        release: makeRelease(),
        installError: PlatformException(code: 'ERR'),
      );
      final container = makeContainer(service);
      final controller = container.read(updateControllerProvider.notifier);
      await controller.checkForUpdate();
      await controller.startUpdate();
      var state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.error);
      expect(state.apkPath, service.filePath);
      expect(service.downloadCalls, 1);

      service.installError = null;
      await controller.retry();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.installing);
      expect(service.downloadCalls, 1);
      expect(service.installCalls, 2);
    });

    test('redownloads when the cached apk is missing on retry', () async {
      final service = FakeUpdateService(
        release: makeRelease(),
        installError: PlatformException(code: 'ERR'),
      );
      final container = makeContainer(service);
      final controller = container.read(updateControllerProvider.notifier);
      await controller.checkForUpdate();
      await controller.startUpdate();
      var state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.error);
      expect(service.downloadCalls, 1);
      expect(File(service.filePath).existsSync(), isTrue);

      await File(service.filePath).delete();
      service.installError = null;
      await controller.retry();
      state = container.read(updateControllerProvider);
      expect(service.downloadCalls, 2);
      expect(service.installCalls, 2);
      expect(service.installedPaths, [service.filePath]);
      expect(state.phase, UpdatePhase.installing);
      expect(state.apkPath, service.filePath);
    });

    test('silent check stays idle and skips http when version is null',
        () async {
      final service = FakeUpdateService(
        version: null,
        release: makeRelease(),
      );
      final container = makeContainer(service);
      final controller = container.read(updateControllerProvider.notifier);
      await controller.checkForUpdate(silent: true);
      final state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.idle);
      expect(state.error, isNull);
      expect(service.checkCalls, 0);
    });

    test('settings status text covers phases', () {
      final release = makeRelease();
      expect(updateTileSubtitle(const UpdateState()), 'Check for updates');
      expect(
        updateTileSubtitle(const UpdateState(phase: UpdatePhase.checking)),
        'Checking...',
      );
      expect(
        updateTileSubtitle(const UpdateState(phase: UpdatePhase.upToDate)),
        "You're on the latest version",
      );
      expect(
        updateTileSubtitle(
          UpdateState(phase: UpdatePhase.available, release: release),
        ),
        'Update to 0.19.0 available',
      );
      expect(
        updateTileSubtitle(const UpdateState(phase: UpdatePhase.error)),
        "Couldn't check for updates. Tap to retry.",
      );
    });

    test('release notes strip light markdown and keep text', () {
      final plain = plainReleaseNotes(
        '# Orbit 0.19.0\n\n- **Faster** `sync` [docs](https://x.test)',
      );
      expect(plain, contains('Orbit 0.19.0'));
      expect(plain, contains('Faster sync docs'));
      expect(plain, isNot(contains('**')));
    });

    test('friendly notes hide verification, hashes, tests, and code lines', () {
      final notes = friendlyReleaseNotes('''
# Orbit 0.29.3

Orbit 0.29.3 makes first-run onboarding simpler.

## What changed

### Simpler onboarding

- **Sign in with Telegram** is now the primary action.
- Sign-in closes its `TDLib` client before handing control back.
- Existing local vaults stay readable and can move from Settings.

## Verification

- Release APK: 55,733,071 bytes, versionCode 37, arm64-v8a.
- SHA-256 of `Orbit.apk`: a1a36e1aeb8ce9170142401d7489b54151d03f48c301cd54a4b39590d98176c9
- Full app suite: 847 tests pass, 2 skipped by design.
''');
      expect(notes, contains('Simpler onboarding'));
      expect(
        notes,
        contains('Orbit 0.29.3 makes first-run onboarding simpler.'),
      );
      expect(notes, isNot(contains('# Orbit 0.29.3')));
      expect(
        notes,
        contains('• Sign in with Telegram is now the primary action.'),
      );
      expect(notes, contains('Existing local vaults stay readable'));
      expect(notes, isNot(contains('TDLib')));
      expect(notes, isNot(contains('Verification')));
      expect(notes, isNot(contains('SHA-256')));
      expect(notes, isNot(contains('versionCode')));
      expect(notes, isNot(contains('847')));
    });
  });

  group('update widgets', () {
    testWidgets(
        'banner shows, dismiss hides it, and settings tile shows status',
        (tester) async {
      final service = FakeUpdateService(release: makeRelease());
      await startUi(
        tester,
        overrides: [updateServiceProvider.overrideWithValue(service)],
      );
      await tester.pumpAndSettle();
      expect(service.checkCalls, 1);
      expect(find.byKey(const ValueKey('update-banner')), findsOneWidget);
      expect(find.text('Orbit 0.19.0 is available'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('update-dismiss')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('update-banner')), findsNothing);

      await openSettingsTab(tester);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings-about-nav')),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-about-nav')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings-updates')), findsOneWidget);
      expect(find.text('App updates'), findsOneWidget);
      expect(find.text('Update to 0.19.0 available'), findsOneWidget);
      expect(find.text('v0.18.0'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings-updates')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('update-sheet')), findsOneWidget);

      await stopUi(tester);
    });

    testWidgets('sheet opens and downloads plus launches the installer',
        (tester) async {
      final service = FakeUpdateService(
        release: makeRelease(
          body: '# Orbit 0.19.0\n\n- **Faster** sync',
        ),
      );
      await startUi(
        tester,
        overrides: [updateServiceProvider.overrideWithValue(service)],
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('update-banner')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('update-sheet')), findsOneWidget);
      expect(find.textContaining('0.18.0'), findsWidgets);
      expect(find.textContaining('0.19.0'), findsWidgets);
      expect(find.textContaining('Faster sync'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('update-download')));
      await tester.pumpAndSettle();
      expect(service.downloadCalls, 1);
      expect(service.installCalls, 1);
      expect(service.installedPaths, [service.filePath]);
      expect(find.text('Opening the system installer...'), findsOneWidget);

      await stopUi(tester);
    });

    testWidgets('settings tile shows latest status and triggers manual check',
        (tester) async {
      final service = FakeUpdateService(release: null);
      await startUi(
        tester,
        overrides: [updateServiceProvider.overrideWithValue(service)],
      );
      await tester.pumpAndSettle();
      expect(service.checkCalls, 1);

      await openSettingsTab(tester);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings-about-nav')),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-about-nav')));
      await tester.pumpAndSettle();
      expect(find.text("You're on the latest version"), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings-updates')));
      await tester.pumpAndSettle();
      expect(service.checkCalls, 2);
      expect(find.byKey(const ValueKey('update-sheet')), findsNothing);

      await stopUi(tester);
    });

    testWidgets('sheet hides technical details and falls back for empty notes',
        (tester) async {
      final service = FakeUpdateService(
        release: makeRelease(
          body: '''
# Orbit 0.19.0

- **Faster** sync and a calmer viewer.

## Verification

- SHA-256 of `Orbit.apk`: aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
- Full app suite: 900 tests pass, 2 skipped.
''',
        ),
      );
      await startUi(
        tester,
        overrides: [updateServiceProvider.overrideWithValue(service)],
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('update-banner')));
      await tester.pumpAndSettle();
      final notes =
          tester.widget<Text>(find.byKey(const ValueKey('update-notes')));
      expect(notes.data, contains('Faster sync and a calmer viewer.'));
      expect(notes.data, isNot(contains('SHA-256')));
      expect(notes.data, isNot(contains('tests pass')));
      expect(find.textContaining('Verification'), findsNothing);
      await stopUi(tester);

      final technicalOnly = FakeUpdateService(
        release: makeRelease(
          body: '## Verification\n\n- SHA-256 of Orbit.apk: ${'a' * 64}',
        ),
      );
      await startUi(
        tester,
        overrides: [updateServiceProvider.overrideWithValue(technicalOnly)],
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('update-banner')));
      await tester.pumpAndSettle();
      expect(
          find.text('Bug fixes and performance improvements.'), findsOneWidget);
      expect(find.textContaining('SHA-256'), findsNothing);
      await stopUi(tester);
    });

    testWidgets('banner and sheet fit 200 percent text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final service = FakeUpdateService(release: makeRelease());
      await startUi(
        tester,
        width: 360,
        height: 800,
        overrides: [updateServiceProvider.overrideWithValue(service)],
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('update-banner')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('update-now')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('update-sheet')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await stopUi(tester);
    });
  });
}
