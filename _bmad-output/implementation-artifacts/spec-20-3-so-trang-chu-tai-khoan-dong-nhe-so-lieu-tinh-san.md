---
title: 'Sổ, Trang chủ, Tài khoản: dòng nhẹ, số liệu tính sẵn'
type: 'refactor'
created: '2026-12-16'
status: 'done'
baseline_revision: 'eda7b2f38f9f82ca188025565d96a780620042da'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Sổ, Trang chủ và Tài khoản làm lại việc nặng ở mỗi lần dựng: mỗi `TransactionRow` watch 8–10 provider (cả sổ), mỗi lần định dạng tiền và ngày tạo formatter mới, Home, S24 và S26 chạy hàm tính trên cả sổ trong `build`. Sửa một ghi chú làm dựng lại cả danh sách.

**Approach:** Formatter tạo một lần mỗi ngôn ngữ; nhãn của hàng đến từ một provider có `==` theo giá trị; hàng watch hẹp bằng `.select`; khối ngày và thẻ Thùng rác chỉ dựng lại khi dữ liệu của chính nó đổi; Home, S24 và S26 đọc số liệu từ provider dẫn xuất; đo chữ trong hàng có bộ đệm LRU. (Epics.md Story 20.3, UX-DR506, UX-DR507.)

## Boundaries & Constraints

**Always:** không đổi thị giác, ARB, key, semantics, thứ tự tiêu điểm, luồng, thứ tự hay nội dung danh sách; chuỗi định dạng giống hệt trước; giá trị provider dẫn xuất có `==` theo giá trị; hiệu ứng mờ của thanh trên, thanh dưới, `bottom-action-bar` giữ nguyên; Windows golden hiện có không chụp lại.

**Never:** không `--update-goldens` cho golden cũ, không đổi `LedgerStore`/`LedgerWriter`/Firestore/Rules/Functions, không package mới, không chạy automation Android/web, không Linux golden.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Sửa ghi chú ở ngày A | Sổ › Ngày, ba ngày × 10 hàng | Chỉ hàng ngày A dựng lại (≤ 10), ngày B, C 0 hàng | — |
| Đổi trạng thái chờ đồng bộ | Một id vào `pendingIds` | Đúng 1 hàng dựng lại | — |
| Luồng thành viên phát lại cùng tên | `emitMembers` cùng giá trị | 0 hàng dựng lại | — |
| Home sửa ghi chú | Giao dịch gần đây đổi ghi chú | Period card, Số dư không dựng lại | — |
| Thùng rác | Sửa một Giao dịch đã xoá | Chỉ thẻ đó dựng lại | — |
| Provider số liệu | Sửa ghi chú / số tiền / ngoài Kỳ | Ghi chú: không báo; số tiền: báo đúng một lần; ngoài Kỳ: tổng Kỳ không báo | — |

</intent-contract>

## Code Map

- `lib/domain/money/money_format.dart`, `lib/domain/period/day_format.dart` -- formatter lưu theo `AppLanguage`; `numberFormatOfForTest`, `dayFormatOfForTest`, `dayMonthFormatOfForTest`.
- `lib/presentation/common/cached_formats.dart` -- formatter lưu cho `lib/presentation/` (import, sự kiện, AI connections).
- `lib/presentation/book/book_labels.dart` -- `BookLabelSource` (`==` theo tài khoản, Danh mục, sự kiện, tên thành viên); `book_providers.dart` -- `bookLabelSource`.
- `lib/presentation/book/transaction_row.dart` -- hàng watch hẹp (`pendingIds.select`, `ledgerScope.select(uid)`, `bookLabelSource`); đo chữ qua `lib/presentation/common/text_width_cache.dart` (LRU 512, khoá chuỗi + kiểu chữ + `TextScaler` + hướng; xoá khi font hệ thống đổi).
- `lib/presentation/common/memo.dart` -- `Memo` trả lại đúng widget cũ khi `inputs` bằng nhau; dùng ở `book_screen.dart` (khối ngày, `_DayItem` có `==`) và `trash/trash_screen.dart`.
- `lib/presentation/accounts/accounts_providers.dart` -- `accountLayout`, `accountBalances`, `homePeriodTotals`, `netWorthSeries`, `accountGroupsInUse`, `deletedAccountCount`, `accountDaysView`/`accountMonthsView`/`accountYearsView`; `lib/domain/accounts/account_layout.dart` thêm `==`.
- `home/home_body.dart`, `accounts/money_accounts_screen.dart`, `accounts/account_detail_screen.dart`, `accounts/net_worth_chart.dart` (`NetWorthTrendChart`, `RepaintBoundary`) -- đọc provider thay vì tính trong `build`.
- Test: `test/domain/{money,period}`, `test/presentation/accounts/accounts_providers_test.dart`, `book/book_rebuild_test.dart`, `book/book_label_source_test.dart`, `trash/trash_rebuild_test.dart`, `common/{text_width_cache,memo}_test.dart`; `integration_test/app_test.dart` bước `book_after_edit_perf`.

## Tasks & Acceptance

**Execution:**
- Formatter, nhãn, hàng, khối ngày, Thùng rác, Home/S24/S26, bộ đệm đo chữ -- như Code Map -- giảm việc dựng lại.
- Tests mới như Code Map; integration step chỉ kiểm bằng `flutter analyze`.

**Acceptance Criteria:**
- Given sửa ghi chú một Giao dịch, when sổ cập nhật, then `accountLayout`, `accountBalances`, tổng Kỳ Home, `netWorthSeries` không báo listener; sửa số tiền báo đúng một lần.
- Given Sổ › Ngày ba ngày, when sửa ghi chú ở ngày A, then hàng ngày B, C dựng lại 0 lần.
- Given golden hiện có, then không đổi (759 test book/home/accounts/trash xanh).

## Spec Change Log

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 24 findings — high 0, medium 3, low 4, false 3, maybe-false 0 (rest merged or accepted as design notes)
- findings:
  - `[medium]` `patch` Home totals and net worth read the clock once and stay on the old day past midnight — `homePeriodTotals` and `netWorthSeries` now also watch `appTodayProvider` (invalidated after midnight); netWorth uses it as `today`.
  - `[medium]` `patch` `BookLabelSource.==` tested only for an added account — `book_label_source_test.dart` now covers a renamed category, an added and a renamed event, and a renamed member.
  - `[low]` `patch` `Memo` keeps the old child after a hot reload — `reassemble()` clears the cache.
  - `[low]` `patch` integration step could tap the row under the "saved" snackbar — waits for the snackbar to go first.
  - `[medium]` `reject` `BookLabelSource` may serve a stale snapshot — `BookLabels` reads only accounts, categories, events and `transferCountsAsExpense` (accounts); the read-set is documented on the class and tested per field.
  - `[low]` `reject` text-width cache and fonts loaded later — fonts are bundled (pubspec, no google_fonts); the cache also clears on `systemFonts` changes.
  - `[low]` `reject` `NetWorthTrendChart` empty guard — `netWorthTrend` returns at least one point; the guard only covers "no household yet".
  - `[low]` `reject` S26 header still watches the whole snapshot — a single `Consumer`, not a row or the list; stated in Design Notes.
  - `[low]` `reject` `accountBalances` has no caller — required by the story text for Story 20.4; tested.
  - `[false]` `reject` rebuild test bound `<= 10` too loose — it is the AC's own bound (rows of day A); the other-day assertion is exact.
  - `[false]` `reject` formatter caches duplicated in `domain/` — `domain/` stays pure Dart (`meta` already a dependency of `domain/`); presentation helper is a separate layer.
  - `[false]` `reject` S26 `gone()` second path untested — it is only reachable when the outer account select is already null.
  - `[low]` `reject` more per-surface tests (search, S26, S27, S49 rows) — they share `TransactionRow`; tested at Book, Home and Trash.
  - `[low]` `reject` spec status / Verification list — updated in this pass.

## Design Notes

- **[ASSUMPTION — Claude đề xuất: giữ nguyên `ClipRRect` ở `day_group.dart`]** Bỏ lớp clip làm nền hover/chọn và splash của hàng đầu/cuối tràn góc bo; pipeline không người không tự đánh giá được "lệch nhưng trông như nhau", nên giữ mã cũ.
- **[ASSUMPTION — Claude đề xuất: khối ngày dùng `Memo` thay cho family theo ngày]** Epics chỉ nêu family là ví dụ; `BookDay`, ghi chú ngày có `==` nên `Memo` trên `_DayItem` đạt cùng kết quả mà không tra O(số ngày) cho mỗi ngày.
- `BookLabels` vẫn dựng trong hàng (một đối tượng nhẹ, tra cứu lười) từ `BookLabelSource` dùng chung, vì cần `AppLocalizations` của context.
- S26: phần đầu (`_AccountHeader`) vẫn đọc ảnh chụp sổ trong một `Consumer` riêng; danh sách không watch cả sổ.
- `accountBalances` provider có sẵn cho Story 20.4 (bảng chọn Tài khoản tiền); chưa có người dùng trong màn nào.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed` on the changed Dart files, `dart run build_runner build` -- expected: clean
- `flutter analyze` -- expected: no issues
- `flutter test` trên các file đã đổi (domain money/period, book, home, accounts, trash, common, events, sync, settings, import_export) -- expected: pass
- `dart run tool/check_imports.dart` -- expected: OK
- Automation (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

Summary: formatters of `formatMoney*` and the day functions are built once per language; `TransactionRow` and `TrashRow` take names from `bookLabelSource` (value `==`) and watch only their own pending and scope state; Book day blocks and Trash cards rebuild only when their own data changes (`Memo`); Home, S24 and S26 read `accountLayout`, `homePeriodTotals`, `netWorthSeries`, `accountGroupsInUse`, `deletedAccountCount` and the S26 day, month and year view families; row text measuring uses an LRU cache; `accountBalances` is ready for Story 20.4.

Files: see Code Map. New tests listed there; `integration_test/app_test.dart` step `book_after_edit_perf` (analyze only).

Review: 4 layers, 24 findings; 4 patched (midnight dependency, label-source tests, `Memo.reassemble`, integration snackbar wait), 0 deferred, the rest rejected with reasons above. Follow-up review recommended: false.

Verification: `flutter analyze` clean; `check_imports` OK; format clean; the changed-file tests (domain money, period, accounts; presentation book, home, accounts, trash, common, events, sync, settings, import_export) pass, 1700+ tests, existing Windows goldens untouched. Automation (`integration_test`) deferred to epic QA; Linux goldens at epic QA.

Residual risks: `ClipRRect` of `day_group.dart` kept (see Design Notes); `BookLabels` is still built per row from the shared source; S26 header reads the whole snapshot in one `Consumer`; the integration step is checked by analyze only.
