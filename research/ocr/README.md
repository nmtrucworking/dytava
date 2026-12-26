# DYTAVA Table Recognition — Implementation & Evidence

<p>
  <img src="https://img.shields.io/badge/Default%20OCR-ML%20Kit%20Latin%20(Offline)-107C41?style=flat-square" alt="Default OCR">
  <img src="https://img.shields.io/badge/Opt--in%20Research-PP--OCRv6%20Tiny%20%2B%20SLANet__plus-855916?style=flat-square" alt="Opt-in OCR">
  <img src="https://img.shields.io/badge/OCR%20Tests-41%2F41%20PASS-185C37?style=flat-square" alt="OCR Tests">
  <img src="https://img.shields.io/badge/Peak%20PSS-262.92%20MB%20(%3C%20512%20MB)-1F2937?style=flat-square" alt="Peak RAM">
</p>

Updated: 2026-12-06. One integrated backlog; this is **not** a completed 30/30
acceptance report. Production text recognition remains bundled ML Kit Latin. The continuation adds
a working optional PP-OCRv6 Tiny + SLANet_plus Android benchmark build; see
[model integration](ANDROID_MODELS.md) and [native evidence](paddle-device-evidence.json).

## Executable implementation

- `mobile/lib/ocr/application/adaptive_router.dart`: choose continuous ruled-grid
  assignment when every token has an unambiguous cell; otherwise preserve the
  geometric proposal and flag disagreement. An explicit column override wins.
- `table_structure.dart`, `table_graph.dart`: validate complete slot coverage,
  logical and physical non-overlap, spans, adjacency and hierarchical headers.
  Missing internal border segments now produce validated rectangular merged cells.
  Users select the header band; merged header paths become column names without
  duplicating body values. Body merges block import until explicitly split.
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
- Long/wide ML Kit images use bounded overlapping tiles, with exclusive native
  execution and source-coordinate rebasing. Overlap disagreements retain raw
  alternatives and raise cell review risks rather than silently choosing text.
- Import validates source hashes, receipts, all header/data revisions and content
  digests. Frozen tables retain header receipts and image capability losses. This
  improves the current mobile handoff; the complete target 0.2 wire-schema migration
  and required manual region annotation for unknown source polygons remain open.
- Preprocessing validates PNG/JPEG dimensions before pixel-buffer allocation,
  enforces 12 MP, rejects degenerate/crossing crop corners, retains exact current
  sampling geometry. Perspective crops now use a true homography with the same
  mapping for pixel sampling and provenance; full-frame/legacy geometry stays
  bilinear. Deskew/CLAHE/shadow removal remain unfinished.

Confidence dimensions are separate optional diagnostic values. Unknown values
remain null. No calibration dataset or calibrated probability is claimed. Image
contrast/clipped-pixel diagnostics do not prove blur, shadow or missing-content
detection, and are not an automatic retake gate.

## Verification record

[Continuation verification](continuation-verification.json): static analysis clean,
41 OCR module tests passed, plus one native smoke covering Tiny and SLANet on
an ARM64 API 35 emulator. Other mobile/Core/web suites were not rerun in this
continuation. The [earlier baseline record](verification.json) retains its prior
192-mobile/18-Core/4-evaluator run and APK hash as historical evidence.

The latest default ARM64 APK (`app.dytava.mobile`, `useLegacyPackaging=false`) is
**35.546 decimal MB**, with **0.000 MB** extracted native libraries on disk and
**37.454 MB** `app_bytes` (**37.888 MB** `total_bytes`) installed footprint. The
earlier **18.605 decimal MB** build (`useLegacyPackaging=true` optional compact
packaging) compressed `.so` files inside the APK but extracted **33.475 MB** onto
disk during installation (`55.767 MB` total installed footprint).
See [APK optimization](APK_SIZE_OPTIMIZATION.md) and its artifact/installation
[evidence](apk-size-optimization.json). Earlier verification files keep their
historical sizes/hashes from before compact packaging; their APK paths may now
contain the newer build.

The opt-in candidate's historical uncompressed release measured 92.2 MB; see
[candidate size evidence](paddle-apk-evidence.json). Compact packaging now also
applies to future candidate builds, whose size must be measured again; that
candidate is not the default ARM64 APK. A successful native forward pass is not
an accuracy or physical-device acceptance result. Similarly, the measured Release emulator cold start (`823 ms` in baseline
run; `1953 ms` on latest rebuild) and startup `TOTAL PSS` (`82.96–83.79 MB`)
reflect idle/launch memory only. An AOT `--profile` `flutter drive` run on
`emulator-5554` (`peak_ram_benchmark_test.dart`) measured stage-by-stage
`ProcessInfo.currentRss` / `maxRss` over a `225.89 MB` Profile baseline:
ML Kit OCR (`280.59 MB` RSS, peak `329.59 MB`), 50k×2 CSV import
(`298.75 MB` RSS, peak `329.59 MB`), 50k-cell comparison (`342.61 MB` RSS, peak
`349.32 MB`), and 496.9 KB PDF export (`385.22 MB` RSS, peak `420.57 MB`),
with 82 `dumpsys meminfo` samples peaking at `TOTAL PSS 262.92 MB`
(`TOTAL RSS 387.75 MB`) — all under the 512 MB threshold. (An earlier Debug-mode
run had a `410.15 MB` Debug harness baseline and peaked at `615.31 MB` `maxRss` /
`465.60 MB` `TOTAL PSS`.) p50/p95 latency and physical-device stress tests
remain unmeasured.

## Reproducible checks

From `mobile/`:

```sh
flutter analyze --no-pub
flutter test --reporter expanded
python3 tool/build_compact_apk.py --max-mb 20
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
| OCR-02 | Tiny artifacts/license/SHA-256 locked; official Android SDK forward pass verified on API 35 emulator. Small and Latin candidates pending |
| OCR-03 | SLANet_plus ONNX native forward pass and Dart topology decoder integrated; corpus accuracy and teacher models pending |
| OCR-04 | True projective homography and source mapping implemented; deskew/shadow removal/CLAHE pending |
| OCR-05 | Partial: contrast/clipping diagnostics; calibrated quality/retake assessment pending |
| OCR-06 | Ruled/geometric + optional SLANet provider, visible fallback on invalid learned output; measured routing benefits pending |
| OCR-07 | Segment-based ruled topology recognizes rectangular merges; ambiguous broken borders reject to review; camera evaluation pending |
| OCR-08 | Domain graph and span validation implemented; learned graph reconstruction pending |
| OCR-09 | Ruled header merges, multi-row header paths, review controls and explicit data-merge split implemented; broader complex-table corpus pending |
| OCR-10 | Bounded sequential ML Kit tiling, coordinate rebasing and overlap alternatives implemented; long-page device benchmark pending |
| OCR-11 | Implemented exclusive region assignment and unassigned-token reporting |
| OCR-12 | Partial: optional confidence dimensions; calibration pending |
| OCR-13 | Implemented bounded cell retry as a reviewed suggestion; measured benefit pending |
| OCR-14 | Implemented advisory semantic rules; column-context/sum/key validators pending |
| OCR-15 | Existing NFC and Vietnamese regression tests preserved; corpus-level recognition evaluation pending |
| OCR-16 | Header/data receipt binding validated before current `InputSnapshot`; capability losses emitted; full Input Contract 0.2 wire migration pending |
| OCR-17 | Header provenance, content/source/revision checks added; strict missing-region annotation and complete contract migration pending |
| OCR-18 | Added header-row controls, covered-slot display, data-merge split and error feedback; multi-table selection and arbitrary merge editor pending |
| OCR-19 | Dataset schema/audit tooling provided; 5,000 annotated samples not collected |
| OCR-20 | Dataset imports/license validation pending |
| OCR-21 | Training/distillation/quantization pending data and artifacts |
| OCR-22 | Optional ONNX Runtime 1.21.1 + official OpenCV 4.10.0 native integration runs; custom runtime/quantization optimization pending |
| OCR-23 | Default ARM64 APK is 35.546 MB (`useLegacyPackaging=false`, 0 MB extracted native libs, 37.888 MB installed); optional compact (`useLegacyPackaging=true`) was 18.605 MB (55.767 MB installed); optional model/runtime pruning remains pending |
| OCR-24 | API 35 ARM64 emulator native smoke passed: Tiny 4,212 ms, cold model load 274 ms; SLANet 905 ms. Physical device/peak RAM/stress pending |
| OCR-25 | Evaluation tooling added; B00–B11/REF and ablation runs pending |
| OCR-26 | Pareto helper implemented; measured configurations and pruning decision pending |
| OCR-27 | Core/mobile regression commands recorded; results in verification evidence |
| OCR-28 | ADR, INP-012, SRS and NFR implementation/target status synchronized; contract migration pending |
| OCR-29 | Added input guards/cancel/stale-result tests; offline device/privacy/stress verification pending |
| OCR-30 | Updated ARM64 default and opt-in candidate releases built; current sizes/hashes in continuation evidence; production signing and device acceptance pending |

## Model integration gate

Official GitHub/model sources are now accessible. The optional candidate vendors
the official SDK at an immutable commit, locks all model artifact checksums, and
uses real ONNX forward passes. See [Android integration details](ANDROID_MODELS.md).
Its 14,082,973-byte text/structure model pack exceeds the 8 MB model goal before
runtime/dependencies. It remains a benchmark candidate with ML Kit as default.
No model accuracy gain, calibration, quantization benefit or physical-device
acceptance is inferred from a successful forward-pass smoke test.
