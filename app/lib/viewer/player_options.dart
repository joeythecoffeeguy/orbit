import 'dart:convert';

import '../db/database.dart';

/// How the video player behaves, kept between videos.
class PlayerOptions {
  const PlayerOptions({
    this.autoNext = true,
    this.countdown = 5,
    this.skipIntro = false,
    this.skipRecap = false,
    this.buffer = 1,
    this.audioLanguage = 'en',
    this.subtitleLanguage = '',
    this.autoSubtitles = true,
    this.autoPip = true,
  });

  static const settingKey = 'viewer.playerOptions';

  /// Languages offered for the first audio and subtitle track.
  static const languages = [
    'en', 'es', 'hi', 'fr', 'de', 'it', 'pt', 'ru', 'ja', 'ko', 'zh', 'ar', //
    'tr', 'pl', 'nl',
  ];

  /// Plays the next episode by itself when one ends.
  final bool autoNext;

  /// Seconds before the next episode starts.
  final int countdown;

  /// Jumps over a timed intro, or recap, without asking.
  final bool skipIntro;
  final bool skipRecap;

  /// How far ahead to load: 0 little, 1 normal, 2 a lot.
  final int buffer;

  /// The audio language to start on; empty leaves it to the file.
  final String audioLanguage;

  /// The subtitle language to turn on by itself; empty for none.
  final String subtitleLanguage;

  /// Looks for subtitles outside the file when it has none that fit.
  final bool autoSubtitles;

  /// Keeps a playing video in a small window when the app is left.
  final bool autoPip;

  PlayerOptions copyWith({
    bool? autoNext,
    int? countdown,
    bool? skipIntro,
    bool? skipRecap,
    int? buffer,
    String? audioLanguage,
    String? subtitleLanguage,
    bool? autoSubtitles,
    bool? autoPip,
  }) =>
      PlayerOptions(
        autoNext: autoNext ?? this.autoNext,
        countdown: (countdown ?? this.countdown).clamp(3, 30),
        skipIntro: skipIntro ?? this.skipIntro,
        skipRecap: skipRecap ?? this.skipRecap,
        buffer: (buffer ?? this.buffer).clamp(0, 2),
        audioLanguage: audioLanguage ?? this.audioLanguage,
        subtitleLanguage: subtitleLanguage ?? this.subtitleLanguage,
        autoSubtitles: autoSubtitles ?? this.autoSubtitles,
        autoPip: autoPip ?? this.autoPip,
      );

  String encode() => jsonEncode({
        'autoNext': autoNext,
        'countdown': countdown,
        'skipIntro': skipIntro,
        'skipRecap': skipRecap,
        'buffer': buffer,
        'audio': audioLanguage,
        'subtitles': subtitleLanguage,
        'autoSubtitles': autoSubtitles,
        'autoPip': autoPip,
      });

  static PlayerOptions parse(String? saved) {
    if (saved == null || saved.isEmpty) return const PlayerOptions();
    try {
      final json = jsonDecode(saved);
      if (json is! Map) return const PlayerOptions();
      String language(Object? value, String otherwise) =>
          value is String && (value.isEmpty || languages.contains(value))
              ? value
              : otherwise;
      return const PlayerOptions().copyWith(
        autoNext: json['autoNext'] != false,
        countdown: json['countdown'] is int ? json['countdown'] as int : null,
        skipIntro: json['skipIntro'] == true,
        skipRecap: json['skipRecap'] == true,
        buffer: json['buffer'] is int ? json['buffer'] as int : null,
        audioLanguage: language(json['audio'], 'en'),
        subtitleLanguage: language(json['subtitles'], ''),
        autoSubtitles: json['autoSubtitles'] != false,
        autoPip: json['autoPip'] != false,
      );
    } on FormatException {
      return const PlayerOptions();
    }
  }

  /// The choices last loaded or saved. A player starting up reads these, so
  /// it never waits on the database.
  static PlayerOptions current = const PlayerOptions();

  /// Reads the saved choices into [current]; [database] may throw.
  static Future<PlayerOptions> load(OrbitDatabase Function() database) async {
    try {
      current = parse(await database().getSetting(settingKey));
    } on Object {
      // The defaults are fine without a database.
    }
    return current;
  }

  Future<void> save(OrbitDatabase db) {
    current = this;
    return db.setSetting(settingKey, encode());
  }
}
