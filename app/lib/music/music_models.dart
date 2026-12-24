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
    this.lookedUp = false,
  });

  final int chatId;
  final int messageId;
  final String fileName;
  final String title;

  /// Empty when neither the tag nor the file name says.
  final String artist;
  final int size;
  final int durationSeconds;
  final int date;

  /// Album name, the id its cover is found by, and the year, once looked up.
  final String? album;
  final String? albumId;
  final int? year;

  /// Whether the album was asked for, found or not.
  final bool lookedUp;

  String get id => 'music:$chatId:$messageId';

  Track withAlbum({String? album, String? albumId, int? year}) => Track(
        chatId: chatId,
        messageId: messageId,
        fileName: fileName,
        title: title,
        size: size,
        artist: artist,
        durationSeconds: durationSeconds,
        date: date,
        album: album,
        albumId: albumId,
        year: year,
        lookedUp: true,
      );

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
        if (lookedUp) 'looked': true,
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
        lookedUp: json['looked'] as bool? ?? false,
      );
}

/// Songs that share an album.
typedef Album = ({
  String id,
  String name,
  String artist,
  int? year,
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
