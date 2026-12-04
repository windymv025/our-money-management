---
title: 'Story 4.2: Bộ chọn khoảng và cách xem Lịch'
type: 'feature'
created: '2026-12-03'
baseline_revision: '27d795ecd1beff512ec181cb7042a84cecb22ccd'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Sổ (S13/S14) chỉ xem được Kỳ hiện tại theo ngày: không lùi/tiến Kỳ, không đổi loại khoảng, không có cách xem Lịch (FR-25, UX-DR187, UX-DR188, UX-DR207, UX-DR298, UX-DR307, UX-DR358).

**Approach:** Thêm vào đầu Sổ (compact/medium) `view-switcher` Ngày · Lịch · Tuần · Tháng · Tổng kết và `period-selector` `‹ khoảng ›` với bottom-sheet "Khoảng báo cáo" (Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn). Lựa chọn (cách xem, loại khoảng, mốc) là trạng thái phiên của Sổ; khoảng thật tính từ cài đặt Hộ (`periodStartDay`, `weekStartDay`) bằng hàm thuần ở `domain/period/`. Ngày và S14 hiện Giao dịch của khoảng đã chọn; Lịch vẽ khoảng đó thành lưới tuần gồm `calendar-cell` Thu/Chi có dấu, thẻ tổng có Còn lại; chạm ô → Ngày ở ngày đó.

## Boundaries & Constraints

**Always:**
- Mọi số liệu từ `LedgerStore` duy nhất qua `bookDays` (đã dùng `ledgerVisibility` + `incomeExpenseShare`); gom theo `occurredOn` (AD-9); không lưu gì, không ghi Firestore, không ghi Giao dịch (AD-11).
- Mặc định: cách xem Ngày, loại Tháng (Kỳ), Kỳ chứa hôm nay (giữ hành vi hiện tại). Khoảng được tính lại khi Hộ đổi `periodStartDay`/`weekStartDay` hoặc ngày hôm nay đổi, vì trạng thái chỉ lưu loại + ngày mốc, không lưu ranh giới (trừ Tuỳ chọn lưu nguyên khoảng). Đổi Hộ → trạng thái về mặc định.
- Loại khoảng: Tuần = 7 ngày từ `weekStartOf(mốc, weekStartDay)`; Tháng = `periodRangeOf(mốc, startDay)`; Năm = `yearRange(yearOf(mốc))` (12 Kỳ, như S26); Tuỳ chọn = khoảng người dùng chọn. `‹`/`›` lùi/tiến đúng một đơn vị của loại; Tuỳ chọn dịch đi đúng số ngày của khoảng.
- Chọn Tuần/Tháng/Năm trong sheet: mốc = hôm nay nếu hôm nay nằm trong khoảng đang xem, ngược lại ngày đầu khoảng đang xem. Chọn Tuỳ chọn: `showDateRangePicker` (khởi đầu = khoảng đang xem, 2000-01-01…2100-12-31); huỷ → không đổi. Chọn lại loại đang chọn (trừ Tuỳ chọn) chỉ đóng sheet.
- Nhãn bộ chọn: `homePeriodRange(formatDay(đầu), formatDay(cuối))`; dòng phụ: Tháng → "Kỳ bắt đầu ngày {n}", Tuần → "Tuần", Năm → "Năm {yyyy}", Tuỳ chọn → "Tuỳ chọn". Nhãn là nút có nhãn đọc "{loại}, {khoảng}. Đổi khoảng"; tooltip mũi tên theo loại ("Kỳ trước/sau", "Tuần trước/sau", "Năm trước/sau", "Khoảng trước/sau"). Sheet dùng `PickerSheetFrame` + dòng có dấu check; dòng đang chọn có dòng phụ là khoảng hiện tại.
- `view-switcher`: 5 đoạn trong một dải cuộn ngang, đoạn chọn nền `primary` + chữ đậm (không chỉ bằng màu), mỗi đoạn đọc "đã chọn"/nút, vùng chạm ≥ 48. Chỉ có trên compact/medium; expanded (S14) chỉ có `period-selector` trên bảng, luôn là bảng. Tuần · Tháng · Tổng kết chưa làm ở story này: hiện thẻ tổng + empty-state "Cách xem này sắp có" (4.3, 4.4 thay thế).
- Thẻ tổng của Sổ là `PeriodCard` của khoảng đang xem: chip "Ngày x/y" chỉ khi loại Tháng và khoảng chứa hôm nay; nhãn "Còn lại trong Kỳ" cho loại Tháng, "Còn lại" cho loại khác; giữ hai dòng phạm vi. Home không đổi, không có bộ chọn.
- Lịch: hàng tiêu đề 7 thứ viết tắt bắt đầu từ `weekStartDay`; các hàng tuần phủ từ `weekStartOf(đầu khoảng)` tới hết tuần chứa cuối khoảng, dựng lười (Năm ~53 hàng). Ô trong khoảng: số ngày; dòng 1 Thu "+…" (`incomeText`), dòng 2 Chi "−…" (`expenseText`), số không ký hiệu tiền, chỉ hiện dòng có giá trị ≠ 0, chữ co lại cho vừa (không tràn); hôm nay có vòng 2 px `primary`. Ô ngoài khoảng: số ngày màu `onSurfaceVariant`, không số tiền, không chạm, không đọc.
- Mỗi ô trong khoảng là một mục đọc, nhận tiêu điểm cả khi trống: "Thứ Ba, 24 tháng 11: Thu 5.000.000 đồng, Chi 392.000 đồng" (ngày có Giao dịch hiện, đọc cả hai số kể cả 0), "Thứ Tư, 25 tháng 11, không có Giao dịch"; hôm nay thêm ", hôm nay". Tiếng Anh "Tuesday, November 24: …".
- Chạm/kích hoạt ô → cách xem Ngày, giữ khoảng, danh sách mở với nhóm ngày đó ở đầu (hoặc nhóm cũ hơn gần nhất nếu ngày đó trống; cuối danh sách nếu không còn nhóm nào); cuộn lên vẫn thấy ngày mới hơn và thẻ tổng. Đổi cách xem bằng switcher hoặc đổi khoảng thì bỏ ngày neo.
- Cỡ chữ (đo `textScaler.scale(10)/10`): > 1.3 → ô chỉ hiện dòng Chi; ≥ 1.75 → Lịch thành danh sách theo tuần: tiêu đề tuần (ngày đầu – cuối, cắt theo khoảng), mỗi ngày trong khoảng một hàng Thu / Chi / Còn lại, cùng nhãn đọc và hành vi chạm như ô. Không tràn ở 360 px, 200%.
- Chuỗi chỉ qua ARB `vi`/`en`; số tiền qua `formatMoneyNumber`/`spokenMoney`; tên thứ qua `bookWeekday` và thêm select viết tắt. `domain/` thuần Dart.

**Never:**
- Không vuốt ngang để đổi khoảng; không thêm bộ chọn vào Home; không làm nội dung Tuần/Tháng/Tổng kết (4.3, 4.4), lọc/tìm (4.5), Ghi chú theo ngày, Carry-over, Notes.
- Không query Firestore riêng, không `limit`, không lưu lựa chọn vào máy hay `users/{uid}` (màn mở đầu là Story 13.2), không đổi Rules/Functions.
- Không thêm golden mới (chỉ cập nhật golden có sẵn khi UI đổi có chủ đích).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Mặc định | Hôm nay 24/11/2026, Kỳ từ ngày 5 | Ngày; nhãn "05/11/2026 – 04/12/2026", dòng phụ "Kỳ bắt đầu ngày 5" | — |
| Lùi Kỳ | Chạm `‹` | "05/10/2026 – 04/11/2026"; thẻ tổng và danh sách theo Kỳ đó, không chip ngày | — |
| Tuần | Sheet → Tuần, tuần từ Thứ Hai | "23/11/2026 – 29/11/2026"; `›` → 30/11–06/12 | — |
| Năm | Sheet → Năm, Kỳ từ ngày 5 | "05/01/2026 – 04/01/2027" | — |
| Tuỳ chọn | Chọn 10/11–12/11 rồi `›` | Khoảng 10/11–12/11, rồi 13/11–15/11 | Huỷ picker → giữ khoảng cũ |
| Đổi cài đặt Hộ | Đang xem Kỳ hiện tại, Hộ đổi Kỳ sang ngày 25 | Nhãn thành "25/10/2026 – 24/11/2026" ngay | — |
| Lịch | Kỳ 05/11–04/12, tuần từ Thứ Hai | 5 hàng 02/11–06/12; 02–04/11 và 05–06/12 mờ; ô 24/11 "+5.000.000", "−395.300", vòng hôm nay | — |
| Chạm ô | Chạm 23/11 trong Lịch | Ngày, nhóm 23/11 ở đầu danh sách | Ngày trống → nhóm cũ hơn gần nhất |
| Chữ 150% / 200% | Lịch | 150%: ô chỉ có dòng Chi; 200%: danh sách theo tuần, không tràn ở 360 px | — |
| Expanded | 1280 px, đang chọn Lịch | Bảng S14 của khoảng đang chọn + `period-selector`, không switcher | — |

</intent-contract>

## Code Map

- `lib/presentation/book/book_screen.dart` -- `BookBody`: trạng thái tải/rỗng, danh sách Ngày (`CustomScrollView` key `book-list`, `findChildIndexCallback`, `RowFocusGroup.order`), nhánh expanded → `BookTable`; `BookEmptyPeriod` ("Kỳ này chưa có Giao dịch").
- `lib/presentation/book/book_providers.dart` -- `BookView` (đang có `Period period`), `bookViewProvider` (tính `currentPeriod` từ `appClockProvider` + `periodStartDay`, gọi `bookDays`), `periodDayOf`. Nơi thêm Notifier trạng thái phiên (`@riverpod`, `build` watch id Hộ để tự reset) và cho `bookViewProvider` đọc nó.
- `lib/domain/reports/book_days.dart:102` -- `bookDays(snapshot, from:, to:, mainCurrency:)`: chỉ trả ngày có Giao dịch hiện, mới nhất trước; Lịch tự điền ngày trống theo `CalendarDay`.
- `lib/domain/reports/account_detail.dart:131-185` -- `DayRange`, `periodRangeOf`, `shiftPeriod`, `yearRange`, `yearOf` (dời sang `domain/period/`, `account_detail.dart` re-export để S26 và test không đổi).
- `lib/domain/period/period.dart` -- `Period`, `currentPeriod`, `weekStartOf`, `defaultWeekStartDay`; `lib/domain/period/calendar_day.dart` -- `CalendarDay.addDays`, `weekday`, `utcMidnight`; `lib/domain/period/day_format.dart` -- `formatDay` (chỉ ký hiệu `en_US`).
- `lib/domain/household/household.dart` -- `CurrentHousehold.periodStartDay`, `weekStartDay` (4.1).
- `lib/presentation/home/period_card.dart` -- `PeriodCard(period, currency, language, income, expense)`: chip `homePeriodDay`, nhãn `homePeriodRemaining`, hai dòng phạm vi; Home (`home_body.dart:154`) phải giữ nguyên.
- `lib/presentation/book/book_table.dart:136,317-348` -- `BookTable(view, periodCard, padding)`; caption `bookTableCaption(homePeriodRange(view.period…))` cần đọc khoảng mới; chèn `period-selector` trên bảng.
- `lib/presentation/book/day_group_header.dart:21-32,143-153` -- `dayHeadingText`, `_signed` (dấu kể cả 0, `minusSign`), mẫu `Semantics(label…, excludeSemantics)`.
- `lib/presentation/accounts/account_detail_screen.dart:542-630` -- mẫu `_ModeSwitcher` (SegmentedButton màu primary) và `_RangeNavigator` (‹ nhãn ›, tooltip, key) để tham khảo; `:414` nhãn Kỳ.
- `lib/presentation/household/household_settings_screen.dart:101-108,352+` -- mẫu mở sheet chọn (`showAppModalBottomSheet(useRootNavigator, isScrollControlled, useSafeArea, constraints: pickerSheetConstraintsOf)` + `PickerSheetFrame` + `SettingsChoiceRow`).
- `lib/presentation/settings/settings_choice_row.dart` -- dòng chọn có check (thêm `subtitle` tuỳ chọn); `lib/presentation/record/record_pickers.dart:54,63` -- `pickerSheetConstraintsOf`, `PickerSheetFrame`; `lib/presentation/theme/motion.dart:157` -- `showAppModalBottomSheet`.
- `lib/presentation/record/record_fields.dart:646-663` -- `showDatePicker` mẫu (miền 2000–2100); chưa ai dùng `showDateRangePicker`.
- `lib/domain/money/money_format.dart:11,50` -- `minusSign`, `formatMoneyNumber`; `lib/presentation/common/money_text.dart`, `money_speech.dart:11` -- `spokenMoney`.
- `lib/presentation/theme/design_tokens.dart` (`AppSpacing`, `AppRadius`), `app_colors.dart` (`incomeText`, `expenseText`, `primary`, `onSurfaceVariant`, `surfaceContainer*`), `app_typography.dart` (`labelMd`, `labelLg`).
- `lib/presentation/book/transaction_row.dart:484` -- `todayOf(ref)`; `lib/app/providers.dart:410` -- `appClockProvider`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- `bookWeekday` (vi `:2442`, en `:479`), `homePeriodRange` (`:769`), `homePeriodRemaining` (`:795`), `accountDetailPreviousPeriod/NextPeriod` (`:3169-3173`), `bookEmptyPeriodTitle`; mọi khoá mới cần `@key` có mô tả + placeholder.
- `test/support/book_harness.dart` -- `pumpBook(… size, textScale, households, overrides, locale)`, `TestLedger`, `bookLedger`, `bookExpenseAt(id, day, hour)`, `bookToday` = 24/11/2026 (Thứ Ba), `testNow`; `test/support/fake_household_repository.dart` `testHousehold(periodStartDay:, weekStartDay:)`.
- `test/presentation/book/book_screen_test.dart:422-430` -- golden `book_day_compact` (windows/linux) sẽ đổi vì switcher + selector; `test/presentation/book/book_table_test.dart` (golden `book_table_expanded`).
- `test/domain/reports/account_detail_test.dart:323-358` -- test hiện có cho `periodRangeOf`/`yearRange`/`shiftPeriod` (giữ xanh qua re-export).
- `integration_test/app_test.dart:912-916` -- sau `_periodSettings` (Kỳ ngày 5, tuần Thứ Hai), trước khi đổi sang cửa sổ expanded; `_book` (`:3432`, mở tab Sổ ở `:3474` bằng `_inBottomNav`), `takeScreenshot` (`integration_test/support/screenshots.dart:16`), ảnh cuối hiện tại `29e`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/period/day_range.dart` (mới) -- dời `DayRange`, `periodRangeOf`, `shiftPeriod`, `yearRange`, `yearOf` vào đây; `lib/domain/reports/account_detail.dart` export lại -- dùng chung cho Sổ và S26.
- `lib/domain/period/report_range.dart` (mới) -- `enum ReportRangeKind {week, period, year, custom}`; `reportRangeOf(kind, anchor, {startDay, weekStartDay})`; `shiftReportRange(range, kind, step, {startDay, weekStartDay})`; `calendarWeeks(DayRange, {weekStartDay}) → List<List<CalendarDay>>` -- quy tắc khoảng thuần.
- `lib/presentation/book/book_providers.dart` -- Notifier `BookSelection` (cách xem, loại, mốc, khoảng Tuỳ chọn, ngày neo) với các thao tác chọn cách xem/loại/khoảng tuỳ chọn, bước ‹ ›, neo ngày; `BookView` mang `DayRange range`, `ReportRangeKind kind`, `today`, `weekStartDay` thay cho `Period`; `bookViewProvider` tính khoảng từ lựa chọn + cài đặt Hộ -- một nguồn cho mọi cách xem.
- `lib/presentation/book/book_view_switcher.dart` (mới) -- `BookViewSwitcher` (keys `book-view-switcher`, `book-view-<name>`) -- UX-DR187.
- `lib/presentation/book/book_period_selector.dart` (mới) -- `BookPeriodSelector` (keys `book-period-previous`, `book-period-label`, `book-period-next`), sheet "Khoảng báo cáo" (keys `book-range-<kind>`), date range picker -- UX-DR187/188.
- `lib/presentation/book/book_calendar.dart` (mới) -- lưới Lịch, `calendar-cell` (key `book-calendar-<iso>`), chế độ chỉ Chi và danh sách theo tuần (key `book-calendar-list`) -- UX-DR207/298/307/358.
- `lib/presentation/book/book_screen.dart` -- đầu trang switcher + selector (compact/medium), chuyển giữa Ngày/Lịch/placeholder; danh sách Ngày neo ngày (CustomScrollView `center`); empty-state cho khoảng không phải Kỳ; expanded truyền selector cho `BookTable` -- ráp màn.
- `lib/presentation/book/book_table.dart` -- caption và selector theo `view.range` -- S14 theo khoảng.
- `lib/presentation/home/period_card.dart` -- tham số tuỳ chọn ẩn chip ngày và đổi nhãn Còn lại; mặc định giữ Home như cũ -- dùng lại thẻ tổng.
- `lib/presentation/settings/settings_choice_row.dart` -- `subtitle` tuỳ chọn -- dòng phụ khoảng hiện tại.
- `lib/l10n/app_vi.arb`, `lib/l10n/app_en.arb` -- tên 5 cách xem, nhãn nhóm switcher ("Cách xem Sổ"), tiêu đề sheet "Khoảng báo cáo", 4 loại, dòng phụ, nhãn đọc nút khoảng, tooltip ‹ › theo loại, "Còn lại", empty-state khoảng và "Cách xem này sắp có", thứ viết tắt (select), nhãn đọc ô Lịch (có/không Giao dịch, hôm nay), tiêu đề tuần của danh sách Lịch -- chuỗi giao diện.
- `test/domain/period/report_range_test.dart` (mới) -- mọi loại × bước (qua năm, Kỳ ngày 25, tuần Chủ nhật, Tuỳ chọn dịch theo độ dài), `calendarWeeks` (Kỳ 05/11–04/12 → 5 hàng từ 02/11; tuần từ Chủ nhật).
- `test/presentation/book/book_period_selector_test.dart` (mới) -- các dòng Matrix về khoảng (mặc định, lùi, Tuần, Năm, Tuỳ chọn + huỷ, đổi cài đặt Hộ qua `households`), không vuốt ngang đổi khoảng, Home không có selector, nhãn đọc, en.
- `test/presentation/book/book_calendar_test.dart` (mới) -- lưới, ô mờ, số có dấu, vòng hôm nay, nhãn đọc (có, trống, hôm nay, en), ô trống nhận tiêu điểm, chạm → Ngày neo đúng ngày (cả ngày trống), 150%, 200% ở 360 px không tràn, expanded là bảng.
- `test/presentation/book/book_screen_test.dart`, `book_table_test.dart` -- cập nhật theo `BookView` mới; cập nhật golden có sẵn (`--update-goldens`) cho UI đổi có chủ đích.
- `integration_test/app_test.dart` -- bước `_bookRangeAndCalendar` sau `_periodSettings`: mở Sổ → Lịch → ảnh `30a-book-calendar` → chạm ô hôm nay → Ngày có nhóm hôm nay → `‹` lùi Kỳ (nhãn đổi) → mở sheet, ảnh `30b-book-range-sheet` → Năm (nhãn năm) → Tháng (về Kỳ hiện tại) → về hub.

**Acceptance Criteria:**
- Given Sổ trên compact, when nhìn đầu trang, then có `view-switcher` 5 đoạn cuộn ngang và `period-selector`; Home không có bộ chọn; vuốt ngang không đổi khoảng.
- Given bộ chọn khoảng, when chạm `‹`/`›` hoặc chọn một loại trong "Khoảng báo cáo", then nhãn, thẻ tổng và nội dung (Ngày, Lịch, S14) cùng theo khoảng mới; dòng đang chọn có check.
- Given cách xem Lịch, when mở, then mỗi ô trong khoảng có Thu/Chi có dấu, Còn lại ở thẻ tổng, mỗi ô đọc thành một mục; chạm ô sang Ngày ở ngày đó.
- Given cỡ chữ > 130% hoặc ≥ 175%, when xem Lịch, then ô chỉ hiện Chi, hoặc Lịch thành danh sách ngày theo tuần, không tràn ở 360 px.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 31 findings — high 0, medium 1, low 19, false 11, maybe-false 0
- findings:
  - `[low]` `[patch]` (blind) `step` lưu mốc là ngày đầu khoảng: Năm từ ngày 5 (mốc 05/01) rồi Hộ đổi Kỳ sang ngày 25 thì nhảy về năm trước — `step` giờ lưu ngày giữa khoảng; test mới: Năm, ›, đổi Kỳ sang 25 → vẫn "Năm 2027".
  - `[false]` `[reject]` (blind) `focusDay` còn khi rời tab rồi quay lại, list mở lại ở ngày cũ — Nhánh Sổ của `StatefulShellRoute.indexedStack` không bị huỷ và khoá `KeyedSubtree` không đổi, nên list giữ nguyên vị trí cuộn người dùng để lại; không có lần dựng lại nào về ngày neo.
  - `[low]` `[patch]` (blind) Lịch giữ vị trí cuộn khi đổi khoảng — Bọc scroll view trong `KeyedSubtree(key: ValueKey(view.range))`, giữ key `book-calendar`/`book-calendar-list`.
  - `[low]` `[reject]` (blind) List nhảy khi nhóm neo biến mất (anchor −1 dùng chung controller) — Chỉ xảy ra khi xoá nhóm cuối cùng trên hoặc trước ngày neo đang mở; sửa cần thêm trạng thái bố cục vào khoá/`didUpdateWidget`.
  - `[low]` `[patch]` (blind) "Hôm nay" không tính lại; `_shown()` đọc đồng hồ mới khác với khoảng đang hiện — `step`/`selectKind` nhận `shown: BookView` mà `BookPeriodSelector` đang hiện (đọc `bookViewProvider` trong notifier gây vòng phụ thuộc); việc `bookViewProvider` không tự dựng lại lúc nửa đêm có từ trước (Home như cũ), ghi ở rủi ro.
  - `[false]` `[reject]` (blind) `DayRange` đảo ngược làm `weeks.first` lỗi — Khoảng chỉ đến từ `reportRangeOf`/`shiftReportRange` và `showDateRangePicker` (luôn đầu ≤ cuối); không đường nào tạo khoảng đảo.
  - `[low]` `[patch]` (blind) `periodDayOf` không còn ai gọi — Đã xoá.
  - `[low]` `[reject]` (blind) Khoảng hiện hai lần (bộ chọn và `PeriodCard`) — Thẩm mỹ; bỏ dòng khoảng của thẻ cần thêm tham số cho `PeriodCard`.
  - `[low]` `[reject]` (blind) Bước e2e kiểm yếu (điều kiện `expense > 0`, không kiểm Thu, `'VND'` cứng, reset bằng `invalidate`) — Hộ e2e dùng VND và các bước trước luôn ghi Chi hôm nay; Thu/ô/nhãn đọc đã có widget test; reset trực tiếp chỉ để các bước sau thấy Sổ mặc định.
  - `[low]` `[patch]` (blind) `BookSelection`/`BookChoice` thiếu test đơn vị — Phần lớn đã có qua widget test (Tuỳ chọn ›, Năm → Tháng từ năm không chứa hôm nay); đã thêm test switcher bỏ ngày neo và test đổi Kỳ sau ›.
  - `[false]` `[reject]` (blind) Golden Linux không rõ nguồn, ghi chú nói chưa tạo được — Đã tạo bằng Flutter 3.50.1 Linux trong WSL Ubuntu (`flutter test --update-goldens`), các test `test/presentation/book/` và `home/` xanh trên Linux; ghi chú cũ đã thay.
  - `[low]` `[reject]` (blind) Ngày chỉ có Chuyển khoản trông trống nhưng đọc "Thu 0 đồng, Chi 0 đồng" — Đúng như spec quy định (ẩn số 0, đọc cả hai số khi ngày có Giao dịch); sửa là sửa spec.
  - `[low]` `[reject]` (blind) ‹/› đưa khoảng ra ngoài 2000–2100 của date picker — Cần bấm hàng trăm lần; sửa cần chặn mũi tên.
  - `[low]` `[patch]` (blind) Dòng doc 127 ký tự ở `BookTable` — Đã ngắt lại 80 cột.
  - `[medium]` `[patch]` (edge) List neo ngày bắt đầu ở offset 0 nên nhóm ngày vừa chạm nằm dưới top bar trong suốt — Controller của list neo bắt đầu ở `-padding.top`; test kiểm đầu nhóm nằm ngay dưới đáy `AppTopBar`.
  - `[low]` `[reject]` (edge) Ghi/xoá làm anchor đổi giữa −1 và ≥ 0 → nhảy vị trí — Cùng nguyên nhân và lý do với dòng blind tương ứng ở trên.
  - `[low]` `[patch]` (edge) Qua nửa đêm sang Kỳ mới, ‹ tính từ khoảng khác với khoảng đang hiện — Cùng bản sửa `shown: BookView` ở trên.
  - `[low]` `[reject]` (edge) `.single` ở bước e2e lỗi nếu hôm nay không có Giao dịch — Các bước trước luôn ghi Giao dịch hôm nay; chỉ lỗi khi lượt chạy vắt qua nửa đêm, khi đó bước chạm ô hôm nay cũng không có ý nghĩa.
  - `[low]` `[patch]` (edge) `periodDayOf` chết — Cùng bản xoá ở trên.
  - `[false]` `[reject]` (edge) E2e Năm → Tháng về tháng Giêng năm trước nếu hôm nay ở Kỳ tháng Giêng — Bước 5 đã kỳ vọng `year.contains(today) ? period : periodRangeOf(year.first)`, đúng với hành vi trong mọi ngày chạy.
  - `[low]` `[patch]` (verification-gap) Test "a new view from the switcher or a new range drops the day" không dùng switcher — Test giờ chạm Lịch (kiểm `focusDay` null), rồi Ngày (Period card hit-testable), giữ phần ›.
  - `[false]` `[reject]` (verification-gap, other) Ghi chú golden Linux mâu thuẫn với ảnh đã đổi — Như dòng golden Linux ở trên.
  - `[false]` `[reject]` (intent) Bước ‹ › theo cách xem (A1) thay vì theo loại khoảng (A2) — AC đặt sheet Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn ngay trong Sổ, chỉ có tác dụng nếu loại khoảng quyết định bước; quy tắc năm của cách xem Tháng là AC của 4.3 và gắn được vào `step` theo `mode`.
  - `[false]` `[reject]` (intent) Lịch chỉ một Kỳ (B1) hay mọi khoảng (B2) — Cùng lý do: khoảng chọn trong sheet áp cho Lịch; mặc định vẫn là lịch tháng của Kỳ.
  - `[false]` `[reject]` (intent) Chạm ô: cuộn tới ngày (C1) hay lọc theo ngày (C2) — AC 4.2 nói "cách xem Ngày ở ngày đó", khác chủ đích với "lọc theo khoảng đó" của 4.3; diff theo C1.
  - `[low]` `[reject]` (intent) Ô ẩn số 0 nhưng nhãn đọc cả số 0 — Như dòng blind cùng nội dung: spec quy định.
  - `[false]` `[reject]` (intent) Switcher không có trên expanded — EXPERIENCE ghi S14 "không có bộ chuyển cách xem"; AC chỉ nói compact.
  - `[low]` `[patch]` (intent) UX-DR307 "chạm đúp → Mở ngày 24 tháng 11" chưa có — Thêm `onTapHint` từ ARB `bookCalendarOpenDay` ("Mở ngày {date}"/"Open {date}") cho ô lưới và hàng danh sách; test nhãn đọc kiểm gợi ý.
  - `[false]` `[reject]` (intent) Biểu tượng ghi chú trong ô — Ghi chú theo ngày là Epic 11, ngoài story.
  - `[false]` `[reject]` (intent) Màn mở đầu theo lựa chọn người dùng — Story 13.2; 4.2 mặc định Ngày như epics ghi.
  - `[low]` `[reject]` (intent) Nhãn đọc, cỡ chữ, vuốt chỉ kiểm ở widget test; e2e vào Sổ bằng `router.go` — Widget test chạy đúng cây widget thật của Sổ; e2e Android đã chạm switcher, ô, ‹, sheet thật; thêm TalkBack/cỡ chữ vào e2e là phức tạp thêm.

## Design Notes

Quyết định cho chỗ UX bỏ ngỏ (EXPERIENCE/DESIGN không định nghĩa; chọn cách nhất quán, hợp Money Manager: ô Lịch chỉ Thu/Chi, ngày ngoài Kỳ hiện mờ, lưới theo ngày đầu tuần):
- Loại khoảng dùng chung cho mọi cách xem ("ở Sổ theo cách xem"); Lịch vẽ đúng khoảng đó thành tuần, nên Tuần = 1 hàng, Năm = ~53 hàng. Quy tắc riêng của cách xem Tháng (bộ chọn theo năm) là việc của 4.3.
- Neo ngày: `CustomScrollView(center: ValueKey('book-day-<iso>'))`, phần mới hơn (thẻ tổng + các ngày sau) trong sliver phía trên ở thứ tự đảo, phần từ ngày neo trở xuống ở sliver `center`; giữ `findChildIndexCallback` và thứ tự `RowFocusGroup` như cũ.

```dart
DayRange reportRangeOf(ReportRangeKind kind, CalendarDay anchor,
    {required int startDay, required int weekStartDay}) => switch (kind) {
  ReportRangeKind.week => () { final s = weekStartOf(anchor, weekStartDay: weekStartDay);
      return DayRange(s, s.addDays(6)); }(),
  ReportRangeKind.period => periodRangeOf(anchor, startDay: startDay),
  ReportRangeKind.year => yearRange(yearOf(anchor, startDay: startDay), startDay: startDay),
  ReportRangeKind.custom => throw ArgumentError('custom has no anchor rule'),
};
```

Golden: `book_day_compact` (và `book_table_expanded` nếu đổi) phải cập nhật cả `windows` lẫn `linux`. Bản `linux` tạo bằng Docker (`ghcr.io/cirruslabs/flutter:3.50.1`, `flutter test --update-goldens` đúng file test) nếu chạy được; nếu không, ghi rõ ở Auto Run Result để phiên sửa CI lấy ảnh từ artifact `golden-failures`.

## Verification

**Commands:**
- `dart run build_runner build` -- sinh lại `*.g.dart` cho provider mới
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (theo lô nếu dòng lệnh quá dài) -- không đổi
- `flutter analyze` và `dart run tool/check_imports.dart` -- không lỗi
- `flutter test` -- tất cả xanh
- `npm --prefix test/rules test` và `npm --prefix functions test` (Emulator đang chạy) -- xanh (không đổi Rules/Functions, chạy để chắc)
- `flutter test integration_test --flavor dev` trên Android emulator, với Emulator đang chạy -- xanh

## Auto Run Result

Status: done

**Tóm tắt:** Sổ (compact/medium) có `view-switcher` Ngày · Lịch · Tuần · Tháng · Tổng kết (cuộn ngang) và `period-selector` `‹ khoảng ›`; chạm nhãn mở sheet "Khoảng báo cáo" Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn (check + dòng phụ khoảng, Tuỳ chọn mở `showDateRangePicker`). Lựa chọn là trạng thái phiên (`BookSelection`, keepAlive, reset khi đổi Hộ), chỉ lưu loại + ngày mốc nên khoảng tính lại theo `periodStartDay`/`weekStartDay`. Ngày, Lịch và S14 cùng hiện khoảng đã chọn; thẻ tổng là `PeriodCard` của khoảng (chip ngày chỉ ở Kỳ chứa hôm nay, "Còn lại" cho khoảng khác). Lịch: lưới tuần từ ngày đầu tuần của Hộ, ô Thu "+…"/Chi "−…", ngoài khoảng mờ, vòng hôm nay, mỗi ô một mục đọc + gợi ý "Mở ngày …", chạm → Ngày neo ở ngày đó (ngay dưới top bar); > 130% chỉ Chi, ≥ 175% danh sách theo tuần. Tuần/Tháng/Tổng kết tạm hiện "Cách xem này sắp có" (4.3, 4.4). Home không đổi. Không đổi Rules/Functions/Firestore.

**Tệp đã đổi:**
- `lib/domain/period/day_range.dart` — `DayRange` (+ `dayCount`), `periodRangeOf`, `shiftPeriod`, `yearRange`, `yearOf` dời từ `account_detail.dart` (file đó export lại).
- `lib/domain/period/report_range.dart` — `ReportRangeKind`, `reportRangeOf`, `shiftReportRange`, `calendarWeeks`.
- `lib/domain/reports/account_detail.dart` — bỏ phần đã dời, export `day_range.dart`.
- `lib/presentation/book/book_providers.dart` — `BookViewMode`, `BookChoice`, `bookRangeOf`, notifier `BookSelection`; `BookView` theo khoảng; bỏ `periodDayOf`.
- `lib/presentation/book/book_view_switcher.dart` — `view-switcher`.
- `lib/presentation/book/book_period_selector.dart` — `period-selector`, sheet "Khoảng báo cáo", date range picker.
- `lib/presentation/book/book_calendar.dart` — cách xem Lịch (lưới, chỉ Chi, danh sách theo tuần).
- `lib/presentation/book/book_screen.dart` — đầu trang, chuyển cách xem, list Ngày neo ngày, empty-state theo khoảng.
- `lib/presentation/book/book_table.dart` — S14 có bộ chọn, caption theo khoảng.
- `lib/presentation/home/period_card.dart` — `showDayOfPeriod`, `remainingInPeriod` (mặc định giữ Home).
- `lib/presentation/settings/settings_choice_row.dart` — `subtitle`, `onReselected`.
- `lib/l10n/app_vi.arb`, `lib/l10n/app_en.arb` — chuỗi switcher, bộ chọn, sheet, Lịch, nhãn đọc, gợi ý mở ngày.
- `test/domain/period/report_range_test.dart`, `test/presentation/book/book_period_selector_test.dart`, `test/presentation/book/book_calendar_test.dart` — test mới (mọi dòng Matrix).
- `test/presentation/layout_stress_test.dart`, `test/support/long_text_localizations.dart`, `test/presentation/book/transaction_row_test.dart` — chuỗi dài/200% cho Lịch, sheet, placeholder; cuộn thêm vì đầu trang cao hơn.
- `test/presentation/book/goldens/{windows,linux}/book_day_compact.png`, `book_table_expanded.png` — cập nhật có chủ đích (switcher + bộ chọn).
- `integration_test/app_test.dart` — bước `_bookRangeAndCalendar` sau `_periodSettings`, ảnh `30a-book-calendar`, `30b-book-range-sheet`.

**Review:** 31 phát hiện — 0 high, 1 medium, 19 low, 11 false. Patch: 1 medium (nhóm ngày neo nằm dưới top bar) và 8 nhóm low (mốc giữa khoảng khi ‹ ›; Lịch reset cuộn theo khoảng; ‹ › và đổi loại dùng khoảng đang hiện; xoá `periodDayOf`; ngắt dòng doc; test switcher bỏ ngày neo + test đổi Kỳ sau ›; gợi ý "Mở ngày …" UX-DR307). Không defer. Bị loại (lý do ở Review Triage Log): `focusDay` khi rời tab, `DayRange` đảo, golden Linux (đã tạo trên Linux), e2e Năm → Tháng tháng Giêng, các cách đọc A1/B1/C2/E1 của intent, biểu tượng ghi chú (Epic 11), màn mở đầu (13.2) — false; anchor đổi −1/≥0 khi xoá/ghi, khoảng hiện hai lần, e2e kiểm yếu/`.single`/`router.go`, ngày chỉ có Chuyển khoản đọc số 0 (spec quy định), vượt 2000–2100 — low hiếm gặp hoặc cần thêm nhánh.

**Follow-up review:** `false` — lượt đầu, patch 0 high, 1 medium, 8 low.

**Kiểm chứng (sau patch review):**
- `dart run build_runner build` — OK; `dart format --set-exit-if-changed` (theo lô 80 tệp) — không đổi; `flutter analyze` — không lỗi; `dart run tool/check_imports.dart` — OK.
- `flutter test` — 3097 pass, 1 skip có sẵn.
- Golden Linux: tạo bằng Flutter 3.50.1 Linux trong WSL Ubuntu (`--update-goldens` hai test golden); `flutter test test/presentation/book/ test/presentation/home/` trên Linux — 187 pass.
- `npm --prefix test/rules test` — 323/323; `npm --prefix functions test` — 313/313.
- `flutter test integration_test --flavor dev -d emulator-5554` — 59/59 pass (gồm bước 4.2).

**Rủi ro còn lại:**
- `bookViewProvider` (như Home) không tự dựng lại lúc nửa đêm; "hôm nay" và Kỳ mặc định cập nhật ở lần dựng lại kế tiếp.
- Tuần/Tháng/Tổng kết là placeholder tới 4.3/4.4; quy tắc "bộ chọn theo năm" của cách xem Tháng cần thêm theo `mode` trong `BookSelection.step` ở 4.3.
- Firestore Emulator dùng chung có lúc trả 500 khi xoá dữ liệu ("Stream is already completed") sau lượt automation test: một lượt test Rules bị huỷ, chạy lại sau vài phút đều xanh. Không phải lỗi code.
