---
title: 'Story 1.9 — Bản web cài được như app (PWA)'
type: 'feature'
created: '2026-11-29'
status: 'done'
baseline_revision: '32da6dc0d4ff1586e4a306b34557516458f53fa1'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/docs/firebase-environments.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Mở bản web khi mất mạng chỉ có vỏ app; đồng ý và dữ liệu chưa đọc được nên người đã đồng ý có thể bị đưa về S2.
    evidence: |-
      Web dùng cache Firestore bộ nhớ (cache persistent trên web là deferred AD-2 từ Story 1.8), nên khi khởi động offline listener `consents` không có dữ liệu. Ghi ở docs/firebase-environments.md mục "Installable web app (Story 1.9)". Story bật cache persistent trên web (FR-20, Epic 2) phải kiểm lại luồng offline và đăng xuất nhiều tab.
    location: >-
      lib/services/impl/firebase/firebase_backend_initializer.dart
    severity: medium
  - summary: >-
      `flutter test` nay chạy `node --test` (test/web/web_shell_test.dart) nhưng AGENTS.md chưa ghi Node là điều kiện của bộ test Dart.
    evidence: |-
      test/web/web_shell_test.dart gọi `Process.run('node', ...)`; thiếu node thì test lỗi `ProcessException`. CI ubuntu-latest có sẵn Node nên vẫn chạy. Sửa nằm ở AGENTS.md ("Running and verifying"), file ngữ cảnh agent mà pipeline không sửa.
    location: >-
      AGENTS.md
    severity: low
---

<intent-contract>

## Intent

**Problem:** Bản web chưa là PWA đúng nghĩa: `flutter_bootstrap.js` mặc định chỉ đăng ký `flutter_service_worker.js` tự huỷ của Flutter (không cache gì), nên mất mạng là không mở được; semantics web chỉ bật khi người dùng tìm nút "Enable accessibility"; Safari iPhone không có S5 nhắc "Thêm vào màn hình chính" (FR-21, AD-18, UX-DR144/300/302/397).

**Approach:** Service worker tự viết `web/sw.js` cache vỏ app theo build id mà `flutter build web` sinh (`{{flutter_service_worker_version}}`), bản mới cài nền và có hiệu lực ở lần mở sau; `index.html` + `web/sw_client.js` đăng ký và giữ Flutter chờ quyết định phiên bản; bootstrap bật semantics trên web; S5 là bottom sheet hiện một lần trên Safari iPhone (tab, chưa ở màn hình chính) khi vào khung app.

## Boundaries & Constraints

**Always:**
- Build id: `index.html` đặt `window.ourMoneyBuild = {{flutter_service_worker_version}};` (Flutter thay bằng chuỗi ngẫu nhiên mỗi lần `flutter build web`, `null` ở `flutter run`/`flutter drive`). `null` hoặc trình duyệt không có `navigator.serviceWorker` → không đăng ký gì, Flutter chạy ngay.
- `web/sw_client.js` (script thường, nạp trước `flutter_bootstrap.js`): đặt `window.ourMoneyShellReady` (Promise, không bao giờ reject). Có build id: `register('sw.js?v=<id>', {updateViaCache: 'none'})`. Nếu registration có `waiting` và `active` (bản mới đã cài từ lần trước): gửi `{type: 'activate-update'}` cho `waiting`; có `controllerchange` trong 3 s → `location.reload()` một lần (khoá `sessionStorage` theo build id, chống lặp) và Promise không resolve; không thì resolve (chạy bản cũ). Lỗi/hết 3 s ở `register` → resolve. Nghe `flutter-first-frame` → gửi `{type: 'cache-urls', urls: performance resource names}` cho `navigator.serviceWorker.ready.active`.
- `web/flutter_bootstrap.js` tự viết: `{{flutter_js}}`, `{{flutter_build_config}}`, rồi `(window.ourMoneyShellReady || Promise.resolve()).then(() => _flutter.loader.load({config: {canvasKitBaseUrl: 'canvaskit/'}}))` — không `serviceWorkerSettings` (không đăng ký SW tự huỷ của Flutter), CanvasKit lấy cùng origin để cache được.
- `web/sw.js`, version `v` từ `self.location` (thiếu → `unversioned`), cache `ourmoney-shell-<v>`:
  - `install`: tải bằng `cache: 'reload'` danh sách bắt buộc `./`, `flutter_bootstrap.js`, `sw_client.js`, `main.dart.js`, `manifest.json`, `assets/AssetManifest.bin.json`, `assets/FontManifest.json` (một cái lỗi → install lỗi, bản cũ giữ nguyên); rồi tuỳ chọn (lỗi bỏ qua): font trong `FontManifest.json`, icon của manifest, `favicon.png`, và mọi URL đang có trong các cache `ourmoney-shell-*` khác (vỏ cùng tên + CDN đã dùng). Không `skipWaiting` trong install.
  - `activate`: xoá các cache `ourmoney-shell-*` khác `v` (không đụng cache khác tên), `clients.claim()`.
  - `fetch`: chỉ xử lý GET. Điều hướng (`mode: 'navigate'`): mạng trước, lỗi hoặc quá 3 s → `./` trong cache; không lưu bản mạng. Cùng origin (trừ `/__/` và `sw.js`) hoặc CDN bất biến (`https://www.gstatic.com/firebasejs/`, `https://fonts.gstatic.com/`): cache trước; thiếu thì mạng, `ok` (hoặc opaque với CDN) thì lưu vào cache hiện tại; mạng lỗi → `Response.error()`. Còn lại (Firestore, Auth, App Check, Sentry, …): không `respondWith`.
  - `message`: `cache-urls` → thêm các URL hợp lệ theo luật trên chưa có (lỗi bỏ qua); `activate-update` → `skipWaiting()` chỉ khi số cửa sổ (`includeUncontrolled`) ≤ 1.
- `web/manifest.json`: `id`/`start_url`/`scope` `/`, `display: standalone`, `name`/`short_name` "OurMoney" (tạm, Q1), `lang: vi`, `theme_color` = `colors.primary`, `background_color` = `colors.surface` của DESIGN.md, icon 192/512 `any` + `maskable` (giữ file hiện có). `index.html`: thêm `apple-mobile-web-app-capable`, `apple-touch-icon` 180×180 mới (`web/icons/apple-touch-icon.png`, xuất từ `Icon-maskable-512.png`), `theme-color` giữ `colors.primary`.
- Semantics: `bootstrap` gọi `keepSemanticsOn(isWeb:)` (mặc định `kIsWeb`) ngay sau `ensureInitialized`; giữ `SemanticsHandle` suốt đời app.
- S5: port `HomeScreenHintService` (`inIphoneSafariTab`, `wasShown`, `markShown()` không ném) + `shouldShowHomeScreenHint`; `isIphoneSafari(userAgent)` thuần: có `iPhone`/`iPod`, `Version/`, `Safari/`, không có `CriOS|FxiOS|EdgiOS|OPiOS|OPT/|GSA/|DuckDuckGo|YaBrowser`. Bản web: tab = không `navigator.standalone === true` và không `display-mode: standalone`; nhớ ở `localStorage['ourmoney.home_screen_hint_shown']` (lỗi lưu → nhớ trong bộ nhớ). Ngoài web: `NoHomeScreenHintService` (không bao giờ hiện).
- `HomeScreenHintGate` bọc `AppShell` trong router: sau frame đầu, nếu nên hiện → `markShown()` trước rồi mở S5 (`showAppModalBottomSheet`, root navigator, `isScrollControlled`). Mỗi lần chạy app tối đa một lần.
- S5: theme `bottom-sheet` sẵn có (nền `surface-container-lowest`, bo trên `xl`, tay nắm 32×4 `outline`, scrim 0.32); hàng đầu tiêu đề `headline-sm` (semantics header) + `TextButton` "Đóng"; thân cuộn được: lời dẫn, 3 bước có icon (`ios_share`, `add_box_outlined`, `check_circle_outline`), tiêu đề "Vì sao nên thêm" (`title-md`), 2 lý do (`body-md`/`on-surface-variant`). Chuỗi ở Design Notes, qua ARB `vi`/`en`.

**Never:**
- Không sửa `.github/`, `wrangler.jsonc`, `tool/automation/`, `AGENTS.md`, `firestore.rules`, Functions; không thêm package Dart/npm; không `firebase deploy`/`wrangler deploy`.
- Không bật cache Firestore persistent trên web (deferred AD-2 của 1.8); không Web Push (12.3), S7/`min_app_version` (1.10), cảnh báo chưa đồng bộ lâu (Epic 3); không hiện S5 trên Android, desktop, iPad, trình duyệt iPhone khác Safari, hay khi đã mở từ màn hình chính.
- SW không cache phản hồi POST, cross-origin ngoài danh sách CDN, `/__/…`; không trộn bản: không `skipWaiting` khi còn cửa sổ khác.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Lần đầu online | chưa có SW, build `A` | đăng ký `sw.js?v=A`, cache bắt buộc + tuỳ chọn; first frame → thêm CanvasKit, font, Firebase JS | tuỳ chọn lỗi bỏ qua |
| Mở khi mất mạng | đã có `ourmoney-shell-A` | điều hướng trả `./` cache, vỏ tải hết từ cache, app chạy | N/A |
| Bản mới | đang `A`, server `B` | lần này chạy `A`; `B` cài nền (refetch URL của `A`) rồi chờ | install `B` lỗi → giữ `A`, thử lại lần sau |
| Lần mở sau | `B` waiting, một cửa sổ | `activate-update` → `B` kích hoạt, trang tải lại một lần, chạy `B`, cache `A` bị xoá | không `controllerchange` 3 s → chạy `A` |
| Hai tab | `B` waiting, 2 cửa sổ | không `skipWaiting`, chạy `A` | N/A |
| Dev/test | build `null` | không đăng ký, Flutter chạy ngay | N/A |
| Request lạ | POST, `firestore.googleapis.com`, `/__/auth/…` | SW không xử lý | N/A |
| S5 Safari iPhone | tab, chưa hiện | vào khung app → S5 một lần, `markShown` | `localStorage` lỗi → nhớ trong phiên |
| Không S5 | Android, desktop, iPad, Chrome iOS, standalone, đã hiện | không sheet | N/A |

</intent-contract>

## Code Map

- `web/index.html` -- `<script src="flutter_bootstrap.js" async>`, meta iOS, `theme-color` `#0F766E`, `apple-touch-icon` → `Icon-maskable-192.png`. Flutter thay token cả ở `index.html` lẫn `web/flutter_bootstrap.js` (`flutter_tools/.../build_system/targets/web.dart:1517-1548`; version = `Random().nextInt(1<<32)` mỗi build, chỉ khi pwa-strategy mặc định `offline-first`; dev server `web_asset_server.dart:705-735` truyền `null`). Thay thế `{{flutter_service_worker_version}}` ra `"<id>" /* ghi chú deprecated */` — chỉ dùng trong ngữ cảnh JS.
- `build/web/flutter_service_worker.js` -- SW tự huỷ Flutter vẫn sinh ra; vô hại khi không ai đăng ký. `build/web/` có `canvaskit/` (cả `chromium/`), `assets/FontManifest.json`, `assets/AssetManifest.bin.json`, `version.json`. Dev server cũng phục vụ `canvaskit/` cục bộ (`web_asset_server.dart:544`).
- `web/manifest.json` -- đã có tên, icon 192/512 + maskable, màu `#0F766E`/`#FAF8FF`; thiếu `id`, `scope`, `start_url` là `.`.
- `branding/app_icon.svg` -- nguồn icon; `web/icons/*.png` đã là logo OurMoney (Pillow có sẵn để xuất 180×180).
- `wrangler.jsonc` -- Workers Static Assets, `not_found_handling: single-page-application` (path lạ trả `index.html` 200 → JSON manifest thiếu phải xử lý được). CI (`.github/workflows/ci.yml:133,284`) `flutter build web --release` mặc định → có build id; e2e web dùng `flutter drive -d web-server` → build id `null`.
- `lib/app/bootstrap.dart:69-108` -- `bootstrap(...)` (thêm `bool isWeb = kIsWeb`, override `homeScreenHintServiceProvider` bằng `createHomeScreenHintService()`). `lib/app/page_reload*.dart` -- mẫu import có điều kiện `dart.library.js_interop` + `@JS` extension type.
- `lib/app/providers.dart` -- mẫu provider keepAlive mặc định no-op (`pushServiceProvider`). `lib/app/router.dart:120-123` -- builder của `StatefulShellRoute` tạo `AppShell` (bọc `HomeScreenHintGate` ở đây).
- `lib/presentation/theme/motion.dart:157` -- `showAppModalBottomSheet` (giảm chuyển động); `app_theme.dart:92-103` -- `bottomSheetTheme` đã đủ token sheet; `design_tokens.dart` `AppSpacing`, `AppRadius`; `app_typography.dart` kiểu chữ.
- `lib/presentation/auth/sign_out_dialog.dart`, `common/confirm_dialog.dart` -- mẫu màn/overlay, `FocusRing`, semantics.
- `lib/l10n/app_vi.arb`/`app_en.arb` -- `commonCancel` có, chưa có "Đóng"; `test/l10n/arb_keys_test.dart` đòi en == vi.
- `test/support/auth_harness.dart:38-95` -- `pumpAuthApp`/`appWithAuth` (thêm tham số `homeScreenHint`, mặc định không hiện). `test/presentation/layout_stress_test.dart` -- 360×800, 200%, +40%, vi/en; `long_text_localizations.dart`. `test/support/design_md.dart` -- `readDesignFrontmatter`, `parseHexColor`. `test/android/manifest_test.dart` -- mẫu test đọc file cấu hình.
- `test/app/bootstrap_test.dart` -- `_FakeBackend`, gọi `bootstrap` với fake.
- `integration_test/app_test.dart:60-200` -- `ProviderScope` override; tạo tài khoản → S2 (`02-consent`) → `_pumpUntilFound(emptyHomeTitle)` → `03-home`; `takeScreenshot`; GIF xếp theo tên file.
- `docs/firebase-environments.md:359` -- mục "Web hosting and previews (AD-18)".

## Tasks & Acceptance

**Execution:**
- `web/sw.js` -- service worker theo Boundaries; hằng danh sách bắt buộc, tiền tố cache, CDN, timeout 3000 ms ở đầu file.
- `web/sw_client.js` -- đăng ký, kích hoạt bản chờ, gửi `cache-urls`, đặt `window.ourMoneyShellReady`.
- `web/flutter_bootstrap.js` -- bootstrap tự viết theo Boundaries.
- `web/index.html` -- script build id + `sw_client.js` trước `flutter_bootstrap.js`; meta `apple-mobile-web-app-capable`; `apple-touch-icon` 180 (`sizes`).
- `web/manifest.json`, `web/icons/apple-touch-icon.png` -- theo Boundaries.
- `lib/app/web_semantics.dart` -- `keepSemanticsOn({bool isWeb = kIsWeb})` (gọi lại không làm gì) + `@visibleForTesting releaseSemanticsForTest()`; `lib/app/bootstrap.dart` gọi nó, thêm `isWeb`, override S5 service, cập nhật doc.
- `lib/services/home_screen_hint_service.dart` -- port, `shouldShowHomeScreenHint`, `isIphoneSafari`, `NoHomeScreenHintService`.
- `lib/services/impl/home_screen_hint/home_screen_hint_service.dart` (+ `_stub.dart`, `_web.dart`, export có điều kiện) -- `createHomeScreenHintService()`: web đọc `navigator.userAgent`, `navigator.standalone`, `matchMedia`, `localStorage` (try/catch); nơi khác `NoHomeScreenHintService`.
- `lib/app/providers.dart` (+ `.g.dart` tái tạo) -- `homeScreenHintServiceProvider` (keepAlive, mặc định `NoHomeScreenHintService`).
- `lib/presentation/home_screen_hint/home_screen_hint_sheet.dart` -- `HomeScreenHintSheet` + `showHomeScreenHintSheet(BuildContext)`; `home_screen_hint_gate.dart` -- `HomeScreenHintGate`; `lib/app/router.dart` bọc `AppShell`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi ở Design Notes, có `@mô tả`.
- `test/web/service_worker.test.mjs`, `test/web/sw_client.test.mjs` -- `node:test` + `node:vm`, không package: nạp file vào context giả (`self`/`caches`/`fetch`/`clients`, `window`/`navigator`/`sessionStorage`/`setTimeout` giả), phủ mọi dòng ma trận phía SW/trang. `test/web/web_shell_test.dart` -- chạy `node --test` hai file đó (fail kèm stdout/stderr nếu exit ≠ 0) và kiểm tĩnh: manifest (trường, màu = token DESIGN.md, icon tồn tại đúng kích thước PNG), `index.html` (build id, thứ tự script, meta iOS, touch icon 180), `flutter_bootstrap.js` (không `serviceWorkerSettings`, chờ `ourMoneyShellReady`, `canvasKitBaseUrl`).
- `test/services/home_screen_hint_service_test.dart` -- `isIphoneSafari` với UA Safari iPhone/iPod, Chrome/Firefox/Edge/Opera/Google/DuckDuckGo iOS, Zalo/Facebook in-app, iPad, Mac Safari, Android Chrome, Windows Chrome; `shouldShowHomeScreenHint`.
- `test/app/web_semantics_test.dart`, `test/app/bootstrap_test.dart` -- `isWeb: true` → `SemanticsBinding.instance.semanticsEnabled`; `false` → không bật.
- `test/support/fake_home_screen_hint_service.dart`, `auth_harness.dart` -- fake (cờ, đếm `markShown`), tham số `homeScreenHint`.
- `test/presentation/home_screen_hint/home_screen_hint_test.dart` -- sau đăng nhập + đồng ý S5 hiện một lần (đóng, đổi tab, không hiện lại; `markShown` gọi trước khi sheet hiện), không hiện khi service nói không / đã hiện, không hiện ở S1/S2; nút "Đóng" ≥ 48 và focus; tiêu đề là header; vi và en; token sheet so DESIGN.md; golden S5 360×800 sáng vi (windows + linux).
- `test/presentation/layout_stress_test.dart` -- thêm S5; thêm nhóm 320×640, chữ 100%, chuỗi +40%, vi/en cho mọi màn đã có + S5 (reflow 320 CSS px); sửa bố cục nếu tràn.
- `integration_test/app_test.dart` -- override `homeScreenHintServiceProvider` bằng fake Safari iPhone: sau S2 lần đầu chờ S5 (`02b-home-screen-hint`), chạm "Đóng" rồi `03-home`; về sau trong luồng (đăng nhập lại, đồng ý lại) S5 không hiện lại.
- `docs/firebase-environments.md` -- mục "Installable web app (Story 1.9)": build id, chiến lược cache, bản mới ở lần mở sau, CDN được cache, offline web vẫn chưa có dữ liệu/đồng ý (cache Firestore bộ nhớ, AD-2 deferred), danh sách kiểm tay trên iPhone (Safari tab + standalone, đăng nhập popup) và Android Chrome/desktop.

**Acceptance Criteria:**
- Given bản `dev` build bằng `flutter build web --release`, when mở trên Chrome Android, Safari iPhone hoặc máy tính, then trang có web app manifest hợp lệ (tên, icon, màu theo token) và cài được như PWA, chạy độc lập.
- Given đã mở web một lần lúc có mạng, when mất mạng rồi mở lại, then vỏ app tải từ cache của đúng build và app chạy; bản deploy mới chỉ có hiệu lực ở lần mở sau.
- Given web khởi động, when trình đọc màn hình vào trang, then cây semantics đã bật mà không cần "Enable accessibility".
- Given mọi màn của epic kể cả S5, when rộng 320 px (chữ 100%, chuỗi +40%, vi và en), then không tràn, không cuộn ngang.
- Given Safari iPhone chưa thêm vào màn hình chính, when đăng nhập và đồng ý xong lần đầu, then S5 hiện một lần; không hiện trên desktop, Android hay khi đã mở từ màn hình chính.

## Spec Change Log

## Review Triage Log

### 2026-11-29 — Review pass
- verdicts: 41 findings — high 0, medium 8, low 26, false 5, maybe-false 2
- findings:
  - `[medium]` `[patch]` (blind) `index.html` cũ (điều hướng chậm > 3 s) đăng ký `sw.js?v=<build đang chạy>` → cài lại vào chính cache đang dùng, trộn build và thay bản mới đang chờ — `installShell` ném lỗi khi `v` của `registration.active` trùng `VERSION` (install thất bại, worker active/waiting giữ nguyên); thêm test node.
  - `[low]` `[reject]` (blind) Fallback SPA trả `index.html` 200 cho file thiếu nên có thể bị cache dưới tên asset — Flutter không xin file không tồn tại; các file bắt buộc luôn có trong build; sửa cần thêm guard kiểm content-type.
  - `[low]` `[reject]` (blind) Không kiểm file trong cache thuộc đúng build (deploy trùng lúc cài) — Workers Static Assets phục vụ theo phiên bản; chỉ xảy ra khi deploy đúng trong vài giây cài; sửa cần guard so build id trong `index.html`.
  - `[low]` `[reject]` (blind) Build id dựa vào token Flutter đã "deprecated", không test bản build thật — Flutter được ghim 3.50.1; kiểm `build/web/index.html` cần thêm bước CI (`.github/`, ngoài phạm vi pipeline) → ghi ở rủi ro còn lại cho Vuong.
  - `[low]` `[reject]` (blind) Khởi động có thể chờ tới ~9 s (mỗi lần mở thêm 3 s khi còn tab khác lúc có bản chờ) — chỉ khi mạng chậm hoặc nhiều tab ngay sau deploy; sửa cần giao thức trả lời mới giữa worker và trang.
  - `[low]` `[reject]` (blind) Không bật navigation preload — tối ưu hiệu năng, không có lỗi người dùng gặp; thêm nhánh mới.
  - `[medium]` `[patch]` (blind) Phản hồi CDN opaque được lưu và mang sang mọi build — gộp với edge E1–E3: mục opaque không bao giờ trả cho request `cors`, coi như thiếu, lấy mạng và thay mục cũ.
  - `[low]` `[reject]` (blind) Cache cùng origin theo danh sách chặn, URL tích luỹ qua các build — app chỉ xin bộ file cố định của build; không có endpoint cùng origin; không nêu được hại cụ thể.
  - `[false]` `[reject]` (blind) Cache của SW Flutter cũ (`flutter-app-cache`…) không bị xoá — Flutter 3.50.1 chỉ sinh SW tự huỷ (`build/web/flutter_service_worker.js`: install → skipWaiting, activate → unregister), chưa bao giờ tạo cache nào từ Story 1.1.
  - `[low]` `[patch]` (blind) Điều hướng nhận 5xx của host thì hiện trang lỗi thay vì vỏ đã cache — gộp với edge E7: `status >= 500` mà có vỏ cache thì trả vỏ cache; thêm test node.
  - `[medium]` `[patch]` (blind) Bước 1 của S5 sai với Safari iOS 26 (nút Chia sẻ nằm trong menu "•••") — đổi `homeScreenHintStepShare` vi/en nêu cả menu "•••" của iOS 26 (thay chuỗi trong Design Notes), tạo lại golden S5 windows + linux.
  - `[maybe-false]` `[reject]` (blind) Trình duyệt trong app dùng UA giống Safari (SFSafariViewController) vẫn thấy S5 — cần kiểm UA thật của SFSafariViewController/WKWebView trên iPhone; nếu đúng chỉ là `low` (S5 hiện một lần trong kho riêng của app đó).
  - `[low]` `[patch]` (blind) Kiểm tay offline từ màn hình chính thiếu bước mở icon một lần lúc có mạng — sửa câu trong `docs/firebase-environments.md`.
  - `[medium]` `[defer]` (blind) Mở web offline có thể dừng ở S2 (đồng ý không đọc được) — có từ trước: web dùng cache Firestore bộ nhớ (deferred AD-2 của 1.8); đã ghi ở docs; ghi `deferred`.
  - `[low]` `[patch]` (blind) Test "the first frame before any active worker sends nothing" không có assert — gộp với VG5: thêm worker giả `waiting` khi `active: null`, assert không có message.
  - `[low]` `[defer]` (blind) `flutter test` nay cần `node` mà `AGENTS.md` chưa nói — sửa nằm ở file ngữ cảnh agent (`AGENTS.md`); runner CI ubuntu có sẵn Node; ghi `deferred`.
  - `[false]` `[reject]` (blind) Semantics bật cho mọi người dùng web tốn tài nguyên — AD-18 ("Bật semantics ngay khi khởi động") và UX-DR302 buộc đúng hành vi này.
  - `[medium]` `[patch]` (edge E1) Mục CDN opaque trong cache trả cho request `cors` → trình duyệt từ chối, Firebase JS/font lỗi cả khi online — `handleCacheFirst` coi mục opaque là thiếu với request `cors`: lấy mạng, lưu nếu được, mạng lỗi thì `Response.error()`; thêm test.
  - `[medium]` `[patch]` (edge E2) CORS lỗi chớp nhoáng rồi no-cors thành công → lưu mục opaque vĩnh viễn — cùng gốc E1; mục opaque được thay ở lần xin `cors` đầu tiên lúc online.
  - `[medium]` `[patch]` (edge E3) Mục opaque bị chép sang cache build mới — cùng gốc E1; mục chép sang cũng được thay như trên.
  - `[medium]` `[patch]` (edge E4) Worker cùng `v` với build đang chạy cài lại vào cache sống → trộn engine — cùng gốc blind đầu; guard trong `installShell`.
  - `[low]` `[reject]` (edge E5) Bản chờ kích hoạt muộn hơn 3 s sau `activate-update` → bản cũ chạy khi cache cũ bị xoá — cần worker cũ bận > 3 s (hiếm); sửa cần huỷ/kéo dài giao thức kích hoạt; docs được chỉnh để không hứa "không bao giờ trộn".
  - `[low]` `[patch]` (edge E6) Điều hướng tới `/__/…` cùng origin vẫn đi `handleNavigation` (lệch ma trận "SW không xử lý `/__/`") — listener `fetch` bỏ qua `/__/` trước nhánh điều hướng; thêm test.
  - `[low]` `[patch]` (edge E7) 5xx khi điều hướng — cùng gốc blind 5xx.
  - `[low]` `[reject]` (edge E8) `caches.open` lỗi thì mọi file lỗi mạng — trình duyệt chặn storage thường không cho đăng ký SW; sửa là guard mới cho tình huống không chỉ ra được.
  - `[low]` `[reject]` (edge E9) File nạp sau first frame nhưng trước `clients.claim` không vào cache ở lần offline đầu — chỉ font dự phòng nạp muộn; lần mở online sau sẽ cache; sửa cần thêm đường báo URL.
  - `[maybe-false]` `[reject]` (edge E10) SFSafariViewController có UA y hệt Safari — trùng blind; cần UA thật để xác định; nếu đúng chỉ `low`.
  - `[low]` `[patch]` (edge E11, claim) Docs hứa "một lần mở không bao giờ trộn hai build" quá mạnh — sửa câu docs nêu trường hợp kích hoạt muộn sau 3 s.
  - `[low]` `[patch]` (edge E12, claim) `/__/` vẫn được xử lý khi là điều hướng — cùng gốc E6.
  - `[low]` `[patch]` (verification-gap) Adapter S5 web thật (export có điều kiện, js_interop) không test nào chạy — `integration_test/app_test.dart` trên web assert `createHomeScreenHintService()` là `BrowserHomeScreenHintService` với `inIphoneSafariTab == false`.
  - `[low]` `[reject]` (verification-gap) Không kiểm `build/web/index.html` có build id thật — cần bước grep trong `ci.yml` (`.github/` ngoài phạm vi pipeline); ghi rủi ro cho Vuong.
  - `[low]` `[patch]` (verification-gap) Hợp đồng message/`?v=` giữa trang và worker chỉ test với giả mỗi bên — thêm test node nối URL đăng ký và message thật của `sw_client.js` vào `sw.js` thật.
  - `[low]` `[patch]` (verification-gap) Nhánh `storableCopy` cho phản hồi redirected chưa test — thêm test install với `./` `redirected: true`, offline vẫn trả vỏ.
  - `[low]` `[patch]` (verification-gap) Test "first frame … sends nothing" không assert — cùng gốc blind.
  - `[low]` `[reject]` (verification-gap, other) Fallback SPA trả `index.html` cho file thiếu — cùng lý do dòng blind về fallback SPA.
  - `[low]` `[reject]` (intent) AC1/AC2 chỉ kiểm bằng file nguồn và giả lập node, không trong trình duyệt — cần job trình duyệt có SW (sửa `.github/`); subagent đã kiểm tay trong Chrome headless (offline + đổi build); danh sách kiểm tay trên thiết bị ở docs.
  - `[low]` `[reject]` (intent) Semantics kiểm trên VM, không kiểm DOM trang — e2e không đi qua `bootstrap`; sửa cần dựng lại e2e quanh `bootstrap`.
  - `[false]` `[reject]` (intent) Reflow kiểm ở 320 px logic chứ không phải CSS px — trên Flutter web px logic bằng CSS px (`devicePixelRatio` = tỉ lệ zoom), nên test 320 px logic là 320 CSS px.
  - `[low]` `[reject]` (intent) S5 theo "lần đầu vào khung app trên máy" chứ không theo sự kiện đăng nhập đầu — EXPERIENCE "một lần sau S4/S1" và AC 2.x "nếu chưa hiện lần nào" cùng cách đọc theo máy; tài khoản thứ hai cùng máy không cần lại.
  - `[false]` `[reject]` (intent) e2e làm S5 hiện trên Android/Chrome — đó là service giả trong test; mặc định thật là `NoHomeScreenHintService`, có test.
  - `[false]` `[reject]` (intent) Không HALT dù cần kiểm tay trên thiết bị — kiểm tay sau deploy không phải bước tiên quyết ngoài repo (console, secret, billing, store) theo quy tắc HALT.

### 2026-11-29 — Review pass
- verdicts: 38 findings — high 0, medium 1, low 28, false 6, maybe-false 3
- findings:
  - `[medium]` `[patch]` (blind) `activateShell` xoá cả cache của build mới hơn đang cài: build B1 active, B2 chờ, trang mang build B3 → `register('sw.js?v=B3')` resolve khi B3 còn `installing`, trang xin B2 kích hoạt, B2 xoá `ourmoney-shell-B3` giữa lúc B3 cài → B3 lên với cache rỗng (`./` không bao giờ được lưu lúc chạy) và mở offline lỗi — `activateShell` giữ cache của `registration.installing`/`waiting`; thêm test node (fail trên code cũ).
  - `[low]` `[patch]` (blind) Khoá tải lại một lần theo build id của trang, không theo build đang chờ: hai deploy giữa hai lần mở → tải lại vào B2 và ghi khoá B3, sau đó B3 chờ mà bị chặn cả phiên — khoá lấy `v` từ `registration.waiting.scriptURL` (dự phòng build của trang); thêm test (fail trên code cũ).
  - `[low]` `[reject]` (blind) carried — Không kiểm file trong cache thuộc đúng build (deploy trùng lúc cài) — như dòng pass trước: chỉ khi deploy đúng trong vài giây cài; sửa cần guard so build id.
  - `[low]` `[reject]` (blind) carried — Fallback SPA trả `index.html` 200 cho file thiếu và bị lưu/chép sang build sau — như dòng pass trước: app không xin file không tồn tại; sửa cần guard content-type.
  - `[low]` `[patch]` (blind) Mỗi deploy tải lại toàn bộ file tuỳ chọn (CanvasKit, font, icon) vì `cache: 'reload'` bỏ qua HTTP cache — gặp ở mọi deploy, sửa trực tiếp: `cacheOptional` dùng `cache: 'no-cache'` (hỏi lại server, 304 khi không đổi); file bắt buộc vẫn `reload`; test cập nhật.
  - `[false]` `[reject]` (blind) Chỉ báo file đã nạp một lần ở first frame nên file nạp sau không bao giờ vào cache — sai: khi trang đã được SW điều khiển, mọi request cùng origin/CDN đi qua `handleCacheFirst` và được lưu; phần còn lại (trước `clients.claim` ở lần đầu) là E9 đã loại ở pass trước.
  - `[low]` `[reject]` (blind) Không có đường gỡ SW (kill switch); đăng ký cũ trên `localhost` chiếm phiên `flutter run` — `sw.js` không bao giờ được cache và đăng ký dùng `updateViaCache: 'none'`, nên một `sw.js` sửa lỗi luôn tới được máy; `flutter run`/`flutter drive` dùng cổng ngẫu nhiên; sửa là nhánh unregister mới cho tình huống hiếm.
  - `[low]` `[reject]` (blind) carried — Build id dựa token Flutter deprecated, chỉ test file nguồn — như dòng pass trước: cần bước CI trong `.github/` (intent cấm sửa); ghi rủi ro cho Vuong.
  - `[low]` `[reject]` (blind) carried — SW thật không chạy đầu-cuối trong test tự động — như dòng pass trước (AC kiểm bằng giả lập node, cần job trình duyệt trong `.github/`).
  - `[low]` `[reject]` (blind) Trang trắng khi giữ Flutter chờ, không splash, không navigation preload — preload và chờ ~9 s đã loại ở pass trước; splash là UI mới ngoài intent, chỉ thấy khi mạng chậm.
  - `[low]` `[patch]` (blind) Adapter S5 trình duyệt chưa test đọc/ghi `localStorage` thật — gộp với verification-gap 3: e2e web gọi `markShown()` trên service thật rồi kiểm service mới có `wasShown == true` (và `false` trước đó, profile mới mỗi lượt).
  - `[maybe-false]` `[reject]` (blind) carried — SFSafariViewController/Brave dùng UA y hệt Safari nên thấy S5 — như dòng pass trước: cần UA thật trên iPhone; nếu đúng chỉ `low`.
  - `[low]` `[patch]` (blind) Doc comment của `bootstrap` gắn S5 với `[isWeb]` nhưng S5 chọn bằng import có điều kiện; không có tham số tiêm service S5 — sửa doc comment cho đúng; phần thêm tham số bị loại như verification-gap 2.
  - `[low]` `[reject]` (blind) Chuỗi `homeScreenHintWhyReminders` nói về nhắc ghi sổ chưa có tới Story 12.3 — chuỗi lấy từ Design Notes/EXPERIENCE (nêu điều kiện của iOS, không hứa tính năng đã có); sửa là sửa spec.
  - `[low]` `[reject]` (blind) Chuỗi `homeScreenHintWhyData` nói Safari xoá thay đổi chưa đồng bộ sau 7 ngày trong khi web đang dùng cache bộ nhớ — chuỗi theo Design Notes, đúng khi FR-20 bật cache persistent; sửa là sửa spec.
  - `[low]` `[reject]` (blind) Ba bước S5 không đánh số — thứ tự đọc semantics theo bố cục đã đúng; thêm số là thay đổi UI ngoài Design Notes, người dùng khó gặp vấn đề.
  - `[low]` `[reject]` (edge E1) Cache miss cùng origin sau deploy mới lưu file của build mới vào cache build cũ — app chỉ xin bộ file cố định của build (không deferred import); file thiếu thường là asset cùng nội dung; sửa cần guard mới.
  - `[low]` `[reject]` (edge E2) carried — `caches.open`/`match` lỗi thì mọi file lỗi — như E8 pass trước.
  - `[maybe-false]` `[reject]` (edge E3) `cache-urls` lấy lại file cùng origin bằng chế độ HTTP cache mặc định có thể lưu file cũ — cần xác nhận header `Cache-Control` của Workers Static Assets (mặc định được ghi là `max-age=0, must-revalidate`, khi đó luôn hỏi lại server); nếu đúng chỉ `low`.
  - `[low]` `[reject]` (edge E4) carried — Fallback SPA trả `index.html` cho file bắt buộc thiếu → cài build hỏng — như dòng pass trước: file bắt buộc luôn có trong build.
  - `[low]` `[patch]` (edge E5) Khoá tải lại theo sai build — cùng gốc với dòng blind thứ hai; cùng sửa.
  - `[maybe-false]` `[reject]` (edge E6) carried — SFSafariViewController có UA giống Safari — như pass trước.
  - `[low]` `[patch]` (edge E7, claim) Docs nói một lần mở chạy file của một build, nhưng lần mở thấy build mới chạy `index.html` mới với script cũ — sửa docs: `index.html` luôn lấy từ mạng, giữ thay đổi của nó tương thích bản trước; thêm câu về hai deploy giữa hai lần mở.
  - `[low]` `[reject]` (verification-gap 1) carried — Không kiểm `flutter build web` điền build id — như dòng pass trước: cần bước trong `.github/`; đã kiểm tay lần này (`build/web/index.html` có `ourMoneyBuild = "1474513545"`).
  - `[low]` `[reject]` (verification-gap 2) Test `bootstrap` vẫn pass khi bỏ override S5 — sửa cần thêm tham số mới cho `bootstrap`; ai xoá dòng override là hiếm và e2e web giờ kiểm adapter thật.
  - `[low]` `[patch]` (verification-gap 3) `localStorage` của adapter S5 không chạy trong trình duyệt thật — đã thêm vào e2e web (cùng dòng blind adapter); nửa standalone không kiểm được trong Chrome headless, để danh sách kiểm tay.
  - `[low]` `[patch]` (verification-gap 4) Điều hướng quá 3 s mà không có vỏ cache chưa có test — thêm test node: mạng trả muộn sau timer 3 s → trả bản mạng.
  - `[low]` `[reject]` (verification-gap, other) `version.json?cachebuster=…` của `PackageInfo` tích vào cache shell và được lấy lại mỗi build — `PackageInfo.fromPlatform()` chỉ gọi khi ghi đồng ý (`firestore_consent_repository.dart:173`), vài mục nhỏ trong đời máy; sửa cần thêm điều kiện mới.
  - `[low]` `[reject]` (intent) carried — Kỳ vọng ở trình duyệt thật (offline, đổi build, nhận diện iPhone, semantics trong DOM, cài đặt) chỉ kiểm bằng giả lập — như các dòng intent pass trước; cần job trình duyệt trong `.github/`.
  - `[low]` `[reject]` (intent) Job `check` của CI không `setup-node`, dựa Node có sẵn trên runner — sửa nằm ở `.github/` mà intent cấm; runner ubuntu có Node; điều kiện Node đã ghi `deferred`.
  - `[false]` `[reject]` (intent) Diff vượt hợp đồng ở nhánh điều hướng `/__/`, 5xx, chờ mạng khi không có vỏ, chặn cài lại build active, mục opaque với `cors` — đều là patch có chủ đích của pass trước (ghi ở log), không có kết quả xấu.
  - `[false]` `[reject]` (intent) Chép mục CDN thay vì lấy lại, giới hạn 10 s/500 URL — Always của intent ghi "mọi URL … (vỏ cùng tên + CDN đã dùng)"; URL CDN bất biến nên chép là đúng; giới hạn là guard, không có hại.
  - `[low]` `[reject]` (intent) carried — Bản chờ kích hoạt muộn sau 3 s đổi build dưới trang đang chạy — như E5 pass trước.
  - `[false]` `[reject]` (intent) Tiêu đề "Vì sao nên thêm" dùng `label-lg` thay `title-md` — DESIGN.md không có token `title-md`; `label-lg` là kiểu tiêu đề phụ của hệ thiết kế.
  - `[low]` `[reject]` (intent) `homeScreenHintStepShare` khác chuỗi trong Design Notes — chuỗi code đúng theo patch iOS 26 của pass trước; sửa là sửa spec.
  - `[low]` `[reject]` (intent) carried — S5 theo máy chứ không theo lần đăng nhập — như dòng pass trước.
  - `[false]` `[reject]` (intent) `integration_test/support/screenshots.dart` và layout 320 nằm ngoài hợp đồng — sửa treo chụp ảnh Android đã ghi ở Auto Run Result; layout 320 thuộc task list và AC; không có kết quả xấu.
  - `[false]` `[reject]` (intent) Spec `in-review` lệch `sprint-status.yaml` `done` — đó là trạng thái tạm của chính lượt review này, trả về `done` khi kết thúc.

## Design Notes

- **Vì sao đăng ký ở `index.html`:** điều hướng đi mạng trước nên `index.html` luôn mới và biết build id mới; `flutter_bootstrap.js`, `main.dart.js` và CanvasKit đi cache trước nên một lần mở luôn chạy trọn một build (không lẫn bootstrap mới với `main.dart.js` cũ). Bản mới cài nền ở lần mở này, kích hoạt ở lần mở sau trước khi Flutter chạy.
- **Danh sách vỏ:** Flutter không sinh danh sách file (trừ `--web-content-hash` cần sửa CI) nên SW lấy danh sách bắt buộc cố định + font từ `FontManifest.json` + tài nguyên trang báo sau first frame (đúng biến thể CanvasKit trình duyệt dùng) + URL của bản trước khi cập nhật. Firebase JS SDK nạp từ `www.gstatic.com/firebasejs/<phiên bản>/` (URL bất biến) phải cache, không thì offline `Firebase.initializeApp` chờ 15 s rồi lỗi.
- **Offline vẫn giới hạn:** web dùng cache Firestore bộ nhớ nên mở offline thấy vỏ app nhưng chưa đọc được đồng ý/dữ liệu (có thể về S2); thuộc deferred AD-2 và FR-20 (Epic 2). Ghi ở docs.
- **Chuỗi (vi / en):** `commonClose` "Đóng"/"Close"; `homeScreenHintTitle` "Thêm OurMoney vào màn hình chính"/"Add OurMoney to your Home Screen"; `homeScreenHintIntro` "Mở OurMoney như một app, ngay từ màn hình chính của iPhone."/"Open OurMoney like an app, right from your iPhone Home Screen."; `homeScreenHintStepShare` "Chạm nút Chia sẻ (ô vuông có mũi tên lên) trên thanh công cụ của Safari."/"Tap the Share button (the square with an arrow pointing up) in the Safari toolbar."; `homeScreenHintStepAdd` "Chọn \"Thêm vào MH chính\". Không thấy thì cuộn xuống danh sách."/"Choose \"Add to Home Screen\". If you do not see it, scroll down the list."; `homeScreenHintStepConfirm` "Chạm \"Thêm\", rồi mở OurMoney từ biểu tượng mới."/"Tap \"Add\", then open OurMoney from the new icon."; `homeScreenHintWhyHeading` "Vì sao nên thêm"/"Why add it"; `homeScreenHintWhyData` "Nếu 7 ngày không mở OurMoney trên Safari, Safari có thể xoá các thay đổi chưa đồng bộ trên máy này. Mở từ màn hình chính thì không bị giới hạn này."/"If you do not open OurMoney in Safari for 7 days, Safari may delete changes on this phone that are not synced yet. Opened from the Home Screen, it does not have this limit."; `homeScreenHintWhyReminders` "Nhắc ghi sổ chỉ chạy khi OurMoney đã có trên màn hình chính."/"Reminders to record only work once OurMoney is on your Home Screen."
- **Chỉ Safari:** AC ghi "Safari iPhone"; trình duyệt khác trên iOS và webview trong app (Zalo, Facebook) không được hướng dẫn này áp dụng đúng nên không hiện.

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: exit 0
- `flutter analyze` -- expected: không lỗi, không cảnh báo
- `dart run tool/check_imports.dart` -- expected: OK
- `node --test test/web/service_worker.test.mjs test/web/sw_client.test.mjs` -- expected: pass
- `flutter test` -- expected: tất cả pass, gồm golden (Linux golden trong WSL như các story trước)
- `flutter build web --release --dart-define=FLAVOR=dev` -- expected: thành công; `build/web/index.html` có build id thật, `build/web/flutter_bootstrap.js` không có `serviceWorkerSettings`
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên emulator Android -- expected: pass
- Bản web như CI (chromedriver + `flutter drive` 390×844 trong `emulators:exec`) -- expected: pass, có ảnh `02b-home-screen-hint`

**Manual checks (if no CLI):**
- Phục vụ `build/web` bằng máy chủ tĩnh cục bộ: mở Chrome, rồi DevTools offline + tải lại → app vẫn chạy; build lại, tải lại hai lần → bản mới.
- Trên `dev` (Vuong, sau merge): Safari iPhone (tab và từ màn hình chính) thấy S5 đúng một lần, cài được, mở offline; Android Chrome/desktop cài được, không có S5; đăng nhập Google popup trong chế độ standalone.

## Auto Run Result

Status: done

**Tóm tắt:** Bản web thành PWA: `web/sw.js` (service worker tự viết) cache vỏ app theo build id mà `flutter build web` sinh (`{{flutter_service_worker_version}}` trong `index.html`); điều hướng đi mạng trước (≤ 3 s, lỗi/5xx → vỏ cache), file của app và CDN bất biến (Firebase JS, font gstatic) đi cache trước; bản mới cài nền và có hiệu lực ở lần mở sau (`web/sw_client.js` xin bản chờ kích hoạt khi chỉ còn một cửa sổ, tải lại một lần trước khi Flutter chạy). `web/flutter_bootstrap.js` tự viết không đăng ký SW tự huỷ của Flutter và lấy CanvasKit cùng origin. Manifest có `id`/`scope`/`start_url`, màu theo token, thêm `apple-touch-icon` 180×180. Semantics bật ngay khi khởi động trên web. S5 (bottom sheet "Thêm vào màn hình chính") hiện một lần trên Safari iPhone ở tab thường, khi vào khung app sau đăng nhập và đồng ý; nhớ bằng `localStorage`.

**File thay đổi:**
- `web/sw.js`, `web/sw_client.js`, `web/flutter_bootstrap.js` — service worker, script đăng ký/kích hoạt bản mới, bootstrap tự viết.
- `web/index.html`, `web/manifest.json`, `web/icons/apple-touch-icon.png` — build id, thứ tự script, meta iOS, manifest đủ trường.
- `lib/app/web_semantics.dart`, `lib/app/bootstrap.dart` — bật semantics trên web; override service S5.
- `lib/services/home_screen_hint_service.dart`, `lib/services/impl/home_screen_hint/*` — port S5, nhận diện Safari iPhone, adapter trình duyệt (js_interop) và stub.
- `lib/presentation/home_screen_hint/*`, `lib/app/router.dart`, `lib/app/providers.dart` — S5 và gate bọc `AppShell`.
- `lib/l10n/app_vi.arb`, `app_en.arb` — 9 chuỗi S5 + `commonClose`.
- `test/web/*` — test node cho SW và script trang (56), chạy qua `web_shell_test.dart` cùng kiểm tĩnh manifest/index/bootstrap/icon.
- `test/**` khác — S5 (widget, golden windows + linux), nhận diện UA, semantics, bootstrap, layout 320×640; fake service S5.
- `integration_test/app_test.dart` — S5 một lần (`02b-home-screen-hint`), không hiện lại; trên web kiểm adapter thật. `integration_test/support/screenshots.dart` — ảnh Android quá 30 s thì bỏ qua và chạy tiếp, mỗi nhịp yêu cầu vẽ lại (sửa treo chập chờn của plugin chụp ảnh Android, xem Verification).
- `docs/firebase-environments.md` — mục "Installable web app (Story 1.9)" và danh sách kiểm tay.

**Kết quả review (41 phát hiện: 0 high, 8 medium, 26 low, 5 false, 2 maybe-false):**
- Patch đã áp (10 entry): không cài lại build đang active (medium); mục CDN opaque không trả cho request `cors` (medium); chuỗi bước Chia sẻ theo Safari iOS 26 "•••" (medium — thay chuỗi `homeScreenHintStepShare` trong Design Notes, golden tạo lại); 5xx khi điều hướng → vỏ cache; bỏ qua điều hướng `/__/`; docs (không hứa "không bao giờ trộn build", bước mở icon lúc online); test "first frame" có assert; e2e web kiểm adapter S5 thật; test hợp đồng trang ↔ worker; test phản hồi redirected. Đếm theo verdict entry: medium 3, low 7.
- Defer (ghi ở `deferred`): mở web offline có thể về S2 vì cache Firestore bộ nhớ (medium, có từ trước, AD-2); AGENTS.md chưa ghi `flutter test` cần `node` (low, file ngữ cảnh agent).
- Bị loại (lý do ở Review Triage Log): fallback SPA cache `index.html` dưới tên asset; deploy trùng lúc cài; build id dựa token Flutter deprecated và không test bản build thật (cần bước CI); chờ tới ~9 s khi nhiều tab; navigation preload; tích luỹ URL cùng origin; kích hoạt muộn > 3 s; `caches.open` lỗi; file nạp trước `claim`; kiểm AC trong trình duyệt/DOM (cần job trình duyệt); S5 theo máy chứ không theo sự kiện đăng nhập. Maybe-false (nếu đúng chỉ low): SFSafariViewController có UA giống Safari. False: cache SW Flutter cũ (SW Flutter 3.50 chưa từng cache), semantics bật cho mọi người (AD-18 buộc), reflow px logic = CSS px, e2e hiện S5 trên Android (service giả), HALT vì kiểm tay.
- Đề xuất review tiếp: `true` — ba entry medium được patch; hai cái trong `sw.js` (chặn cài lại build đang active, mục opaque với request `cors`) chỉ được kiểm bằng giả lập node, chưa chạy trong trình duyệt thật; chuỗi iOS 26 chưa kiểm trên iPhone.

**Kiểm tra đã chạy (sau patch):**
- `dart run build_runner build` — thành công; `dart format --set-exit-if-changed` — 0 thay đổi; `flutter analyze` — không lỗi; `dart run tool/check_imports.dart` — OK.
- `node --test test/web/service_worker.test.mjs test/web/sw_client.test.mjs` — 56/56 pass. `flutter test` — 807 pass, 1 skip có từ trước.
- `flutter build web --release --dart-define=FLAVOR=dev` (trước patch) — thành công; `build/web/index.html` có build id thật, bootstrap của app không truyền `serviceWorkerSettings`.
- Android `emulators:exec … "flutter test integration_test --flavor dev -d emulator-5554"`: trước khi sửa helper chụp ảnh, 3/4 lần treo ở ảnh `09`/`10-sidebar` (plugin Android lặp vô hạn khi không có ảnh Flutter mới, `FlutterDeviceScreenshot.takeScreenshot`); sau khi sửa: 2/2 pass (một lần ghi "Screenshot "10-sidebar" timed out; continuing without it.").
- Bản web như CI (chromedriver + `flutter drive` headless 390×844 trong `emulators:exec`) — pass sau patch; ảnh `02b-home-screen-hint` đúng.
- Subagent kiểm tay trong Chrome headless phục vụ `build/web`: lần đầu cache vỏ, CanvasKit, font, Firebase JS; tắt server vẫn mở được; đổi build id → bản cũ chạy, bản mới chờ, lần mở sau chuyển sang bản mới, xoá cache cũ, tải lại một lần.

**Rủi ro còn lại / việc cho người (Vuong):**
- Kiểm tay trên `dev` sau merge (danh sách ở docs): Safari iPhone tab và từ màn hình chính (S5 một lần, cài được, mở offline sau khi mở icon một lần lúc online), Android Chrome/desktop cài được và không có S5, đăng nhập Google popup trong chế độ standalone.
- Nên thêm bước CI kiểm `build/web/index.html` có `window.ourMoneyBuild = "<số>"` (sửa `.github/`, pipeline không làm): nếu Flutter bỏ token này, SW tắt im lặng.
- Mở web offline chỉ có vỏ app (deferred AD-2). Ảnh Android quá 30 s nay bị bỏ qua thay vì treo cả lượt chạy.
- Thư mục profile Chrome tạm `C:\Users\Administrator\AppData\Local\Temp\omcdp` do subagent tạo chưa xoá được (bị từ chối quyền), nằm ngoài repo.

### Lượt review tiếp theo (2026-11-29)

**Patch đã áp (7 entry: medium 1, low 6):**
- `web/sw.js` — `activateShell` giữ cache của build đang cài/đang chờ (medium: hai deploy giữa hai lần mở làm build mới nhất lên với cache rỗng, mở offline lỗi); file tuỳ chọn lấy lại bằng `cache: 'no-cache'` (304 khi không đổi) thay vì tải lại toàn bộ.
- `web/sw_client.js` — khoá tải lại một lần theo build của worker đang chờ, không theo build của trang.
- `test/web/service_worker.test.mjs`, `test/web/sw_client.test.mjs` — test giữ cache build đang cài/chờ, test khoá theo build chờ, test điều hướng quá 3 s không có vỏ cache, kiểm `no-cache` (59 test; ba test fail trên code cũ).
- `integration_test/app_test.dart` — e2e web gọi `markShown()` trên service S5 thật và kiểm service mới thấy `wasShown`.
- `lib/app/bootstrap.dart` — doc comment: S5 chọn khi biên dịch, không theo `isWeb`.
- `docs/firebase-environments.md` — `index.html` luôn lấy từ mạng nên lần mở thấy build mới chạy `index.html` mới với script cũ; hai deploy giữa hai lần mở thì build chờ cũ hơn lên trước.

**Defer:** không có mục mới. **Bị loại:** 29 dòng (lý do ở Review Triage Log, pass thứ hai), trong đó 12 dòng `carried` từ pass trước; 6 `false`, 3 `maybe-false` (nếu đúng chỉ `low`).

**Đề xuất review tiếp:** `false` — lượt follow-up không patch `high` nào (patch theo verdict entry: medium 1, low 6).

**Kiểm tra đã chạy (sau patch):**
- `node --test test/web/service_worker.test.mjs test/web/sw_client.test.mjs` — 59/59 pass.
- `dart format --set-exit-if-changed` — 0 thay đổi; `flutter analyze` — không lỗi; `dart run tool/check_imports.dart` — OK; `flutter test` — 807 pass, 1 skip có từ trước.
- `flutter build web --release --dart-define=FLAVOR=dev` — thành công; `build/web/index.html` có `ourMoneyBuild = "1474513545"`; `serviceWorkerSettings` chỉ có trong mã loader của Flutter, bootstrap của app không truyền.
- Android `emulators:exec … "flutter test integration_test --flavor dev -d emulator-5554"` — pass (ảnh `10-sidebar` quá 30 s, bỏ qua như cũ).
- Bản web như CI (chromedriver + `flutter drive` headless 390×844 trong `emulators:exec`) — pass, có ảnh `02b-home-screen-hint`.

**Rủi ro còn lại:** như lượt trước (kiểm tay trên `dev`, bước CI kiểm build id, offline web chỉ có vỏ app). Hai sửa trong `sw.js`/`sw_client.js` lượt này chỉ được kiểm bằng giả lập node; nên thử trên `dev` sau hai deploy liên tiếp: mở offline sau khi build mới nhất lên.
