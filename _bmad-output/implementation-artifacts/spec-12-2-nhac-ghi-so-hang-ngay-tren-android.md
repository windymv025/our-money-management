---
title: 'Story 12.2: Nhắc ghi sổ hằng ngày trên Android'
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: '298a6c033d7c7d45c8f925fc371f18e31972d71f'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-12-context.md'
warnings: []
deferred:
  - summary: >-
      Sau khi từ chối quyền với nhắc đang tắt, mở lại Cài đặt thì công tắc lại bật được và không có dòng giải thích; đổi quyền trong cài đặt hệ thống cũng không cập nhật khi quay lại.
    evidence: |-
      Trạng thái "bị từ chối" chỉ sống trong bộ điều khiển tự huỷ; Android 13+ không phân biệt "chưa hỏi" và "đã từ chối". Cần cờ "đã hỏi" lưu trên máy và kiểm lại khi app `resumed`.
    location: >-
      lib/presentation/reminders/reminder_controller.dart
    severity: medium
  - summary: >-
      Bản phát hành có R8/obfuscate có thể làm hỏng receiver hay Gson của `flutter_local_notifications`.
    evidence: |-
      Chưa có bản build release chạy trên máy; cần kiểm lịch nhắc và nhận chạm trên bản `--obfuscate` ở lượt QA Android.
    location: >-
      android/app/build.gradle.kts
    severity: medium (unverified)
  - summary: >-
      Adapter plugin thật (`zonedSchedule`, nút "Ghi ngay", `getNotificationAppLaunchDetails`) không có test tự động.
    evidence: |-
      Mọi test dùng `NotificationPlugin` giả; chỉ kiểm tay trên máy Android thật hoặc `--android-qa` mới bắt được.
    location: >-
      lib/services/impl/notifications/flutter_local_notification_plugin.dart
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Người dùng Android quen Money Manager hay quên ghi sổ; OurMoney chưa có nhắc nào, và chưa có cổng chung cho các lối vào ghi nhanh từ ngoài app.

**Approach:** Một thông báo cục bộ mỗi ngày (`flutter_local_notifications`, chạy cả khi mất mạng) vào giờ người dùng chọn, lưu theo người và theo máy ở `users/{uid}/devices/{deviceId}`; chạm thân hay nút "Ghi ngay" đưa vào cổng AD-28 (một hàm danh sách cho phép trong `lib/app/` rồi `redirect` của router áp các cổng đăng nhập, đồng ý, Hộ, vai trò).

## Boundaries & Constraints

**Always:**
- Nhắc mặc định tắt; chỉ Chủ hộ và Người ghi (kể cả tạm khoá) thấy và bật; chỉ Android (web để Story 12.3): hàng cài đặt chỉ hiện khi `ReminderScheduler.isSupported`.
- Nội dung theo Ngôn ngữ giao diện (ARB), không chứa số tiền, tên Tài khoản tiền hay Quỹ. Thân và nút "Ghi ngay" mang location `/transaction/new/expense?source=reminder`.
- Quyền thông báo bị từ chối: công tắc không bật được, có dòng giải thích cách cho phép trong hệ thống; không tự hỏi lại.
- Hẹn lại (không trùng) khi vào app, đổi ngôn ngữ, đổi giờ hay vai trò; huỷ khi tắt, đăng xuất, rời Hộ hay không còn quyền ghi. Lịch dùng báo thức không chính xác (không cần quyền báo thức chính xác).
- Hàm cổng AD-28 duy nhất: chỉ `/transaction/new/<expense|income|transfer>` kèm tuỳ chọn `template`, `source` (và không tham số nào khác) qua; còn lại về `/home`. Cổng vai trò nằm trong `authRedirect`: Người xem hay Người ghi tạm khoá vào `/transaction/new/*` thì về Home kèm snackbar "Vai trò Người xem không ghi được Giao dịch".
- Cài đặt nhắc là dữ liệu cấu hình, ghi thẳng từ client (không Command), mỗi lần chỉ ba trường `reminder_enabled`, `reminder_hour`, `reminder_minute`; Rules chỉ kiểm chủ sở hữu và hình dạng.
- Chuỗi chỉ qua ARB (`vi`, `en`); icon `Symbols.*_rounded`; `domain/` là Dart thuần; chỉ `lib/services/impl/` import plugin.

**Never:** gửi số tiền/ghi chú/tên trong thông báo; mở form khi chưa qua `redirect`; Web Push, token FCM (Story 12.3); chạy `flutter test integration_test`/`flutter drive`/bộ test đầy đủ/golden Linux ở lượt batch này.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Bật nhắc | Công tắc bật, quyền được cấp | Hẹn mỗi ngày vào giờ chọn (mặc định 20:00), lưu doc máy | Lưu doc lỗi: giữ lịch, snackbar "Không lưu được cài đặt" |
| Quyền bị từ chối | Hộp thoại hệ thống từ chối | Công tắc tắt và khoá, hiện dòng giải thích | — |
| Đổi giờ | Chọn giờ mới khi đang bật | Huỷ lịch cũ, hẹn lại, lưu | — |
| Đến giờ | Thông báo hiện | Tiêu đề/thân theo ngôn ngữ, một nút "Ghi ngay", không số tiền | — |
| Chạm thân hoặc "Ghi ngay" | App lạnh hoặc nền | Location được cổng nhận, tới S11 tab Chi qua S6 nếu khoá bật | Chưa đăng nhập → S1; chưa đồng ý → S2; chưa có Hộ → S3 |
| Location ngoài danh sách | `/settings`, `//x`, kind sai, tham số lạ | Về `/home` | — |
| Người xem / Người ghi tạm khoá | `/transaction/new/expense` | Home + snackbar | Vai trò chưa biết: chờ ở splash |
| Đăng xuất / rời Hộ | Đang bật | Huỷ nhắc cục bộ | Huỷ lỗi không chặn đăng xuất |

</intent-contract>

## Code Map

- `lib/app/router.dart` -- `authRedirect` (thêm tham số `canRecord` và cổng vai trò cho `/transaction/new/*`), `router` provider (nghe `canRecord`, đặt thông báo snackbar); `lib/app/app.dart` -- nơi gắn máy chủ lối vào ghi nhanh và bộ đối chiếu nhắc (giống `recurringGeneratorProvider`).
- `lib/app/quick_record_location.dart` (mới) -- hàm danh sách cho phép AD-28.
- `lib/domain/reminders/` (mới) -- `ReminderTime`, `ReminderSettings`, `ReminderSettingsRepository`.
- `lib/data/firestore/firestore_reminder_settings_repository.dart`, `lib/data/memory/memory_reminder_settings_repository.dart` (mới); `lib/data/device/shared_preferences_device_id_store.dart` + bản bộ nhớ (mới) -- mã máy UUID v7.
- `lib/services/reminder_scheduler.dart` (mới, cổng) và `lib/services/impl/notifications/` (mới): bộ chuyển `flutter_local_notifications` + `timezone`; bản không làm gì cho web/test.
- `lib/presentation/reminders/` (mới) -- bộ điều khiển bật/tắt/đổi giờ, hàng cài đặt; `lib/presentation/settings/settings_screen.dart` -- nhóm Nhắc ghi sổ sau Bảo mật; `lib/presentation/auth/sign_out_controller.dart` -- huỷ nhắc khi đăng xuất.
- `firestore.rules`, `test/rules/firestore.test.ts` -- luật `users/{uid}/devices/{deviceId}` (hiện bị từ chối, test "unmatched" nhắc tới nó).
- `android/app/src/main/AndroidManifest.xml`, `android/app/build.gradle*` -- `POST_NOTIFICATIONS`, receiver của plugin, desugaring; `pubspec.yaml`; `lib/l10n/app_{vi,en}.arb`.
- Tests: `test/app/quick_record_location_test.dart`, `test/app/router_test.dart` (cổng), `test/domain/reminders/`, `test/services/impl/notifications/`, `test/presentation/reminders/`, `test/data/firestore/` (mẫu đọc/ghi), `test/rules/`, `integration_test/app_test.dart` (chỉ analyze).

## Tasks & Acceptance

**Execution:**
- Cổng AD-28 và `authRedirect` -- hàm danh sách cho phép, cổng vai trò, snackbar -- một chỗ áp cổng.
- Domain, adapter, mã máy, Rules -- cài đặt nhắc theo máy -- ba trường, kiểm hình dạng.
- Cổng `ReminderScheduler` và adapter plugin, bộ đối chiếu, máy chủ lối vào -- hẹn/huỷ cục bộ, nhận chạm -- chạy cả khi offline.
- UI cài đặt, ARB, Android, test -- nhóm Nhắc ghi sổ -- unit test qua plugin giả.

**Acceptance Criteria:**
- Given Cài đặt › Nhắc ghi sổ (Chủ hộ, Người ghi, Android), when bật và chọn giờ, then xin quyền, hẹn thông báo cục bộ mỗi ngày và lưu doc `users/{uid}/devices/{deviceId}`.
- Given quyền bị từ chối, when mở cài đặt, then công tắc không bật được và có dòng giải thích.
- Given đến giờ, when thông báo hiện, then nội dung theo ngôn ngữ, không số tiền hay tên, chạm mở S11 (qua S6 nếu khoá), nút "Ghi ngay" mở S11 tab Chi; đăng xuất hay rời Hộ huỷ nhắc.
- Given một bề mặt ngoài app đưa location, when location ngoài danh sách, then về Home; `redirect` áp từng cổng (S1, S2, S3, Home + snackbar cho Người xem hoặc Người ghi tạm khoá), cả khi app lạnh hay nền.

## Spec Change Log

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: ~39 findings from 4 layers (một số trùng) — high 0, medium 4, low 3, false 2, maybe-false 2; phần còn lại gộp hoặc bác
- findings:
  - `[medium]` `[patch]` `_checkPermission` không bắt lỗi luồng cài đặt (Blind, Edge) — đã thêm try/catch.
  - `[medium]` `[patch]` Huỷ nhắc trước `signOut()`, đăng xuất lỗi thì mất nhắc đến lần mở sau (Edge) — chuyển `cancel()` sang sau khi `signOut()` thành công.
  - `[low]` `[patch]` `_pickTime` dùng `ref` sau `await` không kiểm `mounted` (Edge) — thêm `context.mounted`.
  - `[medium]` `[patch]` Múi giờ lỗi rơi về UTC, nhắc 20:00 bắn lúc 03:00 (Blind, Edge) — lùi về vị trí độ lệch cố định từ máy.
  - `[low]` `[patch]` Biểu tượng nhỏ dùng `ic_launcher` màu thành ô xám (Blind) — thêm drawable đơn sắc.
  - `[medium]` `[defer]` Trạng thái từ chối quyền không bền, không kiểm lại khi `resumed` (Blind, Edge, Intent) — ghi vào `deferred`.
  - `[medium]` `[defer]` R8/obfuscate chưa kiểm (Blind) — `deferred`, cần QA Android.
  - `[medium]` `[defer]` Adapter plugin thật không có test (Gap, Intent) — `deferred`, cần máy thật.
  - `[low]` `[reject]` `canRecord = true` mặc định ở `authRedirect` (Blind) — chỗ gọi duy nhất truyền giá trị thật; tests cũ cần mặc định.
  - `[low]` `[reject]` Lỗi nạp Hộ làm form kẹt ở splash, form bị thay khi Hộ nạp lại (Blind, Edge) — cùng cách xử lý có sẵn của `authRedirect` cho Hộ đang nạp/lỗi; không đổi hành vi hiện có.
  - `[low]` `[reject]` Lưu doc chờ khi offline (Blind, Edge) — lịch được hẹn trước khi lưu và cùng quy ước với cài đặt người dùng khác.
  - `[low]` `[reject]` Khởi tạo plugin lỗi một lần bị nhớ `false`; công tắc hiện tắt khi quyền bị thu hồi; mã máy hỏng; hai người dùng đổi tài khoản; `startsWith` trùng hình dạng route; lệch kế hoạch test với diff; định dạng 24 giờ — không thấy trong dùng thường, sửa thêm nhánh/tham số không đáng.
  - `[false]` `[reject]` Xoá tài khoản bỏ sót doc `devices` (Blind) — `delete_account.ts` gọi `listCollections()` rồi `recursiveDelete` từng collection của người dùng.
  - `[false]` `[reject]` Không có kiểm S6 trên form (Intent) — Story 12.1 đã phủ S6 mọi màn; việc kiểm tay ghi trong Verification.

## Auto Run Result

- Tóm tắt: nhắc ghi sổ hằng ngày trên Android (thông báo cục bộ, giờ chọn được, lưu theo máy ở `users/{uid}/devices/{deviceId}`, Rules mới), cổng lối vào ghi nhanh AD-28 (hàm danh sách cho phép, cổng vai trò trong `authRedirect`, snackbar), huỷ nhắc khi đăng xuất, rời Hộ hay mất quyền ghi.
- Tệp đổi: `lib/app/{quick_record_location,quick_record_entry,router,app,bootstrap,providers}.dart`, `lib/domain/reminders/`, `lib/data/{firestore,memory,device}/*reminder*|device_id*`, `lib/services/reminder_scheduler.dart`, `lib/services/impl/notifications/`, `lib/presentation/reminders/`, `settings_screen.dart`, `sign_out_controller.dart`, `firestore.rules`, Android manifest/gradle/drawable, ARB vi/en, `pubspec.yaml`, test tương ứng và `test/rules/firestore.test.ts`.
- Review: 5 bản vá (3 medium, 2 low), 3 mục hoãn, phần còn lại bị bác kèm lý do.
- Khuyến nghị review tiếp: `false`.
- Kiểm: `flutter analyze` sạch; `dart format` sạch; `check_imports` OK; `flutter test` các thư mục app, domain/reminders, services/impl/notifications, presentation/{reminders,settings,auth}, data, l10n qua; Rules 227 test qua; `integration_test` deferred to epic QA.
- Rủi ro còn lại: xem `deferred`; cần kiểm tay trên Android thật (nhắc đúng giờ khi offline, chạm thân/"Ghi ngay" lúc app lạnh và nền, S6 trước form).

## Design Notes

- Nhắc dùng `zonedSchedule` với `matchDateTimeComponents: time` và `inexactAllowWhileIdle`; múi giờ lấy bằng `flutter_timezone`. Plugin được bọc sau giao diện hẹp (`NotificationPlugin`) để test bằng bản giả.
- Cold start: `getNotificationAppLaunchDetails` cho location đầu tiên; lúc app chạy, `onDidReceiveNotificationResponse` đẩy location vào luồng. Cả hai đi qua `allowedQuickRecordLocation` rồi `router.go`.

## Verification

**Commands:**
- `flutter analyze` -- expected: No issues found
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: không có thay đổi
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test` các tệp test đã đổi (app, domain/reminders, services/impl/notifications, presentation/reminders, presentation/settings, data) -- expected: pass
- `node --test --test-concurrency=1 firestore.test.ts` trong `test/rules/` -- expected: pass
- `flutter test integration_test` (Android) và `flutter drive` (web) -- deferred to epic QA

**Manual checks (if no CLI):**
- Android thật: bật nhắc, chọn giờ, thông báo hiện đúng giờ khi mất mạng; từ chối quyền thì công tắc khoá; chạm thân và chạm "Ghi ngay" khi app lạnh và khi đang chạy nền, khoá app bật thì S6 hiện trước form; đăng xuất thì nhắc không hiện nữa.
