import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/app_shell.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/main.dart';
import 'package:orbit/security/app_lock_service.dart';
import 'package:orbit/security/app_lock_store.dart';
import 'package:orbit/sharing/share_inbox.dart';
import 'package:path/path.dart' as p;

import 'ui_harness.dart';

class FakeAppLockService implements AppLockService {
  FakeAppLockService({
    this.deviceSecure = true,
    List<bool>? authenticateResults,
  }) : authenticateResults = authenticateResults ?? [];

  bool deviceSecure;
  final List<bool> authenticateResults;
  final List<bool> secureFlagCalls = [];
  final List<String> copiedSensitive = [];
  int authenticateCalls = 0;
  Completer<bool>? pendingAuth;

  @override
  Future<bool> isDeviceSecure() async => deviceSecure;

  @override
  Future<bool> authenticate({
    required String title,
    String subtitle = '',
    String description = '',
  }) async {
    authenticateCalls++;
    final pending = pendingAuth;
    if (pending != null) return pending.future;
    if (authenticateResults.isNotEmpty) {
      return authenticateResults.removeAt(0);
    }
    return false;
  }

  @override
  Future<bool> setSecureFlag(bool enabled) async {
    secureFlagCalls.add(enabled);
    return true;
  }

  @override
  Future<bool> copySensitiveText(String text) async {
    copiedSensitive.add(text);
    return true;
  }
}

Future<OrbitDatabase> _seededDb(AppLockSettings settings) async {
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  await AppLockStore(db).save(settings);
  return db;
}

Future<UiApp> _startUi(
  WidgetTester tester,
  FakeAppLockService fake, {
  OrbitDatabase? db,
  DateTime Function()? clock,
}) {
  return startUi(
    tester,
    overrides: [
      if (db != null) databaseProvider.overrideWithValue(db),
      appLockServiceProvider.overrideWithValue(fake),
      if (clock != null) appLockClockProvider.overrideWithValue(clock),
    ],
  );
}

Future<void> _openSettings(WidgetTester tester) async {
  await openSettingsTab(tester);
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  test('AppLockStore defaults and round-trips settings', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final store = AppLockStore(db);

    expect(await store.load(), const AppLockSettings());
    expect(await store.watch().first, const AppLockSettings());

    const settings = AppLockSettings(
      enabled: true,
      screenshotProtection: true,
      timeoutSeconds: 300,
    );
    await store.save(settings);
    expect(await store.load(), settings);
    expect(await store.watch().first, settings);

    await store.save(const AppLockSettings(timeoutSeconds: 42));
    expect(await store.load(), const AppLockSettings());
  });

  testWidgets('disabled app lock shows the shell without auth', (tester) async {
    final fake = FakeAppLockService();
    await _startUi(tester, fake);

    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byKey(const ValueKey('app-lock-screen')), findsNothing);
    expect(find.text('Orbit is locked'), findsNothing);
    expect(fake.authenticateCalls, 0);
    await stopUi(tester);
  });

  testWidgets('start with app lock enabled stays locked until auth succeeds',
      (tester) async {
    final db = await _seededDb(const AppLockSettings(enabled: true));
    final fake = FakeAppLockService(authenticateResults: [false]);
    await _startUi(tester, fake, db: db);

    expect(find.byKey(const ValueKey('app-lock-screen')), findsOneWidget);
    expect(find.text('Orbit is locked'), findsOneWidget);
    expect(find.text('Unlock'), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(fake.authenticateCalls, 1);

    fake.pendingAuth = Completer<bool>();
    await tester.tap(find.byKey(const ValueKey('app-lock-unlock')));
    await tester.pump();
    expect(find.byKey(const ValueKey('app-lock-screen')), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(fake.authenticateCalls, 2);

    fake.pendingAuth!.complete(true);
    fake.pendingAuth = null;
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-lock-screen')), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('failed authentication keeps the app locked and allows retry',
      (tester) async {
    final db = await _seededDb(const AppLockSettings(enabled: true));
    final fake = FakeAppLockService(authenticateResults: [false, false]);
    await _startUi(tester, fake, db: db);

    expect(find.byKey(const ValueKey('app-lock-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('app-lock-error')), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(fake.authenticateCalls, 1);

    await tester.tap(find.byKey(const ValueKey('app-lock-unlock')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-lock-screen')), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(fake.authenticateCalls, 2);
    await stopUi(tester);
  });

  testWidgets('resume locks after the timeout and stays unlocked within it',
      (tester) async {
    final db = await _seededDb(
      const AppLockSettings(enabled: true, timeoutSeconds: 60),
    );
    final fake = FakeAppLockService(authenticateResults: [true, false]);
    var now = DateTime(2026, 1, 1, 12);
    await _startUi(tester, fake, db: db, clock: () => now);

    expect(find.byType(AppShell), findsOneWidget);
    expect(fake.authenticateCalls, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    now = now.add(const Duration(seconds: 30));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byKey(const ValueKey('app-lock-screen')), findsNothing);
    expect(fake.authenticateCalls, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    now = now.add(const Duration(seconds: 61));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-lock-screen')), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(fake.authenticateCalls, 2);
    await stopUi(tester);
  });

  testWidgets('immediate timeout locks whenever the app leaves foreground',
      (tester) async {
    final db = await _seededDb(const AppLockSettings(enabled: true));
    final fake = FakeAppLockService(authenticateResults: [true, false]);
    final now = DateTime(2026, 1, 1, 12);
    await _startUi(tester, fake, db: db, clock: () => now);

    expect(find.byType(AppShell), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-lock-screen')), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(fake.authenticateCalls, 2);
    await stopUi(tester);
  });

  testWidgets('locking hides pushed routes as well as the shell',
      (tester) async {
    final db = await _seededDb(const AppLockSettings(enabled: true));
    final fake = FakeAppLockService(authenticateResults: [true, false]);
    final now = DateTime(2026, 1, 1, 12);
    await _startUi(tester, fake, db: db, clock: () => now);

    await _openSettings(tester);
    await tester.tap(find.byKey(const ValueKey('settings-trash')));
    await tester.pumpAndSettle();
    expect(find.text('Trash is empty.'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-lock-screen')), findsOneWidget);
    expect(find.text('Trash is empty.'), findsNothing);
    expect(find.byType(AppShell), findsNothing);
    await stopUi(tester);
  });

  testWidgets('screenshot protection applies on start/resume and clears',
      (tester) async {
    final db = await _seededDb(
      const AppLockSettings(
        enabled: true,
        screenshotProtection: true,
        timeoutSeconds: 300,
      ),
    );
    final fake = FakeAppLockService(authenticateResults: [true]);
    var now = DateTime(2026, 1, 1, 12);
    await _startUi(tester, fake, db: db, clock: () => now);

    expect(fake.secureFlagCalls.last, isTrue);
    fake.secureFlagCalls.clear();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    now = now.add(const Duration(seconds: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    expect(fake.secureFlagCalls, contains(true));

    await _openSettings(tester);
    await tester.tap(find.byKey(const ValueKey('settings-security-nav')));
    await tester.pumpAndSettle();
    final toggle = find.byKey(const ValueKey('settings-screenshot-toggle'));
    await _scrollTo(tester, toggle);
    expect(tester.widget<Switch>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect((await AppLockStore(db).load()).screenshotProtection, isFalse);
    expect(fake.secureFlagCalls.last, isFalse);
    await stopUi(tester);
  });

  testWidgets('app lock stays off when the device has no screen lock',
      (tester) async {
    final fake = FakeAppLockService(deviceSecure: false);
    final app = await _startUi(tester, fake);
    await _openSettings(tester);
    await tester.tap(find.byKey(const ValueKey('settings-security-nav')));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('settings-app-lock-toggle'));
    await _scrollTo(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(
      find.text('Set a screen lock on your phone first.'),
      findsOneWidget,
    );
    expect((await AppLockStore(app.db).load()).enabled, isFalse);
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(fake.authenticateCalls, 0);
    expect(
      tester
          .widget<Switch>(
            find.byKey(const ValueKey('settings-screenshot-toggle')),
          )
          .onChanged,
      isNull,
    );
    await stopUi(tester);
  });

  testWidgets('enabling app lock authenticates and persists settings',
      (tester) async {
    final fake = FakeAppLockService(
      deviceSecure: true,
      authenticateResults: [true],
    );
    final app = await _startUi(tester, fake);
    await _openSettings(tester);
    await tester.tap(find.byKey(const ValueKey('settings-security-nav')));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('settings-app-lock-toggle'));
    await _scrollTo(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(fake.authenticateCalls, 1);
    expect((await AppLockStore(app.db).load()).enabled, isTrue);
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(find.byKey(const ValueKey('app-lock-timeout-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('app-lock-timeout-60')), findsOneWidget);
    expect(find.byKey(const ValueKey('app-lock-timeout-300')), findsOneWidget);
    expect(find.text('Immediately'), findsOneWidget);

    final timeout = find.byKey(const ValueKey('app-lock-timeout-300'));
    await _scrollTo(tester, timeout);
    await tester.tap(timeout);
    await tester.pumpAndSettle();
    expect((await AppLockStore(app.db).load()).timeoutSeconds, 300);

    final screenshot = find.byKey(const ValueKey('settings-screenshot-toggle'));
    await _scrollTo(tester, screenshot);
    await tester.tap(screenshot);
    await tester.pumpAndSettle();

    final saved = await AppLockStore(app.db).load();
    expect(saved.screenshotProtection, isTrue);
    expect(fake.secureFlagCalls.last, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byKey(const ValueKey('app-lock-screen')), findsNothing);
    await stopUi(tester);
  });

  testWidgets('backward wall-clock jump locks immediately on resume',
      (tester) async {
    final db = await _seededDb(
      const AppLockSettings(enabled: true, timeoutSeconds: 300),
    );
    final fake = FakeAppLockService(authenticateResults: [true, false]);
    var now = DateTime(2026, 1, 1, 12);
    await _startUi(tester, fake, db: db, clock: () => now);

    expect(find.byType(AppShell), findsOneWidget);
    expect(fake.authenticateCalls, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    now = now.subtract(const Duration(minutes: 5));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-lock-screen')), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(fake.authenticateCalls, 2);
    await stopUi(tester);
  });

  testWidgets('incoming shares queue while locked and flush on unlock',
      (tester) async {
    final db = await _seededDb(const AppLockSettings(enabled: true));
    final fake = FakeAppLockService(authenticateResults: [false, true]);
    final shares = StreamController<SharedFile>.broadcast();
    addTearDown(shares.close);
    final dir = Directory.systemTemp.createTempSync('orbit-lock-share-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final sharedFile = File(p.join(dir.path, 'secret.txt'))
      ..writeAsStringSync('queued while locked');

    await startUi(
      tester,
      overrides: [
        databaseProvider.overrideWithValue(db),
        appLockServiceProvider.overrideWithValue(fake),
        sharedFilesProvider.overrideWith((ref) => shares.stream),
      ],
    );

    expect(find.byKey(const ValueKey('app-lock-screen')), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    // Ensure post-frame lock state sync has settled.
    await tester.pump();

    shares.add(SharedFile(path: sharedFile.path, name: 'secret.txt'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(await db.allNodes(), isEmpty);
    expect(await db.jobsNow(), isEmpty);
    expect(sharedFile.existsSync(), isTrue);
    expect(find.text('Added to Transfers.'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('app-lock-unlock')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if ((await db.jobsNow()).isNotEmpty) break;
    }

    final jobs = await db.jobsNow();
    expect(jobs, isNotEmpty);
    expect(find.byType(AppShell), findsOneWidget);
    // Let the transfer queue's 2s bundle idle flush timer fire before teardown.
    await tester.pump(const Duration(seconds: 3));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await stopUi(tester);
  });
}
