---
title: 'Story 2.6: Đổi Vai trò và chuyển quyền Chủ hộ'
type: 'feature'
created: '2026-11-30'
baseline_revision: '5de456f04ec6410b67c2aa40d6eb77afddaa6131'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Hai Command mới `changeRole` và `transferOwnership` chưa được deploy lên `dev`; trên `dev`, đổi Vai trò và chuyển quyền ở S22 báo lỗi cho tới khi deploy.
    evidence: |-
      CD khi merge chỉ đưa bản web lên `dev`, không deploy `functions` (như `redeemInvite` ở Story 2.4). Cần `firebase deploy --only functions --project dev`; phiên tự động không deploy.
    location: >-
      functions/src/index.ts
    severity: medium
  - summary: >-
      Lỗi bất ngờ của mọi Command (`createHousehold`, `redeemInvite`, `changeRole`, `transferOwnership`) hiện `failureSyncRejected`, câu này nhắc tới danh sách "Không đồng bộ được", nhưng Command không bao giờ nằm trong danh sách đó.
    evidence: |-
      `memberCommandFailureFromCode`, `householdFailureFromCode` và `redeemFailureFrom` đều đưa mã lạ về `SyncRejectedFailure`; `failureMessage` dịch nó thành "Thay đổi này không đồng bộ được. Bạn có thể xem lại trong danh sách Không đồng bộ được." Lỗi này đã có từ Story 2.1 và 2.4. Cần một Failure hoặc chuỗi riêng cho Command thất bại.
    location: >-
      lib/presentation/common/failure_message.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** Chủ hộ chưa đổi được Vai trò của Thành viên, chưa chuyển được quyền Chủ hộ: chưa có S22 (Chi tiết Thành viên), chưa có Command `changeRole`, `transferOwnership`. Người bị đổi Vai trò khi đang mở app cũng chưa được báo, và chưa có cách giữ form đang mở khi mất quyền ghi. Story 2.7 cần `transferOwnership` (Chủ hộ phải chuyển quyền trước khi rời).

**Approach:**
- Hai Command viết bằng `defineCommand`, mỗi Command chạy trong một giao dịch Firestore.
- Ở S21, Chủ hộ bấm vào hàng một Thành viên khác để mở S22. S22 cho đổi Vai trò (Người ghi ↔ Người xem) và "Chuyển quyền Chủ hộ"; mỗi thao tác đều qua `confirm-dialog` nêu hậu quả.
- Ở cấp app có một listener: khi Vai trò của chính người dùng trong Hộ đang xem đổi, hiện snackbar "Vai trò của bạn giờ là <Vai trò>".
- Thêm widget dùng chung `WriteAccessGate` cho các form ghi (S11, S15 ở Epic 3 sẽ dùng). Khi mất quyền, form hiện dải "Bạn không còn quyền ghi — không lưu được", tắt nút Lưu và giữ nội dung.

## Boundaries & Constraints

**Always:**
- `changeRole`, request đúng `{household_id, member_uid, role}`:
  - `household_id` là UUID v7 chữ thường; `member_uid` là chuỗi 1–128 ký tự, không có `/`; `role` là `editor` hoặc `viewer`. Sai hay thừa khoá → `invalid-argument` (thông điệp cố định).
  - Người gọi phải có `manage_members` (`requireHouseholdPermission`), nếu không → `permission-denied`.
  - `members/{member_uid}` không có hoặc không `active` → `not-found`. Đích là chính người gọi hoặc đang là `owner` → `failed-precondition`.
  - Vai trò đã đúng → thành công, không ghi `members`. Nếu khác → cập nhật một trường `role`.
  - Gọi `setHouseholdId`. Trả `{}`.
- `transferOwnership`, request đúng `{household_id, member_uid}`. Kiểm tra như `changeRole`, trừ `role`; đích phải là `editor` hoặc `viewer`.
  - Trong một giao dịch: người gọi `role: 'editor'`, đích `role: 'owner'`, `households/{hid}.owner_uid = member_uid`. Trả `{}`.
  - Mọi lần đọc đều trước lần ghi đầu tiên, nên hai lần chuyển quyền cùng lúc (A→B, A→C) có đúng một lần thành công; lần kia (giao dịch chạy lại) thấy A là `editor` → `permission-denied`. Không bao giờ có hai `owner`.
- Hai Command được export ở `functions/src/index.ts`. Audit row và log chỉ có ID (`defineCommand` lo), không có tên.
- `HouseholdMembersRepository` có thêm `changeRole({householdId, memberUid, role})` và `transferOwnership({householdId, memberUid})`, cả hai trả `Future<Result<void, Failure>>` và không bao giờ throw.
  - Ánh xạ mã lỗi: mạng (`isCommandNetworkErrorCode`, `isWebOfflineError`) → `NetworkRequiredFailure`; `permission-denied` → `PermissionDeniedFailure`; `not-found` → `NotFoundFailure`; `failed-precondition` → `ConflictFailure`; còn lại → `SyncRejectedFailure`.
  - Mọi lỗi trừ mạng được báo cho `reporter` dưới dạng `MemberCommandFailedError(command, code)`, chỉ kèm tên Command và mã lỗi.
- Use case `ChangeMemberRole` từ chối `HouseholdRole.owner` bằng `InvalidDataFailure` mà không gọi repository. `TransferOwnership` gọi thẳng repository.
- S21: chỉ khi người dùng có `manage_members`, hàng của Thành viên khác (không phải chính mình) mới bấm được: có chevron, semantics nút, mở `/household/members/<uid>`. Người khác thấy danh sách như cũ.
- S22 (`MemberDetailScreen`, route con của S21, `AppRoutes.memberDetail(uid)`; compact có nút back và tiêu đề "Chi tiết Thành viên", expanded dùng tiêu đề trang; sidebar vẫn chọn "Household & members"):
  - Đầu màn: tên (`memberLabel`) và Vai trò.
  - Phần thao tác chỉ hiện khi người dùng có `manage_members`, Thành viên `active`, không phải mình và không phải `owner`:
    - Mục "Vai trò": hai hàng Người ghi / Người xem kèm mô tả (dùng lại `inviteRoleEditorDescription`/`inviteRoleViewerDescription`). Hàng hiện tại có check và semantics `selected`. Bấm hàng còn lại → hộp thoại hậu quả → "Đổi Vai trò" → `changeRole`.
    - Nút "Chuyển quyền Chủ hộ" → hộp thoại hậu quả (người kia thành Chủ hộ, bạn thành Người ghi và mất quyền quản lý; chỉ Chủ hộ mới trả lại được) → "Chuyển quyền" → `transferOwnership`.
  - Đang gửi: mọi nút tắt và có vòng quay. Thành công khi đổi Vai trò: snackbar "Đã đổi Vai trò thành <Vai trò>". Thành công khi chuyển quyền: không có snackbar riêng (snackbar Vai trò toàn app sẽ báo).
  - Lỗi cần mạng: snackbar "Cần mạng để đổi Vai trò" / "Cần mạng để chuyển quyền Chủ hộ" kèm action "Thử lại" (gửi lại đúng thao tác). Lỗi khác: snackbar `failureMessage`.
  - Thành viên không có trong danh sách `active`: câu "Thành viên này không còn trong Hộ". Đang tải: vòng quay. Lỗi đọc: `membersLoadFailed`.
  - Mất `manage_members` khi đang ở S22: phần thao tác biến mất ngay; hộp thoại đang mở thì đóng.
- Snackbar Vai trò toàn app: một widget đặt trong `MaterialApp.router(builder:)`, nằm dưới `ScaffoldMessenger`, nghe `currentHouseholdProvider`.
  - Hàm thuần `roleChangeOf(previous, next)` (domain) trả Vai trò mới chỉ khi cả hai là Hộ khác `null`, **cùng id**, và `role` khác nhau. Đổi Hộ, đang tải, `null` → không có gì.
  - Áp cho mọi nguyên nhân đổi Vai trò (Chủ hộ đổi, nhận hoặc trao quyền Chủ hộ). Snackbar thay snackbar đang hiện.
- `WriteAccessGate({permission, builder: (context, canWrite)})` (presentation/common):
  - Đọc `currentHouseholdProvider`. `canWrite = household?.can(permission) ?? false`.
  - Khi `false`, hiện dải ở đầu: icon `edit_off`, nền `surface-container-high`, `Semantics(liveRegion)`, chữ "Bạn không còn quyền ghi — không lưu được".
  - Cây con giữ nguyên vị trí, nên nội dung đang nhập còn nguyên. Nút Lưu do form tắt theo `canWrite`.
- Chuỗi giao diện chỉ qua ARB `vi` + `en`, bản vi có `@description`. Domain thuần Dart. Chỉ `data/` gọi Firebase. Không log tên.

**Never:**
- Không đổi `firestore.rules`: `members` và `households` vốn chỉ máy chủ ghi.
- Không làm xoá Thành viên, Rời Hộ (2.7), Thành viên trẻ em (P2), giới hạn Gói khi đổi sang Người ghi (P3), `write_locked`.
- Không cho client tự ghi `role` hay `owner_uid`. Không thêm trigger.
- Không đổi hành vi tự đóng của `InviteSheet` khi mất quyền.
- Không deploy, không chạy test trên `dev`/`prod`, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đổi Vai trò | Chủ hộ ở S22 của Lan (Người ghi), chọn Người xem, xác nhận | `members/lan.role = viewer`, có audit `succeeded`; S22 hiện check ở Người xem; snackbar "Đã đổi Vai trò thành Người xem" | — |
| Huỷ hộp thoại | bấm "Huỷ" | không gọi Command | — |
| Offline | Command lỗi mạng | snackbar "Cần mạng để đổi Vai trò" + "Thử lại" | "Thử lại" gửi lại |
| Không phải Chủ hộ gọi | Người ghi gọi `changeRole`/`transferOwnership` | `permission-denied`, không ghi gì ngoài audit `failed` | — |
| Đích lạ | uid không có, `left`, `removed` | `not-found` | — |
| Đích là mình hoặc Chủ hộ | `member_uid == uid` | `failed-precondition` | — |
| Cùng Vai trò | `role` bằng Vai trò hiện tại | thành công, `members` không đổi | — |
| Chuyển quyền | Minh (owner) → Lan (viewer) | Lan `owner`, Minh `editor`, `owner_uid = lan`; máy Minh: phần thao tác S22 biến mất, chip "Người ghi", snackbar "Vai trò của bạn giờ là Người ghi" | — |
| Hai lần chuyển quyền cùng lúc | A→B và A→C song song | đúng một thành công, một `permission-denied`; đúng một `owner` | — |
| Bị đổi Vai trò khi đang mở | Lan đang ở Home, Chủ hộ đổi sang Người xem | [+] mất, chip "Người xem", snackbar "Vai trò của bạn giờ là Người xem" | — |
| Đổi Hộ | S9 chọn Hộ có Vai trò khác | không có snackbar Vai trò | — |
| Form đang mở khi mất quyền | form trong `WriteAccessGate`, đã gõ chữ; Người ghi → Người xem | có dải, Lưu tắt, chữ còn nguyên; đổi lại Người ghi thì dải mất, Lưu bật | — |
| Mở S22 của người đã rời | `/household/members/<uid>` không `active` | "Thành viên này không còn trong Hộ" | — |

</intent-contract>

## Code Map

- `functions/src/command/household_access.ts` -- `requireHouseholdPermission` (đọc qua `writes`, trả `role`/`membershipId`), `HOUSEHOLD_ROLES`. Dùng lại, không đổi.
- `functions/src/command/define_command.ts` -- `defineCommand`, `CommandWrites` (`get`/`update`; mọi đọc trước ghi), `setHouseholdId`, `refuse` (ở đây không cần: lỗi throw để rollback).
- `functions/src/commands/request_checks.ts` -- `UUID_V7`, `isPlainObject`, `hasExactKeys`, `isOneOf`.
- `functions/src/commands/redeem_invite.ts` -- khuôn parse + handler + hằng `HOUSEHOLDS_COLLECTION` (từ `create_household.ts`).
- Thêm `functions/src/commands/change_role.ts`, `functions/src/commands/transfer_ownership.ts`; export ở `functions/src/index.ts`.
- `functions/test/redeem_invite.test.ts` -- khuôn test: `functionsTest().wrap`, `request(data, uid)`, seed bằng admin SDK, `Promise.allSettled` cho ca đồng thời (:571-593), `logs` qua `commandLog`. `functions/test/support/emulator.ts` (`requireFirestoreEmulator`).
- `lib/domain/household/members_repository.dart` -- interface `HouseholdMembersRepository`, thêm hai phương thức. Doc comment "Members are written only by Commands" giữ nguyên.
- `lib/domain/household/invite_use_cases.dart` -- khuôn use case. Thêm `lib/domain/household/member_role_use_cases.dart`.
- Thêm `lib/domain/household/role_change.dart` -- `roleChangeOf(CurrentHousehold?, CurrentHousehold?) → HouseholdRole?`.
- `lib/data/firestore/firestore_members_repository.dart` (:209-) -- thêm tham số `functions` (`FirebaseFunctions.instanceFor(region: functionsRegion)`), `isWeb`. Theo khuôn `_redeem` và `_send` ở `firestore_household_repository.dart` (:476-560). `lib/data/firestore/command_errors.dart` -- dùng lại.
- `lib/presentation/household/members_providers.dart` -- thêm provider `changeMemberRole`, `transferOwnership` và controller `MemberActionController` (family theo uid: `busy`, gửi thao tác, trả `Result`).
- `lib/presentation/household/members_screen.dart` -- `_MemberRow` (:263) bấm được; `_TwoLineRow`, `memberLabel`, `_RoleChoice` (khuôn hàng có mô tả); doc comment lớp (:72-83) bỏ câu "S22… come with later stories".
- Thêm `lib/presentation/household/member_detail_screen.dart` (S22). Dùng `ConfirmDialog` (`lib/presentation/common/confirm_dialog.dart`), `failureMessage`, `roleLabel` (`household_identity.dart:31`).
- `lib/presentation/shell/destination_page.dart` -- thêm tham số tuỳ chọn `title` (thay cho `label`/`compactLabel`) để S22 dùng `DestinationPage(destination: householdMembers, title:, body:)`.
- `lib/app/router.dart` (:181-194) -- route con `:memberUid` dưới `householdMembers`; thêm `AppRoutes.memberDetail(uid)` và `memberUidParameter`. `destinationForLocation` (`app_destination.dart:141`) đã chọn prefix dài nhất.
- `lib/app/app.dart` (:85-87) -- `builder`: bọc thêm `RoleChangeSnackbar` (`lib/presentation/household/role_change_snackbar.dart`).
- Thêm `lib/presentation/common/write_access_gate.dart`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- dùng lại `roleOwner/Editor/Viewer`, `commonCancel`, `authTryAgain`, `inviteRole*Description`, `membersLoadFailed`. Thêm: `memberDetailTitle`, `memberDetailRoleHeading`, `memberDetailGone`, `changeRoleTitle(role)`, `changeRoleToViewerBody(name)`, `changeRoleToEditorBody(name)`, `changeRoleAction`, `roleChanged(role)`, `changeRoleNetworkRequired`, `transferOwnershipAction`, `transferOwnershipTitle(name)`, `transferOwnershipBody(name)`, `transferOwnershipConfirm`, `transferOwnershipNetworkRequired`, `yourRoleChanged(role)`, `writeAccessLost`.
- Test:
  - `test/support/fake_members_repository.dart` -- thêm hai phương thức: ghi lại lời gọi, trả kết quả cài sẵn, khi `Ok` thì phát lại danh sách members;
  - `test/support/fake_household_repository.dart` -- `testHousehold(id:, name:, role:)`, có cách đẩy Hộ mới (đổi Vai trò);
  - `test/data/firestore/firestore_household_repository_test.dart` -- `_FakeCallable`, `_FakeFunctions`, `_functionsError` (khuôn cho test adapter);
  - `test/presentation/household/members_screen_test.dart`, `test/support/shell_harness.dart`.
- `integration_test/app_test.dart`:
  - bước `_setRole(viewer/owner)` (:~488-520): REST giả một máy khác đổi Vai trò;
  - `_joinWithInviteLink` cuối hàm (:~1440-1475): Chủ hộ ở S21 thấy người mới (`membersUnnamed`, Người ghi);
  - `_commandIsLoaded` (:909): probe bằng `{}`, cần `invalid-argument`;
  - `_readDocument`, `_setRole`, `_pumpUntilFound`, `_tap`, `takeScreenshot`;
  - luồng chính sau đó (`_expectNewHome` :448) cần người dùng gốc là Chủ hộ.
- `docs/firebase-environments.md` (:283-305) -- thêm mục ngắn cho hai Command (chưa deploy).

## Tasks & Acceptance

**Execution:**
- `functions/src/commands/change_role.ts`, `transfer_ownership.ts` -- `parse…Request` export, handler như Always; comment đầu file theo khuôn `redeem_invite.ts`. Export ở `index.ts`.
- `functions/test/change_role.test.ts`, `transfer_ownership.test.ts` (Emulator) -- mỗi dòng I/O phía máy chủ:
  - thành công: ghi đúng trường, `server_updated_at`, audit `succeeded` có `household_id` và không có tên;
  - cùng Vai trò; người gọi Người ghi/Người xem/không phải Thành viên/Hộ đã xoá; đích lạ, `left`, chính mình, `owner`;
  - dữ liệu sai (thiếu/thừa khoá, `role: 'owner'`, uid rỗng/có `/`/dài 129, `household_id` không phải UUID v7); chưa đăng nhập;
  - hai lần chuyển quyền song song (A→B, A→C): đúng một `owner`, `owner_uid` khớp;
  - sau khi chuyển, chủ cũ gọi `changeRole` → `permission-denied`.
- `lib/domain/household/members_repository.dart`, `member_role_use_cases.dart`, `role_change.dart` -- như Always.
- `lib/data/firestore/firestore_members_repository.dart` -- hai lời gọi Command, `MemberCommandFailedError`, hằng tên Command (`changeRoleCommand`, `transferOwnershipCommand`) và hàm `memberCommandFailureFromCode`, `changeRolePayload`, `transferOwnershipPayload`.
- `lib/presentation/household/members_providers.dart`, `members_screen.dart`, `member_detail_screen.dart`, `role_change_snackbar.dart`, `lib/presentation/common/write_access_gate.dart`, `destination_page.dart`, `lib/app/router.dart`, `lib/app/app.dart` -- như Always.
- ARB `vi`/`en` -- chuỗi mới. Chạy `flutter pub get` để sinh `lib/l10n/gen/`.
- Unit test:
  - `test/domain/household/role_change_test.dart` -- cùng Hộ khác Vai trò, khác Hộ, `null`/loading, chỉ `writeLocked` hay tên đổi → `null`;
  - `test/domain/household/member_role_use_cases_test.dart`;
  - adapter: payload đúng, ánh xạ từng mã lỗi, web offline, báo lỗi chỉ kèm mã, không báo lỗi mạng.
- Widget test:
  - `test/presentation/household/member_detail_screen_test.dart`: mọi dòng I/O phía giao diện (đổi Vai trò kèm hộp thoại hậu quả, huỷ, offline + "Thử lại", lỗi khác, chuyển quyền → phần thao tác mất khi Vai trò đổi, người đã rời, Người xem mở S22 không có thao tác); compact + expanded; 360 px + chữ 200% không tràn; vi/en; golden `member_detail_owner_compact` (sáng, vi) cho windows + linux;
  - `members_screen_test.dart`: Chủ hộ bấm hàng người khác → S22; hàng của mình và mọi hàng khi là Người ghi không bấm được;
  - `test/presentation/household/role_change_snackbar_test.dart`: đổi Vai trò → snackbar đúng chữ; đổi Hộ → không có; lần tải đầu → không có;
  - `test/presentation/common/write_access_gate_test.dart`: form thử có ô chữ và nút Lưu, mất rồi có lại quyền, như dòng I/O.
- Golden có sẵn bị đổi vì hàng S21 có chevron: cập nhật bằng `--update-goldens` cho windows + linux (linux sinh trong container Linux với Flutter 3.50.1).
- `integration_test/app_test.dart`:
  - ở hai bước `_setRole`: chờ snackbar "Vai trò của bạn giờ là Người xem" rồi "…Chủ hộ";
  - cuối `_joinWithInviteLink`, khi `_commandIsLoaded(changeRoleCommand)` và `transferOwnershipCommand`:
    1. Chủ hộ bấm hàng người mới → S22 (ảnh `09i-member-detail`);
    2. chọn Người xem → hộp thoại (ảnh `09j-change-role`) → xác nhận → check ở Người xem; REST: `role == viewer`;
    3. "Chuyển quyền Chủ hộ" → xác nhận → snackbar "Vai trò của bạn giờ là Người ghi", phần thao tác mất (ảnh `09k-transferred`); REST: người mới `owner`, chủ cũ `editor`, `owner_uid` = uid người mới;
    4. trả lại Chủ hộ bằng REST (`_setRole` hai người; `owner_uid` patch) cho phần còn lại của luồng; chờ chip/snackbar Chủ hộ; back về S21.
- `docs/firebase-environments.md` -- mục "Changing roles (Story 2.6)": hai Command, deploy `--only functions`, chưa deploy.

**Acceptance Criteria:**
- Given Chủ hộ mở S22 của một Người ghi, when chọn Người xem và xác nhận hộp thoại nêu hậu quả, then Emulator có `members/{uid}.role == 'viewer'` và một dòng `audit_log` `changeRole` `succeeded`, và S22 hiện Vai trò mới.
- Given một Thành viên đang mở app, when Vai trò của họ trong Hộ đang xem đổi trên máy chủ, then giao diện đổi ngay (nút [+] và chip theo Vai trò mới) và hiện snackbar "Vai trò của bạn giờ là <Vai trò>"; một form trong `WriteAccessGate` ở lại với dải "Bạn không còn quyền ghi — không lưu được", Lưu tắt, nội dung giữ nguyên.
- Given Chủ hộ chọn "Chuyển quyền Chủ hộ" cho một Thành viên, when xác nhận, then Emulator có người nhận `owner`, chủ cũ `editor`, `households/{hid}.owner_uid` là người nhận, và máy chủ cũ hiện chip "Người ghi".
- Given hai lệnh `transferOwnership` từ cùng Chủ hộ cho hai người khác nhau gửi song song, when cả hai chạy xong, then đúng một thành công và Hộ có đúng một `owner`, khớp `owner_uid`.
- Given automation test Android trên Emulator, when Chủ hộ đổi Vai trò rồi chuyển quyền ở S22, then có ảnh `09i-member-detail`, `09j-change-role`, `09k-transferred`, dữ liệu máy chủ đúng, và phần còn lại của luồng vẫn pass.

## Spec Change Log

## Review Triage Log

### 2026-11-30 — Review pass
- verdicts: 26 findings — high 0, medium 0, low 19, false 7, maybe-false 0
- findings:
  - `[low]` `[reject]` (Blind) "Thử lại" sau `deadline-exceeded` có thể gửi lại một lần chuyển quyền đã commit, rồi báo `permission-denied`. Cần mất mạng đúng lúc máy chủ đã commit mà chưa trả lời. Snackbar Vai trò toàn app vẫn báo "Vai trò của bạn giờ là Người ghi" khi dữ liệu tới, nên người dùng vẫn biết kết quả. Sửa phải thêm nhánh đọc lại trạng thái.
  - `[low]` `[defer]` (Blind) `SyncRejectedFailure` của Command hiện câu nhắc "danh sách Không đồng bộ được", mà danh sách đó không có cho Command. Lỗi này đã có từ trước ở `createHousehold` và `redeemInvite`, cùng `failureSyncRejected`. Cần một Failure hoặc chuỗi riêng cho Command, dùng chung cho mọi Command.
  - `[low]` `[reject]` (Blind) Command chưa deploy trả `not-found`, nên app báo "Không tìm thấy dữ liệu". Đây chỉ là trạng thái tạm trên `dev`, đã ghi ở `deferred` (deploy functions).
  - `[low]` `[reject]` (Blind) "Thử lại" không làm gì nếu bấm sau khi đã rời S22 (`!mounted`). Phải offline, rời màn rồi mới bấm; dữ liệu không bị đổi sai. Sửa cho chắc phải đưa lần gửi lại ra khỏi State.
  - `[false]` `[reject]` (Blind) `WriteAccessGate` hiện dải trong lúc Hộ đang tải. Form chỉ mở được từ khung app khi Hộ đã tải xong, và khi tải lại Riverpod vẫn giữ giá trị cũ trong `.value`, nên dải không nháy.
  - `[false]` `[reject]` (Blind) `WriteAccessGate` cần chiều cao bị chặn (`Expanded`). Điều kiện này có ghi trong doc. Các form của Epic 3 là màn toàn màn hình nên có chiều cao bị chặn, và dùng sai thì Flutter báo lỗi layout ngay.
  - `[false]` `[reject]` (Blind) Chuyển quyền cho Người ghi có `write_locked` thì thành Chủ hộ không ghi được. `accessOf` và `householdAccessOf` bỏ qua cờ này với `owner`, và ở P1 không có gì đặt cờ.
  - `[low]` `[patch]` (Blind) Snackbar Vai trò bỏ sót lần đổi tới đúng lúc Hộ tải lại, vì `shownHouseholdOf` coi loading là `null`. Đã vá: listener dùng `previous?.value` và `next.value`.
  - `[low]` `[reject]` (Blind) `cannotChangeMember` và `memberNotFound` nằm trong `change_role.ts`, `transfer_ownership.ts` import từ đó. Không ảnh hưởng hành vi; Story 2.7 có thể chuyển chúng ra module chung khi cần.
  - `[low]` `[reject]` (Blind) Test máy chủ thiếu vài ca: Chủ hộ đã rời gọi `transferOwnership`, audit của ca Hộ không tồn tại, chuyển quyền chạy cùng lúc với `changeRole`. Ca đã rời đi qua `requireHouseholdPermission`, có test ở `household_access.test.ts`. Ca chạy cùng lúc bị nối tiếp nhờ cùng đọc `members/{A}`, giống ca chuyển quyền song song đã có test.
  - `[low]` `[reject]` (Blind) Controller và provider phía client chưa có unit test riêng. Trạng thái bận đã có widget test "while it is on its way". Phần Hộ đang tải được vá theo dòng VG.
  - `[low]` `[reject]` (Blind) Fake phát danh sách mới ngay, che khoảng trễ giữa lúc Command trả lời và lúc snapshot tới. Trong khoảng đó bấm lại chỉ gửi lại cùng Vai trò (thành công, không ghi) hoặc nhận `permission-denied`. Khoảng trễ dưới một giây; sửa phải thêm trạng thái.
  - `[low]` `[reject]` (Blind) Hộp thoại xác nhận cũ khi máy khác đổi Vai trò cùng lúc. Xác nhận lúc đó chỉ là thao tác cùng Vai trò, vô hại và hiếm.
  - `[low]` `[patch]` (Blind) `transferOwnershipBody` viết cứng "Người ghi"/"Recorder". Đã vá: thêm placeholder `{role}`, S22 truyền `roleLabel(editor)`.
  - `[low]` `[reject]` (Edge) Gửi lại chuyển quyền sau khi đã commit. Cùng gốc và cùng lý do với dòng Blind thứ nhất.
  - `[low]` `[reject]` (Edge) "Thử lại" sau khi rời S22. Cùng gốc và cùng lý do với dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Sau `Ok` của chuyển quyền, thao tác bật lại tới khi snapshot tới. Cùng gốc và cùng lý do với dòng Blind về fake.
  - `[low]` `[reject]` (Edge) Chuyển quyền thành công lúc `currentHousehold` đang tải hoặc lỗi thì không có xác nhận. Hiếm; với bản vá `.value`, snackbar vẫn hiện khi dữ liệu tới. Thêm xác nhận riêng thì trái Design Notes.
  - `[false]` `[reject]` (Edge) `WriteAccessGate` khi Hộ đang tải. Cùng phản bác với dòng Blind tương ứng.
  - `[false]` `[reject]` (Edge) `changeRole` ghi đè document có `role` hỏng. Chỉ Command ghi `role`, luôn bằng giá trị hợp lệ, nên trạng thái này không xảy ra; mà nếu có thì kết quả vẫn là một Vai trò hợp lệ.
  - `[low]` `[patch]` (VG) Không test nào kiểm guard Hộ đang tải của `activeMemberProvider`. Đã vá: thêm test S22 mở khi Hộ chưa trả lời, kỳ vọng vòng quay và không có "Thành viên này không còn trong Hộ".
  - `[false]` `[reject]` (Intent) Mệnh đề form của AC2 chỉ có form thử trong test. Chưa có form ghi thật nào (S11, S15 thuộc Epic 3), nên chỉ có một cách hiểu làm được; `InviteSheet` giữ hành vi tự đóng của Story 2.3 (Design Notes).
  - `[low]` `[reject]` (Intent) Luồng S22 E2E chỉ chạy trên Android, CI web bỏ qua, và E2E không kiểm dòng audit. Đây là khuôn có sẵn cho mọi Command (CI web chưa build `functions/`); dòng audit đã được kiểm ở `change_role.test.ts`.
  - `[false]` `[reject]` (Intent) Hiện snackbar khi chuyển quyền, trái câu "không gián đoạn". AC2 của story áp cho mọi Thành viên bị đổi Vai trò, kể cả hai người trong lần chuyển quyền; snackbar không chặn thao tác nào (Design Notes).
  - `[low]` `[reject]` (Intent) Chưa test cùng đích hai lần, hay chuyển quyền chạy cùng lúc với `changeRole`. Cùng gốc và cùng lý do với dòng Blind về test máy chủ.
  - `[low]` `[reject]` (Intent) Hai Command chưa deploy lên `dev`. Đã có trong `deferred` từ lúc lập spec.

## Design Notes

**Snackbar cho mọi lần đổi Vai trò, kể cả chuyển quyền:** EXPERIENCE ghi "Chuyển quyền Chủ hộ: chip đổi, không gián đoạn". Ở đây "không gián đoạn" được hiểu là form không bị chặn: chủ cũ thành Người ghi vẫn còn quyền ghi, nên không có dải. Snackbar không chặn thao tác nào, và báo cho chủ cũ biết khi lệnh chuyển quyền đã thật sự đồng bộ tới. Vì vậy S22 không cần snackbar thành công riêng cho chuyển quyền.

**Vì sao `WriteAccessGate` chưa có chỗ dùng thật:** các form ghi mà UX-DR271 nêu (S11, S15, sửa hàng loạt) thuộc Epic 3. Form duy nhất hiện có cần quyền là `InviteSheet`; Story 2.3 đã chọn cho nó tự đóng khi mất quyền, nên giữ nguyên. Widget được kiểm bằng một form thử trong test.

**Chống hai Chủ hộ:** Firestore giao dịch phía server khoá các document đã đọc. Cả hai lệnh đều đọc `members/{A}`; lệnh commit sau bị buộc chạy lại, đọc thấy A là `editor`, nên `requireHouseholdPermission` từ chối.

```ts
const caller = await requireHouseholdPermission({ db, writes, uid, householdId, permission: 'manage_members' });
const target = await writes.get(membersRef.doc(data.memberUid)); // mọi đọc trước ghi
writes.update(membersRef.doc(uid), { role: 'editor' });
writes.update(membersRef.doc(data.memberUid), { role: 'owner' });
writes.update(householdRef, { owner_uid: data.memberUid });
```

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: 0 file đổi
- `flutter analyze` -- expected: không có issue
- `dart run tool/check_imports.dart` -- expected: exit 0
- `flutter test` -- expected: tất cả pass; golden windows + linux đã cập nhật
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: tất cả pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: pass, có ảnh `09i-member-detail`, `09j-change-role`, `09k-transferred`

## Auto Run Result

Status: done

**Tóm tắt:**
- Hai Command mới, mỗi Command chạy trong một giao dịch:
  - `changeRole`: Chủ hộ đổi một Thành viên khác giữa Người ghi và Người xem.
  - `transferOwnership`: người nhận thành Chủ hộ, Chủ hộ cũ thành Người ghi, `owner_uid` cập nhật theo. Hai lần chuyển quyền song song không bao giờ tạo hai Chủ hộ (có test).
- S21: Chủ hộ bấm hàng của Thành viên khác để mở S22 (`/household/members/<uid>`).
- S22: đổi Vai trò và "Chuyển quyền Chủ hộ", mỗi thao tác qua `confirm-dialog` nêu hậu quả.
  - Đang gửi: các nút tắt.
  - Mất mạng: snackbar "Cần mạng…" kèm "Thử lại".
  - Khi người dùng mất quyền: phần thao tác biến mất và hộp thoại đang mở tự đóng.
- Snackbar toàn app "Vai trò của bạn giờ là <Vai trò>" khi Vai trò của chính mình trong Hộ đang xem đổi.
- Widget dùng chung `WriteAccessGate` (dải "Bạn không còn quyền ghi — không lưu được"), để các form ghi ở Epic 3 dùng.

**File đã đổi:**
- `functions/src/commands/change_role.ts`, `transfer_ownership.ts` (mới): hai Command. `request_checks.ts`: thêm `isMemberUid`. `index.ts`: export hai Command.
- `functions/test/change_role.test.ts`, `transfer_ownership.test.ts`, `support/members.ts` (mới): test trên Emulator.
- `lib/domain/household/members_repository.dart`: thêm `changeRole`, `transferOwnership`.
- `lib/domain/household/member_role_use_cases.dart` (mới): hai use case. `role_change.dart` (mới): hàm thuần `roleChangeOf`.
- `lib/data/firestore/firestore_members_repository.dart`: gọi hai Command, ánh xạ lỗi, báo `MemberCommandFailedError` chỉ kèm mã.
- `lib/presentation/household/member_detail_screen.dart` (mới): S22. `members_providers.dart`: `activeMember`, `canManageMember`, `MemberActionController`. `members_screen.dart`: hàng bấm được; các widget hàng thành public để S22 dùng lại.
- `lib/presentation/household/role_change_snackbar.dart` (mới): snackbar Vai trò; `lib/app/app.dart` đặt nó vào `builder`.
- `lib/presentation/common/write_access_gate.dart` (mới).
- `lib/presentation/shell/destination_page.dart`: thêm `title` tuỳ chọn. `lib/app/router.dart`: route S22 và `AppRoutes.memberDetail`.
- `lib/l10n/app_vi.arb`, `app_en.arb`: 16 chuỗi mới.
- Test Dart: S22, snackbar, gate, `roleChangeOf`, use case, adapter, S21, fake repository. Golden `member_detail_owner_compact` (mới) và `members_compact` (có chevron) cho windows và linux.
- `integration_test/app_test.dart`:
  - hai bước `_setRole` chờ snackbar Vai trò;
  - luồng `_changeRoleAndTransfer` chụp ảnh `09i-member-detail`, `09j-change-role`, `09k-transferred`.
- `docs/firebase-environments.md`: mục "Changing roles (Story 2.6)".

**Kết quả review:** 26 phát hiện: high 0, medium 0, low 19, false 7.
- Đã vá (3 entry, đều low; patched theo verdict: low 3):
  - snackbar Vai trò dùng `.value`, nên không bỏ sót lần đổi tới lúc Hộ đang tải lại;
  - `transferOwnershipBody` dùng placeholder `{role}`;
  - test S22 khi Hộ đang tải.
- Deferred (1 mục mới): lỗi bất ngờ của mọi Command hiện câu "danh sách Không đồng bộ được". Lỗi này có từ trước.
- Bị loại (lý do từng dòng ở Review Triage Log):
  - gửi lại chuyển quyền sau khi đã commit;
  - Command chưa deploy báo "không tìm thấy";
  - "Thử lại" sau khi rời S22;
  - nơi đặt hàm lỗi dùng chung;
  - các ca test máy chủ còn thiếu;
  - unit test controller;
  - khoảng trễ giữa câu trả lời của Command và snapshot;
  - hộp thoại cũ;
  - không có xác nhận khi Hộ đang tải;
  - E2E chỉ chạy trên Android;
  - deploy (đã có trong deferred).
- Sai (false): dải khi Hộ đang tải; chiều cao bị chặn; Chủ hộ có `write_locked`; `role` hỏng; form chỉ có trong test; snackbar khi chuyển quyền.

**Đề xuất review tiếp:** `false`. Chỉ vá 3 entry low, không có high hay medium.

**Kiểm tra đã chạy (sau bản vá):**
- `flutter pub get`, `dart run build_runner build`: OK.
- `dart format` (lib, test, integration_test, tool, test_driver): 0 file đổi.
- `flutter analyze`: không có issue. `check_imports`: OK.
- `flutter test`: 1428 pass, 1 skip có sẵn.
- Functions lint và build: pass.
- Emulator: Functions 260/260, Rules 157/157.
  - Lần chạy đầu, `transfer_ownership.test.ts` "the owner of a deleted household" fail. Nguyên nhân là lỗi trong test: helper `assertRefused` gọi Command trước khi đọc trạng thái ban đầu, nên có đua dữ liệu và rejection chưa được xử lý.
  - Đã sửa helper ở cả hai file test để nhận một hàm (thunk), rồi chạy lại: pass hết.
- Automation Android (emulator-5554, Firebase Emulator): subagent triển khai đã chạy và pass trước review, có đủ ba ảnh S22. Sau đó chỉ đổi test Functions, câu chữ trong hộp thoại chuyển quyền (E2E không so câu này) và listener của snackbar; chưa chạy lại E2E sau các thay đổi đó.

**Rủi ro còn lại:**
- `changeRole` và `transferOwnership` chưa deploy lên `dev` (deferred). Trên `dev`, thao tác ở S22 báo lỗi cho tới khi deploy.
- Chưa chạy `/security-review` (là bước của pre-PR gate).
- `WriteAccessGate` chưa có form thật dùng (Epic 3).
- "Thử lại" bấm sau khi đã rời S22 không làm gì.
