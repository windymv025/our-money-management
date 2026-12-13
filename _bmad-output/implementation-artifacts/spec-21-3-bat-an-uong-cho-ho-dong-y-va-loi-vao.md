---
title: 'Story 21.3: Bật Ăn uống cho Hộ, đồng ý và lối vào'
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: '37e2ef0d63074f890cb1a40ecb75355932480c1d'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
warnings: ['oversized']
deferred:
  - summary: >-
      The Firestore adapter's `recordConsent` and `setEnabled` error mapping has no unit test.
    evidence: |-
      The repo has no fake Firestore or Functions; only the pure helpers are tested, the success path runs in the epic QA integration test.
    location: >-
      lib/data/firestore/nutrition/firestore_nutrition_backend.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** The Ăn uống store and Rules exist (Story 21.2), but nobody can turn the module on, there is no consent screen and no entry in the hub or module frame.

**Approach:** Add the hub row "Ăn uống" (owner while off, every member while on), S70 with the owner's switch, the health-data consent screen (`recordConsent` `nutrition`, then `settings/nutrition`), and the module frame (tabs Hôm nay · Đi chợ · Cá nhân, overflow menu, empty states) under `/household/meals`.

## Boundaries & Constraints

**Always:** Read spine AD-35 and `docs/riverpod-guide.md` first. Domain pure Dart with `Result<T, Failure>`; only `lib/data/` talks to Firebase. UI strings only through ARB `vi` + `en`. Icons `Symbols.*_rounded`. Calm Layers widgets (`GroupedList`/`SettingsRow`, `PrimaryTabs`, `EmptyState`). The owner writes `settings/nutrition` (`enabled`, `consent_id`); turning off keeps `consent_id` and deletes nothing. Enabling needs the network; consent is asked only while `settings/nutrition.consent_id` is missing (the policy text version is the app's consent policy version, so a changed text goes through the existing consent re-ask). No health data in logs or errors.

**Never:** No profile, Food, import or Today content (Stories 21.4 to 21.8): the three tabs show only the empty state; "Nhập từ Excel", "Thêm người" and "Thực phẩm" open a short "Sắp có" screen that those stories replace. No Android/web automation run, no full suites, no Linux goldens (batch mode).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| First enable | owner, no `consent_id`, online | consent screen; "Đồng ý và bật" → `recordConsent` then `settings/nutrition {enabled: true, consent_id}`; module opens on Hôm nay | `Failure` → snackbar, stays off |
| Re-enable | owner, `consent_id` kept | switch writes `enabled: true`, no consent screen | `Failure` → snackbar |
| Offline enable | owner, offline | "Đồng ý và bật" disabled with "Cần mạng để bật Ăn uống" | none |
| "Để sau" | consent screen | back, stays off | none |
| Module off | recorder / viewer | no hub row | none |
| Module on | any member | hub row opens the remembered tab | none |
| Disable | owner switch off | row and module hidden on every device | `Failure` → snackbar |
| Viewer / locked recorder | module on | ⋮ has no "Nhập từ Excel"; empty state without "Nhập từ Excel" and "Thêm người"; S70 read-only | none |

</intent-contract>

## Code Map

- `lib/domain/nutrition/nutrition_repository.dart` -- `NutritionBackend` gains `recordConsent` and `setEnabled`
- `lib/domain/nutrition/enable_nutrition.dart` (new) -- `enableNutrition` / `disableNutrition` use cases
- `lib/data/firestore/nutrition/firestore_nutrition_backend.dart` -- callable `recordConsent`, `settings/nutrition` merge write; model on `firestore_ai_connections_repository.dart` (`_call`, `mcpConsentPayload`, `mayReachCommands`)
- `lib/data/memory/memory_nutrition.dart` -- memory adapter of the two methods
- `lib/app/bootstrap.dart` -- pass connectivity to the backend
- `lib/presentation/shell/app_destination.dart`, `lib/presentation/household/household_hub.dart`, `lib/presentation/shell/destination_page.dart` (`HubLinkRow`) -- `meals` destination after `events`, hub row rule
- `lib/app/router.dart` -- `AppRoutes.meals*`, hub child routes
- `lib/presentation/nutrition/` (new) -- providers, S70, consent screen, module frame, "Sắp có" screen
- `lib/l10n/app_{vi,en}.arb` -- strings
- `test/...`, `integration_test/nutrition_enable_test.dart` -- tests, goldens (Windows)

## Tasks & Acceptance

**Execution:**
- `lib/domain/nutrition/`, `lib/data/...` -- ports, Firestore and memory adapters -- AD-35, consent
- `lib/presentation/nutrition/`, router, hub -- screens and entry -- UX-DR510, 511, 525
- ARB `vi` + `en` -- strings
- Tests -- unit (use cases, backend payload), widget (hub, S70, consent, frame, roles, offline), goldens `nutrition_settings_compact`, `nutrition_consent_compact` (+ `_dark`, `_200`), `nutrition_shell_expanded`, layout stress, `integration_test` with `takeScreenshot` ("meals_consent", "meals_empty")

**Acceptance Criteria:**
- Given the module is off, when the owner opens the hub, then "Ăn uống" (`Symbols.restaurant_rounded`) follows Đám tiệc; recorder and viewer do not see it.
- Given the owner turns the switch on the first time, when they accept the consent screen online, then `recordConsent` runs, `settings/nutrition {enabled: true, consent_id}` is written and the module opens on an empty Hôm nay.
- Given consent was given before, when the switch turns on again, then no consent screen shows.
- Given the module is on, when any member opens it, then the frame has the tabs, the ⋮ menu and routes of UX-DR511, and the tab is remembered in the session.
- Given any window size or 200% text, when S70 or the consent screen shows, then nothing overflows.

## Spec Change Log

## Review Triage Log

### 2026-12-14 — Review pass
- verdicts: about 35 findings (many duplicates) from 4 layers — high 0, medium 4, low 6, false 3, maybe-false 0
- findings:
  - `[medium]` `[patch]` consent asked again while `settings/nutrition` still loads — fixed: the switch and `enableMeals` do nothing until the settings are read; tests added
  - `[medium]` `[patch]` re-enable with a kept consent hangs offline — fixed: enabling needs the network in both adapters; tests added
  - `[medium]` `[patch]` no test of turning off, of its failure, nor of the policy version and locale sent — widget tests added; integration step 5 now reads `settings/nutrition` over REST
  - `[low]` `[patch]` consent screen repeats one sentence in title and body — ARB `vi` and `en` reworded, goldens updated
  - `[low]` `[defer]` Firestore adapter error mapping untested — see `deferred`
  - `[medium]` `[reject]` consent route open to non-owners — the `recordConsent` Command needs `manage_members` for `nutrition`, so no orphan record is written
  - `[low]` `[reject]` child routes (foods, import, new person) ignore the module state and role — placeholders until Stories 21.4 to 21.6, which own their gates
  - `[low]` `[reject]` double tap on the switch pushes the consent screen twice — rare, harmless (the accept button has its own busy state)
  - `[low]` `[reject]` S70 flashes while settings load, remembered tab not set by a deep link — brief and cosmetic; the first Firestore snapshot comes from the cache
  - `[low]` `[reject]` stress test is one case per size, owner only — a failure still names locale and size
  - `[false]` `[reject]` memory and Firestore adapters disagree on `edited_at` — Rules allow only `enabled`, `consent_id`, `ai_enabled`, `server_updated_at` on this document
  - `[false]` `[reject]` locked owner could edit — `can()` already passes `writeLocked`; a locked recorder is tested
  - `[false]` `[reject]` integration flow should be a separate file — the web CI target is `app_test.dart`, the flow runs there
  - `[low]` `[reject]` re-ask on a changed text version, second-device integration check, AI or data-location lines in the consent text — the spec fixes consent by `consent_id` (the app's policy re-ask covers a new version); roles are covered by widget tests; wording is the story's

## Auto Run Result

Status: done

- Summary: hub row "Ăn uống" (owner while off, every member while on), S70 with the owner's switch, the health-data consent screen (`recordConsent` `nutrition`, then `settings/nutrition`), the module frame with three tabs, menu and empty states under `/household/meals`, role gating, ARB `vi` + `en`, goldens (Windows), layout stress, integration step.
- Files: `lib/domain/nutrition/` (ports, `enable_nutrition.dart`), `lib/data/firestore/nutrition/firestore_nutrition_backend.dart`, `lib/data/memory/memory_nutrition.dart`, `lib/presentation/nutrition/*`, router, hub, `app_destination.dart`, ARB, tests under `test/` and `integration_test/app_test.dart`.
- Review: 4 patches applied (3 medium, 1 low), 1 deferred, the rest rejected (reasons above). Follow-up review not recommended.
- Verification: story tests pass (nutrition widget, domain, data, goldens, layout stress group, hub and shell tests); `flutter analyze`, format, `check_imports` clean. `integration_test` deferred to epic QA; Linux goldens (also the changed hub ones) deferred to epic QA.
- Residual risks: the second-device check of the story (a recorder sees the hub row appear) is covered by a widget test only; the Firestore adapter has no Emulator contract test; "Thực phẩm", "Nhập từ Excel" and "Thêm người" open a "Sắp có" screen until Stories 21.4 to 21.6.

## Verification

**Commands:**
- `flutter test` on the changed test files only -- expected: pass
- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart` -- expected: clean
- `flutter test integration_test` -- deferred to epic QA (Android and web automation, Linux goldens)
