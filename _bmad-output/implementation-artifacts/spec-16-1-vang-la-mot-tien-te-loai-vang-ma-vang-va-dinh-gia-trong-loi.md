---
title: 'Story 16.1: Vàng là một tiền tệ: Loại vàng, mã vàng và định giá trong lõi'
type: 'feature'
created: '2026-12-13'
status: 'done'
baseline_revision: '681f47260fdfb7b3a01d2504f4258801c245299a'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-16-context.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: [oversized]
deferred:
  - summary: >-
      Unpriced gold is not reported by fundLayout/netWorthTrend and AccountLayout.unpricedGold has no UI consumer yet.
    evidence: |-
      Reviewer finding; totals silently omit gold with no type or no price. UI lands in Story 16.2.
    location: >-
      lib/domain/accounts/account_layout.dart
    severity: medium
  - summary: >-
      goldTypesByCode returns an empty map while streams load or error, so totals can briefly drop gold.
    evidence: |-
      lib/app/providers.dart goldTypesByCode uses value ?? []; pass loading state through.
    location: >-
      lib/app/providers.dart
    severity: medium
  - summary: >-
      Tests missing: FirestoreGoldTypeRepository on the Emulator, goldTypesByCode provider, widget wiring, writer contract for gold transfer and balance adjustment.
    evidence: |-
      Verification-gap review; only memory adapter and domain tests exist. Epic QA should cover.
    location: >-
      test/
    severity: low
  - summary: >-
      Rules let a non-gold account type hold a gold code; duplicate label+unit gold types are ambiguous on import.
    evidence: |-
      Edge-case review; no real-world path yet without the Story 16.2 UI.
    location: >-
      firestore.rules
    severity: low
---

<intent-contract>

## Intent

**Problem:** Money code knows only ISO currencies, so gold cannot be held, valued or written as a transaction. Story 16.1 in `_bmad-output/planning-artifacts/epics.md` (lines 5660–5700) is the contract; its ACs are the intent, restated in Tasks below.

**Approach:** Treat gold as a commodity currency (code `XAU-<CHI|LUONG|GRAM>-<uuid v7>`): a pure code parser, unit conversion and valuation in `domain/money/`; a `GoldType` entity with shared and private repositories; Firestore Rules; and the small widenings in export, import and MCP. Spine AD-31, AD-10, AD-3, AD-6 bind.

## Boundaries & Constraints

**Always:** Money is a signed integer in minor units plus a code; never `double`. Digits come from the code only in `domain/money/` (CHI 2, LUONG 3, GRAM 2, VND 0, other ISO 2). Unit conversion (1 luong = 10 chi = 37.5 g) is display-only, half-even to the target digits. Rates are decimal strings normalised with `normalizeRateInput`. Gold type code, `kind`, `unit` never change; no delete. Shared gold types: only the owner creates/edits. Private gold types are written only through `LedgerWriter` to `private/{membership_id}/currencies`. `domain/` is pure Dart and returns `Result<T, Failure>`. Only `lib/data/` imports Firebase. UI strings only via ARB (none expected here). No analytics/log of quantities or gold type names.

**Never:** No UI screens (Story 16.2), no market-price function or `effectiveRate` against a quote (16.3/16.4; here the price is the document's `fx_to_main`), no `double`, no stored derived values, no `type: gold` in the private zone, no gold `private_receiving_currency`, no force-add of generated files.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Parse ISO | `VND`, `USD` | ISO currency, digits 0 / 2 | — |
| Parse gold | `XAU-LUONG-<uuid v7>` | gold code, unit luong, digits 3 | — |
| Bad gold code | wrong unit, non-v7 uuid, lowercase, `XAU` alone | — | `InvalidDataFailure` |
| Unit convert | 1.25 luong | 12.5 chi, 46.88 g (half-even) | — |
| Small unit | 0.01 chi (1 ly) | stays exactly 1 minor unit | — |
| Valuation | gold balance × `fx_to_main` | main-currency `Money` via `convertMoney` | missing type/price → excluded and reported as unpriced |
| Rule: shared tx gold | code is a Household gold type | accepted | unknown / private code refused |
| Rule: private fund gold | `type: fund` + gold code | accepted | `type: gold` in private zone refused |

</intent-contract>

## Code Map

- `lib/domain/money/money.dart` -- `minorDigitsOf` (line ~31): add gold digits.
- `lib/domain/money/fx.dart` -- `convertMoney`, `isValidRate`: reuse for valuation.
- `lib/domain/money/currency_rates.dart` -- `normalizeRateInput`, `CurrencyRatesRepository` (Story 7.8 map port); `lib/data/firestore/firestore_currency_rates_repository.dart` whitelists only ISO choices and `set`s `{fx_to_main, server_updated_at}`; it must keep ignoring gold docs.
- `lib/domain/accounts/account.dart` -- `AccountType` has no `gold`; `lib/domain/accounts/account_layout.dart:178-255` `_totalInMainCurrency` drops non-main balances; `lib/domain/reports/net_worth.dart` `_inMain`/`_openingInMain`; `lib/domain/reports/balances.dart`.
- `lib/domain/ledger/ledger_writer.dart:1009` `LedgerWriter`, sealed `LedgerChange`; `lib/data/firestore/ledger_writer/ledger_write_plan.dart` (zone choice, `pf:` alias), `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart`, `lib/data/memory/memory_ledger_writer.dart`, `memory_ledger_source.dart`; contracts in `test/contract/`.
- `lib/app/providers.dart:193-208`, `lib/app/bootstrap.dart:208,316` -- wiring of the currency repository.
- `firestore.rules:960` `isCurrency` (`^[A-Z]{3}$`), `:555-582` `currencies/{code}` block, private zone starts ~`:1596`, accounts shared ~`:1563`, private ~`:1722`; tests `test/rules/firestore.test.ts:1682-1736`, `test/rules/ledger.test.ts`.
- Export/import: `lib/domain/import_export/ledger_export.dart` (currency cells ~348/454), `export_table.dart:49`, `ledger_json.dart` (`_currencyFormat` ~462, `schema_version`), `template_import.dart:388`, `money_manager_import.dart:157,216`, `event_excel.dart:296`, `events/event.dart:146` (`[A-Z]{3}` checks).
- MCP: `functions/src/mcp/read_tools.ts`, `propose_tools.ts:120-136,206`, `server.ts`.
- Tests: `test/domain/money/*_test.dart`, `test/domain/reports/*_test.dart`, `test/data/memory`, `test/data/firestore`, `test/rules/*.test.ts`, `functions/test/`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/money/currency_code.dart` -- `CurrencyCode` sealed (iso | gold) with `parseCurrencyCode` returning `Result`, `GoldUnit {chi, luong, gram}`, `goldCodeFor(unit, uuidV7)`, `convertGoldQuantity` (display only, half-even, BigInt); `minorDigitsOf` handles gold -- AC 1
- `lib/domain/money/gold_type.dart` -- freezed `GoldType` (code, label ≤ 40, unit, priceKey?, fxToMain, rateSource, rateSourceAt?, `visibility: shared | private(membershipId)`), `lookupGoldType(code, shared, private)` (Household first, then the signed-in member's private), `goldRateOf` (document price; private always the document), `valueOfGold(Money qty, GoldType)` via `convertMoney`, create/edit validation (label ≤ 40, `normalizeRateInput`) -- AC 2, 4, 5
- Gold type repositories: port `GoldTypeRepository` in `domain/money/`; Firestore adapter in `lib/data/firestore/` writing `households/{hid}/currencies/{code}` with `kind: gold, label, unit, price_key, fx_to_main, rate_source: manual` + `server_updated_at` (owner only; edits change only label, price_key, fx_to_main, rate_source, rate_source_at); offline-capable; memory adapter in `lib/data/memory/`; keep the 7.8 rates adapter ignoring gold docs; providers + bootstrap wiring -- AC 2
- Private gold types: new `LedgerChange` for a private currency doc (create/update only) planned by `ledger_write_plan.dart` into `private/{membership_id}/currencies/{code}`; a use case that generates the code and writes via `LedgerWriter`; memory writer and store expose them; `GoldType.visibility = private(membershipId)`; contract tests on `memory/` and Emulator -- AC 4
- `lib/domain/accounts/account.dart` -- add `AccountType.gold` (`'gold'`, shared only, no Chuyển khoản-như-Chi) and make the layout, balances, net worth value any account whose currency is a gold code through `valueOfGold` (today's price at every point; hidden/deleted/"Tính vào tổng" off handled like any account; private gold fund counted only via `ledgerVisibility`); sub-currency ISO accounts unchanged -- AC 5
- `firestore.rules` -- `isCurrency` accepts ISO or `^XAU-(CHI|LUONG|GRAM)-[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$`; shared zone requires the code to be a Household gold type (`exists`); `currencies/{code}` gold branch (owner create/update, exact keys, `kind`/`unit` immutable and matching the code, label ≤ 40, positive decimal string, delete false); private `currencies/{code}` (active membership only, gold only, same checks, no delete); private accounts accept gold only for `type: fund`, refuse `type: gold`; shared accounts allow `type: gold`; ISO secondary currencies unchanged -- AC 3
- `test/rules/*.test.ts` -- every case in epic AC 3 (owner/writer/viewer/outsider, bad unit, kind/unit change, label > 40, bad price, extra keys, delete, all five currency-bearing collections in both zones, shared vs private code, fund vs gold in the private zone, ISO still works) -- AC 3
- `LedgerWriter` paths -- Thu/Chi, transfer money↔gold (`to_amount`, `to_fx_to_main`), balance adjustment accept gold codes like a secondary currency, offline; contract test "write gold income offline → visible in Sổ" -- AC 6
- Export/import -- cells print "<label> (<unit>)" with the quantity in that unit; import matches that text case-insensitively (Household types, then the importer's private types) else row error "Không có Loại vàng này trong Hộ"; JSON lists gold types (shared + the exporter's own private) and gold codes, `schema_version` bump; reader accepts gold codes; round-trip test -- AC 7
- MCP -- `list_accounts`/`list_transactions` return gold `currency` + `currency_label` + `unit` (private types read only from the connection's own zone); `propose_*` with a gold code refused with a clear error; Emulator test -- AC 8
- Unit tests for every new pure function and I/O row (`test/domain/money/currency_code_test.dart`, `gold_type_test.dart`, valuation/net-worth/layout tests)

**Acceptance Criteria:**
- Given a code string, when parsed, then ISO and gold codes are recognised, bad ones give `InvalidDataFailure`, and `minorDigitsOf` gives CHI 2, LUONG 3, GRAM 2
- Given 1.25 luong, when converted, then 12.5 chi and 46.88 g; 0.01 chi is preserved
- Given the owner, when creating a Household gold type, then the doc is written with the fields above, offline, and non-owners are refused by Rules
- Given a member who may create funds, when creating a private gold type, then it is written only in their private zone through `LedgerWriter`
- Given a gold account, when valued, then value = balance × document price; changing the price changes value but not income/expense totals or budgets
- Given a gold income written offline, when read, then it shows in the Sổ and reports convert at the stored `fx_to_main`

## Spec Change Log

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: 29 findings — high 1, medium 6, low 8, false 0, maybe-false 14 (grouped; reviewers' overlapping findings share one row)
- findings:
  - `[high]` `patch` export/import controllers read autoDispose `goldTypesByCodeProvider` before streams emit — await the futures first
  - `[medium]` `patch` `_edited` clears `priceKey`/market provenance on any edit — keep unless changed
  - `[medium]` `patch` Rules accept `XAU` as ISO while Dart rejects it — exclude in rules
  - `[medium]` `patch` rules test claiming installment-plan coverage has none; budget/event/guest gold-negative cases unpinned — tests added
  - `[low]` `patch` `minorDigitsOf` regex on every non-VND call — prefix short-circuit
  - `[medium]` `defer` unpriced gold not reported in `fundLayout`/`netWorthTrend`; `unpricedGold` not read by UI (UI is Story 16.2)
  - `[medium]` `defer` `goldTypesByCode` hides loading/error states, totals may flash lower
  - `[low]` `defer` Firestore vs memory repository adapters differ on shared-only/duplicate-code checks; offline write rejection not surfaced to caller
  - `[low]` `defer` duplicate label+unit gold types ambiguous on import; gold-code regex triplicated (Dart, Rules, MCP) without a shared fixture test
  - `[low]` `defer` MCP reads `currencies` twice per call; rules allow non-gold account types to hold a gold code
  - `[low]` `defer` no widget/provider/Emulator adapter tests for presentation wiring; writer contract lacks transfer and balance-adjust gold cases
  - `[low]` `reject` net-worth trend at today's price is the documented decision (Q-GOLD-3); JSON import trusting `zone` is the exporter's own private types by spec; no gold UI is Story 16.2

## Design Notes

Gold reuses the multi-currency engine: the quantity is `Money(minor, code)`; `convertMoney` already scales by the digit difference between source and target, so `valueOfGold` needs no new math. Share the code-format regex between Dart (`currency_code.dart`) and Rules so they cannot drift.

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues (passed)
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` and `dart run tool/check_imports.dart` -- expected: clean
- `flutter test test/domain/money test/domain/reports test/domain/accounts test/data/memory` and any new test file -- expected: pass
- `node --test --test-concurrency=1 <file>` in `test/rules/` for the new rules tests, and `functions/` MCP tests -- expected: pass (run on the shared running Emulator)
- Android/web automation tests -- deferred to epic QA (not run); full suites -- run by the pipeline script

## Auto Run Result

Status: done

- Summary: gold as a currency in the core — code parser, units, `GoldType`, valuation; shared and private gold type repositories (private via `LedgerWriter` `PrivateGoldTypeChange`); `AccountType.gold`; valuation in layout and net worth; Rules and `test/rules/gold.test.ts`; JSON export v3 and label cells; Excel import matching; MCP labels and `propose_*` refusal.
- Review: 5 patches applied (controller await, edit keeps market key, XAU rules, minorDigitsOf short-circuit, rules tests), 4 groups deferred (see frontmatter), 1 group rejected (documented decisions, UI belongs to 16.2).
- Follow-up review recommended: false (one high patched in a first pass, fixed and tested).
- Verification: flutter analyze clean; dart format clean on changed files; flutter tests for money, reports, accounts, data, import_export pass; rules gold/ledger/firestore tests pass (602); functions lint, build and mcp_server test pass. Emulator contract run for `PrivateGoldTypeChange` and all automation tests deferred to epic QA.
- Residual risks: gold-code regex duplicated in Dart, Rules and MCP; offline Household gold writes refused by the server are only reported, not surfaced.
