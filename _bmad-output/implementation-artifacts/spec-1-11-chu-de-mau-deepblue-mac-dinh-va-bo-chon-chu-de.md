---
title: 'Story 1.11 — Chủ đề màu deepBlue mặc định và bộ chọn chủ đề'
type: 'feature'
created: '2026-12-05'
status: 'done'
baseline_revision: 'f0c21627ac1f98cc180432f5bb97c2c7d0afd91a'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Màu thương hiệu và màu nền đang là hex cố định (chủ đề A, teal). Chủ sản phẩm muốn mặc định navy `deepBlue` và cho mỗi Người dùng chọn chủ đề màu ở Cài đặt › Hiển thị (FR-25, DESIGN §Chủ đề màu).

**Approach:** `flex_color_scheme` 9.0.0 sinh `ColorScheme` sáng/tối từ `FlexScheme` đang chọn (tham số dùng chung một chỗ); `AppColors` lấy màu thương hiệu/nền từ `ColorScheme` đó, giữ nguyên token mang nghĩa. Tên `FlexScheme` lưu ở `users/{uid}.theme_scheme`; chủ đề trả phí khoá qua port `ThemeEntitlement`; test độ tương phản chạy cho từng chủ đề trong danh sách.

## Boundaries & Constraints

**Always:**
- Package mới duy nhất: `flex_color_scheme: 9.0.0` (ghim đúng, đã giải được cùng `material_ui`).
- Mọi tham số `FlexThemeData`/`FlexColorScheme` (surfaceMode, blendLevel, blendOnLevel, subTheme) nằm ở một chỗ, `lib/presentation/theme/color_themes.dart`, dùng chung mọi chủ đề. Ngoại lệ duy nhất: sakura chỉnh riêng `primary`/`on-primary` (và cặp container nếu cần), hex đặt trong `design_tokens.dart` (file token duy nhất được chứa hex).
- Bo góc/viền vẫn theo token radius; `buildAppTheme` giữ component theme hiện có, chỉ đổi nguồn màu.
- Token mang nghĩa (`income*`, `expense*`, `transfer`, `pending*`, `error*`, `chart-*`, `scrim`) vẫn lấy từ `lightColorTokens`/`darkColorTokens`. Các token thương hiệu/nền (`primary*`, `on-primary*`, `secondary` giữ nguyên cho Pending, `surface*`, `on-surface*`, `outline*`, `inverse-*`) lấy từ `ColorScheme` của chủ đề.
- Chủ đề trong danh sách = 5 miễn phí (deepBlue, bigStone, money, indigoM3, sakura; xếp đầu) + vài chủ đề trả phí đã đo đạt. Chủ đề không đạt mọi cặp DESIGN §Độ tương phản (cả sáng lẫn tối, kể cả Thu/Chi) thì không được vào danh sách. Chủ sản phẩm (05/12/2026): nếu 5 miễn phí chưa đạt với `levelSurfacesLowScaffold` blend 4 thì chọn lại tham số dùng chung (surface mode, blend level, blendOnLevel) cho cả 5 đạt, rồi sakura chỉnh riêng; ghi tham số và bảng đo vào Design Notes. Chỉ blocked nếu sau hai cách đó vẫn còn chủ đề miễn phí không đạt.
- Domain: `UserSettings.themeScheme` (`String?`, tên đã lưu nguyên văn, không xoá khi không dùng được); `UserSettingsRepository.saveThemeScheme(uid, name)`; field Firestore `theme_scheme` (chuỗi 1–32 ký tự). Port `ThemeEntitlement` (pure Dart, `lib/domain/settings/`) phát `Stream<bool>` "có quyền chủ đề trả phí"; adapter P1–P2 luôn `false`.
- Dựng theme: tên lạ, hoặc chủ đề trả phí khi không có quyền → deepBlue (không ghi lại). Chế độ sáng/tối/hệ thống và màu Thu/Chi giữ nguyên khi đổi chủ đề.
- Bộ chọn: Cài đặt › Hiển thị có dòng "Chủ đề màu" mở màn lưới; ô có tên + mẫu màu (primary, primary-container, surface) theo chế độ đang dùng; deepBlue nhãn "Mặc định"; ô đang dùng có dấu chọn (biểu tượng, không chỉ màu); chủ đề miễn phí xếp đầu. Chọn miễn phí → lưu và đổi ngay, chuyển màu mượt qua `themeAnimationDuration` (0 khi giảm chuyển động). Ô trả phí khoá, nhãn "Premium · sắp có", chạm mở bottom sheet giải thích, không nút mua, không đổi chủ đề. Chuỗi qua ARB `vi`/`en`.
- Rules: chính người dùng ghi `theme_scheme` (chuỗi 1–32 ký tự); có test Rules.

**Never:** bán Gói, đọc `households/{hid}/server/plan`, đổi màu Thu/Chi (Story 13.1), đổi hình dạng component, sinh golden Linux (epic QA làm), chạy test automation/suite đầy đủ (chế độ batch).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Mặc định | `theme_scheme` chưa có | deepBlue | — |
| Chọn miễn phí | chạm ô bigStone | lưu `bigStone`, app đổi ngay | lưu bị từ chối → snackbar như S34 |
| Tên lạ | `theme_scheme = "oldTheme"` | dựng deepBlue, giá trị lưu giữ nguyên | — |
| Trả phí, không quyền | `theme_scheme` là chủ đề trả phí | dựng deepBlue, không xoá | — |
| Chạm ô khoá | chủ đề trả phí | sheet "Premium · sắp có", không đổi | — |
| Rules | ghi `theme_scheme` rỗng/>32/không phải chuỗi | từ chối | — |

</intent-contract>

## Code Map

- `lib/presentation/theme/app_theme.dart` -- `buildAppTheme`, `appColorScheme(brightness, AppColors)`; thêm tham số chủ đề.
- `lib/presentation/theme/app_colors.dart` -- `AppColors.light/dark` từ token; thêm dựng từ `ColorScheme` (ghi đè khoá thương hiệu/nền).
- `lib/presentation/theme/design_tokens.dart` -- chỗ duy nhất có hex; `lightColorTokens`/`darkColorTokens` là chủ đề A (test so với DESIGN.md); thêm ghi đè sakura.
- `lib/presentation/theme/contrast.dart`, `test/presentation/theme/contrast_test.dart` -- `contrastRatio`; `readContrastTables()` ở `test/support/design_md.dart`; hiện chỉ test chủ đề A, đổi sang theo từng chủ đề.
- `test/presentation/theme/color_literal_scan_test.dart` -- cấm hex ngoài file token.
- `lib/app/app.dart` (~92) -- `MaterialApp.router` dựng theme sáng/tối; `lib/app/providers.dart` (~479–500) -- provider cài đặt, thêm provider entitlement.
- `lib/domain/settings/user_settings.dart`, `user_settings_repository.dart`, `lib/data/firestore/firestore_user_settings_repository.dart` (hằng field), `test/support/fake_user_settings_repository.dart`, `test/presentation/settings/settings_screen_test.dart` (`_RefusingRepository`) -- thêm `themeScheme`/`saveThemeScheme`.
- `lib/presentation/settings/settings_controller.dart`, `settings_screen.dart` (Hiển thị ~112) -- `setThemeScheme`, dòng "Chủ đề màu".
- `lib/l10n/app_vi.arb`, `app_en.arb` -- khoá `settings…` + `@key` description.
- `firestore.rules` (`users/{uid}`, `settingKeys`, `validValue`), `test/rules/firestore.test.ts` (~269) -- `theme_scheme`.
- `test/presentation/theme/theme_golden_test.dart` + `goldens/windows/` -- golden theme deepBlue (chỉ Windows).

## Tasks & Acceptance

**Execution:**
- `pubspec.yaml` -- thêm `flex_color_scheme: 9.0.0` -- đã làm lúc lập kế hoạch.
- `lib/presentation/theme/color_themes.dart` -- danh sách chủ đề (miễn phí/trả phí), tham số dùng chung, `colorSchemeFor(FlexScheme, Brightness)`, `resolveColorTheme(stored, paidUnlocked)` -- một chỗ cho tham số.
- `lib/presentation/theme/app_colors.dart`, `app_theme.dart`, `design_tokens.dart` -- AppColors từ ColorScheme; ghi đè sakura -- màu thương hiệu theo chủ đề.
- `lib/domain/settings/*`, `lib/data/*` -- `themeScheme`, `saveThemeScheme`, `ThemeEntitlement` + adapter luôn miễn phí -- AD-3.
- `lib/app/app.dart`, `providers.dart` -- dựng theme theo chủ đề đã resolve, animation theme -- đổi ngay.
- `lib/presentation/settings/*`, ARB -- màn "Chủ đề màu", sheet Premium, dòng ở Hiển thị -- FR-25.
- `firestore.rules`, `test/rules/firestore.test.ts` -- `theme_scheme` + test.
- Test: `contrast_test` theo từng chủ đề; unit `color_themes`, `user_settings`, fake/adapter, controller, widget màn chủ đề + sheet; golden Windows màn chủ đề, sheet, theme sáng/tối 100/200%, và các golden màn hiện có bị ảnh hưởng (chỉ Windows); `integration_test/app_test.dart` thêm bước đổi chủ đề (chỉ `flutter analyze`).

**Acceptance Criteria:**
- Given app mới, when mở, then theme deepBlue; Given chọn bigStone, then đổi ngay, Thu/Chi/chế độ sáng-tối không đổi, thiết bị khác theo sau qua `theme_scheme`.
- Given mỗi chủ đề trong danh sách, when chạy test tương phản, then mọi cặp bắt buộc đạt ở sáng và tối.
- Given chủ đề trả phí, when chạm, then sheet "Premium · sắp có", chủ đề không đổi.
- Given tên lạ hoặc trả phí không quyền, when dựng, then deepBlue và giá trị lưu còn nguyên.

## Spec Change Log

## Review Triage Log

### 2026-12-06 — Review pass
- verdicts: 20 findings — high 0, medium 3, low 5, false 2, maybe-false 0 (others merged/rejected as low)
- findings:
  - `[medium]` `[patch]` reduce-motion read above MaterialApp finds no MediaQuery — fixed: `_reduceMotion` falls back to the platform dispatcher (`lib/app/app.dart`)
  - `[medium]` `[patch]` integration test compared app colours to the old token set — fixed: now `AppColors.defaultLight/defaultDark`
  - `[low]` `[patch]` tapping the tile already in use wrote again — fixed: no-op when selected
  - `[medium]` `[defer]` deepBlue hex changed by shared `keyColors` (DESIGN says #223A5E/#748BAC) — product owner decision needed; DESIGN.md not updated
  - `[low]` `[reject]` Linux goldens missing — batch rule: epic QA generates them
  - `[low]` `[reject]` theme_golden_test/color_literal_scan not in diff — theme goldens were regenerated, scan test unchanged and passing
  - `[low]` `[reject]` accepted-limit contrast pairs skipped — same accepted-limits mechanism as before this story
  - `[low]` `[reject]` English ARB has no @descriptions — vi is the template, en never carries them
  - `[low]` `[reject]` "5 free themes" literal, partial token override, rule accepts any short string, global cache, restart cover colours, entitlement loading state — cosmetic or by design (rule per AC; names unknown to the app fall back)
  - `[false]` `[reject]` missing sakura override — not needed: all 5 pass with shared parameters
  - `[false]` `[reject]` cross-device sync untested — covered by the Firestore field and repository tests

## Design Notes

Tham số `flex_color_scheme` dùng chung, một chỗ trong `lib/presentation/theme/color_themes.dart` (`colorSchemeFor`):

- `surfaceMode: FlexSurfaceMode.levelSurfacesLowScaffold`, `blendLevel: 4`, `subThemesData: FlexSubThemesData(blendOnLevel: 0)` (chữ trên màu giữ đen/trắng), `keyColors: FlexKeyColors()` (bật bảng tông M3 từ màu khoá), `useMaterial3: true`. Chỉ lấy `ColorScheme` (`toScheme`); component theme vẫn của `buildAppTheme`.
- Không cần ghi đè riêng cho sakura: với tham số trên cả 5 chủ đề miễn phí đạt, nên `design_tokens.dart` không đổi.

Cách chọn (đo bằng test tạm, không commit; cặp lấy từ bảng DESIGN §Độ tương phản, chỉ các cặp "pass"; cặp "giới hạn đã chấp nhận" bỏ qua như bảng hiện có):

- `levelSurfacesLowScaffold` blend 4 mà chưa bật `keyColors` (màu thô của `FlexScheme`): 3 trong 5 chủ đề miễn phí trượt, và đổi surface mode (`level`, `highScaffoldLowSurfaces`), blend 0 đến 8, blendOnLevel 10 đến 40 không cứu được vì lỗi nằm ở primary chứ không ở nền: deepBlue tối `on-primary-dark / primary-dark` 3.48 (< 4.5); bigStone tối `primary-dark / surface-container-lowest-dark` 4.29 đến 4.34 (< 4.5); sakura tối `on-primary-container-dark / primary-container-dark` 3.89 và sáng `on-primary / primary` 3.82 đến 3.89 (< 4.5).
- Bật `keyColors` (`FlexKeyColors()`) thì cả 5 miễn phí và cả các `FlexScheme` thử thêm đều đạt ở sáng và tối. Đổi lại màu thương hiệu không còn đúng hex gốc của `FlexScheme` (deepBlue sáng `#3F5F90`, tối `#A8C8FF`, không còn `#223A5E` / `#748BAC` như DESIGN §Chủ đề màu ghi): cần chủ sản phẩm xem lại mô tả "navy" ở DESIGN nếu muốn giữ đúng hex gốc (khi đó phải ghi đè riêng từng chủ đề như sakura).

Bảng đo (blend 4, `levelSurfacesLowScaffold`, `keyColors` bật). "Cặp sát nhất" là cặp có biên nhỏ nhất so với ngưỡng, ghi tỷ lệ đo được và ngưỡng; mọi cặp bắt buộc khác còn rộng hơn. `contrast_test.dart` chạy từng cặp "pass" cho từng chủ đề trong danh sách, sáng và tối.

| Chủ đề | primary sáng / tối | Sáng: cặp sát nhất | Tối: cặp sát nhất |
|---|---|---|---|
| deepBlue (mặc định) | `#3F5F90` / `#A8C8FF` | income-text / surface-container 4.61 (4.5) | expense-dark / surface-container-high-dark 5.16 (3.0) |
| bigStone | `#39608F` / `#A3C9FE` | income-text / surface-container 4.60 (4.5) | expense-dark / surface-container-high-dark 5.17 (3.0) |
| money | `#2B6A46` / `#93D5A9` | income-text / surface-container 4.61 (4.5) | expense-dark / surface-container-high-dark 5.18 (3.0) |
| indigoM3 | `#515B92` / `#BAC3FF` | pending / surface-container-lowest 3.12 (3.0) | expense-dark / surface-container-high-dark 5.19 (3.0) |
| sakura | `#8D4959` / `#FFB1C0` | pending / surface-container-lowest 3.12 (3.0) | expense-dark / surface-container-high-dark 5.15 (3.0) |
| mandyRed (trả phí) | `#904A49` / `#FFB3B1` | pending / surface-container-lowest 3.12 (3.0) | expense-dark / surface-container-high-dark 5.14 (3.0) |
| jungle (trả phí) | `#3A693B` / `#A0D49B` | income-text / surface-container 4.61 (4.5) | expense-dark / surface-container-high-dark 5.17 (3.0) |
| gold (trả phí) | `#88511D` / `#FFB77B` | pending / surface-container-lowest 3.12 (3.0) | expense-dark / surface-container-high-dark 5.18 (3.0) |
| deepPurple (trả phí) | `#625690` / `#CCBEFF` | income-text / surface-container 4.62 (4.5) | expense-dark / surface-container-high-dark 5.16 (3.0) |
| outerSpace (trả phí) | `#00687B` / `#85D2E8` | pending / surface-container-lowest 3.11 (3.0) | expense-dark / surface-container-high-dark 5.16 (3.0) |
| barossa (trả phí) | `#8B4A62` / `#FFB0CB` | pending / surface-container-lowest 3.12 (3.0) | expense-dark / surface-container-high-dark 5.14 (3.0) |

Các cặp sát nhất ở chế độ sáng chỉ phụ thuộc nền `surface-container*` (tông gần giống nhau giữa các chủ đề) và màu mang nghĩa cố định, nên biên rất hẹp (0.1 đến 0.12) nhưng đều đạt; blend 8 (đo khi chưa bật keyColors) làm `outline / surface` rớt dưới 3.0.

Chủ đề trả phí trong danh sách: mandyRed, jungle, gold, deepPurple, outerSpace, barossa (mọi `FlexScheme` thử đều đạt với tham số trên; chọn sáu màu khác tông). Xếp sau năm chủ đề miễn phí.

Điều hướng: màn lưới là route con `/household/settings/color-theme` (`AppRoutes.colorTheme`). `themeAnimationDuration` là `colorThemeFadeDuration` (300 ms), `Duration.zero` khi `reduceMotionOf`. `ThemeEntitlement` (domain) có adapter `FreeThemeEntitlement` (`lib/services/impl/theme_entitlement/`) luôn `false`; provider `paidThemesUnlockedProvider` và `appColorThemeProvider` (`color_theme_provider.dart`) là chỗ duy nhất resolve tên đã lưu.

## Verification

**Commands:**
- `flutter test test/presentation/theme test/presentation/settings test/domain/settings` -- expected: pass
- `npm --prefix test/rules` file `firestore.test.ts` qua `node --test --test-concurrency=1` -- expected: pass
- `flutter analyze` và `dart run tool/check_imports.dart` -- expected: sạch
- Full suites và automation Android/web: deferred to epic QA

## Auto Run Result

Status: done

Summary: deepBlue default via flex_color_scheme 9.0.0 (shared parameters in `color_themes.dart`), `theme_scheme` in users/{uid} with Rules and tests, `ThemeEntitlement` port with an always-free adapter, "Chủ đề màu" grid and "Premium · sắp có" sheet, per-theme contrast tests, Windows goldens regenerated.

Review: 3 patches applied (reduce motion, integration expected colours, no re-save of the chosen tile), 1 deferred (deepBlue hex vs DESIGN.md), rest rejected as listed above.

Verification: flutter analyze clean; theme, settings, app, domain and screen folders pass; test/rules/firestore.test.ts passes; automation tests and Linux goldens deferred to epic QA.

Residual risk: deepBlue is `#3F5F90` / `#A8C8FF` (keyColors on), not the navy in DESIGN.md; Vuong should confirm or update DESIGN.md. Full suites run after this session.
