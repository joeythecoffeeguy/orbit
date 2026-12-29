import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/onboarding/onboarding_screen.dart';
import 'package:orbit/onboarding/telegram_signin_screen.dart';
import 'package:orbit/telegram_gateway/bundled_telegram_credentials.dart';
import 'package:orbit/telegram_gateway/tdlib_auth.dart';
import 'package:orbit/ui/orbit_feedback.dart';
import 'package:orbit/vault/recovery_phrase.dart';
import 'package:orbit/vault/secret_store.dart';

const _apiHash = 'super-secret-api-hash';

Map<String, dynamic> _authUpdate(String stateType) => {
      '@type': 'updateAuthorizationState',
      'authorization_state': {'@type': stateType},
    };

Map<String, dynamic> _waitCodeUpdate() => {
      '@type': 'updateAuthorizationState',
      'authorization_state': {
        '@type': 'authorizationStateWaitCode',
        'code_info': {
          '@type': 'authenticationCodeInfo',
          'phone_number': '+15551234567',
          'type': {'@type': 'authenticationCodeTypeSms', 'length': 5},
          'timeout': 60,
        },
      },
    };

Map<String, dynamic> _waitPasswordUpdate() => {
      '@type': 'updateAuthorizationState',
      'authorization_state': {
        '@type': 'authorizationStateWaitPassword',
        'password_hint': 'pet name',
        'has_recovery_email_address': false,
        'recovery_email_address_pattern': '',
      },
    };

/// Transport scripted through phone, code, password, and ready. Each sent
/// request queues the next authorization update; the screen polling loop in
/// the injected path delivers one queued update per tick.
class _ScriptedTransport implements TdlibTransport {
  _ScriptedTransport() {
    _incoming
        .add(jsonEncode(_authUpdate('authorizationStateWaitTdlibParameters')));
  }

  final List<Map<String, dynamic>> sent = [];
  final List<String> _incoming = [];
  var closed = false;

  @override
  void send(String request) {
    final decoded = jsonDecode(request) as Map<String, dynamic>;
    sent.add(decoded);
    switch (decoded['@type']) {
      case 'setTdlibParameters':
        _enqueue(_authUpdate('authorizationStateWaitPhoneNumber'));
      case 'setAuthenticationPhoneNumber':
        _enqueue(_waitCodeUpdate());
      case 'checkAuthenticationCode':
        _enqueue(_waitPasswordUpdate());
      case 'checkAuthenticationPassword':
        _enqueue(_authUpdate('authorizationStateReady'));
    }
  }

  void _enqueue(Map<String, dynamic> update) {
    _incoming.add(jsonEncode(update));
  }

  @override
  String? receive({double timeoutSeconds = 1.0}) =>
      _incoming.isEmpty ? null : _incoming.removeAt(0);

  @override
  String? execute(String request) => null;

  @override
  void close() => closed = true;
}

class _Harness {
  final _ScriptedTransport transport = _ScriptedTransport();
  final InMemoryTelegramCredentialStore credentials =
      InMemoryTelegramCredentialStore();
  final Directory support =
      Directory.systemTemp.createTempSync('orbit-telegram-signin-');
  TdlibAuth? auth;
  TelegramSignInResult? result;
  var returned = false;
  bool? closedWhenReturned;
  int? requestedApiId;
  String? requestedApiHash;

  TelegramTransportFactory get transportFactory => () => transport;

  TelegramAuthFactory get authFactory => (
          {required transport,
          required apiId,
          required apiHash,
          required supportDirectory}) {
        requestedApiId = apiId;
        requestedApiHash = apiHash;
        final created = TdlibAuth(
          transport: transport,
          parameters: TdlibParameters(
            apiId: apiId,
            apiHash: apiHash,
            databaseDirectory: supportDirectory.path,
            filesDirectory: supportDirectory.path,
            databaseEncryptionKey: '',
          ),
        );
        auth = created;
        return created;
      };

  Future<void> disposeDir() async {
    if (support.existsSync()) support.deleteSync(recursive: true);
  }
}

Future<_Harness> _pumpSignIn(
  WidgetTester tester, {
  required InMemoryTelegramCredentialStore credentials,
  _Harness? harness,
  TelegramAppCredentials? bundledCredentials,
  bool persistOnReady = true,
}) async {
  final h = harness ?? _Harness();
  tester.view.physicalSize = const Size(600, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(h.disposeDir);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const ValueKey('open-signin'),
            onPressed: () async {
              final result =
                  await Navigator.of(context).push<TelegramSignInResult>(
                MaterialPageRoute<TelegramSignInResult>(
                  builder: (_) => TelegramSignInScreen(
                    credentialStore: credentials,
                    authFactory: h.authFactory,
                    transportFactory: h.transportFactory,
                    supportDirectory: h.support,
                    bundledCredentials: bundledCredentials,
                    persistOnReady: persistOnReady,
                  ),
                ),
              );
              h.result = result;
              h.closedWhenReturned = h.transport.closed;
              h.returned = true;
            },
            child: const Text('Open sign-in'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open-signin')));
  await tester.pumpAndSettle();
  return h;
}

Future<void> _stop(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _pumpUntil(
  WidgetTester tester,
  Finder finder,
) async {
  for (var i = 0; i < 40 && !tester.any(finder); i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _submitCredentials(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey('telegram-api-id')),
    '424242',
  );
  await tester.enterText(
    find.byKey(const ValueKey('telegram-api-hash')),
    _apiHash,
  );
  await tester.tap(find.byKey(const ValueKey('telegram-credentials-submit')));
  await tester.pump();
}

Future<void> _driveToPhone(WidgetTester tester) async {
  await _submitCredentials(tester);
  await _pumpUntil(tester, find.byKey(const ValueKey('telegram-phone')));
}

void _expectNoHashInTextWidgets(WidgetTester tester) {
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    expect(widget.data ?? '', isNot(contains(_apiHash)));
  }
}

void main() {
  group('TelegramCredentialStore', () {
    test('round trips credentials and backend under the documented keys',
        () async {
      final store = InMemoryTelegramCredentialStore();
      expect(await store.readCredentials(), isNull);
      expect(await store.readBackend(), isNull);

      await store.saveCredentials(
        apiId: 4242,
        apiHash: _apiHash,
        chatId: '777',
        backend: vaultBackendTelegram,
      );

      expect(store.values.keys.toSet(), {
        telegramApiIdStorageKey,
        telegramApiHashStorageKey,
        telegramChatIdStorageKey,
        telegramBackendStorageKey,
      });
      expect(store.values[telegramApiIdStorageKey], '4242');
      expect(store.values[telegramBackendStorageKey], 'telegram');
      final credentials = await store.readCredentials();
      expect(credentials!.apiId, 4242);
      expect(credentials.apiHash, _apiHash);
      expect(credentials.toString(), isNot(contains(_apiHash)));
      expect(await store.readChatId(), '777');

      expect(
        () => store.saveBackend('carrier-pigeon'),
        throwsArgumentError,
      );
      store.values[telegramBackendStorageKey] = 'bogus';
      expect(await store.readBackend(), isNull);
    });
  });

  test('clipboard parser accepts id and hash shapes and ignores phone', () {
    final both = parseTelegramCredentialsFromClipboard(
      'App api_id: 23610882\nApp api_hash: '
      'F1113E302E9E15FC9FE56108F9D9DF3E',
    );
    expect(both.apiId, 23610882);
    expect(both.apiHash, 'f1113e302e9e15fc9fe56108f9d9df3e');

    final idOnly = parseTelegramCredentialsFromClipboard(' 23610882 ');
    expect(idOnly.apiId, 23610882);
    expect(idOnly.apiHash, isNull);

    final hashOnly = parseTelegramCredentialsFromClipboard(
      'f1113e302e9e15fc9fe56108f9d9df3e',
    );
    expect(hashOnly.apiId, isNull);
    expect(hashOnly.apiHash, 'f1113e302e9e15fc9fe56108f9d9df3e');

    expect(
        parseTelegramCredentialsFromClipboard('+919350925635').apiId, isNull);
    expect(parseTelegramCredentialsFromClipboard('hello').apiHash, isNull);
  });

  test('bundled credentials accept valid defines and reject missing ones', () {
    expect(bundledTelegramCredentials(), isNull);
    expect(bundledTelegramCredentials(apiId: 'abc', apiHash: _apiHash), isNull);
    expect(bundledTelegramCredentials(apiId: '424242', apiHash: ''), isNull);
    expect(bundledTelegramCredentials(apiId: '0', apiHash: _apiHash), isNull);

    final parsed = bundledTelegramCredentials(
      apiId: ' 424242 ',
      apiHash: ' $_apiHash ',
    );
    expect(parsed!.apiId, 424242);
    expect(parsed.apiHash, _apiHash);
    expect(parsed.toString(), isNot(contains(_apiHash)));
  });

  testWidgets('bundled credentials skip the API fields and sign in by phone',
      (tester) async {
    final credentials = InMemoryTelegramCredentialStore();
    final harness = await _pumpSignIn(
      tester,
      credentials: credentials,
      bundledCredentials: const TelegramAppCredentials(
        apiId: 424242,
        apiHash: _apiHash,
      ),
    );

    expect(find.byKey(const ValueKey('telegram-api-id')), findsNothing);
    expect(find.byKey(const ValueKey('telegram-api-hash')), findsNothing);
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-phone')));
    expect(find.byKey(const ValueKey('telegram-phone')), findsOneWidget);
    expect(
      find.text('Orbit is not affiliated with Telegram.'),
      findsOneWidget,
    );
    for (final widget in tester.widgetList<Text>(find.byType(Text))) {
      expect(widget.data ?? '', isNot(contains('API')));
    }
    expect(harness.requestedApiId, 424242);
    expect(harness.requestedApiHash, _apiHash);
    expect(harness.transport.sent.first['@type'], 'setTdlibParameters');
    expect(harness.transport.sent.first['api_id'], 424242);
    expect(harness.transport.sent.first['api_hash'], _apiHash);
    _expectNoHashInTextWidgets(tester);

    await tester.enterText(
      find.byKey(const ValueKey('telegram-phone')),
      '+15551234567',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-phone-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-code')));
    await tester.enterText(
      find.byKey(const ValueKey('telegram-code')),
      '12345',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-code-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-password')));
    await tester.enterText(
      find.byKey(const ValueKey('telegram-password')),
      'correct horse',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-password-submit')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(harness.returned, isTrue);
    expect(harness.closedWhenReturned, isTrue);
    expect(harness.result!.apiId, 424242);
    expect(harness.result!.apiHash, _apiHash);
    expect(credentials.values[telegramApiIdStorageKey], '424242');
    expect(credentials.values[telegramApiHashStorageKey], _apiHash);
    expect(credentials.values[telegramBackendStorageKey], 'telegram');

    await _stop(tester);
  });

  testWidgets('bundled builds never fall back to API ID or hash fields',
      (tester) async {
    final credentials = InMemoryTelegramCredentialStore();
    final support = Directory.systemTemp.createTempSync('orbit-bundled-fail-');
    addTearDown(() {
      if (support.existsSync()) support.deleteSync(recursive: true);
    });
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TelegramSignInScreen(
          credentialStore: credentials,
          transportFactory: () => _ScriptedTransport(),
          authFactory: ({
            required transport,
            required apiId,
            required apiHash,
            required supportDirectory,
          }) {
            attempts++;
            throw const TdlibAuthException('boom');
          },
          supportDirectory: support,
          bundledCredentials: const TelegramAppCredentials(
            apiId: 424242,
            apiHash: _apiHash,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('telegram-api-id')), findsNothing);
    expect(find.byKey(const ValueKey('telegram-api-hash')), findsNothing);
    expect(
        find.text('Could not connect to Telegram. Try again.'), findsOneWidget);
    expect(
      find.text('Orbit is not affiliated with Telegram.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('telegram-legal-disclosure')),
        findsOneWidget);
    expect(credentials.values, isEmpty);
    expect(attempts, 1);

    await tester.tap(find.byKey(const ValueKey('telegram-retry')));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.byKey(const ValueKey('telegram-api-id')), findsNothing);
    expect(credentials.values, isEmpty);
  });

  testWidgets('open API page button opens my.telegram.org/apps',
      (tester) async {
    final credentials = InMemoryTelegramCredentialStore();
    Uri? opened;
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: TelegramSignInScreen(
          credentialStore: credentials,
          openUrl: (uri) async {
            opened = uri;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('telegram-open-api-page'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(opened.toString(), telegramAppsPageUrl);
  });

  testWidgets('returning from the browser fills copied credentials',
      (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{
          'text': 'App api_id: 23610882\n'
              'App api_hash: f1113e302e9e15fc9fe56108f9d9df3e',
        };
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: TelegramSignInScreen(
          credentialStore: InMemoryTelegramCredentialStore(),
          openUrl: (_) async => true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();

    expect(find.text('Filled from clipboard.'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('telegram-api-id')))
          .controller!
          .text,
      '23610882',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('telegram-api-hash')))
          .controller!
          .text,
      'f1113e302e9e15fc9fe56108f9d9df3e',
    );
  });

  testWidgets('code step can resend the Telegram code', (tester) async {
    final credentials = InMemoryTelegramCredentialStore();
    final harness = await _pumpSignIn(tester, credentials: credentials);
    await _driveToPhone(tester);
    await tester.enterText(
      find.byKey(const ValueKey('telegram-phone')),
      '+15551234567',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-phone-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-code')));
    await tester
        .ensureVisible(find.byKey(const ValueKey('telegram-resend-code')));
    await tester.tap(find.byKey(const ValueKey('telegram-resend-code')));
    await tester.pump();
    expect(find.text('Code sent again. Check Telegram.'), findsOneWidget);
    expect(
      harness.transport.sent.last['@type'],
      'resendAuthenticationCode',
    );
    expect(harness.transport.sent.last['reason'], {
      '@type': 'resendCodeReasonUserRequest',
    });
    await _stop(tester);
  });

  testWidgets('scripted sign-in saves credentials only after ready',
      (tester) async {
    final credentials = InMemoryTelegramCredentialStore();
    await credentials.saveChatId('stored-chat');
    final harness = await _pumpSignIn(tester, credentials: credentials);

    expect(
      find.text('Get these free at my.telegram.org for your own app'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('telegram-open-api-page')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('telegram-api-hash')))
          .obscureText,
      isTrue,
    );

    await _driveToPhone(tester);
    expect(
      find.byKey(const ValueKey('telegram-phone')),
      findsOneWidget,
    );
    expect(credentials.values.keys, {telegramChatIdStorageKey});
    _expectNoHashInTextWidgets(tester);
    expect(
      harness.transport.sent.map((request) => request['@type']).toList(),
      ['setTdlibParameters'],
    );
    expect(harness.transport.sent.single['api_id'], 424242);

    await tester.enterText(
      find.byKey(const ValueKey('telegram-phone')),
      '+1 555-123-4567',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-phone-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-code')));
    expect(find.byKey(const ValueKey('telegram-code')), findsOneWidget);
    expect(credentials.values.keys, {telegramChatIdStorageKey});
    expect(harness.transport.sent.last['phone_number'], '+15551234567');

    await tester.enterText(
      find.byKey(const ValueKey('telegram-code')),
      '12345',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-code-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-password')));
    expect(find.byKey(const ValueKey('telegram-password')), findsOneWidget);
    expect(credentials.values.keys, {telegramChatIdStorageKey});
    _expectNoHashInTextWidgets(tester);

    await tester.enterText(
      find.byKey(const ValueKey('telegram-password')),
      'correct horse',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-password-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('open-signin')));
    await tester.pumpAndSettle();

    expect(harness.returned, isTrue);
    expect(harness.closedWhenReturned, isTrue);
    expect(harness.result, isNotNull);
    expect(harness.result!.apiId, 424242);
    expect(harness.result!.apiHash, _apiHash);
    expect(harness.result.toString(), isNot(contains(_apiHash)));
    expect(credentials.values.keys.toSet(), {
      telegramApiIdStorageKey,
      telegramApiHashStorageKey,
      telegramChatIdStorageKey,
      telegramBackendStorageKey,
    });
    expect(credentials.values[telegramApiIdStorageKey], '424242');
    expect(credentials.values[telegramBackendStorageKey], 'telegram');
    // Ready keeps a stored chat id. The vault opener reuses it, or finds
    // the channel by trial decryption when nothing is stored.
    expect(credentials.values[telegramChatIdStorageKey], 'stored-chat');
    expect(
      harness.transport.sent.map((request) => request['@type']).toList(),
      [
        'setTdlibParameters',
        'setAuthenticationPhoneNumber',
        'checkAuthenticationCode',
        'checkAuthenticationPassword',
      ],
    );

    await _stop(tester);
  });

  testWidgets('persistOnReady false returns the result without saving',
      (tester) async {
    final credentials = InMemoryTelegramCredentialStore();
    final harness = await _pumpSignIn(
      tester,
      credentials: credentials,
      persistOnReady: false,
    );

    await _driveToPhone(tester);
    await tester.enterText(
      find.byKey(const ValueKey('telegram-phone')),
      '+15551234567',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-phone-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-code')));
    await tester.enterText(
        find.byKey(const ValueKey('telegram-code')), '12345');
    await tester.tap(find.byKey(const ValueKey('telegram-code-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-password')));
    await tester.enterText(
      find.byKey(const ValueKey('telegram-password')),
      'correct horse',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-password-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('open-signin')));
    await tester.pumpAndSettle();

    expect(harness.returned, isTrue);
    expect(harness.closedWhenReturned, isTrue);
    expect(harness.result, isNotNull);
    expect(harness.result!.apiId, 424242);
    expect(credentials.values, isEmpty);

    await _stop(tester);
  });

  testWidgets('backing out before ready saves nothing', (tester) async {
    final credentials = InMemoryTelegramCredentialStore();
    final harness = await _pumpSignIn(tester, credentials: credentials);

    await tester.tap(find.byKey(const ValueKey('telegram-back')));
    await tester.pumpAndSettle();
    expect(harness.returned, isTrue);
    expect(harness.result, isNull);
    expect(credentials.values, isEmpty);
    expect(harness.transport.sent, isEmpty);

    await _pumpSignIn(tester, credentials: credentials, harness: harness);
    await _driveToPhone(tester);
    expect(find.byKey(const ValueKey('telegram-phone')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('telegram-back')));
    await tester.tap(find.byKey(const ValueKey('telegram-back')));
    await tester.pumpAndSettle();
    expect(harness.result, isNull);
    expect(credentials.values, isEmpty);

    await _stop(tester);
  });

  testWidgets('invalid API ID shows an inline error and sends nothing',
      (tester) async {
    final credentials = InMemoryTelegramCredentialStore();
    final harness = await _pumpSignIn(tester, credentials: credentials);

    await tester.enterText(
      find.byKey(const ValueKey('telegram-api-id')),
      'not-a-number',
    );
    await tester.enterText(
      find.byKey(const ValueKey('telegram-api-hash')),
      _apiHash,
    );
    await tester.tap(find.byKey(const ValueKey('telegram-credentials-submit')));
    await tester.pump();

    expect(find.byKey(const ValueKey('telegram-error')), findsOneWidget);
    expect(find.text('Enter a valid API ID.'), findsOneWidget);
    expect(harness.transport.sent, isEmpty);
    expect(credentials.values, isEmpty);

    await _stop(tester);
  });

  testWidgets('a wrong-state submit shows the auth error inline',
      (tester) async {
    final credentials = InMemoryTelegramCredentialStore();
    final harness = await _pumpSignIn(tester, credentials: credentials);
    await _driveToPhone(tester);

    await tester.enterText(
      find.byKey(const ValueKey('telegram-phone')),
      '+15551234567',
    );
    // The state moves on before the already-built phone step is rebuilt.
    harness.auth!.handleUpdate(_waitCodeUpdate());
    tester
        .widget<OrbitBusyButton>(
          find.byKey(const ValueKey('telegram-phone-submit')),
        )
        .onPressed!();
    await tester.pump();

    expect(find.byKey(const ValueKey('telegram-error')), findsOneWidget);
    expect(find.textContaining('not allowed'), findsOneWidget);
    expect(credentials.values, isEmpty);

    await tester.tap(find.byKey(const ValueKey('telegram-back')));
    await tester.pumpAndSettle();
    await _stop(tester);
  });

  testWidgets('telegram sign-in confirms before creating a Telegram vault',
      (tester) async {
    final harness = _Harness();
    final credentials = harness.credentials;
    final secretStore = InMemorySecretStore();
    VaultSession? created;
    VaultOpenIntent? createdIntent;
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(harness.disposeDir);

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(
          secretStore: secretStore,
          onVaultCreated: (session, intent) {
            created = session;
            createdIntent = intent;
          },
          telegramCredentialStore: credentials,
          telegramAuthFactory: harness.authFactory,
          telegramTransportFactory: harness.transportFactory,
          supportDirectory: harness.support,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('telegram-sign-in')), findsOneWidget);
    expect(find.text('Sign in with Telegram'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('telegram-sign-in')));
    await tester.tap(find.byKey(const ValueKey('telegram-sign-in')));
    await tester.pumpAndSettle();

    await _driveToPhone(tester);
    await tester.enterText(
      find.byKey(const ValueKey('telegram-phone')),
      '+15551234567',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-phone-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-code')));
    await tester.enterText(
      find.byKey(const ValueKey('telegram-code')),
      '12345',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-code-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-password')));
    await tester.enterText(
      find.byKey(const ValueKey('telegram-password')),
      'correct horse',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-password-submit')));
    await tester.pump();
    await tester.pumpAndSettle();

    // Sign-in alone must not silently create an empty vault.
    expect(created, isNull);
    expect(
        find.byKey(const ValueKey('telegram-confirm-title')), findsOneWidget);
    expect(find.text("You're connected"), findsOneWidget);
    expect(find.text('Create new vault'), findsOneWidget);
    expect(find.text('Restore existing vault'), findsOneWidget);
    expect(find.text('Start fresh.'), findsOneWidget);
    expect(find.text('Use your 24-word recovery phrase.'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('telegram-create-vault')),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget(find.byKey(const ValueKey('telegram-restore-existing'))),
      isA<OutlinedButton>(),
    );

    await tester.tap(find.byKey(const ValueKey('telegram-create-vault')));
    await tester.pumpAndSettle();

    expect(created, isNotNull);
    expect(createdIntent, VaultOpenIntent.createNew);
    expect(find.text('Save your recovery phrase'), findsNothing);
    expect(find.byKey(const ValueKey('saved-phrase')), findsNothing);
    expect(await secretStore.exists(), isTrue);
    expect(await credentials.readBackend(), vaultBackendTelegram);
    expect((await credentials.readCredentials())!.apiId, 424242);
    expect(await credentials.readChatId(), isNull);

    await _stop(tester);
  });

  testWidgets('confirmation restore existing opens the phrase step',
      (tester) async {
    final harness = _Harness();
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(harness.disposeDir);

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(
          secretStore: InMemorySecretStore(),
          onVaultCreated: (_, __) {},
          telegramCredentialStore: harness.credentials,
          telegramAuthFactory: harness.authFactory,
          telegramTransportFactory: harness.transportFactory,
          supportDirectory: harness.support,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('telegram-sign-in')));
    await tester.pumpAndSettle();
    await _driveToPhone(tester);
    await tester.enterText(
      find.byKey(const ValueKey('telegram-phone')),
      '+15551234567',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-phone-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-code')));
    await tester.enterText(
        find.byKey(const ValueKey('telegram-code')), '12345');
    await tester.tap(find.byKey(const ValueKey('telegram-code-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-password')));
    await tester.enterText(
      find.byKey(const ValueKey('telegram-password')),
      'correct horse',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-password-submit')));
    await tester.pump();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('telegram-restore-existing')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('restore-phrase')), findsOneWidget);
    expect(
      find.text('Telegram account connected. Restore to open your vault.'),
      findsOneWidget,
    );
    expect(
        find.byKey(const ValueKey('restore-create-new-vault')), findsNothing);

    await _stop(tester);
  });

  testWidgets('restore can connect Telegram and then restore with the phrase',
      (tester) async {
    final harness = _Harness();
    final secretStore = InMemorySecretStore();
    VaultSession? created;
    VaultOpenIntent? createdIntent;
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(harness.disposeDir);

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(
          secretStore: secretStore,
          onVaultCreated: (session, intent) {
            created = session;
            createdIntent = intent;
          },
          telegramCredentialStore: harness.credentials,
          telegramAuthFactory: harness.authFactory,
          telegramTransportFactory: harness.transportFactory,
          supportDirectory: harness.support,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final restore = find.byKey(const ValueKey('restore-instead'));
    await tester.ensureVisible(restore);
    await tester.tap(restore);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('restore-telegram-sign-in')),
    );
    await tester.tap(find.byKey(const ValueKey('restore-telegram-sign-in')));
    await tester.pumpAndSettle();

    await _driveToPhone(tester);
    await tester.enterText(
      find.byKey(const ValueKey('telegram-phone')),
      '+15551234567',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-phone-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-code')));
    await tester.enterText(
        find.byKey(const ValueKey('telegram-code')), '12345');
    await tester.tap(find.byKey(const ValueKey('telegram-code-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-password')));
    await tester.enterText(
      find.byKey(const ValueKey('telegram-password')),
      'correct horse',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-password-submit')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('restore-phrase')), findsOneWidget);
    expect(
      find.text('Telegram account connected. Restore to open your vault.'),
      findsOneWidget,
    );
    final key = generateMasterKey(random: Random(33));
    final phrase = encodePhrase(key);
    await tester.enterText(
      find.byKey(const ValueKey('restore-phrase')),
      phrase,
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('restore-vault-submit')));
    await tester.pumpAndSettle();

    expect(created, isNotNull);
    expect(createdIntent, VaultOpenIntent.restoreFromPhrase);
    expect(await secretStore.exists(), isTrue);
    expect(
      await harness.credentials.readBackend(),
      vaultBackendTelegram,
    );
    expect((await harness.credentials.readCredentials())!.apiId, 424242);

    await _stop(tester);
  });

  testWidgets('unmounting at Telegram confirmation leaves backend unset',
      (tester) async {
    final harness = _Harness();
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(harness.disposeDir);

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(
          secretStore: InMemorySecretStore(),
          onVaultCreated: (_, __) {},
          telegramCredentialStore: harness.credentials,
          telegramAuthFactory: harness.authFactory,
          telegramTransportFactory: harness.transportFactory,
          supportDirectory: harness.support,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('telegram-sign-in')));
    await tester.pumpAndSettle();
    await _driveToPhone(tester);
    await tester.enterText(
      find.byKey(const ValueKey('telegram-phone')),
      '+15551234567',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-phone-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-code')));
    await tester.enterText(
      find.byKey(const ValueKey('telegram-code')),
      '12345',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-code-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-password')));
    await tester.enterText(
      find.byKey(const ValueKey('telegram-password')),
      'correct horse',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-password-submit')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(
        find.byKey(const ValueKey('telegram-confirm-title')), findsOneWidget);
    expect(harness.credentials.values, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    expect(harness.credentials.values, isEmpty);
    expect(await harness.credentials.readBackend(), isNull);
  });

  testWidgets('country picker defaults to +91 and prefixes the number',
      (tester) async {
    final credentials = InMemoryTelegramCredentialStore();
    final harness = await _pumpSignIn(tester, credentials: credentials);
    await _driveToPhone(tester);

    final chip = find.byKey(const ValueKey('telegram-country-code'));
    expect(chip, findsOneWidget);
    expect(find.text('+91'), findsOneWidget);

    await tester.tap(chip);
    await tester.pumpAndSettle();
    final uae = find.byKey(
      const ValueKey('telegram-country-United Arab Emirates-+971'),
    );
    await tester.ensureVisible(uae);
    await tester.tap(uae);
    await tester.pumpAndSettle();
    expect(find.text('+971'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('telegram-phone')),
      '0501234567',
    );
    await tester.tap(find.byKey(const ValueKey('telegram-phone-submit')));
    await tester.pump();
    await _pumpUntil(tester, find.byKey(const ValueKey('telegram-code')));

    expect(harness.transport.sent.last['phone_number'], '+971501234567');
    await _stop(tester);
  });

  test('country list includes worldwide dial codes', () {
    expect(telegramCountries, contains((name: 'Peru', dial: '+51')));
    expect(telegramCountries, contains((name: 'Honduras', dial: '+504')));
    expect(telegramCountries, contains((name: 'Zimbabwe', dial: '+263')));
  });
}
