---
title: 'Danh sách Giao dịch gom theo ngày và thẻ tổng gọn'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '64bd65373218785a17f4cbacc858bca8796cdc1d'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Mỗi Giao dịch là một thẻ ba dòng có bóng riêng, thẻ Kỳ to lặp dải ngày và có hai dòng chú thích phạm vi; một màn điện thoại chỉ thấy ít Giao dịch.

**Approach:** Theo `epics.md` Story 4.13 (AC là nguồn chính, đọc đủ) và DESIGN.md (`transaction-row`, `day-group`, `summary-strip`, `scope-note`, `summary-card` biến thể Home, `period-selector`): khối `day-group` mỗi ngày, hàng hai tầng gọn, `summary-strip` một hàng ở Sổ, `scope-note` một dòng + ⓘ, Period card Home gọn, bỏ dòng "Kỳ bắt đầu ngày N" dưới bộ chọn khoảng.

## Boundaries & Constraints

**Always:** Màu từ `AppColors` của chủ đề, không hex; hằng số theo frontmatter DESIGN.md (minHeight 56, icon 36, padding `space-sm-md space-md`, `currency-body` 600, divider 1px `outline-variant` thụt 64, khối cách `space-sm`); key và finder cũ của hàng (`book-row-…`, `home-recent-…`, `account-detail-tx-…`) giữ nguyên; nhãn đọc của hàng vẫn một câu (`BookLabels.spokenSentence`); khối và đường kẻ là trang trí (ExcludeSemantics); chuỗi UI qua ARB `vi` và `en`, dùng lại `homePeriodScope…`; cỡ chữ ≥ 130%: ghi chú xuống tầng riêng, dải xếp dọc, không cắt số; Carry-over nằm ngoài khối; số tiền là `Money` nguyên, không double.

**Never:** Không token màu/typography mới; không sửa `design_tokens_test.dart`; không làm đầu Sổ ghim (4.14), Báo cáo (4.16), S26 strip (4.18), `day-note-card` (11.3), "Chọn tất cả kết quả" (11.2); widget S39 không dùng `scope-note`; không chạy automation test, golden Linux hay full suite; S14 (bảng, expanded) không dùng khối ngày.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Sổ › Ngày | Kỳ có Giao dịch | Mỗi ngày một `day-group`: tiêu đề ngày, hàng cách đường kẻ; `summary-strip` Thu · Chi · Còn lại (gồm Carry-over khi bật) | — |
| Tuần/Tháng | Khoảng có Giao dịch | `summary-strip`, Còn lại không gồm Carry-over | — |
| Tìm/lọc | Có kết quả | Dải "Tổng của kết quả": "N Giao dịch khớp", không Carry-over | Không khớp: dải 0 + "Không có Giao dịch khớp." |
| Chữ ≥ 130% | Hàng dài, số lớn | Ghi chú xuống tầng riêng, dải xếp ba hàng, số không cắt | 200% không tràn |
| Hàng bị từ chối | Sync rejected | Vạch `error` 4px trái trong hàng, trong khối | — |
| Home | Có Giao dịch | "Giao dịch gần đây": một khối không tiêu đề ngày, giờ → ngày ngắn nếu không phải hôm nay | Rỗng giữ chữ cũ |

</intent-contract>

## Code Map

- `lib/presentation/book/transaction_row.dart` -- viết lại `TransactionRow` (bỏ nền/bo/bóng, 2 tầng, `transactionRowMinHeight` 64→56, icon 36, `currency-body` 600, ghi chú xuống tầng riêng từ 130%); giữ `_RejectedEdge` (vạch trong hàng), `BookAmount`, `RowTag`, `transactionTags`
- `lib/presentation/book/day_group_header.dart` -- tiêu đề của Story 4.12; thành đầu khối
- `lib/presentation/book/book_screen.dart` -- `BookBody` (card/header, ~dòng 261-310), `_BookDayList._items` (~548-583: gom `BookDay` + entries thành khối, giữ key `book-day-…`/`book-row-…` và `findChildIndexCallback`); `PeriodCard` → `summary-strip`
- `lib/presentation/accounts/account_detail_screen.dart` -- ~360-430: S26/S27 cùng khối ngày (không đổi phần đầu S26 của 4.18)
- `lib/presentation/home/period_card.dart` -- `PeriodCard` biến thể Home gọn (heading "Kỳ này · range · Ngày N/M", ô Thu/Chi không icon, `scope-note`, cao ≤ ~180); Reports (`reports_screen.dart` ~345) giữ thẻ nhưng chú thích là `scope-note`
- `lib/presentation/home/home_body.dart` -- ~195-310: heading "Kỳ này" là eyebrow của thẻ, "Giao dịch gần đây" một khối
- `lib/presentation/book/book_period_selector.dart` -- bỏ caption (~49-66, 213); `reportRangeCaption` thành dòng phụ của hàng "Tháng (Kỳ)" ở sheet "Khoảng báo cáo"
- `book_calendar.dart`, `book_period_rows.dart`, `book_summary.dart`, `book_skeleton.dart`, `trash_screen.dart`, `sync_review_screen.dart` -- dùng `TransactionRow`/thẻ; theo hàng gọn, bỏ thẻ cũ, thêm dải
- Mới: `day_group.dart`, `summary_strip.dart`, `scope_note.dart` (+ sheet "Con số này gồm gì") trong `lib/presentation/book/` hoặc `common/`; `design_tokens.dart`, `test/support/design_md.dart`; ARB `vi`/`en`
- Test cập nhật: `transaction_row_test`, `book_summary_test`, `book_screen_test`, `home_body_test`, `account_detail_screen_test`, `book_period_selector_test`, `layout_stress_test`, `contrast_test`; mới `day_group_design_md_test`, `summary_strip_test`, `scope_note_test`; `integration_test/app_test.dart` (bước Sổ: khối ngày, dải, ⓘ, tìm → "Tổng của kết quả"; chỉ `flutter analyze`)

## Tasks & Acceptance

**Execution:**
- `transaction_row.dart`, `day_group.dart`, `book_screen.dart`, `account_detail_screen.dart`, `home_body.dart` -- hàng gọn trong khối ngày ở Sổ, S26, S27, Home -- AC khối + hàng
- `summary_strip.dart`, `book_screen.dart` -- dải Thu · Chi · Còn lại, biến thể kết quả, xếp dọc ≥ 130%, nhãn đọc một nhóm -- AC dải
- `scope_note.dart`, `period_card.dart`, `reports_screen.dart` -- chú thích một dòng + ⓘ + sheet (hộp thoại ở expanded), tiêu điểm về ⓘ -- AC scope-note
- `period_card.dart`, `home_body.dart` -- Period card Home gọn -- AC Home
- `book_period_selector.dart` -- bỏ caption, dòng phụ trong sheet -- AC selector
- test, golden Windows -- cập nhật và thêm (design_md, contrast theo chủ đề sáng/tối, layout_stress 100/130/200%); thêm golden `book_day_compact_200`, `book_calendar_compact`; chụp lại golden Windows của màn đã đổi

**Acceptance Criteria:**
- Given Sổ › Ngày, Lịch (danh sách ngày), tìm/lọc, S26, S27, when có Giao dịch, then mỗi ngày một `day-group` theo DESIGN, Carry-over ngoài khối
- Given một hàng, when dựng ở 100%/130%/200%, then hai tầng theo DESIGN, số tiền không cắt, biến thể (Chuyển khoản, điều chỉnh, chờ đồng bộ, bị từ chối, Quỹ riêng người khác, "Không tính vào tổng") giữ nguyên
- Given Sổ ở Ngày, Lịch, Tuần, Tháng, Tổng kết, then `summary-strip` thay thẻ to; khi tìm/lọc là "Tổng của kết quả" + "N Giao dịch khớp"
- Given thẻ/dải tổng của Home, Sổ, Báo cáo, then `scope-note` một dòng + ⓘ "Giải thích con số" mở sheet "Con số này gồm gì", đóng trả tiêu điểm về ⓘ
- Given Home, then Period card gọn cao ≤ ~180 ở 360×800; heading "Kỳ này" vẫn là heading cho trình đọc
- Given `period-selector`, then không có "Kỳ bắt đầu ngày N" dưới khoảng; nó là dòng phụ ở sheet
- Given test design đọc frontmatter, then hằng số `transaction-row`, `day-group`, `summary-strip`, `scope-note` khớp DESIGN; hằng số cũ bị bỏ

## Spec Change Log

## Review Triage Log

### 2026-12-08 — Review pass
- verdicts: 0 findings — batch mode: the epic-level review covers the diff; no per-story reviewer subagents were run.

## Design Notes

Khối ngày là phần trang trí (nền, bo, bóng, đường kẻ) quanh header + hàng. Trong `SliverList.builder` có thể giữ danh sách phẳng và để mỗi mục tự vẽ nền/đường kẻ/bo góc theo vị trí (đầu, giữa, cuối), tránh danh sách lồng làm mất key và lazy build. Vạch từ chối `error` bo theo góc khối khi hàng ở đầu/cuối.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `flutter analyze`, `dart run tool/check_imports.dart` -- expected: pass
- `flutter test` các file đã đổi (test/presentation/book, home, accounts, theme, layout_stress) -- expected: pass
- `flutter test --update-goldens` chỉ cho màn đã đổi (Windows)
- Android/web automation -- deferred to epic QA (`integration_test/app_test.dart` chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

- Summary: khối `day-group` mỗi ngày (Sổ › Ngày, S26/S27, Home "Giao dịch gần đây" không tiêu đề ngày), `TransactionRow` hai tầng gọn (minHeight 56, icon 36, `currency-body` 600, ghi chú xuống tầng riêng từ 130%), `SummaryStrip` thay thẻ Kỳ to ở Sổ (Ngày, Lịch, Tuần, Tháng, Tổng kết; "Tổng của kết quả" khi tìm/lọc), `ScopeNote` một dòng + ⓘ mở sheet "Con số này gồm gì", Period card Home gọn, bỏ dòng "Kỳ bắt đầu ngày N" dưới bộ chọn khoảng (vào sheet "Khoảng báo cáo").
- Files: `day_group.dart`, `summary_strip.dart`, `scope_note.dart` (mới), `transaction_row.dart`, `book_screen.dart`, `account_detail_screen.dart`, `home_body.dart`, `period_card.dart`, `book_period_selector.dart`, `book_skeleton.dart`, `design_tokens.dart`, ARB vi/en; test mới `day_group_design_md_test`, `day_group_test`, `summary_strip_test`, `scope_note_test`; test, contrast, layout_stress và golden Windows cập nhật; `integration_test/app_test.dart` cập nhật (chỉ analyze).
- Review: 0 findings (no per-story reviewers in batch mode); patches 0, deferred 0.
- Follow-up review recommended: false.
- Verification: `flutter analyze` sạch; `dart format` và `tool/check_imports.dart` OK; test của các file đã đổi pass; Android/web automation deferred to epic QA; golden Linux ở bước QA của epic.
- Residual risks: heading Home dùng `label-md` (theo `summary-card.eyebrowTypography`) thay vì `label-lg` của epics để thẻ ≤ ~190; mỗi ngày là một mục lazy nên ngày có hàng trăm Giao dịch mất lazy theo hàng; Reports giữ `PeriodCard` cũ (chỉ đổi sang `scope-note`) đến Story 4.16; Trash giữ thẻ riêng; key ARB `homePeriodHeading` không còn dùng.
