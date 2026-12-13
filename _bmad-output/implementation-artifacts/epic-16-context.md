# Epic 16 Context: Gold and Market Prices — Gold accounts, conversion price, gold prices and automatic exchange rates

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Families create gold accounts that hold gold by quantity (chi, luong or gram), set a conversion price per gold type, and always see what the gold is worth in money. Buying, selling, receiving and gifting gold are recorded like any transaction. The app suggests gold prices and exchange rates fetched from public sources; the owner applies them with one tap or turns on auto-apply; past transactions never change. Gift gold at events goes straight into a gold account. OurMoney-only (no Money Manager parity, except the FX part which keeps FR-11). Runs after Epic 15 and Epic 19; only Story 16.5 needs Epic 15.

## Stories

- Story 16.1: Gold as a currency: gold types, gold codes and valuation in the core
- Story 16.2: Gold accounts: create, view and record gold transactions
- Story 16.3: Scheduled function fetching gold prices and FX, shared price snapshot
- Story 16.4: Apply new prices for gold and FX: suggest, Apply, Auto-apply
- Story 16.5: Gift gold at events goes into a gold account

## Requirements & Constraints

- Gold quantity is a `Money` integer in the unit's minor digits (CHI 2, LUONG 3, GRAM 2; 1 luong = 10 chi = 37.5 g). No `double`, no separate quantity field. Unit conversion is for display only, half-even rounding, only in `domain/money/`. The unit cannot change after creation.
- Gold account = `type: gold` in the shared book, shown as its own "Gold" asset group with quantity and approximate money value. Members who may create private funds can also create a private fund in gold and a private gold type (private zone, visible only to that member, never to the owner).
- Valuation is by the buy-in price; the net-worth chart values gold at today's price at every point (no price history stored). Changing a conversion price changes account value but never report income/expense or budgets, which use the rate stored on each transaction.
- Roles: only the owner creates/edits household gold types and gold accounts; Writers and the owner create private gold funds; Viewers and suspended Writers create nothing.
- Market prices are suggestions only. The household's current rate changes only by the owner's Apply or the auto-apply setting (default off). Snapshot freshness: older than 24 h shows "may be stale", older than 72 h removes Apply and auto-apply; never fetched shows nothing; offline uses the cached snapshot.
- Sources: Vietcombank rates with ExchangeRate-API fallback; SJC gold plus one backup seller. Each source is enabled on `prod` only after terms are checked or permission obtained (an "Ask Vuong" action); manual entry always works.
- The app never calls external price sources. Analytics, logs and error reports never carry gold quantities, values or gold type names.
- Every screen has compact and expanded layouts; accessibility: screen readers read quantity with unit, 200% text, 360 px, touch targets at least 48.
- New screens use Calm Layers widgets (`GroupedList`, `TonalButton`, `DangerZone`, `SegmentedControl`, recessed inputs); no `OutlinedButton`, no new color tokens.

## Technical Decisions

- Gold code format `XAU-<CHI|LUONG|GRAM>-<UUID v7>`; a currency-code parser in `domain/money/` accepts ISO 4217 or gold codes and returns a `Failure` on bad input.
- Gold types live at `households/{hid}/currencies/{code}` (`kind: gold`, `label` up to 40, `unit`, `price_key?`, `fx_to_main` decimal string, `rate_source`, `rate_source_at`); private gold types live at `households/{hid}/private/{membership_id}/currencies/{code}`. Entity `GoldType` carries `visibility: shared | private(membershipId)`; code lookup checks household types first, then the signed-in member's private types. Read through the existing currency repository.
- Private gold fund: `type: fund` with a gold currency in the private zone; only `LedgerWriter` picks the zone. A shared-ledger transfer into it uses the `pf:{membership_id}` alias, with the gold code, `to_amount` and `to_fx_to_main` only in `transfer_side`; the shared document must never carry the private type's code or name. Private gold funds cannot be the source of a shared-ledger transfer. Rules reject `type: gold` in the private zone and gold codes as `private_receiving_currency`.
- Rules: `isCurrency` on transactions, accounts, templates, recurring rules and installment plans accepts well-formed gold codes; in the shared book the code must be a household gold type.
- Gold transactions are stored like secondary-currency ones, with `fx_to_main` (and `to_amount`, `to_fx_to_main` for transfers). Buy/sell gold is a cross-currency transfer with a "Price" label; all writes go through `LedgerWriter`, work offline.
- Valuation is a pure `domain/` function (balance x current rate), never stored. Visibility via `ledgerVisibility` as for any private fund.
- Rates and prices are decimal strings. `marketRateToMain` converts the market price to `fx_to_main` (gold from buy-in price per chi to the type's unit; VND main currency used directly; other main currencies go through the household's VND rate; cross rates derive from two VND prices; half-even to 10 digits). `effectiveRate(doc, quote, now)` returns the snapshot price only when auto-apply is on, the snapshot is at most 72 h old and its `fetched_at` is later than the document's last change; otherwise the document's rate (a manual entry wins until a newer snapshot).
- Auto-apply: `settings/currency.auto_apply_market_prices` (owner-only bool). When on, no device writes `currencies`; all pre-fills and gold valuations use `effectiveRate`. A private gold type applies prices only manually by its owner (writes `fx_to_main`, `rate_source: market`, `rate_source_at`), and ignores household auto-apply.
- `functions/src/market-prices/`: scheduled v2 function `refreshMarketPrices` in `asia-southeast1`, hourly 07:00-22:00 Vietnam time. Each source is an adapter with fetch (Node `fetch`, 10 s timeout, shared User-Agent) and a pure `parse`. API keys come from Secret Manager. It never reads household data and writes no `audit_log` (one structured log per run). It writes `market_prices/latest` (`schema_version`, `updated_at`, `gold.{price_key}`, `fx.{ISO}`, `sources.{id}`), prices as decimal strings. Failed source keeps the last good price with old `fetched_at` and increments `consecutive_failures`; invalid numbers (non-positive, `sell < buy`) dropped; a jump over 15% (gold) or 5% (FX) is accepted only if the next run reports the same price; `config/app.market_prices_enabled = false` exits immediately. Alert when a source fails 6 times in a row or `updated_at` is over 24 h old; deploy to `dev` and report.
- Functions tests use recorded fixtures in `functions/test/fixtures/market-prices/` and a fake `fetch`; never real network. Rules: `market_prices/latest` readable when signed in, no client writes.
- App side: `MarketPricesRepository` in `data/firestore/` listens to `market_prices/latest` with one listener outside `LedgerStore`, returns `MarketSnapshot` (in `domain/money/`); cached offline; empty if never fetched.
- Export/import: gold rows use the currency text "<gold type name> (<unit>)" with quantity in that unit; import matches household types first, then the importer's private types, else a row error. JSON export lists gold types (household plus the exporter's own private ones) with `schema_version`. MCP `list_accounts`/`list_transactions` return gold code, label and unit (private types only for the caller's own connection); `propose_*` with gold codes is rejected.
- Event gift gold (Story 16.5): `EventGuest.giftGold` (`Money?` gold code, quantity > 0) stored as `gift_gold_amount` and `gift_gold_currency` (both or neither, integer > 0); only household gold types, never private ones. `eventTotals` adds gold per gold code (list vs recorded vs difference) and includes gold income in Income and Total at the stored rate; cash gift totals exclude gold. Excel sheet "Khach moi" gains gold quantity and gold type columns; older template versions still import.
- Tests: unit and widget tests, Windows goldens (Linux at epic QA), contract tests on `memory/` and Emulator, Rules tests for every new rule, `integration_test` with `takeScreenshot`.

## UX & Interaction Patterns

- S25 account form: type "Gold" (name, gold type picker with "Add gold type...", initial quantity via `quantity-input`, group default "Gold", count in total); no currency field. For private funds the currency picker has a "Gold types" group ending with "Create private gold type...".
- S54 gold type editor: name, unit `SegmentedControl` (Chi, Luong, Gram), price source or "manual only", conversion price per unit; unit locked after save with a note. Private variant carries a note that only the owner of the fund sees it.
- S52 gold account detail: large quantity, approximate value, unit conversion line, `price-freshness`; menu: Edit, Adjust balance (actual quantity), Buy gold, Sell gold. Private fund detail uses a read-only `price-freshness`.
- S11 with a gold account: `quantity-input` (unit suffix, locale decimal separator, no `000` key), approximate value line, conditional "Conversion price" field prefilled and editable per transaction; chip "Use market price ..." sets the price for that transaction only.
- Buy/sell gold: cross-currency transfer form with amount, price per unit and quantity; the recomputed field is labelled "recalculated".
- `gold-account-row` in S24 and Home > Balance under group "Gold" (name, gold type, "12.5 chi", sub-line approx value); private funds add `private-fund-badge`.
- S23 "Currencies and gold": two `GroupedList` groups (secondary currencies, gold types) with `price-freshness` per row and "Update prices" at the end of the gold group; S53 price update sheet (select rows, "Apply N prices", auto-apply toggle); S24 strip "New prices for N items" with "View" and "Later"; S52 `price-update-banner` with "Apply". Non-owners see info only. The strip is a polite live region.
- Gold transaction rows show quantity with unit and gold type name, sub-line approx value at the stored price.
- S51 guest form gains gift gold (type + quantity); S49 overview has a reconciliation line (list vs recorded vs difference) with "Record the gold difference" opening S11 income prefilled.

## Cross-Story Dependencies

- 16.1 is the foundation (currency code, gold type, valuation, rules, export/import, MCP); 16.2 to 16.5 build on it.
- 16.4 depends on 16.3 (snapshot and repository) and replaces 16.1's document-price valuation with `effectiveRate`.
- 16.2 depends on Story 7.8 (currency repository), Story 4.15 (Home balance groups) and Story 19.2 widgets.
- 16.5 depends on Epic 15 (`EventGuest`, `event_guests`, `eventTotals`, event Excel, S49/S51) and on 16.1/16.2; 16.1 to 16.4 do not need Epic 15.
- Touches Epic 14 (MCP), Story 5.1/5.2 (export), Story 9.1 (import) and Story 9.4 (undo machinery).
