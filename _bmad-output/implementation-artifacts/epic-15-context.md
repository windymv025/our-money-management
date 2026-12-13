# Epic 15 Context: Đám tiệc — chi phí, Khách mời và Tiền mừng

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Let the household record each Đám tiệc (wedding, engagement, birthday, first month, housewarming, funeral, other): a planned budget, real Thu/Chi transactions linked to the event, a guest list with Tiền mừng, a summary (Thu, Chi, Tổng = Thu − Chi) with charts, Excel template import of guests and costs, and Excel export of one event. OurMoney-only feature (no Money Manager parity). Runs after Epic 14 and Epic 19 (Calm Layers UI). Epic 16 Story 16.5 (gold gifts) depends on it.

## Stories

- Story 15.1: Dữ liệu Đám tiệc, Khách mời và liên kết Giao dịch
- Story 15.2: Tạo, sửa và xem danh sách Đám tiệc
- Story 15.3: Gắn khoản Thu, Chi vào Đám tiệc
- Story 15.4: Khách mời và Tiền mừng
- Story 15.5: Tổng kết, đối chiếu Tiền mừng và biểu đồ của một Đám tiệc
- Story 15.6: Nhập và xuất Excel cho Đám tiệc

## Requirements & Constraints

- Whole household, including Viewers, sees events and the guest list. Only owner and writers create, edit, delete (hide, not disable, for viewers and temporarily locked writers).
- Decisions by Vuong: never say profit/loss anywhere; show Thu, Chi and signed Tổng = Thu − Chi (positive `income-text`, negative `expense-text`, zero neutral, none yet "—"), following the user's chosen income/expense colour pair. A test scans the event ARB keys (vi, en) for "lời, lỗ, lãi, profit, loss".
- Event income and expenses are ordinary transactions on the account or fund that really received or paid. They count in balances, ledger totals and all reports. In lists they look like normal rows plus an `event-chip`; all event detail lives only on S49.
- In-kind gifts (including gold) are note-only text (≤ 200 chars): never in Thu, Tổng, or Tiền mừng totals. Gold gifts into a gold account are Story 16.5.
- Party book (Sổ đi đám) is backlog. Epic only adds guest lookup for reciprocating.
- Analytics, logs, error reports and `audit_log` never carry event names, venue, guest names, relations or gift amounts. `toString` of `Event` and `EventGuest` must not leak them.
- Every screen has compact and expanded layouts; touch targets ≥ 48; usable at 200% text and 360 px; UI strings only through ARB (vi, en).
- Performance target: 1,000 guests and 200 expenses; Overview ready in ≤ 1 s; guest list scrolls and searches smoothly (virtualized).
- Test rules: unit and widget tests, goldens (Windows; Linux in epic QA) for new components, `integration_test` with `takeScreenshot`.

## Technical Decisions

- No new Command. All writes (events, guests, event-linked transactions) go through `LedgerWriter`; works offline.
- Two new shared-ledger collections, `events` and `event_guests`, with full ledger fields, soft delete, delta listeners on `server_updated_at` in `LedgerStore`, unknown fields preserved. IDs are UUID v7 (UUID v5 only for import rows).
- `Event`: fixed type key (`wedding | engagement | birthday | first_month | housewarming | funeral | other`) plus a free-text type label, name, dates (`startsOn`, `endsOn?`), venue, vendor notes, notes, optional `Money` budget, up to 50 budget items (category optional), status `planned | done`. `EventGuest`: name, relation, gift `Money` ≥ 0, companions 0–99, attendance `yes | no | unknown`, optional `giftVia` cash|transfer, `giftInKind`, note, `importBatchId?`. `Transaction` gains optional `eventId`.
- `event_id` is allowed on Thu/Chi in both zones (shared and the writer's own private fund). Never on transfers or fee records (`fee_of`); editing keeps it. It is not a `kind` or `origin`.
- Deleting or restoring an event is a one-document batch. Guests of a deleted event are hidden on read; transactions keep `event_id` and show "<name> (đã xoá)" (not tappable), like deleted categories (AD-27). Event and guests are not companion records.
- Rules: validate types, lengths, enums, non-negative integer money, budget_items ≤ 50, `gift_in_kind` string ≤ 200, `event_id` string ≤ 36 or null. Rules do not look up the event. Each rule has a `test/rules/` test. `deleteHousehold` hard-deletes both collections (extend its test).
- All totals come from the pure function `eventTotals` in `domain/events/`: nothing stored. It uses `ledgerVisibility`, `balanceContribution` and `domain/money/` conversion. Outputs: Thu, Chi (refunds reduce it), Tổng, guest-list Tiền mừng total, difference, budget left or over, guest count, attendee count (yes + companions), Chi by category, gifts by relation, budget vs actual per `budget_items.category_id`. Other members' private-fund expenses are excluded from the viewer's numbers, and a footnote says so.
- Type and relation suggestion lists are derived (fixed list + those used in the household, case-insensitive dedupe), no list collection.
- Excel: build the `.xlsx` on device with the existing writer (Stories 5.1, 9.1); read with the existing `xlsx_reader`; no upload. Import row ID is UUID v5 `(hid, "event:<event_id>:guests|costs", row fingerprint)`, create-only, with `import_batch_id`; needs network; undo of a batch reuses Story 9.4. Amounts parsed as decimal strings, never `double`. Template has sheets Hướng dẫn, Khách mời, Chi phí with dropdown lists from the household; export has the same columns plus a Tổng kết sheet (round-trip testable).
- Ledger export gets an "Đám tiệc" column appended at the end (the first 14 template columns unchanged); JSON export gets `events`, `event_guests`, `event_id`, with `schema_version`.
- Read before editing: spine AD-3 to AD-6, AD-12, AD-20 to AD-22, AD-30. Follow `docs/riverpod-guide.md` (derived data in providers, `.select`, lazy lists).

## UX & Interaction Patterns

- Calm Layers widgets from Story 19.2: `GroupedList`, `TonalButton`, `DangerTonalButton` inside a `DangerZone`, `SegmentedControl`, inset inputs. No `OutlinedButton`, no new colour tokens.
- S48 (list, route `/household/events`, a child of the "Hộ và Cài đặt" hub): groups Sắp tới and Đã qua / Đã xong, `event-card` rows with signed Tổng, guest lookup (accent-insensitive, case-insensitive), ⋮ menu (deleted events and restore within 30 days, template). S49 (event detail, full-screen child of the hub, also opened from `event-chip`): `primary-tabs` Tổng quan · Chi phí · Khách mời, ⋮ menu, two columns on expanded. S50 is the create/edit form (including mark done / reopen and the danger zone). S51 is the guest sheet with "Lưu và thêm tiếp" quick-add mode (keeps relation, focus back to name, screen-reader announcement).
- S11 gets an "Đám tiệc" `input-chip` on Chi and Thu tabs only (switching to a transfer clears it with a notice). The Sổ and S14 filter gets an Đám tiệc field (7 fields). Reports (S16) get an Đám tiệc filter (default "Tất cả", "Không tính Đám tiệc" option, scope note).
- S49 Chi phí lists linked transactions as `day-group` and `transaction-row` and shows planned items as dimmed rows with "Ghi vào sổ" (prefills S11).
- Overview: `event-summary`, `budget-bar`, a strip reconciling guest-list Tiền mừng with recorded income plus a "Ghi phần chênh vào sổ" button (opens prefilled S11 Thu, never saves by itself; hidden when the difference is negative), and three `chart-frame`s (donut by category, budget vs actual, gifts by relation), each with a text summary and a screen-reader data table. Labels use only Thu, Chi, Tổng.
- Guest-row shows a `redeem` icon with gift text; the in-kind field is captioned "Chỉ ghi chú, không tính vào Tiền mừng". Delete guest is soft delete with a 5-second undo snackbar.

## Cross-Story Dependencies

- 15.1 (domain, store, Rules, `eventTotals`) underlies all. 15.2 (S48 to S50) comes before 15.3 (the chip opens S49 and its Chi phí tab replaces the empty state), 15.4 (the Khách mời tab) and 15.5 (Overview and the Tổng on S48 cards). 15.6 needs 15.4 (guests) and 15.3 (event-linked costs), and reuses import and undo from Stories 9.1, 9.4, 5.1.
- 15.3 touches the Ledger filters (Stories 4.13, 4.14), Reports, export (Stories 5.1, 5.2) and S11.
- Depends on Epic 14 (order), Epic 19 (widgets), Story 13.1 (income/expense colour pair), Story 4.19 (hub), `LedgerWriter`, `LedgerStore`, `ErrorReporter` filter (add a test for guest entities).
- Epic 16 Story 16.5 builds on this epic (gold gifts to gold accounts).
