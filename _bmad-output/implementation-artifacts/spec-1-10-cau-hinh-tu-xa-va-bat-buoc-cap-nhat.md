---
title: 'Story 1.10 — Cấu hình từ xa và bắt buộc cập nhật'
type: 'feature'
created: '2026-11-29'
status: 'done'
baseline_revision: '8b1e836dcb49dc9a84854b84e9b1839c7000fa82'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/docs/firebase-environments.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** App chưa có cấu hình từ xa: không có `FeatureFlags`, không đặt được `min_app_version` nên không chặn được bản app cũ có lỗi; `config/app.min_write_schema` (Rules đọc ở AD-12) chưa có cách khởi tạo cho từng môi trường (FR-36, AD-12, AD-14, AD-18, UX-DR146).

**Approach:** Port `FeatureFlags` (pure Dart) với mặc định đóng gói và adapter Firebase Remote Config; template Remote Config trong repo khớp mặc định; script Node idempotent khởi tạo `config/app.min_write_schema`; S7 thay toàn bộ app khi phiên bản đang chạy thấp hơn `min_app_version`, nút cập nhật mở Google Play (Android) hoặc tải lại vào build mới qua service worker (web).

## Boundaries & Constraints

**Always:**
- Package mới duy nhất: `firebase_remote_config: 7.1.0` (bản ghim ở bảng Stack của spine; đã thử giải được với `firebase_core 5.2.0`). Chỉ `lib/services/impl/` import nó (`tool/check_imports.dart` đã chặn `firebase_*`).
- Khoá Remote Config `snake_case`, mặc định đóng gói = `featureFlagDefaults` (một map Dart duy nhất), cũng là `defaultValue` trong `remoteconfig.template.json`:
  - `min_app_version` STRING `"0.0.0"`; `backend_provider` STRING `"firestore"`;
  - cờ: `ai_assistant_enabled` BOOLEAN `false`, `ads_enabled` BOOLEAN `false`; quảng cáo: `ad_interstitial_min_interval_minutes` NUMBER `10`;
  - giới hạn Gói `plan_<gói>_<giới hạn>` NUMBER, gói `free`/`premium`/`ai_ultra_plus`, giới hạn `max_members`, `max_shared_funds`, `photo_storage_mb`, `ai_turns_per_day`; `-1` = không giới hạn. Mặc định: `free` 3 / -1 / -1 / 5; `premium` -1 / -1 / -1 / 50; `ai_ultra_plus` -1 / -1 / -1 / -1 (số theo PRD §5, FR-40; số chưa chốt Q3 để -1).
- `FeatureFlagValues.fromRaw(Map<String, String>)`: giá trị sai kiểu/sai dạng của một khoá → mặc định của khoá đó, và tên khoá vào `invalidKeys` (không giữ giá trị). Giới hạn/quảng cáo/cờ chỉ được đọc, chưa áp ở P1.
- `backend_provider` theo Hộ: giá trị là tên provider (áp mọi Hộ) hoặc JSON `{"default": "<tên>", "households": {"<household_id>": "<tên>"}}`; `backendProviderFor(householdId)`; chỉ có `firestore`, tên lạ/JSON hỏng → `firestore` (và `invalidKeys`).
- Phiên bản: `AppVersion` 1–3 phần số (`1`, `1.2`, `1.2.3`, phần thiếu = 0, bỏ qua `+build`), so sánh theo số. Phiên bản đang chạy là hằng `appVersion` trong `lib/app/app_version.dart`, test giữ bằng `version` trong `pubspec.yaml` (phần trước `+`); không dùng `PackageInfo` (trên web nó đọc `version.json` của server, không phải của build đang chạy). `min_app_version` không đọc được → không chặn (fail open) và khoá vào `invalidKeys`.
- Adapter `FirebaseFeatureFlags` qua seam `RemoteConfigSource` (setDefaults, setConfigSettings, ensureInitialized, fetchAndActivate, activate, getAll → chuỗi, onConfigUpdated): `watch()` phát giá trị đã kích hoạt lần trước (hoặc mặc định) ngay khi khởi động, rồi `fetchAndActivate` nền (timeout 10 s; `minimumFetchInterval` `dev` 5 phút, `prod` 1 giờ), rồi mỗi `onConfigUpdated` → `activate` → phát lại. Lỗi fetch/realtime (mất mạng) không báo; lỗi khởi tạo báo `ErrorReporter` (reason `while reading remote config`) và phát mặc định; `invalidKeys` khác rỗng → báo `InvalidRemoteConfigError(keys)` một lần mỗi tập khoá (không giá trị).
- `bootstrap` thêm tham số `FeatureFlags? featureFlags`: mặc định Emulator → `BundledFeatureFlags` (chỉ mặc định, không gọi Remote Config); project thật → `FirebaseFeatureFlags`. Không chờ fetch trước `runApp`.
- `updateRequiredProvider` = `minAppVersion > runningAppVersion`; đang tải/lỗi → không chặn. `UpdateRequiredGate` trong `builder` của `MaterialApp` (dưới `applyTextScale`): bị chặn thì chỉ dựng S7 thay cho `child` (không router, không S1/S2/shell, không dialog/sheet), hết chặn thì app quay lại đúng vị trí cũ.
- S7: `Scaffold` + `SafeArea`, nội dung giữa màn, cuộn được, rộng tối đa như các màn đơn trước: icon `system_update` 48 `on-surface-variant`, tiêu đề `headline-sm` (semantics header), thân `body-md` `on-surface-variant`, dòng phiên bản `body-sm`, `FilledButton` rộng hết, cao ≥ 48, có focus. Web: thêm dòng nhắc đóng tab khác. Nút: Android mở `https://play.google.com/store/apps/details?id=<applicationId của flavor>` qua `linkOpenerProvider`, mở không được → dòng lỗi dưới nút (`body-sm`, màu `error`); web gọi `updateWebApp()`. Chuỗi ở Design Notes, qua ARB.
- `web/sw_client.js`: `window.ourMoneyUpdate()` luôn có (kể cả không có build id/SW): ghi `sessionStorage['ourmoney.update_requested']`, `location.reload()`. Lần tải sau, nếu cờ có (xoá ngay khi đọc): registration có `waiting`+`active` → kích hoạt như cũ nhưng bỏ qua khoá tải-lại-một-lần; có `installing`+`active` → chờ `installing` thành `installed` (tối đa 15 s) rồi kích hoạt như trên; còn lại → chạy như cũ. `updateWebApp()` (Dart, `lib/app/page_reload_web.dart`) gọi `window.ourMoneyUpdate` nếu là hàm, không thì `location.reload()`; stub không làm gì.
- `config/app.min_write_schema`: `functions/scripts/app_config.ts` `ensureAppConfig(db)` trong transaction: field đã là số nguyên dương → giữ nguyên; thiếu/sai → đặt `1` bằng merge; không đụng field khác (`policy_version`, `privacy_policy_url`). CLI `functions/scripts/init_app_config.ts`, `npm --prefix functions run init-app-config -- --project <id>`: chỉ nhận `demo-ourmoney` (bắt buộc có `FIRESTORE_EMULATOR_HOST`), `ourmoney-dev`, `ourmoney-prod` (bắt buộc thêm `--confirm-prod`); in kết quả `created`/`updated`/`unchanged`.

**Never:**
- Không sửa `.github/`, `wrangler.jsonc`, `tool/automation/`, `AGENTS.md`, `firestore.rules`, `storage.rules`, Functions đã deploy (`functions/src/`); không chạy `firebase deploy`, không chạy script với `ourmoney-dev`/`ourmoney-prod`, không ghi vào project thật.
- Không áp giới hạn Gói, quảng cáo, `backend_provider` vào hành vi app (P3/AD-14 sau); không thêm `setCustomSignals`, không đổi `web/sw.js`.
- Không chặn khởi động chờ mạng; không coi lỗi fetch là lỗi báo cáo; không gửi giá trị cấu hình trong báo lỗi.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Lần đầu, offline | chưa fetch lần nào, không mạng | `FeatureFlags` = mặc định đóng gói, app chạy | fetch lỗi, không báo |
| Đã fetch trước | lần trước kích hoạt `min_app_version` `9.0.0` | mở app → S7 ngay (giá trị đã kích hoạt) | N/A |
| Nâng lúc đang mở | realtime/fetch đưa `min_app_version` > `appVersion` | S7 thay app ngay | N/A |
| Hạ lại | `min_app_version` ≤ `appVersion` | S7 biến mất, về màn cũ | N/A |
| Giá trị hỏng | `min_app_version` `"abc"`, `plan_free_max_members` `"x"` | không chặn; khoá đó dùng mặc định | báo `InvalidRemoteConfigError([...keys])`, không giá trị |
| Bằng nhau | `min_app_version` `0.1` vs `0.1.0` | không chặn | N/A |
| Emulator | `USE_EMULATOR=true` | `BundledFeatureFlags`, không gọi Remote Config | N/A |
| Android cập nhật | chạm nút | mở Play listing `com.ourmoney.app[.dev]` | mở lỗi → dòng lỗi dưới nút |
| Web cập nhật, bản mới đã chờ | `waiting`+`active` | `ourMoneyUpdate` → tải lại → kích hoạt → tải lại vào build mới | > 1 cửa sổ → bản cũ, S7 còn (có dòng nhắc) |
| Web cập nhật, bản mới chưa cài | trang mới đăng ký `sw.js?v=B`, `installing` | chờ cài ≤ 15 s → kích hoạt → build mới | quá 15 s/`redundant` → chạy bản cũ |
| Khởi tạo `config/app` | không có doc / `min_write_schema` thiếu / đã `3` | tạo `1` / thêm `1` giữ field khác / giữ `3` | project ngoài danh sách, prod thiếu `--confirm-prod`, demo thiếu Emulator → thoát mã ≠ 0 |

</intent-contract>

## Code Map

- `pubspec.yaml` -- thêm `firebase_remote_config: 7.1.0` (theo thứ tự chữ cái, như các dòng firebase khác); `version: 0.1.0+1` là nguồn của `appVersion`.
- `lib/app/bootstrap.dart:69-125` -- `bootstrap(...)`: thêm `FeatureFlags? featureFlags`, override `featureFlagsProvider`; doc comment liệt kê từng tham số (giữ kiểu viết). `backendTarget.usesEmulator` chọn `BundledFeatureFlags`.
- `lib/app/providers.dart` -- mẫu provider keepAlive mặc định (`pushServiceProvider`, `homeScreenHintServiceProvider`), `isWebProvider`, `flavorProvider`, `linkOpenerProvider`, `pageReloaderProvider`; thêm `featureFlagsProvider` (mặc định `BundledFeatureFlags`), `featureFlagValuesProvider` (Stream), `currentFeatureFlagsProvider` (đồng bộ; tải/lỗi → mặc định), `runningAppVersionProvider`, `updateRequiredProvider`, `appUpdateLauncherProvider` (`Future<bool> Function()`). Tái tạo `providers.g.dart`.
- `lib/app/app.dart:62-90` -- `OurMoneyApp.builder`: `applyTextScale(context, UpdateRequiredGate(child: child ?? …), …)`; doc comment nhắc S7.
- `lib/app/page_reload.dart`, `page_reload_stub.dart`, `page_reload_web.dart` -- mẫu export có điều kiện + `@JS` extension type; thêm `updateWebApp()` (đọc `globalContext['ourMoneyUpdate']`, `isA<JSFunction>()`).
- `lib/app/flavor.dart` -- thêm `applicationIdOf(Flavor)` (`com.ourmoney.app`, `.dev` theo `android/app/build.gradle.kts:38,49`) và `playStoreListing(Flavor)`.
- `lib/services/home_screen_hint_service.dart` -- mẫu port pure Dart + lớp mặc định cùng file; `lib/services/impl/firebase/firebase_analytics_service.dart` -- mẫu adapter Firebase nhỏ.
- `lib/services/error_reporter.dart` -- `recordError(error, stack, reason:)`; `lib/services/impl/report_scrubber.dart` -- báo lỗi chỉ gửi tên kiểu + stack.
- `lib/presentation/common/empty_state.dart` -- mẫu bố cục giữa màn cuộn được, icon 48, `headline-sm` header, `body-md`; `lib/presentation/theme/app_typography.dart` (`headlineSm`, `bodyMd`, `bodySm`), `design_tokens.dart` (`AppSpacing`), `context.appColors`.
- `lib/presentation/consent/consent_screen.dart` -- mẫu màn đơn ngoài shell (rộng tối đa, nút chính).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- `@key` có `description`; `test/l10n/arb_keys_test.dart` đòi en == vi.
- `web/sw_client.js` -- `shellReady()`, `activateWaiting(container, registration, build)` (khoá `RELOAD_KEY_PREFIX`), hằng ở đầu IIFE; `test/web/sw_client.test.mjs` -- `loadClient({register, session, …})`, worker giả `fakeWorker`; registration giả cần thêm `installing` có `state` + `addEventListener('statechange')`.
- `remoteconfig.template.json` (mới, gốc repo), `firebase.json` -- thêm `"remoteconfig": {"template": "remoteconfig.template.json"}` (emulator bỏ qua).
- `functions/package.json` -- thêm script `init-app-config`; `functions/tsconfig.json` `include` thêm `scripts` (build chỉ `src`, nên script không deploy); test chạy `node --test "test/**/*.test.ts"` trên Firestore Emulator, mẫu ở `functions/test/record_consent.test.ts:60-80` (lấy `getFirestore()`, xoá `config/app`).
- `test/support/auth_harness.dart:38-95` -- `pumpAuthApp`/`appWithAuth`: thêm `FeatureFlags? featureFlags`, `AppVersion? runningVersion`, `AppUpdateLauncher? appUpdateLauncher`. `test/presentation/layout_stress_test.dart` -- thêm S7. `test/support/design_md.dart` -- đọc token để so màu.
- `test/presentation/home_screen_hint/home_screen_hint_test.dart:355-366` -- mẫu golden `goldens/${Platform.operatingSystem}/…`, `goldenPlatforms`.
- `integration_test/app_test.dart:126-145, 217-228` -- `ProviderScope` overrides; sau `03-home` chèn bước S7 (`03b-update-required`).
- `docs/firebase-environments.md` -- thêm mục "Remote config and forced update (Story 1.10)".

## Tasks & Acceptance

**Execution:**
- `pubspec.yaml`, `pubspec.lock` -- thêm package (`flutter pub add firebase_remote_config:7.1.0`).
- `lib/app/app_version.dart` -- `const String appVersion = '0.1.0';` kèm doc nói test giữ bằng pubspec.
- `lib/services/feature_flags.dart` -- `FeatureFlags` (`Stream<FeatureFlagValues> watch()`), `FeatureFlagValues` (+ `fromRaw`, `defaults`, `invalidKeys`), `Plan`, `PlanLimits` (`-1` → `null` = không giới hạn), `BackendProvider`, `AppVersion` (`tryParse`, `compareTo`), `featureFlagDefaults`, `isUpdateRequired(min, running)`, `BundledFeatureFlags`, `InvalidRemoteConfigError`.
- `lib/services/impl/firebase/firebase_feature_flags.dart` -- `RemoteConfigSource`, adapter thật bọc `FirebaseRemoteConfig.instance`, `FirebaseFeatureFlags({required reporter, required flavor, RemoteConfigSource? source})`.
- `lib/app/providers.dart` (+ `.g.dart`), `lib/app/bootstrap.dart`, `lib/app/flavor.dart`, `lib/app/page_reload*.dart`, `lib/app/app.dart` -- như Code Map.
- `lib/presentation/update/update_required_screen.dart` -- `UpdateRequiredScreen` (S7); `lib/presentation/update/update_required_gate.dart` -- `UpdateRequiredGate`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- 7 chuỗi ở Design Notes.
- `web/sw_client.js` -- `window.ourMoneyUpdate`, xử lý cờ cập nhật theo Boundaries; cập nhật comment đầu file.
- `remoteconfig.template.json`, `firebase.json` -- 17 tham số, `valueType` đúng, `description` tiếng Anh ngắn.
- `functions/scripts/app_config.ts`, `functions/scripts/init_app_config.ts`, `functions/package.json`, `functions/tsconfig.json`, `functions/test/app_config.test.ts` -- script và test trên Emulator (tạo mới, thêm field giữ field khác, giữ giá trị hợp lệ, sửa giá trị sai kiểu, chạy lại idempotent; kiểm tham số CLI: project lạ, prod thiếu `--confirm-prod`, demo thiếu Emulator bị từ chối).
- `test/services/feature_flags_test.dart` -- `fromRaw` mọi khoá (đúng, sai, thiếu), `AppVersion` (so sánh, `+build`, dạng sai), `isUpdateRequired`, `backendProviderFor` (chuỗi, JSON, Hộ lạ, tên lạ, JSON hỏng), `BundledFeatureFlags`.
- `test/services/firebase/firebase_feature_flags_test.dart` -- với `RemoteConfigSource` giả: mặc định được `setDefaults` đúng `featureFlagDefaults`; phát giá trị kích hoạt trước rồi giá trị fetch; realtime → activate → phát; fetch lỗi không báo; khởi tạo lỗi → báo + phát mặc định; khoá hỏng báo một lần không kèm giá trị; `minimumFetchInterval` theo flavor.
- `test/app/app_version_test.dart` -- `appVersion` == version trong `pubspec.yaml`; `test/app/remote_config_template_test.dart` -- template có đúng tập khoá, `valueType` và `defaultValue` bằng `featureFlagDefaults`; `firebase.json` trỏ template.
- `test/app/flavor_test.dart`, `test/app/page_reload_test.dart`, `test/app/bootstrap_test.dart` -- Play listing theo flavor; `updateWebApp` stub không ném; bootstrap với `featureFlags` truyền vào và Emulator → `BundledFeatureFlags`.
- `test/presentation/update/update_required_test.dart` -- gate: không chặn khi bằng/thấp/đang tải; chặn ở S1, S2, shell, khi đang mở dialog; hạ lại → về đúng route; Android nút gọi Play listing đúng flavor, mở lỗi → dòng lỗi; web nút gọi launcher web, có dòng nhắc tab; nút ≥ 48 + focus; tiêu đề header; vi/en; golden S7 360×800 sáng vi (windows + linux).
- `test/support/fake_feature_flags.dart`, `test/support/auth_harness.dart`, `test/presentation/layout_stress_test.dart` -- fake điều khiển được (StreamController); S7 vào bài stress (360/200%, 320/100%, +40%, vi/en, Android và web).
- `test/web/sw_client.test.mjs` -- `ourMoneyUpdate` khi không SW/không build; cờ + `waiting` bỏ qua khoá; cờ + `installing` → `installed` → kích hoạt; cờ + `installing` quá 15 s/`redundant` → chạy bản cũ; không cờ + `installing` → như cũ; cờ bị xoá sau khi đọc.
- `integration_test/app_test.dart` -- override `featureFlagsProvider` (fake) và `appUpdateLauncherProvider` (đếm); sau `03-home`: nâng `min_app_version` → S7 (`03b-update-required`), chạm nút → đếm 1; hạ lại → về Home.
- `docs/firebase-environments.md` -- mục Story 1.10: danh sách khoá và ý nghĩa, mặc định đóng gói, fetch/realtime, Emulator dùng mặc định, cách nâng `min_app_version` (console, dạng `x.y.z`, so với `version` của pubspec), deploy template `--only remoteconfig` (cảnh báo ghi đè giá trị console), chạy `init-app-config` (dev rồi prod, prod là việc "Ask Vuong"), Remote Config chạy trước đồng ý (Installation ID, chức năng, không Analytics), web cập nhật qua `ourMoneyUpdate`.

**Acceptance Criteria:**
- Given Remote Config của `dev` (hoặc chưa có template), when app khởi động, then `FeatureFlags` có đủ 17 khoá với giá trị đã kích hoạt hoặc mặc định đóng gói, kể cả offline lần đầu.
- Given template trong repo, when so với mặc định đóng gói, then cùng tập khoá, kiểu và giá trị mặc định.
- Given Firestore Emulator, when chạy `init-app-config` cho `demo-ourmoney`, then `config/app.min_write_schema` là `1` (hoặc giữ giá trị hợp lệ sẵn có) và field khác không đổi; chạy lại không đổi gì.
- Given `min_app_version` cao hơn `appVersion`, when mở app hoặc giá trị đổi lúc đang mở, then chỉ thấy S7 ở mọi màn (S1, S2, shell); nút mở Google Play trên Android, tải lại vào build mới trên web.
- Given S7 ở 360 px/200% và 320 px/100%, chuỗi +40%, vi và en, then không tràn.

## Spec Change Log

## Review Triage Log

### 2026-11-29 — Review pass
- verdicts: 29 findings — high 0, medium 1, low 23, false 5, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) App đang mở không fetch lại khi quay về foreground, chỉ dựa realtime — SDK Android/web tự nối lại realtime khi app/tab quay lại; chỉ lỡ khi realtime hỏng hẳn; sửa cần thêm xử lý vòng đời app (nhánh mới).
  - `[low]` `[patch]` (blind) Một lần chạm web không cập nhật khi mạng chậm: `register()` quá 3 s thì bản cũ chạy và cờ đã bị xoá — gộp với edge E5: khi có cờ, timer đăng ký dùng `INSTALL_TIMEOUT_MS` (15 s); thêm test node.
  - `[low]` `[patch]` (blind) Trang Play của `dev` có thể "không tìm thấy" mà S7 không biết — gộp với edge E7: docs nói `dev` chưa lên Play (Epic 5), tester cài bản mới bằng tay.
  - `[low]` `[patch]` (blind) Docs "Forcing an update" thiếu điều kiện Play duyệt xong và rollout 100% — thêm câu vào docs.
  - `[low]` `[patch]` (blind) Bản chỉ tăng `+build` không ép cập nhật được, docs không nói — thêm câu: bản có thể cần ép phải tăng `x.y.z`, `appVersion` đổi cùng pubspec.
  - `[false]` `[reject]` (blind) `currentFeatureFlags` bỏ giá trị cũ khi reload/lỗi — `featureFlagsProvider` không đổi nên provider không reload, và `watch()` của adapter/fake không bao giờ phát lỗi; chỉ "loading" trước giá trị đầu.
  - `[low]` `[patch]` (blind) Gate gỡ cả cây router: dialog, nhập dở mất — gộp với edge E3, E9: đây là thiết kế của spec (S7 thay `child`); sửa doc comment gate và docs: về đúng màn, nhưng dialog đang mở và nhập dở mất.
  - `[low]` `[patch]` (blind) Trình đọc màn hình không được báo khi S7 hiện giữa phiên — bọc S7 trong `Semantics(scopesRoute, namesRoute)` có nhãn tiêu đề; thêm assert.
  - `[low]` `[patch]` (blind) Lỗi chính tả "aI assistant" ở 3 mô tả template — sửa thành "AI assistant".
  - `[low]` `[reject]` (blind) `init-app-config` hạ `min_write_schema` sai kiểu (chuỗi `"3"`) về 1 — hành vi spec ghi; cần ai đó nhập chuỗi trong console rồi chạy script, khi chưa có rule nào đọc field; sửa thêm nhánh/cờ mới.
  - `[low]` `[patch]` (blind) Docs không nói cách nâng `min_write_schema` và quan hệ với `min_app_version` — thêm câu theo AD-12.
  - `[low]` `[reject]` (blind) Test CLI đầu-cuối của script yếu (chấp nhận mọi kết quả, không đọc doc) — do chạy song song với test `recordConsent` cùng `config/app`; logic đã phủ đủ bằng test `ensureAppConfig` trên doc riêng; sửa cần tham số CLI mới.
  - `[low]` `[patch]` (blind) Docs mâu thuẫn "never run scripts against prod" với lệnh `init-app-config` trên prod — thêm ngoại lệ: thiết lập môi trường đi kèm deploy prod có chủ đích, việc "Ask Vuong".
  - `[low]` `[patch]` (blind) Câu "chỉ dùng Installation ID" trước đồng ý không chính xác — fetch Remote Config còn gửi app ID, phiên bản, ngôn ngữ, múi giờ, nền tảng; sửa docs và doc comment adapter.
  - `[low]` `[reject]` (edge E1) Khởi động lạnh, bản cũ hiện vài khung hình trước S7 — spec chọn "đang tải → không chặn"; `ensureInitialized` đọc cục bộ, nhanh; sửa cần giữ splash chờ giá trị (nhánh mới).
  - `[low]` `[reject]` (edge E2) `getAll()` lỗi cả hai lần sau khởi tạo thành công → không phát, không báo — kết quả vẫn là mặc định (provider loading → defaults), chỉ thiếu báo cáo; lỗi kênh nền tảng hiếm.
  - `[low]` `[patch]` (edge E3) Gate gỡ cây con, future `showDialog` không xong, nhập dở mất — cùng gốc blind "gate gỡ cây router".
  - `[low]` `[reject]` (edge E4) `updateWebApp` ném thì nút web im lặng — `ourMoneyUpdate` bọc `sessionStorage` trong try/catch, `location.reload()` gần như không ném; sửa thêm chuỗi/nhánh mới.
  - `[low]` `[patch]` (edge E5) `register()` trả sau 3 s làm mất cờ cập nhật — cùng gốc blind "một lần chạm web".
  - `[low]` `[reject]` (edge E6) Điều hướng tải lại quá 3 s nên SW trả `index.html` cũ, đăng ký lại build cũ — chỉ khi mạng chậm hơn 3 s; lần chạm sau khi mạng ổn vẫn cập nhật; sửa cần nhánh giữ cờ mới.
  - `[low]` `[patch]` (edge E7) Trang Play `dev` "không tìm thấy" — cùng gốc blind về trang Play `dev`.
  - `[low]` `[reject]` (edge E8, claim) AC "chỉ thấy S7" bị lệch lúc khởi động lạnh — cùng lý do E1.
  - `[low]` `[patch]` (edge E9, claim) "Quay lại đúng chỗ" chỉ đúng với route — cùng gốc blind "gate gỡ cây router"; sửa câu docs/comment.
  - `[medium]` `[patch]` (verification-gap) Lời gọi Dart → `window.ourMoneyUpdate` của nút S7 web không test nào chạy (VM dùng stub, e2e thay launcher bằng bộ đếm) — e2e web dùng launcher thật, thay `window.ourMoneyUpdate` bằng stub ghi nhận qua helper import có điều kiện, kiểm được gọi một lần.
  - `[false]` `[reject]` (intent) Run không HALT blocked dù còn việc sau merge (deploy template, `init-app-config` trên `dev`) — code chạy đúng không cần chúng (mặc định đóng gói; chưa rule nào đọc `min_write_schema` tới Epic 3); như deploy rules/functions ở 1.2b/1.6, đây là bước rollout sau merge, ghi cho Vuong.
  - `[false]` `[reject]` (intent) Remote Config của từng môi trường chưa có tham số (R1b) — cùng lý do: app đọc đủ khoá nhờ mặc định; template trong repo để Vuong deploy.
  - `[false]` `[reject]` (intent) `config/app.min_write_schema` chưa có trên `dev`/`prod` (R2b) — cùng lý do; script idempotent đã test trên Emulator, chạy trên project thật là việc sau merge.
  - `[false]` `[reject]` (intent) Không có test Rules đọc `min_write_schema` (R2c) — story không thêm/đổi rule nào; `get()` trong Rules không qua rule đọc; rule ghi sổ và test của nó ở Epic 3.
  - `[low]` `[reject]` (intent) Đường Play thật và SW thật qua hai build chỉ kiểm bằng giả — mở Play trong e2e rời app; SW thật cần job trình duyệt trong `.github/` (ngoài phạm vi); phần Dart → JS được phủ bởi patch verification-gap.

## Design Notes

- **Vì sao hằng `appVersion`:** `PackageInfo` trên web lấy `version.json?cachebuster=…` từ mạng (SW không có trong cache) nên báo phiên bản của server, bản cũ không bao giờ bị chặn; hằng biên dịch vào build mới đúng là phiên bản đang chạy, trên cả Android lẫn web. Test buộc khớp pubspec.
- **Vì sao web cần cờ cập nhật:** `sw.js` lấy build id từ query nên `registration.update()` tải lại đúng `sw.js?v=A`; chỉ trang mới (index.html đi mạng trước) mới đăng ký `sw.js?v=B`. Tải lại một lần thì B mới cài nền và trang vẫn chạy A; cờ cho lần tải đó chờ B cài xong rồi chuyển, nên một lần chạm là đủ.
- **Vì sao S7 ở `builder`:** chặn mọi thứ, kể cả S1/S2 và dialog trên root navigator, mà không thêm nhánh vào `authRedirect`; router giữ vị trí nên hạ `min_app_version` là về đúng chỗ.
- **`min_write_schema` và Rules:** `get()` trong Rules không qua rule đọc, nên Rules đọc được field khi doc có; rule ghi sổ dùng nó ở Epic 3 (AD-12). Script để chạy được lại; `dev`/`prod` do Vuong chạy sau merge (giống deploy rules/functions các story trước).
- **Chuỗi (vi / en):** `updateRequiredTitle` "Cần cập nhật OurMoney"/"Update OurMoney"; `updateRequiredBody` "Bản OurMoney này đã cũ và không dùng được nữa. Cập nhật lên bản mới để tiếp tục."/"This version of OurMoney is out of date and can no longer be used. Update to the new version to continue."; `updateRequiredVersions(current, minimum)` "Bản đang dùng: {current} · Bản tối thiểu: {minimum}"/"This version: {current} · Required: {minimum}"; `updateRequiredActionAndroid` "Cập nhật trên Google Play"/"Update on Google Play"; `updateRequiredActionWeb` "Tải lại để cập nhật"/"Reload to update"; `updateRequiredWebTabsHint` "Nếu OurMoney đang mở ở tab hoặc cửa sổ khác, hãy đóng chúng rồi tải lại."/"If OurMoney is open in another tab or window, close it, then reload."; `updateRequiredOpenFailed` "Không mở được Google Play. Hãy mở Google Play và tìm OurMoney."/"Could not open Google Play. Open Google Play and search for OurMoney."

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: exit 0
- `flutter analyze` -- expected: không lỗi, không cảnh báo
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test` -- expected: tất cả pass, gồm golden (Linux golden trong WSL như các story trước) và `node --test` của `test/web/`
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: thành công
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên emulator Android -- expected: pass, có ảnh `03b-update-required`
- Bản web như CI (chromedriver + `flutter drive` 390×844 trong `emulators:exec`) -- expected: pass
- `flutter build web --release --dart-define=FLAVOR=dev` -- expected: thành công

**Manual checks (if no CLI):**
- Sau merge (Vuong): deploy template `--only remoteconfig` lên `dev`, chạy `init-app-config --project ourmoney-dev`; trên `dev` nâng `min_app_version` → S7 trên Android và web, nút cập nhật hoạt động; hạ lại.

## Auto Run Result

Status: done

**Tóm tắt:** Thêm cấu hình từ xa và bắt buộc cập nhật. Port `FeatureFlags` (pure Dart, `lib/services/feature_flags.dart`) đọc 17 khoá Remote Config `snake_case` (`min_app_version`, `backend_provider` theo Hộ, 2 cờ, tần suất quảng cáo, 12 giới hạn Gói) với mặc định đóng gói `featureFlagDefaults`; giá trị hỏng về mặc định của khoá đó và tên khoá được báo (không kèm giá trị). Adapter Firebase Remote Config (`firebase_remote_config 7.1.0`) phát giá trị đã kích hoạt trước ngay khi khởi động, fetch nền, áp realtime; Emulator chỉ dùng mặc định. Phiên bản đang chạy là hằng `appVersion` (test giữ bằng pubspec). S7 (`UpdateRequiredGate` trong `builder` của `MaterialApp`) thay toàn bộ app khi bản thấp hơn `min_app_version`: Android mở trang Google Play của flavor, web gọi `window.ourMoneyUpdate()` (cờ `sessionStorage` cho lần tải sau chờ build mới cài xong rồi chuyển). Template `remoteconfig.template.json` khớp mặc định; script idempotent `init-app-config` khởi tạo `config/app.min_write_schema` (chỉ 3 project, prod cần `--confirm-prod`).

**File thay đổi:**
- `pubspec.yaml`, `pubspec.lock` — thêm `firebase_remote_config 7.1.0`.
- `lib/services/feature_flags.dart` — port, giá trị, phân tích khoá, `AppVersion`, `BundledFeatureFlags`, `InvalidRemoteConfigError`.
- `lib/services/impl/firebase/firebase_feature_flags.dart` — adapter Remote Config qua seam `RemoteConfigSource`.
- `lib/app/app_version.dart`, `lib/app/providers.dart`, `lib/app/bootstrap.dart`, `lib/app/app.dart`, `lib/app/flavor.dart`, `lib/app/page_reload*.dart` — hằng phiên bản, provider cờ/chặn/launcher, nối bootstrap, gate trong builder, trang Play theo flavor, `updateWebApp()`.
- `lib/presentation/update/*` — S7 và gate.
- `lib/l10n/app_vi.arb`, `app_en.arb` — 7 chuỗi S7.
- `web/sw_client.js` — `window.ourMoneyUpdate` và xử lý cờ cập nhật.
- `remoteconfig.template.json`, `firebase.json` — template Remote Config; `scripts` không deploy cùng Functions.
- `functions/scripts/*`, `functions/test/app_config.test.ts`, `functions/package.json`, `functions/tsconfig.json` — script `init-app-config` và test trên Emulator.
- `test/**` — test cờ, adapter, template, phiên bản, S7 (widget, golden windows + linux, stress layout), bootstrap, flavor, `sw_client.js` (node); fake và harness.
- `integration_test/app_test.dart`, `integration_test/support/web_update_stub*.dart` — bước S7 (`03b-update-required`); trên web chạy launcher thật với stub `window.ourMoneyUpdate`.
- `docs/firebase-environments.md` — mục "Remote config and forced update (Story 1.10)", ngoại lệ prod.
- `_bmad-output/implementation-artifacts/sprint-status.yaml` — 1.10 `done`.

**Kết quả review (29 phát hiện: 0 high, 1 medium, 23 low, 5 false, 0 maybe-false):**
- Patch đã áp (11 entry: medium 1, low 10): e2e web chạy launcher S7 thật tới `window.ourMoneyUpdate` (medium); timer đăng ký 15 s khi người dùng bấm cập nhật (+ test node); S7 là route có tên cho trình đọc màn hình (+ assert); sửa chính tả template; docs: điều kiện rollout 100% trước khi nâng, phải tăng `x.y.z`, `dev` chưa có trên Play, quay về đúng màn nhưng dialog/nhập dở mất, cách nâng `min_write_schema` cùng `min_app_version` (AD-12), ngoại lệ chạy script trên prod ("Ask Vuong"), dữ liệu fetch Remote Config gửi trước đồng ý.
- Defer: không có.
- Bị loại (lý do ở Review Triage Log): không fetch lại khi về foreground (realtime tự nối lại); script hạ `min_write_schema` sai kiểu về 1; test CLI đầu-cuối yếu; nháy vài khung hình trước S7 lúc khởi động lạnh (cả claim AC); `getAll()` lỗi sau khởi tạo; `updateWebApp` ném; điều hướng quá 3 s trả `index.html` cũ; đường Play/SW thật chỉ kiểm bằng giả. False: `currentFeatureFlags` bỏ giá trị cũ (provider không reload, stream không lỗi); 3 dòng intent về deploy template / chạy script trên `dev`/`prod` (bước rollout sau merge, code chạy đúng không cần); thiếu test Rules (không có rule mới).
- Đề xuất review tiếp: `false` — lượt đầu chỉ patch 1 entry medium, không có high.

**Kiểm tra đã chạy (sau patch):**
- `dart format --set-exit-if-changed` — 0 thay đổi; `flutter analyze` — không lỗi; `dart run tool/check_imports.dart` — OK.
- `flutter test` — 911 pass, 1 skip có từ trước (gồm golden S7 và `node --test` của `test/web/`).
- `npm --prefix functions run lint` và `build` — thành công; trên Emulator: Functions 76/76, Rules 61/61.
- Android `emulators:exec … "flutter test integration_test --flavor dev -d emulator-5554"` — pass.
- Bản web như CI (chromedriver + `flutter drive` headless 390×844 trong `emulators:exec`) — pass, có ảnh `03b-update-required`, stub `window.ourMoneyUpdate` được gọi đúng một lần.
- `flutter build web --release --dart-define=FLAVOR=dev` — thành công; `build/web/sw_client.js` có `ourMoneyUpdate`.

**Rủi ro còn lại / việc cho người (Vuong):**
- Sau merge: deploy template `npx firebase-tools@15.37.0 deploy --only remoteconfig --project dev` (ghi đè giá trị đang có trong console), chạy `npm --prefix functions run init-app-config -- --project ourmoney-dev`, rồi trên `dev` nâng `min_app_version` → kiểm S7 và nút trên Android và web, rồi hạ lại. `prod` là việc "Ask Vuong", làm sau.
- `AGENTS.md` ("Known pitfalls") ghi không trỏ script vào `prod`; docs nay có ngoại lệ cho thiết lập môi trường đi kèm deploy prod có chủ đích — nên ghi ngoại lệ này vào `AGENTS.md` (file ngữ cảnh agent, pipeline không sửa).
- Đường web thật (SW qua hai build) và trang Play thật chỉ kiểm bằng giả lập; `dev` chưa có trên Play nên nút S7 trên Android `dev` có thể mở trang "không tìm thấy".
- Khởi động lạnh với giá trị đã chặn: bản cũ có thể hiện vài khung hình trước S7 (theo thiết kế "đang tải → không chặn").
