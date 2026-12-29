// Screenshot tour: renders the real app shell over seeded demo data in dark
// mode at 1080x2400 and writes PNGs. Skipped unless ORBIT_SHOTS is set to an
// output directory, so it never runs in the normal suite.
//
//   ORBIT_SHOTS=/tmp/shots flutter test test/screenshot_tour_test.dart
//   ORBIT_SHOTS=/tmp/shots ORBIT_SHOTS_LIGHT=1 flutter test ...   (light mode)
//   ORBIT_SHOTS=/tmp/shots flutter test test/screenshot_tour_test.dart \
//       --plain-name 'home'                                (one shot)

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:orbit/l10n/gen/app_localizations.dart';
import 'package:orbit/main.dart';
import 'package:orbit/ui/orbit_feedback.dart';
import 'package:orbit/ui/theme.dart';
import 'package:orbit/ui/tokens.dart';
import 'package:orbit/vault/secret_store.dart';

import 'bootstrap_harness.dart';
import 'ui_harness.dart';

final String? _outDir = Platform.environment['ORBIT_SHOTS'];
final bool _light = Platform.environment['ORBIT_SHOTS_LIGHT'] == '1';

// ignore: avoid_print
void _log(String m) => print('[tour] $m');

Future<ByteData> _fontBytes(String path) async {
  final bytes = await File(path).readAsBytes();
  return ByteData.view(bytes.buffer);
}

Future<void> _loadFonts() async {
  final sans = FontLoader('OrbitSans');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    sans.addFont(_fontBytes('assets/fonts/PlusJakartaSans-$weight.ttf'));
  }
  await sans.load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/flutter-sdk';
  final icons = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')..addFont(_fontBytes(icons.path));
    await loader.load();
  }
}

/// A soft two-colour gradient photo stand-in so thumbnails read as images.
Uint8List _photo(int seed, {int w = 480, int h = 360}) {
  const palettes = [
    [0xFF1E3A8A, 0xFF60A5FA],
    [0xFF7C2D12, 0xFFFDBA74],
    [0xFF14532D, 0xFF86EFAC],
    [0xFF581C87, 0xFFF0ABFC],
    [0xFF0F172A, 0xFF94A3B8],
    [0xFF831843, 0xFFFDA4AF],
    [0xFF134E4A, 0xFF5EEAD4],
    [0xFF713F12, 0xFFFDE047],
  ];
  final p = palettes[seed % palettes.length];
  final a = Color(p[0]);
  final b = Color(p[1]);
  final image = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final t = ((x / w) * 0.4 + (y / h) * 0.6).clamp(0.0, 1.0);
      final sun = (1 - ((x - w * 0.7).abs() + (y - h * 0.3).abs()) / (w * 0.5))
          .clamp(0.0, 1.0);
      final c = Color.lerp(a, b, t)!;
      image.setPixelRgb(
        x,
        y,
        (c.red + sun * 60).clamp(0, 255).toInt(),
        (c.green + sun * 50).clamp(0, 255).toInt(),
        (c.blue + sun * 30).clamp(0, 255).toInt(),
      );
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

Future<UiApp> _boot(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  tester.platformDispatcher.platformBrightnessTestValue =
      _light ? Brightness.light : Brightness.dark;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  _log('boot start');
  final app = await startUi(
    tester,
    width: 1080,
    height: 2400,
    overrides: overrides,
  );
  _log('boot ui');
  tester.view.devicePixelRatio = 3;
  await tester.pumpAndSettle();
  return app;
}

class Seeded {
  Seeded(this.app, this.photos, this.folder, this.doc);
  final UiApp app;
  final List<String> photos;
  final String folder;
  final String doc;
}

Future<Seeded> _seed(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  final app = await _boot(tester, overrides: overrides);
  final photos = <String>[];
  late String folder;
  late String doc;
  {
    _log('seed start');
    folder = await app.service.createFolder(null, 'Trip to Goa');
    _log('folder');
    await app.service.createFolder(null, 'Taxes 2026');
    for (var i = 0; i < 8; i++) {
      photos.add(
        await app.service.importFile(
          null,
          'IMG_20261${i}2_0915.png',
          _photo(i, w: i.isEven ? 480 : 360, h: i.isEven ? 360 : 480),
        ),
      );
    }
    doc = await app.service.importFile(
      null,
      'Passport scan notes.txt',
      'Passport renewal checklist\n- photo\n- old passport\n'.codeUnits,
    );
    await app.service.importFile(
      null,
      'Budget.md',
      '# Budget\n\n| Item | Cost |\n|---|---|\n| Rent | 900 |\n'.codeUnits,
    );
    await app.service.importFile(null, 'Voice memo.m4a', List.filled(2048, 7));
    await app.service.importFile(null, 'Beach clip.mp4', List.filled(4096, 3));
    await app.service.importFile(folder, 'sunset.png', _photo(3));
    _log('imports done');
  }
  await tester.pumpAndSettle();
  _log('seeded');
  await _settle(tester);
  _log('settled');
  return Seeded(app, photos, folder, doc);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 10),
  );
}

Future<void> _shot(WidgetTester tester, String name) async {
  await _settle(tester);
  final renderView = tester.binding.renderViews.first;
  final layer = renderView.debugLayer! as OffsetLayer;
  final size = tester.view.physicalSize;
  final bytes = await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & size);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  final suffix = _light ? '-light' : '';
  final file = File('$_outDir/$name$suffix.png');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes!);
  // ignore: avoid_print
  print('shot: ${file.path}');
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await _settle(tester);
}

void _tour(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    await body(tester);
    await stopUi(tester);
  }, skip: _outDir == null);
}

void main() {
  setUpAll(() async {
    if (_outDir != null) await _loadFonts();
  });

  _tour('home', (tester) async {
    await _seed(tester);
    await _shot(tester, '01-home');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await _shot(tester, '02-home-scrolled');
  });

  _tour('home-menus', (tester) async {
    await _seed(tester);
    await _tapKey(tester, 'library-more');
    await _shot(tester, '03-home-more-menu');
    await tester.tapAt(const Offset(10, 790));
    await _settle(tester);
    if (find
        .byKey(const ValueKey('library-sort-button'))
        .evaluate()
        .isNotEmpty) {
      await _tapKey(tester, 'library-sort-button');
      await _shot(tester, '04-home-sort-menu');
    }
  });

  _tour('drawer', (tester) async {
    await _seed(tester);
    final scaffold = find.byKey(const ValueKey('library-drawer'));
    if (scaffold.evaluate().isEmpty) {
      final state = tester.firstState<ScaffoldState>(find.byType(Scaffold));
      state.openDrawer();
    }
    await _settle(tester);
    await _shot(tester, '05-drawer');
  });

  _tour('category', (tester) async {
    final s = await _seed(tester);
    await _tapKey(tester, 'category-images');
    await _shot(tester, '10-images-grid');
    await tester
        .longPress(find.byKey(ValueKey('category-item-${s.photos[1]}')));
    await _settle(tester);
    await tester.tap(find.byKey(ValueKey('category-item-${s.photos[2]}')));
    await _shot(tester, '11-images-selection');
    await tester.binding.handlePopRoute();
    await _settle(tester);
    await _tapKey(tester, 'category-view-toggle');
    await _shot(tester, '12-images-list');
    await _tapKey(tester, 'menu-${s.photos[7]}');
    await _shot(tester, '13-image-action-sheet');
  });

  _tour('viewer', (tester) async {
    final s = await _seed(tester);
    await _tapKey(tester, 'category-images');
    await tester.tap(find.byKey(ValueKey('category-item-${s.photos[0]}')));
    await _settle(tester);
    await _shot(tester, '20-viewer');
    await _tapKey(tester, 'viewer-more');
    await _shot(tester, '21-viewer-more');
    await tester.tapAt(const Offset(10, 100));
    await _settle(tester);
    await _tapKey(tester, 'viewer-details');
    await _shot(tester, '22-viewer-details');
  });

  _tour('home-file-menu', (tester) async {
    final s = await _seed(tester);
    await _tapKey(tester, 'category-documents');
    await _tapKey(tester, 'category-view-toggle');
    await _tapKey(tester, 'menu-${s.doc}');
    await _shot(tester, '14-file-action-sheet');
  });

  _tour('recent', (tester) async {
    await _seed(tester);
    await openRecentTab(tester);
    await _settle(tester);
    await _shot(tester, '30-recent');
  });

  _tour('search', (tester) async {
    await _seed(tester);
    final nav = find.byKey(const ValueKey('nav-search'));
    if (nav.evaluate().isNotEmpty) {
      await tester.tap(nav);
    } else {
      await _tapKey(tester, 'home-search-bar');
    }
    await _settle(tester);
    await _shot(tester, '31-search');
  });

  _tour('settings', (tester) async {
    await _seed(tester);
    await openSettingsTab(tester);
    await _settle(tester);
    await _shot(tester, '40-settings-reference');
  });

  for (final entry in {
    'library-menu-trash': '50-trash',
    'library-menu-tags': '51-tags',
    'library-menu-storage': '52-storage',
    'library-menu-favorites': '53-favorites',
    'library-menu-hidden': '54-hidden',
    'library-menu-rewind': '55-rewind',
  }.entries) {
    _tour(entry.value, (tester) async {
      await _seed(tester);
      await _tapKey(tester, 'library-more');
      final item = find.byKey(ValueKey(entry.key));
      if (item.evaluate().isEmpty) return;
      await tester.tap(item);
      await _settle(tester);
      await _shot(tester, entry.value);
    });
  }

  _tour('transfers', (tester) async {
    await _seed(tester);
    final open = find.byKey(const ValueKey('open-transfers'));
    if (open.evaluate().isEmpty) return;
    await tester.tap(open);
    await _settle(tester);
    await _shot(tester, '56-transfers');
  });

  _tour('home-dynamic', (tester) async {
    addTearDown(() => setOrbitDynamicSeed(null));
    await _seed(
      tester,
      overrides: [
        platformDynamicSeedProvider
            .overrideWith((_) async => const Color(0xFF0D6B4B)),
      ],
    );
    await _shot(tester, '06-home-dynamic');
  });

  _tour('folders', (tester) async {
    await _seed(tester);
    await _tapKey(tester, 'collection-folders');
    await _shot(tester, '07-folders');
  });

  _tour('welcome', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue =
        _light ? Brightness.light : Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpBootstrap(
      tester,
      store: InMemorySecretStore(),
      support: tempSupport(),
    );
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await _settle(tester);
    await _shot(tester, '60-welcome');
  });

  _tour('confirm-dialog', (tester) async {
    await _seed(tester);
    final ctx = tester.element(find.byType(Scaffold).first);
    OrbitConfirmDialog.show(
      ctx,
      title: 'Delete 2 items?',
      body: 'They move to Trash and can be restored anytime.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    await _settle(tester);
    await _shot(tester, '61-confirm-dialog');
    await tester.tap(find.text('Cancel'));
    await _settle(tester);
  });

  _tour('toasts', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue =
        _light ? Brightness.light : Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final messengerKey = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: messengerKey,
        theme: orbitTheme(dark: !_light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            Theme.of(context);
            return Scaffold(
              backgroundColor: OrbitColors.settingsBackground,
              body: const SizedBox.expand(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    OrbitToast.showOn(
      messengerKey.currentState,
      'Folder created',
      actionLabel: 'View',
      onAction: () {},
      tone: OrbitToastTone.success,
      duration: const Duration(seconds: 30),
    );
    await _settle(tester);

    final renderView = tester.binding.renderViews.first;
    final layer = renderView.debugLayer! as OffsetLayer;
    final size = tester.view.physicalSize;
    final toastRect = tester.getRect(find.byKey(const ValueKey('orbit-toast')));
    const dpr = 3.0;
    final bytes = await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & size);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final decoded = img.decodePng(data!.buffer.asUint8List())!;
      final cropWidth = decoded.width.clamp(0, 1080);
      final cropHeight = 520.clamp(0, decoded.height);
      final centerY = (toastRect.center.dy * dpr).round();
      final top =
          (centerY - cropHeight ~/ 2).clamp(0, decoded.height - cropHeight);
      final left = ((decoded.width - cropWidth) ~/ 2)
          .clamp(0, decoded.width - cropWidth);
      final cropped = img.copyCrop(
        decoded,
        x: left,
        y: top,
        width: cropWidth,
        height: cropHeight,
      );
      return Uint8List.fromList(img.encodePng(cropped));
    });
    final suffix = _light ? '-light' : '';
    final file = File('$_outDir/toast$suffix.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!);
    // ignore: avoid_print
    print('shot: ${file.path}');
  });
}
