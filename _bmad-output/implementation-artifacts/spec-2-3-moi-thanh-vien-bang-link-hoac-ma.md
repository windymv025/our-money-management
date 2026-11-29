---
title: 'Story 2.3: Mời Thành viên bằng link hoặc mã'
type: 'feature'
created: '2026-11-29'
baseline_revision: '1c1f8e622d085119bbe0ee5cb74bb490ce475bbf'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Bản Android `prod` chưa có origin web nên Lời mời tạo trên Android prod chỉ có mã, không có link, cho tới khi chốt tên miền (Q1).
    evidence: |-
      `webOriginOf(Flavor.prod)` trả `null` khi không có `--dart-define=WEB_ORIGIN`; epics.md ghi Q1 (tên app, tên miền) còn mở, chốt trước Epic 5; Cloudflare hiện chỉ có worker `ourmoney-dev`. Bản web prod dùng origin của trang nên vẫn có link. Sửa cần quyết định sản phẩm (tên miền) và cấu hình build prod, không nằm trong repo.
    location: >-
      lib/app/flavor.dart (webOriginOf); docs/firebase-environments.md (Invite links)
    severity: low
---

<intent-contract>

## Intent

**Problem:** Tab Hộ hiện chỉ có empty state và một dòng "Cài đặt"; màn "Hộ & Thành viên" (S21) mới là empty state; chưa có Lời mời, Rules cho `households/{hid}/invites` chưa có (đang bị từ chối như đường dẫn lạ), nên Chủ hộ chưa mời được ai.

**Approach:** Hub S20 thành danh sách các mục đã có màn theo thứ tự UX-DR121. S21 hiện Thành viên `active` cho mọi Vai trò; riêng Chủ hộ (quyền `manage_members`) có "Tạo Lời mời" → chọn Người ghi/Người xem → app ghi `invites/{id}` (mã ngẫu nhiên 140 bit) → chờ máy chủ xác nhận → hiện link + mã và mở bảng chia sẻ của hệ thống; danh sách Lời mời đang chờ có hạn còn lại và "Thu hồi". Rules chỉ cho Chủ hộ tạo, đọc, thu hồi; có test Emulator. Nhận Lời mời (`redeemInvite`, route `/join`) là Story 2.4.

## Boundaries & Constraints

**Always:**
- Lời mời do client ghi qua Rules (không có Command tạo Lời mời trong danh sách AD-5); ID là UUID v7 (`newId()`), mã sinh bằng `Random.secure()`.
- Hình dạng document lúc tạo, đúng và đủ: `id` (= ID document), `code` (28 ký tự Crockford base32 viết hoa `0-9A-HJKMNP-TV-Z`, 140 bit), `role` (`editor` | `viewer`), `created_by` (uid người tạo), `created_at` và `server_updated_at` (`serverTimestamp`). Thu hồi chỉ thêm `revoked_at` (`serverTimestamp`) + `server_updated_at`. `used_at`/`used_by` chỉ Command 2.4 ghi.
- Hạn 7 ngày [ASSUMPTION] là giá trị suy ra `created_at + inviteLifetime` (hằng `Duration(days: 7)` trong domain), không lưu `expires_at`. Lời mời "đang chờ" = có `created_at`, chưa `used_at`, chưa `revoked_at`, `now < created_at + 7 ngày`.
- Tạo Lời mời cần mạng: link + mã chỉ hiện sau khi máy chủ xác nhận lần ghi (chờ tối đa `inviteAckTimeout` = 10 giây). Quá hạn chờ → báo "Cần mạng để tạo Lời mời" + "Thử lại" và xếp hàng một lần thu hồi chính Lời mời đó, để Lời mời không bao giờ hiệu lực mà Chủ hộ không biết.
- Quyền theo `CurrentHousehold.can(HouseholdPermission.manageMembers)`; không có quyền thì nút **ẩn** (không mờ) và app không lắng nghe `invites` (Rules sẽ từ chối).
- Chuỗi giao diện chỉ qua ARB `vi` + `en`; domain thuần Dart, trả `Result<T, Failure>`; chỉ `data/` import Firestore; `share_plus` chỉ import ở `lib/app/`.
- Log, báo lỗi không chứa mã mời, link, tên Hộ hay tên Thành viên (chỉ mã lỗi).

**Never:**
- Không làm `redeemInvite`, route `/join`, S4, "Tham gia bằng mã" (2.4); S22, đổi Vai trò, chuyển quyền (2.6); Rời Hộ/Xoá Hộ cuối S21 (2.7/Epic 5); giới hạn Gói khi mời (P3); Thành viên trẻ em (P2); offline-banner (2.8).
- Không thêm Command, không đổi `createHousehold`/`requireHouseholdPermission`, không thêm index Firestore.
- Không xoá cứng Lời mời từ client (thu hồi là soft, `delete` luôn bị từ chối).
- Không deploy gì; không chạy test trên `dev`/`prod`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tạo, có mạng | Chủ hộ chọn Người ghi | ghi `invites/{id}` đúng hình dạng; hiện link `<origin>/join/<code>` + mã dạng `XXXX-XXXX-…` (7 nhóm 4); mở bảng chia sẻ một lần với lời nhắn chứa tên Hộ, Vai trò, link, mã, "hết hạn sau 7 ngày" | — |
| Tạo, mất mạng | ghi không được xác nhận trong 10 giây | không hiện link/mã; "Cần mạng để tạo Lời mời" + "Thử lại"; đã xếp hàng `revoked_at` cho Lời mời đó | `NetworkRequiredFailure` |
| Tạo, bị từ chối | Rules trả `permission-denied` (vd. vừa mất quyền Chủ hộ) | thông điệp `failureMessage` | `PermissionDeniedFailure`, báo lỗi chỉ mã |
| Chia sẻ không mở được | sharer trả `false` hoặc ném lỗi (web không có Web Share) | link + mã vẫn hiện; snackbar "Không mở được bảng chia sẻ…"; nút "Sao chép" chép lời nhắn | — |
| Không có origin | Android `prod`, không có `--dart-define=WEB_ORIGIN` | chỉ hiện mã, lời nhắn chỉ có mã | — |
| Hạn còn lại | còn ≥ 24 giờ / < 24 giờ | "Còn {n} ngày" (n = làm tròn lên theo ngày) / "Còn {n} giờ" (làm tròn lên, tối thiểu 1) | — |
| Lọc danh sách chờ | đã dùng, đã thu hồi, quá hạn (đúng mốc 7 ngày tính là hết), `created_at` null | không hiện; còn lại sắp mới nhất trước | — |
| Thu hồi | Chủ hộ bấm "Thu hồi" → xác nhận | Lời mời biến mất khỏi danh sách; máy chủ xác nhận → snackbar "Đã thu hồi Lời mời"; quá 10 giây → "Lời mời sẽ bị thu hồi khi có mạng" | lỗi khác → `failureMessage` |
| Người ghi / Người xem / Người ghi tạm khoá | mở S21 | thấy danh sách Thành viên; không có "Tạo Lời mời", phần Lời mời, "Thu hồi"; không có listener `invites` | — |
| Vai trò đổi khi đang mở S21 | owner → viewer | phần Lời mời và nút tạo biến mất ngay | — |
| Danh sách Thành viên | member `active`/`left`/`removed`, `display_name` null | chỉ `active`; Chủ hộ trước, rồi Người ghi, Người xem, cùng nhóm theo tên; mình có hậu tố "(Bạn)"; tên null → "Thành viên chưa đặt tên" | lỗi đọc → câu "Không tải được…" |

</intent-contract>

## Code Map

- `lib/presentation/shell/destination_page.dart` -- `DestinationPage{destination, body}`; `_emptyBody` (:121-151) đặt `HubLinkRow(settings)` dưới empty state của Hộ; `HubLinkRow` (:154), `hubLinkRowMinHeight` (:203). Hub mới thay nhánh này.
- `lib/presentation/shell/app_destination.dart` -- `AppDestination` (`householdMembers` = `/household/members`, `settings`), `sidebarItems` đã có "Hộ & Thành viên", `sidebarDestinationFor` (`/household` chọn `householdMembers`). Không đổi.
- `lib/app/router.dart:133-158` -- nhánh tab: `body: tab == home ? homeBody : null`; con: `settings ? SettingsScreen : DestinationPage(destination: child)`. Thêm body cho `household` và `householdMembers`.
- `lib/domain/household/household.dart` -- `HouseholdRole` (`wireName`/`fromWire`), `MemberStatus`, `CurrentHousehold.can` (:165). `permissions.dart` -- `HouseholdPermission.manageMembers` (chỉ owner).
- `lib/domain/household/household_repository.dart` -- khuôn port (`Stream`, `Future<Result<void, Failure>>`). `lib/domain/core/{result,failure,ids}.dart` -- `Result`/`Ok`/`Err`, `NetworkRequiredFailure`, `PermissionDeniedFailure`, `InvalidDataFailure`, `SyncRejectedFailure`; `newId()` UUID v7.
- `lib/data/firestore/firestore_household_repository.dart` -- khuôn adapter: hằng `householdsCollection`/`membersCollection` (:17-33), `householdFailureFromCode` (:41), báo lỗi chỉ mã (`HouseholdReadFailedError`), constructor nhận `reporter`, `firestore`; `command_errors.dart` (`commandNetworkErrorCodes`).
- `lib/app/providers.dart` -- `householdRepositoryProvider` (:93, throw tới khi override), `currentHouseholdProvider` (:128), `authStateProvider` (uid), `appClockProvider` (:181), `linkOpenerProvider` (:188, khuôn typedef + override trong test), `isWebProvider` (:63), `flavorProvider`. `lib/app/bootstrap.dart:132` -- chỗ override adapter thật. `lib/app/flavor.dart` -- `Flavor`, `applicationIdOf`.
- `lib/presentation/household/household_identity.dart` -- `shownHouseholdOf`, `roleLabel(l10n, role)`. `lib/presentation/common/{confirm_dialog,empty_state,failure_message}.dart`; `theme/motion.dart` `showAppModalBottomSheet` (:157); `household/create_household_screen.dart:212` `CreateHouseholdErrorBanner` (khuôn banner + "Thử lại" = `l10n.authTryAgain`); snackbar gọi thẳng `ScaffoldMessenger`; token `AppSpacing`, `AppTypography`, `context.appColors`.
- `firestore.rules` -- helper `isActiveMember` (:58), `isHouseholdOwner` (:67), `stampedNow` (:74), `changedKeys` (:78); comment FR-5 (:16-35); `members` (:189) list cho Thành viên active; thêm `invites` cạnh `categories` (:254).
- `test/rules/roles.ts` -- `expectRoleAccess(testEnv, {prefix, allowed, attempt({actor, uid, hid, db}), seed?(admin, hid)})`, tập `OWNER_ONLY` (= `manage_members`), `NOBODY`, `ROLE_UIDS`. `test/rules/firestore.test.ts` -- `UNMATCHED_DOCUMENTS` có `households/h1/invites/i1` (:55, phải bỏ); bảng `role table (Story 2.2)` (:800, mảng `cases`).
- `test/support/shell_harness.dart:41,89` (`pumpShell`, overrides), `test/support/fake_auth_service.dart:~277` (override toàn app), `test/support/fake_household_repository.dart` (`testHousehold`, `testClock`, `testNow`, `FakeHouseholdRepository.owner/emit/householdAnswer`) -- thêm fake mới và override mặc định.
- Test đang chờ hub/S21 empty: `test/presentation/shell/app_shell_test.dart` (:529, :547 `/household/members`, :694, :771), `test/presentation/settings/settings_screen_test.dart:110`, `test/presentation/shell/layout_stress_test.dart`; golden `create_household_compact` là khuôn golden (`goldens/${Platform.operatingSystem}/…`, linux sinh trong WSL như các story trước).
- `integration_test/app_test.dart` -- overrides (:146-181); vòng ba tab (:450-460, `09-household` dùng `_expectEmptyState`); quay lại tab Hộ sau `_setRole(owner)` (:519-524); hàng "Cài đặt" (:562-574); `_firestoreRest` (:953), `_ownerHeaders` (:959), `_pumpUntilFound`, `_tap`, `_expectEmptyState` (:1116).

## Tasks & Acceptance

**Execution:**
- `pubspec.yaml` -- thêm `share_plus` (bản mới nhất hợp Flutter 3.50.1, ghim đúng phiên bản như các gói khác) -- bảng chia sẻ hệ thống trên Android và Web Share.
- `lib/domain/household/invite.dart` -- tạo: `inviteLifetime`, `inviteAckTimeout` (10 s), `inviteCodeLength` (28), `generateInviteCode(Random)`, `formatInviteCode` (7 nhóm 4, `-`), `inviteLink(Uri origin, String code)` → `<origin>/join/<code>`, `Invite{id, role, createdAt?, revokedAt?, usedAt?}` + `expiresAt`, `isPendingAt(now)`, `pendingInvites(list, now)` (lọc + sắp mới nhất trước), `InviteRemaining` (ngày/giờ theo bảng I/O), `enum WriteAck {confirmed, queued}`.
- `lib/domain/household/household_member.dart` -- tạo: `HouseholdMember{uid, displayName?, role, status}`, `membersForDisplay(list)` (chỉ active, thứ tự owner→editor→viewer rồi tên).
- `lib/domain/household/members_repository.dart` -- tạo port `HouseholdMembersRepository`: `watchMembers(hid)`, `watchInvites(hid)`, `createInvite(NewInvite)` → `Result<void, Failure>`, `revokeInvite({householdId, inviteId})` → `Result<WriteAck, Failure>`.
- `lib/domain/household/invite_use_cases.dart` -- tạo `CreateInvite` (từ chối role `owner` bằng `InvalidDataFailure`; sinh `id` + `code`, inject được `newId`/`Random`; trả `CreatedInvite{id, code, role}`) và `RevokeInvite`.
- `lib/data/firestore/firestore_members_repository.dart` -- tạo adapter: hằng `invitesCollection`; hàm thuần `inviteFromData`, `memberFromData` (giá trị lạ → bỏ qua), `newInviteData`; snapshot dùng `ServerTimestampBehavior.estimate`; `awaitServerAck(write, timeout)` thuần (timeout → `queued`/`NetworkRequired`, `permission-denied` → `PermissionDeniedFailure`, mã mạng → `NetworkRequiredFailure`, khác → `SyncRejectedFailure` + báo lỗi chỉ mã); `createInvite` timeout thì xếp hàng `revoked_at` rồi trả `NetworkRequiredFailure`.
- `lib/app/flavor.dart` -- `webOriginOf(Flavor, {String define})`: `WEB_ORIGIN` nếu có; `dev` → `https://ourmoney-dev.minhvuongpham025.workers.dev`; `prod` → `null` (tên miền còn mở, Q1).
- `lib/app/providers.dart` -- `membersRepositoryProvider` (throw tới khi override), `typedef TextSharer = Future<bool> Function(String text)` + `textSharerProvider` (`SharePlus`, lỗi/`unavailable` → `false`), `inviteLinkOriginProvider` (web: origin của trang; khác: `webOriginOf(flavor)`); `lib/app/bootstrap.dart` -- override adapter thật.
- `lib/presentation/household/household_hub.dart` -- tạo body hub: `HubLinkRow` cho `householdMembers`, `settings` (danh sách hằng theo thứ tự UX-DR121, comment ghi mục chưa có màn bị bỏ); `destination_page.dart` -- bỏ nhánh hub trong `_emptyBody`, sửa doc.
- `lib/presentation/household/members_screen.dart` + `members_providers.dart` -- tạo body S21 và provider (`householdMembersProvider`, `pendingInvitesProvider` chỉ lắng nghe khi `can(manageMembers)`, controller `@riverpod` tạo/thu hồi): danh sách Thành viên; nếu Chủ hộ: nút "Tạo Lời mời" → sheet chọn Vai trò (Người ghi "Xem sổ và ghi Giao dịch", Người xem "Chỉ xem sổ") → đang tạo → kết quả (link nếu có origin, mã định dạng, "dùng một lần, hết hạn sau 7 ngày", "Chia sẻ", "Sao chép", "Xong"), tự mở chia sẻ một lần; banner lỗi + "Thử lại"; phần "Lời mời đang chờ" (Vai trò, hạn còn lại, "Thu hồi" → `ConfirmDialog` nêu hậu quả) hoặc câu trống.
- `lib/app/router.dart` -- `household` → body hub; `householdMembers` → body S21.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới (có `@description` ở vi; plural cho ngày/giờ; lời nhắn chia sẻ có và không có link).
- `firestore.rules` -- `match /invites/{inviteId}`: `get, list` nếu `isHouseholdOwner`; `create` nếu owner + `keys()` đúng và đủ 6 trường + `id == inviteId` + `code` khớp regex 28 ký tự + `role in ['editor','viewer']` + `created_by == auth.uid` + `created_at == request.time` + `stampedNow()`; `update` nếu owner + chưa `revoked_at`/`used_at` (`get(…, null) == null`) + `changedKeys().hasOnly(['revoked_at','server_updated_at'])` + `revoked_at == request.time` + `stampedNow()`; `delete: false`. Cập nhật comment FR-5 (invites = `manage_members`).
- `test/rules/firestore.test.ts` -- bỏ `invites/i1` khỏi `UNMATCHED_DOCUMENTS`; describe `households/{hid}/invites/{id} (Story 2.3)`: owner hợp lệ được tạo/đọc/list/thu hồi; từ chối từng vi phạm (role `owner`/lạ, mã sai độ dài/ký tự `I`/`O`/thường, `created_by` người khác, thiếu/thừa trường, `used_at` lúc tạo, `created_at` không phải giờ máy chủ, `id` lệch, thiếu `server_updated_at`; thu hồi lần hai, thu hồi Lời mời đã dùng, đổi `role`/`code`, `revoked_at` không phải giờ máy chủ, xoá); thêm vào `cases` bảng Vai trò: get, list, create, revoke → `OWNER_ONLY`, delete → `NOBODY` (seed một Lời mời qua `seed`).
- `test/domain/household/invite_test.dart`, `household_member_test.dart`, `invite_use_cases_test.dart` -- mọi dòng bảng I/O phía domain: mã 28 ký tự đúng bảng chữ, dùng `Random` truyền vào, 1.000 mã khác nhau; định dạng; link; mốc hết hạn đúng 7 ngày; hạn còn lại ngày/giờ; lọc/sắp; thứ tự Thành viên, "(Bạn)" không ở domain; use case từ chối owner, truyền đúng `NewInvite`, chuyển lỗi.
- `test/data/firestore/firestore_members_repository_test.dart` -- parse document (thiếu/lạ), `newInviteData` đủ 6 trường, `awaitServerAck` (xác nhận, timeout với `fakeAsync`, từng mã lỗi).
- `test/support/fake_members_repository.dart` + `shell_harness.dart`, `fake_auth_service.dart` -- fake (emit members/invites, ghi lại lời gọi, đặt kết quả), override mặc định, `textSharer` và origin giả.
- `test/presentation/household/household_hub_test.dart`, `members_screen_test.dart` -- hub đúng thứ tự, chạm mở đúng màn; S21 theo Vai trò (owner/editor/viewer/editor khoá), luồng tạo (fake nhận role đúng, link + mã hiện, sharer được gọi một lần với lời nhắn chứa link và mã), mất mạng + "Thử lại", share thất bại + "Sao chép" (Clipboard), không origin → chỉ mã, thu hồi (xác nhận, confirmed/queued), đổi Vai trò khi đang mở, expanded qua sidebar, 360 px + chữ 200% không overflow, vi/en; golden `members_compact` (owner, một Lời mời chờ, sáng, vi) windows + linux. Cập nhật các test đang chờ empty state của hub/S21 (Code Map).
- `integration_test/app_test.dart` -- override `membersRepositoryProvider` (adapter thật) và `textSharerProvider` (ghi lại lời nhắn); `09-household` kiểm hub; sau khi về tab Hộ (owner): mở "Hộ & Thành viên", thấy mình "(Bạn)" + "Chủ hộ", tạo Lời mời Người ghi, chờ mã hiện, lời nhắn được chia sẻ chứa mã, ảnh `09c-invite`; REST (`_ownerHeaders`) thấy `invites/{id}` với `code`, `role: editor`, `created_by`; đóng sheet, danh sách chờ có "Còn 7 ngày", ảnh `09d-pending-invites`; "Thu hồi" → xác nhận → danh sách trống, REST thấy `revoked_at`; quay lại hub rồi đi tiếp như cũ (`_expectEmptyState(household)` đổi thành kiểm hub).

**Acceptance Criteria:**
- Given tab Hộ trên compact, when mở, then thấy đúng hai dòng theo thứ tự "Hộ & Thành viên", "Cài đặt" (các mục khác chưa có màn nên không hiện); trên expanded mục sidebar "Hộ & Thành viên" mở S21.
- Given Chủ hộ ở S21 có mạng, when "Tạo Lời mời" → Người ghi, then Emulator có `invites/{id}` đúng hình dạng với mã 28 ký tự, S21 hiện link + mã, bảng chia sẻ mở một lần, và Lời mời hiện trong danh sách chờ với "Còn 7 ngày".
- Given Lời mời đang chờ, when Chủ hộ "Thu hồi" và xác nhận, then document có `revoked_at` giờ máy chủ và Lời mời rời danh sách ngay.
- Given Người ghi, Người xem hoặc Người ghi tạm khoá mở S21, when xem, then thấy danh sách Thành viên và không có nút tạo, phần Lời mời, nút thu hồi.
- Given Rules `invites` trên Emulator, when mỗi người thử của `roles.ts` đọc, list, tạo, thu hồi, xoá, then chỉ Chủ hộ được đọc/list/tạo/thu hồi, không ai xoá được, và mọi vi phạm hình dạng đều bị từ chối.
- Given automation test Android trên Emulator, when chạy luồng Chủ hộ, then tạo và thu hồi Lời mời thành công, có ảnh `09c-invite` và `09d-pending-invites`.

## Spec Change Log

## Review Triage Log

### 2026-11-30 — Review pass
- verdicts: 43 findings — high 0, medium 4, low 33, false 6, maybe-false 0
- findings:
  - `[low]` `[patch]` (Blind) Mã do client chọn nên hai Hộ có thể giữ cùng một mã; 2.4 tra theo `code` có thể ra hai Lời mời — thêm comment ở khối `invites` của `firestore.rules`: `redeemInvite` phải từ chối mã khớp hơn một Lời mời; Command không bao giờ ghi `null` vào các trường thời gian.
  - `[low]` `[reject]` (Blind) Mã nằm trong path URL (`/join/<mã>`) nên vào log Cloudflare/lịch sử trình duyệt — log chỉ người vận hành thấy, mã dùng một lần và hết hạn sau 7 ngày; đổi sang fragment dời độ phức tạp sang 2.4.
  - `[low]` `[reject]` (Blind) Danh sách chờ không tự làm mới khi Lời mời hết hạn lúc S21 đang mở, hạn âm hiện "Còn 1 giờ" — chỉ xảy ra khi màn mở liên tục qua đúng mốc hết hạn mà không có snapshot mới; provider autoDispose lọc lại khi vào lại màn; sửa cần thêm timer.
  - `[low]` `[patch]` (Blind) Lỗi đọc Lời mời hiện câu "Không tải được danh sách Thành viên." — thêm chuỗi `pendingInvitesLoadFailed`, `invitesError` cho fake và widget test (nhóm với dòng VG tương ứng).
  - `[low]` `[reject]` (Blind) Thu hồi đua với máy khác hoặc 2.4 ra `permission-denied`, bị báo lỗi và hiện thông điệp chung — hiếm trong một gia đình; phân biệt cần đọc lại document, thêm nhánh.
  - `[medium]` `[patch]` (Blind) Trên web, tự mở chia sẻ sau khi máy chủ xác nhận nằm ngoài user activation nên `navigator.share` thường ném lỗi và sheet hiện "Không mở được bảng chia sẻ…" — tự chia sẻ thất bại thì không hiện thông báo; chỉ lần bấm "Chia sẻ" thất bại mới hiện; có test cả hai.
  - `[low]` `[reject]` (Blind) Sắp tên theo mã ký tự nên tên bắt đầu bằng Đ/Á đứng sau Z — chỉ ảnh hưởng thứ tự của vài Thành viên; sửa cần bảng gập dấu.
  - `[low]` `[reject]` (Blind) `_timeOf` đọc `null` đã lưu như giờ đang chờ máy chủ — Rules cấm client ghi `null`, chưa Command nào ghi các trường này; ràng buộc cho 2.4 đã ghi vào comment Rules (dòng đầu).
  - `[medium]` `[patch]` (Blind) Nhánh quá hạn của `createInvite` (xếp hàng thu hồi) không có test — thêm test bằng fake Firestore + `fakeAsync`: quá hạn → `NetworkRequiredFailure` và đúng một update `revoked_at` trên cùng Lời mời; xác nhận → không update (nhóm với dòng VG tương ứng).
  - `[low]` `[reject]` (Blind) Spec ghi `unavailable` → `false` và `ServerTimestampBehavior.estimate`, code khác — sửa là sửa spec; code đúng (share_plus web trả `unavailable` cả khi chia sẻ thành công; listener `cloud_firestore` không có estimate); ghi ở Auto Run Result.
  - `[low]` `[patch]` (Blind) `WEB_ORIGIN` không được ghi tài liệu, không kiểm định dạng, host workers.dev viết cứng — thêm mục "Invite links (Story 2.3)" vào `docs/firebase-environments.md`; phần kiểm định dạng bị loại (dòng Edge tương ứng).
  - `[false]` `[reject]` (Blind) Lời mời chưa xác nhận hiện tạm trong danh sách; app bị tắt trước 10 giây thì Lời mời sống mà không ai thấy mã — mã 140 bit không ai biết nên không dùng được, và Lời mời vẫn hiện trong danh sách để thu hồi.
  - `[low]` `[reject]` (Blind) Trình đọc màn hình chỉ nghe "Thu hồi" — nút đứng ngay sau dòng Vai trò + hạn còn lại khi đọc tuần tự; nhãn riêng cần chuỗi mới cho từng tổ hợp.
  - `[low]` `[reject]` (Edge) Lọc hết hạn chỉ theo snapshot — cùng gốc, cùng lý do với dòng Blind về làm mới danh sách.
  - `[low]` `[reject]` (Edge) Hạn âm thành `InviteRemainingHours(1)` — cùng gốc với dòng trên.
  - `[false]` `[reject]` (Edge) Đổi Hộ khi sheet đang mở làm lời nhắn mang tên Hộ khác — sheet là modal trên root navigator nên không chạm được switcher; chuyển Hộ thuộc 2.5.
  - `[low]` `[reject]` (Edge) Hộ chưa có giá trị khi bấm Chia sẻ/Sao chép thì không có phản hồi — chỉ khi stream Hộ lỗi đúng lúc sheet đang mở; thêm nhánh.
  - `[low]` `[reject]` (Edge) Đóng sheet khi đang tạo rồi máy chủ xác nhận: Lời mời sống mà mã chưa hiện — mã không ai biết nên vô hại, Lời mời hiện trong danh sách để thu hồi.
  - `[medium]` `[patch]` (Edge) Tự chia sẻ trên web mất user activation — cùng gốc, cùng bản vá với dòng Blind.
  - `[low]` `[reject]` (Edge) `WEB_ORIGIN` không có scheme tạo link hỏng — chỉ do người build đặt sai; đã ghi tài liệu; sửa là thêm guard.
  - `[low]` `[reject]` (Edge) `null` đã lưu bị đọc như giờ đang chờ — cùng gốc với dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Thu hồi đua ra `permission-denied` — cùng gốc với dòng Blind tương ứng.
  - `[low]` `[patch]` (Edge) Lần thu hồi xếp hàng sau một lần tạo bị từ chối gặp `not-found` và bị báo lỗi — `_queue` bỏ qua cả `not-found`; có test.
  - `[low]` `[reject]` (Edge) `Clipboard.setData` ném lỗi trên web không an toàn — app chạy https; sửa là thêm guard.
  - `[low]` `[reject]` (Edge) Danh sách Thành viên rỗng chỉ có tiêu đề — Hộ đã tải thì luôn có member của chính mình; sửa là thêm nhánh.
  - `[low]` `[reject]` (Edge) Claim: sharer trả `true` cho `unavailable` trái spec — share_plus web (`share_plus_web.dart`) trả `ShareResult.unavailable` sau khi chia sẻ thành công, nên code đúng; sửa là sửa spec.
  - `[low]` `[reject]` (Edge) Claim: không dùng `ServerTimestampBehavior.estimate` — listener của `cloud_firestore` không cho chọn; đọc `null` là "now" cho cùng hiệu ứng; sửa là sửa spec.
  - `[medium]` `[patch]` (VG) Không test nhánh quá hạn của `createInvite` — nhóm với dòng Blind tương ứng; đã thêm test.
  - `[low]` `[patch]` (VG) `bootstrap` cài `membersRepositoryProvider` chưa được kiểm — `bootstrap_test.dart` kiểm fake được truyền (`same`) và mặc định là `FirestoreMembersRepository` cùng reporter.
  - `[low]` `[patch]` (VG) Automation test không kiểm link trong lời nhắn và sheet — thêm kiểm `inviteLink(origin, code)` (web: origin của trang; Android: `devWebOrigin`).
  - `[low]` `[patch]` (VG) Trạng thái lỗi của danh sách chờ không có test — nhóm với dòng Blind về chuỗi lỗi.
  - `[low]` `[patch]` (VG) Đường báo lỗi đọc và đường không có Firebase của adapter không có test — thêm nhóm "without Firebase" như adapter Hộ (lý do báo lỗi, chỉ mã).
  - `[low]` `[reject]` (VG) Ánh xạ kết quả của `textSharer` mặc định chưa có test — cần phụ thuộc `share_plus_platform_interface` để giả plugin; ba dòng, ít khả năng hỏng.
  - `[low]` `[reject]` (VG, other) Lời mời hết hạn khi màn đang mở vẫn hiện — cùng gốc với dòng Blind về làm mới danh sách.
  - `[low]` `[patch]` (Intent) Hub và tiêu đề S21 trên mobile ghi "Hộ & Thành viên" trong khi EXPERIENCE và AC gọi mục là "Thành viên & Lời mời" — thêm `membersAndInvitesTitle` và `AppDestination.compactLabel` cho hàng hub và tiêu đề thanh trên compact/medium; sidebar và tiêu đề expanded giữ "Hộ & Thành viên"; golden `members_compact` sinh lại (windows + linux).
  - `[low]` `[reject]` (Intent) `/household` trên expanded vẫn hiện hub dù desktop "không có hub" — sidebar không dẫn tới `/household`; chỉ gặp khi đổi cỡ cửa sổ, trang vẫn dùng được.
  - `[false]` `[reject]` (Intent) Link `/join/<mã>` chưa dẫn tới đâu — route và S4 thuộc Story 2.4 theo epics.md ("2.4 cần Lời mời của 2.3").
  - `[false]` `[reject]` (Intent) "Dùng một lần", hạn 7 ngày, giới hạn số lần thử chưa được máy chủ áp — là việc của `redeemInvite` (2.4, AD-5); story này chỉ ghi dữ liệu cần thiết.
  - `[low]` `[defer]` (Intent) Android `prod` chỉ chia sẻ mã vì chưa có origin web — tên miền là câu hỏi mở Q1 có từ trước; ghi vào `deferred`.
  - `[low]` `[reject]` (Intent) Không test nào chạm bảng chia sẻ thật — plugin hệ thống không chạy được trong test tự động; hành vi share_plus web đã đối chiếu mã nguồn plugin.
  - `[low]` `[reject]` (Intent) "Chưa áp giới hạn Gói" không có test riêng — không có quy tắc nào để kiểm; bảng Vai trò đã tạo Lời mời thứ hai khi đang có một Lời mời chờ.
  - `[false]` `[reject]` (Intent) Thu hồi khi mất mạng không tức thời ở máy chủ — đúng thiết kế trong spec; giao diện báo "Lời mời sẽ bị thu hồi khi có mạng".
  - `[false]` `[reject]` (Intent) AC "không có nút quản lý Thành viên" đạt một cách rỗng — chưa có nút quản lý Thành viên cho Vai trò nào (S22 thuộc 2.6); nút tạo và thu hồi đã được kiểm là ẩn.

### 2026-11-30 — Review pass (follow-up)
- verdicts: 35 findings — high 0, medium 0, low 25, false 10, maybe-false 0
- findings:
  - `[low]` `[reject]` (Blind) Thu hồi đang xếp hàng (bấm "Thu hồi" khi offline, hoặc thu hồi tự động của `createInvite`) mất khi đăng xuất vì `clearPersistence` xoá hàng đợi, mà sign-out không đếm lần ghi Lời mời — `pendingChangeCount` hiện là stub luôn 0 tới khi outbox của Epic 3 nối vào, nên mọi lần ghi Firestore chờ đều chịu chung; chỉ gặp khi thu hồi offline rồi đăng xuất ngay; sửa cần đếm lần ghi chờ của Firestore. Ghi ở Rủi ro còn lại.
  - `[false]` `[reject]` (Blind) Thu hồi đã trả `queued` mà máy chủ từ chối sau đó thì không ai biết, Lời mời hiện lại — Rules chỉ từ chối khi Lời mời đã dùng (có `used_at`, không còn "đang chờ" nên không hiện) hoặc người thu hồi mất quyền Chủ hộ (phần Lời mời bị ẩn); lỗi muộn không thành unhandled (`Future.timeout` vẫn giữ listener, có test "a late error is not unhandled").
  - `[low]` `[reject]` (Blind) Mã lưu dạng rõ trong `code`, nên đề xuất chỉ lưu hash — intent chốt hình dạng document có `code`; chỉ Chủ hộ đọc được (Rules) và chính họ đã thấy mã; tra mã bằng hash là quyết định của 2.4.
  - `[low]` `[reject]` (Blind) Listener `invites` đọc toàn bộ collection, ngày càng lớn vì không xoá được — một gia đình chỉ tạo vài Lời mời; sửa cần thêm bộ lọc truy vấn và test.
  - `[low]` `[reject]` (Blind) Hạn chờ cứng 10 giây coi mạng chậm như mất mạng — 10 giây (`inviteAckTimeout`) do intent chốt; "Thử lại" tạo Lời mời mới, Lời mời cũ đã xếp hàng thu hồi.
  - `[low]` `[reject]` (Blind) Lỗi tải Thành viên/Lời mời không có nút "Thử lại" — rời và vào lại S21 là tải lại (provider autoDispose); intent chỉ đòi câu "Không tải được…"; sửa là thêm UI.
  - `[false]` `[reject]` (Blind) Báo lỗi `permission-denied` không nhất quán — tạo bị từ chối phải báo chỉ mã theo bảng I/O; đọc `members` bị từ chối là kỳ vọng khi Thành viên bị gỡ hoặc rời (cùng lý do với `invites`), không phải Rules hỏng.
  - `[false]` `[reject]` (Blind) Thiếu hàm chuẩn hoá mã (alias Crockford, bỏ gạch) cạnh `formatInviteCode` — story này không đọc mã người dùng gõ; "Tham gia bằng mã" thuộc 2.4 theo intent.
  - `[low]` `[patch]` (Blind) Đường stream của adapter (ánh xạ snapshot, bỏ document lạ, báo lỗi trong `_watch`) không có test — nhóm với dòng VG tương ứng; đã vá.
  - `[low]` `[reject]` (Blind) Nhánh web của `inviteLinkOriginProvider` chưa có unit test — `Uri.base` không inject được; automation test web trên CI kiểm link với origin của trang.
  - `[false]` `[reject]` (Blind) `sprint-status.yaml` ghi `done` trong khi spec đang `in-review` — `in-review` là trạng thái tạm của chính lượt review này; kết thúc lượt, spec trở lại `done`.
  - `[false]` `[reject]` (Blind) Chuỗi en "{days} days" không có plural nên có thể ra "1 days" — `inviteLifetime` là hằng 7 ngày nên không xảy ra.
  - `[low]` `[reject]` (Blind) Thứ tự Thành viên dựa vào thứ tự khai báo enum `HouseholdRole` — enum khai báo đúng owner → editor → viewer; thêm Vai trò mới (P2) vốn phải quyết định chỗ đứng.
  - `[low]` `[patch]` (Blind) carried — host `ourmoney-dev…workers.dev` viết cứng trong mã (dòng "`WEB_ORIGIN` không được ghi tài liệu…" của lượt trước; code vẫn như vậy, không vá lại).
  - `[low]` `[reject]` (Edge) carried — danh sách chờ không lọc lại khi Lời mời hết hạn lúc màn đang mở.
  - `[low]` `[reject]` (Edge) carried — `pendingInvites` chỉ lọc khi có snapshot (cùng gốc với dòng trên).
  - `[false]` `[reject]` (Edge) Thu hồi tự động bị từ chối sau khi lần tạo lên máy chủ thì Lời mời "đã báo là thất bại" vẫn dùng được — mã chỉ hiện sau khi máy chủ xác nhận, nên không ai biết mã của Lời mời đó; Rules chỉ từ chối khi người tạo mất quyền Chủ hộ.
  - `[false]` `[reject]` (Edge) Thu hồi `queued` bị từ chối muộn mà không báo — cùng gốc, cùng phản bác với dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) carried — `WEB_ORIGIN` không có scheme tạo link hỏng.
  - `[false]` `[reject]` (Edge) carried — đổi Hộ khi sheet đang mở.
  - `[low]` `[reject]` (Edge) carried — `Clipboard.setData` ném lỗi.
  - `[false]` `[reject]` (Edge) Hộ đang tải hoặc lỗi thì S21 hiện danh sách Thành viên rỗng như đã tải — `authRedirect` (`lib/app/router.dart:233`) chuyển hướng khỏi mọi màn trong shell khi Hộ đang tải hoặc lỗi, nên S21 không dựng ở trạng thái đó.
  - `[low]` `[reject]` (Edge) carried — sắp tên có dấu (Đ, Á) sau Z.
  - `[low]` `[reject]` (Edge) carried — claim `textSharer` trả `true` cho `unavailable`.
  - `[low]` `[reject]` (Edge) carried — claim không dùng `ServerTimestampBehavior.estimate`.
  - `[low]` `[reject]` (Edge) Claim: hàng hub ghi "Thành viên & Lời mời" chứ không phải "Hộ & Thành viên" như AC — lượt trước đã chủ ý theo EXPERIENCE/UX-DR121 (nguồn ưu tiên hơn chữ của spec); sửa là sửa spec.
  - `[low]` `[patch]` (VG) `handleError` của `_watch` (chuyển lỗi tiếp cho listener, không báo `permission-denied`, báo mã khác) không test nào chạy — test "without Firebase" thoát ở `catch` đồng bộ trước khi có transformer. Đã thêm `snapshots()` cho `_FakeCollection` và nhóm "watchMembers and watchInvites on a fake Firestore": ánh xạ snapshot (bỏ document lạ, `created_at` đang chờ đọc là giờ của clock); lỗi đi tới listener; `permission-denied` không báo; mã khác và lỗi không phải Firebase báo chỉ mã, không chứa `h1`.
  - `[low]` `[reject]` (VG) carried — `textSharer` thật (share_plus) chưa có test.
  - `[low]` `[reject]` (Intent) carried — tự chia sẻ trên web thất bại thì im lặng, thông báo nằm trong sheet chứ không phải snackbar, bảng chia sẻ thật chưa được test (các dòng tương ứng của lượt trước).
  - `[low]` `[reject]` (Intent) carried — `created_at` có giá trị `null` ở tầng Firestore được đọc là "now".
  - `[low]` `[reject]` (Intent) Đường tạo/thu hồi offline chỉ được kiểm qua fake (`_FakeFirestore`, `FakeMembersRepository`), không trên Firestore thật — automation test cần tắt mạng thiết bị giữa chừng; hàng đợi offline là hành vi của SDK.
  - `[low]` `[reject]` (Intent) carried — Lời mời hết hạn khi màn đang mở vẫn hiện "Còn 1 giờ".
  - `[low]` `[patch]` (Intent) carried — origin `dev` viết cứng (cùng dòng Blind "host workers.dev" của lượt trước).
  - `[low]` `[patch]` (Intent) carried — tên S21 khác nhau giữa điện thoại ("Thành viên & Lời mời") và desktop ("Hộ & Thành viên").
  - `[false]` `[reject]` (Intent) `sprint-status.yaml` ghi `done` — cùng phản bác với dòng Blind tương ứng.

## Design Notes

**Vì sao client ghi mà không qua Command:** AD-5 liệt kê Command P1 không có tạo Lời mời; epic chốt "`invites`: chỉ Chủ hộ tạo, đọc, thu hồi" ở Rules. Mã do client sinh chỉ ảnh hưởng Hộ của chính Chủ hộ; Rules kiểm định dạng. Story 2.4 sẽ tìm Lời mời theo `code` (collection-group trên `invites`, Admin SDK) và tự thêm field override nếu cần.

**Mã và link:** 28 ký tự Crockford (`0123456789ABCDEFGHJKMNPQRSTVWXYZ`, mỗi ký tự `random.nextInt(32)`) = 140 bit ≥ 128 bit; lưu dạng chuẩn (không gạch), hiện `ABCD-EFGH-JKMN-PQRS-TVWX-YZ01-2345`. Link `<origin>/join/<mã chuẩn>`; web dùng origin của trang (đúng cả preview lẫn prod sau này), Android dùng `webOriginOf(flavor)`.

**Chờ xác nhận khi tạo:**

```dart
final ack = await awaitServerAck(ref.set(data), inviteAckTimeout);
// timeout: ref.update({'revoked_at': serverTimestamp, 'server_updated_at': serverTimestamp}) (không await)
//          rồi Err(NetworkRequiredFailure())
```

Khi có mạng lại, hai lần ghi xếp hàng cùng lên máy chủ: Lời mời tồn tại nhưng đã thu hồi, không bao giờ dùng được. Thu hồi thì không huỷ gì: quá hạn chờ chỉ báo "sẽ bị thu hồi khi có mạng".

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: 0 file đổi
- `flutter analyze` -- expected: không có issue
- `dart run tool/check_imports.dart` -- expected: exit 0
- `flutter test` -- expected: tất cả pass, golden mới windows + linux
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: tất cả pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: pass, có ảnh `09c-invite`, `09d-pending-invites`

## Auto Run Result

Status: done

**Tóm tắt:** Tab Hộ (S20) giờ là danh sách các mục đã có màn theo thứ tự UX-DR121: "Thành viên & Lời mời", "Cài đặt". Màn S21 cho mọi Vai trò xem Thành viên `active`: Chủ hộ đứng đầu, dòng của mình có "(Bạn)", tên trống hiện "Thành viên chưa đặt tên". Chủ hộ (quyền `manage_members`) có thêm các phần sau:
- "Tạo Lời mời": chọn Người ghi hoặc Người xem. App ghi `invites/{id}` (UUID v7, mã 28 ký tự Crockford, 140 bit) qua Rules và chờ máy chủ xác nhận tối đa 10 giây. Sau đó app hiện link `<origin>/join/<mã>` và mã dạng 7 nhóm 4, rồi tự mở bảng chia sẻ một lần. Có thêm nút "Chia sẻ", "Sao chép", "Xong".
- Khi mất mạng: báo "Cần mạng để tạo Lời mời" kèm "Thử lại", đồng thời xếp hàng thu hồi chính Lời mời đó.
- "Lời mời đang chờ": mỗi Lời mời có hạn còn lại (ngày hoặc giờ, tối đa 7 ngày) và nút "Thu hồi" có hộp xác nhận.

Người ghi, Người xem và Người ghi tạm khoá không thấy các phần trên, và app không lắng nghe `invites` của họ. Rules `invites` chỉ cho Chủ hộ đọc, list, tạo (đúng 6 trường) và thu hồi (chỉ `revoked_at` + `server_updated_at`, khi Lời mời chưa thu hồi và chưa dùng); không ai xoá được. Hạn 7 ngày tính bằng `created_at + 7 ngày` chứ không lưu. Web lấy origin của trang; Android `dev` dùng host workers.dev; Android `prod` chưa có link (xem `deferred`).

**File thay đổi:**
- `lib/domain/household/invite.dart` -- hằng Lời mời, sinh mã, định dạng mã, link, `Invite`, `pendingInvites`, `InviteRemaining`, `WriteAck`, `NewInvite`.
- `lib/domain/household/household_member.dart` -- `HouseholdMember`, `membersForDisplay`.
- `lib/domain/household/members_repository.dart`, `invite_use_cases.dart` -- port `HouseholdMembersRepository`; use case `CreateInvite`, `RevokeInvite`.
- `lib/data/firestore/firestore_members_repository.dart` -- adapter Firestore, `awaitServerAck`, xếp hàng thu hồi khi quá hạn chờ, báo lỗi chỉ kèm mã.
- `lib/app/flavor.dart`, `providers.dart`, `bootstrap.dart`, `router.dart` -- `webOriginOf`/`WEB_ORIGIN`, `membersRepositoryProvider`, `textSharerProvider` (share_plus), `inviteLinkOriginProvider`, gắn adapter và route.
- `lib/presentation/household/household_hub.dart`, `members_screen.dart`, `members_providers.dart` -- S20, S21, sheet Lời mời, provider và controller.
- `lib/presentation/shell/destination_page.dart`, `app_destination.dart` -- bỏ empty state của hub; thêm `compactLabel` ("Thành viên & Lời mời" trên mobile).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới.
- `firestore.rules` -- khối `invites` và comment FR-5, kèm ràng buộc cho 2.4 (mã trùng, không ghi `null`).
- `pubspec.yaml`/`pubspec.lock` -- `share_plus` 13.3.1; dev `fake_async` 1.3.3 (cho test quá hạn chờ).
- `docs/firebase-environments.md` -- mục "Invite links (Story 2.3)".
- Test:
  - domain, adapter (gồm nhánh quá hạn chờ và đường không có Firebase), `bootstrap_test`, flavor và origin;
  - hub và S21 theo Vai trò, luồng tạo, thu hồi, lỗi, chia sẻ thất bại, không có origin, expanded, chữ 200%;
  - golden `members_compact` (windows + linux);
  - Rules `invites` (hình dạng, bảng Vai trò);
  - automation test Android (tạo, kiểm link và mã, thu hồi, ảnh `09c-invite`, `09d-pending-invites`).

**Khác với spec (có chủ ý):**
- `textSharer` chỉ trả `false` khi share_plus ném lỗi. Lý do: share_plus web trả `ShareResult.unavailable` cả khi chia sẻ thành công.
- Listener của `cloud_firestore` không có `ServerTimestampBehavior.estimate`, nên adapter tự đọc timestamp đang chờ (`null`) là "now".
- Thông báo chia sẻ hoặc sao chép hiện trong sheet chứ không dùng snackbar, vì snackbar nằm dưới sheet.
- Hạn còn lại bị chặn ở tối đa 7 ngày, vì đồng hồ máy có thể chậm hơn máy chủ.

**Kết quả review:** 43 phát hiện: high 0, medium 4, low 33, false 6. Không có intent_gap hay bad_spec.
- Đã vá: 2 nhóm medium và 8 nhóm low:
  - tự chia sẻ thất bại trên web không hiện thông báo;
  - test nhánh quá hạn chờ của `createInvite`;
  - chuỗi lỗi riêng cho danh sách chờ và test cho nó;
  - `_queue` bỏ qua `not-found`;
  - test "without Firebase" của adapter;
  - `bootstrap_test` kiểm `membersRepositoryProvider`;
  - automation test kiểm link;
  - nhãn "Thành viên & Lời mời" cho hub và tiêu đề S21 trên mobile;
  - comment ràng buộc cho 2.4 trong Rules;
  - tài liệu `WEB_ORIGIN`.
- Deferred (1): Android `prod` chỉ chia sẻ mã cho tới khi chốt tên miền (Q1).
- Bị loại (lý do từng dòng ở Review Triage Log):
  - mã nằm trong path URL;
  - danh sách chờ không tự làm mới đúng mốc hết hạn;
  - thu hồi bị đua;
  - sắp tên có dấu;
  - `null` đã lưu bị đọc là "now";
  - spec lệch ở `unavailable` và `estimate`;
  - kiểm định dạng `WEB_ORIGIN`;
  - Lời mời không ai biết mã (false);
  - nhãn đọc màn hình của nút "Thu hồi";
  - đổi Hộ khi sheet mở (false);
  - Hộ chưa tải khi chia sẻ;
  - đóng sheet khi đang tạo;
  - Clipboard ném lỗi;
  - danh sách Thành viên rỗng;
  - ánh xạ `textSharer` chưa có test;
  - hub trên expanded;
  - route `/join`, dùng một lần, hết hạn, số lần thử (false, thuộc 2.4);
  - bảng chia sẻ thật chưa test;
  - giới hạn Gói;
  - thu hồi offline (false);
  - AC4 đạt rỗng (false).

**Đề xuất review tiếp:** `true`. Đây là lượt đầu và đã vá 2 mục medium (high 0, medium 2, low 8). Rủi ro chưa được review độc lập:
1. Hành vi tự chia sẻ trên Safari iPhone thật (user activation) mới chỉ được kiểm qua sharer giả.
2. Test nhánh quá hạn chờ chạy trên fake Firestore. Hành vi xếp hàng thu hồi khi offline thật trên thiết bị chưa được chạy.

**Kiểm tra đã chạy (cây sau khi vá):**
- `dart format` (lib, test, integration_test, tool, test_driver): 0 file đổi.
- `flutter analyze`: không có issue.
- `check_imports`: OK.
- `flutter test`: 1191 pass, 1 skip.
- `npm --prefix functions run lint` và `build`: OK.
- Trên Emulator (`emulators:exec`): functions 157/157, rules 146/146.
- Automation Android (`flutter test integration_test --flavor dev` trên emulator-5554 với Firebase Emulator): pass.
- Bản web của automation test không chạy ở máy này; CI chạy.

**Rủi ro còn lại:**
- Rules `invites` mới cần được deploy lên `dev` (CD khi merge) thì app dev mới tạo được Lời mời.
- Link `/join/<mã>` mở Home cho tới khi Story 2.4 thêm route và S4. Story 2.4 phải từ chối mã trùng giữa các Hộ, kiểm hạn `created_at + 7 ngày` và giới hạn số lần thử.
- Danh sách chờ chỉ lọc lại khi có snapshot hoặc khi vào lại màn.
- `/security-review` chưa chạy trong phiên này; đây là bước gate trước PR của script.

### Lượt review tiếp theo (2026-11-30)

**Kết quả:** 35 phát hiện: high 0, medium 0, low 25, false 10. Không có intent_gap hay bad_spec. Nhiều dòng trùng với lượt trước nên giữ nguyên verdict (`carried`).
- Đã vá (1 nhóm low): test cho đường stream của adapter. `_FakeCollection` có thêm `snapshots()`. Nhóm test mới "watchMembers and watchInvites on a fake Firestore" kiểm ánh xạ snapshot, việc chuyển lỗi tiếp cho listener, việc không báo `permission-denied` và báo lỗi chỉ kèm mã.
- File đổi: `test/data/firestore/firestore_members_repository_test.dart`. Không đổi mã trong `lib/`.
- Deferred mới: không có.
- Bị loại (lý do từng dòng ở Review Triage Log):
  - mất thu hồi offline khi đăng xuất;
  - lưu mã dạng rõ;
  - listener đọc toàn collection;
  - hạn chờ 10 giây;
  - không có "Thử lại" khi tải lỗi;
  - nhánh web của origin;
  - thứ tự enum;
  - chữ của AC về hàng hub;
  - offline chỉ test qua fake;
  - các dòng false: thu hồi bị từ chối muộn, báo `permission-denied`, hàm chuẩn hoá mã (2.4), `sprint-status`, "1 days", Hộ đang tải.

**Đề xuất review tiếp:** `false`. Đây là lượt follow-up và không vá mục high nào (đã vá: high 0, medium 0, low 1).

**Kiểm tra đã chạy (cây sau khi vá):**
- `dart format` (lib, test, integration_test, tool, test_driver): 0 file đổi.
- `flutter analyze`: không có issue.
- `check_imports`: OK.
- `flutter test`: 1193 pass, 1 skip.
- Rules, Functions và automation Android không chạy lại vì bản vá chỉ thêm unit test, không đổi mã hay Rules.

**Rủi ro còn lại (thêm):** Sign-out chưa chờ các lần ghi Firestore đang xếp hàng, vì `pendingChangeCount` là stub tới Epic 3. Một lần thu hồi Lời mời bấm khi offline sẽ mất nếu đăng xuất trước khi có mạng. Outbox của Epic 3 nên đếm cả các lần ghi này.
