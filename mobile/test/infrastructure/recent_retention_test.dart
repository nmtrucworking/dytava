import 'dart:io';
import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> insertSession(Database db, String id, DateTime createdAt) async {
  await db.insert('comparison_sessions', {
    'session_id': id,
    'label_a': '$id.xlsx',
    'label_b': 'updated.xlsx',
    'format_a': 'xlsx',
    'format_b': 'xlsx',
    'matching_mode': 'position',
    'direction': 'aToB',
    'total_cells': 0,
    'exact_count': 0,
    'equivalent_count': 0,
    'different_count': 0,
    'unresolved_count': 0,
    'matched_records': 0,
    'duration_ms': 0,
    'created_at': createdAt.millisecondsSinceEpoch,
    'plan_json': '{"private":"payload"}',
  });
}

void main() {
  final store = ComparisonDatabase.instance;
  final now = DateTime.fromMillisecondsSinceEpoch(
    DateTime.now().millisecondsSinceEpoch,
  );
  setUp(() async {
    sqfliteFfiInit();
    await store.init(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
    await store.clearAll(clearPreferences: true);
  });
  tearDown(() async => store.close());

  test(
    'seven-day boundary clears every payload table and keeps one metadata note',
    () async {
      final db = await store.database;
      await insertSession(db, 'expired', now.subtract(const Duration(days: 7)));
      await insertSession(
        db,
        'fresh',
        now
            .subtract(const Duration(days: 7))
            .add(const Duration(milliseconds: 1)),
      );
      await db.insert('structural_changes', {
        'session_id': 'expired',
        'kind': 'added',
        'side': 'a',
        'record_id': 'private',
      });
      await db.insert('unresolved_records', {
        'session_id': 'expired',
        'reason': 'private',
        'records_a_json': '[]',
        'records_b_json': '[]',
      });
      await db.insert('aligned_rows', {
        'session_id': 'expired',
        'row_order': 0,
        'rationale': 'private',
        'status': 'exact',
        'unresolved': 0,
        'data_a_json': 'private',
      });
      await db.insert('cell_differences', {
        'id': 'cell',
        'session_id': 'expired',
        'row_a': '1',
        'row_b': '1',
        'field_a': 'a',
        'field_b': 'a',
        'kind_a': 'text',
        'kind_b': 'text',
        'status': 'exact',
        'row_order': 0,
        'raw_a': 'private',
      });
      await store.purgeExpiredSessions(now: now);
      expect(
        (await db.query('comparison_sessions')).single['session_id'],
        'fresh',
      );
      for (final table in [
        'cell_differences',
        'aligned_rows',
        'structural_changes',
        'unresolved_records',
      ]) {
        expect(await db.query(table), isEmpty);
      }
      final note = (await db.query('recent_deletion_note')).single;
      expect(note.keys.toSet(), {
        'id',
        'label_a',
        'label_b',
        'created_at',
        'deleted_at',
      });
      expect(note['label_a'], 'expired.xlsx');
      await store.purgeExpiredSessions(
        now: now.add(const Duration(milliseconds: 1)),
      );
      expect(
        (await db.query('recent_deletion_note')).single['label_a'],
        'fresh.xlsx',
      );
    },
  );

  test(
    'extension opens at six hours, is atomic and cannot be repeated',
    () async {
      final db = await store.database;
      final created = now
          .subtract(const Duration(days: 7))
          .add(const Duration(hours: 6));
      await insertSession(db, 'extend', created);
      expect(
        await store.extendSessionRetention(
          'extend',
          now: now.subtract(const Duration(milliseconds: 1)),
        ),
        false,
      );
      final results = await Future.wait([
        store.extendSessionRetention('extend', now: now),
        store.extendSessionRetention('extend', now: now),
      ]);
      expect(results.where((r) => r).length, 1);
      final session = (await store.listRecentSessions()).single;
      expect(session.expiresAt, created.add(const Duration(days: 11)));
      expect(session.retentionExtended, true);
      await store.purgeExpiredSessions(
        now: session.expiresAt.subtract(const Duration(milliseconds: 1)),
      );
      expect(await db.query('comparison_sessions'), hasLength(1));
      await store.purgeExpiredSessions(now: session.expiresAt);
      expect(await db.query('comparison_sessions'), isEmpty);
    },
  );

  test(
    'expired sessions cannot be extended or restored and are excluded from counts',
    () async {
      await insertSession(
        await store.database,
        'expired',
        now.subtract(const Duration(days: 7)),
      );
      expect(await store.extendSessionRetention('expired', now: now), false);
      expect(await store.loadSession('expired'), isNull);
      expect(await store.countSessions(), 0);
      expect(await store.listRecentSessions(), isEmpty);
      expect(await store.getActiveSessionSummary(), isNull);
    },
  );

  test('metadata note survives reopen and privacy wipe removes it', () async {
    final dir = await Directory.systemTemp.createTemp('recent-retention-');
    try {
      await store.close();
      await store.init(
        customPath: '${dir.path}/recent.db',
        customFactory: databaseFactoryFfi,
      );
      await insertSession(await store.database, 'deleted', now);
      await store.deleteSession('deleted');
      await store.close();
      await store.init(
        customPath: '${dir.path}/recent.db',
        customFactory: databaseFactoryFfi,
      );
      expect((await store.getLatestDeletionNote())!.labelA, 'deleted.xlsx');
      await store.clearAll(clearPreferences: true);
      expect(await store.getLatestDeletionNote(), isNull);
    } finally {
      await store.close();
      await dir.delete(recursive: true);
    }
  });

  test(
    'clear history keeps latest basic note while privacy wipe removes it',
    () async {
      final db = await store.database;
      await insertSession(db, 'older', now.subtract(const Duration(days: 1)));
      await insertSession(db, 'newer', now);
      await store.clearAll(keepDeletionNote: true);
      expect(await store.countSessions(), 0);
      expect((await store.getLatestDeletionNote())!.labelA, 'newer.xlsx');
      await store.clearAll();
      expect(await store.getLatestDeletionNote(), isNull);
    },
  );

  test(
    'v1 upgrade preserves original creation date and applies seven days',
    () async {
      final current = await store.database;
      final schemas = await current.rawQuery(
        "SELECT sql FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name != 'recent_deletion_note'",
      );
      final dir = await Directory.systemTemp.createTemp('recent-v1-');
      final path = '${dir.path}/legacy.db';
      try {
        final legacy = await databaseFactoryFfi.openDatabase(
          path,
          options: OpenDatabaseOptions(
            version: 1,
            onCreate: (db, _) async {
              for (final row in schemas) {
                await db.execute(
                  (row['sql'] as String).replaceAll(
                    'retention_extended INTEGER NOT NULL DEFAULT 0,',
                    '',
                  ),
                );
              }
            },
          ),
        );
        await legacy.insert('comparison_sessions', {
          'session_id': 'legacy',
          'label_a': 'old.xlsx',
          'label_b': 'new.xlsx',
          'format_a': 'xlsx',
          'format_b': 'xlsx',
          'matching_mode': 'position',
          'direction': 'aToB',
          'total_cells': 0,
          'exact_count': 0,
          'equivalent_count': 0,
          'different_count': 0,
          'unresolved_count': 0,
          'matched_records': 0,
          'duration_ms': 0,
          'created_at': now.millisecondsSinceEpoch,
        });
        await legacy.close();
        await store.close();
        await store.init(customPath: path, customFactory: databaseFactoryFfi);
        final session = (await store.listRecentSessions()).single;
        expect(session.createdAt, now);
        expect(session.retentionExtended, false);
        expect(session.expiresAt, now.add(const Duration(days: 7)));
      } finally {
        await store.close();
        await dir.delete(recursive: true);
      }
    },
  );
}
