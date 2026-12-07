---
title: 'Story 9.3: Danh sách việc cần khai lại sau khi nhập'
type: 'feature'
created: '2026-12-08'
baseline_revision: '25e92bd13d3e265f08dc8f8a45459688f96d1d0b'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context: []
---

<intent-contract>

## Intent

**Problem:** Money Manager không xuất cài đặt thẻ, Tính vào tổng, Trả góp, Giao dịch định kỳ, Mẫu…; Chủ hộ dễ quên khai lại sau khi nhập (FR-30, UX-DR378).

**Approach:** Màn kết thúc của S35, sau một lần nhập Money Manager, liệt kê các việc cần khai lại; mục có màn đích thì có nút "Mở", mục chưa có tính năng hiện dạng chữ; mục tự đánh dấu xong khi màn đích được lưu [ASSUMPTION].

## Boundaries & Constraints

**Always:** chỉ hiện sau nhập Money Manager; mục đánh dấu tự động chỉ dựa trên số Giao dịch định kỳ, Mẫu, kế hoạch Trả góp tăng so với lúc nhập xong (không lưu giá trị suy ra); chuỗi qua ARB vi/en.

**Never:** lưu trạng thái đánh dấu lên máy chủ; thêm liên kết cho Ngân sách, Ghi chú theo ngày, ảnh (chưa có tính năng).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior |
|----------|--------------|---------------------------|
| Nhập Money Manager xong | phase `done` | danh sách 9 mục, chưa mục nào xong |
| Mục có màn đích | cài đặt thẻ, Tính vào tổng, Chuyển khoản tính như Chi, Trả góp → danh sách Tài khoản tiền (S25/S27); định kỳ → S32; Mẫu → S31 | nút "Mở" tới đúng màn |
| Mục chưa có tính năng | Ngân sách, Ghi chú theo ngày, ảnh | chỉ chữ, không nút |
| Lưu màn đích | thêm một quy tắc định kỳ / Mẫu / kế hoạch Trả góp | mục tương ứng tự đánh dấu |
| Nhập từ file Excel mẫu | source `template` | không hiện danh sách |

</intent-contract>

## Code Map

- `lib/domain/import_export/redo_checklist.dart` -- (mới) `RedoItem`, `RedoCounts`, `redoCountsOf`, `redoItemDone`.
- `lib/presentation/import_export/redo_checklist_view.dart` -- (mới) danh sách, nhãn, đường dẫn `redoItemRoute`.
- `lib/presentation/import_export/import_controller.dart` -- `redoBaseline` (đặt khi nhập xong), `redoTicked`, `toggleRedo`.
- `lib/presentation/import_export/import_screen.dart` -- chèn danh sách ở phase `done`.
- Test: `test/domain/import_export/redo_checklist_test.dart`, `test/presentation/import_export/import_screen_test.dart`.

## Tasks & Acceptance

**Acceptance Criteria:**
- Given nhập Money Manager vừa xong, when S35 hiện màn kết thúc, then có danh sách các mục, mục có màn đích có nút "Mở", mục chưa có tính năng chỉ là chữ.
- Given tick tay hoặc lưu màn đích, when xem danh sách, then mục đó đã đánh dấu.
- Luồng UJ-1 đầu cuối: để bước tự động hoá của epic QA (`bmad-qa-generate-e2e-tests`).

## Spec Change Log

## Review Triage Log

Không chạy review riêng theo story (chế độ `--batch`: epic có một lượt review).

## Design Notes

Trạng thái tick tay chỉ nằm trong bộ điều khiển (mất khi bấm "Xong" hoặc rời S35). Màn đích S25 (cài đặt thẻ…) không có tín hiệu "đã lưu" riêng theo mục, nên các mục đó chỉ tick tay.

## Verification

**Commands:**
- `flutter test test/domain/import_export test/presentation/import_export test/presentation/settings test/app` -- pass
- `flutter analyze`, `dart run tool/check_imports.dart` -- không lỗi
- Test tự động (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

**Tóm tắt:** Màn kết thúc S35 sau nhập Money Manager có danh sách việc cần khai lại (9 mục), liên kết tới S25/S27, S32, S31; mục định kỳ, Mẫu, Trả góp tự đánh dấu khi số lượng tăng; các mục còn lại tick tay.

**Rủi ro còn lại:** trạng thái tick tay không được lưu; bước UJ-1 đầu cuối chưa viết (epic QA); không có review riêng cho story này (`--batch`).
