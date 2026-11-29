---
title: 'Story 2.4: Nhận Lời mời và vào Hộ'
type: 'feature'
created: '2026-11-30'
baseline_revision: 'b618f6fdffe0c221bb55cc268457472da56a851c'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Link mời chưa mở thẳng app Android đã cài (Android App Links); trên Android link mở bản web, hoặc người dùng nhập mã ở S3.
    evidence: |-
      App Links cần `intent-filter` `autoVerify` và `/.well-known/assetlinks.json` chứa SHA-256 của khoá ký app (Play App Signing, lấy trong Play Console) trên tên miền cố định; tên miền prod còn mở (Q1). AC1 của Story 2.4 vẫn đạt qua bản web ("bản web (hoặc app Android nếu đã cài)").
    location: >-
      android/app/src/main/AndroidManifest.xml; web/ (.well-known)
    severity: low
  - summary: >-
      `redeemInvite` và field override collection-group `invites.code` chưa được deploy lên `dev`, và chưa có gì kiểm index này; trước khi deploy, S4 trên `dev` báo lỗi với mọi mã.
    evidence: |-
      Emulator không kiểm index nên không test nào bắt được index thiếu (`docs/firebase-environments.md` có ghi). CD khi merge chỉ đưa bản web lên `dev`, không deploy Functions hay `firestore:indexes`. Cần deploy `functions` và `firestore:indexes` lên `dev`, rồi thử nhận Lời mời một lần trên `dev`.
    location: >-
      firestore.indexes.json; functions/src/commands/redeem_invite.ts
    severity: medium
  - summary: >-
      (Review) AC1 "app Android nếu đã cài": link chưa mở app Android; cần Android App Links.
    evidence: |-
      Intent-alignment auditor: AC1 đặt kỳ vọng ở tầng xử lý link của hệ điều hành Android, nhưng `AndroidManifest.xml` không đổi. Việc này cần một bước thủ công ngoài repo: lấy SHA-256 khoá ký từ Play Console và chốt tên miền (Q1). Trong lúc chờ, luồng web vẫn đưa người dùng qua S1 → S2 → S4.
    location: >-
      android/app/src/main/AndroidManifest.xml
    severity: low
---

<intent-contract>

## Intent

**Problem:** Story 2.3 đã tạo Lời mời và link `<origin>/join/<mã>`, nhưng chưa có route `/join`, chưa có S4 và Command `redeemInvite`. Link hiện rơi về Home. Khi chưa đăng nhập, link bị mất ở S1/S2. "Tôi có mã mời" ở S3 mới chỉ hiện snackbar "sẽ có ở bản cập nhật sau".

**Approach:**
- Thêm Command `redeemInvite` với hai chế độ:
  - `join: false`: kiểm tra Lời mời và trả tên Hộ cùng Vai trò để S4 hiện trước khi xác nhận.
  - `join: true`: vào Hộ.
- Command tra Lời mời theo `code` bằng truy vấn collection-group trong transaction. Command kiểm hạn, đã dùng, đã thu hồi, mã trùng, đã là Thành viên, và giới hạn số lần thử sai theo người dùng (lần thử sai vẫn được commit).
- Thêm route `/join` và `/join/:code` cho S4 (màn toàn trang như S3).
- Mã của link được giữ trong bộ nhớ suốt S1 → S2 → S4.
- Vào Hộ xong, app mở Home của chính Hộ đó. S5 hiện qua cổng sẵn có nếu chưa hiện lần nào.

## Boundaries & Constraints

**Always:**
- `redeemInvite` viết bằng `defineCommand` (App Check, `server_updated_at`, một dòng `audit_log`, log có cấu trúc). Mọi lần đọc đều đi qua `writes`.
- Request đúng hai khóa `{code, join}`:
  - `code` là 28 ký tự `^[0-9A-HJKMNP-TV-Z]{28}$`;
  - `join` là bool;
  - sai hình dạng → `invalid-argument` với câu cố định, không tính là lần thử sai.
- Response đúng bốn khóa `{status, household_id, household_name, role}`. `status` là một trong `invited` | `joined` | `already_member`. `role` là Vai trò của Lời mời; với `already_member` là Vai trò hiện tại của người gọi.
- Thứ tự kiểm (đọc hết rồi mới ghi):
  1. Đang bị chặn (`invite_attempts/{uid}.blocked_until > now`) → `resource-exhausted`.
  2. Tra `collectionGroup('invites').where('code','==',code)`. Không khớp, khớp nhiều hơn một, hoặc Hộ không tồn tại/có `deleted_at` → mã sai: tăng bộ đếm, commit, `not-found`.
  3. `members/{uid}` đang `active` → `already_member`. Không ghi gì, Lời mời giữ nguyên.
  4. Có `used_at` → `failed-precondition` `{reason:'used'}`. Có `revoked_at` → `{reason:'revoked'}`. `now ≥ created_at + 7 ngày` → `{reason:'expired'}`.
  5. `join: false` → `invited`.
  6. `join: true`:
     - Ghi `members/{uid}`: `uid`, `role` (của Lời mời), `status:'active'`, `membership_id` mới (`uuidv7`), `write_locked:false`, `is_child:false`, `display_name` (giá trị cũ nếu đã có, nếu không thì `displayNameOf(auth)`), `joined_at`.
     - Ghi `memberships/{mid}` `{id, uid, status:'active', created_at}`.
     - Cập nhật Lời mời `{used_at, used_by: uid}`.
     - Mọi thời gian là `serverTimestamp`. Không bao giờ ghi `null` vào trường thời gian.
     - Trả `joined`.
- Giới hạn thử sai [ASSUMPTION]:
  - Đếm theo người dùng trong `invite_attempts/{uid}` `{uid, failed_count, window_started_at, blocked_until?}`, chỉ máy chủ ghi.
  - Chỉ tính mã sai (bước 2). Cửa sổ 15 phút: hết cửa sổ thì đếm lại từ 0.
  - Lần sai thứ 5 trong cửa sổ đặt `blocked_until = now + 15 phút` và xoá bộ đếm.
  - Hằng số nằm trong module Command.
- Lỗi có commit dùng một cơ chế mới của `defineCommand`: handler trả `refuse(httpsError)`. Template commit các lần ghi cùng dòng audit `failed` (mã lỗi), log `command_failed` mức WARNING, không kèm stack, rồi ném lỗi.
- Audit và log không bao giờ chứa mã mời, tên Hộ hay tên người.
- Client:
  - Port `HouseholdRepository` có thêm `checkInvite(code)` và `redeemInvite(code)` → `Result<JoinAnswer, Failure>`.
  - Mã lỗi đổi thành Failure:
    - mã mạng → `NetworkRequiredFailure`;
    - `not-found`, `invalid-argument` → `NotFoundFailure`;
    - `failed-precondition` có reason → `InviteExpiredFailure`, `InviteUsedFailure` hoặc `InviteRevokedFailure`;
    - `resource-exhausted` → `TooManyAttemptsFailure`;
    - mã khác → `SyncRejectedFailure`, báo lỗi chỉ kèm mã.
- `normalizeInviteCode` (domain, thuần) nhận chuỗi gõ hoặc dán:
  - dán cả link thì lấy phần sau `/join/`;
  - bỏ khoảng trắng và `-`, viết hoa;
  - đổi bí danh Crockford `O→0`, `I`/`L→1`;
  - không đủ 28 ký tự hợp lệ → `null` và hiện "Mã không đúng hoặc đã hết hạn" mà không gọi máy chủ.
- Giữ link:
  - Mọi lần redirect có đường dẫn `/join/<seg>` đều lưu `seg` vào `pendingInviteCodeProvider` (keepAlive, trong bộ nhớ, sống qua đăng nhập).
  - `authRedirect` nhận thêm `pendingInviteCode`. Sau khi đã đăng nhập và đồng ý: đang ở `/join…` thì ở yên, bất kể trạng thái Hộ; ngoài `/join…` mà có mã chờ thì đi `/join/<mã>`; còn lại giữ nguyên như cũ.
  - Mã chờ chỉ bị xoá khi vào Hộ thành công, khi "Mở Hộ" (`already_member`), hoặc khi người dùng bấm lối ra ("Tạo Hộ mới" / "Huỷ").
- Hộ được mở: `preferredHouseholdIdProvider` (keepAlive, reset khi uid đổi) do S4 đặt. `currentHouseholdIdOf(memberships, preferred:)` trả `preferred` nếu membership đó `active`, nếu không thì Hộ mới nhất như cũ.
- S4 chỉ chuyển sang Home khi `currentHouseholdIdProvider` đã bằng Hộ vừa vào, để không bị đẩy về S3 trong lúc snapshot membership chưa tới.
- Chuỗi giao diện chỉ qua ARB `vi` + `en`. Chỉ `data/` gọi Functions. Domain thuần Dart.

**Never:**
- Không thêm Command thứ hai (kiểm tra trước khi vào là `redeemInvite` với `join:false`). Không đổi Rules của `members`, `memberships`, `invites` (chỉ đổi comment).
- Không làm "Tham gia bằng mã" trong switcher S9, không lưu "Hộ dùng gần nhất" qua phiên (Story 2.5). Không làm Android App Links/`assetlinks.json` (cần vân tay khoá ký Play và tên miền Q1; ghi vào `deferred`). Không giới hạn Gói, không Thành viên trẻ em.
- Không lưu mã chờ ra ổ đĩa hay `localStorage`. Không tự vào Hộ khi chưa bấm xác nhận.
- Không deploy, không chạy test trên `dev`/`prod`, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Link, chưa đăng nhập | mở `/join/<mã>` | S1 → (lần đầu) S2 → S4 với mã đó, kiểm tra tự động | — |
| Link, đã đăng nhập, chưa có Hộ / có Hộ | mở `/join/<mã>` | ở S4, không bị đẩy về S3/Home | — |
| Lời mời hợp lệ | S4 kiểm tra xong | "Bạn được mời vào Hộ "{tên}" với Vai trò {Vai trò}." + "Vào Hộ" + "Dùng mã khác" | — |
| Vào Hộ | bấm "Vào Hộ", có mạng | Command `joined`; tới Home của Hộ đó, chip Vai trò đúng; S5 hiện nếu Safari iPhone chưa hiện | — |
| Hết hạn / đã dùng / thu hồi | kiểm tra hoặc vào | "Lời mời này đã hết hạn." / "…đã được dùng." / "Chủ hộ đã thu hồi Lời mời này." + "Hỏi Chủ hộ gửi Lời mời mới."; ô mã để nhập mã khác | Failure tương ứng |
| Mã sai | máy chủ `not-found`, hoặc client chuẩn hoá ra `null` | lỗi "Mã không đúng hoặc đã hết hạn" dưới ô mã, nhập lại được | `NotFoundFailure` |
| Quá số lần | lần sai thứ 5 trong 15 phút, hoặc đang bị chặn | "Bạn đã nhập sai quá nhiều lần. Hãy thử lại sau ít phút." | `TooManyAttemptsFailure` |
| Mất mạng | kiểm tra hoặc vào | "Cần mạng để nhận Lời mời" + "Thử lại" (lặp lại đúng bước đó); mã chờ vẫn giữ | `NetworkRequiredFailure` |
| Đã là Thành viên `active` | dùng lại Lời mời của chính Hộ đó (kể cả Lời mời đã dùng) | "Bạn đã ở trong Hộ "{tên}"." + "Mở Hộ"; không thêm member, Lời mời không bị đánh dấu dùng | — |
| Từng rời / bị xoá | Lời mời mới | lần vào mới: `membership_id` mới, `display_name` cũ giữ lại | — |
| Hai người cùng dùng một Lời mời | gọi gần như cùng lúc | đúng một người vào, người kia `used` | transaction |
| Mã khớp hai Hộ | trùng `code` | xử lý như mã sai | `not-found` |
| Lỗi khác | `internal`… | "Không nhận được Lời mời. Hãy thử lại." | `SyncRejectedFailure`, báo lỗi chỉ kèm mã |

</intent-contract>

## Code Map

- `functions/src/command/define_command.ts` -- `CommandWrites` (:73), `CommandContext`, `CommandDefinition.handler` (:~115), luồng transaction và audit (:196-276), `publicError` (:177). Thêm `query` vào `CommandWrites` (`transaction.get(query)`), thêm `refuse()` và kiểu `CommandRefusal`.
- `functions/src/commands/create_household.ts` -- khuôn cho Command mới: `HOUSEHOLDS_COLLECTION`, `displayNameOf(auth)` (:109, export để dùng lại), hình dạng `members`/`memberships` (:117-198), `uuidv7` từ `uuid`. `request_checks.ts` -- `isPlainObject`, `hasExactKeys`. `functions/src/index.ts` -- export.
- `functions/test/create_household.test.ts` -- khuôn test: `functionsTest`, `testEnv.wrap`, `request(data, uid, name)`, `newUid()`, `auditRowsOf`, mock `commandLog.write`, mỗi test dùng uid/hid mới. `functions/test/define_command.test.ts` + `support/sample_command.ts` -- chỗ test `refuse`/`query`.
- `firestore.rules` -- comment khối `invites` (:261-279, "For Story 2.4…"). Không có match cho `invite_attempts` (mặc định từ chối). `firestore.indexes.json` -- `fieldOverrides` của `members.uid`, làm khuôn cho `invites.code` (COLLECTION_GROUP ASC + ba index COLLECTION mặc định).
- `test/rules/firestore.test.ts` -- `UNMATCHED_DOCUMENTS` (:51-63).
- `lib/domain/core/failure.dart` + `lib/presentation/common/failure_message.dart` -- sealed `Failure` có switch exhaustive; thêm 4 kiểu cùng chuỗi `failure*`.
- `lib/domain/household/invite.dart` -- `inviteCodeLength`, `inviteCodeAlphabet`, `inviteLinkSegment='join'`, `formatInviteCode`, `inviteLifetime`. `household.dart` -- `HouseholdRole.fromWire`. `current_household.dart` -- `currentHouseholdIdOf`. `household_repository.dart` -- port.
- `lib/data/firestore/firestore_household_repository.dart` -- `householdFailureFromCode` (:41), `isReportedHouseholdCode` (:52), `create` (:370-391): `httpsCallable` + `isWebOfflineError`, báo lỗi chỉ kèm mã. Làm theo khuôn này cho `checkInvite`/`redeemInvite` (đọc thêm `e.details['reason']`). `command_errors.dart`.
- `lib/app/router.dart` -- `AppRoutes` (:28-92), `appRoutes()` (:108-173, route `createHousehold` cạnh chỗ thêm `/join`), `authRedirect` (:207-246), `_safeFrom` (:264), provider `router` (:295-345, `redirect` gọi `authRedirect`). `lib/app/providers.dart` -- `currentHouseholdIdProvider` (:~115), `authStateProvider`.
- `lib/presentation/household/create_household_screen.dart` -- `AuthPage`, `CreateHouseholdErrorBanner` (:212), `_showInviteLater` + nút "Tôi có mã mời" (:86-90, :200-203). Đổi nút thành `context.go('/join')`. `create_household_controller.dart` -- khuôn controller `@riverpod`. `household_identity.dart` -- `roleLabel`.
- `lib/presentation/home_screen_hint/home_screen_hint_gate.dart` -- bọc shell; S5 tự hiện khi vào Home sau S4, không cần đổi.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- `createHouseholdHaveInvite`, `createHouseholdInviteLater` (bỏ), `inviteCodeLabel`, `authTryAgain`.
- Test:
  - `test/app/auth_redirect_test.dart`, `test/support/auth_harness.dart` (`pumpAuthApp(location:)` giả deep link);
  - `test/support/fake_household_repository.dart` (`FakeHouseholdRepository`, `emit`, `calls`, `resultFor`, `hold`);
  - `test/support/fake_home_screen_hint_service.dart`;
  - `test/presentation/household/create_household_screen_test.dart` (đang kiểm snackbar "sau").
- `integration_test/app_test.dart`:
  - đăng xuất trực tiếp (:388);
  - S21 tạo/thu hồi (:560-620);
  - `if (kIsWeb) return;` (:741);
  - `_agree` (:841), `_commandIsLoaded` (:889), `_createHousehold` (:924), `_readInvites` (:1232), `_firestoreRest`, `_ownerHeaders`;
  - mật khẩu `e2e-pass` (:219).
  - CI web không nạp Functions, nên luồng join chỉ chạy khi `_commandIsLoaded('redeemInvite')`.

## Tasks & Acceptance

**Execution:**
- `functions/src/command/define_command.ts` -- thêm `writes.query(q)` (đọc trong transaction, không thêm vào audit) và `refuse(error: HttpsError): CommandRefusal`. Handler trả `Res | CommandRefusal`. Với refusal: tạo dòng audit `failed` + `failure_code` (giữ `target_ids` của các lần ghi) trong cùng transaction, commit, log WARNING `command_failed` không kèm stack, rồi ném `error` -- để lần thử sai được lưu.
- `functions/src/commands/redeem_invite.ts` -- tạo `redeemInvite`, `parseRedeemInviteRequest` và các hằng `INVITE_LIFETIME_MS`, `INVITE_ATTEMPT_LIMIT=5`, `INVITE_ATTEMPT_WINDOW_MS`/`INVITE_BLOCK_MS` (15 phút), `INVITE_ATTEMPTS_COLLECTION='invite_attempts'`, theo đúng thứ tự kiểm ở Always. `setHouseholdId(hid)` khi đã tìm ra Hộ. `create_household.ts` export `displayNameOf`. `index.ts` export.
- `functions/test/redeem_invite.test.ts` -- mọi dòng bảng I/O phía máy chủ:
  - hình dạng các document khi `joined` (đủ khóa, có `server_updated_at`);
  - `invited` không ghi gì;
  - hết hạn (`created_at` cách 8 ngày), mốc đúng 7 ngày tính là hết; đã dùng; thu hồi;
  - mã sai tăng bộ đếm; lần 5 → chặn, lần kế bị từ chối kể cả mã đúng; `blocked_until` đã qua → được thử lại; cửa sổ cũ được đếm lại;
  - mã trùng hai Hộ; Hộ đã xoá;
  - `already_member` không ghi gì; vào lại sau khi `left` (`membership_id` mới, giữ `display_name`);
  - hai người gọi đồng thời → một `joined`, một `used`;
  - sai hình dạng → `invalid-argument`, không đếm; chưa đăng nhập;
  - dòng audit không chứa mã/tên.
- `functions/test/define_command.test.ts` (+ `support/sample_command.ts`) -- `refuse` commit lần ghi, có dòng audit `failed`, lỗi tới người gọi; `query` đọc được trong transaction.
- `firestore.indexes.json` -- field override `invites.code` (COLLECTION_GROUP ASC + ba index COLLECTION mặc định). `firestore.rules` -- cập nhật comment `invites`, ghi `invite_attempts` là chỉ máy chủ ghi (không thêm match). `test/rules/firestore.test.ts` -- thêm `invite_attempts/u1` vào `UNMATCHED_DOCUMENTS`.
- `lib/domain/core/failure.dart`, `lib/presentation/common/failure_message.dart` -- thêm `InviteExpiredFailure`, `InviteUsedFailure`, `InviteRevokedFailure`, `TooManyAttemptsFailure` cùng chuỗi chung.
- `lib/domain/household/join_household.dart` -- tạo `normalizeInviteCode`, `enum JoinStatus {invited, joined, alreadyMember}`, `JoinAnswer{status, householdId, householdName, role}` (`toString` ẩn tên). `household_repository.dart` -- thêm `checkInvite`/`redeemInvite`. `current_household.dart` -- tham số `preferred`.
- `lib/data/firestore/firestore_household_repository.dart` -- hằng `redeemInviteCommand`; hàm thuần `joinAnswerFrom(Object?)` (khóa lạ/thiếu → `null` → `SyncRejectedFailure`) và `redeemFailureFrom(code, details)`; `checkInvite`/`redeemInvite` gửi `{code, join}`; báo lỗi `RedeemInviteFailedError(code)`, không có mã mời.
- `lib/app/providers.dart` -- `pendingInviteCodeProvider` (Notifier `String?`, `set`/`clear`), `preferredHouseholdIdProvider` (Notifier, watch uid để reset); `currentHouseholdIdProvider` truyền `preferred`.
- `lib/app/router.dart` -- `AppRoutes.join='/join'`; route `/join` và `/join/:code` → `JoinHouseholdScreen(initialCode:)`; `joinCodeOf(Uri)` (đoạn sau `/join/`, giới hạn 64 ký tự); `authRedirect(pendingInviteCode:)` theo Always; `redirect` của provider lưu mã rồi gọi `authRedirect`.
- `lib/presentation/household/join_household_controller.dart` + `join_household_screen.dart` -- S4 trên `AuthPage`:
  - tiêu đề "Vào Hộ bằng Lời mời"; câu dẫn; ô "Mã mời" (đặt sẵn mã đã định dạng);
  - "Tiếp tục" để kiểm tra, tự kiểm tra một lần khi mở bằng link;
  - trạng thái được mời ("Vào Hộ" chính, "Dùng mã khác"), trạng thái đã ở trong Hộ ("Mở Hộ"), các banner lỗi theo bảng I/O ("Thử lại" chỉ khi mất mạng);
  - lối ra: chưa có Hộ → "Tạo Hộ mới" (xoá mã chờ, tới `/create-household`); có Hộ → "Huỷ" (xoá mã chờ, về Home);
  - vào Hộ hoặc "Mở Hộ": đặt `preferred`, xoá mã chờ, chờ `currentHouseholdId == hid` rồi `go(home)`;
  - nút bận khi đang gọi; chỉ một nút chính.
- `lib/presentation/household/create_household_screen.dart` -- "Tôi có mã mời" → `/join`; bỏ `_showInviteLater`. ARB `vi`/`en` -- chuỗi S4 và chuỗi Failure mới (vi có `@description`); bỏ `createHouseholdInviteLater`.
- `test/domain/household/join_household_test.dart`, `current_household_test.dart` -- chuẩn hoá (gạch, khoảng trắng, chữ thường, `O/I/L`, link dán, độ dài sai, ký tự `U`), `preferred` (active / không active / null).
- `test/data/firestore/…` -- `joinAnswerFrom`, `redeemFailureFrom` cho từng mã và reason; báo lỗi chỉ kèm mã.
- `test/app/auth_redirect_test.dart` -- các quy tắc `/join` và mã chờ (chưa đăng nhập, chưa đồng ý, Hộ đang tải/không có/có, đứng ở S3 có mã chờ).
- `test/support/fake_household_repository.dart` -- `checkInvite`/`redeemInvite` giả: ghi lại lời gọi, đặt kết quả, hold; `joined` thì emit Hộ mới với Vai trò của Lời mời.
- `test/presentation/household/join_household_screen_test.dart` -- dùng `pumpAuthApp(location: '/join/<mã>')`:
  - đi qua S1 → S2 → S4 với mã giữ nguyên;
  - mọi dòng bảng I/O phía giao diện;
  - vào Hộ → Home của Hộ vừa vào (kể cả khi đã có Hộ khác mới hơn); S5 hiện một lần (fake Safari);
  - S3 "Tôi có mã mời" → S4 trống; lối ra xoá mã chờ;
  - 360 px + chữ 200% không tràn; vi/en;
  - golden `join_household_compact` (trạng thái được mời, sáng, vi) cho windows + linux.
  - Sửa `create_household_screen_test.dart`.
- `integration_test/app_test.dart` -- sau phần thu hồi ở S21, chỉ khi `_commandIsLoaded('redeemInvite')`:
  - Chủ hộ tạo Lời mời Người ghi qua UI, đọc mã bằng REST;
  - `FirebaseAuth.signOut()`, `router.go('/join/<mã>')`, tạo tài khoản thứ hai qua S1, đồng ý S2;
  - S4 hiện tên "Nhà E2E" + "Người ghi" (ảnh `09e-join-invite`) → "Vào Hộ" → Home với chip "Người ghi" (ảnh `09f-joined`);
  - REST thấy `members/{uid2}` (editor, active, `membership_id`), `memberships/{mid}`, Lời mời có `used_at`/`used_by`;
  - mở lại link → "Bạn đã ở trong Hộ" → "Mở Hộ"; mã sai → thông báo mã sai;
  - đăng xuất trực tiếp, đăng nhập lại Chủ hộ bằng `signInWithEmailAndPassword`, đi tiếp luồng cũ.
- `docs/firebase-environments.md` -- ghi index collection-group `invites.code` và `invite_attempts` (cần deploy `firestore:indexes` lên `dev` cùng Functions).

**Acceptance Criteria:**
- Given link `/join/<mã>` mở khi chưa đăng nhập, when người dùng đăng nhập và (lần đầu) đồng ý, then app tới S4 với đúng mã đó mà không qua S3 hay Home.
- Given S4 với Lời mời hợp lệ, when bấm "Vào Hộ", then trên Emulator có `members/{uid}` đúng Vai trò, `membership_id` mới, `memberships/{mid}`, Lời mời có `used_at`/`used_by`, và app hiện Home của Hộ đó; trên Safari iPhone S5 hiện nếu chưa hiện lần nào.
- Given người dùng nhập sai mã 5 lần trong 15 phút, when thử lần thứ 6 (kể cả mã đúng), then bị từ chối với thông báo chặn tạm thời, và các lần sai đã được lưu ở `invite_attempts/{uid}`.
- Given Rules trên Emulator, when client đọc hoặc ghi `invite_attempts/{uid}`, then bị từ chối.
- Given automation test Android trên Emulator, when chạy luồng hai người, then người thứ hai vào Hộ qua link, có ảnh `09e-join-invite` và `09f-joined`, và luồng Chủ hộ phía sau vẫn pass.

## Spec Change Log

## Review Triage Log

### 2026-11-30 — Review pass
- verdicts: 32 findings — high 0, medium 4, low 23, false 5, maybe-false 0
- findings:
  - `[low]` `[patch]` (Blind) `hasHousehold = id.value != null` nên khi Hộ đang tải hoặc lỗi, S4 hiện "Tạo Hộ mới" và đưa tới S3, nơi router giữ người dùng lại khi có lỗi, nên có thể tạo Hộ trùng. Đã vá: "Tạo Hộ mới" chỉ hiện khi đúng `AsyncData(null)`, các trạng thái khác hiện "Huỷ" (về Home để router quyết định). Có test widget cho trạng thái đang tải và lỗi.
  - `[low]` `[reject]` (Blind) Vào Hộ xong mà snapshot membership không tới thì S4 quay mãi. Snapshot của listener collection-group đến ngay sau khi Command commit (Rules cho đọc member của chính mình); mất mạng thì SDK gửi khi có mạng lại. Sửa phải thêm timeout và nhánh mới.
  - `[medium]` `[patch]` (Blind) Trên web, SDK Sentry tự điền `event.request.url` từ `window.location`, nên báo lỗi gửi đi khi đang ở `/join/<mã>` (ví dụ `RedeemInviteFailedError`) mang theo mã mời, trái với "báo lỗi không chứa mã mời". Analytics web thì không bật (`analyticsService` không gửi gì trên web). Đã vá: `scrubSentryEvent` đặt `event.request = null`, có test với URL chứa `/join/<mã>`.
  - `[low]` `[reject]` (Blind) Tải lại trang web ở S1/S2 làm mất mã chờ. Intent chốt chỉ giữ trong bộ nhớ (Google dùng popup, tạo tài khoản không tải lại trang); tải lại giữa chừng hiếm; sửa cần đưa `from` qua mọi route đăng nhập.
  - `[low]` `[patch]` (Blind) `invalid-argument` đổi thành `NotFoundFailure` mà không báo, nên client và máy chủ lệch định dạng thì không ai biết. Đã vá: vẫn là `NotFoundFailure` nhưng có báo `RedeemInviteFailedError(invalid-argument)`, chỉ kèm mã lỗi. Có test.
  - `[low]` `[reject]` (Blind) `pendingInviteCodeProvider` không reset khi đổi người dùng. Mã chờ ép người dùng ở lại S4 cho tới khi chính S4 xoá nó, nên chỉ lọt sang tài khoản khác khi bị đăng xuất cưỡng bức đúng lúc đang ở S4. Sửa cần thêm trạng thái theo dõi uid trước đó.
  - `[false]` `[reject]` (Blind) Automation Android lặng lẽ bỏ qua luồng join khi Command chưa nạp. `_commandIsLoaded` gọi `fail(...)` khi `!kIsWeb` (`integration_test/app_test.dart`, hàm `_commandIsLoaded`), nên trên Android không thể bỏ qua.
  - `[low]` `[patch]` (Blind) Automation test không kiểm Chủ hộ thấy Thành viên mới ở S21. Đã vá: `_joinWithInviteLink` chờ dòng "Thành viên chưa đặt tên" có "Người ghi".
  - `[low]` `[reject]` (Blind) `role` của response kiểu lỏng; member `active` mà `role` không phải chuỗi thì rơi vào nhánh vào Hộ. `members/{uid}.role` chỉ do Command ghi (Rules cấm client), luôn là Vai trò hợp lệ. Sửa phải thêm nhánh.
  - `[low]` `[patch]` (Blind) Thiếu test: reset `preferredHouseholdIdProvider` khi đổi uid (đã vá, nhóm với VG), chặn `lastLocation`/`arrived` của router (đã phủ gián tiếp qua test "Tạo Hộ mới xoá mã chờ: S3 ở yên"), microtask khi router đã dispose (guard `ref.mounted` một dòng). Đã thêm `test/app/current_household_provider_test.dart`.
  - `[low]` `[reject]` (Blind) `joinCodeOf` cắt 64 ký tự còn route truyền nguyên đoạn, nên hai bên khác nhau. Mọi đoạn dài hơn 28 ký tự đều là mã sai, nên người dùng thấy cùng một thông báo.
  - `[low]` `[reject]` (Blind) Người bị chặn vẫn tốn một transaction, một dòng audit và một log mỗi lần gọi. Mỗi lần gọi một dòng audit là thiết kế của AD-24, và App Check đã chặn client lạ. Sửa phải thêm đường đọc ngoài transaction.
  - `[false]` `[reject]` (Blind) Câu "Mã không đúng hoặc đã hết hạn" gây hiểu lầm. Đây đúng là câu mà story (AC3) và UX-DR143/269 yêu cầu.
  - `[low]` `[patch]` (Edge) S4 có Hộ đang tải hoặc lỗi thì "Tạo Hộ mới" dẫn tới S3 và có thể tạo Hộ trùng. Cùng gốc và cùng bản vá với dòng Blind đầu.
  - `[low]` `[reject]` (Edge) Quay mãi sau khi vào Hộ, mà mã chờ đã bị xoá. Cùng gốc và cùng lý do với dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Mã chờ còn sau khi đăng xuất. Cùng gốc và cùng lý do với dòng Blind tương ứng.
  - `[low]` `[patch]` (Edge) Dán nguyên lời nhắn chia sẻ ("…/join/CODE\nHoặc nhập mã: …") thì bị từ chối là mã sai, vì chỉ cắt ở `?#/`. Đã vá: cắt thêm ở khoảng trắng (`[?#/\s]`); có test dán lời nhắn vi và en.
  - `[false]` `[reject]` (Edge) S4 mới cho `/join/B` dựng lên khi controller còn bận với `/join/A`, nên lần kiểm tra tự động bị bỏ. Không có đường nào trong giao diện đi từ S4 sang một `/join/<mã>` khác: trên web, mở link mới là tải lại trang; Android chưa có App Links.
  - `[low]` `[reject]` (Edge) Member `active` không có `role` chuỗi thì bị vào lại Hộ. Cùng gốc và cùng lý do với dòng Blind về `role`.
  - `[medium]` `[patch]` (VG) Guard từ chối Lời mời có `role` không phải `editor`/`viewer` chưa có test, trong khi một Lời mời `owner` lọt qua sẽ cho vào Hộ với quyền Chủ hộ. Đã vá: test trên Emulator với role `owner`, `admin`, `1`, kỳ vọng `not-found`, không ai vào Hộ, `failed_count` 1.
  - `[low]` `[patch]` (VG) Chưa test reset `preferredHouseholdIdProvider` khi đổi uid. Nhóm với dòng Blind về thiếu test; đã thêm test `ProviderContainer` (người A chọn X, người B đăng nhập thì thấy Y mới hơn).
  - `[low]` `[patch]` (VG) Chưa test việc vào Hộ thất bại với `SyncRejectedFailure`. Đã vá: test widget kỳ vọng `joinFailed`, câu mời và "Vào Hộ" vẫn còn, không có ô mã, không có "Thử lại".
  - `[medium]` `[defer]` (VG) Không gì kiểm index collection-group `invites.code`, vì Emulator không kiểm index. Chỉ kiểm được trên project thật sau khi deploy; đã ghi vào `deferred`.
  - `[low]` `[reject]` (VG, other) Hai lệnh log `command_succeeded`/refusal nằm ngoài `try`, nên nếu logger ném lỗi thì lỗi đi thẳng tới người gọi. `commandLog.write` bọc logger của firebase-functions, vốn không ném lỗi; sửa phải thêm try.
  - `[low]` `[defer]` (Intent) AC1 "app Android nếu đã cài" chưa làm (App Links). Phần này cần bước thủ công ngoài repo: SHA-256 khoá ký trong Play Console và tên miền Q1. Luồng web đạt S1 → S2 → S4. Đã ghi vào `deferred` (theo tiền lệ Q1 của 2.3).
  - `[low]` `[reject]` (Intent) AC1 chỉ được kiểm bằng route trong app, không mở link từ hệ điều hành. Trên web, mở link chính là tải URL đầu tiên, và `pumpAuthApp(location:)` giả đúng điều đó; Android không có App Links để mở.
  - `[medium]` `[defer]` (Intent) AC2 và AC5 trên bản web `dev` cần `redeemInvite` cùng index đã deploy; CD không deploy hai thứ này. Nhóm với dòng VG về index; đã ghi vào `deferred`.
  - `[low]` `[reject]` (Intent) S5 trên Safari iPhone chỉ được kiểm bằng fake. Cổng S5 có sẵn từ Story 1.9 và có test riêng; Safari iOS không chạy được trong test tự động.
  - `[low]` `[reject]` (Intent) CI web bỏ qua luồng join vì không build `functions/`. Sửa phải đổi `.github/`, mà phiên tự động không được làm; luồng join đã chạy trên Android trước PR.
  - `[false]` `[reject]` (Intent) Giới hạn 5 lần/15 phút theo người dùng là giả định của diff. Intent không nêu con số; spec ghi rõ `[ASSUMPTION]`, đúng cách các story trước ghi giả định. Không phải lỗi.
  - `[low]` `[reject]` (Intent) Mã chờ mất khi app Android bị tắt. Trên Android, người dùng không đi vào bằng link (chưa có App Links) mà nhập mã ở S3. Trên web, URL `/join/<mã>` vẫn giữ mã khi tải lại.
  - `[false]` `[reject]` (Intent) `refuse()` và `writes.query` của `defineCommand` nằm ngoài chữ của intent. Đây là mô tả, không phải lỗi: chúng cần để lưu lần thử sai mà AC3 đòi, và có test riêng.

### 2026-11-30 — Review pass
- verdicts: 34 findings — high 0, medium 1, low 26, false 7, maybe-false 0
- findings:
  - `[low]` `[reject]` (Blind) Khi `redeemInvite` chưa deploy, SDK callable trả `not-found` (HTTP 404), nên S4 báo "mã sai" và không gửi báo lỗi. Đúng là vậy, nhưng chỉ xảy ra trước khi deploy, mà việc deploy đã có trong `deferred`. Sửa phải thêm một `reason` mới vào lỗi `not-found` và một nhánh ở client, trái với cách đổi `not-found` → `NotFoundFailure` mà intent đã chốt.
  - `[low]` `[reject]` (Blind) Mã trùng hai Hộ hoặc Hộ đã xoá bị tính là lần thử sai của người gọi, và không có log. Intent yêu cầu chính xác việc tính như mã sai (bước 2). Mã 28 ký tự Crockford (140 bit ngẫu nhiên) thì trùng là gần như không thể; thêm log là thêm nhánh.
  - `[low]` `[reject]` (Blind) Tải lại link sai mỗi lần tốn một lần thử, và nút vẫn bật khi đang bị chặn. Tự kiểm tra khi mở link là intent yêu cầu; phần "đang bị chặn vẫn tốn transaction" trùng dòng đã loại ở lượt trước. Trả `blocked_until` và tắt nút là thêm bề mặt API và trạng thái mới.
  - `[low]` `[reject]` (Blind) Bộ đếm không xoá khi vào Hộ thành công, và `invite_attempts` không có TTL. Intent chỉ nói hết cửa sổ thì đếm lại; người đã vào Hộ hiếm khi nhập mã sai nữa. Mỗi người dùng tối đa một document nhỏ, với một hộ gia đình thì không đáng kể. Sửa phải thêm trường TTL và policy.
  - `[low]` `[reject]` (Blind) S4 quay mãi sau khi vào Hộ nếu luồng memberships báo lỗi. Lỗi của luồng memberships làm hỏng cả app (Home cũng không đọc được), không riêng S4; vào Hộ đã commit, khởi động lại app là vào đúng Hộ. Sửa phải thêm nhánh lỗi và timeout (biến thể "snapshot chậm" đã loại ở lượt trước).
  - `[low]` `[patch]` (Blind) `event.request = null` làm mất `User-Agent`, nên báo lỗi web không còn trình duyệt và hệ điều hành. Khi kiểm chứng còn thấy SDK web đặt `event.transaction = window.location.pathname` trước `beforeSend` (`sentry-10.7.0/lib/src/enrichment/web_enricher_event_processor.dart`), nên `/join/<mã>` vẫn tới Sentry qua `transaction`. Đã vá `scrubSentryEvent`: request chỉ giữ `User-Agent` (không còn url, query, fragment), `transaction` bỏ mã (`/join/<mã>` → `/join`). Có test cho cả hai, và cho request không có `User-Agent`.
  - `[low]` `[reject]` (Blind) Automation test tìm hàng Thành viên bằng tên lớp private `_TwoLineRow`. Đổi tên lớp thì test hỏng rõ ràng (không lặng lẽ pass), và việc đổi tên này hiếm; sửa phải thêm `Key` vào code giao diện.
  - `[low]` `[patch]` (Blind) Tên test "takes display_name from the profile, or null without one" hứa hai trường hợp mà chỉ kiểm một. Đã vá: đổi tên thành "sets display_name to null when the caller has no profile name".
  - `[low]` `[reject]` (Blind) `nextAttempts` thiếu unit test cho các nhánh phòng thủ (dữ liệu hỏng, mốc cửa sổ). `invite_attempts` chỉ máy chủ ghi, nên dữ liệu hỏng gần như không xảy ra; đường chính đã có test trên Emulator.
  - `[low]` `[reject]` (Blind) `window_started_at` dùng `serverTimestamp` còn các phép so dùng `Date.now()` của function. Hai đồng hồ đều của Google, lệch không đáng kể so với cửa sổ 15 phút; intent yêu cầu `serverTimestamp`.
  - `[low]` `[reject]` (Blind) Không có test gửi nhiều mã sai song song. Transaction Firestore khoá `invite_attempts/{uid}` nên các lần gọi được xếp hàng; test hai người dùng một Lời mời đã kiểm cơ chế này.
  - `[low]` `[patch]` (Blind) Một dòng doc comment ở `define_command.ts` dài khoảng 95 ký tự. Đã vá: ngắt dòng lại.
  - `[low]` `[reject]` (Edge) Mã chờ còn sau khi đổi người dùng. carried: trùng dòng đã loại ở lượt trước, code vẫn như mô tả.
  - `[low]` `[reject]` (Edge) Rời S4 bằng nút back hay URL gõ tay thì bị đưa về `/join/<mã>`. Intent chốt đúng quy tắc này ("ngoài `/join…` mà có mã chờ thì đi `/join/<mã>`", chỉ lối ra của S4 xoá mã), và S4 luôn có lối ra.
  - `[low]` `[reject]` (Edge) S4 quay mãi khi `currentHouseholdId` không bao giờ bằng Hộ vừa vào. Cùng gốc và cùng lý do với dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Kiểm tra lỗi khi mất mạng, người dùng sửa ô mã rồi bấm "Thử lại" thì app kiểm mã cũ. Matrix yêu cầu "Thử lại" lặp lại đúng bước đó; nếu mã cũ hợp lệ thì S4 hiện tên Hộ trước khi xác nhận, không vào nhầm. Sửa phải thêm tham số cho `retry`.
  - `[low]` `[patch]` (Edge) Dán nguyên lời nhắn không có link (`inviteShareMessageNoLink`, dùng khi không có origin web) thì bị báo mã sai mà không hỏi máy chủ. Đã vá: khi không có `/join/`, `normalizeInviteCode` lấy mã dạng nhóm `XXXX-…` (7 nhóm, không có chữ, số hay `-` bao quanh). Có test với lời nhắn vi và en, và mã dư một nhóm vẫn là `null`.
  - `[low]` `[reject]` (Edge) Member `active` không có `role` chuỗi thì bị vào lại Hộ. carried: trùng dòng đã loại ở lượt trước.
  - `[low]` `[reject]` (Edge) Lời mời có `role` lạ hoặc Hộ có tên không phải chuỗi bị tính là lần thử sai. Lời mời chỉ do Command `createInvite` ghi với `editor`/`viewer`, nên không xảy ra trong thực tế; guard và test đã có từ lượt trước.
  - `[low]` `[reject]` (VG, other) Mã chờ không reset khi đổi người dùng (đăng xuất ở tab khác). carried: trùng dòng đã loại ở lượt trước; đăng xuất ở tab khác đúng lúc đang ở S4 chính là trường hợp "bị đăng xuất cưỡng bức" đã xét.
  - `[false]` `[reject]` (Intent) Mọi lần từ chối (dùng rồi, thu hồi, hết hạn, bị chặn) đều qua `refuse()`, log WARNING. Mỗi lần vẫn có đúng một dòng audit `failed` như intent yêu cầu; lỗi do người dùng ở mức WARNING là đúng, không phải lỗi.
  - `[false]` `[reject]` (Intent) Mã chỉ được lưu khi vị trí đổi, không phải "mọi lần redirect". Lưu lại mỗi lần sẽ làm mã S4 vừa xoá quay về; cách này giữ đúng ý intent.
  - `[false]` `[reject]` (Intent) `blocked_until` tính bằng đồng hồ function. "Mọi thời gian là `serverTimestamp`" thuộc các lần ghi khi vào Hộ (bước 6); `now + 15 phút` không biểu diễn được bằng `serverTimestamp`.
  - `[low]` `[reject]` (Intent) Thêm các trường hợp mã sai ngoài danh sách bước 2 (role lạ, tên Hộ không phải chuỗi). Cùng gốc và cùng lý do với dòng Edge về role lạ.
  - `[false]` `[reject]` (Intent) "Tạo Hộ mới" hoặc "Huỷ" tuỳ trạng thái Hộ. Đúng như phần Tasks đã chốt.
  - `[low]` `[reject]` (Intent) Mã chờ sống qua đăng xuất. carried: trùng dòng đã loại ở lượt trước.
  - `[false]` `[reject]` (Intent) Báo cả `invalid-argument`, và `internal` trên web đổi thành mất mạng. Báo `invalid-argument` là bản vá của lượt trước; `isWebOfflineError` là khuôn có sẵn của `create`.
  - `[false]` `[reject]` (Intent) Thêm splash `from=/join` và bỏ `request` của Sentry. Đây là mô tả các phần thêm, không phải lỗi.
  - `[low]` `[reject]` (Intent) AC1 chỉ được kiểm bằng route trong app. carried: trùng dòng đã loại ở lượt trước.
  - `[low]` `[reject]` (Intent) CI web bỏ qua luồng join. carried: trùng dòng đã loại ở lượt trước.
  - `[medium]` `[defer]` (Intent) Index `invites.code` không được kiểm trên Emulator. carried: đã có trong `deferred` từ lượt trước, không thêm lần nữa.
  - `[low]` `[reject]` (Intent) `wrap` của `firebase-functions-test` không đi qua App Check. App Check là việc của `defineCommand` từ các story trước, dùng chung cho mọi Command; không phải phần của story này.
  - `[low]` `[reject]` (Intent) S5 chỉ được kiểm bằng fake. carried: trùng dòng đã loại ở lượt trước.
  - `[false]` `[reject]` (Intent) Thông báo "quá số lần" là banner, không nằm dưới ô mã. Matrix chỉ đặt lỗi dưới ô mã cho dòng "Mã sai", không nói vị trí cho dòng này.

## Design Notes

**Vì sao `join:false` thay vì Command xem trước riêng:** AD-5 liệt kê Command P1 và chỉ có `redeemInvite` cho việc này. AC muốn "mở S4 → nêu đúng lý do" và UJ-1 muốn người nhận biết mình vào Hộ nào trước khi xác nhận. Chế độ kiểm tra dùng chung đường tra, bộ đếm thử sai và audit nên không mở thêm cửa cho dò mã.

**Commit rồi mới báo lỗi:** ném lỗi trong `runTransaction` sẽ huỷ lần tăng bộ đếm, nên dùng `refuse`:

```ts
if (matches.size !== 1) {
  writes.set(attemptsRef, nextAttempts(prev, now));
  return refuse(new HttpsError('not-found', 'Invite not found.'));
}
```

**Giữ mã qua đăng nhập:** Google trên web dùng popup (AD-18) và tạo tài khoản email không tải lại trang, nên chỉ cần giữ trong bộ nhớ là đủ. Mã được lưu ở `redirect` (lần redirect đầu tiên thấy `/join/<mã>`, kể cả khi auth còn đang tải). Router đọc mã chờ bằng `ref.read`, không `watch`, để không tạo vòng refresh.

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: 0 file đổi
- `flutter analyze` -- expected: không có issue
- `dart run tool/check_imports.dart` -- expected: exit 0
- `flutter test` -- expected: tất cả pass, golden mới cho windows + linux
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: tất cả pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: pass, có ảnh `09e-join-invite`, `09f-joined`

## Auto Run Result

Status: done

**Tóm tắt:** Người được mời giờ vào được Hộ bằng link `/join/<mã>` hoặc bằng mã gõ tay.
- Mở link khi chưa đăng nhập: S1 → S2 (lần đầu) → S4, mã giữ trong bộ nhớ suốt luồng.
- S4 tự kiểm tra mã của link, rồi hiện "Bạn được mời vào Hộ "{tên}" với Vai trò {Vai trò}." kèm "Vào Hộ" và "Dùng mã khác".
- Vào Hộ xong, app mở Home của chính Hộ đó, kể cả khi người dùng đã có Hộ khác mới hơn; S5 hiện qua cổng sẵn có nếu chưa hiện lần nào.
- S4 nêu đúng lý do khi Lời mời hết hạn, đã dùng hoặc bị thu hồi (kèm "Hỏi Chủ hộ gửi Lời mời mới."), khi mã sai (cho nhập lại), khi bị chặn tạm thời, khi mất mạng ("Cần mạng để nhận Lời mời" + "Thử lại"), và khi đã ở trong Hộ ("Mở Hộ", không tạo Thành viên thứ hai).
- "Tôi có mã mời" ở S3 mở S4 trống.

Phía máy chủ:
- Command `redeemInvite` (`join: false` để kiểm tra, `join: true` để vào Hộ) tra Lời mời theo `code` bằng truy vấn collection-group trong transaction.
- Khi vào Hộ, Command ghi `members/{uid}` (`membership_id` mới, Vai trò của Lời mời), `memberships/{mid}` và `used_at`/`used_by`.
- Mã sai được đếm trong `invite_attempts/{uid}`: 5 lần trong 15 phút thì bị chặn 15 phút [ASSUMPTION].
- `defineCommand` có thêm `refuse()` (commit rồi mới báo lỗi, dòng audit `failed`) và `writes.query`.

**File thay đổi:**
- `functions/src/command/define_command.ts` -- `writes.query`, `refuse()`/`CommandRefusal`.
- `functions/src/commands/redeem_invite.ts`, `functions/src/index.ts` -- Command `redeemInvite` và bộ đếm thử sai.
- `firestore.indexes.json` -- field override `invites.code` (COLLECTION_GROUP).
- `firestore.rules` -- chỉ đổi comment (`invite_attempts` chỉ máy chủ ghi; tra mã bằng collection-group).
- `docs/firebase-environments.md` -- ghi chú deploy index và Command.
- `lib/domain/core/failure.dart`, `lib/presentation/common/failure_message.dart` -- `InviteExpired/Used/RevokedFailure`, `TooManyAttemptsFailure`.
- `lib/domain/household/join_household.dart` -- `normalizeInviteCode`, `JoinStatus`, `JoinAnswer`.
- `lib/domain/household/household_repository.dart`, `current_household.dart` -- `checkInvite`/`redeemInvite`, tham số `preferred`.
- `lib/data/firestore/firestore_household_repository.dart` -- gọi `redeemInvite`, đổi mã lỗi thành Failure, báo lỗi chỉ kèm mã.
- `lib/app/providers.dart`, `lib/app/router.dart` -- `pendingInviteCodeProvider`, `preferredHouseholdIdProvider`, route `/join` và `/join/:code`, quy tắc `authRedirect` cho mã chờ.
- `lib/presentation/household/join_household_screen.dart`, `join_household_controller.dart` -- S4.
- `lib/presentation/household/create_household_screen.dart` -- "Tôi có mã mời" → S4.
- `lib/services/impl/sentry_error_sink.dart` -- bỏ `event.request` để URL `/join/<mã>` không tới Sentry.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi S4 và chuỗi Failure mới; bỏ `createHouseholdInviteLater`.
- Test:
  - `functions/test/redeem_invite.test.ts`, `define_command.test.ts` (+ `support/sample_command.ts`);
  - `test/rules/firestore.test.ts`;
  - test domain, adapter, `auth_redirect_test`, `current_household_provider_test`, `error_sinks_test`;
  - `join_household_screen_test` và golden `join_household_compact` (windows + linux);
  - fake `FakeHouseholdRepository`;
  - `integration_test/app_test.dart` (luồng hai người).

**Kết quả review:** 32 phát hiện: high 0, medium 4, low 23, false 5. Không có intent_gap hay bad_spec.
- Đã vá (2 medium, 6 low):
  - Sentry mang mã mời trong URL;
  - thiếu test cho guard `role` của Lời mời;
  - "Tạo Hộ mới" khi Hộ đang tải hoặc lỗi;
  - báo lỗi `invalid-argument`;
  - dán nguyên lời nhắn chia sẻ;
  - test reset `preferred` khi đổi uid;
  - test vào Hộ thất bại với `SyncRejectedFailure`;
  - automation kiểm Chủ hộ thấy Thành viên mới.
- Deferred:
  - deploy `redeemInvite` và index `invites.code` lên `dev`, kèm kiểm thử thật (medium);
  - Android App Links (low, cần SHA-256 khoá ký từ Play Console và tên miền Q1).
- Bị loại (lý do từng dòng ở Review Triage Log):
  - quay mãi sau khi vào Hộ;
  - tải lại trang ở S1/S2;
  - mã chờ không reset khi đổi người dùng;
  - `role` kiểu lỏng;
  - `joinCodeOf` cắt 64 ký tự;
  - chi phí khi đang bị chặn;
  - log nằm ngoài `try`;
  - AC1 chỉ kiểm trong app;
  - S5 chỉ kiểm bằng fake;
  - CI web bỏ qua luồng join;
  - mã chờ mất khi app Android bị tắt;
  - các dòng false: probe Command trên Android, câu "Mã không đúng hoặc đã hết hạn", S4 dựng lại khi controller bận, giả định 5 lần/15 phút, `refuse()` ngoài chữ của intent.

**Đề xuất review tiếp:** `true`. Đây là lượt đầu và đã vá 2 mục medium (đã vá: high 0, medium 2, low 6). Rủi ro chưa được review độc lập:
1. Cơ chế `refuse()` mới của `defineCommand` (commit lần ghi rồi mới báo lỗi) dùng chung cho mọi Command về sau.
2. Việc bỏ `event.request` trong `scrubSentryEvent` mới chỉ được kiểm bằng sự kiện dựng tay, chưa qua SDK Sentry web thật.

**Kiểm tra đã chạy (cây sau khi vá):**
- `dart run build_runner build`: OK.
- `dart format` (lib, test, integration_test, tool, test_driver): 0 file đổi, sau khi format một file test mới.
- `flutter analyze`: không có issue.
- `check_imports`: OK.
- `flutter test`: 1276 pass, 1 skip có từ trước.
- `npm --prefix functions run lint` và `build`: OK.
- Trên Emulator (`emulators:exec`): functions 202/202, rules 150/150.
- Automation Android (`flutter test integration_test --flavor dev` trên emulator-5554 với Firebase Emulator): pass.
- Bản web của automation test không chạy ở máy này. CI chạy nó nhưng bỏ qua luồng join, vì CI không build `functions/`.

**Rủi ro còn lại:**
- Trước khi deploy `functions` và `firestore:indexes` lên `dev`, S4 trên `dev` báo lỗi với mọi mã. CD không deploy hai thứ này.
- Trên Android, link mời mở bản web chứ chưa mở app (App Links, xem `deferred`).
- Mã chờ chỉ nằm trong bộ nhớ: tải lại trang khi đang ở S1/S2 thì mất link, người dùng phải mở lại link.
- `/security-review` chưa chạy trong phiên này; đây là bước gate trước PR của script.

### Lượt review tiếp theo (2026-11-30)

**Tóm tắt:** Lượt review độc lập thứ hai (bốn layer: Blind, Edge, Verification Gap, Intent). Không có intent_gap hay bad_spec; 4 bản vá nhỏ, không thêm deferred mới.

**File thay đổi trong lượt này:**
- `lib/services/impl/sentry_error_sink.dart` -- `scrubSentryEvent` giữ `User-Agent` (trình duyệt, hệ điều hành) nhưng bỏ url/query/fragment, và bỏ mã khỏi `transaction` (`/join/<mã>` → `/join`).
- `lib/domain/household/join_household.dart` -- `normalizeInviteCode` lấy được mã dạng nhóm từ nguyên lời nhắn không có link.
- `functions/src/command/define_command.ts` -- ngắt lại một dòng doc comment.
- Test: `test/services/error_sinks_test.dart`, `test/domain/household/join_household_test.dart`, đổi tên một test trong `functions/test/redeem_invite.test.ts`.

**Kết quả review:** 34 phát hiện: high 0, medium 1, low 26, false 7.
- Đã vá (4 low):
  - Sentry: mất `User-Agent`. Khi kiểm chứng còn thấy `transaction` (SDK web đặt bằng `window.location.pathname`) vẫn mang `/join/<mã>` tới Sentry; đã vá cùng lúc. Đây cũng là rủi ro số 2 mà lượt trước nêu.
  - dán nguyên lời nhắn không có link;
  - tên test `display_name`;
  - dòng doc comment quá dài.
- Deferred: không thêm mới (index `invites.code` là dòng carried, đã có trong `deferred`).
- Bị loại (lý do từng dòng ở Review Triage Log): `not-found` khi Command chưa deploy; mã trùng/Hộ đã xoá bị tính lần thử; tải lại link sai tốn lần thử; bộ đếm không xoá, không TTL; S4 quay mãi khi luồng memberships lỗi; `_TwoLineRow` trong automation test; thiếu unit test `nextAttempts`; hai đồng hồ; không test song song; back/URL gõ tay quay về `/join`; "Thử lại" kiểm mã cũ; role lạ tính là lần thử; App Check qua `wrap`; các dòng carried (mã chờ khi đổi người dùng, `role` kiểu lỏng, AC1 trong app, CI web, S5 bằng fake); các dòng false của Intent auditor (đều là mô tả, không phải lỗi).

**Đề xuất review tiếp:** `false`. Đây là lượt follow-up và không vá mục high nào (đã vá: high 0, medium 0, low 4); kết quả đã hội tụ. Rủi ro số 1 của lượt trước (`refuse()`) đã được bốn layer đọc lại, không có phát hiện nào về nó.

**Kiểm tra đã chạy (cây sau khi vá):**
- `dart format` (lib, test, integration_test, tool, test_driver): 0 file đổi.
- `flutter analyze`: không có issue. `check_imports`: OK.
- `flutter test`: 1278 pass, 1 skip có từ trước.
- `npm --prefix functions run lint` và `build`: OK.
- Trên Emulator (`emulators:exec`): functions 202/202, rules 150/150.
- Automation Android (`flutter test integration_test --flavor dev` trên emulator-5554 với Firebase Emulator): pass.

**Rủi ro còn lại:**
- Như lượt trước: `redeemInvite` và index `invites.code` chưa deploy lên `dev`; App Links trên Android; mã chờ chỉ trong bộ nhớ.
- Bản vá Sentry được kiểm bằng sự kiện dựng tay theo đúng thứ tự xử lý của `sentry` 10.7.0 (event processor chạy trước `beforeSend`), chưa qua SDK web thật.
- `/security-review` chưa chạy trong phiên này; đây là bước gate trước PR của script.
