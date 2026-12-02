import 'dart:async';

import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../l10n/app_localizations.dart';
import '../../results/presentation/result_diff_helpers.dart';
import '../widgets/mobile_aligned_grid.dart';
import '../widgets/workflow_common_widgets.dart';

export '../../export/presentation/export_screen_view.dart';
export '../../results/presentation/difference_detail_view.dart';
export '../../results/presentation/result_diff_helpers.dart';

enum _ChangeFilter {
  all,
  modified,
  added,
  removed,
  unresolved,
  equivalent,
  same,
}

enum DiffCategory { modified, added, removed, unresolved, equivalent, same }

sealed class DifferenceDisplayItem {}

class CellDifferenceItem extends DifferenceDisplayItem {
  final CellDifference cell;
  final DiffCategory category;
  CellDifferenceItem(this.cell, this.category);
}

class StructuralDifferenceItem extends DifferenceDisplayItem {
  final StructuralChange change;
  final DiffCategory category;
  StructuralDifferenceItem(this.change, this.category);
}

class UnresolvedRecordItem extends DifferenceDisplayItem {
  final RecordUnresolved record;
  UnresolvedRecordItem(this.record);
}

class ResultsScreenView extends StatefulWidget {
  final WorkflowController flow;
  final int resultViewTab;
  final ValueChanged<int> onResultViewTabChanged;
  final void Function(String cellId) onOpenDetail;
  final VoidCallback onOpenExport;
  final Future<void> Function({String? sheetA, String? sheetB})?
  onSwitchSheetsAndCompare;

  const ResultsScreenView({
    super.key,
    required this.flow,
    required this.resultViewTab,
    required this.onResultViewTabChanged,
    required this.onOpenDetail,
    required this.onOpenExport,
    this.onSwitchSheetsAndCompare,
  });
  @override
  State<ResultsScreenView> createState() => _ResultsScreenViewState();
}

class _ResultsScreenViewState extends State<ResultsScreenView> {
  _ChangeFilter _filter = _ChangeFilter.all;
  int _currentPage = 1;
  bool? _noticesExpandedOverride;
  static const int _pageSize = 5;
  final GlobalKey _cardsSectionKey = GlobalKey();

  List<CellDifference> _diskBackedCellsWindow = const [];
  int _diskBackedWindowOffset = 0;

  WorkflowController get flow => widget.flow;

  @override
  void initState() {
    super.initState();
    _filter = switch (flow.resultFilter) {
      DecisionStatus.different => _ChangeFilter.modified,
      DecisionStatus.unresolved => _ChangeFilter.unresolved,
      DecisionStatus.equivalent => _ChangeFilter.equivalent,
      DecisionStatus.exact => _ChangeFilter.same,
      null => _ChangeFilter.all,
    };
  }

  Future<void> _fetchDiskBackedPageIfNeeded(int page, int inMemoryCount) async {
    final sessionId = flow.activeDiskBackedSessionId;
    if (sessionId == null) return;
    final startIdx = (page - 1) * _pageSize;
    if (startIdx < inMemoryCount) {
      if (_diskBackedCellsWindow.isNotEmpty && mounted) {
        setState(() {
          _diskBackedCellsWindow = const [];
          _diskBackedWindowOffset = 0;
        });
      }
      return;
    }
    final statusFilter = switch (_filter) {
      _ChangeFilter.modified ||
      _ChangeFilter.added ||
      _ChangeFilter.removed => DecisionStatus.different,
      _ChangeFilter.unresolved => DecisionStatus.unresolved,
      _ChangeFilter.equivalent => DecisionStatus.equivalent,
      _ChangeFilter.same => DecisionStatus.exact,
      _ChangeFilter.all => null,
    };
    final cells = await flow.queryDiskBackedCellsPage(
      sessionId: sessionId,
      sheetPairId: flow.selectedSheetPairId,
      statusFilter: statusFilter,
      pageIndex: page - 1,
      limit: _pageSize,
    );
    if (!mounted) return;
    setState(() {
      _diskBackedWindowOffset = startIdx;
      _diskBackedCellsWindow = cells;
    });
  }

  bool _autoFocusingScroll = false;

  void _scrollToCards() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _cardsSectionKey.currentContext;
      if (ctx != null) {
        _autoFocusingScroll = true;
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: 0.0,
        ).whenComplete(() {
          _autoFocusingScroll = false;
        });
      }
    });
  }

  bool _onScrollEnd(ScrollEndNotification notification) {
    if (_autoFocusingScroll || widget.resultViewTab == 1) return false;
    if (MediaQuery.maybeOf(context)?.disableAnimations == true) return false;
    final metrics = notification.metrics;
    if (metrics.axis != Axis.vertical) return false;
    if (metrics.pixels >= 48 && metrics.pixels <= 190 && metrics.maxScrollExtent > 190) {
      _scrollToCards();
    }
    return false;
  }

  void _goToPage(int page, {int inMemoryCount = 0}) {
    setState(() {
      _currentPage = page;
    });
    unawaited(_fetchDiskBackedPageIfNeeded(page, inMemoryCount));
    _scrollToCards();
  }

  void _select(_ChangeFilter value) {
    setState(() {
      _filter = value;
      _currentPage = 1;
      _diskBackedCellsWindow = const [];
      _diskBackedWindowOffset = 0;
    });
    flow.filterResults(switch (value) {
      _ChangeFilter.modified => DecisionStatus.different,
      _ChangeFilter.unresolved => DecisionStatus.unresolved,
      _ChangeFilter.equivalent => DecisionStatus.equivalent,
      _ChangeFilter.same => DecisionStatus.exact,
      _ => null,
    });
    _scrollToCards();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final result = flow.displayedResult!;

    final allCellItems = <CellDifferenceItem>[];
    final modifiedCells = <CellDifference>[];
    final addedCells = <CellDifference>[];
    final removedCells = <CellDifference>[];
    final unresolvedCells = <CellDifference>[];
    final equivalentCells = <CellDifference>[];
    final exactCells = <CellDifference>[];

    for (final cell in result.cells) {
      if (cell.decision.status == DecisionStatus.unresolved) {
        unresolvedCells.add(cell);
      } else if (cell.decision.status == DecisionStatus.equivalent) {
        equivalentCells.add(cell);
      } else if (cell.decision.status == DecisionStatus.exact) {
        exactCells.add(cell);
      } else {
        final aEmpty = isSourceCellEmpty(cell.a);
        final bEmpty = isSourceCellEmpty(cell.b);
        if (aEmpty && !bEmpty) {
          addedCells.add(cell);
          allCellItems.add(CellDifferenceItem(cell, DiffCategory.added));
        } else if (!aEmpty && bEmpty) {
          removedCells.add(cell);
          allCellItems.add(CellDifferenceItem(cell, DiffCategory.removed));
        } else {
          modifiedCells.add(cell);
          allCellItems.add(CellDifferenceItem(cell, DiffCategory.modified));
        }
      }
    }

    final addedStructural = result.structural
        .where((s) => s.kind.contains('ADDED'))
        .toList();
    final removedStructural = result.structural
        .where((s) => s.kind.contains('REMOVED'))
        .toList();

    final modifiedCount = modifiedCells.length;
    final addedCount = addedCells.length + addedStructural.length;
    final removedCount = removedCells.length + removedStructural.length;
    final unresolvedCellCount = unresolvedCells.length;
    final unresolvedRecordGroupCount = result.unresolvedRecords.length;
    final unresolvedCount = unresolvedCellCount + unresolvedRecordGroupCount;
    final total = modifiedCount + addedCount + removedCount;

    final List<DifferenceDisplayItem> items = switch (_filter) {
      _ChangeFilter.all => [
        ...allCellItems,
        for (final s in addedStructural) StructuralDifferenceItem(s, DiffCategory.added),
        for (final s in removedStructural) StructuralDifferenceItem(s, DiffCategory.removed),
        for (final c in unresolvedCells) CellDifferenceItem(c, DiffCategory.unresolved),
        for (final r in result.unresolvedRecords) UnresolvedRecordItem(r),
      ],
      _ChangeFilter.modified => [
        for (final c in modifiedCells) CellDifferenceItem(c, DiffCategory.modified),
      ],
      _ChangeFilter.added => [
        for (final c in addedCells) CellDifferenceItem(c, DiffCategory.added),
        for (final s in addedStructural) StructuralDifferenceItem(s, DiffCategory.added),
      ],
      _ChangeFilter.removed => [
        for (final c in removedCells) CellDifferenceItem(c, DiffCategory.removed),
        for (final s in removedStructural) StructuralDifferenceItem(s, DiffCategory.removed),
      ],
      _ChangeFilter.unresolved => [
        for (final c in unresolvedCells) CellDifferenceItem(c, DiffCategory.unresolved),
        for (final r in result.unresolvedRecords) UnresolvedRecordItem(r),
      ],
      _ChangeFilter.equivalent => [
        for (final c in equivalentCells) CellDifferenceItem(c, DiffCategory.equivalent),
      ],
      _ChangeFilter.same => [
        for (final c in exactCells) CellDifferenceItem(c, DiffCategory.same),
      ],
    };

    final totalItems = items.length;
    final totalPages = (totalItems / _pageSize).ceil().clamp(1, 999999);
    final safePage = _currentPage.clamp(1, totalPages);
    final pagedItems = (_diskBackedCellsWindow.isNotEmpty &&
            (safePage - 1) * _pageSize == _diskBackedWindowOffset)
        ? [
            for (final c in _diskBackedCellsWindow)
              CellDifferenceItem(
                c,
                switch (c.decision.status) {
                  DecisionStatus.unresolved => DiffCategory.unresolved,
                  DecisionStatus.equivalent => DiffCategory.equivalent,
                  DecisionStatus.exact => DiffCategory.same,
                  DecisionStatus.different => isSourceCellEmpty(c.a)
                      ? DiffCategory.added
                      : (isSourceCellEmpty(c.b)
                            ? DiffCategory.removed
                            : DiffCategory.modified),
                },
              ),
          ]
        : items.skip((safePage - 1) * _pageSize).take(_pageSize).toList();

    final sheets = flow.result!.sheetResults;
    final displayedWarnings = flow.selectedSheetPairId == null
        ? flow.result!.warnings
        : flow.result!.warnings.where((w) {
            final colon = w.indexOf(':');
            if (colon == -1) return true;
            final name = w.substring(0, colon).trim();
            final selectedPair = sheets
                .where((s) => s.sheetPair?.id == flow.selectedSheetPairId)
                .firstOrNull
                ?.sheetPair;
            if (selectedPair == null) return true;
            return name == selectedPair.nameA || name == selectedPair.nameB;
          }).toList();
    final isTableView = widget.resultViewTab == 1;
    final activeTableSheet = sheets.isEmpty
        ? result
        : (flow.selectedSheetPairId != null
              ? sheets.firstWhere(
                  (s) => s.sheetPair?.id == flow.selectedSheetPairId,
                  orElse: () => sheets.first,
                )
              : sheets.first);

    return NotificationListener<ScrollEndNotification>(
      onNotification: _onScrollEnd,
      child: WorkflowScreenLayout(
        content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (flow.duplicateSourceFiles)
            Container(
              key: const ValueKey('results-duplicate-file-banner'),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFED7AA)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.copy_all_rounded,
                    color: Color(0xFFD97706),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.identicalFilesTitle,
                      style: const TextStyle(
                        fontFamily: DytavaTypography.primaryFont,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF9A3412),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (!isTableView) ...[
            DytavaFadeSlide.staggered(
              index: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0E5332), Color(0xFF1A6E45)],
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F5B38).withValues(alpha: 0.20),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF14633C),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              l10n.resultsReadyUpper,
                              style: const TextStyle(
                                fontFamily: DytavaTypography.primaryFont,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              l10n.totalDifferencesCount(total),
                              style: const TextStyle(
                                fontFamily: DytavaTypography.primaryFont,
                                fontSize: 22,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          if (unresolvedCount > 0) ...[
                            const SizedBox(height: 5),
                            InkWell(
                              onTap: () => _select(_ChangeFilter.unresolved),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  unresolvedCellCount > 0 &&
                                          unresolvedRecordGroupCount > 0
                                      ? '${l10n.reviewUnresolvedCount(unresolvedCount)} (${l10n.isVietnamese ? "$unresolvedCellCount ô · $unresolvedRecordGroupCount nhóm bản ghi" : "$unresolvedCellCount cells · $unresolvedRecordGroupCount record groups"})'
                                      : l10n.reviewUnresolvedCount(unresolvedCount),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: DytavaTypography.primaryFont,
                                    fontSize: 10.5,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                const Icon(
                                  Icons.description_outlined,
                                  size: 13,
                                  color: Colors.white70,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  l10n.isVietnamese
                                      ? '${sheets.isEmpty ? 1 : sheets.length} sheet đã so sánh'
                                      : '${sheets.isEmpty ? 1 : sheets.length} sheets compared',
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontFamily: DytavaTypography.primaryFont,
                                    fontSize: 11.5,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.isVietnamese
                                  ? '${result.cells.length} ô'
                                  : '${result.cells.length} cells',
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: DytavaTypography.primaryFont,
                                fontSize: 11.5,
                                color: Colors.white.withValues(alpha: 0.88),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            DytavaFadeSlide.staggered(
              index: 1,
              child: DytavaResponsiveGroup(
                breakpoint: 360,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in [
                    (
                      modifiedCount,
                      l10n.modifiedFilter,
                      const Color(0xFF92400E),
                      _ChangeFilter.modified,
                    ),
                    (
                      addedCount,
                      l10n.addedFilter,
                      const Color(0xFF0E7A3E),
                      _ChangeFilter.added,
                    ),
                    (
                      removedCount,
                      l10n.deletedFilter,
                      const Color(0xFFB93829),
                      _ChangeFilter.removed,
                    ),
                  ])
                    Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFFFFF), Color(0xFFF7FBF8)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2EAE4)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x04000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _select(item.$4),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: DytavaCountUpText(
                                      value: item.$1,
                                      style: TextStyle(
                                        fontFamily: DytavaTypography.primaryFont,
                                        color: item.$3,
                                        fontSize: 20,
                                        height: 1.05,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      item.$2,
                                      style: const TextStyle(
                                        fontFamily: DytavaTypography.primaryFont,
                                        fontSize: 11,
                                        color: Color(0xFF64748B),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Container(
            key: _cardsSectionKey,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: sheets.isEmpty
                      ? Text(
                          l10n.allSheetsCount(1),
                          style: DytavaTypography.titleMedium,
                        )
                      : ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 195),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              isDense: true,
                              value: isTableView
                                  ? (activeTableSheet.sheetPair?.id ?? 'ALL')
                                  : (flow.selectedSheetPairId ?? 'ALL'),
                              style: DytavaTypography.titleMedium,
                              icon: const Icon(
                                Icons.arrow_drop_down_rounded,
                                color: Color(0xFF1E293B),
                                size: 22,
                              ),
                              items: [
                                if (!isTableView)
                                  DropdownMenuItem(
                                    value: 'ALL',
                                    child: Text(
                                      l10n.allSheetsCount(sheets.length),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                for (final sheet in sheets)
                                  DropdownMenuItem(
                                    value: sheet.sheetPair!.id,
                                    child: Text(
                                      sheet.sheetPair!.label,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (value) {
                                setState(() => _currentPage = 1);
                                flow.selectResultSheet(
                                  value == 'ALL' ? null : value,
                                );
                                _scrollToCards();
                              },
                            ),
                          ),
                        ),
                ),
                Flexible(
                  child: TextButton(
                    onPressed: () {
                      final nextTab = widget.resultViewTab == 1 ? 0 : 1;
                      if (nextTab == 1 &&
                          sheets.isNotEmpty &&
                          flow.selectedSheetPairId == null) {
                        flow.selectResultSheet(sheets.first.sheetPair!.id);
                      }
                      widget.onResultViewTabChanged(nextTab);
                      unawaited(
                        SystemChrome.setPreferredOrientations(
                          nextTab == 1
                              ? const [
                                  DeviceOrientation.landscapeLeft,
                                  DeviceOrientation.landscapeRight,
                                  DeviceOrientation.portraitUp,
                                ]
                              : const [
                                  DeviceOrientation.portraitUp,
                                  DeviceOrientation.portraitDown,
                                  DeviceOrientation.landscapeLeft,
                                  DeviceOrientation.landscapeRight,
                                ],
                        ),
                      );
                    },
                    child: Text(
                      isTableView ? l10n.listViewToggle : l10n.tableViewToggle,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: DytavaColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!isTableView) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final item in [
                    (_ChangeFilter.all, '${l10n.all} $total'),
                    (_ChangeFilter.modified, '${l10n.modifiedFilter} $modifiedCount'),
                    (_ChangeFilter.added, '${l10n.addedFilter} $addedCount'),
                    (_ChangeFilter.removed, '${l10n.deletedFilter} $removedCount'),
                    (_ChangeFilter.unresolved, '${l10n.needsReviewVerdict} $unresolvedCount'),
                    (
                      _ChangeFilter.equivalent,
                      '${l10n.isVietnamese ? "Tương đương" : "Equivalent"} ${equivalentCells.length}',
                    ),
                    (
                      _ChangeFilter.same,
                      '${l10n.matchingVerdict} ${exactCells.length}',
                    ),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        showCheckmark: false,
                        selected: _filter == item.$1,
                        label: Text(item.$2),
                        onSelected: (_) => _select(item.$1),
                        selectedColor: DytavaColors.primary,
                        backgroundColor: const Color(0xFFE6F0EA),
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        labelStyle: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _filter == item.$1
                              ? Colors.white
                              : const Color(0xFF334155),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (isTableView)
            MobileAlignedGrid(
              key: ValueKey(activeTableSheet.id),
              result: activeTableSheet,
              onOpenCell: widget.onOpenDetail,
            )
          else ...[
            for (final item in pagedItems)
              switch (item) {
                CellDifferenceItem(:final cell, :final category) =>
                  _cellCard(cell, category),
                StructuralDifferenceItem(:final change, :final category) =>
                  _structuralCard(change, category),
                UnresolvedRecordItem(:final record) =>
                  WorkflowSectionCard(
                    color: DytavaColors.modifiedBg,
                    children: [
                      Text(
                        l10n.noReliableMatch,
                        style: DytavaTypography.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(record.reason, style: DytavaTypography.bodySmall),
                      Text(
                        'A: ${record.recordsA.join(', ')}\nB: ${record.recordsB.join(', ')}',
                        style: DytavaTypography.bodySmall,
                      ),
                      Text(
                        l10n.keptUnresolvedNotice,
                        style: DytavaTypography.bodySmall,
                      ),
                    ],
                  ),
              },
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Column(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: DytavaColors.primary,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _filter == _ChangeFilter.all
                          ? l10n.noDifferencesFound
                          : l10n.noChangesInFilter,
                      style: DytavaTypography.titleMedium,
                    ),
                    if (unresolvedCount > 0)
                      TextButton(
                        onPressed: () => _select(_ChangeFilter.unresolved),
                        child: Text(l10n.reviewUnresolvedCount(unresolvedCount)),
                      ),
                  ],
                ),
              ),
            _buildPaginationBar(totalItems, totalPages),
            if (displayedWarnings.isNotEmpty)
              _buildWorkbookNoticesSection(
                displayedWarnings,
                autoExpand: displayedWarnings.length <= 1 || items.isEmpty,
              ),
          ],
          if (isTableView && displayedWarnings.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildWorkbookNoticesSection(
              displayedWarnings,
              autoExpand: displayedWarnings.length <= 1,
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
      bottomBar: StickyBottomBar(
        child: WorkflowPrimaryButton(
          label: l10n.exportReport,
          iconAsset: DytavaIcons.export,
          onPressed: widget.onOpenExport,
        ),
      ),
    ),
    );
  }

  List<Uint8List> _findImagesForSheet(String sheetName) {
    final images = <Uint8List>[];
    final seen = <String>{};

    void scanSnapshot(InputSnapshot? snap, {required bool drawingOnly}) {
      if (snap == null) return;
      final sheets =
          snap.workbookSheets.isEmpty ? [snap] : snap.workbookSheets;
      for (final s in sheets) {
        if (s.sheetName == sheetName) {
          for (final r in s.records) {
            for (final c in r.cells.values) {
              if (c.kind == CellKind.image &&
                  (!drawingOnly || c.imagePlacement == 'drawingAnchor') &&
                  c.imageBytes != null &&
                  c.imageBytes!.isNotEmpty) {
                final key = c.imageDigest ?? c.rawLexeme ?? '';
                if (seen.add(key)) {
                  images.add(Uint8List.fromList(c.imageBytes!));
                }
              }
            }
          }
        }
      }
    }

    scanSnapshot(flow.slot(SourceSide.a).snapshot, drawingOnly: true);
    scanSnapshot(flow.slot(SourceSide.b).snapshot, drawingOnly: true);

    if (images.isEmpty && flow.result != null) {
      for (final diff in flow.result!.cells) {
        for (final sideCell in [diff.a, diff.b]) {
          if (sideCell.imagePlacement == 'drawingAnchor' &&
              sideCell.imageBytes != null &&
              sideCell.imageBytes!.isNotEmpty) {
            final locA = diff.locationA ?? '';
            final locB = diff.locationB ?? '';
            if (locA.startsWith('$sheetName!') ||
                locB.startsWith('$sheetName!')) {
              final key = sideCell.imageDigest ?? sideCell.rawLexeme ?? '';
              if (seen.add(key)) {
                images.add(Uint8List.fromList(sideCell.imageBytes!));
              }
            }
          }
        }
      }
    }
    return images;
  }

  void _openImagePreviewDialog(String sheetTitle, Uint8List bytes) {
    final isVi = context.l10n.isVietnamese;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isVi ? 'Ảnh nổi · $sheetTitle' : 'Floating image · $sheetTitle',
                      style: const TextStyle(
                        fontFamily: DytavaTypography.primaryFont,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E293B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: InteractiveViewer(
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorkbookNoticesSection(
    List<String> warnings, {
    required bool autoExpand,
  }) {
    final l10n = context.l10n;
    final isVi = l10n.isVietnamese;
    final expanded = _noticesExpandedOverride ?? autoExpand;

    final sheetNames = <String>{};
    for (final w in warnings) {
      final idx = w.indexOf(':');
      if (idx > 0) {
        sheetNames.add(w.substring(0, idx).trim());
      }
    }
    final summarySubtitle = sheetNames.isNotEmpty
        ? '${sheetNames.join(", ")} · ${isVi ? "chạm để ${expanded ? "thu gọn" : "xem chi tiết"}" : "tap to ${expanded ? "collapse" : "view details"}"}'
        : (isVi
            ? 'Đối tượng nằm ngoài lưới ô dữ liệu (ảnh nổi, biểu đồ, ô gộp...)'
            : 'Objects outside cell grid (floating images, charts, merged cells...)');

    return Container(
      key: const ValueKey('workbook-notices-section'),
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const ValueKey('workbook-notices-toggle'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _noticesExpandedOverride = !expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: Color(0xFFB45309),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isVi
                                ? 'Lưu ý ngoài lưới ô (${warnings.length})'
                                : 'Outside-grid notices (${warnings.length})',
                            style: const TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            summarySubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 11.5,
                              color: Color(0xFF78350F),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: const Color(0xFFB45309),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(height: 10, color: Color(0xFFFDE68A)),
                  for (final warning in warnings) _warningCard(warning),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _warningCard(String warning) {
    final l10n = context.l10n;
    final lower = warning.toLowerCase();
    final isChartNotice = lower.contains('biểu đồ') || lower.contains('chart');
    final isShapeNotice =
        lower.contains('hình vẽ') || lower.contains('hộp văn bản');
    final isMergedNotice = lower.contains('ô gộp') || lower.contains('merge');
    final isImageNotice = !isChartNotice &&
        !isShapeNotice &&
        (lower.contains('ảnh') ||
            lower.contains('đối tượng nổi') ||
            warning.contains('Place over Cells'));

    final colonIndex = warning.indexOf(':');
    final String title;
    final String description;
    if (colonIndex != -1) {
      title = warning.substring(0, colonIndex).trim();
      description = warning.substring(colonIndex + 1).trim();
    } else {
      title = isChartNotice
          ? l10n.chartFloatingBadge
          : isShapeNotice
              ? l10n.shapeFloatingBadge
              : isImageNotice
                  ? l10n.placeOverCellsBadge
                  : (l10n.isVietnamese ? 'Lưu ý' : 'Notice');
      description = warning;
    }

    final (IconData icon, String badgeLabel, Color badgeFg, Color badgeBg) =
        isChartNotice
            ? (
                Icons.bar_chart_rounded,
                l10n.chartFloatingBadge,
                const Color(0xFF0369A1),
                const Color(0xFFE0F2FE),
              )
            : isShapeNotice
                ? (
                    Icons.category_outlined,
                    l10n.shapeFloatingBadge,
                    const Color(0xFF6D28D9),
                    const Color(0xFFEDE9FE),
                  )
                : isMergedNotice
                    ? (
                        Icons.call_merge_rounded,
                        l10n.mergedCellsBadge,
                        const Color(0xFF475569),
                        const Color(0xFFF1F5F9),
                      )
                    : isImageNotice
                        ? (
                            Icons.image_outlined,
                            l10n.placeOverCellsBadge,
                            const Color(0xFFB45309),
                            const Color(0xFFFEF3C7),
                          )
                        : (
                            Icons.info_outline,
                            l10n.isVietnamese ? 'Lưu ý' : 'Notice',
                            DytavaColors.primaryDark,
                            DytavaColors.primaryLight,
                          );

    final images =
        isImageNotice ? _findImagesForSheet(title) : const <Uint8List>[];

    return Padding(
      key: ValueKey('warning-${warning.hashCode}'),
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: badgeFg),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                buildResultBadge(badgeLabel, badgeFg, badgeBg),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              description,
              style: const TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 12,
                height: 1.4,
                color: Color(0xFF475569),
              ),
            ),
            if (images.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 54,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: images.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) => InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _openImagePreviewDialog(title, images[idx]),
                    child: Container(
                      width: 92,
                      height: 54,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Image.memory(
                        images[idx],
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.none,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPaginationBar(int totalItems, int totalPages) {
    if (totalItems <= _pageSize) return const SizedBox.shrink();
    final l10n = context.l10n;
    final safePage = _currentPage.clamp(1, totalPages);

    const maxButtons = 5;
    int startPage = (safePage - 2).clamp(1, totalPages);
    int endPage = (startPage + maxButtons - 1).clamp(1, totalPages);
    if (endPage - startPage + 1 < maxButtons) {
      startPage = (endPage - maxButtons + 1).clamp(1, totalPages);
    }

    final startItem = (safePage - 1) * _pageSize + 1;
    final endItem = (safePage * _pageSize).clamp(1, totalItems);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  key: const ValueKey('results-prev-page'),
                  icon: const Icon(Icons.chevron_left_rounded, size: 22),
                  onPressed: safePage > 1
                      ? () => _goToPage(safePage - 1, inMemoryCount: totalItems)
                      : null,
                  tooltip: l10n.previousPage,
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 2),
                for (int p = startPage; p <= endPage; p++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: InkWell(
                      key: ValueKey('results-page-$p'),
                      borderRadius: BorderRadius.circular(10),
                      onTap: p == safePage
                          ? null
                          : () => _goToPage(p, inMemoryCount: totalItems),
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p == safePage
                              ? DytavaColors.primary
                              : const Color(0xFFE8F2EC),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$p',
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p == safePage
                                ? Colors.white
                                : const Color(0xFF334155),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 2),
                IconButton(
                  key: const ValueKey('results-next-page'),
                  icon: const Icon(Icons.chevron_right_rounded, size: 22),
                  onPressed: safePage < totalPages
                      ? () => _goToPage(safePage + 1, inMemoryCount: totalItems)
                      : null,
                  tooltip: l10n.nextPage,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.isVietnamese
                ? 'Hiển thị $startItem–$endItem / $totalItems thay đổi · Trang $safePage/$totalPages'
                : 'Showing $startItem–$endItem of $totalItems · Page $safePage of $totalPages',
            style: const TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cellCard(CellDifference cell, DiffCategory category) {
    final l10n = context.l10n;
    final (label, color, bg) = switch (category) {
      DiffCategory.added => (
        l10n.isVietnamese ? 'Thêm mới' : 'Added',
        const Color(0xFF15803D),
        const Color(0xFFE6F2EA),
      ),
      DiffCategory.removed => (
        l10n.isVietnamese ? 'Đã xóa' : 'Removed',
        const Color(0xFFB93829),
        const Color(0xFFFBE9E7),
      ),
      DiffCategory.modified => (
        l10n.isVietnamese ? 'Đã sửa' : 'Modified',
        const Color(0xFF8D5411),
        const Color(0xFFFBF0D9),
      ),
      DiffCategory.unresolved => (
        l10n.isVietnamese ? 'Cần xem xét' : 'Unresolved',
        const Color(0xFF8D5411),
        const Color(0xFFFBF0D9),
      ),
      DiffCategory.equivalent => (
        l10n.isVietnamese ? 'Tương đương' : 'Equivalent',
        DytavaColors.primary,
        const Color(0xFFE8F5E9),
      ),
      DiffCategory.same => (
        l10n.isVietnamese ? 'Trùng khớp' : 'Same',
        const Color(0xFF64748B),
        const Color(0xFFF1F5F2),
      ),
    };

    return Padding(
      key: ValueKey('change-${cell.id}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE2EAE4)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x05000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => widget.onOpenDetail(cell.id),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          formatCellLocation(flow, cell, SourceSide.a),
                          style: const TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      buildResultBadge(label, color, bg),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildCellCardBody(cell, category),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCellCardBody(CellDifference cell, DiffCategory category) {
    final l10n = context.l10n;
    final isAImage = cell.a.kind == CellKind.image &&
        cell.a.imageBytes != null &&
        cell.a.imageBytes!.isNotEmpty;
    final isBImage = cell.b.kind == CellKind.image &&
        cell.b.imageBytes != null &&
        cell.b.imageBytes!.isNotEmpty;

    if (category == DiffCategory.added) {
      return buildSingleResultValueBox(
        label: l10n.isVietnamese ? 'Cập nhật' : 'Updated',
        labelColor: const Color(0xFF5B7065),
        bg: const Color(0xFFE8F2EC),
        child: isBImage
            ? buildRenderedCellImage(cell.b, height: 68)
            : Text(
                cell.b.rawLexeme ?? '',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: Color(0xFF15803D),
                ),
              ),
      );
    }

    if (category == DiffCategory.removed) {
      return Row(
        children: [
          Expanded(
            child: buildResultValueBox(
              l10n.isVietnamese ? 'Gốc' : 'Original',
              cell.a.rawLexeme ?? '—',
              const Color(0xFFF3F5F4),
              const Color(0xFF1E293B),
              sourceCell: cell.a,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: buildSingleResultValueBox(
              label: l10n.isVietnamese ? 'Cập nhật' : 'Updated',
              labelColor: const Color(0xFF64748B),
              bg: const Color(0xFFFCECEB),
              child: const Text(
                '—',
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: Color(0xFFB93829),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (isAImage || isBImage) {
      return Row(
        children: [
          Expanded(
            child: buildResultValueBox(
              l10n.isVietnamese ? 'Gốc' : 'Original',
              cell.a.rawLexeme ?? '—',
              const Color(0xFFF3F5F4),
              const Color(0xFF1E293B),
              sourceCell: cell.a,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: buildResultValueBox(
              l10n.isVietnamese ? 'Cập nhật' : 'Updated',
              cell.b.rawLexeme ?? '—',
              const Color(0xFFFDF3DC),
              const Color(0xFF8D5411),
              sourceCell: cell.b,
            ),
          ),
        ],
      );
    }

    final rawA = cell.a.rawLexeme ?? '';
    final rawB = cell.b.rawLexeme ?? '';

    if (rawA.isEmpty && rawB.isEmpty) {
      return buildSingleResultValueBox(
        label: l10n.isVietnamese ? 'Chi tiết' : 'Details',
        labelColor: const Color(0xFF64748B),
        bg: const Color(0xFFFDF3DC),
        child: Text(
          cell.decision.explanation?.isNotEmpty == true
              ? cell.decision.explanation!
              : (l10n.isVietnamese
                    ? 'Giá trị đã thay đổi (chế độ chỉ lưu thống kê)'
                    : 'Value changed (summary-only privacy mode)'),
          style: const TextStyle(
            fontFamily: DytavaTypography.primaryFont,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF8D5411),
          ),
        ),
      );
    }

    if (isNumericOrAtomicValue(rawA, rawB)) {
      return Row(
        children: [
          Expanded(
            child: buildResultValueBox(
              l10n.isVietnamese ? 'Gốc' : 'Original',
              rawA.isEmpty ? '—' : rawA,
              const Color(0xFFF3F5F4),
              const Color(0xFF1E293B),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: buildResultValueBox(
              l10n.isVietnamese ? 'Cập nhật' : 'Updated',
              rawB.isEmpty ? '—' : rawB,
              const Color(0xFFFDF3DC),
              const Color(0xFF8D5411),
            ),
          ),
        ],
      );
    }

    return buildSingleResultValueBox(
      label: l10n.isVietnamese ? 'Cập nhật' : 'Updated',
      labelColor: const Color(0xFF64748B),
      bg: const Color(0xFFFDF3DC),
      child: buildInlineTextDiff(rawA, rawB),
    );
  }

  String _structuralLabel(StructuralChange change) {
    final l10n = context.l10n;
    if (!change.kind.startsWith('ROW_')) return change.recordId;
    final info =
        flow.displayedResult?.recordInfo(change.side, change.recordId) ??
        flow.result?.recordInfo(change.side, change.recordId);
    if (info != null) {
      return '${info.$1 ?? l10n.sheet} · ${l10n.isVietnamese ? "Hàng" : "Row"} ${info.$2 + 2}';
    }
    return l10n.unpairedRow;
  }

  Widget _structuralCard(StructuralChange change, DiffCategory category) {
    final l10n = context.l10n;
    final isAdded = category == DiffCategory.added;
    final (label, color, bg) = isAdded
        ? (
            l10n.isVietnamese ? 'Thêm mới' : 'Added',
            const Color(0xFF15803D),
            const Color(0xFFE6F2EA),
          )
        : (
            l10n.isVietnamese ? 'Đã xóa' : 'Removed',
            const Color(0xFFB93829),
            const Color(0xFFFBE9E7),
          );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE2EAE4)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x05000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _structuralLabel(change),
                      style: const TextStyle(
                        fontFamily: DytavaTypography.primaryFont,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E293B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  buildResultBadge(label, color, bg),
                ],
              ),
              const SizedBox(height: 12),
              if (isAdded)
                buildSingleResultValueBox(
                  label: l10n.isVietnamese ? 'Cập nhật' : 'Updated',
                  labelColor: const Color(0xFF5B7065),
                  bg: const Color(0xFFE8F2EC),
                  child: Text(
                    '${change.kind.replaceAll('_', ' ').toLowerCase()} · File ${change.side.name.toUpperCase()}',
                    style: const TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Color(0xFF15803D),
                    ),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: buildResultValueBox(
                        l10n.isVietnamese ? 'Gốc' : 'Original',
                        '${change.kind.replaceAll('_', ' ').toLowerCase()} · File ${change.side.name.toUpperCase()}',
                        const Color(0xFFF3F5F4),
                        const Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: buildSingleResultValueBox(
                        label: l10n.isVietnamese ? 'Cập nhật' : 'Updated',
                        labelColor: const Color(0xFF64748B),
                        bg: const Color(0xFFFCECEB),
                        child: const Text(
                          '—',
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: Color(0xFFB93829),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
