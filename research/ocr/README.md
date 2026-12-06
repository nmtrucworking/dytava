# DYTAVA Table Recognition — implementation and evidence

Updated: 2026-12-06. One integrated backlog; this is **not** a completed 30/30
acceptance report. Production text recognition remains bundled ML Kit Latin.

## Executable implementation

- `mobile/lib/ocr/application/adaptive_router.dart`: choose continuous ruled-grid
  assignment when every token has an unambiguous cell; otherwise preserve the
  geometric proposal and flag disagreement. An explicit column override wins.
- `table_structure.dart`, `table_graph.dart`: validate complete slot coverage,
  logical and physical non-overlap, spans, adjacency and hierarchical headers.
  These models can represent merged cells; automatic merged-cell recognition and
  lossless multi-level-header import are **not** enabled by this change.
- `cell_assignment.dart`: row buckets, exclusive token ownership, explicit
  missing/ambiguous token lists, multiline text, located empty cells. A region
  without text is `missingDetection`, not proof of a genuinely blank cell.
- `semantic_risk_validator.dart`: advisory O/0 and l/1 ambiguity, ambiguous dates,
  negative/scientific/percentage values, locale ambiguity. No source rewriting,
  numeric coercion, or use of the comparison workbook to repair OCR.
- `OcrSession`: immutable source bytes, SHA-256, timeout/input/token/cell budgets,
  stale-result suppression after cancel/dispose/crop changes, selective cell OCR
  returning an explicit suggestion. Cancellation suppresses publication; native
  ML Kit processing already started cannot be physically interrupted here.
- Source-image overlay and per-cell warnings in review; a cell retry only changes
  the edit field. Saving requires user action. Bulk table approval remains an
  explicit user action with receipts for every cell.
- Production OCR import bypasses `DemoInputPort`. Frozen data values carry source
  polygon, geometry, engine and receipt. Content digest binding also rejects a
  previously committed table after edits are re-confirmed without a new commit.
- Preprocessing validates PNG/JPEG dimensions before pixel-buffer allocation,
  enforces 12 MP, rejects degenerate/crossing crop corners, retains exact current
  bilinear geometry. This is **not** a new homography/deskew/CLAHE implementation.

Confidence dimensions are separate optional diagnostic values. Unknown values
remain null. No calibration dataset or calibrated probability is claimed. Image
contrast/clipped-pixel diagnostics do not prove blur, shadow or missing-content
detection, and are not an automatic retake gate.

## Verification record

[Measured local verification](verification.json): static analysis clean, 192 mobile
tests (including 35 OCR), 18 Core tests, 4 evaluator tests and the updated review
widget passed. ARM64 split APK built at 39.2 decimal MB with arm64-v8a as its only
native ABI. The unsplit build was 57.9 MB due to transitive ML Kit native libraries
for other ABIs. The 40 MB ceiling passes; the 30 MB target does not. This records
local software checks and APK packaging, not model accuracy or device acceptance.

## Reproducible checks

From `mobile/`:

```sh
flutter analyze --no-pub
flutter test --reporter expanded
flutter build apk --release --target-platform android-arm64 --split-per-abi
python3 tool/run_ocr_device_test.py --device DEVICE_ID
```

Run Flutter test and build commands sequentially: both regenerate plugin metadata.
Use `--split-per-abi`: `--target-platform android-arm64` alone can still package
ML Kit transitive native libraries for x86_64 and armeabi-v7a.
The Android release configuration currently uses the repository's debug signing;
a successful local release build is not a production-signed distribution.

From `packages/excelcompare_core/`: `dart test --reporter expanded`.
From repository root:

```sh
python3 -m unittest discover -s research/ocr/benchmark -p 'test_*.py'
python3 research/ocr/benchmark/evaluate.py ground_truth.jsonl predictions.jsonl --split test --output metrics.json
```

Evaluator input has one sample per line:

```json
{"id":"sample-1","document_id":"source-1","template_id":"template-1","split":"test","image_sha256":"ACTUAL_IMAGE_SHA256","cells":[{"row":0,"column":0,"text":"000123","numeric":false,"row_span":1,"column_span":1,"polygon":[[0,0],[100,0],[100,30],[0,30]]}]}
```

Predictions require `id` and `cells` with the same cell schema. Include every blank
anchor cell explicitly. Covered positions of spans are not additional cells.
Missing and extra cells are penalized; cell exact match compares values at the
annotated anchor address, while whole-table match also requires correct spans.
Text comparison uses NFC only, retaining leading
zeros and separator differences. Numeric flags come from ground truth, not OCR.
Null category metrics mean no evidence, not a perfect score. Polygon coverage is
only presence coverage, not full provenance validation or geometric accuracy.
GriTS is not approximated by CellEM; it requires the upstream metric and measured
structure predictions. The `pareto` helper requires measured accuracy/latency/RAM/APK
values on the same dataset and device.

Dataset audit detects cross-split document/template/hash reuse. Hashes and source
identities must be generated and verified by the dataset producer. Pixel and
perceptual duplicate detection, license review, real/synthetic reporting and
annotation verification remain mandatory before accepting external datasets.

## Unified backlog status

| ID | Status and remaining evidence |
| --- | --- |
| OCR-01 | Existing 24-test OCR baseline ran successfully; device latency/RAM and pre-change APK baseline not measured |
| OCR-02 | Pending verified Paddle model artifacts, license, tokenizer, preprocessing/output contract and native inference |
| OCR-03 | Pending SLANet/teacher artifacts, decoding and runtime validation |
| OCR-04 | Partial: allocation/crop guards; adaptive enhancement/deskew/shadow removal pending |
| OCR-05 | Partial: contrast/clipping diagnostics; calibrated quality/retake assessment pending |
| OCR-06 | Implemented conservative ruled/geometric router; learned structure routing pending |
| OCR-07 | Added continuous-line geometry and fallback; camera/irregular-border evaluation pending |
| OCR-08 | Domain graph and span validation implemented; learned graph reconstruction pending |
| OCR-09 | Domain representation implemented; automatic merges and multi-level-header import/UI pending |
| OCR-10 | Adaptive tiling/overlap deduplication pending |
| OCR-11 | Implemented exclusive region assignment and unassigned-token reporting |
| OCR-12 | Partial: optional confidence dimensions; calibration pending |
| OCR-13 | Implemented bounded cell retry as a reviewed suggestion; measured benefit pending |
| OCR-14 | Implemented advisory semantic rules; column-context/sum/key validators pending |
| OCR-15 | Existing NFC and Vietnamese regression tests preserved; corpus-level recognition evaluation pending |
| OCR-16 | Existing reviewed `InputSnapshot` bridge preserved; full Input Contract 0.2 migration pending |
| OCR-17 | Removed OCR demo storage; per-value evidence and content binding added; complete contract migration pending |
| OCR-18 | Added warnings, original-image overlay, next-risk navigation, retry and cancellation; multi-table/merge editor pending |
| OCR-19 | Dataset schema/audit tooling provided; 5,000 annotated samples not collected |
| OCR-20 | Dataset imports/license validation pending |
| OCR-21 | Training/distillation/quantization pending data and artifacts |
| OCR-22 | ONNX runtime integration/optimization pending model validation |
| OCR-23 | No new inference dependency/model shipped; measured APK budget remains an acceptance gate |
| OCR-24 | Pending physical Android device (none connected during implementation) |
| OCR-25 | Evaluation tooling added; B00–B11/REF and ablation runs pending |
| OCR-26 | Pareto helper implemented; measured configurations and pruning decision pending |
| OCR-27 | Core/mobile regression commands recorded; results in verification evidence |
| OCR-28 | INP-012 and implementation ADR synchronized; expanded SRS/NFR and contract migration pending |
| OCR-29 | Added input guards/cancel/stale-result tests; offline device/privacy/stress verification pending |
| OCR-30 | ARM64 split APK built: 39.2 MB, only arm64-v8a; below 40 MB ceiling, above 30 MB target; production signing/device acceptance pending |

## Model integration gate

The pasted strategy's model versions, sizes and deployment claims are hypotheses
until verified from official artifacts. Official-source browsing failed in this
session. No PP-OCRv6/SLANet model, substitute output, no-op native bridge, new
runtime dependency or automatic model download is presented as working inference.
Before activation record artifact URL/license/SHA-256, tensor shape/dtype,
normalization/resize/token vocabulary, decoder, quantization comparison and
measured device accuracy/RAM/latency/APK delta. Keep ML Kit as baseline until an
actual candidate demonstrates an acceptable accuracy/resource tradeoff.
