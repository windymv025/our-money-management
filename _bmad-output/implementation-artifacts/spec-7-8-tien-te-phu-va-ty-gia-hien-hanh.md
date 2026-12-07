---
title: 'Tiền tệ phụ và tỷ giá hiện hành (Story 7.8)'
type: 'feature'
created: '2026-12-07'
status: 'done'
baseline_revision: '2e01c23a00085f78274f355db9be30dcc95046e2'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The household has one main currency only, so the owner cannot keep a dollar account or a travel wallet.

**Approach:** The owner adds secondary currencies in S23 with a current rate (`currencies/{code}.fx_to_main`, a decimal string); a new money account (S25) may use one, and its opening balance converts at the rate of that moment, kept on the account as `initial_fx_to_main`.

## Boundaries & Constraints

**Always:** Rates are decimal strings, never `double`; only the owner writes them, and only when they press "Lưu" in the dialog (add, edit one, "Cập nhật mọi tỷ giá"). A rate applies to new accounts and transactions; stored ones keep their own rate. The main currency is read only in S23. Decimals follow the currency (VND 0, USD/EUR 2). A new account may use a secondary currency only with a rate; the currency never changes afterwards. Debit cards take their linked account's currency and funds stay in the main currency. Strings through ARB (`vi`, `en`).

**Never:** No automatic rate source: an automatic suggestion is left out (the spine leaves the source open), so rates are typed by hand. No deleting a currency. No change to transactions, `balanceContribution` or Epic 7.9 entry screens. No Android/web automation run here.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Add USD | owner types `25000,50` and "Lưu" | `currencies/USD.fx_to_main = "25000.5"` | invalid or 0: error under the field, nothing written |
| Not the owner | editor or viewer | rates shown, no buttons, rows not tappable | rules refuse writes |
| New USD account | balance 10,50, rate 25000 | `currency USD`, `initial_balance 1050`, `initial_fx_to_main "25000"`, helper "≈ 262.500 ₫" | no rate: `InvalidDataFailure` |
| Net worth | USD opening balance | converted at `initial_fx_to_main`; left out without it | — |

</intent-contract>

## Code Map

- `lib/domain/money/currency_rates.dart` -- `normalizeRateInput`, `addableCurrencies`, `CurrencyRatesRepository` port, `UnavailableCurrencyRates`
- `lib/data/firestore/firestore_currency_rates_repository.dart` -- `currencies/{code}` read, batch save
- `lib/app/providers.dart`, `bootstrap.dart` -- `currencyRatesRepositoryProvider`, `currencyRatesProvider`
- `firestore.rules`, `test/rules/firestore.test.ts` -- `currencies/{code}` rules and tests
- `lib/domain/accounts/account.dart`, `account_use_cases.dart`, `account_dto.dart`, `ledger_json.dart` -- `initialFxToMain`, `AccountDraft.currency`, `rates`
- `lib/domain/reports/net_worth.dart` -- opening balance in another currency
- `lib/presentation/household/currency_rates_section.dart`, `household_settings_screen.dart` -- "Tiền tệ phụ" in S23
- `lib/presentation/accounts/account_form_screen.dart` -- currency chooser and "≈ X ₫" helper
- `lib/l10n/app_vi.arb`, `app_en.arb` -- strings

## Tasks & Acceptance

**Execution:**
- all files in the Code Map
- tests: `currency_rates_test`, `account_use_cases_test`, `ledger_dtos_test`, `ledger_json_test`, `net_worth_test`, `currency_rates_section_test`, `account_form_screen_test`, rules tests
- `integration_test/app_test.dart` -- S23 step: add USD with a rate (analyze only)

**Acceptance Criteria:**
- Given S23 as owner, when a currency and rate are added or all rates updated and saved, then the rate is stored as a decimal string at `currencies/{code}`; cancelling writes nothing
- Given a household with transactions, when the owner views the main currency in S23, then it is read only
- Given S25, when a new account uses a secondary currency, then it stores the rate of that moment and shows "≈ X ₫"; decimals follow the currency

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
- Rules test of `firestore.test.ts` -- expected: pass
- Android/web automation tests -- deferred to epic QA
- Full suites -- run by the batch script after this session

## Auto Run Result

Status: done
Summary: S23 has "Tiền tệ phụ": the main currency read only, each secondary currency with its rate, and for the owner "Thêm Tiền tệ phụ", tapping a row to edit one rate and "Cập nhật mọi tỷ giá"; a rate is written only on "Lưu", as a decimal string at `currencies/{code}`. S25 lets a new account use a secondary currency with a rate; it keeps `initial_fx_to_main`, shows "≈ X ₫" under the opening balance, and net worth converts the opening balance with it.
Files: `currency_rates.dart`, `firestore_currency_rates_repository.dart`, `currency_rates_section.dart`, `household_settings_screen.dart`, `account_form_screen.dart`, `account.dart`, `account_use_cases.dart`, `account_dto.dart`, `ledger_json.dart`, `net_worth.dart`, `providers.dart`, `bootstrap.dart`, `firestore.rules`, ARB `vi`/`en`, tests, `integration_test/app_test.dart`.
Review: 0 findings, 0 patched, 0 deferred. Follow-up review recommended: false.
Verification: `flutter analyze` clean; `check_imports` OK; changed tests and the household and account folders pass; rules test file passes (219); automation tests deferred to epic QA; full suites run by the batch script.
Residual risks: no automatic rate suggestion (source undecided in the spine); the rules refuse the main currency by reading `settings/currency` once per write; `AccountDraft.currency` for a private fund or debit card is ignored by design; the `FirestoreCurrencyRatesRepository` batch write is covered by rules tests and the epic QA step, not by a unit test.
