import 'ocr_models.dart';

/// Detects uncertainty without converting lexemes or consulting comparison data.
abstract final class SemanticRiskValidator {
  static final _date = RegExp(r'^(\d{1,2})[/.-](\d{1,2})[/.-](\d{2}|\d{4})$');
  static final _numeric = RegExp(
    r'^[+\-−]?[\d.,\s]+(?:[eE][+\-]?\d+)?\s*[%₫\$€£]?$',
  );
  static final _ambiguousNumber = RegExp(r'^[\dOolI.,+\-−\s%]+$');

  static Set<OcrRisk> inspect(String text) {
    final value = text.trim();
    if (value.isEmpty) return const {};
    final risks = <OcrRisk>{};
    final date = _date.firstMatch(value);
    if (date != null) {
      final a = int.parse(date[1]!);
      final b = int.parse(date[2]!);
      if (a >= 1 && a <= 12 && b >= 1 && b <= 12 && a != b) {
        risks.add(OcrRisk.ambiguousDate);
      }
    }
    if (_ambiguousNumber.hasMatch(value) &&
        RegExp(r'\d').hasMatch(value) &&
        RegExp(r'[OolI]').hasMatch(value)) {
      risks.add(OcrRisk.characterAmbiguity);
    }
    if (_numeric.hasMatch(value)) {
      if (value.startsWith('-') || value.startsWith('−')) {
        risks.add(OcrRisk.criticalNumeric);
      }
      if (RegExp(r'\d[.,]\d{3}$').hasMatch(value)) {
        risks.add(OcrRisk.numericFormat);
      }
      if (value.contains('%') || RegExp(r'[eE]').hasMatch(value)) {
        risks.add(OcrRisk.criticalNumeric);
      }
    }
    return risks;
  }

  static OcrGrid validate(OcrGrid grid) => grid.copyWith(
    cells: [
      for (final row in grid.cells)
        [
          for (final cell in row)
            cell.copyWith(
              risks: {...cell.risks, ...inspect(cell.recognizedText ?? '')},
            ),
        ],
    ],
  );
}
