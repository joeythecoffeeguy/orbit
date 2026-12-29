import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/media/live_proxy.dart';
import 'package:orbit/media/live_tv.dart';

const _manifest = {
  'id': 'org.example.live',
  'name': 'Example Live',
  'logo': 'https://example.org/logo.png',
  'resources': ['catalog', 'stream'],
  'types': ['tv', 'movie'],
  'catalogs': [
    {
      'type': 'tv',
      'id': 'news',
      'name': 'News',
      'extra': [
        {
          'name': 'genre',
          'options': ['World', 'Local'],
        },
        {'name': 'search'},
        {'name': 'skip'},
      ],
    },
    {'type': 'movie', 'id': 'films', 'name': 'Films'},
    {
      'type': 'tv',
      'id': 'needs',
      'name': 'Needs a search',
      'extra': [
        {'name': 'search', 'isRequired': true},
      ],
    },
  ],
};

const _catalog = {
  'metas': [
    {
      'id': 'ch:1',
      'type': 'tv',
      'name': 'Harbour News',
      'poster': 'https://example.org/1.png',
      'genres': ['World'],
    },
    {
      'id': 'ev:2',
      'type': 'other',
      'name': 'Cup Final',
      'behaviorHints': {'defaultVideoId': 'ev:2:video'},
    },
  ],
};

const _streams = {
  'streams': [
    {'name': 'Support us', 'externalUrl': 'https://example.org/donate'},
    {
      'name': 'HD',
      'title': 'Main feed',
      'url': 'https://cdn.example.org/live/1.m3u8',
      'behaviorHints': {
        'notWebReady': true,
        'proxyHeaders': {
          'request': {'Referer': 'https://example.org/'},
        },
      },
    },
    {'name': 'Torrent', 'infoHash': 'abc'},
  ],
};

void main() {
  test('a manifest becomes a source with its live catalogs', () {
    final source = readLiveSource(
      jsonEncode(_manifest),
      link: 'https://addon.example.org/u/abc/manifest.json',
    );
    expect(source.isAddon, isTrue);
    expect(source.name, 'Example Live');
    expect(source.base, 'https://addon.example.org/u/abc');
    // Films are not live, and a catalog that demands a search cannot be
    // listed.
    expect(source.catalogs.map((c) => c.id), ['news']);
    final news = source.catalogs.single;
    expect(news.genres, ['World', 'Local']);
    expect(news.searchable, isTrue);
    expect(
      '${catalogUrl(source, news)}',
      'https://addon.example.org/u/abc/catalog/tv/news.json',
    );
    expect(
      '${catalogUrl(source, news, genre: 'World', search: 'a b', skip: 40)}',
      'https://addon.example.org/u/abc/catalog/tv/news/'
          'genre=World&search=a%20b&skip=40.json',
    );
    expect(
      '${addonBase('stremio://addon.example.org/manifest.json')}',
      'https://addon.example.org',
    );
  });

  test('a manifest file without its address is refused', () {
    expect(
      () => readLiveSource(jsonEncode(_manifest), name: 'manifest.json'),
      throwsA(
        isA<LiveTvException>()
            .having((e) => e.problem, 'problem', LiveTvProblem.needsLink),
      ),
    );
    expect(
      () => readLiveSource('<html>', name: 'page'),
      throwsA(
        isA<LiveTvException>()
            .having((e) => e.problem, 'problem', LiveTvProblem.unreadable),
      ),
    );
  });

  test('catalog and stream answers are read', () {
    final channels = parseCatalog(jsonEncode(_catalog));
    expect(channels.map((c) => c.name), ['Harbour News', 'Cup Final']);
    expect(channels.first.logo, 'https://example.org/1.png');
    expect(channels.last.id, 'ev:2:video');
    expect(channels.last.type, 'other');

    final stream = parseStreams(jsonEncode(_streams)).single;
    expect(stream.url, 'https://cdn.example.org/live/1.m3u8');
    expect(stream.detail, 'Main feed');
    expect(stream.headers, {'Referer': 'https://example.org/'});
  });

  test('M3U playlists give names, logos, groups and headers', () {
    final channels = parseM3u('''
#EXTM3U
#EXTINF:-1 tvg-id="one" tvg-logo="https://example.org/one.png" group-title="News, World",Channel One HD
#EXTVLCOPT:http-user-agent=Player/1
#EXTVLCOPT:http-referrer=https://example.org/
https://cdn.example.org/one.m3u8
#EXTINF:-1,Channel Two
http://cdn.example.org/two.ts|User-Agent=Two%2F2&Referer=https://two.example/
#EXTINF:-1,Not a web address
rtmp://cdn.example.org/three
''');
    expect(channels, hasLength(2));
    expect(channels[0].name, 'Channel One HD');
    expect(channels[0].group, 'News, World');
    expect(channels[0].logo, 'https://example.org/one.png');
    expect(channels[0].headers, {
      'User-Agent': 'Player/1',
      'Referer': 'https://example.org/',
    });
    expect(channels[1].url, 'http://cdn.example.org/two.ts');
    expect(channels[1].headers, {
      'User-Agent': 'Two/2',
      'Referer': 'https://two.example/',
    });
  });

  test('JSON channel lists are read in their common shapes', () {
    final source = readLiveSource(
      jsonEncode({
        'channels': [
          {
            'title': 'Alpha',
            'stream_url': 'https://cdn.example.org/a.m3u8',
            'icon': 'https://example.org/a.png',
            'category': 'Sport',
            'referer': 'https://example.org/',
          },
          {'name': 'No address'},
        ],
      }),
      name: 'mine.json',
    );
    expect(source.isAddon, isFalse);
    expect(source.name, 'mine.json');
    expect(source.groups, ['Sport']);
    final channel = source.channels.single;
    expect(channel.name, 'Alpha');
    expect(channel.headers, {'Referer': 'https://example.org/'});
  });

  test('sources and favourites are kept, and add-on channels play', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final asked = <String>[];
    Future<String> fetch(Uri url) async {
      asked.add(url.path);
      if (url.path.endsWith('/manifest.json')) return jsonEncode(_manifest);
      if (url.path.contains('/catalog/')) return jsonEncode(_catalog);
      if (url.path.contains('/stream/tv/')) return jsonEncode(_streams);
      if (url.path.contains('/stream/other/ev%3A2%3Avideo')) {
        return jsonEncode({'streams': <Object>[]});
      }
      throw const HttpException('missing');
    }

    final live = LiveTv(db: db, fetch: fetch);
    final source =
        await live.addLink('https://addon.example.org/manifest.json');
    // Adding it twice reads it again rather than listing it twice.
    await live.addLink('https://addon.example.org/manifest.json');
    expect(live.sources, hasLength(1));

    final channels = await live.channels(source, source.catalogs.single);
    final streams = await live.streams(source, channels.first);
    expect(streams.single.url, 'https://cdn.example.org/live/1.m3u8');
    expect(asked.last, '/stream/tv/ch%3A1.json');
    // No stream and no other video to try: nothing to play, not an error.
    expect(await live.streams(source, channels.last), isEmpty);

    live.toggleFavourite(source, channels.first);
    await live.addFile('#EXTM3U\n#EXTINF:-1,One\nhttps://x.example/1', 'my');
    await Future<void>.delayed(Duration.zero);

    final reopened = LiveTv(db: db, fetch: fetch);
    await reopened.load();
    expect(reopened.sources.map((s) => s.name), ['Example Live', 'my']);
    expect(reopened.favourites.single.channel.name, 'Harbour News');
    await reopened.remove(source.id);
    expect(reopened.favourites, isEmpty);
    expect(
      () => live.addLink('not a link'),
      throwsA(isA<LiveTvException>()),
    );
    live.dispose();
    reopened.dispose();
  });

  test('the lists of an add-on fold into one, and so do their streams',
      () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    Future<String> fetch(Uri url) async {
      final path = Uri.decodeFull(url.path);
      if (path.endsWith('/manifest.json')) {
        return jsonEncode({
          'name': 'Two lists',
          'resources': ['catalog', 'stream'],
          'catalogs': [
            {'type': 'tv', 'id': 'a', 'name': 'A'},
            {'type': 'tv', 'id': 'b', 'name': 'B'},
            {'type': 'tv', 'id': 'down', 'name': 'Down'},
          ],
        });
      }
      Map<String, Object> meta(String id, String name, [String? poster]) => {
            'id': id,
            'type': 'tv',
            'name': name,
            if (poster != null) 'poster': poster
          };
      if (path.endsWith('/catalog/tv/a.json')) {
        return jsonEncode({
          'metas': [meta('a1', '🔴 Cup Final'), meta('a2', 'Only in A')],
        });
      }
      if (path.endsWith('/catalog/tv/b.json')) {
        return jsonEncode({
          'metas': [meta('b1', 'Cup  final', 'https://example.org/cup.png')],
        });
      }
      Map<String, Object> stream(String url) => {'url': url};
      if (path.endsWith('/stream/tv/a1.json')) {
        return jsonEncode({
          'streams': [
            stream('https://x.example/1'),
            stream('https://x.example/2')
          ],
        });
      }
      if (path.endsWith('/stream/tv/b1.json')) {
        return jsonEncode({
          'streams': [
            stream('https://x.example/2'),
            stream('https://x.example/3')
          ],
        });
      }
      throw const HttpException('down');
    }

    final live = LiveTv(db: db, fetch: fetch);
    addTearDown(live.dispose);
    final source =
        await live.addLink('https://addon.example.org/manifest.json');
    // One list being down does not hide the others.
    final all = await live.everything(source);
    expect(all.map((c) => c.name), ['Cup  final', 'Only in A']);
    // The entry with a picture is the one shown; the other is kept with it.
    final cup = all.first;
    expect(cup.logo, 'https://example.org/cup.png');
    expect(cup.wide, isTrue);
    expect(cup.also, [(type: 'tv', id: 'a1')]);
    final streams = await live.streams(source, cup);
    expect(streams.map((s) => s.url), [
      'https://x.example/2',
      'https://x.example/3',
      'https://x.example/1',
    ]);
    // A favourite remembers every list it came from.
    final kept = LiveChannel.fromJson(
      (jsonDecode(jsonEncode(cup.toJson())) as Map).cast<String, dynamic>(),
    );
    expect(kept.also, cup.also);
    expect(kept.wide, isTrue);
  });

  test('playlist addresses are pointed back at the relay', () {
    final out = rewritePlaylist(
      '#EXTM3U\n'
      '#EXT-X-KEY:METHOD=AES-128,URI="key.bin"\n'
      '#EXTINF:4,\n'
      'seg1.ts?t=1\n'
      'https://other.example/seg2.ts\n',
      Uri.parse('https://cdn.example.org/live/index.m3u8'),
      (url) => 'R($url)',
    );
    expect(out.split('\n'), [
      '#EXTM3U',
      '#EXT-X-KEY:METHOD=AES-128,URI="R(https://cdn.example.org/live/key.bin)"',
      '#EXTINF:4,',
      'R(https://cdn.example.org/live/seg1.ts?t=1)',
      'R(https://other.example/seg2.ts)',
    ]);
  });

  test('the relay serves a stream with its headers', () async {
    final seen = <String, String?>{};
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));
    upstream.listen((request) async {
      final reply = request.response;
      seen[request.uri.path] = request.headers.value('referer');
      switch (request.uri.path) {
        case '/go':
          reply.statusCode = HttpStatus.found;
          reply.headers.set('location', '/live/index');
        case '/live/index':
          // No file ending and a plain content type: only the body says
          // what it is.
          reply.write('#EXTM3U\n#EXTINF:4,\nseg1.ts\n');
        case '/live/seg1.ts':
          reply.headers.contentType = ContentType('video', 'mp2t');
          final range = request.headers.value('range');
          if (range != null) {
            reply.statusCode = HttpStatus.partialContent;
            reply.headers.set('content-range', 'bytes 1-2/4');
            reply.add([2, 3]);
          } else {
            reply.add([1, 2, 3, 4]);
          }
        default:
          reply.statusCode = HttpStatus.notFound;
      }
      await reply.close();
    });
    final proxy = LiveProxy();
    addTearDown(proxy.close);
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    Future<HttpClientResponse> get(String url, {String? range}) async {
      final request = await client.getUrl(Uri.parse(url));
      if (range != null) request.headers.set('range', range);
      return request.close();
    }

    final handle = await proxy.open(
      LiveStream(
        url: 'http://127.0.0.1:${upstream.port}/go',
        headers: const {'Referer': 'https://example.org/'},
      ),
    );
    // Named as a playlist so the player reads it as one.
    expect(handle.url, startsWith('http://127.0.0.1:'));
    expect(handle.url, endsWith('/index.m3u8'));

    final playlist = await utf8.decodeStream(await get(handle.url));
    final segment = playlist.split('\n').last;
    expect(segment, startsWith('http://127.0.0.1:'));
    expect(segment, endsWith('/seg1.ts'));
    expect(seen['/live/index'], 'https://example.org/');

    final whole = await get(segment);
    expect(await whole.expand((b) => b).toList(), [1, 2, 3, 4]);
    expect(seen['/live/seg1.ts'], 'https://example.org/');
    final part = await get(segment, range: 'bytes=1-2');
    expect(part.statusCode, HttpStatus.partialContent);
    expect(part.headers.value('content-range'), 'bytes 1-2/4');
    expect(await part.expand((b) => b).toList(), [2, 3]);

    // Another app guessing an address gets nothing, and neither does the
    // player once the stream is stopped.
    final guess = segment.replaceFirst(RegExp(r'/[0-9a-f]{24}/'), '/00/');
    expect((await get(guess)).statusCode, HttpStatus.forbidden);
    await handle.stop();
    expect((await get(segment)).statusCode, HttpStatus.forbidden);

    await expectLater(
      proxy.open(
        LiveStream(url: 'http://127.0.0.1:${upstream.port}/missing'),
      ),
      throwsA(isA<LiveTvException>()),
    );
  });
}
