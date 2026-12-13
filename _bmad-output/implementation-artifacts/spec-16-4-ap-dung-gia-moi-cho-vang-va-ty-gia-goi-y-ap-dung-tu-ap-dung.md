---
title: 'Story 16.4: Áp dụng giá mới cho vàng và tỷ giá: gợi ý, Áp dụng, Tự áp dụng'
type: 'feature'
created: '2026-12-13'
status: 'done'
baseline_revision: '6ad2a41d7a8de4574776b8a93edb1afa0cacc38e'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-16-context.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Freshness and expiry are read once from the clock when a provider builds, so an open screen does not move to "stale" or "expired" (and auto-apply does not stop at 72 h) until something rebuilds it.
    evidence: |-
      Edge-case and blind reviewers; needs a timer or clock-tick provider.
    location: >-
      lib/app/providers.dart
    severity: medium
  - summary: >-
      The new Firestore adapter methods (`watchRateDocs`, `setAutoApply`, `applyMarketRates`, `applyMarketPrices`, `server_updated_at` to `changedAt`) have no Emulator test; the integration flow does not check `rate_source: manual` or `changedAt`.
    evidence: |-
      Verification-gap reviewer; the epic QA run exercises part of it.
    location: >-
      lib/data/firestore/firestore_currency_rates_repository.dart
    severity: medium
  - summary: >-
      The gold type editor (S54) offers no price source, so gold types made in the app have no `price_key` and never receive market prices; the integration flow sets it over REST. The Writer chip step is not in the integration flow (widget tests only).
    evidence: |-
      Implementer report and intent auditor.
    location: >-
      lib/presentation/gold/gold_type_editor_screen.dart
    severity: medium
  - summary: >-
      Any edit of a gold type (label) moves `server_updated_at`, so a household-auto-applied type waits for the next snapshot; Apply of currencies and gold is two batches, not one.
    evidence: |-
      Edge-case reviewer.
    location: >-
      lib/domain/money/market_rates.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** Story 16.3 puts gold prices and FX rates in `market_prices/latest`, but nothing reads them: the owner still types every conversion price and rate. Story 16.4 in `_bmad-output/planning-artifacts/epics.md` (lines 5808–5848) is the contract; its ACs are the intent.

**Approach:** Pure `domain/money/` functions turn a market price into a `fx_to_main` (`marketRateToMain`) and pick the rate in force (`effectiveRate`). The owner applies prices from S53 / a banner / a strip, or switches on auto-apply (`settings/currency.auto_apply_market_prices`); providers feed `effectiveRate` into every valuation and pre-fill.

## Boundaries & Constraints

**Always:** Market prices are suggestions: a household's rate changes only by the owner's Apply (writes `fx_to_main`, `rate_source: market`, `rate_source_at`) or by auto-apply (then no device writes `currencies`). Stored transactions never change. Rates are decimal strings (AD-10), half-even to 10 digits, only in `domain/money/`. Freshness is judged on `fetched_at`: >24 h "Có thể đã cũ" tag, >72 h no Apply and no auto-apply, never fetched shows nothing, offline uses the cached snapshot. A private gold type applies prices only manually by its owner (through `LedgerWriter`, `PrivateGoldTypeChange`), never by household auto-apply, never listed in S53 or the S24 strip. Non-owners see info lines only. UI strings through ARB (`vi`, `en`); Calm Layers widgets (`TonalButton`, `GroupedList`/`SettingsGroup`), no `OutlinedButton`, no new color tokens; Material Symbols icons only; compact and expanded layouts, 48 px targets. Logs and reports never carry prices or gold type names. The strip is a polite live region (`Semantics(liveRegion: true)`).

**Never:** No change to the function of Story 16.3 or to a stored transaction's `fx_to_main`. No Android or web automation run (deferred to epic QA). No deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Gold, VND main | buy 8 600 000 / chi, unit chi, luong, gram | `8600000`, `86000000`, `2293333.3333333333` (1 g = 4/15 chi, 10 decimals half-even) | — |
| Gold, USD main | VND rate in household 0.00004 | price × VND rate | no household VND rate → `null` (no suggestion) |
| FX, VND main | USD 25 400 | `25400` | — |
| FX cross | main USD, EUR 27 000 and USD 25 000 VND | `1.08` | main or code has no market price → `null` |
| `effectiveRate` | auto-apply on, fetched 23 h / 25 h old, later than doc change | snapshot rate (23 h, 25 h: still ≤ 72 h) | 73 h old → doc rate |
| Manual after snapshot | auto-apply on, doc changed after `fetched_at` | doc rate (manual wins until a newer snapshot) | — |
| Auto-apply off | any | doc rate | — |
| Never fetched | empty snapshot | no banner, no strip, no tag | — |
| Apply 2 prices | owner selects 2 rows | 2 writes with `rate_source: market`; snackbar "Đã cập nhật 2 giá. Giao dịch cũ không đổi."; old transactions' `fx_to_main` unchanged, gold account value follows | row older than 72 h or without a price not selectable, reason line |

</intent-contract>

## Code Map

- `lib/domain/money/market_rates.dart` (new) -- `marketRateToMain`, `effectiveRate(doc, quote, now, autoApply)`, `PriceFreshness` (`fresh`, `stale`, `expired`) from `fetched_at`, `priceSuggestions(...)` (rows whose market rate differs from the current one, with `selectable` and a reason). Decimal math with `BigInt`, reuse `isValidRate`/`normalizeRateInput` (`currency_rates.dart`), `convertMoney` (`fx.dart`).
- `lib/domain/money/gold_type.dart` -- `GoldType` gains `DateTime? changedAt` (`server_updated_at`); `goldRateOf` stays the document rate. `lib/data/firestore/ledger_writer/gold_type_dto.dart` reads `server_updated_at` into it.
- `lib/domain/money/currency_rates.dart` -- `CurrencyRateDoc` (rate, rateSource, rateSourceAt, changedAt); repository gets `watchRateDocs`, `applyMarketRates(hid, {code: (rate, at)})` (batch, `rate_source: market`), `watchAutoApply(hid)`, `setAutoApply(hid, bool)`; `saveRates` writes `rate_source: manual`. Adapters: `lib/data/firestore/firestore_currency_rates_repository.dart` (settings doc `currency`), memory adapter if one exists.
- `lib/domain/money/gold_type_repository.dart` + Firestore/memory adapters -- `applyMarketPrices(hid, {code: (rate, at)})` for Household gold types (update `fx_to_main`, `rate_source: market`, `rate_source_at`). Private: new use case in `gold_type_use_cases.dart` through `LedgerWriter` `PrivateGoldTypeChange`.
- `firestore.rules` -- `currencies/{code}` ISO branch: allow optional `rate_source` (`manual`|`market`) and `rate_source_at` (timestamp); `settings/currency` update: `changedKeys().hasOnly(['main_currency','auto_apply_market_prices','server_updated_at'])`, `auto_apply_market_prices` bool, owner only; settings `create` unchanged. Rules tests in `test/rules/firestore.test.ts` for each new field (owner ok, non-owner/Writer denied, wrong type denied, bad `rate_source` denied).
- `lib/app/providers.dart` -- `currencyRateDocs`, `autoApplyMarketPrices`, `effectiveRates`; `currencyRatesProvider` and `goldTypesByCodeProvider` return the `effectiveRate` result (Household types only; private types keep their document price), so every valuation and pre-fill (`gold_detail_head`, `money_accounts_screen`, `home_body`, record form, balance adjustment, account form) follows it; raw document values stay available for the editors via the new providers. `priceSuggestionsProvider` (owner view, excludes private types) and `priceStripDismissedProvider` (in memory, keyed by snapshot `updatedAt`).
- `lib/presentation/gold/price_freshness.dart` (new) -- `PriceFreshnessLine` (`price-freshness`: price, unit, time, source; "Có thể đã cũ" `row-tag`; semantics label reads all), `PriceUpdateBanner` (`price-update-banner`, "Áp dụng" button only for the owner of the type and not expired).
- `lib/presentation/household/price_update_sheet.dart` (new) -- S53 `price-update-sheet`: select rows, reason line on unselectable rows, "Áp dụng N giá", auto-apply `Switch` "Tự áp dụng giá thị trường" (owner only, off when snapshot expired), snackbar. Route/sheet opened from S23 "Cập nhật giá" and the S24 strip "Xem".
- `lib/presentation/household/currency_rates_section.dart` -- `PriceFreshnessLine` on each row; `TonalButton` "Cập nhật giá" at the end of the gold group (owner); auto-apply caption "Tự áp dụng · giá 10:15 08/12".
- `lib/presentation/accounts/money_accounts_screen.dart` -- S24 strip under the net-worth row: "Có giá mới cho N mục · cập nhật …" + "Xem" + "Để sau" (owner only; hidden when auto-apply is on, no suggestions, or dismissed until a newer snapshot); others see no strip (info line only on S23/S52).
- `lib/presentation/gold/gold_detail_head.dart` -- replace `_PriceFreshness` text with `PriceFreshnessLine`; banner for the owner (shared type) or the fund's owner (private type, applies through the private use case).
- `lib/presentation/record/record_form_screen.dart` (~1165 rate pre-fill, rate field) -- `input-chip` "Dùng giá thị trường 8.600.000 ₫" sets the rate for that transaction only when the market rate differs from the current one and the snapshot is not expired.
- `lib/l10n/*.arb` (`vi`, `en`) -- all strings; run `flutter pub get` for `lib/l10n/gen/`.
- Tests: `test/domain/money/market_rates_test.dart` (every branch, 23/25/73 h, manual-after-snapshot, old transactions unchanged, gold value follows), repository and provider tests with the memory/fake adapters, widget tests for freshness, banner, sheet, strip, chip (compact and expanded, 200% text, 360 px), Windows goldens `price-freshness` (fresh, stale), `price-update-banner`, `price-update-sheet`; `integration_test/` flow (S24 strip → S53 → Apply 2 → S52 value changes → auto-apply on → newer snapshot written with the Emulator Admin SDK → value changes → Writer uses market price for one transaction) with `takeScreenshot` at S24 strip, S53, S52; check with `flutter analyze` only.

## Tasks & Acceptance

**Execution:** As the Code Map, in this order: domain + tests; rules + rules tests; data adapters; providers; widgets (freshness, banner, sheet); wire S23, S24, S52, S11; ARB; goldens; integration test.

**Acceptance Criteria:**
- Given the domain functions, when called per the matrix, then results match, including 23/25/73 h and manual-after-snapshot.
- Given a price differing from the current rate, when the owner opens S52, S23 or S24, then banner, freshness rows and strip show as in the story; other roles see info only.
- Given the owner applies selected rows in S53, when it ends, then each `currencies/{code}` has `fx_to_main`, `rate_source: market`, `rate_source_at`, works offline, the snackbar shows, and no stored transaction changes.
- Given auto-apply on, when a newer snapshot arrives, then valuations and pre-fills use it, no `currencies` write happens, S23 says "Tự áp dụng · giá …", the strip is hidden; off returns to the document price.
- Given a private gold type with `price_key`, when its owner opens the fund detail, then the banner applies the price through `LedgerWriter`; it never appears in S53, the strip or auto-apply.
- Given a Writer records with a secondary currency or gold, when the market rate differs, then the chip sets the rate for that transaction only.
- Given snapshot age >24 h / >72 h / never, when any price UI shows, then tag / no Apply and no auto-apply / nothing.
- Given the rules, when a non-owner, a wrong type or a bad `rate_source` is written, then it is refused.

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: 4 layers, about 40 findings (duplicates merged) — high 0, medium 7, low 8, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` auto-apply switch showed off and was disabled when stored on and the snapshot expired — now shows the stored value, can always be turned off, turned on only with a fresh snapshot; tests added.
  - `[medium]` `[patch]` quote and suggestions used the stored VND rate while valuation used the effective one — one in-force VND rate everywhere; provider test added.
  - `[medium]` `[patch]` "update all" dialog rewrote unchanged rows as manual — only changed rows are saved; test added.
  - `[medium]` `[patch]` no test for the S11 chip wiring, the private fund Apply or the stale tag at S52/S23 — three tests added, two titles fixed.
  - `[medium]` `[defer]` clock read once per build; Firestore adapters without Emulator test; no price source in the editor and no Writer step in the integration flow.
  - `[low]` `[defer]` label edit freezes auto-apply until the next snapshot; Apply is two batches.
  - `[low]` `[reject]` success shown before server answer (the repo's offline-first queue pattern, rejected writes are reported); rules not tying `rate_source_at` to `request.time`; hard-coded time format and "Manual" footer; silent null use cases; dismissal not per household; rules-before-web deploy order (the epic deploy script deploys Rules after the merge); weak `toString` assertion.

## Auto Run Result

Status: done. Added `marketRateToMain`, `effectiveRate`, freshness and suggestions in `lib/domain/money/market_rates.dart`; rules for `rate_source`, `rate_source_at` and `auto_apply_market_prices`; Apply for currencies, Household gold types and private gold types; auto-apply setting; providers that follow the rate in force; `price-freshness`, `price-update-banner`, S53 sheet, S24 strip, S23 rows and button, S52 banner, S11 chip; ARB strings; four Windows goldens; an integration flow. Review: 4 patch groups applied, 4 deferred, the rest rejected with reasons above. Follow-up review recommended: false. Verification: `flutter analyze`, format and `check_imports` clean; domain, provider, gold, household, record and memory repository tests pass (213 in the last run); rules tests (289) passed in the implementation run. Residual risks: see `deferred`, mainly the missing price source in the gold type editor.

## Verification

**Commands:**
- `dart run build_runner build` then `flutter test test/domain/money/market_rates_test.dart` and the tests of the changed repositories, providers and widgets -- expected: pass
- `flutter test --update-goldens <golden test files of the new widgets>` (Windows goldens only) -- expected: goldens written
- `node --test --test-concurrency=1 firestore.test.ts` (in `test/rules/`, Emulator already running) -- expected: pass
- `dart format` on changed files and `flutter analyze` and `dart run tool/check_imports.dart` -- expected: clean
- Android/web automation tests -- deferred to epic QA (batch mode)
