import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String relativePath) => File(relativePath).readAsStringSync();

void main() {
  test('network config denies cleartext by default with loopback allowlist',
      () {
    final xml =
        _read('android/app/src/main/res/xml/network_security_config.xml');
    expect(
      xml,
      contains('<base-config cleartextTrafficPermitted="false" />'),
    );
    expect(xml, contains('127.0.0.1'));
    expect(xml, contains('localhost'));
  });

  test('MainActivity only opens allowlisted https URLs and sweeps cache', () {
    final source =
        _read('android/app/src/main/kotlin/com/sachind6/orbit/MainActivity.kt');
    // Telegram sign-in help, YouTube for trailers, the Simkl and Trakt
    // sign-in pages, and the sign-in pages of the cloud storages. No more.
    final hosts = RegExp(r'ALLOWED_OPEN_URL_HOSTS = setOf\(([^)]*)\)')
        .firstMatch(source)!
        .group(1)!;
    expect(
      RegExp('"([^"]+)"').allMatches(hosts).map((m) => m.group(1)).toList(),
      [
        'my.telegram.org',
        'www.youtube.com',
        'simkl.com',
        'auth.trakt.tv',
        'www.dropbox.com',
        'accounts.google.com',
        'login.microsoftonline.com',
        'www.microsoft.com',
        'microsoft.com',
      ],
    );
    expect(source, contains('openAllowlistedUrl'));
    expect(source, contains('equals("https", ignoreCase = true)'));
    expect(source, contains('cleanupStaleCache'));
    expect(
      source,
      contains('IMMEDIATE_SWEEP_CACHE_DIRS = listOf("orbit-ocr", "orbit-pdf")'),
    );
    expect(
      source,
      contains('STALE_CACHE_DIRS = listOf("shared", "picked", "updates")'),
    );
  });

  test('picker bridge guards destination paths, progress maps, and grants', () {
    final source = _read(
      'android/app/src/main/kotlin/com/sachind6/orbit/DocumentPickerBridge.kt',
    );
    expect(source, contains('isAllowedDestination'));
    expect(source, contains('canonicalFile'));
    expect(source, contains('progressArgs'));
    expect(source, isNot(contains('HashMap(progress)')));
    expect(source, contains('releaseUri'));
  });
}
