---
title: 'Story 17.1: Nền quảng cáo: AdsService, AdMob và cổng hiện quảng cáo'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: '5400ca9e0e029addd3c384e163c57e2ce36e4bc0'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-17-context.md'
warnings: []
deferred:
  - summary: >-
      Prod release silently falls back to Google's test App ID when admobAppIdProd is unset.
    evidence: |-
      android/app/build.gradle.kts; ads_enabled is off and enabling on prod is an Ask-Vuong step.
    severity: medium
  - summary: >-
      AD_ID permission removal vs Data-safety declaration, child-directed treatment tags, Android lazy init and banner size need decisions before prod enabling.
    evidence: |-
      Flagged in docs/ads.md.
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Epic 17 (quảng cáo ở Gói Miễn phí) cần một lớp nền: port quảng cáo tách khỏi SDK, cổng quyết định hiện/không hiện, cấu hình từ xa, adapter AdMob; các story 17.2–17.5 chỉ đặt khung.

**Approach:** Port `AdsService` + adapter AdMob/No/Fake; quyết định thuần trong `lib/domain/ads/` (`adsEligibility`, `parseAdsConfig`, tuỳ chọn request `npa=1`, tham số Analytics); khoá `ads_*` qua `FeatureFlags`; kho trạng thái trên máy `AdsStateStore` dọn khi đăng xuất; `docs/ads.md`. Không có màn mới.

## Boundaries & Constraints

**Always:** chỉ `lib/services/impl/ads/` import `google_mobile_ads`; `domain/ads/` là Dart thuần, đồng hồ tiêm vào; request luôn `npa=1`, `maxAdContentRating` `PG`, không keyword/content URL/custom targeting; `ads_enabled` và `ads_rewarded_enabled` mặc định `false`; SDK khởi tạo lười khi cổng lần đầu cho phép, không bao giờ ở web; `dev` luôn dùng App ID và mã thử của Google; Analytics chỉ `placement`, `reason`.

**Never:** không gửi gì của sổ cho mạng quảng cáo; không khoá Remote Config nào mở được màn nhập liệu, web, Gói trả phí, trẻ em; không test nào gọi AdMob thật; không widget/màn/golden mới; không chạy `integration_test` ở batch (chỉ viết và `flutter analyze`); không động tới các story 17.2–17.5 (khung, interstitial, SSV).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output | Error Handling |
|----------|--------------|-----------------|----------------|
| Cho phép | flag bật, mobile, Free, không trẻ em, đã đồng ý core, không S6/S7 | `allowed` | — |
| Bị chặn | mỗi điều kiện sai | `blocked(disabled/web/paid_plan/child/no_consent/locked)`, theo thứ tự đó | — |
| Config sai | giá trị sai kiểu/ngoài khoảng | mặc định của khoá, khoá vào `invalidKeys`, một cảnh báo không nội dung qua `ErrorReporter` | không throw |
| `ads_banner_screens` lạ | `reports,foo` | chỉ `reports`; toàn lạ/rỗng sai → mặc định | khoá vào `invalidKeys` nếu có giá trị lạ |
| NoAdsService | mọi `load*` | `failed(blocked)`, không khởi tạo SDK | — |

</intent-contract>

## Code Map

- `lib/services/feature_flags.dart` -- `FeatureFlagKeys`, `featureFlagDefaults`, `_RawReader`, `FeatureFlagValues`; có sẵn `ads_enabled` và `ad_interstitial_min_interval_minutes` (đổi tên thành `ads_interstitial_min_interval_minutes`); mẫu `announcementValues` (map thô) cho `adsValues`.
- `remoteconfig.template.json` + `test/app/remote_config_template_test.dart` -- hai bên phải bằng nhau; `docs/firebase-environments.md` nhắc `ads_enabled`.
- `lib/services/analytics_service.dart`, `impl/firebase/firebase_analytics_service.dart`, `test/support/fake_analytics_service.dart` -- thêm `logAdEvent`.
- `lib/app/providers.dart` -- `isWebProvider`, `currentFeatureFlagsProvider`, `consentStateProvider` (`ConsentState.coreAccepted`), `householdPlanProvider` (`HouseholdPlanTier`), `analyticsServiceProvider`, `errorReporterProvider`, `appClockProvider`.
- `lib/presentation/applock/app_lock_controller.dart` (`AppLockState.locked`), `updateRequiredProvider` -- S6, S7.
- `lib/presentation/auth/sign_out_controller.dart:173` -- nơi dọn dữ liệu máy khi đăng xuất (xoá tài khoản đi qua `signOutWithoutSync`).
- `lib/data/device/shared_preferences_announcement_stores.dart` -- mẫu kho `shared_preferences`; `lib/data/memory/memory_announcement_stores.dart` -- mẫu kho bộ nhớ.
- `tool/check_imports.dart`, `test/tool/check_imports_test.dart` -- luật import SDK.
- `android/app/build.gradle.kts` (flavor `dev`/`prod`), `android/app/src/main/AndroidManifest.xml`, `lib/app/bootstrap.dart` (override provider).

## Tasks & Acceptance

**Execution:**
- `lib/domain/ads/` (`ad_placement.dart`, `ads_config.dart`, `ads_eligibility.dart`, `ad_request_options.dart`, `ad_analytics.dart`, `ads_state_store.dart`) -- enum `AdPlacement`; `AdsConfig` + `parseAdsConfig`; `AdsContext`/`AdsDecision`/`adsEligibility`; `buildAdRequestOptions`; tên sự kiện + hàm dựng tham số `placement`/`reason`; port `AdsStateStore` -- quyết định thuần, test được
- `lib/services/ads_service.dart` -- port `AdsService`, `AdHandle`, sealed `AdLoadResult`/`AdShowResult`/`AdFailure`, `AdRequestPolicy`; re-export `AdPlacement`
- `lib/services/impl/ads/` (`no_ads_service.dart`, `admob_ads_service.dart`, `ad_unit_ids.dart`) -- adapter; mã thử/thật theo flavor bằng `--dart-define`/hằng build
- `lib/data/device/` + `lib/data/memory/` -- `AdsStateStore` bằng `shared_preferences` và bộ nhớ, có `clear()`
- `lib/services/feature_flags.dart`, `remoteconfig.template.json`, `docs/firebase-environments.md` -- thêm khoá `ads_*`, đổi tên khoá interstitial, `adsValues` thô
- `lib/services/analytics_service.dart` + adapter Firebase + fake -- `logAdEvent`
- `lib/presentation/ads/ads_providers.dart` (+ `.g.dart` sinh) và `lib/app/providers.dart` -- `adsServiceProvider` (mặc định `NoAdsService`), `adsStateStoreProvider`, `adsConfigProvider` (báo `ErrorReporter` một lần), `adsEligibilityProvider` (đánh giá lại ngay khi đổi), dispose quảng cáo khi chặn, khởi tạo lười; `bootstrap.dart` override AdMob trên mobile
- `lib/presentation/auth/sign_out_controller.dart` -- dọn `AdsStateStore` cùng dữ liệu máy
- `pubspec.yaml`, `android/app/build.gradle.kts`, `AndroidManifest.xml` -- thêm `google_mobile_ads`, `manifestPlaceholders` theo flavor (`dev` = App ID thử của Google)
- `tool/check_imports.dart` + test -- `google_mobile_ads` chỉ ở `lib/services/impl/ads/`
- `test/support/fake_ads_service.dart` -- `FakeAdsService` theo kịch bản, đếm lần gọi
- `docs/ads.md`; spine §Stack (nếu phiên bản khác 9.3.0) -- sổ tay vận hành
- Tests: `test/domain/ads/*_test.dart`, `test/services/ads_service_contract_test.dart` (No + Fake), `test/presentation/ads/ads_providers_test.dart`, `test/services/feature_flags_test.dart` + `test/app/remote_config_template_test.dart`, `test/tool/check_imports_test.dart`, `integration_test/ads_foundation_test.dart` (`FakeAdsService`, `ads_enabled` tắt, không khung quảng cáo; `takeScreenshot` Home) -- chỉ analyze

**Acceptance Criteria:**
- Given `adsEligibility`, when mỗi điều kiện sai, then trả đúng lý do; khi đủ trả `allowed`; Hộ/Gói/Vai trò đổi thì đánh giá lại và từ allowed sang blocked thì quảng cáo đã tải bị `dispose`
- Given request, when dựng, then `npa=1`, rating `PG`, không keyword/content URL/targeting; Analytics chỉ `placement`, `reason`
- Given các khoá `ads_*`, when giá trị sai, then mặc định + cảnh báo không nội dung; `ads_enabled`, `ads_rewarded_enabled` mặc định `false`
- Given đăng xuất, when xong, then `AdsStateStore` rỗng
- Given web hoặc cổng chặn, when tải, then `failed(blocked)` và SDK không khởi tạo

## Spec Change Log

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 34 findings — high 1, medium 6, low 4, false 6, maybe-false 2 (rest merged duplicates across layers; one row per distinct claim below)
- findings:
  - `[medium]` `patch` plan loading/error counted as Free — gate now blocks until the plan is known to be Free
  - `[medium]` `patch` AdMob adapter keeps policy after dispose, loads still succeed — reset in dispose()
  - `[medium]` `patch` late loads survive dispose — epoch counter drops them
  - `[medium]` `patch` loads without timeout — timeout returns failed(error)
  - `[low]` `patch` init retry bug, banner width 0/NaN, empty unit ID reported as blocked — fixed in adapter
  - `[medium]` `patch` npa=1/PG not tested at the adapter — mapper extracted and unit-tested
  - `[low]` `patch` ads_enabled invalid key reported twice — dedupe against FeatureFlagValues.invalidKeys
  - `[false]` `reject` no signed-in/household condition — signed-out has no consent record, so `no_consent` blocks; household change re-keys householdPlanProvider
  - `[false]` `reject` role change never re-evaluates — role is not a gate input in AD-32 (only the child flag, not yet existing)
  - `[false]` `reject` account deletion does not clear the store — signOutWithoutSync shares the same `_run()` path
  - `[low]` `reject` AdsState.copyWith cannot null fields; prefs read-modify-write race; clear() not per-user — no caller yet in 17.1; revisit in 17.2/17.4
  - `[low]` `reject` bootstrap override untested; borrowed InvalidRemoteConfigError; integration test only Home — matches the spec
  - `[medium]` `defer` prod release silently falls back to Google test App ID — Gradle guard for prod release deferred; ads_enabled is off and prod enabling is an Ask-Vuong step (documented in docs/ads.md)
  - `[medium]` `defer` AD_ID permission removed vs Data-safety declaration; child-directed treatment tags; lazy-init vs SDK init provider on Android; banner size (large anchored) — need Vuong/device decisions before enabling on prod (flagged in docs/ads.md)

## Design Notes

`AdPlacement` sống trong `domain/ads/` (domain cần nó) và được port re-export. `is_child` chưa có (FR-47): `AdsContext.isChild` do provider đặt `false` cho tới khi có cờ. Cổng đọc đồng ý từ `ConsentState.coreAccepted`.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: không đổi
- `dart run build_runner build` rồi `flutter analyze` -- expected: sạch
- `flutter test test/domain/ads test/services test/app/remote_config_template_test.dart test/tool/check_imports_test.dart test/presentation/ads` -- expected: pass
- `dart run tool/check_imports.dart` -- expected: pass
- `integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: ads foundation — `AdsService` port, AdMob/No/Fake adapters, pure `lib/domain/ads/` (eligibility, config, request options, analytics params, state-store port), `ads_*` Remote Config keys, sign-out cleanup of the ads state, Android manifest placeholders per flavor, `docs/ads.md`, `check_imports` rule limiting `google_mobile_ads` to `lib/services/impl/ads/`.
- Review: 7 patches applied (plan-unknown gate, dispose/epoch/timeouts/init retry in the AdMob adapter, request mapper tests, duplicate invalid-key report); rejected and deferred items are in the Review Triage Log. Deferred: prod release Gradle guard for the real App ID, AD_ID/Data-safety decision, child-directed tags, Android lazy-init check, banner size.
- Follow-up review recommended: false.
- Verification: dart format, `flutter analyze`, `dart run tool/check_imports.dart` clean; targeted tests (domain/ads, services, presentation/ads, remote config template, tool, ads state store, sign-out dialog) pass. integration_test: deferred to epic QA.
- Residual risks: AdMob adapter timeout/epoch logic has no automated test (needs the SDK platform channel); Android SDK init provider may read the App ID at process start.
