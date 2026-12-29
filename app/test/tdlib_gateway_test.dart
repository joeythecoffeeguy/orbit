import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:orbit/core_models/models.dart';
import 'package:orbit/telegram_gateway/metadata_gateway_tdlib.dart';
import 'package:orbit/telegram_gateway/part_envelope.dart';
import 'package:orbit/telegram_gateway/tdlib_auth.dart';
import 'package:orbit/telegram_gateway/tdlib_gateway.dart';
import 'package:orbit/telegram_gateway/tdlib_transport.dart';

const _chatId = 777001;
const _vaultId = '0123456789abcdef0123456789abcdef';
const _uploadId = 'fedcba9876543210fedcba9876543210';
const _otherUploadId = '00112233445566778899aabbccddeeff';

final _key = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));
final _nonce = Uint8List.fromList(List<int>.generate(24, (i) => i * 3));

typedef _Responder = List<Map<String, dynamic>> Function(
  Map<String, dynamic> request,
);

({int blockSize, int blockCount}) _blockInfo({
  required int partNumber,
  required int partCount,
  required int partSize,
}) =>
    (blockSize: 262144, blockCount: 1);

PartHeader _header({
  required int partNumber,
  String uploadId = _uploadId,
  int partSize = 4,
}) {
  return PartHeader(
    formatVersion: partHeaderFormatVersion,
    vaultId: _vaultId,
    uploadId: uploadId,
    fileId: uploadId,
    versionId: 'version-$uploadId',
    partNumber: partNumber,
    partCount: 3,
    blockSize: 262144,
    partSize: partSize,
    blockCount: 1,
  );
}

String _captionFor(int partNumber, {String uploadId = _uploadId}) {
  return encodePartHeader(
    _header(partNumber: partNumber, uploadId: uploadId),
    _key,
    nonceSource: () => _nonce,
  );
}

Map<String, dynamic> _option(int value) =>
    {'@type': 'optionValueInteger', 'value': value};

Map<String, dynamic> _error(int code, String message) =>
    {'@type': 'error', 'code': code, 'message': message};

Map<String, dynamic> _file({
  required int id,
  String remoteId = 'remote-1',
  String uniqueId = 'unique-1',
  int size = 0,
  int prefix = 0,
  int downloadOffset = 0,
  bool uploadingDone = false,
  bool downloadingDone = false,
  bool downloadingActive = false,
}) {
  return {
    '@type': 'file',
    'id': id,
    'size': size,
    'expected_size': size,
    'local': {
      '@type': 'localFile',
      'downloaded_size': prefix,
      'download_offset': downloadOffset,
      'downloaded_prefix_size': prefix,
      'is_downloading_completed': downloadingDone,
      'is_downloading_active': downloadingActive,
    },
    'remote': {
      '@type': 'remoteFile',
      'id': remoteId,
      'unique_id': uniqueId,
      'is_uploading_completed': uploadingDone,
      'is_downloading_completed': downloadingDone,
    },
  };
}

Map<String, dynamic> _updateFile(Map<String, dynamic> file) =>
    {'@type': 'updateFile', 'file': file};

Map<String, dynamic> _documentMessage({
  required int id,
  required int localId,
  required String caption,
  String remoteId = 'remote-1',
  String uniqueId = 'unique-1',
  int size = 4,
  bool uploadingDone = true,
  String fileName = 'part.bin',
}) {
  final file = _file(
    id: localId,
    remoteId: remoteId,
    uniqueId: uniqueId,
    size: size,
    uploadingDone: uploadingDone,
  );
  final document = <String, dynamic>{
    '@type': 'document',
    'file_name': fileName,
    'mime_type': 'application/octet-stream',
    'document': file,
  };
  return {
    '@type': 'message',
    'id': id,
    'chat_id': _chatId,
    'content': {
      '@type': 'messageDocument',
      'document': document,
      'caption': {
        '@type': 'formattedText',
        'text': caption,
        'entities': <Object>[],
      },
    },
  };
}

Map<String, dynamic> _filePart(List<int> bytes) =>
    {'@type': 'filePart', 'data': base64Encode(bytes)};

Map<String, dynamic> _channelChat({
  required int id,
  required String title,
  bool isChannel = true,
}) {
  return {
    '@type': 'chat',
    'id': id,
    'title': title,
    'type': {
      '@type': 'chatTypeSupergroup',
      'is_channel': isChannel,
    },
    'positions': [
      {
        '@type': 'chatPosition',
        'list': {'@type': 'chatListMain'},
        'order': 100,
      },
    ],
  };
}

PartRef _partRef({required String chatId, required int messageId}) {
  return PartRef(
    versionId: 'version-$_uploadId',
    partNumber: 1,
    chatId: chatId,
    messageId: messageId,
    remoteFileId: 'remote-$messageId',
    remoteUniqueId: 'unique-$messageId',
    offset: 0,
    size: 4,
    blockCount: 1,
  );
}

String _requestCaption(Map<String, dynamic> request) {
  final content = request['input_message_content'] as Map<String, dynamic>;
  final caption = content['caption'] as Map<String, dynamic>;
  return caption['text'] as String;
}

String _requestPath(Map<String, dynamic> request) {
  final content = request['input_message_content'] as Map<String, dynamic>;
  final document = content['document'] as Map<String, dynamic>;
  final file = document['document'] as Map<String, dynamic>;
  return file['path'] as String;
}

/// Scripted transport. Records every request and delivers the responder's
/// decoded objects to the bound router, echoing `@extra` on responses.
class _FakeTransport implements TdlibTransport {
  _FakeTransport({this.responder});

  _Responder? responder;
  UpdateRouter? router;
  final List<Map<String, dynamic>> sent = [];
  bool closed = false;

  bool get isAvailable => !closed;

  List<Map<String, dynamic>> requestsOfType(String type) => [
        for (final request in sent)
          if (request['@type'] == type) request,
      ];

  @override
  void send(String request) {
    final decoded = jsonDecode(request) as Map<String, dynamic>;
    sent.add(decoded);
    for (final output in responder?.call(decoded) ?? const []) {
      _deliver(decoded, output);
    }
  }

  void _deliver(Map<String, dynamic> request, Map<String, dynamic> output) {
    if (router == null) return;
    final copy = Map<String, dynamic>.from(output);
    final type = copy['@type'];
    final isUpdate = type is String && type.startsWith('update');
    if (!isUpdate && copy['@extra'] == null) {
      copy['@extra'] = request['@extra'];
    }
    router!.handleDecoded(copy);
  }

  @override
  String? receive({double timeoutSeconds = 1.0}) => null;

  @override
  String? execute(String request) => null;

  @override
  void close() => closed = true;
}

class _Harness {
  _Harness(this.transport, this.router, this.gateway, this.tempDir);

  factory _Harness.make(
    _Responder responder, {
    String? vaultChatId = '$_chatId',
    String channelTitle = orbitVaultChannelTitle,
    Duration downloadTimeout = const Duration(seconds: 5),
    Duration? requestTimeout,
  }) {
    final transport = _FakeTransport(responder: responder);
    final router = UpdateRouter(
      const Stream<Map<String, dynamic>>.empty(),
      sender: (request) => transport.send(jsonEncode(request)),
      requestTimeout: requestTimeout ?? const Duration(seconds: 30),
    );
    transport.router = router;
    final tempDir = Directory.systemTemp.createTempSync('orbit-tdlib-test-');
    final gateway = TdlibGateway(
      router: router,
      vaultId: _vaultId,
      metadataKey: _key,
      tempDirectory: tempDir,
      blockInfoFor: _blockInfo,
      channelTitle: channelTitle,
      vaultChatId: vaultChatId,
      nonceSource: () => _nonce,
      downloadTimeout: downloadTimeout,
      pollInterval: const Duration(milliseconds: 10),
    );
    return _Harness(transport, router, gateway, tempDir);
  }

  final _FakeTransport transport;
  final UpdateRouter router;
  final TdlibGateway gateway;
  final Directory tempDir;

  Future<void> dispose() async {
    await router.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  }
}

void main() {
  group('UpdateRouter', () {
    test('completes out of order responses and ignores unknowns', () async {
      final sentRequests = <Map<String, Object?>>[];
      final router = UpdateRouter(
        const Stream<Map<String, dynamic>>.empty(),
        sender: sentRequests.add,
      );
      addTearDown(router.close);
      final updates = <Map<String, dynamic>>[];
      final subscription = router.updates.listen(updates.add);
      addTearDown(subscription.cancel);

      final first = router.sendRequest({'@type': 'getOption', 'name': 'a'});
      final second = router.sendRequest({'@type': 'getOption', 'name': 'b'});
      final firstExtra = sentRequests[0]['@extra'];
      final secondExtra = sentRequests[1]['@extra'];

      router.handleDecoded({
        '@type': 'optionValueInteger',
        'value': 2,
        '@extra': secondExtra,
      });
      expect(await second, containsPair('value', 2));

      router.handleDecoded({
        '@type': 'updateNewMessage',
        'message': {'id': 1},
      });
      router.handleDecoded({
        '@type': 'optionValueInteger',
        'value': 99,
        '@extra': 'orbit-404',
      });
      router.handleDecoded({
        '@type': 'optionValueInteger',
        'value': 1,
        '@extra': firstExtra,
      });
      expect(await first, containsPair('value', 1));

      await pumpEventQueue();
      expect(updates, hasLength(2));
      expect(updates.first['@type'], 'updateNewMessage');
    });

    test('caps flood wait seconds at one day', () async {
      final sentRequests = <Map<String, Object?>>[];
      final router = UpdateRouter(
        const Stream<Map<String, dynamic>>.empty(),
        sender: sentRequests.add,
      );
      addTearDown(router.close);

      final pending = router.sendRequest({'@type': 'getOption'});
      final assertion = expectLater(
        pending,
        throwsA(
          isA<FloodWaitException>().having(
            (error) => error.waitSeconds,
            'waitSeconds',
            86400,
          ),
        ),
      );
      router.handleDecoded({
        '@type': 'error',
        'code': 420,
        'message': 'FLOOD_PREMIUM_WAIT_9999999',
        '@extra': sentRequests.single['@extra'],
      });
      await assertion;
    });
  });

  group('TdlibGateway', () {
    test('createVaultChannel sends neutral fields and stores the chat id',
        () async {
      final harness = _Harness.make(
        (request) => request['@type'] == 'createNewSupergroupChat'
            ? [
                {'@type': 'chat', 'id': _chatId, 'title': 'Orbit Vault'},
              ]
            : const [],
        vaultChatId: null,
      );
      addTearDown(harness.dispose);

      final chatId = await harness.gateway.createVaultChannel();

      expect(chatId, '$_chatId');
      final request = harness.transport.sent.single;
      expect(request['@type'], 'createNewSupergroupChat');
      expect(request['title'], 'Orbit Vault');
      expect(request['description'], 'Encrypted vault storage');
      expect(request['is_channel'], isTrue);
      expect(request['is_forum'], isFalse);
      expect(request['message_auto_delete_time'], 0);
      expect(request['for_import'], isFalse);
      expect(request.containsKey('username'), isFalse);
      final location = request['location'] as Map<String, dynamic>;
      expect(location['@type'], 'chatLocation');
    });

    test('createVaultChannel uses custom channel title for a private channel',
        () async {
      final harness = _Harness.make(
        (request) => request['@type'] == 'createNewSupergroupChat'
            ? [
                {'@type': 'chat', 'id': _chatId, 'title': 'Orbit Parity'},
              ]
            : const [],
        vaultChatId: null,
        channelTitle: 'Orbit Parity',
      );
      addTearDown(harness.dispose);

      final chatId = await harness.gateway.createVaultChannel();

      expect(chatId, '$_chatId');
      final request = harness.transport.sent.single;
      expect(request['title'], 'Orbit Parity');
      expect(request['is_channel'], isTrue);
      expect(request.containsKey('username'), isFalse);
    });

    test('custom channel title filters channel candidates', () async {
      final chats = {
        1001: _channelChat(id: 1001, title: 'Orbit Parity'),
        1002: _channelChat(id: 1002, title: 'Orbit Vault'),
        1003: _channelChat(id: 1003, title: 'Orbit Parity', isChannel: false),
      };
      final harness = _Harness.make(
        (request) {
          switch (request['@type']) {
            case 'getChats':
              return [
                {
                  '@type': 'chats',
                  'chat_ids': [1001, 1002, 1003],
                },
              ];
            case 'getChat':
              return [chats[request['chat_id']]!];
            case 'searchChats':
            case 'searchChatsOnServer':
              return [
                {
                  '@type': 'chats',
                  'chat_ids': [1002, 1001],
                },
              ];
            default:
              return const [];
          }
        },
        channelTitle: 'Orbit Parity',
      );
      addTearDown(harness.dispose);

      final listed = await harness.gateway.listVaultChannelCandidates();
      expect(listed, ['1001']);

      final found = await harness.gateway.findVaultChannelCandidates();
      expect(found, ['1001']);
      final searches = harness.transport.requestsOfType('searchChats').single;
      expect(searches['query'], 'Orbit Parity');
    });

    test('deletePartRefs groups refs by chat and revokes messages', () async {
      final harness = _Harness.make((request) {
        if (request['@type'] == 'deleteMessages') {
          return [
            {'@type': 'ok'}
          ];
        }
        return const [];
      });
      addTearDown(harness.dispose);

      await harness.gateway.deletePartRefs([
        _partRef(chatId: '10', messageId: 5),
        _partRef(chatId: '10', messageId: 3),
        _partRef(chatId: '20', messageId: 7),
        _partRef(chatId: '10', messageId: 5),
      ]);

      final requests = harness.transport.requestsOfType('deleteMessages');
      expect(requests, hasLength(2));
      expect(requests[0]['chat_id'], 10);
      expect(requests[0]['message_ids'], [5, 3]);
      expect(requests[0]['revoke'], isTrue);
      expect(requests[1]['chat_id'], 20);
      expect(requests[1]['message_ids'], [7]);
      expect(requests[1]['revoke'], isTrue);

      await harness.gateway.deletePartRefs(const []);
      expect(harness.transport.requestsOfType('deleteMessages'), hasLength(2));
    });

    test('deletePartRefs rejects malformed refs before sending', () async {
      final harness = _Harness.make((_) => const []);
      addTearDown(harness.dispose);

      await expectLater(
        harness.gateway.deletePartRefs([
          _partRef(chatId: 'not-a-chat', messageId: 1),
        ]),
        throwsArgumentError,
      );
      await expectLater(
        harness.gateway.deletePartRefs([
          _partRef(chatId: '10', messageId: 0),
        ]),
        throwsArgumentError,
      );
      expect(harness.transport.requestsOfType('deleteMessages'), isEmpty);
    });

    test('sendPart captions, uploads, and deletes the temp file', () async {
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getOption':
            return [_option(1024)];
          case 'sendMessage':
            return [
              _documentMessage(
                id: 9001,
                localId: 41,
                caption: _requestCaption(request),
                remoteId: '',
                uniqueId: '',
                uploadingDone: false,
              ),
              _updateFile(_file(id: 41, uploadingDone: true)),
            ];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);

      final ref = await harness.gateway.sendPart(_uploadId, 2, 3, [1, 2, 3, 4]);

      expect(ref.versionId, 'version-$_uploadId');
      expect(ref.partNumber, 2);
      expect(ref.chatId, '$_chatId');
      expect(ref.messageId, 9001);
      expect(ref.remoteFileId, 'remote-1');
      expect(ref.remoteUniqueId, 'unique-1');
      expect(ref.size, 4);
      expect(ref.blockCount, 1);

      final request = harness.transport.requestsOfType('sendMessage').single;
      expect(request['chat_id'], _chatId);
      final content = request['input_message_content'] as Map<String, dynamic>;
      expect(content['@type'], 'inputMessageDocument');
      final document = content['document'] as Map<String, dynamic>;
      expect(document['@type'], 'inputDocument');
      final file = document['document'] as Map<String, dynamic>;
      expect(file['@type'], 'inputFileLocal');
      final path = file['path'] as String;
      expect(path, startsWith(harness.tempDir.path));
      expect(p.basename(path), startsWith('orbit-part-'));
      expect(p.basename(path), endsWith('.bin'));
      expect(harness.tempDir.listSync(), isEmpty);

      final caption = _requestCaption(request);
      expect(caption, startsWith('o1:'));
      final header = decodePartHeader(caption, _key)!;
      expect(header.vaultId, _vaultId);
      expect(header.uploadId, _uploadId);
      expect(header.fileId, _uploadId);
      expect(header.versionId, 'version-$_uploadId');
      expect(header.partNumber, 2);
      expect(header.partCount, 3);
    });

    test('flood error becomes FloodWaitException with parsed seconds',
        () async {
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getOption':
            return [_option(1024)];
          case 'sendMessage':
            return [_error(420, 'FLOOD_WAIT_7')];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);

      await expectLater(
        harness.gateway.sendPart(_uploadId, 1, 1, [1]),
        throwsA(
          isA<FloodWaitException>().having(
            (error) => error.waitSeconds,
            'waitSeconds',
            7,
          ),
        ),
      );
      expect(harness.tempDir.listSync(), isEmpty);
    });

    test('other errors become GatewayFailure without the temp path', () async {
      String? sentPath;
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getOption':
            return [_option(1024)];
          case 'sendMessage':
            sentPath = _requestPath(request);
            return [_error(500, 'could not open $sentPath backend exploded')];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);

      Object? caught;
      try {
        await harness.gateway.sendPart(_uploadId, 1, 1, [1]);
      } on Object catch (error) {
        caught = error;
      }

      expect(caught, isA<GatewayFailure>());
      final message = (caught! as GatewayFailure).message;
      expect(message, contains('500'));
      expect(message, contains('backend exploded'));
      expect(message, contains('<path>'));
      expect(message, isNot(contains(sentPath)));
      expect(message, isNot(contains(harness.tempDir.path)));
      expect(harness.tempDir.listSync(), isEmpty);
    });

    test('caption over the limit throws before sending', () async {
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getOption':
            return [_option(10)];
          case 'sendMessage':
            return [
              _documentMessage(
                id: 1,
                localId: 1,
                caption: _requestCaption(request),
              ),
            ];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);

      await expectLater(
        harness.gateway.sendPart(_uploadId, 1, 1, [1]),
        throwsA(isA<GatewayFailure>()),
      );
      expect(harness.transport.requestsOfType('sendMessage'), isEmpty);
      expect(harness.tempDir.listSync(), isEmpty);
    });

    test('captionLengthMax falls back to 1024 on failure', () async {
      final harness = _Harness.make(
        (request) => request['@type'] == 'getOption'
            ? [_error(404, 'unknown option')]
            : const [],
      );
      addTearDown(harness.dispose);

      expect(await harness.gateway.captionLengthMax(), 1024);
    });

    test('downloadRange resolves, waits for prefix, and reads exact bytes',
        () async {
      final stored = [1, 2, 3, 4, 5];
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getRemoteFile':
            return [
              _file(
                  id: 77, remoteId: 'remote-9', uniqueId: 'unique-9', size: 5),
            ];
          case 'downloadFile':
            return [
              _file(id: 77, size: 5, downloadingActive: true),
              _updateFile(
                  _file(id: 77, size: 5, prefix: 3, downloadingActive: true)),
            ];
          case 'getFileDownloadedPrefixSize':
            return [
              {'@type': 'fileDownloadedPrefixSize', 'size': 3},
            ];
          case 'readFilePart':
            final offset = request['offset'] as int;
            final count = request['count'] as int;
            return [_filePart(stored.sublist(offset, offset + count))];
          case 'cancelDownloadFile':
            return [_file(id: 77, size: 5, prefix: 3, downloadingDone: true)];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);

      final bytes = await harness.gateway.downloadRange('remote-9', 2, 3);

      expect(bytes, [3, 4, 5]);
      final download = harness.transport.requestsOfType('downloadFile').single;
      expect(download['file_id'], 77);
      expect(download['offset'], 2);
      expect(download['limit'], 3);
      expect(download['priority'], 1);
      expect(download['synchronous'], isFalse);
      final read = harness.transport.requestsOfType('readFilePart').single;
      expect(read['offset'], 2);
      expect(read['count'], 3);
      final cancel =
          harness.transport.requestsOfType('cancelDownloadFile').single;
      expect(cancel['only_if_pending'], isFalse);
      expect(cancel.containsKey('only_active'), isFalse);
    });

    test('downloadRange short read fails after a ready prefix', () async {
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getRemoteFile':
            return [_file(id: 77, remoteId: 'remote-9', size: 5)];
          case 'downloadFile':
            return [
              _file(id: 77, size: 5),
              _updateFile(_file(id: 77, size: 5, prefix: 3)),
            ];
          case 'readFilePart':
            return [
              _filePart([9, 9])
            ];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);

      await expectLater(
        harness.gateway.downloadRange('remote-9', 0, 3),
        throwsA(
          isA<GatewayFailure>().having(
            (error) => error.message,
            'message',
            contains('short read'),
          ),
        ),
      );
    });

    test('downloadRange prefix timeout fails and cancels', () async {
      final harness = _Harness.make(
        (request) {
          switch (request['@type']) {
            case 'getRemoteFile':
              return [_file(id: 77, remoteId: 'remote-9', size: 5)];
            case 'downloadFile':
              return [_file(id: 77, size: 5, downloadingActive: true)];
            case 'getFileDownloadedPrefixSize':
              return [
                {'@type': 'fileDownloadedPrefixSize', 'size': 0},
              ];
            case 'cancelDownloadFile':
              return [_file(id: 77, size: 5)];
            default:
              return const [];
          }
        },
        downloadTimeout: const Duration(milliseconds: 120),
      );
      addTearDown(harness.dispose);

      await expectLater(
        harness.gateway.downloadRange('remote-9', 0, 3),
        throwsA(
          isA<GatewayFailure>().having(
            (error) => error.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
      expect(
          harness.transport.requestsOfType('cancelDownloadFile'), hasLength(1));
    });

    test('downloadRange ignores cached prefix from a different download offset',
        () async {
      final harness = _Harness.make(
        (request) {
          switch (request['@type']) {
            case 'getRemoteFile':
              return [_file(id: 77, remoteId: 'remote-9', size: 10)];
            case 'downloadFile':
              return [
                _file(
                  id: 77,
                  size: 10,
                  prefix: 4,
                  downloadOffset: 0,
                  downloadingActive: true,
                ),
              ];
            case 'getFileDownloadedPrefixSize':
              return [
                {'@type': 'fileDownloadedPrefixSize', 'size': 0},
              ];
            case 'cancelDownloadFile':
              return [
                {'@type': 'ok'}
              ];
            default:
              return const [];
          }
        },
        downloadTimeout: const Duration(milliseconds: 120),
      );
      addTearDown(harness.dispose);

      await expectLater(
        harness.gateway.downloadRange('remote-9', 6, 4),
        throwsA(
          isA<GatewayFailure>().having(
            (error) => error.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
    });

    test('downloadRange treats a fully downloaded file as ready at any offset',
        () async {
      final stored = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9];
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getRemoteFile':
            return [
              _file(
                id: 77,
                remoteId: 'remote-9',
                size: 10,
                prefix: 0,
                downloadingDone: true,
              ),
            ];
          case 'downloadFile':
            return [
              _file(
                id: 77,
                size: 10,
                prefix: 0,
                downloadOffset: 6,
                downloadingDone: true,
              ),
            ];
          case 'getFileDownloadedPrefixSize':
            return [
              {'@type': 'fileDownloadedPrefixSize', 'size': 0},
            ];
          case 'readFilePart':
            final offset = request['offset'] as int;
            final count = request['count'] as int;
            return [_filePart(stored.sublist(offset, offset + count))];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);

      final bytes = await harness.gateway.downloadRange('remote-9', 6, 4);
      expect(bytes, [6, 7, 8, 9]);
    });

    test('downloadRange requests getRemoteFile with a null file type',
        () async {
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getRemoteFile':
            return [_file(id: 77, remoteId: 'remote-9', size: 5)];
          case 'downloadFile':
            return [_file(id: 77, size: 5)];
          case 'getFileDownloadedPrefixSize':
            return [
              {'@type': 'fileDownloadedPrefixSize', 'size': 5},
            ];
          case 'readFilePart':
            return [
              _filePart([1, 2, 3, 4, 5])
            ];
          case 'cancelDownloadFile':
            return [
              {'@type': 'ok'}
            ];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);

      await harness.gateway.downloadRange('remote-9', 0, 5);
      final request = harness.transport.requestsOfType('getRemoteFile').single;
      expect(request.containsKey('file_type'), isTrue);
      expect(request['file_type'], isNull);
    });

    test('listPartRefs pages twice, skips foreign captions, and sorts',
        () async {
      final page1 = <Map<String, dynamic>>[
        for (var id = 200; id >= 101; id--) _historyEntry(id),
      ];
      final page2 = [
        _documentMessage(
          id: 100,
          localId: 9100,
          caption: _captionFor(3),
          remoteId: 'remote-part-3',
          uniqueId: 'unique-part-3',
        ),
        _documentMessage(
          id: 99,
          localId: 9099,
          caption: 'plain foreign caption',
          remoteId: 'remote-foreign',
          uniqueId: 'unique-foreign',
        ),
      ];
      final harness = _Harness.make((request) {
        if (request['@type'] != 'getChatHistory') return const [];
        final from = request['from_message_id'] as int;
        if (from == 0) {
          return [
            {'@type': 'messages', 'messages': page1},
          ];
        }
        if (from == 101) {
          return [
            {'@type': 'messages', 'messages': page2},
          ];
        }
        return const [];
      });
      addTearDown(harness.dispose);

      final refs = await harness.gateway.listPartRefs(_uploadId);

      expect(refs.map((ref) => ref.partNumber), [1, 2, 3]);
      expect(refs.map((ref) => ref.remoteFileId),
          ['remote-150', 'remote-199', 'remote-part-3']);
      expect(refs.map((ref) => ref.messageId), [150, 199, 100]);
      final history = harness.transport.requestsOfType('getChatHistory');
      expect(history, hasLength(2));
      expect(history[0]['from_message_id'], 0);
      expect(history[0]['limit'], 100);
      expect(history[0]['only_local'], isFalse);
      expect(history[1]['from_message_id'], 101);
    });

    test('listPartRefs stops after finding every part of the upload', () async {
      final messages = [
        _documentMessage(
          id: 300,
          localId: 9300,
          caption: _captionFor(1),
          remoteId: 'remote-part-1',
        ),
        _documentMessage(
          id: 299,
          localId: 9299,
          caption: _captionFor(2),
          remoteId: 'remote-part-2',
        ),
        _documentMessage(
          id: 298,
          localId: 9298,
          caption: _captionFor(3),
          remoteId: 'remote-part-3',
        ),
        for (var id = 297; id >= 200; id--) _historyEntry(id),
      ];
      final harness = _Harness.make((request) {
        if (request['@type'] != 'getChatHistory') return const [];
        if (request['from_message_id'] as int != 0) return const [];
        return [
          {'@type': 'messages', 'messages': messages},
        ];
      });
      addTearDown(harness.dispose);

      final refs = await harness.gateway.listPartRefs(_uploadId);

      expect(refs.map((ref) => ref.partNumber), [1, 2, 3]);
      expect(harness.transport.requestsOfType('getChatHistory'), hasLength(1));
    });

    test('downloadRange getRemoteFile timeout fails without hanging', () async {
      final harness = _Harness.make(
        (_) => const [],
        requestTimeout: const Duration(milliseconds: 30),
      );
      addTearDown(harness.dispose);

      await expectLater(
        harness.gateway.downloadRange('remote-missing', 0, 3),
        throwsA(
          isA<GatewayFailure>().having(
            (error) => error.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
    });

    test('downloadRange wait survives a lost prefix-size response', () async {
      final harness = _Harness.make(
        (request) {
          switch (request['@type']) {
            case 'getRemoteFile':
              return [_file(id: 77, remoteId: 'remote-9', size: 5)];
            case 'downloadFile':
              return [_file(id: 77, size: 5, downloadingActive: true)];
            case 'cancelDownloadFile':
              return [_file(id: 77, size: 5)];
            default:
              return const [];
          }
        },
        requestTimeout: const Duration(milliseconds: 20),
        downloadTimeout: const Duration(milliseconds: 100),
      );
      addTearDown(harness.dispose);

      await expectLater(
        harness.gateway.downloadRange('remote-9', 0, 3),
        throwsA(
          isA<GatewayFailure>().having(
            (error) => error.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
      expect(
        harness.transport.requestsOfType('cancelDownloadFile'),
        hasLength(1),
      );
    });
  });

  test('fetchTdlibChatHistory caps pages and messages', () async {
    final transport = _FakeTransport(responder: (request) {
      final from = request['from_message_id'] as int;
      final limit = request['limit'] as int;
      final start = from == 0 ? 1000 : from - 1;
      return [
        {
          '@type': 'messages',
          'messages': [
            for (var i = 0; i < limit; i++) _historyEntry(start - i),
          ],
        },
      ];
    });
    final router = UpdateRouter(
      const Stream<Map<String, dynamic>>.empty(),
      sender: (request) => transport.send(jsonEncode(request)),
    );
    transport.router = router;
    addTearDown(router.close);

    final messages = await fetchTdlibChatHistory(
      router: router,
      chatId: _chatId,
      pageLimit: 100,
      maxPages: 2,
      maxMessages: 150,
    );

    expect(messages, hasLength(150));
    final requests = transport.requestsOfType('getChatHistory');
    expect(requests, hasLength(2));
    expect(requests.map((request) => request['limit']), [100, 50]);
  });

  group('TdlibMetadataGateway', () {
    test('metadata round trip returns messages in posted order', () async {
      final stored = <Uint8List>[];
      final localIds = <int>[];
      final deleteRequests = <Map<String, dynamic>>[];
      final postedCaptions = <String>[];
      var nextLocalId = 500;
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'deleteMessages':
            deleteRequests.add(request);
            return [
              {'@type': 'ok'},
            ];
          case 'sendMessage':
            final path = _requestPath(request);
            final bytes = Uint8List.fromList(File(path).readAsBytesSync());
            postedCaptions.add(_requestCaption(request));
            stored.add(bytes);
            final localId = ++nextLocalId;
            localIds.add(localId);
            return [
              _documentMessage(
                id: 6000 + stored.length,
                localId: localId,
                caption: _requestCaption(request),
                fileName: p.basename(path),
                remoteId: 'meta-remote-${stored.length}',
                size: bytes.length,
              ),
            ];
          case 'getChatHistory':
            final from = request['from_message_id'] as int;
            if (from != 0) return const [];
            return [
              {
                '@type': 'messages',
                'messages': _metadataHistory(stored, localIds),
              },
            ];
          case 'downloadFile':
            final localId = request['file_id'] as int;
            final index = localIds.indexOf(localId);
            final bytes = stored[index];
            return [
              _file(
                id: localId,
                size: bytes.length,
                prefix: bytes.length,
                downloadingDone: true,
              ),
            ];
          case 'readFilePart':
            final localId = request['file_id'] as int;
            final bytes = stored[localIds.indexOf(localId)];
            final offset = request['offset'] as int;
            final count = request['count'] as int;
            return [_filePart(bytes.sublist(offset, offset + count))];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);
      final metadata = TdlibMetadataGateway(
        router: harness.router,
        vaultChatId: '$_chatId',
        tempDirectory: harness.tempDir,
        pollInterval: const Duration(milliseconds: 10),
      );

      await metadata.postMessage([1, 2, 3]);
      await metadata.postMessage([9, 8]);
      expect(postedCaptions, [orbitMetadataCaption, orbitMetadataCaption]);
      expect(harness.tempDir.listSync(), isEmpty);

      final loaded = await metadata.loadMessages();

      expect(loaded, [
        [1, 2, 3],
        [9, 8],
      ]);

      final refs = await metadata.loadStoredMessages();
      expect(refs.map((message) => message.id), ['6001', '6002']);
      await metadata.deleteMessages(['6001', '6002']);
      expect(deleteRequests, hasLength(1));
      expect(deleteRequests.single['chat_id'], _chatId);
      expect(deleteRequests.single['message_ids'], [6001, 6002]);
      expect(deleteRequests.single['revoke'], isTrue);
    });

    test('loadStoredMessages skips unrelated and oversized documents',
        () async {
      final downloads = <int>[];
      final files = <int, List<int>>{
        11: [1, 2, 3, 4],
        10: [5, 6],
        12: [7, 8, 9, 10, 11],
      };
      final history = [
        _documentMessage(
          id: 706,
          localId: 15,
          caption: '',
          fileName: 'notes.pdf',
          size: 1,
        ),
        _documentMessage(
          id: 705,
          localId: 14,
          caption: 'o1:garbage',
          fileName: 'orbit-part-x.bin',
          size: 1,
        ),
        _documentMessage(
          id: 704,
          localId: 13,
          caption: 'forwarded file',
          fileName: 'orbit-meta-other.bin',
          size: 1,
        ),
        _documentMessage(
          id: 703,
          localId: 12,
          caption: orbitMetadataCaption,
          fileName: 'orbit-meta-big.bin',
          size: 5,
        ),
        _documentMessage(
          id: 702,
          localId: 10,
          caption: '',
          fileName: 'orbit-meta-legacy.bin',
          size: 2,
        ),
        _documentMessage(
          id: 701,
          localId: 11,
          caption: orbitMetadataCaption,
          fileName: 'metadata.bin',
          size: 4,
        ),
      ];
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getChatHistory':
            if (request['from_message_id'] as int != 0) return const [];
            return [
              {'@type': 'messages', 'messages': history},
            ];
          case 'downloadFile':
            final localId = request['file_id'] as int;
            downloads.add(localId);
            final bytes = files[localId]!;
            return [
              _file(
                id: localId,
                size: bytes.length,
                prefix: bytes.length,
                downloadingDone: true,
              ),
            ];
          case 'readFilePart':
            final localId = request['file_id'] as int;
            final bytes = files[localId]!;
            final offset = request['offset'] as int;
            final count = request['count'] as int;
            return [_filePart(bytes.sublist(offset, offset + count))];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);
      final metadata = TdlibMetadataGateway(
        router: harness.router,
        vaultChatId: '$_chatId',
        tempDirectory: harness.tempDir,
        maxDocumentBytes: 4,
        pollInterval: const Duration(milliseconds: 10),
      );

      final loaded = await metadata.loadMessages();

      expect(loaded, [
        [1, 2, 3, 4],
        [5, 6],
      ]);
      expect(downloads, [11, 10]);
    });

    test('loadStoredMessages caps document count and aggregate bytes',
        () async {
      final downloads = <int>[];
      final files = <int, List<int>>{
        21: [1, 2, 3, 4],
        20: [5, 6, 7, 8],
        19: [9, 10, 11, 12],
      };
      final history = [
        for (var i = 0; i < 3; i++)
          _documentMessage(
            id: 720 - i,
            localId: 21 - i,
            caption: orbitMetadataCaption,
            fileName: 'orbit-meta-$i.bin',
            size: 4,
          ),
      ];
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getChatHistory':
            if (request['from_message_id'] as int != 0) return const [];
            return [
              {'@type': 'messages', 'messages': history},
            ];
          case 'downloadFile':
            final localId = request['file_id'] as int;
            downloads.add(localId);
            final bytes = files[localId]!;
            return [
              _file(
                id: localId,
                size: bytes.length,
                prefix: bytes.length,
                downloadingDone: true,
              ),
            ];
          case 'readFilePart':
            final localId = request['file_id'] as int;
            final bytes = files[localId]!;
            final offset = request['offset'] as int;
            final count = request['count'] as int;
            return [_filePart(bytes.sublist(offset, offset + count))];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);
      final metadata = TdlibMetadataGateway(
        router: harness.router,
        vaultChatId: '$_chatId',
        tempDirectory: harness.tempDir,
        maxDocumentCount: 2,
        maxTotalBytes: 6,
        pollInterval: const Duration(milliseconds: 10),
      );

      final loaded = await metadata.loadStoredMessages();

      expect(loaded.map((message) => message.id), ['720']);
      expect(loaded.single.bytes, [1, 2, 3, 4]);
      expect(downloads, [21]);
    });

    test('deleteMessages times out on a lost response', () async {
      final harness = _Harness.make(
        (_) => const [],
        requestTimeout: const Duration(milliseconds: 30),
      );
      addTearDown(harness.dispose);
      final metadata = TdlibMetadataGateway(
        router: harness.router,
        vaultChatId: '$_chatId',
        tempDirectory: harness.tempDir,
      );

      await expectLater(
        metadata.deleteMessages(['6001']),
        throwsA(
          isA<GatewayFailure>().having(
            (error) => error.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
    });

    test('deleteMessages batches requests at 100 ids', () async {
      final batches = <List<int>>[];
      final harness = _Harness.make((request) {
        if (request['@type'] == 'deleteMessages') {
          batches.add(List<int>.from(request['message_ids'] as List));
          return [
            {'@type': 'ok'},
          ];
        }
        return const [];
      });
      addTearDown(harness.dispose);
      final metadata = TdlibMetadataGateway(
        router: harness.router,
        vaultChatId: '$_chatId',
        tempDirectory: harness.tempDir,
      );

      await metadata.deleteMessages([for (var i = 1; i <= 250; i++) '$i']);
      expect(batches.map((b) => b.length).toList(), [100, 100, 50]);
    });
  });

  group('TdlibGateway reliability guards', () {
    test('deletePartRefs batches requests at 100 message ids', () async {
      final batches = <List<int>>[];
      final harness = _Harness.make((request) {
        if (request['@type'] == 'deleteMessages') {
          batches.add(List<int>.from(request['message_ids'] as List));
          return [
            {'@type': 'ok'},
          ];
        }
        return const [];
      });
      addTearDown(harness.dispose);

      await harness.gateway.deletePartRefs([
        for (var i = 1; i <= 250; i++) _partRef(chatId: '10', messageId: i),
      ]);
      expect(batches.map((b) => b.length).toList(), [100, 100, 50]);
    });

    test('readFilePart chunks large downloads into <= 2 MiB reads', () async {
      const totalSize = maxReadFilePartBytes + 123;
      final stored =
          Uint8List.fromList(List<int>.generate(totalSize, (i) => i % 251));
      final reads = <(int, int)>[];
      final harness = _Harness.make((request) {
        switch (request['@type']) {
          case 'getRemoteFile':
            return [_file(id: 88, remoteId: 'big-remote', size: totalSize)];
          case 'downloadFile':
            return [
              _file(
                id: 88,
                size: totalSize,
                prefix: totalSize,
                downloadingDone: true,
              ),
            ];
          case 'readFilePart':
            final offset = request['offset'] as int;
            final count = request['count'] as int;
            reads.add((offset, count));
            return [_filePart(stored.sublist(offset, offset + count))];
          default:
            return const [];
        }
      });
      addTearDown(harness.dispose);

      final bytes =
          await harness.gateway.downloadRange('big-remote', 0, totalSize);
      expect(bytes, stored);
      expect(reads, [
        (0, maxReadFilePartBytes),
        (maxReadFilePartBytes, 123),
      ]);
    });

    test('concurrent downloadRange refcounts cancelDownloadFile', () async {
      final stored = [10, 20, 30, 40, 50, 60];
      var readCount = 0;
      var cancelCount = 0;
      final transport = _FakeTransport();
      final router = UpdateRouter(
        const Stream<Map<String, dynamic>>.empty(),
        sender: (request) => transport.send(jsonEncode(request)),
      );
      transport.router = router;
      final pendingReads = <Map<String, dynamic>>[];
      transport.responder = (request) {
        switch (request['@type']) {
          case 'getRemoteFile':
            return [_file(id: 99, remoteId: 'shared-remote', size: 6)];
          case 'downloadFile':
            return [
              _file(id: 99, size: 6, prefix: 6, downloadingActive: true),
            ];
          case 'getFileDownloadedPrefixSize':
            return [
              {'@type': 'fileDownloadedPrefixSize', 'size': 3},
            ];
          case 'readFilePart':
            readCount++;
            pendingReads.add(request);
            return const [];
          case 'cancelDownloadFile':
            cancelCount++;
            return [
              {'@type': 'ok'},
            ];
          default:
            return const [];
        }
      };
      final tempDir = Directory.systemTemp.createTempSync('orbit-tdlib-ref-');
      addTearDown(() async {
        await router.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final gateway = TdlibGateway(
        router: router,
        vaultId: _vaultId,
        metadataKey: _key,
        tempDirectory: tempDir,
        blockInfoFor: _blockInfo,
        vaultChatId: '$_chatId',
        pollInterval: const Duration(milliseconds: 10),
      );

      final first = gateway.downloadRange('shared-remote', 0, 3);
      final second = gateway.downloadRange('shared-remote', 3, 3);
      for (var i = 0; i < 50 && readCount < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(readCount, 2);

      // Complete first read while second is still active: must not cancel yet.
      router.handleDecoded({
        ..._filePart(stored.sublist(0, 3)),
        '@extra': pendingReads[0]['@extra'],
      });
      expect(await first, [10, 20, 30]);
      expect(cancelCount, 0);

      // Complete second read: refcount drops to 0 and cancels once.
      router.handleDecoded({
        ..._filePart(stored.sublist(3, 6)),
        '@extra': pendingReads[1]['@extra'],
      });
      expect(await second, [40, 50, 60]);
      expect(cancelCount, 1);
    });

    test('listVaultChannelCandidates stops at maxPages', () async {
      var pagesRequested = 0;
      final harness = _Harness.make((request) {
        if (request['@type'] == 'getChats') {
          pagesRequested++;
          return [
            {
              '@type': 'chats',
              'chat_ids': [1000 + pagesRequested],
            },
          ];
        }
        if (request['@type'] == 'getChat') {
          final id = request['chat_id'] as int;
          return [
            {
              '@type': 'chat',
              'id': id,
              'title': 'Orbit Vault',
              'type': {
                '@type': 'chatTypeSupergroup',
                'is_channel': true,
              },
              'positions': [
                {
                  '@type': 'chatPosition',
                  'list': {'@type': 'chatListMain'},
                  'order': 10000 - id,
                },
              ],
            },
          ];
        }
        return const [];
      });
      addTearDown(harness.dispose);

      final result = await harness.gateway.listVaultChannelCandidates(
        pageLimit: 1,
        maxPages: 3,
      );
      expect(pagesRequested, 3);
      expect(result, ['1001', '1002', '1003']);
    });

    test('downloadRange decodes TransferableTypedData, Uint8List, and base64',
        () async {
      final rawBytes = Uint8List.fromList([1, 2, 3, 4, 5]);
      final paddedBase64 = base64Encode(rawBytes);
      expect(paddedBase64, endsWith('='));
      final unpaddedBase64 = paddedBase64.replaceAll('=', '');
      final cases = <(String, Object)>[
        ('transferable', TransferableTypedData.fromList([rawBytes])),
        ('uint8list', rawBytes),
        ('base64-padded', paddedBase64),
        ('base64-unpadded', unpaddedBase64),
      ];
      for (final (label, data) in cases) {
        final harness = _Harness.make((request) {
          switch (request['@type']) {
            case 'getRemoteFile':
              return [_file(id: 91, remoteId: label, size: rawBytes.length)];
            case 'downloadFile':
              return [
                _file(
                  id: 91,
                  size: rawBytes.length,
                  prefix: rawBytes.length,
                  downloadingDone: true,
                ),
              ];
            case 'readFilePart':
              return [
                {'@type': 'filePart', 'data': data},
              ];
            default:
              return const [];
          }
        });
        addTearDown(harness.dispose);
        final result = await harness.gateway.downloadRange(
          label,
          0,
          rawBytes.length,
        );
        expect(result, rawBytes, reason: label);
      }
    });

    test('downloadRange wakes immediately on updateFile instead of polling',
        () async {
      final stored = [11, 22, 33, 44];
      final transport = _FakeTransport(responder: (request) {
        switch (request['@type']) {
          case 'getRemoteFile':
            return [_file(id: 55, remoteId: 'fast-wake', size: 4)];
          case 'downloadFile':
            return [_file(id: 55, size: 4, downloadingActive: true)];
          case 'getFileDownloadedPrefixSize':
            return [
              {'@type': 'fileDownloadedPrefixSize', 'size': 0},
            ];
          case 'readFilePart':
            return [_filePart(stored)];
          case 'cancelDownloadFile':
            return [
              {'@type': 'ok'}
            ];
          default:
            return const [];
        }
      });
      final router = UpdateRouter(
        const Stream<Map<String, dynamic>>.empty(),
        sender: (request) => transport.send(jsonEncode(request)),
      );
      transport.router = router;
      final tempDir = Directory.systemTemp.createTempSync('orbit-tdlib-wake-');
      addTearDown(() async {
        await router.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final gateway = TdlibGateway(
        router: router,
        vaultId: _vaultId,
        metadataKey: _key,
        tempDirectory: tempDir,
        blockInfoFor: _blockInfo,
        vaultChatId: '$_chatId',
        // Deliberately huge poll interval so passing fast proves event wake.
        pollInterval: const Duration(seconds: 2),
        downloadTimeout: const Duration(seconds: 5),
      );

      final stopwatch = Stopwatch()..start();
      final downloadFuture = gateway.downloadRange('fast-wake', 0, 4);
      Timer(const Duration(milliseconds: 15), () {
        router.handleDecoded(
          _updateFile(
            _file(
              id: 55,
              size: 4,
              downloadOffset: 0,
              prefix: 4,
              downloadingActive: true,
            ),
          ),
        );
      });
      final bytes = await downloadFuture;
      stopwatch.stop();
      expect(bytes, stored);
      expect(stopwatch.elapsed, lessThan(const Duration(milliseconds: 500)));
      expect(
        transport.requestsOfType('getFileDownloadedPrefixSize'),
        hasLength(1),
      );
    });

    test('downloadRange extends deadline while prefix makes forward progress',
        () async {
      final stored = [10, 20, 30, 40];
      final transport = _FakeTransport(responder: (request) {
        switch (request['@type']) {
          case 'getRemoteFile':
            return [_file(id: 66, remoteId: 'slow-progress', size: 4)];
          case 'downloadFile':
            return [
              _file(
                id: 66,
                size: 4,
                downloadOffset: 0,
                prefix: 0,
                downloadingActive: true,
              ),
            ];
          case 'getFileDownloadedPrefixSize':
            return [
              {'@type': 'fileDownloadedPrefixSize', 'size': 0},
            ];
          case 'readFilePart':
            return [_filePart(stored)];
          case 'cancelDownloadFile':
            return [
              {'@type': 'ok'},
            ];
          default:
            return const [];
        }
      });
      final router = UpdateRouter(
        const Stream<Map<String, dynamic>>.empty(),
        sender: (request) => transport.send(jsonEncode(request)),
      );
      transport.router = router;
      final tempDir = Directory.systemTemp.createTempSync('orbit-tdlib-prog-');
      addTearDown(() async {
        await router.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final gateway = TdlibGateway(
        router: router,
        vaultId: _vaultId,
        metadataKey: _key,
        tempDirectory: tempDir,
        blockInfoFor: _blockInfo,
        vaultChatId: '$_chatId',
        pollInterval: const Duration(milliseconds: 20),
        downloadTimeout: const Duration(milliseconds: 120),
      );

      final sw = Stopwatch()..start();
      final downloadFuture = gateway.downloadRange('slow-progress', 0, 4);
      final timers = <Timer>[
        for (var step = 1; step <= 4; step++)
          Timer(Duration(milliseconds: step * 65), () {
            router.handleDecoded(
              _updateFile(
                _file(
                  id: 66,
                  size: 4,
                  downloadOffset: 0,
                  prefix: step,
                  downloadingActive: true,
                ),
              ),
            );
          }),
      ];
      addTearDown(() {
        for (final timer in timers) {
          timer.cancel();
        }
      });

      final bytes = await downloadFuture;
      sw.stop();
      expect(bytes, stored);
      expect(sw.elapsed, greaterThan(const Duration(milliseconds: 180)));
    });

    test(
        'displaced concurrent download re-issues downloadFile once and recovers',
        () async {
      final stored = [0, 1, 2, 3, 4, 5, 6, 7];
      final downloadOffsets = <int>[];
      var readCount = 0;
      var secondFinished = false;
      final pendingReads = <Map<String, dynamic>>[];
      final transport = _FakeTransport();
      final router = UpdateRouter(
        const Stream<Map<String, dynamic>>.empty(),
        sender: (request) => transport.send(jsonEncode(request)),
      );
      transport.router = router;
      transport.responder = (request) {
        switch (request['@type']) {
          case 'getRemoteFile':
            return [_file(id: 71, remoteId: 'displaced-remote', size: 8)];
          case 'downloadFile':
            final offset = request['offset'] as int;
            downloadOffsets.add(offset);
            final reissuedFirst = offset == 0 && secondFinished;
            return [
              _file(
                id: 71,
                size: 8,
                downloadOffset: offset,
                prefix: reissuedFirst ? 4 : (offset == 4 ? 4 : 0),
                downloadingActive: true,
              ),
            ];
          case 'getFileDownloadedPrefixSize':
            final offset = request['offset'] as int;
            final size = offset == 4
                ? 4
                : (secondFinished &&
                        downloadOffsets.where((o) => o == 0).length >= 2
                    ? 4
                    : 0);
            return [
              {'@type': 'fileDownloadedPrefixSize', 'size': size},
            ];
          case 'readFilePart':
            readCount++;
            pendingReads.add(request);
            return const [];
          case 'cancelDownloadFile':
            return [
              {'@type': 'ok'},
            ];
          default:
            return const [];
        }
      };
      final tempDir = Directory.systemTemp.createTempSync('orbit-tdlib-disp-');
      addTearDown(() async {
        await router.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final gateway = TdlibGateway(
        router: router,
        vaultId: _vaultId,
        metadataKey: _key,
        tempDirectory: tempDir,
        blockInfoFor: _blockInfo,
        vaultChatId: '$_chatId',
        pollInterval: const Duration(milliseconds: 10),
        downloadTimeout: const Duration(milliseconds: 250),
      );

      final first = gateway.downloadRange('displaced-remote', 0, 4);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final second = gateway.downloadRange('displaced-remote', 4, 4);
      for (var i = 0; i < 50 && readCount < 1; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(readCount, 1);
      // Let first observe concurrency before second completes.
      await Future<void>.delayed(const Duration(milliseconds: 25));

      secondFinished = true;
      router.handleDecoded({
        ..._filePart(stored.sublist(4, 8)),
        '@extra': pendingReads[0]['@extra'],
      });
      expect(await second, [4, 5, 6, 7]);

      for (var i = 0; i < 50 && readCount < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(readCount, 2);
      router.handleDecoded({
        ..._filePart(stored.sublist(0, 4)),
        '@extra': pendingReads[1]['@extra'],
      });
      expect(await first, [0, 1, 2, 3]);
      expect(downloadOffsets.where((o) => o == 0), hasLength(2));
      expect(downloadOffsets.where((o) => o == 4), hasLength(1));
    });
  });
}

Map<String, dynamic> _historyEntry(int id) {
  var caption = 'plain caption $id';
  if (id == 199) caption = _captionFor(2);
  if (id == 150) caption = _captionFor(1);
  if (id == 180) caption = _captionFor(1, uploadId: _otherUploadId);
  if (id == 170) caption = 'o1:garbage';
  return _documentMessage(
    id: id,
    localId: 9000 + id,
    caption: caption,
    remoteId: 'remote-$id',
    uniqueId: 'unique-$id',
  );
}

List<Map<String, dynamic>> _metadataHistory(
  List<Uint8List> stored,
  List<int> localIds,
) {
  final foreignPart = _documentMessage(
    id: 9999,
    localId: 4242,
    caption: _captionFor(1),
    remoteId: 'part-remote',
    size: 99,
  );
  return [
    foreignPart,
    for (var i = stored.length - 1; i >= 0; i--)
      _documentMessage(
        id: 6001 + i,
        localId: localIds[i],
        caption: '',
        fileName: 'orbit-meta-legacy-${i + 1}.bin',
        remoteId: 'meta-remote-${i + 1}',
        size: stored[i].length,
      ),
  ];
}
