---
title: 'Story 8.2: Tự sinh lần lặp đúng một lần'
type: 'feature'
created: '2026-12-07'
status: 'done'
baseline_revision: '4fead8c0dee327b20c9c810a6072ecc15e3e1be6'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-8-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-8-1-tao-va-quan-ly-giao-dich-dinh-ky.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Quy tắc định kỳ (8.1) chưa sinh Giao dịch nào; sổ chưa tự chạy, và chưa có cách bảo đảm nhiều máy hay lúc mất mạng không sinh trùng.

**Approach:** Một tác vụ nền phía client (khuôn `PrivateTransferPinner` + `BackgroundTaskRunner`, khoá một-máy `DeviceLock`/Web Locks) sinh các lần lặp đến hạn qua `LedgerWriter`, mỗi lần một batch, ID UUID v5 `recurringOccurrenceId(rule_id, ngày)`; tạo trùng ID được coi là thành công (đã có trong `commitPlannedWrites`). Rules chỉ cho tạo Giao dịch `origin: recurring` khi quy tắc còn sống, `occurred_on ≥ effective_from` và `rule_version` khớp.

## Boundaries & Constraints

**Always:**
- Ngày lặp (hàm thuần trong `lib/domain/recurring/`): neo ở `start_on`, lần thứ n = `start_on` + n×`interval` đơn vị (ngày/tuần/tháng/năm); tháng/năm tính từ ngày của `start_on`, tháng không có ngày đó thì rơi vào ngày cuối tháng (29–31 → 28/29/30; 29/2 năm không nhuận → 28/2), không cộng dồn. Chỉ lấy ngày ≥ `effective_from` (và ≥ `start_on`).
- Đích sinh: `on_day` → tới hôm nay (ngày lịch của đồng hồ máy, tiêm được); `from_period_start` → tới ngày cuối Kỳ hiện tại (`currentPeriod(startDay: periodStartDay)`). Lần lặp sinh trước ngày vẫn mang `occurred_on` của chính nó. Tối đa 1000 lần lặp mỗi quy tắc mỗi lượt; phần còn lại ở lượt sau (lượt chạy lại khi sổ đổi).
- Một lần lặp = một batch = một `TransactionChange.create` qua `LedgerWriter` (không bao giờ ghi thẳng Firestore); ID = `recurringOccurrenceId(rule.id, iso)`. Bỏ qua lần có ID đã có trong snapshot (kể cả đã xoá mềm: xoá/bỏ qua một lần không bị sinh lại). Giao dịch sinh có `origin: recurring`, `occurred_on` = ngày lặp, `occurred_at` = 12:00 UTC ngày đó (chỉ để sắp xếp), nội dung của quy tắc (Danh mục, tiền, ghi chú, tag, Nguồn/Đích), `fx_to_main` theo tỷ giá hiện hành như `entryRateOf` (tiền tệ khác tiền tệ chính).
- Giao dịch có thêm ba trường (cả ba kind, mặc định null; DTO + Rules): `rule_id`, `rule_version` (int), `generated_by` (uid máy sinh). `created_by` = `rule.createdBy` (ngoại lệ duy nhất của quy tắc "writer đóng dấu `created_by` = người ghi": chỉ khi `origin = recurring` và `createdBy` không rỗng; `created_at` vẫn là `edited_at` của batch); `updated_by` và `generated_by` = người trên máy.
- Chỉ sinh khi: người dùng `recordTransactions` (không phải Người xem, không bị khoá), quy tắc còn sống, tài khoản/Nguồn/Đích có trong snapshot của máy và chưa xoá, Danh mục còn dùng được (kind Thu/Chi); quy tắc không đủ điều kiện thì bỏ qua êm (không báo lỗi, không UI). Quy tắc dính Quỹ riêng của người khác không có trong snapshot nên không sinh. Một lần ghi lỗi thì dừng quy tắc đó, các quy tắc khác vẫn chạy; không bao giờ ném lỗi ra ngoài tác vụ.
- Chạy chỉ sau khi các kênh cần có snapshot từ máy chủ (`BackgroundTaskRunner.run`, `LedgerStore.serverSynced`) và dưới khoá `ourmoney.{hid}.generate-recurring`; mỗi thay đổi của sổ hoặc quy tắc hẹn một lượt sau 2 giây (gộp), khoá đang giữ nơi khác thì hẹn lại — y khuôn `PrivateTransferPinner`. Người dùng không thấy bước này (không spinner, không snackbar, UX-DR386); không dùng Cloud Function.
- Rules (`firestore.rules`): tạo Giao dịch `origin: recurring` (vùng chung và vùng riêng): `canRecord()` / `canWriteZone()`, `stampedWrite()`, `write_op = create`, `id = docId`, `rule_id` và `rule_version` đúng kiểu, `generated_by = request.auth.uid`, `created_by` = `created_by` của quy tắc (không phải người gọi), quy tắc tồn tại (vùng chung hoặc vùng riêng của người gọi), chưa xoá, `occurred_on ≥ effective_from`, `rule_version = rule.version`. Giao dịch `origin ≠ recurring` giữ nguyên luật cũ (`created_by = uid`) và không được mang `rule_id`/`rule_version`/`generated_by`. Sửa/xoá Giao dịch recurring theo luật Giao dịch hiện có (Story 3.11), `rule_id`/`rule_version`/`generated_by`/`created_by` không đổi khi sửa. Mỗi rule một test.
- Ngân sách lookup của batch (`maxBatchLookups`): tạo recurring tính thêm lookup của quy tắc trong `ledger_write_plan.dart`.
- Chuỗi UI: không thêm. Code, comment tiếng Anh thường dùng. Không log/analytics số tiền, ghi chú, tên. Domain là Dart thuần trả `Result`; chỉ `lib/data/` import Firebase; chạy `dart run tool/check_imports.dart`.

**Never:** danh sách lần lặp sắp tới, "Bỏ qua/Sửa lần này" (8.3); rule cho tạo Giao dịch đã `deleted_at` (8.3); Carry-over (8.4); Cloud Function; chạy `flutter test integration_test` / `flutter drive` / full suite; golden Linux; commit file sinh (`*.g.dart`, `*.freezed.dart`).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đến hạn, đang mở app | Quy tắc hằng tháng từ 2026-01-05, hôm nay 2026-03-10, chưa có lần nào | 3 Giao dịch (05/01, 05/02, 05/03), mỗi cái một batch, ID v5 theo ngày, `origin recurring`, `created_by` = người tạo quy tắc, `generated_by` = người trên máy | — |
| Mất mạng lâu | Máy đầu tiên có mạng sau nhiều kỳ | Sinh đủ các ngày bị lỡ, mỗi cái đúng ngày của nó | — |
| Hai máy cùng sinh | Hai máy gửi cùng ID | Chỉ một Giao dịch; máy sau bị Rules từ chối vì ID đã có → `taken` (thành công) | — |
| Chạy lại | Mọi lần lặp đã có | Không ghi gì | — |
| Ngày 31 | Hằng tháng `start_on` 2026-01-31 | 31/01, 28/02, 31/03, 30/04…; 29/2 hằng năm → 28/2 năm không nhuận | — |
| Từ đầu Kỳ | `from_period_start`, Kỳ bắt đầu ngày 1, hôm nay 2026-03-10, lần lặp 2026-03-25 | Sinh ngay với `occurred_on` 2026-03-25 | — |
| Sửa lịch | `effective_from` = hôm nay, `version` +1 | Chỉ ngày ≥ `effective_from` được sinh; Giao dịch cũ giữ `rule_version` cũ; lần đã có ID giữ nguyên | — |
| Người xem / bị khoá | Vai trò Người xem | Không sinh | Rules cũng từ chối |
| Nguồn là Quỹ riêng người khác | Quy tắc không có trong snapshot | Không sinh | — |
| Quy tắc đã xoá, tài khoản đã xoá | — | Không sinh | Rules từ chối nếu ghi trực tiếp |
| Ghi trực tiếp sai | `rule_version` lệch, `occurred_on` < `effective_from`, `created_by` ≠ người tạo quy tắc, `generated_by` ≠ người gọi, quy tắc không tồn tại/đã xoá | — | Rules `permission-denied` |
| Giao dịch thường mang `rule_id` | `origin normal` có `rule_id` | — | Rules từ chối |

</intent-contract>

## Code Map

Khuôn: `lib/domain/transactions/private_transfer_pins.dart` L278–382 (`PrivateTransferPinner`, tên tác vụ, `needs`), `lib/app/providers.dart` L1085–1200 (`backgroundTaskRunner`, `privateTransferPinner`) + `lib/app/app.dart` L102 (`ref.listen`). `lib/domain/sync/background_tasks.dart` (`DeviceLock`, `BackgroundTaskRunner`).

- `lib/domain/core/ids.dart` L81 `recurringOccurrenceId`, `lib/domain/transactions/transaction.dart` -- ID có sẵn; thêm `ruleId`, `ruleVersion`, `generatedBy` (nullable) vào `Income`/`Expense`/`Transfer`.
- `lib/domain/recurring/recurrence.dart` (mới) -- `occurrenceDays(rule, through, {limit})`, `generationHorizon(rule, today, periodStartDay)`; thuần.
- `lib/domain/recurring/generate_recurring.dart` (mới) -- `GenerateRecurringTransactions` (use case: snapshot, today, uid, tiền tệ chính, tỷ giá, `periodStartDay`; mỗi lần lặp một `writer.write`), `RecurringGenerator` (lắng nghe `store.watch()`, hẹn 2 s, chạy qua runner; `dispose`), `recurringGenerateTaskName = 'generate-recurring'`, `recurringGenerateChannels` (các kênh giao dịch, tài khoản, Danh mục, quy tắc chung + riêng).
- `lib/domain/ledger/ledger_store.dart` -- kênh `LedgerChannel.*` hiện có; `LedgerWriter`/`LedgerStore` không đổi hợp đồng.
- `lib/data/firestore/ledger_writer/transaction_dto.dart` -- trường `rule_id`, `rule_version`, `generated_by` (`Fields.all`, `fromMap`, `content`, `toTransaction`); `ledger_write_plan.dart` L1000 `_writeTransaction` (ngoại lệ `created_by`, lookup) ; `lib/data/memory/memory_ledger_writer.dart` (tạo trùng ID = thành công như Firestore; giữ `created_by` recurring); `lib/data/firestore/outbox/outbox_entry.dart`, `sync/ledger_feed.dart` đọc/ghi giao dịch qua DTO nên theo.
- `lib/app/providers.dart`, `lib/app/app.dart` -- `recurringGenerator` provider (keepAlive; `null` khi chưa có runner/writer/scope/hộ, hoặc không `recordTransactions`; tỷ giá từ `currencyRatesProvider`, `periodStartDay` và tiền tệ chính của hộ), `ref.listen` ở `app.dart`.
- `firestore.rules` -- `validRecurringCreate`/`ruleOf` cho hai khối `transactions` (chung L~1000 và vùng riêng L~1247); `validCreate` hiện bắt `created_by == uid`. Giao cho subagent `firebase:firestore-rules-author` nếu chạy được, không thì viết tay.
- `test/rules/ledger.test.ts` (+ nơi test Giao dịch vùng riêng) -- thêm `describe('recurring occurrences (Story 8.2)')`, builder giao dịch recurring.
- `test/support/{ledger_fixtures,ledger_seed}.dart` -- thêm `ruleId/ruleVersion/generatedBy` nếu cần.
- `docs/firebase-environments.md` -- ghi trường mới và luật tạo recurring.

## Tasks & Acceptance

**Execution:**
- `lib/domain/transactions/transaction.dart`, `transaction_dto.dart`, `ledger_write_plan.dart`, `memory_ledger_writer.dart` -- ba trường mới + `created_by` recurring + lookup -- nền cho Rules và writer.
- `lib/domain/recurring/recurrence.dart`, `generate_recurring.dart` -- hàm ngày lặp, use case sinh, tác vụ nền.
- `lib/app/{providers,app}.dart` -- nối tác vụ nền vào app, chỉ cho người ghi.
- `firestore.rules`, `test/rules/*.test.ts` -- luật tạo recurring + test mọi nhánh I/O Matrix (Emulator đang chạy sẵn: chỉ `node --test --test-concurrency=1 <file>` trong `test/rules/`).
- `test/domain/recurring/recurrence_test.dart` -- ngày 29–31, năm nhuận, tuần/ngày, `effective_from`, đích theo chế độ, giới hạn 1000.
- `test/domain/recurring/generate_recurring_test.dart` -- use case + `RecurringGenerator` trên `MemoryLedgerWriter`/store bộ nhớ: sinh đủ ngày lỡ, không sinh lại, bỏ qua lần đã xoá, Người xem/Quỹ riêng người khác/quy tắc xoá không sinh, `created_by`/`generated_by`/`rule_version`, một lỗi ghi không chặn quy tắc khác.
- `test/data/firestore/ledger_writer/transaction_dto_test.dart` và contract writer -- trường mới, trường lạ, tạo trùng ID thành công, **contract test hai máy** (hai writer cùng ID → một Giao dịch).
- `integration_test/app_test.dart` -- bước: quy tắc có `start_on` đã qua → mở app → Giao dịch xuất hiện trong sổ không có bước nào của người dùng; chỉ `flutter analyze`, KHÔNG chạy; `takeScreenshot` ở bước đáng xem.
- `docs/firebase-environments.md` -- cập nhật.

**Acceptance Criteria:**
- Given máy Chủ hộ/Người ghi mở app có mạng và đã có snapshot từ máy chủ, when có lần lặp đến hạn, then Giao dịch được sinh qua `LedgerWriter` với ID UUID v5, đúng ngày, `created_by`/`generated_by` như trên và người dùng không thấy bước sinh.
- Given hai máy sinh cùng lần lặp, when đồng bộ, then chỉ một Giao dịch tồn tại và máy còn lại coi là thành công (contract test hai máy).
- Given mọi máy mất mạng lúc đến hạn, when máy đầu tiên có mạng mở app, then lần lặp sinh với đúng ngày của nó; ngày 29–31 rơi vào ngày cuối tháng nếu tháng thiếu.
- Given Người xem hoặc máy không có quyền tạo đúng Giao dịch đó, when mở app, then không sinh; Rules chỉ cho tạo khi quy tắc còn sống, `occurred_on ≥ effective_from` và `rule_version` khớp.
- Given các lệnh ở Verification, when chạy, then đều đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-07 — Review pass
- verdicts: 0 findings — skipped: `--batch` runs one epic-level review (`/bmad-code-review` of the epic diff) instead of a per-story pass.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` (sau `dart run build_runner build`) -- expected: exit 0
- `flutter analyze` và `dart run tool/check_imports.dart` -- expected: không lỗi
- `flutter test` chỉ trên các file test đã thêm/sửa (recurrence, generate_recurring, DTO, contract writer, test chạm `Transaction`) -- expected: pass
- `node --test --test-concurrency=1 <file>` trong `test/rules/` cho file Rules đã sửa (Emulator chạy sẵn, không chạy `emulators:*`) -- expected: pass
- Test tự động `integration_test` -- deferred to epic QA

**Manual checks (if no CLI):**
- `git status` sạch sau khi commit (không có file sinh).

## Auto Run Result

Status: done

Tóm tắt: tác vụ nền phía client sinh lần lặp của Quy tắc định kỳ qua `LedgerWriter` (ID UUID v5, một batch mỗi lần lặp, khoá một-máy, chỉ sau snapshot máy chủ); Giao dịch có thêm `rule_id`, `rule_version`, `generated_by`; Rules chỉ cho tạo khi quy tắc còn sống, `occurred_on ≥ effective_from`, `rule_version` khớp.

Verification: `flutter analyze`, `check_imports`, `dart format` sạch; flutter test trên recurring, ledger_writer, transactions pass; `node --test ledger.test.ts` 227/227 pass trên Emulator. Test tự động `integration_test`: deferred to epic QA (chỉ analyze).

Rủi ro: Rules phải deploy lên dev cùng hoặc trước bản app; Rules viết tay (subagent rules-author không dùng); chi phí lookup Rules của giao dịch recurring (2) chưa kiểm chứng trên Emulator; quy tắc tiền tệ khác/thiếu tỷ giá bị bỏ qua êm; Giao dịch sinh có `created_by` = người tạo quy tắc nên người khác không chuyển vùng được.
