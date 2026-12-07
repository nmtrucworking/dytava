# Dytava Mobile (Flutter / Android — `app.dytava.mobile`)

Ứng dụng di động Dytava triển khai công cụ so sánh bảng tính ngữ nghĩa và OCR bảng hoàn toàn offline bằng Dart/Flutter native (sử dụng background isolate cho tác vụ phân tích tệp và SQLite cục bộ cho lịch sử phiên).

Luồng chức năng đã triển khai và kiểm chứng:
- **Nhập nguồn A/B**: XLSX (nhiều worksheet, giữ kiểu dữ liệu gốc và đối chiếu byte ảnh nhúng), CSV/TSV (streaming UTF-8 chunked parser), và ảnh bảng PNG/JPEG qua OCR offline ML Kit đóng gói sẵn.
- **Review OCR có provenance**: Khoanh vùng/xoay ảnh, tái tạo lưới bảng (hỗ trợ tiêu đề nhiều cấp và ô gộp hình chữ nhật), tách biệt xác nhận hàng loạt ô sạch (`confirmUnflaggedCells`) với xác nhận riêng cho các ô có cảnh báo rủi ro ngữ nghĩa/cấu trúc hoặc thiếu vùng nhận dạng (`confirmFlaggedCells`).
- **Đối chiếu ngữ nghĩa**: Ghép theo vị trí địa chỉ ô gốc, theo khóa (tuân thủ UDG 3.1: bảo toàn khoảng trắng/chữ hoa-thường/số 0 đầu theo policy, phân loại khóa rỗng/trùng thành `RecordUnresolved`) hoặc căn chỉnh chuỗi có thứ tự; so sánh số thập phân chính xác bằng `Decimal`.
- **Kết quả, Lưu trữ & Xuất báo cáo**: Giao diện Sáng / Tối / Theo hệ thống (Material 3), lọc sai khác trực tiếp trên đĩa cho phiên >100.000 ô, mặc định `persistRawCellValues = false` (`NFR-PRIV-01`, opt-in khi người dùng chủ động bật lưu dữ liệu thô), và xuất đầy đủ ra **CSV**, **JSON**, **PDF báo cáo Dytava** (`dytavaReportPdf`) và **PDF hợp nhất A/B** (`mergedDiffPdf`).

[Hướng dẫn port web → mobile](../docs-dytava/guides/MOBILE_WEB_PARITY.md) mô tả chi tiết quy tắc tương đương ngữ nghĩa và các bộ test parity (`140` test cases). Nhánh `PP-OCRv6 Tiny + SLANet_plus` chỉ là chế độ thử nghiệm opt-in (`dytavaPaddleOcr=true`), không bật trong bản phát hành mặc định.

## Chạy trên macOS bằng VS Code, không cài Android Studio

**Hướng dẫn chính thức của repository:** [RUN_PROJECT.md — macOS + VS Code + Android Emulator CLI](../docs-dytava/guides/RUN_PROJECT.md#4-chạy-flutter-mobile-bằng-vs-code--android-emulator-không-android-studio).

Không cần điện thoại vật lý. Cài Android SDK **Command-line Tools cho Mac ARM**, Android Emulator và system image ARM64. Chỉ dẫn dưới đây áp dụng **sau khi đã cài và tối ưu AVD `Pixel_6a`** (`720×1600` HD+ @ `280dpi`, GPU `host` Metal) theo hướng dẫn đầy đủ.

**Terminal 1 — mở Android Emulator (`Pixel_6a`):**

```bash
emulator -avd Pixel_6a -gpu host
```

**Terminal 2 — tại thư mục `mobile/`:**

```bash
flutter pub get
flutter devices
flutter run
```

Trong VS Code, bạn cũng có thể chọn **Flutter: Select Device → Android emulator → F5**. Nếu có nhiều thiết bị, dùng `flutter run -d <device-id>`.

**Nếu gặp `sdkmanager: command not found`:** kiểm tra `find "$HOME/Library/Android/sdk" "$HOME/Downloads" -name sdkmanager -type f 2>/dev/null`. Đặc biệt, nếu sdkmanager còn ở `~/Downloads/dytava-sdk-unpack/cmdline-tools/bin/` thì cần chuyển vào `~/Library/Android/sdk/cmdline-tools/latest/` **trước khi** thiết lập PATH. Xem mục 4.2–4.3 của hướng dẫn đầy đủ.

## Kiểm thử và build

Tại `mobile/`:

```bash
flutter analyze
flutter test
flutter build apk --release --split-per-abi
flutter build apk --release
flutter build apk --debug
```

Tại Home chọn **Bắt đầu so sánh**, chọn hai tệp hoặc thử dữ liệu mẫu. Bộ mẫu có các ô trùng, tương đương, khác biệt và một hàng thêm; diagnostic hai giá trị vẫn nhận A=`8.5`, B=`8,5`.

### Hồ sơ đóng gói ARM64 Release APK (`app.dytava.mobile`)

Dự án cung cấp hai cấu hình đóng gói ARM64 minh bạch qua `tool/build_compact_apk.py` (chi tiết tại [APK_SIZE_OPTIMIZATION.md](../research/ocr/APK_SIZE_OPTIMIZATION.md)):

1. **Cấu hình mặc định — tối ưu dung lượng sau cài đặt (`useLegacyPackaging = false`):**
   ```bash
   python3 tool/build_compact_apk.py
   ```
   - File APK (`build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`): **`35,55 MB`** (`35.546.019` byte).
   - Thư viện native (`.so`) trích xuất thêm ra đĩa khi cài: **`0` byte** (Android ánh xạ trực tiếp từ APK).
   - Tổng dung lượng thực tế sau cài đặt trên Android API 35 ARM64 (`StorageStatsManager`): **`37,89 MB`** (`37.888.000` byte; RAM PSS khởi chạy ~`82,96 MB`).

2. **Cấu hình tùy chọn — tối ưu kích thước tải về (`--legacy-compact-apk` / `dytavaCompactApk=true`):**
   ```bash
   python3 tool/build_compact_apk.py --legacy-compact-apk --max-mb 20
   ```
   - Nén `.so` bên trong APK giúp file tải về chỉ còn **~`18,6 MB`**, nhưng Android phải giải nén `.so` khi cài nên tổng dung lượng sau cài đặt tăng lên **~`55,8 MB`**.

File debug symbols đi kèm (`app-arm64-v8a-release-symbols.zip`) được sinh cùng thư mục để phục vụ giải mã stack trace khi cần.

**Cơ chế ký phát hành (Release Signing):** `android/app/build.gradle` tự động nạp khóa phát hành thực tế nếu có tệp `mobile/android/key.properties` (xem mẫu `mobile/android/key.properties.example`, đã loại khỏi Git). Khi không cấu hình `key.properties` trong môi trường học tập/đánh giá đồ án, Gradle ghi log tường minh và fallback về `signingConfigs.debug` để tiện cài đặt kiểm thử trực tiếp trên máy ảo/thiết bị.

## Branding

Theme và typography nằm trong `lib/design_system/`. `DytavaAsset` dùng
`flutter_svg` để hiển thị logo, functional icons và Illustration Library từ
`assets/dytava/`, đã khai báo trong `pubspec.yaml`. Bốn trạng thái kết quả
có badge, màu và illustration riêng theo branding chính thức.

Tài nguyên thương hiệu chuẩn được lưu trong thư mục `../branding/`. Từ gốc monorepo, chạy `npm run branding:sync` khi kho `branding/` thay đổi. Script `scripts/sync-branding.js` đã được tối ưu để chỉ đồng bộ đúng **101 file SVG** thực tế sử dụng trên mobile (`2` brand SVGs, `6` file format SVGs, `67` glyph icon SVGs, `26` illustration SVGs), loại bỏ hoàn toàn các ảnh raster (`png_4k`, `png_512`, `png_128`, `preview_768`), icon variant trùng lặp (`svg/color`, `svg/outline`) và font không sử dụng (`Plus Jakarta Sans`, `cupertino_icons`), giúp giảm dung lượng `mobile/assets/dytava/` từ `61 MB` xuống `732 KB`.

## Phạm vi mở rộng & Giới hạn kỹ thuật hiện tại

Theo [quyết định mở rộng phạm vi 12/11/2026](../docs-dytava/decisions/ADR_SCOPE_EXPANSION_2026-11-12.md) và [Report spec](../docs-dytava/specs/report/README.md):
- **Đã hoàn thành và có kiểm thử tự động:** Xuất hai loại PDF Unicode (`dytavaReportPdf`, `mergedDiffPdf`), CSV, JSON; lưu trữ SQLite >100.000 ô với chế độ mặc định không lưu dữ liệu thô (`persistRawCellValues = false`); cổng chặn kích thước đầu vào đúng **`1 GB = 1.000.000.000` byte** (`INP-ERR-004`), kiểm tra header/tỷ lệ nén ZIP trước khi giải nén XLSX và streaming parser theo chunk cho CSV/TSV.
- **Giới hạn thiết kế chưa xác minh ở mức 1 GB:** Luồng giải nén XLSX, tích lũy kết quả so sánh và kết xuất báo cáo vẫn giữ cấu trúc dữ liệu trong bộ nhớ. Khả năng xử lý end-to-end tệp thực tế chạm ngưỡng 1 GB trên phần cứng di động là mục tiêu kiến trúc chưa được thực nghiệm nghiệm thu và không được công bố như tính năng đã hoàn tất.

## So sánh workbook — 20/11/2026

Đối chiếu tất cả worksheet, gồm sheet ẩn/rỗng; tự ghép tên có nghĩa rồi cấu trúc, chỉ yêu cầu chọn cặp chưa rõ. Tên mặc định Sheet1/Sheet2 không làm căn cứ identity. Kết quả có Tất cả/từng cặp; đổi phạm vi xem không chạy lại. Ảnh Place in Cell được so bytes qua metadata/richData/relationships; nội dung chưa resolve giữ UNRESOLVED. Chưa so pixel/OCR/thumbnail ảnh, ảnh nổi chỉ có cảnh báo. Chi tiết tại [đặc tả workbook](../docs-dytava/specs/engine/05_workbook_mapping_and_cell_content.md).

## Giao diện Dytava từ Figma — 22/11/2026

Mobile dùng [thiết kế Dytava](https://www.figma.com/design/rFnyuWVIqLEw3YQUAuElNk/Dytava?node-id=1-23): nền `#F5F8F6`, xanh `#107C41` / `#185C37`, font Inter được đóng gói cục bộ. Logo, minh họa và icon tham chiếu được lưu tại `assets/dytava/figma/`; giấy phép Inter tại `assets/fonts/Inter-OFL.txt`.

Các màn hình được thay: launch (`19:1003`), Home (`1:23`), nhập tệp (`1:90`), preview (`47:30`), cấu hình nâng cao (`47:38`, `47:50`), tiến trình (`1:114`), kết quả (`1:37`), chi tiết (`1:66`), xuất báo cáo (`19:940`), lịch sử (`19:907`), cài đặt (`47:70`) và review OCR mẫu (`47:78`). Navigation bar, Comparison Rail và dashboard kết quả cũ không còn trong luồng ứng dụng.

Quick Compare tự phân tích hai nguồn, chạy khi đề xuất có độ tin cậy cao và chuyển sang review khi chưa chắc chắn. Advanced giữ khả năng chọn sheet/cột, ghép hàng theo vị trí/khóa/chuỗi, loại tác vụ và quy tắc từng cột. Kết quả mặc định là danh sách thay đổi, có thể chuyển sang bảng A/B, lọc toàn workbook/từng sheet và xem cả các ô tương đương hoặc giống nhau.

Giao diện hỗ trợ đầy đủ **Light Mode / Dark Mode / System Mode** (Material 3 `DytavaPalette`), co giãn ở `320–1024dp`, vượt qua kiểm thử mức phóng chữ **`200%` (`TextScaler 2.0x`)**, xoay ngang có bàn phím ảo và bảng rộng nhiều cột không tràn bố cục; animation launch/progress tôn trọng cài đặt giảm chuyển động.

## Thời hạn Recent

- Phiên đã lưu tự hết hạn sau **7 ngày kể từ lúc lưu**; mở lại phiên không đặt lại thời hạn.
- Trong **6 giờ cuối**, Home và Recent All hiển thị cảnh báo. Vuốt **trái → phải** hoặc chạm **Giữ thêm 4 ngày** để gia hạn **một lần**, tính từ hạn cũ (tổng 11 ngày). Vuốt ngược chiều vẫn là xoá với xác nhận.
- Recent All giữ đúng **một ghi chú bản xoá gần nhất**, gồm hai tên tệp, lúc tạo và lúc xoá; không giữ ô dữ liệu, kết quả hoặc cấu hình. Xoá dữ liệu trong Cài đặt xoá cả ghi chú.
- Android/iOS lên lịch thông báo cục bộ trước hạn 6 giờ; chạm thông báo mở Recent All. App xin quyền một lần khi có phiên lưu đầu tiên. Nếu từ chối, cảnh báo trong app vẫn hoạt động. Android dùng lịch không chính xác để không yêu cầu quyền báo thức đặc biệt; thời điểm nhận có thể bị hệ điều hành trì hoãn. iOS giới hạn số lịch chờ, nên app gom các phiên cùng phút và ưu tiên 60 mốc gần nhất, đồng bộ lại khi app hoạt động.
- Dọn SQLite khi mở/tiếp tục app, trước truy vấn Recent/khôi phục phiên và mỗi phút khi app hoạt động. Hệ điều hành không bảo đảm thực thi xoá khi app đã tắt; phiên quá hạn bị dọn trước khi xuất hiện lại. Chính sách theo thời gian thay cho giới hạn tự cắt 10 phiên cũ.

Kiểm tra: `flutter test test/infrastructure/recent_retention_test.dart test/infrastructure/recent_notification_test.dart test/workflow/recent_retention_widget_test.dart test/workflow/history_pagination_and_delete_test.dart`.

## Đối chiếu XLSX theo vị trí ô

Khi chọn **Theo vị trí** cho hai tệp XLSX, mobile so sánh theo địa chỉ ô gốc
(A1, B2…), bao gồm hàng tiêu đề và ô công thức có cache chuỗi rỗng. Dòng trống
không làm dịch vị trí ghép; giá trị số/logic/văn bản/lỗi giữ đúng kiểu trong XLSX.
Số được so bằng Decimal với dung sai tương đối `1e-12`, cộng dung sai tuyệt đối
đã cấu hình nếu có. Định dạng ngày, phần trăm, số 0 ở đầu và kiểu ghi số khoa học
không thay đổi giá trị số gốc; phần xem trước/kết quả vẫn giữ chuỗi hiển thị.
Công thức thiếu cache hợp lệ được báo chưa xác định và cần tính lại/lưu tệp nguồn.
Các chế độ ghép theo khóa/chuỗi và nguồn CSV vẫn dùng bảng dữ liệu đã nhập.

Bộ hồi quy: `test/workflow/worksheet_cell_comparison_test.dart` và
`../packages/excelcompare_core/test/spreadsheet_value_test.dart`.
Bộ tệp thật: `flutter test test/real_files/workbook_dataset_test.dart`;
đối chiếu từng ô bằng `python3 scripts/validate-real-workbooks.py --check`
từ gốc repo. Kết quả tại `test-results/mobile-validation/REPORT.md`.
