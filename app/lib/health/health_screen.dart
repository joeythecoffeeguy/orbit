import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../main.dart';
import '../ui/clean_surfaces.dart';
import '../ui/format.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import '../vault/health_scan.dart';

class HealthScreen extends ConsumerStatefulWidget {
  const HealthScreen({super.key});

  @override
  ConsumerState<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends ConsumerState<HealthScreen> {
  HealthReport? _report;
  Map<String, String> _namesByVersion = const {};
  var _scanning = true;
  var _repairing = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  HealthScanner _scanner() {
    final session = ref.read(vaultSessionProvider);
    if (session == null) throw StateError('no vault session');
    Directory? vaultRoot;
    try {
      final support = ref.read(appDirectoryProvider);
      vaultRoot = Directory(
        p.join(support.path, 'orbit', session.vaultId),
      );
    } on Object {
      vaultRoot = null;
    }
    return HealthScanner(
      db: ref.read(databaseProvider),
      gateway: ref.read(telegramGatewayProvider),
      parityGateway: ref.read(parityGatewayProvider),
      filewrapKey: session.filewrapKey,
      vaultRoot: vaultRoot,
    );
  }

  Future<void> _repair() async {
    if (_repairing || _scanning) return;
    final l10n = context.l10n;
    setState(() => _repairing = true);
    try {
      final reports = await _scanner().repairAll();
      final repaired = reports.fold<int>(
        0,
        (sum, report) => sum + report.repairedPartNumbers.length,
      );
      await _scan();
      if (!mounted) return;
      OrbitToast.show(
        context,
        repaired == 0
            ? l10n.healthRepairNone
            : repaired == 1
                ? l10n.healthRepairedOne
                : l10n.healthRepairedMany(repaired),
      );
    } on Object {
      if (!mounted) return;
      OrbitToast.show(context, l10n.healthRepairFailed);
    } finally {
      if (mounted) setState(() => _repairing = false);
    }
  }

  Future<void> _scan() async {
    if (!_scanning) {
      setState(() {
        _scanning = true;
        _failed = false;
      });
    }
    try {
      final db = ref.read(databaseProvider);
      final entries = await db.allVersionsWithParts();
      final report = await _scanner().scan(
        versions: entries,
        shouldStop: () async => mounted,
      );
      if (!mounted) return;
      final nodes = await db.allNodes();
      final nodeNames = {for (final node in nodes) node.id: node.name};
      if (!mounted) return;
      final unknownFile = context.l10n.healthUnknownFile;
      final names = {
        for (final entry in entries)
          entry.version.id: nodeNames[entry.version.nodeId] ?? unknownFile,
      };
      if (!mounted) return;
      setState(() {
        _report = report;
        _namesByVersion = names;
        _scanning = false;
        _failed = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final report = _report;
    final total = report?.parts.length ?? 0;
    final verified = report?.verified ?? 0;
    final issues = report == null
        ? const <PartHealth>[]
        : [
            for (final part in report.parts)
              if (part.status != PartHealthStatus.verified) part,
          ];
    final fraction = total == 0 ? 0.0 : verified / total;
    final percent = total == 0 ? null : (fraction * 100).round();
    return CleanPageScaffold(
      title: l10n.settingsHealthTitle,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final inset = cleanContentInset(constraints.maxWidth);
          final hPad = EdgeInsets.symmetric(
            horizontal: OrbitSpacing.page + inset,
          );
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  OrbitSpacing.page + inset,
                  4,
                  OrbitSpacing.page + inset,
                  0,
                ),
                sliver: SliverList.list(
                  children: [
                    CleanGroupCard(
                      dividers: false,
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                      children: [
                        Center(
                          child: _HealthRing(
                            fraction: fraction,
                            percent: percent,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _status(report, l10n),
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: OrbitColors.textPrimary,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _lastChecked(report, l10n),
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: OrbitColors.textSecondary,
                                  ),
                        ),
                        if (_scanning) ...[
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius:
                                BorderRadius.circular(OrbitRadii.full),
                            child: LinearProgressIndicator(
                              minHeight: 3,
                              backgroundColor: OrbitColors.settingsDivider,
                              color: OrbitColors.accent,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Center(
                          child: OrbitBusyButton(
                            key: const ValueKey('health-scan'),
                            outlined: true,
                            busy: _scanning,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: OrbitColors.settingsSubtleButton,
                              foregroundColor: OrbitColors.textPrimary,
                              disabledForegroundColor:
                                  OrbitColors.textSecondary,
                              side: BorderSide(
                                color: OrbitColors.settingsCardBorder,
                              ),
                              shape: const StadiumBorder(),
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 11,
                              ),
                            ),
                            onPressed: _scanning ? null : _scan,
                            child: Text(
                              _scanning
                                  ? l10n.healthScanningButton
                                  : l10n.healthScanAgain,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    CleanGroupCard(
                      children: [
                        _CountRow(
                          label: l10n.healthPartsChecked,
                          value: total,
                          glyph: OrbitGlyph.shieldCheck,
                          tint: OrbitColors.textPrimary,
                        ),
                        _CountRow(
                          label: l10n.healthMissing,
                          value: report?.missing ?? 0,
                          glyph: OrbitGlyph.alert,
                          tint: (report?.missing ?? 0) > 0
                              ? OrbitColors.danger
                              : OrbitColors.textPrimary,
                          color: (report?.missing ?? 0) > 0
                              ? OrbitColors.danger
                              : null,
                        ),
                        _CountRow(
                          label: l10n.healthUnreadable,
                          value: report?.unreadable ?? 0,
                          glyph: OrbitGlyph.warning,
                          tint: (report?.unreadable ?? 0) > 0
                              ? OrbitColors.warning
                              : OrbitColors.textPrimary,
                          color: (report?.unreadable ?? 0) > 0
                              ? OrbitColors.warning
                              : null,
                        ),
                      ],
                    ),
                    if (issues.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      CleanSectionLabel(l10n.healthIssuesSection),
                    ],
                  ],
                ),
              ),
              if (issues.isNotEmpty) ...[
                CleanSliverList(
                  padding: hPad,
                  itemCount: issues.length,
                  itemBuilder: (context, index) {
                    final issue = issues[index];
                    return _IssueRow(
                      issue: issue,
                      fileName: _namesByVersion[issue.versionId] ??
                          l10n.healthUnknownFile,
                    );
                  },
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    OrbitSpacing.page + inset,
                    14,
                    OrbitSpacing.page + inset,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: CleanGroupCard(
                      dividers: false,
                      padding: const EdgeInsets.all(18),
                      children: [
                        Text(
                          l10n.healthParityInfo,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: OrbitColors.textSecondary,
                                    height: 1.45,
                                  ),
                        ),
                        const SizedBox(height: 14),
                        OrbitBusyButton(
                          key: const ValueKey('health-repair'),
                          busy: _repairing,
                          expanded: true,
                          style: FilledButton.styleFrom(
                            backgroundColor: OrbitColors.settingsCta,
                            foregroundColor: OrbitColors.settingsCtaForeground,
                            disabledBackgroundColor:
                                OrbitColors.settingsSubtleButton,
                            disabledForegroundColor: OrbitColors.textSecondary,
                            shape: const StadiumBorder(),
                            minimumSize: const Size.fromHeight(48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: OrbitSpacing.four,
                              vertical: OrbitSpacing.three,
                            ),
                          ),
                          onPressed: _scanning || _repairing ? null : _repair,
                          child: Text(
                            _repairing
                                ? l10n.healthRepairing
                                : l10n.healthRepairButton,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
            ],
          );
        },
      ),
    );
  }

  String _status(HealthReport? report, AppLocalizations l10n) {
    if (_failed) return l10n.healthStatusFailed;
    if (_scanning) return l10n.healthStatusChecking;
    if (report == null) return l10n.healthStatusNotChecked;
    if (report.parts.isEmpty) return l10n.healthStatusNothingToCheck;
    if (report.healthy) return l10n.healthStatusAllIntact;
    final count = report.missing + report.unreadable;
    return count == 1
        ? l10n.healthStatusOneNeedsAttention
        : l10n.healthStatusManyNeedAttention(count);
  }

  String _lastChecked(HealthReport? report, AppLocalizations l10n) {
    if (report == null) {
      return _scanning
          ? l10n.healthLastCheckedReading
          : l10n.healthStatusNotChecked;
    }
    if (report.parts.isEmpty) {
      return l10n.healthLastCheckedImportThenScan;
    }
    return l10n.healthLastChecked(
      formatCheckedAt(report.finishedAt, l10n: l10n),
    );
  }
}

class _HealthRing extends StatelessWidget {
  const _HealthRing({required this.fraction, required this.percent});

  final double fraction;
  final int? percent;

  @override
  Widget build(BuildContext context) {
    final value = percent;
    final l10n = context.l10n;
    final duration = MediaQuery.of(context).disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 420);
    final centerContent = Center(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value == null ? '—' : '$value%',
                style: orbitTabularStyle(
                  Theme.of(context).textTheme.displaySmall,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.healthVerified,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      label: value == null
          ? l10n.healthRingSemanticsNoParts
          : l10n.healthRingSemanticsPercent(value),
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: SizedBox(
            width: 148,
            height: 148,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: fraction),
              duration: duration,
              curve: Curves.easeOutCubic,
              child: centerContent,
              builder: (context, animatedFraction, child) => CustomPaint(
                key: const ValueKey('health-ring'),
                painter: _RingPainter(
                  fraction: animatedFraction,
                  accent: OrbitColors.accent,
                  track: OrbitColors.settingsDivider,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.fraction,
    required this.accent,
    required this.track,
  });

  final double fraction;
  final Color accent;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - stroke / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawCircle(center, radius, trackPaint);
    if (fraction <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = accent;
    canvas.drawArc(
      rect,
      -pi / 2,
      2 * pi * fraction.clamp(0.0, 1.0),
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.accent != accent ||
      oldDelegate.track != track;
}

class _CountRow extends StatelessWidget {
  const _CountRow({
    required this.label,
    required this.value,
    required this.glyph,
    required this.tint,
    this.color,
  });

  final String label;
  final int value;
  final OrbitGlyph glyph;
  final Color tint;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CleanMetrics.rowMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CleanMetrics.rowHorizontalPadding,
          vertical: CleanMetrics.rowVerticalPadding - 3,
        ),
        child: Row(
          children: [
            OrbitIcon(glyph, size: CleanMetrics.glyphSize, color: tint),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: OrbitColors.textPrimary,
                    ),
              ),
            ),
            const SizedBox(width: OrbitSpacing.two),
            Text(
              '$value',
              style: orbitTabularStyle(
                Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 15.5,
                      color: color ?? OrbitColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IssueRow extends StatelessWidget {
  const _IssueRow({required this.issue, required this.fileName});

  final PartHealth issue;
  final String fileName;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l10n = context.l10n;
    final missing = issue.status == PartHealthStatus.missing;
    final color = missing ? OrbitColors.danger : OrbitColors.warning;
    final status =
        missing ? l10n.healthMissingStatus : l10n.healthUnreadableStatus;
    final detail = issue.detail;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CleanMetrics.rowMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CleanMetrics.rowHorizontalPadding,
          vertical: 12,
        ),
        child: Row(
          children: [
            OrbitIcon(
              missing ? OrbitGlyph.alert : OrbitGlyph.warning,
              size: CleanMetrics.glyphSize,
              color: color,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: OrbitColors.textPrimary,
                        ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail == null
                        ? l10n.healthPartStatus(issue.partNumber, status)
                        : l10n.healthPartStatusWithDetail(
                            issue.partNumber,
                            status,
                            detail,
                          ),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: OrbitColors.textSecondary,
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
}
