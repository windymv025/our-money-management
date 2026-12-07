---
title: 'Story 8.3: Lần lặp sắp tới, sửa hoặc bỏ qua một lần'
type: 'feature'
created: '2026-12-07'
status: 'done'
baseline_revision: 'f4ace248e46938edf18a585f26a4a187401c9874'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-8-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-8-2-tu-sinh-lan-lap-dung-mot-lan.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Quy tắc định kỳ đã tự sinh Giao dịch (8.2) nhưng người dùng chưa thấy được các lần lặp sắp tới, chưa bỏ qua hay sửa riêng một lần được mà không sửa cả chuỗi.

**Approach:** S32 thêm mục "Lần lặp sắp tới" là phép suy ra bằng hàm thuần (không lưu). "Bỏ qua lần này" tạo trước xác ghi của lần lặp (cùng ID UUID v5, đã xoá mềm) để máy nào cũng không sinh lại; "Sửa lần này" sinh ngay đúng lần đó với số tiền/ghi chú đã sửa (cùng ID), chuỗi giữ nguyên. Sửa lịch của quy tắc (`version` +1, `effective_from` = hôm nay) đã có từ 8.1: 8.3 chỉ khoá nó bằng test.

## Boundaries & Constraints

**Always:**
- Hàm thuần `upcomingOccurrences(snapshot, today, {perRule = 3})` trong `lib/domain/recurring/`: với mỗi quy tắc còn sống trong snapshot (nên không có quy tắc Quỹ riêng của người khác), lấy `perRule` ngày lặp đầu tiên có ngày ≥ hôm nay (và ≥ `effective_from`) mà snapshot chưa có Giao dịch ID `recurringOccurrenceId(rule.id, ngày)` (kể cả đã xoá). Duyệt lười, chỉ tới hôm nay + 5 năm; sắp theo ngày rồi ID quy tắc. Không lưu gì.
- Dùng chung với 8.2 một hàm dựng Giao dịch lần lặp (tách từ `GenerateRecurringTransactions` ra hàm cấp file, hành vi 8.2 không đổi): `created_by` = người tạo quy tắc, `generated_by`/`updated_by` = người trên máy, `rule_id`, `rule_version`, `origin recurring`, `fx_to_main` như 8.2.
- Use case `SkipRecurringOccurrence` và `EditRecurringOccurrence` (cùng file mới `recurring_occurrence_use_cases.dart`), qua `LedgerWriter`, một batch mỗi lần. Chỉ cho ngày đúng là một lần lặp của quy tắc còn sống chưa có Giao dịch ID đó; quy tắc không đủ điều kiện sinh (tài khoản đã xoá, thiếu tỷ giá…) thì `InvalidDataFailure`, không ghi; quy tắc không có → `NotFoundFailure`.
  - Bỏ qua: `TransactionChange.create` của Giao dịch lần lặp có `deletedAt` khác null; writer đặt `deleted_at = edited_at` khi tạo Giao dịch `origin recurring` mang `deletedAt` (xác ghi đủ nội dung nên khôi phục từ Thùng rác = bỏ "bỏ qua").
  - Sửa: tạo Giao dịch sống của lần đó với `amount` (cùng tiền tệ của quy tắc, ≠ 0, Chuyển khoản > 0) và `note` đã sửa; Giao dịch mang `rule_version` của quy tắc nên các lần khác không đổi. Sửa tiếp sau đó là Giao dịch thường (3.11).
- Rules (`firestore.rules`, `validRecurringCreate`): cho phép `deleted_at == null` hoặc `deleted_at == edited_at` (xác ghi của lần bỏ qua); mọi điều kiện khác của 8.2 giữ nguyên; Giao dịch không phải recurring vẫn không được tạo với `deleted_at`. Viết tay (không dùng subagent rules-author), một test mỗi nhánh. Writer bộ nhớ (`memory_ledger_writer.dart`) theo đúng luật đó.
- S32: mục "Lần lặp sắp tới" dưới danh sách quy tắc (ẩn khi không có lần nào; có cả với Người xem nhưng không có nút). Mỗi hàng: ngày (`formatDay`), tên (như `recurringTitle`), số tiền; Chủ hộ/Người ghi (`recordTransactions`) có nút "Bỏ qua lần này" và "Sửa lần này" (menu ba chấm hoặc hai nút văn bản). Bỏ qua xong hiện snackbar ngắn; Sửa mở hộp thoại số tiền (`AmountInput`) + ghi chú. S32 "trống" (không quy tắc) vẫn như 8.1. Hôm nay lấy từ `appTodayProvider`. Chuỗi mới vào ARB `vi` và `en` cùng key (và `test/support/long_text_localizations.dart` nếu file đó đòi). Icon `Symbols.*_rounded`.
- Sửa lịch: `SaveRecurringRule` đã tăng `version` và đặt `effective_from` = hôm nay khi đổi `interval/unit/start_on/show_mode`; Giao dịch đã sinh giữ nguyên `rule_version` cũ và ID cũ; `occurrenceDays` chỉ lấy từ `effective_from`. Không đổi code, chỉ thêm test.
- Code, comment tiếng Anh thường dùng; domain thuần trả `Result`; chỉ `lib/data/` import Firebase (`dart run tool/check_imports.dart`); không log/analytics số tiền, ghi chú, tên.

**Never:** Cloud Function; lưu danh sách lần lặp; Carry-over (8.4); chạy `flutter test integration_test`/`flutter drive`/full suite/`npm test` đầy đủ; golden Linux; commit file sinh (`*.g.dart`, `*.freezed.dart`); `firebase deploy`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Danh sách sắp tới | Quy tắc hằng tháng từ 05/01, hôm nay 2026-03-10, đã sinh tới 05/03 | 05/04, 05/05, 05/06 (3 lần), sắp theo ngày cùng các quy tắc khác | — |
| Đã sinh trước (từ đầu Kỳ) | Lần 25/03 đã có Giao dịch | Không nằm trong danh sách | — |
| Đã bỏ qua | Lần 05/06 có xác ghi | Không nằm trong danh sách, máy nào cũng không sinh lại | — |
| Quy tắc xoá / Quỹ riêng người khác | Không có trong snapshot hoặc đã xoá | Không có lần nào | — |
| UJ-5 | Bỏ qua lần 05/06, rồi chạy sinh tới 07/2026 | Kỳ tháng 6 không có khoản đó (xác ghi ẩn), Kỳ tháng 7 có lại | — |
| Bỏ qua | Lần hợp lệ chưa có Giao dịch | Một batch tạo Giao dịch ID v5 có `deleted_at = edited_at` | — |
| Bỏ qua hai lần | Máy khác đã bỏ qua trước | Tạo trùng ID là thành công (như 8.2) | — |
| Ngày không phải lần lặp / đã có Giao dịch | Ngày lệch lịch hoặc ID đã có | Không ghi | `InvalidDataFailure` |
| Sửa lần này | Số tiền mới 2.500.000 ₫, ghi chú mới | Giao dịch sống ID v5 của lần đó mang số tiền/ghi chú mới, `rule_version` của quy tắc; lần khác giữ nguyên | — |
| Sửa số tiền sai | Số tiền 0, khác tiền tệ | Không ghi | `InvalidDataFailure` |
| Người xem | Vai trò Người xem | Danh sách hiện, không có nút; Rules từ chối ghi | Rules `permission-denied` |
| Sửa lịch | Đổi `interval` ngày 2026-03-10 | `version` +1, `effective_from` = hôm nay; lần đã sinh giữ `rule_version`/ID; chỉ ngày ≥ `effective_from` sinh tiếp | — |
| Rules: xác ghi | Recurring create `deleted_at = edited_at`, rule hợp lệ | Cho phép | — |
| Rules: sai | Xác ghi với `deleted_at ≠ edited_at`; Giao dịch `normal` có `deleted_at` | — | `permission-denied` |

</intent-contract>

## Code Map

- `lib/domain/recurring/generate_recurring.dart` -- `_eligible`, `_transactionOf` (tách ra hàm cấp file dùng chung, thêm tham số `amount`, `note`, `deleted`); vòng sinh giữ nguyên.
- `lib/domain/recurring/recurrence.dart` -- `occurrenceDays` (dùng `rule.copyWith(effectiveFrom: hôm nay)` để nhảy tới hôm nay mà không duyệt cả quá khứ).
- `lib/domain/recurring/upcoming_occurrences.dart` (mới), `recurring_occurrence_use_cases.dart` (mới) -- hàm thuần và hai use case; `RecurringRuleUseCases` (`recurring_use_cases.dart`) thêm `skip`/`edit` hoặc provider riêng.
- `lib/domain/ledger/ledger_writer.dart` (doc `TransactionChange.create`), `lib/data/firestore/ledger_writer/ledger_write_plan.dart` L1030 `deletedAt: change.op == WriteOp.delete ? editedAt : null` -- giữ `editedAt` khi create recurring có `deletedAt`; `lib/data/firestore/ledger_writer/transaction_dto.dart` đã ghi `deleted_at`.
- `lib/data/memory/memory_ledger_writer.dart` L292 `next[LedgerFields.deletedAt] == null` (create) -- cho phép `== editedAt` khi `origin recurring`.
- `firestore.rules` L931–950 `validRecurringCreate` (`data.get('deleted_at', null) == null`), khối content L1116/1138 (xem có chặn `deleted_at` khi create không); `test/rules/ledger.test.ts` `describe('recurring occurrences (Story 8.2)')` -- thêm nhánh xác ghi. Chạy `node --test --test-concurrency=1 ledger.test.ts` trong `test/rules/` (Emulator chạy sẵn).
- `lib/presentation/recurring/recurring_screen.dart`, `recurring_labels.dart` -- mục sắp tới, hàng, hộp thoại sửa; `lib/app/providers.dart` L998 `recurringRuleUseCases`, `appTodayProvider` L486, `currencyRatesProvider` (tỷ giá, như `recurringGenerator` L1216–1270); `lib/presentation/amount/amount_input.dart` (`AmountInput`, `AmountInputController`).
- `lib/l10n/app_vi.arb`, `app_en.arb`; test: `test/presentation/recurring/recurring_screen_test.dart` (khuôn `_seeded`, `pumpShell`; `testClock`/`testNow` ở `test/support/fake_household_repository.dart` L273 — kiểm hôm nay của test, chọn ngày bắt đầu quy tắc để seed cũ không đổi hàng nào ngoài mục mới) + goldens Windows.
- `test/domain/recurring/{upcoming_occurrences_test,recurring_occurrence_use_cases_test}.dart` (mới), `generate_recurring_test.dart`/`recurring_use_cases_test.dart` (test UJ-5 và sửa lịch), `test/data/firestore/ledger_writer/*` + `test/data/memory/*` (create recurring có `deletedAt`), `docs/firebase-environments.md`.
- `integration_test/app_test.dart` -- bước: mở S32, thấy "Lần lặp sắp tới", bỏ qua một lần; chỉ `flutter analyze`, KHÔNG chạy; `takeScreenshot`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/recurring/*` -- tách hàm dựng lần lặp, `upcomingOccurrences`, `SkipRecurringOccurrence`, `EditRecurringOccurrence`.
- `ledger_write_plan.dart`, `memory_ledger_writer.dart`, `firestore.rules` -- xác ghi bỏ qua (create recurring có `deleted_at = edited_at`).
- `lib/app/providers.dart`, `lib/presentation/recurring/*`, ARB -- mục "Lần lặp sắp tới", bỏ qua, sửa.
- Test: hàm thuần, use case, UJ-5 (bỏ qua 06 → Kỳ 06 không có, Kỳ 07 có), sửa lịch (`version`, `effective_from`, giữ Giao dịch đã sinh), writer/DTO, Rules mọi nhánh ma trận, widget S32 (có/không nút theo vai trò, bỏ qua, sửa) và golden Windows của S32, `integration_test` (chỉ analyze).
- `docs/firebase-environments.md` -- ghi xác ghi bỏ qua.

**Acceptance Criteria:**
- Given S32, when xem "Lần lặp sắp tới", then danh sách lần lặp của mọi quy tắc xem được, sắp theo ngày, suy ra bằng hàm thuần, không lưu, không gồm Quỹ riêng của người khác.
- Given một lần lặp sắp tới, when "Bỏ qua lần này", then xác ghi cùng ID v5 có `deleted_at` được tạo, không máy nào sinh lại, Kỳ đó không có khoản, Kỳ sau tự có lại.
- Given một lần lặp, when "Sửa lần này", then chỉ Giao dịch của lần đó đổi, chuỗi giữ nguyên.
- Given sửa lịch quy tắc, when lưu, then `version` tăng, chỉ áp từ `effective_from`, lần đã sinh giữ nguyên.
- Given các lệnh ở Verification, when chạy, then đều đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-07 — Review pass
- verdicts: 0 findings — skipped: `--batch` runs one epic-level review (`/bmad-code-review` of the epic diff) instead of a per-story pass.

## Verification

**Commands:**
- `dart run build_runner build` rồi `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- expected: exit 0
- `flutter analyze` và `dart run tool/check_imports.dart` -- expected: không lỗi
- `flutter test` chỉ trên file test đã thêm/sửa (recurring domain, ledger writer, memory writer, recurring screen; `--update-goldens` chỉ cho S32 trên Windows) -- expected: pass
- `node --test --test-concurrency=1 ledger.test.ts` trong `test/rules/` (Emulator chạy sẵn, không `emulators:*`) -- expected: pass
- Test tự động `integration_test` -- deferred to epic QA

**Manual checks (if no CLI):**
- `git status` sạch sau khi commit (không có file sinh).

## Auto Run Result

Status: done

Tóm tắt: S32 có mục "Lần lặp sắp tới" (hàm thuần `upcomingOccurrences`, không lưu); "Bỏ qua lần này" tạo xác ghi cùng ID v5 (`deleted_at = edited_at`), "Sửa lần này" sinh đúng lần đó với số tiền/ghi chú mới; Rules cho tạo xác ghi recurring; sửa lịch được khoá bằng test (UJ-5 có test).

Verification: `flutter analyze`, `check_imports`, `dart format` sạch; flutter test trên recurring, ledger_writer, memory, recurring screen, ledger pass (383); `node --test ledger.test.ts` 229/229 trên Emulator. Test tự động `integration_test`: deferred to epic QA (chỉ analyze). Golden Windows của S32 đã cập nhật.

Rủi ro: Rules phải deploy lên dev trước hoặc cùng bản app; skip/edit chờ tối đa 5 giây lấy tỷ giá như bộ sinh; Linux goldens để epic QA.
