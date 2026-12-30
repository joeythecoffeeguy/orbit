import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/tokens.dart';
import '../viewer/player_options.dart';
import '../viewer/media_view.dart';
import 'media_extras.dart';
import 'media_library.dart';
import 'media_models.dart';
import 'media_person_screen.dart';
import 'media_providers.dart';
import 'media_widgets.dart';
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
    _leaveFull();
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

  bool _full = false;
  TitleDetails? _details;
  String? _detailsFor;

  void _loadDetails(MediaItem item) {
    final key = item.titleKey;
    if (key == null || key == _detailsFor) return;
    _detailsFor = key;
    _details = null;
    unawaited(
      ref.read(mediaLibraryProvider).detailsFor(key).then((details) {
        if (mounted && _detailsFor == key) setState(() => _details = details);
      }).catchError((Object _) {}),
    );
  }

  /// Turns the phone sideways with the picture filling the screen, or back.
  void _setFull(bool full) {
    setState(() => _full = full);
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        full ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      ),
    );
    unawaited(
      SystemChrome.setPreferredOrientations(
        full
            ? const [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ]
            : const [DeviceOrientation.portraitUp],
      ),
    );
  }

  void _leaveFull() {
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(SystemChrome.setPreferredOrientations(const []));
  }

  /// The episode before [item] that is in the library.
  MediaItem? _previousEpisode(MediaLibrary library, MediaItem item) {
    final season = item.season;
    final episode = item.episode;
    if (item.titleKey == null || season == null || episode == null) return null;
    int order(MediaItem i) => i.season! * 10000 + i.episode!;
    MediaItem? best;
    for (final other in library.versionsOf(item.titleKey!)) {
      if (other.season == null || other.episode == null) continue;
      if (order(other) >= season * 10000 + episode) continue;
      if (best == null ||
          order(other) > order(best) ||
          (order(other) == order(best) && other.chatId == item.chatId)) {
        best = other;
      }
    }
    return best;
  }

  String _length(int minutes) =>
      minutes >= 60 ? '${minutes ~/ 60} h ${minutes % 60} min' : '$minutes min';

  Widget _pill({
    required String id,
    required IconData icon,
    required String label,
    required bool on,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: on
            ? OrbitViewerColors.accent.withOpacity(0.18)
            : OrbitViewerColors.menuRaised,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: ValueKey(id),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: on ? OrbitViewerColors.accent : Colors.white,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: on ? OrbitViewerColors.accent : Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// What sits under the docked video: the title, where the file is from,
  /// what can be done with it and what comes next.
  Widget _info(BuildContext context, MediaItem item, MediaItem? next) {
    final l10n = context.l10n;
    final library = ref.watch(mediaLibraryProvider);
    final key = item.titleKey;
    final title = key == null ? null : library.titles[key];
    final details = _details;
    const muted = OrbitViewerColors.textMuted;
    final episode = item.season != null && item.episode != null
        ? 'S${item.season} · E${item.episode}'
        : null;
    final minutes = details?.runtimeMinutes ??
        (item.durationSeconds > 0 ? item.durationSeconds ~/ 60 : null);
    final meta = [
      if (episode != null) episode,
      if (episode == null && title?.year != null) '${title!.year}',
      if (details != null && details.genres.isNotEmpty) details.genres.first,
      if (minutes != null && minutes > 0) _length(minutes),
    ].join(' · ');
    final watched = library.isWatched(item);
    final listed = key != null && library.inWatchlist(key);
    final cast = details?.cast ?? const <CastMember>[];
    final nextTitle =
        next == null ? null : 'S${next.season} · E${next.episode}';
    return ListView(
      key: const ValueKey('player-info'),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
      children: [
        Text(
          title?.name ?? item.fileName,
          key: const ValueKey('player-title'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            height: 1.25,
          ),
        ),
        if (meta.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              meta,
              style: const TextStyle(color: muted, fontSize: 12),
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: OrbitViewerColors.menuRaised,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.movie_rounded, color: muted, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (item.size > 0)
                    Text(
                      mediaSize(item.size),
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _pill(
                id: 'player-watched',
                icon:
                    watched ? Icons.check_circle_rounded : Icons.check_rounded,
                label: l10n.mediaWatched,
                on: watched,
                onTap: () {
                  _marked = true;
                  unawaited(
                    library
                        .setWatched(item, !watched)
                        .then((_) => mounted ? setState(() {}) : null),
                  );
                },
              ),
              if (key != null)
                _pill(
                  id: 'player-watchlist',
                  icon: listed
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  label: l10n.mediaWatchlist,
                  on: listed,
                  onTap: () => unawaited(
                    library
                        .setWatchlist(key, !listed)
                        .then((_) => mounted ? setState(() {}) : null),
                  ),
                ),
            ],
          ),
        ),
        if (next != null) ...[
          const SizedBox(height: 14),
          Material(
            color: OrbitViewerColors.menuRaised.withOpacity(0.7),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: const ValueKey('player-up-next'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => _switchTo(next),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${l10n.mediaUpNext} · $nextTitle',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            next.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.skip_next_rounded, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (title != null && title.overview.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: OrbitViewerColors.menuRaised.withOpacity(0.7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.mediaAbout,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  title.overview,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (cast.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            l10n.mediaCast,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final person in cast.take(12))
                  _pill(
                    id: 'player-cast-${person.id}',
                    icon: Icons.person_rounded,
                    label: person.name,
                    on: false,
                    onTap: () {
                      unawaited(_controller.setPlaying(false));
                      unawaited(
                        Navigator.of(context).push(
                          mediaRoute<void>(
                            MediaPersonScreen(
                              id: person.id,
                              name: person.name,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
        if (title?.backdropPath != null || title?.posterPath != null) ...[
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: MediaArtwork(
                path: title!.backdropPath ?? title.posterPath,
                size: 'w780',
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final source = ref.watch(mediaLibraryProvider.select((l) => l.source));
    final l10n = context.l10n;
    final countdown = _countdown;
    final skip = _skip;
    final media = MediaQuery.of(context);
    final fill = _full || media.orientation == Orientation.landscape;
    final library = ref.read(mediaLibraryProvider);
    if (item != null) _loadDetails(item);
    final previous = item == null ? null : _previousEpisode(library, item);
    final next = item == null ? null : library.nextEpisode(item);
    final title =
        item?.titleKey == null ? null : library.titles[item!.titleKey];
    final lift = fill ? 96.0 : 48.0;
    return PopScope(
      canPop: !_full,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _full) _setFull(false);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Column(
          children: [
            Padding(
              padding: EdgeInsets.only(top: fill ? 0 : media.padding.top),
              child: SizedBox(
                height: fill ? media.size.height : media.size.width * 9 / 16,
                child: MediaQuery(
                  data: fill
                      ? media
                      : media.removePadding(
                          removeTop: true, removeBottom: true),
                  child: item == null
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
                              docked: !fill,
                              title: title?.name ?? item.fileName,
                              subtitle:
                                  item.season != null && item.episode != null
                                      ? 'S${item.season} · E${item.episode}'
                                      : null,
                              onBack: () {
                                if (fill && _full) {
                                  _setFull(false);
                                } else {
                                  Navigator.of(context).maybePop();
                                }
                              },
                              onPrevious: previous == null
                                  ? null
                                  : () => _switchTo(previous),
                              onNext:
                                  next == null ? null : () => _switchTo(next),
                              onFullscreen: () => _setFull(!fill),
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
                                                  : l10n.partyWith(
                                                      _party.chatTitle),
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
                                bottom: lift,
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
                                bottom: lift,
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
                ),
              ),
            ),
            if (!fill && item != null)
              Expanded(child: _info(context, item, next))
            else if (!fill)
              const Spacer(),
          ],
        ),
      ),
    );
  }
}
