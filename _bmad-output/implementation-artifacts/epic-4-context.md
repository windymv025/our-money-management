# Epic 4 Context: Xem sổ, Kỳ và báo cáo cơ bản

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Biến sổ đã ghi được (Epic 3) thành sổ đọc được: Kỳ tuỳ chỉnh và ngày đầu tuần ở cấp Hộ; các cách xem Lịch, Tuần, Tháng, Tổng kết; tìm kiếm và lọc nhiều điều kiện trên điện thoại lẫn bảng desktop; báo cáo Thu/Chi theo Danh mục, Tài khoản tiền, Quỹ, Người tạo. Hết epic này là mốc chủ sản phẩm tự dùng OurMoney song song với Money Manager trên một Hộ thử, nên số liệu phải khớp thói quen Money Manager và giống nhau giữa vợ và chồng.

## Stories

- Story 4.1: Kỳ tuỳ chỉnh và ngày đầu tuần
- Story 4.2: Bộ chọn khoảng và cách xem Lịch
- Story 4.3: Cách xem Tuần và Tháng
- Story 4.4: Cách xem Tổng kết
- Story 4.5: Tìm kiếm và lọc nhiều điều kiện
- Story 4.6: Báo cáo theo Danh mục
- Story 4.7: Báo cáo theo Tài khoản tiền, Quỹ, Người tạo và loại Giao dịch điều chỉnh

## Requirements & Constraints

- **Kỳ:** ngày bắt đầu Kỳ 1–28, ngày đầu tuần mặc định Thứ Hai; là cài đặt của Hộ, không phải của máy (khác Money Manager có chủ đích). Chỉ Chủ hộ sửa; Người ghi xem chỉ đọc, Người xem không sửa. Đổi xong thì mọi Kỳ, kể cả Kỳ hiện tại, tính lại ngay; không ghi lại Giao dịch nào.
- **Khoảng báo cáo:** Tuần (theo ngày đầu tuần của Hộ), Tháng (= một Kỳ), Năm, Tuỳ chọn. Ở cách xem Tuần, tuần đầu/cuối Kỳ có thể ngắn hơn 7 ngày vì bị cắt ở ranh giới Kỳ. Ở cách xem Tháng, mỗi dòng là một Kỳ trong năm.
- **Quy tắc tổng (dùng chung cho Sổ, Home, Tổng kết, kết quả lọc, báo cáo):**
  - Chuyển khoản nội bộ không vào Thu/Chi (ngoại lệ "Chuyển khoản tính như Chi" đến ở Epic 7).
  - Phí chuyển khoản là Chi, thuộc Tài khoản tiền nguồn. Số tiền âm trừ thẳng vào Danh mục của nó.
  - Giao dịch của Tài khoản tiền tắt "Tính vào tổng" vẫn được tính.
  - Mọi tổng bằng Tiền chính, quy đổi theo tỷ giá đã lưu trên từng Giao dịch.
- **Theo Tài khoản tiền / Quỹ:** mỗi khoản Chi thuộc đúng một Tài khoản tiền, nên tổng các dòng = tổng Chi. Tab Quỹ chỉ gồm Tài khoản tiền loại Quỹ, có bốn cột Thu · Chi · Nạp vào · Rút ra (nạp/rút là Chuyển khoản, không tính vào Thu/Chi).
- **Theo Người tạo:** gồm cả Thành viên đã rời Hộ (giữ tên); người đã xoá tài khoản hiện "Thành viên cũ".
- **Loại Giao dịch điều chỉnh:** công tắc theo phiên xem, mặc định tắt. Khi bật, bỏ `origin = adjustment` khỏi tóm tắt và breakdown, thêm chú thích "Đã loại Giao dịch điều chỉnh". Sổ và Home không đổi.
- **Quyền riêng tư Quỹ riêng:** Thu/Chi trong Quỹ riêng của người khác không có trong sổ, báo cáo, tìm kiếm, lọc. Không có chip lọc Quỹ riêng. Vì vậy báo cáo khác nhau theo người xem, và mọi thẻ tổng luôn ghi "Không gồm Quỹ riêng của người khác", kể cả khi Hộ chưa có Quỹ riêng.
- **Lọc:** kết quả là giao của mọi điều kiện. Kết quả hiện "N Giao dịch khớp" + Thu, Chi, Còn lại, theo cùng quy tắc tổng, không gồm Carry-over. Tìm theo ghi chú chỉ tìm ghi chú Giao dịch (Ghi chú theo ngày thêm ở Epic 11). Bộ lọc giữ nguyên khi xoay máy hay đổi cỡ cửa sổ.
- **Tiếp cận:** trình đọc màn hình và cỡ chữ tới 200% không làm vỡ báo cáo. Kiểm ở 360 px và 200%.
- Ngoài phạm vi: Xu hướng và Ngân sách (Epic 10), Carry-over (Epic 8), Notes/sửa hàng loạt (Epic 11).

## Technical Decisions

- **Mọi màn hình và báo cáo đọc từ `LedgerStore` duy nhất của Hộ.** Không tự query Firestore, không dùng `limit` cho dữ liệu sổ. Báo cáo, tổng, tìm kiếm, lọc là hàm Dart thuần trong `domain/reports/` (và `domain/period/`), nhận danh sách entity. Không lưu bảng tổng hợp nào.
- Việc Giao dịch có hiện hay không và góp gì vào tổng chỉ do `ledgerVisibility` / `balanceContribution` quyết định (đã có từ Epic 3). Không viết bộ lọc riêng cho từng màn.
- **Gom theo ngày, tuần, Kỳ, năm chỉ dùng `occurred_on`.** `occurred_at` chỉ để sắp xếp.
- Cài đặt lúc tính báo cáo (Kỳ, ngày đầu tuần, loại trừ điều chỉnh) không bao giờ ghi vào Giao dịch.
- **Kỳ lưu ở `households/{hid}/settings/period`**, do Chủ hộ ghi; cần rule và test Rules trên Emulator.
- Quy đổi tiền chỉ qua hàm trong `domain/money/`. Tiền là số nguyên đơn vị nhỏ nhất, không dùng `double`.
- Thư mục theo tên tính năng `reports`, `book`, `settings` trong từng lớp. Provider `@riverpod`; widget đọc store bằng `select`.
- Analytics và log không mang số tiền, ghi chú hay tên Tài khoản tiền, Danh mục, Quỹ.

## UX & Interaction Patterns

- **Sổ:** `view-switcher` Ngày · Lịch · Tuần · Tháng · Tổng kết, cuộn ngang trên compact. `period-selector` có `‹ khoảng ›`; chạm nhãn mở bottom-sheet "Khoảng báo cáo" có dấu check. Không vuốt ngang để đổi Kỳ. Home không có bộ chọn này.
- **Lịch:** `calendar-cell` có Thu/Chi có dấu; Còn lại của Kỳ nằm ở thẻ tổng; chạm ô sang cách xem Ngày ở ngày đó. Mỗi ô đọc thành một mục, ngày trống vẫn nhận tiêu điểm. Cỡ chữ > 130%: ô chỉ hiện Chi; ≥ 175%: Lịch thành danh sách ngày theo tuần.
- **Tuần/Tháng:** `period-row` Thu / Chi / Còn lại; chạm dòng sang cách xem Ngày lọc theo khoảng đó. Ở cỡ chữ lớn, ba cột xếp dọc.
- **`summary-card`:** luôn ghi phạm vi "Không gồm Chuyển khoản nội bộ" và "Không gồm Quỹ riêng của người khác".
- **Lọc:** `filter-chip` theo đúng thứ tự Tài khoản tiền (chọn nhiều hoặc theo loại, ví dụ "Mọi Quỹ") · Danh mục · Người tạo · Tag · Loại · Khoảng thời gian (mặc định "Cả Kỳ"). Chip đang lọc có nút ✕. Khi trống: "Không có Giao dịch khớp." + "Xoá bộ lọc".
- **S14 desktop:** dải "Tổng của kết quả" ở chân bảng. Khi lọc một Tài khoản tiền thì có một thẻ năm ô Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra + Số dư cuối.
- **Báo cáo (S16):**
  - `primary-tabs` Báo cáo · Xu hướng · Ngân sách (hai tab sau bật ở Epic 10); giữ tab đang xem trong phiên.
  - `segmented-tabs` Danh mục · Tài khoản tiền · Quỹ · Người tạo. Tab Danh mục có bộ chuyển Chi · Thu (mặc định Chi) và breakdown hai cấp mở/gập (đọc "đã mở"/"đã gập").
  - `chart-frame` có dòng tóm tắt bằng chữ + "Xem dạng bảng". Màu Danh mục dùng `chart-1..8` (bảng V1; "Khác" luôn `chart-8`).
  - Heading "Tóm tắt", "Biểu đồ", "Chi tiết theo <tab>". Không có dữ liệu: thẻ tóm tắt số 0 + empty-state, ẩn biểu đồ.
- Chuỗi giao diện đi qua ARB `vi`/`en`; số và ngày qua `intl`.

## Cross-Story Dependencies

- Dựa trên Epic 3: `domain/period/`, `domain/money/`, `LedgerStore`, `ledgerVisibility`/`balanceContribution`, Sổ › Ngày, `summary-card`, `book-table` (S14). Epic 2 cung cấp vai trò, `members` (tên người đã rời) và Rules.
- 4.1 đặt ranh giới Kỳ/tuần mà 4.2–4.7 dùng. 4.2 dựng `view-switcher` + `period-selector` cho 4.3, 4.4 và bộ chọn khoảng của báo cáo. 4.6 dựng khung S16 cho 4.7.
- Điểm mở rộng về sau: Ngân sách trong Tổng kết, Xu hướng (Epic 10); Carry-over (Epic 8); ngoại lệ Chuyển khoản tính như Chi (Epic 7); Notes, tìm trong Ghi chú theo ngày, chọn tất cả kết quả (Epic 11).
