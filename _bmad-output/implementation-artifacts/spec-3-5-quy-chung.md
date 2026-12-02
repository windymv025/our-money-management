---
title: 'Story 3.5: Quỹ chung'
type: 'feature'
created: '2026-12-01'
status: 'done'
baseline_revision: 'ad37dbf9fcfb3b1d2f1d074a324977db54ebd65b'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-4-tai-khoan-tien-va-nhom.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Chủ hộ chưa tạo được Quỹ chung: `/household/funds` (S29) chỉ là empty-state chung, hub Hộ không có hàng "Quỹ", và S25 không cho chọn loại Quỹ (`creatableAccountTypes` chỉ có 4 loại). `AccountType.fund`, nhãn "Quỹ chung", nhóm mặc định "Quỹ" và `default_for_type` đã có từ 3.4.

**Approach:** Quỹ chung là Tài khoản tiền loại `fund`, đi đúng đường của 3.4 (`SaveAccount` → `LedgerWriter` → `LedgerStore`); "Lưu trữ" Quỹ chính là `hidden` (PRD FR-13: "Lưu trữ Quỹ là ẩn Tài khoản tiền đó"). Thêm hàm thuần `fundLayout`, màn S29, chế độ Quỹ của S25 (loại = Quỹ, phạm vi Chung chỉ đọc, công tắc "Lưu trữ") và hàng hub.

## Boundaries & Constraints

**Always:**
- **Loại:** thêm `AccountType.fund` vào cuối `creatableAccountTypes`, nên S25 mở từ S24 cũng chọn được Quỹ (UX-DR164 "mọi loại, kể cả Quỹ"). Trong ô chọn loại, Quỹ có nhãn "Quỹ" (khoá mới); dòng loại của `account-card` giữ "Quỹ chung" (`accountTypeFund`).
- **S25 chế độ Quỹ** (khi loại đang chọn là `fund`): tiêu đề "Tạo Quỹ" / "Sửa Quỹ"; sau ô loại có ô "Phạm vi" chỉ đọc giá trị "Chung" (khuôn `InputDecorator` như ô tiền tệ) với helper "Mọi Thành viên thấy Quỹ chung, Số dư và Giao dịch của nó."; các trường còn lại như tài khoản tiền mặt (tên, tiền tệ, số dư ban đầu, nhóm, "Tính vào tổng" mặc định bật); công tắc `hidden` có nhãn "Lưu trữ" và helper "Không ghi được Giao dịch mới vào, ra hay trong Quỹ này. Giao dịch cũ và Số dư giữ nguyên.". Nhóm mặc định: nhóm còn sống đầu tiên có `default_for_type == fund`, không có thì "Nhóm mới: Quỹ" (cơ chế sẵn có của 3.4).
- **Route:** `AppRoutes.newFund = '/fund/new'` → `AccountFormScreen(initialType: AccountType.fund)` (route gốc ngoài shell, cạnh `newMoneyAccount`). Sửa Quỹ dùng `editMoneyAccount(id)` sẵn có. Lưu xong / đóng: `pop` nếu được, không thì `go` về S29 khi form mở cho Quỹ (`initialType == fund` hoặc đang sửa một Quỹ), về S24 trong các trường hợp khác.
- **`fundLayout(snapshot, mainCurrency)`** (thuần, `domain/accounts/account_layout.dart`): Quỹ = tài khoản còn sống, `type == fund`, `SharedVisibility`, theo thứ tự `liveAccountsInOrder`. Trả `FundLayout(active, archived, total)`: `active` = Quỹ chưa `hidden` (`List<AccountEntry>`); `archived` = `AccountSection` kind `hidden`, key `archivedFundsSectionKey = '_archived_funds'`, hoặc `null` khi không có; `total` = tổng Số dư mọi Quỹ (kể cả đã lưu trữ) có `includeInTotal` và tiền tệ = Tiền chính — cùng quy tắc tổng của `accountLayout` (tách phần tính tổng dùng chung, không viết lại). `isEmpty` khi không có Quỹ nào.
- **Thu gọn:** `isSectionCollapsed` coi `archivedFundsSectionKey` mặc định thu gọn như `hiddenSectionKey`; lưu qua `collapsedGroupsProvider` sẵn có.
- **S29** (`FundsBody`, `DestinationPage(body:)` của `AppDestination.funds`): chưa nạp xong → vòng tiến trình; `fundLayout.isEmpty` → `EmptyState` "Chưa có Quỹ" (`emptyFundsTitle`) với body Chủ hộ "Tạo Quỹ chung như "Quỹ chi tiêu nhà" để cả nhà thấy Số dư của từng quỹ và ghi chi thẳng từ quỹ." + nút "Tạo Quỹ", người khác "Chủ hộ chưa tạo Quỹ chung." không nút. Có Quỹ → (Chủ hộ: nút "Tạo Quỹ") → `AccountTotalLine(total)` → lưới `AccountCard` của `active` (1/2/3 cột, `accountColumnsOf`); `active` rỗng thì dòng "Mọi Quỹ đều đã lưu trữ." → nếu có `archived`: `AccountGroupHeader` "Đã lưu trữ ({count})" + tổng, thu gọn được, mở ra là các thẻ, Chủ hộ có nút "Bỏ lưu trữ" (nhãn đọc "Bỏ lưu trữ {fund}") gọi `setHidden(hidden: false)`. Chủ hộ chạm thẻ → S25 sửa; Người ghi, Người xem: không nút, chạm thẻ không làm gì. Lỗi use case → snackbar `failureMessage` (khuôn `_run` của S24).
- **Hub:** `householdHubItems` = Thành viên & Lời mời · Tài khoản tiền · Quỹ · Cài đặt (UX-DR121). Sidebar đã có `funds`.
- **Rules:** không đổi (`accounts` đã chỉ Chủ hộ ghi). Thêm vào bảng vai trò `test/rules/ledger.test.ts` hai ca: tạo account `type: 'fund'` và lưu trữ (`hidden: true`, `write_op: update`) — chỉ `ACCOUNT_MANAGERS`.
- Quỹ chung cũng hiện ở S24 và Home "Số dư" trong nhóm của nó, và Quỹ đã lưu trữ nằm trong "Đã ẩn (N)" của S24 — hành vi sẵn có của `accountLayout`, giữ nguyên.
- Chuỗi chỉ qua ARB `vi`/`en`; chuỗi có placeholder thêm override trong `test/support/long_text_localizations.dart`. Log không có tên Quỹ hay số tiền. `domain/` thuần Dart.

**Never:**
- Không lựa chọn phạm vi Riêng, "Quỹ nhận mặc định", `private-fund-badge`, Quỹ riêng trên S29 (Epic 6); không giới hạn Quỹ theo Gói (P3); không xoá/khôi phục Quỹ (3.16); không S26 (3.13).
- Không thêm trường mới (`archived`…) vào `accounts`: lưu trữ = `hidden`. Không đổi `ledgerVisibility`/`balanceContribution`, `firestore.rules`, `ledgerSchemaVersion`.
- Không query Firestore từ màn hình; không ghi ngoài `LedgerWriter`; không chạy test trên `dev`/`prod`, không deploy, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Quỹ đầu tiên | Hộ chưa có nhóm Quỹ; Chủ hộ ở S29 bấm "Tạo Quỹ", nhập "Quỹ chi tiêu nhà", 500.000 | S25 loại = Quỹ, Phạm vi "Chung", nhóm "Nhóm mới: Quỹ"; Lưu ghi nhóm "Quỹ" (`default_for_type: fund`) rồi account `type: fund`; về S29 thấy thẻ "Quỹ chi tiêu nhà" 500.000 ₫ và Tổng | — |
| Quỹ thứ hai | đã có nhóm "Quỹ" | vào nhóm đó, `sort_order` = max + 1, không tạo nhóm mới | — |
| Tạo từ S24 | Chủ hộ chọn loại "Quỹ" ở S25 mở từ S24 | ô Phạm vi và nhãn "Lưu trữ" hiện; tiêu đề "Tạo Quỹ"; lưu xong về S24 | — |
| Bộ chọn | Quỹ "Quỹ du lịch" còn dùng trong nhóm "Quỹ" | `pickableAccounts` có Quỹ đó, đúng vị trí nhóm "Quỹ" | — |
| Lưu trữ | Chủ hộ bật "Lưu trữ" ở S25 của Quỹ | S29: Quỹ rời danh sách, "Đã lưu trữ (1)" thu gọn; `pickableAccounts` không còn Quỹ đó; Số dư và Giao dịch cũ giữ nguyên; S24 hiện nó trong "Đã ẩn (1)" | — |
| Bỏ lưu trữ | Chủ hộ mở "Đã lưu trữ (1)", bấm "Bỏ lưu trữ" | Quỹ về danh sách và về bộ chọn | lỗi ghi → snackbar |
| Chỉ còn Quỹ lưu trữ | mọi Quỹ đều `hidden` | không phải empty-state: Tổng + "Mọi Quỹ đều đã lưu trữ." + nhóm "Đã lưu trữ (N)" | — |
| S29 trống | không có Quỹ chung sống | Chủ hộ: "Chưa có Quỹ" + "Tạo Quỹ"; Người ghi/Người xem: "Chưa có Quỹ" + "Chủ hộ chưa tạo Quỹ chung.", không nút | — |
| Quyền | Người ghi/Người xem mở S29 | xem Quỹ và Số dư; không nút; chạm thẻ không làm gì; Rules từ chối họ tạo/lưu trữ Quỹ | — |
| Không phải Quỹ | tài khoản `cash`, Quỹ đã xoá, tài khoản riêng | không có trên S29 | — |
| Khác tiền tệ | Quỹ USD trong Hộ VND | có thẻ với Số dư USD, không vào Tổng | — |
| Offline | Chủ hộ tạo Quỹ khi mất mạng | hiện ngay ở S29 (bản lạc quan) | — |

</intent-contract>

## Code Map

- `lib/domain/accounts/account_use_cases.dart:18-25` -- `creatableAccountTypes`; thêm `fund` cuối (sửa doc comment). `SaveAccount` (:178) đã xử lý `NewDefaultGroup` theo `defaultGroupFor(draft.type)` nên Quỹ tự vào nhóm `default_for_type: fund`. `SetAccountHidden` (:395) dùng cho lưu trữ/bỏ lưu trữ. `AccountUseCases` (:560).
- `lib/domain/accounts/account_layout.dart` -- `accountLayout` (:157; `totalOf` là closure :171 — tách ra hàm riêng để `fundLayout` dùng lại), `_section` (:244), `liveAccountsInOrder` (:139), `pickableAccounts` (:262), `hiddenSectionKey` (:13). Thêm `archivedFundsSectionKey`, `FundLayout`, `fundLayout`.
- `lib/domain/accounts/collapsed_groups_repository.dart:21` -- `isSectionCollapsed`; thêm `archivedFundsSectionKey` vào nhóm mặc định thu gọn, sửa doc comment (:8, :20).
- `lib/presentation/accounts/account_form_screen.dart` -- `AccountFormScreen` (:73, thêm `initialType`), `_type` (:94, khởi tạo từ `initialType`), `_leave` (:198, đích dự phòng S29/S24), `build` tiêu đề (:285), `_buildForm` (:337): ô loại (:368, nhãn qua hàm mới), ô tiền tệ (:420, khuôn cho ô Phạm vi), công tắc hidden (:525). Khoá widget sẵn có: `account-form-type|name|balance|group-$type|hidden|save`.
- `lib/presentation/accounts/account_type_labels.dart` -- `accountTypeLabel` (dòng loại thẻ); thêm `accountTypeChoiceLabel` (ô chọn loại: Quỹ → "Quỹ", loại khác → `accountTypeLabel`).
- `lib/presentation/accounts/money_accounts_screen.dart` -- khuôn cho S29: `_run` (:69, snackbar lỗi), `_openEdit` (:149), nút "Bỏ ẩn" (:247), empty-state (:170). Không đổi màn này.
- `lib/presentation/accounts/account_sections.dart` -- `AccountTotalLine` (:37), `accountColumnsOf` (:30), lưới thẻ (`cards` :143 — khuôn hàng 1/2/3 cột). `account_card.dart` -- `AccountCard(entry, language, onTap, action)`. `account_group_header.dart` -- `AccountGroupHeader(title, total, language, collapsed, onToggle, trailing)`.
- `lib/presentation/accounts/funds_screen.dart` (mới) -- `fundsBody(context, padding)` + `FundsBody`.
- `lib/app/router.dart` -- `AppRoutes` (:99-113, thêm `newFund`), route gốc S25 (:180-189), nhánh body con (:226-239, thêm `AppDestination.funds => DestinationPage(destination: child, body: fundsBody)`), doc comment `appRoutes` (:131-143).
- `lib/presentation/household/household_hub.dart:15-18` -- `householdHubItems`; chèn `funds` sau `moneyAccounts`, sửa comment.
- `lib/presentation/shell/app_destination.dart` -- `funds` đã có (path, icon, `navFunds`, sidebar); không đổi.
- `lib/app/providers.dart` -- `accountUseCasesProvider`, `ledgerStateProvider`, `currentHouseholdProvider`, `appLanguageProvider`, `collapsedGroupsProvider` (:799); `shownHouseholdOf` (`household_identity.dart`).
- `lib/l10n/app_vi.arb` (template, cần `@key.description`), `app_en.arb` -- sẵn có: `navFunds`, `emptyFundsTitle`, `accountTypeFund` ("Quỹ chung"), `accountGroupDefaultFund` ("Quỹ"), `moneyAccountsTotal`. Mới: nhãn chọn loại "Quỹ", "Tạo Quỹ", "Sửa Quỹ", "Phạm vi" + "Chung" + helper, "Lưu trữ" + helper, "Đã lưu trữ ({count})", "Bỏ lưu trữ", "Bỏ lưu trữ {fund}", "Mọi Quỹ đều đã lưu trữ.", hai body empty-state. `emptyFundsBody` vẫn dùng ở chỗ khác thì giữ.
- `test/support/long_text_localizations.dart:152-163` -- override cho chuỗi có placeholder.
- `test/domain/accounts/account_layout_test.dart`, `account_use_cases_test.dart` -- thêm ca Quỹ; `test/support/ledger_fixtures.dart` `account(...)`/`accountGroup(...)` (có `type`, `hidden`, `groupId`, `sortOrder`).
- `test/presentation/accounts/account_form_screen_test.dart`, `money_accounts_screen_test.dart` (khuôn harness `pumpShell(ledger:)`, golden) -- khuôn cho `funds_screen_test.dart` mới.
- `test/presentation/household/household_hub_test.dart:31-44`, `test/presentation/shell/app_shell_test.dart:795-840` (nhánh riêng cho `moneyAccounts` :827 — thêm `funds`), `test/presentation/layout_stress_test.dart` -- test lặp destination/hub cần cập nhật.
- `test/rules/ledger.test.ts:241-335` -- bảng vai trò, `newAccount` (:118), `ACCOUNT_A`, `stamp`, `ACCOUNT_MANAGERS`.
- `integration_test/app_test.dart` -- `_expectHub` (:1412, thêm `navFunds`), `_moneyAccounts` (:2273, gọi ở :767; kết thúc ở S21), `_readLedgerDocs` (:2380), `_tap`, `_pumpUntilFound`, `takeScreenshot`.
- `docs/firebase-environments.md` -- mục "Money accounts and groups (Story 3.4)": thêm một câu về Quỹ chung (`type: fund`, lưu trữ = `hidden`).

## Tasks & Acceptance

**Execution:**
- `lib/domain/accounts/account_use_cases.dart` -- thêm `AccountType.fund` vào `creatableAccountTypes` -- S25 tạo được Quỹ.
- `lib/domain/accounts/account_layout.dart`, `collapsed_groups_repository.dart` -- `archivedFundsSectionKey`, `FundLayout`, `fundLayout` (tách hàm tổng dùng chung với `accountLayout`); `isSectionCollapsed` mặc định thu gọn khoá mới.
- `lib/presentation/accounts/account_type_labels.dart` -- `accountTypeChoiceLabel`.
- `lib/presentation/accounts/account_form_screen.dart` -- `initialType`; chế độ Quỹ (tiêu đề, ô Phạm vi, nhãn "Lưu trữ"); đích dự phòng khi rời form.
- `lib/presentation/accounts/funds_screen.dart` -- S29 theo Boundaries.
- `lib/app/router.dart`, `lib/presentation/household/household_hub.dart` -- route `newFund`, body S29, hàng hub.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- chuỗi mới.
- `test/domain/accounts/account_layout_test.dart` -- `fundLayout` theo mọi dòng I/O Matrix về danh sách/tổng/lưu trữ/không phải Quỹ/khác tiền tệ; `pickableAccounts` có Quỹ còn dùng đúng vị trí nhóm và không có Quỹ đã lưu trữ; `isSectionCollapsed` với khoá mới.
- `test/domain/accounts/account_use_cases_test.dart` -- `SaveAccount` Quỹ đầu tiên tạo nhóm `default_for_type: fund` trước account trong cùng lần ghi; Quỹ thứ hai vào nhóm sẵn có; lưu trữ/bỏ lưu trữ qua `SetAccountHidden`.
- `test/presentation/accounts/funds_screen_test.dart` -- Chủ hộ/Người ghi/Người xem, empty-state hai biến thể, chỉ còn Quỹ lưu trữ, mở "Đã lưu trữ" + "Bỏ lưu trữ", chạm thẻ mở S25 sửa (Chủ hộ), "Tạo Quỹ" mở S25 loại Quỹ; golden compact S29 (Windows, và Linux nếu có WSL như 3.4).
- `test/presentation/accounts/account_form_screen_test.dart` -- S25 `initialType: fund`: tiêu đề "Tạo Quỹ", ô Phạm vi "Chung", nhóm "Nhóm mới: Quỹ", nhãn "Lưu trữ", lưu ghi nhóm + Quỹ rồi rời form; sửa Quỹ có tiêu đề "Sửa Quỹ"; chọn "Quỹ" từ S24 hiện ô Phạm vi.
- `test/presentation/household/household_hub_test.dart`, `test/presentation/shell/app_shell_test.dart`, `test/presentation/layout_stress_test.dart` -- cập nhật thứ tự hub và nhánh destination `funds`.
- `test/rules/ledger.test.ts` -- hai ca bảng vai trò `create-fund`, `archive-fund`.
- `integration_test/app_test.dart` -- `_expectHub` có "Quỹ"; bước 18 mới `_funds` gọi ngay sau `_moneyAccounts`: hub › Quỹ thấy empty-state (`18a-funds-empty`), "Tạo Quỹ" → S25 loại Quỹ, nhập "Quỹ chi tiêu nhà" 500.000 (`18b-fund-form`), lưu → S29 có thẻ + Tổng (`18c-funds`); sửa Quỹ bật "Lưu trữ" → "Đã lưu trữ (1)", mở ra, "Bỏ lưu trữ" → Quỹ quay lại; máy chủ (REST) có nhóm `default_for_type: fund` và account `type: fund` đúng `group_id`, `hidden: false`; kết thúc ở S21.
- `docs/firebase-environments.md` -- một câu về Quỹ chung.

**Acceptance Criteria:**
- Given Chủ hộ ở S29, when bấm "Tạo Quỹ" và lưu (online hay offline), then Quỹ hiện ngay ở S29, ở S24/Home trong nhóm "Quỹ", và máy chủ có account `type: fund` trong nhóm `default_for_type: fund`, mang giao thức ghi AD-12.
- Given Quỹ chung đã lưu trữ, when lấy danh sách bộ chọn (`pickableAccounts`), then Quỹ đó không có; Số dư, Giao dịch cũ giữ nguyên; bỏ lưu trữ ở S29 đưa nó trở lại.
- Given Rules trên Emulator, when từng Vai trò tạo hoặc lưu trữ Quỹ chung, then chỉ Chủ hộ được.
- Given `flutter test`, test Rules và `integration_test` trên Android với Emulator, when chạy, then đều đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-01 — Review pass
- verdicts: 23 findings — high 0, medium 0, low 21, false 2, maybe-false 0
- findings:
  - `[low]` `[patch]` (blind) Mở `/fund/new`, đổi loại sang tiền mặt rồi lưu khi không có trang để `pop` thì về S29, nơi không hiện tài khoản vừa tạo — vá: `_leave` chọn đích theo `_type == fund` (bỏ `initialType`).
  - `[false]` `[reject]` (blind) Lỗi đọc Hộ/sổ hiện "Chưa có Quỹ" kèm nút "Tạo Quỹ" cho Chủ hộ — `LedgerStore.watch()` không phát lỗi; Hộ lỗi → `shownHouseholdOf` null → `canManage` false nên không có nút (cùng kết luận với S24 ở 3.4).
  - `[low]` `[reject]` (blind) `emptyFundsBody` (nhắc Quỹ riêng) còn trong ARB và `AppDestination.emptyBody` — không còn hiện ở đâu vì S29 có body riêng; bỏ khoá phải sửa `switch` vét cạn của enum, không lợi gì cho người dùng.
  - `[low]` `[patch]` (blind) Docs nói Quỹ "ở nhóm Quỹ" trong khi Chủ hộ chọn được nhóm khác — vá: ghi rõ "Quỹ" chỉ là nhóm mặc định.
  - `[low]` `[reject]` (blind) `_run` của S29 chép từ S24 — gộp cần thêm API công khai mới; hai bản hiện khớp nhau (3.4 bác mục tương tự).
  - `[low]` `[reject]` (blind) "Bỏ lưu trữ" bấm hai lần ghi hai lần — lần ghi thứ hai cùng giá trị `hidden: false`, vô hại; nút biến mất ngay khi bản lạc quan về; "Bỏ ẩn" ở S24 cũng vậy. Chặn cần thêm trạng thái.
  - `[low]` `[reject]` (blind) E2E chờ số document cố định của bước 17 — test vẫn kiểm document theo tên; khuôn giống bước 17; sửa cần thêm logic chờ.
  - `[low]` `[reject]` (blind) Bảng Rules thiếu ca bỏ lưu trữ, đọc, sửa Quỹ — rule `accounts` không phân biệt loại và đã có `get-account` (READERS), `update-account` (ACCOUNT_MANAGERS); hai ca mới chứng minh nó áp cho `type: fund`.
  - `[low]` `[patch]` (blind) Thiếu test đổi loại từ Quỹ sang loại khác và lưu từ `/fund/new` sau khi đổi loại — vá: test mở `/fund/new`, đổi sang tiền mặt, ô Phạm vi mất, nhãn "Ẩn", lưu về `/household/accounts`.
  - `[low]` `[patch]` (blind) Test offline của S29 không kiểm Quỹ tới máy chủ sau khi có mạng — vá: thêm kiểm document `accounts` (`type: fund`) trên server sau khi có mạng lại.
  - `[low]` `[reject]` (blind) "Lưu trữ" chỉ được bảo đảm qua bộ chọn, không ở `LedgerWriter`/Rules — chưa có đường ghi Giao dịch nào (3.8); PRD FR-7/FR-13 định nghĩa lưu trữ = ẩn khỏi bộ chọn, và Giao dịch cũ vẫn phải sửa được nên Rules không thể chặn theo `hidden`. Ghi ở rủi ro còn lại cho 3.8/3.9/3.14.
  - `[low]` `[reject]` (blind) Form tạo Quỹ có công tắc "Lưu trữ" — đúng spec (các trường như tài khoản thường, "Ẩn" mặc định tắt có từ 3.4); mặc định tắt.
  - `[low]` `[reject]` (edge) Sửa Quỹ riêng của mình hiện "Phạm vi: Chung" — chưa có cách tạo Quỹ riêng (Epic 6); không tới được.
  - `[low]` `[reject]` (edge) Đóng S25 sửa Quỹ (mở bằng link) trước khi sổ nạp xong thì về S24 — chỉ trong lúc vòng tiến trình; sửa cần thêm nhánh đọc loại từ snapshot.
  - `[low]` `[patch]` (edge) `/fund/new` đổi loại rồi lưu thì về S29 — cùng gốc với mục blind đầu, cùng bản vá.
  - `[low]` `[reject]` (edge) Sửa Quỹ riêng qua link rồi lưu thì về S29 (không hiện Quỹ riêng) — không tới được trước Epic 6.
  - `[false]` `[reject]` (edge) Lỗi provider → "Chưa có Quỹ" + nút tạo — trùng mục blind thứ hai, cùng phản bác.
  - `[low]` `[reject]` (edge) Bỏ lưu trữ Quỹ cuối cùng khi nhóm đang mở thì lần sau nhóm "Đã lưu trữ" hiện mở — đó là lựa chọn của chính người dùng được nhớ trên máy; "Đã ẩn" ở S24 cũng vậy.
  - `[low]` `[reject]` (edge) Bỏ test `SaveAccount` từ chối loại không tạo được — nay mọi `AccountType` đều tạo được nên không dựng được ca đó; Epic 7 thêm loại mới cùng test của nó.
  - `[low]` `[patch]` (verification) Không test nào kiểm đích về khi sửa tài khoản thường mở bằng link — vá: test sửa ở `/money-account/edit/U` kiểm đường dẫn `/household/accounts` sau khi lưu.
  - `[low]` `[reject]` (intent) AC2 "Quỹ có trong bộ chọn đúng nhóm" chỉ kiểm ở `pickableAccounts` — bộ chọn khi ghi thuộc Story 3.8 (cùng kết luận 3.4).
  - `[low]` `[reject]` (intent) AC3 không chặn ghi ở đường ghi/Rules (cách đọc R3) — cùng lý do với mục blind về "Lưu trữ" chỉ qua bộ chọn.
  - `[low]` `[reject]` (intent) Không test nào khẳng định không có lựa chọn "Riêng" — app không có chuỗi "Riêng" nào; ô Phạm vi chỉ đọc và test kiểm nó hiện "Chung".

## Design Notes

**Lưu trữ = `hidden`:** PRD FR-13 viết rõ "Lưu trữ Quỹ là ẩn Tài khoản tiền đó (FR-7)", và UX-DR277 gộp "Đã ẩn / đã lưu trữ" làm một trạng thái. Chỉ khác chữ: S29 và S25 của Quỹ nói "Lưu trữ", S24 vẫn nói "Đã ẩn" cho mọi tài khoản. "Không ghi được vào, ra hay trong Quỹ" được bảo đảm vì mọi bộ chọn khi ghi (3.8, 3.9, 3.14) dùng `pickableAccounts`.

**S29 phẳng, không theo nhóm:** S29 là danh sách Quỹ; nhóm và thứ tự đã quản lý ở S24. Thứ tự S29 = thứ tự `liveAccountsInOrder`, nên mọi Thành viên thấy giống nhau.

**Chỉ Quỹ chung trên S29 ở story này:** UX-DR168 nói S29 có cả Quỹ riêng của chính mình, nhưng hiển thị đúng cần `private-fund-badge` và quyền của chủ Quỹ (Epic 6). `fundLayout` lọc `SharedVisibility`; Epic 6 mở rộng.

```dart
final funds = [
  for (final a in liveAccountsInOrder(snapshot))
    if (a.type == AccountType.fund && a.visibility is SharedVisibility) a,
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
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: đạt (gồm bước 18 của `app_test.dart`).

## Auto Run Result

Status: done

**Thay đổi:** Chủ hộ tạo Quỹ chung từ S29 (Hộ › Quỹ / Funds) qua S25 ở chế độ Quỹ. Ở chế độ này S25 có tiêu đề "Tạo Quỹ"/"Sửa Quỹ" và ô "Phạm vi: Chung" chỉ đọc; công tắc ẩn đổi nhãn thành "Lưu trữ". Quỹ mới mặc định vào nhóm "Quỹ" (`default_for_type: fund`). Quỹ là Tài khoản tiền `type: fund`, đi qua `SaveAccount` → `LedgerWriter` → `LedgerStore` như mọi tài khoản. Lưu trữ chính là `hidden` (PRD FR-13), không thêm trường mới. S25 mở từ S24 cũng chọn được loại "Quỹ".

S29 gồm:
- dòng "Tổng" và lưới thẻ Quỹ chung;
- dòng "Mọi Quỹ đều đã lưu trữ." khi không còn Quỹ nào đang dùng;
- nhóm "Đã lưu trữ (N)", mặc định thu gọn, trạng thái lưu trên máy;
- với Chủ hộ: "Tạo Quỹ", "Bỏ lưu trữ" và chạm thẻ để sửa;
- empty-state "Chưa có Quỹ", câu chữ riêng cho Chủ hộ và cho người khác.

Hub Hộ có thêm hàng "Quỹ".

**File:**
- `lib/domain/accounts/account_layout.dart` — `fundLayout`, `FundLayout`, `archivedFundsSectionKey`; tách hàm tổng dùng chung với `accountLayout`.
- `lib/domain/accounts/account_use_cases.dart` — thêm `fund` vào `creatableAccountTypes`.
- `lib/domain/accounts/collapsed_groups_repository.dart` — nhóm "Đã lưu trữ" mặc định thu gọn.
- `lib/presentation/accounts/funds_screen.dart` — màn S29 (mới).
- `lib/presentation/accounts/account_form_screen.dart` — `initialType`, chế độ Quỹ, đích về theo loại.
- `lib/presentation/accounts/account_sections.dart` — `AccountCardGrid` dùng chung S24/S29.
- `lib/presentation/accounts/account_type_labels.dart` — `accountTypeChoiceLabel` ("Quỹ" trong ô chọn loại).
- `lib/app/router.dart` — route `/fund/new`, body S29.
- `lib/presentation/household/household_hub.dart` — hàng "Quỹ".
- `lib/l10n/app_{vi,en}.arb`, `test/support/long_text_localizations.dart` — 14 chuỗi mới.
- `docs/firebase-environments.md` — mục Quỹ chung.
- Test:
  - unit: `fundLayout`, bộ chọn, thu gọn, use case;
  - widget: S29 (kèm golden Windows/Linux) và S25 chế độ Quỹ; cập nhật test hub/shell/layout-stress;
  - Rules: `create-fund`, `archive-fund`;
  - bước 18 trong `integration_test/app_test.dart`.

**Review:** 23 phát hiện (high 0, medium 0, low 21, false 2).
- Đã vá 4 nhóm, đều low:
  - `_leave` chọn đích về theo loại hiện tại;
  - câu chữ docs về nhóm mặc định;
  - hai test cho đích về (sửa tài khoản thường mở bằng link; đổi loại từ `/fund/new`);
  - test offline kiểm Quỹ tới máy chủ sau khi có mạng lại.
- Không hoãn mục nào.
- Bác bỏ 19 mục, lý do từng mục ở Review Triage Log. Chính:
  - lỗi provider hiện empty-state kèm nút tạo: false, `canManage` false và store không phát lỗi;
  - lưu trữ chỉ được bảo đảm qua `pickableAccounts`: chưa có đường ghi Giao dịch (3.8), và PRD định nghĩa lưu trữ = ẩn khỏi bộ chọn;
  - các ca chỉ xảy ra với Quỹ riêng (Epic 6);
  - `_run` lặp lại giữa S24 và S29;
  - bấm "Bỏ lưu trữ" hai lần ghi hai lần (vô hại).

**Đề xuất review tiếp: không** (`followup_review_recommended: false`). Bản vá có 0 high, 0 medium, 4 low.

**Kiểm chứng (2026-12-01):**
- `dart format --set-exit-if-changed`: exit 0. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 2081 đạt, 1 bỏ qua (mục bỏ qua có từ trước).
- `npm --prefix functions run lint` và `build`: OK. Trên Emulator: Functions đạt, Rules 220/220.
- Android `emulator-5554` với Firebase Emulator (`demo-ourmoney`): `flutter test integration_test --flavor dev` đạt 41/41, gồm bước 18. Sau bản vá đã chạy lại `app_test.dart`: đạt.
- Không chạy lại Rules/Functions sau bản vá vì bản vá không đụng `firestore.rules`, `functions/` hay code dữ liệu.
- Chưa chạy E2E web (headless Chrome) và `/security-review`; đó là các bước pre-PR của pipeline.

**Rủi ro còn lại:**
- "Không ghi được vào, ra hay trong Quỹ đã lưu trữ" hiện chỉ dựa vào `pickableAccounts`. Bộ chọn và use case ghi của Story 3.8, 3.9, 3.14 phải dùng nó, và nên từ chối tài khoản `hidden` cho Giao dịch mới.
- S29 chưa hiện Quỹ riêng của chính mình (UX-DR168); Epic 6 bổ sung cùng `private-fund-badge`.
- Đóng S25 sửa Quỹ mở bằng link trong lúc sổ còn nạp thì về S24 thay vì S29 (hiếm).
