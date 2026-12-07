---
title: 'Story 8.1: Tạo và quản lý Giao dịch định kỳ'
type: 'feature'
created: '2026-12-07'
status: 'done'
baseline_revision: '290574e225f4726adf74f4bb6ead6863ebf930bb'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-8-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-14-mau-giao-dich-va-ghi-nhanh-tu-mau.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-6-2-ghi-so-trong-quy-rieng-cua-minh.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Hộ chưa có chỗ khai báo khoản cố định (học phí, tiền điện) lặp mỗi N ngày/tuần/tháng/năm; Story 8.2 cần quy tắc đó để tự sinh lần lặp.

**Approach:** Thêm thực thể Quy tắc định kỳ (`recurring_rules`) đi theo đúng khuôn Mẫu giao dịch (Story 3.14 + 6.2): kênh đồng bộ chung và riêng, ghi qua `LedgerWriter` (vùng theo nội dung), Rules + test Rules, màn S32 (danh sách, trống, tạo/sửa/xoá) trong hub Hộ. Chưa sinh Giao dịch, chưa có danh sách "sắp tới", chưa bỏ qua một lần (8.2, 8.3).

## Boundaries & Constraints

**Always:**
- Quy tắc là một Mẫu cộng lịch: `kind` (Thu/Chi/Chuyển khoản, không đổi sau khi tạo), `account_id`, `to_account_id`, `category_id`, `amount`+`currency` (BẮT BUỘC, khác Mẫu: lần lặp phải có số tiền; Chuyển khoản > 0), `note`, `tags`, cộng `interval` (số nguyên 1–999), `unit` (`day|week|month|year`), `start_on` (`YYYY-MM-DD`), `show_mode` (`on_day` | `from_period_start`), `effective_from` (`YYYY-MM-DD`), `version` (int ≥ 1), `created_by` (uid). Không có `name`; hàng danh sách hiện Danh mục/Nguồn→Đích, số tiền, lịch ("Mỗi 1 tháng, từ 05/01").
- Tạo mới: `version = 1`, `effective_from = start_on`. Sửa lịch (`interval`, `unit`, `start_on`, `show_mode`) thì `version + 1` và `effective_from = hôm nay` (đồng hồ tiêm vào được); sửa nội dung khác giữ nguyên `version`. (8.3 hoàn thiện ngữ nghĩa sửa lịch.)
- Vùng đặt theo nội dung như Mẫu: có Quỹ riêng của người ghi ở `account_id`/`to_account_id` → `households/{hid}/private/{membershipId}/recurring_rules/{id}`, còn lại `households/{hid}/recurring_rules/{id}`; sửa làm đổi vùng thì xoá mềm cái cũ + tạo cái mới (ID mới) trong một lần ghi. Trường tài khoản luôn là ID thật, không bao giờ `pf:`. Người khác không chọn được Quỹ riêng của người khác (snapshot của máy không có chúng; Rules vùng riêng chỉ cho chủ vùng đọc/ghi).
- Chủ hộ và Người ghi (không bị khoá, `canRecord`) tạo/sửa/xoá mềm; Người xem chỉ đọc (không có nút tạo, Rules từ chối). Xoá luôn là xoá mềm (`deleted_at`), `delete: false` trong Rules. Ledger doc dùng `edited_at`/`server_updated_at`, ID UUID v7 do app sinh.
- Số tiền là số nguyên đơn vị nhỏ nhất + mã tiền tệ ISO 4217, không `double`. Ngày theo `YYYY-MM-DD`.
- Mọi chuỗi UI qua ARB `vi` và `en` (hai file cùng key); icon `Symbols.*_rounded`; code, comment tiếng Anh thường dùng. Không log/analytics số tiền, ghi chú, tên.
- Domain là Dart thuần, trả `Result<T, Failure>`; chỉ `lib/data/` import Firebase. Phải chạy `dart run tool/check_imports.dart`.

**Never:** sinh Giao dịch từ quy tắc, danh sách lần lặp sắp tới, "Bỏ qua/Sửa lần này", Web Locks, rule cho Giao dịch `origin: recurring` (8.2/8.3); Cloud Function; chạy `flutter test integration_test`/`flutter drive`/full suite; sinh golden Linux; file sinh (`*.g.dart`, `*.freezed.dart`) không commit.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tạo Chi hợp lệ | Chi, Danh mục, tài khoản chung, 2.000.000 ₫, mỗi 1 tháng, `start_on` 2026-01-05, `on_day` | Doc ở `households/{hid}/recurring_rules/{uuid}`, `version 1`, `effective_from 2026-01-05`, `created_by` = người dùng | — |
| Quỹ riêng của mình | Nguồn là Quỹ riêng của người ghi | Doc ở `private/{m}/recurring_rules`, người khác không đọc được | — |
| Quỹ riêng người khác | `account_id` là Quỹ riêng của người khác | Không có trong bộ chọn; `SaveRecurringRule` từ chối | `InvalidDataFailure`, không ghi |
| Người xem | Vai trò Người xem | S32 không có nút tạo/sửa/xoá; Rules từ chối ghi | Rules `permission-denied` |
| Hình dạng sai | `interval` 0 hoặc >999, thiếu số tiền, số tiền 0, Chuyển khoản âm hoặc Nguồn = Đích, Chi có `to_account_id`, Chuyển khoản có Danh mục, `start_on` không phải ngày hợp lệ, `unit` lạ | Không ghi | `InvalidDataFailure` (domain), Rules từ chối |
| Sửa lịch | Đổi `unit` hoặc `interval` | `version` +1, `effective_from` = hôm nay | — |
| Sửa nội dung | Đổi ghi chú/số tiền | `version`, `effective_from` giữ nguyên | — |
| Đổi vùng khi sửa | Đổi tài khoản từ chung sang Quỹ riêng của mình | Xoá mềm doc cũ, tạo doc mới (ID mới) ở vùng riêng, một lần ghi | — |
| Đổi `kind` | Sửa Chi thành Thu | Không cho (khoá loại ở form; Rules giữ `kind`) | `InvalidDataFailure` |
| S32 trống | Chưa có quy tắc | Một câu nói danh sách là gì + nút "Tạo" nếu có quyền (UX-DR265); Người xem chỉ có câu | — |
| Xoá | Chọn xoá, xác nhận | `deleted_at` đặt, hàng biến mất; sửa doc đã xoá bị từ chối | `InvalidDataFailure` |

</intent-contract>

## Code Map

Khuôn mẫu là Mẫu giao dịch: `grep -ril template lib test firestore.rules test/rules functions docs integration_test` ra mọi chỗ cần nhân bản (kể cả `LedgerChannel.sharedTemplates/privateTemplates`, `TemplateChange`, `template_dto.dart`, `ledger_write_plan.dart` (`_resolveTemplateChange`, `_writeTemplate`), `ledger_feed.dart`, `outbox_entry.dart`, `memory_ledger_writer.dart`, `ledger_store.dart`, `ledger_rules.dart` (`LedgerSnapshot`), `providers.dart`, `router.dart`, `app_destination.dart`, `household_hub.dart`). Thêm class sealed mới làm compiler chỉ mọi `switch` cần cập nhật.

- `lib/domain/templates/{template,template_use_cases}.dart` -- khuôn entity freezed, `validateTemplate`, `SaveTemplate` (vùng, `_templateAccount`, đổi vùng = xoá+tạo), `DeleteTemplate`. Domain mới ở `lib/domain/recurring/`.
- `lib/domain/core/ids.dart` L81 `recurringOccurrenceId` -- đã có (dùng ở 8.2); `lib/domain/transactions/transaction.dart` L49 `TransactionOrigin.recurring` đã có.
- `lib/domain/ledger/ledger_store.dart` L16–81 kênh, L128–194 `LedgerSourceState`, L289/L360/L477/L509/L542/L593 overlay -- thêm `sharedRecurringRules`, `privateRecurringRules`, `recurringRules`, `recurringRuleStamps`.
- `lib/data/firestore/ledger_writer/ledger_fields.dart`, `template_dto.dart` (khuôn `recurring_rule_dto.dart`: `Fields.all`, `fromMap` → `Result`, giữ trường lạ qua `extra`, `toMap`), `ledger_write_plan.dart`.
- `lib/data/firestore/sync/ledger_feed.dart` -- `channelCollection`, `_read`, `_forget`, `_publish`; `lib/data/firestore/outbox/outbox_entry.dart` `marksOf`; `lib/data/memory/memory_ledger_writer.dart` `_allows`, `_collections`.
- `firestore.rules` L640–660 `validTemplateRefs`, L819–830 `validTemplateContent`, L1247–1285 khối vùng riêng, L1363–1385 khối chung -- thêm `validRecurringContent`, `validRecurringRefs`, `validZoneRecurringRefs`, hai khối `recurring_rules`. Giao cho subagent `firebase:firestore-rules-author`.
- `test/rules/ledger.test.ts` -- bảng vai trò + `describe('templates (Story 3.14)')` (khuôn), builder `newTemplate`, `roles.ts`; test vùng riêng ở `test/rules/firestore.test.ts` hoặc nơi đang có test `templates` vùng riêng (grep `private.*templates`).
- `functions/src/commands/end_membership.ts` L59 đã liệt kê `recurring_rules` vùng riêng (không đổi).
- `lib/presentation/templates/{templates_screen,template_form_screen,template_labels}.dart` -- khuôn S31 → `lib/presentation/recurring/{recurring_screen,recurring_form_screen,recurring_labels}.dart` (S32). Form như S11: bộ chọn Danh mục/Tài khoản dùng lại của `lib/presentation/record/record_pickers.dart`, `AmountInput`, chọn ngày dùng lại của S11, `WriteAccessGate`, "Bỏ thay đổi?" (`discardChanges*`), `confirm_dialog`, `empty_state.dart`.
- `lib/presentation/shell/app_destination.dart` + `lib/presentation/household/household_hub.dart` L14–23 -- thêm đích `recurring` sau `templates` (đúng thứ tự UX-DR121: Mẫu giao dịch · Giao dịch định kỳ · Thùng rác); sửa doc comment. `lib/app/router.dart` -- `AppRoutes.recurring`, `newRecurring`, `editRecurring(id)`, hub child + route gốc form (khuôn `templates`); `lib/app/providers.dart` -- `recurringRuleUseCases`.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- chuỗi mới ("Giao dịch định kỳ"/"Recurring transactions", "Tạo giao dịch định kỳ", "Mỗi", ngày/tuần/tháng/năm, "Ngày bắt đầu", "Hiện vào đúng ngày" / "Hiện từ ngày đầu Kỳ", câu trống, xoá…).
- Test support `test/support/{ledger_fixtures,ledger_seed}.dart` (thêm `recurringRule()`, `seedRecurringRule`); các test hiện có liệt kê kênh/hub cần cập nhật (grep `sharedTemplates`, `householdHubItems`, `AppDestination.templates` trong `test/` và `integration_test/app_test.dart` `_expectHub`).
- `docs/firebase-environments.md` -- thêm kênh `recurring_rules` (chung + riêng), trường, ai ghi.

## Tasks & Acceptance

**Execution:**
- `lib/domain/recurring/recurring_rule.dart`, `recurring_use_cases.dart` -- entity `RecurringRule` (freezed), enum `RecurrenceUnit`, `RecurrenceShowMode` (wire name + `fromWire`), `validateRecurringRule`, `RecurringRuleDraft`, `SaveRecurringRule` (tạo/sửa, vùng theo nội dung, version/effective_from, khoá loại, đổi vùng), `DeleteRecurringRule`, `liveRecurringRules`; đồng hồ tiêm vào được.
- `lib/domain/ledger/{ledger_writer,ledger_rules,ledger_store}.dart` -- `RecurringRuleChange`, `LedgerSnapshot.recurringRules/recurringRule(id)`, hai kênh, overlay.
- `lib/data/firestore/**`, `lib/data/memory/memory_ledger_writer.dart` -- collection, DTO, plan (placement), feed, dấu outbox, server bộ nhớ.
- `firestore.rules` -- hai khối `recurring_rules` (xem Code Map); chung: đọc mọi thành viên đang hoạt động, tạo/sửa `canRecord()`; riêng: `holdsZone()`/`canWriteZone()`; `validCreate`, `validKind`, `stampedWrite`, `validChange(false)` (giữ `kind`), `version` ≥ 1 và không giảm khi sửa, ngày đúng định dạng, `delete: false`.
- `test/rules/*.test.ts` -- bảng vai trò (đọc: mọi thành viên; ghi: Chủ hộ + Người ghi; Người xem, Người ghi bị khoá bị từ chối) và các ca hình dạng sai trong I/O Matrix; vùng riêng: chỉ chủ đọc/ghi, người khác (kể cả Chủ hộ) bị từ chối. Mỗi rule một test.
- `lib/app/{providers,router}.dart`, `lib/presentation/shell/app_destination.dart`, `household/household_hub.dart` -- đích, route, hàng hub, `recurringRuleUseCases`.
- `lib/presentation/recurring/*` -- S32 (danh sách hàng, trống, nút tạo theo vai trò, xoá có xác nhận) và form (loại, số tiền, tài khoản/Nguồn/Đích, Danh mục, ghi chú, Tag, "Mỗi N [ngày|tuần|tháng|năm]", ngày bắt đầu, chọn "vào đúng ngày"/"từ ngày đầu Kỳ"; khoá loại khi sửa; chỉ Quỹ riêng của mình trong bộ chọn).
- `lib/l10n/*.arb`, `test/support/*` -- chuỗi vi/en, fixtures, seed.
- `test/domain/recurring/*_test.dart`, `test/data/firestore/ledger_writer/recurring_rule_dto_test.dart`, contract writer/store thêm ca quy tắc (tạo, sửa, xoá, trường lạ, vùng riêng, đổi vùng, offline hiện ngay), `test/presentation/recurring/*_test.dart` (quyền 4 vai trò, trống, tạo/sửa/xoá, khoá loại, "Bỏ thay đổi?", lệnh sửa lịch tăng version) -- phủ mọi dòng I/O Matrix; sửa test kênh/hub hiện có; golden Windows `recurring_compact.png` (`flutter test --update-goldens <file>`); stress 200% vi/en cho form.
- `integration_test/app_test.dart` -- thêm bước S32 (trống → tạo quy tắc "Chi, hằng tháng" → có hàng + doc `recurring_rules` trên Emulator → sửa lịch → xoá) và dòng hub; chỉ `flutter analyze`, KHÔNG chạy; gọi `takeScreenshot` ở bước đáng xem.
- `docs/firebase-environments.md` -- cập nhật.

**Acceptance Criteria:**
- Given Hộ › Giao dịch định kỳ, when Chủ hộ hoặc Người ghi tạo quy tắc Thu/Chi/Chuyển khoản với chu kỳ, ngày bắt đầu và cách hiện, then doc `recurring_rules` có `effective_from`, `version`, được ghi qua `LedgerWriter`.
- Given quy tắc dùng Quỹ riêng của chính người tạo, when lưu, then doc ở vùng riêng, chỉ chủ Quỹ thấy; người khác không chọn được Quỹ riêng của người khác (FR-13, AD-3).
- Given S32 trống, when mở, then một câu nói danh sách là gì + nút tạo theo Vai trò.
- Given Người xem, when mở S32 hoặc ghi trực tiếp, then không có nút tạo/sửa/xoá và Rules từ chối.
- Given các lệnh ở Verification, when chạy, then đều đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-07 — Review pass
- verdicts: 0 findings — skipped: `--batch` runs one epic-level review (`/bmad-code-review` of the epic diff) instead of a per-story pass.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (sau `dart run build_runner build`) -- expected: exit 0
- `flutter analyze` và `dart run tool/check_imports.dart` -- expected: không lỗi
- `flutter test` chỉ trên các file test đã thêm/sửa (domain, data, contract memory, presentation recurring, hub/router/shell, ledger store/feed) -- expected: pass
- `node --test --test-concurrency=1 <file>` trong `test/rules/` cho các file Rules đã sửa (Emulator đang chạy sẵn, không chạy `emulators:*`) -- expected: pass
- Test tự động `integration_test` -- deferred to epic QA

**Manual checks (if no CLI):**
- `git status` sạch sau khi commit (không có file sinh).

## Auto Run Result

Status: done

Tóm tắt: thêm Quy tắc định kỳ (`recurring_rules`, kênh chung + vùng riêng), ghi qua `LedgerWriter`, Rules + test Rules, màn S32 và form trong hub Hộ. Chưa sinh Giao dịch (8.2), chưa có danh sách sắp tới/bỏ qua (8.3).

Files chính: `lib/domain/recurring/*` (entity, use case), `lib/domain/ledger/*` (change, kênh, overlay), `lib/data/firestore/**` + `lib/data/memory/*` (DTO, plan, feed), `firestore.rules`, `test/rules/ledger.test.ts`, `lib/presentation/recurring/*`, router/providers/hub/l10n, test, `integration_test/app_test.dart`, `docs/firebase-environments.md`.

Review: không có lượt review theo story (batch); review cả epic sau. Patches 0, deferred 0.

Verification: `flutter analyze` sạch, `check_imports` sạch, `dart format` sạch; flutter test trên các file đổi pass; `node --test ledger.test.ts` 214/214 pass trên Emulator. Test tự động `integration_test`: deferred to epic QA (chỉ analyze). Golden Linux chưa sinh.

Rủi ro: subagent `firestore-rules-author` không chạy được nên Rules viết tay; Rules phải deploy lên dev cùng hoặc trước bản app; Quy tắc chưa vào file xuất JSON.
