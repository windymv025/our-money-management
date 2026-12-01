---
title: 'Story 3.10: Sổ theo Ngày và chi tiết Giao dịch'
type: 'feature'
created: '2026-12-01'
baseline_revision: 'b0afe84ccd15ca09cb921affbe7d0bcf9f9c6b1b'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-9-chuyen-khoan-noi-bo-va-phi.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Tab Sổ vẫn là empty state; chưa có `transaction-row`, `day-group-header`, bảng S14, màn chi tiết S12, dấu chờ đồng bộ trên từng dòng, và Home chưa có "Giao dịch gần đây" — người dùng ghi xong không thấy lại Giao dịch nào.

**Approach:** Domain thuần gom Giao dịch của Kỳ hiện tại theo `occurred_on` (tổng ngày cùng quy tắc `incomeExpenseTotals`, phí gắn vào dòng Chuyển khoản); outbox cấp thêm ID document đang chờ để vẽ `pending-pill` từng dòng; presentation: S13 (compact/medium, danh sách builder), S14 `book-table` (expanded, cột Số tiền dính, bàn phím), S12 (route con trên mobile, ngăn bên trên expanded), Home "Giao dịch gần đây" 5 dòng.

## Boundaries & Constraints

**Always:**
- **Domain `lib/domain/reports/book_days.dart` (mới, thuần):**
  - `BookEntry {Transaction transaction; Expense? fee}`; `BookDay {CalendarDay day; int income; int expense; List<BookEntry> entries}` (đơn vị nhỏ của Tiền chính).
  - `List<BookDay> bookDays(LedgerSnapshot snapshot, {required CalendarDay from, required CalendarDay to, required String mainCurrency})`: chỉ Giao dịch `ledgerVisibility(...).isShown` có `occurredOn` trong `[from, to]`. Một `Expense` có `feeOf` trỏ tới Chuyển khoản **có trong snapshot** không thành dòng riêng: gắn vào `BookEntry.fee` của Chuyển khoản đó (nếu Chuyển khoản hiện); phí mồ côi (Chuyển khoản không có trong snapshot) là dòng Chi thường. Tổng ngày tính trên mọi Giao dịch hiện của ngày (phí vào `expense` của ngày `occurredOn` của chính nó, Chuyển khoản không vào tổng, số âm trừ thẳng, khác Tiền chính quy đổi theo `fxToMain`, không có tỷ giá → bỏ qua). Ngày mới nhất trước; trong ngày: `occurredAt` giảm dần, rồi `createdAt` giảm dần, rồi `id` giảm dần.
  - `List<BookEntry> recentEntries(LedgerSnapshot snapshot, {int count = 5})`: các dòng như trên nhưng không giới hạn ngày, theo `occurredOn` giảm dần rồi cùng thứ tự trong ngày, lấy `count` dòng đầu.
  - Không lặp quy tắc tổng: tách từ `lib/domain/reports/income_expense_totals.dart` một hàm công khai `({int income, int expense})? incomeExpenseShare(Transaction, LedgerSnapshot, String mainCurrency)` (null khi không hiện/Chuyển khoản/không tỷ giá) mà cả `incomeExpenseTotals` và `bookDays` dùng; tổng mọi `BookDay` của Kỳ == `incomeExpenseTotals` của Kỳ.
- **Chờ đồng bộ theo dòng:** `PendingChanges` (`lib/domain/sync/pending_changes_repository.dart`) thêm `pendingIdsByHousehold` (`Map<String, Set<String>>`, ID document trong các batch `pending`) + `bool isPending(String householdId, String documentId)`, có trong `==`/`hashCode`. `LedgerOutbox._pendingNow` lấy ID là đoạn cuối `OutboxMark.path` của entry `pending`. `MemoryPendingChangesRepository` thêm `setPendingIds(String householdId, Set<String> ids)`. Pill chỉ dựa vào outbox của máy này (máy khác không có ⇒ không pill); hết pending ⇒ pill biến mất, không hoạt ảnh. Dòng Chuyển khoản có pill khi Chuyển khoản hoặc phí của nó đang chờ.
- **`transaction-row` (`lib/presentation/book/transaction_row.dart`, mới; DESIGN L244–273, L1083–1094):** thẻ `surfaceContainerLowest`, `rounded.md`, padding `space-md`, bóng `level-1-row`, cao ≥ 64. Trái: vòng 40 `surfaceContainerHigh` với chữ cái đầu Danh mục (chuyển `_CategoryIcon` của `record_pickers.dart` L453 thành widget dùng chung `lib/presentation/common/category_icon.dart`); Chuyển khoản: `Icons.swap_horiz` trên `surfaceContainerHighest`. Dòng 1 (`label-lg`): Danh mục hai cấp "Cha › Con" (`parentOf` + dấu phân cách của `category_layout.dart` L21) hoặc "Nguồn → Đích", rồi các pill (`row-tag` trung tính `label-sm` `surfaceContainerHigh` `rounded.full`): Chuyển khoản "Chuyển khoản nội bộ", Chi âm "Hoàn", Thu âm "Giảm thu", `origin adjustment` "Điều chỉnh", và `PendingSyncPill("Chờ đồng bộ")` khi chờ. Dòng 2 ghi chú (`body-md`, một dòng `ellipsis` khi textScale ≤ 1, xuống dòng khi lớn hơn; bỏ dòng khi rỗng). Dòng 3 meta `body-sm` `onSurfaceVariant`: "Tài khoản tiền • Người tạo • thời điểm" (Chuyển khoản bỏ Tài khoản tiền). Phải: `MoneyText` `headline-sm` w700 tone theo loại (Chuyển khoản tone transfer, không dấu), không bao giờ cắt; có phí → dòng phụ "Phí −3.300 ₫" `body-sm` `expenseText` dưới số tiền. Pill xuống dòng riêng dưới tiêu đề khi chật.
  - Thời điểm: ở Sổ là giờ (`MaterialLocalizations.formatTimeOfDay` của `occurredAt.toLocal()`); ở Home là `recordDateTimeText` (`record_fields.dart` L29: "Hôm nay, 10:15", "Hôm qua, …", ngày + giờ), ngày lấy từ `occurredOn` (không suy từ `occurredAt`).
  - Tên: Tài khoản tiền theo `snapshot.account(id).name` (kể cả đã xoá/ẩn); không có → "Tài khoản tiền không còn"; phía `PrivateFundOf` → "Quỹ riêng của Thành viên khác" (tên thật để Epic 6, không bao giờ tên Quỹ). Danh mục không có → "Danh mục không còn". Người tạo: theo `createdBy` trong **mọi** member doc (kể cả `left`/`removed`, FR-6 giữ tên); có doc không tên → `membersUnnamed`; members đã tải mà không có doc → "Thành viên cũ"; members chưa tải → bỏ đoạn Người tạo.
  - Semantics: một node nút (`MergeSemantics` + `button: true`) đọc một câu theo UX-DR306: `amountSpokenLabel` (tone theo loại) → Danh mục hoặc "Nguồn sang Đích" → (Chuyển khoản) "phí X đồng" → Tài khoản tiền (Thu/Chi) → Người tạo → thời điểm → nhãn phụ ("hoàn tiền"/"giảm thu"/"điều chỉnh"/"chờ đồng bộ"). Chạm/Enter → S12. Không nhấn giữ, không vuốt.
- **S13 Sổ › Ngày (`lib/presentation/book/book_screen.dart`, mới; compact/medium):** `AppDestination.book` có body `bookBody` (router `appRoutes()` switch L314). Một `CustomScrollView`: `PeriodCard` của Kỳ hiện tại (tổng = tổng các `BookDay`, gồm hai dòng phạm vi đã có) → với mỗi `BookDay` một `day-group-header` rồi các `transaction-row`, dựng bằng `SliverList.builder` trên danh sách phẳng (header | row). `day-group-header` (DESIGN L274, L1095): chấm 8 `primary` + "Thứ Tư, 25/11/2026 · Hôm nay" (`label-lg`, `Semantics(header: true)`; "· Hôm nay" chỉ cho hôm nay), bên phải theo thứ tự Thu rồi Chi có dấu kể cả 0 (`+0 ₫`), `label-md` `incomeText`/`expenseText`, đọc "Thu …, Chi …". Ngày tuần qua ARB (`select` 1–7). Kỳ hiện tại = `currentPeriod(startDay: household.periodStartDay, today: appClock())` như Home (`home_body.dart` L71); không có period-selector.
  - Chưa tải (`!ledger.loaded` hoặc chưa có state): skeleton theo bố cục thật (khối thẻ Kỳ, một thanh tiêu đề ngày, 4 khối dòng 64), `surfaceContainer` `rounded.DEFAULT`, nhịp mờ dừng sau 5 giây, tĩnh khi `MediaQuery.disableAnimations`; semantics một nhãn "Đang tải Sổ"; không `CircularProgressIndicator`.
  - Kỳ không có dòng: `PeriodCard` số 0 + `EmptyState` "Kỳ này chưa có Giao dịch" / "Giao dịch của Kỳ hiện ra ở đây, xếp theo ngày."; người có `HouseholdPermission.recordTransactions` thêm nút "Ghi Giao dịch" (`openRecordForm(kind: expense)`). Không có Hộ → empty state của destination như Home.
  - Không kéo để làm mới, không vuốt xoá. Dữ liệu chỉ đọc từ `ledgerStateProvider` (không query riêng).
- **S14 `book-table` (`lib/presentation/book/book_table.dart`, mới; expanded):** cùng `bookBody` khi `windowClassOf == expanded`: `PeriodCard` rồi thẻ bảng (`surfaceContainerLowest`, `rounded.md`, `level-1`). Chú thích `body-sm`: "Giao dịch · 05/11 – 04/12/2026 · mới nhất trước". Hàng tiêu đề (`surfaceContainerLow`, `label-md`, `Semantics(header: true)` từng ô) các cột Ngày · Loại · Danh mục · Tài khoản tiền · Ghi chú · Người tạo · Số tiền (rộng tối thiểu 104/152/170/200/200/120, Số tiền 152 căn phải). Mỗi hàng ≥ 48, đường mảnh `outlineVariant`, ô `body-md` padding `space-sm-md`: Ngày `formatDay` (theo `occurredOn`), Loại "Chi"/"Thu"/"Chuyển khoản nội bộ" (+ `PendingSyncPill` dưới chữ Loại khi chờ, + row-tag Hoàn/Giảm thu/Điều chỉnh), Danh mục hai cấp hoặc "—" (đọc "Không có Danh mục"), Tài khoản tiền (Chuyển khoản "Nguồn → Đích"), Ghi chú (một dòng ellipsis), Người tạo, Số tiền (`MoneyText` + dòng phụ phí).
  - **Cột Số tiền dính phải:** khi bề rộng nhỏ hơn tổng cột, các cột trừ Số tiền cuộn ngang cùng một offset (tiêu đề + mọi hàng, bộ điều khiển liên kết tự viết, không thêm package), ô Số tiền luôn ở mép phải; có thanh cuộn ngang. Các hàng dựng bằng `ListView.builder`/`SliverList.builder` (lười).
  - **Bàn phím:** một điểm Tab vào bảng (vào hàng đang chọn, mặc định hàng đầu); ↑/↓ hàng trước/sau, Home/End hàng đầu/cuối, PageUp/PageDown lùi/tiến 10 hàng; tiêu điểm theo cả hàng (`FocusRing`), hàng được cuộn hiện đủ; Enter hoặc chạm → S12 trong ngăn bên; đóng ngăn → tiêu điểm về hàng đó. Mỗi hàng đọc cùng câu UX-DR306 như `transaction-row`.
  - Skeleton/empty như S13 (empty state thay bảng).
- **S12 chi tiết (`lib/presentation/book/transaction_detail.dart`, mới; UX-DR151, không có mockup):** nội dung chung `TransactionDetailView(transactionId)` đọc `ledgerStateProvider`:
  - Đầu: số tiền `MoneyText` `headline-md`/`currency-display` tone theo loại (+ dòng phụ phí với Chuyển khoản), loại ("Chi"/"Thu"/"Chuyển khoản nội bộ"), row-tag và `PendingSyncPill` như dòng.
  - Các trường (nhãn `label-md` `onSurfaceVariant` trên giá trị `body-lg`, mỗi cặp một node đọc "nhãn, giá trị"): Thu/Chi — Danh mục, Tài khoản tiền, Ngày giờ (`formatDay(occurredOn)` + giờ `occurredAt.toLocal()`), Ghi chú ("Không có ghi chú"), Tag (chip chỉ đọc `#tag`, hoặc "Không có Tag"); Chuyển khoản — Nguồn, Đích, Phí ("3.300 ₫ · <Danh mục phí>" hoặc "Không có phí"), Ngày giờ, Ghi chú, Tag. Rồi Người tạo ("<tên> · <ngày, giờ của `createdAt`>") và Người sửa cuối (`updatedBy` · `editedAt`), tên theo luật Người tạo ở trên.
  - Hành động: nút "Sửa" (`transaction-detail-edit`) và "Xoá" (`transaction-detail-delete`) chỉ khi `current.can(HouseholdPermission.recordTransactions)`; trong story này cả hai **tắt** (`onPressed: null`) — hành vi thuộc 3.11. Người xem không có hai nút.
  - Không tìm thấy hoặc đã xoá/ẩn (`!isShown`): `EmptyState` "Giao dịch này không còn trong Sổ". Ledger chưa tải: skeleton.
  - Mở: `showTransactionDetail(context, {required String transactionId, FocusNode? returnFocus})` (`lib/presentation/book/open_transaction_detail.dart`): expanded → ngăn bên phải (`showGeneralDialog`, rộng 440, cao hết, `surfaceContainerLowest`, góc trái `rounded.xl`, `level-3`, tiêu đề "Chi tiết Giao dịch" `headline-sm` + ✕, `Semantics(scopesRoute, namesRoute)`, Esc/✕/chạm nền đóng, hiệu ứng mờ dần); compact/medium → `context.push` route con của tab đang mở: `/home/transaction/<id>` hoặc `/book/transaction/<id>` (`AppRoutes.transactionDetail(AppDestination tab, String id)`, tham số `transactionId`), màn có `AppTopBar` back + "Chi tiết Giao dịch", bottom-nav giữ tab cha; mở route này trên expanded (link web) hiện cùng nội dung với tiêu đề trang như `DestinationPage`. Đóng → tiêu điểm về phần tử đã mở.
- **Home (`home_body.dart`, UX-DR124):** sau "Số dư": `_SectionHeading("Giao dịch gần đây")` cùng hàng với `TextButton` "Xem tất cả trong Sổ" + `Icons.arrow_forward` (`home-recent-see-all`, `context.go(AppRoutes.book)`), rồi tối đa 5 `transaction-row` từ `recentEntries` (thời điểm kiểu Home), chạm → `showTransactionDetail`. Ledger chưa tải → 3 khối skeleton dòng; đã tải mà không có → câu `body-md` "Chưa có Giao dịch nào." và không có nút "Xem tất cả". Period card giữ nguyên.
- **Providers (`lib/presentation/book/book_providers.dart`, mới, `@riverpod`):** `bookViewProvider` (Kỳ hiện tại + `bookDays` + đã tải), `recentEntriesProvider`, `memberNamesProvider` (`uid → String?` của mọi member doc qua `membersRepositoryProvider.watchMembers(currentHousehold.id)`, không lọc `active`), `pendingIdsProvider` (`Set<String>` của Hộ đang mở từ `pendingChangesProvider`). Tính lại chỉ khi nguồn đổi.
- Chuỗi chỉ qua ARB `vi`/`en` có `@key.description`; key có placeholder → override ở `test/support/long_text_localizations.dart`. Log/Analytics không chứa số tiền, ghi chú, tên. `domain/` thuần Dart, qua `no_double_test`; presentation không import `data/` (`tool/check_imports.dart`).

**Never:**
- Không làm period-selector, view-switcher, Lịch/Tuần/Tháng/Tổng kết, tìm, lọc, thẻ theo Tài khoản tiền, dải "Tổng của kết quả", link "Bỏ qua tới bảng Giao dịch", nhãn "Vừa thêm" (Epic 4); chọn nhiều, cột chọn, Notes, ảnh, Sao chép (Epic 11); hành vi Sửa/Xoá/Thùng rác (3.11); Lịch sử sửa, xung đột, dòng bị từ chối, "N thay đổi cần xem lại" (3.12); nhãn Quỹ riêng có tên (Epic 6); Tính như Chi, Trả góp (Epic 7); Carry-over, Sắp tới (Epic 8); hàng Mẫu ở Home (3.14).
- Không thêm package; không đổi `LedgerWriter`, DTO, `firestore.rules`, Functions; không lưu tổng/số dư; không `limit` trên dữ liệu sổ; không query Firestore từ presentation; không spinner toàn màn; không nói "đã đồng bộ"/"đã cập nhật tất cả".
- Không chạy test trên `dev`/`prod`, không deploy, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Sổ một ngày | Hôm nay (25/11/2026, Thứ Tư): Chi 392.000 "Ăn uống › Đi chợ" Ví lúc 20:05 ghi chú "Chợ", Thu 5.000.000 Lương lúc 09:00, Chuyển khoản 2.000.000 Techcombank → MoMo + phí 3.300 lúc 18:30 | header "Thứ Tư, 25/11/2026 · Hôm nay" `+5.000.000 ₫` `−395.300 ₫`; dòng theo giờ giảm: Chi (20:05), Chuyển khoản (18:30, "Chuyển khoản nội bộ", số không dấu, "Phí −3.300 ₫", meta không có tài khoản), Thu (09:00); không có dòng "Phí" riêng | — |
| Tổng Kỳ | các Giao dịch trên + Giao dịch Kỳ trước + Giao dịch đã xoá + Chi của tài khoản đã xoá | thẻ Kỳ: Thu 5.000.000, Chi 395.300, Còn lại 4.604.700; Giao dịch ngoài Kỳ/đã xoá không có dòng; tổng = `incomeExpenseTotals` | — |
| Ngày chỉ có Chi | ngày chỉ có Chi 50.000 | header `+0 ₫` `−50.000 ₫` | — |
| Hoàn / Giảm thu / Điều chỉnh | Chi −25.000; Thu −10.000; Chi `origin adjustment` | "+25.000 ₫" income-text + "Hoàn" (đọc "Hoàn tiền 25.000 đồng, …, hoàn tiền"); "−10.000 ₫" + "Giảm thu"; "Điều chỉnh" | — |
| Câu đọc dòng | Chi 392.000, Ăn uống › Đi chợ, Ví, Lan, 20:05, đang chờ | "Chi 392.000 đồng, Ăn uống › Đi chợ, Ví, Lan, 20:05, chờ đồng bộ" (một node nút) | — |
| Chờ đồng bộ | outbox có batch pending chứa ID Chi (hoặc chỉ ID phí của một Chuyển khoản) | dòng đó (dòng Chuyển khoản) có pill "Chờ đồng bộ" ở Sổ, Home, bảng (dưới Loại); batch xác nhận → pill biến mất; Giao dịch đồng bộ từ máy khác không có pill | — |
| Người tạo | `createdBy` của member `left` có tên "Lan" / member không tên / uid không có member doc | "Lan" / "Thành viên chưa đặt tên" / "Thành viên cũ" | members chưa tải → bỏ đoạn tên |
| Tài khoản/Danh mục mất | tài khoản bị xoá (Chuyển khoản còn hiện) / ID không có trong snapshot | tên tài khoản đã xoá vẫn hiện; ID không có → "Tài khoản tiền không còn" / "Danh mục không còn" | không crash |
| Lần đầu tải | ledger `loaded == false` | Sổ, bảng: skeleton (đọc "Đang tải Sổ"); Home recent: 3 khối; không progress ring | — |
| Kỳ trống | không Giao dịch trong Kỳ | thẻ Kỳ số 0 + "Kỳ này chưa có Giao dịch"; Chủ hộ/Người ghi có "Ghi Giao dịch" → S11; Người xem không | — |
| S12 Thu/Chi | chạm dòng Chi (compact) | route `/book/transaction/<id>`, back + "Chi tiết Giao dịch": số tiền, loại, Danh mục, Tài khoản tiền, Ngày giờ, Ghi chú, Tag, Người tạo + thời điểm, Người sửa cuối + thời điểm; Chủ hộ/Người ghi: "Sửa", "Xoá" (tắt); Người xem: không | — |
| S12 Chuyển khoản | chạm dòng Chuyển khoản có phí | Nguồn, Đích, Phí "3.300 ₫ · Phí", không có Danh mục | không phí → "Không có phí" |
| S12 mất | Giao dịch bị xoá trên máy khác khi S12 đang mở / link ID lạ | "Giao dịch này không còn trong Sổ" | — |
| S14 bàn phím | expanded, Tab vào bảng, ↓↓, End, PageUp, Enter, Esc | tiêu điểm hàng 1→3→cuối→lùi 10; Enter mở ngăn S12 của hàng đó; Esc đóng, tiêu điểm về hàng | — |
| S14 cột dính | expanded 1024×800 (bảng hẹp hơn tổng cột), kéo ngang một hàng | các cột khác dịch trái ở mọi hàng và tiêu đề; ô Số tiền giữ x | — |
| Home gần đây | 7 Giao dịch hiện, 1 phí | 5 dòng mới nhất (phí không là dòng), "Xem tất cả trong Sổ" → `/book`; dòng hôm nay meta "Hôm nay, 10:15" | Hộ mới → "Chưa có Giao dịch nào." |
| 200% / 360 px | vi và en | Sổ, dòng, header, S12, Home recent không tràn; số tiền không cắt; ghi chú xuống dòng | — |

</intent-contract>

## Code Map

- `lib/app/router.dart` -- `AppRoutes` L46 (thêm `transactionIdParameter`, `transactionDetail(tab, id)`), branch builder L304–322 (`body:` thêm `AppDestination.book => bookBody`; `routes:` của `home` và `book` thêm `GoRoute(path: 'transaction/:transactionId')`), doc `appRoutes` L208.
- `lib/presentation/shell/destination_page.dart` -- khuôn khung expanded (tiêu đề trang, `OfflineBanner`) / compact (`AppTopBar` + lề `windowClass.margin`, medium tối đa `mediumMaxContentWidth`) để S12 route và `bookBody` dùng lại; `app_top_bar.dart` `AppTopBarLeading.back`.
- `lib/presentation/home/home_body.dart` -- `HomeBody.build` L48 (Kỳ L71, `ledgerState` L83, `incomeExpenseTotals` L92, cột L106–150: thêm khối gần đây sau "Số dư"), `_SectionHeading` L154; `period_card.dart` -- `PeriodCard` dùng lại cho Sổ và S14.
- `lib/domain/reports/income_expense_totals.dart` -- `incomeExpenseTotals` L22, `_inMain` L51 (tách `incomeExpenseShare`).
- `lib/domain/ledger/ledger_rules.dart` -- `LedgerSnapshot` (`account`, `category`, `transaction`), `ledgerVisibility` L99 (phí của Chuyển khoản đã xoá → deleted).
- `lib/domain/transactions/transaction.dart` -- `Income/Expense/Transfer` (L76–135: `account`, `categoryId`, `note`, `tags`, `origin`, `feeOf`, `from/to`, `createdBy/createdAt/updatedBy/editedAt`, `occurredOn/occurredAt`); `TransactionKind`, `TransactionOrigin.adjustment`. `lib/domain/transactions/transfer_use_cases.dart` -- `transferFeeId`. `lib/domain/transactions/account_ref.dart` -- `Owned`/`PrivateFundOf`.
- `lib/domain/categories/category_layout.dart` -- dấu phân cách "›" L21, `parentOf` L60.
- `lib/domain/period/period.dart` L66 `currentPeriod`; `calendar_day.dart` (`weekday` L61, 1 = Thứ Hai; `compareTo` L77); `day_format.dart` L10 `formatDay`.
- `lib/domain/sync/pending_changes_repository.dart` -- `PendingChanges` L7–51; `lib/data/firestore/outbox/ledger_outbox.dart` `_pendingNow` L459; `outbox_entry.dart` `OutboxMark.path` L42, `marksOf` L217; `lib/data/memory/memory_pending_changes_repository.dart` (thêm `setPendingIds`); test: `test/data/firestore/outbox/ledger_outbox_test.dart`, `test/data/memory/memory_pending_changes_repository_test.dart`.
- `lib/app/providers.dart` -- `pendingChangesProvider` L504, `ledgerStateProvider` L770, `appClockProvider` L401, `appLanguageProvider` L472, `currentHouseholdProvider`, `membersRepositoryProvider` L321. `lib/presentation/household/members_providers.dart` L24 (khuôn provider members; `householdMembers` lọc active — không dùng cho tên). `lib/domain/household/household_member.dart` (`displayName`), `household.dart` L32 `MemberStatus`.
- `lib/presentation/common/money_text.dart` (`MoneyText`, `AmountTone`, `formatSignedMoney`), `money_speech.dart` (`amountSpokenLabel`, `spokenMoney`), `empty_state.dart`, `lib/presentation/sync/pending_sync_pill.dart` (`PendingSyncPill(label)`), `lib/presentation/theme/{app_colors,design_tokens,app_typography,focus_ring,motion}.dart`, `app_elevation.dart` L64/L67/L79 (`level1`, `level1Row`, `level3`).
- `lib/presentation/record/record_pickers.dart` L453 `_CategoryIcon` (chuyển ra common); `record_fields.dart` L29 `recordDateTimeText`; `open_record_form.dart` L30 `openRecordForm` (khuôn mở theo window class + `returnFocus`), L52 `RecordFormPanel` (khuôn khung panel).
- `lib/presentation/shell/window_class.dart` -- `windowClassOf`, `WindowClass.expanded`.
- ARB có sẵn dùng lại: `membersUnnamed` (vi L845), `homePeriodScope*` L807–811, `recordDateToday/Yesterday/Tomorrow/Other` L2146+, nhãn trường của S11 (`recordDateLabel`, nhãn Danh mục/Tài khoản/Ghi chú/Nguồn/Đích/Phí của 3.8–3.9), `amountToneTransfer`, `emptyBook*` L116–120 (empty của destination khi không có Hộ).
- Test: `test/support/shell_harness.dart` `pumpShell` L62 (`pendingChanges`, `members`, `ledger`, `size`, `textScale`, `locale`), `ledger_seed.dart` (`seedAccount/seedCategory/seedTransaction`), `ledger_fixtures.dart`, `record_harness.dart` (`seedRecordLedger`), `fake_members_repository.dart`, `fake_household_repository.dart` L258 `testNow` (2026-11-24 10:16); `test/presentation/home/home_body_test.dart`; `test/presentation/layout_stress_test.dart`; golden shell `test/presentation/shell/goldens/{windows,linux}/shell_compact.png`, `home_offline_compact.png` (Home đổi → tạo lại).
- `integration_test/app_test.dart` -- luồng chính L792–800 (thêm `_book` sau `_recordTransfer` L799), `_liveSyncAndOffline` L2181 (L2310 `find.byType(PendingSyncPill), findsOneWidget` sẽ sai vì dòng gần đây cũng có pill → kiểm theo chữ dòng đếm + pill của dòng), `_writeOffline` L3136, `_expectWithinLiveSync` L3177, `_readLedgerDocs`, `_tap`, `_pumpUntilFound`, `takeScreenshot`; ghi doc qua REST `_firestoreRest` + `_ownerHeaders`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/reports/income_expense_totals.dart`, `lib/domain/reports/book_days.dart` (mới) -- `incomeExpenseShare`, `BookEntry`, `BookDay`, `bookDays`, `recentEntries`.
- `lib/domain/sync/pending_changes_repository.dart`, `lib/data/firestore/outbox/ledger_outbox.dart`, `lib/data/memory/memory_pending_changes_repository.dart` -- ID document đang chờ theo Hộ.
- `lib/presentation/common/category_icon.dart` (mới), `lib/presentation/record/record_pickers.dart` -- icon Danh mục dùng chung.
- `lib/presentation/book/book_providers.dart`, `transaction_row.dart`, `day_group_header.dart`, `book_skeleton.dart`, `book_screen.dart`, `book_table.dart`, `transaction_detail.dart`, `open_transaction_detail.dart` (mới) -- như Always.
- `lib/app/router.dart` -- `bookBody`, route S12 dưới `home` và `book`, `AppRoutes.transactionDetail`.
- `lib/presentation/home/home_body.dart` -- "Giao dịch gần đây".
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- "Giao dịch gần đây", "Xem tất cả trong Sổ", "Chưa có Giao dịch nào.", tên thứ (select), "{day} · Hôm nay", "Chuyển khoản nội bộ", "Hoàn", "Giảm thu", "Điều chỉnh", "Chờ đồng bộ", "Phí {amount}", câu đọc ("{from} sang {to}", "phí {amount}", "hoàn tiền", "giảm thu", "điều chỉnh", "chờ đồng bộ"), "Thành viên cũ", "Quỹ riêng của Thành viên khác", "Tài khoản tiền không còn", "Danh mục không còn", "Đang tải Sổ", "Kỳ này chưa có Giao dịch" + thân, "Ghi Giao dịch", "Chi tiết Giao dịch", nhãn trường S12 (Loại, Ngày giờ, Tag, Người tạo, Người sửa cuối), "Không có ghi chú", "Không có Tag", "Không có phí", "Sửa", "Xoá", "Giao dịch này không còn trong Sổ", chú thích bảng "Giao dịch · {range} · mới nhất trước", tiêu đề cột, "Không có Danh mục". en: "Recent transactions", "See all in Book", "Internal transfer", "Refund", "Income reversal", "Adjustment", "Pending sync", "Former member", "Transaction details"; mọi key có bản `en` dịch sát nghĩa.
- `test/domain/reports/book_days_test.dart` (mới), `test/domain/reports/income_expense_totals_test.dart` -- mọi dòng domain của ma trận (nhóm/thứ tự, phí gắn và phí mồ côi, phí của Chuyển khoản đã xoá, tổng ngày = tổng Kỳ = `incomeExpenseTotals`, ngoài Kỳ, đã xoá, tài khoản đã xoá, ngoại tệ có/không tỷ giá, `recentEntries` 5 dòng).
- `test/data/firestore/outbox/ledger_outbox_test.dart`, `test/data/memory/memory_pending_changes_repository_test.dart` -- ID chờ của batch pending (gồm phí companion), hết khi xác nhận/từ chối; `PendingChanges` `==`.
- `test/presentation/book/{transaction_row,book_screen,book_table,transaction_detail}_test.dart` (mới), `test/presentation/home/home_body_test.dart` -- mọi dòng UI của ma trận: nội dung + câu đọc từng biến thể, pill (có/không/biến mất khi `setPendingIds` rỗng, không hoạt ảnh), tên Người tạo ba trường hợp, skeleton (không `CircularProgressIndicator`, dừng sau 5 giây, tĩnh khi `disableAnimations`), Kỳ trống theo Vai trò, builder lười (Sổ 300 Giao dịch chỉ dựng phần thấy), S12 route compact + ngăn expanded + tiêu điểm trở về, Sửa/Xoá theo Vai trò (Người xem không có), S12 mất, S14 bàn phím + cột dính + Enter, Home gần đây (5 dòng, "Xem tất cả" → `/book`, rỗng, skeleton); golden light mới `book_day_compact.png`, `book_table_expanded.png`, `transaction_detail_compact.png` (Windows + Linux qua WSL `Ubuntu`); tạo lại golden Home/shell đổi (cả hai nền tảng).
- `test/presentation/layout_stress_test.dart` -- Sổ, S12 (Thu/Chi và Chuyển khoản có phí), Home có gần đây ở 200% vi/en 360×800.
- `test/presentation/shell/app_destination_test.dart` -- `transactionDetail` và sidebar chọn "Sổ" cho `/book/transaction/<id>`.
- `integration_test/app_test.dart` -- `_book` sau `_recordTransfer`: tab Sổ → header hôm nay đúng Thu/Chi, dòng Chi, Thu, Chuyển khoản có "Phí −3.300 ₫", không dòng phí riêng → chạm dòng Chi → S12 đủ trường, Người tạo, "Sửa"/"Xoá" hiện (Chủ hộ) → back → Home: "Giao dịch gần đây" ≤ 5 dòng, "Xem tất cả trong Sổ" → Sổ; ghi một Giao dịch qua REST như máy khác → hiện ở Sổ trong ≤ 5 giây (`_expectWithinLiveSync`), không có pill; expanded: bảng S14, Enter mở ngăn S12; ảnh `22a`…`22e`. `_liveSyncAndOffline`: sửa kiểm L2310, thêm kiểm dòng Home có pill "Chờ đồng bộ" khi offline và hết pill sau đồng bộ.

**Acceptance Criteria:**
- Given tab Sổ trên compact/medium có Giao dịch trong Kỳ, when mở, then thấy thẻ Kỳ (Thu, Chi, Còn lại bằng Tiền chính + hai dòng phạm vi), mỗi ngày một `day-group-header` (heading, Thu rồi Chi có dấu kể cả 0) và `transaction-row` ba dòng, danh sách là builder lười, và lần đầu tải chỉ có skeleton.
- Given TalkBack/trình đọc, when đi qua một dòng (Sổ, Home) hoặc một hàng bảng, then đọc đúng một câu theo thứ tự UX-DR306 và kích hoạt mở S12.
- Given Book trên expanded, when dùng chuột hoặc bàn phím, then là `book-table` đủ cột, cột Số tiền dính khi cuộn ngang, ↑/↓/Home/End/PageUp/PageDown đi theo hàng, Enter mở S12 ở ngăn bên và đóng ngăn trả tiêu điểm về hàng.
- Given Giao dịch vừa ghi trên máy này chưa đồng bộ, when xem Sổ, Home hoặc bảng, then dòng có `pending-pill` "Chờ đồng bộ" (biểu tượng tĩnh); khi outbox xác nhận, pill mất không hoạt ảnh; máy khác (Giao dịch ghi qua server) thấy Giao dịch trong ≤ 5 giây và không có pill.
- Given Chủ hộ/Người ghi hoặc Người xem mở S12, when xem, then thấy đủ trường theo loại, Người tạo và người sửa cuối kèm thời điểm; nút Sửa/Xoá chỉ có với Chủ hộ/Người ghi (tắt tới Story 3.11), Người xem không có.
- Given Home có Giao dịch, when xem, then Period card như cũ và "Giao dịch gần đây" có tối đa 5 dòng mới nhất cùng lối "Xem tất cả trong Sổ" sang tab Sổ.
- Given các lệnh ở Verification, when chạy, then đều đạt; integration test Android có bước Sổ/S12/Home gần đây đạt trên Firebase Emulator.

## Spec Change Log

## Review Triage Log

### 2026-12-01 — Review pass
- verdicts: 31 findings — high 0, medium 1, low 24, false 4, maybe-false 2
- findings:
  - `[low]` `[reject]` (blind) Phí khác ngày với Chuyển khoản tạo tiêu đề ngày không có dòng, tổng ngày lệch dòng — use case luôn đặt `occurredOn` phí = Chuyển khoản (`transfer_use_cases.dart`), chỉ xảy ra với dữ liệu lệch; Always của spec quy định phí tính theo ngày của chính nó; sửa cần thêm nhánh.
  - `[low]` `[patch]` (blind) S14 nhớ hàng chọn theo vị trí, live sync chèn hàng làm tiêu điểm/Enter nhảy sang Giao dịch khác — giữ ID Giao dịch được chọn, `_rowKeys` theo ID.
  - `[low]` `[patch]` (blind) S13 thiếu `findChildIndexCallback`, hàng dịch chỗ mất FocusNode nên không trả tiêu điểm sau S12 — thêm `findChildIndexCallback` theo key.
  - `[low]` `[patch]` (blind) `homeRecentCount` không được truyền — truyền `count: homeRecentCount`.
  - `[medium]` `[patch]` (blind) Nhãn "Quỹ riêng của Thành viên khác" (không lộ tên Quỹ) không có test — thêm test dòng, câu đọc, ô bảng, trường Đích S12 với `AccountRef.privateFundOf`.
  - `[low]` `[reject]` (blind) Lỗi đọc members trông như đang tải, mất tên Người tạo — mọi Thành viên đọc được `members` (Rules), lỗi hiếm; sửa cần thêm trạng thái lỗi riêng.
  - `[low]` `[patch]` (blind) S12 "không còn" có đoạn thân rỗng (`body: ''`) — thêm chuỗi thân ARB.
  - `[low]` `[patch]` (blind) Bàn phím không cuộn ngang được cột bị che ở S14 — ←/→ dời offset nhóm cột.
  - `[low]` `[reject]` (blind) "Hôm nay"/Kỳ không tự đổi qua nửa đêm — cùng hành vi Home có từ 3.9; sửa cần timer/provider mới.
  - `[low]` `[patch]` (blind) Integration test chấp nhận 4–5 dòng gần đây — so đúng danh sách `recentEntries` và vắng dòng phí.
  - `[low]` `[reject]` (blind) Mỗi dòng watch cả snapshot, đo `TextPainter` mỗi layout — danh sách lười chỉ dựng dòng đang thấy; không có số liệu chậm ở quy mô 5.000 Giao dịch/năm.
  - `[low]` `[patch]` (blind) `transactionDetailDelete` trùng `commonDelete` — dùng `commonDelete`, bỏ key mới.
  - `[low]` `[reject]` (edge) Phí khác ngày tạo tiêu đề rỗng — cùng gốc dòng blind đầu, cùng lý do.
  - `[false]` `[reject]` (edge) Hai khoản phí cho một Chuyển khoản, một phí mất khỏi dòng — ID phí là UUID v5 cố định `companionId(id,'fee')`, app không tạo được phí thứ hai.
  - `[false]` `[reject]` (edge) `recentEntries` với `count` âm ném RangeError — không có lời gọi nào truyền số âm.
  - `[maybe-false]` `[reject]` (edge) Link sâu nguội vào S12 có thể loé "không còn trong Sổ" trước khi ledger có — router giữ splash tới khi Hộ tải xong và store phát ngay state `loaded: false` (skeleton); cần chạy web cold-start để chắc; nếu đúng chỉ là low.
  - `[false]` `[reject]` (edge) `ledgerStateProvider` lỗi khiến Sổ hiện trống — `LedgerStore.watch` không bao giờ phát lỗi (`LedgerSource.watch` "never fails").
  - `[low]` `[patch]` (edge) S14 chọn theo vị trí — cùng gốc dòng blind thứ hai, cùng bản vá.
  - `[low]` `[patch]` (edge) `LinkedScrollGroup` giữ offset cũ khi các vị trí bị kẹp (nới rộng rồi thu hẹp), hàng dựng sau lệch cột — `attach()` lấy offset của controller đang có client.
  - `[low]` `[patch]` (edge) Chạm đúp mở S12 hai lần — cờ đang mở trong dòng/bảng; test chạm đúp.
  - `[low]` `[reject]` (edge) Nửa đêm — cùng gốc dòng blind, cùng lý do.
  - `[low]` `[patch]` (verification-gap) Hàng dựng lười sau khi cuộn ngang không có test thẳng cột — thêm test 25 hàng ở 1024×800 (đi cùng bản vá `attach()`).
  - `[low]` `[patch]` (verification-gap, other) Chọn theo vị trí — cùng gốc dòng blind thứ hai.
  - `[low]` `[reject]` (intent) Sổ chỉ liệt kê Kỳ hiện tại, Home gần đây có thể có dòng ngoài Kỳ — quyết định ở Design Notes (period-selector là Epic 4); sửa là sửa spec.
  - `[low]` `[patch]` (intent) Câu đọc dòng ở Sổ chỉ có giờ, UX-DR306 cần ngày — câu đọc dùng ngày + giờ ở mọi nơi, chữ hiển thị giữ giờ.
  - `[low]` `[reject]` (intent) Sửa/Xoá tắt — quyết định ở Design Notes (hành vi thuộc 3.11); sửa là sửa spec.
  - `[low]` `[reject]` (intent) Pill ở Sổ/S14/S12 chỉ test widget — cùng `pendingIdsProvider`; outbox có unit test, Home có E2E trên outbox thật.
  - `[low]` `[reject]` (intent) Live sync test theo chiều server → máy này — NFR-2 đối xứng; chiều máy này → server đã có ở `_liveSyncAndOffline`.
  - `[maybe-false]` `[reject]` (intent) "Thành viên cũ" theo doc member thiếu thay vì tài khoản đã xoá (FR-31) — xoá tài khoản thuộc epic sau, chưa biết doc member có còn; nếu đúng chỉ low.
  - `[low]` `[patch]` (intent) E2E chấp nhận 4–5 dòng — cùng gốc dòng blind, cùng bản vá.
  - `[false]` `[reject]` (intent) Nhãn Quỹ riêng chung chung và Period card thay dải "Tổng của kết quả" ở S14 — không mâu thuẫn AC 3.10; là phạm vi Epic 6/Epic 4 ghi trong Never.

## Design Notes

**Quyết định cho chỗ tài liệu để mở:**
- **Phạm vi ngày của Sổ:** FR-25 "mỗi cách xem hiện tổng của khoảng đang xem" và AC "tổng của Kỳ hiện tại"; period-selector thuộc Epic 4 ⇒ Sổ › Ngày và S14 chỉ liệt kê Kỳ hiện tại (nhãn Kỳ tĩnh trong `PeriodCard`). Giao dịch Kỳ trước vẫn thấy ở Home "gần đây" tới khi Epic 4 thêm lùi/tiến.
- **Sửa/Xoá ở S12:** AC 3.10 chỉ đòi nút theo Vai trò; luồng sửa/xoá/xác nhận/snackbar là AC của 3.11 ⇒ nút hiện theo quyền nhưng tắt; 3.11 bật.
- **Dấu chờ theo dòng lấy từ outbox** (AD-20, nguồn của "N Giao dịch chờ đồng bộ"), không từ lớp lạc quan của `LedgerStore`: lớp này rụng ngay khi cache Firestore trả bản có cùng `write_id`, kể cả lúc offline.
- **Thời điểm trên dòng:** trong Sổ ngày đã ở tiêu đề nhóm nên meta là giờ (mockup 20:05); Home dùng "Hôm nay, 10:15" / ngày + giờ (DESIGN "ngoài hôm nay, giờ thay bằng ngày", mockup Home).
- **Câu đọc Hoàn tiền:** dùng `amountSpokenLabel` có sẵn ("Hoàn tiền 25.000 đồng") đứng đầu rồi Danh mục, thay vì "Hoàn tiền, Ăn uống, 25.000 đồng" của bảng EXPERIENCE — giữ một nguồn cho nhãn số tiền; không bao giờ đọc "Thu".
- **S14 không có cột chọn** (chọn nhiều là Epic 11) và tạm có `PeriodCard` trên bảng thay cho dải "Tổng của kết quả" (Epic 4) để S14 vẫn hiện tổng của khoảng đang xem.
- **Tag người dùng** chỉ hiện ở S12; "tag/pill" trên dòng 1 là `row-tag`/`transfer-tag`/`pending-pill` (DESIGN L1083–1100).

```dart
// Một BookDay: tổng theo đúng quy tắc của incomeExpenseTotals; phí gắn vào dòng Chuyển khoản.
for (final tx in shownInRange) {
  final share = incomeExpenseShare(tx, snapshot, mainCurrency);
  if (share != null) { day.income += share.income; day.expense += share.expense; }
  if (tx case Expense(:final feeOf?) when snapshot.transaction(feeOf) is Transfer) continue;
  day.entries.add(BookEntry(tx, fee: tx is Transfer ? shownFeeOf(tx) : null));
}
```

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart') <file mới chưa track>` (theo lô nếu dòng lệnh quá dài) -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt (gồm golden Windows); golden Linux tạo/kiểm trong WSL `Ubuntu` (Flutter 3.50.1) bằng `flutter test --update-goldens <file>` rồi chạy lại.
- `npm --prefix functions run lint` và `npm --prefix functions run build` -- expected: đạt (không đổi Functions).
- Emulator đang chạy sẵn (không chạy `emulators:exec`/`emulators:start`): `npm --prefix functions test` và `npm --prefix test/rules test` -- expected: fail 0.
- Emulator đang chạy sẵn, Android emulator: `flutter test integration_test --flavor dev` -- expected: đạt, có bước Sổ/S12/Home gần đây và pill chờ đồng bộ.

## Auto Run Result

Status: done

**Tóm tắt:** Tab Sổ có cách xem Ngày (S13, compact/medium): Period card của Kỳ hiện tại, `day-group-header` (thứ, ngày, "· Hôm nay", Thu rồi Chi có dấu kể cả 0) và `transaction-row` ba dòng dựng lười, skeleton lần đầu tải, empty state theo Vai trò. Expanded là `book-table` (S14): đủ cột, cột Số tiền dính khi cuộn ngang (nhóm cuộn liên kết tự viết), một điểm Tab, ↑/↓/Home/End/PageUp/PageDown/←/→, Enter mở S12 ở ngăn bên. S12 (route con `/home|book/transaction/<id>` trên mobile, ngăn bên trên expanded) hiện đủ trường, Người tạo, người sửa cuối, nút Sửa/Xoá theo Vai trò (tắt tới 3.11). `pending-pill` từng dòng lấy từ outbox (`PendingChanges.pendingIdsByHousehold`). Home có "Giao dịch gần đây" 5 dòng + "Xem tất cả trong Sổ". Domain `bookDays`/`recentEntries`/`bookEntryOf` dùng chung quy tắc tổng `incomeExpenseShare` với `incomeExpenseTotals`.

**File:**
- `lib/domain/reports/book_days.dart` (mới) — nhóm theo ngày, phí gắn dòng Chuyển khoản, dòng gần đây.
- `lib/domain/reports/income_expense_totals.dart` — tách `incomeExpenseShare`.
- `lib/domain/sync/pending_changes_repository.dart`, `lib/data/firestore/outbox/ledger_outbox.dart`, `lib/data/memory/memory_pending_changes_repository.dart` — ID document đang chờ theo Hộ.
- `lib/presentation/book/*` (mới) — `book_labels`, `book_providers`, `book_screen` (S13), `book_table` (S14), `book_skeleton`, `day_group_header`, `transaction_row`, `transaction_detail` (S12), `open_transaction_detail` (ngăn bên/route).
- `lib/presentation/common/category_icon.dart` (mới), `lib/presentation/record/record_pickers.dart` — icon Danh mục dùng chung.
- `lib/presentation/home/home_body.dart` — "Giao dịch gần đây".
- `lib/presentation/shell/destination_page.dart` — trang có tiêu đề riêng dưới tab gốc có nút back (S12).
- `lib/app/router.dart` — `bookBody`, route S12, `AppRoutes.transactionDetail`.
- `lib/l10n/app_vi.arb`, `app_en.arb` — chuỗi mới.
- Test: `test/domain/reports/book_days_test.dart`, `test/presentation/book/*` (+ golden Windows/Linux `book_day_compact`, `book_table_expanded`, `transaction_detail_compact`), `home_body_test`, `layout_stress_test`, outbox/memory pending test, `app_destination_test`, `app_shell_test`, `record_transfer_test`, `test/support/*`, golden `record_form_expanded` tạo lại; `integration_test/app_test.dart` (`_book`, pill dòng ở `_liveSyncAndOffline`, bước Sổ trống).

**Review (31 phát hiện — high 0, medium 1, low 24, false 4, maybe-false 2):**
- Đã vá (medium 1, low 13 dòng/9 gốc): test nhãn "Quỹ riêng của Thành viên khác" (medium); S14 chọn theo ID Giao dịch, `_rowKeys` theo ID; `findChildIndexCallback` ở S13 và S14; `LinkedScrollGroup.attach` lấy offset controller đang sống + test hàng dựng lười thẳng cột; ←/→ cuộn ngang cột; chặn mở S12 hai lần; câu đọc dòng luôn có ngày + giờ (UX-DR306); thân chuỗi cho S12 "không còn"; dùng `commonDelete`; truyền `homeRecentCount`; E2E so đúng danh sách gần đây và vắng dòng phí.
- Hoãn: không có.
- Bác bỏ: phí khác ngày/hai phí (dữ liệu app không tạo được, ID phí cố định); `count` âm và lỗi ledger (không có đường tới); lỗi đọc members, nửa đêm, hiệu năng dòng (hiếm, sửa cần thêm cấu trúc); link sâu nguội và "Thành viên cũ" (maybe-false, nếu đúng chỉ low); phạm vi Kỳ, Sửa/Xoá tắt, nhãn Quỹ riêng chung, Period card ở S14 (quyết định của spec); pill chỉ test widget ở Sổ/S14, chiều live sync (đã phủ ở nơi khác). Chi tiết từng dòng ở Review Triage Log.
- Đề xuất review tiếp: `false` — chỉ một entry medium được vá (thêm test), không entry high.

**Kiểm chứng (sau bản vá):**
- `dart format --set-exit-if-changed` (theo lô): đạt. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 2550 đạt, 1 bỏ qua (có từ trước), golden Windows đạt. Golden Linux do lượt triển khai tạo trong WSL `Ubuntu`; bản vá không đổi điểm ảnh của các ca golden.
- `npm --prefix functions run lint` / `build`: đạt. `npm --prefix functions test`: 311/311. `npm --prefix test/rules test`: 241/241 (hai lần Emulator dùng chung trả 500 cho `clearFirestore`, chạy lại sau khi hồi phục).
- Android emulator-5554: `flutter test integration_test --flavor dev` trước bản vá 45/45; sau bản vá chạy lại `integration_test/app_test.dart` (file duy nhất đổi): đạt, gồm bước Sổ/S12/Home gần đây, Giao dịch từ máy khác hiện trong ~200 ms, pill dòng offline.

**Rủi ro còn lại:**
- Firestore Emulator dùng chung thỉnh thoảng trả 500 cho lệnh xoá dữ liệu (tự hồi phục sau ~1 phút); Rules/E2E có thể hỏng giả.
- Sổ chỉ liệt kê Kỳ hiện tại tới khi Epic 4 thêm period-selector; Home "gần đây" có thể hiện Giao dịch ngoài Kỳ.
- Kỳ/"Hôm nay" không tự đổi khi app mở qua nửa đêm (như Home).
- Ở 360 px, tổng ngày xuống dòng dưới tiêu đề ngày; chú thích bảng dùng ngày đầy đủ.
- Chưa chạy `/security-review` và E2E web trong phiên này (bước của pipeline sau story).

