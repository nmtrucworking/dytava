import 'dart:io';

import 'package:dytava/app/workflow_composition.dart';
import 'package:dytava/application/workflow_controller.dart';
import 'package:dytava/design_system/design_system.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/features/diagnostics/compare_demo_page.dart';
import 'package:dytava/features/history/presentation/session_history_view.dart';
import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:dytava/l10n/app_localizations.dart';
import 'package:dytava/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _drainSqlite(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

Future<void> _prepareDemoSources(WorkflowController flow) async {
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await ComparisonDatabase.instance.close();
    ComparisonDatabase.instance.themeMode = 'system';
    await ComparisonDatabase.instance.init(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
    await ComparisonDatabase.instance.clearAll();
    await ComparisonDatabase.instance.saveThemePreference('system');
  });

  tearDown(() async {
    await ComparisonDatabase.instance.saveThemePreference('system');
    await ComparisonDatabase.instance.clearAll();
    await ComparisonDatabase.instance.close();
    ComparisonDatabase.instance.themeMode = 'system';
  });

  group('DytavaTheme & DytavaPalette Dark Mode Contract', () {
    test('darkTheme is a genuine Material 3 dark theme distinct from lightTheme', () {
      final light = DytavaTheme.lightTheme;
      final dark = DytavaTheme.darkTheme;

      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      expect(dark.useMaterial3, isTrue);
      expect(dark.scaffoldBackgroundColor, DytavaColors.darkBackground);
      expect(dark.colorScheme.brightness, Brightness.dark);
      expect(dark.colorScheme.surface, DytavaColors.darkSurface);
      expect(dark.colorScheme.onSurface, DytavaColors.darkTextPrimary);

      final lightPalette = light.extension<DytavaPalette>();
      final darkPalette = dark.extension<DytavaPalette>();
      expect(lightPalette, isNotNull);
      expect(darkPalette, isNotNull);
      expect(lightPalette!.isDark, isFalse);
      expect(darkPalette!.isDark, isTrue);
      expect(darkPalette.background, DytavaColors.darkBackground);
      expect(darkPalette.surface, DytavaColors.darkSurface);
      expect(darkPalette.surfaceElevated, DytavaColors.darkSurfaceElevated);
    });

    test('dark palette maintains accessible foreground-over-surface luminance contrast', () {
      const dark = DytavaPalette.dark;

      expect(
        dark.textPrimary.computeLuminance(),
        greaterThan(dark.surface.computeLuminance() + 0.5),
      );
      expect(
        dark.textSecondary.computeLuminance(),
        greaterThan(dark.background.computeLuminance() + 0.2),
      );
      expect(
        dark.added.computeLuminance(),
        greaterThan(dark.addedBg.computeLuminance()),
      );
      expect(
        dark.removed.computeLuminance(),
        greaterThan(dark.removedBg.computeLuminance()),
      );
      expect(
        dark.modified.computeLuminance(),
        greaterThan(dark.modifiedBg.computeLuminance()),
      );
    });

    test('DytavaPalette copyWith and lerp interpolate smoothly between light and dark', () {
      final mid = DytavaPalette.light.lerp(DytavaPalette.dark, 0.5);
      expect(mid.isDark, isTrue);
      expect(mid.background, isNot(equals(DytavaPalette.light.background)));
      expect(mid.background, isNot(equals(DytavaPalette.dark.background)));

      final copied = DytavaPalette.dark.copyWith(
        primaryAccent: const Color(0xFF10B981),
      );
      expect(copied.isDark, isTrue);
      expect(copied.primaryAccent, const Color(0xFF10B981));
      expect(copied.surface, DytavaPalette.dark.surface);
    });

    test('AppLocalizations provides bilingual Appearance / Theme labels', () {
      final en = AppLocalizations(const Locale('en'));
      final vi = AppLocalizations(const Locale('vi'));

      expect(en.sectionAppearance, 'APPEARANCE');
      expect(en.themeTitle, 'Appearance');
      expect(en.themeSystem, 'System');
      expect(en.themeLight, 'Light');
      expect(en.themeDark, 'Dark');

      expect(vi.sectionAppearance, 'GIAO DIỆN');
      expect(vi.themeTitle, 'Chế độ hiển thị');
      expect(vi.themeSystem, 'Hệ thống');
      expect(vi.themeLight, 'Sáng');
      expect(vi.themeDark, 'Tối');
    });
  });

  group('ThemeMode State & SQLite Persistence', () {
    test('WorkflowController persists and reloads ThemeMode across SQLite restarts', () async {
      final tempDir = await Directory.systemTemp.createTemp('dytava_theme_test_');
      addTearDown(() async {
        await ComparisonDatabase.instance.close();
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final dbFile = p.join(tempDir.path, 'theme_prefs.db');
      await ComparisonDatabase.instance.close();
      await ComparisonDatabase.instance.init(
        customPath: dbFile,
        customFactory: databaseFactoryFfi,
      );

      final flow1 = createDemoWorkflow();
      addTearDown(flow1.dispose);
      expect(flow1.themeMode, ThemeMode.system);

      await flow1.setThemeMode(ThemeMode.dark);
      expect(flow1.themeMode, ThemeMode.dark);
      expect(ComparisonDatabase.instance.themeMode, 'dark');

      // Simulate cold app restart by closing and reopening the SQLite file
      await ComparisonDatabase.instance.close();
      ComparisonDatabase.instance.themeMode = 'system';
      await ComparisonDatabase.instance.init(
        customPath: dbFile,
        customFactory: databaseFactoryFfi,
      );

      final flow2 = createDemoWorkflow();
      addTearDown(flow2.dispose);
      await flow2.loadLastSavedSession();
      expect(flow2.themeMode, ThemeMode.dark);

      // Toggle dark -> light -> dark
      await flow2.toggleDarkMode(platformBrightness: Brightness.light);
      expect(flow2.themeMode, ThemeMode.light);
      await flow2.toggleDarkMode(platformBrightness: Brightness.light);
      expect(flow2.themeMode, ThemeMode.dark);
    });
  });

  group('Dark Mode Widget & End-to-End UI Tests', () {
    testWidgets('Follows OS dark brightness in ThemeMode.system and switches via App Settings', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Simulate OS Dark Mode while app is on ThemeMode.system
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final flow = createDemoWorkflow();
      addTearDown(flow.dispose);

      await tester.pumpWidget(ExcelCompareApp(controller: flow));
      await tester.pumpAndSettle();

      Scaffold scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, DytavaColors.darkBackground);

      AnnotatedRegion<SystemUiOverlayStyle> region = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
          );
      expect(region.value.statusBarIconBrightness, Brightness.light);

      // Open App Settings and switch explicitly to Light Mode
      await tester.tap(find.byTooltip('Comparison settings'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('settings-appearance-card')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings-appearance-card')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-theme-light')));
      await tester.pumpAndSettle();

      expect(flow.themeMode, ThemeMode.light);
      scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, DytavaColors.background);

      region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
      );
      expect(region.value.statusBarIconBrightness, Brightness.dark);

      // Switch explicitly to Dark Mode even if OS switches back to Light
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.tap(find.byKey(const ValueKey('settings-theme-dark')));
      await tester.pumpAndSettle();

      expect(flow.themeMode, ThemeMode.dark);
      scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, DytavaColors.darkBackground);

      // Switch to Vietnamese and verify localized Appearance labels
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings-language-vi')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-language-vi')));
      await tester.pumpAndSettle();
      expect(find.text('GIAO DIỆN'), findsOneWidget);
      expect(find.text('Hệ thống'), findsOneWidget);
      expect(find.text('Sáng'), findsOneWidget);
      expect(find.text('Tối'), findsOneWidget);

      // Tap System (Hệ thống) while OS is Light -> returns to Light Mode
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings-theme-system')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-theme-system')));
      await tester.pumpAndSettle();
      expect(flow.themeMode, ThemeMode.system);
      scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, DytavaColors.background);

      // Drain background SQLite preference writes inside runAsync + pump
      await _drainSqlite(tester);
    });

    testWidgets('Renders full workflow, results, detail, export, and history cleanly in Dark Mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final flow = createDemoWorkflow();
      addTearDown(flow.dispose);
      await tester.runAsync(() => flow.setThemeMode(ThemeMode.dark));
      await _drainSqlite(tester);

      await tester.pumpWidget(ExcelCompareApp(controller: flow));
      await tester.pumpAndSettle();

      // 1. Home screen in Dark Mode
      final BuildContext homeCtx = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(homeCtx).brightness, Brightness.dark);
      expect(homeCtx.dytavaColors.isDark, isTrue);

      // 2. Navigate to Source Selection & open Matching Settings bottom sheet
      await tester.tap(find.byTooltip('Compare files'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => _prepareDemoSources(flow));
      await tester.pumpAndSettle();

      expect(find.text('Matching settings'), findsOneWidget);
      await tester.tap(find.text('Matching settings'));
      await tester.pumpAndSettle();
      expect(find.text('Auto match'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // 3. Run comparison and verify Results List + Table View in Dark Mode
      await _tapText(tester, 'Compare files');
      await _drainSqlite(tester);
      await tester.pumpAndSettle();
      expect(flow.screen, WorkflowScreen.results);
      expect(find.text('RESULTS READY'), findsOneWidget);

      // Toggle Table View -> List View
      await _tapText(tester, 'Table view ›');
      expect(find.text('List view ›'), findsOneWidget);
      await _tapText(tester, 'List view ›');

      // 4. Open Difference Detail + Comparison Details sheet in Dark Mode
      final firstDiffId = flow.selectedCells.first.id;
      flow.navigate(WorkflowScreen.detail, cellId: firstDiffId);
      await tester.pumpAndSettle();
      expect(flow.screen, WorkflowScreen.detail);
      expect(find.text('Comparison details'), findsOneWidget);

      await tester.ensureVisible(find.text('Comparison details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Comparison details'));
      await tester.pumpAndSettle();
      expect(find.text('Rule reference'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // 5. Navigate to Export & History views in Dark Mode
      flow.navigate(WorkflowScreen.export);
      await tester.pumpAndSettle();
      expect(find.text('CSV'), findsWidgets);

      await tester.pumpWidget(
        MaterialApp(
          theme: DytavaTheme.lightTheme,
          darkTheme: DytavaTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: WorkflowSessionHistoryView(
              flow: flow,
              onOpenResults: () {},
            ),
          ),
        ),
      );
      await _drainSqlite(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Design system widgets and CompareDemoPage render in Dark Mode without hardcoded light text crashes', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: DytavaTheme.lightTheme,
          darkTheme: DytavaTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const ComparisonRail(
                    sessionTitle: 'DARK SESSION',
                    statusLabel: 'Ready',
                    sourceA: RailStreamData(
                      sideTag: 'A',
                      title: 'budget-2025.xlsx',
                      subtitle: '120 rows',
                      format: 'xlsx',
                      status: RailNodeStatus.ready,
                    ),
                    sourceB: RailStreamData(
                      sideTag: 'B',
                      title: 'budget-2026.xlsx',
                      subtitle: '124 rows',
                      format: 'xlsx',
                      status: RailNodeStatus.ready,
                    ),
                  ),
                  DifferenceFingerprint.fromCounts(
                    exactCount: 90,
                    equivalentCount: 5,
                    differentCount: 4,
                    unresolvedCount: 1,
                  ),
                  const FocusDiffCard(
                    fieldName: 'Amount',
                    rowIdentifier: 'Row 4',
                    statusText: 'DIFFERENT',
                    statusColor: DytavaColors.darkRemoved,
                    rawA: '100',
                    rawB: '125',
                    currentIndex: 1,
                    totalDiffs: 4,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ctx = tester.element(find.text('DARK SESSION'));
      expect(ctx.isDarkMode, isTrue);
      expect(DefaultTextStyle.of(ctx).style.color, DytavaColors.darkTextPrimary);

      await tester.pumpWidget(
        MaterialApp(
          theme: DytavaTheme.lightTheme,
          darkTheme: DytavaTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const CompareDemoPage(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CompareDemoPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
