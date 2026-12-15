---
title: 'Story 22.4: Thâm hụt calo và bảng 7 tuần'
type: 'feature'
created: '2026-12-15'
status: 'done'
baseline_revision: '88a2d8cbfdca6603922f701aa6fd21705c9af3f8'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred:
  - summary: >-
      Bảng rộng (medium trở lên) chưa có Semantics theo hàng.
    evidence: |-
      Ô là SizedBox riêng; thẻ compact có nhãn đọc, bảng rộng thì không.
    location: >-
      lib/presentation/nutrition/nutrition_week_table_card.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** Hai thẻ "Thâm hụt" và "Bảng tuần" của tab Cá nhân còn trống: người giảm cân chưa biết tuần này còn được ăn bao nhiêu, thâm hụt đã đạt bao nhiêu so với cần, và cả kế hoạch có đủ thâm hụt không.

**Approach:** Hàm thuần `weekTable` (và `deficitToDate`) trong `domain/nutrition/week_table.dart`; provider `weekTableOf`, `deficitOf`; thẻ Thâm hụt có cột theo tuần trong `chart-frame` và "Xem dạng bảng"; thẻ Bảng 7 tuần gập được trên compact, bảng ghim cột đầu trên medium trở lên; dòng tuần của `intake-card` lấy cùng hàng của `weekTable`.

## Boundaries & Constraints

**Always:** Domain là Dart thuần; không lưu số dẫn xuất; ngày sau hôm nay chỉ tính vào kế hoạch, không vào thực tế hay thâm hụt đạt; mục tiêu tuần = ★ × 7; thâm hụt cần = thâm hụt áp dụng × 7; chuỗi UI chỉ qua ARB `vi`/`en`; "Vượt …" là chữ `expense-text`, không tô nền; dữ liệu vẽ tính trong provider, không trong `paint`.

**Never:** Không Command, collection hay Rules mới; không chạy automation test hay Linux golden ở bước này; không đưa số cân hay kcal vào log hay Analytics.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tuần chưa có dữ liệu | không món nào tới hôm nay | thực tế 0, thâm hụt đạt 0, còn dư = mục tiêu tuần, cân TB trống | — |
| Ngày Không ăn | mọi món của ngày bị bỏ | ngày không có dữ liệu, không vào thâm hụt | — |
| Món phát sinh | `unplanned` | tính vào thực tế, không vào kế hoạch | — |
| Tuần sau ngày dự kiến | số tuần > số tuần kế hoạch | cần vẫn ×7; cân kế hoạch dừng ở cân mục tiêu | — |
| Hồ sơ không giảm cân | mục tiêu ≥ cân bắt đầu | thâm hụt cần 0, cân kế hoạch = cân bắt đầu, "Đủ thâm hụt" | — |
| Cả kế hoạch | Σ đạt so với áp dụng × số ngày | "Đủ thâm hụt" hoặc "Thiếu N kcal thâm hụt" | — |

</intent-contract>

## Code Map

- `lib/domain/nutrition/week_table.dart` -- mới: `weekTable`, `WeekRow`, `PlanDeficitTotal`, `deficitToDate`.
- `lib/domain/nutrition/meals_today.dart` -- `personIntake` lấy `weekKcal` từ hàng `weekTable` của tuần.
- `lib/domain/nutrition/nutrition_totals.dart` -- `dayTotals`, `dayStatus`, `planWeekOf` (dùng lại).
- `lib/presentation/nutrition/nutrition_providers.dart` -- `weekTableOf`, `deficitOf`.
- `lib/presentation/nutrition/nutrition_deficit_card.dart`, `nutrition_week_table_card.dart` -- hai thẻ mới; `nutrition_personal_tab.dart` dùng chúng.

## Tasks & Acceptance

**Execution:**
- `lib/domain/nutrition/week_table.dart` -- `weekTable`, `deficitToDate`
- `lib/domain/nutrition/meals_today.dart` -- dòng tuần dùng `weekTable`
- `lib/presentation/nutrition/nutrition_providers.dart` -- provider (rồi chạy build_runner)
- `lib/presentation/nutrition/nutrition_deficit_card.dart`, `nutrition_week_table_card.dart`, `nutrition_personal_tab.dart` -- thẻ
- `lib/l10n/app_vi.arb`, `app_en.arb` -- chuỗi mới
- `test/domain/nutrition/week_table_test.dart`, `test/presentation/nutrition/nutrition_week_table_test.dart` -- unit, widget, golden Windows `meals_week_table_compact` (+ `_dark`, `_200`), `meals_week_table_medium`, `meals_personal_expanded`; cập nhật `meals_weight_*`
- `integration_test/app_test.dart` -- bước `_mealsDeficit` với `takeScreenshot` ("meals_deficit", "meals_week_table") (chỉ `flutter analyze`)

**Acceptance Criteria:**
- Given S65 của một hồ sơ, when cuộn xuống dưới thẻ Cân nặng, then thẻ Thâm hụt có luỹ kế đạt / cần tới hôm nay, ước đã giảm (kg), cột theo tuần và "Xem dạng bảng".
- Given thẻ Bảng 7 tuần, when compact, then thẻ tuần gập được; medium trở lên là bảng cột đầu ghim cuộn ngang, hàng cuối "Cả kế hoạch", ‹ › đổi 7 tuần.
- Given tab Hôm nay, when xem dòng tuần của `intake-card`, then số khớp hàng tuần của `weekTable`.

## Spec Change Log

## Review Triage Log

### 2026-12-15 — Review pass
- verdicts: 4 layers, ~27 findings (grouped duplicates) — high 0, medium 3, low 7, false 2, maybe-false 0
- findings:
  - `[medium]` `patch` tuần của intake-card đổi nghĩa khi xem ngày khác hôm nay — chủ ý (cùng hàng weekTable); thêm hai test ngày quá khứ và tương lai, đổi tên test cũ
  - `[medium]` `patch` luỹ kế đạt của thẻ Thâm hụt cộng cả tuần sau kế hoạch — giới hạn ở số tuần kế hoạch, có test
  - `[medium]` `patch` trang và tuần đang mở giữ lại khi đổi người — thẻ có key theo người
  - `[low]` `patch` bước integration_test ghi chú sai và thiếu kiểm tuần 1 — sửa chú thích, thêm kiểm
  - `[low]` `reject` personIntake duyệt cả kế hoạch — vài chục tra cứu map, không đáng thêm tham số
  - `[low]` `reject` protein TB chia 7 — đúng spec (tổng / 7)
  - `[low]` `reject` cột âm không vẽ, 'Ước đã giảm' âm — số thật, hiếm; thêm nhánh không đáng
  - `[low]` `defer` bảng rộng chưa có Semantics theo hàng — cần thiết kế lại ô
  - `[low]` `reject` chuỗi nối trong code, chính tả Luỹ kế, kiểu == tay — theo spec/quy ước hiện có
  - `[false]` `reject` planDays không chia hết 7 — days = planWeeks × 7 luôn chia hết
  - `[false]` `reject` enough làm tròn lệch missing — chữ 'Thiếu N' cũng làm tròn cùng cách
  - `[low]` `reject` thiếu unit test provider riêng, tích hợp mỏng, chart-frame — provider chạy qua widget test; integration chỉ analyze theo batch

## Design Notes

- `weekTable` nhận `byDay` (kết quả `itemsByDay`) thay vì danh sách món và thêm `today`, vì "ngày có dữ liệu" chỉ tới hôm nay; kế hoạch tính từ `energyPlan(profile)` bên trong.
- "Cả kế hoạch": thâm hụt đạt cộng mọi tuần của kế hoạch tới hôm nay, so với thâm hụt áp dụng × số ngày kế hoạch.
- Thẻ Thâm hụt: cần tới hôm nay = áp dụng × số ngày từ ngày bắt đầu tới hôm nay (tối đa số ngày kế hoạch).

## Verification

**Commands:**
- `flutter test test/domain/nutrition test/presentation/nutrition` -- expected: pass
- `flutter analyze` -- expected: no issues
- `flutter test integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

Đã làm: `weekTable`/`deficitToDate` thuần; provider `weekTableOf`, `deficitOf`; thẻ Thâm hụt (cột đạt/cần theo tuần, Xem dạng bảng) và Bảng 7 tuần (thẻ gập trên compact, bảng ghim cột trên medium+, ‹ ›, hàng Cả kế hoạch); dòng tuần của intake-card dùng `weekTable`; chuỗi ARB; test unit/widget; golden Windows; bước `_mealsDeficit` (chỉ analyze).

Review: 4 patch đã áp dụng, 1 defer (Semantics bảng rộng), còn lại reject (xem Review Triage Log). Follow-up review: không cần.

Kiểm chứng: test/domain/nutrition và test/presentation/nutrition (560 test) pass, flutter analyze sạch, format, check_imports OK. Automation test: deferred to epic QA.

Rủi ro còn lại: chưa có golden Linux (epic QA làm); số kcal ở dòng tuần của Hôm nay nay tính tới hôm nay chứ không tới ngày đang xem.
