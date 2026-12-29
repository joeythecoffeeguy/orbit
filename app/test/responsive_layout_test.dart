import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/ui/components.dart';
import 'package:orbit/ui/gallery.dart';
import 'package:orbit/ui/theme.dart';
import 'package:orbit/ui/tokens.dart';

import 'ui_harness.dart';

void main() {
  testWidgets('wide layout uses a navigation rail and keeps tabs working',
      (tester) async {
    await startUi(tester, width: 900, height: 800);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('rail-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsWidgets);
    expect(find.byKey(const ValueKey('settings-security-nav')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('rail-recent')));
    await tester.pumpAndSettle();
    expect(find.text('No recent files'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('rail-library')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing in transit'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('transfers-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-images')), findsOneWidget);
    await stopUi(tester);
  });

  testWidgets('design gallery renders tokens and components in dark at 200%',
      (tester) async {
    addTearDown(() => setOrbitDarkMode(false));
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      MaterialApp(
        theme: orbitTheme(dark: true),
        home: const DesignGalleryScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(OrbitColors.isDark, isTrue);
    expect(find.text('Design gallery'), findsOneWidget);
    expect(find.text('COLOUR'), findsOneWidget);
    expect(find.byType(OrbitCard), findsWidgets);
    expect(tester.takeException(), isNull);

    final scrollable = find.descendant(
      of: find.byType(DesignGalleryScreen),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Primary'),
      200,
      scrollable: scrollable,
    );
    expect(find.byType(FilledButton), findsWidgets);
    expect(find.byType(FilterChip), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('FILE TILES'),
      200,
      scrollable: scrollable,
    );
    expect(find.byType(TypeTile), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Nothing here yet'),
      200,
      scrollable: scrollable,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Nothing here yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('design gallery light golden', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: orbitTheme(),
        home: const DesignGalleryScreen(),
      ),
    );
    await tester.pump();
    await expectLater(
      find.byType(DesignGalleryScreen),
      matchesGoldenFile('goldens/design_gallery_light.png'),
    );
  });
}
