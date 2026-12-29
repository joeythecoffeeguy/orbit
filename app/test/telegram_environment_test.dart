import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/core_models/models.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/telegram_gateway/gateway.dart';
import 'package:orbit/telegram_gateway/local_gateway.dart';
import 'package:orbit/telegram_gateway/metadata_gateway_tdlib.dart';
import 'package:orbit/telegram_gateway/tdlib_gateway.dart';
import 'package:orbit/telegram_gateway/tdlib_transport.dart';
import 'package:orbit/vault/local_metadata_gateway.dart';
import 'package:orbit/vault/metadata_sync.dart';
import 'package:orbit/vault/recovery_phrase.dart';
import 'package:orbit/vault/resilient_channel.dart';
import 'package:orbit/vault/secret_store.dart';
import 'package:orbit/vault/vault_environment.dart';
import 'package:path/path.dart' as p;

import 'sqlcipher_host.dart';

class _FakeTelegramGateway implements TelegramGateway {
  _FakeTelegramGateway({
    this.createError,
    this.createdChatId = '888',
  });

  final Object? createError;
  final String createdChatId;
  var createCalls = 0;

  @override
  Future<String> createVaultChannel() async {
    createCalls++;
    final error = createError;
    if (error != null) throw error;
    return createdChatId;
  }

  @override
  Future<PartRef> sendPart(
    String uploadId,
    int partNumber,
    int partCount,
    List<int> bytes,
  ) =>
      throw UnimplementedError();

  @override
  Future<Uint8List> downloadRange(
    String remoteFileId,
    int offset,
    int limit,
  ) =>
      throw UnimplementedError();

  @override
  Future<int> captionLengthMax() async => 1024;

  @override
  Future<List<PartRef>> listPartRefs(String uploadId) async => const [];
}

({int blockSize, int blockCount}) _blockInfo({
  required int partNumber,
  required int partCount,
  required int partSize,
}) =>
    (blockSize: 262144, blockCount: 1);

void main() {
  ensureHostSqlCipherForTests();

  Future<Directory> tempSupport() async {
    final support = await Directory.systemTemp.createTemp('orbit-tg-env-');
    addTearDown(() {
      if (support.existsSync()) support.deleteSync(recursive: true);
    });
    return support;
  }

  VaultSession session() =>
      VaultSession.fromMasterKey(generateMasterKey(random: Random(7)));

  test('telegram backend opens tdlib gateways with the stored chat id',
      () async {
    final support = await tempSupport();
    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      chatId: '777',
      backend: vaultBackendTelegram,
    );
    final vaultSession = session();
    String? openerChatId;
    String? metadataChatId;
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));

    final env = await VaultEnvironment.open(
      support: support,
      session: vaultSession,
      credentialStore: store,
      telegramEnvironmentOpener: ({
        required support,
        required session,
        required root,
        required credentials,
        required chatId,
      }) async {
        openerChatId = chatId;
        expect(credentials.apiId, 4242);
        late final UpdateRouter router;
        router = UpdateRouter(
          const Stream<Map<String, dynamic>>.empty(),
          sender: (request) {
            if (request['@type'] == 'getChatHistory') {
              router.handleDecoded({
                '@type': 'messages',
                'messages': const <Object>[],
                '@extra': request['@extra'],
              });
            }
          },
        );
        final temp = Directory(p.join(root.path, 'tmp'))
          ..createSync(recursive: true);
        return TelegramGatewayBundle(
          gateway: TdlibGateway(
            router: router,
            vaultId: session.vaultId,
            metadataKey: key,
            tempDirectory: temp,
            blockInfoFor: _blockInfo,
            vaultChatId: chatId,
          ),
          buildMetadata: (resolvedChatId) {
            metadataChatId = resolvedChatId;
            return TdlibMetadataGateway(
              router: router,
              vaultChatId: resolvedChatId,
              tempDirectory: temp,
            );
          },
          onClose: router.close,
        );
      },
    );
    addTearDown(env.close);

    expect(env.gateway, isA<TdlibGateway>());
    expect(env.metadata, isA<TdlibMetadataGateway>());
    expect(openerChatId, '777');
    expect(metadataChatId, '777');
  }, skip: hostSqlCipherSkipReason);

  test('no telegram backend keeps the local gateways', () async {
    final support = await tempSupport();
    final store = InMemoryTelegramCredentialStore();
    var openerCalled = false;

    final env = await VaultEnvironment.open(
      support: support,
      session: session(),
      credentialStore: store,
      telegramEnvironmentOpener: ({
        required support,
        required session,
        required root,
        required credentials,
        required chatId,
      }) async {
        openerCalled = true;
        throw StateError('telegram opener must not run for the local path');
      },
    );
    addTearDown(env.close);

    expect(env.gateway, isA<LocalGateway>());
    expect(env.metadata, isA<LocalMetadataGateway>());
    expect(openerCalled, isFalse);
  }, skip: hostSqlCipherSkipReason);

  test('a missing chat id is provisioned and persisted before metadata',
      () async {
    final support = await tempSupport();
    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      backend: vaultBackendTelegram,
    );
    final gateway = _FakeTelegramGateway();
    String? metadataChatId;

    final env = await VaultEnvironment.open(
      support: support,
      session: session(),
      credentialStore: store,
      intent: VaultOpenIntent.createNew,
      telegramEnvironmentOpener: ({
        required support,
        required session,
        required root,
        required credentials,
        required chatId,
      }) async {
        expect(chatId, isNull);
        return TelegramGatewayBundle(
          gateway: gateway,
          buildMetadata: (resolvedChatId) {
            metadataChatId = resolvedChatId;
            return InMemoryMetadataGateway();
          },
        );
      },
    );
    addTearDown(env.close);

    expect(gateway.createCalls, 1);
    expect(metadataChatId, '888');
    expect(await store.readChatId(), '888');
  }, skip: hostSqlCipherSkipReason);

  test('provisioning failure propagates and persists no chat id', () async {
    final support = await tempSupport();
    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      backend: vaultBackendTelegram,
    );
    final gateway = _FakeTelegramGateway(
      createError: const GatewayFailure('provisioning failed'),
    );

    await expectLater(
      VaultEnvironment.open(
        support: support,
        session: session(),
        credentialStore: store,
        intent: VaultOpenIntent.createNew,
        telegramEnvironmentOpener: ({
          required support,
          required session,
          required root,
          required credentials,
          required chatId,
        }) async =>
            TelegramGatewayBundle(
          gateway: gateway,
          buildMetadata: (_) => InMemoryMetadataGateway(),
        ),
      ),
      throwsA(isA<GatewayFailure>()),
    );
    expect(await store.readChatId(), isNull);
  }, skip: hostSqlCipherSkipReason);

  test(
      'restore intent with no stored chat id throws not found, never provisions',
      () async {
    final support = await tempSupport();
    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      backend: vaultBackendTelegram,
    );
    final gateway = _FakeTelegramGateway();

    await expectLater(
      VaultEnvironment.open(
        support: support,
        session: session(),
        credentialStore: store,
        intent: VaultOpenIntent.restoreFromPhrase,
        telegramEnvironmentOpener: ({
          required support,
          required session,
          required root,
          required credentials,
          required chatId,
        }) async =>
            TelegramGatewayBundle(
          gateway: gateway,
          buildMetadata: (_) => InMemoryMetadataGateway(),
        ),
      ),
      throwsA(
        isA<VaultNotFoundException>().having(
          (error) => error.backend,
          'backend',
          vaultBackendTelegram,
        ),
      ),
    );
    expect(gateway.createCalls, 0);
    expect(await store.readChatId(), isNull);
  }, skip: hostSqlCipherSkipReason);

  test('reopen intent with no matching channel throws not found', () async {
    final support = await tempSupport();
    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      backend: vaultBackendTelegram,
    );
    final gateway = _FakeTelegramGateway();

    await expectLater(
      VaultEnvironment.open(
        support: support,
        session: session(),
        credentialStore: store,
        intent: VaultOpenIntent.reopen,
        telegramEnvironmentOpener: ({
          required support,
          required session,
          required root,
          required credentials,
          required chatId,
        }) async =>
            TelegramGatewayBundle(
          gateway: gateway,
          buildMetadata: (_) => InMemoryMetadataGateway(),
        ),
      ),
      throwsA(isA<VaultNotFoundException>()),
    );
    expect(gateway.createCalls, 0);
  }, skip: hostSqlCipherSkipReason);

  Future<void> saveResilientSetting(
    Directory support,
    VaultSession session,
  ) async {
    final root = Directory(p.join(support.path, 'orbit', session.vaultId))
      ..createSync(recursive: true);
    final db = OrbitDatabase.at(
      File(p.join(root.path, 'orbit.sqlite')),
      databaseKeyHex: databaseKeyFor(session.masterKey),
    );
    try {
      await ResilientModeStore(db).save(true);
    } finally {
      await db.close();
    }
  }

  test('resilient mode binds a new parity channel when enabled', () async {
    final support = await tempSupport();
    final vaultSession = session();
    await saveResilientSetting(support, vaultSession);
    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      chatId: '777',
      backend: vaultBackendTelegram,
    );
    final primary = _FakeTelegramGateway();
    final parity = _FakeTelegramGateway(createdChatId: '999');
    final metadataByChat = <String, InMemoryMetadataGateway>{};
    InMemoryMetadataGateway metadataFor(String chatId) =>
        metadataByChat.putIfAbsent(chatId, InMemoryMetadataGateway.new);

    final env = await VaultEnvironment.open(
      support: support,
      session: vaultSession,
      credentialStore: store,
      telegramEnvironmentOpener: ({
        required support,
        required session,
        required root,
        required credentials,
        required chatId,
      }) async =>
          TelegramGatewayBundle(
        gateway: primary,
        parityGateway: parity,
        buildMetadata: metadataFor,
      ),
    );
    addTearDown(env.close);

    expect(env.gateway, same(primary));
    expect(env.parityGateway, same(parity));
    expect(parity.createCalls, 1);
    expect(await store.readParityChatId(), '999');
    final messages = await metadataFor('999').loadMessages();
    expect(messages, hasLength(1));
    expect(
      tryOpenParityBinding(
        messages.single,
        vaultSession.metadataKey,
        vaultId: vaultSession.vaultId,
        primaryChatId: '777',
        parityChatId: '999',
      ),
      isNotNull,
    );
    expect(
      tryOpenParityBinding(
        messages.single,
        vaultSession.metadataKey,
        vaultId: vaultSession.vaultId,
        primaryChatId: '778',
        parityChatId: '999',
      ),
      isNull,
    );
  }, skip: hostSqlCipherSkipReason);

  test('resilient mode off leaves parity gateway null and creates nothing',
      () async {
    final support = await tempSupport();
    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      chatId: '777',
      backend: vaultBackendTelegram,
    );
    final primary = _FakeTelegramGateway();
    final parity = _FakeTelegramGateway(createdChatId: '999');
    final metadataByChat = <String, InMemoryMetadataGateway>{};
    InMemoryMetadataGateway metadataFor(String chatId) =>
        metadataByChat.putIfAbsent(chatId, InMemoryMetadataGateway.new);

    final env = await VaultEnvironment.open(
      support: support,
      session: session(),
      credentialStore: store,
      telegramEnvironmentOpener: ({
        required support,
        required session,
        required root,
        required credentials,
        required chatId,
      }) async =>
          TelegramGatewayBundle(
        gateway: primary,
        parityGateway: parity,
        buildMetadata: metadataFor,
      ),
    );
    addTearDown(env.close);

    expect(env.parityGateway, isNull);
    expect(parity.createCalls, 0);
    expect(await store.readParityChatId(), isNull);
  }, skip: hostSqlCipherSkipReason);

  test('resilient mode rejects a stored parity channel without a binding',
      () async {
    final support = await tempSupport();
    final vaultSession = session();
    await saveResilientSetting(support, vaultSession);
    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      chatId: '777',
      backend: vaultBackendTelegram,
    );
    await store.saveParityChatId('999');
    final primary = _FakeTelegramGateway();
    final parity = _FakeTelegramGateway(
      createError: const GatewayFailure('channel creation failed'),
      createdChatId: '999',
    );
    final metadataByChat = <String, InMemoryMetadataGateway>{};
    InMemoryMetadataGateway metadataFor(String chatId) =>
        metadataByChat.putIfAbsent(chatId, InMemoryMetadataGateway.new);
    await metadataFor('999').postMessage(const [1, 2, 3]);

    final env = await VaultEnvironment.open(
      support: support,
      session: vaultSession,
      credentialStore: store,
      telegramEnvironmentOpener: ({
        required support,
        required session,
        required root,
        required credentials,
        required chatId,
      }) async =>
          TelegramGatewayBundle(
        gateway: primary,
        parityGateway: parity,
        buildMetadata: metadataFor,
      ),
    );
    addTearDown(env.close);

    expect(env.gateway, same(primary));
    expect(env.parityGateway, isNull);
    expect(parity.createCalls, 1);
  }, skip: hostSqlCipherSkipReason);

  test('resilient mode reuses a stored parity channel with a valid binding',
      () async {
    final support = await tempSupport();
    final vaultSession = session();
    await saveResilientSetting(support, vaultSession);
    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      chatId: '777',
      backend: vaultBackendTelegram,
    );
    await store.saveParityChatId('999');
    final primary = _FakeTelegramGateway();
    final parity = _FakeTelegramGateway(
      createError: const GatewayFailure('must not create a channel'),
      createdChatId: '999',
    );
    final metadataByChat = <String, InMemoryMetadataGateway>{};
    InMemoryMetadataGateway metadataFor(String chatId) =>
        metadataByChat.putIfAbsent(chatId, InMemoryMetadataGateway.new);
    await metadataFor('999').postMessage(
      await sealParityBinding(
        metadataKey: vaultSession.metadataKey,
        vaultId: vaultSession.vaultId,
        primaryChatId: '777',
        parityChatId: '999',
      ),
    );

    final env = await VaultEnvironment.open(
      support: support,
      session: vaultSession,
      credentialStore: store,
      telegramEnvironmentOpener: ({
        required support,
        required session,
        required root,
        required credentials,
        required chatId,
      }) async =>
          TelegramGatewayBundle(
        gateway: primary,
        parityGateway: parity,
        buildMetadata: metadataFor,
      ),
    );
    addTearDown(env.close);

    expect(env.parityGateway, same(parity));
    expect(parity.createCalls, 0);
    expect(await store.readParityChatId(), '999');
  }, skip: hostSqlCipherSkipReason);

  test(
      'reopening a telegram vault with local nodes skips a failing remote probe',
      () async {
    final support = await tempSupport();
    final vaultSession = session();
    final root = Directory(p.join(support.path, 'orbit', vaultSession.vaultId))
      ..createSync(recursive: true);
    final db = OrbitDatabase.at(
      File(p.join(root.path, 'orbit.sqlite')),
      databaseKeyHex: databaseKeyFor(vaultSession.masterKey),
    );
    const clock = HybridClock(
      physicalMillis: 1700000000000,
      counter: 1,
      deviceId: 'env-test',
    );
    await db.saveNodeAndVersion(
      OrbitNode(
        id: 'local-node',
        parentId: null,
        name: 'clip.mp4',
        kind: NodeKind.fileNode,
        createdClock: clock,
        updatedClock: clock,
      ),
      FileVersion(
        id: 'version-local',
        nodeId: 'local-node',
        size: 128,
        blockSize: 262144,
        partBlockCount: 128,
        totalBlocks: 1,
        wrappedFileKey: Uint8List(32),
        dedupHash: 'dedup',
        createdClock: clock,
      ),
      const [
        PartRef(
          versionId: 'version-local',
          partNumber: 1,
          chatId: '777',
          messageId: 50,
          remoteFileId: 'remote-clip',
          remoteUniqueId: 'unique-clip',
          offset: 0,
          size: 156,
          blockCount: 1,
        ),
      ],
    );
    expect(await db.hasAnyNodes(), isTrue);
    await db.close();

    final store = InMemoryTelegramCredentialStore();
    await store.saveCredentials(
      apiId: 4242,
      apiHash: 'hash',
      chatId: '777',
      backend: vaultBackendTelegram,
    );
    final gateway = _FakeTelegramGateway();
    final failingMetadata = _FailingMetadataGateway();

    final env = await VaultEnvironment.open(
      support: support,
      session: vaultSession,
      credentialStore: store,
      intent: VaultOpenIntent.reopen,
      telegramEnvironmentOpener: ({
        required support,
        required session,
        required root,
        required credentials,
        required chatId,
      }) async =>
          TelegramGatewayBundle(
        gateway: gateway,
        buildMetadata: (_) => failingMetadata,
      ),
    );
    addTearDown(env.close);

    expect(env.gateway, same(gateway));
    expect(gateway.createCalls, 0);
    expect(failingMetadata.loadCalls, 0);
  }, skip: hostSqlCipherSkipReason);
}

class _FailingMetadataGateway implements MetadataGateway {
  var loadCalls = 0;

  @override
  Future<void> postMessage(List<int> bytes) async {}

  @override
  Future<List<Uint8List>> loadMessages() async {
    loadCalls++;
    throw const GatewayFailure('metadata unavailable');
  }
}
