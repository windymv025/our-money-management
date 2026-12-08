---
title: 'Story 10.2: Ngân sách so với thực chi'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '8b20a9190272c3b7418874763d15004337442d95'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-10-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-10-1-dat-ngan-sach-theo-danh-muc.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Tab Ngân sách (S18) chỉ liệt kê hạn mức; chưa cho biết mỗi Danh mục đã chi bao nhiêu, còn bao nhiêu hay vượt bao nhiêu, và không chọn được Kỳ khác. Sổ › Tổng kết chưa có khối Ngân sách.

**Approach:** Hàm thuần `budgetProgress` trong `lib/domain/budgets/` so hạn mức hiệu lực (`effectiveBudget`) với thực chi lấy từ chính `categoryBreakdown` của Báo cáo (cùng khoảng, cùng cờ loại Giao dịch điều chỉnh). Tab Ngân sách vẽ: tóm tắt bằng chữ → hàng tổng → `budget-bar` mỗi Danh mục có Ngân sách → "Chưa đặt" → chú thích → "Xem dạng bảng"; có bộ chọn Kỳ ‹ ›. Sổ › Tổng kết thêm bản rút gọn.

## Boundaries & Constraints

**Always:**
- Thực chi của Danh mục gốc = `CategoryShare.amount` của `categoryBreakdown(kind: expense)` cho khoảng của Kỳ (gồm Danh mục con; số âm trừ thẳng; quy đổi tiền chính theo tỷ giá đã lưu; theo quyền xem, nên không có Quỹ riêng của người khác). Dòng Chuyển khoản tính như Chi (`isAccount`) KHÔNG vào Ngân sách theo Danh mục. Danh mục đã xoá hoặc Danh mục Thu bị bỏ qua.
- Kỳ chọn được bằng ‹ › (trạng thái phiên, `keepAlive`, về mặc định khi đổi Hộ; chỉ lưu một ngày neo, không lưu ranh giới); nhãn Kỳ = `periodLabelOf(periodOf(neo))`. Hạn mức hiệu lực: `effectiveBudget` (kể cả "Sao từ Kỳ trước"). Còn = hạn mức − thực chi; Vượt khi thực chi > hạn mức; phần dư/vượt không chuyển Kỳ sau.
- Công tắc "Loại Giao dịch điều chỉnh" của tab Báo cáo (`ReportsChoice.excludeAdjustments`) áp cho tab Ngân sách (hiện công tắc cũ ngay trong tab và ghi "Đã loại Giao dịch điều chỉnh" khi bật) và cho khối ở Sổ › Tổng kết dùng cùng giá trị.
- `budget-bar`: cao 12, bo `full`, nền `surface-container`, phần trong hạn mức `primary`, phần vượt `expense` cách 2px (`surface-container-lowest`); độ dài đầy = max(đã chi, hạn mức); dòng chữ "Còn X" hoặc "Vượt X" kèm biểu tượng khi vượt (`expense-text`); mỗi hàng "tên Danh mục" + "đã chi / hạn mức"; một mục cho trình đọc màn hình; không cắt ở chữ 200% (`minHeight`, cho xuống dòng).
- Thứ tự tab: dòng tóm tắt chữ ("1 Danh mục vượt Ngân sách: Ăn uống, vượt 600.000 ₫"; nhiều Danh mục: đếm, liệt kê tên, tổng số vượt; không vượt: "Không có Danh mục nào vượt Ngân sách"; chưa đặt gì: "Chưa đặt Ngân sách cho Kỳ này") → hàng tổng (tổng đã chi của các Danh mục có Ngân sách / tổng hạn mức, kèm Còn/Vượt) → các `budget-bar` → Danh mục chưa có Ngân sách ghi "Chưa đặt", không có thanh → chú thích "Không gồm Quỹ riêng của người khác" → nút "Xem dạng bảng" (đổi sang bảng Danh mục · Hạn mức · Đã chi · Còn/Vượt, nút đổi lại "Xem dạng thanh"). Chủ hộ vẫn có "Sửa Ngân sách" và chạm hàng để sửa (giữ từ 10.1, dùng nhãn Kỳ đang xem).
- Sổ › Tổng kết (`BookSummary`): khi khoảng đang xem là một Kỳ (`kind == period`) và có Danh mục có Ngân sách, thêm khối heading "Ngân sách so với thực chi" bản rút gọn (hàng tổng + `budget-bar`, không cảnh báo, không "Chưa đặt"); ẩn khi không có Ngân sách. Không có cảnh báo vượt (FR-29 là P2).
- Mọi chuỗi qua ARB `vi` và `en` (và `test/support/long_text_localizations.dart` nếu cần); icon `Symbols.*_rounded`; code, comment tiếng Anh thường dùng; domain là Dart thuần; không log số tiền hay tên; tiền chính của Hộ làm đơn vị.

**Never:** cảnh báo/thông báo vượt Ngân sách; Tab Xu hướng (10.3); lưu thực chi hay số dư; query Firestore riêng; sửa Rules/ghi dữ liệu; chạy `flutter test integration_test`/`flutter drive`/full suite; golden Linux; file sinh không commit.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Vượt | Ăn uống hạn mức 1.000.000, chi 1.600.000 | Thanh đầy, phần vượt đỏ, "Vượt 600.000 ₫"; tóm tắt "1 Danh mục vượt Ngân sách: Ăn uống, vượt 600.000 ₫" | — |
| Còn | Hạn mức 1.000.000, chi 800.000 | "Còn 200.000 ₫", không vượt | — |
| Đúng hạn mức | Chi = hạn mức | "Còn 0 ₫", không vượt | — |
| Chưa đặt | Danh mục Chi không có Ngân sách | Dòng "Chưa đặt", không thanh, không vào tổng | — |
| Hoàn tiền | Tổng Chi của Danh mục âm | Thực chi âm trừ thẳng, Còn = hạn mức + số hoàn; thanh rỗng | — |
| Chuyển khoản tính như Chi | Có dòng `isAccount` | Không xuất hiện trong Ngân sách | — |
| Loại điều chỉnh | Bật công tắc | Thực chi như Báo cáo khi bật; ghi "Đã loại Giao dịch điều chỉnh" | — |
| Kỳ khác | Bấm ‹ | Kỳ trước: khoảng ngày, nhãn, hạn mức (có thể "Sao từ Kỳ trước") và thực chi đổi theo | — |
| Kỳ chưa có Ngân sách nào | Không hạn mức | Tóm tắt "Chưa đặt…"; Tổng kết ở Sổ không hiện khối | — |

</intent-contract>

## Code Map

- `lib/domain/budgets/budget_use_cases.dart` L25 `effectiveBudget`, `lib/domain/budgets/budget.dart` -- hạn mức hiệu lực. Thêm `lib/domain/budgets/budget_progress.dart` (mới): `BudgetLine`, `BudgetProgress`, `budgetProgress(...)`.
- `lib/domain/reports/category_breakdown.dart` L285 `categoryBreakdown` -- nguồn thực chi (không sửa); `CategoryShare.isAccount`.
- `lib/domain/period/period.dart` `periodOf`, `periodLabelOf`, `currentPeriod`; `lib/domain/period/calendar_day.dart`, `day_range.dart`.
- `lib/presentation/budgets/budget_tab.dart` -- tab hiện tại (hàng hạn mức); viết lại thành tab so với thực chi + bộ chọn Kỳ; thêm `budget_bar.dart` (mới, widget `BudgetBar`/`BudgetTotalRow` dùng chung tab và Tổng kết), `budget_providers.dart` (mới, notifier Kỳ đang xem `@Riverpod(keepAlive: true)` khuôn `ReportsSelection`, và provider `budgetProgressProvider` đọc `bookSnapshotProvider`/`reportsSelectionProvider`), `budget_labels.dart`.
- `lib/presentation/reports/reports_screen.dart` L~170 nhánh `primary == budget`, `_AdjustmentsSwitch` (private) -- truyền công tắc vào `BudgetTab` qua tham số để dùng lại; `reports_providers.dart` `ReportsChoice.excludeAdjustments`.
- `lib/presentation/book/book_summary.dart` -- thêm khối "Ngân sách so với thực chi" dưới khối "Chi theo Tài khoản tiền"; `book_providers.dart` `BookView.kind/range/currency`.
- `lib/l10n/app_vi.arb`, `app_en.arb` (khối `budget*` ~L1789), `test/support/long_text_localizations.dart`; `integration_test/app_test.dart` `_budgets` -- thêm bước kiểm thanh/Vượt (chỉ `flutter analyze`).
- Test mẫu: `test/domain/budgets/budget_use_cases_test.dart`, `test/presentation/budgets/budgets_test.dart` (+ golden Windows `goldens/windows/budget_tab_compact.png`), `test/presentation/book/` summary test, `test/support/ledger_seed.dart` (`seedBudget`, seed giao dịch).

## Tasks & Acceptance

**Execution:**
- `lib/domain/budgets/budget_progress.dart` -- `budgetProgress` thuần: dòng có hạn mức (hạn mức, thực chi, còn/vượt, `copied`), danh sách chưa đặt, tổng, danh sách vượt.
- `lib/presentation/budgets/*`, `lib/presentation/reports/reports_screen.dart` -- providers, `BudgetBar`, tab mới với bộ chọn Kỳ, tóm tắt, hàng tổng, bảng, công tắc điều chỉnh.
- `lib/presentation/book/book_summary.dart` -- khối rút gọn.
- `lib/l10n/*.arb`, `test/support/*` -- chuỗi vi/en.
- Test: `test/domain/budgets/budget_progress_test.dart` (mọi dòng Matrix), `test/presentation/budgets/` (tab: tóm tắt, tổng, thanh Còn/Vượt, Chưa đặt, đổi Kỳ, bảng, công tắc, chú thích; chữ 200% vi/en), `test/presentation/book/` (khối Ngân sách ở Tổng kết: hiện/ẩn), golden Windows chỉ màn đã đổi (`flutter test --update-goldens <file>`); `integration_test/app_test.dart` -- bước thanh Ngân sách có `takeScreenshot`, chỉ `flutter analyze`.

**Acceptance Criteria:**
- Given tab Ngân sách của Kỳ có Ngân sách, when mở, then thứ tự: tóm tắt chữ → hàng tổng → `budget-bar` ("đã chi / hạn mức" + "Còn X" hoặc "Vượt X" bằng chữ) → "Chưa đặt" → "Không gồm Quỹ riêng của người khác" → "Xem dạng bảng".
- Given thực chi, when cộng, then bằng tổng Chi của Danh mục ở tab Báo cáo cùng khoảng; Chuyển khoản tính như Chi không vào Ngân sách; công tắc "Loại Giao dịch điều chỉnh" áp cho tab và hiện "Đã loại Giao dịch điều chỉnh".
- Given Sổ › Tổng kết của một Kỳ có Ngân sách, when mở, then khối "Ngân sách so với thực chi" rút gọn bằng `budget-bar`, không cảnh báo; không vỡ ở chữ 200%.

## Spec Change Log

## Review Triage Log

### 2026-12-08 — Review pass
- verdicts: ~32 findings across 4 layers — patched 4 groups, rest rejected
- findings:
  - `[medium]` `patch` Book summary non-period range hiding untested; Reports switch not covered in Sổ block — tests added
  - `[medium]` `patch` `BudgetPeriodChoice.step` only tested once (year boundary, start day 5, return to today, household reset) — new `budget_period_choice_test.dart`
  - `[low]` `patch` spoken label read a refund as negative spent — clamped to 0
  - `[low]` `reject` unbounded ‹ › stepping (same as the book's selector); `CalendarDay` overflow (factory normalises days); nameless over-budget entry (lines come only from active categories); `_table` persisting (toggle returns once lines exist); anchor after start-day change (middle day keeps the period); copied label not spoken; budgets on deleted/hidden categories dropped (as in 10.1); bar geometry untested (deferred to golden/QA); integration step thin (QA reruns it); other cosmetic notes

## Design Notes

Thực chi dùng lại `categoryBreakdown(subcategories: false)` để Ngân sách và Báo cáo luôn khớp một công thức; hàng tổng chỉ cộng thực chi của Danh mục có Ngân sách. Kỳ của khối ở Sổ chỉ hiện khi khoảng xem là một Kỳ, vì Ngân sách gắn với Kỳ.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: không file nào đổi
- `flutter analyze` -- expected: không lỗi
- `dart run tool/check_imports.dart` -- expected: pass
- `flutter test` chỉ các file test đã đổi/thêm (domain/budgets, presentation/budgets, presentation/book, presentation/reports) -- expected: pass
- `flutter test integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: the Ngân sách tab compares each category's limit with its real spend (`budgetProgress` over `categoryBreakdown`), with a summary line, total row, `budget-bar`s, "Chưa đặt", private-fund note, table view, a period stepper and the Reports adjustment switch; Sổ › Tổng kết has a compact block.
- Files: new `lib/domain/budgets/budget_progress.dart`, `lib/presentation/budgets/{budget_bar,budget_providers}.dart`; rewritten `budget_tab.dart`; `reports_screen.dart`, `book_summary.dart`, ARB vi/en, tests, Windows golden, `_budgets` integration step (analyze only).
- Review: 3 patch groups applied (medium 2, low 1), none deferred, rest rejected with reasons above. Follow-up review recommended: false.
- Verification: `dart format`, `flutter analyze`, `check_imports` clean; flutter tests for domain/budgets, presentation/budgets, book_summary, reports pass; `flutter test integration_test` deferred to epic QA; Linux golden left to epic QA.
- Residual risks: bar geometry is covered only by the Windows golden; limit currency is assumed to be the household main currency.
