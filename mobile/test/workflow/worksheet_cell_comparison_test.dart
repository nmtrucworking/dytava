import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/infrastructure/file_upload_service.dart';
import 'package:dytava/infrastructure/mobile_comparison_port.dart';
import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter_test/flutter_test.dart' hide ComparisonResult;

InputSnapshot workbook(String rows, SourceSide side, {String styles = ''}) {
  final zip = Archive();
  final parts = {
    'xl/workbook.xml':
        '<workbook xmlns:r="urn:rel"><sheets><sheet name="Data" sheetId="1" r:id="r1"/></sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '<Relationships><Relationship Id="r1" Target="worksheets/sheet1.xml"/></Relationships>',
    'xl/worksheets/sheet1.xml':
        '<worksheet><sheetData>$rows</sheetData></worksheet>',
    if (styles.isNotEmpty) 'xl/styles.xml': styles,
  };
  for (final part in parts.entries) {
    final bytes = utf8.encode(part.value);
    zip.addFile(ArchiveFile(part.key, bytes.length, bytes));
  }
  final info = MobileFileUploadService.processFileBytes(
    side: side,
    fileName: 'cached.xlsx',
    bytes: Uint8List.fromList(ZipEncoder().encode(zip)!),
  );
  return MobileFileUploadService.snapshot(
    info.privateRef,
    SourceArtifact(
      id: side.name,
      privateRef: info.privateRef,
      label: info.fileName,
      format: SourceFormat.xlsx,
    ),
    ImportBinding(side.name, 1, 1, 1),
  )!;
}

ComparisonResult compare(InputSnapshot a, InputSnapshot b) =>
    compareMobileTables(
      FrozenPlan(
        'cached',
        1,
        a,
        b,
        ComparisonConfiguration(
          mode: MatchingMode.positional,
          webPolicy: const WebComparisonPolicy(
            trimText: false,
            caseSensitiveText: true,
          ),
        ),
        sheetOverrides: const [('Data', 'Data')],
        compareWorksheetCells: true,
      ),
      (_, _, _) {},
    );

void main() {
  tearDown(MobileFileUploadService.clear);
  test(
    'styles and scientific spelling do not alter stored numeric comparisons',
    () {
      final a = workbook(
        '<row r="1"><c r="A1"><v>0.2916666666666667</v></c><c r="B1"><v>0.013888888890505768</v></c></row>',
        SourceSide.a,
      );
      final b = workbook(
        '<row r="1"><c r="A1" s="0"><v>0.2916666666666667</v></c><c r="B1"><v>1.3888888890505768E-2</v></c></row>',
        SourceSide.b,
        styles:
            '<styleSheet><cellXfs><xf numFmtId="22"/></cellXfs></styleSheet>',
      );
      final result = compare(a, b);
      expect(result.count(DecisionStatus.different), 0);
      expect(result.cells.first.locationA, 'Data!A1');
      expect(result.cells.first.a.rawLexeme, '0.2916666666666667');
      expect(
        result.cells.first.b.rawLexeme,
        '1899-12-30 07:00',
      ); // Presentation survives.
    },
  );
  test('time-only and elapsed formats never become a fictitious calendar date', () {
    const styles =
        '<styleSheet><cellXfs><xf numFmtId="20"/><xf numFmtId="18"/><xf numFmtId="164"/></cellXfs><numFmts><numFmt numFmtId="164" formatCode="[h]:mm:ss"/></numFmts></styleSheet>';
    final snap = workbook(
      '<row r="1"><c r="A1" s="0"><v>0.2916666666666667</v></c><c r="B1" s="1"><v>0.75</v></c><c r="C1" s="2"><v>1.5</v></c></row>',
      SourceSide.a,
      styles: styles,
    );
    expect(snap.worksheetCells!['A1']!.display.rawLexeme, '07:00');
    expect(snap.worksheetCells!['B1']!.display.rawLexeme, '06:00 PM');
    expect(snap.worksheetCells!['C1']!.display.rawLexeme, '36:00:00');
  });

  test(
    'cached empty formulas are present cells and formula text is not the value',
    () {
      final a = workbook(
        '<row r="2"><c r="A2" t="str"><f>IF(TRUE(),"",1)</f><v/></c><c r="B2" t="str"><f t="shared" si="0">IF(TRUE(),"",1)</f><v/></c><c r="C2" t="str"><f t="shared" si="0"/><v/></c></row>',
        SourceSide.a,
      );
      final b = workbook(
        '<row r="2"><c r="A2" t="str"><f>IF(FALSE(),1,"")</f><v/></c><c r="B2" t="str"><f>""</f><v/></c><c r="C2" t="str"><f>""</f><v/></c></row>',
        SourceSide.b,
      );
      final result = compare(a, b);
      expect(result.cells, hasLength(3));
      expect(result.count(DecisionStatus.exact), 3);
      expect(
        result.cells.every(
          (cell) => cell.a.rawLexeme == '' && cell.b.rawLexeme == '',
        ),
        true,
      );
      final removed = compare(a, workbook('', SourceSide.b));
      expect(removed.count(DecisionStatus.different), 3);
      expect(
        removed.cells.every((cell) => cell.b.kind == CellKind.missing),
        true,
      );
    },
  );
  test(
    'missing cache is unresolved, never replaced with equal formula text',
    () {
      final a = workbook(
        '<row r="1"><c r="A1"><f>1+1</f></c></row>',
        SourceSide.a,
      );
      expect(compare(a, a).count(DecisionStatus.unresolved), 1);
    },
  );
  test(
    'XML literal CRLF normalizes while a carriage-return reference is preserved',
    () {
      InputSnapshot text(String value, SourceSide side) => workbook(
        '<row r="1"><c r="A1" t="inlineStr"><is><t>$value</t></is></c></row>',
        side,
      );
      final a = text('Line 1\nLine 2', SourceSide.a);
      expect(
        compare(
          a,
          text('Line 1\r\nLine 2', SourceSide.b),
        ).count(DecisionStatus.different),
        0,
      );
      expect(
        compare(
          a,
          text('Line 1&#13;\nLine 2', SourceSide.b),
        ).count(DecisionStatus.different),
        1,
      );
    },
  );
  test(
    'sparse row indexes and header positions never shift when blank rows differ',
    () {
      final a = workbook(
        '<row r="1"><c r="A1" t="inlineStr"><is><t>Old header</t></is></c></row><row r="3"><c r="A3"><v>4</v></c></row>',
        SourceSide.a,
      );
      final b = workbook(
        '<row r="1"><c r="A1" t="inlineStr"><is><t>New header</t></is></c></row><row r="5"><c r="A5"><v>4</v></c></row>',
        SourceSide.b,
      );
      final result = compare(a, b);
      expect(result.count(DecisionStatus.different), 3);
      expect(result.cells.map((c) => c.locationA).toSet(), {
        'Data!A1',
        'Data!A3',
        'Data!A5',
      });
      expect(result.cells.map((c) => c.locationB).toSet(), {
        'Data!A1',
        'Data!A3',
        'Data!A5',
      });
      expect(result.sheetResults.single.plan.a.records.map((r) => r.ordinal), [
        0,
        2,
        4,
      ]);
    },
  );
  test('stored number and text remain different even if displayed alike', () {
    final a = workbook('<row r="1"><c r="A1"><v>1</v></c></row>', SourceSide.a);
    final b = workbook(
      '<row r="1"><c r="A1" t="inlineStr"><is><t>1</t></is></c></row>',
      SourceSide.b,
    );
    expect(compare(a, b).count(DecisionStatus.different), 1);
  });
}
