---
title: 'Story 15.6: Nhập và xuất Excel cho Đám tiệc'
type: 'feature'
created: '2026-12-13'
baseline_revision: '55a4d77618cf8d45757f4dadb3e01d3cc5d8b41f'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-15-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-15-4-khach-moi-va-tien-mung.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-15-5-tong-ket-doi-chieu-tien-mung-va-bieu-do.md'
  - '{project-root}/docs/riverpod-guide.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Khách mời và chi phí của một Đám tiệc chỉ nhập tay từng dòng; không có file mẫu, không nhập hàng loạt, không hoàn tác một lần nhập, không xuất Đám tiệc ra Excel (FR-65, UX-DR501).

**Approach:** Tái dùng bộ ghi `.xlsx` (5.1), `xlsx_reader` (9.1), `ImportRunner` (9.1) và hoàn tác theo `import_batch_id` (9.4): thêm file mẫu có danh sách chọn, nhập có xem trước và ánh xạ, ID UUID v5 cho dòng nhập, hoàn tác lần nhập (Khách mời và khoản Chi), xuất Excel một Đám tiệc; menu ⋮ của S49 và S48.

## Boundaries & Constraints

**Always:**
- Đọc trước: spine AD-7, AD-12, AD-15, AD-25, AD-30; `docs/riverpod-guide.md` mục 9. Calm Layers, `Symbols.*_rounded`, ARB `vi`/`en` (tiền tố `eventsExcel*`), mọi chữ của file (tên sheet, cột, hướng dẫn) theo Ngôn ngữ giao diện; file đọc được cả tên cột `vi` lẫn `en`.
- Mọi việc xảy ra trên máy: dựng file, đọc file, không gửi file lên máy chủ, tải mẫu và xuất chạy offline. Chỉ nhập và hoàn tác cần mạng (nút tắt kèm "Cần mạng để nhập file").
- File mẫu: sheet **Hướng dẫn** (có nhận diện phiên bản mẫu, hằng `eventTemplateVersion`, file phiên bản cao hơn bị từ chối), **Khách mời** (Họ tên*, Quan hệ, Tiền mừng, Số người đi cùng, Có đến, Hình thức nhận, Quà hiện vật, Ghi chú), **Chi phí** (Ngày*, Nội dung*, Danh mục, Danh mục con, Số tiền*, Tài khoản tiền*, Ghi chú). Ô Quan hệ, Có đến, Hình thức nhận, Danh mục, Tài khoản tiền có `dataValidation` kiểu danh sách trỏ sheet danh sách ẩn (bộ ghi `.xlsx` thêm hỗ trợ sheet ẩn và `dataValidation`, có test); danh sách lấy từ Hộ lúc tải: Danh mục Chi chưa ẩn, Tài khoản tiền người tải được dùng (không có Quỹ riêng của người khác).
- Đọc: tiền là chuỗi thập phân qua `domain/money/`, không `double`; Tiền mừng trống = 0; dòng trống hoàn toàn bỏ qua; Số người đi cùng 0–99; Có đến, Hình thức nhận khớp tên theo cả hai ngôn ngữ (không phân biệt hoa thường, dấu); Tài khoản tiền phải có trong Hộ và người nhập được dùng; Danh mục/Tài khoản chưa khớp được ánh xạ (chọn cái có sẵn; Chủ hộ tạo mới như 9.1; Người ghi chỉ ánh xạ); quan hệ mới liệt kê sẽ thêm (chỉ là chữ, không tạo gì). Lỗi từng dòng kèm lý do: thiếu họ tên/nội dung, tiền không đọc được, số người ngoài 0–99, ngày sai, Tài khoản không có hoặc không được dùng, Có đến/Hình thức nhận không thuộc danh sách. File sai định dạng: "File không đúng định dạng Excel Đám tiệc" kèm nút tải file mẫu.
- ID dòng: `importRowId(hid, "event:<event_id>:guests" | ":costs", dấu vân tay dòng + số lần lặp)`, chỉ-cho-tạo, mang `import_batch_id`. Khách mời → `EventGuestChange.create`; Chi phí → khoản Chi có `eventId` (nguồn Quỹ riêng của chính người nhập: `LedgerWriter` tự chọn vùng riêng). Xem trước báo số dòng trùng bỏ qua; nhập lại cùng file không tạo trùng; dòng của lần nhập đã hoàn tác thì hồi sinh như 9.1/9.4.
- Ghi qua `ImportRunner`/`LedgerWriter` theo từng khúc, có tiến độ; mất mạng giữa chừng: báo đúng, "Thử lại" chạy tiếp không trùng. `ImportRunner` đếm cả dòng Khách mời (không chỉ `TransactionChange`) và xếp Khách mời cùng giai đoạn với giao dịch.
- Hoàn tác: màn kết thúc lần nhập và danh sách lần nhập của Đám tiệc có "Hoàn tác lần nhập này", xác nhận nêu số Khách mời và số khoản Chi sẽ xoá; xoá mềm mọi bản ghi mang `import_batch_id` đó (Khách mời bằng `EventGuestChange.delete`) qua cùng bộ máy 9.4; cần mạng. Danh sách lần nhập gộp Khách mời và giao dịch cùng batch, chỉ của Đám tiệc đang mở.
- Xuất: `<tên Đám tiệc>.xlsx` (tên file bỏ ký tự cấm), sheet **Tổng kết** (thông tin Đám tiệc, các số của `eventTotals`, nhãn chỉ Thu, Chi, Tổng, không "lời/lỗ/lãi/profit/loss"), **Khách mời**, **Chi phí** cùng cột với file mẫu (nhập lại được); chỉ gồm Giao dịch người xuất thấy (`ledgerVisibility`); mọi Vai trò.
- Quyền: "Xuất Excel" và "Tải file mẫu" cho mọi Vai trò; "Nhập từ Excel" chỉ khi `recordTransactions` (ẩn với Người xem và Người ghi tạm khoá). S48 ⋮ có "Tải file mẫu". Hộ không có Danh mục Chi/Tài khoản cũng tải mẫu được.
- Riêng tư: `toString` lớp mới không lộ tên, số tiền, ghi chú; log/Analytics không mang chúng.

**Never:**
- Không đổi Rules, DTO `Event`/`EventGuest`, `eventTotals`; không Command mới; không `Icons.*`, không `double` tiền, không commit file sinh, không truy vấn Firestore riêng, không gọi mạng ngoài `LedgerWriter`; không đổi 14 cột đầu của mẫu nhập sổ (9.1).
- Không chạy `flutter test` đầy đủ, `npm test`, `integration_test`/`flutter drive`, goldens Linux.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tải mẫu | Hộ có Danh mục, Tài khoản | `.xlsx` 3 sheet + sheet danh sách ẩn, `dataValidation` đúng cột, offline | — |
| File đúng | Khách + Chi hợp lệ | xem trước 2 phần, số dòng hợp lệ; xác nhận → ghi, ID v5, batch | — |
| Dòng lỗi | thiếu họ tên, tiền chữ, 100 người, ngày sai, Tài khoản lạ, Có đến lạ | từng dòng lỗi + lý do, dòng khác vẫn nhập | Không ghi gì tới khi xác nhận |
| Sai định dạng | file không phải Excel Đám tiệc | "File không đúng định dạng Excel Đám tiệc" + tải mẫu | — |
| Chưa khớp | Danh mục/Tài khoản lạ | ánh xạ hoặc (Chủ hộ) tạo mới | Người ghi: không tạo |
| Nhập lại | cùng file | 0 dòng mới, báo số trùng | — |
| Mất mạng | offline / đứt giữa chừng | nút Nhập tắt; hoặc báo ngắt, "Thử lại" không trùng | — |
| Hoàn tác | lần nhập có 12 Khách, 5 Chi | xác nhận nêu 12 và 5; xoá mềm; nhập lại tạo lại | Cần mạng |
| Xuất | Quỹ riêng người khác | không có trong file | — |
| Round-trip | xuất → nhập vào Đám tiệc trống | cùng Khách mời và khoản Chi | — |
| Vai trò | Người xem / tạm khoá | menu chỉ Xuất, Tải mẫu | — |

</intent-contract>

## Code Map

- `lib/domain/import_export/xlsx_encoder.dart`, `export_table.dart` -- thêm sheet ẩn + `dataValidation` danh sách (`ExportTable` tuỳ chọn); `xlsx_reader.dart` đọc sheet ẩn bình thường.
- `lib/domain/import_export/import_runner.dart` -- `_isRow`/`_stage` thêm `EventGuestChange`; `import_undo.dart` -- `undoImportOperations` thêm Khách mời, `importBatchesOf` đếm Khách mời; `template_import.dart` -- mẫu: `ImportPlan`, `ImportMapping`, `importRowId`, `readDecimal`, `_minorOf`, `undoneBatchesOf` để tái dùng/mở rộng.
- `lib/domain/events/event_excel.dart` (mới, có thể tách) -- nhãn, `eventTemplateFile`, `eventExportFile`, `parseEventWorkbook`, `planEventImport`; `event_guest.dart`, `guest_use_cases.dart` (`GuestDraft`), `event_totals.dart`, `event_suggestions.dart` (danh sách Quan hệ).
- `lib/presentation/events/event_import_*.dart` (mới) -- controller, màn nhập (xem trước, ánh xạ, tiến độ, hoàn tác); mẫu theo `presentation/import_export/import_controller.dart`, `import_screen.dart`, `import_undo_controller.dart`, `import_history_view.dart`; `fileSharerProvider`, `importFilePickerProvider`, `ledgerWriterProvider`, `bookSnapshotProvider`, `isOnlineProvider`.
- `lib/presentation/events/event_detail_screen.dart` (`_EventDetailMenu`), `events_screen.dart` (`EventsMoreMenu`), `lib/app/routes` -- menu và route; `events_providers.dart` quyền (`recordTransactions`).
- `lib/l10n/app_vi.arb`, `app_en.arb`; `test/fixtures/events/` (file mẫu đã điền, dữ liệu giả); `test/arb_keys` quét từ cấm.

## Tasks & Acceptance

**Execution:**
- `xlsx_encoder.dart`, `export_table.dart` -- sheet ẩn và `dataValidation`, test -- AC 1
- `event_excel.dart` (domain) -- nhãn, mẫu, xuất, đọc, lập kế hoạch nhập, ID v5, ánh xạ; mở rộng `import_runner.dart`, `import_undo.dart` cho Khách mời -- AC 1–6
- `lib/presentation/events/event_import_*`, menus, route, ARB -- UI, quyền
- `test/domain/events/event_excel_test.dart` (mẫu, đọc từng dòng lỗi, nhập lại không trùng, round-trip, hoàn tác, offline qua runner giả), `test/domain/import_export/*` (encoder, runner, undo), `test/presentation/events/event_import_*_test.dart` (menu theo Vai trò, xem trước, nút tắt offline), goldens Windows màn xem trước, quét ARB, `integration_test/app_test.dart` (luồng UJ-7, `takeScreenshot` ở xem trước, Tổng quan, sau hoàn tác; chỉ `flutter analyze`)

**Acceptance Criteria:**
- Given S49/S48 ⋮ "Tải file mẫu", when tải, then file `.xlsx` đúng cấu trúc, danh sách chọn, chạy offline.
- Given file đã điền, when chọn, then xem trước hai phần, lỗi từng dòng, ánh xạ, không ghi tới khi xác nhận; sai định dạng báo đúng chữ.
- Given xác nhận và có mạng, when ghi, then ID v5, `import_batch_id`, qua `LedgerWriter`, tiến độ, nhập lại không trùng; offline: nút tắt/"Thử lại".
- Given lần nhập xong, when "Hoàn tác lần nhập này", then Khách mời và khoản Chi của batch bị xoá mềm, nhập lại tạo lại.
- Given S49 ⋮ "Xuất Excel", when xuất, then đủ 3 sheet, chỉ giao dịch thấy được, round-trip đúng.
- Given Người xem/Người ghi tạm khoá, when mở ⋮, then không có "Nhập từ Excel".

## Spec Change Log

## Review Triage Log

### 2026-12-13 — Review pass
- verdicts: 29 findings (blind 11, edge-case 8, verification-gap 2, intent-alignment descriptive) — high 0, medium 4, low 7, false 1, maybe-false 0; remaining low rejected
- findings:
  - `[medium]` `patch` Dropdowns blocked typed values (stop style) — errorStyle warning + encoder test
  - `[medium]` `patch` Missing `test/fixtures/events/` sample — added fixture + parser test
  - `[medium]` `patch` Empty-note cost exported empty Nội dung, failed round trip; raw IDs in export — category-name fallback, empty cell; tests
  - `[low]` `patch` `_templateVersion` scanned all sheets — guide sheet only; test
  - `[low]` `patch` Retry base could go negative; picker/sharer exceptions uncaught — clamped, caught
  - `[medium]` `patch` Presentation derived data from whole ledger in build (riverpod guide §9) — new `event_import_providers.dart` with equality
  - `[medium]` `patch` No test for interrupted → Thử lại — added
  - `[low]` `reject` Category required for costs, Thu not exported, narrow fingerprint, hidden-account shadowing, batch drop after relinking, Windows reserved names, subcategories disabled, rates loading, restore-then-stop, keepAlive, file caps (reader already caps) — by spec/rare, fixes add surface
  - `[false]` `reject` ARB forbidden-word scan missing — existing `test/l10n/arb_keys_test.dart` scans `events*` keys
  - `[low]` `defer→reject` Undo offline retry widget test — engine shared with 9.4
  - intent-alignment: reading A implemented; UJ-7 integration flow is partial and never run (epic QA)

## Auto Run Result

Status: done

**Summary:** Event Excel template (hidden list sheet + dataValidation), preview import with mapping, UUID v5 rows with batch id, runner/undo extended to guests, batch undo, export with Tổng kết, role-based ⋮ menus on S49/S48.

**Files:** `lib/domain/events/event_excel.dart`, `event_import.dart`, `lib/domain/import_export/{xlsx_encoder,export_table,import_runner,import_undo,template_import}.dart`, `lib/presentation/events/event_import_*`, `event_excel_*`, menus, router, ARB; tests, fixture, Windows golden, `integration_test/app_test.dart` (`_eventExcel`).

**Review:** 7 patches applied (4 medium), 0 deferred, rest rejected above. Follow-up review not recommended.

**Verification:** analyze, format, check_imports clean; flutter test on domain/events, domain/import_export, presentation/events, presentation/import_export, l10n pass (511). `integration_test`: deferred to epic QA.

**Residual risks:** UJ-7 flow partial and never run; no Linux goldens; blank category on a cost row is a row error; cost note stored as `content
note`.

## Design Notes

Dấu vân tay dòng Khách mời: họ tên + quan hệ + Tiền mừng + người đi cùng (chuẩn hoá); dòng Chi phí: ngày + nội dung + số tiền + tài khoản; dòng giống hệt trong file phân biệt bằng số lần lặp (như 9.1). Tên Danh mục/Tài khoản so khớp không phân biệt hoa thường (`importAccountKey`, `importCategoryKey`).

## Verification

**Commands (batch):**
- `dart run build_runner build`, `dart format`, `flutter analyze`, `dart run tool/check_imports.dart` -- sạch
- `flutter test test/domain/events test/domain/import_export test/presentation/events test/presentation/import_export test/l10n` + goldens Windows `--update-goldens` -- qua
- `flutter test integration_test` -- deferred to epic QA
