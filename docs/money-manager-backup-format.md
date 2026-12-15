# Money Manager backup format (`.mmbak`)

Input for Epic 9, Story 9.5 (FR-30). This page describes the backup file that
Money Manager (Realbyte) Android 4.13.3 writes from Settings › Backup. It is
based on a structural analysis of a real backup from the family's phone
(10 December 2026: 7,081 transaction rows from November 2022 to December 2026,
40 accounts, 235 categories). Only the schema, value formats, enum values,
counts and joins were read; no name, memo or amount from it is written here.
Every example value on this page is invented.

Unlike the Excel export (`docs/money-manager-export-format.md`, Story 9.2), the
backup holds the whole database: account groups, account settings, card links,
user-created currencies, every category (unused and deleted ones too), both
rows of each transfer, transfer fees, tags and app settings.

Marks: **[verified]** = checked on the real backup (by counting and joining);
**[ASSUMPTION]** = a reading that fits the data but is not proven; to check on
the phone or with Vuong.

## Files

- **Real backup:** `local/money-manager/MM(12-10-26-004512).mmbak`, on the
  developer's machine only (`/local/` is in `.gitignore`). It holds the family's
  real financial data: never commit it, copy it, open it read-write, upload it or
  log any of its content. Open it read-only, e.g. in Python
  `sqlite3.connect(pathlib.Path(p).resolve().as_uri() + "?mode=ro&immutable=1", uri=True)`.
  Tests with it run by hand on the Emulator, never on CI (Story 9.5).
- **Synthetic sample (committed):**
  [`test/fixtures/money_manager/money_manager_backup_sample.mmbak`](../test/fixtures/money_manager/money_manager_backup_sample.mmbak),
  built by [`tool/fixtures/make_money_manager_backup.py`](../tool/fixtures/make_money_manager_backup.py)
  (`python tool/fixtures/make_money_manager_backup.py`, Python 3 standard library,
  fixed seed, same bytes on every run). It has the real file's schema statement by
  statement (copied DDL, `PRAGMA user_version = 19`) and invented data dated
  2019-2020; see "The synthetic sample" below.

## File

- A plain **SQLite 3** database, not zipped or encrypted. It starts with the
  16 bytes `SQLite format 3\0`; page size 4096, text encoding UTF-8,
  `PRAGMA user_version = 19`, journal mode `delete`, `application_id` 0.
  [verified]
- The file name is Money Manager's: `MM(MM-dd-yy-HHmmss).mmbak`, local time of
  the backup. Don't rely on the name; users rename files.
- An Android app database: table `android_metadata (locale)` with one row
  (`en` in the real file), and `sqlite_sequence` for the AUTOINCREMENT tables.
- 20 tables and 32 indexes. Tables used for import: `CURRENCY`, `ASSETGROUP`,
  `ASSETS`, `ZCATEGORY`, `INOUTCOME`, `TAG`, `TX_TAG`, `ZETC`. Tables empty in the
  real file and out of scope for Story 9.5 (their content goes to the Story 9.3
  list when not empty): `REPEATTRANSACTION` (recurring), `FAVTRANSACTION`
  (bookmarked transactions), `BUDGET`, `BUDGET_AMOUNT`, `MEMO` (day notes),
  `PHOTO` (paths of photos on the phone; the images are not in the file),
  `SMS_RAW_READ`, `MESSAGEMACRO2` (SMS/notification parsing), `CODE_DATA`,
  `CODE_LINK`.
- Every table has the sync columns `isSynced` (always 0), `syncTime` (always
  NULL) and `syncVersion` (0 or NULL). They carry nothing for import.

### Detecting a Money Manager backup

A file is a Money Manager backup when it opens as SQLite 3 (magic bytes) and has
the tables `INOUTCOME`, `ASSETS`, `ZCATEGORY`, `CURRENCY` and `ASSETGROUP` with
at least the columns this page uses. `user_version` 19 is the version seen; a
different version with the needed columns should still be read, and the
preview names the version [ASSUMPTION]. Anything else (an `.xlsx`, a zip, a
SQLite file of another app, a truncated file) is "File không đúng định dạng Money
Manager".

## Common value formats

| Kind | Format | Example (invented) |
|---|---|---|
| Ids (`uid`, `assetUid`, `ctgUid`, …) | Text. Rows the user made: lower-case UUID v4. Rows Money Manager seeds at install: a small integer as text (`'1'`, `'17'`). Currencies: `"<main ISO>_<ISO>"` for ISO currencies, a UUID for user-made ones. Tags: lower-case words joined by `_`. [verified] | `'0b6f1e52-3c1d-4a8e-9f27-5d0c2b7e9a14'`, `'6'`, `'VND_USD'`, `'abcdef_ghij_klmnopq'` |
| Instant | Epoch milliseconds (UTC). `INOUTCOME.ZDATE` is **13-character text**; `UTIME`, `A_UTIME`, `C_UTIME`, `USETIME`, `E_UTIME`, `MODIFY_DATE` are 13-digit integers; `TAG.utime`, `TX_TAG.utime` are reals. [verified] | `'1555293600123'` |
| Local date | `INOUTCOME.WDATE`, text `YYYY-MM-DD`. Equals the date of `ZDATE` in UTC+7 on all 7,081 real rows. [verified] | `'2019-04-15'` |
| Money amount (text) | `ZMONEY`, `IN_ZMONEY`: Java `Double.toString` text: `"14000.0"`, `"12.5"`, and from 10,000,000 up `"2.134567E7"`; a few rows have a plain integer `"120070"`. Always positive. [verified] | `'48310.0'`, `'2.134567E7'` |
| Money amount (number) | `AMOUNT_ACCOUNT`: REAL, the same value as `IN_ZMONEY`. Don't use it (binary double). | `48310.0` |
| Flags | Integers 0/1, or text `'0'`/`'1'` in some columns (listed per table). | |

Read amounts as decimal text, never through `double` (AD-10): parse the
`IN_ZMONEY` / `ZMONEY` string, including the `E` exponent, into a decimal, then
into the minor unit of the currency. All real amounts are whole numbers of the
currency's decimal places (VND whole dong; USD up to 2 decimals).

## CURRENCY

One row per currency the user has. Real file: 3 rows (VND main, USD, one
user-created unit). [verified]

| Column | Meaning |
|---|---|
| `uid` | `"<MAIN_ISO>_<ISO>"` (`VND_VND`, `VND_USD`) for ISO currencies; a UUID for a currency the user created. `INOUTCOME.currencyUid` and `ASSETS.currencyUid` point here. |
| `NAME` | Display name (user data). |
| `ISO` | ISO 4217 code; **empty** for a user-created currency. |
| `MAIN_ISO` | The main currency's code, the same on every row. |
| `IS_MAIN_CURRENCY` | 1 for the main currency. |
| `RATE` | REAL, **main-currency units for 1 unit of this currency** (VND 1.0; USD about 25,000; a gold unit = its price in VND). Same direction as OurMoney's `fx_to_main`. It is the current rate; each transaction keeps its own (see INOUTCOME). [verified by comparing `ZMONEY ÷ IN_ZMONEY` with `RATE`] |
| `SYMBOL`, `SYMBOL_POSITION` | Display symbol (may contain emoji); `'S'` suffix / `'P'` prefix [ASSUMPTION on the letters]. |
| `DECIMAL_POINT` | Decimal places the user chose (VND 0, USD 2, the custom unit 0). |
| `INSERT_TYPE` | `'I'` built-in ISO currency, `'C'` created by the user [verified: only the ISO-less row has `'C'`]. |
| `IS_DEL`, `IS_SHOW`, `ORDER_SEQ`, `MODIFY_DATE` | Deleted flag (0 in real file), shown flag (1), order, last change. |

A user-created currency (`INSERT_TYPE 'C'`, empty `ISO`) is how the family
counts gold: a unit with a name and symbol of the user's choice (invented
example: "Chỉ vàng" / "chỉ"), 0 decimals and its VND price as `RATE`. OurMoney
P1 has no such currency; see Story 9.5 for how it imports now and after Epic 16.

## ASSETGROUP (account groups)

| Column | Meaning |
|---|---|
| `uid` | Built-in group: its `TYPE` as text (`'1'` … `'11'`). User group: UUID. |
| `ACC_GROUP_NAME` | Name (user data; built-in names can be renamed). |
| `TYPE` | Group kind, below. User groups have `TYPE` 0, or the kind the user picked (the real file has a user group of `TYPE` 3). |
| `ORDERSEQ` | Order of the groups on the Accounts tab. |
| `IS_DEL` | Deleted flag (0 for all 14 real rows). |

`TYPE` values, matched against Money Manager's English default names on the
real file [verified where a built-in group kept its default name, otherwise
ASSUMPTION]:

| TYPE | Money Manager group | OurMoney `AccountType` |
|---|---|---|
| 0 | user group | ask (default `cash`) |
| 1 | Accounts [verified] | `bank` |
| 2 | Card [verified] (credit card) | `creditCard` |
| 3 | Debit Card [verified] | `debitCard` |
| 4 | Savings [verified] | `savings` |
| 5 | Loan [verified] | `loan` |
| 6 | Top-Up/Prepaid [ASSUMPTION: renamed in the real file] | `eWallet` |
| 7 | Others [verified] | `cash` (ask) |
| 8 | Investments [verified] | `investment` |
| 9 | Overdrafts [ASSUMPTION: renamed in the real file] | `overdraft` |
| 10 | Insurance [verified] | `insurance` |
| 11 | Cash [verified] | `cash` |

## ASSETS (accounts)

40 rows in the real file; 34 are used by transactions. There is **no balance
column** and no deleted flag. [verified]

| Column | Meaning |
|---|---|
| `uid` | UUID, or `'1'`/`'2'`/`'3'` for accounts Money Manager seeded. |
| `NIC_NAME` | Account name (user data; emoji and ZWJ sequences occur). |
| `groupUid` | → `ASSETGROUP.uid`; the group's `TYPE` gives the account kind. |
| `currencyUid` | → `CURRENCY.uid`. Every transaction row has its account's currency. [verified 7,081/7,081] |
| `ORDERSEQ` | Order inside the group (duplicates occur; tie-break by name). |
| `cardAssetUid` | For a credit card (group `TYPE` 2): the account its bill is paid from. For a debit card (`TYPE` 3): the bank account it draws on. `''` otherwise; `'0'` seen on one non-card account (= none). [verified: the two real links point to `TYPE` 1 accounts] |
| `CARD_DAY_FIN`, `CARD_DAY_PAY` | Text day of month: statement closing day and payment day. `'1'` on every real row (defaults). |
| `IS_CARD_AUTO_PAY` | 1 = Money Manager pays the card automatically. 0 in real file. |
| `IS_TRANS_EXPENSE` | 1 = "transfer counts as expense" (FR-50). 0 in real file. |
| `ZDATA` | Text `'0'` / `'1'` / `''`. **`'1'` = hidden** [ASSUMPTION]: the 13 real `'1'` accounts are the 6 never-used ones and the 7 whose last row is from 2023; every account used in 2025-2026 has `'0'`. It could also mean "deleted" (Money Manager has a deleted-accounts list and this table has no other flag); Vuong to check. `''` on one account: treat as `'0'`. |
| `ZDATA1` | Free-text account description (user data), usually `''`. |
| `ZDATA2` | `'0'` on every row. Meaning unknown; candidate "exclude from totals" flag [ASSUMPTION]. |
| `A_UTIME` | Last change, epoch ms. |
| `CARD_USAGE_HURDLE_*`, `APP_*`, `SMS_*` | Card spending target and SMS/notification parsing; constant in the real file, ignored. |

## ZCATEGORY (categories)

235 rows: 50 top-level, 185 subcategories; 23 deleted; 51 never used. [verified]

| Column | Meaning |
|---|---|
| `uid` | UUID, or `'1'`…`'54'` for categories Money Manager seeded. |
| `NAME` | Name (user data; can repeat across kinds and parents). |
| `TYPE` | **0 = income, 1 = expense.** [verified: every income row's category has `TYPE` 0, every expense row's `TYPE` 1] |
| `STATUS` | **0 = top-level category, 2 = subcategory.** [verified] |
| `pUid` | Parent `uid` for a subcategory. Top level: `''` for user categories, `'0'` for seeded ones (no row has uid `'0'`). [verified] A child always has its parent's `TYPE`. |
| `C_IS_DEL` | **1 = deleted, NULL = live.** Deleted categories stay in the table; 2 real expense rows still use a deleted subcategory. A deleted parent's children are deleted too, but a deleted child can sit under a live parent. [verified] |
| `ORDERSEQ` | Display order. |
| `C_UTIME` | Last change, epoch ms. |

Special category id **`'-4'`** has no row in `ZCATEGORY`: it is Money Manager's
"Modified Bal." pseudo-category, used by balance adjustments (below). [verified:
the 15 income and 9 expense rows with `ctgUid '-4'` are exactly the export's
`Modified Bal.` rows]

## INOUTCOME (transactions)

7,081 rows. Each transfer is **two** rows. Deleted transactions are removed from
the table: `IS_DEL` is 0 on every real row and `AID` has 64 gaps. [verified]

| Column | Meaning |
|---|---|
| `AID` | INTEGER PRIMARY KEY (row number; not a stable key). |
| `uid` | UUID v4 of the row: the stable id to import by. |
| `DO_TYPE` | Text kind, below. |
| `assetUid` | The account of this row. |
| `toAssetUid` | Transfers only: the other account. `''` otherwise. |
| `ctgUid` | Category (`ZCATEGORY.uid`, subcategory when one was picked); `'-4'` = Modified Bal.; `''` on transfer rows. |
| `ZCONTENT` | The note ("Note" in the export; user data). |
| `ZDATA` | The description ("Description" in the export; user data), usually `''`. |
| `ZDATE` | When it happened: epoch ms as 13-char text. Not unique: 1,268 real timestamps are shared by several rows. |
| `WDATE` | Local date `YYYY-MM-DD` (Vietnam, UTC+7) of `ZDATE`. Use it for `occurred_on`; `ZDATE` gives `occurred_at`. |
| `IN_ZMONEY` | Amount **in the account's currency**, positive, decimal text. |
| `ZMONEY` | Amount **in the main currency**, positive, decimal text. Equal to `IN_ZMONEY` when the account is in the main currency. |
| `AMOUNT_ACCOUNT` | REAL copy of `IN_ZMONEY`. |
| `currencyUid` | The row's currency (always the account's). |
| `txUidTrans` | Transfers: a UUID **shared by the out row and the in row** (not the other row's `uid`). `''` or NULL on other rows. |
| `txUidFee` | A UUID shared by a transfer's two rows **and** its fee row; NULL or `''` otherwise. |
| `UTIME` | Last change, epoch ms (unique per row). |
| `CARDDIVIDMONTH`, `cardDivideUid`, `CARD_DIVIDE_MONTH_STR` | Card installments (number of months, group id). `'0'`/`''` on every real row: no installments. |
| `MARK`, `IS_DEL` | 0 on every real row. A row with `IS_DEL = 1` is skipped [ASSUMPTION: Money Manager may keep one briefly before purging]. |
| `wtime`, `paid`, `ASSET_NIC`, `CATEGORY_NAME`, `SMS_*`, `lat`, `lng`, `gstd` | NULL or `''` in the real file; not imported (`lat`/`lng` would be location; never import or log them). |

### DO_TYPE

| DO_TYPE | Rows (real) | Meaning |
|---|---|---|
| `'0'` | 495 | Income. [verified against the export] |
| `'1'` | 4,875 | Expense (fees included). [verified] |
| `'3'` | 855 | Transfer out (the export's `Transfer-Out`). [verified] |
| `'4'` | 855 | Transfer in: the receiving side, missing from the export. [verified] |
| `'7'` | 1 | Balance change that is neither income nor expense [ASSUMPTION]. Category `'-4'`, no target account, not in the Excel export. On the real account it is the only row whose amount equals the account's final balance with the opposite sign (the other rows of that account add up to −amount), so counting it as **+amount** makes the account end at 0. Whether Money Manager counts it (and whether a `'8'` "decrease" exists) is open: Vuong checks that account's balance on the phone. |

### Transfers

- The out row (`'3'`) is on the source account with `toAssetUid` = target; the
  in row (`'4'`) is on the target with `toAssetUid` = source. Both have the same
  `txUidTrans`, `ZDATE`, `WDATE`, `ZCONTENT`, `ZDATA` and `ZMONEY`; `UTIME`
  differs by a few ms and the in row's `AID` is usually the out row's + 1. Pair
  them by `txUidTrans`: 855 out rows ↔ 855 in rows, one to one. [verified]
- Each row's `IN_ZMONEY` is in its own account's currency, so a cross-currency
  transfer keeps both amounts: source amount on the out row, received amount on
  the in row, `ZMONEY` (main currency) on both [ASSUMPTION: the real file has no
  cross-currency transfer; the synthetic sample has three].
- An out row without its in row (or the reverse), or a pair whose accounts don't
  mirror, is a row error.

### Transfer fees

A fee is an ordinary expense row (`DO_TYPE '1'`) on the **source** account, with
`ZDATE` = transfer `ZDATE` + 1 ms, a category (a seeded expense category in the
real file) and a note, sharing its `txUidFee` with the transfer's out and in
rows. Real file: 6 transfers have a `txUidFee`, 5 of them have a fee row; the
sixth link has no fee row (fee removed later), so it is just ignored. [verified]

### Balance adjustments

Raising or lowering a balance in Money Manager writes an income (`'0'`) or
expense (`'1'`) row with `ctgUid '-4'` (Modified Bal.). [verified] Opening
amounts entered when an account is created appear to be stored the same way
[ASSUMPTION]. `DO_TYPE '7'` is described above.

### Balances

No table stores a balance. A Money Manager balance is the sum of the account's
rows: + income, − expense (fees included), − transfer out, + transfer in, in the
account's currency. So importing every row with an opening balance of 0 should
reproduce Money Manager's balances without the user typing them [ASSUMPTION
until Vuong's check on the Emulator]. Known unknowns: `DO_TYPE '7'`, and whether
Money Manager shows a debit card's spending on the card or on its linked bank
account (FR-7).

## TAG and TX_TAG

- `TAG`: `uid` (text, not a UUID), `name` (user data), `orderSeq`, `isDel`,
  `utime` (REAL epoch ms). 2 rows in the real file.
- `TX_TAG`: `txUid` → `INOUTCOME.uid`, `tagUid` → `TAG.uid`, `objName`,
  `orderSeq`, `isDel`, `utime`. **Empty in the real file**, so the link meaning is
  read from the column names only [ASSUMPTION; the sample uses
  `objName 'INOUTCOME'`]. A tag with no link is still listed in the preview.

## ZETC (app settings)

One row per setting: `dataTypeKey` (name), `ZDATA` (value as text), `ZDATATYPE`
(Money Manager's numeric code for the key), `ZZDATA*` (unused, `''`/NULL),
`isDel`, `E_UTIME`. Real file: 20 rows, one with an empty key. Values are small
integers as text. [verified keys and values; meanings ASSUMPTION unless noted]

| dataTypeKey | Real value | Meaning | OurMoney |
|---|---|---|---|
| `start_day` | `'1'` | Month (period) start day | Household period start day (1–28; 29–31 asks) |
| `week_start_day` | `'1'` | First day of week, Java `Calendar` style (1 = Sunday, 2 = Monday) [ASSUMPTION] | `weekStartDay` (ISO 1 = Monday … 7 = Sunday) |
| `month_start_weekend_type` | `'0'` | Move the period start when it falls on a weekend (0 = no) | none; listed as not imported |
| `carry_over` | `'1'` | Carry-over on | `carryOverEnabled` (FR-54) |
| `use_sub_category` | `'1'` | Subcategories on | `subcategoriesEnabled` (FR-12) |
| `money_color` | `'0'` | Income/expense colours (0 = Money Manager default) | Epic 13 income/expense colour setting (per user) |
| `main_tab_first_view` | `'0'` | Which Daily/Calendar/… view the Trans. tab opens on | Epic 13 Book opening view (per user) |
| `card_accounting_type` | `'0'` | How card spending is counted | none (FR-9 rule fixed); listed |
| `repeat_reflect_type` | `'0'` | When recurring rows are written | none |
| `time_display_order`, `show_tx_memo_on_day_list`, `main_tab_scroll_type`, `memo_btn_on_daily`, `use_auto_complete`, `use_quick_add_noti`, `sms_*` | | Display and SMS options | none |

## Mapping to OurMoney (Story 9.5)

| Money Manager | OurMoney |
|---|---|
| `CURRENCY` with ISO | Secondary currency (FR-11) with `RATE` as its current `fx_to_main` (decimal string); the main currency must match the household's. |
| `CURRENCY` without ISO (`INSERT_TYPE 'C'`) | Before Epic 16: the accounts and rows in it are held back (default) or imported as main-currency value; after Epic 16: a gold type (unit asked). See Story 9.5. |
| `ASSETGROUP` | Account group (FR-7), with order. |
| `ASSETS` | Account: type from the group `TYPE`, currency, `hidden` from `ZDATA`, `sortOrder` from `ORDERSEQ`, `transferAsExpense` from `IS_TRANS_EXPENSE`, credit card `paymentAccountId` / `statementDay` / `paymentDay`, debit card `linkedAccountId`; opening balance 0. |
| `ZCATEGORY` | Category tree (kind from `TYPE`, parent from `pUid`, order); deleted ones imported only when used, as hidden [ASSUMPTION]. |
| `INOUTCOME` `'0'`/`'1'` | Income / expense; `ctgUid '-4'` → adjustment (`origin: adjustment`, FR-8). |
| `INOUTCOME` `'3'` + `'4'` | One internal transfer, `to_amount` / `to_fx_to_main` when the currencies differ. |
| fee row | `fee_of` record of the transfer (`origin: fee`). |
| `INOUTCOME` `'7'` | Adjustment, preview marks it "to check" [ASSUMPTION]. |
| `ZCONTENT`, `ZDATA` | Note; a non-empty description is appended on a new line (as Story 9.2). |
| `ZDATE`, `WDATE` | `occurred_at`, `occurred_on`. |
| `ZMONEY ÷ IN_ZMONEY` | `fx_to_main` of the row (decimal string, via `domain/money/`). |
| `TAG` + `TX_TAG` | Tag strings on the transaction (AD-8). |
| `ZETC` | Offered household settings, never applied without the owner's choice. |
| row `uid` | UUID v5 id `(hid, "money_manager_backup", table, uid)` (AD-7); transfers by `txUidTrans`. |

## Open questions

1. `ASSETS.ZDATA = '1'`: hidden or deleted? (Look for those accounts in Money
   Manager's account list, its hidden accounts and its deleted accounts.)
2. `ASSETS.ZDATA2`: is it "include in totals"? (Turn the option off for one
   account, make a new backup, see which column changes.)
3. `DO_TYPE '7'`: does it count in the balance, and with which sign? Is there a
   `DO_TYPE '8'`? (Compare the one account's balance on the phone.)
4. Cross-currency transfers: does the in row really hold the received amount?
   (Make one in Money Manager, back up, check.)
5. `TX_TAG.objName` and how a tag link looks (tag one transaction, back up).
6. `week_start_day` encoding (1 = Sunday?) and `money_color` / `main_tab_first_view`
   values.
7. Group `TYPE` 6 and 9: Top-Up/Prepaid and Overdrafts? (Both renamed in the real
   file.)

## The synthetic sample

`test/fixtures/money_manager/money_manager_backup_sample.mmbak` (≈ 330 KB):

- Same `sqlite_master` (52 entries, same order and DDL text) and
  `user_version` as the real backup; `PRAGMA integrity_check` ok.
- 3 currencies (VND main, USD with 2 decimals, a user-created gold unit without
  ISO and 0 decimals), 12 account groups (all 11 built-in kinds and one user
  group), 12 accounts (cash, two banks, a credit card paid from a bank, a debit
  card linked to a bank, savings with transfer-as-expense, an e-wallet in a user
  group, a USD account, a gold account, a hidden old account, a never-used
  hidden account, an account with empty `ZDATA` and `cardAssetUid '0'`),
  42 categories (both kinds, seeded and user-made, subcategories, unused, deleted,
  a deleted subcategory still used), 20 settings rows (same keys and codes as the
  real file, different values: start day 5, Monday weeks, colours swapped).
- 247 `INOUTCOME` rows over January 2019 – February 2020: 29 income,
  123 expense, 47 transfer pairs (3 cross-currency: VND→USD, USD→VND, VND→gold),
  3 fees with their links and one link without a fee row, 2 Modified Bal.
  income rows, 1 Modified Bal. expense, 1 `DO_TYPE '7'` (mirroring the real
  pattern), rows at 23:59:59.999 and 00:00:00.000 local, two identical rows with
  the same timestamp, one `IS_DEL = 1` row, a row with a description, a plain
  integer amount string, amounts in `E` notation, emoji and ZWJ in notes, `AID`
  gaps.
- 2 tags and 5 `TX_TAG` links (one with `isDel = 1`).
- Checked against the real backup (by script, nothing printed): no text value of
  the sample appears in the real file except Money Manager's own format
  constants (table names, setting keys, `VND`, `USD`, `VND_VND`, `VND_USD`,
  `I`/`C`/`S`/`P`, `en`); none of its 207 amounts or rates equals a real amount
  or rate; no timestamp or date overlaps (the sample is dated 2019-2020, the real
  file 2022-2026).
