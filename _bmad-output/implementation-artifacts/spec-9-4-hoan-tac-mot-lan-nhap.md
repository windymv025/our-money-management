---
title: 'Story 9.4: Hoàn tác một lần nhập'
type: 'feature'
created: '2026-12-08'
baseline_revision: 'a182b3741c508e10ac62ba737dcc329caffb2ece'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context: []
---

<intent-contract>

## Intent

**Problem:** Khi ánh xạ sai, Chủ hộ phải xoá tay hàng nghìn dòng đã nhập (AD-12, AD-25, UX-DR201).

**Approach:** S35 liệt kê các lần nhập của Hộ (suy ra từ `import_batch_id` trên Giao dịch); "Hoàn tác" xoá mềm mọi Giao dịch của lần nhập qua `LedgerWriter`, rồi đề xuất xoá Tài khoản tiền/Danh mục không còn Giao dịch nào. Nhập lại cùng file khôi phục các xác ghi.

## Boundaries & Constraints

**Always:** cần mạng; hộp thoại nêu số Giao dịch bị xoá; Chuyển khoản xoá cùng khoản phí; không lưu trạng thái lần nhập (AD-11).

**Never:** xoá cứng; tự xoá Tài khoản tiền/Danh mục không hỏi; thay đổi Rules.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior |
|----------|--------------|---------------------------|
| Hoàn tác | lần nhập còn dòng sống | mọi dòng có `deleted_at`, tiến độ, đề xuất xoá mục thừa |
| Mất mạng | trước hoặc giữa chừng | nút tắt kèm lý do / báo tình trạng và "Thử lại" |
| Nhập lại sau hoàn tác | lần nhập cũ không còn dòng sống, còn trong 30 ngày | `restore` rồi `update` sang lần nhập mới; không tính trùng |
| Dòng xoá tay | lần nhập vẫn còn dòng sống | vẫn tính trùng (dùng thùng rác) |

</intent-contract>

## Code Map

- `lib/domain/import_export/import_undo.dart` -- (mới) `importBatchesOf`, `undoneBatchesOf`, `undoImportOperations`, `importLeftoversOf`, `undoImportPlan`.
- `lib/domain/import_export/template_import.dart` -- `ImportContext.now`; dòng của lần nhập đã hoàn tác thành `restore` + `update`.
- `lib/domain/import_export/import_runner.dart` -- giai đoạn 4: `update` chạy sau khi `restore` được xác nhận.
- `lib/presentation/import_export/import_undo_controller.dart`, `import_history_view.dart`, `import_screen.dart` -- danh sách, hộp thoại, tiến độ, đề xuất xoá.
- Test: `test/domain/import_export/import_undo_test.dart`, `template_import_test.dart`, `import_runner_test.dart`, `test/presentation/import_export/import_screen_test.dart`.

## Tasks & Acceptance

**Acceptance Criteria:**
- Given S35 có các lần nhập, when chọn "Hoàn tác" và xác nhận (nêu số Giao dịch), then mọi Giao dịch mang `import_batch_id` bị xoá mềm; cần mạng; Tài khoản tiền/Danh mục không còn Giao dịch được đề xuất xoá.
- Given đã hoàn tác, when nhập lại cùng file, then các dòng được tạo lại (restore rồi update sang lần nhập mới), không bị coi là trùng.
- Test tự động (`integration_test`): để epic QA.

## Spec Change Log

## Review Triage Log

Không chạy review riêng theo story (chế độ `--batch`: epic có một lượt review).

## Design Notes

Tài khoản và Danh mục không mang dấu của lần nhập, nên đề xuất xoá là mọi mục mà Giao dịch của lần nhập đã dùng và không còn Giao dịch sống nào dùng; Chủ hộ chọn. Xoá Danh mục ghi thẳng qua `LedgerWriter` vì `DeleteCategory` đòi Danh mục thay thế khi còn Giao dịch đã xoá.

Một lần nhập "đã hoàn tác" khi có dòng đã xoá và không còn dòng sống. Dòng xoá tay của lần nhập còn sống vẫn tính trùng. Quá 30 ngày thì xác ghi không khôi phục được và dòng tính trùng. Nếu dừng giữa `restore` và `update`, dòng đã khôi phục còn mang lần nhập cũ (hoàn tác lại lần cũ được). Rules chưa giới hạn `origin: import` hay ghim `import_batch_id`; không thêm ở story này.

## Verification

**Commands:**
- `flutter test test/domain/import_export test/presentation/import_export test/presentation/settings test/app` -- pass
- `flutter analyze`, `dart run tool/check_imports.dart` -- không lỗi
- Test tự động (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

**Tóm tắt:** S35 có danh sách các lần nhập với "Hoàn tác" (xác nhận nêu số Giao dịch, tiến độ, thử lại khi mất mạng), đề xuất xoá Tài khoản tiền/Danh mục còn trống, và nhập lại sau hoàn tác khôi phục dòng cũ sang lần nhập mới.

**Rủi ro còn lại:** chưa có bước tự động hoá đầu cuối (epic QA); không có review riêng (`--batch`); chưa thử với Firestore Rules thật (test dùng bộ nhớ).
