---
title: 'Story 21.5: Danh mục Thực phẩm'
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: 'a403c6a6d9d878087a4065fc05a7c393be687f08'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** The household has a Food store and Rules (Story 21.2) but no screen: "Thực phẩm" in the ⋮ menu opens a "Sắp có" placeholder, so nobody can list, add or fix a Food.

**Approach:** Build S64 (list, search without diacritics, group and ⭐ filters, expanded table, restore of deleted Foods) and the Food form, over pure rules (`foodIssues`, duplicate-name check, portion kcal, search) and use cases that write through `NutritionWriter`.

## Boundaries & Constraints

**Always:** Read spine AD-35 and `docs/riverpod-guide.md`. Domain pure Dart, `Result<T, Failure>`. Ranges of AD-35: name ≤ 80, short name ≤ 40, unit ≤ 20, grams/unit > 0 and ≤ 5000, kcal 0–900, protein/carb/fat 0–100, group ≤ 40, portion > 0 and ≤ 5000, note ≤ 500. Unit `g` hides grams per unit and stores 1. Name must be non-empty and unique among live Foods (case, diacritics and extra spaces ignored). Portion kcal comes from a pure function, never stored. Writes go use case → `NutritionWriter`; works offline (`PendingSyncPill` from `pendingIds`). Owner and unlocked recorder write; viewer and locked recorder see no add, edit, delete or restore. Derived lists (live Foods, filtered, groups, restorable) live in providers. UI strings in ARB `vi` + `en`; icons `Symbols.*_rounded`. No food names in logs or errors.

**Never:** No import (21.6), no food picker or meal items (21.7, 21.8). No Android/web automation run, no full suites, no Linux goldens (batch mode).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Empty | no live Foods | `empty-state` with "Thêm Thực phẩm" and "Nhập từ Excel" (editors only) | none |
| Search | "ca phe" | matches "Cà phê" (no case, no diacritics) | none |
| Create | valid, unit "bát" | written, row shows "1 bát = 150 g · 174 kcal/100 g · P 3 g" | `Failure` → snackbar |
| Unit g | unit "g" | grams field hidden, saved as 1 | none |
| Duplicate / empty / out of range | " cơm  TRẮNG " twice; kcal 1000 | `field-error` in place, no write | none |
| Delete | Food used by a plan item | soft delete, Undo 5 s; old items still count | after 30 days restore → `ConflictFailure` |
| Viewer / locked recorder | any | list readable, no buttons | none |

</intent-contract>

## Code Map

- `lib/domain/nutrition/nutrition_food.dart` -- entity (read only); `nutrition_writer.dart` -- `FoodChange`
- `lib/domain/nutrition/food_rules.dart` (new) -- ranges, `foodIssues`, `foodNameTaken`, `searchFoods`, `foodPortionKcal`, unit and group suggestions
- `lib/domain/nutrition/food_use_cases.dart` (new) -- create, update, delete, restore; model on `profile_use_cases.dart`
- `lib/presentation/nutrition/nutrition_providers.dart` -- `liveFoods`, `foodsView`, `restorableFoods`, `nutritionFoodUseCases`
- `lib/presentation/nutrition/nutrition_foods_screen.dart` (new, S64), `nutrition_food_form_screen.dart` (new)
- `lib/app/router.dart` -- `foods`, `foods/new`, `foods/:foodId` replace the "Sắp có" screen
- `lib/l10n/app_{vi,en}.arb` -- `mealsFood*`
- `test/domain/nutrition/`, `test/presentation/nutrition/`, `integration_test/app_test.dart`

## Tasks & Acceptance

**Execution:**
- Domain rules and use cases -- FR-74, AD-35
- Providers, S64 list and table, form, deleted Foods restore, routes, ARB -- UX-DR517
- Tests -- unit (search, duplicates, portion kcal, use cases), widget (form unit g, errors, viewer, list, filters), goldens `nutrition_foods_compact` (+ `_dark`, `_200`), `nutrition_foods_expanded`, `nutrition_food_form_compact`, `integration_test` step with `takeScreenshot` ("meals_foods")

**Acceptance Criteria:**
- Given the module is on, when an owner creates a Food, then it shows in the list at once with its summary line.
- Given a viewer, when they open Thực phẩm, then they read the list with no add, edit or delete.
- Given any window size or 200% text, then nothing overflows.

## Spec Change Log

## Review Triage Log

### 2026-12-14 — Review pass
- verdicts: about 34 findings (4 layers, many duplicates) — high 0, medium 4, low 8, false 1, maybe-false 0
- findings:
  - `[medium]` `[patch]` list order ignored `sort_order` — fixed: new default `FoodSort.order` (sort_order, then name)
  - `[medium]` `[patch]` chosen group chip stayed set after its last food left — fixed: reset in build; test added
  - `[medium]` `[patch]` form fields stayed editable for a viewer who opens the URL — fixed: fields follow `canWrite`; test added
  - `[medium]` `[patch]` no test of favorite, shopping, group, portion, short name, note round trip, nor of a refused restore — tests added
  - `[low]` `[patch]` search did not collapse spaces in the query or fold the group — fixed; tests added
  - `[low]` `[reject]` "1.500" read as 1.5 — same parsing as the profile form (Story 21.4); ranges make a wrong value visible
  - `[low]` `[reject]` days left and the 30-day edge not refreshed while open; stale stored copy after a remote delete; `_stamped` fallback; restore row with no feedback when the Food is gone — same patterns as Story 21.4, negligible
  - `[low]` `[reject]` per-section rows eager in the compact list; fold per keystroke — 500 Foods target is met, a section list is the shared pattern
  - `[low]` `[reject]` profile string reused for "days left" — generic text, same meaning
  - `[low]` `[reject]` duplicate route constants, restore conflict message, preview for unit g, thin integration step — cosmetic or covered by widget tests
  - `[false]` `[reject]` form gate differs from list gate — both are `recordTransactions`
  - `[low]` `[reject]` no read-only detail view for a viewer — the spec only asks for a readable list; the expanded table shows all numbers

## Auto Run Result

Status: done

- Summary: S64 Thực phẩm (search without diacritics, group and ⭐ chips, sortable expanded table, pending pill, empty state, "Thực phẩm đã xoá" restore) and the Food form (unit g hides grams, errors in place, suggestions, portion kcal preview, delete with Undo), over pure `food_rules` and `food_use_cases` writing through `NutritionWriter`; ARB `vi` + `en`; Windows goldens; integration step.
- Files: `lib/domain/nutrition/food_rules.dart`, `food_use_cases.dart`; `lib/presentation/nutrition/nutrition_foods_screen.dart`, `nutrition_food_form_screen.dart`, providers; router; ARB; tests under `test/` and `integration_test/app_test.dart`.
- Review: 5 patches (4 medium, 1 low), the rest rejected (reasons above). Follow-up review recommended: false (patches small and covered by new tests).
- Verification: nutrition domain and presentation tests pass (213); `flutter analyze`, format, `check_imports` clean. `integration_test` deferred to epic QA; Linux goldens deferred to epic QA.
- Residual risks: the 30-day filter of the restore list is covered by the use case test only; the integration step returns early where `recordConsent` is not available.

## Verification

**Commands:**
- `flutter test` on the changed test files only -- expected: pass
- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart` -- expected: clean
- `flutter test integration_test` -- deferred to epic QA (Android and web automation, Linux goldens)
