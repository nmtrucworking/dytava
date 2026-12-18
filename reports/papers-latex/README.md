# Báo cáo đồ án học phần Dytava (Mã nguồn XeLaTeX)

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

## Hướng dẫn biên dịch

Yêu cầu cài đặt TeX Live / MacTeX có trình biên dịch **XeLaTeX** và `latexmk`:

```bash
latexmk
```

Tệp PDF hoàn chỉnh được xuất tại `build/main.pdf` (đồng bộ ra `main.pdf` và `papers.pdf`).
