---
title: 'Story 11.5: Thao tác bàn phím trên máy tính'
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: '60c44c1e584f7ec4c4ea63c61a2a07cd21358f91'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-11-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Bàn phím trên bản web expanded mới đi được một phần: `BookTable` đã có một điểm Tab, ↑/↓/Home/End/PageUp/PageDown, Space, Enter, Esc (Story 4.14 và 11.2), nhưng chưa có link "Bỏ qua tới bảng Giao dịch", Shift+Tab sang `batch-action-bar`, phím `N` và `/`, Enter / Ctrl+Cmd+Enter để Lưu ở form ghi, tiêu điểm về hàng mới sau Lưu, và chưa có danh sách phím tắt.

**Approach:** Một "trung tâm tiêu điểm" nhỏ (`KeyboardHub`, Provider thuần) để các màn đăng ký chỗ nhận tiêu điểm (bảng, ô tìm, thanh chọn nhiều); lớp phím tắt ở khung shell; link bỏ qua ở khung sidebar; xử lý Enter / Ctrl+Enter ở form S11; hộp thoại "Phím tắt" trong menu người dùng ở sidebar.

## Boundaries & Constraints

**Always:**
- Phím tắt chỉ bắt khi tiêu điểm không ở ô nhập (không `EditableText`), không có Ctrl/Alt/Meta; `N` chỉ khi được ghi (`canRecordProvider`); `/` chỉ khi Sổ đang có ô tìm (đã đăng ký).
- Link "Bỏ qua tới bảng Giao dịch" là điểm Tab đầu tiên của khung sidebar (expanded), chỉ thấy khi nhận tiêu điểm, chạm/Enter chuyển tiêu điểm vào `BookTable`; không hiện khi Sổ không có bảng.
- Shift+Tab từ bảng khi đang chọn nhiều đưa tiêu điểm tới `batch-action-bar`; Esc bỏ chọn tất cả (đã có ở `BookSelectionLayer`, giữ nguyên, thêm test).
- Form S11: Enter = Lưu khi tiêu điểm ở ô nhập một dòng (ô số tiền đã có); ở ô ghi chú nhiều dòng Enter xuống dòng; Ctrl/Cmd+Enter = Lưu ở mọi trường. Sau Lưu ở form mở trên expanded, tiêu điểm về hàng mới của `BookTable` (nếu có), không thì về nút đã mở form.
- Danh sách phím tắt: mục "Phím tắt" trong menu người dùng ở sidebar mở hộp thoại liệt kê phím.
- Chuỗi chỉ qua ARB (`vi`, `en`); icon `Symbols.*_rounded`; không mã màu viết thẳng; không phát sinh quyền mới, không đổi dữ liệu hay Rules.

**Never:** chạy `flutter test integration_test`/`flutter drive`/full suite; golden Linux; ghi dữ liệu số tiền/ghi chú vào log; `Icons.*`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior |
|----------|--------------|---------------------------|
| Tab đầu | Expanded, Sổ | Tiêu điểm vào link bỏ qua; Enter → vào bảng |
| `N` | Tiêu điểm trong bảng / thân trang, Chủ hộ | Mở S11 tab Chi |
| `N` | Người xem | Không làm gì |
| `N` | Gõ trong ô tìm | Gõ chữ `n`, không mở form |
| `/` | Sổ, không ở ô nhập | Tiêu điểm vào ô tìm (compact: mở ô tìm) |
| Shift+Tab | Bảng, đang chọn | Tiêu điểm tới thanh chọn nhiều |
| Ctrl/Cmd+Enter | Bất kỳ trường S11 | Lưu |
| Enter | Ghi chú nhiều dòng | Xuống dòng, không Lưu |
| Sau Lưu | S11 mở từ nút trên Sổ expanded | Hàng mới có tiêu điểm |

</intent-contract>

## Code Map

- Mới `lib/presentation/shell/keyboard_hub.dart`: `KeyboardHub` (ValueNotifier cho tiêu điểm bảng, hàm focus ô tìm, FocusNode thanh chọn nhiều, `savedTransactionId`, `focusRow`), `keyboardHubProvider`; `KeyboardShortcutsLayer` (N, /); `SkipToTableLink`; `showKeyboardShortcutsDialog`.
- `lib/presentation/shell/app_shell.dart`: `AppShell._layout` và `SidebarFrame` bọc `KeyboardShortcutsLayer`; `SidebarFrame` thêm `SkipToTableLink` (đầu thứ tự Tab).
- `lib/presentation/shell/app_sidebar_nav.dart`: `_AccountMenuButton` thêm mục "Phím tắt".
- `lib/presentation/book/book_table.dart`: đăng ký tiêu điểm bảng và `focusRow`; Shift+Tab → thanh chọn nhiều; `_reveal` đã cuộn tránh vùng dính.
- `lib/presentation/book/book_selection.dart`: `BatchActionBar` gắn `FocusNode` của hub vào nút ✕.
- `lib/presentation/book/book_toolbar.dart`, `book_filter_bar.dart` (`BookSearchField.focusNode`): đăng ký "tới ô tìm".
- `lib/presentation/record/record_form_screen.dart` (~L2024 `CallbackShortcuts`, `_saved`): Enter / Ctrl+Cmd+Enter; ghi `savedTransactionId`. `lib/presentation/record/open_record_form.dart`: sau khi đóng, tiêu điểm về hàng mới.
- ARB `app_vi.arb` / `app_en.arb`; test `test/presentation/...`.

## Tasks & Acceptance

**Execution:**
- Hub + lớp phím tắt + link bỏ qua + hộp thoại phím tắt; nối vào shell và sidebar.
- Bảng, thanh chọn nhiều, ô tìm đăng ký vào hub; Shift+Tab; `focusRow` sau Lưu.
- Form S11: Enter/Ctrl+Cmd+Enter, ghi id vừa lưu.
- ARB vi/en; widget test cho từng hành vi; `integration_test/app_test.dart` thêm bước bàn phím (chỉ `flutter analyze`).

**Acceptance Criteria:**
- Given Sổ expanded, when nhấn Tab lần đầu, then tiêu điểm ở link "Bỏ qua tới bảng Giao dịch" và Enter đưa vào bảng.
- Given đang chọn hàng, when Shift+Tab ở bảng, then tiêu điểm ở thanh chọn nhiều; Esc bỏ chọn tất cả.
- Given tiêu điểm không ở ô nhập, when gõ `N` hoặc `/`, then mở Giao dịch mới hoặc tới ô tìm; trong ô nhập thì không.
- Given S11, when Ctrl/Cmd+Enter ở mọi trường hoặc Enter ngoài ghi chú, then Lưu; hàng mới nhận tiêu điểm trong bảng.
- Given menu người dùng, when chọn "Phím tắt", then hộp thoại liệt kê phím tắt.

## Spec Change Log

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: 31 findings — high 0, medium 2, low 3, false 6, maybe-false 0 (the rest are remarks without a defect at the cited place)
- findings:
  - `[medium]` `patch` Hub kept the Book table and search registered while another tab is on show (IndexedStack): skip link and `/` acted on a hidden Book — now they check `TickerMode`; compact search opener too.
  - `[medium]` `patch` Missing tests for `N` on a compact window — test added.
  - `[low]` `patch` `savedTransactionId` written by a full-screen form stayed stale — written only for panels.
  - `[low]` `patch` Integration test left the 1280x800 window on failure — `addTearDown` added.
  - `[false]` `reject` Ctrl+Enter key repeat or amount Enter saves twice — `_save` sets `_busy` synchronously before any await and returns when busy.
  - `[false]` `reject` `N` opens a second form over an open dialog — dialog focus is not under the shell's focus node.
  - `[false]` `reject` Enter in the note suggestion field saves — the field is multi-line and handles Enter first.
  - `[low]` `reject` Skip link only on the first Tab / not on Shift+Tab, hard-coded key names in the shortcut list, no turn-off for single-key shortcuts, copy-flow focus test, `focusRow` polling when the row is filtered out, hub unit tests — spec asks only for the first Tab stop; key names are universal; filtered row falls back to the table focus; no named harm worth the added complexity.

## Auto Run Result

Status: done

- Summary: skip link "Bỏ qua tới bảng Giao dịch", `N` and `/` shortcuts, Shift+Tab from the table to the batch bar, Enter and Ctrl/Cmd+Enter to save in S11, focus on the new row after a save, "Phím tắt" dialog in the user menu, through a small `KeyboardHub`.
- Files: `lib/presentation/shell/keyboard_hub.dart` (new), `app_shell.dart`, `app_sidebar_nav.dart`, `book_table.dart`, `book_selection.dart`, `book_toolbar.dart`, `book_filter_bar.dart`, `record_form_screen.dart`, `open_record_form.dart`, ARB vi/en, `test/presentation/shell/keyboard_test.dart`, `integration_test/app_test.dart`.
- Review: 4 patches applied (2 medium, 2 low), 0 deferred, rest rejected with reasons above. followup_review_recommended: false.
- Verification: `flutter analyze` clean, `dart format` no change, `check_imports` OK; tests of shell, book table/selection and record pass. `flutter test integration_test`: deferred to epic QA.
- Residual risks: Enter versus Vietnamese IME composition needs a real-browser check; native browser Tab not exercised; the filter popover and table row keys are from Stories 4.14 and 11.2 and not re-tested here.

## Design Notes

Không dùng `Shortcuts` toàn cục vì chúng chỉ nhận phím khi có tiêu điểm bên dưới; lớp phím tắt tự `autofocus` một nút không tham gia Tab để vẫn nhận phím khi chưa có gì được chọn.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- không file nào đổi
- `flutter analyze` -- không lỗi
- `dart run tool/check_imports.dart` -- pass
- `flutter test` chỉ các file test đã đổi/thêm -- pass
- `flutter test integration_test` -- deferred to epic QA
