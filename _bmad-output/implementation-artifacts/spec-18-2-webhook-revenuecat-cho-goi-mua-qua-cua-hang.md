---
title: 'Story 18.2: Webhook RevenueCat cho Gói mua qua cửa hàng'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: '5a0d38cd854776680d66b0282067445c8840920a'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-18-context.md'
warnings: ['oversized']
deferred:
  - summary: >-
      A REFUND, EXPIRATION or CANCELLATION that arrives before its INITIAL_PURCHASE is stored as ignored and never revokes the later source.
    evidence: |-
      RevenueCat delivers in order in practice; a tombstone by store_ref or a retryable status would settle it. Unverified medium.
    location: >-
      functions/src/commands/revenuecat_webhook.ts
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** A Plan bought in a store (Google Play through RevenueCat) cannot become an entitlement source, so a purchase, renewal, expiry or refund never changes a household's Plan.

**Approach:** Add the HTTP function `revenueCatWebhook` (POST, secret `REVENUECAT_WEBHOOK_SECRET`, idempotent by `event.id` in `revenuecat_events`) that creates, updates, expires, revokes or transfers a `store` source and recomputes the household Plan with the Story 18.1 helpers; write `docs/plans.md`.

## Boundaries & Constraints

**Always:** Spine AD-5 (HTTP exception like `mcp`), AD-33. Constant-time secret check; wrong or missing secret → 401, nothing written. Event ID, source and plan changes in one transaction, reads before writes. Log and audit rows carry IDs and event type only, never payment data (price, store transaction, receipts). A source is identified by `store_ref` = `original_transaction_id`. Tier from the RevenueCat entitlement id (`premium`, `ai_ultra_plus`; the higher wins). Auto-apply only when the owner has exactly one eligible household (reuse `readEligibleHouseholds`, `touchHousehold`, `writePlanChange`). A revoked source is never revived.

**Never:** No call to RevenueCat; no live project, deploy or secret creation (Secret Manager setup is a manual step, documented); no client-side code or UI; no admin/promo code; no deleting sources; no editing the `refund_after_use` consumer (Story 18.7).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Bad secret | header missing/wrong | 401, no writes | — |
| Not POST / bad body | GET, no event id, unsafe id | 405 / 400, no writes | — |
| New purchase | INITIAL_PURCHASE, known uid, known entitlement | `store` source created (auto-applied if one eligible household), plan recomputed, event stored | — |
| Renewal etc. | RENEWAL, PRODUCT_CHANGE, UNCANCELLATION for known `store_ref` | tier, `expires_at`, `will_renew: true` updated, plan recomputed | — |
| Expiration | EXPIRATION | `expires_at` set to the event's, plan recomputed, source kept | — |
| Cancellation | CANCELLATION without refund | only `will_renew: false` | — |
| Refund | REFUND, or CANCELLATION with `cancel_reason: CUSTOMER_SUPPORT` | `revoked_at`, `reason: store_refund`, plan recomputed; `refund_after_use` flag (open, one per uid) when active ≥ 3 days | — |
| Transfer | TRANSFER `transferred_to` uid | source `owner_uid` → new uid, `applied_hid` null, old household recomputed | unknown new uid → ignored |
| Unknown uid / product | no such Auth user, unknown entitlement | 200, no source, event stored as `ignored`, structured log without payment data | — |
| Repeat / race | same `event.id` twice or in parallel | one effect; later calls 200 | — |
| Stale event | older than stored `last_event_ms` | ignored (200) | — |

</intent-contract>

## Code Map

- `functions/src/commands/mcp.ts` -- HTTP function template (`onRequest`, region, `defineSecret`).
- `functions/src/commands/expire_entitlements.ts` -- `jobWrites(transaction)` for transactions outside a Command.
- `functions/src/plan/{entitlement_apply,recompute_household_plan}.ts` -- `touchHousehold`, `writePlanChange`, `readEligibleHouseholds`, `PlanRow`, `ENTITLEMENTS_COLLECTION`.
- `functions/src/command/{audit_log,logger}.ts` -- audit row builder and structured log (add new event name for the webhook).
- `functions/test/plan_entitlements.test.ts`, `test/support/members.ts` -- seeding templates.
- `test/rules/firestore.test.ts` -- `UNMATCHED_DOCUMENTS` (server-only collections denied by default).

## Tasks & Acceptance

**Execution:**
- `functions/src/plan/revenuecat_event.ts` -- pure parse of a payload into a typed event, tier mapping, refund detection.
- `functions/src/commands/revenuecat_webhook.ts` -- core `processRevenueCatEvent(db, event, now)` and `handleRevenueCatRequest`, secret check, `revenueCatWebhook` export.
- `functions/src/index.ts`, `functions/src/command/logger.ts` -- export and log event names.
- `functions/test/fixtures/revenuecat/*.json` -- one sample payload per event type.
- `functions/test/revenuecat_webhook.test.ts` -- Emulator tests: every event type, wrong secret, repeat, unknown uid and product, parallel same id, refund flag, transfer, auto-apply.
- `test/rules/firestore.test.ts` -- add `revenuecat_events/e1` and `fraud_flags/f1` to the denied documents.
- `docs/plans.md` -- English operations notes: webhook setup for `dev`/`prod`, entitlements, refunds via Play Console and RevenueCat, Apple Offer Codes later.

**Acceptance Criteria:**
- Given the Story 18.2 acceptance criteria in `epics.md`, when the targeted tests run, then they pass without calling RevenueCat.

## Spec Change Log

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 31 findings — high 0, medium 2, low 5, false 0, maybe-false 24 (merged by cause: 10 distinct)
- findings:
  - `[medium]` `[patch]` TRANSFER payload has no original_transaction_id, so the source was never found — transfer now moves every open store source of `transferred_from`; fixture and tests changed to the real shape
  - `[low]` `[patch]` parser mutated the request's entitlement_ids array — copied
  - `[low]` `[patch]` event for a purchase now owned by another user could update it — ignored when `app_user_id` differs from the owner
  - `[low]` `[patch]` EXPIRATION sets will_renew false but docs did not say so — docs updated
  - `[maybe-false]` `[defer]` refund/expiry before purchase (out of order) — recorded in deferred
  - `[low]` `[reject]` lifetime purchase without expiration is ignored — AD-33 allows null expiry for `grant` only
  - `[low]` `[reject]` refund-after-use measured from `starts_at`, not the renewal period — the epic says "nguồn đã hiệu lực ≥ 3 ngày"; threshold is an assumption
  - `[low]` `[reject]` SANDBOX events reach prod — docs require separate RevenueCat projects per environment
  - `[low]` `[reject]` auto-apply on renewal after an owner un-applied, Auth lookup on duplicates, 401 log volume, event retention, aliases, equal timestamps, shared test clock, missing owner_uid, EXPIRATION extending expiry — negligible or by design; fix adds branches

## Auto Run Result

Status: done
- Summary: `revenueCatWebhook` HTTP function (secret check in constant time, idempotent by `event.id`, per-type effects on `store` sources, auto-apply, plan recompute, `refund_after_use` flag, audit row), event parser, sample fixtures, Emulator tests, rules-denied list, `docs/plans.md`.
- Files: `functions/src/commands/revenuecat_webhook.ts`, `functions/src/plan/revenuecat_event.ts`, `functions/src/index.ts`, `functions/src/command/logger.ts`, `functions/test/revenuecat_webhook.test.ts`, `functions/test/fixtures/revenuecat/*.json`, `test/rules/firestore.test.ts`, `docs/plans.md`.
- Review: 4 patches (1 medium, 3 low), 1 deferred, rest rejected as logged. Follow-up review recommended: false.
- Verification: functions lint and build clean; `revenuecat_webhook.test.ts` and `plan_entitlements.test.ts` pass (49); rules `firestore.test.ts` passes (299). Integration tests: none for this story.
- Residual risks: Secret Manager secret, deploy and RevenueCat dashboard setup are manual (documented); out-of-order events deferred.

## Design Notes

RevenueCat has no `REFUND` type in its own docs; a refund is `CANCELLATION` with `cancel_reason: CUSTOMER_SUPPORT`. Both forms are handled. The 3-day threshold is an `[ASSUMPTION]` from the epic.

## Verification

**Commands:**
- `dart format`, `flutter analyze`, `dart run tool/check_imports.dart` -- expected: clean (no Dart change expected).
- `npm --prefix functions run lint`; `node --test --test-concurrency=1 test/revenuecat_webhook.test.ts` inside `functions/`; rules test file -- expected: pass.
- `flutter test integration_test` -- none for this story (no UI).
