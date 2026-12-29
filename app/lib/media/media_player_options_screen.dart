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
    final theme = Theme.of(context);
    final options = _options;
    final note = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    Widget toggle(String id, String label, bool value, PlayerOptions to) =>
        SwitchListTile(
          key: ValueKey('player-$id'),
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          value: value,
          onChanged: (_) => _set(to),
        );
    return MediaSheetScaffold(
      title: l10n.playerOptionsTitle,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 32),
        children: [
          MediaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                toggle(
                  'auto-next',
                  l10n.playerAutoNext,
                  options.autoNext,
                  options.copyWith(autoNext: !options.autoNext),
                ),
                _Stepper(
                  id: 'countdown',
                  label: l10n.playerCountdown,
                  value: '${options.countdown}',
                  onStep: (by) => _set(
                    options.copyWith(countdown: options.countdown + by),
                  ),
                ),
                toggle(
                  'skip-intro',
                  l10n.playerSkipIntro,
                  options.skipIntro,
                  options.copyWith(skipIntro: !options.skipIntro),
                ),
                toggle(
                  'skip-recap',
                  l10n.playerSkipRecap,
                  options.skipRecap,
                  options.copyWith(skipRecap: !options.skipRecap),
                ),
                Text(l10n.playerSkipNote, style: note),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MediaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Stepper(
                  id: 'audio',
                  label: l10n.playerAudioLanguage,
                  value: _languageNames[options.audioLanguage] ??
                      l10n.playerLanguageFile,
                  onStep: (by) => _set(
                    options.copyWith(
                      audioLanguage: _step(options.audioLanguage, by),
                    ),
                  ),
                ),
                _Stepper(
                  id: 'subtitles',
                  label: l10n.playerSubtitleLanguage,
                  value: _languageNames[options.subtitleLanguage] ??
                      l10n.playerLanguageNone,
                  onStep: (by) => _set(
                    options.copyWith(
                      subtitleLanguage: _step(options.subtitleLanguage, by),
                    ),
                  ),
                ),
                _Stepper(
                  id: 'buffer',
                  label: l10n.playerBuffer,
                  value: [
                    l10n.playerBufferLow,
                    l10n.playerBufferNormal,
                    l10n.playerBufferHigh,
                  ][options.buffer],
                  onStep: (by) =>
                      _set(options.copyWith(buffer: options.buffer + by)),
                ),
                const SizedBox(height: 6),
                Text(l10n.playerNextVideoNote, style: note),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One choice with a button to go back and one to go on.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.id,
    required this.label,
    required this.value,
    required this.onStep,
  });

  final String id;
  final String label;
  final String value;
  final void Function(int by) onStep;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          key: ValueKey('player-$id-less'),
          tooltip: l10n.mediaStepLess(label),
          icon: const Icon(Icons.chevron_left_rounded),
          onPressed: () => onStep(-1),
        ),
        SizedBox(
          width: 84,
          child: Text(
            value,
            key: ValueKey('player-$id-value'),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        IconButton(
          key: ValueKey('player-$id-more'),
          tooltip: l10n.mediaStepMore(label),
          icon: const Icon(Icons.chevron_right_rounded),
          onPressed: () => onStep(1),
        ),
      ],
    );
  }
}
