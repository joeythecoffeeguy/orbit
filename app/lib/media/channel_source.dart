import 'dart:math' as math;
import 'dart:typed_data';

import '../core_models/models.dart';
import '../streaming_server/block_source.dart';
import '../streaming_server/stream_server.dart';
import '../telegram_gateway/tdlib_gateway.dart';
import '../telegram_gateway/tdlib_transport.dart';
import '../vault/vault_service.dart';
import 'media_models.dart';

/// A joined channel or group the user can add.
typedef MediaChat = ({int id, String title});

/// Reads videos out of channels and groups the account already belongs to.
abstract class MediaChannelSource {
  Future<List<MediaChat>> listChats();

  /// Videos in [chatId], newest first and unmatched.
  Future<List<MediaItem>> fetchMedia(int chatId);

  Future<MediaStreamHandle> openStream(MediaItem item);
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

class TdlibMediaSource implements MediaChannelSource {
  TdlibMediaSource(this._router);

  static const _maxMessages = 5000;

  final UpdateRouter _router;
  final Map<int, int> _activeDownloads = {};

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
  Future<List<MediaItem>> fetchMedia(int chatId) async {
    await _router.sendRequest({'@type': 'getChat', 'chat_id': chatId});
    final items = <MediaItem>[];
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
        final found = videoFromMessage(chatId, message);
        if (found != null) items.add(found.item);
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
    await _router.sendRequest({'@type': 'getChat', 'chat_id': item.chatId});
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
    final server = LocalStreamServer();
    await server.start();
    final version = FileVersion(
      id: item.id,
      nodeId: item.id,
      size: found.item.size,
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
      _ChannelFileSource(_router, fileId, found.item.size, _activeDownloads),
    );
    return MediaStreamHandle(
      url: server.streamUrl(version.id),
      contentType: 'video/mp4',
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
