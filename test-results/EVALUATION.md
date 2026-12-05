# Dytava — Kết quả chuẩn và đánh giá mô hình so sánh

**Trạng thái:** Đã phân tích 6 tệp XLSX trực tiếp; chưa chạy ứng dụng Dytava. Các số liệu dưới đây là kết quả chuẩn đối chiếu (Ground Truth), không phải kết quả thực nghiệm của ứng dụng.

## 1. Quy tắc đối chiếu

- So sánh theo cặp sheet và địa chỉ ô A1; không ghép bản ghi theo khóa. Ô chỉ có định dạng hoặc giá trị rỗng không có công thức không được tính.
- So sánh giá trị lưu trong XLSX, kể cả kết quả công thức được lưu sẵn (cached value); không tính lại công thức. Công thức trả chuỗi rỗng vẫn được tính là một ô. Không có cache hợp lệ thì ghi chưa xác định.
- Giữ nguyên chuỗi, khoảng trắng, kiểu số/văn bản/logic/lỗi; số so sánh với sai số tương đối 10⁻¹², sai số tuyệt đối bằng 0. Đây là quy tắc tham chiếu để loại sai khác do biểu diễn số thực.
- Không tính thay đổi định dạng, biểu thức công thức, cách lưu shared formula, biểu đồ và nội dung ảnh vào số sai khác ô. Đánh giá cấu trúc và ảnh riêng.

## 2. Kết quả chuẩn

### TC01 — Event gốc và Event v2

| Sheet | Giống | Thay đổi | Thêm | Xóa |
|---|---:|---:|---:|---:|
| 01 Dashboard | 30 | 0 | 0 | 0 |
| 02 Timeline | 367 | 0 | 0 | 0 |
| 03 Thiết bị | 708 | 0 | 0 | 0 |
| 04 Màu sắc | 278 | 0 | 0 | 0 |
| 05 Tài chính | 551 | 0 | 0 | 0 |
| 06 Nhân sự | 352 | 0 | 0 | 0 |
| 07 Kiểm thử dtype | 230 | 1 | 0 | 0 |
| **Tổng** | **2.516** | **1** | **0** | **0** |

- Sai khác duy nhất: `07 Kiểm thử dtype!C51` — chuỗi giảm từ 2.709 xuống 2.708 ký tự do mất một dấu cách cuối. Nếu bật trim, hai workbook có 2.517 ô giống nhau theo quy tắc trên.
- Cả hai có 7 sheet cùng tên/thứ tự, 49 vùng gộp ô, 229 công thức và 75 ảnh (74 ảnh trong ô, 1 ảnh nổi); tập SHA-256 của các tệp ảnh giống nhau. Không kết luận vị trí ảnh giống nhau chỉ từ hash.
- Các ô ảnh trong cell có thể mang giá trị lỗi `#VALUE!` trong XML; không đồng nhất lỗi lưu trữ đó với lỗi nhập workbook. Cần kiểm tra metadata ảnh riêng.

### TC02 — Gantt v1 và Gantt v2

Ánh xạ `sheet1` → `Important dates`, `sheet4` → `Combined`; giữ nguyên `Planned` và `Executed`. Đây là ánh xạ thủ công phục vụ kiểm thử, không phải kết quả tự nhận diện của Dytava.

| Sheet A → B | Giống | Thay đổi | Thêm | Xóa |
|---|---:|---:|---:|---:|
| Planned → Planned | 170 | 8 | 24 | 0 |
| Executed → Executed | 55 | 60 | 42 | 0 |
| sheet1 → Important dates | 22 | 31 | 12 | 1 |
| sheet4 → Combined | 43 | 8 | 0 | 0 |
| **Tổng** | **290** | **107** | **78** | **1** |

Tổng 476 vị trí có dữ liệu ở ít nhất một phía; 186 vị trí sai khác (107 thay đổi + 78 thêm + 1 xóa), 290 giống. Không có ô chưa xác định theo quy tắc tham chiếu.

Ví dụ: `Planned!E4` từ 0,6 thành 1; `Planned!F4` từ No thành Yes; `Executed!A14` thành Learning LaTeX; `sheet1/Important dates!A6` bị xóa. Nếu không ánh xạ tên sheet, chỉ có hai sheet trùng tên; hai tên cũ và hai tên mới phải được báo riêng.

### TC03–TC05 — Kiểm thử bổ sung

| ID | Kết quả kỳ vọng |
|---|---|
| TC03 | Event tự so sánh: 2.517 ô giống, 0 sai khác theo phạm vi giá trị ô. |
| TC04 | Sheet `Sheet`, 0 ô dữ liệu, 2 ảnh nổi neo tại B2 và F10. Nhận diện ảnh nếu hỗ trợ; nếu không, thông báo rõ giới hạn. Chưa có ảnh đầu vào độc lập hoặc văn bản chuẩn để đo OCR. |
| TC05 | 2 sheet; `PhD Timeline` có vùng A1:PX27 và 8.632 công thức (8.455 cache chuỗi rỗng); tự so sánh kỳ vọng 9.372 ô giống, 0 sai khác. Ghi thời gian và bộ nhớ thực tế. |

## 3. Đánh giá mô hình

Ghi nhận trên cùng phiên bản ứng dụng, thiết bị, cấu hình so sánh; đo thời gian nhập và so sánh riêng. Đánh giá sai khác ở cấp ô, dùng định danh (cặp sheet, địa chỉ ô, loại sai khác); dự đoán sai loại được tính một FP và một FN. Chưa xác định trên một sai khác chuẩn được tính là bỏ sót (FN).

| Chỉ số | Cách tính / kỳ vọng | Thực tế |
|---|---|---|
| Precision | TP/(TP+FP); lý tưởng 100% | — |
| Recall | TP/(TP+FN); lý tưởng 100% | — |
| F1-score | 2PR/(P+R); lý tưởng 100% | — |
| Tỷ lệ chưa xác định | Số vị trí chưa xác định / tổng vị trí đối chiếu | — |
| Thời gian nhập / so sánh | ms, ghi riêng từng test | — |
| Bộ nhớ đỉnh | MB, ghi cùng thiết bị | — |

TP: sai khác phát hiện đúng; FP: sai khác báo nhầm; FN: sai khác bị bỏ sót. Nếu mẫu số bằng 0, ghi N/A, không tự gán 100%. TC01 có 1 sai khác chuẩn và TC02 có 186 sai khác chuẩn theo chế độ đã nêu; cần đối chiếu danh sách ô thực tế, không chỉ tổng số.

## 4. Nhận xét

Bộ dữ liệu bao phủ workbook nhiều sheet, sai khác giá trị, thay đổi cấu trúc, số lưu dạng text, ngày giờ, Unicode, ô gộp, ảnh và công thức. Cặp Event chủ yếu kiểm tra báo nhầm; cặp Gantt kiểm tra khả năng phát hiện sai khác. So sánh theo vị trí có thể báo nhiều sai khác khi chèn dòng, không đại diện cho kết quả ghép theo khóa. Bộ hiện chưa có cặp Research khác phiên bản, ground truth OCR hoặc phép đo trên Android; chưa đủ cơ sở kết luận độ chính xác, hiệu năng hay chất lượng mô hình triển khai.
