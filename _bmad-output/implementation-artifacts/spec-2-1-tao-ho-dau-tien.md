---
title: 'Story 2.1: Tạo Hộ đầu tiên'
type: 'feature'
created: '2026-11-29'
status: 'done'
baseline_revision: 'a196f98f82237aa9ea3723ddc324f886d66d5664'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Bộ Danh mục mặc định có thể khác bộ thật của Money Manager 4.13.3 (tên tiếng Việt, có Danh mục con hay không).
    evidence: |-
      Tài liệu kế hoạch (D-7, FR-3, FR-44) không liệt kê tên; tra web không ra. Danh sách hiện tại lấy theo hiểu biết về bộ tiếng Anh của Money Manager và tự dịch. Cần Vuong mở Money Manager 4.13.3 (vi và en) để đối chiếu; sửa một chỗ trong functions/src/commands/default_categories.ts.
    location: >-
      functions/src/commands/default_categories.ts
    severity: medium (unverified)
  - summary: >-
      Rules, index collection-group members.uid và Command createHousehold chưa deploy lên dev; Emulator không kiểm index nên không test nào bắt được nếu thiếu.
    evidence: |-
      CI không deploy Firestore rules/indexes/functions (ci.yml chỉ wrangler deploy web). Khi chưa deploy, query Hộ trên dev lỗi failed-precondition/permission-denied và Command chưa có. Cần deploy tay firestore:rules, firestore:indexes và functions lên dev (và prod khi phát hành, việc Ask Vuong) rồi kiểm nhanh trên dev.
    location: >-
      firestore.indexes.json
    severity: medium
  - summary: >-
      CI web không đi qua S3 -> createHousehold thật; automation test web ghi Hộ qua REST và bỏ Danh mục.
    evidence: |-
      Job e2e-web không build functions (giống recordConsent ở Story 1.6), nên Command không nạp trên Functions Emulator. Chỉ lần chạy Android tại máy phủ luồng thật. Sửa cần đổi .github/workflows/ci.yml (build functions trước emulators:exec), việc các phiên tự động không được làm.
    location: >-
      .github/workflows/ci.yml
    severity: medium
  - summary: >-
      Ánh xạ lỗi offline của callable trên Android (dùng chung với recordConsent) chưa được kiểm trên máy thật cho S3.
    evidence: |-
      Adapter chỉ coi unavailable, deadline-exceeded, network-request-failed (và internal/internal trên web) là mất mạng. Nếu SDK Android báo internal khi offline, S3 hiện lỗi chung không có "Thử lại" và gửi báo lỗi. Cần tắt mạng trên Android thật/emulator ở S3 và bấm "Tạo Hộ" để xem mã.
    location: >-
      lib/data/firestore/command_errors.dart
    severity: medium (unverified)
  - summary: >-
      Bộ Danh mục mặc định khác tám Danh mục có màu biểu đồ trong DESIGN (UX-DR19/20 có "Chăm sóc cá nhân", "Giải trí"; bộ hiện tại không có, lại có Xã giao, Thú cưng, Văn hoá, Quần áo, Làm đẹp, Quà tặng).
    evidence: |-
      Theo thứ tự ưu tiên của AGENTS.md, PRD (D-7: bộ của Money Manager + "Phí") thắng DESIGN, nên chưa chắc đây là lỗi. Cần Vuong đối chiếu Money Manager 4.13.3 (cùng việc của mục Danh mục ở trên) rồi quyết định cách gán chart-1…chart-8 cho bộ thật trước story Báo cáo.
    location: >-
      functions/src/commands/default_categories.ts
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Sau đăng nhập và đồng ý, người dùng chỉ thấy màn tạm "Chưa có Hộ" của Epic 1: chưa có cách tạo Hộ, chưa có dữ liệu Hộ trên Firestore, chưa có Rules cho Hộ, và khung điều hướng chưa biết Hộ hiện tại là gì.

**Approach:** Thêm S3 (tạo Hộ) gọi Command `createHousehold`; Command tạo trong một transaction Hộ, Thành viên Chủ hộ, membership, `settings/period`, `settings/currency` và bộ Danh mục mặc định theo ngôn ngữ. App tìm Hộ của người dùng bằng collection-group query trên `members` (`uid == mình`), router đưa người chưa có Hộ sang S3, người có Hộ vào Home của Hộ đó với `household-switcher` + `role-chip` và Home trạng thái Hộ mới. Rules mới cho `households`, `members`, `memberships`, `settings`, `categories`, mỗi rule có test Emulator.

## Boundaries & Constraints

**Always:**
- Mọi ghi khi tạo Hộ chỉ đi qua `createHousehold` (viết bằng `defineCommand`, một transaction, mọi document có `server_updated_at`, một dòng `audit_log` chỉ chứa ID). Client không bao giờ ghi trực tiếp `households/{hid}`, `members`, `memberships`, `categories`.
- `hid` là UUID v7 do app sinh, sinh **một lần cho mỗi lần mở S3** và giữ nguyên khi "Thử lại", để lần gọi lặp sau khi mạng chập chờn không tạo Hộ thứ hai. `membership_id` và ID Danh mục là UUID v7 do Command sinh (`uuid` v7).
- Vai trò chỉ đọc từ `members/{uid}.role` (mã `owner | editor | viewer`), không bao giờ từ `owner_uid`.
- "Là Thành viên" trong Rules = `members/{auth.uid}` tồn tại, `status == 'active'`, và `households/{hid}` tồn tại với `deleted_at == null`. Mặc định từ chối.
- Tên Hộ, tên Danh mục không bao giờ vào `audit_log`, log có cấu trúc, Analytics hay báo lỗi (AD-15); báo lỗi client chỉ mang mã lỗi.
- Chuỗi giao diện chỉ qua ARB (`vi`, `en`, mỗi key có `@key` description). Domain (`lib/domain/household/`) thuần Dart, trả `Result<T, Failure>`; chỉ `lib/data/` gọi Firebase.
- Bộ Danh mục mặc định là dữ liệu thường: chọn theo `locale` gửi lên lúc tạo (ngôn ngữ app đang hiện), không dịch lại khi đổi ngôn ngữ.
- S3 cần mạng: mất mạng thì báo "Cần mạng để tạo Hộ" + "Thử lại", không tạo gì.

**Never:**
- Không làm S4/`redeemInvite` (2.4), S9 và chuyển Hộ / "Hộ dùng gần nhất" (2.5), hàm quyền 4×6 và helper test theo Vai trò (2.2), màn Thành viên (2.3+), sửa Danh mục (3.6), S25 tạo Tài khoản tiền (3.4), offline banner (2.8).
- Không thêm trigger Firestore, không lưu chỉ mục Hộ dẫn xuất trong `users/{uid}`, không dùng auto-ID Firestore, không dùng `updated_at`.
- Không deploy rules/indexes/functions lên `dev`/`prod`; không chạy test nào trên `dev`/`prod`.
- Không "sửa" `defineCommand` ngoài phạm vi cần thiết.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tạo Hộ thành công | S3: tên "Nhà Minh", ngày bắt đầu 5, VND, app tiếng Việt, có mạng | Command trả `{household_id, membership_id}`; Firestore có `households/{hid}` (`name`, `owner_uid`), `members/{uid}` (`role: owner`, `status: active`, `membership_id`), `memberships/{mid}`, `settings/period.start_day = 5`, `settings/currency.main_currency = 'VND'`, 18 Danh mục tiếng Việt; app về Home của Hộ, switcher "Nhà Minh" + chip "Chủ hộ" | — |
| Tên trống / chỉ khoảng trắng | tên `"   "` | Lỗi ngay dưới ô tên, không gọi Command | Nút tạo vẫn bấm được; lỗi hiện khi bấm |
| Tên quá dài | tên 51 ký tự (đếm theo rune, sau khi trim) | Lỗi dưới ô tên, không gọi Command; Command cũng từ chối `invalid-argument` | — |
| Mất mạng | bấm tạo khi offline | Thông báo "Cần mạng để tạo Hộ" + nút "Thử lại"; không document nào được tạo | "Thử lại" gửi lại với **cùng** `hid` |
| Gọi lặp cùng `hid` bởi chính Chủ hộ | lần gọi thứ hai, cùng `household_id`, cùng uid | Trả lại cùng `household_id` + `membership_id` đã có; không ghi thêm document nào (số Danh mục không đổi) | — |
| `hid` đã thuộc người khác | `households/{hid}` có, `members/{uid}` của người gọi không có hoặc không phải owner active | Command lỗi `already-exists`, không ghi gì ngoài dòng audit `failed` | Client hiện lỗi chung "Không tạo được Hộ", báo lỗi chỉ mã |
| Dữ liệu sai | `household_id` không phải UUID v7; `period_start_day` 0, 29, 1.5; `main_currency` `'JPY'`; `locale` `'fr'`; thiếu hoặc thừa key; tên rỗng/51 ký tự | `invalid-argument` với thông điệp cố định, không ghi gì | — |
| Chưa đăng nhập | gọi Command không auth | `unauthenticated` | — |
| Bộ Danh mục tiếng Anh | `locale: 'en'` | 18 Danh mục tên tiếng Anh, cùng loại và thứ tự | — |
| Chỉ còn membership đã kết thúc | người dùng có `members/{uid}` với `status: left` ở một Hộ | Router đưa tới S3 (không coi là có Hộ) | — |
| Đang tải danh sách Hộ | collection-group query chưa trả lời (hoặc chỉ có kết quả rỗng từ cache) | Splash, giữ `from` | — |

</intent-contract>

## Code Map

- `functions/src/command/define_command.ts` -- `defineCommand({name, parse, handler})`; `writes.get/create/set` trong một transaction, tự thêm `server_updated_at`, `setHouseholdId(hid)` cho dòng audit; lỗi không phải `HttpsError` → `internal`. Chỉ đọc, dùng lại.
- `functions/src/commands/record_consent.ts` -- mẫu Command: `parse` kiểm đúng tập key (`hasExactKeys`), key snake_case, `invalid()` thông điệp cố định, `uuidv7()` từ `uuid`. Có thể tách `isPlainObject`/`hasExactKeys`/`isOneOf` sang file dùng chung nếu cần.
- `functions/src/index.ts` -- export từng Command.
- `functions/test/record_consent.test.ts` -- mẫu test: `functionsTest({projectId}).wrap(cmd)`, `request(data, uid)` giả auth (:40-43), đọc kiểm bằng admin `getFirestore()`, kiểm dòng audit `failed` + `target_ids: []`; `functions/test/support/emulator.ts` (`requireFirestoreEmulator`).
- `firestore.rules` -- `rules_version = '2'`; hiện có `config/app`, `consents`, `audit_log`, `users/{uid}` (:57-106, mẫu kiểm từng key: `validValue`, `affectedKeys`); chưa có hàm dùng chung, chưa có `households`.
- `firestore.indexes.json` -- rỗng; cần `fieldOverrides` collection-group cho `members.uid`.
- `test/rules/firestore.test.ts` -- `node:test` + `@firebase/rules-unit-testing`; seed bằng `testEnv.withSecurityRulesDisabled` (:63-76); `UNMATCHED_DOCUMENTS` (:32-45) đang chứa `households/h1` và `households/h1/members/alice` — bỏ hai đường dẫn này (giữ `households/h1/transactions/t1`). Tên describe theo đường dẫn + story, tên test là câu tiếng Anh.
- `lib/data/firestore/firestore_consent_repository.dart` -- mẫu adapter gọi Command: `FirebaseFunctions.instanceFor(region: functionsRegion)`, `_networkCodes` (:28-33), `isWebOfflineError` (:38), báo lỗi chỉ mã (`RecordConsentFailedError`, `_report`). Tách nhận diện lỗi mạng sang chỗ dùng chung để adapter Hộ dùng lại.
- `lib/domain/consent/consent_repository.dart` -- mẫu interface repository (stream `watch`, ghi trả `Result`, không throw).
- `lib/domain/core/ids.dart` -- `newId()` UUID v7 cho `hid`. `lib/domain/core/failure.dart` -- các `Failure` có sẵn (`NetworkRequiredFailure`, `ConflictFailure`, `InvalidDataFailure`, `SyncRejectedFailure`…); không thêm loại mới nếu không cần (thêm thì phải thêm vào `failure_message.dart`).
- `lib/domain/money/money.dart`, `money_format.dart` -- `Money(minor, currency)`, `formatMoney`, `currencySymbolOf` chỉ biết VND/USD/EUR → danh sách Tiền chính của S3 là VND, USD, EUR.
- `lib/domain/period/day_format.dart` -- `formatDay(y, m, d, language)`; chưa có hàm Kỳ.
- `lib/app/providers.dart` -- mẫu provider `keepAlive` theo uid (`consentState`, `userSettings`: `authStateProvider.select(uid)`); repository provider throw `UnimplementedError` tới khi `bootstrap` override.
- `lib/app/bootstrap.dart:110-145` -- danh sách override; thêm `householdRepositoryProvider` → adapter Firestore.
- `lib/app/router.dart` -- `AppRoutes`, `appRoutes()` (shell :121-147, Home là `DestinationPage(destination: tab)` :131), `authRedirect` (:174-200, thuần, có test `test/app/auth_redirect_test.dart`), `_safeFrom` (loại splash/sign-in/consent), `router` provider (:250-290, `ValueNotifier` + `refreshListenable`).
- `lib/presentation/consent/consent_screen.dart` + `consent_controller.dart` -- mẫu màn form gọi Command: `AuthPage`, `FilledButton` + `ButtonLabel(busy)`, banner lỗi `FieldError` + `TextButton(l10n.authTryAgain)` chỉ khi `NetworkRequiredFailure`; controller `@riverpod` giữ `busy`/`failure`, `ref.mounted`, thành công thì giữ busy để router chuyển màn.
- `lib/presentation/auth/auth_page.dart` -- `AuthPage(children)` (:15), `ButtonLabel` (:68).
- `lib/presentation/shell/destination_page.dart` -- `DestinationPage({destination, body})`, `DestinationBodyBuilder(context, padding)`; compact/medium dùng `AppTopBar(title: isTabRoot ? appTitle : label)` (:77-82); expanded không có top bar.
- `lib/presentation/shell/app_top_bar.dart` -- `AppTopBar(title, leading)`; chưa có chỗ cho widget tiêu đề → thêm tham số widget tiêu đề (vd. `titleWidget`) cho tab gốc.
- `lib/presentation/shell/app_sidebar_nav.dart` -- tiêu đề app ở :105-119 (comment :40-42 hẹn switcher + chip "dưới tên app"); `SidebarAccount({name, role})` đã render role (:358-364).
- `lib/presentation/shell/app_shell.dart` -- `sidebarAccountOf` (:105-108, "No role until households exist") → điền nhãn Vai trò.
- `lib/presentation/common/empty_state.dart` -- `EmptyState({icon, title, body, padding})`, chưa có nút → thêm tham số `action` tuỳ chọn (tối đa một nút).
- `lib/l10n/app_vi.arb` / `app_en.arb` -- `emptyHomeTitle/Body` ("Chưa có Hộ", :92-96) không còn dùng cho Home; `emptyMoneyAccountsTitle` "Chưa có Tài khoản tiền" (:124) dùng lại được; `authTryAgain` "Thử lại" (:187).
- `test/support/shell_harness.dart` (`pumpShell`, override :70-82, không redirect) và `test/support/fake_auth_service.dart` (`appWithAuth` :238, override :258-292) -- thêm override repository Hộ giả, mặc định "có một Hộ, Vai trò owner".
- `test/support/fake_consent_repository.dart` -- mẫu fake (constructor có tên, broadcast stream, `emit`, ghi lại `calls`, `resultFor`, `hold`).
- Test đang chờ "Chưa có Hộ" trên Home phải đổi sang trạng thái Home mới: `test/presentation/splash/splash_screen_test.dart:54-63`, `test/presentation/auth/sign_in_screen_test.dart:18-26` (`_expectHome`), `test/presentation/auth/email_screens_test.dart:340`, `test/app/app_locale_test.dart:82`, `test/presentation/shell/app_shell_test.dart:755-788` (vòng "mọi destination" với Home) và :80-87 (tiêu đề "OurMoney"), golden `test/presentation/shell/goldens/{windows,linux}/shell_{compact,expanded}.png`; rà thêm mọi test dùng `pumpAuthApp`/`pumpShell`.
- `integration_test/app_test.dart` -- sau S2 + S5 (:233-248) app hiện vào Home "Chưa có Hộ"; mẫu dự phòng REST khi Command chưa nạp trên Functions Emulator (CI web không build functions): `_recordConsentIsLoaded` (probe `invalid-argument`), `_agree`, `_ownerHeaders` (`Bearer owner`), `_firestoreRest`. Các chỗ chờ `emptyHomeTitle` (:247, :272, :353, :368, :401) và `_expectEmptyState(..., AppDestination.home, ...)` (:385, helper :784-793).
- `tool/check_imports.dart` -- chỉ `lib/data/`, `lib/services/impl/` import Firebase; `lib/domain/` không import Flutter.

## Tasks & Acceptance

**Execution:**
- `functions/src/commands/default_categories.ts` -- tạo: bộ Danh mục mặc định theo `vi`/`en`, mỗi mục `{kind, name}` theo đúng thứ tự trong Design Notes (13 Chi rồi 5 Thu) -- một nguồn dữ liệu duy nhất, dễ sửa khi Vuong đối chiếu Money Manager.
- `functions/src/commands/create_household.ts` -- tạo Command `createHousehold`: `parse` request đúng các key `household_id` (UUID v7, kiểm version nibble 7 + variant), `name` (trim, 1–50 rune), `period_start_day` (số nguyên 1–28), `main_currency` (`VND|USD|EUR`), `locale` (`vi|en`); handler đọc `households/{hid}` và `members/{uid}`: nếu Hộ đã có mà người gọi là owner active ở đó thì trả lại `{household_id, membership_id}` không ghi gì; nếu Hộ đã có khác đi thì `already-exists`; nếu chưa có thì `setHouseholdId(hid)` và `writes.create` các document theo Design Notes -- AD-5, AD-7, AD-23, idempotent theo `hid`.
- `functions/src/index.ts` -- export `createHousehold`.
- `functions/test/create_household.test.ts` -- test trên Firestore Emulator mọi dòng Command của I/O Matrix (thành công vi/en kèm đếm 18 Danh mục và thứ tự/loại, gọi lặp, `already-exists`, từng trường hợp `invalid-argument`, `unauthenticated`), kiểm dòng audit (`command`, `household_id`, `target_ids` chỉ là ID, không chứa tên Hộ) và `server_updated_at` có trên mọi document.
- `firestore.rules` -- thêm hàm dùng chung (đăng nhập, Hộ còn sống, Thành viên active, Chủ hộ) và match: `households/{hid}` get cho Thành viên active, không ghi từ client; `members/{uid}` get/list cho Thành viên active, update chỉ chính mình khi active và chỉ `display_name` (chuỗi 1–50 hoặc null), `accepts_private_transfers` (bool), `private_receiving_currency` (`^[A-Z]{3}$`), `server_updated_at == request.time`; collection-group `/{path=**}/members/{memberUid}` read khi `resource.data.uid == request.auth.uid` (kể cả status khác active, để app thấy mình đã rời); `memberships/{mid}` get/list khi Thành viên active và `resource.data.uid == request.auth.uid`, không ghi; `settings/{doc}` get/list cho Thành viên active, chỉ Chủ hộ update `period` (`start_day` int 1–28) và `currency` (`main_currency` VND/USD/EUR) với `affectedKeys` giới hạn và `server_updated_at == request.time`, không create/delete; `categories/{id}` get/list cho Thành viên active, không ghi -- AD-6, AC Rules.
- `firestore.indexes.json` -- thêm `fieldOverrides` cho `members.uid`: giữ 3 index COLLECTION mặc định (ASC, DESC, CONTAINS) và thêm ASC COLLECTION_GROUP -- cần cho collection-group query.
- `test/rules/firestore.test.ts` -- describe mới cho từng đường dẫn (Story 2.1): seed Hộ sống + Hộ đã xoá (`deleted_at` set), Thành viên owner/editor/viewer active, một người `left`, người ngoài; kiểm đọc (active đọc được, `left`/người ngoài/chưa đăng nhập/Hộ đã xoá bị từ chối), collection-group query `where uid == mình` được và `where uid == người khác` bị từ chối, mọi ghi client vào `households`/`members` (trường server)/`memberships`/`categories` bị từ chối, tự ghi `display_name` được còn ghi `role`/`status`/của người khác bị từ chối, `settings` owner update hợp lệ được còn editor/viewer/giá trị sai/key lạ bị từ chối; bỏ hai đường dẫn Hộ khỏi `UNMATCHED_DOCUMENTS`.
- `lib/domain/household/household.dart` -- tạo: `HouseholdRole` (owner/editor/viewer, mã wire), `MemberStatus` (active/left/removed), `HouseholdMembership` (householdId, uid, role, status, membershipId), `CurrentHousehold` (id, name, role, periodStartDay, mainCurrency); hàm parse từ map an toàn (dữ liệu lạ → null).
- `lib/domain/household/create_household.dart` -- tạo: `householdNameMaxLength = 50`, `validateHouseholdName` (trim, rỗng / quá dài), `periodStartDays` 1–28, `mainCurrencyChoices = ['VND','USD','EUR']`, mặc định 1 và VND; `CreateHouseholdRequest`.
- `lib/domain/household/household_repository.dart` -- tạo interface: `watchMemberships(uid)` (stream), `watchHousehold(householdId, uid)` (stream `CurrentHousehold?`), `create(CreateHouseholdRequest)` → `Result<void, Failure>`, không throw.
- `lib/domain/household/current_household.dart` (hoặc trong `household.dart`) -- hàm thuần chọn Hộ hiện tại từ danh sách membership: chỉ `active`, chọn `householdId` lớn nhất (UUID v7 mới nhất), không có → null.
- `lib/domain/period/period.dart` -- tạo hàm thuần Kỳ hiện tại theo ngày bắt đầu 1–28 và ngày hôm nay: ngày đầu, ngày cuối, ngày thứ N trên tổng M ngày; unit test biên (trước/đúng/sau ngày bắt đầu, qua năm, tháng 2).
- `lib/data/firestore/firestore_household_repository.dart` -- tạo adapter: collection-group `members` `where uid ==`, `includeMetadataChanges`, không phát danh sách rỗng khi `isFromCache` (chỉ phát rỗng khi server xác nhận), lỗi đọc thì phát lỗi stream và báo `ErrorReporter` chỉ mã lỗi; `watchHousehold` ghép `households/{hid}`, `members/{uid}`, `settings/period`, `settings/currency` qua hàm ghép thuần (Design Notes) có unit test riêng (chờ đủ bốn, bỏ trùng, một lỗi dừng tất cả và hủy các listener khác); `create` gọi `createHousehold` với payload snake_case, ánh xạ lỗi: mạng (kể cả web offline) → `NetworkRequiredFailure`, `already-exists` → `ConflictFailure`, `invalid-argument` → `InvalidDataFailure`, còn lại → `SyncRejectedFailure` và báo lỗi chỉ mã.
- `lib/data/firestore/command_errors.dart` (hoặc tương đương) -- tách nhận diện lỗi mạng/web offline từ adapter consent để hai adapter dùng chung; adapter consent giữ nguyên hành vi.
- `lib/app/providers.dart` -- thêm `householdRepositoryProvider`, `householdMembershipsProvider` (null khi chưa đăng nhập), provider id Hộ hiện tại (`AsyncValue<String?>`), `currentHouseholdProvider` (stream `CurrentHousehold?`).
- `lib/app/bootstrap.dart` -- override `householdRepositoryProvider` bằng adapter Firestore.
- `lib/app/router.dart` -- thêm `AppRoutes.createHousehold = '/create-household'` (ngoài shell); `authRedirect` nhận thêm trạng thái Hộ: sau khi qua đồng ý, đang tải **hoặc lỗi** → splash giữ `from` (đang ở S3 thì ở lại); không có Hộ (server xác nhận) → S3; có Hộ mà đang ở S3/splash/sign-in/consent → `from` an toàn hoặc Home; `_safeFrom` loại S3; router lắng nghe thêm trạng thái Hộ.
- `lib/presentation/household/create_household_screen.dart` + `create_household_controller.dart` -- tạo S3 theo mẫu S2: tiêu đề, ô tên (lỗi inline), chọn ngày bắt đầu Kỳ 1–28 (mặc định 1), chọn Tiền chính VND/USD/EUR (mặc định VND), nút chính "Tạo Hộ" có trạng thái bận, banner lỗi ("Cần mạng để tạo Hộ" + "Thử lại" khi `NetworkRequiredFailure`, câu chung khi lỗi khác), lối "Tôi có mã mời" (TextButton, ở 2.1 hiện snackbar báo nhập mã có ở bản sau); controller sinh `hid` một lần khi tạo state, gửi `locale` = ngôn ngữ app đang hiện.
- `lib/presentation/household/household_identity.dart` -- tạo `HouseholdSwitcher` (capsule, `surface-container-low`, icon nhà màu primary, tên Hộ, `label-lg`, cao ≥ 48, semantics "Hộ: {tên}"; ở 2.1 không bấm được, không có chevron — 2.5 thêm S9) và `RoleChip` (chỉ đọc, `surface-container-high`, `on-surface-variant`, `label-md`); hai cái nằm trong `Wrap` để chip xuống dòng khi chữ lớn.
- `lib/presentation/shell/app_top_bar.dart`, `destination_page.dart` -- tab gốc compact/medium hiện `HouseholdSwitcher` + `RoleChip` thay tiêu đề "OurMoney" khi đã có Hộ (còn tải thì giữ tiêu đề cũ).
- `lib/presentation/shell/app_sidebar_nav.dart`, `app_shell.dart` -- expanded: switcher + chip ngay dưới tên app ở đầu sidebar; `sidebarAccountOf` điền nhãn Vai trò.
- `lib/presentation/home/home_body.dart` (+ `period_card.dart`) -- Home của Hộ mới: Period card (tiêu đề "Kỳ này", nhãn khoảng ngày theo `formatDay`, "Ngày N/M", Thu / Chi / Còn lại = 0 theo Tiền chính bằng `formatMoney`, chú thích "Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi" và "Không gồm Quỹ riêng của người khác"); khối "Số dư" là `EmptyState` "Chưa có Tài khoản tiền": Chủ hộ thấy nút "Tạo Tài khoản tiền" (đi tới `AppRoutes.moneyAccounts`), người khác thấy câu "Chủ hộ chưa tạo Tài khoản tiền"; nối vào `router.dart` qua `DestinationPage(body:)` cho Home.
- `lib/presentation/common/empty_state.dart` -- thêm `Widget? action` tuỳ chọn.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- key mới: S3 (tiêu đề, nhãn trường, lỗi tên, nút, "Cần mạng để tạo Hộ", lỗi chung, "Tôi có mã mời", snackbar), nhãn Vai trò (Chủ hộ/Người ghi/Người xem; Owner/Recorder/Viewer), semantics switcher, Period card, "Tạo Tài khoản tiền", "Chủ hộ chưa tạo Tài khoản tiền"; bỏ key không còn dùng nếu có.
- `test/support/fake_household_repository.dart` + `shell_harness.dart` + `fake_auth_service.dart` -- fake theo mẫu consent (`new owner(...)`, `new none()`, `new loading()`, `emit`, `calls`, `resultFor`, `hold`); harness mặc định có một Hộ owner.
- `test/domain/household/*_test.dart`, `test/domain/period/period_test.dart`, `test/data/firestore/firestore_household_repository_test.dart` (ánh xạ payload, parse document, ánh xạ mã lỗi, bỏ rỗng-từ-cache), `test/app/auth_redirect_test.dart` (mọi nhánh Hộ mới), `test/presentation/household/create_household_screen_test.dart` (mặc định 1/VND, lỗi tên trống/dài, offline + Thử lại cùng `hid`, lỗi chung, busy, locale gửi đi, "Tôi có mã mời", vi/en, cỡ chữ 200%, golden S3 compact sáng vi windows + linux), test switcher/chip/Home Hộ mới (owner thấy nút, editor/viewer thấy câu), test trạng thái dự phòng khi membership active nhưng `watchHousehold` đang tải / `null` / lỗi (fake cho đặt riêng câu trả lời `watchHousehold`): Home, thanh trên ("OurMoney", không switcher) và sidebar; test switcher + chip trên thanh trên ở cỡ medium; test heading semantics của thanh trên khi có switcher; test `authRedirect` lỗi Hộ → splash / ở lại S3, cập nhật các test và golden shell đang chờ "Chưa có Hộ".
- `integration_test/app_test.dart` -- sau S2/S5: chờ S3, chụp `02c-create-household`, nhập "Nhà E2E", ngày 5, giữ VND, bấm "Tạo Hộ" khi `createHousehold` đã nạp (probe như `_recordConsentIsLoaded`, tổng quát hoá theo tên Command; Android bắt buộc đã nạp), còn trên CI web thì ghi các document qua REST `Bearer owner` như Command sẽ ghi (Hộ, member có `uid`, membership, hai settings); rồi chờ Home mới (switcher "Nhà E2E", chip "Chủ hộ", "Chưa có Tài khoản tiền"), chụp `03-home`; thay mọi chỗ chờ `emptyHomeTitle` và `_expectEmptyState` Home bằng dấu hiệu Home mới.

**Acceptance Criteria:**
- Given đã đăng nhập, đã đồng ý, chưa thuộc Hộ nào, when mở app, then thấy S3 (thay màn tạm "Chưa có Hộ") với ô tên Hộ, ngày bắt đầu Kỳ 1–28 mặc định 1, Tiền chính mặc định VND và lối "Tôi có mã mời".
- Given S3 hợp lệ và có mạng, when bấm "Tạo Hộ", then app gọi `createHousehold` và Firestore Emulator có đủ `households/{hid}`, `members/{uid}` (owner, active, `membership_id`), `memberships/{membership_id}`, `settings/period`, `settings/currency` và bộ Danh mục mặc định theo ngôn ngữ app (kèm "Phí"/"Fee"); không có ghi nào từ client vào các đường dẫn đó (Rules từ chối).
- Given mất mạng ở S3, when bấm "Tạo Hộ", then hiện "Cần mạng để tạo Hộ" + "Thử lại", không document nào được tạo.
- Given Hộ vừa tạo, when vào app, then về Home của Hộ đó: compact/medium có `household-switcher` tên Hộ + `role-chip` "Chủ hộ" trên thanh trên, expanded có chúng ở đầu sidebar; Home có Period card số 0 và empty-state "Chưa có Tài khoản tiền" kèm nút "Tạo Tài khoản tiền".
- Given Rules mới, when chạy `npm --prefix test/rules test` trên Emulator, then chỉ Thành viên `active` của Hộ chưa xoá đọc được `households`, `members`, `memberships` (của mình), `settings`, `categories`; người ngoài không đọc được gì; `members` (trừ trường tự ghi) và `memberships` chỉ máy chủ ghi; `settings/*` chỉ Chủ hộ ghi.
- Given automation test Android trên Emulator, when chạy luồng đăng nhập → S2 → S3 → Home, then pass và có ảnh S3 và Home mới.

## Spec Change Log

### 2026-11-29 — Vòng review 1 (bad_spec)
- **Phát hiện kích hoạt:** Design Notes cũ ghi "lỗi đọc danh sách Hộ được xử như chưa có Hộ" → khi collection-group query lỗi (index chưa deploy, lỗi quyền thoáng qua), chủ Hộ bị đưa tới S3 và có thể tạo Hộ thứ hai (Blind Hunter, Edge Case Hunter, Verification Gap). Kèm: logic ghép bốn document của `watchHousehold` không có test; trạng thái dự phòng của Home/thanh trên/sidebar không có test; thanh trên mất heading semantics khi hiện switcher; shell giữ tên Hộ cũ khi `currentHouseholdProvider` lỗi.
- **Sửa:** Design Notes "Router" (lỗi → splash như đang tải, ở lại S3 nếu đang ở đó, báo lỗi chỉ mã), thêm "Trạng thái dự phòng của Hộ hiện tại" và "Ghép bốn document"; Tasks của adapter, `router.dart` và danh sách test.
- **Trạng thái xấu tránh được:** tạo Hộ trùng khi đọc lỗi; regression âm thầm ở nhánh lỗi/tải của Home và stream ghép; mất heading cho trình đọc màn hình; tên Hộ cũ còn trên thanh trên sau khi không đọc được Hộ.
- **KEEP:** lần cài đặt 1 đã qua toàn bộ kiểm tra (format, analyze, check_imports, 1003 flutter test, functions 112 + rules 110 trên Emulator, automation Android) và review không thấy lỗi ở Command, Rules, index, bộ Danh mục, S3, Period card, switcher/chip, integration test. Bản vá đầy đủ (kể cả golden) lưu ở `C:/Users/ADMINI~1/AppData/Local/Temp/claude/C--WindyData-Projects-OurMoney-our-money-management/55f6fea1-47bd-4845-87cc-c21559fe1aa9/scratchpad/story-2-1-attempt-1.patch` (áp được bằng `git apply` trên `baseline_revision`). Giữ nguyên mọi phần đó; chỉ đổi những gì Design Notes/Tasks mới yêu cầu.

## Review Triage Log

### 2026-11-29 — Review pass
- verdicts: 38 findings — high 3, medium 9, low 21, false 4, maybe-false 1
- findings:
  - `[high]` `[bad_spec]` (Blind) Lỗi đọc memberships → S3 → tạo Hộ trùng — đúng như Design Notes cũ quy định; sửa Design Notes "Router" (lỗi → splash, báo lỗi chỉ mã).
  - `[low]` `[reject]` (Blind) Hộ đã xoá mà membership còn active thành ngõ cụt — không thể xảy ra ở 2.1 (chưa có xoá Hộ; Epic 5 `deleteHousehold` phải định nghĩa trạng thái member), sửa cần thêm nhánh.
  - `[low]` `[reject]` (Blind) `watchHousehold` lỗi một lần là dừng hẳn, Home hiện "Chưa có Hộ" — lỗi chỉ đến từ mất quyền sau khi rời Hộ, chưa có ở 2.1 (2.7 xử lý); sửa cần cơ chế resubscribe.
  - `[low]` `[reject]` (Blind) Offline lần đầu, cache rỗng → kẹt splash — đúng hàng "Đang tải" của matrix; hiếm (vừa đăng nhập xong đã mất mạng), sửa cần timeout + UI mới.
  - `[false]` `[reject]` (Blind) Thiếu trường AD-12 (`write_id`, `updated_by`…) — AD-12 là giao thức ghi sổ qua `LedgerWriter`; ghi của Command chỉ cần `server_updated_at` (spine: Command bỏ qua Rules), `settings`/`members` không phải document sổ.
  - `[false]` `[reject]` (Blind) `createHousehold` không kiểm đồng ý ở máy chủ — spine AD-24: "use case chặn ghi cho tới khi người dùng đồng ý lại"; chặn đồng ý ở lớp use case/router, không ở Command.
  - `[low]` `[reject]` (Blind) Thử lại sau `ConflictFailure` không bao giờ thành công — chỉ xảy ra khi trùng UUID v7 với Hộ của người khác; thực tế không gặp.
  - `[low]` `[reject]` (Blind) Tên Hộ không lọc ký tự vô hình/bidi, không NFC — tên do chính Hộ đặt, chỉ người trong Hộ thấy; ảnh hưởng không đáng kể, sửa thêm logic lọc.
  - `[medium]` `[bad_spec]` (Blind) Logic ghép bốn document của `watchHousehold` không có test — thêm Design Notes "Ghép bốn document" + task test.
  - `[medium]` `[defer]` (Blind) CI web không đi qua S3 → `createHousehold` thật (dự phòng REST, bỏ Danh mục) — giới hạn có sẵn của CI web (không build functions, như `recordConsent`); sửa cần đổi `.github/`.
  - `[medium]` `[patch]` (Blind) Thanh trên mất `Semantics(header: true)` khi dùng widget tiêu đề — đưa vào Design Notes "Trạng thái dự phòng" để lần cài lại giữ heading; có test.
  - `[low]` `[reject]` (Blind) Period card không tự cập nhật qua nửa đêm — ít gặp, sửa cần timer/clock tick.
  - `[high]` `[bad_spec]` (Edge) Lỗi stream Hộ → S3 → Hộ trùng — cùng gốc với dòng đầu.
  - `[medium]` `[bad_spec]` (Edge) Listener memberships lỗi không resubscribe → kẹt S3 cả phiên — cùng gốc: sau sửa, lỗi không còn dẫn tới S3.
  - `[low]` `[bad_spec]` (Edge) Command thành công nhưng stream đã lỗi → S3 bận mãi — cùng gốc: lỗi không còn để người dùng ở S3 do lỗi stream.
  - `[low]` `[reject]` (Edge) Thử lại cùng `hid` sau khi sửa tên → giữ giá trị cũ — cần mất phản hồi rồi sửa form; hiếm, sửa cần khoá form hoặc so sánh giá trị.
  - `[low]` `[reject]` (Edge) Form mở lại sau `NetworkRequiredFailure` cho sửa giá trị — cùng tình huống trên.
  - `[low]` `[reject]` (Edge) Gọi lặp trên Hộ đã xoá trả thành công — không có xoá Hộ ở 2.1.
  - `[low]` `[reject]` (Edge) `ConflictFailure` lặp mãi với cùng `hid` — trùng dòng Blind tương ứng.
  - `[false]` `[reject]` (Edge) Member doc sai định dạng bị lọc thành rỗng → S3 — chỉ Command ghi `members` với đủ trường; Rules chặn client ghi trường server.
  - `[low]` `[reject]` (Edge) Offline cold start kẹt splash — trùng dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Period card cũ qua nửa đêm — trùng dòng Blind tương ứng.
  - `[low]` `[patch]` (Edge) `destination_page` giữ tên Hộ cũ khi provider lỗi — đưa quy tắc `hasError ? null : value` vào Design Notes "Trạng thái dự phòng".
  - `[low]` `[patch]` (Edge) `app_shell` giữ switcher/vai trò cũ khi lỗi — cùng gốc, cùng sửa.
  - `[low]` `[reject]` (Edge) Một listener lỗi dừng cả bốn vĩnh viễn — trùng dòng Blind "không phục hồi".
  - `[low]` `[reject]` (Edge) Rule collection-group cho đọc member doc của chính mình sau khi rời/Hộ xoá, khác chữ của AC — chủ ý, ghi trong spec, cần cho 2.7, chỉ lộ document của chính người đó.
  - `[medium]` `[bad_spec]` (VG) Trạng thái dự phòng của Home/thanh trên/sidebar không có test — thêm task test + fake đặt riêng `watchHousehold`.
  - `[medium]` `[bad_spec]` (VG) Stream wiring của adapter chỉ test đường thành công — cùng gốc với dòng ghép bốn document.
  - `[medium]` `[defer]` (VG) Index collection-group `members.uid` không được kiểm ở đâu — Emulator không kiểm index, CI không deploy; ghi vào checklist deploy.
  - `[low]` `[reject]` (VG) Ngõ cụt với Hộ đã xoá — trùng dòng Blind tương ứng.
  - `[high]` `[bad_spec]` (VG) Lỗi đọc bất kỳ → Hộ trùng — cùng gốc dòng đầu.
  - `[maybe-false]` `[defer]` (Intent) Bộ Danh mục có thể khác bộ thật của Money Manager 4.13.3 (tên tiếng Việt, Danh mục con) — cần Vuong đối chiếu trên app thật; nếu đúng là medium.
  - `[low]` `[reject]` (Intent) Không có test e2e cho offline — widget + unit test phủ; idempotent theo `hid` có test Command.
  - `[low]` `[bad_spec]` (Intent) Không test switcher ở thanh trên cỡ medium — thêm vào task test.
  - `[low]` `[reject]` (Intent) Đọc member doc của mình sau khi rời (D2) — trùng dòng Edge tương ứng.
  - `[medium]` `[defer]` (Intent) Rules, index, Command chưa deploy lên `dev` → bản web `dev` sẽ không dùng được Hộ cho tới khi deploy tay — cùng gốc dòng index; deploy là việc ngoài repo, các story trước (1.6) cũng vậy.
  - `[false]` `[reject]` (Intent) "Tôi có mã mời" chỉ là snackbar — đúng cách hiểu B1 của AC; S4 thuộc Story 2.4.
  - `[medium]` `[defer]` (Intent) CI web ghi Hộ qua REST, không gọi Command — trùng dòng Blind CI web.

### 2026-11-29 — Review pass (vòng 2)
- verdicts: 31 findings — high 0, medium 4, low 22, false 2, maybe-false 3
- findings:
  - `[false]` `[reject]` (Blind) Thiếu trường AD-12 trên document do Command ghi — carried: AD-12 là giao thức ghi sổ qua `LedgerWriter`; Command chỉ cần `server_updated_at`.
  - `[low]` `[reject]` (Blind) Gọi lặp không so giá trị mới, không xét `deleted_at`, không test hai lần gọi song song — carried cho hai ý đầu (hiếm / chưa có xoá Hộ); hai lần gọi song song do transaction Firestore bảo đảm: lần sau thấy Hộ đã có và trả kết quả lặp.
  - `[low]` `[reject]` (Blind) Rời/bị xoá khỏi Hộ đến dưới dạng `permission-denied`, bị báo lỗi như nhiễu — chưa có rời/xoá Thành viên ở 2.1; Story 2.7 xử lý.
  - `[low]` `[reject]` (Blind) Lỗi đọc danh sách Hộ → kẹt splash, không thử lại — đánh đổi có chủ ý của Spec Change Log vòng 1 (tránh Hộ trùng); chỉ xảy ra khi deploy thiếu hoặc lỗi quyền, đã được báo lỗi chỉ mã; sửa cần UI thử lại mới.
  - `[low]` `[reject]` (Blind) S3 bận mãi nếu stream đã lỗi trước khi tạo thành công — cần stream lỗi đúng lúc người dùng đang ở S3; hiếm, sửa cần timeout.
  - `[low]` `[reject]` (Blind) Rules cho Chủ hộ ghi `settings` dù chưa có màn, cho đổi Tiền chính bất cứ lúc nào — AC yêu cầu "settings/* chỉ Chủ hộ ghi"; chặn đổi Tiền chính khi đã có Giao dịch thuộc story có Giao dịch (Epic 3).
  - `[low]` `[reject]` (Blind) Home không sang ngày/Kỳ mới khi mở qua nửa đêm — carried.
  - `[low]` `[reject]` (Blind) Lỗi đọc Hộ trên Home trông như "chưa có Hộ" — carried (chỉ xảy ra khi mất quyền, 2.7).
  - `[low]` `[reject]` (Blind) Không giới hạn số Hộ mỗi người tạo — giới hạn Gói thuộc P3 (epic: "Ở P1 chưa áp giới hạn Gói"); App Check bật cho Command.
  - `[low]` `[reject]` (Blind) Tên Hộ không lọc ký tự điều khiển/bidi — carried.
  - `[low]` `[reject]` (Blind) `EmptyState` trong Home lồng scroll view và thêm heading — `SingleChildScrollView` primary bọc con trong `PrimaryScrollController.none`, automation Android chạy không lỗi; heading phụ chỉ là thẩm mỹ.
  - `[low]` `[patch]` (Blind) Comment nói lần gọi lặp "không ghi gì" nhưng vẫn có dòng audit — sửa comment: không ghi document Hộ nào, dòng audit vẫn ghi với `target_ids` rỗng.
  - `[low]` `[reject]` (Blind) `settings/display` chưa được tạo — AC chỉ yêu cầu `period` và `currency`; `currentHouseholdFrom` dùng mặc định khi thiếu, story thêm `display` sẽ dùng mặc định tương tự.
  - `[low]` `[reject]` (Edge) Command Ok nhưng membership không về → S3 bận — trùng dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) `ConflictFailure` lặp mãi với cùng `hid` — carried.
  - `[low]` `[reject]` (Edge) Cache chỉ có membership đã kết thúc trước khi server trả lời → thoáng qua S3 — chưa thể xảy ra ở 2.1 (chưa rời/vào Hộ); ghi vào rủi ro còn lại cho 2.4/2.7.
  - `[low]` `[reject]` (Edge) Period card cũ qua nửa đêm — carried.
  - `[low]` `[reject]` (Edge) Gọi lặp trên Hộ đã xoá trả thành công — carried.
  - `[low]` `[reject]` (Edge) Cắt `display_name` giữa grapheme — chỉ ảnh hưởng tên hồ sơ dài hơn 50 rune, hiếm và chỉ là thẩm mỹ.
  - `[false]` `[reject]` (Edge) Member doc sai định dạng trong cache lọc thành rỗng → S3 — carried: chỉ Command ghi `members` với đủ trường.
  - `[maybe-false]` `[defer]` (Edge) Android offline có thể trả `internal` thay vì `unavailable` → lỗi chung không có "Thử lại" — cùng ánh xạ mã với `recordConsent` (Story 1.6); cần thử tắt mạng trên Android thật ở S3; nếu đúng là medium.
  - `[low]` `[patch]` (Edge) Dòng audit vẫn ghi ở lần gọi lặp, trái comment — cùng gốc, cùng sửa với dòng Blind tương ứng.
  - `[medium]` `[patch]` (VG) Nhánh lỗi-sau-dữ-liệu của `currentHouseholdId` không có test — thêm test định tuyến: chủ Hộ ở Home, stream lỗi → splash giữ `from`.
  - `[medium]` `[patch]` (VG) Cách `watchMemberships` truyền `isFromCache` không có test — tách thân listener thành hàm thuần trên stream và test bằng `StreamController`.
  - `[medium]` `[defer]` (Intent) Rules, index, Command chưa deploy lên `dev` — carried.
  - `[maybe-false]` `[defer]` (Intent) Bộ Danh mục có thể khác Money Manager 4.13.3 — carried.
  - `[maybe-false]` `[defer]` (Intent) Không test mã lỗi offline thật của SDK — cùng gốc dòng Edge Android offline.
  - `[medium]` `[defer]` (Intent) CI web không gọi Command thật — carried.
  - `[low]` `[reject]` (Intent) Đọc member doc của chính mình sau khi rời — carried.
  - `[low]` `[reject]` (Intent) Switcher medium/expanded chỉ có widget test — widget test phủ cả ba cỡ; automation chỉ cần cỡ điện thoại.
  - `[low]` `[patch]` (Intent) `docs/firebase-environments.md` chưa ghi việc deploy của Story 2.1 — thêm ghi chú deploy `firestore:rules`, `firestore:indexes`, `createHousehold`.

### 2026-11-29 — Review pass (vòng 3, follow-up)
- verdicts: 33 findings — high 0, medium 7, low 22, false 2, maybe-false 2
- findings:
  - `[medium]` `[defer]` (Blind) Merge vào `main` mà chưa deploy rules + index + `createHousehold` lên `dev` → app `dev` kẹt splash — carried: deploy ngoài repo, đã có trong `deferred`.
  - `[low]` `[reject]` (Blind) Một lỗi đọc danh sách Hộ → kẹt splash tới khi mở lại app; S3 bận mãi nếu stream đã chết — carried: đánh đổi có chủ ý để tránh Hộ trùng. Thêm: Riverpod 3 mặc định tự thử lại provider lỗi (tới 10 lần, giãn dần), nên lỗi thoáng qua vẫn tự phục hồi.
  - `[low]` `[reject]` (Blind) S3 không thoát được `ConflictFailure` vì giữ cùng `hid` — carried.
  - `[low]` `[reject]` (Blind) Rules cho Chủ hộ đổi `main_currency` bất cứ lúc nào — carried.
  - `[low]` `[reject]` (Blind) Danh mục mặc định không có khoá ổn định (`default_key`) để tìm "Phí" / "Khác" — AD-7 không đòi; chưa story nào trong 2.1 cần tìm; story phí chuyển khoản (Epic 3) có thể thêm dấu (trường hoặc `settings`) và bù cho Hộ cũ khi `prod` chưa có dữ liệu thật; sửa bây giờ là thêm trường lược đồ. Ghi vào rủi ro còn lại.
  - `[maybe-false]` `[defer]` (Blind) Bộ Danh mục khác tám Danh mục có màu trong DESIGN (UX-DR19/20) — PRD (D-7) đứng trên DESIGN; cần Vuong đối chiếu Money Manager rồi chốt cách gán màu; đã thêm vào `deferred` (medium, unverified).
  - `[low]` `[reject]` (Blind) Kỳ trên Home không đổi qua nửa đêm — carried.
  - `[low]` `[reject]` (Blind) Home hiện "Chưa có Hộ" khi đọc Hộ lỗi / `null` — carried.
  - `[low]` `[reject]` (Blind) Callable `createHousehold` không đặt timeout phía client — mất mạng hẳn thì SDK báo lỗi ngay; chỉ mạng rất yếu mới quay tới timeout mặc định rồi vẫn ra "Cần mạng để tạo Hộ"; việc làm một lần, giống `recordConsent`; chọn mức timeout là quyết định thiết kế thêm.
  - `[false]` `[reject]` (Blind) Command không kiểm đồng ý — carried: AD-24 chặn ở use case/router.
  - `[low]` `[reject]` (Blind) Không giới hạn số Hộ mỗi người tạo — carried.
  - `[low]` `[reject]` (Blind) Gọi lặp bỏ qua `deleted_at` — carried.
  - `[medium]` `[defer]` (Blind) Thiếu test: hai lần gọi song song, CI web không bấm "Tạo Hộ", stream lỗi rồi phục hồi — carried: CI web đã trong `deferred`; gọi song song do transaction bảo đảm (vòng 2).
  - `[low]` `[reject]` (Blind) Nút "Tạo Tài khoản tiền" chỉ mở màn tạm của Tài khoản tiền — AC của story yêu cầu nút này đi tới `moneyAccounts`; S25 thuộc Story 3.4 và sẽ nằm ở đích đó; app chưa phát hành cho gia đình; ẩn rồi thêm lại là thêm nhánh.
  - `[low]` `[reject]` (Edge) Riverpod thử lại 10 lần, lỗi đọc bị báo tới 11 lần — chỉ xảy ra khi deploy thiếu index/rules; báo lỗi chỉ mang mã; bỏ trùng cần thêm trạng thái theo phiên.
  - `[low]` `[reject]` (Edge) Command Ok khi stream membership đang lỗi → S3 bận mãi — carried.
  - `[low]` `[reject]` (Edge) `ConflictFailure` lặp với cùng `hid` — carried.
  - `[low]` `[reject]` (Edge) Membership active ở Hộ đã xoá → Home rỗng, không về S3 — carried: chưa có xoá Hộ ở 2.1.
  - `[false]` `[reject]` (Edge) Member doc không parse được → danh sách rỗng → S3 — carried: chỉ Command ghi `members` đủ trường.
  - `[low]` `[reject]` (Edge) `permission-denied` khi rời Hộ bị báo lỗi như nhiễu — carried: 2.7.
  - `[low]` `[reject]` (Edge) Period card cũ qua nửa đêm — carried.
  - `[low]` `[reject]` (Edge) Tên Hộ có ký tự điều khiển — carried.
  - `[low]` `[patch]` (Edge) Gọi lặp vẫn ghi dòng audit, trái câu "không ghi gì" — carried: comment đã sửa ở vòng 2; không vá lại.
  - `[medium]` `[patch]` (VG) Không có kiểm tra nào thấy Home (qua adapter thật) hiện Kỳ theo ngày bắt đầu đã chọn — `integration_test/app_test.dart`: thêm hằng `_periodStartDay = 5` dùng ở S3, REST và kiểm server; `_expectNewHome` kiểm trong `PeriodCard` đúng khoảng ngày và "Ngày N/M" của `currentPeriod(startDay: 5, today: appClock)`. Android pass.
  - `[medium]` `[patch]` (VG) Quy tắc "membership đã kết thúc không phải Hộ hiện tại" chỉ được test trong hàm thuần — `FakeHouseholdRepository` có `statuses` (trạng thái membership theo Hộ); `create_household_screen_test.dart` thêm hai test định tuyến qua provider thật: chỉ có membership `left` → S3; Hộ mới hơn `removed` + Hộ cũ hơn active → Home của Hộ cũ (switcher đúng tên).
  - `[low]` `[reject]` (Intent) Cache chỉ có membership đã kết thúc → thoáng qua S3 trước khi server trả lời (cách đọc C1) — carried.
  - `[medium]` `[defer]` (Intent) Luồng S3 → Command thật chỉ chạy trên Android; CI web ghi qua REST — carried.
  - `[maybe-false]` `[defer]` (Intent) Không test SDK thật khi offline — carried: mục mã lỗi offline Android trong `deferred`.
  - `[low]` `[reject]` (Intent) Không có test ghép "server đã tạo, client thấy lỗi mạng rồi thử lại" — carried: widget test cùng `hid` + test Command idempotent.
  - `[medium]` `[patch]` (Intent) Membership đã kết thúc → S3 không có test đầu-cuối qua provider — cùng gốc, cùng bản vá với dòng VG tương ứng.
  - `[medium]` `[defer]` (Intent) Index collection-group không test được trên Emulator — carried.
  - `[low]` `[reject]` (Intent) Rules ghi `settings` / `members` tự ghi đã có mà chưa có client dùng — carried.
  - `[low]` `[reject]` (Intent) `period.dart` làm sớm hơn Epic 3 và nút "Tạo Tài khoản tiền" mở màn tạm — `currentPeriod` cần cho Period card mà AC đòi; nút: cùng lý do với dòng Blind tương ứng.

## Design Notes

**Document do Command tạo** (mọi document được `defineCommand` thêm `server_updated_at`; `ts` = `FieldValue.serverTimestamp()`):
- `households/{hid}`: `id`, `name`, `owner_uid`, `created_by`, `created_at: ts`, `deleted_at: null`, `schema_version: 1`.
- `households/{hid}/members/{uid}`: `uid`, `role: 'owner'`, `status: 'active'`, `membership_id`, `write_locked: false`, `is_child: false`, `display_name` (= `auth.token.name` nếu là chuỗi không rỗng, cắt 50 rune; không thì `null`), `joined_at: ts`. Trường `uid` bắt buộc vì collection-group query lọc theo nó.
- `households/{hid}/memberships/{mid}`: `id`, `uid`, `status: 'active'`, `created_at: ts`.
- `households/{hid}/settings/period`: `start_day`. `households/{hid}/settings/currency`: `main_currency`.
- `households/{hid}/categories/{id}`: `id`, `name`, `kind: 'expense'|'income'`, `parent_id: null`, `sort_order` (0,1,2… theo thứ tự trong từng `kind`), `created_by`, `created_at: ts`, `edited_at: ts`, `deleted_at: null`, `schema_version: 1`.
- Response: `{ household_id, membership_id }`. Tổng ~23 ghi, dưới giới hạn transaction.

**Bộ Danh mục mặc định [ASSUMPTION — cần Vuong đối chiếu Money Manager 4.13.3]:** tài liệu kế hoạch (D-7, FR-3, FR-44) chỉ nói "dùng bộ mặc định của Money Manager + Phí" mà không liệt kê tên; tra web không ra. Dùng bộ mặc định tiếng Anh của Money Manager (Realbyte) theo hiểu biết hiện có, cấp cha, không có Danh mục con, không icon:
- Chi (`expense`), vi / en: Ăn uống / Food · Xã giao / Social Life · Thú cưng / Pets · Đi lại / Transport · Văn hoá / Culture · Nhà cửa / Household · Quần áo / Apparel · Làm đẹp / Beauty · Sức khoẻ / Health · Giáo dục / Education · Quà tặng / Gift · Khác / Other · Phí / Fee.
- Thu (`income`), vi / en: Trợ cấp / Allowance · Lương / Salary · Tiền lặt vặt / Petty cash · Thưởng / Bonus · Khác / Other.
Toàn bộ nằm trong một file (`default_categories.ts`) để sửa một chỗ khi đối chiếu xong.

**Giới hạn S3 [ASSUMPTION]:** tài liệu không nêu độ dài tên Hộ hay danh sách Tiền chính. Chọn tên 1–50 rune sau khi trim; Tiền chính chỉ VND, USD, EUR — ba mã mà `money_format.dart` đã định dạng đúng (mã khác như JPY sẽ sai số chữ số thập phân với `minorDigitsOf` hiện tại). Mở rộng danh sách là việc của story tiền tệ sau.

**Tìm Hộ của người dùng:** collection-group query `members` `where('uid', '==', uid)` — không thêm chỉ mục dẫn xuất trong `users/{uid}`, không đổi đường dẫn spine. Cần field override collection-group (Emulator không kiểm index; khi deploy lên `dev` phải deploy cả `firestore:indexes` cùng rules và functions — ngoài phạm vi story, ghi vào kết quả). Hộ hiện tại ở 2.1 = membership `active` có `householdId` lớn nhất (mới tạo nhất); 2.5 thay bằng "Hộ dùng gần nhất".

**Router:** thứ tự nhánh của `authRedirect` giữ nguyên tới bước đồng ý, sau đó mới xét Hộ; mọi nhánh vẫn idempotent (vị trí trả về không cần redirect tiếp). **Lỗi đọc danh sách Hộ không bao giờ dẫn tới S3** (người đã có Hộ sẽ tạo nhầm Hộ thứ hai — ví dụ khi index collection-group chưa deploy hoặc lỗi quyền thoáng qua): lỗi được xử như đang tải (splash, giữ `from`; đang ở S3 thì ở lại S3, không đẩy đi), và adapter báo lỗi đọc này cho `ErrorReporter` chỉ với mã lỗi (không uid, không đường dẫn) để thấy được khi deploy thiếu index. Chỉ danh sách rỗng do **server** xác nhận mới là "chưa có Hộ".

**Trạng thái dự phòng của Hộ hiện tại:** shell (thanh trên, sidebar, vai trò ở footer) và Home đọc `currentHouseholdProvider` theo cùng một quy tắc: đang tải → thanh trên giữ tiêu đề "OurMoney", sidebar không có switcher/chip, Home hiện vòng tải; lỗi hoặc `null` → coi như không có Hộ (`hasError ? null : value`, không giữ giá trị cũ khi đã lỗi) → thanh trên "OurMoney", Home hiện empty state Home. Khi tab gốc dùng widget tiêu đề (switcher + chip), widget đó vẫn nằm trong `Semantics(header: true)` như tiêu đề chữ để trình đọc màn hình còn heading trang.

**Ghép bốn document của Hộ hiện tại:** logic "chờ đủ bốn document (`households/{hid}`, `members/{uid}`, `settings/period`, `settings/currency`) rồi mới phát, bỏ giá trị trùng, một listener lỗi thì dừng cả bốn và phát lỗi" phải là một hàm thuần nhận bốn `Stream<Map<String, Object?>?>` (không phụ thuộc Firestore), để test bằng `StreamController`; adapter chỉ nối snapshot vào hàm đó.

**Kỳ hiện tại** với ngày bắt đầu `d` và hôm nay `t`: nếu `t.day >= d` thì từ ngày `d` tháng này tới ngày trước ngày `d` tháng sau; nếu không thì từ ngày `d` tháng trước tới ngày trước ngày `d` tháng này. `d` ≤ 28 nên luôn có ngày `d` trong mọi tháng.

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: sinh mã thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: không file nào đổi (chạy lại sau khi `git add` file mới)
- `flutter analyze` -- expected: không có issue
- `dart run tool/check_imports.dart` -- expected: exit 0
- `flutter test` -- expected: tất cả pass, gồm golden windows (golden linux sinh trong WSL như các story trước)
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: tất cả pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator/thiết bị (sau `npm --prefix functions run build`) -- expected: pass, ảnh S3 và Home mới có trong output

## Auto Run Result

Status: done

**Tóm tắt:** Người dùng đã đồng ý mà chưa có Hộ giờ vào S3 (tên Hộ, ngày bắt đầu Kỳ 1–28 mặc định 1, Tiền chính VND/USD/EUR mặc định VND, lối "Tôi có mã mời"). "Tạo Hộ" gọi Command `createHousehold`. Command tạo trong một transaction Hộ, member Chủ hộ, membership, `settings/period`, `settings/currency` và 18 Danh mục mặc định theo ngôn ngữ app, idempotent theo `hid`. App tìm Hộ bằng collection-group query `members` (`uid == mình`). Router: đang tải hoặc lỗi → splash; danh sách rỗng do server xác nhận → S3; có Hộ → Home. Home Hộ mới có Period card số 0 và "Chưa có Tài khoản tiền". `household-switcher` + `role-chip` nằm trên thanh trên (compact/medium) hoặc đầu sidebar (expanded). Rules và index mới cho `households`, `members`, `memberships`, `settings`, `categories`.

**File thay đổi:**
- `functions/src/commands/create_household.ts`, `default_categories.ts`, `request_checks.ts`, `functions/src/index.ts`, `record_consent.ts` -- Command mới, bộ Danh mục, các kiểm tra request dùng chung.
- `functions/test/create_household.test.ts` -- test Command trên Emulator.
- `firestore.rules`, `firestore.indexes.json`, `test/rules/firestore.test.ts` -- Rules Hộ, index collection-group `members.uid`, test Rules.
- `lib/domain/household/*`, `lib/domain/period/period.dart` -- model, kiểm tra S3, chọn Hộ hiện tại, Kỳ hiện tại.
- `lib/data/firestore/firestore_household_repository.dart`, `command_errors.dart`, `firestore_consent_repository.dart` -- adapter Hộ (hàm thuần `membershipsFromSnapshots`, `combineHouseholdDocuments`), nhận diện lỗi mạng dùng chung.
- `lib/app/providers.dart`, `bootstrap.dart`, `router.dart` -- provider Hộ, override, route S3 và redirect.
- `lib/presentation/household/*`, `lib/presentation/home/*`, `lib/presentation/shell/*`, `lib/presentation/common/empty_state.dart` -- S3, switcher/chip, Home Hộ mới, shell.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới.
- `test/**` -- test domain/adapter/router/S3/Home/shell, fake và harness, golden (S3 mới; shell và S5 vẽ lại, windows + linux).
- `integration_test/app_test.dart` -- luồng S1 → S2 → S3 → Home, kiểm Period card đúng Kỳ bắt đầu ngày 5; trên CI web ghi Hộ qua REST.
- `docs/firebase-environments.md` -- ghi chú deploy của Story 2.1.

**Kết quả review:**
- Vòng 1: 38 phát hiện. Lỗi bad_spec chính: đọc lỗi → S3 có thể tạo Hộ trùng. Đã sửa spec, hoàn tác code, cài lại (review_loop_iteration = 1).
- Vòng 2: 31 phát hiện. 4 bản vá đã áp: test lỗi-sau-dữ-liệu → splash (medium), tách và test `membershipsFromSnapshots` (medium), sửa comment về audit row ở lần gọi lặp (low), ghi chú deploy trong docs (low).
- Vòng 3 (follow-up): 33 phát hiện, không có high. 2 bản vá medium (chỉ test): automation test kiểm khoảng ngày và "Ngày N/M" của Kỳ từ ngày 5 qua adapter thật; fake Hộ có `statuses` và hai test định tuyến với membership đã kết thúc (`left` → S3; Hộ mới hơn `removed` → Home của Hộ cũ còn active). Thêm 1 mục deferred: bộ Danh mục khác tám Danh mục có màu trong DESIGN. Các dòng còn lại là `carried` hoặc bị loại có lý do (khoá ổn định cho Danh mục mặc định, timeout callable, nút "Tạo Tài khoản tiền" mở màn tạm, báo lỗi đọc lặp khi Riverpod tự thử lại).
- Deferred (5, xem frontmatter): đối chiếu bộ Danh mục với Money Manager 4.13.3; deploy rules + index + `createHousehold` lên `dev`; CI web chưa gọi Command thật; mã lỗi offline thật của Android ở S3.
- Bị loại: mọi dòng `reject` trong Review Triage Log, mỗi dòng có lý do. Chủ yếu là tình huống chưa thể xảy ra ở 2.1 (chưa có rời/xoá Hộ), lỗi thẩm mỹ, hoặc đã là đánh đổi có chủ ý.

**Đề xuất review tiếp:** `false`. Vòng 3 là vòng follow-up, chỉ vá 2 mục medium (đều là thêm test), không vá high nên đã hội tụ. Số bản vá theo mức: high 0, medium 2, low 0.

**Kiểm tra đã chạy (trên cây cuối):**
- `dart run build_runner build`: OK.
- `dart format` (lib, test, integration_test, tool, test_driver): 0 file đổi.
- `flutter analyze`: không có issue.
- `check_imports`: OK.
- `flutter test`: 1033 pass.
- `npm --prefix functions run lint` và `build`: OK.
- Trên Emulator: functions 112/112, rules 110/110.
- Automation Android (`flutter test integration_test --flavor dev` trên emulator-5554 với Firebase Emulator, `createHousehold` đã nạp): pass, gồm kiểm Kỳ mới.
- Vòng 3 chạy lại toàn bộ danh sách trên cây cuối; `dart format` chạy theo thư mục vì danh sách `git ls-files` quá dài cho dòng lệnh Windows.

**Rủi ro còn lại:**
- Trên `dev`, Hộ chưa dùng được cho tới khi deploy tay `firestore:rules`, `firestore:indexes` và function `createHousehold`. Trước khi deploy, người dùng chờ ở splash (không bị đưa tới S3); lỗi được báo với mã `failed-precondition`.
- Bộ Danh mục mặc định là giả định, Vuong cần đối chiếu.
- Lỗi đọc danh sách Hộ khiến người dùng kẹt ở splash, không có nút thử lại. Mở app lần đầu khi offline với cache rỗng cũng vậy.
- Từ 2.4/2.7 (khi có rời/vào Hộ): cache chỉ có membership đã kết thúc có thể thoáng qua S3; `permission-denied` sau khi rời Hộ sẽ bị báo lỗi như nhiễu. Hai story này cần xử lý.
- Danh mục mặc định chưa có khoá ổn định: story phí chuyển khoản (Epic 3) phải tự chọn cách tìm "Phí" (ví dụ thêm trường hoặc `settings`) thay vì so theo tên, vì tên đổi được và khác theo ngôn ngữ.
- `/security-review` chưa chạy trong phiên này; đây là bước gate trước PR của script.
