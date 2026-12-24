// Ported from PixelMusic's full player: its transport row, toggle row,
// wavy seek bar and cover-coloured background (GPL-3.0). See
// docs/THIRD_PARTY_NOTICES.md.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../l10n/l10n.dart';
import 'music_lyrics.dart';
import 'music_player.dart';
import 'music_providers.dart';
import 'music_theme.dart';
import 'music_widgets.dart';

/// The current song full screen, in the colours of its cover.
class MusicNowPlayingScreen extends ConsumerWidget {
  const MusicNowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cover = ref.watch(
      musicPlayerProvider.select((player) => player.current?.cover),
    );
    return MusicTheme(cover: cover, child: const _NowPlaying());
  }
}

class _NowPlaying extends ConsumerWidget {
  const _NowPlaying();

  void _showQueue(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => Consumer(
        builder: (context, ref, _) {
          final player = ref.watch(musicPlayerProvider);
          return ListView.builder(
            itemCount: player.queue.length,
            itemBuilder: (context, index) {
              final track = player.queue[index];
              final current = index == player.index;
              final scheme = Theme.of(context).colorScheme;
              return ListTile(
                key: ValueKey('music-queue-$index'),
                selected: current,
                leading: SizedBox(
                  width: 44,
                  child: MusicCover(cover: track.cover),
                ),
                title: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  track.artist.isEmpty
                      ? context.l10n.musicUnknownArtist
                      : track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: current
                    ? Icon(Icons.graphic_eq_rounded, color: scheme.primary)
                    : null,
                onTap: () => player.playAt(index),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(musicPlayerProvider);
    final library = ref.watch(musicLibraryProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final track = player.current;
    if (track == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.musicNoSongs)),
      );
    }
    final liked = library.isLiked(track);
    final chip = scheme.onPrimaryContainer.withOpacity(0.1);
    final format =
        p.extension(track.fileName).replaceFirst('.', '').toUpperCase();
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              scheme.primaryContainer,
              Color.alphaBlend(
                scheme.primaryContainer.withOpacity(0.55),
                scheme.surface,
              ),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                child: Row(
                  children: [
                    _Chip(
                      key: const ValueKey('music-close'),
                      tooltip:
                          MaterialLocalizations.of(context).closeButtonTooltip,
                      icon: Icons.keyboard_arrow_down_rounded,
                      color: chip,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.musicNowPlaying,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    _Chip(
                      key: const ValueKey('music-lyrics'),
                      tooltip: l10n.musicLyrics,
                      icon: Icons.lyrics_rounded,
                      color: chip,
                      width: 50,
                      onTap: () => showLyrics(context),
                    ),
                    const SizedBox(width: 8),
                    _Chip(
                      key: const ValueKey('music-queue'),
                      tooltip: l10n.musicQueue,
                      icon: Icons.queue_music_rounded,
                      color: chip,
                      width: 50,
                      onTap: () => _showQueue(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: MusicCover(cover: track.cover, radius: 22),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 14, 26, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      key: const ValueKey('music-now-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: roundedSans(24, FontWeight.w700)
                          .copyWith(color: scheme.onPrimaryContainer),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        track.artist.isEmpty
                            ? l10n.musicUnknownArtist
                            : track.artist,
                        if (track.album != null) track.album!,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        letterSpacing: 0,
                        color: scheme.onPrimaryContainer.withOpacity(0.8),
                      ),
                    ),
                    if (player.failed)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          // YouTube's or the player's own reason helps
                          // tell a refusal from a broken stream.
                          [
                            l10n.musicCannotPlay,
                            if (player.failReason != null) player.failReason!,
                          ].join('\n'),
                          key: const ValueKey('music-failed'),
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: scheme.error),
                        ),
                      ),
                    const SizedBox(height: 10),
                    WavySeekBar(
                      position: player.position,
                      duration: player.duration,
                      playing: player.playing,
                      onSeek: player.seek,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          formatTrackTime(player.position),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: format.isEmpty
                                ? null
                                : DecoratedBox(
                                    decoration: ShapeDecoration(
                                      color: chip,
                                      shape: const StadiumBorder(),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 3,
                                      ),
                                      child: Text(
                                        format,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: scheme.onPrimaryContainer,
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        Text(
                          formatTrackTime(player.duration),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: SizedBox(
                  height: 80,
                  child: Row(
                    children: [
                      _Transport(
                        key: const ValueKey('music-previous'),
                        tooltip: l10n.musicPrevious,
                        icon: Icons.skip_previous_rounded,
                        color: scheme.primary,
                        iconColor: scheme.onPrimary,
                        onTap: player.previous,
                      ),
                      const SizedBox(width: 6),
                      _Transport(
                        key: const ValueKey('music-toggle'),
                        tooltip:
                            player.playing ? l10n.musicPause : l10n.musicPlay,
                        icon: player.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        iconSize: 36,
                        color: scheme.tertiaryFixedDim,
                        iconColor: scheme.onTertiaryFixed,
                        // A circle while playing, a squarer tile when not.
                        corner: player.playing ? 60 : 26,
                        busy: player.buffering && !player.playing,
                        onTap: player.toggle,
                      ),
                      const SizedBox(width: 6),
                      _Transport(
                        key: const ValueKey('music-next'),
                        tooltip: l10n.musicNext,
                        icon: Icons.skip_next_rounded,
                        color: scheme.primary,
                        iconColor: scheme.onPrimary,
                        onTap: player.next,
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 6, 26, 18),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: scheme.surfaceContainer,
                    shape: const StadiumBorder(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: ClipPath(
                      clipper: const ShapeBorderClipper(shape: StadiumBorder()),
                      child: Row(
                        children: [
                          _Toggle(
                            key: const ValueKey('music-shuffle-toggle'),
                            tooltip: l10n.musicShuffle,
                            icon: Icons.shuffle_rounded,
                            active: player.shuffle,
                            color: scheme.primary,
                            onColor: scheme.onPrimary,
                            onTap: player.toggleShuffle,
                          ),
                          const SizedBox(width: 8),
                          _Toggle(
                            key: const ValueKey('music-repeat'),
                            tooltip: l10n.musicRepeat,
                            icon: player.repeat == RepeatMode.one
                                ? Icons.repeat_one_rounded
                                : Icons.repeat_rounded,
                            active: player.repeat != RepeatMode.off,
                            color: scheme.secondary,
                            onColor: scheme.onSecondary,
                            onTap: player.cycleRepeat,
                          ),
                          const SizedBox(width: 8),
                          _Toggle(
                            key: const ValueKey('music-like'),
                            tooltip: liked ? l10n.musicUnlike : l10n.musicLike,
                            icon: liked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            active: liked,
                            color: scheme.tertiary,
                            onColor: scheme.onTertiary,
                            onTap: () => library.setLiked(track, !liked),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small tinted button in the player's top bar.
class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onTap,
    this.width = 42,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: color,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: width,
              height: 42,
              child: Icon(
                icon,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          ),
        ),
      );
}

/// One of the three big transport buttons, which share the row's width.
class _Transport extends StatelessWidget {
  const _Transport({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.iconColor,
    required this.onTap,
    this.iconSize = 32,
    this.corner = 60,
    this.busy = false,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;
  final double iconSize;
  final double corner;
  final bool busy;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Tooltip(
          message: tooltip,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(corner),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                child: Center(
                  child: busy
                      ? SizedBox.square(
                          dimension: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: iconColor,
                          ),
                        )
                      : Icon(icon, size: iconSize, color: iconColor),
                ),
              ),
            ),
          ),
        ),
      );
}

/// One segment of the shuffle, repeat and like row.
class _Toggle extends StatelessWidget {
  const _Toggle({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.color,
    required this.onColor,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final bool active;
  final Color color;
  final Color onColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: 40,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: active ? color : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(active ? 20 : 8),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: Icon(
                icon,
                size: 24,
                color: active ? onColor : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// PixelMusic's seek bar: the played part is a wave that moves while the
/// song plays and lies flat when it is paused.
class WavySeekBar extends StatefulWidget {
  const WavySeekBar({
    super.key,
    required this.position,
    required this.duration,
    required this.playing,
    required this.onSeek,
  });

  final Duration position;
  final Duration duration;
  final bool playing;
  final ValueChanged<Duration> onSeek;

  @override
  State<WavySeekBar> createState() => _WavySeekBarState();
}

class _WavySeekBarState extends State<WavySeekBar>
    with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  /// Where the thumb is while it is being dragged, from 0 to 1.
  double? _drag;

  @override
  void initState() {
    super.initState();
    if (widget.playing) _wave.repeat();
  }

  @override
  void didUpdateWidget(WavySeekBar old) {
    super.didUpdateWidget(old);
    if (widget.playing == old.playing) return;
    widget.playing ? _wave.repeat() : _wave.stop();
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  double _fraction(double x, double width) =>
      width <= 0 ? 0 : (x / width).clamp(0.0, 1.0);

  void _finish() {
    final drag = _drag;
    if (drag == null) return;
    setState(() => _drag = null);
    widget.onSeek(widget.duration * drag);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = widget.duration.inMilliseconds;
    final enabled = total > 0;
    final value = _drag ??
        (enabled
            ? (widget.position.inMilliseconds / total).clamp(0.0, 1.0)
            : 0.0);
    return LayoutBuilder(
      builder: (context, box) => Semantics(
        slider: true,
        value: formatTrackTime(widget.duration * value),
        child: GestureDetector(
          key: const ValueKey('music-seek'),
          behavior: HitTestBehavior.opaque,
          onTapUp: enabled
              ? (tap) => widget.onSeek(
                    widget.duration *
                        _fraction(tap.localPosition.dx, box.maxWidth),
                  )
              : null,
          onHorizontalDragStart: enabled
              ? (drag) => setState(
                    () =>
                        _drag = _fraction(drag.localPosition.dx, box.maxWidth),
                  )
              : null,
          onHorizontalDragUpdate: enabled
              ? (drag) => setState(
                    () =>
                        _drag = _fraction(drag.localPosition.dx, box.maxWidth),
                  )
              : null,
          onHorizontalDragEnd: (_) => _finish(),
          onHorizontalDragCancel: _finish,
          child: SizedBox(
            height: 32,
            width: double.infinity,
            child: CustomPaint(
              painter: _WavePainter(
                value: value,
                phase: _wave,
                wavy: widget.playing && _drag == null,
                active: scheme.onPrimaryContainer,
                inactive: scheme.onPrimaryContainer.withOpacity(0.25),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.value,
    required this.phase,
    required this.wavy,
    required this.active,
    required this.inactive,
  }) : super(repaint: phase);

  final double value;
  final Animation<double> phase;
  final bool wavy;
  final Color active;
  final Color inactive;

  @override
  void paint(Canvas canvas, Size size) {
    const thumb = 7.0;
    final middle = size.height / 2;
    final at = thumb + (size.width - 2 * thumb) * value;
    canvas.drawLine(
      Offset(math.min(at + thumb + 4, size.width), middle),
      Offset(size.width, middle),
      Paint()
        ..color = inactive
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    final played = Path()..moveTo(0, middle);
    final amplitude = wavy ? 3.0 : 0.0;
    for (var x = 0.0; x <= at; x += 2) {
      // The wave flattens into the thumb so the two always meet.
      final fade = ((at - x) / 12).clamp(0.0, 1.0);
      played.lineTo(
        x,
        middle +
            amplitude *
                fade *
                math.sin(x / 28 * 2 * math.pi - phase.value * 2 * math.pi),
      );
    }
    canvas.drawPath(
      played,
      Paint()
        ..color = active
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(Offset(at, middle), thumb, Paint()..color = active);
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.value != value ||
      old.wavy != wavy ||
      old.active != active ||
      old.inactive != inactive;
}
