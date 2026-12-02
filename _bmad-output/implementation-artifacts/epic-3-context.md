# Epic 3 Context: Ghi sổ hằng ngày, kể cả khi mất mạng

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Biến OurMoney thành một cuốn sổ dùng được hằng ngày. Epic mở đầu bằng lõi ghi: domain tiền/ngày/Kỳ, hình dạng Giao dịch, cổng ghi duy nhất `LedgerWriter` kèm outbox trên máy và đồng bộ sổ. Lớp dữ liệu cho Quỹ riêng (`AccountRef.PrivateFundOf`, chọn vùng, Rules vùng riêng) có sẵn từ đây, dù màn Quỹ riêng làm ở Epic 6. Trên lõi đó, Chủ hộ tạo Tài khoản tiền, Quỹ chung và Danh mục; Chủ hộ và Người ghi ghi Thu/Chi/Chuyển khoản (có phí, có số âm) kể cả khi offline, ghi nhanh bằng Mẫu, xem Sổ theo Ngày có dấu chờ đồng bộ và Lịch sử sửa. Đây là nền cho mọi tính năng ghi và báo cáo về sau, nên sai ở đây là sai số dư cả nhà.

## Stories

- Story 3.1: Lõi domain tiền, ngày và Giao dịch
- Story 3.2: Cổng ghi duy nhất `LedgerWriter` và giao thức ghi
- Story 3.3: Đồng bộ sổ và kho sổ trên máy
- Story 3.3b: Outbox — giữ, xác nhận và chỉ báo chờ đồng bộ
- Story 3.4: Tài khoản tiền và nhóm
- Story 3.5: Quỹ chung
- Story 3.6: Danh mục hai cấp
- Story 3.7: Ô số tiền và bàn phím số
- Story 3.8: Ghi Thu và Chi
- Story 3.9: Chuyển khoản nội bộ và phí
- Story 3.10: Sổ theo Ngày và chi tiết Giao dịch
- Story 3.11: Sửa, xoá và khôi phục Giao dịch
- Story 3.12: Lịch sử sửa, xung đột và thay đổi bị từ chối
- Story 3.13: Chi tiết Tài khoản tiền và điều chỉnh số dư
- Story 3.14: Mẫu giao dịch và ghi nhanh từ Mẫu
- Story 3.15: Gợi ý ghi chú
- Story 3.16: Xoá và khôi phục Tài khoản tiền

## Requirements & Constraints

- **Số dư** = số dư ban đầu + Thu − Chi ± Chuyển khoản, theo tiền tệ của Tài khoản tiền; luôn tính, không bao giờ lưu. "Tính vào tổng" tắt chỉ loại khỏi tổng tài sản, Giao dịch vẫn hiện và vẫn vào Thu/Chi.
- **Thẻ ghi nợ** gắn một tài khoản ngân hàng liên kết; Chi bằng thẻ làm giảm Số dư tài khoản liên kết, Giao dịch vẫn mang tên thẻ (giả định, kiểm theo Money Manager).
- **Ẩn / lưu trữ** Tài khoản tiền, Quỹ, Danh mục: không có trong bộ chọn khi ghi mới; Giao dịch cũ và báo cáo giữ nguyên. Tắt "Danh mục con" (cài đặt của Hộ) thì bộ chọn chỉ còn cấp cha.
- **Xoá Tài khoản tiền**: Thu/Chi của nó ẩn khỏi sổ và báo cáo tới khi khôi phục; Chuyển khoản với tài khoản còn dùng vẫn hiện và vẫn tính ở phía còn dùng; không ghi gì vào Giao dịch; khôi phục không giới hạn thời gian.
- **Thu/Chi số âm** được phép (hoàn tiền), mọi tổng trừ thẳng. **Chuyển khoản** không có Danh mục, không vào tổng Thu/Chi (ngoại lệ "tính như Chi" ở Epic 7). **Phí** là một khoản Chi của Nguồn, Danh mục mặc định "Phí", đi theo Chuyển khoản khi sửa/xoá.
- **Xoá Giao dịch** là xoá mềm, khôi phục trong 30 ngày. Mỗi Giao dịch lưu Người tạo và người sửa cuối.
- **Xung đột**: theo cả Giao dịch, bản `edited_at` muộn hơn thắng; xoá thắng sửa; bản thua nằm trong Lịch sử sửa, không bản nào mất. Đồng hồ máy nhanh hơn máy chủ > 5 phút → "Kiểm tra giờ trên máy", bản sửa nằm lại trên máy.
- **Điều chỉnh số dư** (chỉ Chủ hộ): tạo Giao dịch `origin = adjustment` bằng chênh lệch, đánh dấu riêng.
- **Mẫu**: Thu/Chi điền Danh mục, Tài khoản tiền (kể cả Quỹ), tuỳ chọn số tiền, ghi chú, Tag; Mẫu Chuyển khoản không Danh mục. Ghi từ Mẫu ≤ 3 thao tác trên Android lẫn web điện thoại, có test đo.
- **Gợi ý ghi chú**: tối đa 5, từ Giao dịch người dùng được xem (không gồm Quỹ riêng của người khác), lưu ở `users/{uid}/note_suggestions`.
- **Quyền** (Rules + test cho từng Vai trò): chỉ Chủ hộ ghi Tài khoản tiền chung, nhóm, Danh mục; Chủ hộ và Người ghi ghi Giao dịch, Mẫu; Người xem chỉ đọc, không thấy nút quản lý/Sửa/Xoá/hàng Mẫu.
- **NFR**: offline xem/tạo/sửa đầy đủ, không mất dữ liệu khi app bị tắt trước lúc đồng bộ; máy khác thấy thay đổi ≤ 5 giây khi cả hai có mạng; quy mô tới 5.000 Giao dịch/năm/Hộ không đổi kiến trúc; luồng ghi chịu cỡ chữ 200% và trình đọc màn hình; lưu thời gian UTC, hiển thị theo múi giờ máy.

## Technical Decisions

- **Tiền**: số nguyên có dấu theo đơn vị nhỏ nhất + mã ISO 4217; số chữ số lẻ là thuộc tính tiền tệ (VND 0, USD/EUR 2). Không có `double` ở bất cứ đâu trong domain (có kiểm bằng lint/test). Tỷ giá là chuỗi thập phân, chỉ hai tên trường: `fx_to_main` (đơn vị lớn Tiền chính cho 1 đơn vị lớn tiền tệ Giao dịch) và `to_fx_to_main` (phía đích Chuyển khoản khác tiền tệ, kèm `to_amount`). Quy đổi chỉ qua một hàm trong `domain/money/`, chỉnh số mũ theo số chữ số lẻ, làm tròn half-even tự viết (không dùng `Decimal.round`). Giao diện đa tiền tệ làm ở Epic 7.
- **Ngày**: `occurred_on` (`YYYY-MM-DD`) là nguồn sự thật của ngày lịch; `occurred_at` (UTC) chỉ để sắp xếp, không bao giờ dùng suy ra `occurred_on` (trừ lúc tạo bằng "bây giờ"). Mọi gom theo ngày/tuần/Kỳ trong `domain/period/` chỉ dùng `occurred_on`; Kỳ bắt đầu theo ngày 1–28 của Hộ, đầu tuần mặc định Thứ Hai.
- **Giao dịch** (freezed, sealed): `kind ∈ income | expense | transfer`; hai phía dùng `AccountRef = Owned(accountId) | PrivateFundOf(membershipId)`; không có trường Quỹ; Chuyển khoản không có `category_id`; `origin` (thường, điều chỉnh, phí, định kỳ, sao chép, nhập) và `fee_of` là trường, không phải `kind`; Tag là mảng chuỗi. Tài khoản tiền có `visibility: shared | private(membershipId)`. Quỹ chung là Tài khoản tiền loại Quỹ.
- **Hiện/ẩn và số dư**: mọi câu hỏi "Giao dịch có hiện không, góp gì vào số dư" đi qua đúng một cặp hàm thuần `ledgerVisibility` / `balanceContribution` (gồm tài khoản đã xoá, phí, số âm, thẻ ghi nợ). Số dư, tổng, báo cáo là hàm thuần trong `domain/`, nhận danh sách entity; không lưu bảng tổng hợp; cài đặt lúc tính không bao giờ ghi vào Giao dịch.
- **ID**: UUID v7 do app sinh (dùng helper có sẵn từ Story 1.1), liên kết bằng chuỗi. UUID v5 chỉ cho bản ghi đi kèm `(primary_id, vai_trò)`: khoản phí, mục Lịch sử sửa với vai trò `history:{write_id}`.
- **`LedgerWriter`** (port ở `domain/ledger/`, adapter ở `data/firestore/ledger_writer/`) là nơi duy nhất dựng DTO cho collection sổ; mỗi collection một DTO, giữ trường lạ khi ghi trả. Nó chọn vùng (sổ chung hoặc `households/{hid}/private/{membership_id}/…`) và đặt bí danh `pf:{membership_id}` cho mọi collection, kể cả `before/after` của Lịch sử sửa; màn hình không tự ghép đường dẫn. Bản ghi đi kèm (phí, Lịch sử sửa) ghi cùng batch với bản ghi chính. Thiết kế phải chừa được đổi vùng (`move_out`/`move_in`) cho Epic 6.
- **Giao thức ghi**: mọi document mang `write_op ∈ {create, update, delete, restore, repin, move_out, move_in}`, `edited_at` (giờ máy), `updated_by`, `schema_version`, `write_id` (UUID v7 của batch, giống nhau trong batch), `server_updated_at = serverTimestamp()`. Rules kiểm: `server_updated_at == request.time`; `create` chỉ khi chưa có (trùng ID xác định → `LedgerWriter` coi là thành công), thao tác khác chỉ khi đã có; `id`, `created_by`, `created_at`, `kind` bất biến; `schema_version` không lùi và ≥ `config/app.min_write_schema`; `update` chỉ khi `edited_at` mới hơn và ≤ `request.time` + 5 phút; gửi lại cùng `write_id` + `edited_at` được nhận; chỉ xoá mềm; document đã xoá chỉ nhận `restore` trong 30 ngày (ngoại lệ `accounts`: không giới hạn). Chia batch theo ≤ 20 lần `get`/`exists`, không tách bản ghi chính khỏi bản đi kèm. Không dùng `updated_at`. Schema chỉ thêm trường.
- **Vùng riêng**: chỉ người giữ membership `active` đọc/ghi, Chủ hộ không ngoại lệ; Rules từ chối tham chiếu Tài khoản tiền ở sổ chung không phải ID trong `accounts` hoặc `pf:{…}`; Thu/Chi ở sổ chung không bao giờ mang `pf:`. Khi đọc, chỉ adapter gộp sổ chung với vùng riêng của mình và đổi `PrivateFundOf(của mình)` thành `Owned`.
- **Outbox** (theo Hộ, ngoài cache Firestore): giữ mỗi batch tới khi xác nhận. Firestore SDK là bên gửi/gửi lại; outbox chỉ gửi lại khi cache bị dọn hoặc web không có persistence, với nguyên ID, `write_id`, `edited_at`. Xác nhận bằng `commit()` thành công, hoặc sau khi mở lại app (hết ghi chờ + snapshot máy chủ) tìm thấy dấu của batch; không có dấu → bị từ chối, không gửi lại. Phân loại từ chối theo thứ tự: mất quyền → schema cũ → đã bị xoá → lệch giờ → bản sửa cũ hơn (ghi `rejected_version`) → không rõ. Giữ biên nhận 30 ngày để phát hiện bản đã nhận nhưng bị ghi đè. Outbox cấp số thay đổi chờ và tuổi thay đổi cũ nhất cho giao diện.
- **Đồng bộ**: listener delta lọc `server_updated_at ≥ mốc`, khử trùng `(id, server_updated_at)`, chỉ đẩy mốc từ snapshot `!isFromCache && !hasPendingWrites`, mốc về 0 khi cache bị dọn, đối soát định kỳ theo collection. Cache persistent không giới hạn kích thước. Mỗi Hộ đúng một `LedgerStore`, nhận cả bản lạc quan; màn hình chỉ đọc từ store, không tự query. Tác vụ nền chỉ chạy sau snapshot máy chủ, dưới một khoá mỗi máy (Web Locks trên web). Không dùng `limit` trên truy vấn sổ.
- **Kiểm thử**: cùng bộ contract test cho `LedgerWriter` và repository trên `memory/` và Firestore Emulator (bắt buộc: "ghi offline → hiện ngay ở Sổ", tắt app giữa chừng không sinh ghi trùng); mỗi rule có test Rules trên Emulator; golden test cho `amount-input` và bàn phím.
- **Riêng tư log**: Analytics, log, báo lỗi không chứa số tiền, ghi chú, tên Tài khoản tiền/Danh mục/Quỹ.

## UX & Interaction Patterns

- **S11 form ghi**: compact/medium toàn màn có thanh Lưu dính đáy, không bottom-nav; expanded là `record-form-panel`. Thứ tự trường Thu/Chi: số tiền → Danh mục → Tài khoản tiền → Ngày giờ → Ghi chú (+ Tag) → trường điều kiện; Chuyển khoản: số tiền → Nguồn → ⇄ → Đích → Ngày giờ → Ghi chú → Phí. Nhãn cố định, tiêu điểm theo đúng thứ tự. Đổi loại giữ số tiền, ngày, ghi chú. Nút "Lưu · 392.000 ₫". Bỏ giữa chừng → "Bỏ Giao dịch này?". Bản nháp sống qua khoá app/tải lại/Android dừng app.
- **Ô số tiền**: bàn phím riêng có `+ − × ÷`, `000`, xoá; hiện biểu thức và dòng "= 392.000 ₫"; `−` ở đầu cho số âm; mỗi phím có nhãn đọc.
- **Hiển thị số tiền**: chữ số bằng chiều rộng; Thu `+` màu income-text, Chi `−` (U+2212) màu expense-text, mọi số âm có `−`; Chuyển khoản không dấu, "Nguồn → Đích"; không viết tắt số tiền; nhãn đọc dựng từ giá trị ("Chi 392.000 đồng").
- **Chờ đồng bộ**: `pending-pill` (chữ + biểu tượng tĩnh) chỉ trên máy người ghi, biến mất không hoạt ảnh; Home "N Giao dịch chờ đồng bộ", sidebar "N thay đổi chờ đồng bộ", ẩn khi 0, không bao giờ nói "đã cập nhật tất cả". Offline: `offline-banner` trung tính, nút Lưu vẫn bật; snackbar "Đã lưu trên máy này. Sẽ đồng bộ khi có mạng." Safari iPhone có thay đổi chờ ≥ 24 giờ → banner cảnh báo ở mọi màn.
- **Xung đột/từ chối**: dòng "Bản sửa của bạn không được giữ — xem Lịch sử sửa", Home "N thay đổi cần xem lại"; không hộp thoại chặn. Đăng xuất khi còn thay đổi chờ → S36.
- **Sổ Ngày (S13)**: `day-group-header` + `transaction-row` ba dòng, tổng Kỳ hiện tại bằng Tiền chính, skeleton khi tải lần đầu; expanded là `book-table` (S14). Không kéo để làm mới, không vuốt để xoá.
- Mọi màn làm luôn bố cục compact và expanded; chuỗi chỉ qua ARB `vi`/`en`.

## Cross-Story Dependencies

- 3.1 → 3.2 → 3.3/3.3b là lõi; mọi story ghi (3.4–3.16) phụ thuộc chúng. 3.7 cần trước 3.8/3.9/3.13/3.14; 3.12 dựa vào phân loại từ chối của 3.3b. Đếm chờ đồng bộ của Epic 1/2 chuyển sang đọc từ outbox (3.3b).
- Dựa vào Epic 1/2: helper UUID, `Result<T, Failure>`, `memberships`/`members` và Vai trò, Rules "là Thành viên", cài đặt Hộ (`settings/{period|display|currency}`).
- Để lại cho sau: lọc nhiều điều kiện, cách xem Tuần/Tháng/Lịch và công tắc loại Giao dịch điều chỉnh khỏi báo cáo (Epic 4); "Xuất ra file" outbox khi rời Hộ (Epic 5); giao diện Quỹ riêng, `PinIncomingPrivateTransfers`, `repin`, đổi vùng (Epic 6); loại tài khoản khác, đa tiền tệ, Chuyển khoản tính như Chi (Epic 7); đặt lại gợi ý ghi chú (Epic 13); bước PIN của UJ-2 trên web (Epic 12).
