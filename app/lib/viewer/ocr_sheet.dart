import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../ocr/mlkit_ocr_service.dart' show maxOcrPdfBytes;
import '../ocr/ocr_service.dart';
import '../ocr/tagging.dart';
import '../ui/clean_surfaces.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/tokens.dart';

const Set<String> _ocrImageExtensions = {
  '.png',
  '.jpg',
  '.jpeg',
  '.gif',
  '.webp',
  '.bmp',
};

bool isOcrPdfName(String name) => p.extension(name).toLowerCase() == '.pdf';

bool isOcrEligibleName(String name) {
  final extension = p.extension(name).toLowerCase();
  return extension == '.pdf' || _ocrImageExtensions.contains(extension);
}

typedef _TagEntry = ({String tag, String source, int createdAt});

enum _OcrFailure { unavailable, busy, failed, empty }

class OcrSheet extends ConsumerStatefulWidget {
  const OcrSheet({super.key, required this.nodeId, required this.name});

  final String nodeId;
  final String name;

  @override
  ConsumerState<OcrSheet> createState() => _OcrSheetState();
}

class _OcrSheetState extends ConsumerState<OcrSheet> {
  static const int _excerptLimit = 4000;

  final _tagController = TextEditingController();
  var _loading = true;
  var _scanning = false;
  var _saving = false;
  var _saveFailed = false;
  var _saved = false;
  _OcrFailure? _failure;
  var _text = '';
  String? _versionId;
  var _tags = <_TagEntry>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_initialize());
    });
  }

  @override
  void dispose() {
    _tagController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    final db = ref.read(databaseProvider);
    try {
      final ocr = await db.ocrFor(widget.nodeId);
      final tags = await db.tagsFor(widget.nodeId);
      final version = await db.currentVersionWithParts(widget.nodeId);
      if (!mounted) return;
      setState(() {
        _text = ocr?.text ?? '';
        _versionId = version?.version.id ?? ocr?.versionId;
        _tags = [
          for (final row in tags)
            (tag: row.tag, source: row.source, createdAt: row.createdAt),
        ];
        _loading = false;
      });
      if (_text.trim().isEmpty) await _runOcr();
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = _OcrFailure.failed;
      });
    }
  }

  Future<void> _runOcr() async {
    if (_scanning || _saving) return;
    final service = ref.read(ocrServiceProvider);
    if (!service.available) {
      setState(() => _failure = _OcrFailure.unavailable);
      return;
    }
    final vault = ref.read(vaultServiceProvider);
    setState(() {
      _scanning = true;
      _failure = null;
      _saveFailed = false;
      _saved = false;
    });
    File? pdfFile;
    try {
      final OcrResult result;
      if (isOcrPdfName(widget.name)) {
        final current = await ref
            .read(databaseProvider)
            .currentVersionWithParts(widget.nodeId);
        if (current != null && current.version.size > maxOcrPdfBytes) {
          throw const OcrException('The PDF is too large for on-device OCR.');
        }
        final pdfDir =
            Directory(p.join(Directory.systemTemp.path, 'orbit-pdf'));
        pdfDir.createSync(recursive: true);
        pdfFile =
            await vault.decryptToTempFile(widget.nodeId, directory: pdfDir);
        if (!mounted) return;
        result = await service.recognizePdf(pdfFile);
      } else {
        final current = await ref
            .read(databaseProvider)
            .currentVersionWithParts(widget.nodeId);
        if (current != null && current.version.size > maxOcrImageBytes) {
          throw const OcrException('The image is too large for on-device OCR.');
        }
        final bytes = await vault.readFileBytes(widget.nodeId);
        if (!mounted) return;
        result = await service.recognizeImage(bytes, name: widget.name);
      }
      if (!mounted) return;
      await _applyResult(result);
    } on StateError {
      if (mounted) {
        setState(() {
          _scanning = false;
          _failure = _OcrFailure.busy;
        });
      }
    } on OcrException {
      if (mounted) {
        setState(() {
          _scanning = false;
          _failure =
              service.available ? _OcrFailure.failed : _OcrFailure.unavailable;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _scanning = false;
          _failure = _OcrFailure.failed;
        });
      }
    } finally {
      if (pdfFile != null) await vault.deleteTempFile(pdfFile);
    }
  }

  Future<void> _applyResult(OcrResult result) async {
    final names = {for (final entry in _tags) entry.tag};
    final now = DateTime.now().millisecondsSinceEpoch;
    final next = [..._tags];
    final suggested = result.suggestedTags.isNotEmpty
        ? result.suggestedTags
        : extractAutoTags(result.text);
    for (final raw in suggested) {
      final tag = normalizeTag(raw);
      if (tag.isEmpty || !names.add(tag)) continue;
      if (next.length >= maxTagsPerNode) break;
      next.add((tag: tag, source: 'auto', createdAt: now));
    }
    setState(() {
      _text = result.text;
      _tags = next;
      _scanning = false;
      _failure = result.text.trim().isEmpty ? _OcrFailure.empty : null;
    });
    await _persist(saveText: true);
  }

  Future<bool> _persist({bool saveText = false}) async {
    if (_saving) return false;
    final db = ref.read(databaseProvider);
    if (mounted) setState(() => _saving = true);
    try {
      if (saveText || _text.trim().isNotEmpty) {
        await db.saveOcr(
          nodeId: widget.nodeId,
          versionId: _versionId,
          text: _text,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        );
      }
      await db.replaceTags(widget.nodeId, _tags);
      if (mounted) {
        setState(() {
          _saveFailed = false;
          _saved = true;
        });
      }
      return true;
    } on Object {
      if (mounted) {
        setState(() {
          _saveFailed = true;
          _saved = false;
        });
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    await _persist(saveText: _text.trim().isNotEmpty);
  }

  Future<void> _addTag() async {
    if (_saving) return;
    final tag = normalizeTag(_tagController.text);
    if (tag.isEmpty) return;
    _tagController.clear();
    if (_tags.any((entry) => entry.tag == tag)) return;
    if (_tags.length >= maxTagsPerNode) return;
    setState(() {
      _tags = [
        ..._tags,
        (
          tag: tag,
          source: 'user',
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      ];
    });
    await _persist();
  }

  Future<void> _removeTag(String tag) async {
    if (_saving) return;
    if (!_tags.any((entry) => entry.tag == tag)) return;
    setState(() {
      _tags = [
        for (final entry in _tags)
          if (entry.tag != tag) entry,
      ];
    });
    await _persist();
  }

  String _failureMessage(AppLocalizations l10n, _OcrFailure failure) =>
      switch (failure) {
        _OcrFailure.unavailable => l10n.ocrUnavailable,
        _OcrFailure.busy => l10n.ocrBusy,
        _OcrFailure.failed => l10n.ocrFailed,
        _OcrFailure.empty => l10n.ocrEmpty,
      };

  String _excerpt(String text) {
    if (text.length <= _excerptLimit) return text;
    return '${truncateText(text, _excerptLimit)}...';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              OrbitSpacing.four,
              OrbitSpacing.one,
              OrbitSpacing.four,
              OrbitSpacing.four,
            ),
            child: Column(
              key: const ValueKey('ocr-sheet'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context, l10n),
                const SizedBox(height: OrbitSpacing.three),
                _notice(l10n, theme),
                if (_loading) ...[
                  const SizedBox(height: OrbitSpacing.four),
                  const OrbitLoadingBlock(),
                ] else
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(top: OrbitSpacing.three),
                      child: _body(l10n, theme),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    return Row(
      children: [
        OrbitIcon(OrbitGlyph.scan, color: OrbitColors.textPrimary),
        const SizedBox(width: OrbitSpacing.three),
        Expanded(
          child: Text(l10n.ocrSheetTitle, style: cleanTitleStyle(context)),
        ),
        CleanCircleButton(
          key: const ValueKey('ocr-close'),
          glyph: OrbitGlyph.close,
          tooltip: l10n.actionClose,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _notice(AppLocalizations l10n, ThemeData theme) {
    return CleanGroupCard(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CleanMetrics.rowHorizontalPadding,
            vertical: 14,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OrbitIcon(
                OrbitGlyph.lock,
                size: 18,
                color: OrbitColors.textSecondary,
              ),
              const SizedBox(width: OrbitSpacing.three),
              Expanded(
                child: Text(
                  l10n.ocrNotice,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: OrbitColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _body(AppLocalizations l10n, ThemeData theme) {
    final failure = _failure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_scanning) _scanningStatus(l10n),
        if (failure != null) _failureStatus(l10n, theme, failure),
        if (_saveFailed) ...[
          Text(
            l10n.ocrSaveFailed,
            key: const ValueKey('ocr-save-failed'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: OrbitColors.danger,
            ),
          ),
          const SizedBox(height: OrbitSpacing.two),
        ],
        if (_text.isNotEmpty) _recognizedSection(l10n, theme),
        if (_failure == null && !_scanning && _text.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: OrbitBusyButton(
              key: const ValueKey('ocr-scan-again'),
              busy: _scanning || _saving,
              outlined: true,
              onPressed: () => unawaited(_runOcr()),
              child: Text(l10n.ocrScanAgain),
            ),
          ),
        const SizedBox(height: OrbitSpacing.three),
        _tagsSection(l10n, theme),
      ],
    );
  }

  Widget _scanningStatus(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.only(bottom: OrbitSpacing.three),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: OrbitSpacing.two),
          Expanded(
            child: Text(
              l10n.ocrScanning,
              key: const ValueKey('ocr-scanning'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _failureStatus(
    AppLocalizations l10n,
    ThemeData theme,
    _OcrFailure failure,
  ) {
    final retryLabel =
        failure == _OcrFailure.empty ? l10n.ocrScanAgain : l10n.actionRetry;
    return Padding(
      padding: const EdgeInsets.only(bottom: OrbitSpacing.three),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _failureMessage(l10n, failure),
            key: const ValueKey('ocr-status'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: failure == _OcrFailure.unavailable
                  ? OrbitColors.textSecondary
                  : OrbitColors.danger,
            ),
          ),
          if (failure != _OcrFailure.unavailable) ...[
            const SizedBox(height: OrbitSpacing.two),
            Align(
              alignment: Alignment.centerLeft,
              child: OrbitBusyButton(
                key: const ValueKey('ocr-retry'),
                busy: _scanning || _saving,
                outlined: true,
                onPressed: () => unawaited(_runOcr()),
                child: Text(retryLabel),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _recognizedSection(AppLocalizations l10n, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CleanSectionLabel(l10n.ocrRecognizedText),
        CleanGroupCard(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(OrbitSpacing.four),
                child: SelectableText(
                  _excerpt(_text),
                  key: const ValueKey('ocr-text'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: OrbitColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _tagsSection(AppLocalizations l10n, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CleanSectionLabel(l10n.ocrTagsLabel),
        CleanGroupCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(OrbitSpacing.four),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_tags.isNotEmpty) ...[
                    Wrap(
                      spacing: OrbitSpacing.two,
                      runSpacing: OrbitSpacing.two,
                      children: [
                        for (final entry in _tags)
                          InputChip(
                            key: ValueKey('ocr-tag-${entry.tag}'),
                            label: Text(
                              entry.tag,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            deleteIcon: const OrbitIcon(
                              OrbitGlyph.close,
                              size: 18,
                            ),
                            deleteButtonTooltipMessage:
                                l10n.ocrRemoveTagSemantics(entry.tag),
                            onDeleted: _saving
                                ? null
                                : () => unawaited(_removeTag(entry.tag)),
                          ),
                      ],
                    ),
                    const SizedBox(height: OrbitSpacing.three),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('ocr-tag-field'),
                          controller: _tagController,
                          enabled: !_saving,
                          maxLength: maxTagLength,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            hintText: l10n.ocrTagFieldHint,
                            counterText: '',
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                OrbitRadii.small,
                              ),
                            ),
                          ),
                          onSubmitted: (_) => unawaited(_addTag()),
                        ),
                      ),
                      const SizedBox(width: OrbitSpacing.two),
                      IconButton.filled(
                        key: const ValueKey('ocr-tag-add'),
                        tooltip: l10n.ocrTagAddTooltip,
                        onPressed: _saving ? null : () => unawaited(_addTag()),
                        icon: _saving
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: OrbitColors.onAccent,
                                ),
                              )
                            : const OrbitIcon(OrbitGlyph.add),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                OrbitSpacing.four,
                14,
                OrbitSpacing.four,
                OrbitSpacing.four,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OrbitBusyButton(
                    key: const ValueKey('ocr-save'),
                    busy: _saving,
                    expanded: true,
                    onPressed: () => unawaited(_save()),
                    child: Text(l10n.ocrSave),
                  ),
                  if (_saved) ...[
                    const SizedBox(height: OrbitSpacing.two),
                    Text(
                      l10n.ocrSaved,
                      key: const ValueKey('ocr-saved'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: OrbitColors.success,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
