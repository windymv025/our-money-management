---
title: 'Story 5.4: Xoá tài khoản trong app và rút lại đồng ý'
type: 'feature'
created: '2026-12-04'
baseline_revision: '86047ec1b3943b33da3269bbd53fadbf0a677835'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-5-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-5-3-xoa-ho.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Người dùng chưa tự xoá được tài khoản và dữ liệu của mình trong app, cũng chưa rút lại được đồng ý (FR-31, CR-1, AD-5, AD-15, AD-24, D-4, UX-DR176, UX-DR381): chưa có Command `deleteAccount`, S34 chưa có "Xoá tài khoản" hay "Giới thiệu & pháp lý", và sau S2 không còn chỗ nào đổi lựa chọn Analytics / báo lỗi.

**Approach:** Command `deleteAccount` (TypeScript, `defineCommand`, đăng nhập trong 5 phút) ghi xác ghi trong một transaction (`users/{uid}.deleted_at`, kết thúc mọi membership, đổi tên "Thành viên cũ", chuyển Chủ hộ, xác ghi các Hộ chỉ có mình, document job) rồi sau commit làm job tiếp tục được: thu hồi refresh token, xoá vùng riêng, xoá Hộ chỉ có mình (dùng lại `runHouseholdDeletion`), dọn dữ liệu riêng của user, xoá tài khoản Auth. App thêm S37 hai bước ở S34 › Tài khoản (dùng lại mẫu hộp thoại + đăng nhập lại của Story 5.3), dọn máy như đăng xuất rồi về S1, và mục "Giới thiệu & pháp lý" có link chính sách và "Rút lại đồng ý".

## Boundaries & Constraints

**Always:**
- **Command `deleteAccount`** (`functions/src/commands/delete_account.ts`, export ở `index.ts`): request đúng `{new_owners}`, là object (có thể rỗng, tối đa 100 khoá) khoá = `household_id` (UUID v7), giá trị = `member_uid` (`isMemberUid`); sai → `invalid-argument`. Trả `{}`. Không gọi `setHouseholdId` (dòng audit không có `household_id`). Thời hạn 540 giây.
  - Đọc `users/{uid}`: đã có `deleted_at` → đọc `jobs/delete_account:{uid}`; có job → trả `{}` không ghi gì (bước sau commit làm tiếp; không đòi `auth_time`); không có job → `permission-denied`. Chưa có xác ghi → `signedInRecently(auth)` (dùng lại từ `delete_household.ts`) sai → `unauthenticated` "Sign in again to continue.", không ghi gì.
  - Đọc hết trước khi ghi: collection-group `members` với `uid == uid` (chỉ document dạng `households/{hid}/members/{uid}`), với mỗi Hộ: `households/{hid}` (bỏ qua Hộ không còn hoặc đã có `deleted_at`), mọi `members/*` của Hộ mà user đang `active`, và `memberships/{membership_id}` của user.
  - Mỗi Hộ user đang `active`:
    - **Không còn Thành viên active nào khác** → xác ghi như `deleteHousehold` (`households/{hid}.deleted_at`, `household_deleted_at` trên mọi `members/*`, job `jobs/delete_household:{hid}` cùng dạng với `uid` = người gọi). Tách phần ghi này của `delete_household.ts` thành hàm dùng chung, hành vi `deleteHousehold` không đổi.
    - **Còn người khác và user là Chủ hộ** → Chủ hộ mới = `new_owners[hid]` nếu có (phải là Thành viên active khác, không `is_child`, vai trò `editor`/`viewer`; sai → `failed-precondition`, không ghi gì); không có → Người ghi (`editor`) active không `is_child` có `joined_at` sớm nhất, không có thì Thành viên active không `is_child` có `joined_at` sớm nhất (hoà thì theo uid); không ai hợp lệ → `failed-precondition`. Ghi như `transferOwnership`: người đó `role: 'owner'`, `households/{hid}.owner_uid`.
    - **Còn người khác** (Chủ hộ hay không) → `members/{uid}`: `status: 'left'`, `ended_at`, `display_name: 'Thành viên cũ'`, Chủ hộ cũ thành `role: 'editor'`; `memberships/{membership_id}` (nếu có) `status: 'left'`, `ended_at`; vùng riêng `private/{membership_id}` đưa vào job để xoá sau commit.
  - Hộ user đã rời/bị xoá trước đó mà còn sống → chỉ `display_name: 'Thành viên cũ'`.
  - Một khoá `new_owners` không phải Hộ mà user là Chủ hộ và còn người khác → `failed-precondition`, không ghi gì.
  - Ghi `users/{uid}` bằng `set` không merge `{deleted_at}` (bỏ mọi trường cài đặt), và `jobs/delete_account:{uid}` `{kind: 'delete_account', uid, household_ids (các Hộ bị xoá), private_zones (`[{household_id, membership_id}]`), status: 'running', created_at}`.
  - **Sau commit** (`afterCommit` → `runAccountDeletion(db, uid)`; job không có hoặc `done` thì thôi), thứ tự, mỗi bước làm lại được: `getAuth().revokeRefreshTokens(uid)`; `recursiveDelete` từng vùng riêng; `runHouseholdDeletion` từng Hộ; `recursiveDelete` mọi sub-collection của `users/{uid}` (giữ document xác ghi); xoá `invite_attempts/{uid}`; `getAuth().deleteUser(uid)` (`auth/user-not-found` coi là xong, ở cả hai lệnh Auth); cuối cùng job `{status: 'done', finished_at, server_updated_at}` và xoá `household_ids`, `private_zones`.
  - Không xoá `consents/*`, `audit_log`, document `users/{uid}` (chỉ còn `deleted_at`, `server_updated_at`).
- **`defineCommand`**: đọc `users/{uid}` trong transaction trước handler; có `deleted_at` → `permission-denied` cho mọi Command, trừ Command khai báo tuỳ chọn mới `allowsDeletedCaller: true` (chỉ `deleteAccount`). Test template cho cả hai nhánh.
- **Rules:** `users/{uid}/clock` và `note_suggestions` từ chối ghi khi `users/{uid}` có `deleted_at` (như `users/{uid}` đã làm); đường của Hộ đã bị chặn vì membership hết `active`. Cập nhật chú thích `users/{uid}`.
- **Domain (pure Dart):** `lib/domain/auth/account_deletion.dart`: kế hoạch xoá từ memberships active + Thành viên từng Hộ: Hộ bị xoá (chỉ còn mình), Hộ cần Chủ hộ mới (kèm ứng viên: Thành viên active khác), Hộ chỉ rời; use case `DeleteAccount(newOwners)` gọi port `AccountRepository.deleteAccount(Map<String, String> newOwners)` → `Result<void, Failure>`, và `watchAccountDeleted(uid)` → `Stream<bool>` (`users/{uid}.deleted_at` có giá trị).
- **Data:** `lib/data/firestore/firestore_account_repository.dart` (theo mẫu `FirestoreConsentRepository` + `_callMemberCommand`): `deleteAccountCommand = 'deleteAccount'`, payload `{'new_owners': {...}}`, chờ 600 giây, lỗi map bằng `deleteHouseholdFailureFromCode` (`unauthenticated` → `RecentSignInRequiredFailure`); provider override ở `bootstrap.dart`.
- **S34 (`settings_screen.dart`):** mục mới "Giới thiệu & pháp lý" (trước "Tài khoản"): "Chính sách bảo mật" (mở `privacyPolicyUrl` như `_openPolicy` của S2, lỗi → `consentPolicyUnavailable`) và "Rút lại đồng ý"; mục "Tài khoản" thêm hàng "Xoá tài khoản" (key `settings-delete-account`) dưới "Đăng xuất". Phone: Hộ › Cài đặt › Xoá tài khoản = 3 chạm; desktop ở Settings.
- **Rút lại đồng ý** (sheet, key `withdraw-consent-sheet`): công tắc Analytics và báo lỗi theo `consentStateProvider`; đổi một công tắc → `ConsentRepository.record` với lựa chọn mới và phiên bản hiện hành (một lần gọi `recordConsent`, bản ghi mới, không sửa bản cũ), bận thì khoá công tắc, lỗi → thông báo (`NetworkRequiredFailure` → `consentNetworkRequired`); thu thập tắt qua `consentCollectionProvider` sẵn có. Hàng "Rút lại đồng ý xử lý dữ liệu" → luồng xoá tài khoản với câu mở đầu "Rút lại đồng ý xử lý dữ liệu nghĩa là xoá tài khoản".
- **S37 bước 1** (hộp thoại cuộn được, key `delete-account-step-1`): dữ liệu bị xoá (tài khoản đăng nhập, cài đặt, gợi ý ghi chú, Quỹ riêng ở mọi Hộ, tên các Hộ sẽ bị xoá cùng mọi dữ liệu); dữ liệu giữ lại (Giao dịch đã ghi trong Hộ còn người khác, người ghi hiện là "Thành viên cũ"; bằng chứng đồng ý và nhật ký thao tác không chứa số tiền hay ghi chú, theo chính sách bảo mật); bản sao lưu máy chủ giữ thêm tối đa 14 ngày; không khôi phục được, muốn giữ thì xuất ra file trước. Mỗi Hộ cần Chủ hộ mới: chọn (key `delete-account-owner-{hid}`) mặc định "Tự động" kèm câu luật dự phòng. Còn thay đổi chưa đồng bộ / bị từ chối (mọi Hộ) → nêu số như S36. Nút Huỷ (tiêu điểm đầu) / "Tiếp tục". Thành viên các Hộ chưa tải → chờ (nút Tiếp tục tắt).
- **S37 bước 2** (key `delete-account-step-2`): như `DeleteHouseholdFinalDialog` (đọc `lastSignInAt`, ngưỡng `deleteHouseholdSignInLimit`, đăng nhập lại Google trước mọi `await` / mật khẩu email, `RecentSignInRequiredFailure` → chế độ đăng nhập lại, `PopScope(canPop: !busy)`); nút "Xoá tài khoản", "Bỏ thay đổi và xoá tài khoản" khi có thay đổi sẽ mất, "Đăng nhập lại và xoá". Được tách phần chung với 5.3 nếu không đổi hành vi 5.3.
- **Controller** `AccountDeletionController` (keepAlive, `lib/presentation/auth/`): gửi `DeleteAccount`; `Ok` → dọn máy không cần chờ đồng bộ (bỏ outbox), dùng lại chuỗi của `SignOutController` (push token, `signOut`, dọn outbox/nháp/cache, tải lại trang web) rồi về S1; `Err` mà `watchAccountDeleted` đã thấy xác ghi → gọi lại tối đa 2 lần rồi vẫn dọn máy và về S1; `Err` khác → về idle, S34 báo lỗi (`NetworkRequiredFailure` → "Cần mạng để xoá tài khoản." + "Thử lại"). Khi app mở mà user đang đăng nhập đã có xác ghi → gọi `deleteAccount` một lần (tiếp tục job) rồi dọn máy về S1. `HouseholdExitController` không hiện thông báo kết thúc/xoá Hộ khi việc xoá tài khoản đang chạy hoặc đã có xác ghi.
- Mọi chuỗi qua ARB `vi` + `en` (tiền tố `deleteUserAccount*` / `withdrawConsent*` / `settingsAbout*`, `@key` có mô tả, plural ICU ở `en`). Log, báo lỗi, `audit_log`, job không chứa tên, email, số tiền.
- `docs/firebase-environments.md`: mục "Deleting an account (Story 5.4)" (Command, job, Rules, test dùng Auth Emulator, "Not deployed yet").

**Never:**
- Không trigger, scheduled function, Cloud Tasks; không trạng thái "đang chờ xoá".
- Không xoá hay sửa `consents/*`, `audit_log`; không sửa bản ghi đồng ý cũ; không đổi request của `recordConsent`.
- Không tự đặt thời hạn giữ bằng chứng đồng ý (câu chữ chỉ nói "theo chính sách bảo mật"); không làm trang S8 / chính sách (Story 5.5).
- Không sửa `.github/`; không chạy test trên `dev`/`prod`; không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Xoá đủ loại Hộ | `auth_time` 1 phút trước; Hộ A chỉ có mình; Hộ B mình là Chủ hộ + editor sớm + viewer; Hộ C mình là editor; Hộ D đã rời; vùng riêng ở B, C; gợi ý ghi chú, `clock`, `invite_attempts`; user Auth có | `{}`; A hết; B: editor thành owner, `owner_uid` đổi; member của mình ở B, C `left` + "Thành viên cũ", ở D "Thành viên cũ"; vùng riêng B, C hết, của người khác còn; `users/{uid}` chỉ còn `deleted_at`+`server_updated_at`, sub-collection hết; Auth user hết; job `done`; 1 dòng audit `succeeded`; `consents` còn | — |
| Chọn Chủ hộ mới | `new_owners: {B: viewer}` | viewer thành owner | — |
| Chọn sai | `new_owners` trỏ người đã rời / `is_child` / chính mình / Hộ không phải của mình | `failed-precondition`, không đổi gì | client: `ConflictFailure` |
| Dự phòng không có editor | B chỉ còn viewer | viewer vào sớm nhất thành owner | — |
| Đăng nhập cũ | `auth_time` 6 phút trước / không có | `unauthenticated`, không đổi gì | client: `RecentSignInRequiredFailure` |
| Gián đoạn rồi gọi lại | `deleteUser` hoặc `recursiveDelete` ném lần đầu | lần 1 lỗi, xác ghi + job `running` còn; lần 2 (dù `auth_time` cũ) làm xong, job `done` | lần 1: log `command_failed` |
| Uid có xác ghi gọi Command khác | `users/{uid}.deleted_at` có | `createHousehold` v.v. → `permission-denied` | — |
| Rules sau xác ghi | client của uid đó ghi `users/{uid}`, `clock/now`, `note_suggestions`, member, sổ | đều bị từ chối | — |
| Request sai / chưa đăng nhập | thiếu/thừa khoá, khoá không phải UUID v7, >100 khoá | `invalid-argument` / `unauthenticated` | — |
| App: thay đổi chưa đồng bộ | 2 thay đổi chờ | bước 1 nêu số; bước 2 "Bỏ thay đổi và xoá tài khoản" | — |
| App: xong | Command `Ok` | dọn máy, về S1, không có thông báo Hộ kết thúc | — |
| App: mất mạng | offline | "Cần mạng để xoá tài khoản." + "Thử lại", không dọn máy | — |
| App: mở lại khi đã có xác ghi | user đăng nhập, `deleted_at` có | gọi tiếp `deleteAccount` một lần, dọn máy, về S1 | lỗi vẫn dọn |
| Rút lại Analytics | Analytics đang bật, tắt công tắc | 1 lần `recordConsent` với `analytics: false`; thu thập Analytics tắt | lỗi: công tắc về như cũ + thông báo |

</intent-contract>

## Code Map

- `functions/src/commands/delete_household.ts` -- `signedInRecently` L91, `RECENT_SIGN_IN_SECONDS`, `JOBS_COLLECTION`, `deleteHouseholdJobRef`, handler L102–137 (phần ghi xác ghi Hộ cần tách thành hàm dùng chung), `runHouseholdDeletion` L146 (dùng lại nguyên), `deleteAll` (không export).
- `functions/src/command/define_command.ts` -- `CommandDefinition` L151 (thêm `allowsDeletedCaller`), `CommandContext`, `transactionWrites`, transaction ~L275, `afterCommit`/`timeoutSeconds`; không `setHouseholdId` → audit không có `household_id` (`audit_log.ts:56`, `SAFE_ID` cho `target_ids`).
- `functions/src/commands/end_membership.ts` -- `USERS_COLLECTION`, `NOTE_SUGGESTIONS_COLLECTION`, `PRIVATE_COLLECTION`, `MEMBERSHIPS_COLLECTION`, `storedMembershipId`; `endMembership` đọc/xoá vùng riêng trong transaction — **không** dùng cho `deleteAccount` (vùng riêng có thể lớn, xoá sau commit).
- `functions/src/commands/transfer_ownership.ts` L83–85 -- cách ghi chuyển Chủ hộ. `create_household.ts` L157–166 -- dạng member (`is_child`, `joined_at`, `membership_id`); `household_access.ts` L41 (`HOUSEHOLD_ROLES`), `requireHouseholdPermission` L125. `request_checks.ts` (`UUID_V7`, `isPlainObject`, `hasExactKeys`, `isMemberUid`). `redeem_invite.ts` -- `invite_attempts/{uid}`.
- `functions/src/index.ts` L8–15 -- export.
- `functions/test/support/members.ts` -- `request(data, uid, {authTime})` L29, `seedHousehold` L63 (cần thêm tuỳ chọn `joined_at`, `is_child` mỗi Thành viên), `seedPrivateZone`, `privateZoneDocs`, `seedNoteSuggestion`, `auditRowsOf`, `assertNoNames`. `functions/test/support/emulator.ts` -- thêm `FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099'` (Auth Emulator đang chạy, cổng ở `firebase.json`). `functions/test/delete_household.test.ts` -- khung test (`minutesAgo`, `docsUnder`, mock `recursiveDelete`, mock `commandLog.write`). `functions/test/define_command.test.ts`, `support/sample_command.ts`.
- `firestore.rules` L139–147 (chú thích `users`), L189–190 (kiểm `deleted_at`), `clock` L211–224, `note_suggestions` L238–268. `test/rules/firestore.test.ts` -- `users` describe L271 (ca xác ghi L393–400), `clock` L507, `note_suggestions` L590.
- `lib/domain/household/household.dart` -- `HouseholdMembership` L60 (`role`, `isActive`), `HouseholdRole`; `household_member.dart` (`HouseholdMember`: uid, displayName, role, status — không có `joinedAt`/`isChild`, server lo dự phòng và trẻ em). `lib/domain/household/members_repository.dart` (`watchMembers(hid)` dùng được cho mọi Hộ đang active). `lib/domain/core/failure.dart`.
- `lib/data/firestore/firestore_members_repository.dart` -- `deleteHouseholdFailureFromCode` L145, `_callMemberCommand` L540 (mẫu gọi, `deleteHouseholdTimeout` L96). `lib/data/firestore/firestore_consent_repository.dart` -- mẫu repo cấp user; `command_errors.dart`. `lib/app/bootstrap.dart` ~L216 -- override provider.
- `lib/app/providers.dart` -- `householdMembershipsProvider` L142, `consentStateProvider`, `consentCollectionProvider` L384, `consentRepositoryProvider`, `linkOpenerProvider` L440, `pendingChangeCountProvider`, `syncIssuesProvider`, `pushServiceProvider`, `authServiceProvider`, `appClockProvider`, `appRestarterProvider` L718.
- `lib/presentation/auth/sign_out_controller.dart` -- `_run` L109 (chuỗi dọn máy để dùng lại, ví dụ một hàm public không chờ đồng bộ), `finish`; `sign_out_dialog.dart` (đếm thay đổi chờ + bị từ chối, `PopScope`); router giữ chỗ khi `signingOut` (`lib/app/router.dart` ~L629, L773).
- `lib/presentation/household/delete_household_flow.dart` -- mẫu hai hộp thoại, `_report` (snackbar + Thử lại), `deleteHouseholdSignInLimit`, `_droppedChanges`. `household_exit_controller.dart` -- `_onMemberships`, `_resumeDeletions` L192 (mẫu tự tiếp tục), cần bỏ qua khi xoá tài khoản.
- `lib/presentation/settings/settings_screen.dart` -- `_SettingsContent` L66 (mục Tài khoản L131–148), `_DataSection` L178 (mẫu hàng có chevron), `_SectionHeading`, `_GroupLabel`, `_SignOutRow` L432. `lib/presentation/consent/consent_screen.dart` -- `_openPolicy` L136, `_ConsentSwitch` L160. `consent_controller.dart`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- dùng lại `bookFormerMember`, `consentAnalyticsTitle/Body`, `consentErrorReportsTitle/Body`, `consentPolicyLink`, `consentPolicyUnavailable`, `consentNetworkRequired`, `deleteHouseholdReauthBody`… khi hợp nghĩa; tiền tố `account*` đã dùng cho Tài khoản tiền. `test/l10n/arb_keys_test.dart`.
- Test support: `test/support/fake_auth_service.dart` (`calls`, `lastSignIn`, `method`, `errorFor`), `fake_consent_repository.dart` (`calls`, `resultFor`), `fake_members_repository.dart`, `fake_household_repository.dart`, `fake_push_service.dart`, `fake_local_data_repository.dart`, `shell_harness.dart` (`pumpShell`). Test hiện có: `test/presentation/settings/settings_screen_test.dart`, `settings_golden_test.dart` (golden `goldens/windows/settings_compact.png`), `test/presentation/auth/sign_out_dialog_test.dart`, `test/presentation/household/household_exit_controller_test.dart`.
- `integration_test/app_test.dart` -- bước 5.3 L996–1004 (`_commandIsLoaded`, `_deleteTestHousehold` L5756, `FirestoreRest`), cuối test: đăng xuất `14/15-…` L1103–1122 rồi đăng nhập lại (L1140–1146) là bước cuối; `_tap`, `_pumpUntilFound`, `takeScreenshot`.
- `docs/firebase-environments.md` -- mục "Deleting a household (Story 5.3)" L361 (mẫu), "Consent (Story 1.6)" L201.

## Tasks & Acceptance

**Execution:**
- `functions/src/command/define_command.ts` -- `allowsDeletedCaller`, đọc `users/{uid}` trước handler -- Command khác từ chối uid đã xoá.
- `functions/src/commands/delete_household.ts` -- tách hàm ghi xác ghi Hộ + job dùng chung -- `deleteAccount` xoá Hộ chỉ có mình giống hệt.
- `functions/src/commands/delete_account.ts` (mới), `functions/src/index.ts` -- `parseDeleteAccountRequest`, `deleteAccount`, chọn Chủ hộ dự phòng (hàm thuần), `runAccountDeletion` -- Command của story.
- `functions/test/support/emulator.ts`, `functions/test/support/members.ts` -- Auth Emulator, `joined_at`/`is_child` khi seed.
- `functions/test/delete_account.test.ts` (mới) -- mọi hàng Command của Matrix (user Auth tạo bằng `getAuth().createUser`, kiểm `getUser` hết sau khi xoá), `assertNoNames` trên log/audit/job; `functions/test/define_command.test.ts` -- caller có xác ghi bị từ chối, `allowsDeletedCaller` cho qua; `delete_household.test.ts` vẫn qua.
- `firestore.rules`, `test/rules/firestore.test.ts` -- chặn `clock`, `note_suggestions` sau xác ghi; test từng đường (gồm member tự sửa sau khi `left`).
- `lib/domain/auth/account_deletion.dart`, `lib/domain/auth/account_repository.dart` (mới) -- kế hoạch xoá, `DeleteAccount`, port.
- `lib/data/firestore/firestore_account_repository.dart` (mới), `lib/app/providers.dart`, `lib/app/bootstrap.dart` -- adapter + provider.
- `lib/presentation/auth/account_deletion_controller.dart`, `lib/presentation/auth/delete_account_flow.dart` (mới), `sign_out_controller.dart`, `lib/presentation/household/household_exit_controller.dart` (+ `delete_household_flow.dart` nếu tách phần chung) -- S37, dọn máy, tiếp tục khi mở app, chặn thông báo.
- `lib/presentation/settings/settings_screen.dart`, `lib/presentation/settings/withdraw_consent_sheet.dart` (mới) -- "Giới thiệu & pháp lý", "Xoá tài khoản", sheet rút lại đồng ý.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới.
- `test/support/` -- `fake_account_repository.dart` (mới; ghi lần gọi, kết quả cấu hình, phát `accountDeleted`), cập nhật fake khác khi cần.
- Test Dart: `test/domain/auth/account_deletion_test.dart`, `test/data/firestore/firestore_account_repository_test.dart` (tên Command, payload, mapping lỗi), `test/presentation/auth/account_deletion_controller_test.dart` (Ok → dọn + S1 không thông báo; Err thường → idle; Err + xác ghi → gọi lại ≤2 lần rồi dọn; mở app có xác ghi → tiếp tục), `test/presentation/auth/delete_account_flow_test.dart` (3 chạm từ Home trên phone; bước 1 nêu Hộ bị xoá, chọn Chủ hộ, số thay đổi; bước 2 thường / đăng nhập lại Google / email sai rồi đúng; `RecentSignInRequiredFailure`; mất mạng + Thử lại; 200% chữ ở 360 px), `test/presentation/settings/withdraw_consent_sheet_test.dart` (tắt Analytics / báo lỗi gọi `record` đúng lựa chọn; lỗi trả công tắc; hàng cốt lõi mở luồng xoá), `settings_screen_test.dart`, `household_exit_controller_test.dart` (không thông báo khi xoá tài khoản). Golden Windows `settings_compact.png` cập nhật bằng `--update-goldens`.
- `integration_test/app_test.dart` -- sau bước đăng nhập lại cuối (chặn bằng `!kIsWeb && _commandIsLoaded(deleteAccountCommand)`): mở "Rút lại đồng ý" (screenshot), đóng; S34 › "Xoá tài khoản" → bước 1 (screenshot) → bước 2 (mật khẩu nếu được hỏi, screenshot) → về S1; `FirestoreRest`: `users/<uid>` có `deleted_at`.
- `docs/firebase-environments.md` -- mục mới.

**Acceptance Criteria:**
- Given Home trên phone, when chạm Hộ › Cài đặt › Xoá tài khoản, then bước 1 mở sau đúng 3 chạm, nêu dữ liệu bị xoá, dữ liệu giữ lại, sao lưu ≤ 14 ngày, Hộ nào bị xoá, và cho chọn Chủ hộ mới cho từng Hộ cần; bước 2 xác nhận lần cuối.
- Given xác nhận và đã đăng nhập trong 5 phút, when `deleteAccount` chạy xong trên Emulator, then đúng các thay đổi ở hàng "Xoá đủ loại Hộ" và máy dọn cache rồi về S1.
- Given Cài đặt › Giới thiệu & pháp lý › Rút lại đồng ý, when chọn rút lại xử lý dữ liệu cốt lõi, then vào luồng hai bước xoá tài khoản; when tắt Analytics hoặc báo lỗi, then chỉ một lần `recordConsent` được gọi và thu thập tương ứng tắt.
- Given toàn bộ thay đổi, when chạy kiểm tra như CI, then format, analyze, check_imports, test Dart đã đổi, lint/build Functions, test Functions/Rules đã đổi đều qua.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 36 findings — high 0, medium 3, low 28, false 5, maybe-false 0
- findings:
  - `[medium]` `[patch]` (Blind) Hộ đã có `deleted_at` (job `deleteHousehold` dừng giữa chừng) bị bỏ qua và không bao giờ xong, vì sau xác ghi `deleteHousehold` bị từ chối và `_resumeDeletions` thôi chạy — Vá: `deleteAccount` đưa ID các Hộ đó vào `household_ids` của job, `runHouseholdDeletion` làm nốt (không làm gì nếu job không có/`done`); test mới "a household whose deleteHousehold job stopped is finished"; docs ghi thêm.
  - `[low]` `[reject]` (Blind) Hộ chỉ còn Thành viên trẻ em chặn việc xoá tài khoản, app không lọc trẻ em — P1 không có gì đặt `is_child: true` (FR-47 là P2), nên không gặp được; sửa cần thêm trường `isChild` và nhánh UI mới.
  - `[low]` `[reject]` (Blind) Người được chọn làm Chủ hộ rời Hộ khi bước 1 đang mở làm dropdown assert — chỉ khi một Thành viên rời đúng lúc hộp thoại mở, assert chỉ ở debug; sửa cần reset trạng thái field theo danh sách.
  - `[low]` `[reject]` (Blind) `_clean` bỏ qua kết quả `signOutWithoutSync`, đăng xuất lỗi vẫn trả `Ok` — `FirebaseAuth.signOut` là thao tác cục bộ, nhánh lỗi là hợp đồng sẵn có của S36; sửa cần thêm nhánh và trạng thái.
  - `[low]` `[reject]` (Blind) Hết lượt gọi lại mà vẫn báo thành công — cùng thiết kế đã chấp nhận ở 5.3: dữ liệu đã không đọc được, lần đăng nhập sau app thấy xác ghi và gọi tiếp job.
  - `[low]` `[reject]` (Blind) Bước 2 có thể khoá tới 30 phút — chỉ khi máy chủ chạy hết 540 giây mỗi lần; như dòng đã bác ở 5.3.
  - `[low]` `[reject]` (Blind) Đọc Thành viên lỗi thì bước 1 tải mãi — Firestore offline trả cache, lỗi đọc thật hiếm; sửa cần thêm giao diện lỗi + thử lại.
  - `[low]` `[patch]` (Blind) Bản tiếng Anh hứa "Former member" trong khi máy chủ ghi chữ "Thành viên cũ" — Vá: `deleteUserAccountKeptBody` (en) nói “Thành viên cũ” (former member).
  - `[low]` `[patch]` (Blind) Test Rules không kiểm uid đã xoá vẫn đọc được `users/{uid}` (app nghe nó để tiếp tục job) — Vá: thêm test `assertSucceeds` đọc tombstone. Phần "test ghi sổ chỉ kiểm `get`" là sai: test đó có `set` danh mục.
  - `[low]` `[reject]` (Blind) Thiếu test Functions: Hộ đã xoá, Hộ bị `removed`, thiếu `memberships/{id}`, gọi đồng thời; ca "không có document user" ở `define_command` — Hộ đã xoá đã có test cùng bản vá trên; ca không có document user chạy ở mọi test Command khác; các ca còn lại không đổi hành vi.
  - `[low]` `[reject]` (Blind) Hàm/khoá trùng (`isTombstone`, `USERS_COLLECTION`, `deleteHouseholdFailureFromCode`, ARB `deleteHousehold*`) — câu chữ dùng lại đúng nghĩa ở cả hai luồng; chưa có chỗ nào lệch; tách ra là tái cấu trúc.
  - `[low]` `[reject]` (Blind) `failed-precondition`/`permission-denied` bị gửi báo lỗi — cùng cách `_callMemberCommand` sẵn có, báo lỗi chỉ mang mã.
  - `[low]` `[reject]` (Blind) `leftHouseholdIds` không hiện, fake không đóng stream, E2E chỉ Android và chỉ kiểm `deleted_at` — không gây lỗi cho người dùng; E2E chạy ở epic QA, phần máy chủ có test Emulator đầy đủ.
  - `[low]` `[patch]` (Blind) Tombstone và job giữ uid vô thời hạn mà docs không nói — Vá: `docs/firebase-environments.md` thêm mục "What stays, with no end date yet" (thời hạn chốt ở PRD Q7 / Story 5.5).
  - `[low]` `[reject]` (Edge) `signOutWithoutSync` trả `false` vẫn báo `Ok` — trùng dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Hộ thật sự bị xoá/bị loại trong lúc `deleteAccount` chạy rồi gọi lỗi không có xác ghi → không có thông báo — cần hai việc trùng nhau trong vài giây; lần mở app sau vẫn thấy membership đã hết.
  - `[low]` `[reject]` (Edge) "Thử lại" sau hơn 5 phút ra snackbar chung — như dòng đã bác ở 5.3; thông điệp nói cần đăng nhập lại, mở lại luồng là có bước đăng nhập lại.
  - `[low]` `[reject]` (Edge) Trẻ em là ứng viên Chủ hộ — trùng dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Người được chọn rời Hộ thì lựa chọn âm thầm thành "Tự động" — hiếm; máy chủ vẫn chọn theo luật dự phòng đã nêu ở bước 1.
  - `[low]` `[reject]` (Edge) `deleteUser` xong rồi cập nhật job lỗi → job `running` mãi — mọi dữ liệu đã xoá trước bước đó; job chỉ còn ID.
  - `[low]` `[reject]` (Edge) Gọi lại trong lúc `afterCommit` lần trước còn chạy — `recursiveDelete` lặp là vô hại; như dòng đã bác ở 5.3.
  - `[false]` `[reject]` (Edge) `household_id` không phải UUID v7 bị bỏ qua âm thầm — mọi Hộ do `createHousehold` tạo với ID UUID v7 đã kiểm; job do chính Command ghi.
  - `[false]` `[reject]` (Edge) Sheet rút lại đồng ý nhấp nháy vì trạng thái trung gian — `recordConsent` ghi ba bản ghi trong một transaction, listener nhận một snapshot.
  - `[false]` `[reject]` (Edge) `settings_compact.png` không được cập nhật — `settings_golden_test` chạy và qua: các hàng mới nằm dưới phần golden chụp.
  - `[medium]` `[patch]` (Verification) Không test nào phủ nhánh bỏ qua Hộ đã có `deleted_at` — cùng gốc với dòng Blind đầu; cùng bản vá và test.
  - `[low]` `[patch]` (Verification) Không test nào kiểm thu hồi refresh token — Vá: ca "Auth fails once" theo dõi `revokeRefreshTokens` (gọi thật tới Auth Emulator) và kiểm được gọi với uid.
  - `[low]` `[patch]` (Verification) `signOutWithoutSync` khi S36 đang chờ đồng bộ chưa có test — Vá: test mới trong `account_deletion_controller_test.dart`; đã kiểm test hỏng khi bỏ `_stopWaiting`.
  - `[low]` `[reject]` (Verification, khác) Đăng xuất lỗi vẫn báo thành công — trùng dòng Blind tương ứng.
  - `[medium]` `[patch]` (Verification, khác) Hộ có job xoá dừng giữa chừng bị bỏ lại — cùng gốc với dòng Blind đầu; cùng bản vá.
  - `[low]` `[patch]` (Intent) Tên "Thành viên cũ" lưu bằng tiếng Việt, bản en hứa "Former member" — trùng dòng Blind tương ứng; cùng bản vá câu chữ (AC đòi đúng chữ này trong `display_name`).
  - `[low]` `[reject]` (Intent) Chỉ còn trẻ em thì bị chặn, trái "không bị chặn xoá tài khoản" — trùng dòng Blind tương ứng (P2).
  - `[false]` `[reject]` (Intent) Không nêu thời hạn giữ cụ thể — AC nêu thời hạn là "bản sao lưu ≤ 14 ngày", đã hiện ở bước 1; thời hạn bằng chứng đồng ý còn mở (Q7), không được tự đặt.
  - `[low]` `[reject]` (Intent) Không có "Đồng bộ rồi xoá" như S36 — bước 1 nêu số thay đổi sẽ mất, nút bước 2 nói rõ "Bỏ thay đổi…", người dùng có thể Huỷ để đồng bộ trước; không bao giờ âm thầm.
  - `[low]` `[reject]` (Intent) Hoàn tất chỉ khi gọi lại, không có máy chủ tự chạy — scheduler/Cloud Tasks cần tài nguyên đám mây mới (Ask Vuong); như 5.3.
  - `[false]` `[reject]` (Intent) Một lần rút lại ghi ba bản ghi thay vì một — `consentStateOf` cho đúng cùng kết quả; bản ghi cốt lõi `true` xác nhận lại điều đúng (vẫn dùng app); một lần gọi `recordConsent` là một lần ghi nhận đồng ý mới.
  - `[low]` `[reject]` (Intent) Test app chỉ chạy với fake; lối vào desktop không có test riêng; E2E hẹp — S34 là cùng một widget trên desktop; E2E chạy ở epic QA; phía máy chủ có test Emulator.

## Design Notes

- **Kết thúc membership thay vì để `active`:** document Thành viên chuyển `left` trong cùng transaction với xác ghi, nên mọi rule của Hộ (`isActiveMember`) từ chối uid đó ngay, không cần thêm `get()` vào ngân sách lookup của sổ (`ledger_write_plan.dart`). `left` là trạng thái app đã biết, nên tên "Thành viên cũ" vẫn hiện ở Giao dịch cũ (`memberNamesProvider` đọc mọi trạng thái).
- **Vùng riêng xoá sau commit:** khác `endMembership` (xoá trong transaction), vùng riêng có thể vượt giới hạn 500 lần ghi; sau commit không ai đọc được nó (membership hết `active`), nên đó chỉ là xác ghi AD-5 rồi xoá cứng.
- **Chặn token cũ:** ID token còn hợp lệ tới 1 giờ sau khi thu hồi; Rules chặn qua xác ghi/`left`, `defineCommand` chặn mọi Command khác. `users/{uid}` giữ lại chỉ với `deleted_at` (không dữ liệu cá nhân) để làm điều đó.
- **Rút lại Analytics / báo lỗi:** `recordConsent` hiện ghi một bản ghi mới cho mỗi mục đích (cốt lõi vẫn `true`, xác nhận lại đúng sự thật) trong một lần gọi; giữ nguyên request của Command. Rút lại cốt lõi = xoá tài khoản (CR-1), không ghi `core: false`.
- **Bằng chứng đồng ý sau khi xoá:** giữ nguyên `consents/*` (AD-24 để ngoài `users/`); thời hạn còn mở (PRD Q7) — Vuong chốt trước phát hành (Story 5.5/5.6), câu chữ S37 không nêu con số.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed <các file .dart đã đổi>` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test <các file test Dart đã đổi/mới> test/l10n` -- expected: qua
- `npm --prefix functions run lint` và `npm --prefix functions run build` -- expected: không lỗi
- trong `functions/`: `node --test test/delete_account.test.ts test/define_command.test.ts test/delete_household.test.ts` (Emulator đang chạy) -- expected: qua
- trong `test/rules/`: `npx tsc --noEmit` rồi `node --test --test-concurrency=1 firestore.test.ts` -- expected: qua
- `flutter test --update-goldens <file golden đã đổi>` -- chỉ golden Windows
- `flutter test` (full), `npm --prefix functions test`, `npm --prefix test/rules test` -- deferred: script batch chạy ngay sau phiên
- `flutter test integration_test --flavor dev` (Android) -- deferred to epic QA (batch mode: chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

**Tóm tắt:** Story 5.4 — Xoá tài khoản trong app và rút lại đồng ý.
- **Máy chủ:** Command `deleteAccount` (đăng nhập trong 5 phút) trong một transaction: ghi `users/{uid}` chỉ còn `deleted_at`; kết thúc mọi membership active (`left`, `display_name: "Thành viên cũ"`, Chủ hộ cũ thành `editor`); chuyển Chủ hộ cho người được chọn hoặc theo luật dự phòng (Người ghi vào sớm nhất, không có thì Thành viên vào sớm nhất, không bao giờ trẻ em); xác ghi các Hộ chỉ có mình (dùng chung `writeHouseholdDeletion` với `deleteHousehold`); đổi tên ở các Hộ đã rời; ghi job `jobs/delete_account:{uid}`. Sau commit: thu hồi refresh token, xoá vùng riêng, xoá các Hộ (kể cả Hộ có job xoá dừng giữa chừng), xoá sub-collection của `users/{uid}` và `invite_attempts/{uid}`, xoá tài khoản Auth, job `done`. Gọi lại thì làm tiếp không cần đăng nhập lại. `defineCommand` từ chối mọi Command khác của uid có xác ghi (`allowsDeletedCaller`). Rules chặn `clock`, `note_suggestions` sau xác ghi. `consents`, `audit_log` giữ nguyên.
- **App:** S34 có mục "Giới thiệu & pháp lý" (Chính sách bảo mật, Rút lại đồng ý) và hàng "Xoá tài khoản" (3 chạm từ Home trên phone). S37 hai bước: bước 1 nêu dữ liệu bị xoá/giữ lại, sao lưu ≤ 14 ngày, các Hộ bị xoá, chọn Chủ hộ mới (mặc định "Tự động"), số thay đổi sẽ mất; bước 2 xác nhận, đăng nhập lại khi cần (hộp thoại dùng chung `RecentSignInConfirmDialog` với "Xoá Hộ"). Xong thì dọn máy như đăng xuất (không chờ đồng bộ) và về S1, không có thông báo Hộ kết thúc. App mở trên tài khoản có xác ghi thì gọi tiếp job rồi dọn máy. Sheet "Rút lại đồng ý": công tắc Analytics / báo lỗi (một lần `recordConsent`), hàng cốt lõi mở luồng xoá tài khoản.

**File thay đổi (so với baseline):**
- `functions/src/commands/delete_account.ts` (mới), `functions/src/index.ts` — Command và job xoá tài khoản.
- `functions/src/command/define_command.ts` — từ chối caller đã xoá, tuỳ chọn `allowsDeletedCaller`.
- `functions/src/commands/delete_household.ts` — tách `writeHouseholdDeletion`.
- `firestore.rules` — `notDeleted()` cho `clock`, `note_suggestions`; chú thích `users`.
- `lib/domain/auth/account_deletion.dart`, `account_repository.dart` (mới) — kế hoạch xoá, `DeleteAccount`, port.
- `lib/data/firestore/firestore_account_repository.dart` (mới), `lib/app/providers.dart`, `bootstrap.dart`, `app.dart` — adapter, `accountDeletedProvider`, nối provider.
- `lib/presentation/auth/account_deletion_controller.dart`, `delete_account_flow.dart`, `recent_sign_in_dialog.dart` (mới), `sign_out_controller.dart` (`signOutWithoutSync`) — S37 và dọn máy.
- `lib/presentation/household/household_exit_controller.dart`, `delete_household_flow.dart` — bỏ thông báo khi xoá tài khoản; bước 2 "Xoá Hộ" dùng hộp thoại chung.
- `lib/presentation/settings/settings_screen.dart`, `withdraw_consent_sheet.dart` (mới), `lib/presentation/consent/consent_screen.dart` — mục mới ở S34, sheet rút lại đồng ý, mở chính sách dùng chung.
- `lib/l10n/app_vi.arb`, `app_en.arb` — chuỗi mới.
- `docs/firebase-environments.md` — mục "Deleting an account (Story 5.4)".
- Test: `functions/test/delete_account.test.ts` (mới), `define_command.test.ts`, `support/{emulator,members,sample_command}.ts`; `test/rules/firestore.test.ts`; Dart: `test/domain/auth/account_deletion_test.dart`, `test/data/firestore/firestore_account_repository_test.dart`, `test/presentation/auth/{account_deletion_controller,delete_account_flow}_test.dart`, `test/presentation/settings/{withdraw_consent_sheet,settings_screen}_test.dart`, `household_exit_controller_test.dart`, fake trong `test/support/`; golden Windows `sign_out_dialog_compact.png` (S34 phía sau hộp thoại đổi); `integration_test/app_test.dart` (bước rút lại đồng ý + xoá tài khoản cuối cùng, Android).

**Review:** 36 phát hiện (high 0, medium 3, low 28, false 5, maybe-false 0).
- Đã vá (6 mục): Hộ có job `deleteHousehold` dừng giữa chừng bị bỏ lại (medium, 3 dòng cùng gốc: đưa vào `household_ids` của job + test); câu chữ en "Former member"; test Rules đọc tombstone; docs về dữ liệu giữ lại không thời hạn; test thu hồi refresh token; test `signOutWithoutSync` khi S36 đang chờ đồng bộ.
- Hoãn: không có.
- Bác: 25 low và 5 false, lý do từng dòng ở Review Triage Log (trẻ em — P2; dropdown khi Thành viên rời; đăng xuất lỗi; hết lượt gọi lại / khoá lâu / "Thử lại" sau 5 phút / không scheduler — như 5.3; lỗi đọc Thành viên; test Functions thêm; trùng hàm/khoá; báo lỗi mã dự kiến; mã chết và E2E hẹp; ba bản ghi đồng ý; thời hạn giữ; "Đồng bộ rồi xoá").

**Khuyến nghị review tiếp:** `false` — đã vá high 0, medium 1 (một nhóm), low 5.

**Kiểm tra đã chạy (batch mode, sau bản vá):**
- `dart format --set-exit-if-changed` trên 28 file Dart đã đổi — 0 đổi; `flutter analyze` — No issues found; `dart run tool/check_imports.dart` — OK.
- `flutter test test/domain/auth test/data/firestore/firestore_account_repository_test.dart test/presentation/auth test/presentation/settings test/presentation/household test/presentation/consent test/l10n` — 510 test qua.
- `npm --prefix functions run lint`, `build` — không lỗi; trên Emulator đang chạy (Firestore + Auth): `node --test test/delete_account.test.ts test/define_command.test.ts test/delete_household.test.ts` — 85/85 qua; `test/rules`: `npx tsc --noEmit` sạch, `firestore.test.ts` — 208/208 qua.
- Golden Windows: chỉ `sign_out_dialog_compact.png` đổi; `settings_compact.png` không đổi.
- Không chạy (batch mode): full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script chạy ngay sau phiên); automation test Android/web (bước mới chỉ qua `flutter analyze`, hoãn tới epic QA); golden Linux (`sign_out_dialog_compact.png` bản Linux sẽ cần tạo lại ở epic QA).

**Rủi ro còn lại:**
- **Cần Vuong quyết trước phát hành (không chặn story này):** thời hạn giữ bằng chứng đồng ý, `audit_log`, tombstone `users/{uid}` và job sau khi xoá tài khoản (PRD Q7) — chốt với người có chuyên môn pháp lý, ghi vào trang chính sách (Story 5.5).
- Không có bộ quét job kẹt (cần Cloud Scheduler — Ask Vuong): job chỉ tiếp tục khi người dùng đăng nhập lại; app tự gọi tiếp khi thấy xác ghi.
- Tên "Thành viên cũ" lưu bằng tiếng Việt trong `display_name` (đúng AC/AD-23), nên giao diện tiếng Anh cũng hiện chữ này.
- Phần Auth (thu hồi token, xoá user) chỉ được kiểm trên Auth Emulator; luồng tự tiếp tục khi mở app và máy thứ hai chỉ kiểm với fake; Command/Rules chưa deploy lên `dev`/`prod`.
