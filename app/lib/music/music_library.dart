import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../db/database.dart';
import '../media/channel_source.dart';
import '../media/media_extras.dart';
import 'music_metadata.dart';
import 'music_models.dart';

const _musicKey = 'media.music';

/// MusicBrainz asks for no more than one request a second.
const _lookupPause = Duration(milliseconds: 1100);

Future<void> _sleep(Duration time) => Future<void>.delayed(time);

/// The music channels, their songs and the albums those were matched to.
class MusicLibrary extends ChangeNotifier {
  MusicLibrary({
    required OrbitDatabase db,
    required this.source,
    TextFetch fetch = httpText,
    Future<void> Function(Duration) wait = _sleep,
  })  : _db = db,
        _fetch = fetch,
        _wait = wait;

  final OrbitDatabase _db;
  final MusicSource source;
  final TextFetch _fetch;
  final Future<void> Function(Duration) _wait;

  final List<MusicChannel> channels = [];
  List<Track> tracks = [];
  final Set<String> _liked = {};

  bool busy = false;

  /// Telegram could not be read on the last refresh.
  bool problem = false;
  Future<void>? _loading;
  Future<void>? _lookingUp;
  bool _disposed = false;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final raw = await _db.getSetting(_musicKey);
    if (raw == null) return;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    channels.addAll([
      for (final c in json['channels'] as List)
        MusicChannel.fromJson(c as Map<String, dynamic>),
    ]);
    tracks = [
      for (final t in json['tracks'] as List)
        Track.fromJson(t as Map<String, dynamic>),
    ];
    _liked.addAll((json['liked'] as List? ?? const []).cast());
  }

  Future<void> _save() => _db.setSetting(
        _musicKey,
        jsonEncode({
          'channels': [for (final c in channels) c.toJson()],
          'tracks': [for (final t in tracks) t.toJson()],
          'liked': [..._liked],
        }),
      );

  Future<void> addChannel(MusicChannel channel) async {
    await load();
    channels
      ..removeWhere((c) => c.chatId == channel.chatId)
      ..add(channel);
    await _save();
    await refresh();
  }

  Future<void> removeChannel(int chatId) async {
    channels.removeWhere((c) => c.chatId == chatId);
    tracks = tracks.where((t) => t.chatId != chatId).toList();
    await _save();
    _notify();
  }

  /// Re-reads every channel, then looks up albums for the new songs.
  Future<void> refresh() async {
    await load();
    if (busy) return;
    busy = true;
    problem = false;
    _notify();
    try {
      for (final channel in [...channels]) {
        try {
          final fresh = await source.fetchTracks(
            channel.chatId,
            username: channel.username,
          );
          final known = {for (final t in tracks) t.id: t};
          tracks = [
            ...tracks.where((t) => t.chatId != channel.chatId),
            for (final track in fresh) known[track.id] ?? track,
          ];
        } on Object {
          // Keep what was read before; the other channels still sync.
          problem = true;
        }
      }
      // A channel removed while this was running must not come back.
      final kept = {for (final c in channels) c.chatId};
      tracks = tracks.where((t) => kept.contains(t.chatId)).toList();
    } finally {
      busy = false;
      await _save();
      _notify();
    }
    unawaited(lookUpAlbums());
  }

  /// Asks MusicBrainz for the album of each song not asked about yet, one a
  /// second. Runs once at a time and stops quietly when the service is busy;
  /// the next refresh picks up where it stopped.
  Future<void> lookUpAlbums() =>
      _lookingUp ??= _lookUp().whenComplete(() => _lookingUp = null);

  Future<void> _lookUp() async {
    final answers = <String, AlbumMatch?>{};
    var unsaved = 0;
    try {
      while (!_disposed) {
        final index = tracks.indexWhere(
          (t) => !t.lookedUp && t.artist.isNotEmpty && t.title.isNotEmpty,
        );
        if (index < 0) break;
        final track = tracks[index];
        final key = '${track.artist}\n${track.title}'.toLowerCase();
        if (!answers.containsKey(key)) {
          answers[key] = parseAlbumMatch(
            await _fetch(albumLookupUrl(track.artist, track.title)),
          );
          await _wait(_lookupPause);
        }
        final match = answers[key];
        // The list may have changed while waiting.
        final at = tracks.indexWhere((t) => t.id == track.id);
        if (at < 0) continue;
        tracks[at] = track.withAlbum(
          album: match?.album,
          albumId: match?.albumId,
          year: match?.year,
        );
        if (++unsaved >= 20) {
          unsaved = 0;
          await _save();
          _notify();
        }
      }
    } on Object {
      // Offline or asked to slow down; try again on the next refresh.
    }
    if (_disposed) return;
    await _save();
    _notify();
  }

  bool isLiked(Track track) => _liked.contains(track.id);

  Future<void> setLiked(Track track, bool liked) async {
    liked ? _liked.add(track.id) : _liked.remove(track.id);
    _notify();
    await _save();
  }

  static int _byTitle(Track a, Track b) =>
      a.title.toLowerCase().compareTo(b.title.toLowerCase());

  /// Every song, by title.
  List<Track> get songs => [...tracks]..sort(_byTitle);

  /// Liked songs, by title.
  List<Track> get liked =>
      [...tracks.where((t) => _liked.contains(t.id))]..sort(_byTitle);

  /// Songs newest first, as the channels posted them.
  List<Track> get recent => [...tracks]..sort((a, b) => b.date - a.date);

  /// Albums by name. Songs without a known album are in none.
  List<Album> get albums {
    final byId = <String, List<Track>>{};
    for (final track in tracks) {
      final id = track.albumId;
      if (id != null) (byId[id] ??= []).add(track);
    }
    return [
      for (final entry in byId.entries)
        (
          id: entry.key,
          name: entry.value.first.album ?? '',
          artist: entry.value.first.artist,
          year: entry.value.first.year,
          tracks: entry.value..sort(_byTitle),
        ),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Artists by name, the unknown artist last.
  List<Artist> get artists {
    final byName = <String, List<Track>>{};
    final spelled = <String, String>{};
    for (final track in tracks) {
      final key = track.artist.toLowerCase();
      spelled.putIfAbsent(key, () => track.artist);
      (byName[key] ??= []).add(track);
    }
    final keys = byName.keys.toList()
      ..sort((a, b) {
        if (a.isEmpty != b.isEmpty) return a.isEmpty ? 1 : -1;
        return a.compareTo(b);
      });
    return [
      for (final key in keys)
        (name: spelled[key]!, tracks: byName[key]!..sort(_byTitle)),
    ];
  }

  /// Songs whose title, artist or album contains [query].
  List<Track> search(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return songs;
    return [
      for (final track in songs)
        if (track.title.toLowerCase().contains(needle) ||
            track.artist.toLowerCase().contains(needle) ||
            (track.album ?? '').toLowerCase().contains(needle))
          track,
    ];
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
