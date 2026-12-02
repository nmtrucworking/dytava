import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/material.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workbook_comparison.dart';
import '../../../domain/workflow.dart';
import '../../../l10n/app_localizations.dart';

/// Giao diện đối chiếu & ghép cặp sheet trực quan cho người dùng cuối.
/// Hỗ trợ cả 2 chế độ:
/// - `inModal: true`: Hiển thị phẳng trực tiếp trong Bottom Sheet ở màn Nhập tệp.
/// - `inModal: false`: Thẻ thu/mở gọn gàng trên màn Ánh xạ cột / Chính sách.
class SheetMappingReview extends StatefulWidget {
  const SheetMappingReview({
    super.key,
    required this.flow,
    this.inModal = false,
  });

  final WorkflowController flow;
  final bool inModal;

  @override
  State<SheetMappingReview> createState() => _SheetMappingReviewState();
}

class _SheetMappingReviewState extends State<SheetMappingReview> {
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _expanded = widget.flow.sheetMapping?.complete == false;
  }

  String _methodLabel(String method, bool isVi) => switch (method) {
    'name' => isVi ? 'Tự khớp tên' : 'Matched by name',
    'structure' => isVi ? 'Tự khớp cột' : 'Matched by columns',
    'manual' => isVi ? 'Đã chọn' : 'Selected',
    'only-a' => isVi ? 'Chỉ có ở A' : 'Only in A',
    'only-b' => isVi ? 'Chỉ có ở B' : 'Only in B',
    _ => method,
  };

  (Color fg, Color bg) _methodColors(String method) => switch (method) {
    'name' || 'structure' => (
      const Color(0xFF0E7A3E),
      const Color(0xFFE6F4EC),
    ),
    'manual' => (
      const Color(0xFF0369A1),
      const Color(0xFFE0F2FE),
    ),
    _ => (
      const Color(0xFF64748B),
      const Color(0xFFF1F5F9),
    ),
  };

  String _tableDimensionsLabel(InputSnapshot table, AppLocalizations l10n) {
    final rows = table.records.length;
    final cols = table.fields.length;
    if (rows == 0 && cols == 0) {
      return l10n.isVietnamese ? 'Sheet trống' : 'Empty sheet';
    }
    return '$rows ${l10n.rows} · $cols ${l10n.columns}';
  }

  bool _isManualOverride(WorkflowController flow, SheetPair pair) {
    if (pair.method == 'manual') return true;
    return flow.sheetOverrides.any(
      (o) => o.$1 == pair.nameA && o.$2 == pair.nameB,
    );
  }

  Widget _sideBadge(String letter, {required bool isOriginal}) {
    final bg = isOriginal ? const Color(0xFFDDF0E5) : const Color(0xFFE0F2FE);
    final fg = isOriginal ? DytavaColors.primaryDark : const Color(0xFF0369A1);
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontFamily: DytavaTypography.primaryFont,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WorkflowController flow,
    SheetMappingPlan plan,
    List<InputSnapshot> a,
    List<InputSnapshot> b,
  ) {
    final l10n = context.l10n;
    final isVi = l10n.isVietnamese;
    final pairedBothCount =
        plan.pairs.where((p) => p.a != null && p.b != null).length;
    final separateCount = plan.pairs.length - pairedBothCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Tóm tắt nguồn A ↔ B & nút Đặt lại
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAF9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              _sideBadge('A', isOriginal: true),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  isVi ? 'Gốc: ${a.length} sheet' : 'Original: ${a.length}',
                  style: const TextStyle(
                    fontFamily: DytavaTypography.primaryFont,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.compare_arrows_rounded,
                  size: 16,
                  color: Color(0xFF64748B),
                ),
              ),
              _sideBadge('B', isOriginal: false),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isVi ? 'Cập nhật: ${b.length} sheet' : 'Updated: ${b.length}',
                  style: const TextStyle(
                    fontFamily: DytavaTypography.primaryFont,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (flow.sheetOverrides.isNotEmpty)
                InkWell(
                  key: const ValueKey('sheet-mapping-reset'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: flow.busy ? null : flow.resetSheetOverrides,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.refresh_rounded,
                          size: 14,
                          color: DytavaColors.primary,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          isVi ? 'Đặt lại' : 'Reset',
                          style: const TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: DytavaColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Khu vực các sheet cần người dùng chọn cặp
        if (!plan.complete) ...[
          const SizedBox(height: 12),
          Text(
            l10n.sheetMappingHint,
            style: const TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontSize: 12.5,
              color: Color(0xFF475569),
              height: 1.35,
            ),
          ),
          if (plan.unresolvedB.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBAE6FD)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isVi
                        ? 'Sheet đang chờ ghép ở tệp cập nhật (B):'
                        : 'Available sheets in Updated (B):',
                    style: const TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0369A1),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final j in plan.unresolvedB)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFBAE6FD)),
                          ),
                          child: Text(
                            '${b[j].sheetName ?? (isVi ? "Bảng B" : "Sheet B")} (${b[j].records.length}×${b[j].fields.length})',
                            style: const TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0C4A6E),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          for (final i in plan.unresolvedA)
            Container(
              key: ValueKey(
                'unresolved-sheet-row-${flow.slot(SourceSide.a).generation}:${a[i].sheetName}:${flow.sheetOverrides.length}',
              ),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _sideBadge('A', isOriginal: true),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          a[i].sheetName ?? (isVi ? 'Bảng A' : 'Sheet A'),
                          style: const TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _tableDimensionsLabel(a[i], l10n),
                        style: const TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(left: 4, right: 8),
                        child: Icon(
                          Icons.subdirectory_arrow_right_rounded,
                          size: 16,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              hint: Row(
                                children: [
                                  _sideBadge('B', isOriginal: false),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      isVi
                                          ? 'Chọn sheet tương ứng ở bản B...'
                                          : 'Choose matching sheet in B...',
                                      style: const TextStyle(
                                        fontFamily: DytavaTypography.primaryFont,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFF64748B),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Color(0xFF475569),
                              ),
                              items: [
                                for (final j in plan.unresolvedB)
                                  DropdownMenuItem<String>(
                                    value: '$j',
                                    child: Row(
                                      children: [
                                        _sideBadge('B', isOriginal: false),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            b[j].sheetName ??
                                                (isVi ? 'Bảng B' : 'Sheet B'),
                                            style: const TextStyle(
                                              fontFamily:
                                                  DytavaTypography.primaryFont,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF1E293B),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${b[j].records.length}×${b[j].fields.length}',
                                          style: const TextStyle(
                                            fontFamily:
                                                DytavaTypography.primaryFont,
                                            fontSize: 11,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                DropdownMenuItem<String>(
                                  value: 'NONE',
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.remove_circle_outline_rounded,
                                        size: 18,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          isVi
                                              ? 'Không có ở bản B (Chỉ có ở A)'
                                              : 'Not in B (Only in Original A)',
                                          style: const TextStyle(
                                            fontFamily:
                                                DytavaTypography.primaryFont,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFF475569),
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              onChanged: flow.busy
                                  ? null
                                  : (v) {
                                      if (v != null) {
                                        flow.resolveSheetPair(
                                          a[i].sheetName ?? '',
                                          v == 'NONE'
                                              ? null
                                              : b[int.parse(v)].sheetName ?? '',
                                        );
                                      }
                                    },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          OutlinedButton.icon(
            key: const ValueKey('keep-unpaired-sheets-button'),
            onPressed: flow.busy ? null : flow.resolveRemainingSheetsSeparate,
            style: OutlinedButton.styleFrom(
              foregroundColor: DytavaColors.primaryDark,
              side: BorderSide(
                color: DytavaColors.primary.withValues(alpha: 0.4),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
            label: Text(
              isVi
                  ? 'Đánh dấu các sheet chưa chọn là riêng lẻ (không ghép)'
                  : 'Mark remaining sheets as separate (unpaired)',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],

        // Danh sách các cặp sheet đã xác định (cho phép bỏ chọn từng cặp thủ công)
        if (plan.pairs.isNotEmpty) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  isVi
                      ? 'Đã xác định ($pairedBothCount cặp đối chiếu${separateCount > 0 ? " · $separateCount sheet riêng lẻ" : ""})'
                      : 'Confirmed ($pairedBothCount paired${separateCount > 0 ? " · $separateCount separate" : ""})',
                  style: const TextStyle(
                    fontFamily: DytavaTypography.primaryFont,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final pair in plan.pairs)
            Builder(
              builder: (context) {
                final (badgeFg, badgeBg) = _methodColors(pair.method);
                final canUndo = _isManualOverride(flow, pair);
                final hasBoth = pair.a != null && pair.b != null;
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: hasBoth ? Colors.white : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: hasBoth
                          ? const Color(0xFFD0E6D8)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        hasBoth
                            ? Icons.link_rounded
                            : Icons.insert_drive_file_outlined,
                        size: 16,
                        color: hasBoth
                            ? DytavaColors.primary
                            : const Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: hasBoth
                            ? Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      pair.nameA?.isNotEmpty == true
                                          ? pair.nameA!
                                          : (isVi ? 'Bảng A' : 'Sheet A'),
                                      style: const TextStyle(
                                        fontFamily:
                                            DytavaTypography.primaryFont,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF1E293B),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 6),
                                    child: Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 13,
                                      color: DytavaColors.primary,
                                    ),
                                  ),
                                  Flexible(
                                    child: Text(
                                      pair.nameB?.isNotEmpty == true
                                          ? pair.nameB!
                                          : (isVi ? 'Bảng B' : 'Sheet B'),
                                      style: const TextStyle(
                                        fontFamily:
                                            DytavaTypography.primaryFont,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0369A1),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              )
                            : Text(
                                pair.a != null
                                    ? '${pair.nameA ?? "Sheet A"} · ${isVi ? "Không có ở bản B" : "Not in B"}'
                                    : '${pair.nameB ?? "Sheet B"} · ${isVi ? "Không có ở bản A" : "Not in A"}',
                                style: const TextStyle(
                                  fontFamily: DytavaTypography.primaryFont,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF64748B),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _methodLabel(pair.method, isVi),
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: badgeFg,
                          ),
                        ),
                      ),
                      if (canUndo) ...[
                        const SizedBox(width: 4),
                        InkWell(
                          key: ValueKey('unpair-sheet-${pair.id}'),
                          borderRadius: BorderRadius.circular(6),
                          onTap: flow.busy
                              ? null
                              : () => flow.unresolveSheetPair(
                                    pair.nameA,
                                    pair.nameB,
                                  ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final flow = widget.flow;
    final plan = flow.sheetMapping;
    if (plan == null) return const SizedBox.shrink();
    final a = workbookTables(flow.slot(SourceSide.a).snapshot!),
        b = workbookTables(flow.slot(SourceSide.b).snapshot!);

    if (widget.inModal) {
      return _buildBody(context, flow, plan, a, b);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: DytavaColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: plan.complete
              ? DytavaColors.primary.withValues(alpha: 0.15)
              : DytavaColors.unresolved.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      plan.complete
                          ? Icons.check_circle_rounded
                          : Icons.pending_actions_rounded,
                      size: 18,
                      color: plan.complete
                          ? DytavaColors.primary
                          : DytavaColors.unresolved,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plan.complete
                                ? context.l10n.sheetPairsMapped(
                                    plan.pairs.length,
                                  )
                                : context.l10n.sheetPairsUnresolved(
                                    plan.unresolvedA.length,
                                    plan.unresolvedB.length,
                                  ),
                            style: DytavaTypography.titleSmall.copyWith(
                              color: DytavaColors.primaryDark,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            context.l10n.sheetCountSummary(
                              a.length,
                              b.length,
                              plan.complete,
                            ),
                            style: DytavaTypography.bodySmall.copyWith(
                              fontSize: 10,
                              color: DytavaColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: DytavaColors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(height: 12),
                  _buildBody(context, flow, plan, a, b),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
