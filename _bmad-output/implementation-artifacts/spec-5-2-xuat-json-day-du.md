---
title: 'Story 5.2: Xuất JSON đầy đủ'
type: 'feature'
created: '2026-12-04'
baseline_revision: '7763f59f805ede71d7ff9256028e2eca1bd61908'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-5-context.md'
warnings: ['oversized']
deferred:
  - summary: >-
      File JSON có thể được chia sẻ như thành công nhưng không đọc lại được nếu snapshot chứa một Giao dịch mà validateTransaction từ chối.
    evidence: |-
      maybe-false (nếu đúng: medium). Feed (ledger_feed.dart, TransactionDto.fromMap/toTransaction) không chạy validateTransaction, còn decodeLedgerJson thì chạy nó trên mọi Giao dịch và before/after của lịch sử; ExportController._runJson không đọc lại file trước khi chia sẻ. Mọi lần ghi từ app đi qua ledger_write_plan.dart (có validateTransaction), nên chưa thấy đường nào đưa dữ liệu sai vào. Xác minh: tìm một nguồn ghi không qua write plan (Command ở máy chủ, dữ liệu cũ, nhập Epic 9) có thể tạo Giao dịch sai luật (ví dụ toAmount cùng tiền tệ, ghi chú quá dài); nếu có, cho _runJson đọc lại file và báo "Không tạo được file" khi lỗi, hoặc nới bộ đọc.
    location: >-
      lib/presentation/import_export/export_controller.dart (_runJson), lib/domain/import_export/ledger_json.dart (_Reader._transaction)
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Thành viên chỉ xuất được Excel/CSV (Story 5.1), tên cột theo ngôn ngữ và thiếu nhiều trường kỹ thuật, nên không có file nào đủ để sau này khôi phục Hộ từ file (FR-31, FR-49, AD-15, UX-DR352).

**Approach:** Thêm định dạng JSON vào S19, chỉ khi S19 mở từ Cài đặt › Dữ liệu, luôn xuất toàn bộ. File tạo trên máy bằng một hàm Dart thuần từ `LedgerSnapshot` duy nhất (cùng nguồn với 5.1, chạy offline), với tên trường kỹ thuật cố định và `schema_version`. Kèm một bộ đọc thuần Dart đọc lại file thành `LedgerSnapshot`. Test đọc lại chứng minh đủ entity và đúng số dư; bộ đọc này là nền cho khôi phục ở P2.

## Boundaries & Constraints

**Always:**
- Nguồn: `bookSnapshotProvider` (gồm cả overlay chưa đồng bộ), `currentHouseholdProvider`, `memberNamesProvider`; không query Firestore riêng. Xuất mọi entity trong snapshot, **kể cả bản đã xoá** (có `deleted_at`, vì Thùng rác vẫn xem và khôi phục được). Không lọc theo khoảng: JSON luôn là "Toàn bộ dữ liệu".
- Tài liệu JSON (UTF-8 không BOM, `JsonEncoder.withIndent('  ')`); khoá snake_case cố định, không bao giờ theo ngôn ngữ; mọi khoá luôn có mặt (giá trị `null` khi không áp dụng); mảng sắp theo `id` tăng dần:
  - Gốc theo đúng thứ tự: `format` = `"ourmoney-export"`, `schema_version` = `1` (hằng `ledgerJsonSchemaVersion`), `exported_at`, `household`, `members`, `account_groups`, `accounts`, `categories`, `transactions`, `templates`, `history`.
  - `household`: `id`, `name`, `main_currency`, `period_start_day`, `week_start_day`, `subcategories_enabled` (từ `CurrentHousehold`). `members`: `[{uid, display_name}]` sắp theo `uid`, từ `memberNamesProvider` (chưa có thì `[]`).
  - `account_groups`: `id`, `name`, `sort_order`, `default_for_type`, `deleted_at`.
  - `accounts`: `id`, `name`, `type`, `zone` (`"shared"`/`"private"`, theo `AccountVisibility`; không bao giờ ghi `membershipId`), `group_id`, `linked_account_id`, `initial_balance` (số nguyên đơn vị nhỏ), `currency`, `include_in_total`, `hidden`, `sort_order`, `deleted_at`.
  - `categories`: `id`, `name`, `kind`, `parent_id`, `sort_order`, `hidden`, `deleted_at`.
  - `transactions`: `id`, `kind`, `amount`, `currency`, `occurred_on` (`YYYY-MM-DD`), `occurred_at`, `account_id` (Thu/Chi: Tài khoản tiền; Chuyển khoản: bên nguồn), `to_account_id`, `category_id`, `fee_of`, `to_amount`, `to_currency`, `fx_to_main`, `to_fx_to_main` (chuỗi thập phân nguyên văn), `note`, `tags`, `origin`, `created_by`, `created_at`, `updated_by`, `edited_at`, `deleted_at`.
  - `templates`: `id`, `name`, `kind`, `amount`, `currency`, `account_id`, `to_account_id`, `category_id`, `note`, `tags`, `sort_order`, `deleted_at`.
  - `history`: `id`, `transaction_id`, `op`, `before` (object Giao dịch như trên hoặc `null`), `after`, `edited_by`, `edited_at`, `rejected_version`.
  - Enum ghi bằng `wireName` sẵn có (`AccountType`, `CategoryKind`, `TransactionKind`, `TransactionOrigin`, `WriteOp`). Tiền: số nguyên đơn vị nhỏ + mã ISO 4217, không bao giờ `double`. Thời điểm: `toUtc().toIso8601String()`.
- Riêng tư (D-3, FR-13): một bên `PrivateFundOf(x)` ghi là `"pf:<n>"`. `<n>` là số thứ tự `1, 2, …` gán cho mỗi `membershipId` khác nhau theo lần gặp đầu tiên, duyệt `transactions` rồi `history` theo thứ tự trong file. File không bao giờ chứa `membershipId` thật hay tên chủ Quỹ riêng. Quỹ riêng của chính người xuất có trong snapshot thì xuất bình thường, `zone: "private"`.
- Bộ đọc `decodeLedgerJson(String text, {required String membershipId})` trả `Result<LedgerJson, Failure>` và không bao giờ ném. `LedgerJson` gồm `schemaVersion`, `exportedAt`, `household`, `members` (uid → tên) và `snapshot`.
  - Account `zone: "private"` → `AccountVisibility.private(membershipId)`; `"pf:<n>"` → `PrivateFundOf('<n>')`; thời điểm đọc ra là UTC.
  - Trả `InvalidDataFailure` khi: không phải JSON, `format` sai, `schema_version` thiếu hoặc khác 1, thiếu trường bắt buộc, sai kiểu, enum/ngày lạ, hoặc Giao dịch không qua `validateTransaction`.
- S19: `showExportSheet(..., withJson: true)` chỉ ở Cài đặt; Báo cáo và Sổ giữ nguyên. Nhóm "Định dạng" thêm hàng "JSON" (key `export-format-json`) sau CSV. Khi chọn JSON:
  - nhóm "Khoảng" ẩn;
  - nút chính là "Xuất JSON · Toàn bộ dữ liệu" / "Export JSON · All data" (khoá `exportRunJson` với `{range}`);
  - đổi lại Excel/CSV thì lựa chọn khoảng cũ còn nguyên.
- Trạng thái đang tạo / lỗi / Thử lại / thành công đóng sheet như 5.1. Ledger đang tải lần đầu hoặc chưa có Hộ thì báo lỗi ngay.
- File: một `ourmoney-all-<hôm nay YYYY-MM-DD>.json`, MIME `application/json` (hằng `jsonMimeType`), qua `fileSharerProvider`.
- Hàng Cài đặt `settings-export` đổi chữ thành "Xuất Excel, CSV, JSON" / "Export Excel, CSV, JSON". Mọi chuỗi qua ARB `vi` + `en` (`@key` có mô tả, placeholder đầy đủ). `domain/` thuần Dart (`dart:convert`). `toString` của kiểu mới không chứa tên, ghi chú hay số tiền.

**Never:**
- Không ghi số dư, tổng hay giá trị suy ra nào vào file; không xuất `writeId`/stamp kỹ thuật khác ngoài các trường trên.
- Không xuất lời mời, gợi ý ghi chú, cài đặt người dùng, nhóm đang thu gọn; không xuất vai trò hay `membershipId` của Thành viên.
- Không cho JSON ở S19 mở từ Báo cáo/Sổ; không lọc JSON theo khoảng.
- Không làm luồng khôi phục/nhập JSON trong app (P2, FR-49). Không dùng `json_serializable`/`toJson` trên freezed; không import DTO của `lib/data/` vào `domain/`.
- Không sửa `.github/`; không chạy test trên `dev`/`prod`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đọc lại đầy đủ | snapshot có: nhóm, Tài khoản tiền chung + riêng của mình + thẻ ghi nợ liên kết, Danh mục cha/con, Thu, Chi âm, Chuyển khoản có phí, USD có `fxToMain`/`toAmount`, điều chỉnh, Mẫu, lịch sử sửa | `decodeLedgerJson(encode(...))` cho cùng số entity mỗi loại, entity bằng nhau, `accountBalances` bằng nhau | — |
| Quỹ riêng người khác | Chuyển khoản `to: PrivateFundOf('m2')`, `from: PrivateFundOf('m3')`, lịch sử có `PrivateFundOf('m2')` | ghi `"pf:1"`, `"pf:2"`, lịch sử dùng lại `"pf:1"`; chuỗi JSON không chứa `m2`/`m3` | — |
| Đã xoá | Giao dịch, Tài khoản tiền, Danh mục, Mẫu xoá mềm | có trong file với `deleted_at`; số dư đọc lại vẫn bằng | — |
| Ngôn ngữ | xuất khi app `vi` và `en` | hai file giống hệt từng byte (cùng `exported_at`) | — |
| Ký tự đặc biệt | ghi chú `"a\nb"`, `<&>`, emoji | đọc lại nguyên văn | — |
| File hỏng | không phải JSON, `format` khác, `schema_version: 2`, thiếu `transactions`, `amount: 1.5` | `Err(InvalidDataFailure)` | không ném |
| Lỗi chia sẻ | port trả thất bại hoặc ném | "Không tạo được file" + "Thử lại" | Thử lại chạy lại JSON |
| Offline | không mạng | xuất bình thường | — |

</intent-contract>

## Code Map

- `lib/domain/import_export/export_table.dart` -- `ExportFile` (dùng lại), `exportFormatVersion` (của xlsx, không dùng cho JSON).
- `lib/domain/import_export/export_files.dart` -- `ExportFormat` (L10, thêm `json`), `exportFileName` (L24, dùng `range: null`), `buildExportFiles` (L37, `switch` phải phủ `json`: ném `ArgumentError`, JSON đi đường riêng), `xlsxMimeType`/`csvMimeType` ở các encoder.
- `lib/domain/ledger/ledger_rules.dart` -- `LedgerSnapshot` (L17: `accounts`, `accountGroups`, `categories`, `transactions`, `templates`, `history`, gồm bản đã xoá; constructor named Iterable). Chỉ đọc.
- `lib/domain/accounts/account.dart` -- freezed `Account` (L53), `AccountType.wireName/fromWire` (L24–32: `cash`, `bank`, `debit_card`, `e_wallet`, `fund`), `AccountVisibility.shared()/.private(membershipId)` (L40–46). `account_group.dart` -- `AccountGroup` (`defaultForType`).
- `lib/domain/categories/category.dart` -- `Category` (L32), `CategoryKind.wireName` (L14).
- `lib/domain/transactions/transaction.dart` -- freezed sealed `Transaction` `.income` (L92) / `.expense` (L114, `feeOf`) / `.transfer` (L137, `from`, `to`, `toAmount`, `toFxToMain`); trường chung `amount`, `occurredOn`, `occurredAt`, `createdBy`, `createdAt`, `updatedBy`, `editedAt`, `note`, `tags`, `origin`, `fxToMain`, `deletedAt`; `TransactionOrigin.wireName/fromWire` (L39–65); `TransactionKind`; `validateTransaction` (L203). `account_ref.dart` -- `Owned`/`PrivateFundOf`.
- `lib/domain/transactions/edit_history.dart` -- `HistoryEntry` (L14, lớp thường: `id`, `transactionId`, `op`, `before?`, `after`, `editedBy`, `editedAt`, `rejectedVersion`); `WriteOp.wireName/fromWire` ở `lib/domain/ledger/ledger_writer.dart` L11.
- `lib/domain/templates/template.dart` -- `TransactionTemplate` (L23).
- `lib/domain/money/money.dart` -- `Money(minor, currency)`; `lib/domain/money/fx.dart` (L12–18, dạng chuỗi tỷ giá); `lib/domain/period/calendar_day.dart` -- `CalendarDay.tryParse` (L32), `.iso` (L57).
- `lib/domain/reports/balances.dart` -- `accountBalances(snapshot)` (L12) để test số dư.
- `lib/domain/core/result.dart` (`Ok`/`Err`), `failure.dart` -- `InvalidDataFailure` (L71).
- `lib/domain/household/household.dart` -- `CurrentHousehold` (L137: `id`, `name`, `mainCurrency`, `periodStartDay`, `weekStartDay`, `subcategoriesEnabled`); `lib/app/providers.dart` -- `currentHouseholdProvider` (L272), `appClockProvider`, `appTodayProvider`, `fileSharerProvider`.
- `lib/data/firestore/ledger_writer/{transaction_dto,account_dto,history_dto,template_dto}.dart` -- tham khảo tên trường snake_case và quy ước `pf:` (không import).
- `lib/presentation/import_export/export_controller.dart` -- `ExportRequest`, `ExportController.run` (L78: chặn ledger đang tải, đọc snapshot, sau một frame mã hoá rồi chia sẻ): thêm nhánh JSON.
- `lib/presentation/import_export/export_sheet.dart` -- `showExportSheet` (L33), `_ExportSheetState` (`_format`, `_range`, các nhóm, nút chính `switch (_format)`).
- `lib/presentation/settings/settings_screen.dart` -- `_DataSection` (L180–238), hàng `settings-export` gọi `showExportSheet`.
- `lib/l10n/app_vi.arb` (L4278–4482, các khoá `export*`, `settingsExportRow`), `lib/l10n/app_en.arb`; `test/l10n/arb_keys_test.dart`.
- Test: `test/support/ledger_fixtures.dart` (`account`, `accountGroup`, `category`, `income`, `expense`, `fee`, `transfer` (không có `tags`/`fxToMain`: dựng `Transaction.transfer` trực tiếp khi cần), `template`, `vnd`, `usd`, `owned`, `fixedMoment` UTC; chưa có fixture `HistoryEntry`); `test/support/fake_file_sharer.dart`; `test/presentation/import_export/export_sheet_test.dart`; `test/domain/import_export/export_files_test.dart`; `test/presentation/settings/settings_screen_test.dart` (L582), `settings_golden_test.dart`; `integration_test/app_test.dart` -- `_export` (L5572), bước Cài đặt › `settings-export` (L5681).

## Tasks & Acceptance

**Execution:**
- `lib/domain/import_export/ledger_json.dart` -- `ledgerJsonSchemaVersion`, `jsonMimeType`, `encodeLedgerJson(snapshot, {household, memberNames, exportedAt}) → String` theo đúng lược đồ ở Boundaries (gồm bí danh `pf:<n>`); `LedgerJson`, `LedgerJsonHousehold`; `decodeLedgerJson(text, {membershipId}) → Result<LedgerJson, Failure>`. -- Định dạng có phiên bản và bộ đọc cho P2.
- `lib/domain/import_export/export_files.dart` -- thêm `ExportFormat.json`; `ledgerJsonFile(String json, {today}) → ExportFile` (`ourmoney-all-<today>.json`, UTF-8); `buildExportFiles` ném `ArgumentError` với `json`.
- `lib/presentation/import_export/export_controller.dart` -- `run` với `ExportFormat.json`: đọc `currentHouseholdProvider` (không có → thất bại), `memberNamesProvider`, `appClockProvider`, mã hoá sau một frame rồi chia sẻ một file; giữ mọi quy tắc trạng thái cũ.
- `lib/presentation/import_export/export_sheet.dart` -- `withJson` (mặc định `false`) cho `showExportSheet`/`ExportSheet`; hàng JSON; ẩn "Khoảng" và nút `exportRunJson(exportRangeAll)` khi chọn JSON; yêu cầu gửi `range: null`.
- `lib/presentation/settings/settings_screen.dart` -- `settings-export` mở S19 với `withJson: true`; cập nhật doc comment.
- `lib/l10n/app_vi.arb`, `lib/l10n/app_en.arb` -- `exportFormatJson` ("JSON"), `exportRunJson` ("Xuất JSON · {range}" / "Export JSON · {range}"), đổi `settingsExportRow`.
- `test/domain/import_export/ledger_json_test.dart` -- mọi hàng domain của I/O Matrix; thứ tự và đủ bộ khoá gốc/từng loại entity; `schema_version` 1; tiền là số nguyên; bí danh `pf:`.
- `test/domain/import_export/export_files_test.dart` -- tên file, MIME JSON; `buildExportFiles` với `json` ném.
- `test/presentation/import_export/export_sheet_test.dart` -- không có JSON khi `withJson` false; có khi true; chọn JSON ẩn Khoảng, nhãn nút vi/en, đổi lại giữ khoảng; chạy → 1 file `.json` mà `decodeLedgerJson` đọc lại được đủ entity của snapshot test; lỗi + Thử lại; Người xem dùng được.
- `test/presentation/settings/settings_screen_test.dart` -- hàng mới mở S19 có lựa chọn JSON; cập nhật golden Windows `settings_golden_test.dart` (`--update-goldens`).
- `integration_test/app_test.dart` -- trong `_export`, ở bước Cài đặt: chọn JSON, nút chính → một `.json`; `decodeLedgerJson` đọc lại được, số entity mỗi loại và `accountBalances` bằng snapshot của `ledgerStoreProvider`; `takeScreenshot` lúc chọn JSON.

**Acceptance Criteria:**
- Given đang ở Cài đặt › Dữ liệu, when chạm "Xuất Excel, CSV, JSON", chọn JSON rồi chạm "Xuất JSON · Toàn bộ dữ liệu", then một file `ourmoney-all-<hôm nay>.json` được đưa tới bảng chia sẻ (Android) hoặc tải về (web), và S19 đóng.
- Given S19 mở từ Báo cáo hoặc menu ⋮ của Sổ, when xem nhóm "Định dạng", then chỉ có Excel và CSV.
- Given file JSON vừa xuất, when `decodeLedgerJson` đọc lại, then đủ mọi entity với ID gốc và `accountBalances` bằng của snapshot gốc.
- Given Người xem, when xuất JSON từ Cài đặt, then xuất được như mọi vai trò.
- Given toàn bộ thay đổi, when chạy kiểm tra như CI, then format, analyze, check_imports và `flutter test` đều qua.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 37 findings — high 0, medium 3, low 23, false 9, maybe-false 2
- findings:
  - `[low]` `[reject]` (Blind) `PrivateFundOf` của chính người xuất (bên `pf:me` chưa giải được qua `transfer_sides`) bị ghi thành `pf:<n>` như Quỹ riêng người khác — chỉ xảy ra tạm thời trước khi `transfer_sides` tải, và Quỹ riêng (Epic 6) chưa có trong app; số dư đọc lại vẫn bằng số dư app đang hiện (cả hai đều không cộng bên `PrivateFundOf`); sửa cần thêm tham số và cách ghi mới.
  - `[false]` `[reject]` (Blind) File không ghi người xuất nên Quỹ riêng thành của người đọc — FR-49 quy định đúng như vậy: "Quỹ riêng của chính người xuất trở thành Quỹ riêng của người khôi phục".
  - `[maybe-false]` `[defer]` (Blind) Một entity sai luật làm cả file không đọc lại được, và lúc xuất không kiểm — feed không chạy `validateTransaction` nhưng mọi lần ghi của app đi qua `ledger_write_plan.dart` có kiểm; chưa thấy đường đưa dữ liệu sai vào. Ghi vào `deferred` (medium, chưa xác minh).
  - `[low]` `[reject]` (Blind) Không kiểm chéo entity: trùng ID, tham chiếu treo, vòng Danh mục — bộ ghi không bao giờ sinh ID trùng (snapshot là map theo ID); tham chiếu treo là dữ liệu hợp lệ trong app (Story 5.1 xuất ID thô cho chúng); kiểm khi khôi phục là việc của P2.
  - `[low]` `[reject]` (Blind) Mẫu, Tài khoản tiền, Hộ không được kiểm luật như Giao dịch — chỉ chạm file bị sửa tay; khôi phục P2 ghi qua use case vốn đã kiểm; thêm kiểm có thể làm file thật không đọc được (như dòng defer).
  - `[low]` `[reject]` (Blind) Thời điểm không có `Z` bị đọc theo giờ máy — bộ ghi luôn ghi `Z`; chỉ chạm file sửa tay.
  - `[low]` `[reject]` (Blind) Nhận mọi hậu tố `pf:` (`pf:abc`, `pf:0`) — chỉ chạm file sửa tay; vô hại cho số dư.
  - `[low]` `[reject]` (Blind) Lỗi bị nuốt, `InvalidDataFailure` không chỉ trường nào, không log — spec quy định "không bao giờ ném" và `InvalidDataFailure`; log không được mang nội dung file; Story 5.1 cùng mẫu.
  - `[low]` `[reject]` (Blind) `ExportFormat.json` làm `buildExportFiles` phải ném, `ExportRequest(json, range)` bỏ qua khoảng — lựa chọn của spec; nơi gọi duy nhất (controller) rẽ nhánh trước; sửa cần đổi kiểu công khai.
  - `[low]` `[reject]` (Blind) `_runJson` lặp phần trạng thái của `run` — chỉ là tái cấu trúc; hai nhánh đều có test trạng thái riêng.
  - `[low]` `[reject]` (Blind) Mã hoá trên UI isolate — giống phát hiện đã bác ở 5.1; dữ liệu một hộ mã hoá trong vài trăm ms; web không có isolate thật.
  - `[low]` `[reject]` (Blind) Web coi `100.0` là int, số > 2^53 mất chính xác — số tiền bị chặn ở `maxMinorAmount`; `100.0` đọc thành 100 là vô hại.
  - `[medium]` `[patch]` (Blind) Nhánh "chưa có Hộ → thất bại ngay" của `_runJson` không có test — Đã thêm test `with no household shown: fails at once and shares nothing` (ProviderContainer, ledger đã tải, `currentHouseholdProvider` null).
  - `[low]` `[reject]` (Blind) Thiếu vài ca file hỏng (`to_amount` không `to_currency`, `fee_of` ở Thu, …) — 26 ca đang có phủ mọi hàm đọc; thêm ca không đổi hành vi.
  - `[low]` `[reject]` (Blind) Bước E2E chỉ so số lượng nhóm/Tài khoản tiền/Danh mục — test domain so bằng nhau từng entity; widget test so ID; E2E là lớp thêm.
  - `[false]` `[reject]` (Blind) Test Cài đặt chỉ so chuỗi ARB với chính nó — test cùng nhóm tìm `find.text(vi.settingsExportRow)` trên màn hình (settings_screen_test.dart ~L600).
  - `[maybe-false]` `[defer]` (Edge) Snapshot có entity mà `validateTransaction` từ chối → file không đọc lại được — cùng gốc với dòng Blind tương ứng; cùng mục `deferred`.
  - `[low]` `[reject]` (Edge) Bấm xuất trước khi `memberNamesProvider` tải → `members` rỗng — `build()` đã nghe provider này, cache Firestore trả gần như ngay; giống phát hiện "Người ghi" đã bác ở 5.1; sửa cần thêm nhánh lỗi.
  - `[low]` `[reject]` (Edge) File lặp ID thì entity bị bỏ âm thầm — trùng dòng Blind về kiểm chéo.
  - `[low]` `[reject]` (Edge) Mẫu không qua `validateTemplate` — trùng dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) `initial_balance`/số tiền Mẫu vượt `maxMinorAmount` — chỉ file sửa tay; khôi phục P2 ghi qua use case có kiểm.
  - `[low]` `[reject]` (Edge) `period_start_day`/`week_start_day` ngoài khoảng — chỉ file sửa tay.
  - `[low]` `[reject]` (Edge) `transaction_id` của lịch sử khác `after.id` — chỉ file sửa tay; bộ ghi luôn ghi khớp.
  - `[low]` `[reject]` (Edge) Tham chiếu treo được nhận — trùng dòng Blind về kiểm chéo.
  - `[low]` `[reject]` (Edge) Bí danh `pf:` tuỳ ý — trùng dòng Blind tương ứng.
  - `[false]` `[reject]` (Edge) Người đọc khác người xuất nhận Quỹ riêng — trùng dòng Blind; FR-49 quy định vậy.
  - `[low]` `[reject]` (Edge) Thời điểm không `Z` — trùng dòng Blind tương ứng.
  - `[low]` `[reject]` (Edge) Số trên web — trùng dòng Blind tương ứng.
  - `[medium]` `[patch]` (Verification) Khối `household` thật của file (`LedgerJsonHousehold.of` + `_runJson`) không được test nào kiểm — Đã sửa test "a viewer exports JSON…": Hộ thử có `periodStartDay` 5, `weekStartDay` Chủ nhật, `USD`, tắt Danh mục con; kiểm `read.household` bằng `LedgerJsonHousehold.of(household)` và từng trường.
  - `[medium]` `[patch]` (Verification) Trạng thái đang tạo và "chia sẻ trả false" của nhánh JSON không có test — Đã thêm 2 test JSON: sharer có `gate` (thấy "Đang tạo file…", thanh tiến độ, lựa chọn bị khoá, đóng sheet sau khi xong) và `succeeds = false` ("Không tạo được file", sheet còn, có "Thử lại").
  - `[low]` `[reject]` (Verification) Quỹ riêng của chính mình bị đặt bí danh — trùng dòng Blind đầu tiên.
  - `[false]` `[reject]` (Intent) Bí danh `pf:<n>` khác cách đọc nguyên văn D-3 (một chữ "Quỹ riêng" chung) — file không có tên hay `membershipId`; việc nhóm theo Quỹ đã thấy được qua `created_by` trên cùng hàng và trong Sổ; JSON dùng tên kỹ thuật nên không ghi được chữ tiếng Việt.
  - `[false]` `[reject]` (Intent) Hàng "Xuất JSON" riêng ở Cài đặt (EXPERIENCE S34) chưa làm — UX-DR352 ("JSON chỉ ở Cài đặt" trong S19) và AC "Cài đặt › Xuất, chọn JSON" ủng hộ cách đã làm.
  - `[false]` `[reject]` (Intent) FR-31 cho JSON theo khoảng — story ghi rõ "xuất toàn bộ dữ liệu"; khoảng làm sai số dư khi khôi phục.
  - `[false]` `[reject]` (Intent) Phạm vi entity (gồm bản đã xoá, bỏ lời mời) chưa có test theo vai trò — đúng intent "mọi entity người xuất được xem"; mã lời mời là bí mật, chỉ Chủ hộ thấy; Người xem xuất được đã có test.
  - `[false]` `[reject]` (Intent) "Đúng số dư" chỉ so số dư từng Tài khoản tiền — tổng và tài sản ròng tính từ chính các entity đã đọc lại bằng nhau (gồm `include_in_total`).
  - `[false]` `[reject]` (Intent) Integration test chưa chạy — batch mode hoãn tới bước epic QA; đã kiểm bằng `flutter analyze`.

## Design Notes

- **JSON luôn là toàn bộ:** story nói "xuất toàn bộ dữ liệu"; một khoảng ngày sẽ làm sai số dư khi khôi phục (FR-49).
- **Gồm bản đã xoá:** người dùng vẫn thấy chúng ở Thùng rác; khôi phục cần chúng để giữ đúng trạng thái. Số dư không đổi vì `ledgerVisibility` bỏ qua chúng.
- **Bí danh `pf:<n>`:** giữ được việc phân biệt các Quỹ riêng khác nhau khi khôi phục mà không lộ `membershipId`. Story 5.1 ghi chữ "Quỹ riêng"; JSON là tên trường kỹ thuật nên dùng bí danh theo quy ước `pf:` của Firestore.
- **Một hàng Cài đặt:** AC nói "Cài đặt › Xuất, chọn JSON", nên JSON là một lựa chọn trong S19 mở từ Cài đặt, không phải một hàng riêng.

Ví dụ một Chuyển khoản sang Quỹ riêng người khác:
```json
{"id": "0193…", "kind": "transfer", "amount": 500000, "currency": "VND",
 "occurred_on": "2026-11-30", "occurred_at": "2026-11-30T03:00:00.000Z",
 "account_id": "A", "to_account_id": "pf:1", "category_id": null, ...}
```

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed <các file .dart đã đổi>` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: `check_imports: OK`
- `flutter test test/domain/import_export test/presentation/import_export test/presentation/settings test/l10n` -- expected: qua
- `flutter test` (full) -- deferred: script batch chạy ngay sau phiên
- `flutter test integration_test --flavor dev` (Emulator, Android) -- deferred to epic QA (batch mode: `_export` chỉ kiểm bằng `flutter analyze`)
- `npm --prefix functions test`, `npm --prefix test/rules test` -- deferred: không đổi Rules/Functions; script batch chạy full suite

## Auto Run Result

Status: done

**Tóm tắt:** Story 5.2 — xuất JSON đầy đủ. `encodeLedgerJson` ghi mọi entity của `LedgerSnapshot` (nhóm, Tài khoản tiền, Danh mục, Giao dịch, Mẫu, lịch sử sửa, cả bản đã xoá) cùng Hộ và tên Thành viên. File dùng tên trường snake_case cố định, `format: "ourmoney-export"`, `schema_version: 1`; tiền là số nguyên đơn vị nhỏ; Quỹ riêng người khác thành `pf:<n>`, không có `membershipId`. `decodeLedgerJson` đọc lại thành `LedgerSnapshot`, không bao giờ ném (`InvalidDataFailure`). S19 có thêm định dạng JSON, chỉ khi mở từ Cài đặt › Dữ liệu (hàng đổi thành "Xuất Excel, CSV, JSON"); chọn JSON thì ẩn "Khoảng", luôn xuất toàn bộ ra một `ourmoney-all-<hôm nay>.json`.

**File thay đổi (so với baseline):**
- `lib/domain/import_export/ledger_json.dart` (mới) — bộ ghi/đọc JSON, `LedgerJson`, `LedgerJsonHousehold`, `jsonMimeType`, `ledgerJsonSchemaVersion`.
- `lib/domain/import_export/export_files.dart` — `ExportFormat.json`, `ledgerJsonFile`; `buildExportFiles` ném với JSON.
- `lib/presentation/import_export/export_controller.dart` — nhánh `_runJson` (đọc Hộ, tên Thành viên, giờ máy; thất bại ngay khi chưa có Hộ).
- `lib/presentation/import_export/export_sheet.dart` — `withJson`, hàng JSON, ẩn "Khoảng", nút "Xuất JSON · Toàn bộ dữ liệu".
- `lib/presentation/settings/settings_screen.dart` — mở S19 với `withJson: true`.
- `lib/l10n/app_vi.arb`, `app_en.arb` — `exportFormatJson`, `exportRunJson`, đổi `settingsExportRow`.
- Test: `test/domain/import_export/ledger_json_test.dart` (mới), `export_files_test.dart`, `test/presentation/import_export/export_sheet_test.dart`, `test/presentation/settings/settings_screen_test.dart`, `test/presentation/reports/reports_screen_test.dart`; `integration_test/app_test.dart` bước 5 của `_export`.

**Review:** 37 phát hiện (medium 3, low 23, false 9, maybe-false 2). Đã vá 3 (đều là thiếu test, không đổi code chạy thật): kiểm khối `household` của file thật, trạng thái đang tạo/chia sẻ trả false của nhánh JSON, nhánh chưa có Hộ. Hoãn 1 (2 dòng cùng gốc): file có thể không đọc lại được nếu snapshot chứa Giao dịch sai luật. Bác 23 low và 9 false, lý do từng dòng ở Review Triage Log.

**Khuyến nghị review tiếp:** `false` — đã vá: high 0, medium 3, low 0. Cả ba bản vá chỉ thêm test, và các test đó qua; không gọi tên được rủi ro chưa kiểm cụ thể nào.

**Kiểm tra đã chạy (batch mode):**
- `dart format --set-exit-if-changed` trên 11 file Dart đã đổi — 0 đổi.
- `flutter analyze` — No issues found. `dart run tool/check_imports.dart` — OK.
- `flutter test test/domain/import_export test/presentation/import_export test/presentation/settings test/presentation/reports/reports_screen_test.dart test/l10n` — 156 test qua.
- Golden Windows của Cài đặt: `settings_golden_test.dart` vẫn qua không cần cập nhật, vì golden không chứa mục Dữ liệu.
- Không chạy (theo batch mode): full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script chạy ngay sau phiên), automation test Android/web (bước 5 của `_export` chỉ qua `flutter analyze`, hoãn tới epic QA).

**Rủi ro còn lại:**
- Mục `deferred`: file sao lưu không đọc lại được nếu có nguồn ghi bỏ qua `validateTransaction`.
- Bộ đọc nhận dữ liệu sửa tay ngoài luật (Mẫu, khoảng ngày Hộ, thời điểm không `Z`, bí danh `pf:` tuỳ ý); khôi phục P2 cần kiểm thêm trước khi ghi.
- Bên `pf:me` chưa giải được (Epic 6) sẽ ra file như Quỹ riêng người khác.
