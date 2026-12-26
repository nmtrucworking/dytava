# `excelcompare_core` — Pure Dart Semantic Comparison Core

<p>
  <img src="https://img.shields.io/badge/Dart-%E2%89%A53.5-185C37?style=flat-square&logo=dart&logoColor=white" alt="Dart">
  <img src="https://img.shields.io/badge/Math-Exact%20Decimal-1F2937?style=flat-square" alt="Exact Decimal">
  <img src="https://img.shields.io/badge/Tests-19%2F19%20PASS-107C41?style=flat-square" alt="Tests">
  <img src="https://img.shields.io/badge/Dependencies-Pure%20Dart%20Only-586761?style=flat-square" alt="Pure Dart">
</p>

Thư viện **Pure Dart** dùng chung cho ứng dụng Dytava (không phụ thuộc `flutter`, `dart:ui`, SDK Android/iOS hay I/O nền tảng). Đóng vai trò lõi chuẩn hóa kiểu dữ liệu, so sánh số học chính xác (`Decimal`) và ánh xạ worksheet.

---

## Các mô-đun xuất khẩu (`lib/excelcompare_core.dart`)

| Tệp nguồn | Vai trò chính |
| :--- | :--- |
| [`lib/src/semantic_poc.dart`](lib/src/semantic_poc.dart) | `SemanticPolicyEngine` — so sánh ô theo hợp đồng typed: `IDENTIFIER`, `FREE_TEXT`, `DECIMAL`, `BOOLEAN`, `PERCENTAGE`, null kinds và cổng kiểm tra OCR review |
| [`lib/src/web_comparison.dart`](lib/src/web_comparison.dart) | `WebCellEngine` và `WebComparisonPolicy` — bản port native chính xác từ engine Web, dùng số học `Decimal`, fail-closed (`policy/invalid_tolerance`), trả về normalized value/rule/explanation |
| [`lib/src/sheet_mapping.dart`](lib/src/sheet_mapping.dart) | Logic tự động ghép cặp worksheet giữa workbook A và B (ưu tiên tên có nghĩa rồi cấu trúc, không dựa vào tên mặc định `Sheet1`/`Sheet2`) |

---

## Kiến trúc và Nguyên tắc

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#E7F3EB','primaryTextColor':'#1F2937','primaryBorderColor':'#107C41','lineColor':'#185C37','secondaryColor':'#F5F8F6','tertiaryColor':'#FFFFFF','fontFamily':'Inter, sans-serif'}}}%%
flowchart LR
    M["mobile/\n(Flutter App)"] -->|"path dependency"| C["excelcompare_core\n(Pure Dart)"]
    subgraph Core["packages/excelcompare_core"]
        S["semantic_poc.dart\n(SemanticPolicyEngine)"]
        W["web_comparison.dart\n(WebCellEngine · Decimal)"]
        SM["sheet_mapping.dart\n(Auto Sheet Pairing)"]
    end
    C --- Core
    Core --> D["decimal: ^3.2.6"]
```

- **Không ép kiểu số cho mã định danh:** `00123` != `123` khi kiểu là `IDENTIFIER`.
- **Số học chính xác:** Tiền tệ, tỷ lệ phần trăm và dung sai đều dùng `Decimal` (tránh sai số `double` IEEE 754).
- **Minh bạch nguồn gốc:** `EQUIVALENT` luôn kèm mã quy tắc giải thích; công thức thiếu cache trả về `UNRESOLVED`.
- **Không phụ thuộc UI/Platform:** Có thể kiểm thử độc lập bằng `dart test` trên CI Linux/macOS trong dưới 1 giây.

---

## Cài đặt và Kiểm thử

Chạy tại `packages/excelcompare_core/`:

```bash
dart pub get
dart analyze
dart test --reporter expanded
```

**Kết quả kiểm chứng:** **`19/19` test passed** (`semantic_poc_test.dart`, `sheet_mapping_test.dart`, `spreadsheet_value_test.dart`).

---

## Phạm vi và Tài liệu liên quan

- **Không nằm trong package này:** File parser XLSX/CSV/TSV, OCR, background isolate, SQLite persistence, report exporters (đều triển khai tại `mobile/lib/infrastructure/` và `mobile/lib/ocr/`).
- **Đặc tả ngữ nghĩa đầy đủ:** [`DATATYPE_POLICY_ENGINE_ANDROID_IOS_SPEC.md`](../../docs-dytava/project/EXCELCOMPARE_Android_iPhone_Flutter_Package_2026-11-11/DATATYPE_POLICY_ENGINE_ANDROID_IOS_SPEC.md)
- **Tương đương Web/Mobile (140 cases):** [`MOBILE_WEB_PARITY.md`](../../docs-dytava/guides/MOBILE_WEB_PARITY.md)
- **Đặc tả UDG 3.1 (11 layers):** [`docs-dytava/specs/engine/README.md`](../../docs-dytava/specs/engine/README.md)
- **Quyết định mở rộng phạm vi (1 GB / PDF):** [`ADR_SCOPE_EXPANSION_2026-11-12.md`](../../docs-dytava/decisions/ADR_SCOPE_EXPANSION_2026-11-12.md)
