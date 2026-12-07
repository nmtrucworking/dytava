import 'package:flutter/material.dart';

import 'dytava_colors.dart';

/// Hệ thống Typography chính thức của Dytava
/// Precision Core: display, giao diện tiếng Việt và dữ liệu kỹ thuật.
/// Các TextStyle cơ sở không khóa cứng màu đen/xám để tự động thích ứng với
/// `DefaultTextStyle` / `ThemeData` giữa Light Mode và Dark Mode.
class DytavaTypography {
  DytavaTypography._();

  static const String editorialFont = 'Inter';
  static const String displayFont = 'Inter';
  static const String primaryFont = 'Inter';
  static const String dataFont = 'Inter';
  static const String fallbackFont = 'Be Vietnam Pro';
  static const String systemFont = 'Roboto';

  // Precision Workspace typography (Figma 2026 Baseline)
  // DISPLAY / 28 · 40 · SEMIBOLD: "Spot the difference."
  static const TextStyle displayLarge = TextStyle(
    fontFamily: displayFont,
    fontFamilyFallback: [fallbackFont, systemFont],
    fontSize: 28,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.6,
    height: 1.25,
  );

  // HEADING / 24 · 32 · SEMIBOLD: "Two files. One comparison."
  static const TextStyle displayMedium = TextStyle(
    fontFamily: displayFont,
    fontFamilyFallback: [fallbackFont, systemFont],
    fontSize: 24,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
    height: 1.33,
  );

  static const TextStyle workspaceHeader = displayLarge;

  static const TextStyle precisionTag = TextStyle(
    fontFamily: dataFont,
    fontFamilyFallback: ['IBM Plex Mono', fallbackFont, systemFont],
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
    fontFeatures: [FontFeature.tabularFigures()],
    color: DytavaColors.primary,
  );

  static const TextStyle titleLarge = TextStyle(
    fontFamily: displayFont,
    fontFamilyFallback: [primaryFont, fallbackFont],
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );

  static const TextStyle titleMedium = TextStyle(
    fontFamily: displayFont,
    fontFamilyFallback: [primaryFont, fallbackFont],
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  static const TextStyle titleSmall = TextStyle(
    fontFamily: displayFont,
    fontFamilyFallback: [primaryFont, fallbackFont],
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontFamily: primaryFont,
    fontFamilyFallback: [fallbackFont],
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: primaryFont,
    fontFamilyFallback: [fallbackFont],
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );

  static const TextStyle bodySmall = TextStyle(
    fontFamily: primaryFont,
    fontFamilyFallback: [fallbackFont],
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );

  static const TextStyle labelLarge = TextStyle(
    fontFamily: primaryFont,
    fontFamilyFallback: [fallbackFont],
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
    height: 1.3,
  );

  static const TextStyle labelSmall = TextStyle(
    fontFamily: primaryFont,
    fontFamilyFallback: [fallbackFont],
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.3,
    height: 1.3,
  );

  static const TextStyle metricNumber = TextStyle(
    fontFamily: dataFont,
    fontFamilyFallback: [fallbackFont],
    fontSize: 22,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle dataMedium = TextStyle(
    fontFamily: dataFont,
    fontFamilyFallback: [primaryFont, fallbackFont],
    fontSize: 13,
    fontWeight: FontWeight.w400,
    fontFeatures: [FontFeature.tabularFigures()],
    height: 1.5,
  );

  static const TextStyle dataSmall = TextStyle(
    fontFamily: dataFont,
    fontFamilyFallback: [primaryFont, fallbackFont],
    fontSize: 12,
    fontWeight: FontWeight.w500,
    fontFeatures: [FontFeature.tabularFigures()],
    height: 1.4,
  );

  static TextStyle precisionTagOf(BuildContext context) =>
      precisionTag.copyWith(color: context.dytavaColors.primaryAccent);

  static TextStyle bodyMediumOf(BuildContext context) =>
      bodyMedium.copyWith(color: context.dytavaColors.textSecondary);

  static TextStyle bodySmallOf(BuildContext context) =>
      bodySmall.copyWith(color: context.dytavaColors.textSecondary);

  static TextTheme textThemeFor(DytavaPalette palette) => TextTheme(
    displayLarge: displayLarge.copyWith(color: palette.textPrimary),
    displayMedium: displayMedium.copyWith(color: palette.textPrimary),
    displaySmall: displayMedium.copyWith(color: palette.textPrimary),
    headlineLarge: displayMedium.copyWith(color: palette.textPrimary),
    headlineMedium: displayMedium.copyWith(color: palette.textPrimary),
    headlineSmall: titleLarge.copyWith(color: palette.textPrimary),
    titleLarge: titleLarge.copyWith(color: palette.textPrimary),
    titleMedium: titleMedium.copyWith(color: palette.textPrimary),
    titleSmall: titleSmall.copyWith(color: palette.textPrimary),
    bodyLarge: bodyLarge.copyWith(color: palette.textPrimary),
    bodyMedium: bodyMedium.copyWith(color: palette.textPrimary),
    bodySmall: bodySmall.copyWith(color: palette.textSecondary),
    labelLarge: labelLarge.copyWith(color: palette.textPrimary),
    labelMedium: labelLarge.copyWith(color: palette.textPrimary),
    labelSmall: labelSmall.copyWith(color: palette.textSecondary),
  );

  static final TextTheme textTheme = textThemeFor(DytavaPalette.light);
  static final TextTheme darkTextTheme = textThemeFor(DytavaPalette.dark);
}
