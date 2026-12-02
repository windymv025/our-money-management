---
title: 'Story 3.14: Mẫu giao dịch và ghi nhanh từ Mẫu'
type: 'feature'
created: '2026-12-02'
baseline_revision: 'a41ed069c3dee27ead2a6985115d2555f141c7b3'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-6-danh-muc-hai-cap.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-8-ghi-thu-va-chi.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Một kênh đồng bộ bị Rules từ chối (permission-denied) làm LedgerStore không bao giờ loaded, và deploy dev đưa bản web lên trước Rules.
    evidence: |-
      LedgerStore._publish đặt loaded = loadedChannels.containsAll(LedgerChannel.values); kênh sharedTemplates bị từ chối thì mọi màn hình sổ quay vòng mãi.
      tool/automation/local_ci.sh deploy_dev chạy "Deploy Worker ourmoney-dev" trước "Firebase deploy (dev)", nên trong khe giữa hai bước, hoặc khi bước Firebase lỗi, bản web dev mới gặp Rules cũ.
      Có từ trước Story 3.14: mọi story thêm kênh (vd. Danh mục) đều chịu cùng rủi ro.
    location: >-
      lib/domain/ledger/ledger_store.dart (_publish); tool/automation/local_ci.sh (deploy_dev)
    severity: medium
  - summary: >-
      S31 (và màn Danh mục) hiện danh sách trống kèm nút tạo khi ledgerStateProvider ở trạng thái lỗi.
    evidence: |-
      templates_screen.dart chỉ chờ khi isLoading hoặc state chưa loaded; khi AsyncValue lỗi, value null nên rơi vào LedgerSnapshot() rỗng và EmptyState.
      Cùng khuôn với categories_screen.dart từ trước (Story 3.6).
    location: >-
      lib/presentation/templates/templates_screen.dart:52
    severity: low
---

<intent-contract>

## Intent

**Problem:** Chưa có Mẫu giao dịch (FR-16): không có collection `templates`, không có S31, Home không có hàng Mẫu, S11 không điền sẵn được, nên ghi khoản hay lặp (đi chợ) luôn phải chọn lại Danh mục, Tài khoản tiền — không đạt "≤ 3 thao tác" (FR-21, UX-DR396).

**Approach:** Thêm entity `TransactionTemplate` ở sổ chung `households/{hid}/templates/{id}`, ghi qua `LedgerWriter` (`TemplateChange`), đồng bộ vào `LedgerStore` bằng kênh `sharedTemplates`, Rules + test. Thêm S31 (danh sách + form Mẫu riêng, dùng lại widget của S11), hàng `template-chip` trên Home cho người ghi được, và cho S11 nhận `templateId` để điền sẵn. Có test đếm thao tác của đường "chạm Mẫu → gõ số tiền → Lưu".

## Boundaries & Constraints

**Always:**
- **Entity `TransactionTemplate`** (`lib/domain/templates/template.dart`, freezed): `id` (UUID v7), `name`, `kind: TransactionKind` (bất biến — Rules `keepsIdentity` khoá `kind`; sửa Mẫu thì loại bị khoá như sửa Giao dịch), `Money? amount`, `String accountId` (Thu/Chi: Tài khoản tiền; Chuyển khoản: Nguồn), `String? toAccountId` (chỉ Chuyển khoản, bắt buộc), `String? categoryId` (bắt buộc với Thu/Chi, `null` với Chuyển khoản), `note = ''`, `tags = []`, `sortOrder = 0`, `deletedAt?`. Không có ngày giờ, phí, tỷ giá, `origin`. `validateTemplate` → `InvalidDataFailure` khi: tên rỗng/quá `templateNameMaxLength = 50` (dùng `validateName`); Thu/Chi thiếu `categoryId` hoặc có `toAccountId`; Chuyển khoản có `categoryId`, thiếu `toAccountId`, hoặc `toAccountId == accountId`; `amount` = 0, vượt `maxMinorAmount`, hoặc ≤ 0 với Chuyển khoản (Thu/Chi âm được, như S11); tag rỗng.
- **Wire** (`template_dto.dart`, một DTO, giữ trường lạ): `id, name, kind, amount, currency` (cả hai hoặc không cái nào), `account_id, to_account_id, category_id, note, tags, sort_order, deleted_at, created_by, created_at` + trường giao thức AD-12. Đường dẫn `households/{hid}/templates/{id}` (sổ chung). Chỉ ID thật của `accounts`, không bao giờ `pf:`.
- **Ghi:** `TemplateChange` (`create`/`update`/`delete`, khuôn `CategoryChange`) qua `LedgerWriter`; planner đặt vào sổ chung như Danh mục (create full DTO `merge:false`; update full DTO `merge:true`; delete `deleted_at` + stamp). Không có Lịch sử sửa, không có restore trên giao diện. Cùng xử lý ở `LedgerStore` (overlay, xác nhận, `_dropSettled`, `count`), `LedgerSnapshot` (`templates`, `template(id)`), `LedgerSourceState`, `LedgerChannel.sharedTemplates` (+ `channelCollection`, `LedgerFeed._read/_forget/_publish`), `OutboxEntry.marksOf`, `MemoryLedgerServer` (`_collections`, chỉ sổ chung).
- **Use case** (`lib/domain/templates/template_use_cases.dart`, provider `templateUseCasesProvider` khuôn `categoryUseCases`): `SaveTemplate` (tạo: `sortOrder` = max của Mẫu còn sống + 1, ID tiêm được; sửa: giữ `sortOrder`, `kind`), `DeleteTemplate` (xoá mềm). Hàm thuần `lib/domain/templates/template_layout.dart`: `liveTemplates(snapshot)` (chưa xoá, theo `sortOrder`, rồi tên, rồi id) và `templatePrefill(snapshot, template, {subcategoriesEnabled})` trả các giá trị dùng được: Danh mục chỉ khi còn được chọn (cùng điều kiện `_offersCategory` của S11), Tài khoản tiền/Nguồn/Đích chỉ khi `pickableAccount` (còn sống, không ẩn; gồm Quỹ chung), Đích khác Nguồn; số tiền chỉ khi cùng tiền tệ với tài khoản (Nguồn) đã điền.
- **Quyền:** Rules `match /templates/{id}` trong `households/{hid}`: đọc `isActiveMember`; create `canRecord() && stampedWrite() && validCreate(id, ['create']) && validKind() && validTemplateRefs(true)`; update `canRecord() && stampedWrite() && validChange(false) && validTemplateRefs(false)`; delete `false`. `validTemplateRefs(isNew)`: `account_id` (khi mới hoặc đổi) là `accountExists`; Chuyển khoản: `to_account_id` (khi mới hoặc đổi) là `accountExists`; Thu/Chi: không có `to_account_id`. Mọi Chủ hộ/Người ghi (không khoá) sửa, xoá được Mẫu của người khác (như Giao dịch). Mọi Thành viên đọc.
- **S31** (`AppDestination.templates`, `/household/templates`, hàng hub giữa "Danh mục" và "Thùng rác" cho mọi Vai trò; expanded: sidebar sáng "Cài đặt" như Thùng rác): `DestinationPage` tiêu đề "Mẫu giao dịch". Mỗi Mẫu một hàng `template-row-<id>`: biểu tượng theo loại, tên, dòng phụ như chip; chạm → form sửa (chỉ người có `recordTransactions`). Nút "Tạo Mẫu" (`templates-create`) chỉ khi có `recordTransactions`. Trống → `EmptyState` một câu "Mẫu giúp ghi nhanh khoản hay lặp, như đi chợ." + nút tạo nếu được. Người xem/Người ghi bị khoá: xem danh sách, không nút, hàng không chạm được.
- **Form Mẫu** (`template_form_screen.dart`, route gốc `/template/new` và `/template/edit/:templateId`, `FullScreenPage` ✕, `WriteAccessGate(recordTransactions)`, khuôn `category_form_screen.dart`): tiêu đề "Mẫu mới" / "Sửa Mẫu". Thứ tự: Tên Mẫu (`template-form-name`) → `SegmentedButton` Chi/Thu/Chuyển khoản (`template-form-kind`, khoá khi sửa; đổi loại bỏ Danh mục không hợp, như S11) → `AmountInput` nhãn "Số tiền (không bắt buộc)" + bàn phím (`AmountFormLayout`; ô Tên/Ghi chú đóng bàn phím như S11) → Thu/Chi: Danh mục, Tài khoản tiền; Chuyển khoản: Nguồn, ⇄, Đích → Ghi chú → Tag. Không có ngày giờ, phí. Dùng lại `record_fields.dart` / `record_pickers.dart` (bộ chọn giống S11). Nút "Lưu" (`template-form-save`) tắt kèm lý do (`template-form-save-reason`, dùng lại chuỗi S11 khi có): tên rỗng/quá dài, biểu thức số tiền lỗi (ô trống là hợp lệ), Thu/Chi số tiền 0, Chuyển khoản ≤ 0, thiếu Danh mục/Tài khoản tiền/Nguồn/Đích, Đích khác tiền tệ Nguồn. Sửa: nút "Xoá Mẫu" (`template-form-delete`) → `ConfirmDialog` "Xoá Mẫu này?" → xoá mềm → rời form. Rời form: `pop`, không pop được thì `go(/household/templates)`. Có thay đổi mà ✕ → "Bỏ thay đổi?". Mẫu không có/đã xoá khi mở form sửa → `EmptyState` "Mẫu này không còn".
- **Hàng Mẫu trên Home** (`lib/presentation/home/template_row.dart`): ngay sau "Ghi nhanh", cùng điều kiện `recordTransactions` (Người xem và Người ghi bị khoá không thấy). Tiêu đề "Mẫu giao dịch" + nút chữ "Sửa" (`home-templates-edit`) → S31. Có Mẫu: `ListView` ngang các `template-chip` (key `template-chip-<id>`, theo `liveTemplates`), DESIGN `template-chip` (nền `surface-container-lowest`, bo `md`, padding `space-sm space-md`, cao ≥ 56, biểu tượng tròn 40 `primary-fixed`/`on-primary-fixed-variant` theo loại, tên `label-lg`, dòng phụ `label-md` `on-surface-variant`, bóng `level-1` sáng / không bóng tối), khoảng cách 8; expanded thêm nút ‹ › (`home-templates-prev/next`, cuộn một khung nhìn, tắt ở đầu/cuối). Dòng phụ: "số tiền · tên Tài khoản tiền" (Chuyển khoản: "số tiền · Nguồn → Đích"); bỏ phần số tiền khi Mẫu không có; bỏ tên tài khoản đã xoá. Mỗi chip đọc một câu (tên + dòng phụ), một nút. Chưa có Mẫu: một nút "Tạo Mẫu" (`home-templates-create`) → form Mẫu mới.
- **S11 từ Mẫu:** chạm chip → `openRecordForm(kind: template.kind, templateId:, returnFocus: focus của chip)`: compact/medium đẩy `/transaction/new/<kind>?template=<id>` (`AppRoutes.newTransaction(kind, templateId:)`), expanded mở `RecordFormPanel(templateId:)`. `RecordFormScreen.templateId`: Mẫu còn sống → tiêu đề "Mẫu: <tên>"; điền từ `templatePrefill` (loại, số tiền, Danh mục, Tài khoản tiền/Nguồn/Đích, ghi chú, Tag), ngày giờ = bây giờ; bản nháp đang lưu không được khôi phục (bị thay khi form này lưu nháp, xoá sau khi Lưu); giá trị điền sẵn là giá trị ban đầu (✕ không đổi gì thì không hỏi). Không có số tiền → tiêu điểm + bàn phím ở ô số tiền; có số tiền → không tự lấy tiêu điểm, bàn phím đóng, Lưu bật ngay nếu đủ trường. Mẫu không có/đã xoá → form mới bình thường của `kind`. Giao dịch ghi bằng `RecordTransaction`/`RecordTransfer` như S11, `origin = normal`. Đóng form → tiêu điểm về chip.
- Chuỗi chỉ qua ARB `vi`/`en` có `@key.description`; key có placeholder → override trong `test/support/long_text_localizations.dart`. `domain/` thuần Dart, presentation không import `data/`. Log/Analytics không có tên Mẫu, số tiền, ghi chú.

**Never:**
- Không làm Mẫu ở vùng riêng, Mẫu dùng Quỹ riêng, kênh `privateTemplates`, Rules `private/{m}/templates` (Story 6.2); không widget (Epic 12); không sắp xếp lại Mẫu, Thùng rác cho Mẫu, khôi phục Mẫu.
- Không đổi Functions, `.github/`, `ledgerSchemaVersion`; không thêm package; không thêm `TransactionOrigin`; không query Firestore từ màn hình; không ghi trường suy ra.
- Không chạy test trên `dev`/`prod`, không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tạo Mẫu Chi | "Đi chợ", Chi, Danh mục Chợ, Ví, không số tiền | `templates/{id}` có `kind: expense`, không `amount`/`currency`, `sort_order` cuối; chip "Đi chợ" dòng phụ "Ví" | — |
| Ghi từ Mẫu chưa có số tiền | chạm chip → gõ `350000+42000` → Lưu | đúng 3 thao tác; Chi 392.000 Chợ/Ví, ghi chú/Tag của Mẫu, hôm nay | — |
| Mẫu có số tiền | "Cà phê" 45.000 Ví | S11 Lưu bật ngay, "Lưu · 45.000 ₫"; dòng phụ "45.000 ₫ · Ví" | — |
| Mẫu Chuyển khoản | Bank → Ví 2.000.000 | S11 tab Chuyển khoản, Nguồn/Đích điền, không Danh mục | form Mẫu: Đích khác tiền tệ → lý do, Lưu tắt |
| Tham chiếu hỏng | Danh mục của Mẫu đã ẩn / Tài khoản tiền đã xoá | S11 để trống trường đó, lý do "Chọn Danh mục"/"Chọn Tài khoản tiền"; chip bỏ tên tài khoản đã xoá | — |
| Sửa / xoá | đổi tên, số tiền; "Xoá Mẫu" + xác nhận | `update` (giữ `kind`, `sort_order`); `delete` → mất khỏi S31 và Home | Rules từ chối đổi `kind` |
| Quyền | Người xem, Người ghi bị khoá | Home không có hàng Mẫu; S31 chỉ xem; mở thẳng `/template/new` → `WriteAccessGate` chặn | Rules: viewer create/update bị từ chối |
| Rules tham chiếu | `account_id` không có trong `accounts` hoặc `pf:x`; Thu/Chi có `to_account_id` | bị từ chối | — |
| Offline | tạo Mẫu / ghi từ Mẫu khi mất mạng | hiện ngay ở S31/Home/Sổ, `pending-pill` trên dòng Giao dịch | — |
| Expanded | nhiều Mẫu | ‹ › cuộn; chạm chip → `record-form-panel` điền sẵn | — |
| 200% / 360 px | vi, en | S31, form Mẫu, Home có hàng Mẫu không tràn | — |

</intent-contract>

## Code Map

- `lib/domain/categories/category.dart` L31–53 -- khuôn freezed entity + enum wire. `lib/domain/transactions/transaction.dart` -- `TransactionKind` L14–36 (`wireName`, `fromWire`), `validateTransaction` L194 (khuôn kiểm), `maxMinorAmount` (money). `lib/domain/accounts/account_use_cases.dart` L40 `validateName`.
- `lib/domain/ledger/ledger_writer.dart` -- `LedgerChange` sealed L60, `CategoryChange` L238–291 (khuôn `TemplateChange`), `LedgerOperation` L298, `write` L354. Thêm class sealed làm compiler chỉ ra mọi switch: `ledger_store.dart` L249/L351, `ledger_write_plan.dart` L195/L445, `outbox_entry.dart` L448.
- `lib/domain/ledger/ledger_rules.dart` L15–93 -- `LedgerSnapshot` (thêm `templates`, `template(id)`).
- `lib/domain/ledger/ledger_store.dart` -- `LedgerChannel` L16–58 (+ `isPrivate`), `LedgerSourceState` L90–153 (`templates`, `templateStamps`), `LedgerStore` overlays L207, `applyBatches` L245, `_onConfirmed` L351, `_dropSettled` L372, `_publish` L416 (`loaded` cần mọi kênh).
- `lib/data/firestore/ledger_writer/` -- `ledger_fields.dart` L27–50 (thêm `templatesCollection`), `category_dto.dart` (khuôn `template_dto.dart`: `Fields.all`, `fromMap` → `Result`, `extra`, `toMap` bỏ `created_*` null), `ledger_write_plan.dart` `_resolveChange` L191, placement Danh mục L291–335, `_materialize` L426, `_writeCategory` L630–654 (khuôn), `firestore_ledger_writer.dart`.
- `lib/data/firestore/sync/ledger_feed.dart` -- `channelCollection` L26, doc `LedgerReadError` L55, maps L158, `_read` L318 (khuôn `sharedCategories` L387), `_forget` L425, `_publish` L533. `firestore_ledger_source.dart` lặp `LedgerChannel.values` (không đổi).
- `lib/data/memory/memory_ledger_writer.dart` -- `_allows` L191 (chỉ sổ chung L207–209), `_collections` L290; `memory_ledger_source.dart`.
- `lib/data/sync/outbox_entry.dart` L445–470 `marksOf` (đường dẫn theo loại thay đổi). Kiểm `ledger_outbox.dart` `rejectedChangeOf` L958 (chỉ Giao dịch — Mẫu chỉ ở `documentIds`, như Danh mục).
- `lib/app/providers.dart` -- `ledgerState` L819, `ledgerWriter` L830, `categoryUseCases` L852 (khuôn `templateUseCases`), `transactionUseCases` L860, `recordDraftRepository` L870.
- `firestore.rules` -- `canRecord` L336, `stampedWrite` L351, `validCreate` L365, `keepsIdentity` L376 (khoá `kind`), `validChange` L413, `validKind` L433, `accountExists` L447, khuôn `transactions` L496 và `categories` L622.
- `test/rules/ledger.test.ts` -- bảng vai trò L260–542 (`cases`, `expectRoleAccess`), `describe('categories (Story 3.6)')` L977 (khuôn), builder `newCategory` L157, `stamp()` L69; `roles.ts` `RECORDERS` L96, `READERS` L93.
- `functions/src/commands/end_membership.ts` L37–45 đã có `templates` vùng riêng (không đổi).
- `lib/presentation/record/record_form_screen.dart` -- constructor L133, `_dirty` L289, `_initialize` L292–392 (thêm nhánh Mẫu trước nhánh nháp), `_keypadOpen` L185, `AmountInput(autofocus: true)` L1145, `_reason` L777 (chuỗi lý do dùng lại), `_save` L827, `_saved` L930, title. `open_record_form.dart` `openRecordForm` L30, `RecordFormPanel` L78. `record_fields.dart`, `record_pickers.dart` (`showCategoryPicker` L262, `showAccountPicker` L548, Quỹ có trong bộ chọn L580). Helpers `transaction_use_cases.dart` `categoryKindOf` L67, `pickableAccount` L104, `knownTags` L467; `_offersCategory` trong S11 (tách thành hàm domain dùng chung nếu cần cho `templatePrefill`).
- `lib/app/router.dart` -- `newTransactionPath` L213, `newTransaction` L218 (thêm query `template`), khuôn `newCategory` với `Uri(queryParameters:)` L189, route gốc S11 L380–394, khuôn route form Danh mục L362–379, hub children L440–488 (`switch (child)` thêm `templates`).
- `lib/presentation/shell/app_destination.dart` L13–55 (thêm `templates`: path, icon, `label`, `emptyTitle/Body`), `sidebarDestinationFor` L166–183. `lib/presentation/household/household_hub.dart` L7–22 (`householdHubItems`, doc nhắc Mẫu).
- `lib/presentation/categories/categories_screen.dart` (khuôn S31: nút tạo L241, hàng L346, quyền L129), `category_form_screen.dart` (`_dirty` L121, `_close` L140 "Bỏ thay đổi?", `_leave` L166, `PopScope` L247, `FullScreenPage` L252, `WriteAccessGate` L241). `common/confirm_dialog` (khuôn xoá ở `book/transaction_detail.dart`), `common/empty_state.dart`, `common/money_text.dart`.
- `lib/presentation/home/home_body.dart` L188–239 (thêm hàng Mẫu sau `QuickRecordPanel` L211–216), `home/quick_record.dart` (khuôn tiêu đề khối, focus trả về); `shell/window_class.dart` (`windowClassOf`).
- ARB `lib/l10n/app_vi.arb`/`app_en.arb` -- dùng lại `discardChanges*`, `recordPick*`, `recordTransferSameCurrency`, `recordTransferAmountPositive`, `commonSave`. `test/l10n/arb_keys_test.dart` đòi hai file cùng key.
- Test support: `test/support/record_harness.dart` (`pumpRecord` L119, `seedRecordLedger` L69 — `walletId`, `bankId`, `marketId`, `giftId` ẩn…, `typeOnKeypad` L173, `storedTransactions` L231, `saveEnabled` L244), `shell_harness.dart` (`compactSize`, `expandedSize`, `currentPath`), `ledger_seed.dart` (thêm `seedTemplate`), `ledger_fixtures.dart` (thêm `template()`), `long_text_localizations.dart`.
- Test cần cập nhật vì thêm kênh/hub: `test/data/firestore/sync/firestore_ledger_source_test.dart` L135–173, `ledger_feed_test.dart` L395/L729, `test/domain/ledger/ledger_store_test.dart` L224/L379/L434, `test/app/ledger_providers_test.dart` L200, `test/presentation/household/household_hub_test.dart` L46/L84, `integration_test/app_test.dart` `_expectHub` L1552.
- Contract: `test/contract/ledger_writer_contract.dart` (khuôn Danh mục L583/L613, trường lạ L469), `test/contract/ledger_store_contract.dart` L449; runner memory + `integration_test/ledger_writer_contract_test.dart`, `ledger_store_contract_test.dart`.
- `integration_test/app_test.dart` -- thứ tự bước L783–858, `_accountDetailAndAdjust` L3769–3900 (khuôn, ảnh `25*`), `_tap` L1423, `_pumpUntilFound` L1432, `typeOnKeypad` cục bộ L2909, `_readLedgerDocs` L4072, `_readTransactionWhere` L4051. Ảnh tiếp theo: `26*`.
- `docs/firebase-environments.md` L449–455 (danh sách kênh đồng bộ), các mục collection (khuôn L634, L686).

## Tasks & Acceptance

**Execution:**
- `lib/domain/templates/template.dart`, `template_use_cases.dart`, `template_layout.dart` (mới) -- entity, `validateTemplate`, `templateNameMaxLength`, `SaveTemplate`/`DeleteTemplate`/`TemplateUseCases`, `liveTemplates`, `templatePrefill`.
- `lib/domain/ledger/ledger_writer.dart`, `ledger_rules.dart`, `ledger_store.dart` -- `TemplateChange`, snapshot, source state, kênh `sharedTemplates`, overlay.
- `lib/data/firestore/ledger_writer/{ledger_fields,template_dto,ledger_write_plan}.dart`, `lib/data/firestore/sync/ledger_feed.dart`, `lib/data/sync/outbox_entry.dart`, `lib/data/memory/memory_ledger_writer.dart` -- collection, DTO, plan, đọc, dấu outbox, server bộ nhớ.
- `firestore.rules` -- block `templates` + `validTemplateRefs` (giao cho subagent `firebase:firestore-rules-author`); `test/rules/ledger.test.ts` -- hàng vai trò (đọc: mọi vai trò; tạo/sửa/xoá mềm: `RECORDERS`; Người ghi bị khoá bị từ chối) và `describe('templates (Story 3.14)')`: tạo hợp lệ, `id` sai, đổi `kind`, `account_id` không có/`pf:`, Thu/Chi có `to_account_id`, Chuyển khoản thiếu/sai `to_account_id`, `edited_at` cũ hơn, xoá rồi sửa, không xoá cứng.
- `lib/app/providers.dart`, `lib/app/router.dart` -- `templateUseCases`; `AppRoutes.templates`, `newTemplate`, `editTemplate(id)`, `newTransaction(kind, {templateId})`; route gốc form Mẫu; hub child `templates`; S11 đọc query `template`.
- `lib/presentation/shell/app_destination.dart`, `household/household_hub.dart` -- đích `templates`, hàng hub.
- `lib/presentation/templates/templates_screen.dart`, `template_form_screen.dart`, `template_labels.dart` (dòng phụ, câu đọc dùng chung cho hàng S31 và chip) (mới) -- S31 và form Mẫu.
- `lib/presentation/home/template_row.dart` (mới), `home_body.dart` -- hàng Mẫu.
- `lib/presentation/record/record_form_screen.dart`, `open_record_form.dart` -- `templateId`, tiêu đề, điền sẵn, tiêu điểm/bàn phím, `returnFocus`.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- "Mẫu giao dịch"/"Templates", "Tạo Mẫu", "Mẫu mới", "Sửa Mẫu", "Tên Mẫu", "Số tiền (không bắt buộc)", "Nhập tên Mẫu", "Tên tối đa {max} ký tự" (nếu chưa có chuỗi dùng chung), "Xoá Mẫu", "Xoá Mẫu này?" + câu giải thích, "Mẫu này không còn", câu trống S31, "Mẫu: {name}", "Sửa", nút ‹ › ("Mẫu trước", "Mẫu sau"), câu đọc chip `{name}, {detail}`, dòng phụ `{amount} · {account}`, `{from} → {to}`.
- `test/support/{ledger_fixtures,ledger_seed}.dart` -- `template()`, `seedTemplate`.
- `test/domain/templates/{template,template_use_cases,template_layout}_test.dart`, `test/data/firestore/ledger_writer/template_dto_test.dart` (mới), contract writer/store thêm ca Mẫu (tạo, sửa, xoá, giữ trường lạ, "ghi offline → hiện ngay"), sửa test kênh/hub liệt kê ở Code Map -- mọi dòng I/O Matrix ở mức domain/data.
- `test/presentation/templates/{templates_screen,template_form_screen}_test.dart`, `test/presentation/home/template_row_test.dart`, `test/presentation/record/record_template_test.dart` (mới), sửa `home_body_test.dart`, `household_hub_test.dart`, `layout_stress_test.dart` -- quyền (Chủ hộ/Người ghi/Người ghi bị khoá/Người xem), tạo/sửa/xoá, lý do Lưu, khoá loại khi sửa, "Bỏ thay đổi?", chip + dòng phụ + câu đọc, ‹ › expanded, điền sẵn và tham chiếu hỏng, tiêu điểm/bàn phím theo có/không số tiền, panel expanded, tiêu điểm về chip; **test đo đường đi**: bộ đếm thao tác (chạm chip = 1, gõ biểu thức trên bàn phím = 1, Lưu = 1) từ Home đã mở khoá ở `TargetPlatform.android` 360×800 và kích thước web điện thoại 390×844, kiểm đếm ≤ 3 và Giao dịch đã lưu đúng; golden light `templates_compact.png`, `template_form_compact.png`, `home_templates_compact.png` (Windows + Linux qua WSL `Ubuntu`); stress 200% vi/en cho form Mẫu, Home có hàng Mẫu (S31 qua vòng `AppDestination.values`).
- `integration_test/app_test.dart` -- bước `_templates` sau `_accountDetailAndAdjust`: Hộ › Mẫu giao dịch (trống, `26a`) → Tạo Mẫu "Đi chợ" Chi, Danh mục, tài khoản, không số tiền (`26b`) → Lưu → S31 có hàng, máy chủ có document `templates` (`_readLedgerDocs`) → Home thấy chip (`26c`) → đếm thao tác: chạm chip, gõ số tiền, Lưu = 3 → máy chủ có Giao dịch đúng Danh mục/tài khoản/số tiền (`26d`); `_expectHub` có hàng "Mẫu giao dịch". Bước này chạy cả trên Android và web (CI 390×844).
- `docs/firebase-environments.md` -- kênh thứ mười `templates`, mục collection `templates` (sổ chung, ai ghi, trường).

**Acceptance Criteria:**
- Given Chủ hộ hoặc Người ghi ở S31 hoặc *Sửa* trên hàng Mẫu ở Home, when tạo Mẫu, then form như S11 với số tiền tuỳ chọn; Mẫu Thu/Chi lưu Danh mục, Tài khoản tiền (kể cả Quỹ chung), ghi chú, Tag; Mẫu Chuyển khoản lưu Nguồn, Đích, không Danh mục; document nằm ở `households/{hid}/templates/{id}` qua `LedgerWriter`.
- Given Home có Mẫu, when người ghi được xem Home, then hàng `template-chip` cuộn ngang (‹ › trên expanded), mỗi chip tên + dòng phụ; chạm → S11 "Mẫu: <tên>" điền sẵn, tiêu điểm ở ô số tiền khi Mẫu chưa có số tiền.
- Given app đã mở khoá trên Android hoặc web điện thoại, when ghi từ Mẫu "Đi chợ", then đường chạm Mẫu → gõ số tiền → Lưu ≤ 3 thao tác, được đo bằng widget test và integration test.
- Given Người xem (hoặc Người ghi bị khoá), when xem Home, then không có hàng Mẫu; Rules từ chối họ ghi `templates`.
- Given các lệnh ở Verification, when chạy, then đều đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 25 findings — high 0, medium 2, low 14, false 9, maybe-false 0
- findings:
  - `[medium]` `[defer]` (blind) Deploy `dev` chạy Worker trước rồi mới `firebase deploy`; trong khe đó (hoặc khi bước Firebase lỗi) listener `templates` bị từ chối và `loaded` (cần mọi kênh) không bao giờ đúng — có từ trước, áp dụng cho mọi kênh mới, nằm ở `tool/automation/local_ci.sh` `deploy_dev` và cổng `loaded` của `LedgerStore`; ghi vào `deferred`.
  - `[low]` `[reject]` (blind) Bộ chọn tài khoản của form Mẫu liệt kê Quỹ riêng mà `SaveTemplate` từ chối — P1 không tạo được Quỹ riêng (Epic 6), không ai gặp; sửa cần thêm tham số lọc cho bộ chọn dùng chung; Story 6.2 làm Mẫu vùng riêng.
  - `[low]` `[reject]` (blind) Mẫu bị Thành viên khác xoá khi đang mở form sửa → lỗi chung thay vì "Mẫu này không còn" — hiếm (xoá đồng thời), sửa cần trạng thái mới để không nháy màn "không còn" khi chính mình xoá.
  - `[low]` `[reject]` (blind) `SaveTemplate` không kiểm Danh mục giữ nguyên đã bị xoá — form đã bỏ Danh mục đã xoá khi nạp; chỉ xảy ra khi Danh mục bị xoá đúng lúc đang sửa, và Mẫu vốn đã trỏ tới nó; sửa là thêm guard.
  - `[low]` `[patch]` (blind) ⇄ khi sửa Mẫu Chuyển khoản có Nguồn đã ẩn → `SaveTemplate` từ chối Đích (chỉ so với Đích cũ), lỗi chung không lý do — `_templateAccount` nhận tập `kept` gồm cả `accountId` và `toAccountId` cũ; thêm test use case và test form "swaps a source hidden since".
  - `[low]` `[reject]` (blind) Rules/đọc không kiểm hình dạng Mẫu (`to == from`, Danh mục theo loại, `amount` thiếu `currency`, tên > 50) — giống Rules `transactions` hiện có; chỉ client ngoài app tạo được; spec định nghĩa `validTemplateRefs` cụ thể; thêm guard Rules không đáng với rủi ro này.
  - `[false]` `[reject]` (blind) Bộ đếm thao tác trong integration test không thể sai — bộ đếm là quy ước, nhưng mỗi bước có kiểm điều kiện trước (form mở với tiêu điểm + bàn phím ở ô số tiền, Lưu bật sau khi gõ, form đóng sau Lưu), nên một bước thừa sẽ làm test hỏng; widget test kiểm chip `hitTestable` ngay khi Home mở.
  - `[low]` `[patch]` (blind) Stress test tên "transfer tab with its reason" nhưng T2 hợp lệ, không có lý do — T2 dùng Đích tiền USD và test kiểm `template-form-save-reason` ở `/template/edit/T2`.
  - `[false]` `[reject]` (blind) FocusNode của chip bị dispose khi S11 còn mở rồi `requestFocus` gây assert — `requestFocus` trên node đã detach (không có parent) chỉ đặt cờ chờ gắn lại, không `notifyListeners`, nên không có assert disposed (`focus_manager.dart` `detach`/`_doRequestFocus`).
  - `[low]` `[reject]` (blind) Thứ tự phụ theo tên dùng `String.compareTo`, sai với tiếng Việt — giống `compareCategories`/`compareAccounts`; chỉ dùng khi trùng `sortOrder` (hai máy tạo offline cùng lúc); sửa cần thêm so sánh theo locale.
  - `[low]` `[patch]` (blind) Doc `_writeTemplate` nói "delete and restore" dù không có restore — sửa doc thành "a delete … no restore".
  - `[low]` `[patch]` (blind) Thiếu test form: tên quá dài, tạo tài khoản từ bộ chọn, Mẫu có tham chiếu đã ẩn/xoá, sửa Tag, ⇄ khi sửa — thêm test tên quá dài, ⇄ khi sửa, tham chiếu đã xoá (cùng hàng VG); đường "Tạo Tài khoản tiền" và Tag dùng lại khuôn và widget S11 đã có test, không thêm.
  - `[medium]` `[defer]` (edge) Kênh bị `permission-denied` làm `loaded` mãi sai — cùng gốc với hàng deploy ở trên; ghi chung một mục `deferred`.
  - `[low]` `[reject]` (edge) Sửa Mẫu có tài khoản đã xoá và số tiền khác tiền tệ chính → số tiền bị bỏ — ô số tiền hiện trống nên người dùng thấy; hiếm; sửa cần giữ trạng thái số tiền ẩn.
  - `[low]` `[reject]` (edge) Rules nhận Mẫu Chuyển khoản `to_account_id == account_id` — cùng nhóm hình dạng Rules ở trên.
  - `[low]` `[reject]` (edge) Rules nhận `amount` không có `currency` → DTO lỗi → Mẫu biến mất — cùng nhóm hình dạng Rules ở trên; app luôn ghi cả hai.
  - `[low]` `[defer]` (edge) S31 hiện danh sách trống khi `ledgerStateProvider` lỗi — cùng khuôn với `categories_screen.dart` từ trước; ghi vào `deferred`.
  - `[false]` `[reject]` (edge) Đếm integration không thể sai và `jumpTo(0)` không được đếm — `jumpTo(0)` chỉ đưa Home về trạng thái mở mới (các bước trước để Home cuộn), đúng điểm bắt đầu "Home đã mở khoá"; widget test chứng minh chip thấy được không cần cuộn.
  - `[low]` `[patch]` (verification-gap) Form sửa chưa có test cho Mẫu có tài khoản/Danh mục đã xoá — thêm hai test: trường trống, Lưu tắt, lý do `recordPickAccount` / `recordPickCategory`.
  - `[false]` `[reject]` (intent) Bộ đếm theo quy ước — xem hàng bộ đếm ở trên; Design Notes ghi quy ước gõ biểu thức = 1 thao tác.
  - `[false]` `[reject]` (intent) Trạng thái bắt đầu A3a/A3b — Tasks nói đo "từ Home đã mở khoá"; trạng thái cuộn còn lại từ bước test trước không phải trạng thái người dùng.
  - `[false]` `[reject]` (intent) "Android" chỉ là override nền tảng trong widget test — integration test được chạy trên Android emulator ở Verification lần này.
  - `[false]` `[reject]` (intent) Expanded không nằm trong đường đếm — intent chỉ đòi Android và web điện thoại.
  - `[false]` `[reject]` (intent) Wire ghi `amount`/`currency` = null thay vì bỏ khoá — giá trị null là "không có số tiền" với Rules (`get(..., null)`) và DTO; cần null để update `merge:true` xoá được số tiền.
  - `[false]` `[reject]` (intent) Thứ tự lý do với tham chiếu hỏng — use case chỉ giữ số tiền khi có tài khoản cùng tiền tệ, nên lý do số tiền đứng trước là thứ tự lý do của S11; Mẫu có tài khoản sống và Danh mục ẩn vẫn hiện "Chọn Danh mục" ngay.

## Design Notes

- **Mẫu ở sổ chung, tham chiếu bằng ID thật:** P1 chưa tạo được Quỹ riêng (Epic 6), Mẫu dùng Quỹ riêng nằm ở vùng riêng (AD-3) với ID thật như Giao dịch riêng, và UX-Q21 tạm chặn chọn Quỹ riêng người khác làm Đích — nên Mẫu sổ chung không bao giờ mang `pf:`, Rules chỉ nhận ID trong `accounts` (AD-4). Story 6.2 thêm vùng riêng.
- **`kind` bất biến:** Rules hiện khoá `kind` trên mọi collection sổ; sửa Mẫu khoá loại giống sửa Giao dịch (S11 edit). Muốn đổi loại thì tạo Mẫu mới.
- **Quyền ghi Mẫu = `canRecord`** (FR-16: Chủ hộ và Người ghi), không giới hạn theo người tạo — như Giao dịch.
- **Thứ tự:** `sort_order` cuối khi tạo (thứ tự tạo), chừa sắp xếp lại sau; tài liệu không quy định.
- **Mẫu thắng bản nháp:** chạm chip là ý định rõ; bản nháp cũ không mở lại cùng lúc để S11 không trộn hai nguồn.
- **Hàng Mẫu trống vẫn hiện nút "Tạo Mẫu"** cho người ghi được, để thấy tính năng; tài liệu không quy định khối trống (UX-DR265 cho danh sách: một câu + nút tạo).
- **"Một thao tác gõ số":** UX UJ-2 tính gõ biểu thức là một thao tác `[ASSUMPTION]`; test đếm theo đúng quy ước này.

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart') <file mới chưa track>` -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt (gồm golden Windows); golden Linux tạo/kiểm trong WSL `Ubuntu` (Flutter 3.50.1) bằng `flutter test --update-goldens <file>` rồi chạy lại.
- `npm --prefix functions run lint` và `npm --prefix functions run build` -- expected: đạt.
- Emulator đang chạy sẵn (không chạy `emulators:exec`/`emulators:start`): `npm --prefix functions test` và `npm --prefix test/rules test` -- expected: fail 0.
- Emulator đang chạy sẵn, Android emulator: `flutter test integration_test --flavor dev` -- expected: đạt, gồm contract Mẫu và bước `_templates`.

## Auto Run Result

Status: done

**Tóm tắt:** Story 3.14 thêm Mẫu giao dịch (FR-16) ở sổ chung `households/{hid}/templates/{id}`: entity `TransactionTemplate` + `validateTemplate`, `TemplateChange` qua `LedgerWriter`, kênh đồng bộ `sharedTemplates`, Rules `templates` + `validTemplateRefs` có test, S31 (danh sách + form Mẫu), hàng `template-chip` trên Home (‹ › trên expanded), S11 điền sẵn từ `templateId` (tiêu đề "Mẫu: <tên>", tiêu điểm ở ô số tiền khi Mẫu chưa có số tiền). Đường chạm Mẫu → gõ số tiền → Lưu là 3 thao tác, có widget test (Android 360×800, web 390×844) và integration test.

**File chính:**
- `lib/domain/templates/template.dart`, `template_use_cases.dart`, `template_layout.dart`: entity, kiểm hợp lệ, `SaveTemplate`/`DeleteTemplate`, `liveTemplates`, `templatePrefill`.
- `lib/domain/ledger/ledger_writer.dart`, `ledger_rules.dart`, `ledger_store.dart`: `TemplateChange`, snapshot, kênh `sharedTemplates`, overlay.
- `lib/data/firestore/ledger_writer/template_dto.dart`, `ledger_write_plan.dart`, `ledger_fields.dart`, `sync/ledger_feed.dart`, `outbox/outbox_entry.dart`, `memory/memory_ledger_writer.dart`: DTO, kế hoạch ghi, đọc, dấu outbox, server bộ nhớ.
- `firestore.rules`, `test/rules/ledger.test.ts`: block `templates` và test.
- `lib/app/providers.dart`, `router.dart`: `templateUseCases`, route S31/form Mẫu, query `template` của S11.
- `lib/presentation/templates/*`, `home/template_row.dart`, `home/home_body.dart`, `record/record_form_screen.dart`, `record/open_record_form.dart`, `shell/app_destination.dart`, `household/household_hub.dart`: giao diện.
- ARB `vi`/`en`, `test/support/*`, test domain/data/contract/widget/golden/stress, `integration_test/app_test.dart` (`_templates`, ảnh `26a`–`26d`), `docs/firebase-environments.md`.

**Review (lần này):** 25 phát hiện — high 0, medium 2, low 14, false 9.
- Đã sửa (patch, đều `low`): ⇄ khi sửa Mẫu có Nguồn đã ẩn bị từ chối (`_templateAccount` nhận cả hai tài khoản cũ); doc `_writeTemplate` bỏ chữ "restore"; stress test thật sự hiện lý do ở tab Chuyển khoản; thêm test form: tên quá dài, Mẫu có tài khoản/Danh mục đã xoá, ⇄ khi sửa; thêm test use case ⇄.
- Hoãn (`deferred`): kênh bị `permission-denied` làm `loaded` mãi sai + thứ tự deploy dev (medium, có từ trước); S31 hiện trống khi ledger lỗi (low, cùng khuôn màn Danh mục).
- Loại: Quỹ riêng trong bộ chọn (P1 không có Quỹ riêng); Mẫu bị xoá khi đang sửa (hiếm, cần thêm trạng thái); Danh mục giữ nguyên đã xoá (form đã lọc); Rules không kiểm hình dạng Mẫu (×3, giống `transactions`, chỉ client ngoài app); so sánh tên theo code unit (giống Danh mục/Tài khoản); số tiền bị bỏ khi tài khoản đã xoá (hiển thị rõ, hiếm); 9 phát hiện `false` (bộ đếm thao tác, FocusNode đã detach, trạng thái bắt đầu, override Android, expanded, null trên wire, thứ tự lý do) — lý do từng hàng ở Review Triage Log.

**Follow-up review:** `false` — chỉ vá các mục `low` (high 0, medium 0, low 5 mục).

**Verification:**
- `dart run build_runner build`: đạt.
- `dart format --set-exit-if-changed` trên mọi file Dart đã track: exit 0.
- `flutter analyze`: No issues found.
- `dart run tool/check_imports.dart`: OK.
- `flutter test`: 2890 đạt, 1 bỏ qua, 0 lỗi (golden Windows). Không đổi giao diện trong lần vá nên không tạo lại golden Linux.
- `npm --prefix functions run lint` / `build`: đạt.
- Trên Emulator đang chạy: `npm --prefix functions test` 311/311, `npm --prefix test/rules test` 269/269.
- Android emulator (`emulator-5554`): `flutter test integration_test --flavor dev` — 54 test contract đạt; `app_test.dart` lần đầu lỗi `SocketException errno 103` (mất kết nối tới Firestore Emulator ở bước `_joinWithInviteLink` của Epic 2, không liên quan Story 3.14); chạy lại `flutter test integration_test/app_test.dart --flavor dev`: đạt (gồm bước `_templates`).

**Rủi ro còn lại:** hai mục `deferred`; Rules chưa kiểm hình dạng Mẫu (`to == from`, `amount`/`currency` theo cặp), một client ngoài app có thể ghi Mẫu mà app bỏ qua khi đọc; mạng giữa Android emulator và Firestore Emulator đôi khi rớt (errno 103), nên cổng tự động có thể cần chạy lại.
