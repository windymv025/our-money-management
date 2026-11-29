---
title: 'Story 1.7 — Ngôn ngữ, định dạng số và ngày, cỡ chữ, giao diện sáng/tối'
type: 'feature'
created: '2026-11-29'
status: 'blocked'
baseline_revision: '5152968ba985b397b7e9d17bd5294c2fb1eb6dc3'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/docs/firebase-environments.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Rules `users/{uid}` phải deploy lên `dev` trước khi cài đặt lưu được trên bản `dev`.
    evidence: |-
      CD chỉ đưa bản web lên Cloudflare, không `firebase deploy`. Trên `dev`, Rules hiện tại không có `match /users/{uid}` (mặc định từ chối): listener đọc `users/{uid}` lỗi `permission-denied` (app theo ngôn ngữ/giao diện thiết bị), mỗi lần đổi ở S34 bị máy chủ từ chối, lựa chọn bật lại và hiện snackbar "Không lưu được cài đặt". Cần Vuong chạy `npx firebase-tools@15.37.0 deploy --only firestore:rules --project dev` (việc "Ask Vuong") trước hoặc ngay khi merge.
    location: >-
      firestore.rules (match /users/{uid})
    severity: medium
---

<intent-contract>

## Intent

**Problem:** App cứng tiếng Việt (`appLocale`), giao diện luôn theo hệ thống, không có cỡ chữ riêng, không có hàm định dạng/đọc số tiền và ngày theo ngôn ngữ; màn Cài đặt (S34) chỉ là trạng thái trống và không vào được từ tab Hộ trên điện thoại (FR-43, FR-44, FR-45, NFR-11, AD-18, UX-DR173/296/299/301/312).

**Approach:** Lưu ba cài đặt của Người dùng ở `users/{uid}` (`locale`, `theme_mode`, `text_scale_percent`), đọc bằng listener Firestore sau đăng nhập; gốc app chọn ngôn ngữ (cài đặt → ngôn ngữ thiết bị vi/en → `vi`), `themeMode` và `textScaler` từ đó. Màn S34 có mục "Ngôn ngữ" và "Hiển thị" (giao diện, cỡ chữ, xem trước); `domain/money/` có `Money`, hàm định dạng và hàm đọc số tiền nhập vào; `domain/period/` có hàm định dạng ngày.

## Boundaries & Constraints

**Always:**
- Ngôn ngữ hiển thị = `locale` trong `users/{uid}` nếu hợp lệ (`vi`|`en`); không có (chưa đăng nhập, đang đọc, lỗi đọc, giá trị lạ) → mã ngôn ngữ đầu tiên trong danh sách ngôn ngữ thiết bị là `vi` hoặc `en`; không có → `vi`. Đổi ngôn ngữ thiết bị khi app đang mở cũng áp ngay. Email xác minh/đặt lại mật khẩu của Firebase Auth đi theo ngôn ngữ hiển thị hiện tại.
- `theme_mode` ∈ `system|light|dark` (thiếu/lạ → `system`). `text_scale_percent` là số nguyên 100–200 (bước 10 từ UI) hoặc `null`/thiếu = theo cỡ chữ hệ thống (mọi nền tảng; trên web "hệ thống" là cỡ chữ trình duyệt). Cỡ chữ áp **một lần** ở gốc: `MaterialApp.builder` thay `textScaler` của `MediaQuery` bằng `TextScaler.linear(p/100)` khi có giá trị; không chỗ nào khác đặt cỡ chữ (giới hạn 1.3× của bottom-nav vẫn giữ).
- Ghi cài đặt: client ghi thẳng `users/{uid}` bằng `set(..., merge: true)` chỉ trường vừa đổi; UI đổi ngay nhờ snapshot cục bộ (không chờ máy chủ). Máy chủ từ chối (vd. `permission-denied`) → snackbar `settingsSaveFailed`, báo `ErrorReporter` một lần với `SaveSettingsFailedError(code)` (chỉ mã, `reason: 'save settings failed'`). Offline → chờ đồng bộ, không báo gì.
- Rules `users/{uid}`: chỉ chính `uid` đó `get`; `create` chỉ với các khoá trong {`locale`,`theme_mode`,`text_scale_percent`}; `update` chỉ khi `affectedKeys()` nằm trong ba khoá đó; mỗi khoá có mặt phải hợp lệ (như trên); doc đã có `deleted_at` → từ chối mọi ghi (spine L125); không `delete`, không `list`. Mỗi rule có test ở `test/rules/`. Sửa `firestore.rules` qua subagent `firebase:firestore-rules-author`.
- Định dạng (Dart thuần, `intl`, không cần khởi tạo dữ liệu locale): `formatMoney(Money, AppLanguage)` — số chữ số lẻ theo tiền tệ (VND 0, USD 2, EUR 2, mã khác 2), ký hiệu riêng của app (`₫`, `US$`, `€`, mã khác = chính mã), âm dùng `−` (U+2212), độc lập với Tiền chính của Hộ. `formatDay(year, month, day, AppLanguage)` — vi `dd/MM/yyyy`, en `MMM d, y` (`DateFormat.yMMMd('en_US')`).
- Đọc số tiền nhập (`parseMoneyInput(text, currency, language) → Result<Money, AmountInputError>`): bỏ khoảng trắng (cả NBSP); cho phép một dấu `-`/`−` ở đầu; VND (0 chữ số lẻ): `.` và `,` đều là phân cách nghìn; tiền tệ có phần lẻ: dấu thập phân vi `,` / en `.`, dấu kia là phân cách nghìn, nhiều hơn một dấu thập phân → `invalid`, quá số chữ số lẻ → `tooManyFractionDigits`; rỗng → `empty`; ký tự khác → `invalid`; |minor| > 2^53−1 → `tooLarge`. `AmountInputError` là enum riêng của domain/money (lý do cụ thể cho ô nhập ở Story 3.7), không phải `Failure`.
- S34 (`/household/settings`): theo khung của `DestinationPage` (top bar có nút quay lại ở compact/medium, tiêu đề trang ở expanded), nội dung cuộn: "Ngôn ngữ" (Tiếng Việt / English, mỗi tên đọc bằng giọng của chính nó qua `Semantics(localeForSubtree)`), "Hiển thị": "Giao diện" (Theo hệ thống / Sáng / Tối), "Cỡ chữ" (công tắc "Theo cỡ chữ của hệ thống" + `Slider` 100–200% bước 10, tắt khi theo hệ thống, ghi khi thả tay), dòng xem trước dùng `formatMoney`/`formatDay`. Hàng chọn theo `picker-sheet` của DESIGN (`rowMinHeight` 56 → `minHeight`, `body-lg`, đã chọn = icon check `primary` + chữ đậm, semantics `inMutuallyExclusiveGroup` + `checked`). Tab Hộ (`/household`) có thêm một hàng "Cài đặt" dưới trạng thái trống dẫn tới S34.
- Chỗ tiếng Anh chưa dịch: bọc bằng `VietnameseOnly` (`Localizations.override` sang `vi`) → hiện chuỗi tiếng Việt và semantics mang `vi`. `arb_keys_test` vẫn buộc `app_en.arb` đủ khoá (không có fallback ngầm của gen-l10n).
- Chuỗi người dùng nhập luôn hiện nguyên văn (không qua ARB); mọi chữ app tạo ra qua ARB `vi`/`en` có mô tả.
- Mọi màn của epic (S1 và ba màn email, S2, splash, khung điều hướng và các đích, S34) không tràn ở 360×800, cỡ chữ 200%, và khi mọi chuỗi ARB dài thêm 40%.

**Never:**
- Không lưu cài đặt trên máy (shared_preferences…); trước đăng nhập luôn theo thiết bị. Router không chờ cài đặt.
- Không làm các mục khác của S34 (Tài khoản/Đăng xuất 1.8, màu Thu/Chi 13.1, màn mở đầu, widget, nhắc…), không làm hub S20 (2.3), không máy tính trong ô số tiền (3.7), không định dạng giờ.
- Không dùng `double` cho tiền; không Command cho cài đặt; không sửa `.github/`, `tool/automation/`, `AGENTS.md`; không `firebase deploy`, không thao tác console; không gọi Firebase thật trong test.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Lần đầu, máy tiếng Anh | thiết bị `[en_US]`, chưa đăng nhập | S1 bằng tiếng Anh | N/A |
| Máy tiếng Pháp | `[fr_FR, de]` / `[fr, en]` | tiếng Việt / tiếng Anh | N/A |
| Đổi ngôn ngữ | S34, chạm "English" | toàn app tiếng Anh ngay, vẫn ở S34, `users/{uid}.locale = 'en'`; máy khác nhận qua listener | máy chủ từ chối → snackbar, báo mã |
| Cài đặt máy khác | snapshot đổi `theme_mode: 'dark'` | giao diện tối ngay | N/A |
| Đọc lỗi / giá trị lạ | stream lỗi, `locale: 'fr'`, `text_scale_percent: 250` | dùng mặc định cho trường đó | Không báo |
| Cỡ chữ | tắt "theo hệ thống", kéo tới 200% | `MediaQuery.textScalerOf` = 2.0 ở mọi màn; bật lại → `null`, theo hệ thống | N/A |
| Định dạng | 20000 VND; 150050 USD; −5000 USD; 2026-11-24 | vi `20.000 ₫`, `1.500,50 US$`, `−50,00 US$`, `24/11/2026`; en `₫20,000`, `US$1,500.50`, `−US$50.00`, `Nov 24, 2026` (`₫`/`US$` sau NBSP ở vi) | N/A |
| Đọc VND | `20.000`, `20,000`, `1.000.000`, `20.000,5` | 20000, 20000, 1000000, 200005 | N/A |
| Đọc USD | vi `1.500,5`; en `1,500.5`; vi `1,505` / en `1.505`; `1,2,3` (vi) | 150050; 150050; `tooManyFractionDigits`; `invalid` | N/A |
| Đọc lỗi | `''`, `'  '`, `'12a'`, `'--5'`, 20 chữ số | `empty`, `empty`, `invalid`, `invalid`, `tooLarge` | N/A |
| Rules | chủ ghi ba khoá hợp lệ / khoá khác / giá trị sai / người khác / có `deleted_at` / xoá | được / từ chối / từ chối / từ chối / từ chối / từ chối | N/A |

</intent-contract>

## Code Map

- `lib/app/app.dart` -- `appLocale` (vi, "tới 1.7"), `appLocalizationsDelegates`, `OurMoneyApp` (`themeMode: ThemeMode.system`, `locale: appLocale`). Đổi `appLocale` → `fallbackLocale` (cập nhật mọi chỗ dùng: `bootstrap.dart:78`, `test/app/bootstrap_test.dart:154,168`, `test/support/auth_harness.dart`, `shell_harness.dart:33`, `theme_harness.dart:47`, `integration_test/app_test.dart:69,94,196,390`).
- `lib/app/providers.dart` -- mẫu provider ném khi chưa override; `consentState` (chỉ subscribe khi có `uid`, `select` uid); `consentCollection` (`ref.listen` + `fireImmediately`) là mẫu cho đồng bộ ngôn ngữ email.
- `lib/app/bootstrap.dart:47-95` -- `ProviderScope(overrides)`; thêm `userSettingsRepositoryProvider` (tạo sau `initializeBackend`), tham số tuỳ chọn `settings:`.
- `lib/app/router.dart:75-125` -- `appRoutes()`; mọi đích con của Hộ dựng `DestinationPage` → `AppDestination.settings` dựng `SettingsScreen`.
- `lib/presentation/shell/destination_page.dart` -- khung đích (top bar/back, lề theo window class, `extendBodyBehindAppBar` + padding `insets`); tách phần khung để S34 và hàng "Cài đặt" của tab Hộ dùng lại (tham số `body` tuỳ chọn, mặc định trạng thái trống).
- `lib/presentation/shell/app_destination.dart:43` -- `settings('/household/settings')`, nhãn `navSettings`; `emptySettings*` giữ nguyên (switch đầy đủ).
- `lib/presentation/shell/app_bottom_nav.dart:251-261` -- tự cap `MediaQuery.textScalerOf` 1.3× và `fitLongestWord`: giữ, chỉ đọc từ gốc.
- `lib/services/auth_service.dart` + `impl/firebase/firebase_auth_service.dart:84,101,245` -- `languageCode` cố định ở constructor, `_setLanguage()` trước gửi email; thêm `void useLanguage(String languageCode)` vào port; `test/support/fake_auth_service.dart` ghi lại.
- `lib/data/firestore/firestore_consent_repository.dart` -- mẫu adapter: SDK lấy lười, hàm thuần top-level đọc dữ liệu (test không cần Firebase), lỗi lạ báo chỉ mã (`RecordConsentFailedError`), không ném.
- `lib/domain/core/result.dart`, `failure.dart` -- `Result/Ok/Err`, `SyncRejectedFailure`. `lib/domain/money/`, `lib/domain/period/` đang trống (`.gitkeep`). `intl 0.20.3`: `NumberFormat.currency(locale:, symbol:, decimalDigits:)` cho vi/en đúng nhóm số (vi `20.000 ₫` có NBSP), nhưng `simpleCurrency` vi cho USD là `$` (không phải `US$`) nên ký hiệu phải là bảng riêng; `DateFormat.yMMMd('en')` ném nếu chưa khởi tạo, `'en_US'` thì không.
- `lib/presentation/consent/consent_screen.dart:37` -- gửi `Localizations.localeOf(context).languageCode` (tự đúng khi đổi ngôn ngữ). `consent_controller.dart` -- mẫu notifier `@riverpod`.
- `lib/presentation/theme/app_typography.dart` (`bodyLg`, `bodyMd`, `labelLg`, `headlineSm`…), `design_tokens.dart` (`AppSpacing`), `app_theme.dart` (`switchTheme`, chưa có `sliderTheme` — DESIGN không có token slider, dùng mặc định từ colorScheme). DESIGN.md: `picker-sheet` L397-414, `toggle-switch` L579-592, quy tắc đã chọn L894, giãn chữ `minHeight` L1012.
- Flutter: `Localizations.override` đặt `localeForSubtree` (localizations.dart:735); `SemanticsData.locale`; `Semantics(localeForSubtree:)`.
- `test/support/auth_harness.dart` -- `pumpAuthApp` có nhánh `MaterialApp.router` riêng cho locale ≠ vi: thay bằng `localesTestValue` + luôn pump `OurMoneyApp`; thêm `settings:` (mặc định fake rỗng). `theme_harness.dart` `setUpTestView` (đặt `textScaleFactorTestValue`). `shell_harness.dart` `pumpShell`.
- `test/l10n/arb_keys_test.dart` -- đòi en == vi. Chỉ ARB có placeholder: `pendingSyncCount` (plural) — helper "+40%" phải giữ placeholder.
- `test/rules/firestore.test.ts` -- mẫu nhóm `consents` (seed bằng Admin, `assertSucceeds/assertFails`).
- `integration_test/app_test.dart:62-340` -- luồng 1.5/1.6 đọc chuỗi vi (`l10n` vi) rồi đi qua khung (ảnh 01–10+); thiết bị Emulator/Chrome CI có thể là `en_US`, nên phải đặt `localesTestValue = [vi_VN]` ở đầu.
- `docs/firebase-environments.md` -- mục Security rules và các mục theo story; thêm "User settings (Story 1.7)".

## Tasks & Acceptance

**Execution:**
- `lib/domain/settings/user_settings.dart` -- `enum AppLanguage {vi, en}` (`code`, `fromCode`), `appLanguageFor({AppLanguage? chosen, required List<String> deviceLanguageCodes})`, `enum ThemePreference {system, light, dark}` (`wireName`, `fromWire`), hằng `minTextScalePercent = 100`, `maxTextScalePercent = 200`, `textScalePercentStep = 10`, `textScalePercentFrom(Object?)`, `UserSettings` (`language?`, `theme`, `textScalePercent?`, `==`, mặc định `UserSettings.defaults`). Dart thuần.
- `lib/domain/settings/user_settings_repository.dart` -- port: `Stream<UserSettings> watch(String uid)` (lỗi đọc = lỗi stream), `saveLanguage/saveTheme/saveTextScale(uid, …) → Future<Result<void, Failure>>` (không ném).
- `lib/data/firestore/firestore_user_settings_repository.dart` -- `users/{uid}`: hằng tên trường, `userSettingsFrom(Map<String,Object?>?)` thuần, `watch` (doc chưa có → mặc định), save `set merge` một trường, lỗi → `SyncRejectedFailure` + `SaveSettingsFailedError(code)` (chỉ mã) tới reporter.
- `lib/domain/money/money.dart` -- `Money` (`minor` int có dấu, `currency` ISO 4217, `==`), `minorDigitsOf(currency)` (VND 0, USD 2, EUR 2, khác 2).
- `lib/domain/money/money_format.dart` -- `currencySymbolOf`, `formatMoney`, `enum AmountInputError`, `parseMoneyInput` theo Boundaries.
- `lib/domain/period/day_format.dart` -- `formatDay(int year, int month, int day, AppLanguage)`.
- `lib/app/providers.dart` (+ `.g.dart` tái tạo) -- `userSettingsRepositoryProvider`, `userSettingsProvider` (keepAlive, `Stream<UserSettings?>`, `null` khi chưa đăng nhập), `deviceLanguagesProvider` (Notifier keepAlive đọc `platformDispatcher.locales`, cập nhật qua `WidgetsBindingObserver.didChangeLocales`), `appLanguageProvider`, `authEmailLanguageProvider` (listen `appLanguageProvider`, gọi `authService.useLanguage`).
- `lib/app/app.dart` -- `fallbackLocale`; `OurMoneyApp` watch `authEmailLanguageProvider`, `locale` từ `appLanguageProvider`, `themeMode` từ cài đặt, `builder` áp `textScaler` theo Boundaries.
- `lib/app/bootstrap.dart` -- override `userSettingsRepositoryProvider` (`FirestoreUserSettingsRepository(reporter:)`), tham số `settings:`; `FirebaseAuthService` không còn nhận ngôn ngữ cố định từ `appLocale`.
- `lib/services/auth_service.dart`, `lib/services/impl/firebase/firebase_auth_service.dart` -- `useLanguage`; `_setLanguage` dùng ngôn ngữ hiện tại (mặc định `vi`).
- `lib/presentation/settings/settings_controller.dart` -- notifier `@riverpod`: `setLanguage`, `setTheme`, `setTextScale(int?)`; lấy `uid` từ `authStateProvider`; trả/phát `Failure?` để màn hiện snackbar.
- `lib/presentation/settings/settings_screen.dart` (+ widget hàng chọn nếu cần trong cùng thư mục) -- S34 theo Boundaries; vùng chạm ≥ 48; `Slider` có `semanticFormatterCallback` ra "150%".
- `lib/presentation/common/vietnamese_only.dart` -- `VietnameseOnly({required Widget child})`.
- `lib/presentation/shell/destination_page.dart`, `lib/app/router.dart` -- S34 ở route settings; hàng "Cài đặt" (icon `settings_outlined`, chevron) ở tab Hộ.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi ở Design Notes, có `@mô tả`.
- `firestore.rules` -- match `users/{uid}` (qua `firebase:firestore-rules-author`), chú thích.
- `test/rules/firestore.test.ts` -- nhóm `users`: mọi dòng Rules của ma trận, kèm chưa đăng nhập, `list`, `update` giữ trường máy chủ khác (seed Admin có `display_name`) chỉ đổi `locale` được, đặt `text_scale_percent: null` được, 99/201/1.5/`'150'` bị từ chối.
- `test/support/fake_user_settings_repository.dart` -- stream điều khiển, save phát ngay giá trị mới, cấu hình lỗi, ghi lại lời gọi; `auth_harness.dart`/`shell_harness.dart`/`app_theme_test` dùng mặc định; `pumpAuthApp(locale:)` đặt `localesTestValue`.
- `test/support/long_text_localizations.dart` -- `AppLocalizations` mà mọi chuỗi dài thêm 40% (giữ placeholder/plural), delegate cho test.
- `test/domain/settings/user_settings_test.dart`, `test/domain/money/money_format_test.dart`, `test/domain/period/day_format_test.dart` -- mọi dòng ma trận (ngôn ngữ, định dạng, đọc), gồm từng ví dụ FR-45, NBSP và U+2212.
- `test/data/firestore/firestore_user_settings_repository_test.dart` -- `userSettingsFrom` (thiếu, lạ, null, hợp lệ), báo lỗi chỉ mã, không gọi Firebase.
- `test/presentation/settings/*_test.dart` -- widget qua `pumpAuthApp`: vào S34 từ tab Hộ (compact) và sidebar (expanded); chọn English → chuỗi en ngay, fake nhận `saveLanguage(en)`; snapshot từ "máy khác" đổi ngôn ngữ/giao diện; Sáng/Tối/Theo hệ thống đổi `Theme.of` brightness; công tắc + slider → `MediaQuery.textScalerOf` ở một màn khác; lưu lỗi → snackbar + báo một lần chỉ mã; semantics checked/locale của tên ngôn ngữ; `VietnameseOnly` dưới en hiện chuỗi vi với `SemanticsData.locale == vi`; golden S34 compact 360×800 sáng (windows + linux như các golden có sẵn); `androidTapTargetGuideline`/`labeledTapTargetGuideline`.
- `test/app/app_locale_test.dart` -- ngôn ngữ thiết bị en / fr / [fr,en] / đổi khi đang mở; cài đặt thắng thiết bị; email: `FakeAuthService.useLanguage` nhận ngôn ngữ hiện tại; `test/app/bootstrap_test.dart` cập nhật.
- `test/presentation/layout_stress_test.dart` -- mỗi màn của epic (S1, ba màn email, S2, splash, mỗi đích của khung, S34; vi và en) ở 360×800, cỡ chữ 200% và chuỗi dài +40%: không exception tràn.
- `integration_test/app_test.dart` -- đặt thiết bị `vi_VN` ở đầu; cuối luồng (khổ điện thoại): tab Hộ → "Cài đặt" (`11-settings`), chọn English → chuỗi en, đọc lại `users/{uid}.locale == 'en'` từ Emulator; chọn Tối → brightness tối (`12-settings-en-dark`); tắt theo hệ thống, kéo slider hết → textScaler 2.0, đọc lại `text_scale_percent == 200` (`13-text-200`).
- `docs/firebase-environments.md` -- mục "User settings (Story 1.7)": trường, quyền, ghi offline, Rules phải deploy lên `dev` (việc của Vuong) trước khi cài đặt lưu được trên `dev`.

**Acceptance Criteria:**
- Given thiết bị tiếng Anh và chưa đăng nhập, when mở app, then S1 hiện tiếng Anh; thiết bị ngôn ngữ khác → tiếng Việt.
- Given đã đăng nhập ở S34, when chọn English, Tối và cỡ chữ 200%, then app đổi ngay không đăng nhập lại, `users/{uid}` lưu `locale: 'en'`, `theme_mode: 'dark'`, `text_scale_percent: 200` (automation Android + web trên Emulator, có ảnh), và một snapshot mới từ máy khác làm app đổi theo.
- Given `npm --prefix test/rules test` trên Emulator, when chạy, then mọi test Rules pass, gồm test `users/{uid}`.
- Given mọi màn của epic, when 360×800, cỡ chữ 200%, chuỗi dài +40%, vi và en, then không tràn.

## Spec Change Log

## Review Triage Log

### 2026-11-29 — Review pass
- verdicts: 34 findings — high 0, medium 3, low 23, false 8, maybe-false 0
- findings:
  - `[medium]` `[patch]` (blind) Cỡ chữ hệ thống đo bằng `scale(100)/100` sai với thang phi tuyến Android 14+ (200% hệ thống hiện ~100%, tắt công tắc lưu ~100) — đo ở cỡ `body-lg` (`scale(size)/size`), thêm test với `TextScaler` phi tuyến.
  - `[low]` `[reject]` (blind) Listener `users/{uid}` lỗi một lần thì cả phiên theo mặc định — lỗi listener tài liệu chỉ thực tế khi Rules lệch (khi đó ghi cũng bị từ chối); vá cần thêm nhánh `invalidate`, hiếm gặp.
  - `[low]` `[reject]` (blind) `parseMoneyInput` không kiểm vị trí dấu phân cách nghìn (en `1,5` USD → 15.00) — đúng chữ PRD ("dấu còn lại là phân cách hàng nghìn"); chưa có ô nhập nào dùng hàm (Story 3.7, ô nhập luôn hiện số đã hiểu); kiểm nhóm số cần nhánh mới.
  - `[low]` `[patch]` (blind) Test bootstrap kiểm ngôn ngữ email bằng máy `vi` trùng mặc định `'vi'` — đổi sang máy tiếng Anh, chờ `'en'`.
  - `[low]` `[patch]` (blind) Hai test không thể fail ("không phụ thuộc Tiền chính" so một lời gọi với chính nó; "không lệch múi giờ" không đổi múi giờ) — xoá test đầu, đổi tên test sau theo điều nó kiểm (ngày cuối năm, ngày nhuận).
  - `[low]` `[reject]` (blind) Automation không kiểm thay đổi từ "máy khác" qua SDK thật — cùng listener đã chạy thật với ghi cục bộ (đổi ngôn ngữ/giao diện hiện qua snapshot, đọc lại từ Emulator); ghi `null` qua Rules có test Rules; thêm bước REST là phần test mới.
  - `[low]` `[patch]` (blind) Không test Rules đọc `users/{uid}` chưa tồn tại (lần đọc đầu sau đăng nhập) — thêm `assertSucceeds` `get()` doc chưa seed.
  - `[false]` `[reject]` (blind) Rule kiểm giá trị vượt AD-6 — AD-6 cho Rules kiểm chủ sở hữu và toàn vẹn; kiểm hình dạng ba trường là toàn vẹn, không phải nghiệp vụ; sửa sẽ là sửa spec.
  - `[low]` `[patch]` (blind) Chú thích nói có `deleted_at` thì "mọi ghi của client" bị từ chối, rule chỉ chặn ghi vào doc này — sửa chữ ở `firestore.rules` và docs thành "mọi ghi của client vào doc này".
  - `[low]` `[patch]` (blind) `HubLinkRow` thiếu `FocusRing` (bàn phím/web không thấy focus) — bọc `FocusRing` như `SettingsChoiceRow`. Phần "hiện cả ở expanded" bị loại: vô hại, tab Hộ ở expanded chỉ vào bằng deep link.
  - `[false]` `[reject]` (blind) State `Failure?` của `SettingsController` không ai đọc — không có hại nào được nêu (màn dùng `Future` trả về).
  - `[false]` `[reject]` (blind) `useLanguage(String)` thay vì `AppLanguage` — nơi gọi duy nhất truyền `AppLanguage.code`; không có hại nào được nêu.
  - `[low]` `[reject]` (blind) `formatMoney` không chặn số > 2^53 trên web — mọi `Money` hiện đến từ `parseMoneyInput` (đã chặn `tooLarge`); thêm guard cho đường chưa tồn tại.
  - `[false]` `[reject]` (blind) Chỉnh slider bằng bàn phím/trình đọc màn hình không lưu — `increaseAction`/`decreaseAction` và phím mũi tên đều gọi `onChangeEnd` (`flutter/lib/src/material/slider.dart:743, 1993-2010`).
  - `[low]` `[reject]` (blind) `formatDay` nhận ngày sai (30/2), chưa có hàm đọc `occurred_on` — chưa nơi gọi nào truyền ngày sai; parser `occurred_on` thuộc story sổ; guard là nhánh mới.
  - `[false]` `[reject]` (blind) Ngôn ngữ chưa chọn không đồng bộ giữa máy — AC nối đồng bộ với việc "đổi ngôn ngữ"; FR-43 mặc định theo thiết bị khi chưa chọn; chọn ở một máy thì máy khác đổi theo.
  - `[low]` `[reject]` (blind) S34 chỉ có golden sáng — màu tối đã khoá bằng token và golden theme của 1.3; golden tối cần tạo thêm bản Linux trong WSL.
  - `[medium]` `[patch]` (edge) Cùng gốc với dòng blind đầu (thang phi tuyến) — đã vá chung.
  - `[low]` `[reject]` (edge) Chưa chọn ngôn ngữ, máy tiếng Anh: hàng English đã chọn, chạm không lưu — hiển thị đúng ngôn ngữ đang dùng; chọn ở máy kia vẫn lưu được; cùng lý do dòng blind về đồng bộ.
  - `[low]` `[patch]` (edge) Lưu bị từ chối sau khi rời S34 thì không có snackbar (`context.mounted` false) — kiểm `messenger.mounted`, lấy chuỗi từ `messenger.context`.
  - `[low]` `[reject]` (edge) vi `12.34` USD thành 1.234,00 — cùng gốc với dòng blind về vị trí dấu phân cách.
  - `[low]` `[reject]` (edge) `abs()` tràn với int nhỏ nhất / mất chính xác trên web — cùng gốc với dòng blind về số lớn.
  - `[low]` `[reject]` (edge) `formatDay` lăn ngày sai — cùng gốc với dòng blind về ngày sai.
  - `[low]` `[reject]` (edge) Tab Hộ ở cửa sổ thấp + 200% có thể tràn vì hàng "Cài đặt" cố định — `EmptyState` tự cuộn trong `Expanded`; thanh trên + hàng 56 + thanh dưới vừa chiều cao 360 (điện thoại xoay ngang); chỉ cửa sổ rất thấp mới gặp, sửa cần đổi bố cục.
  - `[low]` `[patch]` (verification-gap) `currentUserSettings` về mặc định khi lỗi sau khi đã có giá trị chưa có test (Riverpod giữ giá trị cũ trong `AsyncError`) — thêm test en/tối/150 rồi `emitError` → vi/sáng/1.
  - `[low]` `[patch]` (verification-gap) Listener xoá `_saved` của slider chưa có test — thêm test lưu bị từ chối (slider và nhãn về 150%, snackbar) và test `emit(120)` khi S34 đang mở.
  - `[low]` `[reject]` (intent) `VietnameseOnly` chưa dùng ở màn nào, không có fallback tự động — chưa có chuỗi tiếng Anh nào thiếu (`arb_keys_test` buộc đủ khoá, không fallback ngầm); cơ chế đã có test semantics `vi`.
  - `[false]` `[reject]` (intent) FR-44 không có code/test — Epic 1 chưa hiện chuỗi nào do người dùng đặt tên (tên Hộ ở Epic 2); không chuỗi người dùng nào đi qua ARB.
  - `[medium]` `[defer]` (intent) Rules chưa deploy lên `dev`, lời gọi yêu cầu dừng `blocked` — đúng; ghi `deferred`, run kết thúc `blocked` nêu bước deploy (việc "Ask Vuong").
  - `[low]` `[patch]` (intent) Test "độc lập với tiền tệ" so lời gọi với chính nó — cùng gốc với dòng blind về test không thể fail, đã xoá.
  - `[false]` `[reject]` (intent) Test tràn dùng cỡ chữ hệ thống thay vì cài đặt 200% — gốc app thay `textScaler` bằng `TextScaler.linear(p/100)`, cùng kết quả `MediaQuery`; cài đặt → `MediaQuery` có test riêng (`app_locale_test` "a text size applies at the root").
  - `[low]` `[reject]` (intent) Automation ép máy `vi`, không chạy máy tiếng Anh — ngôn ngữ thiết bị en/fr/[fr,en]/đổi khi đang mở có widget test qua `localesTestValue`; automation phải ép để chuỗi kiểm ổn định.
  - `[low]` `[reject]` (intent) Đồng bộ "máy khác" chỉ qua fake — cùng gốc với dòng blind về automation máy khác.
  - `[false]` `[reject]` (intent) Hàm đọc số tiền chưa nối vào ô nhập; `20.000,5` → 200005 "tự quyết" — ô nhập là Story 3.7; quy tắc VND theo đúng chữ PRD/AC ("cả `.` và `,` đều là phân cách hàng nghìn").

## Design Notes

- **Trường ở `users/{uid}`:** spine L95/L472 đặt "ngôn ngữ, cỡ chữ" ở `users/{uid}` nhưng không đặt tên; dùng `snake_case` như quy ước (L403): `locale` (cùng tên với `consents.locale`, máy chủ dùng cho push/email sau này), `text_scale_percent` (số nguyên, tránh số thực), `theme_mode`. Sáng/tối không có trong danh sách của spine; đặt cùng chỗ vì là cài đặt chỉ của một người dùng (L95) và đồng bộ như màu Thu/Chi (13.1).
- **Ghi thẳng, không Command:** cài đặt không phải sổ, không cần kiểm nghiệp vụ; Rules chỉ kiểm chủ sở hữu + hình dạng (AD-6). Ghi offline-first, listener cục bộ cho "có hiệu lực ngay".
- **Trước đăng nhập theo thiết bị:** không lưu trên máy (1.8 dọn sạch máy khi đăng xuất); sau đăng nhập có thể thấy đổi ngôn ngữ/giao diện ngay khi snapshot tới (từ cache gần như tức thì) — chấp nhận, router không chờ.
- **Ký hiệu tiền:** `intl` vi cho USD là `$`, PRD cần `US$`; bảng ký hiệu riêng dùng chung vi/en (`US$1,500.50` ở en tránh nhầm trong hộ Việt Nam; EXPERIENCE L326 en cũng viết `US$`).
- **Ngày vi không cần dữ liệu locale:** mẫu số `dd/MM/yyyy` định dạng bằng `en_US` (chỉ chữ số); en dùng `yMMMd` `en_US` — không cần `initializeDateFormatting`, giữ domain đồng bộ.
- **Chuỗi (vi / en):** `settingsLanguageHeading` "Ngôn ngữ"/"Language"; `languageVietnamese` "Tiếng Việt"/"Tiếng Việt"; `languageEnglish` "English"/"English"; `settingsDisplayHeading` "Hiển thị"/"Display"; `settingsThemeLabel` "Giao diện"/"Appearance"; `settingsThemeSystem` "Theo hệ thống"/"Use system setting"; `settingsThemeLight` "Sáng"/"Light"; `settingsThemeDark` "Tối"/"Dark"; `settingsTextSizeLabel` "Cỡ chữ"/"Text size"; `settingsTextSizeSystem` "Theo cỡ chữ của hệ thống"/"Use system text size"; `settingsTextSizeValue` "{percent}%"/"{percent}%"; `settingsPreviewLabel` "Xem trước"/"Preview"; `settingsPreviewSample` "Ví dụ: {amount}, ngày {date}"/"Example: {amount} on {date}" (mẫu 20.000 ₫ và 24/11/2026 cố định); `settingsSaveFailed` "Không lưu được cài đặt. Hãy thử lại."/"Your settings could not be saved. Please try again.".

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: exit 0
- `flutter analyze` -- expected: không lỗi, không cảnh báo
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test` -- expected: tất cả pass, gồm golden (Linux golden trong WSL như 1.5/1.6 nếu có)
- `npm --prefix functions run lint && npm --prefix functions run build` -- expected: thành công (không đổi Functions nhưng Emulator cần `functions/lib`)
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: pass
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên emulator Android -- expected: pass
- Bản web như CI (chromedriver + `flutter drive` 390×844 trong `emulators:exec`) -- expected: pass

**Manual checks (if no CLI):**
- Trên `dev` sau khi Vuong deploy Rules: đổi ngôn ngữ ở web và Android cùng tài khoản, thiết bị kia đổi theo.

## Auto Run Result

Status: blocked
Blocking condition: cần Vuong deploy Firestore Rules lên `dev` (`npx firebase-tools@15.37.0 deploy --only firestore:rules --project dev`; mọi `firebase deploy` là việc "Ask Vuong"). Không deploy thì trên bản `dev` app không đọc được `users/{uid}` và mọi lần đổi cài đặt bị máy chủ từ chối. Code, test và review đã xong và đã commit trên `auto/story-1-7`; sau khi deploy, đặt `status: done` trong frontmatter, commit, rồi chạy lại `run_epic.sh` để đi tiếp gate và PR.

**Tóm tắt:** Người dùng chọn ngôn ngữ (Tiếng Việt / English), giao diện (Theo hệ thống / Sáng / Tối) và cỡ chữ (theo hệ thống hoặc 100–200%) ở S34 (`/household/settings`, vào từ hàng "Cài đặt" ở tab Hộ hoặc sidebar). Ba cài đặt lưu ở `users/{uid}` (`locale`, `theme_mode`, `text_scale_percent`); client ghi thẳng (merge một trường, offline-first), app đổi ngay qua snapshot cục bộ và máy khác đổi theo qua listener. Trước đăng nhập hoặc khi chưa chọn: ngôn ngữ thiết bị vi/en, khác → vi. Cỡ chữ áp một lần ở `MaterialApp.builder`. Email Firebase Auth theo ngôn ngữ hiển thị. `domain/money/` có `Money`, `formatMoney`, `parseMoneyInput`; `domain/period/` có `formatDay`. `VietnameseOnly` cho phần chưa dịch (chuỗi vi + semantics `vi`).

**File thay đổi:**
- `lib/domain/settings/` — `AppLanguage`, `ThemePreference`, `UserSettings`, `appLanguageFor`, port `UserSettingsRepository`.
- `lib/domain/money/money.dart`, `money_format.dart` — `Money`, số chữ số lẻ, ký hiệu, định dạng vi/en, đọc số tiền nhập.
- `lib/domain/period/day_format.dart` — ngày vi `dd/MM/yyyy`, en `MMM d, y`.
- `lib/data/firestore/firestore_user_settings_repository.dart` — adapter `users/{uid}`, báo lỗi chỉ mã.
- `lib/app/providers.dart`, `app.dart`, `bootstrap.dart`, `router.dart` — provider cài đặt, ngôn ngữ thiết bị, ngôn ngữ app, ngôn ngữ email; `locale`/`themeMode`/`textScaler` ở gốc; route S34; `appLocale` → `fallbackLocale`.
- `lib/services/auth_service.dart`, `impl/firebase/firebase_auth_service.dart` — `useLanguage`.
- `lib/presentation/settings/` — S34, hàng chọn, controller; `lib/presentation/shell/destination_page.dart` — tham số `body`, hàng "Cài đặt" (`HubLinkRow`) ở tab Hộ; `lib/presentation/common/vietnamese_only.dart`.
- `lib/l10n/app_vi.arb`, `app_en.arb` — chuỗi S34.
- `firestore.rules` — `users/{uid}`: chủ đọc, chỉ ba trường hợp lệ, chặn khi có `deleted_at`, không xoá/list.
- `docs/firebase-environments.md` — mục "User settings (Story 1.7)".
- `integration_test/app_test.dart` — ép máy `vi`; S34: English, Tối, 200%, đọc lại từ Emulator (ảnh 11–13).
- `test/**`, `test/rules/firestore.test.ts` — domain, adapter, ngôn ngữ app, S34, golden S34, `VietnameseOnly`, kiểm tràn mọi màn (200%, 360, chuỗi +40%, vi/en), Rules `users`; fake cài đặt, chuỗi dài.

**Kết quả review (34 phát hiện: 0 high, 3 medium, 23 low, 8 false):**
- Patch đã áp: đo cỡ chữ hệ thống ở cỡ `body-lg` cho thang phi tuyến Android 14+ (medium, gộp blind + edge); snackbar khi lưu bị từ chối sau khi rời S34; `FocusRing` cho hàng "Cài đặt"; chú thích `deleted_at` đúng phạm vi; test Rules đọc doc chưa tồn tại; test bootstrap máy tiếng Anh; xoá/đổi tên hai test không thể fail; test lỗi stream sau khi đã có giá trị; test slider khi lưu bị từ chối và khi máy khác đổi. Đếm theo verdict của entry: high 0, medium 1, low 9.
- Defer (ghi ở `deferred`): deploy Rules `users/{uid}` lên `dev` (Ask Vuong, lý do `blocked`).
- Bị loại (lý do ở Review Triage Log): listener lỗi một lần (chỉ khi Rules lệch); không kiểm vị trí dấu phân cách (đúng PRD, ô nhập ở 3.7); automation "máy khác" (cùng listener đã chạy thật); số > 2^53 và ngày sai (chưa có đường vào); golden tối; hàng "Cài đặt" ở expanded; chưa chọn thì không đồng bộ (đúng AC); bố cục cửa sổ rất thấp; `VietnameseOnly` chưa dùng (chưa có chuỗi thiếu); automation ép `vi`. False: rule kiểm hình dạng vượt AD-6; state controller không dùng; `useLanguage(String)`; slider bàn phím/trình đọc không lưu (`onChangeEnd` có gọi); FR-44 (chưa có chuỗi người dùng); test tràn dùng cỡ chữ hệ thống (cùng `MediaQuery`); hàm đọc chưa nối ô nhập.
- Đề xuất review tiếp: `false` — lượt đầu chỉ patch một entry medium, không có high.

**Kiểm tra đã chạy (sau patch):**
- `dart run build_runner build` — thành công. `dart format --set-exit-if-changed` (mọi file Dart, kể cả mới) — 0 thay đổi. `flutter analyze` — không lỗi. `dart run tool/check_imports.dart` — OK.
- `flutter test` — 661 pass, 1 skip có từ trước; golden S34 Windows + Linux (WSL).
- `npm --prefix functions run lint` và `run build` — thành công.
- `emulators:exec … "npm --prefix functions test && npm --prefix test/rules test"` — 51/51 và 61/61 pass.
- `emulators:exec … "flutter test integration_test --flavor dev -d emulator-5554"` — pass.
- Bản web như CI (chromedriver + `flutter drive` headless 390×844 trong `emulators:exec`) — pass; ảnh 11–13 đúng (S34, English + tối, 200%).

**Rủi ro còn lại / việc cho người (Vuong):**
- Deploy Rules lên `dev` (lý do `blocked`), rồi kiểm trên `dev`: đổi ngôn ngữ ở web và Android cùng tài khoản, máy kia đổi theo.
- Thang cỡ chữ phi tuyến Android 14+ chỉ kiểm bằng `TextScaler` giả trong widget test, chưa kiểm trên máy thật đặt 200%.
- `parseMoneyInput` dễ dãi về vị trí dấu phân cách (đúng PRD); Story 3.7 nên hiện số đã hiểu trước khi lưu như FR-45.
- `/security-review` chưa chạy trong phiên này; gate trước PR của `run_epic.sh` sẽ chạy.
