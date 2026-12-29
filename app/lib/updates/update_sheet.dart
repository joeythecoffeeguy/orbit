import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/clean_surfaces.dart';
import '../ui/format.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import 'update_controller.dart';
import 'update_service.dart';

String localizedUpdateTileSubtitle(AppLocalizations l10n, UpdateState state) {
  return switch (state.phase) {
    UpdatePhase.idle => l10n.updateStatusCheck,
    UpdatePhase.checking => l10n.updateStatusChecking,
    UpdatePhase.upToDate => l10n.updateStatusUpToDate,
    UpdatePhase.available => state.release == null
        ? l10n.updateStatusAvailableGeneric
        : l10n.updateStatusAvailableVersion(state.release!.version),
    UpdatePhase.downloading => l10n.updateStatusDownloading,
    UpdatePhase.readyToInstall => l10n.updateStatusDownloaded,
    UpdatePhase.awaitingPermission => l10n.updateStatusAwaitingPermission,
    UpdatePhase.installing => l10n.updateStatusInstalling,
    UpdatePhase.error => l10n.updateStatusError,
  };
}

/// Opens the update bottom sheet over the current screen.
Future<void> showUpdateSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: OrbitColors.settingsBackground,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(OrbitRadii.sheet),
      ),
      side: BorderSide(color: OrbitColors.settingsCardBorder),
    ),
    builder: (_) => const UpdateSheet(),
  );
}

/// Strips light markdown noise while keeping the release note text.
String plainReleaseNotes(String body) {
  final lines = <String>[];
  var inCode = false;
  for (final raw in body.replaceAll('\r\n', '\n').split('\n')) {
    final line = raw.trimRight();
    if (line.trimLeft().startsWith('```')) {
      inCode = !inCode;
      continue;
    }
    if (inCode) {
      lines.add(line);
      continue;
    }
    var cleaned = line.replaceFirst(RegExp(r'^\s{0,3}#{1,6}\s*'), '');
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
      (match) => match.group(1)!,
    );
    cleaned = cleaned.replaceAll('**', '').replaceAll('__', '');
    cleaned = cleaned.replaceAll('`', '');
    lines.add(cleaned);
  }
  return lines.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

/// Turns a GitHub release body into short, user-facing notes. Internal
/// verification, build, signing, and test sections are omitted.
String friendlyReleaseNotes(String body) {
  final kept = <String>[];
  var skipping = false;
  var inCode = false;
  var blockStarted = false;
  var blockIsBullet = false;
  final block = StringBuffer();

  void flushBlock() {
    if (!blockStarted) return;
    final raw = block.toString().trim();
    blockStarted = false;
    block.clear();
    if (skipping || raw.isEmpty) return;
    final line = _cleanReleaseLine(blockIsBullet ? '- $raw' : raw);
    if (line.isEmpty || _looksTechnical(line)) return;
    if (kept.isNotEmpty && kept.last.isNotEmpty) kept.add('');
    kept.add(line);
  }

  final source = body
      .replaceAll('\r\n', '\n')
      .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
  for (final rawLine in source.split('\n')) {
    final trimmed = rawLine.trim();
    if (trimmed.startsWith('```')) {
      flushBlock();
      inCode = !inCode;
      continue;
    }
    if (inCode) continue;
    final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
    if (heading != null) {
      flushBlock();
      final level = heading.group(1)!.length;
      final title = heading.group(2)!.replaceAll(RegExp(r'[*_`]'), '').trim();
      if (level == 1) {
        skipping = false;
        continue;
      }
      skipping = _internalSection.hasMatch(title);
      if (!skipping &&
          level >= 3 &&
          title.isNotEmpty &&
          !_looksTechnical(title)) {
        if (kept.isNotEmpty && kept.last.isNotEmpty) kept.add('');
        kept.add(title);
      }
      continue;
    }
    if (skipping) continue;
    if (trimmed.isEmpty) {
      flushBlock();
      continue;
    }
    final bullet = RegExp(r'^\s*[-*+]\s+').hasMatch(rawLine);
    if (bullet) {
      flushBlock();
      blockIsBullet = true;
      blockStarted = true;
      block.write(rawLine.replaceFirst(RegExp(r'^\s*[-*+]\s+'), ''));
    } else if (!blockStarted) {
      blockIsBullet = false;
      blockStarted = true;
      block.write(trimmed);
    } else {
      block.write(' ');
      block.write(trimmed);
    }
  }
  flushBlock();
  return kept.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

final RegExp _internalSection = RegExp(
  r'^(verification|testing|tests?|build|release|technical|internal|checks?|artifacts?|signing|rollback|benchmarks?|security review)\b',
  caseSensitive: false,
);
final RegExp _internalTerms = RegExp(
  r'\b(sha-?256|versionCode|versionName|apk|gradle|kotlin|sqlcipher|tdlib|abi|arm64|x86_64|minsdk|emulator|bmgr|backupnow|certificate|cn=|flutter analyze|dart format|dart analyze|golden|widget tests?|unit tests?|test suite|tests? pass(?:ed|es)?|skipped|benchmarks?|migration tests?|schema|database schema|pull request|commit|signing key|release key|snapshot|flag|credential|crypto|widget key|subagent)\b',
  caseSensitive: false,
);
final RegExp _hexHash = RegExp(
  r'\b(?=[0-9a-f]*\d)[0-9a-f]{12,}\b',
  caseSensitive: false,
);
final RegExp _camelCase = RegExp(
  r'\b(?:[A-Z][a-z0-9]+){2,}\b|\b[a-z]+(?:[A-Z][a-z0-9]+){2,}\b',
);
final RegExp _snakeCase = RegExp(r'\b[a-z0-9]+_[a-z0-9_]+\b');
final RegExp _codeLike = RegExp(r'[._/()=<>:]');

bool _looksTechnical(String line) {
  if (_internalTerms.hasMatch(line) ||
      _hexHash.hasMatch(line) ||
      _camelCase.hasMatch(line) ||
      _snakeCase.hasMatch(line)) {
    return true;
  }
  for (final match in RegExp(r'`([^`]+)`').allMatches(line)) {
    if (_codeLike.hasMatch(match.group(1)!)) return true;
  }
  return false;
}

String _cleanReleaseLine(String raw) {
  var line = raw;
  if (line.startsWith('>')) line = line.substring(1).trim();
  line = line.replaceAll(RegExp(r'^[-*+]\s+\[[ xX]\]\s*'), '');
  final isBullet = RegExp(r'^[-*+]\s+').hasMatch(line);
  line = line.replaceFirst(RegExp(r'^[-*+]\s+'), '');
  line = line.replaceAllMapped(
    RegExp(r'!\[([^\]]*)\]\(([^)]+)\)'),
    (_) => '',
  );
  line = line.replaceAllMapped(
    RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
    (match) => match.group(1)!,
  );
  line = line.replaceAll('**', '').replaceAll('__', '');
  line = line.replaceAll('`', '');
  line = line.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (line.isEmpty) return '';
  return isBullet ? '• $line' : line;
}

class UpdateSheet extends ConsumerStatefulWidget {
  const UpdateSheet({super.key});

  @override
  ConsumerState<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends ConsumerState<UpdateSheet> {
  String? _lastReleaseBody;
  String _lastNotes = '';

  String _notesFor(String body) {
    if (_lastReleaseBody == body) return _lastNotes;
    _lastReleaseBody = body;
    _lastNotes = friendlyReleaseNotes(body);
    return _lastNotes;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final view = ref.watch(
      updateControllerProvider.select(
        (s) => (
          phase: s.phase,
          currentVersion: s.currentVersion,
          release: s.release,
          error: s.error,
        ),
      ),
    );
    final controller = ref.read(updateControllerProvider.notifier);
    final release = view.release;
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final notes = release == null ? '' : _notesFor(release.body);
    final notesText = notes.isNotEmpty
        ? notes
        : (release != null && release.body.trim().isNotEmpty
            ? l10n.updateHighlightsFallback
            : '');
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
              OrbitSpacing.page,
              OrbitSpacing.one,
              OrbitSpacing.page,
              OrbitSpacing.four,
            ),
            child: Column(
              key: const ValueKey('update-sheet'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.updateSheetTitle,
                        style: cleanTitleStyle(context),
                      ),
                    ),
                    const SizedBox(width: OrbitSpacing.two),
                    CleanCircleButton(
                      key: const ValueKey('update-sheet-close'),
                      glyph: OrbitGlyph.close,
                      tooltip: l10n.actionClose,
                      size: 38,
                      iconSize: 18,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: OrbitSpacing.three),
                Flexible(
                  child: SingleChildScrollView(
                    child: release == null
                        ? _NoReleaseBody(
                            phase: view.phase,
                            error: view.error,
                            controller: controller,
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CleanGroupCard(
                                dividers: false,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: CleanMetrics.rowHorizontalPadding,
                                  vertical: 14,
                                ),
                                children: [
                                  Text(
                                    _versionLine(
                                      view.currentVersion,
                                      release,
                                      l10n,
                                    ),
                                    key: const ValueKey('update-versions'),
                                    style: orbitTabularStyle(
                                      theme.textTheme.titleSmall?.copyWith(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: OrbitColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (notesText.isNotEmpty) ...[
                                const SizedBox(height: OrbitSpacing.four),
                                CleanSectionLabel(l10n.updateWhatsNew),
                                CleanGroupCard(
                                  dividers: false,
                                  padding: const EdgeInsets.all(18),
                                  children: [
                                    Text(
                                      notesText,
                                      key: const ValueKey('update-notes'),
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        color: OrbitColors.textSecondary,
                                        height: 1.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: OrbitSpacing.three),
                              _UpdateActions(
                                phase: view.phase,
                                error: view.error,
                                controller: controller,
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _versionLine(
    String? current,
    UpdateRelease release,
    AppLocalizations l10n,
  ) {
    if (current == null) return l10n.updateVersionOnly(release.version);
    return l10n.updateVersionFrom(
      displayOrbitVersion(current),
      release.version,
    );
  }
}

ButtonStyle _updatePrimaryStyle() => FilledButton.styleFrom(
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
    );

ButtonStyle _updateOutlinedStyle() => OutlinedButton.styleFrom(
      backgroundColor: OrbitColors.settingsSubtleButton,
      foregroundColor: OrbitColors.textPrimary,
      disabledForegroundColor: OrbitColors.textSecondary,
      side: BorderSide(color: OrbitColors.settingsCardBorder),
      shape: const StadiumBorder(),
      minimumSize: const Size.fromHeight(48),
      padding: const EdgeInsets.symmetric(
        horizontal: OrbitSpacing.four,
        vertical: OrbitSpacing.three,
      ),
    );

class _UpdatePrimaryButton extends StatelessWidget {
  const _UpdatePrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return OrbitBusyButton(
      busy: busy,
      expanded: true,
      style: _updatePrimaryStyle(),
      onPressed: onPressed,
      child: Text(
        label,
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _NoReleaseBody extends StatelessWidget {
  const _NoReleaseBody({
    required this.phase,
    required this.error,
    required this.controller,
  });

  final UpdatePhase phase;
  final String? error;
  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final message = switch (phase) {
      UpdatePhase.checking => l10n.updateChecking,
      UpdatePhase.upToDate => l10n.updateUpToDate,
      UpdatePhase.error => error ?? l10n.updateCheckFailed,
      _ => l10n.updateCheckPrompt,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CleanGroupCard(
          dividers: false,
          padding: const EdgeInsets.all(18),
          children: [
            if (phase == UpdatePhase.checking)
              OrbitLoadingBlock(
                label: message,
                padding: const EdgeInsets.symmetric(vertical: OrbitSpacing.two),
              )
            else
              Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: phase == UpdatePhase.error
                      ? OrbitColors.danger
                      : OrbitColors.textSecondary,
                  height: 1.45,
                ),
              ),
          ],
        ),
        if (phase != UpdatePhase.checking) ...[
          const SizedBox(height: OrbitSpacing.three),
          if (phase == UpdatePhase.error)
            _UpdatePrimaryButton(
              key: const ValueKey('update-retry'),
              label: l10n.actionRetry,
              onPressed: () => controller.retry(),
            )
          else
            _UpdatePrimaryButton(
              key: const ValueKey('update-check'),
              label: l10n.updateStatusCheck,
              onPressed: () => controller.checkForUpdate(),
            ),
        ],
      ],
    );
  }
}

class _UpdateActions extends StatelessWidget {
  const _UpdateActions({
    required this.phase,
    required this.error,
    required this.controller,
  });

  final UpdatePhase phase;
  final String? error;
  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final theme = Theme.of(context);
    final l10n = context.l10n;
    switch (phase) {
      case UpdatePhase.idle:
      case UpdatePhase.checking:
      case UpdatePhase.upToDate:
        return _UpdatePrimaryButton(
          key: const ValueKey('update-check'),
          busy: phase == UpdatePhase.checking,
          label: phase == UpdatePhase.checking
              ? l10n.updateStatusChecking
              : l10n.updateStatusCheck,
          onPressed: () => controller.checkForUpdate(),
        );
      case UpdatePhase.available:
        return _AvailableActions(controller: controller);
      case UpdatePhase.downloading:
        return const _DownloadProgress();
      case UpdatePhase.readyToInstall:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CleanGroupCard(
              dividers: false,
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  l10n.updateReadyToInstall,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: OrbitColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: OrbitSpacing.three),
            _UpdatePrimaryButton(
              key: const ValueKey('update-install'),
              label: l10n.updateInstall,
              onPressed: () => controller.installDownloaded(),
            ),
          ],
        );
      case UpdatePhase.awaitingPermission:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CleanGroupCard(
              dividers: false,
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  l10n.updatePermissionMessage,
                  key: const ValueKey('update-permission-message'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: OrbitColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
            const SizedBox(height: OrbitSpacing.three),
            OutlinedButton(
              key: const ValueKey('update-permission-settings'),
              style: _updateOutlinedStyle(),
              onPressed: () => controller.openPermissionSettings(),
              child: Text(l10n.updatePermissionSettings),
            ),
          ],
        );
      case UpdatePhase.installing:
        return CleanGroupCard(
          dividers: false,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                OrbitIcon(
                  OrbitGlyph.download,
                  size: CleanMetrics.glyphSize,
                  color: OrbitColors.textSecondary,
                ),
                const SizedBox(width: OrbitSpacing.three),
                Expanded(
                  child: Text(
                    l10n.updateInstalling,
                    key: const ValueKey('update-installing-message'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: OrbitColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      case UpdatePhase.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CleanGroupCard(
              dividers: false,
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  error ?? l10n.updateErrorFallback,
                  key: const ValueKey('update-error'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: OrbitColors.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: OrbitSpacing.three),
            _UpdatePrimaryButton(
              key: const ValueKey('update-retry'),
              label: l10n.actionRetry,
              onPressed: () => controller.retry(),
            ),
          ],
        );
    }
  }
}

class _AvailableActions extends StatelessWidget {
  const _AvailableActions({required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    return _UpdatePrimaryButton(
      key: const ValueKey('update-download'),
      label: context.l10n.actionUpdate,
      onPressed: () => controller.startUpdate(),
    );
  }
}

class _DownloadProgress extends ConsumerWidget {
  const _DownloadProgress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Theme.of(context);
    final download = ref.watch(
      updateControllerProvider.select(
        (s) => (
          downloadedBytes: s.downloadedBytes,
          totalBytes: s.totalBytes,
          progress: s.progress,
        ),
      ),
    );
    final l10n = context.l10n;
    final total = download.totalBytes;
    final received = download.downloadedBytes;
    final progress = download.progress;
    final String label;
    if (progress == null || total == null) {
      label = l10n.updateDownloading(formatBytes(received));
    } else {
      final percent = (progress * 100).round().clamp(0, 100);
      label = l10n.updateDownloadProgress(
        percent,
        formatBytes(received),
        formatBytes(total),
      );
    }
    return CleanGroupCard(
      dividers: false,
      padding: const EdgeInsets.all(18),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(OrbitRadii.full),
          child: LinearProgressIndicator(
            key: const ValueKey('update-progress'),
            value: progress ?? 0,
            minHeight: 5,
            backgroundColor: OrbitColors.settingsDivider,
            color: OrbitColors.settingsCta,
          ),
        ),
        const SizedBox(height: OrbitSpacing.two),
        Text(
          label,
          key: const ValueKey('update-progress-label'),
          style: orbitTabularStyle(
            Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: OrbitColors.textSecondary,
                ),
          ),
        ),
      ],
    );
  }
}
