# Đối chiếu ARCHITECTURE-SPINE với UX và tài liệu kỹ thuật tổng quan

- **Spine:** `../ARCHITECTURE-SPINE.md` (draft, cập nhật 26/11/2026)
- **Nguồn đối chiếu:** `EXPERIENCE.md` (§S11, §State Patterns, §Đồng bộ & offline, §Responsive & Platform, §Quyền riêng tư Quỹ riêng, HV-1..HV-21, §Sổ giả định), `DESIGN.md` (Colors, Typography, chế độ tối), `docs/tong-quan-ky-thuat.md` §5–§11, PRD FR-1, FR-2, FR-6, FR-15 (để kiểm tra chéo).
- **Ngày:** 26/11/2026
- **Phạm vi:** chỉ ghi khoảng trống ở mức kiến trúc. Chi tiết giao diện thông thường không được ghi.

**Mức độ**
- **Cao:** spine thiếu cơ chế hoặc mâu thuẫn với PRD/UX theo cách dễ gây mất dữ liệu, lộ dữ liệu riêng tư, hoặc không làm được hành vi UX đã chốt nếu không phá một AD.
- **Trung bình:** thiếu cơ chế; mỗi story sẽ tự nghĩ ra một cách khác nhau.
- **Thấp:** cần làm rõ hoặc ghi thêm một dòng.

**Tổng:** 26 phát hiện — Cao 5 · Trung bình 10 · Thấp 11. Thêm 20 mục đối chiếu với tài liệu kỹ thuật (§2) để chủ dự án xác nhận.

---

## 1. Hành vi UX cần cơ chế kiến trúc

### RX-01 — Quy tắc "bản sửa muộn hơn thắng" không khớp với Firestore, và Lịch sử sửa có thể mất bản thua · **Cao**
- **Nguồn:** PRD FR-15 ("bản có thời điểm sửa trên thiết bị muộn hơn được giữ, bản còn lại nằm trong Lịch sử sửa; không bản sửa nào mất hẳn"; đồng hồ chạy nhanh thì dùng giờ máy chủ); EXPERIENCE §State › Xung đột sửa offline; UJ-2 ngoại lệ.
- **Khoảng trống:**
  - AD-12 ghi "Bản ghi cuối thắng theo từng document". Firestore mặc định để bản **tới máy chủ sau cùng** thắng, không phải bản **sửa sau cùng trên thiết bị**. Một bản sửa offline cũ hơn nhưng đồng bộ muộn sẽ đè bản mới hơn, trái FR-15.
  - Nếu Rules từ chối bản sửa cũ hơn để giữ đúng FR-15, thì theo AD-8/AD-12 mục Lịch sử sửa nằm **cùng batch** sẽ bị từ chối theo. Bản thua biến mất, trái "không bản sửa nào mất hẳn".
  - Spine không nói cách kẹp giờ thiết bị chạy nhanh về giờ máy chủ.
- **Đề xuất (AD-12, AD-8):** định nghĩa trường thời điểm sửa (ví dụ `edited_at`) và quy tắc Rules "chỉ nhận update khi `edited_at` mới ≥ `edited_at` hiện có và ≤ `request.time` (+ dung sai)". Tách mục Lịch sử sửa khỏi batch của document chính, thành một lần ghi chỉ-tạo luôn được nhận, để bản thua vẫn còn trong Lịch sử sửa.

### RX-02 — Không có nhật ký đồng bộ trên máy để biết lần ghi nào bị từ chối hay bị thay · **Cao**
- **Nguồn:** EXPERIENCE §State: Lỗi lưu / máy chủ từ chối (gờ lỗi trên đúng dòng đó, "1 thay đổi bị từ chối: <lý do>"); Xung đột ("Bản sửa của bạn không được giữ", "Giao dịch này đã bị xoá trên máy khác"); Home "N thay đổi cần xem lại"; Vai trò đổi khi đang mở (thay đổi chưa đồng bộ bị từ chối → "Lỗi lưu"); §Đồng bộ › Dấu chờ (pill chỉ trên máy người ghi); Safari 24 giờ (cần tuổi của Giao dịch chờ cũ nhất); §Sổ giả định dòng "bản sửa của bạn không được giữ — ghi chú cho kiến trúc".
- **Khoảng trống:**
  - Khi máy chủ từ chối, SDK Firestore **trả document trong cache về bản của máy chủ**. Dòng lỗi biến mất, nên không có gì để gắn gờ lỗi.
  - Future của lệnh ghi mất khi app khởi động lại lúc còn offline. Sau đó app không biết lần ghi bị từ chối và vì sao.
  - `hasPendingWrites` cho biết dòng đang chờ, nhưng không cho biết **từ lúc nào**. Cảnh báo Safari 24 giờ cần thời điểm này.
  - Phát hiện "bản sửa không được giữ" cần so lần ghi của mình với phiên bản thắng. Spine không có chỗ nào giữ lần ghi của mình.
- **Đề xuất (AD mới "Nhật ký đồng bộ", trong `data/firestore/sync/`):** journal (outbox) lưu bền trên máy cho mỗi lần ghi: id, collection, `edited_at`, payload tối thiểu, trạng thái `pending | acked | rejected(reason) | superseded`. Kiểu sealed "trạng thái đồng bộ" (Conventions) lấy dữ liệu từ journal cộng `SnapshotMetadata`. RX-08, RX-09 và RX-19 dùng chung journal này.

### RX-03 — Nhập file "cần mạng, ghi trọn vẹn" mâu thuẫn AD-5 và giới hạn batch · **Cao**
- **Nguồn:** EXPERIENCE §State › Nhập file ("Mất mạng giữa chừng: Chưa có dòng nào được ghi" `[ASSUMPTION: nhập là một lần ghi trọn vẹn]`); HV-2 ("Cần mạng; offline: nút tắt"); UJ-1 (3.500 dòng); §Sổ giả định "Nhập file là một lần ghi trọn vẹn" (trước kiến trúc).
- **Khoảng trống:**
  - AD-5 ghi "Mọi ghi khác ghi thẳng Firestore và chạy offline". Nhập không phải Command, nên SDK sẽ xếp hàng ghi offline chứ không báo lỗi.
  - Một batch Firestore tối đa 500 thao tác. 3.500 dòng, cộng Lịch sử sửa, phí, `transfer_side`, kế hoạch Trả góp, không thể ghi trong một lần nguyên tử.
  - "Báo dòng trùng sẽ bỏ qua" và "Thử lại" cần ID ổn định cho mỗi dòng nhập (idempotent). AD-7 chỉ cho phép một ngoại lệ UUID v5.
- **Đề xuất (AD-5 hoặc AD-12, AD-7):** chọn một trong hai cách.
  - (a) Command `importTransactions`: tải file đã chuẩn hoá lên, máy chủ ghi.
  - (b) Nhập theo giai đoạn: mọi dòng mang `import_id`, `import_state = staged`; một lần ghi "commit" cuối cùng bật trạng thái; hàm đọc bỏ qua dòng chưa commit; nhập dở thì dọn.

  Thêm ngoại lệ AD-7: ID của dòng nhập = UUID v5 của (nguồn, khoá dòng).

### RX-04 — Vòng đời Thành viên/Hộ thiếu Command và Rules: rời Hộ, xoá Thành viên, xoá Hộ · **Cao**
- **Nguồn:** HV-21 (Rời Hộ; người cuối cùng rời = xoá Hộ, hai bước; Xoá Hộ; Chuyển quyền); FR-6, FR-31; EXPERIENCE §State › "Hộ bị xoá khi đang mở"; tài liệu kỹ thuật §9 "xuất và xoá toàn bộ dữ liệu của … cả hộ".
- **Khoảng trống:**
  - AD-12: "Xoá cứng chỉ trong Command". Nhưng AD-5 chỉ có `redeemInvite` và `deleteAccount`, **không có `deleteHousehold`**, nên xoá Hộ (kể cả qua "người cuối cùng rời") không có đường thực hiện.
  - AD-6 chỉ nói "Vai trò và chuyển quyền Chủ hộ do Chủ hộ ghi". Spine không nói:
    - Thành viên **tự rời** ghi gì vào `members/{uid}` của chính mình (xoá mềm? Rules cho phép?);
    - xoá Thành viên là xoá mềm hay xoá cứng;
    - Rules "là Thành viên" có kiểm tra `deleted_at` của `members` không.
  - Khi chủ Quỹ rời, Quỹ riêng thành "lưu trữ ẩn danh" và **biến khỏi bộ chọn Đích của người khác**. Người khác cần một dấu đọc được (xem RX-05).
- **Đề xuất (AD-5, AD-6):** thêm Command `deleteHousehold` (cần mạng, hai bước). Ghi rõ rời Hộ và xoá Thành viên = xoá mềm `members/{uid}` (đặt `left_at`/`deleted_at`). Rules "là Thành viên" yêu cầu không có dấu này. Chọn rõ: hoặc tự rời là ghi trực tiếp được Rules cho phép, hoặc là Command `leaveHousehold`.

### RX-05 — Người khác không đọc được vùng riêng, vậy làm sao biết ai có "Quỹ riêng của <tên>" để chuyển vào · **Cao**
- **Nguồn:** S11 picker Đích ("mỗi Thành viên có Quỹ riêng một hàng"); §Quyền riêng tư › Quỹ nhận mặc định ("không còn Quỹ riêng thì Thành viên đó biến khỏi bộ chọn Đích" `[UX-Q23]`); Quỹ riêng lưu trữ ẩn danh "không còn trong bộ chọn Đích"; HV-17.
- **Khoảng trống:** theo AD-3, mọi thứ về Quỹ riêng (kể cả `default_receiving_fund_id`) nằm trong `private/{uid}`, người khác không đọc được. Spine không có trường nào ở vùng chung cho người khác biết Thành viên X **đang nhận** Chuyển khoản vào Quỹ riêng. Nếu thiếu trường này, story sẽ hoặc đọc vùng riêng (vi phạm AD-3), hoặc liệt kê mọi Thành viên (sai UX), hoặc tự thêm một trường chưa được Rules bảo vệ.
- **Đề xuất (AD-3, Đường dẫn Firestore):** thêm `members/{uid}.accepts_private_transfers: bool`. Chỉ chính `uid` ghi trường này, cùng batch với việc đặt hoặc bỏ Quỹ nhận mặc định. Khi rời Hộ thì đặt false. Trường không cho biết số lượng hay tên Quỹ.

### RX-06 — Ba cách hiểu khác nhau về lúc chọn Quỹ thật cho Chuyển khoản vào Quỹ riêng · **Trung bình**
- **Nguồn:** EXPERIENCE §Quyền riêng tư ("vào Quỹ nhận mặc định **tại lúc lưu**. Đổi mặc định sau đó không chuyển các khoản cũ"); §Đồng bộ ("Quỹ thật được xác định khi đồng bộ" `[ASSUMPTION — ghi chú cho kiến trúc]`); §Sổ giả định ("máy chủ xác định Quỹ nhận mặc định khi đồng bộ").
- **Khoảng trống:** AD-3 chọn lúc **máy chủ Quỹ thấy lần đầu**. Đây là thời điểm thứ ba, khác cả "lúc lưu" lẫn "khi đồng bộ". Ví dụ: Lan đổi mặc định sau khi Minh chuyển tiền nhưng trước khi máy Lan mở app, thì tiền vào Quỹ mới, trái "đổi mặc định không chuyển các khoản cũ". Spine cũng chưa nói:
  - Quỹ mặc định đã bị lưu trữ hay xoá trước lúc ghim thì xử lý thế nào;
  - nhiều máy của Lan cùng ghim thì sao (ID `transfer_sides/{txId}` xác định, nhưng giá trị có thể khác nhau).
- **Đề xuất (AD-3):** chủ dự án chốt một mốc. Nếu chọn "tại lúc lưu": lưu lịch sử mặc định có thời điểm hiệu lực trong `private/{uid}`. Máy chủ Quỹ ghim theo `created_at`/`server_updated_at` đầu tiên của Chuyển khoản. Thêm quy tắc dự phòng khi Quỹ đó đã bị lưu trữ. Sửa câu chữ UX cho khớp.

### RX-07 — Không có kho cục bộ ngoài cache Firestore (bản nháp, mốc delta, khoá app, journal, widget) · **Trung bình**
- **Nguồn:** §S11 › Bản nháp (§Sổ giả định: "ghi chú cho kiến trúc (kho nháp cục bộ)"); State › Offline cần mạng ("link mời được giữ để mở lại sau"); AD-2 tự cần "mốc lưu trên máy"; FR-2 PIN; HV-14 widget; RX-02 journal.
- **Khoảng trống:** spine chỉ nói về cache Firestore. Spine không chọn kho (shared_preferences / IndexedDB / secure storage), không nói dữ liệu nào phải mã hoá (bản nháp có số tiền, ghi chú; PIN), không nói gì bị xoá khi Đăng xuất hay khi bị xoá khỏi Hộ. Bản nháp nằm trên web dùng chung máy là rủi ro riêng tư.
- **Đề xuất (Conventions + Cây mã nguồn):** thêm port `LocalStore` (adapter theo nền tảng) với danh sách khoá: draft, delta watermark theo Hộ, journal, lock/PIN, pending invite, widget snapshot. Phân loại khoá nhạy cảm (mã hoá hoặc secure storage). Ghi quy tắc xoá khi Đăng xuất, khi bị xoá khỏi Hộ, và khi Quên PIN (giữ lại).

### RX-08 — Đăng xuất khi còn dữ liệu chưa đồng bộ; Quên PIN rồi đăng nhập lại bằng tài khoản khác · **Trung bình**
- **Nguồn:** FR-1, EXPERIENCE §State › Đăng xuất (S36, "Đồng bộ rồi đăng xuất"; offline thì chờ có mạng), §Đồng bộ › Quên PIN (giữ dữ liệu chưa đồng bộ), FR-2.
- **Khoảng trống:**
  - Spine không mô tả trình tự đăng xuất. Trình tự cần: `waitForPendingWrites` → kiểm tra journal không còn `pending` → `terminate` → `clearPersistence` → xoá LocalStore, dữ liệu widget, nhắc cục bộ đã lên lịch.
  - Quên PIN → đăng nhập lại mà **không** xoá cache. Nếu người đăng nhập lại là một uid khác, các lần ghi đang xếp hàng sẽ gửi đi bằng token của người khác: bị từ chối, hoặc tệ hơn là được nhận nếu người đó cũng là Thành viên.
- **Đề xuất (AD-14 hoặc AD mới "Phiên"):** ghi trình tự đăng xuất. Luồng Quên PIN bắt buộc đăng nhập lại **cùng uid**. Nếu khác uid thì đi luồng đăng xuất đầy đủ.

### RX-09 — Bị xoá khỏi Hộ / Hộ bị xoá: thiếu tín hiệu phát hiện và cách xuất phần chưa đồng bộ · **Trung bình**
- **Nguồn:** EXPERIENCE §State › "Bị xoá khỏi Hộ / Hộ bị xoá khi đang mở" ("Xuất ra file" các dòng chưa đồng bộ hoặc "Bỏ"; không âm thầm xoá); §Sổ giả định (trước kiến trúc).
- **Khoảng trống:**
  - Deferred chỉ ghi cách làm sạch cache. Spine không chọn tín hiệu phát hiện: listener nhận `permission-denied`, hay `members/{uid}` có `deleted_at`, hay `households/{hid}` có `deleted_at`.
  - Khi mất quyền, SDK từ chối và bỏ các lần ghi đang chờ. Nếu không có journal (RX-02) thì không còn gì để "Xuất ra file".
  - `clearPersistence` xoá cache của **mọi** Hộ. Thứ tự với Hộ khác còn dữ liệu chờ (Deferred đã nhắc) cần ràng buộc chung với RX-08.
- **Đề xuất (AD-12 hoặc AD "Nhật ký đồng bộ"):** chuyển phần phát hiện khỏi Deferred. Tín hiệu chuẩn là `permission-denied` trên listener của Hộ, xác nhận lại bằng một lần đọc `members/{uid}`. Xuất từ journal. Chỉ làm sạch cache khi mọi Hộ khác đã hết `pending`.

### RX-10 — Khoá app: ẩn nội dung ở màn đa nhiệm, nơi lưu PIN, WebAuthn trên web · **Trung bình**
- **Nguồn:** FR-2; EXPERIENCE §State › App bị khoá ("màn đa nhiệm không hiện số tiền"), Platform › Android ("ẩn nội dung ở màn đa nhiệm khi khoá bật"), §Đăng nhập › Cài PIN (WebAuthn), Accessibility › Khoá app.
- **Khoảng trống:**
  - Capability map chỉ ghi `local_auth` / PIN, WebAuthn. Spine không chọn cơ chế ẩn: Android `FLAG_SECURE` (chặn cả chụp màn hình) hay lớp phủ theo lifecycle. Trên web cần che khi `visibilitychange`, và nên ghi rõ giới hạn của Safari iPhone.
  - PIN (dạng băm) lưu ở đâu, theo thiết bị hay theo người dùng: Stack không có `flutter_secure_storage`.
  - WebAuthn chỉ dùng để mở khoá trên máy thì không cần máy chủ RP. Spine nên nói rõ để story không dựng thêm Command.
- **Đề xuất (AD-1/AD-15 hoặc AD mới "Khoá app"; Stack):** PIN là hash + salt trong secure storage theo thiết bị, không lên Firestore. Ghi cơ chế che cho Android và web. WebAuthn chỉ chạy trên client.

### RX-11 — Thời điểm sinh lần lặp định kỳ và lỗi từ chối của bộ sinh · **Trung bình**
- **Nguồn:** EXPERIENCE §Đồng bộ › Giao dịch định kỳ ("đến hạn lúc mọi máy offline thì sinh khi máy đầu tiên **có mạng**, đúng ngày giờ"); UJ-5 ("Sửa lần này", "Bỏ qua" từ dòng "Sắp tới").
- **Khoảng trống:**
  - AD-13 chỉ sinh "khi mở app lúc có mạng". Không sinh khi app đang mở mà vừa có mạng lại, hay khi app mở qua nửa đêm.
  - Rules chỉ cho tạo lần lặp. Một máy có cache cũ sinh lại lần lặp đã có thì bị từ chối. Nếu không có quy định, lỗi này sẽ hiện thành "Lỗi lưu" hay "N thay đổi cần xem lại" (RX-02), trong khi UX nói "Người dùng không thấy bước sinh".
  - Spine chưa nói cách biểu diễn "Bỏ qua" và "Sửa lần này" cho một lần lặp **chưa đến hạn** (tạo trước document UUID v5? có cờ `skipped`?). AD-13 nói danh sách sắp tới chỉ tính, không lưu.
- **Đề xuất (AD-13):** sinh khi mở app, khi có mạng lại, và khi đổi ngày. Lần ghi của bộ sinh có `origin = recurring` và lỗi từ chối được nuốt im lặng. "Sửa lần này"/"Bỏ qua" = tạo trước document UUID v5; bỏ qua thì có `skipped = true`.

### RX-12 — Thùng rác 30 ngày không có Command dọn · **Trung bình**
- **Nguồn:** EXPERIENCE §State › Thùng rác ("Còn N ngày để khôi phục"), HV-7 ("khôi phục trong 30 ngày"); FR-14; AD-16 ("dữ liệu đã xoá rời khỏi bản sao lưu ≤ 14 ngày").
- **Khoảng trống:** AD-12 chỉ cho xoá cứng trong Command, nhưng AD-5 không có Command theo lịch nào dọn bản xoá mềm quá 30 ngày (cùng ảnh trên Storage và các bản ghi đi kèm). Nếu không dọn, dữ liệu "đã xoá" ở lại mãi, và lời hứa về sao lưu ở AD-16 không đúng với dữ liệu người dùng đã xoá.
- **Đề xuất (AD-5):** thêm Command theo lịch `purgeDeleted` (Giao dịch, bản ghi đi kèm, ảnh, Tài khoản tiền đã xoá quá hạn).

### RX-13 — Giới hạn số tiền và độ chính xác số nguyên trên web · **Trung bình**
- **Nguồn:** EXPERIENCE §Interaction ("Số tiền quá lớn" `[ASSUMPTION giới hạn]`); §Sổ giả định "Giới hạn số tiền tối đa" (trước kiến trúc).
- **Khoảng trống:** AD-10 lưu số nguyên theo đơn vị nhỏ nhất. Trên Flutter web, `int` là số của JavaScript, chỉ chính xác tới 2^53 − 1. Tổng của nhiều Giao dịch, hay số tiền ở tiền tệ có 3 chữ số thập phân nhân với tỷ giá, có thể vượt ngưỡng này nếu không có giới hạn. Spine chưa đặt giới hạn.
- **Đề xuất (AD-10):** đặt giới hạn tuyệt đối cho mỗi số tiền (ví dụ ≤ 10^15 đơn vị nhỏ nhất). Kiểm tra trong `domain/` và Rules. Phép tính trung gian (quy đổi, tổng) dùng `Decimal`/`BigInt`.

### RX-14 — Tên Thành viên dùng cho người khác không có chỗ lưu · **Trung bình**
- **Nguồn:** §Quyền riêng tư (nhãn "Quỹ riêng của <tên>", "Thành viên cũ"); FR-6 (Giao dịch của người đã rời vẫn hiện tên Người tạo); HV-21; FR-31.
- **Khoảng trống:** theo AD-3, `users/{uid}` chỉ chủ của nó đọc. `members/{uid}` theo Đường dẫn chỉ có vai trò, `write_locked`, `is_child`, không có tên hiển thị. Spine cũng không nói `members` của người đã rời được giữ lại (xoá mềm) để còn tên, hay `deleteAccount` xoá tên để hiện "Thành viên cũ".
- **Đề xuất (AD-3, Đường dẫn):** thêm `members/{uid}.display_name`. Người rời Hộ → document được giữ (xoá mềm, RX-04). `deleteAccount` đặt tên về rỗng; giao diện đọc rỗng thành "Thành viên cũ".

### RX-15 — Nhật ký thao tác quản trị (yêu cầu pháp lý) bị bỏ · **Trung bình**
- **Nguồn:** tài liệu kỹ thuật §9 › Tuân thủ ("Ghi nhật ký thao tác quản trị và có quy trình xử lý khi lộ lọt dữ liệu"); HV-21 (đổi Vai trò, xoá Thành viên, chuyển quyền, xoá Hộ).
- **Khoảng trống:** spine không có nhật ký nào cho thao tác quản trị. Đổi Vai trò và chuyển quyền lại là ghi trực tiếp từ client (AD-6), nên không đi qua chỗ nào để ghi nhật ký.
- **Đề xuất (AD-6, AD-5):** thêm collection `households/{hid}/audit_log` chỉ-tạo. Thao tác quản trị phải ghi một mục trong cùng batch (Rules kiểm tra), Command cũng ghi vào đây. Quy trình xử lý lộ lọt dữ liệu đặt ở tài liệu vận hành.

### RX-16 — Trạng thái "đang chờ xoá" ở trang xoá công khai mâu thuẫn với "xoá ngay" · **Thấp**
- **Nguồn:** §Đăng nhập › S8 ("đang chờ xoá: Yêu cầu xoá đã ghi nhận ngày …, hoàn tất trong thời hạn…").
- **Khoảng trống:** AD-16 ghi "Xoá tài khoản xoá dữ liệu sống ngay", nên không có trạng thái chờ. UX lại mô tả một yêu cầu xoá chạy bất đồng bộ.
- **Đề xuất (AD-16 hoặc UX):** chọn một. Nếu `deleteAccount` có thể chạy lâu hay lỗi giữa chừng, thêm `deletion_requests/{uid}` (chỉ máy chủ ghi) để S8 đọc trạng thái. Nếu không, bỏ trạng thái này khỏi UX.

### RX-17 — Quy tắc P3 "mọi thao tác bị giới hạn bởi Gói là Command" phá offline-first · **Thấp** (P3, cần chốt trước epic P3)
- **Nguồn:** tài liệu kỹ thuật §10 (giới hạn số Quỹ, Ngân sách, xuất PDF/Excel cho Gói Miễn phí); AD-5.
- **Khoảng trống:** nếu tạo Quỹ hay xuất file bị giới hạn theo Gói, thì theo AD-5 chúng thành Command cần mạng. Điều này trái AD-15 (xuất trên máy, chạy offline) và NFR-1.
- **Đề xuất (Deferred › entitlement):** ghi trước nguyên tắc: client kiểm tra Gói từ `households.plan` trong cache (chỉ máy chủ ghi). Chỉ thao tác cần tin cậy tuyệt đối mới đi qua Command.

### RX-18 — Giới hạn số ảnh và dung lượng ảnh chưa nằm trong Storage Rules · **Thấp**
- **Nguồn:** §State › Ảnh ("Vượt giới hạn số ảnh / dung lượng: chặn trước khi thêm" `[ASSUMPTION số]`); §Sổ giả định (trước kiến trúc).
- **Đề xuất (AD-19):** Storage Rules giới hạn `contentType` ảnh và kích thước mỗi file. Số ảnh tối đa mỗi Giao dịch kiểm tra trong Rules của Firestore (độ dài mảng ảnh). Con số cụ thể lấy từ FeatureFlags.

### RX-19 — Web: xin lưu trữ bền và nguồn dữ liệu cho cảnh báo 24 giờ trên Safari · **Thấp**
- **Nguồn:** §Đồng bộ › Safari iPhone (cảnh báo khi Giao dịch chờ cũ nhất ≥ 24 giờ; "Safari có thể xoá dữ liệu nếu 7 ngày không mở"); Platform › Giới hạn Safari iPhone.
- **Đề xuất (AD-18):** khi khởi động web, gọi `navigator.storage.persist()`. Tuổi của Giao dịch chờ cũ nhất lấy từ journal (RX-02), không lấy từ `updated_at` của document. Nhận biết "đã thêm vào màn hình chính" qua `display-mode: standalone`.

### RX-20 — Cỡ chữ trong app và cỡ chữ hệ thống ghép thế nào; các chỗ được phép kẹp cỡ chữ · **Thấp**
- **Nguồn:** Platform › Khả năng tiếp cận web (3) (trên native mặc định theo cỡ chữ hệ thống); Accessibility (bottom-nav co tối đa 1.3×, chữ trên phím số tối đa 1.5×, nhãn Lưu đổi từ 175%).
- **Khoảng trống:** AD-18 ghi "áp một lần ở gốc; widget không tự nhân cỡ chữ", nhưng không nói giá trị trong app **thay** hay **nhân** với giá trị hệ thống. Kết hợp sai có thể thành 200% × 200%. AD-18 cũng không có cách hợp lệ cho các chỗ UX yêu cầu kẹp cỡ chữ.
- **Đề xuất (AD-18):** giá trị trong app thay giá trị hệ thống; mặc định = hệ thống; giới hạn 200%. Cho phép kẹp cục bộ qua một helper chung, chỉ ở các component có tên trong DESIGN/EXPERIENCE.

### RX-21 — Cài đặt hiển thị theo người dùng/thiết bị chưa có trong đường dẫn · **Thấp**
- **Nguồn:** DESIGN › Colors ("khi Người dùng chọn chế độ tối (FR-25)"); HV-14 (độ trong suốt widget); HV-15 (nhóm thu gọn/mở theo Người dùng).
- **Đề xuất (Đường dẫn Firestore / AD-3 dòng dữ liệu một người dùng):** thêm chế độ sáng/tối/hệ thống và trạng thái thu gọn nhóm vào `users/{uid}`. Độ trong suốt widget vào `users/{uid}/devices/{deviceId}` hoặc LocalStore.

### RX-22 — Font Plus Jakarta Sans phải đóng gói sẵn · **Thấp**
- **Nguồn:** DESIGN › Typography (một họ chữ, đủ dấu tiếng Việt).
- **Khoảng trống:** nếu font được tải lúc chạy (ví dụ package `google_fonts`), lần mở offline và lần mở web đầu tiên sẽ hiện font dự phòng hoặc nhấp nháy, và trang gọi tới một host ngoài.
- **Đề xuất (Conventions):** font là asset trong bundle (400/600/700, có tập ký tự tiếng Việt). Không tải font lúc chạy.

### RX-23 — Thiếu interface `AnalyticsService` · **Thấp**
- **Nguồn:** tài liệu kỹ thuật §7 (bảng interface có `AnalyticsService`); AD-15 (Analytics không chứa số tiền, ghi chú…); Stack có `firebase_analytics`.
- **Khoảng trống:** danh sách `services/` của spine (auth, error_reporter, feature_flags, notifications, widget, push) không có analytics. Nếu không có một điểm duy nhất đi qua, AD-15 không có chỗ để thực thi.
- **Đề xuất (Cây mã nguồn, AD-15):** thêm `services/analytics` với bộ lọc PII giống `ErrorReporter`.

### RX-24 — Xác minh email (UX-Q22) chưa có tác động trong Rules · **Thấp**
- **Nguồn:** §Đăng nhập › Tạo tài khoản email; §Sổ giả định (trước kiến trúc).
- **Đề xuất (AD-6):** ghi rõ: P1 không yêu cầu `email_verified` trong Rules. Nếu PM chọn bắt buộc, chỉ cần thêm một điều kiện Rules, không đổi mô hình dữ liệu.

### RX-25 — Bản ghi đồng ý xử lý dữ liệu chưa có chỗ lưu · **Thấp**
- **Nguồn:** tài liệu kỹ thuật §9 ("Màn hình đồng ý … rút lại được"); HV-21 › Rút lại đồng ý; FR-47 (bằng chứng đồng ý: ai, lúc nào, phiên bản điều khoản — P2).
- **Đề xuất (Đường dẫn Firestore):** thêm `users/{uid}/consents/{id}` (phiên bản điều khoản, thời điểm, hành động). Ghi trong cùng batch với lúc tạo hồ sơ.

### RX-26 — Dữ liệu widget khi bật khoá app và khi Đăng xuất · **Thấp**
- **Nguồn:** HV-14 (khoá bật: "Không hiện số: Mở khoá để xem"; không hiện Quỹ riêng của người khác); §State › App bị khoá.
- **Khoảng trống:** AD-15 nói widget được tạo trên máy từ dữ liệu đọc được. Spine không nói khi khoá đang bật thì **không ghi số** vào kho của `home_widget` (SharedPreferences, không mã hoá), và không nói xoá kho này khi Đăng xuất.
- **Đề xuất (AD-15):** khi khoá đang bật, widget snapshot chỉ chứa cờ "đã khoá". Kho widget được xoá khi Đăng xuất hoặc bị xoá khỏi Hộ.

---

## 2. Quy tắc trong tài liệu kỹ thuật bị spine bỏ hoặc đổi (để chủ dự án xác nhận)

| # | Tài liệu kỹ thuật | Spine | Đánh giá |
|---|---|---|---|
| T-1 | §8 `monthly_summaries/{yyyy-mm}` để giảm lượt đọc | AD-2: không lưu bảng tổng hợp ở P1 | Đổi có chủ ý — **xác nhận** |
| T-2 | §8 collection `funds` (scope, owner_uid) và `transactions.fund_id` | Quỹ là Tài khoản tiền; AD-8: không Giao dịch nào có trường Quỹ | Đổi theo PRD — xác nhận |
| T-3 | §6 Cloud Functions **chỉ** nhận webhook cửa hàng và ngân hàng | AD-5: thêm `redeemInvite`, `deleteAccount`, nhắc Web Push theo lịch (và cần thêm theo RX-03/04/12) | Mở rộng — **xác nhận** |
| T-4 | §9 Rules **chỉ** kiểm tra quyền theo vai trò | AD-6: thêm quyền sở hữu và bất biến toàn vẹn (`deleted_at`, chỉ-tạo cho lần lặp) | Mở rộng — **xác nhận** |
| T-5 | §8 `amount` là số nguyên đơn vị VND | AD-10: đơn vị nhỏ nhất + mã ISO 4217 | Tổng quát hoá, hợp với FR-11 |
| T-6 | §8 hiển thị thời gian theo múi giờ thiết bị **đang xem** | AD-9: gom ngày theo `occurred_on` = ngày theo giờ máy **người ghi** | Đổi ngữ nghĩa — **xác nhận** |
| T-7 | §7 cây mã theo loại (`domain/entities`, `usecases`, `repositories`) | Theo lớp rồi theo tính năng; `ports` | Đổi cấu trúc, không ảnh hưởng quy tắc gốc |
| T-8 | §7 interface `FundRepository` | Không có (Quỹ là `accounts`) | Theo T-2 |
| T-9 | §7 `AnalyticsService` | Không có | Bỏ sót → RX-23 |
| T-10 | §7 DI chọn adapter theo feature flag | AD-14 có `backend_provider`, không nói DI chọn ở `app/` | Nên thêm một dòng ở AD-14 |
| T-11 | §8 `users.default_household_id` | Không có (UX "Hộ gần nhất") | Thấp — có thể để ở LocalStore; xác nhận |
| T-12 | §8 `members.joined_at` | Không liệt kê | Thấp — chi tiết story |
| T-13 | §8 `households/{hid}/inbox` | Backlog: hàng chờ qua Command | Hoãn, khớp |
| T-14 | §9 Secret Manager cho token Casso/SePay và khoá bí mật | Chỉ có "không secret trong app" | Thấp — ghi vào Deferred P3/backlog |
| T-15 | §9 nhật ký thao tác quản trị, quy trình lộ lọt | Không có | Bỏ sót → RX-15 |
| T-16 | §9 màn đồng ý rút lại được | Không có chỗ lưu | Bỏ sót → RX-25 |
| T-17 | §9 xuất và xoá toàn bộ dữ liệu **cả hộ** | Có xoá tài khoản, không có xoá Hộ | Bỏ sót → RX-04 |
| T-18 | §10 Premium theo Hộ, "một người mua cả nhà dùng" | Deferred: Gói đi theo người mua (PRD) | Đổi theo PRD, hoãn P3 |
| T-19 | §10 Gói Miễn phí bị giới hạn Quỹ, Ngân sách, xuất PDF/Excel | P1 không giới hạn; P3 qua Command | Rủi ro P3 → RX-17 |
| T-20 | §11 xuất dữ liệu định kỳ (backup Firestore **hoặc** BigQuery) | AD-16 sao lưu 14 ngày + PITR; BigQuery hoãn | Khớp |

Đã giữ đúng, không cần làm gì: chỉ `data/` và `services/impl/` import SDK; UUID v7; không document reference; xoá mềm; `schema_version`; Chuyển khoản là một bản ghi; `plan` chỉ máy chủ ghi; App Check (spine thêm Storage); Remote Config `backend_provider` + `min_app_version`; Firebase Auth là nguồn danh tính; quy trình chuyển backend 6 bước; không nghiệp vụ trong Rules hay trigger; Analytics không chứa số tiền; Cloudflare Pages/Registrar/Email Routing.

---

## 3. Các `[ASSUMPTION — ghi chú cho kiến trúc]` và mục "trước kiến trúc" trong EXPERIENCE.md

| Giả định | Vị trí | Spine trả lời? | Ghi chú |
|---|---|---|---|
| UX-Q19 (a): bật semantics ngay khi khởi động trên web (**Chặn KT**) | Responsive & Platform; §Sổ giả định | **Có** — AD-18 | Đã đóng |
| UX-Q19 (3): cỡ chữ trong app 100–200% | Responsive & Platform | **Có một phần** — AD-18 | Còn cách ghép với hệ thống → RX-20 |
| Bản nháp form giữ qua khoá app / tải lại web / Android dừng app | §S11 › Bản nháp | **Không** | RX-07 |
| Báo "bản sửa của bạn không được giữ" | §State › Xung đột | **Không**, và AD-12 có thể trái FR-15 | RX-01, RX-02 |
| Chuyển khoản offline vào Quỹ riêng của người khác: Quỹ thật xác định khi đồng bộ | §Đồng bộ; §Sổ giả định | **Có, nhưng khác nghĩa** (máy chủ Quỹ, lúc thấy lần đầu) | RX-06; thêm RX-05 |
| Bị xoá khỏi Hộ: xuất thay đổi chưa đồng bộ ra file | §State | **Một phần** (Deferred chỉ nói làm sạch cache) | RX-09, RX-02 |
| Nhập file là một lần ghi trọn vẹn | §State › Nhập | **Không**, mâu thuẫn AD-5 | RX-03 |
| Xuất file từ dữ liệu trên máy, chạy offline | §State › Xuất | **Có** — AD-15 | Khớp. Thư viện Excel đã ở Deferred |
| Giới hạn số tiền tối đa | §Interaction | **Không** | RX-13 |
| Số ảnh / dung lượng ảnh | §State › Ảnh | **Không** | RX-18 |
| UX-Q22 xác minh email | §Đăng nhập | **Không** | RX-24 |
| Số dư và tổng gồm thay đổi chờ đồng bộ (UX-Q13) | §State › Chờ đồng bộ | **Có, ngầm định** — AD-2 đọc từ cache, mà cache đã gồm lần ghi đang chờ | Khớp |
| Safari: N = 24 giờ | §Đồng bộ | Không thuộc kiến trúc (con số) | Nguồn dữ liệu cho cảnh báo → RX-19 |

**Hành vi UX đã được spine hỗ trợ đủ:** dấu chờ đồng bộ chỉ trên máy người ghi (Firestore `hasPendingWrites` vốn chỉ có trên máy đó; nguồn trạng thái xem RX-02); xoá thắng sửa (AD-12 Rules từ chối ghi vào document có `deleted_at`; còn thiếu cách máy biết, RX-02); đổi Vai trò khi app đang mở (listener delta trên `members`, Rules đọc `members/{auth.uid}`); xuất chạy offline (AD-15); thông báo đẩy và widget không chứa số tiền (AD-15); bản web lần đầu cần mạng và cache nhiều tab (AD-18); ảnh chờ tải lên (AD-19); nhắc Web Push qua Command theo lịch (AD-5).
