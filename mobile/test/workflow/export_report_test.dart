import 'dart:async';
import 'dart:convert';

import 'package:dytava/application/workflow_controller.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:dytava/features/workflow/workflow_page.dart';
import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:dytava/infrastructure/demo/demo_workflow_ports.dart';
import 'package:dytava/infrastructure/mobile_export_port.dart';
import 'package:dytava/infrastructure/recent_retention_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart' hide ComparisonResult;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final class _ControllableExportPort implements ExportPort {
  final renderEntered = Completer<void>();
  final releaseRender = Completer<void>();

  @override
  bool supports(ExportKind kind) => true;

  @override
  Future<PreparedExport> render(
    ComparisonResult result,
    ExportRequest request,
    Cancellation cancel,
  ) async {
    if (!renderEntered.isCompleted) renderEntered.complete();
    await releaseRender.future;
    cancel.check();
    return renderMobileReport(result, request);
  }

  @override
  Future<void> verify(PreparedExport pending, Cancellation cancel) async {
    cancel.check();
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

Future<WorkflowController> _prepareCompletedFlow({
  ExportPort? exporter,
}) async {
  final flow = WorkflowController(
    input: DemoInputPort(),
    comparator: DemoComparisonPort(),
    exporter: exporter ?? MobileExportPort(),
  );
  for (final side in SourceSide.values) {
    await flow.selectSource(
      side,
      SourceFormat.csv,
      'fixture:${side.name}',
      'sample-${side.name}.csv',
    );
    await flow.importSource(side);
    final slot = flow.slot(side);
    if (slot.state == InputState.needsReview) {
      await flow.confirmImport(side, expectedBinding: slot.binding);
    }
  }
  flow.analyzeAndPropose();
  flow.applyProposal(run: false);
  await flow.runComparison();
  return flow;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await ComparisonDatabase.instance.init(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
    await ComparisonDatabase.instance.clearAll();
  });

  tearDown(() async {
    await ComparisonDatabase.instance.close();
  });

  test('MobileExportPort exports CSV, JSON, PDF, and Merged PDF with full timeline', () async {
    final flow = await _prepareCompletedFlow();
    addTearDown(flow.dispose);

    for (final kind in ExportKind.values) {
      await flow.exportResult(
        ExportRequest(kind, ExportSelection.fullComparison),
      );
      expect(flow.exportState, ExportState.completed, reason: 'kind=$kind');
      expect(flow.receipt, isNotNull, reason: 'kind=$kind');
      expect(flow.receipt!.previewText, isNotEmpty, reason: 'kind=$kind');
      expect(flow.receipt!.fileName, isNotNull, reason: 'kind=$kind');

      // Timeline must record all pipeline stages
      expect(flow.exportStageTimes.containsKey(ExportState.requested), isTrue);
      expect(flow.exportStageTimes.containsKey(ExportState.validating), isTrue);
      expect(flow.exportStageTimes.containsKey(ExportState.rendering), isTrue);
      expect(flow.exportStageTimes.containsKey(ExportState.verifying), isTrue);
      expect(flow.exportStageTimes.containsKey(ExportState.publishing), isTrue);
      expect(flow.exportStageTimes.containsKey(ExportState.completed), isTrue);

      if (kind == ExportKind.jsonReport) {
        final parsed = jsonDecode(flow.receipt!.previewText);
        expect(parsed, isA<Map<String, dynamic>>());
      } else if (kind == ExportKind.dytavaReportPdf ||
          kind == ExportKind.mergedDiffPdf) {
        final bytes = flow.receipt!.fileBytes;
        expect(bytes, isNotNull);
        expect(bytes!.length, greaterThan(100));
        expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
      }
      // Reset attempts counter indirectly by testing fresh flow if needed
      if (kind == ExportKind.dytavaReportPdf) break;
    }

    // Also verify mergedDiffPdf on a fresh flow (maxAttempts = 3)
    final flow2 = await _prepareCompletedFlow();
    addTearDown(flow2.dispose);
    await flow2.exportResult(
      const ExportRequest(
        ExportKind.mergedDiffPdf,
        ExportSelection.differencesOnly,
      ),
    );
    expect(flow2.exportState, ExportState.completed);
    expect(flow2.receipt!.fileName, 'dytava-merged-diff.pdf');
    expect(latin1.decode(flow2.receipt!.fileBytes!.sublist(0, 5)), '%PDF-');
  });

  testWidgets(
    'Export timeline shows steps, allows running in background, and notifies on completion',
    (tester) async {
      final port = _ControllableExportPort();
      final flow = (await tester.runAsync(
        () => _prepareCompletedFlow(exporter: port),
      ))!;
      addTearDown(flow.dispose);

      await tester.pumpWidget(MaterialApp(home: WorkflowPage(controller: flow)));
      await tester.pump(const Duration(milliseconds: 400));

      // Open export modal from results screen
      final exportBtn = find.text('Export report');
      expect(exportBtn, findsOneWidget);
      await tester.tap(exportBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Confirm scope and start export
      await tester.tap(find.text('Confirm format and report scope'));
      await tester.pump();
      await tester.tap(find.text('Prepare report'));
      await tester.pump();
      await port.renderEntered.future;
      await tester.pump(const Duration(milliseconds: 300));

      // Dedicated timeline popover and Run in background button must be visible
      expect(find.byKey(const Key('export-timeline-popover')), findsOneWidget);
      expect(find.byKey(const Key('export-timeline-card')), findsOneWidget);
      expect(find.text('2. Generate report file'), findsOneWidget);
      expect(find.text('Preview report'), findsNothing);
      final bgBtn = find.byKey(const Key('export-run-background-btn'));
      expect(bgBtn, findsOneWidget);

      // Minimize to background — closes popover & setup sheet without cancelling
      await tester.ensureVisible(bgBtn);
      await tester.tap(bgBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(flow.exportActive, isTrue);
      expect(flow.exportState, ExportState.rendering);
      expect(find.byKey(const Key('export-timeline-popover')), findsNothing);
      expect(find.byKey(const Key('background-export-banner')), findsOneWidget);

      // Navigation to detail view stays allowed while exporting in background
      final firstCellId = flow.result!.cells.first.id;
      expect(
        flow.navigate(WorkflowScreen.detail, cellId: firstCellId),
        isTrue,
      );
      await tester.pump();

      // Finish background export
      port.releaseRender.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(flow.exportState, ExportState.completed);
      expect(flow.receipt, isNotNull);
      // Banner stays visible with "Export complete"; tapping opens timeline popover directly
      final banner = find.byKey(const Key('background-export-banner'));
      expect(banner, findsOneWidget);
      expect(find.textContaining('Export complete'), findsOneWidget);
      await tester.tap(banner);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('export-timeline-popover')), findsOneWidget);
      expect(find.text('Save to device'), findsOneWidget);
      expect(find.text('Preview report'), findsNothing);
      // Let toast and completed banner auto-dismiss timers complete cleanly
      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(const Key('background-export-banner')), findsNothing);
    },
  );

  test('notifyExportCompleted posts local OS notification with export payload', () async {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final shown = <Map<String, dynamic>>[];
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'initialize':
              return true;
            case 'requestNotificationsPermission':
              return true;
            case 'getNotificationAppLaunchDetails':
              return {'notificationLaunchedApp': false};
            case 'show':
              shown.add(Map<String, dynamic>.from(call.arguments as Map));
              return null;
          }
          return null;
        });
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final service = RecentRetentionNotifications.forTesting();
    await service.notifyExportCompleted(
      fileName: 'dytava-report.pdf',
      formatLabel: 'PDF',
      isVietnamese: true,
    );

    expect(shown, hasLength(1));
    expect(shown.first['title'], 'Xuất báo cáo thành công');
    expect(shown.first['body'], contains('dytava-report.pdf'));
    expect(shown.first['payload'], 'export:dytava-report.pdf');
  });

  test('QA-04: Exporting a partially-loaded disk-backed session hydrates 100% of persisted cells across CSV, JSON, and PDF without pagination truncation', () async {
    final fields = [
      const TableField('id', 'ID'),
      const TableField('val', 'Value'),
    ];
    final snapA = InputSnapshot(
      id: 'disk-exp-a',
      binding: const ImportBinding('disk-exp-a', 1, 1, 1),
      fields: fields,
      records: const [],
      fullValidation: true,
      ocrReviewed: false,
      sheetName: 'AuditSheet',
    );
    final snapB = InputSnapshot(
      id: 'disk-exp-b',
      binding: const ImportBinding('disk-exp-b', 1, 1, 1),
      fields: fields,
      records: const [],
      fullValidation: true,
      ocrReviewed: false,
      sheetName: 'AuditSheet',
    );
    final cfg = ComparisonConfiguration(
      mappings: const [FieldMapping('id', 'id'), FieldMapping('val', 'val')],
      rules: const {
        'id': FieldRule(type: SemanticType.identifier),
        'val': FieldRule(type: SemanticType.freeText),
      },
      mappingConfirmed: true,
      modeConfirmed: true,
      policyConfirmed: true,
      directionConfirmed: true,
    );
    final plan = FrozenPlan('disk-export-plan', 1, snapA, snapB, cfg);

    // 180 total cells: 120 different ('VAL_OLD_i' -> 'VAL_NEW_i') + 60 exact
    final cells = <CellDifference>[
      for (var i = 0; i < 180; i++)
        CellDifference(
          id: 'disk-c-$i',
          rowA: 'r-$i',
          rowB: 'r-$i',
          mapping: const FieldMapping('val', 'val'),
          a: SourceCell(CellKind.text, rawLexeme: 'VAL_OLD_$i'),
          b: SourceCell(
            CellKind.text,
            rawLexeme: i < 120 ? 'VAL_NEW_$i' : 'VAL_OLD_$i',
          ),
          locationA: 'AuditSheet!B${i + 2}',
          locationB: 'AuditSheet!B${i + 2}',
          decision: ComparisonDecision(
            status: i < 120 ? DecisionStatus.different : DecisionStatus.exact,
            ruleId: i < 120 ? 'text/lexical_diff' : 'exact/verbatim',
          ),
        ),
    ];
    final fullResult = ComparisonResult(
      id: 'qa04-disk-session-180',
      plan: plan,
      cells: cells,
      structural: const [],
      unresolvedRecords: const [],
      matchedRecords: 180,
    );

    // 1. Save with opt-in raw persistence and restore with ONLY 12 cells in RAM (out of 180!)
    await ComparisonDatabase.instance.saveSession(
      result: fullResult,
      labelA: 'Audit_A.xlsx',
      labelB: 'Audit_B.xlsx',
      formatA: SourceFormat.xlsx,
      formatB: SourceFormat.xlsx,
      config: cfg,
      persistRawOverride: true,
    );

    final flow = WorkflowController(
      input: DemoInputPort(),
      comparator: DemoComparisonPort(),
      exporter: MobileExportPort(),
      maxAttempts: 10,
    );
    addTearDown(flow.dispose);

    final ok = await flow.restoreSavedSession(
      'qa04-disk-session-180',
      maxInMemoryCells: 12,
    );
    expect(ok, isTrue);
    expect(flow.result!.cells.length, 12);
    expect(flow.isPartiallyLoadedDiskSession, isTrue);

    // Export JSON fullComparison -> must contain ALL 180 cells, including tail cell #179!
    await flow.exportResult(
      const ExportRequest(ExportKind.jsonReport, ExportSelection.fullComparison),
    );
    expect(flow.exportState, ExportState.completed);
    final exportedJson = jsonDecode(flow.receipt!.previewText) as Map<String, dynamic>;
    final exportedCells = exportedJson['cells'] as List;
    expect(exportedCells.length, 180);
    expect(flow.receipt!.previewText, contains('VAL_NEW_119'));
    expect(flow.receipt!.previewText, contains('VAL_OLD_179'));
    // UI memory remains bounded at 12 cells!
    expect(flow.result!.cells.length, 12);

    // Export CSV differencesOnly -> must contain ALL 120 differences (including VAL_NEW_119, beyond the 12 RAM window!)
    await flow.exportResult(
      const ExportRequest(ExportKind.csvDiff, ExportSelection.differencesOnly),
    );
    expect(flow.exportState, ExportState.completed);
    expect(flow.receipt!.previewText, contains('VAL_NEW_0'));
    expect(flow.receipt!.previewText, contains('VAL_NEW_119'));

    // Export Dytava PDF differencesOnly -> must include cell #120 ('VAL_NEW_119')
    await flow.exportResult(
      const ExportRequest(
        ExportKind.dytavaReportPdf,
        ExportSelection.differencesOnly,
      ),
    );
    expect(flow.exportState, ExportState.completed);
    final pdfText = extractUnicodeTextFromPdfBytes(flow.receipt!.fileBytes!);
    expect(pdfText, contains('VAL_NEW_119'));

    // 2. Summary-only privacy session (persistRawCellValues == false) fails closed on restored export instead of silently exporting blank cells
    final redactedResult = ComparisonResult(
      id: 'qa04-summary-only-session',
      plan: plan,
      cells: cells.take(5),
      structural: const [],
      unresolvedRecords: const [],
      matchedRecords: 5,
    );
    await ComparisonDatabase.instance.saveSession(
      result: redactedResult,
      labelA: 'Private_A.xlsx',
      labelB: 'Private_B.xlsx',
      formatA: SourceFormat.xlsx,
      formatB: SourceFormat.xlsx,
      config: cfg,
      persistRawOverride: false,
    );
    await flow.restoreSavedSession('qa04-summary-only-session');
    await flow.exportResult(
      const ExportRequest(ExportKind.csvDiff, ExportSelection.differencesOnly),
    );
    expect(flow.exportState, ExportState.failed);
    expect(flow.issue?.code, 'EXPORT_RAW_VALUES_NOT_PERSISTED');
  });

  test('dytavaReportPdf splits oversized >2500-char cells without TooManyPagesException', () async {
    final longText = List.generate(60, (i) => 'Line ${i + 1}: Dữ liệu mô tả chi tiết dài để kiểm tra ngắt trang PDF').join('\n');
    final plan = FrozenPlan(
      'long-cell-pdf',
      1,
      InputSnapshot(
        id: 'A',
        binding: const ImportBinding('A', 1, 1, 1),
        fields: const [TableField('Notes', 'Notes')],
        fullValidation: true,
        ocrReviewed: false,
        records: [
          TableRecord('r1', 0, {'Notes': SourceCell(CellKind.text, rawLexeme: longText)}, {'Notes': 'A!A2'}),
        ],
      ),
      InputSnapshot(
        id: 'B',
        binding: const ImportBinding('B', 1, 1, 1),
        fields: const [TableField('Notes', 'Notes')],
        fullValidation: true,
        ocrReviewed: false,
        records: [
          TableRecord('r1', 0, {'Notes': const SourceCell(CellKind.text, rawLexeme: 'Short')}, {'Notes': 'B!A2'}),
        ],
      ),
      ComparisonConfiguration(
        mappings: const [FieldMapping('Notes', 'Notes')],
        rules: const {'Notes': FieldRule(type: SemanticType.freeText, webAuto: true)},
        mode: MatchingMode.positional,
      ),
    );
    final result = ComparisonResult(
      id: 'long-cell-result',
      plan: plan,
      matchedRecords: 1,
      cells: [
        CellDifference(
          id: 'c1',
          rowA: 'r1',
          rowB: 'r1',
          mapping: const FieldMapping('Notes', 'Notes'),
          a: SourceCell(CellKind.text, rawLexeme: longText),
          b: const SourceCell(CellKind.text, rawLexeme: 'Short'),
          locationA: 'A!A2',
          locationB: 'B!A2',
          decision: const ComparisonDecision(
            status: DecisionStatus.different,
            ruleId: 'text/lexical_diff',
            explanation: 'Different',
          ),
        ),
      ],
      structural: const [],
      unresolvedRecords: const [],
    );
    final exported = await renderMobileReportAsync(
      result,
      const ExportRequest(ExportKind.dytavaReportPdf, ExportSelection.fullComparison),
    );
    expect(exported.fileName, 'dytava-report.pdf');
    expect(exported.fileBytes, isNotEmpty);
  });

  test('PDF reports localize to Vietnamese and embed CellKind.image PNGs', () async {
    // Minimal 1x1 valid PNG.
    final pngBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
    final imgCellA = SourceCell(
      CellKind.image,
      rawLexeme: '[Ảnh trong ô · SHA-256 deadbeef]',
      imageBytes: pngBytes,
      mediaType: 'image/png',
    );
    final imgCellB = SourceCell(
      CellKind.image,
      rawLexeme: '[Ảnh trong ô · SHA-256 cafebabe]',
      imageBytes: pngBytes,
      mediaType: 'image/png',
    );
    final plan = FrozenPlan(
      'img-vi-pdf',
      1,
      InputSnapshot(
        id: 'A',
        binding: const ImportBinding('A', 1, 1, 1),
        fields: const [TableField('Photo', 'Photo')],
        fullValidation: true,
        ocrReviewed: false,
        records: [
          TableRecord('r1', 0, {'Photo': imgCellA}, {'Photo': 'A!D6'}),
        ],
      ),
      InputSnapshot(
        id: 'B',
        binding: const ImportBinding('B', 1, 1, 1),
        fields: const [TableField('Photo', 'Photo')],
        fullValidation: true,
        ocrReviewed: false,
        records: [
          TableRecord('r1', 0, {'Photo': imgCellB}, {'Photo': 'B!D6'}),
        ],
      ),
      ComparisonConfiguration(
        mappings: const [FieldMapping('Photo', 'Photo')],
        rules: const {'Photo': FieldRule(type: SemanticType.freeText, webAuto: true)},
        mode: MatchingMode.positional,
      ),
    );
    final result = ComparisonResult(
      id: 'img-vi-result',
      plan: plan,
      matchedRecords: 1,
      cells: [
        CellDifference(
          id: 'c1',
          rowA: 'r1',
          rowB: 'r1',
          mapping: const FieldMapping('Photo', 'Photo'),
          a: imgCellA,
          b: imgCellB,
          locationA: 'A!D6',
          locationB: 'B!D6',
          decision: const ComparisonDecision(
            status: DecisionStatus.different,
            ruleId: 'image/digest_diff',
            explanation: 'Hình ảnh khác nhau.',
          ),
        ),
      ],
      structural: const [],
      unresolvedRecords: const [],
    );

    final reportVi = await renderMobileReportAsync(
      result,
      const ExportRequest(
        ExportKind.dytavaReportPdf,
        ExportSelection.differencesOnly,
        isVietnamese: true,
      ),
    );
    expect(reportVi.previewText, contains('DYTAVA - BÁO CÁO ĐỐI CHIẾU EXCEL'));
    expect(reportVi.previewText, contains('Khác nhau'));
    expect(reportVi.previewText, contains('[Hình ảnh]'));
    expect(reportVi.previewText, isNot(contains('Alignment Mode')));
    expect(reportVi.fileBytes, isNotEmpty);
    final reportPdfStr = latin1.decode(reportVi.fileBytes!);
    expect(reportPdfStr, contains('/Subtype/Image'));

    final mergedVi = await renderMobileReportAsync(
      result,
      const ExportRequest(
        ExportKind.mergedDiffPdf,
        ExportSelection.differencesOnly,
        isVietnamese: true,
      ),
    );
    expect(mergedVi.previewText, contains('DYTAVA - BÁO CÁO ĐỐI CHIẾU BẢNG GỘP A/B'));
    expect(mergedVi.previewText, contains('[Hình ảnh]'));
    expect(mergedVi.fileBytes, isNotEmpty);
    final mergedPdfStr = latin1.decode(mergedVi.fileBytes!);
    expect(mergedPdfStr, contains('/Subtype/Image'));
  });
}
