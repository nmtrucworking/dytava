import 'package:flutter/material.dart';

/// Bảng màu chính thức của thương hiệu DYTAVA — Precision Workspace (Figma 2026 Baseline)
/// 7 màu chủ đạo chuẩn Figma (Light) & hệ màu đối ứng chuẩn Precision Dark Mode:
/// 1. Primary: #107C41 (CTA, nút chính, tiến trình)
/// 2. Primary Dark: #185C37 (Splash screen, header, dark hero card)
/// 3. Primary Light: #E7F3EB (Nền nhấn nhẹ, badges, pills, progress track)
/// 4. Background: #F5F8F6 (Light) / #0F1A1C (Dark Graphite)
/// 5. Surface: #FFFFFF (Light) / #172325 (Dark Graphite-800)
/// 6. Text Primary: #1F2937 (Light) / #F2F6F4 (Dark)
/// 7. Text Secondary: #586761 (Light) / #9EB0A8 (Dark)
class DytavaColors {
  DytavaColors._();

  // --- Official Figma 2026 Core Brand Palette (Light Baseline) ---
  static const Color primary = Color(
    0xFF107C41,
  ); // Excel Forest Green - CTA, nút chính, tiến trình
  static const Color primaryDark = Color(
    0xFF185C37,
  ); // Forest Green Dark - Splash, header, hero card
  static const Color primaryLight = Color(
    0xFFE7F3EB,
  ); // Soft Mint - Nền nhấn nhẹ, pills, badge
  static const Color background = Color(0xFFF5F8F6); // Nền ứng dụng thanh nhã
  static const Color surface = Color(
    0xFFFFFFFF,
  ); // Card, bottom sheet, elevated surface
  static const Color textPrimary = Color(
    0xFF1F2937,
  ); // Slate charcoal - Nội dung chính
  static const Color textSecondary = Color(
    0xFF586761,
  ); // Muted sage slate - Mô tả phụ

  // --- Official Precision Dark Mode Palette ---
  static const Color darkPrimary = Color(0xFF1E9E57);
  static const Color darkPrimaryAccent = Color(0xFF34D399);
  static const Color darkPrimaryContainer = Color(0xFF153224);
  static const Color darkBackground = Color(0xFF0F1A1C);
  static const Color darkSurface = Color(0xFF172325);
  static const Color darkSurfaceElevated = Color(0xFF1F2E31);
  static const Color darkSurfaceMuted = Color(0xFF131E20);
  static const Color darkTextPrimary = Color(0xFFF2F6F4);
  static const Color darkTextSecondary = Color(0xFF9EB0A8);
  static const Color darkTextMuted = Color(0xFF71837B);
  static const Color darkBorder = Color(0xFF29393B);
  static const Color darkSubtleBorder = Color(0xFF233234);
  static const Color darkRailLine = Color(0xFF334649);

  // --- Status & Semantic Colors (Figma Precision Support) ---
  // Vàng cho Modified, xanh cho Added, đỏ cho Removed, xám cho Same
  static const Color modified = Color(0xFF855916); // Dark Amber text & border
  static const Color modifiedBg = Color(0xFFFFF4DD); // Soft Amber background
  static const Color modifiedTint = Color(
    0xFFFFFBEB,
  ); // Card container warm tint
  static const Color added = Color(0xFF107C41); // Primary green for Added
  static const Color addedBg = Color(
    0xFFE7F3EB,
  ); // Soft Mint background for Added
  static const Color removed = Color(0xFFA74238); // Crimson Red for Removed
  static const Color removedBg = Color(
    0xFFFCECE8,
  ); // Soft Red background for Removed
  static const Color same = Color(0xFF9CA3AF); // Neutral gray
  static const Color sameBg = Color(0xFFF3F4F6); // Neutral gray background

  // Dark Mode Status & Semantic Colors
  static const Color darkModified = Color(0xFFFBBF24);
  static const Color darkModifiedBg = Color(0xFF332711);
  static const Color darkModifiedTint = Color(0xFF282012);
  static const Color darkAdded = Color(0xFF4ADE80);
  static const Color darkAddedBg = Color(0xFF132F21);
  static const Color darkRemoved = Color(0xFFF87171);
  static const Color darkRemovedBg = Color(0xFF361A1A);
  static const Color darkSame = Color(0xFF94A3B8);
  static const Color darkSameBg = Color(0xFF1E292B);

  // Hairline & border
  static const Color subtleBorder = Color(
    0xFFDCE3DC,
  ); // Viền hairline mỏng phân tách
  static const Color border = Color(0xFFDCE3DC);
  static const Color railLine = Color(0xFFCBD5E1);

  // On-color tokens
  static const Color onPrimary = Color(
    0xFFFFFFFF,
  ); // Chữ trên nền nút Primary là Trắng
  static const Color onPrimaryDark = Color(0xFFFFFFFF);
  static const Color onSurface = textPrimary; // #1F2937

  // Shared semantic aliases use the current Dytava palette.
  static const Color limePrimary = Color(0xFFE7F3EB);
  static const Color lime600 = Color(0xFF107C41);
  static const Color offWhite = Color(0xFFF5F8F6);
  static const Color warmSurface = Color(0xFFE7F3EB);
  static const Color graphite = Color(0xFF1F2937);
  static const Color graphite800 = Color(0xFF185C37);
  static const Color graphiteBorder = Color(0xFF2A3136);
  static const Color differenceCoral = Color(0xFFA74238);
  static const Color precisionNeutral = Color(0xFF607276);
  static const Color sourceBlue = Color(0xFF38BDF8);
  static const Color excelGreen = Color(0xFF107C41);
  static const Color signalLime = limePrimary;
  static const Color warmWhite = offWhite;
  static const Color warmCanvas = offWhite;
  static const Color graphiteSurface = graphite800;
  static const Color white = Color(0xFFFFFFFF);
  static const Color secondary = primaryDark;
  static const Color purple = Color(0xFF8B5CF6);
  static const Color cyan = Color(0xFF06B6D4);
  static const Color green = Color(0xFF107C41);
  static const Color amber = Color(0xFFF59E0B);
  static const Color red = Color(0xFFEF4444);
  static const Color textMuted = Color(0xFF9AA5A7);
  static const Color darkNavy = graphite;
  static const Color dark = graphite;

  // Soft Surface Pastels (Light)
  static const Color softBlue = Color(0xFFF0F9FF);
  static const Color softPurple = Color(0xFFF5F3FF);
  static const Color softCyan = Color(0xFFECFEFF);
  static const Color softGreen = primaryLight;
  static const Color softAmber = modifiedBg;
  static const Color softRed = removedBg;

  // Soft Surface Pastels (Dark)
  static const Color darkSoftBlue = Color(0xFF132836);
  static const Color darkSoftBlueFg = Color(0xFF7DD3FC);
  static const Color darkSoftPurple = Color(0xFF251D3A);
  static const Color darkSoftPurpleFg = Color(0xFFC4B5FD);
  static const Color darkSoftCyan = Color(0xFF122C31);
  static const Color darkSoftGreen = darkAddedBg;
  static const Color darkSoftAmber = darkModifiedBg;
  static const Color darkSoftRed = darkRemovedBg;

  // 4 Trạng thái so sánh dữ liệu (Comparison States - Light)
  static const Color exact = Color(0xFF107C41);
  static const Color equivalent = Color(0xFF107C41);
  static const Color different = Color(0xFFA74238);
  static const Color unresolved = Color(0xFFF59E0B);
  static const Color exactBg = Color(0xFFECFDF5);
  static const Color equivalentBg = Color(0xFFF4FDE8);
  static const Color differentBg = Color(0xFFFEF2F2);
  static const Color unresolvedBg = Color(0xFFFFFBEB);

  // 4 Trạng thái so sánh dữ liệu (Comparison States - Dark)
  static const Color darkExact = Color(0xFF34D399);
  static const Color darkEquivalent = Color(0xFF86EFAC);
  static const Color darkDifferent = Color(0xFFF87171);
  static const Color darkUnresolved = Color(0xFFFBBF24);
  static const Color darkExactBg = Color(0xFF122D21);
  static const Color darkEquivalentBg = Color(0xFF182E1B);
  static const Color darkDifferentBg = Color(0xFF351B1B);
  static const Color darkUnresolvedBg = Color(0xFF322611);

  // Gradients
  static const LinearGradient brandGreenGradient = LinearGradient(
    colors: [primary, primaryDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient brandBlueGradient = LinearGradient(
    colors: [primary, Color(0xFF2E8540)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient logoSheetGradient = LinearGradient(
    colors: [primaryLight, primary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient purpleGradient = LinearGradient(
    colors: [Color(0xFFBAE6FD), sourceBlue],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Bảng màu ngữ nghĩa động theo `ThemeData` (Light / Dark) chuẩn Material 3 `ThemeExtension`.
@immutable
class DytavaPalette extends ThemeExtension<DytavaPalette> {
  const DytavaPalette({
    required this.isDark,
    required this.primary,
    required this.primaryAccent,
    required this.primaryStrong,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceMuted,
    required this.warmSurface,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
    required this.subtleBorder,
    required this.railLine,
    required this.modified,
    required this.modifiedBg,
    required this.modifiedBorder,
    required this.added,
    required this.addedBg,
    required this.addedBorder,
    required this.removed,
    required this.removedBg,
    required this.removedBorder,
    required this.same,
    required this.sameBg,
    required this.exact,
    required this.exactBg,
    required this.equivalent,
    required this.equivalentBg,
    required this.different,
    required this.differentBg,
    required this.unresolved,
    required this.unresolvedBg,
    required this.info,
    required this.infoBg,
    required this.infoBorder,
    required this.softPurple,
    required this.softPurpleFg,
    required this.danger,
    required this.dangerBg,
    required this.disabledBg,
    required this.disabledFg,
    required this.shadowColor,
  });

  final bool isDark;
  final Color primary;
  final Color primaryAccent;
  final Color primaryStrong;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceMuted;
  final Color warmSurface;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color border;
  final Color subtleBorder;
  final Color railLine;

  final Color modified;
  final Color modifiedBg;
  final Color modifiedBorder;
  final Color added;
  final Color addedBg;
  final Color addedBorder;
  final Color removed;
  final Color removedBg;
  final Color removedBorder;
  final Color same;
  final Color sameBg;

  final Color exact;
  final Color exactBg;
  final Color equivalent;
  final Color equivalentBg;
  final Color different;
  final Color differentBg;
  final Color unresolved;
  final Color unresolvedBg;

  final Color info;
  final Color infoBg;
  final Color infoBorder;
  final Color softPurple;
  final Color softPurpleFg;
  final Color danger;
  final Color dangerBg;
  final Color disabledBg;
  final Color disabledFg;
  final Color shadowColor;

  static const DytavaPalette light = DytavaPalette(
    isDark: false,
    primary: DytavaColors.primary,
    primaryAccent: DytavaColors.primary,
    primaryStrong: DytavaColors.primaryDark,
    primaryContainer: DytavaColors.primaryLight,
    onPrimaryContainer: DytavaColors.primaryDark,
    background: DytavaColors.background,
    surface: DytavaColors.surface,
    surfaceElevated: DytavaColors.surface,
    surfaceMuted: Color(0xFFF8FAF9),
    warmSurface: DytavaColors.warmSurface,
    textPrimary: DytavaColors.textPrimary,
    textSecondary: DytavaColors.textSecondary,
    textMuted: DytavaColors.textMuted,
    border: DytavaColors.border,
    subtleBorder: DytavaColors.subtleBorder,
    railLine: DytavaColors.railLine,
    modified: DytavaColors.modified,
    modifiedBg: DytavaColors.modifiedBg,
    modifiedBorder: Color(0xFFFDE68A),
    added: Color(0xFF15803D),
    addedBg: DytavaColors.addedBg,
    addedBorder: Color(0xFFBBF7D0),
    removed: DytavaColors.removed,
    removedBg: DytavaColors.removedBg,
    removedBorder: Color(0xFFFECACA),
    same: Color(0xFF64748B),
    sameBg: DytavaColors.sameBg,
    exact: DytavaColors.exact,
    exactBg: DytavaColors.exactBg,
    equivalent: DytavaColors.equivalent,
    equivalentBg: DytavaColors.equivalentBg,
    different: DytavaColors.different,
    differentBg: DytavaColors.differentBg,
    unresolved: DytavaColors.unresolved,
    unresolvedBg: DytavaColors.unresolvedBg,
    info: Color(0xFF0369A1),
    infoBg: DytavaColors.softBlue,
    infoBorder: Color(0xFFBAE6FD),
    softPurple: DytavaColors.softPurple,
    softPurpleFg: DytavaColors.purple,
    danger: Color(0xFFDC2626),
    dangerBg: Color(0xFFFEE2E2),
    disabledBg: Color(0xFFE2E8F0),
    disabledFg: Color(0xFF64748B),
    shadowColor: Color(0x0A000000),
  );

  static const DytavaPalette dark = DytavaPalette(
    isDark: true,
    primary: DytavaColors.primary,
    primaryAccent: DytavaColors.darkPrimaryAccent,
    primaryStrong: Color(0xFF6EE7B7),
    primaryContainer: DytavaColors.darkPrimaryContainer,
    onPrimaryContainer: Color(0xFFA7F3D0),
    background: DytavaColors.darkBackground,
    surface: DytavaColors.darkSurface,
    surfaceElevated: DytavaColors.darkSurfaceElevated,
    surfaceMuted: DytavaColors.darkSurfaceMuted,
    warmSurface: Color(0xFF152422),
    textPrimary: DytavaColors.darkTextPrimary,
    textSecondary: DytavaColors.darkTextSecondary,
    textMuted: DytavaColors.darkTextMuted,
    border: DytavaColors.darkBorder,
    subtleBorder: DytavaColors.darkSubtleBorder,
    railLine: DytavaColors.darkRailLine,
    modified: DytavaColors.darkModified,
    modifiedBg: DytavaColors.darkModifiedBg,
    modifiedBorder: Color(0xFF6B4E16),
    added: DytavaColors.darkAdded,
    addedBg: DytavaColors.darkAddedBg,
    addedBorder: Color(0xFF1E5638),
    removed: DytavaColors.darkRemoved,
    removedBg: DytavaColors.darkRemovedBg,
    removedBorder: Color(0xFF6E2828),
    same: DytavaColors.darkSame,
    sameBg: DytavaColors.darkSameBg,
    exact: DytavaColors.darkExact,
    exactBg: DytavaColors.darkExactBg,
    equivalent: DytavaColors.darkEquivalent,
    equivalentBg: DytavaColors.darkEquivalentBg,
    different: DytavaColors.darkDifferent,
    differentBg: DytavaColors.darkDifferentBg,
    unresolved: DytavaColors.darkUnresolved,
    unresolvedBg: DytavaColors.darkUnresolvedBg,
    info: DytavaColors.darkSoftBlueFg,
    infoBg: DytavaColors.darkSoftBlue,
    infoBorder: Color(0xFF1E4963),
    softPurple: DytavaColors.darkSoftPurple,
    softPurpleFg: DytavaColors.darkSoftPurpleFg,
    danger: Color(0xFFF87171),
    dangerBg: Color(0xFF3B1A1A),
    disabledBg: Color(0xFF223032),
    disabledFg: Color(0xFF687A73),
    shadowColor: Color(0x44000000),
  );

  LinearGradient get recentCardGradient => isDark
      ? const LinearGradient(
          colors: [Color(0xFF172425), Color(0xFF182C26), Color(0xFF1B3A2C)],
          stops: [0.0, 0.58, 1.0],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        )
      : const LinearGradient(
          colors: [Color(0xFFF6FAF7), Color(0xFFE4F2E9), Color(0xFFBDE0C9)],
          stops: [0.0, 0.55, 1.0],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        );

  LinearGradient get sourceCardGradient => isDark
      ? const LinearGradient(
          colors: [Color(0xFF172325), Color(0xFF172B24), Color(0xFF1A372B)],
          stops: [0.0, 0.58, 1.0],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        )
      : const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFEBF6EF), Color(0xFFCDE7D7)],
          stops: [0.0, 0.55, 1.0],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        );

  LinearGradient get metricCardGradient => isDark
      ? const LinearGradient(
          colors: [Color(0xFF182527), Color(0xFF152223)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
      : const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFF7FBF8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );

  LinearGradient get activePolicyGradient => isDark
      ? const LinearGradient(
          colors: [Color(0xFF182825), Color(0xFF153224)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
      : const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFEDF7F0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );

  LinearGradient get popoverGlassGradient => isDark
      ? LinearGradient(
          colors: [
            const Color(0xFF1A2D28).withValues(alpha: 0.92),
            const Color(0xFF132320).withValues(alpha: 0.90),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        )
      : LinearGradient(
          colors: [
            const Color(0xFFEAF5EE).withValues(alpha: 0.88),
            const Color(0xFFDDF0E4).withValues(alpha: 0.82),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        );

  @override
  DytavaPalette copyWith({
    bool? isDark,
    Color? primary,
    Color? primaryAccent,
    Color? primaryStrong,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceMuted,
    Color? warmSurface,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? border,
    Color? subtleBorder,
    Color? railLine,
    Color? modified,
    Color? modifiedBg,
    Color? modifiedBorder,
    Color? added,
    Color? addedBg,
    Color? addedBorder,
    Color? removed,
    Color? removedBg,
    Color? removedBorder,
    Color? same,
    Color? sameBg,
    Color? exact,
    Color? exactBg,
    Color? equivalent,
    Color? equivalentBg,
    Color? different,
    Color? differentBg,
    Color? unresolved,
    Color? unresolvedBg,
    Color? info,
    Color? infoBg,
    Color? infoBorder,
    Color? softPurple,
    Color? softPurpleFg,
    Color? danger,
    Color? dangerBg,
    Color? disabledBg,
    Color? disabledFg,
    Color? shadowColor,
  }) {
    return DytavaPalette(
      isDark: isDark ?? this.isDark,
      primary: primary ?? this.primary,
      primaryAccent: primaryAccent ?? this.primaryAccent,
      primaryStrong: primaryStrong ?? this.primaryStrong,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      warmSurface: warmSurface ?? this.warmSurface,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      subtleBorder: subtleBorder ?? this.subtleBorder,
      railLine: railLine ?? this.railLine,
      modified: modified ?? this.modified,
      modifiedBg: modifiedBg ?? this.modifiedBg,
      modifiedBorder: modifiedBorder ?? this.modifiedBorder,
      added: added ?? this.added,
      addedBg: addedBg ?? this.addedBg,
      addedBorder: addedBorder ?? this.addedBorder,
      removed: removed ?? this.removed,
      removedBg: removedBg ?? this.removedBg,
      removedBorder: removedBorder ?? this.removedBorder,
      same: same ?? this.same,
      sameBg: sameBg ?? this.sameBg,
      exact: exact ?? this.exact,
      exactBg: exactBg ?? this.exactBg,
      equivalent: equivalent ?? this.equivalent,
      equivalentBg: equivalentBg ?? this.equivalentBg,
      different: different ?? this.different,
      differentBg: differentBg ?? this.differentBg,
      unresolved: unresolved ?? this.unresolved,
      unresolvedBg: unresolvedBg ?? this.unresolvedBg,
      info: info ?? this.info,
      infoBg: infoBg ?? this.infoBg,
      infoBorder: infoBorder ?? this.infoBorder,
      softPurple: softPurple ?? this.softPurple,
      softPurpleFg: softPurpleFg ?? this.softPurpleFg,
      danger: danger ?? this.danger,
      dangerBg: dangerBg ?? this.dangerBg,
      disabledBg: disabledBg ?? this.disabledBg,
      disabledFg: disabledFg ?? this.disabledFg,
      shadowColor: shadowColor ?? this.shadowColor,
    );
  }

  @override
  DytavaPalette lerp(ThemeExtension<DytavaPalette>? other, double t) {
    if (other is! DytavaPalette) return this;
    return DytavaPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryAccent: Color.lerp(primaryAccent, other.primaryAccent, t)!,
      primaryStrong: Color.lerp(primaryStrong, other.primaryStrong, t)!,
      primaryContainer: Color.lerp(
        primaryContainer,
        other.primaryContainer,
        t,
      )!,
      onPrimaryContainer: Color.lerp(
        onPrimaryContainer,
        other.onPrimaryContainer,
        t,
      )!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      warmSurface: Color.lerp(warmSurface, other.warmSurface, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      subtleBorder: Color.lerp(subtleBorder, other.subtleBorder, t)!,
      railLine: Color.lerp(railLine, other.railLine, t)!,
      modified: Color.lerp(modified, other.modified, t)!,
      modifiedBg: Color.lerp(modifiedBg, other.modifiedBg, t)!,
      modifiedBorder: Color.lerp(modifiedBorder, other.modifiedBorder, t)!,
      added: Color.lerp(added, other.added, t)!,
      addedBg: Color.lerp(addedBg, other.addedBg, t)!,
      addedBorder: Color.lerp(addedBorder, other.addedBorder, t)!,
      removed: Color.lerp(removed, other.removed, t)!,
      removedBg: Color.lerp(removedBg, other.removedBg, t)!,
      removedBorder: Color.lerp(removedBorder, other.removedBorder, t)!,
      same: Color.lerp(same, other.same, t)!,
      sameBg: Color.lerp(sameBg, other.sameBg, t)!,
      exact: Color.lerp(exact, other.exact, t)!,
      exactBg: Color.lerp(exactBg, other.exactBg, t)!,
      equivalent: Color.lerp(equivalent, other.equivalent, t)!,
      equivalentBg: Color.lerp(equivalentBg, other.equivalentBg, t)!,
      different: Color.lerp(different, other.different, t)!,
      differentBg: Color.lerp(differentBg, other.differentBg, t)!,
      unresolved: Color.lerp(unresolved, other.unresolved, t)!,
      unresolvedBg: Color.lerp(unresolvedBg, other.unresolvedBg, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoBg: Color.lerp(infoBg, other.infoBg, t)!,
      infoBorder: Color.lerp(infoBorder, other.infoBorder, t)!,
      softPurple: Color.lerp(softPurple, other.softPurple, t)!,
      softPurpleFg: Color.lerp(softPurpleFg, other.softPurpleFg, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      disabledBg: Color.lerp(disabledBg, other.disabledBg, t)!,
      disabledFg: Color.lerp(disabledFg, other.disabledFg, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
    );
  }
}

extension DytavaThemeContext on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  DytavaPalette get dytavaColors {
    final theme = Theme.of(this);
    return theme.extension<DytavaPalette>() ??
        (theme.brightness == Brightness.dark
            ? DytavaPalette.dark
            : DytavaPalette.light);
  }
}
