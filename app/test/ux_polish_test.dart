import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/ui/components.dart';
import 'package:orbit/ui/format.dart';
import 'package:orbit/ui/motion.dart';
import 'package:orbit/ui/orbit_feedback.dart';
import 'package:orbit/ui/orbit_icons.dart';
import 'package:orbit/ui/theme.dart';
import 'package:orbit/ui/tokens.dart';
import 'package:orbit/viewer/gallery_entry.dart';
import 'package:orbit/viewer/viewer_screen.dart';

import 'ui_harness.dart';

const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('palette pairs clear WCAG AA in light and dark', () {
    addTearDown(() => setOrbitDarkMode(false));
    for (final dark in [false, true]) {
      setOrbitDarkMode(dark);
      final surfaces = [
        OrbitColors.background,
        OrbitColors.surface,
        OrbitColors.surfaceRaised,
      ];
      for (final surface in surfaces) {
        for (final foreground in [
          OrbitColors.textPrimary,
          OrbitColors.textSecondary,
          OrbitColors.accent,
          OrbitColors.danger,
          OrbitColors.success,
          OrbitColors.warning,
        ]) {
          expect(
            _contrast(foreground, surface),
            greaterThanOrEqualTo(4.5),
            reason: 'dark=$dark foreground=$foreground surface=$surface',
          );
        }
      }
      expect(
        _contrast(OrbitColors.onAccent, OrbitColors.accent),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(OrbitColors.accent, OrbitColors.accentSoft),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  test('filter tints clear WCAG AA in light and dark', () {
    addTearDown(() => setOrbitDarkMode(false));
    for (final dark in [false, true]) {
      setOrbitDarkMode(dark);
      final surfaces = [
        OrbitColors.background,
        OrbitColors.surface,
        OrbitColors.surfaceRaised,
      ];
      for (final filter in FileFilter.values) {
        for (final surface in surfaces) {
          expect(
            _contrast(filterTint(filter), surface),
            greaterThanOrEqualTo(4.5),
            reason: 'dark=$dark filter=$filter surface=$surface',
          );
        }
      }
    }
  });

  test('theme configures page transitions, sheets, dialogs and snackbars', () {
    addTearDown(() => setOrbitDarkMode(false));
    for (final dark in [false, true]) {
      final theme = orbitTheme(dark: dark);
      expect(theme.brightness, dark ? Brightness.dark : Brightness.light);
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        expect(
          theme.pageTransitionsTheme.builders[platform],
          isA<OrbitPageTransitionsBuilder>(),
        );
      }
      final sheet = theme.bottomSheetTheme;
      expect(sheet.showDragHandle, isTrue);
      expect(sheet.elevation, 0);
      expect(sheet.modalElevation, 0);
      expect(sheet.backgroundColor, OrbitColors.settingsBackground);
      expect(sheet.dragHandleColor, isNotNull);
      expect(sheet.dragHandleSize, const Size(36, 4));
      final sheetShape = sheet.shape! as RoundedRectangleBorder;
      expect(
        sheetShape.borderRadius,
        const BorderRadius.vertical(
          top: Radius.circular(OrbitRadii.sheet),
        ),
      );
      final dialogShape = theme.dialogTheme.shape! as RoundedRectangleBorder;
      expect(
        dialogShape.borderRadius,
        BorderRadius.circular(OrbitRadii.large),
      );
      expect(theme.dialogTheme.elevation, 0);
      expect(theme.snackBarTheme.behavior, SnackBarBehavior.floating);
      expect(theme.snackBarTheme.elevation, 0);
    }
  });

  testWidgets('page route slides in and uses short fade when reduced',
      (tester) async {
    addTearDown(() => setOrbitDarkMode(false));
    OrbitPageRoute<void>? route;
    await tester.pumpWidget(
      MaterialApp(
        theme: orbitTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  route = OrbitPageRoute<void>(
                    builder: (_) =>
                        const Scaffold(body: Center(child: Text('Second'))),
                  );
                  Navigator.of(context).push(route!);
                },
                child: const Text('Go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    await tester.pump();
    expect(route!.transitionDuration, const Duration(milliseconds: 300));
    expect(route!.reverseTransitionDuration, const Duration(milliseconds: 260));
    expect(find.byType(FadeTransition), findsNothing);
    expect(find.byType(SlideTransition), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);

    // A predictive back edge swipe drags the page with the finger, can be
    // cancelled back to rest, and pops when committed.
    Future<void> sendBackGesture(String method, Map<String, dynamic> args) {
      final message = const StandardMethodCodec().encodeMethodCall(
        MethodCall(method, args),
      );
      return tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/backgesture',
        message,
        (ByteData? _) {},
      );
    }

    Future<void> startSwipe() => sendBackGesture('startBackGesture', {
          'touchOffset': <double>[5.0, 300.0],
          'progress': 0.0,
          'swipeEdge': 0,
        });
    Future<void> dragSwipe(double progress) =>
        sendBackGesture('updateBackGestureProgress', {
          'x': 5.0 + progress * 400,
          'y': 300.0,
          'progress': progress,
          'swipeEdge': 0,
        });

    final restingDx = tester.getTopLeft(find.text('Second')).dx;
    await startSwipe();
    await dragSwipe(0.5);
    await tester.pump();
    expect(find.text('Second'), findsOneWidget);
    // Halfway through the swipe the page has followed the finger halfway
    // out, instead of sitting at rest waiting for the pop.
    expect(
      tester.getTopLeft(find.text('Second')).dx,
      greaterThan(restingDx + 100),
    );

    await sendBackGesture('cancelBackGesture', {});
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Second')).dx, closeTo(restingDx, 1));

    await startSwipe();
    await dragSwipe(0.8);
    await sendBackGesture('commitBackGesture', {});
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsNothing);
    expect(find.text('Go'), findsOneWidget);

    route = null;
    await tester.pumpWidget(const SizedBox.shrink());
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: orbitTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  route = OrbitPageRoute<void>(
                    builder: (_) =>
                        const Scaffold(body: Center(child: Text('Instant'))),
                  );
                  Navigator.of(context).push(route!);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    // Reduced motion keeps a short fade instead of a jump cut.
    expect(route!.transitionDuration, const Duration(milliseconds: 120));
    expect(route!.reverseTransitionDuration, const Duration(milliseconds: 120));
    expect(find.byType(FadeTransition), findsWidgets);
    expect(find.byType(SlideTransition), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Instant'), findsOneWidget);
  });

  testWidgets('empty state, title and grouped divider stay accessible',
      (tester) async {
    var taps = 0;
    var backs = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: orbitTheme(),
        home: Scaffold(
          body: Column(
            children: [
              PageTitle(
                'Title',
                subtitle: 'Quiet subtitle',
                onBack: () => backs++,
                trailing: const Icon(Icons.more_horiz_rounded),
              ),
              const OrbitRowDivider(indent: 60),
              Expanded(
                child: OrbitEmptyState(
                  icon: Icons.folder_open_outlined,
                  title: 'Nothing here yet',
                  body: 'Plain words and one clear action.',
                  primaryLabel: 'Primary',
                  onPrimary: () => taps++,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Title'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is OrbitIcon && widget.glyph == OrbitGlyph.back,
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    expect(backs, 1);
    expect(find.text('Nothing here yet'), findsOneWidget);
    await tester.tap(find.text('Primary'));
    await tester.pump();
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recent image rows pass the image gallery to the viewer',
      (tester) async {
    final app = await startUi(tester);
    final png = base64Decode(_png);
    final first = await app.service.importFile(null, 'first.png', png);
    final second = await app.service.importFile(null, 'second.png', png);
    await app.service.importFile(null, 'note.txt', utf8.encode('hello'));
    await tester.runAsync(() async {
      await app.service.thumbnailFor(first);
      await app.service.thumbnailFor(second);
    });
    await tester.pumpAndSettle();

    await openRecentTab(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('recent-file-$first')));
    await tester.pumpAndSettle();

    final viewer = tester.widget<ViewerScreen>(find.byType(ViewerScreen));
    final List<GalleryEntry> gallery = viewer.gallery!;
    expect(gallery, hasLength(2));
    expect(
      gallery.map((entry) => entry.nodeId).toSet(),
      {first, second},
    );
    final expectedIndex = gallery.indexWhere((entry) => entry.nodeId == first);
    expect(viewer.initialIndex, expectedIndex);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.semanticLabel == 'first.png',
      ),
      findsOneWidget,
    );
    await stopUi(tester);
  });

  testWidgets('search image results open the viewer with a gallery',
      (tester) async {
    final app = await startUi(tester);
    final png = base64Decode(_png);
    final a = await app.service.importFile(null, 'photo-a.png', png);
    final b = await app.service.importFile(null, 'photo-b.png', png);
    await app.service.importFile(null, 'report.txt', utf8.encode('hello'));
    await tester.runAsync(() async {
      await app.service.thumbnailFor(a);
      await app.service.thumbnailFor(b);
    });
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav-search')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('search-field')), 'photo');
    await tester.pumpAndSettle();
    await tester.tap(find.text('photo-a.png'));
    await tester.pumpAndSettle();

    final viewer = tester.widget<ViewerScreen>(find.byType(ViewerScreen));
    final List<GalleryEntry> gallery = viewer.gallery!;
    expect(gallery, hasLength(2));
    expect(
      gallery.map((entry) => entry.nodeId).toSet(),
      {a, b},
    );
    final expectedIndex = gallery.indexWhere((entry) => entry.nodeId == a);
    expect(viewer.initialIndex, expectedIndex);
    await stopUi(tester);
  });

  testWidgets('search shows recent queries after clearing', (tester) async {
    final app = await startUi(tester);
    await app.service.importFile(null, 'notes.txt', utf8.encode('hello'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-search')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('search-field')),
      'notes',
    );
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search-clear')));
    await tester.pumpAndSettle();

    expect(find.text('You might be looking for'), findsOneWidget);
    final chip = find.text('notes');
    expect(chip, findsOneWidget);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('notes.txt'), findsOneWidget);
    await stopUi(tester);
  });

  test('dynamic wallpaper seeds clear WCAG AA in light and true dark', () {
    addTearDown(() {
      setOrbitDynamicSeed(null);
      setOrbitDarkMode(false);
    });
    const seeds = <Color>[
      Color(0xFF2563EB), // blue
      Color(0xFF16A34A), // green
      Color(0xFF7C3AED), // purple
      Color(0xFFDC2626), // red
      Color(0xFFD97706), // amber
      Color(0xFF0D9488), // teal
    ];
    for (final seed in seeds) {
      setOrbitDynamicSeed(seed);
      for (final dark in [false, true]) {
        setOrbitDarkMode(dark);
        if (dark) {
          expect(OrbitColors.background.computeLuminance(), lessThan(0.02));
        }
        final surfaces = [
          OrbitColors.background,
          OrbitColors.surface,
          OrbitColors.surfaceRaised,
        ];
        for (final surface in surfaces) {
          for (final foreground in [
            OrbitColors.textPrimary,
            OrbitColors.textSecondary,
            OrbitColors.accent,
            OrbitColors.danger,
            OrbitColors.success,
            OrbitColors.warning,
          ]) {
            expect(
              _contrast(foreground, surface),
              greaterThanOrEqualTo(4.5),
              reason: 'seed=$seed dark=$dark fg=$foreground surface=$surface',
            );
          }
        }
        expect(
          _contrast(OrbitColors.onAccent, OrbitColors.accent),
          greaterThanOrEqualTo(4.5),
          reason: 'seed=$seed dark=$dark onAccent/accent',
        );
        expect(
          _contrast(OrbitColors.accent, OrbitColors.accentSoft),
          greaterThanOrEqualTo(4.5),
          reason: 'seed=$seed dark=$dark accent/accentSoft',
        );
      }
    }
  });

  testWidgets('confirm dialog anchors to bottom on phones and centers on wide',
      (tester) async {
    addTearDown(tester.view.reset);

    Future<Rect> openAt(Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: orbitTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => OrbitConfirmDialog.show(
                    context,
                    key: const ValueKey('confirm-layout-test'),
                    title: 'Delete file?',
                    body: 'This moves the file to Trash.',
                    confirmLabel: 'Delete',
                    destructive: true,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final rect =
          tester.getRect(find.byKey(const ValueKey('confirm-layout-test')));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      return rect;
    }

    final phoneRect = await openAt(const Size(360, 800));
    expect(phoneRect.bottom, greaterThan(720),
        reason: 'compact phones should anchor confirm dialogs at the bottom');

    final wideRect = await openAt(const Size(900, 800));
    expect((wideRect.center.dy - 400).abs(), lessThan(80),
        reason: 'wide screens should center confirm dialogs');
  });

  testWidgets('expandable header fits 1x and 2x text and collapses on scroll',
      (tester) async {
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;

    for (final scale in [1.0, 2.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: orbitTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                final metrics = OrbitExpandableHeader.metricsFor(
                  context,
                  hasSubtitle: true,
                );
                return OrbitExpandableHeaderSnap(
                  controller: controller,
                  collapseExtent: metrics.collapseExtent,
                  child: CustomScrollView(
                    controller: controller,
                    slivers: [
                      const OrbitExpandableHeader(
                        title: 'Settings',
                        subtitle: 'Orbit vault preferences',
                        titleKey: ValueKey('expandable-title'),
                      ),
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => ListTile(
                            title: Text('Row $index'),
                          ),
                          childCount: 40,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('expandable-title')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'scale=$scale initial');

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('expandable-title')), findsOneWidget);
      expect(controller.offset, greaterThan(0));
      expect(tester.takeException(), isNull, reason: 'scale=$scale scrolled');
    }
  });

  testWidgets('OrbitPressable supports long press and honors reduced motion',
      (tester) async {
    var longPressed = 0;
    Future<void> pump({required bool reduceMotion}) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: MaterialApp(
            theme: orbitTheme(),
            home: Scaffold(
              body: Center(
                child: OrbitPressable(
                  key: const ValueKey('pressable-target'),
                  customBorder: const CircleBorder(),
                  includeSemantics: false,
                  scale: 0.9,
                  onTap: null,
                  onLongPress: () => longPressed++,
                  child: const SizedBox(width: 64, height: 64),
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pump(reduceMotion: false);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('pressable-target'))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 120));
    // The spring press is most of the way to the 0.9 target by now, but it
    // is still settling rather than snapping to it.
    final pressedScale = tester
        .widget<Transform>(
          find.descendant(
            of: find.byKey(const ValueKey('pressable-target')),
            matching: find.byType(Transform),
          ),
        )
        .transform
        .storage[0];
    expect(pressedScale, lessThan(0.98));
    expect(pressedScale, greaterThan(0.85));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(longPressed, 1);

    await pump(reduceMotion: true);
    final reducedGesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('pressable-target'))),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(
      tester
          .widget<Transform>(
            find.descendant(
              of: find.byKey(const ValueKey('pressable-target')),
              matching: find.byType(Transform),
            ),
          )
          .transform
          .storage[0],
      closeTo(1.0, 0.001),
    );
    await reducedGesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('content switcher and sliver reveal honor reduced motion',
      (tester) async {
    Future<void> pumpSwitcher({
      required bool loaded,
      required bool reduceMotion,
    }) {
      return tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: MaterialApp(
            theme: orbitTheme(),
            home: Scaffold(
              body: OrbitContentSwitcher(
                child: loaded
                    ? const Text('Loaded', key: ValueKey('loaded'))
                    : const OrbitLoadingBlock(key: ValueKey('loading')),
              ),
            ),
          ),
        ),
      );
    }

    await pumpSwitcher(loaded: false, reduceMotion: false);
    await pumpSwitcher(loaded: true, reduceMotion: false);
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byKey(const ValueKey('loading')), findsOneWidget);
    expect(find.byKey(const ValueKey('loaded')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('loading')), findsNothing);
    expect(find.byKey(const ValueKey('loaded')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpSwitcher(loaded: false, reduceMotion: true);
    await tester.pump();
    await pumpSwitcher(loaded: true, reduceMotion: true);
    // Reduced motion crossfades briefly instead of swapping instantly.
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('loading')), findsNothing);
    expect(find.byKey(const ValueKey('loaded')), findsOneWidget);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: false),
        child: MaterialApp(
          theme: orbitTheme(),
          home: const Scaffold(
            body: CustomScrollView(
              slivers: [
                OrbitSliverReveal(
                  key: ValueKey('sliver-reveal'),
                  sliver: SliverToBoxAdapter(child: Text('Sliver content')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 60));
    final animOpacity = tester
        .widget<SliverFadeTransition>(find.byType(SliverFadeTransition))
        .opacity
        .value;
    expect(animOpacity, lessThan(1.0));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SliverFadeTransition>(find.byType(SliverFadeTransition))
          .opacity
          .value,
      1.0,
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          theme: orbitTheme(),
          home: const Scaffold(
            body: CustomScrollView(
              slivers: [
                OrbitSliverReveal(
                  key: ValueKey('sliver-reveal-reduced'),
                  sliver: SliverToBoxAdapter(child: Text('Instant sliver')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(
      tester
          .widget<SliverFadeTransition>(find.byType(SliverFadeTransition))
          .opacity
          .value,
      1.0,
    );
  });
}
