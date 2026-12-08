# Epic 4 Context: Xem sổ, Kỳ và báo cáo cơ bản

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Biến sổ đã ghi được (Epic 3) thành sổ đọc được: Kỳ tuỳ chỉnh và ngày đầu tuần ở cấp Hộ; các cách xem Lịch, Tuần, Tháng, Tổng kết; tìm kiếm và lọc nhiều điều kiện trên điện thoại lẫn bảng desktop; báo cáo Thu/Chi theo Danh mục, Tài khoản tiền, Quỹ, Người tạo. Epic cũng gồm bộ icon, ô nhập nhẹ, nút ghi rõ ràng, và (Story 4.13–4.19, rà UX 08/12/2026) bố cục gọn: danh sách gom theo ngày, đầu Sổ ghim, Home sắp theo việc hay làm, tab Tài khoản ở thanh dưới. Hết epic là mốc chủ sản phẩm tự dùng OurMoney song song Money Manager trên một Hộ thử, nên số liệu phải khớp thói quen Money Manager và giống nhau giữa vợ và chồng.

## Stories

- Story 4.1: Kỳ tuỳ chỉnh và ngày đầu tuần
- Story 4.2: Bộ chọn khoảng và cách xem Lịch
- Story 4.3: Cách xem Tuần và Tháng
- Story 4.4: Cách xem Tổng kết
- Story 4.5: Tìm kiếm và lọc nhiều điều kiện
- Story 4.6: Báo cáo theo Danh mục
- Story 4.7: Báo cáo theo Tài khoản tiền, Quỹ, Người tạo và loại Giao dịch điều chỉnh
- Story 4.8: Bộ icon Material Symbols Rounded
- Story 4.9: Icon Danh mục Phosphor duotone
- Story 4.10: Ô nhập viền làm nhẹ
- Story 4.11: Nút ghi rõ ràng ở Home và trên desktop
- Story 4.12: Tiêu đề ngày chạm để ghi và điền sẵn Tài khoản tiền
- Story 4.13: Danh sách Giao dịch gom theo ngày và thẻ tổng gọn
- Story 4.14: Đầu Sổ ghim gọn trên điện thoại và máy tính
- Story 4.15: Home sắp theo việc hay làm
- Story 4.16: Báo cáo và Ngân sách: số liệu lên trước
- Story 4.17: Chi tiết và form Giao dịch gọn
- Story 4.18: Tài khoản tiền, Quỹ, Thành viên và Cài đặt gọn
- Story 4.19: Tab Tài khoản ở thanh dưới và nút Hộ và Cài đặt

## Requirements & Constraints

- **Kỳ:** ngày bắt đầu 1–28, ngày đầu tuần mặc định Thứ Hai; cài đặt của Hộ, không phải của máy. Chỉ Chủ hộ sửa. Đổi xong mọi Kỳ tính lại ngay, không ghi lại Giao dịch nào.
- **Khoảng báo cáo:** Tuần, Tháng (= một Kỳ), Năm, Tuỳ chọn; tuần đầu/cuối Kỳ có thể ngắn hơn 7 ngày.
- **Quy tắc tổng (dùng chung mọi nơi):** Chuyển khoản nội bộ không vào Thu/Chi (ngoại lệ "tính như Chi" ở Epic 7); phí chuyển khoản là Chi của Tài khoản tiền nguồn; số tiền âm trừ vào Danh mục; Tài khoản tiền tắt "Tính vào tổng" vẫn được tính; tổng bằng Tiền chính theo tỷ giá đã lưu trên Giao dịch.
- **Quỹ riêng của người khác** không có trong sổ, báo cáo, tìm, lọc; mọi tổng luôn ghi phạm vi (nay là một `scope-note` một dòng + ⓘ), kể cả Hộ chưa có Quỹ riêng.
- **Theo Người tạo** gồm Thành viên đã rời Hộ ("Thành viên cũ" nếu đã xoá tài khoản). Tab Quỹ có bốn cột Thu · Chi · Nạp vào · Rút ra.
- **Loại Giao dịch điều chỉnh:** theo phiên xem, mặc định tắt, chỉ ảnh hưởng tóm tắt/breakdown/Xu hướng/thực chi Ngân sách; từ 4.16 nằm trong menu ⋮ của Báo cáo.
- **Lọc:** giao của mọi điều kiện; kết quả "N Giao dịch khớp" + Thu, Chi, Còn lại, không Carry-over; giữ khi xoay máy.
- **Quyền ghi:** mọi nút/tiêu đề ghi (Ghi nhanh, "+ Ghi giao dịch", tiêu đề ngày, "+" tạo) ẩn hẳn với Người xem và Người ghi tạm khoá, cùng điều kiện "được ghi" với [+]; Vai trò đổi khi đang mở thì đổi theo ngay.
- **Tiếp cận:** kiểm 360 px và cỡ chữ 100/130/200% (`layout_stress_test` mỗi story đụng bố cục); mọi màu từ `ColorScheme` của chủ đề (sáng/tối, 5 chủ đề miễn phí), không mã hex, tương phản chữ ≥ 4.5:1 có `contrast_test`.
- Icon: `material_symbols_icons` Rounded, không `Icons.*` trong `lib/`; icon Danh mục Phosphor duotone qua catalog hằng trong `presentation/`, trường `icon` của Danh mục do Chủ hộ ghi, Danh mục không icon/khoá lạ hiện chữ cái đầu, không tự migrate.
- Ngoài phạm vi: Xu hướng và Ngân sách (Epic 10), Carry-over (Epic 8), Notes/sửa hàng loạt/phím tắt Book/Sao chép (Epic 11).

## Technical Decisions

- Mọi màn hình và báo cáo đọc từ `LedgerStore` duy nhất của Hộ; không query Firestore riêng, không `limit` cho dữ liệu sổ. Báo cáo, tổng, tìm, lọc là hàm Dart thuần trong `domain/reports/` và `domain/period/`; không lưu bảng tổng hợp.
- Hiện/ẩn và đóng góp vào tổng chỉ do `ledgerVisibility` / `balanceContribution`.
- Gom theo ngày/tuần/Kỳ/năm chỉ dùng `occurred_on`; `occurred_at` chỉ để sắp xếp (kể cả khi ghi từ tiêu đề ngày: ngày lấy từ tiêu đề, giờ phút hiện tại).
- Kỳ ở `households/{hid}/settings/period`, Chủ hộ ghi, có rule và test Rules trên Emulator. Thêm trường `icon` cho Danh mục cần Rules (kiểu, ≤ 40 ký tự, `[a-z0-9-]`) + test và Command `create_household` ghi icon mặc định.
- Tiền là số nguyên đơn vị nhỏ nhất; quy đổi chỉ qua `domain/money/`. Riverpod `@riverpod`, widget đọc store bằng `select`; thư mục theo tính năng.
- Ghi từ nhiều lối vào qua `openRecordForm`, có thêm tham số tuỳ chọn `date` và `accountId`; route compact `/transaction/new/<kind>` thêm query `date=YYYY-MM-DD`, `account=<id>` (giá trị không dùng được thì bỏ qua). Lối vào từ ngoài app (AD-28) không mang hai tham số này. Điền sẵn theo quy tắc bản nháp như Mẫu: không mở bản nháp đang giữ.
- Router (4.19): `AppDestination.accounts` thay `household` (`/accounts`, `/accounts/funds`, `/accounts/<id>`); hub S20 `/household` là route toàn màn ngoài `StatefulShellRoute`; đường cũ (`/household/accounts…`, `/household/funds`) chuyển tiếp, có unit test; cổng `redirect` áp cho mọi route mới.
- Token thiết kế (`transaction-row`, `day-group`, `summary-strip`, `scope-note`, `book-toolbar`, `settings-row`, `page-layout`, `quick-record-button`…) lấy từ frontmatter DESIGN.md, mỗi story có test so hằng số qua `test/support/design_md.dart`; `design_tokens_test.dart` không sửa. Hằng số cũ bị bỏ cùng test dùng chúng.
- Test: golden Windows chụp lại trong story, Linux ở bước QA của epic; mỗi story thêm bước vào `integration_test/app_test.dart` (Emulator) và `takeScreenshot`; giữ key/finder cũ khi có thể (`quick-record-*`, `header.day`).
- Analytics và log không mang số tiền, ghi chú hay tên Tài khoản tiền/Danh mục/Quỹ. UI qua ARB `vi`/`en`; số và ngày qua `intl`.

## UX & Interaction Patterns

- **Sổ (S13):** `view-switcher` Ngày · Lịch · Tuần · Tháng · Tổng kết; `period-selector` `‹ khoảng ›`, chạm nhãn mở sheet "Khoảng báo cáo" (dòng "Kỳ bắt đầu ngày N" nằm trong sheet); không vuốt đổi Kỳ. Lịch: ô Thu/Chi, chữ > 130% chỉ Chi, ≥ 175% thành danh sách. Tuần/Tháng: `period-row`, chạm sang Ngày lọc theo khoảng.
- **Đầu Sổ (compact):** `book-toolbar` 3 hàng (view-switcher; period-selector + 🔍 + Bộ lọc có huy hiệu số; `summary-strip`), ghim khi cuộn trừ khi cao hơn 40% màn; bộ lọc là sheet sáu hàng Loại · Danh mục · Tài khoản tiền · Quỹ · Người tạo · Tag, chip chỉ cho trường đang lọc. Expanded (S14): một hàng khoảng · ô tìm · "Bộ lọc (n)" · `book-header-actions`, dải tổng trên bảng, tiêu đề bảng dính; thẻ năm ô khi lọc một Tài khoản tiền.
- **Khối ngày:** `day-group` chứa tiêu đề ngày (số ngày, chip thứ, tháng.năm, Thu/Chi, `add_circle`; chạm mở S11 đúng ngày, vẫn là heading đọc đủ chữ), `day-note-card`, các `transaction-row` 56 cao hai tầng. S26/S27 dùng cùng tiêu đề với Tiền vào/ra + "Số dư cuối ngày".
- **`summary-strip` + `scope-note`:** một hàng Thu · Chi · Còn lại; chữ lớn xếp dọc; ⓘ mở "Con số này gồm gì". Khi tìm/lọc thành "Tổng của kết quả".
- **Báo cáo (S16):** primary-tabs → period-selector → summary-strip (ô Chi/Thu là bộ chọn loại ở tab Danh mục) → segmented-tabs → biểu đồ → chi tiết; menu ⋮ có "Xuất" và công tắc loại điều chỉnh; `chart-frame` có tóm tắt chữ + "Xem dạng bảng"; màu `chart-1..8`. Ngân sách: nút "Sửa" cạnh period-selector (chỉ Chủ hộ).
- **Nút ghi:** Home có "+ Ghi khoản chi" (chính) · "+ Thu" · "⇄ Chuyển khoản" rộng theo nhãn; sidebar expanded có "+ Ghi giao dịch"; Book expanded có "Chuyển khoản" và "+ Giao dịch mới"; tiêu điểm trả về nút đã mở sau khi đóng.
- **S11/S12:** S12 có Sửa/Sao chép/Xoá trên thanh trên (bỏ "Người sửa cuối"); S11 tự mở bảng Danh mục sau khi gõ xong số tiền (một lần, không khi Chuyển khoản/số 0/`accessibleNavigation`), picker ≥ 60% cao, ô tìm khi > 12 Danh mục.
- **Home:** Period card gọn → Ghi nhanh → Mẫu → Giao dịch gần đây → Số dư (nhóm thu gọn); expanded ≥ 960 hai cột 7:5, tối đa 1200.
- **Điều hướng:** bottom-nav Trang chủ · Sổ · [+] · Báo cáo · Tài khoản (Người xem 4 ô); ⚙ "Hộ và Cài đặt" trên thanh trên mở hub S20 không có bottom-nav; sidebar năm mục. S24 có hàng tài sản ròng thu gọn, "+"/⋮ trên thanh trên; S34/S23 là danh sách `settings-row` "tên · giá trị".

## Cross-Story Dependencies

- Dựa trên Epic 3 (`domain/period/`, `domain/money/`, `LedgerStore`, `ledgerVisibility`/`balanceContribution`, Sổ › Ngày, `summary-card`, `book-table`) và Epic 2 (vai trò, `members`, Rules).
- 4.1 đặt ranh giới Kỳ/tuần cho 4.2–4.7. 4.2 dựng `view-switcher` + `period-selector` cho 4.3, 4.4 và báo cáo. 4.6 dựng khung S16 cho 4.7.
- 4.8 (icon) và 4.10 (ô nhập) là nền giao diện cho các story sau; 4.9 cần `create_household` và S30. 4.11 dựng `openRecordForm`/nút ghi mà 4.12 mở rộng; 4.12 tiêu đề ngày là đầu khối của 4.13. 4.13 dựng `summary-strip`, `scope-note`, `transaction-row` gọn mà 4.14–4.18 dùng. 4.14 dùng `book-header-actions` (4.11). 4.15 dùng Period card gọn (4.13) và nút ghi (4.11); 4.16 dùng `summary-strip`/`scope-note`; 4.18 dùng khối ngày và `net-worth-chart` (Story 7.6); 4.19 đổi điều hướng nên làm sau cùng và cập nhật helper `openHub` cho mọi integration test cũ; link "Xem Tài khoản tiền" của 4.15 và các đường ⚙ trong 4.18 đọc theo 4.19.
- 4.13–4.19 sửa code của story đã xong (1.4, 1.7, 1.11, 2.x, 3.x, 4.1–4.7, 7.6, 10.1, 10.2); chữ của AC cũ ("tab Hộ", "Money accounts") đọc theo đường mới.
- Điểm mở rộng về sau: Ngân sách/Xu hướng (Epic 10), Carry-over (Epic 8), Chuyển khoản tính như Chi (Epic 7; query `from`/`to`/`amount` của 7.2), Sao chép, Notes, chọn tất cả kết quả, phím tắt Book (Epic 11), màu Thu/Chi theo Người dùng (13.1), widget và lối vào ngoài app (Epic 12).
