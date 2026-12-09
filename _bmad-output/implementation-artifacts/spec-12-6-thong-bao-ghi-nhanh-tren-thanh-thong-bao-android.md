---
title: 'Story 12.6: Thông báo ghi nhanh trên thanh thông báo Android'
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: '9ab2b7dcfdf316fb51d8bedfeef2fb8a99f0d48d'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-12-context.md'
warnings: []
deferred:
  - summary: >-
      Phần Kotlin (`QuickNotification`, receiver khởi động, kênh `MainActivity`) không có test tự động; khởi động lại máy cũng hiện lại thông báo cho người đã mất quyền ghi cho đến lần mở app kế.
    evidence: |-
      Chỉ biên dịch được Kotlin; receiver không đọc dữ liệu sổ nên không biết Vai trò (đúng ý AC). Cần kiểm tay hoặc `--android-qa`.
    location: >-
      android/app/src/main/kotlin/com/ourmoney/app/QuickNotification.kt
    severity: medium
  - summary: >-
      Đổi quyền hay bật lại kênh trong cài đặt hệ thống không làm S34 cập nhật, và thông báo không hiện lại khi quay về app, đến lần mở app kế.
    evidence: |-
      Trạng thái chỉ nạp khi mở S34 và bộ đối chiếu chỉ chạy khi đổi đăng nhập/Vai trò/ngôn ngữ; cùng khoảng trống đã ghi ở Story 12.2. Cần nghe `resumed`.
    location: >-
      lib/presentation/quick_notification/quick_notification_controller.dart
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Người dùng Android muốn kéo thanh thông báo xuống là ghi được một khoản, không phải tìm app.

**Approach:** Công tắc "Thông báo ghi nhanh" ở Cài đặt (chỉ Android, Chủ hộ và Người ghi, mặc định tắt, lưu trên máy). Bật thì xin quyền thông báo qua `ReminderScheduler` (cùng luồng Story 12.2), rồi app đưa nhãn đã dịch và ba location xuống phần Kotlin, nơi `QuickNotification` hiện thông báo `ongoing` trên kênh "Ghi nhanh" mức thấp. Tay Kotlin (không dùng plugin) để `BroadcastReceiver` `BOOT_COMPLETED`/`MY_PACKAGE_REPLACED` hiện lại được từ kho nhãn mà không cần Dart; chạm đi qua lối vào AD-28 như widget.

## Boundaries & Constraints

**Always:**
- Nội dung chỉ tên app, "Chạm để ghi một khoản", nút Chi/Thu/Chuyển khoản; không số tiền, ghi chú, tên Tài khoản tiền/Danh mục/Quỹ/Hộ. Nút → `/transaction/new/<kind>?source=notification`, thân → Chi. Native không ghi sổ.
- Bật khi quyền bị từ chối: công tắc về tắt, dòng giải thích và nút "Mở cài đặt hệ thống". Quyền hay kênh bị tắt sau đó: mở S34 thấy công tắc tắt kèm lý do; không xin lại.
- Hiện lại khi mở app, đổi ngôn ngữ; gỡ và tắt công tắc khi đăng xuất, rời/bị xoá khỏi Hộ, hoặc Vai trò là Người xem. Người xem không thấy mục.
- Chuỗi qua ARB (`vi`, `en`); chỉ Android (`isSupported`).

**Never:** dữ liệu sổ trong thông báo hay kho native; Web; chạy `flutter test integration_test`, `flutter drive`, bộ test đầy đủ, golden Linux ở lượt batch này.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Bật | Quyền được cấp | Hiện thông báo, công tắc bật | — |
| Từ chối | Quyền bị từ chối | Công tắc tắt, dòng lý do, nút mở cài đặt | — |
| Quyền bị thu hồi sau | Đã bật, quyền mất | Mở S34: công tắc tắt kèm lý do | Không xin lại |
| Đăng xuất / hết Hộ / Người xem | Đang bật | Gỡ thông báo, tắt công tắc | Lỗi gỡ không chặn |
| Đổi ngôn ngữ | Đang bật | Hiện lại nhãn mới | — |
| Khởi động / cập nhật máy | Công tắc bật | Receiver hiện lại từ kho nhãn | Kho hỏng → không hiện |

</intent-contract>

## Code Map

- `lib/domain/quick_notification/quick_notification_data.dart` (mới) -- nhãn và ba nút (dùng lại `QuickRecordWidgetButton`), JSON.
- `lib/services/quick_notification.dart` (cổng + bản không làm gì), `lib/services/impl/notifications/method_channel_quick_notification.dart` (mới) -- kênh `com.ourmoney.app/quick_notification`.
- `lib/presentation/quick_notification/` (mới) -- bộ đối chiếu, bộ điều khiển công tắc, mục Cài đặt; `settings_screen.dart` thêm mục; `app.dart` nghe bộ đối chiếu; `providers.dart`, `bootstrap.dart` nối.
- `lib/app/quick_record_location.dart` -- `notificationRecordLocation`; `lib/presentation/auth/sign_out_controller.dart` -- gỡ khi đăng xuất.
- Android: `QuickNotification.kt` + `QuickNotificationBootReceiver.kt` (mới), `MainActivity.kt` (kênh), `AndroidManifest.xml`, `res/values*/strings.xml` (kênh).
- `lib/l10n/app_{vi,en}.arb` -- `quickNotification*`. Tests: `test/domain/quick_notification/`, `test/presentation/quick_notification/`, `test/services/impl/notifications/`, fake `test/support/fake_quick_notification.dart`.

## Tasks & Acceptance

**Execution:**
- Domain, cổng, adapter, Kotlin, ARB, bộ đối chiếu và mục Cài đặt như Code Map.
- Test đơn vị qua cổng giả (bật, tắt, gỡ khi đăng xuất và đổi Vai trò, nội dung không có dữ liệu sổ), widget test cho công tắc và luồng quyền.

**Acceptance Criteria:**
- Given Cài đặt › Ghi nhanh, when bật và quyền được cấp, then thông báo hiện với ba nút; từ chối thì công tắc tắt kèm "Mở cài đặt hệ thống".
- Given chạm nút hay thân, when app mở, then location qua cổng AD-28; không ghi gì.
- Given đăng xuất, rời Hộ, Người xem hoặc đổi ngôn ngữ, when đang bật, then gỡ và tắt (hoặc hiện lại với nhãn mới).

## Spec Change Log

## Auto Run Result

- Tóm tắt: thông báo ghi nhanh `ongoing` trên kênh "Ghi nhanh" mức thấp (Kotlin `QuickNotification`), ba nút Chi/Thu/Chuyển khoản và thân đi qua cổng AD-28 (`?source=notification`); công tắc ở Cài đặt (Chủ hộ, Người ghi, Android, mặc định tắt, lưu trên máy), xin quyền qua `ReminderScheduler`; hiện lại khi mở app, đổi ngôn ngữ, khởi động và cập nhật máy (receiver Kotlin từ kho nhãn); gỡ và tắt khi đăng xuất, hết Hộ, Người xem hoặc Người ghi tạm khoá.
- Tệp đổi: `lib/domain/quick_notification/`, `lib/services/quick_notification.dart` và adapter MethodChannel, `lib/presentation/quick_notification/`, `settings_screen.dart`, `app.dart`, `providers.dart`, `bootstrap.dart`, `sign_out_controller.dart`, `quick_record_location.dart`, ARB vi/en, Android (`QuickNotification.kt`, `QuickNotificationBootReceiver.kt`, `MainActivity.kt`, manifest, strings), test và fake tương ứng.
- Review: 3 bản vá, 2 mục hoãn, phần còn lại bị bác kèm lý do.
- Khuyến nghị review tiếp: `false`.
- Kiểm: `flutter analyze` sạch; `dart format lib test` sạch; `check_imports` OK; `flutter test` test/domain/quick_notification, presentation/quick_notification, services/impl/notifications, presentation/reminders, presentation/settings qua; Kotlin biên dịch được trước bản vá cuối (bản vá chỉ thêm try/catch); `integration_test` deferred to epic QA; kiểm tay trên máy Android thật và Money Manager 4.13.3 chưa làm.
- Rủi ro còn lại: Kotlin chưa chạy trên máy thật; xem `deferred`.

## Design Notes

- AC ghi `flutter_local_notifications`; dùng Kotlin trực tiếp vì thông báo `ongoing` đã hiện không được plugin hẹn lại sau khởi động, còn receiver cần hiện lại không qua Dart. Câu giải thích trước hộp thoại quyền là dòng phụ của công tắc, vì luồng Story 12.2 không có hộp thoại riêng.
- Kiểm tay trên Android thật (Android 13 và 14+, ba nút, khoá app, khởi động lại, `flutter install` đè, vuốt bỏ rồi mở app) và Money Manager 4.13.3 có ghi nhanh từ thanh thông báo hay không: chưa kiểm được ở lượt không người, ghi sau.

## Verification

**Commands:**
- `flutter analyze`; `dart format --output=none --set-exit-if-changed lib test`; `dart run tool/check_imports.dart`
- `flutter test test/domain/quick_notification test/presentation/quick_notification test/services/impl/notifications` -- expected: pass
- `flutter test integration_test` (Android) và `flutter drive` (web) -- deferred to epic QA
