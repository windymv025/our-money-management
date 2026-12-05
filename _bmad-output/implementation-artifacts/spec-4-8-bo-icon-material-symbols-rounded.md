---
title: 'Story 4.8: Bộ icon Material Symbols Rounded'
type: 'feature'
created: '2026-12-05'
baseline_revision: 'f604e22f88a4080677468fdd005ed2c0ba408ae6'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** App còn dùng bộ `Icons.*` mặc định của Flutter (145 chỗ trong 57 file `lib/`), không khớp DESIGN (UX-DR28).

**Approach:** Dùng `material_symbols_icons` 4.2960.0 kiểu Rounded cho mọi icon; theme đặt weight 300 và fill 0; mục nav đang chọn truyền `fill: 1`; `tool/check_imports.dart` báo lỗi nếu `lib/` còn `Icons.`.

## Boundaries & Constraints

**Always:** Một icon cho mỗi `AppDestination` (bỏ `selectedIcon`); trạng thái chọn vẫn có nền và chữ đậm, không chỉ dựa vào icon. Nút Back/Close của framework lấy icon từ `actionIconTheme`.

**Never:** Không đổi bố cục, chuỗi, logic; không thêm icon Danh mục (Story 4.9); không sửa icon bên trong widget của framework không theme được (bộ chọn ngày vẫn dùng Material Icons).

</intent-contract>

## Code Map

- `pubspec.yaml` -- thêm `material_symbols_icons: 4.2960.0`.
- `lib/presentation/theme/app_theme.dart` -- `iconTheme` (`appIconWeight` 300, fill 0) và `actionIconTheme` (back, close).
- `lib/presentation/shell/app_destination.dart`, `app_bottom_nav.dart`, `app_sidebar_nav.dart` -- một icon, `fill: selected ? 1 : 0`.
- `lib/presentation/**` -- mọi `Icons.x` thành `Symbols.x_rounded` (bỏ hậu tố `_outlined`/`_outline`).
- `tool/check_imports.dart` + `test/tool/check_imports_test.dart` -- luật cấm `Icons.` (bỏ qua dòng chú thích).

## Tasks & Acceptance

**Execution:**
- [x] `pubspec.yaml`, `lib/presentation/**` -- chuyển toàn bộ icon sang Symbols Rounded
- [x] `app_theme.dart` -- weight 300, fill 0, icon Back/Close
- [x] nav -- fill 1 cho mục chọn; test `app_shell_test.dart` kiểm fill 1/0
- [x] `tool/check_imports.dart` -- báo `Icons.` trong `lib/`; có test
- [x] Windows goldens chụp lại; Linux goldens để bước QA của epic

**Acceptance Criteria:**
- Given `lib/`, when chạy `dart run tool/check_imports.dart`, then không còn `Icons.` của Flutter.
- Given bottom-nav hoặc sidebar-nav, when một mục được chọn, then icon fill 1 và các mục khác fill 0, nền và chữ đậm giữ nguyên.
- view-switcher, segmented-tabs, type-selector chỉ có chữ (không icon), nên chỉ nav cần fill.

## Design Notes

Tree-shake: build `flutter build web --release` giữ `MaterialSymbolsRounded.ttf` còn bảng `fvar`/`gvar` với trục FILL 0–1, wght 100–700, opsz, GRAD (kiểm bằng cách đọc bảng font, 15 MB còn 200 KB), nên không cần font tĩnh. Hai font Outlined và Sharp của package vẫn nằm nguyên trong `build/web/assets` (gói khai báo cả ba), chỉ tải khi dùng.

## Verification

**Commands:**
- `flutter analyze`, `dart run tool/check_imports.dart` -- expected: không lỗi
- `flutter test test/presentation test/tool test/app` -- expected: pass
- `flutter test integration_test` (Android, web) -- deferred to epic QA

**Manual checks (if no CLI):**
- Bản release Android: mở nav, mục chọn có icon đặc; (web đã kiểm bảng font như Design Notes).
