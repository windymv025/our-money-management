---
title: 'Story 14.1: Mã kết nối AI và màn Kết nối AI'
type: 'feature'
created: '2026-12-11'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
baseline_revision: 'a4d43091b10865e4198e7eccea21dddcf2dba149'
context:
  - '{project-root}/_bmad-output/planning-artifacts/epics.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Không có cách rút lại đồng ý `mcp` (không có yêu cầu `accepted: false`), nên rút lại không tự thu hồi mã.
    evidence: |-
      `recordConsent` dạng `mcp` luôn ghi `accepted: true`; `consentStateOf` đã xử lý bản ghi từ chối sau, nhưng chưa có đường tạo nó. Epic 14 chưa có AC cho việc này.
    location: >-
      functions/src/commands/record_consent.ts
    severity: medium
  - summary: >-
      `recordConsent` dạng `mcp` không kiểm tra Người dùng đã đồng ý `core`.
    evidence: |-
      Ứng dụng chặn bằng `core &&` ở `consentStateOf`; máy chủ chưa chặn. Muốn chắc cần đọc bản ghi `core` mới nhất trong Command.
    location: >-
      functions/src/commands/record_consent.ts
    severity: low
  - summary: >-
      `listMcpTokens` không dùng `defineCommand` nên không kiểm xác ghi xoá (`deleted_at`) của người gọi.
    evidence: |-
      Mã của tài khoản đã xoá đã bị thu hồi trong `deleteAccount`, nên danh sách rỗng; một đường kết thúc tư cách khác trong tương lai phải tự thu hồi mã.
    location: >-
      functions/src/commands/mcp_tokens.ts
    severity: low
  - summary: >-
      Mã hết hạn hoặc đã thu hồi không bao giờ bị dọn khỏi `mcp_tokens`.
    evidence: |-
      Câu truy vấn theo `uid`/`hid` đọc cả lịch sử. Cần job dọn theo lịch (AD-26 nhắc job dọn đề xuất, chưa nhắc mã).
    location: >-
      functions/src/commands/mcp_token_store.ts
    severity: low
  - summary: >-
      Chính sách quyền riêng tư và `policy_version` chưa nói về mục đích `mcp`.
    evidence: |-
      Hộp thoại đồng ý đã giải thích dữ liệu đi tới nhà cung cấp AI, nhưng văn bản điều khoản công khai chưa cập nhật; cần chủ sản phẩm quyết trước khi phát hành.
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Một Thành viên chưa thể nối AI của mình (Claude) với sổ: chưa có công tắc của Chủ hộ, mã kết nối, màn S41 và việc thu hồi mã khi người đó rời Hộ.

**Approach:** Thêm `settings/integrations.mcp_enabled` (Chủ hộ ghi), collection `mcp_tokens` chỉ máy chủ, hai Command `createMcpToken` / `revokeMcpToken`, một callable đọc `listMcpTokens`, mục đích đồng ý `mcp`, thu hồi mã trong `endMembership`, `deleteAccount`, `deleteHousehold`, và màn S41 với `token-reveal`.

## Boundaries & Constraints

**Always:** Token chỉ lưu dạng HMAC-SHA256 với pepper `MCP_TOKEN_PEPPER` (Secret Manager); token trả một lần, không vào log, `audit_log`, lỗi. Rules từ chối mọi đọc/ghi `mcp_tokens` từ client. Tối đa 5 mã còn hiệu lực mỗi Thành viên mỗi Hộ. Hạn 30/90/365 ngày, mặc định 90. Chuỗi UI chỉ qua ARB.

**Never:** Máy chủ MCP, công cụ đọc/đề xuất, OAuth (Story 14.2 trở đi). Không đổi `CurrentHousehold`. Không lưu tên mã, token, số tiền vào analytics hay báo lỗi.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tạo mã | Thành viên active, Hộ bật, đã đồng ý `mcp` bản hiện tại, dưới 5 mã | Một `mcp_tokens/{id}` chỉ có HMAC; trả `om_pat_…` một lần | — |
| Hộ tắt hoặc chưa đồng ý | `mcp_enabled` khác `true`, hoặc bản ghi `mcp` mới nhất không `accepted` / sai `policy_version` | Không ghi gì | `failed-precondition` |
| Mã thứ 6 | 5 mã chưa thu hồi, chưa hết hạn | Không ghi gì | `resource-exhausted` |
| Không phải Thành viên | uid không `active` trong Hộ | Không ghi gì | `permission-denied` |
| Thu hồi | Mã của chính người gọi | `revoked_at` đặt; gọi lại vẫn thành công, không ghi | Mã của người khác: `not-found` |
| Rời / bị xoá / xoá tài khoản / xoá Hộ | Có mã chưa thu hồi | Mọi mã liên quan có `revoked_at` cùng commit (xoá Hộ: trong job) | — |
| Client đọc/ghi `mcp_tokens` | Bất kỳ ai | Bị Rules từ chối | — |
| Ghi `settings/integrations` | Chủ hộ: `mcp_enabled` bool + `server_updated_at`; người khác | Chủ hộ được; người khác bị từ chối | — |

</intent-contract>

## Code Map

- `firestore.rules` -- `settings/integrations` (create/update chỉ Chủ hộ, `mcp_enabled` bool) và `mcp_tokens` (từ chối hết).
- `functions/src/commands/mcp_tokens.ts` -- `createMcpToken`, `revokeMcpToken`, `listMcpTokens` (đọc, không audit).
- `functions/src/commands/mcp_token_store.ts` -- HMAC, pepper, truy vấn và thu hồi mã.
- `functions/src/commands/record_consent.ts` -- thêm dạng yêu cầu `purpose: 'mcp'` ghi một bản ghi.
- `functions/src/commands/end_membership.ts`, `delete_account.ts`, `delete_household.ts` -- thu hồi mã.
- `functions/src/command/define_command.ts` -- tuỳ chọn `secrets`.
- `lib/domain/integrations/ai_connections.dart` -- model, hằng, lệnh Claude, `AiConnectionsRepository`.
- `lib/domain/consent/consent.dart` -- `ConsentPurpose.mcp`, `ConsentState.mcpAccepted`.
- `lib/data/firestore/firestore_ai_connections_repository.dart` -- adapter.
- `lib/presentation/settings/ai_connections_screen.dart`, `ai_connections_providers.dart` -- S41; `settings_screen.dart` (hàng), `router.dart` (route).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi `aiConnections*`.

## Tasks & Acceptance

**Execution:**
- Rules + test Rules (`test/rules/firestore.test.ts`) -- đã làm.
- Commands + test (`functions/test/mcp_tokens.test.ts`, `record_consent.test.ts`) -- đã làm.
- Domain, adapter, màn S41, ARB, route, test Flutter -- đã làm.
- `docs/firebase-environments.md` -- ghi bước thủ công tạo secret `MCP_TOKEN_PEPPER`.

**Acceptance Criteria:**
- Given Chủ hộ ở S41, when bật công tắc, then `settings/integrations.mcp_enabled = true`; người khác chỉ thấy trạng thái.
- Given chưa đồng ý `mcp`, when chạm "Tạo mã kết nối", then hộp thoại giải thích rồi `recordConsent` với `purpose: mcp` trước khi tiếp tục.
- Given tên và hạn, when xác nhận, then `createMcpToken` trả mã một lần và `token-reveal` hiện mã, nút Sao chép, hướng dẫn Claude Code và Claude Desktop.
- Given danh sách ở S41, when thu hồi, then `revokeMcpToken` đặt `revoked_at` và hàng biến mất.
- Given rời/xoá Thành viên, xoá tài khoản, xoá Hộ, then mọi mã liên quan bị thu hồi.

## Spec Change Log

## Review Triage Log

### 2026-12-11 — Review pass
- verdicts: 39 findings — high 0, medium 7, low 10, false 5, maybe-false 0 (+ 17 repeats or notes without a new claim)
- findings:
  - `[medium]` `[patch]` `failed-precondition` của "AI tắt" và "thiếu đồng ý" cùng ánh xạ về `ConsentRequiredFailure` (blind, edge) — máy chủ gửi `details: mcp_disabled`, adapter ánh xạ sang `PermissionDeniedFailure`; có test Command và test adapter.
  - `[medium]` `[patch]` Danh sách và nút Thu hồi ẩn khi công tắc tắt (edge) — danh sách hiện ở cả hai nhánh, chỉ nút Tạo mã bị ẩn; có test.
  - `[medium]` `[patch]` Chạm "Tạo mã" khi chưa biết trạng thái đồng ý rơi về `policy_version` 1 (edge) — nút tắt tới khi `consentStateProvider` có giá trị, bỏ giá trị mặc định.
  - `[medium]` `[patch]` Không test việc `createMcpToken` gắn secret (verification-gap) — thêm test `__endpoint.secretEnvironmentVariables`.
  - `[medium]` `[patch]` Adapter chưa có test gọi callable (verification-gap) — thêm `firestore_ai_connections_callables_test.dart` với `FirebaseFunctions` giả.
  - `[low]` `[patch]` `revokeMcpToken` dùng `Timestamp.now()` thay vì giờ máy chủ (blind, edge) — đổi sang `FieldValue.serverTimestamp()`.
  - `[medium]` `[defer]` Không rút lại được đồng ý `mcp` (blind, edge) — xem `deferred`.
  - `[low]` `[defer]` Máy chủ không kiểm `core` cho `mcp`; `listMcpTokens` bỏ qua xác ghi xoá; mã cũ không bị dọn; chính sách chưa nói về `mcp` (blind, edge) — xem `deferred`.
  - `[high]` `[defer]` Deploy `dev` sẽ hỏng cả Functions nếu chưa có secret `MCP_TOKEN_PEPPER` (blind) — bước thủ công ngoài repo, ghi ở `docs/firebase-environments.md` và dưới đây; không sửa được bằng code.
  - `[medium]` `[defer]` Test tự động (`integration_test`) cho S41 (verification-gap, intent) — hoãn tới bước QA của epic theo quy tắc batch.
  - `[false]` Truy vấn `uid`+`hid` cần index tổng hợp (blind) — Firestore phục vụ nhiều điều kiện bằng nhau bằng index đơn trường; không cần `firestore.indexes.json`.
  - `[false]` Token vẫn dùng được khi Hộ tắt công tắc (edge) — AD-26 kiểm `mcp_enabled` ở mỗi request của máy chủ MCP (Story 14.2); Story 14.1 không có máy chủ MCP.
  - `[low]` `[reject]` Context bị huỷ khi tạo mã đang chạy (edge), thứ tự `invalidate` sau khi huỷ, mã bị ẩn do tài liệu hỏng, bản ghi đồng ý lặp, ký tự điều khiển trong tên, `pepper_version`, báo lỗi `permission-denied` của `setEnabled`, đẹp hoá Rules — hiếm gặp hoặc sửa cần thêm nhánh/tham số lớn hơn lợi ích.

## Design Notes

- App không đọc được `mcp_tokens` (AD-6) nên danh sách lấy qua callable `listMcpTokens` (chỉ đọc mã của chính người gọi, không audit).
- `resource-exhausted` ánh xạ sang `ConflictFailure`; màn S41 hiển thị riêng thông báo "tối đa 5 kết nối".
- URL máy chủ dạng `https://asia-southeast1-<project>.cloudfunctions.net/mcp` [ASSUMPTION; Story 14.5 kiểm địa chỉ `run.app`].
- Bước thủ công ngoài repo: tạo secret `MCP_TOKEN_PEPPER` trên `dev` và `prod` trước khi deploy `createMcpToken`.

## Verification

**Commands:**
- `npm --prefix functions run lint` -- expected: sạch
- `node --test test/mcp_tokens.test.ts test/record_consent.test.ts` (trong `functions/`) -- expected: pass
- `node --test --test-concurrency=1 firestore.test.ts` (trong `test/rules/`) -- expected: pass
- `flutter analyze` và `flutter test` trên các file đã đổi -- expected: pass
- Test tự động (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

**Tóm tắt:** Công tắc "Cho phép kết nối AI trong Hộ" (`settings/integrations.mcp_enabled`, chỉ Chủ hộ ghi), mục đích đồng ý `mcp`, Command `createMcpToken` / `revokeMcpToken`, callable đọc `listMcpTokens`, thu hồi mã khi rời/xoá Thành viên, xoá tài khoản và xoá Hộ, Rules khoá `mcp_tokens`, và màn S41 với `token-reveal`.

**Tệp chính:** `firestore.rules`; `functions/src/commands/mcp_tokens.ts`, `mcp_token_store.ts`, `record_consent.ts`, `end_membership.ts`, `delete_account.ts`, `delete_household.ts`; `functions/src/command/define_command.ts` (tuỳ chọn `secrets`); `lib/domain/integrations/ai_connections.dart`; `lib/data/firestore/firestore_ai_connections_repository.dart`; `lib/presentation/settings/ai_connections_screen.dart`, `ai_connections_providers.dart`; `lib/domain/consent/consent.dart`; ARB `aiConnections*`; các test tương ứng.

**Review:** 6 bản vá đã áp dụng, 9 mục hoãn (xem `deferred` và triage log), 5 mục `false`, các mục `low` hiếm gặp bị loại với lý do ghi ở log.

**Kiểm chứng:** `npm --prefix functions run lint` và `build` sạch; `node --test` cho `mcp_tokens`, `record_consent`, `leave_household`, `remove_member`, `delete_household`, `delete_account`, `define_command` qua; `node --test --test-concurrency=1 firestore.test.ts` (261 test) qua; `flutter analyze` sạch; `flutter test` cho `test/domain/consent`, `test/domain/integrations`, `test/data/firestore/firestore_ai_connections_*`, `test/presentation/settings`, `test/presentation/common`, `test/app/bootstrap_test.dart` qua. Test tự động `integration_test`: deferred to epic QA.

**Rủi ro còn lại / bước thủ công:**
- **Phải tạo secret `MCP_TOKEN_PEPPER` trên Secret Manager của `dev` và `prod` trước khi deploy Functions** (`firebase functions:secrets:set MCP_TOKEN_PEPPER --project <project>`); thiếu nó, lần deploy Functions có `createMcpToken` sẽ lỗi. Ghi ở `docs/firebase-environments.md`.
- URL máy chủ MCP là `https://asia-southeast1-<project>.cloudfunctions.net/mcp` [ASSUMPTION]; máy chủ do Story 14.2 dựng, 14.5 kiểm địa chỉ `run.app`.
- Chưa chạy: test tự động (epic QA) và Linux goldens.
