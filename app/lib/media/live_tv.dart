import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../db/database.dart';
import 'media_extras.dart';

/// Why a Live TV source could not be added or read.
enum LiveTvProblem { unreadable, needsLink, offline }

class LiveTvException implements Exception {
  const LiveTvException(this.problem);

  final LiveTvProblem problem;

  @override
  String toString() => 'LiveTvException: ${problem.name}';
}

/// One channel or event. A playlist channel carries its own [url]; an
/// add-on channel is asked for its streams when it is opened.
class LiveChannel {
  const LiveChannel({
    required this.id,
    required this.name,
    this.type = 'tv',
    this.logo,
    this.group,
    this.url,
    this.headers = const {},
    this.wide = false,
    this.also = const [],
  });

  final String id;
  final String name;
  final String type;

  /// Whether [logo] is a picture that fills its frame rather than a logo.
  final bool wide;

  /// The same channel under other lists of its add-on, whose streams are
  /// offered with this one's.
  final List<({String type, String id})> also;
  final String? logo;
  final String? group;
  final String? url;
  final Map<String, String> headers;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        if (logo != null) 'logo': logo,
        if (group != null) 'group': group,
        if (url != null) 'url': url,
        if (headers.isNotEmpty) 'headers': headers,
        if (wide) 'wide': true,
        if (also.isNotEmpty)
          'also': [
            for (final other in also) {'type': other.type, 'id': other.id},
          ],
      };

  LiveChannel withAlso(List<({String type, String id})> others) => LiveChannel(
        id: id,
        name: name,
        type: type,
        logo: logo,
        group: group,
        url: url,
        headers: headers,
        wide: wide,
        also: others,
      );

  static LiveChannel fromJson(Map<String, dynamic> json) => LiveChannel(
        id: '${json['id']}',
        name: '${json['name']}',
        type: json['type'] as String? ?? 'tv',
        logo: json['logo'] as String?,
        group: json['group'] as String?,
        url: json['url'] as String?,
        headers: _stringMap(json['headers']),
        wide: json['wide'] == true,
        also: [
          for (final other in json['also'] as List? ?? const [])
            if (other is Map) (type: '${other['type']}', id: '${other['id']}'),
        ],
      );
}

/// One list of channels an add-on offers.
class LiveCatalog {
  const LiveCatalog({
    required this.type,
    required this.id,
    required this.name,
    this.genres = const [],
    this.searchable = false,
    this.paged = false,
  });

  final String type;
  final String id;
  final String name;
  final List<String> genres;
  final bool searchable;
  final bool paged;

  Map<String, Object?> toJson() => {
        'type': type,
        'id': id,
        'name': name,
        'genres': genres,
        'searchable': searchable,
        'paged': paged,
      };

  static LiveCatalog fromJson(Map<String, dynamic> json) => LiveCatalog(
        type: '${json['type']}',
        id: '${json['id']}',
        name: '${json['name']}',
        genres: [for (final g in json['genres'] as List? ?? const []) '$g'],
        searchable: json['searchable'] == true,
        paged: json['paged'] == true,
      );
}

/// An add-on (it has a [base] address and [catalogs]) or a playlist (it
/// has [channels]).
class LiveSource {
  const LiveSource({
    required this.id,
    required this.name,
    this.logo,
    this.link,
    this.base,
    this.catalogs = const [],
    this.channels = const [],
    this.streamTypes = const [],
    this.idPrefixes = const [],
    this.titleCatalogs = const [],
  });

  /// Its lists of movies and series, for the Discover page.
  final List<LiveCatalog> titleCatalogs;

  final String id;
  final String name;
  final String? logo;

  /// The kinds of title (`movie`, `series`, ...) an add-on finds streams
  /// for, and the starts of the ids it answers to; none means any id.
  final List<String> streamTypes;
  final List<String> idPrefixes;

  /// Whether it has anything for the Live TV page.
  bool get isLive => catalogs.isNotEmpty || channels.isNotEmpty;

  /// Whether it finds streams for movies or shows known by an IMDb id.
  bool streamsFor(String type) =>
      isAddon &&
      streamTypes.contains(type) &&
      (idPrefixes.isEmpty ||
          idPrefixes.any((p) => 'tt'.startsWith(p) || p.startsWith('tt')));

  /// Where it was read from, to read it again; null for a picked file.
  final String? link;
  final String? base;
  final List<LiveCatalog> catalogs;
  final List<LiveChannel> channels;

  bool get isAddon => base != null;

  /// Group names of a playlist, in the order they first appear.
  List<String> get groups {
    final seen = <String>{};
    return [
      for (final channel in channels)
        if (channel.group != null && seen.add(channel.group!)) channel.group!,
    ];
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        if (logo != null) 'logo': logo,
        if (link != null) 'link': link,
        if (base != null) 'base': base,
        'catalogs': [for (final c in catalogs) c.toJson()],
        'channels': [for (final c in channels) c.toJson()],
        if (streamTypes.isNotEmpty) 'streamTypes': streamTypes,
        if (idPrefixes.isNotEmpty) 'idPrefixes': idPrefixes,
        if (titleCatalogs.isNotEmpty)
          'titleCatalogs': [for (final c in titleCatalogs) c.toJson()],
      };

  static LiveSource fromJson(Map<String, dynamic> json) => LiveSource(
        id: '${json['id']}',
        name: '${json['name']}',
        logo: json['logo'] as String?,
        link: json['link'] as String?,
        base: json['base'] as String?,
        catalogs: [
          for (final c in json['catalogs'] as List? ?? const [])
            LiveCatalog.fromJson((c as Map).cast<String, dynamic>()),
        ],
        channels: [
          for (final c in json['channels'] as List? ?? const [])
            LiveChannel.fromJson((c as Map).cast<String, dynamic>()),
        ],
        streamTypes: [for (final t in json['streamTypes'] as List? ?? []) '$t'],
        idPrefixes: [for (final p in json['idPrefixes'] as List? ?? []) '$p'],
        titleCatalogs: [
          for (final c in json['titleCatalogs'] as List? ?? const [])
            LiveCatalog.fromJson((c as Map).cast<String, dynamic>()),
        ],
      );
}

/// One way to play a channel.
class LiveStream {
  const LiveStream({
    required this.url,
    this.name = '',
    this.detail = '',
    this.headers = const {},
    this.fileName,
  });

  /// The name of the file behind the stream, when the add-on gives it.
  final String? fileName;
  final String url;
  final String name;
  final String detail;
  final Map<String, String> headers;
}

Map<String, String> _stringMap(Object? raw) => raw is Map
    ? {
        for (final entry in raw.entries)
          if (entry.value != null) '${entry.key}': '${entry.value}',
      }
    : const {};

String? _text(Object? raw) {
  if (raw is! String) return null;
  final text = raw.trim();
  return text.isEmpty ? null : text;
}

bool _isWeb(String? url) {
  if (url == null) return false;
  final parsed = Uri.tryParse(url);
  return parsed != null &&
      (parsed.scheme == 'http' || parsed.scheme == 'https') &&
      parsed.host.isNotEmpty;
}

/// The address an add-on answers under, from the link to its manifest.
/// `stremio://` links are the same address over https.
Uri? addonBase(String link) {
  var text = link.trim();
  if (text.startsWith('stremio://')) {
    text = 'https://${text.substring('stremio://'.length)}';
  }
  final url = Uri.tryParse(text);
  if (url == null || !_isWeb(text)) return null;
  var path = url.path;
  if (path.endsWith('/manifest.json')) {
    path = path.substring(0, path.length - '/manifest.json'.length);
  }
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  return Uri(
    scheme: url.scheme,
    host: url.host,
    port: url.hasPort ? url.port : null,
    path: path,
  );
}

String _base(Uri base) => base.toString();

/// Reads an add-on manifest. Catalogs that need an extra the app cannot
/// supply are left out.
LiveSource parseManifest(Map<String, dynamic> json, Uri base, String link) {
  final catalogs = <LiveCatalog>[];
  for (final raw in json['catalogs'] as List? ?? const []) {
    if (raw is! Map || raw['id'] == null || raw['type'] == null) continue;
    final extras = [
      for (final e in raw['extra'] as List? ?? const [])
        if (e is Map) e,
    ];
    final required = extras.where((e) => e['isRequired'] == true);
    if (required.any((e) => e['name'] != 'genre')) continue;
    Map? extra(String name) =>
        extras.where((e) => e['name'] == name).firstOrNull;
    catalogs.add(
      LiveCatalog(
        type: '${raw['type']}',
        id: '${raw['id']}',
        name: _text(raw['name']) ?? '${raw['id']}',
        genres: [
          for (final g in extra('genre')?['options'] as List? ?? []) '$g'
        ],
        searchable: extra('search') != null,
        paged: extra('skip') != null,
      ),
    );
  }
  List<String> strings(Object? raw) => [
        for (final entry in raw as List? ?? const []) '$entry',
      ];
  // An add-on says it finds streams with the word, or with an entry that
  // narrows the kinds and ids it answers to.
  var streamTypes = const <String>[];
  var idPrefixes = strings(json['idPrefixes']);
  for (final resource in json['resources'] as List? ?? const []) {
    if (resource == 'stream') {
      streamTypes = strings(json['types']);
    } else if (resource is Map && resource['name'] == 'stream') {
      streamTypes = strings(resource['types'] ?? json['types']);
      if (resource['idPrefixes'] is List) {
        idPrefixes = strings(resource['idPrefixes']);
      }
    }
  }
  final live = [
    for (final c in catalogs)
      if (c.type == 'tv' || c.type == 'channel') c,
  ];
  final titles =
      streamTypes.contains('movie') || streamTypes.contains('series');
  final lists = [
    for (final c in catalogs)
      if (c.type == 'movie' || c.type == 'series') c,
  ];
  if (live.isEmpty && !titles && lists.isEmpty) {
    throw const LiveTvException(LiveTvProblem.unreadable);
  }
  return LiveSource(
    id: 'addon:${_base(base)}',
    name: _text(json['name']) ?? base.host,
    logo: _text(json['logo']),
    link: link,
    base: _base(base),
    catalogs: live,
    streamTypes: streamTypes,
    idPrefixes: idPrefixes,
    titleCatalogs: lists,
  );
}

/// The address of one page of a catalog.
Uri catalogUrl(
  LiveSource source,
  LiveCatalog catalog, {
  String? genre,
  String? search,
  int skip = 0,
}) {
  final extra = [
    if (genre != null) 'genre=${Uri.encodeComponent(genre)}',
    if (search != null && search.isNotEmpty)
      'search=${Uri.encodeComponent(search)}',
    if (skip > 0) 'skip=$skip',
  ].join('&');
  return Uri.parse(
    '${source.base}/catalog/${Uri.encodeComponent(catalog.type)}/'
    '${Uri.encodeComponent(catalog.id)}'
    '${extra.isEmpty ? '' : '/$extra'}.json',
  );
}

Uri _resourceUrl(LiveSource source, String resource, String type, String id) =>
    Uri.parse(
      '${source.base}/$resource/${Uri.encodeComponent(type)}/'
      '${Uri.encodeComponent(id)}.json',
    );

/// Channels of a catalog answer.
List<LiveChannel> parseCatalog(String body) {
  final json = jsonDecode(body);
  final channels = <LiveChannel>[];
  for (final meta in (json is Map ? json['metas'] : null) as List? ?? []) {
    if (meta is! Map || meta['id'] == null) continue;
    final hints = meta['behaviorHints'];
    channels.add(
      LiveChannel(
        id: _text(hints is Map ? hints['defaultVideoId'] : null) ??
            '${meta['id']}',
        name: _text(meta['name']) ?? '${meta['id']}',
        type: _text(meta['type']) ?? 'tv',
        logo: _text(meta['poster']) ??
            _text(meta['background']) ??
            _text(meta['logo']),
        wide:
            _text(meta['poster']) != null || _text(meta['background']) != null,
        group: switch (meta['genres']) {
          final List genres when genres.isNotEmpty => '${genres.first}',
          _ => null,
        },
      ),
    );
  }
  return channels;
}

/// How many streams of an add-on answer the app cannot play: torrents and
/// links to other apps or pages.
int countOtherStreams(String body) {
  final json = jsonDecode(body);
  var count = 0;
  for (final raw in (json is Map ? json['streams'] : null) as List? ?? []) {
    if (raw is Map &&
        !_isWeb(_text(raw['url'])) &&
        (raw['infoHash'] != null || raw['ytId'] != null)) {
      count++;
    }
  }
  return count;
}

/// A torrent an add-on offers. Orbit cannot play it itself; a debrid
/// account can turn it into a plain link.
class TorrentOffer {
  const TorrentOffer({
    required this.infoHash,
    this.fileIndex,
    this.name = '',
    this.detail = '',
    this.fileName,
    this.trackers = const [],
  });

  /// Trackers the add-on names for it.
  final List<String> trackers;
  final String infoHash;
  final int? fileIndex;
  final String name;
  final String detail;
  final String? fileName;
}

final _hash = RegExp(r'^[0-9a-fA-F]{40}$|^[a-zA-Z2-7]{32}$');

/// The torrents of an add-on answer.
List<TorrentOffer> parseTorrents(String body) {
  final json = jsonDecode(body);
  final found = <TorrentOffer>[];
  for (final raw in (json is Map ? json['streams'] : null) as List? ?? []) {
    if (raw is! Map || _isWeb(_text(raw['url']))) continue;
    final hash = _text(raw['infoHash']);
    if (hash == null || !_hash.hasMatch(hash)) continue;
    final hints = raw['behaviorHints'];
    found.add(
      TorrentOffer(
        infoHash: hash.toLowerCase(),
        fileIndex: raw['fileIdx'] is int ? raw['fileIdx'] as int : null,
        name: _text(raw['name']) ?? '',
        detail: _text(raw['title']) ?? _text(raw['description']) ?? '',
        fileName: _text(hints is Map ? hints['filename'] : null),
        trackers: [
          for (final source in raw['sources'] is List
              ? raw['sources'] as List
              : const <Object?>[])
            if (source is String && source.startsWith('tracker:'))
              source.substring(8),
        ],
      ),
    );
  }
  return found;
}

/// The streams of an add-on answer that are plain web addresses.
List<LiveStream> parseStreams(String body) {
  final json = jsonDecode(body);
  final streams = <LiveStream>[];
  for (final raw in (json is Map ? json['streams'] : null) as List? ?? []) {
    if (raw is! Map) continue;
    final url = _text(raw['url']);
    if (!_isWeb(url)) continue;
    final hints = raw['behaviorHints'];
    final proxy = hints is Map ? hints['proxyHeaders'] : null;
    streams.add(
      LiveStream(
        url: url!,
        name: _text(raw['name']) ?? '',
        detail: _text(raw['title']) ?? _text(raw['description']) ?? '',
        fileName: _text(hints is Map ? hints['filename'] : null),
        headers: {
          ..._stringMap(hints is Map ? hints['headers'] : null),
          ..._stringMap(proxy is Map ? proxy['request'] : null),
        },
      ),
    );
  }
  return streams;
}

final _picture = RegExp(
  r'(?<![0-9a-z])(2160p?|4k|uhd|1440p|1080p?|720p?|480p?)(?![0-9a-z])',
  caseSensitive: false,
);

/// How sharp a stream says it is, from 0 (unsaid) to 5 (2160p).
int streamPicture(LiveStream stream) {
  final said = _picture
      .firstMatch('${stream.name} ${stream.fileName ?? ''} ${stream.detail}')
      ?.group(1)
      ?.toLowerCase();
  if (said == null) return 0;
  if (said.startsWith('2160') || said == '4k' || said == 'uhd') return 5;
  if (said.startsWith('1440')) return 4;
  if (said.startsWith('1080')) return 3;
  if (said.startsWith('720')) return 2;
  return 1;
}

final _notLetters = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// Folds channels with the same name into one, in first-seen order,
/// preferring the entry that has a picture.
List<LiveChannel> mergeChannels(Iterable<LiveChannel> channels) {
  final byName = <String, List<LiveChannel>>{};
  for (final channel in channels) {
    final key = channel.name.toLowerCase().replaceAll(_notLetters, ' ').trim();
    byName.putIfAbsent(key.isEmpty ? channel.id : key, () => []).add(channel);
  }
  return [
    for (final same in byName.values)
      () {
        final main = same.firstWhere(
          (c) => c.logo != null,
          orElse: () => same.first,
        );
        final seen = {'${main.type}\n${main.id}'};
        return main.withAlso([
          for (final other in same)
            if (seen.add('${other.type}\n${other.id}'))
              (type: other.type, id: other.id),
        ]);
      }(),
  ];
}

final _attribute = RegExp(r'([A-Za-z-]+)="([^"]*)"');

/// Channels of an M3U playlist, with their logos, groups and the headers
/// set by `#EXTVLCOPT` lines or after a `|` in the address.
List<LiveChannel> parseM3u(String text) {
  final channels = <LiveChannel>[];
  String? name;
  String? logo;
  String? group;
  var headers = <String, String>{};
  for (final raw in const LineSplitter().convert(text)) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#EXTINF')) {
      final attributes = {
        for (final m in _attribute.allMatches(line))
          m.group(1)!.toLowerCase(): m.group(2)!,
      };
      // The name follows the last comma outside the quoted attributes.
      final rest = line.replaceAll(_attribute, '');
      final comma = rest.indexOf(',');
      name = _text(comma < 0 ? null : rest.substring(comma + 1)) ??
          _text(attributes['tvg-name']);
      logo = _text(attributes['tvg-logo']);
      group = _text(attributes['group-title']);
      headers = {};
    } else if (line.startsWith('#EXTVLCOPT:')) {
      final option = line.substring('#EXTVLCOPT:'.length);
      final cut = option.indexOf('=');
      if (cut < 0) continue;
      final value = option.substring(cut + 1).trim();
      switch (option.substring(0, cut).trim().toLowerCase()) {
        case 'http-user-agent':
          headers['User-Agent'] = value;
        case 'http-referrer' || 'http-referer':
          headers['Referer'] = value;
        case 'http-origin':
          headers['Origin'] = value;
      }
    } else if (line.startsWith('#EXTGRP:')) {
      group = _text(line.substring('#EXTGRP:'.length)) ?? group;
    } else if (!line.startsWith('#')) {
      var url = line;
      final pipe = line.indexOf('|');
      if (pipe > 0) {
        url = line.substring(0, pipe);
        for (final pair in line.substring(pipe + 1).split('&')) {
          final cut = pair.indexOf('=');
          if (cut <= 0) continue;
          final key = pair.substring(0, cut).trim();
          headers[switch (key.toLowerCase()) {
            'user-agent' => 'User-Agent',
            'referer' || 'referrer' => 'Referer',
            'origin' => 'Origin',
            _ => key,
          }] = Uri.decodeComponent(pair.substring(cut + 1));
        }
      }
      if (_isWeb(url)) {
        channels.add(
          LiveChannel(
            id: url,
            name: name ?? Uri.parse(url).pathSegments.lastOrNull ?? url,
            logo: logo,
            group: group,
            url: url,
            headers: headers,
          ),
        );
      }
      name = logo = group = null;
      headers = {};
    }
  }
  return channels;
}

/// Channels of a JSON list: an array, or an object holding one, of entries
/// with a name and a web address.
List<LiveChannel> parseChannelJson(Object? json) {
  if (json is Map) {
    for (final key in const ['channels', 'items', 'streams', 'data', 'list']) {
      if (json[key] is List) return parseChannelJson(json[key]);
    }
    return const [];
  }
  if (json is! List) return const [];
  Object? first(Map entry, List<String> keys) {
    for (final key in keys) {
      if (entry[key] != null) return entry[key];
    }
    return null;
  }

  final channels = <LiveChannel>[];
  for (final entry in json) {
    if (entry is! Map) continue;
    final url = _text(
      first(entry, const ['url', 'stream', 'stream_url', 'streamUrl', 'link']),
    );
    if (!_isWeb(url)) continue;
    final agent = _text(first(entry, const ['userAgent', 'user_agent']));
    final referer = _text(first(entry, const ['referer', 'referrer']));
    channels.add(
      LiveChannel(
        id: url!,
        name: _text(first(entry, const ['name', 'title', 'channel'])) ?? url,
        logo: _text(first(entry, const ['logo', 'icon', 'image', 'poster'])),
        group: _text(first(entry, const ['group', 'category', 'genre'])),
        url: url,
        headers: {
          ..._stringMap(entry['headers']),
          if (agent != null) 'User-Agent': agent,
          if (referer != null) 'Referer': referer,
        },
      ),
    );
  }
  return channels;
}

/// Works out what [text] is (an add-on manifest, an M3U playlist or a JSON
/// channel list) and reads it. [link] is where it came from, if anywhere.
LiveSource readLiveSource(String text, {String? link, String? name}) {
  final body = text.trimLeft();
  final fallback =
      name ?? (link == null ? null : Uri.tryParse(link)?.host) ?? 'Playlist';
  List<LiveChannel> channels;
  if (body.startsWith('#EXTM3U') || body.contains('#EXTINF')) {
    channels = parseM3u(body);
  } else {
    Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException {
      throw const LiveTvException(LiveTvProblem.unreadable);
    }
    if (json is Map &&
        (json['catalogs'] is List || json['resources'] != null)) {
      // A manifest only says what an add-on offers; the channels come from
      // the address it was served at.
      final base = link == null ? null : addonBase(link);
      if (base == null) throw const LiveTvException(LiveTvProblem.needsLink);
      return parseManifest(json.cast<String, dynamic>(), base, link!);
    }
    channels = parseChannelJson(json);
  }
  if (channels.isEmpty) throw const LiveTvException(LiveTvProblem.unreadable);
  if (channels.length > LiveTv.maxChannels) {
    channels = channels.sublist(0, LiveTv.maxChannels);
  }
  return LiveSource(
    id: link == null ? 'file:$fallback:${channels.length}' : 'list:$link',
    name: fallback,
    link: link,
    channels: channels,
  );
}

/// The Live TV sources the user added, and their favourite channels.
class LiveTv extends ChangeNotifier {
  LiveTv({required OrbitDatabase db, TextFetch? fetch})
      : _db = db,
        _fetch = fetch ?? httpText;

  static const _settingKey = 'media.livetv';
  static const maxChannels = 20000;

  final OrbitDatabase _db;
  final TextFetch _fetch;
  final List<LiveSource> _sources = [];

  /// Favourites, newest first, each with the source it belongs to.
  final List<({String source, LiveChannel channel})> _favourites = [];
  Future<void>? _loading;
  bool _disposed = false;

  List<LiveSource> get sources => List.unmodifiable(_sources);

  /// The sources with channels for the Live TV page.
  List<LiveSource> get liveSources => [
        for (final source in _sources)
          if (source.isLive) source,
      ];

  static const _optionsKey = 'media.streamoptions';

  /// Whether streams are listed best picture first, and whether the first
  /// one starts without asking.
  bool bestFirst = true;
  bool autoPlay = false;

  Future<void> setOptions({bool? bestFirst, bool? autoPlay}) async {
    this.bestFirst = bestFirst ?? this.bestFirst;
    this.autoPlay = autoPlay ?? this.autoPlay;
    _changed(save: false);
    await _db.setSetting(
      _optionsKey,
      jsonEncode({'bestFirst': this.bestFirst, 'autoPlay': this.autoPlay}),
    );
  }

  /// Whether any add-on finds streams for movies or shows.
  bool get findsTitles =>
      _sources.any((s) => s.streamsFor('movie') || s.streamsFor('series'));

  /// What the add-ons offer for a movie, or for one episode of a show,
  /// known by its IMDb id. [others] counts offers the app cannot play.
  /// [torrents] are the torrent offers among them, for a debrid account.
  Future<
      ({
        List<({LiveSource source, LiveStream stream})> streams,
        int others,
        List<({LiveSource source, TorrentOffer torrent})> torrents,
      })> titleStreams(String imdbId, {int? season, int? episode}) async {
    await load();
    final type = season == null ? 'movie' : 'series';
    final id = season == null ? imdbId : '$imdbId:$season:$episode';
    var others = 0;
    final torrents = <({LiveSource source, TorrentOffer torrent})>[];
    final answers = await Future.wait([
      for (final source in _sources)
        if (source.streamsFor(type))
          () async {
            try {
              final body = await _get(_resourceUrl(source, 'stream', type, id));
              others += countOtherStreams(body);
              for (final torrent in parseTorrents(body)) {
                if (torrents.every(
                  (t) =>
                      t.torrent.infoHash != torrent.infoHash ||
                      t.torrent.fileIndex != torrent.fileIndex,
                )) {
                  torrents.add((source: source, torrent: torrent));
                }
              }
              return [
                for (final stream in parseStreams(body))
                  (source: source, stream: stream),
              ];
            } on Object {
              // One add-on being down does not hide the others.
              return const <({LiveSource source, LiveStream stream})>[];
            }
          }(),
    ]);
    final seen = <String>{};
    final streams = [
      for (final answer in answers)
        for (final found in answer)
          if (seen.add(found.stream.url)) found,
    ];
    if (bestFirst) {
      // A stable sort: equal pictures stay in the add-ons' own order.
      final order = {for (final (i, s) in streams.indexed) s: i};
      streams.sort((a, b) {
        final byPicture = streamPicture(b.stream) - streamPicture(a.stream);
        return byPicture != 0 ? byPicture : order[a]! - order[b]!;
      });
      int picture(TorrentOffer t) =>
          streamPicture(LiveStream(url: '', name: t.name, detail: t.detail));
      final place = {for (final (i, t) in torrents.indexed) t: i};
      torrents.sort((a, b) {
        final byPicture = picture(b.torrent) - picture(a.torrent);
        return byPicture != 0 ? byPicture : place[a]! - place[b]!;
      });
    }
    return (streams: streams, others: others, torrents: torrents);
  }

  List<({LiveSource source, LiveChannel channel})> get favourites => [
        for (final entry in _favourites)
          if (sourceOf(entry.source) case final source?)
            (source: source, channel: entry.channel),
      ];

  LiveSource? sourceOf(String id) =>
      _sources.where((s) => s.id == id).firstOrNull;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final options = await _db.getSetting(_optionsKey);
      if (options != null) {
        final json = jsonDecode(options) as Map;
        bestFirst = json['bestFirst'] != false;
        autoPlay = json['autoPlay'] == true;
      }
    } on Object {
      // The defaults stand.
    }
    final raw = await _db.getSetting(_settingKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      for (final source in json['sources'] as List? ?? const []) {
        _sources.add(
          LiveSource.fromJson((source as Map).cast<String, dynamic>()),
        );
      }
      for (final entry in json['favourites'] as List? ?? const []) {
        _favourites.add(
          (
            source: '${(entry as Map)['source']}',
            channel: LiveChannel.fromJson(
              (entry['channel'] as Map).cast<String, dynamic>(),
            ),
          ),
        );
      }
    } on Object {
      // A damaged setting starts empty rather than blocking the screen.
    }
    _changed(save: false);
  }

  void _changed({bool save = true}) {
    if (_disposed) return;
    notifyListeners();
    if (save) unawaited(_save());
  }

  Future<void> _save() => _db.setSetting(
        _settingKey,
        jsonEncode({
          'sources': [for (final s in _sources) s.toJson()],
          'favourites': [
            for (final f in _favourites)
              {'source': f.source, 'channel': f.channel.toJson()},
          ],
        }),
      );

  Future<String> _get(Uri url) async {
    try {
      return await _fetch(url);
    } on Object {
      throw const LiveTvException(LiveTvProblem.offline);
    }
  }

  void _put(LiveSource source) {
    final at = _sources.indexWhere((s) => s.id == source.id);
    if (at < 0) {
      _sources.add(source);
    } else {
      _sources[at] = source;
    }
    _changed();
  }

  /// Adds the add-on or playlist at [link], or reads it again.
  Future<LiveSource> addLink(String link) async {
    await load();
    var text = link.trim();
    if (text.startsWith('stremio://')) {
      text = 'https://${text.substring('stremio://'.length)}';
    }
    final url = Uri.tryParse(text);
    if (url == null || !_isWeb(text)) {
      throw const LiveTvException(LiveTvProblem.unreadable);
    }
    final source = readLiveSource(await _get(url), link: text);
    _put(source);
    return source;
  }

  /// Adds a playlist from the text of a picked file.
  Future<LiveSource> addFile(String text, String name) async {
    await load();
    final source = readLiveSource(text, name: name);
    _put(source);
    return source;
  }

  Future<void> remove(String id) async {
    _sources.removeWhere((s) => s.id == id);
    _favourites.removeWhere((f) => f.source == id);
    _changed();
  }

  /// One page of an add-on catalog.
  Future<List<LiveChannel>> channels(
    LiveSource source,
    LiveCatalog catalog, {
    String? genre,
    String? search,
    int skip = 0,
  }) async {
    final url = catalogUrl(
      source,
      catalog,
      genre: genre,
      search: search,
      skip: skip,
    );
    try {
      return parseCatalog(await _get(url));
    } on FormatException {
      throw const LiveTvException(LiveTvProblem.unreadable);
    }
  }

  /// Every list of an add-on as one, each channel once: a channel that
  /// appears under several lists keeps them all, so its streams can be
  /// gathered from each.
  Future<List<LiveChannel>> everything(LiveSource source) async {
    var failed = 0;
    final pages = await Future.wait([
      for (final catalog in source.catalogs)
        channels(source, catalog).catchError((Object _) {
          failed++;
          return const <LiveChannel>[];
        }),
    ]);
    if (failed == source.catalogs.length && failed > 0) {
      throw const LiveTvException(LiveTvProblem.offline);
    }
    return mergeChannels(pages.expand((page) => page));
  }

  /// The ways to play [channel].
  Future<List<LiveStream>> streams(
    LiveSource source,
    LiveChannel channel,
  ) async {
    final direct = channel.url;
    if (direct != null) {
      return [LiveStream(url: direct, headers: channel.headers)];
    }
    final refs = [(type: channel.type, id: channel.id), ...channel.also];
    final answers = await Future.wait([
      for (final ref in refs.take(12)) _streamsOf(source, ref.type, ref.id),
    ]);
    final seen = <String>{};
    return [
      for (final answer in answers)
        for (final stream in answer)
          if (seen.add(stream.url)) stream,
    ];
  }

  Future<List<LiveStream>> _streamsOf(
    LiveSource source,
    String type,
    String id,
  ) async {
    try {
      final found =
          parseStreams(await _get(_resourceUrl(source, 'stream', type, id)));
      if (found.isNotEmpty) return found;
      // Some add-ons file the streams under a video of the channel.
      final meta = jsonDecode(
        await _get(_resourceUrl(source, 'meta', type, id)),
      );
      final inner = meta is Map ? meta['meta'] : null;
      final videos = inner is Map ? inner['videos'] : null;
      final video = videos is List && videos.isNotEmpty ? videos.first : null;
      final videoId = video is Map ? _text(video['id']) : null;
      if (videoId == null || videoId == id) return const [];
      return parseStreams(
        await _get(_resourceUrl(source, 'stream', type, videoId)),
      );
    } on Object {
      // This list has nothing for the channel; the others may.
      return const [];
    }
  }

  bool isFavourite(LiveSource source, LiveChannel channel) => _favourites
      .any((f) => f.source == source.id && f.channel.id == channel.id);

  void toggleFavourite(LiveSource source, LiveChannel channel) {
    if (isFavourite(source, channel)) {
      _favourites.removeWhere(
        (f) => f.source == source.id && f.channel.id == channel.id,
      );
    } else {
      _favourites.insert(0, (source: source.id, channel: channel));
    }
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
