import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:xml/xml.dart';

import 'range_server.dart';

enum UsenetProblem {
  /// The provider refused the name or password.
  account,

  /// The provider or the indexer cannot be reached.
  offline,

  /// Parts of the release are gone from the provider.
  missing,

  /// The release is compressed or locked with a password.
  packed,

  /// Nothing in the release can be played.
  noFile,
}

class UsenetException implements Exception {
  const UsenetException(this.problem);
  final UsenetProblem problem;
}

/// The user's account with a Usenet provider.
class NntpAccount {
  const NntpAccount({
    required this.host,
    this.port = 563,
    this.tls = true,
    this.user = '',
    this.password = '',
    this.connections = 8,
  });

  final String host;
  final int port;
  final bool tls;
  final String user;
  final String password;
  final int connections;
}

class NzbSegment {
  const NzbSegment(this.number, this.bytes, this.id);
  final int number;
  final int bytes;
  final String id;
}

class NzbFile {
  NzbFile(this.name, this.segments);
  String name;
  final List<NzbSegment> segments;

  int get bytes => segments.fold(0, (sum, s) => sum + s.bytes);
}

/// The files an NZB lists. [locked] is set when it names a password.
({List<NzbFile> files, bool locked}) parseNzb(String text) {
  final XmlDocument document;
  try {
    document = XmlDocument.parse(text);
  } on Object {
    throw const UsenetException(UsenetProblem.noFile);
  }
  final files = <NzbFile>[];
  for (final file in document.findAllElements('file')) {
    final subject = file.getAttribute('subject') ?? '';
    final quoted = RegExp('"([^"]+)"').firstMatch(subject)?.group(1);
    final segments = [
      for (final segment in file.findAllElements('segment'))
        NzbSegment(
          int.tryParse(segment.getAttribute('number') ?? '') ?? 0,
          int.tryParse(segment.getAttribute('bytes') ?? '') ?? 0,
          segment.innerText.trim(),
        ),
    ]..sort((a, b) => a.number - b.number);
    if (segments.isNotEmpty) files.add(NzbFile(quoted ?? subject, segments));
  }
  final locked = document
      .findAllElements('meta')
      .any((meta) => meta.getAttribute('type') == 'password');
  return (files: files, locked: locked);
}

/// One decoded article: a part of a file and where in the file it goes.
class YencPart {
  const YencPart(this.data, this.begin, this.size, this.name);
  final Uint8List data;
  final int begin;

  /// The size of the whole file; 0 when the article does not say.
  final int size;
  final String? name;
}

/// Decodes the body of an article as the server sent it, dot-stuffed and
/// yEnc encoded.
YencPart decodeArticle(Uint8List raw) {
  final out = Uint8List(raw.length);
  var written = 0;
  var begin = 0;
  var size = 0;
  String? name;
  var inData = false;
  var at = 0;
  final count = raw.length;
  while (at < count) {
    var eol = raw.indexOf(10, at);
    if (eol < 0) eol = count;
    var from = at;
    var to = eol > from && raw[eol - 1] == 13 ? eol - 1 : eol;
    at = eol + 1;
    if (to > from && raw[from] == 46) {
      if (to - from == 1) break;
      from++;
    }
    if (to - from >= 2 && raw[from] == 61 && raw[from + 1] == 121) {
      final line = latin1.decode(Uint8List.sublistView(raw, from, to));
      int? number(String key) {
        final found = RegExp(' $key=(\\d+)').firstMatch(line)?.group(1);
        return found == null ? null : int.tryParse(found);
      }

      if (line.startsWith('=ybegin ')) {
        size = number('size') ?? 0;
        name = RegExp(r' name=(.*)$').firstMatch(line)?.group(1)?.trim();
        inData = true;
        continue;
      }
      if (line.startsWith('=ypart ')) {
        begin = (number('begin') ?? 1) - 1;
        continue;
      }
      if (line.startsWith('=yend')) break;
    }
    if (!inData) continue;
    while (from < to) {
      var byte = raw[from++];
      if (byte == 61 && from < to) byte = raw[from++] - 64;
      out[written++] = (byte - 42) & 0xff;
    }
  }
  if (!inData) throw const UsenetException(UsenetProblem.missing);
  return YencPart(Uint8List.sublistView(out, 0, written), begin, size, name);
}

class _Wire {
  _Wire(this._socket) {
    _socket.listen(
      (chunk) {
        _chunks.add(chunk);
        _wake?.complete();
        _wake = null;
      },
      onError: (Object _) => _end(),
      onDone: _end,
      cancelOnError: true,
    );
  }

  final Socket _socket;
  final _chunks = Queue<Uint8List>();
  Uint8List _pending = Uint8List(0);
  Completer<void>? _wake;
  bool _done = false;

  void _end() {
    _done = true;
    _wake?.complete();
    _wake = null;
  }

  Future<Uint8List> _next() async {
    while (_chunks.isEmpty) {
      if (_done) throw const SocketException('closed');
      await (_wake = Completer<void>())
          .future
          .timeout(const Duration(seconds: 30));
    }
    return _chunks.removeFirst();
  }

  void send(String line) => _socket.add(latin1.encode('$line\r\n'));

  Future<String> line() async {
    while (true) {
      final eol = _pending.indexOf(10);
      if (eol >= 0) {
        final line = latin1.decode(Uint8List.sublistView(_pending, 0, eol));
        _pending = Uint8List.sublistView(_pending, eol + 1);
        return line.trimRight();
      }
      final more = await _next();
      _pending = Uint8List.fromList([..._pending, ...more]);
    }
  }

  /// Everything up to the line holding a single dot.
  Future<Uint8List> untilDot() async {
    final parts = <Uint8List>[_pending];
    _pending = Uint8List(0);
    var total = parts.first.length;
    bool ended() {
      const end = [13, 10, 46, 13, 10];
      if (total < 3) return false;
      final tail = <int>[];
      for (var p = parts.length - 1; p >= 0 && tail.length < 5; p--) {
        final part = parts[p];
        for (var i = part.length - 1; i >= 0 && tail.length < 5; i--) {
          tail.insert(0, part[i]);
        }
      }
      if (total == 3) return tail[0] == 46 && tail[1] == 13 && tail[2] == 10;
      for (var i = 0; i < 5; i++) {
        if (tail[i] != end[i]) return false;
      }
      return true;
    }

    while (!ended()) {
      final more = await _next();
      parts.add(more);
      total += more.length;
    }
    final all = BytesBuilder(copy: false);
    parts.forEach(all.add);
    return all.takeBytes();
  }

  void close() => _socket.destroy();
}

/// One signed-in connection to the provider.
class NntpConnection {
  NntpConnection._(this._wire);

  final _Wire _wire;

  static Future<NntpConnection> open(NntpAccount account) async {
    final Socket socket;
    try {
      const wait = Duration(seconds: 15);
      socket = account.tls
          ? await SecureSocket.connect(account.host, account.port,
              timeout: wait)
          : await Socket.connect(account.host, account.port, timeout: wait);
    } on Object {
      throw const UsenetException(UsenetProblem.offline);
    }
    final wire = _Wire(socket);
    try {
      final hello = await wire.line();
      if (!hello.startsWith('200') && !hello.startsWith('201')) {
        throw const UsenetException(UsenetProblem.offline);
      }
      if (account.user.isNotEmpty) {
        wire.send('AUTHINFO USER ${account.user}');
        var answer = await wire.line();
        if (answer.startsWith('381')) {
          wire.send('AUTHINFO PASS ${account.password}');
          answer = await wire.line();
        }
        if (!answer.startsWith('281')) {
          throw const UsenetException(UsenetProblem.account);
        }
      }
      return NntpConnection._(wire);
    } on UsenetException {
      wire.close();
      rethrow;
    } on Object {
      wire.close();
      throw const UsenetException(UsenetProblem.offline);
    }
  }

  Future<Uint8List> body(String id) async {
    _wire.send('BODY <$id>');
    final answer = await _wire.line();
    if (answer.startsWith('222')) return _wire.untilDot();
    if (answer.startsWith('43')) {
      throw const UsenetException(UsenetProblem.missing);
    }
    if (answer.startsWith('48')) {
      throw const UsenetException(UsenetProblem.account);
    }
    throw const SocketException('unexpected answer');
  }

  void close() => _wire.close();
}

/// A few connections to the provider, shared by everything being read.
class NntpPool {
  NntpPool(this.account);

  final NntpAccount account;
  final _idle = <NntpConnection>[];
  final _waiters = Queue<Completer<void>>();
  int _open = 0;
  bool _closed = false;

  Future<Uint8List> _once(String id) async {
    while (_idle.isEmpty && _open >= account.connections) {
      final turn = Completer<void>();
      _waiters.add(turn);
      await turn.future;
    }
    if (_closed) throw const UsenetException(UsenetProblem.offline);
    var connection = _idle.isEmpty ? null : _idle.removeLast();
    try {
      if (connection == null) {
        _open++;
        try {
          connection = await NntpConnection.open(account);
        } on Object {
          _open--;
          rethrow;
        }
      }
      try {
        final data = await connection.body(id);
        _keep(connection);
        return data;
      } on UsenetException catch (error) {
        if (error.problem == UsenetProblem.missing) {
          _keep(connection);
        } else {
          _open--;
          connection.close();
        }
        rethrow;
      } on Object {
        _open--;
        connection.close();
        throw const UsenetException(UsenetProblem.offline);
      }
    } finally {
      if (_waiters.isNotEmpty) _waiters.removeFirst().complete();
    }
  }

  void _keep(NntpConnection connection) {
    if (_closed) {
      connection.close();
    } else {
      _idle.add(connection);
    }
  }

  /// The body of one article. A dropped connection is tried once more.
  Future<Uint8List> body(String id) async {
    try {
      return await _once(id);
    } on UsenetException catch (error) {
      if (error.problem != UsenetProblem.offline || _closed) rethrow;
      return _once(id);
    }
  }

  void close() {
    _closed = true;
    for (final connection in _idle) {
      connection.close();
    }
    _idle.clear();
    while (_waiters.isNotEmpty) {
      _waiters.removeFirst().complete();
    }
  }
}

/// One file of a release, read article by article.
class SegmentFile {
  SegmentFile(this._pool, this.file);

  static const _kept = 40;

  final NntpPool _pool;
  final NzbFile file;
  final _parts = <int, Future<YencPart>>{};
  int length = 0;
  int _partSize = 1;

  String get name => file.name;

  Future<YencPart> part(int index) {
    final known = _parts.remove(index);
    final part =
        known ?? _pool.body(file.segments[index].id).then(decodeArticle);
    _parts[index] = part;
    if (known == null) {
      part.ignore();
      if (_parts.length > _kept) _parts.remove(_parts.keys.first);
    }
    return part;
  }

  /// Reads the first article, which says how large the file and its parts
  /// are and what the file is really called.
  Future<void> prepare() async {
    final first = await part(0);
    _partSize = max(1, first.data.length);
    length = first.size > 0
        ? first.size
        : file.segments.length == 1
            ? first.data.length
            : file.bytes;
    final real = first.name;
    if (real != null && real.isNotEmpty) file.name = real;
  }

  Future<Uint8List> head() async => (await part(0)).data;

  Stream<List<int>> read(int start, int end) async* {
    final count = file.segments.length;
    var index = min(start ~/ _partSize, count - 1);
    var at = start;
    var hops = 0;
    while (at < end) {
      if (index < 0 || index >= count || hops > 6) {
        throw const UsenetException(UsenetProblem.missing);
      }
      final ahead = min(count, index + _pool.account.connections);
      for (var next = index + 1; next < ahead; next++) {
        part(next).ignore();
      }
      final found = await part(index);
      final from = at - found.begin;
      if (from < 0) {
        index--;
        hops++;
        continue;
      }
      if (from >= found.data.length) {
        index++;
        hops++;
        continue;
      }
      hops = 0;
      final to = min(found.data.length, end - found.begin);
      yield Uint8List.sublistView(found.data, from, to);
      at = found.begin + to;
      index++;
    }
  }
}

final videoName = RegExp(
  r'\.(mkv|mp4|m4v|avi|mov|webm|ts|m2ts|wmv|mpg|mpeg)$',
  caseSensitive: false,
);
final _sample = RegExp(r'(^|[^a-z])sample([^a-z]|$)', caseSensitive: false);
final _volume = RegExp(
  r'\.part(\d+)\.rar$|\.(rar)$|\.([rs])(\d\d)$',
  caseSensitive: false,
);

/// Where a RAR volume comes in its set; null for other files.
int? rarVolumeOrder(String name) {
  final match = _volume.firstMatch(name);
  if (match == null) return null;
  if (match.group(1) != null) return int.parse(match.group(1)!);
  if (match.group(2) != null) return -1;
  final letter = match.group(3)!.toLowerCase() == 'r' ? 0 : 100;
  return letter + int.parse(match.group(4)!);
}

typedef RarEntry = ({String name, int offset, int size});

int _u16(Uint8List b, int at) => b[at] | b[at + 1] << 8;
int _u32(Uint8List b, int at) =>
    b[at] | b[at + 1] << 8 | b[at + 2] << 16 | b[at + 3] << 24;

/// Finds the video kept, uncompressed, in a RAR volume whose start is
/// [head]: its name, and where in the volume its bytes are. Throws
/// [UsenetProblem.packed] for compressed or locked archives.
RarEntry? findRarVideo(Uint8List head, {String? wanted}) {
  const packed = UsenetException(UsenetProblem.packed);
  bool starts(List<int> magic) {
    if (head.length < magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (head[i] != magic[i]) return false;
    }
    return true;
  }

  bool fits(String name) =>
      wanted != null ? name == wanted : videoName.hasMatch(name);
  try {
    if (starts(const [0x52, 0x61, 0x72, 0x21, 0x1a, 0x07, 0x01, 0x00])) {
      var at = 8;
      while (at + 7 < head.length) {
        var cursor = at + 4;
        int vint() {
          var value = 0;
          var shift = 0;
          while (true) {
            final byte = head[cursor++];
            value |= (byte & 0x7f) << shift;
            if (byte & 0x80 == 0) return value;
            shift += 7;
          }
        }

        final headSize = vint();
        final headStart = cursor;
        final type = vint();
        final flags = vint();
        final extraSize = flags & 1 != 0 ? vint() : 0;
        final dataSize = flags & 2 != 0 ? vint() : 0;
        if (type == 4) throw packed;
        if (type == 5) return null;
        if (type == 2) {
          final fileFlags = vint();
          vint();
          vint();
          if (fileFlags & 2 != 0) cursor += 4;
          if (fileFlags & 4 != 0) cursor += 4;
          final method = (vint() >> 7) & 7;
          vint();
          final nameLength = vint();
          final name = utf8.decode(
            Uint8List.sublistView(head, cursor, cursor + nameLength),
            allowMalformed: true,
          );
          if (fileFlags & 1 == 0 && fits(name)) {
            if (method != 0) throw packed;
            cursor = headStart + headSize - extraSize;
            final extraEnd = headStart + headSize;
            while (extraSize > 0 && cursor < extraEnd) {
              final recordSize = vint();
              final recordStart = cursor;
              if (vint() == 1) throw packed;
              cursor = recordStart + recordSize;
            }
            return (name: name, offset: headStart + headSize, size: dataSize);
          }
        }
        at = headStart + headSize + dataSize;
      }
      return null;
    }
    if (starts(const [0x52, 0x61, 0x72, 0x21, 0x1a, 0x07, 0x00])) {
      var at = 7;
      while (at + 7 <= head.length) {
        final type = head[at + 2];
        final flags = _u16(head, at + 3);
        final size = _u16(head, at + 5);
        if (size < 7) return null;
        if (type == 0x73 && flags & 0x80 != 0) throw packed;
        if (type == 0x7b) return null;
        if (type == 0x74) {
          var pack = _u32(head, at + 7);
          final method = head[at + 25];
          final nameSize = _u16(head, at + 26);
          var nameAt = at + 32;
          if (flags & 0x100 != 0) {
            pack += _u32(head, at + 32) * 0x100000000;
            nameAt += 8;
          }
          var bytes = Uint8List.sublistView(head, nameAt, nameAt + nameSize);
          final zero = bytes.indexOf(0);
          if (zero >= 0) bytes = Uint8List.sublistView(bytes, 0, zero);
          final name =
              utf8.decode(bytes, allowMalformed: true).replaceAll(r'\', '/');
          if (flags & 0xe0 != 0xe0 && fits(name)) {
            if (method != 0x30 || flags & 0x04 != 0) throw packed;
            return (name: name, offset: at + size, size: pack);
          }
          at += size + pack;
        } else {
          at += size + (flags & 0x8000 != 0 ? _u32(head, at + 7) : 0);
        }
      }
      return null;
    }
  } on RangeError {
    // The headers run past the first article; nothing found in it.
  }
  return null;
}

class _Joined implements RangeSource {
  _Joined(this.name, this._pieces, this._pool)
      : length = _pieces.fold(0, (sum, p) => sum + p.size);

  final List<({SegmentFile file, int offset, int size})> _pieces;
  final NntpPool _pool;

  @override
  final String name;

  @override
  final int length;

  @override
  Stream<List<int>> read(int start, int end) async* {
    var base = 0;
    for (final piece in _pieces) {
      final from = max(start, base);
      final to = min(end, base + piece.size);
      if (from < to) {
        yield* piece.file.read(
          piece.offset + from - base,
          piece.offset + to - base,
        );
      }
      base += piece.size;
      if (base >= end) break;
    }
  }

  @override
  Future<void> close() async => _pool.close();
}

/// Finds what can be played in a release: a video posted as it is, or
/// one kept uncompressed in a set of RAR volumes.
Future<RangeSource> openRelease(NntpPool pool, List<NzbFile> listed) async {
  var files = [for (final file in listed) SegmentFile(pool, file)];
  SegmentFile? video() {
    final found = [
      for (final file in files)
        if (videoName.hasMatch(file.name) && !_sample.hasMatch(file.name)) file,
    ]..sort((a, b) => b.file.bytes - a.file.bytes);
    return found.firstOrNull;
  }

  List<SegmentFile> volumes() => [
        for (final file in files)
          if (rarVolumeOrder(file.name) != null) file,
      ]..sort(
          (a, b) => rarVolumeOrder(a.name)! - rarVolumeOrder(b.name)!,
        );

  var direct = video();
  var rars = volumes();
  if (direct == null && rars.isEmpty) {
    // Hidden names: the first article of each file carries the real one.
    files = [
      for (final file in files)
        if (file.file.bytes > 1024 * 1024) file,
    ];
    await Future.wait(files.map((file) => file.prepare()));
    direct = video();
    rars = volumes();
  }
  if (direct != null) {
    await direct.prepare();
    return _Joined(
      direct.name,
      [(file: direct, offset: 0, size: direct.length)],
      pool,
    );
  }
  if (rars.isEmpty) throw const UsenetException(UsenetProblem.noFile);
  await Future.wait(rars.map((file) => file.prepare()));
  // Preparing may have learnt real names; the order follows them.
  rars.sort((a, b) {
    final first = rarVolumeOrder(a.name) ?? 0;
    return first - (rarVolumeOrder(b.name) ?? 0);
  });
  String? name;
  final pieces = <({SegmentFile file, int offset, int size})>[];
  for (final volume in rars) {
    final entry = findRarVideo(await volume.head(), wanted: name);
    if (entry == null) {
      if (name == null) continue;
      break;
    }
    name ??= entry.name;
    pieces.add(
      (
        file: volume,
        offset: entry.offset,
        size: min(entry.size, volume.length - entry.offset),
      ),
    );
  }
  if (name == null || pieces.isEmpty) {
    throw const UsenetException(UsenetProblem.noFile);
  }
  return _Joined(name, pieces, pool);
}

/// A release an indexer lists.
class UsenetRelease {
  const UsenetRelease({
    required this.title,
    required this.nzbUrl,
    this.size = 0,
  });

  final String title;
  final String nzbUrl;
  final int size;
}

/// The releases in a Newznab answer.
List<UsenetRelease> parseNewznab(String text) {
  final XmlDocument document;
  try {
    document = XmlDocument.parse(text);
  } on Object {
    throw const UsenetException(UsenetProblem.offline);
  }
  if (document.findAllElements('error').isNotEmpty) {
    throw const UsenetException(UsenetProblem.account);
  }
  final found = <UsenetRelease>[];
  for (final item in document.findAllElements('item')) {
    final enclosure = item.findElements('enclosure').firstOrNull;
    final url = enclosure?.getAttribute('url') ??
        item.findElements('link').firstOrNull?.innerText.trim();
    if (url == null || !url.startsWith('http')) continue;
    var size = int.tryParse(enclosure?.getAttribute('length') ?? '') ?? 0;
    for (final attribute in item.children.whereType<XmlElement>()) {
      if (attribute.name.local == 'attr' &&
          attribute.getAttribute('name') == 'size') {
        size = int.tryParse(attribute.getAttribute('value') ?? '') ?? size;
      }
    }
    found.add(
      UsenetRelease(
        title: item.findElements('title').firstOrNull?.innerText.trim() ?? '',
        nzbUrl: url,
        size: size,
      ),
    );
  }
  return found;
}
