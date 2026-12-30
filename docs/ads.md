# Ads (Epic 17)

Operations notes for ads on the Free plan. Technical contract: spine AD-32.
Ads are built behind `ads_enabled`, which is `false` by default, so the code
can ship in P1 and P2 while the plan port always answers Free.

## What shows where

Ads show in the Android app and, as a banner only, in the web app (see "Web
(AdSense)"), only for a household on the Free plan, only
after the core-processing consent, and never while S6 (app lock) or S7
(update required) shows. Never for a paid plan, for a child member,
in an entry screen, after an edit or delete, or for a write that comes from
outside the app (widget, quick-entry notification, tile, shortcuts, import, AI
proposal). Remote Config can tune numbers and switches only; no key opens one
of these "never" cases. The gate is `adsEligibility` in
`lib/domain/ads/ads_eligibility.dart`; its blocks are `disabled`, `web`,
`paid_plan`, `child`, `health_data`, `unconfirmed`, `no_consent` and
`locked`, checked in that order.

`is_child` does not exist yet (FR-47): the gate treats every member as not a
child until that flag exists.

## What the ad network gets

This section is about the Android app; on web, Google's code can read the page
(see "Web (AdSense)"). Nothing from the ledger: no amount, note, or account, category, fund,
household or member name. Every request is built by `buildAdRequestOptions`:
non-personalized (`npa=1`), `maxAdContentRating` `PG`, no keywords, no content
URL, no custom targeting. The rewarded video sends only the random ticket ID
(`customData`) and the `uid` (`userId`). Ads have no consent purpose of their
own: they load only after the core-processing consent, and always
non-personalized.

Analytics (only after consent) has five events, `ad_shown`, `ad_closed`,
`ad_failed`, `ad_remove_ads_tapped` and `ad_reward_granted`, with the
parameters `placement` and `reason` only.

## Code layout

- `lib/domain/ads/`: pure decisions (`adsEligibility`, `parseAdsConfig`,
  `buildAdRequestOptions`, event parameters, the `AdsStateStore` port).
- `lib/services/ads_service.dart`: the `AdsService` port, no SDK type.
- `lib/services/impl/ads/`: `AdMobAdsService` (the only file that imports
  `google_mobile_ads`, checked by `tool/check_imports.dart`), `NoAdsService`
  (no network, blocked: every load answers `failed(blocked)`, nothing is
  initialized), `AdSenseAdsService` and `SampleAdsService` (web), and the ad
  units.
- `lib/presentation/ads/ads_providers.dart`: `adsServiceProvider` (default
  `NoAdsService`), `adsConfigProvider`, `adsEligibilityProvider`,
  `adsLifecycleProvider` (starts the SDK the first time the gate allows ads,
  and releases every loaded ad when it goes from allowed to blocked).
- `AdsStateStore`: counters and times on the device (not synced), per user,
  emptied on sign-out and account deletion.
- Tests use `test/support/fake_ads_service.dart`; none calls real AdMob.

## AdMob setup

1. Create the AdMob app for Android (package `com.ourmoney.app`) and one ad
   unit per kind: native (Home), native (Book), banner, interstitial,
   rewarded.
2. App ID: Android reads it from `AndroidManifest.xml` through the
   `admobAppId` manifest placeholder of each flavor
   (`android/app/build.gradle.kts`). `dev` always uses Google's test App ID
   `ca-app-pub-3940256099942544~3347511713`. `prod` reads the Gradle property
   `admobAppIdProd` (for example in `~/.gradle/gradle.properties` or
   `-PadmobAppIdProd=...`); until it is set, `prod` builds also use the test
   App ID, because the SDK stops the app without a valid one.
3. Ad units are build-time constants, not secrets and not in Remote Config:
   `dev` always uses Google's test units (`AdUnitIds.test`); `prod` takes
   `--dart-define=ADMOB_NATIVE_HOME`, `ADMOB_NATIVE_BOOK`, `ADMOB_BANNER`,
   `ADMOB_INTERSTITIAL` and `ADMOB_REWARDED` (`AdUnitIds.production`). An
   empty unit loads nothing.
4. Add the team's phones as test devices in the AdMob console.
5. Sensitive categories (gambling, consumer loans, crypto): block them in the
   AdMob console under Blocking controls (assumption, decided by Vuong).
6. `app-ads.txt` (FR-48): publish it on the web origin of the developer site
   with the publisher ID of the AdMob account.
7. Rewarded video (Story 17.5): turn on server-side verification for the
   rewarded unit with the URL of the `admobRewardCallback` function:
   `https://<region>-<project>.cloudfunctions.net/admobRewardCallback` (the
   function is added in Story 17.5; fill the exact URL then).
8. Play Console, Data safety: declare the Advertising ID (collected by the ad
   adapter after consent, used for advertising). The manifest still removes
   the `AD_ID` permission that Analytics would merge in; the ad adapter works
   without it (requests are non-personalized). Revisit this with Vuong before
   enabling ads on `prod`.

## Remote Config keys

All keys are in `featureFlagDefaults` and `remoteconfig.template.json` (a test
keeps both equal). A value of the wrong type or out of range falls back to the
default and one content-free warning (the keys only) goes to the
`ErrorReporter`.

| Key | Default | Range |
| --- | --- | --- |
| `ads_enabled` | `false` | bool |
| `ads_web_enabled` | `false` | bool |
| `ads_rewarded_enabled` | `false` | bool |
| `ads_home_native_enabled`, `ads_book_native_enabled`, `ads_banner_enabled`, `ads_interstitial_enabled` | `true` | bool |
| `ads_book_native_every_days` | 8 | 1-60 |
| `ads_book_native_max_per_period` | 3 | 0-10 |
| `ads_native_dismiss_hours` | 24 | 1-720 |
| `ads_banner_screens` | `reports,accounts,book_periods` | subset of these three |
| `ads_interstitial_min_saves` | 4 | 1-50 |
| `ads_interstitial_min_interval_minutes` | 10 | 1-1440 |
| `ads_interstitial_max_per_day` | 4 | 0-20 |
| `ads_interstitial_grace_days` | 3 | 0-30 |
| `ads_interstitial_snackbar_ms` | 800 | 300-3000 |
| `ads_rewarded_ai_uses` | 5 | 1-50 |
| `ads_rewarded_max_per_day` | 3 | 0-10 |

`ads_interstitial_min_interval_minutes` was `ad_interstitial_min_interval_minutes`
before Story 17.1; delete the old key from the Remote Config console if it was
ever published.

## Turning ads on in `prod`

Enabling `ads_enabled` in `prod` is an "Ask Vuong" action. Order:

1. The paid-plan epic (FR-33, FR-34) is live, so a household can remove ads.
2. Child members exist (FR-47) and the gate reads them.
3. `app-ads.txt` is published (FR-48).
4. The privacy policy has its ads section (CR-2).
5. The real AdMob account, App ID and ad units are set (see above), and the
   Play Data safety form is updated.
6. Try it on `dev` first (test units), then turn `ads_enabled` on in `prod`.

`ads_rewarded_enabled` stays off until Story 17.5 and the AI assistant epic
(the AI-use counter) exist.

## Web (AdSense), Story 17.6

The web app shows the thin banner only, from Google AdSense
(`AdSenseAdsService`). It needs, besides the gate of Android:
`ads_web_enabled`, a consent to terms version 2 or later
(`webAdsPolicyVersion`), and a household with Ăn uống off. Before the first
load the app asks the server for the plan and `settings/nutrition` (never the
cache, `FirestoreWebAdsCheck`); no answer, no ads. A gift counts there even while
`plan_source_enabled` is off.

**What this accepts (Vuong, 29/12/2026).** Google's script runs in the app's
page. It can read everything there: amounts, notes and names (web always has
the semantics tree on), the Firestore cache and the sign-in session. AdSense
forbids ads in an iframe, so the script cannot be isolated. The consent screen
and the privacy policy say so. The script is added at the first banner load,
never in `index.html`, so a household without ads does not load it. A page
that loaded it keeps it until it is reloaded.

**Accounts without ads:** gift Premium on the admin page (`docs/plans.md`);
it counts for the whole household and needs `plan_source_enabled`. Accounts
with the `admin` claim must have it too: the script would run beside the admin
page.

Without `ADSENSE_CLIENT` and `ADSENSE_SLOT_BANNER`, `dev` draws a sample banner
(nothing from Google) and `prod` shows nothing.

Turning it on in `prod` (an "Ask Vuong" action), in this order:

1. Gift Premium to the accounts without ads and check it shows in the app.
2. Vuong creates the AdSense account and adds the site `wmv.io.vn` (AdSense
   takes the root domain; it needs a page and `ads.txt` there too). Create one
   display ad unit. **Keep Auto ads off**: it puts ads on any screen, also
   entry screens. Block gambling, loans and crypto. Without a certified
   consent message, do not serve ads to visitors from the EEA, the UK or
   Switzerland.
3. Set the repository variables `ADSENSE_CLIENT` (`ca-pub-…`) and
   `ADSENSE_SLOT_BANNER` (public values) and release the web app
   (`tool/release/prod_web.sh`), which also writes `ads.txt` and the
   `google-adsense-account` meta tag.
4. Get the terms confirmed by a lawyer: the ads are part of the consent that
   is required to use the app.
5. Set `config/app.policy_version` to `2`. Every user sees the consent screen
   again; new AI connections (MCP) ask for their consent again too.
6. After AdSense approves the site, set `ads_enabled` and `ads_web_enabled` to
   `true`. Setting `ads_web_enabled` to `false` stops new loads at once; a page
   already open keeps the script until it is reloaded.

Children do not have a flag yet (FR-47): a household where a child uses the
app must have a plan without ads.

## Native cards (Story 17.2)

- `NativeAdPool` (`lib/presentation/ads/native_ad_providers.dart`) loads one native ad per slot (Home, up to `ads_book_native_max_per_period` in the Book) as soon as the gate allows and the cards are not hidden; the root widget listens to it.
- A screen takes the ad of its slot once, when it is built or shown again after another tab. An ad that loads later waits for the next time: nothing is inserted into a screen being read. A failed load leaves nothing and logs `ad_failed` with the reason.
- ✕ hides every native card on this device for `ads_native_dismiss_hours` hours (`AdsState.nativeDismissedAt`, not synced) and releases the loaded ads.
- The "Bỏ quảng cáo" link shows only while `planScreenExists` is true (`lib/app/announcement_location.dart`).
- Book cards go after the 8th, 16th and 24th day block with transactions (by `ads_book_native_every_days`), only between two blocks, never in search or filter results or in selection mode.
