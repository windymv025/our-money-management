---
title: 'Story 12.3: Nhắc ghi sổ trên bản web'
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: '396f9061871ca2430f5d6fed66d86b8fd1ecc7e4'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-12-context.md'
warnings: []
deferred:
  - summary: >-
      Lớp trình duyệt thật (`FirebaseWebPushClient`, `web_reminder_scheduler_web.dart`, đăng ký worker `push/sw.js`, nhận Web Push thật) không có test tự động.
    evidence: |-
      Test dùng `WebPushClient` giả; headless Chrome không cấp được quyền thông báo và FCM không chạy trên Emulator. Chỉ kiểm tay trên Chrome và Safari iPhone với khoá VAPID của `dev`.
    location: >-
      lib/services/impl/push/
    severity: medium (unverified)
  - summary: >-
      Truy vấn nhóm `devices.reminder_enabled` cần chỉ mục thật; Emulator không bắt buộc chỉ mục.
    evidence: |-
      Nếu `firestore.indexes.json` không được deploy lên `dev` hoặc `prod`, `sendDueReminders` lỗi `FAILED_PRECONDITION` mỗi lượt. Cần `--only firestore:indexes` cùng lượt deploy Functions.
    location: >-
      firestore.indexes.json
    severity: medium (unverified)
  - summary: >-
      CI chưa truyền `WEB_PUSH_VAPID_KEY`, nên bản web build ở CI và `dev` chưa có hàng nhắc cho đến khi thêm biến repo và dòng `--dart-define` trong workflow bằng tay.
    evidence: |-
      Session không được sửa `.github/`; việc này ghi ở docs/firebase-environments.md.
    location: >-
      .github/workflows/
    severity: medium
  - summary: >-
      `sendDueReminders` đọc mọi thiết bị đang bật và xử lý tuần tự mỗi 5 phút (timeout 120 giây).
    evidence: |-
      Với quy mô hộ gia đình là vài chục thiết bị; nếu số người dùng lớn lên cần chia nhỏ truy vấn và chạy song song có giới hạn.
    location: >-
      functions/src/commands/send_due_reminders.ts
    severity: low
---

<intent-contract>

## Intent

**Problem:** Người dùng iPhone ghi sổ qua bản web không có nhắc ghi sổ như người dùng Android (Story 12.2), nên dễ quên ghi.

**Approach:** Bản web đăng ký Web Push (FCM) khi bật công tắc "Nhắc ghi sổ", lưu token, múi giờ và giờ nhắc ở `users/{uid}/devices/{deviceId}`; một Command theo lịch `sendDueReminders` đọc các thiết bị đến giờ và gửi Web Push theo ngôn ngữ của người dùng; chạm thông báo mở S11 tab Chi qua cổng AD-28.

## Boundaries & Constraints

**Always:**
- Hàng cài đặt dùng chung với Story 12.2 (`ReminderSection`); trên web ghi chú "Có thể trễ hoặc không tới; cần mạng lúc đến giờ". Chỉ Chủ hộ và Người ghi (kể cả tạm khoá) thấy.
- Safari iPhone chưa thêm vào màn hình chính, hoặc iOS < 16.4, hoặc trình duyệt không có Web Push: công tắc tắt và khoá, có dòng lý do và cách thêm vào màn hình chính.
- Bản build không có khoá `WEB_PUSH_VAPID_KEY` thì không có hàng nhắc (không nửa vời).
- Token và múi giờ do client ghi thẳng vào `devices/{deviceId}` (Rules chỉ kiểm chủ sở hữu và hình dạng: `push_token` 1–4096 ký tự, `time_zone` 1–64); `reminder_last_sent_on` chỉ server ghi.
- `sendDueReminders`: chạy mỗi 5 phút; đến hạn từ giờ đặt đến 30 phút sau (múi giờ của thiết bị), tối đa một lần mỗi ngày địa phương; chỉ gửi khi người dùng chưa xoá tài khoản và còn là Chủ hộ hoặc Người ghi đang hoạt động; ngôn ngữ theo `users/{uid}.locale`; nội dung không số tiền, ghi chú hay tên (AD-15); token chết thì xoá; mỗi lượt có gửi hoặc lỗi ghi một log có cấu trúc và một dòng `audit_log` (chỉ đếm và mã thiết bị, không token); lượt không có gì thì không ghi.
- Đăng xuất xoá token ở tài liệu thiết bị rồi ở trình duyệt, khi còn đăng nhập (AD-15); tắt nhắc hay hết quyền ghi cũng bỏ token.
- Worker `web/push/sw.js` ở phạm vi `/push/` (không thay worker vỏ app của Story 1.9); chạm thông báo luôn mở `/transaction/new/expense?source=reminder`, không lấy nơi đến từ tin nhắn.
- Chuỗi chỉ qua ARB (`vi`, `en`); chỉ `lib/services/impl/` import `firebase_messaging`.

**Never:** gửi số tiền/ghi chú/tên trong thông báo; Android dùng Web Push (Android vẫn là thông báo cục bộ); chạy `flutter test integration_test`/`flutter drive`/bộ test đầy đủ/golden Linux ở lượt batch này; sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Bật nhắc (web) | Công tắc bật, trình duyệt cho phép | Đăng ký token, lưu `reminder_*`, `push_token`, `time_zone` | Lưu lỗi: snackbar "Không lưu được cài đặt" |
| Quyền bị từ chối | Trình duyệt từ chối | Công tắc tắt, dòng giải thích theo cài đặt trang web | Không hỏi lại tự động |
| Safari iPhone chưa ghim / iOS < 16.4 | Mở cài đặt | Công tắc tắt khoá, lý do và cách thêm vào MH chính | Không xin quyền |
| Token đổi | Mở app khi bật | Lưu token mới | — |
| Tắt nhắc | Công tắc tắt | Bỏ token ở trình duyệt và tài liệu | Lỗi xoá không chặn |
| Đến giờ | `sendDueReminders` chạy | Gửi một Web Push theo ngôn ngữ, ghi `reminder_last_sent_on` | Token chết: xoá token; lỗi khác: đếm, thử lại lượt sau trong 30 phút |
| Chưa đến giờ, quá 30 phút, đã gửi hôm nay | — | Không gửi | — |
| Người xem, đã rời Hộ, tài khoản đã xoá | — | Không gửi | — |
| Chạm thông báo | Cửa sổ có sẵn hoặc không | Mở S11 tab Chi (qua S6 nếu khoá bật) | Chưa đăng nhập → S1 … như AD-28 |
| Đăng xuất | Đang bật | Xoá token ở tài liệu và trình duyệt | Quá 5 giây hoặc lỗi: bỏ qua, đăng xuất tiếp |

</intent-contract>

## Code Map

- `lib/services/reminder_scheduler.dart` -- thêm `ReminderMode` (`none/local/webPush/needsHomeScreen/unsupportedBrowser`), `PushRegistration`, `mode`, `registerPush()`.
- `lib/services/impl/push/` (mới) -- `web_reminder_mode.dart` (hàm thuần chọn chế độ theo UA, iOS ≥ 16.4, standalone), `web_push_reminder_scheduler.dart`, `web_push_client.dart` (cổng), `firebase_web_push_client.dart` (`firebase_messaging` `register`/`unregister`, worker `push/sw.js`), `web_reminder_scheduler_web.dart` + `_stub.dart` (js_interop, import có điều kiện), `device_push_service.dart` (xoá token khi đăng xuất).
- `lib/app/bootstrap.dart` (dart-define `WEB_PUSH_VAPID_KEY`, chọn bộ nhắc web), `lib/app/providers.dart` (`pushService` thật).
- `lib/domain/reminders/` + `lib/data/{firestore,memory}/*reminder*` -- `pushToken`, `timeZone`, `clearPushToken`.
- `lib/presentation/reminders/reminder_controller.dart` (đăng ký/lưu token, bỏ token, `reminderAvailable` theo `mode`), `reminder_section.dart` (ghi chú web, khoá có lý do); `lib/l10n/app_{vi,en}.arb`.
- `web/push/sw.js` (mới) -- hiện thông báo, mở form Chi.
- `functions/src/commands/send_due_reminders.ts` (mới, `onSchedule`), `functions/src/index.ts`, `functions/src/command/logger.ts`, `firestore.indexes.json` (field override `devices.reminder_enabled`), `firestore.rules` (`push_token`, `time_zone`).
- `pubspec.yaml` (`firebase_messaging` 17.1.0), spine §Stack, `docs/firebase-environments.md`.
- Tests: `test/services/impl/push/`, `test/presentation/reminders/reminder_ui_test.dart`, `test/data/firestore/firestore_reminder_settings_repository_test.dart`, `test/app/bootstrap_test.dart`, `functions/test/send_due_reminders.test.ts`, `test/rules/firestore.test.ts`.

## Tasks & Acceptance

**Execution:**
- Cổng `ReminderScheduler` và bộ nhắc web -- chọn chế độ, đăng ký Web Push -- ghi token và múi giờ cùng cài đặt.
- Rules, chỉ mục, Command `sendDueReminders`, worker `push/sw.js` -- gửi và hiện nhắc -- tần suất 5 phút, cửa sổ 30 phút.
- UI, ARB, đăng xuất -- hàng cài đặt trên web, lý do khoá, xoá token -- test đơn vị.

**Acceptance Criteria:**
- Given bản web, Cài đặt › Nhắc ghi sổ, when bật công tắc, then xin quyền trình duyệt, đăng ký Web Push, lưu token và giờ ở `users/{uid}/devices/{deviceId}`, có chú thích "Có thể trễ hoặc không tới; cần mạng lúc đến giờ".
- Given Safari iPhone chưa thêm vào màn hình chính hoặc iOS < 16.4, when mở cài đặt, then công tắc tắt, lý do đọc được, có cách thêm vào màn hình chính.
- Given `sendDueReminders` chạy, when có thiết bị đến giờ, then gửi Web Push theo ngôn ngữ ở `users/{uid}`, không số tiền hay tên; ghi log có cấu trúc và `audit_log`.
- Given chạm thông báo, then mở S11 tab Chi (qua S6 nếu khoá bật); đăng xuất thì xoá token của thiết bị.

## Spec Change Log

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: 24 findings sau khi gộp mục trùng của 4 lớp — high 0, medium 5, low 13, false 3, maybe-false 3 (một mục khuyết tật mỗi dòng)
- findings:
  - `[medium]` `[patch]` Ghi `reminder_last_sent_on` lỗi sau khi đã gửi bị đếm là lỗi gửi và gửi lại mỗi 5 phút trong 30 phút (Blind, Edge, Gap) — tách `markSent` khỏi `try` gửi; đã gửi thì vẫn tính là đã gửi.
  - `[medium]` `[patch]` Bật nhắc mà `registerPush` trả `null` thì công tắc bật nhưng không bao giờ có push (Blind, Edge) — trên web không lưu và trả `false` (snackbar "Không lưu được cài đặt"); thêm test.
  - `[medium]` `[patch]` `onRegistered.first` có thể không phát khi trình duyệt đã đăng ký, future treo gây lỗi không bắt (Edge) — đổi sang `getToken`/`deleteToken` trả lời ngay, có `timeout`.
  - `[medium]` `[patch]` Đăng xuất khi tài liệu thiết bị chưa có: `update` bị Rules từ chối và báo lỗi thừa (Edge) — đọc tài liệu trước, không có token thì bỏ qua.
  - `[medium]` `[patch]` Không có test cho payload FCM và worker `sw.js` (Gap) — tách `buildFcmMessage`, thêm `functions/test/push_worker.test.ts` chạy `sw.js` trong `vm`.
  - `[low]` `[patch]` `languageOf` đọc lại tài liệu người dùng đã đọc ở `mayRecord` (Blind) — gộp thành một lần đọc mỗi người mỗi lượt.
  - `[medium]` `[defer]` Lớp trình duyệt thật không có test (Gap, Intent, Blind) — `deferred`, cần kiểm tay.
  - `[medium]` `[defer]` Chỉ mục nhóm `devices.reminder_enabled` chưa kiểm (Gap) — `deferred`, deploy chỉ mục lên `dev`.
  - `[medium]` `[defer]` CI chưa có `WEB_PUSH_VAPID_KEY` (Blind, Intent) — `deferred`, việc tay ở `.github/`.
  - `[low]` `[defer]` Quy mô truy vấn và timeout 120 giây (Blind, Edge) — `deferred`, chỉ đáng khi đông người dùng.
  - `[low]` `[reject]` Token ở tài liệu còn lại khi mất quyền ghi (Edge) — máy chủ kiểm vai trò trước mỗi lần gửi và trình duyệt đã bỏ token; không có nhắc nào tới.
  - `[low]` `[reject]` Tắt-bật nhanh làm xoá nhầm token mới (Edge) — hiếm, tự lành ở lần mở app sau (bộ đối chiếu lưu lại token khác).
  - `[low]` `[reject]` Hai nơi cùng xoá token và `copyWith` không xoá được (Blind) — trùng lặp vô hại; sửa thêm nhánh không đáng.
  - `[low]` `[reject]` `client.navigate` lỗi với cửa sổ không do worker điều khiển nên mở thêm cửa sổ (Edge, Blind) — đã có nhánh dự phòng `openWindow`; hành vi chấp nhận được.
  - `[low]` `[reject]` Cửa sổ ân hạn bị cắt ở nửa đêm khi giờ đặt 23:45 (Edge) — lần thử lại chỉ mất khi gửi lỗi tạm thời; thêm xử lý modulo không đáng.
  - `[low]` `[reject]` Lượt chỉ xoá token chết ghi audit "succeeded" không có mục tiêu (Edge) — thay đổi trạng thái dữ liệu nên ghi là hợp lý.
  - `[low]` `[reject]` Du lịch đổi múi giờ, DST, tạo `Intl.DateTimeFormat` mỗi thiết bị (Blind) — múi giờ cập nhật mỗi lần mở app; chi phí không đáng kể ở quy mô này.
  - `[low]` `[reject]` Rules không kiểm định dạng `time_zone` (Blind) — máy chủ bỏ qua múi giờ sai; test Rules đã có ca "refuses to change a field the server owns".
  - `[low]` `[reject]` Thiếu `pushsubscriptionchange`, `unregister` không gỡ worker, chuỗi "Thêm vào MH chính" (Blind) — bộ đối chiếu lưu token mới ở lần mở app; chuỗi dùng đúng nhãn iOS tiếng Việt như S5.
  - `[false]` `[reject]` Đường dẫn chạm `/transaction/new/expense` có thể sai vì chiến lược URL (Blind) — `lib/main.dart:14` dùng `usePathUrlStrategy()` và router có route này từ Story 12.2.
  - `[false]` `[reject]` ID thiết bị trong audit là dữ liệu cá nhân (Blind) — là UUID ngẫu nhiên do app tạo, khớp mẫu `SAFE_ID` của audit; không mang số tiền hay tên (AD-15).
  - `[false]` `[reject]` Hàng nhắc hiện dù thiếu khoá VAPID (Intent) — khi thiếu khoá `mode` là `none` và hàng ẩn (có test).
  - `[maybe-false]` `[reject]` Lệch chữ "service worker của Story 1.9" (Intent) — đã ghi trong Design Notes; sửa spec không thuộc phạm vi vòng này.
  - `[maybe-false]` `[reject]` Cổng AD-28/S6 cho lần mở lạnh từ worker chưa có test trong diff (Intent) — router và khoá app đã có test ở 12.1 và 12.2; việc kiểm tay ghi ở Verification.
  - `[maybe-false]` `[reject]` Thiếu ARB riêng cho lỗi đăng ký thất bại (Blind) — dùng lại "Không lưu được cài đặt", đủ cho trường hợp hiếm.

## Auto Run Result

- Tóm tắt: nhắc ghi sổ trên bản web bằng Web Push (FCM): công tắc ở Cài đặt (chú thích "Có thể trễ hoặc không tới", khoá có lý do ở Safari iPhone chưa ghim, iOS < 16.4 hay trình duyệt không hỗ trợ), token và múi giờ lưu ở `users/{uid}/devices/{deviceId}`, Command theo lịch `sendDueReminders` (mỗi 5 phút, cửa sổ 30 phút, một lần mỗi ngày địa phương, log có cấu trúc và `audit_log`), worker `web/push/sw.js` mở form Chi khi chạm, đăng xuất xoá token.
- Tệp đổi: `lib/services/reminder_scheduler.dart`, `lib/services/impl/push/` (mới), `lib/app/{bootstrap,providers}.dart`, `lib/domain/reminders/`, `lib/data/{firestore,memory}/*reminder*`, `lib/presentation/reminders/`, ARB vi/en, `web/push/sw.js`, `functions/src/commands/send_due_reminders.ts`, `index.ts`, `logger.ts`, `firestore.rules`, `firestore.indexes.json`, `pubspec.yaml` và `pubspec.lock` (`firebase_messaging` 17.1.0), spine §Stack, `docs/firebase-environments.md`, test tương ứng.
- Review: 6 bản vá (5 medium, 1 low), 4 mục hoãn, phần còn lại bị bác kèm lý do.
- Khuyến nghị review tiếp: `false`.
- Kiểm: `flutter analyze` sạch; `dart format` sạch; `check_imports` OK; `flutter test` các thư mục reminders, services/impl/push, app, sign_out_dialog, data/firestore reminder qua; `functions` lint, build, test `send_due_reminders` và `push_worker` qua; Rules 230 test qua; `integration_test` deferred to epic QA.
- Rủi ro còn lại: xem `deferred`; cần kiểm tay trên Chrome và Safari iPhone với khoá VAPID của `dev`, và deploy Rules, chỉ mục, Functions lên `dev` thì mới có nhắc thật.

## Design Notes

- **Worker tách riêng:** `firebase_messaging` web đăng ký worker bằng `serviceWorkerScriptPath`; một phạm vi chỉ có một worker, nên worker push đặt ở `web/push/sw.js` (phạm vi `/push/`) và worker vỏ app của Story 1.9 giữ phạm vi `/`. Đây là chỗ lệch nhẹ so với chữ "qua service worker của Story 1.9" của story; hành vi (Web Push qua một service worker, ngoại tuyến vẫn giữ vỏ app) không đổi.
- **Tần suất:** mỗi 5 phút, cửa sổ 30 phút, một lần mỗi ngày địa phương (`reminder_last_sent_on`). Bật nhắc sau giờ đặt trong cùng 30 phút có thể nhận ngay một nhắc; chấp nhận.
- **Khoá VAPID** là khoá công khai, truyền bằng `--dart-define=WEB_PUSH_VAPID_KEY`; thêm biến repo và dòng define trong workflow là việc làm tay (`.github/`), ghi ở `docs/firebase-environments.md`.
- **Triển khai:** cần deploy Rules, chỉ mục và Functions lên `dev` (script `--batch` làm sau khi merge); Cloud Scheduler API bật cùng lần deploy.

## Verification

**Commands:**
- `flutter analyze` -- expected: No issues found
- `dart format --output=none --set-exit-if-changed` trên các tệp Dart đã đổi -- expected: không có thay đổi
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test test/services/impl/push test/presentation/reminders test/data/firestore/firestore_reminder_settings_repository_test.dart test/app` -- expected: pass
- `node --test test/send_due_reminders.test.ts` trong `functions/`, `npm --prefix functions run lint`, `npm --prefix functions run build` -- expected: pass
- `node --test --test-concurrency=1 firestore.test.ts` trong `test/rules/` -- expected: pass
- `flutter test integration_test` (Android) và `flutter drive` (web) -- deferred to epic QA

**Manual checks (if no CLI):**
- Chrome (desktop hoặc Android) trên bản build có `WEB_PUSH_VAPID_KEY` của `dev`: bật nhắc, cho phép thông báo, thấy `push_token` ở tài liệu thiết bị; đặt giờ gần, chờ `sendDueReminders` (hoặc chạy tay) và nhận thông báo; chạm thì mở form Chi; đăng xuất thì token biến mất.
- Safari iPhone (iOS ≥ 16.4): trong tab thì công tắc khoá kèm hướng dẫn; thêm vào màn hình chính rồi bật và nhận nhắc.
