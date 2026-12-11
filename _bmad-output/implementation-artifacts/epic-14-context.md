# Epic 14 Context: Kết nối AI bên ngoài qua MCP

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Let a member connect their own external AI (Claude Code, Claude Desktop, claude.ai) to OurMoney through MCP. The AI reads the ledger within exactly the scope that member can see and proposes changes; the member confirms them in the app, and only the app writes to the ledger via `LedgerWriter`. OurMoney-only feature (no Money Manager parity); P1.

## Stories

- Story 14.1: Mã kết nối AI và màn Kết nối AI
- Story 14.2: Máy chủ MCP và công cụ đọc sổ
- Story 14.3: Công cụ đề xuất thêm, sửa, xoá
- Story 14.4: Hộp "Đề xuất từ AI" và xác nhận vào sổ
- Story 14.5: Kết nối từ claude.ai bằng OAuth

## Requirements & Constraints

- The household owner enables AI connections per household (default off); other members see read-only state. Disabling stops all connections at once; pending proposals remain.
- A member gives separate, recorded consent (`purpose: mcp`) before first creating a connection.
- Tokens: at most 5 active per membership, expiry 30/90/365 days (default 90), shown once, revocable. Leaving, removal, account deletion or household deletion revokes all tokens/grants in the same job.
- Read tools never expose another member's private fund, deleted records, edit history or system records, and never compute balances or totals. Viewers and temporarily locked writers get read tools only.
- AI can only propose; unsupported in the first version: transfer fees, installments, recurring, splits, photos, balance adjustments. Max 100 pending proposals; proposals expire after 7 days.
- Limits (configurable in `config/app`): 60 calls/min per token, `list_transactions` range at most 366 days and 500 rows per page.
- Logs, audit rows and analytics never carry tokens, amounts, notes or account/category/fund names.

## Technical Decisions

- Endpoint: HTTP function `mcp` (Cloud Functions v2, asia-southeast1), `@modelcontextprotocol/sdk` 1.32.2, Streamable HTTP, stateless (new `McpServer` + transport per request, JSON). No App Check, no browser CORS; all authorization lives in its code and is tested on the Emulator.
- Phase 1 auth: `Authorization: Bearer om_pat_<256-bit base64url>`; stored in server-only `mcp_tokens/{token_id}` as HMAC-SHA256 with `MCP_TOKEN_PEPPER` (Secret Manager), constant-time compare. Commands `createMcpToken`, `revokeMcpToken` (via `defineCommand`, one filtered `audit_log` row each).
- Every request rechecks: token/grant valid, member still `active` with matching `membership_id`, household not deleted, user has no deletion marker, household `settings/integrations.mcp_enabled` and `config/app.mcp_enabled` on. Role is re-read each time, never stored in the token. 401 with `WWW-Authenticate` per MCP spec.
- Tools: `list_accounts`, `list_categories`, `list_transactions(from,to,cursor,filter)`, `propose_transaction`, `propose_edit`, `propose_delete`. Reads use Admin SDK: shared ledger plus only the caller's own `private/{membership_id}`; other members' `pf:` transfer sides return "Quỹ riêng của <member name>". Money as integer minor unit + ISO 4217; dates by `occurred_on`; deleted categories resolved per the category rules.
- Proposals live at `households/{hid}/private/{membership_id}/proposals/{uuid v7}` (`action`, `target_id`, `base_edited_at`, `payload`, `client_name`, `token_id`, `created_at`, `expires_at`, `status` pending|confirmed|dismissed|expired, `resolved_at`). The server validates references, nonzero integer amounts, account currency, category type, transfers without category, and edit/delete permission before creating. The server never writes `transactions`. A scheduled job expires old proposals.
- Rules: clients can neither read nor write `mcp_tokens` or `mcp_oauth_*`; only the private-zone owner reads proposals, clients cannot create them, and may only set `status` to confirmed|dismissed plus `resolved_at`. Rules accepts `origin: ai`. Every rule has a Rules test.
- Applying: app-side confirm use case → `LedgerWriter` with `origin: ai` and `proposal_id` (creator is the confirmer); edits/deletes use normal edit-history/soft-delete with `via: ai`. If `base_edited_at` differs from the current `edited_at`, the card warns and must be reviewed. Offline confirm goes to the outbox.
- Phase 2 (Story 14.5): OAuth 2.1 via SDK `mcpAuthRouter` (RFC 8414/9728/7591, PKCE S256 required) with a custom Firestore `OAuthServerProvider` (`mcp_oauth_clients|requests|codes|grants`, server-only). Opaque HMAC-stored tokens: access 1 h, refresh 30 d rotating; reuse of an old refresh token revokes the grant. Scopes `ledger:read`, `ledger:propose`. Callable Command `approveMcpAuthorization` issues a one-time hashed code (10 min). Redirect URIs: https, plus http localhost/127.0.0.1; exact match. Origin is the function's `*.run.app` URL (assumption to verify in 14.5). `requireBearerAuth` accepts both personal and OAuth tokens.
- Tests: SDK client over HTTP against the handler on the Firestore Emulator; dedicated tests for other members' private funds and for members who left.

## UX & Interaction Patterns

- S41 (Settings › Kết nối AI): owner toggle, connection list (name, AI app, last used, expiry; tap → confirm revoke; OAuth entries labeled "claude.ai"), create-code flow ending in `token-reveal` (one-time code, Copy, Claude Code and Claude Desktop instructions with the correct flavor's server URL; closing it means it cannot be viewed again).
- S42 (Đề xuất từ AI; side panel on wide screens): `proposal-card` shows action (Thêm/Sửa/Xoá), AI app, time; edit shows before → after; fields editable like S11; Confirm saves with "Đã lưu" snackbar; Dismiss has 5-second undo; "Xác nhận tất cả" applies only to cards without warnings; cards whose target was deleted or permission lost allow only Dismiss with a reason.
- Home shows `proposal-banner` "N đề xuất từ AI đang chờ" opening S42.
- S43 (web route for OAuth consent): shows self-declared AI app name, redirect domain, household picker, permissions (read, propose), warning "only allow if you just started connecting from your AI app"; Allow / Deny (`error=access_denied`); blocks if the household has MCP off.
- UI strings only via ARB (vi, en).

## Cross-Story Dependencies

- 14.1 (tokens, consent, S41, Rules for `mcp_tokens`) is the base for all others; 14.2 builds the `mcp` function and read tools on it; 14.3 adds propose tools and proposal Rules on 14.2; 14.4 (app UI and confirm use case) needs 14.3's proposals; 14.5 extends 14.2's auth and S41 and the 14.1 revoke Commands (revoke grants too).
- Depends on earlier epics: `LedgerWriter` and ledger documents (AD-8/AD-20), private zones (AD-4), `defineCommand`/audit log (AD-5), consent (`recordConsent`, AD-24), `config/app` flags, and member-leave/remove/delete-account/delete-household Commands.
- 14.5 includes a manual check by Vuong of the claude.ai connector against `dev`, recorded in the spec's Verification.
