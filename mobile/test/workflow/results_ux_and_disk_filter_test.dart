import 'package:dytava/app/workflow_composition.dart';
import 'package:dytava/application/workflow_controller.dart';
import 'package:dytava/design_system/design_system.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/features/workflow/screens/results_and_detail_view.dart';
import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:dytava/l10n/app_localizations.dart';
import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart' hide ComparisonResult;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

ComparisonResult _buildMixedDataset({
  required String sessionId,
  required int modifiedCount,
  required int addedCellCount,
  required int removedCellCount,
  required int unresolvedCellCount,
  required int equivalentCellCount,
  required int exactCellCount,
  int addedRows = 0,
  int removedRows = 0,
  int unresolvedRecordGroups = 0,
  String sheetName = 'Timeline',
}) {
  const fields = [
    TableField('id', 'ID'),
    TableField('task', 'Task'),
    TableField('budget', 'Budget'),
  ];
  final snapA = InputSnapshot(
    id: 'snap-a-$sessionId',
    binding: const ImportBinding('a', 0, 0, 1),
    fields: fields,
    records: const [],
    fullValidation: true,
    ocrReviewed: true,
    sheetName: sheetName,
  );
  final snapB = InputSnapshot(
    id: 'snap-b-$sessionId',
    binding: const ImportBinding('b', 0, 0, 1),
    fields: fields,
    records: const [],
    fullValidation: true,
    ocrReviewed: true,
    sheetName: sheetName,
  );
  final cfg = ComparisonConfiguration(
    mode: MatchingMode.key,
    keys: const ['id'],
    mappings: const [
      FieldMapping('id', 'id'),
      FieldMapping('task', 'task'),
      FieldMapping('budget', 'budget'),
    ],
    mappingConfirmed: true,
    modeConfirmed: true,
    policyConfirmed: true,
    directionConfirmed: true,
  );

  final cells = <CellDifference>[];
  var rowNum = 2;

  for (var i = 0; i < modifiedCount; i++, rowNum++) {
    cells.add(
      CellDifference(
        id: 'mod-$i',
        rowA: 'r$rowNum',
        rowB: 'r$rowNum',
        mapping: const FieldMapping('task', 'task'),
        a: SourceCell(CellKind.text, rawLexeme: 'OldTask_$i'),
        b: SourceCell(
          CellKind.text,
          rawLexeme: i == 75 ? 'Milestone_Target_75' : 'NewTask_$i',
        ),
        locationA: '$sheetName!R$rowNum/task',
        locationB: '$sheetName!R$rowNum/task',
        decision: const ComparisonDecision(
          status: DecisionStatus.different,
          ruleId: 'text/diff',
          explanation: 'Text value changed',
        ),
      ),
    );
  }

  for (var i = 0; i < addedCellCount; i++, rowNum++) {
    cells.add(
      CellDifference(
        id: 'add-$i',
        rowA: 'r$rowNum',
        rowB: 'r$rowNum',
        mapping: const FieldMapping('budget', 'budget'),
        a: const SourceCell(CellKind.missing, rawLexeme: ''),
        b: SourceCell(CellKind.number, rawLexeme: '${5000 + i}'),
        locationA: '$sheetName!R$rowNum/budget',
        locationB: '$sheetName!R$rowNum/budget',
        decision: const ComparisonDecision(
          status: DecisionStatus.different,
          ruleId: 'presence/added',
          explanation: 'Value added in B',
        ),
      ),
    );
  }

  for (var i = 0; i < removedCellCount; i++, rowNum++) {
    cells.add(
      CellDifference(
        id: 'rem-$i',
        rowA: 'r$rowNum',
        rowB: 'r$rowNum',
        mapping: const FieldMapping('budget', 'budget'),
        a: SourceCell(CellKind.number, rawLexeme: '${9000 + i}'),
        b: const SourceCell(CellKind.text, rawLexeme: '   '),
        locationA: '$sheetName!R$rowNum/budget',
        locationB: '$sheetName!R$rowNum/budget',
        decision: const ComparisonDecision(
          status: DecisionStatus.different,
          ruleId: 'presence/removed',
          explanation: 'Value removed in B',
        ),
      ),
    );
  }

  for (var i = 0; i < unresolvedCellCount; i++, rowNum++) {
    cells.add(
      CellDifference(
        id: 'unres-$i',
        rowA: 'r$rowNum',
        rowB: 'r$rowNum',
        mapping: const FieldMapping('budget', 'budget'),
        a: SourceCell(CellKind.text, rawLexeme: 'ambig_$i'),
        b: SourceCell(CellKind.number, rawLexeme: '$i'),
        locationA: '$sheetName!R$rowNum/budget',
        locationB: '$sheetName!R$rowNum/budget',
        decision: const ComparisonDecision(
          status: DecisionStatus.unresolved,
          ruleId: 'type/mismatch',
          explanation: 'Type mismatch needs review',
        ),
      ),
    );
  }

  for (var i = 0; i < equivalentCellCount; i++, rowNum++) {
    cells.add(
      CellDifference(
        id: 'eq-$i',
        rowA: 'r$rowNum',
        rowB: 'r$rowNum',
        mapping: const FieldMapping('budget', 'budget'),
        a: SourceCell(CellKind.text, rawLexeme: '$i.00'),
        b: SourceCell(CellKind.text, rawLexeme: '$i'),
        locationA: '$sheetName!R$rowNum/budget',
        locationB: '$sheetName!R$rowNum/budget',
        decision: const ComparisonDecision(
          status: DecisionStatus.equivalent,
          ruleId: 'numeric/equivalent',
        ),
      ),
    );
  }

  for (var i = 0; i < exactCellCount; i++, rowNum++) {
    cells.add(
      CellDifference(
        id: 'exact-$i',
        rowA: 'r$rowNum',
        rowB: 'r$rowNum',
        mapping: const FieldMapping('id', 'id'),
        a: SourceCell(CellKind.text, rawLexeme: 'ID_$i'),
        b: SourceCell(CellKind.text, rawLexeme: 'ID_$i'),
        locationA: '$sheetName!R$rowNum/id',
        locationB: '$sheetName!R$rowNum/id',
        decision: const ComparisonDecision(
          status: DecisionStatus.exact,
          ruleId: 'exact/match',
        ),
      ),
    );
  }

  final structural = <StructuralChange>[
    for (var i = 0; i < addedRows; i++)
      StructuralChange('ROW_ADDED', SourceSide.b, 'added-row-$i'),
    for (var i = 0; i < removedRows; i++)
      StructuralChange('ROW_REMOVED', SourceSide.a, 'removed-row-$i'),
  ];

  final unresolvedGroups = <RecordUnresolved>[
    for (var i = 0; i < unresolvedRecordGroups; i++)
      RecordUnresolved(
        'DUPLICATE_KEY_GROUP_$i',
        ['recA_${i}_1', 'recA_${i}_2'],
        ['recB_${i}_1'],
      ),
  ];

  return ComparisonResult(
    id: sessionId,
    plan: FrozenPlan('plan-$sessionId', 1, snapA, snapB, cfg),
    cells: cells,
    structural: structural,
    unresolvedRecords: unresolvedGroups,
    matchedRecords: cells.length,
    alignedRows: const [],
    durationMs: 85,
  );
}

Widget _wrapApp({
  required WorkflowController flow,
  Locale locale = const Locale('vi'),
}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('en'), Locale('vi')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: DytavaTheme.lightTheme,
    home: AnimatedBuilder(
      animation: flow,
      builder: (context, _) {
        return Scaffold(
          body: flow.screen == WorkflowScreen.detail
              ? DifferenceDetailScreenView(
                  flow: flow,
                  onSelectCellId: (id) {
                    flow.detailId = id;
                  },
                  onBackToResults: () => flow.navigate(WorkflowScreen.results),
                )
              : ResultsScreenView(
                  flow: flow,
                  resultViewTab: 0,
                  onResultViewTabChanged: (_) {},
                  onOpenDetail: (cellId) =>
                      flow.navigate(WorkflowScreen.detail, cellId: cellId),
                  onOpenExport: () {},
                ),
        );
      },
    ),
  );
}

Future<void> _settleDiskUi(
  WidgetTester tester,
  WorkflowController flow,
) async {
  await tester.pump();
  var idleStreak = 0;
  for (var i = 0; i < 200; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    if (flow.pendingDiskQueries == 0) {
      idleStreak++;
      if (idleStreak >= 2) break;
    } else {
      idleStreak = 0;
    }
  }
  await tester.pumpAndSettle();
}

Future<void> _tapChip(
  WidgetTester tester,
  WorkflowController flow,
  Key chipKey,
) async {
  final finder = find.byKey(chipKey);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await _settleDiskUi(tester, flow);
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
    await ComparisonDatabase.instance.clearAll();
  });

  testWidgets(
    'UI-009: Results Overview strictly separates cell values, structural rows, and unresolved record groups',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final flow = createMobileWorkflow();
      addTearDown(flow.dispose);

      // 10,000 compared cells: 9,876 matched (9,800 exact + 76 equivalent) + 124 different (80 mod + 30 add + 14 rem)
      // Plus 12 added rows, 4 removed rows, and 3 unresolved record groups.
      final result = _buildMixedDataset(
        sessionId: 'ui-009-wireframe',
        modifiedCount: 80,
        addedCellCount: 30,
        removedCellCount: 14,
        unresolvedCellCount: 0,
        equivalentCellCount: 76,
        exactCellCount: 9800,
        addedRows: 12,
        removedRows: 4,
        unresolvedRecordGroups: 3,
      );
      flow.result = result;
      flow.validity = ResultValidity.current;
      flow.jobState = JobState.completed;
      flow.screen = WorkflowScreen.results;

      await tester.pumpWidget(_wrapApp(flow: flow, locale: const Locale('vi')));
      await tester.pumpAndSettle();

      // 1. Cell Value Comparison section (strictly cells: 10.000 compared, 124 different, 98,76% match rate)
      expect(find.text('ĐỐI CHIẾU GIÁ TRỊ Ô'), findsOneWidget);
      expect(find.text('98,76%'), findsOneWidget);
      expect(find.text('Tỷ lệ ô trùng khớp'), findsOneWidget);
      expect(find.text('Ô đã đối chiếu'), findsOneWidget);
      expect(find.text('10.000'), findsOneWidget);
      expect(find.text('Ô sai khác'), findsOneWidget);
      expect(find.text('124'), findsOneWidget);
      // Never conflated with 12 + 4 structural rows (140):
      expect(find.text('140'), findsNothing);

      // Filter chips strictly reflect cell counts (Added = 30 cells, not 30 + 12 = 42)
      expect(find.text('Thêm mới 30'), findsOneWidget);
      expect(find.text('Thêm mới 42'), findsNothing);
      expect(find.text('Đã xóa 14'), findsOneWidget);
      expect(find.text('Đã xóa 18'), findsNothing);

      // 2. Compact secondary strip (12 rows added, 4 rows removed, 3 unresolved record groups)
      expect(find.byKey(const ValueKey('overview-compact-secondary-strip')), findsOneWidget);
      expect(find.text('Dòng thêm'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('Dòng xóa'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);

      // 3. Unresolved record groups pill (not mixed with cells)
      expect(find.text('Chưa xác định'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
    },
  );

  testWidgets(
    'UI-008: Restoring large session with bounded in-memory cells filters Modified, Added, and Removed accurately from SQLite',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final flow = createMobileWorkflow();
      addTearDown(flow.dispose);

      // 260 total cells: 90 modified, 65 added, 35 removed, 10 unresolved, 20 equivalent, 40 exact
      final dataset = _buildMixedDataset(
        sessionId: 'ui-008-disk-session',
        modifiedCount: 90,
        addedCellCount: 65,
        removedCellCount: 35,
        unresolvedCellCount: 10,
        equivalentCellCount: 20,
        exactCellCount: 40,
      );

      await tester.runAsync(() async {
        await ComparisonDatabase.instance.saveSession(
          result: dataset,
          labelA: 'Timeline_v1.xlsx',
          labelB: 'Timeline_v2.xlsx',
          formatA: SourceFormat.xlsx,
          formatB: SourceFormat.xlsx,
          config: dataset.plan.config,
        );
        // Restore with only 15 cells in RAM so filtering & pagination MUST hit SQLite!
        final ok = await flow.restoreSavedSession(
          'ui-008-disk-session',
          maxInMemoryCells: 15,
        );
        expect(ok, isTrue);
      });

      expect(flow.result!.cells.length, 15);
      expect(flow.isPartiallyLoadedDiskSession, isTrue);

      await tester.pumpWidget(_wrapApp(flow: flow, locale: const Locale('en')));
      await tester.pumpAndSettle();

      // Overview must reflect full SQLite counts (260 compared, 190 different), not the 15 in-memory prefix
      expect(find.text('260'), findsOneWidget);
      expect(find.text('190'), findsOneWidget);
      expect(find.text('Modified 90'), findsOneWidget);
      expect(find.text('Added 65'), findsOneWidget);
      expect(find.text('Deleted 35'), findsOneWidget);

      // 1. Filter by Added (65 added cells in SQLite, none of which were in the first 15 RAM cells!)
      await _tapChip(tester, flow, const ValueKey('results-filter-added'));

      expect(find.byKey(const ValueKey('change-add-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('change-mod-0')), findsNothing);
      expect(find.byKey(const ValueKey('change-rem-0')), findsNothing);
      // Verify every cached disk cell in state is strictly Added (a empty, b non-empty)
      expect(flow.resultsViewState.cachedDiskTotalCount, 65);
      expect(flow.resultsViewState.cachedDiskCells.length, 50);
      expect(
        flow.resultsViewState.cachedDiskCells.every(
          (c) =>
              ResultQueryRepository.classifyCell(c) ==
              DiskCellCategoryFilter.added,
        ),
        isTrue,
      );

      // 2. Filter by Removed / Deleted (35 removed cells in SQLite)
      await _tapChip(tester, flow, const ValueKey('results-filter-removed'));

      expect(find.byKey(const ValueKey('change-rem-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('change-add-0')), findsNothing);
      expect(find.byKey(const ValueKey('change-mod-0')), findsNothing);
      expect(flow.resultsViewState.cachedDiskTotalCount, 35);
      expect(flow.resultsViewState.cachedDiskCells.length, 35);
      expect(
        flow.resultsViewState.cachedDiskCells.every(
          (c) =>
              ResultQueryRepository.classifyCell(c) ==
              DiskCellCategoryFilter.removed,
        ),
        isTrue,
      );

      // 3. Filter by Modified (90 modified cells in SQLite)
      await _tapChip(tester, flow, const ValueKey('results-filter-modified'));

      expect(find.byKey(const ValueKey('change-mod-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('change-add-0')), findsNothing);
      expect(find.byKey(const ValueKey('change-rem-0')), findsNothing);
      expect(flow.resultsViewState.cachedDiskTotalCount, 90);
      expect(flow.resultsViewState.cachedDiskCells.length, 50);
      expect(
        flow.resultsViewState.cachedDiskCells.every(
          (c) =>
              ResultQueryRepository.classifyCell(c) ==
              DiskCellCategoryFilter.modified,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'UI-007: Lazy SliverList handles 7,866 diffs in SQLite batches, supports multi-facet search, and preserves filter & scroll position from Detail view',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final flow = createMobileWorkflow();
      addTearDown(flow.dispose);

      // Simulate Research Timeline scale: 7,866 cell differences (7,000 mod + 500 add + 366 rem)
      final largeTimeline = _buildMixedDataset(
        sessionId: 'research-timeline-7866',
        modifiedCount: 7000,
        addedCellCount: 500,
        removedCellCount: 366,
        unresolvedCellCount: 0,
        equivalentCellCount: 0,
        exactCellCount: 134,
        sheetName: 'ResearchSheet',
      );

      await tester.runAsync(() async {
        // UI-007 searches raw cell values ('Milestone_Target_75') on an opt-in persisted session
        await ComparisonDatabase.instance.saveSession(
          result: largeTimeline,
          labelA: 'Research_Timeline_v1.xlsx',
          labelB: 'Research_Timeline_v2.xlsx',
          formatA: SourceFormat.xlsx,
          formatB: SourceFormat.xlsx,
          config: largeTimeline.plan.config,
          persistRawOverride: true,
        );
        await flow.restoreSavedSession(
          'research-timeline-7866',
          maxInMemoryCells: 25,
        );
      });

      await tester.pumpWidget(_wrapApp(flow: flow, locale: const Locale('vi')));
      await tester.pumpAndSettle();

      // 1. Lazy rendering verification: out of 7,866 diffs (batch 1 = 50 loaded),
      // SliverList.builder only inflates the small viewport slice (< 20 card widgets in tree!)
      expect(flow.resultsViewState.cachedDiskCells.length, 50);
      expect(flow.resultsViewState.cachedDiskTotalCount, 7866);
      final inflatedCards = tester
          .widgetList(find.byType(InkWell))
          .length;
      expect(inflatedCards, lessThan(40));

      // 2. Open search modal via icon button and search across SQLite by cell address
      await tester.tap(find.byKey(const ValueKey('results-search-button')));
      await tester.pumpAndSettle();
      final searchField = find.byKey(const ValueKey('results-search-field'));
      await tester.enterText(searchField, 'ResearchSheet · B77');
      await _settleDiskUi(tester, flow);

      expect(flow.resultsViewState.cachedDiskTotalCount, 1);
      expect(
        flow.resultsViewState.cachedDiskCells.single.b.rawLexeme,
        'Milestone_Target_75',
      );
      expect(find.byKey(const ValueKey('change-mod-75')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('change-mod-75')),
          matching: find.text('ResearchSheet · B77'),
        ),
        findsOneWidget,
      );

      // Search by value ('5002' -> added cell add-2)
      await tester.enterText(searchField, '5002');
      await _settleDiskUi(tester, flow);
      expect(find.byKey(const ValueKey('change-add-2')), findsOneWidget);

      // Search by diff type ('Đã xóa' -> matches 366 removed cells)
      await tester.enterText(searchField, 'Đã xóa');
      await _settleDiskUi(tester, flow);
      expect(flow.resultsViewState.cachedDiskTotalCount, 366);

      // Close modal and clear search via active query chip
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('results-search-clear')));
      await _settleDiskUi(tester, flow);
      expect(flow.resultsViewState.cachedDiskTotalCount, 7866);

      // 3. Select 'Modified' filter, verify quick-scroll-top appears only after scrolling,
      // paginate to Page 3 (items 50..74) to load SQLite Batch 2 (50 -> 100 items),
      // open Detail view on item mod-55, and return!
      await _tapChip(tester, flow, const ValueKey('results-filter-modified'));
      expect(flow.resultsViewState.filter, ResultsChangeFilter.modified);
      expect(flow.resultsViewState.cachedDiskCells.length, 50);
      expect(find.byKey(const ValueKey('results-quick-scroll-top')), findsNothing);

      final scrollableFinder = find
          .descendant(
            of: find.byKey(const ValueKey('results-lazy-scroll-view')),
            matching: find.byType(Scrollable),
          )
          .first;

      // Navigate to Page 2 (items 25..49) then Page 3 (items 50..74) using pagination controls
      for (var p = 0; p < 2; p++) {
        for (var s = 0; s < 20; s++) {
          if (find.byKey(const ValueKey('results-page-next')).evaluate().isNotEmpty) {
            break;
          }
          await tester.drag(
            find.byKey(const ValueKey('results-lazy-scroll-view')),
            const Offset(0, -600),
          );
          await _settleDiskUi(tester, flow);
        }
        await tester.ensureVisible(find.byKey(const ValueKey('results-page-next')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('results-page-next')));
        await _settleDiskUi(tester, flow);
      }

      expect(flow.resultsViewState.currentPage, 2);
      expect(flow.resultsViewState.cachedDiskCells.length, greaterThanOrEqualTo(100));

      // Scroll down on Page 3 until 'change-mod-55' is visible and quick-scroll-top appears
      for (var step = 0; step < 15; step++) {
        if (find.byKey(const ValueKey('change-mod-55')).evaluate().isNotEmpty) {
          break;
        }
        await tester.drag(
          find.byKey(const ValueKey('results-lazy-scroll-view')),
          const Offset(0, -400),
        );
        await _settleDiskUi(tester, flow);
      }
      expect(find.byKey(const ValueKey('change-mod-55')), findsOneWidget);
      expect(find.byKey(const ValueKey('results-quick-scroll-top')), findsOneWidget);

      final scrollStateBefore = tester.state<ScrollableState>(scrollableFinder);
      final savedOffsetBeforeDetail = scrollStateBefore.position.pixels;
      expect(savedOffsetBeforeDetail, greaterThan(220));

      // Tap mod-55 to navigate to DifferenceDetailScreenView (unmounting ResultsScreenView)
      await tester.tap(find.byKey(const ValueKey('change-mod-55')));
      await tester.pumpAndSettle();
      expect(flow.screen, WorkflowScreen.detail);
      expect(find.text('NewTask_55'), findsWidgets);

      // Navigate back to ResultsScreenView
      await tester.tap(find.text('Quay lại danh sách sai khác'));
      await tester.pumpAndSettle();
      expect(flow.screen, WorkflowScreen.results);

      // Verify filter, page, scroll offset, and visible card mod-55 are preserved!
      expect(flow.resultsViewState.filter, ResultsChangeFilter.modified);
      expect(flow.resultsViewState.currentPage, 2);
      final scrollStateAfter = tester.state<ScrollableState>(scrollableFinder);
      expect(
        scrollStateAfter.position.pixels,
        closeTo(savedOffsetBeforeDetail, 1.0),
      );
      expect(find.byKey(const ValueKey('change-mod-55')), findsOneWidget);
    },
  );
}
