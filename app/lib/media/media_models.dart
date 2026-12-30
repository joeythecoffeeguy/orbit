/// Plain data for the Media area. Everything here round-trips through JSON so
/// the library can live in the encrypted settings table.
library;

enum MediaKind { movie, tv }

/// A channel or group the user picked as a source.
class MediaChannel {
  const MediaChannel({
    required this.chatId,
    required this.title,
    required this.kind,
    this.username,
  });

  final int chatId;
  final String title;
  final MediaKind kind;

  /// Set for a public channel, so it can be found again without joining.
  final String? username;

  Map<String, Object?> toJson() => {
        'chat': chatId,
        'title': title,
        'kind': kind.name,
        if (username != null) 'username': username,
      };

  static MediaChannel fromJson(Map<String, dynamic> json) => MediaChannel(
        chatId: json['chat'] as int,
        title: json['title'] as String,
        kind: MediaKind.values.byName(json['kind'] as String),
        username: json['username'] as String?,
      );
}

/// One video posted in a source channel.
class MediaItem {
  const MediaItem({
    required this.chatId,
    required this.messageId,
    required this.fileName,
    required this.size,
    this.caption = '',
    this.durationSeconds = 0,
    this.date = 0,
    this.titleKey,
    this.season,
    this.episode,
  });

  final int chatId;
  final int messageId;
  final String fileName;
  final String caption;
  final int size;
  final int durationSeconds;
  final int date;

  /// [TitleInfo.key] once matched, null while unmatched.
  final String? titleKey;
  final int? season;
  final int? episode;

  /// Stable id, also used for the saved playback position.
  String get id => 'media:$chatId:$messageId';

  MediaItem withDuration(int seconds) => MediaItem(
        chatId: chatId,
        messageId: messageId,
        fileName: fileName,
        caption: caption,
        size: size,
        durationSeconds: seconds,
        date: date,
        titleKey: titleKey,
        season: season,
        episode: episode,
      );

  MediaItem matched(String? key, {int? season, int? episode}) => MediaItem(
        chatId: chatId,
        messageId: messageId,
        fileName: fileName,
        caption: caption,
        size: size,
        durationSeconds: durationSeconds,
        date: date,
        titleKey: key,
        season: season,
        episode: episode,
      );

  Map<String, Object?> toJson() => {
        'chat': chatId,
        'msg': messageId,
        'name': fileName,
        'caption': caption,
        'size': size,
        'duration': durationSeconds,
        'date': date,
        if (titleKey != null) 'title': titleKey,
        if (season != null) 's': season,
        if (episode != null) 'e': episode,
      };

  static MediaItem fromJson(Map<String, dynamic> json) => MediaItem(
        chatId: json['chat'] as int,
        messageId: json['msg'] as int,
        fileName: json['name'] as String,
        caption: json['caption'] as String? ?? '',
        size: json['size'] as int? ?? 0,
        durationSeconds: json['duration'] as int? ?? 0,
        date: json['date'] as int? ?? 0,
        titleKey: json['title'] as String?,
        season: json['s'] as int?,
        episode: json['e'] as int?,
      );
}

/// A movie or show as TMDB describes it.
class TitleInfo {
  const TitleInfo({
    required this.tmdbId,
    required this.kind,
    required this.name,
    this.year,
    this.posterPath,
    this.backdropPath,
    this.overview = '',
    this.rating = 0,
  });

  final int tmdbId;
  final MediaKind kind;
  final String name;
  final int? year;
  final String? posterPath;
  final String? backdropPath;
  final String overview;
  final double rating;

  String get key => '${kind.name}:$tmdbId';

  Map<String, Object?> toJson() => {
        'id': tmdbId,
        'kind': kind.name,
        'name': name,
        'year': year,
        'poster': posterPath,
        'backdrop': backdropPath,
        'overview': overview,
        'rating': rating,
      };

  static TitleInfo fromJson(Map<String, dynamic> json) => TitleInfo(
        tmdbId: json['id'] as int,
        kind: MediaKind.values.byName(json['kind'] as String),
        name: json['name'] as String,
        year: json['year'] as int?,
        posterPath: json['poster'] as String?,
        backdropPath: json['backdrop'] as String?,
        overview: json['overview'] as String? ?? '',
        rating: (json['rating'] as num?)?.toDouble() ?? 0,
      );
}

/// One episode listed by TMDB for a season.
class EpisodeInfo {
  const EpisodeInfo({
    required this.number,
    required this.name,
    this.stillPath,
    this.runtimeMinutes,
  });

  final int number;
  final String name;

  /// A frame from the episode, on TMDB.
  final String? stillPath;
  final int? runtimeMinutes;
}
