---
title: 'Story 3.16: Xoá và khôi phục Tài khoản tiền'
type: 'feature'
created: '2026-12-02'
baseline_revision: 'febc0e9c9ed60c99caec4a4e93af690b88e888a6'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-13-chi-tiet-tai-khoan-tien-va-dieu-chinh-so-du.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Chủ hộ chưa xoá được Tài khoản tiền (FR-7, UX-DR370) và chưa có S28 "Tài khoản tiền đã xoá" để khôi phục (UX-DR167). Lớp dữ liệu đã sẵn: `AccountChange.delete/restore`, `ledgerVisibility` ẩn Thu/Chi của tài khoản đã xoá, Rules `accounts` nhận `restore` không giới hạn (`validChange(true)`), nhưng không có use case, màn xác nhận, S28, hay test Rules theo Vai trò cho xoá/khôi phục tài khoản.

**Approach:** Thêm hàm thuần tính ảnh hưởng của việc xoá và hai use case `DeleteAccount` / `RestoreAccount` (thẻ ghi nợ liên kết đi cùng tài khoản ngân hàng trong cùng batch), nút "Xoá Tài khoản tiền" ở S25 với `ConfirmDialog` nêu số Giao dịch và các Tài khoản tiền có Chuyển khoản, lối vào S28 cuối S24 và màn S28 khôi phục. Không đổi `ledgerVisibility`/`balanceContribution`, không đổi Rules (chỉ thêm test).

## Boundaries & Constraints

**Always:**
- **Domain** `lib/domain/accounts/account_deletion.dart` (mới, thuần Dart):
  - `deletionGroupOf(snapshot, accountId)` → tài khoản đó + các thẻ ghi nợ **còn dùng** có `linkedAccountId == accountId` (chỉ khi tài khoản là ngân hàng).
  - `accountDeletionImpact(snapshot, accountId)` → `AccountDeletionImpact { int transactionCount, List<AccountRef> transferSides, List<Account> linkedCards }` (bất biến, `==`, `toString` không có tên/số tiền). `transactionCount` = số Giao dịch đang hiện (`ledgerVisibility(...).isShown`) có ít nhất một phía `Owned` thuộc nhóm xoá (Thu, Chi kể cả phí, Chuyển khoản). `transferSides` = các phía kia, khác nhau, của Chuyển khoản đang hiện có đúng một phía thuộc nhóm xoá: `Owned` còn dùng theo thứ tự `liveAccountsInOrder` (bỏ phía đã xoá hoặc snapshot không có), rồi `PrivateFundOf` (một mục mỗi membership). `linkedCards` = các thẻ của nhóm xoá, theo thứ tự hiển thị.
  - `deletedAccounts(snapshot)` → tài khoản đã xoá có `SharedVisibility`, mới xoá trước (`deletedAt` giảm dần), rồi theo `compareAccounts`.
  - `restoreBlockerOf(snapshot, account)` → tài khoản ngân hàng đã xoá mà thẻ ghi nợ đã xoá này liên kết tới, hoặc `null`.
- **Use case** trong `account_use_cases.dart`, thêm vào `AccountUseCases` (`deleteAccount`, `restoreAccount`), khuôn `DeleteAccountGroup`, một lời gọi `write`, không ghi gì vào Giao dịch (AD-11):
  - `DeleteAccount(snapshot, accountId)`: tài khoản sống (`_liveAccount`) → `LedgerOperation(AccountChange.delete(account), companions: [AccountChange.delete(card) cho mỗi thẻ của deletionGroupOf])` — cùng batch nên cùng `deletedAt`.
  - `RestoreAccount(snapshot, accountId)`: không có → `NotFoundFailure`; còn sống → `InvalidDataFailure`; `restoreBlockerOf != null` → `InvalidDataFailure`; ngược lại `AccountChange.restore(account)` + companions `restore` cho mọi thẻ ghi nợ đã xoá có `linkedAccountId == accountId` và `deletedAt == account.deletedAt`. Không giới hạn thời gian.
- **S25** `account_form_screen.dart`, chỉ khi sửa (đã có `accountId`) và Chủ hộ (form đã nằm trong `WriteAccessGate`): `OutlinedButton.icon` key `account-form-delete`, chữ "Xoá Tài khoản tiền", `foregroundColor: colors.error`, `Icons.delete_outline`, cuối danh sách trường (khuôn `template_form_screen.dart` L741–754). Chạm → `ConfirmDialog`:
  - tiêu đề "Xoá {tên}?"; thân: số Giao dịch (plural; 0 → câu "chưa có Giao dịch nào") + "Thu/Chi của nó sẽ ẩn khỏi sổ và báo cáo tới khi khôi phục; khôi phục được bất cứ lúc nào ở Tài khoản tiền đã xoá";
  - `status:` (key `account-delete-impact`) có, khi khác rỗng: dòng "Chuyển khoản với các Tài khoản tiền sau vẫn hiện và vẫn tính vào Số dư của chúng:" + một dòng mỗi phía (tên qua khuôn `BookLabels.accountName`: `Owned` → tên, `PrivateFundOf` → `bookOthersPrivateFund`); dòng "Thẻ ghi nợ liên kết cũng bị xoá: …"; với thẻ ghi nợ: dòng "Chi bằng thẻ này sẽ không còn trừ vào {ngân hàng} tới khi khôi phục.";
  - nút `account-delete-cancel` ("Huỷ", `autofocus: true`, trước) và `account-delete-confirm` ("Xoá", màu `error`).
  - Xác nhận → `deleteAccount`; `Ok` → `context.go` tới `AppRoutes.funds` nếu loại Quỹ, ngược lại `AppRoutes.moneyAccounts` (không `pop` về S26 đã "không còn"), snackbar "Đã xoá {tên}." (key `account-deleted-snackbar`); `Err` → snackbar lỗi như `_save`, ở lại form.
- **S24** `money_accounts_screen.dart`: khi Chủ hộ và `deletedAccounts(snapshot)` khác rỗng, cuối màn (sau `AccountSections`, kể cả khi không còn tài khoản sống nào / trạng thái trống) một hàng lối vào key `deleted-accounts-entry`: biểu tượng thùng rác, "Tài khoản tiền đã xoá (N)", chevron, cao ≥ 48, đọc như nút; chạm → `AppRoutes.deletedMoneyAccounts`. Người ghi/Người xem không có hàng này.
- **S28** `lib/presentation/accounts/deleted_accounts_screen.dart` (mới): route gốc `AppRoutes.deletedMoneyAccounts = '/money-account/deleted'` (ngoài shell như S25, khai báo trước `editMoneyAccountPath`), `FullScreenPage` tiêu đề "Tài khoản tiền đã xoá", bọc `WriteAccessGate(manageAccountsAndCategories)`. Dòng giới thiệu "Khôi phục để Tài khoản tiền và Thu/Chi của nó trở lại sổ và báo cáo. Chuyển khoản với Tài khoản tiền còn dùng vẫn hiện ở phía còn dùng."; danh sách `deletedAccounts` (key `deleted-account-<id>`): tên, nhãn loại (`account_type_labels.dart`), "Đã xoá {ngày}" (ngày theo múi giờ máy, định dạng ngày hiện có), nút `TextButton.icon` key `deleted-account-restore-<id>` ("Khôi phục", `Icons.restore`) — thẻ có `restoreBlockerOf` thì thay nút bằng dòng "Khôi phục {ngân hàng} trước". Không có số dư. Khôi phục: không hỏi lại; `Ok` → snackbar "Đã khôi phục {tên}." (key `account-restored-snackbar`), hàng biến mất; `Err` → snackbar lỗi. Danh sách rỗng → `EmptyState` "Không có Tài khoản tiền nào đã xoá". Skeleton/vòng chờ khi sổ chưa tải (khuôn S24). Bố cục compact và expanded (bề rộng tối đa như S25).
- **ARB** `vi`/`en` có `@key.description` (plural cho số Giao dịch và "(N)"), override trong `test/support/long_text_localizations.dart`; tái dùng `commonDelete`, `commonCancel`, `trashRestore`, `bookOthersPrivateFund`. Không log/Analytics/báo lỗi chứa tên tài khoản.
- Thứ tự an toàn: `domain/` thuần Dart; presentation không import `data/`; ghi chỉ qua `AccountUseCases` → `LedgerWriter`.

**Never:**
- Không sửa `ledgerVisibility`, `balanceContribution`, `_balanceKey`, `firestore.rules`, `ledgerSchemaVersion`, `.github/`; không ghi vào Giao dịch hay Mẫu khi xoá/khôi phục; không xoá cứng; không thêm package.
- Không làm Quỹ riêng (S25 hiện chỉ cho tài khoản chung; Epic 6), xoá hàng loạt, xoá Danh mục, hay lọc thùng rác Giao dịch theo tài khoản đã xoá.
- Không chạy test trên `dev`/`prod`, không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Xoá tài khoản có Chuyển khoản | Tiền mặt C: 3 Chi, 1 Thu, Chuyển khoản C→Ngân hàng B 1.000.000 kèm phí 3.300 | ảnh hưởng: 6 Giao dịch (4 Thu/Chi + Chuyển khoản + phí), `transferSides = [B]`; sau xoá Thu/Chi và phí của C ẩn, Chuyển khoản hiện ở phía B, Số dư B không đổi | — |
| Hai phía cùng xoá | Chuyển khoản C→B, cả C và B đã xoá | Chuyển khoản ẩn (`accountDeleted`) | — |
| Quỹ riêng người khác | Chuyển khoản C→`pf:m2` | `transferSides` có `PrivateFundOf(m2)`, hiện nhãn `bookOthersPrivateFund` | — |
| Chưa có Giao dịch | tài khoản mới | `transactionCount 0`, câu "chưa có Giao dịch nào" | — |
| Đã xoá / ẩn sẵn | Giao dịch đã xoá mềm; tài khoản ẩn | Giao dịch đã xoá không đếm; tài khoản ẩn xoá được như thường | — |
| Ngân hàng có thẻ | xoá Ngân hàng N có thẻ D (còn dùng) và D2 (đã xoá trước) | một batch xoá N và D (cùng `deletedAt`); D2 không đổi; Chi của D ẩn | — |
| Khôi phục ngân hàng | N và D cùng `deletedAt`, D2 khác | N và D trở lại, D2 vẫn xoá | — |
| Thẻ bị chặn | khôi phục D khi N còn xoá | S28 không có nút, hiện "Khôi phục N trước" | use case → `InvalidDataFailure` |
| Xoá thẻ một mình | xoá D, N còn dùng | Chi của D ẩn, Số dư N tăng tương ứng; hộp thoại có câu cảnh báo về N | — |
| Khôi phục rất lâu sau | tài khoản xoá 400 ngày trước | khôi phục được (domain, Rules) | — |
| Sai trạng thái | xoá tài khoản đã xoá/không có; khôi phục tài khoản sống/không có | `InvalidDataFailure` / `NotFoundFailure`, không ghi gì | snackbar lỗi |
| Quyền | Người ghi, Người xem | không có nút xoá ở S25 (đã bị chặn), không có lối S28; Rules từ chối `delete`/`restore` của họ | — |
| Offline | xoá/khôi phục khi mất mạng | S24/S28/Sổ đổi ngay (bản lạc quan), đồng bộ sau | — |

</intent-contract>

## Code Map

- `lib/domain/accounts/account.dart` -- `Account` (`type`, `linkedAccountId`, `visibility`, `hidden`, `deletedAt`), `AccountType.debitCard`/`bank`/`fund`.
- `lib/domain/accounts/account_use_cases.dart` -- `_write` L149–156, `_liveAccount` L160–165, `DeleteAccountGroup` L379–405 (khuôn), `SetAccountHidden` L409, `AccountUseCases` L558–594 (thêm hai trường + doc "Story 3.4" → nêu 3.16).
- `lib/domain/accounts/account_layout.dart` -- `liveAccountsInOrder` L150, `compareAccounts`, `accountLayout` L178 (bỏ tài khoản đã xoá sẵn), `pickableAccounts` L283, `linkableBankAccounts` L291 (không cần đổi: thẻ xoá cùng ngân hàng).
- `lib/domain/ledger/ledger_writer.dart` -- `AccountChange.delete` L145 / `restore` L151 (truyền tài khoản như đang lưu), `LedgerOperation(primary, companions:)` L353–365; `lib/data/firestore/ledger_writer/ledger_write_plan.dart` `_materialize` L473 (một `editedAt` mỗi batch; companions không bị tách), `_writeAccount` L612–637 (`deletedAt = editedAt` khi delete, merge chỉ `deleted_at` + protocol). Không sửa.
- `lib/domain/ledger/ledger_rules.dart` -- `LedgerSnapshot.accounts`/`account(id)` gồm tài khoản đã xoá (L56/L76), `ledgerVisibility` L143–162 (Thu/Chi của tài khoản xoá → `accountDeleted`; Chuyển khoản chỉ ẩn khi cả hai phía xoá; phí là Chi của Nguồn nên ẩn khi Nguồn xoá), `balanceContribution` L178. Không sửa.
- `lib/domain/reports/balances.dart`, `book_days.dart`, `income_expense_totals.dart`, `account_detail.dart` -- đã đi qua `ledgerVisibility`; dùng trong test AC "Số dư B không đổi".
- `lib/data/memory/memory_ledger_writer.dart` L272–289 -- server bộ nhớ đã cho `accounts` khôi phục không giới hạn; dùng cho test use case.
- `firestore.rules` L452–480 `validChange(restoreAnyTime)`, L589–599 `match /accounts` (`isHouseholdOwner`, `validChange(true)`). Không sửa.
- `test/rules/ledger.test.ts` -- `describe('ledger role table (Story 3.2)')` L290 (hàng `create-account` L391, `update-account` L397, khuôn `soft-delete-account-group` L443: thêm `soft-delete-account`, `restore-account`), `describe('write protocol (AD-12)')` L676, test "restore … accounts any time" L794–819 (khuôn seed tài khoản đã xoá `deleted(ago(400 * DAY))`, `stamp('restore', OWNER)`), `describe('account groups (Story 3.4)')` L989 (khuôn describe mới).
- `lib/presentation/accounts/account_form_screen.dart` -- `AccountFormScreen({accountId, initialType})` L70, `WriteAccessGate` L324, `_leave` L205, `_save` L216–267 (khuôn snackbar lỗi), `_close` L179 (`ConfirmDialog` khuôn), tài khoản đã xoá → `failureNotFound` L304, danh sách trường kết thúc ~L584, thanh Lưu L612–644.
- `lib/presentation/templates/template_form_screen.dart` L458–500 (`_delete`: `ConfirmDialog`, `autofocus` Huỷ, nút xác nhận màu `error`), L741–754 (nút xoá viền đỏ) -- khuôn.
- `lib/presentation/common/confirm_dialog.dart` -- `ConfirmDialog({title, body, actions, status})`.
- `lib/presentation/accounts/money_accounts_screen.dart` -- `MoneyAccountsBody` L57, `_run` L76–98, `canManage` L170, nút Chủ hộ L209–230, `AccountSections(...)` L231–273 (lối S28 đặt sau), nhánh trạng thái trống (empty state khi không còn tài khoản sống — lối S28 cũng phải có ở đó).
- `lib/presentation/accounts/funds_screen.dart` -- Quỹ chung mở S25 để sửa (`_openEdit` L84) nên nút xoá ở S25 phủ cả Quỹ.
- `lib/presentation/accounts/account_detail_screen.dart` L166–177 -- tài khoản đã xoá hiện `account-detail-gone`; L465–468 tên tài khoản liên kết.
- `lib/presentation/accounts/account_card.dart`, `account_type_labels.dart` -- nhãn loại cho hàng S28.
- `lib/presentation/book/book_labels.dart` L60–65 -- `accountName(side)` (`PrivateFundOf` → `bookOthersPrivateFund`).
- `lib/presentation/trash/trash_screen.dart` L199–249 -- khuôn khôi phục không hỏi lại + snackbar + giữ tiêu điểm (`RowFocusGroup`).
- `lib/presentation/shell/full_screen_page.dart`, `common/empty_state.dart`, `common/write_access_gate.dart`.
- `lib/app/router.dart` -- `AppRoutes` (`newMoneyAccount` L117, `editMoneyAccountPath`/`editMoneyAccount` L127–132, `moneyAccounts` L114, `funds`), root `GoRoute` L373–392 (thêm S28 trước route sửa); `test/presentation/shell/app_destination_test.dart` L47–51 (khuôn test đường dẫn).
- `lib/app/providers.dart` -- `accountUseCasesProvider`, `ledgerStateProvider`, `currentHouseholdProvider`, `appLanguageProvider`.
- ARB `lib/l10n/app_vi.arb` (khối tài khoản L1310–1696, `accountGroupDeleteTitle` L1434 khuôn placeholder; `commonDelete` L1306, `trashRestore` L2715), `app_en.arb`; `test/l10n/arb_keys_test.dart`; `test/support/long_text_localizations.dart`.
- Test support: `test/support/shell_harness.dart` `pumpShell(...)` L62, `ledger_seed.dart` (`seedAccount` L36, `seedTransaction` L82), `ledger_fixtures.dart` (`account()` L21, `expense`, `fee`, `transfer` L166, `vnd`). Test hiện có: `test/domain/accounts/account_use_cases_test.dart`, `test/presentation/accounts/{account_form_screen,money_accounts_screen}_test.dart` (`_pumpAccounts` L57, `_pump` L128, `group('the owner')` L344), `test/presentation/trash/trash_screen_test.dart` (khuôn), `test/presentation/layout_stress_test.dart`.
- `integration_test/app_test.dart` -- bước 3.15 gọi ở L872–875 (thêm bước 3.16 sau, trước "An expanded window"), `_moneyAccounts` L2459 (tài khoản đã tạo), `_recordTransfer` (Chuyển khoản giữa hai tài khoản), `_editDeleteRestore` L3425 (khuôn hộp thoại xoá `23c`), `_readDocument` L2210, `_readLedgerDocs` L4371, `_expectHub`, `_tap`, `_pumpUntilFound`. Ảnh tiếp theo: `28*`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/accounts/account_deletion.dart` (mới) -- `deletionGroupOf`, `AccountDeletionImpact`, `accountDeletionImpact`, `deletedAccounts`, `restoreBlockerOf` như Boundaries.
- `lib/domain/accounts/account_use_cases.dart` -- `DeleteAccount`, `RestoreAccount`, thêm vào `AccountUseCases`.
- `lib/app/router.dart` -- `AppRoutes.deletedMoneyAccounts` + route gốc S28.
- `lib/presentation/accounts/deleted_accounts_screen.dart` (mới) -- S28.
- `lib/presentation/accounts/account_form_screen.dart` -- nút xoá, hộp thoại, điều hướng sau xoá.
- `lib/presentation/accounts/money_accounts_screen.dart` -- lối vào S28 (cả trạng thái trống).
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- chuỗi mới (nút xoá, tiêu đề/thân/khối ảnh hưởng hộp thoại, snackbar xoá/khôi phục, lối vào "(N)", tiêu đề/giới thiệu/trống S28, "Đã xoá {ngày}", "Khôi phục {ngân hàng} trước"); `en` dịch sát nghĩa.
- `test/domain/accounts/account_deletion_test.dart` (mới), `account_use_cases_test.dart` -- mọi dòng I/O Matrix ở mức domain; use case chạy trên `MemoryLedgerWriter`: một lời gọi `write`, thẻ cùng `deletedAt`, không có document Giao dịch nào bị ghi, sau xoá `accountBalances` của B không đổi và Thu/Chi của C không có trong `bookDays`/`incomeExpenseTotals`, sau khôi phục trở lại như trước.
- `test/presentation/accounts/account_form_screen_test.dart`, `money_accounts_screen_test.dart`, `deleted_accounts_screen_test.dart` (mới), `test/presentation/shell/app_destination_test.dart` -- nút xoá chỉ khi sửa; hộp thoại: số, danh sách Chuyển khoản, thẻ liên kết, câu thẻ ghi nợ, tiêu điểm đầu ở Huỷ, Huỷ không ghi; xác nhận → về S24 (Quỹ → S29), tài khoản biến mất, snackbar; lối S28 chỉ Chủ hộ và chỉ khi có tài khoản đã xoá (cả khi S24 trống), "(N)"; S28: thứ tự, khôi phục → hàng mất + tài khoản về S24, thẻ bị chặn, trống, Người ghi bị `WriteAccessGate` chặn; golden light `account_delete_dialog_compact.png`, `deleted_accounts_compact.png` (Windows + Linux qua WSL `Ubuntu`); `layout_stress_test.dart` thêm hộp thoại và S28 ở 200% vi/en, 360 px.
- `test/rules/ledger.test.ts` -- hàng `soft-delete-account`, `restore-account` trong bảng Vai trò (chỉ Chủ hộ đạt; Người ghi, Người xem, người ngoài bị từ chối); `describe('money accounts delete and restore (Story 3.16)')`: Chủ hộ xoá (chỉ `deleted_at` + protocol) rồi khôi phục; tài khoản đã xoá từ chối `update`; khôi phục kèm đổi trường khác bị từ chối; khôi phục 400 ngày sau đạt.
- `integration_test/app_test.dart` -- bước `_deleteAndRestoreAccount` sau `_noteSuggestions`: Hộ › Tài khoản tiền → mở S26 của một tài khoản có Chuyển khoản (từ bước 3.9) → Sửa → "Xoá Tài khoản tiền" → hộp thoại có số Giao dịch và tên tài khoản bên kia (`28a-account-delete-confirm`) → Xoá → S24 không còn nó, có lối "Tài khoản tiền đã xoá (1)" (`28b-account-deleted`), máy chủ có `deleted_at` (REST) → mở S28 (`28c-deleted-accounts`) → Khôi phục → S24 có lại tài khoản (`28d-account-restored`), máy chủ `deleted_at` rỗng → `_expectHub`. Chạy trên Android và web.

**Acceptance Criteria:**
- Given Chủ hộ ở S25 của một Tài khoản tiền, when chạm "Xoá Tài khoản tiền", then hộp thoại nêu số Giao dịch bị ảnh hưởng và liệt kê các Tài khoản tiền khác có Chuyển khoản với nó; Huỷ không ghi gì.
- Given tài khoản đã xoá, when xem Sổ, Home, S24 và báo cáo, then Thu/Chi của nó không hiện, Chuyển khoản với tài khoản còn dùng vẫn hiện ở phía còn dùng và Số dư phía đó không đổi; không document Giao dịch nào bị ghi.
- Given lối "Tài khoản tiền đã xoá" cuối S24, when Chủ hộ khôi phục ở S28, then tài khoản và Thu/Chi của nó trở lại, bất kể đã xoá bao lâu; Rules nhận `restore` của Chủ hộ không giới hạn thời gian và từ chối Người ghi/Người xem (có test Rules).
- Given các lệnh ở Verification, when chạy, then đều đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 21 findings — high 0, medium 0, low 14, false 7, maybe-false 0
- findings:
  - `[low]` `[reject]` (Blind) Ngân hàng có ≥ 6 thẻ ghi nợ còn dùng: 7 × `baseDocumentLookups` (3) = 21 > `maxBatchLookups` (20) nên xoá/khôi phục trả `InvalidDataFailure` — đúng (`ledger_write_plan.dart` L20/L27), nhưng một gia đình gần như không có 6 thẻ trên một tài khoản; sửa cần chia operation hoặc thêm nhánh lỗi riêng.
  - `[low]` `[reject]` (Blind) `_validCompanions` không kiểm primary là `bank` và `deletedAt` của thẻ khi khôi phục — chỉ `DeleteAccount`/`RestoreAccount` dựng operation này và đều đã lọc đúng; thêm kiểm ở planner là chặn trạng thái chưa có đường nào tạo ra.
  - `[low]` `[patch]` (Blind) Nhiều Quỹ riêng của người khác hiện cùng một nhãn lặp lại trong hộp thoại — đúng: `BookLabels.accountName` cho mọi `PrivateFundOf` cùng chuỗi `bookOthersPrivateFund`; sửa: hộp thoại chỉ hiện mỗi nhãn một lần (giữ hàm domain), thêm widget test hai Quỹ riêng.
  - `[low]` `[reject]` (Blind) Mở S25 của Quỹ riêng của mình bằng link rồi xoá thì không có ở S28 — chưa có giao diện nào tạo Quỹ riêng trước Epic 6, nên chỉ tới được bằng ID gõ tay của một Quỹ không tồn tại; Epic 6 làm S25 và khôi phục cho Quỹ riêng.
  - `[low]` `[reject]` (Blind) Xoá Quỹ chung xong về S29, S29 không có lối S28 — UX-DR167/EXPERIENCE đặt lối vào ở cuối S24; Quỹ chung đã xoá có ở S28 và khôi phục được từ đó.
  - `[false]` (Blind) Số Giao dịch gộp cả Chuyển khoản vẫn hiện — câu "{count} Giao dịch có Tài khoản tiền này. Thu/Chi của nó sẽ ẩn…" không nói mọi Giao dịch đó biến mất; Chuyển khoản là Giao dịch "bị ảnh hưởng" (mất một phía) và được liệt kê ở khối Chuyển khoản.
  - `[low]` `[reject]` (Blind) Hộp thoại tính ảnh hưởng lúc mở, xoá dùng snapshot mới: thẻ vừa liên kết trên máy khác trong lúc hộp thoại mở bị xoá mà không được nêu — chỉ Chủ hộ sửa tài khoản, cần chính họ thao tác trên hai máy cùng lúc; sửa cần so và mở lại hộp thoại.
  - `[false]` (Blind) Không có widget test Sổ/Home sau khi xoá — `test/presentation/book/book_screen_test.dart` L209 và `home/home_body_test.dart` L554 đã dựng màn với tài khoản đã xoá; các màn đọc `bookDays`/`incomeExpenseTotals`/`accountBalances`, đã test xoá rồi khôi phục ở `account_use_cases_test.dart`.
  - `[false]` (Blind) S24 trống + lối S28 có thể tràn ở 200% — `EmptyState` dùng `LayoutBuilder` + `SingleChildScrollView` (`empty_state.dart` ~L52–60) nên co trong `Expanded` mà không tràn.
  - `[low]` `[reject]` (Blind) Sổ lỗi tải thì S28 nói "không có tài khoản đã xoá" — cùng khuôn `?? LedgerSnapshot()` của thùng rác (`trash_screen.dart` L81) và S24; lỗi stream sổ hiếm và đã có báo lỗi chung.
  - `[low]` `[reject]` (Edge) ≥ 6 thẻ vượt 20 lần tra — như dòng Blind đầu.
  - `[low]` `[reject]` (Edge) `DeleteAccount` không chặn `PrivateVisibility` — như dòng Blind về Quỹ riêng.
  - `[low]` `[reject]` (Edge) Sổ lỗi → S28 trống — như dòng Blind về lỗi tải.
  - `[low]` `[reject]` (Edge) Thẻ mới liên kết trong lúc hộp thoại mở — như dòng Blind về snapshot cũ.
  - `[low]` `[reject]` (Edge) `PrivateFundOf(me)` trước khi biết `transfer_sides` bị gọi là Quỹ riêng của người khác — hành vi sẵn có của `BookLabels` ở mọi dòng sổ, không do story này; Chuyển khoản Quỹ riêng chưa tạo được trước Epic 6.
  - `[false]` (Intent) AC2 chỉ được test ở domain, không ở màn — như dòng Blind về Sổ/Home: test màn với tài khoản đã xoá có sẵn.
  - `[low]` `[reject]` (Intent) `[ASSUMPTION: kiểm tra trên máy đang dùng MM]` không có dấu vết — là việc kiểm tay của chủ sản phẩm, lượt chạy tự động không làm được; FR-7 được làm đúng nguyên văn; ghi ở Rủi ro còn lại.
  - `[false]` (Intent) Đếm/danh sách theo cách hiểu rộng (gồm Chuyển khoản, Quỹ riêng) — UX-DR370 "số Giao dịch bị ảnh hưởng + danh sách Tài khoản tiền có Chuyển khoản"; câu chữ nói rõ phần nào ẩn.
  - `[false]` (Intent) Xoá thẻ ghi nợ theo ngân hàng vượt ngoài story — FR-7 đòi "Số dư các Tài khoản tiền khác không đổi khi xoá"; Design Notes ghi lý do, đóng mục hoãn của Story 3.1/3.4.
  - `[low]` `[reject]` (Intent) S29 không có lối S28 — như dòng Blind cùng nội dung.
  - `[false]` (Intent) Không thấy test Rules đã chạy — đã chạy `npm --prefix test/rules test`: 288/288 (xem Auto Run Result).

## Design Notes

- **Thẻ ghi nợ đi theo ngân hàng** (đóng mục hoãn của Story 3.1/3.4): thẻ không có số dư riêng, Chi của thẻ trừ vào ngân hàng liên kết (`_balanceKey`). Nếu ngân hàng xoá mà thẻ còn, Chi của thẻ vẫn hiện nhưng góp vào một tài khoản không hiện — tiền biến khỏi tổng tài sản mà sổ vẫn có dòng, và form sửa thẻ không lưu được. Xoá thẻ cùng batch với ngân hàng (companion, cùng `deletedAt`) giữ quy tắc FR-7 đúng nguyên văn và không phải đổi `ledgerVisibility`. Khôi phục ngân hàng mang lại đúng các thẻ xoá cùng lần; thẻ xoá riêng trước đó giữ nguyên. Xoá riêng một thẻ thì Chi của thẻ ẩn và Số dư ngân hàng tăng — FR-7 nói Thu/Chi của tài khoản đã xoá ẩn; cách thẻ trừ tiền là `[ASSUMPTION]` của PRD, nên hộp thoại nói rõ hậu quả này. Hai máy offline (một máy tạo thẻ liên kết N, máy kia xoá N) có thể để lại thẻ sống trỏ vào N đã xoá; hiếm, không xử lý ở story này.
- **Lối S28 chỉ cho Chủ hộ và chỉ khi có tài khoản đã xoá:** chỉ Chủ hộ khôi phục được (AD-12, Rules), nên Người ghi/Người xem không cần màn này; ẩn khi rỗng để S24 không có lối dẫn tới màn trống. Mockup có hàng lối vào cố định nhưng không có S28 (UX-DR167 "Mockup: không").
- **S28 là route gốc** `/money-account/deleted` như S25: tránh trùng với `:accountId` dưới `/household/accounts`, và cùng dạng toàn màn trên compact lẫn expanded.
- **Không hiện số dư ở S28:** khi tài khoản đã xoá, Thu/Chi của nó không góp gì nên "số dư" tính ra chỉ còn số dư ban đầu ± Chuyển khoản — gây hiểu lầm.

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart') <file mới chưa track>` -- expected: exit 0 (chia lô nếu dòng lệnh Windows quá dài).
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt (gồm golden Windows); golden Linux tạo/kiểm trong WSL `Ubuntu` (Flutter 3.50.1) bằng `flutter test --update-goldens <file>` rồi chạy lại.
- `npm --prefix functions run lint` và `npm --prefix functions run build` -- expected: đạt (không đổi Functions).
- Emulator đang chạy sẵn (không chạy `emulators:exec`/`emulators:start`): `npm --prefix functions test` và `npm --prefix test/rules test` -- expected: fail 0.
- Emulator đang chạy sẵn, Android emulator: `flutter test integration_test --flavor dev` -- expected: đạt, gồm bước `_deleteAndRestoreAccount`.

## Auto Run Result

Status: done

**Tóm tắt:** Chủ hộ xoá được Tài khoản tiền ở S25 ("Xoá Tài khoản tiền"). Hộp thoại xác nhận nêu số Giao dịch bị ảnh hưởng, các Tài khoản tiền có Chuyển khoản với nó, các thẻ ghi nợ bị xoá cùng, và với thẻ ghi nợ thì nêu hậu quả cho ngân hàng liên kết. Xoá ngân hàng thì xoá luôn thẻ ghi nợ còn dùng trong cùng batch (cùng `deletedAt`). Cuối S24, Chủ hộ có lối "Tài khoản tiền đã xoá (N)" sang S28 (`/money-account/deleted`) để khôi phục, không giới hạn thời gian. Khôi phục ngân hàng mang lại các thẻ xoá cùng lần; thẻ có ngân hàng còn xoá phải chờ khôi phục ngân hàng trước. `ledgerVisibility`/`balanceContribution` và `firestore.rules` không đổi; không ghi gì vào Giao dịch.

**Lệch khỏi spec (có chủ đích):** Code Map ghi `ledger_write_plan.dart` "Không sửa", nhưng planner chỉ nhận phí làm companion. Subagent thêm `_validCompanions`: nhận thêm thẻ ghi nợ liên kết làm companion của `delete`/`restore` tài khoản (cùng op), kèm test planner nhận/từ chối. Doc `LedgerOperation.companions` cập nhật theo.

**File thay đổi:**
- `lib/domain/accounts/account_deletion.dart` (mới): `deletionGroupOf`, `AccountDeletionImpact`, `accountDeletionImpact`, `deletedAccounts`, `restoreBlockerOf`.
- `lib/domain/accounts/account_use_cases.dart`: `DeleteAccount`, `RestoreAccount` trong `AccountUseCases`.
- `lib/domain/ledger/ledger_writer.dart`, `lib/data/firestore/ledger_writer/ledger_write_plan.dart`: companion thẻ ghi nợ khi xoá/khôi phục tài khoản.
- `lib/app/router.dart`: route gốc S28 `AppRoutes.deletedMoneyAccounts`.
- `lib/presentation/accounts/account_form_screen.dart`: nút xoá, hộp thoại ảnh hưởng, về S24/S29 sau khi xoá.
- `lib/presentation/accounts/money_accounts_screen.dart`: `DeletedAccountsEntry` cuối S24 (cả trạng thái trống), chỉ Chủ hộ.
- `lib/presentation/accounts/deleted_accounts_screen.dart` (mới): S28.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart`: chuỗi mới.
- `test/support/ledger_seed.dart`: `seedTransaction` nhận Chuyển khoản tới Quỹ riêng (`pf:`).
- Test: `test/domain/accounts/account_deletion_test.dart` (mới), `account_use_cases_test.dart`, `test/data/firestore/ledger_writer/ledger_write_plan_test.dart`, `test/presentation/accounts/account_form_screen_test.dart`, `deleted_accounts_screen_test.dart` (mới), `money_accounts_screen_test.dart`, `layout_stress_test.dart`, `test/presentation/shell/app_destination_test.dart`, goldens `account_delete_dialog_compact.png` và `deleted_accounts_compact.png` (Windows + Linux), `test/rules/ledger.test.ts` (hàng `soft-delete-account`, `restore-account`, describe Story 3.16), `integration_test/app_test.dart` (bước `_deleteAndRestoreAccount`, ảnh `28a`–`28d`).

**Kiểm Matrix:** bổ sung ở bước Verify các test còn thiếu: nhãn Quỹ riêng của người khác trong hộp thoại, xoá offline (S24 đổi ngay, máy chủ nhận sau), khôi phục offline ở S28, xoá tài khoản ẩn.

**Review:** 21 phát hiện (high 0, medium 0, low 14, false 7, maybe-false 0).
- Patch: 1 (low) — hộp thoại hiện mỗi nhãn Quỹ riêng một lần, có widget test hai Quỹ riêng.
- Deferred: 0.
- Bị loại: 13 low và 7 false, mỗi dòng có lý do ở Review Triage Log. Chính: ngân hàng ≥ 6 thẻ vượt giới hạn 20 lần tra mỗi batch (hiếm); Quỹ riêng chưa tạo được trước Epic 6; lối S28 đặt ở S24 theo UX-DR167; sổ lỗi tải dùng khuôn sẵn có của thùng rác.

**Follow-up review:** `false`. Lượt này chỉ patch 1 mục low (0 high, 0 medium).

**Verification (sau bản vá review):**
- `dart format --set-exit-if-changed` (mọi file Dart, chia lô 60 file): exit 0. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 3009 đạt, 1 bỏ qua (golden ngoài nền tảng, có từ trước). Golden Linux của hai ảnh mới do subagent tạo và kiểm trong WSL `Ubuntu`.
- `npm --prefix functions run lint` / `build`: đạt. `npm --prefix functions test`: 313/313.
- `npm --prefix test/rules test`: trên `demo-ourmoney` hỏng ở `clearFirestore` (HTTP 500), cùng lỗi Emulator chung đã ghi ở Story 3.15, không do code. Chạy lại với `PROJECT_ID` tạm `demo-ourmoney-verify`: 288/288, gồm hàng `soft-delete-account`/`restore-account` và describe Story 3.16; đã hoàn nguyên `test/rules/emulator.ts`.
- Android `emulator-5554`, `flutter test integration_test --flavor dev`: 55/55 đạt, gồm `app_test.dart` có bước `_deleteAndRestoreAccount`.

**Rủi ro còn lại:**
- Cách thẻ ghi nợ trừ vào ngân hàng và hành vi khi xoá vẫn là `[ASSUMPTION]` của PRD (FR-7), chưa kiểm trên máy đang dùng Money Manager.
- Ngân hàng có từ 6 thẻ ghi nợ còn dùng không xoá/khôi phục được (giới hạn 20 lần tra mỗi batch), chỉ báo lỗi chung.
- Hai máy offline (một máy liên kết thẻ mới vào N, máy kia xoá N) có thể để lại thẻ sống trỏ vào N đã xoá.
- Chưa chạy E2E web (headless Chrome) và `/security-review` trên máy này; pipeline chạy các bước đó.
- Emulator chung vẫn có listen stream chết trên `demo-ourmoney`, nên `npm --prefix test/rules test` hỏng ở `clearFirestore` tới khi người vận hành khởi động lại Emulator.
