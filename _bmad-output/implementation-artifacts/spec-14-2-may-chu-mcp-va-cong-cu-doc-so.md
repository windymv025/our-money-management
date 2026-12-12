---
title: 'Story 14.2: Máy chủ MCP và công cụ đọc sổ'
type: 'feature'
created: '2026-12-11'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
baseline_revision: 'ae882e7679d88d4addf926ca2bdf7d4e79041969'
context:
  - '{project-root}/_bmad-output/planning-artifacts/epics.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Mỗi request MCP (kể cả initialize, tools/list) tốn một lượt trong ngưỡng 60 lần/phút, và cửa sổ cố định cho phép burst gấp đôi quanh ranh giới phút.
    evidence: |-
      Máy khách không giữ phiên nên một lần hỏi có thể tốn ~3 lượt. Chỉnh ngưỡng qua `config/app.mcp_rate_limit_per_minute`; chỉ đếm `tools/call` cần đọc thân JSON-RPC trước.
    location: >-
      functions/src/mcp/rate_limit.ts
    severity: low
  - summary: >-
      Request sai token không bị giới hạn tần suất, và function chưa đặt `maxInstances`; mỗi lần ghi `rate_count` cùng một tài liệu token có thể tranh chấp khi AI gọi song song.
    evidence: |-
      Cần quyết định chi phí/độ chống lạm dụng (giới hạn theo IP hoặc toàn cục, đếm phân mảnh) cùng Story 14.5 khi hạ tầng `run.app` được kiểm.
    location: >-
      functions/src/commands/mcp.ts
    severity: medium
  - summary: >-
      Log lỗi công cụ không có mã lỗi; chưa test các trường đầu ra phụ (`to_amount`, `tags`, nhãn Quỹ riêng của chính mình) và `last_used_at`.
    evidence: |-
      Thêm trường `error_code` an toàn vào `McpLogEntry` và các khẳng định hình dạng đầu ra khi có thời gian.
    location: >-
      functions/test/mcp_server.test.ts
    severity: low
---

<intent-contract>

## Intent

**Problem:** Mã kết nối AI (Story 14.1) chưa dùng được vì chưa có máy chủ MCP: Claude không đọc được Tài khoản tiền, Danh mục và Giao dịch của Thành viên.

**Approach:** Thêm HTTP function `mcp` (asia-southeast1, `@modelcontextprotocol/sdk` 1.32.2, Streamable HTTP không giữ phiên, JSON) xác thực bằng mã `om_pat_…`, kiểm lại Thành viên mỗi request, giới hạn tần suất theo token, và ba công cụ đọc `list_accounts`, `list_categories`, `list_transactions`; kèm `docs/mcp.md`.

## Boundaries & Constraints

**Always:** Token chỉ so qua HMAC (`MCP_TOKEN_PEPPER`), so sánh thời gian hằng, không bao giờ vào log. Mỗi request kiểm: token còn hạn và chưa thu hồi; `members/{uid}` `active` và đúng `membership_id`; Hộ chưa xoá; `users/{uid}` không có `deleted_at`; `settings/integrations.mcp_enabled == true`; `config/app.mcp_enabled` không phải `false` (công tắc khẩn cấp; thiếu trường = bật). Vai trò đọc lại mỗi request. Chỉ đọc sổ chung và `private/{membership_id}` của chính token; bỏ `deleted_at`, Lịch sử sửa, bản ghi hệ thống; không Số dư. Tiền là số nguyên đơn vị nhỏ + ISO 4217; ngày theo `occurred_on`. Log chỉ có `token_id`, công cụ, số dòng, kết quả, thời gian. Ngưỡng tần suất đọc từ `config/app.mcp_rate_limit_per_minute` (mặc định 60).

**Never:** Công cụ `propose_*` (Story 14.3), OAuth (14.5), App Check cho `mcp`, CORS, đọc vùng riêng người khác, ghi vào sổ.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Không/sai/hết hạn/thu hồi token | Header thiếu hoặc token không hợp lệ | 401 + `WWW-Authenticate: Bearer` | Không log token |
| Thành viên hết `active`, Hộ xoá, tài khoản xoá, công tắc tắt | Token hợp lệ | 403 với lý do rõ ràng | — |
| `list_accounts` | Token hợp lệ | Tài khoản tiền chung và Quỹ riêng của chính người đó, chưa xoá, kèm ID, không Số dư | — |
| `list_categories` | Token hợp lệ | Danh mục chưa ẩn, chưa xoá, hai cấp (`parent_id`) kèm ID | — |
| `list_transactions` | `from`,`to` ≤ 366 ngày, `cursor`, `filter` | Giao dịch sổ chung + vùng riêng của chính người đó theo `occurred_on`, ≤ 500 dòng/trang, `next_cursor` | Khoảng sai/quá 366 ngày: lỗi công cụ |
| Chuyển khoản tới `pf:` của người khác | Alias người khác | Nhãn "Quỹ riêng của <tên>", không đọc vùng người khác | — |
| Người xem / Người ghi tạm khoá | Liệt kê công cụ | Chỉ ba công cụ đọc | — |
| Quá ngưỡng | > 60 lần/phút/token | Lỗi giới hạn tần suất (HTTP 429) | — |

</intent-contract>

## Code Map

- `functions/src/mcp/auth.ts` -- tìm token theo HMAC, kiểm Thành viên/Hộ/tài khoản/công tắc, trả ngữ cảnh.
- `functions/src/mcp/rate_limit.ts` -- đếm theo phút trên `mcp_tokens/{id}` (giao dịch Firestore).
- `functions/src/mcp/read_tools.ts` -- đọc Tài khoản, Danh mục, Giao dịch bằng Admin SDK.
- `functions/src/mcp/server.ts` -- `McpServer` mỗi request, đăng ký công cụ theo vai trò, log.
- `functions/src/mcp/handler.ts` và `functions/src/commands/mcp.ts` -- handler HTTP và `onRequest`.
- `functions/src/index.ts` -- export `mcp`.
- `functions/test/mcp_server.test.ts` -- test bằng client SDK qua HTTP, Firestore Emulator.
- `docs/mcp.md` -- hướng dẫn nối Claude Code và Claude Desktop.
- `functions/src/command/household_access.ts` -- `accessOf`, `hasPermission` (dùng lại). `functions/src/commands/mcp_token_store.ts` -- `hashMcpToken`, `MCP_TOKEN_PEPPER` (dùng lại).

## Tasks & Acceptance

**Execution:**
- Thêm các tệp `functions/src/mcp/*`, `functions/src/commands/mcp.ts`, export trong `index.ts`.
- `functions/test/mcp_server.test.ts` -- test từng trường hợp của ma trận, kể cả Quỹ riêng người khác và log không lộ dữ liệu.
- `docs/mcp.md` -- hướng dẫn.

**Acceptance Criteria:**
- Given request không có token hoặc token sai, hết hạn, thu hồi, then 401 kèm `WWW-Authenticate`.
- Given token hợp lệ nhưng điều kiện Thành viên/Hộ/công tắc không đạt, then từ chối rõ ràng, mỗi trường hợp có test.
- Given ba công cụ đọc, then kết quả đúng phạm vi và Người xem chỉ thấy ba công cụ này.
- Given quá ngưỡng, then lỗi giới hạn tần suất.

## Spec Change Log

## Review Triage Log

### 2026-12-11 — Review pass
- verdicts: 31 findings — high 0, medium 4, low 11, false 0, maybe-false 0 (+ 16 repeats, notes or rejected without new claim)
- findings:
  - `[medium]` `[patch]` Lỗi không lường trước trong auth, giới hạn tần suất hoặc transport làm `onRequest` trả 500 trần, không log (blind, edge) — bọc `try/catch`, log `result: 'error'` không có thông điệp lỗi, trả 500 JSON-RPC.
  - `[medium]` `[patch]` Vòng đọc `list_transactions` không có giới hạn khi bộ lọc giữ ít dòng (blind, edge) — thêm `MAX_SCAN_ROUNDS = 5`, hết vòng thì trả trang hiện có kèm `next_cursor` để đi tiếp; có test.
  - `[medium]` `[patch]` Nhánh nhiều vòng/`bound` của phân trang chưa test (blind, verification-gap) — thêm hai test với vùng chung 1100 dòng (phân trang đủ một lần, bộ lọc hiếm qua nhiều vòng).
  - `[low]` `[patch]` Token bị xoá/thu hồi giữa xác thực và giới hạn tần suất làm `update` ném NOT_FOUND (edge) — `takeRateLimitSlot` trả `false` khi tài liệu không còn.
  - `[low]` `[patch]` `expires_at` không phải Timestamp gây TypeError, trả 500 thay vì 401 (edge) — kiểm `toMillis` là hàm.
  - `[low]` `[patch]` Log 403 không có `token_id` (blind, edge) — `McpAuthError` mang `tokenId`.
  - `[low]` `[patch]` Mô tả `list_accounts` không nói Tài khoản ẩn vẫn được liệt kê (blind, edge) — mô tả công cụ nói rõ cờ `hidden`.
  - `[low]` `[defer]` Mỗi request tốn một lượt; cửa sổ cố định burst gấp đôi (edge); request sai token không giới hạn, `maxInstances`, tranh chấp tài liệu token (blind); thiếu `error_code` trong log, thiếu khẳng định trường đầu ra phụ (blind, verification-gap) — xem `deferred`.
  - `[low]` `[reject]` Vai trò chưa được dùng để chọn công cụ (edge, claim) — ba công cụ đọc mở cho mọi vai trò theo AC; cổng theo vai trò thuộc Story 14.3, sửa cần chỉnh spec.
  - `[low]` `[reject]` Cursor không có `occurred_at` khác ghi chú thiết kế (edge, claim) — chỉ là ghi chú; thứ tự theo `(occurred_on, id)` đủ ổn định.
  - `[low]` `[reject]` `occurred_on`/`amount` thiếu hoặc sai kiểu, cursor ngoài khoảng, so sánh ID không ASCII, mật khẩu pepper xoay vòng, token chung hộ, nhiều mã để né ngưỡng, tài liệu thêm (blind, edge) — Rules đảm bảo kiểu dữ liệu, ID là UUID ASCII, mã tối đa 5 mỗi người ở Story 14.1; sửa cần thêm nhánh lớn hơn lợi ích.

## Design Notes

- Công tắc khẩn cấp `config/app.mcp_enabled`: chỉ giá trị `false` tắt (thiếu = bật), vì công tắc theo Hộ đã mặc định tắt.
- Tần suất: cửa sổ cố định mỗi phút, `rate_window` và `rate_count` trên tài liệu token, cập nhật cùng `last_used_at`.
- Con trỏ trang: chuỗi base64url của `(occurred_on, occurred_at, id)` cuối trang, sắp theo `occurred_on` rồi `id` để ổn định.

## Verification

**Commands:**
- `npm --prefix functions run lint` -- expected: sạch
- `node --test test/mcp_server.test.ts` (trong `functions/`) -- expected: pass
- Test tự động (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

**Tóm tắt:** HTTP function `mcp` (asia-southeast1, SDK 1.32.2, Streamable HTTP không phiên, JSON) xác thực token `om_pat_…` bằng HMAC, kiểm lại Thành viên, Hộ, tài khoản, công tắc Hộ và `config/app.mcp_enabled` mỗi request, giới hạn tần suất theo token (`config/app.mcp_rate_limit_per_minute`, mặc định 60), và ba công cụ đọc `list_accounts`, `list_categories`, `list_transactions` (≤ 366 ngày, ≤ 500 dòng/trang, cursor). Log có cấu trúc không số tiền, ghi chú, tên. `docs/mcp.md` hướng dẫn Claude Code và Claude Desktop.

**Tệp chính:** `functions/src/mcp/{auth,rate_limit,read_tools,server,handler,log}.ts`; `functions/src/commands/mcp.ts`; `functions/src/index.ts`; `functions/test/mcp_server.test.ts`; `docs/mcp.md`; `functions/package.json` (+ `@modelcontextprotocol/sdk` 1.32.2, `zod`).

**Review:** 7 bản vá (4 medium trở lên: lỗi không bắt, vòng đọc không giới hạn, phân trang nhiều vòng chưa test; còn lại low), 3 mục hoãn, các mục reject ghi ở log. Khuyến nghị review tiếp: false.

**Kiểm chứng:** `npm --prefix functions run lint` và `build` sạch; `node --test --test-concurrency=1 test/mcp_server.test.ts` 26 test qua. Test tự động (`integration_test`): deferred to epic QA. Chưa chạy bộ test đầy đủ (script chạy sau).

**Rủi ro còn lại:** mọi request tốn một lượt tần suất; chưa có giới hạn cho request sai token và `maxInstances`; URL `cloudfunctions.net` là [ASSUMPTION] (Story 14.5 kiểm `run.app`); deploy cần secret `MCP_TOKEN_PEPPER` (đã ghi từ Story 14.1).
