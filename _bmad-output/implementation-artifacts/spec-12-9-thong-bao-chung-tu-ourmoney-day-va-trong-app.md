---
title: 'Story 12.9: Thông báo chung từ OurMoney (đẩy và trong app)'
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: '41e2e40fd739682d1bb398805eb9673faec94b53'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-12-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Chủ sản phẩm cần gửi một thông báo tới mọi người dùng (đẩy và banner ở Home), soạn và hẹn giờ trên Firebase Console, không viết code mỗi lần gửi; sau này chạy flash sale cho Gói trả phí.

**Approach:** Topic FCM `announcements_vi|_en` (Android đăng ký trên máy qua `firebase_messaging`; web qua Command `setAnnouncementTopic` chỉ đọc token từ document thiết bị của người gọi); banner `announcement-banner` ở Home từ khoá Remote Config của AD-29 qua `FeatureFlags`; một hàm kiểm route cạnh cổng AD-28; hàng công tắc ở S34; kênh Android `announcements`; `docs/announcements.md`.

## Boundaries & Constraints

**Always:**
- Nội dung giống nhau cho mọi người, không dữ liệu sổ; Analytics chỉ mang `announcement_id`, chỉ sau đồng ý, web không gửi.
- Không bao giờ xin quyền thông báo lúc khởi động chỉ vì thông báo chung; xin quyền qua luồng chung của Story 12.2.
- Giá trị Remote Config sai → không banner, không crash, cảnh báo không nội dung qua `ErrorReporter`; văn bản là chữ thường (bỏ ký tự điều khiển).
- Route chỉ qua danh sách cho phép (`/home`, `/book`, `/reports`, `/accounts`, `/plan[?offering=<id>]`), còn lại `/home`; rồi qua `redirect`; `/plan` chưa có màn → `/home`; không mở URL ngoài; web chỉ cùng origin.
- Chỉ `lib/services/impl/` import `firebase_messaging`; ARB `vi`, `en`; không token màu mới.
- Công tắc theo thiết bị: Android lưu trên máy, web lưu `announcements_enabled` ở `users/{uid}/devices/{deviceId}` (Rules thêm trường + test); công tắc chỉ tắt đẩy, banner vẫn hiện.

**Never:** Command gửi thông báo, RevenueCat, đọc token từ client, chạy `flutter test integration_test`, `flutter drive`, bộ test đầy đủ, golden Linux ở lượt batch này.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đăng ký topic Android | Đăng nhập, công tắc bật, mở app hoặc đổi ngôn ngữ | Một topic theo ngôn ngữ; đổi ngôn ngữ huỷ topic cũ | Lỗi mạng chạy lại sau |
| Tắt công tắc / đăng xuất | Android | Huỷ topic | Lỗi không chặn |
| Web | Có token, công tắc bật | Gọi `setAnnouncementTopic` (`deviceId`, `enabled`, `language`) | Không có token → không làm gì |
| Banner hợp lệ | Trong [start, end), Gói khớp, chưa ẩn | Hiện ở Home dưới Period card/banner AI, trên Ghi nhanh | — |
| Khoá sai | id sai dạng, tiêu đề > 60, nội dung > 160, CTA > 24, ngày sai/thiếu múi giờ, start ≥ end | Không banner | Cảnh báo không nội dung |
| Route lạ | `https://x`, `/x`, query lạ, `offering` sai dạng | `/home` | — |
| ✕ | Chạm | Ẩn, nhớ 20 mã gần nhất trên máy; tiêu điểm sang "Ghi nhanh" | — |

</intent-contract>

## Code Map

- `lib/app/announcement_location.dart` (mới) -- `allowedAnnouncementLocation(String?)` cạnh `quick_record_location.dart`; nối với tap thông báo trong `quick_record_entry.dart` (hoặc tệp cùng cấp), `router.dart` `redirect`.
- `lib/services/feature_flags.dart`, `lib/services/impl/firebase/firebase_feature_flags.dart`, `remoteconfig.template.json` -- thêm 10 khoá `announcement_*` (mặc định đóng gói, hai bên bằng nhau).
- `lib/domain/announcements/` (mới) -- `Announcement` đọc/kiểm khoá, `announcementToShow` (đồng hồ, audience, đã ẩn, ngôn ngữ).
- `lib/presentation/home/announcement_banner.dart` (mới), `home_body.dart` -- banner dưới Period card/AI, trên Ghi nhanh; kho "đã ẩn" (SharedPreferences, `lib/data/device/`).
- `lib/services/analytics_service.dart`, `lib/services/impl/firebase/firebase_analytics_service.dart` -- `logEvent` chỉ `announcement_id`.
- `lib/services/announcement_messaging.dart` (mới) + `lib/services/impl/push/` -- cổng topic Android, kênh `announcements`, tin foreground qua `flutter_local_notifications`, tap; `AndroidManifest.xml` `default_notification_channel_id`.
- `lib/presentation/announcements/` (mới) -- controller, bộ đồng bộ topic (đăng nhập, ngôn ngữ, công tắc, đăng xuất), `AnnouncementSection` trong `settings_screen.dart` sau `QuickTileSection`.
- `lib/domain/reminders/`, `lib/data/firestore/firestore_reminder_settings_repository.dart` -- `announcements_enabled` ở device doc.
- `functions/src/commands/set_announcement_topic.ts`, `functions/src/index.ts`, `functions/test/set_announcement_topic.test.ts` -- Command bằng `defineCommand`; `firestore.rules` (`devices` thêm `announcements_enabled`) + `test/rules/firestore.test.ts`.
- `web/push/sw.js` -- tin thông báo chung: `announcement_id`, `route` cùng origin qua danh sách cho phép; `functions/test/push_worker.test.ts` mẫu test.
- `lib/l10n/*.arb`, `DESIGN.md` (`announcement-banner`) + test design-md, `docs/announcements.md`, `integration_test/` (viết, chỉ analyze), goldens Windows của Home có banner.

## Tasks & Acceptance

**Execution:**
- Các tệp ở Code Map -- thực hiện theo từng AC của Story 12.9 trong `epics.md`.
- Unit/widget/Command/Rules test như AC test của story; golden Home có banner (sáng, tối, compact) Windows; `integration_test` viết, kiểm `flutter analyze`.

**Acceptance Criteria:**
- Như Story 12.9 trong `epics.md` (đăng ký topic, Command web, hàng S34, quyền, kênh, tap/route, khoá Remote Config, banner, audience, khoá sai, ✕/CTA, offline, flash sale, dữ liệu đi ra, đăng xuất, hiển thị/a11y, test, `docs/announcements.md`).

## Spec Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: ~45 findings (4 layers) — high 0, medium 2, low 5, false 0, maybe-false 0 (rest rejected, see below)
- findings:
  - `[medium]` `patch` bật/tắt công tắc web ghi đè nhắc ghi sổ khi đọc cài đặt lỗi — `_current()` trả null, không ghi gì; có test.
  - `[medium]` `patch` adapter `FirebaseAnnouncementMessaging` và `FunctionsAnnouncementTopicCommand` không có test — thêm hai tệp test.
  - `[low]` `patch` ngày không có thật (2026-02-30) bị làm tròn — kiểm lại ngày; ký tự điều khiển dính chữ — đổi thành dấu cách; cảnh báo khoá sai lặp lại mỗi lần dựng lại — nhớ chữ ký đã báo; `announcement_id` từ push không kiểm dạng — dùng `isAnnouncementId` (cả `sw.js`).
  - `[reject]` hai thiết bị/yêu cầu chạy song song (đua `watch`, `dismiss`, `applyOnDevice`), FCM lỗi sau commit để lại `announcement_topic` lệch, xoá token chết có thể xoá token mới — hiếm, lệnh gọi lặp lại idempotent, cùng mẫu với nhắc ghi sổ (Story 12.3).
  - `[reject]` banner quá hạn khi Home vẫn mở, không có hẹn giờ — AC chỉ yêu cầu biến mất khi Home dựng lại hoặc app trở lại foreground.
  - `[reject]` tin Console không có `announcement_id` bị bỏ qua hoặc mở form ghi — `announcement_id` là dữ liệu bắt buộc theo AC và `docs/announcements.md`.
  - `[reject]` công tắc mặc định bật nhưng chưa có quyền Android 13 — AC: không xin quyền lúc khởi động; hàng S34 hiện dòng cần cho phép.
  - `[reject]` gap test chọn nền tảng ở `bootstrap`, danh sách route nhân đôi Dart/JS, thiếu golden mở rộng/200%, ghi chú spine §Stack đã có, docs bổ sung (rollback, troubleshooting) — cùng mẫu với các story trước hoặc hoãn sang QA epic.

## Auto Run Result

- Tóm tắt: topic FCM `announcements_vi|_en` (Android trên máy qua `firebase_messaging`, web qua Command `setAnnouncementTopic`), banner Home từ Remote Config (10+ khoá `announcement_*`), hàm kiểm route `allowedAnnouncementLocation`, hàng công tắc ở S34, kênh Android `announcements`, `sw.js` hiện tin Console, `docs/announcements.md`, bbốn sự kiện Analytics chỉ có `announcement_id`.
- Tệp đổi: xem `git show` của commit story; ~60 tệp (lib, test, functions, firestore.rules, web/push/sw.js, AndroidManifest, remoteconfig.template.json, docs, integration_test).
- Review: 7 bản vá (2 medium, 5 low), 0 hoãn, phần còn lại bị bác kèm lý do ở trên.
- Khuyến nghị review tiếp: `false`.
- Kiểm: `flutter analyze` sạch; `dart format` sạch; `check_imports` OK; `flutter test` các thư mục announcements, domain/announcements, services, data/device, app/announcement_location qua; functions lint + build + `set_announcement_topic` và `push_worker` test qua; Rules `firestore.test.ts` qua (lượt triển khai); `integration_test` deferred to epic QA.
- Rủi ro còn lại: chưa kiểm tay trên máy Android thật và qua Firebase Console (tin thử tới `announcements_vi`, ở nền/đang mở/đã tắt, Chrome Web Push); chưa deploy Command và Rules lên `dev` (do bước deploy của epic); golden Linux và test `integration_test` thuộc bước QA epic; hàng S34 chưa có nút "Mở cài đặt hệ thống" vì app chưa có cổng mở cài đặt.

## Verification

**Commands:**
- `flutter analyze`; `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`; `dart run tool/check_imports.dart`
- `flutter test` chỉ các tệp đã đổi; `node --test test/set_announcement_topic.test.ts` trong `functions/`; `node --test --test-concurrency=1 firestore.test.ts` trong `test/rules/`; `npm --prefix functions run lint` và `build`
- `flutter test integration_test` (Android) và `flutter drive` (web) -- deferred to epic QA

**Manual (chưa làm ở lượt không người):** trên `dev`, gửi tin thử từ Firebase Console tới topic `announcements_vi` và token máy thử khi app ở nền, đang mở, đã tắt; chạm mở đúng màn; Chrome máy tính nhận Web Push.
