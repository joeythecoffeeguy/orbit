/// Plain data for Music. Everything here round-trips through JSON so the
/// library can live in the encrypted settings table.
library;

/// A channel or group the user picked as a source of songs.
class MusicChannel {
  const MusicChannel(
      {required this.chatId, required this.title, this.username});

  final int chatId;
  final String title;

  /// Set for a public channel, so it can be found again without joining.
  final String? username;

  Map<String, Object?> toJson() => {
        'chat': chatId,
        'title': title,
        if (username != null) 'username': username,
      };

  static MusicChannel fromJson(Map<String, dynamic> json) => MusicChannel(
        chatId: json['chat'] as int,
        title: json['title'] as String,
        username: json['username'] as String?,
      );
}

/// Where a cover comes from: a picture saved on the phone, or an album id
/// the Cover Art Archive knows.
class Cover {
  const Cover({this.file, this.albumId, this.url});

  final String? file;
  final String? albumId;

  /// A picture on the web, for a song from YouTube Music.
  final String? url;

  bool get isEmpty => file == null && albumId == null && url == null;

  @override
  bool operator ==(Object other) =>
      other is Cover &&
      other.file == file &&
      other.albumId == albumId &&
      other.url == url;

  @override
  int get hashCode => Object.hash(file, albumId, url);
}

/// One song posted in a source channel.
class Track {
  const Track({
    required this.chatId,
    required this.messageId,
    required this.fileName,
    required this.title,
    required this.size,
    this.artist = '',
    this.durationSeconds = 0,
    this.date = 0,
    this.album,
    this.albumId,
    this.year,
    this.art,
    this.tagged = false,
    this.lookedUp = false,
    this.videoId,
  });

  final int chatId;
  final int messageId;
  final String fileName;
  final String title;

  /// Empty when the file, Telegram and the file name all do not say.
  final String artist;
  final int size;
  final int durationSeconds;
  final int date;

  final String? album;

  /// The MusicBrainz id the album's cover is found by, when looked up there.
  final String? albumId;
  final int? year;

  /// Where the cover picture taken from the file is saved, if it had one.
  final String? art;

  /// Whether the file's own tags were read.
  final bool tagged;

  /// Whether MusicBrainz was asked for the album, found or not.
  final bool lookedUp;

  /// Set for a song streamed from YouTube Music rather than Telegram.
  final String? videoId;

  bool get isRemote => videoId != null;

  String get id => videoId == null ? 'music:$chatId:$messageId' : 'yt:$videoId';

  Cover get cover => videoId == null
      ? Cover(file: art, albumId: albumId)
      : Cover(url: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg');

  Track _copy({
    String? title,
    String? artist,
    String? album,
    String? albumId,
    int? year,
    String? art,
    bool? tagged,
    bool? lookedUp,
  }) =>
      Track(
        chatId: chatId,
        messageId: messageId,
        fileName: fileName,
        title: title ?? this.title,
        size: size,
        artist: artist ?? this.artist,
        durationSeconds: durationSeconds,
        date: date,
        album: album ?? this.album,
        albumId: albumId ?? this.albumId,
        year: year ?? this.year,
        art: art ?? this.art,
        tagged: tagged ?? this.tagged,
        lookedUp: lookedUp ?? this.lookedUp,
        videoId: videoId,
      );

  /// With what the file's own tags say; they win over earlier guesses.
  Track withTags({
    String? title,
    String? artist,
    String? album,
    int? year,
    String? art,
  }) =>
      _copy(
        title: title,
        artist: artist,
        album: album,
        year: year,
        art: art,
        tagged: true,
      );

  /// With the album MusicBrainz found, or none.
  Track withAlbum({String? album, String? albumId, int? year}) =>
      _copy(album: album, albumId: albumId, year: year, lookedUp: true);

  Map<String, Object?> toJson() => {
        'chat': chatId,
        'msg': messageId,
        'name': fileName,
        'title': title,
        'artist': artist,
        'size': size,
        'duration': durationSeconds,
        'date': date,
        if (album != null) 'album': album,
        if (albumId != null) 'albumId': albumId,
        if (year != null) 'year': year,
        if (art != null) 'art': art,
        if (tagged) 'tagged': true,
        if (lookedUp) 'looked': true,
        if (videoId != null) 'yt': videoId,
      };

  static Track fromJson(Map<String, dynamic> json) => Track(
        chatId: json['chat'] as int,
        messageId: json['msg'] as int,
        fileName: json['name'] as String,
        title: json['title'] as String,
        artist: json['artist'] as String? ?? '',
        size: json['size'] as int? ?? 0,
        durationSeconds: json['duration'] as int? ?? 0,
        date: json['date'] as int? ?? 0,
        album: json['album'] as String?,
        albumId: json['albumId'] as String?,
        year: json['year'] as int?,
        art: json['art'] as String?,
        tagged: json['tagged'] as bool? ?? false,
        lookedUp: json['looked'] as bool? ?? false,
        videoId: json['yt'] as String?,
      );
}

/// A list of songs the person put together.
class Playlist {
  Playlist({
    required this.id,
    required this.name,
    List<String>? trackIds,
    this.source,
    this.total,
  }) : trackIds = trackIds ?? [];

  final String id;
  String name;

  /// [Track.id] of each song, in order.
  List<String> trackIds;

  /// Where a synced playlist comes from, such as `ytm:PL…`; null for one
  /// made here.
  final String? source;

  /// How many songs the playlist has where it comes from, of which
  /// [trackIds] are the ones the library holds.
  int? total;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'tracks': trackIds,
        if (source != null) 'source': source,
        if (total != null) 'total': total,
      };

  static Playlist fromJson(Map<String, dynamic> json) => Playlist(
        id: json['id'] as String,
        name: json['name'] as String,
        trackIds: (json['tracks'] as List).cast<String>().toList(),
        source: json['source'] as String?,
        total: json['total'] as int?,
      );
}

/// Songs that share an album.
typedef Album = ({
  String id,
  String name,
  String artist,
  int? year,
  Cover cover,
  List<Track> tracks,
});

/// Songs that share an artist. An empty name is the unknown artist.
typedef Artist = ({String name, List<Track> tracks});

final _extension = RegExp(r'\.[a-zA-Z0-9]{2,5}$');
final _brackets = RegExp(r'[\[(][^\])]*[\])]');
final _trackNumber = RegExp(r'^\d{1,3}\s*[-.)]\s*');
final _handle = RegExp(r'@\w+');
final _spaces = RegExp(r'\s+');

/// Artist and title as a file name spells them: `Artist - Title.mp3`, with
/// track numbers, bracketed notes and channel handles dropped.
({String artist, String title}) parseTrackName(String fileName) {
  var name = fileName
      .replaceFirst(_extension, '')
      .replaceAll('_', ' ')
      .replaceAll(_brackets, ' ')
      .replaceAll(_handle, ' ')
      .replaceAll(_spaces, ' ')
      .trim()
      .replaceFirst(_trackNumber, '');
  final parts = [
    for (final part in name.split(' - '))
      if (part.trim().isNotEmpty) part.trim(),
  ];
  if (parts.length >= 2) {
    return (artist: parts.first, title: parts.sublist(1).join(' - '));
  }
  name = parts.isEmpty ? fileName.replaceFirst(_extension, '') : parts.first;
  return (artist: '', title: name);
}
