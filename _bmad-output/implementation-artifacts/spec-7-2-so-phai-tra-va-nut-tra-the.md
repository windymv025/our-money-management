---
title: 'Số phải trả và nút Trả thẻ (Story 7.2)'
type: 'feature'
created: '2026-12-06'
status: 'done'
baseline_revision: '802d0e3339f079a495aac15868dfec0d713ec9e0'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** A credit card shows its Dư nợ, but not how much to pay for the last closed statement, and paying the card is a manual transfer.

**Approach:** A pure `domain/` function computes the **Số phải trả** of the last closed statement cycle (never stored). S27 shows it under Dư nợ with an explanation, and a button "Trả <amount> từ <paying account>" opens S11 as a transfer from the paying account to the card with the amount prefilled and editable.

## Boundaries & Constraints

**Always:** Money stays integer minor units. Cycle = (previous closing date, closing date]; the last closed cycle is the one whose closing date is before today (day 29–31 uses `statementDateIn`). Due date = first due day after the closing date. Spend = expenses on the card by `occurred_on` in the cycle, via `balanceContribution` (so deleted data is ignored). Paid = transfers into the card dated after the closing date. Amount due = spend − paid, never below 0 and never above Dư nợ. Part payments, early payments and several payments are plain transfers; each lowers Dư nợ and Số phải trả. The pay button shows only to a member who may record transfers and when the card has a live paying account. Strings only through ARB (`vi`, `en`).

**Never:** No installments (7.3+). No stored derived value. No new write path: payment is the normal S11 transfer. No Firestore rule change.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Closed cycle | close day 20, today 2027-03-25, spend in 21/2–20/3 = 2,500,000 | cycle 2027-02-21..2027-03-20, due 2027-04-05 (due day 5), due 2,500,000 | — |
| Before close | today 2027-03-20 | last closed cycle ends 2027-02-20 | — |
| Part paid | transfer 1,000,000 on 2027-03-22 | due 1,500,000 | — |
| Overpaid | paid above spend | due 0 | — |
| Short month | close day 31, today 2027-03-05 | cycle ends 2027-02-28 | — |
| Missing days | statementDay or dueDay null | no statement (null) | — |
| Pay button | due 2,500,000 | S11 transfer, from = paying account, to = card, amount 2,500,000 | — |
| Due 0 | due 0 | Pay button hidden, text says nothing is due | — |

</intent-contract>

## Code Map

- `lib/domain/accounts/credit_card.dart` -- has `statementDateIn`, `creditCardDebt`; add `CreditCardStatement` and `creditCardStatement(card, snapshot, today)`
- `lib/domain/reports/balances.dart` / `lib/domain/ledger/ledger_rules.dart` -- `balanceContribution` is the only visibility rule
- `lib/presentation/accounts/account_detail_screen.dart` -- `_AccountHeader` (~l.532) shows `_CreditCardDebt`; add `_CreditCardDue` right below it
- `lib/app/router.dart` -- `AppRoutes.newTransaction`; add query params `from`, `to`, `amount` (+ router builder)
- `lib/presentation/record/open_record_form.dart` -- `openRecordForm` and `RecordFormPanel` pass the prefill through
- `lib/presentation/record/record_form_screen.dart` -- `_initialize` (~l.401): new `_initializeFromPrefill` beside `_initializeFromTemplate`
- `lib/l10n/app_vi.arb`, `app_en.arb` -- new strings (`flutter pub get` regenerates)
- Tests: `test/domain/accounts/credit_card_test.dart`, `test/presentation/accounts/account_detail_screen_test.dart`, `test/presentation/record/record_form_screen_test.dart`, `test/app/router_test.dart` if present; `integration_test/` step (analyze only)

## Tasks & Acceptance

**Execution:**
- `credit_card.dart` -- statement function -- cycle, spend, paid, due, due date
- ARB + `account_detail_screen.dart` -- due block with explanation (cycle, spend, due date) and pay button -- S27 order Dư nợ → Số phải trả → Thẻ block
- router + `open_record_form.dart` + `record_form_screen.dart` -- transfer prefill -- opens S11 ready, amount editable
- Tests per Code Map, including the matrix rows; `integration_test/` step with `takeScreenshot`

**Acceptance Criteria:**
- Given a card with a closed cycle, when S27 opens, then Số phải trả and its explanation show right under Dư nợ
- Given Số phải trả above 0, when "Trả … từ …" is tapped, then S11 opens as a transfer paying account → card with the amount filled and editable
- Given a payment is saved, then Dư nợ and Số phải trả are both lower by it

## Spec Change Log

## Review Triage Log

## Design Notes

Assumption (Money Manager parity point to confirm by the product owner): a payment dated within the cycle is not counted against that cycle's statement; only payments after the closing date are.

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `dart run tool/check_imports.dart` -- expected: success
- `flutter test` on the changed test files only -- expected: pass
- Android/web automation tests -- deferred to epic QA
- Full suites -- run by the batch script after this session

## Auto Run Result

Status: done
Batch mode: per-story review skipped (the epic review runs once). Implemented the statement function `creditCardStatement` (cycle, spend, paid, due date, amount due), the Số phải trả block and "Trả … từ …" button on S27, and a transfer prefill for S11 (`from`, `to`, `amount` query parameters). Verified: `flutter analyze` clean, `check_imports` OK, tests of changed files pass (credit_card, account_detail_screen, record). Automation tests deferred to epic QA (new steps 27c/27d in `integration_test/app_test.dart`, analyzed only). Residual risk: a payment dated inside the cycle is not counted as paid against that statement (assumption to confirm against Money Manager).
