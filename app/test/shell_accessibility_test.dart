import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/library/library_screen.dart';
import 'package:orbit/settings/settings_screen.dart';

import 'ui_harness.dart';

void main() {
  testWidgets('shell and settings survive 200 percent text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await startUi(tester, width: 360, height: 800);
    expect(tester.takeException(), isNull);

    await openRecentTab(tester);
    await tester.pumpAndSettle();
    expect(find.text('No recent files'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await openLibraryTab(tester);
    await tester.pumpAndSettle();
    await app.service.createFolder(null, 'A long folder name for testing');
    await app.service.importFile(
      null,
      'a long document name that should ellipsize.txt',
      utf8.encode('hello'),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await openRecentTab(tester);
    expect(tester.takeException(), isNull);
    await openSettingsTab(tester);
    expect(tester.takeException(), isNull);
    await openLibraryTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-transfers')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await openLibraryTab(tester);
    await tester.pumpAndSettle();
    await openSettingsTab(tester);
    await tester.pumpAndSettle();

    final settingsList = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('On-device OCR'),
      200,
      scrollable: settingsList,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-about-nav')),
      -200,
      scrollable: settingsList,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('settings-about-nav')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-about-nav')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('MIT license'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openLibraryTab(tester);
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await stopUi(tester);
  });

  for (final width in [320.0, 360.0]) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets(
        'bottom search bar spans width and opens search at $width with $textScale scale',
        (tester) async {
          if (textScale == 2.0) {
            tester.platformDispatcher.textScaleFactorTestValue = 2.0;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
          }
          await startUi(tester, width: width, height: 800);
          await tester.pumpAndSettle();

          final search = tester.getRect(
            find.byKey(const ValueKey('nav-search')),
          );
          expect(search.left, greaterThanOrEqualTo(40));
          expect(search.right, lessThanOrEqualTo(width - 40));
          expect(
            find.byKey(const ValueKey('tab-settings')),
            findsNothing,
          );
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(const ValueKey('nav-search')));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('search-field')), findsOneWidget);
          expect(tester.takeException(), isNull);

          await stopUi(tester);
        },
      );
    }
  }
}
