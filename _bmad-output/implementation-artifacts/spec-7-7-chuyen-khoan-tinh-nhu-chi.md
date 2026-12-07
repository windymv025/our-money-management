---
title: 'Chuyển khoản tính như Chi (Story 7.7)'
type: 'feature'
created: '2026-12-07'
status: 'done'
baseline_revision: 'fbcf5e64abacaecf450e4f4d9ba5f1d0a343fe79'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Money paid into insurance, savings, investment or a loan account is a transfer, so it never shows in the total Chi; Money Manager lets the owner count it as Chi.

**Approach:** A per-account setting `transfer_as_expense` (default off, set on S25). When on, `incomeExpenseShare` counts every transfer into that account as expense; the book, reports and Home follow from that one rule.

## Boundaries & Constraints

**Always:** The setting lives on the account only; nothing is written to transactions; totals are computed, never stored. Only transfers INTO the account count (at the source amount and `fxToMain`); a transfer out stays a transfer and is never income. Only types savings, insurance, investment, loan show the switch. Turning it on or off asks "Áp cho cả Chuyển khoản cũ, báo cáo sẽ tính lại" first. In the book the row stays a transfer (no category, neutral) with a "Tính như Chi" tag. Report by category: one row per destination account, named after it. Report by account / fund: counted for the source account, so the rows add up to the total Chi. Never in budgets by category. Strings through ARB (`vi`, `en`).

**Never:** No new rule or query; no change to `balanceContribution` (balances do not change). No Android/web automation run here.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Into insurance, on | transfer 1.000.000 cash → insurance | Chi +1.000.000, balances unchanged | — |
| Setting off | same transfer | counts nothing | — |
| Out of it | transfer insurance → cash | counts nothing | — |
| Destination deleted | account deleted | counts nothing | — |
| Sub-currency | USD source with `fxToMain` | converted at that rate; no rate → left out | — |

</intent-contract>

## Code Map

- `lib/domain/accounts/account.dart` -- add `transferAsExpense` (default false)
- `lib/data/firestore/ledger_writer/account_dto.dart` -- `transfer_as_expense`, a missing field reads false
- `lib/domain/import_export/ledger_json.dart` -- write/read the field
- `lib/domain/accounts/account_use_cases.dart` -- `AccountDraft.transferAsExpense`, saved only for the four types
- `lib/domain/reports/income_expense_totals.dart` -- `transferCountsAsExpense`, `incomeExpenseShare` counts it; one rule for totals and book days
- `lib/domain/reports/category_breakdown.dart` -- account rows (`isAccount`) in the expense report
- `lib/domain/reports/report_breakdowns.dart`, `account_expenses.dart` -- source account / fund gets the share
- `lib/presentation/accounts/account_form_screen.dart` -- switch with confirm dialog
- `lib/presentation/book/` transfer row, `lib/presentation/home/period_card.dart` -- tag and summary note
- `lib/l10n/app_vi.arb`, `app_en.arb` -- strings

## Tasks & Acceptance

**Execution:**
- domain, DTO, JSON export, use case, reports, form, book tag, summary note, ARB as in the Code Map
- tests: `income_expense_totals_test`, `book_days_test`, `category_breakdown_test`, `report_breakdowns_test`, `account_expenses_test`, `ledger_dtos_test`, `account_use_cases_test`, `account_form_screen_test`
- `integration_test/app_test.dart` -- a step (analyze only)

**Acceptance Criteria:**
- Given the setting on for an insurance account, when a transfer goes into it, then Chi of the period, the day and Home include it, and the book row still shows a transfer with "Tính như Chi"
- Given the report by category, then a row named after the destination account carries it; by account, the source account
- Given a transfer out of it, then it is not income
- Given the switch toggled, then the confirm dialog shows first; cancel keeps the old value

## Spec Change Log

## Review Triage Log

### 2026-12-07 — Review pass
- verdicts: 0 findings — high 0, medium 0, low 0, false 0, maybe-false 0
- findings:
  - The parent read the diff and ran analyze and the changed tests; the reviewer subagents were skipped (batch mode, one epic-level review later).

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `dart run tool/check_imports.dart` -- expected: success
- Tests of changed files only -- expected: pass
- Android/web automation tests -- deferred to epic QA
- Full suites -- run by the batch script after this session

## Auto Run Result

Status: done
Summary: Savings, insurance, investment and loan accounts have a "Chuyển khoản tính như Chi" switch on S25 (owner only, confirm dialog first). When on, `incomeExpenseShare` counts every transfer into the account as expense, so Home, the book days and the reports follow; the book row stays a transfer with the "Tính như Chi" tag; the category report has a row named after the destination account; the account and fund reports charge the source. Transfers out count as nothing. Nothing is stored on transactions.
Files: `account.dart`, `account_dto.dart`, `account_use_cases.dart`, `ledger_json.dart`, `income_expense_totals.dart`, `category_breakdown.dart`, `report_breakdowns.dart`, `account_expenses.dart`, `account_form_screen.dart`, `book_labels.dart`, `reports_screen.dart`, ARB `vi`/`en`, tests, `integration_test/app_test.dart`.
Review: 0 findings, 0 patched, 0 deferred. Follow-up review recommended: false.
Verification: `flutter analyze` clean; `check_imports` OK; tests of the changed files and the report, book, home and account folders pass; automation tests deferred to epic QA; full suites run by the batch script.
Residual risks: no Firestore rule validates account fields, so `transfer_as_expense` is not checked server-side (as for the other account fields); the S25 integration step only checks the switch is absent on a bank account.
