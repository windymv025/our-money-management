---
title: 'Story 2.5: Thuộc nhiều Hộ và chuyển qua lại'
type: 'feature'
created: '2026-11-30'
baseline_revision: 'c2e5d5f6200348d42069d1247b67cb195c242abb'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Rules mới của `users/{uid}` (trường `last_household_id`) chưa được deploy lên `dev`; trước khi deploy, mỗi lần đổi Hộ trên `dev` bị từ chối lưu (báo lỗi `SaveSettingsFailedError(permission-denied)`) và mở lại app không nhớ Hộ dùng gần nhất.
    evidence: |-
      CD khi merge chỉ đưa bản web lên `dev`, không deploy `firestore:rules` (như deferred của Story 2.4). Việc đổi Hộ trong phiên vẫn chạy vì Hộ đã chọn giữ trong bộ nhớ. Cần deploy `firestore:rules` lên `dev`.
    location: >-
      firestore.rules
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Một người đã thuộc được nhiều Hộ (Story 2.1 tạo, 2.4 vào bằng Lời mời), nhưng `household-switcher` chưa bấm được, không có danh sách Hộ (S9). App luôn mở Hộ mới nhất, nên không chọn được Hộ khác và mở lại app không vào Hộ dùng gần nhất. S3 cũng chỉ dành cho người chưa có Hộ: router đẩy người đã có Hộ ra khỏi S3.

**Approach:**
- Switcher bấm được (có ▾). Bấm mở bottom sheet S9:
  - danh sách các Hộ `active` kèm Vai trò, Hộ hiện tại có dấu check;
  - cuối danh sách: "Tạo Hộ mới" (→ S3) và "Tham gia bằng mã" (→ S4 trống).
- Chọn Hộ khác thì đặt Hộ đó làm Hộ của phiên. Toàn app đọc `currentHouseholdProvider` nên đổi theo.
- Hộ dùng gần nhất lưu ở `users/{uid}.last_household_id` (spine AD-3: dữ liệu của một người dùng nằm ở `users/{uid}`). App đọc trường này một lần khi khởi động hoặc đăng nhập để chọn Hộ mở đầu.
- S3 mở được khi đã có Hộ: có nút "Huỷ", tạo xong thì tự về Home của Hộ mới.

## Boundaries & Constraints

**Always:**
- Thứ tự chọn Hộ (`currentHouseholdIdOf(memberships, preferred:, lastUsed:)`), chỉ xét membership `active`:
  1. `preferred`: Hộ của phiên, do S9/S3/S4 đặt;
  2. `lastUsed`: giá trị `last_household_id` đọc lúc bắt đầu phiên;
  3. Hộ mới nhất (`householdId` lớn nhất), như cũ.
  Không có membership `active` → `null`.
- `lastUsed` chỉ đọc **một lần** cho mỗi uid: phần tử đầu tiên của `UserSettingsRepository.watch(uid)`. Provider `lastUsedHouseholdId` (keepAlive, `Future<String?>`, chạy lại khi uid đổi).
  - Lỗi đọc → `null`.
  - Đang đọc → `currentHouseholdId` là loading.
  - Vì vậy máy khác đổi Hộ giữa phiên không làm Hộ trên máy này nhảy theo.
- `PreferredHouseholdId.set(hid)`: khi giá trị đổi, đặt state rồi gọi `userSettingsRepository.saveLastHousehold(uid, hid)` không chờ (`unawaited`). Lưu thất bại thì repository đã báo lỗi chỉ kèm mã; phiên vẫn giữ Hộ đã chọn.
  - S4 (vào Hộ hoặc "Mở Hộ") đã gọi `set`, nên S4 tự được lưu.
  - S3 tạo Hộ xong cũng gọi `set`.
- `users/{uid}.last_household_id`:
  - client tự ghi (merge một trường), offline-first như các cài đặt khác;
  - Rules nhận khi giá trị là chuỗi UUID v7 chữ thường (`^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$`), cấm `null`, cấm xoá trường;
  - Rules không kiểm Thành viên (chỉ kiểm sở hữu và hình dạng, AD-6). App bỏ qua giá trị không ứng với membership `active`.
- S9 (`HouseholdSwitcherSheet`, DESIGN `bottom-sheet`):
  - tiêu đề "Chọn Hộ";
  - mỗi Hộ `active` một hàng: icon nhà, tên Hộ, dưới tên là Vai trò (`roleLabel`); Hộ hiện tại có icon check và semantics `selected`;
  - sắp theo tên (không phân biệt hoa thường), trùng tên thì theo `id`;
  - sau danh sách: "Tạo Hộ mới", "Tham gia bằng mã", và nút "Đóng";
  - hàng cao ≥ 48 dp; ở 360 px và chữ 200% không tràn;
  - Hộ nào đang tải thì cả danh sách hiện vòng quay; Hộ đọc lỗi hoặc `null` (đã xoá, không còn `active`) thì không hiện.
- Bấm một Hộ khác: đóng sheet, `set(hid)`, `context.go(AppRoutes.home)`. Bấm Hộ hiện tại: chỉ đóng sheet.
- "Tạo Hộ mới" → đóng sheet, `go('/create-household')`. "Tham gia bằng mã" → đóng sheet, `go('/join')`.
- Switcher: có icon `expand_more` sau tên. Semantics là nút, nhãn "Hộ: {tên}" và gợi ý "Đổi Hộ". Mọi chỗ đặt `HouseholdIdentity` (top bar, sidebar) đều mở S9.
- Router: đã đăng nhập, đã đồng ý, có Hộ, đang ở S3 → ở yên (trước đây về Home). Các quy tắc khác của `authRedirect` giữ nguyên.
- S3:
  - "Huỷ" (→ Home) chỉ hiện khi `currentHouseholdId` là `AsyncData` khác `null`;
  - tạo thành công → `set(hid)` rồi chờ `currentHouseholdId == hid` mới `go(home)`, theo khuôn `JoinHouseholdScreen._open`. Áp cho cả lần tạo Hộ đầu tiên, vì router không còn tự rời S3.
- Đổi Hộ chạy cả khi offline (dữ liệu từ cache). Tạo Hộ và vào Hộ vẫn cần mạng như cũ.
- Chuỗi giao diện chỉ qua ARB `vi` + `en`. Domain thuần Dart. Chỉ `data/` gọi Firestore. Không log tên Hộ.

**Never:**
- Không thêm Command, không đổi Functions.
- Không đổi Rules của `households/**`.
- Không lưu Hộ dùng gần nhất ra ổ đĩa, `localStorage` hay `shared_preferences`.
- Không làm snackbar đổi Vai trò hay "Bạn không còn trong Hộ" (Story 2.6, 2.7, 2.8).
- Không deploy, không chạy test trên `dev`/`prod`, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Mở S9 | 2 Hộ: "Nhà Lan" (Người xem), "Nhà Minh" (Chủ hộ, hiện tại) | 2 hàng theo tên kèm Vai trò; "Nhà Minh" có check; cuối có "Tạo Hộ mới", "Tham gia bằng mã" | — |
| Chọn Hộ khác | bấm "Nhà Lan" | về Home, switcher "Nhà Lan", chip "Người xem", không có [+], bottom-nav 4 ô; lưu `last_household_id` | lưu lỗi → báo lỗi chỉ kèm mã, vẫn ở "Nhà Lan" |
| Một Hộ | chỉ "Nhà Minh" | S9 có một hàng (check) và hai lối | — |
| Mở lại app | `last_household_id` = Hộ cũ hơn, vẫn `active` | Home của Hộ đó, không phải Hộ mới nhất | — |
| Hộ gần nhất không còn | `last_household_id` không `active` hoặc lạ | Hộ mới nhất | — |
| Không đọc được `users/{uid}` | lỗi stream | Hộ mới nhất | — |
| Máy khác đổi Hộ giữa phiên | `last_household_id` đổi trên server | máy này giữ Hộ đang xem | — |
| Tạo Hộ mới từ S9 | S3 có "Huỷ"; tạo "Nhà 2" | Home của "Nhà 2", chip "Chủ hộ"; S9 có cả hai Hộ | lỗi như S3 cũ |
| Huỷ ở S3 | bấm "Huỷ" | về Home, Hộ cũ | — |
| Tham gia bằng mã | từ S9 | S4 với ô mã trống, có "Huỷ" | như S4 |
| Hộ trong danh sách đang tải | `watchHousehold` chưa trả | S9 hiện vòng quay thay cho danh sách | — |

</intent-contract>

## Code Map

- `lib/domain/household/current_household.dart` -- `currentHouseholdIdOf(memberships, {preferred})`. Thêm `lastUsed`; doc comment bỏ câu "Story 2.5 replaces…".
- `lib/domain/household/household.dart` -- `HouseholdMembership`, `CurrentHousehold` (`id`, `name`, `role`).
- Thêm `lib/domain/household/household_choice.dart`: `HouseholdChoice {id, name, role, isCurrent}` (`toString` không có tên) và hàm thuần `householdChoicesOf(...)`.
- `lib/app/providers.dart`:
  - `PreferredHouseholdId` (:~135), thêm lưu khi `set`;
  - `currentHouseholdId` (:~155), thêm `lastUsed`;
  - `currentHousehold`, `householdMemberships`, `userSettingsRepository`, `authStateProvider`;
  - thêm `lastUsedHouseholdId`, `householdById` (family, autoDispose, `watchHousehold`) và `householdChoices` (autoDispose).
- `lib/domain/settings/user_settings.dart` -- `UserSettings`, thêm `lastHouseholdId` (constructor, `==`, `hashCode`, `toString`).
- `lib/domain/settings/user_settings_repository.dart` -- thêm `saveLastHousehold(uid, householdId)`, cùng hợp đồng với `saveLanguage`.
- `lib/data/firestore/firestore_user_settings_repository.dart`:
  - hằng `lastHouseholdIdField = 'last_household_id'`;
  - `userSettingsFrom` đọc trường này: chuỗi không rỗng, nếu không thì `null`;
  - `_save` dùng lại.
- `firestore.rules` (:113-176, khối `users/{uid}`) -- `settingKeys()`, `validValue()` và comment đầu khối. Theo AGENTS.md, đọc AD-3..6 trước khi sửa. Giao cho subagent `firebase:firestore-rules-author`.
- `test/rules/firestore.test.ts` (:228-380, `describe('users/{uid}…')`) -- khuôn `seed`/`as`, `assertSucceeds`/`assertFails`.
- `lib/presentation/household/household_identity.dart`:
  - `HouseholdSwitcher` thêm `onTap` và chevron;
  - `HouseholdIdentity` mở sheet;
  - doc comment bỏ câu "cannot be tapped".
- Thêm `lib/presentation/household/household_switcher_sheet.dart` (S9) và `showHouseholdSwitcherSheet(context)`. Có thể theo `home_screen_hint_sheet.dart` hoặc `InviteSheet` trong `members_screen.dart` cho bottom sheet.
- `lib/app/router.dart` -- `authRedirect` (:~231-246): dòng `if (onSignIn || onConsent || onCreateHousehold) return AppRoutes.home;` và doc comment.
- `lib/presentation/household/create_household_controller.dart` -- `submit` đặt `preferred` khi `Ok`. `create_household_screen.dart` -- doc "No top bar and no way back", nút "Huỷ", chờ rồi `go(home)`.
- `lib/presentation/household/join_household_screen.dart` (:119-160) -- khuôn `_open`/`listenManual` cho S3.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- dùng lại `commonCancel`, `commonClose`, `roleOwner…`, `createHouseholdTitle`. Thêm `householdSwitcherTitle`, `householdSwitcherHint`, `householdSwitcherCreate`, `householdSwitcherJoin`.
- Test:
  - `test/support/fake_user_settings_repository.dart` -- thêm `saveLastHousehold`, giữ `lastHouseholdId` ở mọi lần lưu khác; thêm `FakeSettingsMethod.lastHousehold`;
  - `test/support/fake_household_repository.dart` -- `testHousehold(id:, name:, role:)` có sẵn;
  - `test/app/auth_redirect_test.dart`, `test/app/current_household_provider_test.dart`, `test/domain/household/current_household_test.dart`;
  - `test/data/firestore/firestore_user_settings_repository_test.dart`;
  - `test/presentation/shell/app_shell_test.dart` + `test/support/shell_harness.dart`;
  - `test/presentation/household/create_household_screen_test.dart`;
  - các golden có switcher sẽ đổi vì có chevron: shell, home, household…
- `integration_test/app_test.dart` -- `_joinWithInviteLink` (:1277): người thứ hai ở "Nhà E2E" (Người ghi), sau bước "A wrong code is refused" (:~1370) và trước khi Chủ hộ đăng nhập lại. Có sẵn `_readDocument`, `_pumpUntilFound`, `_tap`, `takeScreenshot`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/household/current_household.dart` -- thêm `lastUsed`, theo thứ tự ở Always.
- `lib/domain/household/household_choice.dart` -- `HouseholdChoice` và `householdChoicesOf({memberships, households: Map<String, CurrentHousehold?>, currentId})`:
  - chỉ membership `active` có Hộ khác `null` trong map;
  - tên và Vai trò lấy từ `CurrentHousehold`;
  - sắp theo tên viết thường rồi theo `id`.
- `lib/domain/settings/*`, `lib/data/firestore/firestore_user_settings_repository.dart` -- `lastHouseholdId` và `saveLastHousehold` như Code Map.
- `firestore.rules` -- thêm `last_household_id` vào khoá cho phép, kiểm định dạng UUID v7, cập nhật comment. Giao cho subagent `firebase:firestore-rules-author`.
- `test/rules/firestore.test.ts`, cho chủ document:
  - nhận UUID v7 khi `create` và `update`;
  - từ chối số, chuỗi không phải UUID, UUID chữ hoa, UUID v4, `null`, xoá trường;
  - người khác ghi vào trường này bị từ chối.
- `lib/app/providers.dart`:
  - `lastUsedHouseholdId`;
  - `currentHouseholdId` dùng nó (loading thì chờ, lỗi thì `null`);
  - `PreferredHouseholdId.set` lưu;
  - `householdById(hid)`;
  - `householdChoices`: `AsyncValue<List<HouseholdChoice>>`, loading khi memberships hoặc bất kỳ Hộ `active` nào đang tải.
- `lib/presentation/household/household_switcher_sheet.dart` + `household_identity.dart` -- S9 và switcher bấm được, như Always.
- `lib/app/router.dart` -- S3 ở yên khi có Hộ; cập nhật doc.
- `create_household_controller.dart`, `create_household_screen.dart` -- "Huỷ", đặt `preferred`, chờ `currentHouseholdId == hid` rồi `go(home)`.
- ARB `vi`/`en` -- chuỗi mới, vi có `@description`. Chạy `flutter pub get` để sinh `lib/l10n/gen/`.
- Unit test:
  - `current_household_test.dart`: thứ tự preferred > lastUsed > newest, lastUsed không `active`;
  - `household_choice_test.dart`;
  - adapter: `userSettingsFrom` có hoặc thiếu trường, `saveLastHousehold` merge đúng trường, báo lỗi chỉ kèm mã.
- `test/app/current_household_provider_test.dart`:
  - mở bằng lastUsed;
  - lastUsed đổi giữa phiên thì không nhảy;
  - lỗi đọc hoặc đang đọc settings;
  - `set` gọi `saveLastHousehold` với uid đúng;
  - uid đổi thì đọc lại.
- `test/app/auth_redirect_test.dart` -- S3 có Hộ thì ở yên; các ca cũ giữ nguyên.
- `test/presentation/household/household_switcher_test.dart` (hoặc trong `app_shell_test.dart`), mọi dòng bảng I/O phía giao diện:
  - compact (top bar) và expanded (sidebar);
  - đổi Hộ chủ → xem thì [+] mất, bottom-nav 4 ô, chip đổi;
  - "Tạo Hộ mới" → S3 có "Huỷ"; "Tham gia bằng mã" → S4;
  - vòng quay khi Hộ đang tải;
  - 360 px + chữ 200% không tràn; vi/en; semantics nút của switcher;
  - golden `household_switcher_sheet_compact` (sáng, vi) cho windows + linux.
- `test/presentation/household/create_household_screen_test.dart`:
  - có Hộ → "Huỷ" về Home;
  - không có Hộ → không có "Huỷ";
  - tạo xong khi đã có Hộ → Home của Hộ mới;
  - lần tạo đầu tiên vẫn tới Home.
- Golden có switcher -- cập nhật bằng `--update-goldens` (thay đổi giao diện có chủ đích: chevron). Có cả windows lẫn linux; linux sinh trong container Linux với Flutter 3.50.1 (Docker có sẵn trên máy).
- `integration_test/app_test.dart`, trong `_joinWithInviteLink`, sau mã sai:
  - người thứ hai mở switcher → S9 có "Nhà E2E · Người ghi" (ảnh `09g-switcher`);
  - "Tạo Hộ mới" → S3 → tạo "Nhà E2E 2" → Home với chip "Chủ hộ";
  - mở S9 → chọn "Nhà E2E" → chip "Người ghi" (ảnh `09h-switched`);
  - REST: `users/{uid2}.last_household_id == householdId`.

**Acceptance Criteria:**
- Given người dùng thuộc 2 Hộ, when bấm `household-switcher` ở top bar (compact) hoặc sidebar (expanded), then S9 liệt kê đúng 2 Hộ kèm Vai trò của mình ở từng Hộ, cuối có "Tạo Hộ mới" và "Tham gia bằng mã".
- Given đang ở Hộ mình là Chủ hộ, when chọn Hộ mình là Người xem trong S9, then app về Home của Hộ đó, switcher hiện tên Hộ đó, chip "Người xem", không còn [+], và chỉ một Hộ hiện tại.
- Given `users/{uid}.last_household_id` là một Hộ `active` cũ hơn Hộ mới nhất, when mở lại app (provider dựng lại), then app vào Home của Hộ đó.
- Given Rules trên Emulator, when chủ document ghi `last_household_id` là UUID v7, then được nhận; when ghi giá trị khác hoặc người khác ghi, then bị từ chối.
- Given automation test Android trên Emulator, when người thứ hai tạo Hộ thứ hai rồi đổi lại "Nhà E2E", then có ảnh `09g-switcher` và `09h-switched`, server có `last_household_id` đúng, và luồng Chủ hộ phía sau vẫn pass.

## Spec Change Log

## Review Triage Log

### 2026-11-30 — Review pass
- verdicts: 32 findings — high 0, medium 3, low 22, false 7, maybe-false 0
- findings:
  - `[false]` `[reject]` (Blind) `tool/automation/run_epic.sh` mất bit thực thi (100755 → 100644). Mode đổi chỉ có trong file diff dựng bằng index tạm; index thật vẫn `100755`, `git status` không thấy file này đổi, nên commit không mang thay đổi này.
  - `[low]` `[reject]` (Blind) App chờ document settings lúc khởi động mà không có timeout. Memberships đã phải chờ máy chủ trả lời (`watchMemberships`), còn `users/{uid}` được đọc từ cache ngay từ lần đăng nhập đầu (ngôn ngữ cũng đọc nó). Firestore luôn trả snapshot cache, nên không có lần treo mới; thêm timeout là thêm nhánh.
  - `[low]` `[patch]` (Blind) `app_locale_test` bỏ ca settings đang tải rồi mới lỗi. Đã vá: giữ ca "lỗi ngay từ đầu" và thêm lại ca đang tải → `emitError` → ngôn ngữ thiết bị, vào được Hộ. Ca này lộ ra một lỗi thật: `lastUsedHouseholdId` nghe với `cancelOnError: true`, nên lỗi bị giữ lại tới khi huỷ xong, và Hộ có thể loading mãi (app kẹt ở splash). Đã bỏ `cancelOnError`; listener vẫn huỷ ngay sau sự kiện hoặc lỗi đầu tiên.
  - `[low]` `[reject]` (Blind) Đọc một lần lấy snapshot đầu, thường là từ cache, nên trên máy đã dùng, Hộ chọn ở máy khác không có tác dụng. Đúng như spec chốt ("phần tử đầu tiên của `watch(uid)`"). Mở Hộ mà chính máy đó dùng gần nhất vẫn là cách hiểu hợp lý của "Hộ dùng gần nhất". Chờ snapshot máy chủ kèm timeout là thêm cơ chế mới.
  - `[low]` `[reject]` (Blind) Bỏ redirect S3 → Home: Command commit mà mất câu trả lời, hoặc Hộ đến từ đường khác, thì người dùng ở lại S3. `createHousehold` idempotent theo `hid` (`create_household.ts:18-23`, `:130-139`), nên "Thử lại" trả `Ok` rồi S3 tự về Home. Khi Hộ đến từ đường khác, nút "Huỷ" hiện ra. Nhánh REST của E2E chỉ là đường của CI web.
  - `[low]` `[reject]` (Blind) S9 trống khi không đọc được memberships. Lúc đó `currentHouseholdId` lỗi và router đưa app về splash, nên sheet chỉ mở được nếu lỗi xảy ra đúng lúc đang mở. Hiếm, mà sửa phải thêm chuỗi và nhánh.
  - `[false]` `[reject]` (Blind) Một Hộ không bao giờ tải xong làm cả danh sách quay mãi khi offline. App dùng cache persistent; khi offline, Firestore trả snapshot cache `exists:false` cho document chưa có, nên `watchHousehold` trả `null` và Hộ đó bị bỏ khỏi danh sách, không loading mãi.
  - `[low]` `[reject]` (Blind) Sắp theo `toLowerCase()` xếp tên tiếng Việt có dấu sai chỗ (ví dụ "Đ" sau "Z"). Chỉ ảnh hưởng thứ tự vài Hộ của một gia đình. Repo chưa có hàm bỏ dấu, nên sửa phải thêm hàm mới.
  - `[low]` `[reject]` (Blind) `lastUsedHouseholdId` phức tạp (`Completer`, `late` subscription), có thể dùng `.first`. Code chạy đúng và có test; stream Firestore và fake đều bất đồng bộ, nên `late` không bị đọc trước khi gán. Viết lại là đổi kiểu dáng, không sửa lỗi.
  - `[low]` `[reject]` (Blind) `householdById` mở thêm listener, mỗi lần mở sheet lại đăng ký lại. Cache Firestore trả ngay, và mỗi gia đình chỉ có vài Hộ; sửa phải đổi `currentHousehold`.
  - `[low]` `[reject]` (Blind) S3 chờ mãi Hộ mới khi memberships lỗi. Cùng loại "quay mãi sau khi vào Hộ" đã loại ở Story 2.4: lỗi memberships làm hỏng cả app, không riêng S3, và Hộ đã được tạo. Sửa phải thêm timeout và nhánh.
  - `[medium]` `[patch]` (Blind) Không có test nào ở bề mặt app kiểm "mở lại app → Hộ dùng gần nhất"; AC3 chỉ được kiểm ở provider. Đã vá: thêm test widget dựng app với `lastHouseholdId` là Hộ cũ hơn (Home của Hộ đó), và bước E2E người thứ hai đăng xuất rồi đăng nhập lại thì thấy "Nhà E2E", không phải "Nhà E2E 2".
  - `[low]` `[patch]` (Blind) Test Rules thiếu ca xoá trường bằng `deleteField()`, và dòng comment đầu file quá dài. Đã vá: thêm `assertFails` cho `update({last_household_id: deleteField()})`, ngắt lại dòng comment. Ca khoá lạ đã có trong test `users/{uid}` từ Story 1.7.
  - `[low]` `[reject]` (Edge) Snapshot đầu từ cache cũ. Cùng gốc và cùng lý do với dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Stream settings không bao giờ phát thì app ở mãi splash. Cùng gốc và cùng lý do với dòng Blind về timeout.
  - `[low]` `[reject]` (Edge) S3 bị huỷ trong lúc `create()` đang chạy thì Hộ đã tạo nhưng không thành Hộ của phiên. S3 không có đường lùi khi đang bận ("Huỷ" và "Tôi có mã mời" đều tắt); chỉ nút back của trình duyệt mới làm được. Hộ vẫn có trong S9, và đặt Hộ cho người đã chủ động rời đi là một hành vi mới.
  - `[low]` `[reject]` (Edge) S3 kẹt khi memberships lỗi. Cùng gốc và cùng lý do với dòng Blind tương ứng.
  - `[false]` `[reject]` (Edge) `fireImmediately` khớp ngay nên `_opening` còn mở sau `_goHome`, có thể gọi `go(home)` lần nữa. `_goHome` đi Home trong microtask; S3 bị gỡ khỏi cây và `dispose` đóng `_opening`; `mounted` chặn mọi lần gọi sau. Không có lần chuyển trang thứ hai.
  - `[low]` `[reject]` (Edge) Membership của Hộ được chọn kết thúc giữa lúc liệt kê và lúc bấm, nên một id không `active` được lưu. App bỏ qua `last_household_id` không `active` (`currentHouseholdIdOf`), và Story 2.7/2.8 sẽ có thông báo "không còn trong Hộ". Hiếm, mà sửa phải thêm nhánh.
  - `[low]` `[reject]` (Edge) S9 trống khi memberships lỗi. Cùng gốc và cùng lý do với dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Bỏ redirect S3 → Home. Cùng gốc và cùng lý do với dòng Blind tương ứng.
  - `[false]` `[reject]` (Edge) `run_epic.sh` mất bit thực thi. Cùng phản bác với dòng Blind: index thật vẫn là `100755`.
  - `[low]` `[patch]` (VG) Không có test cho trường hợp stream của một Hộ lỗi trong `householdChoices`. Đã vá: thêm ca `householdAnswers[id] = Stream.error(...)`, kỳ vọng `AsyncData` chỉ còn Hộ kia, không loading.
  - `[low]` `[reject]` (VG, other) S3 không tự rời khi Hộ đến từ đường khác. Cùng gốc và cùng lý do với dòng Blind về redirect S3.
  - `[medium]` `[patch]` (Intent) AC3 ở bề mặt mở app chỉ được kiểm ở provider. Cùng gốc và cùng bản vá với dòng Blind về test mở lại app.
  - `[medium]` `[reject]` (Intent) Trên `dev`, AC3 chưa quan sát được cho tới khi deploy Rules. Đã ghi trong `deferred` từ lúc lập spec; không thêm lần nữa.
  - `[low]` `[reject]` (Intent) Cách hiểu theo máy (A2) với cách hiểu theo người dùng (A1). Spine AD-3 đặt dữ liệu của một người dùng ở `users/{uid}`, nên A1 là cách hiểu được chọn; trong phiên đã có test "đọc một lần".
  - `[false]` `[reject]` (Intent) Hộ mở bằng phương án dự phòng không được lưu, nên giá trị đã lưu bị cũ. Lần mở sau, `lastUsed` vẫn không `active` nên lại mở Hộ mới nhất, giống hệt kết quả nếu có lưu. Không có kết quả sai.
  - `[false]` `[reject]` (Intent) Không có ô nhập mã ngay trong S9 (cách hiểu C2). S4 chính là bước "nhập mã" (ô mã trống), đúng "→ nhập mã → S4"; S3 "Tôi có mã mời" cũng dẫn tới S4 như vậy.
  - `[low]` `[reject]` (Intent) Các màn ngoài khung app chưa được test khi đổi Hộ. Mọi màn đọc cùng một `currentHouseholdProvider`, và đổi Hộ thì về Home; khung app, chip, [+] và bottom-nav đã có test.
  - `[low]` `[reject]` (Intent) Đổi định tuyến S3 nằm ngoài bề mặt của epic. Cùng gốc và cùng lý do với dòng Blind về redirect S3; cần thiết để "Tạo Hộ mới" (→ S3) chạy được khi đã có Hộ.
  - `[false]` `[reject]` (Intent) Switcher bấm được cả khi chỉ có một Hộ. "Tạo Hộ mới" và "Tham gia bằng mã" nằm trong S9, nên người có một Hộ cũng phải mở được; đây không phải lỗi.

## Design Notes

**Vì sao đọc `last_household_id` một lần mỗi phiên:** nếu `currentHouseholdId` theo dõi trường này liên tục, đổi Hộ trên web sẽ làm điện thoại đang mở nhảy sang Hộ khác. "Hộ dùng gần nhất" chỉ có nghĩa lúc mở app (UX-DR345). Trong phiên, `preferred` (bộ nhớ) quyết định.

**Vì sao S3 tự chuyển trang:** router không còn đẩy người có Hộ ra khỏi S3, nên S3 phải tự về Home sau khi tạo. Chờ `currentHouseholdId == hid` (như S4) để không thoáng thấy Hộ cũ:

```dart
ref.read(preferredHouseholdIdProvider.notifier).set(hid);
_opening = ref.listenManual(currentHouseholdIdProvider, (_, next) {
  if (next.value == hid) { _opening?.close(); context.go(AppRoutes.home); }
}, fireImmediately: true);
```

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: 0 file đổi
- `flutter analyze` -- expected: không có issue
- `dart run tool/check_imports.dart` -- expected: exit 0
- `flutter test` -- expected: tất cả pass; golden windows + linux đã cập nhật
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: pass (không đổi)
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: tất cả pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: pass, có ảnh `09g-switcher`, `09h-switched`

## Auto Run Result

Status: done

**Tóm tắt:**
- `household-switcher` bấm được (có ▾) và mở S9 ở cả top bar lẫn sidebar.
- S9 liệt kê các Hộ `active` theo tên, kèm Vai trò; Hộ hiện tại có dấu check. Cuối danh sách có "Tạo Hộ mới" (→ S3) và "Tham gia bằng mã" (→ S4 trống).
- Chọn Hộ khác thì cả app đổi theo và về Home. Hộ đó được lưu vào `users/{uid}.last_household_id`.
- Mở lại app hoặc đăng nhập lại thì vào Hộ dùng gần nhất. Thứ tự chọn: Hộ của phiên > Hộ dùng gần nhất (đọc một lần mỗi phiên) > Hộ mới nhất.
- S3 mở được khi đã có Hộ: có "Huỷ", tạo xong tự về Home của Hộ mới.

**File đã đổi:**
- `lib/domain/household/current_household.dart`: thêm tham số `lastUsed` vào thứ tự chọn Hộ.
- `lib/domain/household/household_choice.dart` (mới): `HouseholdChoice` và `householdChoicesOf`.
- `lib/domain/settings/user_settings.dart`, `user_settings_repository.dart`: thêm `lastHouseholdId` và `saveLastHousehold`.
- `lib/data/firestore/firestore_user_settings_repository.dart`: đọc và ghi `last_household_id`.
- `lib/app/providers.dart`:
  - thêm `lastUsedHouseholdId`, `householdById`, `householdChoices`;
  - `PreferredHouseholdId.set` lưu Hộ;
  - `currentHouseholdId` dùng Hộ dùng gần nhất.
- `lib/app/router.dart`: S3 ở yên khi đã có Hộ.
- `lib/presentation/household/household_switcher_sheet.dart` (mới): màn S9.
- `household_identity.dart`: switcher bấm được.
- `create_household_controller.dart`, `create_household_screen.dart`: "Huỷ", tự về Home sau khi tạo.
- `lib/l10n/app_vi.arb`, `app_en.arb`: 4 chuỗi mới.
- `firestore.rules`: `users/{uid}` nhận `last_household_id` (UUID v7 chữ thường); `test/rules/firestore.test.ts` có test cho trường này.
- Test:
  - domain, adapter, provider, redirect;
  - S3, S9 (`household_switcher_test.dart`, golden `household_switcher_sheet_compact` windows + linux);
  - fake `FakeUserSettingsRepository` và `FakeHouseholdRepository`;
  - golden shell và home_screen_hint (có chevron).
- `integration_test/app_test.dart`: luồng `_switchHouseholds` (ảnh `09g-switcher`, `09h-switched`), rồi đăng nhập lại và vào đúng "Nhà E2E".

**Kết quả review:** 32 phát hiện: high 0, medium 3, low 22, false 7.
- Đã vá (1 medium, 3 low; patched theo entry: medium 1, low 3):
  - AC3 chưa được kiểm ở bề mặt app: thêm test widget và bước E2E đăng nhập lại;
  - `app_locale_test` mất ca đang tải rồi mới lỗi. Ca này lộ ra lỗi `cancelOnError` trong `lastUsedHouseholdId` (Hộ loading mãi), đã sửa;
  - test Rules xoá trường bằng `deleteField()`, ngắt dòng comment;
  - test `householdChoices` khi stream của một Hộ lỗi.
- Deferred: không thêm mục mới. Mục deploy `firestore:rules` lên `dev` đã ghi từ lúc lập spec.
- Bị loại (lý do từng dòng ở Review Triage Log):
  - timeout khi chờ settings;
  - snapshot đầu đọc từ cache;
  - bỏ redirect S3 → Home (Command idempotent, có "Huỷ");
  - S9 trống khi memberships lỗi;
  - sắp tên có dấu;
  - `lastUsedHouseholdId` phức tạp;
  - listener trùng của `householdById`;
  - S3 chờ mãi;
  - S3 bị huỷ khi đang tạo;
  - membership kết thúc giữa lúc bấm;
  - Hộ dùng gần nhất trên `dev` (đã có trong deferred);
  - cách hiểu theo máy;
  - các màn ngoài khung app;
  - đổi định tuyến S3.
- Sai (false):
  - mode của `run_epic.sh` (do index tạm, không có thật);
  - Hộ không tải xong khi offline;
  - `fireImmediately`;
  - Hộ dự phòng không được lưu;
  - ô nhập mã trong S9;
  - switcher bấm được khi chỉ có một Hộ.

**Đề xuất review tiếp:** `false`. Lượt đầu chỉ vá 1 entry medium và không có high.

**Kiểm tra đã chạy (sau bản vá):**
- `dart run build_runner build`: OK.
- `dart format` (lib, test, integration_test, tool, test_driver): 0 file đổi.
- `flutter analyze`: không có issue. `check_imports`: OK.
- `flutter test`: 1335 pass, 1 skip có sẵn.
- Functions lint và build: pass.
- Emulator: Functions 202/202, Rules 157/157.
- Automation Android (emulator-5554, Firebase Emulator): pass. `redeemInvite` đã nạp, nên luồng đổi Hộ và đăng nhập lại có chạy.

**Rủi ro còn lại:**
- Rules `users/{uid}` chưa deploy lên `dev`: trên `dev`, lưu Hộ dùng gần nhất bị từ chối (deferred).
- Nhánh REST tạo Hộ trong E2E (chỉ chạy ở CI web khi không có Functions) giờ tự gọi `go(home)`; chưa chạy cục bộ.
- Rules do phiên cài đặt tự viết, vì subagent `firebase:firestore-rules-author` không khởi động được ở đây. Đã có test Emulator đầy đủ.
- Nút "Đóng" của S9 nằm ở đầu sheet (theo DESIGN `bottom-sheet` và các sheet khác), không nằm sau hai lối ra.
