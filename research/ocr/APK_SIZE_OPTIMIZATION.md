# Installed Storage & ARM64 APK Optimization — 06/12/2026

## Why the 18.6 MB compressed APK was worse on disk

The earlier `useLegacyPackaging=true` build compressed `.so` files inside the APK
to **18.605 MB**, but Android had to extract **33.475 MB** of native libraries onto
disk during installation. Measured via Android's `StorageStatsManager.queryStatsForUid`,
the installed footprint was **55.321 MB** (`app_bytes`) / **55.767 MB** (`total_bytes`).

## Real installed storage reduction (measured on Android emulator)

| Metric | Legacy compact APK (`useLegacyPackaging=true`) | Optimized APK (`useLegacyPackaging=false`, `app.dytava.mobile`, 08/12/2026) | Delta |
| --- | ---: | ---: | ---: |
| `base_apk_bytes` | 18.605 MB | 35.546 MB | +16.941 MB |
| `extracted_native_library_bytes` | 33.475 MB | **0.000 MB** | **-33.475 MB** |
| **`app_bytes` (installed app)** | **55.321 MB** | **37.454 MB** | **-17.867 MB (-32.3%)** |
| `data_bytes_including_cache` | 0.446 MB | 0.434 MB | -0.012 MB |
| **`total_bytes` (app + data)** | **55.767 MB** | **37.888 MB** | **-17.879 MB (-32.1%)** |

Evidence files:
- Before: [installed-storage-before.json](installed-storage-before.json)
- After: [installed-storage-after.json](installed-storage-after.json)
- APK contents & hashes: [apk-size-optimization.json](apk-size-optimization.json)

## What changed

1. **Zero extracted native library duplication (`useLegacyPackaging=false` default)**:
   Android memory-maps uncompressed page-aligned `.so` libraries directly from
   `base.apk`, eliminating the 33.475 MB extracted copy on disk.
2. **Removed unused `libsqlite3.so` (-1.732 MB)**:
   Excluded `**/libsqlite3.so` in `mobile/android/app/build.gradle` (Android uses
   the system SQLite via `sqflite`; `sqflite_common_ffi` is only for desktop/host
   tests) and tightened `ComparisonDatabase` so Android release never routes to FFI.
3. **Tree-shook unused image decoders in `libapp.so` (-0.131 MB)**:
   Replaced `img.findDecoderForData(rawBytes)` in `ocr_image_preprocessor.dart`
   with direct `PngDecoder` / `JpegDecoder` checks so Dart AOT omits unused format
   decoders.
4. **Removed 5 unused fallback/mono font weights (-0.690 MB uncompressed)**:
   Kept `Inter.ttf` (variable font, weights 400–700) plus Regular + Bold of
   `BeVietnamPro` (required for Vietnamese PDF export) and `IBMPlexMono`.
5. **Kept `--split-debug-info` without `--obfuscate`**:
   Moves Dart debug symbols into `app-arm64-v8a-release-symbols.zip` while
   preserving `runtimeType` names used by `AppLocalizations`.

## Remaining breakdown & hard floor with bundled offline OCR

Current uncompressed APK breakdown (**37.718 MB** total, **35.546 MB** APK, package `app.dytava.mobile`, debug-signed fallback when `mobile/android/key.properties` is not configured):
- `lib/arm64-v8a/libflutter.so`: **11.763 MB** (fixed Flutter ARM64 engine)
- `lib/arm64-v8a/libmlkit_google_ocr_pipeline.so` + `assets/mlkit-google-ocr-models/`: **~12.55 MB** (bundled offline ML Kit Latin OCR — required by `NFR-OPS-01` for first-install airplane-mode OCR)
- `lib/arm64-v8a/libapp.so`: **8.652 MB** (Dart AOT code)
- `classes.dex` + `classes2.dex`: **~1.86 MB** uncompressed (~0.82 MB compressed)
- Fonts, SVGs, PNG/WebP, resources: **~2.56 MB** uncompressed (~1.3 MB compressed)

To drop installed storage significantly further (to **~24–25 MB**), the only large
lever remaining is switching ML Kit Text Recognition from the bundled model to
Google Play Services unbundled OCR (`play-services-mlkit-text-recognition`),
which removes **~12.55 MB** from the app at the cost of requiring Google Play
Services and a one-time model download (changing `NFR-OPS-01`).

## Reproduce

From `mobile/`:

```sh
python3 tool/build_compact_apk.py --report ../research/ocr/apk-size-optimization.json
```

To explicitly build the smaller-download / larger-installed legacy compressed APK:

```sh
python3 tool/build_compact_apk.py --legacy-compact-apk --max-mb 20
```
