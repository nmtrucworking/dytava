# Báo cáo đồ án học phần Dytava (Mã nguồn XeLaTeX)

<p>
  <img src="https://img.shields.io/badge/Engine-XeLaTeX%20%2B%20latexmk-1F2937?style=flat-square" alt="XeLaTeX">
  <img src="https://img.shields.io/badge/Format-A4%20%C2%B7%20IEEE%20Refs-185C37?style=flat-square" alt="Format">
  <img src="https://img.shields.io/badge/Screenshots-8%20App%20Screens-107C41?style=flat-square" alt="Screenshots">
</p>

Thư mục này chứa mã nguồn LaTeX chính thức của báo cáo đồ án học phần **Lập trình thiết bị di động**:
**Xây dựng ứng dụng hỗ trợ so sánh và phát hiện sai khác dữ liệu bảng tính trên thiết bị di động bằng Flutter (Dytava v1.0.0)**.

## Cấu trúc thư mục

- `main.tex`: Tệp gốc điều phối toàn bộ báo cáo và thông tin học phần.
- `preamble.tex`: Cấu hình trang A4, phông chữ Times / `newtxmath`, định dạng tiêu đề, bảng biểu, mã giả thuật toán và siêu liên kết.
- `frontmatter/`: Bìa chính, bìa phụ, tờ nhiệm vụ đồ án, lời cảm ơn, lời mở đầu, phiếu chấm và danh mục từ viết tắt.
- `chapters/`: Nội dung chính từ Chương 1 đến Chương 5 và phần Kết luận – Hướng phát triển.
- `references.tex`: Danh mục tài liệu tham khảo định dạng chuẩn IEEE (`[1]`–`[28]`).
- `appendices/`: Phụ lục A – H (bảng ký hiệu, ma trận yêu cầu, sơ đồ UML, danh mục phiên bản thư viện, đặc tả đầy đủ 6 thuật toán cốt lõi, bộ ca kiểm thử, hướng dẫn sử dụng kèm hình ảnh giao diện và thông tin bản đóng gói APK).
- `figures/`: Hệ thống sơ đồ vector PDF/PNG và ảnh chụp giao diện ứng dụng (`figures/hdsd/`).

## Ảnh chụp giao diện sử dụng trong báo cáo (`figures/hdsd/`)

<table>
  <tr>
    <td align="center"><img src="figures/hdsd/hdsd_01_home.png" width="140" alt="Home"><br><sub><code>hdsd_01_home</code></sub></td>
    <td align="center"><img src="figures/hdsd/hdsd_02_choose_source.png" width="140" alt="Choose Source"><br><sub><code>hdsd_02_choose_source</code></sub></td>
    <td align="center"><img src="figures/hdsd/hdsd_03_import_paired.png" width="140" alt="Paired"><br><sub><code>hdsd_03_import_paired</code></sub></td>
    <td align="center"><img src="figures/hdsd/hdsd_04_comparing.png" width="140" alt="Comparing"><br><sub><code>hdsd_04_comparing</code></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="figures/hdsd/hdsd_05_results_summary.png" width="140" alt="Summary"><br><sub><code>hdsd_05_results_summary</code></sub></td>
    <td align="center"><img src="figures/hdsd/hdsd_06_table_view.png" width="140" alt="Table"><br><sub><code>hdsd_06_table_view</code></sub></td>
    <td align="center"><img src="figures/hdsd/hdsd_07_change_detail.png" width="140" alt="Detail"><br><sub><code>hdsd_07_change_detail</code></sub></td>
    <td align="center"><img src="figures/hdsd/hdsd_08_storage_privacy.png" width="140" alt="Privacy"><br><sub><code>hdsd_08_storage_privacy</code></sub></td>
  </tr>
</table>

## Hướng dẫn biên dịch

Yêu cầu cài đặt TeX Live / MacTeX có trình biên dịch **XeLaTeX** và `latexmk`:

```bash
latexmk
```

Tệp PDF hoàn chỉnh được xuất tại `build/main.pdf` (đồng bộ ra `main.pdf` và `papers.pdf`).
