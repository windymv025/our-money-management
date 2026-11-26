---
type: review
lens: 'bảo mật, quyền riêng tư, tuân thủ (dữ liệu tài chính)'
target: ../ARCHITECTURE-SPINE.md
against:
  - ../../../prds/prd-our-money-management-2026-11-24/prd.md (§7 CR-1..CR-10, FR-1, FR-2, FR-5, FR-6, FR-13, FR-19, FR-22, FR-31, FR-47, FR-56)
  - ../../../prds/prd-our-money-management-2026-11-24/addendum.md (§3, §4, §10)
  - ../../../ux-designs/ux-our-money-management-2026-11-24/EXPERIENCE.md (HV-21, transaction-row, nhãn Quỹ riêng)
  - ../../../../../docs/tong-quan-ky-thuat.md (§9)
date: 2026-11-26
summary: '0 critical, 7 high, 13 medium, 9 low'
---

# Review bảo mật, quyền riêng tư và tuân thủ — Architecture Spine OurMoney

## Kết luận nhanh

Hướng chính của spine đúng: tách vùng riêng `households/{hid}/private/{uid}/` là cách duy nhất để Security Rules (vốn chỉ cho/chặn đọc **cả document**) giữ kín Quỹ riêng, và bí danh `pf:{uid}` tránh lộ ID Quỹ thật. Phần lớn các AD **thực thi được** bằng Rules mà không cần nghiệp vụ. Nhưng có bốn loại lỗ hổng cần sửa trước khi dựng khung:

1. **Mâu thuẫn trong spine dẫn tới lỗ tự cấp quyền:** `members` "chỉ Command tạo" nhưng tạo Hộ không phải Command; "còn là Thành viên" chưa được định nghĩa trong khi UX cần giữ tên người đã rời (SEC-01, SEC-02).
2. **Rules mới chặn *ai được ghi* `pf:`, chưa chặn *dữ liệu riêng lọt vào sổ chung*** — đúng điều PRD đòi "thực thi ở máy chủ" (PRV-03).
3. **Vòng đời dữ liệu:** xoá tài khoản thiếu xác thực lại và để token còn hạn ghi lại dữ liệu; vùng riêng sau khi rời/xoá bị giữ vô hạn mà chủ thể không truy cập được; dữ liệu còn trên máy (web cache không giới hạn, Android Auto Backup) (SEC-04, PRV-05, PRV-06).
4. **Tuân thủ không có chỗ trong kiến trúc:** bằng chứng đồng ý (CR-1, P1), kiểm kê bên xử lý/chuyển ra nước ngoài (CR-6), nhật ký thao tác quản trị (CR-5), xoá lại sau khôi phục sao lưu (CMP-07, CMP-17..CMP-20).

Không có phát hiện mức critical vì chưa có mã; SEC-01 sẽ thành critical nếu được giải bằng cách nới Rules cho người dùng tự tạo `members`.

## 1. Rules có thực thi được từng AD không

| Cơ chế (AD) | Thực thi bằng Rules? | Ghi chú |
| --- | --- | --- |
| Thành viên qua `get(members/{auth.uid})` (AD-6) | Có | 1 lượt đọc tính phí mỗi request (được cache trong request). Cần định nghĩa "đang là Thành viên" (SEC-02) và lối khởi tạo Hộ (SEC-01). |
| Chỉ kiểm tra Vai trò (AD-6) | Có | `role in [...]`, `write_locked == false`. |
| Vùng riêng (AD-3) | Có | `request.auth.uid == uid && isActiveMember(hid)`. Rule **đọc** của vùng riêng không được tham chiếu `resource.data` (để từ chối như nhau dù document có tồn tại hay không, tránh dò sự tồn tại). |
| `pf:{uid}` trên Chuyển khoản (AD-3) | Có, nhưng chưa đủ | So chuỗi `'pf:' + request.auth.uid` được. Phải kiểm tra **cả** `resource.data` (bản cũ) **và** `request.resource.data` (bản mới), nếu không người tạo Chuyển khoản *vào* `pf:B` có thể sửa nó thành Chuyển khoản *ra* `pf:B`. Thiếu kiểm tra `kind` và kiểm tra ID thật (PRV-03). |
| Lần lặp định kỳ chỉ tạo (AD-13) | Một phần | Rules không phân biệt được "máy sinh lại" với "Người dùng sửa lần lặp" nếu không có dấu hiệu trên lần ghi (SEC-10). |
| Xoá thắng sửa + ngoại lệ khôi phục (AD-12) | Có | `resource.data.deleted_at != null` → chỉ cho phép khi `request.resource.data.deleted_at == null && diff(resource.data).affectedKeys().hasOnly([...trường meta])`. Quyền khôi phục phải bằng quyền xoá. |
| Trường chỉ máy chủ ghi (AD-6) | Có | `affectedKeys().hasAny([...])` → từ chối. Cần danh sách trắng theo collection (SEC-09). |
| Bản ghi đi kèm trong cùng batch (AD-8) | **Không** trong mọi trường hợp | Khi bản ghi chính ở sổ chung do A sửa/xoá nhưng bản ghi đi kèm (`transfer_side`, Lịch sử sửa "dính Quỹ riêng") nằm trong vùng riêng của B, A không ghi được vào đó (SEC-08). |
| Lịch sử sửa có trong cùng batch | Có (tuỳ chọn) | `existsAfter(/history/$(id))`; tốn thêm lượt truy cập document. |
| Storage Rules kiểm tra Firestore (AD-19) | Có | `firestore.get()/exists()` liên dịch vụ: phải cấp quyền cho Storage đọc Firestore, mỗi lần tính phí đọc. Không chặn được URL tải xuống có token (PRV-11). |
| Rules cần nghiệp vụ? | Không, nếu sửa theo review này | Giới hạn Gói (P3) đã ở Command. Chuyển quyền Chủ hộ cần `getAfter()` để giữ bất biến "đúng một Chủ hộ" — đây là toàn vẹn, không phải nghiệp vụ. |

## 2. Lộ siêu dữ liệu Quỹ riêng qua sổ chung

PRD FR-13 **chấp nhận có chủ đích**: người khác thấy mọi Chuyển khoản vào/ra Quỹ riêng (số tiền, ngày, Tài khoản tiền phía bên kia, Người tạo) với nhãn "Quỹ riêng của <tên>". Như vậy họ suy ra được **dòng tiền ròng giữa sổ chung và Quỹ riêng của từng người** (cận dưới, không phải Số dư, vì Thu/Chi bên trong bị ẩn). Mức này chấp nhận được theo PRD. Những phần **vượt** điều PRD đã chấp nhận, hoặc PRD chưa nói tới, được nêu ở PRV-03 (Chuyển khoản giữa hai Quỹ riêng của cùng một người, ID thật) và PRV-16 (ghi chú, ảnh, tiền tệ, dấu định kỳ, phí, `occurred_at` chính xác tới giây).

## 3. Phát hiện

Định dạng: **ID — mức — AD liên quan.** Vấn đề, rồi sửa cụ thể ở mức AD.

---

### SEC-01 — High — AD-5, AD-6, FR-3

**Vấn đề.** AD-6: "`members` chỉ được tạo bởi Command". AD-5 liệt kê Command (`redeemInvite`, `deleteAccount`, Web Push) và nói "mọi ghi khác ghi thẳng Firestore". Tạo Hộ (FR-3) phải tạo `members/{creator}` với `role = owner`, nhưng không có Command `createHousehold`. Người dựng khung sẽ phải chọn: hoặc thêm Command (spine không có), hoặc nới Rules cho người dùng tự tạo `members/{auth.uid}`. Nếu nới kiểu `allow create: if request.auth.uid == uid && request.resource.data.role == 'owner'`, **bất kỳ ai biết `hid` cũng tự thành Chủ hộ của Hộ đó** và đọc toàn bộ sổ chung. UUID v7 có 74 bit ngẫu nhiên nên khó đoán, nhưng `hid` lộ qua link mời, log, ảnh chụp màn hình — không được coi là bí mật.

**Sửa (AD-5/AD-6).** Chọn một trong hai và ghi rõ vào spine:
- (a) Thêm `createHousehold` vào danh sách Command của AD-5 (cần mạng; hợp lý vì tạo Hộ diễn ra một lần, lúc vừa đăng nhập, đã có mạng). **Khuyến nghị.**
- (b) Giữ ghi offline, nhưng Rules cho tạo `members/{uid}` chỉ khi **cùng batch** tạo Hộ: `request.auth.uid == uid && !exists(/households/$(hid)) && getAfter(/households/$(hid)).data.owner_uid == uid && request.resource.data.role == 'owner'`, và Rules của `households/{hid}` cho `create` chỉ khi `existsAfter(members/{auth.uid})`. Thêm test Emulator: người ngoài tạo `members` trong Hộ đã có → bị từ chối.

---

### SEC-02 — High — AD-3, AD-6, FR-6, UX HV-21

**Vấn đề.** AD-3 nói vùng riêng chỉ đọc được "khi còn là Thành viên", và mọi đọc sổ chung dựa vào `members/{auth.uid}`. Nhưng spine chưa định nghĩa "còn là Thành viên" là gì. UX (transaction-row) yêu cầu "người đã rời Hộ **giữ tên**" trên Giao dịch cũ — cách tự nhiên là giữ document `members/{uid}` với `status = left`. Nếu Rules kiểm tra `exists(members/{uid})` hay chỉ kiểm tra `role`, **người đã rời hoặc bị xoá vẫn đọc toàn bộ sổ chung và vùng riêng**.

**Sửa (AD-3/AD-6).** Ghi vào AD-6:
- "Đang là Thành viên" ⇔ `get(members/{auth.uid}).data.status == 'active'`. Một hàm `isActiveMember(hid)` duy nhất trong `firestore.rules` và `storage.rules`; cấm dùng `exists(members/…)`.
- Hoặc tách hẳn: rời/bị xoá thì **xoá** `members/{uid}` và ghi tên hiển thị vào `households/{hid}/former_members/{uid}` (chỉ `display_name`, `left_at`) — chỉ Command hoặc batch rời Hộ ghi.
- Test Emulator bắt buộc: người đã rời đọc sổ chung, đọc vùng riêng của chính mình, đọc Storage → đều bị từ chối.

---

### PRV-03 — High — AD-3, AD-4, AD-6, FR-13

**Vấn đề.** Rules ở AD-3 chỉ kiểm tra *ai* được ghi `pf:{uid}`. Không có rule nào ngăn **dữ liệu riêng lọt vào sổ chung** do lỗi client hoặc client bị can thiệp — trong khi PRD đòi riêng tư Quỹ riêng "thực thi ở máy chủ". Cụ thể:
1. Thu/Chi (`kind != transfer`) có `account_id = pf:{uid}` hoặc có ID thật của một Quỹ riêng vẫn ghi được vào `households/{hid}/transactions` → số tiền, ghi chú, Danh mục của Chi trong Quỹ riêng hiện cho cả Hộ.
2. Chuyển khoản mang **ID thật** của Quỹ riêng thay vì bí danh vẫn hợp lệ → lộ đúng điều AD-3 "Prevents" (dòng tiền theo từng Quỹ). ID là UUID v7 nên còn lộ cả **thời điểm tạo Quỹ**.
3. Chuyển khoản giữa **hai Quỹ riêng của cùng một người** (`pf:A → pf:A`) theo AD-3 nằm ở sổ chung. Nó không đổi Số dư nào người khác thấy, nhưng cho cả Hộ biết A có nhiều Quỹ riêng và chuyển bao nhiêu giữa chúng — trái với UX ("số Quỹ riêng không bị lộ").

**Sửa (AD-3/AD-6).** Thêm vào AD-6 các bất biến Rules của `households/{hid}/transactions/{id}` (áp cho cả bản mới và bản cũ khi update/delete):
- `kind != 'transfer'` ⇒ `account_id` **không** bắt đầu bằng `pf:` **và** `exists(/households/$(hid)/accounts/$(account_id))` (hoặc `existsAfter` khi tạo Tài khoản tiền trong cùng batch).
- `kind == 'transfer'` ⇒ mỗi phía hoặc khớp `^pf:[A-Za-z0-9]+$`, hoặc `existsAfter(/households/$(hid)/accounts/$(id))`. Như vậy ID thật của Quỹ riêng (chỉ có trong vùng riêng) **không thể** xuất hiện ở sổ chung.
- Cấm `account_id == to_account_id` khi cả hai là `pf:` của cùng một người; AD-3 thêm: "Chuyển khoản giữa hai Quỹ riêng của cùng một người nằm **trong vùng riêng** (`private/{uid}/transactions`), không ở sổ chung."
- Trong vùng riêng, cấm document `kind == 'transfer'` có phía ngoài vùng riêng (chuyển khoản có phía chung phải ở sổ chung).
- Ghi chú ở `domain/`: kiểm thử contract cho adapter Firestore khẳng định không bao giờ ghi ID thật của Quỹ riêng vào đường dẫn sổ chung.

---

### SEC-04 — High — AD-5, FR-31, CR-10

**Vấn đề.** `deleteAccount` dùng chung cho app và trang web công khai, nhưng spine không nói cách xác thực người yêu cầu.
1. Admin SDK `deleteUser()` **không** đòi đăng nhập gần đây (khác `user.delete()` phía client). Một phiên đăng nhập bị chiếm, hay máy dùng chung còn đăng nhập, xoá được tài khoản và — với Hộ chỉ một người — **cả Hộ, ngay lập tức, không đảo ngược** (AD-16: "xoá dữ liệu sống ngay").
2. ID token Firebase còn hạn tới 1 giờ sau khi xoá người dùng; Rules không kiểm tra thu hồi. Máy khác của người đó (đang offline, có ghi chờ) có thể **ghi lại** `users/{uid}/…` (rule chỉ cần `auth.uid == uid`) sau khi Command đã xoá → dữ liệu cá nhân "sống lại".
3. Trang công khai trên Cloudflare Pages là bề mặt XSS/clickjacking: lấy được token là xoá được tài khoản.
4. Spine không nói Command chạy dài (xoá nhiều document, nhiều Hộ, Storage) xử lý thế nào khi timeout giữa chừng.

**Sửa (AD-5).** Thêm mục "Command xoá" vào AD-5:
- Command kiểm tra `auth_time` trong ID token ≤ 5 phút; client ép đăng nhập lại (Google hoặc mật khẩu) ngay trước bước 2. Bật `enforceAppCheck` và `consumeAppCheckToken` (chống phát lại).
- Thứ tự: ghi `deleted_users/{uid}` (tombstone, chỉ máy chủ ghi) → `revokeRefreshTokens(uid)` → xoá dữ liệu → xoá người dùng Auth. Rules của `users/{uid}/**` và vùng riêng thêm `!exists(/deleted_users/$(request.auth.uid))`.
- Xoá chạy như **job tiếp tục được**: document `deletion_jobs/{uid}` lưu tiến độ; Command trả về ngay, phần còn lại chạy qua Cloud Tasks hoặc scheduled function cho tới khi xong; xoá lặp lại an toàn (idempotent).
- Gửi email xác nhận đã xoá tới địa chỉ đăng nhập. Cân nhắc (cần PRD chốt): khoá tài khoản ngay, xoá cứng sau N ngày có link huỷ — Google Play chấp nhận nếu công bố; nếu không chọn thì ghi rõ trong AD-16 là chấp nhận rủi ro mất dữ liệu khi bị chiếm tài khoản.
- Trang xoá công khai: CSP chặt, `frame-ancestors 'none'`, không script bên thứ ba (xem SEC-25); trỏ vào project `prod` và đã đăng ký App Check.

---

### PRV-05 — High — AD-3, AD-16, FR-6, FR-31, Luật 91/2025 (quyền truy cập, xoá; giới hạn lưu trữ)

**Vấn đề.** Theo AD-3 và UX HV-21, khi một người rời Hộ hoặc xoá tài khoản, vùng riêng của họ "không còn ai đọc được, **kể cả chính mình**" và được giữ vô thời hạn (lưu trữ ẩn danh, không ai bỏ lưu trữ được).
- Với **xoá tài khoản**: giữ Thu/Chi trong Quỹ riêng của người đã yêu cầu xoá, không có mục đích nào (không ai đọc được, không phục vụ người khác), là trái nguyên tắc giới hạn lưu trữ và quyền xoá. Chỉ các Chuyển khoản ở sổ chung mới có lý do giữ (Số dư phía bên kia của người khác).
- Với **bị Chủ hộ xoá khỏi Hộ**: người đó mất quyền truy cập dữ liệu tài chính của **chính mình** mà không có cơ hội xuất — trái quyền truy cập/nhận dữ liệu của chủ thể (CR-3).

**Sửa (AD-3, AD-5, AD-16).**
- `deleteAccount` **xoá cứng** toàn bộ `households/*/private/{uid}/**`, ảnh dưới `…/private/{uid}/attachments/`, `users/{uid}/**`. Sổ chung chỉ giữ Chuyển khoản mang bí danh `pf:{uid}`. Đề nghị PM sửa FR-31 ("Quỹ riêng xử lý như khi rời Hộ") cho khớp.
- Rời hoặc bị xoá khỏi Hộ: vùng riêng chuyển sang **chỉ đọc cho chính chủ** trong một thời hạn công bố (ví dụ 30 ngày) để xuất dữ liệu; Rules: `request.auth.uid == uid && (isActiveMember(hid) || former_member(uid).export_until > request.time)` chỉ cho `read`. Hết hạn, một scheduled Command xoá cứng vùng riêng. Người bị xoá nhận thông báo kèm hạn xuất.
- Ghi thời hạn này vào chính sách bảo mật (CR-2) và màn hình xác nhận (FR-31).

---

### PRV-06 — High — AD-2, AD-15, AD-18, FR-1, FR-2, FR-22, Deferred "làm sạch cache"

**Vấn đề.** Dữ liệu tài chính của **cả Hộ** nằm trên mọi thiết bị, và spine để mở việc dọn dẹp:
1. **Web:** AD-18 bật persistent cache nhiều tab, **không giới hạn kích thước**, trong IndexedDB không mã hoá. Bản web là kênh chính của người dùng iPhone và dùng trên máy tính (có thể là máy công ty, máy dùng chung). Khoá PIN (FR-2) chỉ là lớp giao diện: ai mở DevTools trên hồ sơ trình duyệt đó là đọc được toàn bộ sổ. `clearPersistence()` thất bại khi còn tab khác đang mở.
2. **Android Auto Backup:** mặc định `allowBackup=true` sao lưu thư mục `databases/` (cache SQLite của Firestore) và SharedPreferences (dữ liệu `home_widget`) lên Google Drive của người dùng và khôi phục sang máy mới → dữ liệu của **các Thành viên khác** nằm trong bản sao lưu cá nhân, ngoài tầm kiểm soát của xoá tài khoản/xoá khỏi Hộ.
3. **Bị xoá khỏi Hộ / tài khoản bị xoá từ máy khác:** listener bị từ chối nhưng cache vẫn còn và vẫn truy vấn được offline. Spine đẩy quyết định sang story FR-6.
4. Dữ liệu widget (`home_widget`) không được dọn khi đăng xuất.

**Sửa (AD-15/AD-18, chuyển mục Deferred thành AD).**
- AD mới "Dữ liệu trên máy": Android đặt `android:allowBackup="false"` và `dataExtractionRules` loại trừ mọi dữ liệu app (cloud backup và chuyển thiết bị); `FLAG_SECURE` khi khoá app bật (FR-2).
- Web: thêm lựa chọn "Máy dùng chung" ở màn đăng nhập → dùng `memoryLocalCache` (không persistent); mặc định có giới hạn kích thước cache hợp lý thay vì không giới hạn. Đăng xuất trên web: đóng mọi tab qua `BroadcastChannel`, `terminate()` rồi `clearPersistence()`; nếu thất bại thì xoá database IndexedDB của Firestore khi khởi động lần sau trước khi khởi tạo SDK.
- Chốt cơ chế xoá cache theo Hộ ngay ở kiến trúc, không để story: ví dụ mỗi Hộ một `FirebaseApp` có tên (persistence riêng, dọn được riêng từng Hộ mà không mất ghi chờ của Hộ khác), hoặc chấp nhận dọn toàn bộ sau khi đồng bộ xong các Hộ khác. Kích hoạt khi listener nhận `permission-denied` trên `members/{uid}` của mình, hoặc khi làm mới token báo `user-not-found`/`user-disabled`.
- Đăng xuất, bị xoá khỏi Hộ, xoá tài khoản: xoá luôn kho `home_widget`, huỷ nhắc cục bộ, xoá token push của thiết bị (`users/{uid}/devices/{deviceId}`).
- Ghi rõ trong AD: khoá app là màn che riêng tư, **không** phải mã hoá; chính sách bảo mật nêu dữ liệu được lưu trên thiết bị.

---

### CMP-07 — High — AD-6, Structural Seed, CR-1, CR-8 (P1), FR-47

**Vấn đề.** CR-1 là yêu cầu **P1** (trước Google Play): lưu bằng chứng đồng ý (ai, lúc nào, phiên bản điều khoản), rút lại được. Spine không có đường dẫn, không có chủ ghi, không có quy tắc toàn vẹn cho bản ghi đồng ý. Nếu client tự ghi vào `users/{uid}` (đọc/ghi tự do), bằng chứng có thể bị sửa/xoá và không có giá trị chứng minh. Ngoài ra, Analytics và Crashlytics (AD-17) mặc định thu thập ngay khi app khởi động — **trước** khi người dùng đồng ý — gồm cả Android Advertising ID nếu có thư viện quảng cáo.

**Sửa (AD-5, AD-6, AD-17, Structural Seed).**
- Thêm đường dẫn `users/{uid}/consents/{id}` (hoặc collection gốc `consents/{id}` để giữ được sau khi xoá tài khoản ở dạng tối thiểu): `{uid, purpose, policy_version, locale, accepted: bool, at: request.time, client: platform/app_version}`. Rules: chỉ `create`, `at == request.time`, `uid == auth.uid`; cấm `update`/`delete` từ client. Hoặc ghi qua Command `recordConsent`.
- Đồng ý theo **từng mục đích**: xử lý cốt lõi (bắt buộc) tách khỏi Analytics và báo cáo lỗi (tuỳ chọn). Manifest/khởi tạo: `firebase_analytics_collection_enabled=false`, `firebase_crashlytics_collection_enabled=false`, `google_analytics_adid_collection_enabled=false`, `google_analytics_default_allow_ad_personalization_signals=false`; `ErrorReporter`/Analytics adapter chỉ bật sau khi có bản ghi đồng ý tương ứng.
- Phiên bản điều khoản tăng → app chặn ghi cho tới khi đồng ý lại (gate ở use case; Rules có thể kiểm tra custom claim `consent_v` do Command đặt nếu muốn thực thi ở máy chủ).
- Chính sách giữ bằng chứng đồng ý sau khi xoá tài khoản (để chứng minh khi bị khiếu nại): giữ bản tối thiểu, bút danh hoá, có hạn — cần pháp lý chốt; ghi vào AD-16.
- CR-8 (P2): bằng chứng đồng ý của cha mẹ/người giám hộ ghi qua Command (xem CMP-20), không qua ghi trực tiếp `members.is_child`.

---

### SEC-08 — Medium — AD-3, AD-8, AD-12, FR-15

**Vấn đề.** AD-3 đặt "Lịch sử sửa có dính Quỹ riêng" trong vùng riêng; AD-8 bắt bản ghi đi kèm (Lịch sử sửa, `transfer_side`) ghi/xoá **cùng batch** với bản ghi chính. Khi A sửa hoặc xoá Chuyển khoản *vào* `pf:B` do A tạo (Q15 cho phép), A không ghi được vào `private/B/…` → không thể vừa đúng AD-3 vừa đúng AD-8. Người dựng khung có thể giải bằng cách ghi snapshot đầy đủ (kể cả `transfer_side` của B) vào lịch sử chung. Ngoài ra spine không nói Lịch sử sửa là **chỉ thêm** (append-only): nếu Rules cho `update/delete` trên `history`, người được ghi viết lại được lịch sử.

**Sửa (AD-3, AD-8, AD-12).**
- AD-3: "Lịch sử sửa nằm **cùng vùng với document được sửa**. Lịch sử của một document ở sổ chung (kể cả Chuyển khoản `pf:`) nằm ở `households/{hid}/history`, chỉ chứa các trường của chính document đó (phía Quỹ riêng là bí danh). `transfer_side` không có lịch sử ở sổ chung."
- AD-8: ngoại lệ — `transfer_side` do **máy chủ Quỹ** hoà giải: khi Chuyển khoản `pf:{mình}` bị xoá/sửa bởi người khác, máy chủ Quỹ cập nhật/xoá `transfer_side` của mình ở lần đồng bộ tiếp theo.
- AD-12/Rules: `history` chỉ `create`; `create` yêu cầu `updated_by == request.auth.uid`; cấm `update/delete` từ client.
- PRD cần làm rõ: chủ Quỹ B có được sửa/xoá Chuyển khoản vào `pf:B` do A tạo không (FR-13 nói "Chủ Quỹ ghi, sửa, xoá mọi Giao dịch có Quỹ riêng của mình"; AD-3 chỉ cho người tạo). Rules phải chọn một.

---

### SEC-09 — Medium — AD-6, FR-5, FR-6

**Vấn đề.** AD-6 nói "Vai trò và chuyển quyền Chủ hộ do Chủ hộ ghi" nhưng không có danh sách trường được phép theo collection, cũng không có bất biến chuyển quyền. Rủi ro: Chủ hộ ghi trực tiếp tạo ra **hai** Chủ hộ hoặc **không** Chủ hộ; Chủ hộ xoá chính `members/{mình}` làm Hộ mồ côi; trao quyền Chủ hộ cho Thành viên trẻ em (FR-47 cấm); Thành viên tự sửa `members/{mình}` (nếu có rule cho sửa hồ sơ) để đổi `role`, `write_locked`, `is_child`.

**Sửa (AD-6).** Thêm bảng "trường ghi được" cho mỗi collection trong spine, và các bất biến:
- `members/{uid}`: client chỉ Chủ hộ cập nhật `role`, `is_child` (P2: qua Command, CMP-20); `write_locked`, `status`, `joined_at`, `consent_ref` chỉ máy chủ. Thành viên không tự sửa document của mình (tên hiển thị để ở `users/{uid}` hoặc field riêng trong danh sách trắng).
- Chuyển quyền Chủ hộ: một batch đổi `households.owner_uid`, `members/{cũ}.role`, `members/{mới}.role`; Rules dùng `getAfter()` kiểm tra `getAfter(households).owner_uid == mới`, `getAfter(members/{mới}).role == 'owner'`, `getAfter(members/{mới}).is_child != true`, `getAfter(members/{cũ}).role != 'owner'`. Hoặc làm thành Command `transferOwnership` (đơn giản hơn để kiểm thử).
- Chủ hộ không xoá được `members/{owner_uid}`; rời Hộ của Chủ hộ phải qua chuyển quyền trước (FR-6).
- `households/{hid}`: `owner_uid`, `plan`, mọi trường Gói không nằm trong danh sách trắng của client.

---

### SEC-10 — Medium — AD-7, AD-13

**Vấn đề.** "Rules chỉ cho **tạo** lần lặp" — nhưng `set()` lên document đã có được Rules đánh giá là `update`, và Người dùng vẫn được sửa một lần lặp (FR-17). Rules không biết lần ghi nào là "sinh lại" và lần nào là "sửa", trừ khi lần ghi mang dấu hiệu. Thêm nữa: nếu nhiều lần lặp được ghi trong **một** batch, một lần lặp đã tồn tại làm **cả batch bị từ chối**, mất các lần lặp còn lại và mọi ghi khác trong batch. ID UUID v5 tính được từ `rule_id` (đọc được ở sổ chung) nên người được ghi có thể tạo trước document với nội dung tuỳ ý (chấp nhận được vì họ vốn ghi được mọi thứ, nhưng nên biết).

**Sửa (AD-13).**
- Lần sinh ghi `write_op = 'generate'`; Rules: `write_op == 'generate'` ⇒ `resource == null` (chỉ tạo). Sửa của Người dùng ghi `write_op = 'edit'` kèm Lịch sử sửa.
- Mỗi lần lặp một batch riêng (lần lặp + bản ghi đi kèm); lỗi `permission-denied` khi sinh được coi là "đã có", không báo lỗi cho Người dùng.
- Lần lặp của quy tắc có Quỹ riêng nằm ở sổ chung (Chuyển khoản) **không** mang `recurring_rule_id` trỏ tới quy tắc trong vùng riêng (xem PRV-16).

---

### PRV-11 — Medium — AD-19, FR-19

**Vấn đề.**
1. Tệp tải lên qua Firebase SDK có **token tải xuống**; `getDownloadURL()` (mẫu thường gặp trong Flutter với `Image.network`/`cached_network_image`) tạo URL **bỏ qua Storage Rules vĩnh viễn**. URL này hay lọt vào log, Crashlytics (lỗi tải ảnh in URL), bộ nhớ đệm ảnh trên máy, và vẫn dùng được sau khi người đó bị xoá khỏi Hộ — kể cả ảnh hoá đơn của Chi trong Quỹ riêng.
2. Ảnh hoá đơn chụp bằng camera mang EXIF (toạ độ GPS nhà, model máy) — dữ liệu vị trí là dữ liệu cá nhân.
3. Storage Rules không nói giới hạn kích thước, loại tệp; không nói ai được ghi đè/xoá ảnh (xoá ảnh là không đảo ngược, trái tinh thần xoá mềm AD-12).
4. Không nói ảnh bị xoá khi Giao dịch bị xoá cứng, khi xoá tài khoản (vùng riêng), khi xoá Hộ; Cloud Storage có soft delete mặc định giữ bản xoá thêm 7 ngày.

**Sửa (AD-19).**
- Cấm `getDownloadURL()` trong code (lint/grep trong CI); adapter tải ảnh bằng `getData()`/stream có xác thực rồi cache cục bộ trong thư mục riêng của app (không phải thư viện ảnh).
- Nén ảnh trên máy **và bỏ toàn bộ EXIF** trước khi tải lên.
- Storage Rules: `request.resource.size < 5 * 1024 * 1024`, `request.resource.contentType.matches('image/(jpeg|png|webp)')`, tên tệp gắn `txId`; ghi mới chỉ người được ghi; xoá chỉ qua Command dọn dẹp (khi Giao dịch xoá cứng) hoặc chủ vùng riêng.
- Command xoá (tài khoản, Hộ, Giao dịch xoá cứng) xoá luôn ảnh; ghi thời hạn soft delete của bucket (đặt ≤ 7 ngày) vào AD-16 để tổng thời gian dữ liệu còn tồn tại ≤ thời hạn công bố.

---

### PRV-12 — Medium — AD-15, AD-17, NFR-8

**Vấn đề.** AD-15 lọc nội dung *chủ động gửi* (số tiền, ghi chú, tên). Nhưng dữ liệu tài chính lọt vào telemetry qua đường gián tiếp:
- Thông điệp exception và stack (ví dụ `FormatException: "1.500.000"`, lỗi parse dòng Excel nhập có nguyên nội dung dòng, lỗi Firestore in đường dẫn document `households/{hid}/private/{uid}/…`).
- Log/breadcrumb (`debugPrint`, log của plugin), custom keys.
- Cloud Functions log payload của callable khi lỗi (mặc định ghi vào Cloud Logging, giữ 30 ngày).
- Analytics: tên màn hình có thể chứa tên Tài khoản tiền nếu route có tham số; `setUserId` bằng email.
- Không có cách xoá dữ liệu telemetry khi người dùng xoá tài khoản.

**Sửa (AD-15, AD-17).**
- `ErrorReporter` gửi **loại** lỗi và stack đã làm sạch; không gửi `toString()` của exception từ lớp nhập/xuất, mapper, Firestore; thay số bằng `#` và đường dẫn bằng mẫu (`households/*/private/*/transactions/*`). Tắt chuyển log vào Crashlytics.
- User ID của Analytics/Crashlytics là một ID ngẫu nhiên theo cài đặt (không phải uid, không phải email); route Analytics dùng tên tĩnh.
- Functions: logger có cấu trúc với danh sách trường cho phép, không log `request.data`; bucket log `_Default` giữ ≤ 30 ngày.
- Đặt thời hạn giữ dữ liệu Analytics ở mức thấp nhất (2 tháng). `deleteAccount` gọi API xoá người dùng của Analytics nếu dùng ID có thể liên kết; nếu không, ghi rõ trong AD-16 rằng telemetry là dữ liệu bút danh không liên kết được.

---

### CMP-13 — Medium — AD-16, NFR-9, Q7, addendum §4 bước 6

**Vấn đề.** AD-16 đặt sao lưu 14 ngày + PITR 7 ngày và "dữ liệu đã xoá rời khỏi bản sao lưu trong ≤ 14 ngày". Còn thiếu:
1. **Khôi phục từ sao lưu làm sống lại tài khoản đã xoá** trong 14 ngày đó. Không có cơ chế áp lại các yêu cầu xoá.
2. Cloud Storage (ảnh) không có trong sao lưu (NFR-9 có bao gồm ảnh không?) và có soft delete riêng.
3. Thời hạn của Cloud Logging, Crashlytics (90 ngày), Analytics, Auth, bucket xuất PITR không có trong một bảng.
4. Quy trình đổi backend (addendum §4) bước 6 "giữ lại bản sao lưu" không có hạn; bước 4 ghi song song phải xoá ở **cả hai** backend.

**Sửa (AD-16).**
- Thêm "sổ xoá" (`deleted_users/{uid}`, `deleted_households/{hid}`, chỉ máy chủ ghi, giữ ≥ 14 ngày + biên): sau mỗi lần khôi phục, một Command chạy lại mọi lần xoá trong sổ trước khi mở lại dịch vụ. Ghi bước này vào runbook khôi phục.
- Bảng thời hạn giữ trong AD-16: Firestore sống (xoá ngay), PITR 7 ngày, sao lưu 14 ngày, Storage soft delete ≤ 7 ngày, Cloud Logging ≤ 30 ngày, Crashlytics 90 ngày, Analytics 2 tháng, bằng chứng đồng ý (theo pháp lý). Thời hạn công bố (Q7) = giá trị lớn nhất áp cho dữ liệu nhận diện được.
- Đổi backend: xoá áp lên mọi backend đang có dữ liệu; bản sao lưu cuối của Firestore sau khi tắt có hạn ≤ 14 ngày.
- Cấm sao chép dữ liệu `prod` sang `dev` hay bản preview (xem CMP-29).

---

### CMP-14 — Medium — AD-16, CR-6, Q13, Structural Seed

**Vấn đề.** Spine trình bày "region `asia-southeast1`" như nơi đặt dữ liệu, nhưng chỉ Firestore, Functions, Storage ở Singapore. Các dịch vụ khác trong sơ đồ xử lý dữ liệu cá nhân ở nơi khác (chủ yếu Mỹ hoặc toàn cầu): Firebase Auth (email, IP, thời điểm đăng nhập), FCM/Web Push (token; Web Push trên iPhone đi qua máy chủ push của Apple), Analytics, Crashlytics, Remote Config, App Check/reCAPTCHA, Cloudflare (Pages, DNS, log truy cập IP; Email Routing chuyển email hỗ trợ — có thể chứa yêu cầu của chủ thể dữ liệu — về Gmail), GitHub Actions (nếu test dùng dữ liệu thật). Hồ sơ chuyển dữ liệu ra nước ngoài (CR-6) chỉ đúng khi liệt kê đủ.

**Sửa (AD-16 hoặc AD mới "Bên xử lý").** Thêm bảng kiểm kê có cấu trúc trong spine (hoặc companion `data-processing-inventory.md` mà AD bắt buộc cập nhật khi thêm SDK): dịch vụ · loại dữ liệu · vị trí · thời hạn giữ · căn cứ (đồng ý mục đích nào) · điều khoản xử lý dữ liệu đã chấp nhận. Quy tắc: thêm SDK/dịch vụ mới phải cập nhật bảng trong cùng PR. Chấp nhận Firebase Data Processing Terms và Cloudflare DPA trên console. Nếu Crashlytics không có SDK web chính thức (cần kiểm chứng khi dựng khung), bên thay thế cũng vào bảng.

---

### CMP-15 — Medium — AD-6, CR-5, CR-7, tổng quan kỹ thuật §9

**Vấn đề.** Lời hứa "Chủ hộ cũng không đọc được Quỹ riêng" chỉ đúng với **người dùng app**. Người vận hành có quyền IAM trên project `prod` (Firebase console, `gcloud`, Admin SDK) đọc được mọi thứ, kể cả vùng riêng. Spine không có: ai có quyền gì ở prod, nhật ký thao tác quản trị (CR-5, tổng quan §9), quy trình phát hiện và xử lý lộ lọt.

**Sửa (AD mới "Truy cập vận hành", P1 cho phần IAM, P2 cho phần còn lại).**
- Không người nào có vai trò đọc dữ liệu thường trực ở `prod`; quyền khẩn cấp qua một nhóm được cấp có thời hạn (IAM conditions), mỗi lần cấp có lý do ghi lại.
- Bật Cloud Audit Logs: Admin Activity (luôn bật) và **Data Access** cho Firestore và Storage, giới hạn theo principal là người (kiểm chứng phạm vi log khi dựng khung để không ghi mọi lượt đọc của client); xuất sang bucket log có khoá giữ (retention lock) để chính người vận hành không xoá được.
- Cảnh báo: số lần Rules từ chối tăng đột biến, lần đọc dữ liệu của principal là người, thay đổi IAM, deploy Rules.
- Runbook lộ lọt: phát hiện → khoanh vùng → đánh giá → thông báo cơ quan và người bị ảnh hưởng trong thời hạn của Nghị định 356 (cần pháp lý xác nhận) → hậu kiểm.
- Chính sách bảo mật nêu rõ: dữ liệu không được mã hoá đầu-cuối; người vận hành về kỹ thuật có thể truy cập và mọi lần truy cập được ghi nhật ký.

---

### PRV-16 — Medium — AD-3, AD-8, AD-15, FR-13, UX transaction-row

**Vấn đề.** Ngoài phần PRD đã chấp nhận (mục 2), các trường trên Chuyển khoản `pf:` ở sổ chung còn lộ thêm:
- `note` và ảnh đính kèm (do chủ Quỹ tự viết/đính, ví dụ "trả nợ X", "quà sinh nhật") hiện cho cả Hộ; PRD không nói.
- Chuyển khoản khác tiền tệ lộ **tiền tệ của Quỹ riêng** và tỷ giá.
- `origin = recurring` kèm `recurring_rule_id` lộ kế hoạch tiết kiệm định kỳ.
- Phí: UX vẽ "Phí −3.300 ₫" ngay trên dòng Chuyển khoản. Khi nguồn là Quỹ riêng, phí là Chi trong Quỹ riêng (AD-3, nằm ở vùng riêng). Nếu ai đó thêm `fee_amount` vào document sổ chung cho tiện hiển thị thì lộ một khoản Chi trong Quỹ riêng.
- `occurred_at` chính xác tới giây (thói quen giờ giấc) — chấp nhận được.

**Sửa (AD-3, AD-8).**
- AD-8: Chuyển khoản **không có trường phí**; phí chỉ là bản ghi `fee_of` nằm cùng vùng với Tài khoản tiền nguồn. Adapter của người khác không bao giờ thấy phí của Chuyển khoản ra khỏi Quỹ riêng (ghi rõ để UX biết dòng phụ "Phí" không hiện cho họ).
- AD-3: Chuyển khoản do chủ Quỹ tạo từ Quỹ riêng: ghi chú và ảnh mặc định vào `transfer_side` (vùng riêng), không vào document sổ chung; nếu muốn chia sẻ thì Người dùng chủ động chọn. Hoặc tối thiểu: form ghi hiện cảnh báo "Ghi chú này mọi Thành viên thấy".
- Lần lặp ở sổ chung từ quy tắc trong vùng riêng không mang `recurring_rule_id`; liên kết nằm trong `transfer_side`.
- Ghi vào PRD/chính sách bảo mật đúng danh sách người khác thấy được về Quỹ riêng: Thành viên chủ Quỹ, số tiền, tiền tệ, thời điểm, phía bên kia của Chuyển khoản.

---

### SEC-17 — Medium — AD-5, FR-31 ("Chủ hộ có thể xoá cả Hộ"), UX HV-21

**Vấn đề.** Không có Command `deleteHousehold`. Xoá Hộ cần xoá cứng (AD-12: chỉ Command) toàn bộ sổ chung, ảnh, và **vùng riêng của các Thành viên khác** — client không làm được. Về quyền riêng tư: Chủ hộ (hoặc kẻ chiếm tài khoản Chủ hộ) xoá được dữ liệu Quỹ riêng của người khác mà họ không được báo và không kịp xuất.

**Sửa (AD-5).** Thêm `deleteHousehold` vào danh sách Command, cùng khuôn với `deleteAccount` (xác thực lại `auth_time`, job tiếp tục được, sổ xoá). Khi Hộ còn Thành viên khác: thông báo cho họ và cho mỗi người một thời hạn xuất dữ liệu (vùng riêng chỉ đọc như PRV-05) trước khi xoá cứng; hoặc PRD chốt rằng xoá Hộ có hiệu lực ngay và nêu rõ rủi ro.

---

### SEC-18 — Medium — AD-5 (`redeemInvite`), FR-4, FR-47

**Vấn đề.** Spine không nói hình dạng bảo mật của Lời mời: độ dài/entropy mã, lưu mã thô hay băm, ai đọc được `invites`, giới hạn số lần thử, mã chỉ dùng một lần trong transaction. Mã ngắn (dạng "nhập mã") dò được bằng vét cạn nếu `redeemInvite` không giới hạn tần suất. Lời mời có thể chứa email/số điện thoại của người chưa là Người dùng (dữ liệu cá nhân của bên thứ ba).

**Sửa (AD-5).**
- Link mời mang token ≥ 128 bit; mã nhập tay ≥ 8 ký tự (bảng chữ không nhầm lẫn) kèm giới hạn: tối đa N lần thử sai/giờ theo `uid` và theo IP. `invites/{id}` chỉ lưu **băm** của token; Rules: chỉ Chủ hộ đọc/tạo/thu hồi; Thành viên khác không đọc.
- `redeemInvite` chạy trong transaction: kiểm tra hạn, chưa dùng, chưa thu hồi; đánh dấu đã dùng và tạo `members` cùng lúc; `enforceAppCheck` + `consumeAppCheckToken`.
- Lời mời không lưu email/số điện thoại người được mời.
- P2: Lời mời trẻ em chỉ redeem được khi có bản ghi đồng ý của cha mẹ (CMP-20).

---

### SEC-19 — Medium — AD-6 (App Check), AD-16, FR-31 trang công khai

**Vấn đề.** AD-6 "bật App Check cho Firestore, Functions, Storage" chưa nói: nhà cung cấp trên web (reCAPTCHA Enterprise — gửi tín hiệu trình duyệt tới Google, cần vào kiểm kê CMP-14 và chính sách bảo mật); trang xoá công khai phải dùng cùng web app đã đăng ký App Check, nếu không thì bật enforcement sẽ **làm hỏng đường xoá tài khoản bắt buộc của Google Play**; tên miền preview theo nhánh phải chỉ có trong project `dev`; debug token chỉ ở `dev`/CI. Quan trọng hơn: App Check trên web là lớp chống lạm dụng, **không** phải ranh giới bảo mật — Rules phải đúng kể cả khi App Check bị vượt.

**Sửa (AD-6).** Ghi rõ: provider Android = Play Integrity, web = reCAPTCHA Enterprise; danh sách tên miền được phép theo từng project; trang S8 là route của cùng bản web; bật enforcement theo thứ tự sau khi đo tỷ lệ request hợp lệ ở chế độ theo dõi; Command nhạy cảm (`deleteAccount`, `deleteHousehold`, `redeemInvite`) dùng token dùng-một-lần. Câu nguyên tắc: "Mọi bất biến bảo mật được thực thi bởi Rules/Command; App Check chỉ giảm lạm dụng."

---

### CMP-20 — Medium — FR-47, CR-8 (P2), CR-1

**Vấn đề.** `is_child` là trường Chủ hộ ghi trực tiếp; bằng chứng đồng ý của cha mẹ (ai, lúc nào, phiên bản điều khoản) không có chỗ lưu chống sửa. Trẻ có thể tự đăng ký tài khoản (FR-1) và tự bấm đồng ý CR-1 — đồng ý của người dưới ngưỡng tuổi không có giá trị. Dữ liệu của trẻ vẫn đi vào Analytics/Crashlytics.

**Sửa (AD-5, AD-6, AD-17; trước P2).**
- Command `markChildMember` (và nhánh trẻ em của `createInvite`/`redeemInvite`) ghi `is_child` **cùng** bản ghi đồng ý của cha mẹ (create-only, như CMP-07) trong một transaction; Rules cấm client ghi `is_child`.
- Màn đồng ý CR-1 hỏi tự khai "đủ tuổi theo ngưỡng (Q12)"; nếu không đủ thì chỉ cho vào Hộ qua Lời mời trẻ em.
- Thành viên trẻ em: Analytics và báo cáo lỗi tắt cho tài khoản đó; không bao giờ là Chủ hộ (bất biến ở SEC-09); không Trợ lý AI (P3).
- P2 nhắc Chủ hộ rà soát Thành viên trẻ em hiện có (FR-47) cần ghi bằng chứng đồng ý bổ sung.

---

### SEC-21 — Low — AD-3, AD-5, FR-6

**Vấn đề.** Nếu một người rời Hộ rồi được mời lại (cùng `uid`), `redeemInvite` tạo lại `members/{uid}` → vùng riêng cũ "đã lưu trữ ẩn danh, không ai bỏ lưu trữ được" (FR-6) lại đọc được, và bí danh `pf:{uid}` cũ trộn với Quỹ riêng mới.

**Sửa (AD-3).** Hoặc vùng riêng bị xoá cứng sau thời hạn xuất (PRV-05, khi đó vấn đề biến mất), hoặc `redeemInvite` tạo `membership_epoch` mới và vùng riêng nằm dưới `private/{uid}_{epoch}`; bí danh là `pf:{uid}_{epoch}`. PRD cần chốt hành vi mời lại.

---

### SEC-22 — Low — Conventions "Bảo mật build", AD-5, AD-16

**Vấn đề.** Spine chỉ nói "không secret trong app". Thiếu: Secret Manager cho khoá bí mật của Functions (khoá VAPID nếu tự gửi Web Push, sau này RevenueCat/AI); CI deploy bằng khoá JSON service account (rò rỉ là mất prod); API key Firebase không giới hạn.

**Sửa (Conventions).** Secret của Functions chỉ qua `defineSecret` (Secret Manager); GitHub Actions dùng Workload Identity Federation (OIDC), service account deploy riêng cho `dev` và `prod`, deploy `prod` cần environment protection có người duyệt; giới hạn API key: web theo HTTP referrer (tên miền Cloudflare), Android theo package + SHA-256; bật Play App Signing.

---

### SEC-23 — Low — AD-18, Structural Seed (Cloudflare Pages)

**Vấn đề.** Bản web, website công khai và trang xoá cùng tên miền trên Cloudflare Pages; token Firebase Auth nằm trong IndexedDB → một lỗi XSS (kể cả từ script bên thứ ba của website marketing) lấy được phiên đăng nhập và đọc/xoá dữ liệu. Flutter web mặc định tải CanvasKit từ CDN của Google (bên thứ ba, ảnh hưởng CSP và kiểm kê).

**Sửa (AD-18).** File `_headers`: CSP chặt (không `unsafe-eval` ngoài mức Flutter cần, `connect-src` chỉ tới các endpoint Firebase/Google cần dùng), `frame-ancestors 'none'`, HSTS, `Referrer-Policy: no-referrer`, `Permissions-Policy`. Tự host CanvasKit. Website marketing (FR-48) không nhúng script theo dõi trên cùng origin với app; cân nhắc tách app sang subdomain riêng (`app.<tên-miền>`) để cô lập IndexedDB.

---

### PRV-24 — Low — FR-2, AD-15 (widget)

**Vấn đề.** PIN của khoá app trên web lưu ở trình duyệt; nếu lưu băm nhanh không muối thì PIN 4–6 số vét cạn được tức thì — dù dữ liệu vốn không mã hoá (PRV-06), PIN có thể trùng với PIN ngân hàng của người dùng. Widget (`home_widget`) lưu tổng Thu/Chi ở SharedPreferences dạng rõ.

**Sửa (Conventions/AD-15).** PIN: băm bằng hàm chậm có muối (PBKDF2/Argon2), lưu trong `flutter_secure_storage` (Android Keystore) hoặc IndexedDB trên web; cảnh báo "không dùng PIN ngân hàng". Widget chỉ lưu số đã định dạng cho Kỳ hiện tại, xoá khi đăng xuất/bị xoá khỏi Hộ (PRV-06), không lưu khi khoá app bật (FR-22).

---

### CMP-25 — Low — AD-15, FR-31, CR-3

**Vấn đề.** CR-3 đòi xuất "toàn bộ dữ liệu của chính họ". File xuất FR-31 là dữ liệu **Hộ**; không chắc gồm `users/{uid}` (hồ sơ, cài đặt), gợi ý ghi chú, thiết bị/cài đặt nhắc, bản ghi đồng ý, ảnh đính kèm, dữ liệu ở các Hộ khác. File xuất trên máy (Downloads, chia sẻ qua Zalo) là dữ liệu nhạy cảm dạng rõ.

**Sửa (AD-15).** Thêm "Xuất dữ liệu cá nhân" (JSON) gồm `users/{uid}/**`, bản ghi đồng ý, danh sách Hộ và vai trò, vùng riêng ở mọi Hộ, kèm tuỳ chọn tải ảnh; vẫn tạo trên máy. Màn xuất cảnh báo tệp chứa dữ liệu nhạy cảm; Android ghi qua Storage Access Framework (người dùng chọn chỗ), không ghi thẳng vào thư mục chung.

---

### PRV-26 — Low — AD-5, AD-15, FR-28, FR-29 (P2), FR-56

**Vấn đề.** AD-15 loại số tiền, ghi chú, tên Tài khoản tiền khỏi push máy chủ nhưng không loại tên Danh mục và tên Thành viên (hiện trên màn hình khoá). P2 cảnh báo Ngân sách "tính theo quyền xem của người nhận" (FR-29) — nếu làm ở máy chủ thì máy chủ phải đọc vùng riêng của người nhận để tính, trái AD-5 ("không trigger chứa nghiệp vụ") và mở rộng nơi dữ liệu riêng được xử lý. Token Web Push là dữ liệu cá nhân, cần dọn khi hết hạn.

**Sửa (AD-15).** Push từ máy chủ chỉ mang văn bản chung và một khoá deep link; không Danh mục, không tên người. FR-28/FR-29 trên Android là **nhắc cục bộ tính trên máy**; trên web chỉ gửi "Có cảnh báo Ngân sách mới" không kèm số, máy tự tính khi mở. Function nhắc xoá token trả về `unregistered`/`410`.

---

### SEC-27 — Low — AD-6, FR-30, FR-52, FR-57

**Vấn đề.** Rules giới hạn số lần `get()/exists()/getAfter()` mỗi request (10 với request một document và truy vấn, 20 với batch/transaction — cần kiểm chứng giá trị hiện hành). Các kiểm tra đề xuất ở PRV-03, SEC-01, SEC-09 cộng với batch lớn (sửa hàng loạt, nhập file tới 500 ghi/batch) có thể vượt giới hạn → batch bị từ chối và Người dùng tưởng app lỗi. Mỗi lần truy cập document trong Rules còn tính phí đọc.

**Sửa (AD-6/AD-12).** Ghi ngân sách truy cập document của Rules cho mỗi loại ghi; lần truy cập trùng được cache trong một request nên kiểm tra `members/{auth.uid}` chỉ tính một lần, nhưng `exists(accounts/…)` tính theo số Tài khoản tiền khác nhau. Use case ghi hàng loạt chia batch theo ngân sách này (ví dụ ≤ 50 ghi và ≤ 8 Tài khoản tiền khác nhau mỗi batch); có test Emulator cho batch lớn nhất.

---

### PRV-28 — Low — AD-3, FR-31 ("Thành viên cũ")

**Vấn đề.** Sau khi xoá tài khoản, `uid` vẫn nằm trong `created_by`, `updated_by`, Lịch sử sửa và bí danh `pf:{uid}` ở sổ chung. Sau khi xoá Auth và `users/{uid}`, `uid` là bút danh không còn liên kết được — chấp nhận được. Rủi ro là nếu ai đó **phi chuẩn hoá tên** (`created_by_name`) vào Giao dịch để hiện tên nhanh.

**Sửa (AD-3/AD-8).** Ghi rõ: Giao dịch và Lịch sử sửa chỉ lưu `uid`, không lưu tên/email; tên hiển thị lấy từ `members`/`former_members` lúc đọc. Khi xoá tài khoản, xoá bản ghi tên đó → mọi chỗ tự hiện "Thành viên cũ" mà không phải ghi lại hàng nghìn document.

---

### CMP-29 — Low — AD-16

**Vấn đề.** AD-16 nói "thử nghiệm trên dữ liệu thật" là điều cần tránh nhưng không cấm thao tác cụ thể: khôi phục sao lưu `prod` vào `dev`, export `prod` để debug, chụp màn hình dữ liệu thật vào issue/CI artifact.

**Sửa (AD-16).** Thêm: "Không sao chép dữ liệu `prod` sang `dev`, máy cá nhân hay CI. Debug lỗi prod dùng dữ liệu tổng hợp tái hiện. Mọi ngoại lệ đi qua quy trình truy cập khẩn cấp (CMP-15) và có nhật ký."

---

## 4. Tổng hợp theo mức

| Mức | Số | ID |
| --- | --- | --- |
| Critical | 0 | — (SEC-01 thành critical nếu được giải bằng cách nới Rules) |
| High | 7 | SEC-01, SEC-02, PRV-03, SEC-04, PRV-05, PRV-06, CMP-07 |
| Medium | 13 | SEC-08, SEC-09, SEC-10, PRV-11, PRV-12, CMP-13, CMP-14, CMP-15, PRV-16, SEC-17, SEC-18, SEC-19, CMP-20 |
| Low | 9 | SEC-21, SEC-22, SEC-23, PRV-24, CMP-25, PRV-26, SEC-27, PRV-28, CMP-29 |

## 5. Việc cần PRD/pháp lý chốt (không sửa được chỉ bằng kiến trúc)

- FR-31/FR-6: xoá cứng vùng riêng khi xoá tài khoản; thời hạn xuất cho người bị xoá khỏi Hộ (PRV-05).
- FR-13/Q15: chủ Quỹ có sửa/xoá được Chuyển khoản vào Quỹ của mình do người khác tạo không (SEC-08).
- Thời gian ân hạn của xoá tài khoản và xoá Hộ (SEC-04, SEC-17); Q7 thời hạn công bố (CMP-13).
- Giữ bằng chứng đồng ý sau khi xoá; thời hạn thông báo lộ lọt theo Nghị định 356; ngưỡng tuổi Q12 (CMP-07, CMP-15, CMP-20).
- Hành vi khi mời lại người đã rời (SEC-21).
