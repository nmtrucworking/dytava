import 'package:flutter/material.dart';

import 'dytava_colors.dart';
import 'dytava_typography.dart';

/// Cấu hình ThemeData chuẩn Flutter Material 3 cho DYTAVA (Light & Dark Mode)
class DytavaTheme {
  DytavaTheme._();

  static ThemeData get lightTheme =>
      _buildTheme(palette: DytavaPalette.light, brightness: Brightness.light);

  static ThemeData get darkTheme =>
      _buildTheme(palette: DytavaPalette.dark, brightness: Brightness.dark);

  static ThemeData _buildTheme({
    required DytavaPalette palette,
    required Brightness brightness,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = isDark
        ? ColorScheme.dark(
            primary: palette.primaryAccent,
            secondary: palette.primary,
            tertiary: palette.primaryContainer,
            surface: palette.surface,
            surfaceContainerHighest: palette.surfaceElevated,
            error: palette.removed,
            onPrimary: DytavaColors.darkBackground,
            onSecondary: Colors.white,
            onSurface: palette.textPrimary,
            onSurfaceVariant: palette.textSecondary,
            outline: palette.border,
            outlineVariant: palette.subtleBorder,
            onError: DytavaColors.darkBackground,
          )
        : ColorScheme.light(
            primary: palette.primary,
            secondary: DytavaColors.primaryDark,
            tertiary: palette.primaryContainer,
            surface: palette.surface,
            surfaceContainerHighest: palette.surfaceMuted,
            error: palette.removed,
            onPrimary: DytavaColors.onPrimary,
            onSecondary: DytavaColors.onPrimaryDark,
            onSurface: palette.textPrimary,
            onSurfaceVariant: palette.textSecondary,
            outline: palette.border,
            outlineVariant: palette.subtleBorder,
            onError: Colors.white,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      primaryColor: palette.primary,
      scaffoldBackgroundColor: palette.background,
      canvasColor: palette.surface,
      fontFamily: DytavaTypography.primaryFont,
      fontFamilyFallback: const [DytavaTypography.fallbackFont],
      textTheme: DytavaTypography.textThemeFor(palette),
      colorScheme: colorScheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      iconTheme: IconThemeData(color: palette.textPrimary),
      dividerColor: palette.border,
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: isDark
              ? BorderSide(color: palette.subtleBorder)
              : BorderSide.none,
        ),
        titleTextStyle: DytavaTypography.titleLarge.copyWith(
          color: palette.textPrimary,
        ),
        contentTextStyle: DytavaTypography.bodyMedium.copyWith(
          color: palette.textSecondary,
          fontSize: 14,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        modalBackgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: palette.textMuted.withValues(alpha: 0.45),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        showDragHandle: true,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        textStyle: DytavaTypography.bodyMedium.copyWith(
          color: palette.textPrimary,
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: DytavaTypography.bodyMedium.copyWith(
          color: palette.textPrimary,
        ),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(palette.surfaceElevated),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.subtleBorder, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: palette.textPrimary,
        iconTheme: IconThemeData(color: palette.textPrimary),
        centerTitle: false,
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: DytavaColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: palette.disabledBg,
          disabledForegroundColor: palette.disabledFg,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: DytavaTypography.primaryFont,
            fontWeight: FontWeight.w600,
            fontSize: 15,
            letterSpacing: -0.2,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: DytavaColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: palette.disabledBg,
          disabledForegroundColor: palette.disabledFg,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: DytavaTypography.primaryFont,
            fontWeight: FontWeight.w600,
            fontSize: 15,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          backgroundColor: palette.surface,
          side: BorderSide(color: palette.subtleBorder, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: DytavaTypography.primaryFont,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primaryAccent,
          textStyle: const TextStyle(
            fontFamily: DytavaTypography.primaryFont,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surface,
        selectedColor: palette.primaryContainer,
        disabledColor: palette.surfaceMuted,
        labelStyle: TextStyle(
          color: palette.textPrimary,
          fontFamily: DytavaTypography.primaryFont,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        secondaryLabelStyle: TextStyle(
          color: palette.primaryAccent,
          fontFamily: DytavaTypography.primaryFont,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
        side: BorderSide(color: palette.subtleBorder, width: 1),
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? palette.surfaceMuted : DytavaColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: palette.subtleBorder,
            width: 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: palette.subtleBorder,
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.primaryAccent, width: 2),
        ),
        labelStyle: TextStyle(
          color: palette.textSecondary,
          fontSize: 13.5,
        ),
        hintStyle: TextStyle(
          color: palette.textSecondary,
          fontSize: 14,
        ),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: palette.textSecondary,
        collapsedIconColor: palette.textSecondary,
        textColor: palette.textPrimary,
        collapsedTextColor: palette.textPrimary,
        shape: const Border(),
        collapsedShape: const Border(),
      ),
      dataTableTheme: DataTableThemeData(
        headingTextStyle: DytavaTypography.labelSmall.copyWith(
          color: palette.textSecondary,
        ),
        dataTextStyle: DytavaTypography.dataSmall.copyWith(
          color: palette.textPrimary,
        ),
        dividerThickness: 0.8,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: palette.textSecondary,
        textColor: palette.textPrimary,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return DytavaColors.primary;
          }
          return Colors.transparent;
        }),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: BorderSide(color: palette.border, width: 1.5),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.primaryAccent;
          }
          return palette.textSecondary;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return palette.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return DytavaColors.primary;
          }
          return palette.sameBg;
        }),
        trackOutlineColor: WidgetStateProperty.all(palette.subtleBorder),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.primaryAccent,
        linearTrackColor: palette.primaryContainer,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.primaryContainer,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: palette.primaryAccent,
            );
          }
          return TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: palette.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: palette.primaryAccent, size: 22);
          }
          return IconThemeData(
            color: palette.textSecondary,
            size: 22,
          );
        }),
      ),
    );
  }
}
