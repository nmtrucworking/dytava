import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../../domain/text_difference.dart';
import '../../domain/word_difference.dart';
import '../../l10n/app_localizations.dart';

/// A lazy, small-text diagnostic aid; not the production streaming highlighter.
class TextDifferenceEvidence extends StatelessWidget {
  const TextDifferenceEvidence({super.key, required this.a, required this.b});
  final String a;
  final String b;
  static const maxCodeUnits = 8192;

  Widget _side(
    BuildContext context,
    TextDifference difference,
    String label,
    String part,
  ) {
    final palette = context.dytavaColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SelectableText.rich(
        TextSpan(
          style: DytavaTypography.dataMedium.copyWith(
            color: palette.textPrimary,
          ),
          children: [
            TextSpan(
              text: '$label: ${TextDifference.visibleText(difference.prefix)}',
            ),
            TextSpan(
              text:
                  '⟦${part.isEmpty ? '∅' : TextDifference.visibleText(part)}⟧',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                backgroundColor: palette.differentBg,
                color: palette.different,
              ),
            ),
            TextSpan(text: TextDifference.visibleText(difference.suffix)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    if (a.length > maxCodeUnits || b.length > maxCodeUnits) {
      return Text(context.l10n.textDiffExceedsLimit);
    }
    final words = WordDifference.between(a, b);
    final difference = TextDifference.between(a, b);
    if (difference == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (words.similarity != null)
          Text(context.l10n.similarityRatio(words.similarity.toString())),
        for (final side in [(words.a, 'A'), (words.b, 'B')])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: SelectableText.rich(
              TextSpan(
                style: DytavaTypography.dataMedium.copyWith(
                  color: palette.textPrimary,
                ),
                children: [
                  TextSpan(text: '${side.$2}: '),
                  for (final token in side.$1)
                    TextSpan(
                      text: token.text,
                      style: token.changed
                          ? TextStyle(
                              backgroundColor: palette.differentBg,
                              color: palette.different,
                              fontWeight: FontWeight.bold,
                            )
                          : null,
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          context.l10n.differenceInString,
          style: DytavaTypography.titleMedium,
        ),
        Text(difference.localizedDescription(context.l10n.isVietnamese)),
        Text(context.l10n.diffPositionNote),
        _side(context, difference, 'A', difference.partA),
        _side(context, difference, 'B', difference.partB),
        Text(context.l10n.diffLegend),
      ],
    );
  }
}
