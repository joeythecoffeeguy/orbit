import 'dart:convert';
import 'dart:typed_data';

/// What a song file says about itself.
class AudioTags {
  const AudioTags({
    this.title,
    this.artist,
    this.album,
    this.year,
    this.picture,
  });

  final String? title;
  final String? artist;
  final String? album;
  final int? year;

  /// The embedded cover, as the JPEG or PNG bytes stored in the file.
  final Uint8List? picture;

  bool get isEmpty =>
      title == null &&
      artist == null &&
      album == null &&
      year == null &&
      picture == null;

  AudioTags withPicture(Uint8List? bytes) => AudioTags(
        title: title,
        artist: artist,
        album: album,
        year: year,
        picture: bytes,
      );
}

/// Reads [length] bytes of a file from [start]. May return fewer at the end.
typedef RangeRead = Future<Uint8List> Function(int start, int length);

/// Covers larger than this are left in the file.
const _maxPicture = 6 * 1024 * 1024;

/// Reads a file through [RangeRead] in large aligned pieces, so that many
/// small reads cost few downloads.
class _File {
  _File(this._read, this.size);

  static const _piece = 128 * 1024;
  final RangeRead _read;
  final int size;
  final _pieces = <int, Uint8List>{};

  Future<Uint8List> bytes(int start, int length) async {
    if (start < 0 || length <= 0 || start >= size) return Uint8List(0);
    final end = start + length > size ? size : start + length;
    final out = Uint8List(end - start);
    for (var at = start; at < end;) {
      final index = at ~/ _piece;
      final piece = _pieces[index] ??= await _read(
        index * _piece,
        (index + 1) * _piece > size ? size - index * _piece : _piece,
      );
      final offset = at - index * _piece;
      if (offset >= piece.length) {
        return Uint8List.sublistView(out, 0, at - start);
      }
      final take = (piece.length - offset).clamp(0, end - at);
      out.setRange(at - start, at - start + take, piece, offset);
      at += take;
    }
    return out;
  }
}

int _be(Uint8List b, int at, int count) {
  var value = 0;
  for (var i = 0; i < count; i++) {
    value = (value << 8) | b[at + i];
  }
  return value;
}

int _le32(Uint8List b, int at) =>
    b[at] | (b[at + 1] << 8) | (b[at + 2] << 16) | (b[at + 3] << 24);

int _syncsafe(Uint8List b, int at) =>
    ((b[at] & 0x7f) << 21) |
    ((b[at + 1] & 0x7f) << 14) |
    ((b[at + 2] & 0x7f) << 7) |
    (b[at + 3] & 0x7f);

String? _clean(String? text) {
  final trimmed = text?.replaceAll('\u0000', ' ').trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

int? _year(String? text) {
  final match = RegExp(r'(1[89]|20)\d\d').firstMatch(text ?? '');
  return match == null ? null : int.parse(match.group(0)!);
}

/// The tags of a song file: ID3v2 in MP3 and others, FLAC, MP4 and M4A, and
/// Ogg Vorbis or Opus. Null when the file has none that can be read.
Future<AudioTags?> readAudioTags(RangeRead read, int size) async {
  final file = _File(read, size);
  try {
    final head = await file.bytes(0, 12);
    if (head.length < 12) return null;
    final magic = latin1.decode(head.sublist(0, 4));
    AudioTags? tags;
    if (magic.startsWith('ID3')) {
      tags = await _id3(file, head);
    } else if (magic == 'fLaC') {
      tags = await _flac(file, 4);
    } else if (magic == 'OggS') {
      tags = await _ogg(file);
    } else if (latin1.decode(head.sublist(4, 8)) == 'ftyp') {
      tags = await _mp4(file);
    }
    return tags == null || tags.isEmpty ? null : tags;
  } on RangeError {
    // A tag that points outside the file.
    return null;
  } on FormatException {
    return null;
  }
}

String _text(Uint8List data, int encoding) {
  switch (encoding) {
    case 1:
      if (data.length >= 2 && data[0] == 0xfe && data[1] == 0xff) {
        return _utf16(data.sublist(2), Endian.big);
      }
      final start =
          data.length >= 2 && data[0] == 0xff && data[1] == 0xfe ? 2 : 0;
      return _utf16(data.sublist(start), Endian.little);
    case 2:
      return _utf16(data, Endian.big);
    case 3:
      return utf8.decode(data, allowMalformed: true);
    default:
      return latin1.decode(data);
  }
}

String _utf16(Uint8List data, Endian endian) {
  final view = ByteData.sublistView(data);
  return String.fromCharCodes([
    for (var i = 0; i + 1 < data.length; i += 2) view.getUint16(i, endian),
  ]);
}

/// Where a null-terminated string ends, for the frame's text encoding.
int _terminator(Uint8List data, int from, int encoding) {
  if (encoding == 1 || encoding == 2) {
    for (var i = from; i + 1 < data.length; i += 2) {
      if (data[i] == 0 && data[i + 1] == 0) return i;
    }
    return data.length;
  }
  final at = data.indexOf(0, from);
  return at < 0 ? data.length : at;
}

Future<AudioTags?> _id3(_File file, Uint8List head) async {
  final version = head[3];
  final tagSize = _syncsafe(head, 6);
  // A FLAC file can carry an ID3 tag in front of its own.
  final after = await file.bytes(10 + tagSize, 4);
  final flac = after.length == 4 && latin1.decode(after) == 'fLaC'
      ? await _flac(file, 10 + tagSize + 4)
      : null;
  final body = await file.bytes(10, tagSize.clamp(0, _maxPicture + 65536));
  String? title, artist, album, date;
  Uint8List? picture;
  final small = version == 2;
  final headerSize = small ? 6 : 10;
  for (var at = 0; at + headerSize <= body.length;) {
    if (body[at] == 0) break;
    final id = latin1.decode(body.sublist(at, at + (small ? 3 : 4)));
    final length = small
        ? _be(body, at + 3, 3)
        : version == 4
            ? _syncsafe(body, at + 4)
            : _be(body, at + 4, 4);
    final start = at + headerSize;
    if (length <= 0 || start + length > body.length) break;
    final data = Uint8List.sublistView(body, start, start + length);
    String text() => _text(Uint8List.sublistView(data, 1), data[0]);
    switch (id) {
      case 'TIT2' || 'TT2':
        title = text();
      case 'TPE1' || 'TP1':
        artist = text();
      case 'TALB' || 'TAL':
        album = text();
      case 'TDRC' || 'TYER' || 'TYE':
        date ??= text();
      case 'APIC' when picture == null:
        final encoding = data[0];
        final mimeEnd = _terminator(data, 1, 0);
        final descriptionEnd = _terminator(data, mimeEnd + 2, encoding);
        final from = descriptionEnd + (encoding == 1 || encoding == 2 ? 2 : 1);
        if (from < data.length) picture = data.sublist(from);
      case 'PIC' when picture == null:
        final encoding = data[0];
        final descriptionEnd = _terminator(data, 5, encoding);
        final from = descriptionEnd + (encoding == 1 || encoding == 2 ? 2 : 1);
        if (from < data.length) picture = data.sublist(from);
    }
    at = start + length;
  }
  return AudioTags(
    title: _clean(title) ?? flac?.title,
    artist: _clean(artist) ?? flac?.artist,
    album: _clean(album) ?? flac?.album,
    year: _year(date) ?? flac?.year,
    picture: picture ?? flac?.picture,
  );
}

AudioTags _vorbisComments(Uint8List data, int at) {
  String? title, artist, album, date;
  Uint8List? picture;
  final vendor = _le32(data, at);
  at += 4 + vendor;
  final count = _le32(data, at);
  at += 4;
  for (var i = 0; i < count && at + 4 <= data.length; i++) {
    final length = _le32(data, at);
    at += 4;
    if (length < 0 || at + length > data.length) break;
    final entry = Uint8List.sublistView(data, at, at + length);
    at += length;
    final equals = entry.indexOf(0x3d);
    if (equals <= 0) continue;
    final key = latin1.decode(entry.sublist(0, equals)).toUpperCase();
    String value() =>
        utf8.decode(entry.sublist(equals + 1), allowMalformed: true);
    switch (key) {
      case 'TITLE':
        title ??= value();
      case 'ARTIST':
        artist ??= value();
      case 'ALBUM':
        album ??= value();
      case 'DATE' || 'YEAR':
        date ??= value();
      case 'METADATA_BLOCK_PICTURE' when picture == null:
        try {
          picture = _flacPicture(base64.decode(value().trim()));
        } on FormatException {
          // Not a picture after all.
        }
    }
  }
  return AudioTags(
    title: _clean(title),
    artist: _clean(artist),
    album: _clean(album),
    year: _year(date),
    picture: picture,
  );
}

/// The image inside a FLAC picture block.
Uint8List? _flacPicture(Uint8List block) {
  var at = 4;
  at += 4 + _be(block, at, 4); // MIME type
  at += 4 + _be(block, at, 4); // description
  at += 16; // width, height, depth, colours
  final length = _be(block, at, 4);
  at += 4;
  if (length <= 0 || at + length > block.length) return null;
  return block.sublist(at, at + length);
}

Future<AudioTags?> _flac(_File file, int at) async {
  AudioTags? comments;
  Uint8List? picture;
  for (var blocks = 0; blocks < 64; blocks++) {
    final header = await file.bytes(at, 4);
    if (header.length < 4) break;
    final type = header[0] & 0x7f;
    final length = _be(header, 1, 3);
    if (type == 4 && length < _maxPicture) {
      comments = _vorbisComments(await file.bytes(at + 4, length), 0);
    } else if (type == 6 && picture == null && length < _maxPicture) {
      picture = _flacPicture(await file.bytes(at + 4, length));
    }
    if (header[0] & 0x80 != 0) break;
    at += 4 + length;
  }
  if (comments == null) {
    return picture == null ? null : AudioTags(picture: picture);
  }
  return comments.picture != null ? comments : comments.withPicture(picture);
}

/// Ogg keeps its comments in the second packet, which can span pages.
Future<AudioTags?> _ogg(_File file) async {
  final packet = BytesBuilder(copy: false);
  var packets = 0;
  for (var at = 0, pages = 0; pages < 200; pages++) {
    final header = await file.bytes(at, 27);
    if (header.length < 27 || latin1.decode(header.sublist(0, 4)) != 'OggS') {
      break;
    }
    final table = await file.bytes(at + 27, header[26]);
    var data = at + 27 + table.length;
    for (final segment in table) {
      if (packets == 1) {
        if (packet.length + segment > _maxPicture * 2) return null;
        packet.add(await file.bytes(data, segment));
      }
      data += segment;
      // A segment shorter than 255 ends its packet.
      if (segment < 255) {
        if (packets == 1) {
          final bytes = packet.takeBytes();
          if (bytes.length > 8 &&
              latin1.decode(bytes.sublist(0, 8)) == 'OpusTags') {
            return _vorbisComments(bytes, 8);
          }
          if (bytes.length > 7 &&
              latin1.decode(bytes.sublist(1, 7)) == 'vorbis') {
            return _vorbisComments(bytes, 7);
          }
          return null;
        }
        packets++;
      }
    }
    at = data;
  }
  return null;
}

/// The children of an MP4 box between [from] and [end], by type.
Future<({int start, int end})?> _box(
  _File file,
  int from,
  int end,
  String type,
) async {
  for (var at = from, boxes = 0; at + 8 <= end && boxes < 4096; boxes++) {
    final header = await file.bytes(at, 16);
    if (header.length < 8) return null;
    var length = _be(header, 0, 4);
    var headerSize = 8;
    if (length == 1 && header.length == 16) {
      length = _be(header, 8, 8);
      headerSize = 16;
    } else if (length == 0) {
      length = end - at;
    }
    if (length < headerSize) return null;
    if (latin1.decode(header.sublist(4, 8)) == type) {
      return (start: at + headerSize, end: at + length);
    }
    at += length;
  }
  return null;
}

/// How long an MP4, M4V or MOV file plays, in seconds, read from its
/// header alone. Zero when the file is another kind or does not say.
Future<int> readMp4Seconds(RangeRead read, int size) async {
  final file = _File(read, size);
  try {
    final head = await file.bytes(0, 12);
    if (head.length < 12 || latin1.decode(head.sublist(4, 8)) != 'ftyp') {
      return 0;
    }
    final moov = await _box(file, 0, size, 'moov');
    if (moov == null) return 0;
    final mvhd = await _box(file, moov.start, moov.end, 'mvhd');
    if (mvhd == null) return 0;
    final body = await file.bytes(mvhd.start, 32);
    if (body.length < 20) return 0;
    // Version 1 keeps its times in eight bytes, version 0 in four.
    final long = body[0] == 1;
    if (long && body.length < 32) return 0;
    final scale = _be(body, long ? 20 : 12, 4);
    final length = _be(body, long ? 24 : 16, long ? 8 : 4);
    if (scale <= 0 || length <= 0) return 0;
    return length ~/ scale;
  } on Object {
    return 0;
  }
}

Future<AudioTags?> _mp4(_File file) async {
  final moov = await _box(file, 0, file.size, 'moov');
  if (moov == null) return null;
  final udta = await _box(file, moov.start, moov.end, 'udta');
  if (udta == null) return null;
  final meta = await _box(file, udta.start, udta.end, 'meta');
  if (meta == null) return null;
  // `meta` starts with four bytes of version and flags.
  final list = await _box(file, meta.start + 4, meta.end, 'ilst');
  if (list == null) return null;
  Future<Uint8List?> item(String type) async {
    final box = await _box(file, list.start, list.end, type);
    if (box == null) return null;
    final data = await _box(file, box.start, box.end, 'data');
    // The payload follows a type and a locale, four bytes each.
    if (data == null || data.end - data.start <= 8) return null;
    final length = data.end - data.start - 8;
    if (length > _maxPicture) return null;
    return file.bytes(data.start + 8, length);
  }

  Future<String?> text(String type) async {
    final bytes = await item(type);
    return bytes == null ? null : utf8.decode(bytes, allowMalformed: true);
  }

  return AudioTags(
    title: _clean(await text('\u00a9nam')),
    artist: _clean(await text('\u00a9ART')) ?? _clean(await text('aART')),
    album: _clean(await text('\u00a9alb')),
    year: _year(await text('\u00a9day')),
    picture: await item('covr'),
  );
}
