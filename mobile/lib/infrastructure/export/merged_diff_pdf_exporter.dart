import 'dart:math' as math;
import 'dart:typed_data';

import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/workflow.dart';
import 'pdf_theme.dart';

String _mergedScopeLabel(ExportSelection selection, bool isVi) {
  return switch (selection) {
    ExportSelection.differencesOnly =>
      isVi ? 'Chỉ các ô khác nhau' : 'Differences only',
    ExportSelection.fullComparison =>
      isVi ? 'Toàn bộ kết quả' : 'Full report',
  };
}

String _mergedStatusLabel(String rawStatus, bool isVi) {
  return switch (rawStatus.toLowerCase()) {
    'exact' => isVi ? 'Giống hệt' : 'Exact',
    'equivalent' => isVi ? 'Tương đương' : 'Equivalent',
    'different' => isVi ? 'Khác nhau' : 'Different',
    'unresolved' => isVi ? 'Cần xem lại' : 'Needs review',
    'added' => isVi ? 'Thêm mới' : 'Added',
    'removed' => isVi ? 'Đã xóa' : 'Removed',
    _ => rawStatus,
  };
}

String _mergedModeLabel(MatchingMode mode, bool isVi) {
  return switch (mode) {
    MatchingMode.key => isVi ? 'Theo cột khóa' : 'By key column',
    MatchingMode.orderedSequence => isVi ? 'Theo thứ tự dòng' : 'Row by row',
    MatchingMode.positional => isVi ? 'Theo vị trí ô' : 'By cell position',
  };
}

String _mergedDirectionLabel(ComparisonDirection dir, bool isVi) {
  return switch (dir) {
    ComparisonDirection.aToB => isVi ? 'Tệp A -> Tệp B' : 'File A -> File B',
    ComparisonDirection.bToA => isVi ? 'Tệp B -> Tệp A' : 'File B -> File A',
  };
}

String _mergedCellText(SourceCell? cell, bool isVi) {
  if (cell == null) return '';
  if (cell.kind == CellKind.image) {
    final fmt = cell.mediaType?.split('/').last.toUpperCase();
    final base = isVi ? '[Hình ảnh]' : '[Image]';
    return fmt != null && fmt.isNotEmpty ? '$base ($fmt)' : base;
  }
  return cell.rawLexeme ?? '';
}

String buildMergedDiffPdfPreviewText(
  ComparisonResult result,
  ExportRequest request,
  List<CellDifference> cells,
) {
  final isVi = request.isVietnamese;
  final sheets = result.sheetResults.isNotEmpty ? result.sheetResults : [result];
  final lines = <String>[
    isVi
        ? 'DYTAVA - BÁO CÁO ĐỐI CHIẾU BẢNG GỘP A/B (PDF)'
        : 'DYTAVA - MERGED A/B TABLE DIFF REPORT (PDF)',
    '============================================================',
    '${isVi ? 'Mã báo cáo' : 'Report ID'}      : ${result.id}',
    '${isVi ? 'Phạm vi' : 'Scope'}          : ${_mergedScopeLabel(request.selection, isVi)}',
    '${isVi ? 'Cách đối chiếu' : 'Matching'}       : ${_mergedModeLabel(result.plan.config.mode, isVi)}',
    '${isVi ? 'Chiều' : 'Direction'}      : ${_mergedDirectionLabel(result.plan.config.direction, isVi)}',
    '${isVi ? 'Tổng số ô' : 'Total Cells'}    : ${result.cells.length} (${isVi ? 'Đã chọn' : 'Selected'}: ${cells.length})',
    '------------------------------------------------------------',
  ];

  for (final sheet in sheets) {
    final sheetTitle = sheet.sheetPair?.label ??
        sheet.plan.a.sheetName ??
        sheet.plan.b.sheetName ??
        (isVi ? 'Bảng A <-> B' : 'Table A <-> B');
    lines.add('${isVi ? 'BẢNG' : 'SHEET'}: $sheetTitle');
    final mappings = sheet.plan.config.mappings;
    final headerNames = mappings.isNotEmpty
        ? [for (final m in mappings) m.fieldA.isNotEmpty ? m.fieldA : m.fieldB]
        : [for (final f in sheet.plan.a.fields) f.label];
    if (headerNames.isNotEmpty) {
      lines.add('${isVi ? 'Các cột' : 'Columns'}: ${headerNames.join(" | ")}');
    }

    if (sheet.alignedRows.isNotEmpty) {
      for (var rIdx = 0; rIdx < sheet.alignedRows.length; rIdx++) {
        final row = sheet.alignedRows[rIdx];
        final rawStatus = row.unresolved
            ? 'unresolved'
            : row.a == null
            ? 'added'
            : row.b == null
            ? 'removed'
            : row.status.name;
        if (request.selection == ExportSelection.differencesOnly &&
            rawStatus == 'exact') {
          continue;
        }
        final rowStatusLabel = _mergedStatusLabel(rawStatus, isVi);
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
            final aVal = _mergedCellText(cd.a, isVi);
            final bVal = _mergedCellText(cd.b, isVi);
            if (cd.decision.status.name == 'different' ||
                cd.decision.status.name == 'unresolved') {
              formattedCells.add(
                '$col: "$aVal" -> "$bVal" [${_mergedStatusLabel(cd.decision.status.name, isVi)}]',
              );
            } else if (cd.decision.status.name == 'equivalent' &&
                aVal != bVal) {
              formattedCells.add('$col: "$aVal" ~= "$bVal"');
            } else {
              formattedCells.add('$col: "$bVal"');
            }
          } else {
            final aVal = _mergedCellText(row.a?.cells[col], isVi);
            final bVal = _mergedCellText(row.b?.cells[col], isVi);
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
          '${isVi ? 'Dòng' : 'Row'} ${rIdx + 1} [$rowStatusLabel] (${row.a?.id ?? "-"} <-> ${row.b?.id ?? "-"}): '
          '${formattedCells.join(" | ")}',
        );
      }
    } else {
      for (var i = 0; i < cells.length; i++) {
        final c = cells[i];
        lines.add(
          '${(i + 1).toString().padLeft(3, '0')}. [${_mergedStatusLabel(c.decision.status.name, isVi)}] '
          '${c.mapping.fieldA} (${c.rowA} <-> ${c.rowB}): '
          '"${_mergedCellText(c.a, isVi)}" -> "${_mergedCellText(c.b, isVi)}"',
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
  final isVi = request.isVietnamese;
  final doc = pw.Document(
    title: isVi
        ? 'Dytava Bảng Đối Chiếu Gộp A/B - ${result.id}'
        : 'Dytava Merged A/B Diff - ${result.id}',
    author: 'Dytava Mobile',
    subject: isVi
        ? 'Bảng đối chiếu gộp A/B (${_mergedScopeLabel(request.selection, isVi)})'
        : 'Merged Spreadsheet Diff A/B (${_mergedScopeLabel(request.selection, isVi)})',
    compress: false,
    theme: theme,
  );

  final sheets = result.sheetResults.isNotEmpty ? result.sheetResults : [result];
  final totalAlignedRows = sheets.fold<int>(
    0,
    (acc, s) => acc + math.max(s.alignedRows.length, s.cells.length),
  );
  final dynamicMaxPages = math.max(500, totalAlignedRows + 100);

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
              isVi
                  ? 'DYTAVA — BẢNG ĐỐI CHIẾU GỘP A/B'
                  : 'DYTAVA — MERGED A/B SPREADSHEET DIFF',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.green900,
              ),
            ),
            pw.Text(
              _mergedScopeLabel(request.selection, isVi),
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
              isVi
                  ? 'Chú thích: "A -> B" (Đã sửa), "+B" (Thêm mới), "-A" (Đã xóa), "A ~= B" (Tương đương)'
                  : 'Legend: "A -> B" (Modified), "+B" (Added), "-A" (Removed), "A ~= B" (Equivalent)',
              style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
            ),
            pw.Text(
              isVi
                  ? 'Trang ${context.pageNumber} / ${context.pagesCount}'
                  : 'Page ${context.pageNumber} of ${context.pagesCount}',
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
                      isVi
                          ? 'Nhóm cột ${(colStart ~/ maxColsPerBand) + 1} (Cột ${colStart + 1}-$colEnd / ${fieldCols.length})'
                          : 'Column group ${(colStart ~/ maxColsPerBand) + 1} (Cols ${colStart + 1}-$colEnd of ${fieldCols.length})',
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
                isVi ? 'Dòng A/B' : 'Row A/B',
                isVi ? 'Trạng thái' : 'Status',
                for (final (fa, fb) in bandCols)
                  fa == fb || fb.isEmpty ? fa : '$fa -> $fb',
              ];
              final rowsData = <List<String>>[];
              for (var rIdx = 0; rIdx < sheet.alignedRows.length; rIdx++) {
                final row = sheet.alignedRows[rIdx];
                final rawRowStatus = row.unresolved
                    ? 'unresolved'
                    : row.a == null
                    ? 'added'
                    : row.b == null
                    ? 'removed'
                    : row.status.name;
                if (request.selection == ExportSelection.differencesOnly &&
                    rawRowStatus == 'exact') {
                  continue;
                }
                final rowStatus = _mergedStatusLabel(rawRowStatus, isVi);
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
                    final aVal = _mergedCellText(cd.a, isVi);
                    final bVal = _mergedCellText(cd.b, isVi);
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
                    rowCells.add('+${_mergedCellText(row.b?.cells[fb], isVi)}');
                  } else if (row.b == null) {
                    rowCells.add('-${_mergedCellText(row.a?.cells[fa], isVi)}');
                  } else {
                    rowCells.add(_mergedCellText(row.a?.cells[fa], isVi));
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
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                columnWidths: const {
                  0: pw.FlexColumnWidth(1.0),
                  1: pw.FlexColumnWidth(1.5),
                  2: pw.FlexColumnWidth(1.0),
                  3: pw.FlexColumnWidth(3.2),
                },
                children: [
                  pw.TableRow(
                    repeat: true,
                    decoration: const pw.BoxDecoration(color: PdfColors.green800),
                    children: [
                      for (final h in (isVi
                          ? const [
                              'Dòng A -> B',
                              'Cột A -> B',
                              'Trạng thái',
                              'Giá trị (A -> B)',
                            ]
                          : const [
                              'Row A -> B',
                              'Column A -> B',
                              'Status',
                              'Merged Diff (A -> B)',
                            ]))
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 4,
                          ),
                          child: pw.Text(
                            h,
                            style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                  for (final c in sheetCells)
                    pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 4,
                          ),
                          child: pw.Text(
                            '${c.rowA} -> ${c.rowB}',
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 4,
                          ),
                          child: pw.Text(
                            '${c.mapping.fieldA} -> ${c.mapping.fieldB}',
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 4,
                          ),
                          child: pw.Text(
                            _mergedStatusLabel(c.decision.status.name, isVi),
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 4,
                          ),
                          child: _buildMergedDiffCellWidget(doc, c, isVi),
                        ),
                      ],
                    ),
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

pw.Widget _buildMergedDiffCellWidget(
  pw.Document doc,
  CellDifference cell,
  bool isVi,
) {
  pw.ImageProvider? tryDecode(SourceCell side) {
    final raw = side.imageBytes;
    if (side.kind != CellKind.image || raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final bytes = raw is Uint8List ? raw : Uint8List.fromList(raw);
      PdfImage.file(PdfDocument(), bytes: bytes);
      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }

  final imgA = tryDecode(cell.a);
  final imgB = tryDecode(cell.b);
  if (imgA == null && imgB == null) {
    return pw.Text(
      '${_mergedCellText(cell.a, isVi)} -> ${_mergedCellText(cell.b, isVi)}',
      style: const pw.TextStyle(fontSize: 8),
    );
  }
  pw.Widget sideWidget(SourceCell side, pw.ImageProvider? decoded) {
    if (decoded != null) {
      return pw.Image(decoded, height: 28, fit: pw.BoxFit.contain);
    }
    return pw.Text(
      _mergedCellText(side, isVi),
      style: const pw.TextStyle(fontSize: 8),
    );
  }

  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      sideWidget(cell.a, imgA),
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6),
        child: pw.Text('->', style: const pw.TextStyle(fontSize: 8)),
      ),
      sideWidget(cell.b, imgB),
    ],
  );
}
