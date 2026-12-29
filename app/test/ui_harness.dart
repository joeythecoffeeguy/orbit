import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/main.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/recovery_phrase.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';

class UiApp {
  const UiApp({
    required this.db,
    required this.session,
    required this.service,
    required this.gateway,
  });

  final OrbitDatabase db;
  final VaultSession session;
  final VaultService service;
  final LocalGateway gateway;
}

/// Boots the real shell over an in-memory database and a local gateway.
Future<UiApp> startUi(
  WidgetTester tester, {
  HybridClock Function()? clock,
  double width = 600,
  double height = 1600,
  TelegramCredentialStore? telegramCredentialStore,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final root = Directory.systemTemp.createTempSync('orbit-ui-');
  addTearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  final store = InMemorySecretStore();
  final key = generateMasterKey(random: Random(11));
  await store.writeMasterKey(key);
  final session = VaultSession.fromMasterKey(key);
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final gateway = await LocalGateway.open(root);
  final metadata = LocalMetadataGateway(root);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        secretStoreProvider.overrideWithValue(store),
        databaseProvider.overrideWithValue(db),
        vaultSessionProvider.overrideWith((ref) => session),
        telegramCredentialStoreProvider.overrideWithValue(
          telegramCredentialStore ?? InMemoryTelegramCredentialStore(),
        ),
        telegramGatewayProvider.overrideWithValue(gateway),
        metadataGatewayProvider.overrideWithValue(metadata),
        appDirectoryProvider.overrideWithValue(root),
        if (clock != null) deviceClockProvider.overrideWithValue(clock),
        ...overrides,
      ],
      child: const OrbitApp(),
    ),
  );
  await tester.pumpAndSettle();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OrbitApp)),
    listen: false,
  );
  return UiApp(
    db: db,
    session: session,
    service: container.read(vaultServiceProvider),
    gateway: gateway,
  );
}

/// Opens Settings through the library drawer (bottom tabs are gone).
Future<void> openSettingsTab(WidgetTester tester) async {
  var more = find.byKey(const ValueKey('library-more'));
  if (more.evaluate().isEmpty) {
    await openLibraryTab(tester);
    more = find.byKey(const ValueKey('library-more'));
  }
  if (more.evaluate().isEmpty) {
    final scrollables = find.byType(Scrollable);
    for (var i = 0; i < 6 && more.evaluate().isEmpty; i++) {
      if (scrollables.evaluate().isEmpty) break;
      await tester.drag(scrollables.first, const Offset(0, 600));
      await tester.pumpAndSettle();
      more = find.byKey(const ValueKey('library-more'));
    }
  }
  await tester.ensureVisible(more);
  await tester.pumpAndSettle();
  await tester.tap(more);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('library-menu-settings')));
  await tester.pumpAndSettle();
}

/// Opens Recent through the home See all action.
Future<void> openRecentTab(WidgetTester tester) async {
  final seeAll = find.byKey(const ValueKey('home-recent-view-all'));
  if (seeAll.evaluate().isEmpty) {
    await openLibraryTab(tester);
  }
  await tester.ensureVisible(seeAll);
  await tester.pumpAndSettle();
  await tester.tap(seeAll);
  await tester.pumpAndSettle();
}

/// Returns to Library from Settings or Recent via their back buttons,
/// or from a folder page via the app bar back chevron.
Future<void> openLibraryTab(WidgetTester tester) async {
  Future<bool> tapWhenRevealed(Finder target) async {
    if (target.evaluate().isEmpty) {
      final scrollables = find.byType(Scrollable);
      for (var i = 0; i < 8 && target.evaluate().isEmpty; i++) {
        if (scrollables.evaluate().isEmpty) break;
        await tester.drag(scrollables.last, const Offset(0, 600));
        await tester.pumpAndSettle();
      }
    }
    if (target.evaluate().isEmpty) return false;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    return true;
  }

  final settingsBack = find.byKey(const ValueKey('settings-back-home'));
  final recentBack = find.byKey(const ValueKey('recent-back-home'));
  if (settingsBack.evaluate().isNotEmpty) {
    await tapWhenRevealed(settingsBack);
    return;
  }
  if (recentBack.evaluate().isNotEmpty) {
    await tapWhenRevealed(recentBack);
    return;
  }
  if (find.byKey(const ValueKey('settings-about-nav')).evaluate().isNotEmpty ||
      find.text('Settings').evaluate().isNotEmpty) {
    if (await tapWhenRevealed(settingsBack)) return;
  }
  final rail = find.byKey(const ValueKey('rail-library'));
  if (rail.evaluate().isNotEmpty) {
    await tester.tap(rail);
    await tester.pumpAndSettle();
    return;
  }
  for (var i = 0; i < 5; i++) {
    final back = find.byTooltip('Back');
    if (back.evaluate().isEmpty) break;
    await tester.tap(back);
    await tester.pumpAndSettle();
    if (find
        .byKey(const ValueKey('home-recent-view-all'))
        .evaluate()
        .isNotEmpty) {
      break;
    }
  }
}

Future<void> stopUi(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}
