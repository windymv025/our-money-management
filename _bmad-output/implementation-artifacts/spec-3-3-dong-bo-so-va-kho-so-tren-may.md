---
title: 'Story 3.3: Đồng bộ sổ và kho sổ trên máy'
type: 'feature'
created: '2026-11-30'
status: 'done'
baseline_revision: '1dce5b52b6e43428563d12d4c7c41805ffc80231'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Một lệnh tạo bị máy chủ từ chối vẫn ở lại trong LedgerStore (bản chờ "ma") tới hết phiên, vì feed bỏ qua thay đổi `removed`.
    evidence: |-
      Ở mốc 0 (listener không lọc), SDK giao document chờ (server_updated_at = null) rồi, khi bị từ chối, gỡ nó khỏi kết quả bằng thay đổi `removed`; LedgerFeed.apply chỉ thêm/cập nhật nên giữ bản chờ, và _replace giữ mọi document có serverMicros null. Lớp phủ bị bỏ khi confirmed là Err, nên store hiện bản đồng bộ "ma" đó tới lần mở app sau (cache không còn nó). Truy vấn lọc >= mốc không giao bản chờ (server timestamp chờ không khớp bộ lọc), nên chủ yếu xảy ra ở phiên đầu hoặc sau khi dọn cache. Muốn sửa phải xử lý `removed` cho document đang chờ, trái với dòng intent "Bỏ qua thay đổi removed"; cần Vuong quyết định, có thể gộp vào Story 3.3b (outbox, batch bị từ chối).
    location: >-
      lib/data/firestore/sync/ledger_feed.dart (apply, _replace); lib/data/firestore/sync/firestore_ledger_source.dart (_onSnapshot)
    severity: medium
  - summary: >-
      Test Web Locks (device_lock_web_test.dart, @TestOn('browser')) không chạy ở đâu cả: CI và local_ci.sh chỉ chạy `flutter test`, và máy này treo khi tải test trình duyệt.
    evidence: |-
      .github/workflows/ci.yml và tool/automation/local_ci.sh chỉ chạy `flutter test`, lệnh này bỏ qua test trình duyệt; E2E web dùng InProcessDeviceLock. Trên máy này `flutter test --platform chrome` treo khi nạp ("stalled CanvasKit WASM fetch"), kể cả với một test rỗng trong project mới. Cần thêm bước `flutter test --platform chrome test/services/impl/device_lock_web_test.dart` vào ci.yml và local_ci.sh (sửa .github/ là việc làm tay) trước khi có tác vụ nền thật đầu tiên.
    location: >-
      test/services/impl/device_lock_web_test.dart; .github/workflows/ci.yml
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Story 3.2 có cổng ghi `LedgerWriter` nhưng app chưa đọc sổ: chưa có `LedgerStore` theo Hộ, chưa listener delta AD-21 (mốc `server_updated_at`, khử trùng, đối soát), chưa giải bí danh `pf:` khi đọc (AD-4), bản ghi offline chưa hiện ở đâu, và chưa có cơ chế cho tác vụ nền chờ snapshot máy chủ dưới khoá mỗi máy.

**Approach:** Thêm vào `domain/ledger/` kho `LedgerStore` thuần Dart (nuôi bởi port `LedgerSource` + lớp phủ lạc quan từ batch của `LedgerWriter`) và `BackgroundTaskRunner` + port `DeviceLock` ở `domain/sync/`. Adapter Firestore (`data/firestore/sync/`) và memory dùng chung một bộ xử lý kênh thuần Dart (khử trùng, mốc, ghép bí danh). Nối provider theo Hộ đang mở, bật từ gốc app, và chạy cùng bộ contract test trên `memory/` và Firestore Emulator.

## Boundaries & Constraints

**Always:**
- Kênh (`LedgerChannel`): `sharedAccounts`, `sharedTransactions` (`households/{hid}/…`), `privateAccounts`, `privateTransactions`, `privateTransferSides` (`households/{hid}/private/{membershipId}/…`). Không có `limit` trên truy vấn sổ; `history` chưa đọc (Story 3.12).
- Listener delta mỗi kênh (AD-21): trước tiên nạp nền từ cache (`get(Source.cache)` cả collection), rồi listener `includeMetadataChanges: true`, lọc `server_updated_at >= mốc` (mốc 0 → không lọc). Khử trùng theo `(id, server_updated_at)` (micro giây lấy thẳng từ `Timestamp`, bản chờ = `null`). Mốc chỉ đẩy từ snapshot `!isFromCache && !hasPendingWrites`, bằng max `server_updated_at` trong snapshot đó, không bao giờ lùi. Bỏ qua thay đổi `removed` (sổ chỉ xoá mềm).
- Mốc lưu trên máy kèm số document của kênh lúc lưu, khoá `ourmoney.ledger_mark.{hid}.{zone}.{collection}` (`zone` = `shared` hoặc membership ID), không chứa dữ liệu người dùng. Mốc về 0 khi: `LocalDataRepository.clear()` hoặc `clearLeftovers()` dọn cache (xoá mọi khoá `ourmoney.ledger_mark.` **trước** khi dọn), hoặc lúc khởi động số document nền trong cache nhỏ hơn số đã lưu kèm mốc (cache đã mất dữ liệu, kể cả cache bộ nhớ của "Máy dùng chung").
- Đối soát theo kênh: sau snapshot máy chủ đầu tiên rồi mỗi giờ, chỉ khi snapshot mới nhất của kênh không có ghi chờ: so `count()` máy chủ với số document của kênh; lệch → `get(Source.server)` cả collection và thay toàn bộ nội dung kênh bằng kết quả. Offline hay lỗi → bỏ lượt, không báo lỗi.
- Đọc (AD-4), chỉ trong adapter: tài khoản sổ chung → `shared()`, vùng riêng → `private(me)`; Giao dịch vùng riêng → `Owned(id)`; sổ chung: `pf:me` → `Owned(transfer_sides/{txId}.fund_id)` khi có, chưa có thì `PrivateFundOf(me)`; `pf:{m}` khác → `PrivateFundOf(m)`; còn lại `Owned(id)`. Side đến sau Giao dịch thì Giao dịch được giải lại. Document đọc lỗi bị bỏ qua và báo `ErrorReporter` một lần mỗi document với tên collection, không ID, không nội dung.
- `LedgerStore` (một mỗi Hộ đang mở): trạng thái = bản đồng bộ + lớp phủ lạc quan. Lớp phủ của một document (từ `LedgerBatch.changes`, kèm `writeId`, `editedAt`) bị bỏ khi: bản đồng bộ cùng `writeId` hoặc `editedAt` muộn hơn tới; `confirmed` là `Err`; hoặc `confirmed` là `Ok` cho `create` mà bản đồng bộ đã có ID đó. `loaded` = mọi kênh đã có lần nạp đầu; `serverSynced(kênh)` hoàn tất khi kênh có snapshot máy chủ đầu tiên.
- Writer của provider là `OptimisticLedgerWriter` (bọc writer adapter, đẩy mọi batch trả về vào store); `AccountLookup` đọc tài khoản (kể cả đã xoá) từ store.
- `BackgroundTaskRunner.run(name, needs:, task:)`: chờ `serverSynced(needs)`, rồi chạy dưới `DeviceLock` tên `ourmoney.{hid}.{name}`; khoá đang bị giữ (tab khác) → bỏ lượt, không chạy. Web: Web Locks (`navigator.locks.request` với `ifAvailable`), không có API → khoá trong tiến trình; nền khác: khoá trong tiến trình.
- `domain/` thuần Dart, trả `Result`/không ném ra ngoài; chỉ `lib/data/` và `lib/services/impl/` import SDK. Không log số tiền, ghi chú, tên. Tên, comment, test bằng tiếng Anh đơn giản.

**Never:**
- Không UI, ARB, màn Sổ (3.10), `pending-pill`, outbox, đếm chờ đồng bộ, phân loại từ chối, biên nhận 30 ngày (3.3b); không đọc `history`.
- Không tác vụ nền thật (định kỳ, ghim `pf:`, ảnh, dọn) — chỉ cơ chế; không `PinIncomingPrivateTransfers` (Epic 6).
- Không đổi Rules, Functions, giao thức ghi hay bộ lập kế hoạch của 3.2 (chỉ thêm hàm đọc vào DTO); không `limit`, không `updated_at`/`edited_at` làm mốc, không lưu giá trị suy ra.
- Không chạy test trên `dev`/`prod`, không deploy, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Ghi offline | mất mạng; tạo TK `A` rồi Thu trên `A` qua writer của store | ngay sau `write` trả về, store có `A` và Thu đó (ID đúng) | — |
| Có mạng lại | sau dòng trên | `confirmed` `Ok`; máy chủ có document; store có đúng một bản mỗi ID | — |
| Máy khác ghi | máy chủ nhận Chi mới (giờ máy chủ) | store có Chi đó (Emulator ≤ 5 giây), không trùng | — |
| Quỹ riêng + CK hỗn hợp | writer tạo Quỹ `F` `private(me)`, CK `F → A` | store: `F` `private(me)`; CK `from: Owned(F)` | side chưa tới → `PrivateFundOf(me)` |
| CK vào Quỹ người khác | sổ chung `to_account_id 'pf:m2'` | `to: PrivateFundOf(m2)` | — |
| Bản sửa bị từ chối | máy chủ có `edited_at` muộn hơn; sửa cũ hơn | store hiện bản máy chủ sau khi `confirmed` `Err` | — |
| Xoá mềm | `delete` | store vẫn có Giao dịch, `deletedAt` khác `null` | — |
| Snapshot lặp | cùng `(id, server_updated_at)` | không phát trạng thái mới | — |
| Snapshot từ cache / có ghi chờ | `isFromCache` hoặc `hasPendingWrites` | áp nội dung, mốc giữ nguyên | — |
| Mở lại app | có mốc đã lưu, cache còn | nạp nền từ cache, listener lọc `>= mốc` | nền ít hơn số đã lưu → mốc 0 |
| Lệch đếm | máy chủ có document mốc không bắt được | đối soát kéo lại, store có nó | offline → bỏ lượt |
| Tác vụ nền | `run` khi kênh chưa có snapshot máy chủ | chờ; chạy sau snapshot máy chủ | store bị huỷ trước → `cancelled` |
| Khoá bận | `run` cùng tên khi lượt trước đang chạy | lượt sau `skipped`, tác vụ không chạy | — |
| Đăng xuất / đổi Hộ | scope đổi | store cũ đóng mọi listener và timer | — |

</intent-contract>

## Code Map

- `lib/domain/ledger/ledger_writer.dart` -- `LedgerWriter`, `LedgerBatch` (`writeId`, `editedAt`, `changes` đã đóng dấu, `confirmed`), `TransactionChange`/`AccountChange` (`op`, `after`), `AccountLookup`. Chỉ dùng.
- `lib/domain/ledger/ledger_rules.dart` -- `LedgerSnapshot` (tra `account`/`transaction` theo ID): trạng thái store dùng nó. Không sửa.
- `lib/domain/accounts/account.dart` (`Account` không có `editedAt`/`createdBy` → metadata `writeId`/`editedAt` đi riêng), `lib/domain/transactions/{transaction,account_ref}.dart` -- entity. Không sửa.
- `lib/data/firestore/ledger_writer/ledger_fields.dart` -- tên collection/trường, `ledgerZonePath`, `privateFundPrefix`, `WriteStamp.fromMap` (nhận `server_updated_at` `null`), `FieldReader`.
- `lib/data/firestore/ledger_writer/transaction_dto.dart`, `account_dto.dart`, `transfer_side_dto.dart` -- `fromMap` có sẵn (thời điểm phải là `DateTime`); thêm hàm sang entity.
- `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart` -- `firestoreData` (ghi); `dataFromFirestore` đã bị xoá ở 3.2, nay cần bản đọc (`Timestamp` → `DateTime` UTC, lồng nhau).
- `lib/data/memory/memory_ledger_writer.dart` -- `MemoryLedgerServer` (document theo đường dẫn, `apply`, `patch`, `clock`), `MemoryLedgerWriter._apply` (confirmed ngay). Cần: thông báo thay đổi, cờ `reachable` (writer xếp hàng batch khi `false`, áp theo thứ tự khi `true`).
- `lib/domain/sync/local_data_repository.dart`, `lib/data/firestore/firestore_local_data_repository.dart` -- `clear()` (terminate + clearPersistence), `clearLeftovers()`; thêm reset mốc. `test/data/firestore/firestore_local_data_repository_test.dart` -- test sẵn có.
- `lib/app/providers.dart` -- `householdMembershipsProvider` (:109, `HouseholdMembership.membershipId`, `isActive`), `currentHouseholdIdProvider` (:215), `authStateProvider`, khuôn provider `keepAlive` + override trong bootstrap.
- `lib/app/bootstrap.dart` (:116-200) -- danh sách override; thêm ledger backend, `deviceLockProvider`, `SyncMarks` dùng chung cho backend và local data.
- `lib/app/app.dart` (:76-80) -- `ref.listen(signedOutElsewhereProvider, …)`: thêm `ledgerStoreProvider` theo cùng khuôn để đồng bộ chạy khi có Hộ mở.
- `lib/presentation/auth/sign_out_controller.dart:117` -- `clear()` sau đăng xuất; store bị huỷ khi `uid` về `null`.
- `lib/data/firestore/cache_clear_marker{,_web,_stub}.dart` -- khuôn import có điều kiện + `localStorage` qua `dart:js_interop`, áp cho Web Locks.
- `test/contract/ledger_writer_contract.dart`, `integration_test/ledger_writer_contract_test.dart` -- khuôn harness/`ContractTest`, seed Hộ bằng REST, Auth Emulator. `integration_test/support/firestore_rest.dart` -- REST `Bearer owner`; thêm ghi kèm giờ máy chủ (`:commit` với `setToServerValue: REQUEST_TIME`).
- `test/support/ledger_fixtures.dart` -- `account(...)`, `income(...)`, `expense(...)`, `transfer(...)`, `vnd`, `owned`, `fixedDay`.
- `integration_test/app_test.dart:186-240` -- override thủ công giống bootstrap; thêm ledger backend để E2E chạy cùng listener sổ (đăng xuất, rời Hộ).
- `tool/check_imports.dart` -- luật import AD-1.

## Tasks & Acceptance

**Execution:**
- `pubspec.yaml` -- `shared_preferences: 2.5.6` (đã thử resolve) -- lưu mốc trên máy.
- `lib/domain/ledger/ledger_store.dart` -- `LedgerChannel`; `EntryStamp(writeId, editedAt)`; `LedgerSourceState` (accounts, transactions, stamp theo ID, `loadedChannels`, `serverSyncedChannels`); port `LedgerSource { Stream<LedgerSourceState> watch(); Future<void> close(); }`; `LedgerState` (`snapshot: LedgerSnapshot`, `loaded`); `LedgerStore` (`current`, `watch()` phát hiện tại trước, `applyBatches`, `serverSynced(Set<LedgerChannel>)` → `Future<bool>` (`false` nếu bị huỷ trước), `dispose`); `OptimisticLedgerWriter implements LedgerWriter`.
- `lib/domain/ledger/ledger_backend.dart` -- `LedgerScope(householdId, uid, membershipId)`; port `LedgerBackend { LedgerSource source(LedgerScope); LedgerWriter writer(LedgerScope, AccountLookup); }`.
- `lib/domain/sync/background_tasks.dart` -- port `DeviceLock { Future<bool> tryRun(String name, Future<void> Function() action); }` (`false` = khoá bận, không chạy); `InProcessDeviceLock`; `BackgroundTaskOutcome { ran, skipped, cancelled }`; `BackgroundTaskRunner`.
- `lib/services/impl/device_lock/device_lock.dart` (+ `_web.dart`, `_stub.dart`) -- `createDeviceLock()`: Web Locks trên web (không có `navigator.locks` → `InProcessDeviceLock`), nền khác `InProcessDeviceLock`.
- `lib/data/firestore/ledger_writer/{transaction,account,transfer_side}_dto.dart` -- `TransactionDto.toTransaction(AccountRef Function(String stored) resolve)` → `Result` (Thu/Chi thiếu `category_id`, CK thiếu `to_account_id` → `InvalidData`); `AccountDto.toAccount(AccountVisibility)`.
- `lib/data/firestore/sync/ledger_feed.dart` -- thuần Dart, dùng chung hai adapter: `RawLedgerDoc(id, data, serverMicros?)`, `ChannelSnapshot(docs, fromCache, hasPendingWrites, replaceAll)`; `LedgerFeed(scope, reporter?)`: áp snapshot theo kênh (khử trùng, mốc, `serverSynced`), đếm document, ghép entity (vùng, bí danh, side), phát `LedgerSourceState` khi có đổi.
- `lib/data/firestore/sync/sync_marks.dart` -- `SyncMark(micros, count)`, port `SyncMarks` (`read`, `write`, `clearAll`), `SharedPreferencesSyncMarks`, `MemorySyncMarks`; `ledgerMarkKey(...)`.
- `lib/data/firestore/sync/firestore_values.dart` -- `dataFromFirestore`, `microsOf(Timestamp)`.
- `lib/data/firestore/sync/firestore_ledger_source.dart` -- `FirestoreLedgerSource implements LedgerSource`: mỗi kênh nền cache → so số đã lưu → listener delta; lưu mốc sau mỗi snapshot máy chủ; đối soát (`reconcileEvery` mặc định 1 giờ, `reconcileNow()` cho test); `close()` huỷ listener và timer.
- `lib/data/firestore/sync/firestore_ledger_backend.dart` -- `FirestoreLedgerBackend implements LedgerBackend` (`FirebaseFirestore` lười, `SyncMarks`, `ErrorReporter?`).
- `lib/data/memory/memory_ledger_writer.dart` -- `MemoryLedgerServer`: `reachable`, `Stream<String> changes`, thời điểm máy chủ ghi kèm; `MemoryLedgerWriter` xếp hàng khi không tới được máy chủ.
- `lib/data/memory/memory_ledger_source.dart` -- `MemoryLedgerSource` (đọc `MemoryLedgerServer` qua `LedgerFeed`; không tới được thì không giao gì) và `MemoryLedgerBackend`.
- `lib/data/firestore/firestore_local_data_repository.dart` -- nhận `SyncMarks?`; `clearAll()` trước khi dọn trong `clear()` và `clearLeftovers()`.
- `lib/app/providers.dart` -- `ledgerBackendProvider` (mặc định `null`; bootstrap tạo một `SharedPreferencesSyncMarks` dùng chung cho backend và local data), `deviceLockProvider` (mặc định `InProcessDeviceLock`), `ledgerScopeProvider` (uid + Hộ hiện tại + membership `active` của nó), `ledgerStoreProvider` (keepAlive, `LedgerStore?`, `dispose` khi scope đổi), `ledgerStateProvider` (`Stream<LedgerState?>`), `ledgerWriterProvider` (`LedgerWriter?`), `backgroundTaskRunnerProvider`.
- `lib/app/bootstrap.dart`, `lib/app/app.dart`, `integration_test/app_test.dart` -- nối như Code Map.
- `test/contract/ledger_store_contract.dart` -- `LedgerStoreHarness` (`store`, `writer`, `uid`, `membershipId`, `otherMembershipId`, `goOffline`/`goOnline`, `serverWrite(path, fields)` giờ máy chủ, `serverDoc`, `waitFor(predicate)`, `setClock`) + mọi dòng I/O Matrix tới `Xoá mềm`, cộng `serverSynced` chờ khi offline và hoàn tất khi online.
- `test/data/memory/memory_ledger_store_test.dart`, `integration_test/ledger_store_contract_test.dart` (+ ca chỉ-Firestore: mở lại với mốc từ cache offline; đối soát kéo lại document có `server_updated_at` cũ hơn mốc).
- Unit test: `test/data/firestore/sync/ledger_feed_test.dart`, `sync_marks_test.dart`; `test/domain/ledger/ledger_store_test.dart` (lớp phủ: 4 điều kiện bỏ, `loaded`, `serverSynced`, `dispose`); `test/domain/sync/background_tasks_test.dart`; DTO → entity trong `ledger_dtos_test.dart`; reset mốc trong `firestore_local_data_repository_test.dart`; `test/app/ledger_providers_test.dart` (scope, tạo/huỷ store khi đổi Hộ, `null` khi không có backend). `test/services/impl/device_lock_web_test.dart` (`@TestOn('browser')`).
- `docs/firebase-environments.md` -- mục "Ledger sync (Story 3.3)": kênh, mốc và lúc về 0, đối soát, khoá tác vụ nền.

**Acceptance Criteria:**
- Given listener delta, when đồng bộ, then lọc `server_updated_at >= mốc`, khử trùng `(id, server_updated_at)`, mốc chỉ đẩy từ snapshot `!isFromCache && !hasPendingWrites`, đối soát theo kênh, mốc về 0 khi cache bị dọn, cache vẫn persistent không giới hạn (settings của 2.8 không đổi) — kiểm bằng unit test `LedgerFeed`/`SyncMarks`/local data và ca Emulator.
- Given cùng bộ contract, when chạy trên `memory/` (`flutter test`) và Emulator (`flutter test integration_test/ledger_store_contract_test.dart --flavor dev`), then đều đạt, gồm "ghi offline → hiện ngay ở Sổ".
- Given tác vụ nền, when app mở lại, then nó chỉ chạy sau snapshot máy chủ của kênh cần, dưới một khoá mỗi máy (Web Locks trên web).
- Given đăng nhập và có Hộ `active`, when app chạy, then đúng một `LedgerStore` cho Hộ đó; đổi Hộ hay đăng xuất thì store cũ đóng; E2E `app_test.dart` trên Android vẫn đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-01 — Review pass
- verdicts: 36 findings — high 0, medium 8, low 21, false 6, maybe-false 1
- findings:
  - `[medium]` `[defer]` (blind) Bản chờ bị từ chối hoặc bị xoá cứng ở lại store mãi vì feed bỏ qua `removed` — có thật với lệnh tạo bị từ chối ở mốc 0 (xem `deferred`). Không có Command nào xoá cứng (`functions/src` không có `.delete()`), nên phần xoá cứng chưa xảy ra. Sửa đúng phải xử lý `removed`, trái với dòng intent "Bỏ qua thay đổi removed".
  - `[low]` `[reject]` (blind) Listener lỗi không được khởi động lại; kênh không bao giờ `loaded` — Firestore tự thử lại lỗi tạm thời, chỉ báo lỗi vĩnh viễn (permission-denied thì app dọn máy). Hiếm, và sửa cần thêm cơ chế thử lại.
  - `[low]` `[reject]` (blind) Đối soát chỉ theo số lượng có điểm mù — intent quy định đúng cách so `count()` này.
  - `[low]` `[reject]` (blind) Mỗi snapshot xử lý lại cả tập kết quả — `apply` khử trùng trước khi đọc DTO, nên chỉ còn bước đổi kiểu rẻ; sau phiên đầu, truy vấn lọc theo mốc nên nhỏ. Đổi sang `docChanges` không phải sửa trực tiếp.
  - `[false]` `[reject]` (blind) `ledgerWriterProvider` ném lỗi khi backend không khởi động — scope cần `uid` từ Firebase Auth, tức là Firebase app đã có, nên `_firestore()` không ném.
  - `[low]` `[reject]` (blind) Tác vụ nền lỗi thì im lặng — chưa có tác vụ thật (Never); báo lỗi sẽ thêm cùng tác vụ đầu tiên.
  - `[low]` `[reject]` (blind) Tác vụ đang chạy không huỷ được — chưa có tác vụ thật; story của từng tác vụ lo.
  - `[low]` `[reject]` (blind) Mốc nằm trong `localStorage` trên "Máy dùng chung" — intent đã tính trường hợp này (cache bộ nhớ → mốc 0); khoá chỉ chứa ID, không chứa dữ liệu người dùng; đăng xuất thì xoá.
  - `[low]` `[reject]` (blind) `toTransaction` bỏ `to_amount` khi thiếu `to_currency` — writer luôn ghi cả hai; chỉ document hỏng mới gặp. Sửa là thêm một nhánh kiểm tra.
  - `[false]` `[reject]` (blind) Tài khoản hai vùng dùng chung một map — AD-22 chỉ đổi vùng Giao dịch; tài khoản không đổi vùng, nên không có cùng ID ở hai vùng.
  - `[medium]` `[defer]` (blind) Test Web Locks không chạy trong CI — có thật (xem `deferred`); thêm vào CI phải sửa `.github/`.
  - `[medium]` `[patch]` (blind) Đường lỗi của nguồn Firestore chưa có test — đã thêm `test/data/firestore/sync/firestore_ledger_source_test.dart` (permission-denied im lặng; mã khác báo đúng một `LedgerSyncError` mỗi kênh, không có ID).
  - `[low]` `[reject]` (blind) Đối soát không chặn chạy chồng và mỗi tab đều đếm — mỗi kênh chỉ chạy một lượt đầu, rồi mỗi giờ một lượt; chỉ tốn thêm vài lần đọc. Sửa cần thêm trạng thái.
  - `[low]` `[reject]` (blind) `flutter_test_config.dart` trong `test/services/impl/` thay config gốc cho test connectivity — test đó vẫn đạt và không vẽ gì; muốn chuyển thư mục thì phải sửa đường dẫn trong Verification của spec.
  - `[low]` `[reject]` (edge) Listener lỗi không khởi động lại (trùng với mục blind ở trên) — cùng lý do.
  - `[low]` `[reject]` (edge) `count()` treo thì các lượt chồng lên nhau — chạy trên Emulator, lượt offline kết thúc nhanh (test mới); mỗi giờ chỉ thêm một lượt.
  - `[low]` `[reject]` (edge) Số lượng bằng nhau nhưng tập document khác — intent quy định so `count()`.
  - `[low]` `[reject]` (edge) `replaceAll` giữ document đã xoá cứng — chưa có Command xoá cứng; intent: sổ chỉ xoá mềm.
  - `[false]` `[reject]` (edge) Tài khoản cùng ID ở hai vùng — không xảy ra, như trên.
  - `[false]` `[reject]` (edge) `pf:me` ở cả hai đầu một CK sổ chung — bộ lập kế hoạch đặt CK có cả hai đầu của mình vào vùng riêng (`ledger_write_plan.dart:316`).
  - `[low]` `[reject]` (edge) Hành động trong hàng đợi của memory server ném lỗi — chỉ là test double, `apply` không ném.
  - `[low]` `[reject]` (edge) `serverSynced` hoàn tất trước lượt đối soát đầu — intent định nghĩa `serverSynced` là snapshot máy chủ đầu tiên.
  - `[maybe-false]` `[reject]` (edge) Lần ghi mốc đang dở có thể tới sau `clearAll` — `close()` đặt `_closed` đồng bộ, các thao tác `shared_preferences` chạy theo thứ tự; nếu có thật thì `usableMark` vẫn chặn, nên chỉ ở mức low.
  - `[medium]` `[patch]` (verification) Listener delta mở lại với mốc > 0 chưa được kiểm là còn giao bản ghi mới — đã thêm ca Emulator "opened again online from a saved mark…" (đạt, 0,21 giây) và `test/data/firestore/sync/firestore_values_test.dart` (khứ hồi micro giây chính xác).
  - `[medium]` `[patch]` (verification) `LedgerSyncError` và nhánh bỏ qua permission-denied chưa có test — cùng bản vá với mục blind ở trên.
  - `[medium]` `[defer]` (verification) Test Web Locks không chạy ở CI hay local CI — gộp với mục deferred về Web Locks.
  - `[low]` `[patch]` (verification) Đăng xuất chưa kiểm store sổ đóng trước `clear` — `sign_out_dialog_test.dart` nay kiểm `ledgerClose` đứng trước `clear` (đã thử bỏ dòng `read` thì test hỏng).
  - `[low]` `[patch]` (verification) Bootstrap chưa kiểm `SyncMarks` dùng chung — `bootstrap_test.dart` nay kiểm backend Firestore cùng reporter và cùng đối tượng `marks` với local data.
  - `[medium]` `[patch]` (verification) Chưa có gì chứng minh widget gốc tự bật đồng bộ — `bootstrap_test.dart` nay ghi lại lời gọi `source(scope)` mà không đọc provider (đã thử bỏ `listen` thì test hỏng).
  - `[low]` `[reject]` (verification) Listener lỗi không khởi động lại (trùng với mục blind ở trên) — cùng lý do.
  - `[low]` `[reject]` (verification) Phạm vi của `flutter_test_config.dart` (trùng với mục blind ở trên) — cùng lý do.
  - `[medium]` `[patch]` (intent) Không test nào chứng minh bộ lọc `>= mốc` — cùng bản vá ca Emulator mở lại online.
  - `[low]` `[reject]` (intent) Ca contract Quỹ riêng không phân biệt được lớp phủ với việc adapter giải bí danh — phần giải bí danh đã có trong `ledger_feed_test` ("pf:me is the fund of its transfer side…").
  - `[false]` `[reject]` (intent) Đối soát giữ bản mới hơn thay vì thay nguyên văn — đây là cách đọc hợp lý của intent: thay nội dung kênh, nhưng không lùi về bản cũ hơn bản đã có.
  - `[false]` `[reject]` (intent) Sửa `memory_ledger_writer.dart` là đổi 3.2 — Never chỉ cấm đổi giao thức ghi và bộ lập kế hoạch; memory server là test double, và Code Map yêu cầu sửa nó.
  - `[low]` `[reject]` (intent) `DeviceLock.tryRun` ném lại lỗi của action trong `domain/` — lỗi đó đến từ code của chính bên gọi; `BackgroundTaskRunner.run` không bao giờ ném.

## Design Notes

**Vì sao nạp nền từ cache rồi mới delta:** store sống trong bộ nhớ nên cần mọi document; listener `>= mốc` chỉ trả phần mới. Nền từ cache không tốn đọc máy chủ; listener lọc giữ chi phí mở lại app nhỏ (Firestore tính đọc lại toàn bộ nếu listener đứt > 30 phút). Đếm kèm mốc phát hiện cache đã mất dữ liệu (soft delete nên số document một kênh không giảm, trừ Command xoá cứng — đối soát lo).

**Lớp phủ lạc quan:** bắt buộc cho `memory/` (không có cache) và cho mọi trường hợp truy vấn lọc không trả bản chờ của SDK. Ví dụ quyết định:

```dart
bool dropOverlay(Overlay o, SyncedEntry? s, Result<void, Failure>? confirmed) =>
    (s != null && (s.writeId == o.writeId || s.editedAt.isAfter(o.editedAt))) ||
    confirmed is Err ||
    (confirmed is Ok && o.op == WriteOp.create && s != null);
```

**Khoá Web Locks:** `navigator.locks.request(name, {ifAvailable: true}, cb)`; `cb(null)` nghĩa là bận → `false`. Callback trả `Promise` hoàn tất khi tác vụ Dart xong.

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `dart format --output=none --set-exit-if-changed` trên mọi file `*.dart` (theo lô `xargs -n 100`) -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt, gồm contract `memory/`.
- `flutter test --platform chrome test/services/impl/device_lock_web_test.dart` -- expected: đạt (nếu máy không có Chrome thì ghi lại).
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test/ledger_store_contract_test.dart --flavor dev"` và `ledger_writer_contract_test.dart` trên Android emulator -- expected: đạt.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test/app_test.dart --flavor dev"` trên Android emulator -- expected: đạt.

## Auto Run Result

Status: done

**Thay đổi:** app nay đọc sổ của Hộ đang mở qua đúng một `LedgerStore` (bản đồng bộ cộng lớp phủ lạc quan), nuôi bởi listener delta AD-21 trên 5 kênh. Có mốc `server_updated_at` lưu trên máy kèm số document, về 0 khi dọn cache. Có đối soát `count()` theo kênh, và adapter giải bí danh `pf:` (AD-4) khi đọc. `OptimisticLedgerWriter` cho bản ghi offline hiện ngay. Có `BackgroundTaskRunner` chờ snapshot máy chủ rồi chạy dưới `DeviceLock` (Web Locks trên web). Firestore và memory dùng chung lõi `LedgerFeed`.

**File:**
- `lib/domain/ledger/ledger_store.dart`, `ledger_backend.dart` — store, port nguồn và backend, writer lạc quan.
- `lib/domain/sync/background_tasks.dart` — `DeviceLock`, `InProcessDeviceLock`, `BackgroundTaskRunner`.
- `lib/data/firestore/sync/` — `ledger_feed.dart` (lõi thuần Dart), `sync_marks.dart`, `firestore_values.dart`, `firestore_ledger_source.dart`, `firestore_ledger_backend.dart`.
- `lib/data/memory/memory_ledger_source.dart`, `memory_ledger_writer.dart` — adapter memory (khi không tới được máy chủ thì xếp hàng, có luồng thay đổi).
- `lib/data/firestore/ledger_writer/{transaction,account}_dto.dart` — đổi DTO sang entity.
- `lib/data/firestore/firestore_local_data_repository.dart` — xoá mốc trước khi dọn cache.
- `lib/services/impl/device_lock/` — Web Locks và bản stub.
- `lib/app/{providers,bootstrap,app}.dart`, `lib/presentation/auth/sign_out_controller.dart` — nối provider theo scope; gốc app bật đồng bộ.
- `pubspec.yaml` — `shared_preferences`.
- `docs/firebase-environments.md` — mục "Ledger sync (Story 3.3)".
- Test: contract `test/contract/ledger_store_contract.dart` (chạy trên memory và Emulator), `integration_test/ledger_store_contract_test.dart`, unit test cho feed, mốc, giá trị Firestore, nguồn Firestore, store, tác vụ nền, provider, bootstrap, đăng xuất, local data, DTO, khoá web.

**Review:** 36 phát hiện. Đã vá 5 nhóm, đều là test còn thiếu:
- 3 nhóm medium: listener mở lại với mốc > 0, báo `LedgerSyncError`, gốc app bật đồng bộ.
- 2 nhóm low: thứ tự đóng store khi đăng xuất, `SyncMarks` dùng chung trong bootstrap.

Hoãn 2 mục, xem `deferred`: lệnh tạo bị từ chối để lại bản "ma" trong store; test Web Locks không chạy ở CI. Bác bỏ 29 mục, lý do từng mục ở Review Triage Log. Vì sao không cần review tiếp (`followup_review_recommended: false`): cả 3 bản vá medium là test, đều đã chạy đạt, và đã thử gỡ đoạn code được bảo vệ thì test hỏng. Rủi ro còn lại nằm ở các mục hoãn.

**Kiểm chứng (2026-12-01):**
- Đạt:
  - `flutter pub get` và `dart run build_runner build`.
  - `dart format --set-exit-if-changed`: exit 0.
  - `flutter analyze`: No issues found.
  - `dart run tool/check_imports.dart`: OK.
  - `flutter test`: 1822 đạt, 1 bỏ qua.
- Đạt trên Android emulator `Pixel_API_36` với Firebase Emulator (`demo-ourmoney`):
  - `ledger_store_contract_test.dart`: 12/12.
  - `ledger_writer_contract_test.dart`: 15/15.
  - `app_test.dart`: 1/1.
- Không chạy được: `flutter test --platform chrome test/services/impl/device_lock_web_test.dart` treo khi nạp ("stalled CanvasKit WASM fetch"). Đây là lỗi môi trường máy này: một test rỗng cũng treo như vậy.
- Đã thêm ca chỉ-Firestore "reconciling offline skips the round; online it runs" để phủ dòng ma trận "Lệch đếm → offline → bỏ lượt".

**Rủi ro còn lại:**
- Khoá Web Locks chưa từng chạy trong trình duyệt thật.
- Lệnh tạo bị máy chủ từ chối hiện "ma" trong store tới hết phiên (mục hoãn).
- Listener lỗi vĩnh viễn (không phải permission-denied) không được khởi động lại. Khi đó kênh chưa `loaded` và tác vụ nền chờ tới khi đổi scope.
