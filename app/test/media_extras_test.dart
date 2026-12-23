import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/media/media_extras.dart';
import 'package:orbit/media/media_models.dart';
import 'package:orbit/viewer/external_subtitles.dart';

void main() {
  test('title details read cast, trailers, runtime and the IMDb id', () {
    final movie = TitleDetails.parse({
      'imdb_id': 'tt7975244',
      'runtime': 123,
      'genres': [
        {'name': 'Adventure'},
        {'name': 'Comedy'},
      ],
      'credits': {
        'cast': [
          {
            'id': 18918,
            'name': 'Dwayne Johnson',
            'character': 'Dr. Smolder Bravestone',
            'profile_path': '/dj.jpg',
          },
          {'name': 'No id'},
        ],
      },
      'videos': {
        'results': [
          {'site': 'YouTube', 'type': 'Trailer', 'key': 'abc', 'name': 'Main'},
          {'site': 'YouTube', 'type': 'Featurette', 'key': 'no', 'name': 'x'},
          {'site': 'Vimeo', 'type': 'Trailer', 'key': 'no', 'name': 'x'},
        ],
      },
    });
    expect(movie.imdbId, 'tt7975244');
    expect(movie.runtimeMinutes, 123);
    expect(movie.genres, ['Adventure', 'Comedy']);
    expect(movie.cast.single.name, 'Dwayne Johnson');
    expect(movie.trailers.single.youtubeKey, 'abc');

    final show = TitleDetails.parse({
      'episode_run_time': [47],
      'external_ids': {'imdb_id': 'tt0903747'},
    });
    expect(show.imdbId, 'tt0903747');
    expect(show.runtimeMinutes, 47);
    expect(TitleDetails.parse(const {}).imdbId, isNull);
  });

  test('skip times come from IntroDB and untimed parts are left out', () {
    expect(
      introUrl('tt0903747', season: 1, episode: 2).toString(),
      'https://api.introdb.app/segments?imdb_id=tt0903747&season=1&episode=2',
    );
    expect(
      introUrl('tt0371746').queryParameters,
      {'imdb_id': 'tt0371746', 'is_movie': 'true'},
    );
    final segments = parseSkipSegments(
      jsonEncode({
        'intro': {'start_ms': 2500, 'end_ms': 58000},
        'recap': null,
        'outro': {'start_ms': 100, 'end_ms': 900},
      }),
    );
    expect(segments, hasLength(1));
    expect(segments.single.kind, SkipKind.intro);
    expect(segments.single.end, const Duration(seconds: 58));
    expect(parseSkipSegments('[]'), isEmpty);
  });

  test('subtitle list puts English and the closest release first', () {
    expect(
      subtitlesUrl('tt1', season: 2, episode: 3).path,
      '/subtitles/series/tt1:2:3.json',
    );
    expect(subtitlesUrl('tt1').path, '/subtitles/movie/tt1.json');
    final list = parseSubtitleList(
      jsonEncode({
        'subtitles': [
          {
            'lang': 'spa',
            'url': 'https://subs.example/1',
            'movieReleaseName': 'Film.2019.720p.WEB',
          },
          {
            'lang': 'eng',
            'url': 'https://subs.example/2',
            'movieReleaseName': 'Film.2019.1080p.BluRay',
          },
          {
            'lang': 'eng',
            'url': 'https://subs.example/3',
            'movieReleaseName': 'Film.2019.720p.WEB.x264',
          },
          {'lang': 'eng', 'url': 'http://plain.example/4'},
        ],
      }),
      'Film.2019.720p.WEB.x264.mkv',
    );
    expect(
      [for (final s in list) s.url.path],
      ['/3', '/2', '/1'],
    );
    expect(list.first.language, 'English');
    expect(list.last.language, 'Spanish');
  });

  test('addon subtitles need an IMDb id and load the picked file', () async {
    final asked = <Uri>[];
    Future<String> fetch(Uri url) async {
      asked.add(url);
      return url.host == 'subs.example'
          ? '1\n00:00:01,000 --> 00:00:02,000\nHi'
          : jsonEncode({
              'subtitles': [
                {'lang': 'eng', 'url': 'https://subs.example/a'},
              ],
            });
    }

    final none = AddonSubtitles(
      imdbId: () async => null,
      fileName: 'a.mkv',
      fetch: fetch,
    );
    expect(await none.list(), isEmpty);
    expect(asked, isEmpty);

    final some = AddonSubtitles(
      imdbId: () async => 'tt9',
      fileName: 'a.mkv',
      season: 1,
      episode: 4,
      fetch: fetch,
    );
    final found = await some.list();
    expect(asked.single.path, '/subtitles/series/tt9:1:4.json');
    expect(parseSubtitles(await some.load(found.single)).single.text, 'Hi');
  });

  test('a person\'s titles are best known first, without duplicates', () {
    final titles = parsePersonTitles({
      'cast': [
        {'id': 1, 'media_type': 'movie', 'title': 'Small', 'popularity': 2},
        {
          'id': 2,
          'media_type': 'tv',
          'name': 'Big',
          'popularity': 9,
          'first_air_date': '2008-01-20',
        },
        {'id': 2, 'media_type': 'tv', 'name': 'Big', 'popularity': 9},
        {'id': 3, 'media_type': 'person', 'name': 'x'},
      ],
    });
    expect([for (final t in titles) t.name], ['Big', 'Small']);
    expect(titles.first.kind, MediaKind.tv);
    expect(titles.first.year, 2008);
  });

  test('subtitle files: SubRip and WebVTT, markup removed', () {
    final cues = parseSubtitles(
      '\uFEFF1\r\n00:00:01,000 --> 00:00:03,500\r\n<i>Hello</i>\r\nthere\r\n'
      '\r\n2\r\n00:01:00,000 --> 00:01:02,000\r\n{\\an8}Up top\r\n\r\n'
      'junk without a time\r\n',
    );
    expect(cues, hasLength(2));
    expect(cues.first.text, 'Hello\nthere');
    expect(cues.last.text, 'Up top');
    expect(cuesAt(cues, const Duration(seconds: 2)), ['Hello\nthere']);
    expect(cuesAt(cues, const Duration(seconds: 10)), isEmpty);

    final vtt = parseSubtitles(
      'WEBVTT\n\n00:00:05.000 --> 00:00:06.250 align:start\nLine\n',
    );
    expect(vtt.single.start, const Duration(seconds: 5));
    expect(vtt.single.end, const Duration(milliseconds: 6250));
  });
}
