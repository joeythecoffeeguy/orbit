import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';

import '../l10n/l10n.dart';
import '../main.dart';
import '../settings/backup_rules.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import 'pdf_helpers.dart';

/// Opens a decrypted temp file. Tests can swap out the PDFium platform call.
typedef PdfDocumentOpener = Future<PdfDocument> Function(
  String path, {
  PdfPasswordProvider? passwordProvider,
});

/// Deletes a decrypted temp file. Defaults to the vault service helper.
typedef PdfTempFileDeleter = Future<void> Function(File file);

Future<PdfDocument> _defaultPdfOpener(
  String path, {
  PdfPasswordProvider? passwordProvider,
}) {
  return PdfDocument.openFile(path, passwordProvider: passwordProvider);
}

const _identityColorFilter = ColorFilter.matrix(<double>[
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
]);

const _nightColorFilter = ColorFilter.matrix(<double>[
  -1,
  0,
  0,
  0,
  255,
  0,
  -1,
  0,
  0,
  255,
  0,
  0,
  -1,
  0,
  255,
  0,
  0,
  0,
  1,
  0,
]);

const int _maxPdfImageCacheBytes = 48 * 1024 * 1024;

enum _PdfStage { loading, ready, error }

class PdfView extends ConsumerStatefulWidget {
  const PdfView({
    super.key,
    required this.nodeId,
    required this.name,
    this.documentOpener,
    this.tempFileDeleter,
  });

  final String nodeId;
  final String name;

  @visibleForTesting
  final PdfDocumentOpener? documentOpener;

  @visibleForTesting
  final PdfTempFileDeleter? tempFileDeleter;

  @override
  ConsumerState<PdfView> createState() => _PdfViewState();
}

class _PdfViewState extends ConsumerState<PdfView> {
  final PdfViewerController _controller = PdfViewerController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  late final PdfTextSearcher _textSearcher;
  late final PdfLinkHandlerParams _linkHandlerParams;

  _PdfStage _stage = _PdfStage.loading;
  PdfDocument? _document;
  PdfDocumentRefDirect? _documentRef;
  File? _tempFile;
  PdfTempFileDeleter? _deleter;
  int _attempt = 0;
  int _viewerSession = 0;
  int _pagesCount = 0;
  int _page = 1;
  int _rememberedPage = 1;
  bool _viewerReady = false;
  bool _passwordError = false;
  bool _nightMode = false;
  bool _searchOpen = false;
  List<PdfOutlineNode> _outline = const [];
  Offset? _doubleTapGlobal;

  @override
  void initState() {
    super.initState();
    _textSearcher = PdfTextSearcher(_controller)..addListener(_onSearchChanged);
    _linkHandlerParams = PdfLinkHandlerParams(
      onLinkTap: _onPdfLinkTap,
      linkColor: OrbitColors.accent.withOpacity(0.18),
    );
    unawaited(_open());
  }

  @override
  void dispose() {
    _attempt++;
    _release();
    _textSearcher.removeListener(_onSearchChanged);
    _textSearcher.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _open({bool retry = false}) async {
    final attempt = ++_attempt;
    if (retry) {
      _release();
      _prepareRetry();
    }
    File? file;
    PdfDocument? document;
    PdfTempFileDeleter? deleter;
    var passwordCancelled = false;
    try {
      final service = ref.read(vaultServiceProvider);
      deleter = widget.tempFileDeleter ?? service.deleteTempFile;
      _deleter = deleter;
      final pdfDir = Directory(p.join(Directory.systemTemp.path, 'orbit-pdf'));
      pdfDir.createSync(recursive: true);
      file = await service.decryptToTempFile(widget.nodeId, directory: pdfDir);
      if (!mounted || attempt != _attempt) {
        await _deleteQuietly(file, deleter);
        return;
      }
      var passwordAttempts = 0;
      Future<String?> passwordProvider() async {
        if (!mounted) return null;
        final value = await _askPassword(retry: passwordAttempts > 0);
        passwordAttempts++;
        if (value == null) passwordCancelled = true;
        return value;
      }

      final opener = widget.documentOpener ?? _defaultPdfOpener;
      final opened =
          await opener(file.path, passwordProvider: passwordProvider);
      document = opened;
      final loaded = await _prepareDocument(
        opened,
        file,
        deleter,
        attempt,
      );
      if (loaded == null || !mounted || attempt != _attempt) return;
      setState(() {
        _document = opened;
        _documentRef = PdfDocumentRefDirect(opened, autoDispose: false);
        _tempFile = file;
        _viewerSession++;
        _pagesCount = loaded.pageCount;
        _page = loaded.page;
        _rememberedPage = loaded.page;
        _outline = loaded.outline;
        _passwordError = false;
        _viewerReady = false;
        _stage = _PdfStage.ready;
      });
    } on Object catch (error) {
      await _fail(
        document: document,
        file: file,
        attempt: attempt,
        deleter: deleter,
        passwordError: passwordCancelled || error is PdfPasswordException,
      );
    }
  }

  Future<_OpenedPdf?> _prepareDocument(
    PdfDocument document,
    File file,
    PdfTempFileDeleter deleter,
    int attempt,
  ) async {
    if (!mounted || attempt != _attempt) {
      await _releaseResources(document, file, deleter);
      return null;
    }
    if (document.pages.isEmpty) {
      throw const FormatException('empty PDF');
    }
    final remembered = await _loadRememberedPage();
    if (!mounted || attempt != _attempt) {
      await _releaseResources(document, file, deleter);
      return null;
    }
    final outline = await _loadOutline(document);
    if (!mounted || attempt != _attempt) {
      await _releaseResources(document, file, deleter);
      return null;
    }
    final pageCount = document.pages.length;
    return _OpenedPdf(
      pageCount: pageCount,
      page: clampPdfPage(remembered, pageCount),
      outline: outline,
    );
  }

  void _prepareRetry() {
    _searchOpen = false;
    _searchController.clear();
    _textSearcher.resetTextSearch();
    if (!mounted) return;
    setState(() {
      _stage = _PdfStage.loading;
      _pagesCount = 0;
      _page = 1;
      _rememberedPage = 1;
      _outline = const [];
      _passwordError = false;
      _viewerReady = false;
    });
  }

  Future<void> _fail({
    required PdfDocument? document,
    required File? file,
    required int attempt,
    required PdfTempFileDeleter? deleter,
    required bool passwordError,
  }) async {
    if (document != null && identical(_document, document)) {
      _document = null;
      _documentRef = null;
    }
    if (file != null && identical(_tempFile, file)) _tempFile = null;
    await _releaseResources(document, file, deleter);
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _pagesCount = 0;
      _passwordError = passwordError;
      _stage = _PdfStage.error;
    });
  }

  void _release() {
    final document = _document;
    final file = _tempFile;
    final deleter = _deleter;
    _document = null;
    _documentRef = null;
    _tempFile = null;
    if (document == null && file == null) return;
    unawaited(
      _releaseResources(document, file, deleter, afterFrame: true),
    );
  }

  Future<void> _releaseResources(
    PdfDocument? document,
    File? file,
    PdfTempFileDeleter? deleter, {
    bool afterFrame = false,
  }) async {
    if (afterFrame) await Future<void>.delayed(Duration.zero);
    if (document != null) {
      try {
        await document.dispose();
      } on Object {
        // The document may already be closed.
      }
    }
    if (file != null) await _deleteQuietly(file, deleter);
  }

  Future<void> _deleteQuietly(File file, PdfTempFileDeleter? deleter) async {
    if (deleter == null) return;
    try {
      await deleter(file);
    } on Object {
      // Best effort. The system temp dir is swept by the OS.
    }
  }

  Future<int> _loadRememberedPage() async {
    try {
      final db = ref.read(databaseProvider);
      final raw = await readSetting(db, pdfPageSettingKey(widget.nodeId));
      return parseRememberedPdfPage(raw) ?? 1;
    } on Object {
      return 1;
    }
  }

  Future<void> _saveRememberedPage(int page) async {
    try {
      final db = ref.read(databaseProvider);
      await writeSetting(db, pdfPageSettingKey(widget.nodeId), '$page');
    } on Object {
      // Page memory is best effort and must not interrupt reading.
    }
  }

  Future<List<PdfOutlineNode>> _loadOutline(PdfDocument document) async {
    try {
      return await document.loadOutline();
    } on Object {
      return const [];
    }
  }

  Future<String?> _askPassword({required bool retry}) async {
    if (!mounted) return null;
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _PdfPasswordDialog(retry: retry),
    );
  }

  void _onViewerReady(PdfDocument document, PdfViewerController controller) {
    _viewerReady = true;
    if (!mounted) return;
    final current = controller.pageNumber;
    if (current == null) return;
    final page = clampPdfPage(current, _pagesCount);
    if (page != _page) setState(() => _page = page);
  }

  void _onPageChanged(int? pageNumber) {
    if (!mounted || !_viewerReady || _stage != _PdfStage.ready) return;
    final current = _controller.isReady ? _controller.pageNumber : pageNumber;
    if (current == null) return;
    final page = clampPdfPage(current, _pagesCount);
    if (page == _page) return;
    setState(() => _page = page);
    unawaited(_saveRememberedPage(page));
  }

  void _onSearchChanged() {
    if (mounted && _searchOpen) setState(() {});
  }

  Future<void> _goToRelative(int delta) async {
    if (!_controller.isReady) return;
    final target = clampPdfPage(_page + delta, _pagesCount);
    if (target == _page) return;
    await _controller.goToPage(pageNumber: target);
  }

  void _onPdfLinkTap(PdfLink link) {
    unawaited(_handlePdfLink(link));
  }

  Future<void> _handlePdfLink(PdfLink link) async {
    final l10n = context.l10n;
    final dest = link.dest;
    if (dest != null) {
      if (_controller.isReady) await _controller.goToDest(dest);
      return;
    }
    final url = link.url;
    if (url == null) return;
    if (!isAllowedPdfLinkUri(url)) {
      _showSnack(l10n.pdfOnlyWebEmailLinks);
      return;
    }
    if (!mounted) return;
    final opened = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _PdfLinkDialog(url: url),
    );
    if (!mounted || opened == null) return;
    if (!opened) _showSnack(l10n.pdfOpenLinkFailed);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    OrbitToast.show(context, message);
  }

  Future<void> _handleDoubleTap() async {
    if (!_controller.isReady) return;
    final global = _doubleTapGlobal;
    final center = global == null ? null : _controller.globalToDocument(global);
    await _controller.zoomUp(loop: true, zoomCenter: center);
  }

  Future<void> _showPageJumpDialog() async {
    if (_pagesCount < 1) return;
    final pageCount = _pagesCount;
    await showDialog<void>(
      context: context,
      builder: (context) => _PdfPageJumpDialog(
        page: _page,
        pageCount: pageCount,
        onGoTo: (target) async {
          if (!mounted || !_controller.isReady) return;
          await _controller.goToPage(
            pageNumber: clampPdfPage(target, pageCount),
          );
        },
      ),
    );
  }

  Future<void> _showOutlineSheet() async {
    final l10n = context.l10n;
    final entries = flattenPdfOutline(_outline);
    if (entries.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) => SizedBox(
        key: const ValueKey('pdf-outline-sheet'),
        height: MediaQuery.sizeOf(sheetContext).height * 0.65,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                OrbitSpacing.four,
                OrbitSpacing.two,
                OrbitSpacing.two,
                OrbitSpacing.two,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.pdfOutline,
                      style: Theme.of(sheetContext)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.pdfCloseOutline,
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const OrbitIcon(OrbitGlyph.close),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: OrbitColors.settingsDivider),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: OrbitSpacing.two),
                itemCount: entries.length,
                itemBuilder: (context, index) => _outlineTile(
                  context,
                  entries[index],
                  index,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _outlineTile(
    BuildContext context,
    PdfOutlineEntry entry,
    int index,
  ) {
    final l10n = context.l10n;
    final dest = entry.node.dest;
    final depth = entry.depth > 6 ? 6 : entry.depth;
    return InkWell(
      key: ValueKey('pdf-outline-item-$index'),
      borderRadius: BorderRadius.circular(OrbitRadii.small),
      onTap: dest == null
          ? null
          : () {
              Navigator.of(context).pop();
              if (mounted && _controller.isReady) {
                unawaited(_controller.goToDest(dest));
              }
            },
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          OrbitSpacing.four + depth * 12.0,
          OrbitSpacing.two + 2,
          OrbitSpacing.four,
          OrbitSpacing.two + 2,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OrbitIcon(
              OrbitGlyph.bookmark,
              size: 18,
              color: OrbitColors.textSecondary,
            ),
            const SizedBox(width: OrbitSpacing.two),
            Expanded(
              child: Text(
                entry.node.title.isEmpty ? l10n.pdfUntitled : entry.node.title,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleSearch() {
    if (_searchOpen) {
      _closeSearch();
      return;
    }
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _searchOpen) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchFocus.unfocus();
    _searchOpen = false;
    _searchController.clear();
    _textSearcher.resetTextSearch();
    if (mounted) setState(() {});
  }

  void _onSearchQueryChanged(String value) {
    if (value.trim().isEmpty) {
      _textSearcher.resetTextSearch();
    } else {
      _textSearcher.startTextSearch(value);
    }
    if (mounted) setState(() {});
  }

  Future<void> _goToNextMatch() async {
    if (_textSearcher.matches.isEmpty) return;
    await _textSearcher.goToNextMatch();
    if (mounted) setState(() {});
  }

  Future<void> _goToPreviousMatch() async {
    if (_textSearcher.matches.isEmpty) return;
    await _textSearcher.goToPrevMatch();
    if (mounted) setState(() {});
  }

  String _searchStatus() {
    final l10n = context.l10n;
    if (_searchController.text.trim().isEmpty) {
      return l10n.pdfSearchPrompt;
    }
    final count = _textSearcher.matches.length;
    if (_textSearcher.isSearching) {
      return count == 0 ? l10n.pdfSearching : l10n.pdfSearchingFound(count);
    }
    if (count == 0) return l10n.viewerNoMatches;
    final current = (_textSearcher.currentIndex ?? 0) + 1;
    return l10n.viewerPageIndicator(current, count);
  }

  @override
  Widget build(BuildContext context) {
    return switch (_stage) {
      _PdfStage.loading => _loading(),
      _PdfStage.error => _error(context),
      _PdfStage.ready => _ready(context),
    };
  }

  Widget _loading() {
    return ColoredBox(
      color: OrbitColors.settingsBackground,
      child: Center(
        child: Semantics(
          label: context.l10n.pdfOpening,
          child: const OrbitLoadingBlock(),
        ),
      ),
    );
  }

  Widget _error(BuildContext context) {
    final l10n = context.l10n;
    return ColoredBox(
      color: OrbitColors.settingsBackground,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            OrbitSpacing.six,
            108,
            OrbitSpacing.six,
            OrbitSpacing.six,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: OrbitColors.settingsSubtleButton,
                  shape: BoxShape.circle,
                  border: Border.all(color: OrbitColors.settingsCardBorder),
                ),
                child: OrbitIcon(
                  OrbitGlyph.file,
                  size: 32,
                  color: OrbitColors.textSecondary,
                ),
              ),
              const SizedBox(height: OrbitSpacing.four),
              Text(
                l10n.pdfOpenFailedTitle,
                key: const ValueKey('pdf-error'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: OrbitColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: OrbitSpacing.one),
              Text(
                _passwordError
                    ? l10n.pdfPasswordNeededBody
                    : l10n.viewerFileStillSafeInVault,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: OrbitColors.textSecondary,
                    ),
              ),
              const SizedBox(height: OrbitSpacing.four),
              OutlinedButton(
                key: const ValueKey('pdf-retry'),
                onPressed: () => _open(retry: true),
                style: OutlinedButton.styleFrom(
                  backgroundColor: OrbitColors.settingsSubtleButton,
                  side: BorderSide(color: OrbitColors.settingsCardBorder),
                  shape: const StadiumBorder(),
                ),
                child: Text(l10n.actionRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ready(BuildContext context) {
    final documentRef = _documentRef;
    if (_document == null || documentRef == null) return _loading();
    return ColoredBox(
      color: OrbitColors.settingsBackground,
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 108, 0, 96),
              child: ColorFiltered(
                colorFilter:
                    _nightMode ? _nightColorFilter : _identityColorFilter,
                child: _viewer(documentRef),
              ),
            ),
          ),
          if (_searchOpen)
            Positioned(
              left: OrbitSpacing.four,
              right: OrbitSpacing.four,
              top: 108,
              child: _searchPanel(context),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _controls(context),
          ),
        ],
      ),
    );
  }

  Widget _viewer(PdfDocumentRef documentRef) {
    return PdfViewer(
      documentRef,
      key: ValueKey('pdf-viewer-$_viewerSession'),
      controller: _controller,
      initialPageNumber: _rememberedPage,
      params: PdfViewerParams(
        margin: 16,
        backgroundColor: OrbitColors.settingsWell,
        maxScale: 8,
        enableTextSelection: true,
        maxImageBytesCachedOnMemory: _maxPdfImageCacheBytes,
        horizontalCacheExtent: 0.5,
        verticalCacheExtent: 0.5,
        pageDropShadow: null,
        pagePaintCallbacks: [_textSearcher.pageTextMatchPaintCallback],
        linkHandlerParams: _linkHandlerParams,
        onPageChanged: _onPageChanged,
        onViewerReady: _onViewerReady,
        viewerOverlayBuilder: _viewerOverlays,
        loadingBannerBuilder: (context, _, __) => const Center(
          child: CircularProgressIndicator(),
        ),
        errorBannerBuilder: (context, error, stack, ref) => _error(context),
      ),
    );
  }

  List<Widget> _viewerOverlays(
    BuildContext context,
    Size size,
    PdfViewerHandleLinkTap handleLinkTap,
  ) {
    return [
      GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapUp: (details) {
          handleLinkTap(details.localPosition);
        },
        onDoubleTapDown: (details) {
          _doubleTapGlobal = details.globalPosition;
        },
        onDoubleTap: _handleDoubleTap,
        child: IgnorePointer(
          child: SizedBox(width: size.width, height: size.height),
        ),
      ),
    ];
  }

  Widget _searchPanel(BuildContext context) {
    final l10n = context.l10n;
    final hasMatches = _textSearcher.matches.isNotEmpty;
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(OrbitRadii.medium),
      borderSide: BorderSide(color: OrbitColors.settingsCardBorder),
    );
    return Material(
      key: const ValueKey('pdf-search-panel'),
      color: OrbitColors.settingsCard,
      elevation: OrbitColors.isDark ? 0 : 2,
      shadowColor: Colors.black.withOpacity(0.12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OrbitRadii.large),
        side: BorderSide(color: OrbitColors.settingsCardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          OrbitSpacing.three,
          OrbitSpacing.two,
          OrbitSpacing.two,
          OrbitSpacing.two,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('pdf-search-field'),
                    controller: _searchController,
                    focusNode: _searchFocus,
                    textInputAction: TextInputAction.search,
                    onChanged: _onSearchQueryChanged,
                    onSubmitted: (_) => _goToNextMatch(),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: OrbitColors.settingsWell,
                      hintText: l10n.pdfSearchHint,
                      prefixIcon: const OrbitIcon(OrbitGlyph.search),
                      border: inputBorder,
                      enabledBorder: inputBorder,
                      focusedBorder: inputBorder.copyWith(
                        borderSide: BorderSide(
                          color: OrbitColors.accent,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('pdf-search-prev'),
                  tooltip: l10n.findPreviousMatch,
                  onPressed: hasMatches ? _goToPreviousMatch : null,
                  icon: const OrbitIcon(OrbitGlyph.chevronUp),
                ),
                IconButton(
                  key: const ValueKey('pdf-search-next'),
                  tooltip: l10n.findNextMatch,
                  onPressed: hasMatches ? _goToNextMatch : null,
                  icon: const OrbitIcon(OrbitGlyph.chevronDown),
                ),
                IconButton(
                  key: const ValueKey('pdf-search-close'),
                  tooltip: l10n.pdfCloseSearch,
                  onPressed: _closeSearch,
                  icon: const OrbitIcon(OrbitGlyph.close),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                OrbitSpacing.one,
                OrbitSpacing.one + 2,
                OrbitSpacing.two,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _searchStatus(),
                        key: const ValueKey('pdf-search-count'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: orbitTabularStyle(
                          Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: OrbitColors.textSecondary,
                              ),
                        ),
                      ),
                    ),
                  ),
                  if (_textSearcher.isSearching)
                    const Padding(
                      padding: EdgeInsets.only(left: OrbitSpacing.two),
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _controls(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          OrbitSpacing.four,
          0,
          OrbitSpacing.four,
          OrbitSpacing.four,
        ),
        child: Center(
          child: Container(
            key: const ValueKey('pdf-controls'),
            constraints: const BoxConstraints(maxWidth: 560),
            padding: const EdgeInsets.symmetric(
              horizontal: OrbitSpacing.two,
              vertical: OrbitSpacing.one,
            ),
            decoration: BoxDecoration(
              color: OrbitColors.settingsCard,
              borderRadius: BorderRadius.circular(OrbitRadii.full),
              border: Border.all(color: OrbitColors.settingsCardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withOpacity(OrbitColors.isDark ? 0.36 : 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  key: const ValueKey('pdf-prev'),
                  tooltip: l10n.pdfPreviousPage,
                  onPressed: _page > 1 ? () => _goToRelative(-1) : null,
                  icon: const OrbitIcon(OrbitGlyph.chevronLeft),
                ),
                Tooltip(
                  message: l10n.pdfGoToPage,
                  child: Material(
                    color: OrbitColors.settingsSubtleButton,
                    shape: StadiumBorder(
                      side: BorderSide(color: OrbitColors.settingsCardBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _showPageJumpDialog,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: OrbitSpacing.three,
                          vertical: OrbitSpacing.one + 2,
                        ),
                        child: Text(
                          l10n.pdfPageIndicator(_page, _pagesCount),
                          key: const ValueKey('pdf-page-indicator'),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: orbitTabularStyle(
                            Theme.of(context).textTheme.labelLarge?.copyWith(
                                  color: OrbitColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('pdf-next'),
                  tooltip: l10n.pdfNextPage,
                  onPressed:
                      _page < _pagesCount ? () => _goToRelative(1) : null,
                  icon: const OrbitIcon(OrbitGlyph.chevronRight),
                ),
                IconButton(
                  key: const ValueKey('pdf-search-toggle'),
                  tooltip:
                      _searchOpen ? l10n.pdfCloseSearch : l10n.pdfSearchHint,
                  onPressed: _toggleSearch,
                  icon: OrbitIcon(
                    _searchOpen ? OrbitGlyph.searchOff : OrbitGlyph.search,
                  ),
                ),
                if (_outline.isNotEmpty)
                  IconButton(
                    key: const ValueKey('pdf-outline-toggle'),
                    tooltip: l10n.pdfOutline,
                    onPressed: _showOutlineSheet,
                    icon: const OrbitIcon(OrbitGlyph.list),
                  ),
                IconButton(
                  key: const ValueKey('pdf-night-toggle'),
                  tooltip: _nightMode ? l10n.pdfDayMode : l10n.pdfNightMode,
                  onPressed: () => setState(() => _nightMode = !_nightMode),
                  icon: OrbitIcon(
                    _nightMode ? OrbitGlyph.brightness : OrbitGlyph.moon,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OpenedPdf {
  const _OpenedPdf({
    required this.pageCount,
    required this.page,
    required this.outline,
  });

  final int pageCount;
  final int page;
  final List<PdfOutlineNode> outline;
}

class _PdfPasswordDialog extends StatefulWidget {
  const _PdfPasswordDialog({required this.retry});

  final bool retry;

  @override
  State<_PdfPasswordDialog> createState() => _PdfPasswordDialogState();
}

class _PdfPasswordDialogState extends State<_PdfPasswordDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_controller.text.isEmpty) return;
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      key: const ValueKey('pdf-password-dialog'),
      title: Text(l10n.pdfPasswordRequired),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.retry) ...[
              Text(
                l10n.pdfPasswordWrong,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: OrbitSpacing.two),
            ],
            Text(l10n.pdfPasswordProtected),
            const SizedBox(height: OrbitSpacing.three),
            TextField(
              key: const ValueKey('pdf-password-field'),
              controller: _controller,
              autofocus: true,
              obscureText: _obscure,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                filled: true,
                fillColor: OrbitColors.settingsWell,
                labelText: l10n.telegramPasswordLabel,
                suffixIcon: IconButton(
                  tooltip:
                      _obscure ? l10n.pdfShowPassword : l10n.pdfHidePassword,
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: OrbitIcon(
                    _obscure ? OrbitGlyph.details : OrbitGlyph.visibilityOff,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('pdf-password-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          key: const ValueKey('pdf-password-submit'),
          onPressed: _submit,
          child: Text(l10n.actionUnlock),
        ),
      ],
    );
  }
}

class _PdfPageJumpDialog extends StatefulWidget {
  const _PdfPageJumpDialog({
    required this.page,
    required this.pageCount,
    required this.onGoTo,
  });

  final int page;
  final int pageCount;
  final Future<void> Function(int page) onGoTo;

  @override
  State<_PdfPageJumpDialog> createState() => _PdfPageJumpDialogState();
}

class _PdfPageJumpDialogState extends State<_PdfPageJumpDialog> {
  late final TextEditingController _controller;
  String? _error;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.page}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final parsed = parsePdfPageInput(_controller.text, widget.pageCount);
    if (parsed == null) {
      setState(() {
        _error = context.l10n.pdfPageRangeError(widget.pageCount);
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onGoTo(parsed);
    } finally {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      key: const ValueKey('pdf-page-jump-dialog'),
      title: Text(l10n.pdfGoToPage),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.pdfPageIndicator(widget.page, widget.pageCount),
              style: orbitTabularStyle(
                Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: OrbitColors.textSecondary,
                    ),
              ),
            ),
            const SizedBox(height: OrbitSpacing.three),
            TextField(
              key: const ValueKey('pdf-page-jump-field'),
              controller: _controller,
              autofocus: true,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _submit(),
              style: orbitTabularStyle(Theme.of(context).textTheme.bodyLarge),
              decoration: InputDecoration(
                filled: true,
                fillColor: OrbitColors.settingsWell,
                labelText: l10n.pdfPageNumberLabel,
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        OrbitBusyButton(
          key: const ValueKey('pdf-page-jump-go'),
          busy: _busy,
          onPressed: _submit,
          child: Text(l10n.actionGo),
        ),
      ],
    );
  }
}

class _PdfLinkDialog extends StatefulWidget {
  const _PdfLinkDialog({required this.url});

  final Uri url;

  @override
  State<_PdfLinkDialog> createState() => _PdfLinkDialogState();
}

class _PdfLinkDialogState extends State<_PdfLinkDialog> {
  var _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    final opened = await openPdfLinkExternally(widget.url);
    if (!mounted) return;
    Navigator.of(context).pop(opened);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      key: const ValueKey('pdf-link-dialog'),
      title: Text(l10n.pdfOpenExternalLinkTitle),
      content: SingleChildScrollView(
        child: SelectableText(widget.url.toString()),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        OrbitBusyButton(
          key: const ValueKey('pdf-link-open'),
          busy: _busy,
          onPressed: _open,
          child: Text(l10n.actionOpen),
        ),
      ],
    );
  }
}
