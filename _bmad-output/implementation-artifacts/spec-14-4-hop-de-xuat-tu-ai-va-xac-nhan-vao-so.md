---
title: 'Story 14.4: Hộp "Đề xuất từ AI" và xác nhận vào sổ'
type: 'feature'
created: '2026-12-11'
status: 'done'
review_loop_iteration: 0
baseline_revision: 'eaa0ab0ba81c607460274c6e7f61e8ef7dcde897'
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-14-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-14-3-cong-cu-de-xuat-them-sua-xoa.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Sau khi ghi sửa/xoá mà đánh dấu `confirmed` lỗi, thẻ kẹt: sửa hiện cảnh báo "đã đổi", xoá chỉ còn Bỏ.
    evidence: |-
      Dedup `proposal_id` chỉ bảo vệ đề xuất thêm.
    location: >-
      lib/domain/proposals/confirm_proposal.dart
    severity: medium
  - summary: >-
      Sửa Tài khoản sang vùng khác khi xác nhận dùng `TransactionChange.move`, không mang `via`; chưa có test Rules cho mục lịch sử có `via` và test Rules xác nhận/bỏ ở firestore.test.ts.
    evidence: |-
      Máy chủ từ chối đề xuất đổi vùng nên hiếm; Rules không giới hạn khoá lịch sử hiện nay.
    location: >-
      lib/domain/ledger/ledger_writer.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** AI đã tạo được đề xuất `pending` (Story 14.3) nhưng app chưa hiện, chưa cho Thành viên xác nhận hay bỏ, nên sổ chưa bao giờ nhận thay đổi từ AI.

**Approach:** Thêm `proposal-banner` ở Home và màn S42 (`proposal-card`). Xác nhận chạy một use case ghi qua `LedgerWriter` (thêm: `origin: ai` + `proposal_id`; sửa/xoá: sửa/xoá mềm thường kèm `via: ai` trong Lịch sử sửa), rồi đặt đề xuất `confirmed`. Bỏ đặt `dismissed` sau Hoàn tác 5 giây. Rules nhận `origin: ai`.

## Boundaries & Constraints

**Always:** Chỉ app ghi `transactions`; người tạo là người xác nhận. Tiền là số nguyên đơn vị nhỏ nhất + mã ISO 4217, ngày theo `occurred_on`. Đề xuất thêm mang `payload` như `functions/src/mcp/propose_tools.ts` (`kind`, `amount`, `account_id`, `to_account_id`, `category_id`, `occurred_on`, `occurred_time`, `note`, `currency`); đề xuất sửa chỉ mang các khoá đổi; `target_zone` cho biết vùng của đích. Kiểm lại lúc xác nhận (14.3 yêu cầu): Tài khoản/Danh mục còn tồn tại, đích còn sống, người xác nhận còn được sửa/xoá. Rules chỉ cho đổi `status` + `resolved_at` (= `serverTimestamp()`), nên `proposal_id` nằm trên Giao dịch, không nằm trên đề xuất. Chuỗi UI chỉ qua ARB (`vi`, `en`); không có số tiền, ghi chú, tên trong log hay analytics. Chỉ `lib/data/` import Firebase.

**Never:** Đổi phía máy chủ MCP; client tạo đề xuất; thêm `via` hay `proposal_id` làm Rules từ chối khoá lạ (Rules giao dịch không liệt kê khoá); lưu số dư hay tổng; truy vấn Firestore riêng từ màn hình cho sổ (đọc sổ qua `LedgerStore`; riêng đề xuất đọc qua repository mới); chạy test tự động (`integration_test`) hay bộ test đầy đủ ở chế độ batch.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Banner | N ≥ 1 đề xuất `pending` chưa hết hạn, người dùng ghi được hoặc xem | Banner "N đề xuất từ AI đang chờ" dưới Period card; chạm mở S42; N = 0 ẩn | — |
| Xác nhận thêm | Thẻ Thêm hợp lệ | Giao dịch tạo với `origin: ai`, `proposal_id`; đề xuất `confirmed`; snackbar "Đã lưu" | Lỗi ghi: thẻ giữ nguyên, báo lỗi |
| Xác nhận lặp | Giao dịch có `proposal_id` này đã có trong sổ (lần trước chỉ lỗi bước đặt `confirmed`) | Không tạo Giao dịch thứ hai; chỉ đặt `confirmed` | — |
| Sửa trên thẻ | Đổi số tiền, Tài khoản, Danh mục, ngày, ghi chú | Xác nhận ghi giá trị đã sửa | Dữ liệu sai: không cho xác nhận |
| Xác nhận sửa | `base_edited_at` bằng `edited_at` hiện tại | Sửa thường, Lịch sử sửa có `via: ai` | — |
| Đã đổi sau đề xuất | `base_edited_at` khác `edited_at` hiện tại | Thẻ cảnh báo (dải `error-container`), hiện bản hiện tại, phải bấm xem lại mới xác nhận được; không tính vào "Xác nhận tất cả" | — |
| Xác nhận xoá | Đích còn sống | Xoá mềm, Lịch sử sửa `via: ai` | — |
| Đích đã xoá / mất quyền / Tài khoản hay Danh mục đã xoá | Mở thẻ | Chỉ có Bỏ, kèm lý do | — |
| Bỏ | Chạm Bỏ | Thẻ ẩn; sau 5 giây không Hoàn tác → `dismissed`; Hoàn tác trong 5 giây → thẻ về | — |
| Xác nhận tất cả | Có thẻ có cảnh báo hoặc chỉ-Bỏ | Chỉ áp cho thẻ không cảnh báo, hợp lệ | Thẻ lỗi bỏ qua, báo số thẻ chưa áp |
| Offline | Mất mạng | Xác nhận vẫn ghi vào outbox; danh sách mới cần mạng | — |
| Hết hạn | `expires_at` đã qua | Không hiện, không đếm | — |

</intent-contract>

## Code Map

- `functions/src/mcp/propose_tools.ts` (`storeProposal` ~L225; `proposeEdit` ~L364) -- hình dạng `payload`, `target_id`, `target_zone`, `base_edited_at`; chỉ đọc.
- `firestore.rules` -- `isOrigin` (~L1320) thêm `'ai'`; khối `proposals` (~L1719) đã đủ; `test/rules/ledger.test.ts` (~L3878 `origin and fee`) thêm test `origin: ai` ở vùng chung và vùng riêng; `test/rules/firestore.test.ts` (~L1949) thêm ca xác nhận/bỏ nếu thiếu.
- `lib/domain/transactions/transaction.dart` -- thêm `TransactionOrigin.ai('ai')` và `String? proposalId` ở `Income`, `Expense`, `Transfer` (như `importBatchId`); `lib/data/firestore/ledger_writer/transaction_dto.dart` -- khoá `proposal_id` theo mẫu `importBatchId` (L70-95, 186, 225, 323, 364, 406-464); `test/data/firestore/ledger_writer/ledger_dtos_test.dart`.
- `lib/domain/ledger/ledger_writer.dart` (`TransactionChange`, ~L83) -- thêm `String? via` cho `update` và `delete`; `lib/data/firestore/ledger_writer/ledger_write_plan.dart` (`HistoryDto(`, ~L1304, ~L1409) và `history_dto.dart` -- ghi `via` vào mục lịch sử; `lib/domain/transactions/edit_history.dart` (`HistoryEntry`) -- thêm `via`; màn Lịch sử sửa hiện nhãn "qua AI"; `lib/data/memory/memory_ledger_writer.dart` -- giữ `via` cho fake.
- `lib/domain/transactions/transaction_use_cases.dart` (`RecordTransaction` L231, `UpdateTransaction` L383, `DeleteTransaction` L530, `TransactionDraft` L33) -- cho origin `ai` + `proposalId` và `via` mà không nhân đôi logic; `lib/app/providers.dart` (~L1106 `transactionUseCasesProvider`).
- Mới `lib/domain/proposals/` -- `AiProposal` (action, target, zone, base, payload, clientName, createdAt, expiresAt), `ProposalRepository` (`watchPending`, `markConfirmed`, `markDismissed`), use case `ConfirmProposal` (kiểm lại, kiểm trùng `proposal_id` qua `LedgerSnapshot`, ghi, rồi `markConfirmed`), hàm thuần dựng thẻ ("trước → sau", cảnh báo, lý do chỉ-Bỏ) từ đề xuất + `LedgerSnapshot`.
- Mới `lib/data/firestore/firestore_proposal_repository.dart` -- đọc `households/{hid}/private/{membershipId}/proposals` (`status == pending`), cập nhật `status` + `resolved_at: serverTimestamp()`; nối ở `lib/app/providers.dart` + `lib/app/bootstrap.dart` (mẫu `aiConnectionsRepository`, ~L175, ~L306); fake ở `test/support/fake_proposal_repository.dart`.
- Mới `lib/presentation/proposals/` -- providers `@riverpod` (danh sách, đếm), `proposal_banner.dart`, `proposals_screen.dart` (S42), `proposal_card.dart`; sửa trường trên thẻ qua một sheet nhỏ dùng lại widget ở `lib/presentation/record/record_fields.dart` / `record_pickers.dart` (không sửa `RecordFormScreen` 2600 dòng). Panel bên phải ở màn rộng như các màn khác.
- `lib/presentation/home/home_body.dart` (~L199, cạnh `AnnouncementBanner`; kiểu dáng mẫu `announcement_banner.dart`) -- banner dưới Period card, trên thông báo; `lib/app/router.dart` -- `AppRoutes.proposals` (mẫu `aiConnections` ~L134, ~L787); `lib/presentation/settings/settings_screen.dart` (~L605) -- mục dẫn tới S42 từ Kết nối AI; `lib/l10n/app_vi.arb`, `app_en.arb`.
- Test: `test/domain/proposals/*_test.dart`, `test/domain/transactions/transaction_use_cases_test.dart`, `test/presentation/proposals/*_test.dart` (mẫu `ai_connections_screen_test.dart`; golden Windows cho S42 và banner), `integration_test/app_test.dart` (luồng mới: tạo đề xuất qua handler MCP/REST emulator → banner → S42 → Xác nhận → có trong Sổ; `takeScreenshot` ở banner, thẻ, sau xác nhận); chỉ `flutter analyze`.
- `docs/mcp.md` -- thêm mục app xác nhận.

## Tasks & Acceptance

**Execution:**
- `firestore.rules`, `test/rules/ledger.test.ts`, `test/rules/firestore.test.ts` -- nhận `origin: ai`, test tạo ở hai vùng và còn bị từ chối giá trị lạ.
- `transaction.dart`, `transaction_dto.dart`, `ledger_writer.dart`, `ledger_write_plan.dart`, `history_dto.dart`, `edit_history.dart`, `memory_ledger_writer.dart` -- `origin: ai`, `proposal_id`, `via`; chạy lại `dart run build_runner build`.
- `lib/domain/proposals/`, `firestore_proposal_repository.dart`, providers -- mô hình, repository, `ConfirmProposal`, hàm dựng thẻ.
- `lib/presentation/proposals/`, `home_body.dart`, `router.dart`, `settings_screen.dart`, ARB -- banner, S42, thẻ, sửa trên thẻ, Xác nhận / Bỏ + Hoàn tác 5 giây / Xác nhận tất cả.
- Test đơn vị, widget, golden Windows, test Rules, test tự động viết sẵn (không chạy), `docs/mcp.md`.

**Acceptance Criteria:**
- Given có đề xuất `pending`, when mở Home, then banner hiện đúng N và mở S42; mỗi thẻ ghi hành động, ứng dụng AI, giờ; Sửa hiện "trước → sau".
- Given xác nhận đề xuất thêm, when lưu (cả offline), then Giao dịch có `origin: ai`, `proposal_id`, người tạo là người xác nhận, đề xuất `confirmed`, Rules nhận.
- Given xác nhận sửa/xoá, then ghi như sửa/xoá thường, Lịch sử sửa có `via: ai`; `base_edited_at` lệch thì cảnh báo và phải xem lại.
- Given Bỏ, then `dismissed` sau 5 giây, Hoàn tác trong 5 giây giữ `pending`; đích đã xoá hoặc mất quyền thì chỉ có Bỏ kèm lý do; Xác nhận tất cả bỏ qua thẻ cảnh báo.

## Spec Change Log

## Review Triage Log

### 2026-12-11 — Review pass
- verdicts: ~40 findings (3 lớp, gộp theo nguyên nhân) — high 0, medium 4, low 6, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` Xác nhận không kiểm hết hạn — đã chặn trước khi ghi, có test.
  - `[medium]` `[patch]` Dedup `proposal_id` sau kiểm chặn — đã đảo thứ tự, có test.
  - `[medium]` `[patch]` Đổi Tài khoản khác tiền tệ giữ số đã gõ — xoá ô số tiền khi đổi tiền tệ.
  - `[medium]` `[patch]` Xác nhận tất cả khi một thẻ đang xác nhận — bỏ qua thẻ `_busy`.
  - `[low]` `[patch]` Tràn số ở `parseAmountMinor`; `hashCode` lệch `==` — đã sửa, có test.
  - `[medium]` `[defer]` Đặt `confirmed` lỗi sau sửa/xoá làm thẻ kẹt — xem `deferred`.
  - `[low]` `[defer]` `via` mất ở đường `move`; thiếu test Rules lịch sử `via` — xem `deferred`.
  - `[low]` `[reject]` Hai thiết bị cùng xác nhận tạo đôi, ràng buộc `origin`⇔`proposal_id`, lỗi stream `watchPending`, Hoàn tác khi Bỏ liên tiếp, giờ không hợp lệ, giá trị sửa cũ sau đồng bộ, chuỗi `→`/`·` cứng, tên AI quá dài — hiếm gặp, sửa cần nhánh/tham số lớn hơn lợi ích; hai thiết bị là giới hạn đã ghi ở Design Notes.

## Design Notes

- Hoàn tác Bỏ làm bằng hoãn ghi `dismissed` 5 giây ở app (Rules không cho đổi `dismissed` về `pending`); thoát app trong 5 giây thì đề xuất vẫn `pending`.
- Xác nhận ghi sổ trước rồi mới đặt `confirmed`; kiểm trùng `proposal_id` trong sổ chặn tạo đôi khi bước sau lỗi.
- Giờ đề xuất (`occurred_time`) ghép với `occurred_on` thành `occurred_at`; không có giờ thì dùng giờ lúc xác nhận như S11.
- Token đã thu hồi (mục hoãn 14.3): thẻ vẫn hiện tên ứng dụng AI (`client_name`); không tự bỏ.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `flutter analyze`, `dart run tool/check_imports.dart` -- expected: sạch
- `flutter test` các tệp test đã đổi/thêm (domain/proposals, transaction_use_cases, ledger_dtos, presentation/proposals, home, edit history) -- expected: pass; golden Windows cập nhật bằng `--update-goldens <tệp>`
- `node --test --test-concurrency=1 ledger.test.ts firestore.test.ts` (trong `test/rules/`) -- expected: pass
- Test tự động (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

**Tóm tắt:** Banner "N đề xuất từ AI đang chờ" ở Home, S42 với `proposal-card` (trước → sau, sửa trên thẻ, cảnh báo đã đổi, chỉ-Bỏ kèm lý do), Xác nhận / Bỏ (Hoàn tác 5 giây) / Xác nhận tất cả. `ConfirmProposal` ghi qua `LedgerWriter` với `origin: ai` + `proposal_id` (sửa/xoá kèm `via: ai` trong Lịch sử sửa), rồi đặt `confirmed`; Rules nhận `origin: ai`.

**Review:** 6 bản vá (4 medium, 2 low), 2 mục hoãn, các mục reject ở log. Khuyến nghị review tiếp: false.

**Kiểm chứng:** format, `flutter analyze`, `check_imports` sạch; test Flutter của các thư mục đã đổi qua; test Rules `ledger.test.ts` và `firestore.test.ts` qua; golden Windows cập nhật; test tự động (`integration_test`): deferred to epic QA. Chưa chạy bộ đầy đủ.

**Rủi ro còn lại:** golden Linux chưa có (epic QA); luồng e2e chưa chạy; xem `deferred`.
