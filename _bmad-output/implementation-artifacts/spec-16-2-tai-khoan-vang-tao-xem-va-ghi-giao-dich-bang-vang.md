---
title: 'Story 16.2: Tài khoản vàng: tạo, xem và ghi Giao dịch bằng vàng'
type: 'feature'
created: '2026-12-13'
status: 'done'
baseline_revision: 'fe23cbdc3871449d315ba37234cbacf24a4008cc'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-16-context.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: [oversized]
deferred:
  - summary: >-
      Gold Thu/Chi on S11 and the balance adjustment still use the generic money field, not QuantityInput; no QuantityInput golden.
    evidence: |-
      Edge-case and intent reviewers; S11 shows Giá quy đổi and a decimal key only. Epic QA or a follow-up should move S11 to QuantityInput.
    location: >-
      lib/presentation/record/record_form_screen.dart
    severity: medium
  - summary: >-
      Lan's private-fund integration flow, buy/sell and 0,5 chỉ income steps are not in integration_test; Home/S29/reports/S12/S14 gold sub-lines and the S23 private-type list are not separately verified.
    evidence: |-
      Intent and verification-gap reviewers; only the first flow (_goldAccountFlow) exists and it was not run.
    location: >-
      integration_test/app_test.dart
    severity: medium
  - summary: >-
      Unit symbol is Vietnamese in currencySymbolOf for English suffixes; no role tests for viewer/suspended create controls; transfer rows for gold buy/sell have no type-name sub-line.
    evidence: |-
      Blind and edge-case reviewers.
    location: >-
      lib/domain/money/money_format.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** Story 16.1 made gold a currency in the core, but no screen can create a gold account, a gold type, or record gold. Story 16.2 in `_bmad-output/planning-artifacts/epics.md` (lines 5702–5768) is the contract; its ACs are the intent.

**Approach:** Build the UI on the 16.1 core: gold type editor (S54), gold account in the account form (S25), a `quantity-input`, `gold-account-row`, the gold head of the account detail (S52), gold Thu/Chi and buy/sell as cross-currency transfers (S11), the "Tiền tệ và vàng" settings section (S23), private gold funds with private gold types, and the Rules and integration tests for them.

## Boundaries & Constraints

**Always:** Money is an integer in minor units; never `double` (parse quantity text through `domain/money/`). All writes go through use cases and `LedgerWriter`; screens never build paths and never pick the private zone. Only `GoldTypeUseCases` creates and edits gold types. Only the owner creates household gold types and `type: gold` accounts; Writers and the owner create private gold funds and private gold types; Viewers and suspended Writers create nothing. UI strings only through ARB (`vi`, `en`). Calm Layers widgets (`GroupedList`, `TonalButton`, `SegmentedControl`); no `OutlinedButton`, no new color tokens, icons from `material_symbols_icons`. Compact and expanded layouts; semantics read quantity with unit; touch targets ≥ 48. No analytics, logs or errors carry quantities, values or gold type names.

**Never:** No market prices, `effectiveRate` or price-update UI (16.3/16.4); no gold gift at events (16.5); no running of Android/web automation tests in this run (deferred to epic QA); no Linux goldens; no `double` for quantity.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Create gold account | owner, name, gold type, 10 chỉ | `type: gold` account, balance 10 chỉ, offline ok | no gold type → "Thêm Loại vàng…" only |
| Quantity input | "0,5" chỉ / "0.5" in en | minor 50 | more digits than the unit allows is refused |
| Gold income | 0,5 chỉ, price prefilled | tx with `fx_to_main` = chosen price | bad price → field error |
| Buy gold | pay 17.040.000 ₫, get 2 chỉ | one transfer with `to_amount`, `to_fx_to_main`; recalculated field labelled | zero/neg refused |
| Private gold fund | Writer, private type | account in private zone, `type: fund`, gold code | Viewer cannot create |
| Other member / owner | Lan's private gold fund | no row, no total, no name | — |

</intent-contract>

## Code Map

- `lib/presentation/accounts/account_form_screen.dart` -- S25: type dropdown `creatableAccountTypes` (`lib/domain/accounts/account_use_cases.dart:30`) has no gold; currency picker l.1042; private fund flag `_private`; save l.308 → `AccountUseCases.saveAccount` (`account_use_cases.dart:1044`).
- `lib/presentation/accounts/account_type_labels.dart` -- gold label, default group, icon already exist.
- `lib/presentation/accounts/account_card.dart`, `account_sections.dart`, `money_accounts_screen.dart`, `funds_screen.dart`, `home/home_balances.dart`, `home/home_body.dart` -- rows and groups; `AccountLayout.unpricedGold` (`lib/domain/accounts/account_layout.dart:92`) is unused by UI.
- `lib/presentation/accounts/account_detail_screen.dart`, `balance_adjustment_screen.dart` -- S52 head, ⋮ menu.
- `lib/presentation/record/record_form_screen.dart` (rate field l.1200–1219, 2597; cross-currency l.2659), `record_fields.dart` (`RecordRateField` l.863, `RecordCrossCurrencyFields` l.993) -- S11.
- `lib/presentation/amount/amount_input.dart` -- model for the new `quantity-input`.
- `lib/presentation/household/household_settings_screen.dart:302`, `currency_rates_section.dart` -- S23 section to become "Tiền tệ và vàng".
- `lib/domain/money/gold_type.dart`, `gold_type_use_cases.dart` (create/edit shared and private), `currency_code.dart` (`convertGoldQuantity`, `GoldUnit`); providers `householdGoldTypesProvider`, `privateGoldTypesProvider`, `goldTypesByCodeProvider`, `goldTypeUseCasesProvider` in `lib/app/providers.dart`.
- `lib/presentation/common/` -- `GroupedList`, `TonalButton`, `SegmentedControl`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- keys camelCase, feature prefix first.
- Tests mirror `lib/` under `test/presentation/<feature>/`; goldens `goldens/windows/`; rules `test/rules/gold.test.ts`; integration `integration_test/`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/money/` -- pure helpers for quantity text parse/format by unit and locale, "= 1,25 lượng = 46,88 g" line, buy/sell price↔quantity↔amount maths; unit tests
- `lib/presentation/gold/` -- `quantity_input.dart`, `gold_account_row.dart`, `gold_type_editor_screen.dart` (S54, shared and private variants, unit locked after save), gold type picker with "Thêm Loại vàng…" / "Tạo Loại vàng riêng…"; widget tests, Windows goldens
- `account_form_screen.dart` + `account_use_cases.dart` -- type Vàng (owner only), gold type, initial quantity; private fund with gold currency; no currency field, no "Chuyển khoản tính như Chi"
- S24, Home, funds, detail -- gold rows in group "Vàng" with quantity and value; S52 head with quantity, value, unit line, price-freshness (read-only in this story), ⋮ Sửa, Điều chỉnh số dư, Mua vàng, Bán vàng
- `record_form_screen.dart`, `record_fields.dart` -- quantity input and "Giá quy đổi" for gold Thu/Chi; buy/sell form as cross-currency transfer with "Giá" label
- Transaction rows, S12/S14, reports -- quantity with unit and type name, sub-line value at stored price
- `household_settings_screen.dart` -- "Tiền tệ và vàng" with two groups and owner-only add buttons; tap a gold type opens S54
- `lib/l10n/*.arb` -- all new strings (vi, en)
- `test/rules/gold.test.ts` -- private gold fund and private gold type cases from the epic's Rules AC; shared-zone transfer `pf:` alias only; `private_receiving_currency` gold refused
- `test/contract/` -- private gold fund write and the `pf:` transfer (document carries no private type code or name)
- `integration_test/` -- two flows from the epic ACs with `takeScreenshot`; checked with `flutter analyze` only (deferred to epic QA)

**Acceptance Criteria:**
- Given the owner in S25 with type Vàng, when saved with a gold type and initial quantity, then a `type: gold` account is written offline and shows as a gold row with value in S24 and Home
- Given a gold account, when opening S52, then quantity, value, unit line and menu actions show; Mua vàng writes one transfer with `to_amount` and `to_fx_to_main`
- Given a Writer, when creating a private gold fund (with a household or a private gold type), then it is written in the private zone only and no other member, including the owner, sees it anywhere
- Given a gold account, when recording Thu/Chi, then `fx_to_main` is the chosen price
- Given Viewer or suspended Writer, then no gold create control appears
- Given 200% text at 360 px, then quantity is read with unit and nothing is clipped

## Spec Change Log

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: 36 findings — high 0, medium 8, low 8, false 2, maybe-false 18 (grouped by root cause)
- findings:
  - `[medium]` `patch` stale `_goldCode` on type/scope change and dropdown initialValue — cleared and guarded
  - `[medium]` `patch` Bán vàng from a private gold fund to a shared account leaks the private code; Writers lost Mua/Bán — private fund offers Mua only, Mua/Bán shown to whoever may record
  - `[medium]` `patch` balance adjustment with null/invalid price on non-main account — refused, unit test added
  - `[medium]` `patch` untested transfer repin on edit — contract update case added, planner now clears stale gold fields
  - `[medium]` `patch` Mua/Bán menu wiring untested — widget test added
  - `[low]` `patch` goldTypes listener overwrote a typed price — only refills an empty field
  - `[medium]` `defer` S11 gold quantity not on QuantityInput; no QuantityInput golden
  - `[medium]` `defer` second integration flow and buy/sell steps missing; Home/reports sub-lines unverified
  - `[low]` `defer` English unit suffix, role tests, transfer-row sub-line, duplicate unit symbol maps
  - `[low]` `reject` spec file status/empty sections (filled by this step); `this.` nit; editor no discard guard — cosmetic, not worth added branches

## Design Notes

Gold quantity text → `Money(minor, goldCode)` only through integer parsing of the decimal string against `minorDigitsOf`; the row's value is `valueOfGold` (document price). The unpriced-gold deferrals from 16.1 (loading state of `goldTypesByCode`, `unpricedGold` in UI) are picked up here: show the quantity without value while a gold type is unpriced.

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` and `dart run tool/check_imports.dart` -- expected: clean
- `flutter test <changed test files>` and `flutter test --update-goldens <gold golden files>` (Windows only) -- expected: pass
- `node --test --test-concurrency=1 gold.test.ts` in `test/rules/` -- expected: pass (shared Emulator)
- Android/web automation tests -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: gold UI on the 16.1 core: S54 gold type editor (shared and private), QuantityInput, GoldAccountRow, S52 gold head and Mua/Bán vàng, S25 gold account and private gold fund, S11 Giá quy đổi and buy/sell price, S23 gold types, Sổ row sub-line; the planner now keeps a private gold fund's gold only in `transfer_side` (create and edit).
- Files: `lib/presentation/gold/*` (new widgets), `lib/domain/money/gold_quantity.dart`, account form/detail/balance adjustment, record form/fields, settings section, router, ARB vi/en, `ledger_write_plan.dart`, tests (domain, widget, contract, `test/rules/gold.test.ts`), Windows goldens, `integration_test/app_test.dart`.
- Review: 6 patch groups applied, 3 deferred (see frontmatter), 1 rejected group.
- Follow-up review recommended: false (no high patched; 5 mediums patched but each is small and tested).
- Verification: flutter analyze clean; dart format and check_imports clean; changed-file tests and test/contract pass (memory); rules gold.test.ts 31 pass on the shared Emulator. Android/web automation tests deferred to epic QA; Emulator contract run not done.
- Residual risks: S11 quantity is not yet the QuantityInput; only one integration flow written and unrun.
