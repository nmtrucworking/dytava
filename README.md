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

**Mở rộng phạm vi & Trạng thái Release Hardening (08/12/2026):** [quyết định 1 GB và PDF](docs-dytava/decisions/ADR_SCOPE_EXPANSION_2026-11-12.md) đặt mục tiêu tối đa **1 GB/tệp nguồn** (`1.000.000.000` byte thập phân), **PDF diff hợp nhất A/B có format theo trạng thái** (`mergedDiffPdf`) và **PDF báo cáo theo template Dytava** (`dytavaReportPdf`).
- **Mobile App (`mobile/`, package `app.dytava.mobile`)** — trạng thái triển khai và bằng chứng kiểm chứng thực tế:
  - **Cổng kiểm soát 1 GB (`1.000.000.000` byte / `INP-ERR-004`) & Streaming CSV/TSV**: `MobileFileUploadService` áp dụng thống nhất ngưỡng `maxFileBytes = 1.000.000.000` byte thập phân (thay cho `1 GiB`), streaming UTF-8 chunked parser cho CSV/TSV trong background isolate và kiểm tra Central Directory header / tỷ lệ nén ZIP (`> 200:1`) **trước khi** cấp phát bộ đệm giải nén XLSX. *Giới hạn thiết kế ghi nhận trung thực:* XLSX, Comparison Engine và bộ xuất báo cáo vẫn materialize cấu trúc dữ liệu trong RAM; pipeline end-to-end 1 GB trên thiết bị di động là mục tiêu kiến trúc chưa được xác minh thực nghiệm ở mức 1 GB.
  - **Đối chiếu theo khóa UDG 3.1 & Số học `Decimal` chính xác**: Chuẩn hóa khóa tuân thủ đúng chính sách đã xác nhận (`trim`, `preserveLeadingZeros`, `caseSensitiveIdentifier`); các hàng có khóa rỗng hoặc nhóm khóa trùng được phân loại tường minh thành `RecordUnresolved` (`KEY_INVALID`, `KEY_DUPLICATE`, `ABSENCE_NOT_PROVEN_INVALID_KEYS`) trong khi vẫn tiếp tục đối chiếu các khóa duy nhất hợp lệ. Nhánh `webAuto` sử dụng số học thập phân chính xác (`Decimal`) và fail-closed (`policy/invalid_tolerance`) khi dung sai âm hoặc không hợp lệ.
  - **Unicode TrueType PDF Export & Bảo toàn 100% dữ liệu phiên trên đĩa**: Tách kiến trúc `mobile/lib/infrastructure/export/` (`pdf_theme.dart`, `csv_exporter.dart`, `json_exporter.dart`, `pdf_report_exporter.dart`, `merged_diff_pdf_exporter.dart`), nhúng font `BeVietnamPro`, chia dải cột ngang cho bảng rộng và kiểm chứng bằng bộ giải mã `/ToUnicode` CMap. Khi xuất từ phiên lịch sử đang phân trang trên đĩa (`maxInMemoryCells`), `exportResult` tự động nạp đầy đủ 100% ô từ SQLite cho luồng xuất mà không làm phình bộ nhớ UI, đồng thời chặn fail-closed (`EXPORT_RAW_VALUES_NOT_PERSISTED`) nếu phiên đó chỉ lưu thống kê rút gọn.
  - **SQLite Session Persistence >100.000 ô & Privacy-First Mặc Định (`NFR-PRIV-01`)**: Trong mã nguồn `ComparisonDatabase`, mặc định `persistRawCellValues = false` (Data Minimization — chỉ lưu thống kê và phân loại `Modified/Added/Removed`, không lưu giá trị ô thô trừ khi người dùng chủ động bật opt-in trong Cài đặt; không tự động xóa dữ liệu lịch sử cũ khi nâng cấp).
  - **OCR Bảng Offline (ML Kit Mặc Định) & Phân tách xác nhận ô rủi ro**: ML Kit Latin đóng gói sẵn hoạt động **100% offline từ lần mở đầu tiên** (đã kiểm chứng cài mới ở chế độ Airplane Mode trên Android API 35 ARM64). Luồng review tách biệt xác nhận hàng loạt ô sạch (`confirmUnflaggedCells`) với xác nhận riêng cho các ô có cảnh báo ngữ nghĩa/cấu trúc hoặc thiếu vùng nhận dạng (`confirmFlaggedCells` và hộp thoại xác nhận rủi ro tường minh). Nhánh `PP-OCRv6 Tiny + SLANet_plus` giữ ở chế độ opt-in thử nghiệm (`dytavaPaddleOcr=true`).
  - **Material 3 Light/Dark Mode, Accessibility `2.0x` & Đóng gói Android**: Hỗ trợ đầy đủ Giao diện Sáng / Tối / Theo hệ thống, đã kiểm thử `219/219` bài test mobile + `18/18` bài test core (bao gồm độ tương phản WCAG AA, mức phóng chữ `2.0x`, bảng rộng 16 cột, xoay ngang và keyboard inset). Bản Release ARM64 APK (`app.dytava.mobile`) đạt `35,55 MB` (`37,89 MB` tổng dung lượng sau cài đặt, RAM PSS ~`83 MB` khi khởi chạy trên Android API 35); hỗ trợ nạp khóa ký phát hành qua `mobile/android/key.properties` và fallback tường minh về debug signing cho môi trường đánh giá đồ án khi chưa cấp keystore riêng.

**Quyết định phạm vi kỹ thuật 11/11/2026:** [9 ADR Android P0](docs-dytava/decisions/ADR_REGISTER_P0_2026-11-11.md) chốt OCR ảnh PNG/JPEG có review vào P0; XLSX/CSV/TSV là nguồn bảng tính P0; JSON và iOS thuộc P1. Xem báo cáo kiểm chứng thực tế tại [`test-results/mobile-validation/QA_RECHECK_2026-12-08.md`](test-results/mobile-validation/QA_RECHECK_2026-12-08.md).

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

**Mobile Android (macOS Apple Silicon, chỉ VS Code, không cần Android Studio hay điện thoại vật lý):** đọc [RUN_PROJECT.md](docs-dytava/guides/RUN_PROJECT.md). Cài Android SDK Command-line Tools và tạo AVD (`Pixel_6a`, Android API 35 ARM64) trước khi chạy `flutter run`. Bản mobile (`app.dytava.mobile`) hỗ trợ nhập tệp thực XLSX/CSV/TSV, nhận dạng bảng từ ảnh PNG/JPEG hoàn toàn offline với ML Kit có bước review provenance, đối chiếu nhiều worksheet theo vị trí/khóa/chuỗi, lưu lịch sử SQLite (mặc định không lưu giá trị ô thô theo `NFR-PRIV-01`) và xuất CSV, JSON cùng hai định dạng PDF Unicode.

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
