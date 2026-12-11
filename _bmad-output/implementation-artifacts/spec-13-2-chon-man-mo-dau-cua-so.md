---
title: 'Chọn màn mở đầu của Sổ'
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: 'ea19ccec1cff827ddb9d904237e2e38210cb0cfe'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-13-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-13-1-chon-mau-thu-va-chi.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The Sổ tab always opens on "Ngày". A user who lives in the calendar must switch every session.

**Approach:** Add a per-user setting `book_opening_view` (`day` | `calendar`) on `users/{uid}`, picked from a new "Màn mở đầu của Sổ" row in Cài đặt › Hiển thị (S34). The first time the Sổ tab opens in a session, the `view-switcher` starts on the chosen view.

## Boundaries & Constraints

**Always:**
- Closed list of two values; default `day`. Missing or unknown stored value → `day`; the stored value is never deleted.
- Applied once per session (and again after another household opens), only on the untouched default choice, so a later switch by the user is never overridden. Changing the setting during a session does not move the Sổ the user already opened.
- No effect on expanded windows (S14 has no switcher).
- Stored like `theme_scheme`: single-field merge write; `firestore.rules` accept only the two ids and are tested. Row uses `settings-row` and the existing `_pick` radio sheet. UI strings only via ARB (`vi`, `en`).

**Never:** other views (Tuần, Tháng, Tổng kết, Notes) as choices; storing the session's choice; changing `BookChoice` defaults.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Default | no field | Sổ opens on Ngày; row shows "Ngày" | none |
| Calendar | `calendar` | first open of Sổ on a compact window shows Lịch | none |
| Unknown id | `"zzz"` | behaves as Ngày, value left in place | none |
| Second open | user switched to Tuần, left, came back | stays on Tuần | none |
| Expanded | `calendar`, desktop window | S14 table, mode stays Ngày | none |
| Rules | create/update with other id, non-string, removal, other user | rejected; `day`/`calendar` accepted | n/a |

</intent-contract>

## Code Map

- `lib/domain/settings/user_settings.dart` -- add `BookOpeningView` enum (`wireName`, `fromWire`) and `UserSettings.bookOpeningView` (==, hashCode, toString).
- `lib/domain/settings/user_settings_repository.dart`, `lib/data/firestore/firestore_user_settings_repository.dart` -- `saveBookOpeningView`, field const, `userSettingsFrom`.
- `lib/presentation/settings/settings_controller.dart` -- `setBookOpeningView`.
- `lib/presentation/settings/settings_screen.dart` -- row `settings-book-opening-view` after the income/expense colours row, `_pick`.
- `lib/presentation/book/book_providers.dart` -- `BookSelection.applyOpeningView`, once-per-session flag reset in `build`.
- `lib/presentation/book/book_screen.dart` -- `BookBody` applies it on first mount (not on expanded).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- row label.
- `firestore.rules` (`settingKeys`, `validValue`, create/update, comment) and `test/rules/firestore.test.ts`.
- `test/support/fake_user_settings_repository.dart` -- every `UserSettings(...)` copy carries the field; new method.

## Tasks & Acceptance

**Execution:**
- Domain, data, controller, fake repo -- store/read/write the field -- sync per user.
- `book_providers.dart`, `book_screen.dart` -- apply the opening view once per session -- AC.
- `settings_screen.dart`, ARB -- row and sheet -- AC.
- `firestore.rules` + rules tests -- validate ids.
- Tests: user_settings, repository, controller, BookSelection (apply once, not over user choice, default), BookBody widget (calendar on open, expanded ignored), settings row widget test, rules test; extend `integration_test/app_test.dart` (analyze only).

**Acceptance Criteria:**
- Given Cài đặt › Hiển thị › "Màn mở đầu của Sổ", when choosing Ngày or Lịch, then it is saved in `users/{uid}`, default Ngày.
- Given Lịch is chosen, when the Sổ tab opens for the first time in a session on a compact window, then the `view-switcher` is on Lịch; on desktop nothing changes.

## Spec Change Log

## Review Triage Log

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `flutter test <changed test files>` -- expected: pass (batch mode: no full suite)
- `node --test --test-concurrency=1 firestore.test.ts` inside `test/rules/` against the running Emulator -- expected: pass
- `dart run tool/check_imports.dart` and `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: pass
- Automation tests (`integration_test`): deferred to epic QA

## Auto Run Result

Status: done

- Summary: per-user `book_opening_view` (`day` | `calendar`) on `users/{uid}`; row "Màn mở đầu của Sổ" in S34; `BookBody` applies it once per session (after settings load, not on expanded windows) via `BookSelection.applyOpeningView`; rules and tests.
- Review: per-story review layers skipped in batch mode (the epic review is the single pass).
- Verification: flutter analyze clean; changed Flutter tests pass; `firestore.test.ts` passes (242); Windows goldens `settings_compact` and `sign_out_dialog_compact` updated; integration test step added, deferred to epic QA.
- Residual risks: Linux goldens left to epic QA.
