import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/clean_surfaces.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../vault/playback_store.dart';
import '../vault/vault_service.dart';
import 'external_subtitles.dart';
import 'media_tracks.dart';
import 'orbit_player.dart';
import 'player_options.dart';
import 'screen_brightness_service.dart';

/// Builds the platform player for a loopback URL. Tests can swap it out.
typedef Media3PlayerFactory = OrbitMedia3Player Function();

enum _MediaStage { loading, ready, error }

enum _VerticalGesture { none, brightness, volume }

enum _VideoOrientation { auto, portrait, landscape }

enum _GestureHudKind {
  seekBack,
  seekForward,
  volume,
  brightness,
  play,
  pause,
  speed,
  fit,
  info,
  sleep,
}

class _GestureHud {
  const _GestureHud({required this.kind, required this.label, this.level});

  final _GestureHudKind kind;
  final String label;
  final double? level;
}

extension on _VideoOrientation {
  String label(AppLocalizations l10n) => switch (this) {
        _VideoOrientation.auto => l10n.mediaOrientationAuto,
        _VideoOrientation.portrait => l10n.mediaOrientationPortrait,
        _VideoOrientation.landscape => l10n.mediaOrientationLandscape,
      };

  OrbitGlyph get icon => switch (this) {
        _VideoOrientation.auto => OrbitGlyph.rotate,
        _VideoOrientation.portrait => OrbitGlyph.portrait,
        _VideoOrientation.landscape => OrbitGlyph.landscape,
      };

  List<DeviceOrientation> get preferredOrientations => switch (this) {
        _VideoOrientation.auto => const <DeviceOrientation>[],
        _VideoOrientation.portrait => const [DeviceOrientation.portraitUp],
        _VideoOrientation.landscape => const [
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ],
      };
}

enum _VideoFit {
  contain('Contain'),
  cover('Cover'),
  fill('Fill'),
  ratio169('16:9'),
  ratio43('4:3');

  const _VideoFit(this.label);

  final String label;
}

String _videoFitLabel(_VideoFit fit, AppLocalizations l10n) => switch (fit) {
      _VideoFit.contain => l10n.mediaFitContain,
      _VideoFit.cover => l10n.mediaFitCover,
      _VideoFit.fill => l10n.mediaFitFill,
      _VideoFit.ratio169 => fit.label,
      _VideoFit.ratio43 => fit.label,
    };

const playbackSpeeds = <double>[0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

String formatPlaybackSpeed(double speed) {
  final text = speed == speed.roundToDouble()
      ? speed.toStringAsFixed(0)
      : speed.toString();
  return '${text}x';
}

/// Redacts loopback URLs, tokens, and local filesystem paths from error text.
String sanitizeMediaError(String raw) {
  var text = raw.trim();
  text = text.replaceAll(
    RegExp(
      r'https?://(?:127\.0\.0\.1|localhost|\[::1\])(?::\d+)?[^\s]*',
      caseSensitive: false,
    ),
    '[redacted local URL]',
  );
  text = text.replaceAll(
    RegExp(r'https?://[^\s]+', caseSensitive: false),
    '[redacted URL]',
  );
  text = text.replaceAll(
    RegExp(r'\b127\.0\.0\.1(?::\d+)?(?:/\S*)?'),
    '[redacted local URL]',
  );
  text = text.replaceAll(
    RegExp(r'file://[^\s]+', caseSensitive: false),
    '[redacted path]',
  );
  text = text.replaceAll(
    RegExp(
      r'(?:/Users/|/home/|/data/|/storage/|/var/|/tmp/|/private/|/mnt/|/sdcard/)[^\s,;:)\]]*',
    ),
    '[redacted path]',
  );
  text = text.replaceAll(
    RegExp(r'\b[A-Za-z]:\\[^\s,;:)\]]*'),
    '[redacted path]',
  );
  text = text.replaceAll(
    RegExp(r'token\s*[=:]\s*[^\s&,;)\]]+', caseSensitive: false),
    'token=[redacted]',
  );
  text = text.replaceAllMapped(
    RegExp(r'\b[A-Za-z0-9_-]{24,}\b'),
    (_) => '[redacted]',
  );
  return text.isEmpty ? 'No further details.' : text;
}

/// Lets the screen around a [MediaView] move playback.
class MediaViewController {
  Future<void> Function(Duration position)? _seek;

  Future<void> Function(bool playing)? _setPlaying;

  /// Whether the video is playing right now.
  final ValueNotifier<bool> playing = ValueNotifier(false);

  Future<void> seekTo(Duration position) async => _seek?.call(position);

  Future<void> setPlaying(bool playing) async => _setPlaying?.call(playing);
}

class MediaView extends ConsumerStatefulWidget {
  const MediaView({
    super.key,
    required this.nodeId,
    required this.name,
    this.media3PlayerFactory,
    this.playbackStore,
    this.brightnessService,
    this.onControlsVisibilityChanged,
    this.autoPlay = true,
    this.loopVideo = false,
    this.openStream,
    this.onProgress,
    this.controller,
    this.externalSubtitles,
    this.video,
    this.onFailed,
    this.onBack,
    this.title,
    this.subtitle,
    this.onPrevious,
    this.onNext,
    this.onFullscreen,
    this.docked = false,
  });

  /// Told when the media could not be opened or stopped with an error.
  final VoidCallback? onFailed;

  /// Leaves the player. Given, the video draws its own buttons along the top
  /// of the picture, with previous and next beside play.
  final VoidCallback? onBack;

  /// Shown beside the back button when the video fills the screen.
  final String? title;
  final String? subtitle;

  /// Moves to the video before or after this one; null dims the button.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// Asked for by the fullscreen button when the page handles it.
  final VoidCallback? onFullscreen;

  /// Whether the video sits in a small box at the top of a page.
  final bool docked;

  final String nodeId;
  final String name;

  /// Whether this is a video. Null works it out from the ending of [name];
  /// a live channel's name has none.
  final bool? video;

  /// Replaces the vault as the stream source, for media that lives elsewhere.
  /// [nodeId] then only keys the saved playback position.
  final Future<MediaStreamHandle> Function()? openStream;

  /// Told where playback is each time the player reports.
  final void Function(Duration position, Duration duration, bool completed)?
      onProgress;

  final MediaViewController? controller;

  /// Where subtitles can be found when the file's own are missing or wrong.
  final ExternalSubtitleProvider? externalSubtitles;

  /// Whether a video starts playing as soon as it is ready.
  final bool autoPlay;

  /// Whether a completed video restarts from the beginning.
  final bool loopVideo;

  /// Notifies the parent viewer when video controls show or hide so its chrome
  /// can fade with the player like a native video app.
  final ValueChanged<bool>? onControlsVisibilityChanged;

  @visibleForTesting
  final Media3PlayerFactory? media3PlayerFactory;

  /// Optional store override for tests; production reads [databaseProvider].
  final PlaybackPositionStore? playbackStore;

  /// Optional brightness override for tests; production uses the Android bridge.
  final ScreenBrightnessService? brightnessService;

  @override
  ConsumerState<MediaView> createState() => _MediaViewState();
}

class _MediaViewState extends ConsumerState<MediaView>
    with WidgetsBindingObserver {
  static const _autoHideDelay = Duration(seconds: 3);
  static const _saveInterval = Duration(seconds: 5);
  static const _doubleTapWindow = Duration(milliseconds: 400);
  static const _doubleTapSlop = 96.0;
  static const _hintDuration = Duration(milliseconds: 900);

  _MediaStage _stage = _MediaStage.loading;
  MediaStreamHandle? _handle;
  OrbitMedia3Player? _player;
  final ValueNotifier<OrbitPlayerState> _playerState =
      ValueNotifier(const OrbitPlayerState());
  final ValueNotifier<({bool playing, bool buffering})> _transport =
      ValueNotifier((playing: false, buffering: false));
  final ValueNotifier<List<String>> _cues = ValueNotifier(const <String>[]);

  /// Delay is per video. Size and raise are kept between videos.
  final ValueNotifier<SubtitleLook> _subtitleLook =
      ValueNotifier(const SubtitleLook());

  /// Sound later than the picture, for this video only.
  final ValueNotifier<int> _audioDelayMs = ValueNotifier(0);

  /// Set while subtitles from outside the file are showing.
  List<SubtitleCue>? _externalCues;
  ExternalSubtitle? _externalSubtitle;
  Timer? _externalCueTimer;
  Timer? _autoSubtitleTimer;
  final Stopwatch _sinceState = Stopwatch()..start();
  final ValueNotifier<Size> _videoDimensions = ValueNotifier(Size.zero);
  PlaybackPositionStore? _playbackStore;
  ScreenBrightnessService? _brightnessService;
  int _attempt = 0;
  var _controlsVisible = true;
  final ValueNotifier<bool> _muted = ValueNotifier(false);
  var _locked = false;
  var _fullscreen = false;
  var _completed = false;
  var _seeking = false;
  var _quietSeek = false;
  var _scrubbing = false;
  var _verticalGesture = _VerticalGesture.none;
  var _longPressActive = false;
  var _wasPlaying = false;
  var _inPip = false;
  var _pipAvailable = false;
  var _backgroundActive = false;
  var _speed = 1.0;
  var _volume = 1.0;
  var _lastAudibleVolume = 1.0;
  var _brightness = 1.0;
  var _brightnessChanged = false;
  var _orientation = _VideoOrientation.auto;
  _VideoFit _fit = _VideoFit.contain;
  String? _errorDetail;
  final ValueNotifier<_GestureHud?> _hud = ValueNotifier<_GestureHud?>(null);
  Timer? _autoHideTimer;
  Timer? _hintTimer;
  Timer? _playbackSaveTimer;
  DateTime? _lastTapAt;
  Offset? _lastTapPosition;
  Duration? _scrubStartPosition;
  double? _scrubStartX;
  double? _scrubWidth;
  double _verticalStartValue = 1;
  double _verticalStartY = 0;
  double _verticalHeight = 1;
  final ValueNotifier<double?> _seekDraft = ValueNotifier<double?>(null);
  final GlobalKey _stackKey = GlobalKey();

  bool get _isVideo =>
      widget.video ??
      mediaContentTypeFor(widget.name)?.startsWith('video/') ??
      false;

  void _notifyChromeVisibility(bool visible) {
    widget.onControlsVisibilityChanged?.call(visible);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _playbackStore = widget.playbackStore ?? _resolvePlaybackStore();
    unawaited(_loadSubtitleLook());
    unawaited(PlayerOptions.load(() => ref.read(databaseProvider)));
    widget.controller?._seek =
        (position) => _seekTo(position.inMilliseconds.toDouble());
    widget.controller?._setPlaying = (playing) async {
      final player = _player;
      if (player == null || player.state.playing == playing) return;
      try {
        playing ? await player.play() : await player.pause();
      } on Object {
        // The next party update tries again.
      }
    };
    _brightnessService =
        widget.brightnessService ?? createScreenBrightnessService();
    unawaited(_loadBrightness());
    _open();
  }

  Future<void> _loadBrightness() async {
    final service = _brightnessService;
    if (service == null) return;
    try {
      final value = await service.currentBrightness();
      if (!mounted || value == null || _brightnessChanged) return;
      setState(() => _brightness = value.clamp(0.0, 1.0).toDouble());
    } on Object {
      // Brightness is optional; keep the default when the host is unavailable.
    }
  }

  Future<void> _applyBrightness(double value) async {
    try {
      await _brightnessService?.setBrightness(math.max(0.01, value));
    } on Object {
      // Brightness gestures are best effort if the native channel is gone.
    }
  }

  Future<void> _restoreBrightness() async {
    try {
      await _brightnessService?.setBrightness(null);
    } on Object {
      // The activity may already be detached during teardown.
    }
  }

  Future<void> _restoreAutoOrientation() async {
    try {
      await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[]);
    } on Object {
      // Orientation is best effort during teardown.
    }
  }

  /// The player reports a few times a second; between reports the position
  /// is carried forward so lines change on time.
  void _showExternalCues() {
    final cues = _externalCues;
    if (cues == null) return;
    final state = _playerState.value;
    final drift = state.playing && !state.isBuffering
        ? _sinceState.elapsed * state.speed
        : Duration.zero;
    final shown = cuesAt(
      cues,
      state.position +
          drift -
          Duration(milliseconds: _subtitleLook.value.delayMs),
    );
    if (!listEquals(_cues.value, shown)) _cues.value = shown;
  }

  void _clearExternalSubtitle() {
    _externalCueTimer?.cancel();
    _externalCueTimer = null;
    _externalCues = null;
    _externalSubtitle = null;
  }

  /// Puts the sound in the person's language when the file starts on
  /// another one, then sees to subtitles.
  Future<void> _autoTracks(PlayerOptions options, [int tries = 0]) async {
    final player = _player;
    if (!mounted || player == null || _stage != _MediaStage.ready) return;
    if (player.state.audioTracks.isEmpty && tries < 3) {
      // A slow source has not said what is in the file yet.
      _autoSubtitleTimer = Timer(
        const Duration(seconds: 1),
        () => unawaited(_autoTracks(options, tries + 1)),
      );
      return;
    }
    var fixed = false;
    final better = pickAudioTrack(
      player.state.audioTracks,
      options.audioLanguage,
      widget.name,
    );
    if (better != null) {
      final added = context.l10n.mediaAudioSwitched(
        languageName(options.audioLanguage) ?? '',
      );
      try {
        fixed = await player.selectAudioTrack(better);
      } on Object {
        // The sound stays as the file had it.
      }
      if (fixed && mounted) _showSnack(added);
    }
    if (options.autoSubtitles && widget.externalSubtitles != null) {
      await _autoSubtitles(options, audioFixed: fixed);
    }
  }

  /// Turns subtitles on by themselves when the video needs them: a
  /// subtitle language is chosen, or the sound is in another language than
  /// the person's. The file's own are used first, then ones from outside.
  Future<void> _autoSubtitles(
    PlayerOptions options, {
    bool audioFixed = false,
  }) async {
    final player = _player;
    final provider = widget.externalSubtitles;
    if (!mounted || player == null || provider == null) return;
    if (_stage != _MediaStage.ready || _externalCues != null) return;
    final state = player.state;
    if (state.selectedText != null) return;
    final chosen = options.subtitleLanguage.isNotEmpty;
    final target =
        languageName(chosen ? options.subtitleLanguage : options.audioLanguage);
    if (target == null) return;
    if (!chosen) {
      // The sound was just put right; nothing is left to translate.
      if (audioFixed) return;
      final heard = state.audioTracks
          .where((track) => track.selected)
          .map((track) => languageName(track.language))
          .firstWhere((name) => name != null, orElse: () => null);
      // Unknown or already the person's language: nothing to translate.
      if (heard == null || heard == target) return;
    }
    for (final track in state.subtitleTracks) {
      if (languageName(track.language) == target) {
        await player.selectSubtitleTrack(track);
        return;
      }
    }
    ExternalSubtitle? found;
    try {
      for (final subtitle in await provider.list()) {
        if (subtitle.language == target) {
          found = subtitle;
          break;
        }
      }
    } on Object {
      return;
    }
    if (found == null || !mounted || !identical(_player, player)) return;
    // The person may have picked something while the search ran.
    if (_externalCues != null || player.state.selectedText != null) return;
    final added = context.l10n.mediaSubtitlesAdded(target);
    await _useExternalSubtitle(found, quiet: true);
    if (mounted && _externalCues != null) _showSnack(added);
  }

  Future<void> _useExternalSubtitle(
    ExternalSubtitle subtitle, {
    bool quiet = false,
  }) async {
    final provider = widget.externalSubtitles;
    final failed = context.l10n.mediaSubtitlesFailed;
    if (provider == null) return;
    var cues = const <SubtitleCue>[];
    try {
      cues = parseSubtitles(await provider.load(subtitle));
    } on Object {
      // Reported below, like a file with nothing in it.
    }
    if (!mounted) return;
    if (cues.isEmpty) {
      if (!quiet) _showSnack(failed);
      return;
    }
    // The file's own subtitles would draw over these.
    unawaited(_player?.selectSubtitleTrack(null));
    _externalCues = cues;
    _externalSubtitle = subtitle;
    _externalCueTimer ??= Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _showExternalCues(),
    );
    _showExternalCues();
  }

  /// Lists outside subtitles and gives back the one picked.
  Future<ExternalSubtitle?> _pickExternalSubtitle(
    ExternalSubtitleProvider provider,
  ) {
    final l10n = context.l10n;
    final found = provider.list();
    return showModalBottomSheet<ExternalSubtitle>(
      context: context,
      backgroundColor: OrbitColors.surfaceRaised,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: FutureBuilder<List<ExternalSubtitle>>(
          future: found,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(OrbitSpacing.six),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final list = snapshot.data ?? const <ExternalSubtitle>[];
            if (list.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(OrbitSpacing.six),
                child: Text(
                  snapshot.hasError
                      ? l10n.mediaSubtitlesFailed
                      : l10n.mediaSubtitlesNone,
                ),
              );
            }
            return ListView.builder(
              shrinkWrap: true,
              itemCount: list.length,
              itemBuilder: (context, index) => ListTile(
                key: ValueKey('media-subtitle-found-$index'),
                title: Text(list[index].language),
                subtitle: list[index].release.isEmpty
                    ? null
                    : Text(
                        list[index].release,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => Navigator.of(sheet).pop(list[index]),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _loadSubtitleLook() async {
    try {
      final saved =
          await ref.read(databaseProvider).getSetting(SubtitleLook.settingKey);
      if (saved == null || !mounted) return;
      _subtitleLook.value = SubtitleLook.parse(saved);
    } on Object {
      // The defaults are fine without a database.
    }
  }

  void _setAudioDelay(int ms) {
    final next = ms.clamp(-5000, 5000);
    if (next == _audioDelayMs.value) return;
    _audioDelayMs.value = next;
    unawaited(_player?.setAudioDelay(Duration(milliseconds: next)));
  }

  /// Lists the lines around now; the one picked is taken to be spoken now.
  Future<void> _syncToLine() async {
    final cues = _externalCues;
    if (cues == null || cues.isEmpty) return;
    final l10n = context.l10n;
    final position = _playerState.value.position;
    final shifted =
        position - Duration(milliseconds: _subtitleLook.value.delayMs);
    var at = cues.indexWhere((cue) => cue.end > shifted);
    if (at < 0) at = cues.length - 1;
    final from = math.max(0, at - 8);
    final list = cues.sublist(from, math.min(cues.length, at + 9));
    final picked = await showModalBottomSheet<SubtitleCue>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(l10n.mediaSubtitleSyncHint),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: list.length,
                itemBuilder: (context, index) => ListTile(
                  key: ValueKey('media-sync-line-$index'),
                  dense: true,
                  title: Text(
                    list[index].text.replaceAll('\n', ' '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(sheet).pop(list[index]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _setSubtitleLook(
      _subtitleLook.value.copyWith(
        delayMs: (_playerState.value.position - picked.start).inMilliseconds,
      ),
    );
  }

  void _setSubtitleLook(SubtitleLook look) {
    final delayChanged = look.delayMs != _subtitleLook.value.delayMs;
    _subtitleLook.value = look;
    if (delayChanged) {
      _showExternalCues();
      unawaited(
        _player?.setSubtitleDelay(Duration(milliseconds: look.delayMs)),
      );
      return;
    }
    try {
      unawaited(
        ref
            .read(databaseProvider)
            .setSetting(SubtitleLook.settingKey, look.encode()),
      );
    } on Object {
      // Kept for this video only.
    }
  }

  PlaybackPositionStore? _resolvePlaybackStore() {
    try {
      return PlaybackPositionStore(ref.read(databaseProvider));
    } on Object {
      return null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _attempt++;
    _cancelAutoHide();
    _cancelHint();
    _playbackSaveTimer?.cancel();
    _playbackSaveTimer = null;
    _sleepTimer?.cancel();
    _previewTick.dispose();
    if (_player != null) unawaited(_savePosition(force: true));
    if (_fullscreen) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge),
      );
    }
    if (_orientation != _VideoOrientation.auto) {
      unawaited(_restoreAutoOrientation());
    }
    if (_brightnessChanged) unawaited(_restoreBrightness());
    _release();
    _seekDraft.dispose();
    _videoDimensions.dispose();
    _playerState.dispose();
    _transport.dispose();
    _autoSubtitleTimer?.cancel();
    _externalCueTimer?.cancel();
    widget.controller?._seek = null;
    widget.controller?._setPlaying = null;
    _cues.dispose();
    _audioDelayMs.dispose();
    _subtitleLook.dispose();
    _muted.dispose();
    _hud.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_pauseForLifecycle());
    }
  }

  OrbitMedia3Player _createPlayer() {
    final factory = widget.media3PlayerFactory;
    if (factory != null) return factory();
    return OrbitMedia3Player();
  }

  Future<void> _open({bool retry = false}) async {
    final attempt = ++_attempt;
    if (retry) _resetForRetry();
    MediaStreamHandle? handle;
    OrbitMedia3Player? player;
    try {
      player = _createPlayer();
      player.addListener(_onPlayerChanged);
      _player = player;
      _syncPlayerState(player.state);
      final openStream = widget.openStream;
      final streamFuture = Future<MediaStreamHandle>.sync(
        () => openStream != null
            ? openStream()
            : ref.read(vaultServiceProvider).openMediaStream(widget.nodeId),
      ).then((opened) {
        handle = opened;
        return opened;
      });
      final options = PlayerOptions.current;
      player.configure(
        buffer: options.buffer,
        audioLanguage: options.audioLanguage,
        subtitleLanguage: options.subtitleLanguage,
      );
      final textureFuture = Future<int?>.sync(player.create);
      final savedMsFuture = Future<int?>.sync(_readSavedPositionMs);
      final results = await Future.wait<Object?>(<Future<Object?>>[
        streamFuture,
        textureFuture,
        savedMsFuture,
      ]);
      final readyHandle = results[0]! as MediaStreamHandle;
      handle = readyHandle;
      final textureId = results[1] as int?;
      final savedMs = results[2] as int?;
      if (!mounted || attempt != _attempt) {
        await _abandonPlayer(player);
        await _stopQuietly(readyHandle);
        return;
      }
      if (textureId == null || !player.available) {
        throw StateError('Playback failed.');
      }
      final startPosition = savedMs != null && savedMs > 5000
          ? Duration(milliseconds: savedMs)
          : Duration.zero;
      final opened = await player.open(
        readyHandle.url,
        startPosition: startPosition,
        autoPlay: false,
      );
      if (!mounted || attempt != _attempt) {
        await _abandonPlayer(player);
        await _stopQuietly(readyHandle);
        return;
      }
      if (!opened) {
        throw StateError(player.state.error ?? 'Playback failed.');
      }
      if (player.state.hasError) {
        throw StateError(player.state.error!);
      }
      final afterOpen = player.state;
      if (startPosition > Duration.zero &&
          savedMs != null &&
          afterOpen.duration > Duration.zero &&
          savedMs >= afterOpen.duration.inMilliseconds - 10000) {
        await player.seekTo(Duration.zero);
        if (!mounted || attempt != _attempt) {
          await _abandonPlayer(player);
          await _stopQuietly(readyHandle);
          return;
        }
      }
      if (widget.autoPlay) {
        final played = await player.play();
        if (!mounted || attempt != _attempt) {
          await _abandonPlayer(player);
          await _stopQuietly(readyHandle);
          return;
        }
        if (!played) {
          throw StateError(player.state.error ?? 'Playback failed.');
        }
      }
      _handle = readyHandle;
      final ready = player.state;
      _wasPlaying = ready.playing;
      _completed = ready.ended ||
          (!ready.playing &&
              ready.duration > Duration.zero &&
              ready.position >=
                  ready.duration - const Duration(milliseconds: 500));
      _inPip = ready.pip;
      _pipAvailable = player.available && _isVideo;
      if (!mounted) return;
      setState(() => _stage = _MediaStage.ready);
      _syncSaveTimer(_wasPlaying && !_completed);
      if (_isVideo) _armAutoHide();
      if (_isVideo) {
        unawaited(player.setAutoPip(options.autoPip));
        _applySound(player);
        // The file's own tracks are known a moment after it starts.
        _autoSubtitleTimer?.cancel();
        _autoSubtitleTimer = Timer(
          const Duration(milliseconds: 1500),
          () => unawaited(_autoTracks(options)),
        );
      }
    } on Object catch (error) {
      final stale = !mounted || attempt != _attempt;
      if (player != null) {
        await _abandonPlayer(player);
      }
      final openedHandle = handle;
      if (openedHandle != null) {
        if (identical(_handle, openedHandle)) _handle = null;
        await _stopQuietly(openedHandle);
      }
      if (stale || !mounted || attempt != _attempt) return;
      setState(() {
        _stage = _MediaStage.error;
        _errorDetail = _describeError(error);
      });
      widget.onFailed?.call();
    }
  }

  void _syncPlayerState(OrbitPlayerState state) {
    if (!identical(_playerState.value, state)) {
      _playerState.value = state;
    }
    final transport = (playing: state.playing, buffering: state.isBuffering);
    if (_transport.value != transport) _transport.value = transport;
    _sinceState.reset();
    if (_externalCues != null) {
      _showExternalCues();
    } else if (!identical(_cues.value, state.cues) &&
        !listEquals(_cues.value, state.cues)) {
      _cues.value = List<String>.unmodifiable(state.cues);
    }
    final dimensions = Size(
      state.videoWidth.toDouble(),
      state.videoHeight.toDouble(),
    );
    if (_videoDimensions.value != dimensions) {
      _videoDimensions.value = dimensions;
    }
  }

  void _resetForRetry() {
    _seekDraft.value = null;
    _hud.value = null;
    _syncPlayerState(const OrbitPlayerState());
    _cancelAutoHide();
    _cancelHint();
    _playbackSaveTimer?.cancel();
    _playbackSaveTimer = null;
    setState(() {
      _stage = _MediaStage.loading;
      _controlsVisible = true;
      _muted.value = false;
      _locked = false;
      _fullscreen = false;
      _completed = false;
      _seeking = false;
      _quietSeek = false;
      _scrubbing = false;
      _verticalGesture = _VerticalGesture.none;
      _longPressActive = false;
      _inPip = false;
      _pipAvailable = false;
      _backgroundActive = false;
      _speed = 1.0;
      _volume = 1.0;
      _lastAudibleVolume = 1.0;
      _fit = _VideoFit.contain;
      _errorDetail = null;
      _lastTapAt = null;
      _lastTapPosition = null;
    });
    _notifyChromeVisibility(true);
  }

  String _describeError(Object error) {
    if (error is PlatformException) {
      return [
        if (error.code.isNotEmpty) error.code,
        if (error.message != null && error.message!.isNotEmpty) error.message!,
        if (error.details != null) '${error.details}',
      ].join(': ');
    }
    return error.toString();
  }

  Future<int?> _readSavedPositionMs() async {
    final store = _playbackStore;
    if (store == null) return null;
    try {
      return (await store.positionFor(widget.nodeId))?.positionMs;
    } on Object {
      return null;
    }
  }

  Future<void> _savePosition({bool force = false}) async {
    final store = _playbackStore;
    final player = _player;
    if (store == null || player == null) return;
    final state = player.state;
    final positionMs = state.position.inMilliseconds;
    if (positionMs <= 0) return;
    final durationMs = state.duration.inMilliseconds;
    if (durationMs > 0 && positionMs >= durationMs - 500) return;
    try {
      await store.save(widget.nodeId, positionMs);
    } on Object {
      // Persisting position is best effort; playback continues if it fails.
    }
  }

  Future<void> _clearSavedPosition() async {
    final store = _playbackStore;
    if (store == null) return;
    try {
      await store.clear(widget.nodeId);
    } on Object {
      // Clearing a stale resume point must not interrupt playback.
    }
  }

  void _syncSaveTimer(bool running) {
    if (!running) {
      _playbackSaveTimer?.cancel();
      _playbackSaveTimer = null;
      return;
    }
    _playbackSaveTimer ??= Timer.periodic(_saveInterval, (_) {
      unawaited(_savePosition(force: true));
    });
  }

  void _onPlayerChanged() {
    final player = _player;
    if (player == null || !mounted) return;
    final state = player.state;
    _syncPlayerState(state);
    if (_stage != _MediaStage.ready) return;
    if (state.hasError) {
      _enterPlaybackError(state.error!);
      return;
    }
    var changed = false;
    final playing = state.playing;
    final nearEnd = state.duration > Duration.zero &&
        state.position >= state.duration - const Duration(milliseconds: 500);
    final completed = state.ended || (!playing && nearEnd);
    widget.controller?.playing.value = playing;
    widget.onProgress?.call(state.position, state.duration, completed);
    if (completed && !_completed) {
      _completed = true;
      changed = true;
      unawaited(_clearSavedPosition());
      if (widget.loopVideo || _loop) unawaited(_restartForLoop());
    } else if (!completed && _completed) {
      _completed = false;
      changed = true;
    }
    if (playing != _wasPlaying) {
      if (!playing) unawaited(_savePosition(force: true));
      _wasPlaying = playing;
    }
    if (_backgroundActive && playing) {
      _backgroundActive = false;
      changed = true;
    }
    _syncSaveTimer(playing && !_completed);
    if (state.pip != _inPip) {
      _inPip = state.pip;
      changed = true;
      if (_inPip) {
        _cancelAutoHide();
      } else if (!_locked) {
        _controlsVisible = true;
      }
    }
    if (_isVideo && !_inPip) {
      final dragging = _verticalGesture != _VerticalGesture.none;
      final holdVisible = _completed ||
          (!_quietSeek && (!playing || state.isBuffering)) ||
          _seeking ||
          _scrubbing ||
          _longPressActive ||
          _locked;
      if (holdVisible && !dragging) {
        _cancelAutoHide();
        if (!_locked && !_controlsVisible) {
          _controlsVisible = true;
          changed = true;
          _notifyChromeVisibility(true);
        }
      } else if (_controlsVisible) {
        _armAutoHide();
      }
    }
    if (changed) setState(() {});
  }

  void _enterPlaybackError(String raw) {
    _cancelAutoHide();
    _playbackSaveTimer?.cancel();
    _playbackSaveTimer = null;
    _errorDetail = raw;
    // Defer disposal until the player's notification loop has finished.
    scheduleMicrotask(_release);
    if (!mounted) return;
    setState(() => _stage = _MediaStage.error);
    _notifyChromeVisibility(true);
    widget.onFailed?.call();
  }

  void _release() {
    _playbackSaveTimer?.cancel();
    _playbackSaveTimer = null;
    final player = _player;
    _player = null;
    if (player != null) {
      try {
        player.removeListener(_onPlayerChanged);
      } on Object {
        // The player may already be disposed.
      }
      unawaited(_disposePlayerQuietly(player));
    }
    final handle = _handle;
    _handle = null;
    if (handle != null) {
      unawaited(_stopQuietly(handle));
    }
    _backgroundActive = false;
    _inPip = false;
  }

  Future<void> _abandonPlayer(OrbitMedia3Player player) async {
    if (identical(_player, player)) {
      try {
        player.removeListener(_onPlayerChanged);
      } on Object {
        // The player may already be disposed.
      }
      _player = null;
    } else {
      try {
        player.removeListener(_onPlayerChanged);
      } on Object {
        // Ignore a listener left on an already released instance.
      }
    }
    await _disposePlayerQuietly(player);
  }

  Future<void> _disposePlayerQuietly(OrbitMedia3Player player) async {
    try {
      player.dispose();
    } on Object {
      // A player that never initialized has nothing left to release.
    }
  }

  Future<void> _stopQuietly(MediaStreamHandle handle) async {
    try {
      await handle.stop();
    } on Object {
      // The loopback server may already be closed.
    }
  }

  Future<void> _pauseForLifecycle() async {
    final player = _player;
    if (player == null || _stage != _MediaStage.ready) return;
    if (_backgroundActive || player.state.pip) return;
    try {
      if (await player.isInPip()) return;
    } on Object {
      if (player.state.pip) return;
    }
    if (!mounted ||
        _backgroundActive ||
        _stage != _MediaStage.ready ||
        player.state.pip) {
      return;
    }
    final wasPlaying = player.state.playing;
    try {
      await player.pause();
    } on Object {
      // The player may already be gone when the app leaves the foreground.
      return;
    }
    var stillPip = player.state.pip;
    if (!stillPip) {
      try {
        stillPip = await player.isInPip();
      } on Object {
        stillPip = player.state.pip;
      }
    }
    if (stillPip && wasPlaying && mounted && identical(_player, player)) {
      try {
        await player.play();
      } on Object {
        // The PiP transition owns playback from here.
      }
    }
  }

  Future<void> _togglePlay({bool revealControls = true}) async {
    final player = _player;
    if (player == null) return;
    try {
      final bool ok;
      if (_completed) {
        await player.seekTo(Duration.zero);
        ok = await player.play();
      } else if (player.state.playing) {
        ok = await player.pause();
      } else {
        ok = await player.play();
      }
      if (!ok && player.state.error != null) {
        _showPlaybackError(player.state.error);
        return;
      }
    } on Object catch (error) {
      _showPlaybackError(error);
      return;
    }
    if (revealControls) {
      _pokeControls();
    } else {
      _restartAutoHide();
    }
  }

  Future<void> _togglePlayFromDoubleTap() async {
    final wasVisible = _controlsVisible;
    await _togglePlay(revealControls: false);
    if (!mounted || _stage != _MediaStage.ready) return;
    if (_controlsVisible != wasVisible) _setControlsVisible(wasVisible);
    final player = _player;
    if (player == null) return;
    final playing = player.state.playing;
    final l10n = context.l10n;
    _showHud(
      _GestureHud(
        kind: playing ? _GestureHudKind.play : _GestureHudKind.pause,
        label: playing ? l10n.mediaPlay : l10n.transferPause,
      ),
    );
  }

  Future<void> _replay() async {
    final player = _player;
    if (player == null) return;
    try {
      await player.seekTo(Duration.zero);
      final ok = await player.play();
      if (!ok && player.state.error != null) {
        _showPlaybackError(player.state.error);
        return;
      }
    } on Object catch (error) {
      _showPlaybackError(error);
      return;
    }
    _pokeControls();
  }

  Future<void> _restartForLoop() async {
    final player = _player;
    if (player == null) return;
    try {
      await player.seekTo(Duration.zero);
      final ok = await player.play();
      if (!ok || !mounted || !identical(_player, player)) return;
      final state = player.state;
      _completed = state.ended;
      _wasPlaying = state.playing;
      _syncSaveTimer(state.playing && !_completed);
      if (mounted) setState(() {});
    } on Object {
      // Playback errors are reported through the player listener.
    }
  }

  void _showPlaybackError([Object? error]) {
    if (!mounted) return;
    final raw = error == null
        ? context.l10n.mediaPlaybackFailed
        : _describeError(error);
    _cancelAutoHide();
    _release();
    setState(() {
      _stage = _MediaStage.error;
      _errorDetail = raw;
    });
    _notifyChromeVisibility(true);
  }

  void _onSeekChanged(double value) {
    if (_isVideo) {
      _seeking = true;
      _cancelAutoHide();
    }
    _seekDraft.value = value;
  }

  void _onSeekEnd(double value) {
    _seekDraft.value = null;
    unawaited(_seekTo(value));
  }

  Future<void> _seekTo(double millis, {bool quiet = false}) async {
    final player = _player;
    if (player == null) return;
    final wasVisible = _controlsVisible;
    _cancelAutoHide();
    if (quiet) {
      _quietSeek = true;
    } else {
      _seeking = true;
      if (_isVideo && !_locked && !_controlsVisible && mounted) {
        setState(() => _controlsVisible = true);
      }
    }
    try {
      await player.seekTo(Duration(milliseconds: millis.round()));
    } on Object {
      if (mounted && !quiet) _seekDraft.value = null;
    } finally {
      if (quiet) {
        _quietSeek = false;
        if (mounted) {
          if (_controlsVisible != wasVisible) {
            _setControlsVisible(wasVisible);
          }
          _restartAutoHide();
        }
      } else {
        _seeking = false;
        if (mounted) _pokeControls();
      }
    }
  }

  Future<void> _toggleMute() async {
    final player = _player;
    if (player == null) return;
    final muted = !_muted.value;
    final target =
        muted ? 0.0 : (_lastAudibleVolume > 0 ? _lastAudibleVolume : 1.0);
    _muted.value = muted;
    final bool ok;
    try {
      ok = await player.setVolume(target);
    } on Object {
      if (!mounted) return;
      _muted.value = !muted;
      return;
    }
    if (!ok) {
      if (!mounted) return;
      _muted.value = !muted;
      return;
    }
    _volume = target;
    if (!muted) _lastAudibleVolume = target;
    _pokeControls();
  }

  Future<void> _skipBy(Duration delta, {bool quiet = false}) async {
    final player = _player;
    if (player == null) return;
    final state = player.state;
    var target = state.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (state.duration > Duration.zero && target > state.duration) {
      target = state.duration;
    }
    await _seekTo(target.inMilliseconds.toDouble(), quiet: quiet);
  }

  Future<void> _setSpeed(double speed) async {
    final player = _player;
    if (player == null) return;
    final previous = _speed;
    setState(() => _speed = speed);
    _pokeControls();
    final bool ok;
    try {
      ok = await player.setSpeed(speed);
    } on Object {
      if (!mounted) return;
      setState(() => _speed = previous);
      return;
    }
    if (!ok && mounted) {
      setState(() => _speed = previous);
    }
  }

  Future<void> _setControllerSpeed(double speed) async {
    final player = _player;
    if (player == null) return;
    try {
      await player.setSpeed(speed);
    } on Object {
      // Temporary hold speed is best effort; release restores the menu value.
    }
  }

  Future<void> _enterPip() async {
    final player = _player;
    if (player == null) return;
    try {
      final ok = await player.enterPip();
      if (!mounted) return;
      if (!ok) {
        setState(() => _pipAvailable = false);
        return;
      }
      _cancelAutoHide();
    } on Object {
      if (mounted) setState(() => _pipAvailable = false);
    }
  }

  Future<void> _toggleBackground() async {
    final player = _player;
    if (player == null) return;
    final l10n = context.l10n;
    try {
      if (_backgroundActive) {
        await player.stopBackground();
        if (!mounted) return;
        setState(() => _backgroundActive = false);
        if (_stage == _MediaStage.ready) {
          await player.play();
          if (!mounted) return;
        }
        _showSnack(l10n.mediaBackgroundStopped);
      } else {
        if (!player.state.playing && !_completed) {
          await player.play();
          if (!mounted) return;
        }
        final ok = await player.startBackground();
        if (!mounted) return;
        if (ok) {
          setState(() => _backgroundActive = true);
          _showSnack(l10n.mediaPlayingInBackground);
        } else {
          _showSnack(l10n.mediaBackgroundUnavailable);
        }
      }
    } on Object {
      if (!mounted) return;
      _showSnack(l10n.mediaBackgroundUnavailable);
    }
    _pokeControls();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    OrbitToast.show(
      context,
      message,
      duration: const Duration(seconds: 2),
      bottomOffset: landscape ? 72 : 144,
    );
  }

  Future<void> _showTracksSheet() async {
    final player = _player;
    if (player == null) return;
    final l10n = context.l10n;
    _cancelAutoHide();
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return ValueListenableBuilder<OrbitPlayerState>(
          valueListenable: _playerState,
          builder: (context, state, _) {
            final audioTracks = state.audioTracks;
            final subtitleTracks = state.subtitleTracks;
            final external = _externalSubtitle;
            final provider = widget.externalSubtitles;
            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  OrbitSpacing.four,
                  0,
                  OrbitSpacing.four,
                  OrbitSpacing.four,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.mediaTracksTitle,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        TextButton(
                          key: const ValueKey('media-tracks-done'),
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(l10n.actionDone),
                        ),
                      ],
                    ),
                    if (audioTracks.isNotEmpty) ...[
                      const SizedBox(height: OrbitSpacing.two),
                      CleanSectionLabel(l10n.filterAudio),
                      CleanGroupCard(
                        children: [
                          for (var i = 0; i < audioTracks.length; i++)
                            ListTile(
                              key: ValueKey('media-audio-track-$i'),
                              title: Text(audioTracks[i].displayName),
                              leading: OrbitIcon(
                                _sameSelection(
                                  audioTracks[i],
                                  state.selectedAudio,
                                )
                                    ? OrbitGlyph.radioSelected
                                    : OrbitGlyph.radioUnselected,
                                size: 22,
                                color: _sameSelection(
                                  audioTracks[i],
                                  state.selectedAudio,
                                )
                                    ? OrbitColors.accent
                                    : OrbitColors.textSecondary,
                              ),
                              selected: _sameSelection(
                                audioTracks[i],
                                state.selectedAudio,
                              ),
                              onTap: () => unawaited(
                                player.selectAudioTrack(audioTracks[i]),
                              ),
                            ),
                        ],
                      ),
                    ],
                    ValueListenableBuilder<int>(
                      valueListenable: _audioDelayMs,
                      builder: (context, ms, _) => _SubtitleStepper(
                        id: 'audio-delay',
                        label: l10n.mediaAudioDelay,
                        value: '${(ms / 1000).toStringAsFixed(2)}s',
                        onStep: (by) => _setAudioDelay(ms + by * 50),
                      ),
                    ),
                    const SizedBox(height: OrbitSpacing.three),
                    CleanSectionLabel(l10n.mediaSubtitles),
                    CleanGroupCard(
                      children: [
                        ListTile(
                          key: const ValueKey('media-subtitle-off'),
                          title: Text(l10n.mediaTracksOff),
                          leading: OrbitIcon(
                            state.selectedText == null && external == null
                                ? OrbitGlyph.radioSelected
                                : OrbitGlyph.radioUnselected,
                            size: 22,
                          ),
                          selected:
                              state.selectedText == null && external == null,
                          onTap: () {
                            _clearExternalSubtitle();
                            _cues.value = const <String>[];
                            unawaited(player.selectSubtitleTrack(null));
                            if (external != null) {
                              Navigator.of(sheetContext).pop();
                            }
                          },
                        ),
                        for (var i = 0; i < subtitleTracks.length; i++)
                          ListTile(
                            key: ValueKey('media-subtitle-track-$i'),
                            title: Text(subtitleTracks[i].displayName),
                            leading: OrbitIcon(
                              _sameSelection(
                                subtitleTracks[i],
                                state.selectedText,
                              )
                                  ? OrbitGlyph.radioSelected
                                  : OrbitGlyph.radioUnselected,
                              size: 22,
                            ),
                            selected: _sameSelection(
                              subtitleTracks[i],
                              state.selectedText,
                            ),
                            onTap: () {
                              _clearExternalSubtitle();
                              unawaited(
                                player.selectSubtitleTrack(subtitleTracks[i]),
                              );
                              if (external != null) {
                                Navigator.of(sheetContext).pop();
                              }
                            },
                          ),
                        if (external != null)
                          ListTile(
                            key: const ValueKey('media-subtitle-external'),
                            title: Text(external.language),
                            subtitle: external.release.isEmpty
                                ? null
                                : Text(
                                    external.release,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                            leading: const OrbitIcon(
                              OrbitGlyph.radioSelected,
                              size: 22,
                            ),
                            selected: true,
                          ),
                        if (provider != null)
                          ListTile(
                            key: const ValueKey('media-subtitle-find'),
                            leading: const Icon(Icons.search_rounded, size: 22),
                            title: Text(l10n.mediaFindSubtitles),
                            onTap: () async {
                              final navigator = Navigator.of(sheetContext);
                              final picked =
                                  await _pickExternalSubtitle(provider);
                              if (picked == null || !mounted) return;
                              navigator.pop();
                              await _useExternalSubtitle(picked);
                            },
                          ),
                      ],
                    ),
                    if (subtitleTracks.isNotEmpty || external != null)
                      ValueListenableBuilder<SubtitleLook>(
                        valueListenable: _subtitleLook,
                        builder: (context, look, _) => Column(
                          children: [
                            _SubtitleStepper(
                              id: 'delay',
                              label: l10n.mediaSubtitleDelay,
                              value:
                                  '${(look.delayMs / 1000).toStringAsFixed(2)}s',
                              onStep: (by) => _setSubtitleLook(
                                look.copyWith(delayMs: look.delayMs + by * 250),
                              ),
                            ),
                            _SubtitleStepper(
                              id: 'size',
                              label: l10n.mediaSubtitleSize,
                              value: '${look.sizePercent}%',
                              onStep: (by) => _setSubtitleLook(
                                look.copyWith(
                                  sizePercent: look.sizePercent + by * 10,
                                ),
                              ),
                            ),
                            _SubtitleStepper(
                              id: 'raise',
                              label: l10n.mediaSubtitlePosition,
                              value: '${look.raisePercent}%',
                              onStep: (by) => _setSubtitleLook(
                                look.copyWith(
                                  raisePercent: look.raisePercent + by * 5,
                                ),
                              ),
                            ),
                            _SubtitleStepper(
                              id: 'colour',
                              label: l10n.mediaSubtitleColour,
                              value: [
                                l10n.mediaColourWhite,
                                l10n.mediaColourYellow,
                                l10n.mediaColourCyan,
                                l10n.mediaColourGreen,
                              ][look.colour],
                              onStep: (by) => _setSubtitleLook(
                                look.copyWith(colour: look.colour + by),
                              ),
                            ),
                            _SubtitleStepper(
                              id: 'backdrop',
                              label: l10n.mediaSubtitleBackdrop,
                              value: [
                                l10n.mediaBackdropNone,
                                l10n.mediaBackdropDim,
                                l10n.mediaBackdropSolid,
                              ][look.backdrop],
                              onStep: (by) => _setSubtitleLook(
                                look.copyWith(backdrop: look.backdrop + by),
                              ),
                            ),
                            if (external != null)
                              ListTile(
                                key: const ValueKey('media-subtitle-sync'),
                                contentPadding: EdgeInsets.zero,
                                title: Text(l10n.mediaSubtitleSync),
                                trailing: const Icon(Icons.sync_alt_rounded),
                                onTap: () {
                                  Navigator.of(sheetContext).pop();
                                  unawaited(_syncToLine());
                                },
                              ),
                          ],
                        ),
                      ),
                    if (audioTracks.isEmpty &&
                        subtitleTracks.isEmpty &&
                        provider == null)
                      Padding(
                        padding: const EdgeInsets.only(
                          left: OrbitSpacing.two,
                          top: OrbitSpacing.three,
                        ),
                        child: Text(
                          l10n.mediaNoEmbeddedTracks,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: OrbitColors.textSecondary,
                                  ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (!mounted) return;
    _pokeControls();
  }

  // Kept while the app runs, so the next video sounds the same.
  static bool _loop = false;
  static bool _skipSilence = false;
  static int _boostDb = 0;
  static int _eqPreset = -1;
  static String? _eqName;
  static bool _stable = false;
  static bool _ambient = false;
  static bool _stats = false;
  static bool _remaining = false;

  int _sleepMinutes = 0;
  Timer? _sleepTimer;

  void _applySound(OrbitMedia3Player player) {
    if (_skipSilence) unawaited(player.setSkipSilence(true));
    if (_boostDb > 0) unawaited(player.setBoost(_boostDb));
    if (_eqPreset >= 0) unawaited(player.setEqualizer(_eqPreset));
    if (_stable) unawaited(player.setStableVolume(true));
  }

  void _setSleep(int minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepMinutes = minutes;
    if (minutes <= 0) return;
    _sleepTimer = Timer(Duration(minutes: minutes), () {
      if (!mounted) return;
      _sleepMinutes = 0;
      unawaited(_player?.pause());
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.mediaSleepDone)),
      );
    });
  }

  Future<void> _saveFrame() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final saved = await _player?.saveFrame() ?? false;
    messenger?.showSnackBar(
      SnackBar(
        content: Text(saved ? l10n.mediaFrameSaved : l10n.mediaFrameFailed),
      ),
    );
  }

  /// A thin line of progress along the bottom while the buttons are away.
  Widget _idleProgress() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        child: ValueListenableBuilder<OrbitPlayerState>(
          valueListenable: _playerState,
          builder: (context, state, _) {
            final total = state.duration.inMilliseconds;
            if (total <= 0) return const SizedBox.shrink();
            return LinearProgressIndicator(
              key: const ValueKey('media-idle-progress'),
              value: (state.position.inMilliseconds / total).clamp(0.0, 1.0),
              minHeight: 3,
              backgroundColor: OrbitViewerColors.textMuted.withOpacity(0.32),
              valueColor: const AlwaysStoppedAnimation<Color>(
                OrbitViewerColors.accent,
              ),
            );
          },
        ),
      ),
    );
  }

  /// Facts about what is playing, in the corner of the picture.
  Widget _statsOverlay() {
    return Positioned(
      left: 12,
      top: 52,
      child: IgnorePointer(
        child: SafeArea(
          child: Container(
            key: const ValueKey('media-stats'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _onVideoPanel,
              borderRadius: BorderRadius.circular(8),
            ),
            child: ValueListenableBuilder<OrbitPlayerState>(
              valueListenable: _playerState,
              builder: (context, state, _) => ValueListenableBuilder<Size>(
                valueListenable: _videoDimensions,
                builder: (context, size, _) {
                  final ahead = state.buffered - state.position;
                  final quality = MediaViewQuality.label(size);
                  final lines = [
                    '${size.width.round()} × ${size.height.round()}'
                        '${quality == null ? '' : ' · $quality'}',
                    '${formatPlaybackSpeed(_speed)} · '
                        '${ahead.isNegative ? 0 : ahead.inSeconds} s buffered',
                    widget.name,
                  ];
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Text(
                      lines.join('\n'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: orbitTabularStyle(
                        const TextStyle(
                          color: OrbitViewerColors.text,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showSpeedSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: OrbitViewerColors.menu,
      elevation: 0,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, refresh) {
          void pick(double speed) {
            final next = (speed.clamp(0.25, 4.0) * 20).round() / 20;
            unawaited(_setSpeed(next).then((_) => refresh(() {})));
            refresh(() {});
          }

          Widget step(String key, String text, double by) => IconButton(
                key: ValueKey(key),
                onPressed: () => pick(_speed + by),
                style: IconButton.styleFrom(
                  backgroundColor: OrbitViewerColors.menuRaised,
                  foregroundColor: OrbitViewerColors.text,
                  fixedSize: const Size.square(44),
                ),
                icon: Text(text, style: const TextStyle(fontSize: 22)),
              );
          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              key: const ValueKey('media-speed-sheet'),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    sheetContext.l10n.mediaPlaybackSpeed,
                    style:
                        Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                              color: OrbitViewerColors.text,
                              fontWeight: FontWeight.w700,
                            ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    formatPlaybackSpeed(_speed),
                    key: const ValueKey('media-speed-value'),
                    textAlign: TextAlign.center,
                    style: orbitTabularStyle(
                      const TextStyle(
                        color: OrbitViewerColors.accent,
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      step('media-speed-less', '−', -0.05),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(sheetContext).copyWith(
                            activeTrackColor: OrbitViewerColors.accent,
                            inactiveTrackColor: OrbitViewerColors.menuRaised,
                            thumbColor: OrbitViewerColors.accent,
                          ),
                          child: Slider(
                            key: const ValueKey('media-speed-slider'),
                            value: _speed.clamp(0.25, 4.0),
                            min: 0.25,
                            max: 4,
                            divisions: 75,
                            onChanged: pick,
                          ),
                        ),
                      ),
                      step('media-speed-more', '+', 0.05),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final speed in const [
                    0.5,
                    0.75,
                    1.0,
                    1.25,
                    1.5,
                    1.75,
                    2.0,
                    3.0,
                  ])
                    InkWell(
                      key: ValueKey('media-speed-preset-$speed'),
                      onTap: () => pick(speed),
                      child: _settingBody(
                        label: formatPlaybackSpeed(speed),
                        selected: speed == _speed,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showEqualizerSheet() async {
    final player = _player;
    if (player == null) return;
    final presets = await player.equalizerPresets();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: OrbitViewerColors.menu,
      elevation: 0,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, refresh) {
          void pick(int index) {
            _eqPreset = index;
            _eqName = index < 0 ? null : presets[index];
            unawaited(player.setEqualizer(index));
            refresh(() {});
          }

          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
              ),
              child: SingleChildScrollView(
                key: const ValueKey('media-eq-sheet'),
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      sheetContext.l10n.mediaEqualizer,
                      style:
                          Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                                color: OrbitViewerColors.text,
                                fontWeight: FontWeight.w700,
                              ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      key: const ValueKey('media-eq-off'),
                      onTap: () => pick(-1),
                      child: _settingBody(
                        label: sheetContext.l10n.mediaSettingOff,
                        selected: _eqPreset < 0,
                      ),
                    ),
                    for (var i = 0; i < presets.length; i++)
                      InkWell(
                        key: ValueKey('media-eq-$i'),
                        onTap: () => pick(i),
                        child: _settingBody(
                          label: presets[i],
                          selected: _eqPreset == i,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _settingHeader(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: OrbitViewerColors.accent,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }

  /// One row of the player settings: icon, name, then its value, a switch
  /// or a tick.
  Widget _settingBody({
    OrbitGlyph? glyph,
    required String label,
    String? value,
    bool? on,
    bool selected = false,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: selected
            ? OrbitViewerColors.accent.withOpacity(0.16)
            : OrbitViewerColors.menuRaised,
        borderRadius: BorderRadius.circular(OrbitRadii.small),
      ),
      child: Row(
        children: [
          if (glyph != null) ...[
            OrbitIcon(glyph, size: 22, color: OrbitViewerColors.textMuted),
            const SizedBox(width: 16),
          ],
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: OrbitViewerColors.text,
                  ),
            ),
          ),
          if (value != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                value,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: OrbitViewerColors.textMuted,
                    ),
              ),
            ),
          if (on != null)
            IgnorePointer(
              child: Switch(
                value: on,
                onChanged: (_) {},
                activeColor: OrbitViewerColors.accent,
              ),
            )
          else if (selected)
            const OrbitIcon(
              OrbitGlyph.check,
              size: 20,
              color: OrbitViewerColors.accent,
            )
          else if (value != null)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: OrbitIcon(
                OrbitGlyph.chevronRight,
                size: 18,
                color: OrbitViewerColors.textMuted,
              ),
            ),
        ],
      ),
    );
  }

  Widget _settingRow({
    required String id,
    required OrbitGlyph glyph,
    required String label,
    required VoidCallback onTap,
    String? value,
    bool? on,
  }) {
    return _semanticControl(
      identifier: id,
      label: label,
      child: InkWell(
        key: ValueKey(id),
        onTap: onTap,
        borderRadius: BorderRadius.circular(OrbitRadii.small),
        child: _settingBody(glyph: glyph, label: label, value: value, on: on),
      ),
    );
  }

  Future<void> _showMoreSheet() async {
    _cancelAutoHide();
    final under = _flow && widget.docked;
    final box = context.findRenderObject();
    final screen = MediaQuery.sizeOf(context).height;
    final below = under && box is RenderBox && box.hasSize
        ? screen - box.localToGlobal(Offset(0, box.size.height)).dy
        : null;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: OrbitViewerColors.menu,
      elevation: 0,
      isScrollControlled: true,
      // Docked, the sheet stops under the picture, which stays clear.
      barrierColor: under ? Colors.transparent : null,
      constraints: below != null && below > 200
          ? BoxConstraints(maxHeight: below)
          : null,
      shape: const RoundedRectangleBorder(),
      builder: (sheetContext) =>
          StatefulBuilder(builder: (sheetContext, refresh) {
        final l10n = sheetContext.l10n;
        void close() => Navigator.of(sheetContext).pop();
        final player = _player;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            key: const ValueKey('media-more-sheet'),
            padding: const EdgeInsets.fromLTRB(
              OrbitSpacing.four,
              OrbitSpacing.one,
              OrbitSpacing.four,
              OrbitSpacing.four,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.mediaPlayerSettings,
                        style: Theme.of(sheetContext)
                            .textTheme
                            .titleLarge
                            ?.copyWith(
                              color: OrbitViewerColors.text,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('media-more-done'),
                      onPressed: close,
                      style: TextButton.styleFrom(
                        foregroundColor: OrbitViewerColors.accent,
                      ),
                      child: Text(l10n.actionDone),
                    ),
                  ],
                ),
                _settingHeader(l10n.mediaSectionPlayback),
                _settingRow(
                  id: 'media-set-speed',
                  glyph: OrbitGlyph.speed,
                  label: l10n.mediaPlaybackSpeed,
                  value: formatPlaybackSpeed(_speed),
                  onTap: () => unawaited(
                    _showSpeedSheet().then((_) => refresh(() {})),
                  ),
                ),
                _settingRow(
                  id: 'media-set-loop',
                  glyph: OrbitGlyph.loop,
                  label: l10n.mediaLoop,
                  on: _loop,
                  onTap: () => refresh(() => _loop = !_loop),
                ),
                _settingRow(
                  id: 'media-set-sleep',
                  glyph: OrbitGlyph.moon,
                  label: l10n.mediaSleepTimer,
                  value: _sleepMinutes == 0
                      ? l10n.mediaSettingOff
                      : l10n.mediaSleepMinutes(_sleepMinutes),
                  onTap: () => refresh(() {
                    const steps = [0, 15, 30, 45, 60, 90];
                    final at = steps.indexOf(_sleepMinutes);
                    _setSleep(steps[(at + 1) % steps.length]);
                  }),
                ),
                if (_isVideo)
                  _settingRow(
                    id: 'media-set-frame',
                    glyph: OrbitGlyph.image,
                    label: l10n.mediaSaveFrame,
                    value: '',
                    onTap: () {
                      close();
                      unawaited(_saveFrame());
                    },
                  ),
                _settingHeader(l10n.mediaSectionSound),
                if (_isVideo)
                  _settingRow(
                    id: 'media-set-tracks',
                    glyph: OrbitGlyph.subtitles,
                    label: l10n.mediaTracksTitle,
                    value: '',
                    onTap: () {
                      close();
                      unawaited(_showTracksSheet());
                    },
                  ),
                _settingRow(
                  id: 'media-set-silence',
                  glyph: OrbitGlyph.fastForward,
                  label: l10n.mediaSkipSilence,
                  on: _skipSilence,
                  onTap: () => refresh(() {
                    _skipSilence = !_skipSilence;
                    unawaited(player?.setSkipSilence(_skipSilence));
                  }),
                ),
                _settingRow(
                  id: 'media-set-boost',
                  glyph: OrbitGlyph.volume,
                  label: l10n.mediaVolumeBoost,
                  value: _boostDb == 0
                      ? l10n.mediaSettingOff
                      : l10n.mediaBoostDb(_boostDb),
                  onTap: () => refresh(() {
                    _boostDb = _boostDb >= 9 ? 0 : _boostDb + 3;
                    unawaited(player?.setBoost(_boostDb));
                  }),
                ),
                _settingRow(
                  id: 'media-set-eq',
                  glyph: OrbitGlyph.sliders,
                  label: l10n.mediaEqualizer,
                  value: _eqName ?? l10n.mediaSettingOff,
                  onTap: () => unawaited(
                    _showEqualizerSheet().then((_) => refresh(() {})),
                  ),
                ),
                _settingRow(
                  id: 'media-set-stable',
                  glyph: OrbitGlyph.balance,
                  label: l10n.mediaStableVolume,
                  on: _stable,
                  onTap: () => refresh(() {
                    _stable = !_stable;
                    unawaited(player?.setStableVolume(_stable));
                  }),
                ),
                _settingHeader(l10n.mediaSectionDisplay),
                if (_isVideo)
                  _settingRow(
                    id: 'media-set-ambient',
                    glyph: OrbitGlyph.contrast,
                    label: l10n.mediaAmbient,
                    on: _ambient,
                    onTap: () {
                      refresh(() => _ambient = !_ambient);
                      setState(() {});
                    },
                  ),
                if (_isVideo)
                  _settingRow(
                    id: 'media-set-stats',
                    glyph: OrbitGlyph.details,
                    label: l10n.mediaStats,
                    on: _stats,
                    onTap: () {
                      refresh(() => _stats = !_stats);
                      setState(() {});
                    },
                  ),
                _moreActionRow(
                  rowKey: const ValueKey('media-fit'),
                  semanticsId: 'media-fit',
                  glyph: OrbitGlyph.fit,
                  label: l10n.mediaVideoFitTooltip(_videoFitLabel(_fit, l10n)),
                  onTap: () {
                    close();
                    _cycleFit();
                  },
                ),
                _moreOrientationRow(close),
                _moreActionRow(
                  rowKey: const ValueKey('media-fullscreen'),
                  semanticsId: 'media-fullscreen',
                  glyph: _fullscreen
                      ? OrbitGlyph.fullscreenExit
                      : OrbitGlyph.fullscreen,
                  label: _fullscreen
                      ? l10n.mediaExitFullscreen
                      : l10n.mediaFullscreen,
                  onTap: () {
                    close();
                    (widget.onFullscreen ?? _toggleFullscreen)();
                  },
                ),
                _settingHeader(l10n.mediaSectionControls),
                _moreActionRow(
                  rowKey: const ValueKey('media-background'),
                  semanticsId: 'media-background',
                  glyph: _backgroundActive
                      ? OrbitGlyph.stopCircle
                      : OrbitGlyph.headphones,
                  label: _backgroundActive
                      ? l10n.mediaStopBackground
                      : l10n.mediaPlayInBackground,
                  onTap: () {
                    close();
                    unawaited(_toggleBackground());
                  },
                ),
                if (_pipAvailable)
                  _moreActionRow(
                    rowKey: const ValueKey('media-pip'),
                    semanticsId: 'media-pip',
                    glyph: OrbitGlyph.pip,
                    label: l10n.mediaPictureInPicture,
                    onTap: () {
                      close();
                      unawaited(_enterPip());
                    },
                  ),
                _moreActionRow(
                  rowKey: const ValueKey('media-lock'),
                  semanticsId: 'media-lock',
                  glyph: OrbitGlyph.lock,
                  label: l10n.mediaLockControls,
                  onTap: () {
                    close();
                    _lockControls();
                  },
                ),
              ],
            ),
          ),
        );
      }),
    );
    if (!mounted) return;
    _pokeControls();
  }

  Widget _moreActionRow({
    required Key rowKey,
    required String semanticsId,
    required OrbitGlyph glyph,
    required String label,
    required VoidCallback onTap,
  }) {
    return _semanticControl(
      identifier: semanticsId,
      label: label,
      child: Tooltip(
        message: label,
        child: InkWell(
          key: rowKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(OrbitRadii.medium),
          child: _moreRowBody(glyph: glyph, label: label),
        ),
      ),
    );
  }

  Widget _moreOrientationRow(VoidCallback onClose) {
    final l10n = context.l10n;
    return _semanticControl(
      identifier: 'media-orientation',
      label: l10n.mediaOrientationTooltip,
      child: PopupMenuButton<_VideoOrientation>(
        key: const ValueKey('media-orientation'),
        tooltip: l10n.mediaOrientationTooltip,
        color: OrbitViewerColors.menuRaised,
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OrbitRadii.medium),
          side: const BorderSide(color: OrbitViewerColors.divider),
        ),
        onSelected: (mode) {
          onClose();
          unawaited(_setOrientation(mode));
        },
        itemBuilder: (context) => [
          for (final mode in _VideoOrientation.values)
            PopupMenuItem<_VideoOrientation>(
              key: ValueKey('media-orientation-${mode.name}'),
              value: mode,
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    child: mode == _orientation
                        ? const OrbitIcon(
                            OrbitGlyph.check,
                            size: 17,
                            color: OrbitViewerColors.text,
                          )
                        : null,
                  ),
                  const SizedBox(width: OrbitSpacing.one),
                  OrbitIcon(
                    mode.icon,
                    size: 20,
                    color: OrbitViewerColors.text,
                  ),
                  const SizedBox(width: OrbitSpacing.one),
                  Text(
                    mode.label(l10n),
                    style: const TextStyle(color: OrbitViewerColors.text),
                  ),
                ],
              ),
            ),
        ],
        child: _moreRowBody(
          glyph: _orientation.icon,
          label: l10n.mediaOrientationTooltip,
          trailing: _orientation.label(l10n),
        ),
      ),
    );
  }

  Widget _moreRowBody({
    required OrbitGlyph glyph,
    required String label,
    String? trailing,
  }) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: OrbitViewerColors.menuRaised,
        borderRadius: BorderRadius.circular(OrbitRadii.small),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: OrbitSpacing.four,
          vertical: OrbitSpacing.two,
        ),
        child: Row(
          children: [
            OrbitIcon(glyph, size: 22, color: OrbitViewerColors.textMuted),
            const SizedBox(width: OrbitSpacing.three),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: OrbitViewerColors.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      trailing,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: OrbitViewerColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: OrbitSpacing.one),
            const OrbitIcon(
              OrbitGlyph.chevronRight,
              size: 18,
              color: OrbitViewerColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  bool _sameSelection(MediaTrack track, MediaTrackSelection? selection) {
    if (selection != null) {
      return selection.groupIndex == track.groupIndex &&
          selection.trackIndex == track.trackIndex;
    }
    return track.selected;
  }

  void _cancelAutoHide() {
    _autoHideTimer?.cancel();
    _autoHideTimer = null;
  }

  void _armAutoHide() {
    if (_autoHideTimer != null ||
        !_isVideo ||
        _locked ||
        _inPip ||
        !_controlsVisible ||
        _stage != _MediaStage.ready ||
        _seeking ||
        _scrubbing ||
        _verticalGesture != _VerticalGesture.none ||
        _longPressActive) {
      return;
    }
    final player = _player;
    if (player == null) return;
    final state = player.state;
    if (state.pip ||
        !state.playing ||
        state.isBuffering ||
        state.ended ||
        _completed) {
      return;
    }
    _autoHideTimer = Timer(_autoHideDelay, () {
      _autoHideTimer = null;
      if (!mounted ||
          _locked ||
          _inPip ||
          _seeking ||
          _scrubbing ||
          _verticalGesture != _VerticalGesture.none) {
        return;
      }
      final current = _player;
      if (current == null) return;
      final currentState = current.state;
      if (currentState.pip ||
          !currentState.playing ||
          currentState.isBuffering ||
          currentState.ended) {
        return;
      }
      if (_controlsVisible) {
        setState(() => _controlsVisible = false);
        _notifyChromeVisibility(false);
      }
    });
  }

  void _restartAutoHide() {
    _cancelAutoHide();
    _armAutoHide();
  }

  void _pokeControls() {
    if (!_isVideo || _stage != _MediaStage.ready) return;
    if (_inPip) return;
    if (!_locked && !_controlsVisible && mounted) {
      setState(() => _controlsVisible = true);
      _notifyChromeVisibility(true);
    }
    _restartAutoHide();
  }

  void _setControlsVisible(bool visible) {
    if (_locked && visible) return;
    _cancelAutoHide();
    if (_controlsVisible != visible && mounted) {
      setState(() => _controlsVisible = visible);
      _notifyChromeVisibility(visible);
    }
    if (visible) _restartAutoHide();
  }

  void _toggleControls() {
    if (_locked) return;
    _setControlsVisible(!_controlsVisible);
  }

  void _showHud(_GestureHud hud) {
    _hintTimer?.cancel();
    if (!mounted) return;
    _hud.value = hud;
    _hintTimer = Timer(_hintDuration, () {
      _hintTimer = null;
      if (mounted) _hud.value = null;
    });
  }

  void _cancelHint() {
    _hintTimer?.cancel();
    _hintTimer = null;
  }

  void _clearHud() {
    _cancelHint();
    if (mounted) _hud.value = null;
  }

  void _handleVideoTap(Offset position, Size size) {
    if (_locked) return;
    final now = DateTime.now();
    final lastAt = _lastTapAt;
    final lastPosition = _lastTapPosition;
    final third = size.width / 3;
    final isDouble = lastAt != null &&
        lastPosition != null &&
        now.difference(lastAt) <= _doubleTapWindow &&
        (position - lastPosition).distance <= _doubleTapSlop;
    if (isDouble) {
      _lastTapAt = null;
      _lastTapPosition = null;
      // The first tap already toggled controls; restore the pre-double state.
      _setControlsVisible(!_controlsVisible);
      if (position.dx < third) {
        unawaited(_skipBy(const Duration(seconds: -10), quiet: true));
        _showHud(
          const _GestureHud(kind: _GestureHudKind.seekBack, label: '-10s'),
        );
      } else if (position.dx > size.width - third) {
        unawaited(_skipBy(const Duration(seconds: 10), quiet: true));
        _showHud(
          const _GestureHud(kind: _GestureHudKind.seekForward, label: '+10s'),
        );
      } else {
        unawaited(_togglePlayFromDoubleTap());
      }
      return;
    }
    _lastTapAt = now;
    _lastTapPosition = position;
    _toggleControls();
  }

  void _onScrubStart(Offset position, Size size) {
    final player = _player;
    if (player == null) return;
    final state = player.state;
    final duration = state.duration;
    if (duration <= Duration.zero) return;
    _lastTapAt = null;
    _cancelAutoHide();
    _scrubStartPosition = state.position;
    _scrubStartX = position.dx;
    _scrubWidth = size.width;
    _scrubbing = true;
    if (!_locked && !_controlsVisible && mounted) {
      setState(() => _controlsVisible = true);
    }
    final start = _clampDuration(_scrubStartPosition!, duration);
    _seekDraft.value = start.inMilliseconds.toDouble();
  }

  void _onScrubUpdate(Offset position, Size size) {
    if (!_scrubbing) return;
    final player = _player;
    final start = _scrubStartPosition;
    final startX = _scrubStartX;
    if (player == null || start == null || startX == null) return;
    final durationMs = player.state.duration.inMilliseconds;
    final width = _scrubWidth ?? size.width;
    if (durationMs <= 0 || width <= 0) return;
    final delta = (position.dx - startX) * durationMs / width;
    final target = (start.inMilliseconds + delta)
        .clamp(0.0, durationMs.toDouble())
        .toDouble();
    _seekDraft.value = target;
  }

  void _onScrubEnd() {
    if (!_scrubbing) return;
    final draft = _seekDraft.value;
    _scrubbing = false;
    _scrubStartPosition = null;
    _scrubStartX = null;
    _scrubWidth = null;
    _seekDraft.value = null;
    if (draft != null) {
      unawaited(_seekTo(draft));
    } else {
      _pokeControls();
    }
  }

  void _onScrubCancel() {
    if (!_scrubbing) return;
    _scrubbing = false;
    _scrubStartPosition = null;
    _scrubStartX = null;
    _scrubWidth = null;
    _seekDraft.value = null;
    _pokeControls();
  }

  Size _stackSize() {
    final box = _stackKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) return box.size;
    return const Size(1, 1);
  }

  Offset _stackLocal(Offset global) {
    final box = _stackKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) return box.globalToLocal(global);
    return global;
  }

  void _onVerticalStart(Offset position, Size size) {
    final player = _player;
    if (player == null) return;
    if (size.width <= 0) {
      _verticalGesture = _VerticalGesture.none;
      return;
    }
    final left = position.dx < size.width / 2;
    final l10n = context.l10n;
    _verticalGesture =
        left ? _VerticalGesture.brightness : _VerticalGesture.volume;
    _verticalStartValue = left ? _brightness : (_muted.value ? 0 : _volume);
    _verticalStartY = position.dy;
    _verticalHeight = size.height;
    _lastTapAt = null;
    _cancelAutoHide();
    if (left) {
      _showHud(
        _GestureHud(
          kind: _GestureHudKind.brightness,
          label: l10n.mediaBrightnessHint((_brightness * 100).round()),
          level: _brightness,
        ),
      );
    } else {
      _showHud(
        _GestureHud(
          kind: _GestureHudKind.volume,
          label: l10n.mediaVolumeHint((_verticalStartValue * 100).round()),
          level: _verticalStartValue,
        ),
      );
    }
  }

  void _onVerticalUpdate(Offset position, Size size) {
    if (_verticalGesture == _VerticalGesture.none) return;
    final player = _player;
    if (player == null) return;
    final height = size.height > 0 ? size.height : _verticalHeight;
    if (height <= 0) return;
    final delta = (_verticalStartY - position.dy) / height;
    final value = (_verticalStartValue + delta).clamp(0.0, 1.0).toDouble();
    if (_verticalGesture == _VerticalGesture.brightness) {
      _brightness = value;
      _brightnessChanged = true;
      _showHud(
        _GestureHud(
          kind: _GestureHudKind.brightness,
          label: context.l10n.mediaBrightnessHint((value * 100).round()),
          level: value,
        ),
      );
      unawaited(_applyBrightness(value));
      return;
    }
    final muted = value <= 0.001;
    _volume = value;
    _muted.value = muted;
    if (!muted) _lastAudibleVolume = value;
    _showHud(
      _GestureHud(
        kind: _GestureHudKind.volume,
        label: context.l10n.mediaVolumeHint((value * 100).round()),
        level: value,
      ),
    );
    unawaited(_applyVolume(player, value));
  }

  Future<void> _applyVolume(
    OrbitMedia3Player player,
    double volume,
  ) async {
    try {
      await player.setVolume(volume);
    } on Object {
      // Volume gestures are best effort if the platform player is gone.
    }
  }

  void _onVerticalEnd() {
    if (_verticalGesture == _VerticalGesture.none) return;
    _verticalGesture = _VerticalGesture.none;
    _restartAutoHide();
  }

  void _onLongPressStart() {
    final player = _player;
    if (player == null || _longPressActive) return;
    _longPressActive = true;
    _lastTapAt = null;
    _cancelAutoHide();
    unawaited(_setControllerSpeed(2.0));
    _showHud(const _GestureHud(kind: _GestureHudKind.speed, label: '2x'));
  }

  void _onLongPressEnd() {
    if (!_longPressActive) return;
    _longPressActive = false;
    unawaited(_setControllerSpeed(_speed));
    _clearHud();
    _restartAutoHide();
  }

  void _lockControls() {
    _cancelAutoHide();
    _clearHud();
    setState(() {
      _locked = true;
      _controlsVisible = false;
    });
    _notifyChromeVisibility(false);
  }

  void _unlockControls() {
    setState(() {
      _locked = false;
      _controlsVisible = true;
    });
    _notifyChromeVisibility(true);
    _restartAutoHide();
  }

  void _cycleFit() {
    final l10n = context.l10n;
    final next = _VideoFit.values[(_fit.index + 1) % _VideoFit.values.length];
    setState(() => _fit = next);
    _showHud(
      _GestureHud(
        kind: _GestureHudKind.fit,
        label: l10n.mediaFitHint(_videoFitLabel(next, l10n)),
      ),
    );
    _pokeControls();
  }

  void _toggleFullscreen() {
    final next = !_fullscreen;
    setState(() => _fullscreen = next);
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        next ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      ),
    );
    _pokeControls();
  }

  Future<void> _setOrientation(_VideoOrientation mode) async {
    final l10n = context.l10n;
    setState(() => _orientation = mode);
    _showHud(
      _GestureHud(
        kind: _GestureHudKind.info,
        label: l10n.mediaOrientationHint(mode.label(l10n)),
      ),
    );
    try {
      await SystemChrome.setPreferredOrientations(mode.preferredOrientations);
    } on Object {
      // Orientation preference is best effort on platforms without a host.
    }
    if (mounted) _pokeControls();
  }

  Future<void> _copyErrorDetail(String detail) async {
    try {
      await Clipboard.setData(ClipboardData(text: detail));
    } on Object {
      // Copy is optional when no clipboard channel is available.
    }
  }

  Future<void> _showErrorDetails() async {
    final l10n = context.l10n;
    final rawDetail = _errorDetail?.trim() ?? '';
    final detail = rawDetail.isEmpty
        ? l10n.mediaNoFurtherDetails
        : sanitizeMediaError(rawDetail);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.mediaPlaybackDetails),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: SelectableText(
              detail,
              key: const ValueKey('media-error-detail-text'),
            ),
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('media-error-copy'),
            onPressed: () => unawaited(_copyErrorDetail(detail)),
            child: Text(l10n.actionCopy),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.actionClose),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return switch (_stage) {
      _MediaStage.loading => _loading(),
      _MediaStage.error => _error(context),
      _MediaStage.ready => _isVideo ? _video(context) : _audio(context),
    };
  }

  Widget _loading() {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Semantics(
          label: context.l10n.mediaOpening,
          child: const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: OrbitViewerColors.text,
            ),
          ),
        ),
      ),
    );
  }

  Widget _error(BuildContext context) {
    final l10n = context.l10n;
    return ColoredBox(
      color: Colors.black,
      child: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              OrbitSpacing.six,
              108,
              OrbitSpacing.six,
              OrbitSpacing.six,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: OrbitViewerColors.menuRaised,
                    shape: BoxShape.circle,
                    border: Border.all(color: OrbitViewerColors.divider),
                  ),
                  child: const OrbitIcon(
                    OrbitGlyph.videoOff,
                    size: 32,
                    color: OrbitViewerColors.text,
                  ),
                ),
                const SizedBox(height: OrbitSpacing.four),
                Text(
                  l10n.mediaCannotPlay,
                  key: const ValueKey('media-error'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: OrbitViewerColors.text,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: OrbitSpacing.one),
                Text(
                  l10n.viewerFileStillSafeInVault,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: OrbitViewerColors.textMuted,
                      ),
                ),
                const SizedBox(height: OrbitSpacing.four),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: OrbitSpacing.two,
                  runSpacing: OrbitSpacing.two,
                  children: [
                    OutlinedButton(
                      key: const ValueKey('media-retry'),
                      onPressed: () => _open(retry: true),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: OrbitViewerColors.text,
                        backgroundColor: OrbitViewerColors.menu,
                        side: const BorderSide(
                          color: OrbitViewerColors.divider,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(l10n.actionTryAgain),
                    ),
                    TextButton(
                      key: const ValueKey('media-error-details'),
                      onPressed: _showErrorDetails,
                      style: TextButton.styleFrom(
                        foregroundColor: OrbitViewerColors.textMuted,
                      ),
                      child: Text(l10n.actionDetails),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _video(BuildContext context) {
    final textureId = _player?.textureId;
    final surface = ColoredBox(
      color: Colors.black,
      child: RepaintBoundary(
        child: textureId == null
            ? const SizedBox.expand()
            : ValueListenableBuilder<Size>(
                valueListenable: _videoDimensions,
                builder: (context, dimensions, _) => _ambient
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          // The same picture, blown up and blurred, fills
                          // the bars around it.
                          ClipRect(
                            key: const ValueKey('media-ambient'),
                            child: ImageFiltered(
                              imageFilter: ui.ImageFilter.blur(
                                sigmaX: 40,
                                sigmaY: 40,
                                tileMode: TileMode.clamp,
                              ),
                              child: FittedBox(
                                fit: BoxFit.cover,
                                clipBehavior: Clip.hardEdge,
                                child: SizedBox(
                                  width: dimensions.width > 0
                                      ? dimensions.width
                                      : 16,
                                  height: dimensions.height > 0
                                      ? dimensions.height
                                      : 9,
                                  child: Texture(textureId: textureId),
                                ),
                              ),
                            ),
                          ),
                          const ColoredBox(color: Color(0x73000000)),
                          _videoSurface(textureId, dimensions),
                        ],
                      )
                    : _videoSurface(textureId, dimensions),
              ),
      ),
    );
    if (_inPip) {
      return surface;
    }
    return PopScope(
      canPop: !_fullscreen && !_locked,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_locked) {
          _unlockControls();
        } else if (_fullscreen) {
          _toggleFullscreen();
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          return Stack(
            key: _stackKey,
            fit: StackFit.expand,
            children: [
              surface,
              _gestureLayer(size),
              _bufferingOverlay(),
              _cueOverlay(),
              if (!_controlsVisible &&
                  !_locked &&
                  PlayerOptions.current.idleProgress)
                _idleProgress(),
              if (_stats && _isVideo) _statsOverlay(),
              if (_locked) _unlockButton(context),
              if (!_locked && _controlsVisible) _controlsScrim(),
              if (!_locked && _controlsVisible)
                Center(
                  child: _OneShotTransition(
                    scale: 0.96,
                    child: _flow ? _flowTransport() : _videoPlayToggle(),
                  ),
                ),
              if (!_locked && _controlsVisible && _flow) _flowTopBar(context),
              if (!_locked && _controlsVisible)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: RepaintBoundary(
                    child: _OneShotTransition(
                      offset: const Offset(0, 10),
                      child: _videoControls(context),
                    ),
                  ),
                ),
              _scrubPreview(),
              _hudLayer(context),
            ],
          );
        },
      ),
    );
  }

  Widget _videoSurface(int textureId, Size dimensions) {
    final hasSize = dimensions.width > 0 && dimensions.height > 0;
    final aspect = hasSize ? dimensions.width / dimensions.height : 16 / 9;
    final width = hasSize ? dimensions.width : aspect * 1000;
    final height = hasSize ? dimensions.height : 1000.0;
    final sizedPlayer = SizedBox(
      width: width,
      height: height,
      child: OrbitVideoSurface(textureId: textureId),
    );
    return switch (_fit) {
      _VideoFit.contain => Center(
          child: OrbitVideoSurface(textureId: textureId, aspectRatio: aspect),
        ),
      _VideoFit.cover => ClipRect(
          key: const ValueKey('media-surface-fit'),
          child: SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.cover,
              child: sizedPlayer,
            ),
          ),
        ),
      _VideoFit.fill => ClipRect(
          key: const ValueKey('media-surface-fit'),
          child: SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.fill,
              child: sizedPlayer,
            ),
          ),
        ),
      _VideoFit.ratio169 => Center(
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRect(
              child: FittedBox(
                fit: BoxFit.contain,
                child: sizedPlayer,
              ),
            ),
          ),
        ),
      _VideoFit.ratio43 => Center(
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: ClipRect(
              child: FittedBox(
                fit: BoxFit.contain,
                child: sizedPlayer,
              ),
            ),
          ),
        ),
    };
  }

  Widget _bufferingOverlay() {
    return ValueListenableBuilder<({bool playing, bool buffering})>(
      valueListenable: _transport,
      builder: (context, transport, _) {
        if (!transport.buffering) return const SizedBox.shrink();
        return IgnorePointer(
          child: Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.52),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.14)),
              ),
              alignment: Alignment.center,
              child: const SizedBox(
                key: ValueKey('media-buffering'),
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _cueOverlay() {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final bottom = _locked || !_controlsVisible
        ? OrbitSpacing.six
        : (landscape ? 76.0 : 148.0);
    return Positioned.fill(
      child: IgnorePointer(
        child: ListenableBuilder(
          listenable: Listenable.merge([_cues, _subtitleLook]),
          builder: (context, _) {
            final cues = _cues.value;
            if (cues.isEmpty) return const SizedBox.shrink();
            final look = _subtitleLook.value;
            final raise =
                MediaQuery.sizeOf(context).height * look.raisePercent / 100;
            final base = Theme.of(context).textTheme.bodyMedium;
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.only(
                  left: OrbitSpacing.four,
                  right: OrbitSpacing.four,
                  bottom: bottom + raise,
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    key: const ValueKey('media-cue'),
                    constraints: const BoxConstraints(maxWidth: 680),
                    padding: const EdgeInsets.symmetric(
                      horizontal: OrbitSpacing.three,
                      vertical: OrbitSpacing.one + 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(
                        const [0.0, 0.76, 1.0][look.backdrop],
                      ),
                      borderRadius: BorderRadius.circular(OrbitRadii.small),
                    ),
                    child: Text(
                      cues.join('\n'),
                      textAlign: TextAlign.center,
                      style: base?.copyWith(
                        color: SubtitleLook.colours[look.colour],
                        fontSize:
                            (base.fontSize ?? 14) * look.sizePercent / 100,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        shadows: const [
                          Shadow(color: Colors.black, blurRadius: 4),
                          Shadow(color: Colors.black, blurRadius: 2),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _gestureLayer(Size size) {
    if (_locked) return const SizedBox.expand();
    return GestureDetector(
      key: const ValueKey('media-gestures'),
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) => _handleVideoTap(details.localPosition, size),
      onHorizontalDragStart: (details) =>
          _onScrubStart(details.localPosition, size),
      onHorizontalDragUpdate: (details) =>
          _onScrubUpdate(details.localPosition, size),
      onHorizontalDragEnd: (_) => _onScrubEnd(),
      onHorizontalDragCancel: _onScrubCancel,
      onVerticalDragStart: (details) =>
          _onVerticalStart(details.localPosition, size),
      onVerticalDragUpdate: (details) =>
          _onVerticalUpdate(details.localPosition, size),
      onVerticalDragEnd: (_) => _onVerticalEnd(),
      onVerticalDragCancel: _onVerticalEnd,
      onLongPressStart: (_) => _onLongPressStart(),
      onLongPressEnd: (_) => _onLongPressEnd(),
      onLongPressCancel: _onLongPressEnd,
    );
  }

  /// Pictures of the video read while seeking, by ten-second step.
  final Map<int, Uint8List> _previews = {};
  final ValueNotifier<int> _previewTick = ValueNotifier(0);
  static const _previewStep = 10000;

  /// Asks for the pictures the seek preview is about to show. Only one is
  /// read at a time; the rest are asked for again as the drag goes on.
  void _wantPreviews(double draft) {
    final style = PlayerOptions.current.scrubStyle;
    final player = _player;
    if (style == 0 || player == null) return;
    final at = draft ~/ _previewStep;
    final wanted = style == 2 ? [at, at - 1, at + 1, at - 2, at + 2] : [at];
    for (final step in wanted) {
      if (step < 0 || _previews.containsKey(step)) continue;
      unawaited(
        player
            .previewFrame(Duration(milliseconds: step * _previewStep))
            .then((bytes) {
          if (!mounted || bytes == null || bytes.isEmpty) return;
          if (_previews.length > 80) _previews.remove(_previews.keys.first);
          _previews[step] = bytes;
          _previewTick.value++;
        }).catchError((Object _) {}),
      );
      return;
    }
  }

  Widget _previewTile(int step, {double? width, double height = 90}) {
    final bytes = _previews[step];
    return SizedBox(
      width: width,
      height: height,
      child: bytes == null
          ? const ColoredBox(color: Color(0xFF15171A))
          : Image.memory(
              bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: Color(0xFF15171A)),
            ),
    );
  }

  Widget _scrubPreview() {
    return Positioned.fill(
      child: IgnorePointer(
        child: ValueListenableBuilder<double?>(
          valueListenable: _seekDraft,
          builder: (context, draft, _) {
            if (draft == null) return const SizedBox.shrink();
            final style = PlayerOptions.current.scrubStyle;
            _wantPreviews(draft);
            final at = draft ~/ _previewStep;
            final time = Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: _onVideoPanel,
                borderRadius: BorderRadius.circular(OrbitRadii.full),
              ),
              child: Text(
                _formatMediaTime(Duration(milliseconds: draft.round())),
                style: orbitTabularStyle(
                  TextStyle(
                    color: OrbitViewerColors.text,
                    fontSize: style == 0 ? 22 : 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            );
            return Center(
              child: KeyedSubtree(
                key: const ValueKey('media-scrub-preview'),
                child: ValueListenableBuilder<int>(
                  valueListenable: _previewTick,
                  builder: (context, _, __) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (style == 1 && _previews.containsKey(at))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: ClipRRect(
                            key: const ValueKey('media-scrub-frame'),
                            borderRadius: BorderRadius.circular(8),
                            child: _previewTile(at, width: 160),
                          ),
                        ),
                      if (style == 2)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                          child: ClipRRect(
                            key: const ValueKey('media-scrub-strip'),
                            borderRadius: BorderRadius.circular(8),
                            child: Row(
                              children: [
                                for (var by = -2; by <= 2; by++) ...[
                                  if (by > -2) const SizedBox(width: 2),
                                  Expanded(
                                    child: DecoratedBox(
                                      position: DecorationPosition.foreground,
                                      decoration: BoxDecoration(
                                        border: by == 0
                                            ? Border.all(
                                                color: OrbitViewerColors.text,
                                                width: 2,
                                              )
                                            : null,
                                      ),
                                      child: _previewTile(at + by, height: 56),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      time,
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  OrbitGlyph _hudIcon(_GestureHud hud) {
    return switch (hud.kind) {
      _GestureHudKind.seekBack => OrbitGlyph.replay10,
      _GestureHudKind.seekForward => OrbitGlyph.forward10,
      _GestureHudKind.volume => hud.level != null && hud.level! <= 0.001
          ? OrbitGlyph.volumeOff
          : OrbitGlyph.volume,
      _GestureHudKind.brightness => OrbitGlyph.brightness,
      _GestureHudKind.play => OrbitGlyph.play,
      _GestureHudKind.pause => OrbitGlyph.pause,
      _GestureHudKind.speed => OrbitGlyph.fastForward,
      _GestureHudKind.fit => OrbitGlyph.fit,
      _GestureHudKind.info => OrbitGlyph.rotate,
      _GestureHudKind.sleep => OrbitGlyph.moon,
    };
  }

  Widget _hudLayer(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: ValueListenableBuilder<_GestureHud?>(
          valueListenable: _hud,
          builder: (context, hud, _) {
            if (hud == null) return const SizedBox.shrink();
            return _hudOverlay(context, hud);
          },
        ),
      ),
    );
  }

  Widget _hudOverlay(BuildContext context, _GestureHud hud) {
    final alignment = switch (hud.kind) {
      _GestureHudKind.seekBack ||
      _GestureHudKind.brightness =>
        Alignment.centerLeft,
      _GestureHudKind.seekForward ||
      _GestureHudKind.volume =>
        Alignment.centerRight,
      _ => Alignment.center,
    };
    final level = hud.level?.clamp(0.0, 1.0).toDouble();
    final label = MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Text(
        hud.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: orbitTabularStyle(
          const TextStyle(
            color: OrbitViewerColors.text,
            fontWeight: FontWeight.w700,
            shadows: [Shadow(color: Color(0x99000000), blurRadius: 6)],
          ),
        ),
      ),
    );
    final Widget body;
    final style = PlayerOptions.current.hudStyle;
    if (level != null && style != 0) {
      // A bar under the number, or the number alone.
      body = Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: _onVideoPanel,
          borderRadius: BorderRadius.circular(OrbitRadii.medium),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OrbitIcon(
                  _hudIcon(hud),
                  color: OrbitViewerColors.text,
                  size: 22,
                ),
                const SizedBox(width: OrbitSpacing.two),
                Flexible(child: label),
              ],
            ),
            if (style == 1) ...[
              const SizedBox(height: OrbitSpacing.one),
              SizedBox(
                width: 120,
                height: 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    key: const ValueKey('media-hud-bar'),
                    value: level,
                    backgroundColor: OrbitViewerColors.divider,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      OrbitViewerColors.accent,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    } else if (level != null) {
      // Brightness and volume: a ring that fills, with the icon inside.
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 104,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.square(
                  dimension: 96,
                  child: CircularProgressIndicator(
                    value: level,
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                    backgroundColor: OrbitViewerColors.text.withOpacity(0.18),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      OrbitViewerColors.accent,
                    ),
                  ),
                ),
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0x8A000000),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: OrbitIcon(
                    _hudIcon(hud),
                    color: OrbitViewerColors.text,
                    size: 28,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: OrbitSpacing.two),
          label,
        ],
      );
    } else if (hud.kind == _GestureHudKind.seekBack ||
        hud.kind == _GestureHudKind.seekForward) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          OrbitIcon(_hudIcon(hud), color: OrbitViewerColors.text, size: 30),
          const SizedBox(height: OrbitSpacing.one),
          label,
        ],
      );
    } else {
      body = Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: _onVideoPanel,
          borderRadius: BorderRadius.circular(OrbitRadii.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: label),
            const SizedBox(width: OrbitSpacing.two),
            OrbitIcon(_hudIcon(hud), color: OrbitViewerColors.text, size: 20),
          ],
        ),
      );
    }
    final seeking = hud.kind == _GestureHudKind.seekBack ||
        hud.kind == _GestureHudKind.seekForward;
    final hudAlignment = level != null
        ? Alignment.center
        : seeking
            ? alignment
            : Alignment.topCenter;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (seeking)
          Align(
            alignment: alignment,
            child: FractionallySizedBox(
              widthFactor: 0.36,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: hud.kind == _GestureHudKind.seekBack
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                    radius: 1.6,
                    colors: const [Color(0x47FFFFFF), Color(0x00FFFFFF)],
                    stops: const [0.0, 1.0],
                  ),
                ),
              ),
            ),
          ),
        SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: seeking ? 48 : OrbitSpacing.four,
              vertical: OrbitSpacing.three,
            ),
            child: Align(
              alignment: hudAlignment,
              child: _OneShotTransition(
                scale: 0.96,
                child: KeyedSubtree(
                  key: const ValueKey('media-gesture-hud'),
                  child: body,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _unlockButton(BuildContext context) {
    return Positioned(
      top: 0,
      right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(OrbitSpacing.three),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Color(0x6B000000),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              key: const ValueKey('media-unlock'),
              tooltip: context.l10n.mediaUnlockControls,
              onPressed: _unlockControls,
              icon: const OrbitIcon(
                OrbitGlyph.lockOpen,
                color: OrbitViewerColors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Dims the picture a little behind the controls, darker at both edges.
  Widget _controlsScrim() {
    return const Positioned.fill(
      child: IgnorePointer(
        child: DecoratedBox(
          key: ValueKey('media-controls-scrim'),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.32, 0.62, 1.0],
              colors: [
                Color(0x9E000000),
                Color(0x3D000000),
                Color(0x3D000000),
                Color(0xAD000000),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool get _flow => widget.onBack != null;

  Widget _flowSkip(String id, IconData icon, VoidCallback? onPressed) {
    return Opacity(
      opacity: onPressed == null ? 0.35 : 1,
      child: IconButton(
        key: ValueKey(id),
        onPressed: onPressed,
        iconSize: 36,
        color: OrbitViewerColors.text,
        disabledColor: OrbitViewerColors.text,
        icon: Icon(icon),
      ),
    );
  }

  /// Previous, play and next in the middle of the picture.
  Widget _flowTransport() {
    final step = PlayerOptions.current.frameStep;
    final gap = widget.docked ? (step ? 6.0 : 20.0) : 36.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (step)
          _flowSkip(
            'media-frame-back',
            Icons.chevron_left_rounded,
            () => unawaited(_stepFrame(-1)),
          ),
        _flowSkip(
          'media-previous',
          Icons.skip_previous_rounded,
          widget.onPrevious,
        ),
        SizedBox(width: gap),
        _videoPlayToggle(),
        SizedBox(width: gap),
        _flowSkip('media-next', Icons.skip_next_rounded, widget.onNext),
        if (step)
          _flowSkip(
            'media-frame-on',
            Icons.chevron_right_rounded,
            () => unawaited(_stepFrame(1)),
          ),
      ],
    );
  }

  /// Pauses and moves one frame back or on (a 24th of a second).
  Future<void> _stepFrame(int by) async {
    final player = _player;
    if (player == null) return;
    _pokeControls();
    final state = _playerState.value;
    if (state.playing) await player.pause();
    final target = _clampDuration(
      state.position + Duration(milliseconds: 42 * by),
      state.duration > Duration.zero ? state.duration : state.position,
    );
    await player.seekTo(target);
  }

  void _cycleSleep() {
    const steps = [0, 15, 30, 45, 60, 90];
    final l10n = context.l10n;
    _setSleep(steps[(steps.indexOf(_sleepMinutes) + 1) % steps.length]);
    final value = _sleepMinutes == 0
        ? l10n.mediaSettingOff
        : l10n.mediaSleepMinutes(_sleepMinutes);
    _showHud(
      _GestureHud(
        kind: _GestureHudKind.sleep,
        label: '${l10n.mediaSleepTimer}: $value',
      ),
    );
    _pokeControls();
  }

  /// Back on the left; subtitles, sleep timer and settings on the right.
  Widget _flowTopBar(BuildContext context) {
    final docked = widget.docked;
    final l10n = context.l10n;
    final title = widget.title;
    final subtitle = widget.subtitle;
    final side = docked ? 4.0 : 20.0;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(side, docked ? 0 : 6, side, 0),
          child: Row(
            children: [
              _overlayIconButton(
                key: const ValueKey('media-back'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                glyph: OrbitGlyph.chevronDown,
                iconSize: 24,
                size: 40,
                glass: false,
                onPressed: widget.onBack!,
              ),
              if (!docked && title != null)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OrbitViewerColors.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (subtitle != null && subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: OrbitViewerColors.text.withOpacity(0.7),
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                )
              else
                const Spacer(),
              _tracksButton(context),
              _overlayIconButton(
                key: const ValueKey('media-sleep'),
                tooltip: l10n.mediaSleepTimer,
                glyph: OrbitGlyph.moon,
                iconSize: 22,
                size: 40,
                glass: false,
                onPressed: _cycleSleep,
              ),
              if (!docked)
                _overlayIconButton(
                  key: const ValueKey('media-lock-button'),
                  tooltip: l10n.mediaLockControls,
                  glyph: OrbitGlyph.lock,
                  iconSize: 22,
                  size: 40,
                  glass: false,
                  onPressed: _lockControls,
                ),
              _overlayIconButton(
                key: const ValueKey('media-more'),
                semanticsId: 'media-more',
                tooltip: l10n.mediaPlayerSettings,
                glyph: OrbitGlyph.settings,
                iconSize: 22,
                size: 40,
                glass: false,
                onPressed: () => unawaited(_showMoreSheet()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Time on the left, picture quality and fullscreen on the right.
  Widget _flowPillRow(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      key: const ValueKey('media-controls-cluster'),
      children: [
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: _timePill(context),
          ),
        ),
        if (PlayerOptions.current.speedPill)
          _speedMenu(context, onDark: true, clustered: true),
        ValueListenableBuilder<Size>(
          valueListenable: _videoDimensions,
          builder: (context, size, _) {
            final label = MediaViewQuality.label(size);
            if (label == null) return const SizedBox.shrink();
            return Container(
              key: const ValueKey('media-quality'),
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: _onVideo,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: const TextStyle(
                  color: OrbitViewerColors.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            );
          },
        ),
        _overlayIconButton(
          key: const ValueKey('media-fullscreen-button'),
          tooltip:
              widget.docked ? l10n.mediaFullscreen : l10n.mediaExitFullscreen,
          glyph: (widget.onFullscreen == null ? !_fullscreen : widget.docked)
              ? OrbitGlyph.fullscreen
              : OrbitGlyph.fullscreenExit,
          iconSize: 18,
          size: 32,
          glass: false,
          onVideo: true,
          onPressed: widget.onFullscreen ?? _toggleFullscreen,
        ),
      ],
    );
  }

  Widget _videoControls(BuildContext context) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final docked = _flow && widget.docked;
    final look = PlayerOptions.current;
    final side = docked
        ? (look.seekSpaced ? 16.0 : 0.0)
        : landscape
            ? const [4.0, 28.0, 64.0][look.seekInset]
            : 4.0;
    return GestureDetector(
      key: const ValueKey('media-controls'),
      behavior: HitTestBehavior.opaque,
      onTap: _pokeControls,
      onVerticalDragStart: (details) =>
          _onVerticalStart(_stackLocal(details.globalPosition), _stackSize()),
      onVerticalDragUpdate: (details) =>
          _onVerticalUpdate(_stackLocal(details.globalPosition), _stackSize()),
      onVerticalDragEnd: (_) => _onVerticalEnd(),
      onVerticalDragCancel: _onVerticalEnd,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            side,
            0,
            side,
            docked
                ? 0
                : landscape
                    ? 2
                    : 8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_flow)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: docked ? 4 : 0),
                  child: _flowPillRow(context),
                )
              else
                _pillRow(context),
              if (docked)
                // Flush with the bottom edge of the picture.
                Transform.translate(
                  offset: const Offset(0, 10),
                  child: _liveSeekBar(context, onDark: true, compact: true),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _liveSeekBar(context, onDark: true, compact: true),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The time on the left and the small round controls on the right, sitting
  /// just above the seek bar.
  Widget _pillRow(BuildContext context) {
    return Row(
      key: const ValueKey('media-controls-cluster'),
      children: [
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: _timePill(context),
          ),
        ),
        _speedMenu(context, onDark: true, clustered: true),
        _muteButton(context),
        _tracksButton(context),
        _moreButton(context),
      ],
    );
  }

  Widget _timePill(BuildContext context) {
    final base = orbitTabularStyle(
      Theme.of(context).textTheme.labelMedium?.copyWith(
            color: OrbitViewerColors.text,
            fontWeight: FontWeight.w500,
          ),
    );
    return GestureDetector(
      onTap: () {
        setState(() => _remaining = !_remaining);
        _pokeControls();
      },
      child: Container(
        key: const ValueKey('media-time'),
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: _onVideo,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Center(
          widthFactor: 1,
          child: ValueListenableBuilder<OrbitPlayerState>(
            valueListenable: _playerState,
            builder: (context, state, _) => ValueListenableBuilder<double?>(
              valueListenable: _seekDraft,
              builder: (context, draft, _) => MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.25,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: _remaining && state.duration > Duration.zero
                            ? '-${_formatMediaTime(state.duration - _seekPosition(state, draft))}'
                            : _formatMediaTime(_seekPosition(state, draft)),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: ' / ${_formatMediaTime(state.duration)}',
                        style: TextStyle(
                          color: OrbitViewerColors.text.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: base,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// What sits behind a control drawn straight on the picture.
  static const Color _onVideo = Color(0x66000000);

  /// What sits behind a read-out drawn on the picture.
  static const Color _onVideoPanel = Color(0x8F000000);

  TextStyle? _timeStyle(BuildContext context, {required bool onDark}) {
    return orbitTabularStyle(
      Theme.of(context).textTheme.labelSmall?.copyWith(
            color: onDark
                ? OrbitViewerColors.textMuted
                : OrbitColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
    );
  }

  Widget _seekBlock(BuildContext context, {required bool onDark}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _liveSeekBar(context, onDark: onDark),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              ValueListenableBuilder<OrbitPlayerState>(
                valueListenable: _playerState,
                builder: (context, state, _) => ValueListenableBuilder<double?>(
                  valueListenable: _seekDraft,
                  builder: (context, draft, _) => _clampedText(
                    context,
                    _formatMediaTime(_seekPosition(state, draft)),
                    style: _timeStyle(context, onDark: onDark),
                  ),
                ),
              ),
              const Spacer(),
              ValueListenableBuilder<OrbitPlayerState>(
                valueListenable: _playerState,
                builder: (context, state, _) => _clampedText(
                  context,
                  _formatMediaTime(state.duration),
                  style: _timeStyle(context, onDark: onDark),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _liveSeekBar(
    BuildContext context, {
    bool onDark = false,
    bool compact = false,
  }) {
    return ValueListenableBuilder<OrbitPlayerState>(
      valueListenable: _playerState,
      builder: (context, value, _) => ValueListenableBuilder<double?>(
        valueListenable: _seekDraft,
        builder: (context, draft, _) =>
            _seekBar(context, value, draft, onDark: onDark, compact: compact),
      ),
    );
  }

  Widget _videoPlayToggle() {
    final l10n = context.l10n;
    return ValueListenableBuilder<({bool playing, bool buffering})>(
      valueListenable: _transport,
      builder: (context, transport, _) {
        final tooltip = _completed
            ? l10n.mediaReplay
            : transport.playing
                ? l10n.transferPause
                : l10n.mediaPlay;
        final glyph = _completed
            ? OrbitGlyph.replay
            : transport.playing
                ? OrbitGlyph.pause
                : OrbitGlyph.play;
        return _semanticControl(
          identifier: 'media-play',
          label: tooltip,
          child: IconButton(
            key: const ValueKey('media-play'),
            tooltip: tooltip,
            onPressed: _completed ? _replay : _togglePlay,
            style: IconButton.styleFrom(
              backgroundColor: _onVideo,
              foregroundColor: OrbitViewerColors.text,
              fixedSize: const Size.square(62),
              padding: EdgeInsets.zero,
              shape: const CircleBorder(),
            ),
            iconSize: 40,
            icon: OrbitIcon(
              glyph,
              size: 40,
              color: OrbitViewerColors.text,
            ),
          ),
        );
      },
    );
  }

  Widget _muteButton(BuildContext context) {
    final l10n = context.l10n;
    return ValueListenableBuilder<bool>(
      valueListenable: _muted,
      builder: (context, muted, _) => _overlayIconButton(
        key: const ValueKey('media-mute'),
        semanticsId: 'media-mute',
        tooltip: muted ? l10n.mediaUnmute : l10n.mediaMute,
        glyph: muted ? OrbitGlyph.volumeOff : OrbitGlyph.volume,
        iconSize: 20,
        size: 36,
        glass: false,
        onVideo: true,
        onPressed: _toggleMute,
      ),
    );
  }

  Widget _tracksButton(BuildContext context) {
    return _overlayIconButton(
      key: const ValueKey('media-tracks'),
      semanticsId: 'media-tracks',
      tooltip: context.l10n.mediaTracksTitle,
      glyph: OrbitGlyph.subtitles,
      iconSize: _flow ? 22 : 20,
      size: _flow ? 40 : 36,
      glass: false,
      onVideo: !_flow,
      onPressed: () => unawaited(_showTracksSheet()),
    );
  }

  Widget _moreButton(BuildContext context) {
    return _overlayIconButton(
      key: const ValueKey('media-more'),
      semanticsId: 'media-more',
      tooltip: context.l10n.viewerMoreTooltip,
      glyph: OrbitGlyph.more,
      iconSize: 20,
      size: 36,
      glass: false,
      onVideo: true,
      onPressed: () => unawaited(_showMoreSheet()),
    );
  }

  Widget _semanticControl({
    String? identifier,
    required String label,
    required Widget child,
  }) {
    return MergeSemantics(
      child: Semantics(
        identifier: identifier,
        label: label,
        button: true,
        child: child,
      ),
    );
  }

  Widget _overlayIconButton({
    Key? key,
    String? semanticsId,
    required String tooltip,
    required OrbitGlyph glyph,
    required VoidCallback onPressed,
    double iconSize = 22,
    double size = 44,
    bool glass = true,
    bool onVideo = false,
  }) {
    return _semanticControl(
      identifier: semanticsId,
      label: tooltip,
      child: IconButton(
        key: key,
        tooltip: tooltip,
        onPressed: onPressed,
        iconSize: iconSize,
        style: IconButton.styleFrom(
          foregroundColor: OrbitViewerColors.text,
          backgroundColor: onVideo
              ? _onVideo
              : glass
                  ? OrbitViewerColors.text.withOpacity(0.12)
                  : Colors.transparent,
          side: glass
              ? const BorderSide(color: OrbitViewerColors.divider)
              : BorderSide.none,
          fixedSize: Size.square(size),
          tapTargetSize: size < 48 && !onVideo
              ? MaterialTapTargetSize.shrinkWrap
              : MaterialTapTargetSize.padded,
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
        ),
        icon: OrbitIcon(glyph, size: iconSize, color: OrbitViewerColors.text),
      ),
    );
  }

  Widget _clampedText(
    BuildContext context,
    String text, {
    TextStyle? style,
    Key? key,
    TextOverflow? overflow,
  }) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Text(
        text,
        key: key,
        maxLines: 1,
        overflow: overflow,
        style: style,
      ),
    );
  }

  Widget _speedMenu(
    BuildContext context, {
    bool onDark = false,
    bool clustered = false,
  }) {
    final l10n = context.l10n;
    final foreground =
        onDark ? OrbitViewerColors.text : OrbitColors.textPrimary;
    const gap = 3.0;
    final height = clustered ? 48.0 : 34.0;
    final horizontal = clustered ? OrbitSpacing.three : 10.0;
    return _semanticControl(
      identifier: 'media-speed',
      label: l10n.mediaPlaybackSpeed,
      child: PopupMenuButton<double>(
        key: const ValueKey('media-speed'),
        tooltip: l10n.mediaPlaybackSpeed,
        color: onDark ? OrbitViewerColors.menuRaised : null,
        shape: onDark
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(OrbitRadii.medium),
                side: const BorderSide(color: OrbitViewerColors.divider),
              )
            : null,
        padding: EdgeInsets.zero,
        onSelected: (speed) => unawaited(_setSpeed(speed)),
        itemBuilder: (context) => [
          for (final speed in playbackSpeeds)
            PopupMenuItem<double>(
              value: speed,
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    child: speed == _speed
                        ? OrbitIcon(
                            OrbitGlyph.check,
                            size: 17,
                            color: onDark
                                ? OrbitViewerColors.text
                                : OrbitColors.textPrimary,
                          )
                        : null,
                  ),
                  const SizedBox(width: OrbitSpacing.one),
                  Text(
                    formatPlaybackSpeed(speed),
                    style: orbitTabularStyle(
                      TextStyle(
                        color: onDark
                            ? OrbitViewerColors.text
                            : OrbitColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: clustered
            ? SizedBox(
                height: 48,
                child: Center(
                  widthFactor: 1,
                  child: Container(
                    height: 28,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: _onVideo,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: _clampedText(
                      context,
                      formatPlaybackSpeed(_speed),
                      key: const ValueKey('media-speed-label'),
                      style: orbitTabularStyle(
                        Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: foreground,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                ),
              )
            : Container(
                height: height,
                padding: EdgeInsets.symmetric(horizontal: horizontal),
                decoration: BoxDecoration(
                  color: onDark
                      ? OrbitViewerColors.text.withOpacity(0.12)
                      : OrbitColors.settingsSubtleButton,
                  borderRadius: BorderRadius.circular(OrbitRadii.full),
                  border: Border.all(
                    color: onDark
                        ? OrbitViewerColors.divider
                        : OrbitColors.settingsCardBorder,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OrbitIcon(
                      OrbitGlyph.speed,
                      size: 18,
                      color: foreground,
                    ),
                    const SizedBox(width: gap),
                    Flexible(
                      child: _clampedText(
                        context,
                        formatPlaybackSpeed(_speed),
                        key: const ValueKey('media-speed-label'),
                        overflow: TextOverflow.ellipsis,
                        style: orbitTabularStyle(
                          Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: foreground,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _audio(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final media = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final artSize = math
        .min(media.width - 72, math.min(media.height * 0.32, 320.0))
        .clamp(160.0, 320.0);
    final extension =
        p.extension(widget.name).replaceFirst('.', '').toUpperCase();
    final subtitle = extension.isEmpty ? l10n.filterAudio : extension;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.42, 1.0],
          colors: [
            OrbitViewerColors.menuRaised,
            OrbitViewerColors.chrome,
            Colors.black,
          ],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              OrbitSpacing.four,
              topInset + 64,
              OrbitSpacing.four,
              OrbitSpacing.six,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: _albumArt(artSize)),
                  const SizedBox(height: OrbitSpacing.five),
                  Text(
                    widget.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: OrbitViewerColors.text,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: OrbitSpacing.one),
                  _clampedText(
                    context,
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: OrbitViewerColors.textMuted,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: OrbitSpacing.three),
                  _seekBlock(context, onDark: true),
                  const SizedBox(height: OrbitSpacing.three),
                  _audioTransportRow(),
                  const SizedBox(height: OrbitSpacing.three),
                  _audioUtilityRow(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _albumArt(double size) {
    final tint = Color.lerp(
      OrbitViewerColors.menuRaised,
      OrbitViewerColors.accent,
      0.16,
    )!;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(OrbitRadii.xl),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tint, OrbitViewerColors.menu, OrbitViewerColors.chrome],
        ),
        border: Border.all(color: OrbitViewerColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.32),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.68,
            height: size * 0.68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: OrbitViewerColors.text.withOpacity(0.05),
              border: Border.all(
                color: OrbitViewerColors.text.withOpacity(0.12),
                width: 1.5,
              ),
            ),
          ),
          Container(
            width: size * 0.46,
            height: size * 0.46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: OrbitViewerColors.text.withOpacity(0.08),
            ),
          ),
          OrbitIcon(
            OrbitGlyph.musicNote,
            color: OrbitViewerColors.text,
            size: size * 0.26,
          ),
        ],
      ),
    );
  }

  Widget _audioTransportRow() {
    final l10n = context.l10n;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _overlayIconButton(
          tooltip: l10n.mediaBack10Seconds,
          glyph: OrbitGlyph.replay10,
          iconSize: 26,
          onPressed: () => _skipBy(const Duration(seconds: -10)),
        ),
        const SizedBox(width: OrbitSpacing.six),
        _audioPlayButton(),
        const SizedBox(width: OrbitSpacing.six),
        _overlayIconButton(
          tooltip: l10n.mediaForward10Seconds,
          glyph: OrbitGlyph.forward10,
          iconSize: 26,
          onPressed: () => _skipBy(const Duration(seconds: 10)),
        ),
      ],
    );
  }

  Widget _audioPlayButton() {
    final l10n = context.l10n;
    return ValueListenableBuilder<({bool playing, bool buffering})>(
      valueListenable: _transport,
      builder: (context, transport, _) {
        final tooltip = _completed
            ? l10n.mediaReplay
            : transport.playing
                ? l10n.transferPause
                : l10n.mediaPlay;
        final glyph = _completed
            ? OrbitGlyph.replay
            : transport.playing
                ? OrbitGlyph.pause
                : OrbitGlyph.play;
        return IconButton(
          key: const ValueKey('media-play'),
          tooltip: tooltip,
          onPressed: _completed ? _replay : _togglePlay,
          style: IconButton.styleFrom(
            backgroundColor: OrbitViewerColors.text,
            foregroundColor: OrbitViewerColors.menu,
            fixedSize: const Size.square(64),
            padding: EdgeInsets.zero,
            shape: const CircleBorder(),
          ),
          iconSize: 32,
          icon: OrbitIcon(glyph, size: 30, color: OrbitViewerColors.menu),
        );
      },
    );
  }

  Widget _audioUtilityRow(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(child: _speedMenu(context, onDark: true)),
        const SizedBox(width: OrbitSpacing.two),
        _overlayIconButton(
          key: const ValueKey('media-tracks'),
          tooltip: l10n.mediaTracksTitle,
          glyph: OrbitGlyph.subtitles,
          onPressed: () => unawaited(_showTracksSheet()),
        ),
        const SizedBox(width: OrbitSpacing.two),
        _overlayIconButton(
          key: const ValueKey('media-background'),
          tooltip: _backgroundActive
              ? l10n.mediaStopBackground
              : l10n.mediaPlayInBackground,
          glyph:
              _backgroundActive ? OrbitGlyph.stopCircle : OrbitGlyph.headphones,
          onPressed: () => unawaited(_toggleBackground()),
        ),
      ],
    );
  }

  Widget _seekBar(
    BuildContext context,
    OrbitPlayerState value,
    double? draft, {
    bool onDark = false,
    bool compact = false,
  }) {
    final maxMs = math.max(1, value.duration.inMilliseconds).toDouble();
    final canSeek = value.duration.inMilliseconds > 0;
    final position = _seekPosition(value, draft);
    final positionMs = position.inMilliseconds.toDouble().clamp(0.0, maxMs);
    final bufferedMs = math.max(
      positionMs,
      value.buffered.inMilliseconds.toDouble().clamp(0.0, maxMs),
    );
    final accent = onDark ? OrbitViewerColors.accent : OrbitColors.accent;
    final slider = Slider(
      key: const ValueKey('media-seek'),
      value: positionMs,
      secondaryTrackValue: bufferedMs,
      max: maxMs,
      onChanged: canSeek ? _onSeekChanged : null,
      onChangeEnd: canSeek ? _onSeekEnd : null,
      semanticFormatterCallback: (millis) =>
          _formatMediaTime(Duration(milliseconds: millis.round())),
    );
    if (onDark) {
      // On the picture: a thick rounded track, and a thumb only while the
      // bar is being dragged.
      final held = draft != null;
      final flush = _flow && widget.docked;
      return SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: held ? 8 : (flush ? 4 : 5),
          activeTrackColor: accent,
          inactiveTrackColor: OrbitViewerColors.textMuted.withOpacity(0.32),
          secondaryActiveTrackColor:
              OrbitViewerColors.textMuted.withOpacity(0.56),
          thumbColor: OrbitViewerColors.text,
          thumbShape: flush
              ? _FlushThumb(held ? 7 : 0)
              : RoundSliderThumbShape(
                  enabledThumbRadius: held ? 8 : 0,
                  elevation: 0,
                  pressedElevation: 0,
                ),
          overlayShape: flush
              ? SliderComponentShape.noOverlay
              : const RoundSliderOverlayShape(overlayRadius: 20),
          overlayColor: accent.withOpacity(0.18),
          trackShape: flush
              ? const RectangularSliderTrackShape()
              : const RoundedRectSliderTrackShape(),
        ),
        child: SizedBox(height: flush ? 24 : 32, child: slider),
      );
    }
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: compact ? 2.5 : 3,
        activeTrackColor: accent,
        inactiveTrackColor: OrbitColors.hairline,
        secondaryActiveTrackColor: accent.withOpacity(0.38),
        thumbColor: OrbitColors.accent,
        thumbShape: RoundSliderThumbShape(
          enabledThumbRadius: compact ? 5 : 6,
        ),
        overlayShape: RoundSliderOverlayShape(
          overlayRadius: compact ? 14 : 18,
        ),
        overlayColor: accent.withOpacity(0.16),
      ),
      child: compact ? SizedBox(height: 32, child: slider) : slider,
    );
  }

  Duration _seekPosition(OrbitPlayerState value, double? draft) {
    if (draft != null) return Duration(milliseconds: draft.round());
    final duration = value.duration;
    if (duration > Duration.zero && value.position > duration) {
      return duration;
    }
    return value.position;
  }

  Duration _clampDuration(Duration position, Duration duration) {
    if (position < Duration.zero) return Duration.zero;
    if (position > duration) return duration;
    return position;
  }
}

/// A seek handle that takes no room, so the bar reaches both edges.
class _FlushThumb extends RoundSliderThumbShape {
  const _FlushThumb(double radius)
      : super(enabledThumbRadius: radius, elevation: 0, pressedElevation: 0);

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => Size.zero;
}

/// Short one-shot fade/slide/scale for controls that appear on demand.
class _OneShotTransition extends StatelessWidget {
  const _OneShotTransition({
    required this.child,
    this.offset = Offset.zero,
    this.scale = 1.0,
  });

  final Widget child;
  final Offset offset;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final duration = orbitFade(context);
    if (duration == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) {
        var animated = child!;
        if (scale != 1.0) {
          animated = Transform.scale(
            scale: scale + (1 - scale) * t,
            child: animated,
          );
        }
        if (offset != Offset.zero) {
          animated = Transform.translate(
            offset: offset * (1 - t),
            child: animated,
          );
        }
        return Opacity(opacity: t, child: animated);
      },
    );
  }
}

String _formatMediaTime(Duration duration) {
  final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  String two(int value) => value.toString().padLeft(2, '0');
  return hours > 0
      ? '$hours:${two(minutes)}:${two(seconds)}'
      : '$minutes:${two(seconds)}';
}

/// One subtitle setting with a minus and a plus button.
class _SubtitleStepper extends StatelessWidget {
  const _SubtitleStepper({
    required this.id,
    required this.label,
    required this.value,
    required this.onStep,
  });

  final String id;
  final String label;
  final String value;
  final void Function(int by) onStep;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          key: ValueKey('media-subtitle-$id-less'),
          tooltip: l10n.mediaStepLess(label),
          icon: const Icon(Icons.remove_rounded),
          onPressed: () => onStep(-1),
        ),
        SizedBox(
          width: 64,
          child: Text(
            value,
            key: ValueKey('media-subtitle-$id-value'),
            textAlign: TextAlign.center,
          ),
        ),
        IconButton(
          key: ValueKey('media-subtitle-$id-more'),
          tooltip: l10n.mediaStepMore(label),
          icon: const Icon(Icons.add_rounded),
          onPressed: () => onStep(1),
        ),
      ],
    );
  }
}

/// What a picture's size is usually called.
abstract final class MediaViewQuality {
  static String? label(Size size) {
    final w = math.max(size.width, size.height);
    final h = math.min(size.width, size.height);
    if (w <= 0 || h <= 0) return null;
    if (w >= 3800 || h >= 2100) return '4K';
    if (w >= 2500 || h >= 1400) return 'QHD';
    if (w >= 1900 || h >= 1000) return 'FHD';
    if (w >= 1200 || h >= 700) return 'HD';
    return 'SD';
  }
}
