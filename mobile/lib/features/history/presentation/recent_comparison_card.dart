import 'package:flutter/material.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../l10n/app_localizations.dart';

/// Định dạng ngày giờ thống nhất cho cả màn Home và màn Xem tất cả.
String formatRecentSessionDate(DateTime date, {required bool isVietnamese}) {
  final now = DateTime.now();
  final isToday =
      date.year == now.year && date.month == now.month && date.day == now.day;
  final yesterday = now.subtract(const Duration(days: 1));
  final isYesterday = date.year == yesterday.year &&
      date.month == yesterday.month &&
      date.day == yesterday.day;

  final timeStr =
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  if (isToday) {
    return isVietnamese ? 'Hôm nay, $timeStr' : 'Today, $timeStr';
  }
  if (isYesterday) {
    return isVietnamese ? 'Hôm qua, $timeStr' : 'Yesterday, $timeStr';
  }
  if (isVietnamese) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m, $timeStr';
  }
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, $timeStr';
}

/// Định dạng kết quả sai khác thống nhất cho thẻ Đối chiếu gần đây.
String formatRecentSessionDiffLabel(
  SavedSessionSummary session, {
  required bool isVietnamese,
}) {
  final diffTotal = session.differentCount + session.unresolvedCount;
  final diffPart = diffTotal == 0
      ? (isVietnamese ? 'Không có sai khác' : 'No differences')
      : (isVietnamese
          ? '$diffTotal sai khác'
          : '$diffTotal ${diffTotal == 1 ? "difference" : "differences"}');
  if (session.totalCells > 0) {
    return '$diffPart (${session.totalCells} ${isVietnamese ? "ô" : "cells"})';
  }
  return diffPart;
}

/// Thẻ hiển thị phiên đối chiếu dùng chung giữa màn Home và màn Lịch sử (Xem tất cả),
/// đảm bảo đồng nhất tuyệt đối về tên cặp tệp, thời gian và số lượng sai khác.
class RecentComparisonCard extends StatelessWidget {
  const RecentComparisonCard({
    super.key,
    required this.session,
    required this.onTap,
    this.onDelete,
  });

  final SavedSessionSummary session;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isVi = l10n.isVietnamese;
    final titleA = session.labelA.trim().isNotEmpty
        ? session.labelA.trim()
        : (isVi ? 'Phiên đối chiếu' : 'Comparison session');
    final titleB = session.labelB.trim();
    final diffTotal = session.differentCount + session.unresolvedCount;
    final diffColor = diffTotal > 0
        ? const Color(0xFF92400E)
        : const Color(0xFF15803D);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          const _WorkbookMark(),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFF6FAF7),
                    Color(0xFFE4F2E9),
                    Color(0xFFBDE0C9),
                  ],
                  stops: [0.0, 0.55, 1.0],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onTap,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      14,
                      10,
                      onDelete != null ? 8 : 12,
                      10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                titleA,
                                style: const TextStyle(
                                  fontFamily: DytavaTypography.primaryFont,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (titleB.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.compare_arrows_rounded,
                                      size: 12.5,
                                      color: DytavaColors.primary,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        titleB,
                                        style: const TextStyle(
                                          fontFamily:
                                              DytavaTypography.primaryFont,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF334155),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.schedule_rounded,
                                    size: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    formatRecentSessionDate(
                                      session.createdAt,
                                      isVietnamese: isVi,
                                    ),
                                    style: const TextStyle(
                                      fontFamily: DytavaTypography.primaryFont,
                                      fontSize: 11.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 5),
                                    child: Text(
                                      '·',
                                      style: TextStyle(
                                        color: Color(0xFF94A3B8),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Flexible(
                                    child: Text(
                                      formatRecentSessionDiffLabel(
                                        session,
                                        isVietnamese: isVi,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily:
                                            DytavaTypography.primaryFont,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: diffColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (onDelete != null) ...[
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: Color(0xFF64748B),
                            ),
                            splashRadius: 20,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            tooltip: l10n.delete,
                            onPressed: onDelete,
                          ),
                        ],
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: Color(0xFF1E293B),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thẻ hiển thị riêng cho phiên đang chọn tệp dở dang trong bộ nhớ (chưa chạy đối chiếu),
/// tách biệt rõ ràng với các phiên đã lưu.
class InProgressComparisonCard extends StatelessWidget {
  const InProgressComparisonCard({
    super.key,
    required this.labelA,
    required this.labelB,
    required this.onTap,
  });

  final String? labelA;
  final String? labelB;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isVi = l10n.isVietnamese;
    final title = (labelA != null && labelA!.trim().isNotEmpty)
        ? labelA!.trim()
        : (labelB != null && labelB!.trim().isNotEmpty
            ? labelB!.trim()
            : l10n.spreadsheetComparison);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.pending_actions_rounded,
              size: 18,
              color: Color(0xFFB45309),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontFamily: DytavaTypography.primaryFont,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (labelA != null &&
                                  labelB != null &&
                                  labelB!.trim().isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.compare_arrows_rounded,
                                      size: 12.5,
                                      color: Color(0xFFB45309),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        labelB!.trim(),
                                        style: const TextStyle(
                                          fontFamily:
                                              DytavaTypography.primaryFont,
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
                              ],
                              const SizedBox(height: 3),
                              Text(
                                isVi
                                    ? 'Đang thiết lập · Chạm để tiếp tục'
                                    : 'In progress · Tap to continue',
                                style: const TextStyle(
                                  fontFamily: DytavaTypography.primaryFont,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: Color(0xFF92400E),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkbookMark extends StatelessWidget {
  const _WorkbookMark();

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xFFE1F2E8),
      borderRadius: BorderRadius.circular(10),
    ),
    child: const Text(
      'X',
      style: TextStyle(
        fontFamily: DytavaTypography.primaryFont,
        fontWeight: FontWeight.w800,
        fontSize: 14.5,
        color: DytavaColors.primary,
      ),
    ),
  );
}
