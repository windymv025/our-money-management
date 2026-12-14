---
title: 'Story 21.8: Đánh dấu đã ăn, đổi lượng và thêm món'
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: '2b1d87a2110bb095afea1a03fc58150d380c83c3'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The Today tab (S61) is read only: nobody can mark a dish eaten or skipped, change a quantity, or add a dish outside the plan, so the actual kcal never follow what the family ate.

**Approach:** Meal use cases over `NutritionWriter` (status cycle, edit, delete with undo, add unplanned, add to plan in one batch, copy a day), a pure edit-right rule, and the UI: tappable status icon, item sheet S62, add sheet S63 with a food picker.

## Boundaries & Constraints

**Always:** Epics.md Story 21.8 is the contract (FR-75, UX-DR515, UX-DR516, UX-DR527). Writes go use case → `NutritionWriter` (offline, `PendingSyncPill` while pending). Owner and a recorder whose writes are not locked edit every item; a viewer or locked recorder only items of the profile linked to them (status, quantity, unplanned). Cycle: open → eaten → skipped → open. `unplanned` items are always `eaten` and have no status control. Quantity > 0 and ≤ 10000; step 0.5, step 10 for unit `g`. Joined Cả nhà row: status icon opens the per-person list instead of changing all. S62 changes save when the sheet closes; delete has a 5 s undo. Later `edited_at` wins (the writer stamps it). UI strings in ARB `vi` + `en`; icons `Symbols.*_rounded`; no overflow at 320 px with 200% text. Meal data never in logs or analytics.

**Never:** No change to `LedgerStore` or `LedgerWriter`, Rules, Functions. No Android or web automation run, no full suites, no Linux goldens (batch mode).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Cycle | tap icon of an open item | eaten, then skipped, then open | rejected write: snackbar |
| Viewer own | viewer linked to profile p1, item of p1 | icon enabled | none |
| Viewer other | item of p2 | icon off, note "Chỉ sửa được món của bạn"; "Chỉ xem" when no linked profile | none |
| Joined row | Cả nhà row of 2 people | icon opens per-person list | none |
| Quantity | 10000 then + | stays 10000; 0.5 then − stays 0.5 | `InvalidDataFailure` from the use case |
| Unplanned | add Phát sinh | item `unplanned`, `eaten`, `origin manual` | none |
| Plan add | 2 people × 2 foods | 4 items in one batch, status open | none |
| Copy day | source with unplanned and deleted items | copies planned live items as open to the shown day | none |

</intent-contract>

## Code Map

- `lib/domain/nutrition/meals_today.dart` -- `MealRow`, `MealRowPart` (reused; part carries item id)
- `lib/domain/nutrition/meal_item_use_cases.dart` (new) -- `NutritionMealUseCases`, `nextItemStatus`, `canEditItem`, quantity step and bounds
- `lib/presentation/nutrition/nutrition_providers.dart` -- `nutritionMealUseCases`, `mealItem`, `ownProfileLinked`, `mealsEditRight`
- `lib/presentation/nutrition/nutrition_today_tab.dart` -- `MealItemRow` gets tap callbacks; tab gets the + button
- `lib/presentation/nutrition/meal_item_sheet.dart` (new) -- S62 (bottom sheet; dialog 480 on expanded), per-person list
- `lib/presentation/nutrition/meal_add_sheet.dart` (new) -- S63 and the food picker
- `lib/presentation/nutrition/nutrition_format.dart` -- helpers; `lib/l10n/app_{vi,en}.arb` -- `meals*` keys
- tests: `test/domain/nutrition/meal_item_use_cases_test.dart`, `test/presentation/nutrition/meal_sheets_test.dart` + Windows goldens `meals_item_sheet_compact` (+ `_200`), `meals_add_sheet_compact`, `meals_add_dialog_expanded`; `integration_test/app_test.dart` (analyze only)

## Tasks & Acceptance

**Execution:**
- `meal_item_use_cases.dart` + unit tests on `memory/` (matrix rows, undo, copy) -- FR-75
- providers, `MealItemRow` callbacks and per-person list -- UX-DR527
- S62, S63, food picker, ARB, widget tests, goldens
- `integration_test/app_test.dart` -- mark, change quantity, add unplanned; `takeScreenshot` "meals_mark_eaten", "meals_item_sheet", "meals_unplanned"; `flutter analyze` only

**Acceptance Criteria:**
- Given an editable item, when its icon is tapped, then the status cycles and the card updates.
- Given a viewer, then only items of their linked profile are editable and the rest show the note.
- Given S63, when "Thêm" is pressed, then an unplanned eaten item is written; "Thêm vào thực đơn" writes one batch.
- Given 320 px at 200% text, then nothing overflows.

## Spec Change Log

## Review Triage Log

### 2026-12-14 — Review pass
- verdicts: about 45 findings (4 layers, many duplicates) — high 0, medium 4, low 12, false 2, maybe-false 0
- findings:
  - `[medium]` `[patch]` S62 "Đổi món" to a food of another unit kept the old quantity — fixed: quantity resets to the default of the new food; test added
  - `[medium]` `[patch]` `copyDay` doubled items on the same day and copied items of deleted or unknown foods — fixed: same day is `InvalidDataFailure`, such items are skipped; tests added
  - `[medium]` `[patch]` typed "1.000" read as 1 in `vi` — fixed: a lone separator before exactly three digits is grouping; test added
  - `[medium]` `[patch]` no test for the pending pill offline and for clearing cooking/note — tests added
  - `[low]` `[patch]` `ownProfileLinked` unused — removed; integration step returned silently without data — now `expect(..., isNotNull)`
  - `[low]` `[reject]` invalid quantity text keeps the last valid value on close, item deleted elsewhere drops S62 edits without a message, double tap before the store updates, −/+ after invalid text, `MealQuantityField` without `didChangeWidget`, joined row `full` access (the per-person list applies each right), food picker nested scroll, hardcoded "★" and "kcal" — negligible or settled by design; fixes add guards for rare cases
  - `[low]` `[reject]` "Thực phẩm mới" closes the sheets, no cancel on S62 — the spec says changes save when the sheet closes; the form is a route
  - `[low]` `[defer]` field-aware merge test for concurrent edits and a second-device Viewer integration flow — settled by the epic QA run
  - `[false]` copy sheet ignores the plan day picked in S63 — the contract copies to the day being viewed

## Auto Run Result

Status: done

- Summary: meal use cases (status cycle, edit, delete with undo, add unplanned, add to plan in one batch, copy a day) with an edit-right rule; tappable status icon, per-person list for Cả nhà rows, S62 item sheet, S63 add sheet with food picker; ARB `vi` + `en`.
- Files: `lib/domain/nutrition/meal_item_use_cases.dart`, `lib/presentation/nutrition/{meal_item_sheet,meal_add_sheet,meal_food_picker,meal_sheet_common,nutrition_today_tab,nutrition_providers,nutrition_format}.dart`, ARB, tests, Windows goldens, `integration_test/app_test.dart`.
- Review: 6 patches (4 medium, 2 low), the rest rejected, deferred or false (reasons above). Follow-up review recommended: false.
- Verification: nutrition domain, presentation and l10n tests pass (406); `flutter analyze`, format, `check_imports` clean. `integration_test` deferred to epic QA; Linux goldens (new and the stale `meals_today_*`) deferred to epic QA.
- Residual risks: the integration step is untested against the Emulator; Linux goldens are out of date until epic QA.

## Verification

**Commands:**
- `flutter test` on the changed test files -- expected: pass
- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart` -- expected: clean
- `flutter test integration_test` -- deferred to epic QA (Android and web automation, Linux goldens)
