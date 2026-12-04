---
title: 'Story 5.3: Xoá Hộ'
type: 'feature'
created: '2026-12-04'
baseline_revision: '16429b412c61ef6db68e90ed21eda2b069f93345'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-5-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Gợi ý ghi chú của Hộ đã xoá có thể được ghi lại sau khi job xong, vì rule `users/{uid}/note_suggestions` không kiểm Hộ còn sống và người ghi còn là Thành viên.
    evidence: |-
      Một máy offline ghi Giao dịch kèm gợi ý; khi có mạng, lần ghi Giao dịch bị từ chối nhưng gợi ý (chứa chữ ghi chú) vẫn vào `users/{uid}/note_suggestions` với `household_id` của Hộ đã xoá, và không ai dọn nữa. Có từ Story 3.15 (deferred-work.md đã ghi "máy offline sau khi rời Hộ vẫn ghi lại"); Story 5.3 chỉ làm nó gặp thêm khi xoá Hộ. Sửa: kiểm `household_id` trong rule (cần `get` member) hoặc dọn theo trang trong Command.
    location: >-
      firestore.rules (match /users/{uid}/note_suggestions), functions/src/commands/delete_household.ts (runHouseholdDeletion)
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Chủ hộ chưa có cách nào xoá hẳn một Hộ (ví dụ Hộ thử của mốc tầng 2): chưa có Command `deleteHousehold`, S21 không có "Xoá Hộ", Thành viên duy nhất không có "Rời Hộ", và máy của Thành viên khác không biết Hộ đã bị xoá (FR-31, FR-6, AD-5, AD-6, AD-15, UX-DR380, UX-DR270).

**Approach:** Command `deleteHousehold` (TypeScript, `defineCommand`) chỉ cho Chủ hộ vừa đăng nhập trong 5 phút: trong transaction ghi xác ghi (`households/{hid}.deleted_at`, `members/*.household_deleted_at`, document job), rồi sau commit xoá cứng toàn bộ `households/{hid}` bằng `recursiveDelete` như một job gọi lại được. App thêm luồng hai bước ở cuối S21 (kèm đăng nhập lại khi cần), và mở rộng màn thông báo Story 2.7 thành "Hộ <tên> đã bị xoá" với "Xuất ra file" / "Bỏ" rồi dọn máy.

## Boundaries & Constraints

**Always:**
- **Command `deleteHousehold`** (`functions/src/commands/delete_household.ts`, export ở `index.ts`), request đúng `{household_id}` (UUID v7, `hasExactKeys`), trả `{}`:
  - Hộ còn sống: `requireHouseholdPermission(..., 'manage_members')` (chỉ Chủ hộ). Sau đó kiểm `auth.token.auth_time` (giây): thiếu hoặc cũ hơn 300 giây so với giờ máy chủ → ném `HttpsError('unauthenticated', 'Sign in again to continue.')`, không ghi gì. Đọc mọi `members/*`, rồi trong cùng transaction: cập nhật `households/{hid}` `{deleted_at: serverTimestamp()}`, mỗi `members/{uid}` `{household_deleted_at: serverTimestamp()}`, tạo `jobs/delete_household:{hid}` `{kind: 'delete_household', household_id, uid, member_uids, status: 'running', created_at}` (mọi document đều có `server_updated_at` qua `writes`).
  - Hộ đã có `deleted_at` hoặc không còn: đọc job; job có và `job.uid == uid` → không ghi gì, trả `{}` (bước sau commit sẽ tiếp tục; không đòi `auth_time`). Còn lại → `permission-denied` như `requireHouseholdPermission`.
  - Sau commit (thành công, không phải `refuse`): chạy job `runHouseholdDeletion(db, hid)`: đọc job, `done` hoặc không có thì thôi; xoá `users/{u}/note_suggestions` có `household_id == hid` của mọi `u` trong `member_uids`; `db.recursiveDelete(households/{hid})` (gồm `members`, `memberships`, `settings`, sổ, `invites`, mọi `private/{m}/…` kể cả khi document zone không có); cuối cùng cập nhật job `{status: 'done', finished_at, server_updated_at}` và xoá trường `member_uids`. Thứ tự này giữ job `running` tới khi xong, nên gọi lại thì tiếp tục.
  - `audit_log` có đúng một dòng mỗi lần gọi (qua `defineCommand`, `household_id` = `hid`), không tên, không số tiền.
- **`defineCommand`** thêm hai tuỳ chọn không phá Command cũ: `afterCommit?: (ctx: {db, uid, data, result}) => Promise<void>` chạy sau transaction thành công và trước khi trả lời; lỗi trong đó ghi log `command_failed` (ERROR, `error_type`, stack) rồi ném `publicError(error)`, không thêm dòng audit; và `timeoutSeconds?: number` truyền vào `onCall` (`deleteHousehold` dùng 540). Log `command_succeeded` ghi sau `afterCommit`.
- **Rules:** `match /jobs/{jobId} { allow read, write: if false; }`. `household_deleted_at` không nằm trong `selfFields()` nên Thành viên không tự ghi được. Không nới quyền đọc Hộ đã xoá: máy khác thấy xác ghi qua document Thành viên của chính mình (rule collection-group `members` sẵn có).
- **Domain (pure Dart):** `HouseholdMembership.householdDeleted` (từ `household_deleted_at != null`); `isActive` = `active` và chưa `householdDeleted`. Hàm thuần mới cho biết Hộ nào **bị xoá**: active ở lần trước và ở lần sau có `householdDeleted`, hoặc biến mất khỏi danh sách sau (danh sách trước/sau `null` → rỗng). `endedHouseholdIdsOf` vẫn trả mọi Hộ hết active. `LeaveOption.none` đổi thành `LeaveOption.deleteHousehold`. Use case `DeleteHousehold` gọi `HouseholdMembersRepository.deleteHousehold(hid)`. `Failure` thêm `RecentSignInRequiredFailure` (cùng case ở `failure_message.dart` + ARB).
- **Data:** `deleteHouseholdCommand = 'deleteHousehold'`, payload `{'household_id': hid}`, qua `_callMemberCommand`; riêng Command này `unauthenticated` → `RecentSignInRequiredFailure`. DTO membership đọc `household_deleted_at`.
- **Đăng nhập lại (AuthService + `FirebaseAuthService` + `FakeAuthService`):** `lastSignInAt()` → `Future<DateTime?>` (từ `getIdTokenResult().authTime`); `signInMethod()` → `SignInMethod?` (`google`/`email`, theo `providerData`, có Google thì `google`); `reauthenticateWithGoogle()` (web `reauthenticateWithPopup`, Android `reauthenticateWithProvider`) và `reauthenticateWithEmail(password)` → `Result<void, AuthError>`, thành công thì `getIdToken(true)`. Trên web không `await` gì trước khi mở popup.
- **S21:** cuối màn, chỉ Chủ hộ thấy nút "Xoá Hộ" (key `delete-household`, `OutlinedButton.icon` màu lỗi như "Rời Hộ"); Chủ hộ là Thành viên duy nhất thấy cả "Rời Hộ", và hai nút mở cùng một luồng:
  - **Bước 1** (`ConfirmDialog`): tiêu đề "Xoá Hộ {tên}?"; thân nêu số Thành viên active, số Giao dịch và Tài khoản tiền chưa xoá trong `LedgerSnapshot` đang có (chưa tải thì câu không có số), các loại dữ liệu bị xoá (Danh mục, Mẫu, lịch sử sửa, Quỹ riêng của mọi Thành viên), không khôi phục được, bản sao lưu máy chủ giữ thêm tối đa 14 ngày, muốn giữ thì xuất ra file trước; mở từ "Rời Hộ" thì thêm câu "Bạn là Thành viên duy nhất, nên rời Hộ cũng là xoá Hộ"; còn thay đổi chưa đồng bộ/bị từ chối của Hộ thì nêu số như hộp thoại Rời Hộ. Nút: Huỷ (tiêu điểm đầu) / "Tiếp tục".
  - **Bước 2**: "Xoá hẳn Hộ {tên}?", câu bước cuối. Khi mở, đọc `lastSignInAt()`: `null` hoặc cũ hơn **4 phút** theo `appClockProvider` → chế độ đăng nhập lại: câu "Vì an toàn, hãy đăng nhập lại để xoá Hộ", tài khoản email thì thêm ô mật khẩu; nút "Đăng nhập lại và xoá". Không thì nút "Xoá Hộ" (màu phá huỷ; còn thay đổi chưa đồng bộ thì "Bỏ thay đổi và xoá Hộ"). Lỗi đăng nhập lại hiện ngay trong hộp thoại (`cancelled` thì im lặng); `RecentSignInRequiredFailure` từ máy chủ → hộp thoại chuyển sang chế độ đăng nhập lại.
  - Gửi qua `HouseholdExitController.deleteHousehold(hid)`, giống `leave`: nút bị khoá khi bận; `Ok` → `_clean(discard: true)` không hiện thông báo; `Err` mà không thấy xác ghi → về idle, S21 báo lỗi (`NetworkRequiredFailure` → "Cần mạng để xoá Hộ." + "Thử lại"); `Err` nhưng membership của Hộ đó đã `householdDeleted` → gọi lại Command thêm tối đa 2 lần (tiếp tục job), rồi dọn máy và trả `Ok` dù kết quả thế nào.
- **Máy khác (UX-DR270):** `HouseholdExitController` dùng hàm "bị xoá" để chọn lý do; `HouseholdExitState` thêm `reason` (`ended` | `deleted`). `HouseholdExitGate` với `deleted`: tiêu đề "Hộ {tên} đã bị xoá" (không biết tên: "Hộ này đã bị xoá"), thân "Chủ hộ đã xoá Hộ cùng mọi dữ liệu trên máy chủ. Dữ liệu của Hộ trên máy này sẽ được dọn."; phần số thay đổi, "Xuất ra file", "Bỏ N thay đổi"/"Đã hiểu", dọn máy, chuyển Hộ khác hoặc S3 giữ nguyên như 2.7/5.1.
- Mọi chuỗi qua ARB `vi` + `en` (`@key` có mô tả, placeholder, plural ICU ở `en`). Log, báo lỗi, `audit_log`, job không chứa tên Hộ/Thành viên, số tiền. `toString` kiểu mới không lộ tên.
- `docs/firebase-environments.md`, mục sao lưu `prod`: ghi rằng sao lưu hằng ngày phải giữ đúng 14 ngày (PITR 7 ngày) vì Command xoá dựa vào đó (AD-16, D-4).

**Never:**
- Không trigger Firestore, không scheduled function, không Cloud Tasks (cần tài nguyên đám mây mới — Ask Vuong); job chỉ tiếp tục khi `deleteHousehold` được gọi lại.
- Không cho client xoá hay đọc job; không nới `householdAlive` hay rule đọc `households/{hid}`; không xoá `audit_log`, `consents`, `users/{uid}` hay `last_household_id`.
- Không làm `deleteAccount`, rút lại đồng ý, Storage (Story 5.4/6.6). Không yêu cầu gõ tên Hộ để xác nhận.
- Không sửa `.github/`; không chạy test trên `dev`/`prod`; không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Xoá thành công | Chủ hộ, `auth_time` 1 phút trước; Hộ có Thành viên editor/viewer/left, sổ, invites, settings, 2 vùng `private/{m}` (một không có document zone), gợi ý ghi chú của 2 Thành viên + một của Hộ khác | trả `{}`; mọi document dưới `households/{hid}` hết; gợi ý của Hộ này hết, của Hộ khác còn; job `done`, không còn `member_uids`; 1 dòng audit `succeeded` có `household_id` | — |
| Không phải Chủ hộ | editor/viewer/left/người ngoài | `permission-denied`; không đổi gì; 1 dòng audit `failed` | — |
| Đăng nhập cũ | Chủ hộ, `auth_time` 6 phút trước, hoặc không có | `unauthenticated`; không đổi gì | client: `RecentSignInRequiredFailure` |
| Bị gián đoạn rồi gọi lại | `recursiveDelete` ném lần đầu | lần 1 lỗi, nhưng Hộ có `deleted_at`, mọi member có `household_deleted_at`, job `running`; lần 2 (dù `auth_time` cũ) xoá hết, job `done` | lần 1: lỗi công khai, log `command_failed` |
| Gọi lại sau khi xong | job `done`, cùng uid | `{}`, không ghi gì thêm ngoài dòng audit | — |
| Hộ đã xoá, người khác gọi | job của uid khác / không có job | `permission-denied` | — |
| Request sai | thiếu/thừa khoá, id không phải UUID v7, chưa đăng nhập | `invalid-argument` / `unauthenticated` | — |
| Máy khác thấy xác ghi | membership trước active, sau `householdDeleted`, đang mở Hộ đó | "Hộ <tên> đã bị xoá"; có thay đổi chưa đồng bộ thì nêu số + "Xuất ra file" + "Bỏ N thay đổi" | không bao giờ tự bỏ |
| Máy offline suốt lúc xoá | membership trước active, danh sách sau không còn Hộ đó | như trên (lý do `deleted`) | — |
| Lần tải đầu | trước `null` | không thông báo | — |
| Chủ hộ duy nhất | 1 Thành viên active | thấy "Rời Hộ" và "Xoá Hộ", cùng luồng; bước 1 có câu "Thành viên duy nhất" | — |
| Cần đăng nhập lại | `lastSignInAt` 10 phút trước, tài khoản email | bước 2 có ô mật khẩu; sai mật khẩu → lỗi trong hộp thoại, không gọi Command; đúng → gọi Command | `cancelled` im lặng |
| Mất mạng | offline | "Cần mạng để xoá Hộ." + "Thử lại"; không gọi Command | — |

</intent-contract>

## Code Map

- `functions/src/command/define_command.ts` -- `CommandDefinition` (L148), `defineCommand` (L237: `onCall({region, enforceAppCheck})` L245, transaction L275–294, catch L295–320, log success sau đó); `publicError`, `stamped`, `transactionWrites`. Thêm `afterCommit`, `timeoutSeconds`.
- `functions/src/command/household_access.ts` -- `requireHouseholdPermission` (L126; ném `denied()` khi Hộ có `deleted_at`, L133).
- `functions/src/commands/leave_household.ts` -- mẫu Command đầy đủ (parse, `setHouseholdId`, `requireHouseholdPermission`). `request_checks.ts` (`UUID_V7`, `isPlainObject`, `hasExactKeys`), `end_membership.ts` (L53–123: cách đọc/xoá gợi ý ghi chú `users/{uid}/note_suggestions where household_id`), `create_household.ts` L154 (`deleted_at: null`).
- `functions/src/index.ts` L8–14 -- export Command.
- `functions/test/support/members.ts` -- `request(data, uid)` L20 (thêm tuỳ chọn `authTime` vào `token`), `seedHousehold`, `seedPrivateZone`, `privateZoneDocs`, `seedNoteSuggestion`, `noteSuggestionDocs`, `auditRowsOf`, `assertNoNames`. `functions/test/leave_household.test.ts` L34–126 -- khung test (`functionsTest`, `wrap`, mock `commandLog.write`, `assertRefused`). Test của template: `functions/test/define_command.test.ts`.
- `firestore.rules` -- `householdAlive`/`isActiveMember` L57–70; `audit_log` L110–113 (mẫu khoá kín); `members` self-update + `selfFields()`; collection-group `members` L1050–1059. `test/rules/firestore.test.ts` -- danh sách đường không khớp L52–71, fixture Hộ L714–781, test Hộ đã xoá L802, collection-group L966–972; `test/rules/roles.ts`.
- `lib/domain/household/household.dart` -- `MemberStatus`, `HouseholdMembership` (`isActive`), `householdMembershipFrom`, `CurrentHousehold`, `currentHouseholdFrom` L242.
- `lib/domain/household/member_exit.dart` -- `LeaveHousehold` L27, `LeaveOption`/`leaveOptionOf` L38–57, `endedHouseholdIdsOf` L59–80.
- `lib/domain/household/members_repository.dart` -- port `HouseholdMembersRepository` (`leaveHousehold` L91).
- `lib/domain/core/failure.dart` (sealed `Failure`), `lib/presentation/common/failure_message.dart` (switch đầy đủ).
- `lib/data/firestore/firestore_members_repository.dart` -- hằng Command L85, payload L158, `memberCommandFailureFromCode` L120–128, `_callMemberCommand` L505–532. `lib/data/firestore/firestore_household_repository.dart` -- `watchMemberships` L413–443 (DTO membership). `lib/data/firestore/command_errors.dart`.
- `lib/services/auth_service.dart`, `lib/domain/auth/auth_user.dart` (`AuthError`), `lib/services/impl/firebase/firebase_auth_service.dart` (`_signIn`, `authErrorFromCode` L16–32, Google L166–173, quy tắc popup web L253–255).
- `lib/presentation/household/household_exit_controller.dart` -- `HouseholdExitPhase`, `HouseholdExitState`, `_onMemberships`, `leave` (mẫu cho `deleteHousehold`: `_leavingId`, `_leavingEnded`, `_endedWhileLeaving`), `_clean`, `_restart`.
- `lib/presentation/household/household_exit_gate.dart` -- `_Notice` L125–244 (tiêu đề, thân, `household-exit-export`, nút xác nhận), `_Cleaning`.
- `lib/presentation/household/members_screen.dart` -- `MembersScreenBody` L97–167 (L159–160 gọi `LeaveHouseholdSection`), `LeaveHouseholdSection` L186–336 (`_leave` L197–251 là mẫu hộp thoại có số thay đổi, `_send` L253–286 là mẫu xử lý lỗi + "Thử lại"), `LeaveOwnerSheet`.
- `lib/presentation/household/members_providers.dart` -- `leaveHouseholdProvider` L156 (thêm `deleteHouseholdProvider`), `householdMembersProvider`, `managedHouseholdIdProvider`.
- `lib/app/providers.dart` -- `householdMembershipsProvider` L142, `currentHouseholdProvider` L272, `appClockProvider`, `authServiceProvider`, `pendingChangesProvider`, `syncIssuesProvider`; snapshot sổ: `bookSnapshotProvider` (nguồn của Story 5.1/5.2).
- `lib/presentation/common/` -- `ConfirmDialog`. `lib/l10n/app_vi.arb`, `app_en.arb` (khoá `leaveHousehold*` L1172, `householdExit*` L1220–1276, `exportToFile` L4356); `test/l10n/arb_keys_test.dart`.
- Test support: `test/support/fake_auth_service.dart`, `fake_household_repository.dart` (`emit`, `statuses`), `fake_members_repository.dart` (`leaves`, `leaveResult`, `hold`), `shell_harness.dart`. Test hiện có: `test/presentation/household/members_screen_test.dart` (nhóm "Rời Hộ" L579–1023, ca Chủ hộ một mình L956–963, golden L1068–1085), `household_exit_controller_test.dart` (`_Harness` L23–90), `household_exit_gate_test.dart` (export L234, golden L334), `test/domain/household/member_exit_test.dart`, `household_test.dart`. Test data: `test/data/firestore/firestore_members_repository_test.dart`, `firestore_household_repository_test.dart`.
- `integration_test/app_test.dart` -- `_export` gọi ở L992; `_createHousehold` L1312; `_commandIsLoaded` L1277; `_removeAndLeave` L2132 (mẫu S21 + screenshot); `integration_test/support/firestore_rest.dart`.
- `docs/firebase-environments.md` L1262 -- mục sao lưu `prod`.

## Tasks & Acceptance

**Execution:**
- `functions/src/command/define_command.ts` -- thêm `afterCommit`, `timeoutSeconds` như Boundaries -- job xoá chạy ngoài transaction.
- `functions/src/commands/delete_household.ts`, `functions/src/index.ts` -- `parseDeleteHouseholdRequest`, `deleteHousehold`, `runHouseholdDeletion` -- Command của story.
- `functions/test/delete_household.test.ts` (+ `test/support/members.ts` cho `authTime`) -- mọi hàng Command của I/O Matrix; log/audit không có tên (`assertNoNames`). `functions/test/define_command.test.ts` -- test template cho `afterCommit` (chạy sau commit, lỗi → `command_failed`, không có dòng audit thứ hai) và `timeoutSeconds`.
- `firestore.rules`, `test/rules/firestore.test.ts` -- khoá `jobs/*`; test: mọi actor không đọc/ghi được `jobs/{id}`; Thành viên không tự ghi `household_deleted_at`; vẫn đọc được document Thành viên của mình (có `household_deleted_at`) qua collection-group khi Hộ đã xoá.
- `lib/domain/household/household.dart`, `member_exit.dart`, `members_repository.dart`, `lib/domain/core/failure.dart` -- `householdDeleted`, hàm "Hộ bị xoá", `LeaveOption.deleteHousehold`, `DeleteHousehold`, port, `RecentSignInRequiredFailure`.
- `lib/domain/household/member_exit.dart` -- hàm thuần đếm Giao dịch và Tài khoản tiền chưa xoá của `LedgerSnapshot` cho bước 1.
- `lib/data/firestore/firestore_members_repository.dart`, `firestore_household_repository.dart` -- Command + mapping, đọc `household_deleted_at`.
- `lib/services/auth_service.dart`, `lib/services/impl/firebase/firebase_auth_service.dart`, `lib/domain/auth/` (`SignInMethod`) -- đăng nhập lại.
- `lib/presentation/common/failure_message.dart` -- case mới.
- `lib/presentation/household/members_providers.dart`, `household_exit_controller.dart`, `household_exit_gate.dart`, `members_screen.dart`, file mới `lib/presentation/household/delete_household_flow.dart` (hai hộp thoại) -- luồng hai bước, `deleteHousehold`, lý do `deleted`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- mọi chuỗi mới ở Boundaries.
- `test/support/fake_auth_service.dart`, `fake_members_repository.dart`, `fake_household_repository.dart` -- thêm phần giả cho API mới (ghi lại lần gọi, kết quả cấu hình được, `householdDeleted`).
- Test Dart: `test/domain/household/member_exit_test.dart` + `household_test.dart` (hàm "bị xoá": các hàng Matrix máy khác/offline/lần đầu; `leaveOptionOf`; đếm; `householdMembershipFrom` với `household_deleted_at`), `test/data/firestore/firestore_members_repository_test.dart` (tên Command, payload, mapping `unauthenticated`) và `firestore_household_repository_test.dart` (đọc `household_deleted_at`), `test/services/firebase/firebase_auth_service_test.dart` (đăng nhập lại, `lastSignInAt`, `signInMethod`, theo cách test hiện có), `household_exit_controller_test.dart` (xoá thành công không thông báo; lỗi về idle; lỗi nhưng thấy xác ghi → gọi lại tối đa 2 lần rồi dọn; thông báo `deleted` ở máy khác), `household_exit_gate_test.dart` (tiêu đề/thân `deleted` vi/en, có/không thay đổi chưa đồng bộ, "Xuất ra file"), `members_screen_test.dart` (nút theo vai trò; Chủ hộ duy nhất có hai nút cùng luồng; bước 1 nêu số; bước 2 thường / đăng nhập lại Google / email sai rồi đúng mật khẩu; `RecentSignInRequiredFailure` → chế độ đăng nhập lại; mất mạng + Thử lại; 200% chữ ở 360 px). Cập nhật golden Windows bị đổi (`members_compact`, golden thông báo `household_exit_notice_compact` chỉ khi nó đổi) bằng `--update-goldens`.
- `integration_test/app_test.dart` -- bước mới sau `_export` (chặn bằng `_commandIsLoaded(deleteHouseholdCommand)`): tạo Hộ thử, mở S21, "Xoá Hộ" → bước 1 → bước 2 (đăng nhập lại bằng mật khẩu E2E nếu được hỏi) → app về `_householdName`; `FirestoreRest` không còn `households/<hid>`; `takeScreenshot` ở bước 1 và bước 2.
- `docs/firebase-environments.md` -- ghi chú sao lưu 14 ngày.

**Acceptance Criteria:**
- Given Chủ hộ ở cuối S21, when chạm "Xoá Hộ", then bước 1 nêu số Thành viên và dữ liệu sẽ bị xoá, bước 2 xác nhận lần cuối và đòi đăng nhập lại khi lần đăng nhập đã quá hạn.
- Given xác nhận, when `deleteHousehold` chạy xong, then trên Emulator không còn document nào dưới `households/{hid}` (kể cả `private/*`), có đúng một dòng `audit_log`, và máy Chủ hộ chuyển sang Hộ khác hoặc S3 mà không hiện thông báo "đã bị xoá".
- Given Editor hoặc Người xem, when mở S21, then không có nút "Xoá Hộ".
- Given toàn bộ thay đổi, when chạy kiểm tra như CI, then format, analyze, check_imports, các test Dart đã đổi, lint/build Functions và các file test Functions/Rules đã đổi đều qua.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 32 findings — high 0, medium 6, low 21, false 5, maybe-false 0
- findings:
  - `[medium]` `[patch]` (Blind) Job có thể kẹt `running` mãi: sau 3 lần gọi lỗi máy Chủ hộ vẫn dọn và Hộ biến khỏi danh sách, không còn đường gọi lại — Vá: `HouseholdExitController` gọi tiếp `deleteHousehold` một lần cho mỗi membership có `householdDeleted` mà vai trò Chủ hộ, kể cả ở lần phát đầu sau khi app khởi động lại (máy chủ chỉ tiếp tục khi `job.uid` khớp); thêm test controller.
  - `[low]` `[patch]` (Blind) Client chờ đúng bằng thời hạn máy chủ (540 giây) nên có thể bỏ cuộc trước và báo "Cần mạng" — Vá: client chờ lâu hơn máy chủ.
  - `[medium]` `[defer]` (Blind) Gợi ý ghi chú của Hộ đã xoá có thể được ghi lại sau khi job xong — rule `note_suggestions` không kiểm Hộ; lỗi có từ Story 3.15 (deferred-work.md), ghi vào `deferred`.
  - `[low]` `[reject]` (Blind) Coi "biến mất" là "bị xoá" thì một document Thành viên không đọc được (vai trò/trạng thái lạ do máy chủ mới hơn) sẽ báo nhầm — hiện không có giá trị lạ nào được ghi; cache không làm rơi document của query đang nghe; sửa cần đổi luồng data để phân biệt "không đọc được" với "không còn".
  - `[low]` `[reject]` (Blind) Đăng nhập lại bằng tài khoản Google khác (`user-mismatch`) ra lỗi chung và bị báo; `signInMethod()` `null` thì thử Google — `signInMethod` không thể `null` vì app chỉ có Google và email; chọn nhầm tài khoản hiếm, thông điệp vẫn đúng là thất bại, báo lỗi không mang dữ liệu cá nhân.
  - `[low]` `[reject]` (Blind) "Thử lại" ở snackbar không kiểm lại lần đăng nhập — máy chủ vẫn từ chối và snackbar nói cần đăng nhập lại; mở lại "Xoá Hộ" là có bước đăng nhập lại; thêm luồng riêng là phức tạp thêm.
  - `[low]` `[patch]` (Blind) `householdDataCountsOf` tự xét `deletedAt` thay vì `ledgerVisibility` (trái AGENTS) — Vá: đếm Giao dịch theo `ledgerVisibility(...).isShown`.
  - `[low]` `[reject]` (Blind) Document job giữ `uid`, `household_id` mãi — `audit_log` giữ đúng các ID này theo thiết kế (AD-5); job không thêm dữ liệu cá nhân nào; `member_uids` bị xoá khi xong.
  - `[low]` `[reject]` (Blind) Log `command_failed` của `afterCommit` không có ID Hộ/job — job kẹt tìm được bằng truy vấn `jobs` `status == running`; trường log cố định theo template.
  - `[low]` `[reject]` (Blind) Bước E2E chỉ chạy Android — app khởi động lại bằng tải lại trang trên web, cùng giới hạn như bước 2.7; epic QA chạy Android.
  - `[low]` `[reject]` (Blind) Bước 2 ở chế độ đăng nhập lại không nhắc bỏ thay đổi — đúng spec (nút "Đăng nhập lại và xoá"); bước 1 đã nêu số thay đổi sẽ bỏ.
  - `[low]` `[reject]` (Blind) Test Functions thiếu ca gián đoạn giữa chừng, `server_updated_at` trên xác ghi, hai lần gọi cùng lúc — `recursiveDelete` xoá phần còn lại khi chạy lại; dấu `server_updated_at` do `writes` của template đặt và đã có test template; thêm ca không đổi hành vi.
  - `[low]` `[patch]` (Blind) Mục docs mới thiếu dòng "Not deployed yet" như các mục Command khác — Vá: thêm dòng.
  - `[medium]` `[patch]` (Edge) Ba lần gọi lỗi sau khi thấy xác ghi → máy bị dọn, job còn `running`, không ai gọi lại — cùng gốc với dòng Blind đầu; cùng bản vá.
  - `[low]` `[reject]` (Edge) Membership không đọc được bị coi là Hộ bị xoá — trùng dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Lệnh gọi lỗi trước khi xác ghi tới máy → Chủ hộ thấy thông báo "đã bị xoá" về chính việc mình làm — chỉ khi mất mạng giữa lúc gọi; thông báo vẫn đúng sự thật và máy được dọn đúng; sửa cần thêm trạng thái nhớ Hộ đang xoá.
  - `[low]` `[patch]` (Edge) Ledger lỗi (không tải, không có giá trị) thì bước 1 nói "0 Giao dịch, 0 Tài khoản tiền" — Vá: chỉ nêu số khi ledger có giá trị đã tải; thêm test.
  - `[low]` `[reject]` (Edge) `user-mismatch`/`no-such-provider` ra lỗi chung và bị báo — trùng dòng Blind tương ứng.
  - `[medium]` `[patch]` (Verification) Không test nào ở mức hộp thoại chứng minh đăng nhập lại Google bắt đầu trước mọi `await` (quy tắc popup web) — Vá: test gọi thẳng `onPressed` của `delete-household-confirm` rồi kiểm `auth.calls` ngay.
  - `[low]` `[patch]` (Verification) Lý do `deleted` của Hộ khác kết thúc trong lúc rời/xoá đang chạy chưa có test — Vá: thêm test controller.
  - `[low]` `[patch]` (Verification) Nhánh "lỗi nhưng đã thấy xác ghi" chưa được kiểm là có bỏ thay đổi của Hộ — Vá: test đặt thay đổi chờ và kiểm `pending.discards`.
  - `[low]` `[patch]` (Verification) Thay đổi bị từ chối chưa được test trong hai hộp thoại xoá — Vá: thêm test widget.
  - `[low]` `[patch]` (Verification) Nút "Xoá Hộ" ở S21 bị khoá + vòng tiến độ khi "Thử lại" chạy chưa có test — Vá: thêm test widget.
  - `[medium]` `[patch]` (Verification, khác) Xoá dừng giữa chừng không hoàn tất được từ app — cùng gốc với dòng Blind đầu; cùng bản vá.
  - `[low]` `[reject]` (Verification, khác) Chủ hộ có thể thấy thông báo "đã bị xoá" cho việc mình làm — trùng dòng Edge tương ứng.
  - `[false]` `[reject]` (Intent) Máy khác thấy xác ghi qua document Thành viên thay vì `households/{hid}` — AD-6 làm Hộ đã xoá không đọc được với mọi người; `households/{hid}.deleted_at` vẫn được ghi trước tiên đúng AC; document Thành viên chỉ là đường để máy khác thấy nó.
  - `[medium]` `[patch]` (Intent) Job chỉ tiếp tục khi chính Chủ hộ gọi lại — cùng gốc với dòng Blind đầu; bản vá cho máy Chủ hộ tự gọi lại; bộ quét định kỳ cần Cloud Scheduler (Ask Vuong), ghi ở rủi ro còn lại.
  - `[false]` `[reject]` (Intent) Sao lưu ≤ 14 ngày là bước tay ngoài repo nên lẽ ra phải dừng `blocked` — `prod` hiện chưa có bản sao lưu nào nên điều kiện đang đúng; cài sao lưu 14 ngày đã là mục sẵn có trong `docs/firebase-environments.md` trước khi có dữ liệu thật (cổng phát hành 5.6), không phải bước của story này.
  - `[low]` `[reject]` (Intent) App hỏi đăng nhập lại từ 4 phút, AC nói 5 phút — khoảng đệm có chủ ý cho thời gian đọc hộp thoại và lệch đồng hồ; máy chủ vẫn áp đúng 5 phút.
  - `[false]` `[reject]` (Intent) Bước E2E chưa chạy — batch mode hoãn tới epic QA; đã qua `flutter analyze`.
  - `[false]` `[reject]` (Intent) Bước 1 không đếm Quỹ riêng của Thành viên khác — Chủ hộ không đọc được vùng riêng của người khác (AD-3), nên chỉ nêu được loại dữ liệu; câu chữ nói rõ Quỹ riêng của mọi Thành viên bị xoá.
  - `[false]` `[reject]` (Intent) Thêm `afterCommit`, `householdDeleted`, `household_deleted_at`, đăng nhập lại ngoài story — đều cần để làm đúng AC (xoá cứng ngoài transaction, máy khác thấy xác ghi, đăng nhập lại 5 phút) và có test riêng.

### 2026-12-04 — Review pass (follow-up)
- verdicts: 29 findings — high 0, medium 0, low 21, false 8, maybe-false 0
- findings:
  - `[low]` `[reject]` (Blind) Lần gọi đầu hết giờ (600 giây) rồi thấy xác ghi thì gọi lại thêm 2 lần, mỗi lần tối đa 600 giây, hộp thoại khoá suốt lúc đó — chỉ khi máy chủ chạy hết 540 giây, điều không xảy ra với một Hộ gia đình; thêm giới hạn tổng/backoff là thêm nhánh và trạng thái.
  - `[low]` `[reject]` (Blind) `_resumeDeletions` chỉ thử một lần mỗi phiên, lỗi bị nuốt — chỉ gặp khi xoá đã dừng giữa chừng và app khởi động lúc offline; lần khởi động sau sẽ thử lại; bỏ `id` khỏi `_resumed` khi lỗi không đủ vì Firestore không phát lại danh sách khi có mạng mà dữ liệu không đổi, nên cần thêm một listener mạng.
  - `[low]` `[reject]` (Blind) Máy thứ hai của Chủ hộ gọi tiếp song song và hiện "Chủ hộ đã xoá Hộ…" cho chính Chủ hộ — hai `runHouseholdDeletion` cùng lúc vô hại (xoá lặp document đã mất là no-op, job cập nhật `done` hai lần); câu thông báo vẫn đúng sự thật; sửa cần chuỗi ARB và nhánh mới.
  - `[false]` `[reject]` (Blind) App tắt suốt lúc xoá thì lần mở sau không dọn máy — lần mở app, danh sách đầu đến từ cache (Hộ còn `active`; `membershipsFromSnapshots` chỉ bỏ danh sách cache rỗng), rồi danh sách máy chủ không còn Hộ đó, nên `deletedHouseholdIdsOf` thấy nó biến mất và hiện thông báo + dọn (cùng lý do đã bác ở Story 2.7).
  - `[false]` `[reject]` (Blind) `audit_log` ghi `succeeded` khi `afterCommit` lỗi — dòng audit ghi đúng việc transaction đã commit (xác ghi đã ghi); phần chưa xong được ghi bằng job còn `running` và log `command_failed`; spec quy định không thêm dòng audit.
  - `[false]` `[reject]` (Blind) Quyền xoá dựa vào `manage_members` — hiện chỉ Chủ hộ có quyền này, và đây đúng là cách intent quy định; không có kết quả sai nào ở code hiện tại.
  - `[low]` `[reject]` (Blind) Truy vấn gợi ý ghi chú không phân trang, phần chia lô 500 chưa có test — cùng mẫu với `end_membership.ts` có sẵn; số gợi ý của một Thành viên trong một Hộ nhỏ; vòng chia lô đơn giản.
  - `[low]` `[reject]` (Blind) Không có test cho việc `afterCommit` không chạy khi handler ném hoặc transaction lỗi — đã đọc `define_command.ts`: `parse`, handler và `runTransaction` nằm trong `try` mà `catch` luôn `throw`, nên không tới được `afterCommit`; chỉ thiếu test, không có lỗi.
  - `[low]` `[reject]` (Blind) Không có runbook cho job kẹt mà UI hứa "tối đa 14 ngày" — job kẹt chỉ khi Chủ hộ không mở lại app; đã ghi ở rủi ro còn lại cùng quyết định Cloud Scheduler (Ask Vuong); không có công cụ admin để viết quy trình đúng.
  - `[low]` `[reject]` (Blind) Bước E2E kiểm ít và có thể bị bỏ qua im lặng (`_commandIsLoaded`) — mẫu cổng sẵn có của các bước E2E khác; xoá cả cây (vùng `private/*`, `memberships`, `settings`, job `done`) đã được kiểm trên Emulator trong `delete_household.test.ts`.
  - `[low]` `[patch]` (Blind) Câu "Commands offline" mới ở `docs/firebase-environments.md` vượt khổ dòng 80 ký tự của file — Vá: ngắt lại dòng.
  - `[false]` `[reject]` (Blind) Chủ hộ một mình chạm "Xoá Hộ" thì bước 1 không có câu "Thành viên duy nhất" — intent quy định câu đó chỉ khi mở từ "Rời Hộ"; bước 1 vẫn nêu số Thành viên (1).
  - `[low]` `[reject]` (Edge) `recursiveDelete` dừng sau khi đã xoá `members/*` thì không còn xác ghi cho máy tự gọi tiếp — cần máy chủ chết giữa lúc xoá và cả 3 lần gọi của `_exit` đều lỗi (mỗi lần gọi lại vẫn tiếp tục job vì `households/{hid}` chỉ bị xoá sau cùng); sửa cần đổi thứ tự xoá theo từng collection con.
  - `[low]` `[reject]` (Edge) Khởi động offline với xác ghi trong cache: lần gọi tiếp lỗi `NetworkRequiredFailure` và không thử lại trong phiên — trùng dòng Blind tương ứng.
  - `[low]` `[patch]` (Edge) Chạm ra ngoài hoặc nút "back" khi bước 2 đang gọi Command thì hộp thoại đóng, `_confirm` thấy `!mounted` nên lỗi và "Thử lại" bị mất — Vá: `PopScope(canPop: !busy)` quanh `DeleteHouseholdFinalDialog` (barrier và back đều tôn trọng nó); test mới chạm barrier + `handlePopRoute` lúc bận và kiểm bước 2 còn đó (đã kiểm test hỏng khi bỏ bản vá).
  - `[low]` `[reject]` (Edge) carried — Membership không đọc được (vai trò/trạng thái lạ) bị coi là Hộ bị xoá — như dòng đã bác ở lượt trước; code không đổi.
  - `[low]` `[reject]` (Edge) carried — `signInMethod()` `null` thì thử Google — như dòng đã bác ở lượt trước; code không đổi.
  - `[low]` `[reject]` (Edge) carried — `user-mismatch` ra lỗi chung và bị báo — như dòng đã bác ở lượt trước; code không đổi.
  - `[low]` `[reject]` (Edge) `unauthenticated` vì phiên bị thu hồi cũng thành `RecentSignInRequiredFailure` nên hộp thoại hỏi đăng nhập lại mãi — SDK tự làm mới ID token, token bị thu hồi thì app bị đăng xuất; đăng nhập lại thất bại thì lỗi hiện trong hộp thoại; phân biệt cần thêm `details` ở máy chủ.
  - `[low]` `[reject]` (Edge) carried — Chủ hộ thấy thông báo "đã bị xoá" của chính mình khi mất mạng giữa lúc gọi — như dòng đã bác ở lượt trước; code không đổi.
  - `[false]` `[reject]` (Intent) App tự gọi tiếp `deleteHousehold` (`_resumeDeletions`) không có trong intent — intent chỉ cấm hạ tầng phía máy chủ (trigger, scheduler, Cloud Tasks) và nói job tiếp tục khi `deleteHousehold` được gọi lại; một lần gọi từ app đúng là thế.
  - `[false]` `[reject]` (Intent) Dòng audit vẫn `succeeded` khi `afterCommit` lỗi — trùng dòng Blind tương ứng; đúng Boundaries ("không thêm dòng audit").
  - `[low]` `[reject]` (Intent) Đăng nhập lại thật → máy chủ chấp nhận `auth_time` chỉ được kiểm từng phần; E2E chỉ gõ mật khẩu khi ô hiện ra — E2E không điều khiển được tuổi lần đăng nhập; mỗi nhánh có test widget riêng, `auth_time` có test Emulator; E2E chạy ở epic QA.
  - `[low]` `[reject]` (Intent) Gián đoạn thật (hết 540 giây, mất câu trả lời) và `deadline-exceeded` 600 giây chưa được test — không test được một cách xác định; nhánh tiếp tục job được test bằng `recursiveDelete` ném lần đầu.
  - `[low]` `[reject]` (Intent) Máy thứ hai nghe Firestore thật chưa có test đầu-cuối — controller và gate được test với fake; rule đọc document Thành viên của mình khi Hộ đã xoá có test Rules; E2E nhiều máy ngoài phạm vi.
  - `[low]` `[reject]` (Intent) E2E bỏ qua im lặng khi Command chưa nạp, web không chạy — trùng dòng Blind tương ứng.
  - `[low]` `[reject]` (Intent) Máy thứ hai của Chủ hộ: thông báo + gọi tiếp song song — trùng dòng Blind tương ứng.
  - `[false]` `[reject]` (Intent) Thông báo hiện cho mọi Hộ bị xoá, không chỉ Hộ đang mở — đúng hành vi 2.7/5.1 mà intent giữ nguyên ("như 2.7/5.1"); hàng Matrix mô tả một tình huống, không giới hạn.
  - `[false]` `[reject]` (Intent) Đếm theo `ledgerVisibility` và nhãn "Bỏ thay đổi và xoá Hộ" tính cả thay đổi bị từ chối — đều là cách đọc đúng của intent (Giao dịch "chưa xoá" mà người dùng thấy; thay đổi bị từ chối cũng bị bỏ như hộp thoại Rời Hộ).

## Design Notes

- **Vì sao xác ghi nằm cả trên document Thành viên:** Rules (AD-6) coi Hộ đã xoá như không thể đọc, kể cả với Chủ hộ (test L802). Document Thành viên của chính mình vẫn đọc được qua collection-group, và app đã nghe nó (`householdMembershipsProvider`), nên `household_deleted_at` cho máy khác thấy xác ghi ngay mà không nới Rules. Máy offline suốt lúc xoá chỉ thấy membership biến mất: chỉ `deleteHousehold` xoá cứng document Thành viên, nên "biến mất" cũng nghĩa là "bị xoá".
- **Job tiếp tục được, không scheduler:** transaction ghi xác ghi + job; `recursiveDelete` chạy sau commit trong cùng lần gọi (540 giây là đủ cho một Hộ gia đình). Gián đoạn thì job còn `running` và gọi lại (chỉ cần là người đã bắt đầu, không cần đăng nhập lại) sẽ làm tiếp. Bộ quét định kỳ cần Cloud Scheduler — tài nguyên đám mây mới, để Vuong quyết.
- **Ngưỡng 4 phút ở app, 5 phút ở máy chủ:** chừa thời gian đọc hộp thoại và lệch đồng hồ; máy chủ vẫn là nơi quyết định, và lời từ chối đưa hộp thoại về chế độ đăng nhập lại.
- **Sao lưu ≤ 14 ngày (AD-16, D-4):** không có code; là cấu hình sao lưu `prod` (đã có trong danh sách việc của `docs/firebase-environments.md`, làm bằng tay trước khi có dữ liệu thật).

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed <các file .dart đã đổi>` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test test/services/firebase/firebase_auth_service_test.dart test/domain/household test/data/firestore/firestore_members_repository_test.dart test/data/firestore/firestore_household_repository_test.dart test/presentation/household test/l10n` + test của `failure_message` và mọi file test khác đã đổi -- expected: qua
- `npm --prefix functions run lint` và `npm --prefix functions run build` -- expected: không lỗi
- trong `functions/`: `node --test test/delete_household.test.ts` và file test của `defineCommand` (Emulator đang chạy) -- expected: qua
- trong `test/rules/`: `npx tsc --noEmit` rồi `node --test --test-concurrency=1 firestore.test.ts` (Emulator đang chạy) -- expected: qua
- `flutter test --update-goldens <file golden đã đổi>` -- chỉ golden Windows
- `flutter test` (full), `npm --prefix functions test`, `npm --prefix test/rules test` -- deferred: script batch chạy ngay sau phiên
- `flutter test integration_test --flavor dev` (Android) -- deferred to epic QA (batch mode: chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

**Tóm tắt:** Story 5.3 — Xoá Hộ.
- **Máy chủ:** Command `deleteHousehold` chỉ cho Chủ hộ đăng nhập trong 5 phút (`auth_time`). Trong một transaction nó ghi xác ghi `households/{hid}.deleted_at` (+ `server_updated_at`), `household_deleted_at` trên mọi `members/*` và job `jobs/delete_household:{hid}` (`running`). Sau commit (`afterCommit` mới của `defineCommand`, thời hạn 540 giây) nó xoá gợi ý ghi chú của các Thành viên cho Hộ này, rồi `recursiveDelete` cả cây `households/{hid}` (mọi vùng `private/*`), rồi đánh dấu job `done`. Gọi lại bởi chính Chủ hộ thì tiếp tục job mà không cần đăng nhập lại. Rules khoá `jobs/*`.
- **App:** cuối S21 Chủ hộ có "Xoá Hộ"; Chủ hộ một mình có thêm "Rời Hộ" dẫn vào cùng luồng hai bước. Bước 1 nêu số Thành viên, Giao dịch, Tài khoản tiền, các loại dữ liệu bị xoá, sao lưu ≤ 14 ngày. Bước 2 xác nhận lần cuối và đòi đăng nhập lại (Google popup/provider, hoặc mật khẩu email) khi lần đăng nhập cũ hơn 4 phút hoặc máy chủ từ chối. Máy của Thành viên khác hiện "Hộ <tên> đã bị xoá" (cả khi membership biến mất sau lúc offline), với "Xuất ra file" / "Bỏ N thay đổi", rồi dọn máy. Máy Chủ hộ tự gọi tiếp job khi thấy xác ghi của Hộ mình sở hữu mà job chưa xong.

**File thay đổi (so với baseline):**
- `functions/src/command/define_command.ts` — tuỳ chọn `afterCommit`, `timeoutSeconds`.
- `functions/src/commands/delete_household.ts` (mới), `functions/src/index.ts` — Command và job xoá.
- `firestore.rules` — khoá `jobs/*`; chú thích collection-group `members`.
- `lib/domain/household/household.dart` — `HouseholdMembership.householdDeleted`, `isActive` mới.
- `lib/domain/household/member_exit.dart` — `DeleteHousehold`, `LeaveOption.deleteHousehold`, `deletedHouseholdIdsOf`, `householdDataCountsOf` (theo `ledgerVisibility`).
- `lib/domain/household/members_repository.dart`, `lib/domain/core/failure.dart`, `lib/domain/auth/auth_user.dart` — port `deleteHousehold`, `RecentSignInRequiredFailure`, `SignInMethod`.
- `lib/data/firestore/firestore_members_repository.dart` — gọi Command (chờ 600 giây), `unauthenticated` → `RecentSignInRequiredFailure`.
- `lib/services/auth_service.dart`, `lib/services/impl/firebase/firebase_auth_service.dart` — `lastSignInAt`, `signInMethod`, đăng nhập lại Google/email rồi làm mới ID token.
- `lib/presentation/household/delete_household_flow.dart` (mới), `members_screen.dart`, `members_providers.dart`, `household_exit_controller.dart`, `household_exit_gate.dart`, `lib/presentation/common/failure_message.dart` — luồng hai bước, `deleteHousehold` của controller (gọi lại tối đa 2 lần, tự tiếp tục job), lý do `deleted` của màn thông báo.
- `lib/l10n/app_vi.arb`, `app_en.arb` — chuỗi mới.
- `docs/firebase-environments.md` — mục "Deleting a household", sao lưu `prod` 14 ngày.
- Test: `functions/test/delete_household.test.ts` (mới), `define_command.test.ts`, `support/members.ts`, `support/sample_command.ts`; `test/rules/firestore.test.ts`; Dart: `member_exit_test`, `household_test`, `firestore_members_repository_test`, `firestore_household_repository_test`, `firebase_auth_service_test`, `failure_message_test`, `household_exit_controller_test`, `household_exit_gate_test`, `members_screen_test`, các fake trong `test/support/`; golden Windows `members_compact.png`; `integration_test/app_test.dart` (bước xoá Hộ thử, Android).

**Review:** 32 phát hiện (high 0, medium 6, low 21, false 5, maybe-false 0).
- Đã vá (8 mục): job kẹt `running` không ai gọi lại (medium, 4 dòng cùng gốc: máy Chủ hộ tự gọi tiếp job); test mức hộp thoại cho quy tắc popup web (medium); client chờ lâu hơn máy chủ; đếm Giao dịch theo `ledgerVisibility`; bước 1 không nêu số khi ledger lỗi; dòng "Not deployed yet" ở docs; test lý do `deleted` khi rời/xoá đang chạy; test bỏ thay đổi ở nhánh xác ghi; test thay đổi bị từ chối trong hộp thoại xoá; test nút "Xoá Hộ" khi "Thử lại" chạy.
- Hoãn (1): gợi ý ghi chú có thể được ghi lại cho Hộ đã xoá (rule `note_suggestions`, có từ Story 3.15) — mục `deferred`.
- Bác: 16 low và 5 false, lý do từng dòng ở Review Triage Log (membership không đọc được bị coi là bị xoá; `user-mismatch`; "Thử lại" không đăng nhập lại; job giữ ID; log thiếu ID; E2E chỉ Android; nhãn bước 2 khi đăng nhập lại; test Functions thêm; Chủ hộ thấy thông báo của chính mình khi mất mạng giữa lúc gọi; ngưỡng 4 phút; các dòng Intent về xác ghi trên document Thành viên, sao lưu, E2E hoãn, Quỹ riêng người khác, phần thêm ngoài story).

**Khuyến nghị review tiếp:** `true` — đã vá high 0, medium 2 (nhóm job kẹt và test popup web), low 6. Rủi ro chưa kiểm cụ thể: đường tự tiếp tục job ở máy Chủ hộ (`_resumeDeletions`) mới chỉ được test với fake; chưa chạy thật với Command trên Emulator (lần phát membership đầu sau khi app khởi động lại, Command trả `{}` cho job xong, và không gọi lặp khi offline).

**Kiểm tra đã chạy (batch mode, sau bản vá):**
- `dart format --set-exit-if-changed` trên 29 file Dart đã đổi — 0 đổi. `flutter analyze` — No issues found. `dart run tool/check_imports.dart` — OK.
- `flutter test test/services/firebase/firebase_auth_service_test.dart test/domain/household test/data/firestore/firestore_members_repository_test.dart test/data/firestore/firestore_household_repository_test.dart test/presentation/household test/presentation/common/failure_message_test.dart test/l10n` — 672 test qua.
- `npm --prefix functions run lint`, `npm --prefix functions run build` — không lỗi.
- Trên Emulator đang chạy: `node --test test/delete_household.test.ts test/define_command.test.ts test/leave_household.test.ts` — 66/66 qua; `test/rules`: `npx tsc --noEmit` sạch, `node --test --test-concurrency=1 firestore.test.ts` — 201/201 qua.
- Golden Windows: chỉ `members_compact.png` đổi (có nút "Xoá Hộ"); golden thông báo không đổi.
- Không chạy (theo batch mode): full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script chạy ngay sau phiên); automation test Android/web (bước xoá Hộ thử chỉ qua `flutter analyze`, hoãn tới epic QA); golden Linux.

**Rủi ro còn lại:**
- Không có bộ quét định kỳ: job kẹt chỉ được tiếp tục khi máy Chủ hộ mở app; nếu Chủ hộ không bao giờ mở lại app, dữ liệu đã có xác ghi (không ai đọc được) nằm lại trên máy chủ. Một scheduled function cần Cloud Scheduler — tài nguyên đám mây mới, để Vuong quyết.
- Coi membership biến mất là "Hộ bị xoá": nếu sau này máy chủ ghi vai trò/trạng thái mà app cũ không đọc được, app cũ sẽ báo nhầm "đã bị xoá".
- Sao lưu `prod` 14 ngày (AD-16) vẫn là bước tay trong danh sách việc của `docs/firebase-environments.md`, phải xong trước khi có dữ liệu thật.
- Command, Rules mới chưa deploy lên `dev`/`prod`; đăng nhập lại thật (Google/email) và luồng khởi động lại chỉ được kiểm ở epic QA trên Android.

### Lượt review tiếp (2026-12-04)

**Phạm vi:** review lại toàn bộ diff từ baseline (4 lớp: Blind, Edge Case, Verification Gap, Intent Alignment).

**Review:** 29 phát hiện (high 0, medium 0, low 21, false 8, maybe-false 0); Verification Gap không thấy lỗ hổng nào.
- Đã vá (2, low): bước 2 không đóng được bằng barrier/back khi đang gọi Command (`PopScope(canPop: !busy)` trong `lib/presentation/household/delete_household_flow.dart`, test mới trong `test/presentation/household/members_screen_test.dart`); ngắt lại dòng quá dài ở `docs/firebase-environments.md`.
- Hoãn: không có mục mới.
- Bác: 19 low và 8 false, lý do từng dòng ở Review Triage Log (lượt follow-up); 4 dòng carried từ lượt trước.

**Khuyến nghị review tiếp:** `false` — lượt follow-up không vá high nào (đã vá: high 0, medium 0, low 2).

**Kiểm tra đã chạy (batch mode):** `dart format --set-exit-if-changed` trên 30 file Dart đã đổi — 0 đổi; `flutter analyze` — No issues found; `dart run tool/check_imports.dart` — OK; `flutter test test/presentation/household test/presentation/common/failure_message_test.dart test/l10n` — 285 test qua; test mới hỏng khi bỏ bản vá (đã kiểm rồi khôi phục). Functions/Rules không đổi trong lượt này nên không chạy lại. Không chạy full suite, automation test, golden Linux (batch mode).

**Rủi ro còn lại:** như lượt trước (không có bộ quét job kẹt, cần Cloud Scheduler — Ask Vuong; sao lưu `prod` 14 ngày là bước tay; Command/Rules chưa deploy).
