---
title: 'Story 21.4: Hồ sơ ăn uống và mục tiêu'
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: '4cdf29c731efa1cafccaeed102ed8d4ac3cfa131'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
warnings: ['oversized']
deferred:
  - summary: >-
      The Firestore adapter's `recordConsent` forwarding of `subject_profile_id` and `subject_is_self` has no unit test.
    evidence: |-
      The repo has no fake callable for `FirestoreNutritionBackend`; only the pure payload function is tested, the end-to-end step runs in epic QA.
    location: >-
      lib/data/firestore/nutrition/firestore_nutrition_backend.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** Ăn uống is on and has a store, but nobody can add a person: the "Thêm người" button opens a "Sắp có" screen and the Cá nhân tab shows no targets.

**Approach:** Add the profile form S66 (create, edit, soft-delete, restore, new stretch) with the `nutrition_profile` consent, the Cá nhân tab with the Mục tiêu card from `energyPlan`, a live `intake-card` preview in the form, restore of deleted profiles in S70, and the one-time "your profile was created by someone" sheet.

## Boundaries & Constraints

**Always:** Read spine AD-35 and `docs/riverpod-guide.md`. Domain pure Dart with `Result<T, Failure>`; only `lib/data/` talks to Firebase. Derived targets come from `energyPlan` in a provider (never in `build`, never stored). Writes go use case → `NutritionWriter`; `recordConsent` (`nutrition_profile`, `subject_profile_id`, `subject_is_self`) first, then the profile carries its `consent_id`; both need the network. Ranges of AD-35: name ≤ 40, age 10–100, height 100–250, weights 20–300, weeks 1–104, min kcal 800–3000, tolerance 0–50, protein 0.5–3, fat 10–50. At most 10 live profiles, one per member (checked in the use case). Owner and unlocked recorder write; viewer and locked recorder have no edit button, even on their own profile. UI strings in ARB `vi` + `en`; icons `Symbols.*_rounded`; no health data (names, body numbers) in logs, errors or the seen-sheet key.

**Never:** No weigh-in UI, Foods, import, Today (Stories 21.5 to 21.8, 22.x): weight, deficit and 7-week cards show an empty state. No Android/web automation run, no full suites, no Linux goldens (batch mode).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Create | owner/recorder, online, valid, consent ticked | `recordConsent` then profile written with `consent_id`; Cá nhân shows its targets | `Failure` → snackbar, nothing written |
| No consent ticked | box clear | Lưu disabled / field error | none |
| Offline | no network | "Cần mạng để lập hồ sơ", Lưu disabled for create | none |
| Out of range | e.g. age 5 | field error in place, no write | none |
| 11th profile / member already has one | state | error in place, no write | none |
| Edit | existing profile, even offline | update written; every device sees the new target | `Failure` → snackbar |
| New stretch | a weigh-in exists | confirm; start day and start weight = latest weigh-in | hidden without weigh-in |
| Delete | DangerZone | soft delete, Undo; restore from S70 within 30 days | after 30 days `ConflictFailure` |
| Viewer / locked recorder | any profile | no "Sửa hồ sơ", no "Thêm người" | none |
| Linked member, first open | profile made by someone else | one-time sheet "Đã hiểu" / "Xem hồ sơ", remembered per device | none |

</intent-contract>

## Code Map

- `lib/domain/nutrition/nutrition_repository.dart` -- `recordConsent` gains optional `subjectProfileId`, `subjectIsSelf`
- `lib/domain/nutrition/profile_rules.dart` (new) -- ranges, `maxNutritionProfiles`, `profileIssues`
- `lib/domain/nutrition/profile_use_cases.dart` (new) -- create, update, delete, restore, new stretch; model on `enable_nutrition.dart`
- `lib/data/firestore/nutrition/firestore_nutrition_backend.dart`, `lib/data/memory/memory_nutrition.dart` -- consent payload for `nutrition_profile`
- `lib/presentation/nutrition/` -- providers (state, profiles, plan per profile), `nutrition_profile_form_screen.dart` (S66), `nutrition_targets_card.dart`, Cá nhân tab in `meals_screen.dart`, S70 restore list in `nutrition_settings_screen.dart`, seen sheet
- `lib/app/router.dart` -- `people/new` and `people/:id` replace the "Sắp có" screen
- `lib/l10n/app_{vi,en}.arb` -- `mealsProfile*`, `mealsTargets*`
- `test/domain/nutrition/`, `test/presentation/nutrition/`, `integration_test/app_test.dart` -- tests, goldens (Windows)

## Tasks & Acceptance

**Execution:**
- Domain rules and use cases, backend consent payload (Firestore and memory) -- FR-73, CR-12, AD-35
- Providers, S66, targets card, Cá nhân tab, S70 restore, seen sheet, routes, ARB -- UX-DR518, 519, 529
- Tests -- unit (rules, use cases, provider, payload), widget (S66 consent, range, offline, viewer; tab), goldens `nutrition_profile_form_compact` (+ `_200`), `nutrition_targets_compact` (+ `_dark`), `nutrition_targets_expanded`, `integration_test` step with `takeScreenshot` ("meals_profile_form", "meals_targets")

**Acceptance Criteria:**
- Given the module is on, when the owner fills S66 and ticks consent online, then the consent is recorded, the profile is saved and Cá nhân shows ★ target and the other numbers.
- Given a profile, when the owner edits it offline, then the change shows at once and syncs later.
- Given a viewer, when they open Cá nhân, then they read the Mục tiêu card without edit buttons.
- Given any window size or 200% text, when S66 or the card shows, then nothing overflows.

## Spec Change Log

## Review Triage Log

### 2026-12-14 — Review pass
- verdicts: about 30 findings (3 layers, many duplicates; intent-alignment layer skipped) — high 0, medium 4, low 6, false 2, maybe-false 0
- findings:
  - `[medium]` `[patch]` restore ignored the 10-profile limit and one-profile-per-member — fixed: `restore(existing:)` returns `ConflictFailure`; tests added
  - `[medium]` `[patch]` consent box stayed ticked after the link (and so the wording) changed — fixed: changing the link clears it; test added
  - `[medium]` `[patch]` stale `_linkedMembershipId` after the member got a profile elsewhere — fixed: reset in build when no longer linkable
  - `[medium]` `[patch]` Undo of a delete used the unmounted form's context and dropped failures — fixed: container, messenger and l10n captured, failure shown
  - `[low]` `[patch]` "0 days left" in the S70 restore list — fixed: rounded up
  - `[low]` `[patch]` duplicate `mealsTargetsDailyKey` on card and preview — fixed: preview has `mealsPreviewDailyKey`
  - `[low]` `[patch]` no tests of the discard dialog and of the shared_preferences seen store — added
  - `[low]` `[defer]` Firestore adapter subject forwarding untested — see `deferred`
  - `[low]` `[reject]` orphan consent per retry — each consent is a real user act; the Command needs a new profile id per attempt and the record is harmless
  - `[low]` `[reject]` consent not withdrawn on soft delete — a restore within 30 days keeps the same consent; hard delete is Story 21.x purge
  - `[low]` `[reject]` stale `_stored` after a remote delete — `update` already refuses a deleted stored profile; the form shows "gone" from the live state
  - `[low]` `[reject]` Rules do not enforce the cap and one-per-member — the spine puts them in the use case (AD-35)
  - `[low]` `[reject]` name length by UTF-16 units, seen-store race and scope, sheet over another screen, integration step skipped on CI web, a11y wording — negligible or same as Story 21.3 behaviour
  - `[false]` `[reject]` `createdBy` is dropped on update — the writer stamps it only on create and update does not write it
  - `[false]` `[reject]` form spins forever with the module off — the route is only reached from the module frame; the module-off case shows S70

## Auto Run Result

Status: done

- Summary: profile form S66 (create with `nutrition_profile` consent, edit offline, soft-delete with Undo, new stretch from the latest weigh-in, member picker "Gắn với", live intake preview), Cá nhân tab with the Mục tiêu card and empty cards, restore list in S70, one-time sheet for a linked member, ARB `vi` + `en`, goldens (Windows), integration step.
- Files: `lib/domain/nutrition/` (`profile_rules.dart`, `profile_use_cases.dart`, `nutrition_seen_store.dart`), data adapters (consent payload, memory, shared_preferences seen store), `lib/presentation/nutrition/*`, router, bootstrap, ARB, tests under `test/` and `integration_test/app_test.dart`.
- Review: 7 patches (4 medium, 3 low), 1 deferred, the rest rejected (reasons above). Follow-up review recommended: false (four medium patches, but all small and covered by new tests).
- Verification: tests of the changed files pass (nutrition presentation, domain, data, providers, l10n); `flutter analyze`, format, `check_imports` clean. `integration_test` deferred to epic QA; Linux goldens deferred to epic QA.
- Residual risks: the profile link list shows active members without a profile only; the second-device flow is covered by widget tests only; the integration step returns early on CI web without the built Functions.

## Verification

**Commands:**
- `flutter test` on the changed test files only -- expected: pass
- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart` -- expected: clean
- `flutter test integration_test` -- deferred to epic QA (Android and web automation, Linux goldens)
