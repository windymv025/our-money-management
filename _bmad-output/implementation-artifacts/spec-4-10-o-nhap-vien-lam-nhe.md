---
title: 'Ô nhập viền làm nhẹ'
type: 'feature'
created: '2026-12-07'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Ô nhập có nền và viền `outline` đậm, form giống chồng hộp viền đậm.

**Approach:** Theo DESIGN `text-field`, `date-time-field`, `amount-input`: thêm token `outline-field`, ô không nền, viền 1px, bo `rounded.md`, nhãn tự nổi, ô chọn có `chevron_right`. Chỉ đổi giao diện, không đổi hành vi.

## Boundaries & Constraints

**Always:** Màu lấy từ `design_tokens.dart` (copy từ DESIGN); minHeight 56 và padding giữ nguyên; nhãn vẫn là tên đọc được của ô; `amount-input` giữ nền và bo `rounded.lg`.

**Never:** Không đặt màu viền ô nhập riêng ở màn nào; không đổi logic; không tạo golden Linux.

</intent-contract>

## Code Map

- `lib/presentation/theme/design_tokens.dart`, `app_colors.dart` -- thêm token `outline-field` (sáng/tối) và getter `outlineField`
- `lib/presentation/theme/app_theme.dart` -- `_inputDecorationTheme`
- `lib/presentation/amount/amount_input.dart` -- viền tự vẽ
- `lib/presentation/record/record_fields.dart` -- `recordFieldDecoration`, picker, date-time field
- `lib/presentation/book/book_filter_bar.dart` và các màn khác tự khai `InputDecoration`
- `test/presentation/theme/design_tokens_test.dart` -- số token 41 -> 42

## Tasks & Acceptance

**Execution:**
- tokens + getter + test token -- thêm `outline-field`
- `app_theme.dart` -- không nền, viền `outlineField` 1px, bo `AppRadius.md`, nhãn `auto`, nhãn nổi `label-md`, nhãn nghỉ `body-lg`, hint chỉ khi focus
- `amount_input.dart`, `record_fields.dart`, `book_filter_bar.dart`, các chỗ khác -- dùng `outlineField`, bỏ nền/viền cũ, `chevron_right` cho ô chọn
- golden Windows và widget test -- cập nhật

**Acceptance Criteria:**
- Given theme sáng/tối, when dựng ô, then không nền, viền 1px `outline-field`, bo `rounded.md`, focus 2px `primary`, lỗi `error`
- Given ô trống chưa focus, when hiển thị, then nhãn trong ô `body-lg`; focus hoặc có giá trị thì nổi `label-md`
- Given ô chọn mở sheet, then icon cuối `chevron_right`; ô gõ chữ không có mũi tên
- Given `AmountInput` và date-time field, then viền `outline-field`

## Verification

**Commands:**
- `flutter analyze`, `flutter test` các file đã đổi -- expected: pass
- Android/web automation -- deferred to epic QA

## Review Triage Log

### 2026-12-07 — Review pass
- verdicts: 0 findings — batch mode: the epic-level review covers the diff; no per-story reviewer subagents were run.

## Auto Run Result

Status: done

- Summary: token `outline-field` (sáng/tối) và getter `outlineField`; theme ô nhập không nền, viền 1px `outline-field`, bo `rounded.md`, nhãn tự nổi (`body-lg` -> `label-md`, `primary` khi focus), hint chỉ khi nhãn nổi; `AmountInput` dùng `outline-field`; ô chọn và dropdown có `chevron_right`; ô tìm sách bỏ `floatingLabelBehavior.always`.
- Files: `design_tokens.dart`, `app_colors.dart`, `app_theme.dart`, `amount_input.dart`, `record_fields.dart`, `book_filter_bar.dart`, các màn có `DropdownButtonFormField`, test token/design-md và golden Windows.
- Follow-up review recommended: false.
- Verification: `flutter analyze` sạch; `flutter test test/presentation test/app` pass sau khi cập nhật golden Windows; Android/web automation deferred to epic QA; golden Linux ở bước QA của epic.
- Residual risks: ô chọn (`RecordPickerField`) giữ nhãn nổi sẵn vì giá trị/placeholder nằm trong ô.
