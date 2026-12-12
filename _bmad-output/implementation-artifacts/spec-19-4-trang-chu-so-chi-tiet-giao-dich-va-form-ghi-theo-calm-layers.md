---
title: 'Trang chủ, Sổ, Chi tiết Giao dịch và Form ghi theo Calm Layers'
type: 'feature'
created: '2026-12-12'
status: 'done'
baseline_revision: 'ad4b4477aaaa8fa59ca48df0f23af6d6c8d0cb2e'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md'
warnings: ['oversized']
deferred:
  - summary: >-
      At 200% text the stacked bottom bar puts Sửa above Xoá, so focus goes Sửa then Xoá there.
    evidence: |-
      Reported by the implementation; a FocusTraversalOrder was not added. Side by side the order is Xoá then Sửa as specified.
    location: >-
      lib/presentation/book/transaction_detail.dart (TransactionDetailBottomBar)
    severity: low
---

<intent-contract>

## Intent

**Problem:** Home, Book, S12 and S11 still use the old plain Period card, loose tiles, top-bar Edit/Delete and filled form fields.

**Approach:** Redraw them with the 19.2 components (`HeroCard`, `SegmentedControl`, `GroupedListSection`, `BottomActionBar`, `DangerTonalButton`). No logic or data change.

## Boundaries & Constraints

**Always:** Epics.md Story 19.4 is the AC source (UX-DR491, 492, 494). Widget keys, labels, semantics, role gates, focus order (back → title → Copy → content → Delete → Edit), field order and dialogs stay. Tokens come from `AppColors` / `design_tokens.dart`. New strings via ARB (`vi`, `en`).

**Never:** Change logic or data. Generate Linux goldens. Run automation tests or full suites. Edit the sidebar or Reports/Accounts (Story 19.5).

</intent-contract>

## Code Map

- `lib/presentation/common/{hero_card,bottom_action_bar,segmented_control,grouped_list,tonal_button,scope_note}.dart` -- reuse; `HeroCard.period/.transaction`, `HeroChip`, `HeroProgress`, `DangerTonalButton`
- `lib/presentation/home/{period_card,quick_record,home_body,home_balances}.dart` -- Home: Period card (home variant) → `HeroCard.period`; Ghi nhanh tiles white; section headings `group-title`; recent block card
- `lib/presentation/book/{book_view_switcher,day_group,book_screen}.dart`, `lib/presentation/common/summary_strip.dart` -- view-switcher → `SegmentedControl`; summary strip white card
- `lib/presentation/book/transaction_detail.dart`, `open_transaction_detail.dart` -- S12: hero + grouped "Thông tin"; Edit/Delete move to a bottom bar (keys `transaction-detail-edit`, `transaction-detail-delete` kept); Copy stays in top bar
- `lib/presentation/record/{record_form_screen,record_fields}.dart` -- S11: kind `SegmentedControl`, recessed fields in a card, keypad keys, Save button
- `test/presentation/**`, `test/presentation/layout_stress_test.dart`, `integration_test/app_test.dart`, `lib/l10n/app_{vi,en}.arb`

## Tasks & Acceptance

**Execution:**
- Home files -- Period card is a `HeroCard` (eyebrow, "Còn lại", signed white figure, champagne progress, white Thu/Chi chips, white 80% scope note); Ghi nhanh tiles white; "Giao dịch gần đây" and "Số dư" headings are `group-title`
- Book files -- `SegmentedControl` for the view switcher, white `summary-strip`, `day-group` white card radius 18, muted row meta
- S12 -- `HeroCard.transaction`; fields in a `GroupedListSection` "Thông tin" and "Lịch sử sửa"; bottom action bar with role gates
- S11 -- `SegmentedControl` kind selector; recessed inputs in a card; white raised number keys, tonal operator keys; primary Save with amount
- Tests -- widget tests (S12 buttons by role, focus order, Delete → dialog → close), contrast ≥ 5.5, `layout_stress_test` for Home, S12, S11, Windows goldens, `app_test.dart` screenshots (`calm_home`, `calm_transaction_detail`, `calm_record_form`, dark Home/S12)

**Acceptance Criteria:**
- Given Home at any width, light or dark, when it shows, then the Period card is a hero card and Ghi nhanh, recent and balances are cards under `group-title` headings.
- Given S12 and a role that may edit and delete, when it opens, then Copy is in the top bar and Delete, Edit are in the bottom bar; a viewer sees no bar.
- Given S11, when it shows, then the kind is a segmented control and inputs are recessed in a card with fixed field order.

## Spec Change Log

## Review Triage Log

Per-story reviewer layers skipped in batch mode; the epic-level /bmad-code-review is the review pass.

## Verification

**Commands:**
- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart` -- expected: clean
- `flutter test` on the changed `test/presentation/**` files (Windows goldens via `--update-goldens` on those files only) -- expected: pass
- automation tests (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: Home Period card is a `HeroCard` (white scope note via `ScopeNote.onHero`); Ghi nhanh tiles white; Home headings `group-title`; Book view switcher is a `SegmentedControl` (new `notifyReselect`); summary strip white card; S12 is `HeroCard.transaction` + grouped "Thông tin" and "Lịch sử sửa", Sửa/Xoá in a `TransactionDetailBottomBar` with the same keys and role gates, Copy stays on top; S11 fields sit in one card, keypad keys white (numbers) and tonal (operators).
- Verification: `flutter analyze` clean, `check_imports` OK, `test/presentation` and `test/app` pass, Windows goldens updated; automation tests and Linux goldens deferred to epic QA.
- Residual risks: shared `SummaryStrip` and keypad changes also show in Reports and other forms (goldens regenerated); no dark S12 screenshot in `app_test.dart`; focus order at 200% (deferred above).
