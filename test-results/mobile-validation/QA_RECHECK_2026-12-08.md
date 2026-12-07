# Báo Cáo Nghiệm Thu & Khắc Phục QA Release Checklist (08/12/2026)

- **Commit nền đối chiếu:** `b544aea1d7f43591710884bef2aa54cf6895b59c`
- **Gói ứng dụng Android:** `app.dytava.mobile` (`versionName: 1.0.0`, `versionCode: 2001` cho ABI `arm64-v8a`)
- **Phạm vi thực hiện:** Hoàn tất toàn bộ `12/12` hạng mục `P0` + `P1` (`QA-01` → `QA-12`); giữ nguyên `QA-13` và `QA-14` (`P2`) ngoài phạm vi trước hạn bàn giao `09/12/2026` đúng theo khuyến nghị ổn định kiến trúc của báo cáo QA.

---

## 1. Ma trận trạng thái `QA-01` → `QA-14`

| Mã | Mức | Hạng mục | Trạng thái | Bằng chứng mã nguồn & kiểm thử |
| :--- | :---: | :--- | :---: | :--- |
| `QA-01` | **P0** | Mặc định không lưu dữ liệu ô thô (`NFR-PRIV-01`) | **PASS** | `persistRawCellValues = false` mặc định trong `mobile/lib/infrastructure/database/comparison_database.dart`; chỉ bật lưu raw khi `persist_raw_user_explicit == 'true'`; giữ nguyên phân loại `Modified/Added/Removed` và không xóa dữ liệu lịch sử cũ khi nâng cấp. Test: `test/infrastructure/comparison_database_test.dart`, `test/workflow/results_ux_and_disk_filter_test.dart`. |
| `QA-02` | **P0** | Khóa ghép UDG 3.1 & số học `Decimal` chính xác | **PASS** | `mobile/lib/infrastructure/mobile_comparison_port.dart` chuẩn hóa khóa theo đúng policy (`trim`, `preserveLeadingZeros`, `caseSensitiveIdentifier`); khóa trống/trùng phân loại thành `RecordUnresolved` (`KEY_INVALID`, `KEY_DUPLICATE`, `ABSENCE_NOT_PROVEN_INVALID_KEYS`) thay vì dừng toàn bộ job. `packages/excelcompare_core/lib/src/web_comparison.dart` dùng `Decimal` chính xác và fail-closed `policy/invalid_tolerance`. Test: `test/workflow/web_parity_test.dart` (`140` parity cases + regression tests). |
| `QA-03` | **P0** | Thống nhất giới hạn `1 GB = 1.000.000.000` byte & bảo vệ giải nén ZIP | **PASS** (kèm công bố giới hạn) | `MobileFileUploadService.maxFileBytes = 1000000000` (`INP-ERR-004`), kiểm tra Central Directory header & tỷ lệ nén `> 200:1` trước khi giải nén entry XLSX (`verify: false` + kiểm tra CRC32 theo từng entry). Đã ghi nhận trung thực trong `README.md` và `mobile/README.md` rằng streaming 1 GB end-to-end cho XLSX/compare/export là giới hạn thiết kế chưa xác minh thực nghiệm ở mức 1 GB. Test: `test/workflow/file_upload_test.dart`. |
| `QA-04` | **P0** | Xuất báo cáo đầy đủ 100% ô trên phiên khôi phục từ đĩa | **PASS** | `WorkflowController.exportResult` tự nạp đủ toàn bộ ô từ SQLite cho bộ xuất khi phiên đang dùng cửa sổ RAM giới hạn (`maxInMemoryCells`), giữ nguyên bộ nhớ UI và chặn fail-closed (`EXPORT_RAW_VALUES_NOT_PERSISTED`) khi phiên đã lược bỏ giá trị thô. Test: `test/workflow/export_report_test.dart` (`180/180` ô trên JSON/CSV/PDF với `maxInMemoryCells: 12`). |
| `QA-05` | **P0** | OCR review provenance & phân tách xác nhận hàng loạt ô rủi ro | **PASS** | `OcrSession` tách rõ `confirmUnflaggedCells()` (chỉ xác nhận ô không có `risks` và có vùng nhận dạng) với `confirmFlaggedCells()`; `confirmAllCells()` và `approveTableForImport()` mặc định không tự xác nhận ô rủi ro/thiếu vùng nhận dạng. UI `preview_and_ocr_view.dart` hiển thị hộp thoại xác nhận rủi ro riêng (`ocr-confirm-flagged-risks-dialog`). Test: `test/ocr/` (`41/41` PASS). |
| `QA-06` | **P0** | Bộ kiểm thử tĩnh và tự động `core` + `mobile` + `web` | **PASS** | `packages/excelcompare_core`: `dart analyze` 0 lỗi, `18/18` PASS. `mobile`: `flutter analyze` 0 lỗi, `219/219` PASS. Root Web/Node: `npm test` PASS. |
| `QA-07` | **P0** | Cài đặt mới hoàn toàn offline từ lần chạy đầu (`NFR-OPS-01`) | **PASS** | Bật `airplane_mode_on = 1`, tắt Wi-Fi và Mobile Data trên `Pixel_6a` (Android API 35 ARM64) **trước khi** cài APK và mở lần đầu: cold start `823 ms`, không crash; chạy toàn bộ `integration_test/ocr_real_image_test.dart` (OCR ML Kit Latin offline trên `spss_tables.jpg` + đối chiếu `collinearity_diagnostics.xlsx`) đạt `All tests passed!` khi đang tắt mạng hoàn toàn. |
| `QA-08` | **P1** | Luồng E2E, hủy tác vụ, thu hồi bộ nhớ và phục hồi lỗi | **PASS** | Kiểm chứng mở chi tiết ô không bị khóa khi xuất báo cáo chạy nền, xử lý tệp XLSX hỏng và phục hồi trên tệp hợp lệ, `restoreSources` luôn đặt `InputState.selected` kèm `INP-ERR-018` (không giả mạo `READY`), `closeSession` giải phóng RAM về `0` byte. Test: `test/workflow/workflow_controller_test.dart` (`20/20` PASS). |
| `QA-09` | **P1** | Đóng gói Android Release APK, định danh gói & thông tin ký | **PASS** | Chuyển sang `applicationId = 'app.dytava.mobile'`, hỗ trợ `mobile/android/key.properties` cho khóa phát hành thực tế và ghi nhận minh bạch fallback `signingConfigs.debug` trong môi trường đánh giá đồ án; cập nhật mô tả `mobile/pubspec.yaml`. |
| `QA-10` | **P1** | UI / Accessibility (`2.0x` text scale, Dark/Light contrast, bảng rộng, keyboard) | **PASS** | Sửa lỗi tràn `StickyBottomBar` `16px` khi mở bàn phím ở chế độ xoay ngang + chữ `2.0x` trong `WorkflowScreenLayout`; kiểm chứng tương phản WCAG AA (`>= 7.0:1` cho văn bản chính, `>= 4.5:1` cho văn bản phụ ở cả Light & Dark), bảng rộng 16 cột, empty state và xoay ngang tại `test/workflow/responsive_layout_test.dart` & `test/design_system/dark_mode_test.dart`. |
| `QA-11` | **P1** | Đo lường dung lượng lưu trữ và bộ nhớ RAM thực tế trên Android | **PASS** | Đo trên `emulator-5554` (`Pixel_6a`, Android API 35 ARM64): `total_bytes = 37.888.000` byte (`37,89 MB`), `extracted_native_library_bytes = 0`, RAM `TOTAL PSS = 82.964 KB` (`~82,96 MB`, thấp hơn nhiều mức trần `512 MB`). |
| `QA-12` | **P1** | Đồng bộ `README.md`, `mobile/README.md` và tài liệu kỹ thuật | **PASS** | Đồng bộ hoàn toàn `README.md`, `mobile/README.md`, `docs-dytava/guides/RUN_PROJECT.md` và `research/ocr/APK_SIZE_OPTIMIZATION.md` với hành vi mã nguồn thực tế, không phóng đại khả năng 1 GB hay mô hình OCR thử nghiệm. |
| `QA-13` | P2 | Tách nhỏ các module UI lớn (`dytava_components.dart`, ...) | *Hoãn sau 09/12* | Theo đúng khuyến nghị Mục `4.1` của báo cáo QA để tránh rủi ro hồi quy giao diện sát hạn bàn giao. |
| `QA-14` | P2 | Mở rộng corpus 5.000 mẫu & distillation OCR thử nghiệm | *Hoãn sau 09/12* | Giữ ML Kit làm OCR mặc định ổn định; không mở rộng thêm kiến trúc model trước hạn nộp. |

---

## 2. Thông số Release APK & Đo lường Runtime (08/12/2026)

- **Đường dẫn APK:** `mobile/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- **Application ID / Version:** `app.dytava.mobile` · `versionName = 1.0.0` · `versionCode = 2001` (`minSdk = 24`, `targetSdk = 36`)
- **Kích thước tệp APK:** `35.546.019` byte (`35,546 MB` thập phân / `33,90 MiB`)
- **SHA-256:** `4df78fe41fa8bd4dae8b78a9b83b861474b7eb426437b3f21c5330b90a573723`
- **Chữ ký APK hiện tại:** APK Signature Scheme v2 — `CN=Android Debug, O=Android, C=US` (fallback phục vụ chấm đồ án khi không đặt `mobile/android/key.properties`; hỗ trợ sẵn signing phát hành qua `key.properties`)
- **Dung lượng sau cài đặt (`StorageStatsManager.queryStatsForUid`, `research/ocr/installed-storage-after.json`):**
  - `app_bytes`: `37.453.824` byte (`37,45 MB`)
  - `data_bytes_including_cache`: `434.176` byte (`0,43 MB`)
  - `total_bytes`: `37.888.000` byte (`37,89 MB`)
  - `extracted_native_library_bytes`: `0` byte
- **Khởi động lạnh Offline (Airplane Mode bật trước khi cài đặt):** `TotalTime = 823 ms` (`WaitTime = 831 ms`)
- **Bộ nhớ RAM (`adb shell dumpsys meminfo app.dytava.mobile`):**
  - Release startup `TOTAL PSS`: `83.793 KB` (`~83,79 MB`, `TotalTime = 1953 ms` trên `emulator-5554` sau cài lại APK mới nhất; bản trước `82.964 KB` / `823 ms`)
  - AOT `--profile` Peak RAM (`peak_ram_benchmark_test.dart` trên `emulator-5554`, OCR + nhập 50k×2 + đối chiếu 50k + xuất PDF 496,9 KB): `TOTAL PSS` đỉnh **`262.919 KB` (`262,92 MB`)**, `TOTAL RSS` đỉnh **`387.752 KB` (`387,75 MB`)**, `ProcessInfo.maxRss` đỉnh **`420,57 MB`** (< `512 MB`)
