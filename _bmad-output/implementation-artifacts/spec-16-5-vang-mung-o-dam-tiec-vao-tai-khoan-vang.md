---
title: 'Story 16.5: Vàng mừng ở Đám tiệc vào Tài khoản vàng'
type: 'feature'
created: '2026-12-13'
status: 'done'
baseline_revision: 'bb9143a01250330203545000bc6a98a02b96c763'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-16-context.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Excel export, import and template read gold types with `ref.read(householdGoldTypesProvider).value ?? []`, so before the stream emits a gold type is missing: export leaves a guest's gold cells empty, import marks gold rows as an unknown type.
    evidence: |-
      Blind and edge-case reviewers; awaiting the future made the import screen tests hang.
    location: >-
      lib/presentation/events/event_excel_actions.dart
    severity: medium
  - summary: >-
      A guest whose gold type is no longer a household type shows a quantity input with no selected chip and cannot clear the type; `_goldCells` exports empty cells for it.
    evidence: |-
      Edge-case reviewers.
    location: >-
      lib/presentation/events/guest_sheet.dart
    severity: low
  - summary: >-
      No test for the guest lookup gold line, for the private gold fund case of `eventTotals`, or for a guest edit after its gold type is gone (rules); the Excel export/import wiring has no provider-level test.
    evidence: |-
      Verification-gap reviewer.
    location: >-
      test/presentation/events/guest_lookup_test.dart
    severity: medium
---

<intent-contract>

## Intent

**Problem:** A guest of an event (Khách mời) can only give gift money in an ISO currency; wedding gold has nowhere to go, so the event's Thu, Tổng and reconciliation miss it. Story 16.5 in `_bmad-output/planning-artifacts/epics.md` (from line 5851) is the contract; its ACs are the intent.

**Approach:** `EventGuest.giftGold` (`Money?`, a household gold code, quantity > 0) is stored as `gift_gold_amount` + `gift_gold_currency`. `eventTotals` adds gold per gold code (list vs recorded vs difference). S51, the guest rows, the guests-tab strip, S49 reconciliation, the Excel sheet and JSON export/import show and carry it. "Ghi phần vàng chênh vào sổ" opens S11 income on a gold account.

## Boundaries & Constraints

**Always:** Only Household gold types (never private ones) can be a guest's gold; both fields or neither; quantity a positive integer in the unit's minor digits (`Money`, never `double`). Writes go through `LedgerWriter` (unknown fields kept). Cash gift totals (`guestGiftTotal`, `giftByRelation`, `giftDifference`) never include gold. Thu and Tổng (`income`, `net`) already include a gold income at its stored `fx_to_main`; the cash difference must subtract only the non-gold income, so a gold income never shrinks the cash difference. Gold income counts only through `balanceContribution` (another member's private gold fund is left out, with the existing note "Không gồm Quỹ riêng của người khác"). Gold is grouped by gold code, in the order the codes first appear. The gold field is offered only when the household has at least one gold type; otherwise only the in-kind note (Story 15.4). Gold type names and quantities stay out of logs, analytics and error reports. UI strings through ARB (`vi`, `en`); Calm Layers widgets, Material Symbols icons, 48 px targets, compact and expanded layouts, screen reader reads quantity with unit. Read spine AD-30 and AD-31 before editing `lib/domain/events/`.

**Never:** No change to Story 16.1–16.4 behavior. No Android or web automation run (deferred to epic QA). No deploy. No stored derived values. No `double`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Two gold types | guests give 2 chi SJC + 1 chi SJC + 1 luong PNJ, nothing recorded | list: SJC 3 chi, PNJ 1 luong; recorded 0; difference = list | — |
| Positive difference | list 5 chi, recorded income 3 chi | difference 2 chi | — |
| Negative difference | list 2 chi, recorded 3 chi | difference −1 chi (shown as "booked more") | — |
| Gold in private fund | gold income linked to the event in the owner's private gold fund | counts for that owner, not for other members | other members' snapshot lacks it |
| Cash totals | guests also give cash | `guestGiftTotal` and cash `giftDifference` ignore gold; `income`/`net` include gold income at its stored rate | — |
| Rules | `gift_gold_amount` 1.5, 0, −1, string; only one of the two fields; non-gold `gift_gold_currency`; code not a household gold type | refused | rules tests |
| Excel | row with "Vàng (số lượng)" `2` and "Loại vàng" `SJC miếng` | guest with 2 chi (quantity read in the unit, digits by unit) | row error for unknown type, a quantity with too many decimals, quantity without type or type without quantity |
| Old template | file without the two columns | imports as before | — |

</intent-contract>

## Code Map

- `lib/domain/events/event_guest.dart` -- add `Money? giftGold`; `validateEventGuest`: gold code via `isGoldCode`/`parseCurrencyCode`, minor > 0, `<= maxMinorAmount`. Freezed (rerun `dart run build_runner build`).
- `lib/data/firestore/ledger_writer/event_guest_dto.dart` -- `EventGuestFields.giftGoldAmount` / `giftGoldCurrency` (`gift_gold_amount`, `gift_gold_currency`) in `all`, `fromMap` (both or neither, else `InvalidDataFailure`), `toMap` (`null` when none so an update clears them).
- `firestore.rules` `validEventGuestContent` (~1325) and `isGoldCode` (~999), `isCurrency` (~1038) -- both fields or neither; `gift_gold_amount` int in 1..9007199254740991; `gift_gold_currency` well-formed gold code and `exists`/`existsAfter` of `households/{hid}/currencies/{code}` (household type only, never the private zone). Rules tests: `test/rules/gold.test.ts` (~545, event/guest block) and `test/rules/ledger.test.ts` (~4638, `newEventGuest`, `attempt(...)`).
- `lib/domain/events/guest_use_cases.dart` -- `GuestDraft.giftGold` (`fromGuest`, `_guestOf`).
- `lib/domain/events/event_totals.dart` -- new `EventGoldRow` (`code`, `listed`, `recorded`, `difference`, all `Money` in that code) and `EventTotals.gold` (`List<EventGoldRow>`; codes from guests with `giftGold` and from gold incomes linked to the event that pass `balanceContribution`); `income` unchanged; split the gold income's main-currency value out so `giftDifference = giftTotal − (income − goldIncomeMain)`. A transfer or expense in gold is not "recorded". Reuse `isGoldCode`.
- `lib/domain/events/event_summary.dart` / `lib/presentation/events/events_providers.dart` (`eventTotalsView`, `EventTotalsView`) -- expose gold rows; helper `goldReconcileRows`.
- `lib/presentation/events/guest_sheet.dart` (S51, ~139 `_inKind`, ~230 draft) -- "Mừng vàng": gold type picker (household types from `householdGoldTypesProvider`) + quantity field (reuse the `quantity-input` widget and `parseGoldQuantity` from Story 16.2 under `lib/presentation/gold/`/`lib/presentation/record/`); hidden without gold types; "Thêm nhanh" keeps the last chosen gold type; clearing quantity clears the gold.
- `lib/presentation/events/event_guests_tab.dart` (~519 row line 2; summary strip) and `lib/presentation/events/guest_lookup.dart` (~138) -- row line 2 adds "2 chỉ SJC miếng" (`goldQuantityText` + label); strip adds "Vàng: 5 chỉ SJC miếng" per gold type.
- `lib/presentation/events/event_overview.dart` (`_ReconcileStrip` ~340, `_record` ~420) -- per gold code line "Vàng theo danh sách: 5 chỉ · Đã ghi vào Tài khoản vàng: 3 chỉ · Chênh 2 chỉ"; button "Ghi phần vàng chênh vào sổ" (owner and recorders) opens S11 income via `openRecordForm` (`lib/presentation/record/open_record_form.dart`, `EventCostPrefill` in `record_form_screen.dart:226`) with the gold account of that type (picker when several, including the writer's own private gold funds of the same type), amount = difference quantity, event, last gift income category, in-force rate (`effectiveRate` path already used by S11). Nothing is written before Save. No gold account of that type: owner sees "Tạo Tài khoản vàng" (opens S25), a recorder sees "Nhờ Chủ hộ tạo Tài khoản vàng". Extend `EventCostPrefill` with an optional `accountId`/gold-quantity field as needed.
- `lib/domain/events/event_excel.dart` (`EventGuestColumn` ~40, sheet build ~307, `eventTemplateVersion` ~26, guest row ~560, drop-down ~350–400) and `lib/presentation/events/event_excel_labels.dart` -- columns "Vàng (số lượng)" and "Loại vàng" appended after the existing ones, list validation from household gold types; export writes them; raise the template version to 2.
- `lib/domain/events/event_import.dart` (~310 version check, ~427 row parse, ~851 guest build) -- read both columns by header (a file without them still imports, version 1 and 2 accepted); check the type exists in the household (names compared like the other lookups) and the quantity against the unit's digits; per-row errors.
- `lib/domain/import_export/ledger_json.dart` (~451, ~870) -- guest JSON carries `gift_gold_amount`/`gift_gold_currency` (read tolerant of their absence).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- all new strings; run `flutter pub get`.
- Tests: `test/domain/events/event_totals_test.dart` (matrix rows), `event_guest` validation, `guest_use_cases_test.dart`, `test/data/firestore/ledger_writer/event_dto_test.dart` (round trip, both-or-neither, unknown fields kept), `test/domain/events/event_excel_test.dart` (round trip with gold, old template), `event_import` tests, `ledger_json_test.dart`, widget tests (`test/presentation/events/`: S51 field present/absent, row line, strip, S49 reconcile, no-account branches, compact and expanded, 200% text, 360 px), Windows goldens of S51 with gold and S49 reconcile; rules tests as above.
- `integration_test/app_test.dart` -- UJ-7 gold flow: household with gold type "SJC miếng" and a gold account → S51 add guest 2 chi → S49 difference 2 chi → "Ghi phần vàng chênh vào sổ" → Save → difference 0, Thu and Tổng up at the stored price, S52 shows +2 chi with `event-chip`; `takeScreenshot` at S51 with gold, S49 before and after. Check with `flutter analyze` only.

## Tasks & Acceptance

**Execution:** In this order: domain (guest, totals, use cases) + tests; DTO + tests; rules + rules tests; Excel/import/JSON + tests; providers; widgets (S51, tab, S49); ARB; goldens; integration test.

**Acceptance Criteria:**
- Given a guest with gold, when stored and read back, then `giftGold` round-trips, both fields or neither, unknown fields kept; the rules refuse a non-integer, non-positive, lone, non-gold or non-household gold code.
- Given a household with a gold type, when a member who records opens S51, then "Mừng vàng" is there, "Thêm nhanh" keeps the type, the row shows "2 chỉ SJC miếng", the strip shows "Vàng: 5 chỉ SJC miếng"; with no gold type the field is absent.
- Given gold on the list and gold income linked to the event, when S49 shows, then the per-code reconcile line and the matrix numbers show; cash totals exclude gold; Thu and Tổng include the gold income at its stored rate.
- Given a positive gold difference, when the recorder taps "Ghi phần vàng chênh vào sổ", then S11 opens on income with the gold account, quantity, event, last gift category and in-force rate, and nothing is saved until Save; with no gold account the owner and the recorder see the two branches above.
- Given the Excel template, when downloaded, imported and exported, then the two columns round-trip, errors are per row, and a version 1 file still imports.

## Spec Change Log

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: about 32 findings (duplicates merged) — high 0, medium 5, low 8, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` template download (S49 menu, events list) passed no gold types, so no drop-down — `shareEventTemplate` now passes them.
  - `[medium]` `[patch]` reconcile card could render empty when only a gold income existed — outer condition uses `cashIncome`.
  - `[medium]` `[patch]` rules looked up the gold type on every guest update, so a guest could not be edited or deleted after its type was gone — the type is looked up only on create or when the code changes; rules tests pass.
  - `[medium]` `[defer]` gold types read before the stream emits; missing tests (lookup, private gold fund totals, Excel wiring).
  - `[low]` `[defer]` guest with a removed gold type cannot clear it in S51.
  - `[low]` `[reject]` fingerprint uses raw quantity text (same pattern as the cash column; files without gold unchanged); gold recorded before the rate check (a stored gold income always has a rate); JSON reader does not re-validate gold (rules refuse at write time); template shows gold columns without gold types (harmless, row errors explain); quantity kept when the unit changes (the type chips lock after the first pick); docs entry for template v2 (docs-only); spec status and oversized warning (process notes); "Tạo Tài khoản vàng" opens the new-account form where the owner picks the gold type (by design in the implementation); integration flow brittleness (QA step runs it); intent auditor divergences (descriptive only).

## Design Notes

`goldIncomeMain` is the sum of the main-currency values (stored `fx_to_main`) of the gold incomes linked to the event. `income` keeps it (Thu and Tổng include it); only the cash reconciliation removes it, so `giftDifference` stays a pure cash number.

## Auto Run Result

Status: done. Guests can carry gift gold (`gift_gold_amount`, `gift_gold_currency`) validated in the entity, DTO and Rules; `eventTotals` gives gold rows per code (list, recorded, difference) and keeps the cash difference free of gold income; S51 "Mừng vàng", guest rows, the guests strip, S49 per-gold reconcile with "Ghi phần vàng chênh vào sổ" into S11 (account picker, owner create / recorder ask branches); Excel template v2 with two gold columns, import and JSON export; ARB; two Windows goldens; integration flow `_eventGoldFlow`. Review: 3 patch groups applied, 3 deferred, the rest rejected above. Follow-up review recommended: false. Verification: `flutter analyze`, `check_imports` clean; events, record, import/export and DTO tests pass; rules tests `gold.test.ts` and `ledger.test.ts` (334) pass on the Emulator; automation tests deferred to epic QA. Residual risks: see `deferred`.

## Verification

**Commands:**
- `dart run build_runner build` then `flutter test` on the changed domain, data, presentation test files -- expected: pass
- `flutter test --update-goldens <golden test files of changed screens>` (Windows only) -- expected: goldens written
- `node --test --test-concurrency=1 gold.test.ts ledger.test.ts` (in `test/rules/`, Emulator already running) -- expected: pass
- `dart format` on changed files, `flutter analyze`, `dart run tool/check_imports.dart` -- expected: clean
- Android/web automation tests -- deferred to epic QA (batch mode)
