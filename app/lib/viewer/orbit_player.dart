import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'media_tracks.dart';

const String orbitMedia3ChannelName = 'orbit/media3';

/// Redacts loopback URLs, tokens, and local paths from playback error text.
String sanitizeOrbitPlaybackError(String raw) {
  var text = raw.trim();
  String? errorCode;
  final codeMatch = RegExp(
    r'^([A-Z][A-Z0-9_]{3,}):\s*(.*)$',
    dotAll: true,
  ).firstMatch(text);
  if (codeMatch != null && codeMatch.group(1)!.startsWith('ERROR_CODE_')) {
    errorCode = codeMatch.group(1);
    text = codeMatch.group(2)!;
  }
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
  final cleaned = text.trim().isEmpty ? 'No further details.' : text.trim();
  return errorCode == null ? cleaned : '$errorCode: $cleaned';
}

/// Immutable playback state reported by the native Media3 player.
class OrbitPlayerState {
  const OrbitPlayerState({
    this.playing = false,
    this.playbackState = 0,
    this.isBuffering = false,
    this.ended = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.buffered = Duration.zero,
    this.speed = 1.0,
    this.videoWidth = 0,
    this.videoHeight = 0,
    this.pip = false,
    this.error,
    this.cues = const [],
    this.tracks = MediaTracks.empty,
  });

  final bool playing;

  /// Raw ExoPlayer `Player.STATE_*` value.
  final int playbackState;
  final bool isBuffering;
  final bool ended;
  final Duration position;
  final Duration duration;
  final Duration buffered;
  final double speed;
  final int videoWidth;
  final int videoHeight;
  final bool pip;
  final String? error;
  final List<String> cues;
  final MediaTracks tracks;

  bool get buffering => isBuffering;
  bool get isEnded => ended;
  bool get hasError => error != null && error!.isNotEmpty;
  bool get hasVideo => videoWidth > 0 && videoHeight > 0;
  double get aspectRatio => hasVideo ? videoWidth / videoHeight : 16.0 / 9.0;
  List<MediaTrack> get audioTracks => tracks.audioTracks;
  List<MediaTrack> get subtitleTracks => tracks.subtitleTracks;
  MediaTrackSelection? get selectedAudio => tracks.selectedAudio;
  MediaTrackSelection? get selectedText => tracks.selectedText;

  OrbitPlayerState withError(String? message) {
    return OrbitPlayerState(
      playing: playing,
      playbackState: playbackState,
      isBuffering: isBuffering,
      ended: ended,
      position: position,
      duration: duration,
      buffered: buffered,
      speed: speed,
      videoWidth: videoWidth,
      videoHeight: videoHeight,
      pip: pip,
      error: message,
      cues: cues,
      tracks: tracks,
    );
  }

  factory OrbitPlayerState.fromEvent(Map<Object?, Object?> raw) {
    final playbackState = _asInt(raw['playbackState']) ?? 0;
    final rawBuffering = raw['isBuffering'];
    final rawEnded = raw['ended'];
    final rawError = raw['error'];
    final errorText = rawError is String && rawError.trim().isNotEmpty
        ? sanitizeOrbitPlaybackError(rawError)
        : null;
    return OrbitPlayerState(
      playing: raw['playing'] == true,
      playbackState: playbackState,
      isBuffering: rawBuffering is bool ? rawBuffering : playbackState == 2,
      ended: rawEnded is bool ? rawEnded : playbackState == 4,
      position: _durationFromMs(raw['positionMs']),
      duration: _durationFromMs(raw['durationMs']),
      buffered: _durationFromMs(raw['bufferedMs']),
      speed: _asDouble(raw['speed']) ?? 1.0,
      videoWidth: _nonNegative(_asInt(raw['videoWidth'])),
      videoHeight: _nonNegative(_asInt(raw['videoHeight'])),
      pip: raw['pip'] == true,
      error: errorText,
      cues: _parseCues(raw['cues']),
      tracks: MediaTracks.fromMap(raw),
    );
  }
}

/// Flutter texture view backed by the native Media3 player surface.
class OrbitVideoSurface extends StatelessWidget {
  const OrbitVideoSurface({
    super.key,
    required this.textureId,
    this.aspectRatio,
  });

  final int textureId;
  final double? aspectRatio;

  @override
  Widget build(BuildContext context) {
    final texture = Texture(
      textureId: textureId,
      filterQuality: FilterQuality.medium,
    );
    final ratio = aspectRatio;
    if (ratio == null || !ratio.isFinite || ratio <= 0) return texture;
    return AspectRatio(aspectRatio: ratio, child: texture);
  }
}

/// Dart controller for the Android Media3 playback channel.
///
/// On non-Android platforms (and when the native plugin is missing) every
/// operation is a safe no-op and [available] stays false.
class OrbitMedia3Player extends ChangeNotifier {
  OrbitMedia3Player({MethodChannel? channel, bool? isAndroid})
      : _channel = channel ?? const MethodChannel(orbitMedia3ChannelName),
        _isAndroid = isAndroid ?? Platform.isAndroid {
    if (_isAndroid) {
      _channel.setMethodCallHandler(_handleNativeCall);
      _handlerRegistered = true;
    }
  }

  static const double minSpeed = 0.25;
  static const double maxSpeed = 4.0;

  final MethodChannel _channel;
  final bool _isAndroid;
  bool _handlerRegistered = false;
  bool _disposed = false;
  bool _available = false;
  int? _textureId;
  OrbitPlayerState _state = const OrbitPlayerState();

  int? get textureId => _textureId;
  bool get available => _available;
  OrbitPlayerState get state => _state;

  Map<String, Object?>? _options;

  /// Choices that take effect when the player is created.
  void configure({
    required int buffer,
    required String audioLanguage,
    required String subtitleLanguage,
  }) =>
      _options = {
        'buffer': buffer,
        'audioLanguage': audioLanguage,
        'subtitleLanguage': subtitleLanguage,
      };

  Future<int?> create() async {
    if (!_isAndroid || _disposed) return null;
    if (_available && _textureId != null) return _textureId;
    final id = await _invoke<int>('create', _options);
    if (id == null || _disposed) return null;
    _textureId = id;
    _available = true;
    notifyListeners();
    return id;
  }

  Future<bool> open(
    String url, {
    Duration startPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    if (url.trim().isEmpty) {
      throw ArgumentError.value(url, 'url', 'must not be empty');
    }
    if (startPosition.isNegative) {
      throw ArgumentError.value(
        startPosition,
        'startPosition',
        'must not be negative',
      );
    }
    final ok = await _invoke<bool>('open', <String, Object?>{
      'url': url,
      'startPositionMs': startPosition.inMilliseconds,
      'autoPlay': autoPlay,
    });
    return ok ?? false;
  }

  Future<bool> play() async => (await _invoke<bool>('play')) ?? false;

  Future<bool> pause() async => (await _invoke<bool>('pause')) ?? false;

  Future<bool> seekTo(Duration position) async {
    if (position.isNegative) {
      throw ArgumentError.value(
        position,
        'position',
        'must not be negative',
      );
    }
    final ok = await _invoke<bool>('seekTo', <String, Object?>{
      'ms': position.inMilliseconds,
    });
    return ok ?? false;
  }

  Future<bool> setSpeed(double speed) async {
    if (!speed.isFinite || speed < minSpeed || speed > maxSpeed) {
      throw ArgumentError.value(
        speed,
        'speed',
        'must be between $minSpeed and $maxSpeed',
      );
    }
    final ok = await _invoke<bool>('setSpeed', <String, Object?>{
      'speed': speed,
    });
    return ok ?? false;
  }

  Future<bool> setVolume(double volume) async {
    if (!volume.isFinite || volume < 0.0 || volume > 1.0) {
      throw ArgumentError.value(
        volume,
        'volume',
        'must be between 0.0 and 1.0',
      );
    }
    final ok = await _invoke<bool>('setVolume', <String, Object?>{
      'volume': volume,
    });
    return ok ?? false;
  }

  Future<MediaTracks> getTracks() async {
    final result = await _invoke<dynamic>('getTracks');
    if (result is Map) {
      return MediaTracks.fromMap(Map<Object?, Object?>.from(result));
    }
    return MediaTracks.empty;
  }

  Future<bool> selectAudioTrack(MediaTrack track) {
    return _selectTrack('audio', track.groupIndex, track.trackIndex);
  }

  Future<bool> selectSubtitleTrack(MediaTrack? track) {
    if (track != null) {
      return _selectTrack('text', track.groupIndex, track.trackIndex);
    }
    final groupIndex = _state.selectedText?.groupIndex ??
        (_state.subtitleTracks.isEmpty
            ? 0
            : _state.subtitleTracks.first.groupIndex);
    return _selectTrack('text', groupIndex, null);
  }

  Future<bool> setTextEnabled(bool enabled) async {
    final ok = await _invoke<bool>('setTextEnabled', <String, Object?>{
      'enabled': enabled,
    });
    return ok ?? false;
  }

  /// Shows subtitles later than the picture, or earlier when negative.
  Future<bool> setSubtitleDelay(Duration delay) async {
    final ok = await _invoke<bool>('setSubtitleDelay', <String, Object?>{
      'ms': delay.inMilliseconds,
    });
    return ok ?? false;
  }

  /// Plays the sound later than the picture, or earlier when negative.
  Future<bool> setAudioDelay(Duration delay) async {
    final ok = await _invoke<bool>('setAudioDelay', <String, Object?>{
      'ms': delay.inMilliseconds,
    });
    return ok ?? false;
  }

  Future<bool> toggleSubtitles() async {
    if (_state.selectedText != null) {
      return selectSubtitleTrack(null);
    }
    if (_state.subtitleTracks.isEmpty) return false;
    return selectSubtitleTrack(_state.subtitleTracks.first);
  }

  Future<bool> enterPip() async => (await _invoke<bool>('enterPip')) ?? false;

  /// Shrinks a playing video to a small window when the app is left.
  Future<void> setAutoPip(bool on) async {
    await _invoke<bool>('setAutoPip', {'on': on});
  }

  /// Jumps over silent stretches of the sound.
  Future<void> setSkipSilence(bool on) async {
    await _invoke<bool>('setSkipSilence', {'on': on});
  }

  /// Makes the sound louder by [db] decibels; 0 turns the boost off.
  Future<void> setBoost(int db) async {
    await _invoke<bool>('setBoost', {'db': db});
  }

  /// Keeps loud and quiet moments closer together.
  Future<void> setStableVolume(bool on) async {
    await _invoke<bool>('setStable', {'on': on});
  }

  /// Saves the picture showing now to the phone's Pictures folder.
  Future<bool> saveFrame() async => (await _invoke<bool>('saveFrame')) ?? false;

  /// A small picture of the video near [at], or null when none can be read
  /// right now.
  Future<Uint8List?> previewFrame(Duration at) =>
      _invoke<Uint8List>('previewFrame', {'ms': at.inMilliseconds});

  /// The sound presets this phone offers, by name.
  Future<List<String>> equalizerPresets() async {
    final found = await _invoke<List<Object?>>('eqPresets');
    return [for (final name in found ?? const <Object?>[]) '$name'];
  }

  /// Uses one of [equalizerPresets]; -1 turns the equalizer off.
  Future<void> setEqualizer(int preset) async {
    await _invoke<bool>('setEq', {'preset': preset});
  }

  Future<bool> isInPip() async {
    final result = await _invoke<bool>('isInPip');
    return result ?? _state.pip;
  }

  Future<bool> startBackground() async {
    return (await _invoke<bool>('startBackground')) ?? false;
  }

  Future<bool> stopBackground() async {
    return (await _invoke<bool>('stopBackground')) ?? false;
  }

  Future<bool> _selectTrack(
    String type,
    int groupIndex,
    int? trackIndex,
  ) async {
    final ok = await _invoke<bool>('selectTrack', <String, Object?>{
      'type': type,
      'groupIndex': groupIndex,
      'trackIndex': trackIndex,
    });
    return ok ?? false;
  }

  Future<void> release() async {
    if (_disposed) return;
    final hadPlayer = _available || _textureId != null;
    _textureId = null;
    _available = false;
    _state = const OrbitPlayerState();
    if (_isAndroid && hadPlayer) {
      try {
        await _channel.invokeMethod<void>('release');
      } on MissingPluginException {
        // Native side is already gone.
      } on PlatformException {
        // Release is best effort during teardown.
      }
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    final hadPlayer = _available || _textureId != null;
    _disposed = true;
    _textureId = null;
    _available = false;
    if (_isAndroid && hadPlayer) {
      unawaited(
        _channel.invokeMethod<void>('release').catchError((Object _) {}),
      );
    }
    if (_handlerRegistered) {
      _channel.setMethodCallHandler(null);
      _handlerRegistered = false;
    }
    super.dispose();
  }

  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    if (!_isAndroid || _disposed) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      _markUnavailable();
      return null;
    } on PlatformException catch (error) {
      _handlePlatformException(error);
      return null;
    }
  }

  Future<Object?> _handleNativeCall(MethodCall call) async {
    if (_disposed || call.method != 'onMediaEvent') return null;
    final arguments = call.arguments;
    if (arguments is Map<Object?, Object?>) {
      final next = _stateFromEvent(arguments, _state);
      if (_statesEqual(next, _state)) return null;
      _state = next;
      notifyListeners();
    }
    return null;
  }

  void _markUnavailable() {
    if (_disposed) return;
    final changed = _available || _textureId != null;
    _available = false;
    _textureId = null;
    if (changed) notifyListeners();
  }

  void _handlePlatformException(PlatformException error) {
    if (_disposed) return;
    final parts = <String>[
      if (error.code.isNotEmpty) error.code,
      if (error.message != null && error.message!.isNotEmpty) error.message!,
    ];
    final raw = parts.isEmpty ? 'Playback request failed.' : parts.join(': ');
    _state = _state.withError(sanitizeOrbitPlaybackError(raw));
    notifyListeners();
  }
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num && value.isFinite) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? _asDouble(Object? value) {
  if (value is num) {
    final converted = value.toDouble();
    return converted.isFinite ? converted : null;
  }
  if (value is String) {
    final converted = double.tryParse(value);
    return converted != null && converted.isFinite ? converted : null;
  }
  return null;
}

int _nonNegative(int? value) => value == null || value < 0 ? 0 : value;

Duration _durationFromMs(Object? value) {
  final ms = _asInt(value);
  if (ms == null || ms <= 0) return Duration.zero;
  return Duration(milliseconds: ms);
}

List<String> _parseCues(Object? value) {
  if (value is! List || value.isEmpty) return const [];
  List<String>? cues;
  for (final entry in value) {
    if (entry is! String) continue;
    final text = entry.trim();
    if (text.isNotEmpty) {
      (cues ??= <String>[]).add(text);
    }
  }
  return cues == null ? const [] : List.unmodifiable(cues);
}

OrbitPlayerState _stateFromEvent(
  Map<Object?, Object?> raw,
  OrbitPlayerState previous,
) {
  final playbackState = _asInt(raw['playbackState']) ?? 0;
  final rawBuffering = raw['isBuffering'];
  final rawEnded = raw['ended'];
  final rawError = raw['error'];
  final errorText = rawError is String && rawError.trim().isNotEmpty
      ? sanitizeOrbitPlaybackError(rawError)
      : null;
  final cues = _cuesMatch(raw['cues'], previous.cues)
      ? previous.cues
      : _parseCues(raw['cues']);
  final tracks = _tracksMatch(raw, previous.tracks)
      ? previous.tracks
      : MediaTracks.fromMap(raw);
  return OrbitPlayerState(
    playing: raw['playing'] == true,
    playbackState: playbackState,
    isBuffering: rawBuffering is bool ? rawBuffering : playbackState == 2,
    ended: rawEnded is bool ? rawEnded : playbackState == 4,
    position: _durationFromMs(raw['positionMs']),
    duration: _durationFromMs(raw['durationMs']),
    buffered: _durationFromMs(raw['bufferedMs']),
    speed: _asDouble(raw['speed']) ?? 1.0,
    videoWidth: _nonNegative(_asInt(raw['videoWidth'])),
    videoHeight: _nonNegative(_asInt(raw['videoHeight'])),
    pip: raw['pip'] == true,
    error: errorText,
    cues: cues,
    tracks: tracks,
  );
}

bool _statesEqual(OrbitPlayerState a, OrbitPlayerState b) {
  return a.playing == b.playing &&
      a.playbackState == b.playbackState &&
      a.isBuffering == b.isBuffering &&
      a.ended == b.ended &&
      a.position == b.position &&
      a.duration == b.duration &&
      a.buffered == b.buffered &&
      a.speed == b.speed &&
      a.videoWidth == b.videoWidth &&
      a.videoHeight == b.videoHeight &&
      a.pip == b.pip &&
      a.error == b.error &&
      identical(a.cues, b.cues) &&
      identical(a.tracks, b.tracks);
}

bool _cuesMatch(Object? raw, List<String> previous) {
  if (raw is! List) return previous.isEmpty;
  if (raw.isEmpty) return previous.isEmpty;
  var index = 0;
  for (final entry in raw) {
    if (entry is! String) continue;
    final text = entry.trim();
    if (text.isEmpty) continue;
    if (index >= previous.length || previous[index] != text) return false;
    index++;
  }
  return index == previous.length;
}

bool _tracksMatch(Map<Object?, Object?> raw, MediaTracks previous) {
  if (!_trackListMatches(raw['audioTracks'], previous.audioTracks)) {
    return false;
  }
  if (!_trackListMatches(raw['subtitleTracks'], previous.subtitleTracks)) {
    return false;
  }
  final expectedAudio = MediaTrackSelection.tryParse(raw['selectedAudio']) ??
      _firstSelected(previous.audioTracks);
  if (expectedAudio != previous.selectedAudio) return false;
  final expectedText = MediaTrackSelection.tryParse(raw['selectedText']) ??
      _firstSelected(previous.subtitleTracks);
  return expectedText == previous.selectedText;
}

bool _trackListMatches(Object? raw, List<MediaTrack> previous) {
  if (raw is! List) return previous.isEmpty;
  if (raw.length != previous.length) return false;
  for (var i = 0; i < raw.length; i++) {
    final entry = raw[i];
    if (entry is! Map) return false;
    final track = previous[i];
    if ((_asInt(entry['index']) ?? 0) != track.index ||
        (_asInt(entry['groupIndex']) ?? 0) != track.groupIndex ||
        (_asInt(entry['trackIndex']) ?? 0) != track.trackIndex ||
        _readTrackString(entry['language']) != track.language ||
        _readTrackString(entry['label']) != track.label ||
        _readTrackString(entry['codec']) != track.codec ||
        (entry['selected'] == true) != track.selected) {
      return false;
    }
  }
  return true;
}

MediaTrackSelection? _firstSelected(List<MediaTrack> tracks) {
  for (final track in tracks) {
    if (track.selected) {
      return MediaTrackSelection(
        groupIndex: track.groupIndex,
        trackIndex: track.trackIndex,
      );
    }
  }
  return null;
}

String? _readTrackString(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
