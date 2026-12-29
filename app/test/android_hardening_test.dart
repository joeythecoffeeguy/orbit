import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String relativePath) => File(relativePath).readAsStringSync();

void main() {
  group('Android backup exclusions', () {
    test('manifest disables backup and references both rule files', () {
      final manifest = _read('android/app/src/main/AndroidManifest.xml');
      expect(manifest, contains('android:allowBackup="false"'));
      expect(
          manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );
    });

    test('full backup rules exclude every app data domain', () {
      final rules = _read('android/app/src/main/res/xml/backup_rules.xml');
      for (final domain in const [
        'root',
        'file',
        'database',
        'sharedpref',
        'external',
      ]) {
        expect(
          rules,
          contains('<exclude domain="$domain" path="." />'),
          reason: 'backup_rules.xml should exclude $domain',
        );
      }
    });

    test('Android 12+ rules exclude cloud backup and device transfer', () {
      final rules =
          _read('android/app/src/main/res/xml/data_extraction_rules.xml');
      for (final section in const ['cloud-backup', 'device-transfer']) {
        final start = rules.indexOf('<$section>');
        final end = rules.indexOf('</$section>', start);
        expect(start, greaterThanOrEqualTo(0));
        expect(end, greaterThan(start));
        final body = rules.substring(start, end);
        for (final domain in const [
          'root',
          'file',
          'database',
          'sharedpref',
          'external',
        ]) {
          expect(
            body,
            contains('<exclude domain="$domain" path="." />'),
            reason: '$section should exclude $domain',
          );
        }
      }
    });
  });

  group('Release signing guard', () {
    test('release builds require key.properties instead of debug signing', () {
      final gradle = _read('android/app/build.gradle');
      expect(gradle, contains('Release builds require android/key.properties'));
      expect(gradle, isNot(contains('signingConfigs.debug')));
      expect(gradle, contains('gradle.startParameter.taskNames'));
      expect(gradle, contains('gradle.taskGraph.whenReady'));
    });

    test('key.properties template fields are validated', () {
      final gradle = _read('android/app/build.gradle');
      for (final field in const [
        'storeFile',
        'storePassword',
        'keyAlias',
        'keyPassword',
      ]) {
        expect(gradle, contains('"$field"'));
      }
    });
  });

  group('In-app update install path', () {
    test('manifest grants install permission and a scoped FileProvider', () {
      final manifest = _read('android/app/src/main/AndroidManifest.xml');
      expect(
        manifest,
        contains('android.permission.REQUEST_INSTALL_PACKAGES'),
      );
      expect(manifest, contains('android:name=".UpdateFileProvider"'));
      expect(manifest,
          contains('android:authorities="\${applicationId}.updates"'));
      expect(manifest, contains('android:name=".OutboundFileProvider"'));
      expect(manifest,
          contains('android:authorities="\${applicationId}.outbound"'));
      final providers = _read(
          'android/app/src/main/kotlin/com/sachind6/orbit/OrbitFileProviders.kt');
      expect(providers, contains('class UpdateFileProvider : FileProvider()'));
      expect(
          providers, contains('class OutboundFileProvider : FileProvider()'));
      expect(manifest, contains('android:exported="false"'));
      expect(manifest, contains('android.support.FILE_PROVIDER_PATHS'));
      expect(manifest, contains('@xml/update_paths'));
    });

    test('FileProvider exposes only the cache updates directory', () {
      final paths = _read('android/app/src/main/res/xml/update_paths.xml');
      expect(paths, contains('<cache-path name="updates" path="updates/" />'));
      expect(paths, isNot(contains('<files-path')));
      expect(paths, isNot(contains('<external-path')));
    });

    test('UpdateBridge checks install permission and sets clipData', () {
      final source = _read(
        'android/app/src/main/kotlin/com/sachind6/orbit/UpdateBridge.kt',
      );
      expect(source, contains('canRequestPackageInstalls()'));
      expect(source, contains('"permission_required"'));
      expect(source, contains('ClipData.newRawUri("apk", uri)'));
    });
  });

  group('Native bridge hardening', () {
    test('MainActivity guards incoming share URIs and sweeps cache safely', () {
      final source = _read(
        'android/app/src/main/kotlin/com/sachind6/orbit/MainActivity.kt',
      );
      expect(source, contains('ContentResolver.SCHEME_CONTENT'));
      expect(source, contains(r'"$pkg.outbound"'));
      expect(source, contains(r'"$pkg.updates"'));
      expect(source, contains('Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY'));
      expect(source, contains('MAX_SHARE_IN_FILES = 100'));
      expect(source, contains('Executors.newSingleThreadExecutor'));
      expect(source, contains('shareExecutor.shutdownNow()'));
      expect(source, contains('listOf("orbit-ocr", "orbit-pdf")'));
      expect(source, contains('listOf("shared", "picked", "updates")'));
      expect(source, contains('Files.isSymbolicLink'));
      expect(source, contains('clearDirectoryNoFollow(root)'));
    });

    test(
        'AppLockBridge persists FLAG_SECURE, prefers BIOMETRIC_STRONG, and adds copySensitive',
        () {
      final source = _read(
        'android/app/src/main/kotlin/com/sachind6/orbit/AppLockBridge.kt',
      );
      expect(source, contains('"orbit_lock_ui"'));
      expect(source, contains('Context.MODE_PRIVATE'));
      expect(source, contains('"secure_flag"'));
      expect(source, contains('prefs.getBoolean(PREF_SECURE_FLAG'));
      expect(source, contains('prefs.edit().putBoolean(PREF_SECURE_FLAG'));
      expect(
          source, contains('BiometricManager.Authenticators.BIOMETRIC_STRONG'));
      expect(source, contains('canAuthenticate(strong)'));
      expect(source, contains('"copySensitive"'));
      expect(source, contains('ClipDescription.EXTRA_IS_SENSITIVE'));
      expect(source, contains('"android.content.extra.IS_SENSITIVE"'));
      expect(source, contains('clearPrimaryClip()'));
      expect(source, contains('60_000L'));
      expect(source, contains('context.applicationContext'));
    });

    test('OrbitMedia3Bridge restricts media URLs to loopback http/https', () {
      final source = _read(
        'android/app/src/main/kotlin/com/sachind6/orbit/OrbitMedia3Bridge.kt',
      );
      expect(source, contains('ALLOWED_SCHEMES = setOf("http", "https")'));
      expect(
        source,
        contains('ALLOWED_HOSTS = setOf("127.0.0.1", "localhost", "::1")'),
      );
      expect(source, contains('!uri.userInfo.isNullOrEmpty()'));
      expect(source, contains('char.code <= 0x20 || char.code == 0x7f'));
      expect(source, contains('setAllowCrossProtocolRedirects(false)'));
    });

    test('DocumentPickerBridge uses bounded executor and validates scheme', () {
      final source = _read(
        'android/app/src/main/kotlin/com/sachind6/orbit/DocumentPickerBridge.kt',
      );
      expect(source, contains('companion object'));
      expect(source, contains('Executors.newFixedThreadPool(MAX_WORKERS)'));
      expect(source, contains('MAX_WORKERS = 3'));
      expect(source, contains('isDaemon = true'));
      final disposeStart = source.indexOf('fun dispose()');
      final disposeEnd = source.indexOf('fun onActivityResult', disposeStart);
      expect(disposeStart, greaterThanOrEqualTo(0));
      expect(disposeEnd, greaterThan(disposeStart));
      expect(
        source.substring(disposeStart, disposeEnd),
        isNot(contains('workerExecutor.shutdown')),
      );
      expect(source, contains('ContentResolver.SCHEME_CONTENT'));
      expect(source, contains('RejectedExecutionException'));
    });
  });
}
