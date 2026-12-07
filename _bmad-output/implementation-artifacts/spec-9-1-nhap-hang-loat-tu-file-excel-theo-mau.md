---
title: 'Story 9.1: Nhập hàng loạt từ file Excel theo mẫu'
type: 'feature'
created: '2026-12-08'
baseline_revision: 'deabd7cdcf2296e61b813d2ff11329601f0e5b71'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['oversized']
deferred:
  - summary: >-
      Lần ghi chờ máy chủ xác nhận chỉ dừng khi connectivity báo mất mạng; nếu máy chủ không với tới được mà thiết bị vẫn báo có mạng, màn hình có thể đứng ở "Đang nhập".
    evidence: |-
      maybe-false (nếu đúng: medium). `ImportRunner._confirm` đợi `batch.confirmed` hoặc `isOnline()` false, không có hạn chót. Xác minh: ngắt Emulator giữa lúc nhập trên Android/web, xem màn hình có chuyển sang "Thử lại".
    location: >-
      lib/domain/import_export/import_runner.dart
    severity: medium (unverified)
  - summary: >-
      Rules không giới hạn `origin: import` cho Chủ hộ và không ghim `import_batch_id` bất biến khi sửa.
    evidence: |-
      Spec chỉ yêu cầu mục Nhập hiện cho Chủ hộ [ASSUMPTION]; Rules đã cho phép `origin: import` từ trước. Thêm luật thì cần test Rules riêng, thuộc Story 9.4 (hoàn tác một lần nhập).
    location: >-
      firestore.rules
    severity: low
  - summary: >-
      Chưa có test widget cho "Thử lại" sau khi dừng giữa chừng (controller `start` từ pha interrupted/failed).
    evidence: |-
      Runner (dừng offline/failed) và planner (bỏ dòng đã ghi) có test đơn vị; ghép lại ở controller chưa có test. Bước tự động hoá của epic QA nên thêm một ca ngắt mạng.
    location: >-
      lib/presentation/import_export/import_controller.dart
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Chủ hộ chưa có cách đưa Giao dịch từ nguồn bất kỳ vào Hộ mà không ghi tay từng dòng (FR-57, AD-15, AD-25, UX-DR252, UX-DR267, UX-DR338, UX-DR351).

**Approach:** Cài đặt › Nhập (S35, chỉ Chủ hộ): tải file mẫu `.xlsx` (đúng 14 cột đầu của file xuất ở Story 5.1, kèm phiên bản mẫu), chọn file đã điền, đọc trên máy, xem trước, rồi ghi qua `LedgerWriter` với ID UUID v5 `(hid, nguồn, dấu vân tay dòng)` và `import_batch_id`.

## Boundaries & Constraints

**Always:** file không rời máy; không ghi gì trước khi xác nhận; cần mạng để nhập; nhập lại cùng file hoặc chạy tiếp sau khi dừng không tạo trùng; chỉ khớp Tài khoản tiền mà người nhập xem được; Chuyển khoản bỏ cột Danh mục; số tiền đọc dạng thập phân, không qua `double`.

**Never:** nguồn Money Manager (Story 9.2), hoàn tác một lần nhập, danh sách việc cần khai lại (các story sau của Epic 9); không gửi file lên máy chủ; không thêm cột Quỹ.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Dòng hợp lệ | Chi/Thu/Chuyển khoản đủ cột | Giao dịch `origin: import`, `import_batch_id`, ID cố định | — |
| Tên chưa có | Tài khoản hoặc Danh mục mới | Đề xuất tạo mới, hoặc ánh xạ tới mục có sẵn | — |
| Nhập lại | ID dòng đã có trong Hộ | Bỏ qua, đếm "dòng trùng" | — |
| Dòng lỗi | ngày, giờ, loại, số tiền, tiền tệ, thiếu Tài khoản/Danh mục, tỷ giá | Liệt kê dòng kèm lý do, không ghi | — |
| File sai | không phải `.xlsx`, thiếu cột bắt buộc, mẫu mới hơn | "File không đúng định dạng Excel theo mẫu" kèm tải file mẫu | — |
| Mất mạng | Trước hoặc giữa lúc ghi | Nút Nhập tắt kèm lý do; giữa chừng báo tình trạng, "Thử lại" chạy tiếp | không trùng |

</intent-contract>

## Code Map

- `lib/domain/import_export/xlsx_reader.dart` -- đọc `.xlsx` (archive + xml): chuỗi dùng chung, inline, số dạng chuỗi, nhận diện ô ngày theo style.
- `lib/domain/import_export/import_template.dart` -- cột và file mẫu, `importTemplateVersion`.
- `lib/domain/import_export/template_import.dart` -- `parseTemplate` (cột theo tên, vi/en), `planTemplateImport` (khớp tên, ánh xạ, ID `importRowId`, phí chuyển khoản, tỷ giá qua `transferRatesOf`).
- `lib/domain/import_export/import_runner.dart` -- ghi theo khối, tài khoản và danh mục ghi trước, chờ máy chủ xác nhận từng khối, mất mạng thì dừng.
- `lib/domain/transactions/transaction.dart`, `lib/data/firestore/ledger_writer/transaction_dto.dart` -- trường `importBatchId` (`import_batch_id`).
- `lib/services/import_file_picker.dart`, `lib/services/impl/file_picker/` -- chọn file (`file_picker 13.5.0`).
- `lib/presentation/import_export/import_controller.dart`, `import_screen.dart` -- S35; `settings_screen.dart` và `router.dart` -- hàng "Nhập từ file" và route `/household/settings/import`.

## Tasks & Acceptance

**Execution:**
- Domain đọc, mẫu, lập kế hoạch, chạy; mô hình và DTO `importBatchId`; dịch vụ chọn file; S35 và ARB vi/en; test đơn vị, widget, và bước tự động hoá trong `integration_test/app_test.dart`.

**Acceptance Criteria:**
- Given S35 của Chủ hộ, when "Tải file mẫu", then file `.xlsx` có 14 cột theo ngôn ngữ giao diện và phiên bản mẫu.
- Given file đã điền, when chọn, then xem trước số dòng hợp lệ, dòng trùng, từng dòng lỗi, tên mới; chưa ghi gì.
- Given xác nhận và có mạng, when ghi, then tiến độ "Đang nhập a / b dòng", nhập lại không tạo trùng.
- Given mất mạng, when ở S35, then Nhập tắt kèm "Cần mạng để nhập file"; giữa chừng có "Thử lại".

## Design Notes

Chọn thư viện Excel (Deferred): không thêm gói đọc/ghi Excel mới. Ghi đã có `xlsx_encoder.dart` (archive); đọc viết mới bằng `archive` + `xml` (đã có trong dự án, chuyển `xml` sang dependencies), thuần Dart, chạy được trên web và Android, không kéo theo phụ thuộc gốc. `file_picker` chỉ để chọn file.

`LedgerWriter` tìm Tài khoản và Danh mục của một lần ghi trong số đã ghi, nên runner ghi tài khoản, danh mục cha, danh mục con riêng từng khối rồi mới ghi Giao dịch.

## Verification

**Commands:**
- `flutter test test/domain/import_export test/presentation/import_export test/data/firestore/ledger_writer/ledger_dtos_test.dart` -- expected: pass
- `flutter test test/presentation/settings/settings_screen_test.dart` -- expected: pass
- `flutter analyze` và `dart run tool/check_imports.dart` -- expected: không lỗi
- Test tự động (`integration_test`) -- deferred to epic QA

## Review Triage Log

### 2026-12-08 — Review pass
- verdicts: 31 findings — high 2, medium 6, low 5, false 6, maybe-false 12
- findings:
  - `[high]` `[patch]` Số tiền chữ "14.000" đọc thành 14 — đã sửa `_readDecimal`: nhóm 3 chữ số là hàng nghìn, có test.
  - `[high]` `[patch]` "Thử lại" không làm gì khi mọi dòng đã nằm trong snapshot — đã chuyển sang `done` với số đã nhập bằng tổng.
  - `[medium]` `[patch]` Số NaN/Infinity ở cột ngày giờ làm `floor()` ném lỗi; `parseTemplate` ném thì kẹt "Đang đọc" — thêm `isFinite`, bọc `try/catch` ở controller thành "không đọc được".
  - `[medium]` `[patch]` Tỷ giá gõ sai bị thay thầm bằng tỷ giá hiện hành — nay là lỗi dòng (`missingRate`), có test.
  - `[medium]` `[patch]` Số trần ở cột Ngày thành ngày 1938 — số trần chỉ nhận khi rơi vào năm 2000–2100, ô kiểu ngày nhận mọi ngày; có test.
  - `[medium]` `[patch]` Tên Tài khoản/Danh mục mới quá dài làm Rules từ chối giữa chừng — nay là lỗi dòng `badName` (50 ký tự), có test.
  - `[medium]` `[patch]` Không giới hạn kích thước file và ô xa — `readXlsx` từ chối file trên 30 MB, hàng trên 200.000 hoặc cột trên 200, có test.
  - `[low]` `[patch]` Chú thích của `_export` bị `_importFromTemplate` chiếm trong `integration_test/app_test.dart` — đã trả lại.
  - `[medium]` `[patch]` Ánh xạ Tài khoản/Danh mục qua màn hình chưa có test — thêm test widget.
  - `[medium]` `[defer]` Không có hạn chót chờ máy chủ xác nhận — ghi vào `deferred` (chưa xác minh).
  - `[low]` `[defer]` Rules chưa giới hạn `origin: import` và chưa ghim `import_batch_id` — thuộc Story 9.4.
  - `[medium]` `[defer]` Chưa có test widget "Thử lại" giữa chừng — ghi vào `deferred`.
  - `[low]` `[reject]` Dòng nhập đã bị xoá mềm vẫn tính là trùng — đúng ý "không tạo Giao dịch trùng"; xoá rồi nhập lại thì dùng thùng rác.
  - `[low]` `[reject]` Chuyển khoản vào Tài khoản mới có tiền tệ chính — theo thiết kế, dòng cần số tiền đích; ánh xạ được tới Tài khoản có sẵn.
  - `[low]` `[reject]` ID dòng phụ thuộc số lần xuất hiện của dòng giống hệt — cần để hai dòng giống nhau cùng nhập được; xoá bớt dòng giống nhau là hiếm.
  - `[low]` `[reject]` Xem trước và lúc ghi có thể lệch khi người khác sửa — lúc ghi lập lại kế hoạch từ sổ mới nhất, số dòng hiện ở tiến độ.
  - `[low]` `[reject]` `SystemImportFilePicker` nuốt lỗi như huỷ; tách `template_import.dart` thành nhiều file; thiếu ghi chú tài liệu cho phụ thuộc mới; không có điều khiển chọn nguồn (chỉ một nguồn đến Story 9.2); thông báo 25% chỉ qua trình đọc màn hình — ngoài phạm vi hoặc chỉ là hình thức.
  - `[false]` `[reject]` Các phát hiện còn lại (mô tả lại hành vi đúng, hoặc trùng với các dòng trên) — đã đối chiếu với mã, không có hậu quả xấu.

## Auto Run Result

Status: done

**Tóm tắt:** S35 "Nhập từ file" (chỉ Chủ hộ) cho nguồn "Excel theo mẫu": tải file mẫu 14 cột kèm phiên bản, chọn file, đọc trên máy, xem trước (dòng hợp lệ, dòng trùng, từng dòng lỗi, Tài khoản/Danh mục mới với lựa chọn tạo mới hoặc ánh xạ), ghi theo khối qua `LedgerWriter` với ID UUID v5 và `import_batch_id`, tiến độ, thông báo mỗi 25%, mất mạng thì dừng và "Thử lại" chạy tiếp không trùng.

**Files:** `lib/domain/import_export/{xlsx_reader,import_template,template_import,import_runner}.dart` (đọc, mẫu, kế hoạch, chạy); `lib/domain/transactions/transaction.dart` và `lib/data/firestore/ledger_writer/transaction_dto.dart` (`importBatchId`); `lib/services/import_file_picker.dart` và `lib/services/impl/file_picker/` (chọn file); `lib/presentation/import_export/import_{controller,screen}.dart`, `settings_screen.dart`, `router.dart`, `providers.dart`, ARB vi/en; `pubspec.yaml` (`file_picker 13.5.0`, `xml` sang dependencies); test trong `test/` và bước tự động hoá trong `integration_test/app_test.dart`.

**Review:** 9 patch đã áp dụng, 3 mục `deferred`, các mục còn lại bị bác kèm lý do ở trên. Follow-up review: `false` (2 patch `high`, cả hai đã có test; chưa có patch `high` nào chưa được kiểm chứng).

**Verification:** `flutter test` trên `test/domain/import_export`, `test/presentation/import_export`, `test/presentation/settings`, `test/data/firestore/ledger_writer`, `test/data/memory`, `test/app`: đạt. `flutter analyze`: không lỗi. `dart run tool/check_imports.dart`: OK. Test tự động (`integration_test`) chưa chạy: deferred to epic QA.

**Rủi ro còn lại:** đường tải file trên web (`file_picker`) và bước tự động hoá chưa chạy thật; mất mạng giữa lúc chờ máy chủ chỉ nhận qua connectivity (mục `deferred` đầu tiên).
