---
title: 'Story 1.5 — Đăng nhập bằng Google hoặc email'
type: 'feature'
created: '2026-11-28'
status: 'done'
baseline_revision: 'c7296775093dd6345a3912e030395b6c3549eb9b'
review_loop_iteration: 1
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/docs/firebase-environments.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Trên Safari, "Máy dùng chung" + Google có thể bị chặn popup vì adapter await setPersistence trước signInWithPopup.
    evidence: |-
      Chưa kiểm được (maybe-false). FirebaseAuthService._signIn await _useSharedDeviceSettings() rồi mới gọi signInWithPopup, nên lời gọi popup không còn nằm đồng bộ trong cú chạm; Safari có thể trả popup-blocked, hiện "Không đăng nhập được". Cách xác nhận: trên bản web dev, mở bằng Safari, tick "Máy dùng chung", chạm "Tiếp tục với Google". Nếu đúng: đặt persistence ngay khi tick ô (không ở lúc đăng nhập).
    location: >-
      lib/services/impl/firebase/firebase_auth_service.dart (_signIn, _useSharedDeviceSettings)
    severity: medium (unverified)
  - summary: >-
      Mã lỗi trong SignInFailedError không tới được Crashlytics/Sentry vì ScrubbingErrorSink (AD-15, có từ trước) chỉ gửi tên kiểu lỗi và stack.
    evidence: |-
      lib/services/impl/report_scrubber.dart: ScrubbingErrorSink.send gửi scrubError(error) (chỉ runtimeType) và bỏ reason. Adapter đã gửi SignInFailedError(method, code) tới ErrorReporter đúng ma trận, nhưng bản báo cáo ra ngoài chỉ còn "SignInFailedError", nên không phân biệt được popup-blocked, unauthorized-domain, thiếu SHA. Sửa cần nới quy tắc AD-15 (cho SignInFailedError đi qua vì chỉ chứa giá trị cố định) kèm test ở mức sink — quyết định về quyền riêng tư nằm ngoài story này.
    location: >-
      lib/services/impl/report_scrubber.dart (ScrubbingErrorSink.send)
    severity: medium
  - summary: >-
      Nếu luồng Google trên Android (Custom Tab) không bao giờ trả kết quả, SignInController giữ running và mọi nút S1 bị tắt tới khi rời màn.
    evidence: |-
      Chưa kiểm được (maybe-false). SignInController._run await call() không có thời hạn; adapter không ném, nhưng nếu signInWithProvider không hoàn tất (vd. activity bị huỷ khi Custom Tab đang mở) thì trạng thái busy không bao giờ được gỡ. Cách xác nhận: trên Android dev, chạm "Tiếp tục với Google", đóng Custom Tab bằng màn đa nhiệm hoặc để hệ thống huỷ activity, xem nút có bật lại không.
    location: >-
      lib/presentation/auth/sign_in_controller.dart (_run)
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** App mở thẳng vào khung điều hướng mà không cần đăng nhập; chưa có S1 nên không ai đăng nhập được bằng Google hay email, và cùng một tài khoản chưa thể vào từ Android lẫn web (FR-1, UX-DR140, UX-DR341–345).

**Approach:** Port `AuthService` ở `lib/services/` với adapter Firebase Auth ở `lib/services/impl/firebase/`; màn S1 và ba màn email (đăng nhập, tạo tài khoản, quên mật khẩu) ở `lib/presentation/auth/`; router có `redirect` theo trạng thái đăng nhập: đang đọc → splash `/`, chưa đăng nhập → `/sign-in`, đã đăng nhập → `/home` (empty-state "Chưa có Hộ" của Story 1.4 chính là màn tạm). Trên web có ô "Máy dùng chung".

## Boundaries & Constraints

**Always:**
- Chỉ `lib/services/impl/` import `firebase_auth`/`cloud_firestore`; presentation đọc `AuthService` qua provider (`authServiceProvider`, ném `UnimplementedError` khi chưa override, giống `errorReporterProvider`; `bootstrap` override bằng `FirebaseAuthService`). Lỗi trả bằng `Result<AuthUser, AuthError>`, không exception nào ra khỏi adapter.
- Google: web `signInWithPopup(GoogleAuthProvider())` (AD-18, không redirect); Android `signInWithProvider(GoogleAuthProvider())` (không thêm gói `google_sign_in`).
- Không lộ email có tồn tại: đăng nhập sai (`invalid-credential`, `wrong-password`, `user-not-found`, `invalid-email`, `user-disabled`) đều là "Email hoặc mật khẩu không đúng"; quên mật khẩu luôn báo "Nếu email này có tài khoản, chúng tôi đã gửi link đặt lại" trừ khi mất mạng hoặc bị giới hạn.
- Mật khẩu tạo mới tối thiểu 8 ký tự, yêu cầu hiện dưới ô trước khi gõ (helper text), kiểm ở máy trước khi gọi Firebase. Sau khi tạo tài khoản gửi email xác minh (lỗi gửi bị bỏ qua, không chặn, không hiện).
- Ô mật khẩu có nút hiện/ẩn (semantics "Hiện mật khẩu"/"Ẩn mật khẩu"), nằm trong `AutofillGroup` với `autofillHints` (`email`, `password`; `newPassword` ở màn tạo), không tắt `enableInteractiveSelection` (dán được), `autocorrect: false`, `enableSuggestions: false`.
- Mất mạng (`network-request-failed`) ở bất kỳ cách đăng nhập nào → "Cần mạng để đăng nhập" kèm nút "Thử lại" chạy lại đúng thao tác đó.
- Huỷ popup/Custom Tab (`popup-closed-by-user`, `cancelled-popup-request`, `web-context-canceled`) → ở lại S1, không báo lỗi. Mã lạ khác → "Không đăng nhập được. Hãy thử lại." (không kèm mã, không kèm email).
- Trong lúc chờ một thao tác, các nút của màn bị tắt và nút đang chạy hiện vòng chờ (không gửi hai lần).
- "Máy dùng chung" (`CheckboxListTile`, chỉ hiện khi `kIsWeb`, mặc định tắt) áp cho cả ba cách: trước khi đăng nhập, adapter gọi `setPersistence(Persistence.NONE)` và đặt `FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false)`. Không đọc Firestore nào trước khi đăng nhập (giữ đúng thứ tự này cho story sau).
- Mọi chuỗi qua ARB `vi` + `en` (mỗi khoá có `@khoá` mô tả). Thành phần theo DESIGN: `button-primary`/`button-text` (theme có sẵn), `text-field`, `field-error`, `checkbox` (thêm `inputDecorationTheme`, `checkboxTheme` vào theme). Vùng chạm ≥ 48, focus ring theo theme, chữ 200% ở 360 rộng không tràn (màn cuộn được).
- Log, báo lỗi không chứa email hay mật khẩu (AD-15): lỗi lạ chỉ báo `ErrorReporter` với `reason` cố định, không chứa input.

**Never:**
- Không S2/đồng ý (1.6), không đăng xuất hay nút đăng xuất (1.8), không S3/tạo Hộ (Epic 2), không PIN/khoá app, không Sign in with Apple, không đăng nhập bằng link email.
- Không bật cache Firestore persistent không giới hạn (AD-2) ở story này; không đổi `firestore.rules`, `functions/`, `.github/`, `tool/automation/`.
- Không thêm gói mới (`google_sign_in`, `connectivity_plus`, `shared_preferences`, mockito …). Không gọi Firebase thật trong test; không chạy lệnh console, `firebase deploy` hay thay đổi cấu hình project.
- Không đặt email vào URL (dùng `extra` của go_router để điền sẵn email).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đang đọc trạng thái | stream auth chưa phát | splash `/`; deep link `/reports` thành `/?from=/reports` | N/A |
| Chưa đăng nhập | stream phát `null` | `/sign-in`: tên app + 3 nút "Tiếp tục với Google" · "Đăng nhập bằng email" · "Tạo tài khoản bằng email"; web có thêm ô "Máy dùng chung" | N/A |
| Mở deep link khi chưa đăng nhập | `/reports`, null | về `/sign-in`; đăng nhập xong vào `/home` | N/A |
| Đã đăng nhập khi mở app | user có sẵn, `/?from=/reports` | vào `/reports`; `from` thiếu hoặc không bắt đầu bằng một `/` đơn → `/home` | N/A |
| Google thành công | chạm "Tiếp tục với Google" | web gọi popup, Android gọi provider; vào `/home` | N/A |
| Google bị huỷ | đóng popup | ở lại S1, không thông báo, nút bật lại | N/A |
| Email đúng | email + mật khẩu đúng | vào `/home` | N/A |
| Email sai | mật khẩu sai, hoặc email không tồn tại | "Email hoặc mật khẩu không đúng" dưới form (`field-error`), giữ email, xoá mật khẩu | Không nói phần nào sai |
| Quá nhiều lần | `too-many-requests` | "Thử lại sau ít phút" | N/A |
| Tạo tài khoản | email mới + mật khẩu ≥ 8 | tạo, gửi email xác minh, vào `/home` | Lỗi gửi xác minh bỏ qua |
| Mật khẩu ngắn | 7 ký tự | lỗi ở ô "Mật khẩu cần ít nhất 8 ký tự", không gọi Firebase | N/A |
| Email đã có | `email-already-in-use` | "Email này đã có tài khoản" + nút "Đăng nhập" (mở màn đăng nhập email, email điền sẵn) và "Quên mật khẩu" (mở màn quên mật khẩu, email điền sẵn) | N/A |
| Email sai định dạng khi tạo | `invalid-email` hoặc thiếu `@` | "Email không hợp lệ" ở ô email | N/A |
| Quên mật khẩu | bất kỳ email (có hoặc không có tài khoản, `user-not-found`, `invalid-email`) | "Nếu email này có tài khoản, chúng tôi đã gửi link đặt lại" + nút về S1 | Không lộ tồn tại |
| Mất mạng | `network-request-failed` ở Google/đăng nhập/tạo/quên | "Cần mạng để đăng nhập" + "Thử lại"; chạm Thử lại gọi lại đúng thao tác | N/A |
| Lỗi lạ | mã khác (vd. `popup-blocked`, `internal-error`) | "Không đăng nhập được. Hãy thử lại." | Báo `ErrorReporter` với `reason: 'sign-in failed'`, lỗi chỉ là mã |
| Firebase chưa khởi tạo | backend init lỗi lúc mở app | S1 vẫn hiện; mọi thao tác ra "Không đăng nhập được. Hãy thử lại." | `FirebaseAuthService` bắt lỗi `no-app`, stream phát `null` |
| Máy dùng chung | web, ô bật, đăng nhập email | `setPersistence(NONE)` rồi đăng nhập; `FirebaseFirestore.instance.settings.persistenceEnabled == false` | N/A |
| Android | — | không có ô "Máy dùng chung"; adapter bỏ qua cờ | N/A |
| Hai nền tảng cùng lúc | cùng tài khoản trên Android và web | cả hai vào `/home` (Firebase Auth cho nhiều phiên) | N/A |
| Đăng xuất từ nơi khác | stream phát `null` khi đang ở `/book` | router về `/sign-in` | N/A |
| Đường dẫn lạ | `/abc` khi chưa đăng nhập | `goHomeOnUnknownRoute` → `/home` → redirect `/sign-in`, không lặp | N/A |

</intent-contract>

## Code Map

- `lib/app/router.dart` -- `appRoutes()` (splash `/` + `StatefulShellRoute` 4 nhánh), `routerProvider` (`@Riverpod(keepAlive: true)`, `initialLocation: AppRoutes.home`, `onException: goHomeOnUnknownRoute`). Thêm route gốc `/sign-in` với con `email`, `create`, `reset`; thêm `redirect` + `refreshListenable` nối với `authStateProvider` (dùng `ref.listen`, không `ref.watch` để router không bị dựng lại). Tách hàm thuần `authRedirect({required AsyncValue<AuthUser?> auth, required Uri location})` để test không cần widget. Review 1.4 đã ghi: `goHomeOnUnknownRoute` nuốt mọi `GoException` — redirect phải idempotent để không lặp.
- `lib/app/providers.dart` -- mẫu provider ném `UnimplementedError` khi chưa override (`errorReporterProvider`). Thêm `authServiceProvider` và `authStateProvider` (`Stream<AuthUser?>`, keepAlive) ở đây hoặc `lib/presentation/auth/auth_providers.dart`; chạy `dart run build_runner build`.
- `lib/app/bootstrap.dart:47-55` -- `ProviderScope(overrides: [...])`: thêm `authServiceProvider.overrideWithValue(FirebaseAuthService())` (tạo sau `initializeBackend`).
- `lib/services/backend_initializer.dart`, `error_reporter.dart` -- mẫu interface phẳng ở `lib/services/`; spine dòng 534 đặt interface `auth` ở đây.
- `lib/services/impl/firebase/firebase_backend_initializer.dart` -- mẫu adapter Firebase (`kIsWeb`, `useAuthEmulator` đã gọi khi chạy Emulator). Không đổi.
- `cloud_firestore-7.2.0/lib/src/firestore.dart:272` -- setter `settings` gộp bằng `copyWith` (giữ `host` của Emulator). `cloud_firestore_web/lib/cloud_firestore_web.dart:152-215` -- trên web `persistenceEnabled` null/false → `memoryLocalCache`; settings chỉ có tác dụng trước lần dùng Firestore đầu tiên.
- `firebase_auth-7.1.0/lib/src/firebase_auth.dart:435` `setPersistence` (chỉ web), `:648` `signInWithProvider`, `:696` `signInWithPopup`.
- `lib/domain/core/result.dart` -- `Result`/`Ok`/`Err` dùng chung. `lib/domain/core/failure.dart` -- 7 loại đóng; không thêm loại (xem Design Notes).
- `lib/presentation/splash/splash_screen.dart` -- splash có sẵn, dùng cho trạng thái đang đọc.
- `lib/presentation/shell/destination_page.dart` + ARB `emptyHomeTitle` "Chưa có Hộ" -- màn tạm sau đăng nhập, không cần màn mới.
- `lib/presentation/theme/app_theme.dart:51-59, 119-180` -- theme nút (`button-primary`, `button-text`, outlined) và `focusRingLayer`; chưa có `inputDecorationTheme`/`checkboxTheme`. DESIGN.md frontmatter: `text-field` dòng 355–370, `field-error` 371–376, `checkbox` 593–601.
- `test/support/design_md.dart` (`readDesignFrontmatter`, `parsePx`), `test/support/theme_harness.dart` (`setUpTestView`, `themedApp`), `test/support/shell_harness.dart` (`pumpShell` dùng `appRoutes()` không redirect — giữ nguyên cho test khung).
- Test pump `OurMoneyApp` sẽ cần override `authServiceProvider` bằng fake đã đăng nhập: `test/presentation/splash/splash_screen_test.dart`, `test/app/bootstrap_test.dart`, `test/presentation/theme/app_theme_test.dart`, nhóm deep link trong `test/presentation/shell/app_shell_test.dart`.
- `integration_test/app_test.dart` -- một test: dò Firestore/Auth/Storage trên Emulator rồi pump `OurMoneyApp` và đi qua khung. CI web chạy riêng file này (`flutter drive --target=integration_test/app_test.dart`, 390×844).
- `docs/firebase-environments.md` -- "Console checklist": "Authentication turned on … (providers come with Story 1.5)"; App Check `dev` "monitor only until Story 1.5, then enforce".
- `lib/l10n/app_vi.arb`, `app_en.arb`; `test/l10n/arb_keys_test.dart` bắt cùng tập khoá; `l10n.yaml` có `required-resource-attributes: true`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/auth/auth_user.dart` -- `AuthUser` bất biến (`uid`, `email?`, `displayName?`, `emailVerified`) và `enum AuthError { wrongCredentials, tooManyRequests, emailAlreadyInUse, invalidEmail, weakPassword, networkRequired, cancelled, unknown }` -- Dart thuần.
- `lib/services/auth_service.dart` -- `abstract interface class AuthService`: `Stream<AuthUser?> authStateChanges()`, `signInWithGoogle({required bool sharedDevice})`, `signInWithEmail({email, password, sharedDevice})`, `createAccountWithEmail({email, password, sharedDevice})` → `Future<Result<AuthUser, AuthError>>`; `sendPasswordReset(String email)` → `Future<Result<void, AuthError>>` (chỉ `networkRequired`/`tooManyRequests` là lỗi; còn lại `Ok`).
- `lib/services/impl/firebase/firebase_auth_service.dart` -- `FirebaseAuthService` (nhận `FirebaseAuth`/`FirebaseFirestore` tuỳ chọn, mặc định `instance` lấy lười, và `isWeb` mặc định `kIsWeb`); hàm thuần công khai `authErrorFromCode(String code)` ánh xạ theo ma trận; máy dùng chung như Boundaries; gửi xác minh `unawaited` có bắt lỗi; bắt `FirebaseException` `no-app` → stream `null` và `AuthError.unknown`.
  - **Báo lỗi lạ kèm mã (sửa sau review lần 1):** adapter nhận thêm `ErrorReporter? reporter` (bootstrap truyền chính `errorReporter` của app). Khi Google, đăng nhập email hoặc tạo tài khoản ra `AuthError.unknown`, chính adapter gọi `reporter.recordError(SignInFailedError(method, code), StackTrace.current, reason: 'sign-in failed')` (`unawaited`, không ném). `SignInFailedError` (khai báo trong file adapter) chỉ giữ tên thao tác và `code`: `FirebaseException.code` (vd. `popup-blocked`, `internal-error`, `no-app`) hoặc chuỗi cố định `'unexpected'` cho lỗi không phải `FirebaseException`; `toString()` chỉ in hai giá trị đó. Không bao giờ đưa `message`, `email`, `credential`, `toString()` của exception, email hay mật khẩu vào báo cáo. Huỷ, sai thông tin, mất mạng, quá nhiều lần, đã có tài khoản, email sai, mật khẩu yếu không báo. Quên mật khẩu giữ như cũ (mã khác → `Ok`, không báo). `SignInController` không báo lỗi nữa.
  - **Ngôn ngữ email (sửa sau review lần 1):** adapter nhận `String languageCode` (bootstrap truyền `appLocale.languageCode`, hiện là `vi`) và `await _auth.setLanguageCode(languageCode)` ngay trước `sendEmailVerification` và `sendPasswordResetEmail` (lỗi của lời gọi này bỏ qua), để email xác minh/đặt lại dùng ngôn ngữ của app. Không gọi trước `signInWithPopup` (không thêm `await` nào trước popup ngoài phần máy dùng chung).
- `lib/app/providers.dart` (+ `.g.dart` sinh lại) -- `authServiceProvider`, `authStateProvider`, `isWebProvider` (mặc định `kIsWeb`, S1 đọc nó để hiện ô "Máy dùng chung").
- `lib/app/router.dart` -- `AppRoutes.signIn/signInEmail/signInCreate/signInReset`; route gốc (ngoài shell); `authRedirect` thuần + `refreshListenable`; giữ `goHomeOnUnknownRoute`.
- `lib/app/bootstrap.dart` -- override `authServiceProvider` bằng `FirebaseAuthService(reporter: errorReporter, languageCode: appLocale.languageCode)`.
- `lib/presentation/auth/sign_in_controller.dart` -- `@riverpod` notifier giữ trạng thái màn (đang chạy thao tác nào, `AuthError?`, cờ máy dùng chung, thao tác cuối để "Thử lại"). Không tự báo lỗi (adapter báo kèm mã, xem trên).
- `lib/presentation/auth/sign_in_screen.dart` (S1), `email_sign_in_screen.dart`, `create_account_screen.dart`, `reset_password_screen.dart`, `auth_error_banner.dart` (thông điệp + "Thử lại" khi mất mạng; với `emailAlreadyInUse` có hai nút) và `password_field.dart` -- theo Boundaries; nội dung tối đa rộng 480, giữa màn, cuộn được; màn email có nút quay lại về S1; màn quên mật khẩu sau khi gửi hiện thông báo + nút "Quay lại đăng nhập".
- `lib/presentation/theme/app_theme.dart`, `design_tokens.dart` -- `inputDecorationTheme` (`text-field`, `field-error`) và `checkboxTheme` (`checkbox`) từ token, không mã màu mới.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi: "Tiếp tục với Google"/"Continue with Google", "Đăng nhập bằng email"/"Sign in with email", "Tạo tài khoản bằng email"/"Create an account with email", "Email", "Mật khẩu"/"Password", "Hiện mật khẩu"/"Show password", "Ẩn mật khẩu"/"Hide password", "Quên mật khẩu?"/"Forgot password?", "Đăng nhập"/"Sign in", "Tạo tài khoản"/"Create account", "Tối thiểu 8 ký tự"/"At least 8 characters", "Mật khẩu cần ít nhất 8 ký tự"/"Your password needs at least 8 characters", "Email không hợp lệ"/"This email is not valid", "Email hoặc mật khẩu không đúng"/"Email or password is incorrect", "Thử lại sau ít phút"/"Try again in a few minutes", "Email này đã có tài khoản"/"This email already has an account", "Quên mật khẩu"/"Forgot password", "Gửi link đặt lại"/"Send reset link", "Nếu email này có tài khoản, chúng tôi đã gửi link đặt lại"/"If this email has an account, we have sent a reset link", "Quay lại đăng nhập"/"Back to sign-in", "Cần mạng để đăng nhập"/"You need a connection to sign in", "Thử lại"/"Try again", "Không đăng nhập được. Hãy thử lại."/"Could not sign in. Please try again.", "Máy dùng chung"/"Shared computer", mô tả "Không lưu dữ liệu trên máy này; tải lại hoặc đóng trang là đăng xuất."/"Nothing is saved on this computer; reloading or closing the page signs you out.", câu giới thiệu dưới tên app "Sổ tiền chung của cả nhà"/"Your family's shared money book".
- `docs/firebase-environments.md` -- mục Story 1.5: providers, authorized domains, SHA cho Google trên Android, Persistence của máy dùng chung; cập nhật checklist theo trạng thái thật. Không viết rằng lỗi "không bao giờ" lộ email có tài khoản: màn tạo tài khoản cố ý báo "Email này đã có tài khoản"; chỉ đăng nhập sai và quên mật khẩu là không lộ. Ghi rằng báo cáo lỗi lạ chỉ mang mã Firebase (giúp nhận ra thiếu SHA, domain chưa cho phép…) và email xác minh/đặt lại dùng ngôn ngữ của app.
- `lib/presentation/auth/email_sign_in_screen.dart` -- giống màn tạo tài khoản: sửa ô email hoặc mật khẩu thì xoá lỗi đang hiện của thao tác này.
- `test/support/fake_auth_service.dart` -- `FakeAuthService` (StreamController, kết quả lập trình được, ghi lại các lần gọi và cờ `sharedDevice`).
- `test/services/firebase/firebase_auth_service_test.dart` -- test thuần `authErrorFromCode` cho mọi mã trong ma trận; với `RecordingErrorReporter`: `FirebaseAuthException(code: 'internal-error', message: '… lan@example.com …')` ở Google/đăng nhập/tạo → đúng một báo cáo, `reason == 'sign-in failed'`, chứa `internal-error`, không chứa email, mật khẩu hay `message`; lỗi không phải Firebase → mã `unexpected`; huỷ, sai thông tin, mất mạng, quên mật khẩu → không báo; `setLanguageCode` được gọi với `languageCode` trước khi gửi email xác minh và đặt lại.
- `test/app/auth_redirect_test.dart` -- test thuần `authRedirect` cho các dòng đang đọc / chưa đăng nhập / đã đăng nhập / `from` hợp lệ và không hợp lệ (`//evil`, `https://x`, rỗng) / đường dẫn lạ.
- `test/presentation/auth/*_test.dart` -- test widget cho mọi dòng ma trận còn lại (qua `OurMoneyApp` + `FakeAuthService`), vi và en, chữ 200% ở 360×800 không tràn, `androidTapTargetGuideline`/`labeledTapTargetGuideline`, hiện/ẩn mật khẩu, `autofillHints`, ô máy dùng chung chỉ khi web (override `isWebProvider`), "Thử lại" gọi lại đúng thao tác; màn tạo tài khoản: server trả `invalidEmail` (và `weakPassword`) → sửa ô → lỗi biến mất → gửi lại được (lần gọi `create` thứ hai, vào `/home`); màn đăng nhập email: sửa ô xoá lỗi "Email hoặc mật khẩu không đúng"; golden S1 compact 360×800 sáng theo mẫu `goldens/{windows,linux}/`; test so `text-field`/`checkbox` với DESIGN.md.
- Các test pump `OurMoneyApp` nêu ở Code Map -- override `authServiceProvider` bằng `FakeAuthService` đã đăng nhập.
- `integration_test/app_test.dart` -- trên Emulator, trước mọi lần dùng Firestore: pump app → thấy S1, chụp `01-sign-in`; trên web bật "Máy dùng chung"; "Tạo tài khoản bằng email" với email duy nhất (`e2e-<timestamp>@example.com`) + mật khẩu 8 ký tự → thấy Home "Chưa có Hộ", chụp `02-home`; web: kiểm `FirebaseFirestore.instance.settings.persistenceEnabled == false`; `FirebaseAuth.instance.signOut()` → về S1; đăng nhập email với mật khẩu sai → thấy "Email hoặc mật khẩu không đúng", chụp `03-wrong-password`; quên mật khẩu với email đó → thấy câu chung; đăng nhập đúng → Home; sau đó chạy tiếp các bước dò Emulator (Firestore/Storage, bỏ dòng `signInAnonymously` cũ hoặc giữ sau cùng) và đi qua khung như cũ (đánh số ảnh tiếp theo).

**Acceptance Criteria:**
- Given chưa đăng nhập trên Android hoặc web, when mở app, then thấy S1 với đúng ba lựa chọn theo thứ tự "Tiếp tục với Google" · "Đăng nhập bằng email" · "Tạo tài khoản bằng email", và trên web chạm Google gọi `signInWithPopup` (test bằng fake: adapter web chỉ đi nhánh popup).
- Given đăng nhập thành công bằng bất kỳ cách nào, when định tuyến, then vào `/home` với empty-state "Chưa có Hộ" trong khung điều hướng của Story 1.4.
- Given automation test trên emulator Android với Firebase Emulator, when chạy, then luồng tạo tài khoản, sai mật khẩu, quên mật khẩu, đăng nhập lại đều pass và có ảnh chụp; CI web chạy cùng file với "Máy dùng chung" bật.
- Given log và báo lỗi của mọi lỗi đăng nhập, when kiểm bằng `RecordingErrorReporter`, then không chứa email hay mật khẩu đã nhập.

## Spec Change Log

### 2026-11-28 — Sau review lần 1 (review_loop_iteration 1)

- **Phát hiện kích hoạt:** báo cáo lỗi lạ không mang mã Firebase. Ma trận dòng "Lỗi lạ" yêu cầu "lỗi chỉ là mã", nhưng bản thử đổi mọi mã lạ thành `AuthError.unknown` ở adapter rồi controller báo `SignInFailedError(action)` (in ra `unknown`), nên Crashlytics/Sentry không phân biệt được `popup-blocked`, `unauthorized-domain`, thiếu SHA (`internal-error`). Kèm theo: email xác minh/đặt lại không đặt ngôn ngữ (mặc định template của console, thường là tiếng Anh).
- **Đã sửa (ngoài intent-contract):** Tasks của `firebase_auth_service.dart` (adapter báo lỗi lạ kèm mã qua `ErrorReporter` được tiêm vào; `setLanguageCode` trước khi gửi email), `sign_in_controller.dart` (không tự báo), `bootstrap.dart` (truyền `reporter`, `languageCode`), `docs/firebase-environments.md` (không nói quá về việc không lộ email), thêm task `email_sign_in_screen.dart` (sửa ô xoá lỗi), mở rộng test adapter và test widget màn tạo tài khoản.
- **Trạng thái xấu cần tránh:** báo cáo chỉ có tên thao tác mà không có mã; báo cáo chứa `message`/`toString()` của exception (có thể chứa email); controller và adapter cùng báo (báo hai lần); thêm `await` trước `signInWithPopup` khi không tick máy dùng chung.
- **KEEP (giữ nguyên từ bản thử, đã pass toàn bộ kiểm tra và automation test Android + web):** bản thử lưu tạm ở `C:\Users\ADMINI~1\AppData\Local\Temp\claude\C--WindyData-Projects-OurMoney-our-money-management\bcf90ea4-ad2c-4d08-9ae1-5c05be7dafe1\scratchpad\story-1-5-attempt-1.patch` (`git apply` từ gốc repo, có cả golden PNG) — được dùng làm điểm xuất phát rồi chỉ sửa phần nêu trên. Giữ: `authRedirect` thuần + `refreshListenable` qua `ValueNotifier` với `ref.listen` (không `ref.watch`), `_safeFrom` (chặn `//`, `\`, scheme/host, splash và sign-in); `enum AuthError` và `authErrorFromCode`; `signInWithEmail` đổi `invalidEmail` thành `wrongCredentials`; `sendPasswordReset` chỉ lỗi khi mất mạng/quá nhiều lần; `authStateChanges` biến lỗi thành `null`; `AuthPage` (tối đa 480, cuộn được), `ButtonLabel`, `FieldError` ở `lib/presentation/common/`, `EmailField`/`PasswordField` (nút hiện/ẩn bằng tooltip), `AuthErrorBanner`; `SignInController` với `retry` chạy lại đúng thao tác; `isWebProvider`; theme `inputDecorationTheme`/`checkboxTheme` và test so DESIGN.md; ARB (cả `authPasswordRequired`); golden S1 windows + linux; `FakeAuthService`, `auth_harness.dart`; luồng `integration_test/app_test.dart` (ảnh 01–08, đầu dò `consents/probe`, bỏ `signInAnonymously`).

## Review Triage Log

### 2026-11-28 — Review pass
- verdicts: 35 findings — high 0, medium 2, low 24, false 7, maybe-false 2
- findings:
  - `[low]` `[reject]` (blind) `authStateChanges` phát `null` rồi đóng khi Firebase khởi tạo chậm hơn 15 s, đăng nhập sau đó thành công nhưng vẫn ở S1 — có thật nhưng hiếm (khởi tạo quá thời hạn), sửa cần thêm cơ chế đăng ký lại; tải lại trang/mở lại app là hết.
  - `[low]` `[reject]` (blind) "Máy dùng chung" không gỡ được: tick, thất bại/huỷ, bỏ tick rồi đăng nhập vẫn là phiên `NONE` — hiếm gặp, lỗi nghiêng về phía không lưu gì; sửa cần thêm trạng thái theo dõi trong adapter.
  - `[maybe-false]` `[defer]` (blind) Safari chặn popup Google khi tick máy dùng chung vì `await setPersistence` trước popup; `popup-blocked` hiện lỗi chung — cần thử thật trên Safari với bản web dev; nếu đúng: medium; đã ghi `deferred`.
  - `[low]` `[reject]` (blind) Kiểm `persistenceEnabled == false` trong e2e web không thể sai vì trên đường Emulator `useFirestoreEmulator` đã tạo instance JS — đúng, nhưng chỉ ở Emulator; đường thật không đụng Firestore trước đăng nhập (chỉ App Check) và web mặc định đã là cache bộ nhớ; kiểm này là spec yêu cầu.
  - `[medium]` `[bad_spec]` (blind) Báo cáo lỗi lạ bỏ mất mã Firebase trái ma trận "lỗi chỉ là mã" — spec sửa: adapter báo kèm mã qua `ErrorReporter` tiêm vào, controller không báo (xem Spec Change Log).
  - `[low]` `[bad_spec]` (blind) Email xác minh/đặt lại không đặt ngôn ngữ — spec sửa: `setLanguageCode(appLocale.languageCode)` trước khi gửi.
  - `[low]` `[reject]` (blind) Tối thiểu 8 ký tự chỉ kiểm ở app, server mặc định 6 — chỉ ảnh hưởng ai gọi REST trực tiếp với chính tài khoản mình; sửa là thao tác console (password policy).
  - `[low]` `[patch]` (blind) Docs nói lỗi "không bao giờ" lộ email có tài khoản, trong khi màn tạo tài khoản cố ý báo — gộp vào spec sửa (task docs) vì code sẽ làm lại.
  - `[false]` `[reject]` (blind) Link mở khi chưa đăng nhập bị mất sau đăng nhập — ma trận yêu cầu rõ "đăng nhập xong vào `/home`".
  - `[low]` `[reject]` (blind) Email rỗng báo "Email không hợp lệ" thay vì "Hãy nhập email" — ít gặp, chấp nhận được; sửa cần thêm chuỗi ARB và nhánh.
  - `[low]` `[patch]` (blind) Màn đăng nhập email giữ lỗi cũ khi gõ lại, khác màn tạo tài khoản — gộp vào spec sửa (task mới cho `email_sign_in_screen.dart`).
  - `[low]` `[reject]` (blind) Closure "Thử lại" giữ mật khẩu trong bộ nhớ sau khi bấm quay lại — chỉ trong bộ nhớ tiến trình, không ghi log; S1 `open()` đã xoá lỗi khi mở lại màn; sửa cần móc vào vòng đời route.
  - `[low]` `[reject]` (blind) `unauthorized-domain` không ánh xạ, bị báo mỗi lần trên preview — đúng ma trận (mã lạ → lỗi chung + báo); báo cáo còn bị chặn tới khi đồng ý (1.6); sau sửa, mã này hiện rõ trong báo cáo.
  - `[low]` `[reject]` (edge) Tick/thất bại/bỏ tick vẫn `NONE` — cùng gốc với dòng "không gỡ được" ở trên.
  - `[low]` `[reject]` (edge) Đăng xuất rồi đăng nhập lại trong cùng tab vẫn `NONE` khi ô không tick — cùng gốc; story này chưa có đăng xuất trong app (1.8).
  - `[maybe-false]` `[defer]` (edge) `await setPersistence` trước `signInWithPopup` có thể bị chặn popup — cùng gốc với dòng Safari ở trên.
  - `[low]` `[reject]` (edge) `account-exists-with-different-credential`/`user-cancelled` từ Google ra lỗi chung — Google là nhà cung cấp tin cậy nên Firebase liên kết thay vì báo trùng; rất hiếm; sửa cần thêm loại lỗi.
  - `[false]` `[reject]` (edge) `AsyncError` giữ giá trị cũ làm router coi như vẫn đăng nhập — stream của adapter đổi mọi lỗi thành `null` (`handleError`), nên `authStateProvider` không bao giờ ở `AsyncError`.
  - `[low]` `[reject]` (edge) Instance Firestore JS đã có trước khi đăng nhập máy dùng chung thì cài đặt bị bỏ qua — chỉ xảy ra trên đường Emulator; cùng gốc với dòng e2e ở trên.
  - `[low]` `[reject]` (edge) Kiểm e2e `persistenceEnabled` chỉ đọc giá trị phía Dart — cùng gốc với dòng e2e ở trên.
  - `[false]` `[reject]` (edge) `sendPasswordReset` trả `unknown` cho lỗi không phải Firebase trái hợp đồng — ma trận "Firebase chưa khởi tạo: mọi thao tác ra 'Không đăng nhập được'" và tài liệu interface nói rõ trường hợp này.
  - `[low]` `[reject]` (verification-gap) Kiểm e2e cài đặt Firestore của máy dùng chung không thể sai — cùng gốc với dòng e2e ở trên; lớp review đề xuất defer, nhưng không đủ điều kiện defer (do story này tạo ra) và hiện không gây hại.
  - `[low]` `[patch]` (verification-gap) Không có test "sửa ô xoá lỗi server để gửi lại" ở màn tạo tài khoản, không có test widget `weakPassword` — gộp vào spec sửa (task test widget).
  - `[low]` `[reject]` (verification-gap) Trên Emulator web cài đặt `persistenceEnabled: false` không được áp, docs nói quá — cùng gốc với dòng e2e ở trên.
  - `[low]` `[reject]` (intent) Google trả `invalid-credential`/`user-disabled` hiện "Email hoặc mật khẩu không đúng" — rất hiếm với Google; sửa cần thêm nhánh riêng.
  - `[medium]` `[bad_spec]` (intent) "lỗi chỉ là mã" được làm theo nghĩa "mã cố định" thay vì mã Firebase — cùng gốc với dòng báo cáo thiếu mã ở trên.
  - `[false]` `[reject]` (intent) `/abc` khi chưa đăng nhập đi thẳng `/sign-in` thay vì qua `goHomeOnUnknownRoute` — kết quả giống hệt, không lặp, đã có test.
  - `[false]` `[reject]` (intent) Lỗi lạ khi quên mật khẩu ra `Ok` không báo — đúng task "chỉ networkRequired/tooManyRequests là lỗi; còn lại Ok".
  - `[low]` `[reject]` (intent) Máy dùng chung không có test tick→thất bại→bỏ tick; lo setter settings ném lỗi — phần đầu cùng gốc "không gỡ được"; setter web chỉ cập nhật trường Dart, không ném.
  - `[low]` `[reject]` (intent) Không test đường mặc định `auth ?? FirebaseAuthService()` trong bootstrap — một dòng, chạy trong mọi lần chạy thật và automation test.
  - `[low]` `[reject]` (intent) Google thật chỉ được phủ bằng fake — Design Notes đã nói rõ, có kiểm tay trong Verification.
  - `[low]` `[reject]` (intent) Trạng thái tắt nút khi đang chạy chỉ test ở S1 — ba màn email dùng chung `busy` từ cùng controller; ít rủi ro.
  - `[low]` `[reject]` (intent) Nút quay lại trên top bar vẫn bật khi đang chạy — không gây gửi hai lần; controller vẫn sống (S1 ở dưới) nên kết quả vẫn được xử lý.
  - `[false]` `[reject]` (intent) Nút hiện/ẩn mật khẩu dùng tooltip thay vì label — tooltip của `IconButton` là nhãn đọc cho trình đọc màn hình, test `labeledTapTargetGuideline` pass.
  - `[false]` `[reject]` (intent) Thay đổi ngoài intent (đầu dò `consents/probe`, bỏ `signInAnonymously`, sửa checklist, thêm chuỗi) — task cho phép bỏ `signInAnonymously`; không đụng file bị cấm; không có hậu quả xấu.

### 2026-11-29 — Review pass
- verdicts: 33 findings — high 0, medium 2, low 23, false 6, maybe-false 2
- findings:
  - `[false]` `[reject]` (blind) Cài đặt Firestore `persistenceEnabled: false` của máy dùng chung không đổi gì trên web vì mặc định đã là cache bộ nhớ — đúng chủ ý: Design Notes nêu đặt rõ để story bật cache bền (AD-2) không ghi đè lựa chọn; docs mô tả đúng.
  - `[low]` `[reject]` (blind) Bỏ tick không đưa Auth về `LOCAL` — carried: trùng dòng "không gỡ được" của lần review trước, code không đổi.
  - `[maybe-false]` `[defer]` (blind) `await setPersistence` trước `signInWithPopup` có thể bị Safari chặn popup — carried: đã có trong `deferred`.
  - `[false]` `[reject]` (blind) Link mở khi chưa đăng nhập bị mất sau đăng nhập — carried: ma trận yêu cầu vào `/home`.
  - `[low]` `[reject]` (blind) `AuthUser.emailVerified`/`displayName` cũ vì `authStateChanges` không phát khi xác minh email — chưa nơi nào dùng hai trường này trong story; story cần chúng sẽ đổi sang `userChanges()`.
  - `[low]` `[reject]` (blind) Tối thiểu 8 ký tự chỉ kiểm ở app — carried.
  - `[low]` `[reject]` (blind) Closure "Thử lại" giữ mật khẩu cho mọi lỗi — carried: trùng dòng closure giữ mật khẩu, code không đổi.
  - `[medium]` `[defer]` (blind) Mã lỗi không tới Crashlytics/Sentry vì `ScrubbingErrorSink` chỉ gửi tên kiểu — có thật; bộ lọc AD-15 có từ trước story này, nới nó là quyết định quyền riêng tư; đã ghi `deferred`, docs đã nói rõ.
  - `[low]` `[reject]` (blind) Automation test không kiểm email xác minh/đặt lại qua endpoint `oobCodes` của Emulator, không chạy lại "email đã có" — log Emulator cho thấy cả hai link được tạo; test adapter phủ thứ tự gọi; thêm gọi REST là phức tạp thêm cho lợi ích thấp.
  - `[low]` `[patch]` (blind) Nút quay lại vẫn bật khi đang chạy (lỗi sau đó không hiện ở S1); màn quên mật khẩu không xoá lỗi khi sửa email — phần nút quay lại: carried reject; phần màn quên mật khẩu: sửa cùng dòng edge bên dưới.
  - `[low]` `[reject]` (blind) `SignInController` không có unit test riêng — đã được phủ đầy đủ qua test widget (thử lại, huỷ, busy, máy dùng chung).
  - `[low]` `[reject]` (edge) Tick/thất bại/bỏ tick vẫn `NONE` — carried.
  - `[low]` `[reject]` (edge) Tải lại trang hoặc mở thẳng `/sign-in/email` làm mất lựa chọn máy dùng chung — chỉ khi tải lại giữa chừng trên máy dùng chung; sửa cần lưu trạng thái ngoài bộ nhớ hoặc thêm ô vào màn email.
  - `[low]` `[patch]` (edge) Màn quên mật khẩu: sau lỗi mất mạng, sửa email rồi "Thử lại" gửi tới email cũ — đã thêm `_onChanged` xoá lỗi (như hai màn email kia) và test widget sửa email → banner biến mất → gửi tới email mới.
  - `[maybe-false]` `[defer]` (edge) `call()` không bao giờ hoàn tất (luồng Android bị mất) làm `running` kẹt — cần thử huỷ Custom Tab qua màn đa nhiệm trên Android; nếu đúng: medium; đã ghi `deferred`.
  - `[low]` `[reject]` (edge) Bấm quay lại khi đang chạy, lỗi sau đó không hiện ở S1 — carried: trùng dòng nút quay lại; người dùng tự rời màn, bấm lại là thấy lỗi.
  - `[low]` `[patch]` (edge) Android Google `web-network-request-failed` không ánh xạ thành mất mạng — đã ánh xạ sang `AuthError.networkRequired` và thêm vào test ánh xạ.
  - `[low]` `[reject]` (edge) Google `user-disabled`/`invalid-credential` hiện "Email hoặc mật khẩu không đúng" — carried.
  - `[low]` `[reject]` (edge) Kiểm e2e `persistenceEnabled` không chứng minh được gì trên Emulator — carried.
  - `[false]` `[reject]` (edge) `AsyncError` giữ user cũ — carried: stream của adapter không bao giờ lỗi.
  - `[low]` `[patch]` (verification-gap) Không test nào chạy `bootstrap` không truyền `auth:`, nên bỏ dây `reporter`/`languageCode` không làm test nào hỏng — đã thêm test trong `test/app/bootstrap_test.dart`: kiểm adapter, `reporter`, `languageCode`, và chạm Google ra đúng một `SignInFailedError(google, no-app)`.
  - `[low]` `[reject]` (verification-gap) Kiểm e2e cài đặt Firestore luôn đúng — carried.
  - `[low]` `[reject]` (verification-gap) Trên Emulator web cài đặt Firestore bị bỏ qua — carried.
  - `[low]` `[reject]` (intent) Google thật chỉ phủ bằng fake, `await` trước popup — carried.
  - `[low]` `[reject]` (intent) Hiệu lực thật của máy dùng chung không quan sát được trong story — carried (cùng gốc e2e).
  - `[low]` `[reject]` (intent) Bỏ tick sau khi đã tick — carried.
  - `[medium]` `[defer]` (intent) Mã lỗi không tới backend báo lỗi (R5b) — cùng gốc với dòng `ScrubbingErrorSink` ở trên.
  - `[false]` `[reject]` (intent) Mỗi lần chạm khi `no-app` đều báo — `no-app` là mã lạ, ma trận "Lỗi lạ" yêu cầu báo; không có hậu quả xấu.
  - `[false]` `[reject]` (intent) `/abc` không đi qua `goHomeOnUnknownRoute` — carried.
  - `[low]` `[reject]` (intent) Hai nền tảng cùng lúc không có test — dựa vào Firebase, nằm trong kiểm tay của Verification.
  - `[false]` `[reject]` (intent) "Thử lại" đọc cờ máy dùng chung lúc thử lại — theo lựa chọn hiện tại của người dùng là hành vi đúng.
  - `[low]` `[reject]` (intent) Nút quay lại bật khi đang chạy — carried.
  - `[low]` `[reject]` (intent) Ngôn ngữ email chỉ kiểm trên fake — Auth Emulator luôn ghi `lang=en`, không kiểm được; cần xem email thật trên `dev`.

## Design Notes

- **Vì sao `AuthError` thay vì thêm loại `Failure`:** `Failure` là tập đóng 7 loại do spine chốt, dành cho use case sổ. Lỗi đăng nhập là của một service (spine dòng 534: `services/` interface `auth`), cần phân biệt nhiều hơn (sai thông tin, đã có tài khoản, huỷ). `Result<AuthUser, AuthError>` dùng lại `Result` chung mà không phá tập `Failure`.
- **Máy dùng chung:** trên web Firestore mặc định đã là cache bộ nhớ (cloud_firestore_web dòng 170), nên phần cần thêm là Auth `Persistence.NONE` (phiên không ghi xuống IndexedDB; tải lại hay đóng tab là đăng xuất) và đặt rõ `persistenceEnabled: false` để story bật cache bền (AD-2) không ghi đè lựa chọn. Vì phiên máy dùng chung không sống qua lần tải lại, phiên được khôi phục lúc mở app luôn là phiên thường — không cần lưu cờ ở đâu.
- **Màn tạm "Chưa có Hộ":** chính là empty-state Trang chủ của 1.4 (`emptyHomeTitle`); 1.6 chèn S2 trước nó, Epic 2 thay bằng S3.
- **Google trên Android không cần gói mới:** `signInWithProvider` của firebase_auth mở luồng web của Firebase (Custom Tab); không chạy được trong automation test, nên được phủ bằng test ánh xạ mã lỗi và test widget với fake.
- **Không có gói kiểm mạng:** "mất mạng" nhận ra từ mã `network-request-failed` sau khi chọn một cách đăng nhập, đúng với AC ("khi chọn một cách đăng nhập").

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: exit 0
- `flutter analyze` -- expected: không lỗi, không cảnh báo
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test` -- expected: tất cả pass, gồm golden (Linux golden chạy trong WSL như 1.3/1.4 nếu có)
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney --only auth,firestore,storage "flutter test integration_test --flavor dev"` trên emulator Android -- expected: pass

**Manual checks (if no CLI):**
- Trên bản `dev` (Android `flutter run --flavor dev` và web preview), đăng nhập Google và email cùng một tài khoản trên hai nền tảng cùng lúc.

## Auto Run Result

Status: done

**Tóm tắt:** Thêm đăng nhập bằng Google hoặc email (FR-1). Port `AuthService` và adapter `FirebaseAuthService` (popup trên web, `signInWithProvider` trên Android, không lộ email có tài khoản, "Máy dùng chung" đặt `Persistence.NONE` + Firestore bộ nhớ, gửi email xác minh và đặt lại bằng ngôn ngữ của app, báo lỗi lạ chỉ kèm mã Firebase). Màn S1 và ba màn email ở `lib/presentation/auth/`. Router chuyển hướng theo trạng thái đăng nhập: đang đọc → splash `/?from=…`, chưa đăng nhập → `/sign-in`, đã đăng nhập → `/home` hoặc đích `from` an toàn.

**File thay đổi:**
- `lib/domain/auth/auth_user.dart` — `AuthUser` và `enum AuthError`, Dart thuần.
- `lib/services/auth_service.dart` — interface `AuthService` trả `Result<…, AuthError>`.
- `lib/services/impl/firebase/firebase_auth_service.dart` — adapter Firebase, `authErrorFromCode`, `SignInFailedError`, máy dùng chung, `setLanguageCode`.
- `lib/app/providers.dart` — `authServiceProvider`, `authStateProvider`, `isWebProvider`.
- `lib/app/router.dart` — route `/sign-in` (+ `email`, `create`, `reset`), `authRedirect` thuần, `refreshListenable`.
- `lib/app/bootstrap.dart` — override `authServiceProvider` với reporter và ngôn ngữ của app.
- `lib/presentation/auth/*` — S1, đăng nhập email, tạo tài khoản, quên mật khẩu, controller, banner lỗi, ô email/mật khẩu, khung `AuthPage`.
- `lib/presentation/common/field_error.dart` — thành phần DESIGN `field-error`.
- `lib/presentation/theme/app_theme.dart` — `inputDecorationTheme` (`text-field`) và `checkboxTheme` (`checkbox`).
- `lib/l10n/app_vi.arb`, `app_en.arb` — chuỗi đăng nhập (có mô tả).
- `docs/firebase-environments.md` — mục "Sign-in (Story 1.5)" và checklist App Check.
- `integration_test/app_test.dart` — luồng S1 → tạo tài khoản → Home → đăng xuất → sai mật khẩu → quên mật khẩu → đăng nhập lại, rồi đi qua khung (ảnh 01–08).
- `test/**` — fake, harness, test thuần redirect và adapter, test widget cho mọi dòng ma trận, test DESIGN.md, golden S1 (windows + linux), test bootstrap; các test cũ pump `OurMoneyApp` dùng fake đã đăng nhập.

**Kết quả review:**
- Lần 1 (35 phát hiện): 1 nhóm `bad_spec` (báo cáo lỗi lạ thiếu mã Firebase; kèm ngôn ngữ email) → sửa spec ngoài intent-contract, revert, làm lại code (review_loop_iteration 1). 1 mục defer (popup Safari, chưa kiểm). Các dòng `patch` thấp được gộp vào spec sửa. Còn lại bị loại, lý do ghi trong Review Triage Log.
- Lần 2 (33 phát hiện): 3 patch đã áp (màn quên mật khẩu xoá lỗi khi sửa email; ánh xạ `web-network-request-failed` → mất mạng; test đường mặc định của `bootstrap`), đều `low`. 2 mục defer (mã lỗi bị `ScrubbingErrorSink` lọc mất trước Crashlytics/Sentry; luồng Google Android có thể không bao giờ trả kết quả — chưa kiểm). Các phát hiện bị loại kèm lý do nằm trong Review Triage Log.
- Đề xuất review tiếp: `false` — lượt cuối chỉ patch 3 mục `low` (0 high, 0 medium).

**Kiểm tra đã chạy (sau patch cuối):**
- `flutter pub get && dart run build_runner build` — thành công.
- `dart format --output=none --set-exit-if-changed` trên mọi file Dart (kể cả file mới) — exit 0.
- `flutter analyze` — không có lỗi.
- `dart run tool/check_imports.dart` — OK.
- `flutter test` — 468 pass, 1 skip (có sẵn từ trước: cần `--dart-define=FLAVOR`).
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney --only auth,firestore,storage "flutter test integration_test --flavor dev -d emulator-5554"` — pass. Bản web như CI (headless Chrome 390×844, bật "Máy dùng chung") đã được subagent chạy pass với đủ 8 ảnh.

**Rủi ro còn lại / việc cho người:**
- Kiểm tay trên bản `dev`: đăng nhập Google và email cùng một tài khoản trên Android và web; xem email xác minh/đặt lại có ra tiếng Việt không (Auth Emulator luôn ghi `lang=en`). Sau đó chuyển App Check `dev` từ monitor sang enforce (thao tác console, "Ask Vuong").
- Mã lỗi trong báo cáo hiện chỉ thấy trên máy; muốn tới Crashlytics/Sentry phải nới bộ lọc AD-15 (`deferred`).
- Popup Google trên Safari khi tick "Máy dùng chung" và luồng Google Android không trả kết quả: chưa kiểm (`deferred`).
- "Máy dùng chung" chỉ có hiệu lực trong một lần tải trang; bỏ tick sau một lần thử không đưa Auth về `LOCAL` (đã chấp nhận, ghi trong log).
