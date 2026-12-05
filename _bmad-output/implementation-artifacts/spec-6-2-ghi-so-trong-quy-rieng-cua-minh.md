---
title: 'Story 6.2: Ghi sổ trong Quỹ riêng của mình'
type: 'feature'
created: '2026-12-05'
baseline_revision: 'a4b729dc1381d26c60396538bb9f3e5b1e6ebdce'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-6-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Story 6.1 cho tạo Quỹ riêng, và `LedgerWriter` (Epic 3) đã biết đặt Thu/Chi/Chuyển khoản có Quỹ riêng của người ghi vào đúng vùng (vùng riêng, hoặc sổ chung với `pf:` + `transfer_side` cùng batch). Nhưng các luồng quanh đó chưa xong. Sửa một Giao dịch sang/khỏi Quỹ riêng ở S11 ra lỗi "Dữ liệu chưa hợp lệ". Mẫu dùng Quỹ riêng không lưu được (deferred của 6.1). Người ghi không điều chỉnh được số dư Quỹ riêng của mình ở S26. Chưa có test nào chứng minh đủ AC của story (FR-13, FR-16, FR-8/D-1, AD-3, AD-4, UX-DR337).

**Approach:**
- Giữ nguyên lớp ghi Giao dịch. Thêm một quy tắc domain "sửa không đổi vùng": S11 dùng nó để lọc bộ chọn và khoá ⇄, use case dùng nó để từ chối. Đổi vùng để 6.5 làm, đổi Quỹ sau `pf:` để 6.3 (`repin`).
- Mẫu có Quỹ riêng của người ghi nằm ở `private/{m}/templates`: thêm kênh đọc, chỗ đặt khi ghi, Rules và test. Sửa một Mẫu làm đổi vùng thì xoá mềm Mẫu cũ và tạo Mẫu mới (ID mới) ở vùng kia, trong cùng một lần ghi.
- S26 và S27 (Điều chỉnh số dư) của Quỹ riêng dùng quyền `manageOwnPrivateFunds`. Người ghi điều chỉnh mà không tạo danh mục hệ thống (Rules chỉ cho Chủ hộ ghi `categories`). Nhãn của khoản điều chỉnh khi thiếu danh mục rơi về "Điều chỉnh số dư".
- Thêm test cho mọi AC: domain, data, Rules, widget và e2e.

## Boundaries & Constraints

**Always:**
- **Quy tắc vùng (domain, thuần Dart; file mới `lib/domain/transactions/transaction_zone.dart`):**
  - `isOwnPrivate(snapshot, id)`: Tài khoản tiền `id` có `PrivateVisibility`. Snapshot chỉ chứa Quỹ riêng của người đăng nhập, nên đây là Quỹ riêng của chính mình.
  - `keepsZone(snapshot, before, {required String accountId, String? toAccountId})` trả về `true` khi sửa Giao dịch `before` thành các Tài khoản tiền đã cho mà vẫn giữ chỗ đặt, đúng nghĩa `_Placement.keepsZoneOf` của planner:
    - Thu/Chi: `isOwnPrivate(before.account) == isOwnPrivate(accountId)`.
    - Chuyển khoản mà cả hai phía `before` là Quỹ riêng của mình: hai phía sau vẫn là Quỹ riêng của mình.
    - Chuyển khoản không phía nào là Quỹ riêng của mình: sau sửa cũng không phía nào là Quỹ riêng của mình.
    - Chuyển khoản đúng một phía là Quỹ riêng của mình: phía đó giữ nguyên **cùng ID**, phía kia không là Quỹ riêng của mình.
    - Phía `PrivateFundOf(...)` của `before` phải giữ nguyên. Phía này thuộc 6.3, và form hiện để trống phía này.
- **Use case:**
  - `UpdateTransaction` (`transaction_use_cases.dart`) và `UpdateTransfer` (`transfer_use_cases.dart`) trả `InvalidDataFailure` khi `!keepsZone`, và không ghi gì.
  - `RecordTransaction`, `RecordTransfer` và Phí giữ nguyên: Quỹ riêng của mình đã chọn được, và planner đặt Phí theo Nguồn.
- **S11 (`record_form_screen.dart`) khi sửa:**
  - `showAccountPicker`/`AccountPickerSheet` (`record_pickers.dart`) nhận thêm tham số tuỳ chọn `bool Function(Account)? offers`. Tài khoản tiền không được `offers` bị bỏ khỏi danh sách, nhóm nào trống thì bỏ cả nhóm.
  - Ở chế độ sửa, `_pickAccount` và `_pickToAccount` truyền `offers` = "chọn tài khoản này cho phía đó, phía kia giữ giá trị hiện tại, thì `keepsZone`".
  - Nút ⇄ (`RecordSwapButton`) tắt khi đổi chiều làm `!keepsZone`. Lúc đó tooltip và nhãn trình đọc màn hình là chuỗi ARB mới `recordSwapKeepsZone`.
  - Chế độ tạo mới không đổi gì.
- **Mẫu có Quỹ riêng:**
  - Chỗ đặt theo nội dung: Mẫu nằm ở vùng riêng `private/{membershipId}/templates/{id}` khi ít nhất một trong `accountId`, `toAccountId` là Quỹ riêng của người ghi. Ngược lại nằm ở sổ chung như cũ.
  - Ở vùng riêng, trường tài khoản giữ ID thật, không bao giờ là `pf:`.
  - Tài khoản tiền của người khác (`PrivateVisibility` khác `membershipId`) trả `PermissionDeniedFailure`.
  - **Planner** (`_resolveTemplateChange`, `_writeTemplate` của `ledger_write_plan.dart`):
    - Bỏ việc từ chối tài khoản không phải sổ chung. Đặt `zone` như trên cho create, update và delete (delete tính từ Mẫu đang lưu).
    - Update mà vùng của `before` khác vùng của `after` thì trả `InvalidDataFailure`.
    - `_writeTemplate` ghi theo `placement.zone`.
    - Cost ở vùng riêng: `baseDocumentLookups` cộng **2** cho mỗi ID tài khoản trên create/update (rule thử `existsAfter` ở vùng rồi ở sổ chung).
  - **`SaveTemplate`** (`template_use_cases.dart`):
    - `_templateAccount` nhận Tài khoản tiền sổ chung **hoặc** Quỹ riêng của mình, vẫn theo quy tắc pickable/kept/không xoá.
    - Sửa mà vùng đổi thì gọi một lần `write` với `[LedgerOperation(TemplateChange.delete(before)), LedgerOperation(TemplateChange.create(mới))]`. Mẫu mới có ID mới (`newId`), giữ `sortOrder` của `before`, nội dung là bản đã sửa.
    - Sửa không đổi vùng thì giữ cách cũ (update).
  - **Đọc:**
    - Thêm `LedgerChannel.privateTemplates` (`isPrivate == true`, collection `templates`).
    - `ledger_feed.dart` thêm map `_privateTemplates` và stamp, các case `_read`/`_forget` (copy theo `privateHistory`), và `_publish` trả `templates: {...shared, ...private}`.
    - `LedgerStore`, `FirestoreLedgerSource`, `MemoryLedgerSource` và outbox đã chạy chung theo `LedgerChannel.values` hoặc theo đường dẫn. Chỉ sửa chỗ nào test cho thấy cần.
  - **Memory:** `MemoryLedgerServer._allows` (`memory_ledger_writer.dart`) bỏ dòng từ chối `templates` ở vùng riêng.
  - **Rules** (`firestore.rules`, trong `match /private/{membershipId}`, giao cho subagent `firebase:firestore-rules-author`; nếu không chạy được thì subagent triển khai viết theo đúng đặc tả này): thêm `match /templates/{templateId}`:
    - `allow get, list: if holdsZone()`.
    - `create: canWriteZone() && stampedWrite() && validCreate(templateId, ['create']) && validKind() && validTemplateContent() && validZoneTemplateRefs(true)`.
    - `update: canWriteZone() && stampedWrite() && validChange(false) && validTemplateContent() && validZoneTemplateRefs(false)`.
    - `delete: if false`.
    - `validZoneTemplateRefs(isNew)` giống `validTemplateRefs`, chỉ khác là mỗi ref đã đổi phải khớp `^[^/:]+$` và `existsAfter` ở `private/$(membershipId)/accounts/$(ref)` **hoặc** ở `accounts/$(ref)` của sổ chung.
    - Cập nhật chú thích cost (2 cho mỗi ref của Mẫu vùng riêng) và chú thích "private templates come with Story 6.2" ở Mẫu sổ chung.
- **Điều chỉnh số dư Quỹ riêng (D-1):**
  - S26 (`account_detail_screen.dart`): `canManage` = `manageOwnPrivateFunds` khi Tài khoản tiền có `PrivateVisibility`, ngược lại vẫn là `manageAccountsAndCategories`. Quyền này áp cho cả nút "Điều chỉnh số dư" và "Sửa".
  - S27 (`balance_adjustment_screen.dart`): `WriteAccessGate` dùng quyền tương ứng theo Tài khoản tiền.
  - `AdjustBalance.call` nhận thêm `required bool canManageCategories`. Khi `false`, không tạo và không khôi phục danh mục hệ thống. Giao dịch vẫn mang `adjustmentCategoryId` cố định. Màn hình truyền `current.can(manageAccountsAndCategories)`.
  - Giao dịch điều chỉnh ở Quỹ riêng nằm ở vùng riêng (planner đã làm). Rules vùng riêng cho Người ghi tạo `origin: adjustment`; ở sổ chung vẫn chỉ Chủ hộ.
  - `BookLabels` (`book_labels.dart`): khi `origin == adjustment` mà `categoryLabel` là `null`, nhãn danh mục (`categoryOf`, `titleOf`, câu đọc) là `l10n.balanceAdjustmentCategoryName` thay cho `bookMissingCategory`.
- **Gợi ý ghi chú:** giữ cơ chế hiện có (lưu theo người dùng `users/{uid}/note_suggestions`, chỉ gom từ `LedgerStore` của người đăng nhập). Chỉ thêm test chứng minh.
- Mọi chuỗi mới đi qua ARB `vi` và `en`, có `@key` mô tả. Log, báo lỗi và analytics không chứa tên Quỹ hay số tiền. Màn hình không tự ghép đường dẫn và không tự query Firestore.

**Never:**
- Không làm Chuyển khoản vào Quỹ riêng của người khác, bộ chọn "Quỹ riêng của …", `PinIncomingPrivateTransfers` hay `repin` (6.3).
- Không làm đổi vùng của Giao dịch qua `move_out`/`move_in` (6.5).
- Không rà kín báo cáo và file xuất (6.4). Không làm xoá vùng khi rời Hộ (6.6).
- Không nới quyền `categories` cho Người ghi. Không nới quyền đọc vùng riêng cho Chủ hộ. Không cho Thu/Chi ở sổ chung mang `pf:`.
- Không lưu Số dư hay tổng. Không sửa `.github/`. Không chạy test trên `dev`/`prod`. Không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Chi trong Quỹ riêng | Người ghi m, Quỹ riêng A; ghi Chi 50.000 từ A | `private/{m}/transactions/{id}`, `account_id = A` (không `pf:`); Số dư A −50.000 | — |
| Sửa Chi trong Quỹ riêng | sửa số tiền của Chi trên | update + `private/{m}/history/{…}` cùng batch | — |
| Chuyển khoản có Phí, Nguồn là Quỹ riêng | A → Techcombank, Phí 5.000 | Chuyển khoản ở sổ chung `account_id = pf:{m}`; `private/{m}/transfer_sides/{id}` `{side: source, fund_id: A}` cùng batch; Phí ở `private/{m}/transactions` | — |
| Chuyển giữa hai Quỹ riêng của mình | A → B | Toàn bộ ở `private/{m}/transactions`, ID thật, không có `transfer_side` | — |
| Chuyển ra khỏi Quỹ của người khác | nguồn `pf:{khác}` | Không ghi | planner `PermissionDeniedFailure`; Rules từ chối |
| Sửa đổi vùng | Chi ở Techcombank, sửa sang A (hoặc ngược lại); Chuyển khoản X → A sửa Đích thành B, hoặc ⇄ | S11 không có A/B trong bộ chọn, ⇄ tắt có lý do | use case `InvalidDataFailure`, không ghi |
| Mẫu có Quỹ riêng | tạo Mẫu Chi từ A | `private/{m}/templates/{id}`; chỉ m thấy | — |
| Sửa Mẫu sổ chung sang Quỹ riêng | Mẫu T (Techcombank) đổi Tài khoản tiền thành A | một lần ghi: T xoá mềm ở sổ chung, T′ (ID mới, cùng `sortOrder`) ở vùng riêng | — |
| Điều chỉnh Quỹ riêng của Người ghi | danh mục điều chỉnh chưa có; Người ghi điều chỉnh A lên 600.000 | chỉ một batch: Thu `origin: adjustment` ở `private/{m}/transactions`; dòng hiện "Điều chỉnh số dư" | — |
| Chủ hộ nhìn | Người ghi có các khoản trên | Chủ hộ không đọc được gì ở `private/{m}` (Mẫu gồm cả); gợi ý ghi chú của Chủ hộ không có ghi chú của các khoản đó | Rules `permission-denied` |

</intent-contract>

## Code Map

- `lib/data/firestore/ledger_writer/ledger_write_plan.dart`:
  - `_resolveTransactionChange` (~264): zone, Phí 2 lookup ở vùng riêng (~307), `hasTransferSide`.
  - `_place` (~496): `_MySide`/`_SharedSide`/`_OtherFundSide`; Nguồn của người khác trả `PermissionDenied`.
  - `_writeTransaction` (~629): `transfer_side` cùng batch (~656).
  - `_resolveTemplateChange` (420-462, từ chối không-shared ở ~442), `_writeTemplate` (825-849, `_path(null, …)` ~834, gọi ở ~613), `_Placement.keepsZoneOf` (~936).
  - Đây là mẫu cho `keepsZone` domain.
- `lib/domain/transactions/transaction_use_cases.dart`: `pickableAccount` (142), `RecordTransaction` (162), `UpdateTransaction` (261-355, `_entryAccount` 342), `canChangeTransaction` (419), `TransactionUseCases` (429).
- `lib/domain/transactions/transfer_use_cases.dart`: `_sideAccount` (113), `_checkDraft` (126), `_feeExpense` (162, Phí trên `transfer.from`), `RecordTransfer` (206), `UpdateTransfer` (273, `_keptOrOwned` 343).
- `lib/domain/transactions/balance_adjustment.dart`: `AdjustBalance` (55), tạo/khôi phục danh mục (~128-147).
- `lib/domain/accounts/private_funds.dart`: `isPrivateFund`, `ownPrivateFunds` (6.1).
- `lib/presentation/record/record_form_screen.dart`:
  - `_initializeEdit` (447-504), `_swap` (647-657), `_setAccount`/`_setToAccount` (629-643).
  - `_pickAccount` (701-722), `_pickToAccount` (726-749), `_buildForm` (⇄ ~1213).
  - Lỗi hiện inline ở `record-form-failure` (1314).
- `lib/presentation/record/record_pickers.dart`: `showAccountPicker` (571-597), `AccountPickerSheet` (609; danh sách từ `accountLayout(...).sections` 651-654, dòng ~701).
- `lib/presentation/record/record_fields.dart`: `RecordSwapButton` (~246, `onPressed` null là tắt; tooltip `recordSwap`).
- `lib/domain/templates/template_use_cases.dart`: `_templateAccount` (87-101), `SaveTemplate` (123-200), `DeleteTemplate` (207), `TemplateUseCases` (233). `lib/domain/templates/template.dart`: chú thích "shared book only" (~18).
- `lib/domain/templates/template_layout.dart`: `templatePrefill` (80) dùng `pickableAccount`, đã nhận Quỹ riêng. `lib/presentation/templates/template_form_screen.dart` (`_pickAccount` 301-344, lỗi `template-form-failure` ~763).
- `lib/domain/ledger/ledger_store.dart`: `LedgerChannel` (19-56), `isPrivate` (59-71). Map templates dùng chung theo ID. `loaded` chờ mọi `LedgerChannel.values`.
- `lib/data/firestore/sync/ledger_feed.dart`:
  - `channelCollection` (31-43; `sharedHistory || privateHistory` ~40).
  - Map riêng (~164-176), `_read` (348-476; `sharedTemplates` 451-462, `privateHistory` 438-450), `_forget` (479-513), `_publish` (593-625; `templates: _templates` ~618).
- `lib/data/firestore/sync/firestore_ledger_source.dart`, `lib/data/memory/memory_ledger_source.dart`, `lib/data/firestore/outbox/outbox_entry.dart` (`marksOf` 461-489), `lib/data/memory/memory_outbox_server.dart` (`_membershipOf` 136): đều chạy chung, nên dự kiến không đổi.
- `lib/data/memory/memory_ledger_writer.dart`: `_allows` (194-328; `templates && private → false` ~226).
- `firestore.rules`:
  - `validTemplateRefs` (575), `validTemplateContent` (640), chú thích cost (394-412).
  - Sổ chung: `transactions` (815; `adjustment` chỉ Chủ hộ ~822), Mẫu (1027-1046).
  - Vùng riêng (893-1014): transactions ~949, history ~972, accounts ~988, transfer_sides ~1000.
- `lib/presentation/accounts/account_detail_screen.dart`: `canManage` (~176), nút Adjust/Edit (~190-210).
- `lib/presentation/accounts/balance_adjustment_screen.dart`: gate (196-197), gọi `adjustBalance` (141-149, `categoryName: l10n.balanceAdjustmentCategoryName`), snackbar `balance-adjustment-failure`.
- `lib/presentation/book/book_labels.dart`: `categoryName` (69), `categoryOf` (73), `titleOf` (101), `spokenSentence` (149). Người dùng của nó: `transaction_row`, `transaction_detail`, `book_table`, `trash_screen`, `sync_reason_text`.
- `lib/domain/transactions/note_suggestions.dart`: `harvestNoteSuggestions` (249) gom từ Giao dịch hiển thị trong snapshot của chính người dùng. Repo `users/{uid}/note_suggestions`.
- `functions/src/commands/end_membership.ts`: `PRIVATE_ZONE_COLLECTIONS` đã có `templates` (không đổi).
- Test hiện có:
  - `test/data/firestore/ledger_writer/ledger_write_plan_test.dart` (nhóm "zone and alias", "lookup cost").
  - `test/domain/transactions/{transaction_use_cases_test,transfer_use_cases_test,balance_adjustment_test,note_suggestions_test,note_suggestion_harvester_test}.dart`, `test/domain/templates/template_use_cases_test.dart`.
  - `test/data/firestore/sync/{ledger_feed_test,firestore_ledger_source_test}.dart` (đếm kênh/collection), `test/domain/ledger/ledger_store_test.dart`, `test/app/ledger_providers_test.dart`, `test/domain/sync/background_tasks_test.dart`.
  - `test/data/memory/*`, `test/contract/ledger_writer_contract.dart`.
  - `test/presentation/record/{record_form_screen_test,record_pickers_test}.dart`, `test/presentation/accounts/{account_detail_screen_test,balance_adjustment_screen_test}.dart`, `test/presentation/templates/*`, `test/presentation/book/*`.
  - Seed: `test/support/ledger_seed.dart` (`seedPrivateAccount` 57, `seedTemplate` 209).
- Rules test `test/rules/ledger.test.ts`:
  - Bảng vai trò (~333; `create-own-private-transaction`, `create-own-transfer-side`, các case template, `zoneOf`/`seedZones` ~334-392).
  - "private zone of another member (AD-3)" (~709), "templates (Story 3.14)" (~1423), "account references of the shared book (AD-4)" (~1535), "origin and fee" (~1896; adjustment ~2030).
  - Chưa có case ghi Chuyển khoản `pf:` cùng `transfer_sides` trong một batch.
  - `roles.ts`: `READERS`, `PRIVATE_FUND_MANAGERS`, `expectRoleAccess`.
- `integration_test/app_test.dart` `_funds` (~2974): bước 5 tạo rồi xoá Quỹ riêng của Chủ hộ (`_privateFundName`, ảnh `18d-private-fund`, `_readFieldsWhere`).

## Tasks & Acceptance

**Execution:**
- `lib/domain/transactions/transaction_zone.dart` (mới): `isOwnPrivate` và `keepsZone`. Đây là nguồn duy nhất của quy tắc "sửa không đổi vùng" phía domain.
- `lib/domain/transactions/transaction_use_cases.dart`, `transfer_use_cases.dart`: `UpdateTransaction` và `UpdateTransfer` từ chối khi `!keepsZone`.
- `lib/domain/transactions/balance_adjustment.dart`: thêm tham số `canManageCategories`, bỏ ghi danh mục khi `false`, cập nhật doc.
- `lib/domain/templates/template_use_cases.dart`, `template.dart`: Quỹ riêng của mình dùng được cho Mẫu; đổi vùng thì xoá mềm cộng tạo mới; cập nhật doc.
- `lib/domain/ledger/ledger_store.dart`: thêm `LedgerChannel.privateTemplates`.
- `lib/data/firestore/sync/ledger_feed.dart`: thêm kênh `privateTemplates` (đọc, quên, gộp).
- `lib/data/firestore/ledger_writer/ledger_write_plan.dart` (và doc của `template_dto.dart`): đặt vùng và tính cost cho Mẫu; từ chối update đổi vùng.
- `lib/data/memory/memory_ledger_writer.dart`: cho phép `templates` ở vùng riêng.
- `firestore.rules` (subagent `firebase:firestore-rules-author`): `match /templates` ở vùng riêng và chú thích. Thêm vào `test/rules/ledger.test.ts`:
  - Bảng vai trò: `get-own-private-template`, `list-own-private-templates` (`READERS`); `create-own-private-template`, `update-own-private-template`, `soft-delete-own-private-template` (`PRIVATE_FUND_MANAGERS`); `delete-own-private-template-for-real` (`NOBODY`). Seed Mẫu vùng ở `seedZones`.
  - AD-3: Chủ hộ get, list và create Mẫu ở vùng của Người ghi bị từ chối.
  - Ref của Mẫu vùng: Quỹ của vùng được, Tài khoản tiền sổ chung được; `pf:` bị từ chối; ID không tồn tại bị từ chối.
  - Một batch: Chuyển khoản sổ chung `pf:{m}` cùng `private/{m}/transfer_sides/{id}` do chủ m ghi thì qua.
  - Nguồn `pf:{khác}` bị từ chối (thêm nếu chưa có).
  - Người ghi tạo Giao dịch `origin: adjustment` ở vùng của mình thì qua.
- `lib/presentation/record/record_pickers.dart`: thêm tham số `offers`.
- `lib/presentation/record/record_form_screen.dart`: ở chế độ sửa, lọc hai bộ chọn và khoá ⇄ theo `keepsZone`. Dùng `RecordSwapButton` có sẵn (`onPressed: null`); thêm tham số tuỳ chọn `tooltip` nếu cần cho lý do.
- `lib/presentation/accounts/account_detail_screen.dart`, `balance_adjustment_screen.dart`: quyền theo phạm vi; truyền `canManageCategories`.
- `lib/presentation/book/book_labels.dart`: nhãn dự phòng cho khoản điều chỉnh.
- `lib/l10n/app_vi.arb`, `app_en.arb`: thêm `recordSwapKeepsZone` (vi "Khi sửa, phía Quỹ riêng giữ nguyên nên không đổi chiều được"; en "While editing, the private fund side stays, so it can't be swapped"). Chạy `flutter pub get` để sinh lại l10n.
- Test Dart:
  - `test/domain/transactions/transaction_zone_test.dart` (mới): mọi nhánh `keepsZone`.
  - Use case: Record/Update/Delete/Restore Thu, Chi, Chuyển khoản và Phí với Quỹ riêng, chạy trên memory backend. Assert đường dẫn lưu trên `MemoryLedgerServer`: vùng riêng, `transfer_side` cùng batch, không `pf:` trên Thu/Chi, history ở vùng riêng. Sửa đổi vùng ra `InvalidDataFailure`.
  - Planner: chỗ đặt và cost của Mẫu vùng riêng; update đổi vùng bị từ chối; Mẫu dùng Quỹ của người khác ra `PermissionDenied`.
  - Feed và store: kênh `privateTemplates` (gộp, quên, `loaded`); cập nhật các test đếm kênh/collection.
  - `SaveTemplate`: tạo ở vùng riêng; sửa đổi vùng thì xoá mềm cộng tạo, cùng `sortOrder`, ID mới.
  - `AdjustBalance` với `canManageCategories: false` (không có `CategoryChange`) và `true` (như cũ).
  - Gợi ý ghi chú: memory backend hai Thành viên. Ghi chú của Chi trong Quỹ riêng của Người ghi không vào `harvestNoteSuggestions` trên snapshot của Chủ hộ, nhưng vào của Người ghi.
  - Widget S11 (sửa Chi sổ chung: bộ chọn không có Quỹ riêng; sửa Chuyển khoản X → A: Đích chỉ có A, ⇄ tắt với tooltip; tạo mới vẫn có đủ).
  - Widget S26 và S27: Người ghi thấy "Điều chỉnh số dư" trên Quỹ riêng của mình, nhưng không thấy trên Tài khoản tiền chung.
  - Widget Mẫu: lưu Mẫu với Quỹ riêng thành công.
  - `BookLabels`: điều chỉnh thiếu danh mục hiện "Điều chỉnh số dư".
- `integration_test/app_test.dart`: trong `_funds` bước 5, trước khi xoá Quỹ riêng, ghi một Chi 50.000 từ Quỹ đó qua S11. S29 hiện tổng giảm tương ứng. Đọc REST thấy Giao dịch ở `private/{m}/transactions` với `account_id` = ID Quỹ. Chụp `takeScreenshot('18e-private-fund-expense')`. Chỉ kiểm bằng `flutter analyze`.

**Acceptance Criteria:**
- Given chủ Quỹ ghi Thu/Chi có Tài khoản tiền là Quỹ riêng của mình, when lưu (và khi sửa, xoá), then Giao dịch, Lịch sử sửa và khoản Phí (khi Nguồn là Quỹ riêng) nằm ở `private/{membership_id}`; không Thu/Chi nào ở sổ chung mang `pf:`.
- Given chủ Quỹ chuyển giữa Tài khoản tiền chung và Quỹ riêng của mình, when lưu, then Chuyển khoản ở sổ chung với phía Quỹ là `pf:{membership_id}` và `transfer_sides/{txId}` ghi cùng batch (Rules nhận batch đó). Chuyển giữa hai Quỹ riêng của mình nằm hẳn trong vùng riêng. Chuyển ra khỏi `pf:{m}` của người khác bị planner và Rules từ chối.
- Given chủ Quỹ (kể cả Người ghi) ở S26 của Quỹ riêng của mình, when bấm "Điều chỉnh số dư" và lưu, then Giao dịch điều chỉnh nằm ở vùng riêng, Số dư bằng số đã nhập, và dòng Sổ có nhãn danh mục "Điều chỉnh số dư"; Người ghi không có nút này trên Tài khoản tiền chung.
- Given chủ Quỹ lưu Mẫu dùng Quỹ riêng, when lưu, then Mẫu nằm ở `private/{membership_id}/templates`, hiện trong danh sách Mẫu của chủ Quỹ và ghi nhanh được từ Mẫu; Thành viên khác (kể cả Chủ hộ) không đọc được (Rules) và không thấy.
- Given ghi chú trong Giao dịch ở Quỹ riêng của một Thành viên, when gợi ý ghi chú của Thành viên khác được gom, then không có ghi chú đó.
- Given sửa một Giao dịch ở S11, when mở bộ chọn Tài khoản tiền hoặc ⇄, then không có lựa chọn nào làm đổi vùng hay đổi Quỹ sau `pf:`, và use case từ chối nếu vẫn nhận được.

## Spec Change Log

## Review Triage Log

### 2026-12-05 — Review pass
- verdicts: 31 findings — high 0, medium 9, low 16, false 6, maybe-false 0
- Các nhóm được vá (subagent triển khai làm; chạy lại toàn bộ Verification sau vá và đều qua):
  - **L:** nhãn dự phòng "Điều chỉnh số dư" ở Báo cáo, ô danh mục S11, icon dòng và ô xuất file.
  - **T:** test cho bề mặt Mẫu riêng.
  - **R:** test Rules cho Mẫu ở vùng riêng.
  - **H:** test Lịch sử sửa.
  - **D:** chú thích e2e.
- findings:
  - **Blind:**
    - `[low]` `[reject]` Rules nhận Mẫu ở vùng riêng chỉ dùng tài khoản sổ chung, khiến `_storedTemplateZone` đoán sai vùng. Planner luôn đặt Mẫu theo nội dung, nên app không bao giờ ghi document như vậy; chỉ client tự chế mới tạo được, và chỉ trong vùng của chính họ. Bắt có ít nhất một Quỹ của vùng cần thêm điều kiện và lookup cho cả ref không đổi.
    - `[low]` `[reject]` Vùng của Mẫu đang lưu được đoán lại từ `accountLookup`, không lấy từ kênh đã đọc. Lookup luôn có Quỹ riêng của mình, kể cả Quỹ đã xoá mềm; vùng chỉ mất hẳn khi membership kết thúc, và lúc đó Mẫu đi cùng vùng. Mang vùng theo Mẫu là thêm trường vào snapshot.
    - `[low]` `[reject]` Khi sửa, nhánh "Tạo Tài khoản tiền" trong bộ chọn bỏ qua `offers`, và trạng thái trống ghi "chưa có Tài khoản tiền" khi mọi tài khoản bị lọc. Chỉ Chủ hộ tạo được tài khoản giữa lúc sửa, và trạng thái trống chỉ hiện khi Quỹ riêng duy nhất đã lưu trữ. Hậu quả là lỗi "Dữ liệu chưa hợp lệ", không ghi sai gì. Sửa thì phải thêm nhánh.
    - `[medium]` `[patch]` (nhóm L) Nhãn dự phòng của khoản điều chỉnh thiếu danh mục chỉ có ở `BookLabels.categoryOf`. Đã vá: `reports_screen` `nameOf`, ô danh mục S11 khi sửa (`_adjustmentLabel`), `categoryIconNameOf` và `_categoryCells` của file xuất (dùng nhãn cột điều chỉnh sẵn có), cùng test cho từng chỗ. Phần `book_filter_bar` là false: bộ lọc chỉ chọn được danh mục có trong snapshot.
    - `[false]` `[reject]` `AdjustBalance` tin cờ `canManageCategories` trên tài khoản chung. Không có đường nào tới được: S27 của tài khoản chung chỉ mở với `manageAccountsAndCategories`, nên cờ luôn là `true` ở đó.
    - `[low]` `[reject]` Form Mẫu không báo khi Mẫu đổi vùng (riêng ↔ chung). Intent không đòi; thêm UI là thêm độ phức tạp; trường hợp hiếm.
    - `[medium]` `[patch]` (nhóm T) Không có test cho thấy Mẫu riêng hiện trong danh sách hoặc ở Home, ghi nhanh từ Mẫu vào vùng riêng, và Thành viên khác không thấy. Đã thêm test ở `record_template_test` (chip ở Home, ghi vào `private/{m}/transactions`) và `memory_ledger_writer_test` (store của Thành viên khác không có Mẫu).
    - `[false]` `[reject]` Test "nobody moves money out of the fund of another member" không tách đúng điều kiện cần kiểm. Rules không đòi `transfer_sides` đi kèm, nên cùng batch do người giữ `m` ghi sẽ qua. Khác biệt duy nhất là người gọi, nên test đã tách đúng `validSource`.
    - `[low]` `[patch]` (nhóm R) Test Rules cho Mẫu ở vùng riêng thiếu: đổi `kind`, sửa Mẫu đã xoá, khôi phục. Đã thêm các ca `assertFails` (đổi `kind`, sửa Mẫu đã xoá, khôi phục sau 30 ngày hoặc khôi phục kèm đổi nội dung). Khôi phục thuần trong 30 ngày được Rules cho qua, giống Mẫu sổ chung (`validChange(false)`), nên ghi bằng `assertSucceeds` kèm chú thích.
    - `[low]` `[patch]` (nhóm D) Chú thích e2e nói xoá Quỹ thì "ẩn khoản Chi" nhưng không có bước nào kiểm. Đã bỏ câu đó.
    - `[low]` `[reject]` Ở `ledger_feed`: nhánh đọc Mẫu riêng chép lại nhánh Mẫu chung, gộp Mẫu không kiểm ID trùng, và không chặn `pf:` trong Mẫu riêng. Writer không bao giờ ghi trùng ID hay `pf:` ở vùng riêng; chỉ client tự chế làm được, và chỉ ảnh hưởng vùng của chính họ. Phần trùng mã không gây hại cụ thể.
    - `[false]` `[reject]` `isOwnPrivate` lặp lại `isPrivateFund`. Đây là chủ ý: nó phải khớp planner, và planner chỉ xét `visibility`. `isPrivateFund` phục vụ quy tắc Quỹ nhận mặc định.
  - **Edge:**
    - `[low]` `[reject]` Sửa một Mẫu sổ chung của người khác sang Quỹ riêng thì xoá mềm Mẫu đó với cả Hộ. Đây là thiết kế đã chọn (Design Notes): Rules vốn cho mọi người được ghi xoá mềm Mẫu sổ chung. Hiếm gặp; đổi sang tạo bản sao là đổi thiết kế.
    - `[low]` `[reject]` Nhánh tạo tài khoản khi sửa bỏ qua `keepsZone`. Cùng gốc với dòng tương ứng của Blind; cùng lý do.
    - `[low]` `[reject]` Khi `offers` lọc hết, trạng thái trống sai. Cùng gốc với dòng tương ứng của Blind; cùng lý do.
    - `[medium]` `[patch]` (nhóm L) `categoryIconNameOf` cho tên rỗng. Đã vá cùng nhóm L.
    - `[medium]` `[patch]` (nhóm L) File xuất ghi ID thô của danh mục điều chỉnh. Đã vá cùng nhóm L.
    - `[low]` `[reject]` Người ghi điều chỉnh khi danh mục điều chỉnh đã bị xoá mềm. Danh mục này ẩn, nên trên S30 gần như không ai xoá được; lần điều chỉnh sau của Chủ hộ sẽ khôi phục nó. Xử lý thêm là thêm nhánh.
    - `[low]` `[reject]` Rules nhận Mẫu chỉ có tài khoản chung trong vùng riêng. Trùng dòng đầu của Blind; cùng lý do.
    - `[low]` `[reject]` (claim) Mẫu sổ chung bị xoá với mọi người. Trùng dòng đầu của Edge; cùng lý do.
    - `[medium]` `[patch]` (claim, nhóm L) Nhãn dự phòng chỉ có ở `categoryOf`. Đã vá cùng nhóm L.
  - **Verification gap:**
    - `[medium]` `[patch]` (nhóm L) Báo cáo › Danh mục ghi "Danh mục không còn" cho khoản điều chỉnh của Người ghi. Đã vá, có test ở `reports_tabs_test`.
    - `[medium]` `[patch]` (nhóm L) Ô danh mục S11 trống khi sửa khoản điều chỉnh đó. Đã vá, có test ở `record_edit_test`.
    - `[low]` `[patch]` (nhóm H) Dòng danh mục của Lịch sử sửa (đã đổi sang `categoryOf`) chưa có test. Đã thêm ca ở `edit_history_section_test`.
  - **Intent:**
    - `[false]` `[reject]` Ghi chú của Chuyển khoản `pf:` ở sổ chung vào gợi ý ghi chú của người khác. Chuyển khoản đó nằm ở sổ chung và người khác vốn thấy nó cùng ghi chú (AD-3), nên đây không phải "Giao dịch trong Quỹ riêng".
    - `[low]` `[reject]` Rules không bắt Chuyển khoản `pf:` của chính mình phải đi cùng `transfer_side`. Đây là bổn phận của client theo AD-3. Một Chuyển khoản thiếu `transfer_side` đọc ra `PrivateFundOf(me)` và 6.3 (`PinIncomingPrivateTransfers`) ghim lại được. Thêm rule là thêm lookup và độ phức tạp.
    - `[false]` `[reject]` Chặn sửa đổi vùng là phần thêm ngoài intent. Planner vốn đã từ chối những lần sửa này; thay đổi chỉ đưa lên form để tránh lỗi, không gây hại.
    - `[false]` `[reject]` Mẫu đổi ID khi đổi vùng, khác cách AD-22 giữ ID cho Giao dịch. AD-22 chỉ nói về Giao dịch; Mẫu không có gì tham chiếu ID của nó (Design Notes).
    - `[medium]` `[patch]` (nhóm L) Nhãn danh mục ở Báo cáo và bộ lọc. Đã vá cùng nhóm L; phần bộ lọc là false như đã nêu ở dòng nhóm L của Blind.
    - `[medium]` `[patch]` (nhóm T) Chưa có test bề mặt danh sách Mẫu và ghi từ Mẫu riêng. Đã vá cùng nhóm T.
    - `[low]` `[reject]` Chưa có kiểm thử đầu-cuối trên Firestore thật cho Chuyển khoản `pf:`, Mẫu riêng và khoản điều chỉnh của Người ghi. Nguồn Firestore chạy chung theo `LedgerChannel.values`; feed và Rules có test riêng. Bước QA của epic sinh e2e cho cả epic.

### 2026-12-05 — Review pass (follow-up)
- verdicts: 26 findings — high 0, medium 0, low 23, false 3, maybe-false 0
- Các nhóm được vá (tự vá, vì phiên subagent triển khai của lượt trước không còn):
  - **P:** test Rules cho Mẫu ở vùng riêng: sửa Đích của Mẫu Chuyển khoản, và batch "chuyển Mẫu" (xoá mềm Mẫu sổ chung do Chủ hộ tạo cộng tạo Mẫu ở vùng của Người ghi). Cả hai qua trên Emulator.
  - **A:** mô tả `@recordSwapKeepsZone` trong `app_vi.arb` nêu đúng lý do.
  - **C:** ngắt dòng chú thích đầu file `ledger.test.ts`.
- findings:
  - **Intent:**
    - `[false]` `[reject]` Nhãn dự phòng lan sang Báo cáo và file xuất, vốn thuộc 6.4. Never chỉ cấm "rà kín" báo cáo và file xuất; lượt trước cố ý vá từng chỗ hiện sai nhãn (nhóm L), không rà toàn bộ.
    - `[low]` `[reject]` File xuất dựa vào `origin == adjustment`, Báo cáo dựa vào ID danh mục điều chỉnh cố định. Không Giao dịch nào mang ID đó mà không phải khoản điều chỉnh (danh mục ẩn), nên hai cách cho cùng kết quả. Gộp về một helper là refactor.
    - `[low]` `[reject]` `keepsZone` và `_Placement.keepsZoneOf` không có test chạy cả hai trên cùng ca. Các ca được phép chạy qua planner thật trong `private_fund_use_cases_test` (memory backend), các ca bị từ chối có test domain và use case. Thêm test đối chiếu không sửa lỗi cụ thể nào.
    - `[low]` `[reject]` Widget S11 chỉ phủ 3 trong các ca "Sửa đổi vùng"; các ca còn lại chỉ có test domain và use case. Bộ chọn và ⇄ chỉ gọi `keepsZone`, vốn đã có test mọi nhánh.
    - `[low]` `[patch]` (nhóm P) Batch "chuyển Mẫu" chưa có test Rules trên Emulator. Đã thêm `moving a shared template made by the owner into the zone is one batch`; Rules nhận batch đó.
    - `[low]` `[reject]` carried — e2e chỉ có bước Chi trong Quỹ riêng. Cùng dòng "Chưa có kiểm thử đầu-cuối" của lượt trước; e2e của epic do bước QA làm.
    - `[false]` `[reject]` Điều chỉnh của Người ghi ở vùng riêng chỉ có test, không đổi Rules. Rules vùng riêng không chặn `origin: adjustment` và không kiểm `category_id`; test hiện có chứng minh điều đó.
  - **Edge:**
    - `[low]` `[reject]` carried — Khi `offers` lọc hết, bộ chọn hiện trạng thái trống sai và nút tạo.
    - `[low]` `[reject]` carried — Nhánh tạo tài khoản khi sửa bỏ qua `keepsZone`.
    - `[low]` `[reject]` carried — Mẫu vùng riêng chỉ có tài khoản chung làm `_storedTemplateZone` đoán sai vùng.
  - **Blind:**
    - `[low]` `[reject]` carried — Planner đoán vùng của Mẫu đang lưu từ `accountLookup`.
    - `[low]` `[reject]` carried — Rules nhận Mẫu vùng riêng không dùng Quỹ nào.
    - `[low]` `[reject]` carried — Đổi vùng của Mẫu không báo, Mẫu sổ chung mất với mọi người.
    - `[low]` `[reject]` carried (phần bộ chọn khi sửa). Phần mới: form không giải thích vì sao Chuyển khoản có phía `PrivateFundOf` không sửa được. Chuyển khoản như vậy chỉ có từ 6.3, và rủi ro này đã ghi ở Auto Run Result.
    - `[low]` `[reject]` Nhãn dự phòng theo ba quy tắc khác nhau, và file xuất dùng nhãn cột làm giá trị ô. `exportColumnAdjustment` và `balanceAdjustmentCategoryName` cùng là "Điều chỉnh số dư"; gộp lại cần thêm nhãn vào giao diện nhãn xuất, tức là refactor.
    - `[false]` `[reject]` carried — `book_filter_bar` thiếu nhãn dự phòng. Bộ lọc chỉ chọn được danh mục có trong snapshot.
    - `[low]` `[reject]` Chủ hộ điều chỉnh Quỹ riêng của mình vẫn tạo hoặc khôi phục danh mục điều chỉnh ở sổ chung. Spec chỉ định truyền `can(manageAccountsAndCategories)`. Danh mục ẩn, chỉ tạo một lần cho cả Hộ, và không mang số tiền hay tên Quỹ; người khác chỉ biết được là Chủ hộ đã điều chỉnh một tài khoản nào đó.
    - `[low]` `[patch]` (nhóm P) Test Rules không phủ các lần ghi thật của 6.2. Phần điều chỉnh là false: Rules không kiểm `category_id`, nên dùng danh mục Chi hay ID cố định cho cùng kết quả. Phần batch "chuyển Mẫu" là thật; đã thêm test (xem dòng nhóm P ở trên).
    - `[low]` `[reject]` Rules cho khôi phục Mẫu, nên client tự chế có thể tạo hai bản sống của một Mẫu sau khi chuyển vùng. Chỉ client tự chế làm được, chỉ trong dữ liệu của chính họ; đã ghi là rủi ro còn lại ở lượt trước.
    - `[low]` `[reject]` carried — Thiếu automation test cho Mẫu riêng, điều chỉnh của Người ghi và S11 khi sửa.
    - `[low]` `[reject]` carried — Feed gộp Mẫu không kiểm ID trùng và tạo map mới mỗi lần publish.
    - `[low]` `[patch]` (nhóm A) Mô tả `@recordSwapKeepsZone` nói ⇄ tắt vì "chuyển giữa sổ chung và Quỹ riêng", trong khi ca chính (X → A đổi thành A → X) vẫn ở sổ chung. Đã sửa mô tả thành: phía Quỹ riêng của người dùng phải giữ nguyên bên, nên Giao dịch giữ nguyên chỗ lưu.
    - `[low]` `[reject]` `note_suggestions_test` và `record_edit_test` dọn store và `SemanticsHandle` ở cuối test thay vì `addTearDown`. Đây là cách của repo (10 file gọi `handle.dispose()` cuối test, không file nào dùng `addTearDown(handle.dispose)`); chỉ gây thêm một lỗi phụ khi test đã hỏng.
    - `[low]` `[patch]` (nhóm C) Một dòng chú thích đầu `ledger.test.ts` dài 101 ký tự. Đã ngắt lại cho vừa 80 cột như phần còn lại.
  - **Verification gap:**
    - `[low]` `[patch]` (nhóm P) Không test Rules nào sửa `to_account_id` của Mẫu vùng riêng. Đã thêm `an update changing a transfer's destination is checked again`: `pf:`, ID không tồn tại, Quỹ của người khác, `null`, và thêm Đích cho Mẫu Chi đều bị từ chối; tài khoản sổ chung thì qua.
    - `[low]` `[reject]` carried — Nhánh tạo tài khoản khi sửa bỏ qua bộ lọc vùng.

## Design Notes

- **Vì sao chặn đổi vùng thay vì làm luôn:** đổi vùng của Giao dịch là `move_out`/`move_in` (AD-22, Story 6.5), đổi Quỹ sau `pf:` là `repin` (6.3). Planner đã từ chối cả hai. 6.2 chỉ đưa quy tắc đó lên domain để form không cho chọn, thay vì báo "Dữ liệu chưa hợp lệ" sau khi bấm Lưu. 6.5 sẽ nới `keepsZone` cho đổi vùng.
- **Vì sao Mẫu đổi vùng bằng xoá cộng tạo với ID mới:** Mẫu không có Lịch sử sửa và không có gì tham chiếu ID của nó. Store gộp Mẫu hai vùng theo ID, nên giữ ID sẽ để lại một bản xoá mềm trùng ID ở vùng kia. Chỗ đặt theo nội dung (AD-3: "Mẫu có dính Quỹ riêng") nên không cần trường vùng trên entity. Thành viên khác mất Mẫu sổ chung đó, đúng như "chỉ chủ Quỹ thấy". Rules đã cho mọi người được ghi xoá mềm Mẫu sổ chung.
- **Vì sao Người ghi không tạo danh mục điều chỉnh:** Rules `categories` chỉ cho Chủ hộ. Nếu batch có cả danh mục thì cả batch bị từ chối. Danh mục chỉ để gắn nhãn; báo cáo Thu/Chi đã bỏ qua `origin: adjustment`. Nên Người ghi ghi Giao dịch với ID danh mục cố định, nhãn dự phòng hiện đúng tên, và lần Chủ hộ điều chỉnh đầu tiên tạo danh mục thật cùng ID.
- **Cost của Mẫu vùng riêng:** rule có thể tốn 2 lookup cho mỗi ref (vùng rồi sổ chung). Planner tính trường hợp xấu nhất (3 + 2×2 = 7 ≤ 10).

## Verification

**Commands:**
- `dart run build_runner build` -- expected: không lỗi
- `flutter pub get` -- expected: sinh lại `lib/l10n/gen/`
- `dart format --output=none --set-exit-if-changed <các file .dart đã đổi>` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test test/domain/transactions test/domain/templates test/domain/ledger test/data/firestore/ledger_writer test/data/firestore/sync test/data/firestore/outbox test/data/memory test/presentation/record test/presentation/accounts test/presentation/templates test/presentation/book test/l10n test/app/ledger_providers_test.dart test/domain/sync` cộng mọi file test khác đã đổi -- expected: qua
- trong `test/rules/`: `npx tsc --noEmit` rồi `node --test --test-concurrency=1 ledger.test.ts` (Emulator đang chạy) -- expected: qua
- `flutter test --update-goldens <file test có golden đã đổi>` -- chỉ golden Windows, chỉ khi golden đổi
- `flutter test` (full), `npm --prefix functions test`, `npm --prefix test/rules test` -- deferred: script batch chạy ngay sau phiên
- `flutter test integration_test --flavor dev` (Android) -- deferred to epic QA (batch mode: chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

**Tóm tắt:**
- Chủ Quỹ (kể cả Người ghi) ghi Thu, Chi và Chuyển khoản với Quỹ riêng của mình. Lớp ghi của Epic 3 vẫn đặt chúng vào đúng vùng (vùng riêng, hoặc sổ chung với `pf:` và `transfer_side` cùng batch); story thêm test cho từng trường hợp.
- Quy tắc domain mới `keepsZone` giữ vùng khi sửa:
  - S11 khi sửa chỉ cho chọn tài khoản không làm đổi vùng, và ⇄ tắt kèm lý do khi đổi chiều sẽ đổi vùng.
  - `UpdateTransaction`/`UpdateTransfer` từ chối mọi lần sửa đổi vùng.
- Mẫu dùng Quỹ riêng nằm ở `private/{m}/templates`:
  - Có kênh đọc `privateTemplates`, planner đặt vùng và tính cost cho Mẫu, Rules mới cho Mẫu ở vùng riêng, memory server cho phép.
  - Sửa làm đổi vùng thì Mẫu cũ bị xoá mềm và một Mẫu mới (ID mới) được tạo ở vùng kia.
- S26 và S27 của Quỹ riêng dùng quyền `manageOwnPrivateFunds`, nên Người ghi tự điều chỉnh số dư Quỹ riêng của mình.
  - Người ghi điều chỉnh mà không ghi danh mục (Rules chỉ cho Chủ hộ ghi danh mục).
  - Khoản điều chỉnh thiếu danh mục hiện "Điều chỉnh số dư" ở mọi bề mặt: Sổ, S12, Lịch sử sửa, S11, Báo cáo, icon và file xuất.

**File đã đổi:**
- `firestore.rules`: `match /templates` ở vùng riêng (`validZoneTemplateRefs`); cập nhật chú thích cost và chú thích Mẫu sổ chung.
- `lib/domain/transactions/transaction_zone.dart` (mới): `isOwnPrivate`, `keepsZone`.
- `lib/domain/transactions/{transaction_use_cases,transfer_use_cases}.dart`: từ chối sửa đổi vùng.
- `lib/domain/transactions/balance_adjustment.dart`: tham số `canManageCategories`.
- `lib/domain/templates/{template,template_use_cases}.dart`: Mẫu được dùng Quỹ riêng của mình; đổi vùng thì xoá mềm cộng tạo mới.
- `lib/domain/ledger/ledger_store.dart`: thêm `LedgerChannel.privateTemplates`.
- `lib/domain/import_export/ledger_export.dart`: ô danh mục của khoản điều chỉnh thiếu danh mục.
- `lib/data/firestore/ledger_writer/{ledger_write_plan,template_dto}.dart`: vùng, cost và đường dẫn của Mẫu.
- `lib/data/firestore/sync/ledger_feed.dart`: kênh `privateTemplates`.
- `lib/data/memory/memory_ledger_writer.dart`: cho phép `templates` ở vùng riêng.
- `lib/presentation/record/{record_form_screen,record_pickers,record_fields}.dart`: `offers` cho bộ chọn, ⇄ tắt có lý do, nhãn danh mục điều chỉnh.
- `lib/presentation/accounts/{account_detail_screen,balance_adjustment_screen}.dart`: quyền theo phạm vi.
- `lib/presentation/book/{book_labels,edit_history_section}.dart`, `lib/presentation/reports/reports_screen.dart`: nhãn dự phòng "Điều chỉnh số dư".
- `lib/l10n/app_{vi,en}.arb`: thêm chuỗi `recordSwapKeepsZone`.
- Test:
  - Domain: `transaction_zone_test` và `private_fund_use_cases_test` (mới), `template_use_cases`, `balance_adjustment`, `note_suggestions` (hai Thành viên), `ledger_export`, `ledger_store`.
  - Data: planner, feed, source, memory.
  - Presentation: S11 (`record_edit`, `record_pickers`, `record_transfer`, `record_template`), S26, S27, form Mẫu, `book_labels` (mới), Lịch sử sửa, Báo cáo.
  - Rules: `ledger.test.ts`.
- `integration_test/app_test.dart`: `_funds` bước 5 ghi Chi 50.000 từ Quỹ riêng và kiểm đường dẫn trên máy chủ (ảnh `18e-private-fund-expense`). Chỉ kiểm bằng `flutter analyze`.

**Review:** 31 phát hiện: 0 high, 9 medium, 16 low, 6 false.
- **Đã vá:** 5 nhóm, gồm 2 nhóm medium (L: nhãn danh mục điều chỉnh; T: test bề mặt Mẫu riêng) và 3 nhóm low (R: test Rules Mẫu vùng riêng; H: test Lịch sử sửa; D: chú thích e2e).
- **Hoãn:** 0.
- **Bác bỏ:** 16 low và 6 false, lý do từng dòng ở triage log. Các dòng đáng chú ý:
  - Rules nhận Mẫu chỉ có tài khoản chung trong vùng riêng: app không bao giờ ghi như vậy.
  - Nhánh "Tạo Tài khoản tiền" và trạng thái trống của bộ chọn khi sửa: hiếm, chỉ ra lỗi "Dữ liệu chưa hợp lệ".
  - Mẫu sổ chung bị xoá với mọi người khi sửa sang Quỹ riêng: thiết kế đã chọn.
  - Rules không bắt `transfer_side` đi kèm: 6.3 ghim lại được.

**Đề xuất review tiếp:** `true` (đã vá 2 nhóm medium). Rủi ro cụ thể chưa kiểm chứng:
- Mẫu riêng và Chuyển khoản `pf:` cùng `transfer_side` mới chỉ được chứng minh riêng lẻ: memory backend, Rules test viết tay, và feed với fake.
- Chưa có lần chạy nào qua listener Firestore thật cùng Rules đã deploy.
- Bước e2e mới (`18e-private-fund-expense`) chưa chạy.

**Kiểm chứng:**
- `dart run build_runner build`: ok.
- `dart format --set-exit-if-changed` trên các file đã đổi: 0 file đổi.
- `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test test/domain/transactions test/domain/templates test/domain/ledger test/domain/import_export test/data/firestore/ledger_writer test/data/firestore/sync test/data/firestore/outbox test/data/memory test/presentation/record test/presentation/accounts test/presentation/templates test/presentation/book test/presentation/reports test/presentation/home test/l10n test/app/ledger_providers_test.dart test/domain/sync`: 1308 test qua sau vá. Trước vá, `test/contract` cũng qua.
- Trong `test/rules/`: `npx tsc --noEmit` và `node --test --test-concurrency=1 ledger.test.ts` qua 150/150 (Emulator đang chạy).
- Matrix audit: mọi dòng của bảng I/O đều có test đã chạy và qua (`private_fund_use_cases_test`, `ledger_write_plan_test`, `template_use_cases_test`, `balance_adjustment_test`, `book_labels_test`, `note_suggestions_test`, `record_edit_test`, `ledger.test.ts`).
- Golden: không đổi.
- Deferred: full `flutter test`, `npm --prefix functions test` và `npm --prefix test/rules test` (script batch chạy sau phiên); `flutter test integration_test --flavor dev` (deferred to epic QA).

**Rủi ro còn lại:**
- Subagent `firebase:firestore-rules-author` không khởi chạy được; rule do subagent triển khai viết theo spec và có `ledger.test.ts` phủ.
- Rules cho khôi phục thuần một Mẫu vùng riêng trong 30 ngày, giống Mẫu sổ chung, dù app không có chức năng khôi phục Mẫu.
- Sửa một Chuyển khoản có phía là Quỹ của người khác (chỉ có từ 6.3) thì bộ chọn của phía đó trống; 6.3 cần xử lý.
- Golden Linux không đổi (không có golden nào đổi).

### Lượt review tiếp theo (2026-12-05)

**Tóm tắt:** review lại toàn bộ diff từ `a4b729dc1381d26c60396538bb9f3e5b1e6ebdce` bằng bốn lớp (Blind, Edge, Verification gap, Intent). Không có lỗi high hay medium. Chỉ thêm test Rules và sửa hai chỗ chữ; code chạy không đổi.

**File đã đổi:**
- `test/rules/ledger.test.ts`: hai test mới trong `private zone templates (Story 6.2)` (sửa Đích của Mẫu Chuyển khoản; batch chuyển Mẫu sổ chung vào vùng riêng); ngắt lại dòng chú thích đầu file.
- `lib/l10n/app_vi.arb`: mô tả `@recordSwapKeepsZone` nêu đúng lý do ⇄ tắt.

**Review:** 26 phát hiện: 0 high, 0 medium, 23 low, 3 false.
- **Đã vá:** 3 nhóm, đều low (P: test Rules Mẫu vùng riêng; A: mô tả ARB; C: chú thích).
- **Hoãn:** 0.
- **Bác bỏ:** 3 false và 18 low; 11 dòng trong số đó carried từ lượt trước. Lý do từng dòng ở triage log.

**Đề xuất review tiếp:** `false`. Đây là lượt tiếp theo và không vá phát hiện high nào (đã vá: 0 high, 0 medium, 5 low).

**Kiểm chứng:**
- `flutter pub get`: ok (sinh lại l10n). `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK. `flutter test test/l10n`: qua.
- Trong `test/rules/`: `npx tsc --noEmit` ok; `node --test --test-concurrency=1 ledger.test.ts`: 152/152 qua (Emulator đang chạy).
- Không đổi file `.dart` nào, nên không cần chạy lại test Dart hay golden.
- Deferred: full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script batch chạy sau phiên); `flutter test integration_test --flavor dev` (deferred to epic QA).

**Rủi ro còn lại:** như lượt trước. Batch chuyển Mẫu nay đã được Rules nhận trên Emulator; vẫn chưa có lần chạy nào qua Rules đã deploy.
