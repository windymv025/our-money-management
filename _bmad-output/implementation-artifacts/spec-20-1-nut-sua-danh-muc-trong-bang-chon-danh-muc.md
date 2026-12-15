---
title: 'Nút Sửa Danh mục trong bảng chọn Danh mục'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: '0a5affcd60ca6ac99d5c09cb5222365de06a3832'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Khi ghi Chi/Thu, Chủ hộ thiếu hoặc sai Danh mục thì phải bỏ dở form, vào ⚙ › Danh mục (Money Manager có bút chì ngay trong bảng chọn).

**Approach:** Thêm nút icon "Sửa Danh mục" vào hàng tiêu đề của bảng chọn Danh mục (chỉ Chủ hộ; chỉ S11, S31, S32). Chạm nút: sheet đóng, S30 được `push` ở đoạn Chi/Thu đúng loại; khi quay lại, bảng chọn tự mở lại từ sổ mới; đúng một Danh mục mới thì được chọn sẵn. (Epics.md Story 20.1, UX-DR503, UX-DR504.)

## Boundaries & Constraints

**Always:** `PickerSheetFrame` nhận `extraActions` (trước "Đóng"), mọi bảng chọn khác giữ nguyên; `showCategoryPicker` nhận `onEditCategories` tuỳ chọn (không truyền = không nút); nút key `ValueKey('category-picker-edit')`, `Symbols.edit_rounded`, vùng chạm ≥ 48, tooltip + semantics "Sửa Danh mục" / "Edit categories" (ARB vi + en); chỉ hiện khi `canManage`; có ở mọi trạng thái (lưới, danh sách cỡ chữ lớn, tìm, Danh mục con, trống); route `/household/categories?kind=expense|income` (thiếu/lạ → Chi), `CategoriesBody(initialKind:)`; S30 mở bằng `push`; sau khi quay về đọc lại `ledgerStoreProvider`; Danh mục phí → Chi.

**Never:** Không nút ở sửa hàng loạt (`book_selection`), Ngân sách, S50, sửa đề xuất AI, Bộ lọc Sổ. Không đổi form (không lưu nháp, không hỏi "Bỏ thay đổi?"). Không `go`. Không thêm luật mới cho Danh mục đang chọn bị ẩn/xoá. Không chạy Android/web automation, không Linux golden.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Chủ hộ, mở lại sau S30 | Không tạo gì | Bảng chọn mở lại cùng loại, lựa chọn cũ giữ | — |
| Đúng một Danh mục mới của loại đó chọn được | Tạo "Cà phê sáng" ở S30 | Form chọn sẵn nó; bảng chọn mở lại có dấu chọn; đóng bảng chọn vẫn giữ | — |
| Hai Danh mục mới trở lên | Tạo 2 | Không tự chọn; Danh mục trước đó giữ | — |
| Người ghi / Người xem | Mở bảng chọn | Không có nút | — |
| `kind` thiếu / lạ | `/household/categories` | Đoạn Chi | — |

</intent-contract>

## Code Map

- `lib/presentation/record/record_pickers.dart` -- `PickerSheetFrame` (title row, `action`), `showCategoryPicker`, `CategoryPickerSheet` (5 states; empty state has "Mở Danh mục").
- `lib/presentation/record/record_form_screen.dart` -- `_pickCategory` (also auto-open path `_pickCategoryByItself`) and `_pickFeeCategory`; both call `showCategoryPicker`.
- `lib/presentation/templates/template_form_screen.dart`, `lib/presentation/recurring/recurring_form_screen.dart` -- `_pickCategory` each.
- `lib/presentation/categories/categories_screen.dart` -- `CategoriesBody` has `_kind = expense`; add `initialKind`.
- `lib/app/router.dart` -- `AppRoutes.categories`, hub child route builder for `AppDestination.categories` (`DestinationPage(body: categoriesBody)`).
- `lib/presentation/categories/category_form_screen.dart` -- pops back (`_leave`), no change.
- `lib/l10n/*.arb` -- add `recordEditCategories`.
- Tests: existing category picker tests under `test/presentation/record/`, goldens for the picker.

## Tasks & Acceptance

**Execution:**
- `lib/presentation/record/record_pickers.dart` -- add `extraActions` to `PickerSheetFrame`; `onEditCategories` to `showCategoryPicker` and `CategoryPickerSheet`; add helper `pickCategoryEditable` that loops: show picker, if edit requested push S30 (`AppRoutes.categoriesOf(kind)`), re-read snapshot, detect exactly one new pickable id, reopen -- shared by S11, S31, S32.
- `lib/app/router.dart` -- `AppRoutes.categoriesOf(kind)` and `kind` query handling in the categories route.
- `lib/presentation/categories/categories_screen.dart` -- `initialKind` param.
- `lib/presentation/record/record_form_screen.dart`, `templates/template_form_screen.dart`, `recurring/recurring_form_screen.dart` -- use the helper (fee category: Chi).
- `lib/l10n/app_vi.arb`, `app_en.arb` -- new string.
- `test/...` -- widget tests per epics.md (a)-(g), route test, goldens; `integration_test/` -- flow from epics.md, checked with `flutter analyze` only.

**Acceptance Criteria:**
- Given Chủ hộ opens the category picker from S11, S31 or S32, when it shows in any state, then the "Sửa Danh mục" button is in the title row before "Đóng"; other roles and other callers have none.
- Given the button is tapped, when S30 opens, then it is pushed on the Chi/Thu segment of the picker's kind and the form keeps all state.
- Given the user returns, then the picker reopens from the fresh ledger, with a single new category selected, none otherwise.

## Spec Change Log

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 7 findings — high 0, medium 2, low 2, false 1, maybe-false 0 (2 more merged into the medium)
- findings:
  - `[low]` `patch` doc comment of `_categoryPickerEdit` inserted between `_recordTransfer` doc and its declaration — moved above it
  - `[medium]` `patch` auto-select counted any newly pickable id (unhide, sync) — now only ids the ledger never had of that kind (`known`), `before` read from the live ledger at push time
  - `[medium]` `patch` stale `before` snapshot — same fix
  - `[low]` `patch` ledger null on return lost the auto-selection — returns `autoSelected`
  - `[low]` `patch` empty-state "Mở Danh mục" changed to reopen loop — restored one-shot push
  - `[false]` `reject` onAutoSelect on a disposed State — `context` is the form State's own, `context.mounted` is checked before
  - `[low]` `patch` auto-open path returned false after auto-select then close — helper returns `id ?? autoSelected`

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `flutter test <changed test files>` -- expected: pass
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `dart run tool/check_imports.dart` -- expected: pass
- Automation (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

Summary: the owner's "Sửa Danh mục" button in the category picker of S11 (category and fee category), S31 and S32; S30 is pushed on the picker's kind (`?kind=`), the picker reopens from the fresh ledger, a single new category is chosen.

Files: `record_pickers.dart` (extraActions, onEditCategories, `pickCategoryEditable`), `record_form_screen.dart`, `template_form_screen.dart`, `recurring_form_screen.dart` (use the helper), `router.dart` (`categoriesOf`, `kind` query), `categories_screen.dart` (`initialKind`), ARB vi/en, `record_harness.dart` (brightness), `category_picker_edit_test.dart`, 6 Windows goldens (2 retaken, 4 new), `integration_test/app_test.dart` (`_categoryPickerEdit`).

Review: 6 patches applied, 1 rejected (false), 0 deferred. Follow-up review recommended: false.

Verification: `flutter analyze` clean; `check_imports` OK; `dart format` clean; tests in `test/presentation/record|templates|recurring|categories` pass. Automation (`integration_test`) deferred to epic QA; Linux goldens at epic QA.

Residual risks: the integration flow is checked with analyze only; S32 has no widget test of its own (shares the helper with S31).
