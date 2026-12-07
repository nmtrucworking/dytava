import 'package:flutter/material.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../l10n/app_localizations.dart';

/// Giao diện phụ trợ: Mẫu quy tắc chuẩn hóa & Giải thích 4 trạng thái quyết định (Chuẩn Mobile-First Dytava Visual)
class WorkflowLearnAndPresetsView extends StatelessWidget {
  final WorkflowController? flow;
  final String selectedPreset;
  final ValueChanged<String> onSelectPreset;

  const WorkflowLearnAndPresetsView({
    super.key,
    this.flow,
    required this.selectedPreset,
    required this.onSelectPreset,
  });

  void _selectAndNotify(
    BuildContext context,
    String id,
    String title,
  ) {
    DytavaAudioFeedback.playClick();
    onSelectPreset(id);
    final isVi = context.l10n.isVietnamese;
    DytavaToast.success(
      context,
      isVi
          ? 'Đã áp dụng mẫu quy tắc "$title" cho cấu hình đối chiếu.'
          : 'Applied rule preset "$title" to comparison settings.',
      title: isVi ? 'Đã chọn mẫu quy tắc' : 'Rule preset applied',
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isVi = l10n.isVietnamese;
    final palette = context.dytavaColors;

    final presets = [
      (
        id: 'academic-records-v1',
        title: isVi
            ? 'Bảng điểm & Hồ sơ đào tạo'
            : 'Academic & Training Records',
        subtitle: isVi
            ? 'Chuẩn hóa dấu thập phân giữa hệ thống Việt Nam (dấu phẩy) và Quốc tế (dấu chấm), tự động cắt khoảng trắng dư.'
            : 'Normalizes decimal separators between dot (.) and comma (,) formats and trims surrounding whitespaces.',
        tags: isVi
            ? ['Khóa: ID', 'Thập phân A(.) / B(,)', 'Cắt khoảng trắng']
            : ['Key: ID', 'Decimal A(.) / B(,)', 'Trim spaces'],
      ),
      (
        id: 'financial-reconcile-v1',
        title: isVi
            ? 'Đối soát Tài chính & Kế toán'
            : 'Financial & Accounting Reconcile',
        subtitle: isVi
            ? 'Đối chiếu sổ cái, báo cáo doanh thu và hóa đơn với dung sai làm tròn số thập phân 0.01.'
            : 'Reconciles ledgers, revenue sheets, and invoices with a 0.01 rounding tolerance.',
        tags: isVi
            ? ['Dung sai: ±0.01', 'Số thập phân', 'Không phân biệt hoa/thường']
            : ['Tolerance: ±0.01', 'Decimal numbers', 'Case insensitive'],
      ),
      (
        id: 'inventory-sku-strict',
        title: isVi
            ? 'Danh mục Kho & Mã định danh SKU'
            : 'Inventory & Strict SKU Identifiers',
        subtitle: isVi
            ? 'So khớp nghiêm ngặt từng ký tự mã hàng hóa, bảo toàn số 0 đứng đầu (00123 ≠ 123) và phân biệt chữ hoa/thường.'
            : 'Strict character matching for product codes, preserving leading zeros (00123 ≠ 123) and text case.',
        tags: isVi
            ? ['Giữ số 0 đầu', 'Phân biệt hoa/thường', 'Khớp chính xác']
            : ['Keep leading zeros', 'Case sensitive', 'Strict match'],
      ),
    ];

    final statusItems = [
      (
        badge: DytavaStatusBadge.exact(),
        title: isVi ? 'Trùng khớp hoàn toàn' : 'Exact Match',
        desc: isVi
            ? 'Hai ô giống hệt nhau cả về chuỗi ký tự gốc lẫn giá trị ngữ nghĩa.'
            : 'Both cells are identical in raw text representation and semantic value.',
        bg: palette.isDark ? palette.exactBg : const Color(0xFFF4FAF6),
        border: palette.isDark
            ? palette.addedBorder
            : const Color(0xFFD0E6D8),
      ),
      (
        badge: DytavaStatusBadge.equivalent(),
        title: isVi ? 'Tương đương ngữ nghĩa' : 'Semantic Equivalent',
        desc: isVi
            ? 'Khác cách biểu diễn (ví dụ 8.5 và 8,5 hoặc khoảng trắng) nhưng bằng nhau sau chuẩn hóa.'
            : 'Different raw formatting (e.g. 8.5 vs 8,5 or spaces) but equal after normalization.',
        bg: palette.isDark ? palette.equivalentBg : const Color(0xFFF6FBF4),
        border: palette.isDark
            ? palette.addedBorder
            : const Color(0xFFD8E8D2),
      ),
      (
        badge: DytavaStatusBadge.different(),
        title: isVi ? 'Khác biệt giá trị' : 'Value Difference',
        desc: isVi
            ? 'Hai ô có giá trị khác nhau thực sự sau khi đã áp dụng bộ quy tắc chuẩn hóa.'
            : 'Cells contain genuinely different values after applying normalization rules.',
        bg: palette.isDark ? palette.differentBg : const Color(0xFFFEF7F6),
        border: palette.isDark
            ? palette.removedBorder
            : const Color(0xFFF5D0CA),
      ),
      (
        badge: DytavaStatusBadge.unresolved(),
        title: isVi ? 'Cần xem xét (Chưa kết luận)' : 'Needs Review (Unresolved)',
        desc: isVi
            ? 'Xung đột kiểu dữ liệu (ví dụ chữ vs số) hoặc khóa bị trùng/rỗng, không tự ý suy diễn.'
            : 'Data type conflict (e.g. text vs number) or duplicate/missing keys; no match is guessed.',
        bg: palette.isDark ? palette.unresolvedBg : const Color(0xFFFFFBF2),
        border: palette.isDark
            ? palette.modifiedBorder
            : const Color(0xFFF7E2B8),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DytavaFadeSlide.staggered(
          index: 0,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0E5332), Color(0xFF187246)],
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F5B38).withValues(alpha: 0.16),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.auto_awesome_mosaic_rounded,
                    color: Colors.white,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isVi ? 'MẪU QUY TẮC ĐỐI CHIẾU' : 'COMPARISON RULE PRESETS',
                        style: const TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: Color(0xFFA7F3D0),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isVi
                            ? 'Chuẩn hóa dữ liệu tự động'
                            : 'Automated Data Normalization',
                        style: const TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isVi
                            ? 'Chạm vào mẫu bên dưới để áp dụng ngay cho phiên đối chiếu.'
                            : 'Tap a preset below to apply it directly to your comparison.',
                        style: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.88),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        DytavaFadeSlide.staggered(
          index: 1,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              isVi ? 'BỘ QUY TẮC CÓ SẴN' : 'AVAILABLE PRESETS',
              style: DytavaTypography.labelSmall.copyWith(
                color: palette.primaryAccent,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ),
        for (var i = 0; i < presets.length; i++)
          DytavaFadeSlide.staggered(
            index: i + 2,
            child: DytavaPolicyCard(
              key: ValueKey('preset-card-${presets[i].id}'),
              policyId: presets[i].id,
              title: presets[i].title,
              subtitle: presets[i].subtitle,
              tags: presets[i].tags,
              active: selectedPreset == presets[i].id,
              onTap: () => _selectAndNotify(
                context,
                presets[i].id,
                presets[i].title,
              ),
            ),
          ),
        const SizedBox(height: 8),
        DytavaFadeSlide.staggered(
          index: 5,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              isVi ? 'Ý NGHĨA TRẠNG THÁI ĐỐI CHIẾU' : 'COMPARISON VERDICT GUIDE',
              style: DytavaTypography.labelSmall.copyWith(
                color: palette.primaryAccent,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ),
        DytavaFadeSlide.staggered(
          index: 6,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(18),
              border: palette.isDark
                  ? Border.all(color: palette.subtleBorder)
                  : null,
              boxShadow: [
                BoxShadow(
                  color: palette.shadowColor,
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < statusItems.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: statusItems[i].bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: statusItems[i].border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                statusItems[i].title,
                                style: TextStyle(
                                  fontFamily: DytavaTypography.primaryFont,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            statusItems[i].badge,
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          statusItems[i].desc,
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 12.5,
                            color: palette.textSecondary,
                            height: 1.38,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
