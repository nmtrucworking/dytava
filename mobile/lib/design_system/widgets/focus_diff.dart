import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dytava_colors.dart';
import '../dytava_typography.dart';
import '../../l10n/app_localizations.dart';

/// Thành phần nhận diện cốt lõi: **Focus Diff**
///
/// Trải nghiệm xem sai lệch trên màn hình nhỏ: Hiển thị tập trung từng cặp giá trị
/// Cũ (Nguồn A) và Mới (Nguồn B) với typography Tabular figures và SourceRef chính xác.
/// Hỗ trợ thao tác vuốt/chuyển bản ghi kèm phản hồi xúc giác nhẹ (Haptics).
class FocusDiffCard extends StatelessWidget {
  final String fieldName;
  final String rowIdentifier;
  final String statusText;
  final Color statusColor;
  final String rawA;
  final String rawB;
  final String? sourceRefA;
  final String? sourceRefB;
  final String? ruleReason;
  final int currentIndex;
  final int totalDiffs;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<String>? onCopy;

  const FocusDiffCard({
    super.key,
    required this.fieldName,
    required this.rowIdentifier,
    required this.statusText,
    required this.statusColor,
    required this.rawA,
    required this.rawB,
    this.sourceRefA,
    this.sourceRefB,
    this.ruleReason,
    this.currentIndex = 1,
    this.totalDiffs = 1,
    this.onPrevious,
    this.onNext,
    this.onCopy,
  });

  void _triggerHaptic() {
    HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final resolvedStatusColor =
        palette.isDark && statusColor == DytavaColors.differenceCoral
        ? palette.different
        : statusColor;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: Field name, Row key, and Index counter
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fieldName,
                      style: DytavaTypography.titleMedium.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rowIdentifier,
                      style: DytavaTypography.precisionTag.copyWith(
                        fontSize: 10,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: resolvedStatusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: resolvedStatusColor.withValues(alpha: 0.35),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  statusText,
                  style: DytavaTypography.labelSmall.copyWith(
                    color: resolvedStatusColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Side-by-side or Stacked Values: Old (A) vs New (B)
          _buildValueBlock(
            label: context.l10n.isVietnamese
                ? 'NGUỒN A (THAM CHIẾU / CŨ)'
                : 'SOURCE A (ORIGINAL / REFERENCE)',
            value: rawA,
            sourceRef: sourceRefA,
            isHighlight: false,
            palette: palette,
          ),
          const SizedBox(height: 10),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_downward_rounded,
                    size: 13,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    context.l10n.isVietnamese
                        ? 'So sánh giá trị'
                        : 'Compare values',
                    style: DytavaTypography.bodySmall.copyWith(
                      fontSize: 10,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          _buildValueBlock(
            label: context.l10n.isVietnamese
                ? 'NGUỒN B (ĐỐI CHIẾU / MỚI)'
                : 'SOURCE B (UPDATED / TARGET)',
            value: rawB,
            sourceRef: sourceRefB,
            isHighlight: true,
            palette: palette,
          ),

          if (ruleReason != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.border, width: 0.8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 15,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ruleReason!,
                      style: DytavaTypography.bodySmall.copyWith(
                        fontSize: 11,
                        color: palette.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Navigation footer: Prev, Counter, Next
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              IconButton.outlined(
                onPressed: onPrevious != null
                    ? () {
                        _triggerHaptic();
                        onPrevious!();
                      }
                    : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                tooltip: context.l10n.previousDifference,
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  side: BorderSide(color: palette.border),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(36, 36),
                ),
              ),
              Text(
                context.l10n.diffIndexRatio(currentIndex, totalDiffs),
                style: DytavaTypography.dataSmall.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: palette.textPrimary,
                ),
              ),
              IconButton.outlined(
                onPressed: onNext != null
                    ? () {
                        _triggerHaptic();
                        onNext!();
                      }
                    : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                tooltip: context.l10n.nextDifference,
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  side: BorderSide(color: palette.border),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(36, 36),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildValueBlock({
    required String label,
    required String value,
    String? sourceRef,
    required bool isHighlight,
    required DytavaPalette palette,
  }) {
    final highlightColor = palette.different;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isHighlight
            ? highlightColor.withValues(alpha: palette.isDark ? 0.14 : 0.06)
            : palette.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isHighlight
              ? highlightColor.withValues(alpha: 0.35)
              : palette.border,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: DytavaTypography.precisionTag.copyWith(
                    fontSize: 9.5,
                    color: isHighlight ? highlightColor : palette.textSecondary,
                  ),
                ),
              ),
              if (sourceRef != null)
                Text(
                  sourceRef,
                  style: DytavaTypography.dataSmall.copyWith(
                    fontSize: 10,
                    color: palette.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            value.isEmpty ? '(trống)' : value,
            style: DytavaTypography.dataMedium.copyWith(
              color: isHighlight ? highlightColor : palette.textPrimary,
              fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w500,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
