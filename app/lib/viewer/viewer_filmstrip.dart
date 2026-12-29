import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../ui/components.dart';
import '../ui/orbit_icons.dart';
import '../ui/tokens.dart';
import 'gallery_entry.dart';

/// Horizontal thumbnail rail with previous/next arrows for quick gallery jumps.
class ViewerFilmstrip extends StatefulWidget {
  const ViewerFilmstrip({
    super.key,
    required this.entries,
    required this.currentIndex,
    required this.onSelect,
    required this.loadThumbnail,
    this.enabled = true,
  });

  final List<GalleryEntry> entries;
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final ThumbnailLoader loadThumbnail;
  final bool enabled;

  @override
  State<ViewerFilmstrip> createState() => _ViewerFilmstripState();
}

class _ViewerFilmstripState extends State<ViewerFilmstrip> {
  static const double _itemExtent = 64;
  static const double _thumbWidth = 54;
  static const double _thumbHeight = 60;

  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _reveal(animate: false));
  }

  @override
  void didUpdateWidget(covariant ViewerFilmstrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex ||
        oldWidget.entries.length != widget.entries.length) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _reveal(animate: true));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reveal({required bool animate}) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final viewport = position.viewportDimension;
    final target =
        (widget.currentIndex * _itemExtent - (viewport - _itemExtent) / 2)
            .clamp(0.0, position.maxScrollExtent)
            .toDouble();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (!animate || reduceMotion) {
      _scroll.jumpTo(target);
      return;
    }
    _scroll.animateTo(
      target,
      duration: orbitFade(context),
      curve: Curves.easeOutCubic,
    );
  }

  void _select(int index) {
    if (!widget.enabled || index == widget.currentIndex) return;
    HapticFeedback.selectionClick();
    widget.onSelect(index);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canGoBack = widget.enabled && widget.currentIndex > 0;
    final canGoForward =
        widget.enabled && widget.currentIndex < widget.entries.length - 1;
    return SizedBox(
      height: 64,
      child: Row(
        children: [
          _ArrowButton(
            buttonKey: const ValueKey('viewer-prev'),
            tooltip: l10n.viewerPreviousImage,
            glyph: OrbitGlyph.chevronLeft,
            onPressed:
                canGoBack ? () => _select(widget.currentIndex - 1) : null,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: ListView.builder(
              key: const ValueKey('viewer-filmstrip'),
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              cacheExtent: 256,
              itemExtent: _itemExtent,
              itemCount: widget.entries.length,
              itemBuilder: (context, index) => RepaintBoundary(
                child: _FilmItem(
                  entry: widget.entries[index],
                  index: index,
                  total: widget.entries.length,
                  selected: index == widget.currentIndex,
                  enabled: widget.enabled,
                  loadThumbnail: widget.loadThumbnail,
                  onTap: () => _select(index),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          _ArrowButton(
            buttonKey: const ValueKey('viewer-next'),
            tooltip: l10n.viewerNextImage,
            glyph: OrbitGlyph.chevronRight,
            onPressed:
                canGoForward ? () => _select(widget.currentIndex + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({
    required this.buttonKey,
    required this.tooltip,
    required this.glyph,
    required this.onPressed,
  });

  final Key buttonKey;
  final String tooltip;
  final OrbitGlyph glyph;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // The hit target stays at the 48dp accessibility floor while the
    // visible rim is a quieter 40dp circle centered inside it.
    return IconButton(
      key: buttonKey,
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: OrbitViewerColors.menu.withOpacity(
            onPressed == null ? 0.5 : 0.85,
          ),
          shape: BoxShape.circle,
          border: Border.all(color: OrbitViewerColors.divider),
        ),
        child: OrbitIcon(
          glyph,
          size: 19,
          color: onPressed == null
              ? OrbitViewerColors.text.withOpacity(0.28)
              : OrbitViewerColors.text.withOpacity(0.85),
        ),
      ),
    );
  }
}

class _FilmItem extends StatelessWidget {
  const _FilmItem({
    required this.entry,
    required this.index,
    required this.total,
    required this.selected,
    required this.enabled,
    required this.loadThumbnail,
    required this.onTap,
  });

  final GalleryEntry entry;
  final int index;
  final int total;
  final bool selected;
  final bool enabled;
  final ThumbnailLoader loadThumbnail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: l10n.viewerThumbnailSemantics(index + 1, total, entry.name),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(right: 10),
          child: GestureDetector(
            key: ValueKey('viewer-film-${entry.nodeId}'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Center(
              child: AnimatedContainer(
                duration: orbitFade(context),
                width: _ViewerFilmstripState._thumbWidth,
                height: _ViewerFilmstripState._thumbHeight,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected
                        ? OrbitViewerColors.text.withOpacity(0.9)
                        : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Opacity(
                  opacity: selected ? 1 : 0.62,
                  child: ThumbnailImage(
                    nodeId: entry.nodeId,
                    name: entry.name,
                    width: _ViewerFilmstripState._thumbWidth - 7,
                    height: _ViewerFilmstripState._thumbHeight - 7,
                    borderRadius: 8,
                    loadThumbnail: loadThumbnail,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
