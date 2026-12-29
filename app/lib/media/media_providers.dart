import 'dart:async';

import 'storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../telegram_gateway/tdlib_gateway.dart';
import 'channel_source.dart';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart';
import '../transfers/foreground_service.dart';
import 'live_proxy.dart';
import 'media_downloads.dart';
import 'debrid.dart';
import 'live_tv.dart';
import 'media_http.dart';
import 'media_servers.dart';
import 'torrent_play.dart';
import 'usenet.dart';
import 'watch_party.dart';
import 'media_extras.dart';
import 'media_library.dart';

/// Null when the vault is local: there is no Telegram account to read from.
final mediaChannelSourceProvider = Provider<MediaChannelSource?>((ref) {
  final gateway = ref.watch(telegramGatewayProvider);
  return gateway is TdlibGateway
      ? CombinedSource(
          TdlibMediaSource(gateway.router),
          ref.watch(mediaStorageProvider),
        )
      : null;
});

/// The storages a person connected: a NAS, a share or a cloud drive.
final mediaStorageProvider = ChangeNotifierProvider<MediaStorage>(
  (ref) {
    final storage = MediaStorage(db: ref.watch(databaseProvider));
    unawaited(storage.load());
    return storage;
  },
);

final mediaLibraryProvider = ChangeNotifierProvider<MediaLibrary>((ref) {
  final source = ref.watch(mediaChannelSourceProvider);
  if (source == null) throw StateError('Media needs a Telegram vault');
  return MediaLibrary(db: ref.watch(databaseProvider), source: source);
});

/// Reads intro timestamps and subtitle files; replaced in tests.
final mediaTextFetchProvider = Provider<TextFetch>((ref) => httpText);

/// Opens a web address outside the app; replaced in tests.
final mediaOpenUrlProvider = Provider<Future<void> Function(Uri)>(
  (ref) => (url) async {
    try {
      await const MethodChannel('orbit/share_inbox')
          .invokeMethod<bool>('openUrl', {'url': url.toString()});
    } on Object {
      // Nothing can open it; the page stays as it is.
    }
  },
);

/// Opens a storage's sign-in page in the browser; replaced in tests.
/// Unlike [mediaOpenUrlProvider] it fails loudly, so a page that cannot be
/// opened shows as a problem and not as a wait that never ends.
final storageOpenPageProvider = Provider<Future<void> Function(Uri)>(
  (ref) => (url) async {
    bool? opened;
    try {
      opened = await const MethodChannel('orbit/share_inbox')
          .invokeMethod<bool>('openUrl', {'url': url.toString()});
    } on Object {
      opened = false;
    }
    if (opened != true) throw const StorageException(StorageProblem.noBrowser);
  },
);

/// Live TV sources; they do not depend on the Telegram account.
final liveTvProvider = ChangeNotifierProvider<LiveTv>(
  (ref) => LiveTv(
    db: ref.watch(databaseProvider),
    fetch: ref.watch(mediaTextFetchProvider),
  ),
);

/// Movies and episodes kept on the device from add-on streams.
final mediaDownloadsProvider = ChangeNotifierProvider<MediaDownloads>(
  (ref) => MediaDownloads(
    db: ref.watch(databaseProvider),
    directory: () async => Directory(
      '${(await getApplicationSupportDirectory()).path}/media_downloads',
    ),
    hold: (text) => text == null
        ? releaseForeground('downloads')
        : holdForeground(
            'downloads',
            title: fallbackLocalizations().downloadsNotification,
            text: text,
          ),
  ),
);

/// Watching together through a Telegram group.
final watchPartyProvider = ChangeNotifierProvider<WatchParty>((ref) {
  final gateway = ref.watch(telegramGatewayProvider);
  return WatchParty(
    gateway is TdlibGateway ? TdlibPartyLink(gateway.router) : null,
  );
});

/// The user's own debrid account, for torrent offers.
final debridProvider = ChangeNotifierProvider<Debrid>(
  (ref) => Debrid(
    db: ref.watch(databaseProvider),
    http: ref.watch(mediaHttpProvider),
  )..load(),
);

/// Jellyfin, Emby and Plex servers.
final mediaServersProvider = ChangeNotifierProvider<MediaServers>(
  (ref) => MediaServers(
    db: ref.watch(databaseProvider),
    http: ref.watch(mediaHttpProvider),
  )..load(),
);

/// Torrents played straight from the swarm.
final torrentPlayProvider = ChangeNotifierProvider<TorrentPlay>(
  (ref) => TorrentPlay(db: ref.watch(databaseProvider))..load(),
);

/// The user's Usenet provider and indexer.
final usenetProvider = ChangeNotifierProvider<Usenet>(
  (ref) => Usenet(
    db: ref.watch(databaseProvider),
    http: ref.watch(mediaHttpProvider),
  )..load(),
);

/// Web requests; replaced in tests.
final mediaHttpProvider = Provider<HttpCall>((ref) => httpCall);

/// The relay live streams are played through.
final liveProxyProvider = Provider<LiveProxy>((ref) {
  final proxy = LiveProxy();
  ref.onDispose(proxy.close);
  return proxy;
});
