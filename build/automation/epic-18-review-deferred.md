# Epic 18 review: deferred findings

Fixed (commits `fix(plan): ...`): admin reason readable by the owner (moved to server-only `entitlement_admin_notes`), one redeem per user and batch (deterministic redemption ID), stale TRANSFER, web timer cap in `planOverTime`, stuck redeem button, plan-sources load error, promo batch codes overwritten, stale user search.

Deferred:
- **Disabled account keeps working up to 1 h (medium).** Already-issued ID tokens stay valid; this is how Firebase Auth works and the refresh tokens are revoked. A per-Command `checkRevoked` costs an Auth call on every Command. Revisit if abuse shows.
- **Rotating `device_id` evades device rate limit (low-medium).** Client-supplied by design; the uid limit, `redeem_blocked` and fraud flags still apply.
- **DAU/WAU/MAU use `last_active_on` (low-medium).** Known limit of the one-field marker in Story 18.4; changing it needs a design change.
- **No purge of admin meta/promo/fraud docs on account delete; `deleteOldActivity` full scan (low).** Not harmful yet; needs a retention decision.
- **`adminGetUser` audit `target: 'users'`; codes written in `afterCommit` (low).** Spec-defined shape; low value.
- **`planSummaryFromData` ignores `starts_at` (low).** All sources start at creation today.
- **`_whole` count parsing, `themeEntitlement` subscribe gap, `admin_reauth` ref after dispose, overview day parse (low).** Server sends whole counts; the rest are narrow races or cosmetic.
