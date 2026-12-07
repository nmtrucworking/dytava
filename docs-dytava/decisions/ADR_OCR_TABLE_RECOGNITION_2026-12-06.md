# ADR — Adaptive table recognition and evidence-based model adoption

Date: 2026-12-06. Status: implementation decision for the current OCR extension;
research acceptance and full Input Contract 0.2 migration remain open.

The approved strategy expands the existing OCR module in place. Keep UDG3.1
independent of text recognition and structure inference runtimes. Preserve the
original artifact, raw recognizer lexemes and user review receipts. Never infer
missing data or repair OCR using the comparison source.

Use a conservative continuous-line detector plus exclusive token assignment for
ruled tables, recognizing only rectangular merged regions from decisive missing
internal border segments. Preserve geometric reconstruction as fallback and surface
structure disagreement in review. Model spans/headers explicitly and validate
coverage/non-overlap. Do not silently flatten complex spans into repeated values.
Merged header values form multi-level column paths after the user selects the
header band. Merges in data or crossing that band require explicit splitting; do
not copy a merged value into covered body cells.

Confidence is multidimensional and unknown values remain unknown. Semantic rules
focus user review without modifying values. Selective recognition returns a
suggestion requiring an explicit save. Cancel/dispose invalidates asynchronous
results; native work may still finish before cleanup.

ML Kit Latin remains the production default. A build-time opt-in candidate now
integrates checksum-locked PP-OCRv6 Tiny and SLANet_plus ONNX assets with the pinned
official SDK. Native forward passes have passed on an API 35 ARM64 emulator; this
is not physical-device or accuracy acceptance. The model pack exceeds the 8 MB
model target, so it is not enabled in normal builds. Size,
accuracy and latency targets in the strategy are acceptance goals, not observed
results. No new model is bundled based on unverified size/version claims.

Perspective crops now use a true homography shared by pixel sampling and source
coordinate mapping. Long/wide ML Kit frames use sequential overlapping tiles;
conflicting overlap readings remain raw alternatives and require review. Current
mobile handoff validates header/data receipts and emits image capability losses.
Full target 0.2 wire-schema migration and strict unknown-region annotation remain
open and are not claimed complete by these local checks.

The 30-item research and implementation backlog is unified; current completion
and remaining dependencies are tracked in [the implementation record](../../research/ocr/README.md).
This ADR does not assert that dataset collection, training, GriTS, device tests,
APK budgets, expanded SRS/NFR or schema migration have passed.
