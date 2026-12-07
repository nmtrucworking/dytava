import 'dart:convert';

import '../../domain/workflow.dart';

Map<String, Object?> _buildJsonReportMap(
  ComparisonResult result,
  ExportRequest request,
  List<CellDifference> cells,
) {
  var exact = 0;
  var equivalent = 0;
  var different = 0;
  var unresolved = 0;
  for (final c in result.cells) {
    switch (c.decision.status.name) {
      case 'exact':
        exact++;
      case 'equivalent':
        equivalent++;
      case 'different':
        different++;
      case 'unresolved':
        unresolved++;
    }
  }
  return {
    'schema': 'dytava-mobile-web-parity/v1',
    'scope': result.sheetResults.isNotEmpty ? 'ALL_WORKSHEETS' : 'TABLE',
    'sheet_pair': result.sheetPair == null
        ? null
        : {
            'id': result.sheetPair!.id,
            'a': result.sheetPair!.nameA,
            'b': result.sheetPair!.nameB,
            'method': result.sheetPair!.method,
            'score': result.sheetPair!.score,
          },
    'warnings': result.warnings,
    if (result.sheetResults.isNotEmpty)
      'sheets': [
        for (final sheet in result.sheetResults)
          _buildJsonReportMap(
            sheet,
            ExportRequest(ExportKind.jsonReport, request.selection),
            sheet.cells
                .where(
                  (c) =>
                      request.selection == ExportSelection.fullComparison ||
                      ['different', 'unresolved']
                          .contains(c.decision.status.name),
                )
                .toList(),
          ),
      ],
    'selection': request.selection.name,
    'result_id': result.id,
    'alignment_mode': result.plan.config.mode.name,
    'comparison_scope': result.plan.compareWorksheetCells
        ? 'WORKSHEET_CELL_VALUES'
        : 'TABLE_RECORDS',
    'direction': result.plan.config.direction.name,
    'duration_ms': result.durationMs,
    'summary': {
      'exact': exact,
      'equivalent': equivalent,
      'different': different,
      'unresolved': unresolved,
    },
    'cells': [
      for (final c in cells)
        {
          'id': c.id,
          'row_a': c.rowA,
          'row_b': c.rowB,
          'field_a': c.mapping.fieldA,
          'field_b': c.mapping.fieldB,
          'raw_a': c.a.rawLexeme,
          'raw_b': c.b.rawLexeme,
          'kind_a': c.a.kind.name,
          'kind_b': c.b.kind.name,
          if (c.a.imageDigest != null) 'image_sha256_a': c.a.imageDigest,
          if (c.b.imageDigest != null) 'image_sha256_b': c.b.imageDigest,
          if (c.a.imagePlacement != null)
            'image_placement_a': c.a.imagePlacement,
          if (c.b.imagePlacement != null)
            'image_placement_b': c.b.imagePlacement,
          'normalized_a': c.decision.left?.label,
          'normalized_b': c.decision.right?.label,
          'status': c.decision.status.name,
          'rule_id': c.decision.ruleId,
          'reason': c.decision.explanation,
          'location_a': c.locationA,
          'location_b': c.locationB,
        },
    ],
    'structural': [
      for (final s in result.structural)
        {'kind': s.kind, 'side': s.side.name, 'record': s.recordId},
    ],
    'unresolved_records': [
      for (final r in result.unresolvedRecords)
        {'reason': r.reason, 'a': r.recordsA, 'b': r.recordsB},
    ],
    'alignment': [
      for (final r in result.alignedRows)
        {
          'row_a': r.a?.id,
          'row_b': r.b?.id,
          'line_a': r.a == null ? null : r.a!.ordinal + 1,
          'line_b': r.b == null ? null : r.b!.ordinal + 1,
          'reason': r.rationale,
          'unresolved': r.unresolved,
        },
    ],
  };
}

PreparedExport renderJsonReportExport(
  ComparisonResult result,
  ExportRequest request,
  List<CellDifference> cells,
) {
  return PreparedExport(
    const JsonEncoder.withIndent('  ').convert(
      _buildJsonReportMap(result, request, cells),
    ),
    cells.length,
    fileName: 'dytava-report.json',
  );
}
