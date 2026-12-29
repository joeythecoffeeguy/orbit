import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:path/path.dart' as p;

import '../l10n/l10n.dart';
import '../library/favorites_store.dart';
import '../main.dart';
import '../sharing/share_service.dart';
import '../ui/motion.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../vault/thumbnail_cache.dart';
import '../vault/vault_service.dart';
import 'document_preview.dart';
import 'document_reader.dart';
import 'gallery_entry.dart';
import 'image_details.dart';
import 'media_view.dart';
import 'ocr_sheet.dart';
import 'pdf_view.dart';
import 'viewer_actions.dart';
import 'viewer_filmstrip.dart';
import 'viewer_preferences.dart';
import 'viewer_settings_sheet.dart';

const _imageExtensions = {
  '.png',
  '.jpg',
  '.jpeg',
  '.gif',
  '.webp',
  '.bmp',
  '.heic',
  '.heif',
};

const int _isolateThresholdBytes = 512 * 1024;
const int _maxBytesCacheTotal = 32 * 1024 * 1024;
const int _maxGalleryTransforms = 20;
const double _zoomLockScale = 1.02;

bool _isPdfName(String name) => p.extension(name).toLowerCase() == '.pdf';

class ViewerScreen extends ConsumerStatefulWidget {
  const ViewerScreen({
    super.key,
    required this.nodeId,
    required this.name,
    this.gallery,
    this.initialIndex = 0,
    this.shareService,
    this.heroTag,
  });

  final String nodeId;
  final String name;

  /// Optional ordered image list for left and right swipe navigation.
  final List<GalleryEntry>? gallery;
  final int initialIndex;

  /// Overrides the native outbound share bridge in tests.
  final ShareService? shareService;

  /// Optional Hero tag shared with the source thumbnail tile.
  final String? heroTag;

  @override
  ConsumerState<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends ConsumerState<ViewerScreen>
    with TickerProviderStateMixin {
  late final Future<Uint8List>? _bytes;
  late final TransformationController _transform;
  late final AnimationController _zoomController;
  late final AnimationController _dismissController;
  late final ShareService _shareService;
  late String _name;
  Animation<Matrix4>? _zoom;
  TransformationController? _zoomTarget;
  Offset _doubleTapPosition = Offset.zero;
  var _deleting = false;
  var _controlsVisible = true;
  late final List<GalleryEntry> _entries;
  var _galleryActive = false;
  var _currentIndex = 0;
  PageController? _pageController;
  final Map<String, Future<Uint8List>> _bytesCache = {};
  final Map<String, int> _bytesCacheSizes = {};
  var _bytesCacheTotal = 0;
  final Map<String, TransformationController> _galleryTransforms = {};
  var _zoomed = false;
  var _suppressZoomSync = false;
  var _quarterTurns = 0;
  var _mediaChromeVisible = true;
  var _prefs = const ViewerPreferences();
  var _prefsLoaded = false;
  var _isFavorite = false;
  var _favoriteBusy = false;
  final Set<int> _dismissPointers = {};
  int? _dismissPointer;
  Offset? _dismissStart;
  double _dismissLastY = 0;
  Duration _dismissLastTime = Duration.zero;
  double _dismissVelocity = 0;
  final ValueNotifier<double> _dismissOffsetNotifier = ValueNotifier<double>(0);
  double _dismissResetFrom = 0;
  double _dismissResetTo = 0;
  var _dismissCandidate = false;
  var _dismissDragging = false;
  var _dismissActive = false;
  var _dismissUpward = false;
  var _dismissSpringActive = false;
  var _dismissCompleting = false;
  var _restoreControlsAfterDismiss = false;
  Animation<double>? _routeAnimation;
  var _initialPreloadScheduled = false;
  var _initialPreloadDone = false;

  bool get _isImage =>
      _imageExtensions.contains(p.extension(widget.name).toLowerCase());

  bool get _isVideo =>
      mediaContentTypeFor(widget.name)?.startsWith('video/') ?? false;

  bool get _isAudio =>
      mediaContentTypeFor(widget.name)?.startsWith('audio/') ?? false;

  bool get _darkChrome => _isImage || _isVideo || _isAudio;

  GalleryEntry get _currentEntry => _entries.isEmpty
      ? GalleryEntry(nodeId: widget.nodeId, name: _name)
      : _entries[_currentIndex.clamp(0, _entries.length - 1)];

  String get _currentName => _galleryActive ? _currentEntry.name : _name;

  @visibleForTesting
  int get debugBytesCacheSize => _bytesCache.length;

  @visibleForTesting
  Set<String> get debugCachedNodeIds => _bytesCache.keys.toSet();

  TransformationController get _currentTransform =>
      _galleryActive ? _transformFor(_currentEntry.nodeId) : _transform;

  bool get _showPageIndicator => _galleryActive && _entries.length > 1;

  @override
  void initState() {
    super.initState();
    _name = widget.name;
    _shareService = widget.shareService ?? ShareService();
    final source = widget.gallery;
    _entries = _isImage && source != null && source.isNotEmpty
        ? source.toList()
        : <GalleryEntry>[];
    _galleryActive = _entries.isNotEmpty;
    if (_galleryActive) {
      final match =
          _entries.indexWhere((entry) => entry.nodeId == widget.nodeId);
      final requested = match >= 0 ? match : widget.initialIndex;
      _currentIndex = requested.clamp(0, _entries.length - 1);
      _pageController = PageController(initialPage: _currentIndex);
      // Immediately load only the current entry; defer neighbor preload until
      // the route transition completes.
      _bytesFor(_entries[_currentIndex]);
    }
    _bytes = !_galleryActive &&
            mediaContentTypeFor(widget.name) == null &&
            !_isPdfName(widget.name)
        ? ref.read(vaultServiceProvider).readFileBytes(widget.nodeId)
        : null;
    _transform = TransformationController();
    _zoomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )..addListener(() {
        final zoom = _zoom;
        final target = _zoomTarget;
        if (zoom != null && target != null) target.value = zoom.value;
      });
    _dismissController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )..addListener(_onDismissAnimation);
    unawaited(_loadViewerState());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_galleryActive || _initialPreloadDone || _initialPreloadScheduled) {
      return;
    }
    final route = ModalRoute.of(context);
    if (route != null && route.offstage) {
      // HeroController briefly marks a newly pushed route offstage with
      // kAlwaysCompleteAnimation during frame-0 measurement, then restores
      // offstage = false in its own post-frame callback. Inspect the real
      // transition animation after that callback runs.
      _initialPreloadScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _initialPreloadDone) return;
        _attachOrPreload(ModalRoute.of(context), inPostFrame: true);
      });
      return;
    }
    _attachOrPreload(route, inPostFrame: false);
  }

  void _attachOrPreload(
    ModalRoute<dynamic>? route, {
    required bool inPostFrame,
  }) {
    final animation = route?.animation;
    if (animation == null || animation.status == AnimationStatus.completed) {
      if (inPostFrame) {
        _initialPreloadDone = true;
        _preloadAround(_currentIndex);
      } else {
        _initialPreloadScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _initialPreloadDone) return;
          _initialPreloadDone = true;
          _preloadAround(_currentIndex);
        });
      }
    } else if (_routeAnimation != animation) {
      _detachRouteAnimation();
      _routeAnimation = animation;
      animation.addStatusListener(_onRouteAnimationStatus);
    }
  }

  void _onRouteAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _detachRouteAnimation();
      if (!mounted || _initialPreloadDone) return;
      _initialPreloadDone = true;
      _preloadAround(_currentIndex);
    } else if (status == AnimationStatus.dismissed) {
      _detachRouteAnimation();
    }
  }

  void _detachRouteAnimation() {
    _routeAnimation?.removeStatusListener(_onRouteAnimationStatus);
    _routeAnimation = null;
  }

  void _setDismissOffset(double nextOffset) {
    final isActive = nextOffset != 0;
    _dismissOffsetNotifier.value = nextOffset;
    if (_dismissActive != isActive) {
      _dismissActive = isActive;
      setState(() {});
    }
  }

  void _onDismissAnimation() {
    if (!mounted) return;
    final t = _dismissSpringActive
        ? _dismissController.value
        : Curves.easeOutCubic.transform(
            _dismissController.value.clamp(0.0, 1.0),
          );
    _setDismissOffset(
      _dismissResetFrom + (_dismissResetTo - _dismissResetFrom) * t,
    );
  }

  void _onDismissPointerDown(PointerDownEvent event) {
    if (!_isImage || _zoomed || _deleting || _dismissCompleting) return;
    _dismissPointers.add(event.pointer);
    if (_dismissPointers.length > 1) {
      _dismissCandidate = false;
      _dismissPointer = null;
      if (_dismissDragging) {
        _dismissDragging = false;
        _dismissUpward = false;
        _springBackDismiss();
      }
      return;
    }
    _dismissPointer = event.pointer;
    _dismissStart = event.position;
    _dismissLastY = event.position.dy;
    _dismissLastTime = event.timeStamp;
    _dismissVelocity = 0;
    _dismissCandidate = _dismissOffsetNotifier.value == 0;
    _dismissDragging = false;
    _dismissUpward = false;
    if (_dismissCandidate) {
      _dismissSpringActive = false;
      _dismissController.stop();
    }
  }

  void _onDismissPointerMove(PointerMoveEvent event) {
    if (!_dismissCandidate || _dismissPointer != event.pointer) return;
    final start = _dismissStart;
    if (start == null) return;
    final delta = event.position - start;
    if (!_dismissDragging) {
      if (delta.distance < 10) return;
      if (delta.dy.abs() <= delta.dx.abs() * 1.15) {
        _dismissCandidate = false;
        return;
      }
      _dismissDragging = true;
      _dismissUpward = delta.dy < 0;
      if (!_dismissUpward) {
        _restoreControlsAfterDismiss = _controlsVisible;
        if (_controlsVisible) {
          setState(() => _controlsVisible = false);
        }
      } else {
        _restoreControlsAfterDismiss = false;
      }
    }
    final dt = (event.timeStamp - _dismissLastTime).inMicroseconds / 1e6;
    if (dt > 0) {
      final instant = (event.position.dy - _dismissLastY) / dt;
      _dismissVelocity = _dismissVelocity == 0
          ? instant
          : _dismissVelocity * 0.45 + instant * 0.55;
    }
    _dismissLastY = event.position.dy;
    _dismissLastTime = event.timeStamp;
    final nextOffset = _dismissUpward
        ? (delta.dy * 0.28).clamp(-72.0, 0.0)
        : (delta.dy < 0 ? 0.0 : delta.dy);
    _setDismissOffset(nextOffset);
  }

  void _onDismissPointerUp(PointerUpEvent event) {
    _releaseDismissPointer(event.pointer);
  }

  void _onDismissPointerCancel(PointerCancelEvent event) {
    _releaseDismissPointer(event.pointer, cancelled: true);
  }

  void _releaseDismissPointer(int pointer, {bool cancelled = false}) {
    _dismissPointers.remove(pointer);
    if (_dismissPointer != pointer) return;
    _dismissPointer = null;
    final wasDragging = _dismissDragging;
    _dismissDragging = false;
    _dismissUpward = false;
    _dismissCandidate = false;
    if (!wasDragging || _dismissCompleting) return;
    final currentOffset = _dismissOffsetNotifier.value;
    if (currentOffset < 0) {
      final openDetails =
          !cancelled && (currentOffset <= -36 || _dismissVelocity < -700);
      _springBackDismiss();
      if (openDetails) {
        HapticFeedback.lightImpact();
        unawaited(_showDetails(_currentEntry));
      }
      return;
    }
    final threshold =
        (MediaQuery.sizeOf(context).height * 0.12).clamp(96.0, 180.0);
    final shouldDismiss =
        !cancelled && (currentOffset > threshold || _dismissVelocity > 900);
    if (shouldDismiss) {
      unawaited(_completeDismiss());
    } else {
      _springBackDismiss();
    }
  }

  void _springBackDismiss() {
    _restoreControlsAfterDismissIfNeeded();
    if (_dismissOffsetNotifier.value == 0 ||
        MediaQuery.of(context).disableAnimations) {
      if (_dismissOffsetNotifier.value != 0) _setDismissOffset(0);
      return;
    }
    _dismissResetFrom = _dismissOffsetNotifier.value;
    _dismissResetTo = 0;
    _dismissSpringActive = true;
    final simulation = SpringSimulation(
      OrbitMotion.springSnappy,
      0,
      1,
      0,
    );
    _dismissController.animateWith(simulation).whenComplete(() {
      if (!mounted || !_dismissSpringActive) return;
      _dismissSpringActive = false;
      if (_dismissOffsetNotifier.value != 0) _setDismissOffset(0);
    });
  }

  void _restoreControlsAfterDismissIfNeeded() {
    if (!_restoreControlsAfterDismiss) return;
    _restoreControlsAfterDismiss = false;
    if (mounted && !_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
  }

  Future<void> _completeDismiss() async {
    if (_dismissCompleting) return;
    _dismissCompleting = true;
    _dismissSpringActive = false;
    if (MediaQuery.of(context).disableAnimations) {
      Navigator.of(context).maybePop();
      return;
    }
    _dismissResetFrom = _dismissOffsetNotifier.value;
    _dismissResetTo = MediaQuery.sizeOf(context).height;
    await _dismissController.forward(from: 0);
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  Future<void> _loadViewerState() async {
    var prefs = const ViewerPreferences();
    try {
      prefs = await ViewerPreferencesStore(ref.read(databaseProvider)).load();
    } on Object {
      // Direct viewer tests may omit the database provider; defaults still work.
    }
    if (mounted) {
      setState(() {
        _prefs = prefs;
        _prefsLoaded = true;
      });
    }
    await _loadFavorite();
  }

  Future<void> _loadFavorite() async {
    final entry = _currentEntry;
    try {
      final store = FavoritesStore(ref.read(databaseProvider));
      final favorite = await store.isFavorite(entry.nodeId);
      if (!mounted || _currentEntry.nodeId != entry.nodeId) return;
      setState(() => _isFavorite = favorite);
    } on Object {
      // Favorite state is optional decoration; viewing never blocks on it.
    }
  }

  Future<void> _toggleFavorite() async {
    if (_favoriteBusy) return;
    final entry = _currentEntry;
    setState(() => _favoriteBusy = true);
    HapticFeedback.selectionClick();
    try {
      final favorite = await FavoritesStore(ref.read(databaseProvider))
          .toggleFavorite(entry.nodeId);
      if (!mounted) return;
      if (_currentEntry.nodeId == entry.nodeId) {
        setState(() => _isFavorite = favorite);
      }
    } on Object {
      if (mounted) _showToast(context.l10n.favoriteUpdateFailed);
    } finally {
      if (mounted) setState(() => _favoriteBusy = false);
    }
  }

  Future<bool> _saveViewerPreferences(ViewerPreferences next) async {
    final previous = _prefs;
    setState(() => _prefs = next);
    try {
      await ViewerPreferencesStore(ref.read(databaseProvider)).save(next);
      return true;
    } on Object {
      if (mounted) {
        setState(() => _prefs = previous);
        _showToast(context.l10n.viewerSettingsSaveFailed);
      }
      return false;
    }
  }

  Future<void> _openViewerSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ViewerSettingsSheet(
        initial: _prefs,
        onChanged: _saveViewerPreferences,
      ),
    );
  }

  @override
  void dispose() {
    _detachRouteAnimation();
    _pageController?.dispose();
    _zoomController.dispose();
    _dismissController.dispose();
    _dismissOffsetNotifier.dispose();
    for (final transform in _galleryTransforms.values) {
      transform.dispose();
    }
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final darkChrome = _darkChrome;
    final iconBrightness =
        darkChrome || OrbitColors.isDark ? Brightness.light : Brightness.dark;
    final darkSurface = darkChrome ? Colors.black : OrbitColors.background;
    final bytes = _bytes;
    final ocrEnabled = ref.watch(ocrEnabledProvider).valueOrNull ?? false;
    final canOcr = ocrEnabled && isOcrEligibleName(_currentName);
    var body = _galleryActive
        ? _galleryPreview(context, canOcr)
        : bytes == null
            ? _media(context, canOcr)
            : _preview(context, bytes, canOcr);
    if (_isImage) {
      final height = MediaQuery.sizeOf(context).height;
      body = Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onDismissPointerDown,
        onPointerMove: _onDismissPointerMove,
        onPointerUp: _onDismissPointerUp,
        onPointerCancel: _onDismissPointerCancel,
        child: ValueListenableBuilder<double>(
          valueListenable: _dismissOffsetNotifier,
          child: body,
          builder: (context, offset, child) {
            final progress =
                (offset.clamp(0.0, double.infinity) / (height * 0.45))
                    .clamp(0.0, 1.0);
            return Transform.translate(
              offset: Offset(0, offset),
              child: Transform.scale(
                scale: 1 - progress * 0.10,
                child: Opacity(
                  opacity: progress <= 0.001 ? 1.0 : 1 - progress * 0.50,
                  child: child,
                ),
              ),
            );
          },
        ),
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: iconBrightness,
        statusBarBrightness:
            OrbitColors.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: darkSurface,
        systemNavigationBarIconBrightness: iconBrightness,
      ),
      child: Scaffold(
        backgroundColor: darkSurface,
        body: body,
      ),
    );
  }

  Widget _preview(
    BuildContext context,
    Future<Uint8List> bytes,
    bool canOcr,
  ) {
    return FutureBuilder<Uint8List>(
      future: bytes,
      builder: (context, snapshot) {
        final data = snapshot.data;
        return Stack(
          children: [
            Positioned.fill(child: _content(context, snapshot)),
            if (_isImage && data != null) _zoomControls(context),
            if (_isImage) _imageBottomBar(context),
            _topChrome(context, canOcr),
          ],
        );
      },
    );
  }

  Widget _galleryPreview(BuildContext context, bool canOcr) {
    final entry = _currentEntry;
    final loadThumbnail = ref.read(vaultServiceProvider).thumbnailEntryFor;
    return FutureBuilder<Uint8List>(
      future: _bytesFor(entry),
      builder: (context, snapshot) {
        final data = snapshot.connectionState == ConnectionState.done
            ? snapshot.data
            : null;
        return Stack(
          children: [
            Positioned.fill(child: _galleryPager(context)),
            if (data != null) _zoomControls(context),
            _imageBottomBar(
              context,
              filmstrip:
                  _prefsLoaded && _prefs.showFilmstrip && _entries.length > 1
                      ? ViewerFilmstrip(
                          entries: _entries,
                          currentIndex: _currentIndex,
                          onSelect: _goToPage,
                          loadThumbnail: loadThumbnail,
                          enabled: !_zoomed && !_deleting,
                        )
                      : null,
            ),
            _topChrome(context, canOcr),
          ],
        );
      },
    );
  }

  Widget _galleryPager(BuildContext context) {
    return PageView.builder(
      key: const ValueKey('viewer-pager'),
      controller: _pageController,
      physics: _zoomed || _deleting || _dismissActive
          ? const NeverScrollableScrollPhysics()
          : null,
      scrollBehavior: ScrollConfiguration.of(context).copyWith(
        overscroll: false,
        scrollbars: false,
      ),
      itemCount: _entries.length,
      onPageChanged: _onPageChanged,
      itemBuilder: (context, index) => _galleryPage(context, _entries[index]),
    );
  }

  Widget _galleryPage(BuildContext context, GalleryEntry entry) {
    final l10n = context.l10n;
    return FutureBuilder<Uint8List>(
      key: ValueKey('viewer-page-${entry.nodeId}'),
      future: _bytesFor(entry),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _previewMessage(
            context,
            OrbitGlyph.lock,
            l10n.viewerOpenFailed,
            dark: true,
          );
        }
        final bytes = snapshot.data;
        if (bytes == null) {
          final thumb =
              ref.read(vaultServiceProvider).peekThumbnail(entry.nodeId);
          if (thumb != null) {
            return _thumbnailPlaceholder(
              context,
              thumb,
              heroTag: widget.heroTag != null && entry.nodeId == widget.nodeId
                  ? widget.heroTag
                  : null,
            );
          }
          return Center(
            child: Semantics(
              label: l10n.viewerOpeningFile,
              child: const CircularProgressIndicator(color: Colors.white),
            ),
          );
        }
        return _galleryImage(context, entry, bytes);
      },
    );
  }

  Widget _galleryImage(
    BuildContext context,
    GalleryEntry entry,
    Uint8List bytes,
  ) {
    final transform = _transformFor(entry.nodeId);
    final thumb = ref.read(vaultServiceProvider).peekThumbnail(entry.nodeId);
    Widget image = _previewImage(
      context,
      bytes,
      entry.name,
      placeholderThumb: thumb,
    );
    if (widget.heroTag != null && entry.nodeId == widget.nodeId) {
      image = Hero(tag: widget.heroTag!, child: image);
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _controlsVisible = !_controlsVisible),
      onDoubleTapDown: (details) => _doubleTapPosition = details.localPosition,
      onDoubleTap: () => _toggleZoom(transform),
      child: InteractiveViewer(
        transformationController: transform,
        minScale: 1,
        maxScale: 5,
        boundaryMargin: const EdgeInsets.all(80),
        clipBehavior: Clip.none,
        child: Center(
          child: RepaintBoundary(
            child: RotatedBox(
              key: const ValueKey('viewer-image-rotation'),
              quarterTurns: _quarterTurns,
              child: image,
            ),
          ),
        ),
      ),
    );
  }

  Future<Uint8List> _bytesFor(GalleryEntry entry) {
    final existing = _bytesCache.remove(entry.nodeId);
    if (existing != null) {
      _bytesCache[entry.nodeId] = existing;
      return existing;
    }
    final future = ref.read(vaultServiceProvider).readFileBytes(entry.nodeId);
    // Preloaded neighbours may fail before their page is built.
    future.ignore();
    _bytesCache[entry.nodeId] = future;
    unawaited(future.then((bytes) {
      if (!mounted || !identical(_bytesCache[entry.nodeId], future)) return;
      final previous = _bytesCacheSizes[entry.nodeId];
      if (previous != null) _bytesCacheTotal -= previous;
      _bytesCacheSizes[entry.nodeId] = bytes.lengthInBytes;
      _bytesCacheTotal += bytes.lengthInBytes;
      _evictBytesOverBudget();
    }, onError: (Object _) {}));
    return future;
  }

  void _removeBytesEntry(String nodeId) {
    _bytesCache.remove(nodeId);
    final size = _bytesCacheSizes.remove(nodeId);
    if (size != null) _bytesCacheTotal -= size;
  }

  void _evictBytesOverBudget() {
    while (_bytesCacheTotal > _maxBytesCacheTotal && _bytesCache.length > 1) {
      final oldestKey = _bytesCache.keys.firstWhere(
        (key) => key != _currentEntry.nodeId,
        orElse: () => _bytesCache.keys.first,
      );
      _removeBytesEntry(oldestKey);
    }
  }

  void _preloadAround(int index) {
    if (!mounted) return;
    for (var i = index - 1; i <= index + 1; i++) {
      if (i >= 0 && i < _entries.length) _bytesFor(_entries[i]);
    }
    _trimBytesCache(index);
  }

  void _trimBytesCache(int center) {
    if (_entries.isEmpty) {
      _bytesCache.clear();
      _bytesCacheSizes.clear();
      _bytesCacheTotal = 0;
      return;
    }
    final keep = <String>{
      for (var i = center - 2; i <= center + 2; i++)
        if (i >= 0 && i < _entries.length) _entries[i].nodeId,
    };
    final toRemove = [
      for (final nodeId in _bytesCache.keys)
        if (!keep.contains(nodeId)) nodeId,
    ];
    for (final nodeId in toRemove) {
      _removeBytesEntry(nodeId);
    }
    _evictBytesOverBudget();
  }

  void _onPageChanged(int index) {
    if (!_galleryActive || index == _currentIndex) return;
    if (index < 0 || index >= _entries.length) return;
    final previous = _currentEntry;
    _suppressZoomSync = true;
    _stopZoomAnimation();
    _galleryTransforms[previous.nodeId]?.value = Matrix4.identity();
    _currentIndex = index;
    _galleryTransforms[_currentEntry.nodeId]?.value = Matrix4.identity();
    _suppressZoomSync = false;
    _zoomed = false;
    if (!mounted) return;
    setState(() {
      _quarterTurns = 0;
      _isFavorite = false;
    });
    _preloadAround(index);
    _announcePage();
    unawaited(_loadFavorite());
  }

  void _announcePage() {
    if (!mounted || !_galleryActive || _entries.isEmpty) return;
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    SemanticsService.announce(
      context.l10n.viewerPageSemantics(
        _currentIndex + 1,
        _entries.length,
        _currentEntry.name,
      ),
      direction,
    );
  }

  void _goToPage(int index) {
    final controller = _pageController;
    if (controller == null || !controller.hasClients) return;
    final target = index.clamp(0, _entries.length - 1);
    if (target == _currentIndex) return;
    final fade = orbitFade(context);
    if (fade == Duration.zero) {
      controller.jumpToPage(target);
    } else {
      controller.animateToPage(
        target,
        duration: fade,
        curve: Curves.easeOutCubic,
      );
    }
  }

  TransformationController _transformFor(String nodeId) {
    final existing = _galleryTransforms.remove(nodeId);
    if (existing != null) {
      _galleryTransforms[nodeId] = existing;
      return existing;
    }
    final controller = TransformationController();
    controller.addListener(() => _onTransformChanged(controller));
    _galleryTransforms[nodeId] = controller;
    while (_galleryTransforms.length > _maxGalleryTransforms) {
      final oldestKey = _galleryTransforms.keys.firstWhere(
        (key) => key != _currentEntry.nodeId && key != nodeId,
        orElse: () => _galleryTransforms.keys.first,
      );
      _galleryTransforms.remove(oldestKey)?.dispose();
    }
    return controller;
  }

  void _onTransformChanged(TransformationController controller) {
    if (!mounted || !_galleryActive || _suppressZoomSync) return;
    if (controller != _currentTransform) return;
    final zoomed = controller.value.getMaxScaleOnAxis() > _zoomLockScale;
    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
  }

  Widget _zoomControls(BuildContext context) {
    final l10n = context.l10n;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 164,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: OrbitSpacing.four),
          child: Center(
            child: ValueListenableBuilder<Matrix4>(
              valueListenable: _currentTransform,
              builder: (context, matrix, child) {
                final scale = matrix.getMaxScaleOnAxis();
                final zoomed = scale > 1.02;
                if (!zoomed) return const SizedBox.shrink();
                return AnimatedOpacity(
                  opacity: _controlsVisible ? 1 : 0,
                  duration: orbitFade(context),
                  child: IgnorePointer(
                    ignoring: !_controlsVisible,
                    child: Container(
                      decoration: BoxDecoration(
                        color: OrbitViewerColors.menu.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(OrbitRadii.full),
                        border: Border.all(
                          color: OrbitViewerColors.divider,
                        ),
                      ),
                      padding: const EdgeInsets.only(left: 16),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _clampedLabel(
                            context,
                            '${(scale * 100).round()}%',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: OrbitViewerColors.text,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          IconButton(
                            key: const ValueKey('viewer-reset-zoom'),
                            tooltip: l10n.viewerResetZoom,
                            constraints: const BoxConstraints.tightFor(
                              width: 48,
                              height: 48,
                            ),
                            padding: EdgeInsets.zero,
                            onPressed: _resetZoom,
                            icon: const OrbitIcon(
                              OrbitGlyph.fit,
                              color: OrbitViewerColors.text,
                              size: 21,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _clampedLabel(
    BuildContext context,
    String text, {
    TextStyle? style,
  }) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Text(text, maxLines: 1, style: style),
    );
  }

  Widget _media(BuildContext context, bool canOcr) {
    if ((_isVideo || _isAudio) && !_prefsLoaded) {
      return Stack(
        children: [
          const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
          _topChrome(context, canOcr),
        ],
      );
    }
    return Stack(
      children: [
        Positioned.fill(
          child: _isPdfName(widget.name)
              ? PdfView(nodeId: widget.nodeId, name: widget.name)
              : MediaView(
                  nodeId: widget.nodeId,
                  name: widget.name,
                  autoPlay: _prefs.autoPlayVideo,
                  loopVideo: _prefs.loopVideo,
                  onControlsVisibilityChanged: _isVideo
                      ? (visible) {
                          if (!mounted || _mediaChromeVisible == visible) {
                            return;
                          }
                          setState(() => _mediaChromeVisible = visible);
                        }
                      : null,
                ),
        ),
        if (_deleting)
          const Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        _topChrome(context, canOcr),
      ],
    );
  }

  Future<void> _openOcr() async {
    final entry = _currentEntry;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: OrbitColors.settingsBackground,
      builder: (context) => OcrSheet(nodeId: entry.nodeId, name: entry.name),
    );
  }

  Future<ViewerItemMetadata> _loadMetadata(GalleryEntry entry) async {
    final root = context.l10n.tabLibrary;
    try {
      final db = ref.read(databaseProvider);
      return await loadViewerItemMetadata(db, entry.nodeId, rootLabel: root);
    } on Object {
      return ViewerItemMetadata(location: root);
    }
  }

  Future<void> _openActions() async {
    if (_deleting) return;
    final darkChrome = _darkChrome;
    final action = await showGeneralDialog<ViewerAction>(
      context: context,
      barrierDismissible: true,
      barrierLabel: context.l10n.viewerMoreTooltip,
      barrierColor: Colors.transparent,
      transitionDuration: orbitFade(context),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        final topInset = MediaQuery.paddingOf(dialogContext).top;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(dialogContext).pop(),
                child: ColoredBox(color: Colors.black.withOpacity(0.16)),
              ),
            ),
            Positioned(
              top: topInset + 60,
              right: 12,
              child: ViewerOverflowMenu(dark: darkChrome),
            ),
          ],
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            alignment: Alignment.topRight,
            scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    final entry = _currentEntry;
    switch (action) {
      case ViewerAction.rename:
        await _renameCurrent(entry);
      case ViewerAction.details:
        await _showDetails(entry);
      case ViewerAction.saveCopy:
        await _saveCopy(entry);
      case ViewerAction.share:
        await _shareOrOpen(entry, open: false);
      case ViewerAction.openWith:
        await _shareOrOpen(entry, open: true);
      case ViewerAction.history:
        await _showHistory(entry);
      case ViewerAction.delete:
        await _delete();
    }
  }

  void _rotateImage() {
    if (!_isImage) return;
    setState(() => _quarterTurns = (_quarterTurns + 1) % 4);
  }

  void _showToast(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!mounted) return;
    OrbitToast.show(
      context,
      message,
      actionLabel: actionLabel,
      onAction: onAction,
      bottomOffset: _isImage ? 152 : 0,
    );
  }

  Future<String?> _renameEntry(GalleryEntry entry, String newName) async {
    final fallback = context.l10n.libraryRenameFailed;
    try {
      await ref.read(vaultServiceProvider).rename(entry.nodeId, newName);
      return null;
    } on VaultServiceException catch (error) {
      return error.message;
    } on Object {
      return fallback;
    }
  }

  Future<void> _renameCurrent(GalleryEntry entry) async {
    final l10n = context.l10n;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(
        initialName: entry.name,
        onRename: (newName) => _renameEntry(entry, newName),
      ),
    );
    if (name == null || !mounted) return;
    setState(() {
      if (_galleryActive) {
        final index =
            _entries.indexWhere((item) => item.nodeId == entry.nodeId);
        if (index >= 0) {
          _entries[index] = GalleryEntry(
            nodeId: entry.nodeId,
            name: name,
          );
        }
      } else {
        _name = name;
      }
    });
    _showToast(l10n.libraryRenamed);
  }

  Future<ImageDimensions?> _dimensionsFor(GalleryEntry entry) async {
    try {
      final bytesFuture = _galleryActive ? _bytesFor(entry) : _bytes;
      if (bytesFuture == null) return null;
      return await decodeImageDimensions(await bytesFuture);
    } on Object {
      return null;
    }
  }

  Future<void> _showDetails(GalleryEntry entry) async {
    final metadata = _loadMetadata(entry);
    final dimensions = _isImage ? _dimensionsFor(entry) : null;
    final rename = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => ViewerDetailsSheet(
        name: entry.name,
        metadata: metadata,
        isImage: _isImage,
        dimensions: dimensions,
        nodeId: entry.nodeId,
        loadThumbnail: ref.read(vaultServiceProvider).thumbnailEntryFor,
      ),
    );
    if (rename == true && mounted && _currentEntry.nodeId == entry.nodeId) {
      await _renameCurrent(entry);
    }
  }

  Future<T> _withBusyDialog<T>(
    String label,
    Future<T> Function() action,
  ) async {
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: AlertDialog(
            key: const ValueKey('viewer-busy-dialog'),
            content: OrbitLoadingBlock(
              label: label,
              padding: const EdgeInsets.symmetric(vertical: OrbitSpacing.two),
            ),
          ),
        ),
      ),
    );
    try {
      return await action();
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
  }

  Future<void> _saveCopy(GalleryEntry entry) async {
    final l10n = context.l10n;
    String? target;
    try {
      target = await FilePicker.platform.getDirectoryPath(
        dialogTitle: l10n.librarySaveCopyDialogTitle,
      );
    } on Object {
      _showToast(l10n.folderPickerFailed);
      return;
    }
    if (target == null || target.trim().isEmpty || !mounted) return;
    final directory = target;
    try {
      String? savedName;
      await _withBusyDialog<void>(l10n.librarySaveCopy, () async {
        final service = ref.read(vaultServiceProvider);
        final safeName = p.basename(entry.name);
        var destination = File(p.join(directory, safeName));
        var suffix = 1;
        while (await destination.exists()) {
          final stem = p.basenameWithoutExtension(safeName);
          final ext = p.extension(safeName);
          destination = File(p.join(directory, '$stem ($suffix)$ext'));
          suffix++;
        }
        await service.exportNodeToFile(entry.nodeId, destination);
        savedName = p.basename(destination.path);
      });
      if (!mounted || savedName == null) return;
      _showToast(l10n.librarySaved(savedName!));
    } on VaultServiceException catch (error) {
      if (mounted) _showToast(error.message);
    } on Object {
      if (mounted) _showToast(l10n.librarySaveFailed);
    }
  }

  Future<String?> _runPlaintextAction(
    GalleryEntry entry, {
    required bool open,
  }) async {
    final l10n = context.l10n;
    final failure = open ? l10n.openFileFailed : l10n.shareFileFailed;
    File? decrypted;
    try {
      final appDir = ref.read(appDirectoryProvider);
      final tempDir = Directory(p.join(appDir.path, shareTempDirectoryName));
      await _clearShareTempDirectory(tempDir);
      decrypted = await ref.read(vaultServiceProvider).decryptToTempFile(
            entry.nodeId,
            directory: tempDir,
            fileName: entry.name,
          );
      final file = ShareFile(
        path: decrypted.path,
        mimeType: mimeTypeForName(entry.name),
      );
      final ok = open
          ? await _shareService.openFile(file)
          : await _shareService.shareFiles([file], title: entry.name);
      if (!ok) {
        await _cleanupTempFile(decrypted);
        return failure;
      }
      return null;
    } on VaultServiceException catch (error) {
      await _cleanupTempFile(decrypted);
      return error.message;
    } on ShareException catch (error) {
      await _cleanupTempFile(decrypted);
      return error.message;
    } on Object {
      await _cleanupTempFile(decrypted);
      return failure;
    }
  }

  Future<void> _shareOrOpen(
    GalleryEntry entry, {
    required bool open,
  }) async {
    final l10n = context.l10n;
    final result = await showDialog<Object>(
      context: context,
      builder: (dialogContext) => _PlaintextActionDialog(
        title: open
            ? l10n.viewerOpenAsPlaintextTitle
            : l10n.viewerShareAsPlaintextTitle,
        body: l10n.viewerPlaintextDialogBody(entry.name),
        confirmLabel: open ? l10n.actionOpen : l10n.actionShare,
        cancelKey:
            ValueKey(open ? 'viewer-open-cancel' : 'viewer-share-cancel'),
        confirmKey:
            ValueKey(open ? 'viewer-open-confirm' : 'viewer-share-confirm'),
        run: () => _runPlaintextAction(entry, open: open),
      ),
    );
    if (!mounted || result == null || result == false) return;
    if (result is String) _showToast(result);
  }

  Future<void> _clearShareTempDirectory(Directory directory) async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
    await directory.create(recursive: true);
  }

  Future<void> _cleanupTempFile(File? file) async {
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } on Object {
      // Native cleanup sweeps orbit-tmp on the next startup.
    }
  }

  Future<void> _showHistory(GalleryEntry entry) async {
    final history = ref.read(vaultServiceProvider).nodeHistory(entry.nodeId);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => ViewerHistorySheet(
        name: entry.name,
        history: history,
      ),
    );
  }

  Widget _topChrome(BuildContext context, bool canOcr) {
    Theme.of(context);
    final l10n = context.l10n;
    final darkChrome = _darkChrome;
    final scrim = darkChrome ? Colors.black : OrbitColors.background;
    final chromeVisible = _isVideo ? _mediaChromeVisible : _controlsVisible;
    final compact =
        _isVideo && MediaQuery.orientationOf(context) == Orientation.landscape;
    final buttonSize = compact ? 42.0 : 44.0;
    final rawActions = <Widget>[
      if (!_isImage && !_isVideo && !_isAudio)
        _chromeCircleButton(
          tooltip: l10n.actionDelete,
          glyph: OrbitGlyph.trash,
          size: buttonSize,
          onPressed: _deleting ? null : _delete,
          busy: _deleting,
        ),
      if (canOcr)
        _chromeCircleButton(
          key: const ValueKey('viewer-ocr'),
          tooltip: l10n.viewerOcrTooltip,
          glyph: OrbitGlyph.scan,
          size: buttonSize,
          onPressed: _deleting ? null : _openOcr,
        ),
      if (_isImage || _isVideo)
        _chromeCircleButton(
          key: const ValueKey('viewer-settings-button'),
          tooltip: l10n.viewerSettingsTooltip,
          glyph: OrbitGlyph.sliders,
          size: buttonSize,
          onPressed: _openViewerSettings,
        ),
      _chromeCircleButton(
        key: const ValueKey('viewer-more'),
        tooltip: l10n.viewerMoreTooltip,
        glyph: OrbitGlyph.more,
        size: buttonSize,
        onPressed: _deleting ? null : _openActions,
      ),
    ];
    final actions = <Widget>[
      for (var i = 0; i < rawActions.length; i++) ...[
        if (i > 0) const SizedBox(width: 4),
        rawActions[i],
      ],
    ];
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: !chromeVisible,
        child: AnimatedOpacity(
          opacity: chromeVisible ? 1 : 0,
          duration: orbitFade(context),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  scrim.withOpacity(darkChrome ? 0.55 : 0.92),
                  scrim.withOpacity(0),
                ],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: compact
                    ? const EdgeInsets.fromLTRB(10, 6, 10, 10)
                    : const EdgeInsets.fromLTRB(12, 8, 12, 20),
                child: Row(
                  children: [
                    _chromeCircleButton(
                      key: const ValueKey('viewer-back'),
                      tooltip: l10n.actionBack,
                      glyph: OrbitGlyph.back,
                      size: buttonSize,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: OrbitSpacing.two),
                    Expanded(
                      child: _showPageIndicator && !compact
                          ? Center(child: _pageIndicator(context))
                          : const SizedBox.shrink(),
                    ),
                    if (compact) const Spacer(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: actions,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One calm circular chrome button over media: a subtle translucent
  /// dark fill (or the quiet settings surface over documents), a hairline
  /// rim, and a 21dp monochrome glyph. Back and trailing actions share
  /// this exact treatment so the top bar reads as one balanced row.
  Widget _chromeCircleButton({
    Key? key,
    required String tooltip,
    required OrbitGlyph glyph,
    required VoidCallback? onPressed,
    double size = 44,
    bool busy = false,
  }) {
    final darkChrome = _darkChrome;
    final fill = darkChrome
        ? OrbitViewerColors.menu.withOpacity(0.92)
        : OrbitColors.settingsSubtleButton;
    final border =
        darkChrome ? OrbitViewerColors.divider : OrbitColors.settingsCardBorder;
    final iconColor =
        darkChrome ? OrbitViewerColors.text : OrbitColors.textPrimary;
    const hitSize = 48.0;
    return SizedBox(
      width: hitSize,
      height: hitSize,
      child: IconButton(
        key: key,
        tooltip: tooltip,
        onPressed: onPressed,
        constraints: const BoxConstraints.tightFor(
          width: hitSize,
          height: hitSize,
        ),
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(hitSize),
          minimumSize: const Size.square(hitSize),
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
        ),
        icon: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(color: border),
          ),
          alignment: Alignment.center,
          child: busy
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: iconColor,
                  ),
                )
              : OrbitIcon(
                  glyph,
                  size: 21,
                  color: onPressed == null
                      ? iconColor.withOpacity(0.38)
                      : iconColor,
                ),
        ),
      ),
    );
  }

  Widget _imageBottomBar(BuildContext context, {ViewerFilmstrip? filmstrip}) {
    final l10n = context.l10n;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        ignoring: !_controlsVisible,
        child: AnimatedOpacity(
          opacity: _controlsVisible ? 1 : 0,
          duration: orbitFade(context),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Colors.black.withOpacity(0.75),
                  Colors.black.withOpacity(0),
                ],
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 36, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (filmstrip != null) filmstrip,
                    if (filmstrip != null) const SizedBox(height: 10),
                    Center(
                      child: Material(
                        color: OrbitViewerColors.menu.withOpacity(0.94),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(OrbitRadii.full),
                          side: const BorderSide(
                            color: OrbitViewerColors.divider,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _pillButton(
                                key: const ValueKey('viewer-favorite'),
                                tooltip: _isFavorite
                                    ? l10n.favoriteRemoveShort
                                    : l10n.actionFavorite,
                                glyph: OrbitGlyph.heart,
                                filled: _isFavorite,
                                color: _isFavorite
                                    ? OrbitViewerColors.accent
                                    : OrbitViewerColors.text,
                                onPressed: _favoriteBusy || _deleting
                                    ? null
                                    : _toggleFavorite,
                              ),
                              _pillButton(
                                key: const ValueKey('viewer-rotate'),
                                tooltip: l10n.viewerRotateTooltip,
                                glyph: OrbitGlyph.rotate,
                                onPressed: _deleting ? null : _rotateImage,
                              ),
                              _pillButton(
                                key: const ValueKey('viewer-details'),
                                tooltip: l10n.actionDetails,
                                glyph: OrbitGlyph.details,
                                onPressed: _deleting
                                    ? null
                                    : () => _showDetails(_currentEntry),
                              ),
                              _pillButton(
                                key: const ValueKey('viewer-share'),
                                tooltip: l10n.actionShare,
                                glyph: OrbitGlyph.share,
                                onPressed: _deleting
                                    ? null
                                    : () => _shareOrOpen(
                                          _currentEntry,
                                          open: false,
                                        ),
                              ),
                              _pillButton(
                                key: const ValueKey('viewer-delete'),
                                tooltip: l10n.actionDelete,
                                glyph: OrbitGlyph.trash,
                                onPressed: _deleting ? null : _delete,
                                busy: _deleting,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pillButton({
    Key? key,
    required String tooltip,
    required OrbitGlyph glyph,
    required VoidCallback? onPressed,
    bool filled = false,
    Color color = OrbitViewerColors.text,
    bool busy = false,
  }) {
    return IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: OrbitViewerColors.text,
              ),
            )
          : OrbitIcon(
              glyph,
              size: 21,
              filled: filled,
              color: onPressed == null ? color.withOpacity(0.38) : color,
            ),
    );
  }

  Widget _pageIndicator(BuildContext context) {
    final current = _currentIndex + 1;
    final total = _entries.length;
    final l10n = context.l10n;
    return Semantics(
      key: const ValueKey('viewer-page-indicator'),
      container: true,
      label: l10n.viewerPageSemantics(current, total, _currentEntry.name),
      child: ExcludeSemantics(
        child: Container(
          decoration: BoxDecoration(
            color: OrbitViewerColors.menu.withOpacity(0.72),
            borderRadius: BorderRadius.circular(OrbitRadii.full),
            border: Border.all(color: OrbitViewerColors.divider),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: OrbitSpacing.three,
            vertical: 5,
          ),
          child: AnimatedSwitcher(
            duration: orbitFade(context),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.center,
              children: [
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            ),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.35),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              l10n.viewerPageIndicator(current, total),
              key: ValueKey('viewer-page-$current-$total'),
              style: orbitTabularStyle(
                Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 13,
                      color: OrbitViewerColors.text.withOpacity(0.92),
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    AsyncSnapshot<Uint8List> snapshot,
  ) {
    final l10n = context.l10n;
    if (snapshot.hasError) {
      return _previewMessage(
        context,
        OrbitGlyph.lock,
        l10n.viewerOpenFailed,
        dark: _isImage,
      );
    }
    final bytes = snapshot.data;
    if (bytes == null) {
      if (_isImage) {
        final thumb =
            ref.read(vaultServiceProvider).peekThumbnail(widget.nodeId);
        if (thumb != null) {
          return _thumbnailPlaceholder(
            context,
            thumb,
            heroTag: widget.heroTag,
          );
        }
      }
      return Center(
        child: Semantics(
          label: l10n.viewerOpeningFile,
          child: CircularProgressIndicator(
            color: _isImage ? Colors.white : null,
          ),
        ),
      );
    }
    final extension = p.extension(widget.name).toLowerCase();
    if (_imageExtensions.contains(extension)) {
      return _image(context, bytes);
    }
    if (isSvgPreviewName(widget.name)) {
      return _svgPreview(context, bytes);
    }
    return _DocumentBody(name: _currentName, bytes: bytes);
  }

  Widget _thumbnailPlaceholder(
    BuildContext context,
    ThumbnailEntry entry, {
    String? heroTag,
  }) {
    final l10n = context.l10n;
    // Scale the cached thumbnail to the full viewport box so it matches the
    // final image bounds instead of flashing at its tiny intrinsic pixel size.
    // Intentionally omit semanticLabel so tests and semantics only match the
    // full-resolution image once decrypted.
    Widget placeholder = SizedBox.expand(
      child: Image.memory(
        entry.jpegBytes,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.low,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (context, error, stack) => const Center(
          child: CircularProgressIndicator(color: OrbitViewerColors.text),
        ),
      ),
    );
    if (heroTag != null) {
      placeholder = Hero(tag: heroTag, child: placeholder);
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _controlsVisible = !_controlsVisible),
      child: Semantics(
        label: l10n.viewerOpeningFile,
        child: placeholder,
      ),
    );
  }

  Widget _previewImage(
    BuildContext context,
    Uint8List bytes,
    String semanticLabel, {
    ThumbnailEntry? placeholderThumb,
  }) {
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    // Cap decoded dimensions to screen device pixels (max 2048) to keep memory
    // bounded and frame decoding fast.
    final maxWidth = (size.width * dpr).round().clamp(1, 2048);
    final maxHeight = (size.height * dpr).round().clamp(1, 2048);
    return _SmoothPreviewImage(
      image: ResizeImage(
        MemoryImage(bytes),
        width: maxWidth,
        height: maxHeight,
        policy: ResizeImagePolicy.fit,
      ),
      semanticLabel: semanticLabel,
      placeholderThumb: placeholderThumb,
      errorBuilder: (context, error, stack) => ColoredBox(
        color: Colors.black,
        child: _previewMessage(
          context,
          OrbitGlyph.image,
          context.l10n.viewerShowImageFailed,
          dark: true,
        ),
      ),
    );
  }

  Widget _svgPreview(BuildContext context, Uint8List bytes) {
    final fallback = buildDocumentPreview(widget.name, bytes);
    if (bytes.length >= maxTextPreviewBytes) {
      return DocumentPreviewView(preview: fallback);
    }
    final source = utf8.decode(bytes, allowMalformed: true);
    if (!source.toLowerCase().contains('<svg')) {
      return DocumentPreviewView(preview: fallback);
    }
    return InteractiveViewer(
      minScale: 1,
      maxScale: 5,
      boundaryMargin: const EdgeInsets.all(80),
      clipBehavior: Clip.none,
      child: Center(
        child: SvgPicture.string(
          source,
          fit: BoxFit.contain,
          semanticsLabel: widget.name,
          errorBuilder: (context, error, stack) =>
              DocumentPreviewView(preview: fallback),
        ),
      ),
    );
  }

  Widget _image(BuildContext context, Uint8List bytes) {
    final thumb = ref.read(vaultServiceProvider).peekThumbnail(widget.nodeId);
    Widget image = _previewImage(
      context,
      bytes,
      _currentName,
      placeholderThumb: thumb,
    );
    if (widget.heroTag != null) {
      image = Hero(tag: widget.heroTag!, child: image);
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _controlsVisible = !_controlsVisible),
      onDoubleTapDown: (details) => _doubleTapPosition = details.localPosition,
      onDoubleTap: () => _toggleZoom(),
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: 1,
        maxScale: 5,
        boundaryMargin: const EdgeInsets.all(80),
        clipBehavior: Clip.none,
        child: Center(
          child: RepaintBoundary(
            child: RotatedBox(
              key: const ValueKey('viewer-image-rotation'),
              quarterTurns: _quarterTurns,
              child: image,
            ),
          ),
        ),
      ),
    );
  }

  bool _controllerZoomed(TransformationController controller) =>
      controller.value.getMaxScaleOnAxis() > 1.01;

  void _resetZoom() {
    final controller = _currentTransform;
    if (!_controllerZoomed(controller)) return;
    _animateZoom(controller, Matrix4.identity());
  }

  void _toggleZoom([TransformationController? controller]) {
    final target = controller ?? _currentTransform;
    final zoomed = _controllerZoomed(target);
    final matrix = zoomed
        ? Matrix4.identity()
        : (Matrix4.identity()
          ..translate(
            -_doubleTapPosition.dx * 1.5,
            -_doubleTapPosition.dy * 1.5,
          )
          ..scale(2.5));
    _animateZoom(target, matrix);
  }

  void _animateZoom(TransformationController controller, Matrix4 target) {
    final fade = orbitFade(context);
    if (fade == Duration.zero) {
      controller.value = target;
      return;
    }
    _zoomController.stop();
    _zoomTarget = controller;
    _zoomController.duration = fade;
    _zoom = Matrix4Tween(
      begin: controller.value,
      end: target,
    ).animate(
      CurvedAnimation(parent: _zoomController, curve: Curves.easeOutCubic),
    );
    _zoomController.forward(from: 0);
  }

  void _stopZoomAnimation() {
    _zoomController.stop();
    _zoom = null;
    _zoomTarget = null;
  }

  Future<void> _delete() async {
    if (_deleting) return;
    final gallery = _galleryActive;
    final entry = _currentEntry;
    final l10n = context.l10n;
    final confirmed = await OrbitConfirmDialog.show(
      context,
      key: const ValueKey('viewer-delete-confirm'),
      confirmKey: const ValueKey('viewer-delete-confirm-action'),
      cancelKey: const ValueKey('viewer-delete-confirm-cancel'),
      title: l10n.deleteConfirmTitle,
      body: l10n.deleteConfirmSingleBody(entry.name),
      confirmLabel: l10n.deleteConfirmAction,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _deleting = true);
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(vaultServiceProvider);
    try {
      await service.delete(entry.nodeId);
      if (!mounted) return;
      _showToast(
        l10n.movedToTrash,
        actionLabel: l10n.actionUndo,
        onAction: () => _undoDelete(
          service,
          messenger,
          entry.nodeId,
          entry.name,
          l10n,
        ),
      );
      if (!gallery) {
        Navigator.of(context).pop(true);
        return;
      }
      final remaining = _entries.length - 1;
      if (remaining <= 0) {
        Navigator.of(context).pop(true);
        return;
      }
      _removeGalleryEntry(entry.nodeId);
    } on Object {
      if (!mounted) return;
      setState(() => _deleting = false);
      _showToast(l10n.viewerDeleteFailed);
    }
  }

  void _removeGalleryEntry(String nodeId) {
    final removedIndex = _entries.indexWhere((entry) => entry.nodeId == nodeId);
    if (removedIndex == -1) return;
    final remaining = _entries.length - 1;
    var nextIndex = _currentIndex;
    if (removedIndex < _currentIndex) {
      nextIndex = _currentIndex - 1;
    }
    if (removedIndex == _currentIndex) {
      nextIndex = removedIndex < remaining ? removedIndex : removedIndex - 1;
    }
    _suppressZoomSync = true;
    _stopZoomAnimation();
    _removeBytesEntry(nodeId);
    _galleryTransforms.remove(nodeId)?.dispose();
    setState(() {
      _entries.removeAt(removedIndex);
      _currentIndex = nextIndex;
      _zoomed = false;
      _deleting = false;
      _quarterTurns = 0;
      _isFavorite = false;
    });
    _galleryTransforms[_currentEntry.nodeId]?.value = Matrix4.identity();
    _suppressZoomSync = false;
    final controller = _pageController;
    if (controller != null && controller.hasClients) {
      final shown = controller.page?.round() ?? _currentIndex;
      if (shown != _currentIndex) controller.jumpToPage(_currentIndex);
    }
    _preloadAround(_currentIndex);
    _announcePage();
    unawaited(_loadFavorite());
  }

  Future<void> _undoDelete(
    VaultService service,
    ScaffoldMessengerState messenger,
    String nodeId,
    String name,
    AppLocalizations l10n,
  ) async {
    OrbitToast.showOn(
      messenger,
      l10n.actionRestore,
      duration: const Duration(minutes: 1),
    );
    try {
      await service.restoreNode(nodeId);
      OrbitToast.showOn(messenger, l10n.libraryRestored(name));
    } on VaultServiceException catch (error) {
      OrbitToast.showOn(messenger, error.message);
    } on Object {
      OrbitToast.showOn(messenger, l10n.viewerRestoreFailed);
    }
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initialName, required this.onRename});

  final String initialName;
  final Future<String?> Function(String name) onRename;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller;
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _controller.text.trim();
    if (name.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onRename(name);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(name);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(l10n.actionRename),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const ValueKey('rename-field'),
            controller: _controller,
            autofocus: true,
            enabled: !_busy,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(labelText: l10n.libraryRenameNameLabel),
            onFieldSubmitted: (_) => unawaited(_submit()),
          ),
          if (_error != null) ...[
            const SizedBox(height: OrbitSpacing.two),
            Text(
              _error!,
              key: const ValueKey('rename-error'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: OrbitColors.danger,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('rename-cancel'),
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        OrbitBusyButton(
          key: const ValueKey('rename-save'),
          busy: _busy,
          onPressed: _submit,
          child: Text(l10n.actionRename),
        ),
      ],
    );
  }
}

class _PlaintextActionDialog extends StatefulWidget {
  const _PlaintextActionDialog({
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.cancelKey,
    required this.confirmKey,
    required this.run,
  });

  final String title;
  final String body;
  final String confirmLabel;
  final Key cancelKey;
  final Key confirmKey;
  final Future<String?> Function() run;

  @override
  State<_PlaintextActionDialog> createState() => _PlaintextActionDialogState();
}

class _PlaintextActionDialogState extends State<_PlaintextActionDialog> {
  var _busy = false;

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() => _busy = true);
    final error = await widget.run();
    if (!mounted) return;
    Navigator.of(context).pop(error ?? true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.title),
      content: Text(widget.body),
      actions: [
        TextButton(
          key: widget.cancelKey,
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.actionCancel),
        ),
        OrbitBusyButton(
          key: widget.confirmKey,
          busy: _busy,
          onPressed: _confirm,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _DocumentBody extends StatefulWidget {
  const _DocumentBody({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  @override
  State<_DocumentBody> createState() => _DocumentBodyState();
}

class _DocumentBodyState extends State<_DocumentBody> {
  DocumentPreview? _preview;
  Future<DocumentPreview>? _pending;

  @override
  void initState() {
    super.initState();
    if (widget.bytes.length > _isolateThresholdBytes) {
      final name = widget.name;
      final bytes = widget.bytes;
      _pending = Isolate.run(() => buildDocumentPreview(name, bytes));
    } else {
      _preview = buildDocumentPreview(widget.name, widget.bytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final preview = _preview;
    if (preview != null) {
      return DocumentPreviewView(preview: preview);
    }
    return FutureBuilder<DocumentPreview>(
      future: _pending,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _previewMessage(
            context,
            OrbitGlyph.lock,
            l10n.viewerReadFileFailed,
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return Center(
            child: Semantics(
              label: l10n.viewerReadingDocument,
              child: const CircularProgressIndicator(),
            ),
          );
        }
        return DocumentPreviewView(preview: data);
      },
    );
  }
}

Widget _previewMessage(
  BuildContext context,
  OrbitGlyph icon,
  String title, {
  String? detail,
  bool dark = false,
}) {
  final foreground = dark ? OrbitViewerColors.text : OrbitColors.textSecondary;
  return Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        OrbitSpacing.six,
        108,
        OrbitSpacing.six,
        OrbitSpacing.six,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          OrbitIcon(icon, size: 36, color: foreground),
          const SizedBox(height: OrbitSpacing.three),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: dark ? OrbitViewerColors.text : null,
                ),
          ),
          if (detail != null) ...[
            const SizedBox(height: OrbitSpacing.one),
            Text(
              detail,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: dark ? OrbitViewerColors.textMuted : null,
                  ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Crossfades a decrypted full-resolution image over its cached thumbnail
/// inside a consistent viewport-fitted box so there is no black flash or
/// layout jump. The thumbnail stays mounted underneath until the full image
/// has decoded and the 120ms opacity fade finishes (or swaps immediately when
/// reduced motion is enabled).
class _SmoothPreviewImage extends StatefulWidget {
  const _SmoothPreviewImage({
    required this.image,
    required this.semanticLabel,
    this.placeholderThumb,
    required this.errorBuilder,
  });

  final ImageProvider image;
  final String semanticLabel;
  final ThumbnailEntry? placeholderThumb;
  final ImageErrorWidgetBuilder errorBuilder;

  @override
  State<_SmoothPreviewImage> createState() => _SmoothPreviewImageState();
}

class _SmoothPreviewImageState extends State<_SmoothPreviewImage> {
  bool _fullReady = false;
  bool _sawNullFrame = false;
  bool _thumbDismissed = false;
  bool _syncLoaded = false;

  @override
  void didUpdateWidget(covariant _SmoothPreviewImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) {
      _fullReady = false;
      _sawNullFrame = false;
      _thumbDismissed = false;
      _syncLoaded = false;
    }
  }

  void _markReady({required bool synchronous, required bool immediateDrop}) {
    if (_fullReady && (_thumbDismissed || !immediateDrop)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _fullReady = true;
        if (synchronous) _syncLoaded = true;
        if (immediateDrop) _thumbDismissed = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final thumb = widget.placeholderThumb;
    final showThumb = thumb != null && !_thumbDismissed && !_syncLoaded;
    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          if (showThumb)
            Image.memory(
              thumb.jpegBytes,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          Image(
            image: widget.image,
            semanticLabel: widget.semanticLabel,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) {
                if (!_syncLoaded || !_thumbDismissed) {
                  _markReady(synchronous: true, immediateDrop: true);
                }
                return child;
              }
              final ready = frame != null;
              if (!ready) _sawNullFrame = true;
              if (ready && !_fullReady) {
                _markReady(
                  synchronous: false,
                  immediateDrop: disableAnimations || !_sawNullFrame,
                );
              }
              if (thumb == null) return child;
              if (disableAnimations || !_sawNullFrame) {
                return ready ? child : const SizedBox.shrink();
              }
              return AnimatedOpacity(
                opacity: ready ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                onEnd: () {
                  if (ready && mounted && !_thumbDismissed) {
                    setState(() => _thumbDismissed = true);
                  }
                },
                child: child,
              );
            },
            errorBuilder: (context, error, stack) {
              if (!_thumbDismissed) {
                _markReady(synchronous: false, immediateDrop: true);
              }
              return widget.errorBuilder(context, error, stack);
            },
          ),
        ],
      ),
    );
  }
}
