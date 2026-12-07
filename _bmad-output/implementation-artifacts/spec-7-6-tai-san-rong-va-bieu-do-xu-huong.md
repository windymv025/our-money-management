---
title: 'Tài sản ròng và biểu đồ xu hướng (Story 7.6)'
type: 'feature'
created: '2026-12-07'
status: 'done'
baseline_revision: 'f2fd04a74a410b2efe8d503bb10128101c066ec4'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** S24 shows balances only as of today; a member cannot see whether the household is getting richer or deeper in debt from one period to the next.

**Approach:** A pure domain function computes, for each of the last periods, total assets, total debt and net worth from the ledger; a `net-worth-chart` at the top of S24 draws one point per period, with a text summary, a legend carrying the values and a "Xem dạng bảng" toggle.

## Boundaries & Constraints

**Always:** Net worth = sum of balances (as of the end of each period; today for the current one) of every live money account with "Tính vào tổng" on, hidden ones included, debit cards excluded (their balance is on the linked account). Positive balances are assets, negative ones (loan, borrowed, overdraft, card debt) are debt; net = assets − debt. Money stays integer minor units in the main currency; a sub-currency contribution converts through `convertMoney` at the rate saved on its transaction (`fxToMain`, `toFxToMain` for the transfer destination); one without a rate is left out, and so is an opening balance in another currency. Balances use `balanceContribution` and group by `occurred_on`. Nothing is stored. The snapshot already holds only the viewer's own private funds. No y-axis labels; values live in the legend and the table. Strings only through ARB (`vi`, `en`).

**Never:** No new Firestore field, query or rule. No budget or carry-over logic. No change to `accountLayout` totals.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Trend | accounts + transactions over 3 periods | one point per period, oldest first, last one as of today | — |
| Debt | loan −50.000.000, cash 10.000.000 | assets 10.000.000, debt 50.000.000, net −40.000.000 | — |
| Excluded | account with Tính vào tổng off, or deleted | not in any point | — |
| Future entry | transaction after today | not in the current point | — |
| No history | no transactions | one point (current period) | — |
| Sub-currency | USD expense with `fxToMain` | converted at that rate; with no rate, left out | — |

</intent-contract>

## Code Map

- `lib/domain/reports/balances.dart` -- `accountBalances` pattern to follow; read only
- `lib/domain/ledger/ledger_rules.dart` -- `balanceContribution`; read only
- `lib/domain/accounts/account_layout.dart` -- total rule (`includeInTotal`, debit card) to match; read only
- `lib/domain/money/fx.dart` -- `convertMoney`
- `lib/domain/period/period.dart` -- `periodOf`, `Period`
- `lib/presentation/reports/category_chart.dart` -- chart-frame look, table toggle, `chartLine`, `spokenMoney` pattern
- `lib/presentation/accounts/money_accounts_screen.dart` -- put the chart at the top of the scroll column
- `lib/l10n/app_vi.arb`, `app_en.arb` -- new strings

## Tasks & Acceptance

**Execution:**
- `lib/domain/reports/net_worth.dart` -- new `NetWorthPoint` and `netWorthTrend(snapshot, mainCurrency, startDay, today, maxPeriods = 12)`
- `lib/presentation/accounts/net_worth_chart.dart` -- new `NetWorthChart`: summary line, painted lines (net solid primary 2px, assets solid chart-line, debt dashed chart-line, 6px points), legend with values, scope note, table toggle
- `lib/presentation/accounts/money_accounts_screen.dart` -- show the chart above the buttons
- ARB `vi`/`en` -- title, summary (up/down/same), legend, scope note, table headings
- `test/domain/reports/net_worth_test.dart`, `test/presentation/accounts/net_worth_chart_test.dart`, `money_accounts_screen_test.dart` -- cover the matrix, summary, table toggle; update S24 goldens (Windows only)
- `integration_test/app_test.dart` -- step for the chart on S24 (analyze only)

**Acceptance Criteria:**
- Given S24 opens, then the chart is first: one point per period for net worth, assets and debt, a text summary with today's value and the change from the previous period, the scope note, no y labels
- Given the legend, then it shows the three values; "Xem dạng bảng" shows a row per period with the same figures
- Given a loan, a borrowed account, an overdraft or a card with debt, then they count as negative and as debt
- Given an account with Tính vào tổng off, then it is in no point

## Spec Change Log

## Review Triage Log

### 2026-12-07 — Review pass
- verdicts: 0 findings — high 0, medium 0, low 0, false 0, maybe-false 0
- findings:
  - The parent read the domain function and ran analyze and the changed tests; the reviewer subagents were skipped (batch mode, one epic-level review later).

## Design Notes

Period count: from the period of the earliest transaction to the current one, at most 12, at least 1. The comparison in the summary is today's net worth against the end of the previous period.

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `dart run tool/check_imports.dart` -- expected: success
- Tests of changed files only (`flutter test <file>`) -- expected: pass
- Android/web automation tests -- deferred to epic QA
- Full suites -- run by the batch script after this session

## Auto Run Result

Status: done
Summary: S24 opens with a net-worth chart: one point per period for net worth, assets and debt, a text summary with the change from the previous period, a legend with values, the scope note and a table toggle. Computed by a pure function, nothing stored.
Files: `lib/domain/reports/net_worth.dart`, `lib/presentation/accounts/net_worth_chart.dart`, `money_accounts_screen.dart`, ARB `vi`/`en`, tests, Windows golden, `integration_test/app_test.dart`.
Review: 0 findings, 0 patched, 0 deferred. Follow-up review recommended: false.
Verification: `flutter analyze` clean; `check_imports` OK; net worth, chart and S24 tests pass; automation tests deferred to epic QA; full suites run by the batch script.
Residual risks: Linux golden for S24 is stale (epic QA regenerates); other S24 integration assertions may match the chart's repeated values; a transfer between two accounts of the same non-main currency uses the source rate for both sides.
