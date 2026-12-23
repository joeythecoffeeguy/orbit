/// Turns a release-style filename into something TMDB can search.
library;

class ParsedTitle {
  const ParsedTitle({
    required this.title,
    this.year,
    this.season,
    this.episode,
    this.quality,
  });

  final String title;
  final int? year;
  final int? season;
  final int? episode;

  /// `4K`, `1080p`, `720p` or `480p` when the name says so.
  final String? quality;

  bool get isEpisode => season != null && episode != null;
}

final _extension =
    RegExp(r'\.(mkv|mp4|m4v|avi|mov|webm|ts)$', caseSensitive: false);
final _brackets = RegExp(r'\[[^\]]*\]|\{[^}]*\}');
final _handle = RegExp(r'@\w+|www\.\S+', caseSensitive: false);
final _episode = RegExp(
  r'\bs(\d{1,2})[ ._-]*e(\d{1,3})\b|\b(\d{1,2})x(\d{2,3})\b',
  caseSensitive: false,
);
final _year = RegExp(r'\b(19|20)\d{2}\b');
final _junk = RegExp(
  r'\b(2160p|1080p|720p|480p|4k|uhd|blu-?ray|brrip|bdrip|web-?dl|web-?rip|'
  r'hdtv|hdrip|dvdrip|x26[45]|h ?26[45]|hevc|remux)\b',
  caseSensitive: false,
);

String? qualityOf(String name) {
  final text = name.toLowerCase().replaceAll('_', ' ');
  if (RegExp(r'\b(2160p|4k)\b').hasMatch(text)) return '4K';
  for (final quality in const ['1080p', '720p', '480p']) {
    if (RegExp('\\b$quality\\b').hasMatch(text)) return quality;
  }
  return null;
}

ParsedTitle parseTitle(String fileName) {
  var text = fileName
      .replaceFirst(_extension, '')
      .replaceAll(_brackets, ' ')
      .replaceAll(_handle, ' ')
      .replaceAll(RegExp(r'[._]+'), ' ');
  final quality = qualityOf(text);
  int? season;
  int? episode;
  var end = text.length;
  final ep = _episode.firstMatch(text);
  if (ep != null) {
    season = int.parse(ep.group(1) ?? ep.group(3)!);
    episode = int.parse(ep.group(2) ?? ep.group(4)!);
    end = ep.start;
  }
  final junk = _junk.firstMatch(text);
  if (junk != null && junk.start < end) end = junk.start;
  text = text.substring(0, end);
  // The last year wins, and a year that opens the name is part of the title
  // ("1917", "2001 A Space Odyssey").
  int? year;
  final years = _year.allMatches(text).where((m) => m.start > 0).toList();
  if (years.isNotEmpty) {
    year = int.parse(years.last.group(0)!);
    text = text.substring(0, years.last.start);
  }
  text = text
      .replaceAll(RegExp(r'[()]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s\-–:]+|[\s\-–:]+$'), '');
  return ParsedTitle(
    title: text,
    year: year,
    season: season,
    episode: episode,
    quality: quality,
  );
}

/// Parses the filename, falling back to the caption's first line when the
/// filename carries no title (`video.mp4`, `VID_2024`).
ParsedTitle parseMedia(String fileName, String caption) {
  final fromName = parseTitle(fileName);
  // Placeholder names and hashes say nothing about what the file is.
  final generic = RegExp(
    r'^((video|vid|movie|file)?[ \d\-]*|[0-9a-f]{24,})$',
    caseSensitive: false,
  ).hasMatch(fromName.title);
  final firstLine = caption.trim().split('\n').first;
  if (!generic) return fromName;
  if (firstLine.isNotEmpty) return parseTitle(firstLine);
  // A year makes a bare number a title ("1917 (2019)"). Otherwise there is
  // nothing to search for.
  return fromName.year != null ? fromName : const ParsedTitle(title: '');
}
