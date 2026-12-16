# Epic 17 Context: Quảng cáo ở Gói Miễn phí

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Households on the Free plan, on the mobile app only, see moderate ads in exactly four agreed places and never inside the entry flow. Premium removes all ads. Any member may optionally watch a rewarded video so the household gets extra AI uses. This is the first P3 epic and is OurMoney-only (no Money Manager parity). Everything is built behind the `ads_enabled` flag, which defaults to off, so it can merge safely in P1-P2 while the plan port still always returns Free.

## Stories

- Story 17.1: Ads foundation: AdsService, AdMob and the eligibility gate
- Story 17.2: Native ad cards on Home and Book
- Story 17.3: Thin banners on Reports, Accounts and period lists
- Story 17.4: Interstitial after saving a new transaction
- Story 17.5: Rewarded video for extra AI uses, verified on the server

## Requirements & Constraints

- Ads never appear on entry screens (S11, numeric keypad, category picker, any form), on web, for paid plans, for child members, offline-triggered flows, edits/deletes, or writes from outside the app (widget, quick-entry notification, tile, shortcuts), import, or AI proposals. Remote Config can only tune numbers and toggles, never open a "never" case.
- Nothing from the ledger (amounts, notes, account/category/fund/household/member names) ever goes to the ad network. Requests are non-personalized (`npa=1`), no keywords, content URL or custom targeting; `maxAdContentRating` PG (assumption).
- Analytics (only after consent) carry only `ad_shown`, `ad_closed`, `ad_failed`, `ad_remove_ads_tapped`, `ad_reward_granted`, with only `placement` and `reason` parameters.
- A failed or slow ad load leaves no placeholder, gap, spinner or message. A late-loading ad is never inserted into a screen already built.
- Rewarded video is user-initiated only (never auto-opens), needs network, and the client never credits AI uses itself.
- Screens with ads are checked at compact and expanded; accessibility: screen reader label "Quảng cáo ...", 200% text, contrast of ad label at least 4.5:1 and dashed border at least 3:1 across the free themes, light and dark.
- Enabling `ads_enabled` on `prod` is an "Ask Vuong" action and needs: paid-plan epic (FR-33/34), child members (FR-47), `app-ads.txt` (FR-48), privacy policy ads section (CR-2), real AdMob account and ad units. Story 17.5 also needs the AI assistant epic (AI-use counter); until then `ads_rewarded_enabled` stays off.

## Technical Decisions

- Ports and adapters: port `lib/services/ads_service.dart` (`AdsService`: `initialize`, `loadNative`, `loadBanner`, `buildView`, `preloadInterstitial`, `showInterstitial`, `showRewarded`, `dispose`) exposes no SDK types; `AdLoadResult`/`AdShowResult` are plain sealed classes. `AdPlacement` enum: `home_native`, `book_native`, `banner_reports`, `banner_accounts`, `banner_book_periods`, `interstitial_after_save`, `rewarded_ai_uses`.
- Only `lib/services/impl/ads/admob_ads_service.dart` imports `google_mobile_ads` (spine Stack lists 9.3.0; recheck on pub.dev and update the Stack if different); `tool/check_imports.dart` gains this rule with a test. `NoAdsService` (web, P1-P2, gate blocked) initializes nothing and returns `failed(blocked)`. `FakeAdsService` lives in `test/support/` (also used by `integration_test`); a shared contract test covers both. No test calls real AdMob.
- SDK initializes lazily, the first time the gate allows. App ID goes in `AndroidManifest.xml` via flavor `manifestPlaceholders`; `dev` always uses Google test IDs, `prod` real IDs as build-time constants (not secret, not in Remote Config).
- Pure decisions in `lib/domain/ads/` (pure Dart, injected clock `DateTime Function() now`): `adsEligibility(AdsContext)` (blocks: `disabled`, `web`, `paid_plan`, `child`, `no_consent`, `locked` for S6/S7), `bookAdSlots`, `nativeAdVisible`, `interstitialDecision`, `parseAdsConfig`, `bannerVisible`, and a request-options builder that always sets `npa=1`. Plan comes from `HouseholdPlanReader`; re-evaluate immediately on household, plan, role or child-flag change, disposing loaded ads when going to blocked.
- On-device per-device-per-user state (save counter, last-shown time, daily count, card dismiss time) behind port `AdsStateStore`; not synced; cleared on sign-out, account deletion (AD-15).
- Remote Config keys through `FeatureFlags`, defaults in both `featureFlagDefaults` and `remoteconfig.template.json` (existing test keeps them equal): `ads_enabled` false, `ads_rewarded_enabled` false, `ads_home_native_enabled`/`ads_book_native_enabled`/`ads_banner_enabled`/`ads_interstitial_enabled` true, `ads_book_native_every_days` 8 (1-60), `ads_book_native_max_per_period` 3 (0-10), `ads_native_dismiss_hours` 24 (1-720), `ads_banner_screens` subset of `reports,accounts,book_periods`, `ads_interstitial_min_saves` 4 (1-50), `..._min_interval_minutes` 10 (1-1440), `..._max_per_day` 4 (0-20), `..._grace_days` 3 (0-30), `..._snackbar_ms` 800 (300-3000), `ads_rewarded_ai_uses` 5 (1-50), `ads_rewarded_max_per_day` 3 (0-10). Wrong type or out of range falls back to default plus a content-free warning via `ErrorReporter`.
- Interstitial: a valid save is new + in-app form + not "save and continue" + online. Show when it is the `min_saves`-th valid save since last show, interval and daily cap (Vietnam time UTC+7) are respected, household is older than grace days, and an ad is already preloaded. State changes only when a video really shows. Never block or delay the outbox write (AD-20).
- Rewarded (SSV): Command `startRewardedAd` (via `defineCommand`, needs network) checks active non-child member, Free household, flag, daily cap, then creates `reward_tickets/{ticket_id}` (UUID v7; `uid`, `hid`, `purpose: ai_uses`, `amount`, `status: pending|granted|expired`, `created_at`, `expires_at` +1h). HTTP function `admobRewardCallback` (GET, second exception to Commands-only) verifies the Google ECDSA signature (key cached by `key_id`, key URL injectable for tests), ad unit, ticket validity, `user_id` equals ticket `uid`, unused `transaction_id`; then in one Firestore transaction marks the ticket `granted`, creates `reward_transactions/{transaction_id}`, adds to `households/{hid}/server/ai_usage/{yyyy-mm-dd}.bonus`, writes one `audit_log` row. Invalid cases add nothing, log structured, still return 200. `customData` is only the ticket id, `userId` is the `uid`.
- Rules: clients cannot write `reward_tickets`, `reward_transactions`, `server/ai_usage`; only the creator reads their own ticket; each case needs a Rules test.
- Ops doc `docs/ads.md` (English, short): AdMob setup, test IDs, `app-ads.txt`, sensitive-category blocking, SSV URL, `ads_*` table, `prod` enabling order, Play Data safety (Advertising ID). The only Advertising ID exception is the ad adapter, after consent; Analytics still never collects it. Ads have no separate consent purpose; they load only after core-processing consent and are always non-personalized.
- Follow `docs/riverpod-guide.md`: ad slots and eligibility are derived providers, rows never watch the whole ledger.

## UX & Interaction Patterns

- `AdNativeCard` (`lib/presentation/ads/`): fill `surface-container-lowest` (dark `surface-container`), 1px dashed `outline` border, `rounded.md`, no shadow, min height 64 growing with text; first line `ad-label` chip "QC" (en "Ad") + `label-lg` title, one `body-sm` subtitle, `button-secondary` action, 20dp dismiss X with 48dp touch target labelled "Ẩn quảng cáo", and a "Bỏ quảng cáo" text link (hidden until the `/plan` screen exists). Ad content is built by `AdsService.buildView`; the app never draws over it. Not selectable, not counted in any total. Record the build approach in DESIGN O-15.
- Home: card below "Giao dịch gần đây", above "Số dư"; expanded two-column: end of left column. Period card and quick-entry positions at 360x800 must not shift. Book > Day only: after day block 8, 16, 24 (max 3 per period), never inside a block or above the toolbar; none in search/filter results or multi-select, and none in Calendar, Week, Month, Summary or Notes. X hides all native cards on that device for `ads_native_dismiss_hours`.
- `AdBannerSlot`: fixed strip above `bottom-nav`, `surface-container-low`, hairline `outline-variant` top, adaptive ~50dp (max 64). Only on Reports (all three tabs), Accounts (S24, both sections), Book > Week and Month. Scroll content gets bottom padding equal to banner height. Hidden (no reserved space) while keyboard is open, S6 shown, multi-select bar active, or load failed; expanded: bottom of the content area, not under the sidebar.
- Interstitial: form closes as usual, "Đã lưu" snackbar on the previous screen for `ads_interstitial_snackbar_ms`, then the video; skippable after 5s, always closable; cancelled if the user leaves the screen, reopens S11, S6 locks or the app backgrounds. Expanded: video shows after the record-form panel closes.
- `ad-rewarded-offer` in the AI assistant when 1 or fewer uses remain: `button-secondary` with `smart_display` icon "Xem video, nhận +5 Lượt AI" plus "Còn N lần hôm nay"; offline disabled with "Cần mạng". Flow: confirming ("Đang xác nhận...") until ticket is `granted`, then "+5 Lượt AI cho Hộ hôm nay"; early close, error or no grant after 60s shows "Chưa nhận được thưởng. Thử lại sau."
- Icons from `material_symbols_icons`; UI strings via ARB (`vi`, `en`).

## Cross-Story Dependencies

- 17.1 is the base for all others (port, gate, config, `docs/ads.md`); 17.2, 17.3, 17.4 only place frames and use its decisions.
- 17.2's "Bỏ quảng cáo" link depends on the paid-plan epic's `/plan` screen via the AD-29 route check; hidden until it exists.
- 17.4 reads the save source from S11 flows and AD-28 outside entries; uses `households/{hid}.created_at`.
- 17.5 depends on the AI assistant epic (AI-use counter in `server/ai_usage`, chat frame) and on SSV being enabled in AdMob with the `admobRewardCallback` URL (from 17.1's doc); needs child flag (FR-47) for the Command checks.
- Tests: unit and widget tests use `FakeAdsService`; `integration_test` runs on the Emulator with a provider override and `takeScreenshot` at key steps; Windows goldens in each story, Linux goldens in the epic QA step.
