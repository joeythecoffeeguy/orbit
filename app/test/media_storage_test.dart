import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/media/channel_source.dart';
import 'package:orbit/media/media_models.dart';
import 'package:orbit/media/media_providers.dart';
import 'package:orbit/media/media_storage_screen.dart';
import 'package:orbit/media/media_widgets.dart';
import 'package:orbit/media/storage.dart';
import 'package:orbit/music/music_providers.dart';
import 'package:orbit/vault/vault_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:orbit/l10n/l10n.dart';
import 'package:orbit/main.dart';

/// A storage held in memory: folder → entries, file → bytes.
class _MemoryBackend extends StorageBackend {
  _MemoryBackend(this.folders, this.files);

  final Map<String, List<StorageEntry>> folders;
  final Map<String, List<int>> files;
  final listed = <String>[];

  @override
  Future<List<StorageEntry>> list(String ref) async {
    listed.add(ref);
    final entries = folders[ref];
    if (entries == null) throw const StorageException(StorageProblem.notFound);
    return List.of(entries);
  }

  @override
  Stream<List<int>> read(String ref, int start, int end) =>
      Stream.value(files[ref]!.sublist(start, end));
}

class _NoTelegram implements MediaChannelSource {
  @override
  Future<List<MediaChat>> listChats() async => const [];

  @override
  Future<List<PublicChat>> searchPublic(String query) async => const [];

  @override
  Future<List<MediaItem>> fetchMedia(int chatId, {String? username}) async =>
      const [MediaItem(chatId: 5, messageId: 1, fileName: 'a.mkv', size: 1)];

  @override
  Future<MediaStreamHandle> openStream(MediaItem item) =>
      throw UnimplementedError();
}

Future<HttpServer> _serve(
  Future<void> Function(HttpRequest request, String body) handle,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final body = await utf8.decodeStream(request);
    await handle(request, body);
    await request.response.close();
  });
  addTearDown(() => server.close(force: true));
  return server;
}

Future<List<int>> _all(Stream<List<int>> stream) async =>
    [for (final chunk in await stream.toList()) ...chunk];

void main() {
  setUp(() => HttpOverrides.global = null);

  test('a WebDAV folder is listed and read in ranges', () async {
    final bytes = List.generate(100, (i) => i);
    final seen = <String>[];
    final server = await _serve((request, body) async {
      seen.add('${request.method} ${request.uri.path} '
          '${request.headers.value('authorization')}');
      if (request.method == 'PROPFIND') {
        request.response
          ..statusCode = 207
          ..write('''<?xml version="1.0"?>
<D:multistatus xmlns:D="DAV:">
 <D:response><D:href>/dav/Films/</D:href><D:propstat><D:prop>
  <D:resourcetype><D:collection/></D:resourcetype></D:prop></D:propstat></D:response>
 <D:response><D:href>/dav/Films/The%20Long%20Tide%20(2025).mkv</D:href><D:propstat><D:prop>
  <D:resourcetype/><D:getcontentlength>100</D:getcontentlength>
  <D:getlastmodified>Mon, 12 Jan 2026 10:00:00 GMT</D:getlastmodified></D:prop></D:propstat></D:response>
 <D:response><D:href>/dav/Films/Extras/</D:href><D:propstat><D:prop>
  <D:resourcetype><D:collection/></D:resourcetype></D:prop></D:propstat></D:response>
</D:multistatus>''');
        return;
      }
      final range = RegExp(r'bytes=(\d+)-(\d+)')
          .firstMatch(request.headers.value('range')!)!;
      request.response
        ..statusCode = 206
        ..add(
          bytes.sublist(
            int.parse(range.group(1)!),
            int.parse(range.group(2)!) + 1,
          ),
        );
    });
    final backend = WebDavBackend({
      'url': 'http://127.0.0.1:${server.port}/dav',
      'user': 'ana',
      'pass': 'pw',
    });
    final entries = await backend.list('/dav/Films/');
    expect(entries.map((e) => e.name), ['The Long Tide (2025).mkv', 'Extras']);
    expect(entries.first.size, 100);
    expect(entries.first.folder, isFalse);
    expect(entries.last.folder, isTrue);
    expect(entries.first.modified, greaterThan(0));
    expect(await _all(backend.read(entries.first.ref, 10, 20)),
        bytes.sublist(10, 20));
    expect(
        seen.first, contains('Basic ${base64Encode(utf8.encode('ana:pw'))}'));
  });

  test('a server that ignores ranges is still read from the right place',
      () async {
    final bytes = List.generate(50, (i) => i);
    final server = await _serve((request, body) async {
      request.response.add(bytes);
    });
    final backend = WebDavBackend({'url': 'http://127.0.0.1:${server.port}'});
    expect(await _all(backend.read('/x.mkv', 20, 30)), bytes.sublist(20, 30));
  });

  test('a Synology NAS signs in, lists shares and folders', () async {
    final server = await _serve((request, body) async {
      final query = request.uri.queryParameters;
      if (query['api'] == 'SYNO.API.Auth') {
        request.response.write(
          jsonEncode(
            query['passwd'] == 'pw'
                ? {
                    'success': true,
                    'data': {'sid': 'S1'},
                  }
                : {'success': false},
          ),
        );
      } else if (query['method'] == 'list_share') {
        request.response.write(
          jsonEncode({
            'success': query['_sid'] == 'S1',
            'data': {
              'shares': [
                {'name': 'video', 'path': '/video', 'isdir': true},
              ],
            },
          }),
        );
      } else if (query['method'] == 'list') {
        request.response.write(
          jsonEncode({
            'success': true,
            'data': {
              'files': [
                {
                  'name': 'Tidewater.S01E01.mkv',
                  'path': '${query['folder_path']}/Tidewater.S01E01.mkv',
                  'isdir': false,
                  'additional': {
                    'size': 42,
                    'time': {'mtime': 1700000000},
                  },
                },
              ],
            },
          }),
        );
      } else {
        request.response
          ..statusCode = 206
          ..add([1, 2, 3]);
      }
    });
    final url = 'http://127.0.0.1:${server.port}';
    final nas = SynologyBackend({'url': url, 'user': 'ana', 'pass': 'pw'});
    expect((await nas.list('')).single.ref, '/video');
    final file = (await nas.list('/video')).single;
    expect(file.size, 42);
    expect(file.modified, 1700000000);
    expect(await _all(nas.read(file.ref, 0, 3)), [1, 2, 3]);
    await expectLater(
      SynologyBackend({'url': url, 'user': 'ana', 'pass': 'no'}).list(''),
      throwsA(
        isA<StorageException>()
            .having((e) => e.problem, 'problem', StorageProblem.denied),
      ),
    );
  });

  test('Google Drive refreshes its token, lists and reads', () async {
    final saved = <Map<String, String>>[];
    final server = await _serve((request, body) async {
      if (request.uri.path == '/token') {
        expect(body, contains('refresh_token=R1'));
        expect(body, contains('client_id=C1'));
        request.response.write(
          jsonEncode({'access_token': 'A2', 'expires_in': 3600}),
        );
      } else if (request.uri.path == '/drive/files') {
        expect(request.headers.value('authorization'), 'Bearer A2');
        expect(request.uri.queryParameters['q'], contains("'root' in parents"));
        request.response.write(
          jsonEncode({
            'files': [
              {
                'id': 'F1',
                'name': 'Films',
                'mimeType': 'application/vnd.google-apps.folder',
              },
              {'id': 'D1', 'name': 'Notes', 'mimeType': 'x/doc'},
              {
                'id': 'V1',
                'name': 'Low Tide.mp3',
                'mimeType': 'audio/mpeg',
                'size': '9',
                'modifiedTime': '2026-01-02T03:04:05Z',
              },
            ],
          }),
        );
      } else {
        expect(request.uri.path, '/drive/files/V1');
        expect(request.uri.queryParameters['alt'], 'media');
        request.response
          ..statusCode = 206
          ..add([7, 8]);
      }
    });
    final base = 'http://127.0.0.1:${server.port}';
    final config = {'client': 'C1', 'refresh': 'R1', 'access': 'old'};
    final drive = GoogleDriveBackend(
      config,
      StorageEndpoints(googleToken: '$base/token', googleApi: '$base/drive'),
      (config) async => saved.add(Map.of(config)),
    );
    final entries = await drive.list('');
    expect(entries.map((e) => e.name), ['Films', 'Low Tide.mp3']);
    expect(entries.last.size, 9);
    expect(saved.single['access'], 'A2');
    expect(await _all(drive.read('V1', 0, 2)), [7, 8]);
  });

  test('Google sign-in comes back to the phone and trades the code', () async {
    final server = await _serve((request, body) async {
      expect(body, contains('code=CODE1'));
      expect(body, contains('code_verifier='));
      request.response.write(
        jsonEncode({
          'access_token': 'A1',
          'refresh_token': 'R1',
          'expires_in': 3600,
        }),
      );
    });
    final config = await googleSignIn(
      client: 'C1',
      secret: 'S1',
      endpoints: StorageEndpoints(
        googleToken: 'http://127.0.0.1:${server.port}/token',
      ),
      // Stands in for the browser: follows the redirect straight away.
      open: (url) async {
        expect(url.queryParameters['scope'], contains('drive.readonly'));
        final back = Uri.parse(url.queryParameters['redirect_uri']!).replace(
          queryParameters: {
            'code': 'CODE1',
            'state': url.queryParameters['state'],
          },
        );
        final client = HttpClient();
        final response = await (await client.getUrl(back)).close();
        await response.drain<void>();
        client.close();
      },
    );
    expect(config['access'], 'A1');
    expect(config['refresh'], 'R1');
    expect(config['client'], 'C1');
  });

  test('OneDrive signs in with a code and reads through a download link',
      () async {
    var asked = 0;
    late final String base;
    final server = await _serve((request, body) async {
      switch (request.uri.path) {
        case '/login/devicecode':
          request.response.write(
            jsonEncode({
              'device_code': 'D1',
              'user_code': 'ABCD-1234',
              'verification_uri': 'https://example.com/device',
              'interval': 1,
              'expires_in': 60,
            }),
          );
        case '/login/token':
          asked++;
          request.response.write(
            jsonEncode(
              asked < 2
                  ? {'error': 'authorization_pending'}
                  : {
                      'access_token': 'A1',
                      'refresh_token': 'R1',
                      'expires_in': 3600,
                    },
            ),
          );
        case '/graph/me/drive/root/children':
          request.response.write(
            jsonEncode({
              'value': [
                {'id': 'I1', 'name': 'Shows', 'folder': <String, Object>{}},
                {'id': 'I2', 'name': 'a.mkv', 'size': 5, 'file': {}},
              ],
            }),
          );
        case '/graph/me/drive/items/I2':
          request.response.write(
            jsonEncode({'@microsoft.graph.downloadUrl': '$base/bytes'}),
          );
        default:
          expect(request.headers.value('authorization'), isNull);
          request.response
            ..statusCode = 206
            ..add([4, 5]);
      }
    });
    base = 'http://127.0.0.1:${server.port}';
    final endpoints =
        StorageEndpoints(microsoftLogin: '$base/login', graph: '$base/graph');
    final signIn = await OneDriveSignIn.begin('C1', endpoints: endpoints);
    expect(signIn.code, 'ABCD-1234');
    final config = await signIn.wait(every: Duration.zero);
    expect(asked, 2);
    final drive = OneDriveBackend(config, endpoints, (_) async {});
    final entries = await drive.list('');
    expect(entries.first.folder, isTrue);
    expect(entries.last.size, 5);
    expect(await _all(drive.read('I2', 3, 5)), [4, 5]);
  });

  test('Dropbox signs in through the browser, lists in pages and reads',
      () async {
    final server = await _serve((request, body) async {
      switch (request.uri.path) {
        case '/authorize':
          // Stands in for the browser after the person allows Orbit.
          request.response.redirect(
            Uri.parse(request.uri.queryParameters['redirect_uri']!).replace(
              queryParameters: {
                'code': 'CODE9',
                'state': request.uri.queryParameters['state'],
              },
            ),
          );
        case '/oauth2/token':
          expect(body, contains('code=CODE9'));
          expect(body, contains('redirect_uri='));
          request.response.write(
            jsonEncode({
              'access_token': 'A1',
              'refresh_token': 'R1',
              'expires_in': 14400,
            }),
          );
        case '/2/files/list_folder':
          expect(jsonDecode(body), {'path': '', 'limit': 2000});
          request.response.write(
            jsonEncode({
              'entries': [
                {'.tag': 'folder', 'name': 'Música', 'path_lower': '/música'},
              ],
              'has_more': true,
              'cursor': 'C2',
            }),
          );
        case '/2/files/list_folder/continue':
          request.response.write(
            jsonEncode({
              'entries': [
                {
                  '.tag': 'file',
                  'name': 'b.mp3',
                  'path_lower': '/b.mp3',
                  'size': 3,
                },
              ],
              'has_more': false,
            }),
          );
        default:
          expect(request.method, 'POST');
          expect(
            request.headers.value('dropbox-api-arg'),
            r'{"path":"/m\u00fasica/b.mp3"}',
          );
          request.response
            ..statusCode = 206
            ..add([9]);
      }
    });
    final base = 'http://127.0.0.1:${server.port}';
    final endpoints = StorageEndpoints(
      dropboxAuth: '$base/authorize',
      dropboxApi: base,
      dropboxContent: base,
    );
    String? page;
    final config = await dropboxSignIn(
      client: 'KEY',
      endpoints: endpoints,
      port: 0,
      open: (url) async {
        expect(url.queryParameters['client_id'], 'KEY');
        expect(url.queryParameters['code_challenge_method'], 'S256');
        final client = HttpClient();
        final response = await (await client.getUrl(url)).close();
        page = await utf8.decodeStream(response);
        client.close();
      },
    );
    // The page sends the person back to Orbit by itself.
    expect(page, contains('scheme=orbitmedia'));
    expect(config['refresh'], 'R1');
    final dropbox = DropboxBackend(config, endpoints, (_) async {});
    final entries = await dropbox.list('');
    expect(entries.map((e) => e.name), ['Música', 'b.mp3']);
    expect(await _all(dropbox.read('/música/b.mp3', 0, 1)), [9]);
  });

  test('an SMB share is listed and read through the phone', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('orbit/smb-test');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'list') {
        return [
          {'name': 'Films', 'folder': true, 'size': 0, 'modified': 5},
        ];
      }
      final args = call.arguments as Map;
      if (args['path'] == 'gone.mkv') {
        throw PlatformException(code: 'missing');
      }
      return Uint8List.fromList(
        List.generate(
            args['length'] as int, (i) => (args['offset'] as int) + i),
      );
    });
    final share = SmbBackend(
      {'host': 'nas', 'share': 'media', 'user': 'ana', 'pass': 'pw'},
      channel: channel,
    );
    final entries = await share.list('Shows');
    expect(entries.single.ref, r'Shows\Films');
    expect((calls.single.arguments as Map)['share'], 'media');
    expect(await _all(share.read(r'Shows\a.mkv', 2, 6)), [2, 3, 4, 5]);
    await expectLater(
      _all(share.read('gone.mkv', 0, 4)),
      throwsA(
        isA<StorageException>()
            .having((e) => e.problem, 'problem', StorageProblem.notFound),
      ),
    );
  });

  group('the library', () {
    late OrbitDatabase db;
    late _MemoryBackend backend;

    MediaStorage open() =>
        MediaStorage(db: db, backends: (account, save) => backend);

    setUp(() {
      db = OrbitDatabase.memory();
      addTearDown(db.close);
      backend = _MemoryBackend(
        {
          '': [const StorageEntry(ref: '/tv', name: 'TV', folder: true)],
          '/tv': [
            const StorageEntry(ref: '/tv/tw', name: 'Tidewater', folder: true),
            const StorageEntry(
                ref: '/tv/notes.txt',
                name: 'notes.txt',
                folder: false,
                size: 4),
            const StorageEntry(ref: '/tv/locked', name: 'Locked', folder: true),
          ],
          '/tv/tw': [
            const StorageEntry(
                ref: '/tv/tw/e1.mkv',
                name: 'S01E01.mkv',
                folder: false,
                size: 6,
                modified: 9),
            const StorageEntry(
                ref: '/tv/tw/song.mp3',
                name: 'Mira Vale - Low Tide.mp3',
                folder: false,
                size: 4),
          ],
        },
        {
          '/tv/tw/e1.mkv': [0, 1, 2, 3, 4, 5],
          '/tv/tw/song.mp3': [1, 2, 3, 4],
        },
      );
    });

    test('folders feed videos and songs, and survive a restart', () async {
      final storage = open();
      final account = await storage.connect(StorageKind.webdav, 'Home NAS', {
        'url': 'http://nas',
      });
      final chat = await storage.addFolder(account, '/tv', 'TV');
      expect(isStorageChat(chat), isTrue);
      expect(await storage.addFolder(account, '/tv', 'TV'), chat);

      final source = CombinedSource(_NoTelegram(), storage);
      final videos = await source.fetchMedia(chat);
      // The folder that cannot be read is passed over.
      expect(videos.single.fileName, 'S01E01.mkv');
      expect(videos.single.caption, 'Tidewater');
      expect(videos.single.date, 9);
      final tracks = await source.fetchTracks(chat);
      expect(tracks.single.title, 'Low Tide');
      expect(tracks.single.artist, 'Mira Vale');
      // Telegram's own channels still go to Telegram.
      expect((await source.fetchMedia(5)).single.fileName, 'a.mkv');

      // After a restart the file is found again without a new scan.
      final again = CombinedSource(_NoTelegram(), open());
      backend.listed.clear();
      final handle = await again.openStream(videos.single);
      addTearDown(handle.stop);
      expect(Uri.parse(handle.url).host, '127.0.0.1');
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(handle.url));
      request.headers.set('range', 'bytes=2-4');
      final response = await request.close();
      expect(response.statusCode, 206);
      expect(await _all(response), [2, 3, 4]);
      client.close();
      expect(backend.listed, isEmpty);

      final gone = await storage.disconnect(account.id);
      expect(gone, [chat]);
      expect(storage.accounts, isEmpty);
      await expectLater(
        source.openStream(videos.single),
        throwsA(isA<StorageException>()),
      );
    });

    test('a storage that cannot be read is not connected', () async {
      backend.folders.remove('');
      final storage = open();
      await expectLater(
        storage.connect(StorageKind.webdav, 'x', {'url': 'http://nas'}),
        throwsA(isA<StorageException>()),
      );
      expect(storage.accounts, isEmpty);
    });

    testWidgets('a folder is browsed to and added as Series', (tester) async {
      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final opened = <Uri>[];
      final storage = open();
      final source = CombinedSource(_NoTelegram(), storage);
      await tester.runAsync(
        () => storage.connect(StorageKind.webdav, 'Home NAS', {'url': 'x'}),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            mediaStorageProvider.overrideWith((ref) => storage),
            mediaChannelSourceProvider.overrideWithValue(source),
            storageOpenPageProvider.overrideWithValue((url) async {
              opened.add(url);
              // No browser here: the sign-in ends at once.
              throw const StorageException(StorageProblem.denied);
            }),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: MediaTheme(child: MediaStorageScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Home NAS'), findsOneWidget);
      expect(find.textContaining('No folders added yet'), findsOneWidget);
      for (final kind in StorageKind.values) {
        expect(
            find.byKey(ValueKey('storage-add-${kind.name}')), findsOneWidget);
      }

      // Dropbox opens its sign-in page straight from the list.
      await tester.tap(find.byKey(const ValueKey('storage-add-dropbox')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(opened.single.host, 'www.dropbox.com');
      expect(opened.single.queryParameters['redirect_uri'], dropboxRedirect);
      expect(find.byKey(const ValueKey('storage-connect')), findsNothing);
      expect(find.byKey(const ValueKey('storage-status')), findsOneWidget);

      // Google Drive and OneDrive are listed but not open yet.
      expect(find.text('Coming soon'), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('storage-add-gdrive')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('storage-connect')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('storage-account-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('TV'));
      await tester.pumpAndSettle();
      expect(find.text('Tidewater'), findsOneWidget);
      expect(find.text('notes.txt'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('storage-add-folder')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Series'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('storage-added')), findsOneWidget);
      expect(storage.folders.single.ref, '/tv');
      final container = ProviderScope.containerOf(
        tester.element(find.byKey(const ValueKey('storage-added'))),
      );
      final library = container.read(mediaLibraryProvider);
      expect(library.channels.single.kind, MediaKind.tv);
      expect(library.channels.single.chatId, storage.folders.single.chatId);
      expect(container.read(musicLibraryProvider).channels, isEmpty);
    });
  });
}
