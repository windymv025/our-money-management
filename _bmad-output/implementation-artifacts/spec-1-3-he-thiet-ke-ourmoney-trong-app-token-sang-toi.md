---
title: 'Story 1.3 — Hệ thiết kế OurMoney trong app (token sáng/tối)'
type: 'feature'
created: '2026-11-28'
status: 'done'
baseline_revision: 'a3a25cfffd67023bef0b25dc06f2e5513a9ca224'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md'
warnings: ['multiple-goals', 'oversized']
deferred:
  - summary: >-
      AGENTS.md chưa ghi quy ước mới của hệ thiết kế: golden có chữ thật phải giữ một bộ cho mỗi hệ điều hành (Windows cho máy/gate, Linux cho CI) và cách cập nhật trên WSL; thành phần phải dùng FocusRing, PressScale, showAppModalBottomSheet thay cho showModalBottomSheet.
    evidence: |-
      Chữ Plus Jakarta Sans lệch khoảng 4% điểm ảnh giữa trình vẽ Windows và Linux (đo bằng Flutter 3.50.1 trong WSL), vượt ngưỡng 0,5% của flutter_test_config.dart. Golden theme đã tách goldens/{windows,linux}/; golden splash vẫn dùng chung và chỉ lệch 0,44% trên Linux, sát ngưỡng. Story sau thêm golden màn có chữ mà sinh trên Windows sẽ đỏ trên CI. showModalBottomSheet gốc, PressScale và FocusRing đều tuỳ chọn: phiên sau không biết thì sheet vẫn trượt khi giảm chuyển động. Sửa là sửa file hướng dẫn agent nên để Vuong quyết.
    location: >-
      AGENTS.md (Running and verifying, Conventions); test/presentation/splash/splash_screen_test.dart
    severity: medium
---

<intent-contract>

## Intent

**Problem:** App đang dùng theme Material mặc định và font test; chưa có token màu/chữ/khoảng cách/bo góc/bóng của DESIGN.md, chưa theo sáng/tối hệ thống, chưa có focus-ring, quy tắc vùng chạm hay chế độ giảm chuyển động (UX-DR1, 5, 6, 8, 9, 11–18, 29, 317, 322).

**Approach:** Một file token Dart duy nhất chép nguyên giá trị frontmatter DESIGN.md (41 màu sáng + 41 `-dark`, 13 typography, 13 spacing, 6 radius, 7 elevation + 7 `-dark`); `ThemeExtension` cho màu và bóng để thành phần chỉ gọi key gốc, theme tối lấy bản `-dark`. `ThemeData` sáng và tối dựng từ token, `ThemeMode.system`; font Plus Jakarta Sans đóng gói trong app. Thêm `FocusRing`, `PressScale`, chuyển màn và sheet mờ dần khi giảm chuyển động, test so token với DESIGN.md, test tương phản, test dấu tiếng Việt và golden sáng/tối ở 100% và 200%.

## Boundaries & Constraints

**Always:**
- Mọi mã màu (hex `0x…`/`#…`, `Color.fromARGB`/`fromRGBO`/`Color.from`, `Colors.<tên>` trừ `Colors.transparent`) chỉ nằm trong `lib/presentation/theme/design_tokens.dart`. Màu tối là giá trị `-dark` chép tay từ DESIGN.md, không tính bằng code (không `fromSeed`, `withValues`, lerp, darken). Riêng `scrim` 32% và các ô `ColorScheme` không có token là ngoại lệ được nêu ở Design Notes.
- Thành phần đọc màu và bóng qua key gốc (`context.appColors.primary`, `context.appElevation.level2`); chọn sáng/tối do `Theme` quyết định.
- Font Plus Jakarta Sans 400/600/700 đóng gói từ `assets/fonts/` kèm giấy phép OFL đăng ký vào `LicenseRegistry`; không tải font qua mạng (`google_fonts`), vì app phải chạy offline.
- `lineHeight` của token chuyển thành `TextStyle.height = lineHeight / fontSize`, `letterSpacing` em đổi ra px theo `fontSize`; token tiền tệ thêm `FontFeature.tabularFigures()`.
- Golden phải qua cả trên Windows (máy, gate) lẫn Linux (CI) với comparator trong `test/flutter_test_config.dart`.

**Never:**
- Không làm khung điều hướng, thanh trong mờ, `top-app-bar`/`bottom-nav` (Story 1.4) hay cài đặt chọn giao diện/cỡ chữ (Story 1.7). Story này dùng `ThemeMode.system` và cỡ chữ hệ thống.
- Không dựng các thành phần nghiệp vụ của DESIGN (`transaction-row`, `fab-record`…); chỉ cung cấp token, theme và ba công cụ nền: `FocusRing`, `PressScale`, `showAppModalBottomSheet`.
- Không thêm Material Symbols (icon thuộc story có icon đầu tiên), không đổi `web/manifest.json` hay màu Android (Story 1.9).
- Không sửa `.github/`, `tool/automation/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Hệ thống sáng | `platformBrightness = light`, chưa chọn giao diện | `Theme.brightness = light`; nền `Scaffold` = `surface` `#FAF8FF`; `appColors.primary` = `#0F766E` | N/A |
| Hệ thống tối | `platformBrightness = dark` | `Theme.brightness = dark`; nền = `surface-dark` `#061E1C`; `appColors.primary` = `primary-dark` `#4FD1C0` | N/A |
| Focus bằng bàn phím | Tab tới `FilledButton` (nền jade) hoặc `TextButton` | vẽ vòng trong 2px `surface` + vòng ngoài 2px `on-surface` bên ngoài nút, bo = bo nút + 4 | N/A |
| Chạm/nhấn chuột | nút có focus nhưng `FocusManager.highlightMode = touch` | không vẽ focus-ring | N/A |
| Giảm chuyển động bật | `MediaQuery.disableAnimations = true`; push route, mở sheet, nhấn `PressScale` | route và sheet chỉ mờ dần, không dịch chuyển; `PressScale` giữ scale 1.0 | N/A |
| Giảm chuyển động tắt | `disableAnimations = false` | chuyển màn theo mặc định nền tảng; sheet trượt lên; `PressScale` thu về 0.97 khi nhấn | N/A |
| Cỡ chữ 200% | `textScaler = 2.0`, rộng 360 | chiều cao dòng = token × 2; dấu tiếng Việt không bị cắt; không tràn | N/A |
| Desktop có con trỏ | `TargetPlatform.windows`/`macOS`/`linux` | nút vẫn ≥ 48×48 (≥ 24×24 theo WCAG 2.5.8) | N/A |

</intent-contract>

## Code Map

- `lib/app/app.dart` -- `OurMoneyApp` dựng `MaterialApp.router` chưa có `theme`; thêm `theme`, `darkTheme`, `themeMode: ThemeMode.system`. Import Material qua `package:material_ui/material_ui.dart` (Flutter 3.50 tách Material ra gói này), cú pháp constructor `const new(...)` của Dart 3.14.
- `lib/app/bootstrap.dart` -- `bootstrap()` chạy `WidgetsFlutterBinding.ensureInitialized()` trong zone; chỗ gọi đăng ký giấy phép font.
- `lib/presentation/splash/splash_screen.dart` -- dùng `Theme.of(context).textTheme.headlineMedium/bodyLarge` và `EdgeInsets.all(24)`, `SizedBox(height: 16)`; đổi sang token spacing (`space-lg`, `space-md`).
- `test/flutter_test_config.dart` -- `testExecutable` đặt `TolerantGoldenFileComparator` (lệch tối đa 0,5%); thêm nạp font Plus Jakarta Sans bằng `FontLoader` trước `testMain` để golden hiện chữ thật (review BH16 của 1.1 hẹn việc này cho 1.3).
- `test/presentation/splash/splash_screen_test.dart` + `goldens/splash_screen.png` -- golden sẽ đổi vì có font và màu thật; sinh lại bằng `--update-goldens`.
- `integration_test/app_test.dart` -- automation test mở splash trên Emulator và chụp `01-splash`; thêm kiểm theme theo độ sáng hệ thống.
- `tool/check_imports.dart` -- không đổi; `lib/presentation/theme/` chỉ import `material_ui`/Flutter, không SDK Firebase.
- `pubspec.yaml` -- khai `flutter.fonts` (family `PlusJakartaSans`, weight 400/600/700) và `assets/fonts/OFL.txt`; `yaml` (đã có transitive trong `pubspec.lock`) thành dev_dependency ghim đúng phiên bản đã khoá để test đọc frontmatter DESIGN.md.
- `.gitignore` -- có `flutter_*.png`; đừng đặt tên golden bắt đầu bằng `flutter_`.
- `_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md` -- nguồn token: frontmatter dòng 11–211 (`colors`, `typography`, `rounded`, `spacing`, `elevation`, `components.focus-ring`); bảng tương phản §Độ tương phản (sáng 30 dòng, tối 29 dòng, "trắng" = `surface-container-lowest`); chuỗi kiểm tra dấu: "Ở Ễ Ậ Ỗ Ữ Ỷ", "CHUYỂN KHOẢN NỘI BỘ", "Điều chỉnh số dư", "Quỹ riêng của Lan".
- Font nguồn (OFL 1.1): `https://raw.githubusercontent.com/tokotype/PlusJakartaSans/master/fonts/ttf/PlusJakartaSans-{Regular,SemiBold,Bold}.ttf`, giấy phép `https://raw.githubusercontent.com/google/fonts/main/ofl/plusjakartasans/OFL.txt`. Đã kiểm: đủ glyph tiếng Việt; upm 1000, ascent 1038, descent −222; mực chữ hoa có dấu chồng cao tới 1217 (Bold) trên đường cơ sở.
- `material_ui` 1.11.1 có `ButtonStyle.backgroundBuilder`, `FadeForwardsPageTransitionsBuilder`, `showModalBottomSheet(sheetAnimationStyle:)`; Flutter có `MediaQuery.disableAnimationsOf`, `AnimationStyle.noAnimation`.

## Tasks & Acceptance

**Execution:**
- `assets/fonts/PlusJakartaSans-Regular.ttf`, `-SemiBold.ttf`, `-Bold.ttf`, `assets/fonts/OFL.txt`, `pubspec.yaml` -- tải từ nguồn ở Code Map, khai font family và asset giấy phép, thêm dev_dependency `yaml`.
- `lib/presentation/theme/design_tokens.dart` -- file token duy nhất: `lightColorTokens`/`darkColorTokens` (`Map<String, Color>` khoá đúng tên DESIGN, bản tối có hậu tố `-dark`), 13 typography (`fontSize`, `fontWeight`, `lineHeight`, `letterSpacing` em), 13 spacing, 6 radius, elevation sáng/tối (`List<BoxShadow>` dịch từ chuỗi box-shadow CSS: x, y, blur, màu rgba; `none` = rỗng).
- `lib/presentation/theme/app_colors.dart`, `app_elevation.dart` -- `ThemeExtension` có getter theo từng key gốc (camelCase), `light`/`dark` dựng từ map token, `lerp` theo từng key.
- `lib/presentation/theme/app_typography.dart` -- `TextStyle` cho 13 token (family `PlusJakartaSans`) và ánh xạ sang `TextTheme` M3 theo Design Notes.
- `lib/presentation/theme/app_theme.dart` -- `buildAppTheme(Brightness)`: `ColorScheme` gán tay từ token, `textTheme`, `extensions`, `visualDensity: VisualDensity.standard`, `materialTapTargetSize: padded`, theme các nút (`minimumSize` 48×48, bo theo DESIGN `button-primary`/`button-text`, focus-ring qua `backgroundBuilder`), `pageTransitionsTheme` từ `motion.dart`; extension `BuildContext.appColors`/`appElevation`.
- `lib/presentation/theme/contrast.dart` -- hàm thuần `contrastRatio(Color, Color)` theo công thức độ chói tương đối WCAG 2.x.
- `lib/presentation/theme/focus_ring.dart` -- widget `FocusRing(borderRadius:, child:)`: vẽ hai vòng bên ngoài child khi child (hoặc con cháu) có focus và `FocusManager.highlightMode == traditional`; màu từ `appColors.surface`/`onSurface`.
- `lib/presentation/theme/motion.dart` -- `reduceMotionOf(context)`; `PageTransitionsBuilder` mờ dần khi giảm chuyển động, ngược lại dùng builder mặc định của nền tảng; `PressScale` (0.97 khi nhấn, 1.0 khi giảm chuyển động); `showAppModalBottomSheet` (giảm chuyển động: sheet đứng yên ở vị trí cuối và mờ dần 0→1 trong 200 ms).
- `lib/app/app.dart`, `lib/app/licenses.dart`, `lib/app/bootstrap.dart`, `lib/presentation/splash/splash_screen.dart` -- gắn theme sáng/tối + `ThemeMode.system`; `registerFontLicenses()` gọi trong `bootstrap`; splash dùng token spacing.
- `test/flutter_test_config.dart`, `test/support/` -- nạp font thật cho mọi test; helper dựng app/harness với theme, `platformBrightness`, `textScaler`.
- `test/presentation/theme/` -- test token so DESIGN.md, tập key, quét hex, resolve sáng/tối, tương phản, dấu tiếng Việt, focus-ring, vùng chạm, giảm chuyển động, golden (xem AC); `test/app/` test giấy phép font.
- `integration_test/app_test.dart` -- sau khi mở splash: `Theme.of(context).brightness` = `MediaQuery.platformBrightnessOf`, nền splash = `appColors.surface` của độ sáng đó, chữ splash dùng family `PlusJakartaSans`.
- `test/presentation/splash/goldens/splash_screen.png` -- sinh lại.

**Acceptance Criteria:**
- Given frontmatter DESIGN.md, when test đọc nó bằng `package:yaml`, then mọi key `colors`, `typography`, `spacing`, `rounded`, `elevation` có trong token Dart với đúng giá trị (màu ARGB, cỡ/độ đậm/`height`/`letterSpacing` px, px của spacing/radius, offset/blur/màu từng bóng), và số lượng đúng 41+41 / 13 / 13 / 6 / 7+7.
- Given `lightColorTokens` và `darkColorTokens` (cũng như elevation), when bỏ hậu tố `-dark`, then hai tập key bằng nhau; và `AppColors.dark.<key>` bằng `darkColorTokens['<key>-dark']` cho mọi key.
- Given mọi file `.dart` dưới `lib/` (trừ file sinh và `design_tokens.dart`), when test quét mã màu theo quy tắc Always, then không có kết quả; test có trường hợp mẫu chứng minh regex bắt được `Color(0xFF…)`, `'#0F766E'`, `Colors.red`.
- Given app (`OurMoneyApp`) với `platformBrightness` sáng rồi tối, when mở, then đúng như hai dòng đầu của ma trận I/O.
- Given mỗi dòng của hai bảng §Độ tương phản, when tính `contrastRatio` trên token đã resolve của chế độ đó, then tỉ lệ khớp bảng (±0,01) và đạt ngưỡng ghi trong bảng; các dòng FAIL có chủ đích (4 dòng sáng: income/trắng, income/surface-container-high, expense/surface-container-high, pending/pending-container) được kiểm là dưới ngưỡng và nằm trong danh sách giới hạn đã chấp nhận.
- Given 13 token typography và bốn chuỗi kiểm tra, when hiển thị ở `textScaler` 1.0 và 2.0, rộng 360, then mỗi dòng cao đúng `lineHeight × scale`, không tràn, và mực chữ (pixel khác nền) khi đặt trong thẻ bo góc có `clipBehavior: Clip.antiAlias` và đệm `space-md` trùng với mực của cùng chữ hiển thị không bị cắt (±1px), tức dấu không bị cắt.
- Given `FilledButton` trên nền jade và `TextButton` trên `surface`, ở sáng và tối, when nhận focus bằng phím Tab, then focus-ring hiện như ma trận I/O; when chạm thì không hiện.
- Given nút của theme trên Android và trên desktop, when đo, then đạt `androidTapTargetGuideline` (48×48) và ≥ 24×24 trên desktop.
- Given `disableAnimations` bật/tắt, when push route, mở `showAppModalBottomSheet`, nhấn `PressScale`, then đúng hai dòng giảm chuyển động của ma trận I/O (đo vị trí và độ mờ ở khung giữa chừng).
- Given bản mẫu theme (bảng màu chính, 13 token chữ với chuỗi tiếng Việt, nút thường và nút đang focus), when chụp golden ở sáng-100%, sáng-200%, tối-100%, tối-200% (rộng 360), then khớp bốn file golden.
- Given app chạy trên Emulator Android, when chạy automation test, then splash mở với theme theo độ sáng hệ thống và font Plus Jakarta Sans.

## Spec Change Log

## Review Triage Log

### 2026-11-28 — Review pass
- verdicts: 42 findings — high 0, medium 5, low 33, false 4, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) `ColorScheme` để `secondaryContainer`/`onSecondaryContainer`/`tertiary` rơi về `secondary` (amber) — đúng là mặc định của framework, nhưng chưa widget nào dùng các ô này; widget M3 đọc chúng (NavigationBar, SegmentedButton, nút tonal, FilterChip) vốn không khớp thành phần DESIGN nên story dùng chúng phải theme theo DESIGN (vd. chỉ báo bottom-nav = `primary`); chọn token cho các ô này cần quyết định thiết kế, không phải sửa trực tiếp.
  - `[low]` `[reject]` (blind) chưa thành phần nào dùng token elevation (bóng `button-primary`, sheet, dialog) — token có sẵn trong `AppElevation`; bóng nhiều lớp không đặt được qua `ButtonStyle`/`DialogThemeData` mà cần dựng thành phần, việc của story làm các thành phần đó.
  - `[low]` `[reject]` (blind) `dialogTheme` chỉ đặt màu scrim, chưa có nền/bo/đệm/kiểu chữ của `confirm-dialog` — thành phần hộp thoại dựng ở story có hộp thoại đầu tiên; spec chỉ giao token, theme nền và ba công cụ.
  - `[low]` `[reject]` (blind) giá trị lấy từ thành phần DESIGN (`scrimOpacity`, `Size(32, 4)`, padding nút) không có test so với DESIGN.md — ít khi DESIGN đổi các số này; thêm test là thêm mã, không phải sửa trực tiếp.
  - `[low]` `[reject]` (blind) `FocusRing` vẽ trên `Overlay` nên thoát mọi clip (viewport cuộn, dưới app bar) — có thật: nút có focus bị cuộn khuất một phần sẽ có vòng đè lên app bar; ít gặp vì duyệt bằng phím tự cuộn phần tử vào tầm nhìn; vẽ tại chỗ không được vì `backgroundBuilder` bật `Clip.antiAlias` cho nút (`button_style_button.dart:496`); phần "vòng không theo khi chỉ cuộn" là sai: `_RenderLayoutBuilder` được đánh dấu layout lại mỗi khung hình (`overlay.dart:2933`, `_frameCallback`).
  - `[low]` `[reject]` (blind) mỗi nút giữ một `OverlayPortal` luôn mở — chưa có bằng chứng tốn hiệu năng; con overlay khi ẩn là `SizedBox.shrink`; bật/tắt portal trong build là phức tạp hơn có chủ đích.
  - `[low]` `[reject]` (blind) khi giảm chuyển động, route chỉ mờ ~15 ms còn sheet mờ 200 ms — cờ hệ thống làm Flutter chạy animation nhanh gấp 20, route vẫn chỉ mờ, không trượt; spec yêu cầu sheet 200 ms; cho route thời lượng cố định cần lớp route riêng.
  - `[medium]` `[patch]` (blind) `PressScale` giữ 0.97 suốt lúc cuộn/kéo bắt đầu trên nó, hai ngón thì ngón đầu nhấc làm hết nhấn — sẽ gặp hằng ngày khi dùng cho hàng trong danh sách; vá: theo dõi tập con trỏ, bỏ con trỏ khi di quá `kTouchSlop`, thêm test.
  - `[low]` `[reject]` (blind) `leadingDistribution` mặc định (proportional) khác CSS (even) — lựa chọn có chủ đích: với font này proportional để nhiều chỗ hơn phía trên chữ hoa có dấu chồng (vd. `label-sm` 1.198 em so với 1.135 em), đúng mục đích nâng `lineHeight` của DESIGN.
  - `[low]` `[reject]` (blind) test dấu chỉ kiểm thẻ có đệm 16px, chưa kiểm pill 2px hay hàng cố định chiều cao — các thành phần đó chưa có; story dựng pill/tag kiểm ở đó.
  - `[low]` `[defer]` (blind) golden splash vẫn dùng chung Windows/Linux trong khi golden theme tách theo hệ điều hành — implementer đã đo trên Linux (WSL, Flutter 3.50.1): lệch 0,44% < 0,5%, nên CI hiện không đỏ; gốc là quy ước golden theo hệ điều hành chưa ghi vào AGENTS.md, đưa vào `deferred`.
  - `[medium]` `[patch]` (blind) test font bỏ qua khai báo `fonts:` trong `pubspec.yaml` — cùng gốc với dòng verification-gap bên dưới; vá: test đọc `pubspec.yaml`.
  - `[low]` `[patch]` (blind) quét mã màu bỏ sót `CupertinoColors.x` và `Color(4278190080)` thập phân — vá: thêm hai mẫu regex và ca mẫu; phần "bắt `withValues`/`lerp`" bị bác vì `lerp` là hợp đồng của `ThemeExtension` (nội suy giữa hai bộ token) và scrim 32% là quy định của DESIGN.
  - `[low]` `[reject]` (blind) `showAppModalBottomSheet` thiếu nhiều tham số của `showModalBottomSheet`, kéo khi giảm chuyển động chưa có test — chưa có nơi gọi; thêm tham số là thêm bề mặt công khai.
  - `[low]` `[patch]` (blind) chưa ghi nguồn và commit của file font — vá: ghi repo và commit (`tokotype/PlusJakartaSans` 6d4ffaf7…, `google/fonts` 09220423…) trong chú thích `pubspec.yaml`; đã đối chiếu SHA-256 bản trong repo khớp bản tải từ nguồn.
  - `[low]` `[patch]` (blind) `app.dart` dựa vào `themeMode` mặc định thay vì ghi rõ `ThemeMode.system` như Code Map — vá: đặt `themeMode: ThemeMode.system`.
  - `[false]` `[reject]` (blind) `fromTokens` với hậu tố rỗng không assert gì — chỉ được gọi với hằng token, và `design_tokens_test` kiểm `AppColors.light.keys` đúng bằng key sáng, nên key `-dark` lọt vào bản sáng sẽ làm test fail.
  - `[low]` `[reject]` (blind) thiếu biến thể `destructiveForeground` của `button-text` — thêm biến thể là thêm bề mặt công khai; dựng khi có hành động phá huỷ đầu tiên.
  - `[low]` `[reject]` (blind) `WidgetStatesController` trong mẫu golden không được dispose — chỉ trong test, dự án chưa bật leak tracking; sửa cần đổi widget sang stateful.
  - `[low]` `[reject]` (edge) vòng trên `Overlay` thoát clip viewport và không mờ theo route — cùng gốc với dòng `FocusRing` ở trên.
  - `[low]` `[reject]` (edge) ô `ColorScheme` chưa gán thành amber — cùng gốc với dòng `ColorScheme` ở trên.
  - `[medium]` `[patch]` (edge) `PressScale` khi cuộn/hai ngón — cùng gốc với dòng `PressScale` ở trên.
  - `[low]` `[reject]` (edge) giảm chuyển động bật mà người dùng kéo sheet thì sheet đi theo ngón tay và trượt xuống khi thả — chuyển động do người dùng tự kéo; chặn kéo (`enableDrag: false`) làm mất cách đóng sheet; chỉ gặp khi chủ động kéo.
  - `[low]` `[defer]` (edge) golden splash dùng chung hai hệ điều hành — cùng gốc với dòng golden splash ở trên.
  - `[low]` `[patch]` (edge) quét mã màu bỏ sót `CupertinoColors`/`Color(<thập phân>)` — cùng gốc với dòng quét mã màu ở trên; phần "báo nhầm mặt nạ `0xFFFFFFFF`/chú thích `#123456`" bị bác: hiện không có ca nào trong `lib/`, và nếu có thì test fail rõ ràng.
  - `[low]` `[reject]` (edge) frontmatter DESIGN.md thiếu `---` đóng thì ném `RangeError` thay vì lỗi định dạng — helper test, vẫn fail rõ ràng; rất khó gặp.
  - `[low]` `[reject]` (edge) mất tiêu đề bảng tương phản thì đọc sai bảng — test đếm 30/29 dòng sẽ fail rõ ràng.
  - `[low]` `[reject]` (edge) trên web/desktop nhấn chuột không chuyển `highlightMode` sang touch nên vòng vẫn còn — đúng là `FocusManager` coi chuột là `traditional`; vòng theo cùng quy tắc với highlight focus của chính Material; dòng ma trận định nghĩa trạng thái là `highlightMode = touch` và có test; tự theo dõi loại con trỏ là thêm cơ chế.
  - `[low]` `[reject]` (edge) sheet trượt khi kéo lúc giảm chuyển động — cùng gốc với dòng kéo sheet ở trên.
  - `[medium]` `[patch]` (verification-gap) `pubspec.yaml` đổi tên family hoặc sai weight thì không test nào fail và app hiện font hệ thống — vá: test đọc `pubspec.yaml` bằng `package:yaml`, kiểm family = `appFontFamily`, ba cặp asset/weight 400/600/700 và `OFL.txt` trong `assets`.
  - `[low]` `[patch]` (verification-gap) còn thư mục `test/presentation/splash/failures/` (ảnh golden lỗi cũ) — vá: xoá.
  - `[low]` `[reject]` (intent) ô `ColorScheme` mặc định rơi về amber — cùng gốc với dòng `ColorScheme` ở trên.
  - `[false]` `[reject]` (intent) `AppColors.lerp`/`AppElevation.lerp` "tính màu bằng code" — giá trị tối lấy từ token `-dark`; `lerp` chỉ nội suy giữa hai bộ token khi đổi độ sáng (hợp đồng `ThemeExtension`), điểm cuối đúng bằng token (test `lerp` t=1).
  - `[low]` `[reject]` (intent) quét mã màu chỉ trong `lib/`, chưa quét `web/`, `android/`, test — file nền tảng không tham chiếu được file token Dart; `web/manifest.json` đã dùng `#FAF8FF`/`#0F766E` khớp token; test cần hex để đối chiếu DESIGN.
  - `[low]` `[reject]` (intent) dấu chỉ kiểm ở mức token và hai cỡ chữ — 100% và 200% là hai đầu của dải hỗ trợ và đúng chuỗi kiểm tra DESIGN yêu cầu; màn thật chỉ có splash.
  - `[false]` `[reject]` (intent) tương phản kiểm bằng số học trên token, không trên cặp đã vẽ — các "cặp màu bắt buộc" của DESIGN chính là cặp token; tính trên token đã resolve là đúng bề mặt.
  - `[medium]` `[patch]` (intent) focus-ring chỉ gắn vào FilledButton và TextButton, OutlinedButton/ElevatedButton/IconButton không có — vá: thêm theme ba nút đó với `minimumSize` 48×48 và `focusRingLayer`, mở rộng test focus và vùng chạm; phần chip, ô nhập, checkbox, hàng bị bác: chưa phần tử nào như vậy trong app, các thành phần đó dựng sau và dùng `FocusRing`.
  - `[medium]` `[patch]` (intent) vùng chạm chỉ đo hai nút — cùng gốc với dòng focus-ring ở trên (test vùng chạm phủ thêm ba nút mới); phần "web điện thoại" bị bác vì theme đặt `padded` và `VisualDensity.standard` cho mọi nền tảng, có test.
  - `[low]` `[defer]` (intent) `showModalBottomSheet` gốc, dialog, drawer vẫn trượt/thu phóng; `PressScale` là tuỳ chọn — chưa có nơi gọi; dialog M3 vốn chỉ mờ; cần ghi quy ước dùng `showAppModalBottomSheet`/`PressScale`/`FocusRing` vào AGENTS.md, đưa vào `deferred`.
  - `[low]` `[reject]` (intent) golden theme bỏ qua trên macOS — nhóm dùng Windows và Linux CI; không có máy macOS trong quy trình.
  - `[low]` `[reject]` (intent) automation test chỉ kiểm splash — focus, vùng chạm, giảm chuyển động đã có widget test; theme thể hiện trên splash, màn duy nhất hiện có.
  - `[false]` `[reject]` (intent) test chuyển màn dùng `Navigator.push` thay vì GoRouter — trang mặc định của GoRouter là `MaterialPage`, dùng cùng `pageTransitionsTheme`.

### 2026-11-28 — Review pass (follow-up)
- verdicts: 35 findings — high 0, medium 3, low 28, false 4, maybe-false 0
- findings:
  - `[medium]` `[patch]` (blind) cùng một token nhưng chữ đi qua theme và chữ đặt style trực tiếp có leading khác nhau — kiểm thấy: `ThemeData.localize` gộp hình học chữ M3 (`leadingDistribution: even`, `typography_defaults_m3.g.dart:20`) vào `textTheme`, và `Text` gộp style với `DefaultTextStyle` nên chữ thường vốn vẽ `even`; riêng nhãn nút (Material đặt `textStyle` trực tiếp, không gộp) vẽ `proportional`, nên nhãn nút và chữ bên cạnh lệch vị trí trong cùng hộp dòng. Dòng "proportional có chủ đích" của lượt đầu dựa trên giả định sai. Vá: `textStyleFromToken` đặt `leadingDistribution: even` (giống CSS `line-height` của mockup DESIGN và hành vi mà test dấu đã kiểm), thêm test leading của `textTheme` và của nhãn năm loại nút; golden Windows và Linux vẫn qua (nhãn nút đổi dưới ngưỡng 0,5%).
  - `[low]` `[reject]` (blind) `letterSpacing` em đổi ra px nên không tăng theo `textScaler` ở 200% — Flutter chỉ nhân `fontSize`; spec yêu cầu đổi em ra px theo `fontSize`; tracking 0,03 em lệch không đáng kể; sửa phải dựng style theo `textScaler`, không phải sửa trực tiếp.
  - `[low]` `[patch]` (blind) theme đặt màu và cỡ tay nắm sheet nhưng không bật `showDragHandle`, nên sheet không có tay nắm 32×4 mà DESIGN `bottom-sheet` yêu cầu — vá: `showDragHandle: true` trong `bottomSheetTheme`, thêm kiểm trong test ColorScheme.
  - `[low]` `[reject]` (blind) `button-primary` bị tắt vẫn phải nhận focus (DESIGN) nhưng nút Flutter tắt không nhận focus — app chưa có nút tắt nào; cần thành phần riêng, việc của story có form đầu tiên.
  - `[low]` `[patch]` (blind) quét mã màu bỏ sót `ColorScheme.fromSeed`/`fromSwatch`, `HSLColor`/`HSVColor` dù spec cấm `fromSeed` — vá: thêm hai mẫu regex (cả `fromImageProvider`) và ca mẫu.
  - `[low]` `[reject]` (blind) predictive back trên Android vẫn chuyển động khi giảm chuyển động — kiểm `predictive_back_page_transitions_builder.dart`: với animation đã xong mà wrapper truyền vào, scale giữ 1 và dịch ngang 0; chỉ còn dịch dọc theo ngón tay (tối đa ~1/20 chiều cao, chỉ khi vuốt back trên Android 16, targetSdk 36); là chuyển động do người dùng tự kéo, giống dòng kéo sheet đã bác; chặn cần nhánh riêng.
  - `[low]` `[reject]` (blind) `PressScale` thu nhỏ cả khi nhấn chuột phải/giữa, và không giảm bóng — có thật trên web/desktop nhưng ít gặp, chưa có nơi gọi; lọc nút là thêm điều kiện; giảm bóng thuộc thành phần có bóng.
  - `[medium]` `[patch]` (blind) test theme nút chỉ kiểm FilledButton/TextButton, chưa kiểm Outlined/Elevated/Icon, `side`, `label-lg`, padding `button-text`, scrim hộp thoại — cùng gốc với hai dòng verification-gap bên dưới; vá: test kiểm `shape`, `color`, `side`, `label-lg` (cỡ, độ đậm, leading) của năm nút ở sáng và tối, bán kính focus-ring khớp `shape` từng nút, padding `space-sm-md` của `button-text`, `dialogTheme.barrierColor`.
  - `[false]` `[reject]` (blind) kiểm WCAG ≥ 24 trên desktop không chứng minh gì và bỏ qua chiều cao — chiều rộng và chiều cao đều được kiểm ≥ 48 (`app_theme_test.dart` dòng 200–201), 48 bao hàm 24; dòng thừa đã xoá khi sửa test bên cạnh.
  - `[low]` `[reject]` (blind) kiểm font chỉ so tên family, font rơi về Roboto vẫn qua — `font_assets_test` đã kiểm khai báo family/weight/asset trong `pubspec.yaml` và file tồn tại; lỗi còn lại cần lỗi của công cụ Flutter; đo bề rộng chữ là thêm cơ chế.
  - `[low]` `[patch]` (blind) `AppElevation.copyWith` giữ list người gọi truyền vào (có thể bị sửa sau) trong khi `fromTokens` và `lerp` sao chép thành list không đổi — vá: `copyWith` bọc từng list bằng `List.unmodifiable`.
  - `[low]` `[reject]` (blind) `context.appColors` lặng lẽ dùng token tĩnh khi theme thiếu extension — chỉ xảy ra khi tự dựng `ThemeData()` mới bên trong app; thêm assert là thêm điều kiện, ít gặp.
  - `[low]` `[patch]` (blind) `themedApp` ghi cứng locale thay vì `AppLocalizations.supportedLocales` — vá: dùng `AppLocalizations.supportedLocales`.
  - `[low]` `[reject]` (edge) vòng trên `Overlay` thoát clip viewport, đè app bar — carried: cùng dòng `FocusRing` của lượt đầu; mã không đổi.
  - `[low]` `[reject]` (edge) nút trong thanh công cụ chọn chữ (dưới `CompositedTransformFollower`) làm assert khi có focus bàn phím — assert chỉ chạy khi vòng hiện (focus + `highlightMode` traditional, `focus_ring.dart` build); chạm trên Android không bao giờ hiện vòng; đã ghi trong doc comment và rủi ro còn lại; tự phát hiện follower để vẽ tại chỗ là thêm cơ chế.
  - `[low]` `[reject]` (edge) giảm chuyển động mà kéo sheet thì sheet trượt khi thả — carried: cùng dòng kéo sheet của lượt đầu.
  - `[low]` `[reject]` (edge) ô `secondaryContainer`/`tertiary` rơi về amber — carried: cùng dòng `ColorScheme` của lượt đầu.
  - `[low]` `[reject]` (edge) FAB, SegmentedButton, MenuItemButton, Chip, ListTile, InkWell chưa có focus-ring — carried: cùng lý do với phần chip/hàng bị bác ở lượt đầu; app chưa có phần tử nào như vậy, thành phần dựng sau dùng `FocusRing`.
  - `[low]` `[patch]` (edge) test ánh xạ `TextTheme` dùng map khoá bằng `TextStyle`: các ô dùng chung token có style bằng nhau nên gộp khoá, một ánh xạ sai có thể bị ghi đè mà test vẫn qua — vá: đổi sang list bản ghi `(tên ô, style, token)`, thêm `reason` theo tên ô.
  - `[low]` `[patch]` (edge) quét mã màu bỏ sót `HSLColor`/`HSVColor`, `#RGB`, hằng số nguyên thập phân — cùng gốc với dòng `fromSeed` ở trên (đã vá phần HSL/HSV); phần `#RGB` bị bác vì regex sẽ bắt nhầm symbol Dart như `#fade`, và Dart không có API đọc chuỗi hex; phần hằng số nguyên đặt tên bị bác vì gượng ép.
  - `[low]` `[defer]` (edge) golden splash dùng chung hai hệ điều hành — carried: đã có trong `deferred`.
  - `[false]` `[reject]` (edge) `AppColors.lerp` ném lỗi khi hai bộ key khác nhau — `fromTokens` chỉ được gọi với hằng token đầy đủ, `design_tokens_test` kiểm tập key; chưa có đường nào tới trạng thái đó.
  - `[low]` `[reject]` (edge) `PressScale` thu nhỏ khi nhấn chuột phải — cùng gốc với dòng `PressScale` ở trên.
  - `[low]` `[reject]` (edge) `design_md.dart` ném `RangeError` khi DESIGN.md sai định dạng — carried: cùng dòng của lượt đầu.
  - `[low]` `[reject]` (edge) test dấu chỉ đếm pixel có kênh < 200 trong khi spec nói "pixel khác nền" — nét dấu có lõi đậm dưới ngưỡng nên dấu bị cắt vẫn làm biên mực lệch quá ±1px; viền khử răng cưa bị bỏ chỉ ≤ 1px, nằm trong dung sai; chỗ lệch là câu chữ của spec.
  - `[medium]` `[patch]` (verification-gap) shape, màu của OutlinedButton/ElevatedButton/IconButton và việc bán kính focus-ring khớp shape chưa được test — cùng gốc với dòng test theme nút ở trên; đã vá như trên.
  - `[low]` `[patch]` (verification-gap) `dialogTheme.barrierColor` chưa được test — cùng gốc với dòng test theme nút ở trên; đã thêm kiểm cho sáng và tối.
  - `[low]` `[reject]` (intent) nhấn chuột không làm ẩn vòng — carried: cùng dòng của lượt đầu.
  - `[low]` `[reject]` (intent) focus-ring trong bố cục thật (thoát clip, assert dưới follower) — cùng gốc với hai dòng `FocusRing` của edge ở trên.
  - `[low]` `[defer]` (intent) route mờ ~15 ms, sheet 200 ms; `showModalBottomSheet` gốc, dialog không được phủ — carried: phần thời lượng route là dòng đã bác ở lượt đầu, phần quy ước dùng `showAppModalBottomSheet` đã có trong `deferred`.
  - `[low]` `[reject]` (intent) dấu 200% chỉ kiểm trong thẻ đệm 16px, chưa có pill hay co giãn phi tuyến — carried: cùng dòng của lượt đầu.
  - `[false]` `[reject]` (intent) golden tách theo hệ điều hành thay vì một bộ chung — intent yêu cầu golden qua trên cả Windows lẫn Linux với comparator chung; mỗi hệ so với bộ của mình qua đúng comparator đó và đều qua (lượt này chạy lại cả hai); phần golden splash dùng chung đã nằm trong `deferred`.
  - `[low]` `[reject]` (intent) kiểm font lúc chạy chỉ so tên family — cùng gốc với dòng font ở blind.
  - `[low]` `[reject]` (intent) sửa DESIGN.md không kích hoạt CI chạy test token — lọc đường dẫn là chính sách AGENTS.md, sửa phải đụng `.github/` mà intent cấm.
  - `[false]` `[reject]` (intent) desktop chỉ đặt `TargetPlatform`, không giả lập chuột — kích thước nút do theme quyết (`VisualDensity.standard`, `padded` cho mọi nền tảng, có test), không phụ thuộc loại con trỏ.

## Design Notes

- **Ánh xạ `ColorScheme`:** ô trùng tên token gán thẳng (`primary`, `onPrimary`, `primaryContainer`, `onPrimaryContainer`, `primaryFixed`, `onPrimaryFixedVariant`, `secondary`, `error*`, `surface`, `onSurface`, `onSurfaceVariant`, `surfaceContainer*`, `outline`, `outlineVariant`, `inverseSurface`, `onInverseSurface`←`inverse-on-surface`, `scrim`, `shadow`←`scrim`). `onSecondary`←`on-primary` (DESIGN không có token; `secondary` chỉ dùng cho Pending nên không có chữ trên nền amber). `surfaceTint: Colors.transparent` để M3 không phủ tint lên bề mặt nổi (DESIGN phân tầng bằng tông và bóng). Ô còn lại để mặc định của framework; không thành phần OurMoney nào dùng chúng.
- **Ánh xạ `TextTheme`:** `displayLarge`←`display-lg`, `displayMedium`←`display-lg-mobile`, `headlineLarge/Medium/Small`←`headline-lg/md/sm`, `titleLarge`←`headline-sm` (tiêu đề thanh trên theo DESIGN), `titleMedium`←`label-lg`, `titleSmall`←`label-md`, `body*`←`body-*`, `label*`←`label-*`. `currency-display`/`currency-body` chỉ có trong `AppTypography`. Splash giữ `headlineMedium`/`bodyLarge`.
- **Dòng chữ và dấu:** font có hộp 1.26 em nhưng mực chữ hoa có dấu chồng cao tới 1.217 em; nhiều token (vd. `display-lg` 34/42) có hộp dòng thấp hơn mực, nên dấu có thể vượt hộp dòng vài px. Flutter không tự cắt phần vượt; chỉ khung cố định chiều cao hoặc clip sát chữ mới cắt. Vì vậy giữ đúng `lineHeight` token (AC), không đặt `maxLines`/`overflow: clip` trong theme, và test chứng minh mực không bị cắt trong thẻ có đệm chuẩn.
- **Bóng CSS → `BoxShadow`:** `blur` CSS gán thẳng `blurRadius`, spread 0, màu rgba thành `Color.fromRGBO` (nằm trong file token).
- **Focus-ring cho nút M3:** `ButtonStyle.backgroundBuilder` bọc nội dung bằng `FocusRing` khi `WidgetState.focused`; ring vẽ ngoài khung nút (không clip), bán kính ngoài = bo nút + 4.
- **Golden:** sinh trên Windows. Nếu có Docker/WSL, chạy lại test golden trên Linux (Flutter 3.50.1) để đo lệch; nếu lệch > 0,5%, nâng ngưỡng chung trong `flutter_test_config.dart` lên mức đo được làm tròn lên, tối đa 2%, và ghi lý do; nếu không đo được, ghi vào rủi ro còn lại.

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` -- expected: thành công
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (cộng file mới) -- expected: exit 0
- `flutter analyze` -- expected: không lỗi, không cảnh báo
- `dart run tool/check_imports.dart` -- expected: `check_imports: OK`
- `flutter test` -- expected: tất cả pass, gồm golden
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney --only auth,firestore,storage "flutter test integration_test --flavor dev"` trên emulator Android -- expected: pass (cần `JAVA_TOOL_OPTIONS` như 1.2b trên máy này)

**Manual checks (if no CLI):**
- Mở bốn golden theme mới và golden splash: chữ là Plus Jakarta Sans có dấu đầy đủ, nền tối là `#061E1C`, focus-ring hai vòng nhìn rõ trên nút jade.

## Auto Run Result

**Tóm tắt:** App có hệ thiết kế OurMoney theo DESIGN.md. `lib/presentation/theme/design_tokens.dart` là file duy nhất dưới `lib/` chứa giá trị màu: 41 màu sáng + 41 `-dark`, 13 typography, 13 spacing, 6 radius, 7 + 7 elevation, chép nguyên từ frontmatter. `AppColors`/`AppElevation` (ThemeExtension) cho thành phần đọc token theo key gốc, theme tối tự lấy bản `-dark`. Theme sáng/tối dựng từ token, `ThemeMode.system`, font Plus Jakarta Sans 400/600/700 đóng gói kèm giấy phép OFL. Có `FocusRing` hai vòng (gắn sẵn vào FilledButton, TextButton, OutlinedButton, ElevatedButton, IconButton; chỉ hiện khi focus bằng bàn phím), nút tối thiểu 48×48 trên mọi nền tảng, chuyển màn và `showAppModalBottomSheet` chỉ mờ dần khi giảm chuyển động, `PressScale` (0.97, tắt khi giảm chuyển động).

**File thay đổi:**
- `assets/fonts/` (3 TTF + `OFL.txt`), `pubspec.yaml` (font, asset giấy phép, ghi nguồn/commit font, dev_dependency `yaml` 3.1.4), `pubspec.lock`.
- `lib/presentation/theme/design_tokens.dart`: toàn bộ token.
- `lib/presentation/theme/app_colors.dart`, `app_elevation.dart`: ThemeExtension theo key gốc.
- `lib/presentation/theme/app_typography.dart`: 13 TextStyle (tiền tệ dùng chữ số bằng chiều rộng) và ánh xạ TextTheme.
- `lib/presentation/theme/app_theme.dart`: `buildAppTheme`, ánh xạ ColorScheme, theme 5 loại nút, sheet, scrim, `context.appColors`/`appElevation`.
- `lib/presentation/theme/contrast.dart`: tỉ lệ tương phản WCAG 2.x.
- `lib/presentation/theme/focus_ring.dart`: `FocusRing` vẽ trên `Overlay` (nút có `backgroundBuilder` bị clip `antiAlias`).
- `lib/presentation/theme/motion.dart`: `reduceMotionOf`, builder chuyển màn, `PressScale`, `showAppModalBottomSheet`.
- `lib/app/app.dart` (theme sáng/tối, `ThemeMode.system`), `lib/app/licenses.dart` + `lib/app/bootstrap.dart` (đăng ký giấy phép font), `lib/presentation/splash/splash_screen.dart` (token spacing).
- `test/flutter_test_config.dart` (nạp font thật), `test/support/{design_md,theme_harness}.dart`, `test/presentation/theme/*_test.dart` (token so DESIGN.md, quét mã màu, tương phản 59 dòng, dấu tiếng Việt, focus-ring, vùng chạm, giảm chuyển động, khai báo font trong pubspec, golden), `test/app/licenses_test.dart`, `test/app/bootstrap_test.dart`.
- Golden: `test/presentation/theme/goldens/{windows,linux}/theme_{light,dark}_{100,200}.png`, `test/presentation/splash/goldens/splash_screen.png` (sinh lại).
- `integration_test/app_test.dart`: theme theo độ sáng hệ thống, nền `surface`, font Plus Jakarta Sans.

**Lệch so với spec:** golden theme lệch khoảng 4% giữa Windows và Linux, vượt mức trần 2% ở Design Notes, nên giữ một bộ golden cho mỗi hệ điều hành (`goldens/windows/`, `goldens/linux/`), bỏ qua trên hệ khác. Bộ Linux sinh bằng Flutter 3.50.1 trong WSL Ubuntu. Golden splash vẫn dùng chung, lệch 0,44% trên Linux.

**Kết quả review:** 42 phát hiện: 0 high, 5 medium, 33 low, 4 false.
- Đã vá 7 nhóm. Medium (3 nhóm): `PressScale` giữ trạng thái nhấn khi cuộn và khi dùng hai ngón; không test nào kiểm khai báo font trong `pubspec.yaml`; focus-ring và vùng chạm mới chỉ có ở hai loại nút. Low (4 nhóm): quét mã màu bỏ sót `CupertinoColors` và `Color(<thập phân>)`; chưa ghi nguồn font; `themeMode` chưa ghi rõ; còn thư mục `failures/` của golden.
- Hoãn 1 nhóm (xem `deferred`): AGENTS.md chưa ghi quy ước golden theo hệ điều hành và quy ước dùng `FocusRing`/`PressScale`/`showAppModalBottomSheet`. Cần sửa file hướng dẫn agent.
- Bác, lý do từng dòng ở Review Triage Log:
  - Các ô `ColorScheme` chưa gán sẽ rơi về amber: chọn token cần quyết định thiết kế, và chưa widget nào dùng các ô này.
  - Bóng, hộp thoại, biến thể nút phá huỷ, tham số của sheet: thuộc story dựng các thành phần đó.
  - Vòng focus trên `Overlay` thoát clip của viewport: ít gặp, vẽ tại chỗ thì bị clip.
  - Mỗi nút giữ một `OverlayPortal`: chưa có bằng chứng tốn hiệu năng.
  - Route mờ ~15 ms khi giảm chuyển động: Flutter tự tăng tốc animation gấp 20.
  - `leadingDistribution`: proportional chừa nhiều chỗ hơn cho dấu chồng.
  - Test dấu chỉ dùng thẻ đệm 16px: pill và hàng cố định chiều cao chưa có.
  - Kéo sheet khi giảm chuyển động: chuyển động do người dùng tự kéo.
  - Chuột không làm ẩn vòng: theo quy tắc highlight của Flutter.
  - Helper test không báo lỗi định dạng rõ ràng, quét mã màu chỉ trong `lib/`, chỉ kiểm hai cỡ chữ, bỏ qua macOS, automation test chỉ có splash.
- False (4): `fromTokens` không assert; `lerp` "tính màu"; tương phản tính trên token; GoRouter khác `Navigator.push`.

**Đề xuất review tiếp theo: `true`.** Lượt đầu vá 3 nhóm medium. Rủi ro chưa được review lượt nào: logic theo dõi con trỏ của `PressScale` vừa viết lại, và theme của OutlinedButton/ElevatedButton/IconButton, gồm `IconButton` gắn focus-ring qua `copyWith(backgroundBuilder:)`. Golden theme không có ba nút mới.

**Kiểm chứng (sau khi vá):**
- `flutter pub get`, `dart run build_runner build`: thành công.
- `dart format --set-exit-if-changed`: 0 file đổi. `flutter analyze`: không lỗi. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 265 pass, 1 skip (đã skip từ trước: đường `FLAVOR` dart-define).
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney --only auth,firestore,storage "flutter test integration_test --flavor dev -d emulator-5554"`: pass (máy này đặt sẵn `JAVA_TOOL_OPTIONS`).
- Implementer chạy test theme và splash trên Linux (WSL, Flutter 3.50.1): pass với ngưỡng 0,5%.
- Mỗi dòng của ma trận I/O có test đã chạy và pass.
- `/security-review` chưa chạy, vì đó là bước gate trước PR của `run_epic.sh`.

**Rủi ro còn lại:**
- Golden giờ tách theo hệ điều hành. Thay đổi giao diện có chủ đích phải chạy `--update-goldens` trên cả Windows và WSL. Golden splash dùng chung chỉ còn dư 0,06% trước ngưỡng 0,5%.
- Khi giảm chuyển động, route mờ rất nhanh (~15 ms), còn sheet mờ 200 ms.
- `FocusRing` không đặt được vị trí dưới `CompositedTransformFollower` (debug sẽ báo assert). Vòng có thể đè lên app bar khi nút có focus bị cuộn khuất một phần.
- Trong WSL còn bản sao `~/om` và `~/flutter-3.50.1` do implementer tạo, nằm ngoài repo.

### Lượt review tiếp theo (2026-11-28)

**Tóm tắt:** Lượt này review lại toàn bộ thay đổi từ baseline. Bốn lớp review chạy song song. Có 7 nhóm được vá. Không có lỗi high, không có intent_gap hay bad_spec.

**File thay đổi trong lượt này:**
- `lib/presentation/theme/app_typography.dart`: token đặt `leadingDistribution: even`, nên nhãn nút và chữ đi qua theme nằm cùng vị trí trong hộp dòng.
- `lib/presentation/theme/app_theme.dart`: `bottomSheetTheme.showDragHandle: true`, sheet có tay nắm 32×4 theo DESIGN.
- `lib/presentation/theme/app_elevation.dart`: `copyWith` sao chép từng list thành list không đổi.
- `test/presentation/theme/app_theme_test.dart`: có test mới cho:
  - leading của theme và nhãn nút;
  - shape, màu, `side` và `label-lg` của năm loại nút, ở sáng và tối;
  - bán kính focus-ring khớp shape của từng nút;
  - padding của `button-text`;
  - scrim của hộp thoại và tay nắm sheet;
  - ánh xạ `TextTheme`, nay dùng list thay map.

  Xoá dòng kiểm WCAG thừa.
- `test/presentation/theme/color_literal_scan_test.dart`: bắt thêm `ColorScheme.fromSeed`/`fromSwatch`/`fromImageProvider` và `HSLColor`/`HSVColor`.
- `test/support/theme_harness.dart`: dùng `AppLocalizations.supportedLocales`.

**Kết quả review:** 35 phát hiện: 0 high, 3 medium, 28 low, 4 false.
- Đã vá 7 nhóm:
  - 2 nhóm medium: leading lệch giữa chữ theme và nhãn nút; test theme nút và scrim hộp thoại còn thiếu.
  - 5 nhóm low: tay nắm sheet; quét mã màu sinh bằng code; `copyWith` giữ list có thể sửa; locale ghi cứng; map khoá bằng `TextStyle`.
- Không hoãn thêm mục nào. Hai dòng đã có trong `deferred` từ lượt đầu được ghi lại là carried: golden splash dùng chung, và quy ước dùng `showAppModalBottomSheet`.
- Bác, lý do từng dòng ở Review Triage Log:
  - `letterSpacing` không giãn theo cỡ chữ.
  - Nút tắt vẫn phải nhận focus.
  - Predictive back dịch dọc theo ngón tay khi giảm chuyển động.
  - `PressScale` phản ứng với chuột phải.
  - Font chỉ được kiểm qua tên family.
  - `appColors` lặng lẽ dùng token tĩnh khi theme thiếu extension.
  - Assert dưới `CompositedTransformFollower`.
  - Ngưỡng pixel của test dấu.
  - DESIGN.md không kích hoạt CI.
  - Các dòng carried từ lượt đầu.
- False (4): dòng kiểm WCAG; `lerp` với hai bộ key khác nhau; golden tách theo hệ điều hành; desktop không giả lập chuột.

**Đề xuất review tiếp theo: `false`.** Đây là lượt tiếp theo và không vá lỗi high nào, nên thay đổi đã hội tụ. Số nhóm đã vá theo mức: 0 high, 2 medium, 5 low.

**Kiểm chứng (sau khi vá):**
- `dart format --set-exit-if-changed` trên mọi file `.dart`: 0 file đổi.
- `flutter analyze`: không lỗi.
- `dart run tool/check_imports.dart`: OK.
- `flutter test`: 268 pass, 1 skip (skip này có từ trước).
- Golden Windows qua. Thay đổi leading chỉ làm nhãn nút xê dịch dưới ngưỡng, nên không cần sinh lại golden.
- Linux: chép `lib/`, `test/`, `assets/` và pubspec vào `~/om` trong WSL Ubuntu, rồi chạy `flutter test test/presentation` bằng Flutter 3.50.1: 166 pass, golden theme không bị skip.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney --only auth,firestore,storage "flutter test integration_test --flavor dev -d emulator-5554"`: exit 0.

**Rủi ro còn lại:**
- Vẫn còn các rủi ro của lượt đầu.
- Mọi chữ token nay dùng leading `even`. Dấu chồng của chữ hoa ở các token có `lineHeight` dưới 1,26 em (vd. `display-lg`) có thể vượt hộp dòng vài px. Test dấu đã chạy với leading này từ lượt đầu, vì `Text` vốn gộp leading `even` của theme.
- `/security-review` chưa chạy, vì đó là bước gate trước PR của `run_epic.sh`.
