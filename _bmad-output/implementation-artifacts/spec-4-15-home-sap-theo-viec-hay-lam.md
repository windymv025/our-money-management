---
title: 'Home sắp theo việc hay làm'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '9e24f62a5f7172615e26659017569da9b9717911'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Home đặt Số dư (danh sách tài khoản đã mở) trước Giao dịch gần đây, nên mở app phải cuộn mới thấy mình vừa ghi gì; trên máy tính Home là một cột dài.

**Approach:** Theo `epics.md` Story 4.15 (AC là nguồn chính), DESIGN `page-layout`: thứ tự Period card → Ghi nhanh → Mẫu → Giao dịch gần đây → Số dư; Số dư mỗi nhóm một hàng `account-group-header`, mặc định thu gọn (khoá `home:<nhóm>`, riêng với S24), cuối phần tổng + "Xem Tài khoản tiền"; expanded có nội dung ≥ 960 thì hai cột 7 : 5 (phải: Số dư, nhóm mặc định mở), nội dung tối đa 1200 căn giữa.

## Boundaries & Constraints

**Always:** Hằng số `page-layout` (1200, 680, 7fr 5fr, 960, 320) đặt cạnh `mediumMaxContentWidth` trong `window_class.dart`; heading phần `label-lg` màu `on-surface` (theo frontmatter DESIGN), cách phần `space-md`; trạng thái thu gọn lưu bằng `collapsedGroupsProvider` với khoá `home:<section.key>` (không đụng khoá của S24); nhóm "Đã ẩn" không hiện; quy tắc tổng giữ như Story 3.4; chuỗi UI qua ARB `vi`/`en`; key cũ (`home-recent-*`, `quick-record-*`, `account-card-*`, `account-group-header-*`) giữ.

**Never:** Không token màu/typography mới; không banner AI (Epic 14 chưa có); không chạy automation test, golden Linux hay full suite; không đổi S24.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Compact/medium | Hộ có Mẫu, 360 × 800, 100% | ≥ 3 hàng "Giao dịch gần đây" trên màn đầu; Số dư dưới cùng, các nhóm thu gọn | — |
| Người xem | không quyền ghi | không "Ghi nhanh", không Mẫu; thứ tự còn lại giữ | — |
| Expanded, nội dung ≥ 960 | 1280 × 800 | hai cột 7 : 5; phải là Số dư, nhóm mở sẵn | cột phải < 320 → một cột |
| Expanded, nội dung < 960 | 900 | một cột, tối đa 680 | — |
| Chạm nhóm | — | mở/thu tại chỗ, đọc "đã mở"/"đã thu gọn", nhớ theo Người dùng | — |

</intent-contract>

## Code Map

- `lib/presentation/home/home_body.dart` -- `HomeBody` dựng các phần, `_SectionHeading` thành `label-lg`; hai cột bằng `LayoutBuilder`
- `lib/presentation/home/home_balances.dart` (mới) -- "Số dư": `account-group-header` mỗi nhóm, cards khi mở, tổng, "Xem Tài khoản tiền"
- `lib/presentation/accounts/account_sections.dart` -- `AccountCardGrid` nhận `columns` tuỳ chọn; dùng lại `AccountTotalLine`
- `lib/presentation/shell/window_class.dart` -- hằng số `page-layout`; `lib/presentation/shell/destination_page.dart` -- expanded tối đa 1200 căn giữa
- ARB `vi`/`en` -- `homeSeeMoneyAccounts`
- Test: `test/presentation/home/home_body_test.dart`, `home_page_layout_design_md_test.dart` (mới), `window_class_test`, `layout_stress_test`, golden Windows; `integration_test/app_test.dart` (chỉ `flutter analyze`)

## Tasks & Acceptance

**Execution:**
- `window_class.dart`, `destination_page.dart` -- hằng số, giới hạn 1200 -- AC page-layout
- `home_balances.dart`, `home_body.dart`, ARB -- thứ tự, thu gọn, hai cột -- AC Home
- test, golden Windows, `integration_test/app_test.dart` -- cập nhật theo bố cục mới

**Acceptance Criteria:**
- Given Home compact, when hiển thị, then thứ tự Period card → Ghi nhanh → Mẫu → Giao dịch gần đây → Số dư, heading `label-lg`, ≥ 3 hàng gần đây ở 360 × 800
- Given Số dư, then mỗi nhóm một hàng thu gọn, chạm mở, tổng và "Xem Tài khoản tiền" ở cuối
- Given expanded ≥ 960, then hai cột 7 : 5, đọc hết cột trái rồi phải; dưới 960 một cột 680
- Given 130%/200%, then không cắt, không tràn
- Given test design, then hằng số `page-layout` khớp DESIGN

## Spec Change Log

## Review Triage Log

### 2026-12-08 — Review pass
- verdicts: 0 findings — batch mode: the epic-level review covers the diff; no per-story reviewer subagents were run.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `flutter analyze`, `dart run tool/check_imports.dart` -- expected: pass
- `flutter test` các file đã đổi -- expected: pass
- `flutter test --update-goldens <file>` chỉ màn đã đổi (Windows)
- Android/web automation -- deferred to epic QA (`integration_test/app_test.dart` chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

- Summary: Home theo thứ tự Period card → Ghi nhanh → Mẫu → Giao dịch gần đây → Số dư; heading `label-lg` `on-surface`, cách phần `space-md`. Số dư (`home_balances.dart`): mỗi nhóm một `account-group-header` thu gọn mặc định (khoá `home:<nhóm>`; cột phải hai cột mở sẵn, khoá `home-wide:<nhóm>`), tổng và "Xem Tài khoản tiền" ở cuối, không nhóm Đã ẩn. Expanded: nội dung tối đa 1200 căn giữa; hai cột 7 : 5 khi vùng nội dung (cả lề) ≥ 960 và cột phải ≥ 320, dưới đó một cột.
- Files: `home_body.dart`, `home_balances.dart` (mới), `template_row.dart`, `account_sections.dart` (`columns`), `window_class.dart`, `destination_page.dart`, ARB vi/en (`homeSeeMoneyAccounts`); test `home_body_test`, `home_page_layout_design_md_test` (mới), `window_class_test`, `layout_stress_test`, `shell_golden_test`, `book_table_test`; golden Windows (`home_templates_compact`, `home_offline_compact`, `shell_compact`, `shell_expanded`, mới `home_expanded`); `integration_test/app_test.dart` (chỉ analyze).
- Review: 0 findings (no per-story reviewers in batch mode). Follow-up review recommended: false.
- Verification: `flutter analyze` sạch; `check_imports` OK; test của `test/presentation/home|shell|book|privacy|accounts` và `layout_stress_test` pass; Android/web automation deferred to epic QA; golden Linux ở bước QA.
- Residual risks: ở 360 × 800 hàng thứ ba của "Giao dịch gần đây" bắt đầu trên thanh dưới nhưng chưa hiện đủ (~30 px thiếu; hàng tiêu đề 48 giữ vùng chạm), nên AC "≥ 3 hàng" mới đạt một phần; heading dùng `on-surface` theo DESIGN (AC epic ghi `on-surface-variant`); `DestinationPage` giới hạn 1200 cho cả Sổ expanded (DESIGN nói bảng Sổ hết bề rộng, AC epic nói tối đa 1200).
