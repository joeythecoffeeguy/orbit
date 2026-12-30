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
    this.seekSpaced = false,
    this.seekInset = 1,
    this.idleProgress = true,
    this.hudStyle = 0,
    this.speedPill = false,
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

  /// Leaves a gap at both ends of the seek bar under a docked video.
  final bool seekSpaced;

  /// How far the fullscreen seek bar stops from the edges: 0 none, 1 some,
  /// 2 a lot.
  final int seekInset;

  /// Keeps a thin line of progress on the picture while the buttons hide.
  final bool idleProgress;

  /// How volume and brightness show: 0 a ring, 1 a bar, 2 only the number.
  final int hudStyle;

  /// Shows the speed beside the quality on the picture.
  final bool speedPill;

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
    bool? seekSpaced,
    int? seekInset,
    bool? idleProgress,
    int? hudStyle,
    bool? speedPill,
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
        seekSpaced: seekSpaced ?? this.seekSpaced,
        seekInset: (seekInset ?? this.seekInset).clamp(0, 2),
        idleProgress: idleProgress ?? this.idleProgress,
        hudStyle: (hudStyle ?? this.hudStyle).clamp(0, 2),
        speedPill: speedPill ?? this.speedPill,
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
        'seekSpaced': seekSpaced,
        'seekInset': seekInset,
        'idleProgress': idleProgress,
        'hudStyle': hudStyle,
        'speedPill': speedPill,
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
        seekSpaced: json['seekSpaced'] == true,
        seekInset: json['seekInset'] is int ? json['seekInset'] as int : null,
        idleProgress: json['idleProgress'] != false,
        hudStyle: json['hudStyle'] is int ? json['hudStyle'] as int : null,
        speedPill: json['speedPill'] == true,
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
