<div align="center">

<img src="../mobile/assets/dytava/brand/svg/dytava-app.svg" alt="Dytava App Icon" width="76">

# Dytava — Web Client & Express Admin Portal

<p>
  <img src="https://img.shields.io/badge/Node.js-%E2%89%A524-107C41?style=flat-square&logo=node.js&logoColor=white" alt="Node.js">
  <img src="https://img.shields.io/badge/Express-5.3-1F2937?style=flat-square&logo=express&logoColor=white" alt="Express 5">
  <img src="https://img.shields.io/badge/Privacy-100%25%20Client--Side-107C41?style=flat-square" alt="Client-side">
  <img src="https://img.shields.io/badge/Tests-53%2F53%20PASS-185C37?style=flat-square" alt="Tests">
  <img src="https://img.shields.io/badge/E2E-Playwright-1F2937?style=flat-square&logo=playwright&logoColor=white" alt="Playwright">
</p>

Ứng dụng Web so sánh bảng tính **chạy 100% cục bộ trong trình duyệt** (Web Worker, không tải tệp lên máy chủ) kèm cổng quản trị tập trung và Backend **Express 5 + SQLite** bảo mật.

</div>

---

## Kiến trúc Web và Backend

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#E7F3EB','primaryTextColor':'#1F2937','primaryBorderColor':'#107C41','lineColor':'#185C37','secondaryColor':'#F5F8F6','tertiaryColor':'#FFFFFF','fontFamily':'Inter, sans-serif'}}}%%
flowchart LR
    U["Trình duyệt"] --> UI["web/index.html\nWeb App & Admin Portal"]
    UI --> WK["compare-worker.js\n(Off-main-thread Worker)"]
    WK --> PARSE["file-parser.js\nXLSX / CSV / TSV / TXT / JSON"]
    WK --> ENG["compare-engine.js\nsheet-mapping.js · xlsx-cell-content.js"]
    ENG --> REP["report-viewer.js\nCSV · JSON · PDF Dytava Preview"]
    UI -.->|"Chỉ metadata (Zero-PII)\nx-dytava-request: 1"| API["server/app.js (Express 5)\nHelmet CSP · Rate Limit · Zod"]
    API --> DB["data/dytava.sqlite\nUsers · Sessions · Policies\nReleases · Flags · Audit Logs"]
```

---

## Tính năng nổi bật

### 1. Công cụ so sánh bảng tính trực tuyến (`#/`)
- **Zero-Upload Privacy:** Toàn bộ bước parse, chuẩn hóa và so sánh chạy trong **Web Worker** phía trình duyệt; tệp gốc không bao giờ được gửi lên server.
- **Định dạng hỗ trợ:** `.xlsx`, `.csv`, `.tsv`, `.txt`, `.json` kèm 3 bộ dữ liệu mẫu (*Academic Records*, *Finance & P&L*, *Inventory SKU*).
- **So sánh toàn workbook:** Đối chiếu tất cả worksheet (gồm sheet ẩn/rỗng), tự ghép tên có nghĩa rồi mới xét cấu trúc, đối chiếu byte ảnh *Place in Cell* qua metadata/`richData`/relationships. Chi tiết tại [`05_workbook_mapping_and_cell_content.md`](../docs-dytava/specs/engine/05_workbook_mapping_and_cell_content.md).
- **Lưới đối chiếu song song và Cell Inspector:** Đồng bộ cuộn trang, tô màu 4 trạng thái (`EXACT`, `EQUIVALENT`, `DIFFERENT`, `UNRESOLVED`), xem giá trị thô / chuẩn hóa / mã quy tắc / giải thích.
- **Xuất báo cáo:** CSV, JSON và **PDF Dytava** (preview 8 phần theo chuẩn thương hiệu, hỗ trợ **In / Lưu PDF** hoặc CLI `npm run report:render`).

### 2. Trang quản trị Admin Portal (`#/admin`)
- **KPIs và Tổng quan:** Thống kê phiên so sánh, tỷ lệ tương đương/unresolved, phân bố định dạng (từ metadata người dùng chủ động gửi — Zero-PII).
- **Quản lý Releases, Policies và Feature Flags:** CRUD có optimistic concurrency (`revision`), kiểm soát quyền admin và nhật ký audit.
- **Nhật ký kiểm toán (Audit Trail):** Xem và xuất JSON (`GET /api/admin/audit/export`).

---

## Danh sách API Backend (`server/app.js`)

| Nhóm | Endpoint | Quyền | Mô tả |
| :--- | :--- | :---: | :--- |
| **Health** | `GET /api/health` | Public | Kiểm tra trạng thái server và DB (`{"status":"ok","version":"1.0.0"}`) |
| **Auth** | `GET /api/auth/me`, `POST /api/auth/{register,login,logout,password}` | Mixed | Đăng ký/đăng nhập, đổi mật khẩu, quản lý session cookie an toàn |
| **Config** | `GET /api/config`, `GET /api/releases` | Public | Lấy feature flags, policies và danh sách releases |
| **History** | `GET/POST/DELETE /api/comparisons`, `GET/DELETE /api/comparisons/:id` | User | Lưu/xem/xóa thống kê metadata (khi `FLAG_HISTORY` bật) |
| **Admin** | `GET /api/admin/{overview,comparisons,audit,audit/export}` | Admin | Tổng quan KPI, danh sách phiên và xuất audit logs |
| **Admin CRUD** | `POST/PUT/DELETE /api/admin/{releases,policies}`, `PATCH /api/admin/flags/:id` | Admin | Quản lý bản phát hành, policy và feature flags |

> Mọi request ghi (`POST`/`PUT`/`PATCH`/`DELETE`) yêu cầu header `x-dytava-request: 1`, kiểm tra `Origin`/`Sec-Fetch-Site`, `application/json`, giới hạn payload `32 KB` và rate limiting.

---

## Hướng dẫn khởi chạy

Chạy từ **thư mục gốc monorepo** (yêu cầu **Node.js >= 24.0.0**):

```bash
cp .env.example .env
npm ci

# Development (build web assets + watch backend server)
npm run dev
```

Truy cập:
- **Web Comparison Tool:** `http://localhost:3000`
- **Admin Portal:** `http://localhost:3000/#/admin/overview`
- **Health Check:** `http://localhost:3000/api/health`

```bash
# Build production & start server (dist/index.html phải tồn tại trước khi start)
npm run build && npm start

# Tạo tài khoản admin (mật khẩu >= 12 ký tự)
npm run admin:create

# Chạy 53 unit/integration tests & Playwright E2E
npm test
npx playwright install chromium && npm run test:e2e

# Render PDF báo cáo mẫu theo template Dytava 1.0.0
npm run report:render
```

**Chế độ tĩnh thuần túy (không cần Backend/Auth):**
```bash
node web/server.js
# hoặc: python3 -m http.server 3000 -d web
```

---

## Cấu trúc thư mục

```text
web/
├── index.html              # Trang chủ & Admin Portal SPA
├── report.html             # Preview báo cáo PDF Dytava 1.0.0
├── help.html / privacy.html# Trang hướng dẫn & chính sách quyền riêng tư
├── server.js               # Static dev server gọn nhẹ (zero-dependency)
├── css/                    # brand-tokens.css, fonts.css, style.css, report.css
├── js/
│   ├── app.js              # Controller & routing
│   ├── compare-engine.js   # Core Semantic Comparison Engine
│   ├── compare-worker.js   # Background Web Worker
│   ├── worker-client.js    # Bridge giao tiếp với Worker
│   ├── file-parser.js      # Parser XLSX/CSV/TSV/TXT/JSON
│   ├── sheet-mapping.js    # Tự động ghép cặp worksheet
│   ├── xlsx-cell-content.js# Giải mã công thức & ảnh Place in Cell
│   ├── report/             # model.js & renderer.js (PDF template Dytava)
│   ├── admin-portal.js / admin-ui.js / account.js / api.js
│   └── branding.js / sample-data.js / report-viewer.js
└── assets/                 # Logos SVG/PNG, design-tokens.json, icons, format SVGs, fonts
```

---

## Giới hạn runtime hiện tại

- Theo [`ADR_SCOPE_EXPANSION_2026-11-12.md`](../docs-dytava/decisions/ADR_SCOPE_EXPANSION_2026-11-12.md), mục tiêu thiết kế là **1 GB/tệp**, **PDF diff hợp nhất A/B** và **PDF template Dytava**.
- Web client hiện áp giới hạn an toàn **`10 MiB`/tệp** (`10.485.760` byte), `20.000` rows, `200` columns, `200.000` cells, xuất CSV/JSON và **PDF Dytava preview/CLI** ([`RENDERER.md`](../docs-dytava/specs/report/RENDERER.md)). Merged diff PDF và pipeline 1 GB trên Web chưa triển khai.
- **Branding:** Nhận diện chính thức đang đóng gói trong APK là **Figma 2026 Forest Green (`#107C41` / `#185C37` / `#E7F3EB`)** tại `mobile/assets/dytava/brand/svg/dytava-app.svg` và `mobile/lib/design_system/dytava_colors.dart`. Lưu ý `web/assets/dytava/` và `scripts/sync-branding.js` vẫn giữ một số token/SVG thế hệ cũ từ nguồn legacy `branding/` không còn ở gốc repo.
