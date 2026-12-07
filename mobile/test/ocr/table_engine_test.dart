import 'dart:async';
import 'dart:typed_data';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/ocr/application/adaptive_router.dart';
import 'package:dytava/ocr/application/cell_assignment.dart';
import 'package:dytava/ocr/application/resource_budget.dart';
import 'package:dytava/ocr/domain/ocr_models.dart';
import 'package:dytava/ocr/domain/ocr_session.dart';
import 'package:dytava/ocr/domain/semantic_risk_validator.dart';
import 'package:dytava/ocr/domain/table_structure.dart';
import 'package:dytava/ocr/domain/table_graph.dart';
import 'package:dytava/ocr/infrastructure/geometric_structure_adapter.dart';
import 'package:dytava/ocr/infrastructure/mlkit_ocr_adapter.dart';
import 'package:dytava/ocr/infrastructure/ocr_capture_service.dart';
import 'package:dytava/ocr/infrastructure/ocr_image_preprocessor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

OcrToken token(String text, double x, double y, {double width = 20}) =>
    OcrToken(text: text, polygon: OcrBox(x, y, x + width, y + 10).corners);

TableStructure structure() => TableStructure(
  rows: 2,
  columns: 2,
  engine: 'fixture',
  cells: [
    for (var r = 0; r < 2; r++)
      for (var c = 0; c < 2; c++)
        TableRegionCell(
          row: r,
          column: c,
          box: OcrBox(c * 100, r * 50, c * 100 + 100, r * 50 + 50),
        ),
  ],
);

Uint8List ruledImage({bool broken = false}) {
  final image = img.Image(width: 201, height: 101);
  img.fill(image, color: img.ColorRgb8(255, 255, 255));
  for (final y in [0, 50, 100]) {
    img.drawLine(
      image,
      x1: 0,
      y1: y,
      x2: 200,
      y2: y,
      color: img.ColorRgb8(0, 0, 0),
    );
  }
  for (final x in [0, 100, 200]) {
    img.drawLine(
      image,
      x1: x,
      y1: 0,
      x2: x,
      y2: 100,
      color: img.ColorRgb8(0, 0, 0),
    );
  }
  if (broken) {
    img.drawLine(
      image,
      x1: 100,
      y1: 1,
      x2: 100,
      y2: 40,
      color: img.ColorRgb8(255, 255, 255),
    );
  }
  return Uint8List.fromList(img.encodePng(image));
}

class DelayedPort implements OcrRecognitionPort {
  final result = Completer<List<OcrToken>>();
  final started = Completer<void>();
  @override
  String get engineId => 'delayed-test';
  @override
  Future<OcrProcessedImage> preprocess(
    Uint8List bytes,
    OcrPreprocessSettings settings,
  ) async => OcrImagePreprocessor.processSync(bytes, settings);
  @override
  Future<List<OcrToken>> recognize(OcrProcessedImage image) {
    started.complete();
    return result.future;
  }
}

void main() {
  test('span validation and header graph preserve covered slots', () {
    final table = TableStructure(
      rows: 2,
      columns: 2,
      engine: 'fixture',
      cells: const [
        TableRegionCell(
          row: 0,
          column: 0,
          columnSpan: 2,
          isHeader: true,
          box: OcrBox(0, 0, 200, 50),
        ),
        TableRegionCell(row: 1, column: 0, box: OcrBox(0, 50, 100, 100)),
        TableRegionCell(row: 1, column: 1, box: OcrBox(100, 50, 200, 100)),
      ],
    );
    expect(
      TableGraph(
        table,
      ).edges.where((e) => e.relation == TableRelation.headerOf),
      hasLength(2),
    );
    final assignment = CellAssignmentEngine.assign(table, [
      token('Nhóm', 10, 10),
    ]);
    expect(
      assignment.grid.cells[0][1].effectiveState,
      OcrCellState.mergedCovered,
    );
    expect(
      () => TableStructure(
        rows: 2,
        columns: 2,
        engine: 'bad',
        cells: [
          ...table.cells,
          const TableRegionCell(
            row: 0,
            column: 1,
            box: OcrBox(100, 0, 200, 50),
          ),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      AdaptiveTableRouter.reconstruct([
        token('A', 10, 10),
      ], structure: table).route,
      OcrRoute.structuralReview,
    );
  });

  test(
    'assignment preserves multiline text, empty locations and unknown confidence',
    () {
      final assigned = CellAssignmentEngine.assign(structure(), [
        token('Địa chỉ', 10, 5),
        token('Hà Nội', 10, 25),
        token('001', 110, 55),
      ]);
      expect(assigned.complete, isTrue);
      expect(assigned.grid.cells[0][0].recognizedText, 'Địa chỉ\nHà Nội');
      expect(assigned.grid.cells[0][0].confidence, isNull);
      expect(
        assigned.grid.cells[1][0].effectiveState,
        OcrCellState.missingDetection,
      );
      expect(assigned.grid.cells[1][0].box, isNotNull);
      expect(
        [
          for (final row in assigned.grid.cells)
            for (final c in row) ...c.tokenIndices,
        ]..sort(),
        [0, 1, 2],
      );
    },
  );

  test(
    'unassigned and crossing tokens force review rather than disappearing',
    () {
      final tokens = [
        token('001', 10, 10),
        token('Outside', 250, 20),
        token('Cross', 90, 60, width: 30),
      ];
      final assigned = CellAssignmentEngine.assign(structure(), tokens);
      expect(assigned.unassigned, [1]);
      expect(assigned.ambiguous, [2]);
      final result = AdaptiveTableRouter.reconstruct(
        tokens,
        structure: structure(),
      );
      expect(result.route, OcrRoute.structuralReview);
      expect(
        result.grid.cells
            .expand((r) => r)
            .every((c) => c.risks.contains(OcrRisk.structureDisagreement)),
        isTrue,
      );
    },
  );

  test('ruled detection rejects missing borders and routes blank slots', () {
    final detected = GeometricStructureAdapter.inspectSync(
      ruledImage(),
    ).structure;
    expect(detected, isNotNull);
    expect(detected!.rows, 2);
    expect(detected.columns, 2);
    expect(
      GeometricStructureAdapter.inspectSync(ruledImage(broken: true)).structure,
      isNull,
    );
    final routed = AdaptiveTableRouter.reconstruct([
      token('Mã', 10, 5),
      token('Tên', 110, 5),
      token('001', 10, 55),
    ], structure: detected);
    expect(routed.grid.cells[1][1].recognizedText, isNull);
    expect(routed.grid.cells[1][1].box, isNotNull);
  });

  test(
    'semantic validation keeps identifiers and raw numeric/date lexemes',
    () {
      expect(SemanticRiskValidator.inspect('000123'), isEmpty);
      expect(
        SemanticRiskValidator.inspect('35.00O'),
        contains(OcrRisk.characterAmbiguity),
      );
      expect(
        SemanticRiskValidator.inspect('01/02/2026'),
        contains(OcrRisk.ambiguousDate),
      );
      expect(
        SemanticRiskValidator.inspect('-125.000'),
        contains(OcrRisk.criticalNumeric),
      );
      expect(
        SemanticRiskValidator.inspect('12,50%'),
        contains(OcrRisk.criticalNumeric),
      );
      expect(
        SemanticRiskValidator.inspect('1.5E+06'),
        contains(OcrRisk.criticalNumeric),
      );
    },
  );

  test(
    'source bytes immutable and canceled native results cannot publish',
    () async {
      final raw = ruledImage();
      final port = DelayedPort();
      final session = OcrSession(port: port, label: 'test.png', rawBytes: raw);
      addTearDown(session.dispose);
      raw[0] = 0;
      expect(session.rawBytes[0], 0x89);
      expect(() => session.rawBytes[0] = 0, throwsUnsupportedError);
      final run = session.runRecognition();
      await port.started.future;
      session.cancelRecognition();
      port.result.complete([token('stale', 10, 10)]);
      await run;
      expect(session.grid.cellCount, 0);
      expect(session.busy, isFalse);
      expect(session.stage, OcrPipelineStage.preprocess);
    },
  );

  test('disposed sessions ignore recognition completion', () async {
    final port = DelayedPort();
    final session = OcrSession(
      port: port,
      label: 'test.png',
      rawBytes: ruledImage(),
    );
    final run = session.runRecognition();
    await port.started.future;
    session.dispose();
    port.result.complete([]);
    await run;
    expect(session.grid.cellCount, 0);
  });

  test('resource limit fails closed before native recognition', () async {
    final port = DelayedPort();
    final session = OcrSession(
      port: port,
      label: 'large',
      rawBytes: ruledImage(),
      budget: const OcrResourceBudget(maxEncodedBytes: 1),
    );
    addTearDown(session.dispose);
    await session.runRecognition();
    expect(session.detectionState, OcrDetectionState.processingFailed);
    expect(port.started.isCompleted, isFalse);
  });

  test('invalid crop is rejected instead of distorting data', () {
    expect(
      () => OcrImagePreprocessor.processSync(
        ruledImage(),
        const OcrPreprocessSettings(
          corners: [
            OcrPoint(0, 0),
            OcrPoint(200, 100),
            OcrPoint(200, 0),
            OcrPoint(0, 100),
          ],
        ),
      ),
      throwsFormatException,
    );
  });

  test(
    'selective recognition returns suggestion and leaves raw cells intact',
    () async {
      final session = OcrSession(
        port: const SampleVietnameseOcrRecognitionAdapter(),
        label: 'test',
        rawBytes: ruledImage(),
      );
      addTearDown(session.dispose);
      await session.runRecognition();
      final raw = session.grid.cells[1][0].recognizedText;
      final revision = session.extractionRevision;
      await expectLater(
        session.suggestCellRecognition(const OcrCellRef(1, 0)),
        throwsFormatException,
      );
      expect(session.grid.cells[1][0].recognizedText, raw);
      expect(session.extractionRevision, revision);
      expect(session.receipts, isEmpty);
    },
  );

  test(
    'finalized data retains provenance and content binding changes after edit',
    () async {
      final registered = OcrCaptureService.registerSession(
        side: SourceSide.a,
        fileName: 'test.png',
        format: SourceFormat.png,
        rawBytes: ruledImage(),
        port: const SampleVietnameseOcrRecognitionAdapter(),
      );
      addTearDown(OcrCaptureService.clear);
      final session = OcrCaptureService.session(registered.privateRef)!;
      await session.runRecognition();
      session.approveTableForImport(confirmFlaggedRisks: true);
      final table = OcrCaptureService.commitFinalized(registered.privateRef);
      expect(
        table.rows.first.first.provenance!.artifactSha256,
        session.artifactSha256,
      );
      expect(
        table.rows.first.first.provenance!.receipt.gridRevision,
        session.gridRevision,
      );
      session.saveAndConfirmCell(const OcrCellRef(1, 0), '000999');
      expect(session.readyToNormalize, isTrue);
      final artifact = SourceArtifact(
        id: 'artifact',
        label: 'test.png',
        format: SourceFormat.png,
        privateRef: registered.privateRef,
      );
      expect(
        OcrCaptureService.outcomeFor(
          artifact: artifact,
          binding: const ImportBinding('artifact', 1, 1, 1),
        ).snapshot,
        isNull,
      );
      expect(table.reviewedContentDigest, isNot(session.reviewedContentDigest));
      expect(
        OcrCaptureService.commitFinalized(
          registered.privateRef,
        ).rows.first.first.reviewedText,
        '000999',
      );
    },
  );
}
