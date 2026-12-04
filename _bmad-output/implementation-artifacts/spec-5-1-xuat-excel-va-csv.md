---
title: 'Story 5.1: Xuất Excel và CSV'
type: 'feature'
created: '2026-12-04'
baseline_revision: '872924b671736220e694651ff5218600b31e3a5a'
status: 'in-progress'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-5-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Thành viên (kể cả Người xem) chưa có cách nào mang dữ liệu sổ chung ra khỏi app để lưu trữ, đối chiếu hay chuyển đi; thay đổi chưa đồng bộ bị từ chối hoặc của Hộ vừa rời chỉ có thể "Bỏ" (FR-31, AD-15, AD-20, UX-DR158, UX-DR268, UX-DR270, UX-DR352).

**Approach:** Thêm bottom-sheet S19 "Xuất" (định dạng Excel/CSV, khoảng Kỳ đang xem/Toàn bộ dữ liệu/Tuỳ chọn) mở từ Báo cáo, menu ⋮ của Sổ và Cài đặt › Dữ liệu. File tạo trên máy bằng hàm Dart thuần từ `LedgerSnapshot` của `LedgerStore` duy nhất, mã hoá CSV/`.xlsx` thuần Dart (tự viết SpreadsheetML trên package `archive`, không dùng package `excel`), rồi đưa qua một port chia sẻ file: Android mở bảng chia sẻ hệ thống, web tải file về máy. Thêm "Xuất ra file" cạnh "Bỏ" ở "Không đồng bộ được" và ở màn rời Hộ.

## Boundaries & Constraints

**Always:**
- Nguồn dữ liệu: chỉ `LedgerSnapshot` mà màn đang đọc (`bookSnapshotProvider`), không query Firestore riêng; chạy được khi offline. Chỉ Giao dịch có `ledgerVisibility(...).isShown` và `occurredOn` trong khoảng (Toàn bộ dữ liệu = không lọc ngày). Tài khoản tiền và Danh mục: mọi bản chưa xoá (`deletedAt == null`, kể cả bản ẩn), không lọc theo khoảng, theo thứ tự `liveGroupsInOrder`/`liveAccountsInOrder` và thứ tự Danh mục sẵn có.
- Riêng tư (D-3, FR-13): một bên `PrivateFundOf` của Chuyển khoản ghi đúng chữ "Quỹ riêng" (khoá ARB mới `exportPrivateFund`), không tên, không ID. Không bao giờ có cột Quỹ.
- Bảng Giao dịch, đúng thứ tự cột (tên cột theo Ngôn ngữ giao diện): Ngày · Giờ · Loại · Số tiền · Tiền tệ · Tài khoản tiền · Tài khoản tiền đích · Tỷ giá · Số tiền đích · Phí · Danh mục · Danh mục con · Ghi chú · Tag · Điều chỉnh số dư · Người ghi · ID. Đây là bộ cột chuẩn Epic 9 dùng lại; 13 cột đầu theo FR-57, 4 cột sau là phần thêm.
  - Ngày = `occurredOn`; Giờ = `occurredAt` đổi sang giờ máy, `HH:mm` (không bao giờ suy ra ngày từ `occurredAt`). Thứ tự hàng: `compareByOccurrence` (cũ trước).
  - Loại: "Thu"/"Chi"/"Chuyển khoản nội bộ" (`bookKindIncome`/`bookKindExpense`/`bookTransferTag`). Số tiền: số có dấu như đã lưu (Thu/Chi âm giữ âm), đơn vị chính theo `minorDigitsOf` (VND 0 chữ số, khác 2). Tiền tệ: mã ISO 4217 của `amount`.
  - Tài khoản tiền: Thu/Chi = Tài khoản tiền; Chuyển khoản = bên nguồn, Tài khoản tiền đích = bên đích. Tỷ giá = `fxToMain` nguyên chuỗi (trống khi `null`). Số tiền đích = `toAmount` (trống khi `null`).
  - Phí: phí của Chuyển khoản (`shownFeesOf`) nằm ở cột Phí của hàng Chuyển khoản, không có hàng riêng; phí hiện mà Chuyển khoản của nó không ra file (khác khoảng/không hiện) là một hàng Chi bình thường.
  - Danh mục/Danh mục con: Danh mục có `parentId` → cha ở Danh mục, nó ở Danh mục con; cấp 1 → Danh mục con trống; Chuyển khoản → cả hai trống. Tag nối bằng ", ". Điều chỉnh số dư = "Có" (`exportYes`) khi `origin == adjustment`, ngược lại trống. Người ghi = `createdBy` qua cùng quy tắc `BookLabels.memberName` (không có trong map → "Thành viên cũ", tên null → "Chưa đặt tên"). ID = ID Giao dịch.
  - Tài khoản tiền/Danh mục không có trong snapshot: ghi ID thô (để không mất dữ liệu).
- Bảng Tài khoản tiền: Tên · Loại (`accountTypeLabel`, gồm "Quỹ") · Nhóm (tên nhóm, trống khi không nhóm) · Tiền tệ · Số dư ban đầu · Tính vào tổng ("Có"/trống) · Ẩn ("Có"/trống) · ID. Không xuất số dư hiện tại.
- Bảng Danh mục: Tên · Loại (Thu/Chi, `categoryKindIncome`/`categoryKindExpense`) · Danh mục cha (tên, trống với cấp 1) · Ẩn · ID.
- `.xlsx`: một workbook, sheet theo thứ tự Giao dịch · Tài khoản tiền · Danh mục · Thông tin (tên sheet theo ngôn ngữ, ≤ 31 ký tự). Sheet Thông tin: hàng "Phiên bản định dạng" = `1` (hằng `exportFormatVersion`), "Khoảng" = nhãn khoảng, "Thời điểm xuất" = giờ máy `dd/MM/yyyy HH:mm`. Hàng 1 mỗi sheet là tiêu đề (đậm). Chữ là ô `inlineStr` (không bao giờ là công thức); số tiền là ô số (định dạng `#,##0` hoặc `#,##0.00` theo số chữ số); Ngày là ô ngày thật (serial từ 1899-12-30, `numFmtId` 14). XML escape `& < > " '`, bỏ ký tự điều khiển không hợp lệ trong XML 1.0.
- CSV: ba file (Giao dịch, Tài khoản tiền, Danh mục) chia sẻ cùng lúc. UTF-8 có BOM, dấu phẩy, xuống dòng CRLF, trích dẫn RFC 4180 (ô có `,` `"` CR LF thì bọc `"` và nhân đôi `"`). Ngày `YYYY-MM-DD`, số tiền dạng `-392000`/`12.50` (dấu chấm thập phân, không phân cách nghìn). Ô chữ bắt đầu bằng `=` `+` `-` `@` tab hoặc CR được thêm `'` ở đầu (chống chèn công thức); ô số không bị đổi.
- Tên file kỹ thuật, ASCII: `ourmoney-<YYYY-MM-DD>_<YYYY-MM-DD>` cho khoảng, `ourmoney-all-<hôm nay YYYY-MM-DD>` cho Toàn bộ; `.xlsx`, hoặc `-transactions.csv`/`-accounts.csv`/`-categories.csv`. File "Xuất ra file" của outbox: `ourmoney-unsynced-<hôm nay>.xlsx`. MIME: `application/vnd.openxmlformats-officedocument.spreadsheetml.sheet`, `text/csv`.
- S19 (DESIGN `bottom-sheet`, qua `showAppModalBottomSheet` + `PickerSheetFrame`, tiêu đề "Xuất" + "Đóng"): nhóm "Định dạng" Excel (.xlsx) (mặc định) / CSV, nhóm "Khoảng" Kỳ đang xem (mặc định, dòng phụ là nhãn khoảng) / Toàn bộ dữ liệu / Tuỳ chọn (mở `showDateRangePicker` cùng giới hạn `bookRangeFirstDate`/`bookRangeLastDate`; huỷ thì giữ lựa chọn cũ; chọn xong dòng phụ là khoảng đã chọn); lựa chọn đang chọn có dấu check (không chỉ màu). Một nút chính: "Xuất Excel · 05/11 – 04/12/2026" / "Xuất CSV · Toàn bộ dữ liệu" (cùng năm: `formatDayMonth` – `formatDay`; khác năm: `formatDay` – `formatDay`; en "Export CSV · Nov 5 – Dec 4, 2026").
- Kỳ đang xem: Báo cáo truyền `reportsViewProvider.range`; Sổ và Cài đặt truyền `bookViewProvider.range`.
- Trạng thái: đang tạo → nút chính thay bằng `LinearProgressIndicator` không xác định + "Đang tạo file…", các lựa chọn bị khoá; lỗi (mã hoá ném lỗi hoặc port trả thất bại) → "Không tạo được file" + nút "Thử lại" (chạy lại đúng lựa chọn đó); thành công (kể cả người dùng đóng bảng chia sẻ) → đóng S19. Mọi vai trò dùng được (Người xem có Xuất).
- Điểm vào: `DestinationPage` có thêm tham số `actions` (hiện cuối `AppTopBar` ở compact/medium, cuối hàng tiêu đề ở expanded; không truyền thì giao diện như cũ). Báo cáo: `IconButton` "Xuất" (key `reports-export`). Sổ: nút ⋮ (key `book-more`, tooltip "Thêm") mở menu có mục "Xuất" (key `book-export`). Cài đặt: mục mới "Dữ liệu" (trước mục Tài khoản) với hàng "Xuất Excel, CSV" (key `settings-export`). Chỉ hiện khi có Hộ đang mở.
- "Xuất ra file": ở `RefusedChangeCard` (key `sync-review-export-<writeId>`, cạnh "Bỏ") xuất `RejectedChange.transactions` của thẻ; ở màn rời Hộ (`_Notice`, key `household-exit-export`, cạnh nút Bỏ, chỉ khi còn thay đổi chờ hoặc bị từ chối) xuất mọi Giao dịch chưa đồng bộ của Hộ đó qua method mới `PendingChangesRepository.unsyncedTransactionsOf(householdId)` (chờ + bị từ chối, như máy đã ghi; không bao giờ ném). Cả hai: một file `.xlsx` chỉ có sheet Giao dịch, không lọc theo `ledgerVisibility`, thêm cột cuối "Đã xoá" ("Có" khi `deletedAt != null`); nhãn tra theo snapshot đang có (màn rời Hộ không còn snapshot → `LedgerSnapshot()` rỗng, nên Tài khoản tiền/Danh mục là ID thô). Lỗi → SnackBar "Không tạo được file". Xuất không bỏ thay đổi nào; "Bỏ" vẫn như cũ.
- Mọi chuỗi giao diện và tên cột/sheet chỉ qua ARB `vi` + `en` (mỗi khoá có `@key` mô tả, placeholder đầy đủ). `domain/` thuần Dart; chỉ `lib/services/impl/` và `lib/app/` import `share_plus`. `toString` của kiểu mới không chứa số tiền, ghi chú hay tên. Analytics/log không mang nội dung file.

**Never:**
- Không dùng package `excel`, `syncfusion_*`, `file_saver`, `path_provider` trực tiếp; không gửi dữ liệu lên máy chủ; không lưu file vào bộ nhớ app lâu dài.
- Không xuất Giao dịch đã xoá/thuộc Tài khoản tiền đã xoá trong S19; không xuất tên chủ Quỹ riêng của người khác; không tính và ghi số dư/tổng.
- Không làm JSON (Story 5.2), Nhập/file mẫu nhập (Epic 9), Trả góp/cài đặt thẻ (Epic 7), Ghi chú theo ngày (Epic 11), mục "Chọn" của menu ⋮, xuất theo bộ lọc tìm kiếm của Sổ (chỉ theo khoảng).
- Không sửa `.github/`; không chạy test trên `dev`/`prod`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Excel theo Kỳ | Kỳ 05/11–04/12/2026, Thu, Chi âm, Chuyển khoản có phí, điều chỉnh | 1 file `.xlsx` 4 sheet; Chuyển khoản một hàng có Phí; Chi âm giữ dấu; điều chỉnh "Có" | — |
| CSV Toàn bộ | mọi Giao dịch hiện | 3 file CSV có BOM, tên `ourmoney-all-<hôm nay>-*.csv` | — |
| Quỹ riêng người khác | Chuyển khoản `to: PrivateFundOf(m2)` | Tài khoản tiền đích = "Quỹ riêng" | — |
| Đã xoá | Giao dịch xoá mềm, phí của Chuyển khoản đã xoá, Giao dịch của Tài khoản tiền đã xoá | không có trong file | — |
| Khoảng trống | không Giao dịch nào trong khoảng | file vẫn tạo: sheet Giao dịch chỉ có tiêu đề; Tài khoản tiền, Danh mục đầy đủ | — |
| Ký tự đặc biệt | ghi chú `=SUM(A1)`, `a,"b"`, xuống dòng, `<&>` | CSV: `'=SUM(A1)`, `"a,""b"""`; xlsx: chữ nguyên văn, XML hợp lệ | — |
| USD | 12,50 USD, `fxToMain` "25000" | Số tiền 12.50 (ô số 2 chữ số), Tỷ giá 25000 | — |
| Mã hoá/chia sẻ lỗi | port trả thất bại hoặc ném | S19 hiện "Không tạo được file" + "Thử lại" | Thử lại chạy lại |
| Offline | không mạng | xuất bình thường | — |
| Outbox Hộ đã rời | 2 thay đổi chờ, 1 bị từ chối | `.xlsx` sheet Giao dịch 3 hàng, Tài khoản tiền là ID, có cột "Đã xoá" | lỗi → SnackBar |

</intent-contract>

## Code Map

- `lib/domain/ledger/ledger_rules.dart` -- `LedgerSnapshot` (L17: `accounts`, `transactions`, `accountGroups`, `categories`, `account(id)`, `category(id)`, `accountGroup(id)`, gồm cả bản đã xoá), `ledgerVisibility` (L143). Chỉ đọc.
- `lib/domain/transactions/transaction.dart` -- sealed `Transaction` (`Income`/`Expense` có `account`, `categoryId`; `Expense.feeOf`; `Transfer` có `from`/`to`/`toAmount`), `TransactionOrigin.adjustment`, `compareByOccurrence` (L172). `account_ref.dart`: `Owned`/`PrivateFundOf`.
- `lib/domain/transactions/transfer_fee.dart` -- `shownFeesOf(snapshot)`; cách ghép phí như `bookDays`/`_entryOf` trong `lib/domain/reports/book_days.dart` (L109).
- `lib/domain/money/money.dart` -- `Money(minor, currency)`, `minorDigitsOf` (L31).
- `lib/domain/accounts/account.dart`, `account_group.dart`, `account_layout.dart` (`liveGroupsInOrder` L125, `liveAccountsInOrder` L150); `lib/domain/categories/category.dart`, `category_layout.dart` (thứ tự Danh mục, `categoryLabel` L224).
- `lib/domain/period/day_range.dart` (`DayRange`), `day_format.dart` (`formatDay`, `formatDayMonth`), `calendar_day.dart` (`iso`).
- `lib/presentation/book/book_labels.dart` -- `BookLabels.memberName` (L105–112), `kindOf`; `lib/presentation/accounts/account_type_labels.dart` (`accountTypeLabel`). Dùng để dựng `ExportLabels` từ `AppLocalizations`.
- `lib/presentation/book/book_providers.dart` -- `bookSnapshotProvider` (L685), `memberNamesProvider` (L715), `bookViewProvider` (L514, `.range`, `.today`). `lib/presentation/reports/reports_providers.dart` -- `reportsViewProvider` (L453, `.range`).
- `lib/presentation/book/book_period_selector.dart` -- `_chooseRange` (L288) dùng `showDateRangePicker` với `bookRangeFirstDate`/`bookRangeLastDate` (L23/26), `bookRangeText` (L29): tách phần chọn ngày thành hàm public `pickDayRange` để S19 dùng lại.
- `lib/presentation/theme/motion.dart` -- `showAppModalBottomSheet` (L157); `lib/presentation/record/record_pickers.dart` -- `PickerSheetFrame` (L54), `pickerSheetConstraintsOf`; `lib/presentation/settings/settings_choice_row.dart` -- hàng chọn có check.
- `lib/presentation/shell/destination_page.dart` -- `DestinationPage` (thêm `actions`); `lib/presentation/shell/app_top_bar.dart` -- `AppTopBar` (thêm `actions`).
- `lib/presentation/reports/reports_screen.dart` -- `DestinationPage` của Báo cáo; `lib/presentation/book/book_screen.dart` -- của Sổ; ví dụ menu: `PopupMenuButton` ở `lib/presentation/accounts/money_accounts_screen.dart` L395.
- `lib/presentation/settings/settings_screen.dart` -- `_SettingsContent` (L62), `_SectionHeading` (L171), mục Tài khoản (L126).
- `lib/app/providers.dart` -- mẫu `TextSharer`/`textSharerProvider` (L336–356) cho port mới; `appLanguageProvider` (L496), `appTodayProvider` (L418), `appClockProvider` (L412); `lib/app/bootstrap.dart` (~L282) nơi override service thật.
- `lib/services/impl/home_screen_hint/` -- mẫu export có điều kiện stub/web (`dart:js_interop`) cho impl tải file trên web.
- `lib/presentation/sync/sync_review_screen.dart` -- `RefusedChangeCard` (L169), nút "Bỏ" (L349, `Wrap`); `lib/domain/sync/sync_issues.dart` -- `RejectedChange.transactions` (L114).
- `lib/domain/sync/pending_changes_repository.dart` -- port (thêm `unsyncedTransactionsOf`); `lib/data/firestore/outbox/ledger_outbox.dart` -- `rejectedChangeOf` (L972) giải mã `PlannedWrite` thành `Transaction`: tách phần đọc Giao dịch để dùng cho cả entry đang chờ; `lib/data/memory/memory_pending_changes_repository.dart`, `test/presentation/auth/sign_out_dialog_test.dart` -- các bản implement khác cần method mới.
- `lib/presentation/household/household_exit_gate.dart` -- `_Notice` (L115, nút L187); `household_exit_controller.dart` (`householdId`).
- `lib/l10n/app_vi.arb` (template, có `@key`), `lib/l10n/app_en.arb`; `test/l10n/arb_keys_test.dart` kiểm khớp khoá.
- `pubspec.yaml` -- thêm `archive: 4.7.1` (dependencies, đang là transitive trong `pubspec.lock`), `cross_file` nếu cần import `XFile` trực tiếp (pin bản trong lock), `xml: 7.1.0` (dev_dependencies, để test đọc lại xlsx).
- Test: `test/support/ledger_fixtures.dart` (`account()`, `income()`, `expense()`, `fee()`, `transfer()`, `vnd()`, `usd()`), `test/support/book_harness.dart` (`TestLedger`, `pumpBook`), `test/support/shell_harness.dart` (`pumpShell` overrides L71–105), `test/support/sync_issues_fixtures.dart`; `integration_test/app_test.dart` (`_reports` L5227 gọi ở L967, override `textSharerProvider` L318, `takeScreenshot`).

## Tasks & Acceptance

**Execution:**
- `pubspec.yaml` -- thêm `archive: 4.7.1`, (nếu cần) `cross_file`, dev `xml: 7.1.0`, pin đúng bản đã resolve -- thư viện zip thuần Dart còn bảo trì thay package `excel`.
- `lib/domain/import_export/export_table.dart` -- `ExportCell` sealed (text, number từ `Money`, date từ `CalendarDay`, empty), `ExportTable(key, title, headers, rows)`, `ExportFile(name, mimeType, Uint8List bytes)`, `exportFormatVersion = 1` -- mô hình chung cho CSV/xlsx và Story 5.2/Epic 9.
- `lib/domain/import_export/ledger_export.dart` -- `ExportLabels` (chuỗi thuần + `memberName` callback), `ledgerExportTables(snapshot, {DayRange? range, labels, toLocal})` → 3 bảng; `unsyncedTransactionsTable(transactions, snapshot, labels)` -- mọi quy tắc cột/hàng ở Boundaries.
- `lib/domain/import_export/csv_encoder.dart` -- `encodeCsv(ExportTable)` → bytes UTF-8 BOM, RFC 4180, chống chèn công thức.
- `lib/domain/import_export/xlsx_encoder.dart` -- `encodeXlsx(List<ExportTable>, {infoRows})` → bytes `.xlsx` hợp lệ (`[Content_Types].xml`, `_rels/.rels`, `xl/workbook.xml`, `xl/_rels/workbook.xml.rels`, `xl/styles.xml`, `xl/worksheets/sheetN.xml`) qua `archive` `ZipEncoder`.
- `lib/domain/import_export/export_files.dart` -- `exportFileName(...)` và `buildExportFiles(format, tables, range, today, ...)` → `List<ExportFile>` -- tên file, MIME.
- `lib/services/file_sharer.dart` + `lib/services/impl/file_sharer/{file_sharer.dart,file_sharer_stub.dart,file_sharer_web.dart}` -- port `FileSharer.share(List<ExportFile>) → Future<bool>`; stub/Android: `SharePlus.instance.share(ShareParams(files: XFile.fromData…, fileNameOverrides…))`, mọi kết quả của bảng đã mở là `true`, ném → `false`; web: Blob + `URL.createObjectURL` + thẻ `a download` cho từng file rồi `revokeObjectURL`.
- `lib/app/providers.dart` -- `fileSharerProvider` (keepAlive) trả `createFileSharer()` của `lib/services/impl/file_sharer/file_sharer.dart` (export có điều kiện stub/web), như `textSharerProvider`; test và integration test override nó.
- `lib/presentation/import_export/export_labels.dart` -- dựng `ExportLabels` từ `AppLocalizations` + `memberNamesProvider`; `export_range_text.dart` -- nhãn khoảng cho nút chính.
- `lib/presentation/import_export/export_controller.dart` -- `@riverpod` notifier trạng thái idle/working/failed; `run(format, rangeChoice)` đọc snapshot, dựng bảng, mã hoá (sau một frame để spinner hiện), gọi `fileSharer`; `exportUnsynced(...)` cho hai điểm "Xuất ra file".
- `lib/presentation/import_export/export_sheet.dart` -- widget S19 + `showExportSheet(context, {required DayRange viewedRange})`.
- `lib/presentation/book/book_period_selector.dart` -- tách `pickDayRange(context, {initial, today})` public; `_chooseRange` gọi nó (hành vi không đổi).
- `lib/presentation/shell/destination_page.dart`, `app_top_bar.dart` -- tham số `actions`.
- `lib/presentation/reports/reports_screen.dart`, `lib/presentation/book/book_screen.dart`, `lib/presentation/settings/settings_screen.dart` -- ba điểm vào.
- `lib/domain/sync/pending_changes_repository.dart`, `lib/data/firestore/outbox/ledger_outbox.dart`, `lib/data/memory/memory_pending_changes_repository.dart` (+ fake trong `test/presentation/auth/sign_out_dialog_test.dart`) -- `unsyncedTransactionsOf`.
- `lib/presentation/sync/sync_review_screen.dart`, `lib/presentation/household/household_exit_gate.dart` -- nút "Xuất ra file".
- `lib/l10n/app_vi.arb`, `lib/l10n/app_en.arb` -- mọi khoá mới (`export*`, `settingsDataHeading`, `settingsExportRow`, `bookMore`, …).
- `test/domain/import_export/ledger_export_test.dart` -- mọi hàng của I/O Matrix (trừ UI), thứ tự cột/hàng, phí ghép/không ghép, Danh mục con, ID thô, Quỹ riêng, Giờ không đổi Ngày.
- `test/domain/import_export/csv_encoder_test.dart`, `xlsx_encoder_test.dart` -- BOM, CRLF, trích dẫn, chống công thức; xlsx giải nén bằng `archive` + parse bằng `xml`: đủ part, tên sheet, ô inlineStr/số/ngày đúng, ký tự đặc biệt, style.
- `test/presentation/import_export/export_sheet_test.dart` -- mặc định, đổi định dạng/khoảng, nhãn nút vi/en, Tuỳ chọn, đang tạo, lỗi + Thử lại, thành công đóng sheet, Người xem dùng được (fake `FileSharer` giữ file).
- `test/presentation/{reports,book,settings,sync,household}/…_test.dart`, `test/presentation/shell/` -- điểm vào mở S19; "Xuất ra file" gọi sharer với đúng Giao dịch; `DestinationPage` không `actions` không đổi; cập nhật golden bị ảnh hưởng (`--update-goldens`).
- `test/data/firestore/outbox/…_test.dart` -- `unsyncedTransactionsOf` trả Giao dịch chờ + bị từ chối của đúng Hộ, `pf:` thành `PrivateFundOf`.
- `integration_test/app_test.dart` -- override `fileSharerProvider` giữ file; luồng `_export` sau `_reports`: Sổ ⋮ → Xuất (screenshot), chọn CSV, nút chính → 3 file, tiêu đề tiếng Việt, số hàng Giao dịch = số Giao dịch hiện trong khoảng tính từ `ledgerStoreProvider` (phí không thành hàng riêng); Báo cáo → Xuất Excel → giải nén được, 4 sheet (screenshot); Cài đặt › Dữ liệu mở S19.

**Acceptance Criteria:**
- Given Người xem đang xem Sổ, when chạm ⋮ › Xuất, chọn CSV và chạm "Xuất CSV · 05/11 – 04/12/2026", then 3 file CSV của Kỳ đó được đưa tới bảng chia sẻ (Android) hoặc tải về (web) và S19 đóng.
- Given S19 mở từ Báo cáo với khoảng báo cáo khác Kỳ của Sổ, when chạm nút chính với "Kỳ đang xem", then file dùng khoảng của Báo cáo.
- Given app tiếng Anh, when xuất Excel, then tên sheet và tên cột là tiếng Anh, nút "Export Excel · Nov 5 – Dec 4, 2026".
- Given thẻ "Không đồng bộ được" hoặc màn rời Hộ còn thay đổi, when chạm "Xuất ra file", then một `.xlsx` chứa đúng các Giao dịch đó được chia sẻ và không thay đổi nào bị bỏ.
- Given toàn bộ thay đổi, when chạy kiểm tra như CI, then format, analyze, check_imports, `flutter test` và automation test Android đều qua.

## Spec Change Log

## Review Triage Log

## Design Notes

- **Thư viện `.xlsx`:** tự viết SpreadsheetML tối thiểu trên `archive` (thuần Dart, đã có trong lock, còn bảo trì) thay vì `excel` (ngừng từ 8/2024). Writer nhỏ, kiểm soát được kiểu ô và escape; Epic 9 thêm reader cùng chỗ (`archive` + `xml`).
- **CSV ba file:** CSV chỉ chứa một bảng mà AC đòi cả Tài khoản tiền và Danh mục kèm cài đặt; ba file chia sẻ cùng lúc giữ mỗi file mở đúng trong bảng tính. Sheet "Thông tin" (phiên bản định dạng) chỉ có trong xlsx, vì file mẫu nhập Epic 9 là xlsx.
- **Phí ở cột Phí:** khớp FR-57 (file mẫu có cột phí) và Sổ (không có hàng "Phí" riêng); vẫn đủ dữ liệu phí.
- **Web tải file, Android chia sẻ:** Web Share trên Chrome desktop mở hộp chia sẻ của hệ điều hành, không lưu được; tải về là "lưu về máy" đúng nghĩa.
- **Outbox xuất `.xlsx` không qua S19:** không có khoảng để chọn; `.xlsx` cùng bộ cột nên sau này nhập lại được (Epic 9).

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: `check_imports: OK`
- `flutter test` -- expected: mọi test qua
- `flutter test integration_test --flavor dev` (Emulator đang chạy, thiết bị Android) -- expected: qua
- `npm --prefix functions test` và `npm --prefix test/rules test` -- expected: qua (không đổi Rules/Functions, chạy để chắc)
