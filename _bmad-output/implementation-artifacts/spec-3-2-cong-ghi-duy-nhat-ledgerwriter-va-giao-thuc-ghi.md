---
title: 'Story 3.2: Cổng ghi duy nhất LedgerWriter và giao thức ghi'
type: 'feature'
created: '2026-11-30'
status: 'done'
baseline_revision: 'd013cfaa9242ff17633a0d21f66100d51185fc22'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Mô hình chi phí tra cứu Rules của planner (3 mỗi document, cộng theo từng write của batch, tối đa 20) chưa được kiểm trên máy chủ thật.
    evidence: |-
      Firestore Emulator không áp giới hạn 20 lần get/exists: một batch 11 Giao dịch (≈ 44 theo mô hình) vẫn được nhận (thử tạm trong lúc build, đã xoá). Tài liệu Firebase nói batch được tính theo từng write và "một số lần gọi có thể được cache" nhưng không nói rõ exists() và get() cùng một document (isActiveMember gọi cả hai) có tính một lần không. Nếu tính riêng, chi phí thật mỗi document là 5 chứ không phải 3, và batch planner xếp đủ 20 sẽ bị từ chối trên dev/prod. Cách chốt: trên dev, ghi một batch đúng 20 theo mô hình (vd 5 Thu ở sổ chung) và một batch vượt, xem kết quả; cần client đăng nhập trên dev (Story 3.8 hoặc một script thử).
    location: >-
      lib/data/firestore/ledger_writer/ledger_write_plan.dart (baseDocumentLookups); firestore.rules (isActiveMember, stampedWrite)
    severity: medium (unverified)
  - summary: >-
      Mọi lần ghi sổ bị Rules từ chối nếu project chưa có document config/app.
    evidence: |-
      stampedWrite() đọc get(config/app).data.get('min_write_schema', 1); document không tồn tại thì Rules lỗi và từ chối. functions/scripts/init_app_config.ts tạo nó (docs/firebase-environments.md), nhưng repo không cho biết đã chạy trên ourmoney-dev và prod chưa. Cách chốt: kiểm config/app.min_write_schema trên dev và prod (console hoặc chạy lại script, script không đổi gì nếu đã có) trước khi màn ghi đầu tiên (Story 3.8) lên dev.
    location: >-
      firestore.rules (stampedWrite)
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Epic 3 có entity `Transaction`/`Account` (Story 3.1) nhưng chưa có đường ghi sổ nào: chưa port `LedgerWriter`, chưa DTO, chưa chọn vùng sổ chung/vùng riêng và bí danh `pf:`, và Rules chưa mở collection sổ nào nên chưa có giao thức ghi AD-12 để chặn bản sửa cũ, bản app cũ hay leo thang quyền.

**Approach:** Thêm port `LedgerWriter` (domain), một bộ lập kế hoạch ghi thuần Dart + một DTO cho mỗi collection (`transactions`, `accounts`, `history`, `transfer_sides`) trong `data/firestore/ledger_writer/`, adapter Firestore và adapter `memory/` dùng chung bộ lập kế hoạch; mở Rules cho các collection đó ở sổ chung và vùng riêng với đủ giao thức AD-12; chạy cùng một bộ contract test trên `memory/` và Firestore Emulator, cùng test Rules trên Emulator.

## Boundaries & Constraints

**Always:**
- Chỉ bộ lập kế hoạch trong `lib/data/firestore/ledger_writer/` dựng map để ghi collection sổ; mỗi collection đúng một DTO; DTO đọc map giữ mọi khoá lạ trong `extra` và ghi trả nguyên vẹn; ghi lên document đã có (`update`, `delete`, `restore`) là ghi merge nên trường lạ trên máy chủ không mất.
- Mọi document ghi mang `write_op`, `write_id` (UUID v7 của batch, giống nhau trong batch), `edited_at` (giờ máy của batch), `updated_by` (uid), `schema_version` (= `ledgerSchemaVersion` = 1), `server_updated_at = serverTimestamp()`; `create` còn mang `id`, `created_by`, `created_at`. Writer đóng dấu `editedAt`/`updatedBy`/`deletedAt` lên entity trả về, không tin giá trị use case truyền.
- Chọn vùng và bí danh theo Design Notes; tài khoản tra qua `AccountLookup` tiêm vào adapter. Lịch sử sửa: mỗi `update`/`delete`/`restore` của một Giao dịch sinh đúng một mục `history/{companionId(id, 'history:{writeId}')}` cùng vùng, cùng batch, `before`/`after` là nội dung DTO đã đặt bí danh. Tạo mới không sinh mục.
- Chia batch theo chi phí tra cứu Rules (tổng ≤ 20, mỗi document ≤ 10, xem Design Notes); một `LedgerOperation` (bản chính + bản đi kèm + history + transfer_side) không bao giờ bị tách.
- Rules: chỉ kiểm vai trò, sở hữu, toàn vẹn (AD-6); mỗi rule mới có test trên Emulator. Vùng riêng `households/{hid}/private/{mid}/…`: chỉ người có `members/{uid}.membership_id == mid` và đang `active` đọc; ghi thêm điều kiện vai trò `owner`/`editor` không `write_locked`; Chủ hộ không ngoại lệ.
- `domain/` thuần Dart, trả `Result<T, Failure>`; không log số tiền, ghi chú, tên. Tên, comment, test bằng tiếng Anh đơn giản.

**Never:**
- Không UI, ARB, provider/wiring Riverpod, `LedgerStore`, listener đồng bộ (3.3), outbox và phân loại lý do từ chối (3.3b); không Danh mục, nhóm, Mẫu, ảnh, định kỳ.
- Không thực thi `repin`/`move_out`/`move_in` (Epic 6): enum có, writer trả `Err(InvalidDataFailure())`, Rules từ chối. Không đổi vùng hay đổi Quỹ của phía `pf:` khi sửa. Không kiểm `accepts_private_transfers` (Epic 6). Không ghi document `private/{mid}` cha.
- Không xoá cứng từ client; không dùng `updated_at`; không auto-ID; không `limit`; không sửa entity/hàm của Story 3.1 ngoài việc dùng chúng.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Thu ở sổ chung | `create` Income, TK `A` shared | `transactions/{id}`: `kind income`, `account_id A`, đủ trường AD-12, `write_op create` | `confirmed` → `Ok` |
| CK + phí | 1 operation: Transfer A→B + Expense phí (`feeOf`) | 2 document cùng `write_id`, cùng batch | — |
| Sửa | `update(before, after)` | tx `write_op update`, `write_id` mới; `history/{v5}` có `transaction_id`, `write_op`, `before`, `after` | — |
| Sửa cũ hơn | `edited_at` ≤ bản đang lưu | máy chủ giữ nguyên | `confirmed` → `Err(SyncRejectedFailure())` |
| Tạo trùng ID | `create` lần hai cùng ID | máy chủ giữ bản đầu | Rules từ chối; writer thấy mọi document `create` của batch đã tồn tại → `Ok` |
| Xoá / khôi phục | `delete` rồi `restore` | `deleted_at` có rồi `null`; chỉ đổi trường giao thức + `deleted_at` | `update` khi đã xoá → `Err(SyncRejectedFailure())` |
| Quỹ riêng của mình | Expense trên TK `private(me)` | `private/{me}/transactions/{id}`, không có ở sổ chung | — |
| CK Quỹ riêng → TK chung | Transfer `F(private me)` → `A` | sổ chung: `account_id 'pf:{me}'`; `private/{me}/transfer_sides/{id}` `{side: source, fund_id: F}` cùng batch | — |
| CK giữa hai Quỹ của mình | F1→F2 đều `private(me)` | `private/{me}/transactions/{id}`, ID thật | — |
| CK vào Quỹ người khác | `to: PrivateFundOf(m2)` | sổ chung `to_account_id 'pf:m2'` | — |
| Tài khoản | `AccountChange.create` shared / `private(me)` | `accounts/{id}` / `private/{me}/accounts/{id}` | — |
| Trường lạ | máy chủ có `future_field`, rồi `update` | `future_field` còn nguyên | — |
| Nhiều thao tác | tổng chi phí > 20 | ≥ 2 batch, `write_id` khác nhau, phí luôn cùng batch với CK | — |
| Lỗi đầu vào | `Owned` không tra được; TK `private(m khác)`; `PrivateFundOf(me)`; sửa đổi vùng hoặc đổi Quỹ `pf:`; `repin`/`move_*`; `validateTransaction` lỗi; bản đi kèm không phải phí của bản chính; một operation > 20 | không ghi gì | `Err(NotFoundFailure())` / `Err(PermissionDeniedFailure())` (TK riêng người khác) / `Err(InvalidDataFailure())` (còn lại) |

</intent-contract>

## Code Map

- `lib/domain/transactions/transaction.dart` -- `Transaction` sealed (`Income`/`Expense`/`Transfer`), `validateTransaction`, enum `wireName`/`fromWire`. Có `copyWith` chung cho `editedAt`, `updatedBy`, `deletedAt`. Chỉ dùng.
- `lib/domain/transactions/account_ref.dart` -- `Owned(accountId)` / `PrivateFundOf(membershipId)`.
- `lib/domain/accounts/account.dart` -- `Account` (không có `createdBy`/`editedAt`: writer tự điền khi ghi), `AccountVisibility.shared()`/`.private(membershipId)`, `AccountType.wireName`.
- `lib/domain/core/ids.dart` -- `newId()` (UUID v7, dùng cho `write_id`), `companionId(primaryId, role)` (role `history:{writeId}`). `lib/domain/core/failure.dart` -- `InvalidDataFailure`, `NotFoundFailure`, `PermissionDeniedFailure`, `SyncRejectedFailure`. `lib/domain/core/result.dart` -- `Ok`/`Err`.
- `lib/domain/ledger/ledger_rules.dart` -- `LedgerSnapshot` (tra `Account` theo id; dùng được làm nguồn cho `AccountLookup` trong test). Không sửa.
- `lib/data/memory/memory_pending_changes_repository.dart` -- mẫu adapter memory (cú pháp `new(...)` Dart 3.14).
- `firestore.rules:16-82` -- `isActiveMember`, `isHouseholdOwner`, `stampedNow`, `changedKeys`; comment đầu file (dòng 27-33) nói "record transactions … no rule yet" và yêu cầu chặn editor `write_locked` → cập nhật. `config/app` (dòng 89) chứa `min_write_schema` (tạo bởi `functions/scripts/init_app_config.ts`, mặc định 1).
- `test/rules/roles.ts` -- `expectRoleAccess`, `seedRoleHousehold` (không seed `config/app`), `RECORDERS`/`READERS`/`ACCOUNT_MANAGERS`, `membershipIdOf(uid) = m-{uid}`, `OTHER_MEMBER_UID`; vai trò theo `test/fixtures/role_permissions.json` (`manage_own_private_funds` = owner, editor).
- `test/rules/firestore.test.ts:52-68,85-94` -- `UNMATCHED_DOCUMENTS` đang chứa `households/h1/transactions/t1` và `households/h1/private/m1/accounts/a1` (giờ đã có rule) → thay bằng đường chưa có rule; `before` gọi `clearFirestore()` nên file test Rules mới phải chạy tuần tự.
- `test/rules/package.json` -- script `node --test "*.test.ts"` (chạy song song các file).
- `integration_test/app_test.dart:75-112,1150-1165` -- mẫu khởi tạo Emulator (`FirebaseBackendInitializer().initialize(BackendTarget.emulator(...))`), REST bỏ qua Rules bằng `Authorization: Bearer owner`, `EmulatorPorts.firestore`, `emulatorProjectId`.
- `test/support/ledger_fixtures.dart` -- builder `account(...)`, `income(...)`, `vnd(...)`… của 3.1 (account mặc định shared, `createdBy 'u1'`); tái dùng/mở rộng cho test.
- `tool/check_imports.dart` -- chỉ `lib/data/` và `lib/services/impl/` import `cloud_firestore`; `lib/domain/` thuần Dart.

## Tasks & Acceptance

**Execution:**
- `lib/domain/ledger/ledger_writer.dart` -- enum `WriteOp` (`create`, `update`, `delete`, `restore`, `repin`, `move_out`, `move_in`; `wireName`/`fromWire`); `typedef AccountLookup = Account? Function(String accountId)`; sealed `LedgerChange` với `TransactionChange` và `AccountChange`, mỗi loại có `.create(x)`, `.update(before:, after:)`, `.delete(x)`, `.restore(x)` (cùng id); `LedgerOperation(primary, {companions})`; `LedgerBatch` (`writeId`, `editedAt`, các change đã đóng dấu, `Future<Result<void, Failure>> confirmed`); port `abstract interface class LedgerWriter { Future<Result<List<LedgerBatch>, Failure>> write(List<LedgerOperation> operations); }` -- future xong khi batch đã áp trên máy (không chờ máy chủ); `confirmed` xong khi máy chủ nhận/từ chối -- AD-20, AD-12.
- `lib/data/firestore/ledger_writer/ledger_fields.dart` -- tên trường giao thức, `ledgerSchemaVersion = 1`, sentinel `serverTime` (không import SDK), `ledgerZonePath(hid, membershipId?)`, tên collection.
- `lib/data/firestore/ledger_writer/transaction_dto.dart`, `account_dto.dart`, `history_dto.dart`, `transfer_side_dto.dart` -- mỗi file một DTO: `fromMap` (→ `Result`, giữ `extra`) và `toMap`; trường theo Design Notes; thời điểm là `DateTime` UTC.
- `lib/data/firestore/ledger_writer/ledger_write_plan.dart` -- hàm thuần biến `List<LedgerOperation>` thành `Result<List<PlannedBatch>, Failure>`: kiểm đầu vào (bảng lỗi), chọn vùng + bí danh, thêm history/transfer_side, đóng dấu AD-12, tính chi phí tra cứu và chia batch; `PlannedWrite(path, data, merge)`.
- `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart` -- `FirestoreLedgerWriter implements LedgerWriter` (`FirebaseFirestore`, `householdId`, `uid`, `membershipId`, `AccountLookup`, `clock`, `newWriteId`): mỗi `PlannedBatch` → một `WriteBatch` (`set`, hoặc `set` merge), đổi `serverTime` → `FieldValue.serverTimestamp()`, gọi `commit()` không chờ; `confirmed`: thành công → `Ok`; `permission-denied` mà mọi write của batch là `create` và mọi document của chúng tồn tại trên máy chủ (`Source.server`) → `Ok`; còn lại → `Err(SyncRejectedFailure())`.
- `lib/data/memory/memory_ledger_writer.dart` -- `MemoryLedgerServer` (document theo đường dẫn, áp batch nguyên khối, kiểm giao thức giống Rules: có/chưa có, `edited_at` mới hơn và ≤ giờ + 5 phút, gửi lại, xoá/khôi phục 30 ngày, ngoại lệ `accounts`, bất biến, `schema_version`, chỉ ghi vùng riêng của mình; `patch` bỏ qua kiểm tra cho test) và `MemoryLedgerWriter` dùng cùng `ledger_write_plan.dart` -- AD-14.
- `firestore.rules` -- trong `households/{hid}`: hàm giao thức AD-12 dùng chung + `canRecord(hid)` (active, role owner/editor, `write_locked != true`); `transactions` (đọc: active; ghi: `canRecord`; kiểm tham chiếu AD-4), `history` (đọc: active; `create` bởi `canRecord`; `update` chỉ khi gửi lại đúng), `accounts` (đọc: active; ghi: `isHouseholdOwner`; khôi phục không giới hạn); `private/{mid}/{transactions|accounts|history|transfer_sides}/{id}` cho người giữ `mid`; `transfer_sides` chỉ-cho-tạo; mọi `delete` thật bị từ chối. Cập nhật comment đầu file -- AD-3, AD-4, AD-6, AD-12.
- `test/rules/ledger.test.ts` -- test Rules: vai trò qua `expectRoleAccess` (seed thêm `config/app`) cho từng collection và vùng riêng (Chủ hộ ghi/đọc vùng của editor bị từ chối; `left`/`removed` bị từ chối vùng cũ của mình); mỗi điều kiện giao thức ở Design Notes có ca đạt và ca bị từ chối, gồm gửi đôi `update`/`delete`/`restore` và gửi lại history; tham chiếu AD-4.
- `test/rules/package.json` -- script `node --test --test-concurrency=1 "*.test.ts"` để `clearFirestore()` của file này không xoá seed của file kia.
- `test/rules/firestore.test.ts` -- thay hai đường trong `UNMATCHED_DOCUMENTS` bằng đường chưa có rule (vd `households/h1/budgets/b1`, `households/h1/private/m1`), sửa comment đầu file nếu cần.
- `test/contract/ledger_writer_contract.dart` -- `void ledgerWriterContract(LedgerWriterHarness Function() …)`: interface harness (`writer`, `uid`, `membershipId`, `registerAccount`, `serverDoc(path)` trả map đã đổi thời điểm sang `DateTime`, `patchServerDoc(path, fields)`, `setClock`) và các ca của I/O Matrix trừ dòng "Lỗi đầu vào".
- `test/data/memory/memory_ledger_writer_test.dart` -- chạy contract trên `memory/`.
- `integration_test/ledger_writer_contract_test.dart` + `integration_test/support/firestore_rest.dart` -- chạy contract trên Firestore Emulator: khởi tạo như `app_test.dart`, tạo người dùng email trên Auth Emulator, seed bằng REST `Bearer owner` (Hộ, `members/{uid}` owner active, `memberships`, `config/app.min_write_schema = 1` merge), đọc/patch máy chủ bằng REST; ID Hộ duy nhất mỗi lần chạy.
- `test/data/firestore/ledger_writer/ledger_dtos_test.dart`, `ledger_write_plan_test.dart` -- khứ hồi `fromMap(toMap(x))`, giữ `extra`, map lỗi → `Err`; mọi dòng "Lỗi đầu vào"; chọn vùng/bí danh; history ID; chi phí và chia batch (tổng ≤ 20, không tách operation); cùng `write_id`/`edited_at` trong batch.

**Acceptance Criteria:**
- Given một use case ghi qua `LedgerWriter`, when xem mã, then chỉ `lib/data/firestore/ledger_writer/` dựng map ghi collection sổ (mỗi collection một DTO), `lib/domain/` vẫn qua `check_imports`, và mọi document ghi ra có `write_op`, `write_id`, `edited_at`, `updated_by`, `schema_version`, `server_updated_at` (kiểm trong contract test).
- Given Rules mới trên Emulator, when chạy `test/rules`, then mỗi điều kiện sau có ca bị từ chối: `server_updated_at != request.time`; `create` lên document đã có, thao tác khác lên document chưa có; đổi `id`/`created_by`/`created_at`/`kind`; `schema_version` lùi hoặc < `config/app.min_write_schema`; `update` với `edited_at` không mới hơn hoặc > `request.time` + 5 phút; `delete` thật; `update` lên document đã xoá; `restore` sau 30 ngày (trừ `accounts`); `created_by`/`updated_by` khác người gọi; tham chiếu tài khoản không có trong `accounts` hoặc `pf:` sai; và gửi lại `update`/`delete`/`restore` cùng `write_id` + `edited_at` được nhận.
- Given vùng riêng `private/{mid}`, when Chủ hộ (không giữ `mid`) đọc hoặc ghi, then bị từ chối; người giữ `mid` là owner/editor thì đọc, ghi được; viewer giữ `mid` chỉ đọc.
- Given cùng bộ contract, when chạy trên `memory/` (`flutter test`) và trên Emulator (`flutter test integration_test/ledger_writer_contract_test.dart --flavor dev`), then cả hai đều đạt.

## Spec Change Log

## Review Triage Log

### 2026-11-30 — Review pass
- verdicts: 36 findings — high 0, medium 8, low 23, false 3, maybe-false 2
- findings:
  - `[medium]` `patch` BH: "gửi lại" sửa được mọi trường (chỉ cần lặp `write_id`/`edited_at`/`write_op`) — đã sửa: `validChange` chỉ nhận gửi lại khi `changedKeys().hasOnly(['server_updated_at'])`, memory server làm giống, thêm test Rules từ chối gửi lại đổi nội dung hoặc bỏ `deleted_at`.
  - `[low]` `patch` BH: history không gắn với lần ghi Giao dịch, comment nói quá — đã sửa comment (Rules chỉ kiểm hình dạng; writer tạo mục trong cùng batch). Không thêm `getAfter`: chỉ một Thành viên cố ý mới tạo mục lẻ, và không đoán được `write_id` của máy khác.
  - `[low]` `reject` BH: `transfer_sides` không gắn với Chuyển khoản có thật — chỉ người giữ vùng tự ghi vùng của mình; sửa cần `getAfter` và thêm tra cứu.
  - `[medium]` `patch` BH: tạo tài khoản và Giao dịch dùng nó trong một batch bị từ chối vì `exists()` nhìn trạng thái trước batch — đã đổi `accountExists` sang `existsAfter`, thêm test Rules batch tạo cả hai.
  - `[medium]` `patch` BH: create giữ `createdBy` của use case trong khi Rules đòi `created_by == auth.uid` — gộp với EC-3/EC-4; đã sửa: create đóng dấu `createdBy = uid`, `createdAt = editedAt`; update không ghi `created_by`/`created_at`.
  - `[low]` `reject` BH: delete lên bản đã xoá / restore lên bản còn sống không bị chặn trước — giao diện không đưa ra thao tác đó; Rules vẫn từ chối; sửa là thêm nhánh kiểm.
  - `[low]` `patch` BH: `AccountLookup` không nói có gồm tài khoản đã xoá — đã ghi rõ trong doc là phải gồm.
  - `[low]` `reject` BH: kiểm phí đi kèm còn lỏng (tài khoản nguồn, thao tác, ngày) — thuộc use case Chuyển khoản (3.9/3.11); sửa là thêm nhiều kiểm tra.
  - `[low]` `reject` BH: `to_amount`/`to_currency` của CK vào Quỹ của mình nằm ở sổ chung, `transfer_side` không có `to_amount` — số tiền CK vốn đã ở sổ chung; tiền tệ Quỹ riêng và việc ghim thuộc Epic 6; spec đã chốt `transfer_side = {id, side, fund_id}`.
  - `[low]` `reject` BH: Giao dịch vùng riêng không kiểm tham chiếu tài khoản — chỉ ảnh hưởng dữ liệu của chính người giữ vùng; thêm kiểm tra tốn tra cứu.
  - `[low]` `reject` BH: `created_at` không có giới hạn — writer nay đặt `created_at = edited_at`; chỉ client cố ý mới ghi khác.
  - `[low]` `patch` BH: adapter Firestore ít test, `dataFromFirestore` không dùng, contract Emulator không chạy trong CI — đã xoá `dataFromFirestore`; nhánh từ chối được phủ bằng VG-1; CI không có Android emulator nên contract chạy ở bước Android trước PR theo AGENTS.md.
  - `[low]` `reject` BH: contract/Rules thiếu một số đường (CK + phí khi sửa/xoá, xoá/khôi phục vùng riêng trên Emulator, editor bị khoá qua writer, đổi nguồn `pf:`) — ca gửi lại đổi nội dung đã thêm theo BH-1; phần còn lại là cùng đường mã đã có test ở planner và Rules.
  - `[medium]` `patch` EC: gửi lại sửa nội dung, vượt cửa sổ khôi phục — trùng BH-1, đã sửa.
  - `[low]` `reject` EC: gửi lại `delete` đóng dấu lại `server_updated_at` nên cửa sổ 30 ngày kéo dài — chỉ xảy ra khi cố ý gửi lặp; sửa cần trường thời điểm xoá riêng.
  - `[medium]` `patch` EC: create với `createdBy` khác uid được áp lạc quan rồi bị từ chối — trùng BH-5, đã sửa.
  - `[medium]` `patch` EC: `createdAt` dưới mili giây (Android) làm mọi lần sửa trên web hỏng `keepsIdentity` — cùng nguyên nhân BH-5; đã sửa bằng `createdAt = editedAt` (mili giây) và không ghi lại `created_at` khi update.
  - `[low]` `reject` EC: hai lần sửa trong cùng mili giây hoặc đồng hồ lùi → bản sửa bị từ chối — đó chính là quy tắc "edited_at muộn hơn thắng" của AD-12; tăng giả `edited_at` làm sai quy tắc.
  - `[low]` `reject` EC: người không tạo sửa CK có `pf:` được lập kế hoạch rồi bị từ chối — giao diện Quỹ riêng ở Epic 6 sẽ ẩn; sửa là thêm nhánh kiểm.
  - `[low]` `reject` EC: planner không kiểm vai trò/`write_locked` — `write_access_gate` của giao diện đã chặn; Rules là chốt cuối.
  - `[low]` `patch` EC: `before` cũ làm Rules tra cứu nhiều hơn planner đếm — đã sửa: mọi update Giao dịch sổ chung đều tính chi phí tham chiếu.
  - `[false]` `reject` EC: batch chỉ-tạo bị từ chối, document có nội dung khác mà `confirmed` vẫn `Ok` — đúng thiết kế AD-12/I/O Matrix: tạo trùng ID xác định thì bản đầu thắng và coi là thành công; store đọc nội dung thật từ máy chủ (3.3).
  - `[low]` `patch` EC (claim): comment history nói "tạo một lần trong batch" — trùng BH-2, đã sửa comment.
  - `[medium]` `patch` EC (claim): AC về cửa sổ khôi phục và cấm sửa bản đã xoá bị vượt qua bằng gửi lại — trùng BH-1, đã sửa.
  - `[low]` `patch` EC: memory server nhận update khi bản lưu không có `edited_at` trong khi Rules từ chối — đã sửa cho giống Rules.
  - `[low]` `reject` EC: `firestore_rest.merge` với map rỗng ghi đè cả document — helper test, không nơi nào gọi với map rỗng.
  - `[low]` `patch` VG: nhánh "bị từ chối nhưng đã có → Ok" chỉ được test với một document create — đã thêm hai ca contract (update tài khoản cũ hơn → `Err`; tạo lại CK + phí mới → `Err`, không có phí trên máy chủ), chạy trên memory và Emulator.
  - `[medium]` `patch` VG (other): gửi lại sửa được mọi trường — trùng BH-1, đã sửa.
  - `[low]` `patch` VG (other): history không gắn với lần ghi — trùng BH-2, đã sửa comment.
  - `[low]` `patch` VG (other): `dataFromFirestore` không dùng, không test — đã xoá.
  - `[low]` `reject` IA: "cổng duy nhất" chỉ đúng do chưa có mã khác, không có kiểm tra import — chưa có nơi gọi nào; thêm luật import mới là việc lớn hơn bản sửa.
  - `[low]` `reject` IA: Rules và writer được test tách nhau, contract Emulator không có ca gửi lại/30 ngày/schema — mỗi điều kiện có test Rules; contract nối hai bên cho các ca chính.
  - `[maybe-false]` `defer` IA: giới hạn 20 tra cứu chỉ được kiểm theo mô hình của chính planner — Emulator không áp giới hạn (đã thử: 11 Giao dịch một batch vẫn qua); nếu sai thì medium; đã ghi vào `deferred` với cách chốt trên dev.
  - `[false]` `reject` IA: batch trộn tạo trùng với ghi khác thành bị từ chối — đúng ý: chỉ batch toàn `create` đã có mới coi là thành công.
  - `[false]` `reject` IA: các khác biệt nhỏ (khôi phục tài khoản không giới hạn, gửi lại cần trùng `write_op`, ghi vùng riêng theo vai trò, giới hạn lệch giờ cả lúc tạo, hoãn `accepts_private_transfers`) — đều là quyết định ghi trong spec, khớp AD-12 (ngoại lệ `accounts`), FR-5 và AD-3; không có hậu quả xấu.
  - `[maybe-false]` `defer` IA: Rules cần `config/app` tồn tại — repo không cho biết đã tạo trên dev/prod; nếu chưa thì medium; đã ghi vào `deferred`.

### 2026-11-30 — Review pass (follow-up)
- verdicts: 36 findings — high 0, medium 2, low 26, false 6, maybe-false 2
- findings:
  - `[low]` `reject` BH: gửi lại `delete` đẩy `server_updated_at` lên nên cửa sổ khôi phục 30 ngày kéo dài mãi — carried: trùng dòng EC "gửi lại `delete` đóng dấu lại `server_updated_at`" của lượt trước; chỉ xảy ra khi cố ý gửi lặp.
  - `[low]` `reject` BH: Rules không giới hạn giá trị `deleted_at` khi xoá — chỉ client tự chế mới ghi khác (planner đặt `deleted_at = edited_at`); cửa sổ khôi phục dựa trên `server_updated_at`, không dựa `deleted_at`; sửa là thêm điều kiện chặn.
  - `[false]` `reject` BH: batch chỉ-tạo bị từ chối vẫn `Ok` dù nội dung trên máy chủ khác — carried: đúng thiết kế AD-12 (tạo trùng ID xác định thì bản đầu thắng).
  - `[low]` `reject` BH: `edited_at` có thể lùi hoặc trùng mili giây nên bản sửa bị từ chối — carried: đó là quy tắc "edited_at muộn hơn thắng" của AD-12.
  - `[false]` `reject` BH: Rules không kiểm hình dạng nội dung (`amount` là int, ISO, `occurred_on`…) — AD-6 chốt Rules chỉ kiểm vai trò, sở hữu và bất biến của AD-4/AD-12/AD-13/AD-25; kiểm nội dung là việc của `validateTransaction` ở domain.
  - `[low]` `patch`/`reject` BH: history và `transfer_sides` không gắn với lần ghi Giao dịch — carried: history đã sửa comment ở lượt trước (không vá lại), `transfer_sides` đã bác.
  - `[low]` `reject` BH: planner không chặn trước người không tạo sửa CK có `pf:` — carried: trùng dòng EC lượt trước; Rules vẫn từ chối.
  - `[low]` `reject` BH: Rules nhận CK sổ chung có hai phía cùng một tài khoản (`A → A`, `pf:me → pf:me`) — chỉ client tự chế, chỉ ảnh hưởng dữ liệu của chính người ghi; sửa là thêm điều kiện chặn.
  - `[low]` `patch` BH: `validKind()` khi tạo không có test Rules — đã thêm test "create needs a known kind" (sổ chung và vùng riêng, `kind: 'gift'` bị từ chối).
  - `[low]` `patch` BH: `FirestoreLedgerWriter` ít unit test — carried: dòng "adapter Firestore ít test" lượt trước (đã xử lý, không vá lại).
  - `[maybe-false]` `defer` BH: mô hình chi phí tra cứu không có gì đối chiếu với Rules — carried: đã có trong `deferred`, không hoãn lại lần nữa.
  - `[low]` `patch` BH: doc của `MemoryLedgerServer` nói chỉ bỏ qua vai trò và tham chiếu, trong khi cũng bỏ qua `kind`, `transaction_id`, `side`/`fund_id` — đã sửa doc. (Gửi lại history: kiểm "chỉ đổi `server_updated_at`" đã kéo theo `write_id`/`edited_at`/`write_op` trùng, nên tương đương `isResend`.)
  - `[false]` `reject` BH: planner và DTO thuần Dart nằm dưới `lib/data/firestore/` mà adapter memory import — intent đặt chúng đúng ở `data/firestore/ledger_writer/` và yêu cầu hai adapter dùng chung.
  - `[low]` `patch` BH: khi sửa, `created_by`/`created_at` của history `after` và entity trả về lấy từ `after` của use case — đã sửa: mọi thao tác khác `create` lấy từ `before`; doc port ghi rõ; thêm test planner "an update keeps the creator of before".
  - `[low]` `reject` EC: Rules — gửi lại kéo dài cửa sổ khôi phục — carried (như dòng BH đầu).
  - `[low]` `reject` EC: memory server lặp lại cùng kẽ hở cửa sổ khôi phục — carried, cùng nguyên nhân.
  - `[low]` `reject` EC: `delete`/`restore` với `edited_at` cũ hơn làm `edited_at` lưu lùi, sau đó một bản sửa cũ đến muộn có thể thắng — AD-12 chốt "xoá thắng sửa, bất kể `edited_at`" và quy tắc muộn hơn thắng chỉ áp cho `update`; cần lệch giờ + hàng chờ muộn + xoá rồi khôi phục; sửa là đổi giao thức.
  - `[low]` `reject` EC: planner nên giữ `edited_at` tăng dần — carried (như dòng BH thứ tư).
  - `[low]` `reject` EC: người tạo đổi `account_id`/`to_account_id` sang hoặc khỏi `pf:` bằng `update` thường (lách `repin`/`move_*`) — planner từ chối (`InvalidData` khi đổi vùng hoặc Quỹ); chỉ client tự chế, chỉ hại dữ liệu của chính họ; sửa là thêm điều kiện Rules và tra cứu.
  - `[low]` `reject` EC: CK vào `pf:` của một viewer (không có Quỹ riêng) được nhận — chưa có đường giao diện; bộ chọn người nhận và `accepts_private_transfers` thuộc Epic 6; sửa thêm một lần `get` và đổi mô hình chi phí.
  - `[low]` `reject` EC: ID rỗng hoặc chứa `/`/`:` làm `doc(path)` ném lỗi — ID đến từ `newId()`/UUID; app không tạo được; sửa là thêm điều kiện chặn.
  - `[low]` `reject` EC (claim): `_commit` ném lỗi ở batch sau khi batch trước đã commit — cùng nguyên nhân không xảy ra được như dòng trên.
  - `[low]` `reject` EC: `PrivateFundOf` với membership ID sai dạng → máy chủ từ chối thay vì `InvalidData` — ID lấy từ dữ liệu membership của máy chủ; kết quả vẫn là không ghi.
  - `[low]` `reject` EC: kiểm `Source.server` sau khi bị từ chối mà mạng rớt → báo `SyncRejectedFailure` — cửa sổ rất hẹp; phân loại lý do từ chối và gửi lại thuộc outbox (Story 3.3b).
  - `[low]` `reject` EC: `firestore_rest.merge` với map rỗng — carried: helper test, không nơi nào gọi với map rỗng.
  - `[medium]` `patch` VG: Chủ hộ đọc/ghi `transactions`, `history`, `transfer_sides` ở vùng riêng của editor không có test — đã mở rộng test "refuses the owner reading or writing an editor zone": seed cả bốn collection, Chủ hộ bị từ chối `get`/`list` và tạo history/transfer side, editor được.
  - `[medium]` `patch` VG: sửa, xoá, khôi phục Quỹ riêng không có test Rules — đã thêm hàng `update-own-private-fund`, `delete-own-private-fund` (`PRIVATE_FUND_MANAGERS`, `locked_editor` bị từ chối) và ca khôi phục Quỹ riêng đã xoá 400 ngày.
  - `[maybe-false]` `defer` IA: giới hạn 20 tra cứu chỉ kiểm bằng số học của planner — carried: đã có trong `deferred`.
  - `[low]` `patch` IA: mỗi lần sửa đúng một mục history chỉ do planner bảo đảm — carried: dòng BH-2 lượt trước (đã sửa comment).
  - `[low]` `reject` IA: contract Emulator chỉ đăng nhập Chủ hộ; vai trò, khoá, vùng chỉ test bằng document viết tay — carried: dòng IA lượt trước.
  - `[false]` `reject` IA: trường lạ được giữ nhờ merge chứ không qua `extra` — intent ghi rõ "ghi merge nên trường lạ trên máy chủ không mất".
  - `[false]` `reject` IA: `before`/`after` của history khi xoá/khôi phục lấy từ entity chứ không từ máy chủ — intent định nghĩa là nội dung DTO của entity; ghi offline không đọc được máy chủ.
  - `[low]` `reject` IA: nhánh "lỗi đầu vào không ghi gì" của adapter Firestore không có test — `write()` trả `Err` của planner trước khi chạm Firestore; test thêm ít giá trị.
  - `[false]` `reject` IA: CK từ Quỹ của người khác trả `PermissionDenied` thay vì `InvalidData` — khớp dòng "TK riêng người khác" của bảng; Rules (`validSource`) cũng từ chối.
  - `[low]` `reject` IA: `edited_at` bằng bản lưu chỉ được test ở Rules — test Rules "update needs a later edited_at" phủ ca này; memory dùng `isAfter` (nghiêm ngặt) như Rules.
  - `[low]` `reject` IA: contract Emulator không chạy trong CI — carried: CI không có Android emulator; chạy ở bước Android trước PR theo AGENTS.md.

## Design Notes

**Vùng và bí danh** (`me` = membership của writer): `Owned(id)` → tra `AccountLookup`; không có → `NotFound`; `shared` → ID thật ở sổ chung; `private(me)` → "của mình"; `private(khác)` → `PermissionDenied`. `PrivateFundOf(me)` → `InvalidData`; `PrivateFundOf(m)` → `pf:m`. Thu/Chi: TK của mình → vùng riêng, còn lại sổ chung. CK: hai phía của mình → vùng riêng (ID thật); hai phía chung → sổ chung; trộn → sổ chung, phía của mình thành `pf:me`, và khi `create` thêm `private/me/transfer_sides/{txId}` `{id, side: source|dest, fund_id}`. Phí theo vùng của chính nó. `update`/`delete`/`restore`: vùng tính từ `after` phải bằng vùng của `before` và Quỹ sau `pf:` không đổi, nếu không → `InvalidData` (để `move_*`/`repin` cho Epic 6).

**Trường DTO** `transactions`: `id, kind, amount, currency, occurred_on (YYYY-MM-DD), occurred_at, account_id` (Thu/Chi: tài khoản; CK: nguồn), `to_account_id, category_id, note, tags, origin, fx_to_main, fee_of, to_amount, to_currency, to_fx_to_main, deleted_at` + giao thức. Trường không dùng ghi `null`. `accounts`: `id, name, type, initial_balance, currency, group_id, linked_account_id, include_in_total, hidden, deleted_at` + giao thức (vùng suy từ đường dẫn, không lưu `visibility`). `history`: `id, transaction_id, write_op, before, after` + giao thức (`before`/`after` = nội dung Giao dịch, không có trường giao thức). `transfer_sides`: `id, side, fund_id` + giao thức. `delete`/`restore` chỉ ghi merge `deleted_at` + trường giao thức.

**Giao thức trong Rules** (một hàm dùng chung): mọi ghi: `stampedNow()`, `updated_by == auth.uid`, `edited_at is timestamp` và ≤ `request.time + duration.value(5, 'm')` (áp cả `create` để máy lệch giờ không khoá document), `schema_version is int` ≥ `get(config/app).data.get('min_write_schema', 1)`. `create`: `write_op == 'create'`, `id == docId`, `created_by == auth.uid` (AD-13 sẽ nới khi có định kỳ), `deleted_at == null`. Đã có: `id/created_by/created_at` và `kind` (`.get('kind', null)`) không đổi, `schema_version` ≥ bản lưu, `write_op ∈ {update, delete, restore}`; gửi lại (`write_id`, `edited_at`, `write_op` trùng bản lưu) → nhận; `update`: còn sống và `edited_at >` bản lưu; `delete`: còn sống, chỉ đổi `deleted_at` + trường giao thức; `restore`: đã xoá, `request.time < resource.server_updated_at + 30 ngày` (`accounts`: không giới hạn), `deleted_at == null`. `transactions` sổ chung khi `create` hoặc khi trường đổi: `account_id`/`to_account_id` là `pf:{m}` (chỉ CK; nguồn `pf` phải là `membership_id` của người gọi; đích `pf:{m}` khác mình cần `memberships/{m}.status == 'active'`) hoặc `exists(accounts/{id})`; Thu/Chi không mang `pf:`. CK có phía `pf:` chỉ người tạo được `update/delete/restore`.

**Chi phí tra cứu** (khớp Rules; sửa cùng nhau): mỗi document 3 (`households/{hid}`, `members/{uid}`, `config/app`) + với `transactions` sổ chung khi `create`/đổi tham chiếu: 1 cho mỗi `account_id`/`to_account_id` là ID thật, 1 cho mỗi `pf:` đích không phải của mình. Batch = tổng các document (Firebase tính lần tra cứu theo từng thao tác của batch), ≤ 20; một document > 10 hoặc một operation > 20 → `InvalidData`. Xếp tham lam theo thứ tự, mỗi batch một `write_id`.

**Tạo trùng**: Rules đánh giá `set` lên document đã có là `update`, nên `create` lặp bị từ chối; writer kiểm "mọi write của batch là `create` và đều đã tồn tại" thì coi là thành công (cũng phủ lần outbox gửi lại sau này).

## Verification

**Commands:**
- `dart run build_runner build` -- expected: không lỗi.
- `dart format --output=none --set-exit-if-changed` trên mọi file `*.dart` đã theo dõi và file mới (chạy theo lô qua `xargs -n 100` trên Windows) -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt, gồm contract `memory/`.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` (sau `npm --prefix functions run lint` và `run build`) -- expected: đạt, gồm `ledger.test.ts`.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test/ledger_writer_contract_test.dart --flavor dev"` trên Android emulator -- expected: đạt.

## Auto Run Result

Status: done

**Tóm tắt:** thêm cổng ghi sổ duy nhất cho Epic 3. Port `LedgerWriter` (domain) nhận các `LedgerOperation` (bản chính + phí đi kèm). Một bộ lập kế hoạch thuần Dart chọn vùng (sổ chung hoặc `private/{membership_id}`), đặt bí danh `pf:`, thêm mục Lịch sử sửa (ID UUID v5 `history:{write_id}`) và `transfer_sides`, đóng dấu các trường AD-12 và chia batch theo chi phí tra cứu Rules (≤ 20, không tách operation). Có một DTO cho mỗi collection (`transactions`, `accounts`, `history`, `transfer_sides`), giữ trường lạ, và hai adapter dùng chung bộ lập kế hoạch: Firestore (commit không chờ; tạo trùng ID đã có thì coi là thành công) và memory (máy chủ giả kiểm giao thức như Rules). Rules mở các collection sổ ở sổ chung và vùng riêng với đủ giao thức ghi AD-12 và kiểm tham chiếu AD-4.

**File thay đổi:**
- `lib/domain/ledger/ledger_writer.dart` — `WriteOp`, `AccountLookup`, `TransactionChange`/`AccountChange`, `LedgerOperation`, `LedgerBatch`, port `LedgerWriter`.
- `lib/data/firestore/ledger_writer/ledger_fields.dart` — tên trường/collection, `ledgerSchemaVersion`, `serverTime`, `WriteStamp`, `FieldReader`, đường dẫn vùng.
- `lib/data/firestore/ledger_writer/{transaction,account,history,transfer_side}_dto.dart` — một DTO mỗi collection.
- `lib/data/firestore/ledger_writer/ledger_write_plan.dart` — `LedgerWritePlanner`: kiểm đầu vào, vùng/bí danh, bản ghi đi kèm, đóng dấu, chi phí, chia batch.
- `lib/data/firestore/ledger_writer/firestore_ledger_writer.dart` — adapter Firestore.
- `lib/data/memory/memory_ledger_writer.dart` — `MemoryLedgerServer` + `MemoryLedgerWriter`.
- `firestore.rules` — giao thức AD-12 dùng chung, `canRecord`, `transactions`/`history`/`accounts` ở sổ chung, vùng riêng `private/{mid}/…`; comment đầu file.
- `test/rules/ledger.test.ts` (41 test), `test/rules/roles.ts` (`PRIVATE_FUND_MANAGERS`), `test/rules/package.json` (`--test-concurrency=1`), `test/rules/firestore.test.ts` (đường chưa có rule).
- `test/contract/ledger_writer_contract.dart` (15 ca), `test/data/memory/memory_ledger_writer_test.dart`, `integration_test/ledger_writer_contract_test.dart`, `integration_test/support/firestore_rest.dart`, `test/data/firestore/ledger_writer/ledger_dtos_test.dart`, `ledger_write_plan_test.dart`, `test/support/ledger_fixtures.dart`.

**Review:** 36 phát hiện từ 4 lớp (Blind Hunter, Edge Case Hunter, Verification Gap, Intent Alignment): high 0, medium 8, low 23, false 3, maybe-false 2. Đã vá 9 nhóm: gửi lại chỉ được đổi `server_updated_at` (medium); `existsAfter` cho tham chiếu tài khoản (medium); writer đóng dấu `created_by`/`created_at` khi tạo và không ghi lại khi sửa (medium); sửa comment history; doc `AccountLookup` gồm tài khoản đã xoá; xoá `dataFromFirestore`; mọi update sổ chung đều tính chi phí tham chiếu; memory server đòi `edited_at` khi update; hai ca contract cho nhánh "bị từ chối nhưng đã có". Hoãn 2 mục (frontmatter `deferred`): mô hình chi phí tra cứu chưa kiểm được trên máy chủ thật (Emulator không áp giới hạn), và Rules cần `config/app` có sẵn trên dev/prod. Bác: các mục còn lại, lý do ghi từng dòng trong Review Triage Log.

**Đề xuất review tiếp:** `true` — đã vá 3 mục medium (0 high), cả ba ở Rules và planner. Rủi ro chưa kiểm được: Rules sổ (gửi lại, `existsAfter`, vùng riêng) và mô hình chi phí tra cứu chỉ chạy trên Emulator, mà Emulator không áp giới hạn 20 lần tra cứu; nên xem lại cùng lúc kiểm trên `dev`.

**Kiểm chứng:**
- `dart run build_runner build` đạt.
- `dart format --set-exit-if-changed` (theo lô `xargs -n 100`) exit 0.
- `flutter analyze`: No issues found.
- `dart run tool/check_imports.dart`: OK.
- `flutter test`: 1751 đạt, 1 skip có sẵn.
- `npm --prefix functions run lint` và `build` đạt.
- Trên Emulator: Functions 311/311 và Rules 205/205 (gồm `ledger.test.ts`).
- Contract trên Android emulator (`emulator-5554`) với Firestore và Auth Emulator: 15/15.
- Mọi dòng I/O Matrix đều có test đã chạy. Có thử tạm (đã xoá) để biết Emulator không áp giới hạn tra cứu.
- Chưa chạy toàn bộ `flutter test integration_test --flavor dev` (luồng dài `app_test.dart`). Story này không đổi UI; ở chế độ batch, pipeline chạy luồng này cuối epic trước khi mở PR.

**Rủi ro còn lại:**
- Mô hình chi phí tra cứu (3 mỗi document) giả định `exists()` và `get()` cùng một document được tính một lần; nếu không, batch đầy trên dev/prod sẽ bị từ chối (deferred, cần đo trên `dev`).
- Mọi lần ghi sổ cần `config/app` tồn tại (deferred).
- `created_by == auth.uid` khi tạo: Giao dịch định kỳ (AD-13) sẽ phải nới quy tắc này kèm `generated_by`.
- Chưa có provider/wiring: Story 3.3 nối `LedgerWriter` với `LedgerStore` (`AccountLookup`, bản lạc quan); Story 3.3b thêm outbox và phân loại lý do từ chối.
- `accepts_private_transfers`, `repin`, `move_out`/`move_in` để Epic 6.

### Lượt review tiếp theo (2026-11-30)

**Tóm tắt:** review lại toàn bộ diff từ `d013cfaa9242ff17633a0d21f66100d51185fc22` bằng 4 lớp (Blind Hunter, Edge Case Hunter, Verification Gap, Intent Alignment). Không có lỗi high; vá 2 lỗ hổng test medium ở Rules vùng riêng và 3 mục low.

**File thay đổi trong lượt này:**
- `test/rules/ledger.test.ts` — Chủ hộ bị từ chối đọc/ghi `transactions`, `history`, `transfer_sides` ở vùng riêng của editor (editor được); hàng `update-own-private-fund`, `delete-own-private-fund`; khôi phục Quỹ riêng đã xoá 400 ngày; test `kind` lạ khi tạo.
- `lib/data/firestore/ledger_writer/ledger_write_plan.dart` — thao tác khác `create` lấy `createdBy`/`createdAt` từ `before`.
- `lib/domain/ledger/ledger_writer.dart` — doc nói rõ điều trên.
- `lib/data/memory/memory_ledger_writer.dart` — doc `MemoryLedgerServer` liệt kê đủ các kiểm tra nó bỏ qua.
- `test/data/firestore/ledger_writer/ledger_write_plan_test.dart` — test "an update keeps the creator of before".

**Review:** 36 phát hiện — high 0, medium 2, low 26, false 6, maybe-false 2. Đã vá: 2 medium (test Rules vùng riêng của người khác cho mọi collection; test sửa/xoá/khôi phục Quỹ riêng), 3 low (test `validKind`, doc memory server, người tạo lấy từ `before`). Không hoãn mục mới (2 mục `deferred` cũ vẫn còn). Bác: các mục còn lại, lý do ở từng dòng trong Review Triage Log (gồm 14 dòng `carried` từ lượt trước).

**Đề xuất review tiếp:** `false` — lượt tiếp theo không vá mục high nào (đã vá 2 medium, 3 low); công việc đã hội tụ.

**Kiểm chứng:**
- `dart run build_runner build` đạt (0 output mới).
- `dart format --set-exit-if-changed` (theo lô `xargs -n 100`) exit 0.
- `flutter analyze`: No issues found.
- `dart run tool/check_imports.dart`: OK.
- `flutter test`: 1752 đạt, 1 skip có sẵn.
- `npm --prefix functions run lint` và `build` đạt.
- Trên Emulator: Functions 311/311, Rules 208/208 (thêm 3 test).
- Contract trên Android emulator (`emulator-5554`) với Firestore và Auth Emulator: 15/15.

**Rủi ro còn lại:** như lượt trước — mô hình chi phí tra cứu chưa đo trên máy chủ thật và `config/app` phải có trên dev/prod (đều trong `deferred`); `created_by == auth.uid` sẽ phải nới cho định kỳ (AD-13); wiring ở Story 3.3/3.3b; `pf:` của viewer, `accepts_private_transfers`, `repin`/`move_*` để Epic 6.
