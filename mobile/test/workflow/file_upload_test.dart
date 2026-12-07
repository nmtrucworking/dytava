import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dytava/app/workflow_composition.dart';
import 'package:dytava/design_system/design_system.dart';
import 'package:dytava/domain/workflow.dart';
import 'package:dytava/features/workflow/screens/source_selection_view.dart';
import 'package:dytava/infrastructure/file_upload_service.dart';

void main() {
  group('Mobile File Upload & Parser Tests', () {
    test('processFileBytes correctly parses CSV bytes into fields and rows', () {
      const csvContent = '''Mã NV,Họ và Tên,Phòng Ban,Lương Cơ Bản
NV001,Nguyễn Văn An,Kế Toán,15000000
NV002,Trần Thị Bình,Kỹ Thuật,18500000
NV003,Lê Hoàng Nam,Kinh Doanh,12000000''';

      final bytes = Uint8List.fromList(utf8.encode(csvContent));
      final info = MobileFileUploadService.processFileBytes(
        side: SourceSide.a,
        fileName: 'nhan_vien.csv',
        bytes: bytes,
      );

      expect(info.fileName, 'nhan_vien.csv');
      expect(info.format, SourceFormat.csv);
      expect(info.rowCount, 3);
      expect(info.columnCount, 4);
      expect(info.privateRef.startsWith('userfile:'), isTrue);
    });

    test('processFileBytes correctly parses XLSX bytes into fields and rows', () {
      final excel = Excel.createExcel();
      final sheet = excel['Sheet1'];
      sheet.appendRow([
        TextCellValue('Mã SP'),
        TextCellValue('Tên Sản Phẩm'),
        TextCellValue('Số Lượng'),
      ]);
      sheet.appendRow([
        TextCellValue('SP01'),
        TextCellValue('Bàn phím cơ'),
        IntCellValue(25),
      ]);
      sheet.appendRow([
        TextCellValue('SP02'),
        TextCellValue('Chuột không dây'),
        IntCellValue(40),
      ]);

      final bytes = Uint8List.fromList(excel.save()!);
      final info = MobileFileUploadService.processFileBytes(
        side: SourceSide.b,
        fileName: 'ton_kho.xlsx',
        bytes: bytes,
      );

      expect(info.fileName, 'ton_kho.xlsx');
      expect(info.format, SourceFormat.xlsx);
      expect(info.rowCount, 2);
      expect(info.columnCount, 3);
    });

    test('processFileBytes recovers from Excel files without styles (Damaged Excel file: styles)', () {
      // Build a minimal OpenXML archive without styles.xml (which causes standard Excel.decodeBytes to throw)
      final archive = Archive();
      const sheetXml = '''<?xml version="1.0" encoding="UTF-8"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetData>
    <row r="1">
      <c r="A1" t="inlineStr"><is><t>Mã SP</t></is></c>
      <c r="B1" t="inlineStr"><is><t>Giá Tiền</t></is></c>
    </row>
    <row r="2">
      <c r="A2" t="inlineStr"><is><t>SP01</t></is></c>
      <c r="B2"><v>150000</v></c>
    </row>
    <row r="3">
      <c r="A3" t="inlineStr"><is><t>SP02</t></is></c>
      <c r="B3"><v>250000</v></c>
    </row>
  </sheetData>
</worksheet>''';
      archive.addFile(ArchiveFile('xl/worksheets/sheet1.xml', sheetXml.length, utf8.encode(sheetXml)));
      final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive)!);

      final info = MobileFileUploadService.processFileBytes(
        side: SourceSide.a,
        fileName: 'damaged_styles.xlsx',
        bytes: zipBytes,
      );

      expect(info.fileName, 'damaged_styles.xlsx');
      expect(info.format, SourceFormat.xlsx);
      expect(info.rowCount, 2);
      expect(info.columnCount, 2);
    });

    test('WorkflowController imports registered user file and reaches ready state', () async {
      const csvA = 'ID,Name,Score\n001,Alice,8.5\n002,Bob,9.0';
      const csvB = 'ID,Name,Score\n001,Alice,"8,5"\n002,Bob,9.5';

      final infoA = MobileFileUploadService.processFileBytes(
        side: SourceSide.a,
        fileName: 'test_a.csv',
        bytes: Uint8List.fromList(utf8.encode(csvA)),
      );
      final infoB = MobileFileUploadService.processFileBytes(
        side: SourceSide.b,
        fileName: 'test_b.csv',
        bytes: Uint8List.fromList(utf8.encode(csvB)),
      );

      final flow = createDemoWorkflow();
      expect(flow.slot(SourceSide.a).state, InputState.unselected);
      expect(flow.slot(SourceSide.b).state, InputState.unselected);

      // Select and import Source A
      await flow.selectSource(
        SourceSide.a,
        infoA.format,
        infoA.privateRef,
        infoA.fileName,
      );
      expect(flow.slot(SourceSide.a).state, InputState.selected);
      await flow.importSource(SourceSide.a);
      expect(flow.slot(SourceSide.a).state, InputState.previewReady);

      // Select and import Source B
      await flow.selectSource(
        SourceSide.b,
        infoB.format,
        infoB.privateRef,
        infoB.fileName,
      );
      expect(flow.slot(SourceSide.b).state, InputState.selected);
      await flow.importSource(SourceSide.b);
      expect(flow.slot(SourceSide.b).state, InputState.previewReady);

      expect(flow.inputsReady, isTrue);
    });

    testWidgets('SourceSelectionView renders device upload button and empty state correctly', (tester) async {
      final flow = createDemoWorkflow();

      await tester.pumpWidget(
        MaterialApp(
          theme: DytavaTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SourceSelectionView(
                flow: flow,
                quickProcessing: false,
                onOpenPreview: (_) {},
                onContinueMapping: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Empty State is shown when no files are uploaded
      expect(find.text('Choose file A'), findsOneWidget);
      expect(find.text('Choose file B'), findsOneWidget);
      expect(find.byTooltip('Select file A'), findsOneWidget);
      expect(find.byTooltip('Select file B'), findsOneWidget);
      expect(find.text('Compare spreadsheets'), findsOneWidget);
    });

    test('QA-03: 1 GB (1,000,000,000 bytes) strict decimal boundary gate (-1 / exact / +1 / 1 GiB rejected)', () async {
      // Exact decimal 1 GB per EXP-ADR-001 / NFR Section 3 (NOT 1 GiB = 1,073,741,824)
      expect(MobileFileUploadService.maxFileBytes, 1000000000);
      expect(MobileFileUploadService.maxFileBytes, isNot(1024 * 1024 * 1024));

      // 0 bytes rejected
      expect(
        () => MobileFileUploadService.validateSourceByteSize(0),
        throwsA(isA<FormatException>().having((e) => e.message, 'msg', contains('INP-ERR-004'))),
      );

      // 999,999,999 bytes (max - 1) and 1,000,000,000 bytes (exact max) pass the size gate
      expect(() => MobileFileUploadService.validateSourceByteSize(999999999), returnsNormally);
      expect(() => MobileFileUploadService.validateSourceByteSize(1000000000), returnsNormally);

      // 1,000,000,001st byte (max + 1) and legacy 1 GiB (1,073,741,824) fail closed with INP-ERR-004
      expect(
        () => MobileFileUploadService.validateSourceByteSize(1000000001),
        throwsA(isA<FormatException>().having((e) => e.message, 'msg', contains('INP-ERR-004'))),
      );
      expect(
        () => MobileFileUploadService.validateSourceByteSize(1024 * 1024 * 1024),
        throwsA(isA<FormatException>().having((e) => e.message, 'msg', contains('INP-ERR-004'))),
      );

      // Verify streaming CSV reader aborts immediately at byte 1,000,000,001 without buffering 1 GB in RAM!
      var chunksEmitted = 0;
      final headerChunk = utf8.encode('ID,Val\n'); // 7 bytes
      final virtualChunk999999994 = _VirtualZeroChunk(999999994); // 7 + 999,999,994 = 1,000,000,001 bytes
      Stream<List<int>> oversizedStream() async* {
        chunksEmitted++;
        yield headerChunk;
        chunksEmitted++;
        yield virtualChunk999999994;
        chunksEmitted++;
        yield headerChunk;
      }

      await expectLater(
        MobileFileUploadService.processCsvByteStream(
          side: SourceSide.a,
          fileName: 'oversized_1gb_plus_1.csv',
          byteStream: oversizedStream(),
        ),
        throwsA(isA<FormatException>().having((e) => e.message, 'msg', contains('INP-ERR-004'))),
      );
      // Stream terminated immediately on chunk #2 when totalBytes hit 1,000,000,001, never reaching chunk #3!
      expect(chunksEmitted, 2);
    });

    test('QA-03: Pre-decompression ZIP header guard blocks zip-bomb ratio and oversized declared entry before decompression', () {
      // 1. High compression ratio (> 200:1 with > 10 MB uncompressed): 15 MB of zeros compresses to ~65.6 KB (~228:1 ratio)
      final bombPayload = Uint8List(15 * 1000 * 1000); // 15 MB of zeros
      final bombArchive = Archive()
        ..addFile(ArchiveFile('xl/worksheets/sheet1.xml', bombPayload.length, bombPayload));
      final bombZipBytes = Uint8List.fromList(ZipEncoder().encode(bombArchive)!);
      expect(bombZipBytes.length, lessThan(75000)); // ~65.6 KB compressed (~228:1 > 200:1)

      expect(
        () => MobileFileUploadService.processFileBytes(
          side: SourceSide.a,
          fileName: 'zip_bomb.xlsx',
          bytes: bombZipBytes,
        ),
        throwsA(isA<FormatException>().having((e) => e.message, 'msg', contains('INP-ERR-004'))),
      );

      // 2. Forged ZIP Central Directory declaring 600 MB uncompressed size (> 500 MB per-entry limit) is rejected BEFORE payload decompression
      final tinyArchive = Archive()
        ..addFile(ArchiveFile('xl/worksheets/sheet1.xml', 16, utf8.encode('<worksheet/>    ')));
      final forgedZip = Uint8List.fromList(ZipEncoder().encode(tinyArchive)!);
      // Locate Central Directory signature 0x02014b50 (little-endian: 50 4B 01 02) and patch uncompressedSize (+24..27) to 600,000,000
      var cdOffset = -1;
      for (var i = 0; i <= forgedZip.length - 4; i++) {
        if (forgedZip[i] == 0x50 &&
            forgedZip[i + 1] == 0x4B &&
            forgedZip[i + 2] == 0x01 &&
            forgedZip[i + 3] == 0x02) {
          cdOffset = i;
          break;
        }
      }
      expect(cdOffset, greaterThanOrEqualTo(0));
      final bd = ByteData.sublistView(forgedZip);
      bd.setUint32(cdOffset + 24, 600000000, Endian.little);

      expect(
        () => MobileFileUploadService.processFileBytes(
          side: SourceSide.a,
          fileName: 'forged_header_600mb.xlsx',
          bytes: forgedZip,
        ),
        throwsA(isA<FormatException>().having((e) => e.message, 'msg', contains('INP-ERR-004'))),
      );

      // 3. Forged Central Directory declaring tiny uncompressed size (16 B) while actual deflate stream expands beyond budget aborts mid-stream
      final deceptivePayload = Uint8List(512 * 1024); // 512 KB of zeros
      final deceptiveArchive = Archive()
        ..addFile(ArchiveFile('xl/worksheets/sheet1.xml', deceptivePayload.length, deceptivePayload));
      final deceptiveZip = Uint8List.fromList(ZipEncoder().encode(deceptiveArchive)!);
      var deceptiveCdOffset = -1;
      for (var i = 0; i <= deceptiveZip.length - 4; i++) {
        if (deceptiveZip[i] == 0x50 &&
            deceptiveZip[i + 1] == 0x4B &&
            deceptiveZip[i + 2] == 0x01 &&
            deceptiveZip[i + 3] == 0x02) {
          deceptiveCdOffset = i;
          break;
        }
      }
      expect(deceptiveCdOffset, greaterThanOrEqualTo(0));
      ByteData.sublistView(deceptiveZip).setUint32(deceptiveCdOffset + 24, 16, Endian.little);
      expect(
        () => MobileFileUploadService.verifyZipArchiveBudgetsForTest(
          deceptiveZip,
          maxSingleEntryBytes: 65536,
          maxTotalUncompressedBytes: 131072,
        ),
        throwsA(isA<FormatException>().having((e) => e.message, 'msg', contains('INP-ERR-004'))),
      );

      // 4. Unsupported compression method (e.g., BZip2 = 12) fails closed without unbounded fallback
      final bzipZip = Uint8List.fromList(forgedZip);
      // Patch local file header compression method (+8..9) and central directory compression method (+10..11) to 12
      ByteData.sublistView(bzipZip).setUint16(8, 12, Endian.little);
      ByteData.sublistView(bzipZip).setUint16(cdOffset + 10, 12, Endian.little);
      ByteData.sublistView(bzipZip).setUint32(cdOffset + 24, 16, Endian.little);
      expect(
        () => MobileFileUploadService.processFileBytes(
          side: SourceSide.a,
          fileName: 'unsupported_bzip2.xlsx',
          bytes: bzipZip,
        ),
        throwsA(isA<FormatException>().having((e) => e.message, 'msg', contains('INP-ERR-004'))),
      );
    });
  });
}

final class _VirtualZeroChunk extends ListBase<int> {
  _VirtualZeroChunk(this._length);
  final int _length;
  @override
  int get length => _length;
  @override
  set length(int newLength) => throw UnsupportedError('immutable');
  @override
  int operator [](int index) => 0x31;
  @override
  void operator []=(int index, int value) => throw UnsupportedError('immutable');
}
