import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/l10n/l10n.dart';
import 'package:orbit/main.dart';
import 'package:orbit/media/media_player_options_screen.dart';
import 'package:orbit/media/media_widgets.dart';
import 'package:orbit/viewer/media_tracks.dart';
import 'package:orbit/viewer/orbit_player.dart';
import 'package:orbit/viewer/player_options.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('player options survive saving and ignore damaged values', () {
    const options = PlayerOptions(
      autoNext: false,
      countdown: 10,
      skipIntro: true,
      buffer: 2,
      audioLanguage: 'hi',
      subtitleLanguage: 'en',
    );
    final back = PlayerOptions.parse(options.encode());
    expect(back.autoNext, isFalse);
    expect(back.countdown, 10);
    expect(back.skipIntro, isTrue);
    expect(back.skipRecap, isFalse);
    expect(back.buffer, 2);
    expect(back.audioLanguage, 'hi');
    expect(back.subtitleLanguage, 'en');

    expect(PlayerOptions.parse('not json').countdown, 5);
    final odd = PlayerOptions.parse(
      '{"countdown":900,"buffer":-4,"audio":"x; rm","subtitles":7}',
    );
    expect(odd.countdown, 30);
    expect(odd.buffer, 0);
    expect(odd.audioLanguage, 'en');
    expect(odd.subtitleLanguage, '');
    expect(odd.autoNext, isTrue);
  });

  test('the subtitle look reads the older saved form and the new one', () {
    final old = SubtitleLook.parse('120,10');
    expect(old.sizePercent, 120);
    expect(old.raisePercent, 10);
    expect(old.colour, 0);
    expect(old.backdrop, 1);

    final look = const SubtitleLook().copyWith(colour: 5, backdrop: -1);
    expect(look.colour, 1);
    expect(look.backdrop, 2);
    final back = SubtitleLook.parse(look.encode());
    expect(back.colour, 1);
    expect(back.backdrop, 2);
    expect(SubtitleLook.parse('1,2,3').sizePercent, 100);
  });

  test('the player is created with its options and takes an audio delay',
      () async {
    const channel = MethodChannel('orbit/player-options-test');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'create' ? 7 : true;
    });
    final player = OrbitMedia3Player(channel: channel, isAndroid: true)
      ..configure(buffer: 2, audioLanguage: 'es', subtitleLanguage: '');
    expect(await player.create(), 7);
    expect(calls.single.arguments, {
      'buffer': 2,
      'audioLanguage': 'es',
      'subtitleLanguage': '',
    });
    expect(
      await player.setAudioDelay(const Duration(milliseconds: -150)),
      isTrue,
    );
    expect(calls.last.method, 'setAudioDelay');
    expect(calls.last.arguments, {'ms': -150});
    player.dispose();
  });

  testWidgets('the playback screen saves each choice', (tester) async {
    // Tall enough to show every row at once.
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    addTearDown(() => PlayerOptions.current = const PlayerOptions());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaTheme(child: MediaPlayerOptionsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('5'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    for (final key in [
      'player-auto-next',
      'player-skip-intro',
      'player-countdown-more',
      'player-audio-less',
      'player-subtitles-more',
      'player-buffer-more',
      'player-auto-pip',
      'player-auto-subtitles',
      'player-idle-progress',
      'player-seek-spaced',
      'player-seek-inset-more',
      'player-hud-style-more',
      'player-speed-pill',
      'player-scrub-style-more',
      'player-frame-step',
    ]) {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    final saved = PlayerOptions.parse(
      await db.getSetting(PlayerOptions.settingKey),
    );
    expect(saved.autoNext, isFalse);
    expect(saved.skipIntro, isTrue);
    expect(saved.countdown, 6);
    expect(saved.audioLanguage, '');
    expect(saved.subtitleLanguage, 'en');
    expect(saved.buffer, 2);
    expect(saved.autoPip, isFalse);
    expect(saved.idleProgress, isFalse);
    expect(saved.seekSpaced, isTrue);
    expect(saved.seekInset, 2);
    expect(saved.hudStyle, 1);
    expect(saved.speedPill, isTrue);
    expect(saved.scrubStyle, 2);
    expect(saved.frameStep, isTrue);
    expect(saved.autoSubtitles, isFalse);
  });
}
