import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/ui/orbit_feedback.dart';
import 'package:orbit/ui/theme.dart';

Widget _harness({
  required VoidCallback onShow,
  bool dark = true,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: orbitTheme(dark: dark),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: onShow,
            child: const Text('Show'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('toast enters with motion, fires action pill, and dismisses',
      (tester) async {
    var undone = false;
    final key = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: key,
        theme: orbitTheme(dark: true),
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );

    OrbitToast.showOn(
      key.currentState,
      'Moved to Trash.',
      actionLabel: 'Undo',
      onAction: () => undone = true,
      tone: OrbitToastTone.success,
    );
    await tester.pump();
    // Mid-entrance frame is partially transparent before settling.
    final midOpacity = tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byKey(const ValueKey('orbit-toast')),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    expect(midOpacity, lessThan(1.0));

    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('orbit-toast')), findsOneWidget);
    expect(find.text('Moved to Trash.'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(undone, isTrue);
    expect(find.byKey(const ValueKey('orbit-toast')), findsNothing);
  });

  testWidgets('toast dismisses when swiped left, right, or down',
      (tester) async {
    for (final offset in const [
      Offset(-140, 0),
      Offset(140, 0),
      Offset(0, 90),
    ]) {
      final key = GlobalKey<ScaffoldMessengerState>();
      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: key,
          theme: orbitTheme(dark: true),
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );
      OrbitToast.showOn(key.currentState, 'Swipe me');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('orbit-toast')), findsOneWidget);

      await tester.drag(
        find.byKey(const ValueKey('orbit-toast')),
        offset,
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('orbit-toast')),
        findsNothing,
        reason: 'expected swipe $offset to dismiss toast',
      );
    }
  });

  testWidgets('toast springs back on a tiny drag below dismiss threshold',
      (tester) async {
    final key = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: key,
        theme: orbitTheme(dark: false),
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );
    OrbitToast.showOn(key.currentState, 'Stay here');
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const ValueKey('orbit-toast')),
      const Offset(20, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('orbit-toast')), findsOneWidget);
  });

  testWidgets('toast respects reduced motion', (tester) async {
    await tester.pumpWidget(
      _harness(
        disableAnimations: true,
        onShow: () {},
      ),
    );
    final context = tester.element(find.byType(FilledButton));
    OrbitToast.show(context, 'Instant');
    await tester.pump();
    final opacity = tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byKey(const ValueKey('orbit-toast')),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    expect(opacity, 1.0);
  });

  testWidgets(
      'action toast stays visible past 4.2s under accessible navigation',
      (tester) async {
    final key = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(accessibleNavigation: true),
        child: MaterialApp(
          scaffoldMessengerKey: key,
          theme: orbitTheme(dark: true),
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      ),
    );

    OrbitToast.showOn(
      key.currentState,
      'Moved to Trash.',
      actionLabel: 'Undo',
      onAction: () {},
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('orbit-toast')), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('orbit-toast')), findsOneWidget);
  });
}
