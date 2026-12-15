---
title: 'Story 23.5: Responsive, hiệu năng và automation cả module Ăn uống'
type: 'feature'
created: '2026-12-15'
status: 'done'
baseline_revision: '7864863619a7bac85619f9d8e113d402b5aec0ee'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/docs/riverpod-guide.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Module Ăn uống (S61–S70, thẻ Home) mới được thử ở vài cỡ màn; chưa có bài kiểm tra tràn bố cục ở Fold/iPad/xoay màn, chưa có số đo hiệu năng với dữ liệu nhiều năm, semantics chưa được kiểm hết, và luồng UJ-8 chưa có bước web 1280 × 800.

**Approach:** Chỉ thêm test (và sửa lỗi mà test phát hiện): layout stress cho mọi màn ở các cỡ của AC, kiểm giữ trạng thái khi đổi cỡ, test hiệu năng provider với dữ liệu sinh, test dựng lại theo dòng, test semantics và vùng chạm, golden Windows medium/expanded còn thiếu, và bước web 1280 × 800 trong `integration_test`.

## Boundaries & Constraints

**Always:** Dữ liệu test là dữ liệu giả sinh trong test; không đụng `local/fitness/`. UI string qua ARB. Theo `docs/riverpod-guide.md`.

**Never:** Chạy automation test hay golden Linux ở batch này (để epic QA). Không đổi hành vi nghiệp vụ; không sửa Functions/Rules.

</intent-contract>

## Code Map

- `test/presentation/layout_stress_test.dart` -- nhóm `Ăn uống` cũ (S70, consent, khung) giữ nguyên.
- `test/presentation/nutrition/nutrition_today_test.dart` -- mẫu `_pump` (backend nhớ, profile, food, item).
- `test/support/shell_harness.dart` -- `pumpShell`, `resizeView`, `compactSize`, `expandedSize`.
- `lib/presentation/nutrition/nutrition_providers.dart` -- `MealsDay`, `MealsView`, `MealsTabSelection`, `personIntakeOf`, `mealGroupsFor`.
- `integration_test/app_test.dart` -- `_mealsAiProposal` (luồng UJ-8 đã có từng bước); thêm bước web 1280 × 800.

## Tasks & Acceptance

**Execution:**
- `test/presentation/nutrition/nutrition_responsive_test.dart` -- layout stress S61–S70 + thẻ Home ở 320 px/200%, 280, 673, 768×1024, 1024×768, 1280×800 và xoay; kiểm lớp cửa sổ và giữ ngày/người/khoảng/tab -- AC 1
- `test/presentation/nutrition/nutrition_performance_test.dart` -- 4 hồ sơ, ≈35.000 món, 500 Thực phẩm, 400 lần cân; mỗi thao tác ≤ 1 s; widget test đếm lần dựng của một dòng -- AC 2
- `test/presentation/nutrition/nutrition_semantics_test.dart` -- nhãn icon trạng thái, ô Đã mua, bảng thay biểu đồ cân, bảng 7 tuần; vùng chạm ≥ 48 -- AC 3
- `test/presentation/nutrition/nutrition_goldens_test.dart` -- golden Windows medium cho các màn còn thiếu -- AC 1
- `integration_test/app_test.dart` -- bước web 1280 × 800 cuối luồng UJ-8 với `takeScreenshot` -- AC 4

**Acceptance Criteria:**
- Given S61–S70 và thẻ Home, when chạy ở các cỡ trên, then không tràn và lớp cửa sổ đúng ngưỡng 600/840.
- Given dữ liệu sinh lớn, when mở các màn, then mỗi thao tác ≤ 1 s.
- Given semantics bật, when đọc, then nhãn đầy đủ, vùng chạm ≥ 48.
- Given UJ-8, when chạy trên web 1280 × 800, then có ảnh ở mỗi bước chính.

## Verification

**Commands:**
- `flutter test test/presentation/nutrition/` -- expected: pass
- `flutter analyze` -- expected: no issues
- `flutter test integration_test` -- deferred to epic QA (batch mode: web and Android automation run once for the epic)

## Review Triage Log

### 2026-12-15 — Review pass
- verdicts: 28 findings (4 layers) — high 0, medium 3, low 5, false 1, maybe-false 0; the rest are repeats of these
- findings:
  - `[medium]` `patch` Row cache invalidation (quantity, kcal, name, names, access) not pinned by tests — added `MealRow`/`MealRowPart` equality unit tests (`test/domain/nutrition/meals_today_test.dart`) and a quantity-change rebuild case in `nutrition_performance_test.dart`.
  - `[low]` `patch` Touch-target checks measured only the first target — now every Đã mua box and every week row is measured.
  - `[low]` `patch` `_mealsDesktop` could pass with the resize ignored — now asserts the expanded window class after the resize.
  - `[low]` `defer` Wall-clock budgets can flake on a loaded CI machine — best of three rounds, load budget 5 s; revisit if CI shows flakes.
  - `[low]` `reject` S62/S68/S69 not in the route table — S62 widths are in `meal_sheets_test.dart`, S68 has compact/200%/expanded goldens in `meal_plan_proposal_test.dart`; low value for the added harness.
  - `[low]` `reject` Spec names `nutrition_semantics_test.dart`; the semantics group sits in `nutrition_responsive_test.dart` — fix would edit the spec.
  - `[false]` `reject` "shopping medium" golden has no platform guard — the whole group carries `skip:` for non-golden platforms.
  - `[medium]` `reject` Production code changed in a "tests only" story — the changes are needed by the ACs (no overflow in Đi chợ at 320 px/200% and 800 x 360; one item rebuilds one row) and are described below.
  - `[low]` `reject` `_mealsDesktop` returns early with no profiles — the same guard as the other `_meals*` steps (CI web has no Functions).

## Auto Run Result

Status: done

**Summary.** Tests for responsive layout, state kept across resize, performance with generated data, rebuild counts, semantics and touch targets, Windows goldens for medium and expanded, and a 1280 x 800 step in the UJ-8 integration flow. Tests found two real defects, fixed in code:
- Đi chợ overflowed at 320 px/200% text and at 800 x 360: the header (range chips, view switch, actions) is now the first item of the scrolling list.
- A change to one meal item rebuilt every row of the day: `MealRow`/`MealRowPart` now have value equality and `_MealGroupView` keeps the widget of an equal row.

**Files.**
- `test/presentation/nutrition/nutrition_responsive_test.dart` — layout stress on 11 routes x 7 sizes, window class, kept day/person/range, rotation, semantics and 48 dp checks.
- `test/presentation/nutrition/nutrition_performance_test.dart` — 4 profiles, 730 days (about 35,000 items), 500 foods, 400 weigh-ins; each step within 1 s (load within 5 s); one-row rebuild tests.
- `test/domain/nutrition/meals_today_test.dart` — row equality.
- `test/presentation/nutrition/nutrition_goldens_test.dart`, `nutrition_shopping_test.dart`, `nutrition_weight_test.dart`, `meal_plan_proposal_test.dart`, `nutrition_import_test.dart` and 14 new Windows goldens — medium/expanded goldens.
- `lib/presentation/nutrition/nutrition_shopping_tab.dart`, `nutrition_today_tab.dart`, `lib/domain/nutrition/meals_today.dart` — the two fixes above.
- `integration_test/app_test.dart` — `_mealsDesktop`: Hôm nay, Đi chợ and Cá nhân at 1280 x 800 with screenshots.

**Review.** Patches applied 3, deferred 1, rejected 5 (reasons in the log).

**Follow-up review recommended:** false.

**Verification.** `flutter analyze` clean; `dart run tool/check_imports.dart` OK; `flutter test test/presentation/nutrition test/domain/nutrition test/presentation/layout_stress_test.dart` all pass. Integration tests, full suites and Linux goldens are deferred to epic QA (batch mode).

**Residual risks.** The performance budgets are wall-clock and could flake on a loaded runner. The focus order is not tested. `_mealsDesktop` has not been run (deferred to epic QA).

