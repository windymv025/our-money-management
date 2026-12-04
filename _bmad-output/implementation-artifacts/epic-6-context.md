# Epic 6 Context: Quỹ riêng

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Mỗi Thành viên được ghi có Quỹ riêng mà không ai khác thấy, kể cả Chủ hộ. Người khác chỉ chuyển tiền vào được, và chỉ thấy một đích "Quỹ riêng của <tên>". Lớp dữ liệu đã có từ Epic 3: vùng `private/{membership_id}`, bí danh `pf:`, `LedgerWriter` chọn vùng, Rules cho vùng riêng. Epic này làm giao diện tạo và dùng Quỹ riêng, ghim Chuyển khoản đến (`PinIncomingPrivateTransfers`, `repin`), đổi vùng của Giao dịch, rà kín mọi bề mặt, và mở rộng xuất/xoá của Epic 5 sang vùng riêng. Riêng tư phải được máy chủ thực thi, không chỉ là ẩn trên giao diện. Epic này chặn SM-1.

## Stories

- Story 6.1: Tạo Quỹ riêng và Quỹ nhận mặc định
- Story 6.2: Ghi sổ trong Quỹ riêng của mình
- Story 6.3: Chuyển khoản vào Quỹ riêng của người khác
- Story 6.4: Kín trên mọi bề mặt và trong file xuất
- Story 6.5: Đổi Giao dịch giữa sổ chung và Quỹ riêng
- Story 6.6: Quỹ riêng khi rời Hộ hoặc xoá tài khoản

## Requirements & Constraints

- Quỹ riêng là Tài khoản tiền loại Quỹ, có đủ tính năng của Tài khoản tiền: tiền tệ, nhóm (mặc định "Quỹ"), thứ tự, Tính vào tổng, lưu trữ, xoá/khôi phục. Chủ hộ và Người ghi tạo, sửa, lưu trữ Quỹ riêng của chính mình; Người ghi tạm khoá và Người xem thì không. Giao dịch không có trường Quỹ.
- Chỉ chủ Quỹ thấy tên, Số dư và mọi Thu/Chi trong Quỹ riêng. **Chủ hộ không có ngoại lệ.** Người khác chỉ thấy Chuyển khoản vào/ra, với phía Quỹ ghi "Quỹ riêng của <tên>". Các Chuyển khoản này vẫn tính vào Số dư Tài khoản tiền phía bên kia.
- Với người khác, Thu/Chi trong Quỹ riêng bị ẩn hoàn toàn ở mọi nơi dữ liệu đi ra: sổ và mọi cách xem, Báo cáo, Ngân sách, Carry-over, tìm kiếm và lọc, Lịch sử sửa, Mẫu, gợi ý ghi chú, định kỳ, sao chép và sửa hàng loạt, widget, nhắc và thông báo, file xuất. Không có dòng, nhãn che hay dòng gộp nào. Số dư Quỹ riêng không vào tổng tài sản hay tài sản ròng của họ, và không lộ số lượng Quỹ.
- Báo cáo khác nhau theo người xem. Thu/Chi trong Quỹ riêng vào các tổng của chủ Quỹ nhưng không vào tổng của người khác. Chú thích "Không gồm Quỹ riêng của người khác" luôn hiện, kể cả khi Hộ không có Quỹ riêng.
- Quyền: chủ Quỹ ghi, sửa, xoá mọi Giao dịch của Quỹ mình, kể cả khoản người khác chuyển vào. Thành viên được ghi khác chỉ tạo được Chuyển khoản **vào**, và chỉ sửa/xoá Chuyển khoản do chính mình tạo. Không ai khác tạo được Chuyển khoản ra hay Thu/Chi bên trong Quỹ riêng của người khác.
- Điều chỉnh số dư: chủ Quỹ tự điều chỉnh Quỹ riêng của mình; Chủ hộ điều chỉnh các Tài khoản tiền còn lại.
- Mỗi Thành viên có Quỹ riêng chọn một Quỹ nhận mặc định. Quỹ đang là mặc định không lưu trữ được. Khi lưu trữ hoặc xoá Quỹ mặc định mà còn Quỹ riêng khác, phải chọn mặc định mới trước. Khi không còn Quỹ riêng nào, Thành viên đó biến khỏi bộ chọn Đích của người khác.
- Xuất (Excel/CSV/JSON): người xuất được toàn bộ Quỹ riêng của chính mình. Trong file người khác xuất, Chuyển khoản vào/ra ghi **"Quỹ riêng", không kèm tên**: quyết định này thắng nhãn có tên trong UX. File đó không chứa gì khác của Quỹ riêng.
- Rời Hộ, bị xoá khỏi Hộ hoặc xoá tài khoản thì Quỹ riêng bị **xoá hẳn**, không chuyển cho ai và không khôi phục được. Màn xác nhận nhắc xuất file trước nếu muốn giữ.

## Technical Decisions

- **Hai vùng dữ liệu:** vùng riêng là `households/{hid}/private/{membership_id}/{accounts|transactions|transfer_sides|attachments|history|recurring_rules|templates}`, còn `default_receiving_fund_id` nằm trên document `private/{membership_id}`. Chỉ người giữ membership đọc và ghi được vùng này, và chỉ khi membership `active`. Rules test phải chứng minh Chủ hộ đọc vùng riêng của người khác bị từ chối.
- **Phân vùng:**
  - Vùng riêng chứa Thu/Chi có Quỹ riêng, gồm cả khoản Chi phí khi Nguồn là Quỹ riêng; Chuyển khoản giữa hai Quỹ riêng của cùng một người; và Lịch sử sửa, Mẫu, quy tắc định kỳ, ảnh có dính Quỹ riêng.
  - Sổ chung chứa Chuyển khoản giữa sổ chung và Quỹ riêng, hoặc giữa Quỹ riêng của hai người. Ở đó phía Quỹ **luôn** là bí danh `pf:{membership_id}`. Thu/Chi ở sổ chung không bao giờ mang `pf:`.
- **Bí danh:** `AccountRef = Owned(accountId) | PrivateFundOf(membershipId)` (sealed). Entity Tài khoản tiền mang `visibility: shared | private(membershipId)`.
  - Khi đọc, chỉ adapter `data/firestore/` gộp sổ chung với vùng riêng của người đăng nhập và giải `PrivateFundOf(của mình)` thành `Owned(fundId)` qua `transfer_sides`.
  - Khi ghi, chỉ `LedgerWriter` chọn vùng và đặt lại bí danh, cho mọi collection, kể cả `before/after` của Lịch sử sửa.
  - Màn hình không tự ghép đường dẫn. Rules từ chối mọi tham chiếu Tài khoản tiền ở sổ chung không phải ID trong `households/{hid}/accounts` hay `pf:{…}`.
- **`transfer_side`** = `{side: source|dest, fund_id, to_amount?, to_fx_to_main?}`, chỉ-cho-tạo.
  - Chuyển khoản do chủ Quỹ tạo ghi `transfer_side` cùng batch.
  - Chuyển khoản người khác tạo vào `pf:{m}` chỉ được ghim bởi use case `PinIncomingPrivateTransfers`. Use case này chạy sau khi cả listener sổ chung và listener vùng riêng đã có snapshot từ máy chủ (`!isFromCache && !hasPendingWrites`), dưới khoá một-máy (Web Locks trên web).
  - Khoản đến được ghim vào Quỹ nhận mặc định. Đổi mặc định sau đó không chuyển khoản cũ.
  - Nếu tiền tệ khác tiền tệ Quỹ thì ghi `to_amount` và `to_fx_to_main` (chuỗi thập phân, quy đổi chỉ qua `domain/money/`).
  - Đổi Quỹ chỉ bằng `repin` của chủ Quỹ. Khôi phục một Chuyển khoản đã xoá thì `repin` lại nếu Quỹ cũ không còn.
- **Quyền trên Chuyển khoản có `pf:`:**
  - Chỉ người tạo sửa, xoá, khôi phục được.
  - Chuyển ra khỏi `pf:{m}` chỉ do người giữ `m` tạo.
  - Chuyển vào `pf:{m}` do mọi Thành viên được ghi tạo, khi `m` `active` và `members/{uid}.accepts_private_transfers = true`.
  - `members` chỉ Command ghi, trừ các trường tự ghi giới hạn theo trường: `display_name`, `accepts_private_transfers`, `private_receiving_currency`. `memberships/{membership_id}` (`uid`, `status`) để Rules tra `pf:{m}` ra người.
- **Đổi vùng:** khi một Giao dịch đổi vùng, `LedgerWriter` ghi bản ở vùng đích **giữ nguyên ID**. Đó là `create`, hoặc `move_in` đè lên xác ghi `moved` của chính ID đó.
  - Bản cũ thành xác ghi `move_out` đã xoá sạch: chỉ còn `id`, `moved: true`, `deleted_at`, các trường bất biến và trường giao thức ghi. Xác ghi này không `restore` được.
  - Phí và ảnh đi theo vùng đích; document ảnh ở trạng thái `pending_move` trong lúc chép tệp Storage.
  - Lịch sử sửa cũ ở lại vùng cũ. Adapter khử trùng theo ID và ưu tiên bản còn sống.
- **Giao thức ghi:** mọi lần ghi mang `write_op ∈ {create, update, delete, restore, repin, move_out, move_in}`, `edited_at`, `updated_by`, `schema_version`, `write_id` và `server_updated_at = serverTimestamp()`. `id`, `created_by`, `created_at`, `kind` là bất biến. Chỉ xoá mềm; xoá cứng chỉ trong Command. Tài khoản tiền đã xoá, kể cả Quỹ riêng, khôi phục được không giới hạn thời gian bởi chủ Quỹ.
- **Hiển thị và số dư:** chỉ cặp hàm domain `ledgerVisibility` / `balanceContribution` quyết định Giao dịch có hiện không và góp gì vào số dư. Không lưu số dư hay tổng. Màn hình chỉ đọc `LedgerStore` của Hộ.
- **Dữ liệu đi ra khỏi máy:** file xuất, widget và nhắc được tạo trên máy, chỉ từ dữ liệu người đó đọc được. Push, Analytics, log, báo lỗi và `audit_log` không chứa tên Quỹ hay số tiền.
- **Kết thúc membership:** Command rời Hộ, xoá Thành viên hay xoá tài khoản xoá hẳn vùng riêng. Trước khi xoá cứng, Command ghi xác ghi để máy khác thấy. Chuyển khoản ở sổ chung ở lại. Vào lại Hộ luôn tạo `membership_id` mới, nên Quỹ cũ không quay lại. Xoá tài khoản đổi `display_name` thành "Thành viên cũ".

## UX & Interaction Patterns

- **Tạo Quỹ:** S29 › "Tạo Quỹ" mở S25 với loại = Quỹ. Chủ hộ chọn Chung hoặc Riêng; Người ghi chỉ có Riêng. Form có tên, tiền tệ, số dư ban đầu, nhóm, công tắc "Quỹ nhận mặc định" (bật sẵn ở Quỹ riêng đầu tiên; bật ở Quỹ này thì tắt ở Quỹ kia) và dòng giải thích quyền riêng tư. Bỏ lưu trữ ở nhóm "Đã lưu trữ (N)" của S29.
- **`private-fund-badge`:** pill trung tính có khoá, không dùng màu cảnh báo hay màu thương hiệu, và không chạm được.
  - Chủ Quỹ thấy tên Quỹ ở dòng tên, kèm badge "Quỹ riêng" thay dòng loại (Home › Số dư, S24, S29).
  - Người khác thấy "Quỹ riêng của <tên Thành viên>", không bao giờ thấy tên Quỹ hay Số dư. Mọi Quỹ riêng của một người dùng chung một nhãn.
  - Thành viên đã xoá tài khoản hiện "Quỹ riêng của Thành viên cũ".
- **Bộ chọn Đích ở S11:** chỉ ở tab Chuyển khoản, mục Đích, có nhóm cuối "Quỹ riêng của Thành viên khác". Mỗi Thành viên một hàng: khoá, "Quỹ riêng của Lan", dòng phụ "Ẩn tên Quỹ và Số dư", không có Số dư. Nhóm này không có ở Nguồn hay ở Thu/Chi. Khi đã chọn, nút ⇄ tắt và vẫn nhận tiêu điểm để đọc lý do. Lưu offline được; Quỹ thật được xác định khi đồng bộ.
- **Dòng Sổ:** "Techcombank → Quỹ riêng của Lan" kèm badge.
- **S12 trên Chuyển khoản chạm Quỹ riêng của người khác:**
  - Người tạo khoản vào có Sửa và Xoá; Đích khoá ở "Quỹ riêng của Lan".
  - Mọi người khác, kể cả Chủ hộ, chỉ xem: không Sửa, Xoá, Sao chép hay chọn nhiều. Có dòng lý do "Giao dịch có Quỹ riêng của Lan — chỉ Lan hoặc người tạo sửa được".
  - Lịch sử sửa ghi phía Quỹ là "Quỹ riêng của Lan" ở mọi phiên bản.
- **Sao chép và sửa hàng loạt:** bản sao để trống phía Quỹ riêng; trong sửa hàng loạt, ô chọn tắt với các Chuyển khoản đó.
- **Mẫu và định kỳ:** người khác không chọn được "Quỹ riêng của <tên>" làm Đích.
- **Trình đọc màn hình:**
  - Người khác nghe "Quỹ riêng của Lan, ẩn tên Quỹ và số dư".
  - Bộ chọn Đích đọc "… tiền vào Quỹ nhận mặc định của Lan".
  - Chủ Quỹ nghe "<tên Quỹ>, Quỹ riêng, chỉ bạn thấy".
  - Khoá là trang trí.
- **Chuỗi:** mọi chuỗi đi qua ARB (`vi`, `en`). Kiểm hiển thị "Quỹ riêng của Lan" ở cỡ chữ 100% và 200%.

## Cross-Story Dependencies

- Nền từ các epic trước:
  - Epic 3 có `LedgerWriter`, `LedgerStore`, vùng riêng, `pf:`, Rules vùng riêng và outbox.
  - Epic 2 có các Command thành viên (`leaveHousehold`, `removeMember`) và `memberships`.
  - Epic 5 có xuất Excel/CSV/JSON (5.1, 5.2) và `deleteAccount`/`deleteHousehold`.
  - Quỹ chung và S25/S29 có từ trước.
- **Phụ thuộc trong epic:**
  - 6.1 (Quỹ riêng và Quỹ nhận mặc định) đi trước tất cả.
  - 6.2 (ghi trong vùng riêng, `transfer_side` cùng batch) đi trước 6.3 (ghim khoản đến, `repin`).
  - 6.4 rà kín dựa trên 6.1 đến 6.3.
  - 6.5 dùng `move_out`/`move_in` của `LedgerWriter`.
  - 6.6 mở rộng Command của Epic 2 và Epic 5.
- **Epic sau:** Giao dịch định kỳ có Quỹ riêng chỉ do máy của chủ Quỹ sinh (Epic 8). Nhập Excel chỉ nhận Tài khoản tiền người nhập được xem.
