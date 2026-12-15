---
title: 'Story 23.3: Xem trước và áp dụng thực đơn AI'
type: 'feature'
created: '2026-12-15'
status: 'done'
baseline_revision: '00ee45e9'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Đề xuất `meal_plan` (Story 23.2) nằm trong vùng riêng nhưng app bỏ qua nó; Thành viên chưa xem hay áp dụng được.

**Approach:** Đọc đề xuất `meal_plan` thành `MealPlanProposal`; S42 có thẻ, S61 có dải, S68 xem trước từng ngày (hàm thuần trên món hiện có + món đề xuất − món sẽ thay) rồi Áp dụng (một batch qua `NutritionWriter`, ID UUID v5, sau đó `confirmed`) hoặc Bỏ.

## Boundaries & Constraints

**Always:** Mọi ghi qua `NutritionWriter`; ID món = UUID v5 `(proposal_id, chỉ số)`; `origin: ai`, `proposal_id`, `status: open`; `replace` chỉ xoá mềm món `open`, không phát sinh, đúng các cặp (ngày, bữa) của đề xuất, và không động tới món của chính đề xuất này (áp dụng lại không trùng); Người xem và Người ghi tạm khoá không có Áp dụng; Thực phẩm hay hồ sơ đã xoá → cảnh báo, chỉ có Bỏ; chuỗi UI qua ARB (`vi`, `en`); không log tên món, lượng, kcal.

**Never:** Không đổi Functions, Rules, hay `ProposalAction` của giao dịch (đề xuất `meal_plan` vẫn bị `aiProposalFrom` bỏ qua); "Xác nhận tất cả" bỏ qua thẻ thực đơn; không chạy automation test ở batch.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Add | Chủ hộ, đề xuất `add` | Tạo món mới, `confirmed`, "Đã thêm M món" | — |
| Replace | Ngày/bữa có món `open` | Món đó xoá mềm; món `eaten`/`skipped`/phát sinh giữ | — |
| Áp dụng lại | Món của đề xuất đã có | Không tạo trùng, không xoá món của đề xuất | — |
| Thực phẩm/hồ sơ đã xoá | Mở S68 | Dòng cảnh báo, chỉ có Bỏ | `NotFoundFailure` nếu gọi use case |
| Người xem, ghi tạm khoá | Mở S68 | Không có Áp dụng | `PermissionDeniedFailure` |

</intent-contract>

## Code Map

- `lib/domain/proposals/meal_plan_proposal.dart` -- `MealPlanProposal`, `ProposedMealItem`, `MealPlanMode`; `ProposalRepository.watchPendingMealPlans` thêm ở `ai_proposal.dart`.
- `lib/domain/nutrition/meal_plan_preview.dart` -- hàm thuần `mealPlanPreview` (kcal/protein sau khi áp dụng, món sẽ thay, cảnh báo) và `replacedItems`.
- `lib/domain/nutrition/meal_plan_proposal_use_cases.dart` -- `apply` (một batch, rồi `markConfirmed`).
- `lib/domain/core/ids.dart` -- `nutritionProposalItemId`.
- `lib/data/firestore/firestore_proposal_repository.dart` -- `mealPlanProposalFrom`, `watchPendingMealPlans`.
- `lib/presentation/nutrition/meal_plan_proposal_*.dart` -- providers, thẻ, dải, màn S68.
- `lib/presentation/proposals/proposals_screen.dart`, `lib/presentation/nutrition/meals_screen.dart`, `lib/app/router.dart` -- thẻ, dải, route `/household/meals/proposal/:id`.
- `lib/l10n/app_{vi,en}.arb` -- chuỗi.

## Tasks & Acceptance

**Execution:**
- Domain, data, presentation như Code Map.
- `test/domain/nutrition/meal_plan_*_test.dart` -- add, replace, gửi lại không trùng, món đã đánh dấu không bị thay.
- `test/presentation/nutrition/meal_plan_proposal_test.dart` -- widget S68 (cảnh báo, Người xem), thẻ, dải; golden Windows.
- `integration_test/app_test.dart` -- luồng dải → S68 → Áp dụng với `takeScreenshot` (chỉ `flutter analyze`).

**Acceptance Criteria:**
- Given đề xuất `meal_plan` chờ, when mở app, then S42 có thẻ và S61 có dải mở S68.
- Given S68, when Áp dụng, then món vào thực đơn một batch, đề xuất `confirmed`, snackbar "Đã thêm M món" + "Xem".
- Given Bỏ, then đề xuất `dismissed` sau Hoàn tác 5 giây.

## Spec Change Log

## Review Triage Log

### 2026-12-15 — Review pass
- verdicts: ~29 findings (blind hunter, edge-case hunter) — high 0, medium 1, low 4, false 0, maybe-false 0 (the rest rejected)
- findings:
  - `[medium]` `[patch]` Áp dụng lại tạo lại món AI đã bị xoá mềm (ID chỉ tìm trong món sống) — thêm `storedIds` (cả món đã xoá) cho use case, màn truyền; có test.
  - `[low]` `[patch]` `quantity` NaN/Infinity qua bộ đọc — thêm `isFinite`.
  - `[low]` `[patch]` S42 chớp trạng thái rỗng khi sổ chưa tải mà có đề xuất giao dịch — trả rỗng cho tới khi có sổ.
  - `[low]` `[patch]` Mở S68 từ liên kết sâu: sau Áp dụng/Bỏ không có gì để pop — về S61.
  - `[low]` `[reject]` Snackbar "Đã thêm M món" dùng số món của đề xuất — đúng spec (M món); áp dụng lại vẫn báo M.
  - `[low]` `[reject]` `markConfirmed` lỗi sau khi ghi — trả lỗi, áp dụng lại an toàn nhờ ID v5; không thêm luồng riêng.
  - `[low]` `[reject]` Hết hạn khi S68 đang mở, giới hạn số món/ngày trong bộ đọc, Hôm nay banner chưa đếm thực đơn, định dạng giờ cố định `en_US`, màu `expenseText`, Riverpod `select` cho hàng, test bộ đọc thêm — máy chủ đã giới hạn (23.2), spec chỉ định dải S61 và thẻ S42; không gây hại thấy được.
  - `[low]` `[reject]` Test tích hợp bỏ qua khi thiếu lệnh — cùng mẫu với các bước 21.x/22.x.

## Design Notes

`ProposalAction` giữ nguyên để luồng giao dịch không đổi; đề xuất thực đơn đi qua một đường đọc riêng trên cùng collection.

## Verification

- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart`.
- `flutter test` các file test mới (đường dẫn trong Tasks).
- `integration_test`: deferred to epic QA.

## Auto Run Result

Status: done

- Tóm tắt: đề xuất `meal_plan` đọc thành `MealPlanProposal`; S42 có thẻ, S61 có dải (dưới tab), S68 xem trước từng ngày rồi Áp dụng (một batch qua `NutritionWriter`, ID UUID v5, rồi `confirmed`) hoặc Bỏ (Hoàn tác 5 giây).
- Files: xem Code Map; thêm `meal_plan_preview.dart`, `meal_plan_proposal_use_cases.dart`, test domain và widget, 4 golden Windows, bước `_mealsAiProposal` trong `integration_test/app_test.dart`.
- Review: 4 patch (1 medium, 3 low), phần còn lại reject như log.
- Verification: `flutter analyze` sạch, `check_imports` OK, `flutter test` các file meal_plan_proposal (domain + widget), proposals, nutrition, data qua. Golden Windows cập nhật. `integration_test`: deferred to epic QA.
- Follow-up review: không cần (`followup_review_recommended: false`).
- Rủi ro còn lại: golden Linux và chạy `integration_test` ở bước QA của epic.
