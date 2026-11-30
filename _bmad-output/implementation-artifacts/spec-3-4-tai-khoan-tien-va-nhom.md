---
title: 'Story 3.4: Tài khoản tiền và nhóm'
type: 'feature'
created: '2026-12-01'
status: 'done'
baseline_revision: '66e5f958e77eb21e7e6c63458ba82ca0ad15c473'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-3b-outbox-giu-xac-nhan-va-chi-bao-cho-dong-bo.md'
warnings: ['multiple-goals', 'oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Hộ chưa tạo được Tài khoản tiền nào: `/household/accounts` (S24) chỉ là empty-state, không có form S25, không có nhóm hay thứ tự, và khối "Số dư" trên Home luôn trống. `Account` đã có trong domain và `LedgerWriter`, nhưng chưa có `account_groups` (collection, Rules, đồng bộ) và chưa có trường thứ tự.

**Approach:** Thêm thực thể `AccountGroup` đi qua đúng đường ghi/đọc sổ (`LedgerWriter` → outbox → kênh đồng bộ → `LedgerStore`) và trường `sort_order` cho tài khoản và nhóm; thêm hàm thuần dựng bố cục S24/Home (nhóm, tổng, "Đã ẩn (N)") và use case cho Chủ hộ; dựng S24, S25 (route gốc, không bottom-nav) và khối "Số dư" trên Home; trạng thái thu gọn nhóm lưu trên máy theo Người dùng.

## Boundaries & Constraints

**Always:**
- **Loại trong 3.4:** `cash`, `bank`, `debitCard`, `eWallet` (chọn trước, chỉ khi tạo; sửa thì loại cố định). `fund` chỉ cần cho `switch` (nhãn, nhóm mặc định), không có trong bộ chọn loại (3.5).
- **Trường S25 theo thứ tự:** loại → tên (bắt buộc, cắt khoảng trắng, 1–50 ký tự) → tiền tệ (chỉ Tiền chính của Hộ, hiện chỉ đọc; Tiền tệ phụ ở Story 7.8; khi sửa luôn giữ nguyên tiền tệ đã lưu) → số dư ban đầu (`parseMoneyInput`, được âm, trống = 0) → nhóm → "Tính vào tổng" (mặc định bật) → "Ẩn" (mặc định tắt). **Thẻ ghi nợ:** thêm "Tài khoản liên kết" (bắt buộc; chỉ tài khoản `bank` còn sống, chung, chưa ẩn — riêng tài khoản đang gắn vẫn hiện dù đã ẩn), không có ô số dư ban đầu (lưu 0) và không có "Tính vào tổng" (lưu `true`); tiền tệ của thẻ = tiền tệ tài khoản liên kết. Hộ chưa có tài khoản ngân hàng → câu giải thích thay ô chọn, nút Lưu tắt.
- **Nhóm mặc định theo loại** (theo Money Manager, nhóm Debit Card tách riêng): mỗi nhóm có `default_for_type` (wire name của loại, hoặc `null` với nhóm tự tạo). Nhóm mặc định của loại T = nhóm còn sống đầu tiên (theo thứ tự hiển thị) có `default_for_type == T`; không có thì ô nhóm chọn sẵn "Nhóm mới: <tên mặc định>" và lần Lưu ghi `AccountGroupChange.create` (tên theo ngôn ngữ giao diện lúc tạo: Tiền mặt/Cash, Ngân hàng/Bank, Thẻ ghi nợ/Debit card, Ví điện tử/E-wallet, Quỹ/Funds) **trước** `AccountChange.create` trong cùng một lời gọi `write`. Người dùng vẫn chọn được mọi nhóm còn sống.
- **Thứ tự:** `sort_order` (int) trên `accounts` và `account_groups`; đọc thiếu trường → 0. Sắp theo (`sort_order`, tên, id). Tạo mới / chuyển nhóm → `max(sort_order trong đích) + 1`. Sắp xếp lại → đánh số 0..n−1 theo thứ tự mới và chỉ ghi `update` cho mục có `sort_order` đổi. Mọi Thành viên thấy cùng thứ tự vì nó nằm trong document.
- **Ghi nhóm:** `AccountGroupChange` (create, update, delete; restore có trong giao thức nhưng không có giao diện) qua `LedgerWriter`, chỉ ở sổ chung (`households/{hid}/account_groups/{id}`), DTO riêng giữ trường lạ, không có Lịch sử sửa (như `accounts`), giá tra cứu như tài khoản. Xoá nhóm chỉ khi nhóm không còn tài khoản sống nào (kể cả đã ẩn).
- **Rules `account_groups`:** đọc — `isActiveMember`; tạo — `isHouseholdOwner && stampedWrite && validCreate(groupId, ['create'])`; sửa — `isHouseholdOwner && stampedWrite && validChange(false)`; `delete` thật — cấm. Test Rules cho từng Vai trò (bảng `expectRoleAccess`) và giao thức (xoá thật bị từ chối, sửa với `edited_at` cũ bị từ chối). Rules của `accounts` giữ nguyên (đã chỉ Chủ hộ, đã có test từng Vai trò từ 3.2).
- **Bố cục (hàm thuần, `domain/accounts/`):** từ `LedgerSnapshot` + Tiền chính: bỏ tài khoản đã xoá; tài khoản `hidden` chỉ nằm trong mục "Đã ẩn (N)" cuối danh sách; tài khoản không có nhóm hoặc nhóm không còn sống → mục "Chưa xếp nhóm" ngay trước "Đã ẩn". Tổng nhóm = tổng Số dư (`accountBalances`) các tài khoản trong mục có `includeInTotal` và tiền tệ = Tiền chính (thẻ ghi nợ góp 0 vì Số dư của nó nằm ở tài khoản liên kết). Tổng chung = tổng mọi mục, kể cả "Đã ẩn". Tài khoản khác Tiền chính không vào tổng nào (đa tiền tệ ở Epic 7).
- **`pickableAccounts(snapshot)`** (cho bộ chọn của 3.8): tài khoản còn sống, chưa ẩn, theo đúng thứ tự bố cục.
- **S24** (`DestinationPage` của `moneyAccounts`): dòng "Tổng" + tổng chung; mỗi mục là `account-group-header` (tên + tổng, âm có `−` và `expenseText`; cả hàng là nút thu gọn/mở, đọc "đã mở"/"đã thu gọn", là heading) và các `account-card` (tên, dòng loại, Số dư; tag "Không tính vào tổng" khi tắt; thẻ ghi nợ: dòng "Thẻ ghi nợ · Trừ vào <tài khoản liên kết>", không có số). Lưới 1/2/3 cột theo compact/medium/expanded. Chưa nạp xong → vòng tiến trình; không có tài khoản sống → empty-state như Home. Nhóm rỗng chỉ hiện với Chủ hộ.
- **Chủ hộ trên S24:** "Tạo Tài khoản tiền" (mở S25), "Tạo nhóm" và "Đổi tên nhóm" (hộp thoại một ô tên, 1–40 ký tự), "Xoá nhóm" (chỉ nhóm rỗng), "Sắp xếp" (chế độ: mỗi nhóm và mỗi tài khoản có tay kéo **và** nút "Lên"/"Xuống"; tài khoản có thêm "Chuyển tới nhóm…"; "Xong" thoát chế độ; mục ảo "Chưa xếp nhóm"/"Đã ẩn" không kéo được), chạm thẻ → S25 sửa, thẻ trong "Đã ẩn" có nút "Bỏ ẩn". Người ghi, Người xem: không có nút nào trong số đó, chạm thẻ không làm gì (S26 ở 3.13).
- **S25** là route gốc ngoài shell (`FullScreenPage`, ✕, không bottom-nav/sidebar), thanh "Lưu" dính đáy; có thay đổi chưa lưu mà đóng → hộp thoại "Bỏ thay đổi?" (Bỏ / Tiếp tục sửa). Bọc `WriteAccessGate(manageAccountsAndCategories)`. Lưu thành công (kể cả offline: ghi trên máy là đủ) → về S24. Lỗi → `failureMessage`.
- **Home "Số dư":** có tài khoản sống chưa ẩn → dòng "Tổng" + các mục nhóm như S24 (không có mục "Đã ẩn", không nút quản lý, cùng trạng thái thu gọn); không có → empty-state hiện có. Thứ tự khối theo UX-DR124 giữ nguyên.
- **Thu gọn theo Người dùng trên máy:** port `CollapsedGroupsRepository` (`read(uid, hid)`, `save(uid, hid, keys)`) lưu tập khoá **khác mặc định** (nhóm thường mặc định mở; mục "Đã ẩn" mặc định thu gọn); bản `shared_preferences` khoá `ourmoney.collapsed_groups.{uid}.{hid}`, không bao giờ ném; "Máy dùng chung" (`firestoreKeepsDataOnDevice() == false`) chỉ giữ trong bộ nhớ.
- Chuỗi chỉ qua ARB `vi`/`en`. `domain/` thuần Dart; chỉ `lib/data/`, `lib/services/impl/` import SDK. Log/báo lỗi không có tên tài khoản/nhóm, số tiền. Tên, comment, test bằng tiếng Anh đơn giản.

**Never:**
- Không S26 (3.13), S28 / xoá / khôi phục Tài khoản tiền (3.16), Quỹ và S29 (3.5), net-worth-chart (7.6), loại khác và trường thẻ tín dụng (Epic 7), Tiền tệ phụ (7.8), Quỹ riêng (Epic 6).
- Không lưu Số dư hay tổng (AD-11); không đổi `ledgerVisibility`/`balanceContribution`.
- Không query Firestore từ màn hình; không ghi ngoài `LedgerWriter`; không nâng `ledgerSchemaVersion` (chỉ thêm trường).
- Không chạy test trên `dev`/`prod`, không deploy, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tài khoản đầu tiên | Hộ trống, Chủ hộ tạo "Techcombank" loại bank, số dư 1.000.000 | ghi nhóm "Ngân hàng" (`default_for_type: bank`, `sort_order` 0) rồi tài khoản (`group_id` = nhóm đó, `sort_order` 0); S24 và Home hiện nhóm + tổng 1.000.000 ₫ | — |
| Đã có nhóm mặc định | tạo bank thứ hai | vào nhóm "Ngân hàng" sẵn có, `sort_order` = max + 1; không tạo nhóm mới | — |
| Thẻ ghi nợ | tạo thẻ gắn "Techcombank", rồi Chi 200.000 bằng thẻ | thẻ ở nhóm "Thẻ ghi nợ", dòng "Thẻ ghi nợ · Trừ vào Techcombank", không số; Số dư Techcombank giảm 200.000 | chưa có bank → Lưu tắt + câu giải thích; không chọn liên kết → lỗi ô |
| Không tính vào tổng | tài khoản 50.000.000 tắt "Tính vào tổng" | tag "Không tính vào tổng"; không vào tổng nhóm, tổng chung | — |
| Số dư âm | tổng nhóm −300.000 | `−300.000 ₫`, màu `expenseText` | — |
| Ẩn / bỏ ẩn | ẩn "MoMo" | rời nhóm của nó, vào "Đã ẩn (1)" (thu gọn); không có trong `pickableAccounts`; Giao dịch cũ và Số dư giữ nguyên; "Bỏ ẩn" → quay lại nhóm cũ | — |
| Sắp xếp | Chủ hộ bấm "Lên" ở tài khoản thứ 2 | đổi chỗ, chỉ 2 document được ghi; máy khác thấy cùng thứ tự | — |
| Chuyển nhóm | "Chuyển tới nhóm…" → "Tiền mặt" | `group_id` đổi, nằm cuối nhóm đích | — |
| Nhóm rỗng | xoá nhóm còn 0 tài khoản | nhóm biến mất (`deleted_at`) | nhóm còn tài khoản → không có nút xoá; use case trả `InvalidDataFailure` |
| Tài khoản mồ côi | `group_id` trỏ tới nhóm không có/đã xoá | hiện ở "Chưa xếp nhóm" | — |
| Thu gọn | Người A thu gọn "Ngân hàng" | chỉ máy/người A thấy thu gọn, cả S24 lẫn Home; mở lại app vẫn thu gọn | lỗi storage → coi như mặc định |
| Quyền | Người ghi/Người xem mở S24 | xem được, không nút quản lý, chạm thẻ không làm gì; ghi `account_groups` bị Rules từ chối | — |
| Offline | Chủ hộ tạo tài khoản khi mất mạng | hiện ngay ở S24/Home (bản lạc quan), outbox đếm chờ | — |
| Form bẩn | sửa tên rồi bấm ✕ | "Bỏ thay đổi?" | Tiếp tục sửa → ở lại |

</intent-contract>

## Code Map

- `lib/domain/accounts/account.dart` -- `Account` (freezed: `groupId`, `linkedAccountId`, `includeInTotal`, `hidden`, `deletedAt`, `currency`), `AccountType` (`cash|bank|debit_card|e_wallet|fund`). Thêm `sortOrder` (`@Default(0)`). Chạy `build_runner`.
- `lib/domain/ledger/ledger_rules.dart:11-37` -- `LedgerSnapshot(accounts, transactions)`; thêm `accountGroups` + `accountGroup(id)`. `balanceContribution` (:117) đã cộng phía thẻ ghi nợ vào tài khoản liên kết (:144-151) — chỉ thêm test, không sửa.
- `lib/domain/reports/balances.dart` -- `accountBalances(snapshot)`; dùng lại cho tổng nhóm.
- `lib/domain/ledger/ledger_writer.dart:58-190` -- `sealed LedgerChange` với `TransactionChange`, `AccountChange`; thêm `AccountGroupChange` cùng khuôn (create/update/delete/restore, `==`, `toString`). Thêm biến thể làm các `switch` sealed báo lỗi biên dịch — dùng làm danh sách việc.
- `lib/domain/ledger/ledger_store.dart` -- `LedgerChannel` (:13, thêm `sharedAccountGroups`, `isPrivate` false), `LedgerSourceState` (:66, thêm `accountGroups`, `accountGroupStamps`), `LedgerStore` overlay theo loại (:155-156 `_accountOverlays`…; `applyBatches`, `_dropSettled` :302, `_onConfirmed`, `_publish`); `OptimisticLedgerWriter` (:379). `loaded` tự gồm kênh mới.
- `lib/data/firestore/sync/ledger_feed.dart` -- `channelCollection` (:20), `LedgerFeed._read`/`_forget` (:272, :332) đổ vào map theo kênh, phát state (~:410). `FirestoreLedgerSource` và `MemoryLedgerSource` lặp `LedgerChannel.values` nên tự có listener/mốc/đối soát.
- `lib/data/firestore/ledger_writer/ledger_fields.dart:27-44` -- hằng collection; thêm `accountGroupsCollection = 'account_groups'`. `FieldReader` có `optionalInteger` (:208).
- `lib/data/firestore/ledger_writer/account_dto.dart` -- `AccountFields`, `AccountDto` (`fromAccount`, `fromMap`, `toMap`, `toAccount`, `extra`). Thêm `sort_order` (đọc thiếu → 0). Khuôn cho `account_group_dto.dart` mới.
- `lib/data/firestore/ledger_writer/ledger_write_plan.dart` -- `_resolveChange` (:193), `_resolveAccountChange` (:257-285: kiểm `before`/`after`, giá `baseDocumentLookups`, khoá trùng → `InvalidDataFailure` :131), `_materialize` (:395), `_writeAccount` (:509-534: create không merge, update merge toàn DTO, delete/restore `{deleted_at, ...stamp}`). Thêm nhánh nhóm (zone luôn `null`).
- `lib/data/firestore/outbox/outbox_entry.dart:217-245` -- `marksOf` switch theo loại change; thêm nhánh nhóm (không `historyPath`). `readMarks` của hai server đã chung, không sửa.
- `lib/data/memory/memory_ledger_writer.dart` -- `MemoryLedgerServer._allows` (:180+), danh sách `_collections` (:277) thêm `account_groups`; restore không giới hạn chỉ cho `accounts` (:266) giữ nguyên.
- `firestore.rules:488-498` -- khuôn rule `accounts`; helper `isHouseholdOwner` (:72), `stampedWrite` (:315), `validCreate` (:329), `validChange` (:377). Thêm `match /account_groups/{groupId}` cạnh đó; cập nhật comment bảng FR-5 (:16-40).
- `test/rules/ledger.test.ts` -- `newAccount` (:117), `stamp` (:65), `stored` (:149), bảng vai trò (:223-360, `READERS`, `ACCOUNT_MANAGERS`), giao thức (:430+, xoá thật :514). `test/rules/roles.ts` -- `expectRoleAccess`, `seedRoleHousehold`.
- `test/contract/ledger_writer_contract.dart` (`_addAccount` :587), `ledger_store_contract.dart` (`_addAccount` :413), `outbox_contract.dart`; runner memory `test/data/memory/memory_*_test.dart`, Emulator `integration_test/*_contract_test.dart`.
- `test/support/ledger_fixtures.dart:18` -- `account(...)`; thêm `groupId`, `sortOrder`, `name`; thêm `accountGroup(...)`.
- `lib/app/providers.dart` -- `currentHouseholdProvider` (:243, `CurrentHousehold.mainCurrency`, `.can`), `appLanguageProvider` (:456), `ledgerStore` (:741), `ledgerState` (:754, `Stream<LedgerState?>`), `ledgerWriter` (:765). Thêm provider use case, `collapsedGroupsRepositoryProvider`, `collapsedGroupsProvider`.
- `lib/app/bootstrap.dart:170-200` -- nơi tạo storage `SessionAware…` với `firestoreKeepsDataOnDevice` (`lib/data/firestore/outbox/firestore_outbox_server.dart:155`); override repository thu gọn ở đây. Khuôn storage không ném: `SharedPreferencesCacheEpoch` (`outbox/cache_epoch.dart:41`), `SessionAwareOutboxStorage` (`outbox/outbox_storage.dart:91`).
- `lib/app/router.dart:176-218` -- route con sinh từ `AppDestination`; `moneyAccounts` đang rơi vào `DestinationPage(destination: child)` (empty-state). Route gốc thêm cạnh `createHousehold` (:159); kiểm hàm redirect (~:274) cho phép path mới khi đã đăng nhập và có Hộ.
- `lib/presentation/shell/full_screen_page.dart` -- khung S25 (✕). `destination_page.dart` -- `DestinationPage(body:, title:)`, `HubLinkRow` (:155).
- `lib/presentation/household/household_hub.dart:15-18` -- `householdHubItems`; chèn `moneyAccounts` giữa `householdMembers` và `settings` (UX-DR121).
- `lib/presentation/home/home_body.dart:97-151` -- `_SectionHeading(homeBalancesHeading)` + `_NoMoneyAccounts`; thay bằng khối Số dư khi có tài khoản. `period_card.dart` -- khuôn thẻ (`surfaceContainerLowest`, `AppRadius.md`, `appElevation.level1`, `MergeSemantics`).
- `lib/presentation/household/create_household_screen.dart:147-232` -- khuôn form (`Form`, `TextFormField` + `fieldErrorBuilder`, `DropdownButtonFormField`, `ButtonLabel`); `members_screen.dart:676-715` -- khuôn `ConfirmDialog` + snackbar; `common/write_access_gate.dart:29`, `common/failure_message.dart:8`, `common/empty_state.dart`.
- `lib/domain/money/money_format.dart` -- `formatMoney` (:50), `parseMoneyInput` (:107), `AmountInputError`, `minusSign`.
- `lib/presentation/theme/` -- `AppSpacing`, `AppRadius`, `AppTypography.labelLg/bodySm/currencyBody`, `context.appColors` (`expenseText`, `onSurfaceVariant`…); `color_literal_scan_test.dart` cấm màu cứng.
- `lib/l10n/app_vi.arb` (template, cần `@key.description`, placeholder có kiểu), `app_en.arb`. Khoá có sẵn: `navMoneyAccounts`, `emptyMoneyAccountsTitle`, `homeBalancesHeading`, `homeCreateMoneyAccount`, `homeNoMoneyAccountsOwnerBody/OthersBody`, `commonCancel`, `currencyNameVnd/Usd/Eur`. Chuỗi mới có placeholder cần override trong `test/support/long_text_localizations.dart:152-163`.
- `test/support/shell_harness.dart:52` `pumpShell` (chưa có `ledger`; thêm tham số `LedgerBackend? ledger`), `auth_harness.dart:48` `pumpAuthApp(ledger:)`, `fake_household_repository.dart` `testHousehold(role:)`. Test lặp mọi destination cần nhánh `moneyAccounts`: `test/presentation/shell/app_shell_test.dart:795-840`, `test/presentation/layout_stress_test.dart:272`; `household_hub_test.dart:31,44`; `home_body_test.dart:253-302`.
- `integration_test/app_test.dart` -- `_expectHub` (:1396-1408), `_liveSyncAndOffline` (:2076; sau bước 16 Hộ đã có "Ví E2E" không nhóm, Số dư 250.000), screenshot cuối `16e-pending-sync` (:2215), container qua `ProviderScope.containerOf(... OurMoneyApp)`.
- `docs/firebase-environments.md:439-500` -- mục "Ledger sync (Story 3.3)" liệt kê năm kênh; mục Outbox (:502+).

## Tasks & Acceptance

**Execution:**
- `lib/domain/accounts/account.dart`, `lib/domain/accounts/account_group.dart` -- `Account.sortOrder`; `AccountGroup` freezed (`id`, `name`, `sortOrder`, `defaultForType: AccountType?`, `deletedAt`).
- `lib/domain/ledger/ledger_rules.dart`, `ledger_writer.dart`, `ledger_store.dart` -- snapshot có nhóm; `AccountGroupChange`; kênh `sharedAccountGroups`, state + stamp + overlay cho nhóm.
- `lib/data/firestore/ledger_writer/{ledger_fields,account_dto,account_group_dto,ledger_write_plan}.dart`, `lib/data/firestore/sync/ledger_feed.dart`, `lib/data/firestore/outbox/outbox_entry.dart`, `lib/data/memory/memory_ledger_writer.dart` -- DTO nhóm (giữ `extra`), `sort_order` cho tài khoản, lập kế hoạch/ghi nhóm ở sổ chung, đọc kênh mới, mark outbox, whitelist memory.
- `firestore.rules` + `test/rules/ledger.test.ts` -- rule `account_groups` và test từng Vai trò + giao thức.
- `lib/domain/accounts/account_layout.dart` -- `accountLayout(snapshot, mainCurrency)` → `AccountLayout(sections, hidden, total)`; `AccountSection` (nhóm hoặc "Chưa xếp nhóm", tài khoản đã sắp, tổng); `pickableAccounts`, `linkableBankAccounts`, `defaultGroupFor(type, snapshot)`.
- `lib/domain/accounts/account_use_cases.dart` -- `SaveAccount` (tạo/sửa, kiểm tên, thẻ ghi nợ cần bank còn sống, tiền tệ; tạo nhóm mặc định khi cần), `CreateAccountGroup`, `RenameAccountGroup`, `DeleteAccountGroup` (chỉ nhóm rỗng), `SetAccountHidden`, `MoveAccountToGroup`, `ReorderAccounts(groupKey, orderedIds)`, `ReorderAccountGroups(orderedIds)`; nhận `LedgerWriter` + `LedgerSnapshot`, trả `Result<void, Failure>` (`InvalidDataFailure` khi không hợp lệ, `NotFoundFailure` khi ID không có).
- `lib/domain/accounts/collapsed_groups_repository.dart`, `lib/data/device/shared_preferences_collapsed_groups_repository.dart`, `lib/data/memory/memory_collapsed_groups_repository.dart` (+ bản theo phiên chọn memory khi máy dùng chung) -- port + adapter không ném.
- `lib/app/providers.dart`, `lib/app/bootstrap.dart`, `lib/app/router.dart` -- provider use case/thu gọn; nối repository thật; body S24, route gốc S25 (`AppRoutes.newMoneyAccount`, `AppRoutes.editMoneyAccount(id)`).
- `lib/presentation/accounts/` -- `money_accounts_screen.dart` (S24 + chế độ Sắp xếp + hộp thoại nhóm), `account_form_screen.dart` (+ controller nếu cần), `account_group_header.dart`, `account_card.dart`, `account_sections.dart` (danh sách mục dùng chung S24/Home), `account_type_labels.dart`.
- `lib/presentation/home/home_body.dart`, `lib/presentation/household/household_hub.dart` -- khối Số dư; hàng hub mới.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- nhãn loại, tên nhóm mặc định, "Tổng", "Chưa xếp nhóm", "Đã ẩn ({count})", "Không tính vào tổng", "Thẻ ghi nợ · Trừ vào {account}", "đã mở"/"đã thu gọn", nút và hộp thoại nhóm/sắp xếp, nhãn + lỗi S25, "Bỏ thay đổi?", "Bỏ ẩn"; tái dùng khoá sẵn có khi trùng nghĩa.
- Test: unit `account_layout_test.dart` (mọi dòng I/O Matrix về nhóm/tổng/ẩn/mồ côi/âm/thẻ/khác tiền tệ), `account_use_cases_test.dart` (memory writer: nhóm mặc định, thứ tự, chỉ ghi mục đổi, xoá nhóm rỗng, lỗi kiểm tra), `ledger_rules_test.dart` (Chi bằng thẻ ghi nợ giảm Số dư tài khoản liên kết, Giao dịch vẫn mang `account` = thẻ), DTO nhóm (giữ trường lạ, thiếu `sort_order` → 0), outbox mark nhóm, storage thu gọn; contract writer/store thêm ca nhóm (memory + Emulator); widget S24 (Chủ hộ/Người ghi/Người xem, thu gọn, Đã ẩn, Sắp xếp Lên/Xuống, chuyển nhóm), S25 (thứ tự trường, thẻ ghi nợ, form bẩn, lưu), Home (có/không tài khoản); golden compact S24 + S25 (Windows và Linux nếu có WSL như 3.3b); sửa test lặp destination, hub, `home_body_test`.
- `integration_test/app_test.dart` -- bước mới sau 16e: Chủ hộ vào Hộ › Tài khoản tiền, tạo bank "Techcombank" 1.000.000 qua S25 (`17a-account-form`), thấy nhóm "Ngân hàng" + tổng (`17b-money-accounts`); tạo thẻ ghi nợ gắn Techcombank; Home Số dư có nhóm và tổng (`17c-home-balances`); máy chủ (REST) có document `account_groups` và `accounts` đúng `group_id`, `sort_order`. Cập nhật `_expectHub`.
- `docs/firebase-environments.md` -- kênh thứ sáu `account_groups`, rule, trường `sort_order`/`default_for_type`, khoá thu gọn trên máy.

**Acceptance Criteria:**
- Given Chủ hộ ở S24, when tạo Tài khoản tiền qua S25 (online hay offline), then tài khoản hiện ngay đúng nhóm mặc định theo loại, đúng thứ tự, và máy chủ có document `accounts` + `account_groups` mang giao thức ghi AD-12.
- Given hai máy cùng Hộ, when Chủ hộ sắp xếp hoặc chuyển nhóm ở máy này, then máy kia thấy cùng thứ tự (từ `sort_order`), còn trạng thái thu gọn không đi sang máy kia.
- Given Rules trên Emulator, when từng Vai trò đọc/tạo/sửa `account_groups` và `accounts`, then chỉ Chủ hộ ghi được, mọi Thành viên còn hoạt động đọc được, xoá thật luôn bị từ chối.
- Given `flutter test`, contract memory + Emulator, test Rules và `app_test.dart` trên Android với Emulator, when chạy, then đều đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-01 — Review pass
- verdicts: 35 findings — high 0, medium 3, low 25, false 7, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) Sửa một tài khoản "Chưa xếp nhóm" thì form tự chọn nhóm mặc định (có thể tạo nhóm) — ô nhóm hiện rõ nhóm được chọn trước khi Lưu, và PRD nói mỗi Tài khoản tiền thuộc một nhóm; tài khoản không nhóm chỉ có từ dữ liệu cũ hoặc ghi đồng thời offline. Sửa cần thêm lựa chọn "giữ nguyên/không nhóm" (bề mặt mới).
  - `[medium]` `[patch]` (blind) "Xoá nhóm" hiện cho nhóm chỉ còn tài khoản đã ẩn rồi báo lỗi chung — vá: `canDelete` tính từ snapshot (không còn tài khoản sống nào có `groupId` đó), thêm widget test.
  - `[low]` `[reject]` (blind) Sắp xếp lại không đánh số tài khoản ẩn nên có thể trùng `sort_order` sau khi bỏ ẩn — cần ẩn → sắp xếp → bỏ ẩn; khi trùng vẫn có thứ tự xác định (tên, id). Sửa cần đánh số cả mục ẩn.
  - `[low]` `[reject]` (blind) Bấm thu gọn trước khi đọc xong `shared_preferences` thì ghi đè các khoá đã lưu — khe vài mili giây lúc mở màn; sửa cần gộp trạng thái khi đọc về.
  - `[false]` `[reject]` (blind) `SessionAwareCollapsedGroupsRepository` ghi xuống máy khi không biết có phải máy dùng chung — `firestoreKeepsDataOnDevice()` tự bắt mọi lỗi (`firestore_outbox_server.dart:155`), nên nhánh `catch` của `_keeps` không bao giờ chạy.
  - `[low]` `[reject]` (blind) Rules `account_groups` không kiểm nội dung (tên, kiểu `sort_order`…) — AD-6: Rules chỉ kiểm vai trò, sở hữu, toàn vẹn; giống rule `accounts`. Chỉ app của Chủ hộ ghi; document hỏng bị feed bỏ và báo lỗi.
  - `[false]` `[reject]` (blind) Tài khoản vùng riêng của mình lẫn vào S24/Home và vào tổng — EXPERIENCE: Quỹ riêng của chính mình hiện ở Home › Số dư và S24, tổng chỉ loại Quỹ riêng của người khác; chưa có giao diện tạo Quỹ riêng (Epic 6).
  - `[false]` `[reject]` (blind) Lỗi đọc hiện như "chưa có tài khoản" kèm nút tạo — `LedgerStore.watch()` không bao giờ lỗi; Hộ lỗi → `shownHouseholdOf` null → `canManage` false nên không có nút tạo (S24) và Home hiện empty-state của chính nó.
  - `[low]` `[reject]` (blind) Mọi tài khoản đều ẩn thì Home hiện "Chưa có Tài khoản tiền" — đúng câu chữ spec (Home chỉ xét tài khoản chưa ẩn); trường hợp hiếm.
  - `[low]` `[patch]` (blind) Doc comment `AccountLayout.hasVisibleAccounts` nói ngược với code — vá: sửa comment.
  - `[low]` `[reject]` (blind) E2E chỉ phủ phần tạo tài khoản — các luồng nhóm/ẩn/sắp xếp/thu gọn có widget test trên cùng mã; bước E2E đúng phạm vi task của spec.
  - `[low]` `[reject]` (blind) Khoá thu gọn của nhóm đã xoá / Hộ đã rời không được dọn — chỉ là ID nhóm, không có tên hay số tiền; dọn cần thêm móc vào luồng dọn dữ liệu.
  - `[false]` `[reject]` (edge) Quỹ chung (`fund`) hiện ở S24/Home và vào tổng — Story 3.5 và mockup S24: Quỹ là Tài khoản tiền trong nhóm "Quỹ", có trên S24 và tính tổng.
  - `[low]` `[reject]` (edge) Route sửa S25 mở được cho Quỹ/tài khoản riêng — chưa có cách tạo Quỹ hay tài khoản riêng (3.5, Epic 6); không tới được.
  - `[low]` `[reject]` (edge) Sửa tài khoản không nhóm thì bị chuyển nhóm — trùng mục blind đầu tiên, cùng lý do.
  - `[medium]` `[patch]` (edge) Nhóm chỉ còn tài khoản ẩn vẫn có "Xoá nhóm" — trùng gốc với mục blind thứ hai, cùng bản vá.
  - `[low]` `[reject]` (edge) Thẻ ghi nợ mà tài khoản liên kết đã xoá và không còn bank nào thì không Lưu được — xoá Tài khoản tiền chỉ có từ Story 3.16; tài khoản liên kết bị ẩn vẫn giữ (`keepId`). 3.16 phải xử lý.
  - `[low]` `[reject]` (edge) Dòng thẻ ghi "Trừ vào <tài khoản đã xoá>" — cũng chỉ xảy ra từ 3.16.
  - `[low]` `[patch]` (edge) Home thoáng hiện "Chưa có Tài khoản tiền" khi `ledgerStateProvider` còn đang tải chưa có giá trị — vá: coi "đang tải, chưa có giá trị" như chưa nạp xong (để trống khối), thêm widget test.
  - `[false]` `[reject]` (edge) S24 hiện empty-state kèm nút tạo khi Hộ/sổ lỗi — trùng mục blind; không có nút vì `canManage` false, store không lỗi.
  - `[low]` `[reject]` (edge) Mọi tài khoản ẩn thì Home nói chưa có tài khoản — trùng mục blind, cùng lý do.
  - `[low]` `[reject]` (edge) So tên bằng `compareTo` nên "Đ…" và chữ thường xếp sau "Z" khi `sort_order` bằng nhau — tài khoản/nhóm mới luôn nhận `sort_order` khác nhau; trùng chỉ khi tạo đồng thời offline hoặc dữ liệu trước 3.4.
  - `[medium]` `[patch]` (verification) Điền sẵn số dư ban đầu khi sửa chỉ được test với VND — vá: test USD ở vi và en (số lẻ và số âm), đổi tên rồi lưu, `initial_balance` giữ nguyên.
  - `[low]` `[patch]` (verification) Hai chốt chặn đọc muộn của `CollapsedGroups.build` chưa có test — vá: hai test với `read` chờ `Completer`.
  - `[low]` `[reject]` (verification) `bootstrap_test` chỉ kiểm kiểu của repository thu gọn — giống cách kiểm outbox ở 3.3b; kiểm sâu hơn cần mở lộ phần trong của wrapper, và dữ liệu chỉ là ID nhóm.
  - `[low]` `[reject]` (verification, other) Sửa tài khoản không nhóm có tác dụng phụ chưa test — trùng mục blind đầu tiên.
  - `[low]` `[reject]` (intent) Bộ chọn tài khoản chỉ ở mức hàm `pickableAccounts` — bộ chọn khi ghi thuộc Story 3.8; AC thỏa ở tầng domain theo cách đọc R1.
  - `[low]` `[reject]` (intent) Chi bằng thẻ ghi nợ chỉ kiểm bằng test `balanceContribution` — chính AC nói "kiểm bằng test của `balanceContribution`"; ghi Chi có từ 3.8.
  - `[false]` `[reject]` (intent) Tiền tệ chỉ đọc thay vì chọn được — Story 7.8 (epics) đưa Tiền tệ phụ vào S25; trong 3.4 chỉ có Tiền chính nên ô chọn chỉ có một giá trị.
  - `[low]` `[reject]` (intent) Thẻ ghi nợ không có số dư ban đầu / "Tính vào tổng" — UX-DR369/DESIGN: thẻ ghi nợ không có Số dư riêng; hai trường đó vô nghĩa với thẻ.
  - `[low]` `[reject]` (intent) Tổng trên Home gồm tài khoản ẩn mà Home không hiện mục "Đã ẩn" — quyết định của spec (ẩn chỉ ảnh hưởng bộ chọn, vẫn tính tổng như PRD); ít gặp.
  - `[false]` `[reject]` (intent) Máy dùng chung không giữ trạng thái thu gọn qua lần mở lại — AD-15: máy dùng chung không giữ gì trên máy; đúng ý.
  - `[low]` `[reject]` (intent) "Mọi Thành viên thấy cùng thứ tự" chỉ kiểm ở tầng dữ liệu — contract store (memory + Emulator) chứng minh thứ tự từ máy khác tới trong snapshot; S24 sắp theo snapshot.
  - `[low]` `[reject]` (intent) Rules `accounts` dựa vào test từng Vai trò của 3.2 — các test đó vẫn chạy và đạt (218/218); rule không đổi.
  - `[low]` `[reject]` (intent) Tương tác S24 chỉ có widget test — widget test là tầng đúng; E2E Android chạy luồng chính.

### 2026-12-01 — Review pass (follow-up)
- verdicts: 33 findings — high 0, medium 1, low 26, false 6, maybe-false 0
- findings:
  - `[false]` `[reject]` (blind) Sắp xếp/chuyển nhóm/ẩn ghi cả DTO nên máy offline có thể ghi đè bản đổi tên của máy khác — đây đúng là mô hình xung đột của kiến trúc: bản có `edited_at` muộn hơn thắng cả document (spine AD-12, FR-15), bản thua được báo (UX-DR255).
  - `[low]` `[reject]` (blind) Ghi nhóm và sắp xếp làm tăng số thay đổi chờ đồng bộ, còn cảnh báo Safari gọi chúng là "Giao dịch" — câu chữ là của UX-DR390/EXPERIENCE (Story 3.3b), chỉ hiện trên Safari iPhone khi offline quá 24 giờ; sửa cần quyết định UX, không phải sửa trực tiếp.
  - `[low]` `[reject]` (blind) Hai nhóm "Ngân hàng" trùng tên (ca Design Notes chấp nhận) không phân biệt được ở "Chuyển tới nhóm…" — hiếm (hai máy cùng offline tạo tài khoản đầu tiên); sửa cần thêm gợi ý hoặc kiểm tra trùng tên (bề mặt mới).
  - `[low]` `[reject]` (blind) S24 không hiện nhóm rỗng cho Chủ hộ khi chưa có tài khoản sống — không tới được trong 3.4: "Tạo nhóm" chỉ có ở màn đã có tài khoản, nhóm mặc định ghi cùng lần với tài khoản, và chưa xoá được tài khoản (3.16).
  - `[low]` `[reject]` (blind) Độ dài tên đếm theo rune, không theo ký tự nhìn thấy — bàn phím phổ biến gõ tiếng Việt dạng dựng sẵn (NFC); chỉ lệch với tên gần 40/50 ký tự gõ dạng tổ hợp.
  - `[low]` `[reject]` (blind) Ô tên không hiện giới hạn/bộ đếm — lỗi ô nói rõ giới hạn khi vượt; tên dài hơn 40/50 ký tự hiếm; thêm bộ đếm đổi golden và bố cục.
  - `[false]` `[reject]` (blind) Thiếu test Rules chứng minh `private/{mid}/account_groups` bị từ chối — vùng riêng không có rule nào cho `account_groups` và không có wildcard (`firestore.rules:519-570`), nên mặc định từ chối; không có rule nào để test.
  - `[false]` `[reject]` (blind) Bộ chọn liên kết khi sửa thẻ cho chọn ngân hàng khác tiền tệ — trong 3.4 mọi tài khoản đều theo Tiền chính (Tiền tệ phụ ở 7.8), nên không có lựa chọn nào bị từ chối.
  - `[low]` `[reject]` (blind) Bố cục tính lại trong mỗi lần build — `accountBalances` là một vòng O(n) trên Giao dịch; sửa cần provider mới (bề mặt mới), chưa có dấu hiệu chậm.
  - `[low]` `[reject]` (blind) Điều kiện "nhóm xoá được" viết hai nơi (S24 và `DeleteAccountGroup`) — hiện khớp nhau và có widget test cho nhóm chỉ còn tài khoản ẩn; gộp cần thêm hàm public.
  - `[low]` `[patch]` (blind) Header nhóm vừa có cờ `expanded` vừa có giá trị "đã mở"/"đã thu gọn", nên trình đọc màn hình đọc trạng thái hai lần — vá: bỏ cờ `expanded`, giữ giá trị theo ARB như spec yêu cầu (`account_group_header.dart`).
  - `[low]` `[reject]` (blind) `_readLedgerDocs` trong E2E hết hạn thì lỗi khó đọc — chỉ ảnh hưởng chẩn đoán khi E2E đã hỏng; E2E hiện đạt.
  - `[low]` `[reject]` (edge) carried — Bấm thu gọn trước khi đọc xong `shared_preferences` thì ghi đè khoá đã lưu — code ở `providers.dart` vẫn như lượt trước.
  - `[low]` `[reject]` (edge) carried — Sửa tài khoản không nhóm thì form chọn nhóm mặc định — code form vẫn như lượt trước.
  - `[false]` `[reject]` (edge) carried — S24 hiện empty-state kèm nút tạo khi sổ lỗi / không có store — `LedgerStore.watch()` không lỗi; Hộ lỗi → `canManage` false.
  - `[false]` `[reject]` (edge) carried — Home "Số dư" nói chưa có tài khoản khi `ledgerStateProvider` lỗi — cùng lý do: stream của store không phát lỗi.
  - `[low]` `[reject]` (edge) Nhóm còn sống nhưng không có tài khoản sống → Chủ hộ không quản lý được — trùng gốc với mục blind thứ tư, cùng lý do (không tới được trong 3.4).
  - `[low]` `[reject]` (edge) S25 quay vòng mãi khi `currentHouseholdProvider` lỗi — router cố ý coi stream Hộ lỗi như đang tải (`router.dart:328-332`); không có Hộ thì redirect về tạo Hộ; lỗi document Hộ hiếm và sửa cần nhánh lỗi mới.
  - `[low]` `[reject]` (edge) carried — Tài khoản vùng riêng sửa được qua form chung — chưa có cách tạo tài khoản riêng (Epic 6).
  - `[low]` `[reject]` (edge) carried — Dòng thẻ "Trừ vào <tài khoản đã xoá>" — chỉ xảy ra từ Story 3.16.
  - `[false]` `[reject]` (edge) Thẻ ghi nợ thiếu `linkedAccountId` thì chi tiêu tính vào chính thẻ — `SaveAccount` bắt buộc liên kết và chỉ app của Chủ hộ ghi; không có đường nào tạo thẻ như vậy.
  - `[low]` `[reject]` (edge) Sắp xếp một mục lớn bị writer chia thành nhiều batch, lỗi giữa chừng để lại thứ tự dở — chia batch theo giới hạn 20 lookup là hành vi sẵn có của writer; outbox gửi lại từng batch, và thứ tự dở vẫn xác định, Chủ hộ sắp lại được.
  - `[low]` `[reject]` (edge) carried — Rules không kiểm kiểu `sort_order`, `name`, `default_for_type` — AD-6, như rule `accounts`.
  - `[medium]` `[patch]` (verification) Sửa thẻ ghi nợ có ngân hàng liên kết đã ẩn (`keepId` của form) chưa có test qua S25 — vá: widget test mở S25 cho thẻ gắn ngân hàng đã ẩn, kiểm ô liên kết chọn sẵn ngân hàng đó và lưu đổi tên thành công.
  - `[low]` `[patch]` (verification) `_forget` của kênh `sharedAccountGroups` chưa được kiểm — vá: hai test trong `ledger_feed_test.dart` (nhóm đã biết thành không đọc được; đọc lại toàn bộ không còn nhóm), kiểm cả `accountGroups` lẫn `accountGroupStamps`.
  - `[low]` `[reject]` (intent) carried — Sửa tài khoản không nhóm thì bị xếp vào nhóm mặc định (cách đọc C1).
  - `[low]` `[reject]` (intent) carried — Tổng trên Home gồm tài khoản ẩn nên tổng các header không bằng dòng "Tổng" (cách đọc A1).
  - `[low]` `[reject]` (intent) carried — Sắp xếp, ẩn, nhóm, thu gọn, vai trò chỉ có widget test trên server bộ nhớ.
  - `[low]` `[reject]` (intent) carried — "Máy khác thấy cùng thứ tự" chỉ kiểm ở tầng dữ liệu.
  - `[low]` `[reject]` (intent) Thu gọn giữ qua lần mở lại app chỉ kiểm ở tầng repository — repository `shared_preferences` có test đọc/ghi và provider có test; mở lại app chỉ là đọc lại cùng khoá.
  - `[low]` `[reject]` (intent) "Outbox đếm chờ" khi offline không được kiểm trong story này — bộ đếm thuộc Story 3.3b và có test ở đó; test offline của S25 kiểm bản lạc quan và lần ghi tới máy chủ.
  - `[low]` `[reject]` (intent) carried — Chi bằng thẻ ghi nợ chỉ kiểm qua `accountBalances`.
  - `[low]` `[reject]` (intent) Kéo bằng tay kéo không có test, chỉ Lên/Xuống — Lên/Xuống là đường thay thế có kiểm chứng (cùng use case `ReorderAccounts`/`ReorderAccountGroups`); kéo trong widget test cần mô phỏng cử chỉ dài, giá trị thấp.

## Design Notes

**Vì sao nhóm đi qua `LedgerWriter`:** AD-12 áp cho mọi lần ghi và AD-2 bắt màn hình đọc từ `LedgerStore`; nhóm cần offline, outbox và bản lạc quan như tài khoản. Thêm biến thể vào `sealed LedgerChange` để trình biên dịch chỉ ra mọi chỗ phải xử lý.

**Vì sao `default_for_type`:** tên nhóm do người dùng đổi được và theo ngôn ngữ; nhận nhóm mặc định bằng tên sẽ sai sau khi đổi tên. Hai máy offline cùng tạo nhóm mặc định có thể sinh hai nhóm "Ngân hàng"; chấp nhận (UUID v5 chỉ dùng cho các ca AD-7), Chủ hộ chuyển tài khoản rồi xoá nhóm rỗng.

**Thẻ ghi nợ trong nhóm riêng:** PRD chỉ nêu ví dụ "Tiền mặt, Ngân hàng, Thẻ, Tiết kiệm…"; Money Manager có nhóm Debit Card riêng, nên theo Money Manager.

```dart
// Reorder: renumber, write only what moved.
final ops = [
  for (final (i, id) in orderedIds.indexed)
    if (byId[id]!.sortOrder != i)
      LedgerOperation(AccountChange.update(before: byId[id]!, after: byId[id]!.copyWith(sortOrder: i))),
];
```

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `git ls-files '*.dart' | xargs -n 100 dart format --output=none --set-exit-if-changed` -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt.
- `npm --prefix functions run lint`, `npm --prefix functions run build`, rồi `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: đạt.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: đạt (contract writer/store/outbox + `app_test.dart`).

## Auto Run Result

Status: done

**Thay đổi:** Chủ hộ tạo và sửa Tài khoản tiền (tiền mặt, ngân hàng, thẻ ghi nợ, ví điện tử) ở S25. S25 là màn toàn phần ngoài shell, có "Bỏ thay đổi?" khi đóng form đang dở. Nhóm tài khoản (`account_groups`) là document sổ: ghi qua `LedgerWriter`, vào outbox, hiện ngay bằng bản lạc quan, đồng bộ qua kênh thứ sáu và đọc từ `LedgerStore`. Rules chỉ cho Chủ hộ ghi nhóm. `sort_order` trên tài khoản và nhóm cho mọi Thành viên cùng thứ tự. Nhóm mặc định theo loại dựa vào `default_for_type` và được tạo ở lần lưu đầu tiên. S24 có:
- dòng "Tổng", các nhóm kèm tổng nhóm, mục "Chưa xếp nhóm" và mục "Đã ẩn (N)";
- với Chủ hộ: tạo, đổi tên, xoá nhóm rỗng, chế độ Sắp xếp (tay kéo, Lên/Xuống, "Chuyển tới nhóm…"), "Bỏ ẩn" và chạm thẻ để sửa.

Home "Số dư" hiện cùng các nhóm. Trạng thái thu gọn lưu trên máy theo người dùng và Hộ; ở máy dùng chung chỉ giữ trong bộ nhớ. `pickableAccounts` đã sẵn cho bộ chọn của 3.8.

**File:**
- `lib/domain/accounts/` — `account_group.dart` (thực thể), `account_layout.dart` (bố cục, tổng, bộ chọn, nhóm mặc định), `account_use_cases.dart` (8 use case), `collapsed_groups_repository.dart` (port); `account.dart` thêm `sortOrder`.
- `lib/domain/ledger/` — `AccountGroupChange`, kênh `sharedAccountGroups`, nhóm trong snapshot, state và overlay của store.
- `lib/data/firestore/ledger_writer/` — `account_group_dto.dart`; `sort_order` trong `account_dto.dart`; lập kế hoạch ghi nhóm.
- `lib/data/firestore/sync/ledger_feed.dart`, `outbox/outbox_entry.dart`, `lib/data/memory/memory_ledger_writer.dart` — đọc kênh mới, mark outbox, whitelist memory.
- `lib/data/device/shared_preferences_collapsed_groups_repository.dart`, `lib/data/memory/memory_collapsed_groups_repository.dart` — lưu trạng thái thu gọn.
- `lib/presentation/accounts/` — S24 (`money_accounts_screen.dart`), S25 (`account_form_screen.dart`), `account_sections.dart`, `account_card.dart`, `account_group_header.dart`, `account_type_labels.dart`.
- `lib/presentation/home/home_body.dart`, `household/household_hub.dart`, `shell/app_top_bar.dart`, `shell/full_screen_page.dart` — khối Số dư, hàng hub, nút ✕ hỏi trước khi đóng.
- `lib/app/{providers,bootstrap,router}.dart` — provider use case và thu gọn, nối repository thật, route S24/S25.
- `firestore.rules` + `test/rules/ledger.test.ts` — rule `account_groups` và test.
- `lib/l10n/app_{vi,en}.arb` — chuỗi mới; `docs/firebase-environments.md` — mục "Money accounts and groups (Story 3.4)".
- Test:
  - unit: layout, use case, DTO, planner, feed, store, outbox mark, storage, provider;
  - contract writer/store có ca nhóm (memory + Emulator);
  - widget S24, S25, Home, kèm golden S24/S25 cho Windows và Linux;
  - bước 17 trong `app_test.dart`.

**Review:** 35 phát hiện (high 0, medium 3, low 25, false 7).
- Đã vá 5 nhóm:
  - 2 medium: "Xoá nhóm" tính cả tài khoản ẩn; test USD cho số dư ban đầu khi sửa.
  - 3 low: doc comment `hasVisibleAccounts`; Home không thoáng hiện empty-state khi sổ chưa có giá trị; test hai chốt đọc muộn của `CollapsedGroups`.
- Không hoãn mục nào.
- Bác bỏ 30 mục, lý do từng mục ở Review Triage Log. Chính:
  - sửa tài khoản không nhóm thì form chọn nhóm mặc định (ô nhóm hiện rõ; PRD: mỗi tài khoản thuộc một nhóm);
  - Rules không kiểm nội dung (AD-6);
  - tài khoản ẩn trùng `sort_order` sau khi sắp xếp;
  - Home khi mọi tài khoản đều ẩn;
  - các ca chỉ xảy ra khi xoá tài khoản (3.16);
  - E2E chỉ phủ phần tạo.

**Đề xuất review tiếp: có** (`followup_review_recommended: true`). Lượt này vá 2 mục medium (0 high, 2 medium, 3 low). Rủi ro chưa kiểm chứng: chế độ Sắp xếp dùng `ReorderableListView` lồng nhau, và việc kéo bằng tay kéo trên thiết bị thật chỉ được kiểm bằng widget test (Lên/Xuống). Việc giữ trạng thái thu gọn qua lần mở lại app thật cũng chưa có E2E.

**Kiểm chứng (2026-12-01):**
- `dart run build_runner build`: OK. `dart format --set-exit-if-changed` (theo lô): không file nào đổi. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 2036 đạt, 1 bỏ qua.
- `npm --prefix functions run lint` và `build`: OK. Trên Emulator: Functions 311/311, Rules 218/218.
- Android emulator `emulator-5554` với Firebase Emulator (`demo-ourmoney`): `flutter test integration_test --flavor dev` đạt 41/41, gồm contract writer/store/outbox và `app_test.dart` có bước 17.
- Chưa chạy E2E web (headless Chrome) trên máy này; CI chạy.
- Chưa chạy `/security-review` (bước pre-PR của pipeline).

**Rủi ro còn lại:**
- Hai máy offline cùng tạo nhóm mặc định sẽ sinh hai nhóm trùng tên; Chủ hộ chuyển tài khoản sang một nhóm rồi xoá nhóm rỗng.
- Sửa một tài khoản "Chưa xếp nhóm" sẽ đưa nó vào nhóm mặc định của loại, có thể tạo nhóm đó.
- Story 3.16 (xoá tài khoản) phải xử lý thẻ ghi nợ có tài khoản liên kết đã xoá: dòng thẻ và nút Lưu khi sửa.

### Lượt review tiếp nối (2026-12-01)

**Phạm vi:** review lại toàn bộ diff từ `66e5f958e77eb21e7e6c63458ba82ca0ad15c473` với 4 lớp (blind, edge case, verification gap, intent alignment).

**Phát hiện:** 33 (high 0, medium 1, low 26, false 6). Mục nào trùng với lượt trước và code vẫn như cũ thì giữ nguyên kết luận (`carried`).
- Đã vá 3 mục (1 medium, 2 low):
  - `lib/presentation/accounts/account_group_header.dart`: bỏ cờ semantics `expanded`, để trình đọc màn hình chỉ đọc "đã mở"/"đã thu gọn" một lần.
  - `test/presentation/accounts/account_form_screen_test.dart`: test sửa thẻ ghi nợ khi ngân hàng liên kết đã ẩn (ô liên kết vẫn chọn sẵn ngân hàng đó và lưu được).
  - `test/data/firestore/sync/ledger_feed_test.dart`: hai test cho việc feed quên nhóm (không đọc được nữa; đọc lại toàn bộ không còn nhóm đó).
- Không hoãn mục nào.
- Bác bỏ 30 mục, lý do từng mục ở Review Triage Log. Chính:
  - ghi đè cả document khi xung đột là mô hình "bản sửa muộn hơn thắng" của AD-12/FR-15;
  - câu cảnh báo Safari gọi mọi thay đổi là "Giao dịch" là câu chữ của UX-DR390;
  - S24 không hiện nhóm rỗng khi chưa có tài khoản là ca không tới được trước Story 3.16;
  - vùng riêng không có rule cho `account_groups`, nên mặc định bị từ chối.

**Đề xuất review tiếp: không** (`followup_review_recommended: false`). Lượt tiếp nối này không vá mục high nào (0 high, 1 medium, 2 low), nên đã hội tụ.

**Kiểm chứng (2026-12-01, sau bản vá):**
- `dart format --set-exit-if-changed` (theo lô): exit 0. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 2039 đạt, 1 bỏ qua (thêm 3 test mới).
- Android `emulator-5554` với Firebase Emulator (`demo-ourmoney`): `flutter test integration_test/app_test.dart --flavor dev` đạt.
- Không chạy lại Rules/Functions và các contract test trên Emulator vì bản vá không đụng `firestore.rules`, `functions/` hay code dữ liệu (lượt trước đạt: Rules 218/218, Functions 311/311, integration 41/41).

**Rủi ro còn lại:** như lượt trước. Thêm: số thay đổi chờ đồng bộ tính cả lần ghi nhóm và sắp xếp, nên cảnh báo Safari iPhone ("N Giao dịch chưa đồng bộ…") có thể đếm cả những thay đổi không phải Giao dịch. Việc này cần quyết định UX, không sửa trong story này.
