---
title: 'Story 21.2: Kho Ăn uống, đồng bộ và Rules'
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: '9aab0ee11cdf9ed30555877a521c2cb4609aea16'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
warnings: ['oversized']
deferred:
  - summary: >-
      A document that fails to decode is skipped, so the hourly count reconcile never matches and re-reads the collection.
    evidence: |-
      NutritionFeed.apply skips null decodes; count differs from the server. Real but only with newer-schema or corrupt documents.
    location: >-
      lib/data/firestore/nutrition/nutrition_feed.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** The Ăn uống entities of Story 21.1 cannot be saved, synced or protected yet: there is no write port, no store, no Rules and no consent purpose for the five new collections (AD-35).

**Approach:** Add the `NutritionWriter` and `NutritionRepository` ports, a Firestore adapter with one DTO per collection and a memory adapter, a household `NutritionStore` fed by AD-21 delta listeners, the two `recordConsent` purposes, the Rules with tests for every condition, and the `deleteHousehold` assert. No screen, no ARB string (Story 21.3+).

## Boundaries & Constraints

**Always:** Read spine AD-5, AD-6, AD-12, AD-20 to AD-22, AD-35 first. Only `lib/data/` imports Firebase. Domain returns `Result<T, Failure>`. Document fields as AD-35 lists; AD-12 fields on every write (`write_op`, `edited_at`, `updated_by`, `schema_version`, `write_id`, `created_by`, `created_at`, `server_updated_at`); soft delete (`deleted_at`); restore only inside 30 days. IDs UUID v7 (`newId`), the tick ID UUID v5 `(hid, "nutrition:tick:" + range_key + ":" + food_id)`. DTOs keep unknown fields (like `FieldReader.extra`). Pending state comes from `hasPendingWrites`. A write the server refuses while the app is open returns `Failure`. The five collections sit in the shared part of the household (no private zone), never in `LedgerStore`, `LedgerWriter`, `ledgerVisibility` or `balanceContribution`. Rules never read `settings/nutrition.enabled`. No health data in logs, `audit_log`, error reports.

**Never:** No outbox, edit history or companion record for nutrition. No screens, routes, ARB strings, Excel import, `purgeNutritionProfile` Command (later stories). No Limit on the five listeners. No generated files committed. No emulator start/stop; no full suites, no `integration_test` runs (batch mode).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Offline write | create food while offline | store shows it at once (optimistic), `hasPendingWrites` true | none |
| Two devices tick | A ticks a row, B reads | same tick doc ID, B sees `bought` | none |
| Older edit | `update` with `edited_at` older than stored | refused by Rules; memory adapter ignores it | `Failure` (`SyncRejectedFailure`) |
| Delete profile | profile soft-deleted | its items hidden by `visibleItems` when reading | none |
| Restore | delete then restore ≤ 30 days / > 30 days | restore ok / refused | `Failure` |
| Viewer self-write | Người xem with a linked profile | may update `status`/`quantity` of own items, create unplanned eaten manual item, write own weights | all else refused |
| Consent | `nutrition` by owner; `nutrition_profile` by owner or editor | `consents/{id}` written, `consent_id` returned | wrong role / missing field → HttpsError |

</intent-contract>

## Code Map

- `lib/domain/nutrition/*.dart` -- Story 21.1 entities (`NutritionFood`, `NutritionProfile`, `MealPlanItem`, `WeightEntry`, `ShoppingTick`, `NutritionSettings`) and pure functions; read-only except new files below
- `lib/domain/nutrition/nutrition_writer.dart`, `nutrition_repository.dart`, `nutrition_store.dart` (new) -- ports, change types, pure state with optimistic merge, `visibleItems`
- `lib/data/firestore/nutrition/` (new) -- five DTOs + `nutrition_fields.dart`, `FirestoreNutritionWriter`, `FirestoreNutritionRepository` (delta listeners, marks via `SyncMarks`)
- `lib/data/memory/memory_nutrition.dart` (new) -- memory adapter of both ports
- `lib/data/firestore/ledger_writer/ledger_fields.dart` -- `LedgerFields`, `WriteStamp`, `FieldReader`, `serverTime`, `firestoreData` reuse
- `lib/data/firestore/sync/{firestore_ledger_source,sync_marks,firestore_values}.dart` -- AD-21 pattern to mirror (mark key `ledgerMarkKey`)
- `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart` -- `commitPlannedWrites` pattern
- `lib/app/providers.dart` -- add `NutritionStore` provider, `@Riverpod(keepAlive: true)`, one per household
- `functions/src/commands/record_consent.ts`, `functions/test/record_consent.test.ts` -- add purposes `nutrition`, `nutrition_profile`
- `functions/test/delete_household.test.ts` -- add assert for the five collections and `settings/nutrition`
- `firestore.rules`, `test/rules/nutrition.test.ts` (new), `test/rules/roles.ts` -- Rules and tests; model on the `events` / `event_guests` rules (~line 2072)
- `test/domain/nutrition/`, `test/data/...` -- unit and contract tests; shared contract suite runs on memory and Emulator

## Tasks & Acceptance

**Execution:**
- `lib/domain/nutrition/` -- ports, changes, store state, pure merge helpers -- AD-35
- `lib/data/firestore/nutrition/` -- DTOs, writer, repository -- AD-12, AD-20, AD-21
- `lib/data/memory/memory_nutrition.dart` -- memory adapter -- contract tests
- `lib/app/providers.dart` -- `NutritionStore` provider (listens only while `settings/nutrition.enabled`; cancel on disable, household change, leave)
- `functions/src/commands/record_consent.ts` + tests -- two purposes, roles, missing fields, `audit_log` free of names and numbers
- `firestore.rules` + `test/rules/nutrition.test.ts` -- every condition of the story (read, owner/editor write, self-write exception, rejects, consent checks, `settings/nutrition`)
- `functions/test/delete_household.test.ts` -- hard delete of the new collections
- Tests -- contract: offline write shows at once, device B sees tick, older `edited_at` ignored, deleted profile hides items, restore within 30 days

**Acceptance Criteria:**
- Given the ports, when a food, profile, item, weight or tick is created, updated, soft-deleted or restored (offline too), then the adapter writes the full AD-12 field set, keeps unknown fields, and the store shows it at once.
- Given `settings/nutrition.enabled`, when it turns false or the household changes, then the five listeners are cancelled.
- Given `recordConsent` with `nutrition` or `nutrition_profile`, when the role is right, then a `consents/{id}` is written and `consent_id` returned; wrong role or missing field fails.
- Given the Rules, when `test/rules/` runs on the Emulator, then every condition of the story has a passing test.
- Given `deleteHousehold`, when it runs, then the five collections and `settings/nutrition` are gone.

## Spec Change Log

## Review Triage Log

### 2026-12-14 — Review pass
- verdicts: 4 layers, about 40 findings (many duplicates) — high 0, medium 3, low 4, false 3, maybe-false 0
- findings:
  - `[medium]` `[patch]` store could open for household B on household A's stale `enabled` — fixed: loading settings count as off, test added
  - `[medium]` `[patch]` NutritionFeed mark and removal logic untested — added `nutrition_feed_test.dart`
  - `[low]` `[patch]` weak asserts in `record_consent.test.ts` — tightened
  - `[low]` `[defer]` undecodable documents break the count reconcile — see `deferred`
  - `[medium]` `[reject]` consent only checked with `exists` — AD-35 and the story say one `exists`; checking purpose, household or uid is outside the intent
  - `[low]` `[reject]` `consent_id` or `membership_id` changeable by an editor — editors are trusted writers; AD-35 sets no immutability
  - `[medium]` `[reject]` listener never restarts after an error — same behavior as the ledger source; the hourly reconcile and the next start cover it
  - `[medium]` `[reject]` rejected batch silent in the store — callers hold `confirmed` and show the snackbar (later stories); the store only drops the optimistic copy
  - `[low]` `[reject]` batches of 10 not atomic, same-ID changes in one plan, planner validation, date strings like 2026-02-31 — Rules are the gate; lookup budget of AD-12
  - `[false]` `[reject]` viewer self-write refused because of null keys — every document is written through the DTO, which always writes all keys
  - `[low]` `[reject]` Firestore writer, backend and repository without an Emulator test — the repo has no fake Firestore; Emulator contract run is left to epic QA
  - `[false]` `[reject]` no revocation path for consent — withdrawal belongs to Story 21.3 and the purge Command
  - `[false]` `[reject]` memory server laxer than the Rules — it is a contract fake of AD-12 only; Rules have their own 46 tests

## Auto Run Result

Status: done

- Summary: ports, Firestore and memory adapters, `NutritionStore` with delta listeners, `recordConsent` purposes, Rules with tests, `deleteHousehold` assert.
- Review: 3 patches applied (2 medium, 1 low), 1 deferred, the rest rejected (reasons above). Follow-up review not recommended.
- Verification: story tests pass (82 Flutter tests; Functions `record_consent` 39, `delete_household` 24; Rules `nutrition.test.ts` 46); `flutter analyze`, format, `check_imports` clean. `integration_test` deferred to epic QA.
- Residual risks: Firestore adapter has no Emulator contract test; two devices creating one tick at once keep the first `bought` value.

## Verification

**Commands:**
- `flutter test test/domain/nutrition test/data` (changed files only) -- expected: pass
- `npm --prefix functions run build`, `node --test test/record_consent.test.ts test/delete_household.test.ts` in `functions/` -- expected: pass
- `node --test --test-concurrency=1 nutrition.test.ts` in `test/rules/` -- expected: pass
- `flutter analyze`, `dart run tool/check_imports.dart` -- expected: clean
- `flutter test integration_test` -- deferred to epic QA
