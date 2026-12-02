# Tóm tắt test tự động — Epic 3 (2026-12-02)

Framework sẵn có: Flutter `integration_test` trên Firebase Emulator Suite (`demo-ourmoney`), một luồng dài trong `integration_test/app_test.dart`, chụp màn hình bằng `takeScreenshot`.

## Test đã thêm

### E2E (`integration_test/app_test.dart`)

- [x] 3.3b — Đăng xuất khi còn 2 thay đổi chờ: S36 "Còn 2 thay đổi chưa đồng bộ", "Đồng bộ rồi đăng xuất" chờ mạng, "Huỷ" giữ đăng nhập (`16f`).
- [x] 3.4 — Ẩn "Thẻ TCB" qua S26 › Sửa: nằm trong "Đã ẩn (1)" thu gọn; "Hiện lại" đưa về nhóm (`17b2`).
- [x] 3.8 — Ghi Thu khi offline: snackbar "Đã lưu trên máy này…", dòng Home "Chờ đồng bộ" tới khi có mạng, máy chủ có Giao dịch (`20d2`).
- [x] 3.8 — Khởi động lại app (Android) khi S11 đang mở: form tự mở lại từ bản nháp, "Đã khôi phục bản nháp chưa lưu" (`20e0`).
- [x] 3.9/3.10 — Thẻ Kỳ: Chi gồm phí, không gồm Chuyển khoản, dòng chú thích; S12 của Chuyển khoản: Nguồn, Đích, Phí (`22b2`).
- [x] 3.11 — Sửa phí Chuyển khoản (3.300 → 5.500); Xoá báo "Phí đi kèm cũng bị xoá", "Huỷ" giữ nguyên, Xoá thật xoá cả hai; Thùng rác khôi phục cả hai (`23b2`, `23c2`).
- [x] 3.12 — Sửa offline một Giao dịch máy khác xoá: thẻ "bị từ chối" lý do đã xoá, không có "Xem Lịch sử sửa"; "Bỏ" hỏi rồi bỏ, Home hết mục cần xem (`24e`).
- [x] 3.14 — Sửa Mẫu thêm 50.000 (chip mở S11 với số tiền, Lưu bật); Xoá Mẫu: S31 trống, chip rời Home, máy chủ có `deleted_at` (`26e`, `26f`).
- [x] 3.16 — Xoá Techcombank: hộp thoại nêu thẻ ghi nợ bị xoá theo; S28: thẻ "khôi phục ngân hàng trước"; khôi phục ngân hàng trả lại cả thẻ (`28e`, `28f`).

Hạ tầng test: app trong test giữ bản nháp S11 trên máy như `bootstrap.dart`; `_expectNewHome` chờ sổ tải xong trên máy chậm.

## Độ phủ

- Luồng người dùng Epic 3 (3.3b–3.16): mỗi story có luồng chính chạy đầu-cuối trên Emulator; 3.1–3.3 (domain/dữ liệu) phủ bằng unit test và test hợp đồng `ledger_*_contract_test.dart`, `outbox_contract_test.dart`.
- Còn ngoài E2E (đã có unit/widget test): sắp xếp lại tài khoản/nhóm, đổi tên nhóm, Danh mục Thu và chuyển cha, phím tắt gợi ý ghi chú, chế độ Tháng → Ngày ở S26.

## Kết quả chạy

- `flutter test integration_test --flavor dev -d emulator-5554`: 56 test, đạt (20:03).
- `flutter test`: 3020 đạt, 1 bỏ qua; format, `flutter analyze`, `check_imports`: đạt.
- `npm --prefix functions test`: 313/313; `npm --prefix test/rules test`: 288/288.
