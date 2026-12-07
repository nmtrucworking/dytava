import 'dart:typed_data';

import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/material.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../infrastructure/database/result_query_repository.dart';
import '../../../l10n/app_localizations.dart';

final _refPattern = RegExp(r'^(.*)!R(\d+)/');
final _recordRowPattern = RegExp(r'/record-(\d+)/');

String formatCellLocation(
  WorkflowController flow,
  CellDifference cell,
  SourceSide side,
) {
  final effectiveSide = (side == SourceSide.a &&
          (cell.locationA == null || cell.locationA!.isEmpty) &&
          cell.locationB != null &&
          cell.locationB!.isNotEmpty)
      ? SourceSide.b
      : side;
  final location =
      effectiveSide == SourceSide.a ? cell.locationA : cell.locationB;
  final plan = flow.displayedResult?.planForCell(cell) ??
      flow.result?.planForCell(cell) ??
      flow.result!.plan;
  final source = effectiveSide == SourceSide.a ? plan.a : plan.b;
  final field = effectiveSide == SourceSide.a
      ? cell.mapping.fieldA
      : cell.mapping.fieldB;
  var column = source.fields.indexWhere((f) => f.id == field) + 1;
  var letters = '';
  while (column > 0) {
    column--;
    letters = String.fromCharCode(65 + column % 26) + letters;
    column ~/= 26;
  }
  final reference = location == null ? null : _refPattern.firstMatch(location);
  if (reference != null) {
    return '${reference.group(1)} · $letters${reference.group(2)}';
  }
  if (location != null && !location.startsWith('fixture/')) {
    return location.replaceFirst('!', ' · ');
  }
  final row = location == null
      ? null
      : _recordRowPattern.firstMatch(location)?.group(1);
  return row == null
      ? field
      : '${source.sheetName ?? 'Sheet1'} · $letters${int.parse(row) + 1}';
}

Widget buildResultBadge(String label, Color color, Color bg) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
  child: Text(
    label,
    style: TextStyle(
      fontFamily: DytavaTypography.primaryFont,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: color,
    ),
  ),
);

Widget buildImagePlacementBadge(SourceCell cell) => Builder(
  builder: (context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final isManual = cell.imagePlacement == 'drawingAnchor';
    final label = isManual ? l10n.placeOverCellsBadge : l10n.placeInCellBadge;
    final badgeColor = isManual
        ? (palette.isDark ? palette.modified : const Color(0xFFB45309))
        : palette.info;
    final badgeBg = isManual
        ? (palette.isDark ? palette.modifiedBg : const Color(0xFFFEF3C7))
        : palette.infoBg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: badgeBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isManual ? Icons.layers_outlined : Icons.grid_view_rounded,
            size: 11,
            color: badgeColor,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: badgeColor,
              ),
            ),
          ),
        ],
      ),
    );
  },
);

Widget buildRenderedCellImage(
  SourceCell cell, {
  double height = 76,
  bool showTechnicalDigest = false,
}) {
  final bytes = cell.imageBytes;
  if (bytes == null || bytes.isEmpty) return const SizedBox.shrink();
  final shortSha = (cell.imageDigest != null && cell.imageDigest!.length >= 8)
      ? cell.imageDigest!.substring(0, 8)
      : (cell.imageDigest ?? '');
  final formatLabel = (cell.mediaType ?? 'IMG').toUpperCase();
  final sizeLabel = bytes.length >= 1024
      ? '${(bytes.length / 1024).toStringAsFixed(1)} KB'
      : '${bytes.length} B';
  return Builder(
    builder: (context) {
      final palette = context.dytavaColors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildImagePlacementBadge(cell),
          const SizedBox(height: 6),
          Container(
            height: height,
            width: double.infinity,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: palette.border),
            ),
            child: Image.memory(
              Uint8List.fromList(bytes),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.none,
              errorBuilder: (_, _, _) => Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      size: 16,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '$formatLabel · $sizeLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DytavaTypography.bodySmall.copyWith(
                          fontSize: 10,
                          color: DytavaColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            showTechnicalDigest && shortSha.isNotEmpty
                ? '$formatLabel · $sizeLabel · SHA $shortSha'
                : '$formatLabel · $sizeLabel',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DytavaTypography.dataSmall.copyWith(
              fontSize: 10,
              color: palette.textSecondary,
            ),
          ),
        ],
      );
    },
  );
}

Widget buildResultValueBox(
  String label,
  String value,
  Color bg,
  Color color, {
  SourceCell? sourceCell,
}) => Builder(
  builder: (context) {
    final palette = context.dytavaColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontSize: 10.5,
              color: palette.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 3),
          if (sourceCell != null &&
              sourceCell.kind == CellKind.image &&
              sourceCell.imageBytes != null &&
              sourceCell.imageBytes!.isNotEmpty)
            buildRenderedCellImage(sourceCell, height: 68)
          else
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
                color: color,
              ),
            ),
        ],
      ),
    );
  },
);

Widget buildSingleResultValueBox({
  required String label,
  required Color labelColor,
  required Color bg,
  required Widget child,
}) => Container(
  width: double.infinity,
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  decoration: BoxDecoration(
    color: bg,
    borderRadius: BorderRadius.circular(12),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          fontFamily: DytavaTypography.primaryFont,
          fontSize: 11.5,
          color: labelColor,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 4),
      child,
    ],
  ),
);

bool isSourceCellEmpty(SourceCell cell) =>
    ResultQueryRepository.isStoredSourceCellEmpty(cell);

bool isNumericOrAtomicValue(String a, String b) {
  final sA = a.trim();
  final sB = b.trim();
  if (sA.isEmpty || sB.isEmpty) return false;

  final numPattern = RegExp(
    r'^([\$€£¥₫]|USD|VND|EUR)?\s*[-+(]?[0-9]+([.,][0-9]+)*[)]?\s*([%đ₫]|USD|VND|EUR)?$',
    caseSensitive: false,
  );
  if (numPattern.hasMatch(sA) && numPattern.hasMatch(sB)) return true;

  final boolA = sA.toLowerCase();
  final boolB = sB.toLowerCase();
  if ((boolA == 'true' || boolA == 'false') &&
      (boolB == 'true' || boolB == 'false')) {
    return true;
  }

  final dateTimePattern = RegExp(
    r'^(\d{1,4}[-/.]\d{1,2}[-/.]\d{1,4}|\d{1,2}:\d{2}(:\d{2})?)$',
  );
  if (dateTimePattern.hasMatch(sA) && dateTimePattern.hasMatch(sB)) {
    return true;
  }

  if (sA.startsWith('=') && sB.startsWith('=')) return true;

  if (!sA.contains(' ') &&
      !sB.contains(' ') &&
      sA.length <= 4 &&
      sB.length <= 4) {
    return true;
  }

  return false;
}

class _DiffOp {
  final int type; // 0: equal, -1: delete, 1: insert
  final String text;
  const _DiffOp(this.type, this.text);
}

class _DiffHunk {
  final String prefix;
  final List<_DiffOp> ops;
  final String suffix;
  const _DiffHunk({
    required this.prefix,
    required this.ops,
    required this.suffix,
  });
}

List<_DiffOp> _diffChars(String a, String b) {
  if (a.isEmpty && b.isEmpty) return const [];
  if (a.isEmpty) return [_DiffOp(1, b)];
  if (b.isEmpty) return [_DiffOp(-1, a)];

  final runesA = a.runes.toList(growable: false);
  final runesB = b.runes.toList(growable: false);

  var prefix = 0;
  while (prefix < runesA.length &&
      prefix < runesB.length &&
      runesA[prefix] == runesB[prefix]) {
    prefix++;
  }

  var suffix = 0;
  while (suffix < runesA.length - prefix &&
      suffix < runesB.length - prefix &&
      runesA[runesA.length - 1 - suffix] == runesB[runesB.length - 1 - suffix]) {
    suffix++;
  }

  final midA = runesA.sublist(prefix, runesA.length - suffix);
  final midB = runesB.sublist(prefix, runesB.length - suffix);

  final ops = <_DiffOp>[];
  if (prefix > 0) {
    ops.add(_DiffOp(0, String.fromCharCodes(runesA.sublist(0, prefix))));
  }

  if (midA.length * midB.length > 250000) {
    if (midA.isNotEmpty) ops.add(_DiffOp(-1, String.fromCharCodes(midA)));
    if (midB.isNotEmpty) ops.add(_DiffOp(1, String.fromCharCodes(midB)));
  } else {
    final m = midA.length;
    final n = midB.length;
    final dp = List.generate(m + 1, (_) => Int32List(n + 1));
    for (var i = 1; i <= m; i++) {
      for (var j = 1; j <= n; j++) {
        dp[i][j] = midA[i - 1] == midB[j - 1]
            ? dp[i - 1][j - 1] + 1
            : (dp[i - 1][j] > dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1]);
      }
    }

    var i = m;
    var j = n;
    final midOps = <_DiffOp>[];
    while (i > 0 || j > 0) {
      if (i > 0 && j > 0 && midA[i - 1] == midB[j - 1]) {
        midOps.add(_DiffOp(0, String.fromCharCode(midA[--i])));
        j--;
      } else if (j > 0 && (i == 0 || dp[i][j - 1] >= dp[i - 1][j])) {
        midOps.add(_DiffOp(1, String.fromCharCode(midB[--j])));
      } else {
        midOps.add(_DiffOp(-1, String.fromCharCode(midA[--i])));
      }
    }

    _DiffOp? current;
    for (final op in midOps.reversed) {
      if (current == null) {
        current = op;
      } else if (current.type == op.type) {
        current = _DiffOp(current.type, current.text + op.text);
      } else {
        ops.add(current);
        current = op;
      }
    }
    if (current != null) ops.add(current);
  }

  if (suffix > 0) {
    ops.add(_DiffOp(0, String.fromCharCodes(runesA.sublist(runesA.length - suffix))));
  }

  final merged = <_DiffOp>[];
  for (final op in ops) {
    if (merged.isNotEmpty && merged.last.type == op.type) {
      final last = merged.removeLast();
      merged.add(_DiffOp(last.type, last.text + op.text));
    } else {
      merged.add(op);
    }
  }
  return merged;
}

String _extractWordPrefix(String text, {int maxChars = 14}) {
  if (text.isEmpty) return '';
  final slice = text.length > maxChars ? text.substring(text.length - maxChars) : text;
  if (text.length <= maxChars) return slice;
  final spaceIdx = slice.indexOf(' ');
  if (spaceIdx != -1 && spaceIdx < slice.length - 1) {
    return slice.substring(spaceIdx + 1);
  }
  return slice;
}

String _extractWordSuffix(String text, {int maxChars = 14}) {
  if (text.isEmpty) return '';
  final slice = text.length > maxChars ? text.substring(0, maxChars) : text;
  if (text.length <= maxChars) return slice;
  final spaceIdx = slice.lastIndexOf(' ');
  if (spaceIdx > 0) {
    return slice.substring(0, spaceIdx);
  }
  return slice;
}

List<InlineSpan> _computeTextDiffSpans(
  String a,
  String b, {
  bool isDark = false,
}) {
  final deletedColor = isDark
      ? const Color(0xFFF87171)
      : const Color(0xFFDC2626);
  final insertedColor = isDark
      ? const Color(0xFF4ADE80)
      : const Color(0xFF15803D);
  final baseColor = isDark
      ? const Color(0xFFFBBF24)
      : const Color(0xFF8D5411);

  final deletedStyle = TextStyle(
    color: deletedColor,
    decoration: TextDecoration.lineThrough,
    decorationColor: deletedColor,
    decorationThickness: 2.0,
    fontStyle: FontStyle.italic,
    fontWeight: FontWeight.w700,
  );
  final insertedStyle = TextStyle(
    color: insertedColor,
    fontStyle: FontStyle.italic,
    fontWeight: FontWeight.w700,
  );
  final italicStyle = TextStyle(
    color: baseColor,
    fontStyle: FontStyle.italic,
    fontWeight: FontWeight.w700,
  );
  final separatorStyle = TextStyle(
    color: baseColor,
    fontWeight: FontWeight.w800,
    fontStyle: FontStyle.normal,
  );

  if (a == b) {
    return [TextSpan(text: b, style: italicStyle)];
  }

  final ops = _diffChars(a, b);
  final changeIndices = <int>[];
  for (var i = 0; i < ops.length; i++) {
    if (ops[i].type != 0) changeIndices.add(i);
  }

  if (changeIndices.isEmpty) {
    return [TextSpan(text: b, style: italicStyle)];
  }

  final hunks = <_DiffHunk>[];
  var k = 0;
  while (k < changeIndices.length) {
    final startIdx = changeIndices[k];
    var endIdx = startIdx;
    while (k + 1 < changeIndices.length) {
      final nextIdx = changeIndices[k + 1];
      var gapText = '';
      for (var g = endIdx + 1; g < nextIdx; g++) {
        gapText += ops[g].text;
      }
      final hasWhitespace = gapText.contains(RegExp(r'\s'));
      if (!hasWhitespace && gapText.length <= 3) {
        endIdx = nextIdx;
        k++;
      } else {
        break;
      }
    }

    var prefix = '';
    if (startIdx > 0 && ops[startIdx - 1].type == 0) {
      prefix = _extractWordPrefix(ops[startIdx - 1].text);
    }

    var suffix = '';
    if (endIdx + 1 < ops.length && ops[endIdx + 1].type == 0) {
      suffix = _extractWordSuffix(ops[endIdx + 1].text);
    }

    hunks.add(
      _DiffHunk(
        prefix: prefix,
        ops: ops.sublist(startIdx, endIdx + 1),
        suffix: suffix,
      ),
    );
    k++;
  }

  if (hunks.length == 1 && a.length <= 48 && b.length <= 48) {
    final spans = <InlineSpan>[];
    for (final op in ops) {
      if (op.type == 0) {
        spans.add(TextSpan(text: op.text, style: italicStyle));
      } else if (op.type == -1) {
        spans.add(TextSpan(text: op.text, style: deletedStyle));
      } else if (op.type == 1) {
        spans.add(TextSpan(text: op.text, style: insertedStyle));
      }
    }
    return spans;
  }

  final resultSpans = <InlineSpan>[];
  for (var hIdx = 0; hIdx < hunks.length; hIdx++) {
    if (hIdx > 0) {
      resultSpans.add(TextSpan(text: ' | ', style: separatorStyle));
    }
    final h = hunks[hIdx];
    if (h.prefix.isNotEmpty) {
      resultSpans.add(TextSpan(text: h.prefix, style: italicStyle));
    }
    for (final op in h.ops) {
      if (op.type == -1) {
        resultSpans.add(TextSpan(text: op.text, style: deletedStyle));
      } else if (op.type == 1) {
        resultSpans.add(TextSpan(text: op.text, style: insertedStyle));
      } else {
        resultSpans.add(TextSpan(text: op.text, style: italicStyle));
      }
    }
    if (h.suffix.isNotEmpty) {
      resultSpans.add(TextSpan(text: h.suffix, style: italicStyle));
    }
  }

  return resultSpans;
}

Widget buildInlineTextDiff(String a, String b) => Builder(
  builder: (context) {
    final isDark = context.isDarkMode;
    final spans = _computeTextDiffSpans(a, b, isDark: isDark);
    return RichText(
      text: TextSpan(
        style: TextStyle(
          fontFamily: DytavaTypography.primaryFont,
          fontSize: 15,
          color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF8D5411),
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
        children: spans,
      ),
    );
  },
);

String formatDifferenceChangeTitle(
  CellDifference cell, {
  bool isVietnamese = false,
}) {
  final rule = cell.decision.ruleId.toLowerCase();
  if (isVietnamese) {
    String viType = 'Giá trị';
    if (cell.a.kind == CellKind.image ||
        cell.b.kind == CellKind.image ||
        rule.contains('image')) {
      viType = 'Hình ảnh';
    } else if (rule.contains('bool') ||
        isBooleanString(cell.a.rawLexeme) ||
        isBooleanString(cell.b.rawLexeme)) {
      viType = 'Giá trị Đúng/Sai';
    } else if (rule.contains('dec') || rule.contains('num')) {
      viType = 'Giá trị số';
    } else if (rule.contains('date')) {
      viType = 'Ngày tháng';
    } else if (rule.contains('text')) {
      viType = 'Văn bản';
    }
    return switch (cell.decision.status) {
      DecisionStatus.different => '$viType đã thay đổi',
      DecisionStatus.equivalent => '$viType tương đương',
      DecisionStatus.unresolved => '$viType cần kiểm tra',
      DecisionStatus.exact => '$viType giống nhau',
    };
  }
  String typeName = 'Value';
  if (cell.a.kind == CellKind.image ||
      cell.b.kind == CellKind.image ||
      rule.contains('image')) {
    typeName = 'Image value';
  } else if (rule.contains('bool') ||
      isBooleanString(cell.a.rawLexeme) ||
      isBooleanString(cell.b.rawLexeme)) {
    typeName = 'Boolean value';
  } else if (rule.contains('dec') || rule.contains('num')) {
    typeName = 'Numeric value';
  } else if (rule.contains('date')) {
    typeName = 'Date value';
  } else if (rule.contains('text')) {
    typeName = 'Text value';
  }

  return switch (cell.decision.status) {
    DecisionStatus.different => '$typeName changed',
    DecisionStatus.equivalent => '$typeName equivalent',
    DecisionStatus.unresolved => '$typeName unresolved',
    DecisionStatus.exact => '$typeName identical',
  };
}

bool isBooleanString(String? s) {
  if (s == null) return false;
  final l = s.trim().toLowerCase();
  return l == 'true' || l == 'false' || l == 'yes' || l == 'no';
}

String formatNormalizedLabel(CanonicalValue? canonical, String? raw) {
  if (canonical != null) return canonical.label;
  if (raw != null) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'no') return 'false';
    if (lower == 'yes') return 'true';
    return raw;
  }
  return '—';
}

String formatRuleTypeLabel(
  CellDifference cell, {
  bool isVietnamese = false,
}) {
  final rule = cell.decision.ruleId.toLowerCase();
  if (cell.a.kind == CellKind.image ||
      cell.b.kind == CellKind.image ||
      rule.contains('image')) {
    return isVietnamese ? 'Hình ảnh' : 'Image';
  }
  if (rule.contains('bool') ||
      isBooleanString(cell.a.rawLexeme) ||
      isBooleanString(cell.b.rawLexeme)) {
    return isVietnamese ? 'Đúng / Sai' : 'Yes / No';
  }
  if (rule.contains('dec') || rule.contains('num')) {
    return isVietnamese ? 'Số' : 'Number';
  }
  if (rule.contains('date')) {
    return isVietnamese ? 'Ngày tháng' : 'Date';
  }
  if (rule.contains('text')) {
    return isVietnamese ? 'Văn bản' : 'Text';
  }
  return isVietnamese ? 'Khác' : 'General';
}
