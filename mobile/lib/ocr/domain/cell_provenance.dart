import 'ocr_models.dart';

/// Frozen evidence carried alongside reviewed text, never used to infer Excel
/// formulas, hidden rows or formatting from pixels.
final class CellProvenance {
  CellProvenance({
    required this.artifactSha256,
    required this.engine,
    required this.extractionRevision,
    required this.gridRevision,
    required List<OcrPoint> sourcePolygon,
    required this.receipt,
    required this.geometry,
  }) : sourcePolygon = List.unmodifiable(sourcePolygon);
  final String artifactSha256, engine;
  final int extractionRevision, gridRevision;
  final List<OcrPoint> sourcePolygon;
  final OcrReviewReceipt receipt;
  final OcrGeometry geometry;
}
