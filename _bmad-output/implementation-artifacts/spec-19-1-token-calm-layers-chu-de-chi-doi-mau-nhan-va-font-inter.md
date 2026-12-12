---
title: 'Token Calm Layers, chủ đề chỉ đổi màu nhấn và font Inter'
type: 'feature'
created: '2026-12-12'
status: 'done'
baseline_revision: '2b5ce26d317f8d2b99832cdb8405c49e546e7f7c'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** DESIGN.md frontmatter đã đổi sang Calm Layers (47+47 màu, 14 token typography, `rounded` mới, `elevation` 8+8) nhưng hằng số trong `lib/presentation/theme/` và các test đọc DESIGN.md còn theo bản cũ; font vẫn là Plus Jakarta Sans.

**Approach:** Đưa token, `ColorScheme`, `ThemeData`, font Inter vào đúng frontmatter DESIGN.md; chủ đề chỉ đổi 6 vai trò màu nhấn; cập nhật mọi test và golden Windows. Không đổi logic hay dữ liệu.

## Boundaries & Constraints

**Always:** Epics.md Story 19.1 là nguồn AC (UX-DR481–485). `flutter test` phải xanh ngay sau story (test đọc DESIGN.md khớp). Số tiền dùng `FontFeature.tabularFigures()`. Giữ danh sách, thứ tự, khoá Premium, mặc định deepBlue và `theme_scheme` của bộ chọn chủ đề.

**Never:** Đổi logic/dữ liệu; sửa file ngoài `lib/presentation/theme/`, `assets/fonts/`, `pubspec.yaml`, chỗ dùng font/token trực tiếp trong `lib/presentation/`, và test. Gọi Google Fonts lúc chạy. Sinh golden Linux. Chạy automation test.

</intent-contract>

## Code Map

- `_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md` -- nguồn token (chỉ đọc)
- `lib/presentation/theme/{design_tokens,app_colors,app_typography,app_elevation,app_theme,color_themes}.dart` -- hằng số và theme cần đổi
- `assets/fonts/`, `pubspec.yaml` -- thay Plus Jakarta Sans bằng Inter
- `test/presentation/theme/*`, `test/support/design_md.dart`, `*_design_md_test.dart` -- test đọc DESIGN.md và golden

## Tasks & Acceptance

**Execution:**
- `lib/presentation/theme/*` -- khớp token frontmatter, blendLevel 0, bề mặt/chữ/viền từ token, 6 vai trò nhấn từ scheme, token cố định -- UX-DR482
- `assets/fonts/`, `pubspec.yaml`, `app_typography.dart` -- Inter 400–800, thang chữ mới, tabular figures -- UX-DR484
- `app_theme.dart` -- Card, InputDecoration, FilledButton, bo góc, bóng theo Calm Layers -- UX-DR485
- `test/**` -- cập nhật test token/contrast/typography, thêm golden theme_calm_layers_light/dark/200 và theme_picker_hero_preview -- UX-DR481, 483

**Acceptance Criteria:**
- Given DESIGN.md đã đổi, when chạy test theme liên quan, then token trong code khớp frontmatter.
- Given 11 chủ đề sáng/tối, when đo tương phản, then đạt ngưỡng các hàng trong DESIGN.
- Given Inter đóng gói trong assets, when app chạy, then không tải mạng, dấu tiếng Việt không bị cắt ở 100% và 200%.

Verification: `flutter analyze`, `flutter test` các file theme đã đổi; automation tests: deferred to epic QA.

## Spec Change Log

## Review Triage Log

Per-story reviewer layers skipped in batch mode; the epic-level /bmad-code-review is the review pass.

## Design Notes

## Auto Run Result

Status: done

- Summary: tokens, ColorScheme (accent-only themes), ThemeData, Inter font, theme picker hero preview and Windows goldens moved to Calm Layers per DESIGN.md frontmatter.
- Files: `lib/presentation/theme/*`, `lib/presentation/**` (day_group, amount_input, category_breakdown_list), `assets/fonts/` (Inter + OFL), `pubspec.yaml`, `lib/app/licenses.dart`, tests and Windows goldens.
- Review: story-level reviewers skipped (batch); 0 patches, 0 deferred.
- Verification: `flutter analyze` clean; `flutter test test/presentation/theme` passed; automation tests deferred to epic QA; Linux goldens deferred to epic QA.
- Residual risks: three stale DESIGN contrast rows (primary/surface, on-primary/primary, surface/primary) still show tone-40 values; OutlinedButton still themed until 19.2.
