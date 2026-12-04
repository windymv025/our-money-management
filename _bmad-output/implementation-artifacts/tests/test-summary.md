# Tóm tắt test tự động — Epic 4 (2026-12-04)

Framework sẵn có: Flutter `integration_test` trên Firebase Emulator Suite (`demo-ourmoney`), một luồng dài trong `integration_test/app_test.dart`, chụp màn hình bằng `takeScreenshot`.

## Đã có từ lúc build (mỗi story một bước)

- 4.1 — S23: đổi "Ngày bắt đầu Kỳ" sang 25 (máy chủ, Home tính lại ngay), tuần từ Chủ nhật, trả lại (`29a`–`29e`).
- 4.2 — Sổ › Lịch, chạm ô hôm nay → Ngày; ‹; sheet "Khoảng báo cáo" › Năm, Tháng (Kỳ) (`30a`, `30b`).
- 4.3 — Tuần: dòng tuần hôm nay khớp `bookDays`, chạm → Ngày đúng tuần; Tháng: năm, ‹ (`30c`, `30d`).
- 4.4 — Tổng kết: hai dòng phạm vi, dòng theo Tài khoản tiền, "Tổng Chi" = Chi của thẻ (`30e`).
- 4.5 — Tìm theo ghi chú, "Loại: Chi", S14 lọc một Tài khoản tiền: thẻ số dư cuối, dải tổng (`30f`, `30g`).
- 4.6/4.7 — Báo cáo: Danh mục Chi/Thu, dạng bảng, Tài khoản tiền, Quỹ, Người tạo, loại Giao dịch điều chỉnh (`31a`–`31f`).

## Test thêm trong lượt QA này

- [x] 4.1 — Chọn 25 rồi "Huỷ" ở hộp thoại: S23 và máy chủ vẫn ngày 5.
- [x] 4.2 — Sheet › "Tuần": tuần của hôm nay, dòng phụ "Tuần", › tuần sau; "Tuỳ chọn": date range picker mở trên khoảng đang xem, đóng → giữ tuần, "Lưu" → khoảng Tuỳ chọn, › dời đúng số ngày (`30b2`, `30b3`).
- [x] 4.5 — Từ khoá không khớp: "Không có Giao dịch khớp." + "Xoá bộ lọc" → Sổ đầy đủ, ô tìm trống; tìm rồi sang Home và quay lại Sổ bằng thanh dưới → bộ lọc đã xoá (`30f2`).
- [x] 4.6/4.7 — Danh mục · Thu, bật loại điều chỉnh, ‹ Kỳ trước; Home → Sổ (vẫn Kỳ hiện tại) → Báo cáo: giữ nguyên lựa chọn, thẻ khớp `incomeExpenseTotals` không điều chỉnh; rồi "Năm" của Kỳ đó (`31g`).

Hạ tầng test: `_enterText` chạm vào ô đã mất focus kể từ lần gõ trước (sau một sheet), vì `showKeyboard` không kết nối lại ô mà binding vẫn giữ là `focusedEditable`, nên chữ bị bỏ.

## Độ phủ

- Mọi luồng người dùng của Epic 4 (4.1–4.7) chạy đầu-cuối trên Emulator, gồm các trường hợp Huỷ, Tuỳ chọn, không khớp, rời Sổ và giữ trong phiên.
- Còn ngoài E2E (đã có unit/widget test): chữ 150%/200%, Người ghi/Người xem ở S23, máy chủ từ chối, các chip Danh mục/Người tạo/Tag/Khoảng thời gian, đổi cỡ cửa sổ khi đang lọc, màu biểu đồ, Quỹ ngoại tệ, tên người đã rời.

## Kết quả chạy

- `flutter test integration_test --flavor dev -d emulator-5554`: 59 test, đạt (12:05).
- `flutter test`: 3307 đạt, 1 bỏ qua; format, `flutter analyze`, `check_imports`: đạt.
- `npm --prefix functions run lint`, `run build`: đạt; `npm --prefix functions test`: 313/313; `npm --prefix test/rules test`: 323/323.
