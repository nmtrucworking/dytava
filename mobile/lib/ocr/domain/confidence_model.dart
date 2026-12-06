/// Raw diagnostic scores, never a calibrated probability of cell correctness.
/// A missing score remains unknown; it is never replaced by 1.0.
final class OcrConfidence {
  const OcrConfidence({
    this.text,
    this.structure,
    this.assignment,
    this.imageQuality,
    this.modelAgreement,
  });
  final double? text, structure, assignment, imageQuality, modelAgreement;
}

enum OcrCellState {
  recognized,
  confirmedBlank,
  missingDetection,
  mergedCovered,
  unresolved,
}
