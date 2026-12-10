---
title: 'Xoá lịch sử gợi ý ghi chú'
type: 'feature'
created: '2026-12-11'
status: 'done'
baseline_revision: '9d7c771'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-13-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-13-3-do-trong-suot-widget.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Old or mistyped notes keep appearing under the Ghi chú field of S11, and nothing lets the user clear them. The Rules refuse any client delete, and the background harvester would rebuild every suggestion from the notes already on transactions.

**Approach:** A row "Xoá gợi ý ghi chú" in Cài đặt › Hiển thị opens a confirm dialog (it says only the user's own suggestions go, not notes on transactions). On confirm the client first writes a marker `note_suggestions_cleared_at` on `users/{uid}`, then deletes the user's `note_suggestions`. The harvester ignores transactions edited at or before the marker, so suggestions restart only from notes used afterwards.

## Boundaries & Constraints

**Always:**
- Only `users/{uid}/note_suggestions` of the signed-in user is deleted (all households of that user); other members' suggestions and transaction notes stay.
- Marker written first (single-field merge like `theme_scheme`; Rules accept only a timestamp, never removed); then deletes in batches of ≤ 500, offline-first (commit not awaited), errors reported by code only (AD-15).
- Rules: owner may delete a suggestion while the account is not deleted; marker valid only as a timestamp; both tested.
- The harvester starts a run only once the marker is known; an unknown or missing marker means no cut-off. UI strings via ARB (`vi`, `en`); row uses `settings-row`.
- Failure to write the marker or delete shows the usual save-failure snackbar.

**Never:** touching ledger data or `LedgerWriter`; deleting other users' data; logging notes.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Confirm | user has suggestions | marker set, all own docs deleted, field suggests nothing until new notes | none |
| Cancel | dialog dismissed | nothing written | none |
| Old notes | transaction `editedAt` ≤ marker | not harvested again | none |
| New note | `editedAt` > marker | harvested as usual | none |
| Failure | write refused | snackbar | reported with code only |
| Rules | other user deletes, deleted account, bad marker type | rejected | n/a |

</intent-contract>

## Code Map

- `lib/domain/transactions/note_suggestion_repository.dart` -- add `watchClearedAt`, `clear`.
- `lib/data/firestore/firestore_note_suggestion_repository.dart`, `lib/data/memory/memory_note_suggestion_repository.dart` -- implement.
- `lib/domain/transactions/note_suggestions.dart` -- `harvestNoteSuggestions(clearedAt:)`.
- `lib/domain/transactions/note_suggestion_harvester.dart` -- wait for and apply the marker.
- `lib/presentation/settings/settings_screen.dart`, `settings_controller.dart` -- row `settings-clear-note-suggestions`, confirm dialog, `clearNoteSuggestions`.
- `lib/l10n/app_vi.arb`, `app_en.arb`; `firestore.rules`, `test/rules/firestore.test.ts`.

## Tasks & Acceptance

**Execution:**
- Repository, adapters, harvest function and harvester -- as in Code Map.
- Settings row, dialog, controller, ARB.
- `firestore.rules` + rules tests.
- Tests: harvest (cut-off), harvester (waits for marker, ignores old), memory/Firestore repository, settings screen (cancel, confirm), rules; extend `integration_test/app_test.dart` (analyze only).

**Acceptance Criteria:**
- Given Cài đặt › "Xoá gợi ý ghi chú", when the user confirms, then their `note_suggestions` are deleted, other members' are not, and S11 suggests again only from notes used afterwards.
- Given the dialog, then its text says only own suggestions are cleared, not notes on transactions.

## Spec Change Log

## Review Triage Log

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `flutter test <changed test files>` -- expected: pass (batch mode: no full suite)
- `node --test --test-concurrency=1 firestore.test.ts` inside `test/rules/` -- expected: pass
- `dart run tool/check_imports.dart` and `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: pass
- Automation tests (`integration_test`): deferred to epic QA (step added to `integration_test/app_test.dart`; `flutter analyze` only)

## Auto Run Result

Status: done

- Summary: row "Xoá gợi ý ghi chú" in S34 with a confirm dialog (own suggestions only). `NoteSuggestionRepository.clear` writes the cut-off `note_suggestions_cleared_at` on `users/{uid}` in the first batch with the deletes (all paged IDs, batches of 500, offline-first). The harvester waits for the cut-off and ignores transactions edited at or before it, so suggestions restart only from later notes. Rules: owner may delete suggestions; the cut-off must be a timestamp.
- Review: per-story review layers skipped in batch mode (the epic review is the single pass).
- Verification: flutter analyze clean; changed Flutter tests pass (settings, harvester, harvest, field, providers); `firestore.test.ts` passes (251); check_imports OK; Windows golden of S34 updated; integration test deferred to epic QA.
- Residual risks: the cut-off uses the device clock against `editedAt`; a badly skewed clock could hide or re-show a few notes. Firestore adapter `clear` is not covered by a unit test (needs the Emulator; the integration step checks the cut-off).
