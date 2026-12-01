---
title: 'Story 3.9: Chuyển khoản nội bộ và phí'
type: 'feature'
created: '2026-12-01'
baseline_revision: '4f71de19bf08705e42472cf3420bf9c92caba8fa'
status: 'in-progress'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-8-ghi-thu-va-chi.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** S11 (3.8) chỉ ghi Thu/Chi: chưa có tab Chuyển khoản, nút ⇄, ô Phí, nút "Chuyển khoản" ở Home; use case và bản nháp từ chối `transfer`; chưa có cách sửa/xoá Chuyển khoản kèm phí trong cùng batch; Period card ở Home luôn 0 nên chưa có tổng Thu/Chi nào loại Chuyển khoản.

**Approach:** Domain: use case ghi/sửa/xoá/khôi phục Chuyển khoản kèm khoản Chi phí (ID `companionId(transferId, 'fee')`, cùng `LedgerOperation` nên cùng batch — writer đã hỗ trợ), hàm Danh mục phí mặc định, hàm thuần tổng Thu/Chi loại Chuyển khoản. UI: thêm tab Chuyển khoản vào S11 (Nguồn → ⇄ → Đích, picker Đích tắt hàng đang là Nguồn, ô Phí thu gọn), nút "Chuyển khoản" ở "Ghi nhanh", Period card dùng tổng thật.

## Boundaries & Constraints

**Always:**
- **Domain (`lib/domain/transactions/transfer_use_cases.dart`, mới; nối vào `TransactionUseCases`)** —
  - `TransferFeeDraft {Money amount, String categoryId}`; `TransferDraft {Money amount, String fromAccountId, String toAccountId, CalendarDay occurredOn, DateTime occurredAt (UTC), String note, List<String> tags, TransferFeeDraft? fee}`.
  - `String transferFeeId(String transferId) => companionId(transferId, 'fee')` (UUID v5, AD-7).
  - Kiểm chung (trả `InvalidDataFailure`, không ghi gì): Nguồn và Đích chọn được (`pickableAccount`; khi sửa, phía bằng phía của `before` được giữ dù không còn chọn được, miễn chưa xoá); Nguồn ≠ Đích; `amount.minor > 0`; `amount.currency` == tiền tệ Nguồn == tiền tệ Đích (khác tiền tệ để Epic 7); phí: `minor > 0`, tiền tệ == Nguồn, Danh mục qua `isPickableCategory(snapshot, id, TransactionKind.expense)` (khi sửa, Danh mục phí đang lưu được giữ). Note `trim()`, tag qua `normalizeTags`.
  - `recordTransfer({snapshot, draft}) → Result<Transfer, Failure>`: `Transfer(id: newId(), from/to: AccountRef.owned, origin normal)`; có phí → `Expense(id: transferFeeId(tx.id), account: owned(from), amount/categoryId của phí, occurredOn/occurredAt như Chuyển khoản, note '', tags [], origin fee, feeOf: tx.id)`; ghi `writer.write([LedgerOperation(TransactionChange.create(tx), companions: [create(fee)?])])`.
  - `updateTransfer({snapshot, required Transfer before, draft})`: Chuyển khoản → `TransactionChange.update(before, after)` (giữ id, `createdBy/createdAt`); phí đang lưu = `snapshot.transaction(transferFeeId(before.id))`: còn sống + có phí mới → `update` (đi theo Nguồn, ngày, giờ mới; số tiền/Danh mục mới); còn sống + bỏ phí → `delete`; chưa từng có + có phí → `create`; đã xoá mềm + có phí mới → `Err(InvalidDataFailure)` (Design Notes); tất cả là `companions` của cùng một `LedgerOperation`.
  - `deleteTransfer({snapshot, transfer})`: `delete` Chuyển khoản + `delete` phí nếu còn sống, một operation. `restoreTransfer({snapshot, transfer})`: `restore` Chuyển khoản + `restore` phí nếu phí đã xoá với cùng `deletedAt` (writer đóng một `deletedAt` cho cả batch).
  - `String? defaultFeeCategoryId(LedgerSnapshot snapshot, {required bool subcategoriesEnabled})` (thuần): trong `pickableCategories(snapshot, expense, …)` theo thứ tự hiển thị, Danh mục đầu tiên (cha trước, rồi con) có tên `trim().toLowerCase()` là `phí` hoặc `fee` (tên Function seed theo ngôn ngữ Hộ, `functions/src/commands/default_categories.ts:44`); không có → `null`.
- **Tổng Thu/Chi (`lib/domain/reports/income_expense_totals.dart`, mới)** — `({int income, int expense}) incomeExpenseTotals(LedgerSnapshot snapshot, {required CalendarDay from, required CalendarDay to, required String mainCurrency})` (đơn vị nhỏ của Tiền chính): chỉ Giao dịch `ledgerVisibility(...).isShown`, `occurredOn` trong `[from, to]`; bỏ mọi `Transfer` (FR-50 để Epic 7); Thu cộng vào `income`, Chi (kể cả phí `origin fee`) cộng vào `expense`, số âm trừ thẳng; khác Tiền chính → `convertMoney(rate: fxToMain)`, không có/không hợp lệ tỷ giá → bỏ qua. Home: `PeriodCard(income:, expense:)` lấy từ hàm này với Kỳ hiện tại và snapshot của `ledgerStateProvider` (chưa tải → 0). Dòng phạm vi "Không gồm Chuyển khoản nội bộ…" đã có, giữ nguyên. Sửa doc `PeriodCard` (expense có thể âm khi hoàn tiền nhiều hơn; `MoneyText` tone expense đã hiện `+`).
- **S11 tab Chuyển khoản (`record_form_screen.dart`)** —
  - `SegmentedButton` 3 đoạn Chi | Thu | Chuyển khoản (`amountToneTransfer`); `transactionKindLabel` thêm transfer. 200% ở 360 px không tràn (cho nhãn xuống dòng nếu cần).
  - Thứ tự hiển thị = thứ tự tiêu điểm: loại → số tiền (tone transfer) → "Nguồn" (`record-form-from`) → ⇄ (`record-form-swap`) → "Đích" (`record-form-to`) → Ngày giờ → Ghi chú → chip Tag → Phí (`record-form-fee`) → Lưu. Không có Danh mục.
  - Trạng thái: `_accountId` dùng làm Nguồn (nên đổi loại giữ tài khoản ↔ Nguồn); thêm `_toAccountId`, ô phí (`TextEditingController`), `_feeCategoryId`, `_feeExpanded`. Đổi loại giữ số tiền, ngày giờ, ghi chú, Tag; Đích và Phí giữ trong form khi đổi qua lại nhưng chỉ dùng khi loại là Chuyển khoản; sang Chuyển khoản xoá Danh mục (như 3.8). Tiền tệ controller theo Nguồn.
  - Mặc định khi mở tab: Nguồn = `lastUsedAccountId`, Đích trống, Phí trống thu gọn, `_feeCategoryId = defaultFeeCategoryId(...)`.
  - Chọn Nguồn bằng tài khoản đang là Đích → Đích về trống. ⇄ (`swap-button`: tròn 40 nền `surfaceContainerHigh`, biểu tượng `swap_vert` màu `primary`, vùng chạm 48, căn giữa giữa hai hàng, tooltip + semantics "Đổi chiều Nguồn và Đích") luôn bật, một chạm đổi Nguồn ↔ Đích (kể cả khi một bên trống); Phí tự theo Nguồn mới.
  - Picker Đích = `showAccountPicker(..., disabledId: Nguồn, disabledReason: "Đang là Nguồn")`: hàng đó vẫn hiện, tắt (không chạm được, chữ màu tắt), dòng phụ là lý do, semantics `enabled: false` + nhãn có lý do. Không còn hàng bật nào → dưới danh sách có câu "Chuyển khoản cần một Tài khoản tiền khác" và (Chủ hộ) nút "Tạo Tài khoản tiền" dùng lại luồng `createAccountChoice` (quay lại tự chọn tài khoản mới vào Đích). `PickerRow` thêm `enabled` (mặc định `true`).
  - **Phí** (`collapsible-field`, DESIGN L415): hàng tiêu đề cao ≥ 48, "Phí" `label-lg` + tóm tắt `body-sm` `onSurfaceVariant` ("Không có phí" / "Phí 3.300 ₫ · <Danh mục phí>") + `expand_more` (xoay khi mở), semantics nút có `expanded`; mở/đóng không đổi tiêu điểm. Mở ra: "Số tiền phí" (`record-form-fee-amount`) là `TextField` số thường (`TextInputType.numberWithOptions(decimal: minorDigitsOf(currency) > 0)`, `parseMoneyInput` theo tiền tệ Nguồn), không mở bàn phím số của form (tiêu điểm vào ô → đóng bàn phím số như Ghi chú); "Danh mục phí" (`record-form-fee-category`) là `RecordPickerField` mở `showCategoryPicker(kind: expense)`; chú thích `body-sm` "Ghi là khoản Chi của <tên Nguồn>" (chưa có Nguồn → "Ghi là khoản Chi của Nguồn"). Ô phí rỗng hoặc = 0 → không có phí.
  - Lý do Lưu tắt (theo thứ tự): lỗi số tiền; số tiền ≤ 0 → "Số tiền Chuyển khoản phải lớn hơn 0"; "Chọn Nguồn"; "Chọn Đích"; ô phí lỗi (dùng `amountErrorMessage`, chuyển từ `account_form_screen.dart:46` sang `lib/presentation/amount/`, form tài khoản import lại); phí âm → "Phí không được âm"; có phí mà chưa Danh mục phí → "Chọn Danh mục phí".
  - Lưu → `TransactionUseCases.recordTransfer`; nhãn "Lưu · 2.000.000 ₫" (không dấu), semantics "Lưu " + `amountSpokenLabel(tone transfer)`; snackbar/đọc như 3.8 với `kindLabel` "Chuyển khoản"; đóng form, tiêu điểm về nút mở.
  - Dirty check (`_Values`) và bản nháp gồm Đích, chữ ô phí, Danh mục phí.
- **Bản nháp** — `RecordDraft` thêm `toAccountId?`, `feeText` (mặc định ''), `feeCategoryId?`; JSON thêm `to_account_id`, `fee_text`, `fee_category_id` (thiếu → mặc định, bản nháp cũ vẫn đọc được); bỏ chặn `transfer` ở `recordDraftFromJson`. Khôi phục: bỏ Đích/Danh mục phí không còn chọn được.
- **Route/Home** — `transactionKindOf('transfer')` → transfer. `QuickRecordPanel` thêm nút thứ ba "Chuyển khoản" (`quick-record-transfer`, `Icons.swap_horiz`, màu `colors.transfer`), cùng khuôn `returnFocus`; 200% không tràn.
- **Rules test** — `test/rules/ledger.test.ts`: thêm ca bảng Vai trò `create-transfer-with-fee` (một `writeBatch`: Chuyển khoản + Chi phí có `fee_of`, `origin: 'fee'`) — Chủ hộ, Người ghi được; Người xem bị từ chối. Không đổi `firestore.rules`.
- Chuỗi chỉ qua ARB `vi`/`en` có `@key.description`; key có placeholder → override ở `test/support/long_text_localizations.dart`. Log/Analytics không chứa số tiền, tên. `domain/` thuần Dart, qua `no_double_test`.

**Never:**
- Không làm màn sửa/xoá/thùng rác (3.11), Sổ/hàng Giao dịch (3.10), Quỹ riêng trong picker Đích hoặc trạng thái tắt của ⇄ (Epic 6), Tỷ giá/Số tiền đích/khác tiền tệ, "Chuyển khoản tính như Chi" (Epic 7), Mẫu (3.14).
- Không đổi `LedgerWriter`, DTO, `firestore.rules`, Functions; không lưu số dư/tổng; không thêm cờ "Danh mục phí" vào dữ liệu; không `double` trong `domain/`; không gọi Firestore từ presentation.
- Không chạy test trên `dev`/`prod`, không deploy, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Chuyển khoản có phí (UJ-3) | 2.000.000 ₫ Techcombank → MoMo, phí 3.300 ₫ Danh mục "Phí", Lưu | 2 doc trong một batch (cùng `write_id`): `transfer` (`account_id` Techcombank, `to_account_id` MoMo, không `category_id`) và `expense` id = `transferFeeId(txId)`, `fee_of` = txId, `origin` fee, `account_id` Techcombank; Số dư Techcombank −2.003.300, MoMo +2.000.000; snackbar "Đã lưu Chuyển khoản 2.000.000 ₫" | — |
| Không phí | ô phí rỗng hoặc 0 | chỉ doc `transfer`, không companion | — |
| Nguồn là Quỹ | Nguồn = Quỹ chung, phí 3.300 | phí là Chi của Quỹ, Quỹ giảm số tiền + phí | — |
| Thứ tự trường | tab Chuyển khoản | loại → số tiền → Nguồn → ⇄ → Đích → Ngày giờ → Ghi chú → Tag → Phí → Lưu (dy và Tab); không có Danh mục | — |
| ⇄ | Nguồn A, Đích B → chạm ⇄ | Nguồn B, Đích A; chú thích phí "…của B"; một bên trống cũng đổi | — |
| Picker Đích | Nguồn = A | hàng A hiện, tắt, dòng phụ + đọc "Đang là Nguồn", chạm không chọn | — |
| Chỉ một tài khoản | Hộ có một tài khoản, mở Đích | hàng tắt + "Chuyển khoản cần một Tài khoản tiền khác"; Chủ hộ có "Tạo Tài khoản tiền" → S25 → quay lại tài khoản mới vào Đích | người khác: không nút |
| Nguồn = Đích cũ | Đích B, chọn Nguồn B | Đích về trống | — |
| Danh mục phí mặc định | Hộ có "Phí" (vi) / "Fee" (en) / đã ẩn hoặc đổi tên | chọn sẵn Danh mục đó / trống → có phí thì lý do "Chọn Danh mục phí" | — |
| Lưu tắt | rỗng / `−50000` / chưa Nguồn / chưa Đích / phí `3,3,` / phí `−1000` / phí > 0 chưa Danh mục phí | lý do đúng thứ tự ở Always | nút tắt, đọc lý do |
| Đổi loại | Chi có Danh mục, tài khoản A → Chuyển khoản → Chi | Nguồn A, Danh mục trống; quay lại Chi: tài khoản A, số tiền, ngày, ghi chú giữ | — |
| Bản nháp | tab Chuyển khoản có Đích + phí, app bị dừng | mở lại đúng tab, Nguồn, Đích, phí, Danh mục phí | JSON cũ thiếu trường mới → mặc định |
| Sửa có phí | `updateTransfer`: đổi Nguồn A→C, phí 3.300→5.500 | một batch: update Chuyển khoản + update phí (`account_id` C, 5.500) | — |
| Bỏ / thêm phí khi sửa | phí sống → không phí / chưa từng có → có phí | delete phí / create phí, cùng batch | phí đã xoá mềm + phí mới → `Err(InvalidDataFailure)` |
| Xoá / khôi phục | `deleteTransfer` / `restoreTransfer` | phí xoá cùng batch / phí cùng `deletedAt` được khôi phục cùng batch | — |
| Tổng Thu/Chi | Kỳ có Thu 10.000.000, Chi 392.000, Chi −25.000, Chuyển khoản 2.000.000 + phí 3.300, Giao dịch đã xoá, Chi của tài khoản đã xoá | income 10.000.000, expense 370.300; Period card Còn lại 9.629.700 | — |
| Use case từ chối | Nguồn = Đích, amount ≤ 0, tài khoản ẩn/không có, khác tiền tệ, phí ≤ 0, phí khác tiền tệ, Danh mục phí sai loại/ẩn | — | `Err(InvalidDataFailure)`, không ghi gì |
| Người xem | Vai trò viewer | không có nút "Chuyển khoản" ở Home; Rules từ chối batch Chuyển khoản + phí | — |

</intent-contract>

## Code Map

- `lib/domain/transactions/transaction_use_cases.dart` -- `TransactionDraft` L21, `categoryKindOf` L62 (transfer → null), `normalizeTags` L69, `isPickableCategory` L81, `pickableAccount` L99, `RecordTransaction.call` L128 (khuôn kiểm + `_writer.write` L180; L132 chặn transfer — giữ, transfer đi qua use case mới), `TransactionUseCases` L201 (thêm các hàm transfer), `lastUsedAccountId` L217 (đã lấy Nguồn của Chuyển khoản, L234).
- `lib/domain/transactions/transaction.dart` -- `Transaction.transfer` L137, `Expense.feeOf`/`origin` L114–131, `validateTransaction` L194 (phí: `feeOf != null` ⇔ `origin fee`; transfer: hai phía khác nhau, amount > 0).
- `lib/domain/ledger/ledger_writer.dart` -- `LedgerOperation(primary, {companions})` L293–311, `TransactionChange.update/delete/restore`. `lib/data/firestore/ledger_writer/ledger_write_plan.dart:156-167` -- companion chỉ nhận Expense có `feeOf == primary.id` (đã đúng); L485 `deletedAt = editedAt` của batch (cơ sở cho khôi phục phí). `lib/domain/core/ids.dart:96` -- `companionId(primaryId, role)`.
- `lib/domain/ledger/ledger_rules.dart` -- `ledgerVisibility` L104 (phí của Chuyển khoản đã xoá → ẩn), `balanceContribution` L134 (transfer −from/+to; phí là Chi riêng). `lib/domain/reports/balances.dart` -- khuôn hàm thuần trên snapshot.
- `lib/domain/money/fx.dart:34` -- `convertMoney`; `money_format.dart:125` -- `parseMoneyInput`, `AmountInputError` L93, `minorDigitsOf`.
- `lib/domain/categories/category_layout.dart:209` -- `pickableCategories`; `lib/domain/period/period.dart:66,93` -- `currentPeriod`, `periodOf`; `calendar_day.dart`.
- `test/contract/ledger_writer_contract.dart:93` -- ca "writes a transfer and its fee in one batch" (khuôn dựng phí); `test/domain/transactions/transaction_use_cases_test.dart` -- khuôn `_Env` + `MemoryLedgerServer` cho test use case.
- `lib/presentation/record/record_form_screen.dart` -- `amountToneOf` L44, `transactionKindLabel` L51, `_offersCategory` L58, `_Values` L111, state L121–144, `_values`/`_dirty` L203–214, `_initialize` L217–283, `_currentDraft` L301, `_persistDraft` L324, focus listeners L168–182, `_setKind` L388, `_setAccount` L401, `_pickCategory` L408, `_pickAccount` L429, `_createAccount` L452, `_reason` L501, `_save` L512, `_saved` L562, segments L694–716, fields Column L676–804, nút Lưu L806–848, panel L850 / `AmountFormLayout` L865. Không có `FocusTraversalGroup`: thứ tự tiêu điểm = thứ tự cây.
- `lib/presentation/record/record_pickers.dart` -- `showCategoryPicker` L244, `PickerRow` L127–235 (thêm `enabled`), `showAccountPicker` L557, `AccountPickerSheet` L584–692 (hàng `account-picker-<id>` L664), `createAccountChoice` L49.
- `lib/presentation/record/record_fields.dart` -- `RecordPickerField` L64, `RecordDateTimeField` L132, `RecordTagChip` L233, `recordFieldDecoration` L50.
- `lib/domain/transactions/record_draft.dart` L11–76 -- `RecordDraft` (`==`/`hashCode`); `lib/data/device/shared_preferences_record_draft_repository.dart:17-61` -- JSON, chặn transfer ở L40; `lib/data/memory/memory_record_draft_repository.dart`.
- `lib/app/router.dart:169-182` -- `newTransactionPath`, `transactionKindOf` (transfer đang về expense).
- `lib/presentation/home/quick_record.dart` -- `QuickRecordPanel` L25 (nút L69–71, FocusNode L34), `QuickRecordButton` L82 (biểu tượng/màu L128–134); `home_body.dart:71,109-113` -- `currentPeriod`, `PeriodCard` chưa truyền income/expense; `period_card.dart:24-33,135` -- tham số, dòng phạm vi.
- `lib/presentation/accounts/account_form_screen.dart:46,518-532` -- `amountErrorMessage` + ô số tiền thường (khuôn cho ô phí).
- `lib/presentation/theme/app_colors.dart:78` -- `colors.transfer`; `lib/presentation/common/money_text.dart:32-40` -- dấu theo tone; `money_speech.dart` -- `amountSpokenLabel`.
- ARB có sẵn: `amountToneTransfer` (vi L1838), `amountSpokenTransfer` L1878, `homePeriodScopeTransfers` L807, `recordSaved*`, `recordPickAccount`, `homeQuickRecordHeading` L2273.
- DESIGN (`_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md`) L415 `collapsible-field`, L445 `swap-button`, L1125–1126, L1134 `quick-record-button`; EXPERIENCE L255–262, L332; mockup `mockups/key-record-form-transfer-mobile.html` (khung 1 và 4).
- Test UI: `test/presentation/record/record_form_screen_test.dart`, `record_pickers_test.dart`, `record_draft_test.dart`, `test/presentation/home/home_body_test.dart`, `test/presentation/layout_stress_test.dart`, `test/support/{shell_harness,ledger_seed,ledger_fixtures}.dart`; `test/data/device/shared_preferences_record_draft_repository_test.dart`.
- `test/rules/ledger.test.ts:297-310` -- bảng Vai trò (`create-transaction`, `create-income`), `transferContent` L111, `newExpense` L116.
- `integration_test/app_test.dart:792` gọi `_recordTransactions` (định nghĩa L2789) -- thêm `_recordTransfer` ngay sau; helper `_tap`, `_pumpUntilFound`, `_readLedgerDocs`, `takeScreenshot`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/transactions/transfer_use_cases.dart` (mới), `transaction_use_cases.dart` -- `TransferDraft`, `TransferFeeDraft`, `transferFeeId`, `recordTransfer`/`updateTransfer`/`deleteTransfer`/`restoreTransfer`, `defaultFeeCategoryId`; nối vào `TransactionUseCases`.
- `lib/domain/reports/income_expense_totals.dart` (mới) -- `incomeExpenseTotals`.
- `lib/domain/transactions/record_draft.dart`, `lib/data/device/shared_preferences_record_draft_repository.dart`, `lib/data/memory/memory_record_draft_repository.dart` -- trường bản nháp mới, nhận transfer.
- `lib/app/router.dart` -- map `transfer`.
- `lib/presentation/amount/amount_error_message.dart` (mới), `lib/presentation/accounts/account_form_screen.dart` -- chuyển `amountErrorMessage`.
- `lib/presentation/record/record_form_screen.dart`, `record_pickers.dart`, `record_fields.dart` (thêm `RecordSwapButton`, `RecordFeeField`) -- tab Chuyển khoản, ⇄, picker Đích có hàng tắt, ô Phí.
- `lib/presentation/home/quick_record.dart`, `home_body.dart`, `period_card.dart` -- nút "Chuyển khoản", tổng thật.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- "Nguồn", "Đích", "Chọn Nguồn", "Chọn Đích", "Đổi chiều Nguồn và Đích", "Đang là Nguồn", "Chuyển khoản cần một Tài khoản tiền khác", "Phí", "Không có phí", "Phí {amount} · {category}", "Số tiền phí", "Danh mục phí", "Ghi là khoản Chi của {account}", "Ghi là khoản Chi của Nguồn", "Chọn Danh mục phí", "Phí không được âm", "Số tiền Chuyển khoản phải lớn hơn 0", nhãn nút ghi nhanh.
- `test/domain/transactions/transfer_use_cases_test.dart` (mới) -- mọi dòng domain của ma trận trên `MemoryLedgerServer`: doc + companion cùng `write_id`, số dư sau ghi (qua `accountBalances`), Nguồn Quỹ, sửa/bỏ/thêm phí, phí đã xoá + phí mới lỗi, xoá/khôi phục, mọi dòng từ chối, `defaultFeeCategoryId`.
- `test/domain/reports/income_expense_totals_test.dart` (mới) -- dòng "Tổng Thu/Chi", ngoài Kỳ, khác tiền tệ có/không tỷ giá.
- `test/data/...record_draft_repository_test.dart` -- khứ hồi trường mới, JSON cũ, transfer đọc được.
- `test/presentation/record/*_test.dart` -- mọi dòng UI của ma trận (tab, thứ tự dy + Tab, ⇄, picker Đích tắt + đọc lý do, một tài khoản, Nguồn = Đích cũ, phí mặc định/tóm tắt/chú thích, bàn phím số đóng ở ô phí, lý do Lưu tắt, đổi loại, Lưu online/offline + doc trên server, bản nháp, expanded panel); 200% vi/en 360×800; golden light mới `record_form_transfer.png` (phí mở) và `record_to_picker.png` (Windows + Linux qua WSL `Ubuntu`); tạo lại golden đổi (record/home/shell, cả hai nền tảng).
- `test/presentation/home/home_body_test.dart` -- nút "Chuyển khoản" theo Vai trò mở S11 tab Chuyển khoản; Period card hiện tổng đúng (loại Chuyển khoản, có phí). `test/presentation/layout_stress_test.dart` -- S11 tab Chuyển khoản (phí mở) và picker Đích.
- `test/rules/ledger.test.ts` -- ca `create-transfer-with-fee`.
- `integration_test/app_test.dart` -- `_recordTransfer` sau `_recordTransactions`: nút "Chuyển khoản" ở Home → gõ số tiền bằng bàn phím số → Nguồn, Đích (thấy hàng Nguồn tắt) → ⇄ hai lần → mở Phí, gõ 3300, Danh mục phí đã là "Phí" → Lưu → snackbar → đọc doc qua REST: transfer (`account_id`, `to_account_id`, amount) và phí (id `transferFeeId`, `fee_of`, `origin`, `category_id` "Phí", `account_id` Nguồn, cùng `write_id`); ảnh `21a`…`21d`.

**Acceptance Criteria:**
- Given S11 tab Chuyển khoản, when nhập bằng chạm, Tab hoặc trình đọc màn hình, then thứ tự là số tiền → Nguồn → ⇄ → Đích → Ngày giờ → Ghi chú → Phí, không có Danh mục, ⇄ đổi chiều một chạm, và ở picker Đích tài khoản đang là Nguồn hiện nhưng tắt, đọc "Đang là Nguồn".
- Given phí 3.300 ₫ với "Danh mục phí" mặc định "Phí" và chú thích "Ghi là khoản Chi của <Nguồn>", when Lưu, then Firestore có Chuyển khoản và khoản Chi phí (`fee_of` = ID Chuyển khoản, ID UUID v5) cùng `write_id`; Số dư Nguồn giảm số tiền + phí, Đích tăng đúng số tiền, kể cả khi Nguồn là Quỹ.
- Given Chuyển khoản có phí, when `updateTransfer` hoặc `deleteTransfer` chạy, then khoản phí được sửa/xoá trong cùng batch với Chuyển khoản.
- Given Home có Thu, Chi, Chuyển khoản và phí trong Kỳ, when xem Period card, then Thu/Chi không gồm Chuyển khoản, Chi gồm phí, và thẻ ghi "Không gồm Chuyển khoản nội bộ…".
- Given Người xem, when mở Home, then không có nút "Chuyển khoản"; Rules test cho thấy batch Chuyển khoản + phí chỉ Chủ hộ và Người ghi tạo được.
- Given các lệnh ở Verification, when chạy, then đều đạt; integration test Android có bước Chuyển khoản có phí đạt trên Firebase Emulator.

## Spec Change Log

## Review Triage Log

## Design Notes

**Quyết định cho chỗ tài liệu để mở:**
- "Phí" chỉ nhận ra được bằng tên (seed không có cờ/ID cố định) → `defaultFeeCategoryId` so tên `phí`/`fee`; bị đổi tên/ẩn → trống, người dùng chọn. Không thêm cờ dữ liệu (đổi schema ngoài phạm vi).
- Sửa và xoá thuộc màn 3.11; story này giao phần "phí đi theo trong cùng batch" ở domain (use case + test trên `MemoryLedgerServer`), 3.11 nối vào UI.
- Thêm lại phí đã xoá mềm khi sửa không làm được trong một batch: Rules chỉ cho `restore` đổi trường xoá và `create` chỉ khi doc chưa có, còn ID phí cố định theo AD-7 → trả `InvalidDataFailure`; 3.11 quyết cách xử lý (ghi vào `deferred` khi review nếu cần).
- Khôi phục phí theo `deletedAt` trùng với Chuyển khoản: phí bị bỏ ở lần sửa trước (xoá sớm hơn) không sống lại.
- Phí: ghi chú rỗng, không Tag (Sổ hiện phí dưới dòng Chuyển khoản, DESIGN L1084). Đích mặc định trống (không đoán). Chip Tag giữ sau Ghi chú như Thu/Chi (EXPERIENCE "Ghi chú (+ chip Tag…)"). ⇄ không tắt trong 3.9 (trường hợp tắt là Quỹ riêng người khác, Epic 6).
- Period card nối tổng thật ngay ở 3.9 để AC "Chuyển khoản không vào tổng" thấy được trên giao diện; 3.10 dùng lại `incomeExpenseTotals`.

```dart
// Một operation = một batch: Chuyển khoản và phí không bao giờ tách nhau.
final fee = draft.fee;
final op = LedgerOperation(
  TransactionChange.create(transfer),
  companions: [
    if (fee != null) TransactionChange.create(feeExpense(transfer, fee)),
  ],
);
```

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart') <file mới chưa track>` -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt (gồm golden Windows); golden Linux tạo/kiểm trong WSL `Ubuntu` (Flutter 3.50.1) bằng `flutter test --update-goldens <file>` rồi chạy lại.
- `npm --prefix functions run lint` và `npm --prefix functions run build` -- expected: đạt.
- Emulator đang chạy sẵn (không chạy `emulators:exec`/`emulators:start`): `npm --prefix functions test` và `npm --prefix test/rules test` -- expected: fail 0 (có ca `create-transfer-with-fee`).
- Emulator đang chạy sẵn, Android emulator: `flutter test integration_test --flavor dev` -- expected: đạt, có bước Chuyển khoản có phí.

## Auto Run Result

Status: in-progress (dừng vì hết hạn mức sử dụng)

- Xong: lập spec; subagent triển khai xong toàn bộ (32 file sửa + file mới). Subagent báo: format/analyze/check_imports sạch; `flutter test` Windows 2452 đạt, 1 bỏ qua (có từ trước); golden Linux tạo trong WSL `~/om`; functions lint/build đạt; Functions test 311/311, Rules test 241/241; Android integration 45/45 (có bước Chuyển khoản có phí).
- Lệch spec do subagent chọn: thêm key `recordKindTransfer` thay `amountToneTransfer` (tiếng Anh viết hoa); bọc trường S11 trong nhóm thứ tự tiêu điểm; ca lỗi phí `3,3,` đổi thành `1-2` (VND coi `,` là dấu nghìn).
- Chưa làm: bước Verify của step-03 do chính người điều phối (đọc diff, chạy lại lệnh Verification, Matrix Test Audit), step-04 review, `/security-review`, E2E web.
