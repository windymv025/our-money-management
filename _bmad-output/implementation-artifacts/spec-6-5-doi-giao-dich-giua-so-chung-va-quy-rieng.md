---
title: 'Story 6.5: Đổi Giao dịch giữa sổ chung và Quỹ riêng'
type: 'feature'
created: '2026-12-05'
status: 'done'
baseline_revision: 'f6b0a947aa8460c7c3f0f6b53ccd5b39ab2a903b'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-6-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Từ Story 6.2, một lần sửa làm Giao dịch đổi vùng (sổ chung ⇄ vùng riêng `private/{membership_id}`) bị chặn ở mọi lớp: `keepsZone` (domain, S11 không hiện lựa chọn), `_Placement.keepsZoneOf` (planner), bộ lọc op của planner (`move_out`/`move_in` bị từ chối), server bộ nhớ và Rules. Chủ Quỹ lỡ ghi một Thu/Chi vào tài khoản chung (hoặc ngược lại) không sửa được, phải xoá rồi ghi lại.

**Approach:** Theo AD-22: use case nhận ra lần sửa đổi vùng và gửi một thay đổi "chuyển" cho `LedgerWriter`; planner ghi bản ở vùng đích **giữ ID** (`create`, hoặc `move_in` đè lên xác ghi `moved`), biến bản cũ thành xác ghi `move_out` đã xoá sạch, chuyển phí theo, ghi Lịch sử sửa mới ở vùng đích. Server bộ nhớ và Rules nhận đúng cặp ghi đó; adapter đọc bỏ xác ghi `moved` một cách im lặng và ưu tiên bản còn sống; S11 mở các lựa chọn đổi vùng.

## Boundaries & Constraints

**Always:**
- **Ai được chuyển:** chỉ **người tạo** Giao dịch (`createdBy == uid` đang đăng nhập), có quyền ghi (`canRecord`), Giao dịch còn sống, không phải điều chỉnh số dư, và không có phía `PrivateFundOf` (Quỹ của người khác hoặc khoản đến chưa ghim). Giao dịch người khác tạo: S11 vẫn chỉ hiện lựa chọn giữ vùng như 6.2.
- **Các lần chuyển được hỗ trợ** (vùng của document theo `_place`): Thu/Chi tài khoản chung ⇄ Quỹ riêng của mình; Chuyển khoản giữa hai Quỹ riêng của mình (vùng riêng) ⇄ Chuyển khoản có ít nhất một phía là tài khoản chung (sổ chung, phía Quỹ là `pf:{me}`). Có thể đổi cả các trường khác trong cùng lần sửa.
- **Phí** (`transferFeeId(id)`) đặt theo tài khoản của nó (Nguồn) như hiện nay; khi vùng của phí đổi thì phí cũng được chuyển theo cùng cơ chế, cùng batch với Chuyển khoản. Phí mới/bỏ phí trong lần sửa giữ cách làm hiện tại.
- **Domain API** (`lib/domain/ledger/ledger_writer.dart`): thêm `TransactionChange.move({required before, required after, required bool overTombstone})`, `op = WriteOp.moveIn`. `overTombstone` = vùng đích đã có xác ghi `moved` của ID này. Doc cập nhật (bỏ câu "writer refuses them").
- **Planner** (`ledger_write_plan.dart`) với `TransactionChange.move`: yêu cầu `before`/`after` cùng ID, cùng `kind`, vùng khác nhau (`keepsZoneOf` sai), và đúng một trong các lần chuyển ở trên; ngược lại `InvalidDataFailure`. Sinh ra:
  1. Vùng cũ: xác ghi `merge:false` chỉ có `id`, `kind`, `created_by`, `created_at`, `moved: true`, `deleted_at` (= `edited_at` của batch) và trường AD-12, `write_op: move_out`.
  2. Vùng đích: document đầy đủ `merge:false` (giữ `created_by`/`created_at` của `before`), `write_op` = `move_in` nếu `overTombstone`, không thì `create`; bí danh theo vùng đích (`pf:{me}` ở sổ chung, ID thật ở vùng riêng).
  3. Một mục Lịch sử sửa ở **vùng đích**, cùng `write_op` với document đích. Vào vùng riêng: có `before` (đặt bí danh theo vùng đích, tức ID thật). Vào sổ chung: **không có `before`** (không lộ nội dung đã riêng). Không ghi Lịch sử ở vùng cũ.
  4. `transfer_side` khi vào sổ chung với một phía Quỹ của mình: planner **không** tự tạo cho `move`; use case gửi companion: không có pin lưu → `TransferSideChange.create`; pin cùng `side`, cùng Quỹ → không gửi; pin cùng `side`, khác Quỹ → `TransferSideChange.repin`; pin khác `side` → lần sửa bị từ chối (S11 không hiện). Ra khỏi sổ chung: pin cũ để nguyên (chỉ-cho-tạo).
  - Khoá trùng của plan vẫn theo `transactions/{id}` (một `move` là một thay đổi). Cập nhật số lần tra Rules (`feeLookups`/ngân sách ≤ 20) cho batch chuyển.
- **Use case** `UpdateTransaction`/`UpdateTransfer`: thay kiểm `keepsZone` bằng một hàm domain mới trong `transaction_zone.dart`, vd `zoneEditOf(snapshot, before, uid:, accountId:, toAccountId:) → keep | move | refused`; `keep` → `update` như cũ; `move` → `TransactionChange.move` (+ phí, + side); `refused` → `InvalidDataFailure`, không ghi. `overTombstone` lấy từ snapshot (dưới).
- **Đọc:** `LedgerFeed` nhận ra document `moved: true` ở mọi kênh Giao dịch: bỏ khỏi map của kênh (như document bị xoá), **không** `_report`, ghi ID vào tập `movedTransactionIds`; dedupe ở `_publish` giữ nguyên (bản sống thắng). `LedgerSourceState` và `LedgerSnapshot` mang `movedTransactionIds` (Set). `LedgerStore` gộp thêm ID của các thay đổi `move` đang chờ (lạc quan), và xử lý overlay của `move` như `update` (khoá theo ID, `after` là bản sống; settled khi stamp đồng bộ của ID có `write_id` của batch).
- **Server bộ nhớ** (`memory_ledger_writer.dart` `_allows`) phản chiếu Rules: `move_out` chỉ trên document sống, chỉ người tạo, đúng bộ khoá xác ghi; `move_in` chỉ đè lên document `moved: true`; `create` lên xác ghi bị từ chối; `update`/`delete`/`restore` lên xác ghi bị từ chối.
- **Rules** (`firestore.rules`, sổ chung và vùng riêng, cùng `history`):
  - `move_out`: document cũ sống, `request.auth.uid == resource.data.created_by`, `keepsIdentity`, khoá `hasOnly` bộ khoá xác ghi, `moved == true`, `deleted_at == edited_at`, `edited_at` sau bản cũ; và trong **cùng request** bản ở vùng kia (`getAfter`: vùng riêng của người gọi khi rời sổ chung; sổ chung khi rời vùng riêng) sống, cùng `write_id`, `write_op in ['create','move_in']`.
  - `move_in`: `resource.data.moved == true`, người gọi là `created_by`, `keepsIdentity`, nội dung hợp lệ như `create` của vùng đó, không có `moved`, `deleted_at == null`.
  - `create` lên xác ghi vẫn bị từ chối (document đã tồn tại); `update`, `delete`, `restore` một xác ghi bị từ chối.
  - `history` nhận `write_op` `move_in`; mục `create`/`move_in` liên kết với document cùng vùng trong cùng request như hiện nay.
  - Cập nhật bảng ngân sách tra cứu (dòng ~394-418) và comment ở planner cùng lúc.
- **Hiển thị Lịch sử sửa** (`edit_history.dart`, `edit_history_section.dart`): mục `create`/`move_in` có `before` → nhãn mới `editHistoryMove` (vi "Đổi nơi ghi", en "Moved") và danh sách trường đổi như `update`; mục `move_in` không có `before` → nhãn `editHistoryCreate`. Chuỗi qua ARB (`vi`, `en`), `flutter pub get` sinh lại.
- **S11** (`record_form_screen.dart` `_keepsZone`): bộ chọn Tài khoản tiền/Đích và nút ⇄ dùng hàm domain mới (`!= refused`), nên chủ Quỹ sửa khoản của chính mình thấy cả Quỹ riêng của mình lẫn tài khoản chung. Không đổi bố cục.
- Outbox (`lib/data/firestore/outbox/`): mọi chỗ đọc nội dung Giao dịch từ các lần ghi đang chờ (`transactionsOf`, `rejectionFacts`, `restamped`) bỏ qua document xác ghi `move_out` và dùng document đích; một `move_out` bị từ chối được xếp như lần sửa bị từ chối của ID đó.
- Ghi vào `_bmad-output/implementation-artifacts/deferred-work.md` phần không làm (xem Never).

**Never:**
- Không lưu số dư/tổng; không ghi `pf:` cho Thu/Chi; không đọc vùng riêng của người khác; không nới quyền đọc.
- Không cho chuyển Giao dịch người khác tạo, Giao dịch có `PrivateFundOf`, điều chỉnh số dư, hay Giao dịch đã xoá. Không `restore` xác ghi `moved` (nó không bao giờ vào snapshot/Thùng rác).
- Không làm các lần sửa **giữ nguyên vùng** nhưng thêm/bỏ/đổi phía `pf:` của Chuyển khoản ở sổ chung (vd Techcombank→Vietcombank thành Techcombank→Quỹ của mình): vẫn bị từ chối như 6.2; ghi vào deferred-work.
- Không làm ảnh/`pending_move` (chưa có tính năng ảnh trong mã; story ảnh làm sau).
- Không xoá cứng ngoài Command; không xoá document `transfer_sides`. Không sửa `.github/`. Không chạy test trên `dev`/`prod`, không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Chi chung → Quỹ mình | Chi X (tôi tạo), sửa sang Quỹ A | sổ chung: xác ghi `move_out` (chỉ khoá cho phép); `private/me`: cùng ID `create`, `account_id: A`; Lịch sử mới ở vùng riêng có `before`; Số dư X tăng lại, A giảm | — |
| Quay lại | Chi vừa chuyển (A), sửa sang X | sổ chung: `move_in` đè xác ghi, đủ nội dung; vùng riêng: xác ghi `move_out`; Lịch sử ở sổ chung không có `before` | — |
| Máy người khác | Minh đã thấy Chi X do Lan tạo; Lan chuyển vào Quỹ của Lan | máy Minh không còn dòng, Số dư X đổi, không có lỗi đọc báo về | — |
| Chuyển khoản A→B (hai Quỹ mình, phí 5.000) → X→B | sửa Nguồn sang X | Chuyển khoản sang sổ chung (`to_account_id: pf:me`), side `dest/B` được tạo; phí (trên X) chuyển sang sổ chung, cùng batch | — |
| Chuyển khoản A→X → A→B | sửa Đích sang B | Chuyển khoản vào vùng riêng (ID thật); pin cũ giữ nguyên; phí ở lại vùng riêng | — |
| Về sổ chung với pin khác `side` | đã có pin `source/A`, sửa thành X→A | — | `refused`: S11 không hiện; use case `InvalidDataFailure`, không ghi |
| Khoản người khác tạo | Chi X do Minh tạo, Lan sửa | S11 chỉ hiện tài khoản chung | use case `InvalidDataFailure` nếu cố chuyển |
| Ghi thẳng sai Rules | `move_out` thiếu bản đích; xác ghi thừa trường; `create` lên xác ghi; `restore`/`update` xác ghi; người không tạo `move_out` | — | Rules từ chối (và server bộ nhớ từ chối như vậy) |

</intent-contract>

## Code Map

- **Domain ghi:** `lib/domain/ledger/ledger_writer.dart` — `WriteOp` 13-47 (`moveOut`/`moveIn` có sẵn), `TransactionChange` 74-128 (thêm `.move`), `TransferSideChange` (`.create`, `.repin`), `LedgerOperation` 532-548 (companions), `LedgerBatch`.
- **Quy tắc vùng:** `lib/domain/transactions/transaction_zone.dart` — `isOwnPrivate`, `keepsZone` (thay/mở rộng thành hàm ba kết quả; header comment nhắc 6.5). Dùng ở `transaction_use_cases.dart:287`, `transfer_use_cases.dart:322-330`, `record_form_screen.dart` `_keepsZone` 234-247 (dùng 808, 846, 1265; doc 104-106).
- **Use case:** `lib/domain/transactions/transaction_use_cases.dart` — `UpdateTransaction` 265-344, `canChangeTransaction` 429-435 (khuôn kiểm `createdBy == uid`); `transfer_use_cases.dart` — `UpdateTransfer` 297-392 (`PrivateFundOf` 312-321, phí qua `storedTransferFee`, `_feeExpense`); `private_transfer_pins.dart` `RepinTransfer` 223-268 (khuôn `TransferSideChange.repin`, `repinned`). Snapshot: `lib/domain/ledger/ledger_rules.dart` `LedgerSnapshot` 20 (`transferSides` 69, `privateZone`), `ledgerVisibility` 159.
- **Planner:** `lib/data/firestore/ledger_writer/ledger_write_plan.dart` — `_resolveChange` 259-262 (`_supported`; ngoại lệ repin), kiểm ID/kind 299, `keepsZoneOf` 305 / 1108-1116, khoá trùng 157/332, `hasHistory`/`historyForCreate` 184-189/326, `transfer_side` khi create 327-328/785-802, `feeLookups` 317-321, `_place` 613-665, `WriteStamp` 717-722, `_path` 750, `_writeTransaction` 753-848 (history id `companionId(id,'history:{writeId}')` 825, `before` aliasing 836), `_writeSide` 855-892.
- **DTO:** `lib/data/firestore/ledger_writer/transaction_dto.dart` (`TransactionFields.all` 62-84, `fromMap` 172-214 — xác ghi không giải mã được), `ledger_fields.dart` 72-113 (thêm `moved`), `history_dto.dart` 65-82 (`before` tuỳ chọn).
- **Writers:** `lib/data/memory/memory_ledger_writer.dart` — `apply` 177 (`merge:false` = thay cả document), `_allows` 240-370 (`_existingOps` 303, create chỉ trên document vắng 240-248, `origin`/`fee_of` 274-276, fee recreate 280-296, side repin 251-265, update cần `deleted_at` null 324), `creates`/`isTakenIn`/`_afterRefusal` 64-71/133-151; `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart` (39, 58, `batch.set` 114-121). Cả hai dùng chung planner.
- **Đọc:** `lib/data/firestore/sync/ledger_feed.dart` — `_read` 356, giải mã Giao dịch 377-386, `_forget` ~499-532, `_resolveShared` 584, `_report` 615, `_publish` 633-648 (dedupe). `lib/data/memory/memory_ledger_source.dart` dùng chung `LedgerFeed`. `lib/domain/ledger/ledger_store.dart` — `applyBatches` 299-367 (`_transactionOverlays` theo ID), `_dropSettled` 461-525, `LedgerSourceState`.
- **Outbox:** `lib/data/firestore/outbox/outbox_entry.dart` `restamped` 292-330; `ledger_outbox.dart` `rejectionFacts` 163-173, `markSeen` 715, `pendingIdsByHousehold` 937, `transactionsOf` 1010-1040. `lib/domain/sync/sync_issues.dart` `syncReview` 459-510 (khoá theo ID, ổn).
- **Rules:** `firestore.rules` — ngân sách tra cứu 394-418, `canRecord` 426, `protocolKeys` 432, `stampedWrite` 441, `validCreate` 455 (`created_by == auth.uid`), `keepsIdentity` 466, `changesOnlyDeletion` 490, `validChange` 503, `creatorOrFundHolder` 607, `validTransactionContent` 650, `linkedToTransaction` ~700, `sharedTransactionAfter` 776, sổ chung `transactions` 840-859, `history` 867-880, `zoneTransactionAfter` 951, vùng riêng `transactions` 974-990, `history` 997-1010, `transfer_sides` 1095-1116 (khuôn nhánh `repin`).
- **Rules test:** `test/rules/ledger.test.ts` — `stamp` 69, `expenseContent`/`newExpense` 85-118, `newHistory` 220, `writeWithHistory` 237, `stored` 259, `household` 286, `dbOf` 297, `seedExpense` 302, `zoneIn` cục bộ (884, 1119, 1507), `txPath` cục bộ; hai test cũ phải viết lại: 1203 (`move_out` merge), 1421 (`move_out` history).
- **Lịch sử UI:** `lib/domain/transactions/edit_history.dart` (`transactionHistory` 86, `historyChanges` 168-178 chỉ `update`); `lib/presentation/book/edit_history_section.dart` `_actionOf` 160-168. ARB `lib/l10n/app_vi.arb`, `app_en.arb` (`editHistoryCreate` có sẵn).
- **Test sẵn có để mở rộng:** `test/domain/transactions/private_fund_use_cases_test.dart` (`_Env` 54-166: X, Y chung; A, B Quỹ của m1; `sharedDoc`, `zoneDoc`, `sideDoc`, `docsUnder`, `balance`, `writer.calls`; nhóm "an edit that would change the zone" 387-480 → lật thành test chuyển); `test/data/firestore/ledger_writer/ledger_write_plan_test.dart` (201 "repin, move_out and move_in wait for Epic 6" → sửa); `test/contract/ledger_writer_contract.dart` (chạy bộ nhớ qua `test/data/memory/memory_ledger_writer_test.dart:64` và Emulator qua `integration_test/ledger_writer_contract_test.dart:147`); `test/data/firestore/sync/ledger_feed_test.dart`; `test/domain/ledger/ledger_store_test.dart` (nếu có); `test/presentation/record/record_edit_test.dart`; `test/presentation/book/` (history section); `test/support/private_fund_household.dart` (fixture hai máy của 6.4).
- **e2e:** `integration_test/app_test.dart` `_funds` 2977: chi từ `_privateFundName` qua S11 3144-3178 (chọn trong `AccountPickerSheet`), kiểm REST 3189-3210, bước 6.4 `18g` 3282-3312, Lan bị xoá 3314, Quỹ riêng bị xoá 3320-3333; khuôn sửa `_editDeleteRestore` 4185 (`transaction-detail-edit`, `record-form-save`); REST `_readLedgerDocs` 7595, `_readDocument` 2460, `_readTransactionWhere` 7574.

## Tasks & Acceptance

**Execution:**
- `lib/domain/ledger/ledger_writer.dart` -- thêm `TransactionChange.move` (`overTombstone`), cập nhật doc -- API domain cho AD-22.
- `lib/domain/transactions/transaction_zone.dart` -- hàm ba kết quả (`keep`/`move`/`refused`) theo Boundaries (người tạo, loại chuyển, pin `side`) -- một chỗ duy nhất cho S11 và use case.
- `lib/domain/ledger/ledger_rules.dart`, `lib/domain/ledger/ledger_store.dart` -- `movedTransactionIds` trên snapshot/source state, gộp ID `move` đang chờ; overlay `move` -- chọn `create`/`move_in` đúng, hiện ngay ở Sổ.
- `lib/domain/transactions/transaction_use_cases.dart`, `transfer_use_cases.dart` -- gửi `move` (+ phí, + side create/repin) hoặc từ chối -- AC 1.
- `lib/data/firestore/ledger_writer/ledger_fields.dart`, `ledger_write_plan.dart` -- trường `moved`, lập kế hoạch `move` (xác ghi, bản đích, Lịch sử vùng đích, bí danh, ngân sách tra cứu) -- AD-22.
- `lib/data/memory/memory_ledger_writer.dart` -- luật `move_out`/`move_in`/xác ghi như Rules; `creates`/`isTakenIn` đúng cho `merge:false` của `move` -- test bộ nhớ phản chiếu máy chủ.
- `lib/data/firestore/sync/ledger_feed.dart` (+ DTO nếu cần) -- bỏ xác ghi `moved` im lặng, ghi `movedTransactionIds` -- AC 2.
- `lib/data/firestore/outbox/*.dart` -- bỏ qua xác ghi khi đọc nội dung chờ; phân loại từ chối -- không hỏng màn chờ đồng bộ.
- `lib/domain/transactions/edit_history.dart`, `lib/presentation/book/edit_history_section.dart`, `lib/l10n/app_vi.arb`, `app_en.arb` -- nhãn `editHistoryMove`, trường đổi cho mục có `before` -- Lịch sử đọc được sau khi chuyển.
- `lib/presentation/record/record_form_screen.dart` -- bộ chọn và ⇄ theo hàm mới -- người dùng chọn được Quỹ/tài khoản chung.
- `firestore.rules` -- nhánh `move_out`/`move_in`, chặn xác ghi, `history` nhận `move_in`, ngân sách -- máy chủ thực thi.
- `test/rules/ledger.test.ts` -- describe "a move between the shared book and a private zone (Story 6.5)": đủ các ca hợp lệ và mọi dòng lỗi của matrix, cả hai chiều; viết lại test 1203, 1421 -- mọi rule có test.
- `test/data/firestore/ledger_writer/ledger_write_plan_test.dart`, `test/contract/ledger_writer_contract.dart` -- kế hoạch `move` (khoá xác ghi, op, bí danh, Lịch sử, phí), ca hợp đồng chuyển đi rồi chuyển về -- bộ nhớ và Emulator cùng hành vi.
- `test/domain/transactions/private_fund_use_cases_test.dart` (+ `transfer` nếu cần) -- lật nhóm "would change the zone" thành test chuyển và từ chối theo matrix -- AC 1.
- `test/data/firestore/sync/ledger_feed_test.dart`, test `LedgerStore` -- xác ghi bị bỏ không báo lỗi, bản sống thắng, ID vào `movedTransactionIds`, overlay `move` -- AC 2.
- `test/presentation/record/record_edit_test.dart`, test history section -- S11 hiện/ẩn lựa chọn theo người tạo; lưu chuyển vùng; nhãn "Đổi nơi ghi" -- bề mặt người dùng.
- Test hai máy (dựa `test/support/private_fund_household.dart`): Lan chuyển một Chi chung do Lan tạo vào "Quỹ bí mật" → snapshot Minh không còn Giao dịch, Số dư Techcombank đổi, không có báo lỗi đọc; chuyển về → Minh thấy lại -- AC 2 "máy người khác".
- `integration_test/app_test.dart` -- trong `_funds` sau `18g`, trước khi xoá Quỹ: Chủ hộ ghi một Chi trên tài khoản chung, sửa sang `_privateFundName` (REST: sổ chung `moved: true`/`move_out` không có `amount`; `private/...` cùng ID `create`), screenshot `18h-moved-to-private-fund`, rồi sửa về tài khoản chung (REST: sổ chung `move_in`) -- chỉ `flutter analyze`.
- `_bmad-output/implementation-artifacts/deferred-work.md` -- ghi các lần sửa giữ vùng nhưng đổi phía `pf:` ở sổ chung -- minh bạch phạm vi.

**Acceptance Criteria:**
- Given chủ Quỹ sửa Tài khoản tiền của một Thu/Chi do mình tạo từ tài khoản chung sang Quỹ riêng của mình (hoặc ngược lại) ở S11, when lưu, then Firestore (bộ nhớ và Rules) có bản vùng đích cùng ID (`create` lần đầu, `move_in` khi đè xác ghi) và bản cũ là xác ghi `move_out` chỉ gồm khoá cho phép, không `restore` được.
- Given Chuyển khoản có phí đổi vùng, when lưu, then phí đổi vùng theo cùng batch, Lịch sử cũ ở vùng cũ và mục mới ở vùng đích.
- Given adapter đọc gặp xác ghi `moved` và bản sống cùng ID, when dựng `LedgerStore`, then chỉ bản sống hiện, không có `LedgerReadError`; máy người khác không còn thấy Giao dịch đã vào vùng riêng.
- Given thay đổi đã xong, when chạy `flutter analyze`, `check_imports`, các test đã đổi (Dart, `node --test` của functions nếu có, Rules `ledger.test.ts`), then không lỗi và tất cả qua.

## Spec Change Log

## Review Triage Log

### 2026-12-05 — Review pass
- verdicts: 33 findings — high 0, medium 4, low 25, false 4, maybe-false 0
- Vá qua subagent triển khai được gọi lại (P1–P9); kết quả xác minh sau vá ở Auto Run Result.
- findings:
  - **Blind:**
    - `[medium]` `[patch]` (P1) `isMoveIn` (Rules) và nhánh `move_in` của server bộ nhớ không đòi bản ở vùng kia thành xác ghi trong cùng request: một `move_in` lẻ làm Giao dịch sống ở cả hai vùng (đúng điều AD-22 "Prevents") — đòi `getAfter` vùng kia là xác ghi `moved` cùng `write_id`, `move_out`, `request.time`; cộng 1 lần tra vào ngân sách; test Rules + bộ nhớ.
    - `[low]` `[reject]` `movedInto` không so `kind`/`created_at` giữa hai vùng — chỉ client tự viết sai của chính người tạo mới gặp; app luôn chép từ `before`; vá là thêm guard.
    - `[low]` `[reject]` `isMoveOut` không chặn điều chỉnh số dư hay phía `pf:{người khác}` — chỉ qua ghi tay của chính người tạo; hệ quả tương đương xoá mềm mà người tạo vốn làm được; app (`zoneEditOf`, `_movable`) từ chối; vá là thêm guard.
    - `[low]` `[reject]` Rules không ép "mục Lịch sử vào sổ chung không có `before`" — chỉ người tạo tự làm lộ dữ liệu của chính mình bằng ghi tay; thêm guard.
    - `[low]` `[reject]` Planner lỏng hơn use case (`_movable` không kiểm người tạo, `_validCompanions` cho side với mọi move) — chỉ gặp khi gọi sai API domain; máy chủ từ chối.
    - `[low]` `[reject]` Khe hở `overTombstone` khi overlay rơi trước khi xác ghi về kênh kia — SDK áp cả batch vào cache cục bộ cùng lúc nên khe hở gần như không có; vá thêm trạng thái.
    - `[low]` `[reject]` `_publish` ưu tiên bản riêng khi cả hai còn sống — cùng lý do khe hở trên, chỉ trong khoảnh khắc; vá thêm nhánh.
    - `[low]` `[reject]` Move bị từ chối vì nguồn đã là xác ghi báo "đã xoá" — cần cùng người dùng chuyển đồng thời trên hai máy; lý do "đã xoá" vẫn đúng với vùng đó.
    - `[low]` `[patch]` (P8) Lịch sử: vào sổ chung đọc như "Tạo" thứ hai; mô tả ARB `@editHistoryCreate`/`@editHistoryMove` sai — sửa mô tả ARB. Phần "Tạo" thứ hai bác: Design Notes chọn không lộ quá khứ riêng; hiếm gặp, đổi cần chuỗi mới.
    - `[low]` `[patch]` (P9) Pin cũ khác `side` chặn mãi việc chuyển về mà không ghi vào deferred-work — thêm một dòng deferred-work.
    - `[low]` `[reject]` S11 không báo lưu sẽ đưa Giao dịch ra khỏi tầm nhìn người khác — UX/PRD không yêu cầu; đổi tài khoản luôn đổi số dư chung.
    - `[low]` `[patch]` (P6) Rules test thiếu nhánh resend và `move_out` lẻ từ vùng riêng — cùng gốc với Verification P6; đã thêm test.
    - `[low]` `[reject]` Test kín 6.4 chưa mở rộng cho Giao dịch đã chuyển — mọi bề mặt đọc từ snapshot; test hai máy đã chứng minh snapshot của Minh mất Giao dịch.
  - **Edge:**
    - `[medium]` `[patch]` (P1) `move_in` lẻ không cặp — cùng gốc Blind P1.
    - `[low]` `[patch]` (P2) `isFeeRecreate` nhận `moved: true` (server bộ nhớ từ chối) — thêm `moved == null`.
    - `[low]` `[reject]` `isMoveOut` thiếu kiểm origin/`pf:` người khác — cùng gốc Blind, đã bác.
    - `[low]` `[reject]` `_validCompanions` — cùng gốc Blind planner lỏng, đã bác.
    - `[low]` `[reject]` Hàm dựng chung `TransactionChange(WriteOp.moveIn, …)` — chỉ dùng sai API mới gặp; máy chủ từ chối.
    - `[low]` `[reject]` `_publish` hai bản sống — cùng gốc Blind, đã bác.
    - `[low]` `[patch]` (P7) Comment Rules nói "không còn gì ở sổ chung" trong khi Lịch sử cũ ở lại (AD-22) — sửa câu chữ. Quyền xem Lịch sử cũ là quyết định AD-22, không đổi.
    - `[low]` `[patch]` (P5) Kiểm Lịch sử trong test hai máy là rỗng (chưa từng sửa) — sửa trước khi chuyển, khẳng định Lịch sử cũ ở lại vùng cũ, mục mới ở vùng đích.
  - **Verification gap:**
    - `[medium]` `[patch]` (P3) Luật "chỉ người tạo `move_out`" không có test riêng (Rules, bộ nhớ) — thêm ca EDITOR giữ `created_by` của OWNER, và ca bộ nhớ uid `u2`.
    - `[medium]` `[patch]` (P4) Chuyển phí về lại trên xác ghi qua `UpdateTransfer` chưa test — mở rộng test phí: `move_in` ở vùng riêng.
    - `[low]` `[patch]` (P4b) `rejectionTargetPaths` qua `MemoryOutboxServer` chưa test — thêm ca `olderEdit`.
    - `[low]` `[patch]` (P6) Nhánh resend của `isMoveOut`/`isMoveIn` chưa test — thêm test.
    - `[low]` `[patch]` (P2b) Server bộ nhớ từ chối `move_in` gửi lại mà Rules nhận — cho resend không đổi đi qua, có test.
  - **Intent:**
    - `[false]` `[reject]` Thu hẹp "chủ Quỹ" thành người tạo — epic/PRD: Thu/Chi trong Quỹ riêng chỉ của chủ Quỹ, không ai khác tạo; `created_by` bất biến và `validCreate` đòi người gọi; "so that … lỡ ghi nhầm chỗ" là lỗi của chính mình. Không phải khiếm khuyết.
    - `[low]` `[reject]` Tên test widget cũ không còn nói lý do thật — thuần câu chữ test.
    - `[false]` `[reject]` Mở rộng sang Chuyển khoản — câu "khoản Chi phí đi kèm" chỉ có nghĩa với Chuyển khoản.
    - `[false]` `[reject]` AC1 chưa chạy trên Firestore thật — batch mode hoãn e2e và contract Emulator sang QA epic; Rules test đã chạy trên Emulator.
    - `[low]` `[patch]` (P5) "Lịch sử cũ ở lại" chưa có test — cùng gốc Edge P5. Phần "người khác còn đọc Lịch sử cũ" bác: AD-22 giữ Lịch sử cũ ở vùng cũ; không bề mặt nào hiện Lịch sử của Giao dịch không thấy được.
    - `[low]` `[reject]` AC2 test bằng tài liệu tổng hợp, chỉ Chi — `LedgerFeed` xử lý xác ghi theo kênh, không theo loại.
    - `[false]` `[reject]` "Không restore được" thiếu kiểm UI — xác ghi không bao giờ vào snapshot/Thùng rác.

### 2026-12-05 — Review pass (follow-up)
- verdicts: 34 findings — high 0, medium 6, low 23, false 5, maybe-false 0
- Subagent triển khai của lượt đầu không còn; vá do phiên này làm (Q1–Q6), kiểm bằng test của file đã đổi và thử đột biến.
- findings:
  - **Blind:**
    - `[low]` `[reject]` carried — `movedInto` không so `kind`/`created_at` giữa hai vùng — chỉ ghi tay của chính người tạo; app luôn chép từ `before`.
    - `[low]` `[reject]` carried — Rules không chặn điều chỉnh số dư hay mục Lịch sử có `before` khi vào sổ chung — chỉ ghi tay của chính người tạo; app (`zoneEditOf`, `_movable`) từ chối.
    - `[low]` `[reject]` `zoneEditOf` quét mọi Giao dịch (`storedTransferFee`) mỗi dòng bộ chọn và mỗi lần dựng — vòng lặp chỉ chạy khi không có phí ở ID cố định và mọi kiểm rẻ hơn đã qua; vài nghìn phép so mỗi dòng, không đáng kể; vá là thêm cache/tham số.
    - `[low]` `[patch]` (Q5) Hai doc comment nói "tạo không ghi Lịch sử" nhưng lần chuyển có ghi — sửa `edit_history.dart` `transactionHistory` và `edit_history_section.dart`.
    - `[medium]` `[patch]` (Q1) Batch chuyển nặng nhất (Chuyển khoản + phí cùng `move_in` + repin; Chuyển khoản `move_in` + phí ở lại vùng riêng + tạo pin, đúng 20 lần tra theo planner) chưa chạy trên Emulator — thêm hai test Rules; cả hai qua trên Emulator.
    - `[low]` `[reject]` Thiếu test Rules "viewer/khoá ghi không chuyển được" và chuyển Thu — `canRecord` là điều kiện ngoài cùng của mọi `update` Giao dịch, đã có test; luật chuyển không phân biệt loại.
    - `[low]` `[reject]` Xác ghi của thành viên rời Hộ ở lại mãi — hiếm (rời Hộ); xác ghi lộ ít hơn document đã xoá mềm vốn cũng ở lại; vá cần sửa Command `end_membership`.
    - `[low]` `[reject]` Pin cũ của Chuyển khoản đã vào vùng riêng vẫn được vòng tự ghim đọc — cần pin `dest` trên Quỹ đã xoá và lần sửa sau khi xoá; tệ nhất là một lần ghi pin vô hại ở vùng của chính mình; vá là thêm guard.
    - `[low]` `[reject]` Bước e2e `18h` chỉ kiểm document máy chủ, `singleWhere` mong manh, để lại rác — e2e hoãn sang QA epic; hiển thị Lịch sử đã có widget test; trùng số tiền là giả định.
    - `[false]` `[reject]` Firestore writer xét sai một lần chuyển bị từ chối khi bản đích đã có — `_afterRefusal` đòi mọi write `isTakenIn`; xác ghi `move_out` không phải `creates` nên cần đúng `write_id`; lần chuyển bị từ chối vẫn báo từ chối.
    - `[low]` `[reject]` Bộ khoá xác ghi nằm ở ba chỗ — trùng lặp vốn có giữa Rules và Dart; test Rules và planner kiểm cả hai phía.
    - `[low]` `[patch]` (Q6) deferred-work nói chỉ `olderEdit` không ghi `rejected_version`, thực ra mọi lần chuyển bị từ chối — sửa câu chữ dòng đó.
  - **Edge:**
    - `[medium]` `[patch]` (Q1) Batch đúng 20 lần tra chỉ vì companion của move tính 1 — cùng gốc Blind Q1; test Rules của đúng hình dạng đó qua trên Emulator.
    - `[low]` `[reject]` carried — `_publish` ưu tiên bản riêng khi cả hai còn sống trong khoảnh khắc.
    - `[low]` `[reject]` Snapshot chưa có xác ghi ở vùng đích → `create` lên xác ghi bị từ chối — cùng khe hở một kênh chậm hơn kênh kia như lượt đầu; hiếm; vá thêm trạng thái lập lại kế hoạch.
    - `[low]` `[reject]` Như trên cho phí — `LedgerFeed` ghi ID xác ghi của mọi kênh Giao dịch (phí cũng vậy); cùng khe hở.
    - `[low]` `[reject]` Phí do người khác tạo, bỏ phí khi chuyển → bị từ chối — cần người khác thêm phí vào Chuyển khoản của mình; kết quả là từ chối an toàn; vá thêm tham số.
    - `[low]` `[reject]` Kênh `transfer_sides` chưa đồng bộ → `create` pin đụng pin có sẵn — cùng cách làm của Story 6.3 khi tạo Chuyển khoản; hiếm; batch hiện ở "Không đồng bộ được".
    - `[low]` `[reject]` carried — Rules nhận chuyển điều chỉnh số dư.
    - `[low]` `[reject]` carried — Rules không chặn `before` ở Lịch sử sổ chung.
    - `[low]` `[reject]` carried — `_movable` không kiểm người tạo (planner lỏng hơn use case).
  - **Verification gap:**
    - `[medium]` `[patch]` (Q2) Không test nào gửi lần chuyển cũ hơn bản lưu — thêm test Rules (lưu 10 phút trước, chuyển đóng dấu 20 phút trước: từ chối; lưu 30 phút trước: nhận) và ca bộ nhớ; bỏ kiểm `edited_at` ở `isMoveOut` hay ở server bộ nhớ thì test hỏng (đã thử).
    - `[medium]` `[patch]` (Q3) Kiểm nội dung của nhánh `move_in` chưa có test — thêm test: vào sổ chung với `pf:` người khác, `pf:` của mình, tài khoản không có: từ chối; vào vùng riêng với `pf:`: từ chối; nội dung đúng: nhận. (Vùng riêng không kiểm tài khoản thuộc vùng, như `create` ở đó.)
    - `[medium]` `[patch]` (Q4) `FirestoreOutboxServer.readRejectionFacts` đọc document nguồn của lần chuyển chưa có test — thêm fake Firestore theo đường dẫn và test `olderEdit`/`deleted`; đổi về đọc `entry.marks` thì test hỏng (đã thử).
  - **Intent:**
    - `[low]` `[reject]` carried — planner không kiểm người tạo (R2(b)).
    - `[false]` `[reject]` `overTombstone` lấy từ tập không theo vùng (R3(b)) — Giao dịch chỉ ở sổ chung hoặc vùng riêng của người tạo; xác ghi chỉ nằm ở vùng nó đã rời, luôn là đích của lần chuyển kế; kết quả luôn đúng.
    - `[low]` `[reject]` Lần chuyển bị từ chối không ghi `rejected_version` (R4(c)) — đã ghi ở deferred-work (lý do riêng tư), câu chữ sửa ở Q6.
    - `[false]` `[reject]` `move_in` đòi ghép cặp chặt hơn intent (R5) — đó là vá P1 của lượt đầu, ngăn Giao dịch sống ở cả hai vùng (AD-22).
    - `[low]` `[reject]` carried — hai dòng "Tạo" trong Lịch sử khi chuyển về sổ chung.
    - `[false]` `[reject]` Từ chối thêm ngoài intent (phí lẻ, `newFrom == newTo`, phí của người khác) — phí đi theo Chuyển khoản (Boundaries "Phí"); Chuyển khoản cùng tài khoản vốn không hợp lệ; phần phí người khác tạo xem Edge (từ chối an toàn).
    - `[low]` `[reject]` S11 thiếu widget test ẩn lựa chọn khi pin khác `side` — S11 chỉ gọi `zoneEditOf` (`!= refused`); trường hợp này đã có unit test ở `transaction_zone_test`.
    - `[low]` `[reject]` `restamped` trên batch chuyển chưa test — `restamped` dời `deleted_at` bằng `edited_at` cũ cùng lúc nên xác ghi vẫn có `deleted_at == edited_at`; `created_at` của bản đích giữ của `before`; phần `FirestoreOutboxServer` đã vá ở Q4.
    - `[false]` `[reject]` carried — "Máy người khác" chưa chạy trên Firestore thật: e2e/contract Emulator hoãn sang QA epic theo batch mode.
    - `[medium]` `[patch]` (Q1) Ngân sách tra cứu chỉ có unit test planner — cùng gốc Blind Q1.

## Design Notes

- **Chỉ người tạo chuyển:** Rules `validCreate` buộc `created_by == người gọi`, `created_by` bất biến; và chuyển khoản người khác tạo vào vùng riêng của mình là giấu dữ liệu của họ. "Sửa khi lỡ ghi nhầm chỗ" là lỗi của chính mình. Nhờ vậy mọi document vùng riêng vẫn có `created_by` = chủ vùng.
- **Chọn `create`/`move_in` không cần đọc máy chủ:** một Giao dịch chỉ có thể nằm ở sổ chung hoặc vùng riêng của người tạo. Sau lần chuyển đầu, vùng nguồn luôn còn xác ghi, nên vùng đích có xác ghi ⇔ ID thuộc `movedTransactionIds` (của máy chủ hoặc lần `move` đang chờ).
- **Lịch sử vào sổ chung không có `before`:** nội dung trước lúc chuyển là riêng tư; người khác thấy mục như mới tạo. Vào vùng riêng thì giữ `before` để chủ Quỹ thấy "Techcombank → Quỹ bí mật".
- **Xác ghi rút gọn ví dụ:** `{id, kind, created_by, created_at, moved: true, deleted_at, write_op: 'move_out', edited_at, updated_by, schema_version, write_id, server_updated_at}`.
- **Batch mode:** chỉ chạy test của file đã đổi; không chạy integration test hay full suite; golden chỉ Windows nếu giao diện đổi (dự kiến không).

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi (ARB, freezed nếu đổi)
- `dart format --output=none --set-exit-if-changed <các file .dart đã đổi>` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test <các file test đã đổi/mới>` (domain/transactions, data/firestore/ledger_writer, data/memory, data/firestore/sync, domain/ledger, presentation/record, presentation/book, presentation/privacy) -- expected: qua
- trong `test/rules/`: `node --test --test-concurrency=1 ledger.test.ts` (Emulator đang chạy) -- expected: qua
- `npm --prefix functions run lint` và `build` chỉ khi đổi `functions/` -- dự kiến không đổi
- `flutter test --update-goldens <file>` -- chỉ golden Windows, chỉ khi giao diện đổi
- `flutter test` (full), `npm --prefix functions test`, `npm --prefix test/rules test` -- deferred: script batch chạy ngay sau phiên
- `flutter test integration_test --flavor dev` (Android), contract trên Emulator (`integration_test/ledger_writer_contract_test.dart`) -- deferred to epic QA (batch mode: chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

**Tóm tắt:**
- Người tạo một Giao dịch sửa được nó giữa sổ chung và Quỹ riêng của mình, cả hai chiều, giữ nguyên ID (AD-22):
  - Thu/Chi: tài khoản chung ⇄ Quỹ riêng của mình.
  - Chuyển khoản: giữa hai Quỹ riêng của mình ⇄ có ít nhất một phía là tài khoản chung (phía Quỹ ghi `pf:{me}`).
- **Mỗi lần chuyển ghi trong một batch:**
  - Vùng đích: bản đầy đủ, `create` lần đầu, `move_in` khi đè lên xác ghi cũ.
  - Vùng cũ: xác ghi `move_out` chỉ còn `id`, `kind`, `created_by`, `created_at`, `moved`, `deleted_at` và trường AD-12.
  - Một mục Lịch sử ở vùng đích. Vào vùng riêng có `before`, nhãn "Đổi nơi ghi"; vào sổ chung không có `before`.
  - Phí đi theo khi vùng của Nguồn đổi. Vào sổ chung thì có thêm `transfer_side` (`create` hoặc `repin`).
- **Hàm domain `zoneEditOf`** (`keep`/`move`/`refused`) dùng chung cho S11 và use case. Từ chối khi:
  - người sửa không phải người tạo;
  - Giao dịch đã xoá, là điều chỉnh số dư, hoặc là phí sửa riêng;
  - Giao dịch có `PrivateFundOf`;
  - lần sửa đổi phía `pf:` mà vẫn giữ vùng;
  - pin cũ ở phía kia.
- **Đọc:** `LedgerFeed` bỏ xác ghi `moved` mà không báo lỗi đọc, và ghi ID vào `movedTransactionIds`. `LedgerStore` gộp thêm các lần chuyển đang chờ. Máy người khác mất dòng và Số dư đổi theo.
- **Rules và server bộ nhớ:**
  - `move_out` chỉ người tạo làm được, đúng bộ khoá, và phải đi cùng bản sống ở vùng kia trong cùng request.
  - `move_in` chỉ ghi được lên xác ghi, và phải đi cùng xác ghi `move_out` ở vùng kia.
  - Xác ghi không nhận `create`, `update`, `delete` hay `restore`.
  - `history` nhận `move_in`. Ngân sách tra cứu đã cập nhật.
- **Outbox:** một lần chuyển bị từ chối được xếp như lần sửa, đọc từ document nguồn.
- e2e bước `18h-moved-to-private-fund` (chỉ qua `flutter analyze`).

**File đã đổi:**
- `firestore.rules`: nhánh `move_out`/`move_in` (`isMoveOut`, `movedInto`, `isMoveIn`, `movedOutOf`), chặn xác ghi ở `validChange`/`validCreate`/`isFeeRecreate`, `history` nhận `move_in`, ngân sách.
- `lib/domain/ledger/ledger_writer.dart`: `TransactionChange.move` (`overTombstone`).
- `lib/domain/transactions/transaction_zone.dart`: `ZoneEdit`, `zoneEditOf`, `inOwnPrivateZone`, `moveSideChangeOf`.
- `lib/domain/transactions/transaction_use_cases.dart`, `transfer_use_cases.dart`, `lib/app/providers.dart`: gửi `move` (+ phí, + side), truyền `uid`.
- `lib/domain/ledger/ledger_rules.dart`, `ledger_store.dart`: `movedTransactionIds`, overlay của `move`.
- `lib/domain/transactions/edit_history.dart`, `lib/presentation/book/edit_history_section.dart`, `lib/l10n/app_vi.arb`, `app_en.arb`: `isMove`, nhãn `editHistoryMove`.
- `lib/presentation/record/record_form_screen.dart`: bộ chọn và ⇄ theo `zoneEditOf`.
- `lib/data/firestore/ledger_writer/ledger_fields.dart`, `ledger_write_plan.dart`: `moved`, `tombstoneKeys`, `_writeMove`, `_movable`, số lần tra.
- `lib/data/memory/memory_ledger_writer.dart`: luật chuyển như Rules (ghép cặp, resend).
- `lib/data/firestore/sync/ledger_feed.dart`: bỏ xác ghi, `movedTransactionIds`.
- `lib/data/firestore/outbox/*.dart`, `lib/data/memory/memory_outbox_server.dart`: `rejectionTargetPaths`, `movedOutPathOf`, xếp loại lần chuyển bị từ chối.
- Test: `test/rules/ledger.test.ts`, `test/contract/ledger_writer_contract.dart`, `test/data/firestore/ledger_writer/ledger_write_plan_test.dart`, `test/data/firestore/outbox/ledger_outbox_test.dart`, `test/data/firestore/sync/ledger_feed_test.dart`, `test/data/memory/memory_ledger_writer_test.dart`, `test/domain/ledger/ledger_store_test.dart`, `test/domain/transactions/transaction_zone_test.dart`, `private_fund_use_cases_test.dart`, `private_fund_move_test.dart` (mới, hai máy), `test/presentation/book/edit_history_section_test.dart`, `test/presentation/record/record_edit_test.dart`, `test/support/private_fund_household.dart`.
- `integration_test/app_test.dart`: bước `18h`.
- `_bmad-output/implementation-artifacts/deferred-work.md`: phần chưa làm của 6.5.

**Review:** 33 phát hiện: 0 high, 4 medium, 25 low, 4 false.
- **Đã vá:** 11 nhóm.
  - 3 nhóm medium:
    - P1: `move_in` lẻ, không đi cùng xác ghi `move_out` (Rules và bộ nhớ).
    - P3: thiếu test riêng cho "chỉ người tạo".
    - P4: thiếu test chuyển phí về lại trên xác ghi.
  - 8 nhóm low: `isFeeRecreate` với `moved`; server bộ nhớ nhận `move_in` gửi lại; test `rejectionTargetPaths`; test resend và `move_out` lẻ; test Lịch sử cũ ở lại vùng cũ; comment Rules; mô tả ARB; dòng deferred-work.
- **Hoãn:** 0.
- **Bác bỏ:** 14 low và 4 false, lý do từng dòng ở triage log. Gồm:
  - guard máy chủ cho ghi tay của chính người tạo;
  - planner lỏng hơn use case;
  - khe hở lạc quan giữa hai kênh;
  - "Tạo" thứ hai trong Lịch sử;
  - thông báo ở S11;
  - thu hẹp về người tạo (PRD: Thu/Chi trong Quỹ riêng chỉ của chủ Quỹ; `created_by` bất biến);
  - mở rộng sang Chuyển khoản (phí chỉ có ở Chuyển khoản);
  - e2e hoãn theo batch mode.

**Đề xuất review tiếp:** `true`. Lượt đầu đã vá 3 nhóm medium. Rủi ro chưa được kiểm độc lập: luật ghép cặp `move_in` ⇄ `move_out` mới thêm và ngân sách tra cứu (+1 cho `move_in`). Chúng mới được kiểm trên Rules test Emulator và server bộ nhớ. Contract Emulator (`integration_test/ledger_writer_contract_test.dart`) và e2e Android chưa chạy.

**Kiểm chứng (sau vá):**
- `dart format --set-exit-if-changed` trên 31 file `.dart` đã đổi: 0 file đổi.
- `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test` các thư mục đã đổi (`test/domain/transactions`, `domain/ledger`, `data/firestore/ledger_writer`, `data/firestore/outbox`, `data/firestore/sync`, `data/memory`, `presentation/record`, `presentation/privacy`, `edit_history_section_test`, `private_fund_export_test`): 782 qua.
- `node --test --test-concurrency=1 ledger.test.ts` (Emulator): 167/167 qua.
- ARB đổi nên đã chạy `flutter pub get`. Không đổi golden, không đổi `functions/`.
- Matrix audit: mọi dòng của bảng I/O đều có test đã chạy và qua (`private_fund_use_cases_test`, `private_fund_move_test`, `transaction_zone_test`, `record_edit_test`, `ledger.test.ts`, `memory_ledger_writer_test`).
- Deferred: full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script batch chạy sau phiên); `flutter test integration_test --flavor dev` và contract Emulator (deferred to epic QA).

**Rủi ro còn lại:**
- Ngân sách tra cứu dựa trên việc Emulator đếm mỗi document một lần trong mỗi batch. Môi trường production cần khớp điều này; QA của epic sẽ kiểm trên Emulator.
- Một phí đã bỏ, rồi được thêm lại trong cùng lần chuyển khi vùng đích còn xác ghi của phí đó, sẽ bị máy chủ từ chối (ghi trong deferred-work).
- Một lần chuyển bị từ chối không giữ "bản sửa không được giữ" trong Lịch sử; nó nằm ở danh sách "Không đồng bộ được".
- Pin cũ ở phía kia chặn mãi việc chuyển một Chuyển khoản về sổ chung với Quỹ ở phía đó (deferred-work).
- Bước e2e `18h` mới chỉ qua `flutter analyze`.

### Lượt review tiếp theo (2026-12-05)

**Review:** 34 phát hiện: 0 high, 6 medium, 23 low, 5 false.
- **Đã vá:** 6 nhóm (4 medium, 2 low). Chỉ thêm test và sửa câu chữ, không đổi mã chạy.
  - Q1 (medium): hai test Rules cho batch chuyển nặng nhất: Chuyển khoản và phí cùng `move_in` có repin; Chuyển khoản `move_in` với phí ở lại vùng riêng và tạo pin, đúng 20 lần tra theo planner. Cả hai đều được Emulator nhận.
  - Q2 (medium): Rules và server bộ nhớ từ chối lần chuyển cũ hơn bản lưu (AD-12).
  - Q3 (medium): nhánh `move_in` kiểm nội dung như `create` của vùng đích (`pf:`, tài khoản không có).
  - Q4 (medium): `FirestoreOutboxServer.readRejectionFacts` đọc document nguồn của lần chuyển bị từ chối (`olderEdit`, `deleted`).
  - Q5, Q6 (low): doc comment Lịch sử; câu chữ deferred-work về `rejected_version`.
- **Hoãn:** 0.
- **Bác bỏ:** 21 low và 5 false, lý do từng dòng ở triage log:
  - 9 dòng carried;
  - các khe hở hiếm giữa hai kênh;
  - chi phí quét phí không đáng kể;
  - xác ghi của thành viên rời Hộ;
  - pin cũ trong vòng tự ghim.

**Đề xuất review tiếp:** `false`. Lượt này không vá high nào, nên công việc đã hội tụ. Số vá: high 0, medium 4, low 2.

**Kiểm chứng:**
- `dart format --set-exit-if-changed` trên các file `.dart` đã đổi: 0 file đổi.
- `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test` trên `firestore_outbox_server_test.dart`, `memory_ledger_writer_test.dart`, `edit_history_section_test.dart`: 54 qua.
- `test/rules`: `npx tsc --noEmit` không lỗi; `node --test --test-concurrency=1 ledger.test.ts` (Emulator) 171/171 qua.
- Thử đột biến, mỗi lần đều đã khôi phục file:
  - bỏ kiểm `edited_at` của `isMoveOut`: test Rules mới hỏng;
  - bỏ kiểm `edited_at` của `move_out` ở server bộ nhớ: test bộ nhớ hỏng;
  - `readRejectionFacts` đọc `entry.marks` thay vì `rejectionTargetPaths`: test adapter hỏng.
- Deferred: full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` do script batch chạy. `flutter test integration_test --flavor dev` và contract Emulator: deferred to epic QA.

**Rủi ro còn lại:** như lượt đầu. Riêng ngân sách tra cứu nay đã được kiểm ở mức 20 trên Emulator; production vẫn cần khớp cách Emulator đếm.
