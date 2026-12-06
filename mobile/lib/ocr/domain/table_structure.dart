import 'ocr_models.dart';

/// Structure proposals use processed image pixels, independently of OCR text.
final class TableRegionCell {
  const TableRegionCell({
    required this.row,
    required this.column,
    required this.box,
    this.rowSpan = 1,
    this.columnSpan = 1,
    this.isHeader = false,
  });
  final int row, column, rowSpan, columnSpan;
  final OcrBox box;
  final bool isHeader;
  OcrCellRef get address => OcrCellRef(row, column);
}

final class TableStructure {
  TableStructure({
    required this.rows,
    required this.columns,
    required List<TableRegionCell> cells,
    required this.engine,
  }) : cells = List.unmodifiable(cells) {
    if (rows < 1 || columns < 1 || rows * columns > 100000) {
      throw ArgumentError('Invalid or oversized table dimensions');
    }
    final occupied = <OcrCellRef>{};
    for (final cell in cells) {
      final b = cell.box;
      if (cell.row < 0 ||
          cell.column < 0 ||
          cell.rowSpan < 1 ||
          cell.columnSpan < 1 ||
          cell.row + cell.rowSpan > rows ||
          cell.column + cell.columnSpan > columns ||
          ![b.left, b.top, b.right, b.bottom].every((v) => v.isFinite) ||
          b.width <= 0 ||
          b.height <= 0) {
        throw ArgumentError('Invalid cell region or span');
      }
      for (var r = cell.row; r < cell.row + cell.rowSpan; r++) {
        for (var c = cell.column; c < cell.column + cell.columnSpan; c++) {
          if (!occupied.add(OcrCellRef(r, c))) {
            throw ArgumentError('Overlapping table spans');
          }
        }
      }
    }
    // Pixel regions must not overlap even when their logical addresses differ.
    final sorted = [...cells]..sort((a, b) => a.box.top.compareTo(b.box.top));
    final active = <TableRegionCell>[];
    for (final cell in sorted) {
      active.removeWhere((other) => other.box.bottom <= cell.box.top);
      for (final other in active) {
        if (other.box.left < cell.box.right &&
            other.box.right > cell.box.left) {
          throw ArgumentError('Overlapping physical cell regions');
        }
      }
      active.add(cell);
    }
    if (occupied.length != rows * columns) {
      throw ArgumentError('Structure must explicitly cover every grid slot');
    }
  }
  final int rows, columns;
  final List<TableRegionCell> cells;
  final String engine;
  bool get hasMergedCells =>
      cells.any((c) => c.rowSpan > 1 || c.columnSpan > 1);
}
