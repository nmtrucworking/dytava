import 'ocr_models.dart';
import 'table_structure.dart';

enum TableRelation { right, below, headerOf }

final class TableEdge {
  const TableEdge(this.from, this.to, this.relation);
  final OcrCellRef from, to;
  final TableRelation relation;
}

/// Adjacency derived from validated spans, including multi-level headers.
final class TableGraph {
  TableGraph(TableStructure structure) {
    final slots = <OcrCellRef, TableRegionCell>{};
    for (final cell in structure.cells) {
      for (var r = cell.row; r < cell.row + cell.rowSpan; r++) {
        for (var c = cell.column; c < cell.column + cell.columnSpan; c++) {
          slots[OcrCellRef(r, c)] = cell;
        }
      }
    }
    final seen = <String>{};
    void add(TableRegionCell a, TableRegionCell? b, TableRelation relation) {
      if (b == null || identical(a, b)) return;
      if (seen.add('${a.address}:${b.address}:${relation.name}')) {
        _edges.add(TableEdge(a.address, b.address, relation));
      }
    }

    for (final a in structure.cells) {
      for (var r = a.row; r < a.row + a.rowSpan; r++) {
        add(
          a,
          slots[OcrCellRef(r, a.column + a.columnSpan)],
          TableRelation.right,
        );
      }
      for (var c = a.column; c < a.column + a.columnSpan; c++) {
        final below = slots[OcrCellRef(a.row + a.rowSpan, c)];
        add(a, below, TableRelation.below);
        if (a.isHeader) add(a, below, TableRelation.headerOf);
      }
    }
  }
  final List<TableEdge> _edges = [];
  List<TableEdge> get edges => List.unmodifiable(_edges);
}
