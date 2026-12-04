---
title: 'Story 4.6: Báo cáo theo Danh mục'
type: 'feature'
created: '2026-12-04'
baseline_revision: '23a6afd84308d06dd1fe7dbaec1c649534b0e443'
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

**Problem:** Mục Báo cáo (`/reports`) vẫn là empty-state giữ chỗ: Thành viên không xem được Thu, Chi theo Danh mục của một tuần, Kỳ, năm hay khoảng tuỳ chọn, nên không biết tiền nhà đi đâu (FR-24, UX-DR125, UX-DR155).

**Approach:** Dựng khung S16: `primary-tabs` Báo cáo · Xu hướng · Ngân sách (chỉ Báo cáo dùng được), bộ chọn khoảng riêng của Báo cáo, "Tóm tắt" (thẻ Thu, Chi, Còn lại), `segmented-tabs` Danh mục · Tài khoản tiền · Quỹ · Người tạo (chỉ Danh mục dùng được, 4.7 bật ba tab còn lại), bộ chuyển Chi · Thu, "Biểu đồ" (`chart-frame` thanh xếp chồng ngang 100% + "Xem dạng bảng") và "Chi tiết theo Danh mục" hai cấp mở/gập. Mọi số là hàm Dart thuần trên `LedgerSnapshot` của `LedgerStore` duy nhất.

## Boundaries & Constraints

**Always:**
- Quy tắc số: mỗi Giao dịch góp đúng `incomeExpenseShare` của nó (chỉ Giao dịch hiện theo `ledgerVisibility`; Chuyển khoản không tính; phí chuyển khoản là Chi trong Danh mục nó mang; số âm trừ thẳng vào Danh mục của nó; Tài khoản tiền tắt "Tính vào tổng" vẫn tính; Tiền chính theo tỷ giá đã lưu, không có tỷ giá hợp lệ thì bỏ). Gom theo `occurredOn`. Breakdown Chi gồm mọi `Expense`, breakdown Thu mọi `Income` trong khoảng; tổng các dòng = Chi (Thu) của thẻ = `incomeExpenseTotals`.
- Dòng cấp 1: Danh mục hiện là cấp cao nhất (`parentOf == null`) hoặc cha của Danh mục con có Giao dịch; số = Danh mục đó + mọi con. Một dòng có mặt khi ít nhất một Giao dịch của nó được tính, kể cả tổng ≤ 0. Dòng con (khi Hộ bật "Danh mục con"): mỗi Danh mục con có Giao dịch, cộng dòng "Chỉ <cha>" khi cha có Giao dịch ghi thẳng và có ít nhất một dòng con khác; "N Danh mục con" đếm dòng con không kể "Chỉ <cha>". Hộ tắt "Danh mục con" (`subcategoriesEnabled == false`): không có dòng con, số của con cộng vào cha. ID không còn trong snapshot: dòng cấp 1 tên "Danh mục không còn" (`bookMissingCategory`). Tên dòng cấp 1 là `Category.name` (không "Cha › Con").
- Thứ tự dòng (cả cấp 1 và con): số tiền giảm dần, bằng nhau thì theo thứ tự Danh mục (`compareCategories`), rồi ID.
- Phần trăm: số nguyên, chỉ cho dòng cấp 1 có số > 0, trên tổng các dòng > 0, làm tròn kiểu phần dư lớn nhất để tổng đúng 100; dòng ≤ 0 không có %, không có đoạn trên thanh. Dòng con không có %.
- Màu (UX-DR19, UX-DR20): theo Danh mục, không theo thứ hạng. Xếp các Danh mục cấp 1 cùng loại: còn sống theo `compareCategories`, rồi đã xoá theo `compareCategories`, rồi ID dòng không có trong danh sách đó theo ID. Danh mục tên "Khác"/"Other" (so bằng `foldForSearch`) luôn `chart-8` đặc. Các Danh mục còn lại theo vị trí i (bỏ "Khác"): i < 7 → `chart-(i+1)` đặc; i ≥ 7 → `chart-((i−7) mod 7 + 1)` và vân chéo 45° (sọc 2 px màu `surfaceContainerLowest` mỗi 6 px) trên cả đoạn thanh lẫn dấu ở hàng. Dòng con không có dấu màu.
- Khoảng của Báo cáo là trạng thái riêng trong phiên (provider `keepAlive`, mặc định Kỳ của hôm nay, về mặc định khi đổi Hộ), không dùng chung với Sổ; bộ chọn giống Sổ: `‹ khoảng ›`, chạm nhãn mở sheet "Khoảng báo cáo" Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn có dấu check, Tuỳ chọn mở `showDateRangePicker`; không vuốt ngang. Cùng provider giữ tab `segmented-tabs` và Chi · Thu trong phiên (rời Báo cáo rồi quay lại vẫn như cũ). Không lưu trên máy hay server.
- `primary-tabs`: hàng ba tab ngay đầu nội dung, tab chọn có vạch `primary` 3 px dưới nhãn + chữ đậm, đường `outlineVariant` dưới cả hàng, cao ≥ 48. Xu hướng, Ngân sách hiện mờ, không chạm được (bật ở Epic 10). Đọc: "Báo cáo, tab 1 trên 3, đã chọn"; "Xu hướng, tab 2 trên 3, chưa dùng được".
- `segmented-tabs`: đúng thứ tự Danh mục · Tài khoản tiền · Quỹ · Người tạo, đoạn chọn nền `primary` chữ `onPrimary` đậm; ba đoạn sau không chọn được (4.7). Dưới đó bộ chuyển Chi · Thu (mặc định Chi).
- Bố cục từ trên xuống trong một vùng cuộn: primary-tabs · bộ chọn khoảng · heading "Tóm tắt" + `PeriodCard` của khoảng (Thu, Chi, Còn lại / "Còn lại trong Kỳ" khi là Kỳ, hai dòng phạm vi; "Ngày x/y" chỉ khi là Kỳ chứa hôm nay) · segmented-tabs · Chi · Thu · heading "Biểu đồ" + chart-frame · heading "Chi tiết theo Danh mục" + danh sách. Ba heading là `Semantics(header: true)` hiện trên màn. Expanded: nội dung rộng tối đa `mediumMaxContentWidth`, căn giữa.
- chart-frame (nền `surfaceContainerLowest`, bo `AppRadius.lg`, đệm 16): tiêu đề "Chi theo Danh mục"/"Thu theo Danh mục" + tổng bên phải; dòng tóm tắt "Chi lớn nhất: Ăn uống 7.600.000 ₫, 38%" ("Thu lớn nhất: …") theo dòng > 0 lớn nhất; thanh cao 16, bo tròn, khe 2 px giữa đoạn, độ rộng đoạn theo số tiền, bị loại khỏi cây đọc màn hình; chạm một đoạn mở hàng Danh mục đó ở danh sách (nếu có con) và cuộn tới nó. Nút "Xem dạng bảng" (biểu tượng `table_chart`) thay thanh bằng bảng Danh mục · Số tiền · Tỷ lệ của các dòng cấp 1 (mỗi hàng bảng là một mục đọc), nút thành "Xem dạng biểu đồ". Không có dòng > 0 thì không có chart-frame (heading "Biểu đồ" cũng ẩn).
- Hàng "Chi tiết" cấp 1 (cao ≥ 64): dấu màu 12 px · tên · "N Danh mục con" (khi có con) · số tiền có dấu theo loại (`formatSignedMoney`, `AmountTone.expense`/`income`, màu `moneyColor`) · % · chevron khi có con. Chạm hàng có con thì mở/gập dòng con thụt vào (tên + số tiền); hàng không con không phải nút. Mỗi hàng một mục đọc: "Ăn uống, 2 Danh mục con, Chi 7.600.000 đồng, 38%, đã gập" ("đã mở" khi mở); dòng con: "Đi chợ: Chi 392.000 đồng". Trạng thái mở là state của widget, về gập hết khi đổi khoảng hoặc Chi · Thu. Trên `periodRowStackedTextScale` tên và số xếp dọc; chữ xuống dòng, không thu nhỏ, không cắt.
- Trống: khoảng không có Thu/Chi nào được tính (kể cả chỉ có Chuyển khoản) → thẻ số 0 + `EmptyState` "Không có Giao dịch trong khoảng này"; ẩn segmented-tabs, Chi · Thu, biểu đồ, chi tiết; bộ chọn khoảng vẫn dùng được. Có dữ liệu nhưng loại đang chọn không có dòng → không chart-frame, phần chi tiết ghi "Không có khoản Chi trong khoảng này" (`bookSummaryNoExpense`) / "Không có khoản Thu trong khoảng này". Tải lần đầu: `BookSkeleton`. Không có Hộ: empty-state sẵn có của mục Báo cáo.
- Mọi vai trò xem như nhau. Chuỗi mới chỉ qua ARB `vi`/`en`, mỗi khoá có `@key` mô tả và placeholder. `domain/` thuần Dart. Analytics/log không mang số tiền hay tên Danh mục (`toString` của kiểu mới không có số tiền).

**Never:**
- Không query Firestore, không `limit`, không lưu tổng hay breakdown; không đổi Rules, Functions, Sổ (ngoài tách bộ chọn khoảng dùng chung), Home.
- Không làm tab Tài khoản tiền/Quỹ/Người tạo, công tắc "Loại Giao dịch điều chỉnh" (4.7), Xu hướng, Ngân sách, "Xem xu hướng" (Epic 10), nút Xuất (S19), Chuyển khoản tính như Chi (Epic 7), Carry-over; không gộp Danh mục nhỏ vào "Khác"; không biểu đồ tròn; không thêm package biểu đồ (dùng `CustomPaint`); không thêm golden mới.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Ngày mẫu | `bookLedger()` Kỳ 05/11–04/12/2026, Chi | Ăn uống 392.000 (99%, "1 Danh mục con": Đi chợ 392.000), Phí 3.300 (1%); tổng 395.300 = Chi của thẻ; Chuyển khoản không có | — |
| Thu | Chuyển sang Thu | Lương 5.000.000, 100%; "Thu lớn nhất: Lương 5.000.000 ₫, 100%" | — |
| Hoàn tiền | Thêm Chi −50.000 ở Đi chợ | Ăn uống 342.000; Đi chợ 342.000 | — |
| Ghi thẳng vào cha | Thêm Chi 100.000 ở Ăn uống | Ăn uống 492.000; con: Đi chợ 392.000, "Chỉ Ăn uống" 100.000; "1 Danh mục con" | — |
| Danh mục âm | Chỉ Chi −20.000 ở "Đi lại" cùng Chi khác | Dòng Đi lại `+20.000 ₫`, không %, không đoạn thanh; % các dòng còn lại cộng 100 | — |
| Tắt Danh mục con | `subcategoriesEnabled = false` | Ăn uống 392.000, không chevron, không dòng con | — |
| Tài khoản tiền tắt "Tính vào tổng" / đã xoá | Chi trên mỗi loại | Tắt tính tổng: vẫn tính; đã xoá: không tính | — |
| Ngoại tệ | Chi 10 USD `fxToMain` 25000; Chi 5 USD không tỷ giá | 250.000 ₫ vào Danh mục; cái không tỷ giá bị bỏ | — |
| Danh mục không còn | `categoryId` lạ | Dòng "Danh mục không còn", màu sau mọi Danh mục cùng loại | — |
| Màu | 10 Danh mục Chi cấp 1, có "Khác" ở vị trí 5 | "Khác" `chart-8`; 7 cái đầu còn lại `chart-1..7` đặc; cái thứ 8, 9 (bỏ "Khác") `chart-1`, `chart-2` + vân | — |
| Chỉ Chuyển khoản | Khoảng chỉ có Chuyển khoản | Thẻ 0 + "Không có Giao dịch trong khoảng này"; không tab, không biểu đồ | — |
| Đổi khoảng | ‹ trên Kỳ, sheet → Năm, Tuỳ chọn | Kỳ trước; năm chứa hôm nay; khoảng đã chọn; Sổ không đổi | Huỷ sheet/picker → giữ như cũ |
| Giữ trong phiên | Chọn Thu, sang Home rồi về Báo cáo | Vẫn Thu, cùng khoảng | Đổi Hộ → về mặc định |

</intent-contract>

## Code Map

- `lib/app/router.dart:478-483` -- switch thân tab (`_ => null` đang làm `/reports` hiện empty-state); thêm `AppDestination.reports => reportsBody`; doc comment router :319-325.
- `lib/presentation/shell/destination_page.dart:22,48` -- `DestinationBodyBuilder(context, padding)`; expanded có heading tên mục và padding 0; `mediumMaxContentWidth`. `app_destination.dart:21,137,153` -- `reports` (icon, `emptyReportsTitle/Body` giữ cho trường hợp không có Hộ).
- `lib/presentation/book/book_screen.dart:36-130` -- mẫu `bookBody`, trạng thái tải (`BookSkeleton`), không Hộ (`EmptyState` của mục), `PeriodCard` của khoảng, `scrollPadding`.
- `lib/presentation/book/book_providers.dart` -- `BookSelection` (:174, mẫu notifier keepAlive reset theo Hộ, `step` dùng `shiftReportRange` và neo ngày giữa, `selectKind` neo hôm nay/ngày đầu, `_settings`), `BookView.period`/`showsDayOfPeriod` (:432-445), `isLedgerLoading` (:498), `bookView` (:513, mẫu select household), `bookSnapshotProvider` (:684), `bookAccountExpenses` (:692, mẫu provider breakdown). Thêm `@riverpod` cần `dart run build_runner build`.
- `lib/presentation/book/book_period_selector.dart` -- `BookPeriodSelector` (:80) gắn cứng `bookSelectionProvider` (:159,:202,:229,:247) và `view.mode`; `bookRangeText` (:29), `reportRangeKindLabel` (:40), `bookRangeCaption(l10n, BookView)` (:50, chỉ dùng kind/range/periodStartDay), `BookRangeSheet` (:267), `bookRangeFirstDate/LastDate`. Keys `book-period-range|caption|label|previous|next`, `book-range-<kind>` (test Sổ dựa vào).
- `lib/domain/period/report_range.dart:10,30,52` -- `ReportRangeKind`, `reportRangeOf`, `shiftReportRange`.
- `lib/domain/reports/income_expense_totals.dart:14,46` -- `incomeExpenseTotals`, `incomeExpenseShare` (quy tắc số duy nhất). `account_expenses.dart` -- mẫu breakdown (kiểu bất biến, `toString` không số tiền, dòng ≤ 0 vẫn giữ).
- `lib/domain/categories/category.dart:7,32` (`CategoryKind`, `Category`), `category_layout.dart:25,60` (`compareCategories`, `parentOf` — cha đã xoá thì con thành cấp 1). `lib/domain/transactions/note_suggestions.dart:63` -- `foldForSearch(text).text`.
- `lib/domain/household/household.dart:137,183` -- `CurrentHousehold.periodStartDay/weekStartDay/mainCurrency/subcategoriesEnabled`.
- `lib/presentation/home/period_card.dart:36` -- `PeriodCard` (scope lines `homePeriodScopeTransfers`, `homePeriodScopePrivateFunds`).
- `lib/presentation/book/book_summary.dart:45-242` -- mẫu khối có heading, dòng một mục đọc, xếp dọc theo `periodRowStackedTextScale` (`book_period_rows.dart`).
- `lib/presentation/categories/categories_screen.dart:147` -- mẫu `SegmentedButton<CategoryKind>` Chi · Thu; `categoryKindLabel`. `account_detail_screen.dart:555` -- `SegmentedButton.styleFrom(selectedBackgroundColor: colors.primary)`.
- `lib/presentation/common/money_text.dart:15,48,63` (`AmountTone`, `formatSignedMoney`, `moneyColor`), `money_speech.dart:11` (`spokenMoney`), `empty_state.dart:25`; `lib/presentation/theme/app_colors.dart:147-171` (`chart1..chart8`, qua `context.appColors`), `app_typography.dart`, `design_tokens.dart` (`AppSpacing`, `AppRadius.lg`), `focus_ring.dart` (`FocusRing`).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- dùng lại `navReports`, `bookRange*`, `homePeriod*`, `bookRemaining`, `bookSummaryNoExpense`, `bookMissingCategory`, `categoryKindLabel` keys; khoá mới đặt cuối file với tiền tố `reports`.
- `test/support/book_harness.dart:141,151,163,202` -- `bookCategories`, `bookLedger`, `TestLedger`, `pumpBook(location: '/reports', ...)`; `shell_harness.dart` (`compactSize`, `expandedSize`, `resizeView`).
- `test/presentation/shell/app_shell_test.dart:200,334,352,812-904` -- đang đọc `EmptyState` ở `/reports`: đổi sang một mục khác còn empty-state hoặc sang nội dung Báo cáo; vòng "every destination" thêm nhánh `reports`.
- `test/presentation/layout_stress_test.dart:101,791-916` -- mẫu ca Sổ để thêm ca Báo cáo; `test/support/long_text_localizations.dart:528,673` -- mọi khoá mới có placeholder cần override; `test/l10n/arb_keys_test.dart` -- vi/en cùng khoá.
- `integration_test/app_test.dart:636-656` (vòng tab gọi `_expectEmptyState` cho `reports`, ảnh `08-reports` — phải đổi), :944-946 (chèn `_reports` + `_expectHub` sau `_bookFilter`), `_bookSummary` :4757 (mẫu container/router/`_pumpUntilFound`/`_tap`/oracle domain/reset provider/về hub).

## Tasks & Acceptance

**Execution:**
- `lib/domain/reports/category_breakdown.dart` (mới) -- `ChartSlot` (index 0..7, `hatched`), `CategoryShare` (categoryId, amount, percent?, slot, children), `SubcategoryShare` (categoryId, amount, `parentOwn`), `CategoryBreakdown` (kind, rows, total, `largest` = dòng > 0 đầu tiên), `categoryBreakdown(snapshot, {from, to, mainCurrency, kind, subcategories})`, `categoryChartSlots(snapshot, kind, extraIds)`, `wholePercents(List<int>)` -- theo Always; bất biến, `==`/`hashCode`, `toString` không số tiền.
- `lib/presentation/book/book_period_selector.dart` -- tách `ReportRangeSelector` (range, kind, caption, today, `byYear`, `keyPrefix`, `onStep`, `onKind`, `onCustom`) chứa toàn bộ giao diện + sheet + picker; `BookPeriodSelector` thành lớp bọc giữ nguyên hành vi và keys `book-…`; thêm `reportRangeCaption(l10n, kind, range, periodStartDay)`, `bookRangeCaption` gọi nó.
- `lib/presentation/reports/reports_providers.dart` (mới) -- `ReportsTab {category, account, fund, creator}`, `ReportsChoice` (kind, anchor, custom, tab, categoryKind = expense), notifier keepAlive `ReportsSelection` (selectKind, selectCustom, step, selectTab, selectCategoryKind; reset theo Hộ), `ReportsView` (range, kind, today, periodStartDay, currency, loaded, tab, categoryKind, `expense`/`income` breakdown, getters income/expense/hasData/shown breakdown/period/showsDayOfPeriod; `==`/`hashCode`), `@riverpod ReportsView? reportsView`.
- `lib/presentation/reports/reports_screen.dart` (mới) -- `reportsBody`, `ReportsBody` ráp bố cục, trạng thái tải/không Hộ/trống. Keys: `reports-body`, `reports-tab-report|trend|budget`, `reports-period-*` (qua `keyPrefix: 'reports'`), `reports-summary`, `reports-breakdown-category|account|fund|creator`, `reports-kind` (Chi · Thu), `reports-empty`, `reports-kind-empty`.
- `lib/presentation/reports/category_chart.dart` (mới) -- chart-frame: tiêu đề + tổng, dòng tóm tắt, `CustomPaint` thanh (đoạn, khe, vân) với chạm đoạn, bảng, nút đổi. Keys: `reports-chart`, `reports-chart-summary`, `reports-chart-bar`, `reports-chart-table`, `reports-chart-toggle`.
- `lib/presentation/reports/category_breakdown_list.dart` (mới) -- heading + hàng cấp 1/con, dấu màu (vân dùng cùng painter), mở/gập, cuộn tới hàng khi chạm đoạn. Keys: `reports-category-<id>`, `reports-subcategory-<parentId>-<id>` (`-own` cho "Chỉ <cha>").
- `lib/app/router.dart` -- nối `reportsBody`; cập nhật doc.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- tên ba tab trên + nhãn đọc tab (đã chọn/chưa dùng được, "{index} trên {count}"), tên bốn tab breakdown, "Tóm tắt", "Biểu đồ", "Chi tiết theo {tab}", "{kind} theo Danh mục", "{kind} lớn nhất: {name} {amount}, {percent}%", "{percent}%", "Xem dạng bảng", "Xem dạng biểu đồ", cột bảng (Danh mục, Số tiền, Tỷ lệ), "{count} Danh mục con" (plural en), "Chỉ {category}", nhãn đọc hàng cấp 1/con/hàng bảng, "đã mở", "đã gập", "Không có Giao dịch trong khoảng này", "Không có khoản Thu trong khoảng này".
- `test/domain/reports/category_breakdown_test.dart` (mới) -- mọi dòng Matrix ở mức domain + tổng dòng == `incomeExpenseTotals` (cả Thu, Chi), `wholePercents` (tổng 100, phần dư, toàn ≤ 0, một dòng), thứ tự hoà, cha đã xoá, quỹ riêng người khác (`PrivateFundOf`) như mọi tài khoản.
- `test/presentation/reports/reports_screen_test.dart` (mới) -- mở lần đầu (tab Báo cáo chọn, hai tab mờ không chạm được, Kỳ hiện tại, thẻ + hai dòng phạm vi, ba heading là header), Chi mặc định rồi Thu, dòng tóm tắt, Xem dạng bảng ↔ biểu đồ, chạm hàng mở/gập + nhãn đọc vi/en, chạm đoạn thanh mở hàng, hàng không con không phải nút, % và dòng âm, trống, loại không có dòng, ‹ › và sheet (Sổ không đổi), giữ Thu khi sang Home rồi về, đổi Hộ về mặc định, Người xem xem được, expanded rộng tối đa, 200% ở 360 px không tràn, tắt Danh mục con.
- `test/presentation/book/*` -- test selector Sổ vẫn xanh sau khi tách (không đổi keys).
- `test/presentation/shell/app_shell_test.dart`, `test/presentation/layout_stress_test.dart` (thêm ca Báo cáo), `test/support/long_text_localizations.dart` -- theo màn mới.
- `integration_test/app_test.dart` -- vòng tab: `reports` mong `ReportsBody` thay empty-state (giữ ảnh `08-reports`); bước `_reports` sau `_bookFilter`: chạm tab Báo cáo → Kỳ hiện tại, thẻ Thu/Chi = `incomeExpenseTotals`, mỗi dòng `categoryBreakdown` Chi có số đúng, ảnh `31a-reports-category`; mở một hàng có con nếu có; Thu → dòng Thu, ảnh `31b-reports-income`; Xem dạng bảng hiện bảng; reset `reportsSelectionProvider`, về hub.

**Acceptance Criteria:**
- Given Thành viên mở mục Báo cáo lần đầu trong phiên, when màn hiện, then tab Báo cáo được chọn (Xu hướng, Ngân sách mờ), khoảng là Kỳ hiện tại, "Tóm tắt" có Thu, Chi, Còn lại của khoảng với "Không gồm Chuyển khoản nội bộ…" và "Không gồm Quỹ riêng của người khác", rồi Danh mục · Chi với biểu đồ và chi tiết.
- Given đang ở tab Danh mục, when xem, then chart-frame có dòng tóm tắt bằng chữ và nút "Xem dạng bảng" mở bảng đọc được; chạm Danh mục cha mở/gập con và trình đọc màn hình nghe "đã mở"/"đã gập"; tổng các dòng = Chi (Thu) của thẻ.
- Given Thành viên đổi khoảng, Chi · Thu rồi rời Báo cáo và quay lại trong phiên, when màn hiện lại, then vẫn khoảng và lựa chọn đó; Sổ không bị đổi khoảng.
- Given cỡ chữ 200% ở 360 px, when xem Báo cáo có dữ liệu, then không tràn, chữ và số không bị cắt.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 33 findings — high 0, medium 0, low 26, false 7, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) Gán màu theo vị trí, không theo tám Danh mục mặc định của DESIGN — Bộ Danh mục mặc định thật (`default_categories.ts`) không trùng tám tên của DESIGN nên không áp nguyên văn được; quy tắc vị trí ghi trong `<intent-contract>`, sửa là sửa spec.
  - `[low]` `[reject]` (blind) Màu xê dịch khi thêm/xoá Danh mục (Design Notes nói chỉ đổi khi sắp xếp lại) — Có thật: Danh mục đã xoá chuyển xuống cuối thứ tự; quy tắc nằm trong `<intent-contract>`, sửa là sửa spec. Ghi ở Rủi ro còn lại.
  - `[low]` `[reject]` (blind) Đổi Chi · Thu tính lại cả hai breakdown trên toàn sổ — Hàm thuần trong bộ nhớ, cùng chi phí như Sổ tính lại mỗi lần đổi; tách provider là thêm cấu trúc.
  - `[false]` `[reject]` (blind) Tên lấy từ snapshot khác với số — `bookSnapshotProvider` và `reportsViewProvider` cùng đọc `ledgerStateProvider.value.snapshot`; một nguồn.
  - `[low]` `[reject]` (blind) Bộ chọn khoảng dùng chung vẫn nằm trong file của Sổ — Chỉ là chỗ đặt file; không có hỏng hóc cụ thể.
  - `[low]` `[patch]` (blind) Không có test hàng đang mở gập lại khi đổi khoảng/Chi · Thu — Thêm test "an open row closes again when the range or Chi · Thu changes".
  - `[low]` `[reject]` (blind) `categoryBarParts`/vân chưa có unit test; đoạn rất nhỏ khó chạm — Danh sách chi tiết là đường chính; thêm bề rộng tối thiểu là nhánh mới.
  - `[low]` `[reject]` (blind) Hai bước e2e có điều kiện; `'VND'` cố định — Theo mẫu `_bookSummary` (Hộ e2e dùng VND); widget test có số cố định độc lập.
  - `[low]` `[reject]` (blind) Test shell dựa vào empty-state của Thùng rác; vòng tab e2e khẳng định `reports` ở nhánh else — Chỉ ảnh hưởng khi các màn đó đổi; sửa là thêm cấu trúc test.
  - `[low]` `[patch]` (blind) Logic khoảng của `ReportsSelection` (neo ngày đầu, ngày đầu tuần) chưa có test riêng — Thêm test Năm → ‹ → Tháng (Kỳ) và test Tuần với Hộ bắt đầu tuần Chủ nhật.
  - `[low]` `[reject]` (blind) `selectTab`/`selectCategoryKind` lặp constructor — Thẩm mỹ.
  - `[false]` `[reject]` (blind) Chế độ bảng mất mỗi lần quay lại — Nhánh shell là `IndexedStack`, state giữ khi sang mục khác rồi về; chỉ mất khi biểu đồ ẩn.
  - `[low]` `[reject]` (blind) Vai trò tab/radio cho trình đọc màn hình — Nhãn đọc đã nói "tab 1 trên 3, đã chọn"/"chưa dùng được" như spec; thêm cờ sẽ đọc lặp.
  - `[low]` `[reject]` (blind) Câu trống sai khi khoảng chỉ có Chuyển khoản — Chuỗi theo UX-DR261 ghi trong spec; sửa là sửa spec.
  - `[low]` `[reject]` (blind) `today` không đổi lúc nửa đêm — Giống Sổ; sửa cần timer mới.
  - `[low]` `[reject]` (edge) Chế độ bảng giữ khi đổi khoảng/Chi · Thu — Giữ lựa chọn của người dùng là hợp lý; spec không yêu cầu reset.
  - `[low]` `[reject]` (edge) ID mở cũ còn trong `_open` sau khi sổ đổi — Hiếm; vô hại (hàng chỉ mở lại khi con quay lại).
  - `[low]` `[reject]` (edge) Từ 15 Danh mục cấp 1, vị trí 7 và 14 trùng màu + vân — Đúng quy tắc trong spec (UX-DR20); sửa là sửa spec.
  - `[low]` `[reject]` (edge) Nhiều Danh mục tên "Khác"/"Other" cùng `chart-8` — Hiếm; tên + số + % luôn đi kèm.
  - `[low]` `[reject]` (edge) Sheet/picker mở trong lúc view dựng lại thì neo khoảng cũ — Hiếm, giống Sổ.
  - `[low]` `[patch]` (edge) Doc e2e nói "back to their default" nhưng chế độ bảng còn bật — Bước `_reports` bấm "Xem dạng biểu đồ" để trả lại thanh trước khi reset.
  - `[low]` `[patch]` (verification-gap) Hàng mở không được kiểm gập lại khi đổi khoảng hoặc Chi · Thu — Cùng test với dòng blind ở trên.
  - `[low]` `[patch]` (verification-gap) Nhánh neo `range.first` của `selectKind` chưa được kiểm — Test "another kind from a range without today keeps to that range".
  - `[low]` `[patch]` (verification-gap) Ngày đầu tuần của Hộ chưa được kiểm ở Báo cáo — Test "Tuần follows the household's first day of the week, and moves at once when it changes".
  - `[low]` `[reject]` (intent) E2e dùng hàm domain làm oracle — Widget/domain test có số cố định độc lập; e2e kiểm nối dây màn ↔ domain (như Story 4.5).
  - `[low]` `[reject]` (intent) Bước e2e có điều kiện — Như dòng blind cùng nội dung.
  - `[false]` `[reject]` (intent) Heading "Biểu đồ" ẩn khi không có dòng > 0 — UX-DR261 "ẩn biểu đồ"; spec chọn ẩn heading cùng biểu đồ.
  - `[false]` `[reject]` (intent) Chú giải nằm ở danh sách dưới khung — DESIGN `chart-frame` mô tả danh sách "Chi tiết theo Danh mục" (dấu + tên + số + %) ngay dưới biểu đồ; đáp ứng UX-DR22.
  - `[low]` `[reject]` (intent) Màu theo vị trí thay vì theo tên — Như dòng blind cùng nội dung.
  - `[false]` `[reject]` (intent) Test đếm Giao dịch trên Quỹ riêng của người khác trái với chú thích — `validateTransaction` buộc Thu/Chi có tài khoản `Owned`, nên không có Thu/Chi nào trên Quỹ riêng người khác; Quỹ riêng nằm ở vùng private không đọc được. Test chỉ kiểm tính đồng nhất.
  - `[false]` `[reject]` (intent) Tách bộ chọn của Sổ không có test mới — Toàn bộ test bộ chọn Sổ cũ (cùng keys `book-…`) vẫn chạy và xanh, cùng các test bộ chọn của Báo cáo.
  - `[low]` `[patch]` (intent) Tuần chỉ được kiểm như một dòng của sheet — Như dòng verification-gap về ngày đầu tuần.
  - `[false]` `[reject]` (intent) Không kiểm chữ "Còn lại" trên thẻ — Dùng `PeriodCard` sẵn có, đã kiểm ở test Home/Sổ; test Báo cáo kiểm Thu/Chi truyền vào.

## Design Notes

- Khoảng riêng cho Báo cáo: UX chỉ nói đổi `primary-tabs` không đổi khoảng; dùng chung với Sổ sẽ kéo theo cách xem "Tháng" (luôn một năm) của Sổ. Bộ chọn tách thành widget nhận callback để hai nơi dùng cùng giao diện.
- Biểu đồ là thanh xếp chồng ngang 100% theo DESIGN (`categoryShape`, cấm tròn); chú giải chính là danh sách "Chi tiết theo Danh mục" (dấu + tên + số + %), nên UX-DR22 (màu không là khác biệt duy nhất) được đáp ứng. "Khác" là Danh mục thật, không phải nhóm gộp.
- Gán màu theo vị trí trong thứ tự Danh mục của Hộ (EXPERIENCE để quyết ở story này): cùng Danh mục giữ cùng màu giữa các Kỳ; chỉ đổi khi Chủ hộ sắp xếp lại.
- Phần trăm phần dư lớn nhất: `[392000, 3300]` → `[99, 1]`; `[1, 1, 1]` → `[34, 33, 33]` (hoà phần dư thì dòng đứng trước được trước).

## Verification

**Commands:**
- `dart run build_runner build` -- sinh lại `*.g.dart`
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (theo lô nếu quá dài) -- không đổi
- `flutter analyze` và `dart run tool/check_imports.dart` -- không lỗi
- `flutter test` -- tất cả xanh
- `npm --prefix functions test` và `npm --prefix test/rules test` (Emulator đang chạy) -- xanh (không đổi Rules/Functions)
- `flutter test integration_test --flavor dev` trên Android emulator, với Emulator đang chạy -- xanh

## Auto Run Result

Status: done

**Tóm tắt:** Mục Báo cáo (`/reports`, S16) thay empty-state bằng báo cáo theo Danh mục: `primary-tabs` Báo cáo · Xu hướng · Ngân sách (hai tab sau mờ, chưa dùng được), bộ chọn khoảng riêng của Báo cáo (Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn, không dùng chung với Sổ), "Tóm tắt" với `PeriodCard` (Thu, Chi, Còn lại, hai dòng phạm vi), `segmented-tabs` Danh mục · Tài khoản tiền · Quỹ · Người tạo (chỉ Danh mục dùng được), Chi · Thu, "Biểu đồ" (`chart-frame`: tiêu đề + tổng, "Chi lớn nhất: …", thanh xếp chồng ngang 100% vẽ bằng `CustomPaint` với khe 2 px và vân chéo cho màu lặp, chạm đoạn mở hàng tương ứng; "Xem dạng bảng" ↔ "Xem dạng biểu đồ") và "Chi tiết theo Danh mục" hai cấp mở/gập (đọc "đã mở"/"đã gập", "Chỉ <cha>", "N Danh mục con", % làm tròn phần dư lớn nhất). Số theo `incomeExpenseShare` nên tổng dòng = Thu/Chi của thẻ. Khoảng, tab và Chi · Thu giữ trong phiên (provider `keepAlive`), về mặc định khi đổi Hộ. Không đổi Rules/Functions/Home.

**Tệp đã đổi:**
- `lib/domain/reports/category_breakdown.dart` (mới) — `categoryBreakdown`, `categoryChartSlots`, `wholePercents`, các kiểu `ChartSlot`/`CategoryShare`/`SubcategoryShare`/`CategoryBreakdown`.
- `lib/presentation/book/book_period_selector.dart` — tách `ReportRangeSelector` (callback + `keyPrefix`) và `reportRangeCaption`; `BookPeriodSelector` là lớp bọc giữ keys `book-…`.
- `lib/presentation/reports/reports_providers.dart` (mới) — `ReportsTab`, `ReportsChoice`, `ReportsSelection`, `ReportsView`, `reportsViewProvider`.
- `lib/presentation/reports/reports_screen.dart` (mới) — `reportsBody`, `ReportsBody`, primary-tabs, segmented-tabs, trạng thái tải/trống.
- `lib/presentation/reports/category_chart.dart` (mới) — chart-frame, thanh, bảng, dấu màu có vân.
- `lib/presentation/reports/category_breakdown_list.dart` (mới) — danh sách hai cấp mở/gập, `reveal`.
- `lib/app/router.dart` — nối `reportsBody`.
- `lib/l10n/app_vi.arb`, `app_en.arb` — 32 khoá `reports*`.
- `test/domain/reports/category_breakdown_test.dart` (mới), `test/presentation/reports/reports_screen_test.dart` (mới, 24 test), `test/presentation/layout_stress_test.dart` (ca Báo cáo), `test/presentation/shell/app_shell_test.dart` (test lề/độ rộng chuyển sang `/household/trash`), `test/support/long_text_localizations.dart`.
- `integration_test/app_test.dart` — vòng tab mong `ReportsBody`; bước `_reports` (ảnh `31a-reports-category`, `31b-reports-income`).

**Review:** 33 phát hiện — 0 high, 0 medium, 26 low, 7 false. Patch (đều low): test gập hàng khi đổi khoảng/Chi · Thu; test neo khoảng khi đổi loại từ khoảng không chứa hôm nay; test Tuần theo ngày đầu tuần của Hộ; e2e trả lại dạng biểu đồ trước khi reset. Trước review đã thêm test Tuỳ chọn (chọn ngày, › theo số ngày, đóng sheet không đổi) để đủ Matrix. Không defer. Bị loại (lý do ở Review Triage Log): màu theo vị trí và hệ quả của nó (xê dịch khi thêm/xoá, trùng màu từ 15 Danh mục, nhiều "Khác") — quy tắc của spec; câu trống khi chỉ có Chuyển khoản — chuỗi của spec; tính lại hai breakdown, chỗ đặt file, vai trò tab, nửa đêm, sheet mở khi dựng lại, ID mở cũ, chế độ bảng giữ khi đổi, e2e có điều kiện/oracle domain, test shell dựa Thùng rác, lặp constructor, thanh chưa có unit test — low; tên khác nguồn, bảng mất khi quay lại, heading "Biểu đồ" ẩn, chú giải ở danh sách, Quỹ riêng người khác, bộ chọn Sổ thiếu test, chữ "Còn lại" — false.

**Follow-up review:** `false` — lượt đầu, chỉ patch low (0 high, 0 medium).

**Kiểm chứng (sau patch review):**
- `dart run build_runner build` — OK; `dart format --set-exit-if-changed` (theo lô) — không đổi; `flutter analyze` — không lỗi; `dart run tool/check_imports.dart` — OK.
- `flutter test` — 3256 pass, 1 skip có sẵn (trước lần sửa cuối chỉ đổi dấu nháy trong một tên test; `reports_screen_test.dart` chạy lại 24/24).
- `npm --prefix functions test` — 313/313; `npm --prefix test/rules test` — 323/323 (khi chạy song song với e2e, Emulator dùng chung trả 500 ở `clearData` — log "Stream is already completed"; đợi Emulator hồi phục rồi chạy lại thì xanh).
- `flutter test integration_test --flavor dev -d emulator-5554` — trước patch: `app_test.dart` xanh (gồm `_reports`), 58/59 với một lỗi chập chờn ở `outbox_contract_test.dart` (`clearPersistence` "Persistence cannot be cleared while the firestore instance is running"), chạy lại riêng file đó 16/16; sau patch: `app_test.dart` chạy riêng xanh (một lần chạy song song với npm tests lỗi ở bước `_book` vì máy quá tải, ảnh chụp time out; chạy lại một mình thì xanh).

**Rủi ro còn lại:**
- Màu Danh mục theo vị trí trong thứ tự của Hộ: xoá một Danh mục hay thêm Danh mục có thứ tự thấp làm các Danh mục sau đổi màu; "Phí" chỉ có vân khi đứng thứ 8 trở đi. UX để quyết định này cho story này; Vương nên xác nhận.
- `today` của Báo cáo (như Sổ) không tự đổi lúc nửa đêm khi app mở liên tục.
- Firestore Emulator dùng chung lỗi `clearData` khi tải nặng/chạy song song; `outbox_contract_test.dart` có một test chập chờn với `clearPersistence`. Không phải lỗi code của story.
