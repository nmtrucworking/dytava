import 'dart:convert';

import 'package:dytava/domain/workflow.dart';
import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:dytava/infrastructure/file_upload_service.dart';
import 'package:dytava/infrastructure/mobile_comparison_port.dart';
import 'package:dytava/infrastructure/mobile_export_port.dart';
import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter_test/flutter_test.dart' hide ComparisonResult;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  test(
    'Empirical pipeline benchmark: streaming CSV ingestion, comparison engine, SQLite persistence, and Unicode PDF export',
    () async {
      addTearDown(MobileFileUploadService.clear);
      final db = ComparisonDatabase.instance;
      await db.init(
        customPath: inMemoryDatabasePath,
        customFactory: databaseFactoryFfi,
      );
      await db.clearAll();
      addTearDown(() async {
        await db.clearAll();
        await db.close();
      });

      // 1. Generate a 2,000-row x 5-column (10,000 cells) Vietnamese dataset streamed in 8 KB chunks
      const rowCount = 2000;
      const colCount = 5;
      final bufA = StringBuffer('Mã định danh,Tên khách hàng,Phòng ban,Số tiền (₫),Trạng thái\r\n');
      final bufB = StringBuffer('Mã định danh,Tên khách hàng,Phòng ban,Số tiền (₫),Trạng thái\r\n');
      for (var r = 1; r <= rowCount; r++) {
        bufA.writeln('ID-$r,Nguyễn Văn Nghệ #$r,Khối Tài Chính,${100000 + r * 50},Đã đối soát');
        final changedAmount = r % 5 == 0 ? 100000 + r * 50 + 250 : 100000 + r * 50;
        final changedStatus = r % 10 == 0 ? 'Cần kiểm tra lại' : 'Đã đối soát';
        bufB.writeln('ID-$r,Nguyễn Văn Nghệ #$r,Khối Tài Chính,$changedAmount,$changedStatus');
      }

      List<List<int>> chunkBytes(List<int> raw, int chunkSize) {
        final chunks = <List<int>>[];
        for (var i = 0; i < raw.length; i += chunkSize) {
          chunks.add(raw.sublist(i, (i + chunkSize).clamp(0, raw.length)));
        }
        return chunks;
      }

      final bytesA = utf8.encode(bufA.toString());
      final bytesB = utf8.encode(bufB.toString());

      final swParse = Stopwatch()..start();
      final infoA = await MobileFileUploadService.processCsvByteStream(
        side: SourceSide.a,
        fileName: 'bench_a.csv',
        byteStream: Stream.fromIterable(chunkBytes(bytesA, 8192)),
      );
      final infoB = await MobileFileUploadService.processCsvByteStream(
        side: SourceSide.b,
        fileName: 'bench_b.csv',
        byteStream: Stream.fromIterable(chunkBytes(bytesB, 8192)),
      );
      swParse.stop();

      expect(infoA.rowCount, rowCount);
      expect(infoA.columnCount, colCount);
      expect(infoB.rowCount, rowCount);

      final snapA = (await MobileFileUploadService.snapshotInBackground(
        infoA.privateRef,
        SourceArtifact(
          id: 'bench-a',
          format: infoA.format,
          label: infoA.fileName,
          privateRef: infoA.privateRef,
        ),
        const ImportBinding('bench-a', 1, 1, 1),
      ))!;
      final snapB = (await MobileFileUploadService.snapshotInBackground(
        infoB.privateRef,
        SourceArtifact(
          id: 'bench-b',
          format: infoB.format,
          label: infoB.fileName,
          privateRef: infoB.privateRef,
        ),
        const ImportBinding('bench-b', 1, 1, 1),
      ))!;

      // 2. Benchmark Comparison Engine (10,000 cells, positional mode)
      final cfg = ComparisonConfiguration(
        mappings: [
          for (final f in snapA.fields) FieldMapping(f.id, f.id),
        ],
        rules: {
          for (final f in snapA.fields)
            f.id: const FieldRule(type: SemanticType.freeText),
        },
        mode: MatchingMode.positional,
        mappingConfirmed: true,
        modeConfirmed: true,
        policyConfirmed: true,
        directionConfirmed: true,
      );

      final swCompare = Stopwatch()..start();
      final result = compareMobileTables(
        FrozenPlan('bench-plan', 1, snapA, snapB, cfg),
        (_, _, _) {},
      );
      swCompare.stop();

      expect(result.cells.length, rowCount * colCount);
      expect(result.count(DecisionStatus.different), greaterThan(0));

      // 3. Benchmark SQLite Batch Save + Windowed Query
      final swSqliteSave = Stopwatch()..start();
      await db.saveSession(
        result: result,
        labelA: infoA.fileName,
        labelB: infoB.fileName,
        formatA: SourceFormat.csv,
        formatB: SourceFormat.csv,
        config: cfg,
      );
      swSqliteSave.stop();

      final swSqliteQuery = Stopwatch()..start();
      final page = await db.queryCells(
        sessionId: result.id,
        statusFilter: DecisionStatus.different,
        offset: 0,
        limit: 25,
      );
      swSqliteQuery.stop();
      expect(page.length, 25);

      // 4. Benchmark Unicode PDF Report Generation (differencesOnly)
      final swPdf = Stopwatch()..start();
      final pdfDoc = await renderMobileReportAsync(
        result,
        const ExportRequest(
          ExportKind.dytavaReportPdf,
          ExportSelection.differencesOnly,
        ),
      );
      swPdf.stop();
      expect(pdfDoc.fileBytes, isNotNull);
      expect(pdfDoc.fileBytes!.length, greaterThan(4000));

      // Assert empirical performance SLAs on 10,000 cells (2,000 rows x 5 cols)
      expect(swParse.elapsedMilliseconds, lessThan(3000));
      expect(swCompare.elapsedMilliseconds, lessThan(3000));
      expect(swSqliteSave.elapsedMilliseconds, lessThan(3000));
      expect(swSqliteQuery.elapsedMilliseconds, lessThan(200));
      expect(swPdf.elapsedMilliseconds, lessThan(10000));
    },
  );
}
