import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:dytava/app/workflow_composition.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:dytava/infrastructure/file_upload_service.dart';
import 'package:dytava/ocr/domain/ocr_session.dart';
import 'package:dytava/ocr/infrastructure/mlkit_ocr_adapter.dart';
import 'package:dytava/ocr/infrastructure/ocr_capture_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';

double _mb(int bytes) =>
    double.parse((bytes / (1000 * 1000)).toStringAsFixed(2));

Map<String, Object> _mem(String stage, int durationMs) => {
  'stage': stage,
  'duration_ms': durationMs,
  'current_rss_bytes': ProcessInfo.currentRss,
  'current_rss_mb': _mb(ProcessInfo.currentRss),
  'max_rss_bytes': ProcessInfo.maxRss,
  'max_rss_mb': _mb(ProcessInfo.maxRss),
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(
    () => ComparisonDatabase.instance.init(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactory,
    ),
  );
  tearDownAll(() => ComparisonDatabase.instance.close());

  testWidgets('Peak RAM benchmark across OCR, 50k-cell compare, and PDF export', (
    tester,
  ) async {
    const encodedImage = String.fromEnvironment('OCR_IMAGE_BASE64');
    expect(encodedImage, isNotEmpty);

    final stages = <Map<String, Object>>[_mem('baseline', 0)];

    // 1. Real ML Kit OCR
    final ocrSw = Stopwatch()..start();
    final session = OcrSession(
      port: MlKitOcrRecognitionAdapter(),
      label: 'spss_tables.jpg',
      rawBytes: base64Decode(encodedImage),
    );
    await session.confirmTableBboxAndRecognize(
      normalizedBbox: const Rect.fromLTRB(
        30 / 1327,
        440 / 805,
        1210 / 1327,
        790 / 805,
      ),
    );
    ocrSw.stop();
    expect(session.error, isNull);
    stages.add(_mem('after_ocr', ocrSw.elapsedMilliseconds));
    session.dispose();

    // 2. Large CSV import (5,000 rows x 10 cols = 50,000 cells per side)
    final headers = ['ID', for (var c = 1; c < 10; c++) 'Metric_$c'];
    final bufA = StringBuffer()..writeln(headers.join(','));
    final bufB = StringBuffer()..writeln(headers.join(','));
    for (var r = 1; r <= 5000; r++) {
      bufA.writeln([
        'KEY_$r',
        for (var c = 1; c < 10; c++) '${(r * c) % 1000}.25',
      ].join(','));
      bufB.writeln([
        'KEY_$r',
        for (var c = 1; c < 10; c++)
          (r % 20 == 0 && c == 1)
              ? '${((r * c) % 1000) + 1}.50'
              : '${(r * c) % 1000}.25',
      ].join(','));
    }
    final bytesA = Uint8List.fromList(utf8.encode(bufA.toString()));
    final bytesB = Uint8List.fromList(utf8.encode(bufB.toString()));

    final flow = createMobileWorkflow();
    addTearDown(flow.dispose);
    addTearDown(OcrCaptureService.clear);
    addTearDown(MobileFileUploadService.clear);

    final importSw = Stopwatch()..start();
    final infoA = MobileFileUploadService.processFileBytes(
      side: SourceSide.a,
      fileName: 'bench_5k_a.csv',
      bytes: bytesA,
    );
    final infoB = MobileFileUploadService.processFileBytes(
      side: SourceSide.b,
      fileName: 'bench_5k_b.csv',
      bytes: bytesB,
    );
    await flow.selectSource(
      SourceSide.a,
      infoA.format,
      infoA.privateRef,
      infoA.fileName,
    );
    await flow.importSource(SourceSide.a);
    await flow.selectSource(
      SourceSide.b,
      infoB.format,
      infoB.privateRef,
      infoB.fileName,
    );
    await flow.importSource(SourceSide.b);
    importSw.stop();
    expect(flow.inputsReady, isTrue);
    stages.add(_mem('after_import_50k_x2', importSw.elapsedMilliseconds));

    // 3. Large Comparison (50,000 cell pairs)
    final cmpSw = Stopwatch()..start();
    flow.analyzeAndPropose();
    flow.applyProposal();
    flow.configure(
      flow.config.copyWith(
        mappingConfirmed: true,
        modeConfirmed: true,
        policyConfirmed: true,
        directionConfirmed: true,
      ),
    );
    await flow.runComparison();
    cmpSw.stop();
    expect(flow.resultCurrent, isTrue);
    stages.add(_mem('after_compare_50k', cmpSw.elapsedMilliseconds));

    // 4. Large PDF Export (differences + summary / full report)
    final pdfSw = Stopwatch()..start();
    await flow.exportResult(
      const ExportRequest(
        ExportKind.dytavaReportPdf,
        ExportSelection.differencesOnly,
      ),
    );
    pdfSw.stop();
    expect(flow.exportState, ExportState.completed);
    expect(flow.receipt?.fileBytes, isNotEmpty);
    stages.add({
      ..._mem('after_pdf_export', pdfSw.elapsedMilliseconds),
      'pdf_bytes': flow.receipt!.fileBytes!.length,
    });

    // ignore: avoid_print
    print('PEAK_RAM_BENCHMARK:${jsonEncode({'stages': stages})}');
  });
}
