---
title: 'Story 3.3b: Outbox — giữ, xác nhận và chỉ báo chờ đồng bộ'
type: 'feature'
created: '2026-12-01'
status: 'done'
baseline_revision: '5a7f5f064c72900c905089aa051b7fd620db0cad'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-3-dong-bo-so-va-kho-so-tren-may.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Bản `rejected` bị xoá khi đăng xuất (`clear()`) và khi rời / bị xoá khỏi Hộ (`discard`) mà người dùng chưa từng được xem.
    evidence: |-
      Epic AC 3.3b: batch không có dấu "được đánh dấu bị từ chối, không gửi lại, không âm thầm bỏ". S36 và màn rời Hộ chỉ đếm bản `pending`; `LedgerOutbox.clear()` và `discard(hid)` xoá cả bản `rejected`. Danh sách "Không đồng bộ được" (xem lại, sao chép) thuộc Story 3.12 (epics.md, AC "outbox có batch bị từ chối"), nên S36 và màn rời Hộ phải nêu số bản bị từ chối khi 3.12 làm danh sách đó. Hiện chỉ gặp khi có xung đột hoặc mất quyền rồi đăng xuất / rời Hộ.
    location: >-
      lib/data/firestore/outbox/ledger_outbox.dart (clear, discard); lib/presentation/auth/sign_out_dialog.dart; lib/presentation/household/household_exit_controller.dart
    severity: medium
  - summary: >-
      Sau khi cache mất, batch `pending` của phiên trước không hiện trong `LedgerStore` (không còn trong cache SDK, không có lớp phủ) cho tới khi lượt đối chiếu gửi lại; Home vẫn đếm nó.
    evidence: |-
      Lớp phủ lạc quan của `LedgerStore` chỉ sống trong bộ nhớ (3.3), và cache mới không có bản ghi chờ đó. Batch chờ ở epoch cũ chỉ quay lại cache khi `settle()` gửi lại (cần online, SDK hết ghi chờ, tối đa 30 giây). Trước story này các bản đó mất hẳn; nay còn trong outbox nhưng không hiện trên Sổ (Story 3.10) khi offline. Sửa cần dựng lại lớp phủ từ outbox khi mở store.
    location: >-
      lib/domain/ledger/ledger_store.dart; lib/data/firestore/outbox/ledger_outbox.dart
    severity: medium
  - summary: >-
      Trên "Máy dùng chung", thay đổi chờ đồng bộ mất khi tải lại hoặc đóng tab mà không có cảnh báo nào.
    evidence: |-
      Có từ trước story này: ở chế độ máy dùng chung, cache Firestore và hàng đợi ghi của SDK chỉ nằm trong bộ nhớ (Story 2.8). Outbox giữ bản trong bộ nhớ (`SessionAwareOutboxStorage`, AD-15), nên nó mất cùng hàng đợi và số chờ về 0. Muốn sửa thì phải cân nhắc AD-15: ví dụ hỏi khi `beforeunload` lúc còn bản chờ, hoặc một dòng nhắc trên banner.
    location: >-
      lib/data/firestore/outbox/outbox_storage.dart (SessionAwareOutboxStorage); lib/app/bootstrap.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** Batch của `LedgerWriter` chỉ sống trong hàng đợi của Firestore SDK và trong bộ nhớ: tắt app thì `confirmed` mất, cache bị dọn thì lần ghi chờ mất hẳn, không ai biết batch bị từ chối. Cổng đếm chờ đồng bộ của Epic 1/2 (`PendingChangesRepository`) luôn trả 0, nên Home/sidebar/S36/màn rời Hộ không nói thật, và rời Hộ / bị xoá khỏi Hộ chờ một con số không bao giờ đổi (retro Epic 2, mục 6).

**Approach:** Thêm outbox trên máy (AD-20) ở `lib/data/firestore/outbox/`: mỗi batch đã lập kế hoạch được lưu (theo Hộ, khoá riêng mỗi batch trong `shared_preferences`) trước khi commit, rời hàng chờ khi `commit()` xong hoặc, với batch của phiên trước, khi một lượt "đối chiếu" sau khi SDK hết ghi chờ tìm thấy dấu trên máy chủ; không dấu → bị từ chối; cache đã mất → gửi lại nguyên văn. Outbox hiện thực `PendingChangesRepository` (mở rộng: đếm theo Hộ, tuổi thay đổi cũ nhất, bỏ, dọn), và giao diện Home, sidebar, S36, rời Hộ / bị xoá, banner cảnh báo Safari iPhone đọc từ đó.

## Boundaries & Constraints

**Always:**
- **Bản ghi outbox** (`OutboxEntry`, một khoá `ourmoney.outbox.{hid}.{writeId}` mỗi batch, JSON, không bao giờ gửi ra ngoài máy): `writeId`, `householdId`, `uid`, `editedAt`, `cacheEpoch`, `status ∈ pending | confirmed | rejected`, `writes` (mọi `PlannedWrite`: `path`, `data`, `merge`, mã hoá `DateTime`/`ServerTime` có gắn thẻ), `marks` (mỗi `LedgerChange` của batch: `op`, đường dẫn document chính, đường dẫn mục `history:{writeId}` nếu batch có), `changeCount` (= số `LedgerChange`), `confirmedAt`, `rejectedAt`, biên nhận (mỗi mark: đường dẫn, `editedAt`, `serverUpdatedAt` khi biết). Lưu xong (await) **trước** `commit()`; lỗi lưu → báo `ErrorReporter` (không nội dung) rồi vẫn commit.
- **Xác nhận trong phiên:** `commit()` thành công (gồm "tạo trùng = thành công" của 3.2) → `confirmed`. `permission-denied` → `rejected`. Lỗi khác (`unavailable`, terminate…) → giữ `pending` cho lượt đối chiếu. `LedgerBatch.confirmed` giữ nguyên hợp đồng của 3.2.
- **Lượt đối chiếu** (`settle()`, không bao giờ ném): chạy dưới `DeviceLock` `ourmoney.outbox.settle` (bận → bỏ lượt); chỉ khi online; chờ SDK hết ghi chờ (`waitForPendingWrites`, quá 30 giây → bỏ lượt); xét mọi bản `pending` của mọi Hộ **không** có `commit()` còn sống trong tiến trình này, cũ trước:
  - `cacheEpoch` khác epoch hiện tại → **gửi lại** `writes` nguyên văn (cùng ID, `write_id`, `edited_at`, `serverTimestamp` mới) rồi xử lý như xác nhận trong phiên;
  - cùng epoch → đọc dấu từ máy chủ (`Source.server`): `create` → document tồn tại; `delete` → có `deleted_at`; thao tác khác → mục `history:{writeId}` tồn tại hoặc document mang đúng `write_id`. Đủ dấu mọi mark → `confirmed`; thiếu dấu hoặc đọc bị `permission-denied` → `rejected`; lỗi mạng → dừng lượt, giữ nguyên.
  - Bản `rejected` không bao giờ được gửi lại và không bị xoá trừ khi người dùng chọn bỏ hoặc đăng xuất.
- **Lúc chạy đối chiếu:** sau khi app có người dùng đăng nhập: một lần lúc khởi động (sau `serverSynced` mọi kênh nếu đang mở một Hộ), và mỗi lần `isOnline` chuyển sang `true`; S36 và màn dọn khi rời Hộ cũng gọi khi đang chờ.
- **Epoch cache** (`CacheEpoch`, khoá `ourmoney.cache_epoch`, số nguyên): tăng khi `FirestoreLocalDataRepository.clear()`/`clearLeftovers()` dọn cache, và khi một kênh của `FirestoreLedgerSource` bỏ mốc đã lưu vì cache ít document hơn (`usableMark` trả 0 dù có mốc > 0) — gồm web không có persistence.
- **Biên nhận:** bản `confirmed` giữ 30 ngày tính từ `confirmedAt` rồi bị xoá khi nạp hoặc khi đối chiếu. `serverUpdatedAt` lấy khi rẻ: Firestore đọc `Source.cache` sau commit, lượt đối chiếu lấy từ lần đọc máy chủ; không có thì `null`.
- **Đếm:** số chờ = tổng `changeCount` của bản `pending`; tuổi cũ nhất = `editedAt` nhỏ nhất của bản `pending`. Home dùng số của Hộ đang mở ("N Giao dịch chờ đồng bộ"); sidebar, S36 dùng tổng mọi Hộ ("N thay đổi chờ đồng bộ"). Ẩn khi 0; không bao giờ có câu "đã cập nhật tất cả".
- **S36:** giữ dialog hiện có (N > 0: chỉ "Huỷ" / "Đồng bộ rồi đăng xuất", tự đăng xuất khi N về 0). Mới: đang chờ mà offline → dòng tiến trình nói đang chờ có mạng; đang chờ thì gọi `settle()` khi có mạng. Đăng xuất dọn toàn bộ outbox (`clear()`) **sau** khi N = 0, trước khi dọn cache.
- **Rời Hộ (tự nguyện):** N của Hộ đó > 0 → hộp xác nhận nêu N và nút xác nhận đổi thành "Bỏ thay đổi và rời Hộ"; sau khi rời thành công thì `discard(hid)`. **Bị xoá khỏi Hộ:** màn thông báo nêu N của Hộ đó và nút duy nhất "Bỏ N thay đổi" (thay "Đã hiểu"), bấm → `discard(hid)` rồi dọn. Dọn cache chỉ khi tổng chờ của các Hộ khác = 0 (màn dọn hiện số, gọi `settle()` khi có mạng).
- **Cảnh báo Safari iPhone:** trên Safari iPhone (tab hoặc màn hình chính) và thay đổi chờ cũ nhất ≥ 24 giờ (tính lại đúng lúc qua mốc): `OfflineBanner` thành biến thể cảnh báo (`error-container` / `on-error-container`, biểu tượng `warning`) ở mọi màn nó đang có mặt, kể cả khi online: "N Giao dịch chưa đồng bộ hơn 1 ngày. Mở OurMoney khi có mạng để đồng bộ."; đang ở tab Safari thì thêm "Safari có thể xoá dữ liệu nếu 7 ngày không mở." và nút "Thêm vào màn hình chính" (mở `showHomeScreenHintSheet`). Khi đó Home ẩn dòng chờ đồng bộ.
- Chuỗi chỉ qua ARB `vi`/`en` (ICU plural như khoá sẵn có). `domain/` thuần Dart; chỉ `lib/data/`, `lib/services/impl/` import SDK. Log/báo lỗi không có số tiền, ghi chú, tên, ID document. Tên, comment, test bằng tiếng Anh đơn giản.

**Never:**
- Không phân loại lý do từ chối, danh sách "Không đồng bộ được", "N thay đổi cần xem lại", ghi `rejected_version`, phát hiện bản bị ghi đè từ biên nhận (Story 3.12); không "Xuất ra file" (Epic 5); không `pending-pill` trên từng dòng, màn Sổ, snackbar "Đã lưu trên máy này…" (3.8/3.10).
- Outbox không tự gửi lại khi epoch không đổi; không gửi lại bản `rejected`; không âm thầm xoá bản `pending`.
- Không đổi Rules, Functions, giao thức ghi, bộ lập kế hoạch 3.2 hay hợp đồng `LedgerBatch.confirmed`; không thêm package mới; không lưu outbox trong Firestore.
- Không chạy test trên `dev`/`prod`, không deploy, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Ghi online | ghi Thu | outbox có bản `pending` trước commit, rồi `confirmed`; đếm 1 → 0 | — |
| Ghi offline | ghi TK + Thu (2 batch) offline | đếm 2, tuổi = `editedAt` cũ nhất | — |
| Tắt app rồi mở lại, cache còn | 2 bản `pending` từ phiên trước, SDK còn ghi chờ | có mạng: SDK gửi; `settle` thấy dấu → `confirmed`; máy chủ đúng 1 bản mỗi ID; không mục lịch sử thừa | offline → giữ `pending` |
| Cache đã mất | bản `pending` epoch cũ | `settle` gửi lại nguyên văn → `confirmed`; ID, `write_id`, `edited_at` như cũ | gửi lại bị `permission-denied` → `rejected` |
| Bị từ chối sau khi mở lại | sửa cũ hơn bản máy chủ, phiên trước, cùng epoch | không có dấu → `rejected`, không gửi lại; đếm giảm | — |
| Bị từ chối trong phiên | `commit()` → `permission-denied` | `rejected` | — |
| Hai tab | `settle` đang chạy ở tab khác | bỏ lượt | — |
| Biên nhận cũ | `confirmed` từ 31 ngày trước | bị xoá khi nạp | — |
| Đăng xuất offline | N = 3 | S36 "Đồng bộ rồi đăng xuất" → dòng chờ có mạng; có mạng → đồng bộ, N = 0, outbox dọn, đăng xuất | Huỷ → không gì bị xoá |
| Rời Hộ | Hộ A còn 2 chờ | hộp xác nhận nêu 2, "Bỏ thay đổi và rời Hộ"; rời xong bản của A bị bỏ | rời lỗi → không bỏ gì |
| Bị xoá khỏi Hộ | Hộ A còn 2 chờ, Hộ B còn 1 | thông báo nêu 2, "Bỏ 2 thay đổi"; màn dọn chờ B về 0 rồi dọn | — |
| Safari iPhone | tab, cũ nhất 25 giờ, N = 4 | banner cảnh báo mọi màn + câu 7 ngày + nút; Home không có dòng chờ | dưới 24 giờ hoặc không phải Safari iPhone → bình thường |

</intent-contract>

## Code Map

- `lib/domain/sync/pending_changes_repository.dart:8` -- port `PendingChangesRepository { Stream<int> watchCount(); }`, comment hẹn nối outbox ở Epic 3. Mở rộng ở đây.
- `lib/data/memory/memory_pending_changes_repository.dart:7` -- giả lập (setter `count`), dùng ở nhiều harness test (`test/support/shell_harness.dart:58,101`, `fake_auth_service.dart:262,303`, `auth_harness.dart:59,101`). Giữ làm fake, thêm phần mới.
- `lib/app/providers.dart` -- `pendingChangesRepository` (:477), `pendingChangeCount` (:484), `isOnline` (:498), `homeScreenHintService` (:540), `ledgerBackend` (:601), `deviceLock` (:607), `ledgerScope` (:613), `ledgerStore` (:648), `currentHouseholdId` (:215). Codegen → chạy `build_runner`.
- `lib/app/bootstrap.dart:158-214` -- `SharedPreferencesSyncMarks` duy nhất, truyền vào `FirestoreLocalDataRepository` và `FirestoreLedgerBackend`; nơi tạo outbox/epoch và override `pendingChangesRepositoryProvider`. `test/app/bootstrap_test.dart:371` đang kỳ vọng `MemoryPendingChangesRepository` → sửa.
- `lib/app/app.dart:76-103` -- `ref.listen` giữ provider sống (khuôn `ledgerStoreProvider` :83); thêm bộ kích đối chiếu. `HouseholdExitGate` gắn ở :103.
- `lib/domain/ledger/ledger_writer.dart:58-244` -- `LedgerChange` (`op`, `id`), `LedgerBatch` (`writeId`, `editedAt`, `changes`, `confirmed` → `Ok` hoặc `Err(SyncRejectedFailure())`). Không đổi.
- `lib/data/firestore/ledger_writer/ledger_write_plan.dart:27-80` -- `PlannedWrite(path, data, merge)`, `PlannedBatch(writeId, editedAt, writes, changes, createsOnly)`; mục lịch sử ở `{zone}/history/{companionId(txId, 'history:$writeId')}` (:484-505); tài khoản không có lịch sử (:509-534). Chỉ đọc.
- `lib/data/firestore/ledger_writer/ledger_fields.dart` -- `ServerTime`/`serverTime` (:17-25), `LedgerFields` (`write_id`, `deleted_at`, `server_updated_at`), `ledgerSchemaVersion`.
- `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart` -- `_commit` (:56-79, commit không await), `_afterRefusal` (:81-99, tạo trùng = Ok), `firestoreData` (:107). Chèn ghi outbox trước commit và gọi lại sau kết quả; tách hàm gửi một `PlannedBatch` để dùng lại cho gửi lại.
- `lib/data/firestore/sync/firestore_values.dart:6` -- `dataFromFirestore`, `microsOf`.
- `lib/data/firestore/sync/firestore_ledger_source.dart:137` `_startChannel` -- chỗ `usableMark(saved, base.length)`; tăng epoch khi bỏ mốc > 0.
- `lib/data/firestore/sync/sync_marks.dart` -- khuôn `SharedPreferencesAsync` lười, không ném (:86-117); `usableMark` (:46).
- `lib/data/firestore/sync/firestore_ledger_backend.dart:13-59`, `lib/data/memory/memory_ledger_source.dart:101-128` (`MemoryLedgerBackend`) -- nhận thêm outbox (tuỳ chọn) để truyền vào writer.
- `lib/data/memory/memory_ledger_writer.dart` -- `MemoryLedgerServer` (`reachable`, `_queue`, `whenReachable` :77, `apply` :118, `document`, `patch`), `MemoryLedgerWriter._apply`. Cần: ghi outbox, `dropQueue()` (mô phỏng cache mất), `pendingQueueEmpty`.
- `lib/data/firestore/firestore_local_data_repository.dart:58-110` -- `clear()`, `clearLeftovers()` gọi `_clearMarks()`; thêm tăng epoch.
- `lib/domain/sync/background_tasks.dart` -- `DeviceLock.tryRun(name, action)` → `false` khi bận.
- `lib/domain/core/ids.dart:96` -- `companionId`.
- `lib/presentation/home/home_body.dart:64-81` -- dòng `PendingSyncPill(homePendingSyncCount)` đầu nội dung.
- `lib/presentation/shell/app_shell.dart:63`, `app_sidebar_nav.dart:255-290` -- `SidebarFooter` dòng `pendingSyncCount`.
- `lib/presentation/sync/pending_sync_pill.dart:18`, `lib/presentation/sync/offline_banner.dart:23` -- banner trung tính, gắn ở `app_top_bar.dart:128`, `destination_page.dart:70`, `auth_page.dart:39`, `splash_screen.dart:21`, `household_exit_gate.dart:77`.
- `lib/presentation/auth/sign_out_controller.dart` (`SignOutPhase` :15, `signOut` :70, `_run` :99), `sign_out_dialog.dart` (`_ProgressLine`, :72) -- S36 sẵn có.
- `lib/presentation/household/household_exit_controller.dart` (`HouseholdExitState` :36, `leave` :133, `acknowledge` :165, `_clean` :169) và `household_exit_gate.dart` (`_Notice` :110, `_Cleaning` :155); `members_screen.dart:175-230` (`LeaveHouseholdSection._leave`, `ConfirmDialog`).
- `lib/services/home_screen_hint_service.dart` -- `inIphoneSafariTab`, `isIphoneSafari(userAgent)` (:37); bản web `lib/services/impl/home_screen_hint/browser_home_screen_hint_service.dart:11`; fake `test/support/fake_home_screen_hint_service.dart`. `lib/presentation/home_screen_hint/home_screen_hint_sheet.dart:12` `showHomeScreenHintSheet`.
- `lib/l10n/app_vi.arb` (template, cần `@key.description`), `app_en.arb` -- khoá sẵn: `pendingSyncCount`, `homePendingSyncCount`, `signOutSyncing`, `leaveHouseholdBody`, `householdExitConfirm`, `offlineBanner`.
- `test/contract/ledger_store_contract.dart`, `test/data/memory/memory_ledger_store_test.dart`, `integration_test/ledger_store_contract_test.dart` (`open()` :98-117 mở lại store cùng Hộ) -- khuôn harness; `integration_test/app_test.dart` (`_liveSyncAndOffline` :2034, override :194-254).

## Tasks & Acceptance

**Execution:**
- `lib/domain/sync/pending_changes_repository.dart` -- thêm `PendingChanges(byHousehold: Map<String,int>, oldestPendingAt: DateTime?)` (`total`, `of(hid)`); port thêm `Stream<PendingChanges> watch()` (phát hiện tại trước), `Future<void> discard(String householdId)` (bỏ bản `pending` và `rejected` của Hộ), `Future<void> settle()`, `Future<void> clear()`; `watchCount()` = `total`.
- `lib/data/memory/memory_pending_changes_repository.dart` -- hiện thực phần mới cho test (setter theo Hộ, tuổi, đếm lời gọi `settle`/`discard`/`clear`).
- `lib/data/firestore/outbox/outbox_entry.dart` -- `OutboxEntry`, `OutboxMark`, `OutboxStatus`, codec JSON (thẻ cho `DateTime` UTC và `ServerTime`), dựng mark từ `PlannedBatch`.
- `lib/data/firestore/outbox/outbox_storage.dart` -- port `OutboxStorage` (`readAll`, `write(entry)`, `remove(hid, writeId)`, `removeAll`), `SharedPreferencesOutboxStorage` (một khoá mỗi batch, không ném, bản hỏng bị bỏ qua và báo một lần), `MemoryOutboxStorage`.
- `lib/data/firestore/outbox/cache_epoch.dart` -- port `CacheEpoch` (`Future<int> read()`, `bump()`), bản `shared_preferences` và bản memory.
- `lib/data/firestore/outbox/ledger_outbox.dart` -- `LedgerOutbox implements PendingChangesRepository` + vai trò ghi cho writer (`record(hid, uid, PlannedBatch)`, `confirmed(writeId, receipt)`, `rejected(writeId)`, `released(writeId)` khi lỗi không phải từ chối); port `OutboxServer` (`Future<bool> waitForPendingWrites(Duration)`, `readMarks(entry)` → có dấu / thiếu dấu / bị từ chối / không tới được, `resend(entry)` → Ok / rejected / không tới được); tập `writeId` có commit sống; `settle()` theo Boundaries dưới `DeviceLock`; xoá biên nhận > 30 ngày; `clock` tiêm được; `close()` bỏ qua callback đến muộn.
- `lib/data/firestore/outbox/firestore_outbox_server.dart` -- `waitForPendingWrites` có timeout, đọc mark `Source.server` (+ `server_updated_at` cho biên nhận), gửi lại bằng `WriteBatch` qua hàm commit dùng chung với writer (`firestoreData`, `_afterRefusal`).
- `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart`, `lib/data/firestore/sync/firestore_ledger_backend.dart` -- nhận `LedgerOutbox?`; await `record` trước commit; Ok → `confirmed` (đọc `Source.cache` lấy `server_updated_at`), `permission-denied` → `rejected`, lỗi khác → `released`.
- `lib/data/firestore/sync/firestore_ledger_source.dart` -- nhận `CacheEpoch?`; bump khi bỏ mốc > 0.
- `lib/data/firestore/firestore_local_data_repository.dart` -- nhận `CacheEpoch?`; bump trong `clear()`/`clearLeftovers()` cùng chỗ xoá mốc.
- `lib/data/memory/memory_ledger_writer.dart`, `memory_ledger_source.dart` -- writer và `MemoryLedgerBackend` nhận `LedgerOutbox?`; `MemoryLedgerServer.dropQueue()`, `hasQueued`; `lib/data/memory/memory_outbox_server.dart` hiện thực `OutboxServer` trên `MemoryLedgerServer` (không tới được → `unreachable`).
- `lib/services/home_screen_hint_service.dart` + bản web/stub/fake -- thêm `bool get onIphoneSafari` (tab hoặc màn hình chính).
- `lib/app/providers.dart` -- `pendingChangesProvider` (`Stream<PendingChanges>`), `staleSyncWarningProvider` (`({int count, bool inTab})?`: Safari iPhone + cũ nhất ≥ 24 giờ, hẹn giờ tính lại đúng lúc qua mốc, `clock` tiêm được qua provider), `outboxSettlerProvider` (keepAlive: chạy `settle` lúc khởi động sau `serverSynced` nếu có store, và mỗi lần online lại; chỉ khi đăng nhập).
- `lib/app/bootstrap.dart`, `lib/app/app.dart` -- tạo `CacheEpoch`, `SharedPreferencesOutboxStorage`, `LedgerOutbox` (Firestore server, `createDeviceLock()`, reporter); truyền vào backend, local data, source; override `pendingChangesRepositoryProvider`; `app.dart` listen `outboxSettlerProvider`.
- `lib/presentation/home/home_body.dart` -- số của Hộ đang mở; ẩn dòng khi `staleSyncWarningProvider` khác `null`.
- `lib/presentation/sync/offline_banner.dart` -- biến thể cảnh báo theo Boundaries (live region không đổi: không đọc liên tục).
- `lib/presentation/auth/sign_out_controller.dart`, `sign_out_dialog.dart` -- dòng chờ có mạng khi offline; gọi `settle()` khi đang chờ và có mạng; `clear()` outbox trong `_run` trước dọn cache.
- `lib/presentation/household/household_exit_controller.dart`, `household_exit_gate.dart`, `members_screen.dart` -- `HouseholdExitState.householdId`; nhánh bỏ cho rời Hộ và bị xoá; `_clean` chờ tổng các Hộ khác = 0 (dùng `pendingChangesProvider`), gọi `settle()` khi có mạng.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- `signOutWaitingForNetwork(count)`, `leaveHouseholdPendingBody(count)`, `leaveHouseholdDiscardAndLeave`, `householdExitPendingBody(count)`, `householdExitDiscard(count)`, `staleSyncWarning(count)`, `staleSyncWarningInTab`, `staleSyncAddToHomeScreen`.
- `test/contract/outbox_contract.dart` + `test/data/memory/memory_outbox_test.dart` + `integration_test/outbox_contract_test.dart` -- cùng bộ contract cho memory và Emulator, mọi dòng I/O Matrix từ "Ghi online" tới "Bị từ chối trong phiên"; ca bắt buộc "tắt app giữa chừng rồi mở lại": outbox + store mới trên cùng storage, máy chủ có đúng một bản mỗi ID, không mục `history` thừa, không bản nào `rejected`. Emulator: "cache mất" bằng `terminate` + `clearPersistence` + bump epoch.
- Unit test: codec và mark (`outbox_entry_test.dart`), storage (khoá hỏng, prefix), `ledger_outbox_test.dart` (khoá bận, timeout, biên nhận 30 ngày, `close`, `discard`, `clear`, live set), epoch trong `firestore_local_data_repository_test.dart` và `firestore_ledger_source_test.dart`; provider (`staleSyncWarningProvider` qua mốc 24 giờ, settler khi online lại); widget: Home theo Hộ và ẩn khi cảnh báo, `offline_banner_test.dart` biến thể cảnh báo + golden, `sign_out_dialog_test.dart` offline, `household_exit_*_test.dart` và `members_screen` nhánh bỏ; sửa `bootstrap_test.dart`.
- `integration_test/app_test.dart` -- override như bootstrap (outbox thật trên Emulator); trong `_liveSyncAndOffline`: offline ghi TK + Thu qua `ledgerWriterProvider` → Home "2 Giao dịch chờ đồng bộ", sidebar (nếu expanded), `takeScreenshot('16e-pending-sync')`; online → dòng biến mất.
- `docs/firebase-environments.md` -- mục "Outbox (Story 3.3b)": khoá, trạng thái, đối chiếu, epoch, biên nhận, đếm.

**Acceptance Criteria:**
- Given một batch từ `LedgerWriter`, when ghi, then outbox có bản `pending` kèm `write_id` trước khi commit, theo Hộ, ngoài cache Firestore, và còn nguyên sau khi tạo lại outbox trên cùng storage (contract memory + Emulator).
- Given cùng bộ contract, when chạy trên memory (`flutter test`) và Emulator, then "tắt app giữa chừng rồi mở lại" không sinh ghi trùng, không sinh mục lịch sử thừa hay bản `rejected` giả; bản thiếu dấu thành `rejected` và không được gửi lại; chỉ gửi lại khi epoch đổi.
- Given outbox có N thay đổi chờ, when xem Home/sidebar/S36/màn rời Hộ, then số hiện đúng N từ outbox và ẩn khi 0; `bootstrap()` nối outbox thật vào `pendingChangesRepositoryProvider`.
- Given E2E `app_test.dart` trên Android với Emulator, when chạy, then đạt, gồm bước chờ đồng bộ offline mới.

## Spec Change Log

## Review Triage Log

### 2026-12-01 — Review pass
- verdicts: 44 findings — high 0, medium 9, low 32, false 3, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) Batch epoch cũ bị gửi lại mà không đọc dấu trước, nên bản đã lên rồi bị ghi đè thành `rejected` — cần đồng thời: commit đã lên nhưng app chết trước khi lưu `confirmed`, cache mất, và người khác sửa đè; hiếm, sửa phải thêm nhánh đọc dấu trước khi gửi lại.
  - `[low]` `[reject]` (blind) Sửa / khôi phục Tài khoản tiền bị coi là `rejected` khi máy khác sửa tiếp trước lượt đối chiếu — đúng quy tắc AD-20 ("document mang đúng `write_id`"), tài khoản không có Lịch sử sửa; trạng thái cuối trên máy chủ không đổi, chỉ phân loại lệch (3.12 sẽ xử lý cách hiện).
  - `[low]` `[patch]` (blind) Không thử lại đối chiếu khi lượt khởi động không chạy hoặc lượt dừng giữa chừng — phần "khởi động không chạy khi store bị huỷ trước khi đồng bộ" vá chung với mục edge `outboxSettler`; phần "lượt dừng vì lỗi mạng khi vẫn online" bác bỏ: S36 và màn dọn gọi lại `settle`, Huỷ rồi đăng xuất lại cũng gọi lại, mở lại app cũng chạy.
  - `[low]` `[reject]` (blind) `readAll` lỗi thì đếm 0 và đăng xuất xoá bản chưa nạp — cần `getKeys` lỗi trong khi bản ghi trước đó đã lưu được trên cùng storage; trên web storage bị chặn thì ghi cũng lỗi, nên gần như không xảy ra.
  - `[low]` `[reject]` (blind) Hai tab web: tab sau có thể đánh dấu `rejected` batch đang commit của tab trước — tab trước lưu `confirmed` sau khi máy chủ nhận nên storage tự về đúng; chỉ lệch trong bộ nhớ của tab sau; đã ghi giới hạn trong docs; sửa cần ID phiên theo tab.
  - `[medium]` `[patch]` (blind) "Máy dùng chung" vẫn lưu nội dung batch vào `localStorage`, còn lại sau khi đóng tab (AD-15) — vá: khi `settings.persistenceEnabled == false` outbox chỉ giữ trong bộ nhớ.
  - `[medium]` `[patch]` (blind) Biên nhận giữ nguyên `writes` (số tiền, ghi chú) 30 ngày, tốn quota `localStorage` — vá: `confirm` bỏ `writes`.
  - `[medium]` `[patch]` (blind) Hộ đã kết thúc còn bản `rejected` (kèm nội dung) trên máy sau khi dọn — vá: `acknowledge` luôn `discard` Hộ đó (việc bản `rejected` chưa được hiện cho người dùng nằm trong mục hoãn 3.12).
  - `[medium]` `[defer]` (blind) Sau khi cache mất, batch chờ không hiện trong store tới khi gửi lại — có thật, gốc ở lớp phủ chỉ trong bộ nhớ của 3.3; xem `deferred`.
  - `[low]` `[reject]` (blind) `CommitOutcome.failed` làm `confirmed` là `Err` trong khi outbox còn đếm — giữ hợp đồng `confirmed` của 3.2 như spec; lỗi khác `permission-denied` khi commit gần như chỉ xảy ra lúc terminate (đăng xuất).
  - `[low]` `[reject]` (blind) Dòng "N Giao dịch" đếm mọi thay đổi và banner dùng tổng chờ — quyết định của spec (Design Notes, đếm theo `LedgerChange`); banner thay dòng chờ nên dùng cùng số; tách số theo tuổi cần thêm bề mặt mới.
  - `[low]` `[reject]` (blind) App chết giữa `record` và lúc SDK lưu lần ghi nên batch thành `rejected` mà chưa gửi — khe vài mili giây; kết quả là bản `rejected` (không mất âm thầm); sửa cần cơ chế phân biệt mới.
  - `[low]` `[patch]` (blind) Golden banner cảnh báo chỉ có bản Windows — vá: tạo `goldens/linux/stale_sync_warning_compact.png` bằng SDK Linux trong WSL (`~/flutter-3.50.1`), bỏ điều kiện chỉ chạy trên Windows; các golden shell, S36, màn rời Hộ cũng đạt trên Linux.
  - `[low]` `[patch]` (blind) Gửi lại không có thời hạn, giữ khoá đối chiếu khi mạng rớt — vá: hết thời hạn thì `OutboxUnreachable`, bản vẫn chờ ở epoch mới.
  - `[low]` `[patch]` (edge) Xoá đã lên rồi bị người khác khôi phục bị coi là thiếu dấu — vá: xoá cũng tính là có dấu khi có mục `history:{writeId}` (cả hai server).
  - `[low]` `[reject]` (edge) Sửa tài khoản bị sửa đè coi là thiếu dấu — trùng mục blind thứ hai, cùng lý do.
  - `[low]` `[reject]` (edge) Lượt dừng sớm khi vẫn online không được hẹn lại — trùng phần bác bỏ của mục blind thứ ba.
  - `[low]` `[patch]` (edge) `serverSynced` trả `false` (đổi Hộ trước khi đồng bộ) thì không có lượt đối chiếu khởi động — vá: chờ lại trên store hiện tại.
  - `[low]` `[reject]` (edge) Lượt "online lại" chạy trước khi kênh kịp tăng epoch — epoch tăng ngay khi đọc nền từ cache lúc tạo store, trước mọi sự kiện mạng thực tế.
  - `[low]` `[reject]` (edge) Kênh có mốc 0 thì cache bộ nhớ trên web không làm tăng epoch — giới hạn đã ghi trong Design Notes của spec.
  - `[low]` `[reject]` (edge) `CommitOutcome.failed` làm store bỏ lớp phủ — trùng mục blind tương ứng.
  - `[low]` `[reject]` (edge) Hai tab cùng `localStorage` — trùng mục blind tương ứng.
  - `[low]` `[reject]` (edge) `clear()`/`discard()` chạy giữa lúc `_keep` đang chờ có thể đưa bản đã xoá trở lại — `clear()` chỉ chạy khi không còn bản chờ (không có gì để gửi lại); với `discard` cần đúng lúc đang gửi lại bản của Hộ đó; sửa cần thêm kiểm tra sau mỗi await.
  - `[low]` `[patch]` (edge) Lấy thời hạn cho lần gửi lại — trùng mục blind "gửi lại không có thời hạn", cùng bản vá.
  - `[false]` `[reject]` (edge) `resend` ném thì `writeId` kẹt trong `_live` — cả `FirestoreOutboxServer.resend` và `MemoryOutboxServer.resend` bắt mọi lỗi, `commitPlannedWrites` không bao giờ hoàn tất bằng lỗi.
  - `[low]` `[reject]` (edge) `removeAll` lỗi lúc đăng xuất để lại bản của người khác, người sau gửi lại — Rules từ chối (`updated_by` khác người đăng nhập) nên thành `rejected`; cần `removeAll` lỗi trước.
  - `[low]` `[patch]` (edge) `pageToken` không mã hoá trong `firestore_rest.dart` — vá: `Uri.encodeQueryComponent`.
  - `[low]` `[patch]` (edge) Lời khẳng định "không bản `rejected` giả" sai với xoá bị khôi phục / sửa tài khoản bị ghi đè — phần xoá vá chung với mục xoá; phần tài khoản theo AD-20.
  - `[medium]` `[patch]` (verification) Không test nào chứng minh `OurMoneyApp` giữ `outboxSettlerProvider` sống — vá: đếm chính xác số lần `settle` khi khởi động và khi online lại.
  - `[low]` `[patch]` (verification) `BrowserHomeScreenHintService.onIphoneSafari` chưa có test — vá: ba khẳng định tab / màn hình chính / trình duyệt khác.
  - `[medium]` `[patch]` (verification) Ánh xạ lỗi của `FirestoreOutboxServer.readMarks` chưa có test — vá: test với Firestore giả ném `permission-denied` và `unavailable`.
  - `[medium]` `[patch]` (verification) Quy tắc dấu của xoá chưa chạy qua `readMarks` — vá: ca contract xoá offline → mở lại → `confirmed`, và kiểm thiếu `deleted_at` + thiếu lịch sử → thiếu dấu.
  - `[medium]` `[patch]` (verification) Banner cảnh báo trên màn rời Hộ (không có Navigator) chưa có test — vá: test hiện chữ cảnh báo, không có nút "Thêm vào màn hình chính".
  - `[low]` `[reject]` (verification) Sửa tài khoản bị ghi đè coi là `rejected` — trùng mục blind thứ hai.
  - `[low]` `[reject]` (intent) Lưu trên máy chỉ thử trên storage giả, không qua tắt tiến trình thật — `SharedPreferencesOutboxStorage` có unit test riêng; tắt tiến trình thật không làm được trong `integration_test`.
  - `[low]` `[reject]` (intent) "Tắt app giữa chừng" là đóng đối tượng trong cùng tiến trình — ca Emulator "cache mất" bằng `terminate` + `clearPersistence` phủ trường hợp SDK mất hàng đợi; giết tiến trình không làm được trong harness.
  - `[false]` `[reject]` (intent) Dấu đọc thẳng từ máy chủ thay vì từ snapshot của listener — AD-20 cần trạng thái máy chủ sau khi SDK hết ghi chờ; đọc `Source.server` sau `waitForPendingWrites` cho đúng điều đó (Design Notes).
  - `[low]` `[reject]` (intent) Đường "web không có persistence" không có test trên web — logic epoch có unit test; E2E web của CI không mô phỏng được mất IndexedDB.
  - `[medium]` `[defer]` (intent) Bản `rejected` bị bỏ khi đăng xuất / rời Hộ mà người dùng chưa được xem — danh sách "Không đồng bộ được" thuộc Story 3.12 theo epics; xem `deferred`.
  - `[low]` `[reject]` (intent) Home "N Giao dịch" đếm cả thay đổi tài khoản — quyết định của spec (Design Notes).
  - `[low]` `[reject]` (intent) Cảnh báo Safari iPhone không có E2E — Android không chạy được Safari; widget test và golden phủ.
  - `[false]` `[reject]` (intent) "Xem và chọn bỏ" chỉ có số và một nút — UX-DR270 quy định "nêu số, cho Xuất ra file hoặc Bỏ"; "Xuất ra file" thuộc Epic 5 theo chính AC.
  - `[low]` `[reject]` (intent) Mỗi tab chỉ đọc outbox một lần — trùng mục hai tab, đã ghi trong docs.
  - `[low]` `[reject]` (intent) Bề mặt outbox thật chỉ chạy trên Android cục bộ — đúng quy định của AGENTS.md (CI không có Android emulator).

### 2026-12-01 — Review pass
- verdicts: 36 findings — high 0, medium 5, low 26, false 5, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) Outbox không lọc theo `uid`, nên người đăng nhập sau thừa hưởng bản của người trước khi phiên kết thúc mà không qua S36 — chỉ xảy ra khi phiên bị cắt ngang (token bị thu hồi) rồi một người khác đăng nhập trên cùng máy. Lượt đối chiếu dưới quyền người mới gặp `permission-denied` hoặc thiếu dấu, nên bản đó thành `rejected` và số đếm tự giảm. Muốn sửa phải lọc theo uid và thêm bước dọn lúc đăng nhập.
  - `[low]` `[reject]` (blind) Rời Hộ khi đang online thì hàng đợi SDK vẫn gửi các thay đổi mà hộp xác nhận nói là "bị bỏ" — cách làm này theo đúng luồng của intent (`discard` sau khi rời thành công). Hậu quả chỉ là thay đổi người dùng làm lúc còn là thành viên vẫn vào Sổ của Hộ, không mất dữ liệu. Khi online, N > 0 hiếm khi kéo dài.
  - `[low]` `[reject]` (blind) Lượt đối chiếu lúc khởi động chờ mãi khi một listener bị lỗi (`serverSynced` không bao giờ xong) — cần listener lỗi với mã khác `permission-denied`, mà bản thân lỗi đó đã được báo. Lượt khi online lại, S36 và màn dọn vẫn gọi `settle`. Sửa phải thêm thời hạn hoặc nhánh dự phòng.
  - `[false]` `[reject]` (blind) `marksOf` dùng đường dẫn gốc sai khi không có write khớp — bộ lập kế hoạch 3.2 luôn ghi document chính cho mọi `LedgerChange` (`ledger_write_plan.dart:446-531`), nên nhánh dự phòng không bao giờ chạy.
  - `[low]` `[defer]` (blind) "Máy dùng chung": bản chờ mất khi tải lại mà không cảnh báo — có từ trước (hàng đợi SDK cũng chỉ nằm trong bộ nhớ, Story 2.8); xem `deferred`.
  - `[low]` `[reject]` (blind) Contract không có ca gửi lại một update đã lên máy chủ trước khi cache mất — đây là hành vi đã bác bỏ ở pass trước (gửi lại không đọc dấu trước). Một test cho nó chỉ ghim lại kết quả đã biết.
  - `[low]` `[patch]` (blind) Bước E2E chờ đồng bộ vẫn đạt khi máy chủ từ chối cả hai batch — vá: sau khi online lại, `app_test.dart` khẳng định outbox không có bản `rejected` nào. `categoryId` giả giữ nguyên vì Rules không kiểm tra danh mục.
  - `[low]` `[reject]` (blind) Mỗi lần lưu chờ ghi outbox (vài ms mỗi batch) — spec bắt buộc await trước commit; độ trễ không đáng kể.
  - `[low]` `[reject]` (blind) Cảnh báo chỉ cho Safari iPhone, không cho iPad/macOS — intent chỉ định rõ Safari iPhone.
  - `[false]` `[reject]` (blind) Code outbox không dùng SDK lại nằm dưới `lib/data/firestore/` — intent đặt outbox đúng ở `lib/data/firestore/outbox/`.
  - `[low]` `[reject]` (blind) Contract Emulator đặt lại `min_write_schema` và không xoá Hộ đã tạo — `ledger_store_contract_test` và `ledger_writer_contract_test` cũng làm vậy. `emulators:exec` mỗi lần khởi động Emulator mới, trống.
  - `[low]` `[reject]` (edge) carried — Sửa / xoá tài khoản rồi bị sửa tiếp thì bị coi là `rejected` (Firestore) — đúng quy tắc dấu của AD-20; pass trước đã bác bỏ.
  - `[low]` `[reject]` (edge) carried — Như trên, ở `MemoryOutboxServer`.
  - `[low]` `[reject]` (edge) carried — Batch epoch cũ được gửi lại mà không đọc dấu trước.
  - `[false]` `[reject]` (edge) carried — `resend` ném thì `writeId` kẹt trong `_live` — cả hai server bắt mọi lỗi.
  - `[low]` `[reject]` (edge) Mỗi kênh tự tăng epoch, nên batch ghi giữa hai lần tăng mang epoch cũ — các lần tăng xảy ra cách nhau vài mili giây lúc mở store. Batch còn phải ở `pending` mà không còn commit sống, tức cần thêm một lần mở lại app. Sửa phải thêm trạng thái dùng chung cho mọi kênh.
  - `[low]` `[reject]` (edge) Tăng epoch trước `clearPersistence`, rồi dọn cache lỗi, dẫn tới gửi trùng — cần `clearPersistence` lỗi ở `clearLeftovers` trong khi đang có bản chờ của phiên mới. Đảo thứ tự lại đổi rủi ro gửi trùng lấy rủi ro mất batch.
  - `[low]` `[reject]` (edge) carried — Hai tab web: tab sau đánh dấu `rejected` batch tab trước đang commit.
  - `[low]` `[reject]` (edge) `Timer` tràn trên web khi `oldestPendingAt` ở tương lai hơn 24 ngày — cần đồng hồ máy lùi hơn 24 ngày sau khi ghi, và chỉ trên Safari iPhone. Sửa phải thêm một điều kiện chặn.
  - `[low]` `[reject]` (edge) Nhiều tư cách thành viên kết thúc cùng lúc thì chỉ Hộ đầu tiên bị `discard` — các Hộ kia bị đối chiếu thành `rejected` nên màn dọn vẫn xong. Hai Hộ kết thúc trong cùng một lần cập nhật là rất hiếm; sửa phải theo dõi cả tập Hộ.
  - `[false]` `[reject]` (edge) `keepOnDevice` đổi giữa hai lần ghi để lại bản cũ — `persistenceEnabled` được đặt lúc đăng nhập, trước lần dùng Firestore đầu tiên (`firebase_auth_service.dart:310`), và không đổi trong phiên. Mọi lần ghi outbox đều sau đăng nhập.
  - `[low]` `[reject]` (edge) carried — Khẳng định "không bản `rejected` giả" sai với tài khoản bị sửa đè — theo AD-20.
  - `[medium]` `[patch]` (verification) Nhánh "mục lịch sử" của `FirestoreOutboxServer.readMarks` cho update chưa từng chạy — vá: thêm ca contract "update của phiên trước đã lên rồi bị máy khác sửa → `confirmed` nhờ mục lịch sử", chạy trên memory và Emulator.
  - `[medium]` `[patch]` (verification) Không test nào kiểm epoch đi qua `FirestoreLedgerBackend` tới source — vá: test trong `firestore_ledger_source_test.dart` dựng source qua backend và thấy epoch tăng khi cache thiếu.
  - `[medium]` `[patch]` (verification) Không test nào kiểm outbox của máy dùng chung không nằm trên máy — vá: `LedgerOutbox.storage` (`@visibleForTesting`) và `bootstrap_test` khẳng định `SessionAwareOutboxStorage`. `app_test.dart` đọc `SharedPreferencesOutboxStorage`: trên web (máy dùng chung) không có bản chờ nào, trên Android có 2.
  - `[low]` `[patch]` (verification) `serverUpdatedAt` của biên nhận chỉ được kiểm qua server giả — vá: ca contract "online" khẳng định `serverUpdatedAt` khác `null`.
  - `[low]` `[reject]` (intent) Máy dùng chung giữ outbox trong bộ nhớ thay vì `shared_preferences` — đây là bản vá có chủ đích của pass trước theo AD-15 (không để nội dung trên máy dùng chung).
  - `[medium]` `[defer]` (intent) carried — Bản `rejected` bị bỏ khi "Đã hiểu" / rời Hộ mà người dùng chưa được xem — đã có trong `deferred` (danh sách của 3.12), không hoãn lại lần nữa.
  - `[low]` `[reject]` (intent) Đăng xuất ở một tab xoá bản chờ của tab khác — cần hai tab, một tab ghi offline trong khi tab kia đăng xuất. Đăng xuất ở một tab cũng kết thúc phiên Auth của tab kia. Sửa cần phối hợp giữa các tab.
  - `[false]` `[reject]` (intent) Các cách đọc R2, R4–R7 (dấu xoá theo lịch sử, N của cảnh báo, phạm vi dọn, biên nhận không nội dung, nút khi không có Navigator) — mỗi cách đều hợp lệ, và không chỉ ra được tác hại nào.
  - `[low]` `[reject]` (intent) carried — "Tắt app" chỉ mô phỏng trong cùng tiến trình.
  - `[medium]` `[patch]` (intent) Ca "cache mất" tăng epoch bằng tay — cùng gốc với mục verification "epoch qua backend", cùng bản vá.
  - `[low]` `[reject]` (intent) "Hai tab" chỉ thử với khoá giả — Web Locks giữa các tab thật không chạy được trong harness.
  - `[low]` `[reject]` (intent) Các dòng UI (S36, rời Hộ, cảnh báo) chỉ thử với repository giả — widget test là đúng tầng. Contract phủ outbox, còn `app_test` phủ đường outbox thật tới Home.
  - `[low]` `[patch]` (intent) Số 0 trong E2E đến từ commit trong phiên chứ không chứng minh được máy chủ nhận — cùng gốc với mục blind E2E, cùng bản vá (không có bản `rejected`). Phần sidebar bị bỏ qua ở bề rộng điện thoại là đúng thiết kế.
  - `[low]` `[reject]` (intent) carried — Contract Emulator chỉ chạy trên Android cục bộ, theo AGENTS.md.

## Design Notes

**Vì sao epoch:** AD-20 chỉ cho gửi lại khi hàng đợi của SDK đã mất. Hàng đợi đó nằm trong cache, nên "cache còn nguyên kể từ lúc ghi" là điều phải biết. Epoch tăng mỗi lần cache bị dọn hoặc bị phát hiện mất (đếm nền ít hơn mốc, gồm cache bộ nhớ trên web); batch nhớ epoch lúc ghi. Cùng epoch → SDK đã gửi trước khi `waitForPendingWrites` xong, nên thiếu dấu nghĩa là bị từ chối. Giới hạn đã biết: Hộ chưa có document nào thì không phát hiện được cache bộ nhớ.

**Vì sao đọc dấu thẳng từ máy chủ:** lượt đối chiếu phải chạy cho mọi Hộ (màn dọn khi bị xoá khỏi Hộ chờ các Hộ khác), không chỉ Hộ đang có listener; đọc `Source.server` sau `waitForPendingWrites` cho cùng điều kiện "trạng thái máy chủ sau khi SDK hết ghi chờ" mà không phụ thuộc store.

**Đếm theo `LedgerChange`:** một lần lưu Thu/Chi = 1; Chuyển khoản có phí = 2 (phí là một Giao dịch, sẽ có pill riêng ở 3.10). Không đếm theo batch vì lệnh hàng loạt bị chia batch theo số tra cứu.

**Bản `rejected` khi đăng xuất:** S36 chỉ đếm `pending`; `clear()` xoá cả bản `rejected` và biên nhận. Story 3.12 (danh sách "Không đồng bộ được") phải đưa bản `rejected` vào S36 trước khi coi FR-1 đủ cho chúng.

```dart
// settle(), per pending entry not committed live in this process
final outcome = entry.cacheEpoch != epoch
    ? await server.resend(entry)          // same ids, write_id, edited_at
    : await server.readMarks(entry);       // create: exists; delete: deleted_at; else history or write_id
switch (outcome) { confirmed => markConfirmed, rejected => markRejected, unreachable => stopRound }
```

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `git ls-files '*.dart' | xargs -n 100 dart format --output=none --set-exit-if-changed` -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt, gồm contract outbox trên memory.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test/outbox_contract_test.dart --flavor dev"`, cùng `ledger_store_contract_test.dart`, `ledger_writer_contract_test.dart` trên Android emulator -- expected: đạt.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test/app_test.dart --flavor dev"` trên Android emulator -- expected: đạt.

## Auto Run Result

Status: done

**Thay đổi:** mỗi batch của `LedgerWriter` nay được lưu vào outbox trên máy (theo Hộ, một khoá `shared_preferences` mỗi batch) trước khi commit. Batch rời hàng chờ khi `commit()` xong (`confirmed`) hoặc bị Rules từ chối (`rejected`). Batch của phiên trước được đối chiếu sau khi SDK hết ghi chờ: đủ dấu trên máy chủ → `confirmed`, thiếu dấu → `rejected`, cache đã mất (epoch đổi) → gửi lại nguyên văn. Biên nhận giữ 30 ngày, không còn nội dung. Cổng đếm chờ đồng bộ của Epic 1/2 nay đọc từ outbox: Home (Hộ đang mở), sidebar và S36 (mọi Hộ), màn rời Hộ / bị xoá khỏi Hộ có lựa chọn bỏ. S36 offline báo đang chờ có mạng. Safari iPhone có banner cảnh báo khi thay đổi chờ cũ nhất ≥ 24 giờ. "Máy dùng chung" chỉ giữ outbox trong bộ nhớ.

**File:**
- `lib/data/firestore/outbox/` — `ledger_outbox.dart` (outbox, `settle`), `outbox_entry.dart` (bản ghi, mark, codec), `outbox_storage.dart` (storage `shared_preferences`, memory, bản theo phiên cho máy dùng chung), `cache_epoch.dart`, `firestore_outbox_server.dart` (đọc dấu, gửi lại).
- `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart` — ghi outbox trước commit; hàm commit dùng chung cho gửi lại.
- `lib/data/firestore/sync/firestore_ledger_source.dart`, `firestore_ledger_backend.dart`, `lib/data/firestore/firestore_local_data_repository.dart` — tăng epoch khi cache mất / bị dọn; truyền outbox.
- `lib/data/memory/` — writer, backend, `memory_outbox_server.dart`, fake `MemoryPendingChangesRepository`.
- `lib/domain/sync/pending_changes_repository.dart` — `PendingChanges`, `watch`, `discard`, `settle`, `clear`.
- `lib/app/{providers,bootstrap,app}.dart` — `pendingChangesProvider`, `staleSyncWarningProvider`, `outboxSettlerProvider`; nối outbox thật.
- `lib/presentation/` — Home, `OfflineBanner` (biến thể cảnh báo), S36, rời Hộ / bị xoá khỏi Hộ.
- `lib/services/home_screen_hint_service.dart` (+ bản web) — `onIphoneSafari`.
- `lib/l10n/app_{vi,en}.arb` — 8 chuỗi mới.
- `docs/firebase-environments.md` — mục "Outbox (Story 3.3b)".
- Test: contract outbox (memory + Emulator, 8 ca), unit test outbox / entry / storage / server Firestore / provider, widget test Home, banner (+ golden Windows và Linux), S36, rời Hộ, màn bị xoá khỏi Hộ; bước `16e-pending-sync` trong `app_test.dart`.

**Review:** 44 phát hiện (high 0, medium 9, low 32, false 3).
- Đã vá 13 nhóm: 7 medium (máy dùng chung không lưu nội dung, biên nhận bỏ `writes`, rời Hộ luôn bỏ bản của Hộ đó, test listener `outboxSettlerProvider` ở gốc app, test ánh xạ lỗi `readMarks`, ca contract xoá, test banner trên màn rời Hộ) và 6 low (xoá tính dấu theo lịch sử, thời hạn gửi lại, đối chiếu khởi động sau khi đổi Hộ, mã hoá `pageToken`, test `onIphoneSafari`, golden Linux).
- Hoãn 2 mục medium (xem `deferred`): bản `rejected` bị bỏ khi đăng xuất / rời Hộ mà chưa được xem (cần danh sách của 3.12); batch chờ không hiện trong store sau khi cache mất.
- Bác bỏ 29 mục, lý do từng mục ở Review Triage Log.

**Đề xuất review tiếp: có** (`followup_review_recommended: true`) — pass đầu vá 7 mục medium. Rủi ro chưa kiểm chứng: `SessionAwareOutboxStorage` (máy dùng chung) và đường gửi lại khi cache mất chỉ chạy trên unit test và Emulator Android, chưa chạy trong trình duyệt thật, kể cả Safari.

**Kiểm chứng (2026-12-01):**
- `dart format --set-exit-if-changed` (theo lô): exit 0. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 1909 đạt, 1 bỏ qua.
- Android emulator `emulator-5554` với Firebase Emulator (`demo-ourmoney`): `outbox_contract_test.dart` + `ledger_store_contract_test.dart` + `ledger_writer_contract_test.dart`: 35/35; `app_test.dart`: 1/1.
- WSL Ubuntu (Flutter 3.50.1 Linux): golden banner cảnh báo tạo mới; golden shell, S36, màn rời Hộ đạt.

**Rủi ro còn lại:**
- Nhiều tab web: mỗi tab đọc outbox một lần lúc mở; tab sau có thể tạm đánh dấu `rejected` batch đang commit của tab trước (storage tự về đúng khi tab trước lưu `confirmed`).
- Hộ chưa có document nào thì không phát hiện được cache bộ nhớ trên web, nên batch mất theo cache sẽ thành `rejected` thay vì được gửi lại.
- Sửa Tài khoản tiền bị máy khác sửa đè trước lượt đối chiếu bị phân loại `rejected` (theo quy tắc dấu của AD-20).
- Hai mục hoãn ở `deferred`.

### Lượt review tiếp theo (2026-12-01)

**Thay đổi:** không đổi hành vi, chỉ thêm test cho các nhánh chưa được kiểm chứng.
- `test/contract/outbox_contract.dart` — ca mới: update của phiên trước đã lên máy chủ rồi bị máy khác sửa thì vẫn `confirmed` nhờ mục `history:{writeId}`. Ca "online" khẳng định thêm `serverUpdatedAt` của biên nhận.
- `test/data/firestore/sync/firestore_ledger_source_test.dart` — source dựng qua `FirestoreLedgerBackend` làm tăng epoch của backend khi cache thiếu.
- `lib/data/firestore/outbox/ledger_outbox.dart` — getter `storage` (`@visibleForTesting`).
- `test/app/bootstrap_test.dart` — outbox thật dùng `SessionAwareOutboxStorage`.
- `integration_test/app_test.dart` — sau khi ghi offline: web (máy dùng chung) không có bản chờ nào trong `shared_preferences`, Android có 2. Sau khi online lại: không có bản `rejected`.

**Review:** 36 phát hiện (high 0, medium 5, low 26, false 5).
- Đã vá 5 nhóm: 3 medium (nhánh lịch sử của `readMarks`, epoch qua backend, storage của máy dùng chung) và 2 low (`serverUpdatedAt` của biên nhận, E2E kiểm không có bản `rejected`).
- Hoãn 1 mục mới (low, có từ trước): bản chờ trên máy dùng chung mất khi tải lại. Mục medium về bản `rejected` đã có sẵn trong `deferred`.
- Bác bỏ 30 mục, lý do từng mục ở Review Triage Log; 9 mục carried từ pass trước.

**Đề xuất review tiếp: không** (`followup_review_recommended: false`): lượt này không vá mục high nào (đã vá 0 high, 3 medium, 2 low).

**Kiểm chứng (2026-12-01):**
- `dart format --set-exit-if-changed` (theo lô): exit 0. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 1911 đạt, 1 bỏ qua.
- Android emulator `emulator-5554` với Firebase Emulator (`demo-ourmoney`): `outbox_contract_test.dart` + `ledger_store_contract_test.dart` + `ledger_writer_contract_test.dart` đạt 36/36; `app_test.dart` đạt 1/1.
- Web (headless Chrome, `flutter drive`, 390x844@2, chạy như CI) với Firebase Emulator: `app_test.dart` đạt.

**Rủi ro còn lại:** như ở trên. Ngoài ra, việc outbox không nằm trên máy dùng chung mới được kiểm trên Chrome, chưa kiểm trên Safari thật.
