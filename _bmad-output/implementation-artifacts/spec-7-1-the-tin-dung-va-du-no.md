---
title: 'Thẻ tín dụng và Dư nợ (Story 7.1)'
type: 'feature'
created: '2026-12-06'
status: 'done'
baseline_revision: '8439bc39b2eb5a8562a2288925f3b5b1170b7988'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The household cannot record a credit card: no account type, no paying account, statement day or due day, and no view of how much the card owes.

**Approach:** Add account type `credit_card` with `paying_account_id`, `statement_day`, `due_day` (all stored on the account, no derived value). Card spend is an ordinary expense, so the balance (already computed) goes negative. The card's detail screen (S26 variant, S27) leads with **Dư nợ** = balance sign-flipped, unsigned and neutral, with an explanation, then a read-only Thẻ block, then the card's transactions. Amount due, Trả button and installments are Stories 7.2+ and are out of scope.

## Boundaries & Constraints

**Always:** Money stays integer minor units; Dư nợ is computed from `accountBalances`, never stored. Day 29–31 in a month that lacks it resolves to the month's last day (pure `domain/` function, used later by 7.2). Only the owner creates or edits a shared credit card (same rule as other accounts). A credit card is shared, never private; it has the household main currency. The card counts in the total (`includeInTotal` editable, default on). The S24 list keeps showing the signed (negative) balance. UI strings only through ARB (`vi`, `en`). Icons `Symbols.*_rounded`. Export JSON carries the three new fields and imports them back.

**Never:** No amount due, pay button, installments, statement-cycle logic or net-worth work (7.2–7.6). No Firestore rule change is needed (account documents have no field whitelist). No change to a debit card's behavior. No stored derived values. No generated files committed.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Create card | type credit card, name, paying account (shared bank/cash/e-wallet, same currency, live), statement day 20, due day 5 | Account saved with the three fields, shared, main currency | No error |
| Missing field | no paying account, or day outside 1–31 | Nothing written | `InvalidDataFailure` |
| Paying account gone / other currency / private | id not usable | Nothing written | `NotFoundFailure` for unknown id, else `InvalidDataFailure` |
| Day in short month | day 31, Feb 2027 | 28 | — |
| Dư nợ | card expenses 3,000,000 + 500,000, nothing paid | Dư nợ 3,500,000 (unsigned); S24 shows −3,500,000 | — |
| Card with credit balance | balance +200,000 (overpaid) | Dư nợ 0, explanation says no debt | — |
| Edit | change paying account or days | Updated; type stays fixed | — |

</intent-contract>

## Code Map

- `lib/domain/accounts/account.dart` -- add `AccountType.creditCard('credit_card')`; add `payingAccountId`, `statementDay`, `dueDay` to `Account` (nullable)
- `lib/data/firestore/ledger_writer/account_dto.dart` -- fields `paying_account_id`, `statement_day`, `due_day` in `AccountFields.all`, ctor, `fromAccount`, `fromMap` (optional), `toMap`, `toAccount`
- `lib/domain/accounts/account_use_cases.dart` -- `creatableAccountTypes` (+creditCard), `AccountDraft` (+3 fields), `SaveAccount` validation (isCredit branch beside `isCard`)
- `lib/domain/accounts/account_layout.dart` -- `linkableBankAccounts` neighbour: add `payingAccountCandidates`; `_totalInMainCurrency` needs no change (credit card counts)
- `lib/domain/accounts/credit_card.dart` (new) -- `statementDateIn(year, month, day)`, `creditCardDebt(Money balance)`
- `lib/domain/import_export/ledger_json.dart` -- account export (~l.256) and import (~l.450) of the 3 fields; `_accountType` must accept the new type
- `lib/presentation/accounts/account_type_labels.dart` -- label, default group name, icon for creditCard
- `lib/presentation/accounts/account_form_screen.dart` -- type-specific fields (paying account dropdown, two day dropdowns 1–31); debit-card branches at ~l.198, 291, 530, 700 show the pattern
- `lib/presentation/accounts/account_detail_screen.dart` -- credit-card header block (Dư nợ, explanation, Thẻ block) under `_AccountHeader`; hide Adjust button only for debit card (unchanged)
- `lib/presentation/accounts/account_card.dart` -- type line for credit card
- `lib/l10n/app_vi.arb`, `app_en.arb` -- new strings (`flutter pub get` regenerates `lib/l10n/gen/`)
- Tests: `test/domain/accounts/credit_card_test.dart` (new), `account_use_cases_test.dart`, `test/data/firestore/ledger_writer/ledger_dtos_test.dart`, `test/domain/import_export/ledger_json_test.dart`, `test/presentation/accounts/account_form_screen_test.dart`, `account_detail_screen_test.dart`; `integration_test/` journey updated or added (analyze only)

## Tasks & Acceptance

**Execution:**
- `lib/domain/accounts/credit_card.dart` -- pure helpers -- day clamp and Dư nợ
- `account.dart`, `account_dto.dart`, `ledger_json.dart` -- new type and fields, round trip -- storage and export
- `account_use_cases.dart` + `account_layout.dart` -- validation and candidates -- InvalidData/NotFound per matrix
- ARB + labels + form + card + detail screens -- UI per S25/S27 order -- Dư nợ neutral, explanation line
- Tests listed in Code Map -- unit tests for matrix rows, DTO and JSON round trip, widget tests for the form and detail; update Windows goldens only for changed screens that have goldens
- `integration_test/` -- add steps (create card, record expense, see Dư nợ) with `takeScreenshot`; check with `flutter analyze` only

**Acceptance Criteria:**
- Given the account form, when the owner picks credit card, then paying account, statement day and due day fields show and Save stores them
- Given a card with an expense, when S27 opens, then Dư nợ equals the sign-flipped balance, unsigned, neutral color, with an explanation, above the Thẻ block, above the transactions
- Given the accounts list, when a card owes money, then its balance shows negative
- Given an export, when imported again, then the card settings are intact

## Spec Change Log

## Review Triage Log

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `dart run tool/check_imports.dart` -- expected: success
- `flutter test` on the changed test files only -- expected: pass
- Android/web automation tests -- deferred to epic QA
- Full suites -- run by the batch script after this session

## Auto Run Result

Status: done
Batch mode: per-story review skipped (the epic review runs once). Verified: `flutter analyze` clean, `check_imports` OK, tests of changed files pass (354). Automation tests deferred to epic QA. Note: the `_creditCard` integration step picks the statement day by tapping "2" in a dropdown; may be fragile on an emulator.
