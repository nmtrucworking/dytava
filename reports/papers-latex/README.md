# Tiểu luận Dytava — mã nguồn LaTeX

Bản LaTeX biên soạn lại và hoàn thiện từ `../papers.docx`:
**Xây dựng ứng dụng hỗ trợ so sánh và phát hiện sai khác dữ liệu bảng tính trên thiết bị di động bằng Flutter**.

## Biên dịch

Yêu cầu: TeX Live/MacTeX (đã có `xelatex`, `latexmk`), phông Times New Roman (có sẵn trên macOS).
Phông toán: `newtxmath` (bộ ký hiệu toán đồng bộ với Times, dùng trong mẫu IEEE/Elsevier).

```bash
latexmk            # dùng XeLaTeX theo .latexmkrc, kết quả: build/main.pdf
latexmk -c         # dọn tệp trung gian
```

Hoặc thủ công: `xelatex main && xelatex main && xelatex main`.

> Overleaf: chọn Compiler = **XeLaTeX**. Nếu thiếu Times New Roman/Menlo, đổi trong `preamble.tex`
> sang `TeX Gyre Termes` / `TeX Gyre Cursor`.

## Cấu trúc

```
main.tex              # tệp gốc, thứ tự các phần
preamble.tex          # gói, phông, lề, định dạng chương/mục, caption, thuật toán, macro toán
references.tex        # danh mục tài liệu tham khảo (IEEE), trích dẫn bằng \cite{refN}
frontmatter/          # bìa chính, bìa phụ, tờ nhiệm vụ, lời cảm ơn, lời mở đầu, phiếu chấm, viết tắt
chapters/             # chuong1..chuong5.tex, ketluan.tex (nội dung chính tinh gọn < 70 trang)
appendices/           # a_kyhieu … h_apk.tex (Phụ lục A–H)
figures/              # hình lấy từ docx (SVG đã chuyển sang PDF vector)
```

## Tổ chức phần thuật toán (Mục 4.4 & Phụ lục E)

- **Mục 4.4 (`chapters/chuong4.tex`)**: Trình bày cô đọng kiến trúc xử lý nhiều giai đoạn, mô hình hóa cốt lõi, công thức trọng tâm và bảng tóm tắt độ phức tạp của 7 nhóm thuật toán (`4.4.1`–`4.4.7`), giữ dung lượng phần nội dung chính dưới 70 trang.
- **Phụ lục E (`appendices/e_thuattoan.tex`)**: Đặc tả đầy đủ toàn bộ 7 nhóm thuật toán (`E.1`–`E.7`), bao gồm mô hình toán học chi tiết, điều kiện quyết định, 16 bảng thông số/quy tắc, các sơ đồ minh họa vector TikZ, 6 mã giả thuật toán (`Thuật toán E.1`–`E.6`) và phân tích độ phức tạp thời gian/bộ nhớ.
- **Phụ lục A (`appendices/a_kyhieu.tex`)**: Hệ thống hóa đầy đủ các ký hiệu toán học dùng trong Mục 4.4 và Phụ lục E.

## Quy ước

- Công thức đánh số tự động theo chương/phụ lục, ví dụ `\eqref{eq:e-dp}`; nhãn đặt `eq:...`.
- Hình `fig:...`, bảng `tab:...`, thuật toán `alg:...`, phụ lục `app:...`; số hiệu tự động.
- Macro toán dùng chung trong `preamble.tex`: `\Qacc`, `\Mord`, `\Csub`, `\dsame`, `\dknown`,
  `\JSONEncode`, `\Match`, `\TypeOp`, `\Lower`, `\Addresses`, `\argmin`, `\argmax`.
- Tên tệp/mã: `\code{...}` (không cần escape `_`).
- Bảng: kiểu cột `L{tỉ lệ}` / `C{tỉ lệ}` (tỉ lệ theo `\linewidth`).

## Việc còn để ngỏ (TODO)

- Phụ lục G.2 (`appendices/g_huongdan.tex`): vị trí chèn ảnh tài liệu hướng dẫn sử dụng đầy đủ (có sẵn hướng dẫn chèn bằng `pdfpages` trong tệp).
- Phụ lục F (`appendices/f_kiemthu.tex`): bổ sung cột kết quả thực tế khi chạy nghiệm thu các ca D01–D26 trên thiết bị Android thực.
