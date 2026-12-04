---
title: 'Story 5.5: Trang xoá tài khoản công khai và chính sách bảo mật tối thiểu'
type: 'feature'
created: '2026-12-04'
baseline_revision: '4852e3772b95deb7f8c4d1673afea454578b709c'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-5-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-5-4-xoa-tai-khoan-trong-app-va-rut-lai-dong-y.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Người đã gỡ app chưa có cách xoá tài khoản OurMoney qua web (CR-10, FR-31, UX-DR147), và chưa có trang chính sách bảo mật để S2/S34 trỏ tới (CR-2, D-2, D-4): link chính sách hiện luôn báo "Chưa mở được chính sách bảo mật" vì `config/app.privacy_policy_url` chưa đặt.

**Approach:** S8 là một route của chính bản web Flutter (`/delete-account`, cùng Worker Cloudflare Static Assets, cùng tên miền), nằm ngoài khung điều hướng và ngoài mọi redirect đăng nhập/đồng ý/Hộ: đăng nhập Google hoặc email ngay trên trang, rồi mở lại đúng luồng hai bước S37 (`showDeleteAccountFlow` → `deleteAccount`) của Story 5.4. Trang chính sách là HTML tĩnh tiếng Việt `web/privacy/index.html` (Flutter chép vào `build/web`, Worker phục vụ ở `/privacy/`); link chính sách của app = `config/app.privacy_policy_url` nếu có, không thì `<web origin>/privacy/`.

## Boundaries & Constraints

**Always:**
- **Route S8:** `AppRoutes.deleteAccount = '/delete-account'` và `AppRoutes.deleteAccountDone = '/delete-account/done'`, route gốc (không trong shell). `authRedirect` trả `null` cho hai đường này ở mọi trạng thái (đặt ngay sau nhánh `signingOut`), kể cả khi đang tải đăng nhập, chưa đồng ý, chưa có Hộ; `_safeFrom` không đổi. Có hàm `isDeleteAccountPath(path)`.
- **Màn S8** (`lib/presentation/auth/public_delete_account_screen.dart`, key `public-delete-account`): khung `AuthPage` (không top bar, có `OfflineBanner`), tiêu đề "Xoá tài khoản OurMoney", câu giới thiệu (trang này xoá tài khoản và dữ liệu mà không cần cài app; đăng nhập đúng tài khoản dùng trong app), link "Chính sách bảo mật" (mở `privacyPolicyUrlProvider`, như `openPrivacyPolicy`). Trạng thái theo thứ tự ưu tiên:
  1. **Đã xoá** — widget đã thấy `AccountDeletionController` vào `cleaning`, hoặc đường là `/delete-account/done` và không ai đăng nhập: tiêu đề "Tài khoản này đã được xoá" (`Semantics` liveRegion) + câu "Dữ liệu đang dùng đã bị xoá; bản sao lưu máy chủ tự hết trong tối đa 14 ngày." Không nút xoá.
  2. **Đang tải đăng nhập** (`authStateProvider` chưa có giá trị) hoặc controller xoá không `idle`: vòng tiến độ.
  3. **Chưa đăng nhập:** "Tiếp tục với Google", rồi form email + mật khẩu ngay trên trang (`EmailField`, `PasswordField`, nút "Đăng nhập", "Quên mật khẩu?" → `AppRoutes.signInReset` với email làm `extra`). Không có tạo tài khoản. Dùng `SignInController`; trên web, khi mở trang đặt `setSharedDevice(value: true)` (phiên chỉ trong bộ nhớ, không để lại gì trên máy mượn). Lỗi qua `AuthErrorBanner`: sai đăng nhập ("Email hoặc mật khẩu không đúng"), mất mạng ("Cần mạng để đăng nhập" + "Thử lại"); sai mật khẩu thì xoá ô mật khẩu như `EmailSignInScreen`.
  4. **Đã đăng nhập:** "Đang đăng nhập: {email}" (không email thì tên, không nữa thì bỏ dòng), nút chính "Xoá tài khoản" (key `public-delete-account-start`) → `showDeleteAccountFlow(context)` (bước 1, bước 2, đăng nhập lại, snackbar "Cần mạng để xoá tài khoản." + "Thử lại" — dùng lại nguyên của 5.4), nút phụ "Dùng tài khoản khác" → `showSignOutDialog(context)` (S36).
- **Đã xoá thì vào trạng thái 1:** S8 `ref.listen(accountDeletionControllerProvider)`; khi sang `AccountDeletionPhase.cleaning` → `setState` cờ đã xoá, và trên web gọi `SystemNavigator.routeInformationUpdated(uri: Uri.parse(AppRoutes.deleteAccountDone), replace: true)` để lần tải lại trang (của `signOutWithoutSync`) mở `/delete-account/done`. Không `context.go` khi hộp thoại bước 2 còn mở. Áp cho cả ba đường: xoá từ S8, tài khoản có xác ghi tự tiếp tục (`_resume` của 5.4), và tài khoản Google mới tạo (dưới).
- **Đăng nhập Google tạo tài khoản mới trên S8** (tài khoản đã xoá hẳn, hoặc chưa từng dùng OurMoney): không được để lại tài khoản mới. `AuthUser` thêm `isNewAccount` (mặc định `false`, có trong `==`/`hashCode`, không in ở `toString`); `FirebaseAuthService._signIn` đặt từ `UserCredential.additionalUserInfo?.isNewUser`; stream `authStateChanges` luôn `false`. `SignInState` thêm `createdAccount` (lần đăng nhập thành công cuối tạo tài khoản mới). S8: Google thành công mà `createdAccount` → gọi ngay `accountDeletionControllerProvider.notifier.deleteAccount(const {})` (không hộp thoại) → trạng thái 1 "Tài khoản này đã được xoá"; lỗi → ở lại trạng thái đã đăng nhập (nút "Xoá tài khoản" vẫn dùng được) và snackbar: `NetworkRequiredFailure` → `deleteUserAccountNetworkRequired` + "Thử lại" (gọi lại `deleteAccount(const {})`), lỗi khác → `failureMessage`.
- **Link chính sách:** `privacyPolicyUrlProvider` (`lib/app/providers.dart`) = `consentStateProvider.value?.policy.privacyPolicyUrl` nếu có, không thì `defaultPrivacyPolicyUrl(origin)` = `origin.resolve('/privacy/')` với origin như `inviteLinkOrigin` (web: origin của trang; khác: `webOriginOf(flavor)`; `null` → không có link). Hàm `defaultPrivacyPolicyUrl` để ở `lib/app/flavor.dart` cạnh `webOriginOf`. `openPrivacyPolicy` (S2, S34) và S8 dùng provider này; hành vi lỗi giữ nguyên (`consentPolicyUnavailable`).
- **Trang chính sách** `web/privacy/index.html`: HTML tĩnh, `<html lang="vi">`, không JavaScript, không tải gì từ nơi khác, CSS nội tuyến theo màu DESIGN (`primary` `#0F766E`, `on-surface` `#131B2E`, `surface` `#FAF8FF`), đọc tốt ở 360 px, có `<meta name="viewport">` và `<meta name="robots" content="index">`. Nội dung (đúng với hệ thống hiện tại, không nêu tính năng chưa có):
  - Ai và phạm vi: app OurMoney quản lý tài chính gia đình; ngày cập nhật 04/12/2026; phiên bản điều khoản 1; bản tiếng Việt có giá trị (bản đầy đủ song ngữ sau).
  - Dữ liệu được xử lý, nêu rõ dữ liệu nhạy cảm là dữ liệu tài chính: tài khoản đăng nhập (email, tên hiển thị Google), Hộ và Thành viên (tên, vai trò), sổ (Giao dịch: số tiền, ngày, ghi chú, Danh mục, Tài khoản tiền, Quỹ, mẫu, gợi ý ghi chú), cài đặt, bản ghi đồng ý (mục đích, phiên bản, ngôn ngữ, nền tảng, phiên bản app, thời điểm), nhật ký thao tác (không chứa số tiền, ghi chú, tên), báo lỗi và thống kê sử dụng chỉ khi đồng ý (không số tiền, ghi chú, tên; không Advertising ID).
  - Mục đích: cung cấp sổ chung và đồng bộ giữa các máy và Thành viên trong Hộ; bảo mật và bằng chứng đồng ý; sửa lỗi / cải thiện app (tuỳ chọn, theo đồng ý). Không bán, không quảng cáo.
  - Nơi lưu: Google Firebase (Firestore, Cloud Functions, Authentication) vùng `asia-southeast1` (Singapore); bản sao trên máy để dùng khi mất mạng, xoá khi đăng xuất; báo lỗi: Firebase Crashlytics (Android), Sentry vùng EU (web); trang web phục vụ qua Cloudflare.
  - Giữ lại và thời hạn: xoá tài khoản thì dữ liệu đang dùng bị xoá ngay, không có trạng thái chờ; bản sao lưu máy chủ (hằng ngày, giữ 14 ngày) nên dữ liệu đã xoá hết hẳn trong tối đa 14 ngày; giữ lại: Giao dịch đã ghi trong Hộ còn người khác (người ghi hiện là "Thành viên cũ"), bản ghi đồng ý, nhật ký thao tác và dấu đã xoá (chỉ mã tài khoản và thời điểm xoá). Thời hạn giữ bản ghi đồng ý / nhật ký / dấu đã xoá: một đoạn `id="consent-retention"` ghi "đang được xác định cùng người có chuyên môn pháp lý và sẽ được ghi tại đây trước khi OurMoney phát hành trên Google Play", kèm chú thích HTML `<!-- RELEASE-GATE Q7 -->`. Xoá Hộ (Chủ hộ) xoá ngay mọi dữ liệu Hộ.
  - Quyền và cách làm: xuất dữ liệu (Excel, CSV, JSON trong app); rút lại đồng ý (Cài đặt › Giới thiệu & pháp lý › Rút lại đồng ý; rút lại xử lý cốt lõi = xoá tài khoản); xoá tài khoản trong app (Hộ › Cài đặt › Xoá tài khoản) hoặc trên web: link `<a href="/delete-account">` (tương đối, cùng tên miền).
  - Liên hệ: qua email nhà phát triển ghi trên trang Google Play của OurMoney (không tự đặt địa chỉ).
- Mọi chuỗi mới của app qua ARB `vi` + `en`, tiền tố `deleteAccountPage*`, `@key` có mô tả; dùng lại `authContinueWithGoogle`, `authSignIn`, `authForgotPasswordLink`, `deleteUserAccountAction`, `deleteUserAccountNetworkRequired`, `consentPolicyLink`… khi đúng nghĩa. Log và báo lỗi không mang email, tên.
- `docs/firebase-environments.md`: mục mới "Public account deletion page and privacy policy (Story 5.5)": hai URL (`<web origin>/delete-account`, `<web origin>/privacy/`), cách link chính sách được chọn, Google popup cần tên miền trong Authorized domains (workers.dev đã có ở `dev`; `prod` cần tên miền thật — Story 5.6), việc còn mở Q7 trên trang, và khai hai link trong mục An toàn dữ liệu của Google Play ở Story 5.6. Sửa câu "until it is set (Story 5.5 publishes the page)" ở mục Consent cho đúng hành vi mới. `_bmad-output/implementation-artifacts/deferred-work.md`: thêm mục Q7 (thời hạn giữ bằng chứng đồng ý phải ghi vào `web/privacy/index.html` trước phát hành, Story 5.6 kiểm).

**Never:**
- Không tạo tài khoản trên S8; không trạng thái "đang chờ xoá" / "Yêu cầu xoá đã ghi nhận ngày …".
- Không đổi Command `deleteAccount`, Rules, `defineCommand`; không thêm Command mới.
- Không tự đặt thời hạn giữ bằng chứng đồng ý hay email liên hệ; không mô tả tính năng chưa có (ảnh đính kèm, thông báo đẩy, quảng cáo, gói trả phí).
- Không sửa `.github/`, `wrangler.jsonc` (Worker đã phục vụ mọi file trong `build/web`); không ghi `config/app.privacy_policy_url` trên `dev`/`prod`; không deploy; không chọn tên miền `prod`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Mở S8 khi chưa đăng nhập | `/delete-account`, signed out | S8 với Google + form email; không bị đưa về S1; không thanh điều hướng | — |
| Mở S8 khi chưa đồng ý / chưa có Hộ | signed in, chưa có consent hoặc không Hộ | ở lại S8, trạng thái đã đăng nhập; không về S2/S3 | — |
| Xoá từ S8 | đăng nhập email, chạm "Xoá tài khoản", bước 1 → bước 2 → Ok | `deleteAccount` gọi đúng một lần; S8 hiện "Tài khoản này đã được xoá"; web: URL thành `/delete-account/done` trước khi tải lại | — |
| Sai đăng nhập | email/mật khẩu sai hoặc tài khoản đã xoá (email) | "Email hoặc mật khẩu không đúng", ô mật khẩu trống | — |
| Mất mạng khi đăng nhập | offline | "Cần mạng để đăng nhập" + "Thử lại" | Thử lại chạy lại đúng lần đăng nhập |
| Mất mạng khi xoá | Command trả `NetworkRequiredFailure` | ở lại S8 đã đăng nhập, snackbar "Cần mạng để xoá tài khoản." + "Thử lại" | như 5.4 |
| Tài khoản có xác ghi | đăng nhập tài khoản có `users/{uid}.deleted_at` | `_resume` của 5.4 chạy; S8 hiện "Tài khoản này đã được xoá" | lỗi vẫn dọn máy (5.4) |
| Google tạo tài khoản mới | `isNewUser == true` | `deleteAccount({})` gọi ngay, không hộp thoại; "Tài khoản này đã được xoá" | lỗi: ở lại trạng thái đã đăng nhập + snackbar (mạng: "Thử lại") |
| Mở `/delete-account/done` | signed out | "Tài khoản này đã được xoá" | — |
| Mở `/delete-account/done` | signed in | trạng thái đã đăng nhập (nút Xoá) | — |
| Link chính sách | `privacy_policy_url` có / không, web / Android dev / Android prod không `WEB_ORIGIN` | URL cấu hình / `<origin>/privacy/` / `https://ourmoney-dev.minhvuongpham025.workers.dev/privacy/` / `null` → "Chưa mở được chính sách bảo mật" | — |

</intent-contract>

## Code Map

- `lib/app/router.dart` -- `AppRoutes` L55 (thêm hai đường), `appRoutes()` L352 (route gốc mới, cạnh `AppRoutes.join`), `authRedirect` L621 (nhánh S8 ngay sau `signingOut` L629; cập nhật doc comment), `isJoinPath` L685 (mẫu cho `isDeleteAccountPath`). Test: `test/app/auth_redirect_test.dart`; `test/app/invite_link_origin_test.dart` (mẫu test origin).
- `lib/presentation/auth/sign_in_screen.dart` (mẫu nút Google, `ButtonLabel`, `AuthErrorBanner` + `controller.retry`), `email_sign_in_screen.dart` (form email: `EmailField`, `PasswordField`, `looksLikeEmail`, `_afterAttempt` xoá mật khẩu, `AutofillGroup`), `auth_page.dart` (`AuthPage`, `authContentMaxWidth`), `auth_error_banner.dart` (`authErrorMessage`).
- `lib/presentation/auth/sign_in_controller.dart` -- `SignInState` (thêm `createdAccount`, giữ khi `setSharedDevice`/`clearError`), `_run` Ok nhánh L141 (đọc `AuthUser.isNewAccount` của kết quả).
- `lib/domain/auth/auth_user.dart` -- `AuthUser` (thêm `isNewAccount`). `lib/services/impl/firebase/firebase_auth_service.dart` -- `_signIn` L251 (`(await action())` là `UserCredential`), `_toAuthUser` L415. Test adapter: `test/services/firebase/firebase_auth_service_test.dart`.
- `lib/presentation/auth/delete_account_flow.dart` -- `showDeleteAccountFlow` L37 (dùng nguyên; `_report` gọi `signOut.finish()` khi Ok). `account_deletion_controller.dart` -- `AccountDeletionPhase` L96, `deleteAccount` L148, `_resume` L177, `_clean` L191 (phase `cleaning` trước `signOutWithoutSync`, mà trên web tải lại trang).
- `lib/presentation/auth/sign_out_controller.dart` -- `signOutWithoutSync` L102, `finish` L119, `_run` (tải lại trang web bằng `pageReloaderProvider`). `sign_out_dialog.dart` -- `showSignOutDialog` L20.
- `lib/presentation/consent/consent_screen.dart` -- `openPrivacyPolicy` L138 (đổi sang `privacyPolicyUrlProvider`); dùng ở S2 L77 và `settings_screen.dart` L143.
- `lib/app/providers.dart` -- `inviteLinkOrigin` L388 (mẫu origin), `consentStateProvider`, `isWebProvider`, `flavorProvider`, `linkOpenerProvider`, `accountDeletedProvider` L348. `lib/app/flavor.dart` -- `webOriginOf` L83, `devWebOrigin`.
- `web/` -- Flutter chép nguyên thư mục vào `build/web`; `wrangler.jsonc` phục vụ `build/web` với SPA fallback (file có thật thắng fallback; `/privacy` tự chuyển sang `/privacy/`). `web/sw.js` `handleNavigation` L294: tải trang qua mạng trước, offline thì vỏ app — trang chính sách online không bị ảnh hưởng. `test/web/web_shell_test.dart` -- mẫu test đọc file trong `web/`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- `authContinueWithGoogle`, `authSignIn`, `authSignInWithEmail`, `authForgotPasswordLink`, `authNetworkRequired`, `authWrongCredentials`, `consentPolicyLink`, `consentPolicyUnavailable`, `deleteUserAccountAction` L4668, `deleteUserAccountNetworkRequired`; `test/l10n/arb_keys_test.dart`.
- Test support: `test/support/fake_auth_service.dart` (`testUser`, `calls`, kết quả cấu hình — thêm cách trả `AuthUser` có `isNewAccount`), `fake_account_repository.dart` (5.4), `shell_harness.dart`/`fake_*`; mẫu test: `test/presentation/auth/sign_in_screen_test.dart`, `email_screens_test.dart`, `delete_account_flow_test.dart`, `account_deletion_controller_test.dart`; golden mẫu `sign_in_golden_test.dart` (`goldens/windows/`).
- `integration_test/app_test.dart` -- bước cuối 5.4 (rút lại đồng ý + xoá tài khoản, chặn bằng `!kIsWeb && _commandIsLoaded(deleteAccountCommand)`), `_tap`, `_pumpUntilFound`, `takeScreenshot`.
- `docs/firebase-environments.md` -- "Consent (Story 1.6)" L201 (câu `privacy_policy_url` L226), "Invite links (Story 2.3)" L278 (`WEB_ORIGIN`), "Deleting an account (Story 5.4)" (mẫu mục mới).

## Tasks & Acceptance

**Execution:**
- `lib/domain/auth/auth_user.dart`, `lib/services/impl/firebase/firebase_auth_service.dart` -- `isNewAccount` -- S8 biết Google vừa tạo tài khoản.
- `lib/presentation/auth/sign_in_controller.dart` -- `SignInState.createdAccount` -- S8 đọc sau đăng nhập Google.
- `lib/app/flavor.dart`, `lib/app/providers.dart` -- `defaultPrivacyPolicyUrl`, `privacyPolicyUrlProvider` -- link chính sách luôn trỏ tới trang mới khi biết origin.
- `lib/presentation/consent/consent_screen.dart` -- `openPrivacyPolicy` đọc `privacyPolicyUrlProvider` -- S2/S34 trỏ tới trang chính sách.
- `lib/app/router.dart` -- hai đường S8, `isDeleteAccountPath`, nhánh `authRedirect`, route gốc -- S8 công khai, không khung app.
- `lib/presentation/auth/public_delete_account_screen.dart` (mới) -- màn S8 bốn trạng thái, nghe phase xoá, Google tài khoản mới -- AC chính.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi `deleteAccountPage*`.
- `web/privacy/index.html` (mới) -- trang chính sách tối thiểu tiếng Việt.
- `test/support/fake_auth_service.dart` -- cấu hình `isNewAccount` cho Google -- test S8.
- Test Dart: `test/presentation/auth/public_delete_account_screen_test.dart` (mới; mọi hàng Matrix phía app: chưa đăng nhập/đã đăng nhập/chưa đồng ý không bị redirect qua `pumpShell` hoặc router thật, xoá → "đã xoá" và `routeInformationUpdated` chỉ trên web, sai đăng nhập, mất mạng + Thử lại, xác ghi tự tiếp tục, Google tài khoản mới, `/done` hai trạng thái, 200% chữ ở 360 px không tràn), `test/app/auth_redirect_test.dart` (`authRedirect` cho S8 ở mọi trạng thái), `test/presentation/auth/sign_in_screen_test.dart` (`createdAccount` qua controller), `test/services/firebase/firebase_auth_service_test.dart` (`isNewAccount` từ `additionalUserInfo`), test `privacyPolicyUrlProvider`/`defaultPrivacyPolicyUrl` (cấu hình thắng; web origin; dev; prod `null`), `consent_screen_test.dart`/`settings_screen_test.dart` (link mở URL mặc định khi không có cấu hình), `test/web/privacy_page_test.dart` (mới: `lang="vi"`, không `<script`, không URL `http(s)://` tài nguyên ngoài trong `src=`/`<link href=`, có `asia-southeast1`, `14 ngày`, `href="/delete-account"`, `id="consent-retention"`, `RELEASE-GATE Q7`, `viewport`). Golden Windows mới cho S8 chưa đăng nhập (`goldens/windows/public_delete_account_compact.png`) theo mẫu `sign_in_golden_test.dart`.
- `integration_test/app_test.dart` -- sau bước cuối hiện có: đi tới `/delete-account` bằng router của app, screenshot S8; nếu đang ở trạng thái chưa đăng nhập (Android sau bước xoá 5.4) thì đăng nhập email bằng tài khoản vừa xoá → thấy "Email hoặc mật khẩu không đúng", screenshot; nếu đã đăng nhập (web) thì thấy nút `public-delete-account-start`, screenshot, không xoá.
- `docs/firebase-environments.md`, `_bmad-output/implementation-artifacts/deferred-work.md` -- như Always.

**Acceptance Criteria:**
- Given bản web ở `/delete-account`, when mở khi chưa đăng nhập hay đã đăng nhập mà chưa đồng ý / chưa có Hộ, then thấy S8 một trang không thanh điều hướng, đăng nhập Google/email ngay trên trang, rồi "Xoá tài khoản" mở đúng hai bước S37 và gọi `deleteAccount`.
- Given S8 đang mở, when việc xoá xong (từ nút "Xoá tài khoản", từ tài khoản có xác ghi, hoặc Google vừa tạo tài khoản mới), then S8 hiện "Tài khoản này đã được xoá", trên web lần tải lại mở `/delete-account/done` với cùng thông báo; không có trạng thái "đang chờ xoá".
- Given `web/privacy/index.html`, when `flutter build web` chép nó vào `build/web` và Worker phục vụ ở `/privacy/`, then trang có đủ mục chính sách nêu ở Always, link tới `/delete-account`, và đoạn `consent-retention` đánh dấu Q7 chờ chốt trước phát hành.
- Given S2 hoặc S34 khi `config/app.privacy_policy_url` chưa đặt, when chạm link chính sách trên web hoặc Android `dev`, then mở `<origin>/privacy/`.
- Given toàn bộ thay đổi, when chạy kiểm tra như CI (batch mode), then format, analyze, check_imports và các test Dart đã đổi/mới đều qua.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 32 findings — high 0, medium 4, low 27, false 1, maybe-false 0
- findings:
  - `[medium]` `[patch]` (Blind) Service worker trả vỏ app khi tải `/privacy/` offline hoặc mạng chậm quá 3 giây (link chính sách trong app mở đúng URL này cùng origin) — Vá: `web/sw.js` để mọi lần tải trang dưới `/privacy` đi thẳng ra mạng, không bao giờ dùng vỏ app; thêm test node.
  - `[low]` `[reject]` (Blind) S8 khi chưa đăng nhập bỏ qua `config/app.privacy_policy_url` — Rules chỉ cho người đã đăng nhập đọc `config/app`; trang mặc định chính là trang chính sách cạnh S8, chỉ lệch khi ai đó đặt URL khác; sửa cần nguồn cấu hình công khai mới.
  - `[low]` `[patch]` (Blind) Trạng thái "đã xoá" là ngõ cụt, mở thẳng `/delete-account/done` cũng thấy "đã xoá" — Vá: nút "Xoá một tài khoản khác" (khi không ai đăng nhập) về `/delete-account` và bỏ cờ đã xoá; test widget.
  - `[low]` `[reject]` (Blind) "Quên mật khẩu?" rời S8, đặt lại xong về S1 — người dùng quay lại bằng nút Back hay mở lại link S8; mang đích quay lại qua luồng đặt lại cần tham số mới ở màn S1/đặt lại.
  - `[low]` `[patch]` (Blind) Câu "không bao giờ để lại tài khoản Google mới" nói quá: xoá ngay thất bại thì tài khoản mới còn — Vá: sửa chú thích lớp và docs: xoá ngay; lỗi thì vẫn đăng nhập trên S8 với thông báo (mạng: "Thử lại") và nút "Xoá tài khoản".
  - `[low]` `[patch]` (Blind) Câu "Dữ liệu đang dùng đã bị xoá" trái với phần giữ lại của chính sách — Vá: `deleteAccountPageDeletedBody` nêu ngoại lệ (Giao dịch ở Hộ còn người khác, bản ghi đồng ý, nhật ký thao tác) và sao lưu ≤ 14 ngày.
  - `[medium]` `[patch]` (Blind) Trang chính sách không nêu bên kiểm soát dữ liệu và đầu mối liên hệ riêng tư mà Google Play đòi — không được tự đặt tên/email (việc của Vuong) — Vá: dấu `RELEASE-GATE contact` cạnh mục Liên hệ, mục deferred-work cho Story 5.6, dòng docs, test kiểm dấu.
  - `[medium]` `[patch]` (Blind) Chính sách thiếu bên xử lý: Google Analytics for Firebase, Firebase App Check (reCAPTCHA Enterprise / Play Integrity), đăng nhập Google — Vá: thêm vào mục dữ liệu/nơi lưu; test kiểm "Google Analytics", "App Check".
  - `[low]` `[reject]` (Blind) Phiên bản điều khoản/ngày trên trang không gắn với `config/app.policy_version`; test ghim ngày — tăng `policy_version` là việc tay của Vuong đi cùng việc sửa trang; không có cách kiểm tĩnh giá trị trong console.
  - `[low]` `[patch]` (Blind) Bản `prod` Android không có link chính sách và không có cổng phát hành ghi lại — Vá: mục deferred-work (Story 5.6: tên miền + `WEB_ORIGIN` hoặc `config/app.privacy_policy_url` trên prod) và sửa câu docs.
  - `[low]` `[patch]` (Blind) Test địa chỉ web chỉ ghi lần gọi có `/done`, không bắt được việc router báo lại `/delete-account` — Vá: test ghi mọi lần `routeInformationUpdated`, kiểm lần cuối trước khi tải lại là `/delete-account/done`.
  - `[low]` `[patch]` (Blind) Không có automation test xoá thành công từ S8 — Vá: `_publicDeletePage` tạo tài khoản email mới qua Auth Emulator REST, đăng nhập trên S8, qua hai bước, thấy thông báo đã xoá (khi Command đã nạp); chỉ kiểm bằng `flutter analyze` (batch mode).
  - `[low]` `[patch]` (Blind) Chính sách ghi hai đường khác nhau tới cùng màn Cài đặt — Vá: "Hộ › Cài đặt › Giới thiệu & pháp lý › Rút lại đồng ý".
  - `[low]` `[reject]` (Blind) Test màu chỉ kiểm 3/6 màu; golden chỉ trạng thái chưa đăng nhập — lệch màu trang tĩnh không gây hại cho người dùng; các trạng thái khác đã có test widget.
  - `[low]` `[reject]` (Blind) Người dùng tiếng Anh nhận chính sách chỉ tiếng Việt — CR-2 của PRD đặt bản song ngữ ở P2, bản tối thiểu tiếng Việt ở P1.
  - `[medium]` `[patch]` (Edge) SW trả vỏ app cho `/privacy/` — cùng gốc dòng Blind đầu; cùng bản vá.
  - `[low]` `[patch]` (Edge) `/delete-account/done` mở thẳng nói "đã xoá" và không có đường đăng nhập — cùng gốc dòng ngõ cụt; cùng bản vá.
  - `[low]` `[patch]` (Edge) Xoá tài khoản Google mới thất bại (không phải mạng) thì tài khoản mới còn — cùng gốc dòng "nói quá"; người dùng vẫn ở S8 đã đăng nhập với nút "Xoá tài khoản"; vá câu chữ.
  - `[low]` `[reject]` (Edge) "Quên mật khẩu?" về S1, ô "Máy dùng chung" được tích sẵn — trùng dòng Blind; ô tích hiện rõ trên S1, không âm thầm.
  - `[low]` `[reject]` (Edge) `signOutWithoutSync` lỗi sau `cleaning` thì URL là `/done` mà vẫn đăng nhập — đăng xuất Firebase là thao tác cục bộ, hiếm lỗi (đã bác ở 5.4); tải lại khi vẫn đăng nhập thì `_resume` của 5.4 làm tiếp và dọn máy.
  - `[low]` `[reject]` (Edge) `WEB_ORIGIN` là http hoặc có tiền tố đường dẫn — giá trị do chính dự án đặt lúc build; origin theo nghĩa không có đường dẫn.
  - `[low]` `[patch]` (Edge, claim) E2E web không bao giờ thấy S8 đã đăng nhập như spec nói — cùng gốc dòng automation test; bản vá xoá từ S8 khi chưa đăng nhập chạy cả web khi Command đã nạp.
  - `[low]` `[patch]` (Edge, claim) Docs nói tài khoản Google mới không bao giờ còn lại — cùng gốc dòng "nói quá"; cùng bản vá câu chữ.
  - `[low]` `[patch]` (Verification) Không test nào phủ Google lỗi rồi "Thử lại" tạo tài khoản mới (nhánh `_retry` → `_afterGoogle`) — Vá: test mới trong nhóm "a Google sign-in that creates an account".
  - `[low]` `[reject]` (Intent) Tài khoản email đã xoá thấy "Email hoặc mật khẩu không đúng" thay vì "Tài khoản này đã được xoá" — phân biệt được thì phải lộ email nào có tài khoản (S1 cố ý không lộ); Google và xác ghi đều ra "đã xoá".
  - `[low]` `[reject]` (Intent) Xoá tài khoản Google mới để lại xác ghi và dòng audit cho người chưa từng dùng — xác ghi chỉ có uid và thời điểm, audit không có dữ liệu cá nhân; `deleteAccount` không cần document user (mọi Command khác chạy với user chưa có document).
  - `[low]` `[patch]` (Intent) Không automation test nào xoá từ S8 trên Emulator — cùng gốc dòng automation test; cùng bản vá.
  - `[low]` `[reject]` (Intent) "Quên mật khẩu?" ra khỏi "một trang" — trùng dòng Blind tương ứng.
  - `[low]` `[reject]` (Intent) Không test nào kiểm URL được phục vụ thật — Worker và SPA fallback không đổi; file trong `web/` được `flutter build web` chép nguyên; kiểm bằng tay ở Verification.
  - `[low]` `[patch]` (Intent) S2 trên `prod` Android vẫn "chưa mở được" — cùng gốc dòng cổng phát hành `prod`; cùng bản vá docs/deferred-work.
  - `[false]` `[reject]` (Intent) Q7 lẽ ra phải chặn story — AC tự ghi "(Deferred, Q7)" và "trước khi phát hành" (Story 5.6); trang có dấu `RELEASE-GATE Q7`.
  - `[low]` `[reject]` (Intent) `isNewAccount` chỉ được test bằng mock — Google sign-in không chạy được trên Auth Emulator; adapter được test với `UserCredential` giả có `additionalUserInfo`.

### 2026-12-04 — Review pass (follow-up)
- verdicts: 37 findings — high 0, medium 1, low 26, false 10, maybe-false 0
- findings:
  - `[low]` `[reject]` (Blind) Chọn nhầm tài khoản Google chưa từng dùng OurMoney thì thấy "Tài khoản này đã được xoá" — Intent ghi đúng hành vi này cho tài khoản "chưa từng dùng OurMoney"; tài khoản vừa tạo thật sự đã bị xoá, tài khoản thật không bị đụng.
  - `[low]` `[reject]` (Blind) Ai mở `/delete-account/done` khi chưa đăng nhập cũng thấy "đã xoá" — hàng I/O của intent quy định đúng như vậy; lượt trước đã thêm "Xoá một tài khoản khác" để thoát.
  - `[low]` `[reject]` (Blind) "Quên mật khẩu?" không quay lại S8 — carried: trùng dòng "Quên mật khẩu? rời S8, đặt lại xong về S1" lượt trước; code không đổi.
  - `[medium]` `[patch]` (Blind) Trước khi đăng nhập, S8 không nêu các bước, dữ liệu bị xoá / được giữ và thời hạn mà Google Play đòi ở trang xoá tài khoản — Vá: dưới câu giới thiệu (mọi trạng thái trừ "đã xoá") thêm `deleteAccountPageHowTo` (các bước, xoá ngay, Hộ chỉ có mình bạn, sao lưu ≤ 14 ngày) và dùng lại `deleteUserAccountDeletedBody`, `deleteUserAccountKeptBody`; test widget kiểm ba đoạn; golden Windows cập nhật.
  - `[low]` `[reject]` (Blind) Phiên bản điều khoản và ngày trên trang viết cứng — carried: trùng dòng "Phiên bản điều khoản/ngày trên trang không gắn với `config/app.policy_version`" lượt trước.
  - `[low]` `[patch]` (Blind) Chính sách không nói ai xem được dữ liệu — Vá: mục "Hộ và Thành viên" thêm: sổ chung được Thành viên xem theo vai trò; Quỹ riêng và Giao dịch trong đó chỉ mình bạn xem, kể cả Chủ hộ; test kiểm câu.
  - `[false]` `[reject]` (Blind) Lời hứa bản song ngữ không có ai theo dõi — PRD CR-2 xếp "Bản đầy đủ song ngữ trên website: P2".
  - `[low]` `[reject]` (Blind) URL `http://` cấu hình sai bị lặng lẽ thay bằng trang mặc định; S8 chưa đăng nhập luôn dùng mặc định — người dùng vẫn mở được chính sách thật của app thay vì thông báo lỗi; nửa S8 chưa đăng nhập là carried (lượt trước bác).
  - `[low]` `[reject]` (Blind) Xoá tài khoản Google mới chạy cả Command (xác ghi, audit); lỗi không phải mạng thì tài khoản mới còn — carried: hai dòng tương ứng lượt trước (bác xác ghi/audit; vá câu chữ, nút "Xoá tài khoản" vẫn dùng được).
  - `[low]` `[reject]` (Blind) Test web của `privacyPolicyUrlProvider` tự override origin, tham số `isWeb` không có tác dụng — nhánh web của `inviteLinkOrigin` đã có `test/app/invite_link_origin_test.dart`; provider chỉ ghép hai nguồn, test không che lỗi nào.
  - `[low]` `[reject]` (Blind) Không có test xoá từ S8 khi là Chủ hộ Hộ có người khác, hay automation cho Google tự xoá — `accountDeletionPreview` (`account_deletion_controller.dart:69`) chỉ phụ thuộc đăng nhập và provider Hộ, không phụ thuộc khung app; luồng S37 cho Chủ hộ đã có `delete_account_flow_test.dart` (5.4); Google không chạy trên Auth Emulator (carried).
  - `[low]` `[reject]` (Blind) Golden mỏng (chỉ chưa đăng nhập, Windows) — carried: trùng dòng "golden chỉ trạng thái chưa đăng nhập"; golden Linux là việc của epic QA (batch).
  - `[low]` `[reject]` (Blind) `defaultPrivacyPolicyUrl` dùng đường tuyệt đối còn `sw.js` dùng đường tương đối, lệch khi `--base-href` không phải gốc — app phục vụ ở gốc tên miền; giả định chưa xảy ra.
  - `[low]` `[reject]` (Blind) `isNewAccount` nằm trong `==`/`hashCode` của `AuthUser` — intent quy định đúng như vậy.
  - `[low]` `[patch]` (Blind) Chính sách thiếu IP, thiết bị/trình duyệt, thời điểm tạo tài khoản/đăng nhập; không có câu về trẻ em — Vá: thêm mục "Dữ liệu kỹ thuật khi kết nối"; test kiểm "địa chỉ IP". Câu về trẻ em: không vá — là quyết định chính sách của Vuong (Story 5.6, đối tượng người dùng trên Play).
  - `[low]` `[patch]` (Blind) Câu tiếng Anh `deleteAccountPageDeletedBody` "households others stay in" khó đọc — Vá: "households that still have other members".
  - `[false]` `[reject]` (Blind) Hai ảnh `35b-…` (signed-in, wrong) làm GIF nhập nhằng — hai nhánh loại trừ nhau (nhánh đã đăng nhập `return` trước nhánh sai đăng nhập), một lần chạy chỉ có một ảnh `35b`.
  - `[low]` `[reject]` (Blind) S8 không đặt tiêu đề tab — tab vẫn mang tên app OurMoney; tác hại không đáng kể, sửa cần thêm widget.
  - `[low]` `[reject]` (Edge) "Quên mật khẩu?" về S1 — carried, như trên.
  - `[low]` `[reject]` (Edge) `signOutWithoutSync` lỗi sau `cleaning`: báo đã xoá mà vẫn đăng nhập, URL kẹt `/done` — carried: trùng dòng Edge lượt trước.
  - `[low]` `[reject]` (Edge) S8 chưa đăng nhập không dùng URL cấu hình — carried: trùng dòng Blind lượt trước.
  - `[low]` `[reject]` (Edge, claim) E2E web không bao giờ thấy S8 đã đăng nhập như Tasks nói — trên web Firestore đã terminate tới lần tải lại nên test không đăng nhập lại được (`integration_test/app_test.dart:1126`); code đúng với doc comment, chỉ bản ghi spec lệch; sửa là sửa spec (bị loại). Auto Run Result lượt này ghi đúng phạm vi.
  - `[low]` `[reject]` (Verification, other) Bản ghi spec nói bước xoá từ S8 chạy cả web — cùng gốc dòng trên; `canDeleteAccount` luôn `false` trên web; sửa là sửa spec (bị loại); ghi đúng ở Auto Run Result lượt này.
  - `[false]` `[reject]` (Intent) Câu "đã xoá" thêm phần ngoại lệ so với câu chữ của intent — thêm đúng sự thật (vá lượt trước), không có hậu quả xấu.
  - `[false]` `[reject]` (Intent) Nút "Xoá một tài khoản khác" so với "Không nút xoá" — nút chỉ mở lại form đăng nhập, không xoá gì.
  - `[false]` `[reject]` (Intent) Trang chính sách thêm App Check, Analytics, đăng nhập Google — đều có thật trong repo (`firebase_backend_initializer.dart`, `firebase_analytics`).
  - `[false]` `[reject]` (Intent) Dấu `RELEASE-GATE contact` và ba mục deferred-work — không có hậu quả xấu; ghi lại việc của Vuong trước phát hành.
  - `[false]` `[reject]` (Intent) `web/sw.js` đổi ngoài intent — cần để `/privacy/` không bị trả vỏ app (vá lượt trước).
  - `[false]` `[reject]` (Intent) Đường "Hộ › Cài đặt › …" khác câu chữ intent — đúng đường thật trong app (vá lượt trước).
  - `[low]` `[reject]` (Intent) URL `http` cấu hình giờ rơi về trang mặc định thay vì báo lỗi — cùng dòng Blind tương ứng.
  - `[false]` `[reject]` (Intent) Luồng trạng thái đăng nhập lỗi coi như chưa đăng nhập — người dùng vẫn đăng nhập được, không kẹt vòng tiến độ.
  - `[low]` `[reject]` (Intent) Đổi địa chỉ `/done` và tải lại chưa test trong trình duyệt thật — cùng gốc dòng E2E web; web không đăng nhập lại được sau terminate.
  - `[low]` `[reject]` (Intent) Google tạo tài khoản mới không có integration test — carried: trùng dòng "`isNewAccount` chỉ được test bằng mock".
  - `[low]` `[reject]` (Intent) Tài khoản có xác ghi chỉ có test widget — `_resume` là code 5.4 có test riêng; integration cần helper gieo xác ghi mới.
  - `[low]` `[reject]` (Intent) Link chính sách trên web chỉ test qua override — cùng dòng Blind tương ứng.
  - `[low]` `[reject]` (Intent) Trang `/privacy/` không được kiểm ở `build/web`/HTTP — carried: trùng dòng "Không test nào kiểm URL được phục vụ thật".
  - `[false]` `[reject]` (Intent) Thiếu golden Linux — batch mode giao golden Linux cho bước epic QA.

## Design Notes

- **S8 là route Flutter, không phải trang JS riêng:** dùng lại đăng nhập, App Check, ARB, hai bước S37 và Command của 5.4 mà không chép cấu hình Firebase sang một trang khác; cùng Worker nên cùng tên miền (CR-10). Trang chính sách thì tĩnh: tải nhanh, không cần JS, người duyệt Google Play đọc được.
- **Vì sao không `context.go` sang `/done`:** khi phase vào `cleaning`, hộp thoại bước 2 của `showDeleteAccountFlow` còn mở; `go` thay trang sẽ bỏ hộp thoại, `_report` không chạy và `SignOutController` kẹt ở `signingOut` (Android/test). Cờ trong state + `routeInformationUpdated(replace: true)` chỉ đổi URL trình duyệt, nên lần tải lại của `signOutWithoutSync` mở `/done`.
- **Tài khoản đã xoá:** email đã xoá không phân biệt được với sai mật khẩu (Firebase không nói, và S1 cố ý không lộ email có tồn tại) → "Email hoặc mật khẩu không đúng". Google đã xoá thì Firebase tạo tài khoản mới; S8 xoá ngay tài khoản đó nên trang không bao giờ để lại tài khoản mới và người dùng thấy "Tài khoản này đã được xoá".
- **Máy dùng chung trên S8 (web):** người dùng có thể ở máy mượn; phiên trong bộ nhớ và cache Firestore trong bộ nhớ, đóng tab là hết.
- **Q7:** thời hạn giữ bằng chứng đồng ý chưa được chốt (PRD Q7, chỉ chủ sản phẩm + pháp lý quyết); trang ghi rõ đang xác định, có dấu `RELEASE-GATE Q7` để Story 5.6 kiểm trước phát hành. Không phải việc chặn story này.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed <các file .dart đã đổi>` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test <các file test Dart đã đổi/mới> test/l10n test/web` -- expected: qua
- `flutter test --update-goldens test/presentation/auth/<file golden S8>` -- chỉ golden Windows
- `flutter test` (full), `npm --prefix functions test`, `npm --prefix test/rules test` -- deferred: script batch chạy ngay sau phiên
- `flutter test integration_test --flavor dev` (Android) và web `flutter drive` -- deferred to epic QA (batch mode: chỉ kiểm bằng `flutter analyze`)

**Manual checks (if no CLI):**
- Sau `flutter build web --dart-define=FLAVOR=dev`: `build/web/privacy/index.html` tồn tại.

## Auto Run Result

Status: done

**Tóm tắt:** Story 5.5 — Trang xoá tài khoản công khai (S8) và chính sách bảo mật tối thiểu.
- **S8** là route của bản web Flutter (`/delete-account`, `/delete-account/done`), ngoài khung điều hướng và ngoài mọi redirect đăng nhập / đồng ý / Hộ. Chưa đăng nhập: "Tiếp tục với Google" và form email ngay trên trang (không tạo tài khoản; trên web phiên chỉ trong bộ nhớ). Đã đăng nhập: "Xoá tài khoản" mở đúng hai bước S37 của 5.4 và gọi `deleteAccount`; "Dùng tài khoản khác" qua S36. Xoá xong (từ S8, từ tài khoản có xác ghi, hoặc Google vừa tạo tài khoản mới — bị xoá ngay) thì hiện "Tài khoản này đã được xoá"; trên web địa chỉ đổi sang `/delete-account/done` (không điều hướng) nên lần tải lại vẫn hiện thông báo; có nút "Xoá một tài khoản khác". Lỗi: sai đăng nhập, "Cần mạng để đăng nhập" + Thử lại, "Cần mạng để xoá tài khoản." + Thử lại. Không có trạng thái "đang chờ xoá".
- **Chính sách:** `web/privacy/index.html` tĩnh tiếng Việt (Worker phục vụ ở `/privacy/`, service worker không bao giờ trả vỏ app cho đường này): dữ liệu nhạy cảm, mục đích, nơi lưu `asia-southeast1`, bên xử lý (Crashlytics, Sentry EU, Google Analytics for Firebase, App Check, Cloudflare), giữ lại và sao lưu ≤ 14 ngày, quyền và cách xoá kèm link S8. Hai dấu `RELEASE-GATE` (Q7 thời hạn giữ bằng chứng đồng ý; tên và email liên hệ riêng tư) chờ Vuong trước phát hành (Story 5.6).
- **Link chính sách** ở S2/S34/S8: `config/app.privacy_policy_url` nếu có, không thì `<web origin>/privacy/`.

**File thay đổi (so với baseline):**
- `lib/app/router.dart` — hai đường S8, `isDeleteAccountPath`, bỏ qua redirect.
- `lib/presentation/auth/public_delete_account_screen.dart` (mới) — màn S8.
- `lib/domain/auth/auth_user.dart`, `lib/services/impl/firebase/firebase_auth_service.dart`, `lib/presentation/auth/sign_in_controller.dart` — `isNewAccount` / `createdAccount`.
- `lib/app/flavor.dart`, `lib/app/providers.dart`, `lib/presentation/consent/consent_screen.dart` — `defaultPrivacyPolicyUrl`, `privacyPolicyUrlProvider`, `openPrivacyPolicy` dùng nó.
- `lib/l10n/app_vi.arb`, `app_en.arb` — chuỗi `deleteAccountPage*`.
- `web/privacy/index.html` (mới), `web/sw.js` — trang chính sách, loại `/privacy` khỏi vỏ app.
- `docs/firebase-environments.md`, `_bmad-output/implementation-artifacts/deferred-work.md` — mục Story 5.5, các cổng phát hành (Q7, liên hệ, link chính sách trên `prod` Android).
- Test: `test/presentation/auth/public_delete_account_screen_test.dart`, `public_delete_account_golden_test.dart` (+ golden Windows `public_delete_account_compact.png`), `test/app/privacy_policy_url_test.dart`, `test/web/privacy_page_test.dart` (mới); `auth_redirect_test.dart`, `sign_in_screen_test.dart`, `firebase_auth_service_test.dart`, `consent_screen_test.dart`, `settings_screen_test.dart`, `test/web/service_worker.test.mjs`, `test/support/{auth_harness,fake_auth_service}.dart`; `integration_test/app_test.dart` (bước S8: sai đăng nhập với tài khoản đã xoá, rồi tạo tài khoản mới trên Auth Emulator và xoá nó từ S8).

**Review:** 32 phát hiện (high 0, medium 4, low 27, false 1, maybe-false 0).
- Đã vá (11 mục, 3 nhóm medium + 8 low): service worker trả vỏ app cho `/privacy/`; thiếu đầu mối liên hệ (dấu `RELEASE-GATE contact`); thiếu bên xử lý trong chính sách; ngõ cụt ở trạng thái đã xoá; câu "đã xoá" thiếu ngoại lệ; câu "không bao giờ để lại tài khoản" nói quá; cổng phát hành link chính sách `prod` Android; test địa chỉ web ghi mọi lần cập nhật; test Google "Thử lại" tạo tài khoản; automation test xoá từ S8; đường Cài đặt trong chính sách.
- Hoãn: không có.
- Bác: 1 false (Q7 lẽ ra phải chặn — AC tự ghi Deferred) và các low lý do ở Review Triage Log (link cấu hình khi chưa đăng nhập, "Quên mật khẩu?" về S1, phiên bản điều khoản trên trang, test màu/golden, chính sách song ngữ là P2, đăng xuất lỗi sau xoá, `WEB_ORIGIN` http, email đã xoá không phân biệt được, xác ghi cho tài khoản Google mới, URL phục vụ thật, `isNewAccount` chỉ test bằng mock).

**Khuyến nghị review tiếp:** `true` — lượt đầu vá 3 nhóm medium (high 0, medium 3, low 8). Rủi ro chưa kiểm: loại `/privacy` khỏi service worker chỉ được test bằng node, chưa thử trong trình duyệt thật; bước automation xoá tài khoản từ S8 (Android/web, Emulator) chưa chạy (batch mode).

**Kiểm tra đã chạy (batch mode, sau bản vá):**
- `dart format --set-exit-if-changed` trên 20 file Dart đã đổi — 0 đổi; `flutter analyze` — No issues found; `dart run tool/check_imports.dart` — OK.
- `flutter test test/app test/web test/l10n test/presentation/auth test/presentation/consent test/presentation/settings test/services/firebase test/domain/auth` — 521 qua (1 bỏ qua có sẵn: `current_flavor_test` cần dart-define); gồm `node --test test/web/service_worker.test.mjs` qua `web_shell_test.dart`.
- Golden Windows: thêm `public_delete_account_compact.png`.
- Không chạy (batch mode): full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script chạy ngay sau phiên); automation test Android/web (deferred to epic QA, chỉ `flutter analyze`); golden Linux cho `public_delete_account_compact.png` (epic QA tạo).

**Rủi ro còn lại:**
- **Cần Vuong trước phát hành (Story 5.6, không chặn story này):** chốt thời hạn giữ bằng chứng đồng ý / nhật ký / dấu đã xoá (Q7) và tên + email liên hệ riêng tư rồi ghi vào `web/privacy/index.html`; chọn tên miền `prod` (Worker `prod`, Authorized domains cho popup Google, `WEB_ORIGIN` hoặc `config/app.privacy_policy_url` trên `prod`); khai link S8 và link chính sách ở mục An toàn dữ liệu của Google Play.
- Email đã xoá chỉ thấy "Email hoặc mật khẩu không đúng" (không lộ email có tồn tại).
- Google sign-in trên S8 tạo rồi xoá ngay tài khoản mới; nếu lần xoá đó lỗi và người dùng đóng tab, tài khoản Auth mới còn lại cho tới khi họ quay lại xoá.
- Chưa deploy; chỉ có Worker `dev` (CD sau khi merge sẽ đưa trang lên `dev`).

### Lượt review tiếp (follow-up), 2026-12-04

**Thay đổi:** S8 nêu ngay dưới câu giới thiệu (trước khi đăng nhập) các bước xoá, dữ liệu bị xoá, dữ liệu được giữ và hạn sao lưu ≤ 14 ngày, như Google Play đòi ở trang xoá tài khoản; chính sách bảo mật thêm ai xem được dữ liệu (sổ chung theo vai trò, Quỹ riêng chỉ mình bạn) và dữ liệu kỹ thuật khi kết nối (IP, thiết bị/trình duyệt, thời điểm tạo tài khoản và đăng nhập gần nhất); sửa câu tiếng Anh `deleteAccountPageDeletedBody`.

**File thay đổi:**
- `lib/presentation/auth/public_delete_account_screen.dart` — ba đoạn "cách xoá / bị xoá / giữ lại" dưới câu giới thiệu.
- `lib/l10n/app_vi.arb`, `app_en.arb` — `deleteAccountPageHowTo` mới; sửa câu tiếng Anh `deleteAccountPageDeletedBody`.
- `web/privacy/index.html` — ai xem được dữ liệu; dữ liệu kỹ thuật khi kết nối.
- `test/presentation/auth/public_delete_account_screen_test.dart`, `test/web/privacy_page_test.dart` — kiểm các đoạn mới; `test/presentation/auth/goldens/windows/public_delete_account_compact.png` cập nhật.

**Review:** 37 phát hiện (high 0, medium 1, low 26, false 10, maybe-false 0). Đã vá 4 (medium 1, low 3). Hoãn: không có. Bác: 10 false và 23 low, lý do ở Review Triage Log (nhiều dòng carried từ lượt trước).

**Sửa bản ghi lượt trước:** automation test web chỉ chụp S8 khi chưa đăng nhập; đăng nhập, xoá từ S8 và đổi địa chỉ sang `/delete-account/done` chỉ có ở Android (xoá từ S8) và test widget (đổi địa chỉ, tải lại), vì Firestore web đã terminate tới lần tải lại.

**Khuyến nghị review tiếp:** `false` — lượt follow-up không vá mục high nào (đã vá: medium 1, low 3).

**Kiểm tra đã chạy (batch mode):** `dart format --set-exit-if-changed` trên 3 file Dart đã đổi — 0 đổi; `flutter analyze` — No issues found; `dart run tool/check_imports.dart` — OK; `flutter test --update-goldens test/presentation/auth/public_delete_account_golden_test.dart` (Windows); `flutter test test/presentation/auth/public_delete_account_screen_test.dart test/web test/l10n test/presentation/auth/public_delete_account_golden_test.dart` — qua (gồm 200% chữ ở 360 px cho vi/en). Không chạy: full suites (script chạy sau phiên), automation Android/web (deferred to epic QA), golden Linux (epic QA).

**Rủi ro còn lại:** như lượt trước; thêm: câu về trẻ em / đối tượng người dùng trong chính sách là quyết định của Vuong, cùng mục An toàn dữ liệu trên Play (Story 5.6).
