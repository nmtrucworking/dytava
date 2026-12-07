import 'dart:async';
import 'dart:convert';

import 'package:dytava/application/workflow_controller.dart';
import 'package:dytava/domain/workflow.dart';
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
      // Let toast auto-dismiss timer complete cleanly
      await tester.pump(const Duration(seconds: 5));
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
}
