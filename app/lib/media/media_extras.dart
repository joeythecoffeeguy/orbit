/// Cast, trailers, intro timestamps and outside subtitles for one title.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../viewer/external_subtitles.dart';
import '../viewer/media_tracks.dart';
import 'media_models.dart';

/// Fetches one URL and returns its body as text.
typedef TextFetch = Future<String> Function(Uri url);

class MediaHttpException implements Exception {
  const MediaHttpException(this.status);

  /// HTTP status, or 0 when the request never got an answer.
  final int status;

  @override
  String toString() => 'MediaHttpException: $status';
}

Future<String> httpText(Uri url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(url);
    request.headers.set(
      HttpHeaders.userAgentHeader,
      'OrbitMedia/1 (+https://github.com/joeythecoffeeguy/orbit)',
    );
    final response = await request.close().timeout(const Duration(seconds: 20));
    if (response.statusCode != HttpStatus.ok) {
      throw MediaHttpException(response.statusCode);
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 20))) {
      bytes.add(chunk);
      if (bytes.length > 8 * 1024 * 1024) throw const MediaHttpException(0);
    }
    return utf8.decode(bytes.takeBytes(), allowMalformed: true);
  } on MediaHttpException {
    rethrow;
  } on Object {
    throw const MediaHttpException(0);
  } finally {
    client.close(force: true);
  }
}

typedef CastMember = ({
  int id,
  String name,
  String character,
  String? photoPath,
});

typedef Trailer = ({String name, String youtubeKey});

/// What a title page shows beyond the poster and overview.
class TitleDetails {
  const TitleDetails({
    this.imdbId,
    this.runtimeMinutes,
    this.genres = const [],
    this.cast = const [],
    this.trailers = const [],
  });

  final String? imdbId;
  final int? runtimeMinutes;
  final List<String> genres;
  final List<CastMember> cast;
  final List<Trailer> trailers;

  /// Reads a TMDB movie or show answer that has `credits`, `videos` and, for
  /// shows, `external_ids` appended.
  static TitleDetails parse(Map<String, dynamic> json) {
    final external = json['external_ids'];
    final imdb = json['imdb_id'] ?? (external is Map ? external['imdb_id'] : 0);
    final runtimes = json['episode_run_time'];
    final runtime = json['runtime'] ??
        (runtimes is List && runtimes.isNotEmpty ? runtimes.first : null);
    final credits = json['credits'];
    final videos = json['videos'];
    final trailers = <Trailer>[
      for (final video
          in (videos is Map ? videos['results'] : null) as List? ?? const [])
        if (video is Map &&
            video['site'] == 'YouTube' &&
            video['key'] is String &&
            (video['type'] == 'Trailer' || video['type'] == 'Teaser'))
          (
            name: video['name'] as String? ?? '',
            youtubeKey: video['key'] as String,
          ),
    ];
    return TitleDetails(
      imdbId: imdb is String && imdb.startsWith('tt') ? imdb : null,
      runtimeMinutes: runtime is int && runtime > 0 ? runtime : null,
      genres: [
        for (final genre in json['genres'] as List? ?? const [])
          if (genre is Map && genre['name'] is String) genre['name'] as String,
      ],
      cast: [
        for (final person
            in ((credits is Map ? credits['cast'] : null) as List? ?? const [])
                .take(20))
          if (person is Map && person['id'] is int)
            (
              id: person['id'] as int,
              name: person['name'] as String? ?? '',
              character: person['character'] as String? ?? '',
              photoPath: person['profile_path'] as String?,
            ),
      ],
      trailers: trailers.take(4).toList(),
    );
  }
}

enum SkipKind { intro, recap, outro }

/// A stretch of a video that can be skipped.
typedef SkipSegment = ({SkipKind kind, Duration start, Duration end});

/// The IntroDB address for a movie, or for one episode of a show.
Uri introUrl(String imdbId, {int? season, int? episode}) =>
    Uri.https('api.introdb.app', '/segments', {
      'imdb_id': imdbId,
      if (season != null && episode != null) ...{
        'season': '$season',
        'episode': '$episode',
      } else
        'is_movie': 'true',
    });

/// Reads an IntroDB answer. Segments nobody has timed are left out.
List<SkipSegment> parseSkipSegments(String body) {
  final json = jsonDecode(body);
  if (json is! Map) return const [];
  final found = <SkipSegment>[];
  for (final kind in SkipKind.values) {
    final segment = json[kind.name];
    if (segment is! Map) continue;
    final start = segment['start_ms'];
    final end = segment['end_ms'];
    if (start is! num || end is! num || end - start < 3000) continue;
    found.add(
      (
        kind: kind,
        start: Duration(milliseconds: start.round()),
        end: Duration(milliseconds: end.round()),
      ),
    );
  }
  return found;
}

/// The subtitle list address for a movie, or for one episode of a show.
Uri subtitlesUrl(String imdbId, {int? season, int? episode}) => Uri.https(
      'opensubtitles-v3.strem.io',
      season != null && episode != null
          ? '/subtitles/series/$imdbId:$season:$episode.json'
          : '/subtitles/movie/$imdbId.json',
    );

/// Reads the subtitle list: English first, then by language name, and within
/// a language the releases closest to [fileName], a few of each.
List<ExternalSubtitle> parseSubtitleList(String body, String fileName) {
  Set<String> words(String text) => text
      .toLowerCase()
      .split(RegExp('[^a-z0-9]+'))
      .where((w) => w.length > 1)
      .toSet();
  final wanted = words(fileName);
  final json = jsonDecode(body);
  final byLanguage = <String, List<(int, ExternalSubtitle)>>{};
  for (final entry
      in (json is Map ? json['subtitles'] : null) as List? ?? const []) {
    if (entry is! Map) continue;
    final url = Uri.tryParse(entry['url'] as String? ?? '');
    final code = entry['lang'] as String? ?? '';
    if (url == null || !url.isScheme('https') || code.isEmpty) continue;
    final release = (entry['movieReleaseName'] ??
            entry['subtitleFileName'] ??
            '') as String? ??
        '';
    final language = languageName(code) ?? code;
    byLanguage.putIfAbsent(language, () => []).add(
      (
        words(release).intersection(wanted).length,
        (language: language, release: release, url: url),
      ),
    );
  }
  final languages = byLanguage.keys.toList()
    ..sort((a, b) {
      if (a == 'English' || b == 'English') return a == 'English' ? -1 : 1;
      return a.compareTo(b);
    });
  return [
    for (final language in languages)
      ...(byLanguage[language]!..sort((a, b) => b.$1.compareTo(a.$1)))
          .take(6)
          .map((scored) => scored.$2),
  ];
}

/// Finds subtitles for one title on the open subtitle addon.
class AddonSubtitles implements ExternalSubtitleProvider {
  AddonSubtitles({
    required this.imdbId,
    required this.fileName,
    this.season,
    this.episode,
    TextFetch? fetch,
  }) : _fetch = fetch ?? httpText;

  /// Resolved when first needed; null when the title has no IMDb id.
  final Future<String?> Function() imdbId;
  final String fileName;
  final int? season;
  final int? episode;
  final TextFetch _fetch;

  @override
  Future<List<ExternalSubtitle>> list() async {
    final id = await imdbId();
    if (id == null) return const [];
    return parseSubtitleList(
      await _fetch(subtitlesUrl(id, season: season, episode: episode)),
      fileName,
    );
  }

  @override
  Future<String> load(ExternalSubtitle subtitle) => _fetch(subtitle.url);
}

/// Sorts a person's credits into titles, best known first.
List<TitleInfo> parsePersonTitles(Map<String, dynamic> json) {
  final seen = <String>{};
  final scored = <(num, TitleInfo)>[];
  for (final raw in json['cast'] as List? ?? const []) {
    if (raw is! Map || raw['id'] is! int) continue;
    final movie = raw['media_type'] == 'movie';
    if (!movie && raw['media_type'] != 'tv') continue;
    final date =
        (raw[movie ? 'release_date' : 'first_air_date'] as String?) ?? '';
    final title = TitleInfo(
      tmdbId: raw['id'] as int,
      kind: movie ? MediaKind.movie : MediaKind.tv,
      name: (raw[movie ? 'title' : 'name'] as String?) ?? '',
      year: int.tryParse(date.split('-').first),
      posterPath: raw['poster_path'] as String?,
      backdropPath: raw['backdrop_path'] as String?,
      overview: raw['overview'] as String? ?? '',
      rating: (raw['vote_average'] as num?)?.toDouble() ?? 0,
    );
    if (title.name.isEmpty || !seen.add(title.key)) continue;
    scored.add(((raw['popularity'] as num?) ?? 0, title));
  }
  scored.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final entry in scored.take(60)) entry.$2];
}
