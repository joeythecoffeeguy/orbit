import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../telegram_gateway/tdlib_gateway.dart';
import 'channel_source.dart';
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
