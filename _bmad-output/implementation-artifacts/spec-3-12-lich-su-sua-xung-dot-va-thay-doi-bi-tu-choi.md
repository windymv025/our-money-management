---
title: 'Story 3.12: Lịch sử sửa, xung đột và thay đổi bị từ chối'
type: 'feature'
created: '2026-12-01'
baseline_revision: 'b4ac35b021de8d9dcea0d131e2af8c10a0d45292'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-3b-outbox-giu-xac-nhan-va-chi-bao-cho-dong-bo.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-11-sua-xoa-va-khoi-phuc-giao-dich.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** `LedgerWriter` đã ghi mục `history` cho mỗi lần sửa/xoá/khôi phục nhưng không ai đọc; outbox (3.3b) chỉ biết `rejected` mà không biết vì sao, không ghi `rejected_version`, không phát hiện bản sửa đã nhận rồi bị ghi đè, không phát hiện lệch giờ, và bản bị từ chối không bao giờ hiện cho người dùng (bị xoá âm thầm khi đăng xuất/rời Hộ). Hai người cùng sửa offline thì người thua không biết, và không xem được bản của mình.

**Approach:** Đồng bộ thêm collection `history` (chung + vùng riêng) vào `LedgerStore` và hiện mục "Lịch sử sửa" trong S12. Outbox phân loại lý do từ chối theo đúng thứ tự AD-20 bằng cách đọc trạng thái máy chủ (kèm đo giờ máy chủ bằng một document thăm dò), ghi `rejected_version` cho bản sửa cũ hơn, giữ bản lệch giờ trên máy rồi gửi lại khi giờ đã đúng, và phát hiện bản bị ghi đè từ biên nhận 30 ngày. Giao diện: dòng "Bản sửa của bạn không được giữ — xem Lịch sử sửa", gờ lỗi + lý do trên dòng bị từ chối, Home "N thay đổi cần xem lại" mở màn "Thay đổi cần xem lại" (có mục "Không đồng bộ được": xem lại, Sao chép, Bỏ), thông báo một lần không chặn, S36 và màn rời Hộ nêu số bản bị từ chối.

## Boundaries & Constraints

**Always:**
- **Đọc lịch sử (AD-8, AD-21):** thêm `LedgerChannel.sharedHistory` (`households/{hid}/history`) và `privateHistory` (`households/{hid}/private/{membershipId}/history`), cùng cơ chế delta/mốc/đối soát như các kênh khác, không `limit`. `LedgerSourceState.history` + `LedgerSnapshot(history:)` với `historyOf(transactionId)`. Mục lịch sử không có lớp lạc quan (cache Firestore đã có ghi chờ). Đọc `before/after` bằng cùng mapper của `TransactionDto` (đường đọc nội dung không cần sáu trường giao thức) và cùng cách giải `pf:` như Giao dịch của vùng đó; `before` thiếu/không đọc được → `null`; mục không đọc được → bỏ qua và báo một lần qua `LedgerReadError` (không nội dung).
- **Domain lịch sử `lib/domain/transactions/edit_history.dart` (mới, thuần):** `HistoryEntry {id, transactionId, WriteOp op, Transaction? before, Transaction after, String editedBy, DateTime editedAt, bool rejectedVersion}` (`editedBy/editedAt` = `created_by/created_at` của mục). `List<HistoryEntry> transactionHistory(LedgerSnapshot s, String transactionId)`: mục của Giao dịch và của khoản phí có `feeOf == transactionId`, sắp `editedAt` giảm dần rồi `id` giảm dần. `List<HistoryFieldChange> historyChanges(HistoryEntry e)`: chỉ cho `update` và `rejectedVersion` có `before`; so sánh số tiền (kèm tiền tệ), `toAmount`, Danh mục, Tài khoản tiền/Nguồn, Đích, ngày (`occurredOn`) + giờ (`occurredAt`), ghi chú, Tag; trường không đổi không xuất hiện; `delete/restore` không có dòng thay đổi.
- **Hiển thị lịch sử trong S12** (`edit_history_section.dart` mới, đặt sau các trường, trước nút): tiêu đề "Lịch sử sửa"; mỗi mục một khối: dòng đầu "<Sửa | Xoá | Khôi phục | Bản sửa không được giữ> · <tên Thành viên> · <ngày giờ máy>"; mục của khoản phí có tiền tố "Phí: "; dòng thay đổi "<Nhãn trường>: <trước> → <sau>" (giá trị trống → "Trống"; Danh mục/Tài khoản tiền tra tên trong snapshot như `BookLabels`; `PrivateFundOf` → nhãn Quỹ riêng hiện có). Mục cuối luôn là "Tạo · <Người tạo> · <lúc tạo>" lấy từ Giao dịch (tạo mới không có mục). Mục `rejectedVersion`, và mục của chính người dùng trùng biên nhận bị ghi đè (cùng `transactionId` + `editedAt`), có nhãn phụ "Không được giữ" (biểu tượng `history`). Chưa có mục nào → chỉ có dòng "Tạo". Mỗi khối là một node đọc liền mạch. Mọi Thành viên đọc được Giao dịch đều thấy (Rules đọc `history` đã có).
- **Phân loại từ chối (AD-20), domain `lib/domain/sync/sync_issues.dart` (mới, thuần):** `enum RejectReason {lostPermission, oldSchema, deleted, clockSkew, olderEdit, unknown}`; `RejectionFacts {bool canWrite, int minWriteSchema, int batchSchema, bool targetDeleted, DateTime batchEditedAt, DateTime serverNow, DateTime? serverEditedAt, bool isUpdate}`; `RejectReason classifyRejection(RejectionFacts f)` theo đúng thứ tự: `!canWrite` → lostPermission; `minWriteSchema > batchSchema` → oldSchema; `targetDeleted` (op không phải `restore`) → deleted; `batchEditedAt > serverNow + 5 phút` → clockSkew; `isUpdate && serverEditedAt >= batchEditedAt` → olderEdit; còn lại → unknown.
- **Outbox (`lib/data/firestore/outbox/`):**
  - `OutboxEntry` thêm `reason` (`null` = chưa phân loại), `clockOffset` (giờ máy − giờ máy chủ lúc phân loại), `rejectedVersionWritten`, `seenAt`, `announcedAt`; `OutboxReceipt` thêm `seenAt`, `announcedAt`; JSON đọc được bản cũ (thiếu trường = null/false).
  - `OutboxServer` thêm `readRejectionFacts(entry)` (đọc `Source.server`: `members/{uid}` — `status == active`, `role ∈ {owner, editor}`, `write_locked != true`, đọc bị `permission-denied` → `canWrite = false`; `config/app.min_write_schema` (mặc định 1); document đích của từng mark: `deleted_at`, `edited_at`; `serverNow()`), `serverNow()` và `writeRejectedVersion(entry)`; lỗi mạng → `null`/`false`, không ném. Gộp nhiều mark: `batchSchema` = `schema_version` của batch; `targetDeleted` = có mark `update`/`delete` mà document đích có `deleted_at`; `isUpdate` = có mark `update`; `serverEditedAt` = `edited_at` lớn nhất của document đích các mark `update` (thiếu → `null`).
  - **Đo giờ máy chủ:** `serverNow()` ghi `users/{uid}/clock/now` `{at: serverTimestamp()}` rồi đọc lại từ máy chủ; Rules mới chỉ cho chủ document ghi đúng khoá `at == request.time` và đọc. Bộ nhớ: lấy đồng hồ của `MemoryLedgerServer`.
  - **Vòng settle** (vẫn dưới khoá thiết bị, chỉ khi online) sau phần batch chờ như cũ: (1) batch `rejected` chưa có `reason` → đọc facts, phân loại, lưu `reason` (+ `clockOffset`); (2) `olderEdit` chưa `rejectedVersionWritten` → ghi `rejected_version`; (3) `clockSkew` → đo lại giờ, nếu giờ máy − giờ máy chủ ≤ 4 phút thì đóng dấu lại (`OutboxEntry.restamped`) và gửi lại như batch chờ. `rejected()` trong phiên tự gọi `settle()` (không chờ). `outboxSettler` thêm lần chạy khi app trở lại foreground.
  - **`rejected_version`:** với mỗi mục `history` trong `writes` của batch `olderEdit`, ghi một document mới cùng vùng, ID `companionId(transactionId, 'rejected:{writeId}')`, giữ `transaction_id`, `before`, `after` (đã đặt bí danh), `created_by`, `created_at` (= `edited_at` của bản thua), thêm `rejected_version: true`, `write_op: update` và dấu ghi mới (`write_id` UUID v7 mới, `edited_at` = giờ máy, `server_updated_at`). Dựng bằng `HistoryDto` trong `data/firestore/` (không màn hình nào dựng). Bị từ chối hoặc lỗi → thử lại vòng sau, không báo lỗi riêng.
  - **`restamped({writeId, editedAt})`:** `editedAt` mới = `editedAt` cũ − `clockOffset`; viết lại `write_id`, `edited_at` mọi write; `deleted_at` của write `delete` = `editedAt` mới; mục `history` đổi ID theo `history:{writeId mới}` (và `id`, `created_at`); dựng lại `marks`; trạng thái `pending`, `reason` null. Bản cũ bị thay (không còn hai bản).
  - **Biên nhận bị ghi đè:** `syncReview` (dưới) phát hiện; outbox chỉ giữ `seenAt/announcedAt` của biên nhận.
  - `SyncIssuesRepository` (port mới trong `lib/domain/sync/`): `watch()` → `SyncIssues` (theo Hộ: `List<RejectedChange>`, `List<EditReceipt>`), `markSeen(householdId, transactionId)`, `markAnnounced(householdId, keys)`, `drop(householdId, writeId)`. `LedgerOutbox` cài đặt port này (cùng instance với `PendingChangesRepository`); `RejectedChange {writeId, householdId, reason?, editedAt, rejectedAt, changeCount, documentIds, List<Transaction> transactions (bản của tôi, đọc từ `writes`), int otherCount, seen, announced, rejectedVersionWritten}`; `EditReceipt {householdId, documentId, editedAt, serverUpdatedAt?, seen, announced}`. Bản `olderEdit` đã ghi `rejected_version` và đã `seen` → outbox tự bỏ (bản thua đã nằm trên máy chủ). Bản `memory` (`MemorySyncIssuesRepository`) cho test.
- **Domain `syncReview(...)` (thuần, cùng file):** vào `SyncIssues` của Hộ đang mở, `LedgerSnapshot`, `uid`; ra `SyncReview {Set<String> lostIds, Map<String, RejectReason?> rejectedIds, List<RejectedChange> rejected, List<String> overwrittenIds, int count}`:
  - biên nhận bị ghi đè: Giao dịch hiện tại có `updatedBy != uid` và `receipt.editedAt < tx.editedAt < receipt.serverUpdatedAt` (dùng biên nhận mới nhất của tôi cho document đó; thiếu `serverUpdatedAt` → bỏ qua);
  - `lostIds` = Giao dịch bị ghi đè chưa `seen` ∪ document của batch `olderEdit` chưa `seen`;
  - `rejectedIds` = document của batch bị từ chối với lý do khác `olderEdit` (kể cả `null`);
  - `count` = số batch bị từ chối còn giữ + số Giao dịch bị ghi đè chưa `seen` = "N thay đổi cần xem lại".
- **Giao diện:**
  - `transaction-row` (Sổ, Home) và bảng S14: Giao dịch trong `lostIds` → dòng `body-sm` dưới meta, biểu tượng `history`, chữ `onSurfaceVariant`: "Bản sửa của bạn không được giữ — xem Lịch sử sửa"; trong `rejectedIds` → gờ trái 4px `error` + `field-error` dưới meta nêu tiêu đề lý do. Câu đọc của dòng thêm đúng chữ đó. S14 đặt chữ dưới chữ Loại như pending pill.
  - S12: mở S12 của Giao dịch có trong store → `markSeen` (sau khung đầu); Giao dịch trong `rejectedIds` → `field-error` tiêu đề lý do + `TextButton` "Xem thay đổi cần xem lại".
  - Home (ngay sau dòng "N Giao dịch chờ đồng bộ", hiện cả khi có cảnh báo Safari): khi `count > 0` một hàng chạm được key `home-sync-review`, cao ≥ 48dp, biểu tượng `error_outline` màu `error`, chữ "N thay đổi cần xem lại" (plural), mũi tên → `AppRoutes.syncReview`.
  - **Màn "Thay đổi cần xem lại"** (`lib/presentation/sync/sync_review_screen.dart` mới, route gốc `/sync-review`, không bottom-nav, mọi kích thước): mục "Bản sửa không được giữ" (`overwrittenIds` chưa `seen`, dùng `TransactionRow`, chạm → S12) và mục "Không đồng bộ được" (mọi `RejectedChange`, mới nhất trước): thẻ gồm tiêu đề lý do + câu cách xử lý, "Sửa lúc <ngày giờ>", từng Giao dịch (câu ngắn: loại + số tiền + Danh mục/"Nguồn → Đích" + ngày) và "và N thay đổi khác" nếu `otherCount > 0`; nút "Sao chép" (chép văn bản thuần vào clipboard, snackbar "Đã sao chép"), "Xem Lịch sử sửa" (chỉ `olderEdit`, mở S12), "Bỏ" (hộp thoại "Bỏ thay đổi này?" / "Thay đổi này chỉ nằm trên máy này. Bỏ rồi thì không lấy lại được.", "Huỷ" tiêu điểm đầu, "Bỏ" màu `error` → `drop`). Trống → `EmptyState` "Không có gì cần xem lại" / "Thay đổi không đồng bộ được và bản sửa không được giữ sẽ hiện ở đây.".
  - Tiêu đề/cách xử lý theo lý do: lostPermission "Bạn không còn quyền ghi ở Hộ này" / "Hỏi Chủ hộ cấp lại quyền rồi ghi lại."; oldSchema "Bản app này đã cũ" / "Cập nhật app rồi ghi lại."; deleted "Giao dịch đã bị xoá trên máy khác" / "Khôi phục trong Thùng rác nếu cần rồi sửa lại."; clockSkew "Kiểm tra giờ trên máy" / "Giờ trên máy này nhanh hơn giờ thật quá 5 phút. Chỉnh lại giờ; thay đổi vẫn nằm trên máy và tự gửi lại."; olderEdit "Bản sửa của bạn không được giữ" / "Có bản sửa mới hơn. Bản của bạn nằm trong Lịch sử sửa."; unknown "Máy chủ không nhận thay đổi này" / "Sao chép nội dung rồi ghi lại nếu cần."; `null` "Đang tìm lý do" / "App sẽ kiểm tra khi có mạng.".
  - **Thông báo một lần** (`sync_issue_announcer.dart` mới, gắn trong `AppShell`): khi Hộ đang mở có vấn đề mới chưa `announced` (batch đã có `reason`, hoặc Giao dịch bị ghi đè): đúng một snackbar (key `sync-issue-snackbar`, không hành động, không cướp tiêu điểm): một batch → "1 thay đổi bị từ chối: <tiêu đề lý do>" (olderEdit hoặc ghi đè → "Bản sửa của bạn không được giữ — xem Lịch sử sửa"); nhiều → "N thay đổi cần xem lại"; rồi `markAnnounced`. Không hộp thoại chặn.
  - S36: khi có bản bị từ chối (mọi Hộ) thêm câu "N thay đổi không đồng bộ được trên máy này sẽ bị bỏ khi đăng xuất."; màn rời Hộ: cùng ý cho Hộ đó ("N thay đổi không đồng bộ được sẽ bị bỏ."). Luồng đăng xuất/rời Hộ không đổi.
- Chuỗi chỉ qua ARB `vi`/`en` có `@key.description`; key có placeholder → override ở `test/support/long_text_localizations.dart`. Log/Analytics/báo lỗi không chứa số tiền, ghi chú, tên, nội dung `writes`. `domain/` thuần Dart (`no_double_test`); presentation không import `data/`; chỉ `lib/data/` import Firebase.

**Never:**
- Không đổi Rules của `history`/`transactions` (bản `rejected_version` phải lọt qua rule hiện có); không đổi Functions, `.github/`; không thêm package; không xoá cứng.
- Không ghép từng trường khi xung đột; không hộp thoại chặn; không gửi lại batch bị từ chối (trừ batch lệch giờ đã đóng dấu lại); không ghi `rejected_version` cho lý do khác `olderEdit`, cũng không cho bản đã nhận rồi bị ghi đè.
- Không làm "Xuất ra file" (Epic 5), Quỹ riêng có tên / `repin` / đổi vùng (Epic 6), lịch sử cho Tài khoản tiền/Danh mục, khôi phục một phiên bản cũ từ lịch sử.
- Không chạy test trên `dev`/`prod`, không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Xem lịch sử | Chi tạo bởi Minh, Lan sửa 392.000 → 400.000 và ghi chú, rồi Minh xoá, rồi khôi phục | S12 "Lịch sử sửa": Khôi phục · Minh; Xoá · Minh; Sửa · Lan với "Số tiền: 392.000 ₫ → 400.000 ₫", "Ghi chú: Đi chợ → Chợ sáng"; Tạo · Minh | Thành viên chưa tải tên → chỉ giờ |
| Tạo mới | ghi Chi mới | không có mục `history`; S12 chỉ có dòng "Tạo" | — |
| Chuyển khoản có phí | sửa phí 3.300 → 5.000 | mục của Chuyển khoản và mục "Phí: …" với "Số tiền: 3.300 ₫ → 5.000 ₫" | — |
| Xung đột offline | Minh (T1) và Lan (T2 > T1) cùng sửa offline; Lan lên trước, Minh lên sau | bản Lan giữ nguyên cả Giao dịch; Minh: batch `rejected` → `olderEdit` → document `rejected:{writeId}` có `rejected_version: true`; dòng của Minh "Bản sửa của bạn không được giữ — xem Lịch sử sửa"; Home "1 thay đổi cần xem lại"; một snackbar; S12 có mục "Bản sửa không được giữ"; mở S12 → dòng mất, batch tự bỏ, Home ẩn | ghi `rejected_version` lỗi → giữ, thử lại vòng sau |
| Bị ghi đè sau khi nhận | Minh sửa T1 offline, lên máy chủ lúc S1; Lan sửa T2 (T1 < T2 < S1) lên sau | listener nhận bản Lan → Minh thấy cùng dòng/Home/snackbar; mục `after` của Minh trong lịch sử có nhãn "Không được giữ"; mục "Bản sửa không được giữ" ở màn xem lại | Lan sửa T2 > S1 → không phải xung đột |
| Lệch giờ | máy nhanh 10 phút, sửa rồi đồng bộ | batch `rejected` → `clockSkew`, `clockOffset ≈ 10 phút`; dòng có gờ lỗi "Kiểm tra giờ trên máy"; snackbar "1 thay đổi bị từ chối: Kiểm tra giờ trên máy"; batch còn trên máy | sau khi chỉnh giờ (lệch ≤ 4 phút) vòng settle đóng dấu lại `edited_at − 10 phút`, gửi lại, rồi phân loại lại nếu bị từ chối |
| Mất quyền | Chủ hộ đổi tôi thành Người xem trước khi batch lên | `lostPermission`; thẻ "Bạn không còn quyền ghi ở Hộ này" | đọc `members` bị từ chối → cũng `lostPermission` |
| Schema cũ | `config/app.min_write_schema` > `schema_version` của batch | `oldSchema` | — |
| Đã bị xoá | máy khác xoá Giao dịch, tôi sửa offline | `deleted` (xoá thắng sửa) | op `restore` không bao giờ ra `deleted` |
| Không rõ | Rules từ chối vì lý do khác | `unknown` | — |
| Offline | batch bị từ chối khi chưa phân loại | thẻ "Đang tìm lý do"; phân loại khi online | — |
| Sao chép / Bỏ | thẻ Không đồng bộ được | Sao chép → clipboard có câu từng Giao dịch, snackbar "Đã sao chép"; Bỏ → xác nhận → thẻ mất, Home giảm | Huỷ → không đổi |
| Đăng xuất/rời Hộ | 2 bản bị từ chối | S36/màn rời Hộ có câu "2 thay đổi không đồng bộ được … sẽ bị bỏ" | — |
| Quỹ riêng | Thu/Chi trong vùng riêng của Lan | chỉ Lan đọc được lịch sử (Rules); Chuyển khoản: phía Quỹ hiện nhãn Quỹ riêng ở mọi phiên bản | — |
| 200% / 360 px | vi, en | S12 có lịch sử, màn xem lại, dòng có thông báo, Home không tràn | — |

</intent-contract>

## Code Map

- `lib/domain/ledger/ledger_store.dart` -- `LedgerChannel` L15–45 (+2 kênh, `isPrivate`), `LedgerSourceState` L77–133 (+`history`), dựng `LedgerSnapshot` L419–425 (`loaded` = mọi kênh).
- `lib/domain/ledger/ledger_rules.dart` L14–60 `LedgerSnapshot` (+`history`, `historyOf`).
- `lib/domain/ledger/ledger_writer.dart` -- `WriteOp` L10–44; `TransactionChange` L71–125 (`before` chỉ có ở update). Không sửa.
- `lib/domain/core/ids.dart` L92–97 `companionId(primaryId, role)`.
- `lib/data/firestore/ledger_writer/ledger_write_plan.dart` L243 (`hasHistory`), L538–559 (dựng mục `history`: `before`/`after` = `TransactionDto.content()` đã đặt bí danh). Không sửa.
- `lib/data/firestore/ledger_writer/history_dto.dart` L8–117 (`HistoryFields`, `HistoryDto.fromMap` L56 chưa ai gọi, `extra` giữ `rejected_version`); `transaction_dto.dart` `fromMap` L172 (đòi `WriteStamp`), `content()` L293; `ledger_fields.dart` `historyCollection` L46, `ledgerZonePath` L62, `WriteStamp` L129–173.
- `lib/data/firestore/sync/ledger_feed.dart` -- `channelCollection/channelPath` L24–39, `LedgerReadError` L47, `LedgerFeed` L123+ (map theo kênh, giải `pf:`); `firestore_ledger_source.dart` `_startChannel` L144–184, `_reconcile` L214; `firestore_values.dart` `dataFromFirestore` (đổi `Timestamp` lồng nhau); `lib/data/memory/memory_ledger_source.dart` L18/L103 (lặp `LedgerChannel.values`).
- `lib/data/firestore/outbox/outbox_entry.dart` -- `OutboxStatus` L8, `OutboxMark` L32 (`historyPath`), `OutboxReceipt` L64, `OutboxEntry` L96, `confirm` L178, `reject` L186, `inEpoch` L191, JSON L246–346, `marksOf` L216–242.
- `lib/data/firestore/outbox/ledger_outbox.dart` -- `OutboxServer` L65–86, `LedgerOutbox` L103, `rejected` L206, `discard` L268, `clear` L289, `_settleRound` L308–350 (thoát sớm khi không có batch chờ — phải đổi), `_pendingNow` L465, `_publish`.
- `lib/data/firestore/outbox/firestore_outbox_server.dart` -- `readMarks` L42–75 (khuôn đọc `Source.server` + bắt `permission-denied`), `resend` L77, `committedReceipts`, `_receipt` L134; `lib/data/memory/memory_outbox_server.dart` L14–48; `lib/data/memory/memory_ledger_writer.dart` `_allows` L207–230, `_maxSkew` L277, `_existingOps` L289.
- `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart` L66/L80 (outbox `record`/`committed`), `commitPlannedWrites` L106–151.
- `lib/domain/sync/pending_changes_repository.dart` (khuôn port + `PendingChanges`); `lib/data/memory/memory_pending_changes_repository.dart` (khuôn bản memory).
- `lib/app/bootstrap.dart` L193–203 (dựng outbox), L254 (override `pendingChangesRepositoryProvider` → thêm `syncIssuesRepositoryProvider` cùng instance).
- `lib/app/providers.dart` -- `pendingChangesRepository` L496, `pendingChanges` L504, `outboxSettler` L552–590 (thêm foreground), `ledgerScopeProvider` L722, `ledgerStateProvider` L770, `appClockProvider` L401.
- `firestore.rules` -- `match /users/{uid}` L138–199 (thêm `match /clock/{docId}` bên trong), `history` L488–501 và vùng riêng L558–571 (không đổi), `canRecord` L315, `stampedWrite` L330.
- `test/rules/firestore.test.ts` L54–55 (danh sách đường dẫn bị từ chối dưới `users/` — giữ đúng), describe `users/{uid}` L234; `test/rules/ledger.test.ts` `newHistory()` L172, role table L260/L349–353, protocol L609, history L779–840.
- `lib/presentation/book/transaction_detail.dart` -- view L93, `build` L214–413 (trường L298–341, chèn lịch sử sau L379, nút L380–409), `_DetailField` L418; `open_transaction_detail.dart` L31–69 (chọn tab theo path L54–58 → cần mặc định `book` khi mở từ `/sync-review`).
- `lib/presentation/book/transaction_row.dart` -- `build` L231–389 (meta L298 trong Column L273–300, Semantics L350–358); `book_labels.dart` `memberName` L107, `spokenSentence` L148–177, `isEntryPending` L215; `book_table.dart` L299/L393/L612 (pending dưới Loại); `book_providers.dart` `memberNamesProvider` L153, `pendingIdsProvider` L172.
- `lib/presentation/home/home_body.dart` L85–122 (dòng chờ đồng bộ, `warned`); `lib/presentation/shell/app_shell.dart` L82–92; `lib/presentation/sync/pending_sync_pill.dart`, `offline_banner.dart`.
- `lib/presentation/auth/sign_out_dialog.dart` (S36, `ConfirmDialog` body); `lib/presentation/household/household_exit_gate.dart` `_Notice` L114–180.
- `lib/app/router.dart` -- `AppRoutes` L48–227, route gốc L260–345 (khuôn `editTransactionPath` L191, L319–333).
- `lib/presentation/common/confirm_dialog.dart`, `empty_state`, `failure_message.dart`; khuôn nút xoá `error` ở `transaction_detail.dart` L143–211.
- ARB: `failureSyncRejected` L27 (đã nhắc "Không đồng bộ được"), `homePendingSyncCount` L1236, `pendingSyncCount` L99, `signOutPendingBody` L456, `householdExit*` L1202–1221.
- Test: `test/contract/outbox_contract.dart` (`OutboxHarness` L19–72: `serverWrite`, `serverDoc`, `setClock`, `reopen`; các ca từ chối L343/L381/L424 chỉ là bản sửa cũ hơn), `test/data/memory/memory_outbox_test.dart`, `integration_test/outbox_contract_test.dart` (`_EmulatorOutboxHarness` L38, `min_write_schema` L200), `test/data/firestore/outbox/{ledger_outbox,outbox_entry,firestore_outbox_server}_test.dart`, `test/contract/ledger_writer_contract.dart` L128, `test/data/firestore/ledger_writer/ledger_dtos_test.dart` L473–500, `test/support/{book_harness,shell_harness,ledger_seed,long_text_localizations}.dart`, `test/presentation/{book,home,auth,household}/…`, `test/presentation/layout_stress_test.dart`.
- `integration_test/app_test.dart` -- `_editDeleteRestore` L3378–3544 (ảnh cuối `23e`), offline `_liveSyncAndOffline` L2255–2386 (`disableNetwork`, đọc outbox), REST `_softDeleteTransactionOnServer` L3549 (khuôn ghi `update` như Thành viên khác), `_writeTransactionOnServer` L3592, `_readTransactionWhere` L3652, `_readLedgerDocs` L3673, `_syncMemberUid` L2189.
- `docs/firebase-environments.md` L452 ("`history` is not read yet (Story 3.12)").

## Tasks & Acceptance

**Execution:**
- `lib/domain/transactions/edit_history.dart` (mới), `lib/domain/ledger/ledger_rules.dart`, `ledger_store.dart` -- `HistoryEntry`, `transactionHistory`, `historyChanges`; snapshot/state có lịch sử; 2 kênh mới.
- `lib/data/firestore/sync/ledger_feed.dart`, `firestore_ledger_source.dart`, `lib/data/memory/memory_ledger_source.dart`, `history_dto.dart`/`transaction_dto.dart` -- đọc kênh lịch sử, đọc nội dung `before/after`, giải `pf:`.
- `lib/domain/sync/sync_issues.dart` (mới) -- `RejectReason`, `RejectionFacts`, `classifyRejection`, `RejectedChange`, `EditReceipt`, `SyncIssues`, `SyncIssuesRepository`, `SyncReview`, `syncReview`.
- `lib/data/firestore/outbox/outbox_entry.dart`, `ledger_outbox.dart`, `firestore_outbox_server.dart`, `lib/data/memory/memory_outbox_server.dart`, `lib/data/memory/memory_sync_issues_repository.dart` (mới) -- trường mới, `restamped`, phân loại/ghi `rejected_version`/giữ và gửi lại lệch giờ trong settle, `serverNow`, port `SyncIssuesRepository`.
- `firestore.rules` -- `users/{uid}/clock/{docId}`: `get` và `create/update` chỉ chủ, `docId == 'now'`, khoá đúng `['at']`, `at == request.time`; `delete` cấm.
- `lib/app/providers.dart`, `bootstrap.dart` -- `syncIssuesRepositoryProvider`, `syncIssuesProvider`, `syncReviewProvider` (Hộ đang mở), override cùng outbox, settler khi foreground.
- `lib/presentation/book/edit_history_section.dart` (mới), `transaction_detail.dart`, `open_transaction_detail.dart`, `transaction_row.dart`, `book_table.dart`, `book_labels.dart` -- lịch sử S12, `markSeen`, dòng không được giữ / gờ lỗi, câu đọc.
- `lib/presentation/sync/sync_review_screen.dart`, `sync_issue_announcer.dart` (mới), `lib/app/router.dart`, `lib/presentation/shell/app_shell.dart`, `lib/presentation/home/home_body.dart` -- màn xem lại, route `/sync-review`, thông báo một lần, hàng Home.
- `lib/presentation/auth/sign_out_dialog.dart`, `lib/presentation/household/household_exit_gate.dart` -- câu số bản bị từ chối.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- mọi chuỗi ở Boundaries (nhãn thao tác, "Tạo", "Phí: ", "Trống", nhãn trường, "Không được giữ", dòng không được giữ, 7 cặp tiêu đề/cách xử lý lý do, "N thay đổi cần xem lại" plural, tiêu đề màn và hai mục, "Sửa lúc …", "và N thay đổi khác" plural, Sao chép/Đã sao chép/Xem Lịch sử sửa/Bỏ + hộp thoại, trống, "1 thay đổi bị từ chối: …", câu S36/rời Hộ plural, "Xem thay đổi cần xem lại"); `en` dịch sát nghĩa.
- `docs/firebase-environments.md` -- sửa dòng `history` (đã đọc từ 3.12) và thêm `users/{uid}/clock/now`.
- `test/domain/transactions/edit_history_test.dart`, `test/domain/sync/sync_issues_test.dart` (mới) -- thứ tự/phí/không có mục tạo, `historyChanges` từng trường + không đổi thì không có dòng; `classifyRejection` mọi lý do và đúng thứ tự khi nhiều điều kiện cùng đúng (biên 5 phút, `restore` + đã xoá); `syncReview` (ghi đè: trong/ngoài khoảng, của chính mình, thiếu `serverUpdatedAt`, đã seen; olderEdit seen/chưa; `count`).
- `test/data/firestore/outbox/{outbox_entry,ledger_outbox}_test.dart`, `test/data/firestore/sync/…`, `test/data/memory/…` -- JSON cũ/mới, `restamped` (ID history mới, `deleted_at`, marks), settle phân loại/ghi `rejected_version`/thử lại/tự bỏ khi seen/giữ lệch giờ rồi gửi lại khi ≤ 4 phút, `drop`, `markSeen/markAnnounced`; feed đọc lịch sử chung/riêng, `pf:`, mục hỏng.
- `test/contract/outbox_contract.dart` (+ harness memory và `integration_test/outbox_contract_test.dart`) -- một ca cho mỗi lý do (mất quyền: đổi vai trò người ghi thành viewer trên máy chủ; schema cũ; đã bị xoá; lệch giờ: `setClock` +10 phút rồi chỉnh lại → batch lên với `edited_at` đã trừ lệch; bản sửa cũ hơn: có `rejected_version` trên máy chủ; không rõ) chạy trên memory và Firestore Emulator. Harness thêm thao tác cần thiết.
- `test/rules/firestore.test.ts`, `test/rules/ledger.test.ts` -- `clock/now`: chủ ghi `at == request.time` được, sai giờ/khoá lạ/người khác/xoá bị từ chối; mục `history` có `rejected_version: true` do Người ghi tạo được, Người xem bị từ chối, không sửa được sau đó.
- `test/presentation/book/edit_history_section_test.dart` (mới), `transaction_detail_test.dart`, `book_screen_test.dart`, `book_table_test.dart`, `test/presentation/home/home_body_test.dart`, `test/presentation/sync/{sync_review_screen,sync_issue_announcer}_test.dart` (mới), test S36 và màn rời Hộ, `layout_stress_test.dart` (S12 có lịch sử, màn xem lại, dòng có thông báo ở 200% vi/en 360×800), golden light `sync_review_compact.png` và `transaction_detail_history_compact.png` (Windows + Linux qua WSL `Ubuntu`); tạo lại golden nào đổi.
- `integration_test/app_test.dart` -- bước mới `_editHistoryAndConflict` sau `_editDeleteRestore`: sửa online → S12 "Lịch sử sửa" có mục Sửa với số tiền trước → sau (`24a`); `disableNetwork` → sửa Giao dịch đó trên máy → REST ghi `update` của `_syncMemberUid` với `edited_at` muộn hơn → `enableNetwork` → dòng "Bản sửa của bạn không được giữ — xem Lịch sử sửa" và Home "1 thay đổi cần xem lại" (`24b`), máy chủ có document lịch sử `rejected_version: true`; mở màn xem lại (`24c`) → "Xem Lịch sử sửa" → S12 có mục "Bản sửa không được giữ" (`24d`) → quay lại Home: hàng xem lại đã ẩn.

**Acceptance Criteria:**
- Given một Giao dịch được sửa, xoá hoặc khôi phục, when mở S12 trên bất kỳ máy nào của Thành viên được xem nó, then "Lịch sử sửa" liệt kê từng phiên bản theo thời gian (ai, lúc nào, trước → sau) và dòng "Tạo"; tạo mới không sinh mục.
- Given batch bị từ chối vì từng lý do của AD-20, when vòng settle chạy online, then lý do lưu đúng thứ tự, batch nằm ở "Không đồng bộ được" (Sao chép, Bỏ), Home có "N thay đổi cần xem lại" và có đúng một thông báo không chặn; contract test từng lý do đạt trên memory và Firestore Emulator.
- Given hai người cùng sửa offline (hoặc bản đã nhận bị ghi đè), when đồng bộ, then cả Giao dịch theo bản `edited_at` muộn hơn, bản thua xem được trong Lịch sử sửa, người thua thấy dòng thông báo tới khi mở S12.
- Given đồng hồ máy nhanh hơn máy chủ > 5 phút, when đồng bộ bản sửa, then báo "Kiểm tra giờ trên máy", bản sửa nằm trên máy và tự gửi lại sau khi giờ đúng.
- Given các lệnh ở Verification, when chạy, then đều đạt; integration test Android có bước lịch sử và xung đột đạt trên Firebase Emulator.

## Spec Change Log

## Review Triage Log

### 2026-12-01 — Review pass
- verdicts: 41 findings — high 0, medium 0, low 34, false 7, maybe-false 0
- findings:
  - `[false]` `[reject]` (blind) `_dropRolledBack` xoá Giao dịch khi bản sửa bị từ chối — listener delta lọc `server_updated_at >= mốc` (`firestore_ledger_source.dart` `_startChannel`), bản chờ có `serverTimestamp` chưa giải không khớp bộ lọc khoảng nên feed giữ bản máy chủ (`serverMicros != null`), không bị xoá; ở mốc 0 (cả collection) SDK trả lại bản máy chủ trong kết quả nên vẫn có mặt.
  - `[low]` `[patch]` (blind) Phân loại lệch giờ so với giờ máy chủ lúc phân loại, không phải lúc bị từ chối — đã vá: `serverAtRefusal = serverNow − max(0, giờ máy − rejectedAt)` dùng cho phép so `clockSkew`; thêm test phân loại muộn 1 giờ.
  - `[low]` `[patch]` (blind) `clockOffset` bị đánh giá thấp khi phân loại muộn — cùng gốc, `ahead = editedAt − serverAtRefusal`; thêm test chỉnh giờ trước khi phân loại.
  - `[low]` `[patch]` (blind) `olderEdit` của Tài khoản tiền/nhóm/Danh mục bị đánh dấu đã ghi lịch sử dù không có gì — đã vá: `isUpdate`/`serverEditedAt` chỉ tính mark `update` có `historyPath` ⇒ lý do `unknown`; thêm test.
  - `[low]` `[reject]` (blind) Không đo được giờ máy chủ thì kẹt "Đang tìm lý do" — chỉ khi Rules `clock` chưa deploy hoặc bị từ chối; deploy luôn đi cùng Rules; vá cần thêm nhánh phân loại không có giờ.
  - `[low]` `[reject]` (blind) Ghi/đọc `clock/now` lặp cho từng batch mỗi vòng — batch bị từ chối hiếm, chi phí nhỏ; vá cần cache.
  - `[low]` `[reject]` (blind) `_issuesNow` giải mã mọi batch bị từ chối mỗi lần publish — thường 0 batch; vá cần cache.
  - `[low]` `[reject]` (blind) `historyOf` không dùng, `transactionHistory` quét mọi mục, kênh lịch sử chặn lần tải đầu — quy mô vài nghìn mục; tính vào `loaded` là quyết định của spec (Design Notes).
  - `[low]` `[patch]` (blind) S36/màn rời Hộ đếm cả `olderEdit` đã ghi `rejected_version` là "sẽ bị bỏ" — đã vá: `SyncIssues.lostIfDropped` bỏ qua bản đã an toàn trong lịch sử; test S36/rời Hộ cập nhật.
  - `[low]` `[reject]` (blind) Mở S12 từ màn xem lại dùng `go` nên Back về Sổ — quyết định của lượt triển khai để không dựng shell hai lần; vá cần đổi cấu trúc route.
  - `[low]` `[patch]` (blind) Hàng "N thay đổi cần xem lại" thiếu vai trò nút cho trình đọc màn hình — đã bọc `MergeSemantics` + `Semantics(button: true)`; test Home kiểm vai trò nút.
  - `[low]` `[reject]` (blind) Rules không kiểm `rejected_version`, Người ghi có thể tạo mục "không được giữ" giả — mô hình tin cậy có sẵn (Rules `history` chỉ kiểm hình dạng, `before/after` cũng không kiểm); spec cấm đổi Rules `history`.
  - `[false]` `[reject]` (blind) Import `sync_issues.dart` hai lần trong `providers.dart` — chỉ là cách tránh trùng tên với provider sinh ra, biên dịch đúng, không có hại cụ thể.
  - `[low]` `[reject]` (blind) Màn xem lại nháy "Không có gì cần xem lại" khi `syncIssuesProvider` đang tải — provider keepAlive đã tải từ lúc Home hiện hàng (count > 0); chỉ khi mở link sâu nguội.
  - `[false]` `[reject]` (edge) Bản sửa bị từ chối của Giao dịch cũ biến mất khỏi Sổ — cùng phản bác dòng blind đầu.
  - `[low]` `[reject]` (edge) Bản tạo chờ đọc từ cache lúc khởi động bị bỏ tạm khi snapshot máy chủ đầu tiên đến — chỉ nháy tới lúc SDK xác nhận (mở lại app khi còn ghi chờ và đang online); vá cần theo dõi nguồn của bản chờ.
  - `[low]` `[patch]` (edge) Phân loại muộn làm lệch giờ thành `unknown`/`olderEdit` — cùng gốc dòng blind thứ hai.
  - `[low]` `[patch]` (edge) `olderEdit` không có mục lịch sử báo sai và không bao giờ tự bỏ — cùng gốc dòng blind thứ tư.
  - `[low]` `[patch]` (edge) Biên nhận bị ghi đè của Giao dịch không hiện vẫn được đếm, màn xem lại trống — đã vá: `syncReview` bỏ Giao dịch không hiện (`ledgerVisibility`); thêm test.
  - `[low]` `[patch]` (edge) Chuyển khoản + phí cùng bị ghi đè đếm hai và hiện hai dòng — đã vá: phí của Chuyển khoản có trong snapshot gộp vào Chuyển khoản; thêm test (phí mồ côi vẫn đếm).
  - `[low]` `[patch]` (edge) Các lệnh đọc máy chủ khi phân loại không có timeout, giữ khoá thiết bị — đã thêm `.timeout(resendTimeout)` cho mọi `get(Source.server)` trong `readRejectionFacts`/`serverNow`.
  - `[false]` `[reject]` (edge) Không có `ScaffoldMessenger` thì thông báo mất — `AppShell` luôn nằm dưới `MaterialApp.router`, luôn có `ScaffoldMessenger`.
  - `[low]` `[patch]` (edge) Dòng đổi sang trạng thái bị từ chối khi đang có tiêu điểm bàn phím thì mất tiêu điểm — đã vá: `_RejectedEdge` luôn dựng cùng wrapper, chỉ đổi viền; test Sổ đọc bề rộng viền.
  - `[low]` `[reject]` (edge) App chết giữa `_keep(again)` và `_forget(now)` sinh bản trùng — cửa sổ vài mili giây; bản trùng bị từ chối và không mất dữ liệu; vá cần thao tác lưu nguyên tử.
  - `[low]` `[patch]` (edge) AC lệch giờ có thể hỏng khi phân loại muộn — cùng gốc dòng blind thứ hai.
  - `[low]` `[patch]` (edge) `olderEdit` của Tài khoản tiền/Danh mục không vào lịch sử, không tự bỏ — cùng gốc dòng blind thứ tư.
  - `[low]` `[patch]` (verification-gap) `rejectionFactsOf` loại `restore` khỏi `targetDeleted` không có test — thêm test: restore + đích đã xoá + batch nhanh > 5 phút ⇒ `targetDeleted` false, `clockSkew`.
  - `[low]` `[patch]` (verification-gap) Nhánh `ahead > lead` (chỉnh giờ trước khi phân loại) không có test — thêm test chỉnh giờ trước phân loại: `clockSkew`, gửi lại với `editedAt` là giờ thật (sai số ≤ 1 giây).
  - `[low]` `[patch]` (verification-gap) Đường "bị ghi đè sau khi nhận" chưa đi qua biên nhận thật của outbox — thêm test `ledger_outbox_test.dart` trên memory server: biên nhận có `serverUpdatedAt`, bản của Thành viên khác trong khoảng ⇒ `overwrittenIds` có Giao dịch.
  - `[low]` `[patch]` (verification-gap) Dòng Giao dịch trên thẻ của batch `create` bị từ chối chưa có test — thêm test `rejectedChangeOf` cho batch create: có Giao dịch, `otherCount == 0`.
  - `[false]` `[reject]` (intent) AC ghi `history` cùng batch, tạo mới không sinh mục, không được kiểm ở phía ghi — đã có từ 3.2: `test/contract/ledger_writer_contract.dart` L128/L190/L241 và `ledger_write_plan_test.dart`.
  - `[low]` `[reject]` (intent) "Mọi Thành viên" không có test giữa hai Thành viên — Rules `get-history` cho READERS có test vai trò (3.2); feed đọc collection chung không theo người ghi.
  - `[low]` `[reject]` (intent) Xung đột trong E2E giả lập Thành viên kia bằng REST — đúng khuôn E2E có sẵn (`_softDeleteTransactionOnServer`); Rules phía thua vẫn chạy thật.
  - `[low]` `[reject]` (intent) Gửi lại batch lệch giờ với `write_id`/`edited_at` mới khác câu chữ AD-20 — AC đòi "nằm trên máy tới khi chỉnh giờ"; quyết định ở Design Notes; vá là sửa spec.
  - `[low]` `[reject]` (intent) "Sao chép" là chép văn bản, không phải Sao chép Giao dịch (FR-51) — quyết định ở Design Notes; vá là sửa spec.
  - `[low]` `[reject]` (intent) Danh sách là màn riêng hai mục thay vì "danh sách lọc các dòng đó" — màn vẫn liệt kê đúng các dòng đó; quyết định ở Design Notes.
  - `[low]` `[reject]` (intent) Thẻ lý do "đã bị xoá" không có link Thùng rác — link Thùng rác của "Xoá thắng sửa" đã ở S12 (3.11); thêm nút là mở rộng giao diện.
  - `[false]` `[reject]` (intent) Test từng lý do trên Emulator không chạy trong CI — AGENTS: CI không có Android emulator, test chạy local trước PR; đã chạy 51/51 trên Firebase Emulator.
  - `[low]` `[patch]` (intent) Không có test Emulator/E2E cho bản bị ghi đè sau khi nhận — cùng gốc dòng verification-gap thứ ba (test đi qua outbox thật trên memory server).
  - `[low]` `[reject]` (intent) Rời Hộ chưa cho "xuất hoặc bỏ" — "Xuất ra file" là Epic 5 (epics Story 5.1); 3.12 chỉ nêu số bản bị bỏ.
  - `[false]` `[reject]` (intent) Phạm vi vượt AC (S36/rời Hộ, Bỏ, S14, `clock/now`) — mô tả, không phải lỗi; đến từ AD-20, UX-DR266 và mục hoãn của 3.3b.

## Design Notes

- **Lịch sử đi qua `LedgerStore`** (AGENTS: màn hình chỉ đọc store, không tự query): thêm 2 kênh thay vì query theo `transaction_id`; quy mô ≤ vài nghìn mục/năm, không cần index mới. Kênh lịch sử tính vào `loaded` như kênh khác cho đơn giản.
- **Đo giờ máy chủ bằng `users/{uid}/clock/now`:** Firestore không trả giờ máy chủ cho client; một lần ghi `serverTimestamp()` rồi đọc lại là cách rẻ, đúng tới vài giây (ngưỡng 5 phút) và chỉ chạy khi phân loại/kiểm lại lệch giờ (hiếm). Document chỉ có một mốc giờ, không có dữ liệu cá nhân.
- **Đóng dấu lại batch lệch giờ bằng `edited_at − lệch`:** gửi lại nguyên `edited_at` tương lai sẽ thắng mọi bản sửa thật về sau (hoặc bị chặn hàng giờ); dùng giờ thật lúc sửa giữ đúng FR-15 "bản sửa muộn hơn thắng", nếu thua thì đi đường `olderEdit` như thường. Chờ "giờ đã đúng" (≤ 4 phút, chừa 1 phút cho độ trễ) đúng câu AC "nằm trên máy tới khi chỉnh giờ".
- **ID `rejected:{writeId}` thay vì `history:{writeId}`:** dấu `history:{writeId}` là bằng chứng batch đã lên máy chủ (AD-20 xác nhận); dùng chung ID sẽ làm vòng đối chiếu sau hiểu nhầm là đã nhận.
- **Bản `olderEdit` tự bỏ sau khi đã ghi `rejected_version` và người dùng mở S12:** bản thua đã an toàn trên máy chủ, giữ trên máy chỉ làm "N thay đổi cần xem lại" không bao giờ về 0. Các lý do khác chỉ nằm trên máy nên chỉ người dùng bỏ.
- **"Sao chép" = chép văn bản vào clipboard:** AD-20 xếp "sao chép" cạnh "xuất" (file, Epic 5) như cách giữ nội dung; batch có thể gồm Tài khoản tiền/Danh mục nên không mở lại form ghi.
- **Màn "Thay đổi cần xem lại" chung cho hai loại:** UX chỉ có Home "N thay đổi cần xem lại → danh sách lọc các dòng đó" (UX-DR255/266), spine có danh sách "Không đồng bộ được" (readiness R30 ghi chưa có màn) — gộp làm một màn hai mục, route gốc vì Home mở nó trên mọi kích thước.

```dart
// Thứ tự AD-20: điều kiện đầu tiên đúng quyết định lý do.
RejectReason classifyRejection(RejectionFacts f) {
  if (!f.canWrite) return RejectReason.lostPermission;
  if (f.minWriteSchema > f.batchSchema) return RejectReason.oldSchema;
  if (f.targetDeleted) return RejectReason.deleted;
  if (f.batchEditedAt.isAfter(f.serverNow.add(clockSkewLimit))) return RejectReason.clockSkew;
  final server = f.serverEditedAt;
  if (f.isUpdate && server != null && !server.isBefore(f.batchEditedAt)) return RejectReason.olderEdit;
  return RejectReason.unknown;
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
- Emulator đang chạy sẵn, Android emulator: `flutter test integration_test --flavor dev` -- expected: đạt, gồm contract outbox từng lý do và bước lịch sử/xung đột.

## Auto Run Result

Status: done

**Tóm tắt:** S12 có mục "Lịch sử sửa": các phiên bản theo thời gian (Sửa/Xoá/Khôi phục/Bản sửa không được giữ · người · lúc nào, từng trường "trước → sau", mục của khoản phí có "Phí: ", cuối là dòng "Tạo"). Lịch sử được đồng bộ qua `LedgerStore` bằng hai kênh mới (`history` của sổ chung và của vùng riêng), `pf:` giải như Giao dịch cùng vùng.

Outbox:
- Phân loại batch bị từ chối theo đúng thứ tự AD-20 bằng cách đọc trạng thái máy chủ: `members/{uid}`, `config/app`, document đích, và giờ máy chủ đo qua `users/{uid}/clock/now`. Giờ máy chủ được ước lượng tại lúc bị từ chối.
- Bản sửa cũ hơn được ghi vào lịch sử thành `rejected_version` (ID `rejected:{writeId}`) và tự bỏ khỏi máy khi người dùng đã mở S12.
- Bản lệch giờ nằm trên máy, rồi tự đóng dấu lại (`edited_at` trừ độ lệch) và gửi lại khi giờ máy lệch ≤ 4 phút.
- Bản đã nhận nhưng bị ghi đè được phát hiện từ biên nhận 30 ngày.

Giao diện:
- Dòng Sổ/Home/S14 có câu "Bản sửa của bạn không được giữ — xem Lịch sử sửa", hoặc gờ lỗi kèm lý do.
- Home có hàng "N thay đổi cần xem lại", mở màn `/sync-review` gồm hai mục "Bản sửa không được giữ" và "Không đồng bộ được" (Sao chép, Xem Lịch sử sửa, Bỏ).
- Mỗi vấn đề mới có thông báo một lần bằng snackbar, không chặn.
- S36 và màn rời Hộ nêu số bản bị từ chối sẽ bị bỏ.

Rules thêm `users/{uid}/clock/{docId}`; Rules `history` không đổi.

**File:**
- `lib/domain/transactions/edit_history.dart` (mới) — `HistoryEntry`, `transactionHistory`, `historyChanges`.
- `lib/domain/sync/sync_issues.dart` (mới) — `RejectReason`, `RejectionFacts`, `classifyRejection`, `RejectedChange`, `EditReceipt`, `SyncIssues`, `SyncIssuesRepository`, `SyncReview`, `syncReview`.
- `lib/domain/ledger/ledger_store.dart`, `ledger_rules.dart` — 2 kênh lịch sử; lịch sử trong state và snapshot.
- `lib/data/firestore/sync/ledger_feed.dart` — đọc lịch sử chung/riêng, giải `pf:`, bỏ bản tạo chờ bị SDK hoàn tác.
- `lib/data/firestore/ledger_writer/history_dto.dart`, `transaction_dto.dart` — đọc nội dung `before/after` thành Giao dịch.
- `lib/data/firestore/outbox/outbox_entry.dart`, `ledger_outbox.dart`, `firestore_outbox_server.dart`; `lib/data/memory/memory_outbox_server.dart`, `memory_ledger_writer.dart`, `memory_sync_issues_repository.dart` (mới) — lý do, độ lệch giờ, `rejected_version`, đóng dấu lại, đánh dấu đã xem/đã báo, port `SyncIssuesRepository`.
- `firestore.rules` — `users/{uid}/clock/now`.
- `lib/app/providers.dart`, `bootstrap.dart`, `router.dart` — provider vấn đề đồng bộ, settle khi app trở lại foreground, route `/sync-review`.
- `lib/presentation/book/edit_history_section.dart` (mới), `transaction_detail.dart`, `open_transaction_detail.dart`, `transaction_row.dart`, `book_table.dart`, `book_labels.dart` — lịch sử S12, `markSeen`, câu thông báo trên dòng, gờ lỗi, câu đọc.
- `lib/presentation/sync/{sync_review_screen,sync_issue_announcer,sync_reason_text,sync_row_notice}.dart` (mới), `lib/presentation/home/home_body.dart`, `shell/app_shell.dart` — màn xem lại, thông báo một lần, hàng Home.
- `lib/presentation/auth/sign_out_dialog.dart`, `household/household_exit_gate.dart` — số bản bị từ chối sẽ bị bỏ.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `docs/firebase-environments.md` — chuỗi và tài liệu.
- Test:
  - domain: `edit_history`, `sync_issues`;
  - outbox: entry, outbox, Firestore server, memory;
  - feed và nguồn Firestore;
  - contract outbox (một ca cho mỗi lý do, chạy trên memory và Firebase Emulator);
  - widget: S12, Sổ, bảng, Home, S36, rời Hộ, màn xem lại, thông báo, layout stress;
  - golden `transaction_detail_history_compact`, `sync_review_compact` (Windows và Linux), `transaction_detail_compact` tạo lại;
  - Rules `clock` và `rejected_version`;
  - `integration_test/app_test.dart` bước `_editHistoryAndConflict` (ảnh `24a`–`24d`).

**Review (41 phát hiện — high 0, medium 0, low 34, false 7, maybe-false 0):**
- **Đã vá** (10 gốc, đều low):
  - lệch giờ được đo theo lúc bị từ chối (kể cả khi phân loại muộn hoặc đã chỉnh giờ);
  - `olderEdit` chỉ áp cho Giao dịch có mục lịch sử (Tài khoản tiền/Danh mục ra `unknown`);
  - `syncReview` bỏ Giao dịch không hiện và gộp phí vào Chuyển khoản;
  - thêm timeout cho các lệnh đọc máy chủ khi phân loại;
  - dòng giữ tiêu điểm khi đổi sang trạng thái bị từ chối;
  - S36/rời Hộ không đếm bản đã an toàn trong lịch sử;
  - hàng Home có vai trò nút;
  - thêm 4 test còn thiếu: loại `restore` khỏi "đã bị xoá", chỉnh giờ trước phân loại, bị ghi đè qua biên nhận thật của outbox, batch `create` bị từ chối.
- **Hoãn:** không có.
- **Bác bỏ:**
  - false: Giao dịch biến mất khi bản sửa bị từ chối (listener delta không nhận bản chờ); import đôi; không có `ScaffoldMessenger`; ghi lịch sử khi tạo đã được test từ 3.2; test Emulator không chạy trong CI (AGENTS); phạm vi vượt AC.
  - low hiếm hoặc vá phức tạp: không đo được giờ máy chủ; đo giờ và giải mã lặp lại; `historyOf` không dùng và kênh lịch sử tính vào `loaded`; Back từ S12 về Sổ; Rules không kiểm `rejected_version`; nháy màn trống khi mở link sâu nguội; bản tạo chờ nháy lúc khởi động; bản trùng khi app chết giữa hai lần lưu; test giữa hai Thành viên; xung đột giả lập bằng REST.
  - quyết định của spec: gửi lại lệch giờ; Sao chép là văn bản; màn hai mục; không có link Thùng rác trên thẻ; xuất file ở Epic 5.
  - Chi tiết ở Review Triage Log.
- **Đề xuất review tiếp: `false`.** Lượt này vá 10 entry low, 0 medium, 0 high.

**Kiểm chứng (sau bản vá):**
- `dart run build_runner build` đạt. `dart format --set-exit-if-changed` (theo lô) đạt. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 2711 đạt, 1 bỏ qua (có từ trước); golden Windows đạt.
- `npm --prefix functions run lint` / `build`: đạt. `npm --prefix functions test`: 311/311. `npm --prefix test/rules test`: 255/255. Emulator dùng chung trả 500 cho `clearFirestore` hai lần; chạy lại đạt sau khi nó hồi phục.
- Android `emulator-5554` với Firebase Emulator dùng chung, `flutter test integration_test --flavor dev`: 51/51 cả trước và sau bản vá. Gồm contract outbox cho từng lý do và bước lịch sử/xung đột `24a`–`24d`.
- Ma trận I/O: mỗi dòng có test đã chạy và đạt. Thêm test "đọc `members` bị từ chối → `lostPermission`" trong `firestore_outbox_server_test.dart`.

**Rủi ro còn lại:**
- Golden Linux không chạy lại sau bản vá `_RejectedEdge` (khi không bị từ chối, viền rộng 0 và không cắt, nên không đổi hình).
- Phân loại lệch giờ vẫn lệch nếu người dùng chỉnh giờ trong khoảng giữa lúc bị từ chối và lúc phân loại muộn.
- Bản tạo chờ đọc từ cache lúc mở app có thể nháy tới khi SDK xác nhận.
- Từ màn xem lại, S12 mở trong Sổ, nên Back không về màn xem lại.
- Chưa chạy `/security-review` và E2E web (bước của pipeline sau story).
