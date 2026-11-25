# Brief: fix Stitch mock drift locally (batch 1)

Workspace: `_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/`
Canonical decisions: `.memlog.md` in that folder. Product source: `../../prds/prd-our-money-management-2026-11-24/prd.md`.

Goal: take one Stitch-generated HTML mock, keep its layout, Tailwind config, tokens and visual style, and correct only the
drift listed for that screen plus the rules below. Write a single self-contained HTML file to `.working/<output name>`.
Do not invent new features, states or claims. If a fix needs a decision that is not here, leave the element out and list it
in your report as an open question.

## Rules for every screen

- **English copy only**, including the bottom nav. Vocabulary exactly: Household, Owner, Recorder, Viewer, Money account,
  Fund, Shared fund, Private fund, Category (two levels, "Food › Groceries"), Transaction, Income, Expense,
  Internal transfer, Template, Period, Pending sync. Not: Ledger Fund, Household Fund, Source, Timestamp, Family Owner,
  Household Owner, Cloud Vault, Records, Deposits, Reallocated.
- Example household: "Minh's home". Minh = Owner (viewer of the screens unless stated). Lan = Recorder. Bin (12) = Viewer.
  Money accounts: Cash, Techcombank, MoMo. Shared fund: "Household spending".
- **Colours:** income amounts `#10B981`, expense amounts `#F43F5E`, primary/action jade `#0F766E`, amber `#D97706` only for
  Pending sync / attention. Add `income`/`expense` colours to the Tailwind config if missing; do not use `error` red or
  amber for expenses.
- **Amounts:** VND, English format `₫392,000`; expense shown with `−`, income with `+`. Internal transfers: neutral colour,
  no sign, "Techcombank → MoMo", never in Income/Expense totals.
- **Amount input is plain dong** (not thousands). `350000+42000` → `= ₫392,000`. A `000` key is fine; no +10k/+50k chips.
- **Private fund (FR-13):** only the fund's own member sees its name, balance and details. Everyone else, *including the
  Owner*, sees the transaction normally (amount, Category, note, creator, Money account) but the Fund field reads
  "Private fund" with a lock icon and no name. In reports: Category breakdown counts these under their real categories;
  only the **Fund** breakdown shows one aggregated unnamed "Private fund" line. Cannot filter by a Private fund you
  cannot see.
- **Pending sync:** amber pill on each unsynced transaction. No global "all up to date / verified / encrypted" claims.
- **Not in P1, remove:** notification bell, budgets / budget % bars, health badges ("Khá ổn định"), split ratio /
  who-owes-whom, member allocation avatars, encryption claims, "adjustment transactions".
- **Navigation shell (accepted):** mobile bottom nav = Home, Book, centre [+] (records a transaction), Reports, Household.
  One household switcher in the header ("Minh's home ▾"). Desktop web sidebar = Home, Book, Reports, Money accounts,
  Funds, Categories, Household & members, Settings; household switcher on top; sync status + user at the bottom.
- Light mode is enough for these mocks. Keep it mobile (390 px, one column) unless the screen is desktop.
- Remove scripts that implement wrong behaviour (e.g. thousands multiplier); small demo scripts may stay if correct.

## Report back (short)

Output path, list of changes made, anything you left out and why, open questions.
