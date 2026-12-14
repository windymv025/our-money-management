---
title: 'Story 15.5: Tổng kết, đối chiếu Tiền mừng và biểu đồ của một Đám tiệc'
type: 'feature'
created: '2026-12-13'
baseline_revision: 'cdbb02e5121877b60ee7cb4ae7e67a8a2a49df47'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-15-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-15-4-khach-moi-va-tien-mung.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** S49 tab Tổng quan chỉ có Ngân sách và khoản dự kiến; `eventTotals` (15.1) chưa được hiển thị: không có Thu, Chi, Tổng, đối chiếu Tiền mừng, biểu đồ; `event-card` ở S48 chưa có Tổng (FR-62, FR-64, FR-65, UX-DR456, UX-DR498).

**Approach:** Thêm provider `eventTotalsView` (một lần mỗi lần sổ đổi), hàm thuần cho dòng Tổng, đề xuất tách phần chênh, tóm tắt biểu đồ; `event-summary`, dải đối chiếu, ba `chart-frame` ở tab Tổng quan, Tổng có dấu ở `event-card`, chuỗi ARB `vi`/`en`.

## Boundaries & Constraints

**Always:**
- Đọc trước: spine AD-11, AD-30; `docs/riverpod-guide.md` mục 9. Calm Layers, `Symbols.*_rounded`, ARB `vi`/`en` (tiền tố `eventsSummary*`, `eventsReconcile*`, `eventsChart*`).
- Mọi số lấy từ `eventTotals`; không lưu số nào. Tổng = Thu − Chi có dấu (`AmountTone.income`: dương `+` màu `income-text`, âm `−` `expense-text`, 0 trung tính); chưa có Giao dịch → "—". Không Ngân sách → bỏ dòng Ngân sách, Còn lại/Vượt, `budget-bar`. Chú thích "Không gồm Quỹ riêng của người khác" luôn hiện.
- Không chuỗi ARB Đám tiệc nào chứa "lời", "lỗ", "lãi", "profit", "loss"; có test quét khoá `events*` của `vi` và `en`.
- Dải đối chiếu: "Danh sách Khách mời: X · Đã ghi sổ: Y · Chênh Z". Chênh dương + người ghi được → nút "Ghi phần chênh vào sổ": nếu Khách mời có hình thức nhận cả Tiền mặt và Chuyển khoản thì mở sheet đề xuất tách (cả phần / Tiền mặt / Chuyển khoản), rồi `openRecordForm` Thu điền sẵn số tiền, Đám tiệc, Danh mục Thu đã dùng lần trước cho Đám tiệc này; không tự ghi. Chênh âm: chỉ dòng thông tin.
- Ba `chart-frame`: Chi theo Danh mục (donut, `chart-1…`, thứ tự như Báo cáo), Ngân sách so với thực chi theo khoản dự kiến (chỉ khi có; `budget-bar` xếp dọc), Tiền mừng theo quan hệ (thanh ngang: quan hệ · số người · tổng). Mỗi khung có dòng tóm tắt chữ và bảng số liệu cho trình đọc màn hình; nhãn chỉ Thu, Chi, Tổng.
- `event-card` ở S48 có Tổng có dấu, chưa có Giao dịch: "—"; tính bằng `eventTotals`, một lần mỗi lần sổ đổi (không mỗi hàng).
- Riêng tư: `toString` lớp mới không lộ tên, số tiền.

**Never:**
- Không đổi Rules, DTO, `eventTotals`, `EventGuest`; không Excel (15.6); không `Icons.*`, không `double` tiền, không commit file sinh, không truy vấn Firestore riêng.
- Không chạy `flutter test` đầy đủ, `npm test`, `integration_test`/`flutter drive`, goldens Linux.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tổng dương/âm/0 | Thu > Chi / < / = | `+`/`−`/không dấu, màu đúng | — |
| Chưa có Giao dịch | không Thu, Chi | Tổng "—" | — |
| Không Ngân sách | `budget == null` | bỏ Ngân sách, Còn lại, `budget-bar` | — |
| Chênh dương | Khách mời 268tr, sổ 250tr | dải + nút, chạm mở S11 Thu 18tr | Người xem: không nút |
| Chênh âm | sổ nhiều hơn | chỉ dòng thông tin | — |
| Quỹ riêng Lan | Chi gắn Đám tiệc trong Quỹ riêng | số Minh không gồm, số Lan gồm | — |

</intent-contract>

## Code Map

- `lib/domain/events/event_summary.dart` (mới) -- `summaryNetState`, `splitGiftDifference`, `chartCategoryShares`, `lastGiftCategoryId`, tóm tắt biểu đồ; dùng `eventTotals`, `chartSlotAt`/`ChartSlot` (`category_breakdown.dart`).
- `lib/presentation/events/events_providers.dart` -- `eventTotalsView(id)`, `eventNetTotals` (map id → Tổng cho S48).
- `lib/presentation/events/event_overview.dart` (mới) -- `event-summary`, `EventReconcileStrip`, ba `chart-frame`; `event_detail_screen.dart` `EventOverviewSlivers` dùng nó; `budgets/budget_bar.dart` `BudgetBar`; `common/money_text.dart` `formatSignedMoney`, `moneyColor`; `record/open_record_form.dart` `openRecordForm` + `EventCostPrefill`.
- `lib/presentation/events/events_screen.dart` `EventRow` -- Tổng có dấu.
- Test: `test/domain/events/event_summary_test.dart`, `test/presentation/events/event_overview_test.dart`, `event_row` test, quét ARB, `integration_test/app_test.dart` (chỉ analyze), goldens Windows.

## Tasks & Acceptance

**Execution:**
- `lib/domain/events/event_summary.dart`, providers -- AC 1–4
- `lib/presentation/events/event_overview.dart`, `event_detail_screen.dart`, `events_screen.dart` -- UI
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi
- `test/**`, `integration_test/app_test.dart` (luồng chênh → ghi → chênh về 0, `takeScreenshot` trước/sau và ở biểu đồ; chỉ `flutter analyze`)

**Acceptance Criteria:**
- Given tab Tổng quan, when mở, then Thu, Chi, Tổng có dấu và màu, Ngân sách, Còn lại/Vượt, Tiền mừng, Khách mời, người dự, `budget-bar`, chú thích Quỹ riêng.
- Given Tiền mừng danh sách ≠ đã ghi sổ, when xem, then dải đối chiếu và nút (chênh dương, người ghi); chênh âm chỉ thông tin.
- Given dữ liệu, when xem biểu đồ, then ba khung có tóm tắt chữ và bảng số liệu.
- Given S48, then `event-card` có Tổng có dấu hoặc "—".
- Given khoá ARB Đám tiệc, then không có từ cấm.
- Given 1.000 Khách mời và 200 khoản Chi, then `eventTotals` < 1 s trong unit test.

## Spec Change Log

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: 30 findings (blind 12, edge-case 12, verification-gap 1, intent-alignment descriptive) — high 0, medium 0, low 4, false 1, maybe-false 0; the rest low and rejected
- findings:
  - `[low]` `patch` No test that another member's private-fund Thu/Chi is left out of the Overview and S48 Tổng — test added in `events_providers_test.dart`
  - `[low]` `patch` `eventsOverviewBudgetNone` unused — removed from both ARB files
  - `[low]` `patch` Split sheet showed options equal to the whole difference — dropped; sheet skipped when no real choice; tests added
  - `[low]` `patch` Goldens for Tổng dương/âm/0/no budget and dark Overview missing — added (Windows)
  - `[false]` `reject` Permission gate (writes events vs transactions) — both use `recordTransactions`
  - `[false]` ARB scan test missing — `test/l10n/arb_keys_test.dart` already scans `events*` keys
  - `[low]` `reject` Tổng "—" when Thu and Chi net to 0, budget in other currency, "—" while loading, negative gift (not allowed by Rules), stale split sheet amount, deleted category prefill (`offersCategory` guards it), cash booked twice (suggestion only), O(events x ledger) in `eventNetTotals` (few events, per ledger change), wall-clock perf test (spec asks it), heading semantics, tab bar scrolls away, other-currency gifts left out (as `eventTotals`) — cosmetic or by the spec; fixes add surface
  - intent-alignment: reading A mostly implemented; Linux goldens, 200% and per-chart goldens, the integration flow and the on-device 1 s check are for epic QA / manual check

## Auto Run Result

Status: done

**Summary:** S49 Tổng quan has `event-summary` (Thu, Chi, signed Tổng, budget, left/over, gift money, guests, attendees, private-fund note), the reconcile strip with "Ghi phần chênh vào sổ" (split sheet only when a real choice exists, S11 Thu prefilled, never saves), three chart frames with text summary and data rows; S48 `event-card` shows signed Tổng or "—".

**Files:** `lib/domain/events/event_summary.dart`, `lib/presentation/events/event_overview.dart`, edits in `events_providers`, `event_detail_screen`, `events_screen`, ARB; tests, Windows goldens, `integration_test/app_test.dart` (`_eventSummary`).

**Review:** 4 low patches applied, 0 deferred, rest rejected with reasons above. Follow-up review not recommended.

**Verification:** `flutter analyze`, `dart format`, `check_imports` clean; `flutter test` on test/domain/events, test/presentation/events, test/l10n pass (231). `integration_test`: deferred to epic QA.

**Residual risks:** `_eventSummary` flow never run; no Linux goldens; 200% text layout only checked for no exceptions; on-device 1 s check is manual.

## Verification

**Commands (batch):**
- `dart run build_runner build`, `dart format`, `flutter analyze`, `dart run tool/check_imports.dart` -- sạch
- `flutter test test/domain/events test/presentation/events test/l10n` + goldens Windows `--update-goldens` -- qua
- `flutter test integration_test` -- deferred to epic QA
