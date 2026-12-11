# Money Manager Excel export format

Input for Epic 9, Story 9.2 (FR-30, D-5). This page describes the `.xlsx` file
that Money Manager (Realbyte) Android 4.13.3 writes from its Excel export. It is
based on a real export from the family's phone (December 2026: 6,225 rows, from
November 2022 to November 2026, 34 accounts, 66 categories, 136 subcategories).

The Money Manager backup file (`.mmbak`), which holds much more than this export,
is described in [`money-manager-backup-format.md`](money-manager-backup-format.md)
(Story 9.5).

## Files

- **Real export:** `local/money-manager/money-manager-export-2026-12-06.xlsx`, on
  the developer's machine only. `/local/` is in `.gitignore`. It holds the family's
  real data: never commit it, copy it into a test or log any of its content. To test
  with it, give its path to the test by hand and keep the test out of CI.
- **Fake sample (committed):**
  [`test/fixtures/money_manager/money_manager_export_sample.xlsx`](../test/fixtures/money_manager/money_manager_export_sample.xlsx),
  226 rows with invented data, built by
  [`generate_sample.py`](../test/fixtures/money_manager/generate_sample.py)
  (`python test/fixtures/money_manager/generate_sample.py`, deterministic). It
  copies the real file's package layout and quirks and has a row for every edge
  case below. Story 9.2's "real sample file in the test suite" is this file.

## Layout

One sheet, `Money Manager`. Row 1 is the header (grey fill, thin borders). Then
one row per transaction, newest first. There are no other sheets: the file has no
account list, account settings, category list, budgets or recurring items.

| Col | Header | Cell type | Meaning |
|---|---|---|---|
| A | `Date` | number, format `MM/dd/yyyy HH:mm:ss` | When the transaction happened: an Excel serial date with milliseconds, in the phone's local time, with no time zone. |
| B | `Account` | text | Name of the account the money comes from or goes into. |
| C | `Category` | text | Category. **For `Transfer-Out` it is the name of the target account.** |
| D | `Subcategory` | text | Subcategory, or `""`. Always `""` for transfers. |
| E | `Note` | text | The note, or `""`. |
| F | main currency code, e.g. `VND` | number | Amount in the main currency, always positive. **The header is the user's main currency code, not a fixed word.** |
| G | `Income/Expense` | text | `Income`, `Expense` or `Transfer-Out`. |
| H | `Tag` | text | Always `""` in the sample. |
| I | `Description` | text | Free text, usually `""`. The user used it for interest rates and maturity dates, e.g. `6.0% / năm ` (trailing space kept). |
| J | `Amount` | **text** | Amount in the account's currency, as a Java `Double.toString` string: `14000.0`, `2.6117089E7` (from 10,000,000 up), and sometimes a plain integer (`295000`). |
| K | `Currency` | text | Currency code of the account (`VND`, `USD`). |
| L | `Account` (again) | number | Same value as J, as a number. |

## Quirks a reader must handle

- **Wrong sheet dimension.** The sheet says `<dimension ref="A1"/>`. Don't trust
  it to find the last row: read until the last `<row>`.
- **Two columns named `Account`** (B and L), and F is named after the main
  currency. Find columns by position, and check the header row against
  `Date, Account, Category, Subcategory, Note, <3-letter code>, Income/Expense,
  Tag, Description, Amount, Currency, Account` to spot a file that isn't a
  Money Manager export.
- **No default style.** Some libraries warn about it (openpyxl does); it must not
  fail the import.
- **Every text cell is a shared string**, empty text included (`""`, not a missing
  cell).
- **Amounts:** all positive; `G` gives the direction. They are whole numbers in the
  sample. Parse J as a decimal string (including `E` notation), never through
  `double`. Use L or J for the account amount and F for the main-currency amount.
- **Currency doesn't always match the amount.** In the real file, a gold or stock
  account (counted in units) shows `Currency = VND` with a unit count in J/L (the
  sample: `Amount = 2.0` while F holds 17,200,000). A USD account shows the USD
  amount in J/L with `Currency = USD` and the VND value in F (the sample: 100 USD,
  F = 2,630,000). When F ≠ L the account isn't in the main currency, or isn't money at
  all. The preview must let the user say which currency (or unit) the account
  uses; the file doesn't say for sure.
- **Dates:** convert the serial number to local date and time as written; take
  `occurred_on` from that local date (rows at 00:05 and 23:58 exist). Rows are
  newest first but not strictly (31 small inversions), and many rows share the
  exact same timestamp (1,268 groups in the real file). Neither the order nor the
  timestamp is a unique key.
- **Emoji in names**, including ZWJ sequences (12 of 34 real account names), and
  Vietnamese diacritics. Keep names byte for byte; compare them after Unicode NFC.
- **Same name, different meaning:** a category name can appear for both income
  and expense (`Other`, `Modified Bal.`), and a subcategory name can sit under
  several categories (`Food`). The key is (type, category, subcategory).
- **Balance adjustments** come out as category `Modified Bal.`: `Income` when the
  balance was raised, `Expense` when it was lowered.
- **Opening balances** aren't a column. The user recorded money already held as
  `Income` in a category of their own ("Tài sản có sẵn" in the real file).

## What the export does not contain

The PRD (FR-30) and Story 9.2 assumed more than the file holds:

| Assumed in FR-30 / Story 9.2 | In the real export |
|---|---|
| Accounts with group, currency and opening balance | Only account names in B and C. No group, no type (card, savings, …), no "include in total", no opening balance. The currency can only be guessed from K and F/L, per row. |
| Transfer as an out row and an in row, to be paired | One `Transfer-Out` row per transfer, with the target account in C. There is no `Transfer-In` row and nothing to pair. |
| Transfer fee as a linked expense | No fee column and no fee row. A fee can't be told apart from an ordinary expense. |
| Cross-currency transfer keeps both amounts | Only one amount per row (the source account's). The sample has no cross-currency transfer, so how one is exported is unknown. |
| Negative income or expense | None: every amount is positive. |
| Installment purchase in full at the purchase date | Nothing marks an installment; it is an ordinary expense (or a series of them). |
| Categories and subcategories | Only those used by at least one transaction; unused ones don't appear. |

So the import must ask in the preview for what the file lacks: each account's
type, group, currency and "include in total", and whether an income in the
opening-balance category becomes the account's starting balance. It should also
list what has to be set up by hand afterwards (Story 9.3). Opening balances can
also be worked out: OurMoney's balance from the imported rows can be checked
against the balance the user sees in Money Manager.

## Mapping to OurMoney

- `Expense` / `Income` → an expense or income transaction in account B, with
  category (C, D). The amount in the account's currency comes from L/J, and the
  rate to the main currency is F ÷ L when they differ.
- `Transfer-Out` → one internal transfer from B to C (C matched against account
  names), amount L/J.
- `Modified Bal.` → a balance adjustment, the PRD's "điều chỉnh".
- UUID v5 row fingerprint (Story 9.1): there is no unique id. Build the
  fingerprint from every column plus the row's position among rows with identical
  content, so a re-import maps to the same ids and true duplicates aren't merged.
