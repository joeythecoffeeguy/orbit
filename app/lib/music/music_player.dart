import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../media/channel_source.dart';
import '../vault/vault_service.dart';
import 'music_metadata.dart';
import 'music_models.dart';
import 'ytmusic.dart';

/// What the playback service reports.
sealed class MusicEvent {
  const MusicEvent();
}

class MusicState extends MusicEvent {
  const MusicState({
    required this.playing,
    required this.buffering,
    required this.position,
    required this.duration,
  });

  final bool playing;
  final bool buffering;
  final Duration position;
  final Duration duration;
}

/// The song played to its end.
class MusicEnded extends MusicEvent {
  const MusicEnded();
}

/// The song could not be played.
class MusicFailed extends MusicEvent {
  const MusicFailed({this.reason});

  /// The player's own word for what went wrong.
  final String? reason;
}

/// Next or previous was pressed on the lock screen, a headset or a watch.
class MusicSkip extends MusicEvent {
  const MusicSkip({required this.forward});

  final bool forward;
}

/// The service was shut down from outside the app.
class MusicStopped extends MusicEvent {
  const MusicStopped();
}

/// Plays one song at a time, with the screen on or off.
abstract class MusicEngine {
  set onEvent(void Function(MusicEvent event)? listener);

  /// False when playback could not be started.
  Future<bool> play({
    required String url,
    required String title,
    required String artist,
    String? artUrl,
  });

  Future<void> pause();
  Future<void> resume();
  Future<void> seek(Duration position);
  Future<void> stop();
}

/// The Android playback service, reached over a method channel.
class ServiceMusicEngine implements MusicEngine {
  ServiceMusicEngine() {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'event') return;
      final event = _parse(call.arguments);
      if (event != null) _listener?.call(event);
    });
  }

  static const _channel = MethodChannel('orbit/music');
  void Function(MusicEvent event)? _listener;

  @override
  set onEvent(void Function(MusicEvent event)? listener) =>
      _listener = listener;

  static MusicEvent? _parse(Object? raw) {
    if (raw is! Map) return null;
    int number(String key) => (raw[key] as num?)?.toInt() ?? 0;
    return switch (raw['type']) {
      'state' => MusicState(
          playing: raw['playing'] == true,
          buffering: raw['buffering'] == true,
          position: Duration(milliseconds: number('positionMs')),
          duration: Duration(milliseconds: number('durationMs')),
        ),
      'ended' => const MusicEnded(),
      'error' => MusicFailed(reason: raw['message'] as String?),
      'next' => const MusicSkip(forward: true),
      'previous' => const MusicSkip(forward: false),
      'stopped' => const MusicStopped(),
      _ => null,
    };
  }

  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> play({
    required String url,
    required String title,
    required String artist,
    String? artUrl,
  }) async =>
      await _invoke<bool>('play', {
        'url': url,
        'title': title,
        'artist': artist,
        'artUrl': artUrl,
      }) ??
      false;

  @override
  Future<void> pause() => _invoke<void>('pause');

  @override
  Future<void> resume() => _invoke<void>('resume');

  @override
  Future<void> seek(Duration position) =>
      _invoke<void>('seek', {'positionMs': position.inMilliseconds});

  @override
  Future<void> stop() => _invoke<void>('stop');
}

enum RepeatMode { off, all, one }

/// The queue and what is playing from it.
class MusicPlayer extends ChangeNotifier {
  MusicPlayer({required this.source, required this.engine, Random? random})
      : _random = random ?? Random() {
    engine.onEvent = _onEvent;
  }

  final MusicSource source;
  final MusicEngine engine;
  final Random _random;

  /// Finds the stream of a song that is not in Telegram.
  Future<MediaStreamHandle> Function(Track track)? openRemote;

  /// Told when a song that is not in Telegram stops part-way or will not
  /// start, before it is tried once more.
  void Function()? onRemoteFailed;

  /// Why the song could not be played, when the cause is known.
  String? failReason;

  /// The YouTube song already tried a second time.
  String? _retried;

  /// Told each time a song starts to play.
  void Function(Track track)? onStarted;

  List<Track> queue = const [];
  int index = -1;
  bool playing = false;
  bool buffering = false;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  bool shuffle = false;
  RepeatMode repeat = RepeatMode.off;

  /// The current song could not be played and nothing else could either.
  bool failed = false;

  MediaStreamHandle? _handle;
  int _generation = 0;
  int _failures = 0;
  bool _disposed = false;

  Track? get current =>
      index >= 0 && index < queue.length ? queue[index] : null;

  /// Plays [tracks] from [start], or in a random order when [shuffled].
  Future<void> playAll(
    List<Track> tracks, {
    int start = 0,
    bool shuffled = false,
  }) async {
    if (tracks.isEmpty) return;
    shuffle = shuffled;
    if (shuffled) {
      queue = [...tracks]..shuffle(_random);
      start = 0;
    } else {
      queue = [...tracks];
    }
    _failures = 0;
    await _start(start);
  }

  /// Mixes what comes after the current song, or leaves the order alone.
  void toggleShuffle() {
    shuffle = !shuffle;
    if (shuffle && index >= 0) {
      final rest = queue.sublist(index + 1)..shuffle(_random);
      queue = [...queue.sublist(0, index + 1), ...rest];
    }
    _notify();
  }

  void cycleRepeat() {
    repeat = RepeatMode.values[(repeat.index + 1) % RepeatMode.values.length];
    _notify();
  }

  Future<void> toggle() async {
    if (current == null) return;
    if (playing) {
      await engine.pause();
    } else if (failed) {
      await _start(index);
    } else {
      await engine.resume();
    }
  }

  Future<void> seek(Duration to) async {
    position = to;
    _notify();
    await engine.seek(to);
  }

  /// The next song, wrapping when repeating all. Stops at the end otherwise.
  Future<void> next() async {
    if (queue.isEmpty) return;
    if (index + 1 < queue.length) {
      await _start(index + 1);
    } else if (repeat == RepeatMode.all) {
      await _start(0);
    } else {
      await stop();
    }
  }

  /// Jumps to a song already in the queue.
  Future<void> playAt(int at) async {
    if (at < 0 || at >= queue.length) return;
    _failures = 0;
    await _start(at);
  }

  /// Restarts the song, or goes to the one before when it has just begun.
  Future<void> previous() async {
    if (current == null) return;
    if (position > const Duration(seconds: 3) || index == 0) {
      await seek(Duration.zero);
    } else {
      await _start(index - 1);
    }
  }

  Future<void> stop() async {
    _generation++;
    queue = const [];
    index = -1;
    playing = false;
    buffering = false;
    position = Duration.zero;
    duration = Duration.zero;
    failed = false;
    _notify();
    await engine.stop();
    await _release();
  }

  Future<void> _release() async {
    final handle = _handle;
    _handle = null;
    try {
      await handle?.stop();
    } on Object {
      // The loopback server may already be closed.
    }
  }

  Future<void> _start(int at) async {
    final generation = ++_generation;
    index = at;
    final track = queue[at];
    playing = false;
    buffering = true;
    failed = false;
    position = Duration.zero;
    duration = Duration(seconds: track.durationSeconds);
    _notify();
    await _release();
    try {
      final remote = openRemote;
      final handle = track.isRemote && remote != null
          ? await remote(track)
          : await source.openTrack(track);
      if (generation != _generation) {
        await handle.stop();
        return;
      }
      _handle = handle;
      final albumId = track.albumId;
      final art = track.art;
      final started = await engine.play(
        url: handle.url,
        title: track.title,
        artist: track.artist,
        artUrl: art != null
            ? Uri.file(art).toString()
            : track.cover.url ?? (albumId == null ? null : coverUrl(albumId)),
      );
      if (generation != _generation) return;
      if (started) {
        onStarted?.call(track);
      } else {
        await _skipBroken();
      }
    } on Object catch (error) {
      if (generation != _generation) return;
      failReason = error is YtMusicException ? error.reason : null;
      await _skipBroken();
    }
  }

  /// A song that will not play is skipped; three in a row means the fault is
  /// not the songs, so playback stops and says so.
  Future<void> _skipBroken() async {
    if (++_failures >= 3 || index + 1 >= queue.length) {
      playing = false;
      buffering = false;
      failed = true;
      _notify();
      return;
    }
    await _start(index + 1);
  }

  void _onEvent(MusicEvent event) {
    if (_disposed || current == null) return;
    switch (event) {
      case MusicState():
        playing = event.playing;
        buffering = event.buffering;
        position = event.position;
        if (event.duration > Duration.zero) duration = event.duration;
        if (event.playing) {
          _failures = 0;
          failReason = null;
          _retried = null;
        }
        _notify();
      case MusicEnded():
        if (repeat == RepeatMode.one) {
          unawaited(_start(index));
        } else {
          unawaited(next());
        }
      case MusicFailed(:final reason):
        final track = current!;
        failReason = reason;
        if (track.isRemote && _retried != track.id) {
          // YouTube may have stopped serving this visitor: ask again as a
          // new one, once.
          _retried = track.id;
          onRemoteFailed?.call();
          unawaited(_start(index));
        } else {
          unawaited(_skipBroken());
        }
      case MusicSkip(:final forward):
        unawaited(forward ? next() : previous());
      case MusicStopped():
        _generation++;
        queue = const [];
        index = -1;
        playing = false;
        buffering = false;
        _notify();
        unawaited(_release());
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    engine.onEvent = null;
    unawaited(engine.stop());
    unawaited(_release());
    super.dispose();
  }
}
