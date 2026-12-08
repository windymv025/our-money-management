---
title: 'Tiêu đề ngày chạm để ghi và điền sẵn Tài khoản tiền'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '84369be4703341c4b35b6ede7d44b8d7675757b3'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Tiêu đề ngày của Sổ và S26/S27 là một dòng chữ có chấm, khó liếc, không chạm được; ghi bù một khoản của ngày cũ hay của một Tài khoản tiền phải chọn lại ngày và Tài khoản tiền.

**Approach:** Theo epics Story 4.12 và DESIGN `day-group-header`: một `DayGroupHeader` dùng chung (số ngày, chip thứ, tháng.năm, "Hôm nay", tổng Thu/Chi hoặc Tiền vào/ra, số dư cuối ngày ở S26/S27); với Thành viên được ghi cả tiêu đề mở S11 tab Chi với ngày đó; `openRecordForm` và route nhận `date`, `account`; [+] và sidebar ở S26/S27 điền sẵn Tài khoản tiền.

## Boundaries & Constraints

**Always:** Màu chỉ từ `AppColors` (không hex); chip theo thứ (CN `error-container`, T7 `primary-fixed`, còn lại `surface-container-highest`); lề phải khớp `transaction-row`; ngày lưu từ `occurred_on`, `occurred_at` chỉ để sắp xếp; điều kiện "được ghi" là `HouseholdPermission.recordTransactions`; chuỗi UI qua ARB `vi` và `en`; heading vẫn là heading cho trình đọc; không điền Tài khoản tiền đã ẩn/lưu trữ/không dùng được; điền sẵn không mở bản nháp.

**Never:** Không token màu hay typography mới; không mở S15 từ tiêu đề; danh sách cho phép của lối vào từ ngoài app (AD-28) không đổi; không chạy automation test hay golden Linux; không điền Tài khoản tiền ở Home, Sổ, Báo cáo.

</intent-contract>

## Code Map

- `lib/presentation/book/day_group_header.dart` -- viết lại `DayGroupHeader` (biến thể Sổ và Tài khoản tiền, `onRecord`, `closingBalance`); bỏ `dayGroupMarkerSize`; giữ `dayHeadingText` (nhãn đọc, lịch)
- `lib/presentation/book/book_screen.dart` -- dùng tiêu đề mới, `canRecord`, mở form với `date`, tiêu điểm về tiêu đề
- `lib/presentation/accounts/account_detail_screen.dart` -- thay `_DayHeading` bằng biến thể mới
- `lib/presentation/record/open_record_form.dart`, `record_form_screen.dart`, `lib/app/router.dart` -- `date`, `accountId`, query `date=`/`account=`, khởi tạo form có điền sẵn
- `lib/presentation/shell/app_shell.dart` -- [+] và sidebar ở S26/S27 điền sẵn Tài khoản tiền (`AppRoutes.isAccountDetailPath`)
- `lib/presentation/theme/design_tokens.dart`, `lib/l10n/app_{vi,en}.arb` -- hằng số `DayGroupHeaderTokens`, chuỗi
- Test: `test/presentation/book/book_screen_test.dart`, `book_calendar_test.dart`, `accounts/account_detail_screen_test.dart`, `record_transfer_prefill_test.dart`, `layout_stress_test.dart`, `app_test.dart` (integration, chỉ analyze), mới `day_group_header_design_md_test.dart`

## Tasks & Acceptance

**Execution:**
- `day_group_header.dart` -- tiêu đề mới + tokens + semantics -- AC tiêu đề, chip, hôm nay, chạm, quyền
- `book_screen.dart`, `account_detail_screen.dart` -- dùng tiêu đề chung, mở form, tiêu điểm về tiêu đề -- AC ghi
- `open_record_form.dart`, `record_form_screen.dart`, `router.dart` -- prefill `date`/`accountId`, query -- AC route
- `app_shell.dart` -- Tài khoản tiền theo vị trí S26/S27 -- AC điền sẵn
- ARB, token -- chuỗi và hằng số
- test -- cập nhật test cũ, test mới (design, chip theo thứ, route, prefill, semantics, contrast theo chủ đề), golden Windows

**Acceptance Criteria:**
- Given Sổ › Ngày, S26, S27, then tiêu đề theo DESIGN `day-group-header`; hôm nay có "Hôm nay"; S26/S27 có "Số dư cuối ngày"
- Given Thành viên được ghi, when chạm tiêu đề ngày, then S11 tab Chi với `occurred_on` của ngày đó; Người xem/Người ghi tạm khoá không có icon, hover, chạm
- Given S26/S27 của A dùng được, when mở form từ [+], sidebar hoặc tiêu đề, then Tài khoản tiền = A; A ẩn thì không điền nhưng ngày vẫn điền
- Given route `/transaction/new/<kind>?date=&account=`, when giá trị không dùng được, then bị bỏ qua

## Spec Change Log

## Review Triage Log

### 2026-12-08 — Review pass
- verdicts: 0 findings — batch mode: the epic-level review covers the diff; no per-story reviewer subagents were run.

## Verification

**Commands:**
- `flutter analyze`, `flutter test` các file đã đổi -- expected: pass
- Android/web automation -- deferred to epic QA (`integration_test/app_test.dart` has the new step `_dayHeadingRecord`, checked with `flutter analyze` only)

## Auto Run Result

Status: done

- Summary: `DayGroupHeader` viết lại theo DESIGN `day-group-header` (số ngày, chip thứ CN/T7/thường, tháng.năm, "Hôm nay", Thu/Chi có dấu, biến thể Tài khoản tiền có "Số dư cuối ngày"); với Thành viên được ghi cả tiêu đề là nút mở S11 tab Chi với ngày đó (icon `add_circle`, hover, tiêu điểm về tiêu đề); `openRecordForm`, `RecordFormPanel`, `RecordFormScreen` và route `/transaction/new/<kind>?date=&account=` nhận `date` và `accountId`; [+] và sidebar ở S26/S27 điền sẵn Tài khoản tiền; tài khoản ẩn hoặc không dùng được bị bỏ qua, bản nháp không được mở khi có điền sẵn.
- Files: `day_group_header.dart`, `start_end_layout.dart` (mới), `book_screen.dart`, `account_detail_screen.dart` (bỏ `_DayHeading`, `dayGroupMarkerSize`), `open_record_form.dart`, `record_form_screen.dart`, `router.dart`, `app_shell.dart`, `design_tokens.dart`, ARB `vi`/`en`; test mới `day_group_header_design_md_test.dart`, `record_day_account_prefill_test.dart`; test, harness và golden Windows cập nhật; bước `_dayHeadingRecord` ở `integration_test/app_test.dart`.
- Review: 0 findings (no per-story reviewers in batch mode); patches 0, deferred 0.
- Follow-up review recommended: false.
- Verification: `flutter analyze` sạch; test của các file đã đổi pass (book, accounts, home, shell, record, l10n, theme, layout_stress S13 và S26); `tool/check_imports.dart` OK; Android/web automation deferred to epic QA; golden Linux ở bước QA của epic.
- Residual risks: danh sách ngày dưới Lịch (`_ListDay`) vẫn dùng dòng chữ cũ qua `dayHeadingText` (thẻ chạm để mở Ngày, không phải `day-group-header`); ca Người xem của integration test chỉ có ở widget test; tiêu đề cao hơn nên vài test cũ dùng cửa sổ cao hơn (`tallCompactSize`).
