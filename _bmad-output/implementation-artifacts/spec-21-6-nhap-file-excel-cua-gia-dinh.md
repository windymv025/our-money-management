---
title: 'Story 21.6: Nhập file Excel của gia đình'
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: 'd8530d4d17962c76806342ef01fec8f05fb00de1'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
  - '{project-root}/docs/nutrition-excel-format.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** The family's meal-planning workbook cannot be brought into the app: "Nhập từ Excel" opens a "Sắp có" placeholder, so Foods, meal plans, profiles and weights must be typed again.

**Approach:** A pure parser `parseNutritionWorkbook` (sheets found by name pattern, columns by header), a pure import plan with UUID v5 IDs, use cases that write through `NutritionWriter` in confirmed chunks and undo by `import_batch_id`, and the import flow S69 (pick file, map people, preview, import, done with undo).

## Boundaries & Constraints

**Always:** Read spine AD-25 and AD-35 and `docs/riverpod-guide.md`. `docs/nutrition-excel-format.md` is the format contract. Domain pure Dart, `Result<T, Failure>`, `xlsx_reader` only. No person name in code. Create-only and idempotent: IDs are UUID v5 (Food by normalized name; item by profile + day + meal + food + order within that key; weight by profile + day + order; new profile by normalized sheet name), all with the household ID; every record carries `import_batch_id`, items `origin: import`. Formula cells are never imported. Status "✔…" eaten, "✖…" skipped, "➕…" unplanned + eaten, empty open, other text open + warning. Meals "Bữa sáng/trưa/phụ/tối"; other meal, unknown dish (not in the file's Food sheet nor the household's Foods), non-positive or non-numeric quantity, bad date: a row error with sheet, row and reason (no row is imported for it). "Đi chợ?" Không → `ready_made`, otherwise `cook`. Profile: label in column B, value in C, rows 3–49; weights rows 55–254. New profiles need the consent checkbox and `recordConsent` (via `NutritionProfileUseCases`-style call, needs network); max 10 profiles, one per member. Foods that differ from the app: keep the app's version by default, "Update from the file" is a normal `update`, never undone. Existing records are never overwritten. Needs network ("Cần mạng để nhập file" offline). Only owner and unlocked recorder see the entry. Chunks go to the writer in order and each is confirmed before the next, so a stop resumes without duplicates. Undo soft-deletes by `import_batch_id` through `NutritionWriter`. Real family workbook (`local/fitness/`) is never opened; tests use the synthetic fixtures only. Analytics, logs and errors carry no names, quantities, kcal or weights. UI strings in ARB `vi` + `en`; icons `Symbols.*_rounded`; Calm Layers widgets; compact, medium, expanded layouts, no overflow at 320 px with 200% text.

**Never:** No Android or web automation run, no full suites, no Linux goldens (batch mode). No meal screens (21.7, 21.8). No change to `LedgerStore` or `LedgerWriter`. No hard-coded person names. Do not touch `local/fitness/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Sample file | `nutrition_family_sample.xlsx` | Foods, per-person items, weights, profile fields read; counts match the file | none |
| Renamed sheet | sheets "Thực đơn Người C" / "Hồ sơ Người C" | read as a person named "Người C" | none |
| Errors file | `nutrition_family_errors.xlsx` | each bad row listed with sheet, row, reason; good rows still read | list in preview, "Nhập N dòng" counts good rows |
| Map person | "Người A" → own profile; "Người B" → new profile with no member | items and weights go to those profiles; new profile asks consent | consent unchecked or offline: Next disabled |
| Skip person | "Bỏ qua người này" | none of that person's rows are planned | none |
| Re-import | same file twice | preview "N dòng đã có, bỏ qua", nothing new written | none |
| Food differs | same name, other numbers | "Giữ bản trong app" default; "Cập nhật theo file" updates it | none |
| Offline | no network | "Cần mạng để nhập file", no import | none |
| Undo | after import | records of the batch soft-deleted, Food updates stay | writer refusal: snackbar "Không lưu được" |
| Viewer / locked recorder | any | no menu entry; route shows no import | none |

</intent-contract>

## Code Map

- `docs/nutrition-excel-format.md` -- the format (read only; update if the parser differs)
- `lib/domain/import_export/xlsx_reader.dart` -- `readXlsx`, `XlsxSheet`, `XlsxCell` (`isDate`, serial 1899-12-30); date/serial helpers to model on in `template_import.dart:466-540`
- `lib/domain/import_export/nutrition_workbook.dart` (new) -- `parseNutritionWorkbook`, parsed model and row issues
- `lib/domain/core/ids.dart` -- add `nutritionFoodImportId`, `nutritionItemImportId`, `nutritionWeightImportId`, `nutritionProfileImportId` over `_deterministicId`
- `lib/domain/nutrition/nutrition_import.dart` (new) -- plan from parsed workbook + people mapping + `NutritionState`: new / existing counts, food conflicts, the `NutritionChange` list; `nutritionImportBatches(state)`
- `lib/domain/nutrition/nutrition_import_use_cases.dart` (new) -- run (consent for new profiles, chunks of 100 confirmed in turn, offline stop) and undo by batch; model on `lib/domain/import_export/import_runner.dart` and `import_undo.dart`, `profile_use_cases.dart` (consent)
- `lib/domain/nutrition/nutrition_writer.dart`, `food_rules.dart` (`normalizeFoodName`, `foodIssues`), `profile_rules.dart` (`profileIssues`) -- reuse
- `lib/presentation/nutrition/nutrition_import_screen.dart` (new) + controller, providers in `nutrition_providers.dart`; file via `importFilePickerProvider` (`lib/presentation/import_export/import_controller.dart:208`), online via `isOnlineProvider`; consent checkbox and wording like `nutrition_profile_form_screen.dart` (`consentStateProvider`)
- `lib/app/router.dart:1088` -- replace the "Sắp có" import route; `meals_screen.dart`, `nutrition_foods_screen.dart:201` already push `AppRoutes.mealsImport`
- `lib/l10n/app_{vi,en}.arb` -- `mealsImport*`
- `test/domain/import_export/nutrition_workbook_test.dart`, `test/domain/nutrition/nutrition_import*_test.dart`, `test/presentation/nutrition/nutrition_import_test.dart`, goldens, `integration_test/app_test.dart`; fixtures `test/fixtures/nutrition/*.xlsx`

## Tasks & Acceptance

**Execution:**
- `lib/domain/import_export/nutrition_workbook.dart` + IDs in `ids.dart` + unit tests on both fixtures and a renamed-person case -- FR-78, AD-35
- `lib/domain/nutrition/nutrition_import.dart`, `nutrition_import_use_cases.dart` + unit tests (plan counts, idempotent re-import, food conflict choice, skip person, resume after stop, undo by batch, consent for new profiles) -- AD-25
- Import flow S69 (mapping, preview, importing, done + undo, imports list with undo), providers, router, ARB, widget tests, goldens `nutrition_import_mapping_compact`, `nutrition_import_preview_compact` (+ `_200`), `nutrition_import_preview_expanded` (Windows) -- UX-DR524
- `integration_test/app_test.dart` -- step: errors file, sample file, map "Người A" to own profile and "Người B" to a new unlinked profile, re-import, undo, `takeScreenshot` "meals_import_mapping", "meals_import_preview", "meals_import_done"; check with `flutter analyze` only

**Acceptance Criteria:**
- Given the sample file, when the owner imports it, then Foods, items and weights show in the store with `import_batch_id`, and importing again writes nothing.
- Given an import, when "Hoàn tác lần nhập" is tapped, then every record of the batch is soft-deleted and updated Foods stay changed.
- Given a viewer, then there is no import entry; given no network, "Cần mạng để nhập file".
- Given any window size or 200% text, then nothing overflows.

## Spec Change Log

## Review Triage Log

### 2026-12-14 — Review pass
- verdicts: about 35 findings (4 layers, many duplicates) — high 0, medium 5, low 8, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` two people mapped to one existing profile gave duplicate IDs — fixed: later person blocked (`profileUnavailable`); test added
  - `[medium]` `[patch]` an unrestorable deleted Food was still used by items — fixed: rows become `unknownDish`; test added
  - `[medium]` `[patch]` `start()` could be called outside preview and skip the consent gate — fixed: phase and gate re-check; test added
  - `[medium]` `[patch]` parser paths and `_confirm` outcomes (refused, offline mid-chunk) and the good-row count had no test — tests added
  - `[low]` `[patch]` undo dialog used `ref`/context after await — fixed with mounted checks
  - `[low]` `[reject]` orphan consent records on a retry before the profile exists — harmless record, fix adds state across retries
  - `[low]` `[reject]` undo leaves hand-added items on a deleted profile or Food — same as deleting a profile elsewhere (items of deleted profiles do not count; deleted Foods still count)
  - `[low]` `[reject]` Food conflict compares numbers only and update copies optional fields — the spec says "khác số liệu"; the update is the file's version
  - `[low]` `[reject]` parsing on the UI isolate, day-first text dates, number format, silent orphan or duplicate-named sheets, profile defaults, dead `comingSoon` ARB keys, restore keeping the stored member, integration step uses `router.go` and an in-memory workbook — same pattern as the ledger import or negligible; covered by unit tests

## Auto Run Result

Status: done

- Summary: parser `parseNutritionWorkbook`, UUID v5 ID helpers, import plan (people mapping, food conflicts, idempotent and restore after undo), use cases (consent for new profiles, confirmed chunks of 100, offline stop, undo by batch), and the S69 flow (mapping, preview, progress, done with undo, imports list) with ARB `vi` + `en`.
- Files: `lib/domain/import_export/nutrition_workbook.dart`, `lib/domain/core/ids.dart`, `lib/domain/nutrition/nutrition_import*.dart`, `lib/presentation/nutrition/nutrition_import_*.dart`, providers, router, ARB, `docs/nutrition-excel-format.md`, tests, four Windows goldens, `integration_test/app_test.dart` and `integration_test/support/nutrition_workbook.dart`.
- Review: 5 patches (4 medium, 1 low), the rest rejected (reasons above). Follow-up review recommended: false.
- Verification: nutrition domain and presentation tests pass (292); `flutter analyze`, format, `check_imports` clean. `integration_test` deferred to epic QA; Linux goldens deferred to epic QA.
- Residual risks: the integration step is untested against the Emulator and returns early where `recordConsent` is not available; Rules were not run against the import writes.

## Verification

**Commands:**
- `flutter test` on the changed test files only -- expected: pass
- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart` -- expected: clean
- `flutter test integration_test` -- deferred to epic QA (Android and web automation, Linux goldens)
