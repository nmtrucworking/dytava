<div align="center">

<img src="assets/dytava/brand/svg/dytava-app.svg" alt="Dytava Mobile App Icon" width="76">

# Dytava Mobile (`app.dytava.mobile`)

<p>
  <img src="https://img.shields.io/badge/Flutter-3.x-107C41?style=flat-square&logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Dart-%E2%89%A53.8-185C37?style=flat-square&logo=dart&logoColor=white" alt="Dart">
  <img src="https://img.shields.io/badge/Android-API%2024%E2%80%9336%20(ARM64)-107C41?style=flat-square&logo=android&logoColor=white" alt="Android">
  <img src="https://img.shields.io/badge/APK%20Release-35.55%20MB-185C37?style=flat-square" alt="APK Size">
  <img src="https://img.shields.io/badge/Tests-219%2F219%20PASS-107C41?style=flat-square" alt="Tests">
  <img src="https://img.shields.io/badge/OCR-100%25%20Offline%20ML%20Kit-1F2937?style=flat-square" alt="Offline OCR">
</p>

Ứng dụng di động Dytava triển khai công cụ **so sánh bảng tính ngữ nghĩa** và **OCR bảng hoàn toàn offline** bằng Dart/Flutter native (background isolate + SQLite cục bộ).

</div>

---

## Giao diện chính

<table>
  <tr>
    <td align="center" width="25%"><img src="../reports/papers-latex/figures/hdsd/hdsd_01_home.png" width="180" alt="Home"><br><sub><b>Trang chủ</b></sub></td>
    <td align="center" width="25%"><img src="../reports/papers-latex/figures/hdsd/hdsd_03_import_paired.png" width="180" alt="Import"><br><sub><b>Ghép cặp Sheet</b></sub></td>
    <td align="center" width="25%"><img src="../reports/papers-latex/figures/hdsd/hdsd_05_results_summary.png" width="180" alt="Results"><br><sub><b>Tổng quan kết quả</b></sub></td>
    <td align="center" width="25%"><img src="../reports/papers-latex/figures/hdsd/hdsd_07_change_detail.png" width="180" alt="Detail"><br><sub><b>Chi tiết ảnh/ô</b></sub></td>
  </tr>
</table>

---

## Luồng xử lý cốt lõi

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#E7F3EB','primaryTextColor':'#1F2937','primaryBorderColor':'#107C41','lineColor':'#185C37','secondaryColor':'#F5F8F6','tertiaryColor':'#FFFFFF','fontFamily':'Inter, sans-serif'}}}%%
flowchart LR
    IN["Nguồn A / B\nXLSX · CSV · TSV · PNG/JPG"] --> GUARD{"Preflight\n1 GB · ZIP Bomb · 12 MP"}
    GUARD -->|"Bảng tính"| PARSE["Isolate Parser\nMulti-sheet · In-cell Images"]
    GUARD -->|"Ảnh bảng"| OCR["ML Kit Latin Offline\nHomography · Tiling · Review"]
    PARSE --> CORE["UDG 3.1 + Decimal Core\nPositional · Key · Sequence"]
    OCR -->|"confirmUnflagged / confirmFlagged"| CORE
    CORE --> DB["SQLite (>100k ô)\npersistRaw = false mặc định\nRetention 7 ngày"]
    CORE --> EXP["Export Unicode\nCSV · JSON · PDF Dytava · Merged Diff PDF"]
    DB --> EXP
```

---

## Chức năng đã triển khai và kiểm chứng

- **Nhập nguồn A/B:** XLSX (nhiều worksheet gồm cả sheet ẩn/rỗng, giữ kiểu dữ liệu gốc và đối chiếu byte ảnh nhúng *Place in Cell*), CSV/TSV (streaming UTF-8 chunked parser trong background isolate), và ảnh bảng PNG/JPEG qua OCR offline ML Kit đóng gói sẵn.
- **Review OCR có provenance:** Khoanh vùng/xoay ảnh (homography), tái tạo lưới bảng (tiêu đề nhiều cấp và ô gộp hình chữ nhật), tách biệt xác nhận hàng loạt ô sạch (`confirmUnflaggedCells`) với xác nhận riêng cho ô có cảnh báo rủi ro ngữ nghĩa/cấu trúc hoặc thiếu vùng nhận dạng (`confirmFlaggedCells`).
- **Đối chiếu ngữ nghĩa (`UDG 3.1`):** Ghép theo vị trí địa chỉ ô gốc (`A1, B2...`), theo khóa (bảo toàn khoảng trắng/chữ hoa-thường/số 0 đầu theo policy, phân loại khóa rỗng/trùng thành `RecordUnresolved`), hoặc căn chỉnh chuỗi có thứ tự; so sánh số thập phân chính xác bằng `Decimal`.
- **Kết quả, Lưu trữ và Xuất báo cáo:** Giao diện Sáng / Tối / Theo hệ thống (Material 3 `DytavaPalette`), lọc sai khác trực tiếp trên đĩa cho phiên `>100.000` ô, mặc định `persistRawCellValues = false` (`NFR-PRIV-01`), và xuất đầy đủ **CSV**, **JSON**, **PDF báo cáo Dytava** (`dytavaReportPdf`) và **PDF hợp nhất A/B** (`mergedDiffPdf`).

> Xem quy tắc tương đương web -> mobile (`140` test cases) tại [`docs-dytava/guides/MOBILE_WEB_PARITY.md`](../docs-dytava/guides/MOBILE_WEB_PARITY.md). Nhánh `PP-OCRv6 Tiny + SLANet_plus` chỉ là chế độ thử nghiệm opt-in (`dytavaPaddleOcr=true`), không bật trong bản phát hành mặc định.

---

## Cấu trúc mã nguồn `mobile/`

```text
mobile/
├── lib/
│   ├── main.dart                     # Entrypoint ứng dụng Flutter
│   ├── app/workflow_composition.dart # Composition root / dependency injection
│   ├── application/                  # WorkflowController & state orchestration
│   ├── design_system/                # DytavaColors (Light/Dark), typography, SVG assets, widgets
│   ├── domain/                       # Workbook comparison, word/text diff, smart proposals
│   ├── features/                     # workflow, results, history, export, settings, diagnostics
│   ├── infrastructure/               # SQLite DB, file upload guard, exporters, notifications
│   ├── l10n/                         # Bản địa hóa Tiếng Việt / English
│   └── ocr/                          # Pipeline OCR bảng, table graph, risk validator & session
├── assets/
│   ├── dytava/                       # Figma brand marks, hero illustration, SVG glyphs
│   └── fonts/                        # Inter, Be Vietnam Pro, IBM Plex Mono (OFL)
├── android/                          # Gradle, R8/ProGuard, signing qua key.properties
├── ios/                              # Xcode project (lộ trình P1)
├── test/                             # 31 test files (219+ tests)
├── integration_test/                 # OCR thiết bị thực & Peak RAM benchmark
└── tool/                             # build_compact_apk.py, prepare_paddle_models.py, storage probe
```

---

## Chạy trên macOS bằng VS Code (không cần Android Studio)

**Hướng dẫn đầy đủ:** [`docs-dytava/guides/RUN_PROJECT.md`](../docs-dytava/guides/RUN_PROJECT.md#4-chạy-flutter-mobile-bằng-vs-code--android-emulator-không-android-studio).

Cài Android SDK **Command-line Tools cho Mac ARM**, Android Emulator và system image ARM64, sau đó tạo AVD `Pixel_6a` (`720x1600` HD+ @ `280dpi`, GPU `host` Metal).

```bash
# Terminal 1 — Mở Android Emulator
emulator -avd Pixel_6a -gpu host

# Terminal 2 — Tại thư mục mobile/
flutter pub get
flutter devices
flutter run
```

Trong VS Code: **Flutter: Select Device -> Android emulator -> F5**. Nếu có nhiều thiết bị, dùng `flutter run -d <device-id>`.

> **Nếu gặp `sdkmanager: command not found`:** kiểm tra `find "$HOME/Library/Android/sdk" "$HOME/Downloads" -name sdkmanager -type f 2>/dev/null` và đặt đúng cấu trúc `~/Library/Android/sdk/cmdline-tools/latest/bin/sdkmanager`.

---

## Kiểm thử và Build

Yêu cầu Dart SDK `>=3.8.0 <4.0.0` (theo `pubspec.yaml`). Chạy tại `mobile/`:

```bash
flutter analyze
flutter test
flutter build apk --release --split-per-abi
flutter build apk --release
flutter build apk --debug
```

Tại Home chọn **Bắt đầu so sánh** (`Tap to compare`), chọn hai tệp hoặc thử dữ liệu mẫu.

### Hồ sơ đóng gói ARM64 Release APK (`app.dytava.mobile`)

Chi tiết tại [`research/ocr/APK_SIZE_OPTIMIZATION.md`](../research/ocr/APK_SIZE_OPTIMIZATION.md):

| Cấu hình | Lệnh | Kích thước APK | Sau cài đặt (API 35) | `.so` trích xuất |
| :--- | :--- | :---: | :---: | :---: |
| **Mặc định** (`useLegacyPackaging = false`) | `python3 tool/build_compact_apk.py` | **`35.55 MB`** | **`37.89 MB`** | **`0` byte** |
| **Legacy compact** (`dytavaCompactApk=true`) | `python3 tool/build_compact_apk.py --legacy-compact-apk --max-mb 20` | **`~18.6 MB`** | **`~55.8 MB`** | **`~33.5 MB`** |

- File debug symbols (`app-arm64-v8a-release-symbols.zip`) được xuất cùng thư mục phục vụ giải mã stack trace.
- **Release Signing:** `android/app/build.gradle` tự động nạp khóa từ `mobile/android/key.properties` (xem mẫu `mobile/android/key.properties.example`, không commit lên Git). Khi chưa có `key.properties`, Gradle ghi log rõ ràng và fallback về `signingConfigs.debug` cho môi trường đánh giá đồ án.

---

## Branding và Assets (APK Figma 2026)

- Theme và bảng màu chính thức nằm tại `lib/design_system/dytava_colors.dart` theo chuẩn **Figma 2026 Forest Green (`#107C41` / `#185C37` / `#E7F3EB`)** và **Precision Dark Mode (`#0F1A1C` / `#172325`)**.
- Asset thương hiệu đang sử dụng trong APK nằm tại:
  - App Launcher Icon: `assets/dytava/brand/svg/dytava-app.svg` (khớp `android/app/src/main/res/mipmap-*/ic_launcher.png`)
  - Home & Launch Marks: `assets/dytava/figma/home-logo.svg`, `assets/dytava/figma/launch-mark.svg`
  - Illustrations: `assets/dytava/figma/home-workbooks.png`, `assets/dytava/figma/recent-empty-illustration.webp`
  - Glyph icons đơn sắc: `assets/dytava/icons/svg/glyph/`
- Không dùng asset legacy Lime/Coral hoặc Blue v2.0 cho nhận diện APK hiện hành.

---

## Chính sách thời hạn Recent (7 ngày)

- Phiên đã lưu tự hết hạn sau **7 ngày kể từ lúc lưu**; mở lại phiên không đặt lại thời hạn.
- Trong **6 giờ cuối**, Home và Recent All hiển thị cảnh báo. Vuốt **trái -> phải** hoặc chạm **Giữ thêm 4 ngày** để gia hạn **một lần** (tổng 11 ngày). Vuốt ngược chiều để xóa có xác nhận.
- Recent All giữ đúng **một ghi chú bản xóa gần nhất** (tên 2 tệp, thời điểm tạo/xóa; không giữ dữ liệu ô hay cấu hình).
- Android/iOS lên lịch thông báo cục bộ trước hạn 6 giờ; xin quyền một lần khi có phiên lưu đầu tiên.
- Kiểm tra: `flutter test test/infrastructure/recent_retention_test.dart test/infrastructure/recent_notification_test.dart test/workflow/recent_retention_widget_test.dart test/workflow/history_pagination_and_delete_test.dart`.

---

## Đối chiếu XLSX theo vị trí ô và Giới hạn kỹ thuật

- Khi chọn **Theo vị trí** cho XLSX, mobile so theo địa chỉ ô gốc (`A1, B2...`), bao gồm tiêu đề và ô công thức có cache chuỗi rỗng. Dòng trống không làm dịch vị trí ghép.
- Số được so bằng `Decimal` với dung sai tương đối `1e-12` cộng dung sai tuyệt đối đã cấu hình. Công thức thiếu cache hợp lệ trả về `UNRESOLVED`.
- Ảnh *Place in Cell* được so bytes qua metadata/`richData`/relationships; chưa so pixel/OCR/thumbnail, ảnh nổi chỉ hiển thị cảnh báo. Chi tiết tại [`05_workbook_mapping_and_cell_content.md`](../docs-dytava/specs/engine/05_workbook_mapping_and_cell_content.md).
- **Giới hạn 1 GB:** Cổng kiểm soát `maxFileBytes = 1.000.000.000` byte (`INP-ERR-004`), kiểm tra header/tỷ lệ nén ZIP `> 200:1` và streaming CSV/TSV đã triển khai; tuy nhiên giải nén XLSX, compare engine và export PDF vẫn giữ cấu trúc dữ liệu trong RAM và **chưa được xác minh thực nghiệm end-to-end ở mức 1 GB** trên thiết bị di động.

```bash
# Bộ hồi quy & tệp thật
flutter test test/workflow/worksheet_cell_comparison_test.dart
flutter test test/real_files/workbook_dataset_test.dart
# Từ gốc monorepo:
python3 scripts/validate-real-workbooks.py --check
```

Xem báo cáo kiểm chứng đầy đủ tại [`test-results/mobile-validation/QA_RECHECK_2026-12-08.md`](../test-results/mobile-validation/QA_RECHECK_2026-12-08.md) và [`test-results/mobile-validation/REPORT.md`](../test-results/mobile-validation/REPORT.md).
