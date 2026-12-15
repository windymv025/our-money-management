---
title: 'Story 23.1: Công cụ MCP đọc dữ liệu Ăn uống'
type: 'feature'
created: '2026-12-15'
status: 'done'
baseline_revision: '390c086c5f2e313a566da08ea13b380caf06d014'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** AI của Thành viên (Claude qua MCP) chưa đọc được Thực phẩm, hồ sơ với mục tiêu đã tính và thực đơn của Hộ, nên không gợi ý thực đơn đúng mục tiêu.

**Approach:** Thêm bản TypeScript của `energyPlan`, `itemNutrients`, `dayTotals` (kiểm bằng cùng file vector với Dart), ba công cụ đọc `list_foods`, `list_meal_profiles`, `list_meal_plan` vào máy chủ MCP của Epic 14, chỉ đăng ký khi `settings/nutrition.enabled` và `ai_enabled` đều bật; S70 có công tắc "Cho AI đọc và đề xuất thực đơn" cho Chủ hộ.

## Boundaries & Constraints

**Always:** Mọi Vai trò đọc được; phạm vi `ledger:read`; log chỉ có công cụ, số dòng, kết quả (AD-15); dùng lại cổng AD-26 (token, tần suất, kiểm Thành viên); Rules sẵn có đã cho `ai_enabled` (chỉ Chủ hộ).

**Never:** Không Function HTTP mới, không secret mới, không gọi mô hình AI; không ghi gì từ công cụ đọc; không công cụ `propose_meal_plan` (Story 23.2); không log hay trả tên món vào log.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Cả hai cờ bật | Mọi Vai trò | Ba công cụ có trong danh sách và trả dữ liệu | — |
| `enabled` hoặc `ai_enabled` tắt | Gọi công cụ | Công cụ không được đăng ký; gọi thẳng là lỗi MCP | Lỗi "tool not found" của SDK |
| Khoảng > 31 ngày, ngày sai, `to` < `from` | `list_meal_plan` | Lỗi rõ ràng | `McpToolInputError` |
| Hồ sơ không có hoặc đã xoá | `list_meal_plan(profile_id)` | Lỗi | `McpToolInputError` |
| Món của hồ sơ đã xoá, món đã xoá | `list_meal_plan` | Bị bỏ; món trỏ Thực phẩm đã xoá vẫn tính kcal | — |
| Thành viên đã rời; Hộ khác | Gọi | Bị từ chối ở bước xác thực; không lộ dữ liệu Hộ khác | 401/403 |

</intent-contract>

## Code Map

- `functions/src/nutrition/energy_plan.ts` -- bản TS của `energyPlan`, `dayStatus`, `planWeightOn`, `itemNutrients`, `dayTotals` (khớp `lib/domain/nutrition/energy_plan.dart`, `nutrition_totals.dart`).
- `functions/src/nutrition/nutrition_tools.ts` -- đọc Firestore bằng Admin SDK: `nutritionAiEnabled`, `listFoods`, `listMealProfiles`, `listMealPlan`.
- `functions/src/mcp/server.ts` -- `createMcpServer` thành async, đăng ký ba công cụ khi cả hai cờ bật; `handler.ts` chờ nó.
- `firestore.indexes.json` -- chỉ mục `nutrition_plan_items (profile_id, occurred_on)`.
- `lib/domain/nutrition/{nutrition_repository,enable_nutrition}.dart`, `lib/data/firestore/nutrition/firestore_nutrition_backend.dart`, `lib/data/memory/memory_nutrition.dart` -- `setAiEnabled` / `setNutritionAi`.
- `lib/presentation/nutrition/nutrition_settings_screen.dart`, `nutrition_providers.dart`, ARB `vi`/`en` -- nhóm công tắc AI trên S70, lối sang S41.
- `docs/mcp.md` -- mục công cụ Ăn uống.

## Tasks & Acceptance

**Execution:**
- `functions/src/nutrition/energy_plan.ts` -- thêm hàm thuần TS -- AD-35/36.
- `functions/src/nutrition/nutrition_tools.ts`, `functions/src/mcp/server.ts`, `functions/src/mcp/handler.ts` -- ba công cụ đọc sau cổng cờ -- FR-79.
- `firestore.indexes.json` -- chỉ mục `list_meal_plan`.
- `lib/...` (như Code Map) -- công tắc AI trên S70 -- UX-DR525.
- `functions/test/energy_plan.test.ts`, `functions/test/mcp_nutrition.test.ts`, `test/domain/nutrition/enable_nutrition_test.dart`, `test/presentation/nutrition/meals_enable_test.dart` -- test mọi hàng ma trận.
- `docs/mcp.md` -- tài liệu.

**Acceptance Criteria:**
- Given file vector của Story 21.1, when chạy `node --test`, then bản TS khớp Dart trên mọi vector (1e-6).
- Given S70 của Chủ hộ, when bật công tắc AI, then ghi `settings/nutrition.ai_enabled: true`; khi kết nối AI của Hộ tắt, công tắc tắt và có lối sang S41; người khác chỉ đọc.
- Given hai cờ bật, when gọi ba công cụ, then trả đúng dữ liệu; cờ tắt thì không có công cụ; log không có tên món hay số liệu.

## Spec Change Log

## Review Triage Log

### 2026-12-15 — Review pass
- verdicts: ~34 findings (4 layers) — high 0, medium 4, low 6, false 6, maybe-false 2
- findings:
  - `[medium]` `[patch]` Ngày `plan_start_on` không có thật hoặc `plan_weeks` lớn làm `energyPlan` ném lỗi, hỏng cả `list_meal_profiles` — thêm `isDay` và giới hạn tuần; đã sửa.
  - `[medium]` `[patch]` Trần 2000 món đếm cả món đã xoá — bỏ `limit`, đếm món còn sống; đã sửa.
  - `[medium]` `[patch]` Lỗi đọc cờ làm hỏng cả công cụ sổ — `nutritionAiEnabled(...).catch(() => false)`; đã sửa.
  - `[medium]` `[patch]` Không có test cho payload `nutritionAiSettingsData` — thêm test; đã sửa.
  - `[low]` `[patch]` Người xem thấy "Bật" khi kết nối AI tắt; bản nhớ ghi đè `createdBy`; doc nói "ba công cụ" — đã sửa.
  - `[maybe-false]` `[defer]` Chỉ mục (profile_id, occurred_on) không kiểm được trên Emulator — kiểm một lần gọi thật khi deploy `dev`.
  - `[low]` `[reject]` Không có test Rules mới cho `ai_enabled` — `test/rules/nutrition.test.ts` đã có; không có test cho trần 2000 / `mcp_enabled` tắt: ranh giới một dòng, đã có test `mcp_enabled` ở `mcp_server.test.ts`.
  - `[false]` `[reject]` Công tắc AI tự bật lại khi kết nối AI bật lại — theo thiết kế, cờ là quyết định của Chủ hộ và được giữ; `dayTotals`/`dayStatus` "mã chết" — AC yêu cầu; sắp xếp `localeCompare`, đọc cả bộ sưu tập hồ sơ/Thực phẩm — không ảnh hưởng đúng/sai ở quy mô Hộ.

## Auto Run Result

Status: done

- Tóm tắt: bản TS của công thức Ăn uống (khớp vector Dart), ba công cụ MCP đọc `list_foods`, `list_meal_profiles`, `list_meal_plan` chỉ đăng ký khi `enabled` và `ai_enabled` bật, chỉ mục, công tắc AI trên S70 cho Chủ hộ, tài liệu.
- Files: xem Code Map.
- Patches đã áp dụng: 5 nhóm (4 medium, 1 low); defer 1 (chỉ mục); reject như log trên.
- Verification: `npm run lint` sạch; `node --test` energy_plan, mcp_nutrition, mcp_server (66 qua); `flutter analyze` sạch; test Dart của enable_nutrition, meals_enable, payload qua. Automation `integration_test`: deferred to epic QA.
- Follow-up review: không cần (`followup_review_recommended: false`).
- Rủi ro còn lại: gọi công cụ khi cờ tắt trả lỗi "tool not found" của SDK, không phải thông điệp "Ăn uống chưa bật cho AI"; chỉ mục chưa kiểm trên môi trường thật.

## Design Notes

Gọi công cụ khi cờ tắt trả lỗi "tool not found" của SDK vì công cụ không được đăng ký (đúng "không được đăng ký" của AC); không thêm thông điệp tiếng Việt riêng.

## Verification

- `npm --prefix functions run lint` -- sạch.
- `node --test functions/test/energy_plan.test.ts functions/test/mcp_nutrition.test.ts` (trong `functions/`) -- qua.
- `flutter analyze`; `flutter test test/domain/nutrition/enable_nutrition_test.dart test/presentation/nutrition/meals_enable_test.dart` -- qua.
- Test `integration_test`: deferred to epic QA (batch).
