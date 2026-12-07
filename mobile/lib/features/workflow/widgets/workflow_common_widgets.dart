import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../l10n/app_localizations.dart';

export '../../history/presentation/session_history_view.dart';
export '../../settings/presentation/settings_and_presets_view.dart';

/// Các hàm tiện ích và thành phần giao diện dùng chung cho tầng Presentation của Workflow.
abstract final class WorkflowUiHelpers {
  static String formatEnumName(Enum value, [AppLocalizations? l10n]) {
    final loc = l10n ?? AppLocalizations.current;
    return value == MatchingMode.orderedSequence
        ? (loc.isVietnamese
              ? 'Căn chỉnh chuỗi (chèn/xóa)'
              : 'Sequence alignment (insert/delete)')
        : value.name
              .replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}')
              .toUpperCase();
  }

  static String remediationForIssue(
    WorkflowIssue issue, [
    AppLocalizations? l10n,
  ]) {
    final loc = l10n ?? AppLocalizations.current;
    final code = issue.code.toUpperCase();
    if (code.contains('KEY')) {
      return loc.isVietnamese
          ? 'Hướng xử lý: Chọn ít nhất 1 cột khóa kiểu IDENTIFIER và xác nhận chế độ ghép hàng.'
          : 'Action: Choose at least one IDENTIFIER key column and confirm row matching mode.';
    }
    if (code.contains('MAP')) {
      return loc.isVietnamese
          ? 'Hướng xử lý: Ghép ít nhất 1 cặp cột 1:1 giữa Nguồn A và Nguồn B rồi bấm xác nhận ánh xạ.'
          : 'Action: Pair at least one 1:1 column pair between Source A and Source B, then confirm mapping.';
    }
    if (code.contains('POLICY') || code.contains('RULE')) {
      return loc.isVietnamese
          ? 'Hướng xử lý: Kiểm tra kiểu dữ liệu từng cột và đánh dấu xác nhận toàn bộ policy.'
          : 'Action: Check column data types and confirm all policies.';
    }
    if (code.contains('DIRECTION')) {
      return loc.isVietnamese
          ? 'Hướng xử lý: Chọn chiều đối chiếu (A → B hoặc B → A) và đánh dấu xác nhận.'
          : 'Action: Choose comparison direction (A → B or B → A) and confirm.';
    }
    if (code.contains('OCR') || code.contains('REVIEW')) {
      return loc.isVietnamese
          ? 'Hướng xử lý: Mở màn hình Review để duyệt đầy đủ từng ô nhận dạng trước khi tiếp tục.'
          : 'Action: Open the Review screen to inspect all recognized cells before proceeding.';
    }
    if (code.contains('DUPLICATE')) {
      return loc.isVietnamese
          ? 'Hướng xử lý: Hai tệp A và B hoàn toàn giống nhau. Hãy chọn bản cập nhật khác nếu bạn muốn tìm sai khác.'
          : 'Action: File A and File B are identical. Choose a different updated file if you wish to find differences.';
    }
    return loc.isVietnamese
        ? 'Hướng xử lý: Kiểm tra lại trạng thái nguồn dữ liệu hoặc thử nạp lại nguồn hợp lệ.'
        : 'Action: Check source data status or re-import valid sources.';
  }
}

/// Thẻ chứa nội dung phân nhóm chuẩn Mobile UI Pattern của Dytava
class WorkflowSectionCard extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Border? border;
  final EdgeInsetsGeometry? margin;

  const WorkflowSectionCard({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.border,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final resolvedColor = !palette.isDark
        ? (color ?? palette.surface)
        : switch (color) {
            null || DytavaColors.white || DytavaColors.surface =>
              palette.surface,
            DytavaColors.primaryLight => palette.primaryContainer,
            DytavaColors.modifiedBg => palette.modifiedBg,
            DytavaColors.removedBg => palette.removedBg,
            _ => color!,
          };
    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 12),
      padding: padding,
      decoration: BoxDecoration(
        color: resolvedColor,
        borderRadius: BorderRadius.circular(16),
        border: border ?? Border.all(color: palette.subtleBorder, width: 1),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }
}

/// Khung thông báo ngữ cảnh sử dụng `BrandIcon` SVG
class WorkflowInfoBanner extends StatelessWidget {
  final String text;
  final String iconAsset;
  final Color? color;
  final Color? bgColor;

  const WorkflowInfoBanner({
    super.key,
    required this.text,
    this.iconAsset = DytavaIcons.info,
    this.color,
    this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final resolvedColor = !palette.isDark
        ? (color ?? DytavaColors.secondary)
        : switch (color) {
            null || DytavaColors.secondary => palette.info,
            DytavaColors.unresolved => palette.unresolved,
            DytavaColors.different => palette.different,
            _ => color!,
          };
    final resolvedBg = !palette.isDark
        ? (bgColor ?? DytavaColors.softBlue)
        : switch (bgColor) {
            null || DytavaColors.softBlue => palette.infoBg,
            DytavaColors.softAmber => palette.modifiedBg,
            DytavaColors.softRed => palette.removedBg,
            _ => bgColor!,
          };

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: resolvedBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: resolvedColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrandIcon(iconAsset, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: DytavaTypography.bodyMedium.copyWith(
                color: palette.textPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Danh sách lỗi/cảnh báo tích hợp `BrandIllustration.issue(...)` và hướng dẫn khắc phục rõ ràng
class WorkflowIssueList extends StatelessWidget {
  final Iterable<WorkflowIssue> issues;
  final bool showIllustration;

  const WorkflowIssueList({
    super.key,
    required this.issues,
    this.showIllustration = true,
  });

  @override
  Widget build(BuildContext context) {
    final issueList = issues.toList();
    if (issueList.isEmpty) return const SizedBox.shrink();
    final palette = context.dytavaColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < issueList.length; i++)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: palette.removedBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: palette.different.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showIllustration && i == 0) ...[
                  BrandIllustration.issue(issueList[i], size: 24),
                  const SizedBox(width: 8),
                ] else ...[
                  const BrandIcon(DytavaIcons.error, size: 16),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.localizedIssueMessage(
                          issueList[i].code,
                          issueList[i].message,
                        ),
                        style: DytavaTypography.bodySmall.copyWith(
                          color: palette.different,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Nhãn trạng thái nhỏ gọn
class WorkflowStatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final Color bg;
  final String? iconAsset;

  const WorkflowStatusPill({
    super.key,
    required this.label,
    required this.color,
    required this.bg,
    this.iconAsset,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconAsset != null) ...[
            BrandIcon(iconAsset!, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Huy hiệu trạng thái nạp nguồn sử dụng `DytavaIcons.forInputState`
class WorkflowInputStateBadge extends StatelessWidget {
  final InputState state;

  const WorkflowInputStateBadge({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final (label, color, bg) = switch (state) {
      InputState.unselected => (
        l10n.inputStateUnselected,
        palette.textSecondary,
        palette.background,
      ),
      InputState.selected => (
        l10n.inputStateSelected,
        palette.softPurpleFg,
        palette.softPurple,
      ),
      InputState.preflighting => (
        l10n.inputStatePreflighting,
        palette.info,
        palette.infoBg,
      ),
      InputState.parsing => (
        l10n.inputStateParsing,
        palette.info,
        palette.infoBg,
      ),
      InputState.needsReview => (
        l10n.inputStateNeedsReview,
        palette.unresolved,
        palette.modifiedBg,
      ),
      InputState.previewReady => (
        l10n.inputStateReady,
        palette.exact,
        palette.addedBg,
      ),
      InputState.failed => (
        l10n.inputStateFailed,
        palette.different,
        palette.removedBg,
      ),
      InputState.cancelled => (
        l10n.inputStateCancelled,
        palette.textMuted,
        palette.background,
      ),
    };
    return WorkflowStatusPill(
      label: label,
      color: color,
      bg: bg,
      iconAsset: DytavaIcons.forInputState(state),
    );
  }
}

/// Ô đánh dấu xác nhận chuẩn vùng chạm 48dp
class WorkflowCheckTile extends StatelessWidget {
  final String label;
  final bool checked;
  final ValueChanged<bool>? onChanged;

  const WorkflowCheckTile({
    super.key,
    required this.label,
    required this.checked,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: checked ? palette.primaryContainer : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: checked ? palette.primaryAccent : palette.border,
            width: checked ? 1.5 : 1,
          ),
        ),
        child: CheckboxListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          activeColor: DytavaColors.primary,
          title: Text(
            label,
            style: DytavaTypography.bodyMedium.copyWith(
              color: palette.textPrimary,
              fontWeight: checked ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          value: checked,
          onChanged: onChanged == null
              ? null
              : (value) => onChanged!(value ?? false),
        ),
      ),
    );
  }
}

/// Thanh tác vụ dính chân trang (Sticky Bottom Bar) cho Mobile UX
class StickyBottomBar extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double maxContentWidth;

  const StickyBottomBar({
    super.key,
    required this.child,
    this.padding,
    this.maxContentWidth = DytavaResponsive.defaultContentMaxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPad = DytavaResponsive.horizontalPadding(width);
    return Container(
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(
          top: BorderSide(color: palette.subtleBorder, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      padding:
          padding ?? EdgeInsets.fromLTRB(horizontalPad, 8, horizontalPad, 8),
      child: SafeArea(
        top: false,
        child: DytavaResponsiveContent(
          maxWidth: maxContentWidth,
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }
}

/// Bố cục màn hình Workflow với thanh nút hành động Sticky ở chân trang.
class WorkflowScreenLayout extends StatelessWidget {
  final Widget content;
  final Widget? bottomBar;
  final EdgeInsetsGeometry? contentPadding;
  final ScrollPhysics physics;
  final double maxContentWidth;

  const WorkflowScreenLayout({
    super.key,
    required this.content,
    this.bottomBar,
    this.contentPadding,
    this.physics = const ClampingScrollPhysics(),
    this.maxContentWidth = DytavaResponsive.defaultContentMaxWidth,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final hPad = DytavaResponsive.horizontalPadding(constraints.maxWidth);
        final resolvedPadding =
            contentPadding ?? EdgeInsets.fromLTRB(hPad, 8, hPad, 8);
        final constrainedContent = DytavaResponsiveContent(
          maxWidth: maxContentWidth,
          child: content,
        );
        if (constraints.hasBoundedHeight) {
          // When landscape + software keyboard or 2.0x text scaling leaves very
          // little vertical space, fold bottomBar into the scroll view so the
          // sticky bar itself can never overflow the remaining viewport height.
          if (bottomBar != null && constraints.maxHeight < 220) {
            return SingleChildScrollView(
              physics: physics,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: resolvedPadding,
                    child: constrainedContent,
                  ),
                  bottomBar!,
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: physics,
                  padding: resolvedPadding,
                  child: constrainedContent,
                ),
              ),
              ?bottomBar,
            ],
          );
        } else {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: resolvedPadding,
                child: constrainedContent,
              ),
              ?bottomBar,
            ],
          );
        }
      },
    );
  }
}

/// Nút bấm chính chiều rộng đầy đủ (tối thiểu 48×48dp)
class WorkflowPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final String? iconAsset;

  const WorkflowPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.iconAsset,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: onPressed == null
              ? null
              : () {
                  DytavaAudioFeedback.playClick();
                  onPressed!();
                },
          style: FilledButton.styleFrom(
            backgroundColor: DytavaColors.primary,
            foregroundColor: Colors.white,
            disabledBackgroundColor: palette.disabledBg,
            disabledForegroundColor: palette.disabledFg,
            minimumSize: const Size(48, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 0,
            textStyle: const TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          child: Row(
            children: [
              if (iconAsset != null) const SizedBox(width: 26),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: DytavaTypography.labelLarge.copyWith(
                    fontSize: 15,
                    color: onPressed == null
                        ? palette.disabledFg
                        : Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (iconAsset != null) ...[
                const SizedBox(width: 8),
                BrandIcon(
                  iconAsset!,
                  size: 18,
                  color: onPressed == null ? palette.disabledFg : Colors.white,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Nút bấm phụ (Secondary Action: Trở về, Quay lại, Hủy, Thao tác bổ trợ)
class WorkflowSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final String? iconAsset;
  final IconData? icon;

  const WorkflowSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.iconAsset,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: onPressed == null
              ? null
              : () {
                  DytavaAudioFeedback.playClick();
                  onPressed!();
                },
          style: OutlinedButton.styleFrom(
            backgroundColor: palette.surface,
            foregroundColor: palette.textPrimary,
            side: BorderSide(
              color: palette.subtleBorder,
              width: 1.0,
            ),
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 0,
            textStyle: const TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: palette.textPrimary),
                const SizedBox(width: 8),
              ] else if (iconAsset != null) ...[
                BrandIcon(iconAsset!, size: 18),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thanh tiến trình 4 bước Guided Mobile Workflow (`Nguồn → Cấu hình → So sánh → Kết quả`)
class DytavaGuidedStepHeader extends StatelessWidget {
  const DytavaGuidedStepHeader({super.key, required this.screen});
  final WorkflowScreen screen;
  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final step = screen == WorkflowScreen.mapping ? 1 : 2;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 1; i <= 2; i++) ...[
                if (i > 1) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= step
                          ? palette.primaryAccent
                          : palette.primaryContainer,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'ADVANCED COMPARE · STEP $step OF 2',
            style: DytavaTypography.labelSmall.copyWith(
              color: palette.primaryAccent,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}
