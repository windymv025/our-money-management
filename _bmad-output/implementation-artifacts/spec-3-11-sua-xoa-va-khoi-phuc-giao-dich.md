---
title: 'Story 3.11: Sửa, xoá và khôi phục Giao dịch'
type: 'feature'
created: '2026-12-01'
baseline_revision: '7e0f5fba0850f3f12cadf7571d641e0867890135'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-10-so-theo-ngay-va-chi-tiet-giao-dich.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** S12 có nút Sửa/Xoá nhưng tắt; chưa có use case sửa/xoá/khôi phục Thu/Chi, S11 chưa mở được ở chế độ sửa, chưa có Thùng rác (S33) — ghi sai thì không sửa được, xoá thì không lấy lại được.

**Approach:** Domain thêm use case cập nhật/xoá mềm/khôi phục Thu/Chi (Chuyển khoản dùng lại use case 3.9) + hàm thuần cho Thùng rác (hạn 30 ngày); S11 thêm chế độ sửa (giá trị hiện tại, `write_op = update`, không đụng bản nháp ghi mới); S12 bật Sửa/Xoá (xác nhận, đóng, tiêu điểm hàng kế tiếp, snackbar); thêm S33 `Hộ › Thùng rác` (desktop: Cài đặt › Thùng rác). Rules không đổi (đã có "xoá thắng sửa" và hạn khôi phục 30 ngày), chỉ thêm test Rules cho xoá có `edited_at` cũ hơn.

## Boundaries & Constraints

**Always:**
- **Domain `lib/domain/transactions/transaction_use_cases.dart`:**
  - `UpdateTransaction.call({snapshot, required Transaction before, required TransactionDraft draft})` cho Thu/Chi: `InvalidDataFailure` (không ghi gì) khi `before` là Chuyển khoản hoặc đã xoá (`deletedAt != null`), `draft.kind != before.kind` (`kind` bất biến, spine AD-12), số tiền 0 hoặc khác tiền tệ Tài khoản tiền, Tài khoản tiền không pickable **trừ khi** là tài khoản hiện tại (`Owned`) chưa xoá, Danh mục không pickable theo loại **trừ khi** bằng `before.categoryId`. `after = before.copyWith(...)` giữ `id`, `origin`, `feeOf`, `createdBy/createdAt`, `fxToMain` (bỏ khi đổi tiền tệ); ghi chú trim, Tag `normalizeTags`. Ghi `LedgerOperation(TransactionChange.update(before:, after:))` (writer tự đóng dấu `updatedBy/editedAt` và mục `history`).
  - `DeleteTransaction` (Thu/Chi): `InvalidDataFailure` khi Chuyển khoản hoặc đã xoá; ghi `TransactionChange.delete`.
  - `RestoreTransaction` (Thu/Chi): `InvalidDataFailure` khi chưa xoá hoặc `!canRestore(tx, now)`; ghi `TransactionChange.restore`. `RestoreTransfer` (transfer_use_cases.dart) thêm tham số `required DateTime now` và cùng kiểm hạn.
  - `TransactionUseCases` thêm `update`, `delete`, `restore`, giữ `updateTransfer/deleteTransfer/restoreTransfer`.
  - `bool canChangeTransaction(Transaction tx, String uid)`: false khi một phía là `PrivateFundOf` và `tx.createdBy != uid` (Rules `creatorIfFundAlias`); dùng để ẩn Sửa/Xoá/Khôi phục.
- **Domain Thùng rác `lib/domain/transactions/trash.dart` (mới, thuần):** `const restoreWindow = Duration(days: 30)`; `bool canRestore(Transaction tx, DateTime now)` = `deletedAt != null && now < deletedAt + restoreWindow`; `int restoreDaysLeft(Transaction tx, DateTime now)` = số ngày làm tròn lên của `deletedAt + 30 ngày − now` (vừa xoá → 30, còn 1 giờ → 1). `List<TrashEntry> trashEntries(LedgerSnapshot snapshot, {required DateTime now})`: `TrashEntry {Transaction transaction; Expense? fee; int daysLeft}`, chỉ Giao dịch đã xoá còn `canRestore`; khoản phí có `feeOf` trỏ tới Chuyển khoản **có trong snapshot** không thành dòng riêng — gắn vào `fee` của Chuyển khoản khi phí bị xoá cùng lúc (`fee.deletedAt == transfer.deletedAt`), còn phí bị bỏ bởi lần sửa trước thì không liệt kê; phí mồ côi là dòng Chi thường. Thứ tự `deletedAt` giảm dần, rồi `id` giảm dần. Đồng hồ: `deletedAt` do writer đóng dấu bằng giờ máy (= `edited_at` của lần xoá); Rules đo 30 ngày từ `server_updated_at` nên hạn ở máy không bao giờ dài hơn hạn máy chủ.
- **S11 chế độ sửa (`record_form_screen.dart`, `open_record_form.dart`, `router.dart`):**
  - `RecordFormScreen(kind:, panel:, transactionId: String?)`; `openEditForm(context, {required String transactionId, FocusNode? returnFocus})`: expanded → panel như `RecordFormPanel` (tiêu đề/semantics "Sửa Giao dịch"); compact/medium → `context.push(AppRoutes.editTransaction(id))`, route gốc `'/transaction/edit/:transactionId'` (cạnh `newTransactionPath`, không bottom-nav).
  - Khởi tạo từ Giao dịch trong `ledgerStoreProvider` một lần: loại, biểu thức số tiền từ `amount` (số âm có `−` đầu, đúng dấu thập phân theo ngôn ngữ), Danh mục, Tài khoản tiền, Nguồn/Đích, Phí (số tiền + Danh mục của phí còn sống, không có → trống), ngày giờ = ngày `occurredOn` + giờ phút của `occurredAt.toLocal()`, ghi chú, Tag. Danh mục/Tài khoản tiền đang ẩn vẫn được giữ (không bị bỏ như nhánh bản nháp). `_initial` = giá trị đầu ⇒ chưa dirty.
  - Bộ chọn loại hiện nhưng khoá (`onSelectionChanged: null`), chú thích `body-sm` "Không đổi được loại khi sửa." ngay dưới.
  - Không đọc, lưu hay xoá `RecordDraft` (bản nháp ghi mới giữ nguyên); `RecordDraftResumer` không bị ảnh hưởng.
  - Lưu: Thu/Chi → `useCases.update`; Chuyển khoản → `useCases.updateTransfer`. Nếu người dùng không đổi ngày giờ thì giữ nguyên `occurredOn` và `occurredAt` cũ (không suy lại). Sau Lưu: form đóng, snackbar như ghi mới (`recordSaved` / `recordSavedOffline`), tiêu điểm về nút Sửa của S12.
  - Lý do tắt Lưu thêm: Giao dịch không còn hoặc đã xoá (máy khác xoá khi đang sửa — xoá thắng) → "Giao dịch này đã bị xoá"; Chuyển khoản có phí cũ đã bị bỏ mà người dùng nhập phí → "Không thêm lại được phí đã bỏ. Xoá Chuyển khoản này rồi ghi lại." (giới hạn của `UpdateTransfer`).
  - Bỏ khi dirty → hộp thoại "Bỏ thay đổi?" + `discardChangesBody`; không dirty → đóng ngay.
- **S12 (`transaction_detail.dart`, `open_transaction_detail.dart`):**
  - Sửa/Xoá bật khi `canRecord && canChangeTransaction(tx, uid)` (ẩn khi không). Sửa → `openEditForm(returnFocus: nút Sửa)`.
  - Xoá → `ConfirmDialog` tiêu đề "Xoá Giao dịch này?", thân "Giao dịch sẽ vào Thùng rác và khôi phục được trong 30 ngày." (Chuyển khoản có phí: thêm " Phí đi kèm cũng bị xoá."), nút "Huỷ" (tiêu điểm đầu, `autofocus`) và "Xoá" màu `error`. Xác nhận → `useCases.delete` / `deleteTransfer`; Ok → S12 đóng trả kết quả `TransactionDetailResult.deleted` + snackbar "Đã chuyển Giao dịch vào Thùng rác." (key `transaction-deleted-snackbar`); Err → snackbar `failureMessage`, S12 ở lại.
  - `showTransactionDetail` trả `Future<TransactionDetailResult?>` (panel: `Navigator.pop(result)`; route: `context.pop(result)`). Khi kết quả là `deleted`, không trả tiêu điểm về `returnFocus`; nơi gọi đưa tiêu điểm tới hàng kế tiếp (hàng ngay sau trong thứ tự hiển thị), hoặc hàng trước nếu đã là hàng cuối, hoặc không còn hàng → tiêu điểm vào tiêu đề/empty state của màn: S13 (danh sách phẳng của `bookView`, kể cả qua ranh giới ngày), Home "gần đây", S14 (đã chọn theo ID → giữ đúng luật này, có test), S33 không mở S12.
  - Giao dịch đã xoá (đang mở S12 khi máy khác xoá, hoặc link) còn `canRestore`: `EmptyState` "Giao dịch này đã bị xoá" / "Khôi phục được trong Thùng rác, còn {days} ngày." + nút "Mở Thùng rác" (`context.go(AppRoutes.trash)`, đóng panel trước). Không tìm thấy / quá hạn: giữ "Giao dịch này không còn trong Sổ" như 3.10.
- **S33 Thùng rác (`lib/presentation/trash/trash_screen.dart` mới):** `AppDestination.trash('/household/trash', Icons.delete_outline, Icons.delete)` với `label` "Thùng rác"/"Trash"; `householdHubItems` thêm `trash` giữa `categories` và `settings` (UX-DR121); không phải sidebar item, `sidebarDestinationFor('/household/trash')` chọn `settings`; expanded: màn Cài đặt có `HubLinkRow(destination: AppDestination.trash)` (EXPERIENCE "Settings › Trash"). Router: arm `AppDestination.trash => trashBody`.
  - Nội dung: một câu đầu `body-md` `onSurfaceVariant` "Giao dịch đã xoá nằm ở đây 30 ngày; trong thời gian đó khôi phục được." rồi danh sách lười (`ListView.builder`) các `TrashEntry`: mỗi dòng thẻ như `transaction-row` (icon Danh mục, tiêu đề Danh mục hai cấp hoặc "Nguồn → Đích", ghi chú, meta "Tài khoản tiền • Người tạo • ngày" — ngày `formatDay(occurredOn)`, `MoneyText` + dòng phụ phí, dùng lại nhãn của `book_labels.dart`), thêm dòng `body-sm` "Còn {days} ngày để khôi phục" (plural ARB) và nút `TextButton` "Khôi phục" (key `trash-restore-<id>`) chỉ khi `canRecord && canChangeTransaction`. Dòng là một node đọc câu UX-DR306 + ", còn N ngày để khôi phục"; nút Khôi phục là node riêng có nhãn "Khôi phục <câu ngắn: loại + số tiền>".
  - Khôi phục → `useCases.restore` / `restoreTransfer(now: appClock())`; Ok → snackbar "Đã khôi phục Giao dịch." (key `trash-restored-snackbar`), dòng rời danh sách, tiêu điểm tới nút Khôi phục của dòng kế tiếp (hoặc trước, hoặc empty state); Err → snackbar `failureMessage`.
  - Chưa tải: `BookSkeleton.rows`. Trống: `EmptyState` "Thùng rác trống" / "Giao dịch đã xoá nằm ở đây 30 ngày để bạn khôi phục khi lỡ tay." (UX-DR265, không có nút). Mọi Vai trò xem được; Người xem không có nút Khôi phục. Không có chọn nhiều.
- **Rules:** `firestore.rules` không đổi. `test/rules/ledger.test.ts` thêm: xoá mang `edited_at` **cũ hơn** bản đã lưu được nhận (xoá thắng sửa); sửa sau khi đã xoá bị từ chối dù `edited_at` mới hơn; khôi phục sau đó được nhận (nếu chưa có test tương đương thì thêm, có rồi thì không lặp).
- Chuỗi chỉ qua ARB `vi`/`en` có `@key.description`; key có placeholder → override ở `test/support/long_text_localizations.dart`. Log/Analytics không chứa số tiền, ghi chú, tên. `domain/` thuần Dart (`no_double_test`); presentation không import `data/`.

**Never:**
- Không đổi `LedgerWriter`, DTO, `firestore.rules`, Functions; không thêm package; không xoá cứng, không job dọn Thùng rác (Command sau này); không lưu số ngày còn lại.
- Không làm Lịch sử sửa, dòng "Bản sửa của bạn không được giữ", "N thay đổi cần xem lại", báo lệch giờ (3.12); Sao chép, chọn nhiều, sửa/xoá hàng loạt, khôi phục nhiều dòng (Epic 11); Quỹ riêng có tên / `repin` (Epic 6); đổi loại khi sửa; nút Hoàn tác trong snackbar; vuốt để xoá.
- Không chạy test trên `dev`/`prod`, không deploy, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Sửa Chi | S12 Chi 392.000 "Đi chợ" Ví → Sửa, số tiền 400.000, ghi chú "Chợ sáng", Lưu | S11 tiêu đề "Sửa Giao dịch" điền sẵn mọi trường, loại khoá; sau Lưu doc có `write_op update`, `updated_by` = người sửa, `created_by/created_at/id/kind` giữ; S12 hiện 400.000 và Người sửa cuối mới; snackbar "Đã lưu Chi 400.000 ₫" | — |
| Sửa giữ ngày | Giao dịch `occurredOn` 24/11 nhưng `occurredAt` local là 25/11 00:30 (đổi múi giờ), chỉ sửa ghi chú | `occurredOn`, `occurredAt` không đổi | — |
| Sửa với Danh mục/Tài khoản đã ẩn | Chi thuộc Danh mục ẩn, Tài khoản tiền ẩn | form giữ hai giá trị, Lưu được | Danh mục khác loại / tài khoản khác chưa pickable → `InvalidDataFailure` |
| Sửa Chuyển khoản | có phí 3.300 → đổi phí 5.000 / xoá trống phí | một batch: Chuyển khoản `update` + phí `update` / phí `delete` | phí cũ đã bỏ + nhập phí → Lưu tắt với lý do |
| Bị xoá khi đang sửa | máy khác xoá lúc S11 sửa đang mở | Lưu tắt, lý do "Giao dịch này đã bị xoá" | — |
| Xoá ở S13 | 3 dòng A, B, C (B giữa) → S12 của B → Xoá → xác nhận | doc B `deleted_at`, `write_op delete`; S12 đóng; tiêu điểm ở C; snackbar "Đã chuyển Giao dịch vào Thùng rác."; tổng ngày/Kỳ trừ B | Huỷ → không ghi, S12 ở lại |
| Xoá hàng cuối | xoá C (cuối) | tiêu điểm ở B; xoá dòng duy nhất → tiêu điểm vào empty state | — |
| Xoá Chuyển khoản có phí | xác nhận | thân hộp thoại có "Phí đi kèm cũng bị xoá."; một batch xoá cả hai | — |
| Thùng rác | B xoá hôm nay, D xoá cách đây 29 ngày 1 giờ, E xoá cách đây 31 ngày | B "Còn 30 ngày để khôi phục", D "Còn 1 ngày…", E không có | — |
| Khôi phục | Chủ hộ/Người ghi bấm Khôi phục ở B | doc `write_op restore`, `deleted_at` null; B về Sổ; snackbar "Đã khôi phục Giao dịch."; Chuyển khoản về cùng phí bị xoá cùng lúc | quá hạn (giữa lúc mở) → `InvalidDataFailure`, snackbar lỗi |
| Người xem | mở S12, Thùng rác | không Sửa/Xoá, không nút Khôi phục; vẫn thấy danh sách | — |
| Thùng rác trống | không có Giao dịch đã xoá còn hạn | "Thùng rác trống" + câu mô tả, không nút | — |
| Xoá thắng sửa | máy A sửa (edited_at T2) sau khi máy B xoá (T1 < T2), hoặc xoá T1 tới máy chủ sau bản sửa T2 | cả hai thứ tự: doc kết thúc đã xoá; bản sửa sau xoá bị Rules từ chối; khôi phục được trong Thùng rác | — |
| S12 đã xoá | S12 đang mở, máy khác xoá | "Giao dịch này đã bị xoá" + "còn N ngày" + "Mở Thùng rác" → S33 | — |
| Riêng tư | Chuyển khoản có phía `PrivateFundOf` của người khác, người xem ≠ người tạo | không Sửa/Xoá/Khôi phục | — |
| 200% / 360 px | vi, en | S11 sửa, S12, S33 không tràn | — |

</intent-contract>

## Code Map

- `lib/domain/transactions/transaction_use_cases.dart` -- `TransactionDraft` L23, `isPickableCategory` L83, `pickableAccount` L101, `RecordTransaction` L121 (khuôn validate/ghi/`_written` L192), `TransactionUseCases` L203 (thêm `update/delete/restore`).
- `lib/domain/transactions/transfer_use_cases.dart` -- `_sideAccount` L114 (khuôn "giữ tài khoản hiện tại"), `_storedFee` L106, `UpdateTransfer` L272 (phí đã xoá + nhập phí → Invalid L309–310), `DeleteTransfer` L353, `RestoreTransfer` L388 (thêm `now` + hạn).
- `lib/domain/ledger/ledger_writer.dart` -- `TransactionChange.update/delete/restore` L84–97 (writer đóng dấu, có `history` cho mọi op ≠ create: `ledger_write_plan.dart` L538); không sửa.
- `lib/domain/ledger/ledger_rules.dart` L99 `ledgerVisibility` (deleted khi `deletedAt` hoặc phí của Chuyển khoản đã xoá); `LedgerSnapshot.transactions` gồm cả bản đã xoá (`ledger_store.dart` L107, L154).
- `lib/domain/reports/book_days.dart` -- `BookEntry`, `bookDays`, `recentEntries`, `bookEntryOf` L156 (khuôn gắn phí cho `trashEntries`).
- `firestore.rules` L383–409 (`validChange`: delete không kiểm `edited_at`, restore 30 ngày từ `server_updated_at`), L466 `creatorIfFundAlias`; `test/rules/ledger.test.ts` L696, L711, L763 (test delete/restore có sẵn).
- `lib/presentation/record/record_form_screen.dart` -- ctor L124, `_Values` L137–147/L246–256, `_readDraft` L235, `_dirty` L260, `_initialize` L263–359, `_persistDraft` L403–418, `_clearDraft`, `_close` L429–454 (`recordDiscardTitle`), `_leave` L456, `_setKind` L467, `_reason` L675–711, `_save` L713–786, `_saved` L790–822 (snackbar `record-saved-snackbar`), build: spinner L836–841, tiêu đề `recordFormTitle` L860, `PopScope` L861, `SegmentedButton` `record-form-kind` L956–982, `FieldError` `record-form-failure` L1112, nút Lưu L1127–1141.
- `lib/presentation/record/open_record_form.dart` -- `openRecordForm` L30 (khuôn mở theo window class + `returnFocus`), `RecordFormPanel` L52–100 (semantics `recordFormTitle` L74).
- `lib/app/router.dart` -- `AppRoutes.newTransactionPath`/`newTransaction` L171–177, route gốc L302–309, `transactionDetail` L184–194, vòng child của tab L352 + switch body L357 (thêm `trash`).
- `lib/presentation/book/transaction_detail.dart` -- `canRecord` L113–116, gone L94–104, nút tắt L226–247 (`transaction-detail-edit`, `transaction-detail-delete`); `open_transaction_detail.dart` L24–55 (`showGeneralDialog<void>`, `context.push<void>`, close ✕ L124).
- `lib/presentation/book/transaction_row.dart` L184 `_focus`, `_open` L198–210; `book_screen.dart` khoá `book-row-<id>` L114–149, `findChildIndexCallback` L131; `book_table.dart` `_tableFocus` L157, `_rowKeys`/`_selectedId` L158–180, `_open` L182, giữ chọn L289–293; `home_body.dart` `_RecentTransactions` L165–218 (`home-recent-<id>`); `book_labels.dart` (nhãn dòng/câu đọc dùng lại cho S33); `book_skeleton.dart` `BookSkeleton.rows`.
- `lib/presentation/shell/app_destination.dart` -- enum L13–51, `label/emptyTitle/emptyBody` switch L103–149, `sidebarDestinationFor` L158; `household/household_hub.dart` L14–21; `settings/settings_screen.dart` (thêm link Thùng rác trên expanded); `shell/destination_page.dart` L157 `HubLinkRow`; khuôn trang con `funds_screen.dart` L29 `fundsBody`, empty L116–125.
- `lib/presentation/common/confirm_dialog.dart` L24–30 (`showDialog<bool>`, nút xoá `TextButton.styleFrom(foregroundColor: ctx.appColors.error)` như `money_accounts_screen.dart` L122–145); `failure_message.dart`; snackbar trực tiếp `ScaffoldMessenger` (khuôn `record_form_screen.dart` L809–821).
- `lib/app/providers.dart` -- `transactionUseCasesProvider`, `ledgerStoreProvider`, `ledgerStateProvider` L770, `appClockProvider` L401, `isOnlineProvider`, `currentHouseholdProvider`, `pendingChangesProvider` L504.
- ARB dùng lại: `commonDelete` L1306, `commonCancel`, `discardChangesBody` L1630, `recordSaved` L2104, `recordSavedOffline`, `transactionDetailGone*` L2620–2625, `transactionDetailEdit`.
- Test: `test/support/record_harness.dart` (`pumpRecord` L119, `seedRecordLedger` L69, `tapShown` L186, `chooseCategory/chooseAccount`, `storedTransactions`, `saveLabel/saveEnabled`, `seedTransferLedger` L268), `shell_harness.dart` `pumpShell`, `ledger_seed.dart`, `fake_household_repository.dart` `testNow`; `test/presentation/record/record_form_screen_test.dart`, `record_transfer_test.dart`; `test/presentation/book/{transaction_detail,book_screen,book_table}_test.dart`; `test/presentation/home/home_body_test.dart`; `test/presentation/layout_stress_test.dart`; `test/presentation/shell/app_destination_test.dart`; `test/domain/transactions/*`.
- `integration_test/app_test.dart` -- luồng chính: `_book` gọi L821 (định nghĩa L3141; L3238–3262 kiểm hai nút tắt → sửa), `_expectHub` L1516 (cứng sáu nhãn hub → thêm "Thùng rác"), `_tap` L1387, `_pumpUntilFound` L1396, `_writeTransactionOnServer` L3362, `_readTransactionWhere` L3422, `_readLedgerDocs` L3443, `takeScreenshot` (`integration_test/support/screenshots.dart`).

## Tasks & Acceptance

**Execution:**
- `lib/domain/transactions/trash.dart` (mới) -- `restoreWindow`, `canRestore`, `restoreDaysLeft`, `TrashEntry`, `trashEntries`.
- `lib/domain/transactions/transaction_use_cases.dart`, `transfer_use_cases.dart` -- `UpdateTransaction`, `DeleteTransaction`, `RestoreTransaction`, `canChangeTransaction`, `RestoreTransfer(now)`, `TransactionUseCases` mở rộng.
- `lib/presentation/record/record_form_screen.dart`, `open_record_form.dart`, `lib/app/router.dart` -- chế độ sửa, `openEditForm`, `AppRoutes.editTransaction`, route gốc.
- `lib/presentation/book/transaction_detail.dart`, `open_transaction_detail.dart` -- bật Sửa/Xoá, xác nhận, `TransactionDetailResult`, trạng thái đã xoá + "Mở Thùng rác".
- `lib/presentation/book/transaction_row.dart`, `book_screen.dart`, `book_table.dart`, `lib/presentation/home/home_body.dart` -- tiêu điểm hàng kế tiếp/trước sau khi xoá.
- `lib/presentation/trash/trash_screen.dart` (mới), `lib/presentation/shell/app_destination.dart`, `household/household_hub.dart`, `settings/settings_screen.dart`, `lib/app/router.dart` -- S33 và lối vào.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- "Sửa Giao dịch"/"Edit transaction", "Không đổi được loại khi sửa.", "Bỏ thay đổi?", lý do Lưu (đã xoá, phí đã bỏ), "Xoá Giao dịch này?", thân xoá (+ phí), "Đã chuyển Giao dịch vào Thùng rác.", "Giao dịch này đã bị xoá", "Khôi phục được trong Thùng rác, còn {days} ngày." (plural), "Mở Thùng rác", "Thùng rác"/"Trash", câu đầu S33, "Còn {days} ngày để khôi phục" (plural), "Khôi phục", nhãn đọc nút Khôi phục, "Đã khôi phục Giao dịch.", "Thùng rác trống" + thân; mọi key có `en` dịch sát nghĩa.
- `test/domain/transactions/transaction_use_cases_test.dart` (+ `trash_test.dart` mới, `transfer_use_cases_test.dart`) -- mọi dòng domain của ma trận: update hợp lệ/không hợp lệ (đổi loại, số 0, khác tiền tệ, đã xoá, Chuyển khoản, Danh mục/Tài khoản ẩn được giữ, giữ `origin/feeOf/createdBy`), delete/restore, hạn 30 ngày ở biên (vừa xoá 30, 29 ngày 23 giờ → 1, đúng 30 ngày → hết), `trashEntries` (thứ tự, phí gắn/bỏ/mồ côi), `canChangeTransaction`; chạy trên `MemoryLedgerWriter` như test 3.8/3.9.
- `test/presentation/record/record_edit_test.dart` (mới) -- điền sẵn Thu/Chi/Chuyển khoản có phí, loại khoá, không dirty khi chưa đổi, "Bỏ thay đổi?", Lưu ghi `update` không đụng bản nháp ghi mới, giữ ngày giờ khi không đổi, lý do tắt (đã xoá, phí đã bỏ), compact route + expanded panel, tiêu điểm về nút Sửa.
- `test/presentation/book/transaction_detail_test.dart`, `book_screen_test.dart`, `book_table_test.dart`, `home_body_test.dart` -- Sửa/Xoá bật theo Vai trò và `canChangeTransaction`, hộp thoại (Huỷ có tiêu điểm đầu, Huỷ không ghi, thân có phí), xoá → S12 đóng + snackbar + tiêu điểm kế tiếp/trước/empty, S12 đã xoá + "Mở Thùng rác".
- `test/presentation/trash/trash_screen_test.dart` (mới) -- danh sách + "Còn N ngày", Khôi phục theo Vai trò, khôi phục → snackbar + tiêu điểm, trống, skeleton, câu đọc; golden light `trash_compact.png` (Windows + Linux qua WSL `Ubuntu`); `test/presentation/shell/app_destination_test.dart` (trash, sidebar chọn Cài đặt), hub test, settings expanded có link; `layout_stress_test.dart` (S11 sửa, S33 ở 200% vi/en 360×800); tạo lại golden nào đổi (hub/settings nếu có).
- `test/rules/ledger.test.ts` -- test xoá có `edited_at` cũ hơn được nhận, sửa sau xoá bị từ chối, khôi phục sau đó được nhận.
- `integration_test/app_test.dart` -- `_expectHub` thêm "Thùng rác"; `_book`: hai nút S12 bật; bước mới `_editDeleteRestore` sau `_book`: S12 Chi → Sửa → S11 điền sẵn → đổi số tiền + ghi chú → Lưu → S12/Sổ có số mới, doc `write_op update` + `updated_by` (`_readTransactionWhere`) → Xoá → xác nhận → dòng mất, snackbar, doc có `deleted_at` → Hộ › Thùng rác "Còn 30 ngày để khôi phục" → Khôi phục → dòng về Sổ, doc `write_op restore`; máy khác xoá qua REST một Giao dịch đang mở S12 → "Giao dịch này đã bị xoá" → "Mở Thùng rác" thấy nó; ảnh `23a`…`23e`.

**Acceptance Criteria:**
- Given S12 của một Giao dịch và người dùng là Chủ hộ/Người ghi, when bấm Sửa rồi Lưu, then S11 mở với giá trị hiện tại (loại khoá), doc ghi `write_op = update` qua `LedgerWriter` và S12 hiện người sửa cuối mới; bản nháp ghi mới không đổi.
- Given S12, when bấm Xoá và xác nhận, then Giao dịch xoá mềm (`deleted_at`), S12 đóng, tiêu điểm tới hàng kế tiếp (hoặc hàng trước nếu là hàng cuối) và có snackbar; Huỷ thì không có gì ghi.
- Given Hộ › Thùng rác (desktop: Cài đặt › Thùng rác), when mở, then thấy Giao dịch đã xoá còn trong 30 ngày, mỗi dòng "Còn N ngày để khôi phục", khôi phục từng dòng (`write_op = restore`) bởi Chủ hộ/Người ghi; quá 30 ngày không có dòng và không khôi phục được; trống thì một câu nói danh sách là gì.
- Given một máy sửa và máy khác xoá cùng Giao dịch, when đồng bộ (theo cả hai thứ tự), then xoá thắng bất kể thời điểm sửa (Rules test) và Giao dịch vẫn khôi phục được từ Thùng rác.
- Given các lệnh ở Verification, when chạy, then đều đạt; integration test Android có bước sửa/xoá/khôi phục đạt trên Firebase Emulator.

## Spec Change Log

## Review Triage Log

### 2026-12-01 — Review pass
- verdicts: 26 findings — high 0, medium 0, low 25, false 1, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) Khôi phục Giao dịch có Tài khoản tiền bị xoá sau đó: báo "Đã khôi phục" nhưng không hiện ở Sổ (`accountDeleted`) — hiếm (xoá Giao dịch rồi xoá tài khoản rồi khôi phục trong 30 ngày); đúng FR-7 (hiện lại khi khôi phục tài khoản); sửa cần thêm nhánh/giải thích.
  - `[low]` `[patch]` (blind) Chú thích `restoreWindow` nói máy không bao giờ cho khôi phục muộn hơn máy chủ — sai khi đồng hồ máy xoá nhanh (≤ 5 phút): đã sửa chú thích (nêu khoảng lệch, Rules từ chối, outbox báo).
  - `[low]` `[reject]` (blind) Route `/transaction/edit/<id>` và use case không kiểm `canChangeTransaction` — chỉ tới được bằng gõ link tay; Rules (`creatorIfFundAlias`) vẫn từ chối và outbox báo; sửa cần thêm guard + chuỗi.
  - `[low]` `[reject]` (blind) Sửa Chuyển khoản có phía `PrivateFundOf` làm mất phía đó trong form — app chưa tạo được Chuyển khoản như vậy (Quỹ riêng là Epic 6, `RecordTransfer` chỉ ghi `Owned`); ghi ở rủi ro còn lại.
  - `[low]` `[reject]` (blind) Phí của Chuyển khoản còn sống sửa/xoá riêng được qua link S12 theo ID phí — chỉ tới được bằng link chứa UUID v5 của phí; sửa cần guard trong use case.
  - `[false]` `[reject]` (blind) Bản sửa của máy khác bị ghi đè khi đang mở form — đó là quy tắc thiết kế FR-15/AD-12 (theo cả Giao dịch, `edited_at` muộn hơn thắng, không ghép trường); writer ghi mục `history` nên bản cũ không mất.
  - `[low]` `[reject]` (blind) S33/S12 đọc đồng hồ một lần mỗi lần dựng, màn mở qua lúc hết hạn vẫn hiện "Còn 1 ngày" — hiếm; bấm thì use case từ chối và có snackbar; sửa cần timer.
  - `[low]` `[reject]` (blind) `TrashRow` lặp bố cục của `transaction-row` — rủi ro trôi bố cục khi sửa dòng Sổ; tách widget dùng chung là refactor, không phải sửa trực tiếp.
  - `[low]` `[reject]` (blind) "30 ngày" viết cứng trong ARB thay vì từ `restoreWindow` — hạn là quyết định sản phẩm (FR-14), ít khi đổi; thêm placeholder là phức tạp thêm.
  - `[low]` `[reject]` (blind) E2E chỉ đi đường Chi — Chuyển khoản có phí, Người xem, panel expanded có widget test trên memory backend; Rules đã có test cho batch phí (3.9).
  - `[low]` `[reject]` (blind) Tiêu điểm vào empty state không có gì để đọc/viền — đúng spec (tiêu điểm tới empty state); cải thiện a11y cần thêm semantics riêng.
  - `[low]` `[reject]` (blind) `BookTable` gọi `focusAfterDelete` trong post-frame khi đã `!mounted` — chỉ khi bảng bị gỡ đúng khung đó (đổi window class giữa chừng); `focusAfterDelete` kiểm `context != null` nên không lỗi.
  - `[low]` `[reject]` (edge) Form sửa mất phía `PrivateFundOf` — cùng gốc dòng blind thứ tư.
  - `[low]` `[reject]` (edge) Link sâu sửa Giao dịch không được đổi — cùng gốc dòng blind thứ ba.
  - `[low]` `[reject]` (edge) `UpdateTransaction` nhận phí của Chuyển khoản còn sống — cùng gốc dòng blind thứ năm.
  - `[low]` `[reject]` (edge) `DeleteTransaction` nhận phí của Chuyển khoản còn sống — cùng gốc dòng blind thứ năm.
  - `[low]` `[patch]` (edge) `restoreDaysLeft` ra 31 khi `deletedAt` do máy có đồng hồ nhanh hơn đóng dấu — kẹp tối đa `restoreWindow.inDays`, thêm test (`deletedAt` sau `now` 3 phút → 30).
  - `[low]` `[patch]` (edge) Máy xoá có đồng hồ nhanh → hạn ở máy dài hơn máy chủ — cùng gốc dòng blind thứ hai, cùng bản vá chú thích.
  - `[low]` `[reject]` (edge) Khôi phục Giao dịch của tài khoản đã xoá — cùng gốc dòng blind đầu.
  - `[low]` `[patch]` (verification-gap) Đổi ngày/giờ khi sửa không có test — thêm test `record_edit_test.dart`: lùi một ngày, Lưu, doc có `write_op update`, `occurred_on` `2026-11-23` và `occurred_at` mới.
  - `[low]` `[reject]` (verification-gap) Form sửa không dùng `canChangeTransaction`, không có test — cùng gốc dòng blind thứ ba (layer đề xuất defer).
  - `[low]` `[reject]` (verification-gap, other) Phía `PrivateFundOf` thành rỗng trong form — cùng gốc dòng blind thứ tư.
  - `[low]` `[reject]` (intent) AC "xoá thắng" chỉ test ở Rules và một máy, không có test máy có bản sửa chờ gặp xoá từ xa — bất biến nằm ở Rules (test hai thứ tự); máy thua thấy trạng thái máy chủ qua snapshot; giao diện bản sửa bị từ chối là 3.12.
  - `[low]` `[reject]` (intent) Chữ S12 "Giao dịch này đã bị xoá" khác EXPERIENCE "…trên máy khác" — quyết định ở Design Notes (link sâu cũng tới được).
  - `[low]` `[reject]` (intent) Tiêu điểm sau xoá chỉ có widget test — widget test phủ S13, S14, Home; E2E kiểm dòng mất, snackbar, doc.
  - `[low]` `[reject]` (intent) Quyền khôi phục theo Vai trò dựa vào Rules có sẵn, không có test Rules mới — bảng vai trò của `ledger.test.ts` (3.2) đã phủ ghi Giao dịch theo Vai trò; client gating có widget test.

## Design Notes

- **Không đổi loại khi sửa:** spine AD-12 giữ `kind` bất biến kể cả trên xác ghi; đổi loại bằng xoá + tạo mới sẽ mất Người tạo và Lịch sử sửa. Bộ chọn loại hiện nhưng khoá kèm một câu giải thích, người dùng xoá rồi ghi lại nếu cần.
- **Thêm lại phí đã bỏ:** Rules không cho khôi phục và đổi trong cùng một lần ghi, ID phí cố định (AD-7) ⇒ giữ giới hạn của `UpdateTransfer` (3.9) và nói rõ ở lý do tắt Lưu thay vì báo lỗi chung.
- **Hạn 30 ngày tính ở máy từ `deletedAt`** (giờ máy lúc xoá); Rules đo từ `server_updated_at` (≥ thời điểm xoá) nên máy không bao giờ cho khôi phục muộn hơn máy chủ; trường hợp xoá offline lâu thì máy chỉ báo ít ngày hơn thực tế.
- **Tiêu điểm sau xoá:** S12 trả `TransactionDetailResult.deleted`; nơi mở tính hàng kế tiếp từ danh sách hiển thị **trước** khi xoá (ID kế tiếp, nếu không có thì ID trước), rồi `requestFocus` FocusNode của hàng đó sau khung kế (dòng đã xoá biến mất khỏi danh sách lạc quan ngay). S14 đã chọn theo ID nên tự rơi vào hàng kế tiếp/hàng trước.
- **Snackbar không có "Hoàn tác":** EXPERIENCE: snackbar không chứa hành động bắt buộc; Thùng rác là đường lấy lại.
- **S12 đã xoá:** dùng câu trung tính "Giao dịch này đã bị xoá" (S12 mở trên máy xoá thì đã đóng; còn mở nghĩa là máy khác xoá, nhưng link sâu cũng tới được) + link Thùng rác theo EXPERIENCE §State "Xoá thắng sửa".

```dart
// Thùng rác: số ngày còn lại làm tròn lên, hết hạn khi đúng 30 ngày.
int restoreDaysLeft(Transaction tx, DateTime now) {
  final left = tx.deletedAt!.add(restoreWindow).difference(now);
  if (left <= Duration.zero) return 0;
  return (left.inMicroseconds + Duration.microsecondsPerDay - 1) ~/ Duration.microsecondsPerDay;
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
- Emulator đang chạy sẵn, Android emulator: `flutter test integration_test --flavor dev` -- expected: đạt, có bước sửa/xoá/khôi phục.

## Auto Run Result

Status: done

**Tóm tắt:** S12 bật Sửa/Xoá cho Chủ hộ/Người ghi (ẩn với Người xem và với Giao dịch có phía Quỹ riêng của người khác tạo). Sửa mở S11 ở chế độ sửa (route `/transaction/edit/<id>` trên mobile, panel trên expanded): điền sẵn giá trị hiện tại, giữ Danh mục/Tài khoản tiền đang ẩn, loại khoá ("Không đổi được loại khi sửa."), không đụng bản nháp ghi mới, ngày giờ không đổi thì giữ nguyên `occurredOn`/`occurredAt`, Lưu ghi `write_op = update` (Thu/Chi qua `UpdateTransaction` mới, Chuyển khoản qua `UpdateTransfer`), Lưu tắt khi Giao dịch đã bị xoá (xoá thắng) hoặc khi nhập lại phí đã bỏ. Xoá hỏi "Xoá Giao dịch này?" (Huỷ có tiêu điểm đầu), xoá mềm (Chuyển khoản cùng phí), S12 đóng, tiêu điểm tới hàng kế tiếp/hàng trước/empty state ở Sổ, bảng S14 và Home, snackbar "Đã chuyển Giao dịch vào Thùng rác.". S33 Thùng rác (Hộ › Thùng rác; expanded: Cài đặt › Thùng rác): Giao dịch đã xoá còn trong 30 ngày, "Còn N ngày để khôi phục", Khôi phục từng dòng (`write_op = restore`), trống có một câu mô tả. S12 của Giao dịch bị xoá ở máy khác: "Giao dịch này đã bị xoá" + số ngày + "Mở Thùng rác". Rules không đổi; thêm test Rules "xoá thắng sửa" theo hai thứ tự rồi khôi phục.

**File:**
- `lib/domain/transactions/trash.dart` (mới) — `restoreWindow`, `canRestore`, `restoreDaysLeft` (≤ 30), `TrashEntry`, `trashEntries`.
- `lib/domain/transactions/transaction_use_cases.dart` — `UpdateTransaction`, `DeleteTransaction`, `RestoreTransaction`, `canChangeTransaction`, `TransactionUseCases` mở rộng.
- `lib/domain/transactions/transfer_use_cases.dart` — `RestoreTransfer(now)` kiểm hạn 30 ngày.
- `lib/presentation/record/record_form_screen.dart`, `open_record_form.dart` — chế độ sửa, `openEditForm`.
- `lib/presentation/book/transaction_detail.dart`, `open_transaction_detail.dart` — Sửa/Xoá, xác nhận, `TransactionDetailResult`, trạng thái đã xoá.
- `lib/presentation/book/row_focus.dart` (mới), `transaction_row.dart`, `book_screen.dart`, `book_table.dart`, `lib/presentation/home/home_body.dart` — tiêu điểm sau xoá.
- `lib/presentation/trash/trash_screen.dart` (mới), `lib/presentation/shell/app_destination.dart`, `household/household_hub.dart`, `settings/settings_screen.dart`, `lib/app/router.dart` — S33, route sửa, lối vào.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart`, `test/support/book_harness.dart` — chuỗi và hỗ trợ test.
- Test: `test/domain/transactions/{trash,transaction_use_cases,transfer_use_cases}_test.dart`, `test/presentation/record/record_edit_test.dart`, `test/presentation/trash/trash_screen_test.dart` (+ golden Windows/Linux `trash_compact`), test Sổ/bảng/S12/Home/hub/destination/Cài đặt/layout stress, `test/rules/ledger.test.ts`, `integration_test/app_test.dart` (`_editDeleteRestore`, ảnh `23a`–`23e`, `_expectHub` có "Thùng rác").

**Review (26 phát hiện — high 0, medium 0, low 25, false 1, maybe-false 0):**
- Đã vá (low, 3 gốc): kẹp "Còn N ngày" ≤ 30 khi đồng hồ máy xoá nhanh hơn (+ test); sửa chú thích `restoreWindow` cho đúng về lệch giờ; thêm test đổi ngày khi sửa.
- Hoãn: không có.
- Bác bỏ: khôi phục Giao dịch của tài khoản đã xoá (hiếm, đúng FR-7); link sâu sửa Giao dịch không được đổi / phí của Chuyển khoản còn sống qua link ID phí (chỉ bằng link tay, Rules vẫn chặn); phía Quỹ riêng trong form sửa (chưa tạo được trước Epic 6); ghi đè bản sửa của máy khác (false — quy tắc FR-15 theo cả Giao dịch, có `history`); đồng hồ không tự cập nhật, "30" cứng trong ARB, `TrashRow` lặp bố cục, empty state không viền tiêu điểm, post-frame khi bảng đã gỡ (hiếm hoặc chỉ là refactor); E2E chỉ đi đường Chi, tiêu điểm chỉ widget test, quyền khôi phục dựa vào Rules có sẵn, "xoá thắng" ở Rules + một máy, chữ S12 khác EXPERIENCE (đã phủ ở nơi khác hoặc là quyết định của spec). Chi tiết ở Review Triage Log.
- Đề xuất review tiếp: `false` — chỉ vá 3 entry low, không entry high/medium.

**Kiểm chứng (sau bản vá):**
- `dart format --set-exit-if-changed` (theo lô): đạt. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 2614 đạt, 1 bỏ qua (có từ trước), golden Windows đạt; golden Linux `trash_compact` do lượt triển khai tạo/kiểm trong WSL `Ubuntu`.
- `npm --prefix functions run lint` / `build`: đạt. `npm --prefix functions test`: 311/311. `npm --prefix test/rules test`: 242/242 (Emulator dùng chung trả 500 cho `clearFirestore` hai lần, chạy lại sau khi hồi phục).
- Android emulator-5554, Emulator dùng chung: `flutter test integration_test --flavor dev` 45/45 trước và sau bản vá (gồm bước sửa/xoá/khôi phục và "bị xoá trên máy khác").

**Rủi ro còn lại:**
- Chuyển khoản có phía Quỹ riêng (Epic 6) mở form sửa với phía đó trống; link sâu `/transaction/edit/<id>` không tự chặn Giao dịch không được đổi (Rules chặn khi gửi).
- Khôi phục Giao dịch của Tài khoản tiền đã xoá không hiện lại tới khi khôi phục tài khoản.
- Hạn 30 ngày ở máy có thể dài hơn máy chủ tới 5 phút khi đồng hồ máy xoá nhanh; S33 không tự cập nhật khi mở qua lúc hết hạn.
- Firestore Emulator dùng chung thỉnh thoảng trả 500 cho lệnh xoá dữ liệu (tự hồi phục sau 2–4 phút).
- Chưa chạy `/security-review` và E2E web trong phiên này (bước của pipeline sau story).
