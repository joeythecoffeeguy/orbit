import 'dart:convert';

/// The album a song belongs to, as MusicBrainz knows it.
typedef AlbumMatch = ({String album, String albumId, int? year});

String _quoted(String text) => text.replaceAll(RegExp(r'["\\]'), ' ').trim();

/// The MusicBrainz search for one song.
Uri albumLookupUrl(String artist, String title) => Uri.https(
      'musicbrainz.org',
      '/ws/2/recording',
      {
        'query':
            'recording:"${_quoted(title)}" AND artist:"${_quoted(artist)}"',
        'fmt': 'json',
        'limit': '5',
      },
    );

/// Where the cover of an album is, in a size fit for lists and the player.
String coverUrl(String albumId) =>
    'https://coverartarchive.org/release-group/$albumId/front-500';

/// Picks the album out of a MusicBrainz answer: a studio album before an EP,
/// a compilation or a single, and the earliest of those. Null when the song
/// is not known closely enough.
AlbumMatch? parseAlbumMatch(String body) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    return null;
  }
  if (decoded is! Map) return null;
  ({int rank, String date, AlbumMatch match})? best;
  for (final recording in decoded['recordings'] as List? ?? const []) {
    if (recording is! Map) continue;
    final score = recording['score'];
    if ((score is num ? score : num.tryParse('$score') ?? 0) < 90) continue;
    for (final release in recording['releases'] as List? ?? const []) {
      if (release is! Map) continue;
      final group = release['release-group'];
      if (group is! Map || group['id'] is! String) continue;
      final status = release['status'];
      if (status != null && status != 'Official') continue;
      final secondary = group['secondary-types'] as List? ?? const [];
      final rank = switch (group['primary-type']) {
        'Album' => secondary.isEmpty ? 0 : 2,
        'EP' => 1,
        'Single' => 3,
        _ => 4,
      };
      // Undated releases sort last.
      final date =
          release['date'] is String && (release['date'] as String).isNotEmpty
              ? release['date'] as String
              : '9999';
      final current = best;
      if (current != null &&
          (rank > current.rank ||
              (rank == current.rank && date.compareTo(current.date) >= 0))) {
        continue;
      }
      best = (
        rank: rank,
        date: date,
        match: (
          album: '${group['title'] ?? release['title'] ?? ''}',
          albumId: group['id'] as String,
          year: date.length >= 4 ? int.tryParse(date.substring(0, 4)) : null,
        ),
      );
    }
  }
  final match = best?.match;
  if (match == null || match.album.isEmpty) return null;
  return match.year == 9999
      ? (album: match.album, albumId: match.albumId, year: null)
      : match;
}
