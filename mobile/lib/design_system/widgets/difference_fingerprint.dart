import 'package:flutter/material.dart';

import '../dytava_colors.dart';
import '../dytava_typography.dart';
import '../../l10n/app_localizations.dart';

/// Một phân đoạn trên dải Difference Fingerprint
class FingerprintSegment {
  final double weight; // Độ dài tương đối của phân đoạn (0..1 hoặc số dòng)
  final int count; // Số lượng bản ghi trong phân đoạn
  final FingerprintVerdict verdict; // Loại kết luận
  final String label;

  const FingerprintSegment({
    required this.weight,
    required this.count,
    required this.verdict,
    this.label = '',
  });
}

enum FingerprintVerdict {
  matched, // Trùng khớp hoàn toàn hoặc tương đương
  difference, // Có sai khác giá trị
  review, // Chưa kết luận / cần xem xét
}

/// Thành phần nhận diện cốt lõi: **Difference Fingerprint**
///
/// Dải trực quan biểu diễn vị trí và mật độ sai khác trên toàn bảng đối chiếu.
/// Người dùng có thể chạm vào từng vùng để lọc/mở các bản ghi liên quan.
class DifferenceFingerprint extends StatelessWidget {
  final List<FingerprintSegment> segments;
  final int totalRecords;
  final int diffCount;
  final int matchCount;
  final int reviewCount;
  final ValueChanged<int>? onSegmentTap;
  final int? selectedSegmentIndex;

  const DifferenceFingerprint({
    super.key,
    required this.segments,
    required this.totalRecords,
    required this.diffCount,
    required this.matchCount,
    this.reviewCount = 0,
    this.onSegmentTap,
    this.selectedSegmentIndex,
  });

  /// Factory tiện ích tạo Fingerprint mẫu từ số liệu tổng kết
  factory DifferenceFingerprint.fromCounts({
    Key? key,
    required int exactCount,
    required int equivalentCount,
    required int differentCount,
    required int unresolvedCount,
    ValueChanged<int>? onSegmentTap,
    int? selectedSegmentIndex,
  }) {
    final matched = exactCount + equivalentCount;
    final total = matched + differentCount + unresolvedCount;
    final safeTotal = total > 0 ? total : 1;

    final l10n = AppLocalizations.current;
    final segs = <FingerprintSegment>[];
    if (matched > 0) {
      segs.add(
        FingerprintSegment(
          weight: matched / safeTotal,
          count: matched,
          verdict: FingerprintVerdict.matched,
          label: l10n.matchingVerdict,
        ),
      );
    }
    if (differentCount > 0) {
      segs.add(
        FingerprintSegment(
          weight: differentCount / safeTotal,
          count: differentCount,
          verdict: FingerprintVerdict.difference,
          label: l10n.differentVerdict,
        ),
      );
    }
    if (unresolvedCount > 0) {
      segs.add(
        FingerprintSegment(
          weight: unresolvedCount / safeTotal,
          count: unresolvedCount,
          verdict: FingerprintVerdict.review,
          label: l10n.needsReviewVerdict,
        ),
      );
    }

    return DifferenceFingerprint(
      key: key,
      segments: segs,
      totalRecords: total,
      diffCount: differentCount,
      matchCount: matched,
      reviewCount: unresolvedCount,
      onSegmentTap: onSegmentTap,
      selectedSegmentIndex: selectedSegmentIndex,
    );
  }

  Color _verdictColor(FingerprintVerdict verdict, DytavaPalette palette) {
    switch (verdict) {
      case FingerprintVerdict.difference:
        return palette.different;
      case FingerprintVerdict.review:
        return palette.unresolved;
      case FingerprintVerdict.matched:
        return palette.isDark
            ? const Color(0xFF64748B)
            : const Color(0xFF94A3B8);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final diffPercentage = totalRecords > 0
        ? (diffCount / totalRecords * 100).toStringAsFixed(1)
        : '0.0';
    final matchedColor = palette.isDark
        ? const Color(0xFF64748B)
        : const Color(0xFF94A3B8);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: Title & Density metric
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                context.l10n.differenceFingerprint,
                style: DytavaTypography.precisionTagOf(context).copyWith(
                  letterSpacing: 1.1,
                  fontSize: 10.5,
                ),
              ),
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '$diffPercentage% ',
                      style: DytavaTypography.metricNumber.copyWith(
                        fontSize: 13,
                        color: diffCount > 0 ? palette.different : palette.exact,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextSpan(
                      text: context.l10n.differenceDensity,
                      style: DytavaTypography.bodySmall.copyWith(
                        fontSize: 11,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // The Fingerprint density strip
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 24,
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                border: Border.all(color: palette.border, width: 0.8),
                borderRadius: BorderRadius.circular(8),
              ),
              child: segments.isEmpty
                  ? Center(
                      child: Text(
                        context.l10n.isVietnamese
                            ? 'Chưa có dữ liệu đối chiếu'
                            : 'No comparison data',
                        style: DytavaTypography.bodySmall.copyWith(
                          fontSize: 10,
                          color: palette.textSecondary,
                        ),
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (int i = 0; i < segments.length; i++)
                          _buildSegmentBar(i, segments[i], palette),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),

          // Legend
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildLegendItem(
                label: context.l10n.matchingVerdict,
                count: matchCount,
                color: matchedColor,
                palette: palette,
              ),
              _buildLegendItem(
                label: context.l10n.differentVerdict,
                count: diffCount,
                color: palette.different,
                palette: palette,
              ),
              if (reviewCount > 0)
                _buildLegendItem(
                  label: context.l10n.needsReviewVerdict,
                  count: reviewCount,
                  color: palette.unresolved,
                  palette: palette,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentBar(
    int index,
    FingerprintSegment segment,
    DytavaPalette palette,
  ) {
    final color = _verdictColor(segment.verdict, palette);
    final isSelected = selectedSegmentIndex == index;

    return Expanded(
      flex: (segment.weight * 1000).toInt().clamp(1, 1000),
      child: GestureDetector(
        onTap: () => onSegmentTap?.call(index),
        child: Container(
          decoration: BoxDecoration(
            color: color,
            border: isSelected
                ? Border.all(color: palette.textPrimary, width: 2)
                : Border(
                    right: BorderSide(
                      color: palette.surface.withValues(alpha: 0.65),
                      width: 1,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegendItem({
    required String label,
    required int count,
    required Color color,
    required DytavaPalette palette,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: DytavaTypography.bodySmall.copyWith(
            fontSize: 11,
            color: palette.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '($count)',
          style: DytavaTypography.dataSmall.copyWith(
            fontSize: 11,
            color: palette.textSecondary,
          ),
        ),
      ],
    );
  }
}
