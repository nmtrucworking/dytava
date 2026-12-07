import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/workflow.dart';
import 'pdf_theme.dart';

String buildDytavaPdfPreviewText(
  ComparisonResult result,
  ExportRequest request,
  List<CellDifference> cells,
) {
  final exactCount = result.cells
      .where((c) => c.decision.status.name == 'exact')
      .length;
  final eqCount = result.cells
      .where((c) => c.decision.status.name == 'equivalent')
      .length;
  final diffCount = result.cells
      .where((c) => c.decision.status.name == 'different')
      .length;
  final unresCount = result.cells
      .where((c) => c.decision.status.name == 'unresolved')
      .length;

  final lines = <String>[
    'DYTAVA - EXCEL COMPARE REPORT (PDF)',
    '============================================================',
    'Report ID      : ${result.id}',
    'Scope          : ${request.selection.name}',
    'Alignment Mode : ${result.plan.config.mode.name}',
    'Direction      : ${result.plan.config.direction.name}',
    'Total Cells    : ${result.cells.length} (Selected: ${cells.length})',
    'Summary        : Exact=$exactCount | Equivalent=$eqCount | Different=$diffCount | Unresolved=$unresCount',
    '------------------------------------------------------------',
    'CELL DIFFERENCES & VERDICTS (COMPLETE - NO TRUNCATION):',
  ];

  if (cells.isEmpty) {
    lines.add('  (No cell differences in selected scope)');
  } else {
    for (var i = 0; i < cells.length; i++) {
      final c = cells[i];
      final sheetLabel = result.sheetPair != null
          ? '${result.sheetPair!.nameA}->${result.sheetPair!.nameB} '
          : '';
      final rawA = (c.a.rawLexeme ?? '').replaceAll(RegExp(r'[\r\n]+'), ' ');
      final rawB = (c.b.rawLexeme ?? '').replaceAll(RegExp(r'[\r\n]+'), ' ');
      lines.add(
        '${(i + 1).toString().padLeft(3, '0')}. [${c.decision.status.name.toUpperCase()}] '
        '$sheetLabel${c.mapping.fieldA} (Row ${c.rowA} -> ${c.rowB}): '
        '"$rawA"  -->  "$rawB"',
      );
    }
  }

  if (result.structural.isNotEmpty) {
    lines.add('------------------------------------------------------------');
    lines.add('STRUCTURAL CHANGES (${result.structural.length}):');
    for (final s in result.structural) {
      lines.add('  - ${s.kind} (${s.side.name.toUpperCase()}): ${s.recordId}');
    }
  }

  if (result.unresolvedRecords.isNotEmpty) {
    lines.add('------------------------------------------------------------');
    lines.add('UNRESOLVED RECORDS (${result.unresolvedRecords.length}):');
    for (final u in result.unresolvedRecords) {
      lines.add(
        '  - ${u.reason}: A=[${u.recordsA.join(", ")}] | B=[${u.recordsB.join(", ")}]',
      );
    }
  }

  return lines.join('\n');
}

/// Renders the complete Dytava Comparison Report PDF with embedded TrueType
/// Unicode fonts, dynamic multi-page flow without any hard 2,000-page cap,
/// and 100% data preservation.
Future<PreparedExport> renderDytavaPdfReport(
  ComparisonResult result,
  ExportRequest request,
  List<CellDifference> cells, {
  Uint8List? fontRegularBytes,
  Uint8List? fontBoldBytes,
}) async {
  final previewText = buildDytavaPdfPreviewText(result, request, cells);
  final theme = buildVerifiedPdfUnicodeTheme(
    fontRegularBytes,
    fontBoldBytes,
    reportTextToVerify: previewText,
  );
  final doc = pw.Document(
    title: 'Dytava Comparison Report - ${result.id}',
    author: 'Dytava Mobile',
    subject: 'Spreadsheet Comparison Report (${request.selection.name})',
    compress: false,
    theme: theme,
  );

  final exactCount = result.cells
      .where((c) => c.decision.status.name == 'exact')
      .length;
  final eqCount = result.cells
      .where((c) => c.decision.status.name == 'equivalent')
      .length;
  final diffCount = result.cells
      .where((c) => c.decision.status.name == 'different')
      .length;
  final unresCount = result.cells
      .where((c) => c.decision.status.name == 'unresolved')
      .length;

  const int chunkSize = 40;
  final cellChunks = <List<CellDifference>>[];
  for (var i = 0; i < cells.length; i += chunkSize) {
    final end = (i + chunkSize < cells.length) ? i + chunkSize : cells.length;
    cellChunks.add(cells.sublist(i, end));
  }

  final dynamicMaxPages = math.max(
    200,
    (cells.length ~/ 8) + (result.structural.length ~/ 15) + 50,
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      maxPages: dynamicMaxPages,
      header: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        margin: const pw.EdgeInsets.only(bottom: 12),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.8),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'DYTAVA — EXCEL COMPARE REPORT',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.green900,
              ),
            ),
            pw.Text(
              'ID: ${result.id} · Scope: ${request.selection.name}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
      footer: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 6),
        margin: const pw.EdgeInsets.only(top: 10),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: PdfColors.grey300, width: 0.6),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Dytava On-Device Verification Report · Unicode Preserved',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
      build: (context) => [
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            color: PdfColors.green50,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            border: pw.Border.all(color: PdfColors.green200),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Comparison Summary',
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green900,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                'Alignment Mode: ${result.plan.config.mode.name}   |   '
                'Direction: ${result.plan.config.direction.name}   |   '
                'Matched Records: ${result.matchedRecords}',
                style: const pw.TextStyle(fontSize: 9.5),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Total Compared Cells: ${result.cells.length} (Exported in Scope: ${cells.length})',
                style: const pw.TextStyle(fontSize: 9.5),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Exact: $exactCount   |   Equivalent: $eqCount   |   '
                'Different: $diffCount   |   Unresolved: $unresCount',
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 14),
        pw.Text(
          'Cell Verdicts & Evidence (${cells.length} items)',
          style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        if (cells.isEmpty)
          pw.Text(
            'No cell differences in the selected report scope.',
            style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
          )
        else
          for (var cIdx = 0; cIdx < cellChunks.length; cIdx++) ...[
            // Table must be a direct child of MultiPage (not wrapped in Padding)
            // so SpanningWidget splits rows across pages in O(N) instead of looping.
            pw.TableHelper.fromTextArray(
              headers: const [
                '#',
                'Status',
                'Field / Location',
                'Source A (Original)',
                'Source B (Updated)',
                'Rule',
              ],
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.green800,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.2),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 4,
              ),
              columnWidths: {
                0: const pw.FixedColumnWidth(26),
                1: const pw.FixedColumnWidth(54),
                2: const pw.FlexColumnWidth(1.4),
                3: const pw.FlexColumnWidth(2.0),
                4: const pw.FlexColumnWidth(2.0),
                5: const pw.FlexColumnWidth(1.1),
              },
              data: [
                for (var i = 0; i < cellChunks[cIdx].length; i++)
                  () {
                    final globalIdx = cIdx * chunkSize + i + 1;
                    final c = cellChunks[cIdx][i];
                    final loc = c.locationA ?? c.locationB ?? '${c.rowA}->${c.rowB}';
                    return [
                      '$globalIdx',
                      c.decision.status.name.toUpperCase(),
                      '${c.mapping.fieldA.isNotEmpty ? c.mapping.fieldA : c.mapping.fieldB}\n($loc)',
                      c.a.rawLexeme ?? '',
                      c.b.rawLexeme ?? '',
                      c.decision.ruleId,
                    ];
                  }(),
              ],
            ),
            pw.SizedBox(height: 8),
          ],
        if (result.structural.isNotEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Text(
            'Structural Changes (${result.structural.length})',
            style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const ['Kind', 'Side', 'Record / Field Identifier'],
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.blueGrey800,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8.2),
            data: [
              for (final s in result.structural)
                [s.kind, s.side.name.toUpperCase(), s.recordId],
            ],
          ),
        ],
        if (result.unresolvedRecords.isNotEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Text(
            'Unresolved Records (${result.unresolvedRecords.length})',
            style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const ['Reason', 'Records A', 'Records B'],
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.amber900,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8.2),
            data: [
              for (final u in result.unresolvedRecords)
                [u.reason, u.recordsA.join(', '), u.recordsB.join(', ')],
            ],
          ),
        ],
      ],
    ),
  );

  final pdfBytes = await doc.save();
  return PreparedExport(
    previewText,
    cells.length,
    fileName: 'dytava-report.pdf',
    fileBytes: pdfBytes,
  );
}
