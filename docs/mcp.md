# OurMoney MCP server

The `mcp` HTTP function lets a member's AI (Claude) read the book. It speaks MCP over Streamable HTTP, without sessions, and answers in JSON (AD-26). It reads the book and proposes changes; only the member, in the app, decides what goes into the book.

## What the AI can see

The AI sees what the member sees in the app, and no more:

- `list_accounts`: the money accounts and funds of the shared book, and the member's own private funds. IDs, names, types and currencies, never balances.
- `list_categories`: the categories that are not hidden, two levels (`parent_id` is `null` for a top-level one), with IDs.
- `list_transactions(from, to, cursor, filter)`: transactions of the shared book and of the member's own private zone, by `occurred_on` (`YYYY-MM-DD`). At most 366 days per call and 500 rows per page; pass `next_cursor` back as `cursor` for the next page. `filter` takes `kind` (`income`, `expense`, `transfer`), `account_id` and `category_id`. Amounts are integers in the currency's minor unit, with the ISO 4217 code. A transfer to another member's private fund shows as "Tài khoản riêng của <name>"; nothing of their private zone is read.

## Meals tools (Ăn uống, Story 23.1)

Three read tools (a fourth, `propose_meal_plan`, is under "What the AI can propose"), for every role, listed only while the owner has turned on Ăn uống (`settings/nutrition.enabled`) and "Cho AI đọc và đề xuất thực đơn" (`settings/nutrition.ai_enabled`, S70, which also needs AI connections on). With either switch off they are not listed and a call is an error. They use the existing scope `ledger:read`; the household's meal data is shared by all members, so nothing here depends on the member's private zone.

- `list_foods`: the foods that are not deleted: ID, name, short name, unit, grams per unit, kcal, protein, carb and fat per 100 g, group, favorite, and how it is bought (`cook` or `ready_made`).
- `list_meal_profiles`: the profiles that are not deleted: ID, display name, the typed fields and `targets` worked out by `functions/src/nutrition/energy_plan.ts` (minimum kcal, TDEE, daily and weekly kcal target, protein, fat and carb grams, expected date, assessment). `targets` is `null` for a profile that lacks a field the formulas need.
- `list_meal_plan(profile_id?, from, to)`: the plan items by `occurred_on`, at most 31 days and 2000 items per call, with `status`, `unplanned`, and `kcal` and `protein_g` already worked out. Items of a deleted profile are left out; an item of a deleted food stays.

The TypeScript formulas are checked against `test/fixtures/nutrition/energy_plan_vectors.json`, the same vectors as the Dart ones. A call logs the tool, the row count and the result only, never a food, a name or a number.

## What the AI can propose

Three tools, listed only for an owner or an editor who may record (a viewer or a temporarily locked editor sees just the read tools):

- `propose_transaction(kind, amount, account_id, to_account_id?, category_id?, occurred_on, time?, note?)`: a new income, expense or transfer. IDs come from `list_accounts` and `list_categories`. The server checks that the accounts are yours and not hidden, that the amount is a non-zero integer, that the category is of the right kind, and that a transfer has two different accounts of one currency and no category. The currency is the account's.
- `propose_edit(target_id, changes)`: changes to a transaction you may edit in the app (`target_id` from `list_transactions`); only the fields in `changes` change, and `category_id: null` takes the category off.
- `propose_delete(target_id)`: the delete of such a transaction.

**Meals (Ăn uống, Story 23.2):** `propose_meal_plan(profile_id, mode: add | replace, items[{occurred_on, meal, food_id, quantity, cooking?, note?}], note?)` is listed only for an owner or an editor who may record, and only while both Ăn uống switches above are on (see "Meals tools"). It needs the scope `ledger:propose`. The server checks 1 to 7 different days, each from today (Vietnam time) to today + 30, at most 60 items, a live `profile_id` and live `food_id`s of this household, `quantity` above 0 and at most 10000, a valid `meal` (`breakfast`, `lunch`, `snack`, `dinner`), `cooking` at most 80 and notes at most 500 characters. It stores one `pending` proposal with `action: meal_plan`, `target_id` = the profile and `payload = {mode, items, note}`, and answers with the proposal ID and, per day, the kcal next to the profile's daily target. It counts toward the 100 waiting proposals and the rate limit, and expires after 7 days like the others. Nothing reaches the meal plan until the member applies it in the app. The audit row and the log carry the tool, the IDs and the result, never a food name, a quantity or kcal. Errors, with nothing created: no right to propose, a switch off, a day out of range, more than 7 days or 60 items, a food or profile that is missing or deleted, 100 proposals waiting.

A proposal is only stored, as `pending`, in the member's private zone (`private/{membership_id}/proposals`); nothing reaches the book until the member confirms it in the app. It expires after 7 days (a scheduled job sets `expired`). At most 100 proposals may wait per member (`config/app.mcp_max_pending_proposals`). An edit or delete keeps the transaction's `edited_at` so the app can warn if it changed since. Each proposal writes one `audit_log` row with the tool, the token ID and the proposal ID, never an amount or a note.

The server checks a proposal only when it is made. The app must check it again when the member confirms (accounts, categories and the transaction may have changed since), and may not resolve one after its `expires_at`. A proposal is not removed when its token is revoked; the member still sees it, with the name of the AI app, and can dismiss it.

### Example: planning meals on claude.ai

Ask: "Lên thực đơn 3 ngày tới cho <tên hồ sơ>, đúng mục tiêu kcal và protein, chỉ dùng thực phẩm nhà có, bữa phụ nhẹ." Claude then calls `list_meal_profiles` (the targets), `list_foods` (what the household has), `list_meal_plan` (what is already planned) and `propose_meal_plan` with the days it chose. Open the OurMoney app to see the proposal and confirm it.

## How the app confirms a proposal

Home shows a banner "N đề xuất từ AI đang chờ" while any `pending` proposal has not expired; it opens S42 ("Đề xuất từ AI", also under Settings › AI connections). Each card shows the action (Thêm, Sửa, Xoá), the AI app and the time; an edit shows "before → after". The member can edit the amount, account, category, date and note on a card before confirming.

- **Add**: the app records the transaction through `LedgerWriter` with `origin: ai` and `proposal_id` (the proposal ID); the member who confirms is its creator. Then it sets the proposal `confirmed` (`status`, `resolved_at` = server time, the only change the Rules allow). If the ledger already holds a transaction with that `proposal_id` (an earlier confirm wrote it but failed to mark the proposal), only the marking is repeated.
- **Edit and delete**: an ordinary edit or soft delete; the edit history entry carries `via: ai` ("(qua AI)" on S12). When the transaction's `edited_at` is not the proposal's `base_edited_at`, the card warns, shows the current version, and Confirm works only after "Tôi đã xem lại".
- **Only Bỏ**: the target is deleted or gone, the member may no longer record or change it, or an account or category the proposal names is deleted or unusable; the card says why.
- **Bỏ** hides the card and sets `dismissed` after 5 seconds; Hoàn tác inside those 5 seconds brings it back (the Rules do not allow `dismissed` back to `pending`, so leaving the app in the window leaves it `pending`).
- **Xác nhận tất cả** applies only the cards that can be confirmed and have no warning, and reports how many it left.
- Offline, a confirm goes to the outbox like any write; the list itself needs the network to be fresh.

Not supported yet, and refused with a clear message: transfer fees, installments, recurring rules, splits, photos and balance adjustments; transfers between currencies; changing a transfer fee or an adjustment; any transaction the member may not change in the app; and moving a transaction between the shared book and a private fund.

Every request is checked again: the token must be valid, the member still active in the household, the household and the account not deleted, and AI connections on, both for the household (Settings › AI connections, owner only) and for the service (`config/app.mcp_enabled`; only an explicit `false` switches it off). A token can make 60 calls a minute by default (`config/app.mcp_rate_limit_per_minute`).

## Get a token

1. The household owner turns on "Cho phép kết nối AI trong Hộ" on the AI connections screen (S41).
2. Any member taps "Tạo mã kết nối", agrees to the notice, names the connection and picks an expiry (30, 90 or 365 days).
3. The app shows the token (`om_pat_…`) once. Copy it then; it cannot be shown again. Revoke it on the same screen at any time.

## Server URL

`https://mcp-<project number>.asia-southeast1.run.app`, with the Firebase project number `1082539481188` for the test environment (`dev`) and `1029321711137` for the real one (`prod`); each equals the `messagingSenderId` in `firebase_options_<flavor>.dart`. The AI connections screen shows the right URL for the flavor. The form `https://asia-southeast1-<project>.cloudfunctions.net/mcp` works only with a personal token, not with claude.ai's OAuth (the metadata loses `/mcp` and `/authorize` answers 404).

## Claude Code

```sh
claude mcp add --transport http ourmoney https://mcp-1029321711137.asia-southeast1.run.app   --header "Authorization: Bearer om_pat_xxxxxxxx"
```

Then ask, for example, "How much did we spend on food in November?".

## Claude Desktop

Claude Desktop starts local servers from `claude_desktop_config.json`, so reach the remote server through `mcp-remote`:

```json
{
  "mcpServers": {
    "ourmoney": {
      "command": "npx",
      "args": [
        "-y",
        "mcp-remote",
        "https://mcp-1029321711137.asia-southeast1.run.app",
        "--header",
        "Authorization: Bearer om_pat_xxxxxxxx"
      ]
    }
  }
}
```

Restart Claude Desktop after saving. Keep the token out of shared files and screenshots; if it leaks, revoke it on S41.

## Connect from claude.ai (OAuth)

claude.ai (web and phone) cannot paste a token, so the `mcp` function is also an OAuth 2.1 server (Story 14.5). The member never handles a code.

1. On claude.ai (web): Customize, Connectors, Add custom connector, then paste the server URL above (the `run.app` URL of the `mcp` function; the connector reads `/.well-known/oauth-protected-resource` there). S41 shows it in "Kết nối từ claude.ai" with a copy button. The Claude phone app uses the connector added on the web. An organization account (Team, Enterprise) may have custom connectors turned off by its admin; use a personal Claude account then.
2. claude.ai registers itself (`/register`, dynamic client registration), then sends the browser to `/authorize`. The function stores the request and redirects to the app's consent screen, `<config/app.web_origin>/connect-ai?request=<id>` (S43).
3. The member signs in, picks the household, reads the AI app's name, the domain the browser returns to and the permissions (read, propose), and taps Allow or Deny. Allow needs the same things as creating a token: AI connections on for the household, and the member's consent to AI connections. Deny returns `error=access_denied`.
4. claude.ai exchanges the one-time code (10 minutes, one use, PKCE `S256` required) at `/token` for an access token (1 hour, `om_oat_…`) and a refresh token (30 days, `om_ort_…`, rotated on every use). Using an old refresh token again, or a code twice, revokes the whole grant.
5. The connection appears on S41 labeled "claude.ai" and is revoked there like a token. Leaving or being removed from the household, deleting the account or the household, and `revokeMcpToken` revoke it too. `/revoke` (RFC 7009) also works.

Scopes are `ledger:read` (always) and `ledger:propose`; without the second, the `propose_*` tools are not listed. Every request is checked again exactly as for a personal token.

Setup, once per environment:

- Set `config/app.web_origin` to the web app's origin: `https` (or `http://localhost` / `http://127.0.0.1` on the Emulator), no path. Without it `/authorize` answers a `server_error`. Use the `dev` web origin for `dev` and the production origin for `prod`.
- The issuer is taken from the request's host (`https`, or `http` for `localhost` / `127.0.0.1`), so no other setting is needed; the function must be called at its own URL, not through a path prefix.
- Redirect URIs are limited to `https` and `http` to `localhost` / `127.0.0.1`; an exact match is required (only the port may change on loopback).
- `cleanupMcpOAuth` (not deployed since 02/01/2027, see `UNUSED_JOBS`) runs daily and deletes expired requests and codes, grants whose refresh token expired or that were revoked over 30 days ago, and clients unused for 30 days.
- Server only: `mcp_oauth_clients`, `mcp_oauth_requests`, `mcp_oauth_codes` and `mcp_oauth_grants` are closed to every client by `firestore.rules`. Tokens and codes are stored as HMAC-SHA256 with `MCP_TOKEN_PEPPER` only. Dynamic registration is open by design, limited to 20 registrations an hour per address by the SDK.

Manual check by Vuong after a `dev` deploy: add the connector with the `dev` server URL, allow it in the app, ask Claude to read the book and to propose a transaction, then revoke it on S41 and see the next call fail. Record the result in the Verification section of the story.

## Errors

| Status | Meaning |
|--------|---------|
| 401 | No token, or the token is wrong, expired or revoked. `WWW-Authenticate: Bearer` is set, with `resource_metadata` pointing at the OAuth discovery document. |
| 403 | The token is fine but the member may not connect now (left, removed, account or household deleted, AI connections off). The body says which. |
| 405 | Only `POST` is served. |
| 429 | Over the rate limit; try again in a minute. |

A tool that gets a bad argument (a range over 366 days, a date that is not `YYYY-MM-DD`, an unknown account) answers with an error result, not an HTTP error.

## Operators

- Logs are structured and carry only `token_id`, the tool, the row count, the result and the duration; never the token, amounts, notes or names.
- The token HMAC uses the `MCP_TOKEN_PEPPER` secret (see `docs/firebase-environments.md`).
- The function has no App Check (an outside client has no token for it) and no CORS.
- `expireProposals` (not deployed since 02/01/2027, see `UNUSED_JOBS`) runs every 60 minutes and sets `expired` on pending proposals past `expires_at`. It needs the collection-group index on `proposals` (`status`, `expires_at`) in `firestore.indexes.json`; deploy the indexes before, or together with, the Functions, and check the first run in the logs.
- `config/app` may set `web_origin` (OAuth, see above), `mcp_rate_limit_per_minute` (default 60) and `mcp_max_pending_proposals` (default 100).
