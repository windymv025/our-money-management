---
title: 'Story 1.2 — Hai môi trường Firebase và Emulator'
type: 'feature'
created: '2026-11-28'
status: 'done'
route: 'dispatch'
baseline_commit: '8bf1e31e6a274be24ced73507921f58635928c1a'
review_loop_iteration: 0
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** App chưa nối Firebase nào: chưa có project `dev`/`prod`, chưa có Emulator cho test, `ErrorReporter` vẫn đổ vào `NoopErrorSink`, và PR chưa có bản web xem trước. Story sau (1.2b, 1.5…) không có chỗ chạy thử an toàn.

**Approach:** Tạo hai project Firebase `asia-southeast1` (Blaze, cảnh báo ngân sách), đăng ký app Android/web theo flavor; khởi động Firebase qua một adapter trong `services/impl/` chọn project theo flavor hoặc Emulator theo cờ; nối Crashlytics (Android) và adapter web vào `ErrorReporter` có lọc AD-15, vẫn tắt tới khi đồng ý; CI chạy automation test trên Emulator và deploy bản web `dev` lên Cloudflare Workers làm preview theo PR.

## Boundaries & Constraints

**Always:**
- Chỉ `lib/data/` và `lib/services/impl/` import SDK Firebase/Sentry; `app/bootstrap.dart` gọi qua interface `BackendInitializer` (đặt ở `lib/services/`), test inject bản giả.
- Ghim package theo bảng Stack: `firebase_core` 5.2.0, `cloud_firestore` 7.2.0, `firebase_auth` 7.1.0, `cloud_functions` 7.1.0, `firebase_storage` 14.1.0, `firebase_crashlytics` 6.1.0, `firebase_app_check` 0.5.2; `firebase-tools` 15.37.0 (gọi bằng `npx`, không cài toàn cục).
- Cờ Emulator: `--dart-define=USE_EMULATOR=true` (tuỳ chọn `EMULATOR_HOST`, mặc định `10.0.2.2` trên Android, `localhost` trên web). Cờ chỉ hợp lệ với flavor `dev`; `prod` + cờ → `StateError` lúc khởi động. Emulator dùng project `demo-ourmoney` (tiền tố `demo-` không chạm project thật, CI không cần credential) và không kích hoạt App Check.
- `integration_test` luôn khởi động với Emulator (truyền thẳng cấu hình trong test, không phụ thuộc dart-define).
- Báo lỗi ra ngoài vẫn **tắt** mặc định (Crashlytics `setCrashlyticsCollectionEnabled(false)` khi khởi động); chỉ `setCollectionEnabled(true)` (Story 1.6) mới bật.
- Trước khi tới sink, mọi báo cáo đi qua bộ lọc AD-15: chỉ giữ tên kiểu lỗi (`runtimeType`) và stack, bỏ thông điệp tự do và `reason` (đóng mục defer BH10 của 1.1).
- Android `allowBackup="false"` + `dataExtractionRules` loại trừ mọi dữ liệu (đóng mục defer BH19, vì từ story này app có cache Firestore).
- Bản web preview build flavor `dev`, trỏ project `dev`, không bao giờ trỏ `prod`. Source map không deploy.

**Never:**
- Không viết `firestore.rules`/`storage.rules` thật, `functions/`, test rules, cảnh báo Monitoring (Story 1.2b) — chỉ đặt rules mặc định từ chối tối thiểu để Emulator chạy được.
- Không `firebase deploy`, không ghi dữ liệu vào `dev`/`prod`, không chạy test trên project thật.
- Không đăng nhập (1.5), không Analytics/Remote Config (1.6/1.10), không service worker (1.9).
- Không secret trong repo (token Cloudflare, Sentry auth token ở GitHub Secrets).

**Quyết định (Vuong, 28/11/2026):**
- Tài nguyên đám mây: agent tạo hai project `ourmoney-dev` / `ourmoney-prod` (thêm hậu tố nếu trùng) và đăng ký app Android/web qua Firebase MCP / `flutterfire configure`, xin Vuong duyệt từng lệnh tạo. Vuong làm phần chỉ console làm được: nối Blaze, ngân sách (dev 5 USD, prod 20 USD/tháng, cảnh báo 50/90/100%, email do Vuong đặt), Firestore `(default)` + Storage `asia-southeast1`, khoá reCAPTCHA Enterprise, App Check.
- Cấu hình Firebase (`firebase_options_*.dart`, `google-services.json` từng flavor) commit vào repo: là định danh công khai, bảo vệ bằng App Check + giới hạn API key.
- Web: nếu Crashlytics web không dùng được từ Flutter thì dùng Sentry (`sentry_flutter`); Vuong tạo tài khoản/project Sentry, DSN nằm trong cấu hình build web. Ghi kết quả kiểm tra vào `docs/`.
- App Check: `prod` enforce ngay; `dev` chỉ theo dõi (metrics) tới Story 1.5 rồi mới enforce.
- Cloudflare: Vuong tạo API token ("Workers Scripts: Edit") và GitHub Secrets `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`. Ngoài preview theo PR, push vào `main` deploy bản web `dev` thành bản chính của Worker `ourmoney-dev`.
- Giữ spec đầy đủ dù vượt 1.600 token (~5.500).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Dev thường | `--flavor dev` | Firebase project `dev`, App Check debug provider | N/A |
| Prod | `--flavor prod` / web `FLAVOR=prod` | Firebase project `prod`, App Check Play Integrity / reCAPTCHA Enterprise | N/A |
| Dev + Emulator | `--flavor dev --dart-define=USE_EMULATOR=true` | project `demo-ourmoney`; Auth 9099, Firestore 8080, Functions 5001, Storage 9199 trên host đúng nền tảng | N/A |
| Prod + Emulator | `FLAVOR=prod USE_EMULATOR=true` | không khởi động | `StateError` trước `runApp` |
| Lỗi khi chưa đồng ý | lỗi bất kỳ | chỉ log trên máy; Crashlytics/adapter web không nhận gì | N/A |
| Lỗi sau khi bật | `StateError('Số dư 20.000 ₫ của Ví Mẹ')` | sink nhận kiểu `StateError` + stack, không có chuỗi thông điệp | Sink ném lỗi → log trên máy, không ném tiếp |
| Khởi tạo Firebase lỗi | mất mạng / cấu hình sai | lỗi đi vào `ErrorReporter`, app vẫn mở màn chờ | Không crash vòng lặp |
| PR từ fork | không có secret | job preview bỏ qua, CI vẫn xanh | N/A |

</frozen-after-approval>

## Code Map

- `lib/app/bootstrap.dart` -- `bootstrap(flavor, {reporter})` tạo `ConsentGatedErrorReporter(sink: NoopErrorSink())` rồi `runZonedGuarded`; thêm bước `await backend.initialize(...)` trong zone, trước `runApp`, và chọn sink thật. Giữ nguyên `installErrorHandlers`/các handler đã có test.
- `lib/app/providers.dart` -- `flavorProvider`, `errorReporterProvider` (override trong bootstrap); thêm provider cấu hình backend nếu cần cùng kiểu.
- `lib/app/flavor.dart` -- `resolveFlavor` (mẫu xử lý dart-define + `StateError`); tái dùng cho `USE_EMULATOR`.
- `lib/main.dart` -- giải flavor trước tiên; thêm giải cờ Emulator cùng chỗ.
- `lib/services/error_reporter.dart` -- `ErrorReporter`, `ErrorSink` (giữ chữ ký).
- `lib/services/impl/consent_gated_error_reporter.dart` -- giữ; `NoopErrorSink` còn dùng cho test/nền tảng không có sink.
- `tool/check_imports.dart` -- regex SDK cấm; thêm `sentry` nếu dùng Sentry.
- `android/app/build.gradle.kts`, `android/settings.gradle.kts` -- AGP 9.3.1, Kotlin 2.4.20; thêm plugin `com.google.gms.google-services` và `com.google.firebase.crashlytics` (bản tương thích AGP 9), `google-services.json` theo `src/dev/`, `src/prod/`.
- `android/app/src/main/AndroidManifest.xml` -- thêm `allowBackup`, `dataExtractionRules`.
- `.github/workflows/ci.yml` -- job `check`, `build-web`, `e2e-web` (đã có chromedriver + GIF); action đã ghim SHA, giữ kiểu ghim đó. `.github/actions/setup-flutter/action.yml` dùng chung.
- `integration_test/app_test.dart` -- hiện gọi app mở màn chờ; chuyển sang khởi động có Emulator.
- `test/app/bootstrap_test.dart` -- test bootstrap hiện có; bổ sung bằng `BackendInitializer` giả.
- `AGENTS.md` -- mục "Running and verifying": thêm lệnh Emulator; sửa lệnh symbols theo flavor (`build/symbols/<flavor>`, mục defer BH20) vì đang chạm đúng dòng đó.
- Môi trường máy: `firebase` toàn cục hỏng (đường dẫn anaconda) → dùng `npx firebase-tools@15.37.0`; không có `flutterfire`, `gcloud`, `wrangler` → `dart pub global activate flutterfire_cli`, `npx wrangler@<ghim>`. Tài khoản Firebase đăng nhập sẵn, chưa có project OurMoney nào.

## Tasks & Acceptance

**Execution:**
- [x] (agent tạo project + app qua MCP — xong; Vuong làm phần console — chờ) Tạo `dev`/`prod`, Blaze, ngân sách, Firestore `(default)` + Storage `asia-southeast1`, đăng ký app `com.ourmoney.app`, `com.ourmoney.app.dev`, web từng project; khoá reCAPTCHA Enterprise; bật App Check.
- [x] `firebase.json`, `.firebaserc`, `firestore.rules`, `storage.rules`, `firestore.indexes.json` -- alias `dev`/`prod`, cấu hình Emulator (Auth, Firestore, Functions, Storage, UI tắt ở CI), rules tối thiểu từ chối hết -- để Emulator chạy; rules thật ở 1.2b.
- [x] `pubspec.yaml`, `pubspec.lock` -- thêm package Firebase theo Stack (+ `sentry_flutter` nếu web cần).
- [x] `lib/services/impl/firebase/firebase_options_{dev,prod}.dart`, `android/app/src/{dev,prod}/google-services.json` -- sinh bằng `flutterfire configure` theo flavor (commit vào repo).
- [x] `lib/services/backend_initializer.dart`, `lib/services/backend_target.dart` -- interface + kiểu thuần Dart `BackendTarget` (flavor, emulator?, host) và `resolveBackendTarget` (ném `StateError` cho prod + Emulator).
- [x] `lib/services/impl/firebase/firebase_backend_initializer.dart` -- `initializeApp` theo flavor; Emulator → options `demo-ourmoney` + `useEmulator` cho Auth/Firestore/Functions/Storage; không Emulator → App Check (dev debug, prod Play Integrity / reCAPTCHA Enterprise); Crashlytics collection tắt.
- [x] `lib/services/impl/report_scrubber.dart` -- bộ lọc AD-15 bọc mọi sink (kiểu + stack).
- [x] `lib/services/impl/crashlytics_error_sink.dart` (+ adapter web: Crashlytics nếu dùng được, không thì Sentry; chọn theo `kIsWeb`) -- `ErrorSink` thật; `setCollectionEnabled` của reporter bật/tắt luôn collection của SDK.
- [x] `lib/app/bootstrap.dart`, `lib/main.dart`, `lib/app/providers.dart` -- nối initializer + sink; lỗi khởi tạo đi vào reporter, app vẫn chạy.
- [x] `android/...` -- plugin Gradle, `allowBackup=false`, `res/xml/data_extraction_rules.xml` loại trừ mọi domain.
- [x] `tool/check_imports.dart` -- thêm package mới vào danh sách cấm ngoài `data/`, `services/impl/`.
- [x] `test/` -- unit test `resolveBackendTarget` (đủ dòng ma trận), scrubber, sink (giả SDK qua lớp bọc mỏng), bootstrap với initializer giả (thành công/ném lỗi), check_imports với package mới.
- [x] `integration_test/app_test.dart` -- khởi động với Emulator, thấy màn chờ, `takeScreenshot`.
- [x] `.github/workflows/ci.yml` -- `e2e-web` cài Java 21, chạy `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney` quanh `flutter drive`; job `web-preview` (PR cùng repo, có secret): build web `dev`, tách source map, `wrangler versions upload --preview-alias pr-<số>`, cập nhật một comment cố định có URL; deploy bản chính trên push `main`.
- [x] `wrangler.jsonc` -- Worker `ourmoney-dev`, assets `build/web`, `not_found_handling: single-page-application`.
- [x] `docs/firebase-environments.md` -- project ID, vùng, ngân sách, App Check, cách chạy Emulator, quyết định Crashlytics web vs Sentry (AD-17), checklist console.
- [x] `AGENTS.md` -- lệnh Emulator + điều kiện chạy automation test; symbols theo flavor.

**Acceptance Criteria:**
- Given hai project đã tạo, when cài bản `dev` và `prod` cạnh nhau, then mỗi bản khởi tạo đúng project của nó (thấy trong log/console Firebase) và App Check có token hợp lệ.
- Given Emulator đang chạy, when `flutter test integration_test --flavor dev` trên emulator Android, then test pass và Emulator UI/log thấy kết nối; không request nào tới project thật.
- Given một PR cùng repo sửa mã, when CI chạy, then `e2e-web` chạy trên Emulator, GIF hiện trong comment, và comment preview có URL Cloudflare mở được bản web trỏ `dev`.
- Given chưa gọi `setCollectionEnabled(true)`, when app gặp lỗi, then Crashlytics console `dev` không nhận báo cáo nào; sau khi bật và gây lỗi thử, then nhận báo cáo không có thông điệp lỗi.

## Implementation Notes

- 28/11/2026 (agent điều phối, Vuong duyệt): đã tạo project `ourmoney-dev` (số 1082539481188) và `ourmoney-prod` (số 1029321711137) qua Firebase MCP, đăng ký app Android `com.ourmoney.app.dev` / `com.ourmoney.app` và một app web mỗi project. Đã ghi `android/app/src/{dev,prod}/google-services.json`, `lib/services/impl/firebase/firebase_options_{dev,prod}.dart` (`DevFirebaseOptions`, `ProdFirebaseOptions`, có `currentPlatform`) và `.firebaserc` (alias `dev`, `prod`, `emulator` = `demo-ourmoney`). Không cần chạy lại `flutterfire configure`.
- Phần console của Vuong **chưa làm** (Blaze, ngân sách, Firestore/Storage `asia-southeast1`, reCAPTCHA Enterprise, App Check, Sentry, Cloudflare token/secrets). Mã không được chờ các giá trị đó: khoá reCAPTCHA Enterprise và DSN Sentry đọc từ `--dart-define` (`RECAPTCHA_SITE_KEY`, `SENTRY_DSN`); thiếu thì bỏ qua App Check web / dùng `NoopErrorSink` cho web và log cảnh báo, không crash. Job Cloudflare bỏ qua khi thiếu secret. Các AC cần console (App Check có token, Crashlytics nhận báo cáo, URL preview) kiểm sau khi Vuong làm xong.
- Không gọi bất kỳ lệnh tạo/sửa tài nguyên đám mây hay `firebase deploy` nào nữa; chỉ dùng Emulator với `demo-ourmoney`.
- Subagent (28/11/2026): web dùng Sentry vì `firebase_crashlytics` 6.1.0 không hỗ trợ Flutter web (ghi ở `docs/firebase-environments.md`). Bỏ `FirebaseInitProvider` native để app mặc định luôn tạo từ Dart (tránh đụng `demo-ourmoney`); hệ quả: crash native trước khi Dart chạy không được báo. Tắt upload R8 mapping lên Crashlytics tới Epic 5. `dev` cho phép HTTP chỉ tới host Emulator. Thêm `ScrubbingErrorSink` bọc mọi sink, `SwitchableErrorSink`, `platform_error_sink.dart`. Kiểm: format, analyze, check_imports, `flutter test`, build AAB dev + web prod, automation test Android trên `emulators:exec`, `prod` + `USE_EMULATOR` dừng với `StateError`. Chưa chạy được bản web automation test ở máy (không có chromedriver).
- Điều phối (28/11/2026): tách `appCheckProviderFor` (thuần) khỏi `FirebaseBackendInitializer` và thêm `test/services/firebase/app_check_choice_test.dart` để phủ dòng "Dev thường"/"Prod" của ma trận. `tool/automation/run_epic.sh`: script tự bật Emulator (`npx firebase-tools@15.37.0 emulators:start --project demo-ourmoney`) quanh bước gate rồi tắt, vì automation test giờ cần Emulator mà phiên `claude -p` bị cấm `npx firebase:*`; không nới quyền trong `claude-settings.json`.

## Spec Change Log

## Review Triage Log

Vòng 1 (28/11/2026). VG = verification-gap, BH = blind-hunter, EC = edge-case-hunter.

| # | Phát hiện | Verdict | Bằng chứng | Route |
|---|---|---|---|---|
| VG1 | Chọn `DevFirebaseOptions`/`ProdFirebaseOptions` theo flavor không test nào chạy | medium | `_projectOptions` private, test chỉ đi nhánh Emulator; đảo hai nhánh vẫn xanh | patch P1 |
| VG2 | `bootstrap` với reporter mặc định (sink nền tảng) không có test | medium | Mọi test bootstrap truyền `RecordingErrorReporter`; dựng Crashlytics cần platform channel | defer (Story 1.6) |
| VG3 | Chỉ Firestore được chứng minh dùng Emulator; Auth/Storage/Functions không | medium | `app_test` chỉ thử Firestore `permission-denied`; xoá `useStorageEmulator` vẫn pass | patch P2 |
| VG4 | "Crashlytics tắt mỗi lần khởi động" không được kiểm | low | Không test nào đọc `isCrashlyticsCollectionEnabled`; sửa = một assert | patch P2 |
| VG-o1 | Automation test ghim `10.0.2.2`, không chạy được trên máy thật | medium | `app_test.dart` bỏ qua `EMULATOR_HOST`; gate `run_epic.sh` cho phép `ANDROID_DEVICE` máy thật | patch P3 |
| VG-o2 | `web-preview` đỏ trên mọi PR tới khi Worker tồn tại | medium | `publish_web_preview.sh` exit 1 khi không có URL; Worker chỉ tạo khi push `main`, mà merge cần CI xanh | patch P4 |
| BH1 | Cùng gốc VG-o2 | medium | như trên | patch P4 |
| BH2 | Bước deploy chính không kiểm `refs/heads/main` | low | Chỉ kiểm `event_name == 'push'`; sửa một biểu thức | patch P5 |
| BH3 | `web-preview` không chờ `e2e-web` | medium | `needs: check`; push `main` deploy được bản vừa trượt automation test | patch P5 |
| BH4 | Web `prod` thiếu khoá reCAPTCHA chạy không App Check, âm thầm | medium | `AppCheckChoice.none` chỉ log; prod enforce → mọi request bị từ chối mà không lỗi rõ | patch P6 |
| BH5 | Bật rồi tắt collection nhanh: lệnh bật đến sau thắng | low | Có thật trong `SentryErrorSink`/reporter nhưng cần hai lần đổi đồng ý chồng nhau; sửa phải thêm hàng đợi | reject |
| BH6 | Crash trước khi đồng ý nằm chờ, gửi khi bật collection | medium | Crashlytics giữ báo cáo khi collection tắt; không ai gọi `deleteUnsentReports` | patch P7 |
| BH7 | Cùng gốc VG-o1 | medium | như trên | patch P3 |
| BH8 | `stop_emulator` chỉ giết PID `npx`, Java còn giữ cổng | medium | Git Bash: con cháu không nhận tín hiệu; lần gate sau dùng nhầm Emulator cũ | patch P8 |
| BH9 | `--only ...functions` khi chưa có nguồn functions; readiness chỉ kiểm 8080 | low | CI/máy chạy `emulators:exec` không `--only` đã pass; bỏ `--only`, kiểm thêm 9099/9199 | patch P8 |
| BH10 | AGENTS.md chưa ghi `npx`, `java`, `curl` cho pipeline | low | Sửa file hướng dẫn agent | defer |
| BH11 | `.firebaserc` `default` = `ourmoney-dev` | medium | Lệnh `firebase` thiếu `--project` chạm project thật; đổi `default` sang `demo-ourmoney` | patch P9 |
| BH12 | Checklist console không dặn tạo Firestore/Storage ở chế độ production | medium | Rules giữ chỗ không deploy; "test mode" mở 30 ngày khi preview công khai | patch P9 |
| BH13 | Rules giữ chỗ không có test rules | false | Intent loại trừ: "Never: … test rules (Story 1.2b)" trong khối đã chốt | reject |
| BH14 | Sentry web thiếu `release`/source map, preview và main cùng `environment` | low | Có thật nhưng Sentry chưa có DSN; thêm cấu hình mới | reject |
| BH15 | Phụ thuộc `sentry_flutter` dù chỉ dùng `Sentry.init` Dart trên web | low | Kéo SDK native Android vào APK không dùng; đổi sang package `sentry` | patch P10 |
| BH16 | Worker thiếu header bảo mật/no-cache | low | Tính năng mới (service worker, cache ở 1.9); preview vẫn mở được | reject |
| BH17 | Tài liệu nói Emulator "phải đang chạy" rồi lại dùng `emulators:exec` | low | `docs/firebase-environments.md` sửa trực tiếp; phần AGENTS.md defer | patch P9 / defer |
| EC1 | Cùng gốc BH5 (Sentry) | low | như trên | reject |
| EC2 | Cùng gốc BH5 (reporter) | low | như trên | reject |
| EC3 | Tắt SDK ném lỗi → cờ tắt nhưng native vẫn thu | low | Hiếm (SDK đã khởi tạo); sửa cần thêm nhánh xử lý | reject |
| EC4 | Bật SDK ném lỗi → `isCollectionEnabled` true mà không gửi | low | Hiếm; hệ quả chỉ là mất báo cáo | reject |
| EC5 | Khởi tạo quá 15 s vẫn chạy nền | low | Hiếm; thêm trạng thái backend là bề mặt mới | reject |
| EC6 | `FirebaseFunctions.instance` mặc định không trỏ Emulator | low | Chưa có caller; mọi chỗ dùng `instanceFor(region)`; caller sai sẽ lỗi ồn | reject |
| EC7 | Cùng gốc VG-o1 | medium | như trên | patch P3 |
| EC8 | `EMULATOR_HOST` là IP LAN bị chặn cleartext | low | Tài liệu chỉ hướng dẫn `adb reverse` + `localhost` | reject |
| EC9 | `EMULATOR_HOST` có scheme/cổng | low | Lỗi ồn lúc chạy, chỉ khi nhập sai tay | reject |
| EC10 | Cổng 8080 đã bận → readiness qua ngay với server lạ | medium | Cùng gốc BH8 | patch P8 |
| EC11 | Cùng gốc BH8 | medium | như trên | patch P8 |
| EC12 | Cùng gốc BH9 | low | như trên | patch P8 |

## Design Notes

Ranh giới: `bootstrap` chỉ biết `BackendInitializer.initialize(BackendTarget)`; mọi `import 'package:firebase_*'` nằm trong `services/impl/firebase/`. Nhờ vậy `bootstrap_test` chạy không cần Firebase.

Bộ lọc AD-15 giữ đúng hai thứ: `error.runtimeType.toString()` và stack (stack chỉ có tên hàm/file của mã, không có dữ liệu người dùng). Mất thông điệp làm khó debug hơn, nhưng thông điệp có thể chứa số tiền hay tên Tài khoản tiền; khi cần thêm ngữ cảnh, story sau thêm mã lỗi có cấu trúc (danh sách trắng), không mở lại chuỗi tự do.

Checklist console (Vuong): Blaze + ngân sách ngay lúc tạo; Firestore `(default)` vùng `asia-southeast1`; Storage cùng vùng; Auth bật (provider để 1.5); reCAPTCHA Enterprise site key cho web (thêm `localhost`, domain preview); App Check: đăng ký Play Integrity (cần SHA-256 của khoá ký), reCAPTCHA Enterprise, debug token.

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: không lỗi
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `flutter analyze`, `dart run tool/check_imports.dart`, `flutter test` -- expected: exit 0, 0 issue, tất cả pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên emulator Android -- expected: pass
- `flutter build appbundle --flavor dev --release --obfuscate --split-debug-info=build/symbols/dev`, `flutter build web --release --dart-define=FLAVOR=prod --source-maps` -- expected: build thành công
- `flutter run --flavor prod --dart-define=USE_EMULATOR=true` -- expected: dừng với `StateError`

**Manual checks:**
- Console Firebase `dev`: app Android/web khởi tạo, App Check thấy request hợp lệ; Crashlytics không có báo cáo khi chưa bật.
- Comment preview trên PR mở được bản web `dev`.
