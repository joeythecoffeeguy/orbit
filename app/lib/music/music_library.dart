import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../db/database.dart';
import '../media/channel_source.dart';
import '../media/media_extras.dart';
import 'audio_tags.dart';
import 'music_metadata.dart';
import 'music_models.dart';
import 'playlist_import.dart';
import 'ytmusic.dart';

const _musicKey = 'media.music';
const _ytMusicKey = 'media.music.ytmusic';

/// Shows [text] in a notification that keeps the app working off screen;
/// null ends it.
typedef BackgroundHold = Future<void> Function(String? text);

Future<void> _noHold(String? text) async {}

String _plainProgress(int done, int total) => '$done / $total';

/// What a YouTube Music sync brought in.
typedef YtSyncResult = ({int playlists, int found, int total});

/// MusicBrainz asks for no more than one request a second.
const _lookupPause = Duration(milliseconds: 1100);

Future<void> _sleep(Duration time) => Future<void>.delayed(time);

/// Album names many artists share, which must not be merged into one album.
const _commonAlbumNames = {
  'greatest hits',
  'the greatest hits',
  'best of',
  'the best of',
  'the best',
  'hits',
  'singles',
  'live',
  'gold',
  'essentials',
  'the collection',
  'unknown album',
};

/// How many song files are read for their tags at once.
const _tagReaders = 8;

/// How many plays are remembered.
const _historyLimit = 300;

/// The music channels, their songs and the albums those were matched to.
class MusicLibrary extends ChangeNotifier {
  MusicLibrary({
    required OrbitDatabase db,
    required this.source,
    TextFetch fetch = httpText,
    Future<void> Function(Duration) wait = _sleep,
    Future<Directory> Function()? artDirectory,
    DateTime Function() now = DateTime.now,
    JsonPost post = httpJsonPost,
    BackgroundHold hold = _noHold,
    this.progressText = _plainProgress,
  })  : _db = db,
        _hold = hold,
        _post = post,
        _fetch = fetch,
        _wait = wait,
        _artDirectory = artDirectory,
        _now = now;

  final OrbitDatabase _db;
  final MusicSource source;
  final TextFetch _fetch;
  final Future<void> Function(Duration) _wait;

  /// Where covers taken from song files are kept; without it none are.
  final Future<Directory> Function()? _artDirectory;
  final DateTime Function() _now;
  final JsonPost _post;

  /// Words for the notification shown while song details are read.
  String Function(int done, int total) progressText;

  /// The YouTube cookies of a signed-in YouTube Music account.
  String? _ytCookies;
  bool get ytConnected => _ytCookies != null;
  bool ytSyncing = false;

  final List<MusicChannel> channels = [];
  List<Track> tracks = [];
  final Set<String> _liked = {};
  final List<Playlist> playlists = [];

  /// Songs streamed from YouTube Music, by [Track.id]. They fill synced
  /// playlists but are not part of the library's songs, albums or artists.
  final Map<String, Track> _remote = {};

  /// How often each song was played, by [Track.id].
  final Map<String, int> _plays = {};

  /// Songs as they were played, latest first.
  final List<String> _history = [];

  /// Songs whose files are being read for their tags: done and total.
  int tagsRead = 0;
  int tagsTotal = 0;
  Future<void>? _readingTags;

  bool busy = false;

  /// Telegram could not be read on the last refresh.
  bool problem = false;
  Future<void>? _loading;
  Future<void>? _lookingUp;
  bool _disposed = false;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final account = await _db.getSetting(_ytMusicKey);
    if (account != null && account.isNotEmpty) _ytCookies = account;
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
    playlists.addAll([
      for (final p in json['playlists'] as List? ?? const [])
        Playlist.fromJson(p as Map<String, dynamic>),
    ]);
    for (final entry in json['remote'] as List? ?? const []) {
      final track = Track.fromJson(entry as Map<String, dynamic>);
      _remote[track.id] = track;
    }
    _plays.addAll((json['plays'] as Map? ?? const {}).cast());
    _history.addAll((json['history'] as List? ?? const []).cast());
  }

  Future<void> _save() => _db.setSetting(
        _musicKey,
        jsonEncode({
          'channels': [for (final c in channels) c.toJson()],
          'tracks': [for (final t in tracks) t.toJson()],
          'liked': [..._liked],
          'playlists': [for (final p in playlists) p.toJson()],
          'remote': [for (final t in _remote.values) t.toJson()],
          'plays': _plays,
          'history': _history,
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
    for (final track in tracks) {
      final art = track.art;
      if (track.chatId != chatId || art == null) continue;
      try {
        await File(art).delete();
      } on FileSystemException {
        // Already gone.
      }
    }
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
    unawaited(readTags().then((_) => lookUpAlbums()));
  }

  /// Reads the tags and cover inside each song file not read yet. Only the
  /// part of the file that holds them is fetched. A file that cannot be read
  /// is left for the next refresh; several in a row stop the run.
  Future<void> readTags() =>
      _readingTags ??= _readTags().whenComplete(() => _readingTags = null);

  Future<void> _readTags() async {
    var failures = 0;
    tagsRead = 0;
    tagsTotal = tracks.where((t) => !t.tagged).length;
    if (tagsTotal == 0) return;
    _notify();
    Directory? directory;
    try {
      directory = await _artDirectory?.call();
      await directory?.create(recursive: true);
    } on Object {
      // Nowhere to keep covers; the tags are still worth reading.
      directory = null;
    }
    final waiting = [
      for (final track in tracks)
        if (!track.tagged) track,
    ];
    var next = 0;
    // Several files at a time: each costs a round trip to Telegram, and
    // most of the wait is the network.
    Future<void> worker() async {
      while (!_disposed && failures < 8 && next < waiting.length) {
        final track = waiting[next++];
        AudioTags? tags;
        String? art;
        try {
          tags = await source.readTags(track);
          final picture = tags?.picture;
          if (picture != null && directory != null) {
            final file =
                File('${directory.path}/${track.chatId}_${track.messageId}');
            await file.writeAsBytes(picture, flush: true);
            art = file.path;
          }
          failures = 0;
        } on Object {
          failures++;
          continue;
        }
        tagsRead++;
        // The list may have changed while the file was read.
        final at = tracks.indexWhere((t) => t.id == track.id);
        if (at < 0) continue;
        tracks[at] = tracks[at].withTags(
          title: tags?.title,
          artist: tags?.artist,
          album: tags?.album,
          year: tags?.year,
          art: art,
        );
        _holdBackground(progressText(tagsRead, tagsTotal));
        await _saveSometimes();
        _notifySoon();
      }
    }

    try {
      await Future.wait([for (var i = 0; i < _tagReaders; i++) worker()]);
    } finally {
      _releaseBackground();
      _notifyTimer?.cancel();
      _notifyTimer = null;
    }
    tagsTotal = 0;
    if (_disposed) return;
    await _save();
    _notify();
    // Real titles and artists are known now: match the YouTube Music
    // playlists against them again.
    final liked =
        playlists.where((p) => p.source == 'ytm:$ytMusicLikedId').firstOrNull;
    if (ytConnected && tagsRead > 0) {
      try {
        await syncYtMusic(likedName: liked?.name ?? 'Liked on YouTube Music');
      } on YtMusicException {
        // The Accounts screen says so when asked to sync.
      }
    }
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
          (t) =>
              !t.lookedUp &&
              t.album == null &&
              t.artist.isNotEmpty &&
              t.title.isNotEmpty,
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
        _touch();
        tracks[at] = tracks[at].withAlbum(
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
    _keepRemote(track);
    liked ? _liked.add(track.id) : _liked.remove(track.id);
    _notify();
    await _save();
  }

  static int _byTitle(Track a, Track b) =>
      a.title.toLowerCase().compareTo(b.title.toLowerCase());

  /// Every song, by title.
  List<Track> get songs => _songsCache ??= List.unmodifiable(
        // Lower-cased once, not on every comparison.
        ([
          for (final track in tracks)
            (key: track.title.toLowerCase(), track: track),
        ]..sort((a, b) => a.key.compareTo(b.key)))
            .map((entry) => entry.track),
      );

  /// Liked songs, by title.
  List<Track> get liked => [
        ...tracks.where((t) => _liked.contains(t.id)),
        ..._remote.values.where((t) => _liked.contains(t.id)),
      ]..sort(_byTitle);

  /// Songs newest first, as the channels posted them.
  List<Track> get recent => [...tracks]..sort((a, b) => b.date - a.date);

  /// Albums by name. Songs without a known album are in none.
  List<Album> get albums => _albumsCache ??= List.unmodifiable(_buildAlbums());

  List<Album> _buildAlbums() {
    final byKey = <String, List<Track>>{};
    for (final track in tracks) {
      final name = track.album?.toLowerCase();
      if (name == null) continue;
      final key = _commonAlbumNames.contains(name)
          ? '$name\n${track.artist.toLowerCase()}'
          : name;
      (byKey[key] ??= []).add(track);
    }
    return [
      for (final entry in byKey.entries)
        (
          id: entry.key,
          name: entry.value.first.album ?? '',
          artist: _mainArtist(entry.value),
          year: entry.value.map((t) => t.year).whereType<int>().firstOrNull,
          cover: Cover(
            file: entry.value.map((t) => t.art).whereType<String>().firstOrNull,
            albumId: entry.value
                .map((t) => t.albumId)
                .whereType<String>()
                .firstOrNull,
          ),
          tracks: entry.value..sort(_byTitle),
        ),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// The artist most of [songs] are by.
  static String _mainArtist(List<Track> songs) {
    final counts = <String, int>{};
    for (final song in songs) {
      counts[song.artist] = (counts[song.artist] ?? 0) + 1;
    }
    return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  /// Artists by name, the unknown artist last.
  List<Artist> get artists =>
      _artistsCache ??= List.unmodifiable(_buildArtists());

  List<Artist> _buildArtists() {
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
    // The text of every song is lower-cased once, not on every key press.
    final texts = _searchCache ??= [
      for (final track in songs)
        (
          text: '${track.title}\n${track.artist}\n${track.album ?? ''}'
              .toLowerCase(),
          track: track,
        ),
    ];
    return [
      for (final entry in texts)
        if (entry.text.contains(needle)) entry.track,
    ];
  }

  Track? _byId(String id) =>
      (_idsCache ??= {for (final track in tracks) track.id: track})[id] ??
      _remote[id];

  /// Keeps a YouTube song that is played, liked or put in a playlist.
  void _keepRemote(Track track) {
    if (track.isRemote) _remote[track.id] = track;
  }

  /// Drops YouTube songs nothing refers to any more.
  void _pruneRemote() {
    final used = {
      ..._history,
      ..._liked,
      for (final playlist in playlists) ...playlist.trackIds,
    };
    _remote.removeWhere((id, _) => !used.contains(id));
  }

  /// A YouTube song as a song that can be queued. The library's own copy
  /// is given when it has the song.
  Track fromYouTube(YtSong song) {
    final own = _matchOne(_titleIndex(), song.song);
    if (own != null) return own;
    final guess = song.song.guesses.first;
    return Track(
      chatId: 0,
      messageId: 0,
      fileName: '',
      title: guess.title,
      artist: guess.artist,
      size: 0,
      durationSeconds: song.seconds,
      tagged: true,
      lookedUp: true,
      videoId: song.videoId,
    );
  }

  /// Remembers that [track] was played, for Home.
  Future<void> recordPlay(Track track) async {
    _keepRemote(track);
    _plays[track.id] = (_plays[track.id] ?? 0) + 1;
    _history.insert(0, track.id);
    if (_history.length > _historyLimit) {
      _history.removeRange(_historyLimit, _history.length);
    }
    _notify();
    await _save();
  }

  /// The songs played last, each once, latest first.
  List<Track> get recentlyPlayed {
    final seen = <String>{};
    return [
      for (final id in _history)
        if (seen.add(id)) _byId(id),
    ].whereType<Track>().take(30).toList();
  }

  /// Songs ordered for a mix: liked and often played songs tend to come
  /// first, with chance deciding the rest. The same all day for one [salt].
  List<Track> _mix(int salt) => _mixCache[salt] ??= _buildMix(salt);

  List<Track> _buildMix(int salt) {
    final today = _now();
    final random =
        Random(today.year * 10000 + today.month * 100 + today.day + salt);
    final scored = [
      for (final track in songs)
        (
          track: track,
          score: random.nextDouble() * 4 +
              min(_plays[track.id] ?? 0, 6) +
              (_liked.contains(track.id) ? 3 : 0),
        ),
    ]..sort((a, b) => b.score.compareTo(a.score));
    return [for (final entry in scored) entry.track];
  }

  /// Up to thirty songs for today, leaning on favourites and history.
  List<Track> get dailyMix => _mix(0).take(30).toList();

  /// The whole library as one mix.
  List<Track> get yourMix => _mix(1);

  Future<Playlist> createPlaylist(String name, [List<Track>? songs]) async {
    final playlist = Playlist(
      id: 'p${_now().microsecondsSinceEpoch}',
      name: name,
      trackIds: [for (final song in songs ?? const <Track>[]) song.id],
    );
    playlists.add(playlist);
    _notify();
    await _save();
    return playlist;
  }

  Future<void> renamePlaylist(Playlist playlist, String name) async {
    playlist.name = name;
    _notify();
    await _save();
  }

  Future<void> deletePlaylist(Playlist playlist) async {
    playlists.remove(playlist);
    _notify();
    await _save();
  }

  /// Adds [track] to [playlist] unless it is already in it.
  Future<bool> addToPlaylist(Playlist playlist, Track track) async {
    if (playlist.trackIds.contains(track.id)) return false;
    _keepRemote(track);
    playlist.trackIds.add(track.id);
    _notify();
    await _save();
    return true;
  }

  Future<void> removeFromPlaylist(Playlist playlist, Track track) async {
    playlist.trackIds.remove(track.id);
    _notify();
    await _save();
  }

  Future<void> connectYtMusic(String cookies) async {
    await load();
    _ytCookies = cookies;
    await _db.setSetting(_ytMusicKey, cookies);
    _notify();
  }

  /// Forgets the sign-in and removes the playlists it brought.
  Future<void> disconnectYtMusic() async {
    _ytCookies = null;
    await _db.setSetting(_ytMusicKey, '');
    playlists.removeWhere((p) => p.source?.startsWith('ytm:') ?? false);
    _pruneRemote();
    _notify();
    await _save();
  }

  /// Brings the account's playlists and liked songs in as playlists of the
  /// songs the library has. A playlist synced before is updated in place;
  /// one deleted on YouTube Music is removed here.
  Future<YtSyncResult> syncYtMusic({required String likedName}) async {
    final cookies = _ytCookies;
    if (cookies == null) throw const YtMusicException(signedOut: true);
    if (ytSyncing) return (playlists: 0, found: 0, total: 0);
    ytSyncing = true;
    _notify();
    try {
      final client = YtMusicClient(cookies: cookies, post: _post, now: _now);
      final remote = [
        (id: ytMusicLikedId, name: likedName),
        ...await client.playlists(),
      ];
      var found = 0;
      var total = 0;
      final kept = <String>{};
      for (final entry in remote) {
        final songs = await client.songs(entry.id);
        // An empty liked list is not worth a playlist.
        if (songs.isEmpty && entry.id == ytMusicLikedId) continue;
        final source = 'ytm:${entry.id}';
        kept.add(source);
        total += songs.length;
        // A song the library has plays from Telegram; any other streams
        // from YouTube.
        final ids = <String>[];
        for (final song in songs) {
          final track = fromYouTube(song);
          if (!track.isRemote) {
            found++;
          } else if (song.videoId == null) {
            continue;
          } else {
            _remote[track.id] = track;
          }
          if (!ids.contains(track.id)) ids.add(track.id);
        }
        final existing = playlists.where((p) => p.source == source).firstOrNull;
        if (existing != null) {
          existing
            ..name = entry.name
            ..trackIds = ids
            ..total = songs.length;
        } else {
          playlists.add(
            Playlist(
              id: 'p${_now().microsecondsSinceEpoch}-${entry.id}',
              name: entry.name,
              trackIds: ids,
              source: source,
              total: songs.length,
            ),
          );
        }
      }
      playlists.removeWhere(
        (p) =>
            (p.source?.startsWith('ytm:') ?? false) && !kept.contains(p.source),
      );
      _pruneRemote();
      await _save();
      return (playlists: kept.length, found: found, total: total);
    } finally {
      ytSyncing = false;
      _notify();
    }
  }

  /// The songs of [playlist] still in the library, in its order.
  List<Track> tracksOf(Playlist playlist) =>
      playlist.trackIds.map(_byId).whereType<Track>().toList();

  /// The library's song for each song of a playlist from elsewhere, and the
  /// labels of those it does not have.
  ({List<Track> found, List<String> missing}) matchImported(
    List<ImportedSong> wanted,
  ) {
    final index = _titleIndex();
    final found = <Track>[];
    final missing = <String>[];
    for (final song in wanted) {
      final match = _matchOne(index, song);
      if (match == null) {
        missing.add(song.label);
      } else if (!found.contains(match)) {
        found.add(match);
      }
    }
    return (found: found, missing: missing);
  }

  /// The library's songs by the bare form of their title.
  Map<String, List<({Track track, String artist})>> _titleIndex() =>
      _indexCache ??= _buildTitleIndex();

  Map<String, List<({Track track, String artist})>> _buildTitleIndex() {
    final byTitle = <String, List<({Track track, String artist})>>{};
    for (final track in songs) {
      (byTitle[matchKey(track.title)] ??= [])
          .add((track: track, artist: matchKey(track.artist)));
    }
    return byTitle;
  }

  Track? _matchOne(
    Map<String, List<({Track track, String artist})>> index,
    ImportedSong song,
  ) {
    for (final guess in song.guesses) {
      final title = matchKey(guess.title);
      final same = title.isEmpty ? null : index[title];
      if (same == null) continue;
      final artist = matchKey(guess.artist);
      for (final entry in same) {
        if (artist.isEmpty ||
            entry.artist.isEmpty ||
            entry.artist.contains(artist) ||
            artist.contains(entry.artist)) {
          return entry.track;
        }
      }
    }
    return null;
  }

  List<Track>? _songsCache;
  List<({String text, Track track})>? _searchCache;
  List<Album>? _albumsCache;
  List<Artist>? _artistsCache;
  Map<String, Track>? _idsCache;
  Map<String, List<({Track track, String artist})>>? _indexCache;
  final Map<int, List<Track>> _mixCache = {};

  /// Forgets the lists worked out from the songs; they are rebuilt when
  /// next asked for.
  void _touch() {
    _songsCache = null;
    _searchCache = null;
    _albumsCache = null;
    _artistsCache = null;
    _idsCache = null;
    _indexCache = null;
    _mixCache.clear();
  }

  void _notify() {
    _touch();
    if (!_disposed) notifyListeners();
  }

  Timer? _notifyTimer;

  /// Tells the screens soon, but not for every single song: redrawing the
  /// library hundreds of times a minute makes the app stutter.
  void _notifySoon() {
    _touch();
    _notifyTimer ??= Timer(const Duration(milliseconds: 800), () {
      _notifyTimer = null;
      _notify();
    });
  }

  DateTime? _savedAt;

  /// Saves during long work, at most every ten seconds.
  Future<void> _saveSometimes() async {
    final now = DateTime.now();
    if (_savedAt != null && now.difference(_savedAt!).inSeconds < 10) return;
    _savedAt = now;
    await _save();
  }

  /// Keeps the app working while it is not on screen; replaced in tests.
  final BackgroundHold _hold;
  DateTime? _heldAt;

  void _holdBackground(String text) {
    final now = DateTime.now();
    if (_heldAt != null && now.difference(_heldAt!).inSeconds < 2) return;
    _heldAt = now;
    unawaited(_hold(text));
  }

  void _releaseBackground() {
    _heldAt = null;
    unawaited(_hold(null));
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
