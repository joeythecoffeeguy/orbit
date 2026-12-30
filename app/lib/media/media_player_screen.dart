import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/tokens.dart';
import '../viewer/player_options.dart';
import '../viewer/media_view.dart';
import 'media_extras.dart';
import 'media_library.dart';
import 'media_models.dart';
import 'media_providers.dart';
import 'watch_party.dart';

/// Plays a channel video, marks it watched and moves on to the next episode.
class MediaPlayerScreen extends ConsumerStatefulWidget {
  const MediaPlayerScreen({super.key, required this.item});

  final MediaItem item;

  @override
  ConsumerState<MediaPlayerScreen> createState() => _MediaPlayerScreenState();
}

class _MediaPlayerScreenState extends ConsumerState<MediaPlayerScreen> {
  static const _offerBefore = Duration(seconds: 40);

  /// Null for one frame between episodes: there is one native player, so the
  /// old view has to let go before the new one asks for it.
  late MediaItem? _item = widget.item;
  MediaItem? _next;
  bool _offer = false;
  bool _marked = false;
  bool _stayed = false;
  int? _countdown;
  Timer? _timer;
  final _controller = MediaViewController();
  List<SkipSegment> _segments = const [];
  SkipSegment? _skip;
  PlayerOptions _options = PlayerOptions.current;

  /// The segment last jumped over by itself, so going back into it stays.
  SkipSegment? _jumped;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSegments(widget.item));
    _party.addListener(_followParty);
    unawaited(
      PlayerOptions.load(() => ref.read(databaseProvider)).then((options) {
        if (mounted) _options = options;
      }),
    );
  }

  Future<String?> _imdbId(MediaItem item) async {
    final key = item.titleKey;
    if (key == null) return null;
    return (await ref.read(mediaLibraryProvider).detailsFor(key))?.imdbId;
  }

  /// Intro, recap and credits times, where someone has timed them.
  Future<void> _loadSegments(MediaItem item) async {
    final fetch = ref.read(mediaTextFetchProvider);
    var segments = const <SkipSegment>[];
    try {
      final imdb = await _imdbId(item);
      if (imdb == null) return;
      segments = parseSkipSegments(
        await fetch(
          introUrl(imdb, season: item.season, episode: item.episode),
        ),
      );
    } on Object {
      // Playback does not depend on it.
    }
    if (mounted && _item?.id == item.id) setState(() => _segments = segments);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _party.removeListener(_followParty);
    super.dispose();
  }

  late final WatchParty _party = ref.read(watchPartyProvider);
  DateTime? _partySeek;

  /// As a guest, keeps this player where the host's is.
  void _followParty() {
    if (!mounted) return;
    final state = _party.state;
    if (_party.role != PartyRole.guest || state == null) {
      setState(() {});
      return;
    }
    final item = _item;
    if (item == null) return;
    if (state.ended) {
      unawaited(_controller.setPlaying(false));
      setState(() {});
      return;
    }
    if (state.chatId != item.chatId || state.messageId != item.messageId) {
      final wanted = ref
          .read(mediaLibraryProvider)
          .items
          .where(
            (i) => i.chatId == state.chatId && i.messageId == state.messageId,
          )
          .firstOrNull;
      if (wanted != null) _switchTo(wanted);
      return;
    }
    unawaited(_controller.setPlaying(state.playing));
    _alignTo(state, _position);
  }

  Duration _position = Duration.zero;

  void _alignTo(PartyState state, Duration position) {
    final now = _party.now;
    final target = state.target(now);
    final last = _partySeek;
    if ((target - position).abs() <= const Duration(milliseconds: 2500)) return;
    // A seek takes a moment to land; do not pile them up.
    if (last != null && now.difference(last) < const Duration(seconds: 4)) {
      return;
    }
    _partySeek = now;
    unawaited(_controller.seekTo(target));
  }

  void _shareProgress(MediaItem item, Duration position) {
    _position = position;
    final state = _party.state;
    switch (_party.role) {
      case PartyRole.host:
        _party.report(
          item,
          item.fileName,
          position,
          _controller.playing.value,
        );
      case PartyRole.guest:
        if (state != null &&
            !state.ended &&
            state.chatId == item.chatId &&
            state.messageId == item.messageId) {
          if (_controller.playing.value != state.playing) {
            unawaited(_controller.setPlaying(state.playing));
          }
          _alignTo(state, position);
        }
      case PartyRole.none:
    }
  }

  var _lengthKept = false;

  void _onProgress(Duration position, Duration duration, bool completed) {
    final item = _item;
    if (item == null || duration <= Duration.zero || !mounted) return;
    _shareProgress(item, position);
    final library = ref.read(mediaLibraryProvider);
    if (!_lengthKept && item.durationSeconds <= 0 && duration.inSeconds > 60) {
      _lengthKept = true;
      unawaited(library.learnDuration(item, duration.inSeconds));
    }
    if (!_marked &&
        (completed ||
            position.inMilliseconds >= duration.inMilliseconds * watchedAt)) {
      _marked = true;
      unawaited(library.setWatched(item, true));
    }
    final next = library.nextEpisode(item);
    SkipSegment? within;
    for (final segment in _segments) {
      if (segment.start <= position &&
          position < segment.end - const Duration(seconds: 1)) {
        within = segment;
      }
    }
    // The credits are as good a moment as the last seconds.
    final offer = next != null &&
        (completed ||
            duration - position <= _offerBefore ||
            within?.kind == SkipKind.outro);
    final skip = within?.kind == SkipKind.outro ? null : within;
    if (skip != null &&
        skip != _jumped &&
        (skip.kind == SkipKind.intro
            ? _options.skipIntro
            : _options.skipRecap)) {
      _jumped = skip;
      _controller.seekTo(skip.end);
    }
    if (offer != _offer || skip != _skip) {
      setState(() {
        _offer = offer;
        _next = next;
        _skip = skip;
      });
    }
    if (completed &&
        next != null &&
        !_stayed &&
        _timer == null &&
        _options.autoNext) {
      setState(() => _countdown = _options.countdown);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_countdown! > 1) {
          setState(() => _countdown = _countdown! - 1);
        } else {
          _playNext();
        }
      });
    }
  }

  void _stay() {
    _timer?.cancel();
    _timer = null;
    setState(() {
      _stayed = true;
      _countdown = null;
    });
  }

  void _playNext() {
    final next = _next;
    if (next != null) _switchTo(next);
  }

  void _switchTo(MediaItem next) {
    _timer?.cancel();
    _timer = null;
    setState(() {
      _item = null;
      _next = null;
      _offer = false;
      _marked = false;
      _stayed = false;
      _countdown = null;
      _segments = const [];
      _skip = null;
      _jumped = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _item = next);
      unawaited(_loadSegments(next));
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final source = ref.watch(mediaLibraryProvider.select((l) => l.source));
    final l10n = context.l10n;
    final countdown = _countdown;
    final skip = _skip;
    return Scaffold(
      backgroundColor: Colors.black,
      body: item == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              fit: StackFit.expand,
              children: [
                MediaView(
                  key: ValueKey(item.id),
                  nodeId: item.id,
                  name: item.fileName,
                  openStream: () => source.openStream(item),
                  onProgress: _onProgress,
                  controller: _controller,
                  externalSubtitles: item.titleKey == null
                      ? null
                      : AddonSubtitles(
                          imdbId: () => _imdbId(item),
                          fileName: item.fileName,
                          season: item.season,
                          episode: item.episode,
                          fetch: ref.read(mediaTextFetchProvider),
                        ),
                ),
                if (_party.role != PartyRole.none)
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 6,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            child: Text(
                              _party.failed
                                  ? l10n.partyNotSent
                                  : _party.state?.ended ?? false
                                      ? l10n.partyEnded
                                      : l10n.partyWith(_party.chatTitle),
                              key: const ValueKey('party-chip'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (skip != null && !_offer)
                  Positioned(
                    right: OrbitSpacing.page,
                    bottom: 140,
                    child: FilledButton.icon(
                      key: const ValueKey('media-skip'),
                      onPressed: () => _controller.seekTo(skip.end),
                      icon: const Icon(Icons.fast_forward_rounded),
                      label: Text(
                        skip.kind == SkipKind.recap
                            ? l10n.mediaSkipRecap
                            : l10n.mediaSkipIntro,
                      ),
                    ),
                  ),
                if (_offer)
                  Positioned(
                    right: OrbitSpacing.page,
                    bottom: 140,
                    child: Row(
                      children: [
                        if (countdown != null) ...[
                          FilledButton.tonal(
                            onPressed: _stay,
                            child: Text(l10n.mediaCancel),
                          ),
                          const SizedBox(width: OrbitSpacing.two),
                        ],
                        FilledButton.icon(
                          key: const ValueKey('media-next-episode'),
                          onPressed: _playNext,
                          icon: const Icon(Icons.skip_next_rounded),
                          label: Text(
                            countdown == null
                                ? l10n.mediaNextEpisode
                                : l10n.mediaNextIn(countdown),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
