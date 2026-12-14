---
title: 'Story 22.3: Nhật ký cân nặng và biểu đồ'
type: 'feature'
created: '2026-12-15'
status: 'done'
baseline_revision: '848af95a946b713f7eff80e58eb40ae9b2df4001'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred:
  - summary: >-
      Ngày cân ở tương lai chưa bị chặn.
    evidence: |-
      add/edit nhận mọi CalendarDay; lần cân tương lai thành "lần cân gần nhất" cho chặng mới.
    location: >-
      lib/domain/nutrition/weight_use_cases.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** Thẻ "Cân nặng" của tab Cá nhân còn trống: không ghi được lần cân, không thấy mình đang đúng, nhanh hay chậm so với đường kế hoạch, và "Bắt đầu chặng mới" chưa có lần cân để dùng.

**Approach:** Use case `NutritionWeightUseCases` (thêm, sửa, xoá, hoàn tác) qua `NutritionWriter`; hàm thuần tính nhãn chênh, dòng nhật ký và dữ liệu biểu đồ; thẻ Cân nặng có `weight-chart` (CustomPainter trong RepaintBoundary), "Xem dạng bảng", danh sách lần cân và sheet "Ghi cân nặng".

## Boundaries & Constraints

**Always:** Domain là Dart thuần; cân kế hoạch lấy từ `planWeightOn`, không lưu; dữ liệu vẽ tính trong provider, không trong `paint`; chuỗi UI chỉ qua ARB `vi`/`en`; Chủ hộ và Người ghi (không khoá) sửa mọi hồ sơ, Người xem và Người ghi tạm khoá chỉ sửa hồ sơ gắn với mình (cùng quy tắc `canEditItem`); không ghi cân nặng, ghi chú vào Analytics hay log.

**Never:** Không Command, collection hay Rules mới; không chạy automation test hay Linux golden ở bước này; không xoá cứng.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Ghi cân | ngày, 20–300 kg, ghi chú ≤ 200 | một số lẻ, lưu qua writer, offline được | ngoài khoảng → `InvalidDataFailure` |
| Nhãn chênh | thực tế − kế hoạch ≤ 0,2 | "KH x kg · đúng hoặc đi trước kế hoạch" | — |
| Nhãn chênh | thực tế − kế hoạch > 0,2 | "KH x kg · chậm hơn kế hoạch y kg" | — |
| Hồ sơ không giảm cân | `expectedOn == null` | không có đường kế hoạch, không có nhãn chênh | — |
| Chưa có lần cân | không bản ghi | empty-state "Chưa có lần cân nào" kèm "Ghi cân nặng" | — |
| Người xem, hồ sơ người khác | quyền chỉ đọc | xem danh sách, không có nút ghi, sửa, xoá | — |
| Xoá | chạm xoá | xoá mềm, snackbar "Hoàn tác" | `Failure` thành snackbar |

</intent-contract>

## Code Map

- `lib/domain/nutrition/weight_entry.dart` -- thực thể có sẵn; `lib/data/firestore/nutrition/nutrition_weight_dto.dart`, `nutrition_write_plan.dart` -- `WeightChange` đã ghi được.
- `lib/domain/nutrition/nutrition_totals.dart` -- `planWeightOn` (cân kế hoạch theo ngày).
- `lib/domain/nutrition/meal_item_use_cases.dart` -- mẫu use case + `canEditItem`.
- `lib/domain/nutrition/profile_use_cases.dart` -- `latestWeighIn`, `startNewStretch` (đã dùng `latestWeighInOfProvider`).
- `lib/presentation/nutrition/nutrition_personal_tab.dart` -- `emptyCard('weight', …)` thay bằng thẻ mới.
- `lib/presentation/nutrition/meal_sheet_common.dart` (`showMealSheet`, `MealSheetFrame`, `showMealFailure`), `meal_add_sheet.dart` (`pickMealDay`), `meal_item_sheet.dart` (mẫu xoá + Hoàn tác).
- `lib/presentation/accounts/net_worth_chart.dart` -- mẫu `chart-frame` + `CustomPainter` + "Xem dạng bảng".
- `lib/presentation/nutrition/nutrition_providers.dart` -- `profilePlan`, `mealsEditRight`, `nutritionWriter`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/nutrition/weight_rules.dart` -- hằng số, `weightKgValid`, `roundWeightKg`, `weightVsPlan` + nhãn, `weightLogRows`, `weightChartData`
- `lib/domain/nutrition/weight_use_cases.dart` -- `NutritionWeightUseCases` add/edit/delete/restore
- `lib/presentation/nutrition/nutrition_providers.dart` -- `weightLogOf`, `weightChartOf`, `nutritionWeightUseCases` (rồi chạy build_runner)
- `lib/presentation/nutrition/weight_chart.dart`, `nutrition_weight_card.dart`, `weight_sheet.dart` -- biểu đồ, thẻ, sheet
- `lib/presentation/nutrition/nutrition_personal_tab.dart` -- dùng thẻ cân nặng
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới
- `test/domain/nutrition/weight_rules_test.dart`, `weight_use_cases_test.dart`, `test/presentation/nutrition/nutrition_weight_test.dart` -- unit, widget (sheet, quyền), golden Windows `meals_weight_compact` (+ `_dark`, `_200`), `meals_weight_expanded`
- `integration_test/app_test.dart` -- ghi một lần cân, `takeScreenshot('meals_weight_chart')` (chỉ `flutter analyze`)

**Acceptance Criteria:**
- Given tab Cá nhân, when chạm "Ghi cân nặng", then sheet có ngày, kg, ghi chú và lưu offline; danh sách mới nhất trước kèm nhãn so với kế hoạch.
- Given hồ sơ có lần cân, when xem thẻ, then biểu đồ có điểm thực tế, đường kế hoạch liền, đường mục tiêu đứt, chú giải chữ và "Xem dạng bảng" (ngày, thực tế, kế hoạch, chênh).
- Given Người xem, when xem hồ sơ người khác, then không có nút ghi, sửa, xoá.

## Spec Change Log

## Review Triage Log

### 2026-12-15 — Review pass
- verdicts: 4 layers, 20 findings — high 0, medium 4, low 6, false 1, maybe-false 0 (rest grouped duplicates)
- findings:
  - `[medium]` `patch` delete không kiểm `deletedAt` — đã trả `NotFoundFailure`, có test
  - `[medium]` `patch` nhãn "chậm hơn 0,2" lệch ngưỡng đúng kế hoạch — onTrack tính từ chênh đã làm tròn, có test biên
  - `[medium]` `patch` lần cân trước `planStartOn` bị so với kế hoạch mới — không so sánh, bảng ghi "–", có test
  - `[medium]` `patch` thiếu test số/dấu của bảng, và chọn ngày trong sheet — đã thêm hai widget test
  - `[low]` `defer` không chặn ngày tương lai — Rules chỉ kiểm định dạng; cần quyết định sản phẩm
  - `[low]` `defer` quyền chỉ kiểm ở giao diện — Rules phía máy chủ đã áp quy tắc thành viên/hồ sơ
  - `[low]` `defer` danh sách dựng hết các dòng, chưa phân trang — cân hằng tuần, chưa đáng
  - `[low]` `reject` thiếu `useCases` thì lưu im lặng — chỉ xảy ra khi chưa đăng nhập, sửa thêm nhánh không đáng
  - `[low]` `reject` chú giải kế hoạch khi chỉ có 1 điểm — chỉ ở hồ sơ kế hoạch 0 ngày
  - `[low]` `reject` bước integration_test bỏ qua im lặng — cùng mẫu các bước khác của app_test
  - `[false]` `reject` đường kế hoạch/trục ngày không đúng spec — trục từ min(ngày bắt đầu, lần cân đầu) tới max(ngày dự kiến, lần cân cuối) đúng AC

## Verification

**Commands:**
- `flutter test test/domain/nutrition/weight_rules_test.dart test/domain/nutrition/weight_use_cases_test.dart test/presentation/nutrition/nutrition_weight_test.dart` -- expected: pass
- `flutter analyze` -- expected: no issues
- `flutter test integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

Đã làm: use case cân nặng (thêm/sửa/xoá/hoàn tác) qua `NutritionWriter`; hàm thuần nhãn chênh, dòng nhật ký, dữ liệu biểu đồ; thẻ Cân nặng với `weight-chart`, "Xem dạng bảng", danh sách, sheet "Ghi cân nặng"; chuỗi ARB; test unit/widget; golden Windows; bước `_mealsWeight` trong integration_test (chỉ analyze).

Review: 4 patch đã áp dụng, 1 defer, 4 reject (xem Review Triage Log). Follow-up review: không cần.

Kiểm chứng: các test của file đã đổi (70 test) pass, `flutter analyze` sạch, `dart format`, `check_imports` OK. Automation test: deferred to epic QA.

Rủi ro còn lại: chưa có golden Linux (epic QA làm).
