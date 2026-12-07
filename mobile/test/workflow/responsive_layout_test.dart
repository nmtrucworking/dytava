import 'package:dytava/app/workflow_composition.dart';
import 'package:dytava/application/workflow_controller.dart';
import 'package:dytava/design_system/design_system.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/features/settings/presentation/settings_bottom_sheets.dart';
import 'package:dytava/features/workflow/screens/launch_screen.dart';
import 'package:dytava/features/workflow/workflow_page.dart';
import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:dytava/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart' hide ComparisonResult;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ViewportCase {
  final String name;
  final Size size;
  final double textScale;
  const _ViewportCase(this.name, this.size, {this.textScale = 1.0});
}

Future<void> _prepareDemoComparison(WorkflowController flow) async {
  for (final side in SourceSide.values) {
    await flow.selectSource(
      side,
      SourceFormat.csv,
      'fixture:${side.name}',
      'bang-du-lieu-so-sanh-${side.name}.csv',
    );
    await flow.importSource(side);
    final slot = flow.slot(side);
    if (slot.state == InputState.needsReview) {
      await flow.confirmImport(side, expectedBinding: slot.binding);
    }
  }
  flow.analyzeAndPropose();
  flow.applyProposal(run: false);
  flow.configure(
    flow.config.copyWith(
      mappingConfirmed: true,
      modeConfirmed: true,
      policyConfirmed: true,
      directionConfirmed: true,
    ),
  );
  await flow.runComparison();
}

Widget _wrapApp(
  Widget child, {
  double textScale = 1.0,
  Locale locale = const Locale('vi'),
  bool disableAnimations = true,
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    theme: DytavaTheme.lightTheme,
    builder: (context, c) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
      ),
      child: c!,
    ),
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    await ComparisonDatabase.instance.init(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
  });

  const viewports = <_ViewportCase>[
    _ViewportCase('320x568_compact', Size(320, 568)),
    _ViewportCase('360x640_android', Size(360, 640)),
    _ViewportCase('390x844_phone', Size(390, 844)),
    _ViewportCase('844x390_landscape', Size(844, 390)),
    _ViewportCase('768x1024_tablet', Size(768, 1024)),
    _ViewportCase('1024x768_tablet_landscape', Size(1024, 768)),
    _ViewportCase('360x640_font1.5', Size(360, 640), textScale: 1.5),
  ];

  testWidgets('All workflow screens and modals render without overflow across mobile sizes', (
    tester,
  ) async {
    final errors = <String>[];
    final oldHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details.exceptionAsString().split('\n').first);
    };
    addTearDown(() => FlutterError.onError = oldHandler);

    final flow = createDemoWorkflow();
    addTearDown(flow.dispose);
    await tester.runAsync(() => _prepareDemoComparison(flow));

    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    for (final vp in viewports) {
      tester.view.physicalSize = vp.size;
      tester.view.devicePixelRatio = 1.0;

      // LaunchScreen (with animations active for one frame)
      await tester.pumpWidget(
        _wrapApp(
          const DytavaLaunchScreen(child: SizedBox()),
          textScale: vp.textScale,
          disableAnimations: false,
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));

      // Workflow screens
      await tester.pumpWidget(
        _wrapApp(WorkflowPage(controller: flow), textScale: vp.textScale),
      );
      await settle();

      for (final screen in const [
        WorkflowScreen.home,
        WorkflowScreen.sources,
        WorkflowScreen.preview,
        WorkflowScreen.mapping,
        WorkflowScreen.policy,
        WorkflowScreen.progress,
        WorkflowScreen.results,
        WorkflowScreen.detail,
        WorkflowScreen.export,
      ]) {
        if (screen == WorkflowScreen.detail &&
            flow.result != null &&
            flow.result!.cells.isNotEmpty) {
          flow.navigate(screen, cellId: flow.result!.cells.first.id);
        } else {
          flow.navigate(screen, side: SourceSide.a);
        }
        await settle();
      }

      // MatchingSettingsModal & ChooseWorkbookModal on Sources
      flow.navigate(WorkflowScreen.sources);
      await settle();
      final settingsCard = find.text('Cài đặt so khớp');
      if (settingsCard.evaluate().isNotEmpty) {
        await tester.ensureVisible(settingsCard.first);
        await settle();
        await tester.tap(settingsCard.first);
        await settle();
        Navigator.of(tester.element(find.byType(WorkflowPage))).maybePop();
        await settle();
      }

      final fileTile = find.textContaining('bang-du-lieu-so-sanh-a.csv');
      if (fileTile.evaluate().isNotEmpty) {
        await tester.ensureVisible(fileTile.first);
        await settle();
        await tester.tap(fileTile.first);
        await settle();
        Navigator.of(tester.element(find.byType(WorkflowPage))).maybePop();
        await settle();
      }

      // LocalStorageBottomSheet (previously overflowed horizontally on <= 360dp)
      final ctx = tester.element(find.byType(WorkflowPage));
      showLocalStorageBottomSheet(
        context: ctx,
        flow: flow,
        getStorageBytes: () => 1024,
        getActiveMemoryBytes: () => 2048,
        getSavedSessionCount: () => 2,
        onRefreshStorageInfo: () async {},
      );
      await settle();
      Navigator.of(ctx).maybePop();
      await settle();

      await tester.pumpWidget(const SizedBox());
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();

    expect(errors, isEmpty, reason: 'Unexpected layout/overflow errors: $errors');
  });

  testWidgets('SourceSelectionView adapts between stacked phone and side-by-side tablet', (
    tester,
  ) async {
    final flow = createDemoWorkflow();
    addTearDown(flow.dispose);
    await tester.runAsync(() => _prepareDemoComparison(flow));

    // Phone portrait: A above B
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrapApp(WorkflowPage(controller: flow)));
    flow.navigate(WorkflowScreen.sources);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final rectAPhone = tester.getRect(find.textContaining('bang-du-lieu-so-sanh-a.csv').first);
    final rectBPhone = tester.getRect(find.textContaining('bang-du-lieu-so-sanh-b.csv').first);
    expect(rectBPhone.top, greaterThan(rectAPhone.bottom));

    // Tablet: A and B side-by-side
    tester.view.physicalSize = const Size(768, 1024);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final rectATablet = tester.getRect(find.textContaining('bang-du-lieu-so-sanh-a.csv').first);
    final rectBTablet = tester.getRect(find.textContaining('bang-du-lieu-so-sanh-b.csv').first);
    expect((rectATablet.top - rectBTablet.top).abs(), lessThan(8.0));
    expect(rectBTablet.left, greaterThan(rectATablet.right));
  });
}
