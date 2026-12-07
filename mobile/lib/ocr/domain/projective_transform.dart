import 'ocr_models.dart';

/// Homography from the unit output rectangle to the selected source quad.
/// The same mapping is used for sampling and provenance (no fitted inverse).
final class OcrProjectiveTransform {
  OcrProjectiveTransform(List<OcrPoint> points) {
    if (points.length != 4 ||
        points.any((p) => !p.x.isFinite || !p.y.isFinite)) {
      throw ArgumentError('Expected four finite corners');
    }
    final p0 = points[0], p1 = points[1], p2 = points[2], p3 = points[3];
    final sx = p0.x - p1.x + p2.x - p3.x, sy = p0.y - p1.y + p2.y - p3.y;
    var g = 0.0, h = 0.0;
    if (sx.abs() + sy.abs() > 1e-10) {
      final dx1 = p1.x - p2.x,
          dx2 = p3.x - p2.x,
          dy1 = p1.y - p2.y,
          dy2 = p3.y - p2.y;
      final determinant = dx1 * dy2 - dx2 * dy1;
      if (determinant.abs() < 1e-10) throw ArgumentError('Singular homography');
      g = (sx * dy2 - dx2 * sy) / determinant;
      h = (dx1 * sy - sx * dy1) / determinant;
    }
    _m = [
      p1.x - p0.x + g * p1.x,
      p3.x - p0.x + h * p3.x,
      p0.x,
      p1.y - p0.y + g * p1.y,
      p3.y - p0.y + h * p3.y,
      p0.y,
      g,
      h,
    ];
    final denominators = [1.0, 1 + g, 1 + g + h, 1 + h];
    if (denominators.any((d) => !d.isFinite || d <= 1e-10)) {
      throw ArgumentError('Non-invertible crop homography');
    }
    final det =
        _m[0] * (_m[4] - _m[5] * h) -
        _m[1] * (_m[3] - _m[5] * g) +
        _m[2] * (_m[3] * h - _m[4] * g);
    if (det.abs() < 1e-10) throw ArgumentError('Singular homography');
  }
  late final List<double> _m;
  OcrPoint map(double u, double v) {
    final d = _m[6] * u + _m[7] * v + 1;
    if (!d.isFinite || d.abs() < 1e-10) {
      throw StateError('Invalid projective coordinate');
    }
    return OcrPoint(
      (_m[0] * u + _m[1] * v + _m[2]) / d,
      (_m[3] * u + _m[4] * v + _m[5]) / d,
    );
  }
}
