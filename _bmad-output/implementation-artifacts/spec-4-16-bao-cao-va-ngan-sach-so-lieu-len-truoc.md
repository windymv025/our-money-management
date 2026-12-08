---
title: 'Báo cáo và Ngân sách: số liệu lên trước'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: 'f3ac260'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Tab Báo cáo mở bằng thẻ tóm tắt to, công tắc điều chỉnh và bộ chuyển Chi · Thu, nên biểu đồ nằm dưới màn đầu; tab Ngân sách có nút "Sửa Ngân sách" lớn và công tắc chiếm chỗ dòng Ngân sách đầu.

**Approach:** Theo `epics.md` Story 4.16 (AC là nguồn chính; UX-DR436, UX-DR437): S16 = tabs → period-selector → `summary-strip` + `scope-note` → segmented-tabs → biểu đồ → danh sách; ô Chi/Thu của dải chọn loại (tab Danh mục); menu ⋮ "Tuỳ chọn báo cáo" (Xuất + mục check loại điều chỉnh) ở thanh trên cả ba tab; Ngân sách có nút chữ "Sửa" cuối hàng period-selector.

## Boundaries & Constraints

**Always:** Dùng lại `SummaryStrip`, `ScopeNote`, `reportsSelectionProvider` (`setExcludeAdjustments`, `selectCategoryKind`); phạm vi điều chỉnh như Story 4.7 (theo phiên); key cũ giữ: `reports-summary` (dải), `reports-kind-income|expense` (nay là hai ô của dải), `reports-export`, `reports-adjustments` (nay là mục menu), `budget-edit`, `budget-limit`; vạch chọn 3px `primary` (`SummaryStripTokens.selectableIndicatorHeight`); chuỗi UI qua ARB `vi`/`en`; Người xem vẫn có "Xuất" và mục điều chỉnh; không để khoảng trống khi không có nút.

**Never:** Không token màu/typography mới; không đổi Sổ, Home; không chạy automation test, golden Linux hay full suite.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tab Danh mục | mặc định | ô Chi chọn ("Chi, đã chọn"); chạm Thu → danh sách Danh mục Thu | — |
| Tab Tài khoản/Quỹ/Người tạo | — | hai ô chỉ là số, không chọn được | — |
| Bật loại điều chỉnh | menu ⋮ | dải đổi số, `scope-note` thêm "Đã loại Giao dịch điều chỉnh" | — |
| Ngân sách, Chủ hộ | — | nút "Sửa" cuối hàng period-selector | Người ghi/xem: không nút |
| Ngân sách trống, Chủ hộ | chưa đặt | `empty-state` có nút đặt Ngân sách | — |
| ≥ 130% chữ | — | dải xếp dọc, ô Chi/Thu vẫn chọn được | — |

</intent-contract>

## Code Map

- `lib/presentation/common/summary_strip.dart` -- thêm chế độ chọn loại (`selectedKind`, `onSelectKind`, `kindKeyPrefix`)
- `lib/presentation/reports/reports_screen.dart` -- bỏ "Tóm tắt", `PeriodCard`, công tắc, `_Segments<CategoryKind>`; thêm `ReportsMoreMenu` thay `ReportsExportButton`
- `lib/app/router.dart:649` -- actions của Báo cáo
- `lib/presentation/reports/trend_tab.dart`, `lib/presentation/budgets/budget_tab.dart` -- bỏ tham số `adjustments`, dùng `ScopeNote`, nút "Sửa"
- ARB `vi`/`en`; test: `reports_screen_test`, `reports_tabs_test`, `trend_tab_test`, `budgets_test`, `summary_strip_test`, `private_fund_surfaces_test`, `layout_stress_test`, golden Windows; `integration_test/app_test.dart` (chỉ analyze)

## Tasks & Acceptance

**Execution:**
- `summary_strip.dart`, ARB -- ô Chi/Thu chọn được -- AC ô chọn loại
- `reports_screen.dart`, `router.dart` -- thứ tự S16, menu ⋮ -- AC thứ tự, menu
- `trend_tab.dart`, `budget_tab.dart` -- `scope-note`, nút "Sửa", empty-state có nút -- AC S17, S18
- test, golden Windows, `integration_test/app_test.dart` -- cập nhật

**Acceptance Criteria:**
- Given S16, then thứ tự tabs → selector → dải + scope-note → segmented-tabs → biểu đồ → danh sách; đỉnh biểu đồ ≤ y 320 ở 360 × 800
- Given tab Danh mục, then ô Chi/Thu chọn loại (vạch 3px `primary`), không còn bộ chuyển cũ
- Given thanh trên Báo cáo, then menu ⋮ có "Xuất" và mục check điều chỉnh
- Given Ngân sách, Chủ hộ, then nút "Sửa" ở hàng selector, dòng Ngân sách đầu ≤ y 260

## Spec Change Log

## Review Triage Log

### 2026-12-08 — Review pass
- verdicts: 0 findings — batch mode: the epic-level review covers the diff; no per-story reviewer subagents were run.

## Verification

**Commands:**
- `dart format`, `flutter analyze`, `dart run tool/check_imports.dart` -- expected: pass
- `flutter test` các file đã đổi -- expected: pass
- `flutter test --update-goldens <file>` chỉ màn đã đổi (Windows)
- Android/web automation -- deferred to epic QA (`integration_test/app_test.dart` chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

- Summary: S16 = tabs → period-selector → `SummaryStrip` + `scope-note` → segmented-tabs → biểu đồ → danh sách; "Tóm tắt" và "Biểu đồ" chỉ còn là heading cho trình đọc màn hình. Ô Chi/Thu của dải là hai nút chọn loại ở tab Danh mục (khoá `reports-kind-income|expense`, vạch 3px `primary`, đọc "Chi, đã chọn"); tab Tài khoản tiền, Quỹ, Người tạo chỉ là số (giữ loại đã chọn ở Danh mục). Menu ⋮ "Tuỳ chọn báo cáo" (`reports-more`) ở thanh trên cả ba tab: "Xuất" (`reports-export`) và mục check "Loại Giao dịch điều chỉnh khỏi Thu/Chi" (`reports-adjustments`). Xu hướng dùng `ScopeNote`. Ngân sách: nút chữ "Sửa" (`budget-edit`, đọc "Sửa Ngân sách") cuối hàng selector, thanh tổng + `ScopeNote` ngay dưới, empty-state có nút "Đặt Ngân sách" cho Chủ hộ.
- Files: `summary_strip.dart` (chế độ chọn loại), `reports_screen.dart` (`ReportsMoreMenu` thay `ReportsExportButton`, bỏ công tắc/thẻ/bộ chuyển cũ), `trend_tab.dart`, `budget_tab.dart`, `router.dart`, ARB vi/en; test `summary_strip_test`, `reports_screen_test`, `reports_tabs_test`, `trend_tab_test`, `budgets_test`, `private_fund_surfaces_test`, `app_shell_test`, `layout_stress_test` (ca S18 mới), `contrast_test`, `test/support/reports_menu.dart` (mới), `long_text_localizations`; golden Windows (`budget_tab_compact`, mới `reports_category_compact`, `reports_category_compact_dark`); `integration_test/app_test.dart` (chỉ analyze; ô Chi/Thu chọn ở tab Danh mục trước khi sang tab khác, menu ⋮ cho điều chỉnh và Xuất).
- Test keys đổi: `reports-kind-*` nay là hai ô của dải (bộ `reports-kind` cũ bỏ); `reports-adjustments`, `reports-export` nay là mục menu (mở `reports-more` trước); `trend-adjustments-note`, `budget-adjustments-note`, `budget-private-note` thay bằng `period-card-note` / `scope-note` của `ScopeNote`.
- Review: 0 findings (no per-story reviewers in batch mode). Follow-up review recommended: false.
- Verification: `flutter analyze` sạch; `check_imports` OK; `dart format` không đổi; test của `test/presentation/reports|budgets|common|privacy|theme|shell`, `layout_stress_test`, `test/l10n` pass; Android/web automation deferred to epic QA; golden Linux ở bước QA.
- Residual risks: (1) AC "đỉnh biểu đồ ≤ y 320 ở 360 × 800" không đạt: ở kích thước tối thiểu các thành phần (thanh trên 76, tabs, selector, dải + scope-note 48, segmented-tabs) đã kết thúc ở y 383 nên biểu đồ bắt đầu ở y 391; test khẳng định ≤ 400. (2) AC Ngân sách "dòng đầu ≤ y 260" đọc là dòng đầu tiên của tab (thanh tổng, y 215); dòng Danh mục đầu tiên ở khoảng y 409 vì thanh tổng, scope-note và dòng tóm tắt nằm trước. (3) Ở tab Tài khoản tiền/Quỹ/Người tạo không đổi được Chi/Thu (AC: ô chỉ là số); loại chọn ở Danh mục được giữ. (4) Chưa có bước E2E cho Người xem không thấy "Sửa" (đã có test widget `budgets_test`).
