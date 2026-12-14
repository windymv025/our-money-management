---
title: 'Story 22.1: Danh sách đi chợ theo khoảng bữa'
type: 'feature'
created: '2026-12-15'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Tab Đi chợ của Ăn uống còn trống; cả nhà phải cộng tay từng thực đơn để biết cần mua gì.

**Approach:** Hàm thuần `mealRange` (6 khoảng, mã bữa `YYYYMMDD`+số bữa) và `shoppingList` (gộp theo Thực phẩm, nhóm hoặc bữa) trong `domain/nutrition/`; provider dẫn xuất và tab Đi chợ (S67) với filter chip, sheet Tuỳ chọn, SegmentedControl Theo nhóm / Theo bữa.

## Boundaries & Constraints

**Always:** Domain là Dart thuần; không lưu giá trị dẫn xuất; món `skipped` và hồ sơ đã xoá không tính, Thực phẩm đã xoá vẫn tính; chuỗi UI chỉ qua ARB `vi`/`en`; icon `Symbols.*_rounded`; provider theo `docs/riverpod-guide.md`.

**Never:** Không ô "Đã mua" / Zalo (Story 22.2); không Command, collection hay Rules mới; không chạy automation test hay Linux golden ở bước này.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tối nay + Sáng·Trưa·Phụ mai | base 14/12 | 20261214-4 → 20261215-3 | — |
| Cuối tuần, base thứ Bảy | base T7 | sáng T7 → tối CN | — |
| Cuối tuần, base Chủ nhật | base CN | sáng T7 tuần sau → tối CN sau | — |
| Tuỳ chọn ngược | Đến < Từ | lỗi | `Failure` tại chỗ trong sheet |
| Khoảng không món | không món sống | danh sách rỗng | `empty-state` |

</intent-contract>

## Code Map

- `lib/domain/nutrition/meal_plan_item.dart` -- `MealType.number` (1–4), `ItemStatus.skipped` = Không ăn, `unplanned` = phát sinh.
- `lib/domain/nutrition/nutrition_food.dart` -- `unit`, `gramsPerUnit`, `group`, `sortOrder`, `shopping` (`readyMade` → Mua sẵn).
- `lib/domain/nutrition/meals_today.dart` -- mẫu `itemsByDay`, `mealGroups`; `lib/domain/nutrition/shopping_tick.dart` -- `rangeKey` (dùng cho 22.2).
- `lib/presentation/nutrition/nutrition_providers.dart` -- `mealsItemsByDay`, `mealsFoodsById`, `liveProfiles`.
- `lib/presentation/nutrition/meals_screen.dart` -- `MealsFrame` chọn nội dung theo tab; nhánh Đi chợ cần gắn `MealsShoppingTab`.
- `lib/presentation/nutrition/meal_sheet_common.dart` -- `showMealSheet`, `MealSheetFrame`; `nutrition_today_tab.dart` -- `MealItemRow`, `_Tag` (mẫu hàng và style).
- `test/presentation/nutrition/nutrition_today_test.dart` -- mẫu `_pump`, golden Windows; `integration_test/app_test.dart` -- `_mealsMark` là mẫu bước.

## Tasks & Acceptance

**Execution:**
- `lib/domain/nutrition/shopping_range.dart` -- `MealCode`, `MealRangePreset`, `mealRange`, `ShoppingRange` (`rangeKey`) -- khoảng bữa thuần
- `lib/domain/nutrition/shopping_list.dart` -- `shoppingList` + `ShoppingRow`/`ShoppingSection`/`ShoppingMealGroup` -- gộp theo Thực phẩm, nhóm, bữa
- `lib/presentation/nutrition/nutrition_providers.dart` -- provider khoảng đã chọn (preset, ngày gốc, tuỳ chọn) và `shoppingListFor` -- dẫn xuất một lần
- `lib/presentation/nutrition/nutrition_shopping_tab.dart` + `shopping_range_sheet.dart` -- tab S67 và sheet Tuỳ chọn
- `lib/presentation/nutrition/meals_screen.dart` -- gắn tab Đi chợ
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới
- `test/domain/nutrition/shopping_range_test.dart`, `shopping_list_test.dart`, `test/presentation/nutrition/nutrition_shopping_test.dart` -- unit, provider, widget, golden Windows
- `integration_test/app_test.dart` -- bước mở Đi chợ, đổi khoảng, `takeScreenshot('meals_shopping')` (chỉ `flutter analyze`)

**Acceptance Criteria:**
- Given mỗi preset và mỗi ngày trong tuần, when `mealRange`, then đúng mã đầu/cuối và khoảng ngược trả lỗi.
- Given món phát sinh, Không ăn, Thực phẩm đã xoá, hồ sơ đã xoá, when `shoppingList`, then chỉ tính đúng quy tắc epic.
- Given tab Đi chợ, when mở, then sáu chip, dòng khoảng, Theo nhóm/Theo bữa, `shopping-row`, empty-state; expanded hai cột; 320 px chữ 200% không tràn.

## Spec Change Log

## Review Triage Log

Chế độ batch: không chạy lượt review riêng cho từng story; review một lần cho cả epic. Tự rà soát: khoảng `Cả ngày mai` bắt đầu sáng ngày gốc + 1 (đọc theo nghĩa "ngày mai"); thứ tự nhóm lấy theo danh sách trong `docs/nutrition-excel-format.md`.

## Verification

**Commands:**
- `flutter test test/domain/nutrition/shopping_range_test.dart test/domain/nutrition/shopping_list_test.dart test/presentation/nutrition/nutrition_shopping_test.dart` -- expected: pass
- `flutter analyze` -- expected: no issues
- `flutter test integration_test` -- deferred to epic QA (bước `_mealsShopping` đã viết, chỉ chạy `flutter analyze`)

## Auto Run Result

Status: done

Đã làm: `mealRange`, `shoppingList`, provider khoảng/danh sách, tab Đi chợ (S67) và sheet Tuỳ chọn, chuỗi ARB vi/en, unit/widget test và golden Windows, bước integration_test (chỉ analyze).
