import 'dart:convert';

import 'music_models.dart';

/// One line of lyrics; [at] is null when the lyrics are not timed.
typedef LyricLine = ({Duration? at, String text});

class Lyrics {
  const Lyrics(this.lines, {required this.synced});

  final List<LyricLine> lines;

  /// Whether each line says when it is sung.
  final bool synced;

  /// The line being sung at [position], or -1 before the first.
  int lineAt(Duration position) {
    if (!synced) return -1;
    var current = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].at! > position) break;
      current = i;
    }
    return current;
  }
}

/// The LRCLIB request for one song.
Uri lyricsUrl(Track track) => Uri.https('lrclib.net', '/api/get', {
      'artist_name': track.artist,
      'track_name': track.title,
      if (track.album != null) 'album_name': track.album!,
      if (track.durationSeconds > 0) 'duration': '${track.durationSeconds}',
    });

/// A looser LRCLIB request, for when the exact one finds nothing.
Uri lyricsSearchUrl(Track track) => Uri.https('lrclib.net', '/api/search', {
      'artist_name': track.artist,
      'track_name': track.title,
    });

/// The first result of an LRCLIB search that has lyrics, timed ones first.
Lyrics? parseLyricsSearch(String body) {
  final Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    return null;
  }
  if (json is! List) return null;
  final found = [
    for (final entry in json.whereType<Map<dynamic, dynamic>>())
      parseLyrics(jsonEncode(entry)),
  ].whereType<Lyrics>().toList();
  if (found.isEmpty) return null;
  return found.where((lyrics) => lyrics.synced).firstOrNull ?? found.first;
}

final _stamp = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\]');

/// Timed lines from the LRC format: `[01:02.50] words`.
List<LyricLine> parseLrc(String lrc) {
  final lines = <LyricLine>[];
  for (final raw in const LineSplitter().convert(lrc)) {
    final stamps = _stamp.allMatches(raw).toList();
    if (stamps.isEmpty) continue;
    final text = raw.substring(stamps.last.end).trim();
    for (final stamp in stamps) {
      final seconds =
          int.parse(stamp.group(1)!) * 60 + double.parse(stamp.group(2)!);
      lines.add(
        (at: Duration(milliseconds: (seconds * 1000).round()), text: text),
      );
    }
  }
  return lines..sort((a, b) => a.at!.compareTo(b.at!));
}

/// The lyrics in an LRCLIB answer: timed when it has them, plain otherwise,
/// null for an instrumental or an answer with neither.
Lyrics? parseLyrics(String body) {
  final Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    return null;
  }
  if (json is! Map) return null;
  final synced = json['syncedLyrics'];
  if (synced is String) {
    final lines = parseLrc(synced);
    if (lines.isNotEmpty) return Lyrics(lines, synced: true);
  }
  final plain = json['plainLyrics'];
  if (plain is String && plain.trim().isNotEmpty) {
    return Lyrics(
      [
        for (final line in const LineSplitter().convert(plain.trim()))
          (at: null, text: line.trim()),
      ],
      synced: false,
    );
  }
  return null;
}
