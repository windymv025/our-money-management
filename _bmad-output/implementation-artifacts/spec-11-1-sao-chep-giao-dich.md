---
title: 'Story 11.1: Sao chép Giao dịch'
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: '8fc319cfbda7ebb51e54f38a01f74a535e7c793b'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-11-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Khoản lặp lại không đều (đổ xăng) phải nhập lại từ đầu; thanh trên của S12 chưa có nút "Sao chép Giao dịch" (Story 4.17 chừa chỗ cho story này).

**Approach:** Thêm nút icon `content_copy` ở thanh trên S12 mở menu "Giữ ngày gốc" / "Lấy hôm nay"; chọn xong S11 mở như Giao dịch mới, điền sẵn các trường của gốc, chưa lưu; khi lưu là Giao dịch độc lập có `origin: copy`, người tạo là người sao chép.

## Boundaries & Constraints

**Always:**
- Nút chỉ cho thành viên có quyền ghi (`HouseholdPermission.recordTransactions`); Người xem không thấy. Nút hiện cả khi người ghi không sửa được Giao dịch đó (`canChangeTransaction` false, vì Quỹ riêng của người khác): sao chép vẫn được, Sửa/Xoá vẫn ẩn như cũ. Không có nút cho khoản phí chuyển khoản (`origin: fee`) và điều chỉnh số dư (`origin: adjustment`).
- Route `AppRoutes.newTransaction(kind, copyOfId:, keepDate:)` = `?copy=<id>&keepDate=1`; trên màn rộng mở `RecordFormPanel` với cùng tham số (`openCopyForm`, cạnh `openEditForm`). Bản nháp trên máy không được mở thay form sao chép.
- Trường chép: loại, số tiền, Danh mục, Tài khoản tiền (hai phía chuyển khoản), ghi chú, Tag, phí chuyển khoản còn sống (số + Danh mục), số tiền nhận của chuyển khoản khác tiền tệ. Mỗi trường chỉ giữ khi Giao dịch mới được dùng nó (`pickableAccount`, `offersCategory`), không thì để trống. Tỷ giá không chép (lấy tỷ giá hiện hành). "Giữ ngày gốc": ngày và giờ-phút gốc; "Lấy hôm nay": ngày giờ hiện tại.
- Phía Quỹ riêng (`PrivateFundOf`) của gốc, kể cả `toMemberFund`, để trống cho người sao chép chọn lại Tài khoản tiền.
- Bản sao không mang ảnh, Lịch sử sửa, liên kết định kỳ (`ruleId`…), Trả góp, `importBatchId`. Lưu qua `RecordTransaction`/`RecordTransfer` với `origin: copy` (thêm `origin` vào `TransactionDraft` và `TransferDraft`, mặc định `normal`); không bao giờ đổi `kind`. Gốc đã xoá hoặc không còn: form mở trống như Giao dịch mới.
- ARB `vi`/`en`; icon `Symbols.content_copy_rounded`; không log số tiền hay tên.

**Never:** chạy `flutter test integration_test`/`flutter drive`/full suite; golden Linux; sửa Rules (`copy` đã hợp lệ trong `isOrigin`); sao chép nhiều Giao dịch cùng lúc (Story 11.2); ảnh (Story 11.4).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Giữ ngày gốc | Chi 50.000 ngày 03/12 | S11 mở trên ngày 03/12 với số tiền, Danh mục, Tài khoản, ghi chú, Tag; chưa có Giao dịch mới | — |
| Lấy hôm nay | Cùng gốc | Ngày giờ hiện tại, các trường khác như trên | — |
| Lưu bản sao | Bấm Lưu | Giao dịch mới ID mới, `origin: copy`, người tạo là người sao chép; gốc không đổi | Lỗi ghi hiện như form thường |
| Gốc có thứ không chép | Gốc là Chi Trả góp hoặc từ quy tắc định kỳ | Bản sao không có kế hoạch Trả góp, `ruleId` | — |
| Chuyển khoản vào Quỹ riêng người khác | Đích là `PrivateFundOf` | Đích để trống, "Lưu" tắt tới khi chọn Đích | — |
| Tài khoản gốc không còn dùng được | Đã xoá/ẩn | Tài khoản để trống | "Lưu" tắt tới khi chọn |
| Người xem | Không có quyền ghi | Không có nút sao chép | — |
| Khoản phí / điều chỉnh | `origin` là `fee` hoặc `adjustment` | Không có nút sao chép | — |

</intent-contract>

## Code Map

- `lib/presentation/book/transaction_detail.dart` L558–710 `TransactionDetailActions` -- thêm nút sao chép + menu; hiện sao chép riêng với Sửa/Xoá.
- `lib/presentation/record/record_form_screen.dart` L136 widget, L534 `_initialize`, L~813 `_initializeEdit` (mẫu), `_save` L~1580–1700 (truyền `origin`) -- thêm `copyOfId`, `copyKeepDate`, `_initializeFromCopy`, tiêu đề.
- `lib/presentation/record/open_record_form.dart` -- `openCopyForm`, `RecordFormPanel` nhận tham số copy.
- `lib/app/router.dart` L296 `newTransaction`, L597 route -- query `copy`, `keepDate`.
- `lib/domain/transactions/transaction_use_cases.dart` L32 `TransactionDraft`, L221 `RecordTransaction`; `transfer_use_cases.dart` L44 `TransferDraft`, L324 -- `origin`.
- `lib/l10n/app_vi.arb`, `app_en.arb` (~L2940 / L580) -- chuỗi mới.
- Test mẫu: `test/presentation/book/transaction_detail_test.dart` (L286, L908), `test/presentation/record/record_edit_test.dart`, `test/domain/transactions/*`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/transactions/*` -- `origin` trong hai draft, ghi vào Giao dịch -- đánh dấu `copy`.
- `lib/app/router.dart`, `lib/presentation/record/*` -- route, `openCopyForm`, `_initializeFromCopy`, tiêu đề "Sao chép Giao dịch".
- `lib/presentation/book/transaction_detail.dart` -- nút `content_copy` và menu hai lựa chọn.
- `lib/l10n/*.arb` -- `transactionDetailCopy`, `transactionCopyKeepDate`, `transactionCopyToday`, `recordCopyTitle`.
- Test: domain (origin copy), `test/presentation/record/record_copy_test.dart` (mọi dòng I/O Matrix), `transaction_detail_test.dart` (nút, quyền, menu); `integration_test/app_test.dart` thêm bước sao chép có `takeScreenshot`, chỉ `flutter analyze`.

**Acceptance Criteria:**
- Given S12 của Giao dịch thấy được và người dùng có quyền ghi, when chọn Sao chép › "Giữ ngày gốc" hoặc "Lấy hôm nay", then S11 mở với mọi trường đã chép, chưa lưu tới khi bấm Lưu; lưu rồi là Giao dịch độc lập, người tạo là người sao chép; Người xem không có lựa chọn này.
- Given gốc có ảnh, Lịch sử sửa, liên kết định kỳ hoặc Trả góp, when sao chép, then bản sao không mang các thứ đó.
- Given gốc là Chuyển khoản vào/ra Quỹ riêng của người khác, when sao chép, then phía Quỹ riêng để trống để chọn lại Tài khoản tiền.

## Spec Change Log

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: 3 layers (intent-alignment skipped), about 25 findings — high 0, medium 3, low 4, false 3
- findings:
  - `[medium]` `patch` copy form wrote/cleared the device draft of a new transaction — guarded `_persistDraft`/`_clearDraft` for copies; test added
  - `[medium]` `patch` kind tab changed after copy still saved `origin: copy` — `_copiedKind` must equal `_kind`; test added
  - `[medium]` `patch` untested: menu to `keepDate`, route query, adjustment, deleted source, transfer fee/to_amount, time, expanded panel — tests added
  - `[false]` `reject` amount currency vs account — picking an account re-syncs `_amount.currency` (record_form_screen.dart ~L1297)
  - `[false]` `reject` own private fund blanked — a pinned own fund is `Owned`; `PrivateFundOf` is only an alias
  - `[low]` `reject` focus return after copy, kind passed as expense in route, category picker auto-open, en ARB descriptions, spec line anchors — cosmetic

## Design Notes

`origin: copy` đã có trong enum, DTO và Rules; story này chỉ bắt đầu ghi giá trị đó. Ảnh chưa tồn tại trước Story 11.4 nên "không mang ảnh" đúng sẵn: form chép không có trường ảnh.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- không file nào đổi
- `flutter analyze` -- không lỗi
- `dart run tool/check_imports.dart` -- pass
- `flutter test` chỉ các file test đã đổi/thêm -- pass
- `flutter test integration_test` -- deferred to epic QA

## Auto Run Result

Status: done. Copy menu on S12, S11 prefilled from the source, saved with `origin: copy`. Review patches: 3 groups; rejects recorded above. Verification: analyze, format, check_imports and touched flutter tests pass; integration tests deferred to epic QA.
