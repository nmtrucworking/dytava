import 'package:flutter/material.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../l10n/app_localizations.dart';
import 'recent_comparison_card.dart';

/// Giao diện phụ trợ: Lịch sử phiên so sánh (phân trang, xóa từng mục & xóa tất cả)
class WorkflowSessionHistoryView extends StatefulWidget {
  final WorkflowController flow;
  final VoidCallback onOpenResults;
  final VoidCallback? onStartNewComparison;
  final ValueChanged<String>? onRestoreSession;
  final ValueChanged<int>? onCountChanged;

  const WorkflowSessionHistoryView({
    super.key,
    required this.flow,
    required this.onOpenResults,
    this.onStartNewComparison,
    this.onRestoreSession,
    this.onCountChanged,
  });

  @override
  State<WorkflowSessionHistoryView> createState() =>
      _WorkflowSessionHistoryViewState();
}

class _WorkflowSessionHistoryViewState
    extends State<WorkflowSessionHistoryView> {
  static const int _pageSize = 5;
  int _currentPage = 1;
  int _totalCount = 0;
  List<SavedSessionSummary> _sessions = [];
  bool _loading = true;
  bool _refreshQueued = false;
  RecentDeletionNote? _latestDeletion;

  void _onHistoryChanged() {
    if (_refreshQueued || !mounted) return;
    _refreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _refreshQueued = false;
      if (mounted) await _loadPage(page: _currentPage);
    });
  }

  @override
  void dispose() {
    widget.flow.removeListener(_onHistoryChanged);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    widget.flow.addListener(_onHistoryChanged);
    _loadPage(page: 1);
  }

  @override
  void didUpdateWidget(covariant WorkflowSessionHistoryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flow != widget.flow) {
      oldWidget.flow.removeListener(_onHistoryChanged);
      widget.flow.addListener(_onHistoryChanged);
      _loadPage(page: _currentPage);
    }
  }

  Future<void> _loadPage({int page = 1}) async {
    final count = await widget.flow.countSavedSessions();
    final maxPage = (count / _pageSize).ceil().clamp(1, 999999);
    final targetPage = page.clamp(1, maxPage);
    final offset = (targetPage - 1) * _pageSize;
    final items = await widget.flow.getRecentSavedSessions(
      limit: _pageSize,
      offset: offset,
    );

    final deletion = await widget.flow.getLatestRecentDeletion();
    if (mounted) {
      setState(() {
        _latestDeletion = deletion;
        _totalCount = count;
        _currentPage = targetPage;
        _sessions = items;
        _loading = false;
      });
      widget.onCountChanged?.call(count);
    }
  }

  Future<bool> _confirmDeleteItem(
    BuildContext context,
    SavedSessionSummary session,
  ) async {
    final l10n = context.l10n;
    final label = session.labelA.isNotEmpty
        ? session.labelA
        : (l10n.isVietnamese ? 'Phiên đối chiếu' : 'Comparison session');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final palette = ctx.dytavaColors;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            l10n.deleteComparisonTitle,
            style: TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: palette.textPrimary,
            ),
          ),
          content: Text(
            l10n.deleteComparisonContent(label),
            style: TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontSize: 14,
              color: palette.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              key: const Key('confirm-delete-item'),
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  Future<void> _confirmClearAll(BuildContext context) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final palette = ctx.dytavaColors;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            l10n.clearAllHistoryTitle,
            style: TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: palette.textPrimary,
            ),
          ),
          content: Text(
            l10n.clearAllHistoryContent,
            style: TextStyle(
              fontFamily: DytavaTypography.primaryFont,
              fontSize: 14,
              color: palette.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              key: const Key('confirm-clear-all'),
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(l10n.clearAll),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await widget.flow.clearAllSavedSessions();
      await _loadPage(page: 1);
    }
  }

  Widget _deletionNote(BuildContext context) {
    final note = _latestDeletion!;
    final palette = context.dytavaColors;
    final isVi = context.l10n.isVietnamese;
    return Container(
      key: const Key('recent-latest-deletion'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.isDark ? palette.surfaceMuted : const Color(0xFFF1F5F3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.subtleBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.history_rounded, size: 18, color: palette.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isVi ? 'Bản xoá gần nhất' : 'Last deleted comparison',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${note.labelA} · ${note.labelB}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${formatRecentSessionDate(note.deletedAt, isVietnamese: isVi)} · ${isVi ? "Chỉ giữ thông tin tệp" : "File details only"}',
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dytavaColors;
    if (_loading && _sessions.isEmpty && _totalCount == 0) {
      return const SizedBox.shrink();
    }

    if (_totalCount == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_latestDeletion != null) _deletionNote(context),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                context.l10n.isVietnamese
                    ? 'Chưa có đối chiếu đã lưu'
                    : 'No saved comparisons',
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/dytava/figma/recent-empty-illustration.webp',
                        width: 220,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 28),
                      Text(
                        context.l10n.noComparisonsYet,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.l10n.noComparisonsSubtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 13.5,
                          color: palette.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => widget.onStartNewComparison != null
                      ? widget.onStartNewComparison!()
                      : widget.flow.navigate(WorkflowScreen.sources),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: DytavaColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: Text(
                    context.l10n.newComparison,
                    style: const TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final totalPages = (_totalCount / _pageSize).ceil().clamp(1, 999999);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_latestDeletion != null) _deletionNote(context),
        Padding(
          padding: const EdgeInsets.only(bottom: 12, top: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        context.l10n.savedComparisonsCount(_totalCount),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      key: const Key('history-retention-help'),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      tooltip: context.l10n.isVietnamese
                          ? 'Thông tin lưu trữ'
                          : 'Retention policy',
                      icon: Icon(
                        Icons.help_outline_rounded,
                        size: 16,
                        color: palette.textSecondary,
                      ),
                      onPressed: () => _showRetentionHelpDialog(context),
                    ),
                  ],
                ),
              ),
              InkWell(
                key: const Key('history-clear-all-button'),
                onTap: () => _confirmClearAll(context),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.delete_sweep_outlined,
                        size: 16,
                        color: palette.danger,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        context.l10n.clearAll,
                        style: TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            physics: const ClampingScrollPhysics(),
            itemCount: _sessions.length,
            itemBuilder: (context, index) {
              final s = _sessions[index];
              return Dismissible(
                key: ValueKey(s.sessionId),
                direction: s.canExtend(DateTime.now())
                    ? DismissDirection.horizontal
                    : DismissDirection.endToStart,
                background: const RecentExtendBackground(),
                secondaryBackground: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    color: palette.dangerBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.delete_outline,
                        color: palette.danger,
                        size: 22,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        context.l10n.delete,
                        style: TextStyle(
                          color: palette.danger,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                confirmDismiss: (direction) async {
                  if (direction == DismissDirection.startToEnd) {
                    await extendRecentWithFeedback(
                      context,
                      () => widget.flow.extendRecentSession(s.sessionId),
                    );
                    await _loadPage(page: _currentPage);
                    return false;
                  }
                  return _confirmDeleteItem(context, s);
                },
                onDismissed: (_) async {
                  await widget.flow.deleteSavedSession(s.sessionId);
                  await _loadPage(page: _currentPage);
                },
                child: RecentComparisonCard(
                  session: s,
                  swipeToExtend: false,
                  onExtend: () => widget.flow.extendRecentSession(s.sessionId),
                  onTap: () async {
                    if (widget.onRestoreSession != null) {
                      widget.onRestoreSession!(s.sessionId);
                    } else {
                      await widget.flow.restoreSavedSession(s.sessionId);
                      widget.onOpenResults();
                    }
                  },
                  onDelete: () async {
                    final ok = await _confirmDeleteItem(context, s);
                    if (ok) {
                      await widget.flow.deleteSavedSession(s.sessionId);
                      await _loadPage(page: _currentPage);
                    }
                  },
                ),
              );
            },
          ),
        ),
        if (totalPages > 1)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded, size: 22),
                    onPressed: _currentPage > 1
                        ? () => _loadPage(page: _currentPage - 1)
                        : null,
                    color: palette.textPrimary,
                    disabledColor: palette.disabledFg,
                    splashRadius: 18,
                  ),
                  const SizedBox(width: 4),
                  for (
                    int p = (_currentPage - 1).clamp(
                      1,
                      (totalPages - 2).clamp(1, totalPages),
                    );
                    p <=
                        (_currentPage + 1).clamp(
                          3.clamp(1, totalPages),
                          totalPages,
                        );
                    p++
                  ) ...[
                    InkWell(
                      onTap: () => _loadPage(page: p),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p == _currentPage
                              ? DytavaColors.primary
                              : palette.surfaceMuted,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$p',
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 13,
                            fontWeight: p == _currentPage
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: p == _currentPage
                                ? Colors.white
                                : palette.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    if (p < totalPages) const SizedBox(width: 6),
                  ],
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded, size: 22),
                    onPressed: _currentPage < totalPages
                        ? () => _loadPage(page: _currentPage + 1)
                        : null,
                    color: palette.textPrimary,
                    disabledColor: palette.disabledFg,
                    splashRadius: 18,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _showRetentionHelpDialog(BuildContext context) async {
    final isVi = context.l10n.isVietnamese;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isVi ? 'Chính sách lưu lịch sử' : 'History retention'),
        content: Text(
          isVi
              ? '• Phiên đối chiếu được lưu tối đa 7 ngày trên máy.\n'
                '• Ứng dụng nhắc trước 6 giờ khi phiên sắp hết hạn.\n'
                '• Thao tác gia hạn (+4 ngày) chỉ khả dụng khi phiên đến gần hạn.'
              : '• Saved sessions are kept for 7 days on your device.\n'
                '• You will receive a 6-hour warning before expiration.\n'
                '• Extend (+4 days) is available only when a session nears expiry.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isVi ? 'Đã hiểu' : 'Got it'),
          ),
        ],
      ),
    );
  }
}
