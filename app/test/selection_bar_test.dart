import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/library/selection_bar.dart';
import 'package:orbit/ui/orbit_icons.dart';
import 'package:orbit/ui/theme.dart';

void main() {
  testWidgets('selection bar floats and fits 320dp at 200 percent text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final taps = <String>[];
    final actions = <SelectionAction>[
      SelectionAction(
        key: const ValueKey('action-move'),
        icon: Icons.drive_file_move_outlined,
        glyph: OrbitGlyph.folder,
        label: 'Move',
        onTap: () => taps.add('move'),
      ),
      SelectionAction(
        key: const ValueKey('action-copy'),
        icon: Icons.copy_outlined,
        label: 'Copy',
        onTap: () => taps.add('copy'),
      ),
      SelectionAction(
        key: const ValueKey('action-rename'),
        icon: Icons.edit_outlined,
        glyph: OrbitGlyph.edit,
        label: 'Rename',
        onTap: () => taps.add('rename'),
      ),
      SelectionAction(
        key: const ValueKey('action-share'),
        icon: Icons.ios_share_rounded,
        glyph: OrbitGlyph.share,
        label: 'Share',
        onTap: () => taps.add('share'),
      ),
      SelectionAction(
        key: const ValueKey('action-favorite'),
        icon: Icons.star_border_rounded,
        glyph: OrbitGlyph.heart,
        label: 'Favorite',
        onTap: () => taps.add('favorite'),
      ),
      SelectionAction(
        key: const ValueKey('action-hide'),
        icon: Icons.visibility_off_outlined,
        label: 'Hide',
        onTap: () => taps.add('hide'),
      ),
      SelectionAction(
        key: const ValueKey('action-compress'),
        icon: Icons.archive_outlined,
        label: 'Compress',
        onTap: () => taps.add('compress'),
      ),
      SelectionAction(
        key: const ValueKey('action-delete'),
        icon: Icons.delete_outline,
        glyph: OrbitGlyph.trash,
        label: 'Delete',
        danger: true,
        onTap: () => taps.add('delete'),
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: orbitTheme(),
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: FileSelectionBar(actions: actions),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final bar = find.byKey(const ValueKey('selection-bar'));
    expect(bar, findsOneWidget);
    final rect = tester.getRect(bar);
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(320));
    expect(rect.bottom, lessThanOrEqualTo(640));
    expect(find.byType(OrbitIcon), findsNWidgets(4));

    await tester.tap(find.byKey(const ValueKey('action-delete')));
    expect(taps, ['delete']);

    await tester.tap(find.byKey(const ValueKey('selection-more')));
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Favorite'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('selection bar busy state shows progress and blocks taps',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: orbitTheme(),
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: FileSelectionBar(
            busyKey: const ValueKey('action-rename'),
            actions: [
              SelectionAction(
                key: const ValueKey('action-rename'),
                icon: Icons.edit_outlined,
                glyph: OrbitGlyph.edit,
                label: 'Rename',
                onTap: () => taps++,
              ),
              SelectionAction(
                key: const ValueKey('action-share'),
                icon: Icons.ios_share_rounded,
                label: 'Share',
                onTap: () => taps++,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    // Busy action lives behind More; opening it shows the spinner row.
    // Fixed pumps instead of settle: the spinner animates forever.
    await tester.tap(find.byKey(const ValueKey('selection-more')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('action-rename')));
    await tester.pump();
    expect(taps, 0);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('action-share')));
    await tester.pump();
    expect(taps, 0);
  });
}
