import 'dart:convert';
import 'dart:io';

import 'package:dytava/domain/workflow.dart';
import 'package:dytava/domain/workbook_comparison.dart';
import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:dytava/infrastructure/file_upload_service.dart';
import 'package:dytava/infrastructure/mobile_comparison_port.dart';
import 'package:dytava/infrastructure/mobile_export_port.dart';
import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter_test/flutter_test.dart' hide ComparisonResult;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const root = '../test-results';
const reportPath = '$root/mobile-validation/actual.json';

ComparisonConfiguration configuration(
  InputSnapshot a,
  InputSnapshot b,
  bool trim,
) {
  final fields = {
    ...workbookTables(a).expand((s) => s.fields.map((f) => f.id)),
    ...workbookTables(b).expand((s) => s.fields.map((f) => f.id)),
  };
  return ComparisonConfiguration(
    mappings: [
      for (var i = 0; i < a.fields.length && i < b.fields.length; i++)
        FieldMapping(a.fields[i].id, b.fields[i].id),
    ],
    rules: {
      for (final field in fields)
        field: FieldRule(type: SemanticType.freeText, trim: trim),
    },
    mode: MatchingMode.positional,
    webPolicy: WebComparisonPolicy(
      trimText: trim,
      caseSensitiveText: true,
      treatOrdinalAsMetadata: false,
    ),
    mappingConfirmed: true,
    modeConfirmed: true,
    policyConfirmed: true,
    directionConfirmed: true,
  );
}

Map<String, Object?> cellJson(CellDifference c) => {
  'location_a': c.locationA,
  'location_b': c.locationB,
  'status': c.decision.status.name,
  'rule': c.decision.ruleId,
  'kind_a': c.a.kind.name,
  'kind_b': c.b.kind.name,
  'raw_a': c.a.rawLexeme,
  'raw_b': c.b.rawLexeme,
  if (c.a.imageDigest != null) 'image_digest_a': c.a.imageDigest,
  if (c.b.imageDigest != null) 'image_digest_b': c.b.imageDigest,
};

void main() {
  final imports = <Map<String, Object?>>[];
  final comparisons = <Map<String, Object?>>[];
  final files =
      Directory(root)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) {
            final name = f.uri.pathSegments.last;
            return name.toLowerCase().endsWith('.xlsx') &&
                !name.startsWith('~\$');
          })
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final store = ComparisonDatabase.instance;
  final reference =
      (jsonDecode(
                File(
                  '$root/mobile-validation/reference.json',
                ).readAsStringSync(),
              )
              as Map)['cases']
          as Map;
  setUpAll(() async {
    sqfliteFfiInit();
    await store.init(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
    store.autoSaveHistory = true;
  });
  tearDown(MobileFileUploadService.clear);
  tearDownAll(() async {
    await store.close();
    final output = File(reportPath)..parent.createSync(recursive: true);
    output.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'executed_at': DateTime.now().toUtc().toIso8601String(),
        'environment': Platform.operatingSystem,
        'dart': Platform.version,
        'peak_process_rss_bytes': ProcessInfo.maxRss,
        'scope':
            'Mobile parser + worker-isolate comparison + CSV/JSON export + SQLite round-trip; no device UI/OCR or PDF validation',
        'policy':
            'Original XLSX cell addresses, including headers; typed cached values; relative numeric tolerance 1e-12; case-sensitive text; explicit sheet mapping; image content compared separately.',
        'imports': imports,
        'comparisons': comparisons,
      }),
    );
  });

  Future<InputSnapshot> load(File file, SourceSide side) async {
    final info = MobileFileUploadService.processFileBytes(
      side: side,
      fileName: file.uri.pathSegments.last,
      bytes: await file.readAsBytes(),
    );
    return (await MobileFileUploadService.snapshotInBackground(
      info.privateRef,
      SourceArtifact(
        id: side.name,
        privateRef: info.privateRef,
        label: info.fileName,
        format: info.format,
      ),
      ImportBinding(side.name, 1, 1, 1),
    ))!;
  }

  Future<void> compare(
    String id,
    File left,
    File right, {
    bool trim = false,
    List<(String?, String?)>? sheetOverrides,
  }) async {
    final row = <String, Object?>{
      'id': id,
      'a': left.path.substring(root.length + 1),
      'b': right.path.substring(root.length + 1),
      'trim': trim,
      'comparison_scope': 'worksheet_cached_values',
    };
    comparisons.add(row);
    try {
      final importWatch = Stopwatch()..start();
      final a = await load(left, SourceSide.a),
          b = await load(right, SourceSide.b);
      row['import_ms'] = importWatch.elapsedMicroseconds / 1000;
      final config = configuration(a, b, trim);
      final overrides =
          sheetOverrides ??
          [
            for (final s in workbookTables(a))
              if (workbookTables(b).any((t) => t.sheetName == s.sheetName))
                (s.sheetName, s.sheetName),
          ];
      final plan = FrozenPlan(
        id,
        1,
        a,
        b,
        config,
        sheetOverrides: overrides,
        compareWorksheetCells: true,
      );
      final mapping = mapWorkbookSnapshots(a, b, overrides: overrides);
      row['mapping_complete'] = mapping.complete;
      final watch = Stopwatch()..start();
      final result = await MobileComparisonPort().compare(
        plan,
        Cancellation(),
        (_, _, _) {},
      );
      row['compare_ms'] = watch.elapsedMicroseconds / 1000;
      row['counts'] = {
        for (final s in DecisionStatus.values) s.name: result.count(s),
      };
      row['total_compared_cells'] = result.cells.length;
      row['warnings'] = result.warnings;
      row['sheets'] = [
        for (final sheet in result.sheetResults)
          {
            'a': sheet.sheetPair?.nameA,
            'b': sheet.sheetPair?.nameB,
            'counts': {
              for (final s in DecisionStatus.values) s.name: sheet.count(s),
            },
            'cells': [
              for (final c in sheet.cells)
                if (c.decision.status != DecisionStatus.exact) cellJson(c),
            ],
            'unpaired_rows': [
              for (final r in sheet.alignedRows)
                if (r.a == null || r.b == null)
                  {
                    'side': r.a == null ? 'b' : 'a',
                    'cells': [
                      for (final entry in (r.a ?? r.b)!.cells.entries)
                        {
                          'location': (r.a ?? r.b)!.locations[entry.key],
                          'kind': entry.value.kind.name,
                          'raw': entry.value.rawLexeme,
                        },
                    ],
                  },
            ],
            'structural': [
              for (final s in sheet.structural)
                {'kind': s.kind, 'record': s.recordId},
            ],
          },
      ];
      final jsonReport = renderMobileReport(
        result,
        const ExportRequest(
          ExportKind.jsonReport,
          ExportSelection.fullComparison,
        ),
      );
      expect(jsonDecode(jsonReport.previewText), isA<Map>());
      final csv = renderMobileReport(
        result,
        const ExportRequest(ExportKind.csvDiff, ExportSelection.fullComparison),
      );
      expect(csv.previewText, isNotEmpty);
      final dbWatch = Stopwatch()..start();
      await store.saveSession(
        result: result,
        labelA: left.uri.pathSegments.last,
        labelB: right.uri.pathSegments.last,
        formatA: SourceFormat.xlsx,
        formatB: SourceFormat.xlsx,
        config: config,
        autoPrune: false,
      );
      final restored = await store.loadSession(result.id);
      expect(restored, isNotNull);
      expect(restored!.cells.length, result.cells.length);
      for (final status in DecisionStatus.values) {
        expect(restored.count(status), result.count(status));
      }
      row['sqlite_roundtrip_ms'] = dbWatch.elapsedMicroseconds / 1000;
      row['pipeline_status'] = 'PASS';
      if (left.path == right.path) {
        expect(
          result.count(DecisionStatus.different),
          0,
          reason: 'Self comparison must not create differences',
        );
        expect(
          result.count(DecisionStatus.unresolved),
          0,
          reason: 'Self comparison contains unsupported content',
        );
      }
      final expected = reference[id] as Map?;
      if (expected != null) {
        final observed = <String>{};
        for (final sheet in result.sheetResults) {
          for (final cell in sheet.cells) {
            if (cell.decision.status != DecisionStatus.different ||
                cell.a.kind == CellKind.image ||
                cell.b.kind == CellKind.image) {
              continue;
            }
            final address = cell.locationA!.split('!').last;
            final kind = cell.a.kind == CellKind.missing
                ? 'added'
                : cell.b.kind == CellKind.missing
                ? 'deleted'
                : 'changed';
            observed.add(
              '${sheet.sheetPair!.nameA}|${sheet.sheetPair!.nameB}|$address|$kind',
            );
          }
        }
        expect(
          observed,
          (expected['changes'] as List).cast<String>().toSet(),
          reason: 'Match every reference cell address and change type',
        );
      }
      expect(restored.plan.compareWorksheetCells, isTrue);
      expect(
        restored.sheetResults
            .map((sheet) => sheet.plan.a.fields.map((f) => f.id).toList())
            .toList(),
        result.sheetResults
            .map((sheet) => sheet.plan.a.fields.map((f) => f.id).toList())
            .toList(),
      );
      row['status'] = 'PASS';
    } catch (error) {
      row['status'] = 'FAIL';
      row['error'] = error.toString();
      rethrow;
    } finally {
      await store.clearAll();
    }
  }

  for (final file in files) {
    final name = file.path.substring(root.length + 1);
    test('Import: $name', () async {
      final row = <String, Object?>{'file': name, 'bytes': file.lengthSync()};
      imports.add(row);
      final watch = Stopwatch()..start();
      try {
        final snapshot = await load(file, SourceSide.a);
        row['sheets'] = [
          for (final sheet in workbookTables(snapshot))
            {
              'name': sheet.sheetName,
              'columns': sheet.fields.length,
              'rows': sheet.records.length,
              'image_cells': sheet.records
                  .expand((r) => r.cells.values)
                  .where((c) => c.kind == CellKind.image)
                  .length,
              'unsupported_cells': sheet.records
                  .expand((r) => r.cells.values)
                  .where((c) => c.kind == CellKind.unsupported)
                  .length,
            },
        ];
        row['warnings'] = snapshot.warnings;
        expect(workbookTables(snapshot), isNotEmpty);
        row['status'] = 'PASS';
      } catch (error) {
        row['status'] = 'FAIL';
        row['error'] = error.toString();
        rethrow;
      } finally {
        row['import_ms'] = watch.elapsedMicroseconds / 1000;
      }
    });
    test(
      'Self compare, export and restore: $name',
      () => compare('SELF:$name', file, file),
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }
  File named(String suffix) =>
      files.singleWhere((f) => f.path.endsWith(suffix));
  void pair(
    String id,
    String left,
    String right, {
    bool trim = false,
    List<(String?, String?)>? overrides,
  }) {
    test(
      id,
      () => compare(
        id,
        named(left),
        named(right),
        trim: trim,
        sheetOverrides: overrides,
      ),
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }

  pair(
    'TC01 Event strict',
    '/Dytava_Event_Complex_7Sheets.xlsx',
    '/v2-Dytava_Event_Complex_7Sheets.xlsx',
  );
  pair(
    'TC01 Event trim',
    '/Dytava_Event_Complex_7Sheets.xlsx',
    '/v2-Dytava_Event_Complex_7Sheets.xlsx',
    trim: true,
  );
  pair(
    'TC02 Gantt',
    '/Gantt Chart v1.xlsx',
    '/Gantt Chart v2.xlsx',
    overrides: [
      ('Planned', 'Planned'),
      ('Executed', 'Executed'),
      ('sheet1', 'Important dates'),
      ('sheet4', 'Combined'),
    ],
  );
  pair(
    'Research V100 to V101',
    '/Research_Timeline_Planner_V100.xlsx',
    '/Research_Timeline_Planner_V101.xlsx',
  );
  pair(
    'Research V101 to v2',
    '/Research_Timeline_Planner_V101.xlsx',
    '/v2-Research_Timeline_Planner_V101.xlsx',
  );
}
