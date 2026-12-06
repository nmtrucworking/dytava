import 'package:excelcompare_core/excelcompare_core.dart';

import '../domain/workflow.dart';

(int, int) _coordinates(String address) {
  final match = RegExp(r'^([A-Z]+)([0-9]+)$').firstMatch(address)!;
  var column = 0;
  for (final code in match[1]!.codeUnits) {
    column = column * 26 + code - 64;
  }
  return (int.parse(match[2]!), column);
}

/// XLSX positional comparisons use original cell coordinates, including header
/// cells and cached empty formula results. Sparse row indexes never shift.
ComparisonResult compareWorksheetCells(
  FrozenPlan plan,
  void Function(String, int, int?) progress,
) {
  final watch = Stopwatch()..start();
  final left = plan.a.worksheetCells ?? const <String, WorksheetCell>{};
  final right = plan.b.worksheetCells ?? const <String, WorksheetCell>{};
  final addresses = {...left.keys, ...right.keys}.toList()
    ..sort((a, b) {
      final ca = _coordinates(a), cb = _coordinates(b);
      final row = ca.$1.compareTo(cb.$1);
      return row == 0 ? ca.$2.compareTo(cb.$2) : row;
    });
  final cells = <CellDifference>[];
  final byRow = <int, List<CellDifference>>{};
  final fields = <String>{};
  const missing = SourceCell(CellKind.missing);
  FieldRule? ruleForColumn(int column) {
    final field = column <= plan.a.fields.length
        ? plan.a.fields[column - 1].id
        : null;
    return plan.config.rules[field];
  }

  for (final address in addresses) {
    final a = left[address], b = right[address];
    final position = _coordinates(address);
    final column = address.replaceAll(RegExp(r'[0-9]'), '');
    fields.add(column);
    final rule = ruleForColumn(position.$2);
    final decision = compareSpreadsheetValues(
      a?.value ?? missing,
      b?.value ?? missing,
      trimText: rule == null || rule.webAuto
          ? plan.config.webPolicy.trimText
          : rule.trim,
      caseSensitiveText: plan.config.webPolicy.caseSensitiveText,
      toleranceAbs: rule?.tolerance ?? '0',
    );
    final cell = CellDifference(
      id: '${plan.id}-cell-$address',
      rowA: '${plan.a.id}-r${position.$1}',
      rowB: '${plan.b.id}-r${position.$1}',
      mapping: FieldMapping(column, column),
      a: a?.display ?? missing,
      b: b?.display ?? missing,
      locationA: '${plan.a.sheetName ?? plan.b.sheetName}!$address',
      locationB: '${plan.b.sheetName ?? plan.a.sheetName}!$address',
      decision: decision,
    );
    cells.add(cell);
    byRow.putIfAbsent(position.$1, () => []).add(cell);
    if (cells.length % 250 == 0) {
      progress('So sánh giá trị ô', cells.length, addresses.length);
    }
  }
  final orderedFields = fields.toList()
    ..sort(
      (a, b) => _coordinates('${a}1').$2.compareTo(_coordinates('${b}1').$2),
    );
  InputSnapshot scoped(InputSnapshot original, bool sideA) => InputSnapshot(
    id: original.id,
    binding: original.binding,
    fields: [for (final field in orderedFields) TableField(field, field)],
    records: [
      for (final entry in byRow.entries)
        TableRecord(
          '${original.id}-r${entry.key}',
          entry.key - 1,
          {
            for (final cell in entry.value)
              if ((sideA ? cell.a : cell.b).kind != CellKind.missing)
                cell.mapping.fieldA: sideA ? cell.a : cell.b,
          },
          {
            for (final cell in entry.value)
              if ((sideA ? cell.a : cell.b).kind != CellKind.missing)
                cell.mapping.fieldA: (sideA ? cell.locationA : cell.locationB)!,
          },
        ),
    ],
    fullValidation: original.fullValidation,
    ocrReviewed: original.ocrReviewed,
    sheetName: original.sheetName,
    warnings: original.warnings,
    worksheetCells: original.worksheetCells,
  );
  final a = scoped(plan.a, true), b = scoped(plan.b, false);
  final configuration = plan.config.copyWith(
    mappings: [for (final field in orderedFields) FieldMapping(field, field)],
    rules: {
      for (final field in orderedFields)
        field:
            ruleForColumn(_coordinates('${field}1').$2) ??
            FieldRule(
              type: SemanticType.freeText,
              trim: plan.config.webPolicy.trimText,
            ),
    },
  );
  final rowCells = byRow.values.toList(growable: false);
  final aligned = <AlignedTableRow>[];
  final structural = <StructuralChange>[];
  Set<String> columns(Map<String, WorksheetCell> source) => {
    for (final address in source.keys) address.replaceAll(RegExp(r'[0-9]'), ''),
  };
  final columnsA = columns(left), columnsB = columns(right);
  final forward = plan.config.direction == ComparisonDirection.aToB;
  for (final column in columnsA.difference(columnsB)) {
    structural.add(
      StructuralChange(
        forward ? 'FIELD_REMOVED' : 'FIELD_ADDED',
        SourceSide.a,
        column,
      ),
    );
  }
  for (final column in columnsB.difference(columnsA)) {
    structural.add(
      StructuralChange(
        forward ? 'FIELD_ADDED' : 'FIELD_REMOVED',
        SourceSide.b,
        column,
      ),
    );
  }
  for (var i = 0; i < a.records.length; i++) {
    final hasA = a.records[i].cells.isNotEmpty,
        hasB = b.records[i].cells.isNotEmpty;
    aligned.add(
      AlignedTableRow(
        hasA ? a.records[i] : null,
        hasB ? b.records[i] : null,
        'So sánh theo địa chỉ ô gốc',
        rowCells[i],
      ),
    );
    if (hasA != hasB) {
      final added = plan.config.direction == ComparisonDirection.aToB
          ? hasB
          : hasA;
      structural.add(
        StructuralChange(
          added ? 'ROW_ADDED' : 'ROW_REMOVED',
          hasA ? SourceSide.a : SourceSide.b,
          (hasA ? a.records[i] : b.records[i]).id,
        ),
      );
    }
  }
  progress('So sánh giá trị ô', cells.length, cells.length);
  return ComparisonResult(
    id: '${plan.id}-result',
    plan: FrozenPlan(
      plan.id,
      plan.revision,
      a,
      b,
      configuration,
      compareWorksheetCells: true,
    ),
    cells: cells,
    structural: structural,
    unresolvedRecords: const [],
    alignedRows: aligned,
    matchedRecords: aligned
        .where((row) => row.a != null && row.b != null)
        .length,
    durationMs: watch.elapsedMilliseconds,
  );
}
