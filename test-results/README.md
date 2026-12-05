# Dytava — Bộ dữ liệu kiểm thử

Bộ 6 tệp XLSX dùng để kiểm thử chức năng nhập, so sánh và phát hiện sai khác dữ liệu bảng tính của Dytava. Kết quả chuẩn: [EVALUATION.md](EVALUATION.md).

## 1. Dữ liệu

| Tệp | Sheet | Ô dữ liệu/công thức | Ảnh nhúng | Mục đích |
|---|---:|---:|---:|---|
| `Dytava_Event_Complex_7Sheets(1).xlsx` | 7 | 2.517 | 75 | Dữ liệu Event gốc, nhiều kiểu dữ liệu |
| `v2-Dytava_Event_Complex_7Sheets.xlsx` | 7 | 2.517 | 75 | Đối chiếu Event sau khi lưu lại; sai khác khoảng trắng |
| `Gantt Chart v1.xlsx` | 4 | 398 | 0 | Dữ liệu tiến độ gốc |
| `Gantt Chart v2.xlsx` | 4 | 475 | 0 | Thay đổi tiến độ, thêm dữ liệu, đổi tên và thứ tự sheet |
| `spytm_multiple_images.xlsx` | 1 | 0 | 2 | Nhập workbook chỉ có ảnh nổi |
| `v2-Research_Timeline_Planner_V101.xlsx` | 2 | 9.372 | 0 | Kiểm thử bảng rộng, nhiều công thức |

Số ô gồm ô có giá trị khác rỗng hoặc có công thức; không tính ô chỉ có định dạng. Số ảnh là số tệp ảnh trong gói XLSX.

## 2. Kịch bản kiểm thử

| ID | Đầu vào A → B | Nội dung |
|---|---|---|
| TC01 | Event gốc → Event v2 | So sánh nhiều sheet, kiểu dữ liệu, công thức và khoảng trắng |
| TC02 | Gantt v1 → Gantt v2 | Phát hiện ô thay đổi/thêm/xóa, đổi tên sheet |
| TC03 | Event gốc → chính nó | Kiểm tra đối chiếu dữ liệu giống nhau |
| TC04 | `spytm_multiple_images.xlsx` | Nhập workbook không có dữ liệu ô nhưng có hai ảnh |
| TC05 | Research v2 → chính nó | Kiểm tra tính nhất quán và hiệu năng với bảng rộng, nhiều công thức |

## 3. Thực hiện

1. Nhập tệp vào Dytava, kiểm tra danh sách sheet và dữ liệu xem trước.
2. Với TC01–03 và TC05, chọn chế độ so sánh theo vị trí ô; ánh xạ sheet và thiết lập quy tắc theo `EVALUATION.md`.
3. Ghi kết quả giống/khác/thêm/xóa/chưa xác định, vị trí sai khác, thời gian xử lý và lỗi phát sinh; đối chiếu với kết quả chuẩn.
4. Với TC04, kiểm tra khả năng nhận diện ảnh hoặc thông báo giới hạn hỗ trợ; không coi workbook không có ô dữ liệu là tệp hỏng.

Nguồn dự án: https://github.com/nmtrucworking/dytava
