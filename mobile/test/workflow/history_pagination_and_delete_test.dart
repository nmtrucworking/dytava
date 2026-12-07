import 'package:dytava/app/workflow_composition.dart';
import 'package:dytava/application/workflow_controller.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/features/history/presentation/session_history_view.dart';
import 'package:dytava/features/workflow/screens/home_screen_view.dart';
import 'package:dytava/features/workflow/screens/results_and_detail_view.dart';
import 'package:dytava/features/workflow/widgets/workflow_common_widgets.dart';
import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide ComparisonResult;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

FrozenPlan _dummyPlan() {
  final snapA = InputSnapshot(
    id: 'snap-a',
    binding: const ImportBinding('art-a', 1, 1, 1),
    fields: [const TableField('id', 'ID')],
    records: const [],
    fullValidation: true,
    ocrReviewed: false,
  );
  final snapB = InputSnapshot(
    id: 'snap-b',
    binding: const ImportBinding('art-b', 1, 1, 1),
    fields: [const TableField('id', 'ID')],
    records: const [],
    fullValidation: true,
    ocrReviewed: false,
  );
  return FrozenPlan(
    'plan-01',
    1,
    snapA,
    snapB,
    ComparisonConfiguration(
      mappings: [const FieldMapping('id', 'id')],
    ),
  );
}

Future<void> _saveDummySession({
  required String id,
  required String labelA,
  required String labelB,
}) async {
  final plan = _dummyPlan();
  final result = ComparisonResult(
    id: id,
    plan: plan,
    cells: const [],
    structural: const [],
    unresolvedRecords: const [],
    matchedRecords: 10,
    alignedRows: const [],
    durationMs: 50,
  );

  await ComparisonDatabase.instance.saveSession(
    result: result,
    labelA: labelA,
    labelB: labelB,
    formatA: SourceFormat.xlsx,
    formatB: SourceFormat.xlsx,
    config: plan.config,
    autoPrune: false,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  late WorkflowController flow;

  setUp(() async {
    flow = createMobileWorkflow();
    await ComparisonDatabase.instance.init(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
    await ComparisonDatabase.instance.clearAll();
  });

  tearDown(() async {
    await ComparisonDatabase.instance.clearAll();
  });

  testWidgets('WorkflowSessionHistoryView displays empty state with illustration and CTA', (tester) async {
    int? count;
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkflowSessionHistoryView(
              flow: flow,
              onOpenResults: () {},
              onCountChanged: (c) => count = c,
            ),
          ),
        ),
      );
      while (count == null) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();

    expect(count, equals(0));
    expect(find.text('No comparisons yet'), findsOneWidget);
    expect(
      find.text(
        'Compare two spreadsheets to find changes,\nreview differences, and save your results here.',
      ),
      findsOneWidget,
    );
    expect(find.text('+ New Comparison'), findsOneWidget);
  });

  testWidgets('WorkflowSessionHistoryView displays saved comparisons and paginates items', (tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      for (int i = 1; i <= 7; i++) {
        await _saveDummySession(
          id: 'session-$i',
          labelA: 'Report $i',
          labelB: 'Updated $i',
        );
      }
    });

    int? reportedCount;
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkflowSessionHistoryView(
              flow: flow,
              onOpenResults: () {},
              onCountChanged: (c) => reportedCount = c,
            ),
          ),
        ),
      );
      while (reportedCount == null) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();

    expect(reportedCount, equals(7));
    expect(find.text('7 saved comparisons'), findsOneWidget);
    expect(find.text('Clear all'), findsOneWidget);

    // Page 1 should show 5 items with unified icon diff summary and paired File B label
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsNWidgets(5));
    expect(find.text('Updated 7'), findsOneWidget);

    // Pagination bar should show page 1 and page 2
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    // Tap page 2
    await tester.runAsync(() async {
      await tester.tap(find.text('2'));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump();

    // Now page 2 should show the remaining 2 items
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsNWidgets(2));
  });

  testWidgets('Deleting a single session via trash button removes it with confirmation', (tester) async {
    await tester.runAsync(() async {
      await _saveDummySession(
        id: 'session-single',
        labelA: 'Sales Q3',
        labelB: 'Sales Q3 Updated',
      );
    });

    int? count;
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkflowSessionHistoryView(
              flow: flow,
              onOpenResults: () {},
              onCountChanged: (c) => count = c,
            ),
          ),
        ),
      );
      while (count == null) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();

    expect(find.text('Sales Q3'), findsOneWidget);

    // Tap trash icon to open confirmation dialog
    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();

    // Confirmation dialog appears
    expect(find.text('Delete comparison?'), findsOneWidget);

    // Confirm deletion
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('confirm-delete-item')));
      for (int i = 0; i < 100 && count != 0; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();

    // Now empty state is displayed
    expect(find.text('No comparisons yet'), findsOneWidget);
  });

  testWidgets('Clear all wipes all sessions after confirmation', (tester) async {
    await tester.runAsync(() async {
      for (int i = 1; i <= 3; i++) {
        await _saveDummySession(
          id: 'session-clear-$i',
          labelA: 'Inventory $i',
          labelB: 'Inventory Updated $i',
        );
      }
    });

    int? count;
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkflowSessionHistoryView(
              flow: flow,
              onOpenResults: () {},
              onCountChanged: (c) => count = c,
            ),
          ),
        ),
      );
      while (count == null) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();

    expect(find.text('3 saved comparisons'), findsOneWidget);

    // Tap "Clear all" button in header
    await tester.tap(find.byKey(const Key('history-clear-all-button')));
    await tester.pumpAndSettle();

    // Confirmation dialog appears
    expect(find.text('Clear all history?'), findsOneWidget);

    // Confirm via dialog's Clear all button
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('confirm-clear-all')));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });

    // Empty state should be visible immediately
    expect(find.text('No comparisons yet'), findsOneWidget);
    expect(find.text('+ New Comparison'), findsOneWidget);
  });

  testWidgets('Reopening a recent comparison restores and displays full change details', (tester) async {
    await tester.runAsync(() async {
      final fields = [
        const TableField('id', 'ID'),
        const TableField('revenue', 'Revenue'),
        const TableField('note', 'Note'),
      ];
      final recA = TableRecord(
        'r1',
        0,
        {
          'id': const SourceCell(CellKind.text, rawLexeme: 'INV-101'),
          'revenue': const SourceCell(CellKind.text, rawLexeme: '1250'),
          'note': const SourceCell(CellKind.text, rawLexeme: 'Initial draft'),
        },
        const {'id': 'Sheet1!A2', 'revenue': 'Sheet1!B2', 'note': 'Sheet1!C2'},
      );
      final recB = TableRecord(
        'r1',
        0,
        {
          'id': const SourceCell(CellKind.text, rawLexeme: 'INV-101'),
          'revenue': const SourceCell(CellKind.text, rawLexeme: '1580'),
          'note': const SourceCell(CellKind.text, rawLexeme: 'Approved final'),
        },
        const {'id': 'Sheet1!A2', 'revenue': 'Sheet1!B2', 'note': 'Sheet1!C2'},
      );
      final snapA = InputSnapshot(
        id: 'snap-a-detail',
        binding: const ImportBinding('art-a', 1, 1, 1),
        fields: fields,
        records: [recA],
        fullValidation: true,
        ocrReviewed: false,
        sheetName: 'Q1_Finance',
      );
      final snapB = InputSnapshot(
        id: 'snap-b-detail',
        binding: const ImportBinding('art-b', 1, 1, 1),
        fields: fields,
        records: [recB],
        fullValidation: true,
        ocrReviewed: false,
        sheetName: 'Q1_Finance',
      );
      final cfg = ComparisonConfiguration(
        mappings: const [
          FieldMapping('id', 'id'),
          FieldMapping('revenue', 'revenue'),
          FieldMapping('note', 'note'),
        ],
        mappingConfirmed: true,
        modeConfirmed: true,
        policyConfirmed: true,
        directionConfirmed: true,
      );
      final cells = [
        const CellDifference(
          id: 'diff-rev',
          rowA: 'r1',
          rowB: 'r1',
          mapping: FieldMapping('revenue', 'revenue'),
          a: SourceCell(CellKind.text, rawLexeme: '1250'),
          b: SourceCell(CellKind.text, rawLexeme: '1580'),
          locationA: 'Q1_Finance!B2',
          locationB: 'Q1_Finance!B2',
          decision: ComparisonDecision(
            status: DecisionStatus.different,
            ruleId: 'decimal/diff',
            explanation: 'Numeric value changed',
          ),
        ),
        const CellDifference(
          id: 'diff-note',
          rowA: 'r1',
          rowB: 'r1',
          mapping: FieldMapping('note', 'note'),
          a: SourceCell(CellKind.text, rawLexeme: 'Initial draft'),
          b: SourceCell(CellKind.text, rawLexeme: 'Approved final'),
          locationA: 'Q1_Finance!C2',
          locationB: 'Q1_Finance!C2',
          decision: ComparisonDecision(
            status: DecisionStatus.different,
            ruleId: 'text/diff',
            explanation: 'Text value changed',
          ),
        ),
      ];
      final res = ComparisonResult(
        id: 'session-with-details',
        plan: FrozenPlan('plan-details', 1, snapA, snapB, cfg),
        cells: cells,
        structural: const [],
        unresolvedRecords: const [],
        matchedRecords: 1,
        alignedRows: [AlignedTableRow(recA, recB, 'Matched row', cells)],
        durationMs: 42,
      );

      await ComparisonDatabase.instance.saveSession(
        result: res,
        labelA: 'Finance_Original.xlsx',
        labelB: 'Finance_Updated.xlsx',
        formatA: SourceFormat.xlsx,
        formatB: SourceFormat.xlsx,
        config: cfg,
        persistRawOverride: true,
      );
      await flow.restoreSavedSession('session-with-details');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ResultsScreenView(
            flow: flow,
            resultViewTab: 0,
            onResultViewTabChanged: (_) {},
            onOpenDetail: (cellId) =>
                flow.navigate(WorkflowScreen.detail, cellId: cellId),
            onOpenExport: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Unit-separated overview count AND individual change detail cards with raw values must be visible
    expect(find.text('Different cells'), findsOneWidget);
    expect(find.text('Modified 2'), findsOneWidget);
    expect(find.text('Q1_Finance · B2'), findsOneWidget);
    expect(find.text('1250'), findsOneWidget);
    expect(find.text('1580'), findsOneWidget);
    expect(find.text('Q1_Finance · C2'), findsOneWidget);
  });

  testWidgets(
    'HomeScreenView recent comparisons match All-Recents without duplicating active saved session',
    (tester) async {
      await tester.runAsync(() async {
        await _saveDummySession(
          id: 'session-older',
          labelA: 'Research_Timeline_Planner.xlsx',
          labelB: 'Research_Timeline_Planner_v2.xlsx',
        );
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await _saveDummySession(
          id: 'session-latest',
          labelA: 'Gantt Chart v1.xlsx',
          labelB: 'Gantt Chart v2.xlsx',
        );
        await flow.restoreSavedSession('session-latest');
        await flow.loadLastSavedSession();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HomeScreenView(
                flow: flow,
                quickProcessing: false,
                onStartNewSession: () {},
                onResumeSession: () {},
                onCloseSession: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Active completed session is NOT duplicated on Home, and older session is shown with consistent File B & diff info
      expect(find.text('Gantt Chart v1.xlsx'), findsOneWidget);
      expect(find.text('Gantt Chart v2.xlsx'), findsOneWidget);
      expect(find.text('Research_Timeline_Planner.xlsx'), findsOneWidget);
      expect(find.text('Research_Timeline_Planner_v2.xlsx'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsNWidgets(2));
    },
  );
}
