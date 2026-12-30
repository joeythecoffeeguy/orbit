import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../main.dart';
import '../viewer/player_options.dart';
import 'media_widgets.dart';

/// Language names in their own language; they are not translated.
const _languageNames = {
  'en': 'English',
  'es': 'Español',
  'hi': 'हिन्दी',
  'fr': 'Français',
  'de': 'Deutsch',
  'it': 'Italiano',
  'pt': 'Português',
  'ru': 'Русский',
  'ja': '日本語',
  'ko': '한국어',
  'zh': '中文',
  'ar': 'العربية',
  'tr': 'Türkçe',
  'pl': 'Polski',
  'nl': 'Nederlands',
};

/// How videos play: the next episode, skipping, languages and loading.
class MediaPlayerOptionsScreen extends ConsumerStatefulWidget {
  const MediaPlayerOptionsScreen({super.key});

  @override
  ConsumerState<MediaPlayerOptionsScreen> createState() => _State();
}

class _State extends ConsumerState<MediaPlayerOptionsScreen> {
  PlayerOptions _options = PlayerOptions.current;

  @override
  void initState() {
    super.initState();
    unawaited(
      PlayerOptions.load(() => ref.read(databaseProvider)).then((options) {
        if (mounted) setState(() => _options = options);
      }),
    );
  }

  void _set(PlayerOptions options) {
    setState(() => _options = options);
    unawaited(options.save(ref.read(databaseProvider)));
  }

  /// The language after [code] in the list, which starts with none.
  String _step(String code, int by) {
    const all = ['', ...PlayerOptions.languages];
    return all[(all.indexOf(code) + by) % all.length];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final options = _options;
    return MediaSheetScaffold(
      title: l10n.playerOptionsTitle,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          MediaGroupLabel(l10n.settingsEpisodes),
          MediaGroup(
            note: l10n.playerSkipNote,
            children: [
              MediaSwitchRow(
                key: const ValueKey('player-auto-next'),
                icon: Icons.skip_next_rounded,
                title: l10n.playerAutoNext,
                value: options.autoNext,
                onChanged: (on) => _set(options.copyWith(autoNext: on)),
              ),
              MediaStepRow(
                id: 'player-countdown',
                icon: Icons.timer_outlined,
                title: l10n.playerCountdown,
                value: '${options.countdown}',
                onStep: (by) => _set(
                  options.copyWith(countdown: options.countdown + by),
                ),
              ),
              MediaSwitchRow(
                key: const ValueKey('player-skip-intro'),
                icon: Icons.fast_forward_rounded,
                title: l10n.playerSkipIntro,
                value: options.skipIntro,
                onChanged: (on) => _set(options.copyWith(skipIntro: on)),
              ),
              MediaSwitchRow(
                key: const ValueKey('player-skip-recap'),
                icon: Icons.replay_rounded,
                title: l10n.playerSkipRecap,
                value: options.skipRecap,
                onChanged: (on) => _set(options.copyWith(skipRecap: on)),
              ),
            ],
          ),
          MediaGroupLabel(l10n.playerWatching),
          MediaGroup(
            note: l10n.playerAutoSubtitlesNote,
            children: [
              MediaSwitchRow(
                key: const ValueKey('player-auto-pip'),
                icon: Icons.picture_in_picture_alt_rounded,
                title: l10n.playerAutoPip,
                value: options.autoPip,
                onChanged: (on) => _set(options.copyWith(autoPip: on)),
              ),
              MediaSwitchRow(
                key: const ValueKey('player-auto-subtitles'),
                icon: Icons.subtitles_rounded,
                title: l10n.playerAutoSubtitles,
                value: options.autoSubtitles,
                onChanged: (on) => _set(options.copyWith(autoSubtitles: on)),
              ),
            ],
          ),
          MediaGroupLabel(l10n.playerLook),
          MediaGroup(
            children: [
              MediaSwitchRow(
                key: const ValueKey('player-idle-progress'),
                icon: Icons.linear_scale_rounded,
                title: l10n.playerIdleProgress,
                value: options.idleProgress,
                onChanged: (on) => _set(options.copyWith(idleProgress: on)),
              ),
              MediaSwitchRow(
                key: const ValueKey('player-seek-spaced'),
                icon: Icons.space_bar_rounded,
                title: l10n.playerSeekSpaced,
                value: options.seekSpaced,
                onChanged: (on) => _set(options.copyWith(seekSpaced: on)),
              ),
              MediaStepRow(
                id: 'player-seek-inset',
                icon: Icons.width_normal_rounded,
                title: l10n.playerSeekInset,
                value: [
                  l10n.playerSeekInsetNone,
                  l10n.playerBufferNormal,
                  l10n.playerSeekInsetWide,
                ][options.seekInset],
                onStep: (by) => _set(
                  options.copyWith(seekInset: options.seekInset + by),
                ),
              ),
              MediaStepRow(
                id: 'player-hud-style',
                icon: Icons.data_usage_rounded,
                title: l10n.playerHudStyle,
                value: [
                  l10n.playerHudRing,
                  l10n.playerHudBar,
                  l10n.playerHudNumber,
                ][options.hudStyle],
                onStep: (by) => _set(
                  options.copyWith(hudStyle: options.hudStyle + by),
                ),
              ),
              MediaStepRow(
                id: 'player-scrub-style',
                icon: Icons.photo_library_outlined,
                title: l10n.playerScrubStyle,
                value: [
                  l10n.playerScrubTime,
                  l10n.playerScrubFrame,
                  l10n.playerScrubStrip,
                ][options.scrubStyle],
                onStep: (by) => _set(
                  options.copyWith(scrubStyle: options.scrubStyle + by),
                ),
              ),
              MediaSwitchRow(
                key: const ValueKey('player-frame-step'),
                icon: Icons.skip_next_outlined,
                title: l10n.playerFrameStep,
                value: options.frameStep,
                onChanged: (on) => _set(options.copyWith(frameStep: on)),
              ),
              MediaSwitchRow(
                key: const ValueKey('player-speed-pill'),
                icon: Icons.speed_rounded,
                title: l10n.playerSpeedPill,
                value: options.speedPill,
                onChanged: (on) => _set(options.copyWith(speedPill: on)),
              ),
            ],
          ),
          MediaGroupLabel(l10n.settingsLanguages),
          MediaGroup(
            note: l10n.playerNextVideoNote,
            children: [
              MediaStepRow(
                id: 'player-audio',
                icon: Icons.graphic_eq_rounded,
                title: l10n.playerAudioLanguage,
                value: _languageNames[options.audioLanguage] ??
                    l10n.playerLanguageFile,
                onStep: (by) => _set(
                  options.copyWith(
                    audioLanguage: _step(options.audioLanguage, by),
                  ),
                ),
              ),
              MediaStepRow(
                id: 'player-subtitles',
                icon: Icons.subtitles_rounded,
                title: l10n.playerSubtitleLanguage,
                value: _languageNames[options.subtitleLanguage] ??
                    l10n.playerLanguageNone,
                onStep: (by) => _set(
                  options.copyWith(
                    subtitleLanguage: _step(options.subtitleLanguage, by),
                  ),
                ),
              ),
              MediaStepRow(
                id: 'player-buffer',
                icon: Icons.downloading_rounded,
                title: l10n.playerBuffer,
                value: [
                  l10n.playerBufferLow,
                  l10n.playerBufferNormal,
                  l10n.playerBufferHigh,
                ][options.buffer],
                onStep: (by) =>
                    _set(options.copyWith(buffer: options.buffer + by)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
