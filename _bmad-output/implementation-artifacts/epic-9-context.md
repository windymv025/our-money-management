# Epic 9 Context: Chuyển cả nhà từ Money Manager sang trong một buổi tối

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

The household owner imports an Excel template file and a Money Manager export into the family's new household, so the whole family can move over in one evening without losing years of history. Re-importing never creates duplicates, a whole import can be undone once, and after importing the owner sees a checklist of what Money Manager could not export and must be set up again. The real export exists only on the dev machine (never committed); tests use a fake file in the same format.

## Stories

- Story 9.1: Bulk import from an Excel template file
- Story 9.2: Import a Money Manager export file
- Story 9.3: To-do list of things to re-enter after import
- Story 9.4: Undo one import

## Requirements & Constraints

- Import lives in Settings > Import (S35), visible to the owner only. It needs network access: the button is disabled offline with a reason, and a connection lost mid-import offers "Retry" that resumes without duplicates.
- Files are parsed on the device, never uploaded to a server. Nothing is written until the user confirms a preview showing valid row count, per-row errors with reasons, duplicate rows to be skipped, and suggested map-or-create for missing categories and accounts.
- Wrong-format files show "File không đúng định dạng <source>" with a link to the template.
- Excel template: column set matches the Story 5.1 Excel export (date-time, type, amount, currency, account, destination account, rate, destination amount, fee, category, subcategory, note, tag; no fund column), headers in the UI language, with a template version marker. The account column accepts only accounts the importer can see (including their own private fund); transfer rows ignore category.
- Money Manager format (Android 4.13.3; spec in `docs/money-manager-export-format.md`): one 12-column sheet read by position; detect by header row, not by the sheet dimension cell (real files misreport it). Amounts are read as decimals, never `double`; `occurred_on` is the local date in the file (23:58 and 00:05 land on their own days). Amounts are all positive, type gives direction. No fee, negative, or installment columns.
- Mapping: Expense/Income become expense/income on the column-B account; category key is (type, category, subcategory) since a name can be both income and expense. Description is appended to the note on a new line when non-empty. Each `Transfer-Out` becomes one internal transfer to the account named in the category column (no category). Category `Modified Bal.` becomes an adjustment (income = up, expense = down). Non-main-currency accounts store the account-currency amount with a rate derived as a decimal string via `domain/money/`; cross-currency transfers derive the receiving amount from that rate and are flagged "needs review". Old installment spending imports as ordinary expenses.
- Preview lets the owner, per account, merge into an existing account or create one (type including shared fund, group, currency, include-in-total); currency is suggested but the user is asked when the two amount columns differ while the currency is the main currency (unit-based assets). Computed balance per account is shown; the owner may enter the balance seen in Money Manager so opening balance = entered minus computed (blank = 0). Categories are only those used by at least one transaction; imported categories carry no icon; user-defined income categories import as income.
- Success: every well-formed row is read and each account balance matches Money Manager (manual check on the real file, result recorded in the spec).
- Never log file contents; the real file never runs in CI.

## Technical Decisions

- Row IDs are UUID v5 from (household id, source, row fingerprint), create-only, so re-import or resume does not duplicate. For Money Manager the fingerprint is all columns plus the row's order within a group of identical rows, so identical real rows are not merged yet re-import yields the same IDs.
- Every record of an import carries `import_batch_id`; transaction `origin` is `import` (kind stays income/expense/transfer only).
- Writes go through `LedgerWriter`, batched per the AD-20 limits and the Rules lookup limit; progress bar ("Đang nhập 1.204 / 3.500 dòng") with notifications at 25% milestones.
- Money is a signed integer in minor units plus ISO 4217 code; FX rates are decimal strings converted only by `domain/money/`. Group by `occurred_on`.
- Spreadsheet library choice is open: Story 9.1 picks the Excel read/write library and records the reason. Spreadsheet serial dates must be read without `double`.
- Layering: code lives in the `import_export` feature across layers; domain is pure Dart and returns `Result`; only `data/` and `services/impl/` import SDKs. UI strings via ARB (vi, en).
- Undo (9.4) soft-deletes all records with the batch id via `LedgerWriter`, needs network, and proposes deleting newly created categories/accounts left with no transactions. After undo, re-importing the same file must recreate rows (restore the earlier tombstones or rewrite per the AD-12 write protocol), not treat them as duplicates.
- Tests: use `test/fixtures/money_manager/money_manager_export_sample.xlsx`; integration/automation on the Emulator only.

## UX & Interaction Patterns

- S35 hosts source choice ("Excel theo mẫu", "Money Manager"), preview, progress, an end screen, and the list of past imports with "Hoàn tác" (confirm dialog states how many transactions will be deleted).
- The end screen (9.3) lists items to redo, each linking to its screen: card settings, include-in-total and transfer-counts-as-expense (S25), running installments (S27 > attach installment, x/n precomputed), recurring (S32), templates (S31). Items for features not built yet (budgets, day notes, photos) are plain text, linked later. Items auto-tick when the target screen is saved.

## Cross-Story Dependencies

- 9.2 reuses 9.1's write engine, preview and S35 shell; 9.3 and 9.4 build on both.
- 9.1's template columns depend on the Story 5.1 Excel export.
- 9.3's links depend on screens from earlier epics (S25, S27, S31, S32); its end-to-end test covers the whole UJ-1 journey including inviting a writer, which relies on household/invitation work from earlier epics.
- The trial household from the tier-2 milestone is deleted by Epic 5 (P6); import targets the new family household.
