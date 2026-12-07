import 'package:flutter/services.dart';
import 'package:xml/xml.dart';
import '../domain/ocr_models.dart';
import '../domain/ocr_session.dart';
import '../domain/table_structure.dart';

final class SlanetStructureAdapter implements OcrStructureRecognitionPort {
  const SlanetStructureAdapter();
  static const _channel = MethodChannel('dytava/ocr/inference');
  @override
  Future<TableStructure> recognizeStructure(OcrProcessedImage image) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'structure',
      {'png': image.pngBytes},
    );
    if (result == null || result['engineId'] != 'slanet-plus-onnx') {
      throw const FormatException('Sai model cấu trúc bảng.');
    }
    return decode(List<String>.from(result['tokens'] as List), [
      for (final polygon in result['polygons'] as List)
        [
          for (final p in polygon as List)
            OcrPoint((p[0] as num).toDouble(), (p[1] as num).toDouble()),
        ],
    ]);
  }

  /// Attention tags define topology; robust shared boundaries remove tiny
  /// model-box overlaps. Reject holes/invalid spans rather than invent cells.
  static TableStructure decode(
    List<String> tokens,
    List<List<OcrPoint>> polygons,
  ) {
    final document = XmlDocument.parse('<table>${tokens.join()}</table>');
    final rows = document.findAllElements('tr').toList();
    if (rows.isEmpty || rows.length > 500) {
      throw const FormatException('Không có cấu trúc hàng hợp lệ.');
    }
    final covered = <OcrCellRef>{};
    final drafts =
        <
          ({
            int row,
            int column,
            int rowSpan,
            int columnSpan,
            bool header,
            OcrBox box,
          })
        >[];
    var cursor = 0, columns = 0;
    for (var r = 0; r < rows.length; r++) {
      var c = 0;
      for (final element in rows[r].childElements.where(
        (e) => e.name.local == 'td' || e.name.local == 'th',
      )) {
        while (covered.contains(OcrCellRef(r, c))) {
          c++;
        }
        final rowSpan = int.tryParse(element.getAttribute('rowspan') ?? '1');
        final columnSpan = int.tryParse(element.getAttribute('colspan') ?? '1');
        if (rowSpan == null ||
            columnSpan == null ||
            rowSpan < 1 ||
            columnSpan < 1 ||
            r + rowSpan > rows.length ||
            c + columnSpan > 64 ||
            cursor >= polygons.length) {
          throw const FormatException(
            'Span hoặc số vùng ô SLANet không hợp lệ.',
          );
        }
        final box = OcrBox.fromPoints(polygons[cursor++]);
        if (![
              box.left,
              box.top,
              box.right,
              box.bottom,
            ].every((n) => n.isFinite) ||
            box.width <= 0 ||
            box.height <= 0) {
          throw const FormatException('Vùng ô SLANet bị thiếu hoặc suy biến.');
        }
        for (var dr = 0; dr < rowSpan; dr++) {
          for (var dc = 0; dc < columnSpan; dc++) {
            if (!covered.add(OcrCellRef(r + dr, c + dc))) {
              throw const FormatException('Các span SLANet chồng nhau.');
            }
          }
        }
        final header =
            element.name.local == 'th' ||
            element.ancestors.whereType<XmlElement>().any(
              (e) => e.name.local == 'thead',
            );
        drafts.add((
          row: r,
          column: c,
          rowSpan: rowSpan,
          columnSpan: columnSpan,
          header: header,
          box: box,
        ));
        c += columnSpan;
        if (c > columns) columns = c;
      }
    }
    if (cursor != polygons.length) {
      throw const FormatException('Số polygon không khớp số ô SLANet.');
    }
    final xs = <int, List<double>>{}, ys = <int, List<double>>{};
    for (final d in drafts) {
      xs.putIfAbsent(d.column, () => []).add(d.box.left);
      xs.putIfAbsent(d.column + d.columnSpan, () => []).add(d.box.right);
      ys.putIfAbsent(d.row, () => []).add(d.box.top);
      ys.putIfAbsent(d.row + d.rowSpan, () => []).add(d.box.bottom);
    }
    List<double> boundaries(Map<int, List<double>> values, int count) {
      final result = <double>[];
      for (var i = 0; i <= count; i++) {
        final group = values[i];
        if (group == null || group.isEmpty) {
          throw const FormatException('Thiếu biên lưới SLANet.');
        }
        group.sort();
        result.add(
          group.length.isOdd
              ? group[group.length ~/ 2]
              : (group[group.length ~/ 2 - 1] + group[group.length ~/ 2]) / 2,
        );
        if (result.length > 1 && result.last <= result[result.length - 2]) {
          throw const FormatException('Biên lưới SLANet không tăng.');
        }
      }
      return result;
    }

    final x = boundaries(xs, columns), y = boundaries(ys, rows.length);
    return TableStructure(
      rows: rows.length,
      columns: columns,
      engine: 'slanet-plus-onnx',
      cells: [
        for (final d in drafts)
          TableRegionCell(
            row: d.row,
            column: d.column,
            rowSpan: d.rowSpan,
            columnSpan: d.columnSpan,
            isHeader: d.header,
            box: OcrBox(
              x[d.column],
              y[d.row],
              x[d.column + d.columnSpan],
              y[d.row + d.rowSpan],
            ),
          ),
      ],
    );
  }
}
