import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../db/database.dart';
import 'channel_source.dart';
import 'media_models.dart';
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

const _libraryKey = 'media.library';
const _tokenKey = 'media.tmdbToken';
const _buildToken = String.fromEnvironment('TMDB_TOKEN');

/// The channels, their videos and the titles they matched.
class MediaLibrary extends ChangeNotifier {
  MediaLibrary({
    required OrbitDatabase db,
    required this.source,
    TmdbClient Function(String token)? tmdb,
  })  : _db = db,
        _tmdbFactory = tmdb ?? ((token) => TmdbClient(token: token));

  final OrbitDatabase _db;
  final MediaChannelSource source;
  final TmdbClient Function(String token) _tmdbFactory;

  final List<MediaChannel> channels = [];
  List<MediaItem> items = [];
  final Map<String, TitleInfo> titles = {};
  final Map<DiscoverRow, List<String>> rows = {};
  List<Resume> continueWatching = [];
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
    } finally {
      busy = false;
      await _save();
      await reloadPositions();
    }
  }

  Future<void> _syncChannels() async {
    for (final channel in [...channels]) {
      try {
        final fresh = await source.fetchMedia(channel.chatId);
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
        final title = searched[query];
        if (title == null) continue;
        // The library can change while TMDB answers: a channel may be
        // removed, or the file matched by hand.
        final at = items.indexWhere((i) => i.id == item.id);
        if (at < 0 || items[at].titleKey != null) continue;
        titles[title.key] = title;
        items[at] = item.matched(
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

  /// Titles to choose from when matching by hand. Null without a TMDB key.
  Future<List<TitleInfo>?> searchTitles(MediaKind kind, String query) async =>
      tmdb?.find(kind, query);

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

  Future<void> reloadPositions() async {
    final found = <Resume>[];
    for (final item in items) {
      final row = await _db.playbackPositionFor(item.id);
      if (row == null || row.positionMs <= 5000) continue;
      final total = item.durationSeconds * 1000;
      if (total > 0 && row.positionMs >= total - 30000) continue;
      found.add(
        (item: item, positionMs: row.positionMs, updatedAt: row.updatedAt),
      );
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
