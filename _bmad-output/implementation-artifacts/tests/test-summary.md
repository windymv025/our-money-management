# Tóm tắt test tự động — Epic 6 (2026-12-05)

Framework sẵn có: Flutter `integration_test` trên Firebase Emulator Suite (`demo-ourmoney`), một luồng dài trong `integration_test/app_test.dart` (bước `_funds`), chụp màn hình bằng `takeScreenshot`. Phạm vi: story 6.1–6.6 (Quỹ riêng).

## Đã có từ lúc build

- 6.1 — S25 "Phạm vi" Riêng: Quỹ riêng đầu tiên là Quỹ nhận mặc định (bật và khoá), thẻ ở S29 có `private-fund-badge`, máy chủ có `default_receiving_fund_id` và `accepts_private_transfers` (`18d`). Xoá Quỹ riêng cuối cùng: cảnh báo không ai chuyển vào được, mặc định thành rỗng.
- 6.2 — Chi 50.000 từ Quỹ riêng qua S11: nằm ở vùng riêng, không ở sổ chung (`18e`).
- 6.3 — Chuyển khoản 30.000 tới "Quỹ riêng của Lan E2E": nhóm "Quỹ riêng của Thành viên khác" ở bộ chọn Đích, dòng Sổ có badge, sổ chung có `pf:` (`18f`).
- 6.4 — Quỹ riêng và Giao dịch riêng của Lan không tới máy Chủ hộ; Home và Sổ có "Không gồm Quỹ riêng của người khác" (`18g`); file CSV/JSON chỉ có "Quỹ riêng" / `pf:`.
- 6.5 — Chi 20.000 chuyển từ Quỹ chung sang Quỹ riêng và ngược lại qua S11: xác ghi `move_out`, `move_in` cùng ID (`18h`).
- 6.6 — `removeMember` thật: vùng riêng của Lan bị xoá, Chuyển khoản tới `pf:` của Lan còn, Sổ vẫn ghi tên Lan (`18g2`).

## Test thêm trong lượt QA này

- [x] 6.1 — Quỹ riêng thứ hai (công tắc mặc định tắt, bật được); xoá Quỹ đang là mặc định: "Xoá" tắt cho tới khi chọn mặc định mới, máy chủ chuyển `default_receiving_fund_id` sang Quỹ đó và vẫn `accepts_private_transfers` (`18i`); xoá Quỹ cuối cùng mới cảnh báo.
- [x] 6.2 — "Điều chỉnh số dư" ở S26 của Quỹ riêng: Thu điều chỉnh nằm ở vùng riêng, dòng có nhãn "Điều chỉnh" (`18e2`).
- [x] 6.2 — Chuyển khoản từ Quỹ chung vào Quỹ riêng của mình: sổ chung có `pf:{membership}`, `transfer_sides` cùng batch trỏ đúng Quỹ, Sổ ghi tên Quỹ thật (`18e3`).
- [x] 6.3 — S12 của Chuyển khoản tới Lan với người tạo: có Sửa/Xoá, không có dòng lý do; S11 khoá Đích (ổ khoá, gợi ý cho trình đọc màn hình) (`18f2`).
- [x] 6.3 — Lan chuyển 40.000 vào Quỹ riêng của Chủ hộ: máy Chủ hộ tự ghim vào Quỹ nhận mặc định (`transfer_sides` do chính họ ghi), Sổ ghi tên Quỹ, S29 tăng 40.000 (`18f3`).
- [x] 6.3/6.6 — Sau khi Lan bị xoá khỏi Hộ, bộ chọn Đích không còn "Quỹ riêng của Lan E2E" (`18g3`).
- [x] Sửa app: `currentHouseholdProvider` còn theo dõi ID Hộ khi đã đăng xuất, nên lúc đăng xuất bị rebuild hai lần trong một frame; ở bản debug Riverpod 3.5.0 ném lỗi và kẹt scheduler, test Android treo hoặc hỏng ở các lần đăng xuất của luồng Lời mời (3/8 lần chạy).
- [x] Sửa test (lần đầu các bước epic 6 chạy trên Android): chờ snackbar che bàn phím số và nút "Lưu"; S11 giờ mở với "Quỹ chi tiêu nhà" (Nguồn của Chuyển khoản tới Lan là Giao dịch mới nhất của Chủ hộ); tìm Chuyển khoản của Story 3.9 theo số tiền vì luồng đã có Chuyển khoản khác; trên S8 chờ snackbar của `deleteAccount` thử lại.

## Độ phủ

- Mọi luồng người dùng của 6.1–6.6 thấy được trên một máy chạy đầu-cuối trên Emulator. Phía máy của Lan (6.4, 6.6) được giả lập bằng ghi REST như máy cô ấy.
- Còn ngoài E2E (đã có unit/widget/Rules test): Người ghi chỉ tạo được Quỹ riêng, Mẫu dùng Quỹ riêng, "Đổi Quỹ riêng" ở S12, khác tiền tệ khi ghim (`to_amount`), `leaveHousehold`/`deleteAccount` với Quỹ riêng, vào lại Hộ bằng Lời mời mới.

## Kết quả chạy

- `flutter test integration_test --flavor dev -d emulator-5554 --concurrency=1`: 63 test, đạt (18:04; `app_test.dart` 14:00).
- `flutter test`: 3930 đạt, 1 bỏ qua. Format, analyze, `check_imports`: sạch.
- Golden Linux sinh lại trong WSL: `funds_compact`, `account_form_private_compact` (mới), `record_to_picker`.
