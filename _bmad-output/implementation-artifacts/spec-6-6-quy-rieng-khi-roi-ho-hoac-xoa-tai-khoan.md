---
title: 'Story 6.6: Quỹ riêng khi rời Hộ hoặc xoá tài khoản'
type: 'feature'
created: '2026-12-05'
status: 'done'
baseline_revision: 'e9399a5c69d1b455b8003d0f21210886375c2a13'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-6-context.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Spine AD-23 chưa liệt kê trường mới members/{uid}.past_membership_ids (chỉ Command ghi, Story 6.6).
    evidence: |-
      AD-23 trong ARCHITECTURE-SPINE.md liệt kê các trường của members/{uid} và ai ghi chúng. redeemInvite giờ ghi past_membership_ids khi vào lại Hộ (functions/src/commands/redeem_invite.ts), nhưng spine chưa nhắc trường này.
    location: >-
      _bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md (AD-23)
    severity: low
  - summary: >-
      leaveHouseholdBody nói Quỹ riêng "không ai xem hay khôi phục được", nhưng bản sao lưu máy chủ có thể còn giữ tới 14 ngày.
    evidence: |-
      deleteHouseholdKeepBody có nói bản sao lưu còn tối đa 14 ngày, còn leaveHouseholdBody (Story 2.7) thì không. Chuỗi này có từ trước, không phải do Story 6.6.
    location: >-
      lib/l10n/app_vi.arb:1190
    severity: low
---

<intent-contract>

## Intent

**Problem:** Phần máy chủ đã có từ trước: `leaveHousehold`/`removeMember` xoá hẳn vùng `private/{membership_id}` trong transaction của Command (Story 2.7, `end_membership.ts`), `deleteAccount` xoá nó trong job (Story 5.4), và hai màn xác nhận đã nhắc xuất file. Còn một lỗ hổng: khi người đó **vào lại Hộ**, `redeemInvite` ghi đè `members/{uid}` bằng `membership_id` mới. `fundOwnerNames` chỉ ánh xạ `membership_id` hiện tại ra tên, nên các Chuyển khoản cũ ở sổ chung tới/từ `pf:{membership_id cũ}` mất tên và hiện "Quỹ riêng của Thành viên khác", sai AC "phía Quỹ hiện Quỹ riêng của <tên>". Ngoài ra chưa có test nào chứng minh, từ đầu đến cuối, rằng Chuyển khoản ở sổ chung ở lại và vẫn tính vào Số dư sau khi membership kết thúc.

**Approach:** `redeemInvite` lưu các `membership_id` cũ của người vào lại trong `members/{uid}.past_membership_ids` (chỉ Command ghi). App đọc trường này vào `HouseholdMember.pastMembershipIds`, và `fundOwnerNames` ánh xạ cả ID hiện tại lẫn ID cũ ra tên. Phần còn lại là test: Functions (sổ chung ở lại), Rules (vùng cũ không ai đọc được), widget hai máy (nhãn, badge, Số dư, bộ chọn Đích), e2e (`removeMember` thật).

## Boundaries & Constraints

**Always:**
- **`redeemInvite` (`join: true`):** khi `members/{uid}` đã có và mang `membership_id` hợp lệ (`storedMembershipId`), document mới có `past_membership_ids` = danh sách cũ (chỉ giữ các phần tử là chuỗi hợp lệ, theo thứ tự) + `membership_id` cũ ở cuối, bỏ trùng. Không có ID cũ nào thì **không ghi** trường này: bộ khoá của lần vào đầu tiên giữ nguyên như test hiện có ở `redeem_invite.test.ts:229`. Cập nhật comment đầu file (bước 6).
- **Rules:** không đổi `firestore.rules`. `selfFields()` không có `past_membership_ids`, nên client không ghi được trường này. Thêm test để chứng minh điều đó.
- **App:**
  - `HouseholdMember` có thêm `pastMembershipIds` (`List<String>`, mặc định `const []`), gồm cả trong `==`/`hashCode`.
  - `memberFromData` đọc `past_membership_ids`: bỏ qua phần tử không phải chuỗi khác rỗng; sai kiểu thì coi như rỗng.
  - Hàm thuần mới `fundOwnerNamesOf(Iterable<HouseholdMember>)` trong `lib/domain/household/private_fund_targets.dart` trả map `membership_id → displayName` gồm `membershipId` hiện tại và mọi `pastMembershipIds`, của mọi member bất kể `status`. Nếu trùng ID thì ID hiện tại thắng.
  - Provider `fundOwnerNames` (`book_providers.dart`) dùng hàm này. Comment của provider và của `BookLabels` nhắc Story 6.6.
- `privateFundTargets` giữ nguyên: chỉ member `active`, theo `membershipId` hiện tại. ID cũ không bao giờ thành Đích.
- Xoá tài khoản: `display_name` đã thành "Thành viên cũ" ở máy chủ (AD-23), nên nhãn là "Quỹ riêng của Thành viên cũ" mà không cần thêm logic.
- `audit_log` và log chỉ mang ID (AD-15). `past_membership_ids` là ID, không phải tên.

**Never:**
- Không đổi cách xoá vùng riêng của `end_membership.ts`/`delete_account.ts` (ngoại lệ AD-5 đã ghi ở spec 2.7). Không chuyển Quỹ cho ai, không thêm đường khôi phục.
- Không mở quyền đọc `memberships` cho người khác. Không đổi `privateFundTargets`, `ledgerVisibility`, `balanceContribution`.
- Không đổi chuỗi ARB của hai màn xác nhận: chúng đã nhắc xuất file (`leaveHouseholdBody`, `deleteHouseholdKeepBody`). Chỉ thêm assertion vào test.
- Không migrate dữ liệu `dev` cũ (người vào lại trước story này không có `past_membership_ids`; `dev` chỉ có dữ liệu test, `prod` chưa phát hành).
- Không sửa `.github/`. Không deploy. Không chạy test trên `dev`/`prod`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Lan rời/bị xoá | Lan có Quỹ, Minh đã chuyển Techcombank → `pf:m-lan`, Lan chuyển Quỹ → Techcombank; `members/lan` `status: left` | Máy Minh: hai dòng "Techcombank → Quỹ riêng của Lan" / "Quỹ riêng của Lan → Techcombank" kèm badge; Số dư Techcombank giữ nguyên; không lộ gì của Quỹ | — |
| Lan xoá tài khoản | như trên, `display_name: 'Thành viên cũ'` | "Quỹ riêng của Thành viên cũ" | — |
| Lan vào lại | `membership_id: m-lan-2`, `past_membership_ids: [m-lan]`, chưa có Quỹ mới | Dòng cũ vẫn "Quỹ riêng của Lan"; bộ chọn Đích ở S11 không có hàng `m-lan` và không có nhóm "Quỹ riêng của Thành viên khác" | — |
| Lan vào lại và tạo Quỹ mới | như trên, `accepts_private_transfers: true` | Bộ chọn Đích chỉ có hàng `account-picker-member-m-lan-2` | — |
| Vào lại lần hai | đã có `past_membership_ids: [m1]`, `membership_id: m2` | `past_membership_ids: [m1, m2]` và `membership_id` mới | — |
| Dữ liệu hỏng | `past_membership_ids: 'x'` hoặc `[1, '', 'm1']` | `pastMembershipIds` = `[]` / `['m1']` | không ném lỗi |
| Client tự ghi | member tự `update` `past_membership_ids` | — | Rules từ chối |
| Vùng cũ sau khi vào lại | `members/lan.membership_id = m-lan-2`, còn document ở `private/m-lan` | — | Rules từ chối Lan và Chủ hộ đọc/ghi `private/m-lan` |

</intent-contract>

## Code Map

- `functions/src/commands/redeem_invite.ts` -- bước 6 (`writes.set(memberRef, {...})` ~238-249): đọc `member.get('membership_id')`, `member.get('past_membership_ids')`; comment đầu file 22-25. Hàm `storedMembershipId` ở `end_membership.ts:64` (dùng lại để lọc ID).
- `functions/src/commands/end_membership.ts`, `leave_household.ts`, `remove_member.ts`, `delete_account.ts` -- chỉ đọc. Vùng riêng bị xoá; `members/{uid}` ở lại (`delete_account.ts` 30-48, `FORMER_MEMBER_NAME` 107).
- `functions/test/redeem_invite.test.ts` -- khoá của lần vào đầu 229-239; test vào lại 536-570 (mở rộng: `past_membership_ids`, vào lại lần hai). `functions/test/remove_member.test.ts:275` -- test vào lại sau khi bị xoá (thêm assert `past_membership_ids`).
- `functions/test/support/members.ts` -- `seedHousehold` 68, `seedPrivateZone` 139, `privateZoneDocs` 157, `request` 29 (`authTime` cho `deleteAccount`). Cách gọi `deleteAccount` xem `functions/test/delete_account.test.ts` (dòng ~269 kiểm vùng riêng).
- `test/rules/firestore.test.ts` -- test `members` (tự ghi `selfFields`). `test/rules/ledger.test.ts:786` -- khuôn "membership ended in their old zone" (`household`, `ROLE_UIDS`, `membershipIdOf`, `newAccount`, `stored`, `dbOf`).
- `lib/domain/household/household_member.dart` -- `HouseholdMember` (thêm trường).
- `lib/data/firestore/firestore_members_repository.dart:263` -- `memberFromData`.
- `lib/domain/household/private_fund_targets.dart` -- thêm `fundOwnerNamesOf`; `privateFundTargets` giữ nguyên.
- `lib/presentation/book/book_providers.dart:730-750` -- provider `fundOwnerNames`. `lib/presentation/book/book_labels.dart` 26-42 (doc), `accountName` 76-82.
- Test sẵn có: `test/domain/household/household_member_test.dart`, `test/domain/household/private_fund_targets_test.dart`, `test/data/firestore/firestore_members_repository_test.dart`, `test/presentation/book/book_labels_test.dart:83`.
- Fixture hai máy: `test/support/private_fund_household.dart` (`PrivateFundHousehold.build`, `transferInId`/`transferOutId`, `bankBalance`, `privateTexts`). Khuôn widget: `test/presentation/privacy/private_fund_surfaces_test.dart` (`pumpMinh` 160, `_expectSealed` 102, S12 322-345, S24 392-408, S26 410-436). `pumpBook(members: FakeMembersRepository([...]))` (`test/support/book_harness.dart:204`, `test/support/fake_members_repository.dart` `testMembers` 28, `lanMembershipId`).
- Màn xác nhận: `test/presentation/household/members_screen_test.dart:659` (`leaveHouseholdBody`), `test/presentation/auth/delete_account_flow_test.dart:137-139` (`deleteHouseholdKeepBody`).
- e2e: `integration_test/app_test.dart` `_funds` (doc 2955-2981); Lan được thêm qua `_addSyncMember` 3219; bước `18g` 3286-3316; "Lan leaves again" bằng REST 3317-3319 (`_setStatus`, `_setMembershipStatus`); `_commandIsLoaded` 1354; `removeMemberCommand` (`firestore_members_repository.dart:83`); `FirebaseFunctions.instanceFor(region: functionsRegion)`; `_firestoreRest`, `_ownerHeaders`, `_readDocument` 2460 (mong 200).

## Tasks & Acceptance

**Execution:**
- `functions/src/commands/redeem_invite.ts` -- ghi `past_membership_ids` khi vào lại như Boundaries; cập nhật comment -- giữ tên cho `pf:` cũ.
- `functions/test/redeem_invite.test.ts`, `functions/test/remove_member.test.ts` -- vào lại: `past_membership_ids == [cũ]`; vào lại lần hai: `[m1, m2]`; phần tử hỏng bị bỏ; lần vào đầu không có trường -- AC 2.
- `functions/test/private_fund_exit.test.ts` (mới) -- describe "Story 6.6": với `leaveHousehold`, `removeMember` và `deleteAccount` (chạy cả job), seed vùng riêng có dữ liệu cùng một Chuyển khoản `households/{hid}/transactions/{id}` có `to_account_id: 'pf:{m}'` và một mục `history` của nó. Sau Command: `privateZoneDocs == []`, hai document sổ chung còn nguyên (cùng dữ liệu), `members/{uid}` còn (`deleteAccount`: `display_name == 'Thành viên cũ'`) -- AC 1 ở máy chủ.
- `test/rules/firestore.test.ts` -- member tự `update` `past_membership_ids` bị từ chối (cả khi kèm `display_name`) -- mỗi rule có test.
- `test/rules/ledger.test.ts` -- member đã vào lại (`membership_id` mới, `memberships` mới `active`, `memberships` cũ `removed`) bị từ chối đọc/ghi document còn sót ở vùng cũ; Chủ hộ cũng bị từ chối -- "không ai xem được".
- `lib/domain/household/household_member.dart`, `lib/data/firestore/firestore_members_repository.dart` -- trường `pastMembershipIds` và cách đọc -- dữ liệu cho nhãn.
- `lib/domain/household/private_fund_targets.dart`, `lib/presentation/book/book_providers.dart`, `lib/presentation/book/book_labels.dart` (chỉ doc) -- `fundOwnerNamesOf` và dùng nó trong provider -- nhãn đúng.
- `test/domain/household/household_member_test.dart`, `test/data/firestore/firestore_members_repository_test.dart`, `test/domain/household/private_fund_targets_test.dart` -- equality; đọc dữ liệu hỏng; `fundOwnerNamesOf` (ID hiện tại + cũ, mọi status, trùng ID); `privateFundTargets` không trả ID cũ hay member đã rời -- các dòng của matrix.
- `test/presentation/privacy/private_fund_after_exit_test.dart` (mới) -- dựng `PrivateFundHousehold`, `pumpBook` máy Minh với `FakeMembersRepository` cho bốn trạng thái của Lan (rời, xoá tài khoản, vào lại, vào lại + có Quỹ mới). Kiểm: dòng Sổ của `transferInId`/`transferOutId` có nhãn đúng và badge; S26 Techcombank Số dư `bankBalance`; S12 nhãn đúng; `_expectSealed` (chép helper hoặc rút gọn: không có chữ nào trong `privateTexts`); bộ chọn Đích ở S11 (tab Chuyển khoản) như matrix -- bề mặt người dùng của AC 1 và AC 2.
- `test/presentation/household/members_screen_test.dart`, `test/presentation/auth/delete_account_flow_test.dart` -- assert chuỗi nhắc xuất file (`leaveHouseholdBody` chứa "xuất ra file"; `deleteHouseholdKeepBody` hiện ở bước 1 của xoá tài khoản và chứa "xuất ra file") -- AC 1 "nhắc xuất file".
- `integration_test/app_test.dart` -- trong `_funds`, thay "Lan leaves again" (REST) bằng: nếu `_commandIsLoaded(removeMemberCommand)` thì gọi callable `removeMember` `{household_id, member_uid: _lanUid}`; kiểm REST: `private/{lanMembership}/accounts/{lanFundId}` và `transactions/{lanExpenseId}` trả 404, Chuyển khoản `pf:{lanMembership}` vẫn ở sổ chung; Sổ vẫn hiện `lanRowTitle` kèm badge; screenshot `18g2-member-removed-transfer-kept`. Không có Command thì giữ cách REST cũ. Cập nhật doc của `_funds` -- chỉ `flutter analyze` (batch).

**Acceptance Criteria:**
- Given Thành viên có Quỹ riêng với dữ liệu thật và Chuyển khoản vào/ra ở sổ chung, when `leaveHousehold`, `removeMember` hoặc `deleteAccount` chạy, then vùng `private/{membership_id}` rỗng, các document sổ chung còn nguyên, và máy của người khác vẫn hiện các dòng đó với "Quỹ riêng của <tên>" ("Quỹ riêng của Thành viên cũ" khi xoá tài khoản), Số dư phía bên kia không đổi.
- Given người đó vào lại bằng Lời mời mới, when có `membership_id` mới, then các dòng cũ vẫn mang tên họ, Quỹ cũ không đọc được (Rules) và không có trong bộ chọn Đích.
- Given thay đổi xong, when chạy `flutter analyze`, `check_imports`, lint và build của Functions, các test Dart, Functions và Rules của file đã đổi, then không lỗi và tất cả qua.

## Spec Change Log

## Review Triage Log

### 2026-12-05 — Review pass
- verdicts: 21 findings — high 0, medium 1, low 14, false 6, maybe-false 0
- findings:
  - `[low]` `[patch]` (blind) e2e `find.text(l10n.bookOthersPrivateFund)` không bao giờ fail vì nhãn dự phòng chỉ nằm trong tiêu đề dòng "… → …" — đã đổi sang `find.textContaining`.
  - `[medium]` `[patch]` (blind) e2e kiểm nhãn/badge và chụp `18g2` có thể chạy trước khi máy thấy Lan `removed` (`lanRowTitle` đã có sẵn trên màn hình) — đã thêm bước chờ `watchMembers(...).firstWhere(Lan removed)` (timeout 20 giây) rồi `pumpAndSettle` trước khi mở Sổ.
  - `[low]` `[reject]` (blind) Không có e2e nào cho đường vào lại Hộ — từng khâu đã có test: `redeemInvite` ghi trường, `memberFromData` đọc, widget test dựng nhãn. Một e2e vào lại cần đăng nhập Lan và dùng Lời mời, phức tạp hơn nhiều so với lợi ích.
  - `[low]` `[reject]` (blind) `private_fund_exit.test.ts` chỉ seed chiều vào (`to_account_id: pf:`) — Command xoá vùng riêng không đụng tới sổ chung theo chiều nào; ca vào lại đã có ở `remove_member.test.ts:275`. Thêm seed không bắt được lỗi nào thêm.
  - `[false]` `[reject]` (blind) Thiếu Rules test từ chối tạo Chuyển khoản vào `pf:{cũ}` khi người vào lại có `accepts_private_transfers` — `takesPrivateTransfers` đòi `memberships/{id}.status == 'active'`, mà membership cũ đã kết thúc. `ledger.test.ts:2529` (`t4`, `ENDED_ALIAS`, member đã rời vẫn `accepts`) đã chứng minh điều này.
  - `[low]` `[reject]` (blind) Rules test vào lại không tự ghi `memberships/{cũ}` — quyền vào vùng riêng kiểm `membership_id` hiện tại (`firestore.rules:1032`), nên test vẫn đúng. Chỉ là chuyện trình bày.
  - `[low]` `[reject]` (blind) Người vào lại trước 6.6 mất tên mãi mãi; có thể dựng lại từ `memberships where uid ==` — chỉ dữ liệu test trên `dev` bị ảnh hưởng (`prod` chưa phát hành), mà cách sửa thêm một truy vấn vào transaction.
  - `[low]` `[defer]` (blind) Spine AD-23 chưa liệt kê `members/{uid}.past_membership_ids` (chỉ Command ghi) — sửa tài liệu kiến trúc (hợp đồng kỹ thuật) nằm ngoài một phiên build; đã ghi vào `deferred`.
  - `[low]` `[reject]` (blind) `_screenTexts`/`_expectSealed` bị chép sang file test mới — cách sửa là tái cấu trúc sang `test/support/`, lớn hơn một chỉnh sửa trực tiếp; chưa có hại cụ thể.
  - `[false]` `[reject]` (blind) Client và server hiểu "ID hợp lệ" khác nhau — chỉ Command ghi `past_membership_ids` và luôn lọc bằng `storedMembershipId`; Rules cấm client ghi (`firestore.test.ts`). Client không bao giờ gặp ID có `/`.
  - `[false]` `[reject]` (blind) Hai member cùng có một ID cũ thì người sau thắng — mỗi membership là một UUID v7 riêng do `redeemInvite` sinh, nên không thể trùng giữa hai member.
  - `[low]` `[reject]` (blind) Trên máy của chính Lan sau khi vào lại, Chuyển khoản cũ hiện "Quỹ riêng của Lan" ở ngôi thứ ba — Quỹ đó đã bị xoá và không còn là của membership hiện tại, nên nhãn vẫn đúng sự thật. Không có spec nào yêu cầu khác.
  - `[false]` `[reject]` (blind) Sửa hoặc xoá Chuyển khoản còn lại sau khi Thành viên rời có thể bị Rules từ chối — `validSharedRefs` chỉ kiểm lại `to_account_id` khi trường đó đổi, và `creatorOrFundHolder` cho người tạo qua. S11 khoá Đích, nên sửa số tiền hay xoá mềm vẫn được.
  - `[low]` `[patch]` (blind) Dòng assert thêm vào `delete_account_flow_test.dart` trùng với `expect(body, contains('xuất ra file'))` có sẵn — đã xoá hai dòng thêm.
  - `[false]` `[reject]` (blind) `past_membership_ids` lớn lên không giới hạn — mỗi lần vào lại chỉ thêm một phần tử và cần Lời mời của Chủ hộ, còn rất xa giới hạn 1 MiB; Design Notes đã ghi rõ.
  - `[false]` `[reject]` (edge) Vào lại khi `membership_id` thiếu hoặc sai mà `past_membership_ids` có ID hợp lệ thì mất các ID cũ — không thể xảy ra: mọi đường ghi `members/{uid}` (`createHousehold`, `redeemInvite`) đều ghi `membership_id`, và `past_membership_ids` chỉ được ghi cùng một `membership_id` mới hợp lệ.
  - `[low]` `[patch]` (verification-gap, other) Giống phát hiện đầu: `find.text` không bao giờ fail — sửa cùng bản sửa `textContaining`.
  - `[low]` `[reject]` (intent) Chỉ đường `removeMember` chạy qua Command thật và giao diện thật — rời Hộ và xoá tài khoản có test Functions, còn bề mặt có widget test. Một e2e cho mỗi đường thoát là phức tạp thêm, không đáng.
  - `[low]` `[defer]` (intent) `leaveHouseholdBody` ghi "không ai … khôi phục được", trong khi bản sao lưu máy chủ có thể còn tới 14 ngày (`deleteHouseholdKeepBody` có nói điều này) — đây là chuỗi có từ Story 2.7, không do story này gây ra; đã ghi vào `deferred`.
  - `[low]` `[patch]` (intent) Dòng `delete_account_flow_test.dart` thừa — giống phát hiện ở trên, cùng một lần xoá.
  - `[low]` `[reject]` (intent) Người vào lại trước 6.6 không được bù tên — giống phát hiện ở trên: chỉ ảnh hưởng `dev`, và spec loại trừ việc migrate.

## Design Notes

- **Vì sao `past_membership_ids` trên `members/{uid}`:** người khác chỉ đọc được `members` (`memberships` chỉ chủ của nó đọc). ID membership vốn đã lộ ở bí danh `pf:` trên sổ chung, nên trường này không lộ thêm gì. Trường chỉ dài thêm một phần tử mỗi lần vào lại.
- Ví dụ sau hai lần vào lại: `{membership_id: 'm3', past_membership_ids: ['m1', 'm2'], ...}`, và `fundOwnerNamesOf` cho `{m3: 'Lan', m1: 'Lan', m2: 'Lan'}`.
- **Batch mode:** chỉ chạy test của file đã đổi; không chạy integration test hay full suite. Golden: không có màn nào đổi giao diện, nên không cập nhật.

## Verification

**Commands:**
- `dart run build_runner build` -- expected: không lỗi (provider đổi thân hàm)
- `dart format --output=none --set-exit-if-changed <các file .dart đã đổi>` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test test/domain/household/household_member_test.dart test/domain/household/private_fund_targets_test.dart test/data/firestore/firestore_members_repository_test.dart test/presentation/book/book_labels_test.dart test/presentation/privacy/private_fund_after_exit_test.dart test/presentation/household/members_screen_test.dart test/presentation/auth/delete_account_flow_test.dart` -- expected: qua
- `npm --prefix functions run lint` và `npm --prefix functions run build` -- expected: không lỗi
- trong `functions/`: `node --test test/redeem_invite.test.ts`, `node --test test/remove_member.test.ts`, `node --test test/private_fund_exit.test.ts` (Emulator đang chạy) -- expected: qua
- trong `test/rules/`: `node --test --test-concurrency=1 firestore.test.ts` và `ledger.test.ts` -- expected: qua
- `flutter test` (full), `npm --prefix functions test`, `npm --prefix test/rules test` -- deferred: script batch chạy ngay sau phiên
- `flutter test integration_test --flavor dev` (Android) và web -- deferred to epic QA (batch mode: chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

**Tóm tắt:**
- Phần máy chủ đã có từ trước (Story 2.7, 5.4): `leaveHousehold`, `removeMember` và `deleteAccount` xoá hẳn vùng `private/{membership_id}`. Hai màn xác nhận đã nhắc xuất file. Story này thêm test chứng minh các điều đó từ đầu đến cuối.
- Lỗ hổng duy nhất đã sửa: khi Thành viên vào lại Hộ, `redeemInvite` cấp `membership_id` mới, nên các Chuyển khoản cũ tới/từ `pf:{membership_id cũ}` mất tên và hiện "Quỹ riêng của Thành viên khác".
  - Giờ `redeemInvite` lưu các ID cũ vào `members/{uid}.past_membership_ids` (chỉ Command ghi).
  - App đọc trường này vào `HouseholdMember.pastMembershipIds`.
  - `fundOwnerNamesOf` ánh xạ cả ID hiện tại lẫn ID cũ ra tên. Bộ chọn Đích vẫn chỉ dùng membership hiện tại.

**File đã đổi:**
- `functions/src/commands/redeem_invite.ts` -- ghi `past_membership_ids` khi vào lại (hàm `pastMembershipIdsOf`), cập nhật comment.
- `functions/test/redeem_invite.test.ts`, `functions/test/remove_member.test.ts` -- test vào lại, vào lại lần hai, dữ liệu hỏng, lần vào đầu không có trường.
- `functions/test/private_fund_exit.test.ts` (mới) -- ba Command: vùng riêng rỗng; Chuyển khoản `pf:` và Lịch sử ở sổ chung còn nguyên; `members/{uid}` còn (xoá tài khoản thì tên là "Thành viên cũ").
- `test/rules/firestore.test.ts` -- client không ghi được `past_membership_ids`.
- `test/rules/ledger.test.ts` -- sau khi vào lại, cả người đó lẫn Chủ hộ đều bị từ chối ở vùng cũ.
- `lib/domain/household/household_member.dart`, `lib/data/firestore/firestore_members_repository.dart` -- trường `pastMembershipIds` và cách đọc.
- `lib/domain/household/private_fund_targets.dart`, `lib/presentation/book/book_providers.dart`, `lib/presentation/book/book_labels.dart` -- `fundOwnerNamesOf` và dùng nó trong provider; doc.
- `test/domain/household/household_member_test.dart`, `test/domain/household/private_fund_targets_test.dart`, `test/data/firestore/firestore_members_repository_test.dart` -- unit test.
- `test/presentation/privacy/private_fund_after_exit_test.dart` (mới) -- máy Minh với năm trạng thái của Lan (rời, bị xoá, xoá tài khoản, vào lại, vào lại và có Quỹ mới). Kiểm nhãn và badge ở Sổ, S26 và S12; Số dư Techcombank không đổi; không lộ gì của Quỹ; bộ chọn Đích ở S11.
- `integration_test/app_test.dart` -- `_funds` gọi `removeMember` thật khi Command có mặt. Kiểm vùng riêng 404 và Chuyển khoản `pf:` còn ở sổ chung; chờ máy thấy Lan `removed` rồi mới kiểm nhãn và badge ở Sổ; screenshot `18g2-member-removed-transfer-kept`.

**Review:** 21 phát hiện (high 0, medium 1, low 14, false 6).
- **Đã sửa (3 nhóm):**
  - e2e kiểm nhãn trước khi máy thấy Lan bị xoá (medium).
  - e2e dùng `find.text` nên không bao giờ fail (low, hai reviewer cùng báo).
  - Dòng assert thừa ở `delete_account_flow_test.dart` (low, hai reviewer cùng báo).
- **Hoãn (2), đã ghi vào `deferred`:**
  - Spine AD-23 chưa liệt kê `past_membership_ids`.
  - `leaveHouseholdBody` nói "không ai khôi phục được" nhưng không nhắc bản sao lưu 14 ngày. Chuỗi này có từ Story 2.7.
- **Bác bỏ:** lý do từng mục ở Review Triage Log.
  - low: không có e2e vào lại; chỉ seed chiều vào; Rules test không tự ghi `memberships` cũ; người vào lại trước 6.6 không được bù tên (hai lần); helper test bị chép; nhãn ngôi thứ ba trên máy Lan; chỉ `removeMember` có e2e.
  - false: Rules `pf:{cũ}` đã có test `t4`; client và server hiểu "ID hợp lệ" khác nhau; trùng ID cũ giữa hai member; sửa Chuyển khoản sau khi Thành viên rời; danh sách lớn lên không giới hạn; mất ID khi `membership_id` thiếu.
- **Follow-up review:** `false`. Lượt này chỉ sửa 1 medium và 2 low, không có high.

**Verification:**
- `dart run build_runner build`, `dart format`, `flutter analyze` (No issues found), `check_imports` (OK): qua, chạy lại sau khi sửa theo review.
- `flutter test` trên 7 file của spec: 219 test qua, chạy lại sau khi sửa theo review.
- `npm --prefix functions run lint` và `build`: qua.
- Functions trên Emulator (`redeem_invite`, `remove_member`, `private_fund_exit`): 81/81 qua.
- Rules (`firestore.test.ts`, `ledger.test.ts`): 379/379 qua.
- Lượt sửa theo review chỉ đổi file Dart, nên các test Functions và Rules không chạy lại.
- Full suite: để script batch chạy. Automation test Android/web: deferred to epic QA, chỉ kiểm bằng `flutter analyze`.

**Rủi ro còn lại:**
- Bước e2e mới (`removeMember` thật, chờ members stream) mới chỉ qua `flutter analyze`; epic QA sẽ là lần chạy thật đầu tiên.
- Những người đã vào lại trước story này (chỉ có trên `dev`) không có `past_membership_ids`, nên Chuyển khoản cũ của họ vẫn hiện "Quỹ riêng của Thành viên khác".
