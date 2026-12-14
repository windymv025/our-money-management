# Epic 19 Context: Giao diện Calm Layers

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Visual refresh of the whole app ("Calm Layers"): three layers (screen background, white cards holding every content group, recessed input fields), buttons clearly separate from inputs, high-contrast text, one main number per screen shown in a navy hero card with champagne border, one segmented-control style for mode pickers, color themes that change only the accent, and the Inter font bundled in the app. It is the product owner's decision of 2026-12-11. It is visual only; behavior stays as Money Manager parity defines it.

## Stories

- Story 19.1: Calm Layers tokens, accent-only themes, Inter font
- Story 19.2: Shared Calm Layers components
- Story 19.3: Settings, Household, Categories, Budgets, Members as grouped cards
- Story 19.4: Home, Book, Transaction detail and record form
- Story 19.5: Reports, Accounts, web and dark-mode pass

## Requirements & Constraints

- Scope is presentation only: no change to logic, use cases, LedgerStore/LedgerWriter, Firestore, Rules, Functions, data model, role permissions, navigation flows or PRD features. New ARB strings only when needed (e.g. "Vùng nguy hiểm" / "Danger zone"); existing keys, widget keys, labels, semantics and focus order stay.
- Semantic colors (income, expense, transfer, pending, error, chart-*, category colors) do not change.
- Contrast: text at least 5.5:1 where the story says so; tests cover all 11 themes, light and dark. A theme that fails is raised one tone or dropped from the list.
- Accessibility: text scale to 200% must not clip labels or Vietnamese diacritics (raise lineHeight in DESIGN.md and constants together if clipped); layout stress at 320x200% and 840x200%; reduce-motion disables animations; reduced transparency / high contrast gives solid hero background; tap targets 48.
- Money amounts use tabular figures; no runtime Google Fonts; fonts work offline.
- Golden images change on purpose: Windows goldens are regenerated within each story, Linux goldens at the epic QA step. Integration tests add `takeScreenshot` calls named `calm_*` and old key-based steps must keep working.

## Technical Decisions

- Only `lib/presentation/` (mainly `lib/presentation/theme/` and `lib/presentation/common/`), `assets/fonts/` and `pubspec.yaml` change. No new architecture decisions.
- DESIGN.md frontmatter is the source of token values (47+47 colors, 14 typography tokens, new `rounded` scale DEFAULT 10/md 14/lg 18/xl 22, elevation 8+8 including `level-hero`). Theme constants and every test that reads DESIGN.md must be updated in the same PR (design tests read the file; the docs-only PR did not run CI). No other code PR may merge to `main` between the two.
- `flex_color_scheme` 9.0.0: blendLevel 0; surface, text and outline roles overridden from tokens; only six accent roles come from the chosen theme scheme. `on-surface-muted`, `group-title`, `danger-tonal`, `on-danger-tonal`, `hero-accent` are fixed tokens. Theme picker keeps list, order, Premium lock, deepBlue default and `users/{uid}.theme_scheme`.
- Story 4.20's dark-only patches go away; day-group, selected and hover tokens are the same in both modes.
- ThemeData: Scaffold uses `surface`; Card white with `outline-variant` border, radius 18, `level-1` shadow (none in dark); inputs filled `surface-container-low`, no border, focus white plus 1.5px primary; FilledButton radius 14 with `level-2`; OutlinedButton no longer themed.
- New shared widgets reading tokens only (no hex literals): GroupedList/GroupedListSection, DangerZone, SegmentedControl<T>, HeroCard (period, net-worth, transaction-detail variants), TonalButton, DangerTonalButton, BottomActionBar. Hero gradient derives from the light palette's `on-primary-fixed-variant`.
- All `OutlinedButton` / `button-secondary` uses (about 36) are replaced: secondary becomes tonal, destructive becomes danger-tonal; `OutlinedButton` is then banned in `lib/presentation/` via `tool/check_imports.dart` or a scan test. `dart run tool/check_imports.dart` and `color_literal_scan_test` must keep passing.
- SegmentedControl keeps selected value, provider, change events and test keys; arrow keys switch, semantics read "<name>, selected, i of n", scrolls horizontally when cramped, 200 ms thumb slide. `primary-tabs` on Reports keep underline (the only underline style).

## UX & Interaction Patterns

- Grouped list: group title outside the card (13/700 `group-title`), rows in one white card with inset hairlines, value at row end (wraps below name when tight or at 130%+), description in `on-surface-muted`. Group and row order, labels, sheets, switches and focus stay.
- Danger zone: Leave Household / Delete Household (owner) in a final "Danger zone" group (32 gap above), each with a consequence line and a danger-tonal button; Settings (S34) final group holds Delete account, Sign out stays in Account. Confirmation dialogs and owner successor step unchanged. From 130% text scale buttons go below the text.
- Expanded (>=840): content in a 680 reading column; sidebar is a white card; Book table is a white card radius 18; dialogs and record-form panel radius 22; web "Ghi giao dịch" is primary; Book header "Chuyển khoản" and filters are tonal.
- Home: period card is a hero (eyebrow, "Còn lại", signed big number, champagne progress bar, Thu/Chi chips); quick-entry tiles are white cards; recent transactions and balances are cards.
- Book: view switcher is segmented; summary strip and each day group are white cards in both modes.
- Transaction detail (S12): hero header, "Thông tin" and edit-history grouped lists; Edit and Delete move from the top bar to a bottom action bar (Delete danger-tonal first, Edit primary last); no bar if the role cannot edit or delete; focus order back, title, Copy, content, Delete, Edit; at 200% stacked full-width.
- Record form (S11): type segmented (selected label in type color), recessed fields in a card with always-visible labels, vertical field order kept, white number keys, tonal operator keys, full-width Save with amount.
- Accounts (S24): net-worth hero (tap toggles chart inline, not tappable under 3 periods); each account group a grouped list with total in the group title; S26/S27 keep summary-card. Reports: charts in white chart-frame, S16 breakdown segmented, detail list grouped, budget bars in cards. Android widget S38 secondary buttons become tonal.
- Dark mode: background #111214, card #1C1D21, input #26282D, no shadow at rest and none on hero.

## Cross-Story Dependencies

- 19.1 must land first (tokens, themes, font); 19.2 (shared widgets, button replacement) precedes 19.3-19.5, which consume the widgets; order is 19.1 to 19.5.
- 19.3 places content only; the expanded sidebar card is built in 19.5.
- 19.5 closes the dark-mode audit and removes all Story 4.20 dark-only constants.
- Depends on Story 4.20 (dark patches, removed), 4.16, 4.17, 4.21 (category icon palette re-measured on new card color).
- Runs under `run_epic.sh --batch`: Linux goldens and web automation run once at epic QA.
