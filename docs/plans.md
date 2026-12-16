# Plans and entitlement sources: operations

How a household gets a paid Plan, and what the operator does by hand. The model is spine AD-33: every source is a document in `entitlements/{id}` (`source`: `store`, `grant` or `promo`), written only by the server; `households/{hid}/server/plan` is the summary the app reads.

## Store purchases (RevenueCat webhook)

The HTTP function `revenueCatWebhook` (region `asia-southeast1`, POST only) turns RevenueCat events into one `store` source per purchase (`store_ref` = the original transaction ID).

| Event | What the function does |
|-------|------------------------|
| `INITIAL_PURCHASE`, `RENEWAL`, `PRODUCT_CHANGE`, `UNCANCELLATION` | Creates or updates the source (`tier`, `expires_at`, `will_renew: true`); applies it to the buyer's household when they have exactly one eligible household; recomputes the Plan |
| `EXPIRATION` | Keeps the source, sets `expires_at` to the event's and `will_renew: false`, recomputes |
| `CANCELLATION` | Only `will_renew: false`; the Plan stays until `expires_at` |
| `REFUND`, or `CANCELLATION` with `cancel_reason: CUSTOMER_SUPPORT` | Sets `revoked_at`, `reason: store_refund`, recomputes; opens a `refund_after_use` fraud flag when the source was active 3 days or more |
| `TRANSFER` | Moves every open store source of the old user (`transferred_from`) to the new user (`transferred_to`), unapplied; the payload carries no purchase ID |

Events about an unknown user or entitlement get `200` and nothing is written. A repeated `event.id` does nothing twice (`revenuecat_events/{event.id}`). Logs and audit rows hold IDs and the event type only.

### Setup, once per Firebase project (`dev`, `prod`)

These are manual steps. Deploying to `prod` is an "Ask Vuong" action.

1. In RevenueCat, create the entitlements `premium` and `ai_ultra_plus` and attach the Play products to them. Set the RevenueCat app user ID to the Firebase `uid` (`Purchases.logIn(uid)`); the function treats any other ID as unknown.
2. Create a long random value and store it in Secret Manager as `REVENUECAT_WEBHOOK_SECRET` (`firebase functions:secrets:set REVENUECAT_WEBHOOK_SECRET --project <dev|prod>`).
3. Deploy the function (`--only functions:revenueCatWebhook`) and copy its URL.
4. In RevenueCat, Project settings, Integrations, Webhooks: add the URL, and put the same value in the Authorization header field. Use the sandbox RevenueCat project against `dev` and the production one against `prod`.
5. Send RevenueCat's "Send test event". The function answers `200` and stores it as `ignored` (type `TEST`).

A wrong or missing header gets `401` and nothing is written; rotate the secret in both places together.

### Refunds and revoking a purchase

OurMoney never revokes a store purchase itself (the admin Command rejects it). To refund or cancel, use Google Play Console (Order management) or RevenueCat (customer page); the refund event arrives by webhook and revokes the source. A refunded source shows "Đã thu hồi" in the app.

### Apple Offer Codes (iOS, later)

When iOS ships, Apple Offer Codes are redeemed in the App Store, not in the app (App Store rule 3.1.1): they arrive through RevenueCat like any other purchase, so no new function is needed. The app has no code-entry row and no outside link on iOS.

## Tests

`functions/test/revenuecat_webhook.test.ts` runs the sample payloads in `functions/test/fixtures/revenuecat/` against the Emulator. No test calls RevenueCat.
