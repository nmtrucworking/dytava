import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:excelcompare_core/excelcompare_core.dart';
import 'package:flutter/material.dart';

import '../../../application/workflow_controller.dart';
import '../../../design_system/design_system.dart';
import '../../../domain/workflow.dart';
import '../../../infrastructure/file_upload_service.dart';
import '../../../ocr/domain/ocr_models.dart';
import '../../../ocr/domain/ocr_session.dart';
import '../../../ocr/infrastructure/ocr_capture_service.dart';
import '../widgets/workflow_common_widgets.dart';
import '../../../l10n/app_localizations.dart';

class PreviewScreenView extends StatelessWidget {
  final WorkflowController flow;
  final VoidCallback onOpenOcrReview;
  final VoidCallback onBackToSources;
  const PreviewScreenView({
    super.key,
    required this.flow,
    required this.onOpenOcrReview,
    required this.onBackToSources,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final source = flow.slot(flow.activeSide);
    final snapshot = source.snapshot;
    final info = source.artifact == null
        ? null
        : MobileFileUploadService.info(source.artifact!.privateRef);
    return WorkflowScreenLayout(
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'INPUT / ${source.side == SourceSide.a ? '01' : '02'}',
            style: DytavaTypography.labelSmall.copyWith(
              color: palette.primaryAccent,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.checkYourWorkbooks,
            style: DytavaTypography.displayMedium,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.previewValuesAndTypes,
            style: DytavaTypography.bodyMedium,
          ),
          const SizedBox(height: 16),
          WorkflowSectionCard(
            children: [
              for (final side in SourceSide.values) ...[
                Text(
                  '${side.name.toUpperCase()}  ${flow.slot(side).artifact?.label ?? l10n.noFileSelected}',
                  style: DytavaTypography.titleSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  flow.slot(side).snapshot == null
                      ? l10n.awaitingImport
                      : l10n.rowsAndColumns(
                          flow.slot(side).snapshot!.records.length,
                          flow.slot(side).snapshot!.fields.length,
                        ),
                  style: DytavaTypography.bodySmall,
                ),
                if (side == SourceSide.a) const SizedBox(height: 12),
              ],
            ],
          ),
          if (info != null && info.sheets.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final sheet in info.sheets)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(sheet),
                        selected:
                            (snapshot?.sheetName ?? info.sheetName) == sheet,
                        onSelected: source.busy
                            ? null
                            : (_) => _sheet(source, sheet),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (source.issue != null) WorkflowIssueList(issues: [source.issue!]),
          if (snapshot != null)
            WorkflowSectionCard(
              children: [
                Text(
                  '${snapshot.sheetName ?? l10n.sheet} · ${source.side == SourceSide.a ? (l10n.isVietnamese ? 'Gốc / A' : 'Original / A') : (l10n.isVietnamese ? 'Cập nhật / B' : 'Updated / B')}',
                  style: DytavaTypography.titleSmall,
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.rowsAndColumns(snapshot.records.length, snapshot.fields.length),
                  style: DytavaTypography.bodySmall,
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowHeight: 36,
                    dataRowMinHeight: 36,
                    dataRowMaxHeight: 56,
                    horizontalMargin: 0,
                    columnSpacing: 24,
                    columns: [
                      for (final field in snapshot.fields)
                        DataColumn(
                          label: Text(
                            field.label,
                            style: DytavaTypography.labelSmall,
                          ),
                        ),
                    ],
                    rows: [
                      for (final row in snapshot.records.take(5))
                        DataRow(
                          cells: [
                            for (final field in snapshot.fields)
                              DataCell(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 180,
                                  ),
                                  child: Builder(
                                    builder: (_) {
                                      final cellObj = row.cells[field.id];
                                      if (cellObj != null &&
                                          cellObj.kind == CellKind.image &&
                                          cellObj.imageBytes != null &&
                                          cellObj.imageBytes!.isNotEmpty) {
                                        return Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 28,
                                              height: 28,
                                              padding: const EdgeInsets.all(2),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                border: Border.all(
                                                  color: DytavaColors.border,
                                                ),
                                              ),
                                              child: Image.memory(
                                                Uint8List.fromList(
                                                  cellObj.imageBytes!,
                                                ),
                                                fit: BoxFit.contain,
                                                filterQuality:
                                                    FilterQuality.none,
                                                errorBuilder: (_, _, _) =>
                                                    const Icon(
                                                      Icons.image_outlined,
                                                      size: 16,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                cellObj.imagePlacement ==
                                                        'drawingAnchor'
                                                    ? l10n.placeOverCells
                                                    : l10n.placeInCellBadge,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: DytavaTypography.dataSmall,
                                              ),
                                            ),
                                          ],
                                        );
                                      }
                                      return Text(
                                        cellObj?.rawLexeme ?? '—',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: DytavaTypography.dataSmall,
                                      );
                                    },
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.previewRowsCount(snapshot.records.length.clamp(0, 5), snapshot.records.length),
                  style: DytavaTypography.bodySmall,
                ),
              ],
            ),
          const SizedBox(height: 20),
          WorkflowSectionCard(
            color: palette.primaryContainer,
            border: Border.all(color: Colors.transparent),
            children: [
              Text(l10n.quickCompareTitle, style: DytavaTypography.titleSmall),
              const SizedBox(height: 8),
              Text(
                l10n.autoDetectSheetsColumns,
                style: DytavaTypography.bodyMediumOf(context),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
      bottomBar: StickyBottomBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (source.busy) ...[
              const LinearProgressIndicator(),
              TextButton(
                onPressed: source.cancelling
                    ? null
                    : () => flow.cancelImport(source.side),
                child: Text(l10n.cancelImport),
              ),
            ],
            if (source.state == InputState.selected ||
                source.state == InputState.failed ||
                source.state == InputState.cancelled)
              WorkflowPrimaryButton(
                label: l10n.stageReadFiles,
                onPressed: () => flow.importSource(source.side),
              ),
            if (source.state == InputState.needsReview)
              WorkflowPrimaryButton(
                label: source.review!.cells.isEmpty
                    ? l10n.confirmRangeAndHeader
                    : l10n.reviewRecognition,
                onPressed: source.review!.cells.isEmpty
                    ? () => flow.confirmImport(
                        source.side,
                        expectedBinding: source.binding,
                      )
                    : onOpenOcrReview,
              ),
            WorkflowSecondaryButton(
              label: l10n.backToImportFiles,
              iconAsset: DytavaIcons.back,
              onPressed: source.busy ? null : onBackToSources,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sheet(SourceSlot source, String name) async {
    if (flow.hasWorkbook && flow.inputsReady) {
      flow.selectWorkbookPreview(source.side, name);
      return;
    }
    final artifact = source.artifact!;
    MobileFileUploadService.selectSheet(artifact.privateRef, name);
    await flow.selectSource(
      source.side,
      artifact.format,
      artifact.privateRef,
      artifact.label,
    );
    await flow.importSource(source.side);
    final current = flow.slot(source.side);
    if (current.state == InputState.needsReview &&
        current.review!.cells.isEmpty) {
      await flow.confirmImport(source.side, expectedBinding: current.binding);
    }
  }
}

/// Mobile-native, touch-first 2-step OCR flow (`SCR-04` / `OcrReviewScreenView`):
///
/// 1. **Chọn vùng bảng (Touch BBox & Pinch-to-Zoom)**:
///    - Full-viewport touch canvas where all crop, scale, pan and rotation
///      interactions are performed directly by touch on the image/frame.
///    - Single primary action: `Quét bảng`.
/// 2. **Kiểm tra bảng (Unified Table Review & 1-Tap Import)**:
///    - Evaluates the 4 business states (`noTextDetected`, `textWithoutTable`,
///      `tableDetected`, `processingFailed`).
///    - When a table is detected, displays a clean native table without per-cell
///      radio buttons or blocking cell counters. Tapping any cell opens a bottom
///      sheet to edit text; tapping `Dùng bảng này` confirms and imports in 1 tap.
class OcrReviewScreenView extends StatelessWidget {
  final WorkflowController flow;
  final Set<String> reviewedCells;
  final ValueChanged<String> onToggleCell;
  final VoidCallback onReviewAll;
  final VoidCallback? onConfirmReviewed;
  final VoidCallback? onFinalizedSession;
  final VoidCallback? onSelectAnotherImage;
  final VoidCallback? onStageChanged;

  const OcrReviewScreenView({
    super.key,
    required this.flow,
    required this.reviewedCells,
    required this.onToggleCell,
    required this.onReviewAll,
    required this.onConfirmReviewed,
    this.onFinalizedSession,
    this.onSelectAnotherImage,
    this.onStageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final source = flow.slot(flow.activeSide);
    final privateRef = source.artifact?.privateRef ?? '';
    final session = OcrCaptureService.session(privateRef);
    if (session != null) {
      return _OcrNativeTaskFlowView(
        flow: flow,
        source: source,
        session: session,
        onFinalized: onFinalizedSession,
        onSelectAnotherImage: onSelectAnotherImage,
        onStageChanged: onStageChanged,
      );
    }
    return _buildFixtureReview(context, source);
  }

  Widget _buildFixtureReview(BuildContext context, SourceSlot source) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final cells = source.review?.cells ?? const <ReviewCell>[];
    final allReviewed =
        cells.isNotEmpty && cells.every((c) => reviewedCells.contains(c.id));
    return WorkflowScreenLayout(
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.checkBeforeImporting,
            style: DytavaTypography.displayMedium,
          ),
          const SizedBox(height: 12),
          Text(
            source.artifact?.label ?? l10n.imageSpreadsheet,
            style: DytavaTypography.bodyMediumOf(context),
          ),
          const SizedBox(height: 16),
          WorkflowSectionCard(
            color: palette.modifiedBg,
            border: Border.all(color: Colors.transparent),
            children: [
              Text(l10n.checkOcrTitle, style: DytavaTypography.titleSmall),
              const SizedBox(height: 8),
              Text(
                l10n.reviewOcrHint,
                style: DytavaTypography.bodySmallOf(context),
              ),
            ],
          ),
          Text(
            l10n.cellsNeedReviewCount(cells.length - reviewedCells.length),
            style: DytavaTypography.titleSmall.copyWith(
              color: palette.modified,
            ),
          ),
          const SizedBox(height: 16),
          for (final cell in cells)
            WorkflowSectionCard(
              children: [
                Text(cell.id, style: DytavaTypography.titleSmall),
                const SizedBox(height: 8),
                Text(
                  l10n.recognizedTextLabel(cell.recognizedText),
                  style: DytavaTypography.bodyMedium,
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: reviewedCells.contains(cell.id),
                  onChanged: (_) => onToggleCell(cell.id),
                  title: Text(
                    l10n.confirmThisValue,
                    style: DytavaTypography.titleSmall,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
        ],
      ),
      bottomBar: StickyBottomBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.uncertainCellsNotice,
              style: DytavaTypography.bodySmall,
            ),
            const SizedBox(height: 8),
            WorkflowPrimaryButton(
              label: allReviewed
                  ? l10n.importReviewedValues
                  : l10n.confirmCellsToContinue(cells.length - reviewedCells.length),
              onPressed: allReviewed ? onConfirmReviewed : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _OcrNativeTaskFlowView extends StatefulWidget {
  final WorkflowController flow;
  final SourceSlot source;
  final OcrSession session;
  final VoidCallback? onFinalized;
  final VoidCallback? onSelectAnotherImage;
  final VoidCallback? onStageChanged;

  const _OcrNativeTaskFlowView({
    required this.flow,
    required this.source,
    required this.session,
    this.onFinalized,
    this.onSelectAnotherImage,
    this.onStageChanged,
  });

  @override
  State<_OcrNativeTaskFlowView> createState() => _OcrNativeTaskFlowViewState();
}

class _OcrNativeTaskFlowViewState extends State<_OcrNativeTaskFlowView> {
  /// Normalized `[0, 1]` bounding box for the table region on the image itself.
  Rect _bbox = const Rect.fromLTRB(0.03, 0.04, 0.97, 0.96);
  int _quarterTurns = 0;
  bool _flipHorizontal = false;
  bool _flipVertical = false;
  final TransformationController _zoomController = TransformationController();
  double _zoomScale = 1.0;
  int _riskCursor = 0;

  /// Projects the overlay [_bbox] (which sits in the unzoomed fitted image
  /// coordinate space `[0, 1]`) back through any active pan/zoom transform on
  /// [_zoomController] into the true `[0, 1]` image coordinates.
  Rect _resolveNormalizedImageBbox(Rect fittedImgRect) {
    final matrix = _zoomController.value;
    if (matrix.isIdentity() ||
        fittedImgRect.width <= 0 ||
        fittedImgRect.height <= 0) {
      return _bbox;
    }
    final inv = Matrix4.tryInvert(matrix);
    if (inv == null) return _bbox;
    final screenLeft = fittedImgRect.left + _bbox.left * fittedImgRect.width;
    final screenTop = fittedImgRect.top + _bbox.top * fittedImgRect.height;
    final screenRight = fittedImgRect.left + _bbox.right * fittedImgRect.width;
    final screenBottom = fittedImgRect.top + _bbox.bottom * fittedImgRect.height;
    final tl = MatrixUtils.transformPoint(inv, Offset(screenLeft, screenTop));
    final br = MatrixUtils.transformPoint(inv, Offset(screenRight, screenBottom));
    final nl = ((tl.dx - fittedImgRect.left) / fittedImgRect.width).clamp(
      0.0,
      0.95,
    );
    final nt = ((tl.dy - fittedImgRect.top) / fittedImgRect.height).clamp(
      0.0,
      0.95,
    );
    final nr = ((br.dx - fittedImgRect.left) / fittedImgRect.width).clamp(
      nl + 0.05,
      1.0,
    );
    final nb = ((br.dy - fittedImgRect.top) / fittedImgRect.height).clamp(
      nt + 0.05,
      1.0,
    );
    return Rect.fromLTRB(nl, nt, nr, nb);
  }

  @override
  void initState() {
    super.initState();
    _quarterTurns = widget.session.settings.quarterTurns;
    _flipHorizontal = widget.session.settings.flipHorizontal;
    _flipVertical = widget.session.settings.flipVertical;
    widget.session.addListener(_notifyStageChange);
    if (widget.session.processed == null && !widget.session.busy) {
      unawaited(widget.session.runPreprocessPreview());
    }
  }

  @override
  void didUpdateWidget(covariant _OcrNativeTaskFlowView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      oldWidget.session.removeListener(_notifyStageChange);
      widget.session.addListener(_notifyStageChange);
      _quarterTurns = widget.session.settings.quarterTurns;
      _flipHorizontal = widget.session.settings.flipHorizontal;
      _flipVertical = widget.session.settings.flipVertical;
    }
  }

  @override
  void dispose() {
    _zoomController.dispose();
    widget.session.removeListener(_notifyStageChange);
    super.dispose();
  }

  void _setZoom(double targetScale) {
    final clamped = targetScale.clamp(1.0, 4.0);
    setState(() {
      _zoomScale = clamped;
      _zoomController.value = Matrix4.diagonal3Values(clamped, clamped, 1.0);
    });
  }

  void _applyImageTransform({
    int? quarterTurns,
    bool? flipHorizontal,
    bool? flipVertical,
  }) {
    setState(() {
      if (quarterTurns != null) _quarterTurns = quarterTurns % 4;
      if (flipHorizontal != null) _flipHorizontal = flipHorizontal;
      if (flipVertical != null) _flipVertical = flipVertical;
    });
    unawaited(
      widget.session.updatePreprocess(
        widget.session.settings.copyWith(
          quarterTurns: _quarterTurns,
          flipHorizontal: _flipHorizontal,
          flipVertical: _flipVertical,
          clearCorners: true,
        ),
      ),
    );
  }

  void _notifyStageChange() {
    widget.onStageChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        if (session.busy || session.stage == OcrPipelineStage.recognizing) {
          return _buildLoadingView();
        }
        if (session.stage == OcrPipelineStage.preprocess) {
          return _buildFullViewportBboxView(context, session);
        }
        return _buildUnifiedTableReviewView(context, session);
      },
    );
  }

  // ===========================================================================
  // Loading View
  // ===========================================================================

  Widget _buildLoadingView() {
    final palette = context.dytavaColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(strokeWidth: 2.6),
            ),
            const SizedBox(height: 16),
            Text(
              context.l10n.ocrScanningTable,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
            TextButton(
              key: const ValueKey('ocr-cancel-recognition'),
              onPressed: widget.session.cancelRecognition,
              child: Text(context.l10n.cancel),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SCREEN 1: Direct-Manipulation Touch BBox Canvas (No text paragraphs, no buttons for crop/scale)
  // ===========================================================================

  Widget _buildFullViewportBboxView(BuildContext context, OcrSession session) {
    final imageBytes = session.processed?.pngBytes ?? session.rawBytes;
    final geom = session.processed?.geometry;
    final imageAspectRatio = geom != null && geom.outputHeight > 0
        ? geom.outputWidth / geom.outputHeight
        : null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvasWidget = Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Stack(
            children: [
              Positioned.fill(
                child: _InteractiveTableBboxSelector(
                  key: const ValueKey('ocr-bbox-selector'),
                  imageBytes: imageBytes,
                  imageAspectRatio: imageAspectRatio,
                  bbox: _bbox,
                  zoomController: _zoomController,
                  onChanged: (next) => setState(() => _bbox = next),
                  onRotateGesture: () => _applyImageTransform(
                    quarterTurns: (_quarterTurns + 1) % 4,
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC0F172A),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Wrap(
                      spacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        IconButton(
                          key: const ValueKey('ocr-rotate-button'),
                          tooltip: 'Xoay 90°',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _applyImageTransform(
                            quarterTurns: (_quarterTurns + 1) % 4,
                          ),
                          icon: const Icon(
                            Icons.rotate_90_degrees_cw_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('ocr-flip-horizontal-button'),
                          tooltip: context.l10n.ocrFlipHorizontal,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _applyImageTransform(
                            flipHorizontal: !_flipHorizontal,
                          ),
                          icon: Icon(
                            Icons.flip_rounded,
                            color: _flipHorizontal
                                ? DytavaColors.sourceBlue
                                : Colors.white,
                            size: 19,
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('ocr-flip-vertical-button'),
                          tooltip: context.l10n.ocrFlipVertical,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _applyImageTransform(
                            flipVertical: !_flipVertical,
                          ),
                          icon: Transform.rotate(
                            angle: math.pi / 2,
                            child: Icon(
                              Icons.flip_rounded,
                              color: _flipVertical
                                  ? DytavaColors.sourceBlue
                                  : Colors.white,
                              size: 19,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('ocr-zoom-out-button'),
                          tooltip: context.l10n.ocrZoomOut,
                          visualDensity: VisualDensity.compact,
                          onPressed: _zoomScale > 1.0
                              ? () => _setZoom(_zoomScale - 0.5)
                              : null,
                          icon: const Icon(
                            Icons.zoom_out_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('ocr-zoom-in-button'),
                          tooltip: context.l10n.ocrZoomIn,
                          visualDensity: VisualDensity.compact,
                          onPressed: _zoomScale < 4.0
                              ? () => _setZoom(_zoomScale + 0.5)
                              : null,
                          icon: const Icon(
                            Icons.zoom_in_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('ocr-zoom-reset-button'),
                          tooltip: context.l10n.ocrZoomReset,
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            _setZoom(1.0);
                            setState(() {
                              _bbox = const Rect.fromLTRB(
                                0.03,
                                0.04,
                                0.97,
                                0.96,
                              );
                            });
                          },
                          icon: const Icon(
                            Icons.center_focus_strong_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        final bottomBar = StickyBottomBar(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: WorkflowPrimaryButton(
            key: const ValueKey('ocr-confirm-bbox-scan-button'),
            label: context.l10n.scanTable,
            onPressed: () {
              final maxW = (constraints.maxWidth - 32).clamp(1.0, 10000.0);
              final maxH =
                  ((constraints.hasBoundedHeight
                              ? constraints.maxHeight - 76
                              : 420.0) -
                          12)
                      .clamp(1.0, 10000.0);
              final fitted = _InteractiveTableBboxSelectorState.computeFittedRect(
                maxW,
                maxH,
                imageAspectRatio,
              );
              session.confirmTableBboxAndRecognize(
                normalizedBbox: _resolveNormalizedImageBbox(fitted),
                quarterTurns: _quarterTurns,
                flipHorizontal: _flipHorizontal,
                flipVertical: _flipVertical,
              );
            },
          ),
        );

        if (constraints.hasBoundedHeight) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: canvasWidget),
              bottomBar,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 420, child: canvasWidget),
            bottomBar,
          ],
        );
      },
    );
  }

  // ===========================================================================
  // SCREEN 2: Unified Table Review (4 Business States + 1-Tap Import)
  // ===========================================================================

  Widget _buildUnifiedTableReviewView(
    BuildContext context,
    OcrSession session,
  ) {
    final l10n = context.l10n;
    final isTableDetected =
        session.detectionState == OcrDetectionState.tableDetected;
    return WorkflowScreenLayout(
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      content: switch (session.detectionState) {
        OcrDetectionState.noTextDetected =>
          _buildEmptyStructureState(
            context,
            session,
            title: l10n.noTableDetected,
            description: l10n.noTableFoundDesc,
          ),
        OcrDetectionState.textWithoutTable =>
          _buildEmptyStructureState(
            context,
            session,
            title: l10n.noTableDetected,
            description: l10n.textFoundNoTableDesc,
          ),
        OcrDetectionState.processingFailed =>
          _buildProcessingFailedState(context, session),
        OcrDetectionState.tableDetected =>
          _buildCleanEditableTable(context, session),
      },
      bottomBar: isTableDetected
          ? StickyBottomBar(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: WorkflowPrimaryButton(
                key: const ValueKey('ocr-approve-and-import-button'),
                label: l10n.useThisTable,
                onPressed: session.grid.cellCount > 0
                    ? () => _approveAndImport(context, session)
                    : null,
              ),
            )
          : null,
    );
  }

  Widget _buildEmptyStructureState(
    BuildContext context,
    OcrSession session, {
    required String title,
    required String description,
  }) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCompactSourceRow(context, session),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.subtleBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Icon(
                  Icons.table_rows_outlined,
                  size: 32,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontSize: 14.5,
                  color: palette.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              WorkflowPrimaryButton(
                key: const ValueKey('ocr-select-another-image'),
                label: l10n.chooseAnotherImage,
                onPressed: widget.onSelectAnotherImage,
              ),
              WorkflowSecondaryButton(
                key: const ValueKey('ocr-create-manual-table'),
                label: l10n.createManualTable,
                onPressed: () => session.createManualTable(rows: 3, columns: 2),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProcessingFailedState(
    BuildContext context,
    OcrSession session,
  ) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCompactSourceRow(context, session),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.subtleBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 32,
                  color: palette.different,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.cannotRecognizeImage,
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                session.error ?? l10n.cannotRecognizeImageDesc,
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontSize: 14.5,
                  color: palette.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              WorkflowPrimaryButton(
                key: const ValueKey('ocr-retry-recognition'),
                label: l10n.reselectAreaLong,
                onPressed: session.returnToPreprocess,
              ),
              WorkflowSecondaryButton(
                key: const ValueKey('ocr-failed-select-another'),
                label: l10n.chooseAnotherImage,
                onPressed: widget.onSelectAnotherImage,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactSourceRow(BuildContext context, OcrSession session) {
    final palette = context.dytavaColors;
    final processed = session.processed;
    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: palette.subtleBorder),
      ),
      child: InkWell(
        key: const ValueKey('ocr-zoom-source-image'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openSourceImageZoomDialog(context, session),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: palette.subtleBorder),
                ),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                child: processed != null
                    ? Image.memory(
                        processed.pngBytes,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      )
                    : Icon(
                        Icons.image_outlined,
                        size: 18,
                        color: palette.textSecondary,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.l10n.viewSourceImage,
                  style: TextStyle(
                    fontFamily: DytavaTypography.primaryFont,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('ocr-reselect-bbox-button'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: session.returnToPreprocess,
                child: Text(
                  context.l10n.reselectArea,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCleanEditableTable(BuildContext context, OcrSession session) {
    final l10n = context.l10n;
    final palette = context.dytavaColors;
    final grid = session.grid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCompactSourceRow(context, session),
        if (session.error != null)
          Text(session.error!, style: DytavaTypography.bodySmallOf(context)),
        if (session.routing?.reason != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              session.routing!.reason!,
              style: DytavaTypography.bodySmallOf(context),
            ),
          ),
        if (session.unconfirmedFlaggedCount > 0)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton.icon(
                key: const ValueKey('ocr-review-next-risk'),
                icon: const Icon(Icons.fact_check_outlined),
                label: Text(
                  l10n.cellsNeedReviewCount(session.unconfirmedFlaggedCount),
                ),
                onPressed: () => _openNextUnconfirmedRiskCell(context, session),
              ),
              if (session.unconfirmedCleanCellCount > 0)
                TextButton.icon(
                  key: const ValueKey('ocr-confirm-clean-cells'),
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: Text(
                    l10n.confirmCleanCellsAction(
                      session.unconfirmedCleanCellCount,
                    ),
                  ),
                  onPressed: () {
                    session.confirmGridStructure(autoConfirmCleanCells: true);
                  },
                ),
            ],
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.rowColFormat(grid.rowCount, grid.columnCount),
                style: TextStyle(
                  fontFamily: DytavaTypography.primaryFont,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
            ),
            TextButton.icon(
              key: const ValueKey('ocr-adjust-structure-sheet-button'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => _openStructureAdjustmentSheet(context, session),
              icon: const Icon(Icons.tune_rounded, size: 17),
              label: Text(
                l10n.tableStructure,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.subtleBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 40,
              dataRowMinHeight: 44,
              dataRowMaxHeight: 58,
              horizontalMargin: 14,
              columnSpacing: 20,
              columns: [
                const DataColumn(
                  label: Text('#', style: DytavaTypography.labelSmall),
                ),
                for (var c = 0; c < grid.columnCount; c++)
                  DataColumn(
                    label: Text(
                      grid.hasHeader && grid.rowCount > 0
                          ? (session.currentText(OcrCellRef(0, c)).isEmpty
                                ? l10n.columnNumber(c + 1)
                                : session.currentText(OcrCellRef(0, c)))
                          : l10n.columnNumber(c + 1),
                      style: DytavaTypography.labelSmall,
                    ),
                  ),
              ],
              rows: [
                for (var r = 0; r < grid.rowCount; r++)
                  DataRow(
                    color: WidgetStatePropertyAll(
                      r < grid.headerRowCount
                          ? palette.primaryContainer
                          : null,
                    ),
                    cells: [
                      DataCell(
                        Text(
                          r < grid.headerRowCount ? l10n.headerLabel : '${r + 1}',
                          style: DytavaTypography.labelSmall,
                        ),
                      ),
                      for (var c = 0; c < grid.columnCount; c++)
                        _buildCleanCell(
                          context,
                          session,
                          OcrCellRef(r, c),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  DataCell _buildCleanCell(
    BuildContext context,
    OcrSession session,
    OcrCellRef ref,
  ) {
    final palette = context.dytavaColors;
    final text = session.currentText(ref);
    final cell = session.grid.cells[ref.row][ref.column];
    if(cell.effectiveState==OcrCellState.mergedCovered) {
      return DataCell(
        Text('↖', semanticsLabel: context.l10n.ocrMergedCellPart),
      );
    }
    final hasWarning = cell.risks.isNotEmpty;
    return DataCell(
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 165),
        child: Text(
          text.isEmpty ? '—' : text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: DytavaTypography.dataSmall.copyWith(
            color: hasWarning ? palette.modified : palette.textPrimary,
            fontWeight: hasWarning ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
      onTap: () => _openCellEditSheet(context, session, ref),
    );
  }

  // ===========================================================================
  // Bottom Sheets & Dialogs
  // ===========================================================================

  Future<void> _openSourceImageZoomDialog(
    BuildContext context,
    OcrSession session, {
    OcrCellRef? ref,
  }) async {
    final processed = session.processed;
    final box = ref == null ? null : session.grid.cells[ref.row][ref.column].box;
    final polygon = box == null || processed == null ? const <OcrPoint>[] :
        processed.geometry.polygonToOriented(box.corners);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 5.0,
                  child: Center(
                    child: processed == null
                        ? Image.memory(session.rawBytes, fit: BoxFit.contain)
                        : AspectRatio(
                            aspectRatio: processed.geometry.orientedWidth /
                                processed.geometry.orientedHeight,
                            child: CustomPaint(
                              foregroundPainter: _OcrSourceCellPainter(polygon,
                                processed.geometry.orientedWidth.toDouble(),
                                processed.geometry.orientedHeight.toDouble()),
                              child: Image.memory(session.rawBytes, fit: BoxFit.fill),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openStructureAdjustmentSheet(
    BuildContext context,
    OcrSession session,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.dytavaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final palette = context.dytavaColors;
          final grid = session.grid;
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.85,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                24 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.l10n.tableStructureTitle,
                    style: TextStyle(
                      fontFamily: DytavaTypography.primaryFont,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.l10n.columnCountLabel,
                          style: TextStyle(
                            fontFamily: DytavaTypography.primaryFont,
                            fontSize: 15,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('ocr-col-decrease'),
                        onPressed: grid.columnCount > 1
                            ? () =>
                                session.reclusterColumns(grid.columnCount - 1)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text(
                        '${grid.columnCount}',
                        style: const TextStyle(
                          fontFamily: DytavaTypography.primaryFont,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('ocr-col-increase'),
                        onPressed: grid.columnCount < 12
                            ? () =>
                                session.reclusterColumns(grid.columnCount + 1)
                            : null,
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: DytavaColors.primary,
                    title: Text(
                      context.l10n.firstRowIsHeader,
                      style: TextStyle(
                        fontFamily: DytavaTypography.primaryFont,
                        fontSize: 15,
                        color: palette.textPrimary,
                      ),
                    ),
                    value: grid.hasHeader,
                    onChanged: session.setHasHeader,
                  ),
                  Row(children: [
                    Expanded(child: Text(context.l10n.ocrHeaderRowsCount)),
                    IconButton(key:const ValueKey('ocr-header-rows-decrease'),
                      onPressed:grid.headerRowCount>0?()=>session.setHeaderRowCount(grid.headerRowCount-1):null,
                      icon:const Icon(Icons.remove_circle_outline)),
                    Text('${grid.headerRowCount}'),
                    IconButton(key:const ValueKey('ocr-header-rows-increase'),
                      onPressed:grid.headerRowCount<grid.rowCount-1?()=>session.setHeaderRowCount(grid.headerRowCount+1):null,
                      icon:const Icon(Icons.add_circle_outline)),
                  ]),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: const ValueKey('ocr-add-row'),
                        onPressed: () => session.insertRow(grid.rowCount),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(context.l10n.addRow),
                      ),
                      OutlinedButton.icon(
                        key: const ValueKey('ocr-add-col'),
                        onPressed: () => session.insertColumn(grid.columnCount),
                        icon: const Icon(Icons.view_column_outlined, size: 18),
                        label: Text(context.l10n.addColumn),
                      ),
                      if (grid.columnCount > 1)
                        OutlinedButton.icon(
                          key: const ValueKey('ocr-merge-last-cols'),
                          onPressed: () =>
                              session.mergeColumnRight(grid.columnCount - 2),
                          icon: const Icon(Icons.merge_type, size: 18),
                          label: Text(context.l10n.mergeLastTwoCols),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  WorkflowPrimaryButton(
                    label: context.l10n.done,
                    onPressed: () => Navigator.pop(sheetContext),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openCellEditSheet(
    BuildContext context,
    OcrSession session,
    OcrCellRef ref,
  ) async {
    final l10n = context.l10n;
    final cell = session.grid.cells[ref.row][ref.column];
    final controller = TextEditingController(text: session.currentText(ref));
    final isHeader = ref.row < session.grid.headerRowCount;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.dytavaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final palette = sheetContext.dytavaColors;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isHeader
                          ? l10n.headerColumnCoordinates(ref.column + 1)
                          : l10n.cellCoordinates(ref.row + 1, ref.column + 1),
                      style: TextStyle(
                        fontFamily: DytavaTypography.primaryFont,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                if (cell.recognizedText != null &&
                    cell.recognizedText!.trim().contains(' '))
                  TextButton(
                    onPressed: () {
                      session.splitCellRight(ref);
                      Navigator.pop(sheetContext);
                    },
                    child: Text(l10n.splitColumn),
                  ),
              ],
            ),
            if (cell.rowSpan>1 || cell.columnSpan>1)
              TextButton.icon(key:ValueKey('ocr-split-merged-$ref'),
                onPressed:(){session.splitMergedCell(ref);Navigator.pop(sheetContext);},
                icon:const Icon(Icons.call_split),
                label:Text(l10n.ocrSplitMergedCell(cell.rowSpan, cell.columnSpan))),
            if (cell.risks.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 140),
                child: SingleChildScrollView(
                  child: Text([
                    for (final risk in cell.risks) '${risk.label}: ${risk.help}',
                  ].join('\n'), style: DytavaTypography.bodySmall),
                ),
              ),
            TextButton.icon(
              key: ValueKey('ocr-cell-source-$ref'),
              onPressed: () => _openSourceImageZoomDialog(context, session, ref: ref),
              icon: const Icon(Icons.image_search),
              label: Text(l10n.viewSourceImage),
            ),
            if (cell.box != null)
              TextButton.icon(
                key: ValueKey('ocr-retry-cell-$ref'),
                icon: const Icon(Icons.document_scanner_outlined),
                label: Text(l10n.ocrRerecognizeCellSuggestion),
                onPressed: () async {
                  try {
                    final suggestion = await session.suggestCellRecognition(ref);
                    if (sheetContext.mounted && suggestion != null) {
                      controller.text = suggestion;
                    }
                  } catch (error) {
                    if (sheetContext.mounted) {
                      DytavaToast.error(sheetContext, '$error');
                    }
                  }
                },
              ),
            const SizedBox(height: 12),
            TextField(
              key: ValueKey('ocr-sheet-input-$ref'),
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: l10n.enterValueHint,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              style: const TextStyle(
                fontFamily: DytavaTypography.primaryFont,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 16),
            WorkflowPrimaryButton(
              key: ValueKey('ocr-sheet-save-$ref'),
              label: l10n.save,
              onPressed: () {
                session.reviewAndSaveCell(ref, controller.text);
                Navigator.pop(sheetContext);
              },
            ),
          ],
        ),
          ),
        ),
      );
      },
    );
  }

  void _openNextUnconfirmedRiskCell(BuildContext context, OcrSession session) {
    final grid = session.grid;
    if (grid.cellCount == 0) return;
    for (var offset = 0; offset < grid.cellCount; offset++) {
      final index = (_riskCursor + offset) % grid.cellCount;
      final r = index ~/ grid.columnCount, c = index % grid.columnCount;
      final ref = OcrCellRef(r, c);
      if (session.requiresExplicitRiskReview(ref) &&
          !session.isCellConfirmed(ref)) {
        _riskCursor = (index + 1) % grid.cellCount;
        _openCellEditSheet(context, session, ref);
        return;
      }
    }
  }

  Future<void> _approveAndImport(
    BuildContext context,
    OcrSession session,
  ) async {
    final artifact = widget.source.artifact;
    if (artifact == null) return;
    try {
      session.approveTableForImport(confirmFlaggedRisks: false);
      if (!session.readyToNormalize && session.unconfirmedFlaggedCount > 0) {
        if (!context.mounted) return;
        final remaining = session.unconfirmedFlaggedCount;
        final l10n = context.l10n;
        final palette = context.dytavaColors;
        final decision = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            key: const ValueKey('ocr-confirm-flagged-risks-dialog'),
            backgroundColor: palette.surface,
            title: Text(l10n.flaggedCellsDialogTitle),
            content: Text(l10n.flaggedCellsDialogBody(remaining)),
            actions: [
              TextButton(
                key: const ValueKey('ocr-dialog-review-cells'),
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l10n.reviewFlaggedCellsIndividually),
              ),
              FilledButton(
                key: const ValueKey('ocr-dialog-confirm-risks'),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(l10n.confirmFlaggedCellsOverride(remaining)),
              ),
            ],
          ),
        );
        if (decision != true) {
          if (context.mounted && decision == false) {
            _openNextUnconfirmedRiskCell(context, session);
          }
          return;
        }
        session.approveTableForImport(confirmFlaggedRisks: true);
      }
      final table = OcrCaptureService.commitFinalized(artifact.privateRef);
      await widget.flow.changeImportConfig(
        widget.source.side,
        ImportConfiguration(
          scopeConfirmed: true,
          ocrRevision: table.gridRevision,
          reviewedCells: {
            for (final e in session.receipts.keys) e.toString(),
          },
        ),
      );
      await widget.flow.importSource(widget.source.side);
      widget.onFinalized?.call();
    } catch (e) {
      if (context.mounted) {
        DytavaToast.error(
          context,
          '$e',
          title: context.l10n.cannotLoadOcrTable,
        );
      }
    }
  }
}

/// Touch-first BBox & Image Zoom/Scale Canvas:
/// - Pinch-to-zoom and pan directly on the image (`InteractiveViewer`).
/// - Two-finger rotation gesture rotates 90° without a text button.
/// - Touch-drag corner L-brackets, edge bars, or pan inside the BBox.
class _InteractiveTableBboxSelector extends StatefulWidget {
  final Uint8List imageBytes;
  final double? imageAspectRatio;
  final Rect bbox;
  final ValueChanged<Rect> onChanged;
  final VoidCallback? onRotateGesture;
  final TransformationController? zoomController;

  const _InteractiveTableBboxSelector({
    super.key,
    required this.imageBytes,
    this.imageAspectRatio,
    required this.bbox,
    required this.onChanged,
    this.onRotateGesture,
    this.zoomController,
  });

  @override
  State<_InteractiveTableBboxSelector> createState() =>
      _InteractiveTableBboxSelectorState();
}

class _InteractiveTableBboxSelectorState
    extends State<_InteractiveTableBboxSelector> {
  static const _minSpan = 0.08;
  static const _imagePadding = 8.0;
  bool _rotatedInGesture = false;

  static Rect computeFittedRect(
    double maxW,
    double maxH,
    double? ratio,
  ) {
    final availW = math.max(1.0, maxW - _imagePadding * 2);
    final availH = math.max(1.0, maxH - _imagePadding * 2);
    if (ratio == null || !ratio.isFinite || ratio <= 0) {
      return Rect.fromLTWH(_imagePadding, _imagePadding, availW, availH);
    }
    double imgW = availW;
    double imgH = imgW / ratio;
    if (imgH > availH) {
      imgH = availH;
      imgW = imgH * ratio;
    }
    final offsetX = _imagePadding + (availW - imgW) / 2;
    final offsetY = _imagePadding + (availH - imgH) / 2;
    return Rect.fromLTWH(offsetX, offsetY, imgW, imgH);
  }

  Rect _fittedImageRect(double maxW, double maxH) =>
      computeFittedRect(maxW, maxH, widget.imageAspectRatio);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth;
          final maxH = constraints.maxHeight;
          final imgRect = _fittedImageRect(maxW, maxH);
          final w = imgRect.width;
          final h = imgRect.height;
          final bbox = widget.bbox;
          final left = imgRect.left + bbox.left * w;
          final top = imgRect.top + bbox.top * h;
          final right = imgRect.left + bbox.right * w;
          final bottom = imgRect.top + bbox.bottom * h;

          return GestureDetector(
            onScaleStart: (_) => _rotatedInGesture = false,
            onScaleUpdate: (details) {
              // Two-finger twist rotates image 90 degrees by touch
              if (!_rotatedInGesture &&
                  details.pointerCount >= 2 &&
                  details.rotation.abs() > math.pi / 5) {
                _rotatedInGesture = true;
                widget.onRotateGesture?.call();
              }
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Pinch-to-zoom & pan directly on the image
                InteractiveViewer(
                  transformationController: widget.zoomController,
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: Padding(
                    padding: const EdgeInsets.all(_imagePadding),
                    child: Image.memory(
                      widget.imageBytes,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
                // Scrim + L-corner BBox frame overlay
                IgnorePointer(
                  child: CustomPaint(
                    painter: _BboxOverlayPainter(
                      rect: Rect.fromLTRB(left, top, right, bottom),
                    ),
                  ),
                ),
                // Interior drag area to move the whole BBox by touch
                Positioned(
                  left: left + 22,
                  top: top + 22,
                  width: (right - left - 44).clamp(0.0, maxW),
                  height: (bottom - top - 44).clamp(0.0, maxH),
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onPanUpdate: (details) {
                      final dx = details.delta.dx / w;
                      final dy = details.delta.dy / h;
                      final bw = bbox.width;
                      final bh = bbox.height;
                      final nl = (bbox.left + dx).clamp(0.0, 1.0 - bw);
                      final nt = (bbox.top + dy).clamp(0.0, 1.0 - bh);
                      widget.onChanged(Rect.fromLTWH(nl, nt, bw, bh));
                    },
                    onDoubleTap: () {
                      // Double-tap resets to full table bounds
                      widget.onChanged(
                        const Rect.fromLTRB(0.03, 0.04, 0.97, 0.96),
                      );
                    },
                  ),
                ),
                // 4 Edge touch targets (Top, Bottom, Left, Right)
                Positioned(
                  left: left + 24,
                  top: top - 20,
                  width: (right - left - 48).clamp(0.0, maxW),
                  height: 40,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (d) {
                      final nt = (bbox.top + d.delta.dy / h).clamp(
                        0.0,
                        bbox.bottom - _minSpan,
                      );
                      widget.onChanged(
                        Rect.fromLTRB(bbox.left, nt, bbox.right, bbox.bottom),
                      );
                    },
                  ),
                ),
                Positioned(
                  left: left + 24,
                  top: bottom - 20,
                  width: (right - left - 48).clamp(0.0, maxW),
                  height: 40,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (d) {
                      final nb = (bbox.bottom + d.delta.dy / h).clamp(
                        bbox.top + _minSpan,
                        1.0,
                      );
                      widget.onChanged(
                        Rect.fromLTRB(bbox.left, bbox.top, bbox.right, nb),
                      );
                    },
                  ),
                ),
                Positioned(
                  left: left - 20,
                  top: top + 24,
                  width: 40,
                  height: (bottom - top - 48).clamp(0.0, maxH),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (d) {
                      final nl = (bbox.left + d.delta.dx / w).clamp(
                        0.0,
                        bbox.right - _minSpan,
                      );
                      widget.onChanged(
                        Rect.fromLTRB(nl, bbox.top, bbox.right, bbox.bottom),
                      );
                    },
                  ),
                ),
                Positioned(
                  left: right - 20,
                  top: top + 24,
                  width: 40,
                  height: (bottom - top - 48).clamp(0.0, maxH),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (d) {
                      final nr = (bbox.right + d.delta.dx / w).clamp(
                        bbox.left + _minSpan,
                        1.0,
                      );
                      widget.onChanged(
                        Rect.fromLTRB(bbox.left, bbox.top, nr, bbox.bottom),
                      );
                    },
                  ),
                ),
                // 4 Corner touch zones (48x48dp invisible hit boxes; visual is L-bracket drawn by painter)
                _buildCornerTouchZone(
                  key: const ValueKey('ocr-bbox-handle-tl'),
                  x: left,
                  y: top,
                  onDrag: (d) {
                    final nl = (bbox.left + d.dx / w).clamp(
                      0.0,
                      bbox.right - _minSpan,
                    );
                    final nt = (bbox.top + d.dy / h).clamp(
                      0.0,
                      bbox.bottom - _minSpan,
                    );
                    widget.onChanged(
                      Rect.fromLTRB(nl, nt, bbox.right, bbox.bottom),
                    );
                  },
                ),
                _buildCornerTouchZone(
                  key: const ValueKey('ocr-bbox-handle-tr'),
                  x: right,
                  y: top,
                  onDrag: (d) {
                    final nr = (bbox.right + d.dx / w).clamp(
                      bbox.left + _minSpan,
                      1.0,
                    );
                    final nt = (bbox.top + d.dy / h).clamp(
                      0.0,
                      bbox.bottom - _minSpan,
                    );
                    widget.onChanged(
                      Rect.fromLTRB(bbox.left, nt, nr, bbox.bottom),
                    );
                  },
                ),
                _buildCornerTouchZone(
                  key: const ValueKey('ocr-bbox-handle-bl'),
                  x: left,
                  y: bottom,
                  onDrag: (d) {
                    final nl = (bbox.left + d.dx / w).clamp(
                      0.0,
                      bbox.right - _minSpan,
                    );
                    final nb = (bbox.bottom + d.dy / h).clamp(
                      bbox.top + _minSpan,
                      1.0,
                    );
                    widget.onChanged(
                      Rect.fromLTRB(nl, bbox.top, bbox.right, nb),
                    );
                  },
                ),
                _buildCornerTouchZone(
                  key: const ValueKey('ocr-bbox-handle-br'),
                  x: right,
                  y: bottom,
                  onDrag: (d) {
                    final nr = (bbox.right + d.dx / w).clamp(
                      bbox.left + _minSpan,
                      1.0,
                    );
                    final nb = (bbox.bottom + d.dy / h).clamp(
                      bbox.top + _minSpan,
                      1.0,
                    );
                    widget.onChanged(
                      Rect.fromLTRB(bbox.left, bbox.top, nr, nb),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCornerTouchZone({
    required Key key,
    required double x,
    required double y,
    required ValueChanged<Offset> onDrag,
  }) {
    return Positioned(
      left: x - 24,
      top: y - 24,
      width: 48,
      height: 48,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) => onDrag(details.delta),
      ),
    );
  }
}

class _BboxOverlayPainter extends CustomPainter {
  final Rect rect;

  const _BboxOverlayPainter({required this.rect});

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    final scrimPaint = Paint()..color = const Color(0x78000000);
    final path = Path()
      ..addRect(full)
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, scrimPaint);

    // Subtle 3x3 alignment grid inside the BBox
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 2; i++) {
      final gx = rect.left + rect.width * i / 3;
      final gy = rect.top + rect.height * i / 3;
      canvas.drawLine(Offset(gx, rect.top), Offset(gx, rect.bottom), gridPaint);
      canvas.drawLine(Offset(rect.left, gy), Offset(rect.right, gy), gridPaint);
    }

    // Thin frame line
    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      borderPaint,
    );

    // Native scanner L-bracket corners (clean mobile camera/scanner feel)
    final cornerPaint = Paint()
      ..color = DytavaColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;
    const arm = 22.0;
    // Top-left
    canvas.drawLine(
      Offset(rect.left, rect.top + arm),
      Offset(rect.left, rect.top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.top),
      Offset(rect.left + arm, rect.top),
      cornerPaint,
    );
    // Top-right
    canvas.drawLine(
      Offset(rect.right - arm, rect.top),
      Offset(rect.right, rect.top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.top),
      Offset(rect.right, rect.top + arm),
      cornerPaint,
    );
    // Bottom-left
    canvas.drawLine(
      Offset(rect.left, rect.bottom - arm),
      Offset(rect.left, rect.bottom),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.bottom),
      Offset(rect.left + arm, rect.bottom),
      cornerPaint,
    );
    // Bottom-right
    canvas.drawLine(
      Offset(rect.right - arm, rect.bottom),
      Offset(rect.right, rect.bottom),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.bottom - arm),
      Offset(rect.right, rect.bottom),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BboxOverlayPainter oldDelegate) =>
      oldDelegate.rect != rect;
}

/// Draw the selected cell on the original oriented image, not a rewritten crop.
class _OcrSourceCellPainter extends CustomPainter {
  const _OcrSourceCellPainter(this.polygon, this.width, this.height);
  final List<OcrPoint> polygon;
  final double width, height;
  @override
  void paint(Canvas canvas, Size size) {
    if (polygon.isEmpty) return;
    final path = Path();
    for (var i = 0; i < polygon.length; i++) {
      final p = polygon[i];
      final x = p.x / width * size.width, y = p.y / height * size.height;
      if (i == 0) { path.moveTo(x,y); } else { path.lineTo(x,y); }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0x44FFB300));
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFB300)
      ..style = PaintingStyle.stroke..strokeWidth = 2);
  }
  @override
  bool shouldRepaint(covariant _OcrSourceCellPainter oldDelegate) =>
      polygon != oldDelegate.polygon || width != oldDelegate.width || height != oldDelegate.height;
}
