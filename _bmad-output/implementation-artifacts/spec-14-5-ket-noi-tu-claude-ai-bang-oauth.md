---
title: 'Story 14.5: Kết nối từ claude.ai bằng OAuth'
type: 'feature'
created: '2026-12-11'
status: 'done'
review_loop_iteration: 0
baseline_revision: 'd9dd191b0ff865839a3faad687fee3660b6880c4'
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-14-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-14-2-may-chu-mcp-va-cong-cu-doc-so.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Đăng ký client mở (DCR) không có giới hạn toàn cục; chỉ có giới hạn theo địa chỉ của SDK, và `client_secret` của client bảo mật lưu dạng rõ vì SDK so sánh dạng rõ.
    evidence: |-
      claude.ai dùng `token_endpoint_auth_method: none`; job dọn xoá client không dùng sau 30 ngày.
    location: >-
      functions/src/mcp/oauth_provider.ts
    severity: low
  - summary: >-
      Chỉ nhớ một refresh token trước đó; không có thời gian ân hạn cho việc thử lại khi mất phản hồi.
    evidence: |-
      Spec yêu cầu dùng lại refresh cũ thì thu hồi grant; thử lại sau mất mạng sẽ buộc kết nối lại.
    location: >-
      functions/src/mcp/oauth_provider.ts
    severity: low

---

<intent-contract>

## Intent

**Problem:** Chỉ có mã cá nhân (`om_pat_…`) để nối AI; claude.ai (web, điện thoại) thêm connector bằng OAuth, nên Thành viên phải sao chép mã, mà claude.ai không cho dán.

**Approach:** Hàm `mcp` thêm máy chủ OAuth 2.1 bằng `mcpAuthRouter` của SDK 1.32.2 với `OAuthServerProvider` lưu Firestore (chỉ máy chủ). `/authorize` chuyển người dùng tới S43 (route web của app) để đăng nhập, chọn Hộ, bấm Cho phép; Command `approveMcpAuthorization` cấp code một lần; `/token` đổi lấy access token 1 giờ + refresh token 30 ngày xoay vòng. Xác thực của `mcp` nhận cả mã cá nhân lẫn access token OAuth; S41 liệt kê và thu hồi kết nối OAuth.

## Boundaries & Constraints

**Always:** Token và code lưu dạng HMAC-SHA256 với `MCP_TOKEN_PEPPER` (như 14.1), so sánh hằng thời gian, không bao giờ log hay đưa vào audit/lỗi. Mỗi request vẫn kiểm lại như 14.2 (Thành viên `active`, Hộ, tài khoản, hai cờ `mcp_enabled`, vai trò đọc lại). Redirect URI: chỉ `https`, `http://localhost`, `http://127.0.0.1`; khớp đúng (SDK cho đổi cổng ở loopback). PKCE S256 bắt buộc. Code 10 phút, dùng một lần; refresh xoay vòng, dùng lại refresh cũ thu hồi cả grant. Scope `ledger:read`, `ledger:propose`. Origin (issuer) lấy từ host của request (https; `localhost`/`127.0.0.1` cho Emulator). URL S43 lấy từ `config/app.web_origin` (https hoặc localhost), thiếu thì `/authorize` trả lỗi server. Đồng ý `purpose: mcp` kiểm như `createMcpToken` (dùng chung hàm, không chép). Lệnh thu hồi của 14.1 (`revokeMcpToken`, rời Hộ, bị xoá, xoá tài khoản, xoá Hộ) thu hồi cả grant. Ranh giới tính theo tên: `mcp_oauth_clients|requests|codes|grants`, Rules từ chối mọi đọc/ghi từ client. Chuỗi UI chỉ qua ARB (`vi`, `en`); log không có token, code, tên.

**Never:** Đổi công cụ MCP hay phản hồi 401/403/429 hiện có của 14.2 (test cũ vẫn qua); lưu token dạng rõ; cho client app đọc `mcp_oauth_*`; chạy test tự động (`integration_test`) hoặc bộ test đầy đủ ở chế độ batch; deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Khám phá | GET `/.well-known/oauth-protected-resource`, `/.well-known/oauth-authorization-server` | Metadata RFC 9728 / 8414 ở gốc origin; S256 | — |
| Đăng ký client | POST `/register` với redirect `https://…`, `http://localhost:…` | Lưu `mcp_oauth_clients`, trả `client_id` | Redirect `http://evil.com`, `javascript:`, `ftp:` → `invalid_redirect_uri` |
| Authorize | client hợp lệ, PKCE S256 | Lưu `mcp_oauth_requests`, chuyển 302 tới `<web_origin>/…?request=<id>` | Redirect lạ / thiếu PKCE: 400 của SDK |
| Cho phép | Thành viên active, Hộ bật MCP, có đồng ý | Code một lần (băm, 10 phút), trả URL `redirect_uri?code=…&state=…` | Hộ tắt MCP / không đồng ý / không phải thành viên: `failed-precondition` / `permission-denied`; request hết hạn hoặc đã dùng: `not-found`/`failed-precondition` |
| Từ chối | `decision: deny` | URL `redirect_uri?error=access_denied&state=…`, request đánh dấu đã dùng | — |
| Đổi code | code đúng + verifier đúng | access (1 giờ) + refresh (30 ngày) | Code dùng lại, verifier sai, hết hạn, `redirect_uri` lệch → `invalid_grant`; dùng lại code thu hồi grant đã cấp từ code đó |
| Refresh | refresh hiện hành | Cặp token mới, refresh cũ vô hiệu | Refresh cũ dùng lại → `invalid_grant` và thu hồi cả grant |
| Gọi `mcp` bằng access token | token hợp lệ | Như mã cá nhân; `list_tools` theo vai trò; tên ứng dụng AI = `client_name` | Hết hạn, đã thu hồi, thành viên rời, Hộ xoá: 401/403 như 14.2 |
| Thu hồi | S41 thu hồi kết nối OAuth; `/revoke`; rời Hộ | Grant `revoked_at`; access và refresh đều hết hiệu lực | Thu hồi lần nữa: thành công, không ghi lại |
| Dọn | Client không dùng > 30 ngày; request/code/grant hết hạn | Job theo lịch xoá | — |
| S41 | Có grant OAuth sống | Hàng có nhãn "claude.ai", thu hồi được như mã | — |
| S43 | Mở `?request=<id>` | Tên ứng dụng AI tự khai, tên miền chuyển về, chọn Hộ, quyền (đọc, đề xuất), câu cảnh báo; Cho phép / Từ chối | Hộ tắt MCP: báo, không cho phép; request hết hạn: báo lỗi |

</intent-contract>

## Code Map

- `functions/src/mcp/handler.ts`, `functions/src/commands/mcp.ts` -- hôm nay `onRequest` chuyển mọi request vào `handleMcpRequest`; thêm một app Express: `mcpAuthRouter` (gốc `/`), các đường khác → `handleMcpRequest`. Cần `app.set('trust proxy', 1)` (express-rate-limit sau Cloud Run). `express` và `@types/express` đã nằm trong `node_modules` (phụ thuộc của SDK): thêm vào `package.json` đúng phiên bản đã cài, nếu lint cần.
- `functions/src/mcp/auth.ts` -- `authenticateMcpRequest` tìm token theo `token_hash`; thêm nhánh `om_oat_` tìm trong `mcp_oauth_grants` theo `access_hash` (còn hạn `access_expires_at`, chưa `revoked_at`), rồi dùng chung phần kiểm đứng của Thành viên. `McpContext` thêm nguồn (`token` | `oauth`) để `rate_limit.ts` (`takeRateLimitSlot`, đếm trên chính tài liệu) và `last_used_at` đúng bộ sưu tập. Challenge 401 thêm `resource_metadata="<origin>/.well-known/oauth-protected-resource"`. Dùng `requireBearerAuth` của SDK nếu khớp mà không đổi phản hồi 14.2; nếu không, mở rộng challenge hiện có và ghi lý do vào Design Notes.
- Mới `functions/src/mcp/oauth_provider.ts` -- `OAuthServerProvider` + `OAuthRegisteredClientsStore` trên Firestore (`mcp_oauth_clients|requests|codes|grants`); `authorize` lưu request và `res.redirect` tới S43; `challengeForAuthorizationCode`, `exchangeAuthorizationCode`, `exchangeRefreshToken`, `revokeToken`, `verifyAccessToken`; kiểm redirect URI khi đăng ký.
- `functions/src/commands/mcp_token_store.ts` -- thêm `MCP_OAUTH_*` tên bộ sưu tập, `hashMcpToken` dùng chung; `readUnrevokedTokens` / `revokeTokens` / `revokeHouseholdTokens` mở rộng cho grant (cùng `uid`, `hid`) để `end_membership.ts`, `delete_account.ts`, `delete_household.ts` thu hồi cả hai.
- `functions/src/commands/mcp_tokens.ts` -- `createMcpToken` có khối kiểm Hộ bật MCP + đồng ý: tách thành hàm dùng chung (`requireMcpAllowed`) cho `approveMcpAuthorization`; `revokeMcpToken` thu hồi cả grant của người gọi; `listMcpTokens` trả thêm grant sống với `kind: 'oauth'` (mã cá nhân `kind: 'token'`), `label` = tên ứng dụng AI.
- Mới `functions/src/commands/mcp_authorization.ts` -- Command `approveMcpAuthorization` (`defineCommand`; `{request_id, household_id, decision}`; trả `{redirect_url}`; một dòng audit, không code/token) và callable đọc `describeMcpAuthorization` (`{request_id}` → `client_name`, `redirect_host`, `scopes`; mẫu `listMcpTokens`); job theo lịch `cleanupMcpOAuth` (mẫu `expire_proposals.ts`); xuất ở `functions/src/index.ts`.
- `firestore.rules` (khối `mcp_tokens` ~L114) -- thêm `mcp_oauth_clients|requests|codes|grants` từ chối hết; `test/rules/firestore.test.ts` (~L1920) thêm test cho từng bộ sưu tập.
- Test: `functions/test/mcp_oauth.test.ts` mới (mẫu `mcp_server.test.ts`, `mcp_tokens.test.ts`, `support/emulator.ts`): luồng đầy đủ bằng client OAuth của SDK (`auth()` / `OAuthClientProvider` từ `@modelcontextprotocol/sdk/client/auth.js`) tới handler thật, bước trình duyệt thay bằng gọi thẳng handler `approveMcpAuthorization` trên Emulator, rồi gọi công cụ bằng access token; ca redirect lạ, code dùng lại, PKCE sai, refresh dùng lại, grant thu hồi, S41 liệt kê, rời Hộ thu hồi grant, job dọn. Cập nhật test cũ nếu danh sách tên bộ sưu tập hay `listMcpTokens` đổi.
- App (Flutter): `lib/presentation/settings/ai_connections_screen.dart`, `ai_connections_providers.dart`, `lib/domain/integrations/ai_connections.dart` (thêm `kind` vào mô hình kết nối; hàng OAuth có nhãn "claude.ai"), `lib/data/firestore/firestore_ai_connections_repository.dart` (đọc `kind`; thêm gọi `describeMcpAuthorization` và `approveMcpAuthorization`; mẫu `listMcpTokens`), nối ở `lib/app/providers.dart` / `bootstrap.dart`, fake ở `test/support/`.
- Mới `lib/presentation/ai_connections/mcp_authorize_screen.dart` (S43) + provider -- route cấp cao `AppRoutes.mcpAuthorize` (`/connect-ai?request=<id>`, mẫu đường `/join/<code>` ở `lib/app/router.dart` ~L1107: chưa đăng nhập thì đăng nhập rồi quay lại), danh sách Hộ của người dùng (nguồn sẵn có của app), quyền đọc + đề xuất, tên miền chuyển về, câu "Chỉ cho phép nếu bạn vừa bấm kết nối từ ứng dụng AI của mình", Hộ tắt MCP / chưa đồng ý (`recordConsent` như S41) thì báo; Cho phép → mở `redirect_url` (`url_launcher` hoặc dịch vụ mở link sẵn có); Từ chối → gọi `deny` rồi mở URL trả về. ARB `vi`, `en`.
- Test app: `test/presentation/ai_connections/*_test.dart` (S43 + hàng OAuth ở S41; golden Windows của S43), `integration_test/app_test.dart` viết sẵn luồng S43 (chỉ `flutter analyze`, không chạy).
- `docs/mcp.md` -- mục "Kết nối từ claude.ai": thêm connector bằng URL máy chủ, cấu hình `config/app.web_origin`, thu hồi, bước thử tay của Vuong; `docs/firebase-environments.md` nếu cần nhắc `web_origin`.

## Tasks & Acceptance

**Execution:**
- Máy chủ (TypeScript, `functions/`): `oauth_provider.ts`, `handler.ts`/`mcp.ts` (router + trust proxy), `auth.ts`, `rate_limit.ts`, `mcp_token_store.ts`, `mcp_tokens.ts`, `mcp_authorization.ts`, `index.ts`, các Command rời/xoá -- theo Code Map; test `mcp_oauth.test.ts` và test cũ chạm tới.
- Rules: `firestore.rules`, `test/rules/firestore.test.ts` -- từ chối `mcp_oauth_*`.
- App: S43, route, repository, S41 nhãn OAuth, ARB, fake, test widget/golden Windows, test tự động viết sẵn, `docs/mcp.md`.

**Acceptance Criteria:**
- Given client MCP khám phá hàm `mcp`, when gọi hai URL `.well-known`, then metadata đúng RFC 9728/8414 với `S256`; đăng ký client chỉ nhận redirect `https`/loopback.
- Given Thành viên bấm Cho phép trên S43 (Command trên Emulator), when client đổi code, then nhận access 1 giờ + refresh 30 ngày xoay vòng, gọi được công cụ đọc và đề xuất; Từ chối trả `access_denied`; Hộ tắt MCP không cho phép.
- Given code dùng lại, PKCE sai, redirect lạ, refresh dùng lại hoặc grant đã thu hồi, then bị từ chối (`invalid_grant`/401) và refresh dùng lại thu hồi grant.
- Given S41, then hàng OAuth có nhãn "claude.ai" và thu hồi được; rời Hộ, bị xoá, xoá tài khoản, xoá Hộ và `revokeMcpToken` thu hồi cả grant.
- Given connector trên claude.ai với URL `dev`, when Vuong thử tay, then kết quả ghi vào Verification (đang chờ Vuong).

## Spec Change Log

## Review Triage Log

### 2026-12-11 — Review pass
- verdicts: ~40 findings (4 lớp, gộp theo nguyên nhân) — high 0, medium 2, low 12, false 3, maybe-false 1
- findings:
  - `[medium]` `[patch]` `redirect_uri` không bắt buộc khớp khi `/token` bỏ qua tham số — đã bắt buộc khớp, test OAuth qua.
  - `[maybe-false]` `[patch]` Máy chủ Functions đã đọc body, parser Express đọc lại — đã đánh dấu `_body` khi `req.body` có sẵn; chưa thử trên runtime thật.
  - `[low]` `[defer]` DCR mở, secret client lưu rõ; refresh cũ hai đời không thu hồi, không có thời gian ân hạn — xem `deferred`.
  - `[false]` Dọn client xoá client còn grant — `/token` và refresh đều cập nhật `last_used_at` của client.
  - `[false]` Thu hẹp scope khi refresh làm mất `ledger:propose` — chỉ khi client chủ động xin hẹp hơn (RFC 6749 §6), hướng an toàn.
  - `[false]` Đổi 401/403/429 của 14.2 — chỉ thêm tham số `resource_metadata` vào challenge, test cũ qua.
  - `[low]` `[reject]` Từ chối không kiểm Hộ; request_id 192 bit chỉ người dùng đó có; phishing tên tự khai (đã có tên miền chuyển về và câu cảnh báo theo AC); X-Forwarded-Host/cache origin; tất cả-hoặc-không scope (AC chỉ yêu cầu hiện quyền); rate limit `describe`; cleanup ít log; `revokeMcpToken` đọc hai bộ sưu tập; mapping lỗi đã trả lời trên app; nút Từ chối khi chưa có Hộ; double-tap hộp đồng ý; race `set merge` của client — hiếm gặp, sửa cần nhánh/tham số lớn hơn lợi ích.

## Design Notes

- S43 và Command dùng chung `requireMcpAllowed` với `createMcpToken` để hai đường cấp quyền không lệch nhau.
- Access token là mờ (không JWT) nên thu hồi có hiệu lực ngay ở request kế tiếp; chi phí là một lần đọc grant mỗi request.
- Grant giữ băm refresh hiện hành và băm refresh trước đó (`prev_refresh_hash`) để nhận ra việc dùng lại.

## Verification

**Commands:**
- `npm --prefix functions run lint`, `npm --prefix functions run build` -- expected: sạch
- `node --test --test-concurrency=1 test/mcp_oauth.test.ts test/mcp_server.test.ts test/mcp_tokens.test.ts` (trong `functions/`), cùng các test thu hồi (`leave_household`, `remove_member`, `delete_account`, `delete_household`) -- expected: pass
- `node --test --test-concurrency=1 firestore.test.ts` (trong `test/rules/`) -- expected: pass
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `flutter analyze`, `dart run tool/check_imports.dart` -- expected: sạch
- `flutter test` các tệp test đã đổi/thêm (ai_connections, router nếu đổi); golden Windows bằng `--update-goldens <tệp>` -- expected: pass
- Test tự động (`integration_test`) -- deferred to epic QA

**Manual checks (Vuong, sau khi deploy `dev` và đặt `config/app.web_origin`):**
- Thêm connector trên claude.ai bằng URL máy chủ `dev`, hỏi đọc sổ, tạo đề xuất; ghi kết quả vào đây -- PENDING (chờ Vuong)

## Auto Run Result

Status: done

**Tóm tắt:** Hàm `mcp` phục vụ OAuth 2.1 (`mcpAuthRouter`, provider Firestore `mcp_oauth_clients|requests|codes|grants`), nhận cả mã cá nhân lẫn access token `om_oat_`; Command `approveMcpAuthorization`, callable `describeMcpAuthorization`, job `cleanupMcpOAuth`; thu hồi grant ở mọi Command thu hồi của 14.1; Rules chặn `mcp_oauth_*`. App có S43 (`/connect-ai?request=`), nhãn "claude.ai" ở S41; `docs/mcp.md` có mục claude.ai.

**Kiểm chứng:** lint/build functions sạch; `mcp_oauth.test.ts` 41/41 và các test mcp, thu hồi qua; Rules `firestore.test.ts` qua; `flutter analyze`, `check_imports`, test Flutter của tệp đã đổi qua; golden Windows S43; `integration_test`: deferred to epic QA. Chưa chạy bộ đầy đủ.

**Còn lại / rủi ro:** kiểm tay claude.ai trên `dev` (chờ Vuong; cần đặt `config/app.web_origin` và deploy `dev`); Express lồng trong `onRequest` và host `*.run.app` chưa thử trên runtime thật; golden Linux và luồng e2e chờ epic QA; xem `deferred`.
