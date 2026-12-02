import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/workflow.dart';

/// Indexed disk-backed pagination and count queries for cell differences
/// and session summaries.
abstract final class ResultQueryRepository {
  static CellDifference mapRowToCellDifference(Map<String, Object?> row) {
    final statusName = row['status'] as String;
    final status = DecisionStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => DecisionStatus.different,
    );

    final kindAName = row['kind_a'] as String;
    final kindBName = row['kind_b'] as String;
    final kindA = CellKind.values.firstWhere(
      (k) => k.name == kindAName,
      orElse: () => CellKind.text,
    );
    final kindB = CellKind.values.firstWhere(
      (k) => k.name == kindBName,
      orElse: () => CellKind.text,
    );

    final rawA = row['raw_a'] as String?;
    final rawB = row['raw_b'] as String?;
    final normA = row['normalized_a'] as String?;
    final normB = row['normalized_b'] as String?;

    return CellDifference(
      id: row['id'] as String,
      rowA: row['row_a'] as String,
      rowB: row['row_b'] as String,
      mapping: FieldMapping(
        row['field_a'] as String,
        row['field_b'] as String,
      ),
      a: SourceCell(
        kindA,
        rawLexeme: rawA,
        imageDigest: row['image_digest_a'] as String?,
      ),
      b: SourceCell(
        kindB,
        rawLexeme: rawB,
        imageDigest: row['image_digest_b'] as String?,
      ),
      locationA: row['location_a'] as String?,
      locationB: row['location_b'] as String?,
      decision: ComparisonDecision(
        status: status,
        ruleId: (row['rule_id'] as String?) ?? 'default/comparison',
        explanation: row['explanation'] as String?,
        left: normA != null ? TextValue(normA) : null,
        right: normB != null ? TextValue(normB) : null,
      ),
    );
  }

  static Future<List<CellDifference>> queryCells(
    Database db, {
    required String sessionId,
    String? sheetPairId,
    DecisionStatus? statusFilter,
    int offset = 0,
    int limit = 12,
  }) async {
    final whereClauses = ['session_id = ?'];
    final whereArgs = <dynamic>[sessionId];

    if (sheetPairId != null) {
      whereClauses.add('sheet_pair_id = ?');
      whereArgs.add(sheetPairId);
    }

    if (statusFilter != null) {
      whereClauses.add('status = ?');
      whereArgs.add(statusFilter.name);
    }

    final rows = await db.query(
      'cell_differences',
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'row_order ASC',
      offset: offset,
      limit: limit,
    );

    return rows.map(mapRowToCellDifference).toList(growable: false);
  }

  static Future<int> countCells(
    Database db, {
    required String sessionId,
    String? sheetPairId,
    DecisionStatus? statusFilter,
  }) async {
    final whereClauses = ['session_id = ?'];
    final whereArgs = <dynamic>[sessionId];

    if (sheetPairId != null) {
      whereClauses.add('sheet_pair_id = ?');
      whereArgs.add(sheetPairId);
    }
    if (statusFilter != null) {
      whereClauses.add('status = ?');
      whereArgs.add(statusFilter.name);
    }

    final count = Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM cell_differences WHERE ${whereClauses.join(" AND ")}',
        whereArgs,
      ),
    );
    return count ?? 0;
  }
}
