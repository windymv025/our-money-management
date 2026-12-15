---
title: 'Danh sách dài dựng lười: Danh mục, bảng chọn, Báo cáo, bảng Sổ'
type: 'refactor'
created: '2026-12-16'
status: 'done'
baseline_revision: 'faaf97291a57858c145a2a3d662a00994cd94582'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/docs/riverpod-guide.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Bảng chọn Danh mục và Tài khoản tiền, bộ chọn icon, S30 Danh mục, Báo cáo, S31/S32, Ngân sách và bảng Sổ expanded dựng mọi hàng ngay (`SingleChildScrollView` + `Column`, `shrinkWrap`, mỗi hàng một `GlobalKey`, `IntrinsicHeight` lồng nhau); nhiều Danh mục, Mẫu, Giao dịch thì mở và cuộn bị khựng.

**Approach:** Danh sách dài thành sliver/builder lười, số liệu Định kỳ và Ngân sách đến từ provider dẫn xuất có `==`, `GlobalKey` mỗi hàng thay bằng cuộn theo chỉ số, `findChildIndexCallback` của bảng Sổ tra O(1), bỏ `IntrinsicHeight` thừa. Không đổi thị giác, ARB, key, luồng, thứ tự. (Epics.md Story 20.4, UX-DR506, UX-DR507.)

## Boundaries & Constraints

**Always:** key `category-picker-<id>|-back|-only|-search|-edit`, `category-icon-tile-<key>`, `category-icon-none`, `category-icon-search`, `category-row-<id>`, `reorder-category-<id>`, `categories-reorder-done`, `reports-category-<id>`, `reports-trend-…`, `recurring-row-<id>`, `recurring-skip-…`, `recurring-edit-occurrence-…`, `template-row-<id>`, `templates-create` giữ nguyên; nút "Sửa Danh mục", `kind`/`initialKind`, luồng quay lại, chọn sẵn của Story 20.1 giữ nguyên; bảng chọn ngắn giữ cách cũ; hiệu ứng mờ của thanh trên, thanh dưới, `bottom-action-bar` giữ nguyên; provider dẫn xuất có `==` theo giá trị; theo `docs/riverpod-guide.md`.

**Never:** không `--update-goldens` cho golden hiện có (thay đổi nào làm lệch golden cũ thì bỏ, giữ mã cũ, ghi ASSUMPTION vào Design Notes); không package mới; không đổi `LedgerStore`/`LedgerWriter`/Firestore/Rules/Functions; không ARB hay token mới; không chạy automation Android/web hay Linux golden; không chạy full suite.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Danh sách 200 mục | 390 × 844 | số mục dựng ≪ 200, mục cuối tới được bằng cuộn và chạm được | — |
| Gõ tìm icon | 5 ký tự trong 200 ms | lưới lọc đúng 1 lần, tiêu đề sheet không dựng lại | — |
| Chạm phần cuối biểu đồ Báo cáo | 200 hàng breakdown | hàng cuối cuộn vào tầm nhìn, tô như cũ | hàng chưa dựng: cuộn tới vị trí ước theo chỉ số rồi `ensureVisible` |
| Bảng Sổ thêm/xoá/sắp lại hàng | danh sách key đổi | bảng key → index đúng | — |
| Thay đổi không liên quan | sổ đổi chỗ khác | provider Định kỳ/Ngân sách không báo listener | — |

</intent-contract>

## Code Map

- `lib/presentation/record/record_pickers.dart` -- `PickerSheetFrame` (luôn bọc `SingleChildScrollView`), `showCategoryPicker`, `AccountPickerSheet`; dùng `accountLayout`/`accountBalances` (`accounts/accounts_providers.dart`, Story 20.3).
- `lib/presentation/categories/category_icon_picker.dart`, `common/category_icon.dart` (`DuotoneIcon`), `theme/focus_ring.dart` (`FocusRing`).
- `lib/presentation/categories/categories_screen.dart` -- S30, `CategoriesBody.initialKind`.
- `lib/presentation/reports/{reports_screen,category_breakdown_list,share_list,fund_flow_list,category_chart,trend_tab}.dart`.
- `lib/presentation/recurring/recurring_screen.dart` (`upcomingOccurrences` trong `build`), `templates/templates_screen.dart`, `budgets/budget_tab.dart` -- provider dẫn xuất mới + danh sách lười.
- `lib/presentation/book/book_table.dart` (hai `IntrinsicHeight` lồng, `LinkedScrollGroup`, `findChildIndexCallback`), `book_screen.dart` (mẫu bảng key → index).
- `IntrinsicHeight`/`IntrinsicWidth` khác: `book/book_calendar.dart`, `book/book_filter_bar.dart`, `home/template_row.dart`, `home/quick_record.dart`, `common/primary_tabs.dart`, `amount/amount_keypad.dart`.
- Test hiện có phải xanh: `test/presentation/{record,categories,reports,recurring,templates,budgets,book}`; `integration_test/app_test.dart` thêm bước S30 `categories_scrolled_end` (chỉ `flutter analyze`).

## Tasks & Acceptance

**Execution:**
- Pickers + icon picker + `DuotoneIcon` + `FocusRing` -- như Code Map -- lazy, giữ key và 20.1.
- S30 -- danh sách trải phẳng `SliverList.builder`; Sắp xếp dùng reorderable builder, không `shrinkWrap` lồng.
- Báo cáo -- breakdown lười, bỏ `GlobalKey` mỗi hàng, `RepaintBoundary` quanh `CustomPaint`.
- S32/S31/Ngân sách -- provider dẫn xuất có unit test + danh sách lười.
- `book_table.dart` -- tra key O(1), một `IntrinsicHeight` mỗi hàng nhiều nhất; `IntrinsicHeight` nhỏ khác bỏ nếu golden không đổi, còn giữ thì chú thích một dòng.
- Tests: widget test dựng lười với 200 mục cho mỗi danh sách ở 390 × 844; test debounce icon; unit test key → index; unit test provider Định kỳ/Ngân sách gồm "không báo".

**Acceptance Criteria:**
- Given 200 Danh mục/Tài khoản/Mẫu/hàng Báo cáo/Định kỳ/Ngân sách, when mở, then số mục dựng ít hơn hẳn 200 và mục cuối tới được bằng cuộn.
- Given golden và test hiện có (kể cả 20.1), then không đổi và xanh.

## Design Notes

- ASSUMPTION: S30 reorder mode keeps one small nested `ReorderableListView(shrinkWrap)` per parent for its subcategories. A subcategory moves only within its parent, which needs its own reorderable list; a single flat list would let a subcategory cross parents or break the parent drag. The parents are lazy (`ReorderableListView.builder`); only one parent's few children are built together.
- ASSUMPTION: `FocusRing` is unchanged. A shared highlight-mode listener (one `FocusManager` listener behind a `ValueNotifier`) made `focus_ring_test.dart` fail, because each widget test gets a fresh `FocusManager` and the shared listener stays on the old one. The per-ring listener and `OverlayPortal` stay.
- The icon picker's search field moved into the sheet header (outside the scroll area) so typing never rebuilds the grid; the grid filters 150 ms after the last key.

## Spec Change Log

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 33 findings — high 0, medium 3, low 8, false 0, maybe-false 0 (rest merged, rejected or deferred below)
- findings:
  - `[medium]` `patch` `revealRow` retried once and could land short for tall rows — now retries up to 5 frames, stepping the offset.
  - `[medium]` `patch` `ShareList.reveal` untested for unbuilt rows — test with 200 rows added.
  - `[medium]` `patch` `ledgerNamesProvider` had no no-notify test — test added.
  - `[low]` `patch` `GroupedListSliver` did not clip rows to the card corners — first/last rows clipped; goldens unchanged.
  - `[low]` `patch` icon-picker debounce used a ticker — now a `Timer`.
  - `[low]` `patch` `_idByKey`/`_rowKeys` never pruned — pruned when `_indexById` is rebuilt.
  - `[low]` `defer` Fund tab (`fund_flow_list.dart`) still builds rows eagerly — few funds per household; not caused by this change.
  - `[low]` `reject` `AccountPickerSheet` null layout shows empty state — layout is non-null whenever a household is open; sheet cannot be opened otherwise.
  - `[low]` `reject` icon picker viewport fills sheet height — the sheet is a full-height draggable sheet; goldens unchanged.
  - `[low]` `reject` category-picker search rows built eagerly — search results are few; the list itself is lazy beyond the threshold.
  - `[low]` `reject` `BudgetCategoryNames.hashCode`, `IntrinsicHeight` evidence, spec status/logs, S30 reorder untested, wiring-only test of `bookRowIndexOfKey`, debounce count — valid hash, kept-with-comment is the spec's rule, spec updated in this pass, existing reorder tests stay green, helper is the unit under test; remaining items repeat rows above.


## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed` trên file Dart đã đổi; `dart run build_runner build` -- sạch
- `flutter analyze` -- không lỗi
- `flutter test <các file test đã đổi/liên quan>` -- pass
- `dart run tool/check_imports.dart` -- OK
- Automation (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

Summary: pickers (Category, Account via `accountLayout`/`accountBalances`), icon picker, S30, Reports breakdown/share lists, S31/S32/Budget lists build lazily; new derived providers for recurring, templates, budget names, ledger names; per-row `GlobalKey`s in Reports replaced by `revealRow`; Book table key lookup is O(1) with one intrinsic measure per row; `DuotoneIcon` folds opacity into color.

Files: see Code Map; new `common/value_list.dart`, `reports/reveal_row.dart`, `recurring/recurring_providers.dart`, `templates/templates_providers.dart`, tests `lazy_lists_test.dart`, `list_providers_test.dart`.

Review: 4 layers; 6 patched (3 medium, 3 low), 1 deferred (Fund tab), rest rejected with reasons above. Follow-up review recommended: false.

Verification: `flutter analyze` clean, `check_imports` OK, format clean, 1127 tests across categories, record, reports, budgets, recurring, templates, book, common pass; existing goldens untouched. Automation (`integration_test`, step `categories_scrolled_end`) deferred to epic QA (analyze only).

Residual risks: `FocusRing` unchanged and S30 reorder keeps a small nested `shrinkWrap` per parent (ASSUMPTIONs in Design Notes); Fund tab eager; `revealRow` retry path has no dedicated test.
