---
title: 'Báo cáo, Tài khoản, bản web và rà chế độ tối'
type: 'feature'
created: '2026-12-12'
status: 'done'
baseline_revision: 'ed189379183ce185787a5a8ebe19ae6708a7ff39'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Reports (S16–S18), Accounts (S24, S29 funds), the expanded web shell and the Android widget (S38) still use the pre-Calm-Layers look, and the dark-mode pass of 19.3–19.5 is not closed.

**Approach:** Redraw them with the 19.2 components (`HeroCard.netWorth`, `GroupedListSection`, `SegmentedControl`, `TonalButton`), put charts in white `chart-frame` cards, align the expanded shell and Book table, then add dark and 200% goldens and close the dark pass. No logic or data change.

## Boundaries & Constraints

**Always:** Epics.md Story 19.5 (UX-DR491, 495, 496) is the AC source. Widget keys, labels, semantics, focus order, role gates, chart colours (`chart-*`), category icons, Story 4.16 Thu/Chi picking and expand/collapse behaviour stay. Tokens come from `AppColors` / `design_tokens.dart`; no colour literals. New strings via ARB (`vi`, `en`) only if needed.

**Never:** Change logic, data, providers' behaviour, Rules or Functions. Generate Linux goldens. Run automation tests or full suites. Keep any dark-only token or constant left from Story 4.20.

</intent-contract>

## Code Map

- `lib/presentation/reports/reports_screen.dart` -- S16 scroll; `_PrimaryTabs` keep underline; breakdown `SegmentedTabs` already a `SegmentedControl`
- `lib/presentation/reports/{category_chart,category_breakdown_list,share_list,fund_flow_list,trend_tab}.dart`, `lib/presentation/budgets/{budget_tab,budget_bar}.dart` -- chart in white `chart-frame` card; "Chi tiết theo …" lists as `GroupedListSection` (expand/collapse sub-categories kept); each `budget-bar` in a card
- `lib/presentation/accounts/{money_accounts_screen,account_sections,account_group_header,account_card,net_worth_chart,funds_screen}.dart` -- S24 hero via `HeroCard.netWorth` replacing the net-worth summary row (tap/Enter/Space toggles `NetWorthChart` inline; not tappable with fewer than 3 periods); each group a `GroupedListSection` with total in `titleTrailing` (negative `expense-text` with `−`); each `AccountCard` a row (tonal icon, name, muted type line, balance); collapse, "Đã ẩn", tags, S26/S27 navigation kept; S26/S27 keep `summary-card`
- `lib/presentation/common/{hero_card,grouped_list,segmented_control,tonal_button}.dart` -- reuse
- `lib/presentation/shell/{app_sidebar_nav,app_shell}.dart`, `lib/presentation/book/{book_table,book_toolbar}.dart`, `lib/presentation/record/` panel, dialogs -- expanded: sidebar white card (selected `primary-container`), "+ Ghi giao dịch" `button-primary`, content `surface`, single-column screens in 680 column, Book table white card radius 18 `outline-variant`, "Chuyển khoản" and Bộ lọc tonal, `record-form-panel` and dialogs radius 22
- `android/app/src/main/res/drawable/widget_button_shape.xml`, `lib/presentation/widgets/quick_record_widget_sync.dart` -- S38 secondary buttons (Thu, Chuyển khoản) tonal (primary 10%, no border), primary unchanged; colours still written to the widget store per theme
- `lib/presentation/theme/*`, `test/presentation/theme/*` (contrast tests) -- close dark pass: no Story 4.20 dark-only tokens/constants remain; `contrast_test` and component contrast tests pass for all 11 themes
- `test/presentation/**`, `test/presentation/layout_stress_test.dart`, `integration_test/app_test.dart`

## Tasks & Acceptance

**Execution:**
- Reports files -- chart-frame cards, grouped detail lists, budget bars in cards; no behaviour change
- Accounts files -- net-worth hero, grouped account groups, as in the Code Map
- Shell/Book/web files -- expanded alignment as in the Code Map; widget secondary buttons tonal
- Theme/dark -- remove any remaining Story 4.20 dark-only constants; DESIGN O-12 stays closed
- Tests -- update widget tests for moved widgets; new goldens (Windows only, `--update-goldens` on those files): `reports_category_compact` (+`_dark`, `_200`), `reports_trend_compact`, `budget_compact`, `accounts_net_worth_hero_compact` (+`_dark`, `_200`), `accounts_groups_compact_dark`, `shell_expanded`, `book_table_expanded` (+`_dark`), `household_settings_expanded`; `layout_stress_test` adds S16, S24 at 320×200% and 840×200%; hero tap test (toggle, <3 periods not tappable)
- `integration_test/app_test.dart` -- steps with `takeScreenshot`: `calm_reports`; Accounts → tap hero → chart open → `calm_accounts`; web 1280×800 household settings, Book, Reports; dark Reports and Accounts. Check with `flutter analyze` only

**Acceptance Criteria:**
- Given Reports, when shown, then tabs keep the underline, charts sit in white cards, "Chi tiết theo" is a grouped list, each budget bar is in a card, chart colours unchanged.
- Given S24, when shown, then the net-worth hero opens the chart on tap and each account group is a grouped list with its total in the title.
- Given expanded width, when any screen opens, then the sidebar is a white card, content columns, Book table and panels match the tokens.
- Given dark mode in all 11 themes, when contrast tests run, then they pass and no Story 4.20 dark-only token remains.

## Spec Change Log

## Review Triage Log

Per-story reviewer layers skipped in batch mode; the epic-level /bmad-code-review is the review pass.

## Verification

**Commands:**
- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart` -- expected: clean
- `flutter test` on the changed `test/presentation/**` files, including contrast tests (Windows goldens via `--update-goldens` on those files only) -- expected: pass
- automation tests (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: Reports charts in white `chart-frame` cards and "Chi tiết theo" as grouped lists; S24 net-worth `HeroCard.netWorth` (tap toggles chart, not tappable under 3 periods) and grouped account lists; S24/S29 in a 680 column; sidebar inset white card; Book table radius 18; Android widget secondary buttons tonal; no Story 4.20 dark-only constants found; new Windows goldens and layout stress cases; `app_test.dart` calm_* screenshots.
- Verification: `flutter analyze` clean, `check_imports` OK, changed test files pass (562 tests), Windows goldens updated; automation tests and Linux goldens deferred to epic QA.
- Residual risks: Kotlin widget change not built; group total sits in the header widget, not `titleTrailing`; e2e account has under 3 periods so `calm_accounts` shows the hero collapsed; `budget_compact` covered by `budget_list_compact` golden; DESIGN.md still names `bar-top` for the sidebar shadow (a design test pins it).
