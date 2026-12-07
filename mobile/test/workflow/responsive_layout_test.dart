import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dytava/app/workflow_composition.dart';
import 'package:dytava/application/workflow_controller.dart';
import 'package:dytava/design_system/design_system.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/features/settings/presentation/settings_bottom_sheets.dart';
import 'package:dytava/features/workflow/screens/launch_screen.dart';
import 'package:dytava/features/workflow/workflow_page.dart';
import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:dytava/infrastructure/file_upload_service.dart';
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
  ThemeData? theme,
  EdgeInsets? viewInsets,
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
    theme: theme ?? DytavaTheme.lightTheme,
    builder: (context, c) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
        viewInsets: viewInsets,
      ),
      child: c!,
    ),
    home: child,
  );
}

double _relativeLuminance(Color c) {
  double chan(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * chan(c.r) + 0.7152 * chan(c.g) + 0.0722 * chan(c.b);
}

double _contrastRatio(Color fg, Color bg) {
  final l1 = _relativeLuminance(fg);
  final l2 = _relativeLuminance(bg);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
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

  final viewports = <_ViewportCase>[
    const _ViewportCase('320x568_compact', Size(320, 568)),
    const _ViewportCase('360x640_android', Size(360, 640)),
    const _ViewportCase('390x844_phone', Size(390, 844)),
    const _ViewportCase('844x390_landscape', Size(844, 390)),
    const _ViewportCase('768x1024_tablet', Size(768, 1024)),
    const _ViewportCase('1024x768_tablet_landscape', Size(1024, 768)),
    const _ViewportCase('360x640_font1.5', Size(360, 640), textScale: 1.5),
    const _ViewportCase('390x844_font2.0', Size(390, 844), textScale: 2.0),
  ];

  testWidgets('All workflow screens and modals render without overflow across mobile sizes', (
    tester,
  ) async {
    final errors = <String>[];
    final oldHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details.exceptionAsString().split('\n').first);
    };
    try {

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
    } finally {
      FlutterError.onError = oldHandler;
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

  testWidgets(
    'QA-10: 2.0x text scaling, Dark/Light WCAG contrast, 16-column wide table, empty states, and keyboard overlap render without overflow',
    (tester) async {
      // 1. WCAG AA Contrast verification across Light & Dark palettes
      for (final palette in [DytavaPalette.light, DytavaPalette.dark]) {
        expect(
          _contrastRatio(palette.textPrimary, palette.background),
          greaterThanOrEqualTo(7.0),
        );
        expect(
          _contrastRatio(palette.textPrimary, palette.surface),
          greaterThanOrEqualTo(7.0),
        );
        expect(
          _contrastRatio(palette.textSecondary, palette.surface),
          greaterThanOrEqualTo(4.5),
        );
      }

      final errors = <String>[];
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details.toString());
      };
      try {

      Future<void> settle() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
      }

      // 2. Empty states (Home with 0 sessions & Sources with 0 selected files) at 2.0x text scale + keyboard inset
      final emptyFlow = createMobileWorkflow();
      addTearDown(emptyFlow.dispose);
      await tester.runAsync(emptyFlow.loadLastSavedSession);
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final theme in [DytavaTheme.lightTheme, DytavaTheme.darkTheme]) {
        emptyFlow.navigate(WorkflowScreen.home);
        await tester.pumpWidget(
          _wrapApp(
            WorkflowPage(controller: emptyFlow),
            textScale: 2.0,
            theme: theme,
            viewInsets: const EdgeInsets.only(bottom: 280),
          ),
        );
        await settle();
        emptyFlow.navigate(WorkflowScreen.sources);
        await settle();
      }

      // 3. Wide 16-column table in Results (Cards + Table mode) across portrait, landscape, Dark mode, 2.0x text scale, and keyboard open
      final headers = [
        'Mã_định_danh',
        for (var i = 1; i <= 15; i++) 'Khoản_mục_tài_chính_$i',
      ];
      final csvABuffer = StringBuffer()..writeln(headers.join(','));
      final csvBBuffer = StringBuffer()..writeln(headers.join(','));
      for (var r = 1; r <= 8; r++) {
        csvABuffer.writeln([
          'SV${r.toString().padLeft(3, '0')}',
          for (var c = 1; c <= 15; c++) '${r * 100 + c}.50',
        ].join(','));
        csvBBuffer.writeln([
          'SV${r.toString().padLeft(3, '0')}',
          for (var c = 1; c <= 15; c++)
            c % 4 == 0 ? '${r * 100 + c + 9}.75' : '${r * 100 + c}.50',
        ].join(','));
      }

      final wideFlow = createMobileWorkflow();
      addTearDown(wideFlow.dispose);
      await tester.runAsync(() async {
        final upA = MobileFileUploadService.processFileBytes(
          side: SourceSide.a,
          fileName: 'wide_16cols_a.csv',
          bytes: Uint8List.fromList(utf8.encode(csvABuffer.toString())),
        );
        final upB = MobileFileUploadService.processFileBytes(
          side: SourceSide.b,
          fileName: 'wide_16cols_b.csv',
          bytes: Uint8List.fromList(utf8.encode(csvBBuffer.toString())),
        );
        await wideFlow.selectSource(
          SourceSide.a,
          upA.format,
          upA.privateRef,
          upA.fileName,
        );
        await wideFlow.selectSource(
          SourceSide.b,
          upB.format,
          upB.privateRef,
          upB.fileName,
        );
        await wideFlow.importSource(SourceSide.a);
        await wideFlow.importSource(SourceSide.b);
        wideFlow.analyzeAndPropose();
        wideFlow.applyProposal(run: false);
        wideFlow.configure(
          wideFlow.config.copyWith(
            mappingConfirmed: true,
            modeConfirmed: true,
            policyConfirmed: true,
            directionConfirmed: true,
          ),
        );
        await wideFlow.runComparison();
      });

      for (final size in const [Size(360, 640), Size(844, 390)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          _wrapApp(
            WorkflowPage(controller: wideFlow),
            textScale: 2.0,
            theme: DytavaTheme.darkTheme,
            viewInsets: const EdgeInsets.only(bottom: 220),
          ),
        );
        await settle();

        final tableToggle = find.text('Xem dạng bảng');
        if (tableToggle.evaluate().isNotEmpty) {
          await tester.ensureVisible(tableToggle.first);
          await settle();
          await tester.tap(tableToggle.first);
          await settle();
        }
      }

        await tester.pumpWidget(const SizedBox());
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump();
        }
      } finally {
        FlutterError.onError = oldHandler;
      }
      expect(
        errors,
        isEmpty,
        reason: 'Unexpected QA-10 layout/overflow errors:\n${errors.join("\n---\n")}',
      );
    },
  );
}
