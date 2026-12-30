import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/media/channel_source.dart';
import 'package:orbit/media/media_library.dart';
import 'package:orbit/media/media_models.dart';
import 'package:orbit/media/tmdb_client.dart';
import 'package:orbit/music/audio_tags.dart';
import 'package:orbit/vault/vault_service.dart';

class _Source implements MediaChannelSource {
  _Source(this.videos);

  final List<MediaItem> videos;

  @override
  Future<List<MediaChat>> listChats() async => const [];

  @override
  Future<List<PublicChat>> searchPublic(String query) async => const [];

  @override
  Future<List<MediaItem>> fetchMedia(int chatId, {String? username}) async =>
      videos;

  @override
  Future<MediaStreamHandle> openStream(MediaItem item) =>
      throw UnimplementedError();
}

class _MeasuringSource extends _Source implements MediaLengthSource {
  _MeasuringSource(super.videos, this.seconds);

  final int seconds;

  @override
  Future<int> videoSeconds(MediaItem item) async => seconds;
}

/// Two movies named "Second Wind": the better known runs 110 minutes, the
/// other 88.
Future<Map<String, dynamic>> _tmdb(Uri url, Map<String, String> headers) async {
  Map<String, Object?> title(int id, String name, String date) =>
      {'id': id, 'title': name, 'release_date': date};
  if (url.path.contains('search/movie')) {
    return {
      'results': [
        title(5, 'Second Wind', '2019-01-01'),
        title(6, 'Second Wind', '2024-01-01'),
        title(7, 'Second Wind Rising', '2020-01-01'),
      ],
    };
  }
  if (url.path.endsWith('movie/5')) return {'id': 5, 'runtime': 110};
  if (url.path.endsWith('movie/6')) return {'id': 6, 'runtime': 88};
  return {'results': <Object>[]};
}

MediaItem _file({int seconds = 0, String name = 'Second.Wind.1080p.mp4'}) =>
    MediaItem(
      chatId: 1,
      messageId: 10,
      fileName: name,
      size: 100,
      durationSeconds: seconds,
    );

Future<MediaLibrary> _library(MediaChannelSource source) async {
  final db = OrbitDatabase.memory();
  addTearDown(db.close);
  final library = MediaLibrary(
    db: db,
    source: source,
    tmdb: (token) => TmdbClient(token: token, fetch: _tmdb),
  );
  await library.setToken('token');
  await library.addChannel(
    const MediaChannel(chatId: 1, title: 'Films', kind: MediaKind.movie),
  );
  return library;
}

void main() {
  test('of two movies with one name, the one as long as the file is taken',
      () async {
    // 1 h 27 min 42 s.
    final library = await _library(_Source([_file(seconds: 5262)]));
    expect(library.items.single.titleKey, 'movie:6');
  });

  test('a year in the file name still decides by itself', () async {
    final library = await _library(
      _Source([_file(seconds: 5262, name: 'Second.Wind.2019.mp4')]),
    );
    expect(library.items.single.titleKey, 'movie:5');
  });

  test('a file as long as neither is left for review', () async {
    final library = await _library(_Source([_file(seconds: 40 * 60)]));
    expect(library.items.single.titleKey, isNull);
  });

  test('a storage file is measured from its header', () async {
    final library = await _library(_MeasuringSource([_file()], 5262));
    expect(library.items.single.titleKey, 'movie:6');
    expect(library.items.single.durationSeconds, 5262);
  });

  test('a length learned while playing puts a wrong first guess right',
      () async {
    final library = await _library(_Source([_file()]));
    // Nothing says how long it plays: the better known one is taken.
    expect(library.items.single.titleKey, 'movie:5');
    await library.learnDuration(library.items.single, 5262);
    expect(library.items.single.titleKey, 'movie:6');
    expect(library.items.single.durationSeconds, 5262);
  });

  test('a match that already fits is left alone', () async {
    final library = await _library(_Source([_file()]));
    await library.learnDuration(library.items.single, 110 * 60);
    expect(library.items.single.titleKey, 'movie:5');
  });

  test('the length of an MP4 is read from its header', () async {
    Uint8List box(String type, List<int> body) {
      final out = ByteData(8 + body.length)..setUint32(0, 8 + body.length);
      final bytes = out.buffer.asUint8List();
      bytes.setRange(4, 8, type.codeUnits);
      bytes.setRange(8, bytes.length, body);
      return bytes;
    }

    final mvhd = ByteData(20)
      ..setUint32(12, 1000) // units a second
      ..setUint32(16, 5262000);
    final file = Uint8List.fromList([
      ...box('ftyp', 'isom0000'.codeUnits),
      ...box('moov', box('mvhd', mvhd.buffer.asUint8List())),
    ]);
    Future<Uint8List> read(int start, int length) async =>
        Uint8List.sublistView(file, start, start + length);
    expect(await readMp4Seconds(read, file.length), 5262);
    final other = Uint8List.fromList(List.filled(64, 7));
    expect(
      await readMp4Seconds(
        (start, length) async =>
            Uint8List.sublistView(other, start, start + length),
        other.length,
      ),
      0,
    );
  });
}
