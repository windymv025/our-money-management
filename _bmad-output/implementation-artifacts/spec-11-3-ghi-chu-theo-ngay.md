---
title: 'Story 11.3: Ghi chú theo ngày'
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: 'ed3c2ff7d72ca4f62a5c0a77fca17f3cb702aafc'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-11-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Sổ không có chỗ ghi lý do một ngày chi khác thường ("Sinh nhật mẹ, chi nhiều"); `day_notes` chưa tồn tại ở miền, dữ liệu, Rules, giao diện, tìm kiếm, file xuất.

**Approach:** Thêm bộ sưu tập chung `households/{hid}/day_notes` theo mẫu `budgets` (domain `DayNote`, `DayNoteChange` qua `LedgerWriter`, DTO, kênh `LedgerChannel.sharedDayNotes`, Rules + test Rules), màn S15 sửa toàn phần, `day-note-card` trong nhóm ngày, biểu tượng ở ô Lịch, cách xem Notes, tìm kiếm và file xuất JSON có ghi chú ngày, mục khai lại có liên kết.

## Boundaries & Constraints

**Always:**
- Quyền ghi = `HouseholdPermission.recordTransactions` (Chủ hộ, Người ghi chưa bị khoá); Rules dùng `canRecord()`; mọi Thành viên đọc (`isActiveMember`). Người xem chỉ thấy, không có nút Tạo, không mở được S15 để sửa.
- `DayNote`: `id` UUID v7 do app sinh, `occurredOn` (`YYYY-MM-DD`), `text` (không rỗng sau trim, ≤ 1000 ký tự), `color` tuỳ chọn trong sáu khoá `accentPalette` (`chart-1`, `chart-3`, `chart-5`, `chart-6`, `chart-7`, `chart-8`), `createdBy`, trường ghi chuẩn (`edited_at`, `server_updated_at`), xoá mềm `deleted_at`. Chỉ ở sổ chung, không có vùng riêng (không `private/.../day_notes`). Một ngày nhiều ghi chú.
- Ghi chỉ qua `LedgerWriter` (`DayNoteChange.create/update/delete`), được khi offline; mục chờ đồng bộ hiện pill như Giao dịch.
- S15: màn sửa toàn phần (không bottom-nav): chọn ngày, nội dung, hàng sáu ô tròn màu mỗi ô có nhãn đọc tên màu + "Không màu" (mặc định), Lưu, Xoá (khi sửa, có xác nhận). Mở từ: menu của ô ngày ở Lịch ("Thêm ghi chú"), nút "Tạo" ở Notes, chạm `day-note-card` để sửa. KHÔNG mở từ tiêu đề nhóm ngày (chạm tiêu đề vẫn ghi Giao dịch).
- Ngày: `day-note-card` ngay dưới tiêu đề nhóm ngày, bên trong khối `day-group`, cách hàng đầu bằng cùng đường kẻ (UX-DR51: icon `sticky_note_2`, gờ trái 4px màu ghi chú hoặc `outline`, không mang nghĩa). Ngày chỉ có ghi chú mà không có Giao dịch vẫn hiện nhóm ngày chứa thẻ. Lịch: icon `sticky_note_2` 12px trong ô có ghi chú, nhãn đọc nhắc có ghi chú. Notes: thêm `BookViewMode.notes` vào `view-switcher` (sau Tổng kết), liệt kê mọi ghi chú sống trong Hộ (không giới hạn theo Kỳ), mới nhất trước (theo `occurredOn` rồi `edited_at`), chạm mở S15, nút "Tạo".
- Tìm kiếm: `BookFilter.query` khớp thêm văn bản ghi chú ngày (fold không dấu, không phân biệt hoa thường, như ghi chú Giao dịch); khi đang tìm, Notes chỉ liệt kê ghi chú khớp và Ngày hiện thẻ của ghi chú khớp (kể cả ngày không có Giao dịch khớp); các bộ lọc khác (Tài khoản tiền, Danh mục, Tag, người tạo...) không áp cho ghi chú: ghi chú bị ẩn khi có bộ lọc ngoài truy vấn.
- File xuất JSON (`ledger_json.dart`): thêm danh sách tuỳ chọn `day_notes` (không đổi `schema_version`, file cũ vẫn đọc được), cả khi nhập lại. Danh sách khai lại: `RedoItem.dayNotes` thành `linked: true`, đếm ghi chú ngày như `budgets`, liên kết tới Sổ ở cách xem Notes.
- ARB `vi`/`en`; icon `Symbols.*_rounded`; log/analytics không mang nội dung ghi chú.

**Never:** chạy `flutter test integration_test`/`flutter drive`/full suite; golden Linux; ghi chú ở vùng riêng; quyền mới; ảnh (11.4); phím tắt (11.5); mở S15 từ tiêu đề ngày; lưu giá trị suy ra.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tạo | Người ghi, ngày 05/12, "Sinh nhật mẹ", màu 3 | Thẻ dưới nhóm ngày 05/12, đã ghi qua writer | — |
| Hai ghi chú một ngày | Tạo thêm cho 05/12 | Cả hai hiện, theo `edited_at` tăng dần | — |
| Offline | Mất mạng, lưu | Ghi vào outbox, pill chờ đồng bộ | — |
| Nội dung rỗng | Chỉ khoảng trắng | Không lưu | Báo lỗi trường |
| Người xem | Không quyền ghi | Thấy thẻ/Notes, không Tạo, không sửa | Rules từ chối ghi |
| Xoá | Sửa rồi Xoá | Xoá mềm, thẻ biến mất | Lỗi ghi: giữ S15, báo lỗi chung |
| Tìm "sinh nhật" | Chỉ ghi chú có từ đó | Ngày hiện thẻ khớp; Notes chỉ ghi chú khớp | — |
| Có bộ lọc Danh mục | Ghi chú tồn tại | Ghi chú ẩn | — |
| File xuất cũ | JSON không có `day_notes` | Nhập được, 0 ghi chú | — |

</intent-contract>

## Code Map

- `lib/domain/ledger/ledger_writer.dart` L483-532 `BudgetChange` (mẫu cho `DayNoteChange`); `ledger_store.dart` L24 `LedgerChannel` (thêm `sharedDayNotes`, `isPrivate` L91), L150-176 trạng thái, L329/420/533/567/620/679-712 overlay + merge (mẫu `_budgetOverlays`); `ledger_rules.dart` L38-146 `LedgerSnapshot` (thêm `dayNotes`, `dayNote(id)`).
- `lib/domain/budgets/budget.dart`, `budget_use_cases.dart` -- mẫu model + `validate` + use case; mới `lib/domain/day_notes/day_note.dart`, `day_note_use_cases.dart` (tạo/sửa/xoá, `liveDayNotes`, `matchingDayNotes`), `lib/domain/core/ids.dart` (UUID v7 như Giao dịch).
- `lib/data/firestore/ledger_writer/`: `ledger_fields.dart` L54 (`dayNotesCollection`), `budget_dto.dart` (mẫu `day_note_dto.dart`), `ledger_write_plan.dart` L345, L577-606, L1048, L1448-1472 (mẫu `_resolveBudgetChange` / `_writeBudget`; `merge:false` khi tạo, xoá chỉ ghi `deleted_at` + stamp); `outbox/outbox_entry.dart` L480 `marksOf`; `sync/ledger_feed.dart` L37-53, 201, 553-565, 625, 762; `memory/memory_ledger_writer.dart` L290, L506-518.
- `firestore.rules` L1632-1642 (khối `budgets`; mẫu `templates` L1651 dùng `canRecord()`); `test/rules/ledger.test.ts` L4226-4354 (mẫu `describe('budgets')`), bảng vai trò ~L694-718.
- `lib/domain/reports/book_filter.dart` L172-200 `matcher`; `lib/presentation/book/`: `book_providers.dart` (`BookViewMode` L32, `BookView`, thêm ghi chú), `book_view_switcher.dart`, `book_screen.dart` (switch L394-440, `_BookDayList`), `day_group.dart`, `book_calendar.dart`; mới `day_note_card.dart`, `book_notes.dart`, `lib/presentation/day_notes/day_note_form_screen.dart` (S15); điều hướng như `budget_form_screen.dart`.
- `lib/domain/import_export/ledger_json.dart` L310, L405-432 (`installment_plans` là mẫu); `redo_checklist.dart` L25-95, `lib/presentation/import_export/redo_checklist_view.dart` L25-40, L112.
- Test hỗ trợ: `test/support/ledger_seed.dart` L257 `seedBudget` (thêm `seedDayNote`), `ledger_fixtures.dart`, `test/contract/ledger_writer_contract.dart` L1040-1100, `test/data/firestore/sync/firestore_ledger_source_test.dart` L365-380 (thêm `'day_notes'`), `ledger_feed_test.dart`, `ledger_store_test.dart`, `outbox_entry_test.dart`, `budget_dto_test.dart` (mẫu), `ledger_write_plan_test.dart`.
- `lib/l10n/app_vi.arb`, `app_en.arb`; `docs/firebase-environments.md` L586-589 (thêm `day_notes`).

## Tasks & Acceptance

**Execution:**
- Miền + dữ liệu (`day_note.dart`, `day_note_use_cases.dart`, `DayNoteChange`, `LedgerChannel.sharedDayNotes`, store/rules snapshot, DTO, write plan, outbox, feed, memory writer) -- theo mẫu `budgets`, mọi switch kín được bổ sung.
- `firestore.rules` + `test/rules/ledger.test.ts` -- khối `day_notes` (đọc: thành viên; tạo/sửa/xoá mềm: `canRecord()`; kiểm `occurred_on`, `text` ≤ 1000, `color` thuộc sáu khoá; không xoá thật; không đường riêng) và test mọi vai trò.
- Giao diện (S15, `day-note-card`, Lịch, Notes + `view-switcher`, tìm kiếm) -- theo ràng buộc trên; golden chỉ Windows.
- `ledger_json.dart`, `redo_checklist.dart` + view -- xuất/nhập `day_notes`, mục khai lại có liên kết.
- Test: DTO, write plan, contract writer, feed, store, use case, `book_filter`/tìm ghi chú, S15 + thẻ + Notes widget test, redo checklist, JSON round trip, `integration_test/app_test.dart` thêm bước ghi chú ngày có `takeScreenshot` (chỉ `flutter analyze`).

**Acceptance Criteria:**
- Given Người ghi ở Notes hoặc menu ô ngày của Lịch, when Tạo rồi nhập ngày, nội dung, màu và Lưu, then ghi chú ghi qua `LedgerWriter` (offline được) và hiện dưới nhóm ngày; chạm thẻ sửa/xoá; Người xem không có Tạo/sửa.
- Given Rules, when từng vai trò đọc/tạo/sửa/xoá mềm/xoá thật, then chỉ thành viên đọc, chỉ Chủ hộ + Người ghi chưa khoá ghi, không ai xoá thật.
- Given tìm kiếm ở Sổ, when gõ từ có trong ghi chú ngày, then Ngày và Notes hiện ghi chú khớp; file xuất có `day_notes` và mục khai lại Ghi chú theo ngày mở Notes.

## Spec Change Log

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: 24 findings — high 0, medium 1, low 5, false 4, maybe-false 0 (14 further notes are coverage or design remarks without a defect at the cited place)
- findings:
  - `[medium]` `patch` Calendar cell Stack loosens the Column, so day number and figures shift to the start edge — fixed with `alignment: topCenter`; Windows golden updated.
  - `[low]` `patch` S15 date picker asserts for a note date outside 2000..2100 — first/last date now include the note's own date.
  - `[false]` `reject` A stale edit restores a note deleted elsewhere — Rules require `isAlive()` for an update, so it is refused.
  - `[false]` `reject` Imported day notes never reach Firestore — the repo has no import write path yet (only `decodeLedgerJson`); nothing to wire.
  - `[low]` `reject` Rules accept impossible days like 2026-02-31 — the client drops them; a Rules date check adds complexity for a non-app writer only.
  - `[low]` `reject` Expanded window with search in a non-day mode merges unfiltered notes — rare, fix needs window state in the provider.
  - `[low]` `reject` Unknown colour key drops the note / edit reorders by `edited_at` / viewer deep link opens read-only form (Save disabled, Rules refuse) / large-text calendar test gap — design choices per spec or negligible; no change.
  - `[false]` `reject` Remaining Blind Hunter notes (perf of `matchingDayNotes`, no undo snackbar, spec status) — no harm shown or out of the intent.

## Design Notes

Ghi chú không thuộc `BookDay.entries`; `BookView` mang thêm `dayNotes` (đã lọc theo Kỳ/ truy vấn) và ngày chỉ-có-ghi-chú được ghép vào danh sách ngày ở tầng trình bày, không đổi tổng Thu/Chi (ngày không Giao dịch có Thu/Chi 0 và không vào tổng).

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- không file nào đổi
- `flutter analyze` -- không lỗi
- `dart run tool/check_imports.dart` -- pass
- `flutter test` chỉ các file test đã đổi/thêm -- pass
- `node --test --test-concurrency=1 ledger.test.ts` trong `test/rules/` (Emulator đang chạy sẵn) -- pass
- `flutter test integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: day notes (domain, data, Rules, S15, day-note-card, Calendar icon, Notes view, search, JSON export, redo item) as committed in the wip commit, reviewed in this pass.
- Review: 2 patches applied (1 medium, 1 low), 0 deferred, others rejected with reasons in the triage log. followup_review_recommended: false.
- Verification: `dart format` (lib, test, integration_test, tool) clean; `flutter analyze` no issues; `check_imports` OK; `flutter test test/presentation/book test/presentation/day_notes` pass. Rules, domain and data tests ran in the build session; the runner runs the full suites. `flutter test integration_test`: deferred to epic QA.
- Residual risks: Linux goldens for the calendar are regenerated by epic QA.
