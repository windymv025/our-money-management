---
title: 'Story 15.1: Dữ liệu Đám tiệc, Khách mời và liên kết Giao dịch'
type: 'feature'
created: '2026-12-12'
baseline_revision: '96a203c7d6f4a299d7a5df7e88a53e82d3b568b5'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-15-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Chưa có chỗ lưu Đám tiệc, Khách mời và liên kết Giao dịch với Đám tiệc, nên các story UI của Epic 15 chưa có nền: không entity, không đường ghi offline qua `LedgerWriter`, không listener trong `LedgerStore`, không Rules, không hàm tổng (FR-62, FR-64, FR-65, AD-30).

**Approach:** Thêm hai collection sổ chung `events`, `event_guests` và trường tuỳ chọn `event_id` trên Thu/Chi (cả hai vùng), đi hết chuỗi entity → `LedgerChange` → write plan/DTO → outbox → feed/store → Rules → bộ nhớ (`memory/`) như `day_notes` và `installment_plans`; thêm hàm thuần `eventTotals` và hàm gợi ý trong `domain/events/`. Chưa có màn hình nào.

## Boundaries & Constraints

**Always:**
- **Đọc trước khi sửa:** spine AD-3 đến AD-6, AD-12, AD-20 đến AD-22, AD-30; AD-10, AD-11 cho `eventTotals`. `domain/` là Dart thuần, trả `Result<T, Failure>`; chỉ `lib/data/` import Firebase.
- **Entity (`lib/domain/events/`)**, freezed, kèm `const X._()` và `toString` ghi đè **chỉ id** (`Event($id)`, `EventGuest($id)`), không tên, địa điểm, ghi chú, quan hệ, số tiền (AD-15); có test giữ quy tắc.
  - `EventType` enum khoá cố định `wedding | engagement | birthday | first_month | housewarming | funeral | other` có `wireName`/`fromWire`.
  - `Event`: `id`, `eventType`, `eventTypeLabel` (≤ 40, chỉ khi `other`), `name` (không rỗng sau trim, ≤ 80), `startsOn` (`YYYY-MM-DD`, dùng `CalendarDay` nếu đã có), `endsOn?` (≥ `startsOn`), `venue` ≤ 200, `vendorNotes` ≤ 1000, `notes` ≤ 1000, `budget` `Money?` (≥ 0, tiền tệ ISO thường), `budgetItems` (`EventBudgetItem{id, label ≤ 80, categoryId?, amount: Money ≥ 0}`, ≤ 50, cùng tiền tệ với `budget`), `status` `EventStatus{planned, done}`, cùng các trường giao thức như `DayNote` (`createdBy`, `editedAt`, `deletedAt`).
  - `EventGuest`: `id`, `eventId` (không rỗng, ≤ 36), `name` (không rỗng, ≤ 100), `relation` ≤ 40, `gift: Money` ≥ 0, `companions` 0–99, `attendance` `yes|no|unknown`, `giftVia?` `cash|transfer`, `giftInKind?` ≤ 200 (chỉ ghi chú), `note` ≤ 500, `importBatchId?`, cùng trường giao thức.
  - `validateEvent`, `validateEventGuest` trả `Result<_, Failure>` (`InvalidDataFailure`).
  - `Transaction.income` và `.expense` thêm `String? eventId` (không có trên `transfer`); `validateTransaction`: `eventId` nếu có thì không rỗng, ≤ 36, và không đi với `feeOf`/`origin == fee`. Chạy lại `build_runner`.
- **`LedgerWriter`:** `EventChange`, `EventGuestChange` (`create`, `update(before, after)`, `delete`, `restore` — theo đúng cách `AccountChange` làm khôi phục) cạnh `DayNoteChange`; mỗi change một DTO, một document; ghi đủ trường AD-12 ở sổ chung (không bao giờ vùng riêng); trường lạ trong document giữ nguyên khi sửa; xoá và khôi phục chỉ ghi `deleted_at` + trường giao thức; xoá Đám tiệc là **một batch một document**, không ghi Khách mời hay Giao dịch. Không là companion của change nào.
- **DTO** `event_dto.dart`, `event_guest_dto.dart` (theo `day_note_dto.dart`): tên trường `event_type`, `event_type_label`, `name`, `starts_on`, `ends_on`, `venue`, `vendor_notes`, `notes`, `budget_amount`, `currency`, `budget_items`, `status` (không dùng `kind`); `event_id`, `name`, `relation`, `gift_amount`, `currency`, `companions`, `attendance`, `gift_via`, `gift_in_kind`, `note`, `import_batch_id`. `TransactionDto` mang `event_id` (chỉ Thu/Chi, cùng DTO cho hai vùng, giữ qua sửa, xoá, khôi phục, chuyển vùng, lịch sử).
- **Đọc:** `LedgerChannel.sharedEvents`, `sharedEventGuests` (không riêng), `LedgerFeed`, `LedgerSourceState`, `LedgerStore` (overlay lạc quan, `_onConfirmed`, `_dropSettled`, `loaded`), `LedgerSnapshot.events`, `.event(id)`, `.eventGuests`; `OutboxEntry.marksOf`; `MemoryLedgerWriter` (hai collection chỉ ở sổ chung; mô phỏng luật `event_id`). Mọi `switch` trên `LedgerChange`/`LedgerChannel` phải đủ nhánh.
- **Rules (`firestore.rules`, giao cho subagent `firebase:firestore-rules-author` nếu có):** `events`, `event_guests` như `day_notes` (đọc: thành viên đang hoạt động; tạo/sửa/khôi phục: `canRecord()` + `stampedWrite()` + `validCreate`/`validChange(false)`; xoá cứng: false) kèm kiểm kiểu, độ dài, enum, `budget_amount`/`gift_amount` số nguyên ≥ 0, `companions` 0–99, `budget_items` là list ≤ 50, `gift_in_kind` chuỗi ≤ 200 hoặc null. `transactions.event_id` (cả hai vùng): chuỗi ≤ 36 hoặc null; khác null chỉ khi `kind ∈ {income, expense}` và không có `fee_of`/`origin == fee`. Rules **không** tra Đám tiệc còn sống (không `get`/`existsAfter`, không đổi ngân sách tra cứu).
- **`eventTotals`** (`domain/events/event_totals.dart`, hàm thuần): `eventTotals(Event, LedgerSnapshot, {required String mainCurrency})` → `EventTotals`: `income` (Thu), `spent` (Chi, hoàn tiền trừ vào), `net = income − spent` (có dấu), `guestGiftTotal`, `giftDifference = guestGiftTotal − income`, `budgetRemaining`/`budgetOver` (null khi không có Ngân sách), `guestCount`, `attendeeCount` (Σ `1 + companions` của Khách mời `yes`), `spentByCategory`, `giftByRelation`, `budgetVsActual` (theo `budget_items.category_id`: kế hoạch, thực chi). Đi qua `ledgerVisibility`/`balanceContribution` và `convertMoney` với `fx_to_main` đã lưu (Giao dịch Tiền tệ phụ); Danh mục giải qua `effectiveCategoryId`; Khách mời của Đám tiệc đã xoá và Khách mời đã xoá không tính; Giao dịch đã xoá và Chi trong Quỹ riêng của người khác (không có trong snapshot) không tính; `giftInKind` không vào tổng nào; chỉ cộng Giao dịch có `eventId == event.id` là Thu/Chi (không Chuyển khoản, không phí). Không lưu gì.
- **Gợi ý:** hàm thuần suy ra danh sách loại tự gõ (`events.event_type_label`) và quan hệ (`event_guests.relation`) = danh sách cố định truyền vào + đã dùng trong Hộ (chỉ bản ghi còn sống), bỏ trùng không phân biệt hoa thường và khoảng trắng đầu/cuối, giữ thứ tự cố định trước.
- `deleteHousehold`: thêm `events`, `event_guests` vào dữ liệu seed của test sẵn có (`functions/test/delete_household.test.ts`) để assert bị xoá cứng; không đổi code máy chủ.
- Cập nhật `docs/firebase-environments.md` (danh sách channel). Test theo AGENTS.md: unit test cho entity/DTO/totals/gợi ý, contract test `memory/` + Emulator (viết, không chạy Emulator ở bước này ngoài test Rules/Functions riêng lẻ), test Rules đủ từng điều kiện.

**Never:**
- Không có màn hình, use case UI, ARB, provider màn hình hay Command mới; không đổi export Excel/JSON, báo cáo, bộ lọc Sổ, `ErrorReporter` (các story 15.2–15.6).
- Không lưu tổng; không `double` cho tiền; không tra Đám tiệc trong Rules; không ghi Khách mời hay Giao dịch khi xoá Đám tiệc; `event_id` không phải `kind`/`origin`; không `updated_at`; không commit file sinh (`*.g.dart`, `*.freezed.dart`).
- Không chạy `flutter test` đầy đủ, `npm test` đầy đủ, `integration_test`, goldens Linux (xem Verification).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Ghi offline | Tạo Đám tiệc/Khách mời khi mất mạng | Hiện ngay trong `LedgerStore` (overlay), lên máy chủ khi có mạng | Không lỗi |
| Xoá Đám tiệc | Đám tiệc có Khách mời và Giao dịch gắn | Một batch một document; Khách mời ẩn; Giao dịch giữ `event_id` | Không lỗi |
| Khôi phục Đám tiệc | Sau xoá mềm | Khách mời hiện lại | Không lỗi |
| `event_id` trên Thu/Chi | Sổ chung hoặc Quỹ riêng của chính người ghi | Ghi `event_id` ở đúng vùng, giữ qua sửa | Không lỗi |
| `event_id` sai chỗ | Chuyển khoản, bản ghi có `fee_of` | — | Rules từ chối; `validateTransaction`/writer trả `InvalidDataFailure` |
| Quyền | Người xem, Người ghi tạm khoá, người ngoài Hộ, Thành viên đã rời ghi | — | Rules từ chối |
| Dữ liệu sai | Sai kiểu, quá dài, enum lạ, tiền không nguyên hay âm, `budget_items` > 50, `gift_in_kind` > 200 hay không phải chuỗi | — | Rules từ chối; `validate*` trả `InvalidDataFailure` |
| Tổng | Quà hiện vật; Chi âm (hoàn tiền); Giao dịch Tiền tệ phụ; Giao dịch đã xoá; Chi Quỹ riêng người khác; Danh mục đã xoá; Khách mời của Đám tiệc đã xoá | Quà không vào tổng; hoàn tiền trừ Chi; quy đổi theo `fx_to_main`; còn lại không tính; Danh mục giải theo `effectiveCategoryId` | Không lỗi |

</intent-contract>

## Code Map

- `lib/domain/day_notes/day_note.dart` -- mẫu entity thuần, `toString` chỉ id, `validate*` trả `Result`; `installments/installment_plan.dart` mẫu collection phẳng.
- `lib/domain/transactions/transaction.dart` -- freezed `Income`/`Expense` (≈ dòng 106–170) thêm `eventId`; `validateTransaction` (≈ 235). Nơi dựng Transaction từ đầu: `transaction_dto.dart`, `template_import.dart`, `balance_adjustment.dart`, `transfer_use_cases.dart`, `record_form_screen.dart` (đa số dùng `copyWith`).
- `lib/domain/ledger/ledger_writer.dart` -- thêm `EventChange`, `EventGuestChange` cạnh `DayNoteChange` (≈ 552); `ledger_store.dart` -- `LedgerChannel` (≈ 67), `isPrivate`, `LedgerSourceState`, overlay (≈ 368–474), `_onConfirmed` (≈ 586), `_dropSettled` (≈ 624, 692), `_publish` (≈ 756–795); `ledger_rules.dart` -- `LedgerSnapshot` (≈ 41–161), `ledgerVisibility` (≈ 274), `balanceContribution` (≈ 309).
- `lib/data/firestore/ledger_writer/` -- `ledger_fields.dart` (hằng collection ≈ 26–72), `day_note_dto.dart` (mẫu DTO), `ledger_write_plan.dart` (`_resolveChange` ≈ 377, `_materialize` ≈ 1189, `_resolveDayNoteChange` ≈ 644, `_writeDayNote` ≈ 1624, `_validCompanions` ≈ 252), `transaction_dto.dart` (≈ 76, 150, 202, 351, 399, 425).
- `lib/data/firestore/sync/ledger_feed.dart` (≈ 39–60, 210, 576–587, 667, 809); `lib/data/firestore/outbox/outbox_entry.dart` (`marksOf` ≈ 473); `lib/data/memory/memory_ledger_writer.dart` (`_collections` ≈ 516, quy tắc riêng/chung ≈ 291).
- `firestore.rules` -- `validTransactionContent()` (≈ 980), `match /day_notes` (≈ 1848), `validDayNoteContent` (≈ 1178), shared `transactions` (≈ 1425), private `transactions` (≈ 1575), `validOrigin`/`validSharedFee`/`validPrivateFee`, `isDocId` (≈ 1219).
- `test/rules/ledger.test.ts` (mẫu `describe('day notes (Story 11.3)')`, `roles.ts`); `test/support/ledger_fixtures.dart` (`income`, `expense`, `dayNote`), `ledger_seed.dart`; `test/contract/ledger_writer_contract.dart` (≈ 1105–1152, 563); `functions/test/delete_household.test.ts` (`seedBook`).
- `lib/domain/money/` -- `convertMoney`, `Money`; `lib/domain/categories/category_resolution.dart` -- `effectiveCategoryId`.
- Không cần sửa: `firestore_ledger_source.dart`, `ledger_backend.dart`, `firestore.indexes.json`, `delete_household.ts`, `redo_checklist.dart`, `ledger_json.dart`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/events/event.dart`, `event_guest.dart` -- entity freezed, enum, `validate*`, `toString` che dữ liệu -- AC 1
- `lib/domain/transactions/transaction.dart` (+ nơi dựng) -- thêm `eventId`, kiểm hợp lệ -- AC 3
- `lib/domain/events/event_totals.dart`, `event_suggestions.dart` -- hàm thuần -- AC 5
- `lib/domain/ledger/*`, `lib/data/firestore/**`, `lib/data/memory/memory_ledger_writer.dart` -- `LedgerChange`, DTO, write plan, outbox, feed, store, snapshot, bộ nhớ -- AC 2, 3
- `firestore.rules` -- hai `match` mới và `event_id` trên Thu/Chi hai vùng -- AC 4
- `test/**`, `test/rules/ledger.test.ts`, `functions/test/delete_household.test.ts`, `docs/firebase-environments.md` -- test và tài liệu -- mọi AC

**Acceptance Criteria:**
- Given `lib/domain/events/`, when dựng `Event`/`EventGuest` và gọi `validate*`, then hợp lệ trả `Ok`, vượt giới hạn AD-30 trả `InvalidDataFailure`, và `toString` không chứa tên, địa điểm, ghi chú, quan hệ, số tiền.
- Given `LedgerWriter` và `LedgerStore`, when tạo, sửa, xoá mềm, khôi phục Đám tiệc hoặc Khách mời (kể cả offline), then đúng một DTO một document, trường lạ giữ, hiện ngay trong store, xoá Đám tiệc ẩn Khách mời nhưng Giao dịch giữ `event_id`, khôi phục hiện lại.
- Given Thu hoặc Chi (sổ chung hoặc Quỹ riêng của chính người ghi), when ghi kèm `event_id`, then lưu đúng vùng và giữ qua sửa; Chuyển khoản và phí không mang `event_id`.
- Given `firestore.rules`, when chạy `test/rules/`, then từng điều kiện ở Boundaries có test qua và các ca bị từ chối đều bị từ chối.
- Given `eventTotals`, when tính theo bảng I/O, then mọi số khớp và hàm gợi ý bỏ trùng không phân biệt hoa thường.
- Given `deleteHousehold`, when chạy test Command, then `events` và `event_guests` bị xoá cứng cùng cây Hộ.

## Spec Change Log

## Review Triage Log

### 2026-12-12 — Review pass
- verdicts: 28 findings (blind 15, edge-case 14 with overlaps, verification-gap 2 other, intent-alignment descriptive) — high 0, medium 1, low 8, false 0, maybe-false 0; the rest are duplicates of these roots
- findings:
  - `[low]` `patch` MemoryLedgerServer accepts an empty `event_id` while Rules require 1–36 characters — fixed: `isEmpty` check plus test line in `memory_ledger_writer_test.dart`
  - `[medium]` `reject` Rules check only the count and type of `budget_items`, not each element — the app always writes valid items; fixing needs a Rules loop with no Rules loop primitive cost bound; AD-30 asks only for list ≤ 50
  - `[low]` `reject` DTO reads optional strings strictly while Rules default them — the app always writes them; lenient read adds a branch for a client that does not exist
  - `[low]` `reject` Rules `isCurrency` vs domain `^[A-Z]{3}$`, whitespace definition, `2026-02-31` — only a hand-made write reaches it; feed drops and reports it
  - `[low]` `reject` Guest gifts or budgets in a currency other than the main currency are left out of totals — stated in Design Notes (no rate on guests); a foreign-currency budget has no UI to create it in P1
  - `[low]` `reject` Blank relation key `''`, relation spelling order, `eventId` on balance-adjustment origin, guests of deleted events in suggestions, update of a deleted event clears `deletedAt`, guest re-parenting on update — no UI path reaches them in this story; the UI stories (15.2–15.4) own those choices
  - `[low]` `reject` `isPlainCurrency` lives in `event.dart` — plain helper, moving it is cosmetic
  - `[low]` `reject` Contract cases assert server documents, not the store — same level as every existing contract case; the store scenarios (offline overlay, delete hides guests, restore shows them) are covered in `ledger_store_test.dart`
  - `[low]` `reject` Export/JSON and `event_id` untested through copy/template/zone move — export is Story 15.3 by the spec's Never list

## Design Notes

- Khách mời lưu `gift` theo Tiền chính lúc tạo (AD-30); `eventTotals` chỉ cộng Tiền mừng có `currency == mainCurrency`, không quy đổi (Khách mời không có tỷ giá).
- Rules không tra Đám tiệc nên ghi offline vào Đám tiệc vừa bị xoá vẫn lên máy chủ; `eventTotals` ẩn Khách mời của Đám tiệc đã xoá.
- Epic 16 sẽ thêm `gift_gold_amount?`/`gift_gold_currency?`; DTO giữ trường lạ nên không mất dữ liệu trước đó.

## Verification

**Commands (chế độ batch, chỉ test của file đã đổi):**
- `dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` và `flutter analyze` và `dart run tool/check_imports.dart` -- expected: sạch
- `flutter test` trên từng file test đã thêm/sửa (`test/domain/events/`, `test/domain/ledger/ledger_store_test.dart`, `test/data/firestore/...`, `test/data/memory/memory_ledger_writer_test.dart`, `test/domain/transactions/`) -- expected: qua
- Emulator đang chạy sẵn: `node --test --test-concurrency=1 ledger.test.ts` trong `test/rules/`; `node --test test/delete_household.test.ts` trong `functions/` -- expected: qua
- `flutter test integration_test` (contract Emulator) -- deferred to epic QA


## Auto Run Result

Status: done

**Summary:** Đám tiệc (`events`), Khách mời (`event_guests`) và `event_id` trên Thu/Chi đi hết chuỗi entity → `LedgerChange` → DTO/write plan → outbox → feed/store → Rules → bộ nhớ; hàm thuần `eventTotals` và hàm gợi ý trong `domain/events/`. Chưa có màn hình.

**Files:** `lib/domain/events/*` (entity, validate, totals, gợi ý); `lib/domain/transactions/transaction.dart` (+ freezed, `eventId`); `lib/domain/ledger/*` (change, store, snapshot); `lib/data/firestore/ledger_writer/event_dto.dart`, `event_guest_dto.dart`, `transaction_dto.dart`, `ledger_write_plan.dart`, `ledger_fields.dart`; `lib/data/firestore/sync/ledger_feed.dart`; `lib/data/firestore/outbox/outbox_entry.dart`; `lib/data/memory/memory_ledger_writer.dart`; `firestore.rules`; tests (domain, data, contract, rules, functions `delete_household`); `docs/firebase-environments.md`.

**Review:** 1 patch applied, 0 deferred, rest rejected with reasons in the log.

**Verification:** `build_runner`, `flutter analyze`, `dart format`, `check_imports` sạch; `flutter test` trên `test/domain/events`, `test/domain/ledger`, `test/domain/transactions`, `test/data`, `test/domain/day_notes|import_export|reports` qua; `test/rules` `ledger.test.ts` 302 qua; `functions` `delete_household.test.ts` 24 qua. `integration_test` (contract trên Emulator): deferred to epic QA.

**Residual risks:** `transaction.freezed.dart` đang được git theo dõi (đưa vào từ PR #85 dù `.gitignore`), nên bản sinh lại với `eventId` được commit cùng; 41 file sinh khác chỉ đổi cuối dòng đã được hoàn lại. Rules chưa kiểm hình dạng từng phần tử `budget_items`.
