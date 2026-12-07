import 'dart:isolate';
import '../domain/ocr_models.dart';
import '../domain/ocr_table_reconstructor.dart';
import '../domain/table_structure.dart';
import 'cell_assignment.dart';
import 'resource_budget.dart';

enum OcrRoute { geometric, ruledGrid, structuralReview }

final class OcrRoutingResult {
  const OcrRoutingResult(this.grid, this.route, {this.structure, this.reason});
  final OcrGrid grid;
  final OcrRoute route;
  final TableStructure? structure;
  final String? reason;
}

abstract final class AdaptiveTableRouter {
  /// Keep the isolate closure outside session scope: otherwise Dart may capture
  /// the notifier and its UI listeners alongside the intended token arguments.
  static Future<OcrRoutingResult> inBackground(
    List<OcrToken> tokens, {
    TableStructure? structure,
    int? targetColumns,
    OcrResourceBudget budget = const OcrResourceBudget(),
  }) => Isolate.run(
    () => reconstruct(
      tokens,
      structure: structure,
      targetColumns: targetColumns,
      budget: budget,
    ),
  );

  static OcrRoutingResult reconstruct(
    List<OcrToken> tokens, {
    TableStructure? structure,
    int? targetColumns,
    OcrResourceBudget budget = const OcrResourceBudget(),
  }) {
    budget.checkTokens(tokens.length);
    final geometric = OcrTableReconstructor.reconstruct(
      tokens,
      targetColumns: targetColumns,
    );
    budget.checkCells(geometric.cellCount);
    if (structure == null || targetColumns != null) {
      return OcrRoutingResult(geometric, OcrRoute.geometric);
    }
    budget.checkCells(structure.rows * structure.columns);
    var headerRows = 0;
    for (final cell in structure.cells.where((cell) => cell.isHeader)) {
      if (cell.row + cell.rowSpan > headerRows) {
        headerRows = cell.row + cell.rowSpan;
      }
    }
    final assigned = CellAssignmentEngine.assign(
      structure,
      tokens,
      hasHeader: geometric.hasHeader,
    );
    if (!assigned.complete) {
      return OcrRoutingResult(
        _flag(geometric),
        OcrRoute.structuralReview,
        structure: structure,
        reason: 'Có ký tự nằm ngoài ô hoặc chồng biên ô.',
      );
    }
    final disagrees =
        geometric.rowCount != structure.rows ||
        geometric.columnCount != structure.columns;
    final result = OcrTableReconstructor.recomputeRisks(
      headerRows > 0 && headerRows < structure.rows
          ? assigned.grid.copyWith(headerRowCount: headerRows)
          : assigned.grid,
    );
    return OcrRoutingResult(
      disagrees || structure.hasMergedCells ? _flag(result) : result,
      disagrees || structure.hasMergedCells
          ? OcrRoute.structuralReview
          : OcrRoute.ruledGrid,
      structure: structure,
      reason: structure.hasMergedCells
          ? 'Đã phát hiện ô gộp. Hãy xác nhận số hàng tiêu đề; ô gộp trong dữ liệu cần tách trước khi nhập.'
          : disagrees
          ? 'Đường kẻ và vị trí chữ cho cấu trúc khác nhau.'
          : null,
    );
  }

  static OcrGrid _flag(OcrGrid grid) => grid.copyWith(
    cells: [
      for (final row in grid.cells)
        [
          for (final cell in row)
            cell.copyWith(
              risks: {...cell.risks, OcrRisk.structureDisagreement},
            ),
        ],
    ],
  );
}
