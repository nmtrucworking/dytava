import 'dart:math' as math;
import '../domain/ocr_models.dart';
import '../domain/table_structure.dart';

final class CellAssignment {
  const CellAssignment(this.grid, this.unassigned, this.ambiguous);
  final OcrGrid grid;
  final List<int> unassigned, ambiguous;
  bool get complete => unassigned.isEmpty && ambiguous.isEmpty;
}

abstract final class CellAssignmentEngine {
  /// Row buckets avoid scanning all cells for every token. Ambiguous and
  /// unassigned tokens are explicit outcomes, never silently discarded.
  static CellAssignment assign(
    TableStructure structure,
    List<OcrToken> tokens, {
    bool hasHeader = false,
  }) {
    final byRow = <int, List<int>>{};
    final regions = structure.cells;
    for (var i = 0; i < regions.length; i++) {
      for (
        var r = regions[i].row;
        r < regions[i].row + regions[i].rowSpan;
        r++
      ) {
        byRow.putIfAbsent(r, () => []).add(i);
      }
    }
    final rowBounds = <int, OcrBox>{};
    for (final entry in byRow.entries) {
      rowBounds[entry.key] = entry.value
          .map((i) => regions[i].box)
          .reduce((a, b) => a.union(b));
    }
    final groups = <int, List<int>>{};
    final assignmentRatios = <int, double>{};
    final unassigned = <int>[], ambiguous = <int>[];
    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if (t.text.trim().isEmpty) continue;
      final b = t.box;
      if (t.polygon.isEmpty ||
          b.width <= 0 ||
          b.height <= 0 ||
          ![b.left, b.top, b.right, b.bottom].every((v) => v.isFinite)) {
        unassigned.add(i);
        continue;
      }
      final candidates = <int>{};
      for (final entry in rowBounds.entries) {
        if (entry.value.bottom > b.top && entry.value.top < b.bottom) {
          candidates.addAll(byRow[entry.key]!);
        }
      }
      var winner = -1;
      var best = 0.0, second = 0.0;
      for (final j in candidates) {
        final c = regions[j].box;
        final area =
            math.max(
              0.0,
              math.min(c.right, b.right) - math.max(c.left, b.left),
            ) *
            math.max(
              0.0,
              math.min(c.bottom, b.bottom) - math.max(c.top, b.top),
            );
        final ratio = area / (b.width * b.height);
        if (ratio > best) {
          second = best;
          best = ratio;
          winner = j;
        } else if (ratio > second) {
          second = ratio;
        }
      }
      if (best < 0.5 || winner < 0) {
        unassigned.add(i);
      } else {
        if (second > 0.2 || best < 0.8) ambiguous.add(i);
        assignmentRatios[i] = best;
        groups.putIfAbsent(winner, () => []).add(i);
      }
    }
    final grid = List.generate(
      structure.rows,
      (_) => List.generate(
        structure.columns,
        (_) => const OcrCell(state: OcrCellState.mergedCovered),
      ),
    );
    for (var j = 0; j < regions.length; j++) {
      final region = regions[j];
      final ids = groups[j] ?? <int>[];
      ids.sort((a, b) {
        final ta = tokens[a], tb = tokens[b];
        final sameLine =
            (ta.box.centerY - tb.box.centerY).abs() <
            math.min(ta.box.height, tb.box.height) * 0.5;
        return sameLine
            ? ta.box.left.compareTo(tb.box.left)
            : ta.box.top.compareTo(tb.box.top);
      });
      final text = StringBuffer();
      int? previous;
      for (final id in ids) {
        if (previous != null) {
          final a = tokens[previous], b = tokens[id];
          text.write(
            (a.box.centerY - b.box.centerY).abs() >
                    math.min(a.box.height, b.box.height) * 0.5
                ? '\n'
                : ' ',
          );
        }
        text.write(tokens[id].text);
        previous = id;
      }
      final scores = ids
          .map((i) => tokens[i].confidence)
          .whereType<double>()
          .toList();
      final confidence = scores.length == ids.length && scores.isNotEmpty
          ? scores.reduce(math.min)
          : null;
      grid[region.row][region.column] = OcrCell(
        recognizedText: ids.isEmpty ? null : text.toString(),
        confidence: confidence,
        box: region.box,
        tokenCount: ids.length,
        rowSpan: region.rowSpan,
        columnSpan: region.columnSpan,
        state: ids.isEmpty
            ? OcrCellState.missingDetection
            : OcrCellState.recognized,
        tokenIndices: List.unmodifiable(ids),
        scores: OcrConfidence(
          text: confidence,
          assignment: ids.isEmpty
              ? null
              : ids.map((i) => assignmentRatios[i]!).reduce(math.min),
        ),
        risks: {
          if (ids.isEmpty) OcrRisk.blank,
          if (ids.any((id) => tokens[id].alternatives.isNotEmpty))
            OcrRisk.characterAmbiguity,
          if (ids.any(ambiguous.contains)) OcrRisk.spansColumns,
        },
      );
    }
    return CellAssignment(
      OcrGrid(grid, hasHeader: hasHeader),
      List.unmodifiable(unassigned),
      List.unmodifiable(ambiguous),
    );
  }
}
