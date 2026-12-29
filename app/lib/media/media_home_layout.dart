import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import 'media_library.dart';
import 'media_widgets.dart';

/// The rows of the Media home that can be hidden.
enum HomeRow {
  continueWatching,
  trendingMovies,
  trendingSeries,
  popularMovies,
  popularSeries,
  recentlyAdded,
  collections,
}

/// Which rows the Media home shows and how large its posters are.
class MediaHomeLayout extends ChangeNotifier {
  MediaHomeLayout(this._db);

  static const _settingKey = 'media.homelayout';
  static const _widths = [96.0, 118.0, 144.0];

  final OrbitDatabase _db;
  final Set<HomeRow> _hidden = {};
  int _size = 1;
  Future<void>? _loading;

  bool shows(HomeRow row) => !_hidden.contains(row);

  /// 0 small, 1 medium, 2 large.
  int get size => _size;
  double get posterWidth => _widths[_size];

  Future<void> load() => _loading ??= () async {
        try {
          final saved = await _db.getSetting(_settingKey);
          final json = saved == null ? null : jsonDecode(saved);
          if (json is Map) {
            final rows = HomeRow.values.asNameMap();
            for (final name in json['hidden'] as List? ?? const []) {
              final row = rows[name];
              if (row != null) _hidden.add(row);
            }
            final size = json['size'];
            if (size is int) _size = size.clamp(0, 2);
          }
        } on Object {
          // Everything shown.
        }
        notifyListeners();
      }();

  Future<void> _save() {
    notifyListeners();
    return _db.setSetting(
      _settingKey,
      jsonEncode({
        'hidden': [for (final row in _hidden) row.name],
        'size': _size,
      }),
    );
  }

  Future<void> setShown(HomeRow row, bool shown) {
    shown ? _hidden.remove(row) : _hidden.add(row);
    return _save();
  }

  Future<void> setSize(int size) {
    _size = size.clamp(0, 2);
    return _save();
  }
}

final mediaHomeLayoutProvider = ChangeNotifierProvider<MediaHomeLayout>(
  (ref) => MediaHomeLayout(ref.watch(databaseProvider))..load(),
);

/// Posts a notification; false when it could not be shown.
typedef NoticePoster = Future<bool> Function(int id, String title, String text);

const _notify = MethodChannel('orbit/notify');

Future<bool> postNotice(
  int id,
  String title,
  String text, {
  String channel = 'Orbit Media',
}) async {
  try {
    return await _notify.invokeMethod<bool>('show', {
          'id': id,
          'channel': channel,
          'title': title,
          'text': text,
        }) ??
        false;
  } on Object {
    // No platform, as in tests.
    return false;
  }
}

/// Tells the user about episodes of their shows that have just aired.
/// It looks when Media is opened; Orbit does not wake by itself for it.
class EpisodeNotices extends ChangeNotifier {
  EpisodeNotices(this._db, {NoticePoster? post}) : _post = post ?? postNotice;

  static const _settingKey = 'media.newepisodes';

  final OrbitDatabase _db;
  final NoticePoster _post;
  final List<String> _told = [];
  bool _on = false;
  Future<void>? _loading;

  bool get on => _on;

  Future<void> load() => _loading ??= () async {
        try {
          final saved = await _db.getSetting(_settingKey);
          final json = saved == null ? null : jsonDecode(saved);
          if (json is Map) {
            _on = json['on'] == true;
            _told.addAll((json['told'] as List? ?? const []).whereType());
          }
        } on Object {
          // Off.
        }
        notifyListeners();
      }();

  Future<void> _save() => _db.setSetting(
        _settingKey,
        jsonEncode({'on': _on, 'told': _told}),
      );

  Future<void> setOn(bool on) async {
    await load();
    _on = on;
    notifyListeners();
    await _save();
  }

  /// Posts a notification for each episode that aired today or in the two
  /// days before and was not told about yet. Gives how many were posted.
  Future<int> check(
    Future<List<CalendarEntry>?> Function(DateTime now) calendar,
    AppLocalizations l10n, {
    DateTime? now,
  }) async {
    await load();
    if (!_on) return 0;
    final today = now ?? DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final List<CalendarEntry> entries;
    try {
      entries = await calendar(today) ?? const [];
    } on Object {
      return 0;
    }
    var posted = 0;
    for (final entry in entries) {
      final aired = DateTime(entry.date.year, entry.date.month, entry.date.day);
      final age = day.difference(aired).inDays;
      if (age < 0 || age > 2 || entry.season == null) continue;
      final key = '${entry.title.key}:${entry.season}:${entry.episode}';
      if (_told.contains(key)) continue;
      final where = l10n.calendarEpisode(entry.season!, entry.episode ?? 0);
      final shown = await _post(
        key.hashCode & 0x7fffffff,
        entry.title.name,
        l10n.noticeNewEpisode(
          entry.name.isEmpty ? where : '$where · ${entry.name}',
        ),
      );
      if (!shown) break;
      _told.add(key);
      posted++;
      if (posted >= 6) break;
    }
    if (posted > 0) {
      if (_told.length > 400) _told.removeRange(0, _told.length - 400);
      await _save();
    }
    return posted;
  }
}

final episodeNoticesProvider = ChangeNotifierProvider<EpisodeNotices>(
  (ref) => EpisodeNotices(ref.watch(databaseProvider))..load(),
);

/// Which rows the Media home shows, and the size of its posters.
class MediaHomeLayoutScreen extends ConsumerWidget {
  const MediaHomeLayoutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final layout = ref.watch(mediaHomeLayoutProvider);
    final names = {
      HomeRow.continueWatching: l10n.mediaContinueWatching,
      HomeRow.trendingMovies: l10n.mediaTrendingMovies,
      HomeRow.trendingSeries: l10n.mediaTrendingSeries,
      HomeRow.popularMovies: l10n.mediaPopularMovies,
      HomeRow.popularSeries: l10n.mediaPopularSeries,
      HomeRow.recentlyAdded: l10n.mediaRecentlyAdded,
      HomeRow.collections: l10n.collectionsTitle,
    };
    final sizes = [l10n.layoutSmall, l10n.layoutMedium, l10n.layoutLarge];
    return MediaSheetScaffold(
      title: l10n.layoutTitle,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 32),
        children: [
          MediaCard(
            child: Column(
              children: [
                for (final row in HomeRow.values)
                  SwitchListTile(
                    key: ValueKey('layout-${row.name}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(names[row]!),
                    value: layout.shows(row),
                    onChanged: (on) => unawaited(layout.setShown(row, on)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MediaCard(
            child: Row(
              children: [
                Expanded(child: Text(l10n.layoutPosterSize)),
                IconButton(
                  key: const ValueKey('layout-size-less'),
                  tooltip: l10n.mediaStepLess(l10n.layoutPosterSize),
                  icon: const Icon(Icons.remove_rounded),
                  onPressed: () => unawaited(layout.setSize(layout.size - 1)),
                ),
                SizedBox(
                  width: 72,
                  child: Text(
                    sizes[layout.size],
                    key: const ValueKey('layout-size-value'),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  key: const ValueKey('layout-size-more'),
                  tooltip: l10n.mediaStepMore(l10n.layoutPosterSize),
                  icon: const Icon(Icons.add_rounded),
                  onPressed: () => unawaited(layout.setSize(layout.size + 1)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
            child: Text(
              l10n.layoutThemeNote,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
