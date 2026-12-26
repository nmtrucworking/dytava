<div align="center">

<img src="mobile/assets/dytava/brand/svg/dytava-app.svg" alt="Dytava App Icon" width="88">

<h1>Dytava</h1>
<p><strong>Excel Compare &amp; Semantic Difference Engine</strong></p>
<p>
  Nền tảng so sánh bảng tính và phát hiện sai khác ngữ nghĩa đa nền tảng —<br>
  <strong>Offline-First</strong>, <strong>Privacy-by-Default</strong>, tích hợp <strong>OCR bảng cục bộ có truy vết nguồn gốc</strong>.
</p>

<!-- Status & Platform Badges (APK Figma 2026 Forest Green Palette) -->
<p>
  <a href="https://github.com/nmtrucworking/dytava/actions/workflows/ci.yml">
    <img src="https://img.shields.io/badge/CI-GitHub%20Actions-185C37?style=flat-square&logo=githubactions&logoColor=white" alt="CI Status">
  </a>
  <img src="https://img.shields.io/badge/Flutter-3.x-107C41?style=flat-square&logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Dart-%E2%89%A53.8-185C37?style=flat-square&logo=dart&logoColor=white" alt="Dart">
  <img src="https://img.shields.io/badge/Node.js-%E2%89%A524-107C41?style=flat-square&logo=node.js&logoColor=white" alt="Node.js">
  <img src="https://img.shields.io/badge/Android-API%2024%E2%80%9336%20(ARM64)-185C37?style=flat-square&logo=android&logoColor=white" alt="Android API">
  <img src="https://img.shields.io/badge/SQLite-Local%20Storage-1F2937?style=flat-square&logo=sqlite&logoColor=white" alt="SQLite">
</p>

<!-- Quality & Release Badges -->
<p>
  <img src="https://img.shields.io/badge/Privacy-100%25%20Offline-107C41?style=flat-square" alt="Privacy First">
  <img src="https://img.shields.io/badge/APK%20Release-35.55%20MB%20(ARM64)-185C37?style=flat-square" alt="ARM64 APK Size">
  <img src="https://img.shields.io/badge/Tests-53%20Web%20%7C%2019%20Core%20%7C%20219%20Mobile-107C41?style=flat-square" alt="Tests">
  <img src="https://img.shields.io/badge/Engine-UDG%203.1%20%2B%20Decimal-1F2937?style=flat-square" alt="UDG 3.1">
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-MIT-586761?style=flat-square" alt="MIT License">
  </a>
</p>

<br>

<img src="mobile/assets/dytava/figma/home-workbooks.png" alt="Dytava Workbook Comparison" width="320">

<p>
  <a href="#giao-diện-thực-tế-mobile-app"><b>Screenshots</b></a> ·
  <a href="#kiến-trúc-và-sơ-đồ-hệ-thống"><b>Kiến trúc</b></a> ·
  <a href="#bắt-đầu-nhanh"><b>Quick Start</b></a> ·
  <a href="#kiểm-chứng-benchmark-và-qa"><b>Benchmark</b></a> ·
  <a href="docs-dytava/README.md"><b>Tài liệu</b></a> ·
  <a href="test-results/mobile-validation/QA_RECHECK_2026-12-08.md"><b>Báo cáo QA</b></a>
</p>

</div>

---

## Mục lục

- [Tổng quan](#tổng-quan)
- [Chỉ số nổi bật](#chỉ-số-nổi-bật)
- [Giao diện thực tế (Mobile App)](#giao-diện-thực-tế-mobile-app)
- [Định dạng hỗ trợ](#định-dạng-hỗ-trợ)
- [Tính năng và trạng thái triển khai](#tính-năng-và-trạng-thái-triển-khai)
- [Kiến trúc và sơ đồ hệ thống](#kiến-trúc-và-sơ-đồ-hệ-thống)
- [Công nghệ sử dụng](#công-nghệ-sử-dụng)
- [Cấu trúc Monorepo](#cấu-trúc-monorepo)
- [Bắt đầu nhanh](#bắt-đầu-nhanh)
- [Hệ thống thiết kế chính thức (APK Figma 2026)](#hệ-thống-thiết-kế-chính-thức-apk-figma-2026)
- [Kiểm chứng, Benchmark và QA](#kiểm-chứng-benchmark-và-qa)
- [Trung tâm tài liệu](#trung-tâm-tài-liệu)
- [Bảo mật, quyền riêng tư và giới hạn đã biết](#bảo-mật-quyền-riêng-tư-và-giới-hạn-đã-biết)
- [Lộ trình phát triển](#lộ-trình-phát-triển)
- [Đóng góp và Giấy phép](#đóng-góp-và-giấy-phép)

---

## Tổng quan

**Dytava** (tên mã hệ sinh thái **ExcelCompare**) là nền tảng đối chiếu dữ liệu bảng tính ở cấp độ **ô (cell-level)** và **kiểu dữ liệu ngữ nghĩa (semantic diff)**, phục vụ kiểm toán, nghiên cứu học thuật, tài chính và vận hành kho vận — nơi mọi sai lệch như `8.5` với `8,5`, `00492` với `492`, công thức thiếu cache, hay ảnh nhúng trong ô (*Place in Cell*) đều được phân loại minh bạch thay vì ép kiểu ngầm.

Dự án được tổ chức theo mô hình **Monorepo** gồm 3 trụ cột độc lập:

1. **Pure Dart Semantic Core (`packages/excelcompare_core/`):** Lõi đối chiếu kiểu dữ liệu, số học thập phân chính xác (`Decimal`), ánh xạ worksheet thông minh và phân loại trạng thái không phụ thuộc UI hay SDK nền tảng.
2. **Flutter Mobile App (`mobile/`, `app.dytava.mobile`):** Ứng dụng Android (P0, iOS P1) chạy **100% offline từ lần mở đầu tiên**, sử dụng background isolate cho phân tích tệp, OCR bảng bằng ML Kit Latin đóng gói sẵn có bước review provenance, lịch sử SQLite phân trang trên đĩa và xuất báo cáo CSV/JSON/PDF Unicode.
3. **Web Client & Express API (`web/` + `server/`):** Công cụ so sánh chạy cục bộ 100% phía trình duyệt (Web Worker) kèm Admin Portal quản lý policy, bản phát hành, feature flags và nhật ký kiểm toán Zero-PII trên SQLite.

---

## Chỉ số nổi bật

<table>
  <tr>
    <td align="center" width="20%">
      <h3>35.55 MB</h3>
      <sub>Release APK ARM64<br><code>37.89 MB</code> sau cài đặt</sub>
    </td>
    <td align="center" width="20%">
      <h3>823 ms</h3>
      <sub>Cold Start Offline<br>Airplane Mode (API 35)</sub>
    </td>
    <td align="center" width="20%">
      <h3>83.8 MB</h3>
      <sub>RAM PSS khởi chạy<br>Peak <code>262.92 MB</code> (&lt; 512 MB)</sub>
    </td>
    <td align="center" width="20%">
      <h3>291+ Tests</h3>
      <sub>53 Web · 19 Core · 219 Mobile<br>140 Parity cases</sub>
    </td>
    <td align="center" width="20%">
      <h3>0 Bytes</h3>
      <sub>Dữ liệu thô gửi cloud<br><code>persistRaw = false</code> mặc định</sub>
    </td>
  </tr>
</table>

> <sub>Số liệu runtime mobile đo thực tế trên `Pixel_6a` (Android 15 / API 35 ARM64) ngày 08/12/2026 — xem [`QA_RECHECK_2026-12-08.md`](test-results/mobile-validation/QA_RECHECK_2026-12-08.md). Số liệu `53 Web` và `19 Core` được chạy kiểm chứng trực tiếp bằng `npm test` và `dart test`.</sub>

---

## Giao diện thực tế (Mobile App)

Ảnh chụp trực tiếp từ bản **Dytava Android (`app.dytava.mobile`)** chạy hoàn toàn **Offline (Airplane Mode)** theo chuẩn thiết kế **Figma 2026 Forest Green (`#107C41` / `#185C37`)**:

<table>
  <tr>
    <td align="center" width="25%">
      <img src="reports/papers-latex/figures/hdsd/hdsd_01_home.png" width="200" alt="Home Screen"><br>
      <sub><b>1. Trang chủ (Home)</b><br>Bắt đầu nhanh và lịch sử 7 ngày</sub>
    </td>
    <td align="center" width="25%">
      <img src="reports/papers-latex/figures/hdsd/hdsd_02_choose_source.png" width="200" alt="Choose Source"><br>
      <sub><b>2. Chọn nguồn A/B</b><br>Tải tệp hoặc quét ảnh OCR</sub>
    </td>
    <td align="center" width="25%">
      <img src="reports/papers-latex/figures/hdsd/hdsd_03_import_paired.png" width="200" alt="Sheet Pairing"><br>
      <sub><b>3. Tự động ghép Sheet</b><br>7/7 cặp sheet đã nhận diện</sub>
    </td>
    <td align="center" width="25%">
      <img src="reports/papers-latex/figures/hdsd/hdsd_04_comparing.png" width="200" alt="Comparing Progress"><br>
      <sub><b>4. Tiến trình xử lý</b><br>Background Isolate và nút Hủy</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="25%">
      <img src="reports/papers-latex/figures/hdsd/hdsd_05_results_summary.png" width="200" alt="Results Summary"><br>
      <sub><b>5. Tổng quan kết quả</b><br>Tỷ lệ khớp 99.93% và bộ lọc</sub>
    </td>
    <td align="center" width="25%">
      <img src="reports/papers-latex/figures/hdsd/hdsd_06_table_view.png" width="200" alt="Table View"><br>
      <sub><b>6. Bảng đối chiếu A/B</b><br>Xem song song theo worksheet</sub>
    </td>
    <td align="center" width="25%">
      <img src="reports/papers-latex/figures/hdsd/hdsd_07_change_detail.png" width="200" alt="Change Detail"><br>
      <sub><b>7. Chi tiết thay đổi</b><br>So sánh ảnh nhúng trong ô</sub>
    </td>
    <td align="center" width="25%">
      <img src="reports/papers-latex/figures/hdsd/hdsd_08_storage_privacy.png" width="200" alt="Storage & Privacy"><br>
      <sub><b>8. Lưu trữ và Quyền riêng tư</b><br>Tắt lưu văn bản ô mặc định</sub>
    </td>
  </tr>
</table>

---

## Định dạng hỗ trợ

| Định dạng | Vai trò | Mobile (Android) | Web Client | Ghi chú kỹ thuật |
| :--- | :---: | :---: | :---: | :--- |
| **XLSX** | Đầu vào | Đầy đủ | Đầy đủ | Đa sheet (kể cả sheet ẩn/rỗng), bảo toàn kiểu gốc và đối chiếu byte ảnh *Place in Cell* |
| **CSV / TSV** | Đầu vào | Đầy đủ | Đầy đủ | Mobile dùng streaming UTF-8 chunked parser trong background isolate |
| **TXT** | Đầu vào | Hỗ trợ | Hỗ trợ | Tự động nhận diện dấu phân cách |
| **JSON** | Đầu vào | P1 (kế hoạch) | Đầy đủ | Đã hỗ trợ trên Web; mobile ưu tiên lộ trình P1 |
| **PNG / JPEG** | Đầu vào (OCR) | Offline ML Kit | P1 (kế hoạch) | Có bước review và xác nhận từng ô có provenance |
| **CSV / JSON** | Xuất báo cáo | Đầy đủ | Đầy đủ | Giữ nguyên cấu trúc thống kê và giải thích sai khác |
| **PDF Dytava** | Xuất báo cáo | Unicode TTF | Preview / CLI | Nhúng font `BeVietnamPro`, 8 phần theo chuẩn thương hiệu (`dytavaReportPdf`) |
| **PDF Diff A/B** | Xuất báo cáo | Unicode TTF | Thiết kế | Bảng hợp nhất tô màu trạng thái, chia dải cột ngang (`mergedDiffPdf`) |

---

## Tính năng và trạng thái triển khai

> Phân biệt rõ tính năng **đã kiểm chứng thực tế**, **thử nghiệm opt-in**, và **mục tiêu thiết kế**.

| Icon | Hạng mục | Mô tả chi tiết | Trạng thái |
| :---: | :--- | :--- | :---: |
| <img src="docs-dytava/assets/icons/compare.svg" width="28" alt="UDG"> | **UDG 3.1 Semantic Diff** | Đối chiếu theo **vị trí** (địa chỉ ô gốc `A1`), **khóa chính** (`KEY`, bảo toàn số 0 đầu/hoa-thường/khoảng trắng) hoặc **căn chỉnh chuỗi**; khóa rỗng/trùng phân loại `RecordUnresolved` thay vì dừng job | ![Verified](https://img.shields.io/badge/-Verified-107C41?style=flat-square) |
| <img src="docs-dytava/assets/icons/dtype-decimal.svg" width="28" alt="Decimal"> | **Số học `Decimal` chính xác** | Tránh sai số dấu phẩy động IEEE 754; hỗ trợ dung sai tuyệt đối theo field policy, fail-closed (`policy/invalid_tolerance`) khi cấu hình sai | ![Verified](https://img.shields.io/badge/-Verified-107C41?style=flat-square) |
| <img src="docs-dytava/assets/icons/workbook.svg" width="28" alt="Workbook"> | **Ghép cặp Worksheet và Ảnh nhúng** | Tự động ghép sheet theo tên có nghĩa rồi cấu trúc (không dựa vào `Sheet1`/`Sheet2` mặc định); so sánh byte ảnh *Place in Cell* qua metadata/`richData`/relationships | ![Verified](https://img.shields.io/badge/-Verified-107C41?style=flat-square) |
| <img src="docs-dytava/assets/icons/ocr.svg" width="28" alt="OCR"> | **Offline Table OCR + Review** | ML Kit Latin đóng gói sẵn chạy **100% offline**; khoanh vùng homography, tái tạo lưới (header đa cấp, ô gộp), tách biệt xác nhận ô sạch (`confirmUnflaggedCells`) và ô rủi ro (`confirmFlaggedCells`) | ![Verified](https://img.shields.io/badge/-Verified-107C41?style=flat-square) |
| <img src="docs-dytava/assets/icons/privacy.svg" width="28" alt="Privacy"> | **Privacy-First và SQLite >100k ô** | Mặc định `persistRawCellValues = false` (`NFR-PRIV-01`): chỉ lưu thống kê và vị trí thay đổi, không lưu văn bản ô thô trừ khi bật opt-in; phân trang trên đĩa, tự động dọn phiên sau 7 ngày (gia hạn 1 lần +4 ngày) | ![Verified](https://img.shields.io/badge/-Verified-107C41?style=flat-square) |
| <img src="docs-dytava/assets/icons/report.svg" width="28" alt="Export"> | **Xuất báo cáo Unicode PDF/CSV/JSON** | Nạp đủ 100% ô từ SQLite cho luồng xuất kể cả khi UI đang phân trang; chặn fail-closed (`EXPORT_RAW_VALUES_NOT_PERSISTED`) nếu thiếu dữ liệu thô; kiểm chứng `/ToUnicode` CMap | ![Verified](https://img.shields.io/badge/-Verified-107C41?style=flat-square) |
| <img src="docs-dytava/assets/icons/settings.svg" width="28" alt="Theme"> | **Light/Dark Mode và Accessibility** | Material 3 (`DytavaPalette`), tương phản WCAG AA, phóng chữ **`2.0x`**, hỗ trợ `320–1024dp`, xoay ngang kèm bàn phím ảo, tôn trọng giảm chuyển động | ![Verified](https://img.shields.io/badge/-Verified-107C41?style=flat-square) |
| <img src="docs-dytava/assets/icons/offline.svg" width="28" alt="Web"> | **Web Client và Admin Portal** | So sánh phía trình duyệt với Web Worker; backend Express 5 + SQLite quản lý tài khoản, releases, policies, feature flags và Zero-PII audit logs | ![Verified](https://img.shields.io/badge/-Verified-107C41?style=flat-square) |
| <img src="docs-dytava/assets/icons/policy.svg" width="28" alt="Opt-in"> | **PP-OCRv6 Tiny + SLANet_plus** | Nhánh OCR học sâu ONNX Runtime 1.21.1 + OpenCV 4.10.0 cho benchmark nghiên cứu (bật qua cờ `dytavaPaddleOcr=true`) | ![Opt-in](https://img.shields.io/badge/-Opt--in-855916?style=flat-square) |
| <img src="docs-dytava/assets/icons/warning.svg" width="28" alt="Target"> | **Streaming End-to-End 1 GB/tệp** | Đã đặt cổng `maxFileBytes = 1.000.000.000` byte, streaming CSV/TSV và chặn ZIP bomb `> 200:1`; XLSX/compare/export vẫn materialize trong RAM | ![Target](https://img.shields.io/badge/-Unverified%201GB-586761?style=flat-square) |
| <img src="docs-dytava/assets/icons/pending.svg" width="28" alt="iOS"> | **iOS Target** | Đã có project `mobile/ios/`, chưa nằm trong release gate Android P0 | ![P1](https://img.shields.io/badge/-P1-586761?style=flat-square) |

---

## Kiến trúc và sơ đồ hệ thống

### 1. Kiến trúc tổng thể Monorepo

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#E7F3EB','primaryTextColor':'#1F2937','primaryBorderColor':'#107C41','lineColor':'#185C37','secondaryColor':'#F5F8F6','tertiaryColor':'#FFFFFF','clusterBkg':'#F5F8F6','clusterBorder':'#DCE3DC','fontFamily':'Inter, sans-serif'}}}%%
flowchart TB
    subgraph Clients["Lớp giao diện người dùng (Clients)"]
        M["Flutter Mobile App\n(mobile/ · Android P0 / iOS P1)\nMaterial 3 · Light/Dark · Offline"]
        W["Web Client & Admin Portal\n(web/ · Browser Web Worker)\nZero-Upload Spreadsheet Diff"]
    end

    subgraph Core["Lõi đối chiếu dùng chung"]
        C["Pure Dart Core\n(packages/excelcompare_core)\nUDG 3.1 · Decimal · Sheet Mapping"]
    end

    subgraph MobileInfra["Hạ tầng Mobile cục bộ (100% Offline)"]
        ISO["Background Isolates\nXLSX/CSV/TSV Streaming Parser"]
        OCR["Offline Table OCR\nML Kit Latin (Default) · Review Gate"]
        DB["Local SQLite\n>100k ô · Retention 7 ngày\npersistRaw = false"]
        EXP["Exporters\nCSV · JSON · PDF Dytava · Merged Diff PDF"]
    end

    subgraph Backend["Backend quản trị độc lập (server/)"]
        API["Express 5 API\nHelmet · Rate Limit · Zod · Auth"]
        SDB["Server SQLite\nUsers · Policies · Releases · Audit Logs"]
    end

    M --> C
    M --> ISO
    M --> OCR
    M --> DB
    M --> EXP
    ISO --> C
    OCR --> C
    W -->|"Local JS Engine / Worker"| W
    W -.->|"Chỉ metadata (Zero-PII)"| API
    API --> SDB
```

### 2. Pipeline so sánh ngữ nghĩa (UDG 3.1)

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#E7F3EB','primaryTextColor':'#1F2937','primaryBorderColor':'#107C41','lineColor':'#185C37','secondaryColor':'#F5F8F6','tertiaryColor':'#FFFFFF','clusterBkg':'#F5F8F6','clusterBorder':'#DCE3DC','fontFamily':'Inter, sans-serif'}}}%%
flowchart LR
    A["Nguồn A\n(XLSX/CSV/TSV/Ảnh)"] --> G{"Preflight &\nCổng 1 GB / ZIP Bomb"}
    B["Nguồn B\n(XLSX/CSV/TSV/Ảnh)"] --> G

    G --> P["Parse & Ánh xạ\nSheet Pairing · Header\nPlace-in-Cell Image Bytes"]
    P --> N["Chuẩn hóa\nDecimal · NFC · Date\nLeading Zeros · Policy"]

    N --> M{"Chế độ ghép"}
    M -->|"KEY"| M1["Khóa chuẩn hóa\nTrùng/rỗng -> RecordUnresolved"]
    M -->|"POSITIONAL"| M2["Địa chỉ ô gốc\n(A1, B2...)"]
    M -->|"SEQUENCE"| M3["Căn chỉnh có thứ tự"]

    M1 --> V["4 Kết luận ô"]
    M2 --> V
    M3 --> V

    subgraph Verdicts["Semantic Verdicts (APK Palette)"]
        V1["EXACT (#107C41)"]
        V2["EQUIVALENT (#107C41)"]
        V3["DIFFERENT (#A74238)"]
        V4["UNRESOLVED (#F59E0B)"]
    end

    V --> Verdicts
    Verdicts --> R["Kết quả · Disk Filter\nCSV / JSON / PDF Reports"]

    style V1 fill:#ECFDF5,stroke:#107C41,color:#1F2937
    style V2 fill:#F4FDE8,stroke:#107C41,color:#1F2937
    style V3 fill:#FEF2F2,stroke:#A74238,color:#A74238
    style V4 fill:#FFFBEB,stroke:#F59E0B,color:#855916
```

### 3. Luồng OCR bảng offline và xác nhận Provenance

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#E7F3EB','primaryTextColor':'#1F2937','primaryBorderColor':'#107C41','lineColor':'#185C37','actorBkg':'#E7F3EB','actorBorder':'#107C41','actorTextColor':'#185C37','noteBkgColor':'#F5F8F6','noteBorderColor':'#DCE3DC','fontFamily':'Inter, sans-serif'}}}%%
sequenceDiagram
    actor User as Người dùng
    participant UI as Review UI
    participant Pre as Image Guard / Homography
    participant ML as ML Kit Latin (Offline)
    participant Grid as Table Engine
    participant Core as UDG 3.1 Core

    User->>UI: Chọn / chụp ảnh bảng (PNG/JPEG)
    UI->>Pre: Kiểm tra kích thước (<= 12 MP) & cắt góc
    Pre->>ML: Nhận dạng cục bộ (bounded overlapping tiles)
    ML-->>Grid: Tokens + Bounding Polygons
    Grid-->>UI: Lưới bảng (header đa cấp, ô gộp) + cảnh báo rủi ro
    Note over UI: Tách biệt xác nhận hàng loạt<br/>ô sạch và ô có rủi ro
    User->>UI: confirmUnflaggedCells()
    User->>UI: Sửa / confirmFlaggedCells() (tường minh)
    UI->>Core: Bàn giao snapshot đóng băng + SHA-256 + Receipts
    Core-->>UI: Sẵn sàng đối chiếu với nguồn còn lại
```

<details>
<summary><b>Xem thêm sơ đồ vector SVG chính thức từ <code>docs-dytava/diagrams/</code></b></summary>

<br>

| Input Pipeline (`architecture.svg`) | Activity tổng quan (`01-overview.svg`) |
| :---: | :---: |
| <img src="docs-dytava/diagrams/architecture.svg" width="420" alt="Input Pipeline Architecture"> | <img src="docs-dytava/diagrams/mobile-activities/01-overview.svg" width="420" alt="Mobile Activity Overview"> |

| Components & Ports (`02-components.svg`) | Phân lớp UDG 3.1 (`06-udg-layers.svg`) |
| :---: | :---: |
| <img src="docs-dytava/diagrams/mobile-models/02-components.svg" width="420" alt="Components and Ports"> | <img src="docs-dytava/diagrams/mobile-models/06-udg-layers.svg" width="420" alt="UDG 3.1 Layers"> |

| Worker & Atomic Publish (`04-worker-publish.svg`) | Chỉ mục đầy đủ |
| :---: | :---: |
| <img src="docs-dytava/diagrams/mobile-sequences/04-worker-publish.svg" width="420" alt="Worker Atomic Publish Sequence"> | Toàn bộ **30 sơ đồ** (Activity, Sequence, State, ERD, Class, Deployment):<br><b>[`docs-dytava/diagrams/README.md`](docs-dytava/diagrams/README.md)</b> |

</details>

---

## Công nghệ sử dụng

| Tầng | Công nghệ / Thư viện chính | Mục đích |
| :--- | :--- | :--- |
| **Mobile UI** | Flutter, Dart, `flutter_svg`, `flutter_localizations`, `intl` | Giao diện đa ngôn ngữ (VI/EN), Material 3 Light/Dark, vector SVG |
| **Core & Math** | `decimal`, `crypto`, `archive`, `xml`, `csv`, `excel` | Số học thập phân chính xác, SHA-256, giải nén ZIP an toàn, parse XLSX/CSV |
| **On-Device OCR** | `google_mlkit_text_recognition`, `image`, `image_picker` *(opt-in: ONNX Runtime 1.21.1, OpenCV 4.10.0)* | Nhận dạng bảng offline từ ảnh PNG/JPEG, homography và tiling |
| **Local Storage & PDF** | `sqflite`, `sqflite_common_ffi`, `path_provider`, `pdf`, `flutter_local_notifications` | Lưu trữ SQLite cục bộ, thông báo gia hạn 7 ngày, xuất PDF Unicode `BeVietnamPro` |
| **Web Client** | HTML/CSS/ES Modules, Web Worker, `esbuild`, `exceljs`, `papaparse`, `fflate`, `saxes` | So sánh hoàn toàn trên trình duyệt không tải tệp lên server |
| **Backend API** | Node.js 24+, Express 5, `helmet`, `express-rate-limit`, `zod`, SQLite | API quản trị, xác thực phiên, CSP bảo mật, Zero-PII audit logs |
| **Testing & CI** | `node --test`, `dart test`, `flutter test`, `integration_test`, `Playwright`, GitHub Actions | Kiểm thử unit, widget, parity, E2E, OCR thiết bị và benchmark RAM |

---

## Cấu trúc Monorepo

```text
excelcompare/
├── mobile/                      # Ứng dụng Flutter (Android P0 / iOS P1 · app.dytava.mobile)
│   ├── android/                 # Gradle, R8/ProGuard, signing qua key.properties, paddle-sdk (opt-in)
│   ├── ios/                     # Cấu hình Xcode Runner (lộ trình P1)
│   ├── assets/                  # Fonts (Inter, Be Vietnam Pro, IBM Plex Mono) & 101 SVG + Figma assets
│   ├── lib/
│   │   ├── app/                 # Composition root (DI)
│   │   ├── application/         # WorkflowController, state transitions & guards
│   │   ├── design_system/       # DytavaColors (Light/Dark), typography, icons & UI components
│   │   ├── domain/              # Workbook comparison, text/word diff, smart proposals
│   │   ├── features/            # Screens: workflow, results, history, export, settings, diagnostics
│   │   ├── infrastructure/      # SQLite DB, file upload (1 GB/ZIP guard), exporters (CSV/JSON/PDF)
│   │   ├── l10n/                # Bản địa hóa Tiếng Việt / English
│   │   └── ocr/                 # Pipeline OCR bảng, table graph, risk validator & session
│   ├── test/                    # 31 test files (219+ tests: unit, widget, OCR, parity, benchmark)
│   ├── integration_test/        # Kiểm thử OCR thực tế & Peak RAM benchmark trên thiết bị/máy ảo
│   └── tool/                    # Script build APK compact, chuẩn bị model Paddle & đo dung lượng cài đặt
│
├── packages/
│   └── excelcompare_core/       # Pure Dart Semantic Core (UDG 3.1, Decimal, Sheet Mapping · 19 tests)
│
├── web/                         # Web Client (Zero-Upload) & Admin Portal UI
│   ├── assets/                  # Logos SVG/PNG, design tokens, icons, format SVGs & fonts
│   ├── css/                     # Brand tokens, typography, responsive & report styles
│   └── js/                      # Compare engine, Web Worker, file parser, report renderer, admin portal
│
├── server/                      # Backend Express 5 + SQLite (API quản trị, auth, audit logs)
│   └── migrations/              # SQLite schema migrations
│
├── tests/                       # 5 bộ test Node.js (53/53 PASS) + Playwright E2E + golden fixtures
├── scripts/                     # Build web, backup DB, create admin, render PDF, parity & diagram checks
├── research/ocr/                # Nghiên cứu model OCR, benchmark evaluator & tối ưu kích thước APK
├── docs-dytava/                 # Kho tài liệu kỹ thuật đầy đủ (PRD, SRS, NFR, SAD, UDG 3.1, ADRs, 30 diagrams)
├── test-results/                # Bộ 6 tệp XLSX thực tế, kết quả đánh giá & báo cáo QA Release Checklist
├── reports/papers-latex/        # Báo cáo đồ án XeLaTeX & 8 ảnh chụp màn hình ứng dụng (figures/hdsd/)
├── .github/workflows/ci.yml     # GitHub Actions CI: Web + Dart Core + Flutter Mobile
└── package.json                 # Scripts & dependencies Node.js (>= 24.0.0)
```

---

## Bắt đầu nhanh

### Yêu cầu môi trường

- **Git:** Clone **toàn bộ monorepo** (vì `mobile/pubspec.yaml` phụ thuộc path `../packages/excelcompare_core`).
- **Node.js >= 24.0.0** (theo `package.json`) — cho Web Client, Express API và Report CLI.
- **Flutter SDK** kèm Dart SDK **`>=3.8.0 <4.0.0`** — cho Mobile và Pure Dart Core.
- **Android SDK Command-line Tools** (không bắt buộc cài Android Studio) — nếu chạy Android Emulator.

> **macOS Apple Silicon + VS Code (không cần Android Studio):** xem hướng dẫn chi tiết tại [`docs-dytava/guides/RUN_PROJECT.md`](docs-dytava/guides/RUN_PROJECT.md).

### 1. Chạy Web Client và Express Backend

```bash
# Cài dependencies từ thư mục gốc repo
cp .env.example .env
npm ci

# Chạy môi trường development (build web assets + watch backend)
npm run dev
```

Truy cập:
- **Ứng dụng so sánh Web:** `http://localhost:3000`
- **Admin Portal:** `http://localhost:3000/#/admin/overview`
- **Health Check API:** `http://localhost:3000/api/health` -> `{"status":"ok","version":"1.0.0"}`

```bash
# Build production & khởi chạy
npm run build && npm start

# Tạo tài khoản quản trị (mật khẩu tối thiểu 12 ký tự)
npm run admin:create

# Xuất PDF báo cáo mẫu theo template Dytava 1.0.0
npm run report:render
```

### 2. Chạy Mobile App (Flutter / Android)

```bash
# Terminal 1: Khởi động Android Emulator (Pixel_6a · API 35 ARM64)
emulator -avd Pixel_6a -gpu host

# Terminal 2: Cài packages & chạy ứng dụng từ mobile/
cd mobile
flutter pub get
flutter devices
flutter run
```

**Đóng gói Release APK ARM64 (`app.dytava.mobile`):**

```bash
cd mobile

# Mặc định: tối ưu dung lượng sau cài đặt (35.55 MB APK · 37.89 MB installed · 0 byte .so trích xuất)
python3 tool/build_compact_apk.py

# Tùy chọn: tối ưu kích thước tải về (~18.6 MB APK · ~55.8 MB installed)
python3 tool/build_compact_apk.py --legacy-compact-apk --max-mb 20

# Hoặc build trực tiếp bằng Flutter
flutter build apk --release --split-per-abi
```

> **Ký phát hành (Release Signing):** Đặt khóa phát hành tại `mobile/android/key.properties` (xem mẫu `mobile/android/key.properties.example`). Khi chưa cấu hình, Gradle ghi log tường minh và fallback về `signingConfigs.debug` để tiện kiểm thử nội bộ.

### 3. Kiểm thử toàn bộ Monorepo

```bash
# 1. Web & Node.js Engine (53/53 tests)
npm test

# 2. Pure Dart Semantic Core (19/19 tests)
cd packages/excelcompare_core && dart pub get && dart analyze && dart test

# 3. Flutter Mobile App (219+ tests)
cd mobile && flutter analyze && flutter test

# 4. Playwright E2E (từ gốc repo)
npx playwright install chromium && npm run test:e2e

# 5. Đối chiếu bộ 6 tệp XLSX thực tế
python3 scripts/validate-real-workbooks.py --check
```

---

## Hệ thống thiết kế chính thức (APK Figma 2026)

Nguồn sự thật duy nhất của branding đang đóng gói trong APK **`app.dytava.mobile`** nằm tại [`mobile/lib/design_system/dytava_colors.dart`](mobile/lib/design_system/dytava_colors.dart) và [`mobile/assets/dytava/figma/`](mobile/assets/dytava/figma/).

### 1. Bộ nhận diện ứng dụng

| Thành phần | Tệp nguồn chính thức | Xem trước |
| :--- | :--- | :---: |
| **App Launcher Icon** | `mobile/assets/dytava/brand/svg/dytava-app.svg` | <img src="mobile/assets/dytava/brand/svg/dytava-app.svg" width="52" alt="Dytava App Icon"> |
| **Home Brand Mark** | `mobile/assets/dytava/figma/home-logo.svg` | <img src="mobile/assets/dytava/figma/home-logo.svg" width="44" alt="Dytava Home Mark"> |
| **Launch Mark** | `mobile/assets/dytava/figma/launch-mark.svg` | <img src="mobile/assets/dytava/figma/launch-mark.svg" width="48" alt="Dytava Launch Mark"> |
| **Home Hero Illustration** | `mobile/assets/dytava/figma/home-workbooks.png` | <img src="mobile/assets/dytava/figma/home-workbooks.png" width="76" alt="Dytava Hero"> |

### 2. Bảng màu chuẩn (`DytavaColors`)

| Token | Light Mode | Dark Mode | Vai trò |
| :--- | :---: | :---: | :--- |
| **Primary** | ![#107C41](https://img.shields.io/badge/-%23107C41-107C41?style=flat-square) | ![#1E9E57](https://img.shields.io/badge/-%231E9E57-1E9E57?style=flat-square) | CTA chính, nút đối chiếu, thanh tiến trình |
| **Primary Dark** | ![#185C37](https://img.shields.io/badge/-%23185C37-185C37?style=flat-square) | ![#153224](https://img.shields.io/badge/-%23153224-153224?style=flat-square) | Splash, header, hero summary card |
| **Primary Light** | ![#E7F3EB](https://img.shields.io/badge/-%23E7F3EB-E7F3EB?style=flat-square) | ![#34D399](https://img.shields.io/badge/-%2334D399-34D399?style=flat-square) | Nền nhấn nhẹ, badge, pills, progress track |
| **Background** | ![#F5F8F6](https://img.shields.io/badge/-%23F5F8F6-F5F8F6?style=flat-square) | ![#0F1A1C](https://img.shields.io/badge/-%230F1A1C-0F1A1C?style=flat-square) | Nền canvas chính |
| **Surface** | ![#FFFFFF](https://img.shields.io/badge/-%23FFFFFF-FFFFFF?style=flat-square) | ![#172325](https://img.shields.io/badge/-%23172325-172325?style=flat-square) | Card, bottom sheet, elevated surface |
| **Border / Hairline** | ![#DCE3DC](https://img.shields.io/badge/-%23DCE3DC-DCE3DC?style=flat-square) | ![#29393B](https://img.shields.io/badge/-%2329393B-29393B?style=flat-square) | Đường phân tách mảnh |
| **Text Primary** | ![#1F2937](https://img.shields.io/badge/-%231F2937-1F2937?style=flat-square) | ![#F2F6F4](https://img.shields.io/badge/-%23F2F6F4-F2F6F4?style=flat-square) | Nội dung chính |
| **Text Secondary** | ![#586761](https://img.shields.io/badge/-%23586761-586761?style=flat-square) | ![#9EB0A8](https://img.shields.io/badge/-%239EB0A8-9EB0A8?style=flat-square) | Mô tả phụ |

### 3. Quy chuẩn 4 trạng thái so sánh và 3 loại thay đổi trong APK

| Trạng thái | Light Mode (Fg / Bg) | Dark Mode (Fg / Bg) | Ý nghĩa |
| :--- | :---: | :---: | :--- |
| **EXACT** | ![#107C41](https://img.shields.io/badge/-%23107C41-107C41?style=flat-square) / `#ECFDF5` | ![#34D399](https://img.shields.io/badge/-%2334D399-34D399?style=flat-square) / `#122D21` | Trùng khớp tuyệt đối về kiểu và giá trị gốc |
| **EQUIVALENT** | ![#107C41](https://img.shields.io/badge/-%23107C41-107C41?style=flat-square) / `#F4FDE8` | ![#86EFAC](https://img.shields.io/badge/-%2386EFAC-86EFAC?style=flat-square) / `#182E1B` | Khác biểu diễn nhưng tương đương sau chuẩn hóa |
| **DIFFERENT** | ![#A74238](https://img.shields.io/badge/-%23A74238-A74238?style=flat-square) / `#FEF2F2` | ![#F87171](https://img.shields.io/badge/-%23F87171-F87171?style=flat-square) / `#351B1B` | Khác biệt thực sự về giá trị hoặc ảnh nhúng |
| **UNRESOLVED** | ![#F59E0B](https://img.shields.io/badge/-%23F59E0B-F59E0B?style=flat-square) / `#FFFBEB` | ![#FBBF24](https://img.shields.io/badge/-%23FBBF24-FBBF24?style=flat-square) / `#322611` | Chưa đủ cơ sở kết luận (khóa trùng, thiếu cache) |
| **Modified** | ![#855916](https://img.shields.io/badge/-%23855916-855916?style=flat-square) / `#FFF4DD` | ![#FBBF24](https://img.shields.io/badge/-%23FBBF24-FBBF24?style=flat-square) / `#332711` | Ô bị chỉnh sửa |
| **Added** | ![#107C41](https://img.shields.io/badge/-%23107C41-107C41?style=flat-square) / `#E7F3EB` | ![#4ADE80](https://img.shields.io/badge/-%234ADE80-4ADE80?style=flat-square) / `#132F21` | Ô hoặc hàng được thêm |
| **Removed** | ![#A74238](https://img.shields.io/badge/-%23A74238-A74238?style=flat-square) / `#FCECE8` | ![#F87171](https://img.shields.io/badge/-%23F87171-F87171?style=flat-square) / `#361A1A` | Ô hoặc hàng bị xóa |
| **Same** | ![#9CA3AF](https://img.shields.io/badge/-%239CA3AF-9CA3AF?style=flat-square) / `#F3F4F6` | ![#94A3B8](https://img.shields.io/badge/-%2394A3B8-94A3B8?style=flat-square) / `#1E292B` | Không thay đổi |

**Typography chính thức (đóng gói cục bộ):** `Inter` (UI và số liệu tabular), `Be Vietnam Pro` (PDF Unicode / fallback tiếng Việt), `IBM Plex Mono` (mã định danh, hash). Chi tiết lịch sử thiết kế tại [`docs-dytava/branding.md`](docs-dytava/branding.md).

---

## Kiểm chứng, Benchmark và QA

### Kết quả kiểm thử tự động

| Phân hệ | Lệnh kiểm tra | Kết quả | Ghi chú |
| :--- | :--- | :---: | :--- |
| **Web & Node.js Engine** | `npm test` | **53/53 PASS** | Engine, alignment, workbook mapping, in-cell images, API, report renderer (`~2.5s`) |
| **Pure Dart Core** | `dart test` | **19/19 PASS** | Semantic PoC, `WebCellEngine` (`Decimal`), `sheet_mapping`, formula cache |
| **Flutter Mobile** | `flutter test` | **219/219 PASS** | 31 test files: workflow, SQLite, retention, OCR (41/41), parity (140 cases), WCAG AA, `2.0x` scale |
| **Offline Device OCR** | `integration_test/ocr_real_image_test.dart` | **PASS** | Chạy cài mới ở Airplane Mode trên Android API 35 ARM64 (`spss_tables.jpg` vs `.xlsx`) |

### Hồ sơ hiệu năng Android (`Pixel_6a` · Android 15 API 35 ARM64)

| Chỉ số | Kết quả đo thực tế | Ngưỡng / Ghi chú |
| :--- | :---: | :--- |
| **Release APK Size** (`useLegacyPackaging=false`) | **`35.55 MB`** (`35,546,019` bytes) | `0` byte `.so` trích xuất ra đĩa |
| **Installed Footprint** (`StorageStatsManager`) | **`37.89 MB`** (`app: 37.45 MB`, `data: 0.43 MB`) | Tùy chọn legacy compact: `~18.6 MB` APK / `~55.8 MB` installed |
| **Cold Start Offline** (Airplane Mode) | **`823 ms`** (lần rebuild mới nhất `1,953 ms`) | Không crash, không kết nối mạng |
| **Startup RAM (`TOTAL PSS`)** | **`82.96 – 83.79 MB`** | Ngưỡng trần NFR: `512 MB` |
| **Peak RAM (`--profile` AOT benchmark)** | **`262.92 MB`** PSS (`387.75 MB` RSS / `420.57 MB` `maxRss`) | Kịch bản: OCR + nhập 50k×2 CSV + compare 50k + xuất PDF 496.9 KB |

Xem ma trận đầy đủ **12/12 hạng mục P0/P1 PASS (`QA-01` -> `QA-12`)** tại [`test-results/mobile-validation/QA_RECHECK_2026-12-08.md`](test-results/mobile-validation/QA_RECHECK_2026-12-08.md) và chi tiết tối ưu APK tại [`research/ocr/APK_SIZE_OPTIMIZATION.md`](research/ocr/APK_SIZE_OPTIMIZATION.md).

---

## Trung tâm tài liệu

| Nhóm | Tài liệu chính | Nội dung |
| :--- | :--- | :--- |
| **Chỉ mục & Quản trị** | [docs-dytava/README.md](docs-dytava/README.md) · [DOCUMENT_CONTROL.md](docs-dytava/governance/DOCUMENT_CONTROL.md) · [BASELINE 3.1](docs-dytava/governance/SPECIFICATION_BASELINE_3_1.md) | Phân quyền owner, thứ tự ưu tiên và baseline bàn giao |
| **Yêu cầu & Sản phẩm** | [PRD](docs-dytava/product/PRD.md) · [SRS](docs-dytava/requirements/SRS.md) · [NFR](docs-dytava/requirements/NFR.md) · [BRD](docs-dytava/requirements/BUSINESS_REQUIREMENTS.md) · [Traceability](docs-dytava/requirements/TRACEABILITY_MATRIX.md) | US-01..15, FR-001..018, budget và ma trận truy vết |
| **Kiến trúc & Đặc tả** | [ARCHITECTURE.md](docs-dytava/architecture/ARCHITECTURE.md) · [UDG 3.1 Engine](docs-dytava/specs/engine/README.md) · [Input 0.2](docs-dytava/specs/input/README.md) · [Report & PDF](docs-dytava/specs/report/README.md) | 11 layer UDG 3.1, ISC-1, EX-1, workbook mapping |
| **Quyết định (ADRs)** | [ADR P0 (11/11)](docs-dytava/decisions/ADR_REGISTER_P0_2026-11-11.md) · [ADR Scope 1 GB/PDF (12/11)](docs-dytava/decisions/ADR_SCOPE_EXPANSION_2026-11-12.md) · [ADR OCR (06/12)](docs-dytava/decisions/ADR_OCR_TABLE_RECOGNITION_2026-12-06.md) | 9 quyết định Android P0, 1 GB/PDF, OCR table recognition |
| **Thiết kế & Sơ đồ** | [UI_UX_SPEC.md](docs-dytava/design/UI_UX_SPEC.md) · [branding.md](docs-dytava/branding.md) · [30 Diagrams](docs-dytava/diagrams/README.md) | Activity, Sequence, State Machine, ERD, Class, Deployment |
| **Hướng dẫn chạy** | [RUN_PROJECT.md](docs-dytava/guides/RUN_PROJECT.md) · [MOBILE_IMPLEMENTATION.md](docs-dytava/guides/MOBILE_IMPLEMENTATION.md) · [MOBILE_WEB_PARITY.md](docs-dytava/guides/MOBILE_WEB_PARITY.md) | VS Code + Emulator CLI, kiến trúc mobile và 140 parity rules |
| **README phân hệ** | [mobile/README.md](mobile/README.md) · [web/README.md](web/README.md) · [core/README.md](packages/excelcompare_core/README.md) | Hướng dẫn chi tiết cho từng package |
| **Nghiên cứu & Báo cáo** | [research/ocr/](research/ocr/README.md) · [test-results/](test-results/README.md) · [reports/papers-latex/](reports/papers-latex/README.md) | Benchmark OCR, tối ưu APK, 6 file XLSX thật và báo cáo XeLaTeX |

---

## Bảo mật, quyền riêng tư và giới hạn đã biết

### Bảo mật và Quyền riêng tư
- **Không tải dữ liệu lên cloud:** Cả Mobile App và Web Comparison Tool xử lý dữ liệu bảng tính cục bộ trên thiết bị/trình duyệt người dùng.
- **Data Minimization mặc định (`NFR-PRIV-01`):** SQLite trên mobile đặt `persistRawCellValues = false` mặc định — chỉ lưu vị trí và loại thay đổi (`Modified`/`Added`/`Removed`), không lưu nội dung ô thô trừ khi người dùng chủ động bật opt-in trong Cài đặt.
- **Phòng chống tệp độc hại:** Kiểm tra Central Directory header và chặn ZIP bomb (tỷ lệ nén `> 200:1`) trước khi cấp phát bộ đệm giải nén XLSX; kiểm tra kích thước ảnh `<= 12 MP` trước khi tạo pixel buffer.
- **Bảo mật API Backend:** `helmet` (CSP nghiêm ngặt), `express-rate-limit`, `zod` validation, mật khẩu băm an toàn / session cookies, chặn CSRF bằng custom header `x-dytava-request: 1` và origin check.

### Giới hạn kỹ thuật được ghi nhận trung thực
- **Mục tiêu 1 GB end-to-end:** Cổng chặn `1.000.000.000` byte và streaming parser CSV/TSV đã triển khai, nhưng XLSX, Comparison Engine và bộ xuất PDF vẫn materialize dữ liệu trong RAM; chưa xác minh thực nghiệm tệp thực tế 1 GB trên thiết bị di động.
- **Ảnh nhúng và công thức:** So sánh *Place in Cell* bằng byte metadata (chưa so pixel/OCR/thumbnail); ảnh nổi chỉ hiển thị cảnh báo; công thức thiếu giá trị cache trả về `UNRESOLVED`.
- **Android signing:** Chưa đính kèm production keystore trong repo; mặc định fallback về debug signing cho môi trường đồ án/đánh giá nội bộ.
- **OCR thử nghiệm:** Nhánh `PP-OCRv6 Tiny + SLANet_plus` (`14.08 MB` models) giữ ở chế độ opt-in; corpus 5.000 mẫu đánh giá quy mô lớn chưa hoàn tất.

---

## Lộ trình phát triển

- [x] **P0 Core & Web:** Semantic Diff Engine, Key/Positional alignment, Web Worker, Admin Portal, Report Template Dytava 1.0.0
- [x] **P0 Mobile (Android):** XLSX/CSV/TSV import, offline ML Kit OCR + provenance review, `Decimal` UDG 3.1, SQLite >100k ô, 7-day retention, CSV/JSON/PDF Unicode export, Light/Dark và `2.0x` Accessibility
- [x] **QA Release Hardening (08/12/2026):** Đạt `12/12` hạng mục `P0` + `P1`, ARM64 APK `35.55 MB`, kiểm chứng Airplane Mode offline
- [ ] **P1 Expansion:** Hỗ trợ nhập JSON trên Mobile, hoàn thiện iOS build và signing, tách nhỏ module UI lớn (`QA-13`)
- [ ] **P2 Scale & AI OCR:** Disk-backed streaming end-to-end cho XLSX/compare/export ở mức 1 GB, xây dựng corpus OCR 5.000 mẫu và đánh giá quantization (`QA-14`)

---

## Đóng góp và Giấy phép

Trước khi mở Pull Request, vui lòng chạy đầy đủ bộ kiểm tra:

```bash
npm run check                                                   # Build web + 53 Node tests
(cd packages/excelcompare_core && dart analyze && dart test)    # Pure Dart core
(cd mobile && flutter analyze && flutter test)                  # Flutter mobile
```

<div align="center">

Phân phối theo giấy phép **[MIT License](LICENSE)** · Phát triển và duy trì bởi **[@nmtrucworking](https://github.com/nmtrucworking)**

</div>
