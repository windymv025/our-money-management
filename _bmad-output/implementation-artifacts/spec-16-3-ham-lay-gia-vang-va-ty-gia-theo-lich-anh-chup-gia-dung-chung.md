---
title: 'Story 16.3: Hàm lấy giá vàng và tỷ giá theo lịch, ảnh chụp giá dùng chung'
type: 'feature'
created: '2026-12-13'
status: 'done'
baseline_revision: '3b11966e38f51480dba229e4a69edf79b7b9a68e'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-16-context.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: []
deferred:
  - summary: >-
      The ExchangeRate-API fallback refreshes `fetched_at` every hour although the source updates once a day, so Story 16.4's 24/72 hour freshness (on `fetched_at`) will not age that data; and ER-API attribution ("Rates By Exchange Rate API") must appear in the 16.4 UI.
    evidence: |-
      Intent and blind reviewers; `source_time` carries the real age.
    location: >-
      functions/src/market-prices/refresh.ts
    severity: medium
  - summary: >-
      `marketSnapshotProvider` surfaces a Firestore stream error (permission-denied after sign-out) as AsyncError; no first-run absolute plausibility bounds; the bootstrap wiring of the repository has no test; the Dart contract test uses a fake Firestore, not the Emulator.
    evidence: |-
      Edge-case, blind and verification-gap reviewers; the 16.4 UI decides the error display, and the epic QA run shows a real snapshot.
    location: >-
      lib/app/providers.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** The app has gold and exchange-rate fields but no price data: people type every price by hand. Story 16.3 in `_bmad-output/planning-artifacts/epics.md` (lines 5770–5806) is the contract; its ACs are the intent.

**Approach:** A scheduled function `refreshMarketPrices` fetches public sources into the shared `market_prices/latest` (server only writes), with checks; the app gets a read-only `MarketPricesRepository` with one listener and a `MarketSnapshot` entity.

## Boundaries & Constraints

**Always:** The app never calls a price source. The function reads no household data and writes no `audit_log`. Prices are decimal strings (AD-10, AD-31). A failing source keeps its last good price with the old `fetched_at`. Logs carry source ids, counts and error classes only. Tests never use the real network (recorded fixtures plus a fake `fetch`). Sources with unchecked terms run on `dev` only.

**Never:** No price UI, `effectiveRate`, `marketRateToMain`, Apply or auto-apply (Story 16.4). No Cloud Monitoring or Secret Manager changes and no deploy by this session (Ask Vuong / run script). No change to a household's rate or a stored transaction.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| All sources good | four recorded answers | `latest` with `gold`, `fx`, `sources` ok, `schema_version` 1 | — |
| One source fails | SJC answers 503 | its old price and `fetched_at` kept, `consecutive_failures` +1; others updated | counted, log row `error` |
| Timeout / changed format | fetch throws `TimeoutError`; bad files | source `error`; backup source fills missing keys | no throw |
| Invalid price | `sell < buy`, zero | that price dropped | — |
| Big jump | gold +20% / rate +10% | held in `pending`; taken when the next run gives the same price | else pending replaced |
| Switch off | `config/app.market_prices_enabled = false` | exits, no fetch, no write | — |
| Never fetched | no document | `MarketSnapshot()` empty | — |

</intent-contract>

## Code Map

- `functions/src/market-prices/sources.ts` -- four sources: Vietcombank (XML, `Transfer` rate), ExchangeRate-API (JSON, fallback), SJC (POST JSON, per luong ÷ 10), PNJ (JSON, thousand VND per chi); pure `parse`, `termsVerified` flag.
- `functions/src/market-prices/refresh.ts` -- `runRefresh`: fetch (10 s, User-Agent), checks, `pending`, write `latest`, one log.
- `functions/src/commands/refresh_market_prices.ts`, `functions/src/index.ts` -- `onSchedule` `0 7-22 * * *` Asia/Ho_Chi_Minh, `asia-southeast1`; prod allows only verified sources.
- `functions/src/command/logger.ts` -- `market_prices_refreshed`, `source_results`, `accepted_count`.
- `firestore.rules` -- `market_prices/{docId}`: signed-in read, no client write.
- `lib/domain/money/market_snapshot.dart`, `market_prices_repository.dart` -- entity and port; `lib/data/firestore/firestore_market_prices_repository.dart`, `lib/data/memory/memory_market_prices_repository.dart` -- adapters; `lib/app/providers.dart` (`marketSnapshotProvider`, signed-out gives empty), `bootstrap.dart` wiring.
- `docs/market-prices.md` -- sources, terms check, attribution, monitoring steps.
- Tests: `functions/test/market_prices_sources.test.ts`, `refresh_market_prices.test.ts`, fixtures in `functions/test/fixtures/market-prices/`; `test/rules/firestore.test.ts`; `test/contract/market_prices_contract.dart` with the memory and Firestore-adapter tests; `test/app/market_snapshot_provider_test.dart`.

## Tasks & Acceptance

**Execution:**
- Done as in the Code Map; the fixtures are real answers of the sources recorded on 12–13/12/2026, trimmed.
- Spec deviation: `fast-xml-parser` (AD table) is not added; the Vietcombank file is read with a small attribute parser and SJC/PNJ serve JSON.
- Backup gold seller is PNJ (public, no key); the SJC XML feed named in the planning no longer exists.

**Acceptance Criteria:**
- Given the recorded answers, when `runRefresh` runs, then `market_prices/latest` has the AD-31 shape with decimal-string prices.
- Given a failing, timing-out or malformed source, when the run ends, then its prices stay, `consecutive_failures` rises and other sources are unaffected.
- Given `sell < buy` or a jump over 15% / 5%, when the run ends, then the price is dropped, or held until the next run repeats it.
- Given the switch is off, when the function runs, then nothing is fetched or written.
- Given the rules, when a client reads or writes `market_prices/latest`, then only a signed-in read succeeds.
- Given the app, when a user is signed in, then one listener gives `MarketSnapshot` (cache offline, empty if never fetched).

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: 41 findings from four layers (duplicates merged below) — high 1, medium 5, low 9, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` prod gate failed open when `GCLOUD_PROJECT` was unset or renamed — now an allow list (`allowsUnverifiedSources`), with a unit test.
  - `[medium]` `[patch]` rules matched `market_prices/{docId}`, so clients could read `pending` — rule is now `market_prices/latest`; rules test added.
  - `[medium]` `[patch]` a source that parsed but gave no usable price was marked ok — now a `NoUsablePriceError` failure; test added.
  - `[medium]` `[patch]` a held price could be confirmed days later — `held_at` and a 12 hour limit; test added.
  - `[medium]` `[patch]` PNJ keys never overlapped SJC keys, so the gold backup filled nothing for the SJC bar — PNJ's SJC row now fills `sjc_bar`; tests added.
  - `[low]` `[patch]` the 6-failure alert could not be built from a nested array — the run logs `severity=ERROR` and `failing_sources`; docs and test updated.
  - `[low]` `[patch]` `latest` and `pending` written separately — one batch. Dart `_priceOf` accepted `1e5` — strict decimal check.
  - `[medium]` `[defer]` ER-API `fetched_at` hides staleness; attribution owner (Story 16.4).
  - `[low]` `[defer]` stream error handling, first-run plausibility bounds, bootstrap wiring test, Dart contract on a fake rather than the Emulator.
  - `[low]` `[reject]` sell price not judged for jumps (gold is valued by buy; `sell >= buy` is checked); `0` rounding and month rollover in dates (unreachable from the sources); bootstrap injection (not needed); no log when disabled (the schedule shows it); concurrent runs (hourly, `retryCount: 0`); onSchedule options test; held price blocks backup and rate flip between sources (intended: a source that reports a key owns it for the run).
  - `[low]` `[reject]` intent divergences listed by the auditor: deploy to `dev` (done by `local_ci.sh deploy-firebase-dev`) and Cloud Monitoring alerts (cloud resource change, manual step in `docs/market-prices.md`); sources adapted to what exists (SJC JSON, PNJ backup, no `fast-xml-parser`), recorded in the spec.

## Auto Run Result

Status: done. Added `refreshMarketPrices` with four sources, checks, `market_prices/pending`, the rules, the app-side `MarketSnapshot` and `MarketPricesRepository` (Firestore and memory), `marketSnapshotProvider`, tests and `docs/market-prices.md`. Review: 7 patch groups applied, 2 deferred, the rest rejected with reasons above. Follow-up review recommended: false. Verification: functions lint, 29 functions tests, 282 rules tests (one file), 18 Flutter tests and `flutter analyze` pass. Residual risks: the three sources without checked terms are `dev` only; Cloud Monitoring alerts and the `dev` deploy are still to do (manual step and the epic deploy script).

## Verification

**Commands:**
- `npm --prefix functions run lint` -- expected: no errors
- `node --test --test-concurrency=1 test/market_prices_sources.test.ts test/refresh_market_prices.test.ts` (in `functions/`) -- expected: pass
- `node --test --test-concurrency=1 firestore.test.ts` (in `test/rules/`) -- expected: pass
- `flutter test test/data/memory/memory_market_prices_repository_test.dart test/data/firestore/firestore_market_prices_repository_test.dart test/app/market_snapshot_provider_test.dart` and `flutter analyze` -- expected: pass
- Android/web automation tests -- deferred to epic QA (no UI in this story)
- Deploy to `dev` and Cloud Monitoring alerts -- deploy by `local_ci.sh deploy-firebase-dev` after the epic; alerts are a manual step in `docs/market-prices.md`
