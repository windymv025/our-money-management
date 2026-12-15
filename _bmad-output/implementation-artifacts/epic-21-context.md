# Epic 21 Context: Ăn uống (meals) — foundation, profiles, Foods, Excel import and Today

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Replace the family's Excel meal-planning workbook with an OurMoney module (code feature `nutrition`): per-person profiles with kcal targets that match the workbook's formulas, a household Food catalog, a meal plan per person/day/meal, eaten/skipped marking, and import of the family's own workbook so it is usable immediately. OurMoney-only (no Money Manager parity). Runs after Epic 16, before Story 9.5 and Epic 20.

## Stories

- Story 21.1: Nutrition data core and formulas (done)
- Story 21.2: Nutrition store, sync and Rules
- Story 21.3: Enable meals for the household, consent and entry point
- Story 21.4: Nutrition profile and targets
- Story 21.5: Food catalog
- Story 21.6: Import the family Excel file
- Story 21.7: Today: household and per-person meal plan
- Story 21.8: Mark eaten, change quantity, add items

## Requirements & Constraints

- The household owner enables the module once, after an explicit health-data consent screen; disabling only hides entry points (no data deleted). Hidden entirely from non-owners while disabled.
- Every member of the household sees all plans, kcal, targets and weights. Edit rights follow role: owner and recorder edit; viewer and suspended recorder are read-only, except they may update status/quantity of items, add unplanned items and log weights on the profile linked to themselves. A profile is created only with a consent record (recorded via `recordConsent`, needs network). Max 10 profiles per household, one per member.
- Leaving/removal/account deletion hard-deletes the linked profile and its data.
- Daily target, BMR, TDEE, BMI, deficits, macros and plan assessment follow the workbook formulas exactly. Day totals: plan total excludes unplanned items, actual total excludes skipped items. Day status: none / over TDEE / over target (tolerance) / too little / on target.
- Soft-deleted Foods still count in old items (shown "(đã xoá)"); items of deleted profiles do not count. Restore window 30 days.
- Excel import: needs network, create-only, idempotent (re-import creates no duplicates), undoable by `import_batch_id`; sheets found by name pattern, no person names in code; the user maps file people to profiles. Foods differing from the app keep the app version by default.
- Analytics, logs, error reports, `audit_log` never carry food names, quantities, kcal, weights, body data, notes or profile names; entity `toString` masks them.
- Real family workbook (`local/fitness/`) is never opened, copied or logged; use only synthetic fixtures ("Người A", "Người B", invented numbers) from `test/fixtures/nutrition/generate_sample.py`.
- Perf target: day switch rebuild <= 1 s with 4 profiles, 35,000 items, 500 Foods.
- Each story: unit, widget, golden tests, Rules tests for new rules, Functions tests for new Commands, plus an Emulator `integration_test` with `takeScreenshot`.

## Technical Decisions

- Nutrition data is outside the ledger: never through `LedgerStore`, `LedgerWriter`, `ledgerVisibility` or `balanceContribution`. Writes go use case -> `NutritionWriter` (port in `domain/nutrition/`, Firestore adapter in `data/firestore/nutrition/`, memory adapter in `data/memory/`); reads go through `NutritionStore` (`@Riverpod(keepAlive: true)`, one per household, built only when `settings/nutrition.enabled`) via derived providers with `.select`, lazy lists, formatters created once (follow `docs/riverpod-guide.md`).
- Five household-shared collections (no private zone): `nutrition_foods`, `nutrition_profiles`, `nutrition_plan_items`, `nutrition_weights`, `nutrition_shopping_ticks`; plus `settings/nutrition` (`enabled`, `consent_id`, `ai_enabled`; owner writes only). One DTO per collection, unknown fields preserved, full AD-12 fields (`write_op`, `edited_at`, `updated_by`, `schema_version`, `write_id`, `created_by`, `created_at`, `server_updated_at`), batches split per AD-12.
- No outbox, edit history or companion records. Rejected writes return `Failure` (snackbar "Không lưu được"); pending state from `hasPendingWrites`.
- Store: delta listeners on `server_updated_at` per collection (AD-21), optimistic local version, loads all data (no window), cancels on disable/household change/leave.
- IDs: UUID v7; UUID v5 for imports (Food by normalized name; item by profile+day+meal+food+order; weight by profile+day+order; new profile by sheet name) and shopping ticks `(hid, "nutrition:tick:" + range_key + ":" + food_id)`.
- Derived values are never stored; pure Dart in `lib/domain/nutrition/` (`energyPlan`, `itemNutrients`, `dayTotals`, `dayStatus`, `planWeightOn`, `planWeekOf`, ...). Numbers are `double` (not money), rounded only for display. Shared vectors in `test/fixtures/nutrition/energy_plan_vectors.json` (reused later by a TypeScript port).
- Rules: owner/recorder write; viewer self-write exception checks linked `membership_id` through one `get` of the profile; type/enum/length/range checks per field (ranges in the AD-35 spine section); `unplanned == true` implies `status == eaten`; profile create needs an existing `consent_id`; Rules do not read `enabled`.
- `recordConsent` gains purposes `nutrition` (owner) and `nutrition_profile` (owner/recorder; `subject_profile_id`, `subject_is_self`). `deleteHousehold` test must assert nutrition data is hard-deleted.
- Excel parsing: pure `parseNutritionWorkbook` in `lib/domain/import_export/` with existing `xlsx_reader`; format documented in `docs/nutrition-excel-format.md`; undo reuses Story 9.4 machinery.
- `lib/domain/` stays pure Dart (`tool/check_imports.dart`); UI strings only in ARB `vi`/`en`; icons `Symbols.*_rounded`.

## UX & Interaction Patterns

- Entry: hub "Hộ và Cài đặt" item "Ăn uống" after Đám tiệc (settings S70); module is a hub child screen with tabs Hôm nay / Đi chợ / Cá nhân, routes under `/household/meals`; overflow menu: Foods, Import from Excel, Settings.
- Calm Layers widgets only (`GroupedList`, `TonalButton`, `DangerZone`, `SegmentedControl`, inset inputs); no hero card, no new color or font tokens.
- Today (S61): date picker, SegmentedControl household/person, `intake-card` with budget bar and status tag, four meal groups with `meal-item-row`; tapping the status icon cycles open -> eaten -> skipped; item sheet S62, add sheet S63; Home gets a "meals-today-card" after the Period card.
- Layouts for compact, medium and expanded; no overflow at 320 px with 200% text (`layout_stress_test`); semantics for status icons; goldens (Windows) with dark and 200% variants.

## Cross-Story Dependencies

- 21.1 (entities, formulas, fixtures) underpins everything; 21.2 (store, writer, Rules, consent) underpins 21.3-21.8.
- 21.3 provides the shell and empty states that open 21.4 (profile) and 21.6 (import); 21.4 profile needed by 21.6, 21.7, 21.8; 21.5 Foods needed by 21.6 and by the food picker in 21.8.
- 21.4 "start new stretch from latest weigh-in" and weight cards depend on Epic 22; 21.6 undo depends on Story 9.4.
- Epics 22 (shopping, weight tracking) and 23 (AI meal plans via MCP) build on this epic and share its general rules.
