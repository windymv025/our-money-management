---
title: 'Story 1.6 — Đồng ý xử lý dữ liệu và lưu bằng chứng'
type: 'feature'
created: '2026-11-29'
status: 'done'
baseline_revision: '7f0f2e6ed4762f43ab53a19e129d7c51575a7792'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/docs/firebase-environments.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Merge mà chưa deploy Rules và Command lên `dev` thì mọi người dùng `dev` kẹt ở S2.
    evidence: |-
      CD (`.github/workflows/ci.yml`, job web-preview) chỉ đưa bản web lên Cloudflare, không `firebase deploy`. Trên `dev`, Rules cũ (`consents` read: false) làm stream consent lỗi → S2; chạm "Đồng ý" gọi `recordConsent` chưa tồn tại → "Không lưu được lựa chọn của bạn". Cần Vuong chạy `firebase deploy --only firestore:rules,functions --project dev` (việc "Ask Vuong") trước hoặc ngay khi merge, rồi kiểm S2 bằng App Check debug token.
    location: >-
      firestore.rules, functions/src/commands/record_consent.ts
    severity: medium
  - summary: >-
      CI web không build `functions/`, nên automation test web ghi consent qua REST thay vì chạm nút gọi Command thật.
    evidence: |-
      Log CI e2e-web: "functions/lib/index.js does not exist". `integration_test/app_test.dart` (`_agree`) khi `recordConsent` chưa nạp trên web thì ghi ba bản ghi qua REST Emulator với quyền owner; `ConsentController.submit` và `FirestoreConsentRepository.record` trên web chỉ chạy ở máy dev. Sửa: thêm `npm ci --prefix functions` và `npm --prefix functions run build` trước `emulators:exec` trong job e2e-web (sửa `.github/`, việc tay của Vuong); khi đó nhánh dự phòng tự không chạy.
    location: >-
      .github/workflows/ci.yml (e2e-web), integration_test/app_test.dart (_agree)
    severity: medium
  - summary: >-
      Test Rules (`test/rules`) và Command (`functions/test`) không chạy trong CI lẫn gate tự động.
    evidence: |-
      Có từ 1.2b (AGENTS.md: "CI jobs for them are added by hand later"); prompt gate trong `tool/automation/run_epic.sh` chỉ chạy format/analyze/imports/flutter test và automation Android. Bỏ điều kiện `resource.data.uid == request.auth.uid` hay `core !== true` sẽ không làm check tự động nào fail. Sửa cần thêm job CI hoặc bước gate (`.github/`, `tool/automation/`), ngoài quyền của phiên tự động.
    location: >-
      .github/workflows/ci.yml, tool/automation/run_epic.sh (pre_pr_gate)
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Sau đăng nhập, người dùng vào thẳng app mà chưa đồng ý xử lý dữ liệu nhạy cảm; chưa có bằng chứng đồng ý (ai, lúc nào, phiên bản điều khoản), báo lỗi không bao giờ được bật và chưa có Analytics (CR-1, CR-2, AD-17, AD-24, UX-DR141).

**Approach:** Thêm màn S2 (`/consent`) chen giữa đăng nhập và Home; nút "Đồng ý và tiếp tục" gọi Command `recordConsent`, Command ghi ba bản ghi `consents/{uuid v7}` (core, analytics, error_reports). App đọc bản ghi của chính mình và `config/app.policy_version` để quyết định: thiếu đồng ý cốt lõi cho phiên bản hiện hành → về S2; đủ → bật/tắt báo lỗi và Analytics theo lựa chọn.

## Boundaries & Constraints

**Always:**
- Phiên bản điều khoản hiện hành = `config/app.policy_version` (số nguyên dương; thiếu doc, thiếu trường hoặc giá trị không phải số nguyên dương → `1`), cùng quy tắc ở app (`domain`) và ở Command. Link chính sách = `config/app.privacy_policy_url` (chỉ nhận `https://`); thiếu/sai hoặc mở thất bại → snackbar "Chưa mở được chính sách bảo mật. Hãy thử lại sau.", link vẫn luôn hiện.
- `recordConsent` (dùng `defineCommand`) nhận đúng `{policy_version, locale, platform, app_version, choices: {core, analytics, error_reports}}`: `policy_version` số nguyên dương, `locale` ∈ `vi|en`, `platform` ∈ `android|web`, `app_version` khớp `^[0-9A-Za-z.+-]{1,32}$`, `choices` đủ đúng ba khoá boolean và `core === true`; thừa/thiếu khoá hay sai kiểu → `invalid-argument`. `policy_version` khác bản hiện hành → `failed-precondition`, không ghi gì. Thành công: ba doc `consents/{id}` (id = UUID v7 máy chủ sinh) với `id`, `uid`, `purpose` (`core|analytics|error_reports`), `accepted`, `policy_version`, `locale`, `platform`, `app_version`, `server_time` (giờ máy chủ) và `server_updated_at` (khuôn tự thêm); trả `{consent_ids}`. Dòng `audit_log` do khuôn ghi, chỉ chứa id (không locale/app_version).
- Rules `consents`: client đã đăng nhập chỉ `get`/`list` được doc có `uid == request.auth.uid`; mọi ghi của client bị từ chối. Mỗi rule có test ở `test/rules/`. Viết/sửa `firestore.rules` qua subagent `firebase:firestore-rules-author`.
- Trạng thái đồng ý (domain thuần): với mỗi mục đích lấy bản ghi mới nhất theo `server_time` (bản ghi chưa có `server_time` bỏ qua); cốt lõi hợp lệ khi bản mới nhất `accepted == true` và `policy_version ==` bản hiện hành. Analytics/báo lỗi bật chỉ khi cốt lõi hợp lệ và bản mới nhất của mục đích đó `accepted == true` cùng phiên bản hiện hành. Hàm `requireConsent` trả `Err(ConsentRequiredFailure())` khi cốt lõi không hợp lệ — router và các use case ghi sau này dùng chung hàm này.
- Chỉ đọc Firestore (consent, `config/app`) sau khi đã đăng nhập (giữ đúng thứ tự "Máy dùng chung" của 1.5). Đăng xuất → tắt cả báo lỗi và Analytics.
- Báo lỗi và Analytics tắt khi khởi động; chỉ bật qua `ErrorReporter.setCollectionEnabled` / `AnalyticsService.setCollectionEnabled` khi trạng thái đồng ý tương ứng là bật; mọi trạng thái khác (đang đọc, lỗi, chưa đồng ý, đăng xuất) → tắt. Android: manifest `firebase_analytics_collection_enabled=false`, `google_analytics_adid_collection_enabled=false`, `google_analytics_default_allow_ad_personalization_signals=false`, gỡ quyền `com.google.android.gms.permission.AD_ID` (`tools:node="remove"`). Web không có Analytics (không có `measurementId`): adapter no-op, không bao giờ gọi `FirebaseAnalytics` trên web.
- S2: không top bar, không nút quay lại; theo ngôn ngữ giao diện (ARB `vi`/`en`, mỗi khoá có mô tả); hai công tắc không bắt buộc mặc định tắt (khi đồng ý lại thì điền sẵn lựa chọn mới nhất); nút `button-primary` duy nhất; `locale` gửi lên là ngôn ngữ đang hiển thị. Vùng chạm ≥ 48, chữ 200% ở 360 rộng không tràn (cuộn được).
- Lỗi khi lưu: mất mạng → "Cần mạng để lưu lựa chọn của bạn." + "Thử lại"; `failed-precondition` → chuỗi `failureConsentRequired` có sẵn; mã khác → "Không lưu được lựa chọn của bạn. Hãy thử lại." và báo `ErrorReporter` một lần với `reason: 'record consent failed'`, lỗi chỉ mang mã (không payload, không message). Trong lúc chờ nút tắt và có vòng chờ.
- Functions Emulator không có App Check: `defineCommand` chỉ bỏ `enforceAppCheck` khi `FUNCTIONS_EMULATOR === 'true'` **và** project bắt đầu bằng `demo-`; mọi trường hợp khác vẫn bắt buộc.

**Never:**
- Không màn Cài đặt rút lại/đổi đồng ý (Story 5.4), không trang chính sách (Story 5.5), không đăng xuất trên S2 (1.8), không chọn ngôn ngữ (1.7), không Remote Config (1.10), không S3 (Epic 2).
- Không cho client ghi `consents`/`config/app`; không lưu cờ đồng ý ở `users/{uid}` hay trên máy; không ghi sự kiện Analytics nào trong story này.
- Không sửa `.github/`, `tool/automation/`, `AGENTS.md`; không `firebase deploy`, không thao tác console; không gọi Firebase thật trong test.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Lần đầu sau đăng nhập | đã đăng nhập, không có bản ghi consent | đang đọc → splash; rồi `/consent` (S2); deep link `/reports` cũng về S2 | N/A |
| Đồng ý | chạm "Đồng ý và tiếp tục", analytics tắt, báo lỗi bật | gọi Command với `choices {core:true, analytics:false, error_reports:true}`, `policy_version` hiện hành, `locale` hiển thị, `platform`, `app_version`; bản ghi về → `/home`; báo lỗi bật, Analytics tắt | N/A |
| Đã đồng ý khi mở app | bản ghi core hợp lệ | splash → `from` an toàn hoặc `/home`, không qua S2; mở `/consent` → `/home` | N/A |
| Điều khoản tăng | `config/app.policy_version` 1 → 2 | `requireConsent` trả `ConsentRequiredFailure`; app về S2 (kể cả đang mở), công tắc điền sẵn lựa chọn cũ; đồng ý lại → `/home` | báo lỗi/Analytics tắt cho tới khi đồng ý lại |
| Đua phiên bản | gửi `policy_version` cũ | Command `failed-precondition`, không ghi | S2 hiện `failureConsentRequired`, giữ ở S2 |
| Mất mạng | Command lỗi `unavailable`/`deadline-exceeded`/mạng | "Cần mạng để lưu lựa chọn của bạn." + "Thử lại" gọi lại đúng lựa chọn | Không báo `ErrorReporter` |
| Lỗi lạ | mã khác (`internal`, `not-found`, …) | "Không lưu được lựa chọn của bạn. Hãy thử lại." | Báo một lần, chỉ mã |
| Đọc consent lỗi | stream lỗi | coi như chưa đồng ý → S2 | N/A |
| Link chính sách | URL `https://…` / thiếu / `http://` / mở lỗi | mở trình duyệt ngoài / snackbar | Không báo |
| Đăng xuất | đang ở Home hoặc S2 | `/sign-in`; báo lỗi và Analytics tắt | N/A |
| Command: dữ liệu sai | `core:false`, thiếu khoá, khoá thừa, `locale:'fr'`, `platform:'ios'`, `app_version` có khoảng trắng, `policy_version:0` hoặc `1.5` | `invalid-argument`, không ghi consent, một dòng audit `failed` | N/A |
| Command: chưa đăng nhập | không `auth` | `unauthenticated` (khuôn) | N/A |
| Rules | client đọc consent của mình / người khác / list không lọc `uid` / ghi | được / từ chối / từ chối / từ chối | N/A |

</intent-contract>

## Code Map

- `functions/src/command/define_command.ts:219` -- `onCall({ region, enforceAppCheck: true }, …)`: thay `true` bằng hàm thuần mới `appCheckEnforced(env = process.env)`. `CommandWrites.get` chỉ nhận `DocumentReference` (đọc `config/app` trước mọi ghi). Lỗi không phải `HttpsError` → `internal`.
- `functions/src/index.ts` -- hiện `export {}`; export `recordConsent` từ `src/commands/record_consent.ts` (spine dòng 538: Command ở `src/commands/`). Import dùng đuôi `.ts` như file sẵn có.
- `functions/test/define_command.test.ts` -- mẫu `functionsTest().wrap(...)`, `request(data, uid)`, `callOverHttp` (test App Check qua handler HTTP: 401, không log `command_rejected`), `auditRowsOf(uid)`. `functions/test/support/emulator.ts` đặt `GCLOUD_PROJECT=demo-ourmoney`.
- `firestore.rules:25-30` -- `consents` hiện `allow read, write: if false`. `test/rules/firestore.test.ts:124-154` -- nhóm `consents` hiện kiểm "client không đọc được cả bản của mình" → đổi theo rule mới; seed `ALICE_CONSENT`/`BOB_CONSENT` dòng 66-67.
- `lib/domain/core/failure.dart` -- `ConsentRequiredFailure` đã có; `lib/presentation/common/failure_message.dart` + ARB `failureConsentRequired`, `failureNetworkRequired`.
- `lib/domain/core/result.dart` -- `Result/Ok/Err`. `lib/domain/auth/auth_user.dart` -- mẫu kiểu domain thuần.
- `lib/app/providers.dart` -- mẫu provider ném `UnimplementedError` (`authServiceProvider`), `authStateProvider` (`Stream<AuthUser?>`), `isWebProvider`.
- `lib/app/router.dart` -- `authRedirect({auth, location})` thuần + `_safeFrom` + `routerProvider` (`ValueNotifier` + `ref.listen`, không `ref.watch`). Thêm tham số `consent`, route `/consent`; `refreshListenable` gộp hai notifier (`Listenable.merge`).
- `lib/app/bootstrap.dart:47-62` -- `ProviderScope(overrides: …)`: thêm `consentRepositoryProvider`, `analyticsServiceProvider` (tạo sau `initializeBackend`, giống `FirebaseAuthService`).
- `lib/app/app.dart` -- `OurMoneyApp`; `appLocale` (`vi`).
- `lib/services/error_reporter.dart`, `impl/consent_gated_error_reporter.dart` -- `setCollectionEnabled` đã có; `impl/platform_error_sink.dart` `createPlatformErrorSink(flavor:)` (Android Crashlytics, web Sentry/Noop).
- `lib/services/impl/firebase/firebase_backend_initializer.dart:107-113` -- Emulator đã nối Functions (`functionsRegion = 'asia-southeast1'`, cổng 5001); App Check tắt trên Emulator.
- `lib/services/impl/firebase/firebase_auth_service.dart` -- mẫu adapter: SDK lấy lười, nhận `ErrorReporter?`, báo lỗi lạ chỉ kèm mã (`SignInFailedError`), không ném.
- `lib/presentation/auth/auth_page.dart` (`AuthPage` tối đa 480, cuộn; `ButtonLabel` có vòng chờ), `auth_error_banner.dart` (mẫu banner + "Thử lại"), `sign_in_controller.dart` (mẫu notifier `@riverpod`), `lib/presentation/common/field_error.dart`.
- `lib/presentation/theme/app_theme.dart:85-86, 224-280` -- có `inputDecorationTheme`, `checkboxTheme`; chưa có `switchTheme`. DESIGN.md `toggle-switch` dòng 579-592.
- `test/support/auth_harness.dart` (`pumpAuthApp`, `appWithAuth`, nhánh locale khác dựng `MaterialApp.router`), `fake_auth_service.dart`, `fake_error_reporter.dart` (`RecordingErrorReporter.isCollectionEnabled`), `theme_harness.dart`, `design_md.dart`. Test pump app: `test/presentation/theme/app_theme_test.dart` và mọi test qua `auth_harness` (auth, shell deep link, splash, bootstrap).
- `test/app/auth_redirect_test.dart`, `test/app/bootstrap_test.dart` -- test thuần redirect và test dây bootstrap.
- `integration_test/app_test.dart` -- luồng 1.5 (ảnh 01-08), dùng `ConsentGatedErrorReporter(sink: NoopErrorSink())`, đầu dò `consents/probe`. CI web chạy file này bằng `emulators:exec` **không build Functions** (log CI: "functions/lib/index.js does not exist") — xem Design Notes.
- `android/app/src/main/AndroidManifest.xml` -- đã có `tools` namespace, meta-data Crashlytics tắt; thêm meta-data Analytics + gỡ `AD_ID`.
- `pubspec.yaml` -- chưa có `firebase_analytics`, `url_launcher`, `package_info_plus`; `http` chỉ là transitive. `tool/check_imports.dart:12` -- `firebase_*`/`cloud_*` chỉ ở `lib/data/`, `lib/services/impl/`.

## Tasks & Acceptance

**Execution:**
- `functions/src/command/define_command.ts` -- thêm và export `appCheckEnforced(env)`; dùng cho `enforceAppCheck`; cập nhật chú thích đầu file (P1 trên Blaze; App Check bỏ chỉ trên Emulator `demo-*`).
- `functions/src/commands/record_consent.ts` -- `parseConsentRequest` (theo Boundaries), `currentPolicyVersion(data)`, Command `recordConsent`: đọc `config/app` qua `writes.get`, so phiên bản, `writes.create` ba doc. Hằng `CONSENTS_COLLECTION`, `CONSENT_PURPOSES`, `DEFAULT_POLICY_VERSION = 1`.
- `functions/src/index.ts` -- export `recordConsent`, sửa chú thích.
- `functions/test/record_consent.test.ts` -- trên Firestore Emulator qua `wrap`: thành công (ba doc đủ trường, `server_time`/`server_updated_at` là Timestamp, id là UUID v7, trả `consent_ids`, audit `succeeded` có ba `target_ids` và không chứa `locale`/`app_version`); mỗi dòng "dữ liệu sai" của ma trận → `invalid-argument` không ghi consent; `config/app.policy_version = 2` → gửi 1 bị `failed-precondition`, gửi 2 thành công; `policy_version` trong config không hợp lệ (`'2'`, `0`) → coi là 1; chưa đăng nhập → `unauthenticated`.
- `functions/test/define_command.test.ts` -- test `appCheckEnforced`: `{}` → true; `FUNCTIONS_EMULATOR=true` + `demo-ourmoney` → false; `FUNCTIONS_EMULATOR=true` + `ourmoney-dev` → true; và một Command định nghĩa với env Emulator gọi qua `callOverHttp` không App Check → tới khuôn (có log `command_rejected`), khôi phục env sau test. Test App Check cũ phải vẫn pass.
- `firestore.rules` -- rule đọc `consents` của chính mình (qua `firebase:firestore-rules-author`), giữ cấm ghi; cập nhật chú thích.
- `test/rules/firestore.test.ts` -- nhóm `consents`: `get` bản của mình được, của người khác bị từ chối, `list` lọc `uid ==` mình được, lọc người khác hoặc không lọc bị từ chối, chưa đăng nhập bị từ chối, mọi ghi bị từ chối, Admin SDK ghi được.
- `lib/domain/consent/consent.dart` -- `enum ConsentPurpose {core, analytics, errorReports}` (+ tên wire), `ConsentRecord`, `ConsentChoices` (`analytics`, `errorReports`), `PolicyInfo` (`version`, `privacyPolicyUrl?`), `policyVersionFrom(Object?)`, `privacyPolicyUrlFrom(Object?)` (chỉ `https`), `ConsentState` (`policy`, `coreAccepted`, `analyticsEnabled`, `errorReportsEnabled`, `previousChoices`), `consentStateOf(records, policy)`, `requireConsent(ConsentState?) → Result<void, Failure>`. Dart thuần.
- `lib/domain/consent/consent_repository.dart` -- port: `Stream<ConsentState> watch(String uid)` và `Future<Result<void, Failure>> record({required ConsentChoices choices, required int policyVersion, required String locale})`.
- `lib/data/firestore/firestore_consent_repository.dart` -- adapter: gộp snapshot `consents where uid ==` và `config/app` thành `ConsentState` (phát sau khi cả hai đã có snapshot; lỗi đi tiếp dưới dạng lỗi stream); `record` gọi `httpsCallable('recordConsent')` ở `functionsRegion`, `platform` từ `isWeb`, `app_version` từ `package_info_plus` (`version+buildNumber`, lỗi → `unknown`), ánh xạ mã: mạng → `NetworkRequiredFailure`, `failed-precondition` → `ConsentRequiredFailure`, còn lại → `SyncRejectedFailure` + báo `ErrorReporter` (`RecordConsentFailedError(code)`, `toString` chỉ mã). Không ném.
- `lib/services/analytics_service.dart` -- port `AnalyticsService { Future<void> setCollectionEnabled({required bool enabled}); }` (không ném).
- `lib/services/impl/firebase/firebase_analytics_service.dart` -- Android: `FirebaseAnalytics.instance.setAnalyticsCollectionEnabled` (lấy lười, nuốt lỗi); `NoopAnalyticsService` cho web.
- `android/app/src/main/AndroidManifest.xml` -- meta-data Analytics/ADID và gỡ `AD_ID` theo Boundaries, kèm chú thích.
- `pubspec.yaml` (+ `pubspec.lock`) -- thêm `firebase_analytics` (spine ghim 13.1.0; nếu không resolve với `firebase_core` 5.2.0 thì dùng bản tương thích gần nhất), `url_launcher`, `package_info_plus`; `http` vào `dev_dependencies` (chỉ cho automation test). Ghim phiên bản chính xác như các gói khác.
- `lib/app/providers.dart` (+ `.g.dart`) -- `consentRepositoryProvider`, `analyticsServiceProvider` (ném khi chưa override), `consentStateProvider` (keepAlive, `Stream<ConsentState?>`: chưa đăng nhập → `null`, chỉ subscribe khi có `uid`), `consentCollectionProvider` (keepAlive, `ref.listen` `consentStateProvider` với `fireImmediately` và gọi hai `setCollectionEnabled` theo Boundaries), `linkOpenerProvider` (mặc định `launchUrl(uri, mode: LaunchMode.externalApplication)`).
- `lib/app/router.dart` -- `AppRoutes.consent = '/consent'`; `authRedirect({auth, consent, location})`: đã đăng nhập + consent đang đọc (hoặc `null`) → splash giữ `from`; `requireConsent` lỗi → `/consent`; hợp lệ → rời splash/sign-in/consent như cũ; chưa đăng nhập ở `/consent` → `/sign-in`; vẫn idempotent; `_safeFrom` loại thêm `/consent`.
- `lib/app/app.dart` -- `OurMoneyApp` `ref.watch(consentCollectionProvider)`.
- `lib/app/bootstrap.dart` -- override `consentRepositoryProvider` (`FirestoreConsentRepository(reporter: errorReporter)`), `analyticsServiceProvider` (`kIsWeb ? NoopAnalyticsService() : FirebaseAnalyticsService()`); tham số tuỳ chọn `consent:`/`analytics:` cho test như `auth:`.
- `lib/presentation/consent/consent_controller.dart` -- notifier `@riverpod`: lựa chọn công tắc (khởi tạo từ `previousChoices`), `busy`, `Failure?`, `submit(locale)`, `retry`.
- `lib/presentation/consent/consent_screen.dart` -- S2 trong `AuthPage` (không title): tiêu đề, dữ liệu nhạy cảm, mục đích, nơi lưu, link chính sách (`button-text` có icon mở ngoài), nhóm "Không bắt buộc" với hai `SwitchListTile`, câu cốt lõi bắt buộc, câu bản tiếng Việt có giá trị, banner lỗi, nút "Đồng ý và tiếp tục".
- `lib/presentation/theme/app_theme.dart` -- `switchTheme` từ token `toggle-switch` (track/thumb on/off, viền 2px, icon check), không mã màu mới.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi S2 (bảng ở Design Notes), có `@mô tả`.
- `docs/firebase-environments.md` -- mục "Consent (Story 1.6)": `recordConsent`, trường `consents`, quyền đọc của chủ bản ghi, `config/app.policy_version`/`privacy_policy_url` (mặc định, cách tăng phiên bản = thao tác console của Vuong), App Check trên Emulator, Analytics (Android, mặc định tắt, không ADID; web không có), Android automation cần `npm ci --prefix functions && npm --prefix functions run build` trước khi bật Emulator, CI web chưa build Functions nên test dùng nhánh dự phòng, Functions + Rules phải deploy lên `dev` (Vuong); sửa mục Security rules và lệnh Emulator (`--only` thêm `functions`).
- `test/support/fake_consent_repository.dart`, `fake_analytics_service.dart` -- fake lập trình được (stream điều khiển, kết quả `record`, ghi lại các lần gọi); `auth_harness.dart` override mặc định "đã đồng ý" và cho truyền fake; `app_theme_test.dart` cùng override.
- `test/domain/consent/consent_test.dart` -- `consentStateOf`, `requireConsent`, `policyVersionFrom`, `privacyPolicyUrlFrom` cho mọi dòng ma trận liên quan (mới nhất theo `server_time`, thiếu `server_time`, rút lại, phiên bản cũ).
- `test/data/firestore/firestore_consent_repository_test.dart` -- hàm thuần ánh xạ mã lỗi và dựng payload (`choices` wire, `platform`, `app_version`), báo lỗi chỉ mã; không gọi Firebase.
- `test/app/auth_redirect_test.dart` -- thêm các dòng consent (đang đọc, lỗi, chưa đồng ý, phiên bản cũ, hợp lệ, `/consent` khi đã đồng ý, `from=/consent`).
- `test/presentation/consent/*_test.dart` -- widget qua `pumpAuthApp`: vi và en (en có câu bản tiếng Việt có giá trị), payload gửi đi đúng công tắc và `locale`, ba loại lỗi + "Thử lại", busy, đồng ý lại điền sẵn, policy bump khi đang ở Home → S2, link (mở URL / snackbar khi thiếu, `http`, mở lỗi), `consentCollectionProvider` bật/tắt `RecordingErrorReporter` và fake analytics (gồm đăng xuất), 200% ở 360×800 không tràn, `androidTapTargetGuideline`/`labeledTapTargetGuideline`, golden S2 compact 360×800 sáng (windows + linux), so `switchTheme` với DESIGN.md.
- `test/app/bootstrap_test.dart` -- đường mặc định có `FirestoreConsentRepository` và analytics đúng nền tảng.
- `test/android/manifest_test.dart` -- đọc manifest: ba meta-data Analytics tắt, `AD_ID` bị gỡ, Crashlytics vẫn tắt.
- `integration_test/app_test.dart` -- error reporter dùng `createPlatformErrorSink(flavor:)`; sau tạo tài khoản thấy S2 (ảnh `02-consent`), công tắc tắt, bật "Gửi báo lỗi", đồng ý → Home (`03-home`); Android: `isCrashlyticsCollectionEnabled == true`; đọc lại consent của mình thấy ba bản đúng mục đích; client ghi `consents` bị `permission-denied`; đăng xuất/sai mật khẩu/quên mật khẩu như cũ; đăng nhập lại vào thẳng Home; tăng `config/app.policy_version` (REST Firestore Emulator, `Authorization: Bearer owner`) → S2 (`reconsent`) với "Gửi báo lỗi" đã bật sẵn → đồng ý → Home; xoá `config/app` ở `addTearDown`; rồi đi qua khung như cũ (đánh số ảnh tiếp). Nhánh dự phòng: dò Functions (`recordConsent` trả `not-found` = chưa nạp) — web chưa nạp thì ghi ba consent qua REST thay cho chạm nút và in thông báo; Android chưa nạp thì `fail` với lệnh build Functions.

**Acceptance Criteria:**
- Given đăng nhập lần đầu trên Android hoặc web, when định tuyến, then thấy S2 nêu dữ liệu nhạy cảm (lịch sử giao dịch, thông tin tài khoản), mục đích, nơi lưu ngoài Việt Nam và link chính sách; không đường dẫn nào trong app mở được trước khi đồng ý.
- Given automation test trên emulator Android với Firebase Emulator (Functions đã build), when chạy, then luồng đồng ý lần đầu, đăng nhập lại không qua S2 và đồng ý lại sau khi tăng phiên bản đều pass qua Command thật, có ảnh chụp; Crashlytics bật sau khi đồng ý báo lỗi.
- Given `npm --prefix functions test` và `npm --prefix test/rules test` trên Emulator, when chạy, then mọi test Command và Rules pass, gồm việc client không ghi được `consents`.
- Given chưa đồng ý hoặc đã đăng xuất, when kiểm bằng fake, then `ErrorReporter` và `AnalyticsService` ở trạng thái tắt; báo cáo lỗi của Command chỉ chứa mã.

## Spec Change Log

## Review Triage Log

### 2026-11-29 — Review pass
- verdicts: 33 findings — high 0, medium 12, low 20, false 1, maybe-false 0
- findings:
  - `[medium]` `[patch]` (blind) "Thử lại" gửi lại lựa chọn cũ: `_retry` giữ closure với `choices`/`policyVersion` lần đầu, công tắc vẫn bật sau lỗi mạng — retry dựng lại lời gọi từ lựa chọn và phiên bản hiện tại; thêm test đổi công tắc rồi "Thử lại".
  - `[low]` `[patch]` (blind) Nút bật lại sau khi lưu thành công, trước khi router rời S2 (bản ghi về qua listener), chạm lần hai ghi thêm ba bản — giữ `busy` sau khi lưu thành công.
  - `[low]` `[reject]` (blind) `recordConsent` không idempotent, id do máy chủ sinh — bản ghi trùng chỉ là thêm bằng chứng cùng nội dung, vô hại; sửa cần id phía client và tham số mới. `audit_log` cũng dùng UUID v7 máy chủ sinh từ 1.2b.
  - `[medium]` `[patch]` (blind) Đọc consent lỗi đưa về S2 mà không tự hồi phục — listener Firestore dừng hẳn sau lỗi; đã vá phần hồi phục (cùng gốc với dòng edge về listener và `invalidate` bên dưới). Phần "trạng thái không tải được" riêng bị bỏ: lỗi listener hiếm (chủ yếu Rules chưa deploy), người dùng vẫn thấy công tắc trước khi đồng ý.
  - `[low]` `[reject]` (blind) S2 không có từ chối/đăng xuất — đăng xuất là Story 1.8; người dùng không đồng ý thì đóng app; sửa cần thêm hành động và `signOut` mới cho `AuthService`.
  - `[low]` `[patch]` (blind) `policy_version` kiểu chuỗi (mặc định của console) bị coi là 1 mà không báo — docs ghi rõ trường phải là number.
  - `[low]` `[patch]` (blind) "Tắt ở mỗi lần khởi động" không đúng trên Android vì SDK Analytics lưu cờ bật qua các lần mở — initializer tắt Analytics ở mỗi lần khởi động như Crashlytics, sửa chú thích.
  - `[low]` `[reject]` (blind) Snapshot rỗng từ cache bị coi là chưa đồng ý — đăng nhập luôn cần mạng; chỉ xảy ra khi mở lại offline mà cache trống (web bộ nhớ), và tự về Home khi có mạng; bỏ snapshot cache rỗng sẽ làm web offline kẹt ở splash.
  - `[medium]` `[defer]` (blind) Nhánh dự phòng REST của CI web bỏ qua `submit`/`record` — đúng; cách sửa là build `functions/` trong `.github/workflows/ci.yml` (việc tay của Vuong), đã ghi `deferred`.
  - `[low]` `[reject]` (blind) Logic đọc của adapter ít test; `emitsError(anyOf(...))` lỏng — test vẫn kiểm đúng điều tên test nói (lỗi đi ra dạng stream error, không ném); việc gộp hai listener được automation test Android phủ (đồng ý lần đầu, tăng phiên bản khi đang mở).
  - `[low]` `[reject]` (blind) Khoá API giả `AIza…` khớp mẫu khoá Google, có thể bị secret scanning bắt — repo đã có khoá thật cùng mẫu (`firebase_options_*.dart`, `google-services.json`) và đã push bình thường; khoá giả không thuộc project nào.
  - `[low]` `[reject]` (blind) Ghi đồng ý khi link chính sách chưa mở được — AC của story nói rõ trang chính sách tối thiểu đăng ở Epic 5 (D-2); link đọc từ cấu hình và mở được ngay khi `privacy_policy_url` được đặt.
  - `[low]` `[reject]` (blind) Lời gọi Command không đặt timeout phía client (mặc định của SDK) — không phải lỗi; vòng chờ dài trên mạng yếu vẫn kết thúc bằng thông báo.
  - `[low]` `[patch]` (blind) Link chính sách được đọc như nút — bọc `Semantics(link: true)`.
  - `[medium]` `[patch]` (edge) Retry dùng closure cũ — cùng gốc với dòng blind đầu tiên.
  - `[medium]` `[patch]` (edge) Stream consent lỗi khi `policy_version` > 1: gửi bản 1, nhận `failed-precondition`, kẹt ở S2 — `invalidate` stream lỗi sau mọi kết quả lưu, không chỉ khi thành công (cùng nhóm hồi phục sau lỗi đọc).
  - `[low]` `[patch]` (edge) Nút bật lại trước khi rời S2 — cùng gốc với dòng blind về `busy`.
  - `[medium]` `[patch]` (edge) Một listener lỗi, listener kia vẫn phát, trạng thái cũ thay lỗi và bản ghi mới không bao giờ thấy — sau `fail` không phát dữ liệu nữa (cùng nhóm hồi phục sau lỗi đọc).
  - `[low]` `[reject]` (edge) Snapshot đầu từ cache rỗng → S2 — cùng nội dung với dòng blind về cache.
  - `[low]` `[patch]` (edge) Cờ Analytics lưu qua các lần mở — cùng gốc với dòng blind về Analytics.
  - `[low]` `[reject]` (edge) Deep link bị bỏ khi bị đưa về S2, đồng ý xong vào Home — đúng ma trận ("bản ghi về → `/home`"), giống 1.5 (đăng nhập xong vào `/home`); sửa cần thêm tham số `from` cho `/consent`.
  - `[medium]` `[defer]` (verification-gap) Test Rules và Command không chạy trong CI lẫn gate tự động — có từ 1.2b (AGENTS.md: "CI jobs for them are added by hand later"); sửa đụng `.github/` hoặc `tool/automation/` (ngoài quyền của phiên); đã chạy tay trên Emulator (51 + 46 pass), đã ghi `deferred`.
  - `[medium]` `[patch]` (verification-gap) Hồi phục sau lỗi đọc consent (`invalidate`) không có test — thêm test "stream lỗi rồi đồng ý → Home".
  - `[low]` `[patch]` (verification-gap) Xử lý lỗi của `record()` chỉ được test qua hàm thuần — thêm test `record()` với fake `HttpsCallable` cho `unavailable`, `failed-precondition`, `internal`.
  - `[medium]` `[defer]` (verification-gap) Bản web tự động không bao giờ chạm "Đồng ý và tiếp tục" — cùng gốc với dòng blind về nhánh dự phòng REST.
  - `[medium]` `[patch]` (verification-gap) Web mất mạng: SDK JS biến `fetch` lỗi thành `internal`/`internal` (`@firebase/functions` dòng 565-571, `codeForHTTPStatus` case 0), nên hiện "Không lưu được" không có "Thử lại" và bị báo — trên web, `internal` kèm message `internal` → `NetworkRequiredFailure`, không báo; lỗi `internal` của máy chủ mình (message `Internal error.`) giữ nguyên.
  - `[low]` `[reject]` (verification-gap) `emitsError(anyOf(...))` không kiểm gì — trùng dòng blind về test adapter.
  - `[medium]` `[defer]` (intent) Merge khi chưa deploy: CD chỉ đưa web lên `dev`, Rules cũ chặn đọc `consents` và `recordConsent` chưa có, nên mọi người dùng `dev` kẹt ở S2 — cần `firebase deploy` Rules + Functions lên `dev` (việc "Ask Vuong"); không sửa được bằng code, run dừng `blocked` nêu bước này.
  - `[medium]` `[defer]` (intent) CI web không chạm nút đồng ý — cùng gốc với dòng blind về nhánh dự phòng REST.
  - `[low]` `[reject]` (intent) Link chính sách luôn báo chưa mở được vì `privacy_policy_url` chưa đặt — trùng dòng blind về link; AC đặt trang ở Epic 5.
  - `[low]` `[reject]` (intent) Trạng thái Analytics lúc chạy chỉ kiểm qua manifest và fake — SDK không có getter trạng thái; việc bật/tắt theo đồng ý đã có test với fake, manifest có test riêng.
  - `[false]` `[reject]` (intent) "Use case ghi trả Failure cần đồng ý lại" chỉ kiểm ở router — Epic 1 chưa có use case ghi nào; `requireConsent` là cổng dùng chung (đã unit test) và router dùng chính nó; AC "app đưa về S2" được kiểm ở widget và automation test.
  - `[low]` `[reject]` (intent) Ngoại lệ App Check trên Emulator đổi khuôn dùng chung ngoài lời story — là quyết định của spec (Design Notes), điều kiện kép không thể đúng trên project thật, có test thuần và test qua HTTP.

### 2026-11-29 — Review pass
- verdicts: 38 findings — high 0, medium 8, low 23, false 7, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) S2 không có từ chối/đăng xuất — carried: đăng xuất là Story 1.8; người dùng không đồng ý thì đóng app.
  - `[medium]` `[patch]` (blind) Một lần đọc consent lỗi chỉ gỡ được bằng cách đồng ý lại, lỗi đọc không được báo — carried: phần hồi phục (`invalidate` sau mọi kết quả lưu) đã vá ở lượt trước, trạng thái "không tải được" riêng đã bỏ; không vá lại.
  - `[low]` `[patch]` (blind) Sau khi một listener lỗi, listener kia vẫn mở tới khi `invalidate`/đăng xuất — `fail()` giờ huỷ mọi subscription trước khi phát lỗi (`firestore_consent_repository.dart`).
  - `[low]` `[reject]` (blind) `watch` không xét `metadata.fromCache`, snapshot cache rỗng → S2 — carried: hiếm, tự về Home khi có mạng; bỏ snapshot cache rỗng làm web offline kẹt ở splash.
  - `[false]` `[reject]` (blind) Bằng chứng không cho biết người dùng đã thấy văn bản nào — mỗi bản ghi có `app_version` + `locale`; chuỗi S2 nằm trong ARB của đúng bản phát hành đó, nên văn bản hiển thị dựng lại được.
  - `[low]` `[patch]` (blind) `policy_version` sai kiểu (chuỗi) lặng lẽ thành 1 — carried: docs đã ghi trường phải là number ở lượt trước; không vá lại.
  - `[false]` `[reject]` (blind) Nhánh rút lại đồng ý trong domain là code chết — intent giao rút lại cho Story 5.4 và yêu cầu `consentStateOf` lấy bản mới nhất theo mục đích; `requireConsent` là cổng dùng chung cho các story sau, không phải code chết.
  - `[low]` `[reject]` (blind) Đầu dò `_recordConsentIsLoaded` coi mọi mã khác `invalid-argument` là "chưa nạp" — Android (bắt buộc trước PR) vẫn fail to; web vốn đã đi nhánh REST ở CI (đã defer); phân biệt mã cần nhánh mới mà không kiểm được Emulator CI trả mã gì khi thiếu `functions/lib`.
  - `[medium]` `[defer]` (blind) CI web không chạy lưu consent thật — carried: cần build `functions/` trong `.github/workflows/ci.yml` (việc tay của Vuong), đã có trong `deferred`.
  - `[low]` `[patch]` (blind) Docs vẫn ghi "Still to do by Vuong: deploy … to `dev`" trong khi spec ghi đã deploy — sửa `docs/firebase-environments.md`: đã deploy lên `dev` ngày 2026-11-29, còn lại kiểm S2 bằng App Check debug token.
  - `[low]` `[reject]` (blind) Đồng ý được dù chưa đọc được chính sách bảo mật — carried: AC đặt trang chính sách ở Epic 5 (D-2).
  - `[medium]` `[patch]` (blind) Adapter Analytics không có test; `setAnalyticsCollectionEnabled(false)` lúc khởi động không bọc — phần test: thêm `test/services/firebase/firebase_analytics_service_test.dart` (chuyển đúng giá trị, nuốt lỗi SDK, Noop). Phần khởi động: false — cùng mẫu với lệnh Crashlytics ngay trên (từ 1.5), lỗi SDK không được chứng minh xảy ra, và thất bại to an toàn hơn để thu thập bật ngầm.
  - `[low]` `[patch]` (blind) Test Command `failed-precondition` không kiểm dòng audit; test chưa đăng nhập không kiểm gì — thêm kiểm một dòng audit `failed`, `failure_code: failed-precondition`, `target_ids: []`. Ca chưa đăng nhập không có `uid` để lọc, khuôn từ chối trước mọi ghi (test khuôn 1.2b).
  - `[low]` `[patch]` (blind) `_deleteAppConfig` bỏ qua lỗi — kiểm `statusCode == 200` kèm body (`integration_test/app_test.dart`).
  - `[low]` `[reject]` (blind) `isWebOfflineError` dựa vào đúng chữ của SDK — các gói được ghim chính xác trong `pubspec.yaml`/lock, nâng cấp đi qua review; thêm nhận dạng khác cần nhánh mới.
  - `[low]` `[reject]` (edge) Lưu thành công nhưng stream không bao giờ thấy core hợp lệ (tăng phiên bản đúng lúc, đọc lỗi lại) → S2 với nút tắt mãi — cửa sổ đua vài giây với thao tác console hiếm; khởi động lại app là hết; sửa cần lắng nghe trạng thái và nhánh mới.
  - `[medium]` `[patch]` (edge) Một listener lỗi một lần → người đã đồng ý bị giữ ở S2 — carried: cùng dòng hồi phục sau lỗi đọc của lượt trước; không vá lại.
  - `[low]` `[reject]` (edge) S2 do đọc lỗi không có giá trị trước → công tắc tắt, đồng ý ghi đè lựa chọn "có" cũ — người dùng thấy công tắc tắt và tự chọn trước khi chạm, bản ghi đúng với điều họ đồng ý; chỉ xảy ra khi đọc lỗi; chờ dữ liệu cần trạng thái mới.
  - `[false]` `[reject]` (edge) `policy_version` NaN/Infinity/1.5 trong bản ghi làm `toInt()` ném — client không ghi được `consents` (Rules, có test), Command chỉ ghi số nguyên dương đã kiểm (`parseConsentRequest`, có test `1.5`), nên dữ liệu đó không thể có.
  - `[false]` `[reject]` (edge) `setAnalyticsCollectionEnabled(false)` lúc khởi động ném làm app không mở được — cùng dòng blind về adapter: lỗi không được chứng minh xảy ra, cùng mẫu Crashlytics sẵn có.
  - `[low]` `[patch]` (edge) `_deleteAppConfig` không kiểm kết quả — cùng gốc với dòng blind, đã vá.
  - `[low]` `[reject]` (verification-gap) Không test nào kiểm gộp hai listener/huỷ/lỗi của `watch` — carried: dòng "logic đọc của adapter ít test" lượt trước; automation Android phủ đồng ý lần đầu và tăng phiên bản khi đang mở.
  - `[medium]` `[patch]` (verification-gap) Không gì kiểm `FirebaseAnalyticsService` chuyển giá trị tới SDK — cùng gốc với dòng blind về test adapter; đã thêm test với `FirebaseAnalytics` giả.
  - `[low]` `[reject]` (verification-gap) Thứ tự và xử lý lỗi của chuỗi bật/tắt trong `consentCollection` chưa có test — code đúng khi đọc (chuỗi tuần tự, mỗi bước bắt lỗi); test chỉ chặn hồi quy tương lai và cần fake dùng `Completer`.
  - `[medium]` `[defer]` (verification-gap) Automation web CI không chạy Command hay nút đồng ý — carried, đã có trong `deferred`.
  - `[medium]` `[defer]` (verification-gap) Test Command và Rules không chạy trong CI lẫn gate — carried, đã có trong `deferred`; sửa đụng `.github/`/`tool/automation/` (ngoài quyền phiên).
  - `[low]` `[patch]` (verification-gap) `functions/package.json` `description` vẫn nói "chỉ trên Emulator khi P1 dùng Spark" — sửa thành "Tested on the Firebase Emulator; deployed to dev and prod on the Blaze plan." (story này lần đầu deploy Command lên `dev`).
  - `[low]` `[reject]` (verification-gap) `manifest_test` chỉ so chữ trong manifest — carried: SDK không có getter trạng thái Analytics; manifest và fake đã kiểm.
  - `[false]` `[reject]` (intent) Báo lỗi `record consent failed` trên S2 không bao giờ rời máy vì `ConsentGatedErrorReporter` chặn khi chưa đồng ý — đó chính là ràng buộc của intent ("mọi trạng thái khác (… chưa đồng ý …) → tắt", AD-17); gửi đi sẽ vi phạm đồng ý.
  - `[false]` `[reject]` (intent) "Thử lại" gửi công tắc hiện tại thay vì payload đã lỗi — sau lỗi công tắc vẫn bật để sửa; gửi đúng điều người dùng đang thấy là "đúng lựa chọn"; lượt trước đã chọn cách này có chủ đích và có test.
  - `[low]` `[patch]` (intent) `failed-precondition` có ghi dòng audit `failed` — khuôn `defineCommand` luôn ghi một dòng audit (AGENTS.md), "không ghi gì" nghĩa là không ghi consent; cùng gốc với dòng blind về test audit, đã thêm kiểm.
  - `[low]` `[reject]` (intent) Trên web, lỗi 500 không phải JSON cũng thành `internal`/`internal` → "Cần mạng" và không báo — hiếm (lỗi hạ tầng; lỗi của Command luôn là JSON `Internal error.`); phân biệt cần nhánh mới.
  - `[low]` `[reject]` (intent) `firebase_analytics_web` có thể nạp script Analytics trên web — dù nạp, không có `measurementId` và không gọi `getAnalytics`, nên không thu gì; chặn script cần cấu hình thêm.
  - `[false]` `[reject]` (intent) Cache offline của Firestore là "cờ đồng ý trên máy" — app không ghi cờ nào; cache bản ghi máy chủ là thiết kế offline-first (Design Notes "Đọc consent của chính mình").
  - `[low]` `[reject]` (intent) Đọc lỗi rồi lưu lỗi → `invalidate` đưa về splash, S2 dựng lại mất banner lỗi — cần hai lỗi liên tiếp hiếm; người dùng chạm lại sẽ thấy lỗi; giữ lỗi qua lần dựng lại cần trạng thái mới.
  - `[low]` `[reject]` (intent) Trạng thái Analytics thật trên Android chỉ kiểm bằng fake — carried, SDK không có getter.
  - `[medium]` `[defer]` (intent) Web: "Đồng ý" đi REST thay vì Command — carried, đã có trong `deferred`.
  - `[low]` `[patch]` (intent) Docs ghi deploy `dev` là việc còn lại, trái với commit `1aba775` — cùng gốc với dòng blind về docs, đã sửa.

## Design Notes

- **`policy_version` ở `config/app` (R29 còn mở):** spine chỉ nói "trên máy chủ"; `config/app` là doc chỉ máy chủ ghi, client đã đăng nhập đọc được, Command đọc được trong transaction — nên một nguồn duy nhất cho cả hai phía. Remote Config (1.10) không cho Command kiểm. Mặc định 1 để `dev`/`prod` chạy được khi chưa ai tạo doc.
- **Đọc consent của chính mình:** 1.2b để quyền đọc cho 1.6. Đọc trực tiếp (có cache offline) đơn giản hơn lưu cờ phụ ở `users/{uid}` (giá trị suy ra, client sửa được). Bằng chứng vẫn chỉ máy chủ ghi.
- **Core = chạm nút chính:** DESIGN chỉ dùng `checkbox` cho chọn nhiều; hành động khẳng định là chạm "Đồng ý và tiếp tục", câu ngay trên nút nói rõ điều đó. Tuỳ chọn mặc định tắt (im lặng không phải đồng ý).
- **App Check trên Emulator:** project `demo-*` không đổi được token App Check, nên lời gọi từ app luôn thiếu token; điều kiện kép (`FUNCTIONS_EMULATOR` + `demo-`) không thể đúng trên project thật. Việc chặn khi thiếu token đã có test qua handler HTTP (1.2b); nhận debug token chỉ kiểm được trên `dev` (thủ công).
- **CI web không có Functions:** `e2e-web` không `npm ci`/build `functions/` và story không được sửa `.github/`. Bản Android (bắt buộc trước PR) chạy Command thật; bản web CI ghi consent qua REST Emulator (quyền owner, giống máy chủ) để vẫn kiểm UI S2 và chuyển trang. Thêm hai bước build vào CI là việc tay của Vuong; khi có thì nhánh dự phòng không còn chạy.
- **Chuỗi S2 (vi / en):**
  - `consentTitle`: "Đồng ý xử lý dữ liệu cá nhân" / "Consent to processing your personal data"
  - `consentSensitiveData`: "OurMoney xử lý dữ liệu cá nhân nhạy cảm của bạn: lịch sử giao dịch (số tiền, ngày, ghi chú, Danh mục) và thông tin tài khoản (Tài khoản tiền, số dư, email đăng nhập)." / "OurMoney processes your sensitive personal data: your transaction history (amounts, dates, notes, categories) and your account information (money accounts, balances, sign-in email)."
  - `consentPurposeHeading` "Dùng vào việc gì" / "What it is used for"; `consentPurposeBody`: "Để ghi chép, đồng bộ và hiển thị sổ tiền của Hộ cho bạn và những Thành viên bạn cho phép, trên mọi thiết bị bạn đăng nhập." / "To record, sync and show your household's money book to you and the members you allow, on every device you sign in on."
  - `consentStorageHeading` "Lưu ở đâu" / "Where it is stored"; `consentStorageBody`: "Dữ liệu được lưu trên Google Firebase tại Singapore, tức là được chuyển ra ngoài Việt Nam. Số liệu sử dụng và báo lỗi, nếu bạn bật, cũng được lưu ngoài Việt Nam." / "Your data is stored on Google Firebase in Singapore, which means it is transferred outside Vietnam. Usage statistics and error reports, if you turn them on, are also stored outside Vietnam."
  - `consentPolicyLink` "Đọc chính sách bảo mật" / "Read the privacy policy"; `consentPolicyUnavailable` "Chưa mở được chính sách bảo mật. Hãy thử lại sau." / "The privacy policy could not be opened. Please try again later."
  - `consentOptionalHeading` "Không bắt buộc" / "Optional"; `consentAnalyticsTitle` "Gửi số liệu sử dụng ẩn danh" / "Send anonymous usage statistics"; `consentAnalyticsBody` "Giúp chúng tôi biết tính năng nào được dùng. Không kèm số tiền, ghi chú hay tên Tài khoản tiền, Danh mục, Quỹ." / "Helps us see which features are used. Never includes amounts, notes, or names of money accounts, categories or funds."; `consentErrorReportsTitle` "Gửi báo lỗi" / "Send error reports"; `consentErrorReportsBody` "Khi app gặp lỗi, gửi loại lỗi và vị trí trong code để chúng tôi sửa. Không kèm dữ liệu tài chính của bạn." / "When the app hits an error, sends the error type and where it happened in the code so we can fix it. Never includes your financial data."
  - `consentCoreNote`: "Chạm “Đồng ý và tiếp tục” là bạn đồng ý cho OurMoney xử lý dữ liệu nêu trên để cung cấp dịch vụ. Việc này bắt buộc để dùng OurMoney." / "By tapping “Agree and continue” you consent to OurMoney processing the data above to provide the service. This is required to use OurMoney."
  - `consentVietnamesePrevails`: "Nếu bản tiếng Việt và bản tiếng Anh khác nhau, bản tiếng Việt có giá trị." / "If the Vietnamese and English versions differ, the Vietnamese version prevails."
  - `consentAgree` "Đồng ý và tiếp tục" / "Agree and continue"; `consentNetworkRequired` "Cần mạng để lưu lựa chọn của bạn." / "You need a connection to save your choices."; `consentSaveFailed` "Không lưu được lựa chọn của bạn. Hãy thử lại." / "Your choices could not be saved. Please try again."; "Thử lại" dùng lại khoá có sẵn của 1.5.

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: exit 0
- `flutter analyze` -- expected: không lỗi, không cảnh báo
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test` -- expected: tất cả pass, gồm golden (Linux golden trong WSL như 1.5 nếu có)
- `npm ci --prefix functions && npm --prefix functions run lint && npm --prefix functions run build` -- expected: thành công (`functions/lib/index.js` export `recordConsent`)
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên emulator Android -- expected: pass, đi nhánh Command thật
- Bản web như CI (chromedriver + `flutter drive` 390×844, trong `emulators:exec`), một lần với Functions đã build và một lần thiếu (`functions/lib` đổi tên tạm) -- expected: cả hai pass

**Manual checks (if no CLI):**
- Trên `dev` sau khi Vuong deploy Functions + Rules: S2 hiện sau đăng nhập lần đầu, đồng ý được (App Check debug token), bản ghi xuất hiện ở `consents`.

## Auto Run Result

Status: done
Đã xử lý (2026-11-29, Vuong đồng ý): đã deploy Firestore Rules và Command `recordConsent` lên `dev` (`npx firebase-tools@15.37.0 deploy --only firestore:rules,functions --project dev`) (Rules released, `recordConsent` tạo ở asia-southeast1, cleanup policy ảnh container 1 ngày). Lý do cần deploy trước merge: CD đưa bản web mới lên `dev` và mọi người dùng `dev` kẹt ở S2 (Rules cũ chặn đọc `consents`, Command chưa tồn tại).

**Tóm tắt:** Thêm màn S2 "Đồng ý xử lý dữ liệu cá nhân" (`/consent`) giữa đăng nhập và Home (CR-1, CR-2, AD-17, AD-24). Nút "Đồng ý và tiếp tục" gọi Command `recordConsent`, Command ghi ba bản ghi `consents/{uuid v7}` (core, analytics, error_reports) với `uid`, `accepted`, `policy_version`, `locale`, `platform`, `app_version`, giờ máy chủ. App đọc bản ghi của chính mình và `config/app.policy_version` (mặc định 1): thiếu đồng ý cốt lõi cho phiên bản hiện hành → S2 (kể cả khi đang mở app); đủ → bật báo lỗi/Analytics theo lựa chọn, đăng xuất hay chưa đồng ý → tắt. Analytics chỉ trên Android, tắt ở mỗi lần khởi động, không thu Advertising ID.

**File thay đổi:**
- `functions/src/commands/record_consent.ts` — Command `recordConsent` (kiểm request chặt, so `policy_version`, ghi ba bản ghi).
- `functions/src/command/define_command.ts` — `appCheckEnforced`: bỏ App Check chỉ trên Functions Emulator của project `demo-*`.
- `functions/src/index.ts` — export `recordConsent`.
- `firestore.rules` — client đọc được `consents` của chính mình, vẫn cấm ghi.
- `lib/domain/consent/` — `ConsentState`, `consentStateOf`, `requireConsent`, port `ConsentRepository` (Dart thuần).
- `lib/data/firestore/firestore_consent_repository.dart` — adapter Firestore + callable, ánh xạ lỗi (gồm web offline), báo lỗi lạ chỉ kèm mã.
- `lib/services/analytics_service.dart`, `lib/services/impl/firebase/firebase_analytics_service.dart` — port Analytics, Firebase trên Android, no-op trên web.
- `lib/services/impl/firebase/firebase_backend_initializer.dart` — tắt Analytics mỗi lần khởi động; khoá API giả hợp lệ cho Emulator.
- `lib/app/providers.dart`, `router.dart`, `app.dart`, `bootstrap.dart` — provider consent/analytics/link, redirect theo đồng ý, route `/consent`, đồng bộ bật/tắt thu thập.
- `lib/presentation/consent/` — màn S2 và controller; `lib/presentation/theme/app_theme.dart` — `switchTheme` theo `toggle-switch`.
- `lib/l10n/app_vi.arb`, `app_en.arb` — chuỗi S2.
- `android/app/src/main/AndroidManifest.xml` — Analytics tắt, không ADID, gỡ quyền `AD_ID`, query mở link https.
- `pubspec.yaml`/`pubspec.lock` — `firebase_analytics` 13.1.0, `url_launcher` 6.3.3, `package_info_plus` 10.2.2, `http` 1.6.0 (dev).
- `docs/firebase-environments.md` — mục "Consent (Story 1.6)".
- `integration_test/app_test.dart` — luồng S2 lần đầu, đăng nhập lại không qua S2, đồng ý lại sau khi tăng phiên bản (ảnh 01–10), nhánh dự phòng REST cho CI web.
- `test/**`, `functions/test/**`, `test/rules/**` — test domain, adapter, redirect, màn S2, bật/tắt thu thập, manifest, golden S2, Command, Rules; fake consent/analytics.

**Kết quả review (một lượt, 33 phát hiện: 0 high, 12 medium, 20 low, 1 false):**
- Patch đã áp: retry dùng lựa chọn hiện tại (medium); hồi phục sau lỗi đọc consent — `invalidate` sau mọi kết quả, `watch` ngừng phát sau lỗi, test mới (medium); web offline `internal`/`internal` → "Cần mạng" + Thử lại, không báo (medium); giữ nút tắt sau khi lưu thành công (low); tắt Analytics mỗi lần khởi động + sửa chú thích (low); test `record()` với fake callable (low); docs `policy_version` phải là number (low); `Semantics(link: true)` cho link chính sách (low).
- Defer (ghi ở `deferred`): deploy Rules + Command lên `dev` (Ask Vuong, lý do `blocked`); CI web chưa build `functions/` nên bản web CI ghi consent qua REST; test Rules/Command chưa có trong CI/gate.
- Bị loại (lý do chi tiết ở Review Triage Log): Command không idempotent (trùng bản ghi vô hại); không có đăng xuất trên S2 (Story 1.8); snapshot cache rỗng → S2 (hiếm, tự hồi phục); test `watch` lỏng (automation Android phủ); khoá API giả khớp mẫu Google (repo đã có khoá thật cùng mẫu); link chính sách chưa có URL (AC đặt trang ở Epic 5); không timeout phía client; deep link không giữ qua S2 (đúng ma trận); trạng thái Analytics lúc chạy chỉ kiểm qua fake/manifest; cổng `requireConsent` chỉ dùng ở router (chưa có use case ghi — false); ngoại lệ App Check trên Emulator (quyết định của spec).
- Đề xuất review tiếp: `true` — lượt này patch 3 nhóm medium. Rủi ro chưa kiểm: đường hồi phục sau lỗi listener và nhận dạng web offline (`internal`/`internal`) chỉ được kiểm bằng fake, chưa chạy trên Firestore/mạng thật.

**Kiểm tra đã chạy (sau patch):**
- `flutter pub get && dart run build_runner build` — thành công.
- `dart format --output=none --set-exit-if-changed` (mọi file Dart, kể cả mới) — 0 thay đổi.
- `flutter analyze` — không lỗi. `dart run tool/check_imports.dart` — OK.
- `flutter test` — 556 pass, 1 skip có từ trước (cần `--dart-define=FLAVOR`).
- `npm --prefix functions run lint` và `run build` — thành công, `functions/lib/index.js` export `recordConsent`.
- `emulators:exec … "npm --prefix functions test && npm --prefix test/rules test"` — 51/51 và 46/46 pass.
- `emulators:exec … "flutter test integration_test --flavor dev -d emulator-5554"` — pass, qua Command thật.
- Bản web như CI (headless Chrome 390×844, `functions/lib` tạm đổi tên như trên CI) — pass qua nhánh REST; trước patch cũng đã pass với Functions đã build.

**Rủi ro còn lại / việc cho người (Vuong):**
- Deploy Rules + Functions lên `dev` (lý do `blocked`), rồi kiểm S2 trên bản `dev` với App Check debug token.
- Thêm `npm ci --prefix functions && npm --prefix functions run build` vào job e2e-web (`.github/`), và job CI cho test Rules/Command.
- Đặt `config/app.privacy_policy_url` khi có trang chính sách (Story 5.5); tới lúc đó link chỉ báo "Chưa mở được chính sách bảo mật".
- Android automation test cần build `functions/` trước khi bật Emulator (đã ghi trong docs; gate dùng `functions/lib` đã build sẵn ở máy này).

### Lượt review tiếp theo (follow-up, 2026-11-29)

**Kết quả review (38 phát hiện: 0 high, 8 medium, 23 low, 7 false; nhiều dòng carried từ lượt trước):**
- Patch đã áp (lượt này): test cho `FirebaseAnalyticsService`/`NoopAnalyticsService` (medium); `watch` huỷ listener còn lại khi một listener lỗi (low); test Command `failed-precondition` kiểm dòng audit `failed` (low); `_deleteAppConfig` trong automation test kiểm mã trả về (low); docs ghi đã deploy Rules + Command lên `dev` (low); `functions/package.json` `description` bỏ câu "chỉ Emulator khi dùng Spark" (low). Đếm theo verdict của entry: medium 1, low 5, high 0.
- Carried, không vá lại: hồi phục sau lỗi đọc consent (đã vá lượt trước), docs `policy_version` phải là number.
- Defer (carried, đã có trong `deferred`, không thêm mục mới): CI web chưa build `functions/` nên không chạm nút đồng ý; test Rules/Command chưa có trong CI và gate.
- Bị loại (lý do ở Review Triage Log): không có từ chối/đăng xuất trên S2 (1.8); cache rỗng → S2; link chính sách chưa có URL (Epic 5); đầu dò Functions của automation test; nhận dạng web offline theo chữ SDK (gói đã ghim); kẹt busy khi tăng phiên bản đúng lúc lưu; công tắc tắt khi đọc lỗi trước khi đồng ý lại; test gộp listener của `watch`; test thứ tự bật/tắt của `consentCollection`; `manifest_test` chỉ so chữ; lỗi 500 không JSON trên web coi như mất mạng; script Analytics có thể nạp trên web (không thu gì); mất banner khi đọc lỗi rồi lưu lỗi; trạng thái Analytics thật chỉ kiểm bằng fake. False: bằng chứng không biết văn bản đã hiển thị (có `app_version` + `locale`); nhánh rút lại là code chết (Story 5.4); `policy_version` NaN/1.5 trong bản ghi (không thể có); lệnh tắt Analytics lúc khởi động làm app không mở (không chứng minh được); báo lỗi bị chặn trên S2 (đúng ràng buộc đồng ý); "Thử lại" dùng công tắc hiện tại (có chủ đích); cache Firestore là "cờ trên máy".
- Đề xuất review tiếp: `false` — lượt follow-up không vá phát hiện `high` nào; công việc đã hội tụ.

**Kiểm tra đã chạy (sau patch lượt này):**
- `flutter pub get && dart run build_runner build` — thành công.
- `dart format --output=none --set-exit-if-changed` (mọi file Dart, kể cả file test mới) — 0 thay đổi.
- `flutter analyze` — không lỗi. `dart run tool/check_imports.dart` — OK.
- `flutter test` — 559 pass, 1 skip có từ trước.
- `npm --prefix functions run lint` và `run build` — thành công, `functions/lib/index.js` export `recordConsent`.
- `emulators:exec … "npm --prefix functions test && npm --prefix test/rules test"` — 51/51 và 46/46 pass.
- `emulators:exec … "flutter test integration_test --flavor dev -d emulator-5554"` — pass, qua Command thật, teardown xoá `config/app` trả 200.
- Bản web như CI (headless Chrome 390×844): pass khi Functions đã build (qua Command thật) và pass khi `functions/lib` tạm đổi tên (nhánh REST, như CI).

**Rủi ro còn lại / việc cho người (Vuong):** như trên, trừ việc deploy `dev` đã xong; còn kiểm S2 trên bản `dev` với App Check debug token, thêm build `functions/` vào job e2e-web và job CI cho test Rules/Command, đặt `config/app.privacy_policy_url` ở Story 5.5.
