import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/library/library_screen.dart';
import 'package:orbit/library/recent_screen.dart';
import 'package:orbit/main.dart';
import 'package:orbit/settings/settings_screen.dart';

import 'ui_harness.dart';

void _selectTab(WidgetTester tester, int tab) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OrbitApp)),
    listen: false,
  );
  container.read(selectedTabProvider.notifier).state = tab;
}

void main() {
  // A fresh AppShell after app lock starts with the tab that was already
  // selected in the parent scope. That tab must be built, not left blank.
  testWidgets('restored Settings tab renders on a fresh shell', (tester) async {
    await startUi(
      tester,
      overrides: [selectedTabProvider.overrideWith((ref) => 2)],
    );
    expect(find.byType(SettingsScreen), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('restored Recent tab renders on a fresh shell', (tester) async {
    await startUi(
      tester,
      overrides: [selectedTabProvider.overrideWith((ref) => 1)],
    );
    expect(find.byType(RecentScreen), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('tab switches slide like a pager, keep state, and pause tickers',
      (tester) async {
    await startUi(tester);
    expect(find.byType(LibraryScreen), findsOneWidget);
    final libraryElement = tester.element(find.byType(LibraryScreen));

    _selectTab(tester, 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(find.byType(RecentScreen), findsOneWidget);
    // Mid-flight the incoming tab is still travelling in from the right,
    // not crossfaded in place.
    expect(tester.getTopLeft(find.byType(RecentScreen)).dx, greaterThan(100));
    expect(tester.getTopLeft(find.byType(LibraryScreen)).dx, lessThan(-100));

    final outgoingIgnore = tester.widget<IgnorePointer>(
      find
          .ancestor(
            of: find.byType(LibraryScreen),
            matching: find.byType(IgnorePointer),
          )
          .first,
    );
    expect(outgoingIgnore.ignoring, isTrue);

    await tester.pumpAndSettle();
    expect(find.byType(RecentScreen), findsOneWidget);
    expect(find.byType(LibraryScreen), findsNothing);
    expect(find.byType(LibraryScreen, skipOffstage: false), findsOneWidget);
    // Inactive tabs disable TickerMode so offstage animations do not burn CPU.
    final inactiveTicker = tester.widget<TickerMode>(
      find
          .ancestor(
            of: find.byType(LibraryScreen, skipOffstage: false),
            matching: find.byType(TickerMode),
          )
          .first,
    );
    expect(inactiveTicker.enabled, isFalse);
    final activeTicker = tester.widget<TickerMode>(
      find
          .ancestor(
            of: find.byType(RecentScreen),
            matching: find.byType(TickerMode),
          )
          .first,
    );
    expect(activeTicker.enabled, isTrue);
    // The visited tab keeps its element and State across the switch. If the
    // slot wrapper changed type mid-flight, the subtree would be rebuilt.
    expect(
      identical(
        libraryElement,
        tester.element(find.byType(LibraryScreen, skipOffstage: false)),
      ),
      isTrue,
    );

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    _selectTab(tester, 2);
    await tester.pump();
    expect(find.byType(SettingsScreen), findsOneWidget);
    // Reduced motion fade-throughs briefly instead of snapping.
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(RecentScreen), findsNothing);
    await stopUi(tester);
  });

  testWidgets('far tab jump fade-throughs without passing the middle tab',
      (tester) async {
    await startUi(tester);
    _selectTab(tester, 2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(RecentScreen), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('phone system back on Recent and Settings returns to Home',
      (tester) async {
    await startUi(tester, width: 390, height: 844);
    expect(find.byType(LibraryScreen), findsOneWidget);

    _selectTab(tester, 1);
    await tester.pumpAndSettle();
    expect(find.byType(RecentScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(find.byType(RecentScreen), findsNothing);

    _selectTab(tester, 2);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);

    await stopUi(tester);
  });
}
