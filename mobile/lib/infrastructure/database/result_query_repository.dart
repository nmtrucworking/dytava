import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/workflow.dart';

/// Fine-grained cell category filter that distinguishes Modified, Added, and
/// Removed cells at the SQLite query level (preventing UI-008 filter mismatch).
enum DiskCellCategoryFilter {
  allDifferencesAndUnresolved,
  modified,
  added,
  removed,
  unresolved,
  equivalent,
  same,
  allCells,
}

/// Exact per-unit cell counts computed directly in SQLite so large disk-backed
/// sessions never undercount or conflate cell statuses.
final class DiskSessionCategoryCounts {
  const DiskSessionCategoryCounts({
    required this.totalCells,
    required this.exactCount,
    required this.equivalentCount,
    required this.modifiedCount,
    required this.addedCellCount,
    required this.removedCellCount,
    required this.unresolvedCellCount,
  });

  final int totalCells;
  final int exactCount;
  final int equivalentCount;
  final int modifiedCount;
  final int addedCellCount;
  final int removedCellCount;
  final int unresolvedCellCount;

  int get differentCellCount =>
      modifiedCount + addedCellCount + removedCellCount;
  int get matchedCellCount => exactCount + equivalentCount;
}

/// Metadata describing a sheet's field ordering so Excel A1 addresses (e.g. B2)
/// and sheet names can be searched directly in SQLite.
final class DiskSheetSearchMeta {
  const DiskSheetSearchMeta({
    required this.sheetPairId,
    required this.sheetLabels,
    required this.fieldIdsA,
    required this.fieldIdsB,
  });

  final String? sheetPairId;
  final List<String> sheetLabels;
  final List<String> fieldIdsA;
  final List<String> fieldIdsB;
}

/// Indexed disk-backed pagination, search, and count queries for cell
/// differences and session summaries.
abstract final class ResultQueryRepository {
  static const String _sqlSideAEmpty =
      "(kind_a = 'missing' OR "
      "(kind_a = 'image' AND COALESCE(TRIM(image_digest_a), '') = '' AND COALESCE(TRIM(raw_a), '') = '') OR "
      "(kind_a NOT IN ('missing', 'image') AND raw_a IS NOT NULL AND TRIM(raw_a) = ''))";

  static const String _sqlSideBEmpty =
      "(kind_b = 'missing' OR "
      "(kind_b = 'image' AND COALESCE(TRIM(image_digest_b), '') = '' AND COALESCE(TRIM(raw_b), '') = '') OR "
      "(kind_b NOT IN ('missing', 'image') AND raw_b IS NOT NULL AND TRIM(raw_b) = ''))";

  static const String _sqlIsAdded =
      "(status = 'different' AND $_sqlSideAEmpty AND NOT $_sqlSideBEmpty)";

  static const String _sqlIsRemoved =
      "(status = 'different' AND NOT $_sqlSideAEmpty AND $_sqlSideBEmpty)";

  static const String _sqlIsModified =
      "(status = 'different' AND NOT ($_sqlSideAEmpty AND NOT $_sqlSideBEmpty) "
      "AND NOT (NOT $_sqlSideAEmpty AND $_sqlSideBEmpty))";

  static final RegExp _tokenSeparatorPattern = RegExp(r'[·!→↔]+');
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _a1CoordPattern = RegExp(r'^([a-z]{1,3})(\d+)$');

  /// Canonical check for whether a [SourceCell] is empty, shared between
  /// in-memory classification and SQLite row classification.
  static bool isStoredSourceCellEmpty(SourceCell cell) {
    if (cell.kind == CellKind.missing) return true;
    if (cell.contentIssue == 'PRIVACY_REDACTED') return false;
    if (cell.kind == CellKind.image) {
      final hasBytes = cell.imageBytes != null && cell.imageBytes!.isNotEmpty;
      final hasDigest =
          cell.imageDigest != null && cell.imageDigest!.trim().isNotEmpty;
      final hasLexeme =
          cell.rawLexeme != null && cell.rawLexeme!.trim().isNotEmpty;
      return !hasBytes && !hasDigest && !hasLexeme;
    }
    return cell.rawLexeme == null || cell.rawLexeme!.trim().isEmpty;
  }

  /// Classifies a [CellDifference] using the exact same rules as SQLite.
  static DiskCellCategoryFilter classifyCell(CellDifference cell) {
    return switch (cell.decision.status) {
      DecisionStatus.unresolved => DiskCellCategoryFilter.unresolved,
      DecisionStatus.equivalent => DiskCellCategoryFilter.equivalent,
      DecisionStatus.exact => DiskCellCategoryFilter.same,
      DecisionStatus.different => () {
        final aEmpty = isStoredSourceCellEmpty(cell.a);
        final bEmpty = isStoredSourceCellEmpty(cell.b);
        if (aEmpty && !bEmpty) return DiskCellCategoryFilter.added;
        if (!aEmpty && bEmpty) return DiskCellCategoryFilter.removed;
        return DiskCellCategoryFilter.modified;
      }(),
    };
  }

  /// Tokenizes a user search query consistently for both Dart and SQLite.
  static List<String> tokenizeSearchQuery(String? query) {
    if (query == null) return const [];
    final normalized = query
        .replaceAll(_tokenSeparatorPattern, ' ')
        .trim()
        .toLowerCase();
    if (normalized.isEmpty) return const [];
    return normalized
        .split(_whitespacePattern)
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
  }

  /// Searchable bilingual keywords for a cell's category.
  static String categoryKeywords(DiskCellCategoryFilter category) =>
      switch (category) {
        DiskCellCategoryFilter.modified => 'đã sửa modified',
        DiskCellCategoryFilter.added => 'thêm mới ô thêm added',
        DiskCellCategoryFilter.removed => 'đã xóa deleted removed',
        DiskCellCategoryFilter.unresolved =>
          'cần xem xét cần xác minh ô chưa xác định chưa giải quyết unresolved needs review',
        DiskCellCategoryFilter.equivalent => 'tương đương equivalent',
        DiskCellCategoryFilter.same => 'trùng khớp same exact match',
        DiskCellCategoryFilter.allDifferencesAndUnresolved ||
        DiskCellCategoryFilter.allCells => '',
      };

  static int? _parseColumnLettersZeroBased(String letters) {
    var col = 0;
    for (var i = 0; i < letters.length; i++) {
      final code = letters.codeUnitAt(i);
      if (code < 97 || code > 122) return null;
      col = col * 26 + (code - 96);
    }
    return col <= 0 ? null : col - 1;
  }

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
    final imageDigestA = row['image_digest_a'] as String?;
    final imageDigestB = row['image_digest_b'] as String?;
    final redactedA =
        rawA == null &&
        kindA != CellKind.missing &&
        !(kindA == CellKind.image &&
            imageDigestA != null &&
            imageDigestA.trim().isNotEmpty);
    final redactedB =
        rawB == null &&
        kindB != CellKind.missing &&
        !(kindB == CellKind.image &&
            imageDigestB != null &&
            imageDigestB.trim().isNotEmpty);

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
        imageDigest: imageDigestA,
        contentIssue: redactedA ? 'PRIVACY_REDACTED' : null,
      ),
      b: SourceCell(
        kindB,
        rawLexeme: rawB,
        imageDigest: imageDigestB,
        contentIssue: redactedB ? 'PRIVACY_REDACTED' : null,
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

  static String? _sqlClauseForCategory(DiskCellCategoryFilter category) =>
      switch (category) {
        DiskCellCategoryFilter.allDifferencesAndUnresolved =>
          "status IN ('different', 'unresolved')",
        DiskCellCategoryFilter.modified => _sqlIsModified,
        DiskCellCategoryFilter.added => _sqlIsAdded,
        DiskCellCategoryFilter.removed => _sqlIsRemoved,
        DiskCellCategoryFilter.unresolved => "status = 'unresolved'",
        DiskCellCategoryFilter.equivalent => "status = 'equivalent'",
        DiskCellCategoryFilter.same => "status = 'exact'",
        DiskCellCategoryFilter.allCells => null,
      };

  static String _escapeLike(String input) =>
      input.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

  static List<String> _caseVariants(String lowerToken) {
    final variants = <String>{lowerToken};
    final upper = lowerToken.toUpperCase();
    variants.add(upper);
    if (lowerToken.isNotEmpty) {
      variants.add(lowerToken[0].toUpperCase() + lowerToken.substring(1));
    }
    return variants.toList(growable: false);
  }

  static void _buildWhere({
    required String sessionId,
    required String? sheetPairId,
    required DecisionStatus? statusFilter,
    required DiskCellCategoryFilter? categoryFilter,
    required String? searchQuery,
    required List<DiskSheetSearchMeta>? sheetSearchMeta,
    required List<String> whereClauses,
    required List<Object?> whereArgs,
  }) {
    whereClauses.add('session_id = ?');
    whereArgs.add(sessionId);

    if (sheetPairId != null) {
      whereClauses.add('sheet_pair_id = ?');
      whereArgs.add(sheetPairId);
    }

    if (categoryFilter != null) {
      final clause = _sqlClauseForCategory(categoryFilter);
      if (clause != null) {
        whereClauses.add(clause);
      }
    } else if (statusFilter != null) {
      whereClauses.add('status = ?');
      whereArgs.add(statusFilter.name);
    }

    final tokens = tokenizeSearchQuery(searchQuery);
    if (tokens.isEmpty) return;

    const matchableCategories = [
      DiskCellCategoryFilter.modified,
      DiskCellCategoryFilter.added,
      DiskCellCategoryFilter.removed,
      DiskCellCategoryFilter.unresolved,
      DiskCellCategoryFilter.equivalent,
      DiskCellCategoryFilter.same,
    ];

    for (final token in tokens) {
      final tokenSubclauses = <String>[];
      final variants = _caseVariants(token);

      for (final col in const [
        'raw_a',
        'raw_b',
        'normalized_a',
        'normalized_b',
        'explanation',
        'field_a',
        'field_b',
        'row_a',
        'row_b',
        'location_a',
        'location_b',
      ]) {
        tokenSubclauses.add(
          "LOWER(COALESCE($col, '')) LIKE ? ESCAPE '\\'",
        );
        whereArgs.add('%${_escapeLike(token)}%');
        if (variants.length > 1 && token.runes.any((r) => r > 127)) {
          for (final v in variants.skip(1)) {
            tokenSubclauses.add("COALESCE($col, '') LIKE ? ESCAPE '\\'");
            whereArgs.add('%${_escapeLike(v)}%');
          }
        }
      }

      // Match diff category labels (e.g. "đã sửa", "modified", "thêm mới", "added")
      for (final cat in matchableCategories) {
        if (categoryKeywords(cat).contains(token)) {
          final catSql = _sqlClauseForCategory(cat);
          if (catSql != null) {
            tokenSubclauses.add(catSql);
          }
        }
      }

      // Match sheet names and Excel A1 coordinates (e.g. "B2" -> col index 1, row 2)
      if (sheetSearchMeta != null && sheetSearchMeta.isNotEmpty) {
        for (final meta in sheetSearchMeta) {
          if (meta.sheetLabels.any((l) => l.toLowerCase().contains(token))) {
            if (meta.sheetPairId == null) {
              tokenSubclauses.add('sheet_pair_id IS NULL');
            } else {
              tokenSubclauses.add('sheet_pair_id = ?');
              whereArgs.add(meta.sheetPairId);
            }
          }
        }

        final a1Match = _a1CoordPattern.firstMatch(token);
        if (a1Match != null) {
          final colIdx = _parseColumnLettersZeroBased(a1Match.group(1)!);
          final rowNum = int.tryParse(a1Match.group(2)!);
          if (colIdx != null && rowNum != null && rowNum >= 1) {
            final recordOrd = rowNum - 1;
            for (final meta in sheetSearchMeta) {
              final sheetCond = meta.sheetPairId == null
                  ? 'sheet_pair_id IS NULL'
                  : 'sheet_pair_id = ?';

              if (colIdx < meta.fieldIdsA.length) {
                final fieldA = meta.fieldIdsA[colIdx];
                tokenSubclauses.add(
                  "($sheetCond AND field_a = ? AND ("
                  "LOWER(COALESCE(location_a, '')) LIKE ? ESCAPE '\\' OR "
                  "LOWER(COALESCE(location_a, '')) LIKE ? ESCAPE '\\'))",
                );
                if (meta.sheetPairId != null) whereArgs.add(meta.sheetPairId);
                whereArgs.add(fieldA);
                whereArgs.add('%!r$rowNum/%');
                whereArgs.add('%/record-$recordOrd/%');
              }

              if (colIdx < meta.fieldIdsB.length) {
                final fieldB = meta.fieldIdsB[colIdx];
                tokenSubclauses.add(
                  "($sheetCond AND field_b = ? AND ("
                  "LOWER(COALESCE(location_b, '')) LIKE ? ESCAPE '\\' OR "
                  "LOWER(COALESCE(location_b, '')) LIKE ? ESCAPE '\\'))",
                );
                if (meta.sheetPairId != null) whereArgs.add(meta.sheetPairId);
                whereArgs.add(fieldB);
                whereArgs.add('%!r$rowNum/%');
                whereArgs.add('%/record-$recordOrd/%');
              }
            }
          }
        }
      }

      whereClauses.add('(${tokenSubclauses.join(' OR ')})');
    }
  }

  static Future<List<CellDifference>> queryCells(
    Database db, {
    required String sessionId,
    String? sheetPairId,
    DecisionStatus? statusFilter,
    DiskCellCategoryFilter? categoryFilter,
    String? searchQuery,
    List<DiskSheetSearchMeta>? sheetSearchMeta,
    int offset = 0,
    int limit = 50,
  }) async {
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];
    _buildWhere(
      sessionId: sessionId,
      sheetPairId: sheetPairId,
      statusFilter: statusFilter,
      categoryFilter: categoryFilter,
      searchQuery: searchQuery,
      sheetSearchMeta: sheetSearchMeta,
      whereClauses: whereClauses,
      whereArgs: whereArgs,
    );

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
    DiskCellCategoryFilter? categoryFilter,
    String? searchQuery,
    List<DiskSheetSearchMeta>? sheetSearchMeta,
  }) async {
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];
    _buildWhere(
      sessionId: sessionId,
      sheetPairId: sheetPairId,
      statusFilter: statusFilter,
      categoryFilter: categoryFilter,
      searchQuery: searchQuery,
      sheetSearchMeta: sheetSearchMeta,
      whereClauses: whereClauses,
      whereArgs: whereArgs,
    );

    final count = Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM cell_differences WHERE ${whereClauses.join(" AND ")}',
        whereArgs,
      ),
    );
    return count ?? 0;
  }

  static Future<CellDifference?> queryCellById(
    Database db, {
    required String sessionId,
    required String cellId,
  }) async {
    final rows = await db.query(
      'cell_differences',
      where: 'session_id = ? AND id = ?',
      whereArgs: [sessionId, cellId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return mapRowToCellDifference(rows.first);
  }

  /// Computes all cell category counts in a single SQLite pass.
  static Future<DiskSessionCategoryCounts> queryCategoryCounts(
    Database db, {
    required String sessionId,
    String? sheetPairId,
  }) async {
    final where = sheetPairId == null
        ? 'session_id = ?'
        : 'session_id = ? AND sheet_pair_id = ?';
    final args = sheetPairId == null ? [sessionId] : [sessionId, sheetPairId];

    final rows = await db.rawQuery('''
      SELECT
        COUNT(*) AS total_cells,
        COALESCE(SUM(CASE WHEN status = 'exact' THEN 1 ELSE 0 END), 0) AS exact_cnt,
        COALESCE(SUM(CASE WHEN status = 'equivalent' THEN 1 ELSE 0 END), 0) AS equiv_cnt,
        COALESCE(SUM(CASE WHEN $_sqlIsModified THEN 1 ELSE 0 END), 0) AS mod_cnt,
        COALESCE(SUM(CASE WHEN $_sqlIsAdded THEN 1 ELSE 0 END), 0) AS add_cnt,
        COALESCE(SUM(CASE WHEN $_sqlIsRemoved THEN 1 ELSE 0 END), 0) AS rem_cnt,
        COALESCE(SUM(CASE WHEN status = 'unresolved' THEN 1 ELSE 0 END), 0) AS unres_cnt
      FROM cell_differences
      WHERE $where
    ''', args);

    if (rows.isEmpty) {
      return const DiskSessionCategoryCounts(
        totalCells: 0,
        exactCount: 0,
        equivalentCount: 0,
        modifiedCount: 0,
        addedCellCount: 0,
        removedCellCount: 0,
        unresolvedCellCount: 0,
      );
    }
    final r = rows.first;
    return DiskSessionCategoryCounts(
      totalCells: (r['total_cells'] as num?)?.toInt() ?? 0,
      exactCount: (r['exact_cnt'] as num?)?.toInt() ?? 0,
      equivalentCount: (r['equiv_cnt'] as num?)?.toInt() ?? 0,
      modifiedCount: (r['mod_cnt'] as num?)?.toInt() ?? 0,
      addedCellCount: (r['add_cnt'] as num?)?.toInt() ?? 0,
      removedCellCount: (r['rem_cnt'] as num?)?.toInt() ?? 0,
      unresolvedCellCount: (r['unres_cnt'] as num?)?.toInt() ?? 0,
    );
  }
}
