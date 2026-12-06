# ADR — Adaptive table recognition and evidence-based model adoption

Date: 2026-12-06. Status: implementation decision for the current OCR extension;
research acceptance and full Input Contract 0.2 migration remain open.

The approved strategy expands the existing OCR module in place. Keep UDG3.1
independent of text recognition and structure inference runtimes. Preserve the
original artifact, raw recognizer lexemes and user review receipts. Never infer
missing data or repair OCR using the comparison source.

Use a conservative continuous-line detector plus exclusive token assignment for
complete ruled tables. Preserve geometric reconstruction as fallback and surface
structure disagreement in review. Model spans/headers explicitly and validate
coverage/non-overlap. Do not silently flatten complex spans into repeated values.
The present rectangular import path requires manual resolution of those layouts.

Confidence is multidimensional and unknown values remain unknown. Semantic rules
focus user review without modifying values. Selective recognition returns a
suggestion requiring an explicit save. Cancel/dispose invalidates asynchronous
results; native work may still finish before cleanup.

ML Kit Latin remains the implemented production recognizer. Paddle/SLANet/ONNX
adoption requires verified model artifacts and measured device evidence. Size,
accuracy and latency targets in the strategy are acceptance goals, not observed
results. No new model is bundled based on unverified size/version claims.

The 30-item research and implementation backlog is unified; current completion
and remaining dependencies are tracked in [the implementation record](../../research/ocr/README.md).
This ADR does not assert that dataset collection, training, GriTS, device tests,
APK budgets, expanded SRS/NFR or schema migration have passed.
