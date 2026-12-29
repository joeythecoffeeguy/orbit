import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../vault/metadata_sync.dart';
import 'gateway.dart';
import 'part_envelope.dart';
import 'tdlib_gateway.dart';
import 'tdlib_transport.dart';

/// Caption marker on new metadata documents. Legacy Orbit metadata documents
/// have an empty caption and an `orbit-meta-*.bin` file name; both forms are
/// accepted so old vaults keep restoring.
const String orbitMetadataCaption = 'orbit-meta-v1';

/// [MetadataGateway] over the vault chat. Metadata messages are documents
/// with the metadata caption marker, or legacy documents with an empty
/// caption and an `orbit-meta-*.bin` file name. Part captions and unrelated
/// documents are skipped.
class TdlibMetadataGateway implements MetadataGateway, MutableMetadataGateway {
  TdlibMetadataGateway({
    required UpdateRouter router,
    required String vaultChatId,
    required Directory tempDirectory,
    Duration uploadTimeout = const Duration(seconds: 60),
    Duration downloadTimeout = const Duration(seconds: 60),
    Duration pollInterval = const Duration(milliseconds: 100),
    int maxDocumentCount = 2000,
    int maxDocumentBytes = 8 * 1024 * 1024,
    int maxTotalBytes = 128 * 1024 * 1024,
    int historyMaxPages = 100,
    int historyMaxMessages = 5000,
  })  : _router = router,
        _vaultChatId = vaultChatId,
        _tempDirectory = tempDirectory,
        _uploadTimeout = uploadTimeout,
        _downloadTimeout = downloadTimeout,
        _pollInterval = pollInterval,
        _maxDocumentCount = maxDocumentCount,
        _maxDocumentBytes = maxDocumentBytes,
        _maxTotalBytes = maxTotalBytes,
        _historyMaxPages = historyMaxPages,
        _historyMaxMessages = historyMaxMessages {
    if (maxDocumentCount <= 0) {
      throw ArgumentError.value(maxDocumentCount, 'maxDocumentCount');
    }
    if (maxDocumentBytes <= 0) {
      throw ArgumentError.value(maxDocumentBytes, 'maxDocumentBytes');
    }
    if (maxTotalBytes <= 0) {
      throw ArgumentError.value(maxTotalBytes, 'maxTotalBytes');
    }
    if (historyMaxPages <= 0) {
      throw ArgumentError.value(historyMaxPages, 'historyMaxPages');
    }
    if (historyMaxMessages <= 0) {
      throw ArgumentError.value(historyMaxMessages, 'historyMaxMessages');
    }
  }

  final UpdateRouter _router;
  final String _vaultChatId;
  final Directory _tempDirectory;
  final Duration _uploadTimeout;
  final Duration _downloadTimeout;
  final Duration _pollInterval;
  final int _maxDocumentCount;
  final int _maxDocumentBytes;
  final int _maxTotalBytes;
  final int _historyMaxPages;
  final int _historyMaxMessages;
  final Random _random = Random.secure();

  @override
  Future<void> postMessage(List<int> bytes) async {
    final file = await _writeTemp(bytes);
    try {
      await sendTdlibDocument(
        router: _router,
        chatId: _requireChatId(),
        path: file.path,
        caption: orbitMetadataCaption,
        timeout: _uploadTimeout,
      );
    } finally {
      _deleteQuietly(file);
    }
  }

  @override
  Future<List<Uint8List>> loadMessages() async => [
        for (final message in await loadStoredMessages()) message.bytes,
      ];

  @override
  Future<List<StoredMetadataMessage>> loadStoredMessages() async {
    final messages = await fetchTdlibChatHistory(
      router: _router,
      chatId: _requireChatId(),
      maxPages: _historyMaxPages,
      maxMessages: _historyMaxMessages,
    );
    final selected = <({Map<String, dynamic> message, int size})>[];
    var plannedBytes = 0;
    for (final message in messages) {
      if (selected.length >= _maxDocumentCount) break;
      if (!_isMetadataDocument(message)) continue;
      final document = tdlibMessageDocument(message)!;
      if (tdlibAsInt(document['id']) == 0) continue;
      final size = _declaredDocumentSize(document);
      if (size <= 0 || size > _maxDocumentBytes) continue;
      if (plannedBytes + size > _maxTotalBytes) continue;
      selected.add((message: message, size: size));
      plannedBytes += size;
    }
    final loaded = <StoredMetadataMessage>[];
    var loadedBytes = 0;
    for (final entry in selected.reversed) {
      final bytes = await _downloadDocument(entry.message, entry.size);
      if (bytes.length > _maxDocumentBytes) continue;
      if (loadedBytes + bytes.length > _maxTotalBytes) continue;
      loaded.add(
        StoredMetadataMessage(
          id: '${tdlibAsInt(entry.message['id'])}',
          bytes: bytes,
        ),
      );
      loadedBytes += bytes.length;
    }
    return loaded;
  }

  @override
  Future<void> deleteMessages(Iterable<String> ids) async {
    final messageIds = [
      for (final id in ids)
        if (int.tryParse(id) case final parsed? when parsed > 0) parsed,
    ];
    if (messageIds.isEmpty) return;
    final chatId = _requireChatId();
    for (var start = 0;
        start < messageIds.length;
        start += tdlibMaxDeleteBatchSize) {
      final end = start + tdlibMaxDeleteBatchSize < messageIds.length
          ? start + tdlibMaxDeleteBatchSize
          : messageIds.length;
      await _router.sendRequest({
        '@type': 'deleteMessages',
        'chat_id': chatId,
        'message_ids': messageIds.sublist(start, end),
        'revoke': true,
      });
    }
  }

  bool _isMetadataDocument(Map<String, dynamic> message) {
    // Ignore messages still being sent or failed so a stale attempt cannot
    // break restore or compaction.
    if (message['sending_state'] != null) return false;
    final document = tdlibMessageDocument(message);
    if (document == null) return false;
    final remoteId = tdlibAsString(tdlibAsMap(document['remote'])?['id']);
    if (remoteId.isEmpty) return false;
    final caption = tdlibMessageCaption(message);
    if (caption.startsWith(partHeaderMarker)) return false;
    if (caption == orbitMetadataCaption) return true;
    if (caption.isNotEmpty) return false;
    final info = tdlibAsMap(tdlibAsMap(message['content'])?['document']);
    return _isLegacyMetadataFileName(tdlibAsString(info?['file_name']));
  }

  bool _isLegacyMetadataFileName(String fileName) {
    final base = p.basename(fileName);
    const prefix = 'orbit-meta-';
    const suffix = '.bin';
    return base.startsWith(prefix) &&
        base.endsWith(suffix) &&
        base.length > prefix.length + suffix.length;
  }

  int _declaredDocumentSize(Map<String, dynamic> document) {
    final size = tdlibAsInt(document['size']);
    return size > 0 ? size : tdlibAsInt(document['expected_size']);
  }

  Future<Uint8List> _downloadDocument(
    Map<String, dynamic> message,
    int size,
  ) async {
    final document = tdlibMessageDocument(message)!;
    final localId = tdlibAsInt(document['id']);
    if (localId == 0) {
      throw const GatewayFailure('metadata document has no local file');
    }
    return downloadTdlibRange(
      router: _router,
      localFileId: localId,
      offset: 0,
      limit: size,
      expectedSize: size,
      timeout: _downloadTimeout,
      pollInterval: _pollInterval,
    );
  }

  Future<File> _writeTemp(List<int> bytes) async {
    final file = File(
      p.join(_tempDirectory.path, 'orbit-meta-${_randomHex()}.bin'),
    );
    try {
      await _tempDirectory.create(recursive: true);
      await file.writeAsBytes(bytes);
    } on FileSystemException {
      _deleteQuietly(file);
      throw const GatewayFailure('temp metadata write failed');
    }
    return file;
  }

  String _randomHex() {
    final buffer = StringBuffer();
    for (var i = 0; i < 16; i++) {
      buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  int _requireChatId() {
    final chatId = int.tryParse(_vaultChatId);
    if (chatId == null) {
      throw const GatewayFailure('vault channel is not available');
    }
    return chatId;
  }

  void _deleteQuietly(File file) {
    try {
      if (file.existsSync()) file.deleteSync();
    } on FileSystemException {
      // A leftover temp file is harmless; nothing references it.
    }
  }
}
