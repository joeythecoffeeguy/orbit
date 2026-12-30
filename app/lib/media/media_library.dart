import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../db/database.dart';
import 'channel_source.dart';
import 'mdblist.dart';
import 'media_extras.dart';
import 'media_models.dart';
import 'simkl.dart';
import 'trakt.dart';
import 'title_parser.dart';
import 'tmdb_client.dart';

enum DiscoverRow {
  trendingMovies,
  trendingSeries,
  popularMovies,
  popularSeries
}

enum MediaProblem { noToken, badToken, offline, telegram }

/// A saved position in one item.
typedef Resume = ({MediaItem item, int positionMs, int updatedAt});

/// The id of the profile every library starts with.
const mainProfile = 'main';

/// Someone who watches here, with marks of their own.
class MediaProfile {
  const MediaProfile({required this.id, required this.name, this.pin});

  final String id;

  /// Empty for the main profile, which the screens name themselves.
  final String name;

  /// A hash of the PIN, when one is set.
  final String? pin;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        if (pin != null) 'pin': pin,
      };

  static MediaProfile fromJson(Map<String, dynamic> json) => MediaProfile(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        pin: json['pin'] as String?,
      );
}

/// The chat id of an entry that stands for an add-on stream.
const addonChat = 0;

/// The share of a video after which it counts as watched.
const watchedAt = 0.9;

const _libraryKey = 'media.library';
const _tokenKey = 'media.tmdbToken';
const _buildToken = String.fromEnvironment('TMDB_TOKEN');

/// The channels, their videos and the titles they matched.
class MediaLibrary extends ChangeNotifier {
  MediaLibrary({
    required OrbitDatabase db,
    required this.source,
    TmdbClient Function(String token)? tmdb,
    SimklSync? simkl,
    TraktSync? trakt,
    MdbListSync? mdblist,
  })  : _db = db,
        mdblist = mdblist ?? MdbListSync(db: db),
        simkl = simkl ?? SimklSync(db: db),
        trakt = trakt ?? TraktSync(db: db),
        _tmdbFactory = tmdb ?? ((token) => TmdbClient(token: token));

  final OrbitDatabase _db;
  final MediaChannelSource source;
  final SimklSync simkl;
  final TraktSync trakt;
  final MdbListSync mdblist;
  final TmdbClient Function(String token) _tmdbFactory;

  final List<MediaChannel> channels = [];
  List<MediaItem> items = [];
  final Map<String, TitleInfo> titles = {};
  final Map<DiscoverRow, List<String>> rows = {};

  /// A position of zero is the next episode of a show, not yet started.
  List<Resume> continueWatching = [];

  /// [watchKey] of everything watched, with when.
  final Map<String, int> _watched = {};
  String _token = _buildToken;
  MediaProblem? problem;
  bool busy = false;
  Future<void>? _loading;
  bool _disposed = false;

  bool get hasToken => _token.isNotEmpty;

  TmdbClient? get tmdb => hasToken ? _tmdbFactory(_token) : null;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final token = await _db.getSetting(_tokenKey);
    if (token != null && token.isNotEmpty) _token = token;
    final raw = await _db.getSetting(_libraryKey);
    if (raw != null) {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      channels.addAll([
        for (final c in json['channels'] as List)
          MediaChannel.fromJson(c as Map<String, dynamic>),
      ]);
      items = [
        for (final i in json['items'] as List)
          MediaItem.fromJson(i as Map<String, dynamic>),
      ];
      for (final t in json['titles'] as List) {
        final title = TitleInfo.fromJson(t as Map<String, dynamic>);
        titles[title.key] = title;
      }
      (json['rows'] as Map<String, dynamic>).forEach((name, keys) {
        rows[DiscoverRow.values.byName(name)] = (keys as List).cast<String>();
      });
      _watched.addAll(
        (json['watched'] as Map<String, dynamic>? ?? const {}).cast(),
      );
      _watchlist.addAll((json['watchlist'] as List? ?? const []).cast());
      _addonPlays.addAll(
        (json['addonPlays'] as Map<String, dynamic>? ?? const {}).cast(),
      );
      for (final raw in json['profiles'] as List? ?? const []) {
        _profiles.add(MediaProfile.fromJson((raw as Map).cast()));
      }
      (json['profileStates'] as Map<String, dynamic>? ?? const {})
          .forEach((id, state) => _stash[id] = (state as Map).cast());
      final active = json['activeProfile'] as String?;
      if (active != null &&
          active != mainProfile &&
          _profiles.any((p) => p.id == active)) {
        // The top level holds the main profile's marks; swap them out.
        _stash[mainProfile] = _state();
        _take(_stash.remove(active) ?? const {});
        _active = active;
      }
    }
    await reloadPositions();
  }

  Future<void> _save() => _db.setSetting(
        _libraryKey,
        jsonEncode({
          'channels': [for (final c in channels) c.toJson()],
          'items': [for (final i in items) i.toJson()],
          'titles': [for (final t in titles.values) t.toJson()],
          'rows': {for (final e in rows.entries) e.key.name: e.value},
          // The top level is always the main profile, as before profiles.
          ...(_active == mainProfile ? _state() : _stash[mainProfile]!),
          'profiles': [for (final p in _profiles) p.toJson()],
          'profileStates': {
            for (final entry in _stash.entries)
              if (entry.key != mainProfile) entry.key: entry.value,
            if (_active != mainProfile) _active: _state(),
          },
          'activeProfile': _active,
        }),
      );

  Future<void> setToken(String token) async {
    _token = token.trim();
    await _db.setSetting(_tokenKey, _token);
    await refresh();
  }

  Future<void> addChannel(MediaChannel channel) async {
    await load();
    channels
      ..removeWhere((c) => c.chatId == channel.chatId)
      ..add(channel);
    await _save();
    await refresh();
  }

  Future<void> removeChannel(int chatId) async {
    channels.removeWhere((c) => c.chatId == chatId);
    items = items.where((i) => i.chatId != chatId).toList();
    await _save();
    await reloadPositions();
  }

  /// Re-reads every channel, matches what is new and updates the TMDB rows.
  Future<void> refresh() async {
    await load();
    if (busy) return;
    busy = true;
    problem = null;
    _notify();
    try {
      await _syncChannels();
      await _matchAndDiscover();
      await syncWith(simkl);
      await syncWith(trakt);
      await syncWith(mdblist);
    } finally {
      busy = false;
      await _save();
      await reloadPositions();
    }
  }

  Future<void> _syncChannels() async {
    for (final channel in [...channels]) {
      try {
        final fresh = await source.fetchMedia(
          channel.chatId,
          username: channel.username,
        );
        final known = {for (final i in items) i.id: i};
        items = [
          ...items.where((i) => i.chatId != channel.chatId),
          for (final item in fresh) known[item.id] ?? item,
        ];
      } on Object {
        // Keep what was read before; the other channels still sync.
        problem = MediaProblem.telegram;
      }
    }
    // A channel removed while this was running must not come back.
    final kept = {for (final c in channels) c.chatId};
    items = items.where((i) => kept.contains(i.chatId)).toList();
  }

  Future<void> _matchAndDiscover() async {
    final client = tmdb;
    if (client == null) {
      problem = MediaProblem.noToken;
      return;
    }
    final kinds = {for (final c in channels) c.chatId: c.kind};
    final searched = <String, TitleInfo?>{};
    final sameNames = <String, List<TitleInfo>>{};
    try {
      for (var index = 0; index < items.length; index++) {
        final item = items[index];
        if (item.titleKey != null) continue;
        final parsed = parseMedia(item.fileName, item.caption);
        if (parsed.title.isEmpty) continue;
        // Channels often mix both, so the name decides before the tag does.
        final kind = parsed.isEpisode ? MediaKind.tv : MediaKind.movie;
        // With no year in a TV channel, only an exact name is safe to take
        // for a movie.
        final exact = !parsed.isEpisode &&
            parsed.year == null &&
            kinds[item.chatId] == MediaKind.tv;
        final query = '${kind.name}|${parsed.title}|${parsed.year}|$exact';
        if (!searched.containsKey(query)) {
          searched[query] = await client.search(
            kind,
            parsed.title,
            year: parsed.year,
            exact: exact,
          );
        }
        var title = searched[query];
        var seconds = item.durationSeconds;
        if (title != null && kind == MediaKind.movie && parsed.year == null) {
          // Two movies can share a name; how long the file plays tells
          // them apart.
          final twins =
              sameNames[parsed.title] ??= await client.sameName(parsed.title);
          if (twins.length > 1) {
            final Object lengths = source;
            if (seconds <= 0 && lengths is MediaLengthSource) {
              seconds = await lengths.videoSeconds(item);
            }
            final pick = await _byRuntime(client, twins, seconds);
            if (pick.known) title = pick.title;
          }
        }
        if (title == null) {
          // Left for review, with its length kept for the next look.
          final at = items.indexWhere((i) => i.id == item.id);
          if (at >= 0 && seconds > 0 && items[at].durationSeconds <= 0) {
            items[at] = items[at].withDuration(seconds);
          }
          continue;
        }
        // The library can change while TMDB answers: a channel may be
        // removed, or the file matched by hand.
        final at = items.indexWhere((i) => i.id == item.id);
        if (at < 0 || items[at].titleKey != null) continue;
        titles[title.key] = title;
        items[at] = (seconds > 0 && item.durationSeconds <= 0
                ? item.withDuration(seconds)
                : item)
            .matched(
          title.key,
          season: parsed.season,
          episode: parsed.episode,
        );
        // Posters appear as a long first sync goes, not only at the end.
        if (index % 10 == 0) _notify();
      }
      for (final row in DiscoverRow.values) {
        final kind = row == DiscoverRow.trendingMovies ||
                row == DiscoverRow.popularMovies
            ? MediaKind.movie
            : MediaKind.tv;
        final list = row == DiscoverRow.trendingMovies ||
                row == DiscoverRow.trendingSeries
            ? await client.trending(kind)
            : await client.popular(kind);
        for (final title in list) {
          titles[title.key] = title;
        }
        rows[row] = [for (final title in list) title.key];
      }
    } on TmdbException catch (error) {
      problem = error.badToken ? MediaProblem.badToken : MediaProblem.offline;
    }
  }

  final _runtimes = <String, int?>{};

  /// Which of [twins], movies with one name, plays as long as the file.
  /// `known` is false when the lengths cannot settle it; a null title with
  /// `known` means none of them fits and the file is left for review.
  Future<({bool known, TitleInfo? title})> _byRuntime(
    TmdbClient client,
    List<TitleInfo> twins,
    int seconds,
  ) async {
    if (seconds <= 0) return (known: false, title: null);
    final minutes = seconds / 60;
    // Listed runtimes are rounded and cuts differ by a few minutes.
    final slack = max(5.0, minutes * 0.06);
    TitleInfo? best;
    var bestGap = double.infinity;
    for (final twin in twins) {
      if (!_runtimes.containsKey(twin.key)) {
        _runtimes[twin.key] =
            (await client.details(twin.kind, twin.tmdbId)).runtimeMinutes;
      }
      final runtime = _runtimes[twin.key];
      // A movie with no listed length could be the one: nothing is sure.
      if (runtime == null || runtime <= 0) return (known: false, title: null);
      final gap = (runtime - minutes).abs();
      if (gap < bestGap) {
        bestGap = gap;
        best = twin;
      }
    }
    return (known: true, title: bestGap <= slack ? best : null);
  }

  /// Keeps how long [item] plays once the player knows, and files a movie
  /// under its namesake when the length shows the first guess was wrong.
  Future<void> learnDuration(MediaItem item, int seconds) async {
    final at = items.indexWhere((i) => i.id == item.id);
    if (at < 0 || seconds <= 0 || items[at].durationSeconds > 0) return;
    items[at] = items[at].withDuration(seconds);
    final current = titles[items[at].titleKey];
    final client = tmdb;
    try {
      if (client != null &&
          current != null &&
          current.kind == MediaKind.movie &&
          parseMedia(item.fileName, item.caption).year == null) {
        final twins = await client.sameName(current.name);
        if (twins.length > 1 && twins.any((t) => t.key == current.key)) {
          final pick = await _byRuntime(client, twins, seconds);
          final better = pick.title;
          final now = items.indexWhere((i) => i.id == item.id);
          if (pick.known &&
              better != null &&
              better.key != current.key &&
              now >= 0 &&
              items[now].titleKey == current.key) {
            titles[better.key] = better;
            items[now] = items[now].matched(better.key);
          }
        }
      }
    } on Object {
      // The length is still kept; the match waits for the next sync.
    }
    await _save();
    _notify();
  }

  /// Titles to choose from when matching by hand. Null without a TMDB key.
  Future<List<TitleInfo>?> searchTitles(MediaKind kind, String query) async =>
      tmdb?.find(kind, query);

  final Map<String, Future<TitleDetails?>> _details = {};

  /// Cast, trailers and ids for [titleKey]. Null offline or without a key.
  Future<TitleDetails?> detailsFor(String titleKey) =>
      _details[titleKey] ??= _loadDetails(titleKey);

  Future<TitleDetails?> _loadDetails(String titleKey) async {
    final title = titles[titleKey];
    final client = tmdb;
    if (title == null || client == null) return null;
    try {
      return await client.details(title.kind, title.tmdbId);
    } on Object {
      // Let a later visit try again.
      unawaited(Future(() => _details.remove(titleKey)));
      return null;
    }
  }

  /// Keeps a search result so its page can be opened.
  void remember(TitleInfo title) => titles.putIfAbsent(title.key, () => title);

  /// Files [item] under [title], replacing any earlier match.
  Future<void> fixMatch(
    MediaItem item,
    TitleInfo title, {
    int? season,
    int? episode,
  }) async {
    final at = items.indexWhere((i) => i.id == item.id);
    if (at < 0) return;
    final show = title.kind == MediaKind.tv;
    titles[title.key] = title;
    items[at] = items[at].matched(
      title.key,
      season: show ? season : null,
      episode: show ? episode : null,
    );
    await _save();
    await reloadPositions();
  }

  /// One mark per movie or episode, whichever copy was played.
  static String watchKey(MediaItem item) {
    final title = item.titleKey;
    if (title == null) return item.id;
    if (item.season == null) return title;
    return '$title:s${item.season}e${item.episode}';
  }

  bool isWatched(MediaItem item) => _watched.containsKey(watchKey(item));

  /// Whether a movie has been watched. Shows are marked per episode.
  bool isTitleWatched(String titleKey) => _watched.containsKey(titleKey);

  Future<void> setWatched(MediaItem item, bool watched) =>
      setWatchedKey(watchKey(item), watched);

  /// The mark of an episode of [titleKey], or of the movie itself.
  static String watchKeyOf(String titleKey, {int? season, int? episode}) =>
      season == null ? titleKey : '$titleKey:s${season}e$episode';

  bool isWatchedKey(String key) => _watched.containsKey(key);

  final _profiles = <MediaProfile>[];

  /// What the profiles not in use have marked, by profile id.
  final Map<String, Map<String, dynamic>> _stash = {};
  String _active = mainProfile;

  /// Everyone who watches here; the main profile is always first.
  List<MediaProfile> get profiles => [
        const MediaProfile(id: mainProfile, name: ''),
        ..._profiles,
      ];

  String get activeProfile => _active;

  Map<String, dynamic> _state() => {
        'watched': {..._watched},
        'watchlist': [..._watchlist],
        'addonPlays': {..._addonPlays},
      };

  void _take(Map<String, dynamic> state) {
    _watched
      ..clear()
      ..addAll((state['watched'] as Map? ?? const {}).cast());
    _watchlist
      ..clear()
      ..addAll((state['watchlist'] as List? ?? const []).cast());
    _addonPlays
      ..clear()
      ..addAll((state['addonPlays'] as Map? ?? const {}).cast());
  }

  static String _pinHash(String id, String pin) =>
      sha256.convert(utf8.encode('orbit-profile:$id:$pin')).toString();

  Future<MediaProfile> addProfile(String name) async {
    final profile = MediaProfile(
      id: 'p${DateTime.now().microsecondsSinceEpoch}',
      name: name,
    );
    _profiles.add(profile);
    await _save();
    _notify();
    return profile;
  }

  Future<void> renameProfile(String id, String name) async {
    final at = _profiles.indexWhere((p) => p.id == id);
    if (at < 0) return;
    _profiles[at] = MediaProfile(id: id, name: name, pin: _profiles[at].pin);
    await _save();
    _notify();
  }

  /// Sets the PIN asked for when switching to a profile; null clears it.
  Future<void> setProfilePin(String id, String? pin) async {
    final at = _profiles.indexWhere((p) => p.id == id);
    if (at < 0) return;
    _profiles[at] = MediaProfile(
      id: id,
      name: _profiles[at].name,
      pin: pin == null || pin.isEmpty ? null : _pinHash(id, pin),
    );
    await _save();
    _notify();
  }

  bool checkProfilePin(String id, String pin) {
    final wanted = profiles.where((p) => p.id == id).firstOrNull?.pin;
    return wanted == null || wanted == _pinHash(id, pin);
  }

  /// Removes a profile and what it marked. The main profile and the one
  /// in use stay.
  Future<void> removeProfile(String id) async {
    if (id == _active) return;
    _profiles.removeWhere((p) => p.id == id);
    _stash.remove(id);
    await _save();
    _notify();
  }

  /// Puts away the marks of the profile in use and brings out [id]'s.
  Future<void> switchProfile(String id) async {
    if (id == _active || !profiles.any((p) => p.id == id)) return;
    _stash[_active] = _state();
    _take(_stash.remove(id) ?? const {});
    _active = id;
    _calendar = null;
    await _save();
    await reloadPositions();
  }

  /// What was started from an add-on: where its place is kept, to its
  /// title and episode, written `key|season|episode`.
  final Map<String, String> _addonPlays = {};

  /// Remembers that a title was started from an add-on, so it can be
  /// offered again where it was left.
  Future<void> noteAddonPlay(
    String nodeId,
    String titleKey, {
    int? season,
    int? episode,
  }) async {
    _addonPlays.remove(nodeId);
    _addonPlays[nodeId] = '$titleKey|${season ?? ''}|${episode ?? ''}';
    while (_addonPlays.length > 40) {
      _addonPlays.remove(_addonPlays.keys.first);
    }
    await _save();
  }

  /// The movie or show an add-on lists, matched on TMDB and remembered.
  /// Null when there is no key, no answer, or no match.
  Future<TitleInfo?> resolveAddonTitle({
    required String type,
    required String id,
    required String name,
  }) async {
    try {
      final found = await tmdb?.resolve(
        type == 'movie' ? MediaKind.movie : MediaKind.tv,
        id,
        name,
      );
      if (found == null) return null;
      remember(found);
      return titles[found.key];
    } on Object {
      return null;
    }
  }

  /// Marks by key, for something played that is not a file in a channel.
  Future<void> setWatchedKey(String key, bool watched) async {
    if (watched) {
      _watched[key] = DateTime.now().millisecondsSinceEpoch;
    } else {
      _watched.remove(key);
    }
    await _save();
    await reloadPositions();
    // The linked accounts belong to the main profile.
    if (_active != mainProfile) return;
    for (final account in <WatchSync>[simkl, trakt, mdblist]) {
      await account.queue(key, watched: watched);
      // Sent in the background; it stays queued when the service is down.
      unawaited(account.push().catchError((Object _) {}));
    }
  }

  /// Sends waiting marks to [account] and takes in what was watched
  /// elsewhere. Gives the number of new marks, or null when the service
  /// could not be reached.
  Future<int?> syncWith(WatchSync account) async {
    await account.load();
    if (!account.connected || _active != mainProfile) return 0;
    try {
      await account.push();
      final theirs = await account.pull();
      var added = 0;
      theirs.forEach((key, at) {
        if (_watched.containsKey(key)) return;
        _watched[key] = at;
        added++;
      });
      if (added > 0) {
        await _save();
        await reloadPositions();
      }
      return added;
    } on Object {
      return null;
    }
  }

  /// The episode after [item] that is in the channels, from the same channel
  /// when it has one.
  MediaItem? nextEpisode(MediaItem item) {
    final season = item.season;
    final episode = item.episode;
    if (item.titleKey == null || season == null || episode == null) return null;
    int order(MediaItem i) => i.season! * 10000 + i.episode!;
    final later = [
      for (final other in versionsOf(item.titleKey!))
        if (other.season != null &&
            other.episode != null &&
            order(other) > season * 10000 + episode)
          other,
    ];
    if (later.isEmpty) return null;
    final first = later.map(order).reduce((a, b) => a < b ? a : b);
    final copies = later.where((i) => order(i) == first);
    return copies.where((i) => i.chatId == item.chatId).firstOrNull ??
        copies.first;
  }

  Future<void> reloadPositions() async {
    final found = <Resume>[];
    for (final item in items) {
      final row = await _db.playbackPositionFor(item.id);
      if (row == null || row.positionMs <= 5000) continue;
      final total = item.durationSeconds * 1000;
      if (total > 0 && row.positionMs >= total * watchedAt) continue;
      found.add(
        (item: item, positionMs: row.positionMs, updatedAt: row.updatedAt),
      );
    }
    for (final play in _addonPlays.entries) {
      final parts = play.value.split('|');
      final season = int.tryParse(parts[1]);
      final episode = int.tryParse(parts[2]);
      if (!titles.containsKey(parts[0]) ||
          isWatchedKey(
            watchKeyOf(parts[0], season: season, episode: episode),
          )) {
        continue;
      }
      final row = await _db.playbackPositionFor(play.key);
      if (row == null || row.positionMs <= 5000) continue;
      found.add(
        (
          // Not a file in a channel: playing it asks the add-ons again.
          item: MediaItem(
            chatId: addonChat,
            messageId: 0,
            fileName: '',
            size: 0,
            titleKey: parts[0],
            season: season,
            episode: episode,
          ),
          positionMs: row.positionMs,
          updatedAt: row.updatedAt,
        ),
      );
    }
    final started = {for (final r in found) r.item.titleKey};
    // The last episode watched of each show points at the one to play next.
    final last = <String, ({MediaItem item, int at})>{};
    for (final item in items) {
      final key = item.titleKey;
      final at = _watched[watchKey(item)];
      if (key == null || item.season == null || at == null) continue;
      if (last[key] == null || at > last[key]!.at) {
        last[key] = (item: item, at: at);
      }
    }
    for (final entry in last.entries) {
      if (started.contains(entry.key)) continue;
      final next = nextEpisode(entry.value.item);
      if (next == null || isWatched(next)) continue;
      found.add((item: next, positionMs: 0, updatedAt: entry.value.at));
    }
    found.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    continueWatching = found.take(12).toList();
    _notify();
  }

  /// Every copy of a movie, or every episode file of a show, largest first.
  List<MediaItem> versionsOf(String titleKey) =>
      items.where((i) => i.titleKey == titleKey).toList()
        ..sort((a, b) => b.size.compareTo(a.size));

  bool owns(String titleKey) => items.any((i) => i.titleKey == titleKey);

  /// Titles kept to watch later, by [TitleInfo.key], oldest first.
  final Set<String> _watchlist = {};

  bool inWatchlist(String titleKey) => _watchlist.contains(titleKey);

  Future<void> setWatchlist(String titleKey, bool listed) async {
    if (listed ? !_watchlist.add(titleKey) : !_watchlist.remove(titleKey)) {
      return;
    }
    _notify();
    await _save();
  }

  /// The watchlist, newest first.
  List<TitleInfo> get watchlist => [
        for (final key in _watchlist.toList().reversed)
          if (titles[key] != null) titles[key]!,
      ];

  /// The movies or the shows in the library, by name.
  List<TitleInfo> owned(MediaKind kind) {
    final keys = {
      for (final item in items)
        if (item.titleKey != null) item.titleKey!,
    };
    return [
      for (final key in keys)
        if (titles[key]?.kind == kind) titles[key]!,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  List<CalendarEntry>? _calendar;
  DateTime? _calendarAt;

  /// What airs for the shows in the library and everything on the
  /// watchlist: from two weeks back onward, soonest first. Kept for six
  /// hours unless [refresh] is set. Null without a TMDB key.
  Future<List<CalendarEntry>?> calendar({
    bool refresh = false,
    DateTime? now,
  }) async {
    final client = tmdb;
    if (client == null) return null;
    final today = now ?? DateTime.now();
    final kept = _calendar;
    if (!refresh &&
        kept != null &&
        today.difference(_calendarAt!) < const Duration(hours: 6)) {
      return kept;
    }
    final wanted = <String, TitleInfo>{
      for (final title in owned(MediaKind.tv)) title.key: title,
      for (final title in watchlist) title.key: title,
    }.values.take(120).toList();
    final from = DateTime(today.year, today.month, today.day)
        .subtract(const Duration(days: 14));
    final entries = <CalendarEntry>[];
    var failed = 0;
    // A few at a time, so a large library does not flood TMDB.
    for (var at = 0; at < wanted.length; at += 6) {
      await Future.wait([
        for (final title in wanted.skip(at).take(6))
          () async {
            try {
              for (final airing
                  in await client.airings(title.kind, title.tmdbId)) {
                if (airing.date.isBefore(from)) continue;
                entries.add(
                  (
                    title: title,
                    date: airing.date,
                    season: airing.season,
                    episode: airing.episode,
                    name: airing.name,
                  ),
                );
              }
            } on Object {
              failed++;
            }
          }(),
      ]);
    }
    if (wanted.isNotEmpty && failed == wanted.length) {
      throw const TmdbException(0);
    }
    entries.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0 ? byDate : a.title.name.compareTo(b.title.name);
    });
    _calendar = entries;
    _calendarAt = today;
    return entries;
  }

  /// Where a title was left off, when it is part-watched or up next.
  Resume? resumeOf(String titleKey) =>
      continueWatching.where((r) => r.item.titleKey == titleKey).firstOrNull;

  /// What Play starts: where the title was left, else the first episode
  /// not yet watched, else the first file. Null when it is not owned.
  MediaItem? nextToPlay(String titleKey) {
    final resume = resumeOf(titleKey);
    if (resume != null) return resume.item;
    final versions = versionsOf(titleKey);
    if (versions.isEmpty) return null;
    if (titles[titleKey]?.kind != MediaKind.tv) return versions.first;
    final episodes = [
      for (final item in versions)
        if (item.season != null && item.episode != null) item,
    ]..sort(
        (a, b) => a.season != b.season
            ? a.season!.compareTo(b.season!)
            : a.episode!.compareTo(b.episode!),
      );
    if (episodes.isEmpty) return versions.first;
    return episodes.where((e) => !isWatched(e)).firstOrNull ?? episodes.first;
  }

  List<TitleInfo> rowTitles(DiscoverRow row) => [
        for (final key in rows[row] ?? const <String>[])
          if (titles[key] != null) titles[key]!,
      ];

  /// Titles in the library, most recently posted first.
  List<TitleInfo> get recentlyAdded {
    final sorted = [...items]..sort((a, b) => b.date.compareTo(a.date));
    final keys = <String>{
      for (final item in sorted)
        if (item.titleKey != null) item.titleKey!,
    };
    return [
      for (final key in keys.take(30))
        if (titles[key] != null) titles[key]!,
    ];
  }

  List<MediaItem> get unmatched =>
      items.where((i) => i.titleKey == null).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// One line of the calendar: an episode of [title], or the movie itself.
typedef CalendarEntry = ({
  TitleInfo title,
  DateTime date,
  int? season,
  int? episode,
  String name,
});
