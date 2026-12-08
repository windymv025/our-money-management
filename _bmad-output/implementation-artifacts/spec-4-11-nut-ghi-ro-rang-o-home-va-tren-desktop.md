---
title: 'Nút ghi rõ ràng ở Home và trên desktop'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '5abc13dd4f511869b508495afb4f5eb581d5a94f'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Ba nút "Ghi nhanh" ở Home giống bộ lọc (khung chung, mũi tên ↑/↓, nhãn trơn "Chi"/"Thu"); trên web máy tính không có nút ghi ở sidebar hay đầu trang Book.

**Approach:** Theo epics Story 4.11 và DESIGN `quick-record-button`, `button-secondary`, `sidebar-record-button`, `book-header-actions`: một widget nút ghi dùng chung (chính/phụ), Home xếp ba nút, sidebar expanded có "+ Ghi giao dịch", đầu trang Book expanded có "Chuyển khoản" và "+ Giao dịch mới".

## Boundaries & Constraints

**Always:** Màu chỉ từ `ColorScheme`/`appColors` (`primary`, `on-primary`, `outline`); key `quick-record-expense|income|transfer` và class `QuickRecordPanel`, `QuickRecordButton` giữ nguyên; tiêu điểm chỉ là `focus-ring`; chỉ hiện khi `HouseholdPermission.recordTransactions`; mở form qua `openRecordForm`; chuỗi UI qua ARB `vi` và `en`.

**Never:** Không dùng màu Thu/Chi, mã hex, bóng; không dựng ngăn bên 440; không đổi phím tắt `N` (Story 11.5); không chạy automation test hay golden Linux.

</intent-contract>

## Code Map

- `lib/presentation/home/quick_record.dart` -- viết lại: `QuickRecordPanel` (Wrap tuỳ biến), `QuickRecordButton`; bỏ hằng số cũ (`quickRecordIconSize` 18, panel)
- `lib/presentation/common/record_button.dart` -- mới: `RecordButton` (primary/secondary) và `RecordButtonRow` (một hàng nếu vừa, không thì nút đầu một dòng)
- `lib/presentation/shell/app_sidebar_nav.dart`, `app_shell.dart` -- nút `sidebar-record-button` dưới household, `canRecord` cho expanded
- `lib/presentation/book/book_screen.dart`, `lib/app/router.dart` -- `BookHeaderActions` trong `actions` của Book, sau `BookMoreMenu`
- `lib/presentation/theme/design_tokens.dart` -- hằng số nút; `lib/l10n/app_{vi,en}.arb` -- nhãn hiện và nhãn đọc
- Test: `test/presentation/home/home_body_test.dart`, `record_form_screen_test.dart`, `record_transfer_test.dart`, `shell_design_md_test.dart`, `app_shell_test.dart`, `integration_test/app_test.dart`

## Tasks & Acceptance

**Execution:**
- `record_button.dart` -- `RecordButton`, `RecordButtonRow` -- dùng chung ba nơi
- `quick_record.dart` -- ba nút Chi (chính) · Thu · Chuyển khoản (phụ), icon `add`/`add`/`swap_horiz` 20, nhãn đọc riêng
- sidebar + shell -- nút "+ Ghi giao dịch" cao 56, mở tab Chi, tiêu điểm về nút
- Book -- "Chuyển khoản" (tab Chuyển khoản) và "+ Giao dịch mới" (tab Chi), chỉ expanded
- ARB, token -- chuỗi và hằng số theo DESIGN
- test -- cập nhật test cũ, test mới `home_design_md_test.dart`, bản Windows golden, `layout_stress` 320–1600 × 100/130/200%, integration test (chỉ analyze)

**Acceptance Criteria:**
- Given Thành viên được ghi, when xem Home, then ba nút theo thứ tự Chi chính, Thu và Chuyển khoản phụ, không khung chung/gradient/mũi tên, vừa một hàng thì một hàng, không thì nút chính dòng 1 và hai nút phụ dòng 2, rộng theo nhãn, căn trái
- Given Người xem hoặc Người ghi tạm khoá, when xem Home, sidebar, Book, then không có các nút ghi (Xuất còn)
- Given expanded, when xem mọi màn, then sidebar có "+ Ghi giao dịch" giữa household và Home; chạm mở `record-form-panel` tab Chi, đóng thì tiêu điểm về nút
- Given Book expanded, then Xuất · Chuyển khoản · Giao dịch mới; compact/medium không có hai nút sau
- Given mọi chủ đề, sáng/tối, then màu theo `ColorScheme`, không Thu/Chi

## Spec Change Log

## Verification

**Commands:**
- `flutter analyze`, `flutter test` các file đã đổi -- expected: pass
- Android/web automation -- deferred to epic QA

## Review Triage Log

### 2026-12-08 — Review pass
- verdicts: 0 findings — batch mode: the epic-level review covers the diff; no per-story reviewer subagents were run.

## Auto Run Result

Status: done

- Summary: `RecordButton` và `RecordButtonRow` dùng chung; Home "Ghi nhanh" là Chi (chính) · Thu · Chuyển khoản (phụ); sidebar expanded có "+ Ghi giao dịch"; đầu trang Book expanded có "Chuyển khoản" và "+ Giao dịch mới"; ẩn với Người xem và Người ghi tạm khoá.
- Files: `record_button.dart`, `quick_record.dart`, `app_sidebar_nav.dart`, `app_shell.dart`, `book_screen.dart`, `router.dart`, `design_tokens.dart`, ARB `vi`/`en`, test và golden Windows.
- Follow-up review recommended: false.
- Verification: `flutter analyze` sạch; test của các file đã đổi pass; Android/web automation deferred to epic QA; golden Linux ở bước QA của epic.
- Residual risks: tiêu điểm vào hàng vừa thêm sau Lưu ở Book chưa nối (chỉ về nút đã mở, phần còn lại thuộc Story 11.5); nút có padding dọc 8px ngoài minHeight 48 để nhãn xuống dòng ở 200% không bị cắt.
