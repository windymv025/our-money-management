---
title: 'Màu icon Danh mục theo họ màu và cài đặt kiểu màu'
type: 'feature'
created: '2026-12-11'
status: 'done'
baseline_revision: 'afce8ec11e66e63afaa3b2da8477e6a87cb83282'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Icon Danh mục luôn một màu trung tính (vòng `surface-container-high`, glyph `on-surface-variant`, lớp phụ `primary`), nên khó nhận ra Danh mục chỉ bằng một cái liếc như emoji của Money Manager.

**Approach:** Story 4.21 trong `epics.md` (UX-DR452 đến UX-DR455, DESIGN `category-colors` và `category-icon`): mỗi khoá catalog thuộc một họ trong chín họ màu; `CategoryIcon` vẽ theo kiểu `users/{uid}.category_icon_style` (`by_category` mặc định, `by_kind`, `mono`); Cài đặt › Hiển thị có hàng "Màu icon danh mục" mở sheet chọn kiểu.

## Boundaries & Constraints

**Always:** Màu hex chỉ ở `design_tokens.dart` (lấy đúng từ nhóm `category-colors` của DESIGN.md, mã `-dark` không suy ra); không thêm trường màu cho Danh mục; ghi cài đặt một trường có merge như `book_opening_view`; giá trị lạ hiện `by_category` và không bị ghi đè; chuỗi UI chỉ qua ARB `vi`, `en`; trình đọc màn hình bỏ qua icon; biểu đồ giữ `chart-*`.

**Never:** Không chạy test Android/web automation hay bộ test đầy đủ trong batch; không sinh golden Linux; không đổi Rules của Danh mục.

</intent-contract>

## Code Map

- `lib/presentation/categories/category_icons.dart` -- thêm `CategoryIconFamily` và map hằng khoá → họ (`categoryIconFamilies`, `categoryIconFamilyOf`).
- `lib/presentation/theme/design_tokens.dart` -- màu chín họ sáng/tối, `CategoryIconTokens` (glyphSize 22, 0.12, 0.16, 0.20).
- `lib/presentation/common/category_icon.dart` -- `CategoryIcon` nhận `kind`, đọc kiểu từ provider; hàm thuần chọn màu.
- `lib/domain/settings/user_settings.dart`, `user_settings_repository.dart`, `lib/data/firestore/firestore_user_settings_repository.dart`, `settings_controller.dart`, `test/support/fake_user_settings_repository.dart` -- `CategoryIconStyle`, đọc và lưu `category_icon_style`.
- `firestore.rules`, `test/rules/firestore.test.ts` -- khoá `category_icon_style`.
- Chỗ vẽ icon: `book/transaction_row.dart`, `record/record_pickers.dart`, `categories/category_form_screen.dart`, `category_icon_picker.dart`, `reports/category_breakdown_list.dart`, `trash/trash_screen.dart`.
- `lib/presentation/settings/settings_screen.dart` + ARB -- hàng và sheet chọn kiểu.

## Tasks & Acceptance

**Execution:**
- [x] Domain, data, controller, fake: `CategoryIconStyle` + lưu/đọc, unit test đọc giá trị.
- [x] `firestore.rules` + rules test `category_icon_style (Story 4.21)`.
- [x] Họ màu, token, `CategoryIcon` ba kiểu, mọi chỗ gọi; test họ, test hằng số với DESIGN.md, test tương phản.
- [x] Settings: hàng, sheet, xem trước, ARB; cập nhật test cũ; xoá `leadingIconBackground`, `leadingIconColor` khỏi DESIGN.md.
- [x] Golden Windows, `integration_test/app_test.dart` (chỉ analyze).

**Acceptance Criteria:**
- Given mọi khoá catalog, then mỗi khoá có đúng một họ; chỉ nhóm Thu nhập là green (trừ ngoại lệ trong epics).
- Given kiểu mặc định, when vẽ icon, then glyph màu họ, vòng 12%/16%, lớp phụ 0.20; không icon / Chuyển khoản slate; Chi họ green vẽ slate.
- Given Cài đặt, when chọn kiểu, then lưu `category_icon_style`, mọi màn đổi ngay.

## Spec Change Log

- Build session: the Bash tool failed (exit 107 on every command) after the first half, so `dart format`, `flutter analyze`, `flutter test`, the rules tests, goldens and the `integration_test/app_test.dart` step were NOT run or written. The lowest contrast ratio is not measured yet; `category_icon_contrast_test.dart` prints it.

## Review Triage Log

- 2026-12-11: per-story reviewer layers skipped in batch mode; the epic-wide code review is the only review pass.

## Verification

**Commands:**
- `flutter analyze lib test integration_test` -- expected: không lỗi.
- `flutter test` trên các file đã đổi và `node --test` rules/functions liên quan -- expected: qua.
- `flutter test integration_test` -- deferred to epic QA (step added to `integration_test/app_test.dart`, checked with analyze only).

## Auto Run Result

Status: done

- Summary: category icons take a colour family per catalog key; `CategoryIcon` draws by `users/{uid}.category_icon_style` (`by_category`, `by_kind`, `mono`); Cài đặt › Hiển thị has a "Màu icon danh mục" row with a style sheet; the Rules accept the field.
- Finishing session: ran `flutter pub get` (ARB getters were stale), `dart format`, fixed two analyze infos, updated the Windows goldens (book, record pickers, reports, trash, settings), added the settings step to `integration_test/app_test.dart`.
- Verification: `flutter analyze` clean; `flutter test` on settings, data, categories, common, theme, book, record, reports, trash and home passed; `test/rules/firestore.test.ts` 256 passed. Lowest glyph / circle contrast ratio: 4.15 (indigoM3 light, by_category, amber). Automation tests deferred to epic QA; no Linux goldens.
- Review: no per-story review pass in batch mode; no findings deferred.
- Residual risk: integration step not run yet.
