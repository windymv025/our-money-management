# Epic 7 Context: Mọi loại Tài khoản tiền như Money Manager

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Bring OurMoney's money accounts to parity with Money Manager: credit cards with statements, amount due and installments; loans, overdraft, savings, investment, insurance, real estate, lent/borrowed accounts; a net-worth trend chart; "transfer counts as expense"; and multi-currency including cross-currency transfers. This lets the household record everything it owns and owes. Before building, the product owner verifies on a device running Money Manager how amount-due works with installments and how transfer-as-expense is shown (check points #1, #2, #5, #6); stories mark those rules as assumptions.

## Stories

- Story 7.1: Thẻ tín dụng và Dư nợ
- Story 7.2: Số phải trả và nút Trả thẻ
- Story 7.3: Trả góp khi ghi khoản Chi trên thẻ
- Story 7.4: Gắn, sửa và tất toán sớm Trả góp
- Story 7.5: Khoản vay, thấu chi, tiết kiệm, đầu tư, bảo hiểm, bất động sản
- Story 7.6: Tài sản ròng và biểu đồ xu hướng
- Story 7.7: Chuyển khoản tính như Chi
- Story 7.8: Tiền tệ phụ và tỷ giá hiện hành
- Story 7.9: Ghi bằng Tiền tệ phụ và Chuyển khoản khác tiền tệ

## Requirements & Constraints

- Credit card: has a paying account, statement-closing day and due day; day 29-31 falls back to the month's last day when the month lacks it.
- Card expense is an expense on the spend date (reports by spend date); card balance goes negative. Debt (Dư nợ) = unpaid spend = balance sign-flipped, shown unsigned in neutral text with an explanation; the account list still shows the negative balance.
- Amount due = spend in the last closed statement cycle minus amount already paid; with an installment, the purchase is excluded from cycle spend and only the installment part due in the cycle counts; each expense enters amount due once. Paying is a transfer from the paying account to the card (prefilled, editable, early/partial/multiple payments allowed).
- Installments: only on expense with a credit-card account; parts = total / n with the remainder in the first part; "paid x/n" is computed from closed cycles and never hand-editable; early settlement moves the rest into the next statement cycle [assumption]. Canonical test example: closing day 20; 15/3 fridge 12,000,000 over 6 months + dinner 500,000 -> March spend 12,500,000, debt 12,500,000, amount due for cycle closing 20/3 = 2,500,000, 1/6 paid, 10,000,000 left; paying 2,500,000 leaves debt 10,000,000.
- Other account types share common fields (name, currency, opening balance, default group, count-in-total, hidden). Overdraft may go negative and counts as debt [assumption]. Real estate/investment values are updated via balance adjustment; no market tracking.
- Net worth = sum of balances of all accounts with count-in-total; loans, borrowed, negative overdraft, card debt are negative; secondary currency converted by each transaction's stored rate; includes only the viewer's own private funds; computed, never stored.
- Transfer counts as expense: per-account setting (savings, insurance, investment, loan; default off), applies retroactively, writes nothing to transactions. Transfers into the account count as expense in totals, reports, widgets and carry-over; they stay transfer rows in the ledger with a "counts as expense" tag; the category report has a separate row named after the destination account; account/fund tab attributes to the source so rows sum to total expense; not in category budgets. Transfers out stay transfers, not income [assumption]. Summary card notes "excluding transfers counted as expense".
- Secondary currencies: owner adds them with a current rate (manual, or auto suggestion confirmed by owner); rate applies to new transactions only; main currency is read-only once the household has transactions [assumption]. New secondary-currency account converts opening balance at the current rate; decimals follow the currency (VND 0, USD/EUR 2).
- Income/expense in a secondary-currency account use that account's currency, with a collapsed rate field (prefilled, editable per transaction) and a "≈ X ₫" hint; no income/expense in a currency other than the account's [assumption].
- Cross-currency transfer: source amount, rate, destination amount; editing the rate or the destination recomputes the other and shows a "recalculated" label; fee in source currency.
- Export file (Epic 5) must also include card settings and installments.

## Technical Decisions

- Transaction `kind` is only `income | expense | transfer`; installment is a companion record `installment_plans` (`transaction_id`, `card_account_id`, `n`, `start_cycle`, per-part amount), written in the same batch as the expense, with no transaction per part. A plan can be edited separately; its edit history attaches to the original expense's `transaction_id`.
- Money: signed integer in minor units plus ISO 4217 code; never `double`. Rates are decimal strings with fixed field names `fx_to_main` (and `to_fx_to_main` plus `to_amount` for the transfer destination); source-to-destination rate is derived for display only. All conversion goes through one `domain/money/` function that adjusts the exponent and rounds half-even. The household's current rate changes only on the owner's explicit action; rates live in `currencies/{code}`.
- Derived values (balance, totals, debt, amount due, net worth) are always computed in pure `domain/` functions, never stored. The transfer-as-expense setting and other report settings never write into transactions. Visibility and balance effect come only from `ledgerVisibility` / `balanceContribution`.
- Group by `occurred_on`; day-of-month rules for statement/due dates 29-31 follow the end-of-month fallback.
- Account deletion is soft and restorable without a time limit.
- Writes go use case -> `LedgerWriter`; screens read the single `LedgerStore`. Before touching ledger/firestore/rules/functions read AD-3 to AD-6, AD-12, AD-20 to AD-22.

## UX & Interaction Patterns

- Account form (S25) picks the type and shows type-specific fields; secondary-currency and installment fields are collapsible (`collapsible-field`) on the entry screen (S11).
- Card detail (S27) is a child screen keeping the parent bottom-nav tab; order: Debt -> read-only card block (edit in S25) -> amount due with explanation and pay button "Trả <amount> từ <account>" -> running installments -> recent card transactions.
- Transaction detail (S12) shows an installment block (paid x/n, remaining, total).
- Account overview (S24) leads with `net-worth-chart`: one point per period for net worth, assets, debt; text summary (today's value + change vs. previous period); no y-axis labels, values in legend and "Xem dạng bảng"; footnote that it includes only count-in-total accounts and not other people's private funds.
- Currency settings (S23 › Tiền tệ phụ) are owner-only; state changes (like "recalculated") use text labels, not color alone.

## Cross-Story Dependencies

- 7.2 builds on 7.1 (card, debt); 7.3 and 7.4 build on 7.2's amount-due calculation and the installment plan record; 7.4 needs 7.3's plan.
- 7.6 needs account types from 7.5 and card debt from 7.1; 7.7 needs the types from 7.5; 7.9 needs 7.8.
- Epic 5 export must be extended for card settings (7.1) and installments (7.4).
- Relies on earlier epics' transfer entry (S11), balance adjustment (FR-8), accounts (S25) and period logic.
