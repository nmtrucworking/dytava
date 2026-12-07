import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'ocr_models.dart';

/// Executable binding checks before data receives `ocrReviewed: true`.
abstract final class OcrReviewValidator {
  static void validate(
    OcrReviewedTable table, {
    required String expectedArtifactSha256,
  }) {
    void reject(String reason) =>
        throw StateError('OCR_REVIEW_BINDING_INVALID: $reason');
    if (table.artifactSha256 != expectedArtifactSha256 ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(table.artifactSha256) ||
        table.extractionRevision < 1 ||
        table.gridRevision < 1 ||
        table.orientedWidth < 1 ||
        table.orientedHeight < 1) {
      reject('source or revision');
    }
    if (table.headers.isEmpty ||
        table.headers.toSet().length != table.headers.length ||
        table.headers.any((h) => h.trim().isEmpty) ||
        table.rows.isEmpty) {
      reject('table shape');
    }
    final matrix = [...table.headerRows, ...table.rows];
    final covered = <OcrCellRef>{};
    for (var r = 0; r < matrix.length; r++) {
      if (matrix[r].length != table.headers.length) reject('ragged row');
      for (var c = 0; c < matrix[r].length; c++) {
        final value = matrix[r][c], p = value.provenance;
        if (value.gridRow != r || value.gridColumn != c || p == null) {
          reject('cell provenance');
        }
        final proof = p!;
        final receipt = proof.receipt;
        if (proof.artifactSha256 != table.artifactSha256 ||
            proof.engine != table.engine ||
            proof.extractionRevision != table.extractionRevision ||
            proof.gridRevision != table.gridRevision ||
            receipt.artifactSha256 != table.artifactSha256 ||
            receipt.extractionRevision != table.extractionRevision ||
            receipt.gridRevision != table.gridRevision ||
            receipt.cell != OcrCellRef(r, c) ||
            receipt.reviewedTextDigest !=
                sha256.convert(utf8.encode(value.reviewedText)).toString()) {
          reject('receipt');
        }
        if (proof.geometry.orientedWidth != table.orientedWidth ||
            proof.geometry.orientedHeight != table.orientedHeight ||
            value.polygon.length != proof.sourcePolygon.length) {
          reject('geometry');
        }
        for (var i = 0; i < value.polygon.length; i++) {
          final point = value.polygon[i];
          if (point != proof.sourcePolygon[i] ||
              !point.x.isFinite ||
              !point.y.isFinite ||
              point.x < 0 ||
              point.y < 0 ||
              point.x >= table.orientedWidth ||
              point.y >= table.orientedHeight) {
            reject('source polygon');
          }
        }
        if (value.state == OcrCellState.mergedCovered) {
          if (!covered.contains(OcrCellRef(r, c)) ||
              value.reviewedText.isNotEmpty) {
            reject('covered slot');
          }
        } else {
          if (covered.contains(OcrCellRef(r, c)) ||
              value.rowSpan < 1 ||
              value.columnSpan < 1) {
            reject('overlapping spans');
          }
          if (value.rowSpan > 1 || value.columnSpan > 1) {
            if (r + value.rowSpan > table.headerRows.length ||
                c + value.columnSpan > table.headers.length) {
              reject('data span');
            }
            for (var dr = 0; dr < value.rowSpan; dr++) {
              for (var dc = 0; dc < value.columnSpan; dc++) {
                if (dr != 0 || dc != 0) {
                  if (!covered.add(OcrCellRef(r + dr, c + dc))) {
                    reject('overlapping covered slot');
                  }
                }
              }
            }
          }
        }
      }
    }
    final digest = sha256
        .convert(
          utf8.encode(
            jsonEncode([
              for (final row in matrix)
                [for (final value in row) value.reviewedText],
            ]),
          ),
        )
        .toString();
    if (digest != table.reviewedContentDigest) {
      reject('reviewed content digest');
    }
  }
}
