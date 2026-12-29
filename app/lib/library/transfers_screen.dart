import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core_models/models.dart';
import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../transfers/transfer_queue.dart';
import '../transfers/transfer_ui.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/format.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';

class TransfersScreen extends ConsumerStatefulWidget {
  const TransfersScreen({super.key});

  @override
  ConsumerState<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends ConsumerState<TransfersScreen> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final Map<String, ({JobRow row, TransferJobView? view})> _parsedCache = {};
  List<JobRow>? _lastRows;
  List<TransferJobView> _lastViews = const [];

  ScaffoldMessengerState get _messenger => _messengerKey.currentState!;

  TransferQueue get _queue => ref.read(transferQueueProvider);

  List<TransferJobView> _memoizedViews(List<JobRow> rows) {
    if (identical(rows, _lastRows)) return _lastViews;
    final nextCache = <String, ({JobRow row, TransferJobView? view})>{};
    final views = <TransferJobView>[];
    for (final row in rows) {
      final cached = _parsedCache[row.id];
      final TransferJobView? view;
      if (cached != null &&
          cached.row.kind == row.kind &&
          cached.row.state == row.state &&
          cached.row.payload == row.payload &&
          cached.row.createdAt == row.createdAt &&
          cached.row.updatedAt == row.updatedAt) {
        view = cached.view;
      } else {
        view = transferJobFromRow(row);
      }
      nextCache[row.id] = (row: row, view: view);
      if (view != null) views.add(view);
    }
    _parsedCache
      ..clear()
      ..addAll(nextCache);
    _lastRows = rows;
    _lastViews = views;
    return views;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final jobs = ref.watch(transferJobsProvider);
    return ScaffoldMessenger(
      key: _messengerKey,
      child: ColoredBox(
        color: OrbitColors.settingsBackground,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(bottom: false, child: _body(context, jobs)),
        ),
      ),
    );
  }

  void _handleBack() {
    if (ref.read(transfersOpenProvider)) {
      ref.read(transfersOpenProvider.notifier).state = false;
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Widget _header(AppLocalizations l10n, double inset) {
    return CleanPageHeader(
      title: l10n.transfersTitle,
      backKey: const ValueKey('transfers-back'),
      onBack: _handleBack,
      padding: EdgeInsets.fromLTRB(
        OrbitSpacing.page + inset,
        10,
        OrbitSpacing.page + inset,
        14,
      ),
    );
  }

  Widget _body(BuildContext context, AsyncValue<List<JobRow>> jobsAsync) {
    final rows = jobsAsync.valueOrNull;
    final views =
        rows == null ? const <TransferJobView>[] : _memoizedViews(rows);
    final active = activeTransferJobs(views);
    final completed = completedTransferJobs(views);
    final l10n = context.l10n;
    final loadThumbnail = ref.read(vaultServiceProvider).thumbnailEntryFor;
    final hasError = jobsAsync.hasError;
    final loading = rows == null;
    final empty = !hasError && !loading && active.isEmpty && completed.isEmpty;
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = cleanContentInset(constraints.maxWidth);
        if (hasError || loading || empty) {
          return Column(
            children: [
              _header(l10n, inset),
              Expanded(
                child: hasError
                    ? Padding(
                        padding: EdgeInsets.fromLTRB(inset, 0, inset, 92),
                        child: CleanEmptyCard(
                          glyph: OrbitGlyph.alert,
                          iconColor: OrbitColors.danger,
                          title: l10n.transfersLoadFailed,
                          body: l10n.transfersEmptyBody,
                          primaryLabel: l10n.transfersBrowseLibrary,
                          onPrimary: _browseLibrary,
                        ),
                      )
                    : loading
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.only(bottom: 92),
                              child: OrbitLoadingBlock(),
                            ),
                          )
                        : Padding(
                            padding: EdgeInsets.fromLTRB(inset, 0, inset, 92),
                            child: CleanEmptyCard(
                              glyph: OrbitGlyph.upload,
                              title: l10n.transfersEmptyTitle,
                              body: l10n.transfersEmptyBody,
                              primaryLabel: l10n.transfersBrowseLibrary,
                              onPrimary: _browseLibrary,
                            ),
                          ),
              ),
            ],
          );
        }
        final activeUploading = active
            .where((v) => v.state == JobState.active || v.job.staging)
            .toList();
        final activeFailed =
            active.where((v) => v.state == JobState.failed).toList();
        final activeWaiting = active
            .where(
              (v) =>
                  !v.job.staging &&
                  (v.state == JobState.queued || v.state == JobState.paused),
            )
            .toList();

        Widget groupSliver(List<TransferJobView> list) => CleanSliverList(
              padding: EdgeInsets.fromLTRB(
                OrbitSpacing.page + inset,
                0,
                OrbitSpacing.page + inset,
                14,
              ),
              dividerIndent: 16,
              itemCount: list.length,
              itemBuilder: (context, index) {
                final view = list[index];
                return _TransferJobCard(
                  key: ValueKey('transfer-job-${view.id}'),
                  view: view,
                  onPause: () => _act(() => _queue.pause(view.id)),
                  onResume: () => _act(() => _queue.resume(view.id)),
                  onCancel: () => _act(() => _queue.cancel(view.id)),
                  onRetry: () => _act(() => _queue.retry(view.id)),
                  onPrioritize: () => _act(() => _queue.prioritize(view.id)),
                );
              },
            );

        return Column(
          children: [
            _header(l10n, inset),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      OrbitSpacing.page + inset,
                      4,
                      OrbitSpacing.page + inset,
                      18,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _TransferSummaryCard(
                        active: active,
                        completed: completed,
                      ),
                    ),
                  ),
                  if (activeUploading.isNotEmpty) groupSliver(activeUploading),
                  if (activeFailed.isNotEmpty) groupSliver(activeFailed),
                  if (activeWaiting.isNotEmpty) groupSliver(activeWaiting),
                  if (completed.isNotEmpty) ...[
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        OrbitSpacing.page + inset,
                        active.isEmpty ? 4 : 10,
                        OrbitSpacing.page + inset,
                        0,
                      ),
                      sliver: SliverToBoxAdapter(
                        child:
                            CleanSectionLabel(l10n.transfersCompletedSection),
                      ),
                    ),
                    CleanSliverList(
                      padding: EdgeInsets.fromLTRB(
                        OrbitSpacing.page + inset,
                        0,
                        OrbitSpacing.page + inset,
                        0,
                      ),
                      dividerIndent: 74,
                      itemCount: completed.length,
                      itemBuilder: (context, index) {
                        final view = completed[index];
                        return _CompletedTransferRow(
                          key: ValueKey('transfer-job-${view.id}'),
                          view: view,
                          loadThumbnail: loadThumbnail,
                        );
                      },
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 112)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  void _browseLibrary() {
    if (ref.read(transfersOpenProvider)) {
      ref.read(transfersOpenProvider.notifier).state = false;
    } else {
      Navigator.of(context).maybePop();
    }
    ref.read(selectedTabProvider.notifier).state = 0;
  }

  Future<void> _act(Future<void> Function() action) async {
    try {
      await action();
    } on StateError catch (error) {
      if (!mounted) return;
      final message = error.message.toString();
      OrbitToast.showOn(
        _messenger,
        message.isEmpty ? context.l10n.transfersActionUnavailable : message,
      );
    }
  }
}

class _TransferSummaryCard extends StatelessWidget {
  const _TransferSummaryCard({
    required this.active,
    required this.completed,
  });

  final List<TransferJobView> active;
  final List<TransferJobView> completed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final done = completed.length;
    final totalJobs = active.length + done;
    final progressScope = active.isNotEmpty ? active : completed;
    var doneBytes = 0;
    var totalBytes = 0;
    var uploadingCount = 0;
    var failedCount = 0;
    var waitingCount = 0;
    for (final view in active) {
      if (view.state == JobState.active || view.job.staging) {
        uploadingCount++;
      } else if (view.state == JobState.failed) {
        failedCount++;
      } else {
        waitingCount++;
      }
    }
    for (final view in progressScope) {
      final total = view.job.bytesTotal;
      if (total <= 0) continue;
      totalBytes += total;
      doneBytes += view.job.bytesDone.clamp(0, total).toInt();
    }
    final hasBytes = totalBytes > 0;
    final progress =
        hasBytes ? (doneBytes / totalBytes).clamp(0.0, 1.0).toDouble() : 0.0;
    final ringProgress = active.isEmpty && hasBytes ? 1.0 : progress;
    final ringColor = uploadingCount > 0
        ? OrbitColors.accent
        : OrbitColors.textSecondary.withOpacity(0.55);

    final title = active.isNotEmpty
        ? l10n.transfersActiveCount(active.length)
        : l10n.filesCount(done);

    // Compact numeric breakdown that never duplicates row status words.
    final breakdownParts = <String>[
      if (uploadingCount > 0)
        l10n.transfersSummaryLive(uploadingCount, totalJobs),
      if (waitingCount > 0) l10n.transfersSummaryQueued(waitingCount),
      if (failedCount > 0) l10n.transfersSummaryIssue(failedCount),
      if (done > 0) l10n.transfersSummaryDone(done),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: orbitTabularStyle(
                        theme.textTheme.headlineSmall?.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: OrbitColors.textPrimary,
                        ),
                      ),
                    ),
                    if (hasBytes && totalJobs > 1) ...[
                      const SizedBox(height: 3),
                      Text(
                        l10n.transfersBytesProgress(
                          formatBytes(doneBytes),
                          formatBytes(totalBytes),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: orbitTabularStyle(
                          theme.textTheme.bodySmall?.copyWith(
                            fontSize: 13.5,
                            color: OrbitColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (hasBytes) ...[
                const SizedBox(width: 12),
                Text(
                  '${(ringProgress * 100).round()}%',
                  style: orbitTabularStyle(
                    theme.textTheme.headlineSmall?.copyWith(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.8,
                      color: uploadingCount > 0
                          ? OrbitColors.accent
                          : OrbitColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          _TransferProgressBar(
            progress: ringProgress,
            color: ringColor,
            active: uploadingCount > 0,
            height: 8,
          ),
          if (breakdownParts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              breakdownParts.join('  ·  '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: orbitTabularStyle(
                theme.textTheme.labelMedium?.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: OrbitColors.textSecondary.withOpacity(0.85),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    this.emphasize = false,
  });

  final String label;
  final Color color;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 12.5,
              height: 1.2,
              color: emphasize ? color : OrbitColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _CompletedTransferRow extends StatelessWidget {
  const _CompletedTransferRow({
    super.key,
    required this.view,
    this.loadThumbnail,
  });

  final TransferJobView view;
  final ThumbnailLoader? loadThumbnail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final job = view.job;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: CleanMetrics.rowHorizontalPadding,
        vertical: 14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(OrbitRadii.tile),
                  border: Border.all(color: OrbitColors.settingsCardBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: FileTile(
                  key: ValueKey(
                    'transfer-file-${view.id}-${view.state.index}-${job.staging}',
                  ),
                  nodeId: job.nodeId,
                  name: job.name,
                  size: 46,
                  loadThumbnail: loadThumbnail,
                  monochromeFallback: true,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: OrbitColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _StatusPill(
                      label: l10n.transfersStateComplete,
                      color: OrbitColors.textSecondary.withOpacity(0.55),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: OrbitSpacing.two),
              ExcludeSemantics(
                child: OrbitIcon(
                  OrbitGlyph.check,
                  size: 18,
                  color: OrbitColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: OrbitSpacing.three,
            runSpacing: OrbitSpacing.one,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                l10n.transfersPartsProgress(job.partsDone, job.partCount),
                style: orbitTabularStyle(
                  theme.textTheme.bodySmall?.copyWith(
                    color: OrbitColors.textSecondary,
                  ),
                ),
              ),
              Text(
                l10n.transfersBytesProgress(
                  formatBytes(job.bytesDone),
                  formatBytes(job.bytesTotal),
                ),
                style: orbitTabularStyle(
                  theme.textTheme.bodySmall?.copyWith(
                    color: OrbitColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _PendingAction { pause, resume, cancel, retry, prioritize }

class _TransferJobCard extends StatefulWidget {
  const _TransferJobCard({
    super.key,
    required this.view,
    this.onPause,
    this.onResume,
    this.onCancel,
    this.onRetry,
    this.onPrioritize,
  });

  final TransferJobView view;
  final Future<void> Function()? onPause;
  final Future<void> Function()? onResume;
  final Future<void> Function()? onCancel;
  final Future<void> Function()? onRetry;
  final Future<void> Function()? onPrioritize;

  @override
  State<_TransferJobCard> createState() => _TransferJobCardState();
}

class _TransferJobCardState extends State<_TransferJobCard> {
  DateTime? _sampleTime;
  int? _sampleBytes;
  double? _bytesPerSecond;
  _PendingAction? _pending;
  var _confirming = false;

  @override
  void initState() {
    super.initState();
    if (widget.view.state == JobState.active) _startSample();
  }

  @override
  void didUpdateWidget(covariant _TransferJobCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.view.state != JobState.active) {
      _resetSpeed();
      return;
    }
    if (oldWidget.view.state != JobState.active || _sampleTime == null) {
      _startSample();
      return;
    }
    final bytes = widget.view.job.bytesDone;
    final previous = _sampleBytes;
    if (previous != null && bytes > previous) {
      final now = DateTime.now();
      final elapsed = now.difference(_sampleTime!);
      if (elapsed > Duration.zero) {
        _bytesPerSecond = (bytes - previous) * 1000000 / elapsed.inMicroseconds;
        _sampleTime = now;
        _sampleBytes = bytes;
      }
    }
  }

  Future<void> _run(
    _PendingAction action,
    Future<void> Function() callback,
  ) async {
    if (_pending != null) return;
    HapticFeedback.selectionClick();
    setState(() => _pending = action);
    try {
      await callback();
    } finally {
      if (mounted) setState(() => _pending = null);
    }
  }

  Future<void> _confirmCancel(Future<void> Function() callback) async {
    if (_pending != null || _confirming) return;
    _confirming = true;
    final l10n = context.l10n;
    final view = widget.view;
    final confirmed = await OrbitConfirmDialog.show(
      context,
      key: ValueKey('transfer-cancel-dialog-${view.id}'),
      confirmKey: ValueKey('transfer-cancel-confirm-${view.id}'),
      cancelKey: ValueKey('transfer-cancel-dismiss-${view.id}'),
      title: l10n.cancelUploadConfirmTitle,
      body: l10n.cancelUploadConfirmBody(view.job.name),
      confirmLabel: l10n.actionCancel,
      cancelLabel: l10n.actionClose,
      destructive: true,
    );
    _confirming = false;
    if (!confirmed || !mounted) return;
    await _run(_PendingAction.cancel, callback);
  }

  String _label(_PendingAction action, String idle) {
    final l10n = context.l10n;
    return switch (_pending) {
      _PendingAction.pause when action == _PendingAction.pause =>
        l10n.transfersPausing,
      _PendingAction.resume when action == _PendingAction.resume =>
        l10n.transfersResuming,
      _PendingAction.cancel when action == _PendingAction.cancel =>
        l10n.transfersCancelling,
      _PendingAction.retry when action == _PendingAction.retry =>
        l10n.transfersRetrying,
      _PendingAction.prioritize when action == _PendingAction.prioritize =>
        l10n.transfersPrioritizing,
      _ => idle,
    };
  }

  void _startSample() {
    _sampleTime = DateTime.now();
    _sampleBytes = widget.view.job.bytesDone;
    _bytesPerSecond = null;
  }

  void _resetSpeed() {
    _sampleTime = null;
    _sampleBytes = null;
    _bytesPerSecond = null;
  }

  String _speedLabel(UploadJob job) {
    final l10n = context.l10n;
    final speed = _bytesPerSecond;
    if (speed == null || speed <= 0) return l10n.transfersEstimating;
    final remaining =
        job.bytesTotal > job.bytesDone ? job.bytesTotal - job.bytesDone : 0;
    final etaSeconds = (remaining / speed).ceil();
    return l10n.transfersSpeedLeft(
      formatTransferSpeed(speed),
      formatTransferEta(etaSeconds),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final view = widget.view;
    final job = view.job;
    final error = job.error;
    final controls = _controls();
    final progress = job.bytesTotal <= 0
        ? 0.0
        : (job.bytesDone / job.bytesTotal).clamp(0.0, 1.0);
    final isActive = view.state == JobState.active || job.staging;
    final isFailed = view.state == JobState.failed;
    final color = isActive
        ? OrbitColors.accent
        : isFailed
            ? OrbitColors.danger.withOpacity(0.85)
            : OrbitColors.textSecondary.withOpacity(0.45);
    final barColor = isActive
        ? OrbitColors.accent
        : OrbitColors.textSecondary.withOpacity(isFailed ? 0.45 : 0.30);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(OrbitRadii.tile),
                  border: Border.all(color: OrbitColors.settingsCardBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: FileTile(
                  key: ValueKey(
                    'transfer-file-${view.id}-${view.state.index}-${job.staging}',
                  ),
                  nodeId: job.nodeId,
                  name: job.name,
                  size: 46,
                  monochromeFallback: true,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                        fontWeight:
                            isActive ? FontWeight.w600 : FontWeight.w500,
                        color: OrbitColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _StatusPill(
                      label: _stateLabel(view.state, staging: job.staging),
                      color: color,
                      emphasize: isActive || isFailed,
                    ),
                  ],
                ),
              ),
              if (!job.staging) ...[
                const SizedBox(width: OrbitSpacing.two),
                Text(
                  '${(progress * 100).round()}%',
                  style: orbitTabularStyle(
                    theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      color: isActive
                          ? OrbitColors.accent
                          : OrbitColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (isFailed && error != null && error.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              error,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                color: OrbitColors.textSecondary,
                height: 1.35,
              ),
            ),
          ],
          if (isActive || progress > 0) ...[
            const SizedBox(height: 14),
            _TransferProgressBar(
              progress: progress,
              color: barColor,
              active: isActive,
              height: 6,
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: OrbitSpacing.three,
            runSpacing: OrbitSpacing.one,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                l10n.transfersPartsProgress(
                  job.partsDone,
                  job.partCount,
                ),
                style: orbitTabularStyle(
                  theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12.5,
                    color: OrbitColors.textSecondary,
                  ),
                ),
              ),
              Text(
                l10n.transfersBytesProgress(
                  formatBytes(job.bytesDone),
                  formatBytes(job.bytesTotal),
                ),
                style: orbitTabularStyle(
                  theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12.5,
                    color: OrbitColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (view.state == JobState.active && !job.staging) ...[
            const SizedBox(height: 3),
            Text(
              _speedLabel(job),
              key: ValueKey('transfer-speed-${view.id}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: orbitTabularStyle(
                theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  color: OrbitColors.accent.withOpacity(0.9),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          if (controls.isNotEmpty) ...[
            const SizedBox(height: 10),
            if (controls.length == 2)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                children: controls,
              )
            else
              Align(
                alignment: Alignment.centerRight,
                child: controls.first,
              ),
          ],
        ],
      ),
    );
  }

  String _stateLabel(JobState state, {bool staging = false}) {
    final l10n = context.l10n;
    if (staging) return l10n.transfersPreparing;
    return switch (state) {
      JobState.active => l10n.transfersStateUploading,
      JobState.queued => l10n.transfersStateWaiting,
      JobState.paused => l10n.transfersStatePaused,
      JobState.failed => l10n.transfersStateFailed,
      JobState.complete => l10n.transfersStateComplete,
      JobState.cancelled => l10n.transfersStateCancelled,
    };
  }

  List<Widget> _controls() {
    final l10n = context.l10n;
    final view = widget.view;
    final id = view.id;
    final name = view.job.name;
    final busy = _pending != null;
    final pending = _pending;
    if (view.job.staging) {
      return [
        _actionButton(
          key: ValueKey('transfer-cancel-$id'),
          label: _label(_PendingAction.cancel, l10n.actionCancel),
          semanticLabel: l10n.transferCancelSemantics(name),
          onPressed:
              busy ? null : _callback(_PendingAction.cancel, widget.onCancel),
          secondary: true,
          pending: pending == _PendingAction.cancel,
        ),
      ];
    }
    switch (view.state) {
      case JobState.active:
        return [
          _actionButton(
            key: ValueKey('transfer-pause-$id'),
            label: _label(_PendingAction.pause, l10n.transferPause),
            semanticLabel: l10n.transferPauseSemantics(name),
            onPressed:
                busy ? null : _callback(_PendingAction.pause, widget.onPause),
            pending: pending == _PendingAction.pause,
          ),
          _actionButton(
            key: ValueKey('transfer-cancel-$id'),
            label: _label(_PendingAction.cancel, l10n.actionCancel),
            semanticLabel: l10n.transferCancelSemantics(name),
            onPressed:
                busy ? null : _callback(_PendingAction.cancel, widget.onCancel),
            secondary: true,
            pending: pending == _PendingAction.cancel,
          ),
        ];
      case JobState.queued:
        return [
          _actionButton(
            key: ValueKey('transfer-prioritize-$id'),
            label: _label(
              _PendingAction.prioritize,
              l10n.transferPrioritize,
            ),
            semanticLabel: l10n.transferPrioritizeSemantics(name),
            onPressed: busy
                ? null
                : _callback(_PendingAction.prioritize, widget.onPrioritize),
            pending: pending == _PendingAction.prioritize,
          ),
          _actionButton(
            key: ValueKey('transfer-cancel-$id'),
            label: _label(_PendingAction.cancel, l10n.actionCancel),
            semanticLabel: l10n.transferCancelSemantics(name),
            onPressed:
                busy ? null : _callback(_PendingAction.cancel, widget.onCancel),
            secondary: true,
            pending: pending == _PendingAction.cancel,
          ),
        ];
      case JobState.paused:
        return [
          _actionButton(
            key: ValueKey('transfer-resume-$id'),
            label: _label(_PendingAction.resume, l10n.transferResume),
            semanticLabel: l10n.transferResumeSemantics(name),
            onPressed:
                busy ? null : _callback(_PendingAction.resume, widget.onResume),
            pending: pending == _PendingAction.resume,
          ),
          _actionButton(
            key: ValueKey('transfer-cancel-$id'),
            label: _label(_PendingAction.cancel, l10n.actionCancel),
            semanticLabel: l10n.transferCancelSemantics(name),
            onPressed:
                busy ? null : _callback(_PendingAction.cancel, widget.onCancel),
            secondary: true,
            pending: pending == _PendingAction.cancel,
          ),
        ];
      case JobState.failed:
        return [
          _actionButton(
            key: ValueKey('transfer-retry-$id'),
            label: _label(_PendingAction.retry, l10n.actionRetry),
            semanticLabel: l10n.transferRetrySemantics(name),
            onPressed:
                busy ? null : _callback(_PendingAction.retry, widget.onRetry),
            pending: pending == _PendingAction.retry,
          ),
          _actionButton(
            key: ValueKey('transfer-cancel-$id'),
            label: _label(_PendingAction.cancel, l10n.actionCancel),
            semanticLabel: l10n.transferCancelSemantics(name),
            onPressed:
                busy ? null : _callback(_PendingAction.cancel, widget.onCancel),
            secondary: true,
            pending: pending == _PendingAction.cancel,
          ),
        ];
      case JobState.complete:
      case JobState.cancelled:
        return const [];
    }
  }

  VoidCallback? _callback(
    _PendingAction action,
    Future<void> Function()? callback,
  ) {
    if (callback == null) return null;
    if (action == _PendingAction.cancel) {
      return () => _confirmCancel(callback);
    }
    return () => _run(action, callback);
  }

  Widget _actionButton({
    required Key key,
    required String label,
    required String semanticLabel,
    required VoidCallback? onPressed,
    bool secondary = false,
    bool pending = false,
  }) {
    final Widget button = secondary
        ? TextButton(
            key: key,
            onPressed: onPressed,
            style: TextButton.styleFrom(
              foregroundColor: OrbitColors.textSecondary,
              disabledForegroundColor:
                  OrbitColors.textSecondary.withOpacity(0.55),
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: const StadiumBorder(),
            ),
            child: pending
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: OrbitColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                : Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
          )
        : OutlinedButton(
            key: key,
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              backgroundColor: OrbitColors.settingsSubtleButton,
              foregroundColor: OrbitColors.textPrimary,
              disabledBackgroundColor: OrbitColors.settingsWell,
              disabledForegroundColor: OrbitColors.textSecondary,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              side: BorderSide(color: OrbitColors.settingsCardBorder),
              shape: const StadiumBorder(),
            ),
            child: pending
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: OrbitColors.accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                : Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          );
    return Tooltip(
      message: semanticLabel,
      excludeFromSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Semantics(
          container: true,
          button: true,
          label: semanticLabel,
          child: button,
        ),
      ),
    );
  }
}

class _TransferProgressBar extends StatelessWidget {
  const _TransferProgressBar({
    required this.progress,
    required this.color,
    this.active = false,
    this.height = 6,
  });

  final double progress;
  final Color color;
  final bool active;
  final double height;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final value = progress.clamp(0.0, 1.0);
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final fillWidth =
              value <= 0 ? 0.0 : (width * value).clamp(height, width);
          return SizedBox(
            height: height,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                // Subtle recessed track with faint inner hairline definition.
                Container(
                  width: width,
                  height: height,
                  decoration: BoxDecoration(
                    color: OrbitColors.isDark
                        ? Colors.white.withOpacity(0.06)
                        : OrbitColors.settingsDivider,
                    borderRadius: BorderRadius.circular(OrbitRadii.full),
                  ),
                ),
                if (fillWidth > 0)
                  Container(
                    width: fillWidth,
                    height: height,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(OrbitRadii.full),
                      gradient: active
                          ? LinearGradient(
                              colors: [
                                color.withOpacity(0.68),
                                color,
                              ],
                            )
                          : null,
                      color: active ? null : color,
                    ),
                  ),
                // Subtle precision tip highlight for active transfers.
                if (active && fillWidth > height * 1.4)
                  Positioned(
                    left: fillWidth - height + 1.5,
                    child: Container(
                      width: height - 3,
                      height: height - 3,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.75),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
