---
title: 'Story 10.1: Đặt Ngân sách theo Danh mục'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '63321cae67e33977f66720fb35f6bc066e4d02f0'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-10-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-8-1-tao-va-quan-ly-giao-dich-dinh-ky.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Hộ chưa có chỗ đặt hạn mức chi theo Danh mục cho mỗi Kỳ; tab Ngân sách (S18) của Báo cáo đang bị mờ, không bấm được.

**Approach:** Thêm thực thể Ngân sách (`budgets/{id}`, ID UUID v5 `(category_id, nhãn Kỳ)`) đi theo khuôn kênh chung có sẵn (như `installment_plans`/`categories`: chỉ kênh chung, chỉ Chủ hộ ghi), ghi qua `LedgerWriter`, Rules + test Rules; bật tab Ngân sách với danh sách hạn mức và nút "Sửa Ngân sách" (chỉ Chủ hộ) mở màn con đặt hạn mức; hạn mức Kỳ trước làm mặc định tính khi đọc.

## Boundaries & Constraints

**Always:**
- Doc `households/{hid}/budgets/{id}`: `category_id`, `period_label`, `amount` (số nguyên > 0, đơn vị nhỏ nhất) + `currency` (tiền chính của Hộ), cùng trường giao thức (`edited_at`, `server_updated_at`, `deleted_at`, `write_op`…) như các thực thể chung khác. ID = `budgetId(categoryId, periodLabel)` (`lib/domain/core/ids.dart`), nên tạo trùng cùng ghi vào một doc.
- Nhãn Kỳ = `YYYY-MM` của tháng chứa `Period.start` (hàm thuần mới `periodLabelOf(Period)` trong `lib/domain/period/`). Đổi ngày bắt đầu Kỳ không đổi hạn mức đã lưu, chỉ đổi ranh giới Kỳ (FR-23).
- Hạn mức hiệu lực của (Danh mục, Kỳ) = doc sống của đúng nhãn đó; nếu chưa có thì hạn mức hiệu lực của nhãn gần nhất trước đó (nhãn "Sao từ Kỳ trước"), tính khi đọc bằng hàm thuần `domain/budgets/`, không bao giờ lưu; phần dư/vượt không chuyển sang Kỳ sau.
- Chỉ Chủ hộ ghi (`HouseholdPermission.manageAccountsAndCategories` ở UI; `isHouseholdOwner(hid)` trong Rules như khối `categories`); mọi thành viên đang hoạt động đọc. `delete: false` trong Rules; xoá luôn là mềm (`deleted_at`). Chỉ Danh mục Chi đặt được Ngân sách. Ledger doc dùng `edited_at`/`server_updated_at`, không `updated_at`.
- Màn con toàn phần (route gốc ngoài shell, không bottom-nav): quay lại + tiêu đề "Ngân sách <Danh mục>", hàng Danh mục, hàng Kỳ, `AmountInput` + `AmountKeypad`, dòng "Sao từ Kỳ trước: X" (chỉ khi Kỳ chưa có hạn mức riêng và có hạn mức trước đó, bấm để điền), nút "Lưu · X"; "Bỏ thay đổi?" như form định kỳ. Người không phải Chủ hộ không thấy nút "Sửa Ngân sách" và vào route thì bị chặn bằng `WriteAccessGate`.
- Tab Ngân sách ở `reports_screen.dart` (`_PrimaryTabs`) bấm được và hiện: Kỳ chứa hôm nay (nhãn Kỳ), mỗi Danh mục Chi (gốc) một hàng với hạn mức hoặc "Chưa đặt", nhãn "Sao từ Kỳ trước" khi là giá trị sao chép; nút "Sửa Ngân sách" (chỉ Chủ hộ) → chọn Danh mục Chi → màn con. Tab "Xu hướng" giữ nguyên trạng thái mờ (Story 10.3). Chưa có thanh so với thực chi, tóm tắt, hàng tổng, chọn Kỳ (Story 10.2).
- Mục "Ngân sách" của danh sách việc khai lại sau khi nhập (Story 9.3) liên kết tới tab Ngân sách (`linked: true`, route tới Báo cáo; tính "xong" khi số Ngân sách sống tăng so với lúc nhập xong, như `recurring`).
- Mọi chuỗi UI qua ARB `vi` và `en` (cả `test/support/long_text_localizations.dart` nếu cần); icon `Symbols.*_rounded`; code, comment tiếng Anh thường dùng; không log/analytics số tiền hoặc tên. Domain là Dart thuần, trả `Result<T, Failure>`; chỉ `lib/data/` import Firebase; chạy `dart run tool/check_imports.dart`.
- Sửa `firestore.rules` giao cho subagent `firebase:firestore-rules-author` nếu gọi được; nếu không, viết đúng khuôn khối `categories`.

**Never:** thanh `budget-bar`, hàng tổng, tóm tắt vượt, bảng, chọn Kỳ, bản rút gọn ở Sổ › Tổng kết (10.2); tab Xu hướng (10.3); lưu giá trị sao chép/số dư; Cloud Function; chạy `flutter test integration_test`/`flutter drive`/full suite; golden Linux; file sinh (`*.g.dart`, `*.freezed.dart`) không commit; đưa Ngân sách vào xuất/nhập JSON; chuyển Ngân sách khi xoá Danh mục (để mồ côi, UI bỏ qua Danh mục đã xoá).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đặt lần đầu | Chủ hộ, Danh mục Chi, Kỳ 2026-12, 5.000.000 ₫ | Doc `budgets/{budgetId(cat,'2026-12')}`, `amount` theo đơn vị nhỏ nhất của tiền chính, ghi qua `LedgerWriter`, hiện ngay offline | — |
| Sửa cùng Kỳ | Lưu số khác cho cùng (Danh mục, Kỳ) | Cùng doc được cập nhật, không doc thứ hai | — |
| Kỳ mới chưa có | Kỳ 2027-01 trống, 2026-12 có 5.000.000 | Hiệu lực 5.000.000, nhãn "Sao từ Kỳ trước", không có doc 2027-01 | — |
| Sửa giá trị sao chép | Lưu 6.000.000 cho 2027-01 | Doc 2027-01 mới; 2026-12 giữ 5.000.000 | — |
| Khoảng trống Kỳ | 2026-10 có hạn mức, 2026-11 và 2026-12 không | 2026-12 lấy 2026-10 (nhãn gần nhất trước) | — |
| Đổi ngày bắt đầu Kỳ | Đổi từ 1 sang 5 | Hạn mức mỗi nhãn giữ nguyên, chỉ ranh giới Kỳ đổi | — |
| Số tiền không hợp lệ | 0, âm, trống | Nút Lưu tắt hoặc `InvalidDataFailure`, không ghi | Rules từ chối `amount <= 0` |
| Danh mục Thu / đã xoá | `category_id` là Danh mục Thu hoặc không tồn tại | Không có trong bộ chọn; `SetBudget` từ chối | `InvalidDataFailure` |
| Không phải Chủ hộ | Người ghi, Người xem, Chủ hộ bị khoá ghi | Không có nút "Sửa Ngân sách"; Rules từ chối ghi | `permission-denied` |
| Đọc | Mọi thành viên đang hoạt động | Thấy hạn mức; người ngoài Hộ bị từ chối | Rules `permission-denied` |

</intent-contract>

## Code Map

Khuôn mẫu: kênh chung chỉ-Chủ-hộ `categories` và `installment_plans` (không có vùng riêng). `LedgerChange` là sealed nên thêm `BudgetChange` làm compiler chỉ mọi `switch` cần sửa.

- `lib/domain/budgets/{budget,budget_use_cases}.dart` (mới) -- entity `Budget` (`id`, `categoryId`, `periodLabel`, `amount` Money, `deletedAt`), `validateBudget`, `SetBudget` (id từ `budgetId`, tạo hoặc cập nhật, chỉ Danh mục Chi sống, số > 0, tiền chính), `liveBudgets`, hàm thuần `effectiveBudget(snapshot, categoryId, periodLabel)` → `(Money amount, bool copied)?`. Mẫu: `lib/domain/recurring/recurring_use_cases.dart`, `lib/domain/installments/`.
- `lib/domain/period/period.dart` L10 `Period`, L66 `currentPeriod`, L104 `periodOf` -- thêm `periodLabelOf(Period)` (`YYYY-MM` của `start`) và hàm nhãn Kỳ trước.
- `lib/domain/ledger/ledger_store.dart` L23 `LedgerChannel` (thêm `sharedBudgets`, `isPrivate` false), `LedgerSourceState` (L~140–222: `budgets`, `budgetStamps`), overlay (`_budgetOverlays`, `applyBatches`, confirm, `count()`, `_dropSettled`, snapshot ~L632–675); `lib/domain/ledger/ledger_rules.dart` `LedgerSnapshot` (`budgets`, `budget(id)`); `lib/domain/ledger/ledger_writer.dart` L69 `LedgerChange`, mẫu `RecurringRuleChange` L384–430 → `BudgetChange`.
- `lib/data/firestore/ledger_writer/ledger_fields.dart` (`budgetsCollection`), `budget_dto.dart` (mới, khuôn `recurring_rule_dto.dart`/`installment_plan_dto.dart`, giữ trường lạ), `ledger_write_plan.dart` (switch L339–346 `_resolveBudgetChange` mẫu `_resolveCategoryChange` L536–571, switch ~L1005 `_writeBudget` mẫu `_writePlan`), `lib/data/firestore/outbox/outbox_entry.dart` `marksOf`, `lib/data/firestore/sync/ledger_feed.dart` (`channelCollection`, apply, `_forget`, `_publish`), `lib/data/memory/memory_ledger_writer.dart` (`_collections`, chặn vùng riêng).
- `lib/app/providers.dart` ~L1009 -- `budgetUseCases` kế `recurringRuleUseCases` (rồi `dart run build_runner build`); `lib/app/router.dart` L339–356 `AppRoutes`, L526–535 route gốc form -- thêm `/budgets/edit/:categoryId/:periodLabel`.
- `firestore.rules` khối `categories` ~L1578–1596 (đọc `isActiveMember`, ghi `isHouseholdOwner(hid)`, `stampedWrite()`, `validChange(false)`), `validPlanContent` ~L993 → `validBudgetContent` (`category_id`, `period_label` chuỗi, `amount` int > 0, `currency` hợp lệ), `delete: false`.
- `test/rules/firestore.test.ts` L59 -- XOÁ `'households/h1/budgets/b1'` khỏi `UNMATCHED_DOCUMENTS` (đã có luật). `test/rules/ledger.test.ts` -- bảng vai trò dùng `ACCOUNT_MANAGERS` (owner) cho tạo/sửa/xoá mềm, `READERS` cho đọc, `NOBODY` xoá thật; `newBudget` builder; `describe('budgets (Story 10.1)')` có ca Người ghi bị từ chối, số ≤ 0, thiếu trường.
- `lib/presentation/reports/reports_screen.dart` L417–460 `_PrimaryTabs` (hiện `selected: index == 0` cứng, tab 2 và 3 mờ) -- bật tab Ngân sách; nội dung mới ở `lib/presentation/budgets/{budget_tab,budget_form_screen,budget_labels}; bộ chọn Danh mục dùng lại `showCategoryPicker`.dart` (khuôn form: `lib/presentation/recurring/recurring_form_screen.dart` L100/218/575/667/903/925 `AmountInputController`, `WriteAccessGate`, `AmountFormLayout`, `AmountKeypad`; quyền: `category_form_screen.dart` L255). Tiền chính và ngày bắt đầu Kỳ: `currentHouseholdProvider` (`household.periodStartDay`).
- `lib/domain/import_export/redo_checklist.dart` L22 `budgets(linked: false)`, `redoItemRoute`, `RedoCounts`, `redoItemDone`; `lib/presentation/import_export/redo_checklist_view.dart` L21/L36 -- liên kết tới Báo cáo, đếm Ngân sách.
- `lib/l10n/app_vi.arb`, `app_en.arb`; `test/support/ledger_fixtures.dart`, `ledger_seed.dart` (`seedBudget` khuôn `seedInstallmentPlan` L243–255); `docs/firebase-environments.md` L583–592 danh sách kênh + mục "Budgets" khuôn "Recurring rules" (ghi cần deploy Rules trước).
- Mẫu test: `test/data/firestore/sync/ledger_feed_test.dart` (nhóm `sharedInstallmentPlans` ~L1191), `ledger_store_test.dart` (~L866), `ledger_write_plan_test.dart` (~L1008), `test/contract/ledger_writer_contract.dart` (~L1002), `outbox_entry_test.dart` (~L192).

## Tasks & Acceptance

**Execution:**
- `lib/domain/budgets/*`, `lib/domain/period/period.dart` -- entity, validate, `SetBudget`, `effectiveBudget`, `periodLabelOf` -- logic thuần, tính sao chép khi đọc.
- `lib/domain/ledger/*`, `lib/data/firestore/**`, `lib/data/memory/memory_ledger_writer.dart` -- kênh `sharedBudgets`, `BudgetChange`, DTO, plan, feed, outbox, overlay -- theo Code Map.
- `firestore.rules`, `test/rules/*.test.ts` -- khối `budgets` chỉ Chủ hộ ghi + test cho mỗi rule; sửa `UNMATCHED_DOCUMENTS`.
- `lib/app/{providers,router}.dart`, `lib/presentation/budgets/*`, `lib/presentation/reports/reports_screen.dart` -- tab Ngân sách, "Sửa Ngân sách", bộ chọn Danh mục Chi, màn con.
- `lib/domain/import_export/redo_checklist.dart`, `lib/presentation/import_export/redo_checklist_view.dart` -- liên kết mục Ngân sách.
- `lib/l10n/*.arb`, `test/support/*`, `docs/firebase-environments.md` -- chuỗi vi/en, fixtures, tài liệu.
- Test: `test/domain/budgets/*_test.dart` (mọi dòng I/O Matrix), `test/domain/period/*` (`periodLabelOf`), `test/data/firestore/ledger_writer/budget_dto_test.dart`, writer contract/feed/store/outbox/write-plan ca ngân sách, `test/presentation/budgets/*_test.dart` (nút chỉ Chủ hộ, form, "Sao từ Kỳ trước", lưu, "Bỏ thay đổi?", 200% vi/en), `test/presentation/reports/reports_screen_test.dart` và `test/domain/import_export/redo_checklist_test.dart` cập nhật; golden Windows chỉ cho màn đã đổi (`flutter test --update-goldens <file>`).
- `integration_test/app_test.dart` -- thêm bước Ngân sách (mở tab, Sửa Ngân sách, chọn Danh mục, nhập số, lưu, thấy hạn mức; doc `budgets` trên Emulator) với `takeScreenshot`; chỉ `flutter analyze`, KHÔNG chạy.

**Acceptance Criteria:**
- Given tab Ngân sách, when Chủ hộ bấm "Sửa Ngân sách" và chọn Danh mục Chi, then màn con toàn phần hiện Danh mục, Kỳ, ô nhập số, "Sao từ Kỳ trước: X" khi có và nút "Lưu · X"; người khác không thấy nút.
- Given lưu, when xong, then doc `budgets/{budgetId(category_id, nhãn Kỳ)}` được ghi qua `LedgerWriter`; Rules chỉ cho Chủ hộ ghi, mọi thành viên đọc, có test Rules.
- Given Kỳ mới chưa có Ngân sách, when xem, then hạn mức Kỳ trước hiện làm mặc định nhãn "Sao từ Kỳ trước", sửa được, không có doc mới cho tới khi lưu.
- Given đổi ngày bắt đầu Kỳ, when xem Ngân sách, then hạn mức mỗi nhãn Kỳ giữ nguyên.
- Given danh sách việc khai lại sau nhập, when mở mục "Ngân sách", then tới tab Ngân sách.

## Spec Change Log

## Review Triage Log

## Design Notes

Nhãn `YYYY-MM` theo tháng của ngày đầu Kỳ giữ ID ổn định khi đổi ngày bắt đầu Kỳ trong cùng tháng; epics chỉ nói "nhãn Kỳ" nên đây là lựa chọn của story này. `effectiveBudget` đi ngược nhãn tới doc sống gần nhất; không có doc nào thì `null` ("Chưa đặt").

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: không file nào đổi
- `flutter analyze` -- expected: không lỗi
- `dart run tool/check_imports.dart` -- expected: pass
- `flutter test` chỉ các file test đã đổi/thêm (domain/budgets, domain/period, data, presentation/budgets, presentation/reports, import_export) -- expected: pass
- `node --test --test-concurrency=1 ledger.test.ts firestore.test.ts` trong `test/rules/` -- expected: pass trên Emulator đang chạy
- `flutter test integration_test` -- deferred to epic QA

### 2026-12-08 — Review pass
- verdicts: 4 layers, about 35 findings — patched 7 groups, deferred 2, rest rejected as low/cosmetic
- findings:
  - `[medium]` `patch` Create over an existing live budget (second device) refused by Rules; category_id/period_label not immutable on update — fixed with `validBudgetUpdate` + Rules tests
  - `[medium]` `patch` Redo "Ngân sách" button and non-default period start day untested; locked-editor case untested — tests added
  - `[low]` `patch` Dead `previousPeriodLabel`, unused `budgetPickTitle`, stale doc comments, stale en ARB metadata — cleaned
  - `[medium]` `defer` `SetBudget` does not check the amount currency equals the household main currency (the form enforces it) — would settle: pass main currency into the use case
  - `[low]` `defer` Re-setting a soft-deleted budget is refused by Rules (nothing soft-deletes today)
  - `[low]` `reject` Redo button uses `go` not `push` — needed to switch the shell branch; `SetBudget` accepts subcategories — UI lists only top-level; copy-fill uses canonical English parse; tab loading state comes from parent; other cosmetic notes

## Auto Run Result

Status: done

- Summary: owners set per-category budget limits per period (`budgets/{uuidv5}`, `YYYY-MM` label); the Ngân sách tab in Báo cáo is enabled with category rows, owner-only "Sửa Ngân sách", category picker and full-screen form; the previous limit is the default, computed on read; the post-import "Ngân sách" item links to the tab.
- Files: new `lib/domain/budgets/*`, `lib/data/firestore/ledger_writer/budget_dto.dart`, `lib/presentation/budgets/*`; ledger channel plumbing in `lib/domain/ledger/*`, `lib/data/**`; `firestore.rules` budgets block; Rules, unit, widget tests; Windows golden `budget_tab_compact.png`; docs section; `_budgets` step in `integration_test/app_test.dart` (analyze only).
- Review: 7 patch groups applied, 2 deferred (see `deferred` below in the log), others rejected with reasons above. Follow-up review recommended: false.
- Verification: `dart format`, `flutter analyze`, `dart run tool/check_imports.dart` clean; flutter tests for budgets, period, reports, import_export, data and domain pass; Rules `ledger.test.ts` + `firestore.test.ts` 474/474 on the running Emulator; `flutter test integration_test` deferred to epic QA; Linux golden for the budget tab is left to epic QA.
- Residual risks: deploy the `budgets` Rules to `dev` with the app build; currency check only in the form.
