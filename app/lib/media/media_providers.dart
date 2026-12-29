import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../telegram_gateway/tdlib_gateway.dart';
import 'channel_source.dart';
import 'live_proxy.dart';
import 'live_tv.dart';
import 'media_extras.dart';
import 'media_library.dart';

/// Null when the vault is local: there is no Telegram account to read from.
final mediaChannelSourceProvider = Provider<MediaChannelSource?>((ref) {
  final gateway = ref.watch(telegramGatewayProvider);
  return gateway is TdlibGateway ? TdlibMediaSource(gateway.router) : null;
});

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

/// Live TV sources; they do not depend on the Telegram account.
final liveTvProvider = ChangeNotifierProvider<LiveTv>(
  (ref) => LiveTv(
    db: ref.watch(databaseProvider),
    fetch: ref.watch(mediaTextFetchProvider),
  ),
);

/// The relay live streams are played through.
final liveProxyProvider = Provider<LiveProxy>((ref) {
  final proxy = LiveProxy();
  ref.onDispose(proxy.close);
  return proxy;
});
