---
title: 'Story 11.2: Chọn nhiều và sửa hàng loạt'
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: '3ce7f7902a964127046c3bc2845943f3eb18e335'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-11-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Dọn sổ sau khi nhập hay sửa nhầm phải mở từng Giao dịch; Sổ chưa có chế độ chọn nhiều.

**Approach:** Chế độ chọn trên Sổ (hàng nhấn giữ, menu ⋮ "Chọn", ô chọn luôn hiện trên S14) với `batch-action-bar` "Đã chọn N" (Đổi ngày · Ghi chú · Tài khoản tiền · Danh mục · Tag · Xoá). Một use case miền `BulkEditTransactions` tính ra "đổi N, bỏ qua M (lý do)" rồi ghi một lần qua `LedgerWriter` (mỗi Giao dịch một `LedgerOperation`, writer tự thêm Lịch sử sửa và chia lô).

## Boundaries & Constraints

**Always:**
- Chỉ thành viên có quyền ghi (`HouseholdPermission.recordTransactions`) vào chế độ chọn; Người xem không có ô chọn, mục "Chọn" hay thanh hành động.
- Chọn được mọi Giao dịch hiển thị trừ Chuyển khoản có `PrivateFundOf` mà `canChangeTransaction` false: ô chọn tắt nhưng vẫn nhận tiêu điểm, đọc lý do "Không sửa hàng loạt được Giao dịch có Quỹ riêng của {tên}". Tiêu đề ngày không chọn được và không mở form ghi khi đang chọn.
- "Chọn tất cả kết quả" (chỉ khi đang tìm/lọc) chọn mọi dòng của `BookView.results`, kể cả dòng chưa cuộn tới, bỏ dòng bị tắt; đặt cạnh dòng "N Giao dịch khớp" của `SummaryStrip`.
- Trường đổi: ngày (`occurredOn`; giờ-phút giữ), ghi chú (thay hẳn), Tài khoản tiền (chỉ Thu/Chi, chỉ `pickableAccount`, cùng tiền tệ với Giao dịch), Danh mục (chỉ loại hợp lệ `isPickableCategory` theo loại; Chuyển khoản bị bỏ qua), Tag (thay hẳn, `normalizeTags`). Giao dịch Trả góp (`planOfTransaction`) bỏ qua khi đổi ngày hoặc Tài khoản tiền. Chuyển khoản đổi ngày thì khoản phí sống đổi theo trong cùng `LedgerOperation`.
- Hộp xác nhận nói "Đổi N Giao dịch, bỏ qua M (lý do)"; xoá nói "Chuyển N Giao dịch vào Thùng rác (khôi phục trong 30 ngày)". Xoá là xoá mềm (`TransactionChange.delete`, Chuyển khoản kèm phí như `DeleteTransfer`).
- Xong thì thoát chế độ chọn, snackbar "Đã đổi N Giao dịch" / "Đã chuyển N Giao dịch vào Thùng rác"; lỗi ghi thì giữ chế độ chọn và báo lỗi chung. Trên 100 Giao dịch cần mạng: offline thì hiện pill offline và snackbar "Cần có mạng để đổi trên 100 Giao dịch", không ghi.
- Thoát bằng ✕, Back hoặc Esc. Hành động "Chọn nhiều" cho trình đọc màn hình trên mỗi hàng (`CustomSemanticsAction`).
- ARB `vi`/`en`; icon `Symbols.*_rounded`; không log số tiền, ghi chú hay tên.

**Never:** chạy `flutter test integration_test`/`flutter drive`/full suite; golden Linux; sửa Rules; sao chép hàng loạt; Ghi chú theo ngày (11.3); phím tắt bàn phím nâng cao ngoài Esc, Space (11.5).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đổi Danh mục | 3 Chi và 1 Thu, chọn Danh mục Chi | Đổi 3, bỏ qua 1 (khác loại) | — |
| Đổi Tài khoản tiền | Có Chuyển khoản | Chuyển khoản bị bỏ qua (lý do) | — |
| Đổi ngày Trả góp | Giao dịch của kế hoạch Trả góp | Bỏ qua (lý do) | — |
| Quỹ riêng người khác | Chuyển khoản vào Quỹ riêng của Lan | Ô chọn tắt, vẫn focus, đọc lý do | — |
| Chọn tất cả kết quả | Lọc ra 250 dòng, đã cuộn 20 | Chọn 250 | — |
| Xoá | 5 Giao dịch | Xoá mềm cả 5, vào Thùng rác | Lỗi: giữ chọn |
| Trên 100, offline | 101 Giao dịch, mất mạng | Không ghi, pill offline + snackbar | — |
| Người xem | Không có quyền ghi | Không có chế độ chọn | — |

</intent-contract>

## Code Map

- `lib/domain/transactions/transaction_use_cases.dart` L366 `UpdateTransaction` (mẫu kiểm tra), L505 `DeleteTransaction`, L565 `canChangeTransaction`; `transfer_use_cases.dart` L538 `DeleteTransfer`, `transfer_fee.dart` `storedTransferFee`.
- `lib/domain/ledger/ledger_writer.dart` L716 `LedgerOperation` (một operation một Giao dịch + phí), L777 `write` (tự chia lô, Lịch sử sửa).
- `lib/presentation/book/book_screen.dart` `BookBody` (L212), `_BookDayList._items` (L631, `DayGroup` + `TransactionRow`), `BookMoreMenu` (L49, thêm "Chọn").
- `lib/presentation/book/transaction_row.dart` `TransactionRow` (L179): ô chọn thay icon, nhấn giữ, hành động ngữ nghĩa.
- `lib/presentation/book/book_table.dart` `BookTable` (L142), `_TableRow` (L620): cột ô chọn, Space/Esc.
- `lib/presentation/book/book_summary`/`summary_strip.dart` (`SummaryStrip.matchCount`): "Chọn tất cả kết quả".
- `lib/presentation/book/day_group_header.dart`: tiêu đề không mở form khi đang chọn.
- Mới: `lib/domain/transactions/bulk_edit.dart`; `lib/presentation/book/book_selection.dart` (state, `BatchActionBar`, các bộ chọn, xác nhận).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới.

## Tasks & Acceptance

**Execution:**
- `lib/domain/transactions/bulk_edit.dart` -- `BulkChange` (date/note/account/category/tags), `BulkPlan` (applied, skipped + lý do), `planBulkEdit`, `BulkEditTransactions` (ghi qua writer; xoá hàng loạt) -- logic thuần, có `Result`.
- `lib/presentation/book/book_selection.dart` + `book_screen.dart`, `transaction_row.dart`, `book_table.dart`, `day_group_header.dart` -- state chọn, ô chọn, `BatchActionBar`, bộ chọn, xác nhận, snackbar, offline.
- `lib/l10n/*.arb` -- chuỗi mới.
- Test: `test/domain/transactions/bulk_edit_test.dart` (mọi dòng I/O Matrix miền), `test/presentation/book/book_selection_test.dart` (vào/ra chế độ chọn, ô tắt, chọn tất cả kết quả, xác nhận, quyền Người xem); `integration_test/app_test.dart` thêm bước chọn nhiều có `takeScreenshot`, chỉ `flutter analyze`.

**Acceptance Criteria:**
- Given Sổ và người có quyền ghi, when nhấn giữ một dòng hoặc chọn "Chọn" trong ⋮, then vào chế độ chọn với `batch-action-bar` "Đã chọn N" và thoát được bằng ✕, Back, Esc.
- Given Chuyển khoản vào Quỹ riêng của người khác, when hiển thị trong chế độ chọn, then ô chọn tắt, vẫn focus được và có lý do đọc được.
- Given chọn một trường, when xác nhận, then chỉ Giao dịch hợp lệ bị đổi, mỗi cái có một mục Lịch sử sửa, phần còn lại được báo "bỏ qua M (lý do)"; xoá là xoá mềm.

## Spec Change Log

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: about 35 findings from 3 layers (intent-alignment skipped) — high 0, medium 4, low 6, false 0, maybe-false 0, rest duplicates
- findings:
  - `[medium]` `patch` selection kept after period/filter/mode change, hidden ids edited — selection now resets when range, mode or filter changes; test added
  - `[medium]` `patch` no `context.mounted` after pickers/dialogs — checks added
  - `[medium]` `patch` Space swallowed on the table for viewers/blocked rows — returns ignored unless toggled; test added
  - `[medium]` `patch` untested zone refused/move and category flow through `runBatchAction` — tests added
  - `[low]` `patch` select-all with nothing selectable entered the mode — returns early
  - `[low]` `reject` offline check fail-open while connectivity loading — matches the existing `== false` pattern
  - `[low]` `reject` plan re-computed after confirm may differ, partial writes on a later batch, no undo, tag replace wording, tie picks expense, sighted feedback on blocked row, DST on date, uid-null reason, offline pill reused from the app banner — rare or outside the spec, not worth added complexity

## Auto Run Result

Status: done. Selection mode on the day list and S14, `batch-action-bar`, `BulkEditTransactions` (plan, then one `LedgerWriter` write). 4 medium and 1 low patched, the rest rejected above. Verification: format, analyze, check_imports and the touched flutter tests pass; integration tests deferred to epic QA. Residual risk: the bar overlays the shell's bottom nav instead of replacing it; fixed 128 px list clearance at very large text.

## Design Notes

Bộ chọn dùng lại các bộ chọn của form ghi nếu có sẵn; nếu không, một hộp thoại danh sách đơn giản chỉ chứa giá trị hợp lệ. Thanh hành động nằm đáy thân Sổ (lớp phủ), không đụng vào shell.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- không file nào đổi
- `flutter analyze` -- không lỗi
- `dart run tool/check_imports.dart` -- pass
- `flutter test` chỉ các file test đã đổi/thêm -- pass
- `flutter test integration_test` -- deferred to epic QA
