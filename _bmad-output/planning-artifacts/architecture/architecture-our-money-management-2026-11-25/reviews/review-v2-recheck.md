---
type: architecture-review
lens: v2-recheck
target: ../ARCHITECTURE-SPINE.md (v2, cập nhật 2026-11-26)
date: 2026-11-26
inputs: review-adversarial.md, review-security-privacy.md, review-rubric.md, reconcile-prd-addendum.md, reconcile-ux-tech.md, review-currency.md  # vòng 1, đã xóa khỏi repo 2026-11-27, còn trong lịch sử git
---

# Kiểm tra lại spine v2

Không bàn lại bốn quyết định của chủ dự án:
- bản có `edited_at` muộn hơn thắng, giới hạn `request.time` + 5 phút;
- mọi thay đổi Thành viên đi qua Command;
- vùng riêng bị xoá cứng khi membership kết thúc;
- bản web host trên Cloudflare Workers Static Assets, đăng nhập Google bằng popup.

Các phát hiện bên dưới chỉ nói về **cách v2 thực hiện** những quyết định này.

## Tóm tắt

| Hạng mục | Số lượng |
| --- | --- |
| Phát hiện Critical/High ở lượt đầu | 39 (adversarial 5C + 11H, security 7H, PRD 5H, UX 5H, rubric 6H). Review currency không xếp mức; 5 mục "contradicted" của nó đều đã đóng |
| Đã đóng | 34 |
| Đóng một phần | 5 (C2, SEC-04, PRV-06, RX-03, R-05) |
| Còn mở | 0 |
| Phát hiện mới do v2 tạo ra | 6 High (H-1..H-6) · 10 Medium · 6 Low; H-7 là phần còn lại của SEC-04, không tính là mới |
| Mermaid | 4 khối đúng cú pháp; có 1 rủi ro nhỏ ở khối triển khai (L-6) |

## 1. Trạng thái các phát hiện Critical/High của lượt đầu

### 1.1 Đã đóng (34)

| Phát hiện | AD đóng nó |
| --- | --- |
| C1 mốc delta | AD-21 |
| C3 / B-03 đổi vùng | AD-22 (còn lỗ mới: H-3, H-4, M-1) |
| C4 mất trường lạ | AD-20, AD-12 |
| C5 bí danh bị ghi ngược | AD-4, AD-20 |
| H1 ghi offline không hiện | AD-21, AD-2 |
| H2 / RX-02 bị từ chối âm thầm | AD-20 |
| H3 ghim hai Quỹ | AD-3, AD-21 |
| H4 tiền tệ phía `pf` | AD-23, AD-3 |
| H5 Chuyển khoản giữa hai Quỹ riêng | AD-3 |
| H6 quyền và trường bất biến | AD-3, AD-12 |
| H7 tỷ giá | AD-10 |
| H8 hai nơi giữ quyền Chủ hộ | AD-5, AD-6 |
| H9 sửa Quy tắc định kỳ | AD-13 (còn lỗ mới: M-5) |
| H10 nhập file | AD-7, AD-20, AD-25 |
| H11 vào lại Hộ | AD-3, AD-23 |
| SEC-01 / A-02 tạo Hộ | AD-5 `createHousehold` |
| SEC-02 định nghĩa Thành viên | AD-6, AD-23 |
| PRV-03 dữ liệu riêng lọt vào sổ chung | AD-3, AD-4 |
| PRV-05 giữ vùng riêng vô hạn | AD-3 (xoá cứng) |
| CMP-07 / B-02 bằng chứng đồng ý | AD-24, AD-17 |
| A-01 / R-02 / RX-01 luật thắng khi xung đột | AD-12, AD-20 (còn lỗ mới: H-1, M-3, M-4) |
| B-01 / RX-04 vòng đời Thành viên và Hộ | AD-5 |
| RX-05 ai nhận được Chuyển khoản vào Quỹ riêng | AD-23 |
| R-01 cache bị GC | AD-2 |
| R-03 ảnh ghi đè Giao dịch | AD-19 |
| R-04 service worker | AD-18 |
| R-06 Crashlytics web | AD-17 |
| Currency C-1..C-5 | Stack, AD-16, Conventions |

### 1.2 Đóng một phần (5)

**C2 — Thành viên đã rời vẫn qua được Rules · còn lại: High.**
- **Đã đóng:** AD-6 định nghĩa Thành viên là `status == active`.
- **Còn hở:** AD-3 yêu cầu "Chuyển vào `pf:{m}` chỉ khi `m` đang `active`". Rules lại **không tra được** `membership_id` → Thành viên, vì Rules chỉ có `auth.uid` (xem H-2).
- **Sửa:** xem H-2.

**SEC-04 — Xác thực khi xoá tài khoản · còn lại: High.**
- **Đã đóng:** AD-5 có `auth_time` ≤ 5 phút và job chạy tiếp được.
- **Còn hở:** ID token còn hạn tới 1 giờ sau khi xoá. Máy khác của người đó vẫn ghi lại được `users/{uid}/…`, nên dữ liệu cá nhân sống lại sau khi đã xoá.
- **Sửa:** `deleteAccount` gọi `revokeRefreshTokens` và ghi `deleted_users/{uid}` (chỉ máy chủ ghi). Rules của `users/{uid}/**` từ chối khi document này tồn tại.

**PRV-06 — Dữ liệu còn trên máy · còn lại: Medium.**
- **Đã đóng:** AD-15 có `allowBackup=false`, chế độ "Máy dùng chung", dọn widget, nhắc và token.
- **Còn hở:**
  - Chờ outbox của các Hộ khác trống có thể kéo dài vô hạn.
  - Outbox giữ dữ liệu của Hộ đã bị xoá khỏi.
  - Mốc delta không được đặt lại.
  - Trên web, `clearPersistence` thất bại khi còn tab khác mở.
  - Spine chưa nói tín hiệu nào kích hoạt việc dọn (`permission-denied` trên `members/{uid}`).
- **Sửa:** xem M-1 và M-2. Thêm: kích hoạt dọn khi listener `members/{uid}` nhận `permission-denied`. Trên web, đóng mọi tab qua `BroadcastChannel`; nếu vẫn lỗi thì xoá IndexedDB của Firestore ở lần khởi động sau.

**RX-03 — Nhập file "cần mạng, ghi trọn vẹn" · còn lại: Medium.**
- **Còn hở:**
  - AD-25 chỉ kiểm tra "cần mạng" lúc bắt đầu. Mất mạng giữa chừng thì các batch còn lại xếp hàng offline trong outbox, đúng điều AD-25 muốn ngăn.
  - Câu UX "Chưa có dòng nào được ghi" không còn đúng, vì nhập bây giờ là nhiều batch, chạy tiếp được.
- **Sửa:** nhập chờ máy chủ xác nhận từng batch rồi mới gửi batch tiếp, và tạm dừng khi mất mạng. Sửa câu UX thành "Đã nhập X/Y dòng — Tiếp tục / Hoàn tác".

**R-05 — Đăng nhập Google trên Safari · còn lại: Low.**
- **Đã đóng:** chủ dự án đã chọn popup.
- **Còn hở:** spine không bắt kiểm thử thủ công trên Safari iPhone, cả ở tab thường lẫn PWA standalone (popup trong PWA standalone hay hỏng). Spine cũng không ghi đường dự phòng: memlog có "Worker proxy `/__/auth` + redirect" nhưng AD-18 thì không.
- **Sửa:** AD-18 thêm hai thứ: kiểm thử bắt buộc trên iPhone ở cả hai chế độ, và đường dự phòng proxy `/__/auth`.

## 2. Phát hiện mới do v2 tạo ra

### High

**H-1 — AD-12: kiểm tra `edited_at` làm "xoá thắng sửa" phụ thuộc thứ tự tới máy chủ.**
- Xoá mềm cũng là một lần `update`, nên phải qua kiểm tra `edited_at`.
- Trường hợp 1: bản sửa (`edited_at` mới hơn) tới trước, bản xoá (cũ hơn) tới sau. Rules từ chối bản xoá, nên **sửa thắng**.
- Trường hợp 2: bản xoá tới trước. Bản sửa bị từ chối, nên **xoá thắng**.
- Kết quả: cùng một cặp thao tác ra hai kết quả khác nhau tuỳ máy nào đồng bộ trước.
- **Sửa:** miễn kiểm tra `edited_at` cho `write_op = delete` trên document còn sống, để xoá luôn thắng bất kể thứ tự.

**H-2 — AD-3 / AD-23: Rules không tra được `pf:{membership_id}` ra Thành viên.**
- Thành viên được lưu theo khoá `members/{uid}`. Rules không truy vấn được theo `membership_id`.
- Vì vậy không thực thi được "Chuyển vào `pf:{m}` chỉ khi `m` đang `active` và `accepts_private_transfers`".
- Thêm một lỗi: khi một người vào lại Hộ, `membership_id` cũ bị ghi đè. Các Chuyển khoản `pf:{m_cũ}` không còn ra được tên người.
- **Sửa:** thêm `households/{hid}/memberships/{membership_id}`, gồm `uid`, `status`, `display_name`, `accepts_private_transfers`, `private_receiving_currency`. Command ghi document này (các trường tự ghi thì chủ `uid` ghi). Rules dùng `get()` theo đúng `m` trong bí danh.

**H-3 — AD-22 với AD-12: không đổi vùng ngược lại được.**
- Lần đổi vùng đầu để lại xác ghi `moved` cùng ID ở vùng cũ.
- Đổi vùng trở lại (ví dụ sửa hàng loạt rồi hoàn tác) cần `create` ở vùng đó. Nhưng document đã tồn tại, nên `create` bị cấm (AD-12), và xác ghi `moved` cũng không khôi phục được (AD-22).
- Kết quả: lần ghi bị từ chối vĩnh viễn.
- **Sửa:** thêm `write_op = move_in`. Thao tác này được ghi đè toàn bộ, chỉ trên document có `moved == true`.

**H-4 — AD-22 với AD-19: ảnh hoá đơn ở lại đường dẫn Storage của sổ chung sau khi Giao dịch thành riêng tư.**
- AD-22 chuyển document `attachments` sang vùng đích.
- Nhưng file ảnh vẫn nằm ở `households/{hid}/attachments/…`, nơi người khác đọc được. Spine không nói ai xoá hay chép file này.
- **Sửa:** khi đổi vùng, service tải ảnh làm ba bước: tải ảnh lên đường dẫn vùng đích từ bản trên máy hoặc bản đã tải về, rồi xoá ngay file ở vùng cũ, rồi mới coi việc chuyển là xong. Storage Rules cho người có quyền sửa Giao dịch xoá file đó.

**H-5 — AD-20 với giới hạn Rules: batch tới 500 thao tác vượt giới hạn 20 lượt `get()`/`exists()` mỗi batch.**
- v2 thêm nhiều lượt tra trong Rules:
  - `exists` cho mỗi tham chiếu Tài khoản tiền (AD-4);
  - `members/{uid}` và Hộ (AD-6);
  - `config/app` (AD-12);
  - `get(rule)` (AD-13);
  - membership của `pf` (H-2).
- Một batch nhập file hoặc sửa hàng loạt chạm hơn khoảng 15 Tài khoản tiền hoặc Quy tắc khác nhau sẽ bị từ chối **cả batch**, lặp lại lần nào cũng vậy.
- **Sửa:** `LedgerWriter` giới hạn batch theo **số document khác nhau mà Rules phải tra** (≤ 16), không chỉ theo 500 thao tác. Thêm test trên Emulator với Hộ có hơn 20 Tài khoản tiền.

**H-6 — AD-3 với AD-21: Chuyển khoản **ra** từ Quỹ riêng của chính mình không có chỗ lưu Quỹ thật lúc tạo.**
- AD-3 nói `transfer_side` chỉ được ghim bởi `PinIncomingPrivateTransfers`, sau khi đã có snapshot từ máy chủ.
- Nhưng khi chủ Quỹ tạo Chuyển khoản `pf:{m}` → sổ chung, họ đã chọn sẵn Quỹ nguồn ở form. Theo AD-3, lựa chọn này không ghi được ngay.
- Kết quả: Số dư Quỹ riêng không đổi khi ghi offline, trái contract test "ghi offline → hiện ngay". Use case ghim sau đó lại đoán Quỹ theo Quỹ nhận mặc định, nên có thể sai Quỹ.
- **Sửa:** phía `pf` mà người tạo sở hữu thì `LedgerWriter` ghi `transfer_side` **cùng batch**. Use case ghim chỉ lo phía do người khác tạo.

**H-7 (phần còn lại của SEC-04) — Token còn hạn ghi lại `users/{uid}` sau khi xoá tài khoản.**
- **Sửa:** như mục SEC-04 ở §1.2.

### Medium

**M-1 — AD-15 với AD-21: `clearPersistence` xoá cache của mọi Hộ, nhưng mốc delta không được đặt lại.**
- Mốc delta lưu ngoài cache, nên nó còn nguyên sau khi cache bị xoá.
- Các Hộ còn lại vì thế chạy tiếp listener từ mốc cũ trên một cache rỗng. Toàn bộ dữ liệu cũ thiếu cho tới lần đối soát định kỳ.
- **Sửa:** mốc lưu theo `hid` và bị xoá cùng cache. Sau `clearPersistence` thì đồng bộ lại toàn bộ.

**M-2 — AD-15 với AD-20: outbox nằm ngoài cache, nên còn giữ dữ liệu của Hộ người dùng đã bị xoá khỏi.**
- Các batch bị từ chối của Hộ đó (số tiền, ghi chú) nằm trên máy vô hạn.
- Ngoài ra, việc chờ "outbox các Hộ khác trống" có thể không bao giờ xong khi máy ở offline.
- **Sửa:**
  - Outbox phân theo `hid`. Khi bị xoá khỏi Hộ, mời người dùng xuất một lần các mục bị từ chối, rồi xoá.
  - Đặt thời hạn chờ cho các Hộ khác. Quá hạn thì báo người dùng thay vì giữ cache vô hạn.

**M-3 — AD-12 với AD-20: không phân loại được lý do bị từ chối, và `rejected_version` có lúc không ghi được.**
- Firestore chỉ trả `permission-denied`. Outbox không biết lần ghi bị từ chối vì thua `edited_at`, vì document đã bị xoá, vì mất quyền, hay vì dữ liệu không hợp lệ. UX lại cần các thông điệp khác nhau cho từng trường hợp.
- Khi bị từ chối vì mất quyền, hoặc vì vùng riêng đã bị xoá cứng, `rejected_version` cũng bị từ chối.
- **Sửa:** sau khi bị từ chối, outbox đọc lại document trên máy chủ và `members/{uid}` để phân loại. Chỉ ghi `rejected_version` khi là trường hợp "thua". Các trường hợp còn lại giữ trên máy, trong danh sách "Không đồng bộ được".

**M-4 — AD-12: đồng hồ máy chạy nhanh hơn 5 phút thì mọi lần sửa đều bị từ chối.**
- Rules từ chối khi `edited_at` vượt `request.time` + 5 phút, và lần nào cũng vậy.
- Kết quả là mọi bản sửa từ máy đó rơi vào "Không đồng bộ được". FR-15 lại yêu cầu "kẹp theo giờ máy chủ" chứ không từ chối.
- **Sửa:** `LedgerWriter` đặt `edited_at` = min(giờ máy, giờ máy chủ ước lượng + 4 phút). Giờ máy chủ ước lượng lấy từ `server_updated_at` của lần ghi gần nhất được xác nhận. Đóng dấu lại khi thử lại.

**M-5 — AD-13: sửa lịch của Quy tắc làm mất vĩnh viễn những lần lặp đã tới hạn mà chưa máy nào sinh.**
- Ví dụ: Quy tắc lặp ngày 5. Ngày 5 không ai mở app. Ngày 8, người dùng đổi lịch sang ngày 10, hiệu lực từ ngày 8.
- Lần lặp ngày 5 bị chặn ở hai chỗ: `occurred_on` < `effective_from`, và `rule_version` không khớp.
- **Sửa:** use case sửa Quy tắc sinh hết các lần lặp đã tới hạn theo version cũ **trước khi** nâng version. Use case này cần mạng và cần snapshot từ máy chủ.

**M-6 — AD-13 với AD-12 / H6: `created_by = rule.created_by` khi máy của người khác sinh lần lặp.**
- Rules cần `created_by == auth.uid` lúc tạo để chống mạo danh. Lần lặp do người khác sinh lại có `created_by` khác `auth.uid`.
- Spine chưa nói ngoại lệ. Nếu không có, Rules hoặc chặn việc sinh, hoặc bỏ luôn kiểm tra mạo danh.
- **Sửa:** Rules cho tạo khi `created_by == auth.uid`, **hoặc** khi `origin == recurring`, `created_by == get(rule).created_by` và `generated_by == auth.uid`.

**M-7 — AD-12 với AD-20: các lần tạo trùng ID xác định bị đẩy vào danh sách lỗi của người dùng.**
- Các trường hợp: hai máy cùng ghim; hai Thành viên cùng sinh một lần lặp; lần lặp đã có xác ghi "bỏ qua"; nhập lại cùng file.
- Rules đều từ chối các lần `create` này. Theo AD-20, chúng hiện trong "Không đồng bộ được" như lỗi thật.
- **Sửa:** lần `create` bị từ chối mà máy chủ đã có document cùng ID xác định thì coi là "đã có", lặng lẽ bỏ khỏi outbox.

**M-8 — AD-8 với AD-3: khôi phục Chuyển khoản vào `pf:{m}` không ghim lại được.**
- Khi người tạo xoá Chuyển khoản, máy của chủ Quỹ dọn `transfer_side` bằng xoá mềm.
- Khi người tạo khôi phục, `PinIncomingPrivateTransfers` gọi `create`. Document đã tồn tại (đã xoá), nên lần ghi bị từ chối.
- **Sửa:** dọn `transfer_side` bằng xoá mềm. Khi bản ghi chính được khôi phục, use case ghim dùng `restore` trên `transfer_side` cũ, giữ nguyên Quỹ.

**M-9 — AD-12: Rules không bắt `server_updated_at == request.time`.**
- Một client lỗi có thể ghi `server_updated_at` cũ. Listener delta của mọi máy bỏ sót lần ghi đó cho tới lần đối soát.
- **Sửa:** thêm `request.resource.data.server_updated_at == request.time` vào danh sách Rules kiểm tra ở AD-12.

**M-10 — AD-22 với AD-12: xác ghi "xoá sạch" bỏ các trường bất biến.**
- AD-22 nói xác ghi chỉ giữ `id`, `moved`, `deleted_at` và các trường của AD-12. Như vậy nó bỏ `created_by`, `created_at`, `kind`.
- AD-12 lại bắt các trường này bất biến. Viết Rules đúng chữ thì mọi lần đổi vùng đều bị từ chối.
- **Sửa:** xác ghi giữ lại `created_by`, `created_at`, `kind`. Hoặc Rules miễn kiểm tra cho `write_op = move_out`.

### Low

**L-1 — AD-8 với AD-19.** AD-8 bắt bản ghi đi kèm ghi cùng batch, nhưng service tải ảnh cập nhật `attachments.status` một mình.
- **Sửa:** thêm "cập nhật trạng thái ảnh" làm ngoại lệ thứ ba trong AD-8.

**L-2 — AD-23.** Rules phải chặn người đã rời tự sửa `display_name` (để đổi tên hiện trên Giao dịch cũ). Rules cũng nên kiểm tra `accepts_private_transfers == true` chỉ khi đã có `default_receiving_fund_id` (dùng `getAfter`).
- **Sửa:** chỉ cho tự ghi khi `status == active`; thêm kiểm tra bằng `getAfter`.

**L-3 — AD-19 và giới hạn 2 lượt đọc của Storage Rules.**
- Vừa đủ hai lượt: `members/{uid}` (đủ cho `status`, `role`, `write_locked`, `membership_id` khớp đường dẫn) và `households/{hid}` (`deleted_at`). Không còn chỗ cho lượt thứ ba.
- Lệnh xoá vùng riêng (AD-3) chưa nói rõ có xoá cả file Storage dưới `private/{membership_id}/attachments/` không.
- **Sửa:** ghi đúng hai lượt đọc này vào AD-19, và thêm tiền tố Storage vào phạm vi xoá của AD-3.

**L-4 — Structural Seed.** Thiếu đường dẫn document job (AD-5) và `memberships/{id}` (nếu nhận H-2).
- **Sửa:** thêm `jobs/{id}` (chỉ máy chủ ghi) và `households/{hid}/memberships/{membership_id}` vào cây đường dẫn.

**L-5 — AD-7.** ID Ngân sách theo `(category_id, nhãn Kỳ)`. Chủ hộ đổi ngày bắt đầu Kỳ thì nhãn đổi theo, nên Ngân sách cũ thành mồ côi hoặc bị trùng.
- **Sửa:** ghi rõ nhãn Kỳ là ngày bắt đầu Kỳ (`YYYY-MM-DD`) theo cài đặt lúc tạo, và đổi cài đặt không đổi ID cũ.

**L-6 — Mermaid.**
- Khối 1 (`flowchart TD`), khối 2 (`flowchart LR`, có `<-->` kèm nhãn) và khối `erDiagram` (quan hệ tự thân `CATEGORY`, nhãn đặt trong ngoặc kép) đều đúng cú pháp.
- Khối triển khai cũng đúng: subgraph có id, `A & B -->`, cạnh nối tới subgraph `GCP`, `---`. Riêng nhãn `DEV[Firebase dev — cùng cấu trúc; Emulator Suite cho CI]` có dấu `;`. Một số bản Mermaid coi `;` là dấu kết thúc câu lệnh, nên nhãn này có thể bị cắt.
- **Sửa:** đặt nhãn trong ngoặc kép, `DEV["Firebase dev — cùng cấu trúc; Emulator Suite cho CI"]`, hoặc thay `;` bằng `,`.
