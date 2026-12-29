import 'dart:io';

import 'package:path/path.dart' as p;

import '../db/database.dart';
import '../telegram_gateway/gateway.dart';
import '../telegram_gateway/local_gateway.dart';
import '../telegram_gateway/tdlib_gateway.dart';
import 'local_metadata_gateway.dart';
import 'metadata_sync.dart';
import 'resilient_channel.dart';
import 'secret_store.dart';

/// Gateways opened for a telegram-backed vault. [buildMetadata] runs once
/// the chat id is known, after provisioning when needed, so both gateways
/// share the transport the opener built. [onClose] releases that transport.
class TelegramGatewayBundle {
  const TelegramGatewayBundle({
    required this.gateway,
    required this.buildMetadata,
    this.onClose,
    this.parityGateway,
  });

  final TelegramGateway gateway;
  final MetadataGateway Function(String chatId) buildMetadata;
  final Future<void> Function()? onClose;

  /// Separate gateway for Resilient mode parity shards, when available.
  final TelegramGateway? parityGateway;
}

class VaultNotFoundException implements Exception {
  const VaultNotFoundException({required this.backend});

  final String backend;

  @override
  String toString() => 'VaultNotFoundException: no vault found for $backend';
}

enum _CandidateProbe { matchesWithContent, authenticatesEmpty, noMatch }

/// Opens the telegram gateways for [VaultEnvironment.open]. Tests inject
/// fakes. [chatId] is the stored vault channel, or null before provisioning.
typedef TelegramEnvironmentOpener = Future<TelegramGatewayBundle> Function({
  required Directory support,
  required VaultSession session,
  required Directory root,
  required TelegramAppCredentials credentials,
  required String? chatId,
});

/// Everything scoped to one vault on this install.
///
/// The phrase derives the vault id, so two phrases never share a database or
/// a local gateway directory. Opening happens only after a session exists,
/// including a session created by onboarding in the same process.
class VaultEnvironment {
  VaultEnvironment._({
    required this.session,
    required this.root,
    required this.db,
    required this.gateway,
    required this.metadata,
    this.parityGateway,
    Future<void> Function()? onClose,
  }) : _onClose = onClose;

  final VaultSession session;
  final Directory root;
  final OrbitDatabase db;
  final TelegramGateway gateway;
  final MetadataGateway metadata;

  /// Parity gateway when Resilient mode is enabled and its binding is valid.
  final TelegramGateway? parityGateway;
  final Future<void> Function()? _onClose;

  /// Opens the local environment by default. When [credentialStore] records
  /// the telegram backend with saved credentials and a
  /// [telegramEnvironmentOpener] is supplied, the telegram gateways open
  /// instead. Existing vault channels are tried by decrypting their
  /// metadata, stored chat id first. Provisioning a new channel happens
  /// only for [VaultOpenIntent.createNew]. A phrase restore that finds no
  /// vault data, and a reopen with no qualifying channel, throw
  /// [VaultNotFoundException] instead of opening an empty vault. Any
  /// failure closes the database and propagates, so the caller shows its
  /// failure screen with a retry.
  static Future<VaultEnvironment> open({
    required Directory support,
    required VaultSession session,
    TelegramCredentialStore? credentialStore,
    TelegramEnvironmentOpener? telegramEnvironmentOpener,
    VaultOpenIntent intent = VaultOpenIntent.reopen,
  }) async {
    final root = Directory(
      p.join(support.path, 'orbit', session.vaultId),
    );
    await root.create(recursive: true);
    final db = OrbitDatabase.at(
      File(p.join(root.path, 'orbit.sqlite')),
      databaseKeyHex: databaseKeyFor(session.masterKey),
    );
    TelegramGatewayBundle? bundle;
    try {
      final TelegramGateway gateway;
      final MetadataGateway metadata;
      TelegramGateway? parityGateway;
      String? chatId;
      final credentials = await _telegramCredentials(
        credentialStore,
        telegramEnvironmentOpener,
      );
      if (credentials != null) {
        final store = credentialStore!;
        final storedChatId = await store.readChatId();
        bundle = await telegramEnvironmentOpener!(
          support: support,
          session: session,
          root: root,
          credentials: credentials,
          chatId: storedChatId,
        );
        gateway = bundle.gateway;
        final resolved = await _resolveVaultChannel(
          bundle: bundle,
          session: session,
          store: store,
          db: db,
          storedChatId: storedChatId,
          intent: intent,
        );
        chatId = resolved.chatId;
        metadata = resolved.metadata;
      } else {
        if (credentialStore != null) {
          await credentialStore.clearPendingRestore();
        }
        gateway = await LocalGateway.open(root);
        metadata = LocalMetadataGateway(root);
      }
      // A local-to-Telegram migration sets this flag before switching stored
      // credentials. Replaying restoreInto swaps local part refs for the
      // Telegram refs even when the process died before the clean reopen.
      final pendingRestore = credentials != null &&
          intent == VaultOpenIntent.reopen &&
          await credentialStore!.readPendingRestore();
      if (intent == VaultOpenIntent.restoreFromPhrase || pendingRestore) {
        final restored = await MetadataSync(
          gateway: metadata,
          metadataKey: session.metadataKey,
          snapshotKey: session.snapshotKey,
          vaultId: session.vaultId,
        ).restoreInto(db);
        if (restored.foundNothing) {
          throw VaultNotFoundException(
            backend:
                credentials != null ? vaultBackendTelegram : vaultBackendLocal,
          );
        }
        if (pendingRestore) {
          await credentialStore.clearPendingRestore();
        }
      }
      if (credentials != null) {
        parityGateway = await _resolveParityGateway(
          db: db,
          session: session,
          store: credentialStore!,
          primaryChatId: chatId!,
          bundle: bundle!,
        );
      }
      return VaultEnvironment._(
        session: session,
        root: root,
        db: db,
        gateway: gateway,
        metadata: metadata,
        parityGateway: parityGateway,
        onClose: bundle?.onClose,
      );
    } on Object {
      try {
        await bundle?.onClose?.call();
      } on Object {
        // The database close below is the asset that must not leak.
      }
      await db.close();
      rethrow;
    }
  }

  /// Resolves the parity gateway when Resilient mode is on and a binding
  /// authenticates the parity chat against this vault and primary channel.
  /// The optional mode never blocks opening the vault.
  static Future<TelegramGateway?> _resolveParityGateway({
    required OrbitDatabase db,
    required VaultSession session,
    required TelegramCredentialStore store,
    required String primaryChatId,
    required TelegramGatewayBundle bundle,
  }) async {
    final parityGateway = bundle.parityGateway;
    if (parityGateway == null) return null;
    try {
      if (!await ResilientModeStore(db).load()) return null;
      final parityChatId = await _resolveParityChatId(
        bundle: bundle,
        session: session,
        store: store,
        primaryChatId: primaryChatId,
        parityGateway: parityGateway,
      );
      if (parityChatId == null) return null;
      if (parityGateway is TdlibGateway) {
        parityGateway.setVaultChatId(parityChatId);
      }
      return parityGateway;
    } on Object {
      return null;
    }
  }

  static Future<String?> _resolveParityChatId({
    required TelegramGatewayBundle bundle,
    required VaultSession session,
    required TelegramCredentialStore store,
    required String primaryChatId,
    required TelegramGateway parityGateway,
  }) async {
    final candidates = <String>{};
    final stored = await store.readParityChatId();
    if (stored != null) {
      final trimmed = stored.trim();
      if (trimmed.isNotEmpty && trimmed != primaryChatId) {
        candidates.add(trimmed);
      }
    }
    if (parityGateway is TdlibGateway) {
      try {
        final discovered = await parityGateway.findVaultChannelCandidates();
        for (final candidate in discovered) {
          final trimmed = candidate.trim();
          if (trimmed.isNotEmpty && trimmed != primaryChatId) {
            candidates.add(trimmed);
          }
        }
      } on Object {
        // Discovery is only an optimization; a stored or new channel works.
      }
    }
    for (final candidate in candidates) {
      if (await _parityBindingMatches(
        bundle: bundle,
        session: session,
        primaryChatId: primaryChatId,
        parityChatId: candidate,
      )) {
        await store.saveParityChatId(candidate);
        return candidate;
      }
    }
    final created = (await parityGateway.createVaultChannel()).trim();
    if (created.isEmpty || created == primaryChatId) return null;
    final sealed = await sealParityBinding(
      metadataKey: session.metadataKey,
      vaultId: session.vaultId,
      primaryChatId: primaryChatId,
      parityChatId: created,
    );
    final metadata = bundle.buildMetadata(created);
    await metadata.postMessage(sealed);
    if (!await _parityBindingMatches(
      bundle: bundle,
      session: session,
      primaryChatId: primaryChatId,
      parityChatId: created,
    )) {
      return null;
    }
    await store.saveParityChatId(created);
    return created;
  }

  /// True only when a message in the parity channel opens and authenticates
  /// as a binding for this vault, primary chat, and parity chat.
  static Future<bool> _parityBindingMatches({
    required TelegramGatewayBundle bundle,
    required VaultSession session,
    required String primaryChatId,
    required String parityChatId,
  }) async {
    try {
      final messages = await bundle.buildMetadata(parityChatId).loadMessages();
      for (final message in messages) {
        try {
          final opened = tryOpenParityBinding(
            message,
            session.metadataKey,
            vaultId: session.vaultId,
            primaryChatId: primaryChatId,
            parityChatId: parityChatId,
          );
          if (opened != null) return true;
        } on ArgumentError {
          return false;
        }
      }
    } on Object {
      return false;
    }
    return false;
  }

  /// Resolves the vault channel for [intent] by trial-decrypting candidates
  /// in order, stored chat id first. Only createNew provisions a channel.
  /// Trial loads are read only, so a failed trial changes nothing.
  static Future<({String chatId, MetadataGateway metadata})>
      _resolveVaultChannel({
    required TelegramGatewayBundle bundle,
    required VaultSession session,
    required TelegramCredentialStore store,
    required OrbitDatabase db,
    required String? storedChatId,
    required VaultOpenIntent intent,
  }) async {
    final gateway = bundle.gateway;
    if (intent == VaultOpenIntent.createNew) {
      final chatId = await gateway.createVaultChannel();
      await store.saveChatId(chatId);
      return (chatId: chatId, metadata: bundle.buildMetadata(chatId));
    }
    final stored = storedChatId?.trim();
    final storedCandidate = stored == null || stored.isEmpty ? null : stored;
    if (storedCandidate != null) {
      final metadata = bundle.buildMetadata(storedCandidate);
      // A populated local SQLCipher index opens without a remote probe so a
      // rate-limited or unreadable channel history never bricks the vault.
      if (intent == VaultOpenIntent.reopen && await db.hasAnyNodes()) {
        return (chatId: storedCandidate, metadata: metadata);
      }
      final probe = await _probeCandidate(metadata, session);
      if (probe == _CandidateProbe.matchesWithContent ||
          (intent == VaultOpenIntent.reopen &&
              probe == _CandidateProbe.authenticatesEmpty)) {
        return (chatId: storedCandidate, metadata: metadata);
      }
    }
    if (gateway is TdlibGateway) {
      for (final candidate in await gateway.findVaultChannelCandidates()) {
        final trimmed = candidate.trim();
        if (trimmed.isEmpty || trimmed == storedCandidate) continue;
        final metadata = bundle.buildMetadata(trimmed);
        if (await _probeCandidate(metadata, session) !=
            _CandidateProbe.matchesWithContent) {
          continue;
        }
        await store.saveChatId(trimmed);
        gateway.setVaultChatId(trimmed);
        return (chatId: trimmed, metadata: metadata);
      }
    }
    throw const VaultNotFoundException(backend: vaultBackendTelegram);
  }

  static Future<_CandidateProbe> _probeCandidate(
    MetadataGateway metadata,
    VaultSession session,
  ) async {
    final sync = MetadataSync(
      gateway: metadata,
      metadataKey: session.metadataKey,
      snapshotKey: session.snapshotKey,
      vaultId: session.vaultId,
    );
    try {
      // An empty channel decrypts vacuously. Only authentication failures
      // move on to the next candidate; any other failure propagates so a
      // retry can still find the vault instead of provisioning over it.
      final summary = await sync.loadSummary();
      if (summary.ops.isNotEmpty) return _CandidateProbe.matchesWithContent;
      return summary.latestSnapshot != null
          ? _CandidateProbe.matchesWithContent
          : _CandidateProbe.authenticatesEmpty;
    } on MetadataFormatError {
      return _CandidateProbe.noMatch;
    }
  }

  static Future<TelegramAppCredentials?> _telegramCredentials(
    TelegramCredentialStore? credentialStore,
    TelegramEnvironmentOpener? telegramEnvironmentOpener,
  ) async {
    if (credentialStore == null || telegramEnvironmentOpener == null) {
      return null;
    }
    if (await credentialStore.readBackend() != vaultBackendTelegram) {
      return null;
    }
    return credentialStore.readCredentials();
  }

  Future<void> close() async {
    try {
      await _onClose?.call();
    } on Object {
      // Closing the database still has to happen.
    } finally {
      await db.close();
    }
  }
}
