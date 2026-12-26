# Dytava / ExcelCompare — Trung tâm Tài liệu Kỹ thuật

<p>
  <img src="https://img.shields.io/badge/Algorithm-UDG%203.1%20(11%20layers)-185C37?style=flat-square" alt="UDG 3.1">
  <img src="https://img.shields.io/badge/Platform-Android%20P0%20%7C%20iOS%20P1-107C41?style=flat-square" alt="Platform">
  <img src="https://img.shields.io/badge/Diagrams-30%20Mermaid%20%2B%20SVG-1F2937?style=flat-square" alt="Diagrams">
  <img src="https://img.shields.io/badge/QA%20Recheck-12%2F12%20P0%2FP1%20PASS-107C41?style=flat-square" alt="QA">
</p>

> **Trạng thái tổng quan (cập nhật 2026-12):** Tài liệu tại `docs-dytava/` bao gồm cả **đặc tả mục tiêu** (UDG 3.1, Input 0.2, 1 GB end-to-end) và **hướng dẫn triển khai thực tế**. Để xem **bằng chứng runtime và QA mới nhất**, tham khảo [`QA_RECHECK_2026-12-08.md`](../test-results/mobile-validation/QA_RECHECK_2026-12-08.md) và [`README.md` gốc](../README.md).

---

## Bản đồ quyền sở hữu tài liệu (Document Ownership)

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#E7F3EB','primaryTextColor':'#1F2937','primaryBorderColor':'#107C41','lineColor':'#185C37','secondaryColor':'#F5F8F6','tertiaryColor':'#FFFFFF','fontFamily':'Inter, sans-serif'}}}%%
flowchart TB
    ADR["ADR Decisions\n(P0 11/11 · Scope 12/11 · OCR 06/12)"]
    PRD["PRD\nPhạm vi · US-01..15"]
    SRS["SRS\nFR-001..018"]
    NFR["NFR & RP-1\nQuality · RAM/APK Budgets"]
    ARCH["Architecture (SAD)\nModule · Ports · Dataflow"]
    INP["Input Spec 0.2\nRaw · Format · Provenance · ISC-1"]
    ENG["UDG 3.1 Engine\n11 Layers · Geometry · Matching"]
    CORE["Core / CE-1\nSemantic Equivalence · Decimal"]
    REP["Report / EX-1\nCSV · JSON · 2 PDF Formats"]
    TEST["Verification & QA\nTRACEABILITY · Acceptance · QA_RECHECK"]

    ADR --> PRD
    ADR --> ARCH
    PRD --> SRS
    SRS --> ARCH
    NFR --> ARCH
    ARCH --> INP & ENG & REP
    INP --> ENG
    CORE --> ENG
    ENG --> REP
    SRS & NFR & INP & ENG & REP --> TEST
```

**Nguyên tắc đọc:** `PRD` sở hữu phạm vi sản phẩm · `SRS` sở hữu yêu cầu chức năng · `NFR/RP-1` sở hữu ngân sách chất lượng · `Architecture` sở hữu cấu trúc module · `Input` sở hữu raw/wire contract · `UDG 3.1` sở hữu thực thi tổng thể · `Core/CE-1` sở hữu tương đương ngữ nghĩa · `Report/EX-1` sở hữu đầu ra/PDF · `ADR` sở hữu quyết định kiến trúc đã chốt. Các bản Master 2.2 / UDG 3.0 gốc là **snapshot lịch sử**, không sửa song song.

---

## Mốc quyết định quan trọng

- **11/11/2026 — [ADR Register P0](decisions/ADR_REGISTER_P0_2026-11-11.md):** Chốt Android P0 gồm XLSX/CSV/TSV + OCR một nguồn ảnh PNG/JPEG có review; JSON và iOS chuyển P1.
- **12/11/2026 — [Scope Expansion](decisions/ADR_SCOPE_EXPANSION_2026-11-12.md):** Đưa mục tiêu **1 GB/source** (`1.000.000.000` byte) và **2 định dạng PDF** (`mergedDiffPdf` + `dytavaReportPdf`) vào P0 mở rộng.
- **13/11/2026 — [UDG 3.1 (11 layers)](specs/engine/README.md):** Hoàn thiện đặc tả thuật toán chính với [30/30 gaps đã có acceptance](testing/UDG_CONTRACT_ACCEPTANCE.md).
- **06/12/2026 — [ADR OCR Table Recognition](decisions/ADR_OCR_TABLE_RECOGNITION_2026-12-06.md):** Chốt ML Kit Latin offline làm engine mặc định; PP-OCRv6 Tiny + SLANet_plus giữ opt-in thử nghiệm.
- **08/12/2026 — [QA Release Recheck](../test-results/mobile-validation/QA_RECHECK_2026-12-08.md):** Hoàn tất `12/12` hạng mục `P0` + `P1`, ARM64 APK `35.55 MB` (`37.89 MB` sau cài đặt), Airplane Mode offline PASS.

---

## Danh mục tài liệu theo nhóm

### 1. Quản trị và Điều hành
| Tài liệu | Vai trò |
| :--- | :--- |
| [Document Control](governance/DOCUMENT_CONTROL.md) | Nguồn sở hữu, trạng thái, quy trình xử lý xung đột và change control |
| [Specification Baseline 3.1](governance/SPECIFICATION_BASELINE_3_1.md) | Tổng hợp deliverables, compatibility và phần chờ implementation/evidence |
| [Project Description](project/Project%20Description.md) | Đề bài, phạm vi học phần và baseline nền tảng |
| [ADR Register P0 (11/11)](decisions/ADR_REGISTER_P0_2026-11-11.md) | 9 quyết định A/B, OCR, budgets, header, identifier, XLSX, confirmation, retention |
| [ADR Scope Expansion (12/11)](decisions/ADR_SCOPE_EXPANSION_2026-11-12.md) | Precedence cho 1 GB/source và 2 loại PDF |
| [ADR OCR Table Recognition (06/12)](decisions/ADR_OCR_TABLE_RECOGNITION_2026-12-06.md) | Kiến trúc OCR bảng offline và phân tách review |

### 2. Yêu cầu, Sản phẩm và Thiết kế
| Tài liệu | Vai trò |
| :--- | :--- |
| [PRD](product/PRD.md) | Persona, outcome, phạm vi pha, `US-01..15` và hành trình người dùng |
| [SRS](requirements/SRS.md) | `FR-001..018`, preconditions, expected system behavior |
| [Business Requirements](requirements/BUSINESS_REQUIREMENTS.md) | `DYT-BRD-001`: quy trình nghiệp vụ, điểm kiểm soát `BIZ-*` |
| [NFR](requirements/NFR.md) | Quality goals, bảo mật, giới hạn tài nguyên và release gates |
| [Resource Profiles (RP-1)](requirements/RESOURCE_PROFILES.md) | Phương trình budget RAM/disk, calibration và benchmark protocol |
| [Traceability Matrix](requirements/TRACEABILITY_MATRIX.md) | Liên kết `US -> FR -> INP/Core -> Test -> Evidence` |
| [UI/UX Spec](design/UI_UX_SPEC.md) | `DYT-UX-001`: luồng 10 màn hình `SCR-*`, interaction states, `UX-TC-*` |
| [Branding — APK Figma 2026](branding.md) | Nhận diện chính thức đóng gói trong APK (`#107C41` / `#185C37`) và archive v3.2 |

### 3. Kiến trúc và Đặc tả kỹ thuật
| Tài liệu | Vai trò |
| :--- | :--- |
| [Architecture (SAD)](architecture/ARCHITECTURE.md) | Kiến trúc mục tiêu, module, ports và actual-vs-target gap |
| [Input Contracts (docs 0.2)](specs/input/README.md) | Nguồn A/B, định dạng, provenance, validation, state machine và [ISC-1](specs/input/11_streaming_snapshot_contract.md) |
| [UDG 3.1 Engine Spec](specs/engine/README.md) | Execution plan, geometry, canonical/index/alignment, result runtime và [workbook mapping](specs/engine/05_workbook_mapping_and_cell_content.md) |
| [Core Canonical & Decisions](specs/core/CANONICAL_ENCODING.md) | Canonical encoding và [bảng quyết định 4 trạng thái](specs/core/COMPARISON_DECISIONS.md) |
| [Report Export Spec](specs/report/README.md) | Merged diff PDF, template Dytava 1.0.0, [EX-1 streaming](specs/report/STREAMING_EXPORT_CONTRACT.md) và `REP-TC-*` |
| [Template Renderer Web/CLI](specs/report/RENDERER.md) | Contract, schema report 1.0.0 và hướng dẫn `npm run report:render` |
| [Policy v2.1.0 chuẩn](project/comparison_policy.v2.example.json) | Bản policy mẫu chuẩn để biên soạn tiếp |

### 4. Sơ đồ, Hướng dẫn và Kiểm thử
| Tài liệu | Vai trò |
| :--- | :--- |
| [Diagrams Index (30 sơ đồ)](diagrams/README.md) | DOT/SVG Input pipeline + [Activity](diagrams/MOBILE_ACTIVITIES.md) · [Sequence](diagrams/MOBILE_SEQUENCES.md) · [States](diagrams/MOBILE_STATES.md) · [Models](diagrams/MOBILE_MODELS.md) · [Coverage](diagrams/MOBILE_DIAGRAM_COVERAGE.md) |
| [Run Project (VS Code + Emulator CLI)](guides/RUN_PROJECT.md) | Hướng dẫn chạy macOS Apple Silicon không Android Studio, Web/API và Core |
| [Mobile Implementation](guides/MOBILE_IMPLEMENTATION.md) | Kiến trúc flow/activity, state/guards/invalidation (snapshot nền tảng 18/11) |
| [Mobile/Web Parity](guides/MOBILE_WEB_PARITY.md) | Quy tắc tương đương ngữ nghĩa và bộ test parity (`140` cases) |
| [Testing & Acceptance](testing/README.md) | [UDG Gaps](testing/UDG_CONTRACT_ACCEPTANCE.md) · [Expanded Scope (1 GB/PDF)](testing/EXPANDED_SCOPE_ACCEPTANCE.md) · [Web Perf](testing/WEB_PERFORMANCE_2026-11-18.md) |
| [Examples & Registries](examples/README.md) | Semantic `TC-*` và fixture [`report-renderer/`](examples/report-renderer/README.md) |
| [Research OCR](../research/ocr/README.md) | Model candidates, evaluator và [APK size optimization](../research/ocr/APK_SIZE_OPTIMIZATION.md) |
| [Test Results & QA](../test-results/README.md) | Bộ 6 tệp XLSX thật và [QA Recheck 08/12/2026](../test-results/mobile-validation/QA_RECHECK_2026-12-08.md) |
| [Báo cáo đồ án XeLaTeX](../reports/papers-latex/README.md) | Mã nguồn LaTeX và 8 ảnh chụp giao diện thực tế (`figures/hdsd/`) |

### 5. Lưu trữ lịch sử (Archive Reference — chỉ đọc)
- [Flutter Master 2.2](project/EXCELCOMPARE_Android_iPhone_Flutter_Package_2026-11-11/EXCELCOMPARE_MASTER_ANDROID_IOS.md)
- [Core Semantic Spec (bundle 11/11)](project/EXCELCOMPARE_Android_iPhone_Flutter_Package_2026-11-11/DATATYPE_POLICY_ENGINE_ANDROID_IOS_SPEC.md)
- [Build/Release Guide (bundle 11/11)](project/EXCELCOMPARE_Android_iPhone_Flutter_Package_2026-11-11/ANDROID_IOS_BUILD_RELEASE_GUIDE.md)
- [Review UDG v3 ban đầu](project/DYTAVA_UDG_v3/LAYERED_SPEC_REVIEW.md)

---

## Toàn vẹn tài liệu (`MANIFEST_SHA256.txt`)

`MANIFEST_SHA256.txt` lưu mã băm SHA-256 snapshot lịch sử của bộ tài liệu (bỏ qua `.obsidian` và chính file manifest). Để kiểm tra từ thư mục `docs-dytava/`:

```bash
shasum -a 256 -c MANIFEST_SHA256.txt
```

> Lưu ý: Các tệp tài liệu được cập nhật sau snapshot 18/11/2026 (`README.md`, `branding.md`, `diagrams/README.md`, `guides/RUN_PROJECT.md`...) sẽ khác hash so với manifest cũ cho tới khi chạy lại tạo manifest phát hành.
