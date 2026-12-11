# OurMoney MCP server

The `mcp` HTTP function lets a member's AI (Claude) read the book. It speaks MCP over Streamable HTTP, without sessions, and answers in JSON (AD-26). This version only reads; the tools that propose changes come with Story 14.3.

## What the AI can see

The AI sees what the member sees in the app, and no more:

- `list_accounts`: the money accounts and funds of the shared book, and the member's own private funds. IDs, names, types and currencies, never balances.
- `list_categories`: the categories that are not hidden, two levels (`parent_id` is `null` for a top-level one), with IDs.
- `list_transactions(from, to, cursor, filter)`: transactions of the shared book and of the member's own private zone, by `occurred_on` (`YYYY-MM-DD`). At most 366 days per call and 500 rows per page; pass `next_cursor` back as `cursor` for the next page. `filter` takes `kind` (`income`, `expense`, `transfer`), `account_id` and `category_id`. Amounts are integers in the currency's minor unit, with the ISO 4217 code. A transfer to another member's private fund shows as "Quỹ riêng của <name>"; nothing of their private zone is read.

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

A tool that gets a bad argument (a range over 366 days, a date that is not `YYYY-MM-DD`) answers with an error result, not an HTTP error.

## Operators

- Logs are structured and carry only `token_id`, the tool, the row count, the result and the duration; never the token, amounts, notes or names.
- The token HMAC uses the `MCP_TOKEN_PEPPER` secret (see `docs/firebase-environments.md`).
- The function has no App Check (an outside client has no token for it) and no CORS.
