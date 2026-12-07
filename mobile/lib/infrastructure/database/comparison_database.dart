import 'dart:convert';
import 'dart:io';

import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../domain/workflow.dart';
import 'result_query_repository.dart';
import 'session_serializer.dart';

export 'result_query_repository.dart';
export 'session_serializer.dart';

/// Metadata summary of a persisted comparison session for fast home/history rendering.
final class SavedSessionSummary {
  const SavedSessionSummary({
    required this.sessionId,
    required this.labelA,
    required this.labelB,
    required this.formatA,
    required this.formatB,
    required this.totalCells,
    required this.exactCount,
    required this.equivalentCount,
    required this.differentCount,
    required this.unresolvedCount,
    required this.matchedRecords,
    required this.durationMs,
    required this.createdAt,
    this.isActive = false,
    this.retentionExtended = false,
  });

  final String sessionId;
  final String labelA;
  final String labelB;
  final SourceFormat formatA;
  final SourceFormat formatB;
  final int totalCells;
  final int exactCount;
  final int equivalentCount;
  final int differentCount;
  final int unresolvedCount;
  final int matchedRecords;
  final int durationMs;
  final DateTime createdAt;
  final bool isActive;
  final bool retentionExtended;

  DateTime get expiresAt =>
      createdAt.add(Duration(days: retentionExtended ? 11 : 7));
  bool isExpiringSoon(DateTime now) =>
      expiresAt.isAfter(now) &&
      expiresAt.difference(now) <= const Duration(hours: 6);
  bool canExtend(DateTime now) => !retentionExtended && isExpiringSoon(now);

  double? get agreementRate =>
      totalCells == 0 ? null : (exactCount + equivalentCount) / totalCells;

  double? get exactRate => totalCells == 0 ? null : exactCount / totalCells;
}

/// Only file labels and timestamps survive automatic deletion; never cell data.
final class RecentDeletionNote {
  const RecentDeletionNote({
    required this.labelA,
    required this.labelB,
    required this.createdAt,
    required this.deletedAt,
  });
  final String labelA;
  final String labelB;
  final DateTime createdAt;
  final DateTime deletedAt;
}

/// Durable, memory-guarded SQLite engine for Dytava Mobile.
///
/// Tuned specifically for:
/// 1. Devices under multi-app memory pressure (low RSS, WAL mode, bounded page cache).
/// 2. Large spreadsheet files (batching inserts, chunked streaming, indexed pagination).
/// 3. Zero UI jank (asynchronous non-blocking execution, fast keyset/windowed query).
/// 4. Privacy & data retention controls (raw cell persistence enabled by default so recent sessions restore full diff details, with optional opt-out in Settings).
final class ComparisonDatabase {
  ComparisonDatabase._();
  static final ComparisonDatabase instance = ComparisonDatabase._();

  Database? _db;
  DatabaseFactory? _factory;
  String? _dbPath;

  /// Controls whether completed sessions are automatically saved to SQLite.
  bool autoSaveHistory = true;

  /// Controls whether raw cell values (`raw_a`, `raw_b`, `data_a_json`, `data_b_json`)
  /// are persisted in SQLite so reopening recent comparisons displays full change details.
  /// Defaults to `false` per NFR-PRIV-01 (Data Minimization); users may opt in via
  /// App Settings -> Local storage.
  bool persistRawCellValues = false;

  /// True only when the user explicitly toggled [persistRawCellValues] in Settings,
  /// distinguishing explicit opt-in from legacy implicit defaults.
  bool persistRawUserExplicit = false;

  /// Maximum number of saved comparison sessions retained in SQLite.
  int maxRetainedSessions = 10;

  /// Persisted UI theme mode preference (`system`, `light`, or `dark`).
  String themeMode = 'system';

  /// Last storage warning/error message if a background SQLite operation fails.
  String? lastPersistenceWarning;

  /// Custom initialization for testing or explicit paths.
  Future<void> init({
    String? customPath,
    DatabaseFactory? customFactory,
  }) async {
    if (_db != null && _db!.isOpen) return;
    _factory = customFactory;
    _dbPath = customPath;
    await database;
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _open();
    await _ensurePreferencesTableAndLoad(_db!);
    return _db!;
  }

  Future<Database> _open() async {
    DatabaseFactory factory;
    String dbPath;

    if (_factory != null) {
      factory = _factory!;
      dbPath = _dbPath ?? inMemoryDatabasePath;
    } else if (kIsWeb) {
      sqfliteFfiInit();
      factory = databaseFactoryFfi;
      dbPath = _dbPath ?? inMemoryDatabasePath;
    } else if (Platform.isLinux || Platform.isMacOS || Platform.isWindows) {
      sqfliteFfiInit();
      factory = databaseFactoryFfi;
      if (_dbPath != null) {
        dbPath = _dbPath!;
      } else if (Platform.environment.containsKey('FLUTTER_TEST')) {
        // Keep host tests in memory without making the desktop FFI backend
        // reachable from an Android release through a runtime env check.
        dbPath = inMemoryDatabasePath;
      } else {
        try {
          final dir = await getApplicationSupportDirectory();
          dbPath = p.join(dir.path, 'dytava_mobile.db');
        } catch (_) {
          dbPath = inMemoryDatabasePath;
        }
      }
    } else {
      factory = databaseFactory;
      if (_dbPath != null) {
        dbPath = _dbPath!;
      } else {
        try {
          final dir = await getApplicationDocumentsDirectory();
          dbPath = p.join(dir.path, 'dytava_mobile.db');
        } catch (_) {
          dbPath = inMemoryDatabasePath;
        }
      }
    }

    return await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              'ALTER TABLE comparison_sessions ADD COLUMN retention_extended INTEGER NOT NULL DEFAULT 0',
            );
            await _createRetentionSchema(db);
          }
        },
        onCreate: _createSchema,
        onConfigure: _configurePragmas,
      ),
    );
  }

  Future<void> _ensurePreferencesTableAndLoad(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_preferences (
        pref_key TEXT PRIMARY KEY,
        pref_value TEXT NOT NULL
      );
    ''');
    final rows = await db.query('app_preferences');
    bool? loadedPersistRaw;
    bool loadedExplicitFlag = false;
    for (final r in rows) {
      final k = r['pref_key'] as String?;
      final v = r['pref_value'] as String?;
      if (k == 'auto_save_history' && v != null) {
        autoSaveHistory = v == 'true' || v == '1';
      } else if (k == 'persist_raw_cell_values' && v != null) {
        loadedPersistRaw = v == 'true' || v == '1';
      } else if (k == 'persist_raw_user_explicit' && v != null) {
        loadedExplicitFlag = v == 'true' || v == '1';
      } else if (k == 'max_retained_sessions' && v != null) {
        final parsed = int.tryParse(v);
        if (parsed != null && parsed >= 1) {
          maxRetainedSessions = parsed;
        }
      } else if (k == 'theme_mode' &&
          (v == 'system' || v == 'light' || v == 'dark')) {
        themeMode = v!;
      }
    }
    persistRawUserExplicit = loadedExplicitFlag;
    // Honor `true` only when explicitly opted in by the user; legacy implicit
    // `true` rows migrate non-destructively to `false` without deleting existing sessions.
    persistRawCellValues =
        loadedExplicitFlag && (loadedPersistRaw ?? false);
  }

  /// Durably saves the selected UI theme mode (`system`, `light`, or `dark`) to SQLite.
  Future<void> saveThemePreference(String mode) async {
    if (mode != 'system' && mode != 'light' && mode != 'dark') return;
    themeMode = mode;
    final db = await database;
    await db.insert(
      'app_preferences',
      {'pref_key': 'theme_mode', 'pref_value': themeMode},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Durably saves privacy and retention preferences to SQLite so they survive app restarts.
  /// Only updates `persist_raw_cell_values` and marks `persist_raw_user_explicit`
  /// when [persistRaw] is explicitly provided, and never deletes existing saved sessions.
  Future<void> savePrivacyPreferences({
    bool? autoSave,
    bool? persistRaw,
    int? maxRetained,
  }) async {
    if (autoSave != null) autoSaveHistory = autoSave;
    if (persistRaw != null) {
      persistRawCellValues = persistRaw;
      persistRawUserExplicit = true;
    }
    if (maxRetained != null) maxRetainedSessions = maxRetained.clamp(1, 100);
    final db = await database;
    await db.transaction((txn) async {
      if (autoSave != null) {
        await txn.insert('app_preferences', {
          'pref_key': 'auto_save_history',
          'pref_value': autoSaveHistory ? 'true' : 'false',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (persistRaw != null) {
        await txn.insert('app_preferences', {
          'pref_key': 'persist_raw_cell_values',
          'pref_value': persistRawCellValues ? 'true' : 'false',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.insert('app_preferences', {
          'pref_key': 'persist_raw_user_explicit',
          'pref_value': 'true',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (maxRetained != null) {
        await txn.insert('app_preferences', {
          'pref_key': 'max_retained_sessions',
          'pref_value': '$maxRetainedSessions',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  /// Reloads privacy and retention preferences from SQLite.
  Future<void> loadPrivacyPreferences() async {
    final db = await database;
    await _ensurePreferencesTableAndLoad(db);
  }

  /// Calculates actual local storage usage in bytes (on-disk SQLite files + stored records).
  Future<int> getStorageUsageBytes() async {
    final db = await database;
    int diskBytes = 0;

    final path = db.path;
    if (path != inMemoryDatabasePath && !kIsWeb) {
      for (final suffix in ['', '-wal', '-shm']) {
        try {
          final file = File('$path$suffix');
          if (await file.exists()) {
            diskBytes += await file.length();
          }
        } catch (_) {}
      }
    }

    if (diskBytes > 0) {
      final sessionCount = await countSessions();
      if (sessionCount == 0) return 0;
      return diskBytes;
    }

    int payloadBytes = 0;
    try {
      final sessionRows = await db.rawQuery('''
        SELECT
          COUNT(*) AS cnt,
          COALESCE(SUM(LENGTH(session_id) + LENGTH(label_a) + LENGTH(label_b) + COALESCE(LENGTH(plan_json), 0) + 128), 0) AS sz
        FROM comparison_sessions
      ''');
      final sessionCnt = (sessionRows.first['cnt'] as num?)?.toInt() ?? 0;
      if (sessionCnt == 0) return 0;
      payloadBytes += (sessionRows.first['sz'] as num?)?.toInt() ?? 0;

      final cellRows = await db.rawQuery('''
        SELECT COALESCE(SUM(
          LENGTH(id) + LENGTH(row_a) + LENGTH(row_b) + LENGTH(field_a) + LENGTH(field_b) +
          COALESCE(LENGTH(raw_a), 0) + COALESCE(LENGTH(raw_b), 0) +
          COALESCE(LENGTH(normalized_a), 0) + COALESCE(LENGTH(normalized_b), 0) +
          COALESCE(LENGTH(explanation), 0) + COALESCE(LENGTH(location_a), 0) +
          COALESCE(LENGTH(location_b), 0) + 96
        ), 0) AS sz
        FROM cell_differences
      ''');
      payloadBytes += (cellRows.first['sz'] as num?)?.toInt() ?? 0;

      final alignedRows = await db.rawQuery('''
        SELECT COALESCE(SUM(
          COALESCE(LENGTH(data_a_json), 0) + COALESCE(LENGTH(data_b_json), 0) + LENGTH(rationale) + 64
        ), 0) AS sz
        FROM aligned_rows
      ''');
      payloadBytes += (alignedRows.first['sz'] as num?)?.toInt() ?? 0;
    } catch (_) {}

    return payloadBytes;
  }

  static Future<void> _configurePragmas(Database db) async {
    await db.execute('PRAGMA journal_mode = WAL;');
    await db.execute('PRAGMA synchronous = NORMAL;');
    await db.execute('PRAGMA cache_size = -8000;');
    await db.execute('PRAGMA temp_store = FILE;');
    await db.execute('PRAGMA busy_timeout = 5000;');
  }

  static Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_preferences (
        pref_key TEXT PRIMARY KEY,
        pref_value TEXT NOT NULL
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS comparison_sessions (
        session_id TEXT PRIMARY KEY,
        label_a TEXT NOT NULL,
        label_b TEXT NOT NULL,
        format_a TEXT NOT NULL,
        format_b TEXT NOT NULL,
        matching_mode TEXT NOT NULL,
        direction TEXT NOT NULL,
        total_cells INTEGER NOT NULL,
        exact_count INTEGER NOT NULL,
        equivalent_count INTEGER NOT NULL,
        different_count INTEGER NOT NULL,
        unresolved_count INTEGER NOT NULL,
        matched_records INTEGER NOT NULL,
        duration_ms INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        is_active INTEGER DEFAULT 1,
        retention_extended INTEGER NOT NULL DEFAULT 0,
        plan_json TEXT
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cell_differences (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        sheet_pair_id TEXT,
        row_a TEXT NOT NULL,
        row_b TEXT NOT NULL,
        field_a TEXT NOT NULL,
        field_b TEXT NOT NULL,
        kind_a TEXT NOT NULL,
        kind_b TEXT NOT NULL,
        raw_a TEXT,
        raw_b TEXT,
        normalized_a TEXT,
        normalized_b TEXT,
        status TEXT NOT NULL,
        rule_id TEXT,
        explanation TEXT,
        location_a TEXT,
        location_b TEXT,
        image_digest_a TEXT,
        image_digest_b TEXT,
        row_order INTEGER NOT NULL,
        FOREIGN KEY (session_id) REFERENCES comparison_sessions(session_id) ON DELETE CASCADE
      );
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_cell_session_status
      ON cell_differences(session_id, status, row_order);
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_cell_session_sheet
      ON cell_differences(session_id, sheet_pair_id, row_order);
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS aligned_rows (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id TEXT NOT NULL,
        sheet_pair_id TEXT,
        row_order INTEGER NOT NULL,
        row_a_id TEXT,
        row_b_id TEXT,
        rationale TEXT NOT NULL,
        status TEXT NOT NULL,
        unresolved INTEGER NOT NULL,
        data_a_json TEXT,
        data_b_json TEXT,
        FOREIGN KEY (session_id) REFERENCES comparison_sessions(session_id) ON DELETE CASCADE
      );
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_aligned_session
      ON aligned_rows(session_id, row_order);
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS structural_changes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id TEXT NOT NULL,
        sheet_pair_id TEXT,
        kind TEXT NOT NULL,
        side TEXT NOT NULL,
        record_id TEXT NOT NULL,
        FOREIGN KEY (session_id) REFERENCES comparison_sessions(session_id) ON DELETE CASCADE
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS unresolved_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id TEXT NOT NULL,
        reason TEXT NOT NULL,
        records_a_json TEXT NOT NULL,
        records_b_json TEXT NOT NULL,
        FOREIGN KEY (session_id) REFERENCES comparison_sessions(session_id) ON DELETE CASCADE
      );
    ''');
    await _createRetentionSchema(db);
  }

  static Future<void> _createRetentionSchema(DatabaseExecutor db) async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS recent_deletion_note ('
      'id INTEGER PRIMARY KEY CHECK (id = 1), label_a TEXT NOT NULL, '
      'label_b TEXT NOT NULL, created_at INTEGER NOT NULL, deleted_at INTEGER NOT NULL)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_session_expiry '
      'ON comparison_sessions(created_at, retention_extended)',
    );
  }

  /// Saves a complete [ComparisonResult] in batches of 1,000 rows, including full
  /// workbook sheet pairs, field metadata, aligned rows, and configuration.
  Future<void> saveSession({
    required ComparisonResult result,
    required String labelA,
    required String labelB,
    required SourceFormat formatA,
    required SourceFormat formatB,
    required ComparisonConfiguration config,
    bool autoPrune = true,
    bool? persistRawOverride,
  }) async {
    if (!autoSaveHistory) return;
    final db = await database;
    lastPersistenceWarning = null;
    final storeRaw = persistRawOverride ?? persistRawCellValues;

    final cellSheetPairMap = <String, String?>{};
    if (result.sheetResults.isNotEmpty) {
      for (final sr in result.sheetResults) {
        final pairId = sr.sheetPair?.id;
        for (final c in sr.cells) {
          cellSheetPairMap[c.id] = pairId;
        }
      }
    }

    final planPayload = SessionSerializer.buildPlanPayload(
      result: result,
      config: config,
      persistRawCellValues: storeRaw,
    );

    await db.transaction((txn) async {
      await txn.update('comparison_sessions', {'is_active': 0});

      await txn.insert('comparison_sessions', {
        'session_id': result.id,
        'label_a': labelA,
        'label_b': labelB,
        'format_a': formatA.name,
        'format_b': formatB.name,
        'matching_mode': config.mode.name,
        'direction': config.direction.name,
        'total_cells': result.cells.length,
        'exact_count': result.count(DecisionStatus.exact),
        'equivalent_count': result.count(DecisionStatus.equivalent),
        'different_count': result.count(DecisionStatus.different),
        'unresolved_count': result.count(DecisionStatus.unresolved),
        'matched_records': result.matchedRecords,
        'duration_ms': result.durationMs,
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'is_active': 1,
        'plan_json': jsonEncode(planPayload),
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      await txn.delete(
        'cell_differences',
        where: 'session_id = ?',
        whereArgs: [result.id],
      );
      await txn.delete(
        'aligned_rows',
        where: 'session_id = ?',
        whereArgs: [result.id],
      );
      await txn.delete(
        'structural_changes',
        where: 'session_id = ?',
        whereArgs: [result.id],
      );
      await txn.delete(
        'unresolved_records',
        where: 'session_id = ?',
        whereArgs: [result.id],
      );

      const batchSize = 1000;
      var batch = txn.batch();
      var countInBatch = 0;

      for (var i = 0; i < result.cells.length; i++) {
        final c = result.cells[i];
        final pairId = cellSheetPairMap[c.id] ?? result.sheetPair?.id;
        final aEmpty = ResultQueryRepository.isStoredSourceCellEmpty(c.a);
        final bEmpty = ResultQueryRepository.isStoredSourceCellEmpty(c.b);
        batch.insert('cell_differences', {
          'id': c.id,
          'session_id': result.id,
          'sheet_pair_id': pairId,
          'row_a': c.rowA,
          'row_b': c.rowB,
          'field_a': c.mapping.fieldA,
          'field_b': c.mapping.fieldB,
          'kind_a': aEmpty ? CellKind.missing.name : c.a.kind.name,
          'kind_b': bEmpty ? CellKind.missing.name : c.b.kind.name,
          'raw_a': storeRaw ? c.a.rawLexeme : null,
          'raw_b': storeRaw ? c.b.rawLexeme : null,
          'normalized_a': storeRaw ? c.decision.left?.label : null,
          'normalized_b': storeRaw ? c.decision.right?.label : null,
          'status': c.decision.status.name,
          'rule_id': c.decision.ruleId,
          'explanation': c.decision.explanation,
          'location_a': c.locationA,
          'location_b': c.locationB,
          'image_digest_a': c.a.imageDigest,
          'image_digest_b': c.b.imageDigest,
          'row_order': i,
        }, conflictAlgorithm: ConflictAlgorithm.replace);

        countInBatch++;
        if (countInBatch >= batchSize) {
          await batch.commit(noResult: true);
          batch = txn.batch();
          countInBatch = 0;
        }
      }
      if (countInBatch > 0) {
        await batch.commit(noResult: true);
      }

      batch = txn.batch();
      countInBatch = 0;
      final alignedSources = result.sheetResults.isNotEmpty
          ? [
              for (final sr in result.sheetResults)
                for (final r in sr.alignedRows) (sr.sheetPair?.id, r),
            ]
          : [for (final r in result.alignedRows) (result.sheetPair?.id, r)];
      for (var i = 0; i < alignedSources.length; i++) {
        final (pairId, r) = alignedSources[i];
        batch.insert('aligned_rows', {
          'session_id': result.id,
          'sheet_pair_id': pairId,
          'row_order': i,
          'row_a_id': r.a?.id,
          'row_b_id': r.b?.id,
          'rationale': r.rationale,
          'status': r.status.name,
          'unresolved': r.unresolved ? 1 : 0,
          'data_a_json': (!storeRaw || r.a == null)
              ? null
              : jsonEncode({
                  'ordinal': r.a!.ordinal,
                  'cells': {
                    for (final e in r.a!.cells.entries)
                      e.key: e.value.rawLexeme,
                  },
                  'locations': r.a!.locations,
                }),
          'data_b_json': (!storeRaw || r.b == null)
              ? null
              : jsonEncode({
                  'ordinal': r.b!.ordinal,
                  'cells': {
                    for (final e in r.b!.cells.entries)
                      e.key: e.value.rawLexeme,
                  },
                  'locations': r.b!.locations,
                }),
        });

        countInBatch++;
        if (countInBatch >= batchSize) {
          await batch.commit(noResult: true);
          batch = txn.batch();
          countInBatch = 0;
        }
      }
      if (countInBatch > 0) {
        await batch.commit(noResult: true);
      }

      final structuralSources = result.sheetResults.isNotEmpty
          ? [
              for (final sr in result.sheetResults)
                for (final s in sr.structural) (sr.sheetPair?.id, s),
            ]
          : [for (final s in result.structural) (result.sheetPair?.id, s)];
      if (structuralSources.isNotEmpty) {
        batch = txn.batch();
        for (final (pairId, s) in structuralSources) {
          batch.insert('structural_changes', {
            'session_id': result.id,
            'sheet_pair_id': pairId,
            'kind': s.kind,
            'side': s.side.name,
            'record_id': s.recordId,
          });
        }
        await batch.commit(noResult: true);
      }

      if (result.unresolvedRecords.isNotEmpty) {
        batch = txn.batch();
        for (final u in result.unresolvedRecords) {
          batch.insert('unresolved_records', {
            'session_id': result.id,
            'reason': u.reason,
            'records_a_json': jsonEncode(u.recordsA),
            'records_b_json': jsonEncode(u.recordsB),
          });
        }
        await batch.commit(noResult: true);
      }
    });

    if (autoPrune) {
      await purgeExpiredSessions();
    }
  }

  /// Fast indexed pagination query: loads only [limit] cell differences from disk.
  Future<List<CellDifference>> queryCells({
    required String sessionId,
    String? sheetPairId,
    DecisionStatus? statusFilter,
    DiskCellCategoryFilter? categoryFilter,
    String? searchQuery,
    List<DiskSheetSearchMeta>? sheetSearchMeta,
    int offset = 0,
    int limit = 50,
  }) async {
    final db = await database;
    return ResultQueryRepository.queryCells(
      db,
      sessionId: sessionId,
      sheetPairId: sheetPairId,
      statusFilter: statusFilter,
      categoryFilter: categoryFilter,
      searchQuery: searchQuery,
      sheetSearchMeta: sheetSearchMeta,
      offset: offset,
      limit: limit,
    );
  }

  /// Counts matching cell records without loading entities into RAM.
  Future<int> countCells({
    required String sessionId,
    String? sheetPairId,
    DecisionStatus? statusFilter,
    DiskCellCategoryFilter? categoryFilter,
    String? searchQuery,
    List<DiskSheetSearchMeta>? sheetSearchMeta,
  }) async {
    final db = await database;
    return ResultQueryRepository.countCells(
      db,
      sessionId: sessionId,
      sheetPairId: sheetPairId,
      statusFilter: statusFilter,
      categoryFilter: categoryFilter,
      searchQuery: searchQuery,
      sheetSearchMeta: sheetSearchMeta,
    );
  }

  /// Queries a single cell difference by ID from SQLite disk storage.
  Future<CellDifference?> queryCellById({
    required String sessionId,
    required String cellId,
  }) async {
    final db = await database;
    return ResultQueryRepository.queryCellById(
      db,
      sessionId: sessionId,
      cellId: cellId,
    );
  }

  /// Computes exact category counts (exact, equivalent, modified, added,
  /// removed, unresolved) directly in SQLite.
  Future<DiskSessionCategoryCounts> queryCategoryCounts({
    required String sessionId,
    String? sheetPairId,
  }) async {
    final db = await database;
    return ResultQueryRepository.queryCategoryCounts(
      db,
      sessionId: sessionId,
      sheetPairId: sheetPairId,
    );
  }

  /// Returns total count of comparison sessions.
  Future<int> countSessions() async {
    await purgeExpiredSessions();
    final db = await database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM comparison_sessions'),
    );
    return count ?? 0;
  }

  /// Retrieves summary of recent comparison sessions.
  Future<List<SavedSessionSummary>> listRecentSessions({
    int limit = 10,
    int offset = 0,
  }) async {
    await purgeExpiredSessions();
    final db = await database;
    final rows = await db.query(
      'comparison_sessions',
      columns: [
        'session_id',
        'label_a',
        'label_b',
        'format_a',
        'format_b',
        'total_cells',
        'exact_count',
        'equivalent_count',
        'different_count',
        'unresolved_count',
        'matched_records',
        'duration_ms',
        'created_at',
        'is_active',
        'retention_extended',
      ],
      orderBy: 'created_at DESC',
      limit: limit,
      offset: offset,
    );

    return rows.map((r) {
      final fmtAName = r['format_a'] as String;
      final fmtBName = r['format_b'] as String;

      return SavedSessionSummary(
        sessionId: r['session_id'] as String,
        labelA: r['label_a'] as String,
        labelB: r['label_b'] as String,
        formatA: SourceFormat.values.firstWhere(
          (f) => f.name == fmtAName,
          orElse: () => SourceFormat.csv,
        ),
        formatB: SourceFormat.values.firstWhere(
          (f) => f.name == fmtBName,
          orElse: () => SourceFormat.csv,
        ),
        totalCells: r['total_cells'] as int,
        exactCount: r['exact_count'] as int,
        equivalentCount: r['equivalent_count'] as int,
        differentCount: r['different_count'] as int,
        unresolvedCount: r['unresolved_count'] as int,
        matchedRecords: r['matched_records'] as int,
        durationMs: r['duration_ms'] as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
        isActive: (r['is_active'] as int) == 1,
        retentionExtended: r['retention_extended'] == 1,
      );
    }).toList();
  }

  /// Fetches the most recent session marked active, or null if none.
  Future<SavedSessionSummary?> getActiveSessionSummary() async {
    await purgeExpiredSessions();
    final db = await database;
    final rows = await db.query(
      'comparison_sessions',
      where: 'is_active = 1',
      orderBy: 'created_at DESC',
      limit: 1,
    );
    final targetRows = rows.isNotEmpty
        ? rows
        : await db.query(
            'comparison_sessions',
            orderBy: 'created_at DESC',
            limit: 1,
          );
    if (targetRows.isEmpty) return null;
    final r = targetRows.first;
    final fmtAName = r['format_a'] as String;
    final fmtBName = r['format_b'] as String;
    return SavedSessionSummary(
      sessionId: r['session_id'] as String,
      labelA: r['label_a'] as String,
      labelB: r['label_b'] as String,
      formatA: SourceFormat.values.firstWhere(
        (f) => f.name == fmtAName,
        orElse: () => SourceFormat.csv,
      ),
      formatB: SourceFormat.values.firstWhere(
        (f) => f.name == fmtBName,
        orElse: () => SourceFormat.csv,
      ),
      totalCells: r['total_cells'] as int,
      exactCount: r['exact_count'] as int,
      equivalentCount: r['equivalent_count'] as int,
      differentCount: r['different_count'] as int,
      unresolvedCount: r['unresolved_count'] as int,
      matchedRecords: r['matched_records'] as int,
      durationMs: r['duration_ms'] as int,
      createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
      isActive: (r['is_active'] as int) == 1,
      retentionExtended: r['retention_extended'] == 1,
    );
  }

  /// Atomically expires sessions and keeps only the latest minimal deletion note.
  Future<void> purgeExpiredSessions({DateTime? now}) async {
    final db = await database;
    final timestamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    await db.transaction((txn) async {
      final expired = await txn.rawQuery(
        'SELECT session_id, label_a, label_b, created_at FROM comparison_sessions '
        'WHERE created_at + CASE WHEN retention_extended = 1 THEN ? ELSE ? END <= ? '
        'ORDER BY created_at + CASE WHEN retention_extended = 1 THEN ? ELSE ? END, session_id',
        [
          const Duration(days: 11).inMilliseconds,
          const Duration(days: 7).inMilliseconds,
          timestamp,
          const Duration(days: 11).inMilliseconds,
          const Duration(days: 7).inMilliseconds,
        ],
      );
      for (final row in expired) {
        await _deleteWithNote(txn, row, timestamp);
      }
    });
  }

  /// A single extension, available only during the six-hour warning window.
  Future<bool> extendSessionRetention(String sessionId, {DateTime? now}) async {
    final db = await database;
    final timestamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final deadlineOffset = const Duration(days: 7).inMilliseconds;
    final updated = await db.rawUpdate(
      'UPDATE comparison_sessions SET retention_extended = 1 '
      'WHERE session_id = ? AND retention_extended = 0 '
      'AND created_at + ? > ? AND created_at + ? <= ?',
      [
        sessionId,
        deadlineOffset,
        timestamp,
        deadlineOffset,
        timestamp + const Duration(hours: 6).inMilliseconds,
      ],
    );
    return updated == 1;
  }

  Future<RecentDeletionNote?> getLatestDeletionNote() async {
    final db = await database;
    final rows = await db.query('recent_deletion_note', limit: 1);
    if (rows.isEmpty) return null;
    final row = rows.first;
    return RecentDeletionNote(
      labelA: row['label_a'] as String,
      labelB: row['label_b'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      deletedAt: DateTime.fromMillisecondsSinceEpoch(row['deleted_at'] as int),
    );
  }

  static Future<void> _deleteWithNote(
    DatabaseExecutor txn,
    Map<String, Object?> row,
    int timestamp,
  ) async {
    await txn.insert('recent_deletion_note', {
      'id': 1,
      'label_a': row['label_a'],
      'label_b': row['label_b'],
      'created_at': row['created_at'],
      'deleted_at': timestamp,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    // Explicitly clear every payload table, even when FK enforcement is disabled.
    for (final table in [
      'cell_differences',
      'aligned_rows',
      'structural_changes',
      'unresolved_records',
      'comparison_sessions',
    ]) {
      await txn.delete(
        table,
        where: 'session_id = ?',
        whereArgs: [row['session_id']],
      );
    }
  }

  /// Deletes a session and leaves only its basic file metadata.
  Future<void> deleteSession(String sessionId) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'comparison_sessions',
        columns: ['session_id', 'label_a', 'label_b', 'created_at'],
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );
      if (rows.isNotEmpty) {
        await _deleteWithNote(
          txn,
          rows.first,
          DateTime.now().millisecondsSinceEpoch,
        );
      }
    });
  }

  /// Restores a previously saved comparison session into a [ComparisonResult].
  ///
  /// When [maxInMemoryCells] is null (default), all cells are loaded in 10,000-row
  /// chunks without any artificial 100k ceiling. When [maxInMemoryCells] is set
  /// (e.g. for bounded-RAM preview), only up to that many cells are loaded into heap
  /// while subsequent pages are queried on demand via [queryCells].
  Future<ComparisonResult?> loadSession(
    String sessionId, {
    FrozenPlan? fallbackPlan,
    int? maxInMemoryCells,
  }) async {
    final db = await database;
    await purgeExpiredSessions();
    final sessions = await db.query(
      'comparison_sessions',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );
    if (sessions.isEmpty) return null;
    final s = sessions.first;

    final totalStoredCells = await countCells(sessionId: sessionId);
    final targetCells =
        maxInMemoryCells != null && maxInMemoryCells < totalStoredCells
        ? maxInMemoryCells
        : totalStoredCells;
    final allCells = <CellDifference>[];
    final cellIdToSheetPairId = <String, String?>{};
    const chunkSize = 10000;
    for (var offset = 0; offset < targetCells; offset += chunkSize) {
      final limit = (offset + chunkSize <= targetCells)
          ? chunkSize
          : (targetCells - offset);
      final rows = await db.query(
        'cell_differences',
        where: 'session_id = ?',
        whereArgs: [sessionId],
        orderBy: 'row_order ASC',
        offset: offset,
        limit: limit,
      );
      if (rows.isEmpty) break;
      for (final row in rows) {
        final cell = ResultQueryRepository.mapRowToCellDifference(row);
        allCells.add(cell);
        cellIdToSheetPairId[cell.id] = row['sheet_pair_id'] as String?;
      }
    }

    final sRows = await db.query(
      'structural_changes',
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
    final structuralBySheet = <String?, List<StructuralChange>>{};
    final allStructural = <StructuralChange>[];
    for (final r in sRows) {
      final sideName = r['side'] as String;
      final side = SourceSide.values.firstWhere(
        (val) => val.name == sideName,
        orElse: () => SourceSide.a,
      );
      final sc = StructuralChange(
        r['kind'] as String,
        side,
        r['record_id'] as String,
      );
      allStructural.add(sc);
      final pairId = r['sheet_pair_id'] as String?;
      structuralBySheet.putIfAbsent(pairId, () => []).add(sc);
    }

    final uRows = await db.query(
      'unresolved_records',
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
    final unresolved = uRows.map((r) {
      final listA = (jsonDecode(r['records_a_json'] as String) as List)
          .cast<String>();
      final listB = (jsonDecode(r['records_b_json'] as String) as List)
          .cast<String>();
      return RecordUnresolved(r['reason'] as String, listA, listB);
    }).toList();

    final aRows = await db.query(
      'aligned_rows',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'row_order ASC',
    );

    final cellsBySheetAndRowPair = <String, List<CellDifference>>{};
    for (final c in allCells) {
      final pairId = cellIdToSheetPairId[c.id] ?? '';
      cellsBySheetAndRowPair
          .putIfAbsent('$pairId|${c.rowA}|${c.rowB}', () => [])
          .add(c);
    }

    final alignedBySheet = <String?, List<AlignedTableRow>>{};
    final allAligned = <AlignedTableRow>[];
    final recordsABySheet = <String?, List<TableRecord>>{};
    final recordsBBySheet = <String?, List<TableRecord>>{};
    for (var i = 0; i < aRows.length; i++) {
      final r = aRows[i];
      final pairId = r['sheet_pair_id'] as String?;
      final rowAId = r['row_a_id'] as String?;
      final rowBId = r['row_b_id'] as String?;
      final recA = SessionSerializer.parseStoredRecord(
        rowAId,
        r['data_a_json'] as String?,
        i,
      );
      final recB = SessionSerializer.parseStoredRecord(
        rowBId,
        r['data_b_json'] as String?,
        i,
      );
      if (recA != null) {
        recordsABySheet.putIfAbsent(pairId, () => []).add(recA);
      }
      if (recB != null) {
        recordsBBySheet.putIfAbsent(pairId, () => []).add(recB);
      }
      final rowCells = (rowAId != null && rowBId != null)
          ? (cellsBySheetAndRowPair['${pairId ?? ""}|$rowAId|$rowBId'] ??
                cellsBySheetAndRowPair['|$rowAId|$rowBId'] ??
                const <CellDifference>[])
          : const <CellDifference>[];
      var effectiveRecA = recA;
      var effectiveRecB = recB;
      if (effectiveRecA != null &&
          effectiveRecA.cells.isEmpty &&
          rowCells.isNotEmpty) {
        effectiveRecA = TableRecord(
          effectiveRecA.id,
          effectiveRecA.ordinal,
          {for (final c in rowCells) c.mapping.fieldA: c.a},
          {
            for (final c in rowCells)
              if (c.locationA != null && c.locationA!.isNotEmpty)
                c.mapping.fieldA: c.locationA!,
          },
        );
        final listA = recordsABySheet[pairId];
        if (listA != null && listA.isNotEmpty) {
          listA[listA.length - 1] = effectiveRecA;
        }
      }
      if (effectiveRecB != null &&
          effectiveRecB.cells.isEmpty &&
          rowCells.isNotEmpty) {
        effectiveRecB = TableRecord(
          effectiveRecB.id,
          effectiveRecB.ordinal,
          {for (final c in rowCells) c.mapping.fieldB: c.b},
          {
            for (final c in rowCells)
              if (c.locationB != null && c.locationB!.isNotEmpty)
                c.mapping.fieldB: c.locationB!,
          },
        );
        final listB = recordsBBySheet[pairId];
        if (listB != null && listB.isNotEmpty) {
          listB[listB.length - 1] = effectiveRecB;
        }
      }
      final alignedRow = AlignedTableRow(
        effectiveRecA,
        effectiveRecB,
        (r['rationale'] as String?) ?? '',
        rowCells,
        unresolved: (r['unresolved'] as int? ?? 0) == 1,
      );
      allAligned.add(alignedRow);
      alignedBySheet.putIfAbsent(pairId, () => []).add(alignedRow);
    }

    if (recordsABySheet.isEmpty &&
        recordsBBySheet.isEmpty &&
        allCells.isNotEmpty) {
      final synthAByPairAndRow = <String, Map<String, SourceCell>>{};
      final synthLocAByPairAndRow = <String, Map<String, String>>{};
      final synthBByPairAndRow = <String, Map<String, SourceCell>>{};
      final synthLocBByPairAndRow = <String, Map<String, String>>{};
      final rowPairsBySheet = <String?, List<(String, String)>>{};
      final seenRowPairs = <String>{};

      for (final c in allCells) {
        final pairId = cellIdToSheetPairId[c.id];
        final pKey = pairId ?? '';
        if (c.rowA.isNotEmpty) {
          synthAByPairAndRow.putIfAbsent(
            '$pKey|${c.rowA}',
            () => {},
          )[c.mapping.fieldA] = c.a;
          if (c.locationA != null && c.locationA!.isNotEmpty) {
            synthLocAByPairAndRow.putIfAbsent(
              '$pKey|${c.rowA}',
              () => {},
            )[c.mapping.fieldA] = c.locationA!;
          }
        }
        if (c.rowB.isNotEmpty) {
          synthBByPairAndRow.putIfAbsent(
            '$pKey|${c.rowB}',
            () => {},
          )[c.mapping.fieldB] = c.b;
          if (c.locationB != null && c.locationB!.isNotEmpty) {
            synthLocBByPairAndRow.putIfAbsent(
              '$pKey|${c.rowB}',
              () => {},
            )[c.mapping.fieldB] = c.locationB!;
          }
        }
        if (c.rowA.isNotEmpty &&
            c.rowB.isNotEmpty &&
            seenRowPairs.add('$pKey|${c.rowA}|${c.rowB}')) {
          rowPairsBySheet.putIfAbsent(pairId, () => []).add((c.rowA, c.rowB));
        }
      }

      for (final entry in rowPairsBySheet.entries) {
        final pairId = entry.key;
        final pKey = pairId ?? '';
        var ord = 0;
        for (final (rA, rB) in entry.value) {
          final recA = TableRecord(
            rA,
            ord,
            synthAByPairAndRow['$pKey|$rA'] ?? const {},
            synthLocAByPairAndRow['$pKey|$rA'] ?? const {},
          );
          final recB = TableRecord(
            rB,
            ord,
            synthBByPairAndRow['$pKey|$rB'] ?? const {},
            synthLocBByPairAndRow['$pKey|$rB'] ?? const {},
          );
          recordsABySheet.putIfAbsent(pairId, () => []).add(recA);
          recordsBBySheet.putIfAbsent(pairId, () => []).add(recB);
          if (aRows.isEmpty) {
            final rowCells =
                cellsBySheetAndRowPair['$pKey|$rA|$rB'] ??
                const <CellDifference>[];
            final alignedRow = AlignedTableRow(
              recA,
              recB,
              'Restored row',
              rowCells,
            );
            allAligned.add(alignedRow);
            alignedBySheet.putIfAbsent(pairId, () => []).add(alignedRow);
          }
          ord++;
        }
      }
    }

    Map<String, dynamic>? planMeta;
    final rawPlanJson = s['plan_json'] as String?;
    if (rawPlanJson != null && rawPlanJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPlanJson);
        if (decoded is Map<String, dynamic>) {
          planMeta = decoded;
        }
      } catch (_) {}
    }

    final topPlanId = planMeta?['plan_id']?.toString() ?? 'restored-plan';
    final topRevision = (planMeta?['revision'] as num?)?.toInt() ?? 1;
    final topWarnings = (planMeta?['warnings'] is List)
        ? (planMeta!['warnings'] as List).map((w) => w.toString()).toList()
        : const <String>[];
    final topSheetPair = SessionSerializer.deserializeSheetPair(
      planMeta?['sheet_pair'],
    );

    final sheetResults = <ComparisonResult>[];
    final rawSheets = planMeta?['sheets'];
    if (rawSheets is List && rawSheets.isNotEmpty) {
      final cellsByPair = <String?, List<CellDifference>>{};
      for (final c in allCells) {
        final pid = cellIdToSheetPairId[c.id];
        cellsByPair.putIfAbsent(pid, () => []).add(c);
      }
      for (var i = 0; i < rawSheets.length; i++) {
        final sMap = rawSheets[i];
        if (sMap is! Map) continue;
        final pair = SessionSerializer.deserializeSheetPair(sMap['sheet_pair']);
        final pairId = pair?.id;
        final sCells = cellsByPair[pairId] ?? const <CellDifference>[];
        final sAligned = alignedBySheet[pairId] ?? const <AlignedTableRow>[];
        final sStruct = structuralBySheet[pairId] ?? const <StructuralChange>[];
        final snapA = SessionSerializer.deserializeSnapshot(
          sMap['a'],
          'restored-a-$i',
          recordsABySheet[pairId] ?? const [],
          sCells,
          true,
        );
        final snapB = SessionSerializer.deserializeSnapshot(
          sMap['b'],
          'restored-b-$i',
          recordsBBySheet[pairId] ?? const [],
          sCells,
          false,
        );
        final sCfg = SessionSerializer.deserializeConfig(
          sMap['config'],
          sCells,
        );
        final sPlan = FrozenPlan(
          '$topPlanId-${pairId ?? i}',
          topRevision,
          snapA,
          snapB,
          sCfg,
          compareWorksheetCells: sMap['compare_worksheet_cells'] == true,
        );
        final sWarnings = (sMap['warnings'] is List)
            ? (sMap['warnings'] as List).map((w) => w.toString()).toList()
            : const <String>[];
        sheetResults.add(
          ComparisonResult(
            id: sMap['id']?.toString() ?? '$sessionId-sheet-$i',
            plan: sPlan,
            cells: sCells,
            structural: sStruct,
            unresolvedRecords: const [],
            matchedRecords:
                (sMap['matched_records'] as num?)?.toInt() ?? sAligned.length,
            alignedRows: sAligned,
            durationMs: (sMap['duration_ms'] as num?)?.toInt() ?? 0,
            sheetPair: pair,
            warnings: sWarnings,
          ),
        );
      }
    }

    final topSnapA = SessionSerializer.deserializeSnapshot(
      planMeta?['a'],
      'restored-a',
      recordsABySheet[topSheetPair?.id] ?? recordsABySheet[null] ?? const [],
      allCells,
      true,
    );
    final topSnapB = SessionSerializer.deserializeSnapshot(
      planMeta?['b'],
      'restored-b',
      recordsBBySheet[topSheetPair?.id] ?? recordsBBySheet[null] ?? const [],
      allCells,
      false,
    );
    final topConfig = SessionSerializer.deserializeConfig(
      planMeta?['config'],
      allCells,
    );
    final plan =
        fallbackPlan ??
        FrozenPlan(
          topPlanId,
          topRevision,
          InputSnapshot(
            id: topSnapA.id,
            binding: topSnapA.binding,
            fields: topSnapA.fields,
            records: topSnapA.records,
            fullValidation: topSnapA.fullValidation,
            ocrReviewed: topSnapA.ocrReviewed,
            sheetName: topSnapA.sheetName,
            workbookSheets: [for (final sr in sheetResults) sr.plan.a],
            warnings: topSnapA.warnings,
          ),
          InputSnapshot(
            id: topSnapB.id,
            binding: topSnapB.binding,
            fields: topSnapB.fields,
            records: topSnapB.records,
            fullValidation: topSnapB.fullValidation,
            ocrReviewed: topSnapB.ocrReviewed,
            sheetName: topSnapB.sheetName,
            workbookSheets: [for (final sr in sheetResults) sr.plan.b],
            warnings: topSnapB.warnings,
          ),
          topConfig,
          compareWorksheetCells: planMeta?['compare_worksheet_cells'] == true,
        );

    return ComparisonResult(
      id: sessionId,
      plan: plan,
      cells: allCells,
      structural: allStructural,
      unresolvedRecords: unresolved,
      matchedRecords: s['matched_records'] as int,
      alignedRows: allAligned,
      durationMs: s['duration_ms'] as int,
      sheetResults: sheetResults,
      sheetPair: topSheetPair,
      warnings: topWarnings,
    );
  }

  /// Automatically trims older sessions to prevent disk bloat on low-storage devices.
  Future<void> pruneOldSessions({int maxKeep = 10}) async {
    final db = await database;
    final sessions = await db.query(
      'comparison_sessions',
      columns: ['session_id'],
      orderBy: 'created_at DESC',
      offset: maxKeep,
    );

    for (final s in sessions) {
      final id = s['session_id'] as String;
      await deleteSession(id);
    }
  }

  /// Wipes all comparison session tables (e.g. for user privacy data wipe or testing).
  Future<void> clearAll({
    bool clearPreferences = false,
    bool keepDeletionNote = false,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      if (keepDeletionNote && !clearPreferences) {
        final latest = await txn.query(
          'comparison_sessions',
          columns: ['session_id', 'label_a', 'label_b', 'created_at'],
          orderBy: 'created_at DESC, session_id DESC',
          limit: 1,
        );
        if (latest.isNotEmpty) {
          await _deleteWithNote(
            txn,
            latest.first,
            DateTime.now().millisecondsSinceEpoch,
          );
        }
      }
      await txn.delete('cell_differences');
      await txn.delete('aligned_rows');
      await txn.delete('structural_changes');
      await txn.delete('unresolved_records');
      await txn.delete('comparison_sessions');
      if (!keepDeletionNote || clearPreferences) {
        await txn.delete('recent_deletion_note');
      }
      if (clearPreferences) {
        await txn.delete('app_preferences');
      }
    });
  }

  /// Closes database connection cleanly.
  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }
}
