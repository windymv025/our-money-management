# Market prices (gold and exchange rates)

`refreshMarketPrices` (Story 16.3, AD-31, FR-68) is a scheduled Cloud Function v2 in `asia-southeast1`. It runs every hour from 07:00 to 22:00 Vietnam time (`0 7-22 * * *`), fetches public prices and writes the shared snapshot `market_prices/latest`. The app never calls those sources; signed-in users only read the snapshot. Prices are suggestions: a household's rate changes only by the owner (Story 16.4).

Code: `functions/src/market-prices/` (`sources.ts` parsers, `refresh.ts` checks and writing), `functions/src/commands/refresh_market_prices.ts` (the schedule). Tests use the recorded answers in `functions/test/fixtures/market-prices/` and a fake `fetch`; none calls a real source.

## Sources and terms of use

Checked on 13/12/2026 (read on the public pages and by one request to each source). Nothing here is legal advice; a source marked "not enabled on prod" runs on `dev` only until Vuong checks the terms or gets permission. Enabling it on `prod` is an "Ask Vuong" action (`termsVerified: true` in `sources.ts`).

| Source | Kind | Order | Endpoint | Key | Terms and attribution | `prod` |
| --- | --- | --- | --- | --- | --- | --- |
| Vietcombank rate list | exchange rates (buy by transfer) | 1 | `portal.vietcombank.com.vn/Usercontrols/TVPortal.TyGia/pXML.aspx` | none | The file says "For reference only. Only one request every 5 minutes!" (the function asks once an hour). No written permission. | enabled (Vuong, 31/12/2026) |
| ExchangeRate-API Open Access | exchange rates (fallback) | 2 | `open.er-api.com/v6/latest/USD` | none | Free, no key; needs attribution ("Rates By Exchange Rate API", link to exchangerate-api.com) wherever its rates show (the UI of Story 16.4 must carry it); updates once a day. | enabled |
| SJC price service | gold | 1 | `sjc.com.vn/GoldPrice/Services/PriceService.ashx` (POST) | none | The service behind sjc.com.vn price table; no written permission. The old `/xml/tygiavang.xml` feed answers 404. On 31/12/2026 it answers 403 with a Cloudflare browser check; we do not work around it. | not enabled |
| PNJ price service | gold (backup seller) | 2 | `edge-api.pnj.io/ecom-frontend/v1/get-gold-price` | none | The service behind pnj.vn price table; no written permission. | enabled (Vuong, 31/12/2026) |

DOJI was considered on 31/12/2026 and not added: `banggia.doji.vn` sends its prices encrypted, so reading them needs DOJI's permission. If PNJ or Vietcombank asks us to stop, set its `termsVerified` to `false` and deploy the Functions.

No source needs an API key, so no Secret Manager secret is bound. If one needs a key later, add it with `defineSecret` and bind it on the function; the secret must exist before the deploy.

Price keys in `gold.{price_key}`: `sjc_bar`, `sjc_ring`, `sjc_jewelry_9999`, `pnj_ring_9999`, `pnj_jewelry_9999`. The SJC bar has a backup: when SJC fails, the PNJ price of the same SJC bar fills `sjc_bar` (its `source` says `pnj`); the other keys have no backup. Gold is VND for 1 chi (SJC gives VND for 1 luong, divided by 10; PNJ gives thousand VND for 1 chi). A Household gold type follows one key through its `price_key`.

## In the app

A gold type follows a price only when a person picks a product under "Nguồn giá" (S54): the field lists the products of the snapshot and fills in the buy-in price for the unit. "Thêm Tiền tệ phụ" fills in the market rate too. Later prices come through "Cập nhật giá" or the owner's auto-apply; a private gold type is only ever updated by hand.

## Checks

- A source that fails (HTTP error, 10 second timeout, changed format) keeps its last good prices with the old `fetched_at`, and `sources.{id}.consecutive_failures` goes up.
- A price that is not positive, or whose `sell` is below its `buy`, is dropped.
- A price that moved more than 15% (gold, judged on `buy`) or 5% (rates) from the snapshot is held in `market_prices/pending` (clients cannot read it) and taken only when the next run reports the same price.
- A key an earlier source of the same kind filled in this run is not taken from the backup.
- `config/app.market_prices_enabled = false` makes the function exit at once. A missing field means on.
- Sources with `termsVerified: false` run only on `ourmoney-dev` and the Emulator (an allow list, so an unknown project never runs them); on `ourmoney-prod` only verified ones run.
- A file that parses but has no usable price counts as a failure. A held price waits at most 12 hours for its second report. `latest` and `pending` are written in one batch.
- One structured log per run (`market_prices_refreshed`: source ids, status, price counts, error class, HTTP status, duration); no prices, names or `audit_log` row.

## Monitoring (manual step, "Ask Vuong": cloud resource change)

Create these in Cloud Monitoring of `ourmoney-dev` (and later `ourmoney-prod`) once; the repo cannot do it.

1. A source failed 6 runs in a row: the run itself logs `severity=ERROR` with `failing_sources` (ids) when a source has `consecutive_failures >= 6`. Alert on the filter `jsonPayload.message="market_prices_refreshed" AND severity=ERROR` (resource: the `refreshMarketPrices` function).
2. `updated_at` older than 24 hours: alert on the absence of `jsonPayload.message="market_prices_refreshed"` entries with `jsonPayload.accepted_count>0` for 24 hours (a log-based metric on that filter, with an absence condition).

The snapshot itself also tells the app: older than 24 hours shows "may be stale", older than 72 hours removes Apply (Story 16.4).
