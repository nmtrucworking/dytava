import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/material.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../l10n/app_localizations.dart';
import '../../workflow/widgets/workflow_common_widgets.dart';

Widget buildSettingsCircleIconBadge(IconData icon, {BuildContext? context}) {
  return Builder(
    builder: (ctx) {
      final palette = (context ?? ctx).dytavaColors;
      return Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: palette.primaryContainer,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: palette.shadowColor,
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 19,
          color: palette.isDark
              ? palette.primaryAccent
              : const Color(0xFF166534),
        ),
      );
    },
  );
}

Future<void> showCompareModeBottomSheet({
  required BuildContext context,
  required WorkflowController flow,
  required VoidCallback onSaved,
}) async {
  final l10n = context.l10n;
  var selectedMode = flow.config.mode;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.dytavaColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, updateSheet) {
        final palette = context.dytavaColors;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.compareModeSetting,
                  style: DytavaTypography.displayMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.isVietnamese
                      ? 'Chọn phương thức ghép cặp hàng mặc định khi đối chiếu hai bảng tính.'
                      : 'Choose the default row matching mode when comparing two spreadsheets.',
                  style: DytavaTypography.bodyMediumOf(context),
                ),
                const SizedBox(height: 16),
                for (final option in [
                  (
                    MatchingMode.positional,
                    '${l10n.quickBadge} (${l10n.byPosition})',
                    l10n.compareModeDesc,
                  ),
                  (
                    MatchingMode.key,
                    l10n.byKeyColumn,
                    l10n.isVietnamese
                        ? 'Khớp bản ghi qua cột khóa định danh (ID, Mã, SKU).'
                        : 'Match records using primary key columns (ID, Code, SKU).',
                  ),
                  (
                    MatchingMode.orderedSequence,
                    l10n.sequenceAlignment,
                    l10n.isVietnamese
                        ? 'Căn chỉnh chuỗi tuần tự LCS để nhận diện hàng chèn/xóa.'
                        : 'Align ordered sequences (LCS) to detect inserted/deleted rows.',
                  ),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: selectedMode == option.$1
                          ? palette.primaryContainer
                          : palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () =>
                            updateSheet(() => selectedMode = option.$1),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selectedMode == option.$1
                                  ? palette.primaryAccent
                                  : palette.border,
                              width: selectedMode == option.$1 ? 1.5 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      option.$2,
                                      style: TextStyle(
                                        fontFamily:
                                            DytavaTypography.primaryFont,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: selectedMode == option.$1
                                            ? palette.onPrimaryContainer
                                            : palette.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      option.$3,
                                      style: TextStyle(
                                        fontFamily:
                                            DytavaTypography.primaryFont,
                                        fontSize: 12,
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (selectedMode == option.$1)
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: palette.primaryAccent,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                WorkflowPrimaryButton(
                  label: l10n.saveSettings,
                  onPressed: () {
                    flow.configure(
                      flow.config.copyWith(
                        mode: selectedMode,
                        modeConfirmed: true,
                      ),
                    );
                    Navigator.pop(sheetContext);
                    onSaved();
                  },
                ),
                TextButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showLocalStorageBottomSheet({
  required BuildContext context,
  required WorkflowController flow,
  required int Function() getStorageBytes,
  required int Function() getActiveMemoryBytes,
  required int Function() getSavedSessionCount,
  required Future<void> Function() onRefreshStorageInfo,
}) async {
  final l10n = context.l10n;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.dytavaColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, updateSheet) {
        final palette = sheetContext.dytavaColors;
        final storageBytes = getStorageBytes();
        final activeMemoryBytes = getActiveMemoryBytes();
        final savedSessionCount = getSavedSessionCount();
        final hasActiveInMemory =
            activeMemoryBytes > 0 ||
            SourceSide.values.any((s) => flow.slot(s).artifact != null);
        final hasPersistentData = storageBytes > 0 || savedSessionCount > 0;
        final hasAnyData = hasPersistentData || hasActiveInMemory;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.isVietnamese ? 'Lưu trữ & dữ liệu' : 'Storage & data',
                  style: DytavaTypography.displayMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.localStorageDesc,
                  style: DytavaTypography.bodyMediumOf(sheetContext),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.subtleBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.isVietnamese
                                      ? 'Lưu trữ bền vững (Persistent storage)'
                                      : 'Persistent storage',
                                  style: TextStyle(
                                    fontFamily: DytavaTypography.primaryFont,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l10n.isVietnamese
                                      ? 'Các phiên đối chiếu và báo cáo đã lưu'
                                      : 'Saved comparisons and reports',
                                  style: TextStyle(
                                    fontFamily: DytavaTypography.primaryFont,
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            WorkflowController.formatStorageBytes(storageBytes),
                            key: const ValueKey(
                              'storage-sheet-persistent-bytes',
                            ),
                            style: TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: palette.primaryAccent,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              l10n.isVietnamese
                                  ? 'Dung lượng đang dùng'
                                  : 'Used storage',
                              style: DytavaTypography.bodyMediumOf(
                                sheetContext,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            WorkflowController.formatStorageBytes(storageBytes),
                            style: TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              l10n.isVietnamese
                                  ? 'Phiên đối chiếu đã lưu'
                                  : 'Saved comparisons',
                              style: DytavaTypography.bodyMediumOf(
                                sheetContext,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '$savedSessionCount',
                            style: TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: palette.surfaceMuted,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.isVietnamese
                                  ? 'Bộ nhớ phiên hiện tại (Active session memory)'
                                  : 'Active session memory',
                              style: TextStyle(
                                fontFamily: DytavaTypography.primaryFont,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.isVietnamese
                                  ? 'Dữ liệu làm việc tạm thời (RAM) · Ước tính'
                                  : 'Temporary working data · Estimated',
                              style: TextStyle(
                                fontFamily: DytavaTypography.primaryFont,
                                fontSize: 12,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        WorkflowController.formatStorageBytes(
                          activeMemoryBytes,
                        ),
                        key: const ValueKey('storage-sheet-active-ram-bytes'),
                        style: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Material(
                  color: palette.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: palette.subtleBorder),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(
                            left: 2,
                            top: 4,
                            bottom: 4,
                          ),
                          child: Text(
                            l10n.isVietnamese
                                ? 'Chính sách lưu giữ dữ liệu (Data retention)'
                                : 'Data retention',
                            style: TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        SwitchListTile.adaptive(
                          key: const ValueKey('storage-auto-save-toggle'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeTrackColor: DytavaColors.primary,
                          title: Text(
                            l10n.isVietnamese
                                ? 'Tự động lưu lịch sử đối chiếu'
                                : 'Auto-save comparison history',
                            style: TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            l10n.isVietnamese
                                ? 'Tự xoá sau 7 ngày. Cảnh báo trước 6 giờ; vuốt sang phải để giữ thêm 4 ngày.'
                                : 'Auto-delete after 7 days. A 6-hour warning lets you swipe right to keep for 4 more days.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: palette.textSecondary,
                            ),
                          ),
                          value: flow.autoSaveHistory,
                          onChanged: (val) {
                            flow.setAutoSaveHistory(val);
                            updateSheet(() {});
                          },
                        ),
                        SwitchListTile.adaptive(
                          key: const ValueKey('storage-persist-raw-toggle'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeTrackColor: DytavaColors.primary,
                          title: Text(
                            l10n.isVietnamese
                                ? 'Lưu giá trị ô gốc trong SQLite'
                                : 'Store raw cell values in SQLite',
                            style: TextStyle(
                              fontFamily: DytavaTypography.primaryFont,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            l10n.isVietnamese
                                ? 'Mặc định tắt để bảo mật (chỉ lưu thống kê & vị trí). Bật nếu muốn lưu giá trị ô cho lịch sử.'
                                : 'Off by default for privacy (summary & locations only). Turn on to retain full cell values.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: palette.textSecondary,
                            ),
                          ),
                          value: flow.persistRawCellValues,
                          onChanged: (val) {
                            flow.setPersistRawCellValues(val);
                            updateSheet(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  key: const ValueKey('settings-clear-local-storage-button'),
                  onPressed: hasAnyData
                      ? () async {
                          await flow.clearAllSavedSessions(
                            keepDeletionNote: false,
                          );
                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                          }
                          await onRefreshStorageInfo();
                          if (context.mounted) {
                            DytavaToast.success(
                              context,
                              l10n.isVietnamese
                                  ? 'Đã xóa toàn bộ dữ liệu lịch sử lưu trữ cục bộ.'
                                  : 'Cleared all saved local comparison history.',
                              title: l10n.localStorageSetting,
                            );
                          }
                        }
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: palette.disabledBg,
                    disabledForegroundColor: palette.disabledFg,
                    minimumSize: const Size(48, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                  label: Text(
                    l10n.isVietnamese
                        ? 'Xóa dữ liệu đã lưu'
                        : 'Clear saved data',
                    style: const TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text(l10n.close),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showPrivacyBottomSheet(BuildContext context) async {
  final l10n = context.l10n;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.dytavaColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      final palette = sheetContext.dytavaColors;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  buildSettingsCircleIconBadge(
                    Icons.verified_user_outlined,
                    context: sheetContext,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.privacySetting,
                      style: DytavaTypography.displayMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(l10n.privacyDesc, style: DytavaTypography.bodyLarge),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.addedBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.isVietnamese
                          ? '• Xử lý 100% trên thiết bị (On-device): Bảng tính và ảnh chụp OCR được phân tích trực tiếp trong bộ nhớ cục bộ, không tải lên máy chủ đám mây.'
                          : '• 100% On-device processing: Spreadsheets and OCR images are analyzed directly on your device without cloud uploads.',
                      style: DytavaTypography.bodyMedium.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.isVietnamese
                          ? '• Kiểm soát dữ liệu lưu trữ: Lịch sử phiên đối chiếu lưu trong SQLite cục bộ và có thể xóa bất cứ lúc nào tại mục Lưu trữ cục bộ.'
                          : '• Full storage control: Comparison history is stored in local SQLite and can be cleared anytime in Local storage.',
                      style: DytavaTypography.bodyMedium.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.isVietnamese
                          ? '• Chia sẻ chủ động: Báo cáo CSV/JSON chỉ được xuất và lưu khi bạn chủ động chọn vị trí trên thiết bị.'
                          : '• Explicit sharing only: CSV/JSON reports are only saved when you explicitly choose a destination on your device.',
                      style: DytavaTypography.bodyMedium.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              WorkflowPrimaryButton(
                label: l10n.done,
                onPressed: () => Navigator.pop(sheetContext),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showHelpSupportBottomSheet({
  required BuildContext context,
  required VoidCallback onOpenPresets,
}) async {
  final l10n = context.l10n;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.dytavaColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      final palette = sheetContext.dytavaColors;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  buildSettingsCircleIconBadge(
                    Icons.help_outline_rounded,
                    context: sheetContext,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.helpAndSupport,
                      style: DytavaTypography.displayMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.isVietnamese
                    ? 'Hướng dẫn nhanh quy trình đối chiếu bảng tính chính xác với Dytava:'
                    : 'Quick guide to spreadsheet comparison with Dytava:',
                style: DytavaTypography.bodyLarge,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.subtleBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.isVietnamese
                          ? '1. Chọn Tệp gốc (A) và Tệp cập nhật (B) định dạng XLSX, CSV, TSV, JSON hoặc quét bảng qua OCR.'
                          : '1. Select Original File (A) and Updated File (B) in XLSX, CSV, TSV, JSON, or scan a table via OCR.',
                      style: DytavaTypography.bodyMediumOf(sheetContext),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.isVietnamese
                          ? '2. Tùy chỉnh Cài đặt so khớp (Tự động khớp, theo Cột khóa ID, hoặc Khớp tuần tự).'
                          : '2. Customize Matching settings (Auto match, By key column, or Sequence alignment).',
                      style: DytavaTypography.bodyMediumOf(sheetContext),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.isVietnamese
                          ? '3. Xem kết quả theo danh sách thẻ sai khác hoặc bảng đối chiếu song song và xuất báo cáo CSV/JSON.'
                          : '3. Inspect differences in card list or side-by-side table view and export CSV/JSON reports.',
                      style: DytavaTypography.bodyMediumOf(sheetContext),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              WorkflowSecondaryButton(
                label: l10n.rulePresetsSetting,
                icon: Icons.tune_rounded,
                onPressed: () {
                  Navigator.pop(sheetContext);
                  onOpenPresets();
                },
              ),
              WorkflowPrimaryButton(
                label: l10n.done,
                onPressed: () => Navigator.pop(sheetContext),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showComparisonRulesBottomSheet({
  required BuildContext context,
  required WorkflowController flow,
}) async {
  final l10n = context.l10n;
  var policy = flow.config.webPolicy;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.dytavaColors.surface,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final palette = context.dytavaColors;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.isVietnamese
                      ? 'Cài đặt đối chiếu'
                      : 'Comparison settings',
                  style: DytavaTypography.displayMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.chooseWhatCounts,
                  style: DytavaTypography.bodyMediumOf(context),
                ),
                const SizedBox(height: 24),
                Material(
                  color: palette.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: palette.subtleBorder),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(
                          l10n.ignoreCase,
                          style: DytavaTypography.titleSmall,
                        ),
                        subtitle: Text(
                          l10n.isVietnamese
                              ? 'Coi “Excel” và “excel” là bằng nhau.'
                              : 'Treat “Excel” and “excel” as equal.',
                          style: DytavaTypography.bodySmallOf(context),
                        ),
                        value: !policy.caseSensitiveText,
                        onChanged: (v) => update(
                          () => policy = WebComparisonPolicy(
                            trimText: policy.trimText,
                            caseSensitiveText: !v,
                            preserveLeadingZeros: policy.preserveLeadingZeros,
                            caseSensitiveIdentifier:
                                policy.caseSensitiveIdentifier,
                            distinctNullZero: policy.distinctNullZero,
                            treatOrdinalAsMetadata:
                                policy.treatOrdinalAsMetadata,
                          ),
                        ),
                      ),
                      const Divider(indent: 16, endIndent: 16, height: 1),
                      SwitchListTile(
                        title: Text(
                          l10n.ignoreWhitespace,
                          style: DytavaTypography.titleSmall,
                        ),
                        subtitle: Text(
                          l10n.isVietnamese
                              ? 'Bỏ qua khoảng trắng xung quanh văn bản.'
                              : 'Ignore spaces around text.',
                          style: DytavaTypography.bodySmallOf(context),
                        ),
                        value: policy.trimText,
                        onChanged: (v) => update(
                          () => policy = WebComparisonPolicy(
                            trimText: v,
                            caseSensitiveText: policy.caseSensitiveText,
                            preserveLeadingZeros: policy.preserveLeadingZeros,
                            caseSensitiveIdentifier:
                                policy.caseSensitiveIdentifier,
                            distinctNullZero: policy.distinctNullZero,
                            treatOrdinalAsMetadata:
                                policy.treatOrdinalAsMetadata,
                          ),
                        ),
                      ),
                      const Divider(indent: 16, endIndent: 16, height: 1),
                      SwitchListTile(
                        title: Text(
                          l10n.isVietnamese
                              ? 'Giữ số 0 ở đầu'
                              : 'Preserve leading zeros',
                          style: DytavaTypography.titleSmall,
                        ),
                        subtitle: Text(
                          l10n.isVietnamese
                              ? 'Phân biệt rõ “001” với “1”.'
                              : 'Keep “001” distinct from “1”.',
                          style: DytavaTypography.bodySmallOf(context),
                        ),
                        value: policy.preserveLeadingZeros,
                        onChanged: (v) => update(
                          () => policy = WebComparisonPolicy(
                            trimText: policy.trimText,
                            caseSensitiveText: policy.caseSensitiveText,
                            preserveLeadingZeros: v,
                            caseSensitiveIdentifier:
                                policy.caseSensitiveIdentifier,
                            distinctNullZero: policy.distinctNullZero,
                            treatOrdinalAsMetadata:
                                policy.treatOrdinalAsMetadata,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.isVietnamese
                      ? 'Các quy tắc này áp dụng cho phiên hiện tại.'
                      : 'These rules apply to the current session.',
                  style: DytavaTypography.bodySmallOf(context),
                  textAlign: TextAlign.center,
                ),
                WorkflowPrimaryButton(
                  label: l10n.saveSettings,
                  onPressed: () {
                    flow.configure(flow.config.copyWith(webPolicy: policy));
                    Navigator.pop(context);
                  },
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
