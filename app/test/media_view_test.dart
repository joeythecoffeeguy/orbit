import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/main.dart';
import 'package:orbit/telegram_gateway/fake_gateway.dart';
import 'package:orbit/ui/orbit_icons.dart';
import 'package:orbit/ui/theme.dart';
import 'package:orbit/vault/metadata_sync.dart';
import 'package:orbit/vault/playback_store.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:orbit/viewer/external_subtitles.dart';
import 'package:orbit/viewer/media_tracks.dart';
import 'package:orbit/viewer/media_view.dart';
import 'package:orbit/viewer/orbit_player.dart';
import 'package:orbit/viewer/player_options.dart';
import 'package:orbit/viewer/screen_brightness_service.dart';
import 'package:orbit/viewer/viewer_screen.dart';

class _FakeStreamService extends VaultService {
  _FakeStreamService({
    required this.database,
    required super.gateway,
    required super.metadataGateway,
    required super.session,
    required super.clockFactory,
  }) : super(db: database);

  final OrbitDatabase database;
  int streamOpens = 0;
  int stopCalls = 0;
  String? lastNodeId;

  @override
  Future<Uint8List> readFileBytes(String nodeId) async {
    throw StateError('media must stream instead of reading the whole file');
  }

  @override
  Future<MediaStreamHandle> openMediaStream(String nodeId) async {
    streamOpens++;
    lastNodeId = nodeId;
    return MediaStreamHandle(
      url: 'http://127.0.0.1:9/v/token/$nodeId',
      contentType: 'video/mp4',
      stop: () async {
        stopCalls++;
      },
    );
  }
}

OrbitPlayerState _copyState(
  OrbitPlayerState s, {
  bool? playing,
  int? playbackState,
  bool? isBuffering,
  bool? ended,
  Duration? position,
  Duration? duration,
  Duration? buffered,
  double? speed,
  int? videoWidth,
  int? videoHeight,
  bool? pip,
  String? error,
  List<String>? cues,
  MediaTracks? tracks,
}) {
  return OrbitPlayerState(
    playing: playing ?? s.playing,
    playbackState: playbackState ?? s.playbackState,
    isBuffering: isBuffering ?? s.isBuffering,
    ended: ended ?? s.ended,
    position: position ?? s.position,
    duration: duration ?? s.duration,
    buffered: buffered ?? s.buffered,
    speed: speed ?? s.speed,
    videoWidth: videoWidth ?? s.videoWidth,
    videoHeight: videoHeight ?? s.videoHeight,
    pip: pip ?? s.pip,
    error: error ?? s.error,
    cues: cues ?? s.cues,
    tracks: tracks ?? s.tracks,
  );
}

OrbitPlayerState _initialPlayerState({
  MediaTracks tracks = MediaTracks.empty,
}) {
  return OrbitPlayerState(
    duration: const Duration(seconds: 90),
    videoWidth: 1920,
    videoHeight: 1080,
    tracks: tracks,
  );
}

MediaTrack _track({
  required int index,
  required int groupIndex,
  required int trackIndex,
  String? label,
  String? language,
  bool selected = false,
}) {
  return MediaTrack(
    index: index,
    groupIndex: groupIndex,
    trackIndex: trackIndex,
    label: label,
    language: language,
    selected: selected,
  );
}

MediaTrack _withSelected(MediaTrack track, bool selected) {
  return MediaTrack(
    index: track.index,
    groupIndex: track.groupIndex,
    trackIndex: track.trackIndex,
    language: track.language,
    label: track.label,
    codec: track.codec,
    selected: selected,
  );
}

class _FakeMedia3Player extends OrbitMedia3Player {
  _FakeMedia3Player({
    OrbitPlayerState? initial,
    this.pipSupported = true,
    this.failOpenMessage,
  })  : _fakeState = initial ?? _initialPlayerState(),
        super(isAndroid: false);

  OrbitPlayerState _fakeState;
  final bool pipSupported;
  final String? failOpenMessage;
  bool created = false;
  bool disposed = false;
  int? _textureId;
  double volume = 1.0;
  bool backgroundResult = true;

  final List<String> openedUrls = [];
  final List<Duration> openStartPositions = [];
  final List<bool> openAutoPlay = [];
  final List<Duration> seekCalls = [];
  final List<double> speedCalls = [];
  final List<double> volumeCalls = [];
  final List<MediaTrack> audioTrackSelections = [];
  final List<MediaTrack?> subtitleSelections = [];
  final List<Duration> subtitleDelays = [];
  int createCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int enterPipCalls = 0;
  int isInPipCalls = 0;
  int startBackgroundCalls = 0;
  int stopBackgroundCalls = 0;

  @override
  bool get available => created && !disposed;

  @override
  int? get textureId => created && !disposed ? _textureId : null;

  @override
  OrbitPlayerState get state => _fakeState;

  void emit(OrbitPlayerState state) {
    if (disposed) return;
    _fakeState = state;
    notifyListeners();
  }

  @override
  Future<int?> create() async {
    createCalls++;
    created = true;
    _textureId = 42;
    return _textureId;
  }

  @override
  Future<bool> open(
    String url, {
    Duration startPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    openedUrls.add(url);
    openStartPositions.add(startPosition);
    openAutoPlay.add(autoPlay);
    final failure = failOpenMessage;
    if (failure != null) {
      throw Exception(failure);
    }
    _fakeState = _copyState(
      _fakeState,
      position: startPosition,
      playing: autoPlay,
    );
    notifyListeners();
    return true;
  }

  @override
  Future<bool> play() async {
    playCalls++;
    _fakeState = _copyState(_fakeState, playing: true, ended: false);
    notifyListeners();
    return true;
  }

  @override
  Future<bool> pause() async {
    pauseCalls++;
    _fakeState = _copyState(_fakeState, playing: false);
    notifyListeners();
    return true;
  }

  @override
  Future<bool> seekTo(Duration position) async {
    seekCalls.add(position);
    _fakeState = _copyState(
      _fakeState,
      position: position,
      ended: false,
    );
    notifyListeners();
    return true;
  }

  @override
  Future<bool> setVolume(double volume) async {
    volumeCalls.add(volume);
    this.volume = volume;
    return true;
  }

  @override
  Future<bool> setSpeed(double speed) async {
    speedCalls.add(speed);
    _fakeState = _copyState(_fakeState, speed: speed);
    notifyListeners();
    return true;
  }

  @override
  Future<bool> selectAudioTrack(MediaTrack track) async {
    audioTrackSelections.add(track);
    final tracks = _fakeState.tracks;
    _fakeState = _copyState(
      _fakeState,
      tracks: MediaTracks(
        audioTracks: [
          for (final entry in tracks.audioTracks)
            _withSelected(
              entry,
              entry.groupIndex == track.groupIndex &&
                  entry.trackIndex == track.trackIndex,
            ),
        ],
        subtitleTracks: tracks.subtitleTracks,
        selectedAudio: MediaTrackSelection(
          groupIndex: track.groupIndex,
          trackIndex: track.trackIndex,
        ),
        selectedText: tracks.selectedText,
      ),
    );
    notifyListeners();
    return true;
  }

  @override
  Future<bool> setSubtitleDelay(Duration delay) async {
    subtitleDelays.add(delay);
    return true;
  }

  @override
  Future<bool> selectSubtitleTrack(MediaTrack? track) async {
    subtitleSelections.add(track);
    final tracks = _fakeState.tracks;
    _fakeState = _copyState(
      _fakeState,
      tracks: MediaTracks(
        audioTracks: tracks.audioTracks,
        subtitleTracks: [
          for (final entry in tracks.subtitleTracks)
            _withSelected(
              entry,
              track != null &&
                  entry.groupIndex == track.groupIndex &&
                  entry.trackIndex == track.trackIndex,
            ),
        ],
        selectedAudio: tracks.selectedAudio,
        selectedText: track == null
            ? null
            : MediaTrackSelection(
                groupIndex: track.groupIndex,
                trackIndex: track.trackIndex,
              ),
      ),
    );
    notifyListeners();
    return true;
  }

  bool? skipSilence;
  final previews = <Duration>[];

  /// A one-pixel picture.
  static final _pixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
    '60e6kgAAAABJRU5ErkJggg==',
  );

  @override
  Future<Uint8List?> previewFrame(Duration at) async {
    previews.add(at);
    return _pixel;
  }

  bool? stable;
  int frames = 0;

  @override
  Future<void> setStableVolume(bool on) async => stable = on;

  @override
  Future<bool> saveFrame() async {
    frames++;
    return true;
  }

  int? boost;
  int? equalizer;

  @override
  Future<void> setSkipSilence(bool on) async => skipSilence = on;

  @override
  Future<void> setBoost(int db) async => boost = db;

  @override
  Future<List<String>> equalizerPresets() async => const ['Normal', 'Rock'];

  @override
  Future<void> setEqualizer(int preset) async => equalizer = preset;

  bool? autoPip;

  @override
  Future<void> setAutoPip(bool on) async => autoPip = on;

  @override
  Future<bool> enterPip() async {
    enterPipCalls++;
    if (!pipSupported) return false;
    _fakeState = _copyState(_fakeState, pip: true);
    notifyListeners();
    return true;
  }

  @override
  Future<bool> isInPip() async {
    isInPipCalls++;
    return _fakeState.pip;
  }

  @override
  Future<bool> startBackground() async {
    startBackgroundCalls++;
    if (!backgroundResult) return false;
    _fakeState = _copyState(_fakeState, playing: false);
    notifyListeners();
    return true;
  }

  @override
  Future<bool> stopBackground() async {
    stopBackgroundCalls++;
    return true;
  }

  @override
  void dispose() {
    if (disposed) return;
    disposed = true;
    super.dispose();
  }
}

class _FakeBrightnessService implements ScreenBrightnessService {
  _FakeBrightnessService({this.value = 0.5});

  double? value;
  final List<double?> writes = [];
  int reads = 0;

  @override
  Future<double?> currentBrightness() async {
    reads++;
    return value;
  }

  @override
  Future<void> setBrightness(double? value) async {
    writes.add(value);
    if (value != null) this.value = value;
  }
}

_FakeStreamService _service() {
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  return _FakeStreamService(
    database: db,
    gateway: FakeGateway(),
    metadataGateway: InMemoryMetadataGateway(),
    session: VaultSession.fromMasterKey(Uint8List(32)),
    clockFactory: () => const HybridClock(
      physicalMillis: 1700000000000,
      counter: 0,
      deviceId: 'media-view-test',
    ),
  );
}

Widget _app(Widget home, _FakeStreamService service) {
  return ProviderScope(
    overrides: [vaultServiceProvider.overrideWithValue(service)],
    child: MaterialApp(theme: orbitTheme(), home: home),
  );
}

void _useView(WidgetTester tester, {double textScale = 1.0}) {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Widget _videoApp(
  _FakeStreamService service,
  _FakeMedia3Player player, {
  String name = 'clip.mp4',
  String nodeId = 'node-1',
  PlaybackPositionStore? playbackStore,
  ScreenBrightnessService? brightnessService,
  bool autoPlay = true,
  bool loopVideo = false,
  ExternalSubtitleProvider? externalSubtitles,
}) {
  return _app(
    Scaffold(
      body: MediaView(
        nodeId: nodeId,
        name: name,
        externalSubtitles: externalSubtitles,
        media3PlayerFactory: () => player,
        playbackStore: playbackStore,
        brightnessService: brightnessService,
        autoPlay: autoPlay,
        loopVideo: loopVideo,
      ),
    ),
    service,
  );
}

Widget _audioApp(
  _FakeStreamService service,
  _FakeMedia3Player player, {
  String name = 'song.mp3',
  String nodeId = 'node-1',
  PlaybackPositionStore? playbackStore,
}) {
  return _app(
    Scaffold(
      body: MediaView(
        nodeId: nodeId,
        name: name,
        media3PlayerFactory: () => player,
        playbackStore: playbackStore,
      ),
    ),
    service,
  );
}

Future<void> _openMore(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('media-more')));
  await tester.pumpAndSettle();
}

Future<void> _closeMore(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('media-more-done')));
  await tester.pumpAndSettle();
}

Future<void> _tapMoreAction(WidgetTester tester, String key) async {
  await _openMore(tester);
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.pump();
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an mp4 opens the media view and reports a player failure',
      (tester) async {
    _useView(tester);
    final service = _service();
    await tester.pumpWidget(
      _app(
        const ViewerScreen(nodeId: 'node-1', name: 'clip.mp4'),
        service,
      ),
    );
    await tester.pumpAndSettle();

    expect(service.streamOpens, 1);
    expect(service.lastNodeId, 'node-1');
    expect(find.text('Preview not available yet'), findsNothing);
    expect(find.text('No preview for this file type yet'), findsNothing);
    expect(find.byKey(const ValueKey('media-error')), findsOneWidget);
    expect(find.text('This phone cannot play this file.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byKey(const ValueKey('media-error-details')), findsOneWidget);
    expect(service.stopCalls, 1);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(service.streamOpens, 2);
    expect(find.text('This phone cannot play this file.'), findsOneWidget);
    expect(service.stopCalls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an mp3 shows the audio card and survives 200 percent text',
      (tester) async {
    _useView(tester, textScale: 2.0);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_audioApp(service, player));
    await tester.pumpAndSettle();

    expect(find.text('song.mp3'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is OrbitIcon && widget.glyph == OrbitGlyph.musicNote,
      ),
      findsOneWidget,
    );
    expect(find.text('Encrypted audio'), findsNothing);
    expect(find.byKey(const ValueKey('media-seek')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-speed')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-tracks')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-background')), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('media-play')));
    await tester.pump();
    expect(player.state.playing, isFalse);
    expect(find.byTooltip('Play'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('media-background')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-background')));
    await tester.pump();
    await tester.pump();
    expect(player.startBackgroundCalls, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
    expect(service.stopCalls, 1);
  });

  testWidgets('video controls toggle, mute, seek, and pause in background',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();

    expect(find.byType(OrbitVideoSurface), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget);
    expect(find.byTooltip('Mute'), findsOneWidget);
    final aspect = tester.widget<AspectRatio>(find.byType(AspectRatio));
    expect(aspect.aspectRatio, closeTo(1920 / 1080, 0.001));

    await tester.tap(find.byTooltip('Mute'));
    await tester.pump();
    expect(player.volume, 0);
    expect(find.byTooltip('Unmute'), findsOneWidget);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    expect(player.state.playing, isFalse);
    expect(find.byTooltip('Play'), findsOneWidget);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(player.state.playing, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    await tester.pump();
    expect(player.state.playing, isFalse);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(player.state.playing, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    await tester.pump();
    expect(player.state.playing, isFalse);

    await tester.tapAt(const Offset(100, 400));
    await tester.pump();
    expect(find.byTooltip('Play'), findsNothing);
    await tester.tapAt(const Offset(300, 400));
    await tester.pump();
    expect(find.byTooltip('Play'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
    expect(service.stopCalls, 1);
  });

  testWidgets('autoplay off opens paused and play starts the video',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player, autoPlay: false));
    await tester.pumpAndSettle();

    expect(player.playCalls, 0);
    expect(player.state.playing, isFalse);
    expect(find.byTooltip('Play'), findsOneWidget);
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(player.playCalls, 1);
    expect(player.state.playing, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('loop restarts a completed video from the beginning',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player, loopVideo: true));
    await tester.pumpAndSettle();

    player.emit(
      _copyState(
        player.state,
        playing: false,
        ended: true,
        position: const Duration(seconds: 90),
      ),
    );
    await tester.pumpAndSettle();
    expect(player.seekCalls, contains(Duration.zero));
    expect(player.state.playing, isTrue);
    expect(player.state.ended, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('a name without an ending can still be played as video',
      (tester) async {
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: MediaView(
            nodeId: 'node-1',
            name: 'Harbour News',
            video: true,
            media3PlayerFactory: () => player,
          ),
        ),
        service,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(OrbitVideoSurface), findsOneWidget);
    expect(find.byKey(const ValueKey('media-error')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('mkv, mov, webm, and transport streams use the video player',
      (tester) async {
    _useView(tester);
    for (final name in const [
      'clip.mkv',
      'clip.mov',
      'clip.webm',
      'clip.ts',
      'clip.3gp',
      'clip.flv',
    ]) {
      final service = _service();
      final player = _FakeMedia3Player();
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: MediaView(
              nodeId: 'node-1',
              name: name,
              media3PlayerFactory: () => player,
            ),
          ),
          service,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(OrbitVideoSurface), findsOneWidget, reason: name);
      expect(find.byKey(const ValueKey('media-error')), findsNothing,
          reason: name);
      expect(find.byType(Slider), findsOneWidget, reason: name);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(player.disposed, isTrue, reason: name);
      expect(service.stopCalls, 1, reason: name);
    }
  });

  testWidgets(
      'video controls auto-hide while playing and stay for pause or buffering',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pause'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.byTooltip('Pause'), findsNothing);

    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    expect(find.byTooltip('Pause'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.byTooltip('Pause'), findsNothing);

    player.emit(_copyState(player.state, playing: false));
    await tester.pump();
    expect(find.byTooltip('Play'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.byTooltip('Play'), findsOneWidget);

    player.emit(
      _copyState(player.state, playing: true, isBuffering: true),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('media-buffering')), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.byTooltip('Pause'), findsOneWidget);

    player.emit(_copyState(player.state, isBuffering: false));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.byTooltip('Pause'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets('video speed menu and fit modes cycle with visible labels',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();

    expect(player.state.speed, 1.0);
    expect(find.text('1x'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('media-speed')));
    await tester.pumpAndSettle();
    for (final label in const [
      '0.5x',
      '0.75x',
      '1x',
      '1.25x',
      '1.5x',
      '2x',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    await tester.tap(find.text('1.5x').last);
    await tester.pumpAndSettle();
    expect(player.state.speed, 1.5);
    expect(find.text('1.5x'), findsOneWidget);

    final initial = tester.widget<AspectRatio>(find.byType(AspectRatio));
    expect(initial.aspectRatio, closeTo(1920 / 1080, 0.001));

    await _tapMoreAction(tester, 'media-fit');
    expect(find.text('Fit: Cover'), findsOneWidget);
    expect(
      tester
          .widget<FittedBox>(
            find.descendant(
              of: find.byKey(const ValueKey('media-surface-fit')),
              matching: find.byType(FittedBox),
            ),
          )
          .fit,
      BoxFit.cover,
    );

    await _tapMoreAction(tester, 'media-fit');
    expect(
      tester
          .widget<FittedBox>(
            find.descendant(
              of: find.byKey(const ValueKey('media-surface-fit')),
              matching: find.byType(FittedBox),
            ),
          )
          .fit,
      BoxFit.fill,
    );

    await _tapMoreAction(tester, 'media-fit');
    expect(
      tester.widget<AspectRatio>(find.byType(AspectRatio)).aspectRatio,
      closeTo(16 / 9, 0.001),
    );

    await _tapMoreAction(tester, 'media-fit');
    expect(
      tester.widget<AspectRatio>(find.byType(AspectRatio)).aspectRatio,
      closeTo(4 / 3, 0.001),
    );

    await _tapMoreAction(tester, 'media-fit');
    expect(
      tester.widget<AspectRatio>(find.byType(AspectRatio)).aspectRatio,
      closeTo(1920 / 1080, 0.001),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets('video lock disables gestures and fullscreen toggles chrome mode',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();

    await _tapMoreAction(tester, 'media-fullscreen');
    await _openMore(tester);
    expect(find.byTooltip('Exit fullscreen'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Exit fullscreen'));
    await tester.pump();
    await tester.tap(find.byTooltip('Exit fullscreen'));
    await tester.pumpAndSettle();
    await _openMore(tester);
    expect(find.byTooltip('Fullscreen'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('media-lock')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-lock')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('media-unlock')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-lock')), findsNothing);
    expect(find.byType(Slider), findsNothing);

    await tester.tapAt(const Offset(50, 300));
    await tester.pump();
    await tester.tapAt(const Offset(50, 300));
    await tester.pump();
    expect(find.byKey(const ValueKey('media-unlock')), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
    expect(player.state.position, Duration.zero);
    expect(player.seekCalls, isEmpty);

    await tester.tap(find.byKey(const ValueKey('media-unlock')));
    await tester.pump();
    expect(find.byKey(const ValueKey('media-unlock')), findsNothing);
    expect(find.byType(Slider), findsOneWidget);
    await _openMore(tester);
    expect(find.byKey(const ValueKey('media-lock')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets(
      'video double tap seeks, horizontal drag scrubs, long press holds 2x, and right drag changes volume',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();
    await player.seekTo(const Duration(seconds: 30));
    await tester.pump();

    await tester.tapAt(const Offset(60, 300));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tapAt(const Offset(60, 300));
    await tester.pump();
    expect(player.state.position, const Duration(seconds: 20));
    expect(find.text('-10s'), findsOneWidget);

    await tester.tapAt(const Offset(340, 300));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tapAt(const Offset(340, 300));
    await tester.pump();
    expect(player.state.position, const Duration(seconds: 30));
    expect(find.text('+10s'), findsOneWidget);

    await tester.tapAt(const Offset(200, 300));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    expect(player.state.playing, isFalse);
    expect(player.state.position, const Duration(seconds: 30));
    expect(find.byTooltip('Play'), findsOneWidget);

    await tester.tapAt(const Offset(200, 300));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    expect(player.state.playing, isTrue);
    expect(player.state.position, const Duration(seconds: 30));
    expect(find.byTooltip('Pause'), findsOneWidget);

    await player.seekTo(Duration.zero);
    await tester.pump();

    final scrub = await tester.startGesture(const Offset(100, 300));
    await scrub.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(find.byKey(const ValueKey('media-scrub-preview')), findsOneWidget);
    await scrub.moveBy(const Offset(100, 0));
    await tester.pump();
    await tester.pump();
    // The picture for where the drag is heading shows above the time.
    expect(player.previews, isNotEmpty);
    expect(find.byKey(const ValueKey('media-scrub-frame')), findsOneWidget);
    await scrub.up();
    await tester.pump();
    expect(player.state.position.inSeconds, inInclusiveRange(15, 30));
    expect(find.byKey(const ValueKey('media-scrub-preview')), findsNothing);

    final hold = await tester.startGesture(const Offset(200, 250));
    await tester.pump(const Duration(milliseconds: 600));
    expect(player.state.speed, 2.0);
    expect(find.text('2x'), findsOneWidget);
    await hold.up();
    await tester.pump();
    expect(player.state.speed, 1.0);

    final volume = await tester.startGesture(const Offset(350, 500));
    await volume.moveBy(const Offset(0, 80));
    await tester.pump();
    await volume.moveBy(const Offset(0, 80));
    await tester.pump();
    await volume.up();
    await tester.pump();
    expect(player.volume, lessThan(1.0));
    expect(player.volume, greaterThan(0.5));
    expect(find.textContaining('Volume'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets(
      'video resumes saved position, saves throttled and on pause/dispose, clears on completion, and replays',
      (tester) async {
    _useView(tester);
    final service = _service();
    final store = PlaybackPositionStore(service.database);
    await store.save('node-1', 12000, updatedAt: 1);
    final player = _FakeMedia3Player();
    await tester.pumpWidget(
      _videoApp(service, player, playbackStore: store),
    );
    await tester.pumpAndSettle();
    expect(player.state.position, const Duration(seconds: 12));

    await player.seekTo(const Duration(seconds: 18));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect((await store.positionFor('node-1'))?.positionMs, 18000);

    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    await player.seekTo(const Duration(seconds: 24));
    await tester.pump();
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    expect((await store.positionFor('node-1'))?.positionMs, 24000);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    await player.seekTo(const Duration(seconds: 30));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
    expect((await store.positionFor('node-1'))?.positionMs, 30000);

    final second = _FakeMedia3Player();
    await tester.pumpWidget(
      _videoApp(service, second, nodeId: 'node-2', playbackStore: store),
    );
    await tester.pumpAndSettle();
    await store.save('node-2', 40000, updatedAt: 1);
    second.emit(
      _copyState(
        second.state,
        position: second.state.duration,
        ended: true,
        playing: false,
      ),
    );
    await tester.pump();
    expect(find.byTooltip('Replay'), findsOneWidget);
    expect(await store.positionFor('node-2'), isNull);

    await tester.tap(find.byTooltip('Replay'));
    await tester.pump();
    expect(second.state.position, Duration.zero);
    expect(second.state.playing, isTrue);
    expect(find.byTooltip('Pause'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(second.disposed, isTrue);
  });

  testWidgets('audio card restores position and exposes speed, seek, and skip',
      (tester) async {
    _useView(tester);
    final service = _service();
    final store = PlaybackPositionStore(service.database);
    await store.save('node-1', 15000, updatedAt: 1);
    final player = _FakeMedia3Player();
    await tester.pumpWidget(
      _audioApp(service, player, playbackStore: store),
    );
    await tester.pumpAndSettle();

    expect(find.text('Encrypted audio'), findsNothing);
    expect(player.state.position, const Duration(seconds: 15));
    expect(find.byKey(const ValueKey('media-speed')), findsOneWidget);
    expect(find.text('1x'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('media-speed')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1.25x').last);
    await tester.pumpAndSettle();
    expect(player.state.speed, 1.25);
    expect(find.text('1.25x'), findsOneWidget);

    await player.seekTo(const Duration(seconds: 20));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-play')));
    await tester.pump();
    expect(player.state.playing, isFalse);
    expect((await store.positionFor('node-1'))?.positionMs, 20000);

    await tester.tap(find.byTooltip('Forward 10 seconds'));
    await tester.pump();
    expect(player.state.position, const Duration(seconds: 30));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
    expect(service.stopCalls, 1);
  });

  testWidgets('media error details sanitize local URLs, tokens, and paths',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player(
      failOpenMessage:
          'decoder failed http://127.0.0.1:4567/v/token/abcdef1234567890abcdef '
          'token=supersecret at /home/alice/vault/clip.mp4',
    );
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: MediaView(
            nodeId: 'node-1',
            name: 'clip.mp4',
            media3PlayerFactory: () => player,
          ),
        ),
        service,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('This phone cannot play this file.'), findsOneWidget);
    expect(find.byKey(const ValueKey('media-error-details')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('media-error-details')));
    await tester.pumpAndSettle();

    expect(find.text('Playback details'), findsOneWidget);
    final detail = tester
        .widget<SelectableText>(
          find.byKey(const ValueKey('media-error-detail-text')),
        )
        .data!;
    expect(detail, contains('decoder failed'));
    expect(detail, contains('[redacted'));
    expect(detail, isNot(contains('127.0.0.1')));
    expect(detail, isNot(contains('supersecret')));
    expect(detail, isNot(contains('/home/alice')));
    expect(detail, isNot(contains('abcdef1234567890')));

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Playback details'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('player settings change speed, sound and the sleep timer',
      (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();
    await _openMore(tester);
    expect(find.text('Player settings'), findsOneWidget);
    for (final title in const [
      'Playback',
      'Sound and captions',
      'Display',
      'Controls',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }

    await tester.tap(find.byKey(const ValueKey('media-set-silence')));
    await tester.pump();
    expect(player.skipSilence, isTrue);
    await tester.tap(find.byKey(const ValueKey('media-set-boost')));
    await tester.pump();
    expect(player.boost, 3);
    expect(find.text('+3 dB'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('media-set-sleep')));
    await tester.pump();
    expect(find.text('15 min'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('media-set-loop')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('media-set-eq')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('media-eq-1')));
    await tester.pump();
    expect(player.equalizer, 1);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(find.text('Rock'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('media-set-speed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('media-speed-preset-1.75')));
    await tester.pumpAndSettle();
    expect(player.speedCalls.last, 1.75);
    await tester.tap(find.byKey(const ValueKey('media-speed-more')));
    await tester.pumpAndSettle();
    expect(player.speedCalls.last, closeTo(1.8, 0.001));
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('media-set-stable')));
    await tester.pump();
    expect(player.stable, isTrue);
    await tester.tap(find.byKey(const ValueKey('media-set-stable')));
    await tester.pump();
    expect(player.stable, isFalse);
    await tester.tap(find.byKey(const ValueKey('media-set-ambient')));
    await tester.tap(find.byKey(const ValueKey('media-set-stats')));
    await tester.pump();
    expect(find.byKey(const ValueKey('media-ambient')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-stats')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('media-set-ambient')));
    await tester.tap(find.byKey(const ValueKey('media-set-stats')));
    await tester.pump();
    expect(find.byKey(const ValueKey('media-ambient')), findsNothing);
    expect(find.byKey(const ValueKey('media-stats')), findsNothing);

    // Put back what stays for the next video.
    await tester.tap(find.byKey(const ValueKey('media-set-loop')));
    await tester.tap(find.byKey(const ValueKey('media-set-silence')));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('media-set-boost')));
    }
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(const ValueKey('media-set-sleep')));
    }
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-set-eq')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('media-eq-off')));
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(player.boost, 0);
    expect(player.skipSilence, isFalse);
    expect(player.equalizer, -1);
    await tester.tap(find.byKey(const ValueKey('media-set-frame')));
    await tester.pumpAndSettle();
    expect(player.frames, 1);
    expect(find.text('Saved to Pictures'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('docked on a page, the video carries its own buttons',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = _service();
    final player = _FakeMedia3Player();
    var back = 0;
    var next = 0;
    var full = 0;
    await tester.pumpWidget(
      _app(
        Scaffold(
          backgroundColor: Colors.black,
          body: Column(
            children: [
              SizedBox(
                height: 225,
                child: MediaView(
                  nodeId: 'node-1',
                  name: 'clip.mp4',
                  media3PlayerFactory: () => player,
                  docked: true,
                  onBack: () => back++,
                  onNext: () => next++,
                  onFullscreen: () => full++,
                ),
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
        service,
      ),
    );
    await tester.pumpAndSettle();
    final box = tester.getRect(find.byType(MediaView));
    expect(box.height, 225);
    for (final key in const [
      'media-back',
      'media-tracks',
      'media-sleep',
      'media-more',
      'media-previous',
      'media-play',
      'media-next',
      'media-time',
      'media-fullscreen-button',
      'media-seek',
    ]) {
      final rect = tester.getRect(find.byKey(ValueKey(key)));
      expect(rect.top, greaterThanOrEqualTo(box.top - 0.5), reason: key);
      expect(rect.left, greaterThanOrEqualTo(-0.5), reason: key);
      expect(rect.right, lessThanOrEqualTo(400.5), reason: key);
    }
    expect(find.byKey(const ValueKey('media-frame-on')), findsNothing);
    // No lock or mute on the small picture; the bar reaches both edges.
    expect(find.byKey(const ValueKey('media-lock-button')), findsNothing);
    expect(find.byKey(const ValueKey('media-mute')), findsNothing);
    final seek = tester.getRect(find.byKey(const ValueKey('media-seek')));
    expect(seek.left, 0);
    expect(seek.right, 400);
    // Top row above play, play above the time.
    final play = tester.getRect(find.byKey(const ValueKey('media-play')));
    expect(
      tester.getRect(find.byKey(const ValueKey('media-back'))).bottom,
      lessThanOrEqualTo(play.top),
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('media-time'))).top,
      greaterThanOrEqualTo(play.bottom - 1),
    );
    // Previous has nowhere to go, so it does nothing.
    await tester.tap(find.byKey(const ValueKey('media-previous')));
    await tester.tap(find.byKey(const ValueKey('media-next')));
    await tester.tap(find.byKey(const ValueKey('media-fullscreen-button')));
    await tester.tap(find.byKey(const ValueKey('media-back')));
    expect([back, next, full], [1, 1, 1]);
    await tester.tap(find.byKey(const ValueKey('media-sleep')));
    await tester.pump();
    expect(find.text('Sleep timer: 15 min'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(const ValueKey('media-sleep')));
      await tester.pump();
    }
    expect(find.text('Sleep timer: Off'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    // Settings open under the picture and leave it clear.
    await _openMore(tester);
    final sheet =
        tester.getRect(find.byKey(const ValueKey('media-more-sheet')));
    expect(sheet.top, greaterThanOrEqualTo(box.bottom));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('frame buttons pause and move a frame; a strip shows on seek',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    PlayerOptions.current = const PlayerOptions(frameStep: true, scrubStyle: 2);
    addTearDown(() => PlayerOptions.current = const PlayerOptions());
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Column(
            children: [
              SizedBox(
                height: 225,
                child: MediaView(
                  nodeId: 'node-1',
                  name: 'clip.mp4',
                  media3PlayerFactory: () => player,
                  docked: true,
                  onBack: () {},
                ),
              ),
            ],
          ),
        ),
        service,
      ),
    );
    await tester.pumpAndSettle();
    await player.seekTo(const Duration(seconds: 10));
    await tester.pump();
    final box = tester.getRect(find.byType(MediaView));
    for (final key in const ['media-frame-back', 'media-frame-on']) {
      final rect = tester.getRect(find.byKey(ValueKey(key)));
      expect(rect.left, greaterThanOrEqualTo(0), reason: key);
      expect(rect.right, lessThanOrEqualTo(box.right), reason: key);
    }
    await tester.tap(find.byKey(const ValueKey('media-frame-on')));
    await tester.pump();
    expect(player.state.playing, isFalse);
    expect(player.seekCalls.last, const Duration(milliseconds: 10042));
    await tester.tap(find.byKey(const ValueKey('media-frame-back')));
    await tester.pump();
    expect(player.seekCalls.last, const Duration(milliseconds: 10000));

    final scrub = await tester.startGesture(const Offset(150, 62));
    await scrub.moveBy(const Offset(60, 0));
    await tester.pump();
    await scrub.moveBy(const Offset(60, 0));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('media-scrub-strip')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await scrub.up();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('picture sizes get their usual names', () {
    expect(MediaViewQuality.label(const Size(3840, 1600)), '4K');
    expect(MediaViewQuality.label(const Size(1920, 800)), 'FHD');
    expect(MediaViewQuality.label(const Size(1080, 1920)), 'FHD');
    expect(MediaViewQuality.label(const Size(1280, 720)), 'HD');
    expect(MediaViewQuality.label(const Size(640, 360)), 'SD');
    expect(MediaViewQuality.label(Size.zero), isNull);
  });

  testWidgets('video controls survive 200 percent text', (tester) async {
    _useView(tester, textScale: 2.0);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();

    expect(find.byType(OrbitVideoSurface), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.byKey(const ValueKey('media-play')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-mute')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-speed')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-tracks')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-more')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('media-controls-cluster')), findsOneWidget);
    await _openMore(tester);
    expect(find.byKey(const ValueKey('media-fit')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-background')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-pip')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-lock')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-fullscreen')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-orientation')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _closeMore(tester);

    player.emit(
      _copyState(
        player.state,
        cues: const ['A long subtitle at two hundred percent text scaling'],
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('media-cue')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets('tracks sheet selects audio and subtitle tracks and shows cues',
      (tester) async {
    _useView(tester);
    final service = _service();
    final audio = [
      _track(
        index: 0,
        groupIndex: 2,
        trackIndex: 0,
        label: 'English',
        language: 'en',
        selected: true,
      ),
      _track(
        index: 1,
        groupIndex: 2,
        trackIndex: 1,
        label: 'Spanish',
        language: 'es',
      ),
    ];
    final subtitles = [
      _track(
        index: 0,
        groupIndex: 5,
        trackIndex: 0,
        label: 'English CC',
        language: 'en',
      ),
    ];
    final player = _FakeMedia3Player(
      initial: _initialPlayerState(
        tracks: MediaTracks(
          audioTracks: audio,
          subtitleTracks: subtitles,
          selectedAudio: const MediaTrackSelection(
            groupIndex: 2,
            trackIndex: 0,
          ),
        ),
      ),
    );
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('media-tracks')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('media-audio-track-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-audio-track-1')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('media-subtitle-track-0')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('media-subtitle-off')), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Spanish'), findsOneWidget);
    expect(find.text('English CC'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('media-audio-track-1')));
    await tester.pump();
    expect(player.audioTrackSelections, hasLength(1));
    expect(player.audioTrackSelections.single.trackIndex, 1);
    expect(
      player.state.selectedAudio,
      const MediaTrackSelection(groupIndex: 2, trackIndex: 1),
    );

    await tester.tap(find.byKey(const ValueKey('media-subtitle-track-0')));
    await tester.pump();
    expect(player.subtitleSelections, hasLength(1));
    expect(player.subtitleSelections.single?.label, 'English CC');
    expect(
      player.state.selectedText,
      const MediaTrackSelection(groupIndex: 5, trackIndex: 0),
    );

    // Subtitles later by a quarter second, twice as big, and higher up.
    Future<void> press(String key, {int times = 1}) async {
      final button = find.byKey(ValueKey(key));
      await tester.ensureVisible(button);
      for (var i = 0; i < times; i++) {
        await tester.tap(button);
        await tester.pump();
      }
    }

    await press('media-subtitle-delay-more');
    expect(player.subtitleDelays, [const Duration(milliseconds: 250)]);
    expect(find.text('0.25s'), findsOneWidget);
    await press('media-subtitle-size-more', times: 10);
    expect(find.text('200%'), findsOneWidget);
    await press('media-subtitle-raise-more', times: 2);
    expect(find.text('10%'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('media-tracks-done')));
    await tester.pumpAndSettle();

    player.emit(
      _copyState(player.state, cues: const ['Hello captions']),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('media-cue')), findsOneWidget);
    expect(find.text('Hello captions'), findsOneWidget);
    final cue = tester.widget<Text>(find.text('Hello captions'));
    final plain = Theme.of(tester.element(find.text('Hello captions')))
        .textTheme
        .bodyMedium!
        .fontSize!;
    expect(cue.style!.fontSize, plain * 2);

    await tester.tap(find.byKey(const ValueKey('media-tracks')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('media-subtitle-off')));
    await tester.pump();
    expect(player.subtitleSelections, hasLength(2));
    expect(player.subtitleSelections.last, isNull);
    expect(player.state.selectedText, isNull);
    await tester.tap(find.byKey(const ValueKey('media-tracks-done')));
    await tester.pumpAndSettle();

    player.emit(_copyState(player.state, cues: const []));
    await tester.pump();
    expect(find.byKey(const ValueKey('media-cue')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets('PiP enters, hides all chrome, and skips lifecycle pause',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();

    await _openMore(tester);
    expect(find.byKey(const ValueKey('media-pip')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('media-pip')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-pip')));
    await tester.pumpAndSettle();
    expect(player.enterPipCalls, 1);
    expect(player.state.pip, isTrue);
    expect(find.byType(OrbitVideoSurface), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
    expect(find.byKey(const ValueKey('media-lock')), findsNothing);
    expect(find.byKey(const ValueKey('media-tracks')), findsNothing);
    expect(find.byKey(const ValueKey('media-pip')), findsNothing);

    player.emit(
      _copyState(player.state, cues: const ['Hidden in PiP']),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('media-cue')), findsNothing);

    final pausesBefore = player.pauseCalls;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    await tester.pump();
    expect(player.pauseCalls, pausesBefore);
    expect(player.state.playing, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets('PiP button hides when enterPip fails', (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player(pipSupported: false);
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();

    await _openMore(tester);
    expect(find.byKey(const ValueKey('media-pip')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('media-pip')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-pip')));
    await tester.pumpAndSettle();
    expect(player.enterPipCalls, 1);
    await _openMore(tester);
    expect(find.byKey(const ValueKey('media-pip')), findsNothing);
    expect(find.byKey(const ValueKey('media-lock')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets('video chrome visibility follows controls for the viewer',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    final events = <bool>[];
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: MediaView(
            nodeId: 'node-1',
            name: 'clip.mp4',
            media3PlayerFactory: () => player,
            onControlsVisibilityChanged: events.add,
          ),
        ),
        service,
      ),
    );
    await tester.pumpAndSettle();
    expect(events, isEmpty);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(events, [false]);

    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    expect(events, [false, true]);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('background playback action starts and stops background',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();

    await _openMore(tester);
    expect(find.byKey(const ValueKey('media-background')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('media-background')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-background')));
    await tester.pumpAndSettle();
    expect(player.startBackgroundCalls, 1);
    expect(player.stopBackgroundCalls, 0);
    expect(player.state.playing, isFalse);
    await _openMore(tester);
    expect(find.byTooltip('Stop background playback'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('media-background')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-background')));
    await tester.pumpAndSettle();
    expect(player.stopBackgroundCalls, 1);
    expect(player.state.playing, isTrue);
    await _openMore(tester);
    expect(find.byTooltip('Play in background'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets(
      'vertical drag brightness and volume update HUDs without revealing hidden controls',
      (tester) async {
    _useView(tester);
    final service = _service();
    final brightness = _FakeBrightnessService(value: 0.5);
    final player = _FakeMedia3Player();
    await tester.pumpWidget(
      _videoApp(service, player, brightnessService: brightness),
    );
    await tester.pumpAndSettle();
    expect(brightness.reads, 1);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.byType(Slider), findsNothing);

    final bright = await tester.startGesture(const Offset(60, 500));
    await bright.moveBy(const Offset(0, -40));
    await tester.pump();
    await bright.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(find.byKey(const ValueKey('media-gesture-hud')), findsOneWidget);
    expect(find.textContaining('Brightness'), findsOneWidget);
    expect(brightness.writes.last, isNotNull);
    expect(brightness.writes.last!, greaterThan(0.5));
    expect(find.byType(Slider), findsNothing);
    await bright.up();
    await tester.pump();
    expect(find.byType(Slider), findsNothing);

    final dim = await tester.startGesture(const Offset(60, 100));
    await dim.moveBy(const Offset(0, 30));
    await tester.pump();
    await dim.moveBy(const Offset(0, 600));
    await tester.pump();
    expect(find.text('Brightness 0%'), findsOneWidget);
    expect(brightness.writes.last, 0.01);
    await dim.up();
    await tester.pump();

    final volume = await tester.startGesture(const Offset(350, 500));
    await volume.moveBy(const Offset(0, 40));
    await tester.pump();
    await volume.moveBy(const Offset(0, 40));
    await tester.pump();
    expect(find.textContaining('Volume'), findsOneWidget);
    expect(player.volume, lessThan(1.0));
    expect(player.volume, greaterThan(0.5));
    expect(find.byType(Slider), findsNothing);
    await volume.up();
    await tester.pump();
    expect(find.byType(Slider), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(brightness.writes.last, isNull);
    expect(player.disposed, isTrue);
  });

  testWidgets(
      'double tap seeks keep hidden controls hidden while center toggles playback',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();
    await player.seekTo(const Duration(seconds: 30));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.byType(Slider), findsNothing);
    expect(find.byTooltip('Pause'), findsNothing);

    await tester.tapAt(const Offset(60, 300));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tapAt(const Offset(85, 320));
    await tester.pump();
    expect(player.state.position, const Duration(seconds: 20));
    expect(find.text('-10s'), findsOneWidget);
    expect(find.byKey(const ValueKey('media-gesture-hud')), findsOneWidget);
    expect(find.byType(Slider), findsNothing);

    await tester.tapAt(const Offset(340, 300));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tapAt(const Offset(325, 315));
    await tester.pump();
    expect(player.state.position, const Duration(seconds: 30));
    expect(find.text('+10s'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);

    await tester.tapAt(const Offset(200, 300));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tapAt(const Offset(205, 310));
    await tester.pump();
    expect(player.state.playing, isFalse);
    expect(player.state.position, const Duration(seconds: 30));
    expect(find.byKey(const ValueKey('media-gesture-hud')), findsOneWidget);

    await tester.tapAt(const Offset(200, 300));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tapAt(const Offset(198, 305));
    await tester.pump();
    expect(player.state.playing, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets('orientation menu applies each mode and restores auto on dispose',
      (tester) async {
    _useView(tester);
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();

    List<Object?>? lastOrientations() {
      final matching = calls.where(
        (call) => call.method == 'SystemChrome.setPreferredOrientations',
      );
      if (matching.isEmpty) return null;
      return matching.last.arguments as List<Object?>;
    }

    expect(find.byKey(const ValueKey('media-orientation')), findsNothing);
    expect(find.byKey(const ValueKey('media-more')), findsOneWidget);
    expect(lastOrientations(), isNull);

    Future<void> choose(String modeName) async {
      await _openMore(tester);
      await tester
          .ensureVisible(find.byKey(const ValueKey('media-orientation')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('media-orientation')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('media-orientation-$modeName')));
      await tester.pumpAndSettle();
    }

    Future<void> expectOrientationGlyph(OrbitGlyph glyph) async {
      await _openMore(tester);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('media-orientation')),
          matching: find.byWidgetPredicate(
            (widget) => widget is OrbitIcon && widget.glyph == glyph,
          ),
        ),
        findsOneWidget,
      );
      await _closeMore(tester);
    }

    await choose('portrait');
    expect(lastOrientations(), ['DeviceOrientation.portraitUp']);
    expect(find.text('Orientation: Portrait'), findsOneWidget);
    await expectOrientationGlyph(OrbitGlyph.portrait);

    await choose('landscape');
    expect(lastOrientations(), [
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
    await expectOrientationGlyph(OrbitGlyph.landscape);

    await choose('auto');
    expect(lastOrientations(), isEmpty);
    await expectOrientationGlyph(OrbitGlyph.rotate);

    await choose('portrait');
    expect(lastOrientations(), ['DeviceOrientation.portraitUp']);

    await _tapMoreAction(tester, 'media-fullscreen');
    final uiModes = calls
        .where((call) => call.method == 'SystemChrome.setEnabledSystemUIMode')
        .toList();
    expect(uiModes, isNotEmpty);
    expect(uiModes.last.arguments, 'SystemUiMode.immersiveSticky');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(lastOrientations(), isEmpty);
    expect(player.disposed, isTrue);
  });

  testWidgets(
      'landscape video controls stay compact with every control present',
      (tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    const primaryKeys = [
      'media-play',
      'media-mute',
      'media-speed',
      'media-tracks',
      'media-more',
    ];
    for (final key in primaryKeys) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    expect(find.byType(Slider), findsOneWidget);
    final controls = find.byKey(const ValueKey('media-controls'));
    expect(controls, findsOneWidget);
    final height = tester.getSize(controls).height;
    expect(height, lessThan(180));
    expect(height, lessThan(200));
    await _openMore(tester);
    for (final key in const [
      'media-fit',
      'media-background',
      'media-pip',
      'media-lock',
      'media-fullscreen',
      'media-orientation',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    expect(tester.takeException(), isNull);
    await _closeMore(tester);

    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pump();
    expect(tester.takeException(), isNull);
    for (final key in primaryKeys) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    await _openMore(tester);
    for (final key in const [
      'media-fit',
      'media-background',
      'media-pip',
      'media-lock',
      'media-fullscreen',
      'media-orientation',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets(
      'system back exits fullscreen and unlocks controls before closing',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    body: MediaView(
                      nodeId: 'node-1',
                      name: 'clip.mp4',
                      media3PlayerFactory: () => player,
                      brightnessService: _FakeBrightnessService(),
                    ),
                  ),
                ),
              ),
              child: const Text('open video'),
            ),
          ),
        ),
        service,
      ),
    );
    await tester.tap(find.text('open video'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('media-play')), findsOneWidget);

    await _tapMoreAction(tester, 'media-fullscreen');
    await _openMore(tester);
    expect(find.byTooltip('Exit fullscreen'), findsOneWidget);
    await _closeMore(tester);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const ValueKey('media-play')), findsOneWidget);
    await _openMore(tester);
    expect(find.byTooltip('Fullscreen'), findsOneWidget);
    await _closeMore(tester);

    await _openMore(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('media-lock')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-lock')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('media-unlock')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const ValueKey('media-play')), findsOneWidget);
    expect(find.byKey(const ValueKey('media-unlock')), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('open video'), findsOneWidget);
    expect(player.disposed, isTrue);
  });

  testWidgets('video overlay uses one compact primary cluster and a More sheet',
      (tester) async {
    _useView(tester);
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(_videoApp(service, player));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Back 10 seconds'), findsNothing);
    expect(find.byTooltip('Forward 10 seconds'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is OrbitIcon &&
            (widget.glyph == OrbitGlyph.replay10 ||
                widget.glyph == OrbitGlyph.forward10),
      ),
      findsNothing,
    );
    expect(find.byType(Slider), findsOneWidget);

    final cluster =
        tester.getRect(find.byKey(const ValueKey('media-controls-cluster')));
    expect(cluster.height, lessThanOrEqualTo(64));
    const primaryKeys = [
      'media-mute',
      'media-speed',
      'media-tracks',
      'media-more',
    ];
    for (final key in primaryKeys) {
      final finder = find.byKey(ValueKey(key));
      expect(finder, findsOneWidget, reason: key);
      expect(cluster.contains(tester.getCenter(finder)), isTrue, reason: key);
      final size = tester.getSize(finder);
      expect(size.height, greaterThanOrEqualTo(48), reason: key);
    }
    expect(find.byKey(const ValueKey('media-time')), findsOneWidget);
    // Play sits alone in the middle of the picture, on its own round disc.
    final play = tester.getRect(find.byKey(const ValueKey('media-play')));
    expect(play.width, greaterThanOrEqualTo(62));
    final view = tester.getRect(find.byType(MediaView));
    expect((play.center.dx - view.center.dx).abs(), lessThan(2));
    expect((play.center.dy - view.center.dy).abs(), lessThan(2));
    // The pills sit just above the seek bar.
    final seekTop =
        tester.getRect(find.byKey(const ValueKey('media-seek'))).top;
    expect(cluster.bottom, lessThanOrEqualTo(seekTop + 1));

    const secondaryKeys = [
      'media-fit',
      'media-orientation',
      'media-background',
      'media-pip',
      'media-lock',
      'media-fullscreen',
    ];
    for (final key in secondaryKeys) {
      expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
    }

    await _openMore(tester);
    expect(find.byKey(const ValueKey('media-more-sheet')), findsOneWidget);
    const movedLabels = {
      'media-fit': 'Video fit: Contain',
      'media-orientation': 'Screen orientation',
      'media-background': 'Play in background',
      'media-pip': 'Picture in picture',
      'media-lock': 'Lock controls',
      'media-fullscreen': 'Fullscreen',
    };
    final sheet = find.byKey(const ValueKey('media-more-sheet'));
    for (final entry in movedLabels.entries) {
      final finder = find.byKey(ValueKey(entry.key));
      expect(finder, findsOneWidget, reason: entry.key);
      expect(
        tester.getSize(finder).height,
        greaterThanOrEqualTo(48),
        reason: entry.key,
      );
      expect(
        find.descendant(of: sheet, matching: find.text(entry.value)),
        findsOneWidget,
        reason: entry.key,
      );
      expect(find.byTooltip(entry.value), findsOneWidget, reason: entry.key);
    }

    await tester.ensureVisible(find.byKey(const ValueKey('media-fit')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-fit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('media-more-sheet')), findsNothing);
    expect(find.text('Fit: Cover'), findsOneWidget);

    await _openMore(tester);
    await _closeMore(tester);
    expect(find.byKey(const ValueKey('media-more-sheet')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets(
      'vertical halves drive brightness and volume, horizontal only scrubs',
      (tester) async {
    _useView(tester);
    final service = _service();
    final brightness = _FakeBrightnessService(value: 0.5);
    final player = _FakeMedia3Player();
    await tester.pumpWidget(
      _videoApp(service, player, brightnessService: brightness),
    );
    await tester.pumpAndSettle();

    final bright = await tester.startGesture(const Offset(160, 250));
    await bright.moveBy(const Offset(0, -40));
    await tester.pump();
    await bright.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(brightness.writes.last, greaterThan(0.5));
    expect(find.textContaining('Brightness'), findsOneWidget);
    expect(player.volumeCalls, isEmpty);
    await bright.up();
    await tester.pump();

    final writesBeforeVolume = brightness.writes.length;
    final volume = await tester.startGesture(const Offset(240, 250));
    await volume.moveBy(const Offset(0, 40));
    await tester.pump();
    await volume.moveBy(const Offset(0, 40));
    await tester.pump();
    expect(player.volume, lessThan(1.0));
    expect(player.volume, greaterThan(0.5));
    expect(find.textContaining('Volume'), findsOneWidget);
    expect(brightness.writes, hasLength(writesBeforeVolume));
    await volume.up();
    await tester.pump();

    final volumeCallsBefore = player.volumeCalls.length;
    final writesBeforeScrub = brightness.writes.length;
    final scrub = await tester.startGesture(const Offset(300, 250));
    await scrub.moveBy(const Offset(40, 0));
    await tester.pump();
    await scrub.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(player.volumeCalls, hasLength(volumeCallsBefore));
    expect(brightness.writes, hasLength(writesBeforeScrub));
    await scrub.up();
    await tester.pump();

    final clampVolume = await tester.startGesture(const Offset(350, 250));
    await clampVolume.moveBy(const Offset(0, 40));
    await tester.pump();
    await clampVolume.moveBy(const Offset(0, 800));
    await tester.pump();
    expect(player.volume, 0);
    expect(find.text('Volume 0%'), findsOneWidget);
    await clampVolume.up();
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(player.disposed, isTrue);
  });

  testWidgets('subtitles found outside the file follow playback',
      (tester) async {
    final service = _service();
    final player = _FakeMedia3Player();
    await tester.pumpWidget(
      _videoApp(service, player, externalSubtitles: _FakeSubtitles()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('media-tracks')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('media-subtitle-find')));
    await tester.pumpAndSettle();
    expect(find.text('Film.720p'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('media-subtitle-found-0')));
    await tester.pumpAndSettle();
    // The file's own subtitles are switched off so both never show.
    expect(player.subtitleSelections.last, isNull);

    player.emit(
      _copyState(player.state, position: const Duration(seconds: 11)),
    );
    await tester.pump();
    expect(find.text('From outside'), findsOneWidget);

    player.emit(
      _copyState(player.state, position: const Duration(seconds: 30)),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('media-cue')), findsNothing);

    // Turning subtitles off drops the outside ones too.
    player.emit(
      _copyState(player.state, position: const Duration(seconds: 11)),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('media-tracks')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('media-subtitle-external')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('media-subtitle-off')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('media-cue')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('subtitles are found by themselves when a language is chosen',
      (tester) async {
    PlayerOptions.current = const PlayerOptions(subtitleLanguage: 'en');
    addTearDown(() => PlayerOptions.current = const PlayerOptions());
    final service = _service();
    final player = _FakeMedia3Player();
    final subtitles = _SpanishSubtitles();
    await tester.pumpWidget(
      _videoApp(service, player, externalSubtitles: subtitles),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(subtitles.lists, 1);
    expect(find.text('English subtitles added'), findsOneWidget);
    player.emit(
      _copyState(player.state, position: const Duration(seconds: 11)),
    );
    await tester.pump();
    expect(find.text('Film.en'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('no subtitles are looked up when none are wanted',
      (tester) async {
    final service = _service();
    final player = _FakeMedia3Player();
    final subtitles = _SpanishSubtitles();
    await tester.pumpWidget(
      _videoApp(service, player, externalSubtitles: subtitles),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    // No subtitle language is set and the sound's language is not known.
    expect(subtitles.lists, 0);
    expect(player.autoPip, isTrue);

    PlayerOptions.current = const PlayerOptions(autoSubtitles: false);
    addTearDown(() => PlayerOptions.current = const PlayerOptions());
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

class _SpanishSubtitles implements ExternalSubtitleProvider {
  int lists = 0;

  @override
  Future<List<ExternalSubtitle>> list() async {
    lists++;
    return [
      (
        language: 'Spanish',
        release: 'Film.es',
        url: Uri.parse('https://subs.example/es'),
      ),
      (
        language: 'English',
        release: 'Film.en',
        url: Uri.parse('https://subs.example/en'),
      ),
    ];
  }

  @override
  Future<String> load(ExternalSubtitle subtitle) async =>
      '1\n00:00:10,000 --> 00:00:12,000\n${subtitle.release}\n';
}

class _FakeSubtitles implements ExternalSubtitleProvider {
  @override
  Future<List<ExternalSubtitle>> list() async => [
        (
          language: 'English',
          release: 'Film.720p',
          url: Uri.parse('https://subs.example/1'),
        ),
      ];

  @override
  Future<String> load(ExternalSubtitle subtitle) async =>
      '1\n00:00:10,000 --> 00:00:12,000\nFrom outside\n';
}
