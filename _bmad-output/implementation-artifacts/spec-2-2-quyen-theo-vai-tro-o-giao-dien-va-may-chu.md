---
title: 'Story 2.2: Quyền theo Vai trò ở giao diện và máy chủ'
type: 'feature'
created: '2026-11-29'
status: 'done'
baseline_revision: '5d9a969f3e1b743f1d5e5c036413d9ff298fa08e'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      CI và cổng trước PR của run_epic.sh không chạy test functions và test Rules, nên bảng FR-5 phía máy chủ và tập Vai trò của test Rules có thể lệch fixture mà không ai phát hiện.
    evidence: |-
      .github/workflows/ci.yml chỉ chạy dart format, flutter analyze, check_imports, flutter test và e2e web; tool/automation/run_epic.sh (prompt pre_pr_gate) chỉ yêu cầu các bước CI và automation Android. Chỉ có kiểm fixture phía Dart (test/domain/household/permissions_test.dart) chạy trên mọi thay đổi. AGENTS.md ghi CI job cho Rules và Commands sẽ được thêm tay sau. Sửa cần đổi .github/ hoặc prompt agent trong run_epic.sh, ngoài phạm vi phiên tự động.
    location: >-
      .github/workflows/ci.yml; tool/automation/run_epic.sh (pre_pr_gate)
    severity: medium
  - summary: >-
      Người ghi tạm khoá và Người xem vẫn tự sửa được display_name, accepts_private_transfers và private_receiving_currency trên member doc của mình, trong khi PRD nói Người ghi tạm khoá "tạm chỉ được đọc".
    evidence: |-
      Rule self-update của members có từ Story 2.1 (firestore.rules, khối members) và không xét role hay write_locked; story 2.2 không được đổi hành vi Rules. Cần quyết định sản phẩm: các trường hồ sơ riêng có nằm ngoài bảng FR-5 hay không; nếu có thì ghi rõ và thêm ca theo Vai trò cho hai trường còn lại, nếu không thì chặn.
    location: >-
      firestore.rules (members self-update)
    severity: low
---

<intent-contract>

## Intent

**Problem:** Story 2.1 đã có Vai trò (`members/{uid}.role`) nhưng chưa có chính sách quyền: giao diện chỉ so `role == owner` ở một chỗ (nút "Tạo Tài khoản tiền"), Người xem vẫn thấy [+] và bottom-nav 5 ô, Command chưa có cách dùng chung để kiểm quyền, và test Rules chưa có helper theo Vai trò cho các collection sau.

**Approach:** Một bảng quyền FR-5 (4 Vai trò hiệu lực × 6 quyền) cài ba lần cùng nội dung, kiểm bằng một file fixture chung: hàm thuần Dart `domain/household/` (giao diện dùng), helper TypeScript cho Command (`requireHouseholdPermission`), và tập Vai trò được phép trong helper test Rules. Giao diện ẩn [+] khi không có quyền ghi Giao dịch (Người xem, Người ghi tạm khoá); Rules giữ nguyên hành vi nhưng có bộ test theo từng Vai trò qua helper mới.

## Boundaries & Constraints

**Always:**
- Vai trò hiệu lực suy từ `members/{uid}.role` + `members/{uid}.write_locked`, không bao giờ từ `households/{hid}.owner_uid` (AD-6). `write_locked == true` chỉ có nghĩa với `editor` (→ Người ghi tạm khoá); `owner` và `viewer` bỏ qua cờ này.
- Bảng quyền đúng FR-5 (Design Notes), Người ghi không quản lý Danh mục [ASSUMPTION]. Một fixture JSON duy nhất ghi 24 ô; test Dart, test Command và helper test Rules đều kiểm theo fixture này.
- Nút không có quyền bị **ẩn**, không hiện mờ. [+] chỉ hiện khi Hộ hiện tại đã tải xong và Vai trò có quyền `record_transactions`; đang tải, lỗi hoặc không có Hộ → ẩn (fail-closed).
- `requireHouseholdPermission` đọc trong transaction của Command (`writes.get`), từ chối bằng `HttpsError('permission-denied')` với thông điệp cố định giống nhau cho mọi lý do (không lộ Hộ có tồn tại hay không).
- Domain thuần Dart, không throw; chuỗi giao diện chỉ qua ARB (story này không cần chuỗi mới; nhãn chip của Người ghi tạm khoá vẫn là "Người ghi").

**Never:**
- Không thêm Command thật mới, không đổi `createHousehold`/`recordConsent`; không làm S20/S21/S22, Lời mời (2.3), đổi Vai trò/snackbar/dải "không còn quyền ghi" (2.6), Cài đặt Hộ chỉ đọc (chưa có màn), Gói (P3).
- Không đổi hành vi Rules hiện có (mọi test Rules 2.1 vẫn pass); không thêm hàm Rules chưa có rule nào dùng.
- Không thêm golden mới; golden shell hiện có (owner) không đổi.
- Không deploy gì lên `dev`/`prod`; không chạy test trên `dev`/`prod`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Bảng quyền | mỗi (Vai trò hiệu lực, quyền) trong 4 × 6 | đúng ô của fixture | — |
| Người ghi bị khoá | `role: editor`, `write_locked: true` | Vai trò hiệu lực Người ghi tạm khoá: chỉ `read_book`, `buy_plan` | — |
| Cờ khoá trên owner/viewer | `role: owner` hoặc `viewer`, `write_locked: true` | như không khoá | — |
| `owner_uid` trỏ sai | `households/{hid}.owner_uid = uid Người xem`, member của người đó `role: viewer` | client: Vai trò Người xem; Rules từ chối ghi `settings`; Command từ chối `manage_members` | `permission-denied` |
| Người xem trên compact/medium | Hộ tải xong, `role: viewer` | bottom-nav 4 ô (Trang chủ · Sổ · Báo cáo · Hộ), không [+]; Home không có nút "Tạo Tài khoản tiền" | — |
| Người ghi tạm khoá | `editor` + `write_locked: true` | như Người xem về [+]; chip "Người ghi" | — |
| Chủ hộ / Người ghi | Hộ tải xong | 5 ô, có [+] | — |
| Hộ đang tải / lỗi | `currentHouseholdProvider` loading hoặc error | [+] ẩn, 4 ô | — |
| Vai trò đổi khi đang mở | member doc đổi `owner` → `viewer` | [+] biến mất ngay, chip đổi; đổi lại thì [+] hiện lại | — |
| Command, người gọi không đủ quyền | active member thiếu quyền; member `left`/`removed`; không có member doc; Hộ đã xoá (`deleted_at`) hoặc không tồn tại; quyền lạ | `permission-denied`, không ghi gì ngoài dòng audit `failed` | thông điệp cố định |
| Command, đủ quyền | active member có quyền | trả `{role, write_locked, membership_id}` của người gọi | — |

</intent-contract>

## Code Map

- `lib/domain/household/household.dart` -- `HouseholdRole` (wire `owner|editor|viewer`), `CurrentHousehold` (id, name, role, periodStartDay, mainCurrency; `==`/`hashCode`/`toString` liệt kê trường), `currentHouseholdFrom(member: …)` (:186-221) đọc `member['role']`, chưa đọc `write_locked`. Thêm `writeLocked` vào `CurrentHousehold` + parse (`member['write_locked'] == true`).
- `lib/data/firestore/firestore_household_repository.dart:184-192` -- đã chuyển nguyên map member vào `currentHouseholdFrom`; không cần đổi adapter.
- `lib/presentation/shell/app_bottom_nav.dart` -- `AppBottomNav({currentIndex, onTabSelected, onRecord})`; hàng `item(0,0), item(1,1), slot trống, item(2,3), item(3,4)` (:121-128) + `Positioned` chứa `FabRecord` (:133-143), `_fabOverhang` dành dải trên cho nút nổi. Đổi `onRecord` thành `VoidCallback?`: `null` → không slot giữa, không `FabRecord`, không dải overhang, sortKey 0–3.
- `lib/presentation/shell/app_shell.dart:96-104` -- compact/medium tạo `AppBottomNav(onRecord: () {})`; dùng `shownHouseholdOf(ref.watch(currentHouseholdProvider))` (đã import ở :59) để quyết định có [+].
- `lib/presentation/household/household_identity.dart:21-30` -- `shownHouseholdOf` (loading/error → null), `roleLabel` (giữ nguyên, Người ghi tạm khoá vẫn "Người ghi").
- `lib/presentation/home/home_body.dart:78`, `:104-125` -- `_NoMoneyAccounts(isOwner: role == owner)` → đổi sang quyền `manage_accounts_and_categories`.
- `test/support/fake_household_repository.dart:17-29` -- `testHousehold({role, …})` → thêm `writeLocked`; `membershipOf`, `FakeHouseholdRepository.owner/none/loading`, `householdAnswer` (đặt riêng câu trả lời `watchHousehold`), `emit`.
- `test/support/shell_harness.dart` -- `pumpShell(households: …)`, mặc định owner.
- `test/presentation/shell/app_shell_test.dart` (group `compact` :107-345, `touch targets` :977), `app_bottom_nav_test.dart` (:37-90, tap vùng nổi của [+]), `shell_golden_test.dart` (golden owner, không đổi), `test/presentation/home/home_body_test.dart:159-214` (owner vs editor/viewer), `test/domain/household/household_test.dart:91+` (`currentHouseholdFrom`).
- `functions/src/command/define_command.ts` -- `CommandContext` (`uid`, `db`, `writes.get`, `setHouseholdId`), `HttpsError` giữ code; chỉ đọc.
- `functions/src/commands/create_household.ts` -- hằng `HOUSEHOLDS_COLLECTION`, hình dạng member (`role`, `status`, `write_locked`, `membership_id`); chỉ đọc.
- `functions/test/support/sample_command.ts` -- mẫu Command chỉ dùng trong test (không export ở `src/index.ts`); `functions/test/create_household.test.ts:57-62` -- `request(data, uid)` giả auth, `testEnv.wrap`; `functions/test/support/emulator.ts` (`requireFirestoreEmulator`). `npm test` chạy `test/**/*.test.ts`.
- `firestore.rules:16-61` -- `isActiveMember`, `isHouseholdOwner` (role từ member doc), `settings` update chỉ owner (:216-230), `members` self-update (:170-201). Chỉ thêm comment bảng FR-5 ↔ hàm Rules; không đổi logic.
- `test/rules/firestore.test.ts:354-776` -- seed 2.1 (`seedHouseholds`, `memberData`, hằng `OWNER/EDITOR/VIEWER/LEFT/OUTSIDER/DELETED_OWNER`); giữ nguyên. `test/rules/package.json` chạy `node --test "*.test.ts"` (file helper không đuôi `.test.ts` không bị chạy riêng); `tsconfig.json` `include: ["*.ts"]` (helper phải ở thư mục gốc `test/rules/` hoặc mở rộng `include`), `noUnusedLocals`.
- `integration_test/app_test.dart` -- `_expectNewHome` (:982), vòng ba tab (:452-460, ảnh `07`–`09`), `_firestoreRest` (:890), `_ownerHeaders` (`Bearer owner`, bỏ qua Rules), `_pumpUntil`/`_pumpUntilFound`, `_inBottomNav`, `_expectHouseholdOnServer` (lấy `householdId` qua `currentHouseholdIdProvider`, kiểm `permission-denied` bằng `FirebaseException`).

## Tasks & Acceptance

**Execution:**
- `test/fixtures/role_permissions.json` -- tạo: `{ "permissions": [6 mã], "access": { "owner": [...], "editor": [...], "locked_editor": [...], "viewer": [...] } }` đúng bảng Design Notes -- nguồn duy nhất để ba nơi cài kiểm cùng bảng.
- `lib/domain/household/permissions.dart` -- tạo: `enum HouseholdPermission` (6 giá trị, `wireName` = mã fixture), `enum HouseholdAccess` (owner, editor, lockedEditor, viewer; `wireName` `owner|editor|locked_editor|viewer`), `HouseholdAccess householdAccessOf(HouseholdRole role, {required bool writeLocked})`, `Set<HouseholdPermission> permissionsOf(HouseholdAccess)` (switch tường minh, không suy luận), `bool householdCan(HouseholdRole role, HouseholdPermission p, {required bool writeLocked})` -- AC 1.
- `lib/domain/household/household.dart` -- `CurrentHousehold.writeLocked` (mặc định `false`, có trong `==`/`hashCode`), getter `access` và `bool can(HouseholdPermission)`; `currentHouseholdFrom` đọc `write_locked` (`== true`, giá trị lạ → `false`) -- vai trò chỉ từ member doc.
- `lib/presentation/shell/app_bottom_nav.dart` -- `onRecord` thành `VoidCallback?`; `null` → bốn ô đều nhau, không `FabRecord`, không dải overhang; cập nhật doc comment.
- `lib/presentation/shell/app_shell.dart` -- compact/medium: `onRecord` chỉ khác `null` khi `shownHouseholdOf(...)?.can(HouseholdPermission.recordTransactions) == true`.
- `lib/presentation/home/home_body.dart` -- nút "Tạo Tài khoản tiền" theo `current.can(HouseholdPermission.manageAccountsAndCategories)`.
- `functions/src/command/household_access.ts` -- tạo: kiểu `HouseholdPermission`, `HouseholdAccess`, hằng `PERMISSIONS_BY_ACCESS` (tường minh), `accessOf(role, writeLocked)`, `hasPermission(access, permission)`, `requireHouseholdPermission({db, writes, uid, householdId, permission})` → `{ role, writeLocked, membershipId }`; đọc `households/{hid}` rồi `members/{uid}` qua `writes.get`; từ chối khi Hộ không có / `deleted_at != null`, member không có / `status != 'active'` / role lạ, quyền lạ, hoặc thiếu quyền -- khuôn cho Command 2.3+.
- `functions/test/support/household_access_command.ts` -- tạo Command chỉ dùng trong test `checkHouseholdPermission` (`defineCommand`, parse đúng key `{household_id, permission}`, `setHouseholdId`, gọi `requireHouseholdPermission`, trả kết quả); không export ở `src/index.ts`.
- `functions/test/household_access.test.ts` -- tạo: (a) thuần: `PERMISSIONS_BY_ACCESS` và `accessOf` khớp fixture từng ô, cờ khoá trên owner/viewer bị bỏ qua; (b) trên Emulator qua `checkHouseholdPermission`: seed Hộ có owner, editor, editor khoá, viewer, `left`, `removed`, Hộ đã xoá; với mỗi người × 6 quyền kiểm cho phép / `permission-denied` theo fixture; người ngoài, Hộ không tồn tại, quyền lạ, `owner_uid` trỏ vào viewer → `permission-denied`; dòng audit `failed` có `failure_code: permission-denied`, không ghi document nào khác.
- `firestore.rules` -- chỉ thêm comment ánh xạ bảng FR-5 → hàm Rules (`isActiveMember` = đọc sổ, `isHouseholdOwner` = quản lý Tài khoản tiền/Quỹ chung/Danh mục/Cài đặt/Thành viên; ghi Giao dịch & Quỹ riêng thêm hàm khi có collection, phải xét `write_locked`).
- `test/rules/roles.ts` -- tạo helper (Design Notes "Helper test Rules theo Vai trò"): danh sách người thử, tập `READERS`/`RECORDERS`/`OWNER_ONLY`/`NOBODY` đọc từ fixture, `seedRoleHousehold`, `expectRoleAccess` -- AC 4.
- `test/rules/firestore.test.ts` -- thêm describe `role table (Story 2.2)` dùng helper cho mọi đường dẫn Hộ hiện có: đọc `households/{hid}`, `members` (get/list), `memberships` của mình, `settings`, `categories` → `READERS`; ghi `households`, `memberships`, `categories`, tạo/xoá `members` → `NOBODY`; tự sửa `display_name` của mình → `READERS`; sửa `display_name`/`role` của người khác → `NOBODY`; update `settings/period` và `settings/currency` → `OWNER_ONLY`; ca `owner_uid` trỏ vào viewer: viewer vẫn bị từ chối ghi `settings`. Kiểm thêm helper tự phát hiện sai: một lần gọi với tập cho phép sai phải ném lỗi nêu tên người thử. Giữ nguyên mọi test 2.1.
- `test/domain/household/permissions_test.dart` -- tạo: đọc fixture (`File('test/fixtures/role_permissions.json')`) và kiểm đủ 24 ô của `permissionsOf`; `householdAccessOf` cho 3 role × 2 cờ khoá; `householdCan`.
- `test/domain/household/household_test.dart` -- `currentHouseholdFrom`: `write_locked` true/false/thiếu/lạ; `owner_uid` không ảnh hưởng Vai trò (household có `owner_uid` = uid mình, member `viewer` → `viewer`); `can()` của editor khoá.
- `test/support/fake_household_repository.dart` -- `testHousehold(writeLocked: …)`.
- `test/presentation/shell/app_bottom_nav_test.dart`, `app_shell_test.dart` -- `onRecord: null` → 4 ô, không `FabRecord`, thứ tự semantics Trang chủ, Sổ, Báo cáo, Hộ, chạm từng ô vẫn đúng index; shell: viewer và editor khoá → 4 ô không [+], owner và editor → có [+], Hộ loading/error (`householdAnswer`) → không [+]; đổi Vai trò owner → viewer qua fake (`householdAnswer`/emit) thì [+] biến mất và chip đổi mà không rời màn; cỡ medium cũng vậy; touch target của bar 4 ô; 200% chữ không overflow với 4 ô.
- `test/presentation/home/home_body_test.dart` -- editor khoá không thấy nút "Tạo Tài khoản tiền".
- `integration_test/app_test.dart` -- sau vòng ba tab (compact): lấy `householdId` qua `currentHouseholdIdProvider`, PATCH REST `Bearer owner` `members/{uid}` `role: viewer` (`updateMask.fieldPaths=role`); chờ `FabRecord` biến mất; kiểm chip "Người xem", bottom-nav đủ 4 nhãn tab, Home (về tab Trang chủ) có câu "Chủ hộ chưa tạo Tài khoản tiền" và không có nút; chụp `09b-viewer`; app (đang là viewer) update `settings/period` qua `FirebaseFirestore.instance` → `permission-denied`; PATCH lại `role: owner`, chờ `FabRecord` hiện lại rồi đi tiếp như cũ.

**Acceptance Criteria:**
- Given bảng FR-5, when chạy `flutter test test/domain/household/permissions_test.dart`, then 24 ô của hàm thuần khớp fixture, Người ghi không quản lý Danh mục, và Vai trò chỉ đọc từ member doc (test `owner_uid` pass).
- Given Người xem (hoặc Người ghi tạm khoá) đang mở app compact/medium, when xem bất kỳ tab nào, then không có [+] và bottom-nav có đúng 4 ô; Home không có nút "Tạo Tài khoản tiền"; không nút nào hiện mờ.
- Given client bị can thiệp (Người xem ghi `settings`, Người ghi sửa `members` của người khác, viewer có `owner_uid`), when ghi Firestore hoặc gọi Command qua `requireHouseholdPermission`, then bị từ chối và mỗi trường hợp có test Rules hoặc test Command trên Emulator.
- Given story sau thêm collection, when viết test Rules, then dùng `expectRoleAccess` với một trong các tập Vai trò của fixture để kiểm mọi người thử (owner, editor, editor khoá, viewer, `left`, `removed`, người ngoài, chủ Hộ đã xoá, chưa đăng nhập) trong một lời gọi.
- Given automation test Android trên Emulator, when Vai trò đổi sang Người xem ở máy chủ, then [+] biến mất, chip "Người xem", ghi `settings` bị từ chối, và có ảnh `09b-viewer`.

## Spec Change Log

## Review Triage Log

### 2026-11-29 — Review pass
- verdicts: 28 findings — high 0, medium 3, low 22, false 3, maybe-false 0
- findings:
  - `[low]` `[patch]` (Blind) Comment FR-5 trong `firestore.rules` nói Danh mục và Thành viên do `isHouseholdOwner` quản lý, nhưng thực tế chúng chỉ Command ghi — sửa comment: chỉ `settings` dùng `isHouseholdOwner`; Danh mục, Tài khoản tiền, Thành viên hiện chỉ Command ghi, rule client sau này phải dùng `isHouseholdOwner`.
  - `[low]` `[reject]` (Blind) `permission` của `requireHouseholdPermission` kiểu `string` nên lỗi gõ mã quyền vẫn biên dịch — test của chính Command dùng nó sẽ bắt ngay (mọi người gọi bị từ chối); đổi kiểu phải thêm bước kiểm ở Command test.
  - `[low]` `[patch]` (Blind) ID Hộ như `.`, `..`, `__x__`, quá dài đi tới `writes.get` và ra `internal` thay vì `permission-denied` — nhóm G1: helper từ chối mọi `householdId` không phải UUID v7 (dùng chung regex `UUID_V7` chuyển sang `request_checks.ts`).
  - `[low]` `[reject]` (Blind) Tên collection `households` lặp ở `household_access.ts` — đường dẫn cố định theo spine, không bao giờ đổi tên; import từ `create_household.ts` sẽ đăng ký thêm function.
  - `[false]` `[reject]` (Blind) `household.dart` và `permissions.dart` import lẫn nhau — Dart cho phép import vòng trong cùng package, cả hai cùng ở `domain/household/`, analyzer sạch; không nêu được tác hại cụ thể.
  - `[low]` `[patch]` (Blind) `householdCan` không được giao diện dùng, doc nói "UI asks householdCan" sai — `CurrentHousehold.can` gọi qua `householdCan`, sửa doc.
  - `[low]` `[patch]` (Blind) Bảng Vai trò thiếu ca tự sửa trường chỉ Command ghi (Người ghi khoá tự mở khoá) — thêm ca `update-own-server-fields` (`write_locked: false`, `status: active`) → `NOBODY`.
  - `[low]` `[patch]` (Blind) Comment describe nói bảng phủ "mọi đường dẫn Hộ" nhưng member doc của chính mình / collection-group (người `left`… đọc được) không biểu diễn được bằng tập `RoleActor` — sửa comment: hai đường này vẫn do test 2.1 phủ.
  - `[low]` `[reject]` (Blind) Chủ hộ thấy bottom-nav nhảy từ 4 sang 5 ô khi Hộ tải xong — đánh đổi có chủ ý của Design Notes (fail-closed để Người xem không thấy [+] thoáng qua); Hộ đọc từ cache, thường dưới một giây; đổi cần thiết kế lại.
  - `[low]` `[patch]` (Blind) Nhánh `membership_id` thiếu, `write_locked` dạng chuỗi/số, Hộ không có trường `deleted_at` chưa có test phía TypeScript — nhóm G1: test gọi trực tiếp `requireHouseholdPermission`.
  - `[low]` `[patch]` (Blind) Tên test "refuses a request of the wrong shape before reading anything" nói quá điều nó kiểm — đổi tên.
  - `[low]` `[reject]` (Blind) Không kiểm fixture hợp lệ (mã lạ/trùng bị bỏ qua) — lỗi gõ mã có quyền thật đã làm test lệch ô thất bại; mã thừa vô hại; thêm kiểm là thêm nhánh.
  - `[low]` `[reject]` (Blind) Chưa có quyền "Thành viên active bất kỳ" cho `leaveHousehold` — mọi Vai trò active đều có `read_book`; 2.7 tự quyết, thêm API bây giờ là suy đoán.
  - `[low]` `[reject]` (Blind) `_setRole` trong automation test không ghi `server_updated_at`, không `addTearDown`, không thử Người ghi khoá đầu-cuối — chỉ là giả lập trong test, app chưa đọc `server_updated_at` của member; dữ liệu Emulator tạm; Người ghi khoá có widget test.
  - `[low]` `[patch]` (Edge) `householdId` `.`/`..`/`__x__`/quá dài → `internal` — nhóm G1.
  - `[low]` `[patch]` (Edge) Regex ID của Command test nhận ID dành riêng `__x__` — nhóm G1 (helper từ chối trước khi đọc).
  - `[low]` `[reject]` (Edge) uid chứa `/` (chỉ có với custom token) đọc nhầm document lồng — app chỉ dùng Google/email, không phát custom token; sửa là thêm guard.
  - `[medium]` `[patch]` (Edge) Ca ghi `settings` trong test Rules dùng `OWNER_ONLY` (cột `manage_members`) thay vì cột `manage_accounts_and_categories` mà spec gán cho Cài đặt Hộ → nếu đổi giả định FR-5 thì test Rules không phát hiện lệch — nhóm G2: thêm `ACCOUNT_MANAGERS` và dùng cho các ca `settings`.
  - `[low]` `[reject]` (Edge) Tập `allowed` có Vai trò không nằm trong `ACTORS` thì không bao giờ được thử — chỉ xảy ra khi fixture thêm Vai trò mới; thêm guard là thêm nhánh.
  - `[low]` `[patch]` (Edge) Comment describe nói phủ mọi đường dẫn Hộ — cùng gốc, cùng bản vá với dòng Blind tương ứng.
  - `[low]` `[patch]` (Edge) Comment rules nói Danh mục/Thành viên dùng `isHouseholdOwner` — cùng gốc, cùng bản vá với dòng Blind tương ứng.
  - `[medium]` `[patch]` (VG) Nhánh ID rỗng/có `/` và `membership_id` không phải chuỗi của `requireHouseholdPermission` không test nào chạy tới — nhóm G1: test gọi trực tiếp helper trong transaction Emulator.
  - `[low]` `[reject]` (Intent) "Bất kỳ màn nào" chỉ phủ [+] và nút Home, chưa có widget ẩn-theo-quyền dùng chung — các nút khác chưa tồn tại; `CurrentHousehold.can` là API dùng chung cho màn sau.
  - `[false]` `[reject]` (Intent) Không có test mới cho sidebar expanded với Người xem — sidebar không có [+] ở bất kỳ Vai trò nào; không có gì để ẩn.
  - `[low]` `[reject]` (Intent) Chưa Command thật nào dùng `requireHouseholdPermission` — ở P1 hiện chưa có Command nào cần Vai trò (`createHousehold` không có Vai trò); helper được test qua Command test, 2.3+ dùng.
  - `[low]` `[reject]` (Intent) Rules chưa xét `write_locked`, `RECORDERS` chưa dùng — chưa có collection ghi Giao dịch/Quỹ riêng; comment rules giao cho story thêm collection đó.
  - `[medium]` `[patch]` (Intent) Test Rules gắn `settings` với cột `manage_members` thay vì `manage_accounts_and_categories` — nhóm G2.
  - `[false]` `[reject]` (Intent) Auditor không chạy test nên chưa xác nhận pass — đã chạy: `flutter test` 1093 pass, functions 153, rules 137, automation Android pass.

### 2026-11-29 — Review pass
- verdicts: 24 findings — high 0, medium 3, low 17, false 4, maybe-false 0
- findings:
  - `[low]` `[patch]` (Blind) Comment FR-5 trong `firestore.rules` nói test Rules phủ "mọi đường dẫn Hộ" bằng `roles.ts`, nhưng member doc của chính mình và collection-group `members` chỉ do test 2.1 phủ — sửa comment nêu rõ hai ngoại lệ.
  - `[low]` `[patch]` (Blind) Ví dụ đầu `test/rules/roles.ts` dùng `OWNER_ONLY` cho `settings/period`, trái với G2 vòng trước (cột `manage_accounts_and_categories`) — đổi ví dụ sang `ACCOUNT_MANAGERS`.
  - `[low]` `[reject]` (Blind) Rules nên có hàm theo tên quyền thay vì `isHouseholdOwner` để dễ đổi khi giả định Danh mục lật — hiện chỉ `settings` dùng hàm này, tìm và đổi bằng grep là đủ; thêm hàm và đổi Rules là hơn một sửa trực tiếp, trong khi story giữ nguyên Rules.
  - `[low]` `[patch]` (Blind) Doc của `read_book` (Dart và TS) không nói rằng quyền này không bao giờ phủ vùng riêng của Thành viên khác (FR-13) — thêm một dòng doc ở `permissions.dart` và `household_access.ts`.
  - `[medium]` `[defer]` (Blind) CI không chạy test functions/Rules nên lời hứa "một fixture giữ ba bản khớp nhau" chỉ được kiểm ở máy dev — có từ trước story, sửa phải đổi `.github/`; cùng gốc với dòng VG, ghi vào `deferred`.
  - `[low]` `[defer]` (Blind) Người ghi tạm khoá / Người xem tự sửa được `display_name`, `accepts_private_transfers`, `private_receiving_currency` của mình — rule self-update có từ 2.1 (`git show 5d9a969:firestore.rules` đã có), story không được đổi hành vi Rules; ghi vào `deferred` để quyết định sản phẩm.
  - `[false]` `[reject]` (Blind) `command/household_access.ts` import từ `commands/request_checks.ts` làm ngược chiều phụ thuộc — `request_checks.ts` không import gì nên không thể có vòng; không nêu được tác hại cụ thể.
  - `[low]` `[patch]` (Blind) Test `CurrentHousehold` khẳng định `hashCode` của hai đối tượng khác nhau phải khác — hợp đồng `hashCode` không hứa điều đó; xoá dòng đó, giữ kiểm `isNot(unlocked)`.
  - `[low]` `[patch]` (Blind) Tên test "the role sets come from the fixture" nói quá điều nó kiểm (so với literal) — đổi tên thành "the role sets hold the current fixture values".
  - `[low]` `[reject]` (Blind) Bước Người xem ghi `settings` trong automation test thiếu đối chứng dương sau khi đổi lại Chủ hộ — payload (`start_day` 6, `server_updated_at`) hợp lệ theo Rules và cùng dạng với ca `settings-period` của bảng Vai trò, nơi owner được phép; thêm bước ghi rồi khôi phục là hơn một sửa trực tiếp.
  - `[low]` `[patch]` (Blind) Một dòng doc trong `household_access.ts` dài gấp đôi vì chưa ngắt lại — ngắt lại đoạn doc.
  - `[low]` `[reject]` (Blind) Test gọi trực tiếp dùng `as unknown as CommandWrites` che thay đổi interface — chỉ trong test, lệch sẽ lộ ngay bằng lỗi chạy; đổi kiểu tham số helper là thêm bề mặt công khai.
  - `[low]` `[reject]` (Edge) uid chứa `/` làm `doc(uid)` ném lỗi không phải `HttpsError` — carried: app không phát custom token, đã loại ở vòng trước.
  - `[low]` `[reject]` (Edge) `membership_id` là chuỗi rỗng — chỉ có khi dữ liệu hỏng (Command luôn ghi UUID); sửa là thêm guard.
  - `[medium]` `[patch]` (Edge) `expectRoleAccess` dùng Hộ cố định `${prefix}-${actor}`; trên Emulator dùng lại (cổng `run_epic.sh`, các phiên sửa CI), một lần tạo được phép ở lượt trước biến lần tạo lượt sau thành update và bị xét bằng rule khác — thêm `RUN_ID` (`Date.now()` base 36) vào ID Hộ, cập nhật comment đầu file.
  - `[low]` `[reject]` (Edge) Test `settings` dùng `ACCOUNT_MANAGERS` trong khi phần Tasks của spec ghi `OWNER_ONLY` — lựa chọn có chủ ý của G2 vòng trước (Design Notes gán Cài đặt Hộ cho `manage_accounts_and_categories`); sửa là sửa spec.
  - `[medium]` `[defer]` (VG) Nửa máy chủ của bảng FR-5 (`household_access.ts`, ma trận Rules) không được CI hay cổng trước PR tự động chạy — có từ trước; sửa đổi `.github/` hoặc prompt agent trong `run_epic.sh`; nhóm với dòng Blind tương ứng, ghi vào `deferred`.
  - `[low]` `[reject]` (Intent) Rules chỉ kiểm 2/6 cột, `RECORDERS`/`OWNER_ONLY` chưa dùng, Người ghi tạm khoá chỉ có ở comment — carried: chưa có collection ghi Giao dịch/Quỹ riêng, đã loại ở vòng trước.
  - `[low]` `[patch]` (Intent) Test gắn `settings` với cột `manage_accounts_and_categories` còn comment Rules chỉ nói "the owner only" — sửa comment Rules: "household settings writes (manage_accounts_and_categories, the owner only)".
  - `[false]` `[reject]` (Intent) Helper trả camelCase còn intent ghi `{role, write_locked, membership_id}` — dòng intent ở mức Command ("Command, đủ quyền"), và Command thử trả đúng snake_case.
  - `[false]` `[reject]` (Intent) Helper từ chối thêm `householdId` không phải UUID v7 và member thiếu `membership_id` — mọi `hid` là UUID v7 do app sinh (AD-7), `createHousehold` luôn ghi `membership_id`; hai ca chỉ có với dữ liệu không hợp lệ, từ chối là fail-closed đúng thông điệp cố định.
  - `[low]` `[reject]` (Intent) Người ghi tạm khoá chỉ được kiểm ở widget test và parse domain, không đầu-cuối — carried: đã loại ở vòng trước.
  - `[low]` `[reject]` (Intent) `shownHouseholdOf` ẩn [+] cả khi đang tải lại có giá trị cũ — cùng chiều fail-closed với intent; đã ghi ở rủi ro còn lại (chuyển Hộ 2.5).
  - `[false]` `[reject]` (Intent) Sidebar expanded không có test Người xem — carried: sidebar không có [+] ở mọi Vai trò.

## Design Notes

**Bảng quyền** (mã fixture; ✓ = có):

| access \ permission | `read_book` | `record_transactions` | `manage_accounts_and_categories` | `manage_own_private_funds` | `manage_members` | `buy_plan` |
| --- | --- | --- | --- | --- | --- | --- |
| `owner` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `editor` | ✓ | ✓ | | ✓ | | ✓ |
| `locked_editor` | ✓ | | | | | ✓ |
| `viewer` | ✓ | | | | | |

`manage_accounts_and_categories` gồm Tài khoản tiền, Quỹ chung, Danh mục và Cài đặt Hộ (AD-6: `settings` do Chủ hộ ghi). `manage_members` gồm mời, xoá Thành viên, đổi Vai trò, chuyển quyền.

**Helper test Rules theo Vai trò** (`test/rules/roles.ts`): mỗi người thử có Hộ **riêng** (`${prefix}-${actor}`) được seed lại trước lần thử của họ, nên một lần ghi thành công không ảnh hưởng người sau. Người thử: `owner`, `editor`, `locked_editor`, `viewer` (active); `left`, `removed` (member doc của chính họ còn, status kết thúc); `outsider` (đăng nhập, không có member doc); `deleted_owner` (owner active của Hộ có `deleted_at`); `signed_out`. Mọi Hộ được seed đủ các member trên (uid cố định theo vai, ví dụ `role-owner`), `settings/period`, `settings/currency`, một Danh mục; tham số `seed?(adminDb, hid)` thêm document riêng của collection. Ví dụ dùng:

```ts
await expectRoleAccess(testEnv, {
  prefix: 'settings-period',
  allowed: OWNER_ONLY,
  attempt: ({ db, hid }) =>
    db.doc(`households/${hid}/settings/period`).update({ start_day: 2, server_updated_at: serverTimestamp() }),
});
```

Lỗi được gom và ném một lần, nêu từng người thử sai ("viewer: expected denied, got allowed"). Tập `READERS` = `access` có `read_book`, `RECORDERS` = có `record_transactions`, `OWNER_ONLY` = có `manage_members`, `NOBODY` = `[]`; người thử `left`/`removed`/`outsider`/`deleted_owner`/`signed_out` không bao giờ thuộc tập nào.

**[+] khi đang tải:** ẩn (fail-closed) để Người xem không thấy [+] thoáng qua lúc mở app; Chủ hộ chỉ thấy [+] xuất hiện sau khi Hộ tải (thường dưới một giây, từ cache). Golden shell dùng fake đã có Hộ nên không đổi.

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed lib test integration_test tool test_driver` -- expected: 0 file đổi
- `flutter analyze` -- expected: không có issue
- `dart run tool/check_imports.dart` -- expected: exit 0
- `flutter test` -- expected: tất cả pass, golden không đổi
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: tất cả pass (gồm test 2.1)
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator (sau `npm --prefix functions run build`) -- expected: pass, có ảnh `09b-viewer`

## Auto Run Result

Status: done

**Tóm tắt:** Bảng quyền FR-5 (4 Vai trò hiệu lực × 6 quyền) nằm trong một fixture chung `test/fixtures/role_permissions.json` và được cài ba nơi, mỗi nơi có test kiểm theo fixture: hàm thuần Dart `domain/household/permissions.dart` (giao diện dùng qua `CurrentHousehold.can`), helper Command `requireHouseholdPermission` (TypeScript, đọc trong transaction, mọi lý do từ chối đều là cùng một `permission-denied`), và các tập Vai trò của helper test Rules `test/rules/roles.ts`. Vai trò hiệu lực chỉ suy từ `members/{uid}.role` + `write_locked` (chỉ có nghĩa với `editor`), không bao giờ từ `owner_uid`. Người xem và Người ghi tạm khoá không thấy [+] (bottom-nav 4 ô đều nhau, không slot, không dải nổi); [+] cũng ẩn khi Hộ đang tải, lỗi hoặc không có. Nút "Tạo Tài khoản tiền" theo quyền `manage_accounts_and_categories`. Logic Rules không đổi, chỉ thêm comment ánh xạ bảng.

**File thay đổi:**
- `test/fixtures/role_permissions.json` -- bảng FR-5, nguồn chung cho ba nơi cài.
- `lib/domain/household/permissions.dart` -- `HouseholdPermission`, `HouseholdAccess`, `householdAccessOf`, `permissionsOf`, `householdCan`.
- `lib/domain/household/household.dart` -- `CurrentHousehold.writeLocked`, `access`, `can()`; đọc `write_locked` (chỉ `true` mới tính).
- `lib/presentation/shell/app_bottom_nav.dart`, `app_shell.dart` -- `onRecord: null` → 4 ô không [+]; shell chỉ truyền `onRecord` khi có quyền ghi Giao dịch.
- `lib/presentation/home/home_body.dart` -- nút "Tạo Tài khoản tiền" theo quyền.
- `functions/src/command/household_access.ts` -- bảng phía máy chủ và `requireHouseholdPermission` cho Command 2.3+; từ chối `householdId` không phải UUID v7.
- `functions/src/commands/request_checks.ts`, `create_household.ts` -- `UUID_V7` chuyển sang file dùng chung.
- `functions/test/household_access.test.ts`, `functions/test/support/household_access_command.ts` -- test bảng, ma trận Vai trò × quyền trên Emulator qua Command chỉ dùng trong test, test gọi trực tiếp helper (ID xấu, thiếu `membership_id`, `write_locked` lạ, Hộ không có `deleted_at`).
- `firestore.rules` -- chỉ comment ánh xạ FR-5 → hàm Rules.
- `test/rules/roles.ts`, `test/rules/firestore.test.ts` -- helper `expectRoleAccess` (9 người thử, Hộ riêng mỗi người) và bảng Vai trò cho mọi đường dẫn Hộ hiện có.
- `test/domain/household/*`, `test/presentation/shell/*`, `test/presentation/home/home_body_test.dart`, `test/support/fake_household_repository.dart` -- test 24 ô, `write_locked`, `owner_uid`, bar 4 ô, shell theo Vai trò (360 và 700), tải/lỗi, đổi Vai trò khi đang mở, touch target, chữ 200%.
- `integration_test/app_test.dart` -- đổi Vai trò sang Người xem ở máy chủ: [+] mất, chip "Người xem", ghi `settings` bị từ chối, ảnh `09b-viewer`; đổi lại Chủ hộ.

**Kết quả review (vòng 1):** 28 phát hiện — high 0, medium 3, low 22, false 3. Không có intent_gap hay bad_spec.
- Đã vá (7 nhóm): G1 (medium) helper từ chối mọi `householdId` không phải UUID v7 + test gọi trực tiếp các nhánh từ chối; G2 (medium) test Rules ghi `settings` dùng tập `ACCOUNT_MANAGERS` (cột `manage_accounts_and_categories`) thay vì cột `manage_members`; G3 (low) sửa comment FR-5 trong `firestore.rules`; G4 (low) sửa comment phạm vi của bảng Vai trò; G5 (low) `CurrentHousehold.can` đi qua `householdCan`, sửa doc; G6 (low) thêm ca tự sửa trường chỉ Command ghi (`write_locked`, `status`) → `NOBODY` (đổi `write_locked` theo người thử để luôn là thay đổi thật); G7 (low) đổi tên test sai mô tả.
- Deferred: không có.
- Bị loại (mỗi dòng có lý do trong Review Triage Log): kiểu `string` của `permission`; lặp tên collection; import vòng Dart (false); bottom-nav nhảy 4→5 ô khi tải (đánh đổi fail-closed có chủ ý); không kiểm fixture hợp lệ; chưa có quyền "Thành viên active"; độ trung thực của `_setRole` trong automation test; uid chứa `/` (không có custom token); `allowed` có Vai trò lạ; chưa có widget ẩn-theo-quyền dùng chung; sidebar expanded (false, không có [+]); chưa Command thật nào dùng helper; Rules chưa xét `write_locked`; auditor chưa chạy test (false, đã chạy).

**Đề xuất review tiếp:** `true` — lần đầu vá 2 mục medium (high 0, medium 2, low 5). Rủi ro chưa được review độc lập: (1) helper giờ từ chối mọi `householdId` không phải UUID v7 viết thường, nên Command 2.3+ hay dữ liệu nhập về có `hid` khác dạng (ví dụ từ công cụ ngoài) sẽ bị `permission-denied` thay vì báo lỗi rõ; (2) ca `update-own-server-fields` dùng giá trị khác bản đề xuất (đảo `write_locked` theo người thử) — cần xem có còn phủ đúng ý "Người ghi khoá tự mở khoá" không.

**Kiểm tra đã chạy (cây cuối):**
- `dart format` (lib, test, integration_test, tool, test_driver): 0 file đổi; `flutter analyze`: không có issue; `check_imports`: OK.
- `flutter test`: 1093 pass, 1 skip; golden không đổi.
- `npm --prefix functions run lint` và `build`: OK (chạy lại sau khi bỏ dòng trống thừa ở `create_household.ts`).
- Trên Emulator: functions 157/157, rules 138/138.
- Automation Android (`flutter test integration_test --flavor dev` trên emulator-5554 với Firebase Emulator): pass, gồm bước Người xem.

**Rủi ro còn lại:**
- Rules chưa xét `write_locked`: story đầu tiên thêm collection ghi Giao dịch/Quỹ riêng (Epic 3, 6) phải thêm hàm Rules từ chối Người ghi tạm khoá và test bằng `expectRoleAccess(..., RECORDERS)`.
- Chủ hộ/Người ghi thấy bottom-nav đổi từ 4 sang 5 ô lúc Hộ vừa tải xong (thường dưới một giây, từ cache); khi có chuyển Hộ (2.5) [+] cũng sẽ ẩn thoáng qua.
- Automation test đổi Vai trò bằng REST bỏ qua Rules, thay cho `changeRole` (2.6); không đặt `server_updated_at`.
- Story này không cần deploy Rules mới (logic không đổi); helper Command chưa được Command thật nào dùng nên cũng không cần deploy functions.
- `/security-review` chưa chạy trong phiên này; đây là bước gate trước PR của script.

### Lượt review tiếp theo (2026-11-29)

**Kết quả review:** 24 phát hiện — high 0, medium 3, low 17, false 4. Không có intent_gap hay bad_spec.
- Đã vá (8 mục, medium 1, low 7):
  - (medium) `test/rules/roles.ts`: ID Hộ của `expectRoleAccess` thêm `RUN_ID`, nên chạy lại trên Emulator đang chạy không biến lần tạo được phép thành update.
  - (low) `firestore.rules`: comment nêu settings thuộc cột `manage_accounts_and_categories` và hai đường dẫn bảng Vai trò không phủ.
  - (low) `test/rules/roles.ts`: ví dụ đầu file dùng `ACCOUNT_MANAGERS`.
  - (low) `lib/domain/household/permissions.dart`, `functions/src/command/household_access.ts`: doc `read_book` nói rõ không phủ vùng riêng của người khác (FR-13).
  - (low) `household_access.ts`: ngắt lại dòng doc quá dài.
  - (low) `test/domain/household/household_test.dart`: bỏ khẳng định hai `hashCode` phải khác nhau.
  - (low) `test/rules/firestore.test.ts`: đổi tên test so tập Vai trò với literal.
- Deferred (2): CI và cổng trước PR không chạy test functions và Rules (medium, cần đổi `.github/` hoặc prompt trong `run_epic.sh`); Người ghi tạm khoá và Người xem vẫn tự sửa được các trường hồ sơ riêng trên member doc (low, Rule có từ 2.1, cần quyết định sản phẩm).
- Bị loại (lý do từng dòng ở Review Triage Log): hàm Rules theo tên quyền; chiều import `command/` → `commands/` (false); đối chứng dương trong automation test; kiểu `as unknown as CommandWrites` trong test; uid chứa `/` (carried); `membership_id` rỗng; spec ghi `OWNER_ONLY` cho settings; Rules chỉ kiểm 2/6 cột (carried); camelCase ở helper (false); từ chối `hid` không phải UUID v7 hoặc thiếu `membership_id` (false); Người ghi tạm khoá đầu-cuối (carried); ẩn [+] khi đang tải lại; sidebar expanded (false, carried).
- Hai rủi ro vòng trước đề nghị xem lại: (1) từ chối `hid` không phải UUID v7 không gây hại, vì mọi `hid` do app sinh là UUID v7 (AD-7); (2) không lớp review nào phản đối ca `update-own-server-fields`.

**Đề xuất review tiếp:** `false`. Đây là lượt tiếp theo và không vá mục high nào (đã vá: high 0, medium 1, low 7).

**Kiểm tra đã chạy (cây sau khi vá):**
- `dart format` (lib, test, integration_test, tool, test_driver): 0 file đổi.
- `flutter analyze`: không có issue.
- `check_imports`: OK.
- `flutter test`: 1093 pass, 1 skip.
- `npm --prefix functions run lint` và `build`: OK.
- Trên Emulator (`emulators:exec`): functions 157/157, rules 138/138.
- Automation Android: không chạy lại. Thay đổi trong `lib/` chỉ là doc comment, còn `integration_test/` không đổi. Cổng trước PR của script sẽ chạy lại.

**Rủi ro còn lại:** như vòng trước, cộng hai mục deferred ở trên.
