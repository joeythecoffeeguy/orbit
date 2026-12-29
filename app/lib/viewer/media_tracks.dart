import 'dart:ui' show Color;

/// Release sites put their address in track titles, which names nothing.
final _advert = RegExp(
  r'(https?://|www\.|t\.me/|@\w{3,}|\b[\w-]+\.(com|net|org|me|in|to|cc|tv|xyz)\b)',
  caseSensitive: false,
);

String? _cleanTitle(String? title) {
  final trimmed = title?.trim() ?? '';
  return trimmed.isEmpty || _advert.hasMatch(trimmed) ? null : trimmed;
}

/// Two and three letter codes as containers and the player report them.
const _languages = {
  'English': ['en', 'eng'],
  'Hindi': ['hi', 'hin'],
  'Tamil': ['ta', 'tam'],
  'Telugu': ['te', 'tel'],
  'Malayalam': ['ml', 'mal'],
  'Kannada': ['kn', 'kan'],
  'Bengali': ['bn', 'ben'],
  'Marathi': ['mr', 'mar'],
  'Punjabi': ['pa', 'pan'],
  'Urdu': ['ur', 'urd'],
  'Hebrew': ['he', 'iw', 'heb'],
  'Yiddish': ['yi', 'yid'],
  'Arabic': ['ar', 'ara'],
  'Persian': ['fa', 'fas', 'per'],
  'Spanish': ['es', 'spa'],
  'French': ['fr', 'fra', 'fre'],
  'German': ['de', 'deu', 'ger'],
  'Italian': ['it', 'ita'],
  'Portuguese': ['pt', 'por'],
  'Russian': ['ru', 'rus'],
  'Ukrainian': ['uk', 'ukr'],
  'Polish': ['pl', 'pol'],
  'Dutch': ['nl', 'nld', 'dut'],
  'Swedish': ['sv', 'swe'],
  'Norwegian': ['no', 'nb', 'nor', 'nob'],
  'Danish': ['da', 'dan'],
  'Finnish': ['fi', 'fin'],
  'Greek': ['el', 'ell', 'gre'],
  'Czech': ['cs', 'ces', 'cze'],
  'Romanian': ['ro', 'ron', 'rum'],
  'Hungarian': ['hu', 'hun'],
  'Turkish': ['tr', 'tur'],
  'Thai': ['th', 'tha'],
  'Vietnamese': ['vi', 'vie'],
  'Indonesian': ['id', 'in', 'ind'],
  'Malay': ['ms', 'msa', 'may'],
  'Filipino': ['fil', 'tl', 'tgl'],
  'Chinese': ['zh', 'zho', 'chi', 'cmn', 'yue'],
  'Japanese': ['ja', 'jpn'],
  'Korean': ['ko', 'kor'],
};

/// The language of a tag such as `ta`, `tam` or `en-US`, or null when the
/// tag is missing, undetermined or unknown.
String? languageName(String? tag) {
  final code = tag?.trim().toLowerCase().split(RegExp('[-_]')).first;
  for (final entry in _languages.entries) {
    if (entry.value.contains(code)) return entry.key;
  }
  return null;
}

/// Metadata for one embedded audio or subtitle track.
class MediaTrack {
  const MediaTrack({
    required this.index,
    required this.groupIndex,
    required this.trackIndex,
    required this.selected,
    this.language,
    this.label,
    this.codec,
  });

  /// Position in the flattened track list of its type.
  final int index;

  /// Index into the native player track groups.
  final int groupIndex;

  /// Index inside the native track group.
  final int trackIndex;

  final String? language;
  final String? label;
  final String? codec;
  final bool selected;

  /// The language first, then whatever the uploader's title adds to it.
  String get displayName {
    final spoken = languageName(language);
    final title = _cleanTitle(label);
    if (spoken != null) {
      if (title == null || title.toLowerCase() == spoken.toLowerCase()) {
        return spoken;
      }
      return title.toLowerCase().contains(spoken.toLowerCase())
          ? title
          : '$spoken · $title';
    }
    if (title != null) return title;
    final trimmedCodec = codec?.trim();
    if (language == null && trimmedCodec != null && trimmedCodec.isNotEmpty) {
      return trimmedCodec;
    }
    return 'Track ${index + 1}';
  }

  factory MediaTrack.fromMap(Map<Object?, Object?> map) {
    return MediaTrack(
      index: _readInt(map['index']) ?? 0,
      groupIndex: _readInt(map['groupIndex']) ?? 0,
      trackIndex: _readInt(map['trackIndex']) ?? 0,
      language: _readString(map['language']),
      label: _readString(map['label']),
      codec: _readString(map['codec']),
      selected: map['selected'] == true,
    );
  }
}

/// Identifies a selected native track group entry.
class MediaTrackSelection {
  const MediaTrackSelection({
    required this.groupIndex,
    required this.trackIndex,
  });

  final int groupIndex;
  final int trackIndex;

  static MediaTrackSelection? tryParse(Object? value) {
    if (value is! Map) return null;
    final group = _readInt(value['groupIndex']);
    final track = _readInt(value['trackIndex']);
    if (group == null || track == null) return null;
    return MediaTrackSelection(groupIndex: group, trackIndex: track);
  }

  @override
  bool operator ==(Object other) {
    return other is MediaTrackSelection &&
        other.groupIndex == groupIndex &&
        other.trackIndex == trackIndex;
  }

  @override
  int get hashCode => Object.hash(groupIndex, trackIndex);

  @override
  String toString() => 'MediaTrackSelection($groupIndex, $trackIndex)';
}

/// Embedded audio and subtitle tracks with the active selection.
class MediaTracks {
  const MediaTracks({
    this.audioTracks = const [],
    this.subtitleTracks = const [],
    this.selectedAudio,
    this.selectedText,
  });

  static const MediaTracks empty = MediaTracks();

  final List<MediaTrack> audioTracks;
  final List<MediaTrack> subtitleTracks;
  final MediaTrackSelection? selectedAudio;
  final MediaTrackSelection? selectedText;

  bool get hasSubtitles => subtitleTracks.isNotEmpty;
  bool get subtitlesEnabled => selectedText != null;

  factory MediaTracks.fromMap(Map<Object?, Object?> map) {
    final audio = _parseTrackList(map['audioTracks']);
    final subtitles = _parseTrackList(map['subtitleTracks']);
    final audioSelection = MediaTrackSelection.tryParse(map['selectedAudio']) ??
        _selectedIn(audio);
    final textSelection = MediaTrackSelection.tryParse(map['selectedText']) ??
        _selectedIn(subtitles);
    return MediaTracks(
      audioTracks: List.unmodifiable(audio),
      subtitleTracks: List.unmodifiable(subtitles),
      selectedAudio: audioSelection,
      selectedText: textSelection,
    );
  }
}

List<MediaTrack> _parseTrackList(Object? value) {
  if (value is! List) return const [];
  final tracks = <MediaTrack>[];
  for (final entry in value) {
    if (entry is Map) {
      tracks.add(MediaTrack.fromMap(Map<Object?, Object?>.from(entry)));
    }
  }
  return tracks;
}

MediaTrackSelection? _selectedIn(List<MediaTrack> tracks) {
  for (final track in tracks) {
    if (track.selected) {
      return MediaTrackSelection(
        groupIndex: track.groupIndex,
        trackIndex: track.trackIndex,
      );
    }
  }
  return null;
}

int? _readInt(Object? value) {
  if (value is int) return value;
  if (value is num && value.isFinite) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String? _readString(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

/// When and how subtitles are drawn.
class SubtitleLook {
  const SubtitleLook({
    this.delayMs = 0,
    this.sizePercent = 100,
    this.raisePercent = 0,
    this.colour = 0,
    this.backdrop = 1,
  });

  /// The text colours on offer, by [colour].
  static const colours = [
    Color(0xFFFFFFFF),
    Color(0xFFFFE94D),
    Color(0xFF7DE8FF),
    Color(0xFF8DF58D),
  ];

  static const settingKey = 'viewer.subtitleLook';

  /// Positive shows subtitles later than the picture.
  final int delayMs;
  final int sizePercent;

  /// How far above the usual place, as a share of the screen height.
  final int raisePercent;

  /// Which of [colours] the text is drawn in.
  final int colour;

  /// The box behind the text: 0 none, 1 dimmed, 2 solid black.
  final int backdrop;

  SubtitleLook copyWith({
    int? delayMs,
    int? sizePercent,
    int? raisePercent,
    int? colour,
    int? backdrop,
  }) =>
      SubtitleLook(
        delayMs: (delayMs ?? this.delayMs).clamp(-30000, 30000),
        sizePercent: (sizePercent ?? this.sizePercent).clamp(50, 300),
        raisePercent: (raisePercent ?? this.raisePercent).clamp(0, 60),
        colour: (colour ?? this.colour) % colours.length,
        backdrop: (backdrop ?? this.backdrop) % 3,
      );

  /// All but the delay, which belongs to one video.
  String encode() => '$sizePercent,$raisePercent,$colour,$backdrop';

  static SubtitleLook parse(String saved) {
    final parts = saved.split(',').map(int.tryParse).toList();
    if ((parts.length != 2 && parts.length != 4) || parts.contains(null)) {
      return const SubtitleLook();
    }
    return const SubtitleLook().copyWith(
      sizePercent: parts[0],
      raisePercent: parts[1],
      colour: parts.length == 4 ? parts[2] : null,
      backdrop: parts.length == 4 ? parts[3] : null,
    );
  }
}
