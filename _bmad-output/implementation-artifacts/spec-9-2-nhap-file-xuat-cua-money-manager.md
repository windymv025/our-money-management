---
title: 'Story 9.2: Nhập file xuất của Money Manager'
type: 'feature'
created: '2026-12-08'
baseline_revision: '78f6da6e79a2a3c4576846ecad9a42069908886c'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['oversized']
deferred:
  - summary: >-
      Mỗi lần đổi lựa chọn tài khoản, cả file (hàng nghìn dòng) được đổi và lập kế hoạch lại trên luồng giao diện.
    evidence: |-
      maybe-false (nếu đúng: medium). `convertMoneyManager` và `planTemplateImport` chạy đồng bộ trong `ImportController._planned`; file thật có 6.225 dòng. Xác minh: đo thời gian đổi một lựa chọn với file thật trên Android.
    location: >-
      lib/presentation/import_export/import_controller.dart
    severity: medium (unverified)
  - summary: >-
      `_existingCurrency` (tiền tệ của tài khoản có sẵn hoặc đã ánh xạ) chỉ có test ở tầng domain, chưa có test màn hình.
    evidence: |-
      Domain test `uses the currency of an existing account` truyền hàm giả; cầu nối ở controller chưa được test. Bước tự động hoá của epic QA nên thêm một Hộ có tài khoản USD trùng tên.
    location: >-
      lib/presentation/import_export/import_controller.dart
    severity: low

---

<intent-contract>

## Intent

**Problem:** Gia đình chưa đưa được lịch sử nhiều năm từ Money Manager (Android 4.13.3) sang OurMoney; file xuất chỉ có Giao dịch (không có danh sách Tài khoản tiền, số dư ban đầu, bản ghi chuyển đến, phí) (FR-30, FR-7, FR-8, FR-11, FR-14).

**Approach:** Thêm nguồn "Money Manager" vào S35: đọc `.xlsx` 12 cột theo vị trí trên máy, đổi mỗi dòng thành dòng của bộ máy 9.1 (cùng kế hoạch, bộ ghi, tiến độ, nhập lại không trùng), cho Chủ hộ khai từng Tài khoản tiền mới (loại, tiền tệ, Tính vào tổng, Số dư đang thấy trong Money Manager) và ánh xạ Danh mục.

## Boundaries & Constraints

**Always:** file không rời máy; số tiền là chuỗi thập phân, không qua `double`; `occurred_on` theo ngày địa phương trong file; nhận diện file qua dòng tiêu đề, không qua ô kích thước; ID dòng = UUID v5 từ nguồn `money_manager` và mọi cột thô cộng thứ tự trong nhóm dòng giống hệt (không phụ thuộc lựa chọn của Chủ hộ); `Transfer-Out` thành **một** Chuyển khoản, bỏ Danh mục; `Modified Bal.` thành Giao dịch điều chỉnh; Danh mục theo khoá (loại, Danh mục, Danh mục con); không log nội dung file.

**Never:** tạo `fee_of`, kế hoạch Trả góp hay số âm; gửi file lên máy chủ; chạy file thật (`local/`) trong test hoặc CI; hoàn tác (9.4) và danh sách khai lại (9.3).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Chi/Thu | `Expense`/`Income`, tài khoản VND | Chi/Thu `origin: import`, số tiền cột F | — |
| Tài khoản USD | K = USD, J = `100.0`, F = 2.630.000 | Số tiền J (USD), tỷ giá F ÷ J | thiếu tỷ giá: dòng lỗi |
| Tài khoản tính theo đơn vị | K = VND nhưng F ≠ L | Hỏi tiền tệ; mặc định Tiền chính, số tiền F | — |
| Chuyển khoản | `Transfer-Out`, C = tên tài khoản đích | một Chuyển khoản; khác tiền tệ thì số nhận theo tỷ giá và "cần kiểm tra" | thiếu tỷ giá: lỗi |
| Điều chỉnh | C = `Modified Bal.` | Chi/Thu `origin: adjustment` | — |
| Dòng giống hệt | cùng mọi cột | mỗi dòng một ID (thứ tự); nhập lại ra cùng ID | — |
| Số dư | Chủ hộ nhập số dư thấy trong MM | số dư ban đầu = số nhập − số tính được | bỏ trống: 0 |
| File sai | thiếu cột, tiêu đề khác, không phải xlsx | "File không đúng định dạng Money Manager" | — |

</intent-contract>

## Code Map

- `lib/domain/import_export/money_manager_import.dart` -- (mới, `part of template_import.dart`) đọc 12 cột, đổi sang `TemplateRow`, khai tài khoản, số dư.
- `lib/domain/import_export/template_import.dart` -- `TemplateRow.adjustment/rawKey`, `ImportAccountSetup`, bộ lập kế hoạch dùng khai tài khoản và Danh mục điều chỉnh.
- `lib/presentation/import_export/import_controller.dart`, `import_screen.dart` -- chọn nguồn, khai tài khoản mới, lập kế hoạch lại khi đổi.
- `test/fixtures/money_manager/money_manager_export_sample.xlsx` -- file giả; test ở `test/domain/import_export/money_manager_import_test.dart`.

## Tasks & Acceptance

**Execution:**
- Domain đọc và đổi; kế hoạch hỗ trợ điều chỉnh và khai tài khoản; S35 chọn nguồn và khai tài khoản; ARB vi/en; test đơn vị, widget; bước tự động hoá trong `integration_test/app_test.dart` (chỉ `flutter analyze`).

**Acceptance Criteria:**
- Given file giả, when đọc, then nhận đủ dòng, ngày địa phương đúng, số tiền thập phân, tiêu đề sai bị từ chối.
- Given dòng đã đọc, when đổi, then Chi/Thu/Chuyển khoản/điều chỉnh/tỷ giá đúng như ma trận.
- Given xem trước, when khai Số dư Money Manager, then số dư ban đầu = số nhập − số tính được.
- Given nhập lại cùng file, when lập kế hoạch, then mọi dòng đã ghi là dòng trùng.
- Kiểm tay trên file thật (Vuong, Emulator): chưa chạy; ghi kết quả vào mục này khi có.

## Spec Change Log

## Review Triage Log

### 2026-12-08 — Review pass
- verdicts: 34 findings — high 1, medium 4, low 6, false 11, maybe-false 12
- findings:
  - `[high]` `[patch]` Số dư gõ trong ô chỉ được giữ khi mất tiêu điểm hoặc nhấn Enter, nên nhấn "Nhập" ngay có thể mất nó — nay mỗi lần gõ lưu ngay vào lựa chọn (không lập kế hoạch lại), `start` lập kế hoạch từ lựa chọn; test màn hình không gửi Enter và kiểm `initial_balance`.
  - `[medium]` `[patch]` Số dư không đọc được hoặc quá lớn bị bỏ thầm thành 0 — thêm `seenBalanceInvalid` và dòng lỗi dưới ô; có test.
  - `[medium]` `[patch]` Thiếu "nhóm" trong khai Tài khoản tiền mới (story nêu rõ) — thêm `groupId` vào lựa chọn, `ImportAccountSetup`, `Account.groupId` và ô chọn nhóm; có test.
  - `[medium]` `[patch]` Chưa có test từ chối file khác Tiền chính — thêm test màn hình.
  - `[medium]` `[patch]` Chưa có test khôi phục Danh mục điều chỉnh đã xoá — thêm test domain (khôi phục đúng một lần mỗi loại).
  - `[low]` `[patch]` Chú thích của bước tự động hoá nói có khai tài khoản trong khi không — sửa chú thích.
  - `[low]` `[patch]` Test màn hình không kiểm số dư ban đầu đã ghi — thêm kiểm `initial_balance`.
  - `[medium]` `[defer]` Lập kế hoạch lại cả file trên luồng giao diện mỗi lần đổi lựa chọn — ghi vào `deferred` (chưa xác minh).
  - `[low]` `[defer]` `_existingCurrency` chưa có test màn hình — ghi vào `deferred`.
  - `[low]` `[reject]` Tiêu đề hay giá trị Money Manager có thể bị dịch sang tiếng Việt — file thật (06/12/2026) là tiếng Anh, theo `docs/money-manager-export-format.md`.
  - `[low]` `[reject]` `Transfer-In` thành dòng lỗi — file không có dòng chuyển đến theo tài liệu định dạng.
  - `[low]` `[reject]` Đổi nguồn khi đang xem trước bỏ file; chuyển nguồn không bị khoá giao diện; tài khoản thẻ ghi nợ/thẻ tín dụng không có trong loại để chọn (cần liên kết); chọn lại tiền tệ giữ chuỗi số dư; lựa chọn cũ còn khi ánh xạ — chỉ là hình thức hoặc không gây hại.
  - `[false]` `[reject]` So sánh số tiền J với F theo chuỗi — cả hai đã chuẩn hoá qua `_plainDecimal`; dòng có ít hơn 12 ô — `readXlsx` đệm mọi hàng bằng nhau; chuyển khoản vào chính nó — bộ lập kế hoạch báo `sameAccount`; số nhận làm tròn về 0 — `validateTransaction` từ chối; `_minorOf` null — số đã kiểm trước đó; Danh mục điều chỉnh khác loại — ID suy ra từ loại; tỷ giá đổi giữa lần thử lại — dòng đã ghi giữ nguyên, ID cố định; ghi chú quá dài bỏ dòng — giống Story 9.1.
  - `[maybe-false]` `[reject]` Các mục còn lại (mô tả lại hành vi đúng theo thiết kế của 9.1, hoặc trùng với các dòng trên).

## Design Notes

So sánh tên không chuẩn hoá Unicode NFC (Dart không có sẵn); chỉ gập hoa thường như 9.1. Ghi vào rủi ro còn lại.

## Verification

**Commands:**
- `flutter test test/domain/import_export test/presentation/import_export test/presentation/settings test/app` -- expected: pass
- `flutter analyze` và `dart run tool/check_imports.dart` -- expected: không lỗi
- Test tự động (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

**Tóm tắt:** S35 có thêm nguồn "Money Manager": đọc file xuất 12 cột theo vị trí trên máy (nhận diện qua dòng tiêu đề), đổi dòng sang bộ máy 9.1 (Chi/Thu, một Chuyển khoản cho mỗi `Transfer-Out`, `Modified Bal.` thành điều chỉnh, tỷ giá F ÷ J cho tài khoản khác Tiền chính, số nhận theo tỷ giá hiện hành và "cần kiểm tra" cho chuyển khoản khác tiền tệ), cho Chủ hộ khai từng Tài khoản tiền mới (loại gồm Quỹ chung, nhóm, tiền tệ, Tính vào tổng, Số dư đang thấy trong Money Manager → số dư ban đầu), ánh xạ Danh mục và nhập lại không trùng (dấu vân tay dòng là mọi ô thô cộng thứ tự trong nhóm dòng giống hệt).

**Files:** `lib/domain/import_export/money_manager_import.dart` (mới), `template_import.dart`; `lib/presentation/import_export/import_{controller,screen}.dart`; ARB vi/en; test `test/domain/import_export/money_manager_import_test.dart`, `test/presentation/import_export/import_screen_test.dart`; bước tự động hoá trong `integration_test/app_test.dart`.

**Review:** 7 patch áp dụng, 2 mục `deferred`, các mục còn lại bị bác kèm lý do ở trên. Follow-up review: `false` (một patch `high`, đã có test màn hình).

**Verification:** `flutter test` trên `test/domain/import_export`, `test/presentation/import_export`, `test/presentation/settings`, `test/app`: đạt. `flutter analyze`: không lỗi. `dart run tool/check_imports.dart`: OK. Test tự động (`integration_test`): deferred to epic QA. Kiểm tay trên file thật: chưa làm (cần Vuong, ghi vào đây).

**Rủi ro còn lại:** tên tài khoản/Danh mục so sánh không chuẩn hoá Unicode NFC (chỉ gập hoa thường); kiểm tay số dư trên file thật chưa chạy; hiệu năng lập kế hoạch lại trên file hàng nghìn dòng chưa đo; bước này tự triển khai thay vì giao cho subagent triển khai riêng.
