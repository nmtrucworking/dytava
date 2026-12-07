import 'dart:async';
import 'dart:math' as math;

import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../infrastructure/database/result_query_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../results/presentation/result_diff_helpers.dart';
import '../widgets/mobile_aligned_grid.dart';
import '../widgets/workflow_common_widgets.dart';

export '../../export/presentation/export_screen_view.dart';
export '../../results/presentation/difference_detail_view.dart';
export '../../results/presentation/result_diff_helpers.dart';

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
  static const int _batchSize = ResultsViewSessionState.batchSize;
  static const int _pageSize = 25;
  static const double _maxListContentWidth = 720.0;

  bool? _noticesExpandedOverride;
  bool _showQuickScrollTop = false;
  late final TextEditingController _searchController;
  late final ScrollController _scrollController;

  List<CellDifference> _diskCells = const [];
  int _diskTotalCellCount = 0;
  bool _loadingDiskBatch = false;
  int _queryGeneration = 0;
  String? _lastSyncedResultId;
  String? _lastSyncedSheetPairId;

  WorkflowController get flow => widget.flow;
  ResultsViewSessionState get _viewState => flow.resultsViewState;
  ResultsChangeFilter get _filter => _viewState.filter;
  bool get _isDiskBacked => flow.activeDiskBackedSessionId != null;

  @override
  void initState() {
    super.initState();
    _viewState.ensureBoundToResult(
      flow.result?.id,
      seedFilter: flow.resultFilter,
    );
    _lastSyncedResultId = flow.result?.id;
    _lastSyncedSheetPairId = flow.selectedSheetPairId;
    _searchController = TextEditingController(text: _viewState.searchQuery);
    _scrollController = ScrollController(
      initialScrollOffset: _viewState.scrollOffset,
    );
    _scrollController.addListener(_onScroll);
    _hydrateOrFetchInitialDiskBatch();
  }

  @override
  void didUpdateWidget(covariant ResultsScreenView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncExternalResultOrSheetChanges();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _syncExternalResultOrSheetChanges() {
    final currentResultId = flow.result?.id;
    final currentSheetId = flow.selectedSheetPairId;
    if (currentResultId != _lastSyncedResultId) {
      _lastSyncedResultId = currentResultId;
      _lastSyncedSheetPairId = currentSheetId;
      _viewState.ensureBoundToResult(
        currentResultId,
        seedFilter: flow.resultFilter,
      );
      if (_searchController.text != _viewState.searchQuery) {
        _searchController.text = _viewState.searchQuery;
      }
      _hydrateOrFetchInitialDiskBatch();
    } else if (currentSheetId != _lastSyncedSheetPairId) {
      _lastSyncedSheetPairId = currentSheetId;
      _hydrateOrFetchInitialDiskBatch();
    }
  }

  void _hydrateOrFetchInitialDiskBatch() {
    if (!_isDiskBacked) return;
    final expectedSig = _viewState.signatureFor(
      sheetPairId: flow.selectedSheetPairId,
    );
    if (_viewState.cachedQuerySignature == expectedSig &&
        _viewState.cachedDiskTotalCount != null) {
      _diskCells = List<CellDifference>.of(_viewState.cachedDiskCells);
      _diskTotalCellCount = _viewState.cachedDiskTotalCount!;
      _loadingDiskBatch = false;
      return;
    }
    unawaited(_reloadDiskBatches());
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    _viewState.scrollOffset = position.pixels;
    final shouldShowQuickTop = position.pixels > 220;
    if (shouldShowQuickTop != _showQuickScrollTop && mounted) {
      setState(() {
        _showQuickScrollTop = shouldShowQuickTop;
      });
    }
  }

  Future<void> _goToPage(int page, int totalPages) async {
    final int target = page.clamp(0, math.max(0, totalPages - 1)).toInt();
    final int neededEnd = (target + 1) * _pageSize;
    if (_isDiskBacked &&
        _filter.diskCellCategory != null &&
        neededEnd > _diskCells.length &&
        _diskCells.length < _diskTotalCellCount) {
      await _ensureDiskCellsUpTo(neededEnd);
    }
    if (!mounted) return;
    setState(() {
      _viewState.currentPage = target;
      _viewState.scrollOffset = 0.0;
      _showQuickScrollTop = false;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  Future<void> _ensureDiskCellsUpTo(int targetCount) async {
    final sessionId = flow.activeDiskBackedSessionId;
    final category = _filter.diskCellCategory;
    if (sessionId == null || category == null || _loadingDiskBatch) return;
    final cappedTarget = math.min(targetCount, _diskTotalCellCount);
    if (_diskCells.length >= cappedTarget) return;

    final gen = _queryGeneration;
    setState(() {
      _loadingDiskBatch = true;
    });

    final needed = math.max(_batchSize, cappedTarget - _diskCells.length);
    final nextBatch = await flow.queryDiskBackedCellsPage(
      sessionId: sessionId,
      sheetPairId: flow.selectedSheetPairId,
      categoryFilter: category,
      searchQuery: _viewState.searchQuery,
      offset: _diskCells.length,
      limit: needed,
    );

    if (!mounted || gen != _queryGeneration) return;
    final combined = <CellDifference>[..._diskCells, ...nextBatch];
    setState(() {
      _diskCells = combined;
      _loadingDiskBatch = false;
      _viewState.visibleBatchLimit = math.max(
        _batchSize,
        combined.length,
      );
      _viewState.cachedDiskCells = List<CellDifference>.unmodifiable(combined);
    });
  }

  Future<void> _reloadDiskBatches() async {
    final sessionId = flow.activeDiskBackedSessionId;
    if (sessionId == null) return;
    final category = _filter.diskCellCategory;
    final sig = _viewState.signatureFor(sheetPairId: flow.selectedSheetPairId);
    if (category == null) {
      setState(() {
        _diskCells = const [];
        _diskTotalCellCount = 0;
        _loadingDiskBatch = false;
        _viewState.cachedDiskCells = const [];
        _viewState.cachedDiskTotalCount = 0;
        _viewState.cachedQuerySignature = sig;
      });
      return;
    }

    final gen = ++_queryGeneration;
    setState(() {
      _loadingDiskBatch = true;
    });

    final sheetId = flow.selectedSheetPairId;
    final search = _viewState.searchQuery;
    final targetLimit = math.max(_batchSize, _viewState.visibleBatchLimit);

    final results = await Future.wait<Object>([
      flow.countDiskBackedCells(
        sessionId: sessionId,
        sheetPairId: sheetId,
        categoryFilter: category,
        searchQuery: search,
      ),
      flow.queryDiskBackedCellsPage(
        sessionId: sessionId,
        sheetPairId: sheetId,
        categoryFilter: category,
        searchQuery: search,
        offset: 0,
        limit: targetLimit,
      ),
    ]);
    final totalCount = results[0] as int;
    final batch = results[1] as List<CellDifference>;

    if (!mounted || gen != _queryGeneration) return;
    setState(() {
      _diskCells = batch;
      _diskTotalCellCount = totalCount;
      _loadingDiskBatch = false;
      _viewState.cachedDiskCells = List<CellDifference>.unmodifiable(batch);
      _viewState.cachedDiskTotalCount = totalCount;
      _viewState.cachedQuerySignature = sig;
    });
  }

  void _select(ResultsChangeFilter value) {
    if (_filter == value) return;
    setState(() {
      _viewState.filter = value;
      _viewState.visibleBatchLimit = _batchSize;
      _viewState.currentPage = 0;
      _viewState.scrollOffset = 0.0;
      _showQuickScrollTop = false;
    });
    flow.filterResults(switch (value) {
      ResultsChangeFilter.modified ||
      ResultsChangeFilter.added ||
      ResultsChangeFilter.removed => DecisionStatus.different,
      ResultsChangeFilter.unresolved => DecisionStatus.unresolved,
      ResultsChangeFilter.equivalent => DecisionStatus.equivalent,
      ResultsChangeFilter.same => DecisionStatus.exact,
      _ => null,
    });
    if (_isDiskBacked) {
      unawaited(_reloadDiskBatches());
    }
  }

  void _onSearchChanged(String raw) {
    setState(() {
      _viewState.searchQuery = raw;
      _viewState.visibleBatchLimit = _batchSize;
      _viewState.currentPage = 0;
      _viewState.scrollOffset = 0.0;
      _showQuickScrollTop = false;
    });
    if (_isDiskBacked) {
      unawaited(_reloadDiskBatches());
    }
  }

  void _clearSearch() {
    _searchController.clear();
    _onSearchChanged('');
  }

  void _handleOpenDetail(String cellId) {
    if (_scrollController.hasClients) {
      _viewState.scrollOffset = _scrollController.offset;
    }
    widget.onOpenDetail(cellId);
  }

  static DiffCategory _toDiffCategory(DiskCellCategoryFilter cat) =>
      switch (cat) {
        DiskCellCategoryFilter.added => DiffCategory.added,
        DiskCellCategoryFilter.removed => DiffCategory.removed,
        DiskCellCategoryFilter.unresolved => DiffCategory.unresolved,
        DiskCellCategoryFilter.equivalent => DiffCategory.equivalent,
        DiskCellCategoryFilter.same => DiffCategory.same,
        DiskCellCategoryFilter.modified ||
        DiskCellCategoryFilter.allDifferencesAndUnresolved ||
        DiskCellCategoryFilter.allCells => DiffCategory.modified,
      };

  static String _formatInteger(int value, {required bool isVietnamese}) {
    final sign = value < 0 ? '-' : '';
    final digits = value.abs().toString();
    if (digits.length <= 3) return '$sign$digits';
    final sep = isVietnamese ? '.' : ',';
    final buf = StringBuffer(sign);
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buf.write(sep);
      }
      buf.write(digits[i]);
    }
    return buf.toString();
  }

  static String _formatMatchRate(
    int matchedCells,
    int totalCells, {
    required bool isVietnamese,
  }) {
    if (totalCells <= 0) return '—';
    final pct = (matchedCells / totalCells) * 100.0;
    final formatted = pct.toStringAsFixed(2);
    return isVietnamese
        ? '${formatted.replaceAll('.', ',')}%'
        : '$formatted%';
  }

  bool _matchesCellSearchInMemory(
    CellDifference cell,
    DiskCellCategoryFilter category,
    List<String> tokens,
  ) {
    if (tokens.isEmpty) return true;
    final locA = formatCellLocation(flow, cell, SourceSide.a).toLowerCase();
    final locB = formatCellLocation(flow, cell, SourceSide.b).toLowerCase();
    final rawLocA = (cell.locationA ?? '').toLowerCase();
    final rawLocB = (cell.locationB ?? '').toLowerCase();
    final valA = (cell.a.rawLexeme ?? '').toLowerCase();
    final valB = (cell.b.rawLexeme ?? '').toLowerCase();
    final normA = (cell.decision.left?.label ?? '').toLowerCase();
    final normB = (cell.decision.right?.label ?? '').toLowerCase();
    final expl = (cell.decision.explanation ?? '').toLowerCase();
    final fieldA = cell.mapping.fieldA.toLowerCase();
    final fieldB = cell.mapping.fieldB.toLowerCase();
    final rowA = cell.rowA.toLowerCase();
    final rowB = cell.rowB.toLowerCase();
    final catKw = ResultQueryRepository.categoryKeywords(category);

    for (final token in tokens) {
      final matched =
          locA.contains(token) ||
          locB.contains(token) ||
          rawLocA.contains(token) ||
          rawLocB.contains(token) ||
          valA.contains(token) ||
          valB.contains(token) ||
          normA.contains(token) ||
          normB.contains(token) ||
          expl.contains(token) ||
          fieldA.contains(token) ||
          fieldB.contains(token) ||
          rowA.contains(token) ||
          rowB.contains(token) ||
          catKw.contains(token);
      if (!matched) return false;
    }
    return true;
  }

  bool _matchesStructuralSearch(
    StructuralChange change,
    DiffCategory category,
    List<String> tokens,
  ) {
    if (tokens.isEmpty) return true;
    final label = _structuralLabel(change).toLowerCase();
    final kind = change.kind.toLowerCase();
    final recId = change.recordId.toLowerCase();
    final kw = category == DiffCategory.added
        ? 'thêm mới dòng được thêm cột được thêm sheet được thêm added row added column added'
        : 'đã xóa dòng bị xóa cột bị xóa sheet bị xóa deleted removed row removed column removed';
    for (final token in tokens) {
      if (!label.contains(token) &&
          !kind.contains(token) &&
          !recId.contains(token) &&
          !kw.contains(token)) {
        return false;
      }
    }
    return true;
  }

  bool _matchesUnresolvedRecordSearch(
    RecordUnresolved record,
    List<String> tokens,
  ) {
    if (tokens.isEmpty) return true;
    final reason = record.reason.toLowerCase();
    final recsA = record.recordsA.join(' ').toLowerCase();
    final recsB = record.recordsB.join(' ').toLowerCase();
    const kw =
        'cần xem xét cần xác minh nhóm bản ghi chưa xác định chưa giải quyết unresolved needs review record groups';
    for (final token in tokens) {
      if (!reason.contains(token) &&
          !recsA.contains(token) &&
          !recsB.contains(token) &&
          !kw.contains(token)) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    _syncExternalResultOrSheetChanges();
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final result = flow.displayedResult!;
    final isVi = l10n.isVietnamese;

    final diskCounts = flow.diskCategoryCountsForSheet(
      flow.selectedSheetPairId,
    );

    final allDiffAndUnresCellItems = <CellDifferenceItem>[];
    final modifiedCells = <CellDifference>[];
    final addedCells = <CellDifference>[];
    final removedCells = <CellDifference>[];
    final unresolvedCells = <CellDifference>[];
    final equivalentCells = <CellDifference>[];
    final exactCells = <CellDifference>[];

    if (!_isDiskBacked || diskCounts == null) {
      for (final cell in result.cells) {
        final cat = ResultQueryRepository.classifyCell(cell);
        switch (cat) {
          case DiskCellCategoryFilter.unresolved:
            unresolvedCells.add(cell);
            allDiffAndUnresCellItems.add(
              CellDifferenceItem(cell, DiffCategory.unresolved),
            );
          case DiskCellCategoryFilter.equivalent:
            equivalentCells.add(cell);
          case DiskCellCategoryFilter.same:
            exactCells.add(cell);
          case DiskCellCategoryFilter.added:
            addedCells.add(cell);
            allDiffAndUnresCellItems.add(
              CellDifferenceItem(cell, DiffCategory.added),
            );
          case DiskCellCategoryFilter.removed:
            removedCells.add(cell);
            allDiffAndUnresCellItems.add(
              CellDifferenceItem(cell, DiffCategory.removed),
            );
          case DiskCellCategoryFilter.modified:
          case DiskCellCategoryFilter.allDifferencesAndUnresolved:
          case DiskCellCategoryFilter.allCells:
            modifiedCells.add(cell);
            allDiffAndUnresCellItems.add(
              CellDifferenceItem(cell, DiffCategory.modified),
            );
        }
      }
    }

    // Strictly unit-separated counts (UI-009):
    // 1. Cell units
    final comparedCellCount = diskCounts?.totalCells ?? result.cells.length;
    final exactCellCount = diskCounts?.exactCount ?? exactCells.length;
    final equivalentCellCount =
        diskCounts?.equivalentCount ?? equivalentCells.length;
    final modifiedCellCount = diskCounts?.modifiedCount ?? modifiedCells.length;
    final addedCellCount = diskCounts?.addedCellCount ?? addedCells.length;
    final removedCellCount =
        diskCounts?.removedCellCount ?? removedCells.length;
    final unresolvedCellCount =
        diskCounts?.unresolvedCellCount ?? unresolvedCells.length;
    final differentCellCount =
        modifiedCellCount + addedCellCount + removedCellCount;
    final matchedCellCount = exactCellCount + equivalentCellCount;

    // 2. Structural units (rows, columns, sheets kept distinct from cells)
    final addedStructural = result.structural
        .where((s) => s.kind.contains('ADDED'))
        .toList(growable: false);
    final removedStructural = result.structural
        .where((s) => s.kind.contains('REMOVED'))
        .toList(growable: false);
    final addedRowCount = result.structural
        .where((s) => s.kind == 'ROW_ADDED')
        .length;
    final removedRowCount = result.structural
        .where((s) => s.kind == 'ROW_REMOVED')
        .length;
    final addedColCount = result.structural
        .where((s) => s.kind == 'FIELD_ADDED')
        .length;
    final removedColCount = result.structural
        .where((s) => s.kind == 'FIELD_REMOVED')
        .length;
    final addedSheetCount = result.structural
        .where((s) => s.kind == 'SHEET_ADDED')
        .length;
    final removedSheetCount = result.structural
        .where((s) => s.kind == 'SHEET_REMOVED')
        .length;

    // 3. Verification units (record groups kept distinct from unresolved cells)
    final unresolvedRecordGroupCount = result.unresolvedRecords.length;

    final searchTokens = ResultQueryRepository.tokenizeSearchQuery(
      _viewState.searchQuery,
    );
    final hasActiveSearch = searchTokens.isNotEmpty;

    final filteredAddedStructural = [
      for (final s in addedStructural)
        if (_matchesStructuralSearch(s, DiffCategory.added, searchTokens))
          StructuralDifferenceItem(s, DiffCategory.added),
    ];
    final filteredRemovedStructural = [
      for (final s in removedStructural)
        if (_matchesStructuralSearch(s, DiffCategory.removed, searchTokens))
          StructuralDifferenceItem(s, DiffCategory.removed),
    ];
    final filteredUnresolvedRecords = [
      for (final r in result.unresolvedRecords)
        if (_matchesUnresolvedRecordSearch(r, searchTokens))
          UnresolvedRecordItem(r),
    ];

    late final List<DifferenceDisplayItem> visibleItems;
    late final int totalMatchingItems;

    if (_isDiskBacked && _filter.diskCellCategory != null) {
      final diskDisplayItems = [
        for (final c in _diskCells)
          CellDifferenceItem(
            c,
            _toDiffCategory(ResultQueryRepository.classifyCell(c)),
          ),
      ];
      final trailingNonCellItems = _filter == ResultsChangeFilter.all
          ? <DifferenceDisplayItem>[
              ...filteredAddedStructural,
              ...filteredRemovedStructural,
              ...filteredUnresolvedRecords,
            ]
          : const <DifferenceDisplayItem>[];
      final allLoadedDiskItems = <DifferenceDisplayItem>[
        ...diskDisplayItems,
        if (_diskCells.length >= _diskTotalCellCount) ...trailingNonCellItems,
      ];
      totalMatchingItems = _diskTotalCellCount + trailingNonCellItems.length;
      final totalPages = math.max(1, (totalMatchingItems / _pageSize).ceil());
      final safePage = _viewState.currentPage.clamp(0, totalPages - 1);
      final pageStart = safePage * _pageSize;
      final pageEnd = math.min(totalMatchingItems, pageStart + _pageSize);
      visibleItems = pageStart < allLoadedDiskItems.length
          ? allLoadedDiskItems.sublist(
              pageStart,
              math.min(pageEnd, allLoadedDiskItems.length),
            )
          : const <DifferenceDisplayItem>[];
    } else {
      final List<DifferenceDisplayItem> fullInMemoryList = switch (_filter) {
        ResultsChangeFilter.all => [
          for (final item in allDiffAndUnresCellItems)
            if (_matchesCellSearchInMemory(
              item.cell,
              ResultQueryRepository.classifyCell(item.cell),
              searchTokens,
            ))
              item,
          ...filteredAddedStructural,
          ...filteredRemovedStructural,
          ...filteredUnresolvedRecords,
        ],
        ResultsChangeFilter.modified => [
          for (final c in modifiedCells)
            if (_matchesCellSearchInMemory(
              c,
              DiskCellCategoryFilter.modified,
              searchTokens,
            ))
              CellDifferenceItem(c, DiffCategory.modified),
        ],
        ResultsChangeFilter.added => [
          for (final c in addedCells)
            if (_matchesCellSearchInMemory(
              c,
              DiskCellCategoryFilter.added,
              searchTokens,
            ))
              CellDifferenceItem(c, DiffCategory.added),
        ],
        ResultsChangeFilter.removed => [
          for (final c in removedCells)
            if (_matchesCellSearchInMemory(
              c,
              DiskCellCategoryFilter.removed,
              searchTokens,
            ))
              CellDifferenceItem(c, DiffCategory.removed),
        ],
        ResultsChangeFilter.rowsAdded => filteredAddedStructural,
        ResultsChangeFilter.rowsRemoved => filteredRemovedStructural,
        ResultsChangeFilter.unresolved => [
          for (final c in unresolvedCells)
            if (_matchesCellSearchInMemory(
              c,
              DiskCellCategoryFilter.unresolved,
              searchTokens,
            ))
              CellDifferenceItem(c, DiffCategory.unresolved),
        ],
        ResultsChangeFilter.unresolvedRecords => filteredUnresolvedRecords,
        ResultsChangeFilter.equivalent => [
          for (final c in equivalentCells)
            if (_matchesCellSearchInMemory(
              c,
              DiskCellCategoryFilter.equivalent,
              searchTokens,
            ))
              CellDifferenceItem(c, DiffCategory.equivalent),
        ],
        ResultsChangeFilter.same => [
          for (final c in exactCells)
            if (_matchesCellSearchInMemory(
              c,
              DiskCellCategoryFilter.same,
              searchTokens,
            ))
              CellDifferenceItem(c, DiffCategory.same),
        ],
      };

      totalMatchingItems = fullInMemoryList.length;
      final totalPages = math.max(1, (totalMatchingItems / _pageSize).ceil());
      final safePage = _viewState.currentPage.clamp(0, totalPages - 1);
      final pageStart = safePage * _pageSize;
      final pageEnd = math.min(totalMatchingItems, pageStart + _pageSize);
      visibleItems = totalMatchingItems == 0
          ? const <DifferenceDisplayItem>[]
          : fullInMemoryList.sublist(pageStart, pageEnd);
    }
    final totalPages = math.max(1, (totalMatchingItems / _pageSize).ceil());
    final currentPage = _viewState.currentPage.clamp(0, totalPages - 1);
    final pageStart = totalMatchingItems == 0 ? 0 : currentPage * _pageSize;
    final pageEnd = math.min(totalMatchingItems, pageStart + visibleItems.length);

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

    if (isTableView) {
      return WorkflowScreenLayout(
        maxContentWidth: DytavaResponsive.wideContentMaxWidth,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (flow.duplicateSourceFiles)
              _buildDuplicateFilesBanner(l10n, palette),
            _buildSheetAndViewToggleRow(
              l10n: l10n,
              palette: palette,
              sheets: sheets,
              isTableView: true,
              activeTableSheet: activeTableSheet,
            ),
            const SizedBox(height: 12),
            MobileAlignedGrid(
              key: ValueKey(activeTableSheet.id),
              result: activeTableSheet,
              onOpenCell: _handleOpenDetail,
            ),
            if (displayedWarnings.isNotEmpty) ...[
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
      );
    }

    final hasNonCellItemsInAll =
        addedStructural.isNotEmpty ||
        removedStructural.isNotEmpty ||
        unresolvedRecordGroupCount > 0;
    final allChipLabel = hasNonCellItemsInAll
        ? l10n.all
        : '${l10n.all} ${differentCellCount + unresolvedCellCount}';

    final filterChips = <(ResultsChangeFilter, String)>[
      (ResultsChangeFilter.all, allChipLabel),
      (ResultsChangeFilter.modified, '${l10n.modifiedFilter} $modifiedCellCount'),
      (ResultsChangeFilter.added, '${l10n.addedFilter} $addedCellCount'),
      (ResultsChangeFilter.removed, '${l10n.deletedFilter} $removedCellCount'),
      if (addedStructural.isNotEmpty)
        (
          ResultsChangeFilter.rowsAdded,
          '${l10n.rowsAddedChip} ${addedStructural.length}',
        ),
      if (removedStructural.isNotEmpty)
        (
          ResultsChangeFilter.rowsRemoved,
          '${l10n.rowsRemovedChip} ${removedStructural.length}',
        ),
      (
        ResultsChangeFilter.unresolved,
        '${l10n.needsReviewVerdict} $unresolvedCellCount',
      ),
      if (unresolvedRecordGroupCount > 0)
        (
          ResultsChangeFilter.unresolvedRecords,
          '${l10n.recordGroupsChip} $unresolvedRecordGroupCount',
        ),
      (
        ResultsChangeFilter.equivalent,
        '${isVi ? "Tương đương" : "Equivalent"} $equivalentCellCount',
      ),
      (
        ResultsChangeFilter.same,
        '${l10n.matchingVerdict} $exactCellCount',
      ),
    ];

    final hasPrivacyRedactedCells = visibleItems.any(
      (item) =>
          item is CellDifferenceItem &&
          (item.cell.a.contentIssue == 'PRIVACY_REDACTED' ||
              item.cell.b.contentIssue == 'PRIVACY_REDACTED'),
    );
    final headerWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (flow.duplicateSourceFiles)
          _buildDuplicateFilesBanner(l10n, palette),
        if (hasPrivacyRedactedCells)
          _buildPrivacyRedactedBanner(l10n, palette),
        _buildResultsOverview(
          l10n: l10n,
          palette: palette,
          sheetCount: sheets.isEmpty ? 1 : sheets.length,
          comparedCellCount: comparedCellCount,
          matchedCellCount: matchedCellCount,
          differentCellCount: differentCellCount,
          addedRowCount: addedRowCount,
          removedRowCount: removedRowCount,
          addedColCount: addedColCount,
          removedColCount: removedColCount,
          addedSheetCount: addedSheetCount,
          removedSheetCount: removedSheetCount,
          unresolvedRecordGroupCount: unresolvedRecordGroupCount,
          unresolvedCellCount: unresolvedCellCount,
        ),
        const SizedBox(height: 8),
        _buildSheetAndViewToggleRow(
          l10n: l10n,
          palette: palette,
          sheets: sheets,
          isTableView: false,
          activeTableSheet: activeTableSheet,
        ),
        if (hasActiveSearch) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: InputChip(
              avatar: Icon(
                Icons.search_rounded,
                size: 16,
                color: palette.primaryAccent,
              ),
              label: Text(
                '${isVi ? 'Tìm' : 'Search'}: "${_viewState.searchQuery.trim()}"',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              deleteIcon: Icon(
                Icons.close_rounded,
                key: const ValueKey('results-search-clear'),
                size: 16,
                color: palette.textSecondary,
              ),
              onPressed: () => _openSearchModal(l10n, palette),
              onDeleted: _clearSearch,
              backgroundColor: palette.surface,
              side: BorderSide(color: palette.subtleBorder),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final item in filterChips)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: ValueKey('results-filter-${item.$1.name}'),
                    visualDensity: VisualDensity.compact,
                    showCheckmark: false,
                    selected: _filter == item.$1,
                    label: Text(item.$2),
                    onSelected: (_) => _select(item.$1),
                    selectedColor: DytavaColors.primary,
                    backgroundColor: palette.isDark
                        ? palette.surfaceElevated
                        : const Color(0xFFE6F0EA),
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
                          : palette.textPrimary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );

    final footerWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_loadingDiskBatch && visibleItems.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ),
          )
        else if (visibleItems.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Column(
              children: [
                Icon(
                  hasActiveSearch
                      ? Icons.search_off_rounded
                      : Icons.check_circle_outline,
                  color: DytavaColors.primary,
                  size: 40,
                ),
                const SizedBox(height: 12),
                Text(
                  hasActiveSearch
                      ? l10n.noSearchResultsFound
                      : (_filter == ResultsChangeFilter.all
                            ? l10n.noDifferencesFound
                            : l10n.noChangesInFilter),
                  style: DytavaTypography.titleMedium,
                  textAlign: TextAlign.center,
                ),
                if (!hasActiveSearch &&
                    unresolvedCellCount > 0 &&
                    _filter != ResultsChangeFilter.unresolved)
                  TextButton(
                    onPressed: () => _select(ResultsChangeFilter.unresolved),
                    child: Text(
                      l10n.reviewUnresolvedCount(unresolvedCellCount),
                    ),
                  ),
              ],
            ),
          )
        else
          _buildPaginationFooter(
            l10n: l10n,
            palette: palette,
            currentPage: currentPage,
            totalPages: totalPages,
            pageStart: pageStart,
            pageEnd: pageEnd,
            totalCount: totalMatchingItems,
          ),
        if (displayedWarnings.isNotEmpty)
          _buildWorkbookNoticesSection(
            displayedWarnings,
            autoExpand: displayedWarnings.length <= 1 || visibleItems.isEmpty,
          ),
        const SizedBox(height: 12),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final hPad = DytavaResponsive.horizontalPadding(constraints.maxWidth);
        final extraSide = constraints.maxWidth.isFinite
            ? math.max(0.0, (constraints.maxWidth - _maxListContentWidth) / 2)
            : 0.0;
        final sidePad = math.max(hPad, extraSide);
        final slivers = <Widget>[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(sidePad, 8, sidePad, 0),
            sliver: SliverToBoxAdapter(child: headerWidget),
          ),
          if (visibleItems.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: sidePad),
              sliver: SliverList.builder(
                itemCount: visibleItems.length,
                itemBuilder: (context, index) =>
                    _buildDisplayItem(visibleItems[index], palette, l10n),
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(sidePad, 0, sidePad, 8),
            sliver: SliverToBoxAdapter(child: footerWidget),
          ),
        ];

        final bottomBar = StickyBottomBar(
          child: WorkflowPrimaryButton(
            label: l10n.exportReport,
            iconAsset: DytavaIcons.export,
            onPressed: widget.onOpenExport,
          ),
        );

        if (constraints.hasBoundedHeight) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    CustomScrollView(
                      key: const ValueKey('results-lazy-scroll-view'),
                      controller: _scrollController,
                      physics: const ClampingScrollPhysics(),
                      slivers: slivers,
                    ),
                    if (_showQuickScrollTop)
                      Positioned(
                        right: 16,
                        bottom: 14,
                        child: Material(
                          key: const ValueKey('results-quick-scroll-top'),
                          color: DytavaColors.primary,
                          elevation: 4,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => _scrollController.animateTo(
                              0,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                            ),
                            child: const SizedBox(
                              width: 42,
                              height: 42,
                              child: Icon(
                                Icons.arrow_upward_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              bottomBar,
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomScrollView(
              key: const ValueKey('results-lazy-scroll-view'),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              slivers: slivers,
            ),
            bottomBar,
          ],
        );
      },
    );
  }

  Widget _buildDisplayItem(
    DifferenceDisplayItem item,
    DytavaPalette palette,
    AppLocalizations l10n,
  ) {
    return switch (item) {
      CellDifferenceItem(:final cell, :final category) => _cellCard(
        cell,
        category,
      ),
      StructuralDifferenceItem(:final change, :final category) =>
        _structuralCard(change, category),
      UnresolvedRecordItem(:final record) => WorkflowSectionCard(
        color: palette.modifiedBg,
        children: [
          Text(l10n.noReliableMatch, style: DytavaTypography.titleSmall),
          const SizedBox(height: 8),
          Text(record.reason, style: DytavaTypography.bodySmallOf(context)),
          Text(
            'A: ${record.recordsA.join(', ')}\nB: ${record.recordsB.join(', ')}',
            style: DytavaTypography.bodySmallOf(context),
          ),
          Text(
            l10n.keptUnresolvedNotice,
            style: DytavaTypography.bodySmallOf(context),
          ),
        ],
      ),
    };
  }

  Widget _buildPrivacyRedactedBanner(
    AppLocalizations l10n,
    DytavaPalette palette,
  ) {
    final isVi = l10n.isVietnamese;
    return Container(
      key: const ValueKey('results-privacy-redacted-banner'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.infoBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.infoBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline_rounded, color: palette.info, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isVi
                  ? 'Phiên lịch sử này ẩn giá trị ô gốc theo mặc định bảo mật. Bật lưu dữ liệu ô trong Cài đặt nếu muốn xem lại.'
                  : 'This saved session hides raw cell values by default for privacy. Enable raw cell storage in Settings to keep them.',
              style: TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDuplicateFilesBanner(
    AppLocalizations l10n,
    DytavaPalette palette,
  ) {
    return Container(
      key: const ValueKey('results-duplicate-file-banner'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.isDark ? palette.modifiedBg : const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: palette.isDark
              ? palette.modifiedBorder
              : const Color(0xFFFED7AA),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.copy_all_rounded,
            color: palette.isDark ? palette.modified : const Color(0xFFD97706),
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.identicalFilesTitle,
              style: TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: palette.isDark
                    ? palette.modified
                    : const Color(0xFF9A3412),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsOverview({
    required AppLocalizations l10n,
    required DytavaPalette palette,
    required int sheetCount,
    required int comparedCellCount,
    required int matchedCellCount,
    required int differentCellCount,
    required int addedRowCount,
    required int removedRowCount,
    required int addedColCount,
    required int removedColCount,
    required int addedSheetCount,
    required int removedSheetCount,
    required int unresolvedRecordGroupCount,
    required int unresolvedCellCount,
  }) {
    final isVi = l10n.isVietnamese;
    final matchRateText = _formatMatchRate(
      matchedCellCount,
      comparedCellCount,
      isVietnamese: isVi,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final stackCompact = screenWidth < 360 || textScale > 1.35;

    Widget buildPairOrStack(Widget first, Widget second) {
      if (stackCompact) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 6), second],
        );
      }
      return Row(
        children: [
          Expanded(child: first),
          const SizedBox(width: 8),
          Expanded(child: second),
        ],
      );
    }

    return Column(
      key: const ValueKey('results-overview-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. ĐỐI CHIẾU GIÁ TRỊ Ô (Strictly Cell Units)
        DytavaFadeSlide.staggered(
          index: 0,
          child: Container(
            key: const ValueKey('overview-cell-comparison-card'),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0E5332), Color(0xFF1A6E45)],
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F5B38).withValues(alpha: 0.18),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (stackCompact) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF14633C),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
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
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.cellValueComparisonUpper,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: Colors.white.withValues(alpha: 0.90),
                    ),
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      matchRateText,
                      key: const ValueKey('overview-cell-match-rate'),
                      style: const TextStyle(
                        fontFamily: DytavaTypography.primaryFont,
                        fontSize: 22,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    l10n.cellMatchRateLabel,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.86),
                    ),
                  ),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 3,
                              crossAxisAlignment: WrapCrossAlignment.center,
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
                                Text(
                                  isVi
                                      ? '$sheetCount sheet đã so sánh'
                                      : '$sheetCount sheets compared',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: DytavaTypography.primaryFont,
                                    fontSize: 11,
                                    color: Colors.white.withValues(alpha: 0.82),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.cellValueComparisonUpper,
                              style: TextStyle(
                                fontFamily: DytavaTypography.primaryFont,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: Colors.white.withValues(alpha: 0.92),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topRight,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                matchRateText,
                                key: const ValueKey('overview-cell-match-rate'),
                                style: const TextStyle(
                                  fontFamily: DytavaTypography.primaryFont,
                                  fontSize: 21,
                                  height: 1.05,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                l10n.cellMatchRateLabel,
                                style: TextStyle(
                                  fontFamily: DytavaTypography.primaryFont,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white.withValues(alpha: 0.86),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 6),
                buildPairOrStack(
                  _buildHeroCellStatTile(
                    key: const ValueKey('overview-compared-cells-tile'),
                    label: l10n.comparedCellsLabel,
                    value: _formatInteger(
                      comparedCellCount,
                      isVietnamese: isVi,
                    ),
                    onTap: () => _select(ResultsChangeFilter.same),
                  ),
                  _buildHeroCellStatTile(
                    key: const ValueKey('overview-different-cells-tile'),
                    label: l10n.differentCellsLabel,
                    value: _formatInteger(
                      differentCellCount,
                      isVietnamese: isVi,
                    ),
                    highlight: differentCellCount > 0,
                    onTap: () => _select(ResultsChangeFilter.all),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        // Compact 1-strip secondary stats (replaces two stacked cards to keep stats ~1/3 screen)
        Wrap(
          key: const ValueKey('overview-compact-secondary-strip'),
          spacing: 6,
          runSpacing: 6,
          children: [
            _buildCompactStatPill(
              key: const ValueKey('overview-rows-added-tile'),
              palette: palette,
              label: isVi ? 'Dòng thêm' : 'Rows +',
              value: _formatInteger(addedRowCount, isVietnamese: isVi),
              valueColor: addedRowCount > 0
                  ? (palette.isDark ? palette.added : const Color(0xFF0E7A3E))
                  : palette.textPrimary,
              onTap: addedRowCount > 0
                  ? () => _select(ResultsChangeFilter.rowsAdded)
                  : null,
            ),
            _buildCompactStatPill(
              key: const ValueKey('overview-rows-removed-tile'),
              palette: palette,
              label: isVi ? 'Dòng xóa' : 'Rows -',
              value: _formatInteger(removedRowCount, isVietnamese: isVi),
              valueColor: removedRowCount > 0
                  ? (palette.isDark ? palette.removed : const Color(0xFFB93829))
                  : palette.textPrimary,
              onTap: removedRowCount > 0
                  ? () => _select(ResultsChangeFilter.rowsRemoved)
                  : null,
            ),
            _buildCompactStatPill(
              key: const ValueKey('overview-unresolved-records-tile'),
              palette: palette,
              label: isVi ? 'Chưa xác định' : 'Unresolved',
              value: _formatInteger(
                unresolvedRecordGroupCount,
                isVietnamese: isVi,
              ),
              valueColor: unresolvedRecordGroupCount > 0
                  ? (palette.isDark
                        ? palette.unresolved
                        : const Color(0xFF92400E))
                  : palette.textPrimary,
              onTap: unresolvedRecordGroupCount > 0
                  ? () => _select(ResultsChangeFilter.unresolvedRecords)
                  : null,
            ),
            if (addedColCount > 0)
              _buildCompactStatPill(
                key: const ValueKey('overview-cols-added-tile'),
                palette: palette,
                label: l10n.columnsAddedLabel,
                value: _formatInteger(addedColCount, isVietnamese: isVi),
                valueColor: palette.isDark
                    ? palette.added
                    : const Color(0xFF0E7A3E),
                onTap: () => _select(ResultsChangeFilter.rowsAdded),
              ),
            if (removedColCount > 0)
              _buildCompactStatPill(
                key: const ValueKey('overview-cols-removed-tile'),
                palette: palette,
                label: l10n.columnsRemovedLabel,
                value: _formatInteger(removedColCount, isVietnamese: isVi),
                valueColor: palette.isDark
                    ? palette.removed
                    : const Color(0xFFB93829),
                onTap: () => _select(ResultsChangeFilter.rowsRemoved),
              ),
            if (addedSheetCount > 0)
              _buildCompactStatPill(
                key: const ValueKey('overview-sheets-added-tile'),
                palette: palette,
                label: l10n.sheetsAddedLabel,
                value: _formatInteger(addedSheetCount, isVietnamese: isVi),
                valueColor: palette.added,
                onTap: () => _select(ResultsChangeFilter.rowsAdded),
              ),
            if (removedSheetCount > 0)
              _buildCompactStatPill(
                key: const ValueKey('overview-sheets-removed-tile'),
                palette: palette,
                label: l10n.sheetsRemovedLabel,
                value: _formatInteger(removedSheetCount, isVietnamese: isVi),
                valueColor: palette.removed,
                onTap: () => _select(ResultsChangeFilter.rowsRemoved),
              ),
            if (unresolvedCellCount > 0)
              _buildCompactStatPill(
                key: const ValueKey('overview-unresolved-cells-tile'),
                palette: palette,
                label: l10n.unresolvedCellsLabel,
                value: _formatInteger(unresolvedCellCount, isVietnamese: isVi),
                valueColor: palette.isDark
                    ? palette.unresolved
                    : const Color(0xFF92400E),
                onTap: () => _select(ResultsChangeFilter.unresolved),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildCompactStatPill({
    required Key key,
    required DytavaPalette palette,
    required String label,
    required String value,
    required Color valueColor,
    VoidCallback? onTap,
  }) {
    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: palette.subtleBorder),
      ),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: DytavaTypography.primaryFont,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                value,
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: valueColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCellStatTile({
    required Key key,
    required String label,
    required String value,
    required VoidCallback onTap,
    bool highlight = false,
  }) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: highlight ? 0.18 : 0.11),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: Colors.white.withValues(alpha: highlight ? 0.28 : 0.14),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: DytavaTypography.primaryFont,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.90),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: const TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 16,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSheetAndViewToggleRow({
    required AppLocalizations l10n,
    required DytavaPalette palette,
    required List<ComparisonResult> sheets,
    required bool isTableView,
    required ComparisonResult activeTableSheet,
  }) {
    return Row(
      children: [
        Expanded(
          child: sheets.isEmpty
              ? Text(
                  l10n.allSheetsCount(1),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DytavaTypography.titleMedium,
                )
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 195),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      isDense: true,
                      dropdownColor: palette.surfaceElevated,
                      value: isTableView
                          ? (activeTableSheet.sheetPair?.id ?? 'ALL')
                          : (flow.selectedSheetPairId ?? 'ALL'),
                      style: DytavaTypography.titleMedium.copyWith(
                        color: palette.textPrimary,
                      ),
                      icon: Icon(
                        Icons.arrow_drop_down_rounded,
                        color: palette.textPrimary,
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
                        final nextId = value == 'ALL' ? null : value;
                        _lastSyncedSheetPairId = nextId;
                        flow.selectResultSheet(nextId);
                        if (_isDiskBacked) {
                          unawaited(_reloadDiskBatches());
                        }
                      },
                    ),
                  ),
                ),
        ),
        if (!isTableView)
          IconButton(
            key: const ValueKey('results-search-button'),
            tooltip: l10n.searchDifferencesHint,
            visualDensity: VisualDensity.compact,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.search_rounded,
                  size: 21,
                  color: _viewState.searchQuery.isNotEmpty
                      ? DytavaColors.primary
                      : palette.textSecondary,
                ),
                if (_viewState.searchQuery.isNotEmpty)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: DytavaColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: () => _openSearchModal(l10n, palette),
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: palette.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openSearchModal(
    AppLocalizations l10n,
    DytavaPalette palette,
  ) async {
    final isVi = l10n.isVietnamese;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        final bottomInset = MediaQuery.viewInsetsOf(sheetCtx).bottom;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final hasQuery = _searchController.text.isNotEmpty;
            return Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, bottomInset + 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isVi ? 'Tìm kiếm sai khác' : 'Search differences',
                        style: DytavaTypography.titleMedium,
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('results-search-field'),
                    controller: _searchController,
                    autofocus: true,
                    onChanged: (value) {
                      setModalState(() {});
                      _onSearchChanged(value);
                    },
                    onSubmitted: (_) => Navigator.of(sheetCtx).pop(),
                    textInputAction: TextInputAction.search,
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 14,
                      color: palette.textPrimary,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: palette.surface,
                      hintText: l10n.searchDifferencesHint,
                      hintStyle: TextStyle(
                        fontFamily: DytavaTypography.primaryFont,
                        fontSize: 13,
                        color: palette.textSecondary,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 19,
                        color: palette.textSecondary,
                      ),
                      suffixIcon: hasQuery
                          ? IconButton(
                              key: const ValueKey('results-search-modal-clear'),
                              tooltip: l10n.clearSearchTooltip,
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: palette.textSecondary,
                              ),
                              onPressed: () {
                                setModalState(() {});
                                _clearSearch();
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide(color: palette.subtleBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(
                          color: DytavaColors.primary,
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: DytavaColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    child: Text(isVi ? 'Áp dụng' : 'Done'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPaginationFooter({
    required AppLocalizations l10n,
    required DytavaPalette palette,
    required int currentPage,
    required int totalPages,
    required int pageStart,
    required int pageEnd,
    required int totalCount,
  }) {
    final isVi = l10n.isVietnamese;
    final canPrev = currentPage > 0 && !_loadingDiskBatch;
    final canNext = currentPage + 1 < totalPages && !_loadingDiskBatch;
    final summaryText = isVi
        ? 'Trang ${currentPage + 1} / $totalPages · ${pageStart + 1}–$pageEnd / $totalCount mục'
        : 'Page ${currentPage + 1} / $totalPages · ${pageStart + 1}–$pageEnd of $totalCount';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Text(
            summaryText,
            key: const ValueKey('results-batch-summary'),
            style: TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: palette.textSecondary,
            ),
          ),
          if (_loadingDiskBatch) ...[
            const SizedBox(height: 8),
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
          ] else if (totalPages > 1) ...[
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('results-page-prev'),
                  onPressed: canPrev
                      ? () => _goToPage(currentPage - 1, totalPages)
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded, size: 18),
                  label: Text(isVi ? 'Trước' : 'Prev'),
                ),
                Text(
                  '${currentPage + 1} / $totalPages',
                  style: TextStyle(
                    fontFamily: DytavaTypography.primaryFont,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('results-page-next'),
                  onPressed: canNext
                      ? () => _goToPage(currentPage + 1, totalPages)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded, size: 18),
                  label: Text(isVi ? 'Sau' : 'Next'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<Uint8List> _findImagesForSheet(String sheetName) {
    final images = <Uint8List>[];
    final seen = <String>{};

    void scanSnapshot(InputSnapshot? snap, {required bool drawingOnly}) {
      if (snap == null) return;
      final sheets = snap.workbookSheets.isEmpty ? [snap] : snap.workbookSheets;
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
      builder: (ctx) {
        final palette = ctx.dytavaColors;
        return Dialog(
          backgroundColor: palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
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
                        isVi
                            ? 'Ảnh nổi · $sheetTitle'
                            : 'Floating image · $sheetTitle',
                        style: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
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
                      color: palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.border),
                    ),
                    child: InteractiveViewer(
                      child: Image.memory(bytes, fit: BoxFit.contain),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildWorkbookNoticesSection(
    List<String> warnings, {
    required bool autoExpand,
  }) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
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
        color: palette.isDark ? palette.modifiedBg : const Color(0xFFFFFCF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.modifiedBorder),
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
                        color: palette.isDark
                            ? palette.modifiedBorder.withValues(alpha: 0.45)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: palette.isDark
                            ? palette.modified
                            : const Color(0xFFB45309),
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
                            style: TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: palette.isDark
                                  ? palette.modified
                                  : const Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            summarySubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 11.5,
                              color: palette.isDark
                                  ? palette.textSecondary
                                  : const Color(0xFF78350F),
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
                      color: palette.isDark
                          ? palette.modified
                          : const Color(0xFFB45309),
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
                  Divider(height: 10, color: palette.modifiedBorder),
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
    final palette = context.dytavaColors;
    final lower = warning.toLowerCase();
    final isChartNotice = lower.contains('biểu đồ') || lower.contains('chart');
    final isShapeNotice =
        lower.contains('hình vẽ') || lower.contains('hộp văn bản');
    final isMergedNotice = lower.contains('ô gộp') || lower.contains('merge');
    final isImageNotice =
        !isChartNotice &&
        !isShapeNotice &&
        (lower.contains('ảnh') ||
            lower.contains('đối tượng nổi') ||
            warning.contains('Place over Cells'));

    final colonIndex = warning.indexOf(':');
    final String title;
    final String rawDescription;
    if (colonIndex != -1) {
      title = warning.substring(0, colonIndex).trim();
      rawDescription = warning.substring(colonIndex + 1).trim();
    } else {
      title = isChartNotice
          ? l10n.chartFloatingBadge
          : isShapeNotice
          ? l10n.shapeFloatingBadge
          : isImageNotice
          ? l10n.placeOverCellsBadge
          : (l10n.isVietnamese ? 'Lưu ý' : 'Notice');
      rawDescription = warning;
    }

    String localizeWarningDescription(String raw) {
      if (l10n.isVietnamese) return raw;
      if (isMergedNotice) {
        return 'Merged cells keep the top-left cell value without auto-filling.';
      }
      final anchorMatch = RegExp(r'\(([^)]+)\)').firstMatch(raw);
      final anchorText = anchorMatch?.group(1)?.replaceAll('gần ô ', 'near ');
      final where = anchorText != null ? ' ($anchorText)' : '';
      if (isChartNotice) {
        return 'Floating chart$where: only underlying table values are compared.';
      }
      if (isShapeNotice) {
        return 'Floating shapes or text boxes$where are not compared.';
      }
      if (isImageNotice) {
        return 'Floating image$where: matched by nearest cell, not fixed inside a cell.';
      }
      return raw;
    }

    final description = localizeWarningDescription(rawDescription);

    final (IconData icon, String badgeLabel, Color badgeFg, Color badgeBg) =
        isChartNotice
        ? (
            Icons.bar_chart_rounded,
            l10n.chartFloatingBadge,
            palette.info,
            palette.isDark ? palette.infoBg : const Color(0xFFE0F2FE),
          )
        : isShapeNotice
        ? (
            Icons.category_outlined,
            l10n.shapeFloatingBadge,
            palette.isDark ? palette.softPurpleFg : const Color(0xFF6D28D9),
            palette.isDark ? palette.softPurple : const Color(0xFFEDE9FE),
          )
        : isMergedNotice
        ? (
            Icons.call_merge_rounded,
            l10n.mergedCellsBadge,
            palette.textSecondary,
            palette.surfaceMuted,
          )
        : isImageNotice
        ? (
            Icons.image_outlined,
            l10n.placeOverCellsBadge,
            palette.isDark ? palette.modified : const Color(0xFFB45309),
            palette.isDark ? palette.modifiedBg : const Color(0xFFFEF3C7),
          )
        : (
            Icons.info_outline,
            l10n.isVietnamese ? 'Lưu ý' : 'Notice',
            palette.onPrimaryContainer,
            palette.primaryContainer,
          );

    final images = isImageNotice
        ? _findImagesForSheet(title)
        : const <Uint8List>[];

    return Padding(
      key: ValueKey('warning-${warning.hashCode}'),
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.modifiedBorder),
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
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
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
              style: TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 12,
                height: 1.4,
                color: palette.textSecondary,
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
                        color: palette.surfaceMuted,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: palette.border),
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

  Widget _cellCard(CellDifference cell, DiffCategory category) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final (label, color, bg) = switch (category) {
      DiffCategory.added => (
        l10n.isVietnamese ? 'Thêm mới' : 'Added',
        palette.added,
        palette.isDark ? palette.addedBg : const Color(0xFFE6F2EA),
      ),
      DiffCategory.removed => (
        l10n.isVietnamese ? 'Đã xóa' : 'Removed',
        palette.isDark ? palette.removed : const Color(0xFFB93829),
        palette.isDark ? palette.removedBg : const Color(0xFFFBE9E7),
      ),
      DiffCategory.modified => (
        l10n.isVietnamese ? 'Đã sửa' : 'Modified',
        palette.isDark ? palette.modified : const Color(0xFF8D5411),
        palette.isDark ? palette.modifiedBg : const Color(0xFFFBF0D9),
      ),
      DiffCategory.unresolved => (
        l10n.isVietnamese ? 'Cần xem xét' : 'Unresolved',
        palette.isDark ? palette.unresolved : const Color(0xFF8D5411),
        palette.isDark ? palette.unresolvedBg : const Color(0xFFFBF0D9),
      ),
      DiffCategory.equivalent => (
        l10n.isVietnamese ? 'Tương đương' : 'Equivalent',
        palette.equivalent,
        palette.isDark ? palette.equivalentBg : const Color(0xFFE8F5E9),
      ),
      DiffCategory.same => (
        l10n.isVietnamese ? 'Trùng khớp' : 'Same',
        palette.same,
        palette.isDark ? palette.sameBg : const Color(0xFFF1F5F2),
      ),
    };

    return Padding(
      key: ValueKey('change-${cell.id}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.subtleBorder),
          boxShadow: [
            BoxShadow(
              color: palette.shadowColor,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _handleOpenDetail(cell.id),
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
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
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
    final palette = context.dytavaColors;
    final origBg = palette.isDark
        ? palette.surfaceMuted
        : const Color(0xFFF3F5F4);
    final modBg = palette.isDark ? palette.modifiedBg : const Color(0xFFFDF3DC);
    final modFg = palette.isDark ? palette.modified : const Color(0xFF8D5411);
    final isAImage =
        cell.a.kind == CellKind.image &&
        cell.a.imageBytes != null &&
        cell.a.imageBytes!.isNotEmpty;
    final isBImage =
        cell.b.kind == CellKind.image &&
        cell.b.imageBytes != null &&
        cell.b.imageBytes!.isNotEmpty;

    String displayValue(SourceCell cell, {String fallback = '—'}) {
      if (cell.contentIssue == 'PRIVACY_REDACTED') {
        return l10n.isVietnamese ? '[Đã ẩn theo bảo mật]' : '[Hidden for privacy]';
      }
      return cell.rawLexeme ?? fallback;
    }

    if (category == DiffCategory.added) {
      return buildSingleResultValueBox(
        label: l10n.isVietnamese ? 'Cập nhật' : 'Updated',
        labelColor: palette.textSecondary,
        bg: palette.isDark ? palette.addedBg : const Color(0xFFE8F2EC),
        child: isBImage
            ? buildRenderedCellImage(cell.b, height: 68)
            : Text(
                displayValue(cell.b, fallback: ''),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: palette.added,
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
              displayValue(cell.a),
              origBg,
              palette.textPrimary,
              sourceCell: cell.a,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: buildSingleResultValueBox(
              label: l10n.isVietnamese ? 'Cập nhật' : 'Updated',
              labelColor: palette.textSecondary,
              bg: palette.isDark ? palette.removedBg : const Color(0xFFFCECEB),
              child: Text(
                '—',
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: palette.isDark
                      ? palette.removed
                      : const Color(0xFFB93829),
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
              origBg,
              palette.textPrimary,
              sourceCell: cell.a,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: buildResultValueBox(
              l10n.isVietnamese ? 'Cập nhật' : 'Updated',
              cell.b.rawLexeme ?? '—',
              modBg,
              modFg,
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
        labelColor: palette.textSecondary,
        bg: modBg,
        child: Text(
          _localizedCellExplanation(cell, isVietnamese: l10n.isVietnamese),
          style: TextStyle(
            fontFamily: DytavaTypography.primaryFont,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: modFg,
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
              origBg,
              palette.textPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: buildResultValueBox(
              l10n.isVietnamese ? 'Cập nhật' : 'Updated',
              rawB.isEmpty ? '—' : rawB,
              modBg,
              modFg,
            ),
          ),
        ],
      );
    }

    return buildSingleResultValueBox(
      label: l10n.isVietnamese ? 'Cập nhật' : 'Updated',
      labelColor: palette.textSecondary,
      bg: modBg,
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
    final palette = context.dytavaColors;
    final isAdded = category == DiffCategory.added;
    final (label, color, bg) = isAdded
        ? (
            l10n.isVietnamese ? 'Thêm mới' : 'Added',
            palette.added,
            palette.isDark ? palette.addedBg : const Color(0xFFE6F2EA),
          )
        : (
            l10n.isVietnamese ? 'Đã xóa' : 'Removed',
            palette.isDark ? palette.removed : const Color(0xFFB93829),
            palette.isDark ? palette.removedBg : const Color(0xFFFBE9E7),
          );

    return Padding(
      key: ValueKey('structural-${change.kind}-${change.side.name}-${change.recordId}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.subtleBorder),
          boxShadow: [
            BoxShadow(
              color: palette.shadowColor,
              blurRadius: 8,
              offset: const Offset(0, 2),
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
                      style: TextStyle(
                        fontFamily: DytavaTypography.primaryFont,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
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
                  labelColor: palette.textSecondary,
                  bg: palette.isDark
                      ? palette.addedBg
                      : const Color(0xFFE8F2EC),
                  child: Text(
                    '${change.kind.replaceAll('_', ' ').toLowerCase()} · File ${change.side.name.toUpperCase()}',
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: palette.added,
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
                        palette.isDark
                            ? palette.surfaceMuted
                            : const Color(0xFFF3F5F4),
                        palette.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: buildSingleResultValueBox(
                        label: l10n.isVietnamese ? 'Cập nhật' : 'Updated',
                        labelColor: palette.textSecondary,
                        bg: palette.isDark
                            ? palette.removedBg
                            : const Color(0xFFFCECEB),
                        child: Text(
                          '—',
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: palette.isDark
                                ? palette.removed
                                : const Color(0xFFB93829),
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

  String _localizedCellExplanation(
    CellDifference cell, {
    required bool isVietnamese,
  }) {
    final raw = (cell.decision.explanation ?? '').trim();
    final rule = cell.decision.ruleId;
    if (isVietnamese) {
      if (raw.isNotEmpty) return raw;
      return switch (rule) {
        'text/exact' => 'Giá trị giống nhau.',
        'text/trim' => 'Giống nhau sau khi bỏ khoảng trắng thừa.',
        'text/whitespace_normalized' => 'Giống nhau sau khi chuẩn hóa khoảng trắng.',
        'text/case_fold' => 'Giống nhau khi bỏ qua chữ hoa/thường.',
        'text/lexical_diff' => 'Nội dung văn bản khác nhau.',
        'metadata/ordinal_renumbered' => 'Số thứ tự thay đổi do dịch chuyển hàng.',
        'schema/missing_column' => 'Cột chỉ tồn tại ở một nguồn.',
        _ => 'Giá trị đã được ẩn theo cài đặt bảo mật.',
      };
    }
    if (rule.startsWith('ratio') || raw.contains('tỷ lệ')) {
      return 'Percentage values differ.';
    }
    if (rule.startsWith('boolean') || raw.contains('logic')) {
      return 'Yes/No or True/False values differ.';
    }
    if (rule.startsWith('date') || raw.contains('ngày')) {
      return 'Date values differ.';
    }
    if (rule.startsWith('numeric') ||
        rule.startsWith('number') ||
        rule.startsWith('decimal') ||
        raw.contains('So sánh số')) {
      return 'Numeric values differ.';
    }
    if (rule.startsWith('identifier') || raw.contains('mã định danh')) {
      return 'Identifier values differ.';
    }
    if (rule.contains('empty') || raw.contains('ô trống')) {
      return 'Empty cell vs zero value.';
    }
    return switch (rule) {
      'text/exact' => 'Values match.',
      'text/trim' => 'Match after trimming extra spaces.',
      'text/whitespace_normalized' => 'Match after normalizing spaces.',
      'text/case_fold' => 'Match ignoring upper/lowercase.',
      'text/lexical_diff' => 'Text values differ.',
      'metadata/ordinal_renumbered' => 'Row number shifted after alignment.',
      'schema/missing_column' => 'Column exists in one file only.',
      _ => (raw.isNotEmpty &&
              !RegExp(r'[àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ]',
                      caseSensitive: false)
                  .hasMatch(raw))
          ? raw
          : 'Cell value hidden by privacy setting.',
    };
  }
}
