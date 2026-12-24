// The account card is laid out after PixelMusic's Accounts screen
// (GPL-3.0). See docs/THIRD_PARTY_NOTICES.md.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'music_providers.dart';
import 'music_theme.dart';
import 'ytmusic.dart';

const _red = Color(0xFF7F1D24);
const _darkRed = Color(0xFF5B141A);

/// Accounts that feed the music library; for now, YouTube Music.
class MusicAccountsScreen extends StatelessWidget {
  const MusicAccountsScreen({super.key});

  @override
  Widget build(BuildContext context) => const MusicTheme(child: _Accounts());
}

class _Accounts extends ConsumerStatefulWidget {
  const _Accounts();

  @override
  ConsumerState<_Accounts> createState() => _AccountsState();
}

class _AccountsState extends ConsumerState<_Accounts> {
  String? _message;
  var _signingIn = false;

  Future<void> _sync() async {
    final l10n = context.l10n;
    final library = ref.read(musicLibraryProvider);
    setState(() => _message = null);
    String message;
    try {
      final result = await library.syncYtMusic(likedName: l10n.musicYtLiked);
      message =
          l10n.musicYtSynced(result.playlists, result.found, result.total);
    } on YtMusicException catch (error) {
      message = error.signedOut ? l10n.musicYtSignedOut : l10n.musicYtFailed;
    }
    if (mounted) setState(() => _message = message);
  }

  Future<void> _signIn() async {
    final library = ref.read(musicLibraryProvider);
    setState(() {
      _signingIn = true;
      _message = null;
    });
    String? cookies;
    try {
      cookies = await ref.read(ytMusicSignInProvider)();
    } on Object {
      cookies = null;
    }
    if (!mounted) return;
    setState(() => _signingIn = false);
    if (cookies == null) return;
    await library.connectYtMusic(cookies);
    await _sync();
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(musicLibraryProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final connected = library.ytConnected;
    final busy = library.ytSyncing || _signingIn;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.musicAccounts,
          style: roundedSans(26, FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_darkRed, _red],
              ),
              borderRadius: BorderRadius.circular(32),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF0000),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.musicYtMusic,
                            style: roundedSans(22, FontWeight.w700)
                                .copyWith(color: Colors.white),
                          ),
                          if (connected)
                            Text(
                              l10n.musicYtConnected,
                              key: const ValueKey('music-yt-connected'),
                              style: theme.textTheme.bodyMedium
                                  ?.copyWith(color: Colors.white70),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1, color: Colors.white24),
                ),
                Text(
                  l10n.musicYtBody,
                  style:
                      theme.textTheme.bodyMedium?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.musicYtPrivacy,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.white70),
                ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: LinearProgressIndicator(
                      color: Colors.white,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      _message!,
                      key: const ValueKey('music-yt-message'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  key: ValueKey(
                      connected ? 'music-yt-sync' : 'music-yt-sign-in'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _red,
                    disabledBackgroundColor: Colors.white54,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: roundedSans(18, FontWeight.w600),
                  ),
                  onPressed: busy ? null : (connected ? _sync : _signIn),
                  icon: Icon(
                    connected ? Icons.sync_rounded : Icons.login_rounded,
                  ),
                  label: Text(
                    connected ? l10n.musicYtSyncNow : l10n.musicYtConnect,
                  ),
                ),
                if (connected) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const ValueKey('music-yt-disconnect'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      textStyle: roundedSans(18, FontWeight.w600),
                    ),
                    onPressed: busy
                        ? null
                        : () async {
                            await library.disconnectYtMusic();
                            if (mounted) setState(() => _message = null);
                          },
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(l10n.musicYtDisconnect),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.musicImportBody,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
