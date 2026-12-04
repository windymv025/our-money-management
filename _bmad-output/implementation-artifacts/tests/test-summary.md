# Tóm tắt test tự động — Epic 5 (2026-12-05)

Framework sẵn có: Flutter `integration_test` trên Firebase Emulator Suite (`demo-ourmoney`), một luồng dài trong `integration_test/app_test.dart`, chụp màn hình bằng `takeScreenshot`. Phạm vi: story 5.1–5.5; story 5.6 không thuộc lượt này.

## Đã có từ lúc build (mỗi story một bước)

- 5.1 — S19 từ Sổ › ⋮ › Xuất (CSV: 3 file, tiêu đề tiếng Việt, một hàng mỗi Giao dịch của Kỳ), Báo cáo › Xuất (Excel 4 sheet), Cài đặt › Dữ liệu (`32a`–`32d`).
- 5.2 — JSON từ Cài đặt: ẩn "Khoảng", một file `.json` đọc lại đủ entity và đúng số dư (`32e`).
- 5.3 — "Tạo Hộ mới" rồi S21 › "Xoá Hộ" bước 1, bước 2 (mật khẩu khi cần): app khởi động lại trên "Nhà E2E", máy chủ hết `households/<hid>` (`33a`, `33b`). Chỉ Android.
- 5.4 — S34 › "Rút lại đồng ý" (mở, đóng), "Xoá tài khoản" bước 1, bước 2: về S1, `users/{uid}` có `deleted_at` (`34a`–`34d`). Chỉ Android.
- 5.5 — S8 `/delete-account` ngoài khung điều hướng; tài khoản đã xoá đăng nhập → "Email hoặc mật khẩu không đúng"; tài khoản mới đăng nhập rồi tự xoá trên S8 (`35a`–`35f`). Web: S8 mở khi đã đăng xuất.

## Test thêm trong lượt QA này

- [x] 5.1 — "Xuất ra file" ở "Thay đổi cần xem lại": một workbook một sheet, có hàng của khoản Chi với ghi chú của máy này.
- [x] 5.3 — Hộ bị xoá nhìn từ máy Thành viên khác: `household_deleted_at` trên member → "Hộ Nhà E2E xoá 2 đã bị xoá", không có "Xuất ra file" khi không có gì chờ, "Đã hiểu" → về "Nhà E2E" (`33c`).
- [x] 5.4 — "Rút lại đồng ý": tắt báo lỗi → thêm đúng một bản ghi `error_reports: false`, bộ báo lỗi ngừng thu; bật lại → thêm một bản ghi, thu lại (`34a2`).
- [x] Sửa test: thêm override `accountRepositoryProvider` như `bootstrap.dart` (bước 5.4/5.5 chưa từng chạy trên Android và dừng ở đây).
- [x] Firestore Emulator đôi khi trả lỗi cho một commit đã áp dụng khi máy đang đóng một listen stream ("Stream is already completed" trong `firestore-debug.log`), làm `deleteHousehold`/`deleteAccount` dừng giữa job. Bước 5.3/5.4 giờ chờ job `done`; nếu job vẫn `running` thì gửi lại Command như các lần thử lại của app (mỗi 15 giây, tối đa 5 phút), và chấp nhận thông báo "đã bị xoá" mà app hiện khi mất câu trả lời.

## Độ phủ

- Mọi luồng người dùng của 5.1–5.5 chạy đầu-cuối trên Emulator (5.3, 5.4 và phần xoá trên S8 chỉ trên Android: khởi động lại sẽ tải lại trang trên web).
- Còn ngoài E2E (đã có unit/widget test): lỗi chia sẻ + "Thử lại" của S19, khoảng Tuỳ chọn, offline, Người xem, "Xuất ra file" ở màn rời Hộ khi có thay đổi chờ, chọn Chủ hộ mới ở S37, đăng nhập Google trên S8, trang `web/privacy/`.

## Kết quả chạy

- `flutter test integration_test --flavor dev -d emulator-5554 --concurrency=1`: 59 test, đạt (16:20).
- Web như CI (`flutter drive … -d web-server --headless`, Chrome 390×844): đạt, 119 ảnh.
- `flutter test`: 3634 đạt, 1 bỏ qua. Format, analyze, `check_imports`: sạch.
- `npm --prefix functions` lint, build, test 382/382; `npm --prefix test/rules test` 341/341.
