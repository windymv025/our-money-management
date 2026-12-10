---
title: 'Độ trong suốt widget'
type: 'feature'
created: '2026-12-11'
status: 'done'
baseline_revision: 'fbc2deca4a1a562d9bdb1e333694028efe9c00f3'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-13-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-13-2-chon-man-mo-dau-cua-so.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Both Android widgets (quick-record S38, Period totals S39) draw an opaque background, so they clash with the user's wallpaper.

**Approach:** Add a per-user setting `widget_opacity` (whole percent) on `users/{uid}`, picked from a new "Độ trong suốt widget" row in Cài đặt › Hiển thị (S34), shown only where the widgets exist (Android app, `surface.isSupported`; hidden on web). The app writes the value into both widget stores; the native providers apply it as the alpha of the widget background only. Text sits on the background, so the allowed range is bounded so text keeps contrast on any wallpaper.

## Boundaries & Constraints

**Always:**
- Closed list of levels `100, 90, …, widgetMinOpacityPercent` (step 10); default 100 (opaque). Missing, non-integer or out-of-list stored value → 100; the stored value is never deleted.
- `widgetMinOpacityPercent` (80; the contrast test shows 70 fails) is the lowest level at which `on-surface` and `primary` text keep ≥ 4.5:1 and ≥ 3:1 respectively (DESIGN) on the surface blended over the worst backdrop (pure black and pure white), light and dark, for every selectable colour theme; a test proves it, so the list is the largest set that passes.
- Buttons (primary fill, outlined buttons with their surface fill) stay opaque; only the widget background takes the alpha, so button contrast does not change.
- Stored like `theme_scheme`: single-field merge write; `firestore.rules` accept only an int in the closed list and are tested. Row uses `settings-row` and the `_pick` radio sheet. UI strings only via ARB (`vi`, `en`). Store JSON gets `opacity` (percent); older store without it → 100.
- Opacity is not an amount or a name; nothing sensitive reaches the store.

**Never:** a free slider below the minimum; changing palette colours; showing the row on web or when the surface is unsupported.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Default | no field | row shows "100%"; stores carry `opacity: 100` | none |
| Chosen | `70` | both widgets redraw with 70% background alpha | none |
| Unknown | `55`, `"x"`, `5000`, `70.5` | behaves as 100, value left in place | none |
| Web / unsupported | surface unsupported | row not shown | none |
| Old store | JSON without `opacity` | widget opaque | none |
| Rules | create/update with other value, non-int, removal, other user | rejected; list values accepted | n/a |

</intent-contract>

## Code Map

- `lib/domain/settings/user_settings.dart` -- `widgetOpacityPercentFrom`, constants (`widgetMinOpacityPercent`, step, default), `UserSettings.widgetOpacityPercent` (==, hashCode, toString).
- `lib/domain/settings/user_settings_repository.dart`, `lib/data/firestore/firestore_user_settings_repository.dart` -- `saveWidgetOpacity`, field `widget_opacity`, `userSettingsFrom`.
- `lib/presentation/settings/settings_controller.dart`, `settings_screen.dart` -- `setWidgetOpacity`, row `settings-widget-opacity` after the book row, only when `quickRecordSurfaceProvider.isSupported`.
- `lib/domain/widgets/quick_record_widget_data.dart`, `period_totals_widget_data.dart` -- `opacityPercent` field, JSON `opacity` (default 100).
- `lib/presentation/widgets/quick_record_widget_sync.dart`, `period_totals_widget_sync.dart` -- watch the setting, pass it to the data builders.
- `android/.../QuickRecordWidgetProvider.kt`, `PeriodTotalsWidgetProvider.kt` -- read `opacity`, `setInt(background, "setImageAlpha", ...)`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- row label, level value.
- `firestore.rules` (`settingKeys`, `validValue`, create/update, comment), `test/rules/firestore.test.ts`.
- `test/support/fake_user_settings_repository.dart` -- carry the field; new method.
- Contrast helper: `lib/presentation/theme/contrast.dart`; themes: `color_themes.dart`; palettes: `widgetPalette`.

## Tasks & Acceptance

**Execution:**
- Domain, data, controller, fake repo -- store/read/write the field.
- Widget data classes + syncs -- carry opacity into both stores.
- Kotlin providers -- apply alpha to the background.
- Settings row + ARB -- hidden when unsupported.
- `firestore.rules` + rules tests.
- Tests: user_settings, repository, controller, widget data (round-trip, default), syncs (value reaches the store, changes rewrite it), settings row (shown with a supported surface, hidden otherwise, saves), contrast test over every theme/level/backdrop, rules; extend `integration_test/app_test.dart` (analyze only).

**Acceptance Criteria:**
- Given Cài đặt › Hiển thị on the Android app, when choosing a level, then it is saved in `users/{uid}` and both widget stores carry it, so both widgets change.
- Given any allowed level, when the widget sits on a black or white wallpaper in any theme, then its text keeps ≥ 4.5:1 (test).
- Given the web build, then the row is not shown.

## Spec Change Log

## Review Triage Log

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `flutter test <changed test files>` -- expected: pass (batch mode: no full suite)
- `node --test --test-concurrency=1 firestore.test.ts` inside `test/rules/` against the running Emulator -- expected: pass
- `dart run tool/check_imports.dart` and `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: pass
- Automation tests (`integration_test`): deferred to epic QA (`integration_test/app_test.dart` step added; `flutter analyze` only)
- Manual on an Android device: widget alpha visibly changes on both widgets (not automatable)

## Auto Run Result

Status: done

- Summary: per-user `widget_opacity` (80, 90 or 100 percent; default 100) on `users/{uid}`; row "Độ trong suốt widget" in S34, shown only when the widget surface is supported (Android app), hidden on web; both widget stores carry `opacity`; both Kotlin providers apply it as the alpha of the background only (buttons stay opaque). The lowest level (80) is set by `widget_opacity_contrast_test.dart`: on-surface text keeps 4.5:1 and primary 3:1 over a black or white wallpaper in every theme and mode; 70 fails, so it is not offered.
- Files: user_settings/repository/Firestore adapter/controller (field, save), widget data classes + both syncs (opacity), `settings_screen.dart` + ARB (row; reuses `settingsTextSizeValue` for the percent), both `*WidgetProvider.kt` (`setImageAlpha`), `firestore.rules` + rules tests, Dart tests, integration step.
- Review: per-story review layers skipped in batch mode (the epic review is the single pass).
- Verification: flutter analyze clean; changed Flutter tests pass (settings, widgets, data, contrast); `firestore.test.ts` passes (246); check_imports OK; no golden changed (the row is hidden on the default test surface); integration test deferred to epic QA.
- Residual risks: the Kotlin alpha (`setImageAlpha` on the tinted mask) is not run in CI; check on an Android device that both widgets fade. The contrast bound uses pure black and white wallpapers as worst case; a mid-grey wallpaper is not worse for either text colour.
