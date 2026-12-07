import 'package:flutter/material.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../l10n/app_localizations.dart';
import '../../workflow/widgets/workflow_common_widgets.dart';

/// Focused Export Setup modal: format selection, report scope, confirmation,
/// and triggering the separate Export Timeline popover.
class ExportScreenView extends StatelessWidget {
  final WorkflowController flow;
  final ExportKind exportKind;
  final ExportSelection selection;
  final bool scopeConfirmed;
  final ValueChanged<ExportKind> onKindChanged;
  final ValueChanged<ExportSelection> onSelectionChanged;
  final ValueChanged<bool> onScopeConfirmedChanged;
  final VoidCallback onRunExportPreview;
  final VoidCallback onBackToResults;

  const ExportScreenView({
    super.key,
    required this.flow,
    required this.exportKind,
    required this.selection,
    required this.scopeConfirmed,
    required this.onKindChanged,
    required this.onSelectionChanged,
    required this.onScopeConfirmedChanged,
    required this.onRunExportPreview,
    required this.onBackToResults,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 4),
        Text(
          l10n.exportReport,
          style: TextStyle(
            fontFamily: DytavaTypography.primaryFont,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.includeComparedCells(flow.result!.cells.length),
          style: TextStyle(
            fontFamily: DytavaTypography.primaryFont,
            fontSize: 13,
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        RadioGroup<ExportKind>(
          groupValue: exportKind,
          onChanged: (value) {
            if (value != null) onKindChanged(value);
          },
          child: Column(
            children: [
              for (final kind in [
                ExportKind.csvDiff,
                ExportKind.jsonReport,
                ExportKind.dytavaReportPdf,
                if (flow.exporter.supports(ExportKind.mergedDiffPdf))
                  ExportKind.mergedDiffPdf,
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: exportKind == kind
                        ? palette.primaryContainer
                        : palette.surfaceMuted,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: exportKind == kind
                            ? palette.primaryAccent
                            : palette.border,
                        width: exportKind == kind ? 1.4 : 1.0,
                      ),
                    ),
                    child: RadioListTile<ExportKind>(
                      value: kind,
                      enabled: !flow.busy,
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      controlAffinity: ListTileControlAffinity.trailing,
                      activeColor: palette.primaryAccent,
                      title: Text(
                        switch (kind) {
                          ExportKind.csvDiff => 'CSV',
                          ExportKind.jsonReport => 'JSON',
                          ExportKind.dytavaReportPdf => 'PDF',
                          ExportKind.mergedDiffPdf =>
                            l10n.isVietnamese
                                ? 'PDF Hợp nhất A/B'
                                : 'Merged PDF A/B',
                        },
                        style: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: exportKind == kind
                              ? palette.onPrimaryContainer
                              : palette.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        switch (kind) {
                          ExportKind.csvDiff => l10n.csvSubtitle,
                          ExportKind.jsonReport => l10n.jsonSubtitle,
                          ExportKind.dytavaReportPdf => l10n.pdfSubtitle,
                          ExportKind.mergedDiffPdf => l10n.mergedPdfSubtitle,
                        },
                        style: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 11.5,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<ExportSelection>(
          isExpanded: true,
          initialValue: selection,
          decoration: InputDecoration(
            labelText: l10n.reportScope,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          items: [
            DropdownMenuItem(
              value: ExportSelection.fullComparison,
              child: Text(l10n.fullComparison),
            ),
            DropdownMenuItem(
              value: ExportSelection.differencesOnly,
              child: Text(l10n.differencesAndUnresolved),
            ),
          ],
          onChanged: flow.busy
              ? null
              : (v) {
                  if (v != null) onSelectionChanged(v);
                },
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: scopeConfirmed
                ? palette.primaryContainer
                : palette.surfaceMuted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: scopeConfirmed ? palette.primaryAccent : palette.border,
              ),
            ),
            child: CheckboxListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              activeColor: DytavaColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(
                l10n.confirmFormatAndReportScope,
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              value: scopeConfirmed,
              onChanged: flow.busy
                  ? null
                  : (v) => onScopeConfirmedChanged(v ?? false),
            ),
          ),
        ),
        WorkflowPrimaryButton(
          label: l10n.prepareReport,
          onPressed:
              scopeConfirmed && flow.exporter.supports(exportKind) && !flow.busy
              ? onRunExportPreview
              : null,
        ),
        if (flow.issue != null) ...[
          const SizedBox(height: 8),
          WorkflowIssueList(issues: [flow.issue!]),
        ],
        const SizedBox(height: 4),
        TextButton(
          onPressed: onBackToResults,
          child: Text(
            l10n.cancel,
            style: TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
