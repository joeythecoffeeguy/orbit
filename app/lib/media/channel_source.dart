import 'dart:math' as math;
import 'dart:typed_data';

import '../core_models/models.dart';
import '../streaming_server/block_source.dart';
import '../streaming_server/stream_server.dart';
import '../telegram_gateway/tdlib_gateway.dart';
import '../telegram_gateway/tdlib_transport.dart';
import '../vault/vault_service.dart';
import '../music/audio_tags.dart';
import '../music/music_models.dart';
import 'media_models.dart';

/// A joined channel or group the user can add.
typedef MediaChat = ({int id, String title});

/// A public channel or group found by name, joined or not.
typedef PublicChat = ({int id, String title, String username});

/// The username in `name`, `@name` or a `t.me/name` link, or null.
String? publicUsername(String input) => RegExp(
      r'^(?:(?:https?://)?t\.me/|@)?([a-zA-Z]\w{3,31})/?$',
    ).firstMatch(input.trim())?.group(1);

/// Reads videos out of the account's channels and groups, and public ones.
abstract class MediaChannelSource {
  Future<List<MediaChat>> listChats();

  /// Public channels and groups matching [query].
  Future<List<PublicChat>> searchPublic(String query);

  /// Videos in [chatId], newest first and unmatched.
  Future<List<MediaItem>> fetchMedia(int chatId, {String? username});

  Future<MediaStreamHandle> openStream(MediaItem item);
}

/// A source that can say how long a video plays without playing it.
abstract class MediaLengthSource {
  /// Seconds of [item], or zero when the file does not say.
  Future<int> videoSeconds(MediaItem item);
}

/// Reads songs out of the same channels and groups.
abstract class MusicSource {
  /// Songs in [chatId], newest first and without album details.
  Future<List<Track>> fetchTracks(int chatId, {String? username});

  Future<MediaStreamHandle> openTrack(Track track);

  /// What the song's file says about itself, with its cover. Null when the
  /// file has no tags. Reads only the part of the file that holds them.
  Future<AudioTags?> readTags(Track track);
}

const _audioExtensions = [
  '.mp3',
  '.flac',
  '.m4a',
  '.aac',
  '.ogg',
  '.opus',
  '.wav',
];

/// The song carried by a TDLib message, sent as music or as a file. Voice
/// notes are not songs.
({Track track, Map<String, dynamic> file, Map<String, dynamic>? thumbnail})?
    audioFromMessage(
  int chatId,
  Map<String, dynamic> message,
) {
  final content = tdlibAsMap(message['content']);
  final Map<String, dynamic>? holder;
  final Map<String, dynamic>? file;
  if (content?['@type'] == 'messageAudio') {
    holder = tdlibAsMap(content?['audio']);
    file = tdlibAsMap(holder?['audio']);
  } else if (content?['@type'] == 'messageDocument') {
    holder = tdlibAsMap(content?['document']);
    final name = tdlibAsString(holder?['file_name']).toLowerCase();
    final isAudio = tdlibAsString(holder?['mime_type']).startsWith('audio/') ||
        _audioExtensions.any(name.endsWith);
    file = isAudio ? tdlibAsMap(holder?['document']) : null;
  } else {
    return null;
  }
  if (holder == null || file == null) return null;
  final size = tdlibAsInt(file['size']) > 0
      ? tdlibAsInt(file['size'])
      : tdlibAsInt(file['expected_size']);
  if (size <= 0) return null;
  final name = tdlibAsString(holder['file_name']);
  final fromName = parseTrackName(name);
  final title = tdlibAsString(holder['title']).trim();
  final artist = tdlibAsString(holder['performer']).trim();
  return (
    track: Track(
      chatId: chatId,
      messageId: tdlibAsInt(message['id']),
      fileName: name.isEmpty ? 'audio.mp3' : name,
      title: title.isEmpty ? fromName.title : title,
      // A tag with a title but no artist still beats guessing from the name.
      artist: artist.isEmpty && title.isEmpty ? fromName.artist : artist,
      size: size,
      durationSeconds: tdlibAsInt(holder['duration']),
      date: tdlibAsInt(message['date']),
    ),
    file: file,
    // The small cover Telegram keeps for music sent with one.
    thumbnail: tdlibAsMap(
      tdlibAsMap(holder['album_cover_thumbnail'])?['file'],
    ),
  );
}

const _videoExtensions = ['.mkv', '.mp4', '.m4v', '.webm', '.mov', '.avi'];

/// The video carried by a TDLib message, whether sent as video or as a file.
({MediaItem item, Map<String, dynamic> file})? videoFromMessage(
  int chatId,
  Map<String, dynamic> message,
) {
  final content = tdlibAsMap(message['content']);
  final video = tdlibAsMap(content?['video']);
  final document = tdlibAsMap(content?['document']);
  final Map<String, dynamic>? holder;
  final Map<String, dynamic>? file;
  if (content?['@type'] == 'messageVideo') {
    holder = video;
    file = tdlibAsMap(video?['video']);
  } else if (content?['@type'] == 'messageDocument') {
    holder = document;
    final name = tdlibAsString(document?['file_name']).toLowerCase();
    final isVideo =
        tdlibAsString(document?['mime_type']).startsWith('video/') ||
            _videoExtensions.any(name.endsWith);
    file = isVideo ? tdlibAsMap(document?['document']) : null;
  } else {
    return null;
  }
  if (holder == null || file == null) return null;
  final size = tdlibAsInt(file['size']) > 0
      ? tdlibAsInt(file['size'])
      : tdlibAsInt(file['expected_size']);
  if (size <= 0) return null;
  final name = tdlibAsString(holder['file_name']);
  return (
    item: MediaItem(
      chatId: chatId,
      messageId: tdlibAsInt(message['id']),
      fileName: name.isEmpty ? 'video.mp4' : name,
      caption: tdlibMessageCaption(message),
      size: size,
      durationSeconds: tdlibAsInt(holder['duration']),
      date: tdlibAsInt(message['date']),
    ),
    file: file,
  );
}

class TdlibMediaSource implements MediaChannelSource, MusicSource {
  TdlibMediaSource(this._router);

  static const _maxMessages = 5000;

  final UpdateRouter _router;
  final Map<int, int> _activeDownloads = {};
  final Map<int, String> _usernames = {};

  @override
  Future<List<MediaChat>> listChats() async {
    try {
      await _router.sendRequest({
        '@type': 'loadChats',
        'chat_list': {'@type': 'chatListMain'},
        'limit': 200,
      });
    } on FloodWaitException {
      rethrow;
    } on Object {
      // TDLib answers with an error once every chat is already loaded.
    }
    final response = await _router.sendRequest({
      '@type': 'getChats',
      'chat_list': {'@type': 'chatListMain'},
      'limit': 200,
    });
    final chats = <MediaChat>[];
    for (final id in (response['chat_ids'] as List? ?? const [])) {
      final chat =
          await _router.sendRequest({'@type': 'getChat', 'chat_id': id});
      final type = tdlibAsMap(chat['type'])?['@type'];
      if (type != 'chatTypeSupergroup' && type != 'chatTypeBasicGroup') {
        continue;
      }
      final title = tdlibAsString(chat['title']);
      // Orbit's own channels hold ciphertext, never media.
      if (title.startsWith(orbitVaultChannelTitle)) continue;
      chats.add((id: id as int, title: title));
    }
    return chats;
  }

  @override
  Future<List<PublicChat>> searchPublic(String query) async {
    final ids = <int>{};
    // An exact username or link is not always among the search results.
    final exact = publicUsername(query);
    if (exact != null) {
      try {
        final chat = await _router.sendRequest(
          {'@type': 'searchPublicChat', 'username': exact},
        );
        ids.add(tdlibAsInt(chat['id']));
      } on FloodWaitException {
        rethrow;
      } on Object {
        // Nobody holds that username.
      }
    }
    final response = await _router.sendRequest(
      {'@type': 'searchPublicChats', 'query': query.trim()},
    );
    for (final id in (response['chat_ids'] as List? ?? const [])) {
      ids.add(tdlibAsInt(id));
    }
    final found = <PublicChat>[];
    for (final id in ids) {
      final chat =
          await _router.sendRequest({'@type': 'getChat', 'chat_id': id});
      final type = tdlibAsMap(chat['type']);
      // People and bots are not sources.
      if (type?['@type'] != 'chatTypeSupergroup') continue;
      final group = await _router.sendRequest({
        '@type': 'getSupergroup',
        'supergroup_id': tdlibAsInt(type?['supergroup_id']),
      });
      final active = tdlibAsMap(group['usernames'])?['active_usernames'];
      final username = active is List && active.isNotEmpty
          ? tdlibAsString(active.first)
          : tdlibAsString(group['username']);
      final title = tdlibAsString(chat['title']);
      if (username.isEmpty || title.startsWith(orbitVaultChannelTitle)) {
        continue;
      }
      found.add((id: id, title: title, username: username));
    }
    return found;
  }

  /// Makes TDLib know [chatId] before it is read.
  Future<void> _openChat(int chatId) async {
    try {
      await _router.sendRequest({'@type': 'getChat', 'chat_id': chatId});
    } on FloodWaitException {
      rethrow;
    } on Object {
      final username = _usernames[chatId];
      if (username == null) rethrow;
      // A channel that was never joined can drop out of TDLib's cache.
      await _router.sendRequest(
        {'@type': 'searchPublicChat', 'username': username},
      );
    }
  }

  @override
  Future<List<MediaItem>> fetchMedia(int chatId, {String? username}) =>
      _history(
        chatId,
        username,
        (message) => videoFromMessage(chatId, message)?.item,
      );

  @override
  Future<List<Track>> fetchTracks(int chatId, {String? username}) => _history(
        chatId,
        username,
        (message) => audioFromMessage(chatId, message)?.track,
      );

  /// What [pick] finds in the messages of [chatId], newest first.
  Future<List<T>> _history<T>(
    int chatId,
    String? username,
    T? Function(Map<String, dynamic> message) pick,
  ) async {
    if (username != null) _usernames[chatId] = username;
    await _openChat(chatId);
    final items = <T>[];
    var fromMessageId = 0;
    var read = 0;
    // TDLib may return fewer messages than asked while more remain, so only
    // an empty page ends the history.
    while (read < _maxMessages) {
      final response = await _router.sendRequest({
        '@type': 'getChatHistory',
        'chat_id': chatId,
        'from_message_id': fromMessageId,
        'offset': 0,
        'limit': 100,
        'only_local': false,
      });
      final page = response['messages'] as List? ?? const [];
      if (page.isEmpty) break;
      for (final raw in page) {
        final message = tdlibAsMap(raw);
        if (message == null) continue;
        final found = pick(message);
        if (found != null) items.add(found);
      }
      read += page.length;
      final last = tdlibAsInt(tdlibAsMap(page.last)?['id']);
      if (last == 0 || last == fromMessageId) break;
      fromMessageId = last;
    }
    return items;
  }

  @override
  Future<MediaStreamHandle> openStream(MediaItem item) async {
    // Local file ids do not survive restarts, so ask for the message again.
    await _openChat(item.chatId);
    final message = await _router.sendRequest({
      '@type': 'getMessage',
      'chat_id': item.chatId,
      'message_id': item.messageId,
    });
    final found = videoFromMessage(item.chatId, message);
    final fileId = tdlibAsInt(found?.file['id']);
    if (found == null || fileId == 0) {
      throw const GatewayFailure('the video is no longer in the channel');
    }
    return _serve(item.id, fileId, found.item.size, 'video/mp4');
  }

  @override
  Future<MediaStreamHandle> openTrack(Track track) async {
    await _openChat(track.chatId);
    final message = await _router.sendRequest({
      '@type': 'getMessage',
      'chat_id': track.chatId,
      'message_id': track.messageId,
    });
    final found = audioFromMessage(track.chatId, message);
    final fileId = tdlibAsInt(found?.file['id']);
    if (found == null || fileId == 0) {
      throw const GatewayFailure('the song is no longer in the channel');
    }
    return _serve(
      track.id,
      fileId,
      found.track.size,
      mediaContentTypeFor(track.fileName) ?? 'audio/mpeg',
    );
  }

  @override
  Future<AudioTags?> readTags(Track track) async {
    await _openChat(track.chatId);
    final message = await _router.sendRequest({
      '@type': 'getMessage',
      'chat_id': track.chatId,
      'message_id': track.messageId,
    });
    final found = audioFromMessage(track.chatId, message);
    final fileId = tdlibAsInt(found?.file['id']);
    if (found == null || fileId == 0) return null;
    final size = found.track.size;
    final tags = await readAudioTags(
      _ChannelFileSource(_router, fileId, size, _activeDownloads)
          .readPlaintextRange,
      size,
    );
    if (tags?.picture != null) return tags;
    // No cover inside the file: fall back on Telegram's small one.
    final thumbnail = found.thumbnail;
    final thumbnailId = tdlibAsInt(thumbnail?['id']);
    final thumbnailSize = tdlibAsInt(thumbnail?['size']) > 0
        ? tdlibAsInt(thumbnail?['size'])
        : tdlibAsInt(thumbnail?['expected_size']);
    if (thumbnailId == 0 || thumbnailSize <= 0 || thumbnailSize > 1 << 20) {
      return tags;
    }
    final picture = await _ChannelFileSource(
      _router,
      thumbnailId,
      thumbnailSize,
      _activeDownloads,
    ).readPlaintextRange(0, thumbnailSize);
    return (tags ?? const AudioTags()).withPicture(picture);
  }

  Future<MediaStreamHandle> _serve(
    String id,
    int fileId,
    int size,
    String contentType,
  ) async {
    final server = LocalStreamServer();
    await server.start();
    final version = FileVersion(
      id: id,
      nodeId: id,
      size: size,
      // The server reads only the id and size; the rest describes vault
      // encryption, which channel files do not have.
      blockSize: 0,
      partBlockCount: 0,
      totalBlocks: 0,
      wrappedFileKey: Uint8List(0),
      dedupHash: '',
      createdClock:
          const HybridClock(physicalMillis: 0, counter: 0, deviceId: ''),
    );
    server.registerVersion(
      version,
      _ChannelFileSource(_router, fileId, size, _activeDownloads),
    );
    return MediaStreamHandle(
      url: server.streamUrl(version.id),
      contentType: contentType,
      stop: server.stop,
    );
  }
}

/// A channel file is not encrypted, so ranges come straight from TDLib.
class _ChannelFileSource implements BlockSource {
  _ChannelFileSource(this._router, this._fileId, this.plainSize, this._active);

  final UpdateRouter _router;
  final int _fileId;
  final Map<int, int> _active;

  @override
  final int plainSize;

  // TDLib reads ahead by itself while a file is streamed.
  @override
  Future<void> prefetchRange(int start, int length) async {}

  @override
  Future<Uint8List> readPlaintextRange(int start, int length) {
    final count = math.min(length, plainSize - start);
    if (count <= 0) return Future.value(Uint8List(0));
    return downloadTdlibRange(
      router: _router,
      localFileId: _fileId,
      offset: start,
      limit: count,
      expectedSize: plainSize,
      activeDownloadsByLocalId: _active,
    );
  }

  @override
  Future<Uint8List> fetchCipherRange(int offset, int length) =>
      readPlaintextRange(offset, length);

  @override
  Future<Uint8List> readCipherBlock(int blockIndex) =>
      throw UnsupportedError('channel files have no cipher blocks');
}
