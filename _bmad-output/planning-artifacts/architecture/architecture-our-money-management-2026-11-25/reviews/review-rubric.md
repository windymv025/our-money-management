---
type: review
target: ../ARCHITECTURE-SPINE.md
rubric: good-spine checklist
reviewed: '2026-11-26'
---

# Review theo checklist — Architecture Spine OurMoney

## Kết luận

**Chưa đạt, cần sửa rồi review lại.** Không có lỗi critical. Khung spine tốt: hai vùng dữ liệu (AD-3/AD-4), Command (AD-5), giao thức ghi (AD-12), tiền và ngày (AD-9/AD-10) đều chặn đúng những chỗ các epic dễ làm lệch nhau. Nhưng còn 6 lỗi high:

- Ba lỗi làm hỏng đúng cam kết offline và đồng bộ: cache Android bị dọn (GC), luật thắng khi xung đột khác FR-15, ghi đè cả document khi ảnh tải xong.
- Ba lỗi ở bản web P1, là đường duy nhất của người dùng iPhone: app shell offline/service worker, đăng nhập redirect trên Safari khi host ở Cloudflare, Crashlytics cho web.

Vùng vận hành mới phủ một phần: chưa có quy tắc cho tiến hoá schema, thứ tự phát hành, giám sát Command và đồng ý CR-1.

| Mức | Số lượng |
| --- | --- |
| Critical | 0 |
| High | 6 |
| Medium | 18 |
| Low | 13 |

## Theo từng tiêu chí

| Tiêu chí | Đánh giá |
| --- | --- |
| Chốt đủ các điểm dễ lệch nhau | Phần lớn đã chốt. Còn thiếu: vòng đời Thành viên, Tag, chống nhập trùng, hình dạng tỷ giá, kho dữ liệu trong bộ nhớ dùng chung, ảnh đính kèm dạng companion (R-03, R-09, R-11, R-13, R-15, R-16, R-21) |
| Rule kiểm tra được và chặn đúng | Phần lớn kiểm tra được. AD-12 khác FR-15; AD-13 không kiểm bằng Rules được; AD-8 mâu thuẫn AD-3 về `transfer_side` (R-02, R-10, R-12) |
| Deferred không gây lệch ngay | Mục "làm sạch cache khi bị xoá khỏi Hộ" ảnh hưởng ngay đăng xuất (FR-1) và cách khởi tạo Firebase (R-17) |
| Tech hiện hành | Phần lớn hợp lý. Crashlytics web chưa xác minh được; TypeScript 7 cần kiểm tra tool; thiếu `firebase_messaging` (R-06, R-35) |
| Capability map | Thiếu CR-1, CR-2 (P1) và các dòng P2 (R-22) |
| Vùng vận hành | Đã có: môi trường, vùng, sao lưu. Còn thiếu một phần hoặc chưa nói: tiến hoá schema/phát hành, giám sát, bí mật/IAM, khôi phục (R-19, R-24, R-33, R-34) |
| Mermaid, placeholder | Ba sơ đồ đúng cú pháp; không còn placeholder template |
| Gọn | Có vài câu là lý do chứ không phải quy tắc; vài AD nên là convention (R-36, R-37) |

## Phát hiện

### High

**R-01 — high — AD-2, AD-18 — Cache Android bị GC làm mất dữ liệu báo cáo.**
- **Vấn đề:** AD-2 dùng listener delta (`server_updated_at > mốc`), nên document cũ không còn thuộc listener đang chạy nào. Trên Android, cache mặc định 100 MB có LRU GC, nên document cũ có thể bị dọn khỏi cache. Khi đó số dư và báo cáo tính từ cache (AD-2) **thiếu Giao dịch mà không có lỗi nào báo ra**. AD-18 chỉ đặt cache không giới hạn cho web.
- **Sửa:** chuyển quy tắc cache vào AD-2 và áp cho mọi nền tảng: "`Settings.persistenceEnabled = true`, `cacheSizeBytes = CACHE_SIZE_UNLIMITED` trên mọi nền tảng; không gọi `clearPersistence` ngoài luồng ở R-17". Thêm một test tích hợp: listener với mốc mới vẫn đọc được document cũ từ cache.

**R-02 — high — AD-12 so với PRD FR-15 — Luật thắng khi xung đột khác PRD.**
- **Vấn đề:** AD-12 ghi "Bản ghi cuối thắng theo từng document", tức bản tới máy chủ sau thì thắng. FR-15 lại yêu cầu bản có **thời điểm sửa trên thiết bị muộn hơn** thắng, kẹp theo giờ máy chủ nếu đồng hồ máy chạy nhanh, và "không bản sửa nào mất hẳn". Hai cách này cho kết quả khác nhau khi hai máy offline đồng bộ không theo thứ tự đã sửa.
- **Thêm một bẫy:** nếu dùng Rules để từ chối bản cũ hơn, cả batch bị từ chối, nên mục Lịch sử sửa đi cùng batch cũng mất. Như vậy lại vi phạm "không bản sửa nào mất hẳn".
- **Sửa:** chọn một trong hai và ghi vào AD-12:
  - (a) Thêm trường `edited_at` (giờ máy). Rules chỉ nhận update khi `min(edited_at, request.time) >= resource.data.edited_at`. Mục Lịch sử sửa ghi **riêng, không cùng batch** và luôn được nhận, nên bản thua vẫn nằm trong Lịch sử sửa.
  - (b) Giữ thứ tự máy chủ và sửa FR-15 qua correct-course.

  Sau đó thêm test Rules cho cả hai thứ tự đồng bộ.

**R-03 — high — AD-12 và AD-19 — Service tải ảnh ghi đè bản sửa của người khác.**
- **Vấn đề:** AD-12 bắt mỗi lần sửa ghi **cả phiên bản mới** của document, kèm Lịch sử sửa. AD-19 để trạng thái `pending_upload` nằm trên chính Giao dịch, nên service tải ảnh chạy nền phải ghi lại Giao dịch. Máy A còn giữ bản cũ thì sẽ ghi đè bản sửa của máy B (mất cập nhật), và Lịch sử sửa có thêm mục rác "đổi trạng thái ảnh".
- **Sửa:** chuyển ảnh thành bản ghi đi kèm: `…/transactions/{id}/attachments/{aid}`, hoặc `…/attachments/{aid}` có `transaction_id`, với `status: pending_upload|uploaded|failed`, `storage_path`. Service tải ảnh **không bao giờ ghi document Giao dịch**, và trạng thái ảnh không sinh Lịch sử sửa. Cập nhật AD-8 (danh sách bản ghi đi kèm) và đường dẫn Firestore.

**R-04 — high — AD-18, FR-21, NFR-1 — Chưa chốt cách bản web chạy offline (service worker).**
- **Vấn đề:** cache Firestore chỉ giữ **dữ liệu**. Muốn bản web mở được khi mất mạng thì app shell (JS, wasm, font, ARB) phải được service worker cache lại. Spine không nói gì về việc này. Service worker mặc định của Flutter web đã bị khai tử. Web Push (AD-5, FR-56) cũng cần service worker của FCM, mà hai service worker cùng scope thì xung đột. `min_app_version` (AD-14) trên web còn phụ thuộc cách service worker cập nhật bản mới.
- **Sửa:** thêm quy tắc vào AD-18: "Một service worker duy nhất (ví dụ Workbox), tự viết, gồm precache app shell và handler `firebase-messaging`. Bản mới được kích hoạt ở lần mở sau. Màn bắt buộc cập nhật trên web gọi `skipWaiting` rồi reload. Build web phải qua kiểm thử 'mở offline sau lần mở đầu'."

**R-05 — high — Seed triển khai (Cloudflare Pages), FR-1, FR-21 — Đăng nhập Google trên Safari.**
- **Vấn đề:** bản web nằm trên tên miền Cloudflare, còn `authDomain` mặc định là `<project>.firebaseapp.com`. `signInWithRedirect` không chạy được trên Safari và iOS vì trình duyệt chặn bộ nhớ bên thứ ba. Popup cũng không ổn khi PWA chạy standalone trên iPhone. Đây đúng là đường đăng nhập của người dùng iPhone ở P1.
- **Sửa:** thêm quy tắc (vào AD-18 hoặc AD mới về web): "`authDomain` = tên miền của bản web; Cloudflare reverse-proxy `/__/auth/*` và `/__/firebase/*` tới `<project>.firebaseapp.com`; dev và preview dùng proxy tương ứng". Thêm kiểm thử thủ công bắt buộc trên Safari iPhone ở chế độ PWA standalone.

**R-06 — high — AD-17, Stack — Crashlytics cho web chưa xác minh được.**
- **Vấn đề:** AD-17 dựa vào "Crashlytics web JS SDK". Theo hiểu biết của reviewer, Firebase Crashlytics không có SDK web chính thức (chỉ có Android, Apple, Flutter, Unity, C++). Phiên bản của SDK này cũng không có trong bảng Stack. Nếu SDK không có, cả quy tắc báo lỗi cho bản web không thực hiện được.
- **Sửa:** xác minh lại. Nếu SDK có thì ghi tên package, phiên bản và trạng thái (GA/preview) vào Stack. Nếu không có, chọn một trong hai:
  - (a) Sentry (`sentry_flutter` hỗ trợ web) đứng sau `ErrorReporter` cho web, hoặc cho cả hai nền tảng;
  - (b) gửi lỗi qua một Command ghi vào Cloud Logging/Error Reporting.

  Ràng buộc lọc PII của AD-15 giữ nguyên.

### Medium

**R-07 — medium — AD-5, AD-12 — Danh sách Command chưa đủ cho P1; thiếu giới hạn tombstone.**
- **Vấn đề:**
  - AD-12 chỉ cho xoá cứng trong Command, nhưng không có Command nào dọn Giao dịch đã xoá mềm quá 30 ngày (FR-14).
  - Chưa có `deleteHousehold` (FR-31).
  - AD-5 có bind FR-6, nhưng chưa nói rời Hộ, xoá Thành viên, chuyển quyền Chủ hộ và thu hồi Lời mời là Command hay ghi thẳng. Hai epic có thể làm khác nhau.
  - Khi đã dọn tombstone, một máy offline lâu hơn khoảng giữ tombstone sẽ không bao giờ thấy bản bị xoá.
- **Sửa:** liệt kê đủ Command của P1 (`purgeDeleted` theo lịch, `deleteHousehold`, cùng quyết định cho từng thao tác ở FR-6). Thêm quy tắc: "mốc của máy cũ hơn `now − purge_horizon` thì đồng bộ lại toàn bộ Hộ đó".

**R-08 — medium — AD-12, NFR-1, SM-5 — Bản ghi offline bị Rules từ chối mất mà không ai biết.**
- **Vấn đề:** ghi offline mà sau đó bị Rules từ chối (vì xoá thắng sửa, Vai trò đã đổi, Hộ đã rời) thì SDK lặng lẽ hoàn tác, nhất là sau khi app khởi động lại. Spine không nói lỗi này đi đâu, nên mỗi tính năng sẽ tự xử lý (hoặc bỏ qua).
- **Sửa:** thêm một quy tắc chung: mọi lần ghi của use case đi qua một `WriteTracker` ở `data/`. Lỗi `permission-denied` khi đồng bộ được báo qua `ErrorReporter` (không kèm PII) và hiện "Không đồng bộ được" cho Giao dịch đó. Payload bị từ chối được giữ trên máy để người dùng ghi lại.

**R-09 — medium — AD-3, AD-6, đường dẫn `members` — Chưa chốt cách biểu diễn vòng đời Thành viên.**
- **Vấn đề:** Rules kiểm "là Thành viên", nhưng chưa nói Thành viên rời Hộ thì document `members/{uid}` bị xoá hay được đánh dấu. Trong khi đó:
  - FR-6 yêu cầu vẫn hiện tên Người tạo đã rời Hộ.
  - FR-31 yêu cầu hiện "Thành viên cũ" sau khi xoá tài khoản.
  - Thành viên trẻ em không bao giờ được chọn làm Chủ hộ.

  Màn sổ, Rules và Command sẽ mỗi nơi tự đoán.
- **Sửa:** thêm quy tắc vào AD-3/AD-6: "`members/{uid}` không bao giờ bị xoá; có `status: active|left|deleted`, `display_name`, `joined_at`. 'Là Thành viên' = `exists && status == 'active'`. `deleteAccount` đặt `status = deleted` và xoá `display_name`, giao diện hiện 'Thành viên cũ'."

**R-10 — medium — AD-3, AD-8 — `transfer_side`: mâu thuẫn batch, chưa có hình dạng, Rules đích còn thiếu.**
- **Vấn đề:**
  - AD-8 bắt bản ghi đi kèm (kể cả `transfer_side`) được ghi, sửa, xoá **trong cùng batch** với bản ghi chính. Nhưng khi B tạo hoặc xoá Chuyển khoản vào Quỹ riêng của A thì B không ghi được vùng riêng của A, và AD-3 lại để máy của A ghim sau.
  - Chưa có hình dạng cho trường hợp **cả hai phía** là Quỹ riêng: Quỹ riêng của mình sang Quỹ riêng khác của mình, hay Quỹ riêng của A sang Quỹ riêng của B.
  - Chưa có Rules từ chối chuyển vào `pf:{uid}` khi `uid` đã rời Hộ (FR-6).
  - Người khác cũng không có tín hiệu nào để biết X có Quỹ riêng hay không (`private/{uid}` chỉ X đọc được).
- **Sửa:**
  - Ghi rõ `transfer_side` là ngoại lệ của luật cùng batch, do máy chủ Quỹ duy trì; `transfer_side` của Chuyển khoản đã xoá thì bỏ qua.
  - Hình dạng `transfer_sides/{txId} = {from_fund_id?, to_fund_id?}`.
  - Chuyển khoản giữa hai Quỹ riêng của cùng một người: chọn đặt ở vùng riêng hay ở sổ chung và ghi rõ.
  - Thêm trường công khai `members/{uid}.has_private_fund`. Rules chỉ cho `to_account_id = pf:{uid}` khi Thành viên đó `active` và `has_private_fund`.

**R-11 — medium — AD-13 so với FR-17 — Giới hạn sinh lần lặp mâu thuẫn chế độ "từ ngày đầu Kỳ".**
- **Vấn đề:** AD-13 "chỉ sinh tới hôm nay", nhưng FR-17 (và addendum `display_mode: from_period_start`) cho lần lặp kế tiếp hiện trước như Giao dịch tương lai, tính vào Số dư.
- **Sửa:** đổi giới hạn sinh thành "tới hôm nay, hoặc tới cuối Kỳ hiện tại nếu `display_mode = from_period_start`". Danh sách sắp tới vẫn chỉ tính, không lưu.

**R-12 — medium — AD-7, AD-13 — Rules không kiểm được quy tắc sinh lần lặp như đang viết.**
- **Vấn đề:**
  - Rules không tính được UUID v5, nên "chỉ cho tạo lần lặp" không phân biệt được lần sinh lại với một lần sửa bình thường (`set` lên document đã có là update).
  - Bỏ qua một lần (FR-17) chưa có cách biểu diễn, nên máy khác có thể sinh lại lần đã bỏ qua.
  - Namespace UUID và chuỗi tên cho v5 chưa được chốt, nên Android, web và iOS sau này có thể sinh ID khác nhau.
- **Sửa:**
  - Chốt hằng namespace và chuỗi tên `"{rule_id}|{YYYY-MM-DD}"`.
  - Máy sinh ghi `write_op = generate`; Rules chỉ nhận `generate` khi `resource == null`.
  - Bỏ qua một lần = tạo tombstone (`deleted_at`) ở đúng ID đó.

**R-13 — medium — AD-10 — Hình dạng tỷ giá chưa đủ để quy đổi nhất quán.**
- **Vấn đề:** "tỷ giá lưu trên chính Giao dịch" chưa nói:
  - tỷ giá theo chiều nào (Tiền chính trên 1 đơn vị ngoại tệ, hay ngược lại);
  - Chuyển khoản USD sang EUR khi Tiền chính là VND cần **hai** tỷ giá (nguồn→đích và sang Tiền chính), nhất là khi tính như Chi (FR-50);
  - số dư ban đầu dùng tỷ giá nào (FR-11).

  Form ghi, nhập FR-57 (cột "tỷ giá") và báo cáo có thể hiểu ngược nhau.
- **Sửa:** chốt các trường:
  - `main_rate` (chuỗi thập phân, Tiền chính trên 1 đơn vị tiền tệ của Giao dịch), có trên mọi Giao dịch không bằng Tiền chính;
  - Chuyển khoản thêm `to_amount` và `transfer_rate` (đích trên 1 đơn vị nguồn); quy đổi sang Tiền chính luôn tính theo phía nguồn;
  - `accounts.opening_main_rate`.

**R-14 — medium — Spine im lặng, FR-11 — Chưa chọn nguồn tỷ giá.**
- **Vấn đề:** PRD FR-11 ghi rõ "nguồn tỷ giá do kiến trúc chọn", nhưng spine không nói gì. Lựa chọn này quyết định có cần Command và secret hay không (AD-5 và quy tắc "không secret trong app").
- **Sửa:** chọn nguồn (API công khai không cần khoá, gọi từ máy; hoặc Command `fetchRates` dùng Secret Manager). Nếu chưa chọn được thì đưa vào Deferred kèm ràng buộc: "nếu cần khoá thì phải đi qua Command".

**R-15 — medium — AD-7, FR-30, FR-57 — Chưa chốt cách chống nhập trùng.**
- **Vấn đề:** FR-30 và FR-57 đòi nhập lại cùng file không tạo Giao dịch trùng. AD-7 nói lần lặp định kỳ là "ngoại lệ duy nhất" của ID tất định, nên hai luồng nhập có thể chọn hai cách khác nhau (ID tất định, trường dấu vân tay, hay so khớp nội dung).
- **Sửa:** chọn một cách, ví dụ `import_key` = hash của dòng đã chuẩn hoá, lưu trên Giao dịch và kiểm trước khi ghi. Nếu chọn UUID v5 cho dòng nhập thì sửa AD-7 để có hai ngoại lệ.

**R-16 — medium — AD-8, đường dẫn Firestore — Chưa chốt mô hình Tag.**
- **Vấn đề:** Tag có mặt ở FR-14, FR-16, FR-25, FR-52 và FR-57, nhưng không có trong đường dẫn hay hình dạng Giao dịch. Mẫu, lọc, sửa hàng loạt và nhập có thể chọn khác nhau: chuỗi tự do hay thực thể có ID, có phân biệt hoa thường hay không.
- **Sửa:** thêm vào AD-8: "`tags: [string]` trên Giao dịch và Mẫu; so khớp theo khoá đã chuẩn hoá (trim, NFC, lowercase); không có collection Tag ở P1".

**R-17 — medium — Deferred "làm sạch cache khi bị xoá khỏi Hộ" — Mục này ảnh hưởng ngay bây giờ, không để sau được.**
- **Vấn đề:** FR-1 (đăng xuất xoá dữ liệu Hộ trên máy và không bao giờ âm thầm xoá thay đổi chưa đồng bộ) cũng cần đúng quyết định này. Người dùng thuộc nhiều Hộ (FR-3) cũng vậy. `clearPersistence` xoá tất cả cùng lúc, nên cách tránh duy nhất có thể là **mỗi Hộ một FirebaseApp đặt tên riêng** (cache riêng). Đó là quyết định ở mức bootstrap và DI, không phải mức story.
- **Sửa:** chốt ngay. Hoặc "mỗi Hộ đang mở = một FirebaseApp riêng; rời hay bị xoá khỏi Hộ thì terminate và xoá cache của app đó", hoặc "một cache; đăng xuất hay bị xoá khỏi Hộ chỉ xoá cache khi mọi Hộ không còn ghi chưa đồng bộ". Ghi vào AD-2.

**R-18 — medium — AD-6, AD-12 — Rules chưa ép các trường toàn vẹn.**
- **Vấn đề:** AD-12 yêu cầu app đặt `server_updated_at = serverTimestamp()`, `updated_by` và `schema_version`, nhưng AD-6 không bắt Rules kiểm các trường này. Một client sai (hoặc bị can thiệp) ghi `server_updated_at` cũ thì listener delta của mọi máy bỏ qua thay đổi đó.
- **Sửa:** thêm vào AD-6: "Rules kiểm tra `request.resource.data.server_updated_at == request.time`, `updated_by == request.auth.uid`, `created_by` không đổi sau khi tạo, `schema_version >= min_schema_version`". Mỗi điều kiện có test trên Emulator.

**R-19 — medium — Vận hành: tiến hoá schema và thứ tự phát hành chưa có quy tắc.**
- **Vấn đề:** có `schema_version` và `min_app_version`, nhưng không có quy tắc nào về:
  - mapper đọc những phiên bản nào;
  - ai backfill dữ liệu cũ;
  - thứ tự deploy Rules, Functions, app (siết Rules có thể từ chối hàng đợi offline của bản app cũ);
  - cách đánh số phiên bản để so `min_app_version` trên Android và web.
- **Sửa:** thêm AD hoặc convention "Phát hành và tiến hoá schema":
  - mapper đọc phiên bản N−1 và N, ghi N;
  - Rules nhận N−1 trong ít nhất một chu kỳ phát hành;
  - thứ tự deploy: Rules (nới) → Functions → client → nâng `min_app_version` → Rules (siết);
  - backfill bằng script admin có ghi lại;
  - `min_app_version` so theo build number.

**R-20 — medium — AD-5, Command `redeemInvite` — Mã mời có thể bị dò.**
- **Vấn đề:** Lời mời dạng mã (FR-4) cho người ngoài vào Hộ, nhưng chưa có ràng buộc về độ dài và entropy của mã, giới hạn số lần thử, dùng một lần trong transaction, hay cách tra mã khi người được mời chưa biết `hid`.
- **Sửa:** thêm vào AD-5:
  - mã ≥ 10 ký tự từ bảng chữ không dễ nhầm (hoặc token ≥ 128 bit trong link);
  - `invite_codes/{code}` ở cấp gốc, chỉ máy chủ đọc;
  - giới hạn số lần thử theo uid và theo IP;
  - kiểm hết hạn và đã dùng trong cùng transaction với việc tạo `members`.

**R-21 — medium — AD-2 — Chưa chốt một kho dữ liệu trong bộ nhớ dùng chung.**
- **Vấn đề:** AD-2 ghi "màn hình và báo cáo đọc từ cache" nhưng không nói các tính năng lấy danh sách entity bằng cách nào. Nếu mỗi tính năng tự query cache thì đúng là "mỗi tính năng tự viết query riêng" (điều AD-2 muốn chặn). Trên web, query cache IndexedDB với hàng chục nghìn document cũng chậm (NFR-5).
- **Sửa:** thêm quy tắc: "Mỗi Hộ đang mở có đúng một `HouseholdStore` ở `data/` (nạp từ cache một lần, cập nhật bằng listener delta) phát ra snapshot entity đã gộp theo người xem (AD-4). Repository và hàm thuần chỉ đọc từ snapshot này."

**R-22 — medium — Capability map — Thiếu CR-1, CR-2 và các dòng P2.**
- **Vấn đề:**
  - CR-1 (đồng ý xử lý dữ liệu, lưu bằng chứng: ai, lúc nào, phiên bản điều khoản) là **P1** nhưng không có ở đâu, kể cả đường dẫn lưu.
  - CR-2 (trang chính sách tối thiểu ở P1) chỉ có ngầm trong Pages.
  - Thiếu các dòng FR-28, FR-29, FR-32, FR-48, FR-49 và CR-5..CR-8 (P2).
- **Sửa:**
  - Thêm dòng CR-1 với `users/{uid}/consents/{id}`: chỉ tạo, không sửa hay xoá (Rules), có `terms_version`, `granted_at`/`revoked_at`. Rút đồng ý thì đi qua `deleteAccount`.
  - Thêm dòng CR-2, CR-3, CR-10.
  - Thêm các dòng P2, kèm AD áp dụng hoặc đưa vào Deferred.

**R-23 — medium — AD-18, NFR-1 — Safari có thể xoá dữ liệu bản web.**
- **Vấn đề:** Safari có thể xoá IndexedDB của trang web không được dùng 7 ngày, trừ khi đã thêm vào màn hình chính. Mất IndexedDB là mất cả ghi chưa đồng bộ, đúng với người dùng iPhone ở P1.
- **Sửa:** thêm vào AD-18:
  - gọi `navigator.storage.persist()` khi khởi động;
  - trên iOS, khuyến nghị thêm vào màn hình chính (cũng là điều kiện để có Web Push);
  - cảnh báo khi có ghi chưa đồng bộ quá N giờ.

**R-24 — medium — AD-17, Conventions — Phần quan sát chưa phủ Command và chỉ số thành công.**
- **Vấn đề:**
  - Chưa có giám sát hay cảnh báo cho Cloud Functions (tỷ lệ lỗi `redeemInvite`, `deleteAccount`, `sendDueReminders`).
  - Chưa có convention đặt tên sự kiện Analytics, trong khi SM-2, SM-3, SM-6 (trung vị thời gian ghi) và SM-5 cần sự kiện thống nhất giữa các tính năng.
- **Sửa:**
  - Thêm dòng convention "Sự kiện Analytics": `snake_case`, danh sách sự kiện bắt buộc (`transaction_saved{source, duration_ms}`, `sync_write_rejected`…), không kèm PII theo AD-15.
  - Thêm vào AD-17: log có cấu trúc trong Functions, cảnh báo Cloud Monitoring khi tỷ lệ lỗi Command vượt ngưỡng.

### Low

**R-25 — low — Sơ đồ paradigm và cây mã — Interface dịch vụ nằm ở hai chỗ.**
- **Vấn đề:** cây mã đặt "ports (repository + service interface)" trong `domain/`, nhưng sơ đồ và cây cũng có `services/` chứa interface, với mũi tên `services/ → domain/`. Nếu use case cần `ErrorReporter` hay `FeatureFlags` thì không rõ phải import từ đâu.
- **Sửa:** chọn một chỗ. Ví dụ mọi interface nằm ở `domain/ports/`, còn `services/` chỉ chứa `impl/`. Sửa sơ đồ cho khớp.

**R-26 — low — AD-9, Conventions — Kiểu dữ liệu `occurred_at` chưa rõ; AD-9 thiếu bind.**
- **Vấn đề:** `occurred_at` ghi "UTC ISO 8601" nhưng không rõ là chuỗi hay Timestamp, trong khi `server_updated_at` phải là Timestamp. AD-9 cũng chưa bind FR-9 và FR-53 (chu kỳ sao kê, phần Trả góp đến hạn).
- **Sửa:** ghi rõ kiểu Firestore của từng trường thời gian. Thêm FR-9 và FR-53 vào bind của AD-9 (chu kỳ sao kê tính theo `occurred_on`).

**R-27 — low — AD-8, AD-12 — Batch vượt giới hạn 500 thao tác.**
- **Vấn đề:** sửa hàng loạt "chọn tất cả kết quả" (FR-52) và nhập file (FR-30, FR-57) mỗi Giao dịch cần 2–4 thao tác, nên dễ vượt giới hạn 500 thao tác của một batch Firestore.
- **Sửa:** thêm quy tắc: "đơn vị nguyên tử = một Giao dịch và các bản ghi đi kèm; thao tác hàng loạt chia thành batch ≤ 450 thao tác, không bao giờ cắt ngang một Giao dịch".

**R-28 — low — Đường dẫn `users/{uid}/note_suggestions` — Gợi ý ghi chú lưu sai chỗ.**
- **Vấn đề:** gợi ý ghi chú là dữ liệu suy ra từ Giao dịch (trái tinh thần AD-11). Chúng cũng không gắn với Hộ, nên ghi chú của Hộ A hiện làm gợi ý ở Hộ B.
- **Sửa:** tính gợi ý từ snapshot (R-21). Chỉ lưu `note_suggestions_reset_at` theo từng cặp (uid, hid).

**R-29 — low — Đường dẫn `accounts` — Tên trường liên kết của thẻ chưa chốt.**
- **Vấn đề:** chỉ có `billing_account_id…`. Thẻ ghi nợ trừ vào tài khoản liên kết (FR-7), còn thẻ tín dụng có Tài khoản tiền thanh toán (FR-9). Tính số dư và nhập file cần đúng tên trường.
- **Sửa:** chốt hai trường `linked_account_id` (thẻ ghi nợ) và `payment_account_id` (thẻ tín dụng).

**R-30 — low — Conventions — Chưa chốt đường dẫn deep link.**
- **Vấn đề:** link Lời mời (FR-4), link xoá tài khoản công khai (khai với Google Play, phải giữ cố định) và đích khi chạm widget hay thông báo chưa có đường dẫn chung.
- **Sửa:** thêm dòng convention "Route công khai cố định": `/invite/{token}`, `/delete-account`, `/tx/new?kind=`.

**R-31 — low — AD-16 — Sao lưu chưa phủ ảnh và Auth; chưa có quy trình khôi phục.**
- **Vấn đề:**
  - Cloud Storage (ảnh) và Firebase Auth không nằm trong bản sao lưu Firestore.
  - Chưa có quy trình khôi phục: restore tạo database mới, trong khi app dùng `(default)`.
  - Chưa có RTO.
- **Sửa:**
  - Bật soft delete hoặc versioning cho bucket, hoặc ghi rõ "ảnh không được sao lưu".
  - Ghi cách export người dùng Auth.
  - Thêm một dòng runbook khôi phục và RTO, hoặc đưa vào Deferred kèm hạn trước P2.

**R-32 — low — AD-15, NFR-6 — Cache trên máy không mã hoá.**
- **Vấn đề:** cache Firestore trên máy không được mã hoá, và spine không nói gì về điều này.
- **Sửa:** thêm một câu: "dữ liệu trên máy dựa vào mã hoá của hệ điều hành và khoá app (FR-2); không tự mã hoá cache".

**R-33 — low — Bảo mật vận hành — Chưa có quy tắc về secret, IAM và nhật ký quản trị.**
- **Vấn đề:** chưa có quy tắc về secret của Functions (Secret Manager), ai có quyền IAM trên prod, và nhật ký thao tác quản trị CR-5 (P2). Cũng không có mục nào trong Deferred.
- **Sửa:** thêm dòng convention "Secret ở Secret Manager; IAM prod chỉ cho chủ sản phẩm". Thêm CR-5 vào Deferred (P2, dùng Cloud Audit Logs).

**R-34 — low — Seed triển khai — Sơ đồ thiếu một số đường đi.**
- **Vấn đề:** sơ đồ thiếu đường Web Push (FN → FCM → trình duyệt), Remote Config tới client, và Storage Rules đọc Firestore. ERD thiếu TEMPLATE, CURRENCY và ảnh đính kèm (sau R-03). Cú pháp vẫn đúng.
- **Sửa:** bổ sung các cạnh và thực thể này.

**R-35 — low — Stack — Thiếu package và cần kiểm tra TypeScript 7.**
- **Vấn đề:**
  - TypeScript 7.0.2 là bản compiler viết lại bằng Go; `typescript-eslint` và ts-jest có thể chưa hỗ trợ.
  - FCM Web Push là P1 (AD-5) nhưng `firebase_messaging` không có trong Stack.
  - Khoá PIN (FR-2) chưa có package lưu trữ an toàn (`flutter_secure_storage`).
- **Sửa:** xác nhận toolchain chạy được với TS 7, nếu không thì ghim TS 6.x cho `functions/`. Thêm `firebase_messaging` và package lưu PIN vào Stack.

**R-36 — low — Gọn — Một số câu là lý do, không phải quy tắc.**
- **Vấn đề:** các câu sau là lý do hoặc hướng dẫn công cụ:
  - AD-2: "Các hàm này không biết nguồn dữ liệu, nên một adapter SQLite có thể thay về sau…" và "(đọc cache không tốn phí)";
  - AD-17: "vì plugin Flutter không hỗ trợ web";
  - AD-1: "Ghi đè skill `flutter-apply-architecture-best-practices`…" (đây là hướng dẫn cho agent).
- **Sửa:** xoá các câu lý do. Chuyển dòng ghi đè skill sang quy tắc agent (AGENTS.md) hoặc bảng Conventions.

**R-37 — low — Mức độ trừu tượng — Một số phần nên là convention hoặc seed.**
- **Vấn đề:**
  - AD-18: "bật semantics khi khởi động" và "`textScaler` ở gốc app" là việc làm một lần ở bootstrap, nên thuộc Conventions hoặc seed `app/`.
  - AD-17: phần `ErrorReporter` là convention; chỉ phần chọn nền tảng báo lỗi là quyết định.
- **Sửa:** chuyển các phần này sang Conventions. Giữ AD-18 cho runtime web (cache, service worker R-04, auth R-05, lưu trữ bền R-23).
