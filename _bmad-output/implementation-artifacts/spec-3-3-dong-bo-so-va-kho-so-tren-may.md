---
title: 'Story 3.3: Đồng bộ sổ và kho sổ trên máy'
type: 'feature'
created: '2026-11-30'
status: 'in-progress'
baseline_revision: '1dce5b52b6e43428563d12d4c7c41805ffc80231'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: ['oversized']
deferred: []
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
