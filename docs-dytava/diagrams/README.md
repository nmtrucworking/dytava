# Thư viện Sơ đồ Hệ thống Dytava

> **Source of truth toàn hệ thống:** [Software Architecture Document](../architecture/ARCHITECTURE.md). Các sơ đồ bên dưới minh họa pipeline Input, Activity, Sequence, State Machine và Domain Models cho Android P0 / UDG 3.1.

## Danh mục 30 sơ đồ Mermaid và SVG

| Bộ sơ đồ | Số lượng | Nội dung chính |
| :--- | :---: | :--- |
| [architecture.dot](architecture.dot) / [architecture.svg](architecture.svg) | 1 | Luồng pipeline Input (FileAccess -> Preflight 1 GB -> Streaming Adapter -> Core -> CSV/JSON/2 PDF) |
| [ERD.dot](ERD.dot) | 1 | Mô hình thực thể dữ liệu (ERD) |
| [MOBILE_ACTIVITIES.md](MOBILE_ACTIVITIES.md) | 8 | Tổng quan, Import A/B, OCR Review, Confirm Plan, KEY/POSITIONAL, Cell Verdict, Query/Export, Cancel/Recovery |
| [MOBILE_SEQUENCES.md](MOBILE_SEQUENCES.md) | 8 | Import, OCR Review, Plan Invalidation, Worker/Staging/Publish, Query/Detail, Export, Cancel Protocol, Recovery/Leases |
| [MOBILE_STATES.md](MOBILE_STATES.md) | 3 | Máy trạng thái cho Input Slot, Comparison Job và Export Attempt |
| [MOBILE_MODELS.md](MOBILE_MODELS.md) | 11 | Context/Use Cases, Components/Ports, Domain Classes, Result ERD, Deployment, UDG Layers, Geometry, Signatures/Cache, Resources/Leases, Extension Gates, Release Gates |
| [MOBILE_DIAGRAM_COVERAGE.md](MOBILE_DIAGRAM_COVERAGE.md) | — | Truy vết 18 FR, 12 Input requirements, 19 NFR, ADRs và 30 UDG gaps |

## Xem nhanh một số sơ đồ chính

| Input Pipeline (`architecture.svg`) | Activity tổng quan (`01-overview.svg`) |
| :---: | :---: |
| <img src="architecture.svg" width="380" alt="Architecture Input Pipeline"> | <img src="mobile-activities/01-overview.svg" width="380" alt="Mobile Activities Overview"> |

| Components & Ports (`02-components.svg`) | UDG 3.1 Layers (`06-udg-layers.svg`) |
| :---: | :---: |
| <img src="mobile-models/02-components.svg" width="380" alt="Components and Ports"> | <img src="mobile-models/06-udg-layers.svg" width="380" alt="UDG 3.1 Layers"> |

| Worker Atomic Publish (`04-worker-publish.svg`) | Result ERD (`04-result-erd.svg`) |
| :---: | :---: |
| <img src="mobile-sequences/04-worker-publish.svg" width="380" alt="Worker Publish Sequence"> | <img src="mobile-models/04-result-erd.svg" width="380" alt="Result ERD"> |

## Tái sinh và kiểm tra đồng bộ sơ đồ

Nguồn chỉnh sửa nằm trong các khối Mermaid; tệp SVG đặt tại `mobile-activities/`, `mobile-sequences/`, `mobile-states/`, `mobile-models/`. Baseline fingerprint nằm tại [mobile-diagrams.baseline.json](mobile-diagrams.baseline.json).

```bash
node scripts/render-mobile-diagrams.mjs
```

> Lưu ý lịch sử: `flutter_architecture.png` là hình baseline Flutter 2.2 từ Master cũ (không đồng bộ với OCR P0 hiện tại). `algorithms.png` là sơ đồ luồng thuật toán tổng hợp dạng ảnh độ phân giải cao.
