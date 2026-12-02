import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../domain/workflow.dart';
import 'export/csv_exporter.dart';
import 'export/json_exporter.dart';
import 'export/merged_diff_pdf_exporter.dart';
import 'export/pdf_report_exporter.dart';
import 'export/pdf_theme.dart';

export 'export/csv_exporter.dart';
export 'export/json_exporter.dart';
export 'export/merged_diff_pdf_exporter.dart';
export 'export/pdf_report_exporter.dart';
export 'export/pdf_theme.dart';

/// Portable local report preview and coordinator; delegates rendering to
/// dedicated CSV, JSON, Dytava PDF, and Merged Diff PDF A/B exporters.
final class MobileExportPort implements ExportPort {
  @override
  bool supports(ExportKind kind) =>
      kind == ExportKind.csvDiff ||
      kind == ExportKind.jsonReport ||
      kind == ExportKind.dytavaReportPdf ||
      kind == ExportKind.mergedDiffPdf;

  @override
  Future<PreparedExport> render(
    ComparisonResult result,
    ExportRequest request,
    Cancellation cancel,
  ) async {
    cancel.check();
    if (!supports(request.kind)) {
      throw const WorkflowIssue(
        'EXPORT_CAPABILITY_DISABLED',
        'Chọn CSV, JSON hoặc PDF.',
      );
    }
    Uint8List? fontReg;
    Uint8List? fontBold;
    if (request.kind == ExportKind.dytavaReportPdf ||
        request.kind == ExportKind.mergedDiffPdf) {
      (fontReg, fontBold) = await ensureUnicodeFontBytes();
    }
    final output = kIsWeb
        ? await renderMobileReportAsync(
            result,
            request,
            unicodeFontRegular: fontReg,
            unicodeFontBold: fontBold,
          )
        : await Isolate.run(
            () => renderMobileReportAsync(
              result,
              request,
              unicodeFontRegular: fontReg,
              unicodeFontBold: fontBold,
            ),
          );
    cancel.check();
    return output;
  }

  @override
  Future<void> verify(PreparedExport pending, Cancellation cancel) async {
    cancel.check();
    if (pending.previewText.isEmpty) {
      throw const WorkflowIssue('EXPORT_EMPTY', 'Báo cáo trống.');
    }
    if (pending.fileName?.endsWith('.pdf') == true &&
        (pending.fileBytes == null || pending.fileBytes!.isEmpty)) {
      throw const WorkflowIssue(
        'EXPORT_VERIFICATION_FAILED',
        'Tệp PDF không hợp lệ.',
      );
    }
  }

  @override
  Future<ExportReceipt> publish(
    PreparedExport pending,
    String attemptId,
    Cancellation cancel,
  ) async {
    cancel.check();
    return ExportReceipt(
      attemptId,
      pending.previewText,
      previewOnly: true,
      fileName: pending.fileName,
      fileBytes: pending.fileBytes,
    );
  }

  @override
  Future<void> discard(PreparedExport? pending) async {}
}

List<CellDifference> _selectExportCells(
  ComparisonResult result,
  ExportRequest request,
) =>
    result.cells
        .where(
          (c) =>
              request.selection == ExportSelection.fullComparison ||
              ['different', 'unresolved'].contains(c.decision.status.name),
        )
        .toList();

/// Asynchronous entry point that supports full TrueType Unicode PDF generation
/// (`dytavaReportPdf` and `mergedDiffPdf`) as well as CSV and JSON exports.
///
/// Set [allowAutoFontResolve] to `false` in tests to simulate font loading failure
/// and verify that non-ASCII Unicode exports fail closed with `PDF_UNICODE_FONT_UNAVAILABLE`.
Future<PreparedExport> renderMobileReportAsync(
  ComparisonResult result,
  ExportRequest request, {
  Uint8List? unicodeFontRegular,
  Uint8List? unicodeFontBold,
  bool allowAutoFontResolve = true,
}) async {
  if (request.kind == ExportKind.dytavaReportPdf) {
    final cells = _selectExportCells(result, request);
    final (reg, bold) = allowAutoFontResolve
        ? resolveSyncFontBytes(unicodeFontRegular, unicodeFontBold)
        : (unicodeFontRegular, unicodeFontBold);
    return await renderDytavaPdfReport(
      result,
      request,
      cells,
      fontRegularBytes: reg,
      fontBoldBytes: bold,
    );
  }
  if (request.kind == ExportKind.mergedDiffPdf) {
    final cells = _selectExportCells(result, request);
    final (reg, bold) = allowAutoFontResolve
        ? resolveSyncFontBytes(unicodeFontRegular, unicodeFontBold)
        : (unicodeFontRegular, unicodeFontBold);
    return await renderMergedDiffPdfReport(
      result,
      request,
      cells,
      fontRegularBytes: reg,
      fontBoldBytes: bold,
    );
  }
  return renderMobileReport(result, request);
}

/// Synchronous entry point for CSV, JSON, and synchronous PDF fallback tests.
PreparedExport renderMobileReport(
  ComparisonResult result,
  ExportRequest request,
) {
  final cells = _selectExportCells(result, request);
  if (request.kind == ExportKind.csvDiff) {
    return renderCsvDiffExport(result, request, cells);
  }
  if (request.kind == ExportKind.dytavaReportPdf) {
    final previewText = buildDytavaPdfPreviewText(result, request, cells);
    return PreparedExport(
      previewText,
      cells.length,
      fileName: 'dytava-report.pdf',
      fileBytes: encodeUnicodePdfFallback(previewText),
    );
  }
  if (request.kind == ExportKind.mergedDiffPdf) {
    final previewText = buildMergedDiffPdfPreviewText(result, request, cells);
    return PreparedExport(
      previewText,
      cells.length,
      fileName: 'dytava-merged-diff.pdf',
      fileBytes: encodeUnicodePdfFallback(previewText),
    );
  }
  return renderJsonReportExport(result, request, cells);
}
