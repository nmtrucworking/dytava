import 'package:flutter/material.dart';

import '../dytava_colors.dart';

/// Quy chuẩn breakpoint và khoảng đệm thích ứng cho mọi kích thước màn hình mobile,
/// foldable, landscape và tablet.
abstract final class DytavaResponsive {
  /// Điện thoại rất nhỏ (iPhone SE 1st gen 320dp, compact Android < 360dp).
  static const double compactWidth = 360.0;

  /// Màn hình rộng (tablet, foldable mở rộng, điện thoại xoay ngang).
  static const double tabletWidth = 600.0;

  /// Màn hình lớn (tablet ngang, desktop/web).
  static const double expandedWidth = 840.0;

  /// Độ rộng tối đa chuẩn cho nội dung dạng danh sách / biểu mẫu trên màn hình rộng.
  static const double defaultContentMaxWidth = 680.0;

  /// Độ rộng tối đa cho nội dung bảng đối chiếu nhiều cột.
  static const double wideContentMaxWidth = 1120.0;

  static double horizontalPadding(double width) {
    if (width < 350) return 16.0;
    if (width < tabletWidth) return 20.0;
    if (width < expandedWidth) return 28.0;
    return 32.0;
  }

  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < compactWidth;

  static bool isTabletOrWider(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tabletWidth;

  static bool isLandscape(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width > size.height;
  }
}

/// Căn giữa và giới hạn chiều rộng tối đa của nội dung trên tablet / landscape
/// để thẻ và nút bấm không bị kéo giãn quá mức, trong khi vẫn lấp đầy tự nhiên trên điện thoại.
class DytavaResponsiveContent extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final AlignmentGeometry alignment;

  const DytavaResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = DytavaResponsive.defaultContentMaxWidth,
    this.alignment = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    if (!maxWidth.isFinite) return child;
    return Align(
      alignment: alignment,
      widthFactor: 1.0,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Component Thẻ Nổi (Floating Card) chuẩn Precision Workspace v3.2
/// Tối ưu không gian, phân tách lớp thị giác với viền mỏng và bóng đổ đa tầng
class DytavaFloatingCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? backgroundColor;
  final Border? border;
  final double borderRadius;
  final VoidCallback? onTap;

  const DytavaFloatingCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.backgroundColor,
    this.border,
    this.borderRadius = 18,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final resolvedBg = switch (backgroundColor) {
      null || DytavaColors.white || DytavaColors.surface => palette.surface,
      _ => backgroundColor!,
    };
    final cardContent = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: resolvedBg,
        borderRadius: BorderRadius.circular(borderRadius),
        border:
            border ?? Border.all(color: palette.subtleBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: palette.shadowColor.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: child,
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: cardContent,
      );
    }
    return cardContent;
  }
}

/// Bố cục Responsive Flex thích ứng cho 3-4 thành phần:
/// - Khi chiều rộng >= [breakpoint]: Render tất cả thành phần trên 1 dòng duy nhất.
/// - Khi chiều rộng < [breakpoint]: Render chia thành 2 hàng cân đối (2x2 hoặc tỉ lệ tối ưu).
class DytavaResponsiveGroup extends StatelessWidget {
  final List<Widget> children;
  final double breakpoint;
  final double spacing;
  final double runSpacing;

  const DytavaResponsiveGroup({
    super.key,
    required this.children,
    this.breakpoint = 400,
    this.spacing = 8,
    this.runSpacing = 8,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (children.isEmpty) return const SizedBox.shrink();

        // Nếu chỉ có 1 hoặc 2 phần tử, hoặc chiều rộng >= breakpoint: Render trên 1 dòng
        if (children.length <= 2 || constraints.maxWidth >= breakpoint) {
          return Row(
            children: [
              for (int i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(width: spacing),
                Expanded(child: children[i]),
              ],
            ],
          );
        }

        // Trường hợp 3 thành phần trên màn hình hẹp: Hàng 1 (1 phần tử chính full width), Hàng 2 (2 phần tử chia đôi)
        if (children.length == 3) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              children[0],
              SizedBox(height: runSpacing),
              Row(
                children: [
                  Expanded(child: children[1]),
                  SizedBox(width: spacing),
                  Expanded(child: children[2]),
                ],
              ),
            ],
          );
        }

        // Trường hợp 4 thành phần trên màn hình hẹp: Lưới 2x2 cân đối
        if (children.length == 4) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: children[0]),
                  SizedBox(width: spacing),
                  Expanded(child: children[1]),
                ],
              ),
              SizedBox(height: runSpacing),
              Row(
                children: [
                  Expanded(child: children[2]),
                  SizedBox(width: spacing),
                  Expanded(child: children[3]),
                ],
              ),
            ],
          );
        }

        // Fallback Wrap linh hoạt cho các trường hợp khác
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: children,
        );
      },
    );
  }
}
