---
title: 'Story 1.4 — Khung điều hướng thích ứng theo kích thước màn hình'
type: 'feature'
created: '2026-11-28'
status: 'done'
baseline_revision: 'c974e7b170aa987a29b9ba7ffef223f106a9fd7c'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** App chỉ có màn splash; chưa có khung điều hướng nên người dùng không đi được tới Trang chủ, Sổ, Báo cáo, Hộ trên điện thoại lẫn máy tính (UX-DR118–120, 123, 126, 299, 391–394).

**Approach:** Một `StatefulShellRoute.indexedStack` (go_router 18.1.4) với 4 nhánh Trang chủ · Sổ · Báo cáo · Hộ; widget khung chọn bố cục theo bề rộng hiện tại: < 840dp là `top-app-bar` + `bottom-nav` 5 ô (ô giữa `fab-record`), ≥ 840dp là `sidebar-nav` 8 mục. Mọi đích hiện `empty-state` chữ từ ARB. App mở thẳng vào Trang chủ (chưa có đăng nhập; Story 1.5 thêm chốt đăng nhập trước khung).

## Boundaries & Constraints

**Always:**
- Mốc: compact < 600, medium 600–839, expanded ≥ 840, tính từ `MediaQuery.sizeOf(context).width` mỗi lần build (đổi theo xoay/đổi cỡ cửa sổ).
- Đổi lớp không dựng lại nhánh: `navigationShell` (có `GlobalKey` mặc định của go_router) được chuyển giữa hai bố cục nên vị trí điều hướng, ngăn xếp từng nhánh và `State` của màn được giữ.
- Giá trị thành phần lấy từ frontmatter DESIGN.md (`top-app-bar`, `bottom-nav`, `fab-record`, `sidebar-nav`, `empty-state`, xem Code Map); màu/bóng/chữ chỉ qua `context.appColors`, `context.appElevation`, `AppTypography`, `AppSpacing`, `AppRadius`. Độ mờ nền và blur của thanh là hằng trong `design_tokens.dart` (giống `scrimOpacity`).
- Mọi chuỗi qua ARB `vi` + `en` (mỗi khoá `vi` có `@khoá` mô tả, `required-resource-attributes: true`). Nhãn đầy đủ luôn có trong semantics; mục đang chọn có `selected: true`.
- Mục điều hướng và `fab-record` có vùng chạm ≥ 48×48, focus-ring bằng `FocusRing` (bo = bo mục + 4), `PressScale` cho `fab-record`.
- Icon: Material Icons có sẵn của Flutter — biến thể `_outlined` khi chưa chọn, biến thể tô đặc khi đang chọn (Design Notes).

**Never:**
- Không household-switcher, role-chip, menu người dùng, Đăng xuất (Story 2.1, 1.8); không port đếm thay đổi chờ đồng bộ (Story 1.8); không đăng nhập/chốt route (1.5); không mục nào trong hub Hộ (2.2); `fab-record` chưa mở form nào.
- Không dùng `NavigationBar`/`NavigationRail`/`FloatingActionButton` của Material cho ba thành phần thanh (không khớp DESIGN: ô giữa nhô 20px, co nhãn 1.3×); không thêm gói icon hay gói phụ thuộc mới.
- Không truy vấn Firestore, không sửa `.github/`, `tool/automation/`, `firestore.rules`, `functions/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Compact | rộng 360, `/home` | `top-app-bar` (tiêu đề "OurMoney") + `bottom-nav` Trang chủ · Sổ · [+] · Báo cáo · Hộ, Trang chủ đang chọn; nội dung lề 16 | N/A |
| Medium | rộng 700 | như compact; nội dung rộng tối đa 680, ở giữa, lề 24 | N/A |
| Expanded | rộng 1280 | không `top-app-bar`/`bottom-nav`; `sidebar-nav` 288 bên trái: "OurMoney", 8 mục theo thứ tự AC; nội dung có tiêu đề đích, lề 32 | N/A |
| Chạm tab khác | đang `/household/funds`, chạm Sổ rồi chạm Hộ | về lại Quỹ (nhánh giữ ngăn xếp) | N/A |
| Chạm tab đang chọn | đang `/household/funds`, chạm Hộ | về gốc nhánh `/household` | N/A |
| Chạm [+] | compact | không mở gì, không lỗi | N/A |
| Màn con | compact, `/household/funds` | bottom-nav còn, Hộ đang chọn; thanh trên có nút quay lại + "Quỹ"; quay lại → hub `/household` | N/A |
| Màn sửa toàn phần | route cấp gốc (ngoài shell) dùng `FullScreenPage` | không bottom-nav; thanh trên có ✕ + tiêu đề; ✕ → về màn cũ, trạng thái còn | N/A |
| Qua mốc 840 | expanded ở Quỹ → thu về 360 | bottom-nav, Hộ chọn, Quỹ có nút quay lại; cùng `Element` của màn | N/A |
| Hub trên expanded | compact ở `/household` → mở rộng 1280 | sidebar chọn "Hộ & Thành viên", nội dung là hub | N/A |
| 200% + 360 | `textScale = 2`, vi và en | nhãn bottom-nav co ≤ 1.3×, vẫn hiện chữ, không tràn | N/A |
| Tương phản cao | `highContrast = true` | nền hai thanh là `surface` đặc, không blur | N/A |
| Deep link web | mở `/reports` | Báo cáo đang chọn; `/` vẫn vào `/home` | N/A |

</intent-contract>

## Code Map

- `lib/app/router.dart` -- `routerProvider` (`@Riverpod(keepAlive: true)`) dựng `GoRouter(initialLocation: AppRoutes.splash)` với một route splash `/`. Đổi `initialLocation` sang `/home`, giữ route splash `/` (Story 1.5 chuyển về đó khi đang đọc trạng thái đăng nhập), thêm shell. Tách danh sách route thành hàm/hằng công khai (`appRoutes`) để test dựng `GoRouter` riêng có thêm route toàn màn. GoRouter dùng `initialLocation` khi URL nền tảng là `/` (`_effectiveInitialLocation`).
- `go_router-18.1.4/lib/src/route.dart:954-966` -- `StatefulShellRoute` tự tạo `GlobalKey<StatefulNavigationShellState>`; `navigationShell.goBranch(i, initialLocation: i == currentIndex)` là cách chạm tab chuẩn.
- `lib/app/app.dart` -- `OurMoneyApp` dùng `MaterialApp.router`, `appLocale = vi`, theme sáng/tối; không đổi.
- `lib/presentation/theme/` -- `design_tokens.dart` (`AppSpacing.margin/marginTablet/marginDesktop/minTouchTarget`, `AppRadius.md/full`, `scrimOpacity` dòng 14 là mẫu cho hằng độ mờ), `app_theme.dart:10-28` (`context.appColors`, `context.appElevation`), `app_elevation.dart:70-76` (`barTop`, `barBottom`, `level2`), `app_typography.dart` (`labelMd`, `labelLg`, `headlineSm`, `bodyMd`), `focus_ring.dart:24` (`FocusRing(borderRadius:, focused:, child:)`), `motion.dart:97` (`PressScale`). Cú pháp `const new(...)` của Dart 3.14, import `package:material_ui/material_ui.dart`.
- DESIGN.md frontmatter: `fab-record` dòng 236–243 (56px, icon 28, `rounded.full`, `offsetY -20px`, `level-2`, `primary`/`on-primary`); `top-app-bar` 615–620 (`surface`, `backgroundOpacity 0.85`, `backdropBlur 24px`, `minHeight 64px`, `bar-top`); `bottom-nav` 621–638 (`backgroundOpacity 0.9`, blur 24, `minHeight 64px`, `itemMinWidth 64px`, `iconSize 24px`, `label-md`, `labelMaxScale 1.3`, chỉ báo `primary` 64×32 `rounded.full`, icon chọn `on-primary` tô đặc, nhãn chọn `on-surface` 700, chưa chọn `on-surface-variant`, `bar-bottom`); `sidebar-nav` 639–651 (288px, `surface-container-lowest`, `bar-top`, `label-lg`, `on-surface-variant`, mục cao ≥ 48, đệm `space-sm space-md`, bo `rounded.md`, hover `surface-container-low`, chọn `primary-container`/`on-primary-container` tô đặc); `empty-state` 824–831 (icon 48 `on-surface-variant`, tiêu đề `headline-sm` `on-surface`, thân `body-md` `on-surface-variant`, đệm `space-xl space-md`). Prose 1012, 1020–1026, 1041, 1073–1080.
- `test/support/design_md.dart` -- `readDesignFrontmatter()`, `parsePx` dùng để so hằng thành phần với DESIGN.md.
- `test/support/theme_harness.dart` -- `setUpTestView(size:, brightness:, textScale:, disableAnimations:)`, `themedApp(home:)`; thêm tham số `highContrast` nếu cần.
- `test/presentation/theme/theme_golden_test.dart:13-20` -- mẫu golden theo hệ điều hành (`goldens/{windows,linux}/`, `goldenPlatforms`, skip hệ khác).
- `test/presentation/splash/splash_screen_test.dart` -- đang pump `OurMoneyApp` và chờ thấy splash; sau story này app mở `/home` nên các test splash pump `SplashScreen` trong `themedApp` (golden giữ nguyên ảnh) hoặc `router.go('/')`.
- `integration_test/app_test.dart` -- đang kiểm splash + theme trên Emulator, chụp `01-splash`; đổi sang kiểm khung. `integration_test/support/screenshots.dart` có `takeScreenshot`. CI web chạy `--browser-dimension=390x844@2` (compact).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- khoá mới; `test/l10n/arb_keys_test.dart` bắt hai file cùng tập khoá.
- `test/presentation/theme/color_literal_scan_test.dart` -- cấm mã màu ngoài `design_tokens.dart`; `withValues(alpha:)` được phép.
- Spine (`ARCHITECTURE-SPINE.md:30, 399, 419`): router ở `app/`, `presentation/<feature>/`; chỉ có go_router, không gói icon; không có feature `shell` nên khung đặt ở `lib/presentation/shell/`.

## Tasks & Acceptance

**Execution:**
- `lib/presentation/theme/design_tokens.dart` -- thêm `topAppBarOpacity = 0.85`, `bottomNavOpacity = 0.9`, `barBackdropBlur = 24` kèm chú thích nguồn DESIGN -- giữ quy tắc "giá trị thiết kế ở file token".
- `lib/presentation/shell/window_class.dart` -- `enum WindowClass { compact, medium, expanded }`, `WindowClass.fromWidth(double)`, `windowClassOf(BuildContext)`, hằng 600/840 và `mediumMaxContentWidth = 680`.
- `lib/presentation/shell/app_destination.dart` -- `enum AppDestination` 9 đích (home, book, reports, household, moneyAccounts, funds, categories, householdMembers, settings): path, icon outlined/tô đặc, nhãn, tiêu đề/thân empty-state (từ `AppLocalizations`), nhánh cha; danh sách `bottomTabs` (4) và `sidebarItems` (8 theo thứ tự AC); hàm thuần chọn mục sidebar theo location (đích có path dài nhất là tiền tố; `/household` → householdMembers).
- `lib/presentation/common/empty_state.dart` -- `EmptyState(icon:, title:, body:)` theo DESIGN `empty-state`; cuộn được khi chữ lớn.
- `lib/presentation/shell/app_top_bar.dart` -- thanh trên: màn gốc tab hiện tiêu đề `appTitle`; màn con có `BackButton` + tiêu đề; biến thể ✕ (`CloseButton`) cho màn toàn phần; nền `surface` × 0.85 + blur 24, đặc khi tương phản cao; bóng `barTop`; `minHeight 64`.
- `lib/presentation/shell/app_bottom_nav.dart`, `fab_record.dart` -- bottom-nav 5 ô theo DESIGN; nhãn dùng `textScaler.clamp(maxScaleFactor: 1.3)`, cho xuống tối đa 2 dòng và co thêm vừa ô nếu một từ vẫn tràn; `fab-record` nhô 20px, semantics/tooltip "Ghi Giao dịch", `onPressed` rỗng có chú thích (S11 ở Epic 3).
- `lib/presentation/shell/app_sidebar_nav.dart` -- sidebar theo DESIGN: đầu là tên app (chỗ cho household-switcher của 2.1), 8 mục, chân là `SidebarFooter(pendingCount:, account:)`: pill kiểu `pending-pill` "N thay đổi chờ đồng bộ" ẩn khi 0, khối người dùng (chữ cái đầu trong vòng `surface-container-high` + tên + vai trò tuỳ chọn) ẩn khi null; khung truyền 0 và null.
- `lib/presentation/shell/app_shell.dart` -- `AppShell(navigationShell:)`: compact/medium `Scaffold(extendBody: true, bottomNavigationBar: AppBottomNav)`, expanded `Row(sidebar, Expanded(navigationShell))`; cùng một `navigationShell` ở cả hai nhánh.
- `lib/presentation/shell/destination_page.dart`, `full_screen_page.dart` -- `DestinationPage(destination:)`: compact/medium có `AppTopBar` (gốc tab hoặc màn con theo `destination`), nội dung `EmptyState` với lề theo lớp và tối đa 680 ở medium; expanded không thanh trên, có tiêu đề `headline-sm`, lề 32. `FullScreenPage(title:, child:)` cho màn sửa toàn phần (✕, không bottom-nav vì nằm ngoài shell).
- `lib/app/router.dart` -- `AppRoutes` thêm path 9 đích; `appRoutes` = splash + `StatefulShellRoute.indexedStack` 4 nhánh (`/home`, `/book`, `/reports`, `/household` với con `members`, `accounts`, `funds`, `categories`, `settings`); `initialLocation: AppRoutes.home`; chạy `dart run build_runner build`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- nhãn: Trang chủ/Home, Sổ/Book, Báo cáo/Reports, Hộ/Household, Tài khoản tiền/Money accounts, Quỹ/Funds, Danh mục/Categories, Hộ & Thành viên/Household & members, Cài đặt/Settings, Ghi Giao dịch/Record a transaction, Điều hướng chính/Main navigation, plural `{count} thay đổi chờ đồng bộ`/`{count} change(s) pending sync`; tiêu đề + thân empty-state cho 9 đích (vd. Trang chủ "Chưa có Hộ" — "Khi bạn tạo hoặc tham gia một Hộ, tình hình tiền của cả nhà sẽ hiện ở đây."; Sổ "Sổ còn trống"; Báo cáo "Chưa có gì để báo cáo"; Tài khoản tiền "Chưa có Tài khoản tiền"; Quỹ "Chưa có Quỹ"; Danh mục "Chưa có Danh mục"; Hộ & Thành viên "Chưa có Thành viên"; Cài đặt "Chưa có cài đặt nào"), dùng thuật ngữ AGENTS.md.
- `test/presentation/shell/` -- test widget cho mọi dòng ma trận I/O và AC (dựng `OurMoneyApp` hoặc `GoRouter(routes: [...appRoutes, route toàn màn thử])` trong `ProviderScope`), test thuần `WindowClass.fromWidth` (599/600/839/840) và chọn mục sidebar, test so hằng thành phần với DESIGN.md, test vùng chạm (`androidTapTargetGuideline`, `labeledTapTargetGuideline`), golden compact 360×800 và expanded 1280×800 sáng theo mẫu `goldens/{windows,linux}/`.
- `test/presentation/splash/splash_screen_test.dart` -- pump splash trực tiếp; test mới "app mở vào Trang chủ".
- `integration_test/app_test.dart` -- giữ phần kiểm Emulator; sau `pumpWidget(OurMoneyApp)`: thấy khung compact + empty-state Trang chủ (thay kiểm splash; kiểm theme 1.3 chuyển sang màn Trang chủ), chụp `01-home`; chạm Sổ, Báo cáo, Hộ, mỗi lần kiểm empty-state và chụp `02-book`, `03-reports`, `04-household`; đặt kích thước logic 1280×800 qua `tester.view` → thấy sidebar, chạm Quỹ, chụp `05-sidebar` (bỏ ảnh nếu bề mặt không vẽ đúng); trả kích thước → bottom-nav, Hộ chọn, Quỹ có nút quay lại.

**Acceptance Criteria:**
- Given app mở với rộng < 840 (compact và medium), when hiển thị, then có `top-app-bar` và `bottom-nav` 5 ô đúng thứ tự, ô giữa là `fab-record`, mục chọn có chỉ báo `primary` 64×32 + icon tô đặc `on-primary` + nhãn 700 (không chỉ đổi màu), và medium giới hạn nội dung 680 ở giữa.
- Given rộng ≥ 840, when hiển thị, then có `sidebar-nav` 288 với đúng 8 mục theo thứ tự Trang chủ · Sổ · Báo cáo · Tài khoản tiền · Quỹ · Danh mục · Hộ & Thành viên · Cài đặt, mục chọn nền `primary-container`, và chân sidebar là chỗ trạng thái đồng bộ + người dùng (ẩn khi 0/null; với `pendingCount: 3` và một người dùng thì hiện "3 thay đổi chờ đồng bộ" và khối người dùng).
- Given mỗi đích trong 9 đích, ở cả vi và en, when mở, then thấy `EmptyState` đúng tiêu đề/thân ARB, không exception.
- Given các hằng thành phần trong mã, when test đọc frontmatter DESIGN.md, then khớp giá trị của `top-app-bar`, `bottom-nav`, `fab-record`, `sidebar-nav`, `empty-state` đã nêu ở Code Map.
- Given hai golden mới, when chạy `flutter test` trên Windows và Linux, then khớp.
- Given app trên emulator Android với Firebase Emulator, when chạy automation test, then đi qua 4 tab và sidebar như task trên, pass, có ảnh chụp.

## Spec Change Log

## Review Triage Log

### 2026-11-28 — Review pass
- verdicts: 32 findings — high 0, medium 3, low 20, false 5, maybe-false 4
- findings:
  - `[medium]` `[patch]` (blind) Trên web, deep link như `/reports` không mở được vì app dùng URL dạng hash, nên `/reports` vẫn vào `/`. Dòng "Deep link web" của ma trận vì vậy chưa đạt, và test giả lập `defaultRouteName` không bắt được lỗi này. — Đã vá: `main()` gọi `usePathUrlStrategy()` (không có tác dụng ngoài web); `flutter_web_plugins` (thuộc SDK) thành dependency trực tiếp. `wrangler.jsonc` đã có `not_found_handling: single-page-application`.
  - `[low]` `[patch]` (blind) Đường dẫn lạ (link cũ, gõ sai) hiện trang lỗi tiếng Anh của go_router, không có khung và không qua ARB. Phần "route `/household/*` sau này sẽ chọn nhầm mục sidebar" là phỏng đoán nên bị bác. — Đã vá: `onException: goHomeOnUnknownRoute` đưa về `/home`; thêm test "an unknown path opens Home".
  - `[medium]` `[patch]` (blind) Trên expanded, inset trái của hệ thống bị cộng hai lần: một lần ở `SafeArea` của sidebar, một lần ở `SafeArea` của trang. Gặp khi xoay ngang điện thoại có tai thỏ (rộng ≥ 840). — Đã vá: bọc `navigationShell` bằng `MediaQuery.removePadding(removeLeft: true)`; thêm test với inset trái 48.
  - `[low]` `[patch]` (blind) Ở medium có inset hai bên, nội dung lệch tâm và hẹp dưới 680, vì `side` tính từ bề rộng còn chứa inset. — Đã vá: trừ `insets.horizontal` trước khi chia đôi; thêm test 800 px với inset trái 48.
  - `[low]` `[reject]` (blind) Bóng `BoxShadow` vẽ cả phía dưới nền trong mờ 85–90%, làm thanh hơi ám màu. — Có thật, nhưng chỉ là ám 4–6% alpha, rất khó thấy; sửa phải tự vẽ bóng bằng painter riêng, không phải sửa trực tiếp.
  - `[low]` `[reject]` (blind) `AppTopBar.preferredSize = double.maxFinite` lọt vào `Scaffold.appBarMaxHeight`. — Hiện chưa có chỗ nào đọc giá trị này. Cách làm này có chủ đích để thanh cao theo chữ lớn; sửa phải tính chiều cao theo `textScaler`, tức là thêm cơ chế.
  - `[low]` `[reject]` (blind) Trên expanded, nút back của hệ thống ở `/household/funds` quay về hub `/household`, trong khi sidebar vẫn sáng "Hộ & Thành viên". — Đây là hành vi spec đã chọn (dòng "Hub trên expanded"). Ít gặp, và sửa cần đổi cấu trúc route.
  - `[low]` `[patch]` (blind) Chưa test thứ tự đọc của trình đọc màn hình (Trang chủ, Sổ, [+], Báo cáo, Hộ); thứ tự phím Tab cũng chưa đặt. — Đã thêm test duyệt semantics (chung gốc với dòng verification-gap bên dưới). Không đổi thứ tự Tab: điện thoại hiếm khi có bàn phím, và đặt thứ tự cần thêm `FocusTraversalOrder`.
  - `[low]` `[reject]` (blind) Mục điều hướng chỉ đọc "nút, đã chọn", không có vai trò tab hay "1 trên 4". — UX chỉ yêu cầu đọc "đã chọn", điều này đã có; thêm vai trò tab là thêm cơ chế.
  - `[false]` `[reject]` (blind) Nên đổi `semantics.dispose()` sang `addTearDown` để không rò handle khi test fail. — Đã thử, và 10 test fail với lỗi "A SemanticsHandle was active at the end of the test". `WidgetTester._verifySemanticsHandlesWereDisposed` chạy ngay sau thân test, trước các teardown, nên cách cũ là đúng; đã hoàn lại.
  - `[maybe-false]` `[reject]` (blind) Ảnh `05-sidebar` có thể bị cắt khi màn hình thật nhỏ hơn 1280. — Cần xem GIF CI hoặc ảnh trên Android mới biết. Nếu có thật thì chỉ ở mức low (ảnh minh hoạ); spec cho phép bỏ ảnh này.
  - `[low]` `[reject]` (blind) Nút ✕ của `FullScreenPage` không làm gì khi trang này là route đầu tiên. — Chưa có route thật nào dùng `FullScreenPage`; thêm nhánh fallback là thêm cơ chế.
  - `[low]` `[reject]` (blind) Bottom-nav chưa bỏ được [+] cho Người xem. — Vai trò chưa có, sẽ đến ở Epic 2; thêm tham số bây giờ là thêm bề mặt công khai.
  - `[medium]` `[patch]` (edge) Inset trái bị cộng hai lần trên expanded. — Cùng gốc với dòng blind ở trên; đã vá như trên.
  - `[low]` `[patch]` (edge) Đường dẫn lạ ra trang lỗi của go_router. — Cùng gốc với dòng blind ở trên; đã vá như trên.
  - `[low]` `[reject]` (edge) Hẹp hơn 336 px thì ô bị co dưới 64; hẹp hơn khoảng 296 px thì [+] đè lên ô bên cạnh. — Ở 320 px (mốc reflow nhỏ nhất) ô còn 60,8 > 56 của [+]; dưới 320 không phải bề rộng được hỗ trợ.
  - `[low]` `[reject]` (edge) Ở hub trên expanded, tiêu đề là "Hộ" nhưng mục sáng là "Hộ & Thành viên". — Cùng gốc với dòng back trên expanded ở trên; đây là quyết định của spec.
  - `[low]` `[reject]` (edge) ✕ không làm gì khi `FullScreenPage` là trang đầu. — Cùng gốc với dòng blind ở trên.
  - `[low]` `[reject]` (edge) Automation test sẽ fail trên máy tính bảng ≥ 840. — Pipeline chạy trên emulator điện thoại (`ANDROID_DEVICE`). Ép kích thước view sẽ làm ảnh chụp trên điện thoại lệch so với bề mặt thật.
  - `[low]` `[patch]` (verification-gap) Chưa test việc nhãn có từ quá dài được co cho vừa ô: bỏ `fitLongestWord` đi thì "Household" vỡ giữa từ mà test vẫn qua. — Đã vá: test 200%/360 kiểm từng từ của nhãn, dựng bằng `textScaler` và style của chính đoạn chữ, đều vừa `constraints.maxWidth`.
  - `[low]` `[patch]` (verification-gap) Chưa test thứ tự trình đọc màn hình qua bottom-nav. — Đã vá: thêm test `simulatedAccessibilityTraversal` kiểm thứ tự `['Trang chủ', 'Sổ', 'Ghi Giao dịch', 'Báo cáo', 'Hộ']`.
  - `[false]` `[reject]` (intent) Khung mở thẳng mà không cần đăng nhập. — Đăng nhập chưa tồn tại (Story 1.5); spec ghi rõ lý do để AC quan sát được ở bề mặt ngoài cùng, và route splash vẫn được giữ cho 1.5.
  - `[false]` `[reject]` (intent) Empty-state hiện vô điều kiện, không theo dữ liệu. — Epic 1 chưa có Hộ hay sổ nào, nên "chưa có dữ liệu" là trạng thái duy nhất có thể có.
  - `[low]` `[reject]` (intent) Quy tắc màn toàn phần chỉ được chứng minh bằng một route trong test. — Epic 1 chưa có màn sửa toàn phần thật; cơ chế (route ở gốc, ngoài shell) và widget đã có test.
  - `[low]` `[reject]` (intent) Trên compact chưa chạm vào được màn con nào, vì hub chưa có mục. — Hub có mục từ Story 2.2; màn con vẫn mở được qua deep link và khi thu từ desktop, đều có test.
  - `[low]` `[patch]` (intent) Chưa có test qua mốc 600 theo cả hai chiều. — Đã thêm test 360 → 700 → 360: giữ cùng `Element`, cùng location, lề đổi 16 → 24 → 16.
  - `[maybe-false]` `[reject]` (intent) Chân sidebar rỗng trong app thật. — Đúng ý "chỗ" của AC: port đếm thay đổi và người dùng đến ở Story 1.8. Muốn chắc thì cần Vuong xác nhận cách hiểu "chỗ"; nếu sai thì chỉ ở mức low.
  - `[maybe-false]` `[reject]` (intent) Chưa có household-switcher (UX-DR119/123). — Story 2.1 giao switcher; AC của 1.4 không nêu. Nếu sai thì chỉ ở mức low.
  - `[false]` `[reject]` (intent) Nhãn có thể nhỏ hơn 1,3×. — "co tối đa 1.3×" là giới hạn trên; co thêm để không vỡ giữa từ là đúng UX-DR299 ("không cắt").
  - `[low]` `[reject]` (intent) Chạm tab đang chọn thì về gốc tab, thay vì cuộn lên đầu như EXPERIENCE [ASSUMPTION]. — Các màn chưa có nội dung cuộn; về gốc tab là dòng ma trận của spec.
  - `[maybe-false]` `[reject]` (intent) Người xem phải có 4 ô. — Vai trò chưa có; cùng gốc với dòng blind ở trên. Nếu đúng thì chỉ ở mức low.
  - `[false]` `[reject]` (intent) Trạng thái của spec mâu thuẫn: khối Auto Run Result ghi `blocked`. — Khối đó do lần chạy lại 19:09 ghi, khi nó thấy chính phiên này đang sửa cây; bước Finalize thay khối này bằng kết quả thật. Không phải lỗi của mã.

## Design Notes

- **Icon:** DESIGN chọn Material Symbols Outlined nhưng spine không có gói icon nào. Material Icons có sẵn (font đóng gói, tree-shake) có cặp `_outlined`/tô đặc gần như cùng hình; dùng chúng, gom ở `AppDestination` để đổi sau chỉ sửa một chỗ. Gợi ý: home `home_outlined`/`home`, book `menu_book_outlined`/`menu_book`, reports `pie_chart_outline`/`pie_chart`, household `groups_outlined`/`groups`, accounts `account_balance_wallet_outlined`/…, funds `savings_outlined`/…, categories `category_outlined`/…, members `people_outline`/`people`, settings `settings_outlined`/`settings`, [+] `add`. Icon sidebar 20px (mock), bottom-nav 24px (token).
- **Vì sao chạy thẳng vào khung:** AC đặt "khi đã đăng nhập" nhưng đăng nhập là Story 1.5; app phải tới được khung thì AC mới quan sát được ở bề mặt ngoài cùng. Route splash `/` giữ lại cho 1.5.
- **Màn con trên expanded:** đích sidebar dưới nhánh Hộ là route con (`/household/funds`), nên khi thu về compact chúng thành màn con của tab Hộ có nút quay lại; trên expanded chỉ hiện tiêu đề, không nút quay lại.
- **Giảm độ trong suốt:** Flutter không có cờ này; dùng `MediaQuery.highContrastOf` cho "tương phản cao" của DESIGN 1041.
- **Nhãn tiếng Việt** theo EXPERIENCE (UX-Q5 còn mở, tạm *Trang chủ · Sổ · Báo cáo · Hộ*); "Household & members" dịch "Hộ & Thành viên" theo bảng thuật ngữ AGENTS.md.

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: exit 0
- `flutter analyze` -- expected: không lỗi, không cảnh báo
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test` -- expected: tất cả pass, gồm golden
- Golden Linux: chạy `flutter test test/presentation/shell` bằng Flutter 3.50.1 trong WSL (như Story 1.3) -- expected: pass; nếu không có WSL, giới hạn golden khung ở `windows` và ghi vào rủi ro còn lại
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney --only auth,firestore,storage "flutter test integration_test --flavor dev"` trên emulator Android -- expected: pass

## Auto Run Result

**Tóm tắt:** App có khung điều hướng thích ứng. App mở thẳng vào Trang chủ; đăng nhập chưa có, Story 1.5 sẽ thêm chốt.
- **Dưới 840dp:** `top-app-bar` và `bottom-nav` 5 ô Trang chủ · Sổ · [+] · Báo cáo · Hộ.
  - Ô [+] là `fab-record` nhô lên 20px và chưa mở form nào.
  - Hai thanh trong mờ (85% / 90%, blur 24); khi bật tương phản cao thì nền đặc.
  - Nhãn co tối đa 1,3× và co thêm nếu có từ không vừa ô.
  - Ở medium, nội dung rộng tối đa 680 và nằm giữa.
- **Từ 840dp:** `sidebar-nav` 288 với 8 mục. Chân sidebar là chỗ cho trạng thái đồng bộ và người dùng, ẩn khi không có dữ liệu.
- **Đích điều hướng:** 9 đích, mỗi đích hiện `empty-state` với chữ từ ARB (vi, en).
- **Giữ trạng thái:** đổi lớp qua 600/840 vẫn giữ nhánh, ngăn xếp và `State` của màn, vì `navigationShell` có `GlobalKey`.
- **Web:** dùng URL dạng đường dẫn (`/reports`); đường dẫn lạ đưa về Trang chủ.

**File thay đổi:**
- `lib/presentation/shell/`:
  - `window_class.dart`: mốc 600/840, lề, độ rộng 680.
  - `app_destination.dart`: 9 đích, 4 tab, 8 mục sidebar, icon, chọn mục sidebar theo location.
  - `app_top_bar.dart`: thanh trên với nút back hoặc ✕.
  - `app_bottom_nav.dart`, `fab_record.dart`: bottom-nav và nút [+].
  - `app_sidebar_nav.dart`: sidebar và `SidebarFooter`.
  - `app_shell.dart`: chọn bố cục; bỏ inset trái cho phần nội dung ở cạnh sidebar.
  - `destination_page.dart`: trang của từng đích; độ rộng 680 ở medium tính sau khi trừ inset.
  - `full_screen_page.dart`: khung cho màn sửa toàn phần.
- `lib/presentation/common/empty_state.dart`: thành phần `empty-state`.
- `lib/presentation/theme/design_tokens.dart`: độ mờ và blur của hai thanh.
- `lib/app/router.dart`: `appRoutes()` (splash và shell 4 nhánh, nhánh Hộ có 5 route con), mở ở `/home`, `goHomeOnUnknownRoute`.
- `lib/main.dart`, `pubspec.yaml`, `pubspec.lock`: `usePathUrlStrategy()` và dependency `flutter_web_plugins` (thuộc SDK).
- `lib/l10n/app_vi.arb`, `app_en.arb`: nhãn điều hướng, "Ghi Giao dịch", "Điều hướng chính", số thay đổi chờ đồng bộ (plural), chữ empty-state cho 9 đích.
- Test:
  - `test/presentation/shell/*` và `test/support/shell_harness.dart`, với golden compact và expanded cho cả `windows` lẫn `linux`.
  - Đã sửa `test/presentation/splash/splash_screen_test.dart`, `test/app/bootstrap_test.dart`, `test/presentation/theme/app_theme_test.dart`.
  - `test/flutter_test_config.dart` nạp font Material Icons; `test/support/theme_harness.dart` có thêm `highContrast`.
- `integration_test/app_test.dart`: đi qua 4 tab, mở sidebar ở 1280×800, chạm Quỹ, rồi thu về kích thước điện thoại.

**Kết quả review:** 32 phát hiện: 0 high, 3 medium, 20 low, 5 false, 4 maybe-false.
- **Đã vá 7 nhóm:**
  - Medium (2 nhóm):
    - Deep link trên web không chạy vì URL dạng hash.
    - Inset trái bị cộng hai lần trên expanded.
  - Low (5 nhóm):
    - Đường dẫn lạ ra trang lỗi của go_router.
    - Độ rộng 680 ở medium bị lệch khi có inset.
    - Thiếu test co từ dài cho vừa ô.
    - Thiếu test thứ tự trình đọc màn hình.
    - Thiếu test qua mốc 600.
- **Hoãn:** không có.
- **Bác** (lý do từng dòng ở Review Triage Log):
  - Bóng vẽ dưới nền trong mờ.
  - `preferredSize` vô hạn của thanh trên.
  - Nút back và mục sidebar ở hub trên expanded.
  - Thứ tự phím Tab và vai trò tab.
  - Ảnh `05-sidebar`.
  - ✕ khi `FullScreenPage` là trang đầu.
  - Người xem có 4 ô.
  - Bề rộng dưới 320.
  - Automation test trên máy tính bảng.
  - Màn toàn phần chỉ có trong test; màn con chưa chạm vào được trên compact.
  - Chân sidebar rỗng; chưa có switcher.
  - Chạm tab đang chọn thì về gốc thay vì cuộn lên đầu.
- **False (5):**
  - Đổi sang `addTearDown(semantics.dispose)`: đã thử, làm 10 test fail, nên đã hoàn lại.
  - Mở thẳng vào khung; empty-state vô điều kiện; nhãn nhỏ hơn 1,3×; trạng thái spec mâu thuẫn.

**Đề xuất review tiếp theo: `true`.** Lượt đầu đã vá 2 nhóm medium; số nhóm đã vá: 0 high, 2 medium, 5 low. Hai rủi ro chưa kiểm được:
- `usePathUrlStrategy()` mới được kiểm bằng phân tích. Chưa chạy trên bản build web thật hay preview Cloudflare, nhất là phần tải lại trang ở đường dẫn con và phần CI `flutter drive -d web-server`.
- `MediaQuery.removePadding` quanh `navigationShell` chỉ được kiểm bằng widget test với inset giả lập.

**Kiểm chứng (sau khi vá):**
- `flutter pub get`, `dart run build_runner build`: thành công.
- `dart format --set-exit-if-changed`: 0 file đổi. `flutter analyze`: không lỗi. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 337 pass, 1 skip (skip này có từ trước: đường `FLAVOR` dart-define).
- Golden Linux: implementer chạy toàn bộ test trong WSL (Flutter 3.50.1) trước bước review và pass. Các bản vá sau review không đổi bố cục của hai golden (golden không có inset), nên không chạy lại trên Linux.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney --only auth,firestore,storage "flutter test integration_test --flavor dev -d emulator-5554"`: pass (+1, 21 giây).
  - Lần chạy đầu treo: emulator báo "System UI isn't responding" và lệnh bị dừng sau 20 phút.
  - Dọn tiến trình Emulator còn sót rồi chạy lại thì pass.
- Mỗi dòng của ma trận I/O có test đã chạy và pass.
- `/security-review` chưa chạy, vì đó là bước gate trước PR của `run_epic.sh`.

**Rủi ro còn lại:**
- Emulator Android trên máy này chập chờn: một lần implementer phải khởi động lại, một lần System UI ANR. Gate của `run_epic.sh` có thể cần chạy lại.
- Ảnh `05-sidebar` (1280×800 trên bề mặt điện thoại hoặc trình duyệt 390) chưa ai xem; nếu GIF trên CI hiện sai thì bỏ ảnh này.
- Icon dùng Material Icons có sẵn thay cho Material Symbols (xem Design Notes).

**Về việc hai phiên chạy chồng nhau:** phiên này là phiên build lúc 18:52 do `run_epic.sh` khởi động, chưa từng bị ngắt.
- Lúc 19:09, commit `fee2ecb` (WIP) được tạo, rồi một lần chạy `run_epic.sh` mới khởi động phiên build thứ hai.
- Phiên thứ hai thấy phiên này đang sửa cây nên dừng với `blocked` mà không sửa mã. Nó ghi `status: blocked` và một khối Auto Run Result vào spec.
- Khối đó đã được thay bằng kết quả này, theo đề nghị của phiên `run_epic.sh` của Vuong.
- Mã trong commit `fee2ecb` là một phần của chính lần triển khai này, nên nằm trong diff đã review (baseline `c974e7b`).
