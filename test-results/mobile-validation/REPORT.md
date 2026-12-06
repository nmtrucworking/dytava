# Kết quả kiểm thử tệp thật — mobile-app

Thời điểm chạy: 06/12/2026 10:51:52 (UTC+7). Môi trường: macos, Flutter test trên máy phát triển; chưa kiểm thử UI/thiết bị Android hoặc iOS.

**Kết luận:** 10/10 tệp nhập được; 15/15 ca tự so sánh/so sánh cặp và pipeline đạt. Đối chiếu giá trị tham chiếu: 5/5 ca đạt. Các ca pipeline đạt không đồng nghĩa độ chính xác so sánh đã đạt.

## Phạm vi và cấu hình

Nhập toàn bộ 10 XLSX, tự so sánh từng tệp, 5 phép so sánh theo cặp, xuất CSV/JSON và kiểm tra số ô/trạng thái sau lưu-khôi phục SQLite. Không kiểm chứng nội dung PDF, OCR hay giao diện trên thiết bị.

Luồng mobile đối chiếu địa chỉ ô gốc, gồm cả hàng tiêu đề và các ô công thức có cache chuỗi rỗng. Giá trị cache giữ nguyên kiểu số/văn bản/logic/lỗi; số được so bằng Decimal với sai số tương đối 1e-12, độc lập định dạng trình bày. Công thức thiếu cache hợp lệ được báo chưa xác định, không dùng biểu thức thay giá trị. Event được chạy cả giữ và trim khoảng trắng, phân biệt hoa thường. Phép tham chiếu độc lập đọc trực tiếp XML XLSX bằng Python; ảnh được đánh giá riêng. Xuất CSV/JSON và SQLite vẫn giữ giá trị hiển thị để đọc được trên mobile.

## Nhập tệp

| Tệp | Sheet | Ô tham chiếu | Ảnh trong ZIP | Kết quả | Nhập (ms) |
|---|---:|---:|---:|---|---:|
| Collinearity_Diagnostics.xlsx | 1 | 83 | 0 | PASS | 230.1 |
| Dytava_Event_Complex_7Sheets/Dytava_Event_Complex_7Sheets.xlsx | 7 | 2517 | 75 | PASS | 1111.1 |
| Dytava_Event_Complex_7Sheets/v2-Dytava_Event_Complex_7Sheets.xlsx | 7 | 2517 | 75 | PASS | 375.5 |
| Gantt Chart/Gantt Chart v1.xlsx | 4 | 398 | 0 | PASS | 29.6 |
| Gantt Chart/Gantt Chart v2.xlsx | 4 | 475 | 0 | PASS | 24.8 |
| Research_Timeline_Planned/Research_Timeline_Planner_V100.xlsx | 2 | 2117 | 0 | PASS | 212.5 |
| Research_Timeline_Planned/Research_Timeline_Planner_V101.xlsx | 2 | 9372 | 0 | PASS | 543.7 |
| Research_Timeline_Planned/v2-Research_Timeline_Planner_V101.xlsx | 2 | 9372 | 0 | PASS | 309.0 |
| event-strategic-plan-template.xlsx | 1 | 874 | 1 | PASS | 25.2 |
| spytm_multiple_images.xlsx | 1 | 0 | 2 | PASS | 4.1 |

RSS đỉnh của toàn tiến trình test: 489.0 MiB (gồm Flutter test và toàn bộ lượt chạy; không phải bộ nhớ riêng từng tệp). Thời gian là đo một lượt trên máy phát triển, không có warm-up, không đại diện hiệu năng Android/iOS.

## Tự so sánh và pipeline

| Ca | Kết quả | Ô khác | Chưa xác định | So sánh (ms) | SQLite (ms) |
|---|---|---:|---:|---:|---:|
| SELF:Collinearity_Diagnostics.xlsx | PASS | 0 | 0 | 35.5 | 73.2 |
| SELF:Dytava_Event_Complex_7Sheets/Dytava_Event_Complex_7Sheets.xlsx | PASS | 0 | 0 | 240.9 | 194.7 |
| SELF:Dytava_Event_Complex_7Sheets/v2-Dytava_Event_Complex_7Sheets.xlsx | PASS | 0 | 0 | 128.3 | 162.3 |
| SELF:Gantt Chart/Gantt Chart v1.xlsx | PASS | 0 | 0 | 18.0 | 33.7 |
| SELF:Gantt Chart/Gantt Chart v2.xlsx | PASS | 0 | 0 | 16.6 | 91.5 |
| SELF:Research_Timeline_Planned/Research_Timeline_Planner_V100.xlsx | PASS | 0 | 0 | 146.3 | 131.2 |
| SELF:Research_Timeline_Planned/Research_Timeline_Planner_V101.xlsx | PASS | 0 | 0 | 763.3 | 296.1 |
| SELF:Research_Timeline_Planned/v2-Research_Timeline_Planner_V101.xlsx | PASS | 0 | 0 | 661.3 | 294.1 |
| SELF:event-strategic-plan-template.xlsx | PASS | 0 | 0 | 16.4 | 39.6 |
| SELF:spytm_multiple_images.xlsx | PASS | 0 | 0 | 0.6 | 3.6 |
| TC01 Event strict | PASS | 3 | 0 | 122.6 | 89.0 |
| TC01 Event trim | PASS | 2 | 0 | 68.8 | 93.7 |
| TC02 Gantt | PASS | 186 | 0 | 10.6 | 19.5 |
| Research V100 to V101 | PASS | 7866 | 0 | 247.2 | 298.0 |
| Research V101 to v2 | PASS | 9 | 0 | 689.9 | 294.7 |

Số ô engine gồm các ô có giá trị/công thức và ô ảnh. Ảnh nổi có thể thêm vị trí so với phạm vi giá trị cache của tài liệu chuẩn. Hai ô ảnh hoán đổi là sai khác nội dung riêng; không tính vào TP/FP/FN giá trị bảng.

## Đối chiếu từng địa chỉ ô với tham chiếu độc lập

| Ca | Kỳ vọng | Phát hiện (kể cả hàng thêm/xoá) | TP | FP | FN | Precision | Recall | F1 | Kết quả |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| TC01 Event strict | 1 | 1 | 1 | 0 | 0 | 100.0% | 100.0% | 100.0% | PASS |
| TC01 Event trim | 0 | 0 | 0 | 0 | 0 | N/A | N/A | N/A | PASS |
| TC02 Gantt | 186 | 186 | 186 | 0 | 0 | 100.0% | 100.0% | 100.0% | PASS |
| Research V100 to V101 | 7866 | 7866 | 7866 | 0 | 0 | 100.0% | 100.0% | 100.0% | PASS |
| Research V101 to v2 | 9 | 9 | 9 | 0 | 0 | 100.0% | 100.0% | 100.0% | PASS |

TP/FP/FN dùng định danh cặp sheet + địa chỉ ô + loại thay đổi; báo nhầm loại được tính 1 FP và 1 FN. Ô chưa xác định không được xem là phát hiện đúng. Ảnh kiểm tra tách khỏi giá trị cache. Sai lệch cấu hình/phạm vi cũng được phản ánh trong phép đo tương thích này.

## Sai lệch cần kiểm tra


### Nguyên nhân đã sửa và kết quả kiểm chứng

- Trước sửa, Event `02 Timeline!O5` bị báo khác do A hiển thị `0.2916666666666667`, B hiển thị `1899-12-30`. Nay so giá trị số gốc, không còn báo khác; ô giờ được hiển thị đúng `07:00`, không biến thành ngày giả.
- Event `02 Timeline!F6`: hai cách ghi `0.013888888890505768` và `1.3888888890505768E-2` nay khớp bằng Decimal, không chuyển qua double để so chuỗi.
- Event vẫn nhận đúng sai khác khoảng trắng tại `07 Kiểm thử dtype!C51`; bật trim chuyển ô đó thành tương đương.
- Đã sửa việc thay cache chuỗi rỗng bằng công thức, ghép nhầm dòng thưa và bỏ qua hàng tiêu đề; so sánh theo ô dùng tọa độ XML ban đầu. Chuẩn hóa CRLF/CR literal thành LF trước khi đọc XML, vẫn giữ ký tự tham chiếu `&#13;` có chủ ý.
- Ngoài phép đo giá trị, mobile báo đúng hai ô ảnh `03 Thiết bị!D6`, `D7`: digest của D6 nguồn A bằng D7 nguồn B và ngược lại. Hai ảnh đã hoán đổi vị trí, dù tập hash của workbook không đổi.
- Workbook chỉ chứa ảnh `spytm_multiple_images.xlsx` nhập được, snapshot có 2 ô ảnh; tự so sánh không có sai khác. Đây không phải đo OCR hay kiểm thử hiển thị ảnh trên thiết bị.


## Bằng chứng và chạy lại

- [Log Flutter](flutter-test.log), [kết quả mobile chi tiết](actual.json), [tham chiếu XML độc lập](reference.json), [đối chiếu TP/FP/FN](assessment.json).
- Từ gốc repo: `python3 scripts/validate-real-workbooks.py`.
- Từ `mobile/`: `flutter test test/real_files/workbook_dataset_test.dart --reporter expanded`.
- Chạy lại script Python sau Flutter để cập nhật báo cáo. Không thay đổi tệp XLSX nguồn.


## Kiểm chứng bản sửa

- Toàn bộ mobile: **181 test đạt**; lõi Dart: **18 test đạt**.
- Phân tích mã: PASS; build APK Android debug: PASS.
- Chưa build iOS (thiếu Xcode đầy đủ) và chưa chạy trên thiết bị thật.
- [Log lõi Dart](core-test.log), [phân tích mã](analyze.log), [build Android](android-build.log), [thông tin kiểm chứng](verification.json).
- [Đối chiếu trước sửa](before-fix-assessment.json) được giữ riêng để so với kết quả hiện tại.
