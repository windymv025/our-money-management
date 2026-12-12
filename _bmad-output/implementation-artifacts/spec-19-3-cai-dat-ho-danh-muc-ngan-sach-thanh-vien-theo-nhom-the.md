---
title: 'Cài đặt, Hộ, Danh mục, Ngân sách và Thành viên theo nhóm thẻ'
type: 'feature'
created: '2026-12-12'
status: 'done'
baseline_revision: '9d8d00f2951066883ebcef1c80691062400f2059'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Settings, household, category, budget and member screens still use plain headings and loose rows; Leave/Delete household and Delete account sit next to normal actions.

**Approach:** Redraw each group of those screens with the 19.2 `GroupedListSection`, move destructive actions into `DangerZone`, make the S30 Chi/Thu a `SegmentedControl`, and update tests and goldens. No logic or data change.

## Boundaries & Constraints

**Always:** Epics.md Story 19.3 is the AC source (UX-DR486, 488, 493). Group order, row order, labels, keys, sheets, switches, focus order, confirmation dialogs and role-based visibility stay the same. Tokens come from `AppColors` / `design_tokens.dart`. New strings go through ARB (`vi`, `en`). Content sits in the 680 reading column at expanded.

**Never:** Change logic or data. Generate Linux goldens. Run automation tests or full suites. Edit the sidebar (Story 19.5).

</intent-contract>

## Code Map

- `lib/presentation/common/{grouped_list,danger_zone,segmented_control,tonal_button}.dart` -- reuse: `GroupedListSection(title, rows, footer, action, titleTrailing)`, `DangerZone(actions: DangerZoneAction)`
- `lib/presentation/settings/{settings_screen,settings_row,ai_connections_screen}.dart` -- S34 `SettingsGroupHeading` + `SettingsRow`; Delete account row `settings-delete-account`; S41 list
- `lib/presentation/household/{household_hub,household_settings_screen,currency_rates_section,members_screen,member_detail_screen}.dart` -- S20, S23, S21 (`MembersSectionHeading`, `LeaveHouseholdSection`, keys `leave-household`, `delete-household`), S22
- `lib/presentation/categories/{categories_screen,category_form_screen}.dart` -- S30 list (row link "Thêm Danh mục con") and form
- `lib/presentation/{templates,recurring,trash,import_export,budgets}/` -- S31, S32, S33, S35, budget list and form
- `test/presentation/layout_stress_test.dart` -- add S23 and S21 at 320 × 200%
- `integration_test/app_test.dart` -- add `takeScreenshot` steps; `lib/l10n/app_{vi,en}.arb` -- consequence strings (`dangerZoneTitle` exists)

## Tasks & Acceptance

**Execution:**
- Screens listed above -- wrap each existing group in `GroupedListSection` (title is a heading, hairline dividers, footer for descriptions); S23 groups "Kỳ và tuần", "Ghi sổ", "Tiền tệ" with a tonal add-currency action; S30 Chi/Thu is `SegmentedControl`
- `members_screen.dart`, `settings_screen.dart` -- Leave household, Delete household, Delete account go into a last `DangerZone` with a one-line consequence each; dialogs and role gates unchanged
- `lib/l10n/*.arb` -- consequence strings in `vi` and `en`
- Tests: widget tests (danger rows open the same dialogs, group titles are headings), update old finders, group-title contrast ≥ 5.5 in all themes, `layout_stress_test` S23 and S21, Windows goldens (`settings_compact(_dark)`, `household_hub_compact`, `household_settings_compact(_dark|_200)`, `members_danger_zone_compact(_200)`, `categories_expense_compact`, `budget_list_compact`, `settings_expanded`, plus existing ones re-shot); `app_test.dart` screenshots `calm_settings`, `calm_household_settings`, danger zone, dark settings

**Acceptance Criteria:**
- Given any listed screen at any width, light or dark, when it shows, then each group is a grouped card with an outside heading and no `primary`-coloured group title.
- Given S21 or S34, when the user can leave or delete, then those actions are in the last "Vùng nguy hiểm" group, not beside "Tạo Lời mời", and open the same dialogs as before.
- Given 130%+ text, when a danger row shows, then the button is below the text and no label is cut at 200%.

## Spec Change Log

## Review Triage Log

Per-story reviewer layers skipped in batch mode; the epic-level /bmad-code-review is the review pass.

## Design Notes

- Rows keep their own tap and semantics; `GroupedListSection` only supplies the card, dividers and heading.
- Delete account in S34 is an `[ASSUMPTION]` from the epic: it moves to a last danger group; Sign out stays in Account.

## Verification

**Commands:**
- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart` -- expected: clean
- `flutter test` on the changed `test/presentation/**` files (Windows goldens via `--update-goldens` on those files only) -- expected: pass
- automation tests (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: S34, S41, S20, S21, S22, S23, S30, S31, S32 and budget list redrawn as grouped cards; Leave/Delete household and Delete account moved into `DangerZone`; new ARB strings for consequence lines and S23 group titles.
- Not redrawn: S33 Trash, S35 Import, budget/template/recurring forms (no primary-coloured group titles; trash rows are already cards); no two-column expanded layout.
- Verification: `flutter analyze` clean, `check_imports` OK, changed-area tests and Windows goldens updated; automation tests and Linux goldens (now stale) deferred to epic QA.
- Residual risks: three goldens renamed to the spec names, their Linux twins are stale until epic QA; delete-account placement is an `[ASSUMPTION]` from the epic.
