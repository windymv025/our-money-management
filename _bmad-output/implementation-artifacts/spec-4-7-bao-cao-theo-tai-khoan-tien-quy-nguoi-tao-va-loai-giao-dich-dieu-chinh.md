---
title: 'Story 4.7: Báo cáo theo Tài khoản tiền, Quỹ, Người tạo và loại Giao dịch điều chỉnh'
type: 'feature'
created: '2026-12-04'
baseline_revision: '46d2bb66fb264ccbf96eccd118b07410548b888c'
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

**Problem:** Ở Báo cáo (S16) chỉ tab Danh mục dùng được; ba tab Tài khoản tiền · Quỹ · Người tạo còn mờ, và không có cách loại Giao dịch điều chỉnh số dư khỏi Thu/Chi, nên Chủ hộ không biết mỗi tài khoản, mỗi Quỹ, mỗi người đã chi bao nhiêu mà không bị số điều chỉnh làm lệch (FR-24, FR-13, FR-6, FR-8, UX-DR155, UX-DR212, UX-DR376).

**Approach:** Bật ba tab: Tài khoản tiền và Người tạo dùng lại khung của Danh mục (Chi · Thu, chart-frame thanh xếp chồng + "Xem dạng bảng", danh sách một cấp có %); Quỹ là danh sách Quỹ với bốn ô Thu · Chi · Nạp vào · Rút ra. Thêm công tắc "Loại Giao dịch điều chỉnh khỏi Thu/Chi" ngay dưới thẻ tóm tắt, theo phiên, áp cho thẻ và mọi breakdown. Mọi số là hàm Dart thuần trên `LedgerSnapshot`.

## Boundaries & Constraints

**Always:**
- Quy tắc số như 4.6: Thu/Chi của mỗi Giao dịch là đúng `incomeExpenseShare` (hiện theo `ledgerVisibility`, Chuyển khoản không tính, phí là Chi của Nguồn, số âm trừ thẳng, tắt "Tính vào tổng" vẫn tính, Tiền chính theo tỷ giá đã lưu, không tỷ giá hợp lệ thì bỏ). Gom theo `occurredOn`.
- Công tắc điều chỉnh: `incomeExpenseShare`/`incomeExpenseTotals`/`categoryBreakdown` nhận `excludeAdjustments` (mặc định `false`); khi `true`, Giao dịch `origin == TransactionOrigin.adjustment` góp `null`. Báo cáo truyền lựa chọn của phiên; Sổ, Home và mọi nơi khác không truyền nên không đổi. Không ghi gì vào Giao dịch hay máy/server.
- Tab Tài khoản tiền (Chi hoặc Thu theo bộ chuyển chung): mỗi Thu/Chi góp vào đúng `account` của nó (Income/Expense luôn `Owned`), nên tổng dòng = Thu/Chi của thẻ. Dòng có mặt khi ít nhất một Giao dịch của nó được tính, kể cả tổng ≤ 0. Tên: `Account.name` (ẩn/lưu trữ vẫn hiện); ID không có trong snapshot: "Tài khoản tiền không còn" (`bookMissingAccount`).
- Tab Người tạo: gom theo `createdBy`; tổng dòng = Thu/Chi của thẻ. Tên qua `BookLabels.memberName` (`memberNamesProvider`): người đã rời giữ tên, tài liệu không tên "Thành viên chưa đặt tên", uid không có tài liệu "Thành viên cũ"; mỗi uid một dòng. Khi tên Thành viên chưa tải: `BookSkeleton` thay biểu đồ + danh sách của tab này.
- Thứ tự dòng (Tài khoản tiền, Người tạo): số tiền giảm dần; bằng nhau thì Tài khoản tiền theo thứ tự màu bên dưới, Người tạo theo uid. `%` và "lớn nhất" như 4.6 (`wholePercents`, chỉ dòng > 0).
- Màu (không theo thứ hạng, ổn định giữa các khoảng): Tài khoản tiền theo thứ tự `liveAccountsInOrder`, rồi tài khoản đã xoá theo `compareAccounts`, rồi ID lạ theo ID; Người tạo theo uid tăng dần của mọi Thu/Chi trong snapshot, rồi ID lạ. Vị trí i: i < 8 → `chart-(i+1)` đặc; i ≥ 8 → `chart-((i−8) mod 8 + 1)` có vân (không có luật "Khác").
- Tab Quỹ: dòng cho mỗi tài khoản còn sống `type == AccountType.fund` mà snapshot có (Quỹ chung, Quỹ riêng của chính người xem; Quỹ đã lưu trữ/ẩn vẫn có) khi ít nhất một Giao dịch trong khoảng góp vào một trong bốn ô (kể cả khi tổng bằng 0); theo `liveAccountsInOrder`. Ô: Thu, Chi = `incomeExpenseShare` (theo công tắc) của Thu/Chi trên Quỹ; Nạp vào = Chuyển khoản hiện (`ledgerVisibility`) có `to` là Quỹ, số `toAmount ?? amount` quy về Tiền chính theo `toFxToMain ?? fxToMain` (cùng tiền chính thì giữ nguyên); Rút ra = Chuyển khoản hiện có `from` là Quỹ, số `amount` theo `fxToMain`. Không tỷ giá hợp lệ → bỏ. Chuyển khoản giữa hai Quỹ là Rút ra của Nguồn và Nạp vào của Đích. Quy đổi chỉ qua `convertMoney`. Không có Quỹ đã xoá, không có dòng Quỹ riêng của người khác.
- Giao diện: `segmented-tabs` cả bốn đoạn chọn được; bộ chuyển Chi · Thu hiện ở Danh mục, Tài khoản tiền, Người tạo (một lựa chọn chung), ẩn ở Quỹ. Heading "Chi tiết theo <tab>". Tab Tài khoản tiền/Người tạo: heading "Biểu đồ" + chart-frame tiêu đề "Chi theo Tài khoản tiền"/"Thu theo Người tạo"…, dòng "Chi lớn nhất: Ví 392.000 ₫, 99%", bảng cột "<tab> · Số tiền · Tỷ lệ"; chạm đoạn thanh cuộn tới dòng. Dòng: dấu màu · tên · số có dấu theo loại · %; cao ≥ 64; một mục đọc "Ví, Chi 392.000 đồng, 99%"; không phải nút. Tab Quỹ: không có biểu đồ (heading "Biểu đồ" ẩn); mỗi dòng: tên, rồi bốn ô nhãn trên số — Thu (`AmountTone.income`), Chi (`expense`), Nạp vào, Rút ra (không dấu, màu trung tính); rộng ≥ 560 một hàng bốn ô, hẹp hơn hai hàng hai ô, chữ trên `periodRowStackedTextScale` mỗi ô một dòng; một mục đọc "Quỹ nhà: Thu 0 đồng, Chi 200.000 đồng, Nạp vào 1.000.000 đồng, Rút ra 300.000 đồng". Trống: Tài khoản tiền/Người tạo dùng chữ trống của 4.6 (`bookSummaryNoExpense`/`reportsNoIncome`); Quỹ "Không có Giao dịch của Quỹ trong khoảng này".
- Công tắc: hàng nền `surfaceContainerLowest`, bo `AppRadius.md`, cao ≥ 64, nhãn "Loại Giao dịch điều chỉnh khỏi Thu/Chi" + `Switch` (`SwitchListTile`, đọc bật/tắt), ngay dưới thẻ, trước empty-state và tabs, luôn hiện khi đã tải; mặc định tắt; giữ trong phiên cùng `ReportsSelection` (keepAlive), về tắt khi đổi Hộ. Bật: thẻ thêm dòng chú thích thứ ba "Đã loại Giao dịch điều chỉnh" sau hai dòng phạm vi; thẻ, Danh mục, Tài khoản tiền, Người tạo, Thu/Chi của Quỹ bỏ điều chỉnh. Không hộp thoại xác nhận.
- "Có dữ liệu" (`hasData`): có Thu/Chi được tính (theo công tắc) hoặc có dòng Quỹ. Không có → thẻ 0 + empty-state của 4.6 (công tắc vẫn hiện).
- Mọi vai trò xem như nhau. Chuỗi mới chỉ qua ARB `vi`/`en` có `@key`; `domain/` thuần Dart; `toString` kiểu mới không có số tiền hay tên.

**Never:**
- Không query Firestore, không `limit`, không lưu tổng; không đổi Rules, Functions, Sổ, Home (ngoài tham số mới tuỳ chọn của `PeriodCard`).
- Không làm Chuyển khoản tính như Chi (Epic 7), Xu hướng/Ngân sách và phạm vi công tắc cho chúng (Epic 10), "Xem xu hướng", Xuất; không biểu đồ cho tab Quỹ; không thêm package hay golden mới.

## I/O & Edge-Case Matrix

Ngày mẫu `bookLedger()` (Kỳ 05/11–04/12/2026): Chi 392.000 Đi chợ trên Ví bởi Lan; Thu 5.000.000 Lương trên Techcombank bởi Minh; Chuyển khoản 2.000.000 Techcombank → MoMo + phí 3.300 (Techcombank, Minh).

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tài khoản tiền, Chi | Ngày mẫu | Ví 392.000 (99%), Techcombank 3.300 (1%); tổng 395.300 = Chi thẻ; MoMo không có dòng | — |
| Tài khoản tiền, Thu | Chuyển sang Thu | Techcombank 5.000.000, 100% | — |
| Tài khoản tiền lạ / đã xoá / tắt tính tổng | Chi trên ID lạ; trên tài khoản đã xoá; trên tài khoản tắt "Tính vào tổng" | "Tài khoản tiền không còn" có dòng; đã xoá không có; tắt tính tổng vẫn có | — |
| Người tạo | Ngày mẫu, Chi | Lan 392.000 (99%), Minh 3.300 (1%); Thu: Minh 5.000.000 | — |
| Người đã rời / không còn / không tên | Chi bởi `uid-left`, `uid-gone`, `uid-viewer` | "Hùng", "Thành viên cũ", "Thành viên chưa đặt tên" | Tên chưa tải → skeleton |
| Quỹ | Quỹ nhà (fund); CK 1.000.000 Techcombank → Quỹ nhà; Chi 200.000 từ Quỹ nhà; CK 300.000 Quỹ nhà → MoMo | Một dòng Quỹ nhà: Thu 0, Chi 200.000, Nạp vào 1.000.000, Rút ra 300.000; không dòng nào khác | — |
| Quỹ ngoại tệ | Quỹ USD: CK 250.000 ₫ → 10 USD (`toFxToMain` 25000); CK 4 USD ra (`fxToMain` 25000); CK USD không tỷ giá | Nạp vào 250.000, Rút ra 100.000; cái không tỷ giá bị bỏ | — |
| Chỉ nạp Quỹ | Khoảng chỉ có CK vào Quỹ | Có tabs; Danh mục "Không có khoản Chi…"; Quỹ có dòng Nạp vào | — |
| Chỉ CK giữa tài khoản thường | Như 4.6 | Thẻ 0 + "Không có Giao dịch trong khoảng này" | — |
| Loại điều chỉnh | Thêm Thu 50.000 `origin=adjustment` trên Ví bởi Minh; bật công tắc | Thẻ Thu 5.000.000 (tắt: 5.050.000); dòng Ví Thu biến mất; chú thích "Đã loại Giao dịch điều chỉnh"; Sổ/Home vẫn 5.050.000 | Tắt lại → như cũ |
| Giữ trong phiên | Bật công tắc, chọn tab Quỹ, sang Home rồi về | Vẫn bật, vẫn Quỹ | Đổi Hộ → tắt, Danh mục |

</intent-contract>

## Code Map

- `lib/domain/reports/income_expense_totals.dart:14,46` -- `incomeExpenseTotals`, `incomeExpenseShare`, `_inMain`; thêm `excludeAdjustments`.
- `lib/domain/reports/category_breakdown.dart` -- `ChartSlot`, `CategoryShare`, `CategoryBreakdown` (`largest`), `categoryBreakdown`, `categoryChartSlots`, `wholePercents`, `_sameList`; thêm `excludeAdjustments` và giao diện chung cho chart (`ChartShare` id/amount/percent/slot, `ChartBreakdown` kind/rows/total/largest) mà `CategoryShare`/`CategoryBreakdown` cài.
- `lib/domain/reports/account_expenses.dart` -- mẫu gom theo tài khoản (`expenseByAccount`, thứ tự `liveAccountsInOrder` + ID lạ).
- `lib/domain/reports/account_detail.dart:40-95` -- mẫu Chuyển khoản vào/ra (`accountFlowOf`, `toAmount ?? amount`); tab Quỹ cần Tiền chính nên tự quy đổi.
- `lib/domain/money/fx.dart` -- `convertMoney(amount, rate:, toCurrency:)` trả `Result`.
- `lib/domain/accounts/account.dart:8,53` (`AccountType.fund`, `Account`), `account_layout.dart:133,150` (`compareAccounts`, `liveAccountsInOrder`), `:338` (`fundLayout`, mẫu lọc Quỹ).
- `lib/domain/transactions/transaction.dart:39,90` -- `TransactionOrigin.adjustment`, `createdBy`, Transfer `from/to/toAmount/toFxToMain`.
- `lib/domain/ledger/ledger_rules.dart:143` -- `ledgerVisibility`.
- `lib/presentation/reports/reports_providers.dart` -- `ReportsTab`, `ReportsChoice` (`_onRange`, `==`), `ReportsSelection` (`selectTab`, `selectCategoryKind`, reset theo Hộ), `ReportsView` (`hasData`, `shownBreakdown`), `reportsView` (select household, breakdown khi `loaded`).
- `lib/presentation/reports/reports_screen.dart` -- `ReportsBody` (thứ tự khối, `_Segments` có `enabled` đang khoá ba tab, `CategoryChart` + `CategoryBreakdownList`, `reportsTabLabel`), `_Heading`.
- `lib/presentation/reports/category_chart.dart` -- `CategoryChart` (tiêu đề `reportsChartTitle(kind)`, `reportsChartLargest`, `_bar`, `_ChartTable` cột `reportsTableCategory`), `ChartSlotMarker`, `chartSlotColor`, `categoryAmountTone`, `reportsTextStacked`.
- `lib/presentation/reports/category_breakdown_list.dart` -- mẫu hàng (`categoryRowMinHeight`, `_CategoryRow` semantics, `reveal` + `Scrollable.ensureVisible`).
- `lib/presentation/home/period_card.dart:36,169-170` -- `PeriodCard`, hai dòng phạm vi; thêm tham số dòng chú thích.
- `lib/presentation/book/book_labels.dart:37,104` -- `BookLabels.accountName/memberName`; `book_providers.dart:684,715` -- `bookSnapshotProvider`, `memberNamesProvider` (AsyncValue, `null` khi đang tải).
- `lib/presentation/common/money_text.dart` (`formatSignedMoney`, `formatMoney`, `moneyColor`, `AmountTone`), `money_speech.dart:30` (`amountSpokenLabel`, `spokenMoney`); `lib/presentation/book/book_period_rows.dart` (`periodRowStackedTextScale`); `lib/presentation/book/book_skeleton.dart`.
- `lib/l10n/app_vi.arb:3986-4214`, `app_en.arb` -- khoá `reports*`; dùng lại `homePeriodIncome/Expense`, `bookMissingAccount`, `bookFormerMember`, `membersUnnamed`, `bookSummaryNoExpense`, `reportsNoIncome`.
- `test/support/book_harness.dart:47-160` (ID, `bookLedger(transactions, extraAccounts)`, `TestLedger`, `pumpBook(members:)`), `fake_members_repository.dart:23` (`testMembers`: Minh, Lan, viewer không tên, Hùng đã rời), `book_harness.dart` `SilentMembersRepository`; `test/support/ledger_fixtures.dart` (`account`, `expense`, `income`, `transfer`, `vnd`, `owned`).
- `test/presentation/reports/reports_screen_test.dart:66-149` -- `_pump` và finders mẫu; test hiện có kiểm ba tab mờ ở "first open" (phải đổi).
- `test/presentation/layout_stress_test.dart`, `test/support/long_text_localizations.dart`, `test/l10n/arb_keys_test.dart` -- theo khoá mới.
- `integration_test/app_test.dart:5056-5170` -- `_reports` (oracle domain, `_tap`, `_pumpUntilFound`, ảnh `31a/31b`, reset `reportsSelectionProvider`).

## Tasks & Acceptance

**Execution:**
- `lib/domain/reports/income_expense_totals.dart` -- `excludeAdjustments` cho `incomeExpenseShare` và `incomeExpenseTotals`.
- `lib/domain/reports/category_breakdown.dart` -- `excludeAdjustments` cho `categoryBreakdown`; `ChartShare`, `ChartBreakdown`; `CategoryShare.id` (= `categoryId`); `chartSlotAt(int place)` cho vị trí không có luật "Khác".
- `lib/domain/reports/report_breakdowns.dart` (mới) -- `ReportShare` (id, amount, percent, slot), `ReportBreakdown` (kind, rows, total, largest), `accountBreakdown(snapshot, {from, to, mainCurrency, kind, excludeAdjustments})`, `creatorBreakdown(...)`, `FundFlow` (accountId, income, expense, deposit, withdrawal), `fundFlows(snapshot, {from, to, mainCurrency, excludeAdjustments})` -- theo Always; bất biến, `==`/`hashCode`.
- `lib/presentation/home/period_card.dart` -- `String? note`: dòng chú thích thứ ba (key `period-card-note`) khi khác `null`.
- `lib/presentation/reports/reports_providers.dart` -- `ReportsChoice.excludeAdjustments` + `ReportsSelection.setExcludeAdjustments(bool)`; `ReportsView` thêm `excludeAdjustments`, breakdown Tài khoản tiền/Người tạo hai loại, `funds`; `hasData` mới; `shownBreakdown` là `ChartBreakdown` theo tab + loại; `reportsView` tính tất cả với lựa chọn.
- `lib/presentation/reports/category_chart.dart` -- `CategoryChart` nhận `ChartBreakdown` + `tabLabel` (tiêu đề, cột bảng đầu) + `nameOf(id)` + `onRowTap`.
- `lib/presentation/reports/share_list.dart` (mới) -- danh sách một cấp, `reveal(id)`; keys `reports-account-<id>`, `reports-creator-<uid>`.
- `lib/presentation/reports/fund_flow_list.dart` (mới) -- danh sách Quỹ; keys `reports-fund-<id>`, ô `reports-fund-<id>-income|expense|deposit|withdrawal`, trống `reports-fund-empty`.
- `lib/presentation/reports/reports_screen.dart` -- công tắc (key `reports-adjustments`), `PeriodCard.note`, bốn tab bật, Chi · Thu ẩn ở Quỹ, nhánh theo tab, skeleton Người tạo khi tên chưa tải; cập nhật doc.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- `reportsChartTitle` thêm `{tab}`; bỏ `reportsTableCategory` (dùng tên tab); mới: nhãn công tắc, "Đã loại Giao dịch điều chỉnh", "Nạp vào", "Rút ra", câu đọc ô ("{label} {amount}") và dòng Quỹ, "Không có Giao dịch của Quỹ trong khoảng này".
- `test/domain/reports/report_breakdowns_test.dart` (mới) + `income_expense_totals`/`category_breakdown` test -- mọi dòng Matrix ở mức domain, tổng dòng == `incomeExpenseTotals` (cả hai loại, bật/tắt điều chỉnh), thứ tự hoà, màu (≥ 9 tài khoản có vân), quỹ đã xoá/không phải Quỹ không có dòng.
- `test/presentation/reports/reports_tabs_test.dart` (mới) -- ba tab theo Matrix (số, %, tên, nhãn đọc vi/en, bảng, chạm đoạn cuộn tới dòng, trống), Quỹ không Chi · Thu/biểu đồ, công tắc (chú thích, số, Sổ không đổi, giữ trong phiên, đổi Hộ về tắt), Người tạo skeleton khi tên chưa tải; sửa test "first open" của `reports_screen_test.dart`.
- `test/presentation/layout_stress_test.dart`, `test/support/long_text_localizations.dart` -- ca 200%/360 px cho Tài khoản tiền và Quỹ (có công tắc); override khoá mới.
- `integration_test/app_test.dart` -- `_reports`: sau bước bảng, tab Tài khoản tiền (Chi) mỗi dòng `accountBreakdown` đúng số, ảnh `31c-reports-account`; tab Quỹ mỗi dòng `fundFlows` đúng bốn ô (nếu có), ảnh `31d-reports-fund`; tab Người tạo có dòng của người dùng, ảnh `31e-reports-creator`; bật công tắc → thẻ = `incomeExpenseTotals(excludeAdjustments: true)` + chú thích, ảnh `31f-reports-no-adjustments`; tắt lại, reset, về hub.

**Acceptance Criteria:**
- Given tab Tài khoản tiền, when xem Chi, then mỗi khoản Chi (kể cả phí, thuộc Nguồn) nằm ở đúng một dòng tài khoản và tổng các dòng = Chi của thẻ tóm tắt.
- Given tab Quỹ, when xem, then chỉ có Quỹ, mỗi dòng có Thu, Chi, Nạp vào, Rút ra; nạp/rút không làm đổi Thu/Chi của thẻ.
- Given tab Người tạo, when xem, then Thu/Chi theo người ghi, Thành viên đã rời giữ tên.
- Given công tắc "Loại Giao dịch điều chỉnh khỏi Thu/Chi" (mặc định tắt), when bật, then thẻ và breakdown bỏ Giao dịch điều chỉnh, thẻ ghi "Đã loại Giao dịch điều chỉnh"; Sổ và Home không đổi; trạng thái giữ trong phiên.
- Given cỡ chữ 200% ở 360 px, when xem tab Tài khoản tiền và Quỹ, then không tràn, chữ và số không bị cắt.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 26 findings — high 0, medium 0, low 19, false 7, maybe-false 0
- findings:
  - `[false]` `[reject]` (blind) Nạp vào quy đổi bằng `fxToMain` khi có `toAmount` mà thiếu `toFxToMain` — `_isValidTransfer` buộc `toAmount` và `toFxToMain` cùng có hoặc cùng không, nên không có Chuyển khoản hợp lệ nào rơi vào nhánh đó.
  - `[low]` `[reject]` (blind) Tab Người tạo kẹt skeleton nếu stream tên Thành viên lỗi — Hiếm (lỗi quyền đọc `members`, khi đó Hộ cũng đổi); sửa là thêm nhánh lỗi mới.
  - `[low]` `[reject]` (blind) E2e công tắc không khẳng định số khác khi bật — Widget test có số cố định kiểm 5.050.000 → 5.000.000; thêm khẳng định phụ thuộc dữ liệu e2e.
  - `[low]` `[reject]` (blind) Bước e2e Quỹ/Người tạo có điều kiện, chỉ kiểm số — Theo mẫu `_reports` của 4.6; widget test kiểm tên, %, nhãn đọc với dữ liệu cố định.
  - `[low]` `[reject]` (blind) `reportsView` tính cả bảy breakdown mỗi lần dựng — Hàm thuần trong bộ nhớ, như 4.6; tách theo tab là thêm cấu trúc.
  - `[low]` `[reject]` (blind) `_inMain` lặp ở `report_breakdowns.dart` — Cả hai chỉ gọi `convertMoney`; gộp là thêm API công khai.
  - `[low]` `[reject]` (blind) So sánh danh sách chép ba nơi — Thẩm mỹ.
  - `[low]` `[reject]` (blind) Tiêu đề tiếng Anh "Expense by Category" viết hoa — Thẩm mỹ; sửa cần select theo tab trong ARB.
  - `[false]` `[reject]` (blind) Dòng `pf:<membershipId>` mang nhãn "Tài khoản tiền không còn" — `validateTransaction` buộc Thu/Chi có tài khoản `Owned`; không có dữ liệu hợp lệ nào tạo dòng này.
  - `[low]` `[reject]` (blind) Màu đổi khi thêm/xoá/sắp xếp tài khoản hoặc thêm Thành viên — Đúng quy tắc màu trong `<intent-contract>` (như 4.6); sửa là sửa spec.
  - `[low]` `[reject]` (blind) "Xem dạng bảng" giữ khi đổi tab; hai tab dùng chung `GlobalKey` danh sách — Giữ lựa chọn của người dùng (như khi đổi khoảng ở 4.6); `reveal` dùng breakdown hiện tại, `_rowKeys` được dọn.
  - `[low]` `[patch]` (blind) Test layout 200% bấm tab Người tạo nhưng không khẳng định dòng đã hiện — Thêm `expect` một dòng `reports-creator-<uid>` trước khi cuộn.
  - `[low]` `[reject]` (edge) Skeleton Người tạo khi stream tên lỗi — Như dòng blind cùng nội dung.
  - `[false]` `[reject]` (edge) Nạp vào sai tỷ giá khi thiếu `toFxToMain` — Như dòng blind cùng nội dung (`_isValidTransfer`).
  - `[low]` `[patch]` (edge) Ô Thu/Chi của Quỹ âm hiện "+50.000 ₫" nhưng đọc "Chi âm 50.000 đồng" (UX-DR303 muốn "Hoàn tiền") — Ô có dấu đọc bằng `amountSpokenLabel`.
  - `[low]` `[reject]` (edge) E2e bỏ qua dòng Người tạo khi không có — Như dòng blind về bước có điều kiện.
  - `[low]` `[patch]` (verification-gap) Không test nào qua màn hình kiểm Thu/Chi của Quỹ bỏ điều chỉnh khi bật công tắc — Thêm widget test Chi điều chỉnh trên Quỹ, bật/tắt.
  - `[low]` `[patch]` (verification-gap) Không test công tắc còn bật sau khi đổi khoảng — Thêm bước ‹/› rồi kiểm công tắc và chú thích.
  - `[false]` `[reject]` (intent) Thiếu "chênh lệch" theo từng Tài khoản tiền (FR-24) — Story 4.7 chỉ đòi Thu, Chi theo Tài khoản tiền; "chênh lệch" của FR-24 là theo Kỳ, có trên thẻ tóm tắt ("Còn lại").
  - `[false]` `[reject]` (intent) Công tắc không áp cho Xu hướng/Ngân sách (UX-DR376) — Hai tab đó chưa tồn tại (Epic 10); AC của story chỉ nêu tóm tắt và breakdown.
  - `[low]` `[reject]` (intent) "Theo phiên" không có test khởi động lại app — Provider chỉ trong bộ nhớ, không lưu; không có hỏng hóc cụ thể.
  - `[low]` `[reject]` (intent) Test tab mới chỉ chạy với Chủ hộ — Màn không kiểm vai trò; 4.6 đã có test Người xem cho cùng màn.
  - `[low]` `[reject]` (intent) Quỹ không hoạt động trong khoảng không có dòng — Quy tắc trong `<intent-contract>`; sửa là sửa spec.
  - `[false]` `[reject]` (intent) `hasData` đổi ngoài yêu cầu — Có trong `<intent-contract>` (Always, "Có dữ liệu") và Matrix "Chỉ nạp Quỹ".
  - `[false]` `[reject]` (intent) Bỏ `reportsTableCategory` ngoài yêu cầu — Có trong Tasks của spec (cột đầu là tên tab).
  - `[low]` `[reject]` (intent) E2e kiểm tổng dòng = Chi giữa hai hàm domain chứ không giữa UI — Widget test so dòng hiện trên màn với thẻ bằng số cố định; e2e kiểm nối dây như 4.6.

## Design Notes

- Bố cục tab Tài khoản tiền/Người tạo không có trong UX/mockup; dùng lại khung tab Danh mục (một cấp) vì FR-24 đòi cả Thu và Chi theo từng chiều, và tổng dòng = tổng Chi. Tab Quỹ theo UX-DR212 (bốn cột), không biểu đồ vì bốn chuỗi khác loại không xếp chồng 100% được.
- Phạm vi công tắc (HV-18 còn mở với Vương): chỉ thẻ + breakdown của tab Báo cáo; Xu hướng/Ngân sách áp khi Epic 10 làm. Nạp/Rút không phải Thu/Chi nên công tắc không đụng tới.
- Dòng tài khoản dùng `Account.name` (không ghi "Quỹ riêng"): Thu/Chi chỉ có trên tài khoản `Owned` mà người xem thấy.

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

**Tóm tắt:** Báo cáo (S16) bật đủ bốn tab. Tài khoản tiền và Người tạo dùng lại khung của Danh mục: bộ chuyển Chi · Thu chung, chart-frame thanh xếp chồng 100% có dòng "Chi lớn nhất", "Xem dạng bảng" (cột đầu là tên tab), danh sách một cấp có dấu màu, số có dấu và %. Màu theo thứ tự tài khoản hoặc theo uid, không theo thứ hạng. Người đã rời giữ tên, uid lạ là "Thành viên cũ", và tab hiện skeleton khi tên chưa tải. Tab Quỹ là danh sách Quỹ (Quỹ chung và Quỹ riêng của chính người xem, kể cả Quỹ đã lưu trữ), mỗi dòng có bốn ô Thu · Chi · Nạp vào · Rút ra, không có biểu đồ và không có Chi · Thu. Công tắc "Loại Giao dịch điều chỉnh khỏi Thu/Chi" nằm ngay dưới thẻ tóm tắt, mặc định tắt và giữ trong phiên. Khi bật, thẻ và mọi breakdown bỏ `origin = adjustment` (Nạp/Rút không đổi), thẻ thêm dòng "Đã loại Giao dịch điều chỉnh"; Sổ và Home không đổi. Tab vẫn hiện khi khoảng chỉ có nạp/rút Quỹ. Không đổi Rules/Functions.

**Tệp đã đổi:**
- `lib/domain/reports/income_expense_totals.dart`: `excludeAdjustments` (mặc định `false`) cho `incomeExpenseShare` và `incomeExpenseTotals`.
- `lib/domain/reports/category_breakdown.dart`: `excludeAdjustments` cho `categoryBreakdown`; giao diện `ChartShare`/`ChartBreakdown`; `chartSlotAt`.
- `lib/domain/reports/report_breakdowns.dart` (mới): `accountBreakdown`, `creatorBreakdown`, `accountChartSlots`, `creatorChartSlots`, `fundFlows`, các kiểu `ReportShare`/`ReportBreakdown`/`FundFlow`.
- `lib/presentation/home/period_card.dart`: tham số `note`, là dòng phạm vi thứ ba.
- `lib/presentation/reports/reports_providers.dart`: `excludeAdjustments` trong lựa chọn của phiên; `ReportsView` chứa mọi breakdown và `funds`; `hasData` mới.
- `lib/presentation/reports/reports_screen.dart`: công tắc, bốn tab, nhánh theo tab, skeleton cho Người tạo.
- `lib/presentation/reports/category_chart.dart`: nhận `ChartBreakdown` và `tabLabel`.
- `lib/presentation/reports/share_list.dart` (mới): danh sách Tài khoản tiền và Người tạo.
- `lib/presentation/reports/fund_flow_list.dart` (mới): danh sách Quỹ với bốn ô.
- `lib/l10n/app_vi.arb`, `app_en.arb`: `reportsChartTitle` thêm `{tab}`, bỏ `reportsTableCategory`, thêm 7 khoá.
- Test: `test/domain/reports/report_breakdowns_test.dart` (mới), `test/presentation/reports/reports_tabs_test.dart` (mới, 20 test), bổ sung cho `income_expense_totals_test.dart`, `category_breakdown_test.dart`, `reports_screen_test.dart`, `layout_stress_test.dart` (ca 200% cho Tài khoản tiền, Quỹ, Người tạo), `long_text_localizations.dart`.
- `integration_test/app_test.dart`: `_reports` thêm các bước Tài khoản tiền, Quỹ, Người tạo và công tắc (ảnh `31c`–`31f`).

**Review:** 26 phát hiện: 0 high, 0 medium, 19 low, 7 false. Bốn patch, đều low:
- ô Thu/Chi của Quỹ đọc bằng `amountSpokenLabel`, nên Chi âm được đọc "Hoàn tiền …";
- widget test: Thu/Chi của Quỹ bỏ điều chỉnh khi bật công tắc;
- widget test: công tắc vẫn bật sau khi đổi khoảng;
- test layout khẳng định dòng Người tạo đã hiện, không phải skeleton.

Không defer. Lý do loại từng phát hiện nằm ở Review Triage Log:
- Low bị loại: skeleton khi stream tên lỗi, các bước e2e có điều kiện hoặc dùng oracle domain, tính lại bảy breakdown, `_inMain` và so sánh danh sách bị lặp, tiêu đề tiếng Anh viết hoa, màu xê dịch khi sửa (quy tắc của spec), chế độ bảng giữ khi đổi tab, không test khởi động lại app, chỉ test với Chủ hộ, Quỹ không hoạt động thì không có dòng (quy tắc của spec), e2e so tổng ở mức domain.
- False: tỷ giá Nạp vào khi thiếu `toFxToMain` (`_isValidTransfer` buộc có cả hai hoặc không có cả hai), dòng `pf:` (Thu/Chi luôn ở tài khoản `Owned`), "chênh lệch" theo tài khoản, phạm vi Xu hướng/Ngân sách, `hasData`, `reportsTableCategory`.

**Follow-up review:** `false`. Đây là lượt đầu và chỉ patch mức low (0 high, 0 medium được patch).

**Kiểm chứng (sau patch review):**
- `dart run build_runner build`: OK.
- `dart format --set-exit-if-changed`: không đổi. `flutter analyze`: không lỗi. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 3303 pass, 1 skip (có sẵn từ trước).
- `npm --prefix functions test`: 313/313.
- `npm --prefix test/rules test`: 323/323. Hai lần chạy đầu bị huỷ vì Emulator dùng chung trả 500 ở `clearFirestore` ("Stream is already completed", sau khi Android emulator bị tắt cưỡng bức); khi lệnh xoá trả lại 200 thì chạy lại xanh.
- Android `emulator-5554`:
  - `app_test.dart` xanh, trước và sau patch (lần sau mất 6:50; một ảnh `22e` time out nhưng test vẫn chạy tiếp, ảnh đó có từ trước story này).
  - `ledger_store_contract_test.dart` 18/18, `ledger_writer_contract_test.dart` 24/24, `outbox_contract_test.dart` 16/16.
  - Trước các lần chạy này, AVD `Pixel_API_36` bị treo (load average ~85, cài APK quá 8 phút, `adb shell` không phản hồi). Tôi đã tắt nó và khởi động lại với cùng tham số (`-no-snapshot-save`).

**Rủi ro còn lại:**
- Phạm vi công tắc (HV-18) vẫn chờ Vương xác nhận. Story này chỉ áp cho thẻ và breakdown của tab Báo cáo; Xu hướng và Ngân sách thuộc Epic 10.
- Bố cục tab Tài khoản tiền, Người tạo và Quỹ do spec tự chọn vì UX và mockup không vẽ: Chi · Thu kèm biểu đồ, còn Quỹ là bốn ô không có biểu đồ và chỉ có dòng khi Quỹ có hoạt động. Nên cho Vương xem.
- Màu của tài khoản và Người tạo đổi khi thêm, xoá hay sắp xếp lại tài khoản, hoặc khi có Thành viên mới với uid đứng trước.
- Nếu stream tên Thành viên lỗi, tab Người tạo đứng mãi ở skeleton.
- Chữ tiếng Anh do tôi tự đặt: "Paid in", "Taken out", "Leave balance adjustments out of income and expense", "Expense by Category".
- Emulator dùng chung lỗi `clearFirestore` khi tải nặng; Android emulator có thể treo sau nhiều lần chạy liên tiếp.
