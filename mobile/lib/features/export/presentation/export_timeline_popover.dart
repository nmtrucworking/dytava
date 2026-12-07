import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../l10n/app_localizations.dart';
import '../../workflow/widgets/workflow_common_widgets.dart';

/// Opens a dedicated, focused popover dialog displaying the 4-step export
/// timeline, background-run control, and save-to-device action when complete.
Future<void> showExportTimelinePopover(
  BuildContext context, {
  required WorkflowController flow,
  required ExportKind exportKind,
  VoidCallback? onRetry,
  VoidCallback? onMinimizeToBackground,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.52),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) {
      final palette = dialogContext.dytavaColors;
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              color: palette.surface,
              elevation: 16,
              shadowColor: Colors.black.withValues(alpha: 0.35),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: palette.isDark
                    ? BorderSide(color: palette.subtleBorder)
                    : BorderSide.none,
              ),
              clipBehavior: Clip.antiAlias,
              child: AnimatedBuilder(
                animation: flow,
                builder: (context, _) => ExportTimelinePopoverBody(
                  flow: flow,
                  exportKind: exportKind,
                  onClose: () => Navigator.of(dialogContext).pop(),
                  onMinimizeToBackground: () {
                    Navigator.of(dialogContext).pop();
                    onMinimizeToBackground?.call();
                  },
                  onRetry: onRetry,
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class ExportTimelinePopoverBody extends StatelessWidget {
  final WorkflowController flow;
  final ExportKind exportKind;
  final VoidCallback onClose;
  final VoidCallback? onMinimizeToBackground;
  final VoidCallback? onRetry;

  const ExportTimelinePopoverBody({
    super.key,
    required this.flow,
    required this.exportKind,
    required this.onClose,
    this.onMinimizeToBackground,
    this.onRetry,
  });

  String _formatBadge(AppLocalizations l10n) =>
      switch (flow.activeExportRequest?.kind ?? exportKind) {
        ExportKind.csvDiff => 'CSV',
        ExportKind.jsonReport => 'JSON',
        ExportKind.dytavaReportPdf => 'PDF',
        ExportKind.mergedDiffPdf =>
          l10n.isVietnamese ? 'PDF Hợp nhất A/B' : 'Merged PDF A/B',
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final state = flow.exportState;
    final isActive = state?.active == true;
    final hasReceipt = flow.receipt != null && state == ExportState.completed;
    final isTerminalError =
        state == ExportState.failed || state == ExportState.cancelled;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        key: const Key('export-timeline-popover'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _formatBadge(l10n),
                  style: TextStyle(
                    fontFamily: DytavaTypography.primaryFont,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: palette.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.exportTimelineTitle,
                  style: TextStyle(
                    fontFamily: DytavaTypography.primaryFont,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              IconButton(
                key: const Key('export-popover-close-btn'),
                onPressed: isActive
                    ? (onMinimizeToBackground ?? onClose)
                    : onClose,
                visualDensity: VisualDensity.compact,
                tooltip: isActive ? l10n.runExportInBackground : l10n.close,
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ExportTimelineCard(flow: flow),
          if (flow.issue != null) ...[
            const SizedBox(height: 10),
            WorkflowIssueList(issues: [flow.issue!]),
          ],
          const SizedBox(height: 14),
          if (isActive)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('export-run-background-btn'),
                    onPressed: onMinimizeToBackground ?? onClose,
                    icon: const Icon(Icons.layers_outlined, size: 18),
                    label: Text(l10n.runExportInBackground),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.primaryAccent,
                      side: BorderSide(color: palette.primaryAccent),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: state == ExportState.cancelling
                      ? null
                      : flow.cancelExport,
                  child: Text(l10n.cancelExport),
                ),
              ],
            )
          else if (hasReceipt)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.exactBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.addedBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: palette.primaryAccent,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.reportReady,
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: palette.onPrimaryContainer,
                          ),
                        ),
                      ),
                      if (flow.receipt!.fileName != null)
                        Flexible(
                          child: Text(
                            flow.receipt!.fileName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 11.5,
                              color: palette.primaryAccent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                WorkflowPrimaryButton(
                  label: l10n.saveToDevice,
                  iconAsset: DytavaIcons.export,
                  onPressed: () => _saveExportReceipt(context),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: onClose,
                  child: Text(
                    l10n.close,
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
            )
          else if (isTerminalError)
            Row(
              children: [
                if (onRetry != null) ...[
                  Expanded(
                    child: WorkflowPrimaryButton(
                      label: l10n.retry,
                      onPressed: onRetry,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                TextButton(onPressed: onClose, child: Text(l10n.close)),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _saveExportReceipt(BuildContext context) async {
    final l10n = context.l10n;
    final receipt = flow.receipt!;
    final effectiveKind = flow.activeExportRequest?.kind ?? exportKind;
    final fileName =
        receipt.fileName ??
        switch (effectiveKind) {
          ExportKind.csvDiff => 'dytava-differences.csv',
          ExportKind.jsonReport => 'dytava-report.json',
          ExportKind.dytavaReportPdf => 'dytava-report.pdf',
          ExportKind.mergedDiffPdf => 'dytava-merged-diff.pdf',
        };
    final bytes = receipt.fileBytes != null
        ? Uint8List.fromList(receipt.fileBytes!)
        : Uint8List.fromList(utf8.encode(receipt.previewText));
    final mimeType = fileName.endsWith('.csv')
        ? 'text/csv'
        : fileName.endsWith('.pdf')
        ? 'application/pdf'
        : 'application/json';
    try {
      final uri = await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );
      if (context.mounted && uri != null) {
        DytavaToast.success(
          context,
          l10n.reportSavedToast,
          title: l10n.reportSavedTitle,
        );
      }
    } catch (_) {
      if (context.mounted) {
        DytavaToast.error(
          context,
          l10n.chooseAnotherLocationRetry,
          title: l10n.unableToSaveReport,
        );
      }
    }
  }
}

enum _TimelineStepStatus { pending, active, done, failed, cancelled }

class ExportTimelineCard extends StatelessWidget {
  final WorkflowController flow;
  const ExportTimelineCard({super.key, required this.flow});

  static const List<ExportState> _orderedStages = [
    ExportState.validating,
    ExportState.rendering,
    ExportState.verifying,
    ExportState.publishing,
  ];

  int _stageIndex(ExportState? state) => switch (state) {
    ExportState.requested => 0,
    ExportState.validating => 0,
    ExportState.rendering => 1,
    ExportState.verifying => 2,
    ExportState.publishing => 3,
    ExportState.completed => 4,
    _ => -1,
  };

  _TimelineStepStatus _statusFor(int idx) {
    final state = flow.exportState;
    if (state == ExportState.completed) return _TimelineStepStatus.done;
    if (state == ExportState.failed || state == ExportState.cancelled) {
      final failIdx = _stageIndex(flow.exportFailedStage);
      final targetIdx = failIdx < 0 ? 0 : failIdx;
      if (idx < targetIdx) return _TimelineStepStatus.done;
      if (idx == targetIdx) {
        return state == ExportState.failed
            ? _TimelineStepStatus.failed
            : _TimelineStepStatus.cancelled;
      }
      return _TimelineStepStatus.pending;
    }
    if (state == ExportState.cancelling) {
      final failIdx = _stageIndex(flow.exportFailedStage);
      final targetIdx = failIdx < 0 ? 0 : failIdx;
      if (idx < targetIdx) return _TimelineStepStatus.done;
      if (idx == targetIdx) return _TimelineStepStatus.cancelled;
      return _TimelineStepStatus.pending;
    }
    final activeIdx = _stageIndex(state);
    if (idx < activeIdx) return _TimelineStepStatus.done;
    if (idx == activeIdx) return _TimelineStepStatus.active;
    return _TimelineStepStatus.pending;
  }

  String _formatClock(DateTime dt) {
    String pad(int n) => n.toString().padLeft(2, '0');
    return '${pad(dt.hour)}:${pad(dt.minute)}:${pad(dt.second)}';
  }

  String? _elapsedLabel() {
    final start = flow.exportStartedAt;
    final end = flow.exportCompletedAt;
    if (start == null || end == null) return null;
    final ms = end.difference(start).inMilliseconds;
    if (ms < 1000) return '${ms}ms';
    return '${(ms / 1000).toStringAsFixed(1)}s';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final steps = [
      (l10n.exportStepValidateTitle, l10n.exportStepValidateDesc),
      (l10n.exportStepRenderTitle, l10n.exportStepRenderDesc),
      (l10n.exportStepVerifyTitle, l10n.exportStepVerifyDesc),
      (l10n.exportStepPublishTitle, l10n.exportStepPublishDesc),
    ];
    final elapsed = _elapsedLabel();
    final state = flow.exportState;
    return Container(
      key: const Key('export-timeline-card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (elapsed != null ||
              state == ExportState.cancelled ||
              state == ExportState.failed) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (elapsed != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: palette.primaryContainer,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      elapsed,
                      style: TextStyle(
                        fontFamily: 'IBM Plex Mono',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.onPrimaryContainer,
                      ),
                    ),
                  )
                else if (state == ExportState.cancelled)
                  Text(
                    l10n.exportStatusCancelled,
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: palette.modified,
                    ),
                  )
                else if (state == ExportState.failed)
                  Text(
                    l10n.exportStatusFailed,
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: palette.danger,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          for (var i = 0; i < steps.length; i++)
            _TimelineStepRow(
              title: steps[i].$1,
              description: steps[i].$2,
              status: _statusFor(i),
              timestamp: flow.exportStageTimes[_orderedStages[i]] != null
                  ? _formatClock(flow.exportStageTimes[_orderedStages[i]]!)
                  : null,
              isLast: i == steps.length - 1,
            ),
        ],
      ),
    );
  }
}

class _TimelineStepRow extends StatelessWidget {
  final String title;
  final String description;
  final _TimelineStepStatus status;
  final String? timestamp;
  final bool isLast;

  const _TimelineStepRow({
    required this.title,
    required this.description,
    required this.status,
    required this.timestamp,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final Widget indicator = switch (status) {
      _TimelineStepStatus.done => Icon(
        Icons.check_circle_rounded,
        size: 18,
        color: palette.primaryAccent,
      ),
      _TimelineStepStatus.active => SizedBox(
        width: 18,
        height: 18,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: palette.primaryAccent,
          ),
        ),
      ),
      _TimelineStepStatus.failed => Icon(
        Icons.error_rounded,
        size: 18,
        color: palette.danger,
      ),
      _TimelineStepStatus.cancelled => Icon(
        Icons.cancel_rounded,
        size: 18,
        color: palette.modified,
      ),
      _TimelineStepStatus.pending => Icon(
        Icons.radio_button_unchecked_rounded,
        size: 18,
        color: palette.textMuted,
      ),
    };
    final titleColor = switch (status) {
      _TimelineStepStatus.done ||
      _TimelineStepStatus.active => palette.textPrimary,
      _TimelineStepStatus.failed => palette.danger,
      _TimelineStepStatus.cancelled => palette.modified,
      _TimelineStepStatus.pending => palette.textMuted,
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                indicator,
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: status == _TimelineStepStatus.done
                          ? palette.primaryAccent.withValues(alpha: 0.45)
                          : palette.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 12.5,
                            fontWeight:
                                status == _TimelineStepStatus.active ||
                                    status == _TimelineStepStatus.done
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: titleColor,
                          ),
                        ),
                      ),
                      if (timestamp != null)
                        Text(
                          timestamp!,
                          style: TextStyle(
                            fontFamily: 'IBM Plex Mono',
                            fontSize: 10.5,
                            color: palette.textSecondary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    description,
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 11,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
