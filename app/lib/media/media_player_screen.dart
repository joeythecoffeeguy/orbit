import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/tokens.dart';
import '../viewer/media_view.dart';
import 'media_library.dart';
import 'media_models.dart';
import 'media_providers.dart';

/// Plays a channel video, marks it watched and moves on to the next episode.
class MediaPlayerScreen extends ConsumerStatefulWidget {
  const MediaPlayerScreen({super.key, required this.item});

  final MediaItem item;

  @override
  ConsumerState<MediaPlayerScreen> createState() => _MediaPlayerScreenState();
}

class _MediaPlayerScreenState extends ConsumerState<MediaPlayerScreen> {
  static const _offerBefore = Duration(seconds: 40);
  static const _countFrom = 5;

  /// Null for one frame between episodes: there is one native player, so the
  /// old view has to let go before the new one asks for it.
  late MediaItem? _item = widget.item;
  MediaItem? _next;
  bool _offer = false;
  bool _marked = false;
  bool _stayed = false;
  int? _countdown;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _onProgress(Duration position, Duration duration, bool completed) {
    final item = _item;
    if (item == null || duration <= Duration.zero || !mounted) return;
    final library = ref.read(mediaLibraryProvider);
    if (!_marked &&
        (completed ||
            position.inMilliseconds >= duration.inMilliseconds * watchedAt)) {
      _marked = true;
      unawaited(library.setWatched(item, true));
    }
    final next = library.nextEpisode(item);
    final offer =
        next != null && (completed || duration - position <= _offerBefore);
    if (offer != _offer) {
      setState(() {
        _offer = offer;
        _next = next;
      });
    }
    if (completed && next != null && !_stayed && _timer == null) {
      setState(() => _countdown = _countFrom);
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
    if (next == null) return;
    _timer?.cancel();
    _timer = null;
    setState(() {
      _item = null;
      _next = null;
      _offer = false;
      _marked = false;
      _stayed = false;
      _countdown = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _item = next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final source = ref.watch(mediaLibraryProvider.select((l) => l.source));
    final l10n = context.l10n;
    final countdown = _countdown;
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
