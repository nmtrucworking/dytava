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
      backgroundColor: Colors.white,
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.58,
        minChildSize: 0.35,
        maxChildSize: 0.88,
        expand: false,
        builder: (ctx, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.tune_rounded,
                    color: DytavaColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    context.l10n.comparisonDetails,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _techRow(context.l10n.ruleReference, cell.decision.ruleId),
              _techRow(context.l10n.comparisonType, formatRuleTypeLabel(cell)),
              _techRow(context.l10n.matchingMode, switch (flow.config.mode) {
                MatchingMode.positional => context.l10n.byPosition,
                MatchingMode.key => context.l10n.byKeyColumn,
                MatchingMode.orderedSequence => context.l10n.sequenceAlignment,
              }),
              if (cell.a.kind == CellKind.image)
                _techRow(
                  context.l10n.originalImagePlacement,
                  cell.a.imagePlacement == 'drawingAnchor'
                      ? context.l10n.placeOverCellsBadge
                      : context.l10n.placeInCellBadge,
                ),
              if (cell.b.kind == CellKind.image)
                _techRow(
                  context.l10n.updatedImagePlacement,
                  cell.b.imagePlacement == 'drawingAnchor'
                      ? context.l10n.placeOverCellsBadge
                      : context.l10n.placeInCellBadge,
                ),
              _techRow(
                context.l10n.originalSource,
                '${flow.slot(SourceSide.a).artifact?.label ?? (context.l10n.isVietnamese ? "Tệp A" : "File A")} · ${formatCellLocation(flow, cell, SourceSide.a)}',
              ),
              _techRow(
                context.l10n.updatedSource,
                '${flow.slot(SourceSide.b).artifact?.label ?? (context.l10n.isVietnamese ? "Tệp B" : "File B")} · ${formatCellLocation(flow, cell, SourceSide.b)}',
              ),
              _techRow(
                context.l10n.originalNormalized,
                cell.decision.left?.label ?? '—',
              ),
              _techRow(
                context.l10n.updatedNormalized,
                cell.decision.right?.label ?? '—',
              ),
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
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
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
        ),
      ),
    );
  }

  Widget _sideValueBox({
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
              showTechnicalDigest: true,
            ),
            const SizedBox(height: 6),
          ],
          SelectableText(
            cell.rawLexeme ?? '—',
            style: TextStyle(
              fontSize: cell.kind == CellKind.image ? 12 : 24,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF1E293B),
              height: 1.15,
            ),
          ),
          if (showNorm) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: borderColor),
              ),
              child: Text(
                'Norm: $norm',
                style: const TextStyle(
                  fontSize: 11,
                  fontFamily: 'IBM Plex Mono',
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF475569),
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
    final cell = flow.result!.cells.firstWhere((c) => c.id == flow.detailId);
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
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: Color(0xFF64748B),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.unfold_more_rounded,
                            size: 14,
                            color: Color(0xFF64748B),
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
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: DytavaColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              formatDifferenceChangeTitle(cell),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E293B),
                height: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        size: 13,
                        color: Color(0xFF64748B),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          fileA == fileB ? fileA : '$fileA  ↔  $fileB',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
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
                      const Icon(
                        Icons.pin_drop_outlined,
                        size: 13,
                        color: DytavaColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          locA == locB ? locA : '$locA  →  $locB',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontFamily: 'IBM Plex Mono',
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1E293B),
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
              child: IntrinsicHeight(
                key: ValueKey('cell-diff-${cell.id}'),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _sideValueBox(
                        label: '${context.l10n.isVietnamese ? "GỐC" : "ORIGINAL"} · A',
                        cell: cell.a,
                        canonical: cell.decision.left,
                        accentColor: const Color(0xFF64748B),
                        bgColor: const Color(0xFFF8FAFC),
                        borderColor: const Color(0xFFE2E8F0),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _sideValueBox(
                        label: '${context.l10n.isVietnamese ? "CẬP NHẬT" : "UPDATED"} · B',
                        cell: cell.b,
                        canonical: cell.decision.right,
                        accentColor: DytavaColors.primary,
                        bgColor: const Color(0xFFF0FDF4),
                        borderColor: const Color(0xFFBBF7D0),
                      ),
                    ),
                  ],
                ),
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
                      ? const Color(0xFFFEF2F2)
                      : const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: numDelta.isNegative
                        ? const Color(0xFFFECACA)
                        : const Color(0xFFBBF7D0),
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
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF16A34A),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        context.l10n.numericDifference(numDelta.label),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: numDelta.isNegative
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF16A34A),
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
                  foregroundColor: const Color(0xFF334155),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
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
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  size: 15,
                  color: DytavaColors.textSecondary,
                ),
                label: Text(
                  context.l10n.backToDifferences,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: DytavaColors.textSecondary,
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
                    foregroundColor: DytavaColors.primary,
                    disabledForegroundColor:
                        DytavaColors.textSecondary.withValues(alpha: 0.35),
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
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.unfold_more_rounded,
                          size: 14,
                          color: Color(0xFF64748B),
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
                    foregroundColor: DytavaColors.primary,
                    disabledForegroundColor:
                        DytavaColors.textSecondary.withValues(alpha: 0.35),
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
                Text(
                  context.l10n.jumpToDifference,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const Spacer(),
                Text(
                  context.l10n.totalCount(widget.list.length),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF64748B),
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
                hintStyle: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF94A3B8),
                ),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                filled: true,
                fillColor: const Color(0xFFF1F5F9),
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
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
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
                  selectedTileColor: DytavaColors.primaryLight,
                  leading: Text(
                    '#${originalIndex + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? DytavaColors.primary
                          : const Color(0xFF64748B),
                    ),
                  ),
                  title: Text(
                    locA,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? DytavaColors.primaryDark
                          : const Color(0xFF1E293B),
                    ),
                  ),
                  subtitle: Text(
                    '${item.a.rawLexeme ?? "—"} → ${item.b.rawLexeme ?? "—"}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: isSelected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: DytavaColors.primary,
                          size: 18,
                        )
                      : const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF94A3B8),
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

Widget _techRow(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 5),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 125,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFF64748B),
          ),
        ),
      ),
      Expanded(
        child: Text(
          value,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E293B),
          ),
        ),
      ),
    ],
  ),
);
