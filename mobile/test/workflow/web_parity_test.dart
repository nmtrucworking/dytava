import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart' hide ComparisonResult;
import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/domain/word_difference.dart';
import 'package:dytava/infrastructure/mobile_comparison_port.dart';
import 'package:dytava/infrastructure/mobile_export_port.dart';
import 'package:dytava/infrastructure/file_upload_service.dart';
import 'package:dytava/app/workflow_composition.dart';

InputSnapshot table(
  String side,
  List<String> headers,
  List<List<String>> rows,
) => InputSnapshot(
  id: side,
  binding: ImportBinding(side, 1, 1, 1),
  fields: headers.map((h) => TableField(h, h)),
  fullValidation: true,
  ocrReviewed: false,
  records: [
    for (var i = 0; i < rows.length; i++)
      TableRecord(
        '$side-$i',
        i,
        {
          for (var c = 0; c < headers.length; c++)
            headers[c]: SourceCell(CellKind.text, rawLexeme: rows[i][c]),
        },
        {for (final h in headers) h: '$side!R${i + 2}/$h'},
      ),
  ],
);
FrozenPlan plan(
  InputSnapshot a,
  InputSnapshot b, {
  MatchingMode mode = MatchingMode.orderedSequence,
}) => FrozenPlan(
  'test',
  1,
  a,
  b,
  ComparisonConfiguration(
    mappings: [
      for (final h in a.fields.where((h) => b.fields.any((f) => f.id == h.id)))
        FieldMapping(h.id, h.id),
    ],
    rules: {
      for (final h in a.fields)
        h.id: const FieldRule(type: SemanticType.freeText, webAuto: true),
    },
    mode: mode,
    keys: mode == MatchingMode.key ? ['ID'] : [],
  ),
);
ComparisonResult compare(FrozenPlan p) => compareMobileTables(p, (_, _, _) {});

void main() {
  test('140 generated web cases preserve verdicts and rule IDs', () {
    final fixtures = jsonDecode(
      File('test/fixtures/web-cell-parity.json').readAsStringSync(),
    ) as List;
    for (final f in fixtures) {
      final p = f['policy'] as Map;
      final r =
          WebCellEngine(
            WebComparisonPolicy(
              trimText: p['trim_text'] ?? true,
              caseSensitiveText: p['case_sensitive_text'] ?? false,
              preserveLeadingZeros: p['preserve_leading_zeros'] ?? true,
              caseSensitiveIdentifier: p['case_sensitive_identifier'] ?? true,
              distinctNullZero: p['distinct_null_zero'] ?? true,
            ),
          ).compare(
            SourceCell(CellKind.text, rawLexeme: f['a']),
            SourceCell(CellKind.text, rawLexeme: f['b']),
            tolerance: (p['tolerance_abs'] as num? ?? 0).toDouble(),
          );
      expect(r.status.name.toUpperCase(), f['status'], reason: '$f');
      expect(r.ruleId, f['rule'], reason: '$f');
      expect(r.left?.label, f['normA'], reason: '$f');
      expect(r.right?.label, f['normB'], reason: '$f');
    }
    final percent = const WebCellEngine().compare(
      const SourceCell(CellKind.text, rawLexeme: '100%'),
      const SourceCell(CellKind.text, rawLexeme: '1'),
    );
    expect(percent.left?.label, '1');
    expect(percent.right?.label, '1');
  });
  test(
    'sequence keeps insertion in place, renumbering metadata and lineage',
    () {
      final p = plan(
        table(
          'A',
          ['No.', 'Date', 'Title'],
          [
            ['1', '2026-01-01', 'Brief'],
            ['2', '2026-02-01', 'Report'],
          ],
        ),
        table(
          'B',
          ['No.', 'Date', 'Title'],
          [
            ['1', '2026-01-01', 'Brief'],
            ['2', '2026-01-15', 'Review'],
            ['3', '2026-02-01', 'Report'],
          ],
        ),
      );
      final r = compare(p);
      expect(r.matchedRecords, 2);
      expect(r.structural.where((s) => s.kind == 'ROW_ADDED').length, 1);
      expect(r.count(DecisionStatus.different), 0);
      expect(r.count(DecisionStatus.equivalent), 1);
      expect(r.alignedRows[1].a, isNull);
      expect(r.alignedRows.last.a!.ordinal, 1);
      expect(r.alignedRows.last.b!.ordinal, 2);
      expect(r.cells.last.locationB, 'B!R4/Title');
    },
  );
  test('KEY supports reordered rows and classifies blank/duplicate keys as UDG 3.1 UNRESOLVED while preserving key policy', () {
    final a = table(
      'A',
      ['ID', 'Value'],
      [
        ['01', 'x'],
        ['02', 'y'],
      ],
    );
    expect(
      compare(
        plan(
          a,
          table(
            'B',
            ['ID', 'Value'],
            [
              ['02', 'y'],
              ['01', 'x'],
            ],
          ),
          mode: MatchingMode.key,
        ),
      ).count(DecisionStatus.exact),
      4,
    );

    // Duplicate key '01' in B -> '01' group becomes UNRESOLVED (KEY_DUPLICATE), while valid unique key '02' still compares!
    final dupRes = compare(
      plan(
        a,
        table(
          'B',
          ['ID', 'Value'],
          [
            ['01', 'x'],
            ['01', 'y'],
            ['02', 'y'],
          ],
        ),
        mode: MatchingMode.key,
      ),
    );
    expect(dupRes.matchedRecords, 1); // only '02' matched
    expect(dupRes.count(DecisionStatus.exact), 2);
    expect(dupRes.unresolvedRecords.single.reason, 'KEY_DUPLICATE');
    expect(dupRes.unresolvedRecords.single.recordsA, ['A-0']);
    expect(dupRes.unresolvedRecords.single.recordsB, ['B-0', 'B-1']);

    // Blank key on side B prevents false absence proof for unmatched side A key ('02')
    final blankRes = compare(
      plan(
        a,
        table(
          'B',
          ['ID', 'Value'],
          [
            ['01', 'x'],
            ['   ', 'y'],
          ],
        ),
        mode: MatchingMode.key,
      ),
    );
    expect(blankRes.matchedRecords, 1); // '01' still matched
    expect(
      blankRes.unresolvedRecords.map((u) => u.reason),
      containsAll(['KEY_INVALID', 'ABSENCE_NOT_PROVEN_INVALID_KEYS']),
    );
    expect(blankRes.structural, isEmpty);

    // Policy preservation on keys: trailing whitespace ("SV001" vs "SV001 "), leading zeros ("000123" vs "123"), case ("A01" vs "a01")
    final strictKeyRes = compare(
      FrozenPlan(
        'strict-keys',
        1,
        table(
          'A',
          ['ID', 'Amount'],
          [
            ['SV001', '10'],
            ['000123', '20'],
            ['A01', '30'],
          ],
        ),
        table(
          'B',
          ['ID', 'Amount'],
          [
            ['SV001 ', '10'],
            ['123', '20'],
            ['a01', '30'],
          ],
        ),
        ComparisonConfiguration(
          mappings: const [
            FieldMapping('ID', 'ID'),
            FieldMapping('Amount', 'Amount'),
          ],
          rules: const {
            'ID': FieldRule(type: SemanticType.identifier, trim: false),
            'Amount': FieldRule(type: SemanticType.decimal, webAuto: true),
          },
          mode: MatchingMode.key,
          keys: const ['ID'],
          webPolicy: const WebComparisonPolicy(
            preserveLeadingZeros: true,
            caseSensitiveIdentifier: true,
          ),
        ),
      ),
    );
    expect(strictKeyRes.matchedRecords, 0);
    expect(strictKeyRes.structural.length, 6);

    // When policy explicitly opts into case-insensitive & trimmed keys without leading-zero preservation, they match
    final relaxedKeyRes = compare(
      FrozenPlan(
        'relaxed-keys',
        1,
        table(
          'A',
          ['ID', 'Amount'],
          [
            ['SV001', '10.3'],
            ['000123', '12345678901234567'],
            ['A01', '5.0'],
          ],
        ),
        table(
          'B',
          ['ID', 'Amount'],
          [
            ['SV001 ', '10.1'],
            ['123', '12345678901234568'],
            ['a01', '5.5'],
          ],
        ),
        ComparisonConfiguration(
          mappings: const [
            FieldMapping('ID', 'ID'),
            FieldMapping('Amount', 'Amount'),
          ],
          rules: const {
            'ID': FieldRule(type: SemanticType.identifier, trim: true),
            'Amount': FieldRule(
              type: SemanticType.decimal,
              webAuto: true,
              tolerance: '0.2',
            ),
          },
          mode: MatchingMode.key,
          keys: const ['ID'],
          webPolicy: const WebComparisonPolicy(
            preserveLeadingZeros: false,
            caseSensitiveIdentifier: false,
          ),
        ),
      ),
    );
    expect(relaxedKeyRes.matchedRecords, 3);
    // Exact Decimal arithmetic: |10.3 - 10.1| == 0.2 <= 0.2 -> EQUIVALENT (would fail in binary64 float where 10.3 - 10.1 = 0.20000000000000107!)
    final svAmount = relaxedKeyRes.cells.firstWhere(
      (c) => c.rowA == 'A-0' && c.mapping.fieldA == 'Amount',
    );
    expect(svAmount.decision.status, DecisionStatus.equivalent);
    expect(svAmount.decision.ruleId, 'decimal/vi-VN_tolerance');
    // >15 significant digits in webAuto -> UNRESOLVED (decimal/precision_limit) instead of silent float rounding
    final bigAmount = relaxedKeyRes.cells.firstWhere(
      (c) => c.rowA == 'A-1' && c.mapping.fieldA == 'Amount',
    );
    expect(bigAmount.decision.status, DecisionStatus.unresolved);
    expect(bigAmount.decision.ruleId, 'decimal/precision_limit');

    // Invalid or negative tolerance in webAuto fails closed as UNRESOLVED (policy/invalid_tolerance)
    final invalidTolDecision = const WebCellEngine().compare(
      const SourceCell(CellKind.text, rawLexeme: '10.0'),
      const SourceCell(CellKind.text, rawLexeme: '10.1'),
      toleranceText: 'invalid_tol',
    );
    expect(invalidTolDecision.status, DecisionStatus.unresolved);
    expect(invalidTolDecision.ruleId, 'policy/invalid_tolerance');

    final negativeTolDecision = const WebCellEngine().compare(
      const SourceCell(CellKind.text, rawLexeme: '10.0'),
      const SourceCell(CellKind.text, rawLexeme: '10.1'),
      toleranceText: '-0.1',
    );
    expect(negativeTolDecision.status, DecisionStatus.unresolved);
    expect(negativeTolDecision.ruleId, 'policy/invalid_tolerance');
  });
  test(
    'over-budget sequence does not manufacture positional matches or additions',
    () {
      final a = table('A', [
        'ID',
        'Value',
      ], List.generate(2000, (i) => ['ID_$i', 'old $i']));
      final b = table(
        'B',
        ['ID', 'Value'],
        [
          ['NEW', 'new'],
          ...List.generate(2000, (i) => ['ID_$i', 'new $i']),
        ],
      );
      final r = compare(plan(a, b));
      expect(r.matchedRecords, 0);
      expect(r.cells, isEmpty);
      expect(r.structural, isEmpty);
      expect(r.unresolvedRecords.expand((g) => g.recordsA).length, 2000);
      expect(r.unresolvedRecords.expand((g) => g.recordsB).length, 2001);
    },
  );
  test('missing columns are DIFFERENT even when blank', () {
    final r = compare(
      plan(
        table(
          'A',
          ['ID', 'Extra'],
          [
            ['1', ''],
          ],
        ),
        table(
          'B',
          ['ID'],
          [
            ['1'],
          ],
        ),
        mode: MatchingMode.positional,
      ),
    );
    expect(r.count(DecisionStatus.different), 1);
    expect(r.cells.last.decision.ruleId, 'schema/missing_column');
  });
  test('word highlight matches web, long strings do not claim false 100%', () {
    final d = WordDifference.between(
      'SUBMIT a none-page PDF',
      'SUBMIT a one-page PDF',
    );
    expect(d.a.where((t) => t.changed).map((t) => t.text), ['none']);
    expect(d.b.where((t) => t.changed).map((t) => t.text), ['one']);
    expect(d.similarity, 95);
    expect(WordDifference.between('a' * 1001, 'b' * 1001).similarity, isNull);
  });
  test('native worker preserves frozen binding and can be cancelled', () async {
    final p = plan(
      table(
        'A',
        ['ID'],
        [
          ['1'],
        ],
      ),
      table(
        'B',
        ['ID'],
        [
          ['1'],
        ],
      ),
    );
    final port = MobileComparisonPort();
    final r = await port.compare(p, Cancellation(), (_, _, _) {});
    expect(identical(r.plan, p), isTrue);
    expect(r.count(DecisionStatus.exact), 1);
    final cancel = Cancellation();
    final future = port.compare(p, cancel, (_, _, _) {});
    cancel.cancel();
    await expectLater(future, throwsA(isA<WorkCancelled>()));
  });
  test('real CSV -> automatic proposal -> native worker -> JSON/CSV', () async {
    final flow = createMobileWorkflow();
    addTearDown(flow.dispose);
    for (final side in SourceSide.values) {
      final info = MobileFileUploadService.processFileBytes(
        side: side,
        fileName: '${side.name}.csv',
        bytes: Uint8List.fromList(
          utf8.encode(
            side == SourceSide.a
                ? 'ID,Score\n001,8.5\n002,9'
                : 'ID,Score\n002,9\n001,"8,5"',
          ),
        ),
      );
      await flow.selectSource(
        side,
        info.format,
        info.privateRef,
        info.fileName,
      );
      await flow.importSource(side);
    }
    flow.applyProposal();
    expect(flow.startBlockers, isEmpty);
    await flow.runComparison();
    expect(flow.resultCurrent, isTrue);
    expect(flow.result!.count(DecisionStatus.equivalent), 1);
    final json = renderMobileReport(
      flow.result!,
      const ExportRequest(
        ExportKind.jsonReport,
        ExportSelection.fullComparison,
      ),
    );
    expect((jsonDecode(json.previewText)['cells'] as List).length, 4);
    final csv = renderMobileReport(
      flow.result!,
      const ExportRequest(ExportKind.csvDiff, ExportSelection.differencesOnly),
    );
    expect(csv.fileName, 'dytava-differences.csv');
    await flow.closeSession();
    expect(flow.result, isNull);
  });
  test('CSV preserves embedded newlines and JSON rejects nested cells', () {
    final info = MobileFileUploadService.processFileBytes(
      side: SourceSide.a,
      fileName: 'data.csv',
      bytes: Uint8List.fromList(utf8.encode('ID;Note\n001;"first\nsecond"')),
    );
    expect(info.rowCount, 1);
    expect(info.columnCount, 2);
    expect(
      () => MobileFileUploadService.processFileBytes(
        side: SourceSide.a,
        fileName: 'bad.json',
        bytes: Uint8List.fromList(utf8.encode('[{"a":{}}]')),
      ),
      throwsFormatException,
    );
  });

  test(
    'PDF exporter preserves full Vietnamese Unicode, currency symbols (€, ₫), ± operators, and exports all >400 cells without truncation in both dytavaReportPdf and mergedDiffPdf',
    () async {
      final rowsA = <List<String>>[];
      final rowsB = <List<String>>[];
      for (var i = 0; i < 450; i++) {
        rowsA.add([
          'Mã sản phẩm ${i + 1}',
          'Nguyễn Văn An — Đã thanh toán',
          '100€ (10 ± 2)',
        ]);
        rowsB.add([
          'Mã sản phẩm ${i + 1}',
          'Nguyễn Văn An — Chờ đối soát #${i + 1}',
          '${120 + i}€ (10 ± 2)',
        ]);
      }
      final snapA = table('A', ['Mã sản phẩm', 'Khách hàng', 'Giá trị'], rowsA);
      final snapB = table('B', ['Mã sản phẩm', 'Khách hàng', 'Giá trị'], rowsB);
      final res = compare(
        plan(snapA, snapB, mode: MatchingMode.positional),
      );
      expect(res.cells.length, 450 * 3);

      final port = MobileExportPort();
      expect(port.supports(ExportKind.dytavaReportPdf), isTrue);
      expect(port.supports(ExportKind.mergedDiffPdf), isTrue);

      final reportPdf = await renderMobileReportAsync(
        res,
        const ExportRequest(
          ExportKind.dytavaReportPdf,
          ExportSelection.differencesOnly,
        ),
      );
      expect(reportPdf.selectedCellCount, 900); // 450 rows * 2 modified columns
      expect(reportPdf.fileName, 'dytava-report.pdf');
      expect(reportPdf.fileBytes, isNotNull);
      expect(reportPdf.fileBytes!.length, greaterThan(4000));
      // Preview text and PDF structure preserve Vietnamese diacritics, € and ± without 400-cell truncation
      expect(reportPdf.previewText, contains('Nguyễn Văn An — Đã thanh toán'));
      expect(reportPdf.previewText, contains('100€ (10 ± 2)'));
      expect(reportPdf.previewText, contains('900. [DIFFERENT]'));
      expect(reportPdf.previewText, isNot(contains('additional cells')));

      final pdfString = latin1.decode(reportPdf.fileBytes!, allowInvalid: true);
      expect(pdfString.startsWith('%PDF-'), isTrue);
      // Verify embedded TrueType Unicode font and ToUnicode CMap in PDF binary
      expect(pdfString, contains('/ToUnicode'));
      expect(pdfString, contains('/FontDescriptor'));

      // Extract actual decoded text from the generated PDF binary's ToUnicode CMap & content streams
      final extractedReportText = extractUnicodeTextFromPdfBytes(reportPdf.fileBytes!);
      expect(extractedReportText, contains('Nguyễn Văn An'));
      expect(extractedReportText, contains('Đã thanh toán'));
      expect(extractedReportText, contains('100€'));
      expect(extractedReportText, contains('10 ± 2'));
      expect(extractedReportText, contains('900'));

      // Verify Merged Diff PDF A/B
      final mergedPdf = await renderMobileReportAsync(
        res,
        const ExportRequest(
          ExportKind.mergedDiffPdf,
          ExportSelection.differencesOnly,
        ),
      );
      expect(mergedPdf.fileName, 'dytava-merged-diff.pdf');
      expect(mergedPdf.fileBytes, isNotNull);
      expect(mergedPdf.previewText, contains('DYTAVA - MERGED A/B TABLE DIFF REPORT'));
      expect(mergedPdf.previewText, contains('Row 450 [DIFFERENT]'));
      expect(mergedPdf.previewText, contains('Nguyễn Văn An — Đã thanh toán'));
      final mergedBinaryStr = latin1.decode(mergedPdf.fileBytes!, allowInvalid: true);
      expect(mergedBinaryStr, contains('/ToUnicode'));

      // Extract actual decoded text from the generated Merged PDF binary
      final extractedMergedText = extractUnicodeTextFromPdfBytes(mergedPdf.fileBytes!);
      expect(extractedMergedText, contains('Nguyễn Văn An'));
      expect(extractedMergedText, contains('Chờ đối soát #450'));
      expect(extractedMergedText, contains('100€'));

      // Verify Wide Table (> 8 columns) band splitting in Merged Diff PDF and long string wrapping
      final wideHeaders = [for (var c = 1; c <= 14; c++) 'Cột dữ liệu số $c'];
      final longValA = 'Ghi chú đối soát kế toán tổng hợp rất dài không khoảng trắng: '
          'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_NguyễnVănNghệ_KiểmĐịnhChấtLượng_2026';
      final longValB = '$longValA (Đã điều chỉnh sau kiểm toán đợt 2)';
      final wideRowA = [for (var c = 1; c <= 14; c++) c == 12 ? longValA : 'Giá trị A-$c'];
      final wideRowB = [for (var c = 1; c <= 14; c++) c == 12 ? longValB : 'Giá trị A-$c'];
      final wideRes = compare(
        plan(
          table('WideA', wideHeaders, [wideRowA]),
          table('WideB', wideHeaders, [wideRowB]),
          mode: MatchingMode.positional,
        ),
      );
      final wideMergedPdf = await renderMobileReportAsync(
        wideRes,
        const ExportRequest(
          ExportKind.mergedDiffPdf,
          ExportSelection.fullComparison,
        ),
      );
      final extractedWideText = extractUnicodeTextFromPdfBytes(wideMergedPdf.fileBytes!);
      // 14 columns split into Band 1/2 (Cols 1-8) and Band 2/2 (Cols 9-14)
      expect(extractedWideText, contains('Cols 1-8 of 14'));
      expect(extractedWideText, contains('Cols 9-14 of 14'));
      expect(extractedWideText, contains('Cột dữ liệu số 12'));
      expect(extractedWideText, contains('NguyễnVănNghệ'));
      expect(extractedWideText, contains('Đã điều chỉnh sau kiểm toán đợt 2'));

      // Verify fail-closed behavior when Unicode font bytes are missing and text contains non-ASCII
      expect(
        () => buildVerifiedPdfUnicodeTheme(
          null,
          null,
          reportTextToVerify: 'Nguyễn Văn An 100€',
        ),
        throwsA(
          isA<WorkflowIssue>().having(
            (e) => e.code,
            'code',
            'PDF_UNICODE_FONT_UNAVAILABLE',
          ),
        ),
      );
    },
  );

  test(
    'processCsvByteStream parses multi-chunk UTF-8 CSV streams and handles multi-byte UTF-8 characters split across chunk boundaries without corruption',
    () async {
      addTearDown(MobileFileUploadService.clear);
      // Construct a CSV with Vietnamese multi-byte characters ('ệ' = E1 BB 87, 'Đ' = C4 90, '₫' = E2 82 AB),
      // UTF-8 BOM (EF BB BF), quoted multiline cell, and CRLF (\r\n).
      const csvText = '\uFEFFMã SP,Tên khách hàng,Ghi chú\r\n'
          'SP-01,Nguyễn Văn Nghệ,"Đơn hàng 500.000₫\r\nĐã kiểm định"\r\n'
          'SP-02,Trần Thị Hương,Hoàn tất 100%\r\n';
      final fullBytes = utf8.encode(csvText);

      // Slice into tiny 2-byte and 3-byte chunks so multi-byte UTF-8 sequences (e.g. E1 BB 87)
      // and \r\n sequences are guaranteed to be split across chunk boundaries!
      final splitChunks = <List<int>>[];
      var offset = 0;
      var step = 2;
      while (offset < fullBytes.length) {
        final end = (offset + step).clamp(0, fullBytes.length);
        splitChunks.add(fullBytes.sublist(offset, end));
        offset = end;
        step = step == 2 ? 3 : 2;
      }

      final info = await MobileFileUploadService.processCsvByteStream(
        side: SourceSide.a,
        fileName: 'split_utf8_boundary.csv',
        byteStream: Stream.fromIterable(splitChunks),
      );
      expect(info.rowCount, 2);
      expect(info.columnCount, 3);
      expect(info.sha256Digest, isNotNull);

      final loaded = await MobileFileUploadService.snapshotInBackground(
        info.privateRef,
        SourceArtifact(
          id: 'art-split-utf8',
          format: info.format,
          label: info.fileName,
          privateRef: info.privateRef,
        ),
        const ImportBinding('art-split-utf8', 1, 1, 1),
      );
      expect(loaded, isNotNull);

      expect(loaded!.fields.map((f) => f.label).toList(), [
        'Mã SP',
        'Tên khách hàng',
        'Ghi chú',
      ]);
      final fName = loaded.fields[1].id;
      final fNote = loaded.fields[2].id;
      final row0Name = loaded.records[0].cells[fName]?.rawLexeme ?? '';
      final row0Note = loaded.records[0].cells[fNote]?.rawLexeme ?? '';
      final row1Name = loaded.records[1].cells[fName]?.rawLexeme ?? '';
      expect(row0Name, 'Nguyễn Văn Nghệ');
      expect(row0Name.contains('\uFFFD'), isFalse);
      expect(row0Note.replaceAll('\r\n', '\n'), 'Đơn hàng 500.000₫\nĐã kiểm định');
      expect(row0Note.contains('\uFFFD'), isFalse);
      expect(row1Name, 'Trần Thị Hương');
      expect(row1Name.contains('\uFFFD'), isFalse);
    },
  );

  test('XLSX typed numeric cells absorb IEEE-754 float artifacts instead of unresolved', () {
    InputSnapshot numTable(String side, List<String> vals) => InputSnapshot(
      id: side,
      binding: ImportBinding(side, 1, 1, 1),
      fields: const [TableField('ID', 'ID'), TableField('Val', 'Val')],
      fullValidation: true,
      ocrReviewed: false,
      records: [
        for (var i = 0; i < vals.length; i++)
          TableRecord(
            '$side-$i',
            i,
            {
              'ID': SourceCell(CellKind.text, rawLexeme: '${i + 1}'),
              'Val': SourceCell(CellKind.number, rawLexeme: vals[i]),
            },
            {'ID': '$side!A${i + 2}', 'Val': '$side!L${i + 7}'},
          ),
      ],
    );
    final p = plan(
      numTable('A', ['13.076', '19.143', '23.554']),
      numTable('B', ['13.076000000000001', '19.143000000000001', '23.553999999999998']),
    );
    final r = compare(p);
    expect(r.count(DecisionStatus.unresolved), 0);
    expect(r.count(DecisionStatus.different), 0);
    expect(r.count(DecisionStatus.equivalent), 3);
  });

  test('Dytava_Event_Complex_7Sheets real XLSX workflow resolves L7-L9 float artifacts as equivalent', () async {
    final flow = createMobileWorkflow();
    addTearDown(flow.dispose);
    addTearDown(MobileFileUploadService.clear);
    final a = MobileFileUploadService.processFileBytes(
      side: SourceSide.a,
      fileName: 'Dytava_Event_Complex_7Sheets.xlsx',
      bytes: File('../test-results/Dytava_Event_Complex_7Sheets/Dytava_Event_Complex_7Sheets.xlsx').readAsBytesSync(),
    );
    final b = MobileFileUploadService.processFileBytes(
      side: SourceSide.b,
      fileName: 'v2-Dytava_Event_Complex_7Sheets.xlsx',
      bytes: File('../test-results/Dytava_Event_Complex_7Sheets/v2-Dytava_Event_Complex_7Sheets.xlsx').readAsBytesSync(),
    );
    await flow.selectSource(SourceSide.a, a.format, a.privateRef, a.fileName);
    await flow.importSource(SourceSide.a);
    await flow.selectSource(SourceSide.b, b.format, b.privateRef, b.fileName);
    await flow.importSource(SourceSide.b);
    flow.analyzeAndPropose();
    flow.applyProposal();
    flow.configure(flow.config.copyWith(
      mappingConfirmed: true,
      modeConfirmed: true,
      policyConfirmed: true,
      directionConfirmed: true,
    ));
    await flow.runComparison();
    for (final addr in ['03 Thiết bị!L7', '03 Thiết bị!L8', '03 Thiết bị!L9']) {
      final matches = flow.result!.cells.where((c) => c.locationA == addr || c.locationB == addr).toList();
      expect(matches, isNotEmpty, reason: 'Expected $addr in comparison result');
      for (final m in matches) {
        expect(m.decision.status, DecisionStatus.equivalent, reason: '$addr got ${m.decision.status} (${m.decision.ruleId})');
      }
    }
  });
}
