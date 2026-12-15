---
title: 'Thành phần dùng chung Calm Layers'
type: 'feature'
created: '2026-12-12'
status: 'done'
baseline_revision: '4cb4b0c'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Calm Layers (DESIGN.md) defines shared components (grouped-list, danger-zone, segmented-control, hero-card, button-tonal, button-danger-tonal, bottom-action-bar) but the app still uses outlined buttons and Material `SegmentedButton`.

**Approach:** Add the shared widgets under `lib/presentation/common/`, replace every `OutlinedButton` and mode `SegmentedButton`, forbid `OutlinedButton` in `lib/presentation/`, and test the widgets, tokens and contrast. No logic or data change.

## Boundaries & Constraints

**Always:** Epics.md Story 19.2 is the AC source (UX-DR486–491). Widgets read tokens from `AppColors` / `design_tokens.dart`. Labels, keys, semantics, focus order and actions stay the same.

**Never:** Change logic or data. Generate Linux goldens. Run automation tests.

</intent-contract>

## Code Map

- `lib/presentation/common/{tonal_button,grouped_list,danger_zone,segmented_control,hero_card,bottom_action_bar}.dart` -- new shared widgets
- `lib/presentation/common/segmented_tabs.dart` -- now delegates to `SegmentedControl`
- `lib/presentation/common/record_button.dart` -- secondary style is tonal
- `lib/presentation/theme/{design_tokens,hero_gradient,app_theme}.dart` -- new token classes, `HeroPalette` theme extension, no `outlinedButtonTheme`
- `tool/check_imports.dart` -- bans `OutlinedButton` in `lib/presentation/`
- `lib/l10n/app_{vi,en}.arb` -- segmented control speech, `dangerZoneTitle`

## Tasks & Acceptance

**Execution:**
- Shared widgets and token classes -- UX-DR486–491
- Replace 38 `OutlinedButton` uses and 7 `SegmentedButton` uses; destructive actions use `DangerTonalButton`
- Tests: widget, DESIGN.md token, per-theme contrast, Windows goldens; update tests that found the old widgets

**Acceptance Criteria:**
- Given any screen, when a secondary action shows, then it is a `TonalButton`; no `OutlinedButton` remains in `lib/presentation/`.
- Given a mode switcher, when it shows, then it is a `SegmentedControl` with thumb, 200 ms slide, arrow keys and "name, đã chọn, i trên n".
- Given `HeroCard` in any theme and mode, then the gradient comes from the light `on-primary-fixed-variant`, text is white and passes 5.5:1.

Verification: `flutter analyze`, `flutter test` on the changed areas (`test/presentation/**`, `test/tool`), `dart run tool/check_imports.dart`; automation tests: deferred to epic QA.

## Spec Change Log

## Review Triage Log

Per-story reviewer layers skipped in batch mode; the epic-level /bmad-code-review is the review pass.

## Design Notes

- `SegmentedControl.onSelected == null` disables it (40%), used by the locked kind selector in edit mode.
- Kind selectors and S30 reuse the `transactionDetailKind` ARB string as the group label.
- Views (Sổ, Tài khoản · Quỹ…) that used `SegmentedTabs` get the new look through it.

## Auto Run Result

Status: done

- Summary: shared Calm Layers widgets added; all outlined buttons and mode segmented buttons replaced; `OutlinedButton` banned in `lib/presentation/`.
- Verification: `flutter analyze` clean; changed-area tests pass; Windows goldens updated; automation tests and Linux goldens deferred to epic QA.
- Residual risks: `text-field` states rely on the 19.1 theme (golden added); `HeroCard` and `BottomActionBar` are not used by screens until 19.3–19.5.
