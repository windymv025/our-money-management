---
title: 'Ghi bằng Tiền tệ phụ và Chuyển khoản khác tiền tệ (Story 7.9)'
type: 'feature'
created: '2026-12-07'
status: 'done'
baseline_revision: 'fe6c6ae65888df829b1a52160f306f5840b89a52'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Story 7.8 lets accounts use a secondary currency, but S11 cannot record a dollar expense with a rate, and a transfer between a VND and a USD account is refused ("same currency only").

**Approach:** S11 Thu/Chi on a secondary-currency account stores `fx_to_main` (current rate prefilled, editable, "≈ X ₫" hint). A transfer across currencies has source amount, rate and destination amount; editing the rate or the destination recomputes the other with a "đã tính lại" label, and stores `to_amount`, `fx_to_main`, `to_fx_to_main`. Totals already convert at each transaction's stored rate through `convertMoney` (reports exist; only verify).

## Boundaries & Constraints

**Always:** Rates are decimal strings, never `double`; conversion only through `convertMoney` (half-even). The amount of Thu/Chi stays in the account's currency. The fee is in the source currency. A draft without `mainCurrency` behaves as before (no rate, same currency only). Strings through ARB (`vi`, `en`). Domain stays pure Dart.

**Never:** No change to `balanceContribution` or the report functions (they already read `fxToMain`/`toAmount`/`toFxToMain`). A transfer to another member's private fund stays same-currency only. The rate fields are not kept in the autosaved draft. No Android/web automation run.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| USD expense | account USD, main VND, 10,50, rate left as current `25000` | stores `fx_to_main "25000"`, hint "≈ 262.500 ₫" | rate invalid or 0: save off with a reason |
| Own-currency account | account in main currency | no rate field, `fx_to_main` null | — |
| VND → USD transfer | 2.500.000 ₫, rate 25000 (current) | dest 100,00 USD; `to_amount 10000`, `to_fx_to_main "25000"`, `fx_to_main` null | — |
| Edit dest amount | dest 98,00 USD | rate recomputed (≈ 25510,2041…), label "đã tính lại" | dest 0: save off |
| USD → VND | 100 USD, rate 25000 | dest 2.500.000 ₫; `fx_to_main "25000"`, `to_fx_to_main "1"` | — |
| USD → EUR | both secondary | rates from the current rates of both | a current rate missing: `InvalidDataFailure` |
| To a member's private fund in another currency | — | refused as before | `recordTransferSameCurrency` |

</intent-contract>

## Code Map

- `lib/domain/money/cross_currency.dart` -- new: `derivedPairRate`, `pairRateFromCurrent`, `transferRatesOf`
- `lib/domain/transactions/transaction_use_cases.dart` -- `TransactionDraft.mainCurrency/rates/fxToMain`, record and update store the rate
- `lib/domain/transactions/transfer_use_cases.dart` -- `TransferDraft.toAmount/mainCurrency/rates/fxToMain`, `_checkDraft`, `UpdateTransfer`, fee rate
- `lib/domain/transactions/transaction.dart` -- `validateTransaction` (already accepts the fields)
- `lib/presentation/record/record_form_screen.dart`, `record_fields.dart` -- rate field, "≈ X ₫", cross-currency fields
- `lib/l10n/app_vi.arb`, `app_en.arb` -- strings
- `lib/domain/reports/*` -- already convert at stored rates (read only)

## Tasks & Acceptance

**Execution:**
- `lib/domain/money/cross_currency.dart` + `test/domain/money/cross_currency_test.dart`
- `transaction_use_cases.dart`, `transfer_use_cases.dart` + their tests
- `record_form_screen.dart`, `record_fields.dart`, ARB + widget tests in `test/presentation/record/`
- `integration_test/app_test.dart` -- no new step: the epic QA step covers S11 with a USD account

**Acceptance Criteria:**
- Given S11 Thu/Chi on a secondary-currency account, when the amount is typed, then a collapsed "Tỷ giá" field holds the current rate, can be edited for this transaction, "≈ X ₫" shows, and `fx_to_main` is stored
- Given a transfer between two accounts of different currencies, when entered, then source amount, rate and destination amount show; editing the rate or the destination recomputes the other with "đã tính lại"; `to_amount` and `to_fx_to_main` are stored; the fee is in the source currency
- Given any total, when computed, then each transaction converts at its own stored rate through `convertMoney`

## Spec Change Log

## Review Triage Log

### 2026-12-07 — Review pass
- verdicts: 0 findings — high 0, medium 0, low 0, false 0, maybe-false 0
- findings:
  - The parent read the diff and ran analyze and the changed tests; the reviewer subagents were skipped (batch mode, one epic-level review later).

## Design Notes

Stored rates of a transfer: if the destination is the main currency, `to_fx_to_main = "1"` and `fx_to_main` = destination per source; if the source is the main currency, `fx_to_main` is null and `to_fx_to_main` = source per destination; otherwise both come from the current rates. The source→destination rate is derived for display only.

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `dart run tool/check_imports.dart` -- expected: success
- Tests of changed files only -- expected: pass
- Android/web automation tests -- deferred to epic QA
- Full suites -- run by the batch script after this session

## Auto Run Result

Status: done
Summary: S11 Thu/Chi on a secondary-currency account has a collapsed "Tỷ giá" field (current rate prefilled, editable for the transaction, "≈ X ₫" under the amount) and stores `fx_to_main`. A transfer between accounts of two currencies shows the rate and the destination amount; editing one recalculates the other with a text label "Đã tính lại"; it stores `to_amount`, `fx_to_main`, `to_fx_to_main` (fee in the source currency, at the source rate). Reports already convert at stored rates through `convertMoney`.
Files: `cross_currency.dart` (new), `transaction_use_cases.dart`, `transfer_use_cases.dart`, `record_form_screen.dart`, `record_fields.dart`, ARB `vi`/`en`, tests (`cross_currency_test`, use case tests, `record_cross_currency_test`, `record_transfer_test`).
Review: 0 findings, 0 patched, 0 deferred. Follow-up review recommended: false.
Verification: `flutter analyze` clean; `check_imports` OK; format clean; tests of `test/domain/money`, `test/domain/transactions`, `test/presentation/record`, `test/presentation/templates` pass; automation tests deferred to epic QA; full suites run by the batch script.
Residual risks: the rate fields are not kept in the autosaved draft; the rate is typed as a plain decimal ("25000.5", "," also accepted), so a thousands separator would be read as a decimal mark; no integration_test step was added (epic QA).
