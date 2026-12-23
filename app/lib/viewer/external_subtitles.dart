/// Subtitles that come from outside the video file.
library;

typedef ExternalSubtitle = ({String language, String release, Uri url});

/// Lists and loads subtitles for the video being played.
abstract class ExternalSubtitleProvider {
  Future<List<ExternalSubtitle>> list();

  /// The subtitle file as text.
  Future<String> load(ExternalSubtitle subtitle);
}

typedef SubtitleCue = ({Duration start, Duration end, String text});

final _timing = RegExp(
  r'(\d+):(\d{2}):(\d{2})[,.](\d{1,3})\s*-->\s*(\d+):(\d{2}):(\d{2})[,.](\d{1,3})',
);
final _markup = RegExp(r'<[^>]*>|\{\\[^}]*\}');

/// Reads SubRip or WebVTT text. Blocks without a timing line are skipped.
List<SubtitleCue> parseSubtitles(String text) {
  Duration time(RegExpMatch m, int at) => Duration(
        hours: int.parse(m.group(at)!),
        minutes: int.parse(m.group(at + 1)!),
        seconds: int.parse(m.group(at + 2)!),
        milliseconds: int.parse(m.group(at + 3)!.padRight(3, '0')),
      );
  final cues = <SubtitleCue>[];
  final blocks = text
      .replaceAll('\uFEFF', '')
      .replaceAll('\r', '')
      .split(RegExp(r'\n\s*\n'));
  for (final block in blocks) {
    final lines = block.split('\n');
    final at = lines.indexWhere(_timing.hasMatch);
    if (at < 0) continue;
    final match = _timing.firstMatch(lines[at])!;
    final body = lines
        .skip(at + 1)
        .map((line) => line.replaceAll(_markup, '').trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
    if (body.isEmpty) continue;
    cues.add((start: time(match, 1), end: time(match, 5), text: body));
  }
  return cues..sort((a, b) => a.start.compareTo(b.start));
}

/// The lines on screen at [position], in file order.
List<String> cuesAt(List<SubtitleCue> cues, Duration position) => [
      for (final cue in cues)
        if (cue.start <= position && position < cue.end) cue.text,
    ];
