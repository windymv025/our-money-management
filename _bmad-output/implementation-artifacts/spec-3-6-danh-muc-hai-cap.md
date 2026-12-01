---
title: 'Story 3.6: Danh mục hai cấp'
type: 'feature'
created: '2026-12-01'
baseline_revision: '5d0c96e1ce8bcca9e7030c3cf9727122d6e9357c'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-4-tai-khoan-tien-va-nhom.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-5-quy-chung.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Hộ có bộ Danh mục mặc định (Command `createHousehold` ghi vào `households/{hid}/categories`) nhưng app không đọc, không sửa được Danh mục nào: chưa có entity, kênh đồng bộ, Rules cho client ghi, màn S30 (`/household/categories` chỉ là empty-state), bộ chọn cho Story 3.8, và chưa có S23 Cài đặt Hộ để bật/tắt "Danh mục con". Thêm nữa, document seed thiếu `write_op`/`write_id`/`updated_by` nên `WriteStamp.fromMap` sẽ loại bỏ chúng nếu đọc qua kênh sổ.

**Approach:** Danh mục đi đúng đường của `account_groups` (3.4): entity `Category` → `CategoryChange` qua `LedgerWriter` → outbox → kênh `sharedCategories` → `LedgerStore`/`LedgerSnapshot`; Rules chỉ Chủ hộ ghi. Hàm thuần dựng cây S30, danh sách bộ chọn và nhãn "Cha › Con"; use case tạo/sửa/ẩn/sắp xếp. Màn S30 + form Danh mục (route gốc như S25). Công tắc "Danh mục con" lưu ở `settings/display.subcategories_enabled` (thiếu → bật), đọc vào `CurrentHousehold`, sửa ở S23 tối giản (chỉ hàng này; Story 4.1 thêm Kỳ/ngày đầu tuần).

## Boundaries & Constraints

**Always:**
- **Entity** `Category` (freezed, `lib/domain/categories/category.dart`): `id`, `name`, `kind` (`CategoryKind.income|expense`, wire `income`/`expense`), `parentId` (null = cấp cha), `sortOrder` (`@Default(0)`), `hidden` (`@Default(false)`), `deletedAt`. Document `categories`: `id, name, kind, parent_id, sort_order, hidden, deleted_at, created_by, created_at` + giao thức AD-12. DTO đọc thiếu `sort_order` → 0, thiếu `hidden` → false, `parent_id` thiếu/null → null; giữ trường lạ (`extra`). `kind` bất biến (Rules `keepsIdentity` đã giữ).
- **Seed:** `createHousehold` ghi thêm cho mỗi Danh mục mặc định `hidden: false`, `write_op: 'create'`, `write_id` (một UUID v7 chung cho cả lần seed), `updated_by: uid` — để `CategoryDto.fromMap` đọc được. Không đổi danh sách/tên mặc định.
- **Cấp:** đúng hai cấp. Một Danh mục là "con" khi `parentId` trỏ tới Danh mục còn sống, cùng `kind`, chính nó `parentId == null`; ngược lại (cha không có/đã xoá/khác loại/sâu hơn) nó được xếp như cấp cha. Thứ tự mọi nơi: (`sortOrder`, tên, id); cha theo thứ tự cha, con theo thứ tự trong cha.
- **Ghi:** `CategoryChange` (create/update/delete/restore như `AccountGroupChange`; app chỉ dùng create/update) qua `LedgerWriter`, chỉ sổ chung (`households/{hid}/categories/{id}`), không Lịch sử sửa, giá tra cứu như nhóm (3). ID UUID v7.
- **Rules `categories`:** đọc — `isActiveMember`; tạo — `isHouseholdOwner && stampedWrite && validCreate(id, ['create']) && kind in ['income','expense']`; sửa — `isHouseholdOwner && stampedWrite && validChange(false)`; `delete` thật — cấm. Sửa comment bảng FR-5 đầu file.
- **Hàm thuần** (`lib/domain/categories/category_layout.dart`), mọi hàm bỏ Danh mục đã xoá trừ khi nói khác:
  - `categoryTree(snapshot, kind)` → `CategoryTree(active, hidden)`: `active` = các cha chưa ẩn, mỗi cha kèm các con chưa ẩn; `hidden` = mục "Đã ẩn" theo thứ tự cây: cha đã ẩn (kèm mọi con sống của nó) và con đã ẩn của cha chưa ẩn. `isEmpty` khi loại đó không có Danh mục sống nào.
  - `pickableCategories(snapshot, kind, {required bool subcategoriesEnabled})` → danh sách (cha, con): cha chưa ẩn; con chưa ẩn của cha đó; `subcategoriesEnabled == false` → mọi danh sách con rỗng. Cho bộ chọn của 3.8.
  - `categoryLabel(snapshot, id)` → `"Cha › Con"` hoặc `"Tên"`, kể cả Danh mục đã ẩn hoặc đã xoá; `null` khi không có ID.
  - `parentChoices(snapshot, kind, {String? editingId})` → cha sống chưa ẩn cùng loại, trừ chính nó; cha hiện tại của Danh mục đang sửa luôn có dù đã ẩn.
- **Use case** (`category_use_cases.dart`, trả `Result<void, Failure>`, nhận `LedgerSnapshot`, khuôn `account_use_cases.dart`): `SaveCategory` (tên qua `validateName(name, 50)`; tên trùng được phép; `parentId` phải là cha hợp lệ cùng loại, không phải chính nó; Danh mục còn con sống không nhận cha → `InvalidDataFailure`; tạo mới / đổi cha → `sortOrder` = max cùng cấp đích + 1), `SetCategoryHidden`, `ReorderCategories(snapshot, kind, parentId, orderedIds)` (ID phải đúng tập Danh mục chưa ẩn ở cấp đó; đánh số 0..n−1, chỉ ghi mục đổi), gom trong `CategoryUseCases`. ID không có → `NotFoundFailure`.
- **Ẩn:** ẩn cha thì cha và mọi con của nó rời bộ chọn; cờ `hidden` của con không đổi; bỏ ẩn cha thì các con chưa ẩn quay lại. Không bao giờ ghi gì vào Giao dịch (AD-11).
- **S30** (`CategoriesBody`, `DestinationPage(body:)` của `AppDestination.categories`): chưa nạp → vòng tiến trình. `SegmentedButton` "Chi" · "Thu" (mặc định Chi, trạng thái cục bộ). Khi `subcategoriesEnabled == false`: dòng "Danh mục con đang tắt trong Cài đặt Hộ: khi ghi chỉ chọn được Danh mục cha.". Chủ hộ: nút "Tạo Danh mục" và "Sắp xếp". Danh sách: mỗi cha một hàng (tên; Chủ hộ có nút "Thêm Danh mục con", nhãn đọc "Thêm Danh mục con vào {category}"), các con thụt lề ngay dưới. Chủ hộ chạm hàng → form sửa; người khác chạm không làm gì. Loại không có Danh mục sống → `EmptyState` "Chưa có Danh mục Chi/Thu" với body Chủ hộ "Tạo Danh mục để phân loại các khoản Chi/Thu." + nút "Tạo Danh mục", người khác "Chủ hộ chưa tạo Danh mục nào." Chỉ còn Danh mục đã ẩn → dòng "Mọi Danh mục Chi/Thu đều đã ẩn." Có `hidden` → header thu gọn được "Đã ẩn ({count})" (count = số mục của `hidden`), mặc định thu gọn, khoá `_hidden_categories_expense`/`_hidden_categories_income` qua `collapsedGroupsProvider`; hàng con đã ẩn hiện nhãn "Cha › Con"; Chủ hộ có "Bỏ ẩn" (nhãn đọc "Bỏ ẩn {category}"). Lỗi use case → snackbar `failureMessage`.
- **Sắp xếp (S30):** chế độ thay danh sách: mỗi cha chưa ẩn có tay kéo + "Lên"/"Xuống", dưới nó các con chưa ẩn cũng có tay kéo + "Lên"/"Xuống" (chỉ đổi chỗ trong cùng cha); "Xong" thoát. Dùng lại widget hàng sắp xếp của S24 (tách ra file chung).
- **Form Danh mục** (route gốc ngoài shell, `FullScreenPage`, thanh "Lưu" dính đáy, bọc `WriteAccessGate(manageAccountsAndCategories)`): `AppRoutes.newCategory(kind, {parentId})` = `/category/new/<kind>[?parent=<id>]`, `AppRoutes.editCategory(id)` = `/category/edit/<id>`. Tiêu đề "Tạo Danh mục"/"Sửa Danh mục". Trường theo thứ tự: Loại (chỉ đọc "Chi"/"Thu") → Tên (bắt buộc, 1–50) → "Danh mục cha" (dropdown: "Không có (cấp cha)" + `parentChoices`; Danh mục còn con thì ô tắt với helper "Danh mục này có Danh mục con nên luôn ở cấp cha.") → công tắc "Ẩn" (mặc định tắt) với helper "Không chọn được khi ghi Giao dịch mới. Giao dịch cũ giữ tên và vẫn tính trong báo cáo.". Form bẩn mà đóng → "Bỏ thay đổi?" như S25. Lưu xong (kể cả offline) → `pop` nếu được, không thì `go` S30.
- **Cài đặt "Danh mục con":** `CurrentHousehold.subcategoriesEnabled` (mặc định `true`, vào `==`/`hashCode`) đọc từ `settings/display.subcategories_enabled` (thiếu document/trường hoặc không phải bool → `true`); `combineHouseholdDocuments` nghe thêm document `display`. Ghi qua port mới `HouseholdSettingsRepository.setSubcategoriesEnabled(householdId, {required bool enabled})` (adapter Firestore: `set({subcategories_enabled, server_updated_at: serverTimestamp}, merge: true)`, khuôn `FirestoreUserSettingsRepository._save`: không ném, lỗi → `SyncRejectedFailure` + báo lỗi chỉ mã). Giao diện không chờ máy chủ: công tắc theo giá trị `currentHouseholdProvider` (cache trả ngay, kể cả offline).
- **Rules `settings/display`:** Chủ hộ tạo hoặc sửa, chỉ khoá `subcategories_enabled` (bool) và `server_updated_at` (`stampedNow`); không ai xoá; `period`/`currency` giữ nguyên.
- **S23** (`AppDestination.householdSettings`, `/household/household-settings`, nhãn "Cài đặt Hộ"/"Household settings", không có trong `sidebarItems`): một hàng "Danh mục con" + helper "Khi tắt, lúc ghi Giao dịch chỉ chọn được Danh mục cha. Giao dịch cũ giữ nguyên Danh mục con." Chủ hộ: `Switch`; Người ghi, Người xem: giá trị "Bật"/"Tắt", không công tắc. Lỗi ghi → snackbar `failureMessage`.
- **Điều hướng:** `householdHubItems` = Thành viên & Lời mời · Cài đặt Hộ · Tài khoản tiền · Quỹ · Danh mục · Cài đặt (UX-DR121). Trên cửa sổ expanded (không có hub), S21 có `HubLinkRow(householdSettings)` ở đầu (UX-DR127: Cài đặt Hộ nằm trong "Household & members").
- Chuỗi chỉ qua ARB `vi`/`en`; chuỗi có placeholder thêm override trong `test/support/long_text_localizations.dart`. Log, báo lỗi không có tên Danh mục. `domain/` thuần Dart.

**Never:**
- Không xoá/khôi phục Danh mục trên giao diện (PRD FR-12 chỉ "tạo, sửa, ẩn, sắp xếp"); không icon/màu Danh mục; không bộ chọn `picker-sheet` và form ghi (3.8); không báo cáo (Epic 4); không hàng Kỳ/ngày đầu tuần/Carry-over/Tiền tệ phụ ở S23 (4.1, 7.x).
- Không đổi `kind` của Danh mục; không cho Người ghi quản lý Danh mục; không ghi Danh mục ngoài `LedgerWriter`; không query Firestore từ màn hình; không nâng `ledgerSchemaVersion`; không đổi `ledgerVisibility`/`balanceContribution`.
- Không chạy test trên `dev`/`prod`, không deploy, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Bộ mặc định | Hộ mới tạo qua `createHousehold` (vi) | S30 tab Chi có 13 cha theo thứ tự seed ("Ăn uống" … "Phí"), tab Thu 5 cha | — |
| Tạo cha | Chủ hộ tab Chi, "Tạo Danh mục" "Xăng xe" | ghi `categories` `kind: expense`, `parent_id: null`, `sort_order` = max cha Chi + 1; hiện cuối tab Chi ngay (cả offline) | tên trống / > 50 → lỗi ô, không ghi |
| Tạo con | "Thêm Danh mục con" ở "Ăn uống", tên "Đi chợ" | `parent_id` = Ăn uống, `sort_order` = max con của Ăn uống + 1; hiện dưới "Ăn uống" | — |
| Chuyển cha | sửa "Đi chợ", chọn cha "Nhà cửa" | về cuối các con của "Nhà cửa" | — |
| Con lên cha | sửa "Đi chợ", chọn "Không có (cấp cha)" | thành cha, cuối danh sách cha | — |
| Cha có con | sửa "Ăn uống" (có "Đi chợ") | ô "Danh mục cha" tắt + helper; use case gắn cha cho nó → `InvalidDataFailure` | — |
| Ẩn con | ẩn "Đi chợ" | rời hàng dưới "Ăn uống", vào "Đã ẩn (1)" với nhãn "Ăn uống › Đi chợ"; `pickableCategories` không có; `categoryLabel` vẫn "Ăn uống › Đi chợ" | — |
| Ẩn cha | ẩn "Ăn uống" (con "Đi chợ" chưa ẩn) | "Ăn uống" và "Đi chợ" rời danh sách và bộ chọn; "Đã ẩn (1)" chứa "Ăn uống" kèm con; bỏ ẩn → cả hai quay lại | — |
| Bỏ ẩn | Chủ hộ mở "Đã ẩn", bấm "Bỏ ẩn" | về đúng vị trí theo `sort_order` | lỗi ghi → snackbar |
| Sắp xếp | chế độ Sắp xếp, "Lên" ở cha thứ 2; "Xuống" ở con đầu | đổi chỗ; chỉ ghi document có `sort_order` đổi; kéo thả cho cùng kết quả | ID lệch tập → `InvalidDataFailure` |
| Danh mục con tắt | Chủ hộ tắt ở S23 | `settings/display.subcategories_enabled == false`; `pickableCategories(..., subcategoriesEnabled: false)` chỉ có cha; S30 hiện dòng nhắc; Giao dịch/Danh mục không bị ghi gì | lỗi ghi → snackbar, công tắc theo giá trị đọc được |
| Mặc định cài đặt | `settings/display` chưa có | `subcategoriesEnabled == true` | — |
| Dữ liệu lệch | con trỏ tới cha đã xoá, khác loại, hoặc cha là con | xếp như cha | — |
| Loại trống / đều ẩn | không Danh mục Thu sống / mọi Danh mục Thu đã ẩn | empty-state theo vai trò / dòng "Mọi Danh mục Thu đều đã ẩn." + "Đã ẩn (N)" | — |
| Quyền | Người ghi, Người xem mở S30 và S23 | xem được, không nút quản lý, chạm hàng không làm gì, S23 chỉ đọc; Rules từ chối họ ghi `categories` và `settings/display` | — |

</intent-contract>

## Code Map

- `functions/src/commands/create_household.ts:176-193` -- vòng seed Danh mục (`now` = `FieldValue.serverTimestamp()` :145, `uuidv7`); thêm `hidden`, `write_op`, `write_id`, `updated_by`. `functions/test/create_household.test.ts` -- kiểm trường seed.
- `lib/domain/accounts/account_group.dart`, `lib/data/firestore/ledger_writer/account_group_dto.dart` -- khuôn cho `Category` và `category_dto.dart` (`CategoryFields`, `fromCategory`, `fromMap`, `toMap`, `toCategory`, `extra`). `FieldReader` (`ledger_fields.dart:176`, có `optionalInteger`/`optionalString`), `WriteStamp.fromMap` (:126, cần `write_op`/`write_id`/`updated_by`).
- `lib/data/firestore/ledger_writer/ledger_fields.dart:40` -- thêm `categoriesCollection = 'categories'`.
- `lib/domain/ledger/ledger_rules.dart:13-50` -- `LedgerSnapshot`; thêm `categories` + `category(id)`.
- `lib/domain/ledger/ledger_writer.dart:182-233` -- `AccountGroupChange`; thêm `CategoryChange` cùng khuôn. Biến thể sealed mới làm các `switch` báo lỗi biên dịch — dùng làm danh sách việc.
- `lib/domain/ledger/ledger_store.dart` -- `LedgerChannel` (:14-37, thêm `sharedCategories`, `isPrivate` false), `LedgerSourceState` (:77-109, thêm `categories`, `categoryStamps`), overlay (:171 `_groupOverlays`, :225, :308, :335, :351-355, :374-382).
- `lib/data/firestore/sync/ledger_feed.dart` -- `channelCollection` (:28), `_read` (:333), `_forget` (:364), phát state (:439).
- `lib/data/firestore/ledger_writer/ledger_write_plan.dart` -- `_resolveChange` (:197), `_resolveGroupChange` (:290-304), `_materialize` (:424), `_writeGroup` (:566-595); thêm nhánh Danh mục (zone `null`).
- `lib/data/firestore/outbox/outbox_entry.dart:223` -- `marksOf`; thêm `CategoryChange() => categoriesCollection`.
- `lib/data/memory/memory_ledger_writer.dart:198,282` -- từ chối vùng riêng; thêm vào `_collections`.
- `firestore.rules` -- comment FR-5 (:23-32), rule `settings` (:255-273), khuôn `account_groups` (:501-512), rule `categories` hiện tại (:582-588, thay).
- `test/rules/ledger.test.ts` -- bảng vai trò (`ACCOUNT_MANAGERS`, `READERS`, `stamp`, `stored`, `newAccount`), giao thức (xoá thật bị từ chối, `edited_at` cũ bị từ chối); thêm ca `categories`. `test/rules/firestore.test.ts:860-890` ("no client writes a category yet") và `:1197-1230` (bảng vai trò category) -- thay bằng ca mới (ghi không giao thức vẫn bị từ chối mọi vai trò; ghi đúng giao thức ở `ledger.test.ts`); thêm ca `settings/display` (tạo/sửa chỉ Chủ hộ, khoá lạ / không phải bool bị từ chối, xoá bị từ chối). `test/rules/roles.ts:200` seed category.
- `lib/domain/accounts/account_use_cases.dart` -- `validateName`/`NameError` (:30-45), `ReorderAccounts`/`ReorderAccountGroups`/`_sameIds` (:480-560), `AccountUseCases` (:563) -- khuôn use case.
- `lib/domain/accounts/collapsed_groups_repository.dart:23` -- `isSectionCollapsed`; thêm hai khoá Danh mục ẩn vào nhóm mặc định thu gọn.
- `lib/domain/household/household.dart:136-237` -- `CurrentHousehold` (thêm `subcategoriesEnabled`), `currentHouseholdFrom` (thêm `display`). `lib/data/firestore/firestore_household_repository.dart:26-33` (hằng `settings`, thêm `displaySettingsId`), `combineHouseholdDocuments` (:248, thêm stream `display`), `watchHousehold` (:446-456).
- `lib/data/firestore/firestore_user_settings_repository.dart` -- khuôn ghi/báo lỗi cho `firestore_household_settings_repository.dart` mới.
- `lib/app/providers.dart` -- `householdRepositoryProvider` (:103-107, khuôn override cho `householdSettingsRepositoryProvider`), `currentHouseholdProvider`, `ledgerStateProvider`, `ledgerWriterProvider`, `accountUseCasesProvider`, `collapsedGroupsProvider`; `lib/app/bootstrap.dart` -- override repository thật.
- `lib/app/router.dart` -- `AppRoutes` (:95-135, thêm route Danh mục), route gốc S25 (:180-196, khuôn), nhánh body con (:228-246, thêm `categories` và `householdSettings`), doc comment `appRoutes`.
- `lib/presentation/shell/app_destination.dart` -- thêm `householdSettings` (switch `label`, `emptyTitle`, `emptyBody`; không vào `sidebarItems`); `sidebarDestinationFor` tự chọn `householdMembers`.
- `lib/presentation/household/household_hub.dart:15-20`, `lib/presentation/household/members_screen.dart` (`membersBody`, thêm link expanded), `lib/presentation/shell/window_class.dart` (`WindowClass.fromWidth`), `lib/presentation/shell/destination_page.dart` (`HubLinkRow`).
- `lib/presentation/accounts/money_accounts_screen.dart:384-683` -- `_ReorderView`, `_ReorderHeading`, `_ReorderRow` (:613, tay kéo + Lên/Xuống); tách `_ReorderHeading`/`_ReorderRow` ra `lib/presentation/common/reorder_row.dart` (public) và S24 dùng lại. `funds_screen.dart` -- khuôn S29 (`_run` snackbar, empty-state theo vai trò, mục thu gọn). `account_group_header.dart:26-50` -- cho `total` thành `Money?` (null → không hiện số) để S30 dùng làm header "Đã ẩn".
- `lib/presentation/accounts/account_form_screen.dart` -- khuôn form (`FullScreenPage`, `WriteAccessGate`, dirty dialog, `_leave`, ô chỉ đọc `InputDecorator`, công tắc + helper).
- `lib/presentation/common/` -- `empty_state.dart`, `failure_message.dart`, `write_access_gate.dart`, `confirm_dialog.dart`.
- `lib/l10n/app_vi.arb` (template, `@key.description`), `app_en.arb` -- có sẵn `navCategories`, `emptyCategoriesTitle/Body`. Thêm chuỗi S30, form, S23, nhãn `householdSettings`.
- `test/support/ledger_fixtures.dart` (thêm `category(...)`), `test/support/ledger_seed.dart`, `test/support/fake_household_repository.dart` (`testHousehold` thêm `subcategoriesEnabled`; fake `HouseholdSettingsRepository` phát lại household đã đổi), `test/support/shell_harness.dart` (`pumpShell(ledger:)`).
- `test/contract/ledger_writer_contract.dart`, `ledger_store_contract.dart` (ca nhóm của 3.4 là khuôn); test DTO/plan/outbox/feed/store hiện có cho nhóm: `test/data/firestore/ledger_writer/ledger_dtos_test.dart`, `ledger_write_plan_test.dart`, `test/data/firestore/outbox/outbox_entry_test.dart`, `test/data/firestore/sync/ledger_feed_test.dart`, `test/domain/ledger/ledger_store_test.dart`.
- `test/domain/household/household_test.dart:92` (`currentHouseholdFrom`), test của `combineHouseholdDocuments`; `test/presentation/household/household_hub_test.dart`, `test/presentation/shell/app_shell_test.dart:795-840`, `test/presentation/shell/app_destination_test.dart`, `test/presentation/layout_stress_test.dart` -- test lặp destination/hub.
- `integration_test/app_test.dart` -- `_expectHub` (:1416), `_funds` (:2429-2534, gọi :771), `_tap`, `_pumpUntilFound`, `_readLedgerDocs`, `takeScreenshot`.
- `docs/firebase-environments.md` -- mục account groups/Quỹ chung: thêm kênh `categories`, trường, Rules, `settings/display`.

## Tasks & Acceptance

**Execution:**
- `functions/src/commands/create_household.ts`, `functions/test/create_household.test.ts` -- seed đủ giao thức + `hidden: false`.
- `lib/domain/categories/category.dart` -- `Category`, `CategoryKind`; chạy `build_runner`.
- `lib/domain/ledger/{ledger_rules,ledger_writer,ledger_store}.dart` -- snapshot có Danh mục, `CategoryChange`, kênh + state + overlay.
- `lib/data/firestore/ledger_writer/{ledger_fields,category_dto,ledger_write_plan}.dart`, `lib/data/firestore/sync/ledger_feed.dart`, `lib/data/firestore/outbox/outbox_entry.dart`, `lib/data/memory/memory_ledger_writer.dart` -- DTO, lập kế hoạch/ghi, đọc kênh, mark outbox, whitelist memory.
- `firestore.rules`, `test/rules/ledger.test.ts`, `test/rules/firestore.test.ts`, `test/rules/roles.ts` -- rule `categories`, `settings/display` và test từng Vai trò + giao thức.
- `lib/domain/categories/category_layout.dart`, `category_use_cases.dart`, `lib/domain/accounts/collapsed_groups_repository.dart` -- hàm thuần, use case, khoá thu gọn.
- `lib/domain/household/household.dart`, `household_settings_repository.dart` (mới), `lib/data/firestore/firestore_household_repository.dart`, `lib/data/firestore/firestore_household_settings_repository.dart` (mới), `lib/app/providers.dart`, `lib/app/bootstrap.dart` -- cài đặt Danh mục con đọc/ghi, provider use case Danh mục và repository.
- `lib/presentation/common/reorder_row.dart`, `lib/presentation/accounts/money_accounts_screen.dart`, `account_group_header.dart` -- tách widget sắp xếp, `total` tuỳ chọn.
- `lib/presentation/categories/categories_screen.dart`, `category_form_screen.dart` (mới) -- S30 + form.
- `lib/presentation/household/household_settings_screen.dart` (mới), `household_hub.dart`, `members_screen.dart`, `lib/presentation/shell/app_destination.dart`, `lib/app/router.dart` -- S23, hub, link expanded, route.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- chuỗi mới.
- `test/domain/categories/category_layout_test.dart`, `category_use_cases_test.dart` -- mọi dòng I/O Matrix về cây/bộ chọn/nhãn/ẩn/dữ liệu lệch/thứ tự/lỗi; test DTO (giữ trường lạ, thiếu `sort_order`/`hidden`), plan, outbox, feed, store, contract writer/store (memory + Emulator) cho Danh mục; `household_test.dart` và test `combineHouseholdDocuments` cho `display`; test adapter cài đặt (không ném, lỗi → `SyncRejectedFailure`).
- `test/presentation/categories/categories_screen_test.dart`, `category_form_screen_test.dart`, `test/presentation/household/household_settings_screen_test.dart` -- Chủ hộ/Người ghi/Người xem, tab Chi/Thu, tạo cha/con, chuyển cha, ô cha tắt khi có con, ẩn/bỏ ẩn cha và con, "Đã ẩn" thu gọn, Sắp xếp Lên/Xuống (cha và con), empty-state, dòng nhắc Danh mục con tắt, công tắc S23; golden compact S30 (Windows, và Linux nếu có WSL như 3.4/3.5). Cập nhật test hub/shell/destination/layout-stress.
- `integration_test/app_test.dart` -- `_expectHub` mới; bước 19 `_categories` sau `_funds`: hub › Danh mục thấy bộ mặc định (`19a-categories`), "Thêm Danh mục con" ở "Ăn uống" tên "Đi chợ" (`19b-category-form`), thấy dưới "Ăn uống"; ẩn "Đi chợ" → "Đã ẩn (1)"; Sắp xếp "Xuống" ở cha đầu (`19c-categories-sort`); hub › Cài đặt Hộ tắt "Danh mục con" (`19d-household-settings`); máy chủ (REST) có document Danh mục con đúng `parent_id`, `hidden: true` và `settings/display.subcategories_enabled == false`; kết thúc ở hub.
- `docs/firebase-environments.md` -- kênh `categories`, trường, Rules, `settings/display`.

**Acceptance Criteria:**
- Given Chủ hộ ở S30, when tạo, sửa, ẩn, sắp xếp Danh mục cha/con cho Thu và Chi (online hay offline), then thay đổi hiện ngay ở S30 và máy chủ có document `categories` mang giao thức ghi AD-12; máy khác cùng Hộ thấy cùng thứ tự.
- Given Danh mục bị ẩn (hoặc cha của nó bị ẩn), when lấy `pickableCategories`, then nó không có; `categoryLabel` vẫn trả tên của nó.
- Given Chủ hộ tắt "Danh mục con" ở S23, when lấy `pickableCategories` với `CurrentHousehold.subcategoriesEnabled`, then chỉ còn cấp cha; không document Danh mục hay Giao dịch nào bị ghi.
- Given Rules trên Emulator, when từng Vai trò đọc/tạo/sửa `categories` và ghi `settings/display`, then chỉ Chủ hộ ghi được, mọi Thành viên đang hoạt động đọc được, xoá thật luôn bị từ chối.
- Given `flutter test`, test Functions, test Rules, contract trên Emulator và `integration_test` trên Android với Emulator, when chạy, then đều đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-01 — Review pass
- verdicts: 26 findings — high 0, medium 0, low 25, false 1, maybe-false 0
- findings:
  - `[low]` `[patch]` (blind) Danh mục hiện như cấp cha vì `parent_id` lệch (cha thiếu/đã xoá/khác loại/lồng) được `parentChoices` và "Thêm Danh mục con" đưa ra, nhưng `SaveCategory` từ chối vì `parent.parentId != null` — vá: kiểm bằng `parentOf(snapshot, parent) != null`; để layout và use case khớp nhau, `parentOf` nay đi ngược chuỗi liên kết (liên kết hỏng = không có cha; cách gốc số lẻ bước = con, số chẵn = cha; vòng lặp = cha) — vẫn không quá hai cấp, mọi dòng "Dữ liệu lệch" của ma trận giữ nguyên; thêm test use case (lưu con dưới Danh mục mồ côi) và test layout (chuỗi ba tầng, vòng lặp).
  - `[low]` `[reject]` (blind) Sửa một Danh mục mồ côi xoá `parent_id` cũ — app không xoá/khôi phục Danh mục; trạng thái này chỉ có từ dữ liệu lệch, và việc chuẩn hoá về cấp cha khớp với cách nó đang hiện.
  - `[low]` `[reject]` (blind) Sắp xếp chỉ đánh số mục chưa ẩn nên có thể trùng `sort_order` với mục ẩn — cần ẩn → sắp xếp → bỏ ẩn; khi trùng vẫn có thứ tự xác định (tên, id); 3.4 bác mục giống hệt; sửa cần đánh số cả mục ẩn.
  - `[low]` `[patch]` (blind) Seed ghi `edited_at` = giờ máy chủ, còn Rules nhận bản sửa khi `edited_at` (giờ máy) mới hơn — máy chậm giờ bị từ chối lần sửa đầu ngay sau khi tạo Hộ — vá: seed `edited_at` = mốc 0 (cả seed REST của E2E), sửa test Functions.
  - `[low]` `[reject]` (blind) Hộ tạo trước story không đọc được Danh mục seed cũ — chỉ có ở `dev`/Emulator (dữ liệu test), đã ghi trong docs; `prod` chưa có dữ liệu.
  - `[low]` `[reject]` (blind) Rules không kiểm kiểu `name`/`parent_id`/`sort_order`/`hidden` — AD-6: Rules chỉ kiểm vai trò, sở hữu, toàn vẹn; giống `accounts`/`account_groups` (3.4 bác mục tương tự); chỉ app của Chủ hộ ghi.
  - `[low]` `[patch]` (blind) Form đổi `_parent` trong `build` khi cha bị ẩn/xoá ở máy khác: form thành "bẩn" dù người dùng không đổi gì — vá: đồng bộ `_initial` khi giá trị bị đặt lại trùng giá trị ban đầu; thêm widget test (gộp với mục verification-gap).
  - `[low]` `[reject]` (blind) S30 hiện empty-state + nút tạo khi không có `LedgerStore` — trong app, Hộ đang hiện luôn có store (provider theo Hộ); Hộ lỗi → `canManage` false nên không có nút (cùng kết luận 3.4/3.5); test shell chỉ là harness không có sổ.
  - `[low]` `[patch]` (blind) Trình đọc màn hình đọc Danh mục con như cấp cha — vá: nhãn đọc "Cha › Con" cho hàng con (dựng tại chỗ, không thêm tham số công khai), có test.
  - `[low]` `[reject]` (blind) "Đã ẩn (N)" không đếm con của cha đã ẩn, con ẩn của cha ẩn không có "Bỏ ẩn" — đúng định nghĩa spec (N = số mục); con vẫn mở form để bỏ ẩn; bỏ ẩn cha thì con ẩn hiện riêng với "Bỏ ẩn".
  - `[low]` `[patch]` (blind) E2E bước 6: vòng chờ `settings/display` dùng lại `deadline` đã tiêu của vòng trước — vá: deadline riêng. (Phần "E2E không chạy Command thật" là false trên Android: Android gọi `createHousehold` thật; bản REST chỉ là đường dự phòng của web.)
  - `[low]` `[patch]` (blind) Comment test DTO nói seed chưa có `hidden` nhưng map có `hidden: false` — vá comment.
  - `[low]` `[reject]` (blind) URL có loại lạ mở form Chi — chỉ khi tự gõ URL; app luôn dựng URL bằng `AppRoutes.newCategory`; sửa cần thêm nhánh "không tìm thấy".
  - `[low]` `[patch]` (edge) Cha có `parent_id` lệch được đưa ra nhưng lưu luôn lỗi — trùng gốc mục blind đầu, cùng bản vá.
  - `[low]` `[patch]` (edge) Form Danh mục mới mở trước khi sổ nạp xong (tải lại web / link) làm mất `?parent=` vĩnh viễn — vá: chờ `ledger.loaded` mới nạp form mới.
  - `[low]` `[reject]` (edge) Sắp xếp làm trùng `sort_order` với mục ẩn — trùng mục blind thứ ba, cùng lý do.
  - `[false]` `[reject]` (edge) `ledgerStateProvider` lỗi thì hiện "Chưa có Danh mục" — `LedgerStore.watch()` không bao giờ phát lỗi (cùng phản bác 3.4/3.5).
  - `[low]` `[reject]` (edge) `_reordering` còn true khi máy khác ẩn hết Danh mục, rồi chế độ Sắp xếp tự hiện lại — rất hiếm; sửa cần thêm nhánh trạng thái.
  - `[low]` `[patch]` (edge) Seed `edited_at` giờ máy chủ làm máy chậm giờ bị từ chối — trùng mục blind, cùng bản vá.
  - `[low]` `[reject]` (edge) Rules không kiểm kiểu trường Danh mục — trùng mục blind, cùng lý do AD-6.
  - `[low]` `[patch]` (verification) Nhánh dự phòng khi cha bị ẩn/xoá lúc form đang mở không có test — vá: widget test ẩn cha trên server khi form mở, kiểm không ngoại lệ, giá trị `noParentValue`, đóng không hỏi.
  - `[low]` `[patch]` (verification, other) Form "bẩn" sau khi nhánh dự phòng chạy — trùng mục blind, cùng bản vá.
  - `[low]` `[reject]` (intent) Hai cấp chỉ được giữ ở app, Rules nhận mọi `parent_id` — AD-6 (Rules không chứa nghiệp vụ); layout tự xếp dữ liệu lệch thành cấp cha.
  - `[low]` `[reject]` (intent) Kéo thả Danh mục con không có test riêng — cùng widget `ReorderRow` và cùng hàm `_move` với kéo thả cấp cha (đã có test kéo thả cha); nút Lên/Xuống của con có test.
  - `[low]` `[reject]` (intent) Hộ cũ mất Danh mục mặc định — trùng mục blind; chỉ dữ liệu test ở `dev`/Emulator.
  - `[low]` `[reject]` (intent) AC2/AC3 (bộ chọn khi ghi, Giao dịch cũ, báo cáo) chỉ được kiểm ở hàm domain `pickableCategories`/`categoryLabel` — form ghi là Story 3.8, báo cáo là Epic 4; cùng khuôn 3.4/3.5 (`pickableAccounts`); S23 và giá trị lưu trên máy chủ đã kiểm đến bề mặt ngoài cùng (widget + E2E).

## Design Notes

**Danh mục là collection sổ:** đi qua `LedgerWriter`/`LedgerStore` như `account_groups` để có offline, outbox, đồng bộ delta và một nguồn đọc duy nhất (AD-1, AD-2, AD-20). Seed của Command phải mang đủ trường giao thức, nếu không feed loại document. Hộ tạo trước story này (chỉ có ở `dev`/Emulator) sẽ không đọc được Danh mục seed cũ — chấp nhận, ghi trong docs.

**Ẩn, không xoá:** PRD FR-12 liệt kê "tạo, sửa, ẩn, sắp xếp"; Money Manager có xoá nhưng PRD là câu chữ tường minh nên thắng. Ẩn giữ được tên cho Giao dịch cũ và báo cáo.

**S30 theo khuôn S24/S29:** mục "Đã ẩn (N)" thu gọn cuối danh sách (như "Đã ẩn" của S24, "Đã lưu trữ" của S29); tab Chi · Thu như S16.

**Cài đặt ở `settings/display`:** spine AD-6 chia `settings/{period|display|currency}`; Story 4.1 dùng `period` cho Kỳ/ngày đầu tuần. Thiếu document → bật (mặc định FR-12), nên không cần migrate Hộ cũ.

```dart
List<PickableCategory> pickableCategories(LedgerSnapshot s, CategoryKind kind,
    {required bool subcategoriesEnabled}) => [
  for (final node in categoryTree(s, kind).active)
    PickableCategory(node.parent, subcategoriesEnabled ? node.children : const []),
];
```

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `git ls-files '*.dart' | xargs -n 100 dart format --output=none --set-exit-if-changed` (gồm file mới chưa track) -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt.
- `npm --prefix functions run lint`, `npm --prefix functions run build`, rồi `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: đạt.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: đạt (gồm contract Emulator và bước 19 của `app_test.dart`).

## Auto Run Result

Status: done

**Thay đổi:** Danh mục hai cấp thành collection sổ như `account_groups`: entity `Category`, `CategoryChange` qua `LedgerWriter` → outbox → kênh đồng bộ thứ bảy `sharedCategories` → `LedgerStore`. Rules: mọi Thành viên đọc, chỉ Chủ hộ tạo/sửa, không xoá thật. `createHousehold` seed Danh mục mặc định kèm giao thức ghi AD-12 (`hidden`, `write_op`, `write_id`, `updated_by`, `edited_at` mốc 0) để app đọc được. S30 có tab Chi · Thu, cây cha/con, "Tạo Danh mục", "Thêm Danh mục con", "Đã ẩn (N)" thu gọn với "Bỏ ẩn", chế độ "Sắp xếp" (tay kéo + Lên/Xuống, con chỉ đổi chỗ trong cha). Form Danh mục ở `/category/new/<kind>[?parent=]` và `/category/edit/<id>`. Công tắc "Danh mục con" lưu ở `settings/display.subcategories_enabled` (thiếu = bật), đọc vào `CurrentHousehold`, sửa ở S23 "Cài đặt Hộ" mới (Chủ hộ có công tắc, người khác thấy Bật/Tắt). Hub Hộ: Thành viên & Lời mời · Cài đặt Hộ · Tài khoản tiền · Quỹ · Danh mục · Cài đặt; cửa sổ expanded có link S23 ở đầu S21. Hàm thuần `categoryTree`, `pickableCategories` (cho bộ chọn 3.8), `categoryLabel`, `parentChoices`.

**File:**
- `functions/src/commands/create_household.ts` — seed Danh mục có giao thức ghi.
- `firestore.rules` — rule `categories`, `settings/display`.
- `lib/domain/categories/` — `Category`, `category_layout.dart`, `category_use_cases.dart` (mới).
- `lib/domain/ledger/{ledger_rules,ledger_writer,ledger_store}.dart` — snapshot, `CategoryChange`, kênh + overlay.
- `lib/data/firestore/ledger_writer/{category_dto,ledger_fields,ledger_write_plan}.dart`, `sync/ledger_feed.dart`, `outbox/outbox_entry.dart`, `lib/data/memory/memory_ledger_writer.dart` — DTO, ghi, đọc, outbox, memory.
- `lib/domain/household/{household,household_settings_repository}.dart`, `lib/data/firestore/{firestore_household_repository,firestore_household_settings_repository}.dart` — cài đặt Danh mục con.
- `lib/presentation/categories/` — S30 và form (mới); `household/household_settings_screen.dart` — S23 (mới); `common/reorder_row.dart` — hàng sắp xếp dùng chung S24/S30.
- `lib/app/{router,providers,bootstrap}.dart`, `presentation/shell/app_destination.dart`, `household/{household_hub,members_screen}.dart`, `accounts/{money_accounts_screen,account_group_header}.dart`, `domain/accounts/collapsed_groups_repository.dart` — route, provider, điều hướng, tổng tuỳ chọn ở header, khoá thu gọn.
- `lib/l10n/app_{vi,en}.arb`, `docs/firebase-environments.md`.
- Test: unit domain/DTO/plan/outbox/feed/store, contract memory + Emulator, widget S30/form/S23 (golden S30 Windows + Linux), Rules (`ledger.test.ts`, `firestore.test.ts`), Functions, bước 19 của `integration_test/app_test.dart`.

**Review:** 26 phát hiện (high 0, medium 0, low 25, false 1).
- Đã vá 7 nhóm, đều low: kiểm cha hợp lệ theo `parentOf` (và `parentOf` đi theo chuỗi liên kết); `edited_at` seed = mốc 0 để máy chậm giờ không bị từ chối lần sửa đầu; form Danh mục mới chờ sổ nạp xong; form không "bẩn" khi cha bị ẩn ở máy khác (+ test); nhãn đọc "Cha › Con" cho hàng con; deadline riêng ở E2E; comment test DTO. Ngoài review: thêm test kéo thả ở chế độ Sắp xếp (dòng ma trận).
- Không hoãn mục nào.
- Bác bỏ 15 mục (lý do từng mục ở Review Triage Log). Chính: Rules không kiểm kiểu/cấp (AD-6, như 3.4); trùng `sort_order` với mục ẩn sau sắp xếp (như 3.4); Hộ tạo trước story trên `dev` mất Danh mục seed (dữ liệu test); empty-state khi không có store (không tới được); AC2/AC3 chỉ kiểm ở hàm domain vì bộ chọn là Story 3.8, báo cáo là Epic 4.

**Đề xuất review tiếp: không** (`followup_review_recommended: false`): bản vá có 0 high, 0 medium, 7 low.

**Kiểm chứng (2026-12-01, sau bản vá):**
- `dart format --set-exit-if-changed`: exit 0. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 2194 đạt, 1 bỏ qua (có từ trước).
- `npm --prefix functions run lint` và `build`: OK. Trên Emulator: Functions 311/311, Rules 239/239.
- Android `emulator-5554` với Firebase Emulator (`demo-ourmoney`): `flutter test integration_test --flavor dev` đạt 45/45 (gồm contract Danh mục và bước 19), chạy cả trước và sau bản vá.
- Chưa chạy E2E web (headless Chrome) và `/security-review`; đó là bước pre-PR của pipeline.

**Rủi ro còn lại:**
- Hộ tạo trước story (chỉ `dev`/Emulator) có Danh mục seed thiếu trường giao thức: sync bỏ qua và báo lỗi mỗi document; cần tạo Hộ mới. Functions mới phải được deploy lên `dev` (bước `deploy-dev` của pipeline) thì Hộ mới trên `dev` mới có seed đúng.
- Bộ chọn khi ghi (3.8, 3.9, 3.14) phải dùng `pickableCategories` với `CurrentHousehold.subcategoriesEnabled`; Rules không chặn ghi Giao dịch vào Danh mục đã ẩn.
- Sắp xếp chỉ đánh số mục chưa ẩn nên có thể trùng `sort_order` với mục ẩn; khi bỏ ẩn thứ tự theo tên.
- Danh mục chưa có icon/màu (DESIGN picker-sheet cần icon) — để Story 3.8 quyết định.
