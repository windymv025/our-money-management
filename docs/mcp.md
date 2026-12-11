# OurMoney MCP server

The `mcp` HTTP function lets a member's AI (Claude) read the book. It speaks MCP over Streamable HTTP, without sessions, and answers in JSON (AD-26). It reads the book and proposes changes; only the member, in the app, decides what goes into the book.

## What the AI can see

The AI sees what the member sees in the app, and no more:

- `list_accounts`: the money accounts and funds of the shared book, and the member's own private funds. IDs, names, types and currencies, never balances.
- `list_categories`: the categories that are not hidden, two levels (`parent_id` is `null` for a top-level one), with IDs.
- `list_transactions(from, to, cursor, filter)`: transactions of the shared book and of the member's own private zone, by `occurred_on` (`YYYY-MM-DD`). At most 366 days per call and 500 rows per page; pass `next_cursor` back as `cursor` for the next page. `filter` takes `kind` (`income`, `expense`, `transfer`), `account_id` and `category_id`. Amounts are integers in the currency's minor unit, with the ISO 4217 code. A transfer to another member's private fund shows as "Quỹ riêng của <name>"; nothing of their private zone is read.

## What the AI can propose

Three more tools, listed only for an owner or an editor who may record (a viewer or a temporarily locked editor sees just the three read tools):

- `propose_transaction(kind, amount, account_id, to_account_id?, category_id?, occurred_on, time?, note?)`: a new income, expense or transfer. IDs come from `list_accounts` and `list_categories`. The server checks that the accounts are yours and not hidden, that the amount is a non-zero integer, that the category is of the right kind, and that a transfer has two different accounts of one currency and no category. The currency is the account's.
- `propose_edit(target_id, changes)`: changes to a transaction you may edit in the app (`target_id` from `list_transactions`); only the fields in `changes` change, and `category_id: null` takes the category off.
- `propose_delete(target_id)`: the delete of such a transaction.

A proposal is only stored, as `pending`, in the member's private zone (`private/{membership_id}/proposals`); nothing reaches the book until the member confirms it in the app. It expires after 7 days (a scheduled job sets `expired`). At most 100 proposals may wait per member (`config/app.mcp_max_pending_proposals`). An edit or delete keeps the transaction's `edited_at` so the app can warn if it changed since. Each proposal writes one `audit_log` row with the tool, the token ID and the proposal ID, never an amount or a note.

The server checks a proposal only when it is made. The app must check it again when the member confirms (accounts, categories and the transaction may have changed since), and may not resolve one after its `expires_at`. A proposal is not removed when its token is revoked; the member still sees it, with the name of the AI app, and can dismiss it.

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

`https://asia-southeast1-<project>.cloudfunctions.net/mcp`, with `<project>` set to `ourmoney-dev` for the test environment and `ourmoney-prod` for the real one. The AI connections screen shows the right URL for the flavor.

## Claude Code

```sh
claude mcp add --transport http ourmoney https://asia-southeast1-ourmoney-prod.cloudfunctions.net/mcp \
  --header "Authorization: Bearer om_pat_xxxxxxxx"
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
        "https://asia-southeast1-ourmoney-prod.cloudfunctions.net/mcp",
        "--header",
        "Authorization: Bearer om_pat_xxxxxxxx"
      ]
    }
  }
}
```

Restart Claude Desktop after saving. Keep the token out of shared files and screenshots; if it leaks, revoke it on S41.

## Errors

| Status | Meaning |
|--------|---------|
| 401 | No token, or the token is wrong, expired or revoked. `WWW-Authenticate: Bearer` is set. |
| 403 | The token is fine but the member may not connect now (left, removed, account or household deleted, AI connections off). The body says which. |
| 405 | Only `POST` is served. |
| 429 | Over the rate limit; try again in a minute. |

A tool that gets a bad argument (a range over 366 days, a date that is not `YYYY-MM-DD`, an unknown account) answers with an error result, not an HTTP error.

## Operators

- Logs are structured and carry only `token_id`, the tool, the row count, the result and the duration; never the token, amounts, notes or names.
- The token HMAC uses the `MCP_TOKEN_PEPPER` secret (see `docs/firebase-environments.md`).
- The function has no App Check (an outside client has no token for it) and no CORS.
- `expireProposals` runs every 60 minutes and sets `expired` on pending proposals past `expires_at`. It needs the collection-group index on `proposals` (`status`, `expires_at`) in `firestore.indexes.json`; deploy the indexes before, or together with, the Functions, and check the first run in the logs.
- `config/app` may set `mcp_rate_limit_per_minute` (default 60) and `mcp_max_pending_proposals` (default 100).
