# Epic 18 Context: Plan entitlement sources, promo codes and admin console

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A household's paid Plan can come from a store purchase, a gift from OurMoney, or a promo code. The operator gets a web-only admin console to see usage stats, grant and revoke Premium, create promo codes and handle fraud flags, without ever seeing any family's ledger data. It is the base for entitlements, and it is required before ads can be enabled on `prod` (no ads when the household has Premium from any source). OurMoney-only, no Money Manager parity. All specifics are `[ASSUMPTION]` unless stated.

## Stories

- Story 18.1: Plan entitlements from multiple sources
- Story 18.2: RevenueCat webhook for store-bought Plans
- Story 18.3: Admin claim and admin console shell
- Story 18.4: Usage markers and admin stats
- Story 18.5: User admin: grant, revoke Premium, disable account
- Story 18.6: Promo codes: create batches and redeem
- Story 18.7: Fraud flags and manual handling

## Requirements & Constraints

- Premium from any source must apply to a household; members see the source and expiry (S23 read-only Plan row, S55 Settings > Plan with "gifts and codes" list and "Apply to household").
- All writes to entitlement sources, promo data and admin data go through Commands, webhooks or jobs. Clients only read `households/{hid}/server/plan` and their own entitlements.
- No admin Command reads ledger data, household names, private zones. Admin reads only users, admin_user_meta, entitlements, promo_*, fraud_flags, admin_stats_daily, plus member counts and roles per household ID.
- Usage markers (`last_active_on`, monthly `activity` docs with days, platforms, `recorded_days`) carry no amounts or content; gated by Remote Config `usage_markers_enabled` (default false until privacy policy has CR-11). They are core processing, independent of Analytics consent. Session duration is not measured; the admin page only links to GA4.
- Fraud flags never auto-revoke, auto-lock or auto-block; the admin decides.
- Setting the `admin` claim on `prod` is an "Ask Vuong" action. Android has no admin entry.
- Test rules: pure functions with injected clock; Commands, webhooks and jobs tested on the Emulator via `firebase-functions-test`; every new collection has Rules tests; no test calls RevenueCat, GA4 or AdMob. Each screen has compact and expanded layouts; Windows goldens in the story, Linux in QA. UI strings go through ARB (vi, en).
- `plan_source_enabled` Remote Config defaults to false (Plan stays Free), so merges are safe.

## Technical Decisions

- AD-33 entitlement: root collection `entitlements/{id}` (UUID v7, server-write only, owner reads own): `owner_uid`, `source` (`store`|`grant`|`promo`), `tier` (`premium`|`ai_ultra_plus`), `applied_hid` (null = unapplied), `starts_at`, `expires_at` (null = lifetime, `grant` only), `revoked_at`, `revoked_by`, `reason`, `store_ref`, `promo_batch_id`, `created_by`, `created_at`, `server_updated_at`.
- Plans follow the recipient. A source applies to one household where the owner is Owner or Recorder (including temporarily locked). If exactly one eligible household exists, the server auto-applies. Changing household uses Command `applyEntitlement`. Leaving, removal or account deletion returns the source to unapplied.
- `effectivePlan(sources, now)` is pure, with a Dart copy in `lib/domain/plan/` and a TS copy in `functions/src/plan/`. Both run the same `test/fixtures/effective_plan_cases.json`. A source is active when not revoked, `starts_at <= now`, `expires_at` null or `> now`, and the owner is an active member. Pick the highest tier (`ai_ultra_plus` > `premium` > `free`), then the farthest expiry (null is farthest).
- Server `recomputeHouseholdPlan(hid)` writes `households/{hid}/server/plan` (`tier`, `source`, `expires_at`, trimmed `sources`, `server_updated_at`) in the same transaction as any source or member change. It is called from `leaveHousehold`, `removeMember`, `deleteAccount`, `deleteHousehold`, apply, revoke, redeem, webhook and job. Job `expireEntitlements` runs hourly, recomputes households whose source just expired and never deletes sources.
- Client: `FirestoreHouseholdPlanReader` replaces `FreeHouseholdPlanReader` (the AD-29 `HouseholdPlanReader` port), and the P3 `ThemeEntitlement` adapter reads the plan doc and runs `effectivePlan` locally, so expiry takes effect immediately. Offline uses the cache. The adapter is chosen by `plan_source_enabled`.
- Revocation: `grant` and `promo` via `adminRevokeEntitlement` (never deleted). `store` cannot be revoked from OurMoney (the console links to Play Console and RevenueCat; the Command rejects it with `failed-precondition`). Refunds arrive by webhook.
- Webhook `revenueCatWebhook` (HTTP, POST): constant-time check of `Authorization` against Secret Manager `REVENUECAT_WEBHOOK_SECRET`; wrong secret gives 401 and no writes. Idempotent by `event.id` in `revenuecat_events`. Handles INITIAL_PURCHASE, RENEWAL, PRODUCT_CHANGE, UNCANCELLATION (create or update `store` source), EXPIRATION, CANCELLATION (`will_renew:false`), REFUND (revoke, `store_refund`, and flag `refund_after_use` if active 3 days or more), and TRANSFER. Unknown uid or product gives 200 with nothing written. Log no payment data. Document setup in `docs/plans.md` (English).
- Promo: `promo_batches/{batch_id}`, `promo_codes/{code_hmac}` (ID = HMAC-SHA256 of normalized code with Secret Manager `PROMO_CODE_PEPPER`; raw code never stored), `promo_redemptions/{id}`. Code format `PREFIX-XXXX-XXXX-XXXX` (Crockford base32, 60 random bits via `crypto.randomBytes`). Raw codes are shown once at creation (CSV download), never in `audit_log`. Batch limits: prefix 2-8 A-Z, 1-10,000 codes.
- `redeemCode(code, device_hash, hid?)`: callable, online only, App Check checked inside the handler (failures counted for fraud). Normalizes the code (uppercase, strip spaces and dashes), then checks batch active, code active with uses left, caller has no redemption in the batch, and caller not blocked. Rate limits: 5/hour per uid, 10/day per device_hash. `device_hash` is recomputed on the server from `deviceId`. One transaction: increment `uses`, create redemption and `promo` source, auto-apply, recompute, audit. Errors are fixed kinds only (`invalid`, `expired`, `used_up`, `already_redeemed`, `blocked`, `rate_limited`) and never reveal that another code exists. iOS has no code-entry row and no outside link (App Store 3.1.1).
- AD-34 admin: identity is custom claim `admin: true`, set only by `tool/admin/set_admin_claim.ts` (`--project`, `--email`, `--revoke`; only `dev` or `prod`; writes `audit_log` with `actor: script`). `defineCommand` gets `requireAdmin` (`permission-denied` if the claim is missing) and `requireRecentAuthMinutes` (15 for mutating ops; `unauthenticated` with reason `reauth`). Every admin Command writes `audit_log` (`actor_uid`, `action`, `target`, `reason`), which nobody can delete. Rules deny direct client access to `admin_stats_daily`, `admin_user_meta`, `fraud_flags`, `promo_*`, `revenuecat_events` and `audit_log`, even with the claim. Admin cannot disable themselves.
- Admin Commands: `adminGetStats`, `adminSearchUsers` (email prefix, 3+ chars, max 20), `adminGetUser`, `adminGrantPlan`, `adminRevokeEntitlement`, `adminSetUserDisabled` (Admin Auth `updateUser`, revoke refresh tokens), `adminSetRedeemBlocked` (flag on `admin_user_meta` read by `redeemCode`), `adminCreatePromoBatch`, `adminListPromoBatches`, `adminSetPromoDisabled`, `adminListFraudFlags`, `adminResolveFraudFlag`.
- Admin UI: web-only route `/admin` outside the household shell. The router `redirect` allows entry only with the claim in a refreshed ID token, otherwise goes to `/home`. Code lives in `presentation/admin`, `domain/admin`, and port `lib/services/admin_api.dart` with a callable adapter in `lib/services/impl/admin/`. The UI never queries Firestore. A `reauth` error opens a re-login dialog, then retries once.
- Usage markers: app writes once per VN-time day (`users/{uid}.last_active_on` plus `activity/{YYYY-MM}` with `arrayUnion` of `days` and `platforms`). `LedgerWriter` emits a content-free "written" signal, so `recorded_days` is added at most 2 writes per user per day, and days are never derived from ledger data. Decision is the pure `shouldWriteUsageMarker`. Rules: self-write only, `last_active_on` within 1 day of server time, days 1-31, platforms `android`|`web`|`ios`.
- Job `aggregateAdminStats` (01:00 Vietnam time) writes `admin_stats_daily/{d}`: totals, signups, dau/wau/mau via `count()`, stickiness, recorders_dau, buckets (1, 2-7, 8-20, 21+), platforms, `premium_by_source`. It also writes `admin_user_meta` and deletes `activity` older than 13 months. It is idempotent, with the math as pure TS in `functions/src/admin/stats.ts`.
- Fraud rules are pure TS in `functions/src/admin/fraud.ts`. They create `fraud_flags` (`kind`, `uid`, `evidence` as counts and IDs only, `status: open`) with no duplicates when an open flag of the same kind and uid exists. Kinds: `shared_device` (3+ accounts from one device_hash in 30 days), `redeem_burst` (5+ in 10 minutes), `app_check_failures` (3+ in 24 hours), `refund_after_use`, `plan_mismatch`.
- AD-29 essentials: `HouseholdPlanReader` is the single port for the household's Plan (P1-P2 always Free). Ads, announcement audience (`all`|`free`|`paid`) and theme entitlement read it. Remote Config goes through `FeatureFlags`. Notification and banner routes use a same-origin allowlist (`/plan` has no screen before P3 and falls back to `/home`). RevenueCat stays inside `services/impl/`.
- Conventions: Commands via `defineCommand` (sign-in check, `server_updated_at`, one `audit_log` row, structured log). IDs are UUID v7. Analytics, logs and flags never carry amounts or names.

## UX & Interaction Patterns

- Screens: S23 household settings (Plan row), S55 Settings > Plan (gifts and codes, apply sheet, redeem-code sheet), and S56 Overview (`admin-stat-tile`, `chart-frame` with table form, empty-state). S57 user search (`settings-row` list), S58 user detail (grant, revoke, lock, block redeem, each with a required reason in `confirm-dialog`, 200 chars max), S59 promo batches (codes shown once, CSV download, warning), S60 fraud flags (plain-language text per kind, tap goes to S58, resolve with a required note).
- The admin shell has a top bar "Quản trị OurMoney" with an environment chip (`dev` neutral, `prod` error-container) and a "Về app" button. Navigation is Overview, Users, Promo codes, Fraud flags. Entry is the last sidebar item (expanded) or the last S34 row (compact).
- Offline disables apply and redeem buttons with "Cần mạng". The redeem error strings are fixed ARB messages. A revoked source shows "Đã thu hồi" plus a contact-support hint.
- Every screen needs compact and expanded layouts, 200% text and semantics. Integration tests call `takeScreenshot`.

## Cross-Story Dependencies

- 18.1 is the base: the entitlement model, `effectivePlan`, `recomputeHouseholdPlan` and `applyEntitlement` are used by 18.2, 18.5 and 18.6.
- 18.3 provides `requireAdmin` / `requireRecentAuthMinutes`, the Rules lockdown, the shell and `AdminApi`, which 18.4-18.7 build on.
- 18.2 creates the `refund_after_use` flag that 18.7 consumes. 18.6 `redeemCode` feeds the redemption flags of 18.7. 18.5 `adminSetRedeemBlocked` is read by `redeemCode`.
- External: Epic 2 (Households, Commands), Story 1.6 (consent), Story 1.10 (Remote Config), Story 12.9 (`HouseholdPlanReader`). Epic 17 ads use the plan port and need this epic before ads are enabled on `prod`. The later paid-plan purchase screen (FR-33) only adds the `store` source.
