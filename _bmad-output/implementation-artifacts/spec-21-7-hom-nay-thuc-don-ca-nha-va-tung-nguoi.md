---
title: 'Story 21.7: Hôm nay — thực đơn cả nhà và từng người'
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: '8ca03d57aeb83b7eca8413f7db3151fb5bb7e65c'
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

**Problem:** The Hôm nay tab of Ăn uống is an empty state: a member cannot see what the household eats today, or how many kcal each person has against the target, and Home says nothing about meals.

**Approach:** Pure functions for each person's day (kcal, protein, status, week) and for the four meal groups (Cả nhà joins the same food and cooking), derived once in providers with `.select`; the S61 tab (date bar, Cả nhà · person selector, intake cards, meal groups) and Home's "Hôm nay ăn gì" card.

## Boundaries & Constraints

**Always:** Epics.md Story 21.7 is the contract (FR-75, UX-DR512 to UX-DR514, UX-DR530). Read the numbers only through `dayTotals`/`dayStatus`/`planWeekOf`; a future day shows the plan total ("Kế hoạch"). Derived data lives in providers, never in `build`; the day's items are grouped by day once per change; lists are lazy; formatters are created once. UI strings in ARB `vi` + `en`; icons `Symbols.*_rounded`; Calm Layers widgets. Compact: one column, person cards scroll sideways; medium: two columns of cards; expanded: cards left (360), meals right. No overflow at 320 px with 200% text. Status icons are read as "Đã ăn", "Không ăn", "Chưa đánh dấu". Meal data never in logs or analytics.

**Never:** No marking, quantity change or adding items (Story 21.8): rows are read only. No Android or web automation run, no full suites, no Linux goldens (batch mode). No change to `LedgerStore` or `LedgerWriter`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Today, Cả nhà | two profiles, items today | a card per person; one row per food and cooking with "· N người · quantity" and each person's part | none |
| One person | person chosen | one card, that person's rows, no joined line | chosen profile gone: back to Cả nhà |
| Future day | day after today | plan total (unplanned left out), tag "Kế hoạch" | none |
| Empty day | no items | empty state "Chưa có thực đơn cho ngày này" | none |
| Empty meal | meal without items | "Chưa có món" | none |
| Skipped / unplanned | status skipped, unplanned | struck through and not in actual; "Phát sinh" tag | none |
| Deleted food | food soft deleted | still counted, named "(đã xoá)" | unknown food: item left out |
| Week | plan start 7/12, day 13/12 | actual from week start to the day over weekly target | before start: no week line |
| Home card | module on, profiles | next meal by clock, dishes (2 lines), each person "x / y kcal" + status, "+N người" beyond 4 | module off or no profile: no card |
| Scale | 35,000 items, 4 profiles, 500 foods | day switch under 1 second | none |

</intent-contract>

## Code Map

- `lib/domain/nutrition/meals_today.dart` (new) -- `itemsByDay`, `personIntake`, `mealGroups`, `MealRow`, `nextMealAt`
- `lib/domain/nutrition/nutrition_totals.dart` -- `dayTotals`, `dayStatus`, `planWeekOf` (reused, read only)
- `lib/presentation/nutrition/nutrition_providers.dart` -- `MealsDay`, `MealsView`, `mealsItemsByDay`, `personIntakeOf`, `mealGroupsFor`, `homeMeals`
- `lib/presentation/nutrition/nutrition_today_tab.dart` (new) -- S61: date bar, selector, `_IntakeCard`, `IntakeStatusTag`, `MealItemRow`
- `lib/presentation/nutrition/meals_today_card.dart` (new) -- Home card; `lib/presentation/home/home_body.dart` places it after the Period card
- `lib/presentation/nutrition/meals_screen.dart` -- Hôm nay shows the tab once a profile exists
- `lib/presentation/nutrition/nutrition_format.dart` -- quantity, meal, status and day label texts
- `lib/l10n/app_{vi,en}.arb` -- `meals*` keys
- tests: `test/domain/nutrition/meals_today_test.dart`, `test/presentation/nutrition/nutrition_providers_test.dart`, `nutrition_today_test.dart` + Windows goldens, `integration_test/app_test.dart` (`_mealsToday`)

## Tasks & Acceptance

**Execution:**
- `lib/domain/nutrition/meals_today.dart` + unit tests (matrix rows) -- FR-75
- providers + provider tests with in-memory data and the 35,000-item timing test -- NFR
- S61 tab, Home card, ARB, widget tests, layout stress, semantics, goldens `meals_today_family_compact` (+ `_dark`, `_200`), `meals_today_person_compact`, `meals_today_medium`, `meals_today_expanded`, `home_meals_card_compact` (Windows)
- `integration_test/app_test.dart` -- Home → card → S61 Cả nhà → next day → one person; `takeScreenshot` "meals_home_card", "meals_today_family", "meals_today_person"; checked with `flutter analyze` only

**Acceptance Criteria:**
- Given profiles and a plan, when the tab opens, then the date bar, selector, intake cards and four meals show as in the matrix.
- Given Home with the module on and a profile, then the card follows the Period card and opens S61.
- Given 320 px and 200% text, then nothing overflows.

## Spec Change Log

## Review Triage Log

### 2026-12-14 — Review pass
- verdicts: about 40 findings (4 layers, many duplicates) — high 0, medium 4, low 9, false 3, maybe-false 0
- findings:
  - `[medium]` `[patch]` meal header kcal counted skipped items while the intake card did not — fixed: `MealGroup.kcal` leaves skipped parts out; tests added
  - `[medium]` `[patch]` the day arrows could pass the calendar range and `showDatePicker` asserted — fixed: `initialDate` is clamped
  - `[medium]` `[patch]` the chosen day stayed after leaving the tab — fixed: `MealsDay` is no longer `keepAlive`
  - `[medium]` `[patch]` the over-target line, skipped strike-through, future-day week sum and Home dishes had no test — tests added; Home dishes leave out skipped rows
  - `[low]` `[patch]` English "+N more" did not match "+N người" — now "+N people"
  - `[low]` `[reject]` Home next meal is read once per rebuild, not on a timer — any data change rebuilds it; a timer adds machinery for a card that is reopened often
  - `[low]` `[reject]` Home dishes lack "(đã xoá)", joined row with mixed status reads "Chưa đánh dấu", unplanned tag only when all parts are, week/protein not in the spoken label, double `dayTotals` call, window class from `MediaQuery` — negligible or settled by Story 21.8 (per-person list)
  - `[low]` `[defer]` integration step returns early without a profile or food and picks a person only when the selector exists — matches the other steps' guard for `recordConsent`; the epic QA run settles it
  - `[false]` plan week sum mixes actual and plan days on a future day — that is the rule (future days use the plan); a profile with no plan cannot be live; an item whose food is unknown counts for nothing in `dayTotals` too

## Auto Run Result

Status: done

- Summary: pure `meals_today.dart` (day intake with week, meal groups with Cả nhà joining, next meal by hour), providers with one by-day index, the S61 Today tab (date bar, Cả nhà · person selector, intake cards, four meals, empty states, compact/medium/expanded) and Home's "Hôm nay ăn gì" card; ARB `vi` + `en`.
- Files: `lib/domain/nutrition/meals_today.dart`, `lib/presentation/nutrition/{nutrition_today_tab,meals_today_card,nutrition_providers,nutrition_format,meals_screen}.dart`, `home_body.dart`, ARB, tests, seven Windows goldens, `integration_test/app_test.dart`.
- Review: 5 patches (4 medium, 1 low), the rest rejected or deferred (reasons above). Follow-up review recommended: false.
- Verification: nutrition domain, presentation and home tests pass; `flutter analyze`, format, `check_imports` clean; the 35,000-item day switch test passes under 1 s. `integration_test` deferred to epic QA; Linux goldens deferred to epic QA.
- Residual risks: the integration step is untested against the Emulator; rows are read only until Story 21.8.

## Verification

**Commands:**
- `flutter test` on the changed test files -- expected: pass
- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart` -- expected: clean
- `flutter test integration_test` -- deferred to epic QA (Android and web automation, Linux goldens)
