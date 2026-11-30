---
title: 'Story 2.7: Xoá Thành viên và rời Hộ'
type: 'feature'
created: '2026-11-30'
baseline_revision: '4f1d53d0ce0b0f4fabc8a077524900be4b8ed432'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Hai Command mới `removeMember` và `leaveHousehold` chưa được deploy lên `dev`; trên `dev`, xoá Thành viên ở S22 và "Rời Hộ" ở S21 báo lỗi cho tới khi deploy.
    evidence: |-
      CD khi merge chỉ đưa bản web lên `dev`, không deploy `functions` (như Story 2.4 và 2.6). Cần `firebase deploy --only functions --project dev`; phiên tự động không deploy.
    location: >-
      functions/src/index.ts
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Chủ hộ chưa xoá được Thành viên, Thành viên chưa tự rời được Hộ: chưa có Command `removeMember`, `leaveHousehold`, chưa có nút ở S21/S22. Khi membership kết thúc trong lúc app đang mở ở máy khác, app hiện lặng lẽ chuyển sang Hộ khác (hoặc S3) mà không báo và không dọn dữ liệu Hộ đó khỏi máy (AD-15).

**Approach:**
- Hai Command viết bằng `defineCommand`. Mỗi Command, trong một giao dịch: đặt `status`, kết thúc `memberships/{membership_id}` và xoá hẳn vùng `private/{membership_id}`.
- S22 thêm "Xoá khỏi Hộ". Cuối S21 thêm "Rời Hộ" theo Vai trò: người không phải Chủ hộ thì rời; Chủ hộ còn người khác thì phải chọn Chủ hộ mới trước; Hộ chỉ còn một người thì không có nút.
- Một controller cấp app nhận ra membership vừa kết thúc. Nó hiện màn "Bạn không còn trong Hộ <tên>", hoặc đi thẳng tới bước dọn nếu chính máy này vừa rời. Bước dọn chờ số thay đổi chờ đồng bộ về 0, rồi khởi động lại app: bỏ toàn bộ provider, `terminate` + `clearPersistence`, rồi dựng lại (web: tải lại trang).

## Boundaries & Constraints

**Always:**
- `removeMember`, request đúng `{household_id, member_uid}` (kiểm như `changeRole`: UUID v7 chữ thường, `isMemberUid`; sai hay thừa khoá → `invalid-argument`, thông điệp cố định):
  - Người gọi cần `manage_members` (`requireHouseholdPermission`), nếu không → `permission-denied`. Đích là người gọi → `failed-precondition`. Đích không có hoặc không `active` → `not-found`. Đích là `owner` → `failed-precondition`.
  - Ghi `members/{member_uid}`: `status: 'removed'`, `ended_at` (giờ máy chủ). Không đổi `role`, `display_name`, `membership_id`. Không xoá document.
  - `setHouseholdId`, trả `{}`.
- `leaveHousehold`, request đúng `{household_id}`:
  - Người gọi phải là Thành viên `active` (`requireHouseholdPermission` với `read_book`), nếu không → `permission-denied`.
  - Người gọi là `owner` → `failed-precondition`, dù Hộ còn người khác hay không (Chủ hộ chuyển quyền trước; Chủ hộ một mình thì xoá Hộ ở Epic 5).
  - Ghi `members/{uid}`: `status: 'left'`, `ended_at`. Trả `{}`.
- Cả hai Command kết thúc membership bằng một helper chung (`functions/src/commands/end_membership.ts`), trong cùng giao dịch, mọi lần đọc trước lần ghi đầu tiên:
  - `memberships/{membership_id}` có thì cập nhật `status` (`removed`/`left`) và `ended_at`; không có thì bỏ qua.
  - Đọc mọi document của `private/{membership_id}/{c}` với `c` trong `PRIVATE_ZONE_COLLECTIONS` (`accounts`, `transactions`, `transfer_sides`, `attachments`, `history`, `recurring_rules`, `templates`, theo Đường dẫn Firestore của spine), xoá từng document, rồi xoá `private/{membership_id}`. Không đụng vùng riêng của membership khác.
  - Audit row và log chỉ có ID (`defineCommand` lo). `cannotChangeMember`/`memberNotFound` chuyển sang `functions/src/commands/member_checks.ts`; `change_role.ts` và `transfer_ownership.ts` import từ đó.
- Hai Command được export ở `functions/src/index.ts`. Vào lại Hộ bằng Lời mời mới (`redeemInvite`, không đổi) tạo `membership_id` mới; vùng riêng cũ đã mất nên không quay lại.
- `HouseholdMembersRepository` thêm `removeMember({householdId, memberUid})` và `leaveHousehold(householdId)`, đều trả `Future<Result<void, Failure>>` và không throw. Ánh xạ lỗi và báo lỗi như `changeRole` (`memberCommandFailureFromCode`, `MemberCommandFailedError(command, code)`, không báo lỗi mạng). Use case `RemoveMember`, `LeaveHousehold` gọi thẳng repository.
- `FirestoreHouseholdRepository.watchHousehold` không báo `permission-denied` cho `reporter` nữa (chuyện bình thường khi membership kết thúc), nhưng vẫn đẩy lỗi vào stream.
- Hàm thuần ở `domain/household/`:
  - `endedHouseholdIdsOf(previous, next)`: ID các Hộ có membership `active` ở `previous` và có mặt nhưng không `active` ở `next`. Một trong hai là `null` → rỗng.
  - `leaveOptionOf(role, activeMemberCount)`: `owner` và còn người khác → `transferFirst`; `owner` một mình → `none`; còn lại → `leave`.
- S22: "Xoá khỏi Hộ" (`OutlinedButton`, chữ và icon màu `destructiveForeground` = `error`) dưới "Chuyển quyền Chủ hộ", chỉ hiện khi `canManageMember`.
  - Bấm → `ConfirmDialog` (tự đóng khi mất quyền, như 2.6): tiêu đề "Xoá {name} khỏi Hộ?"; thân nêu rằng người đó không còn xem hay ghi được sổ, Giao dịch đã ghi vẫn ở lại kèm tên người ghi, Quỹ riêng của họ bị xoá hẳn và không ai khôi phục được; nút "Xoá khỏi Hộ".
  - Đang gửi: mọi nút tắt, có vòng quay (`MemberActionController.removeMember`).
  - Thành công: snackbar "Đã xoá {name} khỏi Hộ", về S21.
  - Lỗi mạng: snackbar "Cần mạng để xoá Thành viên" kèm "Thử lại". Lỗi khác: `failureMessage`.
- S21, cuối màn: mục "Rời Hộ" theo `leaveOptionOf(role của mình, số Thành viên active)`; chỉ hiện khi danh sách đã tải.
  - `leave`: nút "Rời Hộ" (màu `error`) → `ConfirmDialog`:
    - tiêu đề "Rời Hộ {household}?";
    - thân: bạn không còn xem hay ghi được sổ của Hộ; Giao dịch bạn đã ghi vẫn ở lại; Quỹ riêng của bạn trong Hộ này bị **xoá hẳn**, không ai xem hay khôi phục được, kể cả bạn; muốn giữ thì xuất file trước khi rời;
    - nút "Rời Hộ" → `HouseholdExitController.leave`. Đang gửi: nút tắt, có vòng quay. Lỗi mạng: snackbar "Cần mạng để rời Hộ" + "Thử lại". Lỗi khác: `failureMessage`.
  - `transferFirst`: nút "Rời Hộ" mở bottom sheet "Chọn Chủ hộ mới". Sheet có câu "Bạn là Chủ hộ: chuyển quyền Chủ hộ cho một Thành viên khác trước, rồi mới rời Hộ được." và các Thành viên khác (`TwoLineRow`). Bấm một người → đóng sheet, mở S22 của họ.
  - `none`: không có gì.
- `HouseholdExitController` (`@Riverpod(keepAlive: true)`, presentation/household). State `HouseholdExitState{phase, householdName?}`, phase `idle | leaving | notice | cleaning`:
  - Nghe `householdMembershipsProvider` (`previous.value`, `next.value`) qua `endedHouseholdIdsOf`. Nhớ tên Hộ theo id từ mọi giá trị khác `null` của `currentHouseholdProvider`.
  - Hộ vừa kết thúc mà chính máy này đang rời (đã gọi `leave`) → bỏ qua. Hộ khác, khi `idle` → `notice` kèm tên đã nhớ (`null` nếu chưa biết). Khi đang `notice`/`cleaning` → không đổi gì (một lần dọn xoá cả cache).
  - `acknowledge()` (từ `notice`) và `leave` thành công → `cleaning`: chờ `pendingChangeCountProvider` bằng 0 (không giới hạn thời gian), rồi gọi `appRestarterProvider` với hàm `whileStopped` = `localDataRepository.clear` (đọc sẵn trước khi container bị huỷ).
  - `leave(householdId)`: đang bận → `null`; ngược lại `leaving` → `LeaveHousehold`. `Ok` → `cleaning` (không hiện `notice`). `Err` → `idle`, trả lỗi cho S21.
- `HouseholdExitGate` (presentation/household), đặt trong `app.dart` `builder` ở giữa: `RoleChangeSnackbar(UpdateRequiredGate(HouseholdExitGate(child)))`. Nó hiện màn thay cho [child]:
  - `notice`: `Scaffold`, căn giữa, rộng tối đa `mediumMaxContentWidth`. Tiêu đề `headline-sm` "Bạn không còn trong Hộ {household}" (chưa biết tên: "Bạn không còn trong một Hộ"). Thân: "Chủ hộ đã xoá bạn khỏi Hộ này, hoặc bạn đã rời Hộ trên máy khác. Dữ liệu của Hộ này sẽ được xoá khỏi máy." Nút `FilledButton` "Đã hiểu" → `acknowledge`.
  - `cleaning`: vòng quay + "Đang xoá dữ liệu Hộ khỏi máy…"; khi số chờ > 0 thêm dòng `pendingSyncCount`.
  - `idle`/`leaving`: [child].
- `AppRestartScope` (`lib/app/app_restart_scope.dart`) bọc `ProviderScope(overrides)` trong `bootstrap.dart` và trong `integration_test/app_test.dart`. Nó override `appRestarterProvider`; mặc định (không có scope) provider này chỉ chạy `whileStopped`. Khởi động lại theo thứ tự:
  1. Bỏ `ProviderScope` (mọi provider, mọi listener đóng), chỉ vẽ một nền trơn.
  2. Chờ một frame, rồi `await whileStopped()`.
  3. Web: `reloadPage()`. Nền khác: dựng `ProviderScope` mới (key mới, cùng overrides).
  - `isWeb` và hàm tải lại là tham số, để test được.
- Chuỗi chỉ qua ARB `vi` + `en`, bản vi có `@description`. Domain thuần Dart. Chỉ `data/` gọi Firebase. Không log hay báo lỗi kèm tên.

**Never:**
- Không đổi luật nào trong `firestore.rules` (chỉ sửa comment thêm `ended_at`): `isActiveMember` đã từ chối membership kết thúc; vùng `private/` chưa có rule (mặc định từ chối, Epic 6 mở).
- Không xoá Hộ, không xoá tài khoản (Epic 5). Không làm "Xuất ra file" hay "Bỏ" thay đổi chưa đồng bộ (Epic 3/5; ở epic này số chờ luôn 0). Không cảnh báo Gói (P3). Không xoá file Storage của vùng riêng (chưa có ảnh đính kèm).
- Không cho client tự ghi `status`. Không thêm trigger. Không dùng `listCollections`/`recursiveDelete` ngoài giao dịch.
- Không deploy, không chạy test trên `dev`/`prod`, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Xoá Thành viên | Chủ hộ ở S22 của Lan, xác nhận | `members/lan.status = removed`, `ended_at`; `memberships/{m}.status = removed`; vùng riêng của `m` mất; `display_name` còn; audit `succeeded`; snackbar "Đã xoá Lan khỏi Hộ", về S21, Lan không còn trong danh sách | — |
| Rời Hộ | Người ghi/Người xem ở S21, xác nhận | `status = left`; vùng riêng mất; máy này hiện "Đang xoá dữ liệu Hộ khỏi máy…", rồi app dựng lại ở Hộ khác hoặc S3, không hiện màn "không còn trong Hộ" | — |
| Chủ hộ còn người khác | Chủ hộ bấm "Rời Hộ" | sheet "Chọn Chủ hộ mới"; chọn Lan → S22 của Lan | — |
| Chủ hộ một mình | Hộ chỉ còn Chủ hộ | không có "Rời Hộ" | — |
| Chủ hộ gọi `leaveHousehold` | client bị can thiệp | `failed-precondition`, không ghi gì ngoài audit `failed` | — |
| Bị xoá khi đang mở | máy Lan đang mở Hộ, server đổi `removed` | màn "Bạn không còn trong Hộ Nhà Minh"; "Đã hiểu" → dọn cache → dựng lại ở Hộ khác hoặc S3 | — |
| Còn thay đổi chờ | số chờ = 2 lúc dọn | màn dọn hiện "2 thay đổi chờ đồng bộ", chỉ dọn khi về 0 | — |
| Đổi Hộ, đăng xuất, lần tải đầu | membership không đổi từ `active` sang kết thúc | không có màn nào | — |
| Offline | Command lỗi mạng | snackbar "Cần mạng để …" + "Thử lại" | "Thử lại" gửi lại |
| Không phải Chủ hộ gọi `removeMember` | Người ghi, Người xem, người ngoài, Hộ đã xoá | `permission-denied` | — |
| Đích lạ / mình / Chủ hộ | uid không có, `left`, `removed` / `member_uid == uid` / đích `owner` | `not-found` / `failed-precondition` / `failed-precondition` | — |
| Xoá và rời cùng lúc | `removeMember(X)` và X `leaveHousehold` song song | đúng một thành công; `status` là `removed` hoặc `left`; cái kia `not-found`/`permission-denied` | — |
| Vào lại | X bị xoá rồi dùng Lời mời mới | `membership_id` mới, `display_name` giữ, vùng riêng cũ không còn | — |

</intent-contract>

## Code Map

- `functions/src/commands/change_role.ts` (:58-66 `cannotChangeMember`, `memberNotFound`; :70-96 khuôn handler), `transfer_ownership.ts` -- khuôn parse/handler; chuyển hai hàm lỗi sang `member_checks.ts`.
- `functions/src/command/define_command.ts` -- `CommandWrites.query` (đọc trong giao dịch, khoá document), `delete` (không thêm `server_updated_at`), `update`. Mọi đọc trước ghi.
- `functions/src/command/household_access.ts` -- `requireHouseholdPermission` trả `{role, writeLocked, membershipId}` của người gọi (dùng `membershipId` cho `leaveHousehold`).
- `functions/src/commands/request_checks.ts` -- `UUID_V7`, `isPlainObject`, `hasExactKeys`, `isMemberUid`.
- `functions/src/commands/redeem_invite.ts` (:224-245) -- vào lại: `set` toàn bộ `members/{uid}` với `membership_id` mới, giữ `display_name`; không đổi.
- `functions/test/support/members.ts` -- `seedHousehold` (thêm `memberships/{m}` cho mỗi Thành viên và trả `membershipIds`), `request`, `memberOf`, `memberVersion`, `auditRowsOf`, `assertNoNames`. Thêm `seedPrivateZone(hid, membershipId)` (document gốc + một document trong `accounts`, `transactions`, `transfer_sides`) và `privateZoneDocs(hid, membershipId)`.
- `functions/test/transfer_ownership.test.ts` (:62-90 `assertRefused` nhận thunk; ca song song bằng `Promise.allSettled`), `functions/test/redeem_invite.test.ts` (:85-117 `seedInvite`) -- khuôn test.
- `test/rules/firestore.test.ts` (:576 members, :709 collection group, :737 memberships), `test/rules/roles.ts` -- khuôn seed với `withSecurityRulesDisabled`.
- `lib/domain/household/members_repository.dart`, `member_role_use_cases.dart` -- interface và khuôn use case. Thêm `lib/domain/household/member_exit.dart` (`RemoveMember`, `LeaveHousehold`, `LeaveOption`, `leaveOptionOf`, `endedHouseholdIdsOf`).
- `lib/domain/household/household.dart` (:32 `MemberStatus`, :59 `HouseholdMembership.isActive`).
- `lib/data/firestore/firestore_members_repository.dart` -- `_callMemberCommand`, `memberCommandFailureFromCode`, hằng tên Command, `MemberCommandFailedError` (doc nêu thêm hai Command). Thêm `removeMemberCommand`, `leaveHouseholdCommand`, `removeMemberPayload`, `leaveHouseholdPayload`.
- `lib/data/firestore/firestore_household_repository.dart` (:428-459 `watchHousehold`, `handleError` → bỏ báo `permission-denied`, như `_watch` ở members repository).
- `lib/app/providers.dart` -- `householdMembershipsProvider` (:107), `currentHouseholdProvider` (:237), `pendingChangeCountProvider` (:479), `localDataRepositoryProvider`, `pageReloaderProvider` (:501). Thêm `appRestarterProvider` (typedef `AppRestarter = Future<void> Function(Future<void> Function() whileStopped)`).
- `lib/app/bootstrap.dart` (:124-150) -- bọc `ProviderScope` bằng `AppRestartScope`. `lib/app/page_reload.dart` -- `reloadPage`.
- `lib/presentation/auth/sign_out_controller.dart` (:70-82) -- khuôn chờ số chờ đồng bộ về 0 bằng `ref.listen`.
- `lib/presentation/household/role_change_snackbar.dart`, `lib/presentation/update/update_required_gate.dart` -- khuôn widget cấp app; `lib/app/app.dart` (:87-93) `builder`.
- `lib/presentation/household/members_providers.dart` -- `householdMembersProvider`, `managedHouseholdIdProvider`, `activeMemberProvider`, `canManageMemberProvider`, `MemberActionController._run` (thêm `removeMember()`); thêm provider use case `removeMember`, `leaveHousehold`.
- `lib/presentation/household/member_detail_screen.dart` -- `_sendChangeRole`/`_sendTransfer` (khuôn gửi + snackbar + "Thử lại"), `_MemberActionDialog`, `_confirm`. Về S21: `context.go(AppRoutes.householdMembers)`.
- `lib/presentation/household/members_screen.dart` -- `MembersScreenBody` (:89-151; doc :72-88 bỏ câu "Rời Hộ… later story"), `TwoLineRow`, `MembersSectionHeading`, `memberLabel`, `showInviteSheet` (:449, khuôn `showAppModalBottomSheet`), `_InviteRow._revoke` (khuôn snackbar theo `messenger.context`).
- `lib/presentation/household/household_identity.dart` -- `shownHouseholdOf`, `roleLabel`.
- `lib/presentation/common/confirm_dialog.dart`, `failure_message.dart`; theme `context.appColors.error`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- dùng lại `commonCancel`, `authTryAgain`, `pendingSyncCount`, `membersUnnamed`. Thêm: `memberRemoveAction`, `memberRemoveTitle(name)`, `memberRemoveBody(name)`, `memberRemoved(name)`, `memberRemoveNetworkRequired`, `leaveHouseholdAction`, `leaveHouseholdTitle(household)`, `leaveHouseholdBody`, `leaveHouseholdNetworkRequired`, `leaveOwnerTitle`, `leaveOwnerBody`, `householdExitTitle(household)`, `householdExitTitleUnnamed`, `householdExitBody`, `householdExitConfirm`, `householdExitCleaning`.
- Test support: `test/support/fake_members_repository.dart` (thêm hai phương thức: ghi lời gọi, kết quả cài sẵn, khi `Ok` thì phát lại danh sách đã đổi trạng thái), `fake_household_repository.dart` (`statuses[hid]` + `emit` để kết thúc membership; `watchHousehold` vẫn trả Hộ, override bằng `householdAnswers`), `fake_local_data_repository.dart` (`clears`, `log`, `hold`), `shell_harness.dart` (:93-96 override pending/local data).
- `integration_test/app_test.dart` -- `ProviderScope` (:161-208); `_joinWithInviteLink` cuối (:1503-1514, gọi `_changeRoleAndTransfer`); `_setRole` (:1109, khuôn PATCH REST), `_readDocument` (:1702), `_commandIsLoaded` (:920), `_pumpUntilFound`, `_tap`, `takeScreenshot`; `_switchHouseholds` (:1636). Người được mời là Người ghi của "Nhà E2E" và Chủ hộ của "Nhà E2E 2".
- `docs/firebase-environments.md` (:306-324) -- thêm mục sau "Changing roles (Story 2.6)".

## Tasks & Acceptance

**Execution:**
- `functions/src/commands/member_checks.ts` (mới), `end_membership.ts` (mới), `remove_member.ts`, `leave_household.ts` -- như Always; comment đầu file theo khuôn `change_role.ts`. Sửa import ở `change_role.ts`, `transfer_ownership.ts`. Export ở `index.ts`.
- `functions/test/remove_member.test.ts`, `leave_household.test.ts` (Emulator) -- mỗi dòng I/O phía máy chủ:
  - thành công: trường ghi đúng, `server_updated_at`, membership kết thúc, vùng riêng của đích mất còn vùng riêng người khác còn, `display_name` còn, audit `succeeded` có `household_id` và không có tên;
  - người gọi Người ghi/Người xem/không phải Thành viên/Hộ đã xoá; đích lạ, `left`, `removed`, chính mình, `owner`; Chủ hộ `leaveHousehold` (một mình và còn người khác); Người ghi tạm khoá và Người xem rời được;
  - dữ liệu sai (thiếu/thừa khoá, uid rỗng/có `/`/dài 129, `household_id` không phải UUID v7); chưa đăng nhập;
  - xoá và rời song song; chủ cũ rời được sau `transferOwnership`; vào lại bằng Lời mời mới có `membership_id` mới và không có vùng riêng cũ.
- `test/rules/firestore.test.ts` -- `describe('a membership that ended (Story 2.7)')`. Seed Hộ có Chủ hộ và X `active` (đọc được), rồi đổi X sang `removed`, rồi `left`:
  - X bị từ chối: `get` Hộ, `list` members, `get` settings, `list` categories, `get` `memberships` cũ của mình, `update` `display_name`, `get` `private/{m}`;
  - X vẫn đọc được document của mình qua collection group;
  - Chủ hộ vẫn `get` được `members/X` (tên Người tạo).
- `lib/domain/household/members_repository.dart`, `member_exit.dart` -- như Always.
- `lib/data/firestore/firestore_members_repository.dart`, `firestore_household_repository.dart` -- như Always.
- `lib/app/app_restart_scope.dart` (mới), `providers.dart`, `bootstrap.dart`, `app.dart` -- như Always.
- `lib/presentation/household/household_exit_controller.dart`, `household_exit_gate.dart` (mới), `members_providers.dart`, `members_screen.dart`, `member_detail_screen.dart` -- như Always.
- ARB `vi`/`en` -- chuỗi mới. Chạy `flutter pub get` (sinh `lib/l10n/gen/`), rồi `dart run build_runner build`.
- Unit test:
  - `test/domain/household/member_exit_test.dart`: `endedHouseholdIdsOf` (active→left/removed, đổi Hộ, `null`, mới thêm, vẫn active), `leaveOptionOf` mọi Vai trò, use case;
  - adapter: payload, ánh xạ từng mã lỗi, web offline, chỉ báo mã, không báo lỗi mạng; `watchHousehold` không báo `permission-denied` nhưng vẫn đẩy lỗi;
  - `test/presentation/household/household_exit_controller_test.dart` (ProviderContainer, fake restarter): như các dòng I/O phía app, kể cả `leave` thất bại → `idle` và tên chưa biết → `null`;
  - `test/app/app_restart_scope_test.dart`: provider cũ bị dispose trước khi `whileStopped` chạy, state mới ở container mới, web gọi hàm tải lại thay vì dựng lại.
- Widget test:
  - `member_detail_screen_test.dart`: xoá (hộp thoại, huỷ, thành công về S21 + snackbar, offline + "Thử lại", lỗi khác, nút ẩn với Người xem/Chủ hộ đích);
  - `members_screen_test.dart`: `leave` (hộp thoại có câu xoá hẳn và xuất file, huỷ, đang gửi, offline + "Thử lại"), `transferFirst` (sheet → S22), `none`;
  - `test/presentation/household/household_exit_gate_test.dart`: màn `notice` có tên/không tên, "Đã hiểu" → màn dọn, dòng số chờ; 360 px + chữ 200% không tràn; vi/en; golden `household_exit_notice_compact` (sáng, vi) cho windows + linux.
- Golden có sẵn đổi vì nút mới (`members_compact`, `member_detail_owner_compact`): cập nhật bằng `--update-goldens` cho windows + linux (linux sinh trong container Linux với Flutter 3.50.1).
- `integration_test/app_test.dart` -- bọc `ProviderScope` bằng `AppRestartScope`. Thêm `_setStatus(hid, uid, status)` (PATCH REST như `_setRole`). Cuối `_joinWithInviteLink`, sau `_changeRoleAndTransfer`, khi `_commandIsLoaded(removeMemberCommand)` và `leaveHouseholdCommand` (CI web bỏ qua) thì chạy `_removeAndLeave`:
  1. Chủ hộ: S22 của người mới → "Xoá khỏi Hộ" → hộp thoại (ảnh `09l-remove-member`) → xác nhận → về S21, hàng mất; REST: `members` và `memberships` là `removed`.
  2. `_setStatus(active)`; người mới đăng nhập, mở "Nhà E2E" (S9 nếu cần) → S21 → "Rời Hộ" → hộp thoại (ảnh `09m-leave-household`) → xác nhận → Home của "Nhà E2E 2" (ảnh `09n-left`); REST: `left`.
  3. `_setStatus(active)`, mở "Nhà E2E", rồi `_setStatus(removed)` → màn "Bạn không còn trong Hộ Nhà E2E" (ảnh `09o-no-longer-member`) → "Đã hiểu" → Home của "Nhà E2E 2".
  4. Chủ hộ đăng nhập lại, về S21 cho phần còn lại của luồng.
- `docs/firebase-environments.md` -- mục "Removing members and leaving (Story 2.7)": hai Command, deploy `--only functions`, chưa deploy, Android E2E cần cả hai Command.

**Acceptance Criteria:**
- Given Chủ hộ ở S22 của một Thành viên, when chọn "Xoá khỏi Hộ" và xác nhận, then Emulator có `members/{uid}.status == 'removed'` với `display_name` giữ nguyên, `memberships/{m}.status == 'removed'`, không còn document nào dưới `private/{m}`, và một dòng `audit_log` `removeMember` `succeeded`.
- Given Thành viên không phải Chủ hộ ở cuối S21, when chọn "Rời Hộ", then hộp thoại nói Quỹ riêng sẽ bị xoá hẳn, không ai xem hay khôi phục được kể cả mình, và nhắc xuất file trước; xác nhận thì `leaveHousehold` đặt `status = left` như `removeMember`, và app chuyển sang Hộ khác hoặc S3.
- Given Chủ hộ của Hộ còn Thành viên khác, when chọn "Rời Hộ", then app chỉ dẫn tới chọn Chủ hộ mới (S22 › "Chuyển quyền Chủ hộ"), và `leaveHousehold` của Chủ hộ bị máy chủ từ chối; Hộ chỉ còn một người thì không có "Rời Hộ".
- Given một người đang mở app khi membership của họ kết thúc ở máy khác, when snapshot từ máy chủ tới, then hiện "Bạn không còn trong Hộ <tên>"; bấm "Đã hiểu" thì cache Firestore bị dọn (`terminate` + `clearPersistence`) sau khi số chờ đồng bộ bằng 0, và app dựng lại ở Hộ khác hoặc S3.
- Given membership đã kết thúc, when người cũ đọc hoặc ghi dữ liệu Hộ, then Rules từ chối (có test Emulator); chỉ document `members` của chính họ còn đọc được.
- Given automation test Android trên Emulator, when chạy `_removeAndLeave`, then có ảnh `09l-remove-member`, `09m-leave-household`, `09n-left`, `09o-no-longer-member`, dữ liệu máy chủ đúng, và phần còn lại của luồng vẫn pass.

## Spec Change Log

## Review Triage Log

### 2026-11-30 — Review pass
- verdicts: 42 findings — high 0, medium 2, low 26, false 14, maybe-false 0
- findings:
  - `[low]` `[patch]` (Blind) "Thử lại" sau khi rời S21 dùng `WidgetRef` đã huỷ nên ném `StateError`. Đã vá: đọc notifier (keepAlive) một lần trước `await` và dùng nó cho lần gửi lại; thêm widget test.
  - `[false]` `[reject]` (Blind) Màn dọn treo khi số chờ đang tải hoặc lỗi. `PendingChangesRepository.watchCount` không bao giờ lỗi (hợp đồng), và bản bộ nhớ trả 0 ngay. Chờ không giới hạn khi còn thay đổi thật là chủ ý (AD-15, như S36).
  - `[low]` `[reject]` (Blind) Tải lại trang hoặc tắt app khi đang ở màn thông báo thì bỏ qua bước dọn. Cùng giới hạn đã ghi ở Design Notes: dữ liệu không hiện ở đâu, và bị dọn khi đăng xuất. Sửa phải lưu cờ xuống đĩa.
  - `[low]` `[reject]` (Blind) Hộ không phải Hộ đang xem thì màn không có tên; nhiều Hộ cùng kết thúc chỉ nêu một tên; Hộ khác kết thúc lúc rời thành công thì không báo. Spec chọn câu "trong một Hộ", một lần dọn xoá cả cache, và hiếm gặp. Sửa phải nghe thêm mọi Hộ.
  - `[low]` `[reject]` (Blind) `watchHousehold` bỏ báo mọi `permission-denied`, nên che lỗi Rules thật. Spec yêu cầu điều này; `watchMembers` đã làm vậy từ 2.3. Chỉ báo khi membership còn `active` thì repository phải biết trạng thái membership.
  - `[low]` `[reject]` (Blind) Danh sách collection vùng riêng cố định, không có collection con lồng, không giới hạn kích thước. Theo đúng Đường dẫn Firestore của spine (phẳng). Ở P1 không client nào ghi được vùng riêng (mặc định từ chối). Kích thước thuộc Epic 6 (Design Notes).
  - `[low]` `[patch]` (Blind) Audit row liệt kê mọi ID bị xoá, và doc `CommandWrites.delete` còn nói luôn có xác ghi trước. Đã vá doc comment (nêu ngoại lệ vùng riêng). ID chỉ là UUID trong `audit_log` chỉ máy chủ đọc; giới hạn kích thước thuộc Epic 6.
  - `[low]` `[reject]` (Blind) Các bước AD-15 khác (widget, nhắc cục bộ, token push, file Storage) chưa làm. Widget, nhắc, ảnh đính kèm chưa có. Token push là theo máy, không theo Hộ, và người dùng vẫn đăng nhập ở Hộ khác. Story thêm từng tính năng sẽ làm bước dọn của nó.
  - `[low]` `[reject]` (Blind) Hộp thoại rời ở S21 không tự đóng khi Vai trò đổi; lỗi `failed-precondition` hiện câu "Dữ liệu vừa được thay đổi ở nơi khác". Phải nhận quyền Chủ hộ đúng lúc đang mở hộp thoại. Câu đó vẫn đúng: Vai trò vừa đổi, và S21 đã hiện lựa chọn mới.
  - `[low]` `[reject]` (Blind) Trong lúc `terminate` + `clearPersistence`, màn chỉ có nền trơn. Bước này thường dưới một giây; `AppRestartScope` nằm trên `MaterialApp`, nên muốn có chữ hay vòng quay phải thêm theme và ngôn ngữ riêng.
  - `[low]` `[reject]` (Blind) E2E đặt `status` bằng REST nên `memberships` lệch, không vào lại thật, không kiểm vùng riêng. Vùng riêng và việc vào lại bằng `redeemInvite` được kiểm ở test Command trên Emulator; REST giả máy khác là khuôn có sẵn (2.6).
  - `[false]` `[reject]` (Blind) Test Rules chỉ thử một lần ghi. `test/rules/roles.ts` có actor `left` và `removed` cho mọi rule của Hộ (settings, categories, invites…), nên các lần ghi đó đã có test.
  - `[low]` `[patch]` (Blind) `memberRemoveBody` lặp `{name}` ba lần, nghe nặng với "Thành viên chưa đặt tên". Đã vá: nêu tên một lần, sau đó "người này" (vi) / "they" (en).
  - `[medium]` `[patch]` (Edge) Chủ hộ xoá người dùng đúng lúc người đó đang rời: lần kết thúc bị lọc vì là `_leavingId`, `leave` trả lỗi, về `idle`, cache không được dọn. Đã vá cùng dòng dưới.
  - `[medium]` `[patch]` (Edge) `leaveHousehold` đã commit nhưng client nhận lỗi mạng: lần kết thúc bị lọc, app lặng lẽ đổi Hộ và cache còn. Đã vá: controller nhớ Hộ đang rời đã kết thúc; khi `leave` lỗi mà Hộ đó đã kết thúc thì vẫn dọn và trả `Ok`; thêm test controller.
  - `[low]` `[patch]` (Edge) "Thử lại" sau khi rời S21 ném lỗi. Cùng gốc với dòng Blind thứ nhất, cùng bản vá.
  - `[false]` `[reject]` (Edge) Màn dọn treo khi số chờ `null`. Cùng phản bác với dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Trên web, `clearPersistence` lỗi (tab khác đang mở) thì bị nuốt và trang vẫn tải lại với cache cũ. Giống hành vi đăng xuất của 1.8. Sửa phải lưu cờ để dọn lại sau khi tải.
  - `[low]` `[reject]` (Edge) Lần ghi Firestore còn chờ thật (thu hồi Lời mời offline) mà cổng đếm vẫn là 0. Cổng đếm là bản tạm tới Epic 3, như ở đăng xuất (1.8). Người bị xoá khỏi một Hộ hiếm khi còn lần ghi chờ.
  - `[low]` `[reject]` (Edge) Vùng riêng rất lớn vượt giới hạn giao dịch hoặc audit row. Ở P1 vùng riêng rỗng; Epic 6 xử lý (Design Notes).
  - `[false]` `[reject]` (Edge) `membership_id` lưu sai (rỗng, có `/`) thì bỏ qua vùng riêng. `membership_id` chỉ do Command ghi, luôn là UUID v7.
  - `[low]` `[reject]` (Edge) Collection con lồng hoặc collection ngoài danh sách sống sót. Cùng gốc và cùng lý do với dòng Blind về danh sách cố định.
  - `[false]` `[reject]` (Edge) Máy của người đó ghi document riêng mới giữa lúc query và commit. Ở P1 Rules từ chối mọi lần ghi vào `private/` (chưa có rule).
  - `[false]` `[reject]` (Edge) Membership kết thúc lúc app tắt thì lần tải đầu không có danh sách trước. Lúc mở app, danh sách đầu tiên đến từ cache (vẫn `active`; `membershipsFromSnapshots` chỉ bỏ danh sách cache rỗng), rồi máy chủ trả `removed`, nên lần chuyển vẫn được thấy.
  - `[false]` `[reject]` (Edge) `uid` là `null` thì sheet liệt kê cả Chủ hộ. `uid` chỉ `null` khi chưa đăng nhập, mà lúc đó router không cho vào S21.
  - `[low]` `[reject]` (Edge) Bỏ báo `permission-denied` của `watchHousehold`. Cùng gốc và cùng lý do với dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Comment "không bao giờ để lại vùng riêng mồ côi" nói quá. Các trường hợp nêu ra không xảy ra ở P1 (xem các dòng `false` ở trên); phần danh sách cố định như dòng Blind.
  - `[low]` `[patch]` (Edge) Tài liệu nói app chờ thay đổi "lên máy chủ", trong khi cổng đếm luôn là 0 tới Epic 3. Đã vá câu chữ ở `docs/firebase-environments.md`.
  - `[low]` `[patch]` (VG) Không test nào kiểm `bootstrap` bọc app bằng `AppRestartScope`. Đã vá: thêm test ở `test/app/bootstrap_test.dart`.
  - `[low]` `[patch]` (VG) Test chỉ seed 3/7 collection của vùng riêng. Đã vá: seed đủ bảy collection (liệt kê ngay trong test support), số kỳ vọng 4 → 8.
  - `[low]` `[reject]` (VG) File Storage của vùng riêng không bị xoá. Chưa có ảnh đính kèm; ngoài phạm vi theo spec (Never).
  - `[low]` `[reject]` (VG) Chưa rõ giới hạn giao dịch với vùng riêng lớn. Cùng lý do với dòng Edge tương ứng.
  - `[false]` `[reject]` (Intent) Màn thông báo chỉ trong phiên, không có ở lần đồng bộ sau khi khởi động lại. Danh sách cache đến trước, nên khởi động lại vẫn thấy lần chuyển (xem dòng Edge tương ứng).
  - `[false]` `[reject]` (Intent) Dọn cả cache thay vì riêng một Hộ. AD-15 quy định `terminate` + `clearPersistence`, và Firestore không xoá được cache theo từng Hộ.
  - `[false]` `[reject]` (Intent) "Xuất ra file / Bỏ" của UX-DR270 chưa có. Chính epics.md giao "chọn bỏ" cho Epic 3 và "Xuất ra file" cho Epic 5; ở epic này số chờ luôn là 0.
  - `[low]` `[reject]` (Intent) Các bước AD-15 khác. Cùng lý do với dòng Blind tương ứng.
  - `[false]` `[reject]` (Intent) "Vẫn hiện tên Người tạo" chỉ có ở dữ liệu. Chưa có sổ (Epic 3); document `members` và `display_name` được giữ, và test Rules kiểm Thành viên khác vẫn đọc được.
  - `[false]` `[reject]` (Intent) Chủ hộ rời: dẫn tới S22 thay vì gộp chuyển quyền rồi rời. AC chỉ đòi chọn Chủ hộ mới trước rồi mới rời được; EXPERIENCE ghi "nút dẫn tới chọn Chủ hộ mới".
  - `[low]` `[reject]` (Intent) Vào lại trong E2E không phải lần vào thật. Cùng lý do với dòng Blind về E2E.
  - `[low]` `[patch]` (Intent) Test chỉ seed 3/7 collection. Cùng gốc với dòng VG, cùng bản vá.
  - `[false]` `[reject]` (Intent) Rules chỉ kiểm một lần ghi. Cùng phản bác với dòng Blind tương ứng.
  - `[false]` `[reject]` (Intent) Web không có E2E cho luồng này. CI web không build `functions/` nên bỏ mọi luồng Command, như 2.4 và 2.6; phần tải lại trang được unit test ở `app_restart_scope_test.dart`.

## Design Notes

**Vì sao xoá vùng riêng trong cùng giao dịch, không ghi xác ghi trước:** AD-5 đòi xác ghi để máy khác biết một document đã mất. Vùng `private/{m}` chỉ người giữ `m` đọc được, khi `m` còn `active` (AD-3). Cùng lần commit đó, `m` hết `active`, nên không máy nào còn đọc được vùng này. Một xác ghi đặt trong vùng sẽ không bao giờ có ai thấy. Dấu hiệu cho máy khác là `members/{uid}.status` + `ended_at` + `server_updated_at` (cả `memberships/{m}`), giữ mãi, và chính người đó đọc được qua collection group. Xoá trong giao dịch thì không bao giờ còn vùng riêng mồ côi khi bước sau thất bại. Ở P1 vùng riêng còn trống (Epic 6 mới có Quỹ riêng). Nếu Epic 6 thấy vùng quá lớn cho một giao dịch, Epic 6 chuyển sang job.

**Vì sao khởi động lại cả app khi dọn:** `clearPersistence` cần `terminate`, và nó xoá cache của mọi Hộ, không riêng một Hộ (AD-15 chấp nhận điều này, sau khi số chờ về 0). Sau `terminate`, mọi listener đang mở đều chết. Bỏ hẳn `ProviderScope` rồi dựng lại thì đóng được mọi listener trước `terminate` và mở lại trên instance mới; không phải dò từng provider. Web không dùng lại được instance đã terminate, nên tải lại trang, như khi đăng xuất.

```dart
// HouseholdExitController, khi bắt đầu dọn:
final clear = ref.read(localDataRepositoryProvider).clear; // đọc trước khi container bị huỷ
await ref.read(appRestarterProvider)(clear);
```

**Chỉ nhận ra lần chuyển `active` → kết thúc thấy được trong phiên:** danh sách đầu tiên thường đến từ cache (vẫn `active`), rồi máy chủ trả về `removed`. Vì vậy một máy offline lúc bị xoá vẫn thấy màn này ở lần đồng bộ kế tiếp. Nếu app bị tắt sau khi cache đã nhận `removed` mà chưa dọn, lần mở sau không hiện màn này. Dữ liệu đó không hiện ở đâu và sẽ bị dọn khi đăng xuất.

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: 0 file đổi
- `flutter analyze` -- expected: không có issue
- `dart run tool/check_imports.dart` -- expected: exit 0
- `flutter test` -- expected: tất cả pass; golden windows + linux đã cập nhật
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: tất cả pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: pass, có bốn ảnh `09l`–`09o`

## Auto Run Result

Status: done

**Tóm tắt:**
- Hai Command mới, mỗi Command chạy trong một giao dịch qua helper chung `end_membership.ts`:
  - `removeMember`: Chủ hộ xoá một Thành viên khác;
  - `leaveHousehold`: Thành viên không phải Chủ hộ tự rời.
  - Cả hai đặt `status` (`removed`/`left`) và `ended_at` cho `members/{uid}` và `memberships/{m}`, rồi xoá hẳn vùng `private/{m}`. Document `members` và `display_name` được giữ.
- S22 có "Xoá khỏi Hộ" (màu `error`, hộp thoại nêu hậu quả). Cuối S21 có "Rời Hộ" theo `leaveOptionOf`:
  - người không phải Chủ hộ: hộp thoại nhắc Quỹ riêng bị xoá hẳn và nên xuất file trước;
  - Chủ hộ còn người khác: sheet "Chọn Chủ hộ mới" dẫn tới S22;
  - Chủ hộ một mình: không có nút.
- `HouseholdExitController` và `HouseholdExitGate` cấp app:
  - membership kết thúc ở máy khác: màn "Bạn không còn trong Hộ <tên>";
  - "Đã hiểu", hoặc rời thành công trên máy này: chờ số thay đổi chờ đồng bộ về 0, rồi `AppRestartScope` bỏ mọi provider, `terminate` + `clearPersistence`, và dựng lại app (web: tải lại trang).

**File đã đổi:**
- `functions/src/commands/remove_member.ts`, `leave_household.ts`, `end_membership.ts`, `member_checks.ts` (mới); `change_role.ts`, `transfer_ownership.ts` (import hàm lỗi chung); `index.ts` (export); `command/define_command.ts` (doc `delete`).
- `functions/test/remove_member.test.ts`, `leave_household.test.ts` (mới); `support/members.ts` (seed `memberships` và đủ bảy collection của vùng riêng).
- `firestore.rules` (chỉ comment). `test/rules/firestore.test.ts`: test cho membership đã kết thúc.
- `lib/domain/household/member_exit.dart` (mới): `RemoveMember`, `LeaveHousehold`, `leaveOptionOf`, `endedHouseholdIdsOf`. `members_repository.dart`: hai phương thức mới.
- `lib/data/firestore/firestore_members_repository.dart`: gọi hai Command. `firestore_household_repository.dart`: `watchHousehold` không báo `permission-denied`.
- `lib/app/app_restart_scope.dart` (mới); `providers.dart` (`appRestarterProvider`); `bootstrap.dart`; `app.dart` (đặt gate).
- `lib/presentation/household/household_exit_controller.dart`, `household_exit_gate.dart` (mới); `members_screen.dart` (Rời Hộ, sheet Chủ hộ); `member_detail_screen.dart` (Xoá khỏi Hộ); `members_providers.dart`.
- ARB `vi`/`en`: 16 chuỗi mới.
- Test Dart: domain, adapter, controller, gate, `AppRestartScope`, `bootstrap`, S21, S22, fake repository. Golden `household_exit_notice_compact` (mới) và `members_compact`, `member_detail_owner_compact` (cập nhật) cho windows và linux.
- `integration_test/app_test.dart`: bọc `AppRestartScope`; luồng `_removeAndLeave` với ảnh `09l`–`09o`.
- `docs/firebase-environments.md`: mục "Removing members and leaving (Story 2.7)".

**Kết quả review:** 42 phát hiện: high 0, medium 2, low 26, false 14.
- Đã vá: 9 dòng triage, gom thành 7 bản vá (theo verdict cao nhất của nhóm: medium 1, low 6):
  - (medium) rời Hộ mà lỗi trả về trong khi membership đã kết thúc: vẫn dọn máy và trả `Ok`;
  - (low) "Thử lại" sau khi rời S21 không còn dùng `WidgetRef` đã huỷ;
  - (low) doc `CommandWrites.delete` nêu ngoại lệ vùng riêng;
  - (low) `memberRemoveBody` chỉ nêu tên một lần;
  - (low) tài liệu nói đúng về cổng đếm thay đổi chờ;
  - (low) test `bootstrap` có `AppRestartScope`;
  - (low) seed đủ bảy collection của vùng riêng.
- Deferred: không có mục mới; vẫn còn mục deploy hai Command lên `dev`.
- Bị loại (low, lý do từng dòng ở Review Triage Log):
  - tải lại hoặc tắt app khi đang ở màn thông báo;
  - tên Hộ không phải Hộ đang xem;
  - bỏ báo `permission-denied`;
  - danh sách collection cố định và kích thước vùng riêng (Epic 6);
  - các bước AD-15 khác (widget, nhắc, token push, Storage chưa có);
  - hộp thoại rời không tự đóng;
  - nền trơn lúc dọn;
  - E2E giả bằng REST;
  - `clearPersistence` lỗi trên web khi có tab khác;
  - lần ghi Firestore chờ khi cổng đếm còn là bản tạm;
  - câu chữ comment "không mồ côi";
  - web không có E2E;
  - vào lại trong E2E.
- Sai (false):
  - màn dọn treo khi số chờ `null`;
  - test Rules chỉ có một lần ghi;
  - `membership_id` sai;
  - ghi vùng riêng giữa giao dịch;
  - khởi động lại thì không thấy lần chuyển;
  - `uid` `null`;
  - dọn cả cache (AD-15 quy định);
  - "Xuất/Bỏ" (Epic 3/5);
  - tên Người tạo (chưa có sổ);
  - luồng Chủ hộ rời.

**Đề xuất review tiếp:** `false`. Chỉ vá 1 entry medium, không có high.

**Kiểm tra đã chạy (sau bản vá):**
- `dart format` (lib, test, integration_test, tool, test_driver): 0 file đổi.
- `flutter analyze`: không có issue. `check_imports`: OK.
- `flutter test`: 1524 pass, 1 skip có sẵn.
- Functions lint và build: pass.
- Emulator: Functions 310/310, Rules 164/164.
- Automation Android (emulator-5554, Firebase Emulator): pass; `removeMember` và `leaveHousehold` chạy thành công trong luồng `_removeAndLeave`.

**Rủi ro còn lại:**
- `removeMember` và `leaveHousehold` chưa deploy lên `dev` (deferred). Trên `dev`, xoá Thành viên và "Rời Hộ" báo lỗi cho tới khi deploy.
- Chưa chạy `/security-review`; đó là bước của pre-PR gate.
- Đường dọn trên web (tải lại trang) chỉ có unit test; CI web bỏ luồng Command.
- Nếu app bị tắt hoặc tải lại khi đang ở màn thông báo, lần mở sau không dọn; dữ liệu đó được dọn khi đăng xuất.
- Vùng riêng bị xoá trong một giao dịch; Epic 6 phải xem lại khi Quỹ riêng có nhiều dữ liệu.
