import 'dart:math' as math;
import '../domain/ocr_models.dart';

final class OcrTile {
  const OcrTile(this.left, this.top, this.width, this.height);
  final int left, top, width, height;
  OcrBox get box => OcrBox(
    left.toDouble(),
    top.toDouble(),
    (left + width).toDouble(),
    (top + height).toDouble(),
  );
}

final class OcrTileTokens {
  const OcrTileTokens(this.tile, this.tokens);
  final OcrTile tile;
  final List<OcrToken> tokens;
}

/// Bounded overlapping tiles; never downsample a long page to one tiny frame.
abstract final class AdaptiveTiling {
  static List<OcrTile> plan(
    int width,
    int height, {
    int edge = 2048,
    int overlap = 192,
    int maxTiles = 64,
  }) {
    if (width < 1 ||
        height < 1 ||
        edge < 32 ||
        overlap < 0 ||
        overlap >= edge ||
        maxTiles < 1) {
      throw ArgumentError('Invalid tiling dimensions');
    }
    List<int> starts(int length) {
      final result = <int>[0];
      while (result.last + edge < length) {
        final next = math.min(result.last + edge - overlap, length - edge);
        if (next <= result.last) break;
        result.add(next);
        if (result.length > maxTiles) {
          throw StateError('Quá nhiều vùng ảnh; hãy chọn bảng nhỏ hơn.');
        }
      }
      return result;
    }

    final xs = starts(width), ys = starts(height);
    if (xs.length * ys.length > maxTiles) {
      throw StateError('Quá nhiều vùng ảnh; hãy chọn bảng nhỏ hơn.');
    }
    return [
      for (final y in ys)
        for (final x in xs)
          OcrTile(x, y, math.min(edge, width - x), math.min(edge, height - y)),
    ];
  }

  /// Rebase every polygon to the processed frame. Duplicate overlap readings
  /// prefer the tile with more context around the token, not its OCR score.
  /// Conflicting readings are retained as alternatives for mandatory review.
  static List<OcrToken> combine(List<OcrTileTokens> results) {
    final candidates = <({OcrToken token, double margin, int tile})>[];
    var nextLine = 0, tileIndex = 0;
    for (final result in results) {
      final tileId = tileIndex++;
      final lines = <int, int>{};
      for (final token in result.tokens) {
        final b = token.box;
        if (token.polygon.isEmpty ||
            ![b.left, b.top, b.right, b.bottom].every((n) => n.isFinite) ||
            b.width <= 0 ||
            b.height <= 0 ||
            b.right < 0 ||
            b.bottom < 0 ||
            b.left > result.tile.width ||
            b.top > result.tile.height) {
          throw const FormatException('OCR trả tọa độ nằm ngoài vùng ảnh.');
        }
        final margin = [
          b.left,
          b.top,
          result.tile.width - b.right,
          result.tile.height - b.bottom,
        ].reduce(math.min);
        candidates.add((
          token: OcrToken(
            text: token.text,
            polygon: [
              for (final p in token.polygon)
                OcrPoint(p.x + result.tile.left, p.y + result.tile.top),
            ],
            confidence: token.confidence,
            lineIndex: token.lineIndex == null
                ? null
                : lines.putIfAbsent(token.lineIndex!, () => nextLine++),
            languages: token.languages,
            alternatives: token.alternatives,
          ),
          margin: margin,
          tile: tileId,
        ));
      }
    }
    candidates.sort((a, b) => b.margin.compareTo(a.margin));
    final accepted = <OcrToken>[];
    final origins = <int>[];
    final buckets = <int, Set<int>>{};
    for (final candidate in candidates) {
      final token = candidate.token, b = candidate.token.box;
      final matches = <int>{};
      for (var y = b.top ~/ 64; y <= b.bottom ~/ 64; y++) {
        matches.addAll(buckets[y] ?? const <int>{});
      }
      int? duplicate;
      for (final i in matches) {
        if (origins[i] == candidate.tile) continue;
        final a = accepted[i].box;
        final intersection =
            math.max(
              0.0,
              math.min(a.right, b.right) - math.max(a.left, b.left),
            ) *
            math.max(
              0.0,
              math.min(a.bottom, b.bottom) - math.max(a.top, b.top),
            );
        final areaA = a.width * a.height, areaB = b.width * b.height;
        if (intersection / math.min(areaA, areaB) >= 0.8 &&
            math.min(areaA, areaB) / math.max(areaA, areaB) >= 0.65) {
          duplicate = i;
          break;
        }
      }
      if (duplicate != null) {
        final original = accepted[duplicate];
        final alternatives = {
          ...original.alternatives,
          ...token.alternatives,
          if (original.text != token.text) token.text,
        }..remove(original.text);
        accepted[duplicate] = OcrToken(
          text: original.text,
          polygon: original.polygon,
          confidence: original.confidence,
          lineIndex: original.lineIndex,
          languages: original.languages,
          alternatives: List.unmodifiable(alternatives),
        );
      } else {
        final index = accepted.length;
        accepted.add(token);
        origins.add(candidate.tile);
        for (var y = b.top ~/ 64; y <= b.bottom ~/ 64; y++) {
          buckets.putIfAbsent(y, () => {}).add(index);
        }
      }
    }
    accepted.sort(
      (a, b) => a.box.top != b.box.top
          ? a.box.top.compareTo(b.box.top)
          : a.box.left.compareTo(b.box.left),
    );
    return List.unmodifiable(accepted);
  }
}
