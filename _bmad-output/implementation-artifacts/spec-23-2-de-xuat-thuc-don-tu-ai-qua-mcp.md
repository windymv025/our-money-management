---
title: 'Story 23.2: Đề xuất thực đơn từ AI qua MCP'
type: 'feature'
created: '2026-12-15'
status: 'done'
baseline_revision: 'bda908d6940726605b791e67f12f124151d796c5'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
warnings: []
deferred:
  - summary: >-
      Đếm 100 đề xuất chờ rồi ghi không nguyên tử, hai gọi song song có thể vượt giới hạn.
    evidence: |-
      Có sẵn từ Story 14.3 (`requireRoomForProposal` rồi `storeProposal`); công cụ mới dùng chung đường đó.
    location: >-
      functions/src/mcp/propose_tools.ts
    severity: low
---

<intent-contract>

## Intent

**Problem:** AI của Thành viên (Claude qua MCP) đọc được dữ liệu Ăn uống (Story 23.1) nhưng chưa gửi được thực đơn về app.

**Approach:** Thêm công cụ MCP `propose_meal_plan(profile_id, mode, items, note?)` cho Chủ hộ và Người ghi không tạm khoá, chỉ khi hai cờ Ăn uống bật. Máy chủ kiểm dữ liệu rồi tạo đúng một đề xuất `action: meal_plan` ở `private/{membership_id}/proposals/{id}`; không ghi `nutrition_plan_items`.

## Boundaries & Constraints

**Always:** Phạm vi `ledger:propose`; 1–7 ngày khác nhau, từ hôm nay (giờ Việt Nam) tới hôm nay + 30, tối đa 60 món; `profile_id`, `food_id` còn sống của Hộ; `quantity` > 0 và ≤ 10000; tính vào giới hạn 100 đề xuất chờ và tần suất AD-26; hết hạn sau 7 ngày bằng `expireProposals`; `audit_log` một dòng và log không có tên món, lượng, kcal.

**Never:** Không Function HTTP mới, không secret mới, không gọi mô hình AI; không ghi thực đơn từ công cụ; không màn xem trước (Story 23.3).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Hợp lệ | Chủ hộ hoặc Người ghi, hai cờ bật | Một đề xuất `pending`; trả id và kcal mỗi ngày so với ★ | — |
| Người xem, Người ghi tạm khoá | Gọi | Không có công cụ; gọi thẳng là lỗi | Lỗi MCP, không tạo gì |
| Cờ tắt | Gọi | Công cụ không được đăng ký | Lỗi MCP |
| Ngày ngoài khoảng, > 7 ngày, > 60 món, `quantity` sai, `meal` sai | Gọi | Lỗi rõ ràng | `McpToolInputError` |
| Thực phẩm hay hồ sơ không có, đã xoá, của Hộ khác | Gọi | Lỗi | `McpToolInputError` |
| Đủ 100 đề xuất chờ | Gọi | Lỗi | `McpToolInputError` |

</intent-contract>

## Code Map

- `functions/src/nutrition/propose_meal_plan.ts` -- `proposeMealPlan`: kiểm đầu vào, đọc hồ sơ và Thực phẩm, tóm tắt kcal mỗi ngày bằng `dayTotals` và `energyPlan` (qua `listMealProfiles`), lưu bằng `storeProposal`.
- `functions/src/mcp/propose_tools.ts` -- xuất `storeProposal`, `requireRoomForProposal`, `requireRecorder`; `action` thêm `meal_plan`.
- `functions/src/mcp/server.ts` -- `registerMealPlanProposal`, chỉ khi có quyền ghi và hai cờ bật.
- `docs/mcp.md` -- mục công cụ và ví dụ trên claude.ai.
- Bản app chưa biết `action: meal_plan` bỏ qua đề xuất (`ProposalAction.fromWire` trả `null`), nên không đổi Dart ở story này.

## Tasks & Acceptance

**Execution:**
- `functions/src/nutrition/propose_meal_plan.ts`, `functions/src/mcp/server.ts`, `functions/src/mcp/propose_tools.ts` -- công cụ mới -- FR-79, AD-36.
- `functions/test/mcp_propose_meal_plan.test.ts` -- mọi hàng ma trận, cả `add` và `replace`.
- `functions/test/expire_proposals.test.ts` -- assert hết hạn `meal_plan`.
- `test/rules/firestore.test.ts` -- proposals nhận `action: meal_plan`.
- `docs/mcp.md` -- tài liệu.

**Acceptance Criteria:**
- Given dữ liệu hợp lệ, when AI gọi `propose_meal_plan`, then đúng một đề xuất `meal_plan` `pending` được tạo, `expires_at` + 7 ngày, trả id và tóm tắt.
- Given dữ liệu sai hoặc không đủ quyền, when AI gọi, then lỗi MCP rõ ràng và không tạo gì.

## Spec Change Log

## Review Triage Log

### 2026-12-15 — Review pass
- verdicts: ~24 findings (4 layers) — high 0, medium 0, low 4, false 3, maybe-false 0 (the rest rejected as out of scope or low)
- findings:
  - `[low]` `[patch]` Không test múi giờ Việt Nam (chỉ dùng chính `vietnamToday`) — thêm test với `now` cố định; đã sửa.
  - `[low]` `[patch]` Không test giới hạn `note` của món — thêm ca 501 ký tự; đã sửa.
  - `[low]` `[patch]` `docs/mcp.md`: đoạn Ăn uống nằm trước phần "Three more tools", ví dụ xen giữa — đã dời; mục đọc nói rõ có công cụ thứ tư.
  - `[medium]` `[defer]` Đếm 100 đề xuất chờ rồi ghi không nguyên tử (hai gọi song song có thể vượt 100) — có sẵn từ Story 14.3, dùng chung đường đó; không do story này.
  - `[low]` `[reject]` Món trùng (cùng ngày, bữa, Thực phẩm), ngày trước `plan_start_on`, Thực phẩm thiếu dinh dưỡng, chuỗi rỗng — spec không yêu cầu; app kiểm lại khi áp dụng (Story 23.3).
  - `[low]` `[reject]` Đọc thừa `listMealProfiles` để lấy ★ — chỉ một Hộ nhỏ, đúng một nguồn công thức.
  - `[false]` `[reject]` Thông điệp "Không có quyền đề xuất" và cờ tắt: công cụ không được đăng ký cho vai trò đó, giống `propose_*` của Story 14.3 và AC "không được đăng ký"; `requireRecorder` vẫn chặn nếu gọi trực tiếp.
  - `[false]` `[reject]` Thiếu đổi Dart/app và Rules: Rules không đọc `action` và Dart bỏ qua `meal_plan` (`ProposalAction.fromWire` trả `null`), xem trước là Story 23.3.
  - `[false]` `[reject]` `audit_log` thiếu số ngày, số món: khuôn dòng cố định (AD-15); số món nằm ở log MCP `row_count`.

## Auto Run Result

Status: done

- Tóm tắt: công cụ MCP `propose_meal_plan` (chỉ khi hai cờ Ăn uống bật và vai trò được ghi) kiểm đầu vào rồi tạo một đề xuất `meal_plan` đang chờ, trả id và kcal mỗi ngày so với ★; tài liệu và ví dụ trên claude.ai.
- Files: xem Code Map; thêm `functions/test/mcp_propose_meal_plan.test.ts`, assert trong `expire_proposals.test.ts` và test Rules `meal_plan`.
- Review: 3 patch (low), 1 defer (đếm 100 không nguyên tử, có sẵn), phần còn lại reject như log.
- Verification: `npm run lint` sạch; `node --test` mcp_propose_meal_plan (9), expire_proposals, mcp_server, mcp_nutrition qua; Rules `firestore.test.ts` (290) qua. `integration_test`: deferred to epic QA.
- Follow-up review: không cần (`followup_review_recommended: false`).
- Rủi ro còn lại: màn xem trước và áp dụng chưa có (Story 23.3); app hiện bỏ qua đề xuất `meal_plan`.

## Design Notes

Người xem và Người ghi tạm khoá không thấy công cụ (như `propose_*` của Story 14.3), nên gọi thẳng trả lỗi "tool not found" của SDK. Dòng `audit_log` có khuôn cố định (lệnh, uid, id, kết quả); số ngày và số món nằm ở log MCP (`row_count`).

## Verification

- `npm --prefix functions run lint` -- sạch.
- `node --test test/mcp_propose_meal_plan.test.ts test/expire_proposals.test.ts test/mcp_server.test.ts test/mcp_nutrition.test.ts` (trong `functions/`) -- qua.
- `node --test --test-concurrency=1 firestore.test.ts` (trong `test/rules/`) -- qua.
- Test `integration_test`: deferred to epic QA (batch).
