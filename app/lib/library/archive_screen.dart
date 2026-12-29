import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/format.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../vault/vault_service.dart';
import 'archive_service.dart';

class ArchiveScreen extends ConsumerStatefulWidget {
  const ArchiveScreen({
    super.key,
    required this.nodeId,
    required this.name,
    required this.parentId,
    this.service,
  });

  final String nodeId;
  final String name;

  /// Folder where extracted entries are imported. Null means vault root.
  final String? parentId;

  /// Injectable service for tests; production reads the vault providers.
  final ArchiveService? service;

  @override
  ConsumerState<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends ConsumerState<ArchiveScreen> {
  late final ArchiveService _archive;
  late Future<List<ArchiveEntryInfo>> _entriesFuture;

  var _extracting = false;
  var _done = 0;
  var _total = 0;
  var _fileCount = 0;
  var _folderCount = 0;
  var _totalBytes = 0;
  ArchiveExtractResult? _result;

  @override
  void initState() {
    super.initState();
    _archive = widget.service ??
        ArchiveService(
          db: ref.read(databaseProvider),
          vault: ref.read(vaultServiceProvider),
        );
    _entriesFuture = _loadEntries();
  }

  Future<List<ArchiveEntryInfo>> _loadEntries() async {
    final entries =
        await _archive.listEntries(widget.nodeId, name: widget.name);
    var files = 0;
    var folders = 0;
    var totalSize = 0;
    for (final entry in entries) {
      if (entry.isDirectory) {
        folders++;
      } else {
        files++;
        totalSize += entry.size;
      }
    }
    _fileCount = files;
    _folderCount = folders;
    _totalBytes = totalSize;
    return entries;
  }

  void _retry() {
    setState(() {
      _result = null;
      _entriesFuture = _loadEntries();
    });
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return CleanPageScaffold(
      key: const ValueKey('archive-screen'),
      title: widget.name,
      backKey: const ValueKey('archive-back'),
      body: FutureBuilder<List<ArchiveEntryInfo>>(
        future: _entriesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: OrbitLoadingBlock());
          }
          if (snapshot.hasError) {
            return _errorView(snapshot.error!);
          }
          final entries = snapshot.data ?? const <ArchiveEntryInfo>[];
          return LayoutBuilder(
            builder: (context, constraints) {
              final inset = cleanContentInset(constraints.maxWidth);
              return Column(
                children: [
                  Expanded(child: _content(context, entries, inset)),
                  _extractBar(context, entries, inset),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _content(
    BuildContext context,
    List<ArchiveEntryInfo> entries,
    double inset,
  ) {
    final l10n = context.l10n;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            OrbitSpacing.page + inset,
            4,
            OrbitSpacing.page + inset,
            12,
          ),
          sliver: SliverToBoxAdapter(child: _summaryCard(context)),
        ),
        if (_result != null)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              OrbitSpacing.page + inset,
              0,
              OrbitSpacing.page + inset,
              12,
            ),
            sliver: SliverToBoxAdapter(child: _resultCard(context, _result!)),
          ),
        if (entries.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: CleanEmptyCard(
              key: const ValueKey('archive-empty'),
              glyph: OrbitGlyph.archive,
              title: l10n.archiveEmptyTitle,
              body: l10n.archiveEmptyBody,
            ),
          )
        else
          CleanSliverList(
            padding: EdgeInsets.fromLTRB(
              OrbitSpacing.page + inset,
              2,
              OrbitSpacing.page + inset,
              24,
            ),
            dividerIndent: 74,
            itemCount: entries.length,
            itemBuilder: (context, index) => _entryRow(context, entries[index]),
          ),
      ],
    );
  }

  Widget _summaryCard(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return CleanGroupCard(
      dividers: false,
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          widget.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            color: OrbitColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: OrbitSpacing.three,
          runSpacing: OrbitSpacing.one,
          children: [
            _stat(context, OrbitGlyph.file, l10n.filesCount(_fileCount)),
            _stat(context, OrbitGlyph.folder, l10n.foldersCount(_folderCount)),
            _stat(context, OrbitGlyph.storage, formatBytes(_totalBytes)),
          ],
        ),
      ],
    );
  }

  Widget _stat(BuildContext context, OrbitGlyph glyph, String label) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OrbitIcon(glyph, size: 16, color: OrbitColors.textSecondary),
        const SizedBox(width: 5),
        Text(
          label,
          style: orbitTabularStyle(
            theme.textTheme.bodySmall?.copyWith(
              color: OrbitColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _entryRow(
    BuildContext context,
    ArchiveEntryInfo entry,
  ) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final segments =
        entry.path.split('/').where((segment) => segment.isNotEmpty).toList();
    final leaf = segments.isEmpty ? entry.path : segments.last;
    return Padding(
      key: ValueKey('archive-entry-${entry.path}'),
      padding: const EdgeInsets.symmetric(
        horizontal: CleanMetrics.rowHorizontalPadding - 2,
        vertical: 11,
      ),
      child: Row(
        children: [
          TypeTile(
            name: leaf,
            folder: entry.isDirectory,
            size: 44,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.path,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: OrbitColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.isDirectory
                      ? l10n.commonFolder
                      : formatBytes(entry.size),
                  style: orbitTabularStyle(
                    theme.textTheme.bodySmall?.copyWith(
                      color: OrbitColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(BuildContext context, ArchiveExtractResult result) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final shownErrors = result.errors.take(5).toList();
    return CleanGroupCard(
      key: const ValueKey('archive-result'),
      dividers: false,
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          children: [
            OrbitIcon(
              OrbitGlyph.checkCircle,
              color: OrbitColors.success,
              size: CleanMetrics.glyphSize,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.archiveExtractionComplete,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: OrbitColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _extractSummary(result, l10n),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: OrbitColors.textSecondary,
          ),
        ),
        for (final error in shownErrors)
          Padding(
            padding: const EdgeInsets.only(top: OrbitSpacing.one),
            child: Text(
              error,
              style: theme.textTheme.bodySmall?.copyWith(
                color: OrbitColors.danger,
              ),
            ),
          ),
        if (result.errors.length > shownErrors.length)
          Padding(
            padding: const EdgeInsets.only(top: OrbitSpacing.one),
            child: Text(
              l10n.archiveMoreErrors(
                result.errors.length - shownErrors.length,
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: OrbitColors.textSecondary,
              ),
            ),
          ),
        const SizedBox(height: 12),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: OutlinedButton(
            key: const ValueKey('archive-open-library'),
            style: OutlinedButton.styleFrom(
              backgroundColor: OrbitColors.settingsSubtleButton,
              foregroundColor: OrbitColors.textPrimary,
              disabledForegroundColor: OrbitColors.textSecondary,
              side: BorderSide(color: OrbitColors.settingsCardBorder),
              shape: const StadiumBorder(),
            ),
            onPressed: () => Navigator.of(context).maybePop(result),
            child: Text(l10n.archiveOpenLibrary),
          ),
        ),
      ],
    );
  }

  Widget _errorView(Object error) {
    final l10n = context.l10n;
    return CleanEmptyCard(
      key: const ValueKey('archive-error'),
      glyph: OrbitGlyph.alert,
      iconColor: OrbitColors.danger,
      title: l10n.archiveOpenFailedTitle,
      body: _describeError(error, l10n),
      primaryKey: const ValueKey('archive-retry'),
      primaryLabel: l10n.actionRetry,
      onPrimary: _retry,
    );
  }

  Widget _extractBar(
    BuildContext context,
    List<ArchiveEntryInfo> entries,
    double inset,
  ) {
    final l10n = context.l10n;
    final enabled = entries.isNotEmpty && !_extracting;
    final label = _extracting
        ? (_total > 0
            ? l10n.archiveExtractingProgress(_done, _total)
            : l10n.archiveExtracting)
        : l10n.archiveExtractAll;
    return Container(
      decoration: BoxDecoration(
        color: OrbitColors.settingsBackground,
        border: Border(top: BorderSide(color: OrbitColors.settingsDivider)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            OrbitSpacing.page + inset,
            OrbitSpacing.three,
            OrbitSpacing.page + inset,
            OrbitSpacing.three,
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('archive-extract-all'),
              onPressed: enabled ? _extractAll : null,
              style: FilledButton.styleFrom(
                backgroundColor: OrbitColors.settingsCta,
                foregroundColor: OrbitColors.settingsCtaForeground,
                disabledBackgroundColor: OrbitColors.settingsSubtleButton,
                disabledForegroundColor: OrbitColors.textSecondary,
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(48),
                padding: const EdgeInsets.symmetric(
                  horizontal: OrbitSpacing.four,
                  vertical: OrbitSpacing.three,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_extracting)
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: OrbitColors.textSecondary,
                      ),
                    )
                  else
                    const OrbitIcon(OrbitGlyph.unarchive, size: 19),
                  const SizedBox(width: OrbitSpacing.two),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _extractAll() async {
    if (_extracting) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _extracting = true;
      _done = 0;
      _total = 0;
      _result = null;
    });
    try {
      final result = await _archive.extractAll(
        widget.nodeId,
        parentId: widget.parentId,
        name: widget.name,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _done = done;
            _total = total;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _extracting = false;
        _result = result;
      });
      OrbitToast.showOn(
        messenger,
        _extractSummary(result, l10n),
        bottomOffset: OrbitToast.barClearance,
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _extracting = false;
      });
      OrbitToast.showOn(
        messenger,
        _describeError(error, l10n),
        bottomOffset: OrbitToast.barClearance,
      );
    }
  }
}

String _describeError(Object error, AppLocalizations l10n) {
  if (error is FormatException && error.message.isNotEmpty) {
    return error.message;
  }
  if (error is VaultServiceException) return error.message;
  return l10n.archiveReadFailed;
}

String _extractSummary(ArchiveExtractResult result, AppLocalizations l10n) {
  final files = l10n.filesCount(result.extractedFiles);
  final folders = l10n.foldersCount(result.extractedFolders);
  final buffer = StringBuffer(l10n.archiveExtractedSummary(files, folders));
  if (result.skippedEntries > 0) {
    final entries = l10n.archiveEntriesCount(result.skippedEntries);
    buffer.write(' ${l10n.archiveSkippedSummary(entries)}');
  }
  if (result.errors.isNotEmpty) {
    buffer.write(' ${result.errors.first}');
    if (result.errors.length > 1) {
      buffer.write(l10n.archiveMoreErrorsInline(result.errors.length - 1));
    }
  }
  return buffer.toString();
}
