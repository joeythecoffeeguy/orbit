import 'dart:convert';

/// A song named by a playlist somewhere else. [guesses] are the ways its
/// title and artist may be read, most likely first.
typedef ImportedSong = ({
  String label,
  List<({String title, String artist})> guesses,
});

typedef ImportedPlaylist = ({String name, List<ImportedSong> songs});

enum PlaylistSite { spotify, youtube }

typedef PlaylistLink = ({PlaylistSite site, Uri url});

/// The page to read for a Spotify or YouTube playlist link, or null when the
/// link is neither.
PlaylistLink? parsePlaylistLink(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null || !uri.hasScheme) return null;
  final host = uri.host.toLowerCase();
  final id = RegExp(r'^[A-Za-z0-9_-]+$');
  if (host == 'open.spotify.com') {
    final parts = uri.pathSegments;
    // Links may carry a language first: /intl-de/playlist/….
    final at = parts.indexWhere((p) => p == 'playlist' || p == 'album');
    if (at < 0 || at + 1 >= parts.length || !id.hasMatch(parts[at + 1])) {
      return null;
    }
    return (
      site: PlaylistSite.spotify,
      url:
          Uri.https('open.spotify.com', '/embed/${parts[at]}/${parts[at + 1]}'),
    );
  }
  if (host == 'youtube.com' || host.endsWith('.youtube.com')) {
    final list = uri.queryParameters['list'];
    if (list == null || !id.hasMatch(list)) return null;
    return (
      site: PlaylistSite.youtube,
      url:
          Uri.https('www.youtube.com', '/playlist', {'list': list, 'hl': 'en'}),
    );
  }
  return null;
}

ImportedPlaylist? parseImportedPlaylist(PlaylistSite site, String page) {
  try {
    return switch (site) {
      PlaylistSite.spotify => _spotify(page),
      PlaylistSite.youtube => _youtube(page),
    };
  } on FormatException {
    return null;
  } on TypeError {
    // The page is not laid out as expected.
    return null;
  }
}

ImportedPlaylist? _spotify(String page) {
  final match = RegExp(
    r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>',
    dotAll: true,
  ).firstMatch(page);
  if (match == null) return null;
  final json = jsonDecode(match.group(1)!) as Map<String, dynamic>;
  final entity =
      json['props']?['pageProps']?['state']?['data']?['entity'] as Map?;
  final list = entity?['trackList'];
  if (entity == null || list is! List) return null;
  return (
    name: (entity['name'] ?? entity['title'] ?? '') as String,
    songs: [
      for (final item in list.whereType<Map<dynamic, dynamic>>())
        if (item['title'] is String)
          (
            label: [item['subtitle'], item['title']]
                .whereType<String>()
                .join(' - '),
            guesses: [
              (
                title: item['title'] as String,
                // Artists are joined with commas; the first is the main one.
                artist: (item['subtitle'] as String? ?? '')
                    .replaceAll('\u00a0', ' ')
                    .split(',')
                    .first
                    .trim(),
              ),
            ],
          ),
    ],
  );
}

String _channelArtist(String channel) => channel
    .replaceAll(RegExp(r'\s*-\s*Topic$'), '')
    .replaceAll(RegExp(r'VEVO$'), '')
    .trim();

ImportedSong _video(String title, String channel) {
  final artist = _channelArtist(channel);
  final dash = title.indexOf(' - ');
  return (
    label: title,
    guesses: [
      if (dash > 0) ...[
        // Music videos are mostly "Artist - Song", sometimes the reverse.
        (title: title.substring(dash + 3), artist: title.substring(0, dash)),
        (title: title.substring(0, dash), artist: title.substring(dash + 3)),
      ],
      (title: title, artist: artist),
    ],
  );
}

ImportedPlaylist? _youtube(String page) {
  const marker = 'var ytInitialData = ';
  final start = page.indexOf(marker);
  if (start < 0) return null;
  final end = page.indexOf(';</script>', start);
  if (end < 0) return null;
  final json = jsonDecode(page.substring(start + marker.length, end));
  final songs = <ImportedSong>[];
  void walk(Object? node) {
    if (node is List) {
      node.forEach(walk);
    } else if (node is Map) {
      final old = node['playlistVideoRenderer'];
      final lockup = node['lockupViewModel'];
      if (old is Map) {
        final title = old['title']?['runs']?[0]?['text'];
        final channel = old['shortBylineText']?['runs']?[0]?['text'];
        if (title is String) songs.add(_video(title, channel as String? ?? ''));
      } else if (lockup is Map) {
        final metadata = lockup['metadata']?['lockupMetadataViewModel'];
        final title = metadata?['title']?['content'];
        final channel = metadata?['metadata']?['contentMetadataViewModel']
            ?['metadataRows']?[0]?['metadataParts']?[0]?['text']?['content'];
        if (title is String) songs.add(_video(title, channel as String? ?? ''));
      } else {
        node.values.forEach(walk);
      }
    }
  }

  walk(json);
  final name = (json as Map)['metadata']?['playlistMetadataRenderer']?['title'];
  return (name: name as String? ?? '', songs: songs);
}

final _bracketed = RegExp(r'\([^)]*\)|\[[^\]]*\]');
final _featuring = RegExp(r'\b(feat|ft|featuring)\b\.?.*$');
final _notWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// A title or artist reduced to what two spellings of it share: no case, no
/// brackets, no featured artists, no punctuation.
String matchKey(String text) => text
    .toLowerCase()
    .replaceAll(_bracketed, ' ')
    .replaceAll(_featuring, ' ')
    .replaceAll(_notWord, ' ')
    .trim();
