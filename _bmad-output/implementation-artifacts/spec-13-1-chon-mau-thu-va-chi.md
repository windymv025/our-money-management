---
title: 'Chọn màu Thu và Chi'
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: '503b80f0564a79abdb4dc509a32c09a01be5310d'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-13-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-1-11-chu-de-mau-deepblue-mac-dinh-va-bo-chon-chu-de.md'
warnings: []
deferred:
  - summary: >-
      Android home-screen widgets and the quick-record notification keep their own native Thu/Chi colours and do not follow the chosen pair.
    evidence: |-
      Widget XML/Kotlin define their own colours; period_totals_widget_sync passes only the colour theme. Spec marks this as note-only.
    location: >-
      android/ widgets, lib/domain/widgets
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Income and Expense colours are fixed tokens (`income`, `income-text`, `expense`, `expense-text`). The family is used to other pairs from Money Manager and cannot change them.

**Approach:** Add a per-user setting `income_expense_colors` on `users/{uid}`: a closed list of preset pairs, picked from a new row "Màu Thu/Chi" in Cài đặt › Hiển thị (S34) that opens a sheet with preview and "Khôi phục mặc định". The chosen pair overrides the four tokens in the theme, so every consumer changes at once with no reload.

## Boundaries & Constraints

**Always:**
- Presets only, no free colour picker. Pair ids are a closed list; the default id (`green_red`) is today's tokens. Missing or unknown stored value → default; never delete the stored value.
- Every non-default pair: text tones (`income-text`, `expense-text`) ≥ 4.5:1 and icon tones (`income`, `expense`) ≥ 3:1 on `surface` and `surface-container-lowest`, light and dark, for every theme in `colorThemes`. Income and Expense tones differ in every pair. The default pair keeps DESIGN's accepted light limits (`acceptedLightLimits`) and is exempt only there.
- Hex values live only in `lib/presentation/theme/design_tokens.dart` (`color_literal_scan_test` stays green). `+`/`−` signs stay; colour is never the only signal.
- Stored per user at `users/{uid}`, single-field merge write like `theme_scheme`; firestore.rules accept only the known ids and are tested. Other members' colours are untouched.
- UI strings only via ARB (`vi`, `en`); Row uses `settings-row`; sheet follows the existing `_pick` radio-sheet pattern.

**Never:** a free colour picker; changing `DESIGN.md` token count (`design_tokens_test` must stay green); storing derived colours; touching category icon styles (Story 4.21 is separate); hardcoding colours in widgets.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Default | no field | `green_red` tokens, row value shows default name | none |
| Pick pair | user taps a pair | theme rebuilt with that pair, saved via merge; Sổ/Home/reports change at once | write refused → `SyncRejectedFailure` reported like other settings |
| Unknown stored id | `income_expense_colors: "zzz"` | default pair used, value left in place | none |
| Reset | tap "Khôi phục mặc định" | default pair applied and saved as the default id | none |
| Rules | create/update with unknown id, non-string, removal, other user | rejected; known ids accepted | n/a |
| Contrast | every pair × every theme × light/dark | thresholds above hold; income ≠ expense | test fails the build |

</intent-contract>

## Code Map

- `lib/domain/settings/user_settings.dart` -- `UserSettings` model (`themeScheme` pattern); add `incomeExpenseColors` (String?), include in ==/hashCode/toString.
- `lib/domain/settings/user_settings_repository.dart` -- port; add `saveIncomeExpenseColors(uid, id)`.
- `lib/data/firestore/firestore_user_settings_repository.dart` -- field const, `userSettingsFrom`, save via `_save` merge.
- `lib/presentation/settings/settings_controller.dart` -- add `setIncomeExpenseColors`.
- `lib/presentation/theme/design_tokens.dart` -- only file allowed hex; add the preset pair table (ids, 4 tones light + 4 dark each).
- `lib/presentation/theme/app_colors.dart` -- `withColorScheme` leaves meaning tokens alone; add `withIncomeExpensePair`.
- `lib/presentation/theme/app_theme.dart:77` -- `buildAppTheme` gets a pair parameter.
- `lib/presentation/theme/color_theme_provider.dart` -- add `appIncomeExpensePair` provider; `lib/app/app.dart:134` passes it to both themes.
- `lib/presentation/settings/settings_screen.dart:173` -- new `SettingsRow` after `_ColorThemeRow` (key `settings-income-expense-colors`); `settings_row.dart`, `settings_choice_row.dart`, `_pick` for the sheet pattern.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- strings (row label, sheet title, pair names, reset, preview labels).
- `firestore.rules` (`match /users/{uid}`, `settingKeys()`, `validValue`, header comment "these five fields") and `test/rules/firestore.test.ts:413` (`theme_scheme` tests to mirror).
- `test/support/fake_user_settings_repository.dart` -- every `UserSettings(...)` copy must carry the new field.
- `test/presentation/theme/contrast_test.dart` -- loops `colorThemes`; add pair × theme × brightness; `color_themes_test.dart:142` meaning tokens unchanged by `withColorScheme`.
- Consumers read via `context.appColors` already (money_text, summary_strip, day_group_header, period_card, trend_tab, category_chart, budget_bar …); audit `lib/` for any direct use of `lightColorTokens`/`darkColorTokens` income/expense lookups and for Android widget code that should follow (note only if found).

## Tasks & Acceptance

**Execution:**
- `lib/presentation/theme/design_tokens.dart` -- add 5 presets (ids: `green_red` default = existing tokens, `blue_red`, `red_green`, `teal_orange`, `blue_orange`), tune non-default tones to pass contrast -- closed list with hex in one file.
- `lib/presentation/theme/app_colors.dart`, `app_theme.dart`, `color_theme_provider.dart`, `lib/app/app.dart` -- apply the pair to the theme, resolved from `UserSettings` -- immediate global change.
- `lib/domain/settings/*`, `lib/data/firestore/firestore_user_settings_repository.dart`, `settings_controller.dart` -- store/read/write the field -- sync per user.
- `lib/presentation/settings/` -- new row + sheet with preview `+5.000.000 ₫` / `−392.000 ₫` in light and dark, selection list, "Khôi phục mặc định" -- AC 1.
- ARB vi/en -- strings -- l10n rule.
- `firestore.rules` + `test/rules/firestore.test.ts` -- validate ids, tests for create, update, invalid values, removal, other user.
- Tests (unit/widget): user_settings, repository, controller, provider/theme (pair applied, unknown id → default), contrast for all pairs × themes × modes, settings row/sheet widget test (pick, reset, preview, 200% text), golden of the sheet (Windows only). Extend `integration_test/` with a step that picks a pair and checks an amount changes colour (analyze only, not run).

**Acceptance Criteria:**
- Given Cài đặt › Hiển thị, when opening "Màu Thu/Chi", then a sheet lists preset pairs with preview in both modes and a reset action; no free picker.
- Given a pair is chosen, when applied, then `income`/`income-text`/`expense`/`expense-text` change at once in Sổ, Home, reports and charts without reload, saved in `users/{uid}`, other members unchanged.
- Given any pair, theme and mode, then contrast thresholds hold and income ≠ expense; `+`/`−` still shown.

## Spec Change Log

## Review Triage Log

## Design Notes

`UserSettings.incomeExpenseColors` is kept as stored (String?) like `themeScheme`; a resolver maps unknown/null to the default pair. The default pair must equal the existing DESIGN tokens so `design_tokens_test` and goldens do not move for users who never choose.

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `flutter test <changed test files>` -- expected: pass (batch mode: no full suite)
- `node --test --test-concurrency=1 firestore.test.ts` inside `test/rules/` against the running Emulator -- expected: pass
- `dart run tool/check_imports.dart` and `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: pass
- Automation tests (`integration_test`): deferred to epic QA

**Manual checks (if no CLI):**
- Row appears under Hiển thị after the colour-theme row; picking a pair changes amount colours immediately.

## Review Triage Log (pass 1, 2026-12-10)

- verdicts: 4 layers reported ~25 findings — patches 2, deferred 1, rest rejected
- `[medium]` `patch` expanded-window dialog branch untested — added widget test at 1280x800 (pick, reset, close)
- `[low]` `patch` default pair contrast untested — added test (income icon on surface/lowest in light is an accepted limit, same green icon)
- `[medium]` `defer` Android widgets / notification do not follow the pair — native colours, spec marks note-only
- `[low]` `reject` unknown stored id leaves reset disabled — an unknown id only comes from a newer app version; fix adds branches; the value is left in place by design
- `[low]` `reject` preview uses default-theme surfaces, id duplication across rules/Dart/TS, name-switch fallback, extra rules/golden/test-coverage suggestions — cosmetic or negligible, fix is more than a direct correction
- `[false]` `reject` integration test compares the dark tones in light mode — the run is already in dark mode (earlier step sets Dark)
- `[false]` `reject` empty triage log / status in-progress — process state, now filled

## Auto Run Result

Status: done

- Summary: per-user `income_expense_colors` setting with five preset pairs (green_red default, blue_red, red_green, teal_orange, blue_orange), theme override, S34 row + sheet with light/dark preview and reset, rules and tests.
- Files: design_tokens.dart (pairs), app_colors/app_theme/color_theme_provider/app.dart (theme wiring), domain/data/controller for the field, settings_screen + income_expense_colors_sheet.dart (UI), ARB vi/en, firestore.rules + rules tests, Dart tests, Windows goldens, integration step.
- Review: 2 patches applied, 1 deferred (native widgets), the rest rejected as above.
- Follow-up review recommended: false.
- Verification: flutter analyze clean; dart format clean; changed Flutter tests and all of test/presentation/settings, theme and app pass; firestore.test.ts passes (238); integration test deferred to epic QA.
- Residual risks: Linux goldens left to epic QA; native widgets keep default colours.
