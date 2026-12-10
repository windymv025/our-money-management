---
title: 'Story 12.8: Lối tắt ghi nhanh trên biểu tượng app (Android và bản web)'
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: '8034e70358f51bdd4f9aa0d2468b6c81538a409d'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-12-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Người ghi sổ muốn nhấn giữ biểu tượng OurMoney để thấy "Ghi Chi", "Ghi Thu", "Chuyển khoản" và ghim chúng ra màn hình chính, trên Android và trên bản web đã cài.

**Approach:** Android: cổng `AppShortcuts` bọc package `quick_actions`; bộ đồng bộ đặt ba lối tắt động khi người dùng được ghi và gỡ khi không; `type` là location `/transaction/new/<kind>?source=shortcut`, đi qua cổng AD-28. Web: `web/manifest.json` có `shortcuts` "Ghi Chi" và "Ghi Thu" (`?source=pwa`), service worker đã trả vỏ app cho mọi điều hướng.

## Boundaries & Constraints

**Always:**
- Lối tắt chỉ có nhãn và location, không dữ liệu sổ; nhãn theo Ngôn ngữ giao diện và đặt lại khi đổi ngôn ngữ; chuỗi qua ARB (dùng lại `widget*`).
- Mọi location từ lối tắt qua `allowedQuickRecordLocation` rồi `redirect` của router (đăng nhập, Hộ, Vai trò, khoá app).
- Lối tắt đã ghim không gỡ được: chạm thì cổng AD-28 đưa về đăng nhập hoặc Home kèm thông báo.

**Never:** bộ chọn loại, ghi sổ từ lối tắt, lối tắt iPhone (không hỗ trợ), chạy `flutter test integration_test`, `flutter drive`, bộ test đầy đủ, golden Linux ở lượt batch này.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Được ghi | Đăng nhập, có Hộ, Chủ hộ hoặc Người ghi | Ba lối tắt "Ghi Chi", "Ghi Thu", "Chuyển khoản" | — |
| Đổi ngôn ngữ | Đang có lối tắt | Đặt lại với nhãn ngôn ngữ mới | — |
| Không được ghi | Người xem, Người ghi tạm khoá, đăng xuất, rời Hộ, xoá tài khoản | Gỡ lối tắt động | Lỗi gỡ không chặn |
| Chạm lối tắt | Lạnh hoặc nền | Mở S11 đúng tab qua cổng AD-28 | location lạ về Home |
| Chạm lối tắt ghim, Người xem | Vai trò đã đổi | Home kèm thông báo; chưa đăng nhập về S1 | — |
| Web đã cài | Nhấn giữ biểu tượng (Android Chrome) | "Ghi Chi", "Ghi Thu" mở `/transaction/new/<kind>?source=pwa`, cả khi offline | — |

</intent-contract>

## Code Map

- `pubspec.yaml` -- thêm `quick_actions` 1.1.1 (đã ghi trong spine §Stack).
- `lib/services/app_shortcuts.dart` (mới) -- cổng `AppShortcuts`, `AppShortcut`, `NoAppShortcuts`; `lib/services/impl/shortcuts/quick_actions_app_shortcuts.dart` -- adapter (chỉ `lib/services/impl/` import SDK); `appShortcutsProvider` trong `lib/app/providers.dart`, nối ở `bootstrap.dart`.
- `lib/presentation/shortcuts/app_shortcuts_sync.dart` (mới) -- `appShortcutsSync` đặt/gỡ theo đăng nhập, Hộ, Vai trò, ngôn ngữ; nghe ở `lib/app/app.dart`.
- `lib/app/quick_record_entry.dart` -- nghe `taps` của lối tắt, cùng cổng AD-28; `lib/app/quick_record_location.dart` -- `shortcutRecordLocation`, `shortcutRecordSource`, `pwaRecordSource`.
- Android: `res/drawable/ic_shortcut_{expense,income,transfer}.xml`, `res/raw/keep.xml`.
- Web: `web/manifest.json` `shortcuts`, `web/icons/shortcut-{expense,income}-96.png`; `web/sw.js` không đổi (điều hướng nào cũng trả vỏ app, trừ `/privacy`).
- Tests: `test/presentation/shortcuts/`, `test/services/impl/shortcuts/`, `test/support/fake_app_shortcuts.dart`, `test/app/quick_record_location_test.dart`, `test/web/web_shell_test.dart`, `test/web/service_worker.test.mjs`.

## Tasks & Acceptance

**Execution:**
- Cổng, adapter, bộ đồng bộ, nghe tap, drawable, manifest, icon, như Code Map.
- Test đơn vị: lối tắt theo đăng nhập, Vai trò, ngôn ngữ qua fake `QuickActions`; handler biến `type` thành location; manifest `shortcuts` trỏ route có trong router; service worker trả vỏ app offline cho URL lối tắt.

**Acceptance Criteria:**
- Given đã đăng nhập, có Hộ, được ghi, when app chạy, then ba lối tắt động có nhãn theo ngôn ngữ.
- Given chạm lối tắt, when app mở, then S11 đúng tab qua cổng AD-28.
- Given đăng xuất, rời Hộ, Người xem hay tạm khoá, when app xử lý, then gỡ lối tắt động; lối tắt ghim chạm thì cổng đưa về S1 hoặc Home.
- Given build web, when đọc manifest, then có `shortcuts` Ghi Chi và Ghi Thu, icon 96×96 PNG có `purpose`.
- Given mở URL lối tắt web lúc offline, when trang tải, then service worker trả vỏ app.

## Spec Change Log

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 22 findings — high 0, medium 0, low 5, false 3, maybe-false 0 (14 more rejected as pre-existing pattern, out of scope of the unattended batch, or not harmful)
- findings:
  - `[low]` `patch` `quick_actions: ^1.1.1` không ghim như các gói khác — ghim `1.1.1`.
  - `[low]` `patch` thiếu assert thông báo "Vai trò Người xem không ghi được Giao dịch" khi chạm lối tắt ghim — thêm vào test.
  - `[low]` `patch` thiếu test Người xem trở lại Người ghi thì đặt lại lối tắt — thêm test.
  - `[low]` `reject` đặt lại lối tắt mỗi lần provider đổi, không so sánh bản cũ — bộ đồng bộ chỉ chạy lại khi đăng nhập, Hộ, Vai trò hay ngôn ngữ đổi, cùng mẫu với `quickNotificationReconciler`.
  - `[low]` `reject` `initialize` lỗi một lần thì mất tap cả phiên; lỗi `authState` thoáng qua gỡ lối tắt — hiếm, cùng mẫu với các cổng khác; app đặt lại khi trạng thái hợp lệ.
  - `[false]` `reject` hàm tạo `QuickActionsAppShortcuts(actions:)` hay `const QuickActions()` không biên dịch — test và `flutter analyze` qua.
  - `[false]` `reject` URL web không qua cổng AD-28 — router `redirect` áp cùng cổng cho mọi `/transaction/new/*` (Story 12.2), nhánh Người xem đã có test.
  - `[false]` `reject` hàng đợi giữ bản `set` cũ sau `clear` — hàng đợi chạy tuần tự theo thứ tự thêm, bản mới nhất thắng.
  - Các mục còn lại (nhãn web chỉ tiếng Việt, icon web chỉ `any`, giới hạn 4 lối tắt, không có test Kotlin hay `integration_test`, lạnh khởi động chỉ kiểm bằng fake, xoá tài khoản không có test riêng) bị bác: AC chấp nhận [ASSUMPTION] tên tiếng Việt, test `integration_test` thuộc bước QA của epic, và xoá tài khoản đi qua cùng đường xoá đăng nhập.

## Auto Run Result

- Tóm tắt: cổng `AppShortcuts` bọc `quick_actions`; `appShortcutsSync` đặt ba lối tắt động "Ghi Chi", "Ghi Thu", "Chuyển khoản" (`?source=shortcut`) khi người dùng được ghi và gỡ khi đăng xuất, hết Hộ, Người xem hay tạm khoá; đặt lại khi đổi ngôn ngữ; tap qua `quickRecordEntry` và cổng AD-28. Web: `manifest.json` có `shortcuts` Ghi Chi và Ghi Thu (`?source=pwa`) với icon 96×96.
- Tệp đổi: `pubspec.yaml`/`pubspec.lock`, `lib/services/app_shortcuts.dart`, adapter `quick_actions_app_shortcuts.dart`, `app_shortcuts_sync.dart`, `quick_record_entry.dart`, `quick_record_location.dart`, `providers.dart`, `bootstrap.dart`, `app.dart`, drawable Android, `web/manifest.json`, icon web, test và fake tương ứng.
- Review: 3 bản vá (ghim phiên bản, assert thông báo Người xem, test đổi vai trò ngược), 0 hoãn, phần còn lại bị bác kèm lý do (xem Review Triage Log).
- Khuyến nghị review tiếp: `false`.
- Kiểm: `flutter analyze` sạch; `dart format` sạch; `check_imports` OK; `flutter test` test/presentation/shortcuts, test/services/impl/shortcuts, test/app/quick_record_location_test.dart, test/web, test/presentation/widgets, test/app/bootstrap_test.dart qua; `integration_test` deferred to epic QA; kiểm tay trên máy Android thật chưa làm.
- Rủi ro còn lại: chưa chạy trên máy Android thật; test `integration_test` web (mở `/transaction/new/income?source=pwa`) chưa viết, để bước QA của epic.

## Design Notes

- Vai trò Người xem với lối tắt ghim: `redirect` đã đưa `/transaction/new/*` về Home kèm snackbar (Story 12.2), nên không thêm mã.
- Test tự động `integration_test` (web, mở `/transaction/new/income?source=pwa`) để bước QA của epic (`bmad-qa-generate-e2e-tests`) viết và chạy, như Story 12.2–12.7.

## Verification

**Commands:**
- `flutter analyze`; `dart format --output=none --set-exit-if-changed lib test`; `dart run tool/check_imports.dart`
- `flutter test test/presentation/shortcuts test/services/impl/shortcuts test/app/quick_record_location_test.dart test/web test/presentation/widgets` -- expected: pass
- `flutter test integration_test` (Android) và `flutter drive` (web) -- deferred to epic QA

**Manual (máy Android thật, chưa làm ở lượt không người):** ba lối tắt khi nhấn giữ biểu tượng, ghim, chạm khi app lạnh và đang chạy nền, khoá app bật; Chrome Android với bản web đã cài: hai lối tắt.
