---
title: 'Story 15.3: Gắn khoản Thu, Chi vào Đám tiệc'
type: 'feature'
created: '2026-12-13'
baseline_revision: 'd21fbb8c5696f4df621a2fb5a4f1bc4746a7fdf8'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-15-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-15-2-tao-sua-va-xem-danh-sach-dam-tiec.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Domain, DTO và `LedgerWriter` đã có `eventId` trên Thu/Chi (15.1) và màn Đám tiệc đã có (15.2), nhưng không màn nào gắn khoản Thu, Chi vào Đám tiệc, không dòng nào hiện `event-chip`, không bộ lọc Sổ/Báo cáo, không cột xuất, tab Chi phí của S49 còn trống (FR-63, UX-DR502).

**Approach:** Thêm `eventId` vào draft và use case ghi, chip "Đám tiệc" ở S11, `event-chip` trên mọi dòng giao dịch, trường lọc Đám tiệc ở Sổ/S14, bộ lọc "Không tính Đám tiệc" ở Báo cáo, cột "Đám tiệc" cuối ở xuất Excel/CSV và `events`, `event_guests`, `event_id` ở JSON, và tab Chi phí thật ở S49.

## Boundaries & Constraints

**Always:**
- Đọc trước khi sửa: spine AD-3 đến AD-6, AD-12, AD-30; `docs/riverpod-guide.md` mục 9. Dùng Calm Layers, `Symbols.*_rounded`, ARB `vi`/`en` cho mọi chuỗi (tiền tố `events*`, `record*`, `bookFilter*`, `reports*`, `exportColumn*`).
- **S11:** `input-chip` "Đám tiệc" cạnh Tag, Ảnh (chỉ tab Chi/Thu). Picker: Đám tiệc chưa xoá, Sắp tới trước, rồi 5 gần nhất, có ô tìm, bỏ chọn được; chip ghi "Đám tiệc · <tên>". Đổi sang Chuyển khoản thì bỏ `eventId` kèm dòng nhắc. Sửa, sao chép giữ `eventId`; khôi phục nháp (`RecordDraft`) giữ `eventId`. `TransactionDraft.eventId` → `Transaction.income/expense`; `update` phải xoá được (cờ hoặc sentinel). Khoản phí (`feeOf`) không có `eventId`. Ghi qua `LedgerWriter`, chạy offline. Route S11 nhận `eventId` tuỳ chọn (mở từ S49).
- **Dòng giao dịch:** Sổ (mọi cách xem), Home gần đây, S12, bảng S14 giữ dạng cũ, thêm đúng một `event-chip` (`Symbols.celebration_rounded` + tên), chạm mở `/household/events/<id>`; Đám tiệc đã xoá hiện "<tên> (đã xoá)" không chạm được; không hiện Khách mời, Ngân sách, tổng. Nhãn đọc màn hình có chip. Tên Đám tiệc tra từ snapshot (kể cả đã xoá), truyền qua constructor, không watch cả sổ trong hàng.
- **Số dư và tổng:** Thu/Chi gắn Đám tiệc tính như mọi giao dịch (số dư, tổng Sổ, Period card, Báo cáo mặc định "Tất cả"); unit test so tổng có và không `eventId`.
- **S49 tab Chi phí:** mọi Thu/Chi gắn Đám tiệc người xem thấy (theo `ledgerVisibility`), gom theo ngày bằng `day-group` + `transaction-row` của Sổ; tổng Thu và Chi ở đầu (theo Tiền chính); khoản dự kiến chưa có giao dịch cùng Danh mục gắn Đám tiệc → hàng mờ "Dự kiến · <số tiền>" + "Ghi vào sổ" (mở S11 tab Chi điền sẵn tên làm ghi chú, Danh mục, số tiền, Đám tiệc); nút "Ghi khoản chi" mở S11 tab Chi với Đám tiệc chọn sẵn; Người xem/ghi tạm khoá không thấy hai nút ghi. Trống → `EmptyState`.
- **Lọc Sổ/S14:** `BookFilter.eventIds` (nhiều lựa chọn, sau Tag; thêm `BookFilterField.events`; chip chỉ khi đang lọc; AND với chip khác; "Tổng của kết quả" theo cùng quy tắc).
- **Báo cáo:** lựa chọn Đám tiệc "Tất cả" (mặc định) / "Không tính Đám tiệc" / một Đám tiệc, giữ trong phiên như bộ lọc khác; mọi tab và tổng theo lựa chọn; chú thích phạm vi "Không gồm N Giao dịch của Đám tiệc" khi loại trừ.
- **Xuất:** Excel/CSV thêm cột "Đám tiệc" (tên, đã xoá thêm "(đã xoá)") ở **cuối**, 14 cột đầu của mẫu nhập không đổi, nhập bỏ qua cột này; JSON thêm `events`, `event_guests`, `event_id` trên giao dịch, `schema_version` tăng, đọc lại được bản cũ (không có Đám tiệc); theo quyền xem.
- **Riêng tư:** giao dịch trong Quỹ riêng của người khác không hiện ở tab Chi phí, Sổ, tổng của người khác. Không log, analytics, báo lỗi mang tên Đám tiệc hay số tiền.

**Never:**
- Không đổi Rules, DTO, `Event` domain của 15.1; không Khách mời, `eventTotals` hiển thị Tổng có dấu hay biểu đồ (15.4–15.5); không Excel nhập Đám tiệc (15.6).
- Không `Icons.*`, không `double` tiền, không `updated_at`, không commit file sinh, không truy vấn Firestore riêng.
- Không chạy `flutter test` đầy đủ, `npm test` đầy đủ, `integration_test`/`flutter drive`, goldens Linux.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Chọn rồi Lưu | S11 Chi, chọn "Cưới Hà" | Giao dịch có `eventId`; dòng Sổ có `event-chip` | — |
| Đổi sang Chuyển khoản | Đã chọn Đám tiệc | `eventId` bị bỏ, dòng nhắc | — |
| Đám tiệc đã xoá | Giao dịch có `eventId` của Đám tiệc xoá | "<tên> (đã xoá)", không chạm được | — |
| Quỹ riêng của Lan | Lan ghi Chi gắn Đám tiệc từ Quỹ riêng | Minh không thấy ở Sổ, S49, tổng; Lan thấy | — |
| Lọc "Không tính Đám tiệc" | Báo cáo | Tổng bỏ giao dịch có `eventId`, chú thích N | — |
| Xuất JSON bản cũ | `schema_version` cũ | Đọc được, không có Đám tiệc | — |

</intent-contract>

## Code Map

- Domain: `lib/domain/transactions/transaction.dart` 132/161/260–282 (`eventId` có sẵn); `transaction_use_cases.dart` 43 `TransactionDraft`, 256–300 `record`, 440–500 `update`; `record_draft.dart` (`RecordDraft`, `==`/`hashCode`); `lib/domain/proposals/confirm_proposal.dart` (builder khác của `TransactionDraft`).
- S11: `lib/presentation/record/record_form_screen.dart` `_tags` 293, chip `Wrap` 2377–2390, `_setKind` 1298, save 1840–1900, preload 668/700/803/1021; `record_fields.dart` 651 `RecordTagChip`, 687 `showRecordTagSheet`; `record_pickers.dart`; `lib/app/router.dart` ≈ 695 (tham số S11).
- Hàng: `book/transaction_row.dart` 45 `RowTag`, 78 `transactionTags`, 345–394; `book_labels.dart` 194/207; `book/book_table.dart` 796; `transaction_detail.dart` 419, 537, 945; `open_transaction_detail.dart`.
- Lọc Sổ: `lib/domain/reports/book_filter.dart` (`BookFilterField`, `matches`, `copyWith`, `==`); `book/book_filter_bar.dart` 56/138/394/586; `book_providers.dart` 700 `setTags`; `book_toolbar.dart` 522.
- Báo cáo: `reports/reports_providers.dart` 78–150 `ReportsChoice`, 187 `ReportsSelection`; `reports_screen.dart` 59/391; `lib/domain/reports/{income_expense_totals,category_breakdown,period_trend,report_breakdowns,budget_progress}.dart` (chỗ bỏ `excludeAdjustments`).
- Xuất: `lib/domain/import_export/ledger_export.dart` 17 `ExportColumn`, 95–125, 358; `ledger_json.dart` 30/195–290/417; `presentation/import_export/export_labels.dart` 51.
- S49: `presentation/events/event_detail_screen.dart` 222–233 (`_TabPlaceholder` cho `costs`), `events_providers.dart`; `domain/events/event_totals.dart` 119–180, `event_list.dart` 150; `book/day_group.dart`, `day_group_header.dart`.
- Test: `test/support/ledger_fixtures.dart` (`income/expense(eventId:)`, `event()`), `record_harness`, `book_harness`; `test/presentation/{record,book,events,reports}/`, `test/domain/{events,import_export,reports}/`; `integration_test/app_test.dart`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/**` (draft, use case, `BookFilter.eventIds`, báo cáo loại Đám tiệc, xuất cột và JSON, hàm thuần chọn Đám tiệc cho picker và khoản dự kiến chưa ghi) -- AC 1–6
- `lib/presentation/record/**`, `router.dart` -- chip, picker, giữ/bỏ `eventId`, tham số S11 -- AC 1
- `lib/presentation/book/**` -- `event-chip` ở Sổ, Home, S12, S14; trường lọc -- AC 2, 4
- `lib/presentation/reports/**` -- lựa chọn Đám tiệc, chú thích -- AC 5
- `lib/presentation/events/**` -- tab Chi phí -- AC 3
- `lib/presentation/import_export/**` -- nhãn cột -- AC 6
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới
- `test/**`, `integration_test/app_test.dart` (luồng chọn → Lưu → chip → S49 Chi phí → Báo cáo "Không tính Đám tiệc", `takeScreenshot` ở picker, dòng Sổ, S49 Chi phí; chỉ `flutter analyze`), goldens Windows màn đã đổi

**Acceptance Criteria:**
- Given S11 tab Chi/Thu, when chọn Đám tiệc và Lưu (offline được), then giao dịch có `eventId` qua `LedgerWriter`; sửa/sao chép giữ; Chuyển khoản không có chip và bỏ lựa chọn.
- Given giao dịch có `eventId`, when hiện ở Sổ, Home, S12, S14, then thêm đúng một `event-chip`, đã xoá thì "(đã xoá)" không chạm được; số dư và tổng không đổi so với không gắn (unit test).
- Given S49 tab Chi phí, when mở, then danh sách theo ngày, tổng Thu/Chi, khoản dự kiến chưa ghi với "Ghi vào sổ", nút "Ghi khoản chi"; Quỹ riêng người khác ẩn.
- Given bộ lọc Đám tiệc của Sổ/S14, when chọn, then chỉ giao dịch của chúng, AND với chip khác.
- Given Báo cáo "Không tính Đám tiệc", when đặt, then tổng và tab bỏ chúng, chú thích N.
- Given xuất, when Excel/CSV và JSON, then cột cuối "Đám tiệc", JSON có `events`, `event_guests`, `event_id`; bản JSON cũ vẫn đọc được.

## Spec Change Log

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: 29 findings (blind 12, edge-case 10, verification-gap 2, intent-alignment descriptive; overlaps share a root) — high 0, medium 0, low 4, false 0, maybe-false 0; the rest low and rejected
- findings:
  - `[low]` `patch` Doc comment of `_transferPrefillOf` sat on `_eventPrefillOf` in `router.dart` — fixed, each function has its own comment
  - `[low]` `patch` No provider-level test that trend, budget, account and creator figures follow the Reports event scope — added to `reports_event_scope_test.dart`
  - `[low]` `patch` No round-trip of the 15-column export through `parseTemplate` — added case in `template_import_test.dart`
  - `[low]` `reject` Planned-cost name and amount in the S11 route query — the same query already carries `amount` and transfer prefill; no logging of route locations is added
  - `[low]` `reject` Event not in snapshot at S11 start, missing event shows no chip, raw id in export — events are only hard-deleted inside a Command; the snapshot streams before the form is reachable
  - `[low]` `reject` Budget/Trend note counts N for the Reports range, planned item "recorded" by category only, categoryDeletedSuffix reused, duplicated `eventId` switch, small chip tap target, `eventCosts` wide date range — cosmetic or by the epic's ASSUMPTION; row stays the large target
  - `[low]` `reject` No private-fund test for S49 — visibility comes from `bookDays` / `ledgerVisibility`, which have their own tests
  - `[low]` `reject` JSON v2 unreadable by an older app, event without currency on export, stale event name in the ⋮ menu, event lost after a mistaken Transfer tab switch — by design or negligible
  - intent-alignment: reading A (full vertical slice) implemented; the integration flow is deferred to epic QA


## Design Notes

- Khoản dự kiến "đã ghi" khi `eventTotals.spentByCategory[categoryId]` không rỗng (ASSUMPTION của epic); khoản không Danh mục luôn là "dự kiến".
- Lọc Báo cáo là `ReportsChoice.eventScope` (all / excluded / một id), cùng chỗ `excludeAdjustments` đã bị bỏ trong các hàm tổng.

## Verification

**Commands (chế độ batch, chỉ test của file đã đổi):**
- `dart run build_runner build`, `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `flutter analyze`, `dart run tool/check_imports.dart` -- expected: sạch
- `flutter test <từng file test thêm/sửa>`; goldens Windows bằng `--update-goldens <file>` -- expected: qua
- `flutter test integration_test` / `flutter drive` -- deferred to epic QA

## Auto Run Result

Status: done

**Summary:** S11 chip and picker for an Event on Chi/Thu (`eventId` in `TransactionDraft` and `RecordDraft`, kept on edit, copy and draft restore, dropped on Transfer); `event-chip` on Book rows (also Home), S14, S12; Book/S14 filter `BookFilter.eventIds`; Reports `EventScope` (Tất cả, Không tính Đám tiệc, one event) with scope note; export column "Đám tiệc" last and JSON v2 with `events`, `event_guests`, `event_id` (v1 still reads); S49 Chi phí tab with totals, day groups, planned costs and "Ghi vào sổ"; ARB `vi`/`en`.

**Files:** `lib/domain/events/event_link.dart`, `lib/domain/reports/event_scope.dart`, `lib/presentation/events/{event_chip,event_costs_tab}.dart`, `lib/presentation/record/record_event_picker.dart`, `lib/presentation/reports/reports_event_scope.dart`, plus edits in transactions, import_export, reports, book, record, router, ARB; tests, Windows goldens, `integration_test/app_test.dart` (`_eventLinks`).

**Review:** 3 low patches applied, 0 deferred, rest rejected with reasons in the log. Follow-up review not recommended (patched: low 3, no high or medium).

**Verification:** `flutter analyze`, `dart format`, `check_imports` clean; `flutter test` on the changed test folders pass (domain, data, l10n, app, book, record, reports, events, budgets, trash, import_export, home). `integration_test` / `flutter drive`: deferred to epic QA.

**Residual risks:** `_eventLinks` flow never run (epic QA); chip tap target is compact; no Linux goldens; the expense total on S49 shows with the expense sign.
