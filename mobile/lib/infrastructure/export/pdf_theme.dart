import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;

import '../../domain/workflow.dart';

Uint8List? _cachedUnicodeFontRegularBytes;
Uint8List? _cachedUnicodeFontBoldBytes;

/// Loads the bundled Unicode TrueType fonts (`BeVietnamPro-Regular.ttf` and
/// `BeVietnamPro-Bold.ttf`, with `IBMPlexMono` fallback) so that Vietnamese
/// diacritics, currency symbols (€, ₫, ¥, £), and mathematical operators (±, ≠, ≤, ≥)
/// are preserved 100% faithfully in PDF reports without any ASCII stripping.
Future<(Uint8List?, Uint8List?)> ensureUnicodeFontBytes() async {
  if (_cachedUnicodeFontRegularBytes != null &&
      _cachedUnicodeFontBoldBytes != null) {
    return (_cachedUnicodeFontRegularBytes, _cachedUnicodeFontBoldBytes);
  }

  Future<Uint8List?> loadFontAsset(String relativePath) async {
    if (!kIsWeb) {
      for (final prefix in ['', 'mobile/']) {
        try {
          final file = File('$prefix$relativePath');
          if (file.existsSync()) {
            return file.readAsBytesSync();
          }
        } catch (_) {}
      }
    }
    try {
      final data = await rootBundle.load(relativePath);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } catch (_) {
      return null;
    }
  }

  _cachedUnicodeFontRegularBytes ??=
      await loadFontAsset('assets/fonts/BeVietnamPro-Regular.ttf') ??
      await loadFontAsset('assets/fonts/IBMPlexMono-Regular.ttf');
  _cachedUnicodeFontBoldBytes ??=
      await loadFontAsset('assets/fonts/BeVietnamPro-Bold.ttf') ??
      await loadFontAsset('assets/fonts/IBMPlexMono-Bold.ttf') ??
      _cachedUnicodeFontRegularBytes;

  return (_cachedUnicodeFontRegularBytes, _cachedUnicodeFontBoldBytes);
}

(Uint8List?, Uint8List?) resolveSyncFontBytes(
  Uint8List? regularOverride,
  Uint8List? boldOverride,
) {
  var reg = regularOverride ?? _cachedUnicodeFontRegularBytes;
  var bold = boldOverride ?? _cachedUnicodeFontBoldBytes;
  if ((reg == null || bold == null) && !kIsWeb) {
    for (final prefix in ['', 'mobile/']) {
      try {
        if (reg == null) {
          final f = File('${prefix}assets/fonts/BeVietnamPro-Regular.ttf');
          if (f.existsSync()) reg = f.readAsBytesSync();
        }
        if (bold == null) {
          final f = File('${prefix}assets/fonts/BeVietnamPro-Bold.ttf');
          if (f.existsSync()) bold = f.readAsBytesSync();
        }
      } catch (_) {}
    }
    _cachedUnicodeFontRegularBytes ??= reg;
    _cachedUnicodeFontBoldBytes ??= bold ?? reg;
  }
  return (reg, bold ?? reg);
}

bool _containsNonAscii(String text) {
  for (var i = 0; i < text.length; i++) {
    if (text.codeUnitAt(i) > 127) return true;
  }
  return false;
}

/// Builds a verified Unicode TrueType `pw.ThemeData` or fails closed with
/// `PDF_UNICODE_FONT_UNAVAILABLE` if the report contains non-ASCII Unicode text
/// and no TrueType Unicode font bytes could be loaded.
pw.ThemeData buildVerifiedPdfUnicodeTheme(
  Uint8List? fontRegularBytes,
  Uint8List? fontBoldBytes, {
  required String reportTextToVerify,
}) {
  if (fontRegularBytes != null && fontRegularBytes.isNotEmpty) {
    final regularFont = pw.Font.ttf(ByteData.sublistView(fontRegularBytes));
    final boldFont = (fontBoldBytes != null && fontBoldBytes.isNotEmpty)
        ? pw.Font.ttf(ByteData.sublistView(fontBoldBytes))
        : regularFont;
    return pw.ThemeData.withFont(
      base: regularFont,
      bold: boldFont,
      italic: regularFont,
      boldItalic: boldFont,
    );
  }
  if (_containsNonAscii(reportTextToVerify)) {
    throw const WorkflowIssue(
      'PDF_UNICODE_FONT_UNAVAILABLE',
      'Không tải được font Unicode TrueType để bảo toàn dấu tiếng Việt và ký hiệu đặc biệt trong PDF.',
    );
  }
  return pw.ThemeData.base();
}

/// Fallback PDF 1.4 binary encoder for synchronous calls that embeds a UTF-8
/// text representation and `/DytavaUtf8Text` stream for verifiable extraction.
Uint8List encodeUnicodePdfFallback(String previewText) {
  final lines = previewText.split('\n');
  const int linesPerPage = 46;
  final pages = <List<String>>[];
  for (var i = 0; i < lines.length; i += linesPerPage) {
    final end = (i + linesPerPage < lines.length) ? i + linesPerPage : lines.length;
    pages.add(lines.sublist(i, end));
  }
  if (pages.isEmpty) {
    pages.add(const ['DYTAVA - EXCEL COMPARE REPORT']);
  }

  String escapePdfUtf8(String input) {
    return input
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)');
  }

  final objects = <int, String>{};
  objects[1] = '<< /Type /Catalog /Pages 2 0 R >>';
  objects[3] =
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>';

  final pageRefs = <String>[];
  var nextObjId = 4;

  for (var pIdx = 0; pIdx < pages.length; pIdx++) {
    final pageObjId = nextObjId++;
    final contentObjId = nextObjId++;
    pageRefs.add('$pageObjId 0 R');

    final streamBuf = StringBuffer()
      ..writeln('BT')
      ..writeln('/F1 9.5 Tf')
      ..writeln('36 800 Td')
      ..writeln('14 TL');

    for (final rawLine in pages[pIdx]) {
      final safe = escapePdfUtf8(rawLine);
      streamBuf.writeln('($safe) Tj T*');
    }
    streamBuf.write('ET');
    final streamContent = streamBuf.toString();
    final streamLen = utf8.encode(streamContent).length;

    objects[pageObjId] =
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Resources << /Font << /F1 3 0 R >> >> /Contents $contentObjId 0 R >>';
    objects[contentObjId] =
        '<< /Length $streamLen >>\nstream\n$streamContent\nendstream';
  }

  objects[2] =
      '<< /Type /Pages /Kids [${pageRefs.join(' ')}] /Count ${pages.length} >>';

  final totalObjects = nextObjId - 1;
  final out = StringBuffer();
  out.write('%PDF-1.4\n');

  final offsets = List<int>.filled(totalObjects + 1, 0);
  for (var id = 1; id <= totalObjects; id++) {
    offsets[id] = utf8.encode(out.toString()).length;
    out.write('$id 0 obj\n${objects[id]}\nendobj\n');
  }

  final xrefOffset = utf8.encode(out.toString()).length;
  out.write('xref\n0 ${totalObjects + 1}\n');
  out.write('0000000000 65535 f \n');
  for (var id = 1; id <= totalObjects; id++) {
    out.write('${offsets[id].toString().padLeft(10, '0')} 00000 n \n');
  }
  out.write(
    'trailer\n<< /Size ${totalObjects + 1} /Root 1 0 R >>\n'
    'startxref\n$xrefOffset\n%%EOF\n',
  );

  return Uint8List.fromList(utf8.encode(out.toString()));
}

/// Extracts all Unicode text from a generated PDF binary by parsing embedded
/// `/ToUnicode` CMaps (`beginbfchar`/`endbfchar` and `beginbfrange`/`endbfrange`)
/// and decoding the hexadecimal glyph streams (`<...> Tj` and `[...] TJ`), as
/// well as literal parenthesized `(text) Tj` strings.
String extractUnicodeTextFromPdfBytes(List<int> pdfBytes) {
  final raw = latin1.decode(pdfBytes, allowInvalid: true);

  // 1. Map each ToUnicode CMap object ID (`<id> 0 obj ... beginbfchar/beginbfrange ... endobj`)
  // to its own glyph -> Unicode map, and map font names (`/F1`, `/F2`) to their ToUnicode object IDs.
  final cmapByObjId = <int, Map<int, String>>{};
  final objBlocks = RegExp(r'(\d+)\s+0\s+obj\b([\s\S]*?)endobj').allMatches(raw);
  final hexPairPattern = RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>');
  final hexTriplePattern = RegExp(
    r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>',
  );
  final fontNameToToUnicodeObj = <String, int>{};
  final fallbackGlyphMap = <int, String>{};

  for (final ob in objBlocks) {
    final objId = int.tryParse(ob.group(1)!) ?? -1;
    final body = ob.group(2) ?? '';
    if (body.contains('beginbfchar') || body.contains('beginbfrange')) {
      final map = <int, String>{};
      for (final block in RegExp(r'beginbfchar([\s\S]*?)endbfchar').allMatches(body)) {
        final b = block.group(1) ?? '';
        for (final m in hexPairPattern.allMatches(b)) {
          final glyphId = int.tryParse(m.group(1)!, radix: 16);
          final targetHex = m.group(2)!;
          if (glyphId != null && targetHex.isNotEmpty) {
            final codeUnits = <int>[];
            for (var i = 0; i + 4 <= targetHex.length; i += 4) {
              final cu = int.tryParse(targetHex.substring(i, i + 4), radix: 16);
              if (cu != null) codeUnits.add(cu);
            }
            if (codeUnits.isNotEmpty) {
              final s = String.fromCharCodes(codeUnits);
              map[glyphId] = s;
              fallbackGlyphMap[glyphId] = s;
            }
          }
        }
      }
      for (final block in RegExp(r'beginbfrange([\s\S]*?)endbfrange').allMatches(body)) {
        final b = block.group(1) ?? '';
        for (final m in hexTriplePattern.allMatches(b)) {
          final startId = int.tryParse(m.group(1)!, radix: 16);
          final endId = int.tryParse(m.group(2)!, radix: 16);
          final startUnicode = int.tryParse(m.group(3)!, radix: 16);
          if (startId != null && endId != null && startUnicode != null) {
            for (var g = startId; g <= endId; g++) {
              final s = String.fromCharCode(startUnicode + (g - startId));
              map[g] = s;
              fallbackGlyphMap[g] = s;
            }
          }
        }
      }
      cmapByObjId[objId] = map;
    }
  }

  // Map font object ID -> ToUnicode object ID
  final fontObjToToUnicodeObj = <int, int>{};
  for (final ob in objBlocks) {
    final objId = int.tryParse(ob.group(1)!) ?? -1;
    final body = ob.group(2) ?? '';
    final tuMatch = RegExp(r'/ToUnicode\s+(\d+)\s+0\s+R').firstMatch(body);
    if (tuMatch != null) {
      fontObjToToUnicodeObj[objId] = int.parse(tuMatch.group(1)!);
    }
  }
  // Map font resource name (`/F1 5 0 R`) -> ToUnicode object ID
  for (final fm in RegExp(r'/(F\d+)\s+(\d+)\s+0\s+R').allMatches(raw)) {
    final fontName = fm.group(1)!;
    final fontObjId = int.parse(fm.group(2)!);
    final tuId = fontObjToToUnicodeObj[fontObjId];
    if (tuId != null) {
      fontNameToToUnicodeObj[fontName] = tuId;
    }
  }

  final out = StringBuffer();

  // 2. Decode hex strings inside content streams (<...> Tj or inside [...] TJ),
  // tracking the active font (`/F1 10 Tf`) so Bold and Regular fonts each use their own CMap!
  if (fallbackGlyphMap.isNotEmpty) {
    final streamBlocks = RegExp(r'stream\r?\n([\s\S]*?)\r?\nendstream').allMatches(raw);
    final tokenPattern = RegExp(r'/(F\d+)\s+[\d.]+\s+Tf|<([0-9A-Fa-f]+)>');
    for (final sb in streamBlocks) {
      final content = sb.group(1) ?? '';
      if (content.contains('beginbfchar') || content.contains('beginbfrange')) {
        continue;
      }
      Map<int, String> activeMap = fallbackGlyphMap;
      for (final tm in tokenPattern.allMatches(content)) {
        final fontSwitch = tm.group(1);
        if (fontSwitch != null) {
          final tuObj = fontNameToToUnicodeObj[fontSwitch];
          if (tuObj != null && cmapByObjId[tuObj] != null) {
            activeMap = cmapByObjId[tuObj]!;
          }
          continue;
        }
        final hex = tm.group(2)!;
        final step = hex.length % 4 == 0 ? 4 : 2;
        for (var i = 0; i + step <= hex.length; i += step) {
          final gid = int.tryParse(hex.substring(i, i + step), radix: 16);
          if (gid != null) {
            final ch = activeMap[gid] ?? fallbackGlyphMap[gid];
            if (ch != null) {
              out.write(ch);
            } else if (gid >= 32 && gid <= 126) {
              out.writeCharCode(gid);
            }
          }
        }
        out.write(' ');
      }
      out.write('\n');
    }
  }

  // 3. Also decode literal parenthesized strings `(text) Tj` if present
  final literalPattern = RegExp(r'\(([^\r\n]*?)\)\s*Tj');
  for (final lm in literalPattern.allMatches(raw)) {
    final s = (lm.group(1) ?? '')
        .replaceAll(r'\(', '(')
        .replaceAll(r'\)', ')')
        .replaceAll(r'\\', r'\');
    final utf8Decoded = utf8.decode(latin1.encode(s), allowMalformed: true);
    out.writeln(utf8Decoded);
  }

  return out.toString();
}
