import 'dart:convert';

import '../../domain/workflow.dart';

PreparedExport renderCsvDiffExport(
  ComparisonResult result,
  ExportRequest request,
  List<CellDifference> cells,
) {
  if (result.sheetResults.isNotEmpty) {
    final parts = result.sheetResults
        .map(
          (r) => renderCsvDiffExport(
            r,
            request,
            r.cells
                .where(
                  (c) =>
                      request.selection == ExportSelection.fullComparison ||
                      ['different', 'unresolved']
                          .contains(c.decision.status.name),
                )
                .toList(),
          ),
        )
        .toList();
    final first = parts.first.previewText;
    final headerEnd = first.indexOf('\r\n');
    final header = headerEnd < 0 ? first : first.substring(0, headerEnd);
    final bodies = parts
        .map((p) {
          final i = p.previewText.indexOf('\r\n');
          return i < 0 ? '' : p.previewText.substring(i + 2);
        })
        .where((s) => s.isNotEmpty);
    return PreparedExport(
      [header, ...bodies].join('\r\n'),
      parts.fold(0, (n, p) => n + p.selectedCellCount),
      fileName: 'dytava-workbook-differences.csv',
    );
  }

  String quote(Object? value) {
    var s = value?.toString() ?? '';
    if (RegExp(r'^\s*[=+\-@]').hasMatch(s)) s = "'$s";
    return '"${s.replaceAll('"', '""')}"';
  }

  final rows = <List<Object?>>[
    [
      'sheet_a',
      'sheet_b',
      'kind',
      'status',
      'row_a',
      'row_b',
      'field_a',
      'field_b',
      'raw_a',
      'raw_b',
      'normalized_a',
      'normalized_b',
      'rule',
      'reason',
    ],
    for (final c in cells)
      [
        result.sheetPair?.nameA,
        result.sheetPair?.nameB,
        'CELL',
        c.decision.status.name,
        c.rowA,
        c.rowB,
        c.mapping.fieldA,
        c.mapping.fieldB,
        c.a.rawLexeme,
        c.b.rawLexeme,
        c.decision.left?.label,
        c.decision.right?.label,
        c.decision.ruleId,
        c.decision.explanation,
      ],
    for (final r in result.alignedRows.where(
      (r) => r.a == null || r.b == null || r.unresolved,
    ))
      [
        result.sheetPair?.nameA,
        result.sheetPair?.nameB,
        'ROW',
        r.unresolved
            ? 'UNRESOLVED'
            : r.a == null
            ? 'ADDED'
            : 'REMOVED',
        r.a?.id,
        r.b?.id,
        '',
        '',
        r.a == null
            ? ''
            : jsonEncode({
                for (final e in r.a!.cells.entries) e.key: e.value.rawLexeme,
              }),
        r.b == null
            ? ''
            : jsonEncode({
                for (final e in r.b!.cells.entries) e.key: e.value.rawLexeme,
              }),
        '',
        '',
        '',
        r.rationale,
      ],
    for (final s in result.structural.where(
      (s) => s.kind.startsWith('FIELD') || s.kind.startsWith('SHEET'),
    ))
      [
        result.sheetPair?.nameA,
        result.sheetPair?.nameB,
        'SCHEMA',
        s.kind,
        s.side.name,
        '',
        s.recordId,
      ],
  ];
  return PreparedExport(
    '\ufeff${rows.map((r) => r.map(quote).join(',')).join('\r\n')}',
    cells.length,
    fileName: 'dytava-differences.csv',
  );
}
