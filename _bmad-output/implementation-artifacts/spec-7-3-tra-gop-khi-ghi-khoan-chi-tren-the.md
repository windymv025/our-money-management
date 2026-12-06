---
title: 'Trả góp khi ghi khoản Chi trên thẻ (Story 7.3)'
type: 'feature'
created: '2026-12-06'
status: 'done'
baseline_revision: 'd4761121ed3cfd5ebd07512c3ed9919b89191d23'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** A purchase on a credit card paid in n months counts in full as spend of one statement cycle, so Số phải trả is far above what the bank asks that month.

**Approach:** S11 (expense on a credit card) gets a collapsed "Trả góp" field (n months). Saving writes the full expense plus one `installment_plans` record in the same batch. Pure `domain/` functions turn plans into Số phải trả (plan expenses leave the cycle spend; the part due in the cycle joins it) and into "paid x/n"; S12 and S27 show them.

## Boundaries & Constraints

**Always:** Money stays integer minor units. Plan = `id` (UUID v7), `transaction_id`, `card_account_id`, `n` (2 to 60), `start_cycle` (closing date `YYYY-MM-DD` of the cycle holding the purchase date), `part_amount` (total ~/ n), `deleted_at`. First part = total − part × (n−1) (remainder goes to the first part); part k (0-based) is due in the cycle closing k months after `start_cycle` (`statementDateIn`). Paid x = parts whose cycle closed before today (max n); remaining = total − parts paid. Plan, expense and its edit history share one batch (AD-8); no transaction per part. Plan only for an expense with amount > 0 on a card in the shared book. Ledger rules: plan is a shared-book document, same write protocol as templates. A plan whose expense is deleted or hidden counts for nothing. Strings through ARB (`vi`, `en`).

**Never:** No attach/edit/early settlement of an existing expense (7.4). No export change (7.4). No stored derived value (x/n, remaining, due).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Canonical | close day 20; 15/3 fridge 12,000,000 n=6 + 500,000 dinner; today 25/3 | cycle 20/3 due = 2,500,000; paid 1/6, remaining 10,000,000; debt 12,500,000 | — |
| After payment | + transfer 2,500,000 on 22/3 | due 0; debt 10,000,000 | — |
| Remainder | 10,000,000, n=3 | parts 3,333,334 / 3,333,333 / 3,333,333 | — |
| Next cycle | today 25/4 | cycle 20/4 due 2,000,000 (part 2) | — |
| Done | all n parts closed | no part due, 6/6 paid, remaining 0 | — |
| Purchase after close | bought 21/3, close 20 | start_cycle 20/4 | — |
| Non-card account | account is not a card | no Trả góp field | — |
| Preview | n=6, amount 12,000,000 | "6 × 2,000,000" shown before save | n<2 or >60: field invalid, save blocked |

</intent-contract>

## Code Map

- `lib/domain/accounts/credit_card.dart` -- `creditCardStatement` (7.2): excludes plan expenses from spend, adds part due; add `InstallmentPlan` math
- `lib/domain/installments/installment_plan.dart` (new) -- entity, `splitInstallments`, `installmentStartCycle`, `installmentProgress`, `installmentPartDueIn`
- `lib/domain/ledger/ledger_rules.dart` -- `LedgerSnapshot.installmentPlans` / `installmentPlan(id)` / `planOfTransaction`
- `lib/domain/ledger/ledger_store.dart`, `ledger_writer.dart` -- channel `sharedInstallmentPlans`, `InstallmentPlanChange`, overlay (mirror templates)
- `lib/data/firestore/ledger_writer/` -- `installment_plan_dto.dart` (new), `ledger_write_plan.dart`, `ledger_fields`/collection constant; `outbox/outbox_entry.dart`; `sync/ledger_feed.dart`
- `lib/data/memory/memory_ledger_*.dart` -- in-memory mirror
- `firestore.rules`, `test/rules/` -- `installment_plans` rules + tests
- `lib/domain/transactions/transaction_use_cases.dart` -- `recordTransaction` takes optional installment count
- `lib/presentation/record/record_form_screen.dart` -- collapsible "Trả góp" field; `account_detail_screen.dart` (S27 list), transaction detail (S12 block)
- Pattern: Story 3.14 templates across all layers; tests under `test/domain/installments/`, `test/data/firestore/ledger_writer/`, presentation tests, `integration_test/` step (analyze only)

## Tasks & Acceptance

**Execution:**
- Domain plan, math and statement change -- pure, tested with the matrix
- Ledger store, writer, Firestore DTO/plan/feed/outbox, memory adapter, rules + rules test -- plan is a first-class synced document
- Record use case + form field -- plan written with the expense in one batch
- S12 block, S27 "Trả góp đang chạy", ARB -- display only
- Tests per layer; `integration_test/` step with `takeScreenshot`

**Acceptance Criteria:**
- Given S11 expense on a card, when "Trả góp" is opened and n typed, then the per-part amount shows before saving; a non-card account has no field
- Given save, then one expense for the full amount and one plan are written in one batch, no per-part transaction
- Given the canonical example, then Số phải trả, Dư nợ, x/n and remaining match the matrix
- Given S12 of such an expense and S27, then the Trả góp block and list show "đã trả x/n · Còn lại X trên Y"

## Spec Change Log

## Review Triage Log

## Design Notes

Assumption (to confirm against Money Manager): the part due in a cycle counts in that cycle's Số phải trả even when the purchase date is in the same cycle.

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `dart run tool/check_imports.dart` -- expected: success
- Tests of changed files only (`flutter test <file>`, `node --test` for rules) -- expected: pass
- Android/web automation tests -- deferred to epic QA
- Full suites -- run by the batch script after this session

## Auto Run Result

Status: done
Batch mode: per-story review skipped (the epic review runs once). Added the `installment_plans` document in every layer (domain `lib/domain/installments/`, store, writer `InstallmentPlanChange`, Firestore DTO / write plan / feed / outbox, memory adapter, `firestore.rules` + rules tests), `creditCardStatement` now drops plan expenses from cycle spend and adds the part due, `RecordTransaction` writes expense and plan in one batch, S11 collapsible "Trả góp" field with preview, S12 Trả góp block, S27 "Trả góp đang chạy" list, ARB `vi`/`en`.
Verified: `flutter analyze` clean, `check_imports` OK, tests of changed domain/data/presentation files pass, rules `ledger.test.ts` passes on the running Emulator. Automation tests deferred to epic QA (steps 27e/27f in `integration_test/app_test.dart`, analyzed only).
Residual risks: Rules need a deploy to `dev` before the app can write plans there (the batch script deploys after merge); a part counting in its own cycle even when bought in the same cycle is an assumption to confirm against Money Manager; a plan whose card differs from the expense's account counts for nothing (unreachable by normal writes).
