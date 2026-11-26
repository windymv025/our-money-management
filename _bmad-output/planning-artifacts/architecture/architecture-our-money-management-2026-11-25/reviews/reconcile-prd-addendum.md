# Đối chiếu Architecture Spine với PRD và addendum

- **Spine:** `../ARCHITECTURE-SPINE.md` (bản 26/11/2026)
- **Nguồn:** `prds/prd-our-money-management-2026-11-24/prd.md`, `addendum.md`
- **Ngày review:** 26/11/2026
- **Phạm vi:** chỉ các điểm cần quyết định ở tầng kiến trúc (bất biến giữ các tính năng làm riêng không lệch nhau). Chi tiết thường của tính năng thuộc story nên không nêu.

## Tóm tắt

| Mức | Số lượng |
| --- | --- |
| High | 5 |
| Medium | 17 |
| Low | 17 |
| **Tổng** | **39** |

Ba nhóm:
- **A. Mâu thuẫn** giữa spine và PRD/addendum (5).
- **B. Thiếu quyết định:** spine chưa quyết, chưa hoãn (Deferred) và chưa ghi là câu hỏi mở (24).
- **C. Spine ghi đè nguồn mà không nói ra:** chủ sản phẩm cần sửa PRD/addendum cho khớp (10).

---

## A. Mâu thuẫn spine ↔ PRD/addendum

### A-01 — Quy tắc "bản sửa muộn hơn thắng" khác nhau · **High**
- **Nguồn:** FR-15 (gạch 1, 2), UJ-2 ngoại lệ, §13 FR-15.
- **Vấn đề:** FR-15 giữ bản có **thời điểm sửa trên thiết bị** muộn hơn (giới hạn bởi giờ máy chủ lúc nhận nếu đồng hồ chạy nhanh). AD-12 ghi "Bản ghi cuối thắng theo từng document", tức là Firestore giữ bản **tới máy chủ sau cùng**. Hai máy cùng sửa offline: máy sửa sau nhưng đồng bộ trước sẽ thua, trái FR-15. Spine cũng không nói giờ trên thiết bị được so ở đâu, và lần ghi thua có còn vào Lịch sử sửa không.
- **Đề xuất:** AD-12 chốt một trong hai cách: (a) Rules từ chối lần ghi có `updated_at` (giờ thiết bị, kẹp bởi `request.time`) cũ hơn bản đang lưu, và mục Lịch sử sửa của lần thua vẫn được ghi; hoặc (b) sửa FR-15 thành "bản tới máy chủ sau cùng thắng".

### A-02 — Tạo Hộ cần tạo `members`, mà `members` chỉ Command được tạo · **High**
- **Nguồn:** FR-3, UJ-1; AD-6 ("`members` chỉ được tạo bởi Command"), AD-5 (danh sách Command không có tạo Hộ). Cũng áp cho FR-49 (P2, khôi phục vào Hộ mới).
- **Vấn đề:** Tạo Hộ phải tạo `members/{uid}` cho Chủ hộ. Theo AD-6, việc này phải qua một Command, nhưng AD-5 không có Command tạo Hộ và AD-5 cũng nói "mọi ghi khác ghi thẳng Firestore". Story đầu tiên (UJ-1) sẽ không biết chọn cách nào.
- **Đề xuất:** thêm `createHousehold` (và `restoreHousehold` cho P2) vào danh sách Command ở AD-5. Hoặc ghi ngoại lệ ở AD-6: được tự tạo `members/{auth.uid}` với Vai trò owner trong cùng batch tạo `households` có `owner_uid == auth.uid`.

### A-03 — "Chỉ sinh tới hôm nay" khác chế độ "hiện từ ngày đầu Kỳ" · **Medium**
- **Nguồn:** FR-17 gạch 1 (`display_mode = from_period_start`: lần lặp hiện trước như Giao dịch tương lai, tính vào Số dư và báo cáo theo ngày của nó); addendum §11.
- **Vấn đề:** AD-13 chỉ sinh lần lặp "tới hôm nay". Lần lặp hiện từ đầu Kỳ thì phải sinh trước ngày của nó, hoặc phải là bản ảo được tính từ quy tắc. Spine không nói hàm báo cáo/Số dư có cộng bản ảo hay không. Mỗi tính năng sẽ tự đoán một kiểu.
- **Đề xuất:** AD-13 ghi rõ: với `from_period_start`, lần lặp được sinh khi tới đầu Kỳ chứa ngày lặp (vẫn dùng ID UUID v5, `occurred_on` = ngày lặp). Hàm thuần ở AD-2 không bao giờ cộng bản ảo.

### A-04 — Chống nhập trùng cần ID xác định, nhưng AD-7 chỉ có một ngoại lệ · **Medium**
- **Nguồn:** FR-30 ("nhập lại cùng một file không tạo Giao dịch trùng"), FR-57 ("chống nhập trùng như FR-30").
- **Vấn đề:** AD-7 ghi recurring là "ngoại lệ duy nhất" của UUID v7. Muốn nhập lại không trùng thì cần ID xác định (ví dụ UUID v5 của dấu vân tay dòng) hoặc một bảng dấu vân tay đã nhập. Spine không có cách nào trong hai cách này.
- **Đề xuất:** AD-7 thêm ngoại lệ thứ hai: Giao dịch nhập từ file có ID = UUID v5 của `(hid, dấu vân tay dòng chuẩn hoá)`. Hoặc nói rõ chống trùng dùng trường `import_fingerprint` và không đổi AD-7.

### A-05 — Quyền chủ Quỹ trên Chuyển khoản người khác chuyển vào · **Medium**
- **Nguồn:** FR-13 ("Chủ Quỹ ghi, sửa, xoá **mọi** Giao dịch có Quỹ riêng của mình"), Q15.
- **Vấn đề:** Rules ở AD-3 chỉ cho **người tạo** sửa/xoá Chuyển khoản có `to_account_id = pf:{khác}`. Chủ Quỹ nhận không được sửa hay xoá Chuyển khoản vào Quỹ của mình, trái FR-13. Chủ Quỹ chỉ đổi được `transfer_side`.
- **Đề xuất:** AD-3 (Rules) ghi rõ: Chuyển khoản vào `pf:{uid}` sửa/xoá được bởi người tạo **và** bởi `uid`. Nếu không muốn vậy thì sửa FR-13.

---

## B. Thiếu quyết định ở tầng kiến trúc

### B-01 — Không có Command xoá Hộ · **High**
- **Nguồn:** FR-31 ("Chủ hộ có thể xoá cả Hộ"), CR-3 (P1), FR-6 ("nếu Hộ chỉ còn 1 người, rời Hộ đồng nghĩa với xoá Hộ").
- **Vấn đề:** AD-12 nói xoá cứng chỉ chạy trong Command. AD-5 chỉ có `deleteAccount`, Command này lo trường hợp người xoá là Thành viên duy nhất, nhưng không lo trường hợp Chủ hộ xoá một Hộ còn Thành viên khác, cũng không lo rời Hộ khi chỉ còn một người. Chưa chốt phạm vi xoá (mọi collection con, vùng riêng của mọi người, Storage, Lời mời) và chưa chốt những máy khác của Hộ phát hiện Hộ đã bị xoá thế nào.
- **Đề xuất:** thêm `deleteHousehold` vào AD-5, xoá cứng mọi đường dẫn `households/{hid}/**` và ảnh trên Storage. AD-16 áp cùng hạn ≤ 14 ngày cho bản sao lưu.

### B-02 — Sổ ghi bằng chứng đồng ý (CR-1, CR-8, CR-9/FR-42) · **High**
- **Nguồn:** CR-1 (P1: lưu ai, lúc nào, phiên bản điều khoản; rút lại = xoá tài khoản), CR-8/FR-47 (P2), FR-42/CR-9 (P3); addendum §3 "Cần lưu … bằng chứng đồng ý (CR-1, CR-8)".
- **Vấn đề:** Cây đường dẫn Firestore không có chỗ lưu bằng chứng đồng ý. Spine chưa chốt ai ghi (app hay Command), dùng giờ nào (giờ máy chủ), có bất biến không (chỉ tạo, không sửa), và quan trọng nhất là **bằng chứng còn giữ sau khi xoá tài khoản không**. Nếu giữ thì trái "xoá thật" ở AD-16. Nếu không giữ thì mất bằng chứng pháp lý.
- **Đề xuất:** thêm một AD (hoặc thêm vào AD-16): `consents/{id}` ở cấp gốc, chỉ được tạo, giờ do máy chủ đặt, gồm `uid`, `kind` (`data_processing` | `child_guardian` | `ai`), `terms_version`, `locale`. Ghi rõ thời hạn giữ sau khi xoá tài khoản và cách giả danh hoá.

### B-03 — Sửa Thu/Chi làm nó chuyển giữa sổ chung và vùng riêng · **High**
- **Nguồn:** FR-14 (sửa Tài khoản tiền), FR-52 (sửa hàng loạt đổi Tài khoản tiền, kể cả Quỹ riêng của chính mình), FR-15, FR-13.
- **Vấn đề:** Đổi Tài khoản tiền của một Thu/Chi từ tài khoản chung sang Quỹ riêng của mình (hoặc ngược lại) chuyển document sang vùng khác. AD-3, AD-8 và AD-12 chưa chốt các điểm sau:
  - giữ ID hay sinh ID mới;
  - document ở vùng cũ bị xoá mềm hay xoá cứng (listener delta của người khác phải thấy nó biến mất);
  - Lịch sử sửa nằm ở đâu: bản trước có ở sổ chung nhưng bản sau thì không được lộ;
  - khoản phí `fee_of` và ảnh trên Storage đi theo thế nào.

  Nếu không chốt, tính năng sửa đơn và sửa hàng loạt sẽ làm mỗi chỗ một kiểu và có thể lộ dữ liệu Quỹ riêng.
- **Đề xuất:** AD-3 thêm quy tắc "đổi vùng": giữ ID, xoá mềm ở vùng cũ với nội dung bị xoá trắng (chỉ giữ `deleted_at`), ghi bản mới ở vùng mới, Lịch sử sửa chỉ ghi ở vùng riêng, tất cả trong một batch.

### B-04 — Chuyển khoản vào Quỹ riêng của người khác: tiền tệ, đích, thời điểm ghim · **Medium**
- **Nguồn:** FR-13 (Quỹ nhận mặc định), FR-11 (Chuyển khoản khác tiền tệ lưu `to_amount`), FR-6 (Quỹ riêng của người đã rời Hộ không nhận được Giao dịch mới).
- **Vấn đề:**
  - Người gửi không thấy tiền tệ của Quỹ nhận mặc định, nên không tính được `to_amount` và tỷ giá.
  - Không có dữ liệu đọc chung cho biết một Thành viên có Quỹ riêng hay không. Không có thông tin này thì giao diện không biết có nên hiện đích "Quỹ riêng của <tên>".
  - Rules chưa từ chối `pf:{uid}` khi `uid` không còn là Thành viên.
  - AD-3 ghim vào "Quỹ nhận mặc định **của lúc đó**", tức lúc máy chủ Quỹ thấy Chuyển khoản, không phải lúc chuyển. Nhiều máy của chủ Quỹ có thể ghim khác nhau nếu `transfer_sides` không phải chỉ-tạo.
- **Đề xuất:** AD-3 chốt bốn điểm:
  - Quỹ nhận mặc định phải dùng Tiền chính, hoặc chủ Quỹ tính lại `to_amount` riêng trong `transfer_side`;
  - thêm `members.accepts_private_transfers` (cờ đọc chung);
  - Rules kiểm tra `pf:{uid}` phải là Thành viên;
  - `transfer_sides/{txId}` là chỉ-tạo.

### B-05 — Phí và Chuyển khoản giữa hai Quỹ riêng của cùng một người · **Medium**
- **Nguồn:** FR-14 (phí là Chi của nguồn), FR-13 (người khác chỉ thấy Chuyển khoản vào/ra Quỹ riêng), addendum §11 (`fee_amount` trên Chuyển khoản).
- **Vấn đề:**
  - Nếu Chuyển khoản ra từ Quỹ riêng mang `fee_amount` trên document ở sổ chung, số tiền một khoản Chi trong Quỹ riêng sẽ lộ. AD-8 không cấm điều này.
  - Chuyển khoản giữa hai Quỹ riêng của cùng một người có cả hai phía là `pf:{uid}`, nhưng `transfer_sides` chỉ giữ "Quỹ riêng thật" của **một** phía. Spine cũng không nói Chuyển khoản này có hiện với người khác không. Nó không đổi Số dư nào người khác thấy, nên có lẽ không nên hiện.
- **Đề xuất:** AD-8 hoặc AD-3 chốt ba điểm:
  - document ở sổ chung không có trường phí khi nguồn là `pf:`;
  - Chuyển khoản giữa hai Quỹ riêng của cùng một người nằm hẳn trong vùng riêng;
  - `transfer_side` có `from_fund_id` và `to_fund_id`.

### B-06 — Theo dõi thay đổi chưa đồng bộ và xoá cache trên máy · **Medium**
- **Nguồn:** FR-1 (đăng xuất: đếm số Giao dịch chưa đồng bộ, không bao giờ âm thầm xoá), FR-2 (quên PIN: giữ dữ liệu), FR-20 (dấu chờ đồng bộ), NFR-1, addendum §10 (Safari xoá IndexedDB sau 7 ngày, cần cảnh báo khi còn Giao dịch chưa đồng bộ lâu), AD-19 (ảnh `pending_upload`).
- **Vấn đề:** Spine chỉ hoãn "làm sạch cache khi bị xoá khỏi Hộ". Spine chưa có service đếm và tính tuổi các lần ghi đang chờ cho nhiều Hộ, chưa nói cách xoá cache khi đăng xuất (Firestore chỉ xoá được toàn bộ cache), chưa nói ảnh chờ tải lên được giữ ở đâu cho bền (IndexedDB trên web cũng bị Safari xoá). Cũng chưa có quy tắc cho luồng làm quen và cảnh báo "Thêm vào màn hình chính".
- **Đề xuất:** thêm vào AD-18 hoặc một AD mới về `sync`: một `PendingWritesService` (đếm, tính tuổi lần ghi cũ nhất, theo Hộ) dùng chung cho FR-1, FR-20 và cảnh báo trên Safari. Đăng xuất chỉ chạy `clearPersistence` khi số lần ghi đang chờ bằng 0.

### B-07 — Phạm vi `deleteAccount` · **Medium**
- **Nguồn:** FR-31 (xoá thật dữ liệu cá nhân; Quỹ riêng xử lý như rời Hộ; Người tạo thành "Thành viên cũ"; tự chuyển quyền Chủ hộ; Gói về Miễn phí), CR-10, AD-16 ("xoá dữ liệu sống ngay").
- **Vấn đề:** Spine chưa chốt những gì `deleteAccount` xoá cứng và những gì giữ lại:
  - vùng `private/{uid}` của mọi Hộ: không ai đọc được nữa, giữ lại là giữ dữ liệu cá nhân vô thời hạn;
  - ảnh trên Storage trong vùng riêng;
  - `users/{uid}`, `devices` và token;
  - `members/{uid}`;
  - Lời mời người đó đã tạo;
  - tài khoản Firebase Auth.

  Màn xác nhận xoá phải nêu dữ liệu nào được giữ lại, nên danh sách này cần nằm trong hợp đồng.
- **Đề xuất:** AD-16 thêm bảng "xoá / giữ / giả danh hoá" cho `deleteAccount`. Gợi ý: xoá cứng vùng riêng và ảnh trong đó; giữ các Chuyển khoản `pf:` ở sổ chung.

### B-08 — Danh bạ Thành viên cũ và bất biến "một Chủ hộ" · **Medium**
- **Nguồn:** FR-6 (Giao dịch của người đã rời Hộ vẫn hiện tên Người tạo), FR-31 (người đã xoá tài khoản hiện "Thành viên cũ"), FR-31 và FR-34 ("Người ghi vào Hộ sớm nhất" được chọn làm Chủ hộ hoặc giữ quyền ghi), FR-47 (Thành viên trẻ em không làm Chủ hộ); addendum §3 `members.joined_at`.
- **Vấn đề:**
  - Spine không nói `members/{uid}` bị xoá hay chỉ được đánh dấu `left_at` khi người đó rời Hộ. Nếu xoá thì không còn tên để hiện.
  - Cây đường dẫn không có `joined_at`, `display_name` hay `left_at`.
  - AD-6 và AD-12 không có bất biến "đúng một Chủ hộ, khớp với `owner_uid`, không phải trẻ em" khi chuyển quyền Chủ hộ.
- **Đề xuất:** AD-6 thêm: `members` giữ lại khi rời Hộ (`left_at`, `display_name` chụp lúc đó); thêm `joined_at`; Rules kiểm tra bất biến về Chủ hộ khi chuyển quyền.

### B-09 — Dọn bản đã xoá mềm (khôi phục được trong 30 ngày) · **Medium**
- **Nguồn:** FR-14 (khôi phục được trong 30 ngày), FR-7 (Tài khoản tiền khôi phục không giới hạn thời gian), AD-12 (chỉ Command được xoá cứng).
- **Vấn đề:** Spine không có Command theo lịch để xoá cứng bản đã quá 30 ngày, cũng không nói rõ là giữ tombstone mãi mãi. Hai lựa chọn ảnh hưởng tới dung lượng cache, chi phí đọc khi cài máy mới, và lời hứa về xoá dữ liệu trong chính sách bảo mật.
- **Đề xuất:** AD-12 chốt: hoặc có Command theo lịch `purgeDeleted` cho Giao dịch quá 30 ngày (Tài khoản tiền thì không), hoặc giữ tombstone mãi mãi và sửa FR-14.

### B-10 — Nguồn tỷ giá tự động · **Medium**
- **Nguồn:** FR-11 (`[ASSUMPTION: nguồn tỷ giá do kiến trúc chọn]`, P1).
- **Vấn đề:** Spine không chọn nguồn tỷ giá và không nói app gọi thẳng nguồn đó (CORS trên web, khoá API trong app trái "Không secret trong app") hay đi qua một Command. Mục này cũng không có trong Deferred.
- **Đề xuất:** thêm vào Deferred (chọn trong story FR-11, với ràng buộc: không cần khoá API, hoặc đi qua Command `fetchExchangeRates`), hoặc thêm vào danh sách Command ở AD-5.

### B-11 — Ghi trường hệ thống bị lẫn với quy tắc "ghi cả phiên bản và Lịch sử sửa" · **Medium**
- **Nguồn:** AD-12 (mỗi lần sửa ghi cả phiên bản mới kèm Lịch sử sửa, bản ghi cuối thắng), AD-19 (service tải ảnh lên đổi `pending_upload`), FR-15.
- **Vấn đề:** Service tải ảnh lên (hoặc bất kỳ cập nhật hệ thống nào) mà ghi cả document từ bản cũ trong cache sẽ ghi đè bản sửa mới của Thành viên khác, và còn tạo ra mục Lịch sử sửa giả.
- **Đề xuất:** AD-12 thêm ngoại lệ: cập nhật trường hệ thống (`attachments[].status`) dùng `update` từng trường, không tạo mục Lịch sử sửa và không tính là "sửa".

### B-12 — Thông báo đẩy từ máy chủ tính theo người xem (FR-28, FR-29, P2) · **Medium**
- **Nguồn:** FR-28 (nhắc trước ngày đến hạn của Giao dịch định kỳ), FR-29 (cảnh báo Ngân sách 80%/100% "theo quyền xem của người nhận").
- **Vấn đề:** Người dùng web (iPhone) chỉ nhận được thông báo khi máy chủ gửi. Máy chủ muốn gửi thì phải tính lần lặp sắp tới và thực chi theo từng người xem, nhưng việc tính này trái AD-2 (báo cáo chỉ là hàm Dart thuần trên máy) và AD-5 (không có nghiệp vụ trong hàm chạy theo lịch). Spine không chốt, cũng không đưa vào Deferred.
- **Đề xuất:** thêm vào Deferred với ràng buộc: P2 chỉ có thông báo cục bộ trên Android, còn bản web chỉ nhận nhắc chung không có số tiền; hoặc ghi rõ hàm thuần dùng chung phải được port sang TypeScript.

### B-13 — Lời mời: hạn dùng, thu hồi, tra mã, đếm chỗ · **Medium**
- **Nguồn:** FR-4 (hết hạn sau 7 ngày, thu hồi được, từ P3 Lời mời đang chờ chiếm chỗ), FR-47 (Lời mời cho trẻ em chỉ dùng được sau khi Chủ hộ xác nhận), addendum §3 ("cần đếm được chỗ đang giữ ở máy chủ").
- **Vấn đề:** Spine chỉ có `invites/{id}` và `redeemInvite`. Còn thiếu:
  - `expires_at` được so với giờ máy chủ trong `redeemInvite`;
  - cách tra mã khi người được mời chưa đọc được Hộ (cần index cấp gốc hoặc collection group);
  - ai tạo hoặc thu hồi Lời mời (app hay Command);
  - từ P3: Lời mời đã hết hạn mà chưa được dọn có còn bị tính là chiếm chỗ không.
- **Đề xuất:** AD-5 hoặc AD-6 chốt: `invite_codes/{code}` ở cấp gốc chỉ Command đọc; `redeemInvite` kiểm tra `expires_at`, `revoked_at` và cờ đồng ý cho trẻ em; khi đếm chỗ chỉ tính Lời mời có `expires_at > now`.

### B-14 — Thực thi giới hạn Gói ở P3 khác cách app ghi offline và tải ảnh thẳng · **Medium**
- **Nguồn:** addendum §4 ("Giới hạn và quyền lợi Gói (FR-4, FR-13, FR-19, FR-33, FR-34) phải được thực thi ở máy chủ"), FR-19 (dung lượng ảnh), FR-13 (giới hạn Quỹ chung, Quỹ chỉ đọc vẫn rút được tiền ra).
- **Vấn đề:** AD-5 nói "từ P3 mọi thao tác bị giới hạn bởi Gói" đi qua Command. Nhưng:
  - ảnh được tải thẳng lên Storage (AD-19), và Storage Rules không đếm được dung lượng đã dùng;
  - tạo Quỹ chung đang ghi thẳng offline ở P1, sang P3 sẽ thành cần mạng;
  - quy tắc "Quỹ chỉ đọc: chặn Thu/Chi và Chuyển khoản vào nhưng vẫn cho rút ra" là nghiệp vụ, nhưng chỉ Rules mới chặn được.

  Deferred chỉ ghi "Quyết trước epic P3". Nếu không chốt hướng từ bây giờ, code P1 sẽ phải viết lại.
- **Đề xuất:** Deferred ghi thêm ràng buộc cho P1: các thao tác sẽ bị giới hạn (tạo Lời mời, tạo Quỹ chung, đổi Vai trò, tải ảnh) đi qua một port riêng ở `domain/`, để sau này đổi adapter sang Command mà không phải sửa use case. AD-6 ghi rõ Rules được đọc cờ `read_only_reason` và `write_locked`.

### B-15 — Thành viên trẻ em (FR-47, CR-8, P2) · **Medium**
- **Nguồn:** FR-47 (chỉ Chủ hộ sửa dấu; bằng chứng đồng ý; nhắc rà soát Hộ tạo ở P1; không làm Chủ hộ, không dùng Trợ lý AI, không thấy quảng cáo), FR-31 (không bao giờ được chọn làm Chủ hộ), addendum §3 (`is_child` kèm tham chiếu bằng chứng đồng ý).
- **Vấn đề:** Spine chỉ có `is_child` trong `members`. Spine chưa nói:
  - Rules chỉ cho Chủ hộ ghi `is_child`;
  - `members` có tham chiếu tới bằng chứng đồng ý (xem B-02);
  - chuyển quyền Chủ hộ phải từ chối trẻ em;
  - các Command của P3 (AI, quảng cáo) phải đọc `is_child`.
- **Đề xuất:** AD-6 thêm `is_child` và `child_consent_id` vào danh sách bất biến được Rules kiểm tra. Đặt AD-5 và AD-6 tham chiếu tới B-02.

### B-16 — Khoá của Ngân sách khi đổi ngày bắt đầu Kỳ · **Low**
- **Nguồn:** FR-23 (đổi ngày bắt đầu Kỳ: Ngân sách giữ hạn mức đã đặt của mỗi Kỳ, chỉ đổi ranh giới), FR-26 (Ngân sách sao từ Kỳ trước).
- **Vấn đề:** Spine không nói `budgets` được khoá theo gì. Nếu khoá theo ngày bắt đầu Kỳ thì đổi ngày bắt đầu sẽ làm mất liên kết giữa Ngân sách và Kỳ.
- **Đề xuất:** AD-9 hoặc AD-11 ghi rõ: Ngân sách khoá theo `period_key = YYYY-MM` của tháng chứa ngày bắt đầu Kỳ, không theo ngày.

### B-17 — `created_by` bất biến · **Low**
- **Nguồn:** FR-14 (lưu Người tạo và người sửa cuối), FR-24 (báo cáo theo Người tạo), Q15 (người tạo sửa được Chuyển khoản vào Quỹ riêng của người khác).
- **Vấn đề:** AD-12 chỉ nêu `updated_by`. Quy tắc Rules ở AD-3 lại dựa vào "người tạo".
- **Đề xuất:** AD-12 thêm `created_by` (bằng `auth.uid` khi tạo, không sửa được) vào danh sách trường bắt buộc.

### B-18 — Cách tìm các Hộ của một Người dùng · **Low**
- **Nguồn:** FR-3 (thuộc nhiều Hộ, chuyển qua lại giữa các Hộ).
- **Vấn đề:** Cây đường dẫn không có chỉ mục Hộ theo Người dùng, nên không rõ dùng collection group trên `members` hay `users/{uid}/memberships`.
- **Đề xuất:** thêm vào cây đường dẫn ở Structural Seed. `redeemInvite`, `createHousehold` và các Command xoá cập nhật chỉ mục này.

### B-19 — Nhật ký thao tác quản trị (CR-5, P2) · **Low**
- **Nguồn:** CR-5.
- **Vấn đề:** Spine không nhắc tới CR-5 và cũng không hoãn nó.
- **Đề xuất:** thêm vào Deferred: bật Cloud Audit Logs (Data Access) cho Firestore và Storage ở prod; mọi thao tác quản trị đi qua script hoặc Command có ghi log.

### B-20 — Sao lưu và xoá ảnh · **Low**
- **Nguồn:** NFR-9 (dữ liệu được sao lưu), FR-31 (xoá thật dữ liệu), AD-16 (chỉ nói về sao lưu Firestore).
- **Vấn đề:** Ảnh trên Cloud Storage không có trong chính sách sao lưu, và không có hạn xoá khỏi bản sao lưu/soft-delete ≤ 14 ngày.
- **Đề xuất:** AD-16 thêm chính sách cho Storage: bật soft-delete hoặc versioning ≤ 14 ngày, khớp với Firestore.

### B-21 — Lưu `note_suggestions` trái AD-11 · **Low**
- **Nguồn:** FR-16 (gợi ý lấy từ ghi chú của Giao dịch người đó được xem trong Hộ), FR-6 (người đã rời Hộ không còn đọc dữ liệu Hộ).
- **Vấn đề:** `users/{uid}/note_suggestions` là giá trị suy ra được lưu, trái AD-11. Gợi ý cũng không gắn với Hộ nào, nên người đã rời Hộ vẫn giữ ghi chú của Hộ đó.
- **Đề xuất:** AD-11 ghi rõ: gợi ý được tính từ cache, chỉ lưu danh sách "đã đặt lại" và mốc đặt lại. Hoặc khoá gợi ý theo `hid` và xoá khi người đó rời Hộ.

### B-22 — Rules kiểm tra `write_locked` · **Low**
- **Nguồn:** FR-5 (Người ghi tạm khoá không ghi được), FR-34.
- **Vấn đề:** AD-6 chỉ nói kiểm tra "Vai trò", không nói kiểm tra `write_locked`.
- **Đề xuất:** AD-6 thêm: quyền ghi = Vai trò ∈ {owner, editor} ∧ ¬`write_locked`.

### B-23 — `occurred_on` của Giao dịch không do người ghi tay · **Low**
- **Nguồn:** FR-17 (lần lặp có "ngày giờ đúng của lần lặp"), FR-30, FR-57 (ngày theo file), FR-37 (giờ Việt Nam).
- **Vấn đề:** AD-9 định nghĩa `occurred_on` theo giờ máy người ghi lúc ghi, nên không áp được cho Giao dịch được sinh, được nhập hay do AI tạo.
- **Đề xuất:** AD-9 thêm: với Giao dịch sinh từ quy tắc, nhập từ file hoặc do AI đề xuất, `occurred_on` lấy từ nguồn (ngày lặp, ô ngày trong file, giờ Việt Nam).

### B-24 — Cách dùng `schema_version` trong file JSON khi khôi phục · **Low**
- **Nguồn:** addendum §5 ("dùng `schema_version` thế nào để khôi phục được qua các phiên bản?"), FR-49.
- **Vấn đề:** AD-15 chỉ nói file JSON có `schema_version`, không nói cách khôi phục từ file của phiên bản cũ.
- **Đề xuất:** AD-15 thêm: app đọc được mọi `schema_version` ≤ bản hiện tại qua chuỗi hàm nâng cấp trong `domain/import_export`.

---

## C. Spine ghi đè nguồn: chủ sản phẩm cần cập nhật PRD/addendum

| ID | Mức | Nguồn bị ghi đè | Spine quyết | Cần sửa ở nguồn |
| --- | --- | --- | --- | --- |
| C-01 | Medium | addendum §3 (`monthly_summaries/{yyyy-mm}`), §4 (danh sách bề mặt kín), §5 (Kỳ tuỳ chỉnh), §11 (hai chỗ "bảng tổng hợp phải tính lại"), mục "Việc phải làm trước bước kiến trúc"; PRD §11 rủi ro NoSQL ("bảng tổng hợp") | AD-2: P1 không lưu `monthly_summaries` hay bảng tổng hợp nào; báo cáo là hàm thuần chạy trên cache | Bỏ `monthly_summaries` khỏi addendum §3, §5, §11; sửa cách giảm rủi ro ở PRD §11 thành "tính trên máy" |
| C-02 | Low | addendum §1, §2 ("Functions chỉ nhận webhook", hai ngoại lệ) | AD-5 thêm Command `redeemInvite`, `deleteAccount` (và sẽ thêm `createHousehold`, `deleteHousehold` theo A-02, B-01) | Viết lại nguyên tắc ở addendum §1, §2 thành "thao tác vượt ranh giới tin cậy là Command" |
| C-03 | Low | PRD Q13 (còn mở), NFR-2, CR-6; addendum §1 ("chưa chốt"), §5 | AD-16 chọn `asia-southeast1`, database `(default)` | Đánh dấu Q13 đã giải; ghi vùng này vào hồ sơ CR-6 |
| C-04 | Low | PRD Q7, FR-31 `[ASSUMPTION: thời hạn]`, addendum §4 | AD-16: xoá dữ liệu đang dùng ngay; bản sao lưu 14 ngày + PITR 7 ngày; dữ liệu đã xoá rời bản sao lưu trong ≤ 14 ngày | Đánh dấu Q7 đã giải (một phần); đưa thời hạn vào FR-31 và chính sách bảo mật |
| C-05 | Medium | addendum §3 (Quỹ riêng là document `accounts` với `fund_scope`, `owner_uid`; Chuyển khoản trỏ `to_account_id` tới Quỹ), §4 ("ID mờ" cho từng Quỹ) | AD-3, AD-4: Quỹ riêng nằm ở `private/{uid}/accounts`; mọi Quỹ riêng của một người dùng chung một bí danh `pf:{uid}`; Quỹ thật nằm ở `transfer_sides` | Sửa addendum §3, §4 theo mô hình vùng riêng và bí danh theo người |
| C-06 | Low | addendum §3 (`transactions.source`, `households.premium_until`, `inbox`, `members.joined_at`), §8 (`source = ai`) | AD-8 dùng `origin`; cây đường dẫn không có `premium_until`, `inbox`, `joined_at` | Đổi tên thành `origin`; ghi `inbox` là backlog, `premium_until` đi cùng mô hình entitlement P3; xem B-08 về `joined_at` |
| C-07 | Low | addendum §11 (`fee_amount` trên Chuyển khoản kèm liên kết tới khoản Chi phí) | AD-8: khoản Chi phí là bản ghi đi kèm mang `fee_of` | Thống nhất một cách (xem B-05 về riêng tư) |
| C-08 | Low | NFR-12 ("hiển thị theo múi giờ thiết bị") | AD-9: mọi cách gom theo ngày dùng `occurred_on` theo giờ máy người ghi | Ghi rõ ở NFR-12: giờ hiển thị theo máy người xem, còn ngày để gom nhóm theo `occurred_on` |
| C-09 | Low | addendum "Cần chốt ở bước kiến trúc" (mô hình entitlement, cách thực thi Gói ở máy chủ, chọn mô hình AI) | Hoãn sang trước epic P3 (Deferred) | Sửa danh sách ở đầu addendum: các mục này "hoãn tới trước P3" |
| C-10 | Low | addendum "Việc phải làm trước bước kiến trúc" (kiểm tra FR-9, FR-50 trên Money Manager vì ảnh hưởng `monthly_summaries`); PRD §11 | Không còn bảng tổng hợp, nên kết quả kiểm tra chỉ ảnh hưởng hàm thuần | Đổi thành "trước story FR-9, FR-50" |

---

## Những điểm đã kiểm tra và thấy khớp

Ghi lại để review sau không phải kiểm tra lại:
- Q13 (vùng dữ liệu) đã có quyết định.
- Riêng tư Quỹ riêng ở máy chủ đúng theo addendum §4: vùng riêng, bí danh, bỏ bảng tổng hợp, file xuất và widget tạo trên máy, nội dung thông báo đẩy và analytics không có dữ liệu nhạy cảm.
- Giao dịch định kỳ sinh trên máy với UUID v5.
- Nhắc Web Push đi qua Command.
- Trợ lý AI đi qua Command và được hoãn.
- Mô hình entitlement được hoãn có ghi rõ.
- Lưu tiền và tỷ giá dạng số nguyên hoặc chuỗi thập phân.
- Cài đặt dùng khi tính báo cáo không ghi vào Giao dịch.
- Quy trình đổi backend 6 bước.
- Có Command xoá tài khoản cho cả trong app và trang web công khai.
- Cỡ chữ 100–200% và bật semantics trên web.
