import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/l10n/l10n.dart';
import 'package:orbit/main.dart';
import 'package:orbit/media/live_tv.dart';
import 'package:orbit/media/media_http.dart';
import 'package:orbit/media/media_providers.dart';
import 'package:orbit/media/media_usenet_screen.dart';
import 'package:orbit/media/media_widgets.dart';
import 'package:orbit/media/usenet.dart';
import 'package:orbit/media/range_server.dart';
import 'package:orbit/media/torrent_play.dart';
import 'package:orbit/media/usenet_engine.dart';

class _Engine implements TorrentBackend {
  _Engine(this.path, this.length);

  final String path;
  final int length;
  final asked = <(int, int)>[];
  String? hash;
  List<String> trackers = const [];
  bool stopped = false;

  @override
  Future<TorrentFile> start({
    required String infoHash,
    int? fileIndex,
    String? fileName,
    List<String> trackers = const [],
  }) async {
    hash = infoHash;
    this.trackers = trackers;
    return TorrentFile(id: 4, path: path, length: length, name: 'film.mkv');
  }

  @override
  Future<void> ensure(int id, int offset, int length) async =>
      asked.add((offset, length));

  @override
  Future<void> stop(int id) async => stopped = true;
}

/// yEnc, as a poster would write it.
Uint8List yenc(Uint8List data, int begin, int total, String name, int part) {
  final out = BytesBuilder();
  out.add(
    latin1.encode('=ybegin part=$part line=128 size=$total name=$name\r\n'),
  );
  out.add(
    latin1.encode('=ypart begin=${begin + 1} end=${begin + data.length}\r\n'),
  );
  var column = 0;
  for (final byte in data) {
    final value = (byte + 42) & 0xff;
    final escape = value == 0 || value == 10 || value == 13 || value == 61;
    // A dot at the start of a line is doubled on the wire.
    if (column == 0 && value == 46) out.addByte(46);
    if (escape) {
      out.add([61, (value + 64) & 0xff]);
      column += 2;
    } else {
      out.addByte(value);
      column++;
    }
    if (column >= 128) {
      out.add([13, 10]);
      column = 0;
    }
  }
  if (column > 0) out.add([13, 10]);
  out.add(latin1.encode('=yend size=${data.length} part=$part\r\n'));
  return out.takeBytes();
}

/// A news server holding [articles], wanting a name and password.
Future<ServerSocket> newsServer(Map<String, Uint8List> articles) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((socket) {
    socket.add(latin1.encode('200 hello\r\n'));
    var signedIn = false;
    final pending = BytesBuilder();
    socket.listen(
      (chunk) {
        pending.add(chunk);
        final text = latin1.decode(pending.takeBytes());
        final lines = text.split('\r\n');
        pending.add(latin1.encode(lines.removeLast()));
        for (final line in lines) {
          if (line.startsWith('AUTHINFO USER')) {
            socket.add(latin1.encode('381 more\r\n'));
          } else if (line.startsWith('AUTHINFO PASS')) {
            signedIn = line.endsWith(' secret');
            socket.add(latin1.encode(signedIn ? '281 ok\r\n' : '481 no\r\n'));
          } else if (line.startsWith('BODY <')) {
            final body = articles[line.substring(6, line.length - 1)];
            if (!signedIn) {
              socket.add(latin1.encode('480 sign in\r\n'));
            } else if (body == null) {
              socket.add(latin1.encode('430 gone\r\n'));
            } else {
              socket
                ..add(latin1.encode('222 body\r\n'))
                ..add(body)
                ..add(latin1.encode('.\r\n'));
            }
          }
        }
      },
      onError: (Object _) {},
    );
  });
  return server;
}

/// Posts [data] as a file in parts of [partSize]; returns its NZB entry.
String post(
  Map<String, Uint8List> articles,
  String name,
  Uint8List data,
  int partSize, {
  String? subject,
}) {
  final segments = StringBuffer();
  var part = 1;
  for (var at = 0; at < data.length; at += partSize, part++) {
    final slice =
        Uint8List.sublistView(data, at, min(data.length, at + partSize));
    final id = '$name-$part@test';
    articles[id] = yenc(slice, at, data.length, name, part);
    segments.write(
      '<segment bytes="${slice.length}" number="$part">$id</segment>',
    );
  }
  return '<file subject="[1/1] - &quot;${subject ?? name}&quot; yEnc">'
      '<segments>$segments</segments></file>';
}

Uint8List rar4Volume(String name, Uint8List stored) {
  final nameBytes = utf8.encode(name);
  final size = 32 + nameBytes.length;
  final header = ByteData(size)
    ..setUint8(2, 0x74)
    ..setUint16(3, 0x8000, Endian.little)
    ..setUint16(5, size, Endian.little)
    ..setUint32(7, stored.length, Endian.little)
    ..setUint32(11, stored.length, Endian.little)
    ..setUint8(25, 0x30)
    ..setUint16(26, nameBytes.length, Endian.little);
  final bytes = header.buffer.asUint8List()..setAll(32, nameBytes);
  return Uint8List.fromList([
    ...[0x52, 0x61, 0x72, 0x21, 0x1a, 0x07, 0x00],
    ...[0, 0, 0x73, 0, 0, 13, 0, 0, 0, 0, 0, 0, 0],
    ...bytes,
    ...stored,
    ...[0, 0, 0x7b, 0, 0, 7, 0],
  ]);
}

Future<Uint8List> fetch(String url, {String? range}) async {
  // The test binding swaps in a client that never reaches the network.
  HttpOverrides.global = null;
  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse(url));
    if (range != null) request.headers.set('range', range);
    final response = await request.close();
    final bytes = BytesBuilder();
    await response.forEach(bytes.add);
    return bytes.takeBytes();
  } finally {
    client.close(force: true);
  }
}

void main() {
  final random = Random(7);
  Uint8List noise(int count) =>
      Uint8List.fromList([for (var i = 0; i < count; i++) random.nextInt(256)]);

  test('an article decodes to the bytes that were posted', () {
    final data = Uint8List.fromList([for (var i = 0; i < 700; i++) i & 0xff]);
    final part = decodeArticle(
      Uint8List.fromList([...yenc(data, 1400, 5000, 'a b.mkv', 3), 46, 13, 10]),
    );
    expect(part.data, data);
    expect(part.begin, 1400);
    expect(part.size, 5000);
    expect(part.name, 'a b.mkv');
  });

  test('a video posted as it is plays from any place', () async {
    final articles = <String, Uint8List>{};
    final movie = noise(50000);
    final nzb = '<nzb>'
        '${post(articles, 'film.mkv', movie, 4096)}'
        '${post(articles, 'film.nfo', noise(300), 4096)}</nzb>';
    final server = await newsServer(articles);
    final pool = NntpPool(
      NntpAccount(
        host: '127.0.0.1',
        port: server.port,
        tls: false,
        user: 'me',
        password: 'secret',
        connections: 3,
      ),
    );
    final source = await openRelease(pool, parseNzb(nzb).files);
    expect(source.name, 'film.mkv');
    expect(source.length, movie.length);
    final handle = await serveRange(source);
    expect(await fetch(handle.url), movie);
    expect(
      await fetch(handle.url, range: 'bytes=4000-9999'),
      movie.sublist(4000, 10000),
    );
    expect(
      await fetch(handle.url, range: 'bytes=49000-'),
      movie.sublist(49000),
    );
    expect(
        await fetch(handle.url.replaceFirst('/stream', 'x/stream')), isEmpty);
    await handle.stop();
    await server.close();
  });

  test('a video stored in RAR volumes plays across them', () async {
    final articles = <String, Uint8List>{};
    final movie = noise(30000);
    final entries = StringBuffer('<nzb>');
    // Listed out of order, as indexers do.
    for (final (name, from, to) in [
      ('show.r00', 12000, 24000),
      ('show.rar', 0, 12000),
      ('show.r01', 24000, 30000),
    ]) {
      entries.write(
        post(
          articles,
          name,
          rar4Volume('Show.S01E01.mkv', movie.sublist(from, to)),
          2500,
        ),
      );
    }
    entries.write('</nzb>');
    final server = await newsServer(articles);
    final pool = NntpPool(
      NntpAccount(
        host: '127.0.0.1',
        port: server.port,
        tls: false,
        user: 'me',
        password: 'secret',
        connections: 2,
      ),
    );
    final source = await openRelease(pool, parseNzb('$entries').files);
    expect(source.name, 'Show.S01E01.mkv');
    expect(source.length, movie.length);
    final handle = await serveRange(source);
    expect(await fetch(handle.url), movie);
    expect(
      await fetch(handle.url, range: 'bytes=11000-25999'),
      movie.sublist(11000, 26000),
    );
    await handle.stop();
    await server.close();
  });

  test('wrong passwords, missing parts and packed archives are told apart',
      () async {
    final articles = <String, Uint8List>{};
    final nzb = parseNzb('<nzb>${post(articles, 'a.mkv', noise(9000), 3000)}'
        '</nzb>');
    articles.remove('a.mkv-2@test');
    final server = await newsServer(articles);
    NntpAccount account(String password) => NntpAccount(
          host: '127.0.0.1',
          port: server.port,
          tls: false,
          user: 'me',
          password: password,
        );
    await expectLater(
      NntpConnection.open(account('wrong')),
      throwsA(
        isA<UsenetException>()
            .having((e) => e.problem, 'problem', UsenetProblem.account),
      ),
    );
    final pool = NntpPool(account('secret'));
    final source = await openRelease(pool, nzb.files);
    await expectLater(
      source.read(0, 9000).drain<void>(),
      throwsA(
        isA<UsenetException>()
            .having((e) => e.problem, 'problem', UsenetProblem.missing),
      ),
    );
    await source.close();
    await server.close();

    final compressed = rar4Volume('a.mkv', noise(10));
    compressed[7 + 13 + 25] = 0x33;
    expect(
      () => findRarVideo(compressed),
      throwsA(
        isA<UsenetException>()
            .having((e) => e.problem, 'problem', UsenetProblem.packed),
      ),
    );
    expect(
        parseNzb('<nzb><head><meta type="password">x</meta></head></nzb>')
            .locked,
        isTrue);
  });

  test('indexer answers and volume names are read', () {
    final found = parseNewznab(
      '<rss xmlns:newznab="http://www.newznab.com/DTD/2010/feeds/attributes/">'
      '<channel><item><title>Film 1080p</title>'
      '<enclosure url="https://indexer.example/get/1" length="10"/>'
      '<newznab:attr name="size" value="7000"/></item>'
      '<item><title>No link</title></item></channel></rss>',
    );
    expect(found.single.title, 'Film 1080p');
    expect(found.single.size, 7000);
    expect(
      () => parseNewznab('<error code="100" description="bad key"/>'),
      throwsA(isA<UsenetException>()),
    );
    expect(rarVolumeOrder('a.rar'), lessThan(rarVolumeOrder('a.r00')!));
    expect(rarVolumeOrder('a.r99'), lessThan(rarVolumeOrder('a.s00')!));
    expect(rarVolumeOrder('a.part02.rar'), 2);
    expect(rarVolumeOrder('a.mkv'), isNull);
    expect(
      hexInfoHash('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaab'),
      '0000000000000000000000000000000000000001',
    );
  });

  test('a torrent is read only where the engine has fetched it', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final folder = await Directory.systemTemp.createTemp('orbit-torrent');
    addTearDown(() => folder.delete(recursive: true));
    final movie = noise(700000);
    final file = File('${folder.path}/film.mkv');
    await file.writeAsBytes(movie);
    final engine = _Engine(file.path, movie.length);
    final torrents = TorrentPlay(db: db, backend: engine);
    await torrents.load();
    expect(torrents.on, isFalse);
    await torrents.setOn(true);
    final again = TorrentPlay(db: db, backend: engine);
    await again.load();
    expect(again.on, isTrue);

    final offer = parseTorrents(
      jsonEncode({
        'streams': [
          {
            'infoHash': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaab',
            'sources': ['tracker:udp://t.example:1337', 'dht:abc'],
          },
        ],
      }),
    ).single;
    final handle = await torrents.open(offer);
    expect(engine.hash, '0000000000000000000000000000000000000001');
    expect(engine.trackers, ['udp://t.example:1337']);
    expect(
      await fetch(handle.url, range: 'bytes=600000-699999'),
      movie.sublist(600000),
    );
    expect(engine.asked.first, (600000, 100000));
    expect(await fetch(handle.url), movie);
    expect(engine.asked.last.$1, 512 * 1024);
    await handle.stop();
    expect(engine.stopped, isTrue);
  });

  test('the indexer is asked by IMDb id, then by name for episodes', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final asked = <Uri>[];
    Future<HttpAnswer> web(
      Uri url, {
      String method = 'GET',
      Map<String, String> headers = const {},
      String? body,
    }) async {
      asked.add(url);
      final query = url.queryParameters;
      if (query['apikey'] != 'k1') {
        return (status: 200, body: '<error code="100"/>');
      }
      final hit = query['t'] == 'movie' || query['q'] == 'Tidewater S02E05';
      return (
        status: 200,
        body: '<rss><channel>${hit ? '<item><title>R</title>'
                '<enclosure url="https://i.example/nzb/1"/></item>' : ''}'
            '</channel></rss>',
      );
    }

    final usenet = Usenet(db: db, http: web);
    await expectLater(
      usenet.setIndexer('i.example', 'wrong'),
      throwsA(isA<UsenetException>()),
    );
    await usenet.setIndexer('i.example/', ' k1 ');
    expect(usenet.indexer, 'https://i.example/api');
    // No provider yet: nothing is looked up.
    expect(await usenet.find('tt0099', title: 'Film'), isEmpty);

    final articles = <String, Uint8List>{};
    final server = await newsServer(articles);
    addTearDown(server.close);
    await usenet.connect(
      NntpAccount(
        host: '127.0.0.1',
        port: server.port,
        tls: false,
        user: 'me',
        password: 'secret',
      ),
    );
    final again = Usenet(db: db, http: web);
    await again.load();
    expect(again.ready, isTrue);
    expect((await again.find('tt0099', title: 'Film')).single.title, 'R');
    expect(asked.last.queryParameters['imdbid'], '0099');
    final episode =
        await again.find('tt0100', title: 'Tidewater', season: 2, episode: 5);
    expect(episode.single.nzbUrl, 'https://i.example/nzb/1');
    expect(asked[asked.length - 2].queryParameters['ep'], '5');
  });

  testWidgets('an indexer is added on the Usenet screen', (tester) async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    Future<HttpAnswer> web(
      Uri url, {
      String method = 'GET',
      Map<String, String> headers = const {},
      String? body,
    }) async =>
        url.queryParameters['apikey'] == 'k1'
            ? (status: 200, body: '<rss><channel/></rss>')
            : (status: 401, body: '');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          mediaHttpProvider.overrideWithValue(web),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaTheme(child: MediaUsenetScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('usenet-host')), findsOneWidget);
    Finder field(String key) => find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(TextField),
        );
    final add = find.byKey(const ValueKey('usenet-indexer-add'));
    await tester.scrollUntilVisible(
      add,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(field('usenet-indexer'), 'https://i.example');
    await tester.enterText(field('usenet-key'), 'bad');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(
      find.text('The name, password or key was refused.'),
      findsOneWidget,
    );
    await tester.enterText(field('usenet-key'), 'k1');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('i.example'), findsOneWidget);
    expect(find.byKey(const ValueKey('usenet-indexer-remove')), findsOneWidget);
  });
}
