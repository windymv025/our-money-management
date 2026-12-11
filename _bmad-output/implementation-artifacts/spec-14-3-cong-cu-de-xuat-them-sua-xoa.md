---
title: 'Story 14.3: Công cụ đề xuất thêm, sửa, xoá'
type: 'feature'
created: '2026-12-11'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
baseline_revision: '2589f52c243e5c0c0ae33b8b2676f90c30181f0b'
context:
  - '{project-root}/_bmad-output/planning-artifacts/epics.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Thu hồi token không đóng các đề xuất `pending` do token đó tạo; Thành viên vẫn thấy và có thể xác nhận chúng.
    evidence: |-
      Story 14.4 nên hiện tên ứng dụng AI trên thẻ đề xuất; cân nhắc đánh dấu hoặc tự bỏ đề xuất của token đã thu hồi.
    location: >-
      functions/src/commands/mcp_tokens.ts
    severity: low
  - summary: >-
      Chỉ mục nhóm bộ sưu tập `proposals` và hàm `expireProposals` chưa có test nào ngoài Emulator (Emulator không đòi chỉ mục).
    evidence: |-
      Sau khi deploy `dev`, kiểm lần chạy đầu của `expireProposals` trong log; thiếu chỉ mục thì truy vấn trả FAILED_PRECONDITION.
    location: >-
      firestore.indexes.json
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Claude đọc được sổ (Story 14.2) nhưng chưa đề xuất được Giao dịch mới, sửa hay xoá, nên người dùng chưa ghi sổ bằng lời nói chuyện được.

**Approach:** Thêm ba công cụ `propose_transaction`, `propose_edit`, `propose_delete` vào máy chủ MCP cho Chủ hộ và Người ghi (không tạm khoá). Máy chủ kiểm đề xuất rồi chỉ tạo `private/{membership_id}/proposals/{uuid v7}` `pending`, hết hạn sau 7 ngày; Rules cho chủ vùng riêng đọc và chỉ đổi `status`/`resolved_at`; một job theo lịch đặt `expired`; mỗi đề xuất một dòng `audit_log`.

## Boundaries & Constraints

**Always:** Máy chủ không bao giờ ghi `transactions`. Kiểm: ID tham chiếu tồn tại, chưa xoá và người đó được dùng (Tài khoản chung hoặc Quỹ riêng của chính họ); số tiền nguyên khác 0 (Chuyển khoản > 0); tiền tệ lấy từ Tài khoản tiền; Danh mục đúng loại Thu/Chi; Chuyển khoản không Danh mục, hai Tài khoản khác nhau cùng tiền tệ. Sửa/xoá: Giao dịch đích còn sống và người đó được sửa/xoá trong app (FR-5, FR-13); lưu `base_edited_at`. Tối đa 100 đề xuất `pending` (chỉnh ở `config/app.mcp_max_pending_proposals`). Audit và log không có số tiền, ghi chú, tên.

**Never:** Phí Chuyển khoản, Trả góp, định kỳ, tách, ảnh, điều chỉnh số dư (từ chối, nói bản đầu chưa hỗ trợ); Chuyển khoản khác tiền tệ; client tạo hay xoá đề xuất; UI hay use case xác nhận trong app (Story 14.4); `origin: ai` trong Rules (Story 14.4).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đề xuất hợp lệ | Chủ hộ/Người ghi, dữ liệu đúng | Tạo đề xuất `pending`, `expires_at` +7 ngày, trả ID và câu "chờ xác nhận trong app" | — |
| Dữ liệu sai | ID lạ, Tài khoản ẩn/của người khác, số 0, Danh mục sai loại, Chuyển khoản có Danh mục/khác tiền tệ | Lỗi công cụ nêu lý do, không tạo gì | Không lộ dữ liệu |
| Sửa/xoá đích không hợp lệ | Không tồn tại, đã xoá, vùng riêng người khác, điều chỉnh/phí, Chuyển khoản vào Quỹ riêng người khác | Từ chối kèm lý do | — |
| Tính năng chưa hỗ trợ | `fee`, `installment`, `recurring`, `splits`, `photos`, `attachments`, `balance_adjustment` | Từ chối, nói bản đầu chưa hỗ trợ | — |
| Đủ 100 `pending` | Đề xuất thêm | Từ chối | — |
| Người xem / Người ghi tạm khoá | Liệt kê hoặc gọi | Không có công cụ `propose_*` | — |

</intent-contract>

## Code Map

- `functions/src/mcp/propose_tools.ts` -- kiểm và lưu đề xuất (`proposeTransaction`, `proposeEdit`, `proposeDelete`), batch đề xuất + audit.
- `functions/src/mcp/server.ts` -- đăng ký ba công cụ khi `hasPermission(access, 'record_transactions')`; schema liệt kê các trường chưa hỗ trợ để SDK không bỏ chúng.
- `functions/src/mcp/auth.ts` -- `McpContext` thêm `maxPendingProposals`, `clientName`.
- `functions/src/commands/expire_proposals.ts` -- job `every 60 minutes` đặt `expired`; chỉ mục nhóm bộ sưu tập ở `firestore.indexes.json`.
- `firestore.rules` -- `private/{membershipId}/proposals`; `functions/src/commands/end_membership.ts` thêm `proposals` vào vùng riêng bị dọn.
- Test: `functions/test/mcp_server.test.ts`, `functions/test/expire_proposals.test.ts`, `test/rules/firestore.test.ts`. Tài liệu: `docs/mcp.md`.
- Dùng lại: `functions/src/command/household_access.ts` (`hasPermission`), `audit_log.ts`, `read_tools.ts` (`dayNumber`).

## Tasks & Acceptance

**Execution:**
- `functions/src/mcp/propose_tools.ts`, `server.ts`, `auth.ts` -- ba công cụ đề xuất và kiểm theo vai trò.
- `functions/src/commands/expire_proposals.ts`, `src/index.ts`, `firestore.indexes.json` -- job hết hạn.
- `firestore.rules`, `end_membership.ts`, `test/rules/firestore.test.ts` -- Rules và test Rules.
- `functions/test/*`, `docs/mcp.md` -- test và tài liệu.

**Acceptance Criteria:**
- Given Người ghi hoặc Chủ hộ, when AI gọi `propose_transaction` hợp lệ, then có đề xuất `pending` hết hạn sau 7 ngày, không có Giao dịch nào được ghi, một dòng `audit_log` không số tiền.
- Given dữ liệu sai hoặc đích không sửa được, when gọi, then từ chối với lý do; hợp lệ thì lưu `base_edited_at`.
- Given tính năng chưa hỗ trợ hoặc đã có 100 `pending`, then từ chối.
- Given Rules, then chỉ chủ vùng riêng đọc, client không tạo, chỉ đổi `status` sang `confirmed|dismissed` và `resolved_at`; job đặt `expired`.

## Spec Change Log

## Review Triage Log

### 2026-12-11 — Review pass
- verdicts: 36 findings — high 0, medium 3, low 8, false 4, maybe-false 0 (+ nhiều mục lặp giữa các lớp, gộp theo nguyên nhân)
- findings:
  - `[medium]` `[patch]` Job hết hạn ghi đè đề xuất vừa được xác nhận giữa lúc truy vấn và commit (blind, edge) — mỗi đề xuất kiểm lại trong giao dịch riêng; có test.
  - `[medium]` `[patch]` Rules cho xác nhận đề xuất đã quá `expires_at` nhưng job chưa chạy (blind, edge) — thêm `expires_at > request.time`; có test Rules.
  - `[medium]` `[patch]` Sửa `account_id` sang vùng khác (chung ↔ Quỹ riêng) mà payload không mang thông tin vùng (edge) — từ chối, nói chưa hỗ trợ chuyển vùng; có test.
  - `[low]` `[patch]` Kiểm số tiền lưu sẵn khi chỉ sửa ghi chú (edge) — chỉ kiểm khi `amount` đổi.
  - `[low]` `[patch]` Thiếu test `client_name`, ngưỡng `mcp_max_pending_proposals`, `time: null`, giao dịch `moved`, nhiều vòng job (verification-gap, blind) — thêm test.
  - `[low]` `[patch]` Tài liệu thiếu lịch job, chỉ mục, khoá `config/app`, việc app phải kiểm lại khi xác nhận (blind) — cập nhật `docs/mcp.md`.
  - `[low]` `[defer]` Thu hồi token không đóng đề xuất đang chờ; chỉ mục/job chỉ kiểm được sau deploy (blind, verification-gap) — xem `deferred`.
  - `[low]` `[reject]` Đếm `pending` không nguyên tử, vượt 100 khi gọi song song (blind, edge) — đã ghi ở Design Notes là giới hạn mềm; sửa cần bộ đếm hoặc giao dịch tốn kém hơn lợi ích.
  - `[low]` `[reject]` Tham số lạ bị SDK bỏ im lặng, số âm cho Thu/Chi, tính lại `fx`, kiểm lại đích không đổi, `base_edited_at` null (blind, edge) — AC cho phép số nguyên khác 0; mọi giao dịch có `edited_at` theo giao thức ghi; sửa cần nhánh lớn hơn lợi ích.
  - `[false]` `[reject]` Người ghi sửa giao dịch chung của người khác không có Quỹ riêng bị cấm (edge) — Rules cho mọi Người ghi sửa giao dịch chung; chỉ Chuyển khoản có `pf:` mới giới hạn theo người tạo, đã làm.
  - `[false]` `[reject]` Phải từ chối sửa giao dịch định kỳ/Trả góp (edge) — AC chỉ cấm AI đề xuất tạo các thứ đó; app vẫn cho sửa giao dịch lặp.
  - `[false]` `[reject]` Thông điệp tiếng Việt lẫn tiếng Anh (blind) — AC đòi đúng câu "chờ xác nhận trong app".

## Design Notes

- Số tiền cho phép âm với Thu/Chi (như Rules), Chuyển khoản phải dương. Giờ lưu `occurred_time` (`HH:MM`) trong `payload`; app ở Story 14.4 ghép với `occurred_on`.
- Đếm `pending` bằng `count()` trước khi ghi, nên hai đề xuất song song có thể vượt ngưỡng một chút; chấp nhận vì ngưỡng là giới hạn mềm.
- Đề xuất quá hạn nhưng job chưa chạy vẫn tính vào 100; job chạy mỗi giờ.

## Auto Run Result

Status: done

**Tóm tắt:** `propose_transaction`, `propose_edit`, `propose_delete` cho Chủ hộ và Người ghi (không tạm khoá): kiểm ID, quyền dùng Tài khoản (chung hoặc Quỹ riêng của chính mình), số tiền, tiền tệ, loại Danh mục, Chuyển khoản; từ chối các tính năng chưa hỗ trợ; tối đa 100 `pending`; lưu `pending` hết hạn +7 ngày ở `private/{membership_id}/proposals` kèm `base_edited_at`; mỗi đề xuất một dòng `audit_log`. Rules cho chủ vùng đọc và chỉ đổi `status`/`resolved_at` trước hạn; job `expireProposals` hằng giờ; `proposals` được dọn khi rời Hộ.

**Tệp chính:** `functions/src/mcp/{propose_tools,server,auth,read_tools}.ts`; `functions/src/commands/{expire_proposals,end_membership}.ts`; `functions/src/{index,command/logger}.ts`; `firestore.rules`; `firestore.indexes.json`; test trong `functions/test/` và `test/rules/firestore.test.ts`; `docs/mcp.md`.

**Review:** 6 bản vá (3 medium: job ghi đè xác nhận, Rules cho xác nhận quá hạn, đổi vùng khi sửa Tài khoản; 3 low), 2 mục hoãn, các mục reject ghi ở log. Khuyến nghị review tiếp: false.

**Kiểm chứng:** `npm --prefix functions run lint` sạch; `node --test --test-concurrency=1 test/mcp_server.test.ts test/expire_proposals.test.ts` 40 test qua; `firestore.test.ts` (Rules) qua; test tự động (`integration_test`): deferred to epic QA. Chưa chạy bộ test đầy đủ (script chạy sau).

**Rủi ro còn lại:** chỉ mục nhóm bộ sưu tập và job chỉ kiểm được sau deploy `dev`; `origin: ai` trong Rules thuộc Story 14.4; Story 14.4 phải kiểm lại đề xuất khi xác nhận.

## Verification

**Commands:**
- `npm --prefix functions run lint` -- expected: sạch
- `node --test --test-concurrency=1 test/mcp_server.test.ts test/expire_proposals.test.ts` (trong `functions/`) -- expected: pass
- `node --test --test-concurrency=1 firestore.test.ts` (trong `test/rules/`) -- expected: pass
- Test tự động (`integration_test`) -- deferred to epic QA
