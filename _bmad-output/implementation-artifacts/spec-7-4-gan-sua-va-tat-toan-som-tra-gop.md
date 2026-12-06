---
title: 'Gắn, sửa và tất toán sớm Trả góp (Story 7.4)'
type: 'feature'
created: '2026-12-06'
status: 'done'
baseline_revision: '99a166542bb461c6840de5e4ad5a51603fd1fcc6'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: []
deferred:
  - summary: >-
      No rules test commits the full batch (unchanged expense, history entry, plan write) as editor and viewer.
    evidence: |-
      The rules tests cover the plan document alone; the full batch is covered by the web run of integration_test step 2d in epic QA.
    location: >-
      test/rules/ledger.test.ts
    severity: low
  - summary: >-
      The unchanged re-write of the expense gives a history entry with no field difference.
    evidence: |-
      The history entry attaches to the transaction_id as the story asks; how the history section shows an entry without a diff was not checked.
    location: >-
      lib/domain/installments/installment_use_cases.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** A card expense already recorded cannot get an installment plan, and a plan cannot follow the real contract when the bank changes the months or the buyer settles early.

**Approach:** S12 and S27 get "Gắn Trả góp" (n months; the paid part x/n is worked out, never typed), "Sửa" (change n) and "Tất toán sớm" (every open part moves into the next statement cycle through a new optional `settle_cycle` on the plan). The expense never changes; each write re-writes it unchanged with the plan in one batch so the edit history of the expense records the change. The JSON export carries the plans.

## Boundaries & Constraints

**Always:** Money stays integer minor units. n is 2 to 60. Paid x = parts whose cycle closed before today. Changing n restarts the schedule from the purchase cycle (`start_cycle` stays), drops an earlier settlement, and needs n above the parts already paid. Early settlement sets `settle_cycle` to the first cycle not closed yet; parts due after it count in it. Plan changes go with the expense (written again, unchanged) in one batch, so history attaches to `transaction_id` (AD-8). Plans stay in the shared book. Owner and editors only (screen and rules). Strings through ARB (`vi`, `en`).

**Never:** No hand-typed paid count. No change to the original expense. No stored derived value (x/n, remaining, due). No export-table (Excel/CSV) change; JSON only, as for card settings in 7.1.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Attach | card expense 12,000,000 on 15/3, close 20, n=6, today 25/3 | plan start 20/3, part 2,000,000; paid 1/6; Số phải trả cycle 20/3 = 2,500,000 with a 500,000 lunch | n<2, >60, cash expense, expense with a plan: refused |
| Change n | n=6 to 12, today 25/3 | part 1,000,000, paid 1/12, remaining 11,000,000 | n ≤ paid, same n, invalid: refused |
| Settle early | today 25/3, 6 parts | `settle_cycle` 20/4; cycle 20/4 due 10,000,000; done once 20/4 closes | plan done, or nothing after the next cycle: refused |
| Edit after settle | new n | `settle_cycle` cleared | — |
| Viewer | role viewer | plan shown, no buttons | — |

</intent-contract>

## Code Map

- `lib/domain/installments/installment_plan.dart` -- `settleCycle`, `withSchedule`, settle-aware `installmentPartCycle` / `installmentPartDueIn`, `installmentNextCycle`, `canSettleInstallmentEarly`
- `lib/domain/installments/installment_use_cases.dart` (new) -- `attachableExpenses`, `AttachInstallment`, `ChangeInstallmentCount`, `SettleInstallmentEarly`, `InstallmentUseCases`
- `lib/data/firestore/ledger_writer/installment_plan_dto.dart`, `ledger_write_plan.dart` -- `settle_cycle` field; `_validCompanions` allows a plan beside an expense update
- `firestore.rules`, `test/rules/ledger.test.ts` -- `settle_cycle` null or a day
- `lib/domain/import_export/ledger_json.dart` -- `installment_plans` export and read (a file without the key reads as none)
- `lib/app/providers.dart` -- `installmentUseCasesProvider`
- `lib/presentation/installments/installment_actions.dart` (new), `installment_widgets.dart`, `book/transaction_detail.dart`, `accounts/account_detail_screen.dart` -- dialogs, buttons on S12 and S27
- `lib/l10n/app_vi.arb`, `app_en.arb` -- new strings
- Tests: `test/domain/installments/`, `test/data/firestore/ledger_writer/`, `test/domain/import_export/ledger_json_test.dart`, presentation tests, rules test, `integration_test/app_test.dart` step 2d (analyze only)

## Tasks & Acceptance

**Execution:**
- [x] Domain: settle field, schedule math, use cases
- [x] Data: DTO, writer companions, rules, JSON export
- [x] UI: S12 and S27 buttons and dialogs, ARB
- [x] Tests per layer; `integration_test/` step with `takeScreenshot`

**Acceptance Criteria:**
- Given S12 of a card expense or S27 "Gắn Trả góp", when n is entered, then the app shows "đã trả x/n" from the purchase date and closed cycles, which cannot be edited
- Given "Sửa" or "Tất toán sớm", then a dialog says how the part not yet due is handled, the expense stays, and the edit history of the expense records it
- Given the export, then the JSON file holds the installment plans

## Spec Change Log

## Review Triage Log

### 2026-12-06 — Review pass
- verdicts: 30 findings — high 0, medium 4, low 6, false 5, maybe-false 0 (rest rejected as design or out of scope, listed below)
- findings:
  - `[medium]` `[patch]` Edit dialog accepts the unchanged count and ends in a failure snackbar — preview now refuses n equal to the plan's n, and the use case refuses it even after a settlement (dropped the silent undo of a settlement).
  - `[medium]` `[patch]` Two devices attaching to one expense create two live plans — plan ID is now `companionId(expense, 'installment_plan')`, so the second create is refused by the rules.
  - `[medium]` `[patch]` Plan update could repoint a plan at another expense or card — `_resolvePlanChange` refuses a changed `transactionId` or `cardAccountId`; test added.
  - `[medium]` `[patch]` JSON import did not validate a plan — `validateInstallmentPlan` now runs on read.
  - `[low]` `[patch]` No S12 test for a viewer — added.
  - `[low]` `[defer]` Full-batch rules test missing — see `deferred`.
  - `[low]` `[defer]` History entry without a field diff — see `deferred`.
  - `[low]` `[reject]` Change of n restates amounts of closed cycles (also: settle paid count jumps at the settle cycle) — the epic's assumption (schedule restarts from the purchase cycle) and the dialog says so.
  - `[low]` `[reject]` No cross-field check of `settle_cycle` against `start_cycle` / `n`, `installmentPartCycle` with a settle before the start, `installmentPartDueIn` cost for n up to 60, fixed list height, stale `today` in an open dialog, `_day` helper, thin e2e — the app writes the values; cost or cosmetic; fix larger than the defect.
  - `[false]` `[reject]` Use cases do not check the role — the screen and the rules do, as for every use case here. English ARB lacks placeholder metadata — the template is `app_vi.arb`. Re-settling a settled plan moves the cycle later — `canSettleInstallmentEarly` is false then. Null `statementDay` in the attach preview — the button shows only for attachable cards. Plan-done `Sửa` — the button is hidden.

## Design Notes

Assumption (as in the epic): early settlement puts all remaining parts into the next statement cycle, the first cycle not closed on the settle day. The unchanged re-write of the expense is how the history entry is made without a second history collection.

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `dart run tool/check_imports.dart` -- expected: success
- Tests of changed files only (`flutter test <file>`, `node --test` for rules) -- expected: pass
- Android/web automation tests -- deferred to epic QA
- Full suites -- run by the batch script after this session

## Auto Run Result

Status: done
Summary: S12 and S27 can attach a plan to a recorded card expense (n only; paid x/n is computed), change n, and settle early (new optional `settle_cycle` on `installment_plans`: parts due after it count in it). Each write also re-writes the expense unchanged in the same batch for its history entry. JSON export and read carry `installment_plans`.
Files: `lib/domain/installments/` (plan math, use cases), `lib/data/firestore/ledger_writer/` (DTO, companions, immutables), `firestore.rules`, `lib/domain/import_export/ledger_json.dart`, `lib/app/providers.dart`, `lib/presentation/installments/` (dialogs, buttons), S12 and S27 screens, ARB `vi`/`en`, tests for each layer, `integration_test/app_test.dart` step 2d (analyzed only).
Review: 4 patch groups applied (medium 4, low 1), 2 deferred, the rest rejected with reasons in the triage log. Follow-up review recommended: false.
Verification: `flutter analyze` clean; `check_imports` OK; changed-file tests pass (domain, data, JSON, S12, S27); rules `ledger.test.ts` passes on the running Emulator; automation tests deferred to epic QA; full suites run by the batch script.
Residual risks: rules and indexes need the `dev` deploy (`settle_cycle`) before the app can settle there; early settlement into the first unclosed cycle and the schedule restart on a new n are assumptions to confirm against Money Manager.
