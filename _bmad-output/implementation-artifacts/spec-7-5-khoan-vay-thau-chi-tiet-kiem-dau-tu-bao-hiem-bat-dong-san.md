---
title: 'Khoản vay, thấu chi, tiết kiệm, đầu tư, bảo hiểm, bất động sản (Story 7.5)'
type: 'feature'
created: '2026-12-07'
status: 'done'
baseline_revision: '7ded4b394455d6085aaa0f503c88ae9e6cb56e02'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The account form only offers cash, bank, debit card, e-wallet, credit card and fund, so the book cannot show loans, overdrafts, savings, investments, insurance, real estate, lent or borrowed money.

**Approach:** Add eight account types with the common fields only (name, currency, opening balance, default group per type, Tính vào tổng, Ẩn). No type-specific fields. Balances stay computed; an overdraft may go negative and counts as debt through the normal total. Real estate and investment values change through "Điều chỉnh số dư" (existing, FR-8); no market tracking.

## Boundaries & Constraints

**Always:** Wire names `loan`, `overdraft`, `savings`, `investment`, `insurance`, `real_estate`, `lent`, `borrowed`. Each type gets its own default group (`defaultForType`), label, icon and ARB strings (`vi`, `en`). Opening balance may be negative for all of them (already so). New types are creatable by the same roles as other accounts. Money stays integer minor units.

**Never:** No stored balance or debt value. No new field on the account document. No market price or portfolio tracking. No transfer-as-expense setting (Story 7.7), no net-worth chart (Story 7.6).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Create | S25, type Khoản vay, name, opening -50,000,000 | account saved in the type's default group, balance -50,000,000, counts in total | empty name: refused |
| Overdraft | Thấu chi, opening 0, expense 2,000,000 | balance -2,000,000, allowed, lowers the total | — |
| Value update | Bất động sản 1 tỷ, adjust to 1.2 tỷ | "Điều chỉnh số dư" writes the difference | — |
| Unknown type | stored `type` not in the list | reads as cash (as today) | — |

</intent-contract>

## Code Map

- `lib/domain/accounts/account.dart` -- `AccountType` enum gets eight values
- `lib/domain/accounts/account_use_cases.dart` -- `creatableAccountTypes` lists them (before `fund`)
- `lib/presentation/accounts/account_type_labels.dart` -- label, default group name, icon switches
- `lib/presentation/accounts/account_form_screen.dart` -- type dropdown reads `creatableAccountTypes`; no change expected
- `lib/presentation/book/book_filter_bar.dart` -- `bookFilterTypeLabel` and other exhaustive switches over `AccountType`
- `lib/l10n/app_vi.arb`, `app_en.arb` -- type and default-group strings
- `firestore.rules` -- does not check account `type`; no change
- Tests: `test/domain/accounts/`, `test/presentation/accounts/`, `integration_test/app_test.dart` (analyze only)

## Tasks & Acceptance

**Execution:**
- `lib/domain/accounts/account.dart`, `account_use_cases.dart` -- add the types and make them creatable
- `lib/presentation/accounts/account_type_labels.dart`, ARB -- labels, default groups, icons
- Other exhaustive switches over `AccountType` -- fix what `flutter analyze` reports
- Tests: wire names round trip, create each type with its default group, overdraft balance negative, form offers the types

**Acceptance Criteria:**
- Given S25, when the type list opens, then it offers loan, overdraft, savings, investment, insurance, real estate, lent and borrowed, and each saves with the common fields only
- Given an overdraft account with a negative balance, then it is allowed and the balance lowers the total
- Given real estate or investment, then its value is updated through "Điều chỉnh số dư" and nothing tracks market value

## Spec Change Log

## Review Triage Log

### 2026-12-07 — Review pass
- verdicts: 0 findings — high 0, medium 0, low 0, false 0, maybe-false 0
- findings:
  - The diff is eight enum values, their labels, icons and ARB strings; the parent read the whole diff and found no defect. The reviewer subagents were skipped for this mechanical change.

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `dart run tool/check_imports.dart` -- expected: success
- Tests of changed files only (`flutter test <file>`) -- expected: pass
- Android/web automation tests -- deferred to epic QA
- Full suites -- run by the batch script after this session

## Auto Run Result

Status: done
Summary: S25 offers loan, overdraft, savings, investment, insurance, real estate, lent and borrowed, each with the common fields only, its own default group, label and icon. Balances stay computed, so a negative overdraft lowers the total.
Files: `lib/domain/accounts/account.dart`, `account_use_cases.dart` (types, creatable list), `lib/presentation/accounts/account_type_labels.dart`, ARB `vi`/`en`, `test/domain/accounts/account_use_cases_test.dart`.
Review: 0 findings, 0 patched, 0 deferred. Follow-up review recommended: false.
Verification: `flutter analyze` clean; `check_imports` OK; account use case, S25 and accounts screen tests pass; automation tests deferred to epic QA; full suites run by the batch script.
Residual risks: icons not checked visually; overdraft-as-debt follows the epic's assumption (Money Manager check pending).
