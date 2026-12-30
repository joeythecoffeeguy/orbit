import 'dart:convert';
import 'dart:io';

import 'media_extras.dart';
import 'media_models.dart';

/// Fetches one URL and returns the decoded JSON object.
typedef TmdbFetch = Future<Map<String, dynamic>> Function(
  Uri url,
  Map<String, String> headers,
);

class TmdbException implements Exception {
  const TmdbException(this.status);

  /// HTTP status, or 0 when the request never got an answer.
  final int status;

  bool get badToken => status == 401;

  @override
  String toString() => 'TmdbException: $status';
}

const tmdbAttribution =
    'This product uses the TMDB API but is not endorsed or certified by TMDB.';

String? tmdbImageUrl(String? path, {String size = 'w342'}) =>
    path == null ? null : 'https://image.tmdb.org/t/p/$size$path';

class TmdbClient {
  TmdbClient({required String token, TmdbFetch? fetch})
      : _token = token.trim(),
        _fetch = fetch ?? _httpFetch;

  final String _token;
  final TmdbFetch _fetch;

  /// A 32 character value is a v3 API key, anything longer a read token.
  bool get _isKey => _token.length == 32;

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, String> query = const {},
  ]) =>
      _fetch(
        Uri.https('api.themoviedb.org', '/3/$path', {
          ...query,
          if (_isKey) 'api_key': _token,
        }),
        {if (!_isKey) 'authorization': 'Bearer $_token'},
      );

  Future<List<TitleInfo>> trending(MediaKind kind) async =>
      _titles(await _get('trending/${kind.name}/week'), kind);

  Future<List<TitleInfo>> popular(MediaKind kind) async =>
      _titles(await _get('${kind.name}/popular'), kind);

  /// Everything TMDB offers for [title], best first.
  Future<List<TitleInfo>> find(MediaKind kind, String title,
          {int? year}) async =>
      _titles(
        await _get('search/${kind.name}', {
          'query': title,
          if (year != null)
            kind == MediaKind.movie ? 'year' : 'first_air_date_year': '$year',
        }),
        kind,
      );

  /// Best match for a parsed filename, preferring an exact name. With
  /// [exact], anything else counts as no match.
  Future<TitleInfo?> search(
    MediaKind kind,
    String title, {
    int? year,
    bool exact = false,
  }) async {
    var results = await find(kind, title, year: year);
    if (results.isEmpty && year != null) results = await find(kind, title);
    if (results.isEmpty) return null;
    String plain(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
    for (final result in results) {
      if (plain(result.name) == plain(title)) return result;
    }
    return exact ? null : results.first;
  }

  /// The movies that carry exactly the name [title], best known first.
  Future<List<TitleInfo>> sameName(String title) async {
    String plain(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
    return [
      for (final result in await find(MediaKind.movie, title))
        if (plain(result.name) == plain(title)) result,
    ].take(5).toList();
  }

  /// Cast, trailers, runtime, genres and the IMDb id of one title.
  Future<TitleDetails> details(MediaKind kind, int id) async =>
      TitleDetails.parse(
        await _get('${kind.name}/$id', {
          'append_to_response': kind == MediaKind.movie
              ? 'credits,videos'
              : 'credits,videos,external_ids',
        }),
      );

  /// When a show's last and next episodes air, or when a movie comes out.
  Future<List<Airing>> airings(MediaKind kind, int id) async =>
      parseAirings(kind, await _get('${kind.name}/$id'));

  /// The title an add-on names: an IMDb id (`tt…`), `tmdb:<id>`, or
  /// failing those the best match for its name.
  Future<TitleInfo?> resolve(MediaKind kind, String id, String name) async {
    if (id.startsWith('tt')) {
      final json = await _get('find/${id.split(':').first}', {
        'external_source': 'imdb_id',
      });
      for (final other in [kind, ...MediaKind.values]) {
        final found = _titles(
          {'results': json['${other.name}_results']},
          other,
        );
        if (found.isNotEmpty) return found.first;
      }
      return null;
    }
    final number = id.startsWith('tmdb:')
        ? int.tryParse(id.substring(5).split(':').first)
        : null;
    if (number != null) {
      return _titles(
        {
          'results': [await _get('${kind.name}/$number')],
        },
        kind,
      ).firstOrNull;
    }
    return name.isEmpty ? null : (await find(kind, name)).firstOrNull;
  }

  List<({int id, String name})> _named(Object? list) => [
        for (final raw in list as List? ?? const [])
          if (raw is Map && raw['id'] is int)
            (id: raw['id'] as int, name: raw['name'] as String? ?? ''),
      ];

  /// Film series ("collections" on TMDB) matching [query].
  Future<List<({int id, String name})>> searchCollections(String query) async =>
      _named((await _get('search/collection', {'query': query}))['results']);

  /// Studios and production companies matching [query].
  Future<List<({int id, String name})>> searchCompanies(String query) async =>
      _named((await _get('search/company', {'query': query}))['results']);

  Future<List<({int id, String name})>> genres(MediaKind kind) async =>
      _named((await _get('genre/${kind.name}/list'))['genres']);

  /// The films of one series, in TMDB's order.
  Future<List<TitleInfo>> collectionParts(int id) async => _titles(
        {'results': (await _get('collection/$id'))['parts']},
        MediaKind.movie,
      );

  /// The most popular titles of a studio or a genre.
  Future<List<TitleInfo>> discover(
    MediaKind kind, {
    int? company,
    int? genre,
  }) async =>
      _titles(
        await _get('discover/${kind.name}', {
          'sort_by': 'popularity.desc',
          if (company != null) 'with_companies': '$company',
          if (genre != null) 'with_genres': '$genre',
        }),
        kind,
      );

  /// The movies and shows of a public TMDB list.
  Future<List<TitleInfo>> list(int id) async {
    final items = (await _get('list/$id'))['items'] as List? ?? const [];
    return [
      for (final raw in items)
        if (raw is Map)
          ..._titles(
            {
              'results': [raw],
            },
            raw['media_type'] == 'tv' ? MediaKind.tv : MediaKind.movie,
          ),
    ];
  }

  /// The movies and shows a person appeared in.
  Future<List<TitleInfo>> personTitles(int personId) async =>
      parsePersonTitles(await _get('person/$personId/combined_credits'));

  /// Season numbers of a show, without the specials season.
  Future<List<int>> seasons(int showId) async {
    final json = await _get('tv/$showId');
    return [
      for (final season in (json['seasons'] as List? ?? const []))
        if (season is Map && (season['season_number'] as int? ?? 0) > 0)
          season['season_number'] as int,
    ];
  }

  Future<List<EpisodeInfo>> episodes(int showId, int season) async {
    final json = await _get('tv/$showId/season/$season');
    return [
      for (final episode in (json['episodes'] as List? ?? const []))
        if (episode is Map)
          EpisodeInfo(
            number: episode['episode_number'] as int,
            name: episode['name'] as String? ?? '',
            stillPath: episode['still_path'] as String?,
            runtimeMinutes: episode['runtime'] as int?,
          ),
    ];
  }

  List<TitleInfo> _titles(Map<String, dynamic> json, MediaKind kind) {
    final movie = kind == MediaKind.movie;
    return [
      for (final raw in (json['results'] as List? ?? const []))
        if (raw is Map)
          TitleInfo(
            tmdbId: raw['id'] as int,
            kind: kind,
            name: (raw[movie ? 'title' : 'name'] as String?) ?? '',
            year: int.tryParse(
              ((raw[movie ? 'release_date' : 'first_air_date'] as String?) ??
                      '')
                  .split('-')
                  .first,
            ),
            posterPath: raw['poster_path'] as String?,
            backdropPath: raw['backdrop_path'] as String?,
            overview: raw['overview'] as String? ?? '',
            rating: (raw['vote_average'] as num?)?.toDouble() ?? 0,
          ),
    ];
  }

  static Future<Map<String, dynamic>> _httpFetch(
    Uri url,
    Map<String, String> headers,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(url);
      headers.forEach(request.headers.set);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw TmdbException(response.statusCode);
      }
      return Map<String, dynamic>.from(jsonDecode(body) as Map);
    } on TmdbException {
      rethrow;
    } on Object {
      // The URL can carry the key, so the original error is dropped.
      throw const TmdbException(0);
    } finally {
      client.close(force: true);
    }
  }
}

/// A day something airs: an episode, or a movie when [season] is null.
typedef Airing = ({DateTime date, int? season, int? episode, String name});

/// Reads the release date of a TMDB movie answer, or the last and next
/// episodes of a show answer.
List<Airing> parseAirings(MediaKind kind, Map<String, dynamic> json) {
  DateTime? day(Object? raw) =>
      raw is String && raw.length >= 10 ? DateTime.tryParse(raw) : null;
  if (kind == MediaKind.movie) {
    final date = day(json['release_date']);
    return [
      if (date != null) (date: date, season: null, episode: null, name: ''),
    ];
  }
  return [
    for (final key in const ['last_episode_to_air', 'next_episode_to_air'])
      if (json[key] case final Map episode)
        if (day(episode['air_date']) case final date?)
          (
            date: date,
            season: episode['season_number'] as int?,
            episode: episode['episode_number'] as int?,
            name: episode['name'] as String? ?? '',
          ),
  ];
}
