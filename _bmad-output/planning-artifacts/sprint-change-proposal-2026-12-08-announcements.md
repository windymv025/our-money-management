# Sprint Change Proposal — Thông báo chung từ OurMoney (đẩy và trong app)

- **Ngày:** 08/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm, người vận hành OurMoney)
- **Chế độ duyệt:** Batch (không tương tác)
- **Trạng thái:** hướng làm đã duyệt (Vuong, 08/12/2026); đã áp dụng vào PRD, spine kiến trúc, DESIGN.md, EXPERIENCE.md, epics.md, sprint-status.yaml. Các điểm `[ASSUMPTION]` ở mục 6 chờ Vuong xác nhận.
- **Phân loại:** Minor (thêm Story 12.9 vào Epic 12, sau Story 12.8; thêm FR-61, AD-29, component `announcement-banner`, UX-DR445–UX-DR449; không đổi dữ liệu sổ)
- **Liên quan:** [sprint-change-proposal-2026-12-07-quick-actions.md](sprint-change-proposal-2026-12-07-quick-actions.md) (AD-28, luồng xin quyền thông báo dùng chung), [sprint-change-proposal-2026-12-08-lean-ux.md](sprint-change-proposal-2026-12-08-lean-ux.md) (thứ tự Home của Story 4.15, `settings-row` của Story 4.18). Nhánh này xếp trên các PR tài liệu của Story 4.11–4.19.

## 1. Tóm tắt vấn đề

**Nguồn:** quyết định của Vuong, 08/12/2026: cần một cách miễn phí để người vận hành gửi thông báo tới mọi người dùng, "để sau này chạy flash sale cho gói premium cũng dễ hơn". Loại: yêu cầu mới từ chủ sản phẩm, phần riêng của OurMoney (không áp quy tắc Money Manager).

**Hiện tại:**

- PRD không có FR nào cho thông báo từ người vận hành. FR-56 chỉ là nhắc ghi sổ; FR-36 chỉ có cờ, giới hạn Gói, phiên bản tối thiểu.
- Story 12.2/12.3 dùng thông báo cục bộ (Android) và Web Push qua `sendDueReminders` (web), lưu token ở `users/{uid}/devices/{deviceId}`. App Android chưa đăng ký FCM.
- `firebase_remote_config` đã có (Story 1.10, `FeatureFlags` có mặc định đóng gói, `remoteconfig.template.json`, cập nhật thời gian thực trên Android). `firebase_messaging` chưa có trong §Stack.
- Gói trả phí (FR-33…FR-35, RevenueCat) là P3, chưa có story và chưa có màn Gói.

## 2. Quyết định

Vuong đã duyệt hướng làm (08/12/2026):

1. **Đẩy qua topic FCM.** Mọi thiết bị đã đăng ký đăng ký thêm một topic; người vận hành soạn và hẹn giờ trên Firebase Console › Messaging, không code, không máy chủ. `dev` và `prod` là hai project nên tự tách. Tôn trọng quyền thông báo (luồng của FR-56); có công tắc "Thông báo từ OurMoney" (mặc định bật); Android có kênh "Thông báo chung" riêng; chạm mở app, tuỳ chọn tới một màn trong danh sách cho phép.
2. **Banner trong app qua Remote Config**, tới cả người tắt thông báo và bản web trên Safari: đóng được, theo `announcement_id`, theo máy, không chặn, chữ thường, giới hạn độ dài, có thời gian bắt đầu/kết thúc và nhóm nhận.
3. **Flash sale:** CTA mở màn Gói với mã offering RevenueCat (`/plan?offering=<id>`). Chưa có màn Gói thì route về Home.
4. **Riêng tư:** không dữ liệu sổ trong thông báo; Analytics chỉ mang `announcement_id`. Test dùng Remote Config và messaging giả.
5. **Sổ tay vận hành** `docs/announcements.md` là sản phẩm của story.

Proposal này chốt thêm các điểm còn để ngỏ:

| Điểm | Chốt | Vì sao |
|---|---|---|
| Ngôn ngữ của thông báo đẩy | Hai topic `announcements_vi`, `announcements_en`; máy đăng ký topic theo Ngôn ngữ giao diện, đổi ngôn ngữ thì đổi topic | Console nhắm theo topic thì không lọc thêm theo ngôn ngữ được, và ngôn ngữ máy có thể khác Ngôn ngữ giao diện (FR-43). Lệch nhỏ so với tên "announcements" trong yêu cầu; gửi tiếng Việt chỉ cần chọn `announcements_vi` |
| Đăng ký topic trên web | Command `setAnnouncementTopic` (Admin SDK), đọc token từ document thiết bị của chính người gọi | SDK JS của FCM không đăng ký topic từ trình duyệt được. Đây là phần máy chủ duy nhất, chỉ để đăng ký; gửi tin vẫn hoàn toàn trên Console |
| Android đăng ký topic | Trên máy, không cần quyền; thông báo chỉ hiện khi có quyền | Người dùng cho quyền sau (vd. khi bật nhắc) thì nhận ngay, không phải đăng ký lại |
| Có xin quyền khi mở app không | Không. Chỉ xin khi người dùng bật công tắc | Giữ đúng luồng FR-56; banner bù cho người chưa cho phép |
| Chữ của banner | Khoá theo ngôn ngữ (`_vi`, `_en`), `_en` trống thì dùng `_vi` | Dễ sửa trên Console hơn một giá trị JSON; điều kiện ngôn ngữ của Remote Config dựa theo máy, không theo Ngôn ngữ giao diện |
| Giá trị sai | Không hiện banner (route sai chỉ ẩn nút) | Không bao giờ hiện chữ bị cắt hay nửa vời trước cả nhà; người vận hành thấy ngay khi thử trên `dev` |
| Vị trí banner | Dưới Period card và banner đề xuất từ AI, trên "Ghi nhanh"; expanded: cột trái cùng vị trí | Period card là thứ người dùng mở Home để xem (Story 4.15); đề xuất từ AI là việc của chính Hộ nên đứng trước tin chung; nút ghi (Story 4.11) vẫn trong màn đầu ở 360 × 800 |
| Màu banner | Thẻ phẳng `surface-container-low` + viền `outline-variant`, icon `campaign` `primary`; không token mới | Tin phụ, không phải cảnh báo: không amber (DESIGN cấm amber cho thông báo), không `error-container`, không màu Thu/Chi |
| Danh sách route | `/home`, `/book`, `/reports`, `/accounts`, `/plan?offering=<id>` | Theo route của Story 4.19 (UX-DR444). Không gồm `/transaction/new/...`: lối mở form vẫn chỉ của AD-28 |
| Nhóm nhận `paid` trước P3 | Đọc Gói qua port Gói của Hộ (P1–P2 luôn Miễn phí) nên chưa hiện cho ai | Không cần đổi gì khi P3 thêm Gói |
| Kiến trúc | AD-29 mới, AD-28 thêm một dòng trỏ sang | Danh sách cho phép khác mục đích (mở màn, không mở form) nên tách quy tắc; hàm kiểm đặt cạnh hàm của AD-28 và đi qua cùng `redirect` |
| Ngôn ngữ của sổ tay | Tiếng Anh như `docs/firebase-environments.md` | Cùng loại tài liệu vận hành trong `docs/` |

**Money Manager parity:** không áp dụng (phần riêng của OurMoney).

## 3. Phân tích ảnh hưởng (checklist)

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story gây ra | [x] | Không có story lỗi; yêu cầu mới của chủ sản phẩm |
| 1.2 Loại vấn đề | [x] | Yêu cầu mới (kinh doanh: chuẩn bị flash sale cho P3) |
| 1.3 Bằng chứng | [x] | Mục 1 |
| 2.1 Epic hiện tại | [x] | Epic 12 (backlog) nhận Story 12.9 sau 12.8; dựa vào 12.2 (luồng quyền, icon thông báo, hàm của AD-28) và 12.3 (`devices`, token Web Push, service worker) |
| 2.2–2.5 Epic khác | [x] | Epic 1 Story 1.10: thêm khoá vào `FeatureFlags` (không sửa story). Epic 4 Story 4.15: thứ tự Home thêm một khe (UX-DR434 ghi chú). Story 4.18: thêm nhóm "Thông báo" ở S34 (UX-DR173 ghi chú). Epic 14: `proposal-banner` đứng trước banner mới. Không epic nào bị bỏ hay đổi thứ tự |
| 3.1 PRD | [!] → [x] | Thêm FR-61 (§4.12); §9 P1 thêm FR-61 |
| 3.2 Spine kiến trúc | [!] → [x] | AD-29 mới; AD-5 thêm `setAnnouncementTopic`; AD-15, AD-18, AD-28 thêm một dòng; §Stack thêm `firebase_messaging`; đường dẫn `devices` thêm `announcements_enabled`; Conventions, cây mã, Capability map; `binds` tới FR-61 |
| 3.3 UX | [!] → [x] | DESIGN.md, EXPERIENCE.md đã sửa (mục 4) |
| 3.4 Khác | [x] | Mockup Home không có banner; spine thắng mockup, không vẽ lại. `implementation-readiness.md` giữ nguyên (ảnh chụp thời điểm) |
| 4 Hướng đi | [x] | Điều chỉnh trực tiếp: thêm một story |

**Ảnh hưởng kỹ thuật (cho Story 12.9):**

- `pubspec.yaml`: `firebase_messaging` (nếu 12.3 chưa thêm). `android/app/src/main/AndroidManifest.xml`: `default_notification_channel_id`.
- `lib/services/`: interface `AnnouncementTopics` (hoặc mở rộng `PushService`) + `impl/firebase/`; `feature_flags.dart` thêm khoá `announcement_*`; `analytics_service.dart` thêm bốn sự kiện.
- `lib/domain/announcements/`: đọc, kiểm khoá và quyết định hiện banner (Dart thuần, đồng hồ tiêm vào).
- `lib/app/`: hàm kiểm route của AD-29 cạnh hàm của AD-28; xử lý chạm thông báo (lạnh, nền, đang mở).
- `lib/presentation/home/`: `AnnouncementBanner`; `lib/presentation/settings/`: nhóm "Thông báo".
- `web/sw.js`: hiện tin chung và `notificationclick` cùng origin.
- `functions/src/command/`: `setAnnouncementTopic` + test trên Emulator; Rules `devices` nếu có danh sách trường.
- `remoteconfig.template.json`: thêm khoá với mặc định.
- ARB `vi`, `en`: tên nhóm, công tắc, dòng phụ, dòng quyền, câu giải thích, tên kênh, "Ẩn thông báo", câu đọc của banner.
- Test: unit, widget, design-md, golden Home có banner (sáng, tối), `integration_test` với `FeatureFlags` và messaging giả.
- `docs/announcements.md`.

## 4. Thay đổi đã áp dụng (cũ → mới)

### PRD (`prd.md`)

- `updated` 2026-11-26 → 2026-12-08.
- §4.12 Điều khiển từ xa: thêm **FR-61 Thông báo chung từ OurMoney** sau FR-36 (đẩy, công tắc, quyền, banner, nhóm nhận, danh sách màn cho phép, nội dung, Vai trò, thống kê).
- §9 P1 › Tính năng: thêm "FR-61 (thông báo chung từ OurMoney, Epic 12; phần flash sale dùng được từ P3)". FR-33…FR-36, FR-56 không sửa.

### Spine kiến trúc (`ARCHITECTURE-SPINE.md`)

- `updated` → 2026-12-08; `binds` FR-1..FR-60 → FR-1..FR-61.
- AD-5: Binds thêm FR-61 (web); danh sách P1 thêm `setAnnouncementTopic`.
- AD-15: Binds thêm FR-61; dọn dẹp khi đăng xuất thêm "huỷ topic thông báo chung".
- AD-18: service worker gộp cả thông báo chung.
- AD-28: thêm dòng: thông báo chung là lối vào ngoài app thứ hai, không mở form, danh sách riêng, cùng `redirect`.
- **AD-29 mới** — topic, Android, web (Command), cài đặt, khoá Remote Config, danh sách đã ẩn, danh sách route cho phép, flash sale, dữ liệu đi ra, test.
- Conventions: thư mục tính năng thêm `announcements`; Cấu hình thêm `announcement_*`.
- §Stack: thêm `firebase_messaging` (phiên bản chốt khi thêm).
- Đường dẫn Firestore: `users/{uid}/devices/{deviceId}` thêm `announcements_enabled` (web).
- Cây mã: `web/` và danh sách Command. Capability map: thêm hàng Thông báo chung.

### DESIGN.md

- Frontmatter: thêm `components.announcement-banner` (chỉ token sẵn có; 42 màu sáng, 13 typography không đổi, đã kiểm YAML).
- §Components: thêm mục **announcement-banner** sau `proposal-banner`.
- Do's and Don'ts: thêm một hàng (banner phẳng đóng được / không banner quảng cáo tô đậm, amber, chặn thao tác, hộp thư trong app).

### EXPERIENCE.md

- §IA › Home: thêm banner thông báo chung sau banner AI, trước nút ghi nhanh; expanded: cột trái.
- Danh mục bề mặt: S34 thêm FR-61; thêm **S47 Thông báo chung (đẩy)**. Nội dung S34: thêm nhóm "Thông báo".
- Component Patterns: thêm hàng `announcement-banner`.
- §State › Quyền thông báo bị từ chối: thêm S34 › Thông báo.
- Mục mới **§Thông báo chung từ OurMoney** (cài đặt, quyền, S47, chạm, banner, ẩn/hết hạn, nội dung, trình đọc màn hình, thống kê).
- Sổ giả định: thêm một hàng cho các giả định của Story 12.9.

### epics.md

- Inventory: thêm FR-61 [P1]; dòng "P1 (39)" ghi FR thêm sau; yêu cầu kỹ thuật (AD-14) thêm dòng AD-29; Capability map thêm hàng; `binds` → FR-61.
- UX-DR173 (S34) và UX-DR434 (Home) thêm ghi chú sửa 08/12/2026.
- Thêm **UX-DR445** (component), **UX-DR446** (Cài đặt › Thông báo), **UX-DR447** (S47), **UX-DR448** (vị trí ở Home), **UX-DR449** (hành vi banner), sau UX-DR444.
- Bảng FR: thêm FR-61 → Epic 12; dòng kiểm tra → 43 FR P1.
- Epic 12 (danh sách epic và phần epic): mô tả, FRs (FR-61), Kiến trúc (AD-17, AD-29, `setAnnouncementTopic`), UX-DR445–UX-DR449, component `announcement-banner`.
- Thêm **Story 12.9: Thông báo chung từ OurMoney (đẩy và trong app)** sau Story 12.8: đăng ký topic Android, web qua Command, công tắc, quyền, kênh, chạm và danh sách cho phép, khoá Remote Config, hiện banner, nhóm nhận, giá trị sai, ẩn/CTA/hết hạn, offline, flash sale, dữ liệu đi ra, đăng xuất, sáng/tối/chủ đề/a11y, test, `integration_test`, sổ tay `docs/announcements.md`.

### sprint-status.yaml

- Thêm `12-9-thông-báo-chung-từ-ourmoney-đẩy-và-trong-app: backlog` sau 12-8; mọi trạng thái khác giữ nguyên.

## 5. Bàn giao

- **Phạm vi:** Minor. Người làm: `bmad-build` hoặc `run_epic.sh 12`, sau Story 12.2 và 12.3.
- **Thành công khi:**
  - Trên `dev`, một tin gửi từ Console tới `announcements_vi` hiện trên máy Android (nền, đang mở, đã tắt app) trong kênh "Thông báo chung", và trên Chrome máy tính.
  - Chạm mở đúng màn trong danh sách; route lạ hoặc `/plan` (trước P3) về Home; cổng đăng nhập, Hộ, khoá app vẫn áp.
  - Tắt "Thông báo từ OurMoney" thì không nhận đẩy nữa; banner vẫn hiện.
  - Đặt khoá Remote Config trên `dev` → banner hiện đúng chỗ, ✕ ẩn hẳn trên máy đó, hết hạn tự mất, giá trị sai không hiện.
  - Không token mới; golden, design-md, widget, unit, Command và automation test qua; không test nào gọi dịch vụ thật.
  - `docs/announcements.md` đủ để Vuong tự gửi trên `prod`.
- **Rủi ro:** thấp.
  - Topic theo ngôn ngữ: người vận hành phải nhớ gửi cả `announcements_en` nếu muốn tới người dùng tiếng Anh (sổ tay ghi rõ).
  - Gửi nhầm trên `prod`: sổ tay bắt thử trên `dev` trước, và gửi `prod` là việc của Vuong.
  - Web Push trên iPhone là mức cố gắng; banner bù lại.

## 6. Danh sách giả định (chờ Vuong xác nhận)

Đã ghi `[ASSUMPTION]` trong tài liệu:

1. Công tắc "Thông báo từ OurMoney" mặc định bật, theo thiết bị (như FR-56).
2. Nhóm "Thông báo" ở S34 nằm ngay sau Ghi nhanh (sau Nhắc ghi sổ khi Ghi nhanh ẩn).
3. Kênh Android "Thông báo chung" ở mức quan trọng mặc định (có âm thanh theo cài đặt máy).
4. Tin tới khi app đang mở vẫn hiện thành thông báo (không chỉ dựa vào banner).
5. Nhóm nhận có ba giá trị: `all`, `free`, `paid`.
6. Danh sách đã ẩn giữ 20 mã gần nhất, theo máy, không đồng bộ giữa các máy, không xoá khi đăng xuất.
7. Chạm CTA không tự ẩn banner.
8. Banner không phải live region của trình đọc màn hình.
9. Giới hạn độ dài: tiêu đề 60, nội dung 160, nhãn CTA 24 ký tự.

**Ngoài phạm vi, để sau:** hộp thư thông báo trong app, nhắm theo Hộ hay theo người cụ thể, thông báo có ảnh, gửi từ trong app (công cụ quản trị riêng), đo chuyển đổi của flash sale ngoài bốn sự kiện Analytics.
