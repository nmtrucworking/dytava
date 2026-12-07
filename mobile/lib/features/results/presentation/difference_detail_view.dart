import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/text_difference_evidence.dart';
import '../../workflow/widgets/workflow_common_widgets.dart';
import 'result_diff_helpers.dart';

class DifferenceDetailScreenView extends StatelessWidget {
  final WorkflowController flow;
  final ValueChanged<String> onSelectCellId;
  final VoidCallback onBackToResults;
  const DifferenceDetailScreenView({
    super.key,
    required this.flow,
    required this.onSelectCellId,
    required this.onBackToResults,
  });

  String _pad2(int n) => n < 10 ? '0$n' : '$n';

  ({String label, bool isNegative})? _calculateNumericDelta(
    String? a,
    String? b,
  ) {
    if (a == null || b == null) return null;
    final numA = num.tryParse(a.replaceAll(',', '').trim());
    final numB = num.tryParse(b.replaceAll(',', '').trim());
    if (numA == null || numB == null) return null;
    final delta = numB - numA;
    final isNeg = delta < 0;
    final deltaStr = delta == 0
        ? '0'
        : (isNeg ? '−' : '+') +
            (delta.abs() % 1 == 0
                ? delta.abs().toInt().toString()
                : delta.abs().toStringAsFixed(2));

    if (numA != 0) {
      final pct = ((delta / numA.abs()) * 100);
      final pctVal = pct.abs() % 1 == 0
          ? pct.abs().toInt().toString()
          : pct.abs().toStringAsFixed(1);
      final pctStr = '${pct >= 0 ? '+' : '−'}$pctVal%';
      return (label: '$deltaStr ($pctStr)', isNegative: isNeg);
    }
    return (label: deltaStr, isNegative: isNeg);
  }

  void _openQuickNav(
    BuildContext context,
    List<CellDifference> list,
    int currentIndex,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.dytavaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _QuickNavBottomSheet(
        list: list,
        currentIndex: currentIndex,
        flow: flow,
        onSelectCellId: (id) {
          Navigator.pop(ctx);
          onSelectCellId(id);
        },
      ),
    );
  }

  void _openComparisonDetailsSheet(BuildContext context, CellDifference cell) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.dytavaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.58,
        minChildSize: 0.35,
        maxChildSize: 0.88,
        expand: false,
        builder: (ctx, scrollController) {
          final palette = ctx.dytavaColors;
          return SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      color: palette.primaryAccent,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.l10n.comparisonDetails,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _techRow(
                  context.l10n.ruleReference,
                  cell.decision.ruleId,
                  palette,
                ),
                _techRow(
                  context.l10n.comparisonType,
                  formatRuleTypeLabel(
                    cell,
                    isVietnamese: context.l10n.isVietnamese,
                  ),
                  palette,
                ),
                _techRow(
                  context.l10n.matchingMode,
                  switch (flow.config.mode) {
                    MatchingMode.positional => context.l10n.byPosition,
                    MatchingMode.key => context.l10n.byKeyColumn,
                    MatchingMode.orderedSequence =>
                      context.l10n.sequenceAlignment,
                  },
                  palette,
                ),
                if (cell.a.kind == CellKind.image)
                  _techRow(
                    context.l10n.originalImagePlacement,
                    cell.a.imagePlacement == 'drawingAnchor'
                        ? context.l10n.placeOverCellsBadge
                        : context.l10n.placeInCellBadge,
                    palette,
                  ),
                if (cell.b.kind == CellKind.image)
                  _techRow(
                    context.l10n.updatedImagePlacement,
                    cell.b.imagePlacement == 'drawingAnchor'
                        ? context.l10n.placeOverCellsBadge
                        : context.l10n.placeInCellBadge,
                    palette,
                  ),
                _techRow(
                  context.l10n.originalSource,
                  '${flow.slot(SourceSide.a).artifact?.label ?? (context.l10n.isVietnamese ? "Tệp A" : "File A")} · ${formatCellLocation(flow, cell, SourceSide.a)}',
                  palette,
                ),
                _techRow(
                  context.l10n.updatedSource,
                  '${flow.slot(SourceSide.b).artifact?.label ?? (context.l10n.isVietnamese ? "Tệp B" : "File B")} · ${formatCellLocation(flow, cell, SourceSide.b)}',
                  palette,
                ),
                if (cell.a.kind != CellKind.image &&
                    cell.b.kind != CellKind.image) ...[
                  _techRow(
                    context.l10n.originalNormalized,
                    cell.decision.left?.label ?? '—',
                    palette,
                  ),
                  _techRow(
                    context.l10n.updatedNormalized,
                    cell.decision.right?.label ?? '—',
                    palette,
                  ),
                ],
                if (cell.a.rawLexeme != null &&
                    cell.b.rawLexeme != null &&
                    cell.a.rawLexeme != cell.b.rawLexeme &&
                    cell.a.kind != CellKind.image &&
                    cell.b.kind != CellKind.image)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.characterDifference,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextDifferenceEvidence(
                          a: cell.a.rawLexeme!,
                          b: cell.b.rawLexeme!,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sideValueBox({
    required AppLocalizations l10n,
    required DytavaPalette palette,
    required String label,
    required SourceCell cell,
    required CanonicalValue? canonical,
    required Color accentColor,
    required Color bgColor,
    required Color borderColor,
  }) {
    final norm = formatNormalizedLabel(canonical, cell.rawLexeme);
    final showNorm =
        norm != '—' && norm.trim() != (cell.rawLexeme ?? '').trim();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 8),
          if (cell.kind == CellKind.image &&
              cell.imageBytes != null &&
              cell.imageBytes!.isNotEmpty) ...[
            buildRenderedCellImage(
              cell,
              height: 110,
              showTechnicalDigest: false,
            ),
            const SizedBox(height: 6),
          ],
          SelectableText(
            cell.kind == CellKind.image
                ? (cell.imagePlacement == 'drawingAnchor'
                      ? l10n.placeOverCellsBadge
                      : l10n.placeInCellBadge)
                : (cell.rawLexeme ?? '—'),
            style: TextStyle(
              fontSize: cell.kind == CellKind.image ? 13 : 24,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
              height: 1.15,
            ),
          ),
          if (showNorm && cell.kind != CellKind.image) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: borderColor),
              ),
              child: Text(
                '${l10n.isVietnamese ? "Chuẩn hóa" : "Compared"}: $norm',
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: 'IBM Plex Mono',
                  fontWeight: FontWeight.w500,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final cell = flow.findCellById(flow.detailId)!;
    final list = flow.selectedCells;
    final index = list.indexWhere((c) => c.id == cell.id);
    final reviewedPercent = list.isEmpty
        ? 100
        : (((index < 0 ? 0 : index + 1) / list.length) * 100).round();

    final fileA = flow.slot(SourceSide.a).artifact?.label ?? 'File A';
    final fileB = flow.slot(SourceSide.b).artifact?.label ?? 'File B';
    final locA = formatCellLocation(flow, cell, SourceSide.a);
    final locB = formatCellLocation(flow, cell, SourceSide.b);
    final numDelta = _calculateNumericDelta(
      cell.a.rawLexeme,
      cell.b.rawLexeme,
    );

    return WorkflowScreenLayout(
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      content: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity == null) return;
          if (details.primaryVelocity! < -200) {
            if (index >= 0 && index < list.length - 1) {
              HapticFeedback.lightImpact();
              onSelectCellId(list[index + 1].id);
            }
          } else if (details.primaryVelocity! > 200) {
            if (index > 0) {
              HapticFeedback.lightImpact();
              onSelectCellId(list[index - 1].id);
            }
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _openQuickNav(context, list, index),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 2,
                        horizontal: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'DIFFERENCE ${_pad2(index < 0 ? 1 : index + 1)} / ${_pad2(list.isEmpty ? 1 : list.length)}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: palette.textSecondary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.unfold_more_rounded,
                            size: 14,
                            color: palette.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 0,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$reviewedPercent% reviewed',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.primaryAccent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              formatDifferenceChangeTitle(
                cell,
                isVietnamese: context.l10n.isVietnamese,
              ),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.description_outlined,
                        size: 13,
                        color: palette.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          fileA == fileB ? fileA : '$fileA  ↔  $fileB',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.pin_drop_outlined,
                        size: 13,
                        color: palette.primaryAccent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          locA == locB ? locA : '$locA  →  $locB',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontFamily: 'IBM Plex Mono',
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: child,
              ),
              child: LayoutBuilder(
                key: ValueKey('cell-diff-${cell.id}'),
                builder: (context, constraints) {
                  final stackVertically =
                      constraints.maxWidth < 300 ||
                      MediaQuery.textScalerOf(context).scale(1.0) > 1.35;
                  final boxA = _sideValueBox(
                    l10n: context.l10n,
                    palette: palette,
                    label: '${context.l10n.isVietnamese ? "GỐC" : "ORIGINAL"} · A',
                    cell: cell.a,
                    canonical: cell.decision.left,
                    accentColor: palette.textSecondary,
                    bgColor: palette.surfaceMuted,
                    borderColor: palette.border,
                  );
                  final boxB = _sideValueBox(
                    l10n: context.l10n,
                    palette: palette,
                    label: '${context.l10n.isVietnamese ? "CẬP NHẬT" : "UPDATED"} · B',
                    cell: cell.b,
                    canonical: cell.decision.right,
                    accentColor: palette.primaryAccent,
                    bgColor: palette.isDark
                        ? palette.addedBg
                        : const Color(0xFFF0FDF4),
                    borderColor: palette.addedBorder,
                  );
                  if (stackVertically) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        boxA,
                        const SizedBox(height: 10),
                        boxB,
                      ],
                    );
                  }
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: boxA),
                        const SizedBox(width: 12),
                        Expanded(child: boxB),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (numDelta != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: numDelta.isNegative
                      ? (palette.isDark
                            ? palette.removedBg
                            : const Color(0xFFFEF2F2))
                      : (palette.isDark
                            ? palette.addedBg
                            : const Color(0xFFF0FDF4)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: numDelta.isNegative
                        ? palette.removedBorder
                        : palette.addedBorder,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      numDelta.isNegative
                          ? Icons.trending_down_rounded
                          : Icons.trending_up_rounded,
                      size: 16,
                      color: numDelta.isNegative
                          ? (palette.isDark
                                ? palette.removed
                                : const Color(0xFFDC2626))
                          : (palette.isDark
                                ? palette.added
                                : const Color(0xFF16A34A)),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        context.l10n.numericDifference(numDelta.label),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: numDelta.isNegative
                              ? (palette.isDark
                                    ? palette.removed
                                    : const Color(0xFFDC2626))
                              : (palette.isDark
                                    ? palette.added
                                    : const Color(0xFF16A34A)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            Center(
              child: OutlinedButton.icon(
                onPressed: () => _openComparisonDetailsSheet(context, cell),
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: Text(context.l10n.comparisonDetails),
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.textPrimary,
                  side: BorderSide(color: palette.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  minimumSize: const Size(44, 44),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: TextButton.icon(
                onPressed: onBackToResults,
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                icon: Icon(
                  Icons.arrow_back_rounded,
                  size: 15,
                  color: palette.textSecondary,
                ),
                label: Text(
                  context.l10n.backToDifferences,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      bottomBar: StickyBottomBar(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              flex: 3,
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: index > 0
                      ? () => onSelectCellId(list[index - 1].id)
                      : null,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    foregroundColor: palette.primaryAccent,
                    disabledForegroundColor:
                        palette.textSecondary.withValues(alpha: 0.35),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.arrow_back_rounded, size: 16),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          context.l10n.previous,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Flexible(
              flex: 2,
              child: Center(
                child: InkWell(
                  onTap: () => _openQuickNav(context, list, index),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            '${index < 0 ? 1 : index + 1} / ${list.isEmpty ? 1 : list.length}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.unfold_more_rounded,
                          size: 14,
                          color: palette.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Flexible(
              flex: 3,
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: index >= 0 && index < list.length - 1
                      ? () => onSelectCellId(list[index + 1].id)
                      : null,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    foregroundColor: palette.primaryAccent,
                    disabledForegroundColor:
                        palette.textSecondary.withValues(alpha: 0.35),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          context.l10n.next,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_forward_rounded, size: 16),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickNavBottomSheet extends StatefulWidget {
  final List<CellDifference> list;
  final int currentIndex;
  final WorkflowController flow;
  final ValueChanged<String> onSelectCellId;

  const _QuickNavBottomSheet({
    required this.list,
    required this.currentIndex,
    required this.flow,
    required this.onSelectCellId,
  });

  @override
  State<_QuickNavBottomSheet> createState() => _QuickNavBottomSheetState();
}

class _QuickNavBottomSheetState extends State<_QuickNavBottomSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final filtered = _query.isEmpty
        ? widget.list
        : widget.list.where((c) {
            final q = _query.toLowerCase();
            final locA =
                formatCellLocation(widget.flow, c, SourceSide.a).toLowerCase();
            final locB =
                formatCellLocation(widget.flow, c, SourceSide.b).toLowerCase();
            final valA = (c.a.rawLexeme ?? '').toLowerCase();
            final valB = (c.b.rawLexeme ?? '').toLowerCase();
            final title = formatDifferenceChangeTitle(c).toLowerCase();
            return locA.contains(q) ||
                locB.contains(q) ||
                valA.contains(q) ||
                valB.contains(q) ||
                title.contains(q);
          }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (ctx, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.jumpToDifference,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  context.l10n.totalCount(widget.list.length),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: context.l10n.isVietnamese
                    ? 'Tìm ô, sheet, hoặc giá trị...'
                    : 'Search cell, sheet, or value...',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: palette.textMuted,
                ),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                filled: true,
                fillColor: palette.surfaceMuted,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.separated(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              itemCount: filtered.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: palette.subtleBorder),
              itemBuilder: (ctx, i) {
                final item = filtered[i];
                final originalIndex = widget.list.indexOf(item);
                final isSelected = originalIndex == widget.currentIndex;
                final locA = formatCellLocation(widget.flow, item, SourceSide.a);

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  selected: isSelected,
                  selectedTileColor: palette.primaryContainer,
                  leading: Text(
                    '#${originalIndex + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? palette.primaryAccent
                          : palette.textSecondary,
                    ),
                  ),
                  title: Text(
                    locA,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? palette.onPrimaryContainer
                          : palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    '${item.a.rawLexeme ?? "—"} → ${item.b.rawLexeme ?? "—"}',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: isSelected
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: palette.primaryAccent,
                          size: 18,
                        )
                      : Icon(
                          Icons.chevron_right_rounded,
                          color: palette.textMuted,
                          size: 18,
                        ),
                  onTap: () => widget.onSelectCellId(item.id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Widget _techRow(String label, String value, DytavaPalette palette) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 5),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 125,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: palette.textSecondary,
          ),
        ),
      ),
      Expanded(
        child: Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
          ),
        ),
      ),
    ],
  ),
);
