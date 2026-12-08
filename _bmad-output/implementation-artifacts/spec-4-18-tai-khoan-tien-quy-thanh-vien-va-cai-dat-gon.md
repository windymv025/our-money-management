---
title: 'Tài khoản tiền, Quỹ, Thành viên và Cài đặt gọn'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: 'd6be6bbbd29072b27476ea381618459ac8c379ac'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** S24 đầu màn là biểu đồ tài sản ròng to rồi ba nút lớn; S26, S29, S21 có nút lớn đầu màn; S34 là danh sách radio dài, S23 hàng giá trị không đồng bộ với S34.

**Approach:** Theo `epics.md` Story 4.18 (AC là nguồn chính; UX-DR440, UX-DR441, UX-DR437, UX-DR129). Hàng tài sản ròng thu gọn; nút tạo/sửa lên thanh trên (`DestinationPage.actions`); `SettingsRow` dùng chung cho S34 và S23, chọn-một mở sheet (expanded: hộp thoại), áp ngay.

## Boundaries & Constraints

**Always:** Quyền như cũ (Chủ hộ: `manageAccountsAndCategories`; Quỹ riêng: `manageOwnPrivateFunds`; Người ghi/Người xem không có nút của Chủ hộ); trạng thái trống vẫn có nút trong `empty-state`; key cũ giữ khi còn nghĩa (`account-detail-adjust`, `account-detail-edit`, `settings-color-theme`, `settings-export`, `household-settings-*`, `net-worth-*`); chuỗi UI qua ARB `vi`/`en`; không token màu/typography mới; nút ghi và lối điền sẵn của S26 không đổi; xác nhận cũ của S23 giữ nguyên.

**Never:** Không chạy automation test, golden Linux hay full suite; không thêm cài đặt mới (PIN, nhắc ghi sổ… thuộc story khác); không đổi domain.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Hàng tài sản ròng | ≥ 3 Kỳ | hàng 56 có chevron, chạm/Enter/Space mở biểu đồ tại chỗ, đọc "đã mở"/"đã thu gọn", giữ trong phiên | — |
| Ít dữ liệu | < 3 Kỳ | chỉ hàng tóm tắt, không chevron, nhãn đọc thêm "cần ít nhất 3 Kỳ để có biểu đồ" | — |
| Thanh trên S24 | Chủ hộ / khác | "+" (Tạo Tài khoản tiền) và ⋮ (Tạo nhóm, Sắp xếp) / không có | — |
| Chọn-một ở S34 | chạm "Ngôn ngữ" → English | sheet radio, áp ngay, sheet đóng, tiêu điểm về hàng | lỗi lưu: snackbar như cũ |

</intent-contract>

## Code Map

- `lib/presentation/settings/settings_row.dart` (mới) -- `SettingsRow` (hằng `settingsRowMinHeight` 56, tên `body-lg`, giá trị `body-md`, chevron/công tắc), `SettingsGroupHeading` (`label-lg` `primary`), `showSettingsChoice` (sheet; hộp thoại ở expanded)
- `lib/presentation/settings/settings_screen.dart` -- S34 chuyển sang `SettingsRow`; Ngôn ngữ, Giao diện, Cỡ chữ mở sheet chọn
- `lib/presentation/household/household_settings_screen.dart` -- S23: `_SettingValueRow` → `SettingsRow`, công tắc là `SettingsRow` có `trailing` switch
- `lib/presentation/accounts/net_worth_chart.dart` -- thu gọn/mở, `netWorthMinPeriodsForChart = 3`
- `lib/presentation/accounts/money_accounts_screen.dart` -- bỏ nút lớn; `MoneyAccountsActions` (+, ⋮) và provider/notifier cho chế độ Sắp xếp; empty-state giữ nút
- `lib/presentation/accounts/account_detail_screen.dart` -- `AccountDetailActions` (Sửa, ⋮ Điều chỉnh số dư) trên thanh trên; thứ tự nội dung, `summary-strip`
- `lib/presentation/accounts/funds_screen.dart` -- "+" thanh trên (`FundsActions`)
- `lib/presentation/household/members_screen.dart` -- `person_add` thanh trên (`MembersActions`); trạng thái trống Lời mời có nút
- `lib/app/router.dart:~660` -- truyền `actions` cho S21, S24, S29
- ARB `vi`/`en`; test: `money_accounts_screen_test`, `account_detail_screen_test`, `funds_screen_test`, `members_screen_test`, `settings_screen_test`, `household_settings_screen_test`, `net_worth_chart_test`, `settings_row_test` (mới, so hằng với DESIGN.md), `layout_stress_test`, `contrast_test`; golden Windows; `integration_test/app_test.dart` (chỉ analyze)

## Tasks & Acceptance

**Execution:**
- `settings_row.dart`, S34, S23, ARB -- `settings-row` dùng chung -- UX-DR441
- `net_worth_chart.dart`, `money_accounts_screen.dart`, `funds_screen.dart`, `members_screen.dart`, `account_detail_screen.dart`, `router.dart`, ARB -- nút lên thanh trên, hàng tóm tắt -- UX-DR437, UX-DR440
- test, golden Windows (`money_accounts_compact`, `money_accounts_chart_open_compact`, `funds_compact`, `account_detail_compact/expanded`, `credit_card_detail_compact`, `settings_compact`, `members_compact`), `integration_test/app_test.dart` -- cập nhật

**Acceptance Criteria:**
- Given S24, then hàng tài sản ròng thu gọn mở được; "+" và ⋮ chỉ Chủ hộ; nút lớn không còn
- Given S26/S27, then "Sửa" và ⋮ "Điều chỉnh số dư" trên thanh trên theo Vai trò, nút lớn không còn
- Given S29 và S21, then "+" / `person_add` trên thanh trên; trạng thái trống có nút
- Given S34/S23, then mỗi cài đặt là `settings-row`; chọn-một mở sheet, áp ngay
- Given hằng `settings-row`, `net-worth-chart` khớp DESIGN.md; heading nhóm `primary` đủ tương phản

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

- Summary: `SettingsRow`, `SettingsGroupHeading`, `showSettingsChoice` (sheet; dialog when expanded) dùng chung cho S34 và S23; Ngôn ngữ, Giao diện, Cỡ chữ chọn-một áp ngay. S24: hàng tài sản ròng thu gọn (≥ 3 Kỳ mới có chevron, giữ trong phiên), "+" và ⋮ (Tạo nhóm, Sắp xếp) trên thanh trên cho Chủ hộ. S26/S27: "Sửa" và ⋮ "Điều chỉnh số dư" trên thanh trên, `summary-strip` Tiền vào · Tiền ra · Số dư cuối. S29 "+" và S21 `person_add` trên thanh trên; trạng thái trống giữ nút.
- Files: `settings_row.dart` (mới), `accounts_providers.dart` (mới), `settings_screen.dart`, `household_settings_screen.dart`, `net_worth_chart.dart`, `money_accounts_screen.dart`, `account_detail_screen.dart`, `funds_screen.dart`, `members_screen.dart`, `router.dart`, ARB vi/en; test cập nhật + `settings_row_test`; golden Windows (mới `money_accounts_chart_open_compact`); `integration_test/app_test.dart` (chỉ analyze).
- Review: batch mode, no per-story reviewers; the epic-level review covers the diff. Follow-up review recommended: false.
- Verification: `flutter analyze` sạch; format không đổi; `check_imports` OK; `flutter test` các thư mục test/presentation liên quan và `layout_stress_test` pass; Android/web automation deferred to epic QA; golden Linux ở bước QA.
- Residual risks: (1) bước e2e "chạm hàng tài sản ròng mở biểu đồ" cần dữ liệu ≥ 3 Kỳ, chưa seed, kiểm hàng tóm tắt không chevron thay thế, bổ sung ở epic QA; (2) tiêu đề header S26 được siết (icon 40→32) để khối ngày đầu ≤ y 330, golden S26 đổi; (3) Cỡ chữ đổi từ công tắc + thanh trượt sang sheet chọn 100–200%, cần xem ở QA; (4) `integration_test/app_test.dart` chưa chạy.
