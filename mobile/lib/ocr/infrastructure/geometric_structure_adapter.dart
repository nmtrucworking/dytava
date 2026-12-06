import 'dart:isolate';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../domain/ocr_models.dart';
import '../domain/table_structure.dart';

final class ImageStructureEvidence {
  const ImageStructureEvidence({
    this.structure,
    required this.contrast,
    required this.clippedFraction,
  });
  final TableStructure? structure;

  /// Diagnostics only. White backgrounds alone do not imply unreadability.
  final double contrast, clippedFraction;
}

/// Conservative ruled-table detector. Only full, continuous grid lines qualify;
/// partial borders and merged cells require a different structure provider.
abstract final class GeometricStructureAdapter {
  static Future<ImageStructureEvidence> inspect(Uint8List pngBytes) =>
      Isolate.run(() => inspectSync(pngBytes));

  static ImageStructureEvidence inspectSync(Uint8List pngBytes) {
    final image = img.decodePng(pngBytes);
    if (image == null) throw const FormatException('Invalid processed PNG');
    final w = image.width, h = image.height;
    final horizontal = <int>[], vertical = <int>[];
    var low = 255.0, high = 0.0, clipped = 0, count = 0;
    final xCounts = List<int>.filled(w, 0);
    for (var y = 0; y < h; y++) {
      var darkCount = 0;
      for (var x = 0; x < w; x++) {
        final p = image.getPixel(x, y);
        final luma = 0.2126 * p.r + 0.7152 * p.g + 0.0722 * p.b;
        if (luma < low) low = luma;
        if (luma > high) high = luma;
        if (luma < 3 || luma > 252) clipped++;
        count++;
        if (luma < 120) {
          darkCount++;
          xCounts[x]++;
        }
      }
      if (darkCount >= w * 0.65) horizontal.add(y);
    }
    for (var x = 0; x < w; x++) {
      if (xCounts[x] >= h * 0.65) vertical.add(x);
    }
    List<int> centers(List<int> indices) {
      final groups = <List<int>>[];
      for (final i in indices) {
        if (groups.isEmpty || i - groups.last.last > 2) {
          groups.add([i]);
        } else {
          groups.last.add(i);
        }
      }
      return [for (final g in groups) (g.first + g.last) ~/ 2];
    }

    final xs = centers(vertical), ys = centers(horizontal);
    TableStructure? structure;
    if (xs.length >= 3 &&
        ys.length >= 3 &&
        (xs.length - 1) * (ys.length - 1) <= 20000) {
      bool dark(int x, int y) {
        final p = image.getPixel(x, y);
        return 0.2126 * p.r + 0.7152 * p.g + 0.0722 * p.b < 120;
      }

      final continuous =
          xs.every((x) {
            var n = 0;
            for (var y = ys.first; y <= ys.last; y++) {
              if (dark(x, y)) n++;
            }
            return n / (ys.last - ys.first + 1) >= 0.95;
          }) &&
          ys.every((y) {
            var n = 0;
            for (var x = xs.first; x <= xs.last; x++) {
              if (dark(x, y)) n++;
            }
            return n / (xs.last - xs.first + 1) >= 0.95;
          });
      if (continuous) {
        structure = TableStructure(
          rows: ys.length - 1,
          columns: xs.length - 1,
          engine: 'continuous-grid-lines-v1',
          cells: [
            for (var r = 0; r < ys.length - 1; r++)
              for (var c = 0; c < xs.length - 1; c++)
                TableRegionCell(
                  row: r,
                  column: c,
                  box: OcrBox(
                    xs[c].toDouble(),
                    ys[r].toDouble(),
                    xs[c + 1].toDouble(),
                    ys[r + 1].toDouble(),
                  ),
                ),
          ],
        );
      }
    }
    return ImageStructureEvidence(
      structure: structure,
      contrast: (high - low) / 255,
      clippedFraction: clipped / count,
    );
  }
}
