---
title: 'Story 4.3: Cách xem Tuần và Tháng'
type: 'feature'
created: '2026-12-04'
baseline_revision: '84ae4c78c883a1a27a1a153f43234237439f1e78'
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

**Problem:** Ở Sổ, đoạn Tuần và Tháng của `view-switcher` (4.2) chỉ hiện "Cách xem này sắp có": chưa so được tổng Thu/Chi/Còn lại giữa các tuần trong Kỳ và giữa các Kỳ trong năm như Money Manager (FR-25, UX-DR57, UX-DR207, UX-DR298, UX-DR307, UX-DR359).

**Approach:** Cách xem Tuần chia khoảng đang xem thành các tuần (theo ngày đầu tuần của Hộ, cắt ở ranh giới khoảng), cách xem Tháng luôn xem một năm (12 Kỳ) và bộ chọn đổi theo năm; mỗi tuần/Kỳ là một `period-row` Thu / Chi / Còn lại tính bằng hàm thuần từ `BookView.days`; chạm dòng → cách xem Ngày với khoảng đúng bằng dòng đó.

## Boundaries & Constraints

**Always:**
- Số liệu chỉ từ `BookView.days` (`bookDays` trên `LedgerStore` duy nhất, đã qua `ledgerVisibility` + `incomeExpenseShare`, Tiền chính); gom theo `occurredOn`; không lưu gì, không ghi Firestore/Giao dịch (AD-9, AD-11). Không có Carry-over.
- Tuần: dòng = các tuần của `view.range` theo `weekStartDay`, tuần đầu/cuối cắt ở ranh giới khoảng (Kỳ 05/11–04/12, tuần từ Thứ Hai → 05–08/11, 09–15/11, 16–22/11, 23–29/11, 30/11–04/12). Áp cho mọi loại khoảng (Tuần → 1 dòng, Năm → ~53 dòng, Tuỳ chọn → cắt theo khoảng).
- Tháng: khoảng hiển thị luôn là một năm báo cáo (`yearRange`), dòng = 12 Kỳ của năm đó. Năm = `choice.year` nếu có, không thì `yearOf(hôm nay nếu khoảng gốc chứa hôm nay, ngược lại ngày đầu khoảng gốc)`. Ở cách xem Tháng: `BookView.kind = year` (dòng phụ "Năm yyyy", tooltip "Năm trước/sau", thẻ tổng "Còn lại", không chip ngày); `‹`/`›` sang năm trước/sau: đặt `year` = năm đang hiện ± 1 và dời khoảng gốc ±1 năm (mốc = hôm nay nếu khoảng gốc chứa hôm nay, ngược lại ngày giữa khoảng gốc, dời cùng ngày-tháng sang năm mới, kẹp ngày cuối tháng; Tuỳ chọn dời cả hai đầu) để các cách xem khác theo cùng năm như Money Manager. Nhãn khoảng ở cách xem Tháng không phải nút (không mở sheet), đọc "{loại}, {khoảng}". Đổi cách xem, loại, Tuỳ chọn, ‹ › ở cách xem khác, mở ngày/mở dòng → bỏ `year`.
- Thứ tự dòng: mới nhất trước (như Ngày và Money Manager). Bỏ các dòng bắt đầu sau hôm nay mà không có Giao dịch; dòng quá khứ/hiện tại trống vẫn hiện số 0. Khoảng không có Giao dịch nào → thẻ tổng + `BookEmptyPeriod` như cách xem Ngày.
- `period-row` (DESIGN): nền `surfaceContainerLowest`, radius `md`, minHeight 56; nhãn khoảng `labelLg` = `bookRangeText` của dòng; ba cột Thu / Chi / Còn lại, nhãn cột `labelMd` `onSurfaceVariant`, số `labelLg` tabular-nums, `formatSignedMoney` (Thu tone income, Chi tone expense, Còn lại neutral) màu theo `moneyColor`, co lại cho vừa cột (`FittedBox.scaleDown`). Cỡ chữ (`textScaler.scale(10)/10`) > 1.3 → ba cột xếp dọc (mỗi dòng "nhãn số", không co chữ). Không tràn ở 360 px, 200%.
- Mỗi dòng là một mục đọc (`Semantics` container, button, `excludeSemantics`): "Tuần 16 đến 22 tháng 11: Thu 5.000.000 đồng, Chi 392.000 đồng, Còn lại 4.608.000 đồng"; khác tháng "Tuần 30 tháng 11 đến 4 tháng 12: …"; Kỳ "Kỳ 5 tháng 11 đến 4 tháng 12: …"; số âm đọc "âm …" (`spokenMoney`); en "Week November 16 to 22: Income …, Expense …, Remaining …", "Period November 5 to December 4: …". `onTapHint` "Xem Giao dịch của khoảng này" / "Show the transactions of this range".
- Chạm dòng → cách xem Ngày, khoảng = đúng dòng đó: dòng trùng một tuần đủ của Hộ → loại Tuần; trùng một Kỳ → loại Tháng (Kỳ); còn lại (tuần bị cắt) → Tuỳ chọn với đúng các ngày đó. Danh sách Ngày ở đầu.
- Chuỗi chỉ qua ARB `vi`/`en` (mỗi khoá có `@key` mô tả + placeholder). `domain/` thuần Dart. Expanded (S14) vẫn là bảng, không switcher; nếu phiên đang ở cách xem Tháng thì bảng và bộ chọn theo năm như compact.

**Never:**
- Không vuốt ngang đổi khoảng; không đổi Home; không làm Tổng kết (4.4, vẫn "Cách xem này sắp có"), lọc/tìm (4.5), Carry-over, Ghi chú theo ngày, màn mở đầu (13.2).
- Không query Firestore riêng, không `limit`, không lưu lựa chọn vào máy/`users/{uid}`, không đổi Rules/Functions.
- Không thêm golden mới.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tuần trong Kỳ | Hôm nay 24/11/2026, Kỳ từ ngày 5, tuần từ Thứ Hai | 4 dòng, trên cùng 23/11–29/11 rồi 16/11–22/11, 09/11–15/11, 05/11–08/11 (30/11–04/12 tương lai, trống → ẩn) | — |
| Tuần từ Chủ nhật | Như trên, tuần từ Chủ nhật | Dòng cũ nhất 05/11–07/11, kế 08/11–14/11 | — |
| Tháng | Như trên, chọn Tháng | Nhãn "05/01/2026 – 04/01/2027", dòng phụ "Năm 2026"; dòng trên cùng 05/11–04/12 (Kỳ 05/12–04/01 tương lai trống → ẩn), cuối là 05/01–04/02 | — |
| Tháng ‹ | Chạm `‹` | "05/01/2025 – 04/01/2026", 12 dòng (dòng trống hiện 0); sang Ngày → Kỳ 05/11/2025–04/12/2025 | — |
| Chạm dòng tuần đủ | Chạm 16/11–22/11 | Ngày, nhãn "16/11/2026 – 22/11/2026", dòng phụ "Tuần" | — |
| Chạm tuần bị cắt | Chạm 05/11–08/11 | Ngày, khoảng Tuỳ chọn 05/11–08/11 | — |
| Chạm dòng Kỳ | Tháng, chạm 05/10–04/11 | Ngày, loại Tháng (Kỳ), "05/10/2026 – 04/11/2026" | — |
| Khoảng trống | Kỳ không có Giao dịch, cách xem Tuần | Thẻ tổng 0 + "Kỳ này chưa có Giao dịch" | — |
| Chữ 150% / 200% | Tuần, 360 px | Ba cột xếp dọc, không tràn | — |

</intent-contract>

## Code Map

- `lib/presentation/book/book_providers.dart` -- `BookViewMode`, `BookChoice` (thêm `int? year`, vào `==`/`hashCode`/`toString`), `bookRangeOf` (thêm nhánh `mode == month` → năm), `BookSelection` (`selectMode` giữ `if` thoát sớm; `step` có nhánh Tháng; thêm `openRange`; mọi thao tác khác tạo `BookChoice` mới không có `year`), `BookView.kind` (kind hiển thị), `bookViewProvider` (`kind: choice.kind` → kind hiển thị).
- `lib/domain/period/report_range.dart` -- nơi thêm `weeksIn`, `periodsIn`, `exactKindOf`; `_weekOf`, `reportRangeOf`, `calendarWeeks` để tham khảo. `lib/domain/period/day_range.dart` -- `DayRange` (`dayCount`, `contains`), `periodRangeOf`, `shiftPeriod`, `yearRange`, `yearOf`. `lib/domain/period/period.dart` -- `weekStartOf`; `lib/domain/period/calendar_day.dart` -- `addDays`, `isAfter`, `compareTo`, `iso`.
- `lib/domain/reports/book_days.dart` -- `BookDay` (`day`, `income`, `expense`, Tiền chính) mà hàm tổng theo dòng dùng.
- `lib/presentation/book/book_screen.dart:180-191` -- nhánh `week || month || summary` placeholder; thay week/month bằng widget mới, summary giữ placeholder. `emptyRange()`, `header`, `scrollPadding` dùng lại.
- `lib/presentation/book/book_calendar.dart` -- mẫu cho widget mới: `CustomScrollView` lười trong `KeyedSubtree(ValueKey(view.range))`, header sliver, `_ListDay` (Semantics button + `onTapHint`, `Material`/`FocusRing`/`InkWell`, `formatSignedMoney`/`moneyColor`), ngưỡng `calendarExpenseOnlyTextScale`.
- `lib/presentation/book/book_period_selector.dart` -- `bookRangeText`, `reportRangeKindLabel`, `bookRangeCaption`; nhãn khoảng (Semantics `book-period-label` + InkWell) cần nhánh không bấm được ở cách xem Tháng.
- `lib/presentation/common/money_text.dart:48,64` -- `formatSignedMoney`, `moneyColor`; `money_speech.dart:11` -- `spokenMoney`.
- `lib/presentation/theme/design_tokens.dart` (`AppSpacing`, `AppRadius.md`), `app_typography.dart` (`labelLg`, `labelMd`), `context.appColors` (`surfaceContainerLowest`, `onSurfaceVariant`, `onSurface`).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- dùng lại `homePeriodIncome` ("Thu"), `homePeriodExpense`, `bookRemaining`, `bookCalendarDate`, `bookRangeCaptionYear`, `bookRangePrevious/Next` (select theo `kind.name`); khoá mới thêm cuối file.
- `test/support/book_harness.dart` -- `pumpBook(…)`, `bookLedger`, `bookExpenseAt`, `bookToday` = 24/11/2026; `test/support/fake_household_repository.dart` `testHousehold(periodStartDay:, weekStartDay:)`.
- `test/presentation/book/book_calendar_test.dart:388` -- test đang chờ "Cách xem này sắp có" cho Tuần/Tháng: đổi sang chỉ Tổng kết. `test/presentation/book/book_period_selector_test.dart` -- mẫu test bộ chọn.
- `test/presentation/layout_stress_test.dart:827-858` -- vòng qua `week`/`month`; thêm kiểm `book-week-rows`/`book-month-rows`. `test/support/long_text_localizations.dart` -- thêm chuỗi dài cho khoá mới nếu file đó liệt kê khoá.
- `integration_test/app_test.dart:917-921,4474-4575` -- `_bookRangeAndCalendar`; bước mới đặt ngay sau, ảnh kế tiếp `30c`, `30d`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/period/report_range.dart` -- thêm `List<DayRange> weeksIn(DayRange, {weekStartDay})` (tuần cắt ở ranh giới, theo thứ tự thời gian), `List<DayRange> periodsIn(DayRange, {startDay})` (Kỳ cắt ở ranh giới), `ReportRangeKind exactKindOf(DayRange, {startDay, weekStartDay})` (week/period/custom) -- quy tắc dòng thuần.
- `lib/domain/reports/range_totals.dart` (mới) -- `RangeTotals(range, income, expense, hasTransactions)` + `remaining`; `rangeTotals(List<DayRange> ranges, List<BookDay> days, {required CalendarDay today})` → mới nhất trước, bỏ dòng bắt đầu sau `today` không có Giao dịch -- tổng theo dòng.
- `lib/presentation/book/book_providers.dart` -- `BookChoice.year`; `bookRangeOf` nhánh Tháng; `bookShownKindOf(choice)` (month → year); `BookSelection.step` nhánh Tháng; `openRange(DayRange)` (mode day, kind theo `exactKindOf`, mốc ngày đầu hoặc Tuỳ chọn); `bookViewProvider` dùng kind hiển thị -- trạng thái phiên.
- `lib/presentation/book/book_period_rows.dart` (mới) -- `BookPeriodRows(view, header, padding)` cho Tuần (`weeksIn`) và Tháng (`periodsIn`): `CustomScrollView` key `book-week-rows`/`book-month-rows`, dòng `PeriodRow` key `book-period-row-<iso ngày đầu>`, xếp dọc ở > 1.3, nhãn đọc, chạm → `openRange` -- UX-DR57/207/298/307/359.
- `lib/presentation/book/book_screen.dart` -- Tuần/Tháng → `emptyRange()` khi `view.days` rỗng, ngược lại `BookPeriodRows`; Tổng kết giữ placeholder; cập nhật doc -- ráp màn.
- `lib/presentation/book/book_period_selector.dart` -- ở `view.mode == month` nhãn không bấm được, đọc `bookRangeSpoken`; doc -- bộ chọn theo năm.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- `bookRangeSpoken` ("{kind}, {range}"), `bookSpokenRangeSameMonth` ("{first} đến {last} tháng {month}" / "{month select} {first} to {last}"), `bookSpokenRange` ("{first} đến {last}" / "{first} to {last}"), `bookPeriodRowSpoken` ("{kind, select, week{Tuần} other{Kỳ}} {range}: Thu {income}, Chi {expense}, Còn lại {remaining}" / "Week…/Period…: Income …, Expense …, Remaining …"), `bookPeriodRowOpen` -- chuỗi giao diện.
- `test/domain/period/report_range_test.dart` -- `weeksIn` (Kỳ 05/11–04/12 Thứ Hai/Chủ nhật, khoảng 1 tuần, năm), `periodsIn` (năm từ ngày 5 → 12 Kỳ), `exactKindOf`.
- `test/domain/reports/range_totals_test.dart` (mới) -- tổng theo dòng, thứ tự, bỏ dòng tương lai trống, giữ dòng tương lai có Giao dịch, giữ dòng quá khứ trống.
- `test/presentation/book/book_period_rows_test.dart` (mới) -- mọi dòng Matrix (Tuần, Chủ nhật, Tháng + ‹ + sang Ngày, chạm 3 kiểu dòng, khoảng trống, 150%/200% ở 360 px không tràn), nhãn đọc vi/en (cùng tháng, khác tháng, Kỳ, số âm), nhãn khoảng ở Tháng không mở sheet, expanded khi đang ở Tháng hiện bảng năm.
- `test/presentation/book/book_calendar_test.dart`, `test/presentation/layout_stress_test.dart` (và `long_text_localizations.dart` nếu cần) -- placeholder chỉ còn Tổng kết; stress kiểm dòng Tuần/Tháng.
- `integration_test/app_test.dart` -- bước `_bookWeeksAndMonths` sau `_bookRangeAndCalendar`: mở Sổ → Tuần (dòng tuần chứa hôm nay, Thu/Chi khớp `bookDays`) → ảnh `30c-book-weeks` → chạm dòng đó → Ngày theo khoảng đó → Tháng (nhãn năm) → ảnh `30d-book-months` → `‹` (năm trước) → reset `bookSelectionProvider` → về hub.

**Acceptance Criteria:**
- Given Sổ trên compact, when chọn Tuần, then mỗi tuần trong khoảng là một `period-row` Thu / Chi / Còn lại, tuần theo ngày đầu tuần của Hộ, tuần đầu/cuối có thể < 7 ngày; thẻ tổng vẫn là tổng của khoảng.
- Given chọn Tháng, when mở, then mỗi Kỳ của năm là một dòng và bộ chọn `‹ năm ›` đổi theo năm.
- Given một dòng Tuần hoặc Tháng, when chạm hoặc kích hoạt bằng trình đọc màn hình, then sang cách xem Ngày với khoảng đúng bằng dòng đó; dòng đọc thành một mục "Tuần 16 đến 22 tháng 11: Thu …, Chi …, Còn lại …".
- Given cỡ chữ > 130%, when xem Tuần/Tháng, then ba cột xếp dọc và không tràn ở 360 px, 200%.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 22 findings — high 0, medium 1, low 15, false 6, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) Năm ở Tháng lệch sau khi rời Tháng rồi quay lại (loại Tuần vắt qua năm, hoặc Tuỳ chọn nhiều năm sau ›) — Có thật nhưng chỉ khi loại Tuần/Tuỳ chọn vắt qua ranh giới năm báo cáo và vừa ‹ › ở Tháng; Design Notes đã chấp nhận; sửa cần đổi quy tắc suy năm của spec.
  - `[medium]` `[patch]` (blind) Expanded khi phiên đang ở Tháng: nhãn không phải nút, không có switcher, kẹt ở năm (xoay ngang máy/kéo rộng cửa sổ) — Trên expanded nhãn vẫn là nút mở sheet; chọn loại hoặc Tuỳ chọn từ Tháng đưa về Ngày (`_modeAfterSheet`); test expanded thêm bước sheet → "Tháng (Kỳ)" → Ngày 05/01/2025 – 04/02/2025.
  - `[false]` `[reject]` (blind) ‹ sang năm không có Giao dịch hiện empty-state thay vì 12 dòng 0 — Spec (Always + Matrix "Khoảng trống") quy định khoảng không có Giao dịch hiện thẻ tổng + `BookEmptyPeriod` như Ngày; dòng Matrix "Tháng ‹" là năm có dữ liệu.
  - `[low]` `[patch]` (blind) E2e kiểm số của dòng tuần bằng `textContaining` nên "0 ₫" khớp trong "10.000 ₫" — Đổi sang khớp đúng cả chuỗi số của cột (hoặc "nhãn số" khi xếp dọc).
  - `[low]` `[patch]` (blind) Thiếu test cho logic `BookSelection` mới (Tháng ‹ với Tuỳ chọn, `_addYears` 29/02) — Cùng gốc với dòng verification-gap bên dưới; đã thêm test.
  - `[low]` `[reject]` (blind) `_addYears` là logic ngày nằm ở presentation — Chỉ là chỗ đặt; đã test qua widget test 29/02; dời sang domain thêm API công khai.
  - `[low]` `[reject]` (blind) Chưa có widget test cho Tuần trên khoảng Năm/Tuần/Tuỳ chọn — `weeksIn` có test domain cho mọi loại; widget gọi đúng một hàm cho mọi khoảng, đường đó đã test với Kỳ.
  - `[low]` `[reject]` (blind) `rangeTotals` O(dòng × ngày) mỗi lần build — Năm ~53 × ≤365, không đáng kể; chỉ nặng với Tuỳ chọn nhiều chục năm (hiếm); sửa là viết lại thuật toán.
  - `[low]` `[reject]` (blind) Nhãn đọc của dòng không nói năm — Đúng mẫu UX-DR307 ("Tuần 16 đến 22 tháng 11"); thêm năm cần nhánh mới.
  - `[low]` `[patch]` (blind) `RangeTotals.toString` thiếu số tiền — Thêm income/expense.
  - `[low]` `[reject]` (blind) Ảnh lỗi golden còn trong `test/presentation/book/failures/` — Thư mục bị gitignore, không vào diff; mọi golden xanh trong `flutter test`; lệnh xoá bị chặn trong phiên tự động, ghi ở rủi ro còn lại.
  - `[low]` `[reject]` (edge) Năm lệch một sau Tháng ‹ rồi Ngày rồi Tháng (tuần/Tuỳ chọn vắt qua năm) — Như dòng blind đầu tiên.
  - `[low]` `[reject]` (edge) `rangeTotals` chậm với Tuỳ chọn rất dài — Như dòng blind tương ứng.
  - `[low]` `[patch]` (edge) E2e kiểm Còn lại có thể khớp nhầm ô Chi — Cùng bản sửa khớp đúng cả chuỗi ở trên.
  - `[low]` `[reject]` (edge) Mốc dời từ hôm nay nhưng năm suy từ ngày đầu khoảng gốc — Như dòng blind đầu tiên.
  - `[low]` `[patch]` (verification-gap) Tháng ‹ trên khoảng Tuỳ chọn và kẹp 29/02 chưa có test — Test mới: Tuỳ chọn 10–12/11/2026 → Tháng ‹ → Ngày 10/11/2025 – 12/11/2025 "Tuỳ chọn"; 29/02/2028 – 01/03/2028 → ‹ → 28/02/2027 – 01/03/2027.
  - `[low]` `[patch]` (verification-gap) Nhãn đọc tuần một ngày chưa có test — Test mới: Kỳ từ ngày 7, tuần từ Chủ nhật → "Tuần 7 tháng 11: Thu 0 đồng, Chi 0 đồng, Còn lại 0 đồng".
  - `[false]` `[reject]` (intent) Tuần chia khoảng đang chọn (A2) thay vì luôn một Kỳ (A1) — Mặc định là Kỳ nên đúng AC; A2 chỉ áp cùng quy tắc cho khoảng người dùng chọn trong sheet chung của 4.2.
  - `[false]` `[reject]` (intent) Ẩn tuần/Kỳ tương lai chưa có Giao dịch, mới nhất trước (B2) thay vì mọi Kỳ (B1) — Năm đã qua vẫn đủ 12 dòng; ẩn tương lai trống theo Money Manager (Design Notes); sửa là sửa spec.
  - `[false]` `[reject]` (intent) Chạm dòng đổi khoảng của bộ chọn (D1) thay vì bộ lọc (D2) — Bộ lọc là 4.5, chưa có; 4.2 đã chốt "lọc theo khoảng" là khoảng của bộ chọn; Ngày hiện đúng Giao dịch của dòng.
  - `[false]` `[reject]` (intent) Đổi năm ở Tháng kéo theo các cách xem khác (C3), nhãn không phải nút — AC "bộ chọn khoảng đổi theo năm"; phần thêm là quyết định của spec theo Money Manager; phần expanded đã sửa ở dòng medium.
  - `[false]` `[reject]` (intent) E2e chỉ đi đường Kỳ mặc định — Widget test phủ mọi dòng Matrix, nhãn đọc, cỡ chữ lớn; e2e Android chạy cây widget thật với chạm thật.

## Design Notes

Chỗ UX bỏ ngỏ, chọn theo Money Manager (quy tắc parity khi PRD im lặng): danh sách Tuần/Tháng mới nhất trước và không hiện tháng/tuần tương lai chưa có dữ liệu; tab Monthly của MM có bộ chọn năm và đổi năm kéo theo ngày chung của các tab khác. Chạm dòng = "lọc theo khoảng đó" bằng chính khoảng của bộ chọn (không phải bộ lọc 4.5), nên ‹ › sau đó đi tiếp theo tuần/Kỳ khi dòng là tuần/Kỳ đủ.

`year` chỉ giữ năm đang xem ở cách xem Tháng sau ‹ ›, vì suy năm từ mốc của một tuần vắt qua năm có thể lệch; khoảng gốc vẫn được dời theo để Ngày/Lịch/Tuần sau đó ở cùng năm.

```dart
DayRange bookRangeOf(BookChoice choice, {required CalendarDay today, ...}) {
  final base = choice.custom ?? reportRangeOf(choice.kind, choice.anchor ?? today, ...);
  if (choice.mode != BookViewMode.month) return base;
  final year = choice.year ??
      yearOf(base.contains(today) ? today : base.first, startDay: startDay);
  return yearRange(year, startDay: startDay);
}
```

## Verification

**Commands:**
- `dart run build_runner build` -- sinh lại `*.g.dart`
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (theo lô nếu quá dài) -- không đổi
- `flutter analyze` và `dart run tool/check_imports.dart` -- không lỗi
- `flutter test` -- tất cả xanh
- `npm --prefix test/rules test` và `npm --prefix functions test` (Emulator đang chạy) -- xanh (không đổi Rules/Functions)
- `flutter test integration_test --flavor dev` trên Android emulator, với Emulator đang chạy -- xanh

## Auto Run Result

Status: done

**Tóm tắt:** Sổ › Tuần và Sổ › Tháng thay "Cách xem này sắp có" bằng `period-row` Thu / Chi / Còn lại. Tuần: các tuần của khoảng đang xem theo ngày đầu tuần của Hộ, tuần đầu/cuối cắt ở ranh giới. Tháng: luôn một năm báo cáo (12 Kỳ), bộ chọn `‹ năm ›` (dòng phụ "Năm yyyy"), ‹ › dời cả khoảng gốc ±1 năm để Ngày/Lịch/Tuần theo cùng năm như Money Manager. Dòng mới nhất trước, bỏ dòng tương lai chưa có Giao dịch; mỗi dòng là một mục đọc ("Tuần 16 đến 22 tháng 11: Thu …, Chi …, Còn lại …") + gợi ý "Xem Giao dịch của khoảng này"; chạm → Ngày đúng khoảng của dòng (tuần đủ → Tuần, Kỳ → Tháng (Kỳ), tuần bị cắt → Tuỳ chọn). Cỡ chữ > 130%: ba cột xếp dọc. Tổng kết vẫn là placeholder (4.4). Không đổi Rules/Functions/Firestore, Home.

**Tệp đã đổi:**
- `lib/domain/period/report_range.dart` — `weeksIn`, `periodsIn`, `exactKindOf`.
- `lib/domain/reports/range_totals.dart` (mới) — `RangeTotals`, `rangeTotals` (mới nhất trước, bỏ dòng tương lai trống).
- `lib/presentation/book/book_providers.dart` — `BookChoice.year`, `bookRangeOf` nhánh Tháng, `bookShownKindOf`, `step` nhánh Tháng + `_addYears`, `openRange`, `_modeAfterSheet` (sheet đưa Tháng về Ngày).
- `lib/presentation/book/book_period_rows.dart` (mới) — `BookPeriodRows`, `PeriodRow`, nhãn đọc khoảng/dòng.
- `lib/presentation/book/book_screen.dart` — Tuần/Tháng dùng `BookPeriodRows` hoặc empty-state.
- `lib/presentation/book/book_period_selector.dart` — ở Tháng (compact/medium) nhãn không phải nút, đọc "{loại}, {khoảng}"; expanded vẫn là nút.
- `lib/l10n/app_vi.arb`, `app_en.arb` — `bookRangeSpoken`, `bookSpokenRangeSameMonth`, `bookSpokenRange`, `bookPeriodRowSpoken`, `bookPeriodRowOpen`.
- `test/domain/period/report_range_test.dart`, `test/domain/reports/range_totals_test.dart` (mới), `test/presentation/book/book_period_rows_test.dart` (mới), `test/presentation/book/book_calendar_test.dart`, `test/presentation/layout_stress_test.dart`, `test/support/long_text_localizations.dart` — test domain, mọi dòng Matrix, nhãn đọc vi/en, cỡ chữ, expanded.
- `integration_test/app_test.dart` — bước `_bookWeeksAndMonths`, ảnh `30c-book-weeks`, `30d-book-months`.

**Review:** 22 phát hiện — 0 high, 1 medium, 15 low, 6 false. Patch: 1 medium (expanded kẹt ở năm khi phiên đang ở Tháng → nhãn vẫn là nút trên expanded, chọn trong sheet đưa về Ngày) và 4 nhóm low (e2e khớp đúng cả chuỗi số; test Tháng ‹ với Tuỳ chọn và kẹp 29/02; test nhãn đọc tuần một ngày; `RangeTotals.toString` có số tiền). Không defer. Bị loại (lý do ở Review Triage Log): năm lệch với tuần/Tuỳ chọn vắt qua năm (hiếm, Design Notes đã chấp nhận), `_addYears` ở presentation, thiếu widget test cho Tuần trên Năm/Tuỳ chọn, hiệu năng `rangeTotals` với Tuỳ chọn rất dài, nhãn đọc không có năm, ảnh lỗi golden bị gitignore — low; năm trống hiện empty-state (spec quy định) và các cách đọc A1/B1/C1/D2 của intent, e2e chỉ đường mặc định — false.

**Follow-up review:** `false` — lượt đầu, patch 0 high, 1 medium, 4 nhóm low.

**Kiểm chứng (sau patch review):**
- `dart run build_runner build` (bởi subagent) — OK; `dart format --set-exit-if-changed` (theo lô 80 tệp) — không đổi; `flutter analyze` — không lỗi; `dart run tool/check_imports.dart` — OK.
- `flutter test` — 3125 pass, 1 skip có sẵn (trước bản sửa cuối của test mới; `book_period_rows_test.dart` chạy lại sau đó — 16/16).
- Golden: không golden nào đổi, không cập nhật windows/linux.
- `npm --prefix functions test` — 313/313; `npm --prefix test/rules test` — 323/323 (hai lượt đầu bị Emulator dùng chung trả 500 khi xoá dữ liệu, 315 test bị huỷ; lượt sau khi Emulator rảnh xanh hết).
- `flutter test integration_test --flavor dev -d emulator-5554` — 58/59: `app_test` (gồm bước 4.3) xanh; lỗi duy nhất `ledger_store_contract_test` "a template made offline … (Story 3.14)" (`sync_rejected` từ Emulator), chạy lại riêng file đó 18/18 xanh.

**Rủi ro còn lại:**
- Năm ở Tháng có thể lệch một khi khoảng gốc là tuần hay Tuỳ chọn vắt qua ranh giới năm và vừa ‹ › ở Tháng rồi đổi cách xem (Design Notes).
- `test/presentation/book/failures/` (ảnh lỗi golden cũ, gitignore) còn trên máy; phiên tự động không được phép xoá.
- Firestore Emulator dùng chung lúc tải nặng trả 500/`sync_rejected`; không phải lỗi code.
