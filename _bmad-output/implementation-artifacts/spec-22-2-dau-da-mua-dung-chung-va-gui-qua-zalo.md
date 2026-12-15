---
title: 'Story 22.2: Dấu đã mua dùng chung và gửi qua Zalo'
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

**Problem:** Người đi chợ và người ở nhà không thấy nhau đã mua gì, nên mua trùng hoặc quên món; danh sách cũng không gửi được cho người khác.

**Approach:** Ô Đã mua trên mỗi dòng Đi chợ ghi `nutrition_shopping_ticks` (ID UUID v5, qua `NutritionWriter`, offline được); "Bỏ hết dấu đã mua" ở ⋮; "Gửi danh sách" dựng chữ thuần rồi chia sẻ (không SDK Zalo, không qua máy chủ).

## Boundaries & Constraints

**Always:** Domain là Dart thuần; dấu là `bought` đảo, không xoá document; chuỗi UI chỉ qua ARB `vi`/`en`; Người xem và Người ghi tạm khoá chỉ xem; Analytics chỉ ghi số dòng, không tên món.

**Never:** Không Command, collection hay Rules mới; không SDK Zalo; không chạy automation test hay Linux golden ở bước này; mục Mua sẵn / ăn ngoài không có ô.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Chạm lần đầu | chưa có tick | tạo tick `bought: true`, ID `nutritionTickId(hid, rangeKey, foodId)` | `Failure` thành snackbar |
| Chạm lần sau | tick có sẵn | cùng document, `bought` đảo | — |
| Hai máy offline | cùng dòng | cùng một document, `edited_at` muộn hơn thắng | — |
| Bỏ hết dấu | n dòng đã mua | n bản ghi `bought: false` trong một lần ghi | không có dấu thì không ghi |
| Người xem | quyền chỉ đọc | ô tắt, "Chỉ xem", không có mục bỏ dấu | — |
| Gửi, không có bảng chia sẻ | `textSharer` trả `false` | chép vào bộ nhớ tạm, snackbar "Đã chép danh sách — dán vào Zalo" | — |

</intent-contract>

## Code Map

- `lib/domain/core/ids.dart` -- `nutritionTickId` (UUID v5, AD-7).
- `lib/domain/nutrition/shopping_tick_use_cases.dart` -- `NutritionTickUseCases.toggle` / `clearAll` qua `NutritionWriter` (`TickChange.create|update`).
- `lib/domain/nutrition/shopping_ticks.dart` -- `shoppingProgress` ("Đã mua n/m"), `boughtLast` (dòng đã mua xuống cuối nhóm).
- `lib/domain/nutrition/shopping_share_text.dart` -- `shoppingShareText` thuần, chuỗi theo ngôn ngữ truyền vào.
- `lib/presentation/nutrition/nutrition_providers.dart` -- `shoppingTicksOfRange`, `shoppingBoughtIds`, `shoppingProgressFor`, `nutritionTickUseCases`.
- `lib/presentation/nutrition/nutrition_shopping_tab.dart` -- `_TickedRow`, `ShoppingRowTile` có ô, `_ShoppingActions`, `shareShoppingList`, `clearShoppingTicks`.
- `lib/presentation/nutrition/meals_screen.dart` -- ⋮ có "Bỏ hết dấu đã mua" ở tab Đi chợ.
- `lib/app/providers.dart` -- `textSharerProvider` có sẵn (Android: share sheet, web: Web Share; `false` thì chép bộ nhớ tạm).
- `lib/services/analytics_service.dart` + `impl/firebase/` -- `logShoppingShared(rowCount)`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/core/ids.dart`, `lib/domain/nutrition/shopping_tick_use_cases.dart`, `shopping_ticks.dart`, `shopping_share_text.dart` -- ID tick, use case, tiến độ, chữ chia sẻ
- `lib/presentation/nutrition/*` -- provider, ô Đã mua, thanh tiến độ, Gửi danh sách, ⋮ bỏ dấu
- `lib/services/*analytics*` + `test/support/fake_analytics_service.dart` -- sự kiện `shopping_list_shared` chỉ có `row_count`
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới
- `test/domain/nutrition/shopping_ticks_test.dart`, `test/presentation/nutrition/nutrition_shopping_test.dart`, `test/rules/nutrition.test.ts` -- unit, widget (kể cả Người xem), golden Windows `meals_shopping_ticked_compact`, ca Rules ID khác dạng
- `integration_test/app_test.dart` -- đánh dấu hai dòng, gửi, bỏ hết dấu, `takeScreenshot('meals_shopping_ticked')` (chỉ `flutter analyze`)

**Acceptance Criteria:**
- Given tab Đi chợ, when chạm ô một dòng, then tick được ghi offline, dòng mờ gạch xuống cuối nhóm và đầu danh sách ghi "Đã mua n/m".
- Given ⋮ › Bỏ hết dấu đã mua và xác nhận, when chạy, then mọi dấu của khoảng thành `bought: false`, document còn nguyên.
- Given Gửi danh sách, when chạm, then chữ gồm tiêu đề, nhóm, ☐/☑, mục "•" và dòng cuối; chia sẻ hoặc chép bộ nhớ tạm, chạy offline.

## Spec Change Log

## Review Triage Log

Chế độ batch: không chạy lượt review riêng cho từng story; review một lần cho cả epic. Tự rà soát: ID tick dùng `_deterministicId('nutrition_tick', [hid, rangeKey, foodId])` theo mẫu các ID v5 khác; nút "Gửi danh sách" là `IconButton` có tooltip để 320 px chữ 200% không tràn; web không có Web Share thì rơi về bộ nhớ tạm ở tầng giao diện, không thêm service mới.

## Verification

**Commands:**
- `flutter test test/domain/nutrition/shopping_ticks_test.dart test/presentation/nutrition/nutrition_shopping_test.dart` -- expected: pass
- `node --test --test-concurrency=1 nutrition.test.ts` trong `test/rules/` -- expected: pass
- `flutter analyze` -- expected: no issues
- `flutter test integration_test` -- deferred to epic QA (bước trong `_mealsShopping` đã viết, chỉ chạy `flutter analyze`)

## Auto Run Result

Status: done

Đã làm: ô Đã mua dùng chung (tick UUID v5 qua `NutritionWriter`), Đã mua n/m, bỏ hết dấu, Gửi danh sách (`shoppingShareText`, `textSharer`, bộ nhớ tạm khi không có bảng chia sẻ), sự kiện Analytics chỉ có số dòng, test unit/widget/Rules, golden Windows và bước integration_test (chỉ analyze).
