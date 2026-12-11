---
title: 'Story 12.1: Khoá app bằng PIN hoặc sinh trắc'
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: 'b98bb60c0106714e89b36ad4ca1ffca2136efc80'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-12-context.md'
warnings: []
deferred:
  - summary: >-
      Số lần sai PIN và mốc chờ 30 giây chỉ nằm trong bộ nhớ, dừng và mở lại app thì làm lại từ đầu.
    evidence: |-
      `AppLockState.failedAttempts` / `blockedUntil` không được lưu; một PIN 4 số dò được 5 lần mỗi lần mở app. Khoá là màn che (AD-15), băm cũng đọc được nếu đọc được bộ nhớ máy, nên rủi ro thật chỉ khi kẻ tấn công cầm máy mà không có công cụ đọc dữ liệu app.
    location: >-
      lib/presentation/applock/app_lock_controller.dart
    severity: medium (unverified)
  - summary: >-
      `FLAG_SECURE` và cổng sinh trắc Android/WebAuthn chỉ được kiểm bằng đọc mã nguồn hoặc fake, chưa có kiểm hành vi trên máy hay trình duyệt.
    evidence: |-
      `test/android/main_activity_test.dart` đọc chữ trong file Kotlin; adapter WebAuthn (`biometric_authenticator_web.dart`) không có test. Cần lượt Android (`--android-qa`) và web thật để kiểm đa nhiệm trống, vân tay, WebAuthn.
    location: >-
      android/app/src/main/kotlin/com/ourmoney/app/MainActivity.kt
    severity: medium (unverified)
  - summary: >-
      Activity bị tạo lại thì cờ `FLAG_SECURE` không được đặt lại cho tới khi Dart gọi `setSecure` lần nữa.
    evidence: |-
      `configChanges` của activity gần như chặn việc tạo lại; chưa tái hiện được. Sửa nếu QA trên máy thấy đa nhiệm lộ nội dung sau xoay màn hình hoặc đổi chủ đề.
    location: >-
      android/app/src/main/kotlin/com/ourmoney/app/MainActivity.kt
    severity: low (unverified)
---

<intent-contract>

## Intent

**Problem:** Người cầm máy mở được OurMoney và xem tài chính cả nhà; app chưa có khoá, màn đa nhiệm Android còn lộ nội dung.

**Approach:** Khoá app là màn che S6 (không phải mã hoá) phủ mọi màn sau thời gian hỏi lại do người dùng chọn; PIN 4–6 chữ số (chỉ lưu băm có muối trên máy), sinh trắc tuỳ chọn (Android `local_auth`, web WebAuthn), `FLAG_SECURE` trên Android khi khoá bật, "Quên PIN?" đăng nhập lại mà giữ nguyên dữ liệu trên máy. Cài đặt ở S34 › Bảo mật.

## Boundaries & Constraints

**Always:**
- Khoá chỉ lưu trên máy (`shared_preferences`), không vào Firestore, không đồng bộ giữa máy; chỉ lưu muối + băm, không bao giờ lưu PIN.
- S6 phủ mọi màn nhưng cây màn bên dưới vẫn được dựng (ẩn khỏi vẽ, chạm, tiêu điểm, trình đọc màn hình) để form đang mở và bản nháp còn nguyên sau mở khoá.
- `pin-pad`: phím có nhãn chữ số; đọc "Đã nhập 3 trên 6", không đọc chữ số; sai PIN báo "PIN không đúng" kèm biểu tượng; trên web có ô PIN nhận dán và trình quản lý mật khẩu; sinh trắc tự hỏi khi mở S6 nếu bật.
- Danh sách thời gian hỏi lại [ASSUMPTION]: ngay khi quay lại, 1 phút, 5 phút, 15 phút, 1 giờ, 4 giờ, "Chỉ khi rời app" (chỉ hỏi lại sau khi app đã đóng và mở lại; app còn chạy thì không hỏi theo thời gian). App mở lạnh với khoá bật luôn bắt đầu ở trạng thái khóa.
- Sai PIN 5 lần liên tiếp thì chờ 30 giây mới kiểm tra tiếp.
- "Quên PIN?" xoá khoá và chỉ đăng xuất Firebase Auth (không xoá cache, outbox, bản nháp), để đăng nhập lại rồi đặt PIN mới.
- Chuỗi chỉ qua ARB (`vi`, `en`); icon `Symbols.*_rounded`; domain là Dart thuần.

**Never:** lưu PIN hay gửi nó đi; coi khoá là mã hoá; mở hộp thoại từ S6 (nó nằm trên navigator của app); chạy `flutter test integration_test`/`flutter drive`/bộ test đầy đủ/golden Linux ở lượt batch này.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Bật khoá | S34, nhập PIN 4–6 số, nhập lại giống, chọn thời gian | Lưu băm + muối + thời gian, đang mở khoá, `FLAG_SECURE` bật | PIN lặp khác: về bước nhập đầu, báo lỗi |
| Sinh trắc khi bật | Thiết bị có sinh trắc | Bước hỏi dùng sinh trắc; đồng ý thì `enroll` | Thiết bị từ chối: khoá vẫn bật, không có sinh trắc, snackbar |
| Mở lạnh khi khoá bật | Có cấu hình đã lưu | Khung đầu tiên đã có S6, không lộ nội dung | Cấu hình hỏng: coi như khoá tắt |
| Rời rồi quay lại | Qua thời gian đã chọn | S6 phủ lại, form bên dưới giữ nguyên | `inactive` (hộp thoại hệ thống) không tính là rời app |
| PIN sai | 1–4 lần | "PIN không đúng" | — |
| PIN sai 5 lần | Liên tiếp | Phím tắt, báo "Thử lại sau N giây", PIN đúng cũng chờ | Hết 30 giây thì kiểm tra lại |
| Sinh trắc ở S6 | Bật trong cài đặt | Tự hỏi; xác nhận thì mở khoá | Từ chối: ở lại bàn phím PIN, có phím sinh trắc |
| Tắt khoá | S34, công tắc tắt | Hỏi PIN; đúng thì xoá khoá, `FLAG_SECURE` tắt | Sai: "PIN không đúng", khoá giữ |
| Quên PIN | S6 › "Quên PIN?" › xác nhận | Xoá khoá, `signOut`, dữ liệu máy giữ nguyên | Đăng xuất lỗi: báo "Không đăng xuất được" |

</intent-contract>

## Code Map

- `lib/domain/applock/app_lock.dart` -- PIN hợp lệ, `AppLockTimeout`, `shouldLockAfterAway`, `AppLockConfig` (muối + băm HMAC-SHA-256 lặp, so sánh thời gian không đổi); `app_lock_repository.dart` -- cổng lưu trên máy.
- `lib/data/device/shared_preferences_app_lock_repository.dart`, `lib/data/memory/memory_app_lock_repository.dart` -- adapter lưu/ bộ nhớ.
- `lib/services/biometric_authenticator.dart`, `lib/services/secure_window.dart` -- cổng; `lib/services/impl/biometric/*` (`local_auth` hoặc WebAuthn qua điều kiện `dart.library.js_interop`), `lib/services/impl/secure_window/method_channel_secure_window.dart`.
- `lib/presentation/applock/` -- `app_lock_controller.dart` (state, kiểm PIN, giới hạn thử, rời/quay lại, quên PIN), `pin_pad.dart`, `lock_screen.dart` (S6), `app_lock_gate.dart` (phủ S6, theo dõi vòng đời), `app_lock_setup_screen.dart` (cài, tắt).
- `lib/app/providers.dart` (`appLockRepository`, `initialAppLock`, `biometricAuthenticator`, `secureWindow`), `lib/app/bootstrap.dart` (đọc khoá trước khung đầu, override), `lib/app/app.dart` (`AppLockGate` trong `builder`), `lib/presentation/settings/settings_screen.dart` (nhóm Bảo mật).
- `android/.../MainActivity.kt` (`FlutterFragmentActivity`, kênh `com.ourmoney.app/secure_window`, `FLAG_SECURE`), `AndroidManifest.xml` (`USE_BIOMETRIC`).
- `lib/l10n/app_{vi,en}.arb` -- chuỗi mới; `pubspec.yaml` -- `crypto`, `local_auth` (ghim phiên bản).
- Tests: `test/domain/applock/`, `test/data/device/shared_preferences_app_lock_repository_test.dart`, `test/presentation/applock/`, `test/services/impl/secure_window_test.dart`, `test/android/main_activity_test.dart`, `test/support/fake_app_lock.dart`, golden Windows `test/presentation/settings/goldens/windows/settings_compact.png`, `integration_test/app_test.dart` (`_appLock`).

## Tasks & Acceptance

**Execution:**
- Domain, adapter, dịch vụ, provider, bootstrap -- xong như Code Map -- khoá đọc trước khung đầu.
- UI S6, pin-pad, cài đặt, nhóm Bảo mật ở S34, `AppLockGate` -- xong -- phủ mọi màn mà giữ cây bên dưới.
- Android và ARB -- xong -- `FLAG_SECURE`, sinh trắc, chuỗi vi/en.
- Test đơn vị, widget, `integration_test` (`_appLock`, chỉ `flutter analyze`) -- xong.

**Acceptance Criteria:**
- Given S34 › Bảo mật, when bật khoá, then nhập PIN → nhập lại → chọn thời gian (có 4 giờ và "Chỉ khi rời app") → sinh trắc nếu thiết bị có.
- Given khoá bật và hết thời gian, when quay lại app, then S6 phủ mọi màn, pin-pad đọc "Đã nhập n trên 6" không đọc chữ số, sai PIN báo "PIN không đúng", sinh trắc tự hỏi, form đang mở còn nguyên sau mở khoá.
- Given khoá bật trên Android, when mở đa nhiệm, then không lộ nội dung (`FLAG_SECURE`), và khoá là màn che chứ không phải mã hoá.
- Given quên PIN, when "Quên PIN?" rồi xác nhận, then đăng xuất để đăng nhập lại và đặt PIN mới, dữ liệu trên máy giữ nguyên.

## Spec Change Log

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: 27 findings — high 1, medium 11, low 9, false 1, maybe-false 5
- findings:
  - `[high]` `[patch]` "Quên PIN?" xoá khoá trước khi đăng xuất xong, đăng xuất lỗi thì vào app không cần PIN và thông báo lỗi không bao giờ hiện (Blind, Edge ×2, Gap) — đã đổi `forgotPin` đăng xuất trước, chỉ xoá khoá khi thành công; lỗi thì S6 giữ nguyên và báo "Không đăng xuất được"; thêm test controller và UI.
  - `[medium]` `[patch]` Phím Back hệ thống của Android bật được màn/form bên dưới S6 (Blind, Edge) — `AppLockGate.didPopRoute` trả `true` khi đang khoá; có test.
  - `[medium]` `[patch]` Lưu khoá thất bại bị nuốt, UI báo đã bật nhưng lần mở sau thì tắt (Blind, Edge, Gap) — `AppLockRepository.save` trả `bool`; `enable`, `setTimeout`, `setBiometric` không đổi trạng thái khi lưu hỏng, setup và cài đặt báo "Không lưu được cài đặt"; có test.
  - `[medium]` `[patch]` Tắt khoá không qua giới hạn thử PIN (Edge) — `disable` dùng chung `_check` với `verify`; có test.
  - `[medium]` `[patch]` Đồng hồ chỉnh lùi làm mất khoá theo thời gian (Edge, Blind) — `appReturned` coi thời gian âm là đã hết hạn; có test.
  - `[medium]` `[patch]` Bộ đếm chờ chỉ khởi động trong `_submit`, S6 dựng lại giữa lúc chờ thì đếm ngược đứng và dòng "PIN không đúng" cũ hiện lại (Edge) — bộ đếm khởi động trong `build` khi đang chờ, hết chờ thì xoá dòng lỗi; có test.
  - `[low]` `[patch]` `setBiometric` ghi đè cấu hình cũ khi lúc chờ thiết bị người dùng đổi timeout hay tắt khoá (Edge) — đọc lại `state.config` sau `await`.
  - `[low]` `[patch]` Bấm đúp "Bật khoá" chạy `enable` hai lần (Edge) — cờ `_busy` trong `AppLockSetupScreen`.
  - `[medium]` `[patch]` Theme Android không phải AppCompat, `local_auth` có thể sập trên Android 8 trở xuống (Blind, Edge) — `LaunchTheme` và `NormalTheme` đổi cha sang `Theme.AppCompat.*.NoActionBar` theo README `local_auth_android`; cần kiểm trên máy.
  - `[medium]` `[patch]` Không có test cho `bootstrap` đọc khoá lúc khởi động (Gap) — thêm testWidgets "bootstrap reads the saved app lock before the first frame".
  - `[medium]` `[patch]` Không có test cho adapter `local_auth` (`biometricOnly`, có sinh trắc đã ghi nhận) (Gap) — thêm `biometric_authenticator_local_auth_test.dart` với nền tảng giả.
  - `[medium]` `[patch]` AC cuối của Story đòi UJ-2: PIN rồi chạm Mẫu (Intent) — đoạn `_templates` trong `integration_test/app_test.dart` bật khoá, quay lại app, S6, nhập PIN rồi chạm Mẫu và ghi; phần offline và đồng bộ dựa vào đoạn đã có ở các story trước.
  - `[low]` `[patch]` Dòng chú thích trong `settings_screen.dart` có khoảng trắng thừa — đã sửa.
  - `[medium]` `[defer]` Số lần sai và mốc chờ không lưu qua lần mở lại (Blind, Edge) — ghi vào `deferred`: khoá là màn che, kẻ cầm máy có công cụ đã đọc được cả băm.
  - `[medium]` `[defer]` `FLAG_SECURE` chỉ kiểm bằng đọc mã nguồn, adapter WebAuthn không có test (Gap, Blind, Intent) — cần lượt Android/web thật.
  - `[low]` `[defer]` Activity tạo lại không đặt lại cờ `FLAG_SECURE` (Edge) — chưa tái hiện được vì `configChanges`.
  - `[medium]` `[reject]` Cấu hình hỏng hoặc đọc lỗi cho app mở không khoá (Blind, Edge, Gap) — là quyết định có chủ ý (ma trận: "Cấu hình hỏng: coi như khoá tắt"); khoá cứng khi hỏng làm người dùng bị nhốt ngoài app của chính họ; kẻ tấn công phải ghi được vào kho dữ liệu app mới làm hỏng được.
  - `[low]` `[reject]` Băm tự lặp 2000 vòng HMAC thay vì PBKDF2/Argon2, lưu ở `shared_preferences` thường (Blind) — AD-15: khoá là màn che, không phải mã hoá; PIN 4–6 số dò được với mọi KDF khi băm bị đọc, nên KDF mạnh hơn không đổi mô hình rủi ro.
  - `[low]` `[reject]` Không có "Đổi PIN"; chấp nhận PIN yếu `0000`/`1234` (Blind) — ngoài AC của story; đổi PIN bằng tắt rồi bật lại.
  - `[low]` `[reject]` Tự hỏi sinh trắc từ `initState` trên web không có cử chỉ người dùng (Edge) — AC yêu cầu sinh trắc tự hỏi; có phím sinh trắc và PIN làm đường lui.
  - `[low]` `[reject]` Một khung hình nội dung có thể lộ khi quay lại với "ngay khi quay lại" (Blind) — S6 dựng ở khung đầu sau `resumed` và Android có `FLAG_SECURE`; khoá ngay lúc rời app làm sinh trắc gọi khi app ở nền.
  - `[low]` `[reject]` `autofillHints: password` mời trình duyệt lưu PIN (Blind) — AC cho phép trình quản lý mật khẩu trên web.
  - `[false]` `[reject]` `_enter`/`_confirm` khai báo `async` không có `await` (Blind) — chữ ký `Future<void> Function(String)` của `PinPad.onSubmit` đòi vậy.
  - `[maybe-false]` `[reject]` Không ghi chú về iOS hoặc máy tính cho `crypto` và `local_auth` (Blind) — dự án chỉ có Android và web ở P1.
  - `[maybe-false]` `[reject]` Intent Alignment: lặp lại việc thiếu kiểm trên máy thật, sinh trắc qua fake, `hidden`/`paused` trên web (Intent) — mô tả khoảng cách giữa mức đơn vị và máy thật, đã có trong `deferred` và Verification (kiểm tay).

## Auto Run Result

- Tóm tắt: khoá app bằng PIN 4–6 số, tuỳ chọn sinh trắc (Android `local_auth`, web WebAuthn), S6 phủ mọi màn với cây bên dưới còn nguyên, 7 lựa chọn thời gian hỏi lại, giới hạn thử PIN, `FLAG_SECURE` trên Android, "Quên PIN?" đăng xuất giữ dữ liệu máy, nhóm Bảo mật ở S34.
- Tệp đổi: domain `lib/domain/applock/`; adapter `lib/data/device/shared_preferences_app_lock_repository.dart`, `lib/data/memory/memory_app_lock_repository.dart`; dịch vụ `lib/services/{biometric_authenticator,secure_window}.dart`, `lib/services/impl/{biometric,secure_window}/`; UI `lib/presentation/applock/`; nối vào `lib/app/{app,bootstrap,providers}.dart` và `lib/presentation/settings/settings_screen.dart`; Android `MainActivity.kt`, `AndroidManifest.xml`, `styles.xml`; ARB vi/en; `pubspec.yaml` (`crypto`, `local_auth`, hai gói dev cho test); test và golden Windows của S34; `integration_test/app_test.dart` (`_appLock`, UJ-2 trong `_templates`).
- Review: 13 bản vá (1 high, 9 medium, 3 low), 3 mục hoãn trong `deferred`, 8 mục bị bác kèm lý do ở Review Triage Log.
- Khuyến nghị review tiếp: `true`, vì đã vá một mục `high` (thứ tự "Quên PIN?" và đăng xuất) cùng nhiều mục medium. Rủi ro chưa kiểm: theme AppCompat và `FlutterFragmentActivity` với `local_auth` trên Android 8 trở xuống, `FLAG_SECURE` và WebAuthn chưa chạy trên thiết bị thật.
- Kiểm: `flutter analyze` sạch; `dart format` sạch; `tool/check_imports.dart` OK; `flutter test` các thư mục `test/domain/applock`, `test/presentation/{applock,settings,update,home}`, `test/data/device`, `test/services`, `test/android`, `test/l10n`, `test/app` đều qua (712 test); golden Windows S34 đã cập nhật; `integration_test` chỉ qua `flutter analyze` (chạy ở QA của epic).
- Rủi ro còn lại: xem `deferred`; QA Android cần kiểm vân tay, đa nhiệm trống, build với theme AppCompat; QA web cần kiểm dán PIN và WebAuthn.

## Design Notes

- Băm PIN: HMAC-SHA-256 lặp 2000 lần với muối 16 byte ngẫu nhiên. PIN 4–6 số vẫn dò được nếu kẻ tấn công đọc được bộ nhớ máy; đó là lý do khoá là màn che, không phải mã hoá (AD-15). Giới hạn thử chỉ ở trong tiến trình.
- WebAuthn chỉ dùng cục bộ: tạo credential nền tảng (`userVerification: required`), lưu id trong `localStorage`, mở khoá bằng `credentials.get` không kiểm ở máy chủ.
- `Overlay.wrap` trong S6 vì S6 nằm trên navigator của app (không có `Overlay`), cần cho ô PIN trên web.

## Verification

**Commands:**
- `flutter analyze` -- expected: No issues found
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: không có thay đổi
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test test/domain/applock test/presentation/applock test/data/device/shared_preferences_app_lock_repository_test.dart test/services/impl/secure_window_test.dart test/android test/l10n test/presentation/settings test/app` -- expected: pass
- `flutter test integration_test` (Android) và `flutter drive` (web) -- deferred to epic QA

**Manual checks (if no CLI):**
- Android thật: bật khoá, mở đa nhiệm không thấy nội dung; vân tay mở khoá; quay lại app qua thời gian chọn thì hiện S6; phím Back không thoát S6; build với `FlutterFragmentActivity` và theme `Theme.AppCompat.*.NoActionBar` (Android 8 trở xuống không sập khi hiện hộp thoại sinh trắc).
- Web (Chrome/Safari): ô PIN nhận dán; WebAuthn hỏi khi thiết bị hỗ trợ.
