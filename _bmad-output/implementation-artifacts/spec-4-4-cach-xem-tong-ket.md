---
title: 'Story 4.4: Cách xem Tổng kết'
type: 'feature'
created: '2026-12-04'
baseline_revision: '81f32548764e1a9a1346ff130c637dfa76fb5aa9'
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

**Problem:** Ở Sổ, đoạn Tổng kết của `view-switcher` (4.2) vẫn chỉ hiện "Cách xem này sắp có": chưa có một màn tóm tắt Kỳ gồm Thu, Chi, Còn lại và chi theo từng Tài khoản tiền như Money Manager (FR-25, FR-24, UX-DR359, UX-DR189).

**Approach:** Cách xem Tổng kết giữ header chung (switcher, bộ chọn khoảng, `summary-card` Thu/Chi/Còn lại có hai dòng phạm vi), bên dưới thêm khối "Chi theo Tài khoản tiền": mỗi Tài khoản tiền có khoản Chi trong khoảng là một dòng, cộng lại đúng bằng tổng Chi. Số liệu tính bằng hàm Dart thuần từ `LedgerStore` duy nhất, cùng quy tắc `incomeExpenseShare`.

## Boundaries & Constraints

**Always:**
- Khoảng = khoảng đang xem của bộ chọn (`BookView.range`, mặc định Kỳ hiện tại; Tuần/Năm/Tuỳ chọn cũng áp như vậy). Thu/Chi/Còn lại = `PeriodCard` của header như các cách xem khác (đã ghi "Không gồm Chuyển khoản nội bộ" và "Không gồm Quỹ riêng của người khác", luôn hiện).
- Chi theo Tài khoản tiền: hàm thuần trong `domain/reports/`, đọc `LedgerSnapshot`, lọc theo `occurredOn` trong khoảng, mỗi Giao dịch góp đúng `incomeExpenseShare(...).expense` (đã qua `ledgerVisibility`, Tiền chính theo `fxToMain`, thiếu tỷ giá thì bỏ — như tổng Chi) vào Tài khoản tiền **của chính Giao dịch** (`Expense.account`; phí chuyển khoản là Chi của Tài khoản tiền nguồn; thẻ ghi nợ có liên kết vẫn là dòng của thẻ). Chuyển khoản không vào dòng nào. Vì vậy tổng các dòng == `BookView.expense`.
- Có dòng cho mọi Tài khoản tiền có ít nhất một khoản Chi được tính trong khoảng (kể cả khi tổng = 0 hoặc âm), kể cả Tài khoản tiền đang ẩn. Thứ tự: theo `liveAccountsInOrder` (nhóm rồi thứ tự trong nhóm, như S24); Tài khoản tiền snapshot không có ("Tài khoản tiền không còn") rồi `PrivateFundOf` ("Quỹ riêng của Thành viên khác") ở cuối, theo ID. Tên qua `BookLabels.accountName`.
- Khối (key `book-summary-accounts`): nền `surfaceContainerLowest`, radius `md`; heading "Chi theo Tài khoản tiền" (`Semantics(header: true)`); mỗi dòng (key `book-summary-account-<accountId>` hoặc `book-summary-account-pf-<membershipId>`) tên `labelLg` bên trái, số `labelLg` tabular-nums bên phải = `formatSignedMoney(Money(expense), AmountTone.expense)` màu `moneyColor`; dòng cuối "Tổng Chi" (key `book-summary-expense-total`) = `BookView.expense`, cùng định dạng, ngăn với các dòng bằng `Divider`. Khoảng có Giao dịch nhưng không có khoản Chi nào → thay các dòng và dòng tổng bằng câu "Không có khoản Chi trong khoảng này" (key `book-summary-no-expense`).
- Mỗi dòng là một mục đọc (`MergeSemantics`/`Semantics` container + `excludeSemantics`), không bấm được: "Tiền mặt: Chi 392.000 đồng", "Tổng Chi: 392.000 đồng" (số âm "âm …", `spokenMoney`); en "Cash: Expense 392,000 dong", "Total expense: …".
- Cỡ chữ (`textScaler.scale(10)/10`) > `periodRowStackedTextScale` (1.3): tên và số xếp dọc, không co chữ; không tràn ở 360 px, 200%. Tên dài xuống dòng, không cắt.
- Khoảng không có Giao dịch nào → `emptyRange()` (thẻ tổng 0 + `BookEmptyPeriod`) như các cách xem khác. Expanded (S14) vẫn là bảng, không switcher.
- Bỏ placeholder "Cách xem này sắp có" và hai khoá ARB `bookViewComingSoonTitle/Body` (không còn cách xem nào dùng). Chuỗi mới chỉ qua ARB `vi`/`en`, mỗi khoá có `@key` mô tả + placeholder. `domain/` thuần Dart.

**Never:**
- Không khối Ngân sách (Epic 10), không dòng Carry-over (Epic 8), không Chuyển khoản tính như Chi (Epic 7), không chạm dòng để mở gì.
- Không query Firestore riêng, không `limit`, không lưu tổng nào, không đổi Rules/Functions/Home/bảng S14.
- Không thêm golden mới.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Kỳ có Chi ở nhiều Tài khoản tiền | Chi 300.000 Tiền mặt, Chi 92.000 Techcombank, Chuyển khoản Techcombank→Tiền mặt phí 10.000, Thu 5.000.000 | Dòng Tiền mặt −300.000, Techcombank −102.000 (gồm phí), theo thứ tự S24; Tổng Chi −402.000 = Chi của thẻ tổng; Chuyển khoản không có dòng | — |
| Hoàn tiền lớn hơn | Tài khoản tiền A: Chi 100.000 và Chi −150.000 | Dòng A hiện +50.000 (như thẻ tổng); tổng vẫn khớp | — |
| Ngoại tệ | Chi 10 USD `fxToMain` 25000 ở Ví USD; Chi USD không có tỷ giá hợp lệ | Ví USD −250.000 ₫; khoản thiếu tỷ giá không vào dòng nào cũng như tổng | — |
| Ẩn / xoá | Chi ở Tài khoản tiền ẩn; Chi ở Tài khoản tiền đã xoá | Có dòng Tài khoản tiền ẩn; Tài khoản tiền đã xoá không có dòng, không vào tổng | — |
| Chỉ có Thu | Khoảng chỉ có Thu | Thẻ tổng có Thu; khối hiện "Không có khoản Chi trong khoảng này", không dòng tổng | — |
| Khoảng trống | Kỳ không Giao dịch | Thẻ tổng 0 + "Kỳ này chưa có Giao dịch" | — |
| Chữ 200% | 360 px | Tên và số xếp dọc, không tràn | — |

</intent-contract>

## Code Map

- `lib/presentation/book/book_screen.dart:194-201` -- nhánh `BookViewMode.summary` đang là placeholder; `emptyRange()`, `header`, `scrollPadding`, `withHeader` dùng lại; doc lớp `BookBody` (dòng "Tổng kết: …sắp có") cần sửa.
- `lib/domain/reports/income_expense_totals.dart:46` -- `incomeExpenseShare` là quy tắc duy nhất cho Chi của một Giao dịch; `lib/domain/reports/book_days.dart` -- mẫu hàm thuần lọc theo `occurredOn`.
- `lib/domain/accounts/account_layout.dart:150` -- `liveAccountsInOrder(snapshot)` (thứ tự S24, gồm Tài khoản tiền ẩn, bỏ đã xoá).
- `lib/domain/transactions/account_ref.dart` -- `AccountRef` = `Owned(accountId)` | `PrivateFundOf(membershipId)`; `Expense.account`.
- `lib/domain/ledger/ledger_rules.dart:17,143` -- `LedgerSnapshot` (`account(id)`, `transactions`), `ledgerVisibility`.
- `lib/presentation/book/book_providers.dart:476-529` -- `bookViewProvider` (`range`, `currency`, `loaded`), `bookSnapshotProvider`; nơi thêm provider `@riverpod` mới (cần `build_runner`). `BookView.expense` = tổng Chi.
- `lib/presentation/book/book_labels.dart:60` -- `BookLabels.accountName(AccountRef)` (tên, "Tài khoản tiền không còn", "Quỹ riêng của Thành viên khác"); tạo với `memberNames: null` là đủ cho tên Tài khoản tiền.
- `lib/presentation/book/book_period_rows.dart` -- mẫu widget: `periodRowStackedTextScale`, cách đo cỡ chữ, `Semantics` một mục, `formatSignedMoney`/`moneyColor`, `KeyedSubtree(ValueKey(view.range))`.
- `lib/presentation/common/money_text.dart:48,64` -- `formatSignedMoney`, `moneyColor`; `money_speech.dart:11` -- `spokenMoney`.
- `lib/presentation/theme/design_tokens.dart` (`AppSpacing`, `AppRadius.md`), `app_typography.dart` (`labelLg`, `labelMd`, `bodyMd`), `context.appColors`.
- `lib/presentation/home/period_card.dart` -- `summary-card` đã có `homePeriodScopeTransfers`, `homePeriodScopePrivateFunds`; không sửa.
- `lib/l10n/app_vi.arb:3508-3516`, `app_en.arb:663-664` -- `bookViewComingSoon*` cần xoá; khoá mới thêm cuối file.
- `test/support/book_harness.dart` -- `pumpBook`, `TestLedger`, `bookLedger(transactions, extraAccounts)`, `bookAccounts`, `bookExpenseAt`, `bookToday` = 24/11/2026; `test/support/long_text_localizations.dart` -- thêm chuỗi dài nếu file liệt kê khoá.
- `test/presentation/book/book_calendar_test.dart:380-403` -- test "Tổng kết: … sắp có": đổi thành kiểm Tổng kết có `book-summary-accounts`. `test/presentation/book/book_period_rows_test.dart:202` -- kiểm `bookViewComingSoonTitle` (bỏ dòng đó).
- `test/presentation/layout_stress_test.dart:827-870` -- vòng qua `summary`; thêm kiểm `book-summary-accounts` không tràn.
- `integration_test/app_test.dart:925-928,4614-4720` -- `_bookWeeksAndMonths` (mẫu bước); bước mới đặt ngay sau, ảnh `30e-book-summary`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/reports/account_expenses.dart` (mới) -- `AccountExpense(AccountRef account, int expense)` (`==`/`hashCode`, `toString` không có số tiền) và `List<AccountExpense> expenseByAccount(LedgerSnapshot, {from, to, mainCurrency})` theo quy tắc và thứ tự ở Always -- chi theo Tài khoản tiền thuần.
- `lib/presentation/book/book_providers.dart` -- `@riverpod List<AccountExpense> bookAccountExpenses(Ref)`: từ `bookViewProvider` (range, currency; rỗng khi `null`/chưa loaded) và `bookSnapshotProvider` -- dữ liệu cho widget, không query riêng.
- `lib/presentation/book/book_summary.dart` (mới) -- `BookSummary(view, header, padding)`: header rồi khối "Chi theo Tài khoản tiền" (dòng, "Tổng Chi", hoặc câu không có Chi), nhãn đọc, xếp dọc ở > 1.3 -- UX-DR359.
- `lib/presentation/book/book_screen.dart` -- `summary` → `emptyRange()` khi `view.days` rỗng, ngược lại `BookSummary`; bỏ placeholder; sửa doc -- ráp màn.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- xoá `bookViewComingSoonTitle/Body`; thêm `bookSummaryAccountsHeading` ("Chi theo Tài khoản tiền"/"Expense by account"), `bookSummaryExpenseTotal` ("Tổng Chi"/"Total expense"), `bookSummaryNoExpense`, `bookSummaryAccountSpoken` ("{account}: Chi {amount}"/"{account}: Expense {amount}"), `bookSummaryTotalSpoken` ("Tổng Chi: {amount}"/"Total expense: {amount}").
- `test/domain/reports/account_expenses_test.dart` (mới) -- mọi dòng Matrix ở mức domain (phí vào nguồn, Chuyển khoản không vào, hoàn tiền âm, ngoại tệ có/không tỷ giá, ẩn/xoá, thứ tự theo nhóm, thẻ ghi nợ liên kết là dòng của thẻ, ngoài khoảng bỏ) và tổng các dòng == `incomeExpenseTotals(...).expense`.
- `test/presentation/book/book_summary_test.dart` (mới) -- Tổng kết trên compact: dòng + số + thứ tự, Tổng Chi == Chi của `PeriodCard`, hai dòng phạm vi hiện, chỉ có Thu, khoảng trống, nhãn đọc vi/en (kể cả âm), 150%/200% ở 360 px xếp dọc không tràn, đổi khoảng bằng `‹` cập nhật dòng.
- `test/presentation/book/book_calendar_test.dart`, `book_period_rows_test.dart`, `test/presentation/layout_stress_test.dart` (và `long_text_localizations.dart` nếu cần) -- bỏ kỳ vọng placeholder; stress kiểm khối Tổng kết.
- `integration_test/app_test.dart` -- bước `_bookSummary` sau `_bookWeeksAndMonths`: mở Sổ → Tổng kết → mỗi dòng của `expenseByAccount` trên Kỳ hiện tại khớp số đúng cả chuỗi, "Tổng Chi" khớp Chi của thẻ tổng, hai dòng phạm vi hiện → ảnh `30e-book-summary` → reset `bookSelectionProvider` → về hub.

**Acceptance Criteria:**
- Given Sổ › Tổng kết cho một Kỳ có Giao dịch, when mở, then thấy Thu, Chi, Còn lại của Kỳ và khối "Chi theo Tài khoản tiền" với một dòng mỗi Tài khoản tiền có Chi; tổng các dòng ("Tổng Chi") bằng Chi của thẻ tổng, kể cả phí chuyển khoản.
- Given mọi thẻ tổng của Sổ (mọi cách xem), Home và Tổng kết, when hiển thị, then ghi "Không gồm Chuyển khoản nội bộ" và "Không gồm Quỹ riêng của người khác" (kể cả khi Hộ chưa có Quỹ riêng), mọi tổng bằng Tiền chính.
- Given trình đọc màn hình hoặc cỡ chữ 200% ở 360 px, when xem Tổng kết, then mỗi dòng đọc thành một mục "Tên: Chi …" và không tràn.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 20 findings — high 0, medium 0, low 14, false 6, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) Nhiều Tài khoản tiền không còn / Quỹ riêng của nhiều Thành viên khác cho các dòng cùng tên — Có thật nhưng hiếm (Chi trên Tài khoản tiền snapshot không có, hay Chi gắn `PrivateFundOf` trong vùng chung); cùng nhãn như dòng Giao dịch ở Sổ (`BookLabels`); sửa cần tra tên Thành viên/gộp dòng.
  - `[low]` `[reject]` (blind) Dòng "Quỹ riêng của Thành viên khác" cạnh chú thích "Không gồm Quỹ riêng của người khác" — Chú thích nói về Thu/Chi trong Quỹ riêng của người khác (không có trong snapshot); khoản Chi gắn `PrivateFundOf` nếu có là dữ liệu vùng chung, Sổ › Ngày cũng hiện với cùng nhãn; hiếm.
  - `[low]` `[patch]` (blind) Doc nói thứ tự "như S24" nhưng S24 dồn Tài khoản tiền ẩn xuống cuối — Sửa doc `expenseByAccount` và `BookSummary`: theo nhóm, rồi thứ tự trong nhóm, Tài khoản tiền ẩn ở chỗ của nó trong nhóm (đúng code và spec).
  - `[false]` `[reject]` (blind) "Tổng Chi" và các dòng từ hai phép tính có thể lệch — Cả hai cùng `incomeExpenseShare` trên cùng khoảng và cùng snapshot; test domain `_expectAddsUp` kiểm tổng dòng == `incomeExpenseTotals`; lệch chỉ là giả định về story sau.
  - `[low]` `[reject]` (blind) Chi ngoại tệ thiếu tỷ giá: không vào dòng nào, có thể hiện "Không có khoản Chi" dù Sổ › Ngày có dòng — Đúng quy tắc tổng (thẻ tổng cũng bỏ); hiếm vì form ghi bắt buộc tỷ giá; thêm chú thích là nhánh mới.
  - `[low]` `[reject]` (blind) Chưa có widget test Tổng kết trên khoảng Tuần/Năm/Tuỳ chọn — Provider chỉ chuyển `view.range` cho hàm domain đã test với mọi khoảng; đường bộ chọn đã test ở 4.2/4.3.
  - `[low]` `[reject]` (blind) E2e không kiểm tên Tài khoản tiền và cố định 'VND' — Hộ e2e có Tiền chính VND (như bước 4.3); tên đã kiểm ở widget test.
  - `[false]` `[reject]` (blind) Số dài tràn ở bố cục ngang 130% — Tên `Expanded` co lại, số ~18 ký tự ở 130% rộng ~180 px < 328 px khả dụng ở 360 px; stress test 360 px không có exception.
  - `[false]` `[reject]` (blind) Stress test có thể cuộn nhầm Scrollable — Test chạy xanh và tìm thấy `book-summary-accounts` cùng dòng Ví sau khi cuộn; cùng mẫu với nhánh Tuần/Tháng.
  - `[low]` `[reject]` (blind) Trình đọc nói "Chi âm 8.000" trong khi màn hình hiện "+8.000" — Spec quy định số âm đọc "âm …" (`spokenMoney`), giống `period-row` 4.3; sửa là sửa spec.
  - `[low]` `[patch]` (blind) Tên Tài khoản tiền tính hai lần mỗi dòng — Tính một lần mỗi dòng, dùng cho tên và nhãn đọc.
  - `[low]` `[reject]` (edge) Nhiều Quỹ riêng của Thành viên khác cùng nhãn — Như dòng blind đầu tiên.
  - `[low]` `[reject]` (edge) Nhiều Tài khoản tiền không còn cùng nhãn — Như dòng blind đầu tiên.
  - `[low]` `[patch]` (edge) Thứ tự "như S24" với Tài khoản tiền ẩn — Cùng bản sửa doc ở trên.
  - `[low]` `[patch]` (verification-gap) Chưa có test các dòng theo kịp khi sổ đổi lúc đang mở Tổng kết (cùng khoảng) — Test mới: `ledger.emit` thêm Chi 50.000 ở MoMo hôm nay → dòng MoMo −50.000 ₫, "Tổng Chi" −445.300 ₫ = Chi của `PeriodCard`.
  - `[false]` `[reject]` (intent) Tổng kết theo khoảng đang chọn (A2) thay vì luôn một Kỳ (A1) — Mặc định là Kỳ nên đúng AC "mở cho một Kỳ"; A2 chỉ là cùng quy tắc bộ chọn chung của 4.2/4.3.
  - `[low]` `[reject]` (intent) "Tổng các dòng = tổng Chi" chỉ kiểm độc lập ở domain; e2e dùng cùng hàm làm oracle — Widget test có số cố định độc lập (3.300 + 392.000 = 395.300); e2e kiểm số trên màn khớp từng dòng và tổng khớp thẻ.
  - `[false]` `[reject]` (intent) AC2 chỉ kiểm ở Tổng kết, chưa ở Sổ/Home — `PeriodCard` dùng chung luôn hiện hai dòng phạm vi (period_card.dart:151-152), đã có test từ Story 3.x/4.2; Tổng kết dùng chính thẻ đó.
  - `[low]` `[reject]` (intent) Dòng Quỹ riêng của người khác có thể có trong khối — Như dòng blind thứ hai.
  - `[false]` `[reject]` (intent) Expanded không vào được Tổng kết — S14 là bảng không có switcher từ 4.2 (spec 4.2–4.4); không do story này gây ra.

## Design Notes

Money Manager (tab Summary) có thẻ tổng rồi thẻ "Accounts" liệt kê chi theo từng tài khoản, rồi Budget. PRD không nói thứ tự dòng nên theo thứ tự Tài khoản tiền của S24 (quen mắt, ổn định giữa các Kỳ), không xếp theo số tiền. Dòng theo Tài khoản tiền của chính Giao dịch (không gộp thẻ ghi nợ vào tài khoản liên kết như `balanceContribution`) vì AC nói "mỗi khoản Chi thuộc đúng một Tài khoản tiền" — đó là nơi người dùng đã ghi. Thêm dòng "Tổng Chi" để AC "tổng các dòng bằng tổng Chi" thấy được trên màn.

```dart
for (final t in snapshot.transactions) {
  if (t is! Expense || !inRange(t.occurredOn)) continue;
  final share = incomeExpenseShare(t, snapshot, mainCurrency);
  if (share == null) continue;
  byAccount.update(t.account, (v) => v + share.expense, ifAbsent: () => share.expense);
}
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

**Tóm tắt:** Sổ › Tổng kết thay "Cách xem này sắp có" bằng màn tóm tắt khoảng đang xem (mặc định Kỳ hiện tại): header chung với `summary-card` Thu / Chi / Còn lại và hai dòng phạm vi ("Không gồm Chuyển khoản nội bộ", "Không gồm Quỹ riêng của người khác", luôn hiện), rồi khối "Chi theo Tài khoản tiền": mỗi Tài khoản tiền có khoản Chi được tính trong khoảng là một dòng (phí chuyển khoản vào Tài khoản tiền nguồn, thẻ ghi nợ là dòng riêng, Tài khoản tiền ẩn có dòng, đã xoá không), theo thứ tự nhóm rồi thứ tự trong nhóm, và dòng "Tổng Chi" bằng Chi của thẻ tổng. Khoảng chỉ có Thu: "Không có khoản Chi trong khoảng này"; khoảng trống: empty-state như các cách xem khác. Mỗi dòng là một mục đọc ("Tiền mặt: Chi 392.000 đồng"), cỡ chữ > 130% xếp dọc. Tính bằng hàm thuần từ `LedgerStore` duy nhất; không đổi Rules/Functions/Home/S14. Bỏ placeholder và hai khoá `bookViewComingSoon*`.

**Tệp đã đổi:**
- `lib/domain/reports/account_expenses.dart` (mới) — `AccountExpense`, `expenseByAccount`.
- `lib/presentation/book/book_providers.dart` — `bookAccountExpensesProvider`.
- `lib/presentation/book/book_summary.dart` (mới) — `BookSummary`, dòng `_SummaryLine`, `bookSummaryAccountKey`.
- `lib/presentation/book/book_screen.dart` — Tổng kết dùng `BookSummary` hoặc empty-state; bỏ placeholder.
- `lib/l10n/app_vi.arb`, `app_en.arb` — xoá `bookViewComingSoonTitle/Body`; thêm `bookSummaryAccountsHeading`, `bookSummaryExpenseTotal`, `bookSummaryNoExpense`, `bookSummaryAccountSpoken`, `bookSummaryTotalSpoken`.
- `test/domain/reports/account_expenses_test.dart` (mới), `test/presentation/book/book_summary_test.dart` (mới) — mọi dòng Matrix, nhãn đọc vi/en, cỡ chữ 130/150/200% ở 360 px, ‹, sổ đổi khi đang mở.
- `test/presentation/book/book_calendar_test.dart`, `book_period_rows_test.dart`, `test/presentation/layout_stress_test.dart`, `test/support/long_text_localizations.dart` — bỏ kỳ vọng placeholder; stress kiểm khối Tổng kết.
- `integration_test/app_test.dart` — bước `_bookSummary`, ảnh `30e-book-summary`.

**Review:** 20 phát hiện — 0 high, 0 medium, 14 low, 6 false. Patch (3 nhóm low): doc thứ tự Tài khoản tiền ẩn (không còn nói "như S24"), tên Tài khoản tiền tính một lần mỗi dòng, test mới cho sổ đổi khi đang mở Tổng kết. Không defer. Bị loại (lý do ở Review Triage Log): nhãn trùng cho nhiều Tài khoản tiền không còn / Quỹ riêng của người khác, dòng Quỹ riêng cạnh chú thích phạm vi, Chi thiếu tỷ giá, thiếu widget test cho khoảng khác Kỳ, e2e cố định VND/không kiểm tên, nhãn đọc "âm" theo spec, e2e dùng cùng hàm làm oracle — low; hai phép tính tổng, tràn số dài, stress test cuộn nhầm, A2 thay vì A1, AC2 chỉ kiểm ở Tổng kết, expanded không có Tổng kết — false.

**Follow-up review:** `false` — lượt đầu, patch 0 high, 0 medium, 3 nhóm low.

**Kiểm chứng (sau patch review):**
- `dart run build_runner build` (subagent) — OK; `dart format --set-exit-if-changed` (theo lô 80 tệp) — không đổi; `flutter analyze` — không lỗi; `dart run tool/check_imports.dart` — OK.
- `flutter test` — 3146 pass, 1 skip có sẵn. Không golden nào đổi.
- `npm --prefix functions test` — 313/313; `npm --prefix test/rules test` — 323/323 (lượt đầu mỗi lần Emulator dùng chung trả 500 khi xoá dữ liệu, 315 test bị huỷ; chạy lại khi Emulator rảnh thì xanh hết).
- `flutter test integration_test --flavor dev -d emulator-5554` — 59/59 trước và sau patch review (gồm bước `_bookSummary`).

**Rủi ro còn lại:**
- Nhiều Tài khoản tiền không còn hoặc Quỹ riêng của nhiều Thành viên khác hiện thành các dòng cùng tên (hiếm).
- Chi ngoại tệ thiếu tỷ giá không vào khối (đúng quy tắc tổng) nhưng không có chú thích.
- Firestore Emulator dùng chung lúc tải nặng trả 500 khi xoá dữ liệu; không phải lỗi code.
