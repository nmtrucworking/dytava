import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../l10n/app_localizations.dart';
import '../../history/presentation/recent_comparison_card.dart';

/// Dytava Home, Figma 1:23.
/// Đồng bộ danh sách & mẫu thẻ "Đối chiếu gần đây" với màn Xem tất cả (Lịch sử).
class HomeScreenView extends StatelessWidget {
  final WorkflowController flow;
  final bool quickProcessing;
  final VoidCallback onStartNewSession;
  final VoidCallback onResumeSession;
  final VoidCallback onCloseSession;
  final VoidCallback? onViewHistory;

  const HomeScreenView({
    super.key,
    required this.flow,
    required this.quickProcessing,
    required this.onStartNewSession,
    required this.onResumeSession,
    required this.onCloseSession,
    this.onViewHistory,
  });

  SavedSessionSummary _summaryFromLiveResult(ComparisonResult res) {
    var exact = 0;
    var equivalent = 0;
    var different = 0;
    var unresolved = 0;
    for (final c in res.cells) {
      switch (c.decision.status) {
        case DecisionStatus.exact:
          exact++;
        case DecisionStatus.equivalent:
          equivalent++;
        case DecisionStatus.different:
          different++;
        case DecisionStatus.unresolved:
          unresolved++;
      }
    }
    return SavedSessionSummary(
      sessionId: res.id,
      labelA: flow.slot(SourceSide.a).artifact?.label ?? '',
      labelB: flow.slot(SourceSide.b).artifact?.label ?? '',
      formatA: flow.slot(SourceSide.a).artifact?.format ?? SourceFormat.xlsx,
      formatB: flow.slot(SourceSide.b).artifact?.format ?? SourceFormat.xlsx,
      totalCells: res.cells.length,
      exactCount: exact,
      equivalentCount: equivalent,
      differentCount: different,
      unresolvedCount: unresolved,
      matchedRecords: res.matchedRecords,
      durationMs: res.durationMs,
      createdAt: DateTime.now(),
      isActive: true,
    );
  }

  List<SavedSessionSummary> _resolveRecentItems({required int maxItems}) {
    final persisted = flow.recentSavedSessions.isNotEmpty
        ? flow.recentSavedSessions
        : [if (flow.lastSavedSession != null) flow.lastSavedSession!];

    final items = <SavedSessionSummary>[];
    final seenIds = <String>{};

    // Nếu phiên vừa chạy xong trong RAM chưa kịp ghi xuống SQLite (hoặc tắt tự động lưu),
    // vẫn hiển thị bằng đúng mẫu thẻ thống nhất và khử trùng theo sessionId.
    if (flow.resultCurrent &&
        flow.result != null &&
        flow.showUnsavedLiveRecent) {
      final liveId = flow.result!.id;
      final alreadyPersisted = persisted.any((s) => s.sessionId == liveId);
      if (!alreadyPersisted) {
        items.add(_summaryFromLiveResult(flow.result!));
        seenIds.add(liveId);
      }
    }

    for (final s in persisted) {
      if (seenIds.add(s.sessionId)) {
        items.add(s);
      }
      if (items.length >= maxItems) break;
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    final hasArtifacts = SourceSide.values.any(
      (s) => flow.slot(s).artifact != null,
    );
    final hasInProgressDraft = hasArtifacts && !flow.resultCurrent;
    final recentItems = _resolveRecentItems(
      maxItems: hasInProgressDraft ? 2 : 3,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        DytavaFadeSlide.staggered(
          index: 0,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scale = (constraints.maxWidth / 364).clamp(0.75, 1.15);
              final textScale = MediaQuery.textScalerOf(context).scale(1);
              if (textScale > 1.15 || constraints.maxWidth < 280) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.compareWithClarity,
                      style: DytavaTypography.labelSmall.copyWith(
                        color: palette.primaryAccent,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.l10n.spotTheDifferenceInline,
                      style: DytavaTypography.displayLarge,
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Image.asset(
                        'assets/dytava/figma/home-workbooks.png',
                        width: 150,
                        height: 165,
                        excludeFromSemantics: true,
                      ),
                    ),
                    Text(
                      context.l10n.appTagline,
                      style: DytavaTypography.bodyMediumOf(context),
                    ),
                  ],
                );
              }

              return SizedBox(
                height: 188 * scale,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 145 * scale,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10 * scale,
                            vertical: 3.5 * scale,
                          ),
                          decoration: BoxDecoration(
                            color: palette.primaryContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            context.l10n.compareWithClarity,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DytavaTypography.labelSmall.copyWith(
                              fontSize: 9.5 * scale,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                              color: palette.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 145 * scale,
                      top: 38 * scale,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          context.l10n.spotTheDifference,
                          style: DytavaTypography.displayLarge.copyWith(
                            fontSize: 32 * scale,
                            height: 34 / 32,
                            letterSpacing: -1.4,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -14 * scale,
                      top: 104 * scale,
                      child: Transform.rotate(
                        angle: -0.1570796,
                        child: SvgPicture.asset(
                          'assets/dytava/figma/home-underline.svg',
                          width: 180 * scale,
                          height: 5.5 * scale,
                          colorFilter: palette.isDark
                              ? ColorFilter.mode(
                                  palette.primaryAccent,
                                  BlendMode.srcIn,
                                )
                              : null,
                        ),
                      ),
                    ),
                    Positioned(
                      right: -10 * scale,
                      top: -4 * scale,
                      child: SizedBox(
                        width: 155 * scale,
                        height: 170 * scale,
                        child: ClipRect(
                          child: Stack(
                            children: [
                              Positioned(
                                left: -155 * 0.1685 * scale,
                                top: -170 * 0.1492 * scale,
                                width: 155 * 1.3214 * scale,
                                height: 170 * 1.277 * scale,
                                child: Image.asset(
                                  'assets/dytava/figma/home-workbooks.png',
                                  fit: BoxFit.fill,
                                  excludeFromSemantics: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 120 * scale,
                      top: 150 * scale,
                      child: Text(
                        context.l10n.appTagline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DytavaTypography.bodyMedium.copyWith(
                          color: palette.textSecondary,
                          fontSize: 12 * scale,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        const Divider(height: 20),
        DytavaFadeSlide.staggered(
          index: 1,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.recentComparisons,
                  style: DytavaTypography.titleLarge.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: onViewHistory ?? onResumeSession,
                child: Text(
                  context.l10n.viewAll,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        if (hasInProgressDraft)
          DytavaFadeSlide.staggered(
            index: 2,
            child: InProgressComparisonCard(
              labelA: flow.slot(SourceSide.a).artifact?.label,
              labelB: flow.slot(SourceSide.b).artifact?.label,
              onTap: onResumeSession,
            ),
          ),
        if (recentItems.isNotEmpty)
          for (var i = 0; i < recentItems.length; i++)
            DytavaFadeSlide.staggered(
              index: (hasInProgressDraft ? 3 : 2) + i,
              child: RecentComparisonCard(
                key: ValueKey('home-recent-${recentItems[i].sessionId}'),
                session: recentItems[i],
                onExtend: () =>
                    flow.extendRecentSession(recentItems[i].sessionId),
                onTap: () async {
                  final target = recentItems[i];
                  if (flow.resultCurrent &&
                      flow.result?.id == target.sessionId) {
                    onResumeSession();
                    return;
                  }
                  final ok = await flow.restoreSavedSession(target.sessionId);
                  if (ok) onResumeSession();
                },
              ),
            )
        else if (!hasInProgressDraft)
          DytavaFadeSlide.staggered(
            index: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              child: Text(
                context.l10n.noComparisonsHomeHint,
                style: DytavaTypography.bodyMediumOf(
                  context,
                ).copyWith(fontSize: 12),
              ),
            ),
          ),
      ],
    );
  }
}
