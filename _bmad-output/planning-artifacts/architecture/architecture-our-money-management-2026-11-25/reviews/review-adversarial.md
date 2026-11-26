---
type: architecture-review
lens: adversarial-divergence
target: ../ARCHITECTURE-SPINE.md
date: 2026-11-26
---

# Review đối kháng — ARCHITECTURE-SPINE OurMoney

**Cách làm:** với mỗi lỗ hổng, dựng hai đơn vị ở cấp dưới (epic/tính năng). Cả hai tuân **đúng từng chữ** của AD-1..AD-19 mà vẫn ra dữ liệu không khớp nhau: hình dạng dữ liệu xung đột, hai chủ của cùng một thực thể, hai đường ghi trạng thái mâu thuẫn. Mỗi lỗ hổng có đề xuất một AD mới hoặc một AD siết lại.

**Tổng:** 31 lỗ hổng: **5 Nghiêm trọng**, **11 Cao**, **10 Trung bình**, **5 Thấp**.

Mức độ:
- **Nghiêm trọng:** lộ dữ liệu Quỹ riêng, mất dữ liệu âm thầm, hoặc các máy lệch nhau vĩnh viễn mà không tự lành.
- **Cao:** sai Số dư hoặc báo cáo, trùng Giao dịch, mất một bản sửa, hoặc đi ngược một quyết định của PRD.
- **Trung bình:** lệch hiển thị giữa các tính năng, hoặc lỗi chỉ xảy ra ở trường hợp biên mà vẫn sửa được bằng tay.
- **Thấp:** mâu thuẫn trong câu chữ của spine, hoặc rủi ro nhỏ.

Viết tắt: **LW** = `LedgerWriter`, AD mới đề xuất ở §6.

---

## 1. Nghiêm trọng

### C1 — Mốc delta vượt qua bản ghi chưa nhận được, máy lệch vĩnh viễn

- **Đơn vị A:** `sync`. Lưu mốc = `max(server_updated_at)` của các document đang có trong cache sau mỗi snapshot. Cách này đúng chữ AD-2, vì AD-2 chỉ nói "mốc lưu trên máy".
- **Đơn vị B:** `transactions`. Ghi một Giao dịch; SDK nhận xác nhận (ack) và đưa vào cache với `server_updated_at = T_ack`.
- **Chỗ lệch:** bản ghi của Thành viên khác commit lúc `T_x < T_ack` có thể chưa tới qua luồng listener (watch stream) khi cache đã có bản ghi của chính máy mình với `T_ack`. A đẩy mốc lên `T_ack`. App bị tắt, lần mở sau truy vấn `> T_ack`, và `T_x` không bao giờ tới.
  - Biến thể 1: một đơn vị lấy `updated_at` (giờ máy) làm mốc vì cả hai trường đều có trên mọi document. Ghi từ máy có đồng hồ chạy chậm thì bị bỏ qua.
  - Biến thể 2: dùng `>` trong khi hai batch có cùng timestamp.
- **Hậu quả:** Số dư và báo cáo lệch giữa vợ và chồng **vĩnh viễn**, không có cơ chế tự lành. Đây đúng là điều sản phẩm muốn tránh.
- **Sửa (AD-22 Giao thức mốc):** chỉ đẩy mốc từ snapshot của listener có `!isFromCache && !hasPendingWrites`, chỉ dùng `server_updated_at`, truy vấn `>=` rồi khử trùng theo `(id, server_updated_at)`. Có thêm đối soát định kỳ (đếm hoặc băm theo collection) để tự lành.

### C2 — Thành viên đã rời hoặc bị xoá vẫn qua được Rules

- **Đơn vị A:** `household` (rời Hộ, xoá Thành viên). AD-12 bắt app **chỉ xoá mềm**, nên A đặt `members/{uid}.deleted_at`. Spine (memlog) chốt xoá Thành viên là ghi thẳng, không qua Command.
- **Đơn vị B:** `firestore.rules`. AD-6 viết "là Thành viên … đọc từ `members/{auth.uid}`", nên B kiểm tra `exists(members/$(request.auth.uid))`.
- **Chỗ lệch:** document vẫn tồn tại sau khi xoá mềm, nên `exists()` vẫn đúng.
- **Hậu quả:**
  - Người đã bị xoá vẫn đọc và ghi cả sổ.
  - Họ vẫn đọc được vùng riêng của mình, trái AD-3 ("chỉ khi còn là Thành viên").
  - Người khác vẫn tạo được Chuyển khoản vào `pf:{người_đã_rời}`, trái FR-6 ("không ghi được Giao dịch mới vào Quỹ đó").
  - Có thêm lỗ: Chủ hộ "khôi phục" (`write_op = restore`) document Thành viên là đưa người đó vào lại mà không qua `redeemInvite`.
- **Sửa (siết AD-6 + AD-23):** "là Thành viên" ⇔ document tồn tại **và** `status == active` (`deleted_at == null`). Rules của Chuyển khoản vào `pf:{x}` kiểm tra `x` đang active. Thành viên **không bao giờ** được khôi phục bằng `restore`; vào lại chỉ qua Command.

### C3 — Chuyển Thu/Chi giữa sổ chung và vùng riêng để lại xác ghi đọc được và khôi phục được

- **Đơn vị A:** form ghi/sửa (`transactions`). Người dùng đổi Tài khoản tiền của một khoản Chi từ "Tiền mặt" (chung) sang Quỹ riêng của mình. AD-3 bắt document phải ở vùng riêng, AD-12 chỉ cho xoá mềm. A làm: xoá mềm bản ở sổ chung, tạo bản mới ở `private/{uid}/transactions`.
- **Đơn vị B:** sổ, thùng rác và khôi phục (`book`, FR-14 khôi phục 30 ngày). B liệt kê document có `deleted_at` ở sổ chung và cho Người ghi bấm `restore`.
- **Chỗ lệch:** xác ghi ở sổ chung còn **nguyên payload** (số tiền, ghi chú, Danh mục, ảnh). AD-12 cấm mọi lần ghi lên document đã xoá, nên chủ Quỹ không thể xoá sạch nội dung. Chưa có AD nào nói khi đổi vùng thì giữ ID cũ hay sinh ID mới. Nếu giữ ID, adapter (AD-4) gộp hai vùng sẽ gặp hai document cùng ID.
- **Hậu quả:**
  - Người khác vẫn đọc được một khoản Chi nay đã riêng tư (**lộ dữ liệu**).
  - Ai đó bấm khôi phục thì Giao dịch tồn tại ở cả hai vùng: Số dư của chủ Quỹ bị **đếm hai lần**.
  - Lịch sử sửa của lần chuyển vùng không biết ghi ở vùng nào.
  - Ảnh vẫn nằm ở đường dẫn Storage của sổ chung (AD-19).
  - Chiều ngược lại (riêng → chung) cũng bị như vậy, và cả khoản Chi phí đi kèm khi đổi nguồn của Chuyển khoản.
- **Sửa (AD-24 Đổi vùng):** đổi vùng = tạo bản mới ở vùng đích (giữ ID) + biến bản cũ thành **xác ghi đã xoá sạch** (`moved_to_zone`, `deleted_at`, không còn trường nghiệp vụ). Rules cấm `restore` xác ghi loại này. Adapter khử trùng theo ID và ưu tiên bản còn sống. Lịch sử sửa và ảnh đi theo vùng đích.

### C4 — Ghi cả document làm mất trường không biết (bản app cũ hoặc mapper riêng của một tính năng)

- **Đơn vị A:** bản web PWA cũ do service worker giữ, hoặc app Android chưa cập nhật, đang offline. DTO của A theo `schema_version = 3`.
- **Đơn vị B:** bản mới thêm vào Giao dịch các trường `installment_plan_id`, `attachments[]`, `fx_to_main`, `tags` (`schema_version = 4`).
- **Chỗ lệch:** AD-12 bắt "ghi **cả** phiên bản mới". A sửa ghi chú và ghi cả document bằng DTO cũ, nên các trường A không biết **bị xoá**. `min_app_version` (AD-14) cần mạng để đọc Remote Config, nên không chặn được lần ghi đã nằm trong hàng đợi offline.
  - Cùng lỗi xảy ra **trong cùng một bản app** khi một tính năng tự viết DTO riêng cho collection `transactions`: uploader ảnh (AD-19), sửa hàng loạt (FR-52), nhập file, ghim `pf`. Spine không cấm, chỉ nói "DTO và mapper chỉ ở `data/firestore/`".
- **Hậu quả:** mất liên kết Trả góp, mất ảnh, mất tỷ giá (quy đổi về Tiền chính sai hàng chục nghìn lần). Mất âm thầm, last-write-wins hợp thức hoá luôn.
- **Sửa (AD-20 LedgerWriter + siết AD-12):**
  - Mỗi collection có đúng một DTO và một mapper. DTO giữ lại các trường không biết (map thô) để ghi trả nguyên vẹn.
  - Rules từ chối `request.resource.data.schema_version < resource.data.schema_version`, và từ chối ghi dưới `config/app.min_write_schema` (đọc bằng `get()`).

### C5 — Bí danh bị giải ở adapter rồi bị một mapper khác ghi ngược ra sổ chung (lộ ID và tên Quỹ riêng)

- **Đơn vị A:** adapter `transactions`. Theo AD-4, A đổi `PrivateFundOf(me)` thành `Owned(fundId)`, và khi ghi đổi ngược lại thành `pf:{uid}`.
- **Đơn vị B:** `history` (FR-15) tính diff trước/sau từ **entity domain**, nơi phía Quỹ đã là `Owned(fundId)`, rồi ghi `households/{hid}/history/{id}` bằng mapper của nó.
- **Chỗ lệch:** AD-4 chỉ ràng buộc nơi **giải** bí danh, không ràng buộc nơi **đặt lại** bí danh. Sau khi giải, domain cũng không còn biết `Owned(id)` là Quỹ riêng, nên các đơn vị tự quyết vùng ghi (Mẫu, Định kỳ, nhập file) không phân vùng đúng được theo AD-3.
- **Hậu quả:**
  - Lịch sử sửa ở sổ chung chứa ID thật, có thể cả tên Quỹ riêng và số tiền phí khi nguồn là Quỹ riêng (phí là bản ghi riêng tư).
  - Mẫu hoặc Quy tắc định kỳ có Quỹ riêng có thể bị ghi vào sổ chung.
  - Đây chính là điều AD-3 muốn ngăn ("lộ … qua ID").
- **Sửa (siết AD-4 + AD-20):**
  - Entity Tài khoản tiền mang `visibility: shared | private(ownerUid)`.
  - Chỉ LW phân vùng và đặt lại bí danh, cho mọi collection (kể cả `history.before/after`, `templates`, `recurring_rules`).
  - Rules kiểm mọi trường tham chiếu Tài khoản tiền ở sổ chung (kể cả lồng trong `history`) phải là `pf:{uid}` hoặc ID có trong `households/{hid}/accounts`.

---

## 2. Cao

### H1 — Ghi offline của chính máy mình không hiện, vì store chỉ được nuôi bằng truy vấn delta

- **Đơn vị A:** `sync`. Nuôi store entity trong bộ nhớ chỉ bằng listener `server_updated_at > mốc` (AD-2).
- **Đơn vị B:** `book` và `reports`. Đọc store đó ("màn hình đọc từ cache").
- **Chỗ lệch:** bản ghi đang chờ có `serverTimestamp()` chưa có giá trị thật trong cache (mặc định đọc ra `null`). Truy vấn range trên trường đó **có thể không trả** bản ghi đang chờ (cách so sánh của SDK, cần kiểm chứng khi dựng khung). Spine không nói store nhận bản ghi của chính máy bằng đường nào.
- **Hậu quả:** offline-first gãy. Lưu Giao dịch khi mất mạng thì không thấy trong sổ, hoặc thấy ở màn này mà không thấy ở màn kia (FR-20, NFR-1).
- **Sửa (AD-22):** store được nuôi bằng hai nguồn: (1) listener delta, (2) LW đưa bản lạc quan vào store ngay khi ghi. Trường hợp không có mạng dùng `serverTimestampBehavior: estimate` để hiển thị. Có contract test "ghi offline → hiện ở sổ".

### H2 — Ghi offline bị Rules từ chối thì bị cuộn lại âm thầm, mất cả Giao dịch lẫn Lịch sử sửa

- **Đơn vị A:** `household`. Chủ hộ hạ một Người ghi thành Người xem, hoặc xoá họ (ghi thẳng, hợp lệ).
- **Đơn vị B:** `transactions` trên máy của Người ghi đó, đang offline với 20 Giao dịch nằm trong hàng đợi.
- **Chỗ lệch:** khi có mạng, Rules (AD-6) từ chối. SDK cuộn cache lại, và lỗi chỉ báo qua `Future` của lần `set()`. `Future` này đã mất nếu app khởi động lại. Cùng cơ chế với:
  - xoá thắng sửa (AD-12): bản sửa bị từ chối, và **mục Lịch sử sửa trong cùng batch cũng bị từ chối**;
  - chỉ-cho-tạo (AD-13).
- **Hậu quả:** trái NFR-1 ("không mất dữ liệu đã ghi") và FR-15 ("không bản sửa nào mất hẳn"). Người dùng không biết Giao dịch đã biến mất.
- **Sửa (AD-20):** LW giữ **hộp thư đi trên máy**, ngoài cache Firestore, cho mỗi batch cho tới khi máy chủ xác nhận. Lỗi `permission-denied` hoặc `failed-precondition` chuyển batch sang danh sách "Không đồng bộ được" để người dùng giao lại, sao chép hoặc xuất. Lịch sử sửa của lần sửa thua được ghi lại dưới dạng `rejected_version` ở lần ghi kế tiếp.

### H3 — Hai máy của chủ Quỹ cùng ghim một Chuyển khoản `pf:{uid}` vào hai Quỹ khác nhau

- **Đơn vị A:** điện thoại của B. Thấy Chuyển khoản T lần đầu, chưa có `transfer_side`, Quỹ nhận mặc định lúc đó là F1. A ghi `transfer_sides/T → F1`.
- **Đơn vị B:** bản web của B, vừa đổi Quỹ nhận mặc định sang F2 lúc offline. B thấy T trước khi listener vùng riêng tải về `transfer_side` của A, nên ghi `transfer_sides/T → F2`.
- **Chỗ lệch:** AD-3 nói "ghim vào Quỹ nhận mặc định **của lúc đó**", và "lúc đó" khác nhau trên mỗi máy. `transfer_side` không thuộc quy tắc chỉ-cho-tạo (chỉ có lần lặp định kỳ thuộc quy tắc này). Ai ghim (adapter hay use case) cũng chưa rõ, vì AD-1 nói chỉ use case ghi, còn AD-4 đặt việc giải bí danh ở adapter. Trên web nhiều tab, hai tab cũng ghim cùng lúc được.
- **Hậu quả:** tiền "nhảy" giữa F1 và F2 tuỳ máy nào đồng bộ sau. Nếu B đã chuyển tiếp tiền ra khỏi F1 dựa trên Số dư cũ, F1 bị âm. Ghi đè thứ hai còn tạo một mục Lịch sử sửa giả.
- **Sửa (siết AD-3):**
  - Ghim bằng một use case duy nhất `PinIncomingPrivateTransfers` (feature `sync`), chỉ chạy sau khi cả listener sổ chung lẫn listener vùng riêng đã có snapshot từ máy chủ.
  - `transfer_side` là **chỉ-cho-tạo** (`write_op = create`). Đổi Quỹ chỉ qua thao tác chủ động `write_op = repin`.
  - Trước khi ghim, adapter hiển thị phía Quỹ theo Quỹ nhận mặc định hiện tại, bằng cùng một hàm.

### H4 — Chuyển khoản vào `pf:{B}` không biết tiền tệ của Quỹ nhận

- **Đơn vị A:** form Chuyển khoản trên máy của A. A không thấy Quỹ riêng của B (AD-3), nên ghi Chuyển khoản cùng tiền tệ: 1.000.000 VND, không có `to_amount`, không có tỷ giá.
- **Đơn vị B:** việc ghim trên máy của B. Quỹ nhận mặc định của B là USD.
- **Chỗ lệch:** FR-11 bắt Chuyển khoản khác tiền tệ lưu số tiền đích và tỷ giá, nhưng người ghi không thể biết tiền tệ đích. Spine không có trường công khai nào cho tiền tệ của phía `pf`.
- **Hậu quả:** Quỹ USD của B tăng "1.000.000" theo đơn vị nhỏ nhất, tức 10.000 USD. Tài sản ròng của B sai cực lớn.
- **Sửa (siết AD-10 + AD-3):** document Thành viên công bố `private_receiving_currency`, do chính họ ghi. Hoặc ghim chỉ được vào Quỹ cùng tiền tệ với Chuyển khoản; nếu khác, máy của B ghi `to_amount` và `fx` trong `transfer_side`, và hàm tính Số dư đọc giá trị đó.

### H5 — Chuyển khoản giữa hai Quỹ riêng: hình dạng `transfer_side` không chứa đủ, và lộ hoạt động nội bộ

- **Đơn vị A:** `transactions`. Theo AD-3 ("**Mọi** Chuyển khoản … nằm ở sổ chung"), A ghi Chuyển khoản `pf:A → pf:A` (giữa hai Quỹ riêng của A) vào sổ chung.
- **Đơn vị B:** adapter giải bí danh. `transfer_sides/{txId}` chỉ chứa **một** Quỹ thật.
- **Chỗ lệch:** cả hai phía đều là `pf:A`, nên cần hai Quỹ thật dưới cùng một khoá. Chuyển khoản `pf:A → pf:B` thì cần mỗi vùng biết mình là phía nguồn hay phía đích.
- **Hậu quả:**
  - Không biểu diễn được Chuyển khoản giữa hai Quỹ riêng của cùng một người, nên Số dư sai.
  - Người khác thấy "Quỹ riêng → Quỹ riêng 5.000.000đ" của A trong sổ chung, tức là lộ dòng tiền bên trong vùng riêng, trái tinh thần FR-13.
- **Sửa (siết AD-3/AD-8):**
  - Chuyển khoản mà cả hai phía là Quỹ riêng của cùng một người thì nằm **trong vùng riêng**, mang ID thật.
  - `transfer_side` có dạng `{side: source|dest, fund_id, to_amount?, fx?}`.
  - Chuyển khoản `pf:A → pf:B` có hai `transfer_side` ở hai vùng.

### H6 — Chưa có bảng quyền sửa, xoá, khôi phục cho Chuyển khoản dính bí danh, và chưa có trường bất biến

- **Đơn vị A:** `transactions`. Theo FR-14 ("Chủ hộ và Người ghi sửa, xoá Giao dịch"), A viết Rules cho phép mọi Người ghi sửa Giao dịch ở sổ chung.
- **Đơn vị B:** `accounts`, phần Quỹ riêng. Theo AD-3, chỉ người tạo sửa hoặc xoá Chuyển khoản vào `pf:{khác}`. Theo FR-13, chủ Quỹ sửa hoặc xoá mọi Giao dịch có Quỹ của mình.
- **Chỗ lệch:**
  - (1) Theo A, C (Người ghi thứ ba) đổi `to_account_id` của Chuyển khoản A→`pf:B` thành `pf:C`: tiền rời Quỹ của B mà B không hề đồng ý.
  - (2) B sửa số tiền, sau đó A sửa ghi chú từ cache cũ và ghi cả document: số tiền quay về giá trị cũ.
  - (3) B xoá, A (người tạo) `restore`: "giằng co khôi phục".
  - (4) Không Rules nào cấm đổi `created_by`, nên ghi cả document sửa được người tạo và chiếm quyền.
- **Hậu quả:** Số dư Quỹ riêng sai, mất bản sửa, leo thang quyền.
- **Sửa (AD-21 + siết AD-3):**
  - `id`, `created_by`, `created_at`, `kind` bất biến.
  - Với Chuyển khoản có `pf:{x}`: chỉ `{created_by, x}` được sửa hoặc xoá, và phía `pf` chỉ người tạo đổi. Chủ Quỹ chỉ đổi Quỹ thật qua `repin` trong vùng riêng, không sửa document chung.
  - `restore` chỉ do người đã xoá hoặc người tạo.

### H7 — Một trường "tỷ giá" mà hai nghĩa: nguồn→đích hay giao dịch→Tiền chính

- **Đơn vị A:** form Chuyển khoản khác tiền tệ (FR-11). A lưu `rate` = USD→EUR, nhập theo đơn vị lớn ("1 USD = 0,92 EUR").
- **Đơn vị B:** hàm quy đổi duy nhất (AD-10). B dùng `rate` = tiền tệ Giao dịch → Tiền chính (VND).
- **Chỗ lệch:** AD-10 chỉ nói "tỷ giá lưu trên chính Giao dịch". Spine không nói tỷ giá theo chiều nào, theo đơn vị lớn hay nhỏ, và phía đích dùng tỷ giá nào. Nhập file Money Manager có thể lưu theo chiều ngược.
  - Chuyển khoản tính như Chi (FR-50) và phí cần nguồn→Tiền chính.
  - Tài sản ròng cần thêm đích→Tiền chính.
  - USD có 2 chữ số thập phân còn VND có 0; áp tỷ giá trên đơn vị nhỏ nhất mà quên điều chỉnh số mũ thì sai 100 lần.
- **Hậu quả:** tổng Chi, Ngân sách và tài sản ròng sai theo cấp số.
- **Sửa (siết AD-10):**
  - Hai trường có tên cố định: `fx_to_main` (đơn vị lớn của Tiền chính cho 1 đơn vị lớn của tiền tệ Giao dịch) và, với Chuyển khoản khác tiền tệ, `to_amount` + `to_fx_to_main`.
  - Tỷ giá nguồn→đích chỉ suy ra để hiển thị.
  - Hàm quy đổi tự chỉnh số mũ theo số chữ số thập phân của tiền tệ.

### H8 — Quyền Chủ hộ nằm ở hai nơi, và document Hộ vừa do Chủ hộ ghi vừa do máy chủ ghi

- **Đơn vị A:** `household`, chuyển quyền Chủ hộ. A ghi một batch gồm `households/{hid}.owner_uid`, `members/{cũ}.role` và `members/{mới}.role`. Ghi thẳng, chạy offline (memlog).
- **Đơn vị B:** Rules (AD-6) đọc Vai trò từ `members/{auth.uid}`, còn giao diện đọc `owner_uid`.
- **Chỗ lệch:**
  - Chủ hộ trên hai máy offline chuyển quyền cho X và cho Y. Last-write-wins **theo từng document**, nên kết quả là `owner_uid = X` nhưng cả X lẫn Y đều có `role = owner`, hoặc một Hộ không có Chủ hộ.
  - Document Hộ chứa cả `plan`, trường chỉ máy chủ ghi. Chủ hộ đổi Carry-over bằng cách ghi cả document từ cache cũ, nên mang theo `plan` cũ: Rules từ chối và bản sửa cài đặt mất (H2). Nếu Rules không kiểm, `plan` bị lùi về.
- **Hậu quả:** hai Chủ hộ hoặc không Chủ hộ nào; đổi cài đặt thất bại hoặc lùi Gói (P3).
- **Sửa (siết AD-5/AD-6):**
  - Một nguồn sự thật duy nhất: `members/{uid}.role`.
  - `owner_uid` chỉ là bản sao do Command ghi. Chuyển quyền Chủ hộ là Command `transferOwnership` (cần mạng).
  - `plan` tách sang `households/{hid}/server/plan`, chỉ máy chủ ghi.

### H9 — Sửa hoặc xoá Quy tắc định kỳ trong khi máy sinh còn cầm bản cũ

- **Đơn vị A:** `recurring`, sửa Quy tắc: đổi ngày lặp từ mùng 5 sang mùng 10, hoặc xoá Quy tắc.
- **Đơn vị B:** bộ sinh lần lặp (AD-13) trên một máy khác. Máy này "mở app lúc có mạng" nhưng listener delta chưa kéo về bản Quy tắc mới. B sinh lần lặp đến hôm nay từ **ngày bắt đầu của Quy tắc**.
- **Chỗ lệch:**
  - ID theo UUID v5 của `(rule_id, ngày)`. Đổi lịch tạo ra **ngày mới, ID mới**. Máy có bản mới sinh lại toàn bộ quá khứ theo mùng 10, trong khi mùng 5 đã có.
  - Máy cầm Quy tắc đã xoá vẫn sinh thêm lần lặp.
  - AD-13 không có `effective_from` hoặc `generated_through`, và không ràng buộc phải chờ đồng bộ xong.
- **Hậu quả:** Giao dịch định kỳ trùng hàng loạt. Chi bị đếm hai lần trong báo cáo và Ngân sách.
- **Sửa (siết AD-13):**
  - Quy tắc có `effective_from` (sửa lịch thì chỉ áp từ hôm nay) và `version`.
  - Bộ sinh chỉ chạy sau snapshot từ máy chủ của `recurring_rules` và `transactions`.
  - Rules cho tạo lần lặp chỉ khi `get(rule)` còn sống, `date >= rule.effective_from` và `rule.version == occurrence.rule_version`.

### H10 — Nhập file tạo hàng nghìn document: không lặp lại an toàn, vượt giới hạn batch

- **Đơn vị A:** `import_export` (FR-30, FR-57). Phải "nhập lại cùng file không tạo trùng". AD-7 bắt UUID v7 ngẫu nhiên (ngoại lệ duy nhất là lần lặp định kỳ), nên A khử trùng bằng cách so nội dung trên cache.
- **Đơn vị B:** `sync`. Cache trên một máy mới chưa đầy đủ.
- **Chỗ lệch:**
  - So nội dung trên cache thiếu thì lọt bản trùng.
  - Firestore giới hạn 500 thao tác mỗi batch. AD-8 bắt mọi bản ghi đi kèm (phí, `transfer_side`, Trả góp) cùng batch; nếu thêm cả Lịch sử sửa khi tạo, 5.000 dòng thành khoảng 10–15.000 lần ghi.
  - App tắt giữa chừng thì nhập dở; nhập lại thì trùng phần đã vào.
  - Sửa hàng loạt (FR-52) với hơn 250 Giao dịch cũng vượt giới hạn: áp một phần.
  - Nhập offline: hàng đợi ghi khổng lồ trên web.
- **Hậu quả:** Giao dịch trùng, Số dư sai, nhập dở không biết dừng ở đâu. Lượng ghi tiến sát hạn mức miễn phí 20.000 lần ghi/ngày.
- **Sửa (mở rộng AD-7 + AD-20):**
  - Ngoại lệ thứ hai của AD-7: dòng nhập có ID = UUID v5 của `(hid, nguồn, dấu vân tay dòng)`, chỉ-cho-tạo.
  - LW chia batch ≤ 500 nhưng giữ nguyên nhóm bản ghi chính + bản ghi đi kèm. Mọi bản ghi mang `import_batch_id` để hoàn tác.
  - Nhập file và sửa hàng loạt lớn cần mạng.
  - Tạo bản ghi không sinh Lịch sử sửa (chốt một cách cho mọi đơn vị).

### H11 — Người cũ vào lại Hộ (cùng `uid`) lấy lại vùng riêng đã "lưu trữ ẩn danh"

- **Đơn vị A:** `household`, rời Hộ. Theo FR-6, vùng riêng được giữ và "không ai bỏ lưu trữ được".
- **Đơn vị B:** Command `redeemInvite`. Tạo lại `members/{uid}` cho cùng người.
- **Chỗ lệch:** AD-3 dùng `private/{uid}` và bí danh `pf:{uid}`, gắn với người chứ không gắn với lần làm Thành viên. Khi họ active lại, Rules mở lại vùng riêng. Các Chuyển khoản `pf:{uid}` cũ lại được giải về Quỹ cũ.
- **Hậu quả:** trái FR-6. Quỹ "đã lưu trữ vĩnh viễn" sống lại cùng Số dư cũ; Số dư và tài sản ròng của người đó nhảy.
- **Sửa (AD-23):** bí danh và vùng riêng gắn với **membership**: `pf:{membership_id}` và `private/{membership_id}`. Mỗi lần vào Hộ có một `membership_id` mới, lưu ở document Thành viên.

---

## 3. Trung bình

### M1 — Ai sinh lần lặp của Quy tắc có bí danh, và ai là Người tạo

- **Đơn vị A:** `recurring` theo AD-13 ("Quy tắc có Quỹ riêng chỉ máy chủ Quỹ sinh"). Quy tắc Chuyển khoản A→`pf:B` do A tạo, nên chỉ máy của B sinh.
- **Đơn vị B:** Rules theo AD-3 (Chuyển khoản vào `pf:{khác}`: người tạo sửa được) và `reports` (báo cáo theo Người tạo, FR-24).
- **Chỗ lệch:** B có thể không mở app nhiều tuần, nên lần lặp không được sinh và Tiền mặt của A sai. Nếu B sinh, `created_by = B`, và A, chủ Quy tắc, không sửa được lần lặp. Báo cáo theo Người tạo lại tuỳ máy nào sinh.
- **Sửa:** quyền sinh = quyền tạo Chuyển khoản (nguồn `pf:{x}` thì chỉ `x` sinh; đích `pf:{x}` thì mọi Người ghi trừ `x`, ưu tiên người tạo Quy tắc). Lần lặp có `created_by = rule.created_by` và `generated_by` riêng.

### M2 — Bỏ qua một lần, mốc sinh, và batch của lần lặp

- **Đơn vị A:** danh sách lần lặp sắp tới. "Bỏ qua" một lần trong tương lai được A lưu thành `rule.skipped_dates[]`, vì document lần lặp đó chưa tồn tại.
- **Đơn vị B:** bộ sinh. Chỉ kiểm document đã có hay chưa (AD-13). Nó sinh luôn lần đã bỏ qua.
- **Thêm:**
  - FR-17 có chế độ "hiện từ đầu Kỳ" (lần lặp có trong sổ trước ngày của nó), nhưng AD-13 "chỉ sinh tới hôm nay".
  - Bộ sinh gom 20 lần lặp vào một batch. Một lần đã có thì cả batch bị từ chối, và lần mở app sau lại thử đúng batch đó, mãi mãi.
  - Khoản Chi phí đi kèm lần lặp có ID UUID v7, nên không xác định được giữa các máy.
- **Sửa (siết AD-13):**
  - Bỏ qua = tạo trước một xác ghi lần lặp với ID UUID v5 và `deleted_at`.
  - Mốc sinh = `max(hôm nay, cuối Kỳ hiện tại)` với Quy tắc ở chế độ đầu Kỳ.
  - Mỗi lần lặp một batch.
  - Bản ghi đi kèm có ID = UUID v5 của `(occurrence_id, vai_trò)`.

### M3 — Uploader ảnh ghi cả document Giao dịch, đè bản sửa của người khác

- **Đơn vị A:** uploader (AD-19). Khi tải xong ảnh, A đổi `attachments[i].status` bằng cách ghi cả document Giao dịch theo bản trong cache lúc đó.
- **Đơn vị B:** Thành viên khác sửa số tiền của Giao dịch đó trong lúc ảnh đang tải.
- **Chỗ lệch:** ghi của uploader đến sau và last-write-wins làm số tiền quay về bản cũ. Uploader cũng ghi một mục Lịch sử sửa không có thay đổi nghiệp vụ nào. Nếu Giao dịch đã đổi vùng (C3), ảnh vẫn ở đường dẫn của sổ chung.
- **Sửa (siết AD-19):** ảnh là document đi kèm riêng: `attachments/{id}` với `transaction_id` và `status`, nằm cùng vùng với Giao dịch. Uploader chỉ ghi document này. Đổi vùng thì chuyển cả ảnh.

### M4 — Cài đặt Hộ và tỷ giá: ghi cả document làm mất cài đặt, chưa rõ ai cập nhật tỷ giá

- **Đơn vị A:** `settings` trên điện thoại của Chủ hộ, bật Carry-over.
- **Đơn vị B:** `settings` trên bản web của Chủ hộ, đổi ngày bắt đầu Kỳ.
- **Chỗ lệch:** hai cài đặt độc lập nằm trong cùng `households/{hid}`, mỗi bên ghi cả document, nên một thay đổi mất.
  - Tỷ giá: FR-11 cho phép lấy tự động. Nếu `currencies` tự làm mới trên mọi máy khi mở app, máy của Người ghi bị Rules từ chối (chỉ Chủ hộ được ghi) — lại là H2 — hoặc, nếu Rules mở, tỷ giá Chủ hộ nhập tay bị tỷ giá tự động ghi đè.
- **Sửa:**
  - Cài đặt Hộ tách thành từng document nhỏ (`settings/period`, `settings/display`…), hoặc ghi cài đặt theo từng trường là ngoại lệ có tên trong AD-12.
  - Tỷ giá chỉ do thao tác chủ động của Chủ hộ ghi. Tỷ giá tự động chỉ là `suggested_rate`, không bao giờ đè `rate` nhập tay.

### M5 — Ai thắng khi sửa đồng thời: thứ tự commit hay giờ máy

- **Đơn vị A:** `sync` / Firestore. Bên commit lên máy chủ sau thắng (đúng "Bản ghi cuối thắng" của AD-12).
- **Đơn vị B:** Lịch sử sửa và giao diện xung đột (FR-15). Bản có **thời điểm sửa trên thiết bị** muộn hơn được giữ; đồng hồ chạy nhanh thì dùng giờ máy chủ.
- **Chỗ lệch:** bản sửa lúc 09:00 đồng bộ muộn sẽ đè bản sửa lúc 10:00. Lịch sử sửa xếp theo `updated_at` (giờ máy), nên bản đang hiệu lực lại không đứng đầu.
- **Sửa (siết AD-12):** chốt "thắng theo thứ tự commit". Lịch sử sửa xếp theo `server_updated_at`. Cập nhật lại câu chữ FR-15, hoặc Rules buộc `updated_at` tăng dần với kẹp `≤ request.time` (kéo theo H2).

### M6 — `occurred_on` hay `occurred_at`: trường nào là nguồn sự thật

- **Đơn vị A:** form sửa. Người sửa ở múi giờ khác chọn lại giờ, và A suy lại `occurred_on` từ `occurred_at` theo giờ máy người sửa.
- **Đơn vị B:** sửa hàng loạt "đổi ngày", nhập file Money Manager (chỉ có ngày giờ địa phương, không có múi giờ) và bộ sinh định kỳ (có ngày của lần lặp). Các đơn vị này đặt `occurred_on` trực tiếp và tự chế `occurred_at`.
- **Chỗ lệch:** AD-9 chỉ định nghĩa lúc tạo ("theo giờ máy người ghi lúc ghi"), không nói khi sửa thì trường nào dẫn.
- **Hậu quả:** Giao dịch nhảy ngày hoặc nhảy Kỳ sau khi sửa. Sắp xếp trong ngày lệch giữa các màn.
- **Sửa (siết AD-9):** `occurred_on` là nguồn sự thật của ngày lịch, do người chọn ngày đặt. `occurred_at` chỉ để sắp xếp và không bao giờ được dùng để suy lại `occurred_on`, trừ lần chụp "bây giờ" lúc tạo.

### M7 — Ngân sách bị nhân đôi hoặc biến mất khi đổi ngày bắt đầu Kỳ

- **Đơn vị A:** `budgets`. Khi vào Kỳ mới, A sao Ngân sách Kỳ trước thành document mới (UUID v7). Hai máy cùng sao thì ra hai document cho cùng Danh mục và Kỳ.
- **Đơn vị B:** `reports`. Ghép Ngân sách theo `(category_id, ngày bắt đầu Kỳ)`. Đổi ngày bắt đầu Kỳ (FR-23) thì khoá không còn khớp.
- **Hậu quả:** hạn mức nhân đôi hoặc Ngân sách biến mất, trái FR-23 ("giữ hạn mức đã đặt của mỗi Kỳ").
- **Sửa:** Ngân sách có khoá `(category_id, nhãn Kỳ YYYY-MM)` và ID UUID v5. "Sao từ Kỳ trước" là phép suy ra (AD-11), không ghi thành document.

### M8 — Xoá Tài khoản tiền: xoá lan sang Giao dịch hay suy ra lúc tính

- **Đơn vị A:** `accounts`. Xoá Tài khoản tiền thì xoá mềm lan sang mọi Giao dịch của nó, để chúng "không hiện trong sổ" (FR-7).
- **Đơn vị B:** `reports`/`book`. Lọc theo trạng thái của Tài khoản tiền, nhưng loại **cả** Chuyển khoản, nên Số dư của phía còn dùng bị đổi, trái FR-7.
- **Chỗ lệch:** khôi phục Tài khoản tiền theo A cũng khôi phục các Giao dịch đã bị xoá riêng lẻ từ trước. Màn Tài khoản tiền, sổ và báo cáo dùng ba vị từ khác nhau.
- **Sửa (siết AD-11):** xoá Tài khoản tiền không bao giờ ghi vào Giao dịch. Một hàm domain duy nhất `ledgerVisibility(tx, accounts)` / `balanceContribution(tx, account)` dùng cho mọi tính năng.

### M9 — Xoá cứng trong Command mà listener delta không thấy; xoá Hộ chưa có Command

- **Đơn vị A:** `deleteAccount` (Command). Xoá cứng `members/{uid}` và vùng riêng.
- **Đơn vị B:** `sync` trên các máy khác. Listener delta không bao giờ thấy document đã biến mất, nên cache còn Thành viên "ma", trái đúng điều AD-12 ghi ở Prevents.
- **Thêm:**
  - FR-31 "Chủ hộ xoá cả Hộ" không có trong danh sách Command của AD-5. Đơn vị `household` sẽ xoá mềm `households/{hid}` theo AD-12.
  - Rules không kiểm Hộ đã xoá, nên mọi Thành viên vẫn đọc và ghi collection con mãi mãi.
- **Sửa (siết AD-5/AD-12):** Command ghi xác ghi trước (`deleted_at` + `server_updated_at`) rồi mới xoá cứng sau N ngày. Thêm Command `deleteHousehold`. Phép kiểm "là Thành viên" của Rules gồm cả Hộ chưa bị xoá.

### M10 — Thông tin công khai của Thành viên: tên còn lại sau khi rời, có Quỹ riêng hay không, trường nào tự ghi được

- **Đơn vị A:** `book`/`reports`. Hiện tên Người tạo bằng cách tra `members/{created_by}`; người đã rời thì không còn tên, trái FR-6.
- **Đơn vị B:** form Chuyển khoản. Cần biết ai **có** Quỹ nhận mặc định để liệt kê đích "Quỹ riêng của <tên>". Thông tin này chỉ có trong `private/{uid}`, A không đọc được.
- **Chỗ lệch:** AD-6 nói Vai trò do Chủ hộ ghi, nhưng không có trường nào trên document Thành viên mà chính Thành viên được ghi. Chuyển vào người chưa có Quỹ riêng thì không ghim được: tiền treo. Quỹ nhận mặc định bị lưu trữ hoặc xoá thì ghim vào Quỹ đã lưu trữ.
- **Sửa:** document Thành viên có `display_name` (giữ sau khi rời; xoá tài khoản thì đổi thành "Thành viên cũ"), `accepts_private_transfers`, `private_receiving_currency` (H4) — các trường chính Thành viên tự ghi, Rules giới hạn theo từng trường. Domain không cho lưu trữ Quỹ đang là Quỹ nhận mặc định.

---

## 4. Thấp

### L1 — AD-8 "cùng batch" mâu thuẫn với `transfer_side` của người khác

- **Đơn vị A:** người tạo A xoá Chuyển khoản A→`pf:B`. AD-8 bắt xoá cả bản ghi đi kèm trong cùng batch.
- **Đơn vị B:** A không ghi được vùng riêng của B (AD-3).
- **Chỗ lệch:** `transfer_side` của B mồ côi. Nếu A đổi đích sang `pf:C` rồi đổi lại `pf:B`, ghim cũ được dùng lại thay vì Quỹ nhận mặc định hiện tại.
- **Sửa:** AD-8 nêu rõ ngoại lệ: bản ghi đi kèm ở vùng của người khác do máy chủ vùng đó dọn. `transfer_side` mang `server_updated_at` của bản Chuyển khoản lúc ghim để nhận ra ghim cũ.

### L2 — Kế hoạch Trả góp được sửa riêng, ngoài batch của bản ghi chính

- **Đơn vị A:** `installments`. Sửa hoặc dừng Trả góp (FR-53: "khoản Chi gốc giữ nguyên") chỉ ghi `installment_plans/{id}`, không có Lịch sử sửa.
- **Đơn vị B:** `transactions`. Theo AD-8 và AD-12, mọi sửa bản ghi đi kèm phải cùng batch với bản ghi chính và có Lịch sử sửa.
- **Sửa:** AD-8 liệt kê bản ghi đi kèm nào sửa độc lập được (Trả góp), và mục Lịch sử sửa của chúng gắn vào `transaction_id` của bản ghi chính.

### L3 — Widget Android ghi thẳng, bỏ qua use case

- **Đơn vị A:** `widget`. Ghi một chạm từ Mẫu bằng mã native (Kotlin) cho nhanh. AD-1 chỉ ràng buộc mã Dart.
- **Đơn vị B:** LW. Nút ghi của widget bỏ qua bản ghi đi kèm, Lịch sử sửa, phân vùng và `schema_version` (C4, C5).
- **Sửa:** widget không bao giờ ghi. Nó mở form, hoặc chạy use case Dart headless qua LW.

### L4 — Hạn khôi phục 30 ngày và việc dọn xác ghi chưa có chủ

- **Đơn vị A:** `book`. Giới hạn nút khôi phục 30 ngày trên giao diện.
- **Đơn vị B:** Rules. `write_op = restore` không giới hạn thời gian.
- **Chỗ lệch:** nếu sau này có Command dọn xác ghi quá 30 ngày, một lần `set()` offline từ máy cũ sẽ **tạo lại** document đã dọn, vì Rules thấy document không còn tồn tại nên coi đó là lần tạo hợp lệ.
- **Sửa (AD-21):** `write_op ∈ {create, update, delete, restore, repin}` là bắt buộc. `update` đòi document tồn tại. `restore` đòi `deleted_at` trong vòng 30 ngày.

### L5 — Nhiều tab web cùng chạy bộ sinh, việc ghim và uploader

- **Đơn vị A:** tab 1 của bản web (AD-18 bật cache nhiều tab).
- **Đơn vị B:** tab 2.
- **Chỗ lệch:** cả hai cùng chạy bộ sinh định kỳ (M2), ghim `pf` (H3) và tải ảnh lên hai lần (M3).
- **Sửa:** các tác vụ nền chạy dưới một khoá duy nhất cho mỗi máy (Web Locks API trên web; một isolate trên Android).

---

## 5. Bảng tóm tắt

| ID | Hai đơn vị | Hậu quả | Sửa |
| --- | --- | --- | --- |
| C1 | sync ↔ transactions (ack) | lệch vĩnh viễn | AD-22 mốc từ snapshot máy chủ |
| C2 | household ↔ rules | người đã rời vẫn đọc/ghi | Thành viên = active |
| C3 | form ↔ thùng rác | lộ + đếm đôi | AD-24 đổi vùng |
| C4 | bản cũ / mapper riêng ↔ bản mới | mất trường | AD-20 + schema_version tăng dần |
| C5 | adapter ↔ history/templates | lộ ID Quỹ riêng | LW đặt lại bí danh + Rules kiểm tham chiếu |
| H1 | sync ↔ book | ghi offline không hiện | store hai nguồn |
| H2 | household ↔ hàng đợi offline | mất Giao dịch âm thầm | hộp thư đi |
| H3 | 2 máy chủ Quỹ | tiền nhảy Quỹ | ghim chỉ-cho-tạo |
| H4 | form A ↔ ghim B | sai tiền tệ | tiền tệ nhận công khai |
| H5 | transactions ↔ adapter | không biểu diễn được + lộ | Chuyển khoản trong vùng riêng |
| H6 | transactions ↔ Quỹ riêng | đổi đích, giằng co | bảng quyền + trường bất biến |
| H7 | form ↔ quy đổi | tổng sai cấp số | `fx_to_main` cố định |
| H8 | chuyển quyền ↔ Rules | 2 Chủ hộ | Command + tách `plan` |
| H9 | sửa Quy tắc ↔ bộ sinh | trùng lần lặp | `effective_from` + chờ đồng bộ |
| H10 | import ↔ sync | trùng, nhập dở | UUID v5 cho dòng nhập + chia batch |
| H11 | rời Hộ ↔ redeemInvite | Quỹ đã lưu trữ sống lại | `membership_id` |

---

## 6. AD mới hoặc AD siết lại

1. **AD-20 LedgerWriter (cổng ghi duy nhất):** mọi ghi vào sổ, từ form, sửa hàng loạt, nhập file, ghim, bộ sinh, uploader hay widget, đi qua một port `LedgerWriter`. Port này lo:
   - phân vùng và đặt lại bí danh;
   - bản ghi đi kèm và Lịch sử sửa;
   - chia batch ≤ 500 theo nhóm;
   - giữ trường không biết;
   - hộp thư đi trên máy để thấy được ghi bị từ chối.

   (C4, C5, H2, H10, L3)
2. **AD-21 `write_op` + trường bất biến:**
   - Mọi lần ghi mang `write_op`.
   - Rules: `create` chỉ khi document chưa có; `update` chỉ khi đã có.
   - `id`, `created_by`, `created_at`, `kind` bất biến.
   - `schema_version` không lùi, và không dưới `config/app.min_write_schema`.

   (C4, H6, L4, M2)
3. **AD-22 Giao thức đồng bộ:**
   - Mốc chỉ lấy từ snapshot của listener `!isFromCache && !hasPendingWrites`; truy vấn `>=` + khử trùng.
   - Store được nuôi bằng listener và cả LW.
   - Các tác vụ nền (bộ sinh, ghim) chỉ chạy sau khi listener có snapshot từ máy chủ.
   - Có đối soát định kỳ.

   (C1, H1, H3, H9)
4. **AD-23 Thành viên và bí danh theo lần làm Thành viên:**
   - Thành viên = document active.
   - Bí danh và vùng riêng theo `membership_id`.
   - Document Thành viên có các trường công khai mà chính Thành viên tự ghi.

   (C2, H11, M10, H4)
5. **AD-24 Đổi vùng:** xác ghi đã xoá sạch, không khôi phục được; giữ ID; adapter khử trùng; ảnh và Lịch sử sửa đi theo vùng đích. (C3, M3)
6. **Siết AD-3/AD-8:** Chuyển khoản giữa các Quỹ riêng của cùng một người nằm trong vùng riêng. Thêm hình dạng `transfer_side {side, fund_id, to_amount?, fx?}` và bảng quyền sửa, xoá, khôi phục cho Chuyển khoản có bí danh. (H5, H6, L1)
7. **Siết AD-10:** chốt hai trường `fx_to_main` và `to_fx_to_main`, chiều và đơn vị của tỷ giá, cách chỉnh số mũ. (H7, H4)
8. **Siết AD-5/AD-6:** thêm Command `transferOwnership` và `deleteHousehold`. `plan` chuyển sang document chỉ máy chủ ghi. Cài đặt Hộ tách theo nhóm. (H8, M4, M9)
9. **Siết AD-13:** thêm `effective_from` và `version`, bỏ qua bằng xác ghi UUID v5, mốc sinh theo chế độ hiển thị, mỗi lần lặp một batch, bản ghi đi kèm có ID xác định, quy định quyền sinh và `created_by`. (H9, M1, M2)
10. **Siết AD-9, AD-11, AD-12:** `occurred_on` là nguồn sự thật; một hàm hiển thị và Số dư dùng chung; "thắng theo thứ tự commit"; Ngân sách có ID xác định. (M5, M6, M7, M8)
