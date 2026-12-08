---
title: 'Đầu Sổ ghim gọn trên điện thoại và máy tính'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '6c00b9301e87b649620222bc94f9fb0b36a47182'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Đầu Sổ gồm switcher, bộ chọn khoảng, ô tìm to, sáu chip lọc luôn hiện và thẻ tổng, cuộn đi theo danh sách; điện thoại chỉ thấy ít Giao dịch, S14 có dải tổng ở chân bảng.

**Approach:** Theo `epics.md` Story 4.14 (AC là nguồn chính) và DESIGN `book-toolbar`: `BookToolbar` ghim; compact ba hàng (switcher · khoảng + 🔍 + Bộ lọc có huy hiệu · `summary-strip`), ô tìm một hàng mở theo nút, sheet "Bộ lọc" sáu hàng, chỉ chip của trường đang lọc; expanded một hàng khoảng · ô tìm 320 · "Bộ lọc (n)" (popover), dải tổng trên bảng, hàng tiêu đề bảng dính.

## Boundaries & Constraints

**Always:** Màu từ `AppColors`; hằng số theo frontmatter DESIGN.md (`book-toolbar`); không đổi `BookFilter` (domain) và kết quả AND; hàng "Quỹ" và "Tài khoản tiền" là hai cách nhìn của cùng điều kiện tài khoản (loại `fund` và tài khoản loại Quỹ ở "Quỹ", phần còn lại ở "Tài khoản tiền"); "Khoảng thời gian" (Story 4.5) giữ như hàng thứ bảy cuối sheet để không mất tính năng; key cũ (`book-search`, `book-search-clear`, `book-filter-<field>`, `book-filter-<field>-clear`, `book-filter-option-…`, `book-filter-done`) giữ; chuỗi UI qua ARB `vi`/`en`; huy hiệu `on-primary` trên `primary`; cỡ chữ 200%: hàng 2 xuống dòng không cắt.

**Never:** Không token màu/typography mới; không chạy automation test, golden Linux hay full suite; không làm Notes (Story 11.3), "Chọn tất cả kết quả" (11.2); 🔍 và Bộ lọc chỉ ở cách xem Ngày (các cách xem khác không lọc, như cũ).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Compact, không lọc | 360 × 800, 100% | Đầu Sổ ≤ 180, ngày đầu bắt đầu ≤ y 260, ghim khi cuộn | — |
| Đầu quá cao | chữ lớn / ngang, đầu > 40% cửa sổ | Đầu cuộn theo nội dung, không ghim | — |
| Chạm 🔍 | — | Ô tìm một hàng, nhận tiêu điểm; ✕ xoá chữ; "Đóng tìm" / Back đóng và bỏ từ khoá; có chữ thì vẫn mở khi đổi cách xem | — |
| Bộ lọc | chọn Danh mục → Xong | Chip Danh mục + huy hiệu "1", đọc "Bộ lọc, đang lọc 1 điều kiện" | — |
| Mở Sổ có lọc sẵn | từ Báo cáo | chip và huy hiệu đúng | — |
| Expanded | 1280 × 800 | một hàng khoảng · ô tìm 320 · "Bộ lọc (n)" popover; dải tổng / thẻ Tài khoản tiền trên bảng; không dải ở chân; hàng tiêu đề dính | — |

</intent-contract>

## Code Map

- `lib/presentation/book/book_screen.dart` -- `BookBody` header (~285-307) thành `BookToolbar` + `BookPinnedLayout`; `_BookDayList` và các cách xem nhận `header` chỉ còn dòng Carry-over khi ghim
- `lib/presentation/book/book_toolbar.dart` (mới) -- `BookToolbar` (hàng, nút 🔍/Bộ lọc, huy hiệu, ô tìm mở/đóng, PopScope), `BookPinnedLayout` (ghim nếu ≤ 40% cao, vạch dưới khi cuộn)
- `lib/presentation/book/book_filter_bar.dart` -- tách logic mở menu (`_open`, `_pick`, `_valueOf`) thành hàm dùng chung; `BookFilterRow`; `BookFilterChips` chỉ chip đang lọc; mới `BookFilterSheet`-hàng "Bộ lọc" (sheet compact, popover expanded); `BookSearchField` thêm `autofocus`, `onClose`
- `lib/presentation/book/book_table.dart` -- bỏ `BookResultsStrip` ở chân; hàng tiêu đề dính; bỏ caption nhìn thấy
- `lib/presentation/theme/design_tokens.dart`, `test/support/design_md.dart` -- `BookToolbarTokens`; ARB `vi`/`en`
- Test: `book_filter_test`, `book_screen_test`, `book_table_test`, `layout_stress_test`, `contrast_test`, `private_fund_surfaces_test` cập nhật; mới `book_toolbar_design_md_test`, `book_toolbar_test`; `integration_test/app_test.dart` (chỉ `flutter analyze`)

## Tasks & Acceptance

**Execution:**
- `design_tokens.dart`, ARB -- hằng số và chuỗi -- AC test hằng số
- `book_filter_bar.dart` -- hàng lọc, sheet, popover, chip đang lọc -- AC Bộ lọc
- `book_toolbar.dart`, `book_screen.dart` -- đầu ghim compact/expanded, ô tìm -- AC đầu Sổ, 🔍
- `book_table.dart` -- dải trên, tiêu đề dính -- AC Book S14
- test, golden Windows -- cập nhật và thêm `book_filter_active_compact`, `book_table_filtered_expanded`

**Acceptance Criteria:**
- Given Sổ Ngày ở compact, 360 × 800, không lọc, when hiển thị, then đầu ≤ 180 và ngày đầu ≥ y 260 trở lên; ghim khi cuộn; không ghim khi > 40% cao
- Given nút 🔍/Bộ lọc/Back, then theo ma trận; huy hiệu đếm điều kiện (không đếm từ khoá)
- Given Book expanded, then bố cục một hàng, dải tổng trên bảng, không dải chân, thứ tự Tab theo UX-DR244
- Given 100/130/200% sáng/tối, then không cắt; huy hiệu ≥ 4.5:1
- Given test design, then hằng số `book-toolbar` khớp DESIGN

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

- Summary: `BookToolbar` + `BookPinnedLayout` (ghim nếu ≤ 40% chiều cao cửa sổ, vạch dưới khi cuộn); compact ba hàng (switcher · khoảng + 🔍 + Bộ lọc có huy hiệu · `summary-strip`), ô tìm một hàng (✕, "Đóng tìm", Back); sheet "Bộ lọc" (Loại · Danh mục · Tài khoản tiền · Quỹ · Người tạo · Tag, thêm hàng "Khoảng thời gian"), chỉ chip của trường đang lọc; expanded một hàng khoảng · ô tìm 320 · "Bộ lọc (n)" popover, dải tổng / thẻ Tài khoản tiền trên bảng, bỏ dải ở chân, hàng tiêu đề bảng dính.
- Files: `book_toolbar.dart` (mới), `book_filter_bar.dart`, `book_screen.dart`, `book_table.dart`, `book_period_selector.dart`, `design_tokens.dart`, ARB vi/en; test mới `book_toolbar_design_md_test`, `book_toolbar_test`; test, contrast, layout_stress, golden Windows (gồm `book_filter_active_compact`, `book_table_filtered_expanded`) cập nhật; `integration_test/app_test.dart` cập nhật (chỉ analyze).
- Review: 0 findings (no per-story reviewers in batch mode).
- Follow-up review recommended: false.
- Verification: `flutter analyze` sạch; `dart format` và `tool/check_imports.dart` OK; test của các file đã đổi (test/presentation/book, layout_stress, contrast, privacy) pass; Android/web automation deferred to epic QA; golden Linux ở bước QA của epic.
- Residual risks: ở cách xem Ngày, scope-note của dải tổng nằm ở chân danh sách (không ở đầu) để ngày đầu bắt đầu ≤ y 260; nhãn khoảng ở 360 × 100% có thể xuống hai dòng trong hàng 48; hàng "Khoảng thời gian" thêm vào sheet là hàng thứ bảy (giữ tính năng Story 4.5); tab Sổ giữ ô tìm mở (rỗng) sau khi rời tab vì trạng thái tab được giữ.
