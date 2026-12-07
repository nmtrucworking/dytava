import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:test/test.dart';

void main() {
  SourceCell number(String value) =>
      SourceCell(CellKind.number, rawLexeme: value);
  test('numeric spelling and scientific notation compare as stored decimals',
      () {
    expect(
        compareSpreadsheetValues(
                number('0.013888888890505768'), number('1.3888888890505768E-2'))
            .status,
        DecisionStatus.equivalent);
    expect(compareSpreadsheetValues(number('2.70'), number('2.7')).status,
        DecisionStatus.equivalent);
  });
  test('relative tolerance is exact at the decimal boundary', () {
    expect(
        compareSpreadsheetValues(number('1'), number('0.999999999999')).status,
        DecisionStatus.equivalent);
    expect(
        compareSpreadsheetValues(number('1'), number('0.9999999999989')).status,
        DecisionStatus.different);
  });
  test('no double rounding for long integers when tolerance is zero', () {
    expect(
        compareSpreadsheetValues(
                number('9007199254740992'), number('9007199254740993'),
                toleranceRel: '0')
            .status,
        DecisionStatus.different);
  });
  test('number, text, boolean, error and missing stay distinct', () {
    for (final kind in [
      CellKind.text,
      CellKind.boolean,
      CellKind.error,
      CellKind.missing
    ]) {
      expect(
          compareSpreadsheetValues(
                  number('1'), SourceCell(kind, rawLexeme: '1'))
              .status,
          DecisionStatus.different);
    }
    expect(
        compareSpreadsheetValues(const SourceCell(CellKind.text, rawLexeme: ''),
                const SourceCell(CellKind.missing))
            .status,
        DecisionStatus.different);
  });
  test('text respects trim and case without numeric coercion', () {
    const a = SourceCell(CellKind.text, rawLexeme: '001 '),
        b = SourceCell(CellKind.text, rawLexeme: '001');
    expect(compareSpreadsheetValues(a, b).status, DecisionStatus.different);
    expect(compareSpreadsheetValues(a, b, trimText: true).status,
        DecisionStatus.equivalent);
    expect(
        compareSpreadsheetValues(
                const SourceCell(CellKind.text, rawLexeme: 'NULL'),
                const SourceCell(CellKind.text, rawLexeme: ''))
            .status,
        DecisionStatus.different);
  });
  test('missing formula cache remains unresolved even against itself', () {
    const value =
        SourceCell(CellKind.unsupported, contentIssue: 'missing formula cache');
    expect(compareSpreadsheetValues(value, value).status,
        DecisionStatus.unresolved);
  });
  test('percentage comparison respects zero and explicit tolerance', () {
    const engine = WebCellEngine();
    final exactPct = engine.compare(
      const SourceCell(CellKind.text, rawLexeme: '10%'),
      const SourceCell(CellKind.text, rawLexeme: '0.1'),
    );
    expect(exactPct.status, DecisionStatus.equivalent);
    expect(exactPct.ruleId, 'percentage/scaling');

    final tinyDiffZeroTol = engine.compare(
      const SourceCell(CellKind.text, rawLexeme: '10%'),
      const SourceCell(CellKind.text, rawLexeme: '10,00001%'),
      toleranceText: '0',
    );
    expect(tinyDiffZeroTol.status, DecisionStatus.different);
    expect(tinyDiffZeroTol.ruleId, 'percentage/difference');

    final tinyDiffWithinTol = engine.compare(
      const SourceCell(CellKind.text, rawLexeme: '10%'),
      const SourceCell(CellKind.text, rawLexeme: '10,00001%'),
      toleranceText: '0.000001',
    );
    expect(tinyDiffWithinTol.status, DecisionStatus.equivalent);
    expect(tinyDiffWithinTol.ruleId, 'percentage/scaling');
  });
}
