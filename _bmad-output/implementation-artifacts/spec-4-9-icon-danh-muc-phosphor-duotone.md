---
title: 'Story 4.9: Icon Danh mục Phosphor duotone'
type: 'feature'
created: '2026-12-05'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Danh mục chỉ hiện chữ cái đầu; Money Manager có icon cho mỗi Danh mục (FR-12, UX-DR407, UX-DR408).

**Approach:** Thêm trường `icon` (khoá catalog hoặc null) vào Danh mục; catalog là map hằng trong `presentation/` (khoá → `PhosphorIconData` duotone + tên vi/en); `CategoryIcon` vẽ icon, rơi về chữ cái đầu khi không có hoặc khoá lạ; form S30 có hàng "Icon" mở `category-icon-picker`; Command `create_household` ghi icon cho Danh mục mặc định.

## Boundaries & Constraints

**Always:** Khoá `[a-z0-9-]`, ≤ 40 ký tự, hoặc null; chỉ Chủ hộ ghi; khoá lạ không làm lỗi (hiện chữ cái đầu) và không bị xoá khi sửa Danh mục (DTO giữ nguyên). Icon bị `ExcludeSemantics`; tên luôn nằm cạnh. Chuyển khoản vẫn là `swap_horiz` Symbols. Icon Danh mục là ngoại lệ duy nhất của luật Symbols.

**Never:** Không migration gán icon cho Danh mục cũ; không đổi chuỗi/logic khác; không dùng `Icons.*`; không file sinh ra vào git.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Có icon | `icon: 'fork-knife'` | Vẽ Phosphor duotone | — |
| Không icon / lạ | `null`, hoặc `'future-key'` | Chữ cái đầu | Không lỗi |
| Rules | `icon` là số, > 40 ký tự, chữ hoa, rỗng | Từ chối | permission-denied |
| Chọn trong picker | chạm ô, "Không icon" | Form hiện icon mới / chữ cái đầu | — |
| Tìm | gõ "xe" hoặc "bus" | Lọc theo tên vi/en, bỏ dấu | Không khớp: câu trống |

</intent-contract>

## Code Map

- `firestore.rules` (`match /categories/{categoryId}`) -- thêm `validIcon()` cho create và update.
- `test/rules/ledger.test.ts` (`describe('categories (Story 3.6)'`, `newCategory`) -- test icon hợp lệ/không hợp lệ.
- `functions/src/commands/default_categories.ts`, `create_household.ts`, `functions/test/create_household.test.ts` -- `icon` cho từng Danh mục mặc định; trường `icon` trong tài liệu.
- `lib/domain/categories/category.dart`, `category_use_cases.dart` (`CategoryDraft`, `SaveCategory`) -- `icon`, `iconMaxLength`, kiểm khoá.
- `lib/data/firestore/ledger_writer/category_dto.dart` -- trường `icon` (`optionalString`).
- `lib/presentation/categories/category_icons.dart` (mới) -- catalog hằng, nhóm, tìm; `category_icon_picker.dart` (mới) -- sheet lưới.
- `lib/presentation/common/category_icon.dart` -- thêm `iconKey`; `transaction_row.dart`, `trash_screen.dart`, `book_labels.dart`, `record_pickers.dart`, báo cáo -- truyền icon.
- `lib/presentation/categories/category_form_screen.dart` -- hàng "Icon"; `lib/l10n/app_{vi,en}.arb`.
- `pubspec.yaml` -- `phosphor_flutter: 2.1.0`.

## Tasks & Acceptance

**Execution:**
- [x] `firestore.rules`, `test/rules/ledger.test.ts` -- luật `icon` và test
- [x] `default_categories.ts`, `create_household.ts`, test Command -- icon mặc định
- [x] Domain + DTO + use case -- trường `icon`, có unit test
- [x] `category_icons.dart`, `CategoryIcon`, các màn hiển thị -- vẽ icon, rơi về chữ cái đầu; widget test
- [x] `category_icon_picker.dart`, form -- chọn icon; widget test; Windows goldens của màn đã đổi
- [x] `integration_test/` -- cập nhật theo story, chỉ `flutter analyze`

**Acceptance Criteria:**
- Given Danh mục, when lưu, then `icon` là khoá catalog hoặc null và Rules kiểm kiểu, độ dài, ký tự.
- Given Hộ mới, when `create_household`, then mỗi Danh mục mặc định có icon.
- Given form Danh mục, when chọn icon rồi Lưu, then icon ghi qua `SaveCategory`.
- Given Danh mục không icon hoặc khoá lạ, when hiển thị, then chữ cái đầu.

## Spec Change Log

## Review Triage Log

## Design Notes

Catalog là `const Map<String, CategoryIconEntry>` (khoá → `PhosphorIconData` duotone, tên vi, tên en, nhóm) để tree-shake. Picker dùng `categoryIconGroups`; tìm bỏ dấu, không phân biệt hoa thường.

Lệch so với AC: Dart của `phosphor_flutter` 2.1.0 không biên dịch với Dart 3.14 (`IconData` là lớp final, `PhosphorIconData extends IconData`). Chọn: giữ gói trong `pubspec.yaml` chỉ để lấy font `PhosphorDuotone`, catalog dựng `IconData` hằng (hai lớp: nét chính, lớp phụ) từ mã điểm của gói; `DuotoneIcon` vẽ lớp phụ `primary` 0.20 dưới nét chính. Vẫn là map hằng trong `presentation/` nên tree-shake được. Spine §Stack có ghi chú. Báo cáo theo Danh mục: thêm `CategoryIcon` sau chấm màu và dời `subcategoryIndent`; Ngân sách chưa có màn hình nên chưa áp dụng. Chưa kiểm tay tree-shake font `PhosphorDuotone` ở bản release (kiểm khi QA epic).

## Verification

**Commands:**
- `flutter analyze`, `dart run tool/check_imports.dart` -- expected: không lỗi
- `flutter test test/presentation/{categories,common,reports,record,trash,book,shell} test/domain/categories test/data/firestore`; `node --test test/create_household.test.ts` (functions); `node --test --test-concurrency=1 ledger.test.ts` (test/rules) -- expected: pass (đã chạy: pass)
- `flutter test integration_test` -- deferred to epic QA

## Auto Run Result

Status: done. Chạy ở batch mode: không chạy bộ test đầy đủ, không chạy integration_test (`integration_test/app_test.dart` đã thêm bước chọn icon, chỉ qua `flutter analyze`), không tạo golden Linux. Không có golden Windows nào đổi (các test golden vẫn pass). Chưa chạy review nhiều lớp của bmad-build-auto; bước `/bmad-code-review` của epic sẽ rà.
