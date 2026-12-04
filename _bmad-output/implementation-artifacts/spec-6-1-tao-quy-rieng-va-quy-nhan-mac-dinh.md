---
title: 'Story 6.1: Tạo Quỹ riêng và Quỹ nhận mặc định'
type: 'feature'
created: '2026-12-05'
baseline_revision: 'f06c07d5ae828b0c0f68cad9eeeb01cdb6538a87'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-6-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Quỹ riêng hiện trong bộ chọn Tài khoản tiền của S11 và Mẫu, nên luồng ghi Thu/Chi/Chuyển khoản/Mẫu với Quỹ riêng (việc của 6.2) đã chạm tới được; lưu Mẫu với Quỹ riêng bị InvalidDataFailure.
    evidence: |-
      pickableAccounts không lọc theo phạm vi; record_form_screen.dart và template_form_screen.dart dùng nó; _resolveTemplateChange chỉ nhận tài khoản sổ chung. Intent 6.1 loại trừ ghi trong Quỹ riêng (6.2); 6.2 nằm cùng PR epic nên người dùng không gặp khoảng giữa nếu 6.2 xử lý Mẫu và Giao dịch dùng Quỹ riêng.
    location: >-
      lib/domain/accounts/account_layout.dart (pickableAccounts); lib/presentation/templates/template_form_screen.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** Lớp dữ liệu vùng riêng đã có từ Epic 3 nhưng chưa ai tạo được Quỹ riêng: S25 chỉ tạo Quỹ chung và chỉ Chủ hộ mở được, S29 bỏ qua Quỹ riêng, không có badge, và chưa có Quỹ nhận mặc định (`default_receiving_fund_id` trên document `private/{membership_id}` chưa có rule, chưa được ghi hay đọc). Thành viên khác cũng chưa biết ai nhận được Chuyển khoản vào Quỹ riêng (FR-13, FR-5, AD-3, AD-23, UX-DR168, UX-DR193, UX-DR308, UX-DR324–UX-DR328, UX-DR331, UX-DR377).

**Approach:** S25 cho Chủ hộ chọn phạm vi Chung/Riêng, Người ghi chỉ Riêng; `LedgerWriter` ghi Quỹ riêng vào vùng riêng và, cùng batch, document vùng (`default_receiving_fund_id`) qua một `LedgerChange` mới; `LedgerStore` đọc document vùng thành `LedgerSnapshot.privateZone`. Use case giữ bất biến "luôn có đúng một Quỹ nhận mặc định khi còn Quỹ riêng chưa lưu trữ" và công bố `accepts_private_transfers`/`private_receiving_currency` lên `members/{uid}`. Chủ Quỹ thấy Quỹ ở S29, S24, Home › Số dư, S11, S26, S28 với `private-fund-badge`; người khác không thấy gì (dữ liệu không tới máy họ; Rules chứng minh).

## Boundaries & Constraints

**Always:**
- **Domain — entity và helper (thuần Dart):**
  - `PrivateZone` (freezed, `lib/domain/accounts/private_zone.dart`): `membershipId`, `defaultReceivingFundId` (`String?`). `LedgerSnapshot` thêm tham số tuỳ chọn `PrivateZone? privateZone` (mặc định `null` = document vùng chưa có).
  - `lib/domain/accounts/private_funds.dart`: `ownPrivateFunds(snapshot)` (Tài khoản tiền sống có `PrivateVisibility`, theo `liveAccountsInOrder`); `receivingFundOf(snapshot)` → Quỹ mà `privateZone.defaultReceivingFundId` trỏ tới **nếu** nó sống, không lưu trữ (`hidden == false`) và là Quỹ riêng, ngược lại `null`; `receivingCandidates(snapshot, {String? excludeId})` = Quỹ riêng sống, không lưu trữ, trừ `excludeId`.
  - **Bất biến** sau mỗi lần ghi của use case: còn ≥ 1 Quỹ riêng sống không lưu trữ ⇔ có đúng một Quỹ nhận mặc định hợp lệ; Quỹ đã lưu trữ hay đã xoá không bao giờ là mặc định.
- **Domain — `LedgerChange` mới `PrivateZoneChange`** (`ledger_writer.dart`): `create(PrivateZone)` / `update(before:, after:)`, `id` = `membershipId`. Chỉ cho vùng của chính người ghi (khác → `PermissionDeniedFailure`). Đi kèm được như **companion** của `AccountChange` (create/update/delete/restore) của Quỹ riêng của người ghi, hoặc đứng một mình làm primary. `create` khi `snapshot.privateZone == null`, ngược lại `update`.
- **Use case (`account_use_cases.dart`)** — `AccountUseCases(writer, {membershipId, receiving, newId})`; `membershipId` và `PrivateReceivingPublisher` gắn theo `ledgerScope` ở provider:
  - `AccountDraft` thêm `private` (bool, mặc định `false`), `makeDefault` (bool), `newDefaultId` (`String?`); `GroupChoice` thêm `NoGroup` (Quỹ vào "Chưa xếp nhóm").
  - `SaveAccount` tạo Quỹ riêng: `type == fund` bắt buộc (khác → `InvalidDataFailure`), `visibility: private(membershipId)`, tiền tệ = tiền tệ chính, nhóm theo `GroupChoice` (nhóm là nhóm sổ chung; `NewDefaultGroup` vẫn tạo nhóm "Quỹ" khi người dùng chọn — chỉ Chủ hộ được form đưa lựa chọn này). Sửa không đổi được phạm vi (`InvalidDataFailure`).
  - Quỹ nhận mặc định, tính trên snapshot sau thay đổi:
    - tạo/bỏ lưu trữ/khôi phục khi `receivingFundOf == null` → Quỹ đó thành mặc định (bất kể `makeDefault`);
    - `makeDefault` trên Quỹ riêng không lưu trữ khác mặc định hiện tại → nó thành mặc định;
    - lưu trữ hoặc xoá Quỹ đang mặc định: `receivingCandidates(excludeId: nó)` không rỗng → `newDefaultId` bắt buộc và phải thuộc danh sách đó (thiếu/sai → `InvalidDataFailure`, không ghi gì); rỗng → mặc định thành `null`.
    - Mọi đổi mặc định là `PrivateZoneChange` companion trong **cùng** `LedgerOperation` với `AccountChange`; chỉ đổi mặc định (sửa Quỹ khác không đổi gì khác) → primary một mình.
  - `SetAccountHidden`, `DeleteAccount`, `RestoreAccount` áp cùng quy tắc (thêm tham số tuỳ chọn `newDefaultId` cho hai thao tác đầu).
  - Sau khi `writer.write` trả `Ok` và (có mặc định trước) ≠ (có mặc định sau) hoặc tiền tệ mặc định đổi: gọi `receiving.publish(accepts: sau != null, currency: sau?.currency)` **không chờ** máy chủ; lỗi của nó không làm hỏng kết quả use case.
- **Port `PrivateReceivingPublisher`** (`lib/domain/household/members_repository.dart`): `Future<void> publish({required bool accepts, String? currency})`; không ném. Firestore (`lib/data/firestore/`): `members/{uid}` `set(merge)` `{accepts_private_transfers, private_receiving_currency (chỉ khi currency != null), server_updated_at: serverTimestamp()}`, không `await` ack máy chủ (không treo khi offline), lỗi chỉ báo mã qua reporter như `FirestoreHouseholdSettingsRepository._report`. Fake trong `test/support/` ghi lại các lần gọi.
- **Data — ghi (`ledger_write_plan.dart` + outbox + memory):** đường dẫn `ledgerZonePath(hid, membershipId)` (document, không phải collection); nội dung `id`, `default_receiving_fund_id` (string hoặc `null`), trường giao thức `WriteStamp`; create thêm `created_by`, `created_at`, `deleted_at: null` (set đầy đủ), update `merge`. Cost = `baseDocumentLookups` + 1 khi fund ≠ `null` (rule `existsAfter`). `_resolveChange`, `_materialize`, `_validCompanions`, `OutboxEntry.marksOf` (collection `private`), `MemoryOutboxServer._membershipOf`, `MemoryLedgerServer._allows` hiểu document vùng.
- **Data — đọc:** `LedgerChannel.privateZone` (`isPrivate == true`) nghe **một document** bằng `doc(...).snapshots(includeMetadataChanges: true)`: không mark, không reconcile `count()`; document thiếu vẫn là snapshot hợp lệ (0 doc) nên `loaded`/`serverSynced` không treo. `LedgerFeed` giữ `PrivateZone?` + `EntryStamp`; `LedgerSourceState` → `LedgerStore` (overlay lạc quan + `_dropSettled` như entity khác; `applyBatches`, `_onConfirmed`) → `LedgerSnapshot.privateZone`. `MemoryLedgerSource` khớp đúng đường dẫn document vùng của scope.
- **Rules (`firestore.rules`, trong `match /private/{membershipId}`)** — giao cho subagent `firebase:firestore-rules-author`: `allow get: if holdsZone()`; `create: canWriteZone() && stampedWrite() && validCreate(membershipId, ['create'])` + khoá chỉ gồm `id, default_receiving_fund_id, created_by, created_at, deleted_at` + `protocolKeys()`; `update: canWriteZone() && stampedWrite() && validChange(false) && changedKeys().hasOnly(protocolKeys() + ['default_receiving_fund_id'])`; cả hai: `default_receiving_fund_id == null` hoặc (`isDocId` và `existsAfter(.../private/$(membershipId)/accounts/$(id))`); `list`, `delete`: false. Cập nhật chú thích "zone document has no rule yet" và chú thích cost.
- **Presentation:**
  - `PrivateFundBadge` (`lib/presentation/accounts/private_fund_badge.dart`, biến thể chủ Quỹ): pill trung tính (nền `surfaceContainerHigh`, chữ/icon `onSurfaceVariant`, `Icons.lock_outline` 12px, `labelSm`, bo tròn đầy, padding `spaceXxs`/`spaceSm` như `RowTag`), không chạm được, chữ "Quỹ riêng"; nhãn trình đọc màn hình của dòng Quỹ: "<tên Quỹ>, Quỹ riêng, chỉ bạn thấy"; icon trang trí (`excludeSemantics`). Thay dòng loại ở `AccountCard` (S24, Home › Số dư, S29), `PickerRow` của `AccountPickerSheet` (S11 + Mẫu), header S26, dòng S28.
  - **S29:** `fundLayout` gồm cả Quỹ riêng của chính mình (snapshot chỉ có của mình); tổng gồm Số dư của chúng. "Tạo Quỹ" khi `manageAccountsAndCategories` **hoặc** `manageOwnPrivateFunds`; chạm thẻ/"Bỏ lưu trữ": Quỹ chung cần `manageAccountsAndCategories`, Quỹ riêng cần `manageOwnPrivateFunds`. Trạng thái trống của Người ghi: có "Tạo Quỹ" và câu mới về Quỹ riêng. Có Quỹ riêng đã xoá → `DeletedAccountsEntry` ở cuối S29 mở S28.
  - **S25:** quyền của `WriteAccessGate` = `manageOwnPrivateFunds` khi đang là Quỹ riêng (tạo với phạm vi Riêng hoặc sửa Quỹ riêng), ngược lại như cũ. Loại = Quỹ: trường "Phạm vi" là lựa chọn Chung/Riêng (key `account-form-scope`) cho Chủ hộ khi tạo; Người ghi chỉ có loại Quỹ và phạm vi Riêng cố định (chỉ đọc); khi sửa, chỉ đọc. Phạm vi Riêng: helper giải thích quyền riêng tư; nhóm mặc định = nhóm mặc định của loại Quỹ nếu có, không có thì Chủ hộ thấy "Nhóm mới: Quỹ", Người ghi thấy "Chưa xếp nhóm" (`NoGroup`); thêm công tắc "Quỹ nhận mặc định" (key `account-form-receiving-default`): khi chưa có mặc định hợp lệ hoặc Quỹ đang sửa là mặc định → bật và khoá, helper giải thích; còn lại bật/tắt được (mặc định tắt khi tạo). Bật "Lưu trữ" trên Quỹ đang mặc định: còn ứng viên → hiện dropdown bắt buộc "Quỹ nhận mặc định mới" (key `account-form-new-receiving`, validator), không còn → câu cảnh báo người khác sẽ không chuyển tiền cho bạn được; công tắc mặc định tắt và khoá khi Quỹ đang bật Lưu trữ. Nút xoá hiện cho người có quyền của gate.
  - **Xoá Quỹ riêng đang mặc định** (hộp thoại sẵn có): còn ứng viên → dropdown bắt buộc trong `status`, "Xoá" tắt tới khi chọn; không còn → câu cảnh báo như trên.
  - **S28:** `deletedAccounts` gồm Quỹ riêng của chính mình; nút khôi phục theo quyền từng dòng (chung: `manageAccountsAndCategories`, riêng: `manageOwnPrivateFunds`).
- Mọi chuỗi mới qua ARB `vi` + `en` (`@key` có mô tả, placeholder). Log, báo lỗi, analytics không chứa tên Quỹ hay số tiền.

**Never:**
- Không đổi phạm vi của Quỹ đã có (chung ⇄ riêng), không tạo Quỹ riêng loại khác Quỹ, không cho Người ghi tạo/sửa nhóm hay Tài khoản tiền chung.
- Không làm Chuyển khoản vào Quỹ riêng của người khác, bộ chọn Đích "Quỹ riêng của …", `PinIncomingPrivateTransfers`/`repin` (6.3), ghi Thu/Chi trong Quỹ riêng hay `transfer_side` mới (6.2), rà kín xuất file/báo cáo (6.4), đổi vùng (6.5), xoá vùng khi rời Hộ (6.6), đọc `accepts_private_transfers` vào `HouseholdMember` (6.3).
- Không cho màn hình tự ghép đường dẫn hay query Firestore; không lưu Số dư/tổng; không nới rule đọc vùng riêng cho Chủ hộ.
- Không sửa `.github/`; không chạy test trên `dev`/`prod`; không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Quỹ riêng đầu tiên | Người ghi, chưa có Quỹ riêng, tạo "Tiết kiệm", 500.000 | Một batch: `private/{m}/accounts/{id}` + `private/{m}` create `default_receiving_fund_id = id`; publish `accepts=true, currency=VND`; S29 hiện thẻ có badge, tổng +500.000 | — |
| Quỹ thứ hai, công tắc tắt | đã có A mặc định, tạo B `makeDefault=false` | Chỉ ghi B; mặc định vẫn A; không publish | — |
| Quỹ thứ hai, công tắc bật | đã có A, tạo B `makeDefault=true` | B + `PrivateZoneChange.update` → B cùng batch; không publish (tiền tệ như cũ) | — |
| Lưu trữ mặc định còn ứng viên | A mặc định, B sống; lưu trữ A với `newDefaultId=B` | A `hidden` + zone → B cùng batch | thiếu/sai `newDefaultId` → `InvalidDataFailure`, không ghi |
| Lưu trữ/xoá mặc định cuối cùng | chỉ A; lưu trữ hoặc xoá A | A + zone → `null`; publish `accepts=false` | — |
| Bỏ lưu trữ/khôi phục khi không có mặc định | A lưu trữ, không mặc định; bỏ lưu trữ A | A + zone → A; publish `accepts=true` | — |
| Chủ hộ nhìn Quỹ riêng người khác | Người ghi có Quỹ riêng; Chủ hộ mở S29, S24, Home | Không dòng, tổng không gồm, không lộ tên/số lượng | Rules: Chủ hộ get `private/{m}` và mọi collection con → `permission-denied` |
| Người xem / Người ghi tạm khoá | mở S29 | Không có "Tạo Quỹ"; Quỹ riêng của chính họ (nếu có) vẫn hiện, chỉ đọc | — |
| Sửa phạm vi | `SaveAccount` sửa Quỹ chung với `private=true` | Không ghi | `InvalidDataFailure` |
| Vùng người khác | `PrivateZoneChange` với `membershipId` khác | Không ghi | `PermissionDeniedFailure` |
| Document vùng trỏ Quỹ không hợp lệ | `default_receiving_fund_id` trỏ Quỹ đã xoá/lưu trữ (máy khác ghi) | `receivingFundOf == null`; S25 coi như chưa có mặc định | — |

</intent-contract>

## Code Map

- `lib/domain/accounts/account.dart` -- `Account`, `AccountVisibility.private(membershipId)` đã có; Quỹ riêng = `type: fund` + private.
- `lib/domain/accounts/account_use_cases.dart` -- `AccountDraft` (~90), `SaveAccount` (~183, đang cứng `visibility: shared` ~304), `SetAccountHidden`, `DeleteAccount`, `RestoreAccount`, `AccountUseCases` (~650); `GroupChoice`/`NewDefaultGroup`.
- `lib/domain/accounts/account_layout.dart` -- `fundLayout` (~341, bỏ qua `visibility is! SharedVisibility` ~346), `accountLayout` (đã gồm Quỹ riêng của mình), `pickableAccounts`, `defaultGroupFor`, `ungroupedSectionKey`.
- `lib/domain/accounts/account_deletion.dart` -- `deletedAccounts` (~131, chỉ shared), `restoreBlockerOf`.
- `lib/domain/ledger/ledger_writer.dart` -- sealed `LedgerChange` (61) + subtypes; `LedgerOperation.companions`.
- `lib/domain/ledger/ledger_rules.dart` -- `LedgerSnapshot` (17-108, constructor named iterables, ~150 chỗ gọi → tham số mới phải tuỳ chọn).
- `lib/domain/ledger/ledger_store.dart` -- `LedgerChannel` (17, `isPrivate` 52), `LedgerStore.applyBatches` (~266), `_onConfirmed` (~375), `_dropSettled` (~397), `_publish` (~477), `LedgerState.loaded` (~485), `_Overlay` (~493), `OptimisticLedgerWriter` (~520).
- `lib/domain/household/permissions.dart` -- `manageOwnPrivateFunds` (owner, editor) đã có; không thêm quyền mới.
- `lib/domain/household/members_repository.dart` -- chỗ thêm port `PrivateReceivingPublisher`.
- `lib/data/firestore/ledger_writer/ledger_write_plan.dart` -- `plan` (136, nhóm batch ≤ `maxBatchLookups` 20), `_validCompanions` (203-225), `_resolveChange` (234), `_resolveAccountChange` (314, zone = membershipId), `_materialize` (549), `_path` (572), `_writeAccount` (672), `baseDocumentLookups` (27).
- `lib/data/firestore/ledger_writer/ledger_fields.dart` -- `privateCollection`, `ledgerZonePath` (66), `WriteStamp.toMap` (170).
- `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart` -- commit một `WriteBatch`; `PlannedWrite.isTakenIn`.
- `lib/data/firestore/outbox/outbox_entry.dart` -- `marksOf` switch (464-470); outbox lưu `PlannedWrite` chung nên giữ được document vùng.
- `lib/data/memory/memory_outbox_server.dart` (`_membershipOf` 136), `lib/data/memory/memory_ledger_writer.dart` (`MemoryLedgerServer._allows` 191-233, `_collections` 317), `lib/data/memory/memory_ledger_source.dart` (`_deliverAll`/`_onChange`/`_inCollection` 63-87).
- `lib/data/firestore/sync/ledger_feed.dart` -- `channelCollection`/`channelPath` (28/42), `apply` (217), `_read` (327), `_forget` (443), `_publish` (553).
- `lib/data/firestore/sync/firestore_ledger_source.dart` -- `_collection` (134), `_startChannel` (144), `_reconcile` (214), `_rawDocs` (263): chỉ collection; cần nhánh document.
- `lib/data/firestore/firestore_household_settings_repository.dart` -- mẫu `set(merge)` + `server_updated_at` + `_report` (110-140) cho publisher.
- `lib/app/providers.dart` -- `ledgerScope` (830-856, có `membershipId`), `ledgerWriter` (889), `accountUseCases` (903), `membersRepository` (335).
- `firestore.rules` -- `members` self fields (302-333, đã cho phép), `match /private/{membershipId}` (880-979: `holdsZone`, `canWriteZone`, accounts 959), helpers `stampedWrite` 433, `validCreate` 447, `validChange` 495, `isDocId` 648, chú thích cost 394-410.
- `lib/presentation/accounts/account_form_screen.dart` -- S25: gate (468-477), trường scope (568-580), `_save` (229), `_delete` (282), `_leave` (218).
- `lib/presentation/accounts/funds_screen.dart` -- S29: `canManage` (110), "Tạo Quỹ" (117-148), `_card` (215), unarchive (192-205).
- `lib/presentation/accounts/account_card.dart` -- dòng loại (67-71), `Wrap` (106-120), `MergeSemantics` (166); `AccountTag` (190).
- `lib/presentation/record/record_pickers.dart` -- `PickerRow` (132-253, `subtitle` String, `semanticsLabel`), `AccountPickerSheet` (586-738), `_typeLine` (731).
- `lib/presentation/accounts/account_detail_screen.dart` -- `_AccountHeader` (449-539, dòng loại 469-503).
- `lib/presentation/accounts/deleted_accounts_screen.dart` -- gate (47-85), dòng `accountTypeLabel` (~305); `money_accounts_screen.dart` `DeletedAccountsEntry` (321).
- `lib/presentation/book/transaction_row.dart` `RowTag` (43-71) và `lib/presentation/sync/pending_sync_pill.dart` (18-66) -- mẫu pill/icon/semantics để làm badge.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- khoá Quỹ sẵn có: `fundCreate`, `fundFormScopeLabel/Shared/Helper`, `fundFormArchive(Helper)`, `emptyFundsOwnerBody/OthersBody`, `accountSectionUngrouped`, `accountTypeFund` ("Quỹ chung"); `test/l10n/arb_keys_test.dart` kiểm khớp khoá.
- Test: `test/domain/accounts/{account_use_cases_test (_RecordingWriter 27, _Env 44), account_layout_test (fundLayout "private funds are left out" ~437 — đảo lại)}.dart`; `test/data/firestore/ledger_writer/ledger_write_plan_test.dart` (nhóm "zone and alias" 374, "lookup cost" 1034); `test/data/firestore/outbox/outbox_entry_test.dart`; `test/data/firestore/sync/{ledger_feed_test, firestore_ledger_source_test (135/150 đếm `collection()`)}.dart`; `test/domain/ledger/ledger_store_test.dart`; `test/data/memory/*`; `test/contract/ledger_writer_contract.dart`; `test/presentation/accounts/{funds_screen_test (210-242 đảo lại; mẫu seed Quỹ riêng qua `server.serverWrite`), account_form_screen_test, money_accounts_screen_test, deleted_accounts_screen_test, account_detail_screen_test}.dart`; `test/presentation/home/home_body_test.dart`; `test/presentation/record/record_pickers_test.dart`; `test/support/{ledger_seed.dart (seedAccount 36), ledger_fixtures.dart, fake_members_repository.dart, shell_harness.dart (pumpShell 69)}`; goldens `goldens/{windows,linux}/…`.
- Rules test: `test/rules/ledger.test.ts` -- `seedZones` (329), `zoneOf` (359), case `'write-own-zone-document'` (651, đang `NOBODY`), describe AD-3 (666-729, chưa đọc document vùng); `test/rules/roles.ts` (`PRIVATE_FUND_MANAGERS` 108, `READERS` 93, `expectRoleAccess` 235); `test/rules/firestore.test.ts` (~1500 seed document vùng của người đã rời).
- `integration_test/app_test.dart` -- luồng `_funds` (~2899-2970, ảnh `18a/18b/18c`).

## Tasks & Acceptance

**Execution:**
- `lib/domain/accounts/private_zone.dart`, `lib/domain/accounts/private_funds.dart` -- entity `PrivateZone` + helper `ownPrivateFunds`/`receivingFundOf`/`receivingCandidates` -- nguồn duy nhất của quy tắc mặc định.
- `lib/domain/ledger/ledger_writer.dart`, `lib/domain/ledger/ledger_rules.dart`, `lib/domain/ledger/ledger_store.dart` -- `PrivateZoneChange`; `LedgerSnapshot.privateZone`; `LedgerChannel.privateZone`, `LedgerSourceState.privateZone`, overlay + `applyBatches`/`_onConfirmed`/`_dropSettled`/`_publish` -- đọc và ghi lạc quan document vùng.
- `lib/domain/household/members_repository.dart` -- port `PrivateReceivingPublisher`.
- `lib/domain/accounts/account_use_cases.dart` -- `AccountDraft.private/makeDefault/newDefaultId`, `NoGroup`, quy tắc mặc định ở `SaveAccount`/`SetAccountHidden`/`DeleteAccount`/`RestoreAccount`, publish; `AccountUseCases(writer, membershipId:, receiving:)`.
- `lib/domain/accounts/account_layout.dart`, `lib/domain/accounts/account_deletion.dart` -- `fundLayout` và `deletedAccounts` gồm Quỹ riêng của mình.
- `lib/data/firestore/ledger_writer/{ledger_write_plan.dart, ledger_fields.dart}` (+ DTO mới `private_zone_dto.dart` nếu cần), `lib/data/firestore/outbox/outbox_entry.dart` -- ghi document vùng (cost, companion, marks).
- `lib/data/firestore/sync/{ledger_feed.dart, firestore_ledger_source.dart}` -- kênh document vùng.
- `lib/data/memory/{memory_ledger_writer.dart, memory_ledger_source.dart, memory_outbox_server.dart}` -- hiểu document vùng.
- `lib/data/firestore/firestore_private_receiving_publisher.dart` (hoặc trong `firestore_members_repository.dart`) + `lib/app/providers.dart` -- publisher gắn `hid`/`uid`; `accountUseCases` nhận `membershipId` + publisher từ `ledgerScope`.
- `firestore.rules` (qua subagent `firebase:firestore-rules-author`) + `test/rules/ledger.test.ts` -- rule document vùng; thay case `'write-own-zone-document'` bằng `get-own-zone-document` (`READERS`: mỗi Thành viên active đọc document vùng của chính mình), `create-own-zone-document`/`update-own-zone-document` (`PRIVATE_FUND_MANAGERS`), `delete-own-zone-document-for-real` (`NOBODY`); `seedZones` seed document vùng; describe AD-3: Chủ hộ get/create/update document vùng của Người ghi → fail, Người ghi → succeed; người đã rời → fail; từ chối: thiếu `server_updated_at`, khoá lạ, `id != membershipId`, fund không phải string, fund không tồn tại trong vùng.
- `lib/presentation/accounts/private_fund_badge.dart`, `account_card.dart`, `account_type_labels.dart`, `account_detail_screen.dart`, `deleted_accounts_screen.dart`, `lib/presentation/record/record_pickers.dart` -- badge chủ Quỹ thay dòng loại + nhãn trình đọc màn hình.
- `lib/presentation/accounts/funds_screen.dart` -- quyền theo phạm vi, trống cho Người ghi, `DeletedAccountsEntry`.
- `lib/presentation/accounts/account_form_screen.dart` -- phạm vi, nhóm, công tắc mặc định, chọn mặc định mới khi lưu trữ/xoá, gate động.
- `lib/l10n/app_vi.arb`, `lib/l10n/app_en.arb` -- chuỗi mới (phạm vi Riêng + helper riêng tư, công tắc + helper, chọn mặc định mới + lỗi trống, cảnh báo không còn Quỹ nhận, badge "Quỹ riêng", nhãn "{fund}, Quỹ riêng, chỉ bạn thấy", trống S29 cho Người ghi).
- Test Dart -- unit cho helper, `PrivateZoneChange` ở planner (path, cost, companion, vùng người khác), feed/source/store (document thiếu vẫn `loaded`, overlay), outbox marks, memory; use case theo mọi dòng của bảng I/O (gồm publish/không publish); widget S29 (Chủ hộ thấy Quỹ riêng của mình có badge; Chủ hộ không thấy Quỹ riêng của Người ghi seed ở vùng khác, tổng không đổi; Người ghi thấy "Tạo Quỹ"; Người xem không), S25 (Chủ hộ chọn Riêng, Người ghi chỉ Riêng, công tắc khoá ở Quỹ đầu, dropdown bắt buộc khi lưu trữ mặc định), S24/Home/S11 picker có badge, S28 khôi phục Quỹ riêng; golden Windows mới/đổi: `funds_compact`, `account_form_compact` (+ biến thể Quỹ riêng), `money_accounts_compact`, `record_account_picker` nếu đổi.
- `integration_test/app_test.dart` -- trong `_funds`: Chủ hộ tạo Quỹ riêng (Riêng, tên, số dư), thấy thẻ có badge ở S29, `takeScreenshot('18d-private-fund')`; chỉ kiểm bằng `flutter analyze`.

**Acceptance Criteria:**
- Given S29 › "Tạo Quỹ", when S25 mở với loại = Quỹ, then Chủ hộ chọn được Chung hoặc Riêng còn Người ghi chỉ có Riêng; form Riêng có tên, tiền tệ, số dư ban đầu, nhóm (mặc định "Quỹ" khi nhóm đó có), công tắc "Quỹ nhận mặc định" (bật sẵn và khoá nếu là Quỹ riêng đầu tiên) và dòng giải thích quyền riêng tư.
- Given lưu Quỹ riêng, when ghi, then Quỹ nằm ở `households/{hid}/private/{membership_id}/accounts` và `default_receiving_fund_id` ở `private/{membership_id}` (cùng batch khi đổi), và `members/{uid}` có `accepts_private_transfers`/`private_receiving_currency` đúng bất biến.
- Given chủ Quỹ, when xem S29, S24, Home › Số dư, S11, then Quỹ hiện như mọi Tài khoản tiền với badge "Quỹ riêng" có khoá thay dòng loại, trình đọc màn hình nghe "<tên Quỹ>, Quỹ riêng, chỉ bạn thấy", và Số dư vào tổng nhóm và tổng của chính mình.
- Given một Thành viên khác (kể cả Chủ hộ), when xem S29, S24, Home, tổng Số dư, then không có dòng nào của Quỹ riêng đó, tổng không gồm Số dư của nó, không lộ tên/Số dư/số lượng; và test Rules chứng minh Chủ hộ đọc `private/{membership_id}` (document và collection con) của người khác bị từ chối.
- Given chủ Quỹ lưu trữ hoặc xoá Quỹ đang là mặc định, when còn Quỹ riêng khác chưa lưu trữ, then phải chọn mặc định mới trước khi xác nhận (không chọn thì không lưu/xoá được); when không còn, then mặc định thành rỗng và `accepts_private_transfers = false`.

## Spec Change Log

## Review Triage Log

### 2026-12-05 — Review pass
- verdicts: 34 findings — high 0, medium 5, low 19, false 10, maybe-false 0
- bản vá đã áp dụng (subagent triển khai, chạy lại toàn bộ Verification sau vá: qua): công bố sau `LedgerBatch.confirmed` Ok (+ test batch bị từ chối không công bố); test nguồn Firestore với document vùng thật (có dữ liệu, thiếu document) + case contract `ledger_store_contract` qua store thứ hai (`openSecondStore`); case `bootstrap_test`; e2e thêm override publisher + đọc REST `private/{m}` và `members/{uid}`; `replaceAll: true` + thay chính xác (`exact`) cho kênh vùng trong feed; S28 loại tên khỏi semantics ở dòng Quỹ riêng; tài liệu tiền tệ của publisher; `ownPrivateFunds` dùng `isPrivateFund`.
- findings:
  - `[low]` `[reject]` (Blind) Rule `validReceivingFund` chỉ `existsAfter`, không kiểm Quỹ còn sống/không lưu trữ/loại fund — chỉ chính người giữ vùng ghi được document này; app đọc qua `receivingFundOf` nên coi Quỹ không hợp lệ là "không có mặc định"; siết rule còn làm batch bị từ chối trong cuộc đua hai máy. Ít gặp, sửa không chỉ là một chỉnh trực tiếp.
  - `[medium]` `[patch]` (Blind) `publishAfter` công bố `accepts_private_transfers` khi ghi cục bộ Ok, trước khi máy chủ nhận batch; batch bị từ chối để lại `members/{uid}` sai — sửa: chỉ công bố khi mọi `LedgerBatch.confirmed` trả Ok (không chờ, không treo offline).
  - `[low]` `[reject]` (Blind) Không có gì đối soát lại bất biến/cờ công bố khi hai máy của cùng người sửa Quỹ riêng chồng nhau — cần hai máy cùng một Thành viên ghi offline xen kẽ; lần sửa Quỹ riêng sau tự sửa lại; cần cơ chế đối soát mới (6.3 vẫn phải xử lý vùng chưa có mặc định khi ghim).
  - `[low]` `[reject]` (Blind) Tạo document vùng bị từ chối (đã có trên máy chủ) kéo theo Quỹ mới trong cùng batch — chỉ xảy ra khi máy offline với cache cũ tạo Quỹ riêng đầu tiên trong lúc máy khác đã tạo; spec đã chấp nhận xung đột này (Design Notes), thay đổi hiện trong màn thay đổi bị từ chối; tách batch là đổi thiết kế.
  - `[low]` `[reject]` (Blind) `MemoryLedgerServer` không kiểm khoá và `existsAfter` khi tạo document vùng — chỉ ảnh hưởng độ trung thực của test double; rule thật được `ledger.test.ts` phủ; thêm guard là thêm độ phức tạp.
  - `[low]` `[patch]` (Blind) S28 đọc tên Quỹ hai lần cho trình đọc màn hình (tên + nhãn badge đã chứa tên); S26 thì tên nằm ở tiêu đề trang, phần header đọc một lần — sửa: loại `Text` tên khỏi semantics ở dòng Quỹ riêng của S28, kèm assert trong test S28.
  - `[low]` `[reject]` (Blind) S24/S26 vẫn đòi `manageAccountsAndCategories` nên Người ghi không sửa Quỹ riêng từ đó — S29 là nơi quản lý Quỹ (UX-DR377: tạo/lưu trữ qua S25 từ S29, bỏ lưu trữ ở S29) và đã cho Người ghi sửa/bỏ lưu trữ; điều chỉnh số dư Quỹ riêng thuộc 6.2; thêm nhánh quyền ở hai màn là thêm độ phức tạp.
  - `[medium]` `[patch]` (Blind) Không test nào cho thấy đọc document vùng thật từ Firestore (chỉ fake lỗi/im lặng) — gộp với Verification gap #2; sửa: test source với fake document (có dữ liệu + thiếu document) và case contract `ledger_store_contract`.
  - `[low]` `[patch]` (Blind) E2E bước 5 không kiểm máy chủ (`private/{m}`, `members/{uid}`) — sửa: thêm override publisher như bootstrap và đọc REST hai document sau tạo/xoá (chỉ `flutter analyze`).
  - `[low]` `[patch]` (Blind) `private_receiving_currency` không xoá được và cũ đi sau `accepts: false` — sửa: ghi rõ ở port rằng tiền tệ chỉ có nghĩa khi `accepts` là true.
  - `[low]` `[patch]` (Blind) `ownPrivateFunds` không kiểm loại fund như tài liệu nói — sửa: dùng `isPrivateFund`.
  - `[low]` `[reject]` (Blind) Hộp thoại xoá tính danh sách ứng viên một lần — cần máy khác đổi Quỹ đúng lúc hộp thoại mở; use case vẫn từ chối (`InvalidDataFailure`, snackbar), không ghi sai; làm mới cần thêm luồng.
  - `[false]` `[reject]` (Blind) Nhánh chết trong `LedgerStore._onConfirmed` — nhánh không bao giờ chạy và hành vi đúng; không có tác hại cụ thể.
  - `[low]` `[reject]` (Edge) Document vùng có trên máy chủ nhưng thiếu cục bộ → kế hoạch `create` bị từ chối cùng Quỹ — cùng gốc với dòng "tạo document vùng bị từ chối" ở trên; S29 chỉ cho "Tạo Quỹ" sau khi sổ `loaded`, và listener document lấy từ máy chủ khi online, nên chỉ còn trường hợp offline với cache cũ.
  - `[low]` `[reject]` (Edge) Cập nhật vùng cũ hơn bản máy khác bị từ chối kéo theo lưu trữ/xoá — cùng luật "edited_at sau thắng" mọi document sổ đang dùng; chỉ khi hai máy của cùng người đổi mặc định chồng nhau.
  - `[low]` `[reject]` (Edge) Rule không kiểm Quỹ đã xoá/lưu trữ/loại — trùng dòng đầu của Blind; cùng lý do.
  - `[low]` `[reject]` (Edge) Memory server dễ dãi hơn rule — trùng dòng Blind tương ứng; cùng lý do.
  - `[medium]` `[patch]` (Edge) Công bố khi ghi cục bộ Ok rồi máy chủ từ chối — cùng gốc với dòng `publishAfter` của Blind; cùng bản vá.
  - `[low]` `[reject]` (Edge) Lần công bố trước bị từ chối/bỏ qua thì không ai thử lại — cùng gốc "không đối soát" ở trên; publisher chỉ `null` trong test; cùng lý do.
  - `[low]` `[patch]` (Edge) Document vùng bị xoá cứng trên máy chủ thì feed vẫn giữ (snapshot rỗng không có `replaceAll`) — sửa: `_startZoneDocument` truyền `replaceAll: true` và phủ trong test source.
  - `[false]` `[reject]` (Edge) Chủ hộ xoá nhóm chung đang chứa Quỹ riêng của Người ghi — `groupKeyOf` đưa Quỹ có nhóm đã xoá về "Chưa xếp nhóm", đúng như Design Notes; không có trạng thái hỏng.
  - `[false]` `[reject]` (Edge) `NoGroup` với Tài khoản tiền chung — Tài khoản tiền chung không nhóm là trạng thái app đã hỗ trợ (`ungroupedSectionKey`), giao diện không gửi lựa chọn này cho tài khoản chung.
  - `[low]` `[reject]` (Edge) Xoá Quỹ dùng được cuối cùng khi mặc định đã "cũ" thì không có cảnh báo — chỉ khi vùng đã ở trạng thái lệch do đua hai máy; cảnh báo chỉ là thông tin; sửa cần thêm nhánh điều kiện.
  - `[low]` `[reject]` (Edge, claim) `_planDefault` không chọn mặc định mới khi mặc định cũ đã không hợp lệ và Quỹ đổi không dùng được — trạng thái đầu vào đã lệch (đua hai máy); lần lưu bất kỳ Quỹ riêng dùng được sau đó (công tắc khoá bật) tự sửa; thêm nhánh tự chọn là thêm độ phức tạp.
  - `[low]` `[reject]` (Edge, claim) `members/{uid}` có thể lệch vì không đối soát — cùng gốc "không đối soát"; phần "batch bị từ chối" được vá bằng công bố sau xác nhận.
  - `[medium]` `[patch]` (Verification gap) Dây nối `privateReceivingPublisherProvider` trong `bootstrap` không có test; xoá nó không test nào hỏng — sửa: case trong `test/app/bootstrap_test.dart` (có scope → `FirestorePrivateReceivingPublisher` đúng hid/uid/reporter; không scope → null).
  - `[medium]` `[patch]` (Verification gap) Không có kiểm chứng đọc document vùng đã lưu từ Firestore/Emulator — cùng gốc với dòng "không test đọc thật" của Blind; cùng bản vá (test source + case contract).
  - `[false]` `[reject]` (Intent) Tiền tệ chỉ đọc thay vì chọn được — mọi Tài khoản tiền P1 dùng tiền tệ chính chỉ đọc; chọn tiền tệ đến ở Epic 7; AC chỉ nói form "có" tiền tệ.
  - `[false]` `[reject]` (Intent) Người ghi không có nhóm "Quỹ" khi nhóm đó chưa có — Rules chỉ cho Chủ hộ tạo nhóm; khi nhóm "Quỹ" có thì Người ghi vẫn mặc định vào đó; không có cách đọc nào khác thực hiện được.
  - `[false]` `[reject]` (Intent) Tổng nhóm (R2b) không được assert — `accountLayout` cộng Quỹ riêng vào tổng nhóm như mọi Tài khoản tiền (không có nhánh theo phạm vi), phép cộng tổng nhóm đã có test từ Story 3.4.
  - `[false]` `[reject]` (Intent) `accepts_private_transfers` lộ siêu dữ liệu — AD-23 bắt buộc trường này cho 6.3; nó chỉ cho biết có/không có Quỹ nhận, không lộ tên, Số dư hay số lượng Quỹ như AC cấm.
  - `[false]` `[reject]` (Intent) Đọc theo chữ "Quỹ đang là mặc định không lưu trữ được" (cấm lưu trữ hẳn) — chính AC mô tả lưu trữ Quỹ mặc định kèm chọn mặc định mới, và UX-DR328 cho "không còn" áp dụng cả lưu trữ lẫn xoá; diff khớp.
  - `[false]` `[reject]` (Intent) "Biến khỏi bộ chọn Đích" không có kiểm chứng hiển thị — bộ chọn Đích chưa tồn tại tới 6.3 (epic đặt 6.3 sau 6.1); 6.1 tạo đúng tín hiệu `accepts_private_transfers=false` mà bộ chọn đó dùng.
  - `[false]` `[reject]` (Intent) Test "người khác không thấy" chỉ chạy trên memory backend — nguồn Firestore chỉ nghe đường dẫn theo `scope.membershipId` của chính mình, và Rules test chứng minh Chủ hộ bị từ chối ở document vùng và mọi collection con.

### 2026-12-05 — Review pass (follow-up)
- verdicts: 35 findings — high 0, medium 5, low 24, false 6, maybe-false 0
- bản vá do phiên này áp dụng (subagent triển khai của lượt trước không tiếp tục được): công bố ngay sau ghi cục bộ và công bố lại trạng thái cũ khi batch bị từ chối; `_planDefault` tính `after` trên snapshot sau thay đổi; số đếm "Tài khoản tiền đã xoá (N)" ở S29 = số dòng S28 liệt kê; nhãn badge S26 không lặp tên (`privateFundHeaderLabel` mới); 2 test widget S29 còn thiếu.
- findings:
  - `[low]` `[patch]` (Blind) Bỏ lưu trữ/khôi phục Quỹ mà document vùng vẫn trỏ tới không công bố `accepts_private_transfers` — đã xác minh: nhánh `else` của `_planDefault` trả `after = before = null`; sửa: `after = receivingFundOf(afterFunds)` + test "restoring the fund the zone document still names".
  - `[medium]` `[patch]` (Blind) Không gì đối soát `members/{uid}` với vùng (app bị tắt trước khi máy chủ xác nhận, ghi members bị từ chối, thứ tự hai máy, dữ liệu cũ) — phần thật do lượt trước gây ra: `publishAfter` chờ `LedgerBatch.confirmed` (future trong bộ nhớ) nên tắt app khi offline làm mất lần công bố dù outbox phát lại batch; sửa: công bố ngay sau ghi cục bộ (ghi `set` nằm trong hàng đợi offline của Firestore như sổ), công bố lại trạng thái trước khi batch bị từ chối. Phần còn lại giữ như dòng "không đối soát" đã bác ở lượt trước.
  - `[low]` `[reject]` carried (Blind) Hai máy cùng tạo document vùng, batch sau bị từ chối kèm Quỹ — trùng dòng lượt trước, code không đổi.
  - `[low]` `[reject]` carried (Blind) Rule chỉ `existsAfter`, không kiểm Quỹ còn sống/không lưu trữ/loại fund — trùng dòng lượt trước.
  - `[low]` `[reject]` (Blind) Listener document vùng bị `permission-denied` khi app chạy trước rules mới → `loaded` treo — mọi kênh mới (Epic 3) cùng mẫu này; chỉ xảy ra trong vài phút giữa CD web `dev` và `deploy-firebase-dev`, còn `prod` do Vuong deploy rules cùng bản phát hành; sửa là thêm nhánh xử lý lỗi riêng.
  - `[low]` `[reject]` carried (Blind) `MemoryLedgerServer` không mô phỏng khoá/`existsAfter` — trùng dòng lượt trước.
  - `[low]` `[reject]` carried (Blind) Người ghi không quản Quỹ riêng từ S24 — trùng dòng lượt trước (S29 là nơi quản lý Quỹ).
  - `[low]` `[patch]` (Blind) Số đếm "Tài khoản tiền đã xoá (N)" ở S29 chỉ đếm Quỹ riêng nhưng S28 liệt kê mọi Tài khoản tiền đã xoá — sửa: hiện mục khi có Quỹ riêng đã xoá, N = số dòng S28 liệt kê; test S29 cập nhật (N = 2).
  - `[false]` `[reject]` carried (Blind) Nhánh chết trong `LedgerStore` — trùng dòng lượt trước.
  - `[low]` `[patch]` (Blind) S26: tiêu đề trang đã đọc tên Quỹ, badge ở header đọc lại "<tên>, Quỹ riêng, chỉ bạn thấy" — sửa: header dùng chuỗi mới `privateFundHeaderLabel` ("Quỹ riêng, chỉ bạn thấy"), assert trong `account_detail_screen_test`.
  - `[low]` `[reject]` carried (Blind) Hộp thoại xoá tính ứng viên một lần — trùng dòng lượt trước.
  - `[low]` `[reject]` (Blind) E2E chỉ phủ luồng Chủ hộ (không phủ Người ghi, lưu trữ/xoá Quỹ mặc định có chọn mặc định mới) — các luồng này có test widget; bước QA epic (`bmad-qa-generate-e2e-tests`) sinh e2e cho cả epic; không phải lỗi người dùng gặp.
  - `[false]` `[reject]` (Blind) Không có test rules cho ghi `accepts_private_transfers`/`private_receiving_currency` — rule các trường này có từ trước story (baseline) và `test/rules/firestore.test.ts` đã phủ; test publisher đã phủ báo lỗi khi bị từ chối.
  - `[low]` `[reject]` carried (Edge) Document vùng có trên máy chủ nhưng thiếu cục bộ → `create` bị từ chối — trùng dòng lượt trước.
  - `[low]` `[patch]` (Edge) Vùng trỏ Quỹ X đã ẩn/xoá; bỏ ẩn/khôi phục X không công bố lại — cùng gốc với dòng đầu của Blind; cùng bản vá.
  - `[low]` `[reject]` carried (Edge) Mặc định cũ không hợp lệ và Quỹ đổi không dùng được thì không chọn mặc định mới — trùng dòng lượt trước.
  - `[medium]` `[patch]` (Edge) App bị tắt trước khi `batch.confirmed` xong → không bao giờ công bố — cùng gốc với dòng "không đối soát" của Blind; cùng bản vá.
  - `[low]` `[reject]` carried (Edge) Ghi publisher bị từ chối chỉ được báo, không thử lại — trùng dòng lượt trước.
  - `[false]` `[reject]` carried (Edge) Chủ hộ xoá nhóm chung chứa Quỹ riêng của Người ghi — trùng dòng lượt trước.
  - `[low]` `[reject]` (Edge) Listener vùng bị từ chối → treo — trùng dòng tương ứng của Blind ở trên; cùng lý do.
  - `[false]` `[reject]` carried (Edge) `NoGroup` với tài khoản chung — trùng dòng lượt trước.
  - `[low]` `[reject]` carried (Edge) Memory server không kiểm `existsAfter` — trùng dòng lượt trước.
  - `[low]` `[reject]` (Edge) Sửa Quỹ riêng chưa có nhóm: chọn một nhóm rồi thì "Chưa xếp nhóm" biến khỏi dropdown — đã xác minh (`groupChoices` chỉ giữ `noGroupValue` khi đang chọn nó); chỉ khi đổi ý trong cùng lần mở form, đóng mở lại là có; sửa cần thêm trạng thái "nhóm ban đầu".
  - `[medium]` `[patch]` (Edge, claim) `members/{uid}` có thể trái với Quỹ nhận mặc định thật — cùng gốc với dòng "không đối soát"; phần tắt app được vá, phần còn lại như dòng carried.
  - `[low]` `[reject]` carried (Edge, claim) Bất biến "đúng một mặc định" vỡ sau sửa đồng thời — trùng dòng lượt trước.
  - `[low]` `[patch]` (Verification gap) Trạng thái trống S29 kèm mục đã xoá không có test — sửa: test "no live fund, a deleted private fund" (Người ghi: EmptyState, mục N = 1, mở S28).
  - `[low]` `[patch]` (Verification gap) Nhãn trình đọc màn hình "Không tính vào tổng" của thẻ Quỹ riêng không có test — sửa: test "a private fund out of the total" assert nhãn gồm cả hai phần.
  - `[low]` `[reject]` carried (Verification gap, other) Máy thứ hai tạo Quỹ riêng đầu tiên bị từ chối cùng document vùng — trùng dòng lượt trước.
  - `[medium]` `[patch]` (Verification gap, other) Công bố phụ thuộc future trong bộ nhớ — cùng gốc với dòng "không đối soát"; cùng bản vá.
  - `[medium]` `[patch]` (Intent) Công bố chờ máy chủ xác nhận, trái với "không chờ máy chủ" của intent — cùng gốc; bản vá đưa về cách đọc của intent (công bố ngay sau ghi Ok) và giữ an toàn khi batch bị từ chối bằng công bố lại trạng thái cũ; test "publishes before the server answers, and publishes the previous state back".
  - `[low]` `[defer]` (Intent) Quỹ riêng trong bộ chọn S11/Mẫu làm luồng ghi của 6.2 chạm tới được; lưu Mẫu với Quỹ riêng ra `InvalidDataFailure` — intent loại ghi trong Quỹ riêng ra khỏi 6.1 (6.2, cùng PR epic); ghi vào `deferred`.
  - `[false]` `[reject]` carried (Intent) Riêng tư dựa vào phạm vi dữ liệu, không lọc ở màn hình — trùng dòng lượt trước ("người khác không thấy" chỉ chạy memory).
  - `[false]` `[reject]` (Intent) Số đếm đã xoá ở S24 của Chủ hộ nay gồm Quỹ riêng đã xoá của mình — S28 mà mục đó mở liệt kê đúng các dòng đó, nên số khớp; không có hại.
  - `[low]` `[patch]` (Intent) S26 đọc tên Quỹ hai lần — cùng gốc với dòng S26 của Blind; cùng bản vá.
  - `[low]` `[reject]` carried (Intent) Bất biến chỉ sửa ở lần ghi sau — trùng dòng lượt trước.

## Design Notes

- **Vì sao document vùng đi qua `LedgerWriter` và `LedgerStore`:** spine (AD-3, AD-4, AD-20) đặt `default_receiving_fund_id` trong vùng riêng, và chỉ `LedgerWriter` chọn vùng; companion cùng batch giữ bất biến "Quỹ mặc định tồn tại" kể cả offline, và overlay lạc quan làm S25 đúng ngay. 6.3 (`PinIncomingPrivateTransfers`) cũng cần đọc nó sau snapshot máy chủ của cả hai listener, đúng thứ `LedgerStore` đã theo dõi.
- **Vì sao `members/{uid}` đi riêng:** rule self-fields cấm trường giao thức, nên không cùng batch với sổ. Lệch tạm thời (offline) chỉ làm 6.3 thấy/không thấy một đích muộn hơn; 6.3 vẫn phải xử lý trường hợp vùng chưa có mặc định khi ghim.
- **Công tắc mặc định kiểu "radio":** không tắt được ở Quỹ đang mặc định; đổi bằng cách bật ở Quỹ khác (UX-DR326 "bật ở Quỹ này tắt ở Quỹ kia", "Quỹ riêng đầu tiên tự là mặc định").
- **Nhóm của Quỹ riêng là nhóm sổ chung:** vùng riêng không có `account_groups` (AD-3); Người ghi không ghi được nhóm (Rules: Chủ hộ), nên khi chưa có nhóm "Quỹ" thì Quỹ của Người ghi vào "Chưa xếp nhóm". Nhóm bị Chủ hộ xoá sau đó → Quỹ rơi về "Chưa xếp nhóm" như mọi Tài khoản tiền.
- **Create vs update document vùng:** chọn theo `snapshot.privateZone`. Hai máy cùng tạo lần đầu khi offline → máy sau bị Rules từ chối như mọi xung đột create, hiện trong luồng thay đổi bị từ chối sẵn có.

## Verification

**Commands:**
- `dart run build_runner build` -- expected: sinh lại `*.freezed.dart`/`*.g.dart` không lỗi
- `dart format --output=none --set-exit-if-changed <các file .dart đã đổi>` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test test/domain/accounts test/domain/ledger test/data/firestore/ledger_writer test/data/firestore/outbox test/data/firestore/sync test/data/memory test/presentation/accounts test/presentation/home/home_body_test.dart test/presentation/record/record_pickers_test.dart test/l10n` + mọi file test khác đã đổi -- expected: qua
- trong `test/rules/`: `npx tsc --noEmit` rồi `node --test --test-concurrency=1 ledger.test.ts firestore.test.ts` (Emulator đang chạy) -- expected: qua
- `flutter test --update-goldens <file test có golden đã đổi>` -- chỉ golden Windows
- `flutter test` (full), `npm --prefix functions test`, `npm --prefix test/rules test` -- deferred: script batch chạy ngay sau phiên
- `flutter test integration_test --flavor dev` (Android) -- deferred to epic QA (batch mode: chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

**Tóm tắt:** Thành viên được ghi tạo Quỹ riêng từ S29 › "Tạo Quỹ" (Chủ hộ chọn Chung/Riêng, Người ghi chỉ Riêng). Quỹ nằm ở `private/{m}/accounts`; `default_receiving_fund_id` ở document `private/{m}` được ghi qua `PrivateZoneChange` (companion cùng batch) và đọc vào `LedgerSnapshot.privateZone` qua kênh document mới của `LedgerStore`. Use case giữ bất biến Quỹ nhận mặc định (tạo/lưu trữ/xoá/khôi phục, bắt chọn mặc định mới khi còn ứng viên) và công bố `accepts_private_transfers`/`private_receiving_currency` lên `members/{uid}` sau khi máy chủ xác nhận. Chủ Quỹ thấy Quỹ với `private-fund-badge` ở S29, S24, Home › Số dư, S11, S26, S28; người khác (kể cả Chủ hộ) không nhận được dữ liệu, Rules mới cho document vùng có test từ chối Chủ hộ.

**File đã đổi:**
- `firestore.rules` — rule document vùng `private/{membershipId}` (get, create, update; fund `null` hoặc `existsAfter` trong vùng); chú thích cost.
- `lib/domain/accounts/private_zone.dart`, `private_funds.dart` — entity `PrivateZone`; `isPrivateFund`, `ownPrivateFunds`, `receivingFundOf`, `receivingCandidates`.
- `lib/domain/accounts/account_use_cases.dart` — `AccountDraft.private/makeDefault/newDefaultId`, `NoGroup`, `_planDefault`, công bố sau xác nhận; `AccountUseCases(writer, membershipId:, receiving:)`.
- `lib/domain/accounts/account_layout.dart`, `account_deletion.dart` — `fundLayout`, `deletedAccounts` gồm Quỹ riêng của mình.
- `lib/domain/ledger/{ledger_writer,ledger_rules,ledger_store}.dart` — `PrivateZoneChange`, `LedgerSnapshot.privateZone`, `LedgerChannel.privateZone`, overlay lạc quan.
- `lib/domain/household/members_repository.dart` — port `PrivateReceivingPublisher`.
- `lib/data/firestore/ledger_writer/{ledger_write_plan,private_zone_dto}.dart`, `outbox/outbox_entry.dart` — ghi document vùng (cost, companion, marks).
- `lib/data/firestore/sync/{firestore_ledger_source,ledger_feed}.dart` — listener một document, thay chính xác.
- `lib/data/memory/*` — memory server/source/outbox hiểu document vùng.
- `lib/data/firestore/firestore_private_receiving_publisher.dart`, `lib/app/{providers,bootstrap}.dart` — publisher gắn scope.
- `lib/presentation/accounts/{private_fund_badge,account_card,account_detail_screen,account_form_screen,deleted_accounts_screen,funds_screen,money_accounts_screen}.dart`, `lib/presentation/record/record_pickers.dart` — badge, S25 phạm vi/công tắc/chọn mặc định mới, S29 quyền theo phạm vi, S28 khôi phục Quỹ riêng.
- `lib/l10n/app_{vi,en}.arb` — 14 chuỗi mới.
- Test: domain, data (planner, outbox, feed, source, memory, publisher), contract (writer, store + runner Emulator), presentation (S29, S25, S26, S28, Home, picker), `bootstrap_test`, rules (`ledger.test.ts`, `firestore.test.ts`); golden Windows `funds_compact` (đổi), `account_form_private_compact` (mới); `integration_test/app_test.dart` bước 5 của `_funds` (ảnh `18d-private-fund`).

**Review:** 34 phát hiện — 10 dòng vá thuộc 8 nhóm (3 nhóm medium, 5 nhóm low; xem triage log), 0 hoãn, 24 bác bỏ (14 low, lý do ghi từng dòng; 10 false). Các dòng bác bỏ đáng chú ý: cuộc đua hai máy của cùng một Thành viên (tạo vùng lần đầu offline, đổi mặc định chồng nhau, không đối soát `members/{uid}`) — hiếm, hiện trong màn thay đổi bị từ chối, sửa cần đổi thiết kế; Rules không kiểm Quỹ mặc định còn sống/không lưu trữ — chỉ người giữ vùng ghi được, app đã coi Quỹ không hợp lệ là "không có mặc định".

**Đề xuất review tiếp:** `true` — đã vá 3 nhóm medium. Rủi ro chưa kiểm chứng cụ thể: đường đọc document vùng thật (listener `doc().snapshots` + thay `exact` trong feed) mới chỉ được chứng minh bằng fake trong unit test; case contract trên Emulator (`integration_test/ledger_store_contract_test.dart`) và bước 5 e2e (đọc REST `private/{m}`, `members/{uid}`) chỉ được `flutter analyze`, chưa chạy.

**Kiểm chứng:**
- `dart run build_runner build` — ok; `dart format --set-exit-if-changed` (file đã đổi) — 0 đổi; `flutter analyze` — No issues found; `dart run tool/check_imports.dart` — OK.
- `flutter test test/domain/accounts test/domain/ledger test/domain/household test/data test/presentation/accounts test/presentation/home/home_body_test.dart test/presentation/record/record_pickers_test.dart test/l10n test/app/bootstrap_test.dart` — 1108 test qua (sau vá).
- trong `test/rules/`: `npx tsc --noEmit` + `node --test --test-concurrency=1 ledger.test.ts firestore.test.ts` — 339/339 qua (Emulator đang chạy).
- Matrix audit: mọi dòng của bảng I/O có test đã chạy và qua (`account_use_cases_test` nhóm "private funds (Story 6.1)", `funds_screen_test`, `home_body_test`, `ledger_write_plan_test`, `ledger.test.ts`).
- Golden: chỉ cập nhật Windows.
- Deferred: full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script batch chạy sau phiên); `flutter test integration_test --flavor dev` — deferred to epic QA.

**Rủi ro còn lại:**
- Golden Linux `funds_compact.png` đã cũ và `account_form_private_compact.png` chưa có — bước QA epic phải sinh lại, nếu không job golden Linux sẽ fail.
- Cờ `accepts_private_transfers` có thể lệch với vùng trong cuộc đua hai máy của cùng người (không có đối soát); 6.3 vẫn phải xử lý vùng chưa có mặc định khi ghim.
- Subagent `firebase:firestore-rules-author` không khởi chạy được trong môi trường này; rule do subagent triển khai viết theo spec và được `ledger.test.ts` phủ.

### Lượt review tiếp theo (2026-12-05)

**Tóm tắt:** Review lại toàn bộ diff từ `f06c07d5ae828b0c0f68cad9eeeb01cdb6538a87` bằng 4 lớp (Blind, Edge, Verification gap, Intent). 35 phát hiện; 12 dòng vá thuộc 6 nhóm (1 nhóm medium, 5 nhóm low), 1 hoãn, 22 bác (16 low, 6 false; 16 dòng carried từ lượt trước).

**File đổi trong lượt này:**
- `lib/domain/accounts/account_use_cases.dart` — `publishAfter` công bố ngay sau ghi cục bộ, công bố lại trạng thái cũ khi batch bị từ chối; `_planDefault` tính `after` trên snapshot sau thay đổi.
- `lib/presentation/accounts/funds_screen.dart` — N của "Tài khoản tiền đã xoá (N)" = số dòng S28.
- `lib/presentation/accounts/account_detail_screen.dart`, `lib/l10n/app_{vi,en}.arb` — nhãn badge S26 `privateFundHeaderLabel` (không lặp tên).
- `test/domain/accounts/account_use_cases_test.dart`, `test/presentation/accounts/{funds_screen_test,account_detail_screen_test}.dart` — test mới/cập nhật cho các bản vá và 2 khoảng trống kiểm chứng.

**Review:** vá: công bố đúng intent (medium); công bố khi khôi phục Quỹ vùng còn trỏ (low); số đếm S29 (low); nhãn S26 (low); 2 test S29 (low). Hoãn: Quỹ riêng trong bộ chọn S11/Mẫu (6.2). Bác: xem từng dòng ở triage log (cuộc đua hai máy, rule `existsAfter`, memory server, S24 cho Người ghi, hộp thoại xoá — carried; listener treo khi rules chưa deploy, e2e Người ghi, "Chưa xếp nhóm" khi đổi ý — low, hiếm, sửa thêm độ phức tạp).

**Đề xuất review tiếp:** `false` — lượt tiếp theo không vá dòng high nào (đã vá theo verdict nhóm: medium 1, low 5).

**Kiểm chứng:**
- `dart format --set-exit-if-changed` (6 file Dart đã đổi) — 0 đổi; `flutter analyze` — No issues found; `dart run tool/check_imports.dart` — OK; `flutter pub get` sinh lại l10n.
- `flutter test test/domain/accounts test/domain/ledger test/domain/household test/data test/presentation/accounts test/presentation/home/home_body_test.dart test/presentation/record/record_pickers_test.dart test/l10n test/app/bootstrap_test.dart` — 1111 test qua.
- Golden Windows `funds_compact` vẫn khớp (không cần cập nhật). Không đổi Rules/Functions nên không chạy lại test rules.
- Deferred: full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script batch chạy sau phiên); `flutter test integration_test --flavor dev` — deferred to epic QA.

**Rủi ro còn lại:**
- Nếu app bị tắt rồi batch bị từ chối ở lần khởi động sau, `members/{uid}` giữ giá trị đã công bố (không có đối soát); 6.3 vẫn phải xử lý vùng chưa có mặc định khi ghim.
- Golden Linux `funds_compact.png`/`account_form_private_compact.png` vẫn cần bước QA epic sinh lại.
