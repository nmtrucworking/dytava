<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="web/assets/dytava-reversed-horizontal.svg">
    <source media="(prefers-color-scheme: light)" srcset="web/assets/dytava-primary-horizontal.svg">
    <img alt="Dytava / ExcelCompare Logo" src="web/assets/dytava-primary-horizontal.svg" width="560">
  </picture>
</p>

<p align="center">
  <strong>Understand every difference.</strong><br>
  Privacy-first, multi-platform spreadsheet comparison and semantic difference engine.
</p>

<p align="center">
  <a href="https://github.com/nmtrucworking/dytava/actions"><img src="https://github.com/nmtrucworking/dytava/actions/workflows/ci.yml/badge.svg" alt="CI Status"></a>
  <a href="https://flutter.dev"><img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter"></a>
  <a href="https://nodejs.org"><img src="https://img.shields.io/badge/Node.js-24%2B-339933?style=for-the-badge&logo=node.js&logoColor=white" alt="Node.js"></a>
  <a href="#privacy-first-architecture"><img src="https://img.shields.io/badge/Privacy-100%25%20Client--Side-blueviolet?style=for-the-badge" alt="Privacy First"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="MIT License"></a>
</p>

---

## Tài liệu thiết kế hiện hành

**Thuật toán chính: DYTAVA_UDG_v3, hoàn thiện thành [UDG3.1 theo 11 layer](docs-dytava/specs/engine/README.md).** [Baseline bàn giao docs](docs-dytava/governance/SPECIFICATION_BASELINE_3_1.md) tổng hợp owner contracts, migration và trạng thái; [30/30 gaps](docs-dytava/testing/UDG_CONTRACT_ACCEPTANCE.md) đã có đặc tả/acceptance, chưa là runtime PASS. Baseline docs này chưa là runtime evidence. [Cập nhật mobile 18/11](docs-dytava/guides/MOBILE_IMPLEMENTATION.md) bổ sung nền tảng flow và tests trên fixture; chưa có benchmark/device release evidence.

**Bộ tài liệu có owner riêng:** [PRD](docs-dytava/product/PRD.md) · [SRS](docs-dytava/requirements/SRS.md) · [NFR](docs-dytava/requirements/NFR.md) · [Architecture](docs-dytava/architecture/ARCHITECTURE.md) · [Traceability](docs-dytava/requirements/TRACEABILITY_MATRIX.md) · [Document Control](docs-dytava/governance/DOCUMENT_CONTROL.md). Nội dung 01/02/03/07/09/10 của Master 2.2 là snapshot lịch sử, không là nơi sửa đồng thời với các nguồn này.

**Mở rộng phạm vi & Trạng thái Quality Hardening (26/11/2026):** [quyết định 1 GB và PDF](docs-dytava/decisions/ADR_SCOPE_EXPANSION_2026-11-12.md) yêu cầu tối đa **1 GB/tệp nguồn**, **một PDF diff hợp nhất A/B có format theo trạng thái** (`mergedDiffPdf`) và **PDF báo cáo theo template Dytava** (`dytavaReportPdf`).
- **Mobile App (`mobile/`)** đã hoàn thiện:
  - **Streaming CSV/TSV Parser & Trần 1 GiB**: `MobileFileUploadService.processCsvByteStream` và `pickAndProcessFile` sử dụng stateful `Utf8Decoder` chunked conversion sink trên `File(path).openRead()` trong background isolate, bảo toàn ký tự UTF-8 đa byte tiếng Việt (`ệ`, `Đ`, `₫`) và `\r\n` cắt qua ranh giới chunk, nâng trần `maxFileBytes = 1 GiB`.
  - **Unicode TrueType PDF Export & CMap Text Verification**: Tách kiến trúc `mobile/lib/infrastructure/export/` (`pdf_theme.dart`, `csv_exporter.dart`, `json_exporter.dart`, `pdf_report_exporter.dart`, `merged_diff_pdf_exporter.dart`). Nhúng font TrueType `BeVietnamPro`, loại bỏ giới hạn 400 ô / 2.000 trang, tự động chia bảng rộng thành các dải cột ngang (tối đa 8 cột/band trên khổ A4 ngang), fail-closed với `PDF_UNICODE_FONT_UNAVAILABLE` nếu thiếu font khi xuất dữ liệu Unicode, và kiểm chứng trực tiếp bằng bộ giải mã `/ToUnicode` CMap (`extractUnicodeTextFromPdfBytes`).
  - **SQLite Session Persistence >100.000 ô & Privacy-First Mặc Định**: Tách kiến trúc `mobile/lib/infrastructure/database/` (`comparison_database.dart`, `session_serializer.dart`, `result_query_repository.dart`). Mặc định `persistRawCellValues = false` (Data Minimization — chỉ lưu thống kê trừ khi người dùng bật lưu giá trị ô gốc), lưu bền vững cấu hình quyền riêng tư trong bảng `app_preferences`, hỗ trợ lưu/khôi phục đầy đủ multi-sheet workbook trên 105.000+ ô và phân trang trực tiếp từ đĩa (`queryDiskBackedCellsPage` / `maxInMemoryCells`).
  - **Modular Presentation & Accessibility**: Tách nhỏ các module Presentation (`settings_view.dart`, `presets_view.dart`, `settings_bottom_sheets.dart`, `difference_detail_view.dart`, `result_diff_helpers.dart`), phân tách rõ thống kê `UNRESOLVED` cấp ô và cấp nhóm bản ghi, kiểm thử WCAG touch target `>= 44x44dp`, TalkBack semantics và `TextScaler 1.5x–2.0x`.

**Quyết định phạm vi kỹ thuật 11/11/2026:** [9 ADR Android P0](docs-dytava/decisions/ADR_REGISTER_P0_2026-11-11.md) đã chốt OCR ảnh PNG/JPEG có review vào P0; XLSX/CSV/TSV là nguồn bảng tính P0; JSON và iOS chuyển P1. Đây là mục tiêu triển khai; Flutter app hiện có flow fixture và diagnostic semantic PoC, chưa đạt release/device gates.

Bắt đầu tại [Input contracts — docs0.2 / schemas0.1 DRAFT](docs-dytava/specs/input/README.md): nguồn A/B, định dạng, raw types/provenance, cấu hình, validation, state machine và [ISC-1 streaming/OCR target0.2](docs-dytava/specs/input/11_streaming_snapshot_contract.md). Executable schema migration còn pending. Baseline thiết kế mobile là Flutter/Dart — Android P0, iOS P1; danh sách định dạng dự kiến không là bằng chứng adapter đã hỗ trợ.

[Chỉ mục tài liệu](docs-dytava/README.md) phân định Input/Core và phiên bản tham chiếu; [Project Description](docs-dytava/project/Project%20Description.md) giữ rõ yêu cầu học phần đọc ảnh và quyết định ưu tiên còn mở.

## Tong quan (Overview)

**Dytava** (con duoc biet den qua bo giai phap **ExcelCompare**) la nen tang so sanh bang tinh va phan tich sai khac ngu nghia (semantic diff) da nen tang hien dai. Du an duoc thiet ke theo mo hinh **Monorepo** bao gom ung dung di dong Flutter, ung dung Web bao mat cao va API dich vu quan tri.

**Thiết kế mục tiêu** xử lý ở cấp ô và kiểu dữ liệu ngữ nghĩa theo UDG3.1. P0 đối chiếu một selected table mỗi nguồn XLSX/CSV/TSV hoặc tối đa một ảnh đã review, với KEY/POSITIONAL và bốn kết luận cell. Formula/style, batch nhiều sheet và các modes/dtypes mở rộng giữ pha riêng tại PRD/SRS. Không ngầm làm tròn/ngày giờ/cast để bỏ khác biệt. Offline/no-upload là requirement phải kiểm chứng trên từng nền tảng, không suy ra từ badge hoặc branding.

---

## Giao dien & Visual Concept

<p align="center">
  <img src="web/assets/visual-concept.png" alt="Dytava Official Brand Overview" width="920">
</p>

---

## Cac tinh nang noi bat (Key Features)

| Tinh Nang | Mo Ta Chi Tiet |
| :--- | :--- |
| **Offline / privacy** | Requirement: nguồn read-only, no implicit upload, no raw telemetry; private scratch chỉ giữ khi consumers cần. Evidence riêng theo NFR. |
| **Semantic Diff Engine** | Thiết kế P0: typed normalization, KEY/POSITIONAL, EXACT/EQUIVALENT/DIFFERENT/UNRESOLVED, structural events và provenance. |
| **Numeric precision** | Exact decimal và absolute tolerance theo field policy đã confirm; không tolerance cho keys/MULTISET hoặc tự dùng double. |
| **Flutter Mobile App** | Android P0 trước, iOS P1; trạng thái PoC/release và device gates theo docs, không claim parity từ code skeleton. |
| **Web App & Admin Portal** | Implementation riêng; capability/benchmark Web không thay evidence Android. Inventory mã nguồn chưa được kiểm tra lại trong lần cập nhật docs này. |
| **Input / export** | P0 target: XLSX/CSV/TSV + một reviewed OCR image; 1 GB/source; CSV/JSON và hai PDF. XLS input, XLSX export và các định dạng khác theo pha, không mặc định đã hỗ trợ. |

---

## Cau truc Monorepo (Workspace Architecture)

```text
excelcompare/
├── branding/                # Kho tai nguyen nhan dien thuong hieu chinh thuc v2.0
│   ├── index.html           # Trang Brand Showcase & UI Design System tuong tac
│   ├── README_VI.md         # Huong dan tich hop assets va phien ban branding
│   ├── catalog/             # Thu vien tra cuu 116+ icons va 18 dinh dang file
│   ├── documentation/       # Quy chuan Brand version va ngu nghia trang thai so sanh
│   └── mobile/              # Flutter Design System Dart code & assets (brand, icons, formats)
│
├── mobile/                  # Ung dung di dong da nen tang Flutter (Android & iOS)
│   ├── assets/dytava/       # Kho assets branding tich hop truc tiep trong Flutter
│   ├── lib/design_system/   # Thu vien Dart Design System (colors, icons, theme, widgets)
│   ├── lib/main.dart        # Entrypoint ung dung Flutter
│   └── pubspec.yaml         # Khai bao dependencies va assets Flutter
│
├── web/                     # Giao dien Web Client & Admin Portal
│   ├── assets/              # Logo SVG, PNG, Design tokens va App icons v2.0
│   ├── css/                 # Modern Responsive UI stylesheet
│   ├── js/                  # Compare Engine, File Parser va Web Worker
│   └── index.html           # Trang chu ung dung so sanh bang tinh
│
├── server/                  # Backend Express va Quan tri dich vu
│   ├── app.js               # Khoi tao Express app va middleware bao mat
│   ├── index.js             # Entrypoint server (Watch / Production)
│   └── migrations/          # SQLite database migrations
│
├── docs-dytava/             # Toan bo tai lieu ky thuat va Branding Obsidian vault
│   ├── branding.md          # Tai lieu nhan dien thuong hieu Dytava v2.0
│   └── attachments/         # File dinh kem truc quan va so do
│
├── tests/                   # Bo kiem thu tu dong (26 acceptance test cases)
├── .github/workflows/ci.yml # GitHub Actions CI tu dong kiem tra Web & Flutter
└── package.json             # Quan ly scripts Node.js va dependencies
```

---

## Huong dan cai dat & khoi chay (Getting Started)

**Mobile Android (macOS Apple Silicon, chỉ VS Code, không Android Studio hay điện thoại):** đọc [RUN_PROJECT.md](docs-dytava/guides/RUN_PROJECT.md). Cài Android SDK Command-line Tools và tạo AVD trước khi chạy `flutter run`. Bản mobile hiện có [flow/activity trên fixture](docs-dytava/guides/MOBILE_IMPLEMENTATION.md), chưa nhập Excel/CSV/OCR hoặc xuất báo cáo thật.

### Yeu cau moi truong (Prerequisites)
- **Node.js**: v24+ (yeu cau tu `package.json`)
- **Flutter SDK**: ban bao gom Dart SDK tuong thich `mobile/pubspec.yaml` (`^3.13.7`)
- **Trinh duyet**: Chrome, Firefox, Safari hoac Edge phien ban moi

---

### 1. Phan He Web & Server

```bash
# Cai dat dependencies Node.js
npm install

# Khoi chay server development (tu dong build web assets va watch backend)
npm run dev

# Mo trinh duyet tai:
# -> Web so sanh: http://localhost:3000
# -> Admin Portal: http://localhost:3000/admin (neu kich hoat)
```

**Chay kiem thu tu dong Web Engine:**
```bash
npm test
# Chay 26 kich ban kiem thu ngu nghia golden fixtures
```

---

### 2. Phan He Di Dong Flutter (`mobile/`)

```bash
# Di chuyen vao thu muc mobile
cd mobile

# Cai dat cac goi phu thuoc Flutter
flutter pub get

# Kiem tra code & chay smoke tests
flutter test

# Khoi chay tren thiet bi gia lap hoac may that ket noi
flutter run
```

---

## Kien truc so sanh ngu nghia (Diff Engine)

```mermaid
flowchart LR
    A["File Bang Tinh A\n(XLSX, CSV)"] --> C["Bo Phan Tich Cuc Bo\n(File Parser / Worker)"]
    B["File Bang Tinh B\n(XLSX, CSV)"] --> C
    
    C --> D{"Semantic Diff Engine"}
    
    subgraph Engine ["Quy Tac So Sanh (Policy Engine)"]
        D1["Kiem tra Cau truc\n(Sheet, Hang, Cot)"]
        D2["Doi soat Kieu Du Lieu\n(Number, Text, Date)"]
        D3["Ap dung Sai So\n(Tolerance Matrix)"]
    end
    
    D --> Engine
    Engine --> E["Bao Cao Phan Tich Sai Khac\n(Interactive Visual Diff / Export)"]
```

---

## Bo nhan dien thuong hieu chinh thuc (Official Brand Identity v2.0)

Du an ap dung quy chuan **Dytava Brand Identity v2.0 (Official Approved)**:

### 1. Bang mau chuan (Official Color Palette)
- **Primary Royal Blue**: `#2563EB` (Nut so sanh chinh, trang thai EQUIVALENT)
- **Sky Blue**: `#3B82F6` (Diem sang gradient, icon dieu huong)
- **Purple Accent**: `#8B5CF6` (Xuat bao cao, anh xa cot, hoc tap)
- **Cyan Accent**: `#06B6D4` (Lop bang tinh goc, trich xuat OCR)
- **Emerald Green**: `#10B981` (Nhap tep, Excel, trang thai EXACT)
- **Amber Warning**: `#F59E0B` (Canh bao doi soat, trang thai UNRESOLVED)
- **Crimson Danger**: `#EF4444` (Xoa du lieu, bao loi, trang thai DIFFERENT)
- **Neutral Background**: `#F3F4F6` (Mau nen ung dung)
- **Border / Divider**: `#E5E7EB` (Duong vien the, phan cach bang)
- **Pure White**: `#FFFFFF` (Nen the be mat)

### 2. Quy chuan 4 trang thai so sanh (Comparison Semantics)
- **EXACT (`#10B981`)**: Hai o trung khop chinh xac 100%.
- **EQUIVALENT (`#2563EB`)**: Hai o khac bieu dien chu nhung tuong duong gia tri theo quy tac chuan hoa.
- **DIFFERENT (`#EF4444`)**: Hai o khac biet ro ret ve du lieu.
- **UNRESOLVED (`#F59E0B`)**: Chua du co so ket luan (can kiem tra thu cong).

### 3. Tai nguyen truc quan & Design System
- **Brand Showcase truc quan:** [`branding/index.html`](branding/index.html)
- **Thu vien Icon Vault 4K (116+ icons):** [`branding/catalog/index.html`](branding/catalog/index.html)
- **Flutter Design System Package:** [`branding/mobile/lib/design_system/`](branding/mobile/lib/design_system/)

---

## Ban quyen & Tac gia (License & Author)

Du an duoc phan phoi duoi giay phep **[MIT License](LICENSE)**.

Duoc phat trien va duy tri boi **[nmtrucworking](https://github.com/nmtrucworking)**.
Moi dong gop (Pull Request, Issue) deu duoc hoan nghenh!
