import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/l10n/l10n.dart';
import 'package:orbit/main.dart';
import 'package:orbit/media/debrid.dart';
import 'package:orbit/media/live_tv.dart';
import 'package:orbit/media/media_extras.dart';
import 'package:orbit/media/media_http.dart';
import 'package:orbit/media/media_providers.dart';
import 'package:orbit/media/media_server_screens.dart';
import 'package:orbit/media/media_servers.dart';
import 'package:orbit/media/media_widgets.dart';

typedef _Call = ({
  String method,
  Uri url,
  Map<String, String> headers,
  String? body,
});

/// Answers by path; records what was asked.
class _Web {
  _Web(this.answer);

  final HttpAnswer Function(_Call call) answer;
  final calls = <_Call>[];

  Future<HttpAnswer> call(
    Uri url, {
    String method = 'GET',
    Map<String, String> headers = const {},
    String? body,
  }) async {
    final asked = (method: method, url: url, headers: headers, body: body);
    calls.add(asked);
    return answer(asked);
  }
}

HttpAnswer _ok(Object json) => (status: 200, body: jsonEncode(json));

void main() {
  test('a Jellyfin server is signed in to, listed and played from', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final web = _Web((call) {
      switch (call.url.path) {
        case '/Users/AuthenticateByName':
          final sent = jsonDecode(call.body!) as Map;
          if (sent['Pw'] != 'right') return (status: 401, body: '');
          return _ok({
            'AccessToken': 'tok',
            'User': {'Id': 'u1'},
          });
        case '/System/Info':
          return _ok({'ServerName': 'Attic'});
        case '/Users/u1/Views':
          return _ok({
            'Items': [
              {'Id': 'm', 'Name': 'Films', 'CollectionType': 'movies'},
              {'Id': 'p', 'Name': 'Photos', 'CollectionType': 'photos'},
              {'Id': 's', 'Name': 'Shows', 'CollectionType': 'tvshows'},
            ],
          });
        case '/Users/u1/Items':
          return _ok({
            'Items': [
              {
                'Id': 'a1',
                'Name': 'Paper Kites',
                'Type': 'Movie',
                'ProductionYear': 2026,
                'ImageTags': {'Primary': 'x'},
              },
              {'Id': 'b2', 'Name': 'Tidewater', 'Type': 'Series'},
              {'Id': 'c3', 'Name': 'Box', 'Type': 'BoxSet'},
            ],
          });
        case '/Shows/b2/Episodes':
          return _ok({
            'Items': [
              {
                'Id': 'e1',
                'Name': 'Low Water',
                'Type': 'Episode',
                'IndexNumber': 3,
                'ParentIndexNumber': 2,
              },
            ],
          });
      }
      return (status: 404, body: '');
    });
    final servers = MediaServers(db: db, http: web.call);

    await expectLater(
      servers.signIn(ServerKind.jellyfin, 'attic.local', 'joe', 'right'),
      throwsA(
        isA<ServerException>()
            .having((e) => e.problem, 'problem', ServerProblem.address),
      ),
    );
    await expectLater(
      servers.signIn(ServerKind.jellyfin, 'http://attic.local/', 'joe', 'no'),
      throwsA(
        isA<ServerException>()
            .having((e) => e.problem, 'problem', ServerProblem.signIn),
      ),
    );
    final server = await servers.signIn(
      ServerKind.jellyfin,
      'http://attic.local:8096/',
      ' joe ',
      'right',
    );
    expect(server.name, 'Attic');
    expect(server.url, 'http://attic.local:8096');
    expect(server.token, 'tok');
    final signIn =
        web.calls.lastWhere((c) => c.url.path == '/Users/AuthenticateByName');
    expect(jsonDecode(signIn.body!), {'Username': 'joe', 'Pw': 'right'});
    expect(signIn.headers['Authorization'], startsWith('MediaBrowser '));

    final libraries = await servers.libraries(server);
    expect([for (final l in libraries) l.name], ['Films', 'Shows']);
    expect(
      web.calls.last.headers['Authorization'],
      contains('Token="tok"'),
    );

    final items = await servers.items(server, 'm', search: ' kite ');
    expect(web.calls.last.url.queryParameters['SearchTerm'], 'kite');
    expect(web.calls.last.url.queryParameters['ParentId'], 'm');
    expect([for (final i in items) i.name], ['Paper Kites', 'Tidewater']);
    expect(items.first.year, 2026);
    expect(
      items.first.image,
      'http://attic.local:8096/Items/a1/Images/Primary?maxWidth=320',
    );
    expect(items.last.image, isNull);
    expect(
      servers.stream(server, items.first)!.url,
      'http://attic.local:8096/Videos/a1/stream?static=true&api_key=tok',
    );
    expect(servers.stream(server, items.last), isNull);

    final episodes = await servers.episodes(server, items.last);
    expect(episodes.single.season, 2);
    expect(episodes.single.episode, 3);

    // The password is not kept; the server is, and is found again.
    final saved = await db.getSetting('media.servers');
    expect(saved, isNot(contains('right')));
    final again = MediaServers(db: db, http: web.call);
    await again.load();
    expect(again.servers.single.name, 'Attic');
    await again.remove(again.servers.single.id);
    expect(again.servers, isEmpty);
  });

  test('an Emby server is asked with its own header', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final web = _Web(
      (call) => call.url.path == '/Users/AuthenticateByName'
          ? _ok({
              'AccessToken': 't',
              'User': {'Id': 'u'},
            })
          : (status: 500, body: ''),
    );
    final servers = MediaServers(db: db, http: web.call);
    final server =
        await servers.signIn(ServerKind.emby, 'https://emby.example', 'a', 'b');
    expect(server.name, 'emby.example');
    expect(web.calls.first.headers.containsKey('Authorization'), isFalse);
    expect(
      web.calls.first.headers['X-Emby-Authorization'],
      startsWith('MediaBrowser '),
    );
  });

  test('a Plex server is added by token and gives its files', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final web = _Web((call) {
      if (call.headers['X-Plex-Token'] != 'pt') return (status: 401, body: '');
      switch (call.url.path) {
        case '/':
          return _ok({
            'MediaContainer': {'friendlyName': 'Den'},
          });
        case '/library/sections':
          return _ok({
            'MediaContainer': {
              'Directory': [
                {'key': '1', 'title': 'Movies', 'type': 'movie'},
                {'key': '2', 'title': 'Music', 'type': 'artist'},
              ],
            },
          });
        case '/library/sections/1/all':
          return _ok({
            'MediaContainer': {
              'Metadata': [
                {
                  'ratingKey': '77',
                  'type': 'movie',
                  'title': 'Salt Road',
                  'year': 2024,
                  'thumb': '/library/metadata/77/thumb/1',
                  'Media': [
                    {
                      'Part': [
                        {'key': '/library/parts/9/file.mkv'},
                      ],
                    },
                  ],
                },
                {'ratingKey': '78', 'type': 'movie', 'title': 'No File'},
              ],
            },
          });
        case '/library/metadata/5/allLeaves':
          return _ok({
            'MediaContainer': {
              'Metadata': [
                {
                  'ratingKey': '90',
                  'type': 'episode',
                  'title': 'Pilot',
                  'index': 1,
                  'parentIndex': 1,
                },
              ],
            },
          });
      }
      return (status: 404, body: '');
    });
    final servers = MediaServers(db: db, http: web.call);
    await expectLater(
      servers.addPlex('http://den:32400', 'wrong'),
      throwsA(
        isA<ServerException>()
            .having((e) => e.problem, 'problem', ServerProblem.signIn),
      ),
    );
    final server = await servers.addPlex('http://den:32400', ' pt ');
    expect(server.name, 'Den');
    expect((await servers.libraries(server)).single.name, 'Movies');
    final items = await servers.items(server, '1', start: 200);
    expect(
      web.calls.last.url.queryParameters['X-Plex-Container-Start'],
      '200',
    );
    expect(
      servers.stream(server, items.first)!.url,
      'http://den:32400/library/parts/9/file.mkv?X-Plex-Token=pt',
    );
    expect(servers.stream(server, items.last), isNull);
    final episodes = await servers.episodes(
      server,
      const ServerItem(id: '5', kind: ServerItemKind.show, name: 'Show'),
    );
    expect(episodes.single.episode, 1);
  });

  test('a server that cannot be reached says so', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final servers = MediaServers(
      db: db,
      http: (url, {method = 'GET', headers = const {}, body}) =>
          throw const MediaHttpException(0),
    );
    await expectLater(
      servers.addPlex('http://den:32400', 'pt'),
      throwsA(
        isA<ServerException>()
            .having((e) => e.problem, 'problem', ServerProblem.offline),
      ),
    );
  });

  test('torrent offers are read from an add-on answer', () {
    final hash = 'A' * 40;
    final torrents = parseTorrents(
      jsonEncode({
        'streams': [
          {'url': 'https://x.example/a.mp4', 'infoHash': hash},
          {
            'infoHash': hash,
            'fileIdx': 2,
            'name': 'Finder 1080p',
            'title': 'Paper.Kites.mkv',
            'behaviorHints': {'filename': 'Paper.Kites.mkv'},
          },
          {'infoHash': 'not a hash'},
          {'ytId': 'abc'},
        ],
      }),
    );
    expect(torrents.single.infoHash, 'a' * 40);
    expect(torrents.single.fileIndex, 2);
    expect(torrents.single.fileName, 'Paper.Kites.mkv');
  });

  test('Real-Debrid gives a link for a ready torrent and clears the rest',
      () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    var status = 'downloaded';
    var selected = false;
    final web = _Web((call) {
      if (call.headers['Authorization'] != 'Bearer rdkey') {
        return (status: 401, body: '');
      }
      final path = call.url.path.replaceFirst('/rest/1.0', '');
      if (path == '/user') return _ok({'username': 'joe'});
      if (path == '/torrents/addMagnet') return _ok({'id': 'T1'});
      if (path == '/torrents/selectFiles/T1') {
        selected = true;
        return (status: 204, body: '');
      }
      if (path == '/torrents/info/T1') {
        return _ok({
          'status': selected ? status : 'waiting_files_selection',
          'files': [
            {'id': 1, 'path': '/sample.mkv', 'bytes': 10},
            {'id': 2, 'path': '/Paper.Kites.mkv', 'bytes': 900},
            {'id': 3, 'path': '/notes.txt', 'bytes': 5000},
          ],
          'links': selected && status == 'downloaded'
              ? ['https://real-debrid.com/d/ABC']
              : <String>[],
        });
      }
      if (path == '/unrestrict/link') {
        return _ok({
          'download': 'https://dl.example/Paper.Kites.mkv',
          'filename': 'Paper.Kites.mkv',
        });
      }
      if (path == '/torrents/delete/T1') return (status: 204, body: '');
      return (status: 404, body: '');
    });
    final debrid = Debrid(db: db, http: web.call);
    await expectLater(
      debrid.connect(DebridKind.realDebrid, 'bad'),
      throwsA(
        isA<DebridException>()
            .having((e) => e.problem, 'problem', DebridProblem.key),
      ),
    );
    expect(debrid.kind, isNull);
    expect(await debrid.connect(DebridKind.realDebrid, ' rdkey '), 'joe');
    expect(debrid.kind, DebridKind.realDebrid);

    final offer = TorrentOffer(infoHash: 'a' * 40, name: 'Finder');
    final stream = await debrid.resolve(offer);
    expect(stream.url, 'https://dl.example/Paper.Kites.mkv');
    expect(stream.fileName, 'Paper.Kites.mkv');
    final add = web.calls.firstWhere((c) => c.url.path.endsWith('/addMagnet'));
    expect(add.body,
        'magnet=${Uri.encodeQueryComponent('magnet:?xt=urn:btih:${'a' * 40}')}');
    // The largest video is picked, not the largest file.
    final select =
        web.calls.firstWhere((c) => c.url.path.endsWith('/selectFiles/T1'));
    expect(select.body, 'files=2');
    expect(web.calls.any((c) => c.method == 'DELETE'), isFalse);

    // One that is still downloading is refused and removed again.
    status = 'downloading';
    selected = false;
    await expectLater(
      debrid.resolve(offer),
      throwsA(
        isA<DebridException>()
            .having((e) => e.problem, 'problem', DebridProblem.notReady),
      ),
    );
    expect(web.calls.last.method, 'DELETE');
    expect(web.calls.last.url.path, endsWith('/torrents/delete/T1'));

    // The key is found again, and can be taken away.
    final again = Debrid(db: db, http: web.call);
    await again.load();
    expect(again.kind, DebridKind.realDebrid);
    await again.disconnect();
    expect(again.kind, isNull);
    expect(await db.getSetting('media.debrid'), isNot(contains('rdkey')));
  });

  test('Premiumize gives the numbered file of a cached torrent', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    var cached = true;
    final web = _Web((call) {
      if (call.url.path == '/api/account/info') {
        return _ok({'status': 'success', 'customer_id': 42});
      }
      if (call.url.path == '/api/transfer/directdl') {
        return cached
            ? _ok({
                'status': 'success',
                'content': [
                  {'path': 'Show/E01.mkv', 'size': 900, 'link': 'https://p/1'},
                  {'path': 'Show/E02.mkv', 'size': 100, 'link': 'https://p/2'},
                ],
              })
            : _ok({'status': 'error', 'message': 'not cached'});
      }
      return (status: 404, body: '');
    });
    final debrid = Debrid(db: db, http: web.call);
    expect(await debrid.connect(DebridKind.premiumize, 'pk'), '42');
    final stream = await debrid.resolve(
      TorrentOffer(infoHash: 'b' * 40, fileIndex: 1),
    );
    expect(stream.url, 'https://p/2');
    expect(stream.fileName, 'E02.mkv');
    cached = false;
    await expectLater(
      debrid.resolve(TorrentOffer(infoHash: 'b' * 40)),
      throwsA(
        isA<DebridException>()
            .having((e) => e.problem, 'problem', DebridProblem.notReady),
      ),
    );
  });

  testWidgets('a server is added on its screen and its films are listed',
      (tester) async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final web = _Web((call) {
      switch (call.url.path) {
        case '/':
          return call.headers['X-Plex-Token'] == 'pt'
              ? _ok({
                  'MediaContainer': {'friendlyName': 'Den'},
                })
              : (status: 401, body: '');
        case '/library/sections':
          return _ok({
            'MediaContainer': {
              'Directory': [
                {'key': '1', 'title': 'Movies', 'type': 'movie'},
              ],
            },
          });
        case '/library/sections/1/all':
          return _ok({
            'MediaContainer': {
              'Metadata': [
                {'ratingKey': '7', 'type': 'movie', 'title': 'Salt Road'},
              ],
            },
          });
      }
      return (status: 404, body: '');
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          mediaHttpProvider.overrideWithValue(web.call),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaTheme(child: MediaServersScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('server-kind-plex')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('server-user')), findsNothing);
    Finder field(String key) => find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(TextField),
        );
    await tester.enterText(field('server-address'), 'http://den:32400');
    await tester.enterText(field('server-secret'), 'nope');
    await tester.ensureVisible(find.byKey(const ValueKey('server-add')));
    await tester.tap(find.byKey(const ValueKey('server-add')));
    await tester.pumpAndSettle();
    expect(find.text('The server refused the sign-in.'), findsOneWidget);

    await tester.enterText(field('server-secret'), 'pt');
    await tester.ensureVisible(find.byKey(const ValueKey('server-add')));
    await tester.tap(find.byKey(const ValueKey('server-add')));
    await tester.pumpAndSettle();
    expect(find.text('Den'), findsOneWidget);
    expect(find.byKey(const ValueKey('server-message')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('server-0')));
    await tester.pumpAndSettle();
    expect(find.text('Salt Road'), findsOneWidget);
    expect(find.byKey(const ValueKey('server-item-0')), findsOneWidget);
  });
}
