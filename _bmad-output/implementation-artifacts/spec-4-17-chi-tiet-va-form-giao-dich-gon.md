---
title: 'Chi tiết và form Giao dịch gọn'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '1b14940b2392326549ec331b14331d21bcdd7677'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** S12 có nút Sửa/Xoá lớn ở chân màn và dòng "Người sửa cuối"; S11 xếp Ngày giờ trước Ghi chú, Danh mục phải chạm riêng sau khi gõ số tiền, và bảng Danh mục thấp, không có ô tìm.

**Approach:** Theo `epics.md` Story 4.17 (AC là nguồn chính; UX-DR438, UX-DR439): nút icon Sửa/Xoá ở thanh trên S12 (và đầu ngăn bên ở expanded), bỏ "Người sửa cuối"; S11 đổi thứ tự trường, "Xong" của bàn phím số / Enter / Tab ở ô số tiền tự mở bảng Danh mục một lần; `picker-sheet` Danh mục cao ≥ 60%, kéo lên toàn màn, có ô tìm khi > 12 Danh mục.

## Boundaries & Constraints

**Always:** Xoá vẫn hỏi `confirm-dialog`, xoá mềm; quyền như cũ (`canChangeTransaction`, `recordTransactions`), không để khoảng trống; Đổi Quỹ riêng, Trả góp, Xem thay đổi giữ ở thân S12; key cũ giữ (`transaction-detail-edit`, `transaction-detail-delete`, `record-form-hide-keypad`, `category-picker-*`); chuỗi UI qua ARB `vi`/`en`; không có cài đặt tự mở; không tự mở khi `MediaQuery.accessibleNavigation`.

**Never:** Không nút Sao chép (Story 11.1 chưa có); không token màu/typography mới; không chạy automation test, golden Linux hay full suite; không đổi hành vi chạm hàng.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Gõ xong, Danh mục trống | Chi/Thu, mới, số > 0, "Xong" hoặc Enter/Tab | bảng Danh mục tự mở, chọn xong tiêu điểm tới trường trống kế tiếp, không còn thì "Lưu"; đóng không chọn → tiêu điểm về ô Danh mục | — |
| Không tự mở | có Danh mục, Chuyển khoản, số trống/0/lỗi, đã chạm trường khác, `accessibleNavigation`, đã mở một lần | "Xong" chỉ ẩn bàn phím; Enter lưu như cũ | — |
| S12 Người xem | — | không nút Sửa/Xoá | — |

</intent-contract>

## Code Map

- `lib/presentation/book/transaction_detail.dart` -- bỏ nút Sửa/Xoá ở chân và field "Người sửa cuối"; thêm `TransactionDetailActions` (Sửa, Xoá, logic xoá chuyển từ `_delete`)
- `lib/presentation/book/open_transaction_detail.dart` -- panel đặt `TransactionDetailActions` trước ✕
- `lib/app/router.dart:740` -- `TransactionDetailScreen` truyền `actions` vào `DestinationPage`
- `lib/presentation/record/record_form_screen.dart` -- thứ tự trường (`_buildForm`), tự mở Danh mục, "Xong"
- `lib/presentation/record/record_fields.dart` -- `RecordPickerField.focusNode`
- `lib/presentation/record/record_pickers.dart` -- `showCategoryPicker`, `CategoryPickerSheet`, `PickerSheetFrame` (cao ≥ 60%, ô tìm > 12)
- ARB `vi`/`en`; test `transaction_detail_test`, `record_edit_test`, `record_form_screen_test`, `record_pickers_test`, `layout_stress_test`, `test/support/book_harness.dart`; golden Windows; `integration_test/app_test.dart` (chỉ analyze)

## Tasks & Acceptance

**Execution:**
- `transaction_detail.dart`, `open_transaction_detail.dart`, `router.dart`, ARB -- nút icon thanh trên, bỏ field -- AC S12
- `record_form_screen.dart`, `record_fields.dart`, ARB -- thứ tự, "Xong", tự mở -- AC S11
- `record_pickers.dart`, ARB -- cao ≥ 60%, ô tìm -- AC picker
- test, golden Windows, `integration_test/app_test.dart` -- cập nhật

**Acceptance Criteria:**
- Given S12 sửa được, then thanh trên có "Sửa Giao dịch", "Xoá Giao dịch", chân màn không còn hai nút, không còn "Người sửa cuối"
- Given S11 Chi/Thu, then thứ tự số tiền → Danh mục → Tài khoản → Ghi chú → Tag → Ngày giờ; Chuyển khoản: … Ngày giờ → Phí → Tỷ giá/Số tiền đích
- Given Danh mục trống và số hợp lệ, when "Xong"/Enter/Tab, then bảng Danh mục mở một lần
- Given > 12 Danh mục, then picker có ô tìm; cao ban đầu ≥ 60%

## Spec Change Log

## Review Triage Log

## Verification

**Commands:**
- `dart format`, `flutter analyze`, `dart run tool/check_imports.dart` -- expected: pass
- `flutter test` các file đã đổi -- expected: pass
- `flutter test --update-goldens <file>` chỉ màn đã đổi (Windows)
- Android/web automation -- deferred to epic QA (`integration_test/app_test.dart` chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

- Summary: S12 có nút icon "Sửa Giao dịch" / "Xoá Giao dịch" (`TransactionDetailActions`) ở thanh trên (compact/medium, trang expanded và đầu ngăn bên trước ✕); bỏ nút lớn ở chân và dòng "Người sửa cuối"; không có nút Sao chép (chưa có Story 11.1). S11 đổi thứ tự trường (Chi/Thu: số tiền → Danh mục → Tài khoản → Ghi chú → Tag → Ngày giờ; Chuyển khoản: … Ngày giờ → Phí → Tỷ giá/Số tiền đích). "Ẩn bàn phím số" thành "Xong" ở S11; "Xong", Enter hoặc Tab ở ô số tiền tự mở bảng Danh mục một lần (không khi có Danh mục, Chuyển khoản, số 0/lỗi, đã chạm trường khác, `accessibleNavigation`); chọn xong tiêu điểm tới trường trống kế tiếp hoặc "Lưu", đóng không chọn thì về ô Danh mục. Picker Danh mục compact/medium: bảng kéo được, mở ở 60%, có ô tìm khi > 12 Danh mục.
- Files: `transaction_detail.dart`, `open_transaction_detail.dart`, `record_form_screen.dart`, `record_fields.dart` (`focusNode`), `record_pickers.dart`, `amount_input.dart` (`onTab`), ARB vi/en; test `transaction_detail_test`, `record_form_auto_category_test` (mới), `record_form_screen_test`, `record_pickers_test`, `record_transfer_test`, `layout_stress_test`; golden Windows (mới `category_picker_compact`); `integration_test/app_test.dart` (chỉ analyze).
- Review: batch mode, no per-story reviewers; the epic-level review covers the diff. Follow-up review recommended: false.
- Verification: `flutter analyze` sạch; `check_imports` OK; format không đổi; `flutter test` test/presentation/record, transaction_detail_test, layout_stress_test pass; Android/web automation deferred to epic QA; golden Linux ở bước QA.
- Residual risks: (1) kích thước picker 60% phụ thuộc tay kéo 48 px và inset thanh trạng thái, cần xem trên máy thật; (2) Tab ở ô số tiền trên web cần kiểm ở QA; (3) tiêu đề S12 ở 200% xuống dòng thay vì cắt "…" (không đổi `AppTopBar` dùng chung), nút vẫn nằm trong màn hình; (4) trên web không biết trình đọc màn hình bật hay không (giới hạn đã biết); (5) chưa kiểm trên Money Manager việc chạm hàng có mở thẳng form sửa không (ghi vào proposal, không chặn story).
