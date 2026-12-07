# Epic 8 Context: Sổ tự chạy — Giao dịch định kỳ và Carry-over

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Make the ledger run itself: fixed items such as school fees appear automatically each period (and one occurrence can be skipped on its own), and the end-of-period balance can carry into the next period exactly as in Money Manager. Before building, the product owner verifies on a device running Money Manager how "from the start of the period" recurring works (check point #7) and how carry-over works (#10); stories mark those rules as assumptions.

## Stories

- Story 8.1: Tạo và quản lý Giao dịch định kỳ
- Story 8.2: Tự sinh lần lặp đúng một lần
- Story 8.3: Lần lặp sắp tới, sửa hoặc bỏ qua một lần
- Story 8.4: Chuyển số dư sang Kỳ sau (Carry-over)

## Requirements & Constraints

- Recurring rule: income, expense or transfer (same form as the entry screen) repeating every N days/weeks/months/years from a start date; display mode is either "on the exact day" or "from the first day of the period" containing that date. Owner and Recorder create rules; Viewer cannot.
- A rule on the creator's own private fund lives in the private zone and is visible only to that member; other members cannot pick another member's private fund as a rule's destination [assumption].
- Occurrences must never duplicate, across several devices or after offline gaps; the first device back online generates missed ones with their own dates. Monthly/yearly on day 29-31 falls on the month's last day when the month lacks it.
- Viewers and devices without permission to create that exact transaction (e.g. source is another member's private fund) do not generate. Occurrences shown early ("from period start" mode) count in balance and reports by their own date [assumption]. Generation is invisible to the user.
- Upcoming occurrences: derived (not stored) across all rules the viewer may see, sorted by date, excluding rules tied to others' private funds. "Skip this one" and "Edit this one" affect only that occurrence; editing the schedule applies only from the new `effective_from` and keeps already generated occurrences. Canonical test (UJ-5): skip June tuition, June report has no tuition, July has it again.
- Carry-over: owner-only household setting, default off; toggling shows a dialog that views will recompute, and writes nothing to transactions. When on, Book › Day, Calendar and Summary views show a non-tappable "carried from previous period" row at the start of each period (cumulative, includes earlier periods); the new period's Remaining includes it. The chain starts at the household's first period with a transaction, even if enabled later [assumption].
- With carry-over on, these show no carried amount: Reports, Budgets, Book › Week/Month, "Total of results", per-account cards on the transaction list, the account screen (always cumulative balance), Home period card and the total widget [assumption].
- The carried amount follows the total rules (including the transfer-counts-as-expense exception) and each viewer's visibility (private funds).

## Technical Decisions

- Tables: `households/{hid}/recurring_rules/{id}` (shared) and `private/{membership_id}/recurring_rules` (private zone); fields include `effective_from` and `version`; generated transactions carry `rule_version`, `origin: recurring`, `created_by = rule.created_by` and `generated_by` = the user on the device that generated it.
- Generation is client-side only (no Cloud Function), one batch per occurrence through `LedgerWriter`, run only after the rules listener and ledger have a server snapshot (sync protocol), under a single-device lock (Web Locks on web). Generates up to today, or to the end of the current period in "from period start" mode.
- Occurrence ID is a deterministic UUID v5 of `(rule_id, occurrence date)`. Creating an existing ID is rejected by Rules and `LedgerWriter` treats that as success. Rules allow creating an occurrence only while the rule is alive, `occurred_on >= effective_from` and `rule_version` matches. Every Rules change needs a Rules test; two-device contract test required.
- "Skip once" = pre-create the occurrence document with the same ID and `deleted_at` set.
- Upcoming list and carry-over are pure `domain/` functions over entities; nothing derived is stored. Carry-over is a report setting (`settings`) and never writes into transactions. Visibility and balance effect only via `ledgerVisibility` / `balanceContribution`.
- Group by `occurred_on`. Layer folders use feature name `recurring`; also `reports`/`book` for carry-over.
- Before touching ledger/firestore/rules/functions read AD-3 to AD-6, AD-12, AD-20 to AD-22.

## UX & Interaction Patterns

- Recurring list is S32 (Household › Recurring transactions; desktop: Settings › Recurring); empty state is one sentence plus a role-aware create button.
- Carry-over toggle lives in S23; `carry-over-row` component shows "Chuyển từ Kỳ trước" at the top of each period in the Day, Calendar and Summary book views.

## Cross-Story Dependencies

- 8.2 builds on 8.1 rules; 8.3 builds on 8.1 and 8.2 (deterministic IDs, skip stub); 8.4 is independent of 8.1-8.3.
- Relies on Epic 6 private funds and Epic 7 transfer-counts-as-expense totals (carry-over uses the same total rules), plus earlier period logic and the entry screen.
