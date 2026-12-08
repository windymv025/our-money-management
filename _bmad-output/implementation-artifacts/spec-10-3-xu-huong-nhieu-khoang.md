---
title: 'Story 10.3: Xu hướng nhiều khoảng'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '9b06e5a171e66e59f3a7636039e63407fd97ac86'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-10-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-10-2-ngan-sach-so-voi-thuc-chi.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Tab Xu hướng (S17) của Báo cáo đang mờ, không bấm được; không xem được Thu, Chi, Còn lại qua nhiều Kỳ liên tiếp, và không xem được xu hướng riêng một Danh mục.

**Approach:** Hàm thuần `periodTrend` trong `lib/domain/reports/` tính Thu/Chi mỗi Kỳ của cửa sổ 6 Kỳ bằng chính `incomeExpenseTotals` (và `categoryBreakdown` khi lọc Danh mục), nên cùng quy tắc với Báo cáo. Tab Xu hướng vẽ biểu đồ cột Thu/Chi + đường Còn lại, tóm tắt chữ, bảng, bộ chọn Kỳ ‹ ›; hàng Danh mục ở tab Báo cáo có nút "Xem xu hướng".

## Boundaries & Constraints

**Always:**
- Cửa sổ = 6 Kỳ liên tiếp kết thúc ở Kỳ đang chọn (cũ nhất trước). Kỳ đang chọn là trạng thái phiên `keepAlive` (một ngày neo, khuôn `BudgetPeriodChoice`; về Kỳ hôm nay khi đổi Hộ), nên đổi tab không đổi khoảng; ‹ › lùi/tiến một Kỳ. Kỳ theo `periodOf` với ngày bắt đầu Kỳ của Hộ.
- Số liệu mỗi Kỳ = `incomeExpenseTotals` cùng `excludeAdjustments` của `ReportsChoice` (công tắc "Loại Giao dịch điều chỉnh" áp cho tab, hiện công tắc và "Đã loại Giao dịch điều chỉnh" khi bật): Chuyển khoản không tính trừ Chuyển khoản tính như Chi, số âm trừ thẳng, Tiền chính theo tỷ giá đã lưu, theo quyền xem. Còn lại = Thu − Chi.
- Lọc Danh mục (id Danh mục gốc, không phải hàng Tài khoản): Thu/Chi mỗi Kỳ lấy từ hàng của Danh mục đó trong `categoryBreakdown` (cả hai loại, subcategories gộp vào gốc); Danh mục Chi chỉ vẽ cột Chi, Danh mục Thu chỉ cột Thu, không đường Còn lại. Tab hiện chip tên Danh mục kèm ✕ để bỏ lọc (`ReportsTrendCategory` keepAlive, về rỗng khi đổi Hộ).
- Tóm tắt chữ: "Chi cao nhất: 05/08 – 04/09, 27.900.000 ₫" (Kỳ có Chi lớn nhất > 0; lọc Danh mục Thu: "Thu cao nhất: …"); không có Kỳ nào > 0: "Không có khoản chi trong 6 Kỳ này" (hoặc "thu"). Nút "Xem dạng bảng" ↔ "Xem dạng biểu đồ": bảng Kỳ · Thu · Chi · Còn lại (lọc: chỉ cột của loại).
- "Xem xu hướng" nằm dưới hàng Danh mục gốc ở tab Báo cáo (dưới hàng đã mở; hàng không có Danh mục con hiện luôn), không có ở hàng Tài khoản; bấm → đặt lọc, chuyển sang tab Xu hướng.
- `primary-tabs`: Xu hướng bấm được, đọc "Xu hướng, tab 2 trên 3". Chart là `chart-frame` (nền `surface-container-lowest`, bo `lg`, tên, tóm tắt, biểu đồ bị loại khỏi cây trợ năng, bảng thay thế); Thu `income`, Chi `expense`, đường `primary`; thông tin không chỉ dựa vào màu (chú giải có chữ + giá trị Kỳ đang chọn); không vỡ ở chữ 200%.
- Chuỗi qua ARB `vi` và `en` (và `test/support/long_text_localizations.dart` nếu cần); icon `Symbols.*_rounded`; domain Dart thuần, không log số tiền hay tên; tính khi đọc từ `LedgerStore` (`bookSnapshotProvider`), không query riêng.

**Never:** bảng so sánh mọi Danh mục qua nhiều Kỳ (FR-27, P3); lưu số liệu; sửa Rules; chạy `flutter test integration_test`/`flutter drive`/full suite; golden Linux; file sinh không commit.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior |
|----------|--------------|---------------------------|
| Cửa sổ | Kỳ chọn 12/2026 | 6 điểm 07/2026…12/2026, cũ trước; bấm ‹ → 06…11/2026 |
| Kỳ rỗng | Kỳ không có giao dịch | Thu 0, Chi 0, Còn 0, vẫn có cột/điểm |
| Hoàn tiền | Chi của Kỳ âm | Chi âm trừ thẳng; không là "Chi cao nhất" |
| Chuyển khoản tính như Chi | Đích bật tuỳ chọn | Tính vào Chi như Báo cáo; khi lọc Danh mục thì không |
| Loại điều chỉnh | Bật công tắc | Mọi Kỳ bỏ Giao dịch điều chỉnh; ghi chú hiện |
| Lọc Danh mục Chi | "Ăn uống" | Chỉ Chi của Ăn uống (cả con); không Thu/Còn lại; chip ✕ bỏ lọc |
| Đổi tab | Xu hướng → Báo cáo → Xu hướng | Kỳ đang xem và lọc giữ nguyên |

</intent-contract>

## Code Map

- `lib/domain/reports/income_expense_totals.dart` `incomeExpenseTotals` -- tổng Thu/Chi một khoảng (tái dùng); `category_breakdown.dart` `categoryBreakdown` -- hàng Danh mục khi lọc. Thêm `lib/domain/reports/period_trend.dart` (mới): `TrendPoint`, `periodTrend`, `highestTrendPoint`.
- `lib/domain/period/period.dart` `periodOf`, `periodLabelOf`; `day_format.dart` `formatDayMonth`.
- `lib/presentation/budgets/budget_providers.dart` `BudgetPeriodChoice` -- khuôn cho Kỳ xu hướng; thêm `lib/presentation/reports/trend_providers.dart` (mới: `TrendPeriodChoice`, `TrendCategory`, `trendViewProvider`), `trend_tab.dart` (mới: tab + biểu đồ + bảng).
- `lib/presentation/reports/reports_screen.dart` `_PrimaryTabs` (bật tab Xu hướng), nhánh `primary == budget` (thêm nhánh `trend`), `_AdjustmentsSwitch`; `category_breakdown_list.dart` `_CategoryRow` (nút "Xem xu hướng", tham số `onTrend`).
- `lib/presentation/accounts/net_worth_chart.dart` -- mẫu chart tự vẽ (`CustomPaint`, bảng, `reportsTextStacked`).
- `lib/l10n/app_vi.arb`, `app_en.arb` (khối `reportsTab*`, `budget*`), `test/support/long_text_localizations.dart`; `integration_test/app_test.dart` -- bước Xu hướng (chỉ `flutter analyze`).
- Test mẫu: `test/domain/reports/income_expense_totals_test.dart`, `test/presentation/reports/reports_screen_test.dart` (L167, L527 kiểm tab Xu hướng mờ -- cập nhật), `test/presentation/budgets/budgets_test.dart`, `test/support/ledger_seed.dart`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/reports/period_trend.dart` -- `periodTrend` thuần (6 Kỳ, lọc Danh mục), `highestTrendPoint`.
- `lib/presentation/reports/trend_providers.dart`, `trend_tab.dart`, `reports_screen.dart`, `category_breakdown_list.dart` -- tab, chip, nút "Xem xu hướng", bật `primary-tabs`.
- `lib/l10n/*.arb`, `test/support/*` -- chuỗi vi/en.
- Test: `test/domain/reports/period_trend_test.dart` (mọi dòng Matrix), `test/presentation/reports/trend_tab_test.dart` (tab bật, tóm tắt, ‹ ›, giữ khi đổi tab, bảng, công tắc, chip, nút ở hàng Danh mục, chữ 200% vi/en); sửa test tab Xu hướng mờ cũ; `integration_test/app_test.dart` -- bước Xu hướng (`takeScreenshot`, chỉ analyze); golden Windows chỉ màn đã đổi.

**Acceptance Criteria:**
- Given tab Xu hướng, when mở, then mỗi Kỳ một nhóm cột Thu/Chi + đường Còn lại, cửa sổ 6 Kỳ kết thúc ở Kỳ đang chọn, ‹ › lùi/tiến một Kỳ, có dòng tóm tắt và "Xem dạng bảng"; đổi tab không đổi khoảng.
- Given hàng Danh mục ở tab Báo cáo, when bấm "Xem xu hướng", then sang tab Xu hướng lọc Danh mục đó với chip ✕ bỏ lọc.
- Given số liệu, when tính, then cùng quy tắc tổng của Báo cáo, tôn trọng công tắc loại Giao dịch điều chỉnh, bằng hàm thuần đọc từ `LedgerStore`.

## Spec Change Log

## Review Triage Log

### 2026-12-08 — Review pass
- verdicts: ~30 findings across 4 layers — medium 1 (patched), low 5 (rejected), false 1, rest rejected as low or covered by precedent
- findings:
  - `[medium]` `patch` household reset and return-to-today of `TrendPeriodChoice`/`ReportsTrendCategory` untested (verification-gap) — new `trend_period_choice_test.dart` (year boundary, step back to today gives `null`, household switch clears window and filter)
  - `[false]` `reject` `CalendarDay` overflow when stepping at month edges — `CalendarDay` factory normalises through `DateTime.utc` (calendar_day.dart:14)
  - `[low]` `reject` unbounded ‹ › into future/past — same as the book and budget selectors; empty periods show 0
  - `[low]` `reject` table/chart toggle resets on tab switch — the spec keeps only the window and the filter across tabs
  - `[low]` `reject` kind of a deleted/missing filtered category guessed from amounts — deleted categories stay in the snapshot with `deletedAt`; a fully missing one is rare and shows a zero chart
  - `[low]` `reject` 12 `categoryBreakdown` passes per filtered recompute — ledger sizes of a household are small; one formula with the Reports is the point
  - `[low]` `reject` small bars invisible next to large ones, month labels without year, no value labels on bars, legend only for the selected period — design choices; the table and summary carry every figure; the label range shows in the summary
  - `[low]` `reject` stale chip for one frame after household switch — the filter resets in `build` on the same watch; no frame sees the old id with the new household's data
  - `[low]` `reject` large `trend_tab.dart`, `liveRegion` on summary, ARB `@description` on en, integration step thin (QA reruns it, analyze only), no golden for the trend tab, no account-row test — cosmetic or deferred to epic QA

## Design Notes

Thu/Chi mỗi Kỳ dùng lại `incomeExpenseTotals`/`categoryBreakdown` để không có công thức thứ hai. Kỳ xu hướng có ngày neo riêng (như Ngân sách) và không đụng khoảng của tab Báo cáo, vì Báo cáo có thể đang xem tuần/năm/tuỳ chọn.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: không file nào đổi
- `flutter analyze` -- expected: không lỗi
- `dart run tool/check_imports.dart` -- expected: pass
- `flutter test` chỉ các file test đã đổi/thêm (domain/reports, presentation/reports) -- expected: pass
- `flutter test integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: the Xu hướng tab is on in `primary-tabs`: Thu/Chi bars plus a Còn lại line over 6 periods ending at the chosen one, ‹ › stepping, text summary, table view, the adjustments switch, and a category filter with a ✕ chip reached by "Xem xu hướng" on a Báo cáo category row. Figures come from the pure `periodTrend` over `incomeExpenseTotals` / `categoryBreakdown`.
- Files: new `lib/domain/reports/period_trend.dart`, `lib/presentation/reports/{trend_providers,trend_tab}.dart`; changed `reports_screen.dart`, `reports_providers.dart`, `category_breakdown_list.dart`, ARB vi/en, `test/support/long_text_localizations.dart`, `integration_test/app_test.dart`, tests (`period_trend_test`, `trend_tab_test`, `trend_period_choice_test`, `reports_screen_test`), Windows golden `budget_tab_compact.png`.
- Review: 1 medium patched (tests), rest rejected with reasons above, none deferred. Follow-up review recommended: false.
- Verification: `dart format`, `flutter analyze`, `check_imports` clean; flutter tests for domain/reports/period_trend, presentation/reports, presentation/budgets pass; `flutter test integration_test` deferred to epic QA; Linux goldens left to epic QA.
- Residual risks: the bar and line geometry is not asserted (no golden for the trend tab); the integration step does not tap "Xem xu hướng".
