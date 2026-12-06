import 'package:dytava/application/workflow_controller.dart';
import 'package:dytava/design_system/design_system.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/features/history/presentation/recent_comparison_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SavedSessionSummary session({
  bool extended = false,
  Duration left = const Duration(hours: 5),
}) => SavedSessionSummary(
  sessionId: 'warning',
  labelA: 'Very long original workbook name.xlsx',
  labelB: 'Another long updated workbook name.xlsx',
  formatA: SourceFormat.xlsx,
  formatB: SourceFormat.xlsx,
  totalCells: 10,
  exactCount: 9,
  equivalentCount: 0,
  differentCount: 1,
  unresolvedCount: 0,
  matchedRecords: 10,
  durationMs: 10,
  createdAt: DateTime.now()
      .subtract(Duration(days: extended ? 11 : 7))
      .add(left),
  retentionExtended: extended,
);

void main() {
  tearDown(DytavaToast.dismiss);
  for (final scale in [1.0, 2.0]) {
    testWidgets('warning and extension fit 320dp at text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: SingleChildScrollView(
                child: RecentComparisonCard(
                  session: session(),
                  onTap: () {},
                  onDelete: () {},
                  onExtend: () async {
                    calls++;
                    return true;
                  },
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Deleting soon'), findsOneWidget);
      expect(find.text('Keep 4 more days'), findsOneWidget);
      await tester.tap(find.text('Keep 4 more days'));
      await tester.pump();
      expect(calls, 1);
      expect(tester.takeException(), isNull);
      DytavaToast.dismiss();
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'swipe left to right extends without opening or removing the record',
    (tester) async {
      var extended = 0;
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RecentComparisonCard(
              session: session(),
              onTap: () {
                opened++;
              },
              onExtend: () async {
                extended++;
                return true;
              },
            ),
          ),
        ),
      );
      await tester.drag(
        find.byType(RecentComparisonCard),
        const Offset(600, 0),
      );
      await tester.pumpAndSettle();
      expect(extended, 1);
      expect(opened, 0);
      expect(find.byType(RecentComparisonCard), findsOneWidget);
    },
  );

  testWidgets(
    'extended comparison still warns but offers no repeat extension',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RecentComparisonCard(
              session: session(extended: true),
              onTap: () {},
              onExtend: () async => true,
            ),
          ),
        ),
      );
      expect(find.textContaining('Deleting soon'), findsOneWidget);
      expect(find.byType(TextButton), findsNothing);
      expect(find.byType(Dismissible), findsNothing);
    },
  );
}
