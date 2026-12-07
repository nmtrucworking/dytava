import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/workflow.dart';
import 'pdf_theme.dart';

String buildMergedDiffPdfPreviewText(
  ComparisonResult result,
  ExportRequest request,
  List<CellDifference> cells,
) {
  final sheets = result.sheetResults.isNotEmpty ? result.sheetResults : [result];
  final lines = <String>[
    'DYTAVA - MERGED A/B TABLE DIFF REPORT (PDF)',
    '============================================================',
    'Report ID      : ${result.id}',
    'Scope          : ${request.selection.name}',
    'Alignment Mode : ${result.plan.config.mode.name}',
    'Direction      : ${result.plan.config.direction.name}',
    'Total Cells    : ${result.cells.length} (Selected: ${cells.length})',
    '------------------------------------------------------------',
  ];

  for (final sheet in sheets) {
    final sheetTitle = sheet.sheetPair?.label ??
        sheet.plan.a.sheetName ??
        sheet.plan.b.sheetName ??
        'Table A <-> B';
    lines.add('SHEET: $sheetTitle');
    final mappings = sheet.plan.config.mappings;
    final headerNames = mappings.isNotEmpty
        ? [for (final m in mappings) m.fieldA.isNotEmpty ? m.fieldA : m.fieldB]
        : [for (final f in sheet.plan.a.fields) f.label];
    if (headerNames.isNotEmpty) {
      lines.add('Columns: ${headerNames.join(" | ")}');
    }

    if (sheet.alignedRows.isNotEmpty) {
      for (var rIdx = 0; rIdx < sheet.alignedRows.length; rIdx++) {
        final row = sheet.alignedRows[rIdx];
        final rowStatus = row.unresolved
            ? 'UNRESOLVED'
            : row.a == null
            ? 'ADDED'
            : row.b == null
            ? 'REMOVED'
            : row.status.name.toUpperCase();
        if (request.selection == ExportSelection.differencesOnly &&
            rowStatus == 'EXACT') {
          continue;
        }
        final cellDiffsByField = {
          for (final cd in row.cells)
            (cd.mapping.fieldA.isNotEmpty
                    ? cd.mapping.fieldA
                    : cd.mapping.fieldB):
                cd,
        };
        final formattedCells = <String>[];
        for (final col in headerNames) {
          final cd = cellDiffsByField[col];
          if (cd != null) {
            final aVal = cd.a.rawLexeme ?? '';
            final bVal = cd.b.rawLexeme ?? '';
            if (cd.decision.status.name == 'different' ||
                cd.decision.status.name == 'unresolved') {
              formattedCells.add(
                '$col: "$aVal" -> "$bVal" [${cd.decision.status.name.toUpperCase()}]',
              );
            } else if (cd.decision.status.name == 'equivalent' &&
                aVal != bVal) {
              formattedCells.add('$col: "$aVal" ~= "$bVal"');
            } else {
              formattedCells.add('$col: "$bVal"');
            }
          } else {
            final aVal = row.a?.cells[col]?.rawLexeme ?? '';
            final bVal = row.b?.cells[col]?.rawLexeme ?? '';
            if (row.a == null) {
              formattedCells.add('$col: +"$bVal"');
            } else if (row.b == null) {
              formattedCells.add('$col: -"$aVal"');
            } else {
              formattedCells.add('$col: "$aVal"');
            }
          }
        }
        lines.add(
          'Row ${rIdx + 1} [$rowStatus] (${row.a?.id ?? "-"} <-> ${row.b?.id ?? "-"}): '
          '${formattedCells.join(" | ")}',
        );
      }
    } else {
      for (var i = 0; i < cells.length; i++) {
        final c = cells[i];
        lines.add(
          '${(i + 1).toString().padLeft(3, '0')}. [${c.decision.status.name.toUpperCase()}] '
          '${c.mapping.fieldA} (${c.rowA} <-> ${c.rowB}): '
          '"${c.a.rawLexeme ?? ""}" -> "${c.b.rawLexeme ?? ""}"',
        );
      }
    }
    lines.add('------------------------------------------------------------');
  }

  return lines.join('\n');
}

/// Renders a side-by-side Merged Diff PDF A/B (`ExportKind.mergedDiffPdf`)
/// showing aligned rows and merged A→B cell values across all compared sheets
/// with full Unicode support and automatic column band splitting for wide workbooks.
Future<PreparedExport> renderMergedDiffPdfReport(
  ComparisonResult result,
  ExportRequest request,
  List<CellDifference> cells, {
  Uint8List? fontRegularBytes,
  Uint8List? fontBoldBytes,
}) async {
  final previewText = buildMergedDiffPdfPreviewText(result, request, cells);
  final theme = buildVerifiedPdfUnicodeTheme(
    fontRegularBytes,
    fontBoldBytes,
    reportTextToVerify: previewText,
  );
  final doc = pw.Document(
    title: 'Dytava Merged A/B Diff - ${result.id}',
    author: 'Dytava Mobile',
    subject: 'Merged Spreadsheet Diff A/B (${request.selection.name})',
    compress: false,
    theme: theme,
  );

  final sheets = result.sheetResults.isNotEmpty ? result.sheetResults : [result];
  final totalAlignedRows = sheets.fold<int>(
    0,
    (acc, s) => acc + math.max(s.alignedRows.length, s.cells.length),
  );
  final dynamicMaxPages = math.max(200, (totalAlignedRows ~/ 8) + 80);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(24),
      maxPages: dynamicMaxPages,
      header: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 6),
        margin: const pw.EdgeInsets.only(bottom: 10),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.8),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'DYTAVA — MERGED A/B SPREADSHEET DIFF',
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
        margin: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: PdfColors.grey300, width: 0.6),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Merged Diff A/B · Legend: "A -> B" (Modified), "+B" (Added), "-A" (Removed), "A ~= B" (Equivalent)',
              style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
      build: (context) {
        final widgets = <pw.Widget>[];
        for (final sheet in sheets) {
          final sheetTitle = (sheet.sheetPair?.label ??
                  sheet.plan.a.sheetName ??
                  sheet.plan.b.sheetName ??
                  'Worksheet A <-> B')
              .replaceAll('↔', '<->');
          widgets.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 6, bottom: 6),
              child: pw.Text(
                sheetTitle,
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green900,
                ),
              ),
            ),
          );

          final mappings = sheet.plan.config.mappings;
          final fieldCols = mappings.isNotEmpty
              ? [for (final m in mappings) (m.fieldA, m.fieldB)]
              : [
                  for (final f in sheet.plan.a.fields) (f.id, f.id),
                ];

          if (sheet.alignedRows.isNotEmpty && fieldCols.isNotEmpty) {
            // Split wide workbooks into horizontal column bands of at most 8 data columns
            // so wide tables never overflow A4 landscape width.
            const maxColsPerBand = 8;
            for (
              var colStart = 0;
              colStart < fieldCols.length;
              colStart += maxColsPerBand
            ) {
              final colEnd = (colStart + maxColsPerBand < fieldCols.length)
                  ? colStart + maxColsPerBand
                  : fieldCols.length;
              final bandCols = fieldCols.sublist(colStart, colEnd);
              if (fieldCols.length > maxColsPerBand) {
                widgets.add(
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 3),
                    child: pw.Text(
                      'Column Band ${(colStart ~/ maxColsPerBand) + 1} (Cols ${colStart + 1}-$colEnd of ${fieldCols.length})',
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ),
                );
              }

              final headers = [
                'Row A/B',
                'Status',
                for (final (fa, fb) in bandCols)
                  fa == fb || fb.isEmpty ? fa : '$fa -> $fb',
              ];
              final rowsData = <List<String>>[];
              for (var rIdx = 0; rIdx < sheet.alignedRows.length; rIdx++) {
                final row = sheet.alignedRows[rIdx];
                final rowStatus = row.unresolved
                    ? 'UNRESOLVED'
                    : row.a == null
                    ? 'ADDED'
                    : row.b == null
                    ? 'REMOVED'
                    : row.status.name.toUpperCase();
                if (request.selection == ExportSelection.differencesOnly &&
                    rowStatus == 'EXACT') {
                  continue;
                }
                final cellMap = {
                  for (final cd in row.cells)
                    '${cd.mapping.fieldA}|${cd.mapping.fieldB}': cd,
                };
                final lineA = row.a != null ? '${row.a!.ordinal + 1}' : '-';
                final lineB = row.b != null ? '${row.b!.ordinal + 1}' : '-';
                final rowCells = <String>[
                  '$lineA -> $lineB',
                  rowStatus,
                ];
                for (final (fa, fb) in bandCols) {
                  final cd = cellMap['$fa|$fb'];
                  if (cd != null) {
                    final aVal = cd.a.rawLexeme ?? '';
                    final bVal = cd.b.rawLexeme ?? '';
                    if (cd.decision.status.name == 'different' ||
                        cd.decision.status.name == 'unresolved') {
                      rowCells.add('$aVal -> $bVal');
                    } else if (cd.decision.status.name == 'equivalent' &&
                        aVal != bVal) {
                      rowCells.add('$aVal ~= $bVal');
                    } else {
                      rowCells.add(bVal);
                    }
                  } else if (row.a == null) {
                    rowCells.add('+${row.b?.cells[fb]?.rawLexeme ?? ""}');
                  } else if (row.b == null) {
                    rowCells.add('-${row.a?.cells[fa]?.rawLexeme ?? ""}');
                  } else {
                    rowCells.add(row.a?.cells[fa]?.rawLexeme ?? '');
                  }
                }
                rowsData.add(rowCells);
              }

              const chunkRows = 40;
              for (var i = 0; i < rowsData.length; i += chunkRows) {
                final end = (i + chunkRows < rowsData.length)
                    ? i + chunkRows
                    : rowsData.length;
                // Keep Table as a direct child of MultiPage (not wrapped in Padding)
                // so SpanningWidget paginates linearly without O(N^2) layout retries.
                widgets.add(
                  pw.TableHelper.fromTextArray(
                    headers: headers,
                    headerStyle: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                    headerDecoration: const pw.BoxDecoration(
                      color: PdfColors.green800,
                    ),
                    cellStyle: const pw.TextStyle(fontSize: 7.8),
                    cellPadding: const pw.EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 3.5,
                    ),
                    data: rowsData.sublist(i, end),
                  ),
                );
                widgets.add(pw.SizedBox(height: 8));
              }
            }
          } else {
            final sheetCells = sheet.cells
                .where(
                  (c) =>
                      request.selection == ExportSelection.fullComparison ||
                      ['different', 'unresolved']
                          .contains(c.decision.status.name),
                )
                .toList();
            widgets.add(
              pw.TableHelper.fromTextArray(
                headers: const [
                  'Row A -> B',
                  'Field A -> B',
                  'Status',
                  'Merged Diff (A -> B)',
                ],
                headerStyle: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.green800,
                ),
                cellStyle: const pw.TextStyle(fontSize: 8),
                data: [
                  for (final c in sheetCells)
                    [
                      '${c.rowA} -> ${c.rowB}',
                      '${c.mapping.fieldA} -> ${c.mapping.fieldB}',
                      c.decision.status.name.toUpperCase(),
                      '${c.a.rawLexeme ?? ""} -> ${c.b.rawLexeme ?? ""}',
                    ],
                ],
              ),
            );
          }
        }
        return widgets;
      },
    ),
  );

  final pdfBytes = await doc.save();
  return PreparedExport(
    previewText,
    cells.length,
    fileName: 'dytava-merged-diff.pdf',
    fileBytes: pdfBytes,
  );
}
