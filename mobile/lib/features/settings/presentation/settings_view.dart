import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../l10n/app_localizations.dart';
import 'settings_bottom_sheets.dart';

/// Giao diện phụ trợ: Cài đặt & Quyền riêng tư (Nâng cấp theo thiết kế P1 · 11 App settings)
class WorkflowSettingsView extends StatefulWidget {
  const WorkflowSettingsView({
    super.key,
    required this.flow,
    required this.onOpenPresets,
  });
  final WorkflowController flow;
  final VoidCallback onOpenPresets;

  @override
  State<WorkflowSettingsView> createState() => _WorkflowSettingsViewState();
}

class _WorkflowSettingsViewState extends State<WorkflowSettingsView> {
  int _storageBytes = 0;
  int _activeMemoryBytes = 0;
  int _savedSessionCount = 0;
  bool _loadingStorage = true;

  WorkflowController get flow => widget.flow;

  @override
  void initState() {
    super.initState();
    _refreshStorageInfo();
  }

  @override
  void didUpdateWidget(covariant WorkflowSettingsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flow != widget.flow) {
      _refreshStorageInfo();
    }
  }

  Future<void> _refreshStorageInfo() async {
    try {
      final bytes = await flow.getPersistentStorageUsageBytes();
      final ramBytes = flow.getActiveSessionMemoryBytes();
      final count = await flow.countSavedSessions();
      if (mounted) {
        setState(() {
          _storageBytes = bytes;
          _activeMemoryBytes = ramBytes;
          _savedSessionCount = count;
          _loadingStorage = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadingStorage = false);
      }
    }
  }

  String _activeCompareModeBadge(AppLocalizations l10n) {
    return switch (flow.config.mode) {
      MatchingMode.positional => l10n.quickBadge,
      MatchingMode.key => l10n.isVietnamese ? 'Theo khóa' : 'By Key',
      MatchingMode.orderedSequence =>
        l10n.isVietnamese ? 'Tuần tự' : 'Sequence',
    };
  }

  String _activeCompareModeSubtitle(AppLocalizations l10n) {
    return switch (flow.config.mode) {
      MatchingMode.positional => l10n.compareModeDesc,
      MatchingMode.key =>
        l10n.isVietnamese
            ? 'Khớp bản ghi theo cột khóa định danh (ID, Mã, SKU).'
            : 'Match records using identifier key columns (ID, Code, SKU).',
      MatchingMode.orderedSequence =>
        l10n.isVietnamese
            ? 'Căn chỉnh chuỗi tuần tự tự động phát hiện dòng chèn/xóa.'
            : 'Sequence alignment detecting inserted and deleted rows.',
    };
  }

  String _activeComparisonRulesSummary(AppLocalizations l10n) {
    final p = flow.config.webPolicy;
    final parts = <String>[
      l10n.isVietnamese ? 'Chỉ giá trị' : 'Values only',
      p.caseSensitiveText
          ? (l10n.isVietnamese ? 'Phân biệt hoa/thường' : 'Case sensitive')
          : (l10n.isVietnamese ? 'Không phân biệt hoa/thường' : 'Ignore case'),
      p.trimText
          ? (l10n.isVietnamese ? 'Bỏ khoảng trắng' : 'Trim spaces')
          : (p.preserveLeadingZeros
                ? (l10n.isVietnamese ? 'Giữ số 0 đầu' : 'Keep leading zeros')
                : (l10n.isVietnamese ? 'Không dung sai' : 'No tolerance')),
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final storageLabel = _loadingStorage
        ? '…'
        : WorkflowController.formatStorageBytes(_storageBytes);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DytavaFadeSlide.staggered(
          index: 0,
          child: _buildBrandHeader(context),
        ),
        DytavaFadeSlide.staggered(
          index: 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label(context, l10n.sectionLanguage),
              _languageTile(context),
            ],
          ),
        ),
        DytavaFadeSlide.staggered(
          index: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label(context, l10n.sectionComparison),
              _compareModeTile(context),
            ],
          ),
        ),
        DytavaFadeSlide.staggered(
          index: 3,
          child: _actionTile(
            context: context,
            key: const ValueKey('settings-comparison-rules-tile'),
            title: l10n.comparisonRulesSetting,
            subtitle: _activeComparisonRulesSummary(l10n),
            trailing: buildSettingsCircleIconBadge(
              Icons.tune_rounded,
              context: context,
            ),
            onTap: () => showComparisonRulesBottomSheet(
              context: context,
              flow: flow,
            ),
          ),
        ),
        DytavaFadeSlide.staggered(
          index: 4,
          child: _actionTile(
            context: context,
            key: const ValueKey('settings-rule-presets-tile'),
            title: l10n.rulePresetsSetting,
            subtitle: l10n.rulePresetsDesc,
            trailing: buildSettingsCircleIconBadge(
              Icons.tune_rounded,
              context: context,
            ),
            onTap: widget.onOpenPresets,
          ),
        ),
        DytavaFadeSlide.staggered(
          index: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label(context, l10n.sectionAppearance),
              _appearanceTile(context),
            ],
          ),
        ),
        DytavaFadeSlide.staggered(
          index: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label(context, l10n.sectionDeviceData),
              _actionTile(
                context: context,
                key: const ValueKey('settings-local-storage-tile'),
                title: l10n.localStorageSetting,
                subtitle: l10n.localStorageDesc,
                trailing: Text(
                  storageLabel,
                  key: const ValueKey('settings-local-storage-value'),
                  style: TextStyle(
                    fontFamily: DytavaTypography.primaryFont,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: palette.primaryAccent,
                  ),
                ),
                onTap: () {
                  unawaited(_refreshStorageInfo());
                  showLocalStorageBottomSheet(
                    context: context,
                    flow: flow,
                    getStorageBytes: () => _storageBytes,
                    getActiveMemoryBytes: () => _activeMemoryBytes,
                    getSavedSessionCount: () => _savedSessionCount,
                    onRefreshStorageInfo: _refreshStorageInfo,
                  );
                },
              ),
            ],
          ),
        ),
        DytavaFadeSlide.staggered(
          index: 7,
          child: _actionTile(
            context: context,
            key: const ValueKey('settings-privacy-tile'),
            title: l10n.privacySetting,
            subtitle: l10n.privacyShortDesc,
            trailing: buildSettingsCircleIconBadge(
              Icons.menu_book_rounded,
              context: context,
            ),
            onTap: () => showPrivacyBottomSheet(context),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildBrandHeader(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Column(
        children: [
          Container(
            width: 82,
            height: 82,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.isDark
                  ? const Color(0xFFE7F3EC)
                  : const Color(0xFFE7F3EC),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: palette.isDark
                      ? Colors.black.withValues(alpha: 0.25)
                      : const Color(0xFF14532D).withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: SvgPicture.asset(
              'assets/dytava/figma/launch-mark.svg',
              width: 46,
              height: 42,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Dytava',
            style: TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontSize: 27,
              fontWeight: FontWeight.w800,
              color: palette.isDark
                  ? palette.textPrimary
                  : const Color(0xFF165B33),
              letterSpacing: -0.5,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${l10n.appSubtitle} · v0.1.0',
            style: TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: palette.isDark
                  ? palette.primaryAccent
                  : const Color(0xFF2D6A4F),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              key: const ValueKey('settings-help-support-button'),
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                DytavaAudioFeedback.playClick();
                showHelpSupportBottomSheet(
                  context: context,
                  onOpenPresets: widget.onOpenPresets,
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        l10n.helpAndSupport,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: palette.primaryAccent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 15,
                      color: palette.primaryAccent,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _languageTile(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.languageTitle,
              style: TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.languageSubtitle,
              style: TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 12.5,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _pillOptionButton(
                    context: context,
                    key: const ValueKey('settings-language-en'),
                    label: 'English',
                    selected: !l10n.isVietnamese,
                    onTap: () => flow.setLocale(const Locale('en')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _pillOptionButton(
                    context: context,
                    key: const ValueKey('settings-language-vi'),
                    label: 'Tiếng Việt',
                    selected: l10n.isVietnamese,
                    onTap: () => flow.setLocale(const Locale('vi')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _appearanceTile(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final currentMode = flow.themeMode;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        key: const ValueKey('settings-appearance-card'),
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.themeTitle,
              style: TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.themeSubtitle,
              style: TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 12.5,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _pillOptionButton(
                    context: context,
                    key: const ValueKey('settings-theme-system'),
                    label: l10n.themeSystem,
                    icon: Icons.brightness_auto_rounded,
                    selected: currentMode == ThemeMode.system,
                    onTap: () => unawaited(flow.setThemeMode(ThemeMode.system)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _pillOptionButton(
                    context: context,
                    key: const ValueKey('settings-theme-light'),
                    label: l10n.themeLight,
                    icon: Icons.light_mode_rounded,
                    selected: currentMode == ThemeMode.light,
                    onTap: () => unawaited(flow.setThemeMode(ThemeMode.light)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _pillOptionButton(
                    context: context,
                    key: const ValueKey('settings-theme-dark'),
                    label: l10n.themeDark,
                    icon: Icons.dark_mode_rounded,
                    selected: currentMode == ThemeMode.dark,
                    onTap: () => unawaited(flow.setThemeMode(ThemeMode.dark)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _pillOptionButton({
    required BuildContext context,
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    final palette = context.dytavaColors;
    final selectedBg = palette.isDark
        ? palette.primaryContainer
        : const Color(0xFFE3F2E8);
    final unselectedBg = palette.isDark ? palette.surfaceMuted : Colors.white;
    final selectedBorder = palette.isDark
        ? palette.primaryAccent.withValues(alpha: 0.55)
        : const Color(0xFFC8E3D2);
    final unselectedBorder = palette.isDark
        ? palette.border
        : const Color(0xFFE2E8F0);
    final selectedFg = palette.isDark
        ? palette.onPrimaryContainer
        : const Color(0xFF166534);
    final unselectedFg = palette.textSecondary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: selected ? selectedBg : unselectedBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? selectedBorder : unselectedBorder,
          width: 1.1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            DytavaAudioFeedback.playClick();
            onTap();
          },
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      size: 14.5,
                      color: selected ? selectedFg : unselectedFg,
                    ),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? selectedFg : unselectedFg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _compareModeTile(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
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
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('settings-compare-mode-tile'),
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              DytavaAudioFeedback.playClick();
              showCompareModeBottomSheet(
                context: context,
                flow: flow,
                onSaved: () {
                  if (mounted) setState(() {});
                },
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          l10n.compareModeSetting,
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: palette.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _activeCompareModeBadge(l10n),
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: palette.primaryAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _activeCompareModeSubtitle(l10n),
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 12.5,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 8),
    child: Text(
      text,
      style: DytavaTypography.labelSmall.copyWith(
        color: context.dytavaColors.primaryAccent,
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.3,
      ),
    ),
  );

  Widget _actionTile({
    required BuildContext context,
    Key? key,
    required String title,
    required String subtitle,
    required Widget trailing,
    VoidCallback? onTap,
  }) {
    final palette = context.dytavaColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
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
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: key,
            onTap: onTap == null
                ? null
                : () {
                    DytavaAudioFeedback.playClick();
                    onTap();
                  },
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 12.5,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    flex: 0,
                    child: trailing,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
