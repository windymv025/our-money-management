---
title: 'Story 21.1: Lõi dữ liệu và công thức Ăn uống'
type: 'feature'
created: '2026-12-13'
status: 'done'
baseline_revision: 'fff5c9e279823a919bc124e33f6d60cdae67df3f'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The Ăn uống module (Epics 21–23) has no code yet. Every later screen needs the same entities and the same formulas as the family's Excel workbook (PRD FR-73, FR-75, FR-77; spine AD-35).

**Approach:** Add pure Dart entities and functions under `lib/domain/nutrition/`, a shared JSON vector file for `energyPlan`, and a deterministic Python script that makes a fake sample workbook and an error variant. No Firebase, no UI.

## Boundaries & Constraints

**Always:** `lib/domain/` stays pure Dart (`tool/check_imports.dart`). Nutrition numbers are `double` (not money), so `test/domain/no_double_test.dart` exempts `lib/domain/nutrition/` only. Entities are freezed and carry the AD-12 fields as the ledger entities do (`editedAt`, `createdBy`, `deletedAt`); `toString` shows the ID only (AD-15). Dates are `CalendarDay`. Fixtures hold fake data only ("Người A", "Người B"); the real workbook is never read.

**Never:** No repository, writer, DTO, store, Rules, Command, screen or ARB string (Stories 21.2+). No use of `local/fitness/`. No generated files committed.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Plan with deficit | goal < start weight | TDEE − deficit, floored at the minimum | pure function, no error |
| No weight goal | goal ≥ start weight | total deficit 0, ★ = max(TDEE, min), no expected date | — |
| Zero weeks | `planWeeks` 0 | days 0, deficit/day 0 | no division by zero |
| Day status | actual 0 / > TDEE / > ★×(1+tol) / < min / else | five statuses in that order | — |
| Day totals | deleted food, deleted profile item | deleted food still counted; item of another profile or day skipped | — |

</intent-contract>

## Code Map

- `lib/domain/nutrition/nutrition_food.dart`, `nutrition_profile.dart`, `meal_plan_item.dart`, `weight_entry.dart`, `shopping_tick.dart`, `nutrition_settings.dart` -- freezed entities and enums (wire names as in AD-35)
- `lib/domain/nutrition/energy_plan.dart` -- `energyPlan(profile)` → `EnergyPlan`, `PlanAssessment`, `BmiLabel`
- `lib/domain/nutrition/nutrition_totals.dart` -- `itemNutrients`, `dayTotals`, `dayStatus`, `planWeightOn`, `planWeekOf`
- `lib/domain/events/event.dart` -- pattern for freezed entity, wire enums, `toString`
- `lib/domain/period/calendar_day.dart` -- `CalendarDay` (`addDays`, `compareTo`)
- `test/domain/no_double_test.dart` -- exempt `lib/domain/nutrition/`
- `test/fixtures/nutrition/` -- `energy_plan_vectors.json`, `generate_sample.py`, the two `.xlsx`
- `docs/nutrition-excel-format.md` -- structure the generator follows (read-only)

## Tasks & Acceptance

**Execution:**
- `lib/domain/nutrition/*.dart` -- entities and pure functions as in the Code Map
- `test/domain/nutrition/*_test.dart` -- entity `toString` privacy, formulas, vectors from JSON (1e-6)
- `test/domain/no_double_test.dart` -- skip the nutrition folder
- `test/fixtures/nutrition/*` -- vectors (≥ 12), generator, two workbooks
- `integration_test/` -- none for this story (no UI)

**Acceptance Criteria:**
- Given the entities, when `toString` runs, then no name, note, quantity, kcal, weight, height, age, sex or `displayName` appears.
- Given a profile, when `energyPlan` runs, then every field matches FR-73, and every vector in the JSON file within 1e-6.
- Given items and foods, when `dayTotals` runs, then plan = all live items except unplanned, actual = all live except skipped.
- Given the generator, when run twice, then both `.xlsx` files are byte-identical and hold the sheets of `docs/nutrition-excel-format.md`.

## Spec Change Log

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: 31 findings — high 0, medium 4, low 6, false 0, maybe-false 0 (the remaining 21 were duplicates or input-validation notes, rejected as below)
- findings:
  - `[medium]` `[patch]` no test of the workbooks (sheets, bad rows) — added `nutrition_workbook_fixture_test.dart` reading both files with `readXlsx`; byte determinism was checked by running the generator twice and comparing SHA-1
  - `[medium]` `[patch]` `minWeeks` could throw on a zero weekly limit — guarded
  - `[low]` `[patch]` negative `planWeeks`, zero `heightCm` — clamped to 0 weeks and BMI 0
  - `[medium]` `[patch]` `dayTotals` hides nothing for a deleted profile — doc now says to pass items through `visibleItems` (covered by a test)
  - `[medium]` `[patch]` `planWeightOn` only covered through vectors — direct tests added (before start, daily fall, cap, no deficit)
  - `[low]` `[patch]` toString test with `contains` that could not fail — removed
  - `[low]` `[reject]` `EnergyPlan` without `==` — a pure value computed per profile; no caller depends on it yet, adding it is more than a direct fix
  - `[low]` `[reject]` zero weeks with a goal reads "reasonable" — FR-73 fixes five branches; the story asks for no sixth
  - `[low]` `[reject]` unit, quantity, NaN and `gramsPerUnit` validation — Rules and the use cases of Story 21.2 validate stored ranges (AD-35)
  - `[low]` `[reject]` `no_double_test` path form, exemption width — the test already runs from the repo root like its neighbours; the AC calls for `double` in nutrition
  - `[low]` `[reject]` `shopping` is an enum, not a sealed class — two payload-free values; an enum is the same type-safe choice and matches the other entities
  - `[low]` `[reject]` generator style notes (weekday text, unfilled columns, `docProps`) — the importer ignores them (docs/nutrition-excel-format.md)

## Auto Run Result

Status: done

- Summary: pure Dart entities, `energyPlan` and the day, item, status and plan-week functions under `lib/domain/nutrition/`, 15 JSON vectors, and a deterministic generator with the sample and errors workbooks.
- Files: `lib/domain/nutrition/*.dart` (entities, formulas); `test/domain/nutrition/*` (formula, entity and fixture tests); `test/domain/no_double_test.dart` (nutrition folder exempt, AD-35); `test/fixtures/nutrition/*` (vectors, generator, two workbooks).
- Review: 6 patches applied, 0 deferred, 5 rejected (reasons above). Follow-up review not recommended (`false`).
- Verification: `flutter test test/domain/nutrition test/domain/no_double_test.dart` passes (54 tests); `flutter analyze` and `dart run tool/check_imports.dart` clean; `dart format` clean; generator output identical over two runs. `integration_test` deferred to epic QA (no UI in this story).
- Residual risks: the vectors were computed by an independent Python script from the formulas, not typed by hand; Story 23.1's TypeScript port will be the second check.

## Verification

**Commands:**
- `flutter test test/domain/nutrition test/domain/no_double_test.dart` -- expected: pass
- `flutter analyze` and `dart run tool/check_imports.dart` -- expected: clean
- `flutter test integration_test` -- deferred to epic QA
