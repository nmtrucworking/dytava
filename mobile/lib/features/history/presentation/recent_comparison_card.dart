import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../l10n/app_localizations.dart';

/// Định dạng ngày giờ thống nhất cho cả màn Home và màn Xem tất cả.
String formatRecentSessionDate(DateTime date, {required bool isVietnamese}) {
  final now = DateTime.now();
  final isToday =
      date.year == now.year && date.month == now.month && date.day == now.day;
  final yesterday = now.subtract(const Duration(days: 1));
  final isYesterday =
      date.year == yesterday.year &&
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
    this.onExtend,
    this.swipeToExtend = true,
  });

  final SavedSessionSummary session;
  final VoidCallback onTap;
  final VoidCallback? onDelete;
  final Future<bool> Function()? onExtend;
  final bool swipeToExtend;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final isVi = l10n.isVietnamese;
    final titleA = session.labelA.trim().isNotEmpty
        ? session.labelA.trim()
        : (isVi ? 'Phiên đối chiếu' : 'Comparison session');
    final titleB = session.labelB.trim();
    final diffTotal = session.differentCount + session.unresolvedCount;
    final diffColor = diffTotal > 0
        ? (palette.isDark ? palette.modified : const Color(0xFF92400E))
        : (palette.isDark ? palette.added : const Color(0xFF15803D));

    final canExtend = session.canExtend(DateTime.now()) && onExtend != null;
    final card = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const _WorkbookMark(),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                gradient: palette.recentCardGradient,
                borderRadius: BorderRadius.circular(14),
                border: palette.isDark
                    ? Border.all(color: palette.addedBorder)
                    : null,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onTap,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      12,
                      8,
                      onDelete != null ? 6 : 10,
                      8,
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
                                style: TextStyle(
                                  fontFamily: DytavaTypography.primaryFont,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (titleB.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.compare_arrows_rounded,
                                      size: 12.5,
                                      color: palette.primaryAccent,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        titleB,
                                        style: TextStyle(
                                          fontFamily:
                                              DytavaTypography.primaryFont,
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
                              ],
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 12,
                                        color: palette.textSecondary,
                                      ),
                                      const SizedBox(width: 3),
                                      Flexible(
                                        child: Text(
                                          formatRecentSessionDate(
                                            session.createdAt,
                                            isVietnamese: isVi,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily:
                                                DytavaTypography.primaryFont,
                                            fontSize: 11.5,
                                            color: palette.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        diffTotal > 0
                                            ? Icons.difference_outlined
                                            : Icons
                                                  .check_circle_outline_rounded,
                                        size: 12,
                                        color: diffColor,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        '$diffTotal',
                                        style: TextStyle(
                                          fontFamily:
                                              DytavaTypography.primaryFont,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: diffColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  RecentRetentionStatus(
                                    session: session,
                                    onExtend: canExtend
                                        ? () => extendRecentWithFeedback(
                                            context,
                                            onExtend!,
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (onDelete != null) ...[
                          IconButton(
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: palette.textSecondary,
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
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: palette.textPrimary,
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
    if (!swipeToExtend || !canExtend) return card;
    return Dismissible(
      key: ValueKey('extend-${session.sessionId}'),
      direction: DismissDirection.startToEnd,
      background: const RecentExtendBackground(),
      confirmDismiss: (_) async {
        await extendRecentWithFeedback(context, onExtend!);
        return false;
      },
      child: card,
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
    final palette = context.dytavaColors;
    final isVi = l10n.isVietnamese;
    final title = (labelA != null && labelA!.trim().isNotEmpty)
        ? labelA!.trim()
        : (labelB != null && labelB!.trim().isNotEmpty
              ? labelB!.trim()
              : l10n.spreadsheetComparison);
    final amberFg = palette.isDark
        ? palette.modified
        : const Color(0xFFB45309);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.isDark
                  ? palette.modifiedBg
                  : const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.pending_actions_rounded,
              size: 18,
              color: amberFg,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: palette.isDark
                    ? palette.modifiedBg
                    : const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.modifiedBorder),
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
                                style: TextStyle(
                                  fontFamily: DytavaTypography.primaryFont,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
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
                                    Icon(
                                      Icons.compare_arrows_rounded,
                                      size: 12.5,
                                      color: amberFg,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        labelB!.trim(),
                                        style: TextStyle(
                                          fontFamily:
                                              DytavaTypography.primaryFont,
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
                              ],
                              const SizedBox(height: 3),
                              Text(
                                isVi
                                    ? 'Đang thiết lập · Chạm để tiếp tục'
                                    : 'In progress · Tap to continue',
                                style: TextStyle(
                                  fontFamily: DytavaTypography.primaryFont,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: amberFg,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: amberFg,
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
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.isDark
            ? palette.primaryContainer
            : const Color(0xFFE1F2E8),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        'X',
        style: TextStyle(
          fontFamily: DytavaTypography.primaryFont,
          fontWeight: FontWeight.w800,
          fontSize: 14.5,
          color: palette.primaryAccent,
        ),
      ),
    );
  }
}

Future<void> extendRecentWithFeedback(
  BuildContext context,
  Future<bool> Function() extend,
) async {
  final isVi = context.l10n.isVietnamese;
  try {
    final ok = await extend();
    if (!context.mounted) return;
    if (ok) {
      HapticFeedback.lightImpact();
      DytavaToast.success(
        context,
        isVi ? 'Đã giữ thêm 4 ngày' : 'Kept for 4 more days',
      );
    } else {
      DytavaToast.info(
        context,
        isVi
            ? 'Phiên đã hết hạn hoặc đã được gia hạn.'
            : 'This comparison has expired or was already extended.',
      );
    }
  } catch (_) {
    if (context.mounted) {
      DytavaToast.error(
        context,
        isVi
            ? 'Chưa thể gia hạn. Vui lòng thử lại.'
            : 'Could not extend. Please try again.',
      );
    }
  }
}

class RecentExtendBackground extends StatelessWidget {
  const RecentExtendBackground({super.key});
  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: palette.isDark
            ? palette.primaryContainer
            : const Color(0xFFE1F2E8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.update_rounded, color: palette.primaryAccent),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              context.l10n.isVietnamese
                  ? 'Giữ thêm 4 ngày'
                  : 'Keep 4 more days',
              style: TextStyle(
                color: palette.primaryAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RecentRetentionStatus extends StatelessWidget {
  const RecentRetentionStatus({
    super.key,
    required this.session,
    this.onExtend,
  });
  final SavedSessionSummary session;
  final VoidCallback? onExtend;
  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final isVi = context.l10n.isVietnamese;
    final warning = session.isExpiringSoon(DateTime.now());
    final remaining = session.expiresAt.difference(DateTime.now());
    final minutes = (remaining.inSeconds / 60).ceil().clamp(1, 360);
    final time = minutes < 60
        ? (isVi ? '$minutes phút' : '$minutes min')
        : (isVi
              ? '${(minutes / 60).ceil()} giờ'
              : '${(minutes / 60).ceil()} hr');
    final color = warning
        ? (palette.isDark ? palette.modified : const Color(0xFF92400E))
        : (palette.isDark
              ? palette.onPrimaryContainer
              : const Color(0xFF476456));
    final bgColor = warning
        ? (palette.isDark ? palette.modifiedBg : const Color(0xFFFFF3D6))
        : (palette.isDark
              ? Colors.black.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.55));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            warning
                ? (isVi ? 'Sắp xoá · còn $time' : 'Deleting soon · $time left')
                : '${session.retentionExtended ? (isVi ? "Đã gia hạn · " : "Extended · ") : ""}${isVi ? "Tự xoá" : "Auto-delete"} ${formatRecentSessionDate(session.expiresAt, isVietnamese: isVi)}',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          if (onExtend != null) ...[
            Text(
              isVi
                  ? 'Vuốt sang phải để giữ thêm'
                  : 'Swipe right to keep longer',
              style: TextStyle(fontSize: 11, color: color),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: palette.primaryAccent,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: onExtend,
              icon: const Icon(Icons.update_rounded, size: 16),
              label: Text(
                isVi ? 'Giữ thêm 4 ngày' : 'Keep 4 more days',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
