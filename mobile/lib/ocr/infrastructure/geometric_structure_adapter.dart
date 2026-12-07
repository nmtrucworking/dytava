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

/// Conservative ruled-table detector. Outer borders must be continuous. Missing internal segments may form only
/// rectangular merged regions; partially visible/ambiguous segments are rejected.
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
      if (darkCount >= w * 0.25) horizontal.add(y);
    }
    for (var x = 0; x < w; x++) {
      if (xCounts[x] >= h * 0.25) vertical.add(x);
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

      final rows = ys.length - 1, columns = xs.length - 1;
      double verticalCoverage(int x, int top, int bottom) {
        var n = 0;
        for (var y = top + 1; y < bottom; y++) {
          if (dark(x, y)) n++;
        }
        return bottom - top <= 1 ? 0 : n / (bottom - top - 1);
      }

      double horizontalCoverage(int y, int left, int right) {
        var n = 0;
        for (var x = left + 1; x < right; x++) {
          if (dark(x, y)) n++;
        }
        return right - left <= 1 ? 0 : n / (right - left - 1);
      }

      final vertical = [
        for (var r = 0; r < rows; r++)
          [for (final x in xs) verticalCoverage(x, ys[r], ys[r + 1])],
      ];
      final horizontal = [
        for (final y in ys)
          [
            for (var c = 0; c < columns; c++)
              horizontalCoverage(y, xs[c], xs[c + 1]),
          ],
      ];
      final outerComplete =
          vertical.every((r) => r.first >= .95 && r.last >= .95) &&
          horizontal.first.every((v) => v >= .95) &&
          horizontal.last.every((v) => v >= .95);
      final decisive = [
        ...vertical.expand((r) => r),
        ...horizontal.expand((r) => r),
      ].every((v) => v >= .9 || v <= .1);
      if (outerComplete && decisive) {
        final parents = List.generate(rows * columns, (i) => i);
        int root(int i) {
          while (parents[i] != i) {
            parents[i] = parents[parents[i]];
            i = parents[i];
          }
          return i;
        }

        void union(int a, int b) {
          parents[root(a)] = root(b);
        }

        for (var r = 0; r < rows; r++) {
          for (var c = 0; c < columns; c++) {
            if (c + 1 < columns && vertical[r][c + 1] <= .1) {
              union(r * columns + c, r * columns + c + 1);
            }
            if (r + 1 < rows && horizontal[r + 1][c] <= .1) {
              union(r * columns + c, (r + 1) * columns + c);
            }
          }
        }
        final groups = <int, List<int>>{};
        for (var i = 0; i < parents.length; i++) {
          groups.putIfAbsent(root(i), () => []).add(i);
        }
        final regions = <TableRegionCell>[];
        var rectangular = true;
        for (final group in groups.values) {
          final rs = group.map((i) => i ~/ columns).toList()..sort();
          final cs = group.map((i) => i % columns).toList()..sort();
          final rowSpan = rs.last - rs.first + 1,
              colSpan = cs.last - cs.first + 1;
          if (rowSpan * colSpan != group.length) {
            rectangular = false;
            break;
          }
          regions.add(
            TableRegionCell(
              row: rs.first,
              column: cs.first,
              rowSpan: rowSpan,
              columnSpan: colSpan,
              box: OcrBox(
                xs[cs.first].toDouble(),
                ys[rs.first].toDouble(),
                xs[cs.last + 1].toDouble(),
                ys[rs.last + 1].toDouble(),
              ),
            ),
          );
        }
        if (rectangular) {
          structure = TableStructure(
            rows: rows,
            columns: columns,
            cells: regions,
            engine: 'ruled-segment-graph-v2',
          );
        }
      }
    }
    return ImageStructureEvidence(
      structure: structure,
      contrast: (high - low) / 255,
      clippedFraction: clipped / count,
    );
  }
}
