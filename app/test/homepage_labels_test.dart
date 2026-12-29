import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/l10n/gen/app_localizations.dart';
import 'package:orbit/main.dart';
import 'package:orbit/transfers/transfers_button.dart';
import 'package:orbit/ui/theme.dart';

import 'ui_harness.dart';

List<JobRow> _jobs(int count) => [
      for (var i = 0; i < count; i++)
        JobRow(
          id: '$i',
          kind: 'upload',
          state: JobState.queued.index,
          payload: '{}',
          attempts: 0,
          nextRunAt: 0,
          createdAt: 0,
          updatedAt: 0,
        ),
    ];

/// The count pill must paint fully inside the button's bounds. It is
/// rendered directly (no Badge widget, whose 16dp anchoring painted
/// 99+ past the right edge) and must not live inside the clipping
/// Material/IconButton.
void _expectBadgeInsideButton(WidgetTester tester) {
  final badgeText = find.text('99+');
  expect(badgeText, findsOneWidget);
  expect(find.text('150'), findsNothing);
  final buttonRect =
      tester.getRect(find.byKey(const ValueKey('open-transfers')));
  final badgeRect = tester.getRect(badgeText);
  expect(buttonRect.contains(badgeRect.topLeft), isTrue,
      reason: 'badge $badgeRect starts outside button $buttonRect');
  expect(buttonRect.contains(badgeRect.bottomRight), isTrue,
      reason: 'badge $badgeRect ends outside button $buttonRect');
  // On the old layout the badge lived inside the IconButton, under the
  // clipping circle/capsule Material.
  expect(
    find.ancestor(of: badgeText, matching: find.byType(IconButton)),
    findsNothing,
    reason: 'count pill must be outside the clipping Material/IconButton',
  );
  expect(
    find.ancestor(of: badgeText, matching: find.byType(Badge)),
    findsNothing,
    reason: 'count pill is rendered directly, not via Badge',
  );
}

void main() {
  setUpAll(() async {
    // Load the bundled OrbitSans so text measurements match Android
    // instead of the test font.
    final loader = FontLoader('OrbitSans');
    for (final asset in const [
      'assets/fonts/PlusJakartaSans-Regular.ttf',
      'assets/fonts/PlusJakartaSans-Medium.ttf',
      'assets/fonts/PlusJakartaSans-SemiBold.ttf',
      'assets/fonts/PlusJakartaSans-Bold.ttf',
    ]) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  });

  // Real localized strings per locale, so a locale that never switches
  // (the old localeTestValue approach) fails this test.
  const labels = <String, (String, String)>{
    'en': ('Documents', 'Safe folder'),
    'es': ('Documentos', 'Carpeta segura'),
    'hi': ('दस्तावेज़', 'सेफ़ फ़ोल्डर'),
  };
  for (final entry in labels.entries) {
    testWidgets('homepage labels fit at 360dp, 1.3x text, ${entry.key}',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = await startUi(
        tester,
        width: 360,
        height: 1200,
        overrides: [
          localeProvider.overrideWith((ref) => Stream.value(entry.key)),
        ],
      );
      // A real document, so the card shows its size
      // instead of the empty-vault 0 B state.
      await app.service.importFile(
        null,
        'notes.txt',
        List<int>.filled(123456, 97),
      );
      await tester.pumpAndSettle();

      final documentsCard = find.byKey(const ValueKey('category-documents'));
      final safeFolderCard =
          find.byKey(const ValueKey('collection-safe-folder'));
      expect(documentsCard, findsOneWidget);
      expect(safeFolderCard, findsOneWidget);

      final (documentsLabel, safeFolderLabel) = entry.value;
      for (final (card, label, maxLines) in [
        (documentsCard, documentsLabel, null),
        // Safe folder is a full-width CleanRow on current main; its
        // title caps at 2 lines, which fits the full label here.
        (safeFolderCard, safeFolderLabel, 2),
      ]) {
        final text = find.descendant(of: card, matching: find.text(label));
        expect(text, findsOneWidget,
            reason: '$label should render in locale ${entry.key}');
        final widget = tester.widget<Text>(text);
        // Full width at real size: never ellipsized and never scaled
        // down. OrbitIcon uses a FittedBox internally, so check the
        // label Text itself has no FittedBox ancestor.
        expect(widget.maxLines, maxLines);
        // CleanRow (used by Safe folder on 0.32.0+) declares ellipsis as a
        // safety fallback; didExceedMaxLines below proves nothing truncates.
        if (maxLines == null) {
          expect(widget.overflow, isNot(TextOverflow.ellipsis));
        }
        expect(widget.style?.fontSize, greaterThanOrEqualTo(13));
        expect(
          find.ancestor(of: text, matching: find.byType(FittedBox)),
          findsNothing,
        );
        expect(
          tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
          isFalse,
          reason: '$label must not drop text in locale ${entry.key}',
        );
        final cardRect = tester.getRect(card);
        final labelRect = tester.getRect(text);
        expect(cardRect.contains(labelRect.topLeft), isTrue);
        expect(cardRect.contains(labelRect.bottomRight), isTrue,
            reason: '$label $labelRect paints outside card $cardRect');
      }

      // Size text is really there and inside the card.
      for (final text in ['120.6 KB']) {
        final finder =
            find.descendant(of: documentsCard, matching: find.text(text));
        expect(finder, findsOneWidget);
        expect(
          tester.renderObject<RenderParagraph>(finder).didExceedMaxLines,
          isFalse,
          reason: '$text must not drop text in locale ${entry.key}',
        );
        final cardRect = tester.getRect(documentsCard);
        final rect = tester.getRect(finder);
        expect(cardRect.contains(rect.topLeft), isTrue);
        expect(cardRect.contains(rect.bottomRight), isTrue,
            reason: '$text $rect paints outside card $cardRect');
      }
      expect(tester.takeException(), isNull);
      await stopUi(tester);
    });
  }

  testWidgets('transfers badge caps at 99+ inside the button bounds',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        transferJobsProvider.overrideWith((ref) => Stream.value(_jobs(150))),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: orbitTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: Center(child: TransfersButton())),
        ),
      ),
    );
    await tester.pump();
    _expectBadgeInsideButton(tester);
    // Tapping the outer corner of the 99+ pill still opens Transfers.
    final pillRect = tester.getRect(find.text('99+'));
    await tester.tapAt(pillRect.topRight + const Offset(4, -1));
    await tester.pump();
    expect(container.read(transfersOpenProvider), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recent transfers badge caps at 99+ inside the button bounds',
      (tester) async {
    final app = await startUi(
      tester,
      width: 360,
      height: 1200,
      overrides: [
        transferJobsProvider.overrideWith((ref) => Stream.value(_jobs(150))),
      ],
    );
    await app.service.importFile(null, 'note.txt', utf8.encode('hello'));
    await tester.pumpAndSettle();
    await openRecentTab(tester);
    await tester.pumpAndSettle();
    _expectBadgeInsideButton(tester);
    expect(tester.takeException(), isNull);
    await stopUi(tester);
  });
}
