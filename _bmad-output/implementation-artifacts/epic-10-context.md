# Epic 10 Context: Ngân sách và xu hướng (Budgets and Trends)

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

The household owner sets a per-category spending budget for each period, with limits carried over by default from the previous period. Every member can compare budget against actual spending and view Income/Expense trends across several periods, including the trend of a single category. This answers "how much may we spend this month on each item" and "which month or category is rising".

## Stories

- Story 10.1: Đặt Ngân sách theo Danh mục
- Story 10.2: Ngân sách so với thực chi
- Story 10.3: Xu hướng nhiều khoảng

## Requirements & Constraints

- Only the owner writes budgets; other members see them read-only (the edit entry is hidden for them). Rules need tests.
- A period's budget that was never set shows the previous period's limit as an editable default labelled as copied. Leftover or overspend never rolls into the next period.
- Changing the period start day keeps each period's saved limits; only the period boundaries move.
- Actual spend per category equals the Reports tab's category expense total for the same range: negative amounts subtract directly, converted to main currency at the stored rate, respecting what the viewer may see (excludes other members' private funds, and the screen says so). Transfers count as expense only where the Reports rules say so, and do not count toward the per-category budget. The Reports toggle that excludes adjustment transactions applies to Budget and Trends too, with a visible note.
- Over-budget must be conveyed by text ("Vượt X"), not colour alone. No over-budget alerts in P1 (that is P2). Every chart has a text summary line and a "view as table" option. Layouts must survive 200% font size.
- Trends: 6-period window ending at the selected period, grouped Income/Expense bars plus a Remaining line, period selector steps one period. Switching tabs keeps the viewed range. A category trend is reached from a Reports category row and is filtered by a removable chip. A side-by-side all-category multi-period table is out of scope (P3).
- UI strings go through ARB (vi, en); tests per feature as in AGENTS.md.

## Technical Decisions

- Budgets live at `households/{hid}/budgets/{id}`, where the id is a UUID v5 of (category_id, period label), so concurrent creates cannot duplicate.
- Writes go through `LedgerWriter` from a use case. Budget logic lives in pure `domain/` functions (`domain/reports/`) that read from the household's single `LedgerStore`; screens never run their own Firestore query.
- Derived values are never stored: spent, remaining, copied-from-previous limits and trend series are computed on read.
- Money is a signed integer in minor units plus an ISO code; group by `occurred_on` only; period boundaries come from the `domain/period/` logic.
- Layer folders use the feature name `budgets` and `reports`. Icons use `material_symbols_icons`; no `Icons.*`.
- Reuse components: `budget-bar`, `chart-frame`, `primary-tabs`, `period-selector`, `amount-input`.

## UX & Interaction Patterns

- Budget tab order: text summary line (e.g. which categories are over and by how much), a total row (spent / total limit), a `budget-bar` per budgeted category ("spent / limit" plus "Còn X" or "Vượt X"), then categories with no budget marked "Chưa đặt", then the private-fund note and "Xem dạng bảng".
- Editing: the owner taps "Sửa Ngân sách", picks an expense category, and gets a full-screen child page (back arrow, "Ngân sách <Danh mục>", no bottom nav) with category, period, numeric `amount-input`, a "Sao từ Kỳ trước: X" line and a "Lưu · X" button.
- Book › Summary shows a compact budget-bar block under the heading "Ngân sách so với thực chi".
- The Trends tab is switched on in `primary-tabs`.

## Cross-Story Dependencies

- Stories 10.2 and 10.3 build on the Reports totals and the adjustment-exclusion toggle (earlier reports epic), and on period handling from Story 4.1; 10.2 also extends Book › Summary (Story 4.4).
- Story 10.1 makes the "Ngân sách" item in the post-import to-do list (Story 9.3) link to the budget screen.
- Story 10.3's "Xem xu hướng" entry point sits on the Reports category row; 10.2 and 10.3 depend on 10.1 only for data (10.3 needs none).
