---
title: 'Story 1.5 — Đăng nhập bằng Google hoặc email'
type: 'feature'
created: '2026-11-28'
status: 'ready-for-dev'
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
- `lib/app/providers.dart` (+ `.g.dart` sinh lại) -- `authServiceProvider`, `authStateProvider`, `isWebProvider` (mặc định `kIsWeb`, S1 đọc nó để hiện ô "Máy dùng chung").
- `lib/app/router.dart` -- `AppRoutes.signIn/signInEmail/signInCreate/signInReset`; route gốc (ngoài shell); `authRedirect` thuần + `refreshListenable`; giữ `goHomeOnUnknownRoute`.
- `lib/app/bootstrap.dart` -- override `authServiceProvider`.
- `lib/presentation/auth/sign_in_controller.dart` -- `@riverpod` notifier giữ trạng thái màn (đang chạy thao tác nào, `AuthError?`, cờ máy dùng chung, thao tác cuối để "Thử lại"); báo lỗi `unknown` qua `errorReporterProvider` với `reason: 'sign-in failed'`.
- `lib/presentation/auth/sign_in_screen.dart` (S1), `email_sign_in_screen.dart`, `create_account_screen.dart`, `reset_password_screen.dart`, `auth_error_banner.dart` (thông điệp + "Thử lại" khi mất mạng; với `emailAlreadyInUse` có hai nút) và `password_field.dart` -- theo Boundaries; nội dung tối đa rộng 480, giữa màn, cuộn được; màn email có nút quay lại về S1; màn quên mật khẩu sau khi gửi hiện thông báo + nút "Quay lại đăng nhập".
- `lib/presentation/theme/app_theme.dart`, `design_tokens.dart` -- `inputDecorationTheme` (`text-field`, `field-error`) và `checkboxTheme` (`checkbox`) từ token, không mã màu mới.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi: "Tiếp tục với Google"/"Continue with Google", "Đăng nhập bằng email"/"Sign in with email", "Tạo tài khoản bằng email"/"Create an account with email", "Email", "Mật khẩu"/"Password", "Hiện mật khẩu"/"Show password", "Ẩn mật khẩu"/"Hide password", "Quên mật khẩu?"/"Forgot password?", "Đăng nhập"/"Sign in", "Tạo tài khoản"/"Create account", "Tối thiểu 8 ký tự"/"At least 8 characters", "Mật khẩu cần ít nhất 8 ký tự"/"Your password needs at least 8 characters", "Email không hợp lệ"/"This email is not valid", "Email hoặc mật khẩu không đúng"/"Email or password is incorrect", "Thử lại sau ít phút"/"Try again in a few minutes", "Email này đã có tài khoản"/"This email already has an account", "Quên mật khẩu"/"Forgot password", "Gửi link đặt lại"/"Send reset link", "Nếu email này có tài khoản, chúng tôi đã gửi link đặt lại"/"If this email has an account, we have sent a reset link", "Quay lại đăng nhập"/"Back to sign-in", "Cần mạng để đăng nhập"/"You need a connection to sign in", "Thử lại"/"Try again", "Không đăng nhập được. Hãy thử lại."/"Could not sign in. Please try again.", "Máy dùng chung"/"Shared computer", mô tả "Không lưu dữ liệu trên máy này; tải lại hoặc đóng trang là đăng xuất."/"Nothing is saved on this computer; reloading or closing the page signs you out.", câu giới thiệu dưới tên app "Sổ tiền chung của cả nhà"/"Your family's shared money book".
- `docs/firebase-environments.md` -- mục Story 1.5: providers, authorized domains, SHA cho Google trên Android, Persistence của máy dùng chung; cập nhật checklist theo trạng thái thật.
- `test/support/fake_auth_service.dart` -- `FakeAuthService` (StreamController, kết quả lập trình được, ghi lại các lần gọi và cờ `sharedDevice`).
- `test/services/firebase/firebase_auth_service_test.dart` -- test thuần `authErrorFromCode` cho mọi mã trong ma trận.
- `test/app/auth_redirect_test.dart` -- test thuần `authRedirect` cho các dòng đang đọc / chưa đăng nhập / đã đăng nhập / `from` hợp lệ và không hợp lệ (`//evil`, `https://x`, rỗng) / đường dẫn lạ.
- `test/presentation/auth/*_test.dart` -- test widget cho mọi dòng ma trận còn lại (qua `OurMoneyApp` + `FakeAuthService`), vi và en, chữ 200% ở 360×800 không tràn, `androidTapTargetGuideline`/`labeledTapTargetGuideline`, hiện/ẩn mật khẩu, `autofillHints`, ô máy dùng chung chỉ khi web (override `isWebProvider`), "Thử lại" gọi lại đúng thao tác; golden S1 compact 360×800 sáng theo mẫu `goldens/{windows,linux}/`; test so `text-field`/`checkbox` với DESIGN.md.
- Các test pump `OurMoneyApp` nêu ở Code Map -- override `authServiceProvider` bằng `FakeAuthService` đã đăng nhập.
- `integration_test/app_test.dart` -- trên Emulator, trước mọi lần dùng Firestore: pump app → thấy S1, chụp `01-sign-in`; trên web bật "Máy dùng chung"; "Tạo tài khoản bằng email" với email duy nhất (`e2e-<timestamp>@example.com`) + mật khẩu 8 ký tự → thấy Home "Chưa có Hộ", chụp `02-home`; web: kiểm `FirebaseFirestore.instance.settings.persistenceEnabled == false`; `FirebaseAuth.instance.signOut()` → về S1; đăng nhập email với mật khẩu sai → thấy "Email hoặc mật khẩu không đúng", chụp `03-wrong-password`; quên mật khẩu với email đó → thấy câu chung; đăng nhập đúng → Home; sau đó chạy tiếp các bước dò Emulator (Firestore/Storage, bỏ dòng `signInAnonymously` cũ hoặc giữ sau cùng) và đi qua khung như cũ (đánh số ảnh tiếp theo).

**Acceptance Criteria:**
- Given chưa đăng nhập trên Android hoặc web, when mở app, then thấy S1 với đúng ba lựa chọn theo thứ tự "Tiếp tục với Google" · "Đăng nhập bằng email" · "Tạo tài khoản bằng email", và trên web chạm Google gọi `signInWithPopup` (test bằng fake: adapter web chỉ đi nhánh popup).
- Given đăng nhập thành công bằng bất kỳ cách nào, when định tuyến, then vào `/home` với empty-state "Chưa có Hộ" trong khung điều hướng của Story 1.4.
- Given automation test trên emulator Android với Firebase Emulator, when chạy, then luồng tạo tài khoản, sai mật khẩu, quên mật khẩu, đăng nhập lại đều pass và có ảnh chụp; CI web chạy cùng file với "Máy dùng chung" bật.
- Given log và báo lỗi của mọi lỗi đăng nhập, when kiểm bằng `RecordingErrorReporter`, then không chứa email hay mật khẩu đã nhập.

## Spec Change Log

## Review Triage Log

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
