import 'dart:math' as math;
import 'dart:typed_data';

import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/workflow.dart';
import 'pdf_theme.dart';

String _scopeLabel(ExportSelection selection, bool isVi) {
  return switch (selection) {
    ExportSelection.differencesOnly =>
      isVi ? 'Chỉ các ô khác nhau' : 'Differences only',
    ExportSelection.fullComparison =>
      isVi ? 'Toàn bộ kết quả' : 'Full report',
  };
}

String _statusLabel(String statusName, bool isVi) {
  return switch (statusName) {
    'exact' => isVi ? 'Giống hệt' : 'Exact',
    'equivalent' => isVi ? 'Tương đương' : 'Equivalent',
    'different' => isVi ? 'Khác nhau' : 'Different',
    'unresolved' => isVi ? 'Cần xem lại' : 'Needs review',
    _ => statusName,
  };
}

String _modeLabel(MatchingMode mode, bool isVi) {
  return switch (mode) {
    MatchingMode.key => isVi ? 'Theo cột khóa' : 'By key column',
    MatchingMode.orderedSequence => isVi ? 'Theo thứ tự dòng' : 'Row by row',
    MatchingMode.positional => isVi ? 'Theo vị trí ô' : 'By cell position',
  };
}

String _directionLabel(ComparisonDirection dir, bool isVi) {
  return switch (dir) {
    ComparisonDirection.aToB => isVi ? 'Tệp A -> Tệp B' : 'File A -> File B',
    ComparisonDirection.bToA => isVi ? 'Tệp B -> Tệp A' : 'File B -> File A',
  };
}

String _friendlyRuleReason(CellDifference cell, bool isVi) {
  if (cell.a.kind == CellKind.image || cell.b.kind == CellKind.image) {
    return isVi ? 'Hình ảnh' : 'Image';
  }
  final rule = cell.decision.ruleId;
  if (rule.startsWith('text/trim') || rule.startsWith('text/whitespace')) {
    return isVi ? 'Khoảng trắng' : 'Spacing';
  }
  if (rule.startsWith('text/case')) {
    return isVi ? 'Chữ hoa/thường' : 'Letter case';
  }
  if (rule.startsWith('text/')) {
    return isVi ? 'Văn bản' : 'Text';
  }
  if (rule.startsWith('ratio')) {
    return isVi ? 'Tỷ lệ %' : 'Percentage';
  }
  if (rule.startsWith('numeric') ||
      rule.startsWith('number') ||
      rule.startsWith('decimal')) {
    return isVi ? 'Số liệu' : 'Number';
  }
  if (rule.startsWith('date')) {
    return isVi ? 'Ngày tháng' : 'Date';
  }
  if (rule.startsWith('boolean')) {
    return isVi ? 'Đúng / Sai' : 'Yes / No';
  }
  if (rule.startsWith('identifier')) {
    return isVi ? 'Mã định danh' : 'ID code';
  }
  if (rule.startsWith('formula')) {
    return isVi ? 'Công thức' : 'Formula';
  }
  if (rule.startsWith('image')) {
    return isVi ? 'Hình ảnh' : 'Image';
  }
  if (rule.startsWith('metadata/ordinal')) {
    return isVi ? 'Số thứ tự' : 'Row order';
  }
  if (rule.startsWith('schema/missing')) {
    return isVi ? 'Thiếu cột' : 'Missing column';
  }
  return isVi ? 'Giá trị' : 'Value';
}

String _friendlyStructuralKind(String kind, bool isVi) {
  return switch (kind) {
    'row_added' => isVi ? 'Thêm dòng' : 'Row added',
    'row_removed' => isVi ? 'Xóa dòng' : 'Row removed',
    'column_added' => isVi ? 'Thêm cột' : 'Column added',
    'column_removed' => isVi ? 'Xóa cột' : 'Column removed',
    _ => kind.replaceAll('_', ' '),
  };
}

String _displayCellTextForReport(SourceCell cell, bool isVi) {
  if (cell.kind == CellKind.image) {
    final fmt = cell.mediaType?.split('/').last.toUpperCase();
    final base = isVi ? '[Hình ảnh]' : '[Image]';
    return fmt != null && fmt.isNotEmpty ? '$base ($fmt)' : base;
  }
  return cell.rawLexeme ?? '';
}

String buildDytavaPdfPreviewText(
  ComparisonResult result,
  ExportRequest request,
  List<CellDifference> cells,
) {
  final isVi = request.isVietnamese;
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
    isVi
        ? 'DYTAVA - BÁO CÁO ĐỐI CHIẾU EXCEL (PDF)'
        : 'DYTAVA - EXCEL COMPARE REPORT (PDF)',
    '============================================================',
    '${isVi ? 'Mã báo cáo' : 'Report ID'}      : ${result.id}',
    '${isVi ? 'Phạm vi' : 'Scope'}          : ${_scopeLabel(request.selection, isVi)}',
    '${isVi ? 'Cách đối chiếu' : 'Matching'}       : ${_modeLabel(result.plan.config.mode, isVi)}',
    '${isVi ? 'Chiều' : 'Direction'}      : ${_directionLabel(result.plan.config.direction, isVi)}',
    '${isVi ? 'Tổng số ô' : 'Total Cells'}    : ${result.cells.length} (${isVi ? 'Đã chọn' : 'Selected'}: ${cells.length})',
    '${isVi ? 'Tóm tắt' : 'Summary'}        : '
        '${_statusLabel('exact', isVi)}=$exactCount | '
        '${_statusLabel('equivalent', isVi)}=$eqCount | '
        '${_statusLabel('different', isVi)}=$diffCount | '
        '${_statusLabel('unresolved', isVi)}=$unresCount',
    '------------------------------------------------------------',
    isVi
        ? 'CHI TIẾT CÁC Ô (ĐẦY ĐỦ - KHÔNG CẮT BỚT):'
        : 'CELL DETAILS (COMPLETE - NO TRUNCATION):',
  ];

  if (cells.isEmpty) {
    lines.add(
      isVi
          ? '  (Không có ô nào khác nhau trong phạm vi đã chọn)'
          : '  (No cell differences in selected scope)',
    );
  } else {
    for (var i = 0; i < cells.length; i++) {
      final c = cells[i];
      final sheetLabel = result.sheetPair != null
          ? '${result.sheetPair!.nameA}->${result.sheetPair!.nameB} '
          : '';
      final rawA = _displayCellTextForReport(c.a, isVi)
          .replaceAll(RegExp(r'[\r\n]+'), ' ');
      final rawB = _displayCellTextForReport(c.b, isVi)
          .replaceAll(RegExp(r'[\r\n]+'), ' ');
      final rowWord = isVi ? 'Dòng' : 'Row';
      lines.add(
        '${(i + 1).toString().padLeft(3, '0')}. [${_statusLabel(c.decision.status.name, isVi)}] '
        '$sheetLabel${c.mapping.fieldA} ($rowWord ${c.rowA} -> ${c.rowB}): '
        '"$rawA"  -->  "$rawB"',
      );
    }
  }

  if (result.structural.isNotEmpty) {
    lines.add('------------------------------------------------------------');
    lines.add(
      isVi
          ? 'THAY ĐỔI DÒNG / CỘT (${result.structural.length}):'
          : 'ROW & COLUMN CHANGES (${result.structural.length}):',
    );
    for (final s in result.structural) {
      lines.add(
        '  - ${_friendlyStructuralKind(s.kind, isVi)} (${s.side.name.toUpperCase()}): ${s.recordId}',
      );
    }
  }

  if (result.unresolvedRecords.isNotEmpty) {
    lines.add('------------------------------------------------------------');
    lines.add(
      isVi
          ? 'BẢN GHI CẦN XEM LẠI (${result.unresolvedRecords.length}):'
          : 'ROWS NEEDING REVIEW (${result.unresolvedRecords.length}):',
    );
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

  final isVi = request.isVietnamese;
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
    500,
    cells.length + result.structural.length + result.unresolvedRecords.length + 100,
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
              isVi
                  ? 'DYTAVA — BÁO CÁO ĐỐI CHIẾU EXCEL'
                  : 'DYTAVA — EXCEL COMPARE REPORT',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.green900,
              ),
            ),
            pw.Text(
              _scopeLabel(request.selection, isVi),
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
              isVi
                  ? 'Dytava · Báo cáo đối chiếu Excel'
                  : 'Dytava · Excel Comparison Report',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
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
                isVi ? 'Tóm tắt đối chiếu' : 'Comparison Summary',
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green900,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                isVi
                    ? 'Cách đối chiếu: ${_modeLabel(result.plan.config.mode, isVi)}   |   '
                        'Chiều: ${_directionLabel(result.plan.config.direction, isVi)}   |   '
                        'Dòng khớp: ${result.matchedRecords}'
                    : 'Matching: ${_modeLabel(result.plan.config.mode, isVi)}   |   '
                        'Direction: ${_directionLabel(result.plan.config.direction, isVi)}   |   '
                        'Matched rows: ${result.matchedRecords}',
                style: const pw.TextStyle(fontSize: 9.5),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                isVi
                    ? 'Tổng số ô đã kiểm tra: ${result.cells.length} (Trong báo cáo: ${cells.length})'
                    : 'Total cells checked: ${result.cells.length} (In report: ${cells.length})',
                style: const pw.TextStyle(fontSize: 9.5),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                '${_statusLabel('exact', isVi)}: $exactCount   |   '
                '${_statusLabel('equivalent', isVi)}: $eqCount   |   '
                '${_statusLabel('different', isVi)}: $diffCount   |   '
                '${_statusLabel('unresolved', isVi)}: $unresCount',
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
          isVi
              ? 'Chi tiết các ô (${cells.length} mục)'
              : 'Cell Details (${cells.length} items)',
          style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        if (cells.isEmpty)
          pw.Text(
            isVi
                ? 'Không có ô nào khác nhau trong phạm vi đã chọn.'
                : 'No differences found in the selected scope.',
            style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
          )
        else
          for (var cIdx = 0; cIdx < cellChunks.length; cIdx++) ...[
            // Table must be a direct child of MultiPage (not wrapped in Padding)
            // so SpanningWidget splits rows across pages in O(N) instead of looping.
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(26),
                1: const pw.FixedColumnWidth(58),
                2: const pw.FlexColumnWidth(1.4),
                3: const pw.FlexColumnWidth(2.0),
                4: const pw.FlexColumnWidth(2.0),
                5: const pw.FlexColumnWidth(1.0),
              },
              children: [
                _buildPdfTableHeaderRow(
                  isVi
                      ? const [
                          '#',
                          'Trạng thái',
                          'Cột / Vị trí',
                          'Tệp A (Gốc)',
                          'Tệp B (Mới)',
                          'Loại',
                        ]
                      : const [
                          '#',
                          'Status',
                          'Column / Location',
                          'File A (Original)',
                          'File B (Updated)',
                          'Type',
                        ],
                ),
                for (var i = 0; i < cellChunks[cIdx].length; i++)
                  ..._buildCellTableRowsForPdf(
                    doc: doc,
                    globalIdx: cIdx * chunkSize + i + 1,
                    cell: cellChunks[cIdx][i],
                    isVi: isVi,
                  ),
              ],
            ),
            pw.SizedBox(height: 8),
          ],
        if (result.structural.isNotEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Text(
            isVi
                ? 'Thay đổi dòng / cột (${result.structural.length})'
                : 'Row & Column Changes (${result.structural.length})',
            style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: isVi
                ? const ['Loại thay đổi', 'Tệp', 'Vị trí / Tên']
                : const ['Change', 'File', 'Row / Column'],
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
                [
                  _friendlyStructuralKind(s.kind, isVi),
                  s.side.name.toUpperCase(),
                  s.recordId,
                ],
            ],
          ),
        ],
        if (result.unresolvedRecords.isNotEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Text(
            isVi
                ? 'Bản ghi cần xem lại (${result.unresolvedRecords.length})'
                : 'Rows Needing Review (${result.unresolvedRecords.length})',
            style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: isVi
                ? const ['Lý do', 'Dòng tệp A', 'Dòng tệp B']
                : const ['Reason', 'File A rows', 'File B rows'],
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

List<String> _splitPdfCellText(String text, {int maxChars = 600, int maxLines = 14}) {
  if (text.isEmpty) return const [''];
  final lines = text.split('\n');
  final chunks = <String>[];
  final current = StringBuffer();
  var currentLines = 0;

  void flush() {
    if (current.isNotEmpty) {
      chunks.add(current.toString());
      current.clear();
      currentLines = 0;
    }
  }

  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    while (line.length > maxChars) {
      if (current.isNotEmpty) flush();
      chunks.add(line.substring(0, maxChars));
      line = line.substring(maxChars);
    }
    final addedLen = (current.isEmpty ? 0 : 1) + line.length;
    if (current.isNotEmpty &&
        (current.length + addedLen > maxChars || currentLines + 1 > maxLines)) {
      flush();
    }
    if (current.isNotEmpty) current.write('\n');
    current.write(line);
    currentLines++;
  }
  flush();
  return chunks.isEmpty ? const [''] : chunks;
}

pw.TableRow _buildPdfTableHeaderRow(List<String> headers) {
  return pw.TableRow(
    repeat: true,
    decoration: const pw.BoxDecoration(color: PdfColors.green800),
    children: [
      for (final h in headers)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
          child: pw.Text(
            h,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
        ),
    ],
  );
}

pw.ImageProvider? _tryDecodePdfImage(pw.Document doc, SourceCell sourceCell) {
  final rawBytes = sourceCell.imageBytes;
  if (sourceCell.kind != CellKind.image ||
      rawBytes == null ||
      rawBytes.isEmpty) {
    return null;
  }
  try {
    final bytes =
        rawBytes is Uint8List ? rawBytes : Uint8List.fromList(rawBytes);
    PdfImage.file(PdfDocument(), bytes: bytes);
    return pw.MemoryImage(bytes);
  } catch (_) {
    return null;
  }
}

pw.Widget _buildPdfCellValueWidget(
  SourceCell sourceCell,
  pw.ImageProvider? decodedImage,
  String sliceText,
  bool isFirstSlice,
) {
  if (isFirstSlice && decodedImage != null) {
    final fmt = sourceCell.mediaType?.split('/').last.toUpperCase() ?? 'IMG';
    final kb = ((sourceCell.imageBytes?.length ?? 0) / 1024).toStringAsFixed(1);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Image(decodedImage, height: 36, fit: pw.BoxFit.contain),
        pw.SizedBox(height: 2),
        pw.Text(
          '$fmt · $kb KB',
          style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
        ),
      ],
    );
  }
  return pw.Text(
    sliceText,
    style: const pw.TextStyle(fontSize: 8.2),
  );
}

List<pw.TableRow> _buildCellTableRowsForPdf({
  required pw.Document doc,
  required int globalIdx,
  required CellDifference cell,
  required bool isVi,
}) {
  final loc = cell.locationA ?? cell.locationB ?? '${cell.rowA}->${cell.rowB}';
  final fieldLabel = cell.mapping.fieldA.isNotEmpty
      ? cell.mapping.fieldA
      : cell.mapping.fieldB;
  final imgA = _tryDecodePdfImage(doc, cell.a);
  final imgB = _tryDecodePdfImage(doc, cell.b);

  final aSlices = imgA != null
      ? const ['']
      : _splitPdfCellText(_displayCellTextForReport(cell.a, isVi));
  final bSlices = imgB != null
      ? const ['']
      : _splitPdfCellText(_displayCellTextForReport(cell.b, isVi));
  final count = math.max(aSlices.length, bSlices.length);
  final statusText = _statusLabel(cell.decision.status.name, isVi);
  final contText = isVi ? 'Tiếp' : 'Cont.';
  final reasonText = _friendlyRuleReason(cell, isVi);

  pw.Widget textCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        child: pw.Text(text, style: const pw.TextStyle(fontSize: 8.2)),
      );

  return [
    for (var k = 0; k < count; k++)
      pw.TableRow(
        children: [
          textCell(k == 0 ? '$globalIdx' : ''),
          textCell(k == 0 ? statusText : contText),
          textCell(k == 0 ? '$fieldLabel\n($loc)' : '($loc)'),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            child: _buildPdfCellValueWidget(
              cell.a,
              imgA,
              k < aSlices.length ? aSlices[k] : '',
              k == 0,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            child: _buildPdfCellValueWidget(
              cell.b,
              imgB,
              k < bSlices.length ? bSlices[k] : '',
              k == 0,
            ),
          ),
          textCell(k == 0 ? reasonText : ''),
        ],
      ),
  ];
}
