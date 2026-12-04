---
title: 'Story 4.5: Tìm kiếm và lọc nhiều điều kiện'
type: 'feature'
created: '2026-12-04'
baseline_revision: '76463863aa7cdbc4988a14e1c9ef81992856c4cf'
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

**Problem:** Sổ (S13) và bảng S14 chưa tìm hay lọc được: Chủ hộ không thể lấy riêng các Giao dịch của Techcombank trong Kỳ để so từng dòng với sao kê, cũng không thấy tổng của phần đã lọc (FR-25, UX-DR196, UX-DR197, UX-DR190, UJ-3).

**Approach:** Thêm ô "Tìm theo ghi chú" và hàng `filter-chip` (Tài khoản tiền · Danh mục · Người tạo · Tag · Loại · Khoảng thời gian) vào cách xem Ngày (compact/medium) và S14. Khi có điều kiện, danh sách chỉ còn kết quả (giao mọi điều kiện) và thẻ tổng thành "Tổng của kết quả" ("N Giao dịch khớp" + Thu, Chi, Còn lại); trên S14 thêm dải tổng ở chân bảng và, khi lọc đúng một Tài khoản tiền, thẻ Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra + Số dư cuối. Mọi phép lọc và tổng là hàm Dart thuần trên `LedgerSnapshot` của `LedgerStore` duy nhất.

## Boundaries & Constraints

**Always:**
- Trạng thái lọc (`BookFilter`, domain thuần) gồm: từ khoá, Tài khoản tiền (tập ID và/hoặc tập `AccountType`), Danh mục, Người tạo (uid `createdBy`), Tag, Loại (`TransactionKind`), Khoảng ngày (`DayRange?`). Giữ trong provider `keepAlive` riêng (không nhét vào `BookChoice`), về rỗng khi đổi Hộ và khi người dùng sang mục điều hướng khác Sổ (EXPERIENCE "không giữ khi rời Sổ"); giữ nguyên khi đổi cách xem, đổi khoảng, xoay máy, đổi cỡ cửa sổ (compact ↔ expanded) vì không nằm trong state của widget. Không lưu trên máy hay server.
- Khớp: trong một chip là HOẶC giữa các lựa chọn; giữa các chip và ô tìm là VÀ. Chip trống = không có điều kiện.
  - Từ khoá: `note` của Giao dịch chứa từ khoá đã `trim`, so bằng `foldForSearch` (không phân biệt hoa thường và dấu: "cho" khớp "Chợ"). Chỉ ghi chú Giao dịch; không tìm tên Danh mục, Tag hay Ghi chú theo ngày (Epic 11).
  - Tài khoản tiền: một phía `Owned(id)` của Giao dịch (Thu/Chi: `account`; Chuyển khoản: `from` hoặc `to`) có ID trong tập, hoặc có `snapshot.account(id).type` trong tập loại ("Mọi Quỹ" = `AccountType.fund`). Phía `PrivateFundOf` không bao giờ khớp. Phí chuyển khoản là Chi của Tài khoản tiền nguồn.
  - Danh mục: `categoryId` trong tập, hoặc Danh mục cha của nó trong tập (chọn cha gồm mọi con). Chuyển khoản không khớp khi chip này có điều kiện.
  - Người tạo: `createdBy` trong tập. Tag: có ít nhất một Tag trong tập. Loại: `kind` trong tập (phí chuyển khoản là Chi).
  - Khoảng thời gian: mặc định "Cả Kỳ" (= cả khoảng của bộ chọn; nhãn "Cả khoảng" khi loại khoảng không phải Kỳ). "Chọn ngày…" mở `showDateRangePicker` giới hạn trong khoảng đang xem. Khoảng ngày chỉ áp khi nằm trọn trong khoảng đang xem; sau ‹ › hay đổi khoảng mà không còn nằm trong, nó không áp và chip hiện lại mặc định.
- Dòng kết quả dựng bằng `bookDays(..., where:)` (tham số mới, mặc định giữ hành vi cũ): chỉ Giao dịch hiện (`ledgerVisibility`) và khớp; phí đi trên dòng Chuyển khoản khi cả hai khớp; phí khớp mà Chuyển khoản không khớp thì là dòng Chi riêng; Chuyển khoản khớp mà phí không khớp thì không kèm phí. Tổng ngày và tổng kết quả theo `incomeExpenseShare` của các Giao dịch khớp (Chuyển khoản không tính, số âm trừ thẳng, Tiền chính theo tỷ giá đã lưu). "N" = số dòng kết quả.
- `BookView` giữ `days` không lọc (Lịch, Tuần, Tháng, Tổng kết dùng như cũ) và thêm `filter` + `results` (`null` khi không có điều kiện). Ô tìm và hàng chip chỉ hiện ở cách xem Ngày và S14; các cách xem khác không đổi và không bị lọc, bộ lọc vẫn còn khi quay về Ngày.
- Hàng chip theo đúng thứ tự trên. Chip chưa lọc: nền `surfaceContainerLow`, chữ `onSurfaceVariant`, `labelMd`, bo `full`, cao ≥ 32 trong vùng chạm 48, "Danh mục: Tất cả" + `expand_more`. Chip đang lọc: nền `primaryContainer`, chữ `onPrimaryContainer`, dấu `check` đầu chip, giá trị ("Techcombank", "Techcombank +2", "Mọi Quỹ", "Chi, Thu", "10/11 – 15/11/2026"), nút ✕ riêng vùng chạm 48 không chồng chip, đọc "Xoá bộ lọc Danh mục". Compact: hàng cuộn ngang; expanded: `Wrap`. Chạm chip mở bottom-sheet chọn nhiều (`PickerSheetFrame`, mỗi dòng đọc trạng thái đã chọn/chưa, nút "Xong" áp lựa chọn; đóng sheet không đổi gì). Esc đóng sheet và trả tiêu điểm về chip.
- Lựa chọn trong sheet: Tài khoản tiền — mục "Mọi <loại>" cho mỗi `AccountType` có Tài khoản tiền còn sống, rồi từng Tài khoản tiền theo `liveAccountsInOrder` (gồm ẩn; không có Quỹ riêng của người khác). Danh mục — nhóm Chi rồi Thu, cha rồi con thụt vào (`categoryTree`). Người tạo — các `createdBy` khác nhau của Giao dịch hiện, nhãn `BookLabels.memberName` (người rời Hộ giữ tên, uid lạ "Thành viên cũ"). Tag — `knownTags`; chưa có thì câu "Chưa có Tag nào.". Loại — Thu · Chi · Chuyển khoản.
- Ô tìm: `text-field` có nhãn "Tìm theo ghi chú" luôn hiện (không placeholder thay nhãn), biểu tượng `search`, nút xoá từ khoá khi có chữ; mỗi lần gõ cập nhật kết quả ngay.
- Có điều kiện, cách xem Ngày: `PeriodCard` thành "Tổng của kết quả" (tham số mới `matchCount`: dòng đầu "N Giao dịch khớp" thay khoảng + chip ngày, nhãn "Còn lại"; vẫn hai dòng phạm vi). Không có kết quả: thẻ số 0 + empty-state "Không có Giao dịch khớp." + nút "Xoá bộ lọc" (xoá mọi điều kiện kể cả từ khoá). Không có điều kiện: màn y như trước.
- Có điều kiện, S14: ô tìm + chip dưới bộ chọn khoảng; thay `PeriodCard` bằng thẻ theo Tài khoản tiền khi chip Tài khoản tiền là đúng một Tài khoản tiền (không chọn loại), còn lại không có thẻ; bảng chỉ có kết quả; dải "Tổng của kết quả" ở chân bảng (nền `surfaceContainerLow`, viền trên `outlineVariant`, `labelLg`): "N Giao dịch khớp · Thu +… · Chi −… · Còn lại …" + hai dòng phạm vi. Không kết quả: empty-state như compact.
- Thẻ theo Tài khoản tiền (S14): tiêu đề "<tên> · <khoảng>"; năm ô Số dư đầu (kèm ngày đầu khoảng) · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra (kèm "N Giao dịch", Chi "N Giao dịch + M phí chuyển khoản", "N Chuyển khoản") + Số dư cuối lớn (kèm ngày cuối) + dòng công thức "Số dư cuối = Số dư đầu + Thu − Chi + Chuyển khoản vào − Chuyển khoản ra. Phí chuyển khoản tính vào Chi.". Số theo Tiền tệ của Tài khoản tiền, từ `accountFlowOf`/`accountBalanceAt` trên khoảng hiệu lực, chỉ theo Tài khoản tiền và khoảng (bỏ qua các điều kiện khác), nên Số dư cuối = Số dư đầu + Thu − Chi + vào − ra. Thẻ ghi nợ: hai ô số dư hiện "—". Mỗi ô là một mục đọc ("Số dư đầu: 18.240.000 đồng, 05/11/2026").
- Trình đọc màn hình: khi có điều kiện và (điều kiện, N) đổi rồi đứng yên ~700 ms, thông báo lịch sự "N Giao dịch khớp" (`SemanticsService.sendAnnouncement`), không lấy tiêu điểm; không thông báo khi không có điều kiện.
- Mọi vai trò (kể cả Người xem) tìm và lọc được. Cỡ chữ 200% ở 360 px không tràn (chip cuộn ngang, chữ chip không cắt). Chuỗi mới chỉ qua ARB `vi`/`en`, mỗi khoá có `@key` mô tả và placeholder. `domain/` thuần Dart.

**Never:**
- Không query Firestore riêng, không `limit`, không lưu kết quả hay tổng; không đổi Rules, Functions, Home.
- Không "Chọn tất cả kết quả"/sửa hàng loạt (FR-52, Epic 11), không tìm Ghi chú theo ngày (Epic 11), không Carry-over (Epic 8), không Chuyển khoản tính như Chi (Epic 7), không phím tắt `/`, không chip Quỹ riêng, không lọc Lịch/Tuần/Tháng/Tổng kết.
- Không thêm golden mới.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tìm không dấu | Ghi chú "Chợ" và "Đi chợ sáng"; gõ " cho " | 2 dòng khớp; "2 Giao dịch khớp"; Thu/Chi/Còn lại của 2 dòng | — |
| Lọc một Tài khoản tiền | Techcombank; Chuyển khoản Techcombank→MoMo phí 3.300; Chi 92.000 Techcombank | Dòng Chuyển khoản (kèm phí) + dòng Chi; Chi = −95.300; N = 2 | — |
| Loại Chi | Chỉ "Chi" | Chuyển khoản ẩn; phí của nó là dòng Chi riêng, vào tổng Chi | — |
| VÀ giữa chip | Techcombank + Loại Thu | Chỉ Thu của Techcombank | — |
| Theo loại | "Mọi Quỹ" | Giao dịch có một phía là Tài khoản tiền loại Quỹ (cả nạp/rút) | — |
| Danh mục cha | "Ăn uống" | Gồm Chi ở "Đi chợ" (con); Chuyển khoản không khớp | — |
| Khoảng ngày | 10/11–15/11 trong Kỳ 05/11–04/12, rồi › | Chỉ các ngày đó; sau › chip "Cả Kỳ", lọc cả Kỳ mới | Huỷ picker → giữ như cũ |
| Không khớp | Từ khoá "xyz" | Thẻ 0 + "Không có Giao dịch khớp." + "Xoá bộ lọc" → về Sổ đầy đủ | — |
| Quỹ riêng người khác | Chuyển khoản tới `PrivateFundOf` | Không có trong danh sách chọn; lọc Tài khoản tiền nguồn vẫn ra dòng đó | — |
| Thẻ Tài khoản tiền | S14, chỉ Techcombank, số dư ban đầu 10.000.000 | Số dư đầu = số dư cuối ngày trước khoảng; Số dư cuối = đầu + Thu − Chi + vào − ra = `accountBalanceAt(cuối khoảng)` | Thẻ ghi nợ: số dư "—" |
| Đổi cỡ cửa sổ | Lọc ở compact rồi mở rộng lên expanded | S14 vẫn lọc như cũ, chip và từ khoá giữ | — |
| Rời Sổ | Lọc rồi sang Home, quay lại Sổ | Bộ lọc đã xoá | — |

</intent-contract>

## Code Map

- `lib/presentation/book/book_screen.dart:83-203` -- `BookBody`: `expanded` (:113), `periodCard` (:114), `header` (:124), `rowFocus.order` (:139, phải theo dòng đang hiện), `withHeader`/`emptyRange` (:144-161), nhánh expanded (:163) và `switch (view.mode)` (:172). `_BookDayList` (:213) dùng `view.days` cho danh sách và neo ngày — đổi sang nhận danh sách ngày cần hiện.
- `lib/presentation/book/book_providers.dart` -- `BookSelection` (:171, mẫu notifier keepAlive reset theo Hộ), `BookView` (:345, `==`/`hashCode` viết tay, `income`/`expense` cộng từ `days`), `bookViewProvider` (:469, gọi `bookDays` :503), `bookSnapshotProvider` (:530), `memberNamesProvider` (:560). Thêm provider `@riverpod` cần `dart run build_runner build`.
- `lib/domain/reports/book_days.dart:102` -- `bookDays`, `_entryOf` (phí đi theo Chuyển khoản), `shownFeesOf` (:184); nơi thêm `where`.
- `lib/domain/transactions/note_suggestions.dart:63` -- `foldForSearch(text).text` (bỏ dấu, chữ thường).
- `lib/domain/transactions/transaction.dart:90-160` -- `Income`/`Expense`/`Transfer` (`note`, `tags`, `createdBy` = uid, `kind`, `feeOf`); `transaction_use_cases.dart:505` -- `knownTags`.
- `lib/domain/accounts/account.dart:8` (`AccountType`), `account_layout.dart:150` (`liveAccountsInOrder`); `lib/domain/categories/category_layout.dart:60,163` (`parentOf`, `categoryTree`).
- `lib/domain/reports/account_detail.dart:40,326` -- `accountFlowOf` (Thu → inflow, Chi → outflow có dấu, Chuyển khoản theo dấu; thẻ ghi nợ change 0), `accountBalanceAt` (cuối ngày, `null` cho thẻ ghi nợ); nơi thêm `AccountStatement`.
- `lib/presentation/book/book_table.dart:134-430` -- `BookTable(view, periodCard, selector, padding)`: sliver đầu (selector + card, :338), card bảng (caption, `_HeadingRow`, `SliverList`, spacer :413) — chỗ thêm dải chân bảng; `_entries` từ `view.days` (:308).
- `lib/presentation/home/period_card.dart:29-180` -- `PeriodCard`; thêm `matchCount` (Home giữ nguyên). `_PeriodTile` riêng tư.
- `lib/presentation/book/book_period_selector.dart:29,213,267` -- `bookRangeText`, mẫu `showAppModalBottomSheet` + `showDateRangePicker`, `BookRangeSheet`.
- `lib/presentation/record/record_pickers.dart:54,63,132` -- `pickerSheetConstraintsOf`, `PickerSheetFrame(title, child, action)`, `PickerRow` (dấu check khi `selected`).
- `lib/presentation/accounts/account_type_labels.dart` -- `accountTypeChoiceLabel`, `defaultGroupName`, `accountTypeIcon`.
- `lib/presentation/book/book_labels.dart:62,107` -- `accountName`, `memberName`; `lib/presentation/common/empty_state.dart`, `money_text.dart` (`formatSignedMoney`, `moneyColor`, `MoneyText`), `money_speech.dart` (`spokenMoney`).
- `lib/presentation/sync/connectivity_announcer.dart:55` -- mẫu `SemanticsService.sendAnnouncement`; test dùng `tester.takeAnnouncements()` (`test/presentation/amount/amount_input_test.dart:604`).
- `lib/presentation/shell/app_shell.dart:59-70` -- `_goTab`, `_goDestination`: nơi xoá bộ lọc khi sang mục khác Sổ (`AppDestination.book`).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- khoá book ở cuối file (sau `bookSummaryTotalSpoken`); dùng lại `homePeriodIncome`, `homePeriodExpense`, `bookRemaining`, `homePeriodScopeTransfers`, `homePeriodScopePrivateFunds`, `bookKindExpense/Income`, `bookTransferTag`.
- `test/support/book_harness.dart` -- `pumpBook(tester, {ledger, size, role, textScale, members, ...})`, `bookLedger(transactions, extraAccounts)`, `TestLedger.emit`, `bookAccounts` (Ví/Techcombank/MoMo), `bookCategories` (Ăn uống › Đi chợ, Lương, Phí), `bookExpense/Income/Transfer/Fee`, `bookToday` 24/11/2026; `shell_harness.dart` `compactSize`/`expandedSize`; `ledger_fixtures.dart` (`account`, `category`, `expense`). Thành viên giả: test-uid "Minh", uid-lan "Lan", uid-left "Hùng" (đã rời).
- `test/presentation/book/book_screen_test.dart`, `book_table_test.dart` (golden `book_day_compact`, `book_table_expanded` sẽ đổi vì ô tìm + chip), `test/presentation/layout_stress_test.dart`, `test/support/long_text_localizations.dart`.
- `integration_test/app_test.dart:935-937,4748-4810` -- `_bookSummary` (mẫu bước, ảnh `30e`), `_book` S14 đổi `tester.view.physicalSize` (:3686-3709); bước mới đặt sau `_bookSummary`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/reports/book_filter.dart` (mới) -- `BookFilter` bất biến (`==`/`hashCode`, `toString` không có từ khoá/tên), `isActive`, `effectiveRange(DayRange shown)`, `without(BookFilterField)`, `matcher(LedgerSnapshot)` trả hàm `bool Function(Transaction)` (gập từ khoá một lần); `enum BookFilterField {accounts, categories, creators, tags, kinds, days}`; `bookCreatorsOf(snapshot)` -- quy tắc khớp ở Always.
- `lib/domain/reports/book_days.dart` -- `bookDays(..., where)` theo quy tắc phí ở Always; không đổi kết quả khi `where == null`.
- `lib/domain/reports/account_detail.dart` -- `AccountStatement` (opening?, income/incomeCount, expense/expenseCount/feeCount, transferIn/Count, transferOut/Count, closing?; `toString` không số tiền) + `accountStatement(snapshot, account, range)`.
- `lib/presentation/book/book_providers.dart` -- notifier keepAlive `bookFilterProvider` (setQuery, setAccounts(ids, types), setCategories, setCreators, setTags, setKinds, setDays, clear(field), clearAll; reset theo Hộ); `BookView` thêm `filter`, `results`, getters đếm/Thu/Chi kết quả (cập nhật `==`/`hashCode`); `bookViewProvider` tính `results` trên `effectiveRange`; `@riverpod AccountStatement? bookAccountStatement` (đúng một ID, không loại, Tài khoản tiền còn sống).
- `lib/presentation/home/period_card.dart` -- tham số `matchCount`.
- `lib/presentation/book/book_filter_bar.dart` (mới) -- ô tìm (controller đồng bộ với provider khi bị xoá từ ngoài), hàng chip, sheet chọn nhiều + sheet khoảng ngày, `BookNoMatch`, bộ thông báo "N Giao dịch khớp". Keys: `book-search`, `book-search-clear`, `book-filter-<field>` (`accounts|categories|creators|tags|kinds|days`), `book-filter-<field>-clear`, `book-filter-option-<id>` (loại: `type-<wireName>`; Loại: `kind-<wireName>`; Tag: `tag-<tag>`), `book-filter-done`, `book-filter-whole`, `book-filter-pick-days`, `book-no-match`, `book-filter-clear-all`.
- `lib/presentation/book/book_account_card.dart` (mới) -- thẻ theo Tài khoản tiền; keys `book-account-card`, `book-account-opening|income|expense|transfer-in|transfer-out|closing`.
- `lib/presentation/book/book_table.dart` -- nhận header đã ráp từ `BookBody` thay cho `periodCard`/`selector`; dòng từ `results ?? days`; dải `book-table-results` khi có điều kiện.
- `lib/presentation/book/book_screen.dart` -- ráp header theo cách xem/khung, thẻ kết quả (key `book-results`), không khớp, bộ thông báo; cập nhật doc lớp.
- `lib/presentation/shell/app_shell.dart` -- xoá bộ lọc khi đi tới mục khác Sổ.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- khoá mới: nhãn ô tìm, xoá từ khoá, tên sáu trường, "{field}: {value}", "Tất cả", "Mọi người", "Cả Kỳ", "Cả khoảng", "{first} +{count}", "Mọi {type}", "Theo loại", "Xoá bộ lọc {field}", "Xong", "Chưa có Tag nào.", "Chọn ngày…", "{count} Giao dịch khớp" (plural en), tiêu đề/thân empty-state, "Xoá bộ lọc", tiêu đề thẻ, năm nhãn ô + Số dư cuối, ba chú thích đếm, công thức, nhãn đọc ô.
- `test/domain/reports/book_filter_test.dart` (mới) -- mọi dòng Matrix ở mức domain (+ `where == null` giữ nguyên `bookDays`, tổng kết quả == tổng `incomeExpenseShare` của Giao dịch khớp, thẻ ghi nợ, người rời Hộ).
- `test/domain/reports/account_detail_test.dart` -- `accountStatement`: đẳng thức Số dư cuối, phí vào Chi và `feeCount`, hoàn tiền âm, khác tiền tệ, thẻ ghi nợ `null`.
- `test/presentation/book/book_filter_test.dart` (mới) -- thứ tự và nhãn chip, gõ tìm, chọn trong sheet + Xong, đóng sheet không đổi, ✕ từng chip, không khớp + Xoá bộ lọc, đổi cách xem rồi về Ngày vẫn lọc, compact → expanded giữ lọc, sang Home rồi về thì đã xoá, thông báo sau ổn định (`takeAnnouncements`), S14 dải chân + thẻ Tài khoản tiền + thẻ ghi nợ, Người xem lọc được, 200% ở 360 px không tràn, nhãn đọc vi/en.
- `test/presentation/book/book_screen_test.dart`, `book_table_test.dart`, `test/presentation/layout_stress_test.dart`, `long_text_localizations.dart` (nếu liệt kê khoá) -- theo chữ ký mới; golden `book_day_compact`/`book_table_expanded` cập nhật `--update-goldens` cả `windows` và `linux` (Linux: WSL Ubuntu Flutter 3.50.1 như Story 4.2; không chạy được thì ghi rõ ở Auto Run Result).
- `integration_test/app_test.dart` -- bước `_bookFilter` sau `_bookSummary`: Sổ › Ngày, gõ một từ có trong ghi chú của Hộ e2e → "N Giao dịch khớp" khớp N tính bằng domain trên Kỳ hiện tại; Loại = Chi → N mới; ảnh `30f-book-filter`; ✕ hết; expanded 1280×800 lọc một Tài khoản tiền → thẻ có Số dư cuối = `accountBalanceAt` cuối khoảng, dải chân hiện N; ảnh `30g-book-filter-account`; xoá lọc, reset `bookSelectionProvider`, trả cỡ màn, về hub.

**Acceptance Criteria:**
- Given Sổ › Ngày (compact) hoặc S14, when dùng chip theo thứ tự Tài khoản tiền · Danh mục · Người tạo · Tag · Loại · Khoảng thời gian ("Cả Kỳ") và ô "Tìm theo ghi chú", then danh sách chỉ còn Giao dịch thoả mọi điều kiện, chip đang lọc có ✕ riêng, không có chip Quỹ riêng.
- Given đang tìm hoặc lọc, when kết quả ổn định, then thấy "N Giao dịch khớp" + Thu, Chi, Còn lại của kết quả (compact: thẻ trên nhóm ngày; S14: dải chân bảng), Chuyển khoản không tính, và trình đọc màn hình nghe "N Giao dịch khớp" một lần.
- Given S14 lọc đúng một Tài khoản tiền, when xem, then có thẻ Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra + Số dư cuối khớp đẳng thức FR-7; and bộ lọc còn nguyên khi đổi cỡ cửa sổ hay xoay máy.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 32 findings — high 0, medium 2, low 26, false 4, maybe-false 0
- findings:
  - `[medium]` `[reject]` (blind) Lọc một ngân hàng có thẻ ghi nợ liên kết: thẻ Tài khoản tiền tính cả Chi của thẻ (qua `balanceContribution`) còn bảng chỉ có dòng `Owned(ngân hàng)` — Có thật, nhưng cả hai quy tắc được ghi rõ trong `<intent-contract>` (khớp theo ID `Owned`; thẻ từ `accountFlowOf`/`accountBalanceAt`); sửa là sửa spec của build này. Ghi ở Rủi ro còn lại.
  - `[low]` `[reject]` (blind) Bộ lọc chỉ bị xoá khi chạm mục của shell; `router.go` từ S12, deep link, Back trên web vẫn giữ — Đường hiếm; sửa cần theo dõi đổi nhánh (thêm state/listener), không phải sửa trực tiếp. Gọi `_leaveBook` hai lần vô hại.
  - `[low]` `[reject]` (blind) Mỗi phím gõ tính lại cả `days` không lọc và `results`, kể cả ở cách xem không lọc — `bookDays` thuần trong bộ nhớ, cùng chi phí với mỗi lần sổ đổi trước đây; không có độ trễ đo được; tách provider là thêm cấu trúc.
  - `[low]` `[patch]` (blind) Chú thích bảng S14 vẫn ghi cả khoảng khi chip Khoảng thời gian đang thu hẹp — Caption dùng `filter.effectiveRange(view.range)`.
  - `[low]` `[patch]` (blind) S14 không khớp: không có "0 Giao dịch khớp" và tổng 0 — Nhánh rỗng hiện `BookResultsStrip` (0) cùng `BookNoMatch`.
  - `[false]` `[reject]` (blind) Ô tìm mất tiêu điểm khi gõ lúc có `focusDay` vì danh sách đổi giữa hai bố cục — Sliver header là con đầu, không key, cùng kiểu `SliverPadding` ở cả hai nhánh của `CustomScrollView` (cùng key `book-list`), nên element và `TextField` được giữ khi dựng lại.
  - `[low]` `[reject]` (blind) Thông báo "N Giao dịch khớp" lặp lại khi thanh lọc dựng lại (đổi cách xem, đổi cỡ cửa sổ) hoặc khi thêm dấu cách cuối — Chỉ là một câu đọc thêm; sửa cần giữ "lần đọc trước" ngoài widget.
  - `[low]` `[reject]` (blind) Khoảng ngày bị ẩn khi sang Kỳ khác rồi tự áp lại khi quay về — Đúng spec ("không áp, chip hiện lại mặc định"); khi quay về chip hiện lại khoảng ngày có ✕ nên thấy được.
  - `[low]` `[reject]` (blind) Sheet giữ lựa chọn không còn trong danh sách (Tài khoản tiền/Danh mục đã xoá, Tag hết dùng) — Hiếm; ✕ của chip vẫn xoá được; sửa là thêm nhánh lọc lựa chọn.
  - `[low]` `[patch]` (blind) Tên Người tạo xếp theo mã ký tự ("Đức" sau "Vy") — Xếp theo `foldForSearch(name).text` rồi theo tên.
  - `[low]` `[patch]` (blind) E2e `_bookFilter` `firstWhere` không `orElse`; thiếu test `accountStatement` Thu âm (Chuyển khoản số tiền 0 không tồn tại vì `validateTransaction` buộc `amount > 0`) — Thêm `orElse: fail(...)`, thêm test Thu âm.
  - `[low]` `[patch]` (blind) Ink/focus của chip đang lọc dùng `StadiumBorder`/`CircleBorder` trên nửa chip — Đổi sang `RoundedRectangleBorder` theo `startRadius`/`endRadius`.
  - `[medium]` `[patch]` (edge) `Focus.onKeyEvent` của bảng S14 bọc cả ô tìm và chip: Enter khi gõ mở Giao dịch, mũi tên/Home/End bị bảng chiếm — `_onKey` bỏ qua khi bảng không giữ tiêu điểm chính.
  - `[low]` `[patch]` (edge) S14 lọc, xoá dòng khớp cuối từ ngăn bên: `emptyFocus` không gắn vào đâu nên mất tiêu điểm — Bọc `BookNoMatch` của S14 bằng `Focus(emptyFocus)` như compact.
  - `[low]` `[reject]` (edge) Lựa chọn cũ không bỏ chọn được trong sheet — Như dòng blind cùng nội dung.
  - `[low]` `[reject]` (edge) Sheet Tài khoản tiền/Danh mục/Người tạo không có câu khi rỗng — Chỉ xảy ra với Hộ chưa có dữ liệu (khi đó Sổ trống); thêm chuỗi là nhánh mới.
  - `[low]` `[reject]` (edge) Từ khoá chỉ gồm dấu kết hợp: `isActive` đúng nhưng khớp mọi dòng — Gần như không gõ được trên bàn phím thường; vô hại (hiện đủ dòng).
  - `[low]` `[patch]` (edge) E2e `firstWhere` không `orElse` — Như dòng blind cùng nội dung.
  - `[low]` `[reject]` (edge) Rời Sổ bằng đường khác shell không xoá bộ lọc — Như dòng blind cùng nội dung.
  - `[low]` `[reject]` (edge) Thông báo lặp khi dựng lại — Như dòng blind cùng nội dung.
  - `[low]` `[patch]` (verification-gap) Chưa có test bộ lọc về rỗng khi đổi Hộ — Test mới với `households.emit`.
  - `[low]` `[patch]` (verification-gap) Chưa có test rời Sổ qua sidebar (expanded, mục không phải tab gốc) — Test mới.
  - `[low]` `[patch]` (verification-gap) Thẻ Tài khoản tiền chưa kiểm khi hai Tài khoản tiền, có loại, có chip khác, có khoảng ngày — Test S14 mới.
  - `[low]` `[patch]` (verification-gap) Sheet Khoảng thời gian chưa kiểm hành động ("Cả Kỳ", chọn ngày, huỷ picker) — Test mới.
  - `[low]` `[reject]` (verification-gap) Chưa có test tiêu điểm sau khi xoá dòng lúc đang lọc — Đường hẹp; `order` dùng `shownDays` là sửa song song một dòng; thêm test không phải sửa trực tiếp.
  - `[false]` `[reject]` (intent) Các cách xem khác ngoài Ngày không lọc (A1 thay vì A2) — AC đặt "Tổng của kết quả" trên nhóm ngày, chỉ có ở Ngày; bộ lọc vẫn giữ khi đổi cách xem như EXPERIENCE.
  - `[false]` `[reject]` (intent) Khoảng thời gian bị giới hạn trong khoảng của bộ chọn (B1 thay vì B2) — Khoảng tuỳ ý vẫn chọn được bằng bộ chọn khoảng "Tuỳ chọn" rồi lọc trong đó; mặc định "Cả Kỳ" của AC hợp với B1.
  - `[low]` `[reject]` (intent) Thẻ Tài khoản tiền và dải kết quả lệch nhau khi có chip khác (C1) — Lựa chọn có chủ đích trong `<intent-contract>` để đẳng thức số dư luôn đúng; sửa là sửa spec.
  - `[low]` `[patch]` (intent) S14 không khớp không có dải "Tổng của kết quả" — Như dòng blind cùng nội dung.
  - `[false]` `[reject]` (intent) Xoay máy trong compact chưa được test — Bộ lọc nằm trong provider `keepAlive`, không trong state widget; xoay trong compact không dựng lại provider, nên giữ theo cấu trúc; compact ↔ expanded đã test.
  - `[low]` `[reject]` (intent) E2e dùng cùng hàm domain làm oracle, không kiểm Thu/Chi — Widget test có số cố định độc lập; e2e kiểm nối dây màn ↔ domain.
  - `[low]` `[reject]` (intent) Quy tắc xoá khi rời Sổ chỉ nối vào chạm shell — Như dòng blind cùng nội dung.

## Design Notes

- Lọc chỉ ở cách xem Ngày và S14 vì mockup chỉ vẽ ở đó và tổng của Lịch/Tuần/Tháng/Tổng kết là tổng của khoảng; bộ lọc vẫn giữ khi đổi cách xem (EXPERIENCE "giữ khi chuyển cách xem"). Thứ tự chip và chip Khoảng thời gian theo UX-DR196 (mockup desktop lệch thứ tự, bỏ qua). Không tìm Tag hay Ghi chú theo ngày: AC của story chỉ nói ghi chú Giao dịch.
- "Khoảng thời gian: Cả Kỳ" thu hẹp trong khoảng của bộ chọn (không vượt ra ngoài), nên bộ chọn ‹ › vẫn là cách đổi Kỳ duy nhất.
- Thẻ theo Tài khoản tiền bỏ qua các điều kiện khác để luôn đối chiếu được với sao kê (đẳng thức số dư đúng); số liệu cùng nguồn với chi tiết Tài khoản tiền (S26). Thẻ ghi nợ không có số dư riêng nên ô số dư "—".

```dart
final match = filter.matcher(snapshot);          // gập từ khoá một lần
final range = filter.effectiveRange(view.range);  // khoảng ngày chỉ khi nằm trọn
final results = bookDays(snapshot, from: range.first, to: range.last,
    mainCurrency: currency, where: match);
```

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

**Tóm tắt:** Sổ › Ngày (compact/medium) và bảng S14 có ô "Tìm theo ghi chú" (không phân biệt hoa thường và dấu, chỉ ghi chú Giao dịch) và hàng `filter-chip` theo đúng thứ tự Tài khoản tiền (chọn nhiều hoặc "Mọi <loại>", ví dụ "Mọi Quỹ") · Danh mục (cha gồm con) · Người tạo · Tag · Loại · Khoảng thời gian ("Cả Kỳ", hoặc vài ngày trong khoảng đang xem). Trong một chip là HOẶC, giữa các chip và ô tìm là VÀ; chip đang lọc có ✕ riêng ("Xoá bộ lọc <tên>"); không có chip Quỹ riêng, phía Quỹ riêng của người khác không bao giờ khớp. Có điều kiện: compact thay thẻ tổng bằng "Tổng của kết quả" ("N Giao dịch khớp" + Thu, Chi, Còn lại, hai dòng phạm vi); S14 có dải "Tổng của kết quả" ở chân bảng và, khi lọc đúng một Tài khoản tiền, thẻ Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra + Số dư cuối (đẳng thức FR-7, thẻ ghi nợ "—"). Không khớp: "Không có Giao dịch khớp." + "Xoá bộ lọc" (S14 kèm dải 0). Trình đọc màn hình nghe "N Giao dịch khớp" sau ~700 ms ổn định. Bộ lọc nằm trong provider `keepAlive`: giữ khi đổi cách xem, đổi khoảng, xoay máy, đổi cỡ cửa sổ; về rỗng khi đổi Hộ hoặc sang mục khác Sổ. Lịch/Tuần/Tháng/Tổng kết không lọc. Mọi tính toán là hàm thuần trên `LedgerStore` duy nhất; không đổi Rules/Functions/Home.

**Tệp đã đổi:**
- `lib/domain/reports/book_filter.dart` (mới) — `BookFilter`, `BookFilterField`, `matcher`, `effectiveRange`/`within`, `bookCreatorsOf`.
- `lib/domain/reports/book_days.dart` — `bookDays(..., where)` với quy tắc phí chuyển khoản khi lọc.
- `lib/domain/reports/account_detail.dart` — `AccountStatement`, `accountStatement`.
- `lib/domain/period/day_format.dart` — `formatDayMonth` cho nhãn khoảng ngày.
- `lib/presentation/book/book_providers.dart` — `bookFilterProvider`, `BookView.filter/results`, `bookAccountStatementProvider`.
- `lib/presentation/book/book_filter_bar.dart` (mới) — ô tìm, chip, sheet chọn nhiều/khoảng ngày, `BookNoMatch`, `BookMatchAnnouncer`.
- `lib/presentation/book/book_account_card.dart` (mới) — thẻ theo Tài khoản tiền (S14).
- `lib/presentation/book/book_table.dart` — nhận header, dòng kết quả, `BookResultsStrip`, phím chỉ khi bảng giữ tiêu điểm, caption theo khoảng hiệu lực.
- `lib/presentation/book/book_screen.dart` — ráp header/thẻ kết quả/không khớp theo cách xem và khung.
- `lib/presentation/home/period_card.dart` — tham số `matchCount`.
- `lib/presentation/shell/app_shell.dart` — xoá bộ lọc khi sang mục khác Sổ.
- `lib/l10n/app_vi.arb`, `app_en.arb` — chuỗi tìm/lọc/thẻ Tài khoản tiền.
- `test/domain/reports/book_filter_test.dart` (mới), `test/domain/reports/account_detail_test.dart`, `test/presentation/book/book_filter_test.dart` (mới), `book_screen_test.dart`, `book_table_test.dart`, `transaction_row_test.dart`, `test/presentation/layout_stress_test.dart`, `test/support/book_harness.dart` (`tallCompactSize`/`tallExpandedSize` vì đầu Sổ cao thêm ~112 px), `long_text_localizations.dart`.
- `test/presentation/book/goldens/{windows,linux}/book_day_compact.png`, `book_table_expanded.png` — cập nhật có chủ đích (ô tìm + chip); Linux tạo bằng Flutter 3.50.1 trong WSL.
- `integration_test/app_test.dart` — bước `_bookFilter`, ảnh `30f-book-filter`, `30g-book-filter-account`.

**Review:** 32 phát hiện — 0 high, 2 medium, 26 low, 4 false. Patch: 1 medium (phím của bảng S14 bị bắt khi gõ ô tìm/chip) và các nhóm low (caption theo khoảng hiệu lực; S14 không khớp có dải 0 và `emptyFocus`; xếp tên Người tạo theo chữ đã bỏ dấu; hình ink của chip; e2e `orElse`; test `accountStatement` Thu âm; test đổi Hộ, rời Sổ qua sidebar, các tổ hợp thẻ Tài khoản tiền, hành động sheet Khoảng thời gian). Không defer. Bị loại (lý do ở Review Triage Log): thẻ ghi nợ liên kết làm thẻ Tài khoản tiền lệch bảng (medium — quy tắc ghi rõ trong intent-contract, sửa là sửa spec); thẻ lệch dải khi có chip khác (thiết kế C1); rời Sổ bằng đường ngoài shell; tính lại `days` mỗi phím; thông báo lặp khi dựng lại; khoảng ngày quay lại khi về Kỳ cũ; lựa chọn cũ trong sheet; sheet rỗng không chú thích; từ khoá chỉ có dấu; test tiêu điểm sau xoá khi lọc; e2e dùng oracle domain — low; mất tiêu điểm ô tìm khi có `focusDay`, A1/B1, xoay trong compact — false.

**Follow-up review:** `false` — lượt đầu, patch 0 high, 1 medium, các nhóm low.

**Kiểm chứng (sau patch review):**
- `dart format --set-exit-if-changed` (theo lô) — không đổi; `flutter analyze` — không lỗi; `dart run tool/check_imports.dart` — OK.
- `flutter test` — 3201 pass, 1 skip có sẵn (cảnh báo "tap missed" có sẵn ở test stress chi tiết Tài khoản tiền, không liên quan).
- `npm --prefix functions test` — 313/313; `npm --prefix test/rules test` — 323/323 (lượt đầu Emulator dùng chung trả 500 khi xoá dữ liệu, 315 test bị huỷ; xoá dữ liệu `demo-ourmoney` lại rồi chạy lại thì xanh).
- `flutter test integration_test --flavor dev -d emulator-5554` — 59/59 trước và sau patch review (gồm `_bookFilter`).

**Rủi ro còn lại:**
- Lọc một ngân hàng có thẻ ghi nợ liên kết: thẻ Tài khoản tiền (S14) tính cả Chi của thẻ (như chi tiết Tài khoản tiền S26) nhưng bảng chỉ có Giao dịch ghi thẳng vào ngân hàng; người dùng phải chọn thêm thẻ để thấy các dòng đó (khi đó thẻ Tài khoản tiền ẩn). Cần quyết định sản phẩm.
- Rời Sổ bằng `router.go`/deep link/Back trên web không xoá bộ lọc.
- Thông báo "N Giao dịch khớp" có thể đọc lại khi thanh lọc dựng lại (đổi cách xem, đổi cỡ cửa sổ).
- Firestore Emulator dùng chung lúc tải nặng trả 500 khi xoá dữ liệu; không phải lỗi code.
