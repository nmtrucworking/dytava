import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:xml/xml.dart';
import 'package:excelcompare_core/excelcompare_core.dart';

String? resolveXlsxPart(String owner, String? target) {
  if (target == null ||
      target.isEmpty ||
      RegExp(r'^[a-z][a-z\d+.-]*:', caseSensitive: false).hasMatch(target) ||
      RegExp(r'[\\?#]').hasMatch(target)) {
    return null;
  }
  final parts = target.startsWith('/')
      ? <String>[]
      : (owner.split('/')..removeLast());
  for (final p in target.split('/')) {
    if (p.isEmpty || p == '.') continue;
    if (p == '..') {
      if (parts.isEmpty) return null;
      parts.removeLast();
    } else {
      parts.add(p);
    }
  }
  return parts.join('/');
}

final class XlsxSheetContent {
  XlsxSheetContent(this.path, this.cells, this.warnings);
  final String path;
  final Map<String, SourceCell> cells;
  final List<String> warnings;
}

Map<String, XlsxSheetContent> inspectXlsxCellContent(Archive archive) {
  XmlDocument? doc(String? path) {
    final f = path == null ? null : archive.findFile(path);
    if (f == null) return null;
    final value = utf8.decode(f.content);
    if (value.contains('<!DOCTYPE')) {
      throw const FormatException('Không hỗ trợ DTD trong workbook.');
    }
    return XmlDocument.parse(
      value.replaceAll('\r\n', '\n').replaceAll('\r', '\n'),
    );
  }

  List<XmlElement> all(XmlNode? node, String name) =>
      node?.descendants
          .whereType<XmlElement>()
          .where((e) => e.name.local == name)
          .toList() ??
      [];
  List<XmlElement> child(XmlNode? node, String name) =>
      node?.children
          .whereType<XmlElement>()
          .where((e) => e.name.local == name)
          .toList() ??
      [];
  T? at<T>(List<T> list, int index) =>
      index < 0 || index >= list.length ? null : list[index];
  int index(String? value) => value != null && RegExp(r'^\d+$').hasMatch(value)
      ? int.tryParse(value) ?? -1
      : -1;
  String? attr(XmlElement? e, String name) =>
      e?.attributes.where((a) => a.name.local == name).firstOrNull?.value;
  Map<String, ({String? path, String type})> rels(String owner) {
    final parts = owner.split('/'), file = parts.removeLast();
    final path = [...parts, '_rels', '$file.rels'].join('/');
    return {
      for (final r in all(doc(path), 'Relationship'))
        r.getAttribute('Id') ?? '': (
          path: r.getAttribute('TargetMode') == 'External'
              ? null
              : resolveXlsxPart(owner, r.getAttribute('Target')),
          type: r.getAttribute('Type') ?? '',
        ),
    };
  }

  const workbookPath = 'xl/workbook.xml';
  String? related(String suffix, String fallback, List<String> owners) {
    for (final owner in owners) {
      for (final rel in rels(owner).values) {
        if (rel.type.endsWith('/$suffix')) return rel.path;
      }
    }
    return archive.findFile(fallback) == null ? null : fallback;
  }

  final metaPath = related('sheetMetadata', 'xl/metadata.xml', [workbookPath]),
      meta = doc(metaPath);
  final owners = [workbookPath, ?metaPath];
  final values = all(
    doc(related('rdRichValue', 'xl/richData/rdrichvalue.xml', owners)),
    'rv',
  );
  final structures = all(
    doc(
      related(
        'rdRichValueStructure',
        'xl/richData/rdrichvaluestructure.xml',
        owners,
      ),
    ),
    's',
  );
  final richRelPath = related(
    'richValueRel',
    'xl/richData/richValueRel.xml',
    owners,
  );
  final richIds = all(
    doc(richRelPath),
    'rel',
  ).map((n) => attr(n, 'id')).toList();
  final media = richRelPath == null
      ? <String, ({String? path, String type})>{}
      : rels(richRelPath);
  final types = all(meta, 'metadataType'),
      blocks = child(all(meta, 'valueMetadata').firstOrNull, 'bk'),
      futures = all(meta, 'futureMetadata');
  final images = <String, SourceCell>{};
  SourceCell unsupported(String reason) => SourceCell(
    CellKind.unsupported,
    rawLexeme: '[Chưa đọc được nội dung ô: $reason]',
    contentIssue: reason,
  );
  SourceCell richCell(String vm) {
    final block = at(blocks, index(vm) - 1);
    if (block == null) return unsupported('Metadata ô không hợp lệ');
    final rc = child(block, 'rc')
        .where(
          (n) =>
              at(types, index(n.getAttribute('t')) - 1)?.getAttribute('name') ==
              'XLRICHVALUE',
        )
        .firstOrNull;
    if (rc == null) return unsupported('Kiểu dữ liệu liên kết chưa hỗ trợ');
    final future = futures
        .where((n) => n.getAttribute('name') == 'XLRICHVALUE')
        .firstOrNull;
    final rvb = all(
      at(child(future, 'bk'), index(rc.getAttribute('v'))),
      'rvb',
    ).firstOrNull;
    final rv = at(values, index(rvb?.getAttribute('i'))),
        structure = at(structures, index(rv?.getAttribute('s')));
    if (structure?.getAttribute('t') != '_localImage') {
      return unsupported('Rich value chưa hỗ trợ hoặc thiếu cấu trúc ảnh');
    }
    final keys = child(structure, 'k'), vals = child(rv, 'v');
    final field = keys.indexWhere(
      (k) => k.getAttribute('n') == '_rvRel:LocalImageIdentifier',
    );
    final id = at(richIds, index(at(vals, field)?.innerText)), rel = media[id];
    final file = rel?.type.endsWith('/image') == true && rel?.path != null
        ? archive.findFile(rel!.path!)
        : null;
    if (file == null || file.size == 0) {
      return unsupported('Thiếu media hoặc ảnh là liên kết ngoài');
    }
    return images.putIfAbsent('placeInCell:${rel!.path!}', () {
      final bytes = List<int>.unmodifiable(file.content),
          digest = sha256.convert(bytes).toString();
      return SourceCell(
        CellKind.image,
        rawLexeme: '[Ảnh trong ô · SHA-256 $digest]',
        imageBytes: bytes,
        imageDigest: digest,
        mediaType: file.name.split('.').last.toLowerCase(),
        imagePlacement: 'placeInCell',
      );
    });
  }

  final workbook = doc(workbookPath),
      workbookRels = rels(workbookPath),
      result = <String, XlsxSheetContent>{};
  for (final s in all(workbook, 'sheet')) {
    final rel = workbookRels[attr(s, 'id')];
    if (rel?.path == null) {
      throw const FormatException('Thiếu relationship của sheet.');
    }
    if (rel!.type.isNotEmpty && !rel.type.endsWith('/worksheet')) {
      throw const FormatException(
        'Loại sheet này chưa được hỗ trợ trong so sánh worksheet.',
      );
    }
    final sheet = doc(rel.path),
        name = s.getAttribute('name') ?? '',
        cells = <String, SourceCell>{},
        warnings = <String>[];
    if (name.trim().isEmpty || result.containsKey(name)) {
      throw const FormatException('Tên worksheet bị thiếu hoặc trùng.');
    }
    if (sheet == null) {
      throw const FormatException('Thiếu dữ liệu của worksheet.');
    }
    for (final c in all(sheet, 'c')) {
      final address = c.getAttribute('r');
      if (address == null) continue;
      final vm = c.getAttribute('vm'),
          formula = all(c, 'f').map((e) => e.innerText).join();
      if (vm != null) {
        cells[address] = richCell(vm);
      } else if (RegExp(
        r'(?:^|[^\w.])(?:_xlfn\.)?(?:_xlws\.)?(?:IMAGE|DISPIMG)\s*\(',
        caseSensitive: false,
      ).hasMatch(formula)) {
        cells[address] = unsupported(
          'Công thức ảnh/ảnh từ URL chưa có dữ liệu ảnh nhúng được xác thực',
        );
      }
    }
    if (all(sheet, 'drawing').isNotEmpty ||
        all(sheet, 'legacyDrawing').isNotEmpty) {
      final drawingInspection = _inspectSheetDrawings(
        archive,
        doc,
        all,
        rels,
        rel.path!,
        images,
      );
      for (final entry in drawingInspection.anchoredCells.entries) {
        cells.putIfAbsent(entry.key, () => entry.value);
      }
      if (drawingInspection.imageAnchors.isNotEmpty) {
        warnings.add(
          '$name: Có ${drawingInspection.imageAnchors.length} ảnh chèn nổi trên mặt bảng (${drawingInspection.imageAnchors.join(', ')}) — đối chiếu theo ô gần nhất, không cố định trong ô.',
        );
      }
      if (drawingInspection.chartAnchors.isNotEmpty) {
        warnings.add(
          '$name: Có ${drawingInspection.chartAnchors.length} biểu đồ trên mặt bảng (${drawingInspection.chartAnchors.join(', ')}) — chỉ so sánh bảng số liệu gốc, không so sánh hình biểu đồ.',
        );
      }
      if (drawingInspection.shapeAnchors.isNotEmpty) {
        warnings.add(
          '$name: Có ${drawingInspection.shapeAnchors.length} hình vẽ/hộp văn bản nổi (${drawingInspection.shapeAnchors.join(', ')}) — nằm ngoài lưới ô nên không tính vào thay đổi ô.',
        );
      }
      if (drawingInspection.imageAnchors.isEmpty &&
          drawingInspection.chartAnchors.isEmpty &&
          drawingInspection.shapeAnchors.isEmpty) {
        warnings.add(
          '$name: Có đối tượng đồ họa nổi ngoài lưới ô nên không so sánh như giá trị ô.',
        );
      }
    }
    if (all(sheet, 'oleObject').isNotEmpty) {
      warnings.add('$name: đối tượng OLE nhúng chưa được so sánh.');
    }
    if (all(sheet, 'mergeCell').isNotEmpty) {
      warnings.add('$name: ô gộp giữ giá trị tại ô neo; không tự điền xuống.');
    }
    if (s.getAttribute('state') == 'hidden' ||
        s.getAttribute('state') == 'veryHidden') {
      warnings.add('$name: sheet ẩn được đưa vào phạm vi toàn workbook.');
    }
    if (cells.values.any((c) => c.kind == CellKind.unsupported)) {
      warnings.add(
        '$name: có nội dung ô chưa đọc được; kết quả được giữ ở trạng thái chưa kết luận.',
      );
    }
    result[name] = XlsxSheetContent(rel.path!, cells, warnings);
  }
  return result;
}

({
  List<String> imageAnchors,
  List<String> chartAnchors,
  List<String> shapeAnchors,
  Map<String, SourceCell> anchoredCells,
})
_inspectSheetDrawings(
  Archive archive,
  XmlDocument? Function(String?) doc,
  List<XmlElement> Function(XmlNode?, String) all,
  Map<String, ({String? path, String type})> Function(String) rels,
  String sheetPath,
  Map<String, SourceCell> imageCache,
) {
  final sheetRels = rels(sheetPath);
  final imageAnchors = <String>[];
  final chartAnchors = <String>[];
  final shapeAnchors = <String>[];
  final anchoredCells = <String, SourceCell>{};
  String colLetters(int colZeroBased) {
    var col = colZeroBased + 1;
    var out = '';
    while (col > 0) {
      col--;
      out = String.fromCharCode(65 + col % 26) + out;
      col ~/= 26;
    }
    return out;
  }

  for (final rel in sheetRels.values) {
    if (!rel.type.endsWith('/drawing') || rel.path == null) continue;
    final drawingDoc = doc(rel.path);
    if (drawingDoc == null) continue;
    final drawingRels = rels(rel.path!);
    for (final anchorTag in [
      'twoCellAnchor',
      'oneCellAnchor',
      'absoluteAnchor',
    ]) {
      for (final anchor in all(drawingDoc, anchorTag)) {
        final fromElem = all(anchor, 'from').firstOrNull;
        String? anchorCell;
        if (fromElem != null) {
          final col = int.tryParse(
            all(fromElem, 'col').firstOrNull?.innerText ?? '',
          );
          final row = int.tryParse(
            all(fromElem, 'row').firstOrNull?.innerText ?? '',
          );
          if (col != null && row != null && col >= 0 && row >= 0) {
            anchorCell = '${colLetters(col)}${row + 1}';
          }
        }
        String? embedId;
        for (final blip in [
          ...all(anchor, 'blip'),
          ...all(anchor, 'svgBlip'),
          ...all(anchor, 'imagedata'),
        ]) {
          final candidate = blip.attributes
              .where(
                (a) =>
                    a.name.local == 'embed' ||
                    a.name.local == 'link' ||
                    a.name.local == 'id',
              )
              .firstOrNull
              ?.value;
          if (candidate != null && candidate.isNotEmpty) {
            embedId = candidate;
            if (drawingRels.containsKey(candidate)) break;
          }
        }
        var mediaRel = embedId != null ? drawingRels[embedId] : null;
        if (mediaRel == null && all(anchor, 'pic').isNotEmpty) {
          mediaRel = drawingRels.values
              .where((r) => r.type.endsWith('/image') && r.path != null)
              .firstOrNull;
        }
        final mediaPath = mediaRel?.path;
        final mediaFile =
            (mediaPath != null ? archive.findFile(mediaPath) : null) ??
            (mediaPath == null
                ? null
                : (() {
                    final baseName = mediaPath.split('/').last.toLowerCase();
                    return archive.files
                        .where(
                          (f) =>
                              f.name.toLowerCase() == mediaPath.toLowerCase() ||
                              f.name.toLowerCase() == 'xl/media/$baseName',
                        )
                        .firstOrNull;
                  })());
        if (mediaFile != null && mediaFile.size > 0) {
          final cell = imageCache.putIfAbsent(
            'drawingAnchor:$mediaPath:${anchorCell ?? "free"}',
            () {
              final bytes = List<int>.unmodifiable(mediaFile.content);
              final digest = sha256.convert(bytes).toString();
              return SourceCell(
                CellKind.image,
                rawLexeme:
                    '[Ảnh nổi trên bảng${anchorCell != null ? " · gần ô $anchorCell" : ""}]',
                imageBytes: bytes,
                imageDigest: digest,
                mediaType: mediaFile.name.split('.').last.toLowerCase(),
                imagePlacement: 'drawingAnchor',
              );
            },
          );
          if (anchorCell != null) {
            anchoredCells.putIfAbsent(anchorCell, () => cell);
          }
          imageAnchors.add(
            anchorCell != null ? 'gần ô $anchorCell' : 'vị trí tự do',
          );
        } else {
          final locLabel = anchorCell != null
              ? 'gần ô $anchorCell'
              : 'vị trí tự do';
          if (all(anchor, 'chart').isNotEmpty ||
              all(anchor, 'graphicFrame').isNotEmpty) {
            chartAnchors.add(locLabel);
          } else {
            shapeAnchors.add(locLabel);
          }
        }
      }
    }
  }
  return (
    imageAnchors: imageAnchors,
    chartAnchors: chartAnchors,
    shapeAnchors: shapeAnchors,
    anchoredCells: anchoredCells,
  );
}
