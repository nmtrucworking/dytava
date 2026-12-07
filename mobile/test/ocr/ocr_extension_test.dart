import 'dart:typed_data';
import 'package:dytava/ocr/application/adaptive_tiling.dart';
import 'package:dytava/ocr/domain/ocr_models.dart';
import 'package:dytava/ocr/domain/ocr_session.dart';
import 'package:dytava/ocr/domain/ocr_review_validator.dart';
import 'package:dytava/ocr/domain/projective_transform.dart';
import 'package:dytava/ocr/infrastructure/geometric_structure_adapter.dart';
import 'package:dytava/ocr/infrastructure/mlkit_ocr_adapter.dart';
import 'package:dytava/ocr/infrastructure/ocr_image_preprocessor.dart';
import 'package:dytava/ocr/infrastructure/slanet_structure_adapter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

OcrToken token(String text, double x, double y, {double width = 25}) =>
    OcrToken(
      text: text,
      polygon: OcrBox(x, y, x + width, y + 12).corners,
      confidence: .9,
      lineIndex: y ~/ 50,
    );

Uint8List mergedImage({bool body = false}) {
  final image = img.Image(width: 201, height: 151);
  img.fill(image, color: img.ColorRgb8(255, 255, 255));
  for (final x in [0, 100, 200]) {
    img.drawLine(
      image,
      x1: x,
      y1: 0,
      x2: x,
      y2: 150,
      color: img.ColorRgb8(0, 0, 0),
    );
  }
  for (final y in [0, 50, 100, 150]) {
    img.drawLine(
      image,
      x1: 0,
      y1: y,
      x2: 200,
      y2: y,
      color: img.ColorRgb8(0, 0, 0),
    );
  }
  img.drawLine(
    image,
    x1: 100,
    y1: body ? 51 : 1,
    x2: 100,
    y2: body ? 99 : 49,
    color: img.ColorRgb8(255, 255, 255),
  );
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  test(
    'SLANet tags decode spans and snap noisy adjacent boxes without copying text',
    () {
      final result = SlanetStructureAdapter.decode(
        [
          '<thead>',
          '<tr>',
          '<td',
          ' colspan="2"',
          '>',
          '</td>',
          '</tr>',
          '</thead>',
          '<tbody>',
          '<tr>',
          '<td></td>',
          '<td></td>',
          '</tr>',
          '</tbody>',
        ],
        [
          const OcrBox(0, 0, 200, 50).corners,
          const OcrBox(0, 51, 101, 100).corners,
          const OcrBox(99, 51, 200, 100).corners,
        ],
      );
      expect(result.rows, 2);
      expect(result.columns, 2);
      expect(result.cells.first.isHeader, isTrue);
      expect(result.cells.first.columnSpan, 2);
      expect(result.cells[1].box.right, result.cells[2].box.left);
      expect(
        () => SlanetStructureAdapter.decode(
          ['<tr>', '<td rowspan="3"></td>', '</tr>'],
          [const OcrBox(0, 0, 100, 100).corners],
        ),
        throwsFormatException,
      );
    },
  );
  test('tiling covers long/wide frames with overlap and caps work', () {
    final tiles = AdaptiveTiling.plan(3900, 5700);
    expect(tiles.first.left, 0);
    expect(tiles.last.left + tiles.last.width, 3900);
    expect(tiles.last.top + tiles.last.height, 5700);
    expect(tiles.length, 6);
    expect(
      () => AdaptiveTiling.plan(100000, 100000, maxTiles: 4),
      throwsStateError,
    );
  });
  test('seams retain conflicting raw readings and rebase coordinates once', () {
    final combined = AdaptiveTiling.combine([
      OcrTileTokens(const OcrTile(0, 0, 120, 100), [token('100', 90, 20)]),
      OcrTileTokens(const OcrTile(80, 0, 120, 100), [
        token('108', 10, 20),
        token('100', 70, 20),
      ]),
    ]);
    expect(combined.length, 2);
    final seam = combined.first;
    expect(seam.box.left, 90);
    expect({seam.text, ...seam.alternatives}, {'100', '108'});
    expect(combined.last.box.left, 150);
  });
  test(
    'projective mapping preserves selected corners and straight grid lines',
    () {
      const corners = [
        OcrPoint(10, 5),
        OcrPoint(190, 20),
        OcrPoint(145, 140),
        OcrPoint(30, 130),
      ];
      final h = OcrProjectiveTransform(corners);
      for (final pair in [
        (0.0, 0.0, 0),
        (1.0, 0.0, 1),
        (1.0, 1.0, 2),
        (0.0, 1.0, 3),
      ]) {
        final p = h.map(pair.$1, pair.$2), expected = corners[pair.$3];
        expect(p.x, closeTo(expected.x, 1e-8));
        expect(p.y, closeTo(expected.y, 1e-8));
      }
      final a = h.map(.4, 0), b = h.map(.4, .5), c = h.map(.4, 1);
      expect(
        (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x),
        closeTo(0, 1e-7),
      );
      final processed = OcrImagePreprocessor.processSync(
        mergedImage(),
        const OcrPreprocessSettings(corners: corners),
      );
      expect(processed.geometry.warp, OcrWarp.projective);
      expect(
        processed.geometry.toOriented(const OcrPoint(0, 0)),
        corners.first,
      );
    },
  );
  test(
    'header spans import as paths; covered values never become body data',
    () async {
      final raw = mergedImage();
      final evidence = GeometricStructureAdapter.inspectSync(raw);
      expect(evidence.structure!.hasMergedCells, isTrue);
      final session = OcrSession(
        label: 'merged.png',
        rawBytes: raw,
        port: SampleVietnameseOcrRecognitionAdapter(
          customTokens: [
            token('Doanh thu', 50, 10, width: 60),
            token('2025', 10, 60),
            token('2026', 110, 60),
            token('001', 10, 110),
            token('002', 110, 110),
          ],
        ),
      );
      addTearDown(session.dispose);
      await session.runRecognition();
      expect(session.error, isNull);
      expect(
        session.grid.cells[0][1].effectiveState,
        OcrCellState.mergedCovered,
      );
      session.setHeaderRowCount(2);
      session.approveTableForImport(confirmFlaggedRisks: true);
      expect(session.readyToNormalize, isTrue, reason: session.error);
      final table = session.finalizeTable();
      expect(table.headers, ['Doanh thu / 2025', 'Doanh thu / 2026']);
      expect(table.rows.single.map((v) => v.reviewedText), ['001', '002']);
      expect(table.headerRows.length, 2);
      OcrReviewValidator.validate(
        table,
        expectedArtifactSha256: session.artifactSha256,
      );
      expect(
        () => OcrReviewValidator.validate(table, expectedArtifactSha256: 'bad'),
        throwsStateError,
      );
      final tampered = OcrReviewedTable(
        label: table.label,
        artifactSha256: table.artifactSha256,
        engine: table.engine,
        reviewedContentDigest: 'bad',
        extractionRevision: table.extractionRevision,
        gridRevision: table.gridRevision,
        headers: table.headers,
        rows: table.rows,
        headerRows: table.headerRows,
        orientedWidth: table.orientedWidth,
        orientedHeight: table.orientedHeight,
      );
      expect(
        () => OcrReviewValidator.validate(
          tampered,
          expectedArtifactSha256: session.artifactSha256,
        ),
        throwsStateError,
      );
    },
  );
  test(
    'data spans block import; explicit split does not duplicate their value',
    () async {
      final session = OcrSession(
        label: 'merged.png',
        rawBytes: mergedImage(body: true),
        port: SampleVietnameseOcrRecognitionAdapter(
          customTokens: [
            token('Mã', 10, 10),
            token('Tên', 110, 10),
            token('Dữ liệu gộp', 50, 60, width: 70),
            token('001', 10, 110),
            token('A', 110, 110),
          ],
        ),
      );
      addTearDown(session.dispose);
      await session.runRecognition();
      session.setHeaderRowCount(1);
      session.approveTableForImport(confirmFlaggedRisks: true);
      expect(session.readyToNormalize, isFalse);
      session.splitMergedCell(const OcrCellRef(1, 0));
      expect(session.grid.cells[1][1].recognizedText, isNull);
      // Split cells carry structureDisagreement + blank risks, so default approveTableForImport blocks silent finalization
      session.approveTableForImport();
      expect(session.readyToNormalize, isFalse);
      expect(session.unconfirmedFlaggedCount, greaterThan(0));
      session.approveTableForImport(confirmFlaggedRisks: true);
      expect(session.readyToNormalize, isTrue, reason: session.error);
      expect(
        session.finalizeTable().rows.first[1].state,
        OcrCellState.confirmedBlank,
      );
    },
  );
}
