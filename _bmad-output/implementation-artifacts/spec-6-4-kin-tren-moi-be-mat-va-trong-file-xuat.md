---
title: 'Story 6.4: Kín trên mọi bề mặt và trong file xuất'
type: 'feature'
created: '2026-12-05'
baseline_revision: 'd8fa621bbc4a7d38eb8278dd414f163bf4c5f010'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-6-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Story 6.1–6.3 đã làm Quỹ riêng, và mã hiện tại gần như đã kín: máy của người khác không bao giờ đọc vùng riêng (Rules + `LedgerFeed` chỉ nghe vùng của chính mình), nhãn `PrivateFundOf` là "Quỹ riêng của <tên>", file Excel/CSV ghi "Quỹ riêng", JSON ghi `pf:<n>`. Nhưng chưa có bộ test **hai Người dùng trên cùng Hộ** chứng minh điều đó trên từng bề mặt (AC của story), và file JSON của chủ Quỹ còn thiếu Quỹ nhận mặc định (`default_receiving_fund_id`), nên chưa "gồm toàn bộ dữ liệu Quỹ riêng của chính mình" (CR-3).

**Approach:** Thêm một fixture hai máy (Minh = Chủ hộ, Lan = chủ Quỹ) trên một `MemoryLedgerServer`, dữ liệu ghi qua use case và `LedgerWriter` thật. Dùng snapshot của từng máy để test các bề mặt ở mức màn hình (shell) và mức file xuất. Thêm `default_receiving_fund_id` vào JSON (ghi và đọc lại). Thêm một bước e2e. Chỉ sửa mã sản phẩm khi test lộ ra chỗ hở.

## Boundaries & Constraints

**Always:**
- **Fixture** `test/support/private_fund_household.dart` (mới), theo khuôn `_Device`/`_Env` của `test/domain/transactions/private_transfer_pins_test.dart`:
  - Hộ `testHouseholdId`. Máy Minh: scope `uid: 'test-uid'`, `membershipId: testMembershipId` (Chủ hộ, khớp `testOwnerMember`). Máy Lan: `uid: 'uid-lan'`, `membershipId: lanMembershipId` (khớp `testMembers`).
  - Seed sổ chung: tài khoản "Techcombank" (1.000.000), Danh mục Thu/Chi, một Thu và một Chi chung có số tiền riêng biệt.
  - Seed vùng riêng của Lan: Quỹ riêng "Quỹ bí mật" (Quỹ nhận mặc định, qua `seedPrivateAccount`/`seedPrivateZone`).
  - Ghi qua use case trên máy Lan: một Thu và một Chi trong "Quỹ bí mật" với ghi chú và số tiền dễ nhận ra (vd "Lương riêng của Lan" 4.321.000, "Mua sắm riêng của Lan" 1.234.000); sửa Chi đó một lần (sinh Lịch sử sửa ở vùng riêng); một Mẫu dùng "Quỹ bí mật"; một Chuyển khoản **ra** "Quỹ bí mật" → Techcombank.
  - Trên máy Minh: một Chuyển khoản **vào** Techcombank → `PrivateFundOf(lanMembershipId)`; rồi chạy `PinIncomingPrivateTransfers` của Lan để ghim.
  - Phơi ra hằng số (tên Quỹ, ghi chú, số tiền riêng, số tiền chung) và hai `LedgerSnapshot` đã tải xong (`minhSnapshot`, `lanSnapshot`).
- **Test bề mặt** `test/presentation/privacy/private_fund_surfaces_test.dart` (mới): pump shell qua `pumpBook(..., ledger: TestLedger(snapshot))` (`test/support/book_harness.dart`), Minh với `role: owner`, Lan với `role: editor`, members mặc định `testMembers`.
  - Hàm kiểm "không lộ": gom mọi `Text`/`RichText`/`EditableText` và nhãn Semantics trên cây, khẳng định không chứa tên Quỹ, ghi chú riêng, hay số tiền riêng đã định dạng (`formatMoney`/cách `MoneyText` hiển thị).
  - Phía Minh, mỗi bề mặt: Home (Period card, Số dư, Giao dịch gần đây, Mẫu); Sổ ở mọi cách xem (ngày, tuần, tháng, tổng kết, lịch); S14 (cửa sổ expanded) có và không có lọc; S12 của Chuyển khoản vào/ra kèm Lịch sử sửa; S24; S26 của Techcombank; Báo cáo mọi tab; tìm kiếm theo ghi chú riêng (không có kết quả) và bộ lọc Tài khoản tiền (không có lựa chọn Quỹ riêng).
  - Phía Minh còn khẳng định: dòng Chuyển khoản vào/ra hiện "Quỹ riêng của Lan" kèm `PrivateFundBadge`; tổng Thu/Chi của Period card bằng phần chung; chú thích `homePeriodScopePrivateFunds` có trên Home, Sổ, Báo cáo và S14 có lọc; Số dư Techcombank ở S26/S24 gồm cả hai Chuyển khoản.
  - Phía Lan: tên "Quỹ bí mật" hiện ở S24 và dòng Sổ; Period card và Báo cáo của Lan gồm Thu/Chi riêng (tổng khác của Minh); chú thích vẫn hiện.
  - Kiểm thêm bằng một Hộ **không** có Quỹ riêng: chú thích vẫn hiện trên Home.
- **Test file xuất** `test/domain/import_export/private_fund_export_test.dart` (mới), trên hai snapshot của fixture: `ledgerExportTables` + `encodeCsv`/`encodeXlsx` (qua `buildExportFiles`) và `encodeLedgerJson`.
  - File của Minh: Chuyển khoản vào/ra ghi đúng `exportPrivateFund` ("Quỹ riêng"), không có "Quỹ riêng của", không có tên Quỹ, ghi chú hay số tiền riêng, không có `lanMembershipId`. JSON: phía Quỹ là `pf:1`, không có tài khoản `zone: private`, `default_receiving_fund_id` là `null`.
  - File của Lan: có "Quỹ bí mật" (bảng Tài khoản tiền và các dòng), Thu/Chi riêng, Mẫu và Lịch sử sửa riêng (JSON), hai Chuyển khoản hiện tên Quỹ thật; JSON `default_receiving_fund_id` = ID "Quỹ bí mật".
- **JSON** (`lib/domain/import_export/ledger_json.dart`):
  - `encodeLedgerJson` thêm key cấp cao `default_receiving_fund_id` (luôn có; `snapshot.privateZone?.defaultReceivingFundId`, `null` khi không có), đặt ngay sau `accounts`. Cập nhật doc.
  - `_Reader.read`: key có giá trị chuỗi thì `LedgerSnapshot.privateZone = PrivateZone(membershipId: <membershipId của người đọc>, defaultReceivingFundId: …)`; vắng key hoặc `null` thì không có `privateZone` (đọc được file cũ); sai kiểu thì `InvalidDataFailure`. Giữ `ledgerJsonSchemaVersion = 1` (thêm trường, không đổi nghĩa trường nào).
  - Test trong `test/domain/import_export/ledger_json_test.dart`: round trip có/không có Quỹ nhận mặc định, file thiếu key vẫn đọc được, sai kiểu bị từ chối. Sửa các test layout đang so cả file nếu cần.
- **e2e** `integration_test/app_test.dart`, trong `_funds` ngay sau screenshot `18f-transfer-to-member-fund` và trước khi Lan bị xoá:
  - Seed qua REST với `_ownerHeaders` (bỏ qua Rules như Command) một Quỹ riêng và một Chi có ghi chú riêng biệt vào `households/{hid}/private/{lanMembership}/…`.
  - Mở Home và Sổ của Minh: ghi chú và tên Quỹ của Lan không có; chú thích `homePeriodScopePrivateFunds` có; dòng "Quỹ riêng của Lan E2E" có. Screenshot `18g-private-fund-sealed`.
  - Trong `_export`: CSV/JSON đã giải mã có `exportPrivateFund` cho Chuyển khoản tới Lan, không có "Quỹ riêng của", không có `lanMembership`; JSON có Quỹ riêng của chính người xuất (`_privateFundName`, `zone: private`).
  - Chỉ kiểm bằng `flutter analyze` (batch mode).
- Nếu một test lộ chỗ hở thật, vá ở đúng lớp (domain/presentation), giữ nhãn D-3 cho file xuất ("Quỹ riêng", không tên) và nhãn "Quỹ riêng của <tên>" trong app; ghi lại ở Auto Run Result.

**Never:**
- Không nới Rules, không đọc vùng riêng của người khác, không thêm `pf:` cho Thu/Chi.
- Không ghi tên Thành viên vào nhãn Quỹ riêng trong file xuất (D-3 thắng UX). Không ghi `membership_id` vào file.
- Không làm đổi vùng (6.5), xoá vùng (6.6), sao chép/sửa hàng loạt, widget, nhắc (chưa có tính năng).
- Không đổi định dạng Excel/CSV đã có. Không tăng `ledgerJsonSchemaVersion`.
- Không sửa `.github/`. Không chạy test trên `dev`/`prod`. Không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Minh xem Sổ/Home/Báo cáo | snapshot máy Minh | không có dòng/tên/số tiền riêng; Chuyển khoản vào/ra "Quỹ riêng của Lan" + badge; tổng = phần chung; chú thích hiện | — |
| Minh lọc/tìm | ghi chú "Lương riêng của Lan"; mở bộ lọc Tài khoản tiền | 0 kết quả; không có lựa chọn Quỹ riêng | — |
| S26 Techcombank (Minh) | 1.000.000, vào Quỹ −X, ra Quỹ +Y | Số dư = 1.000.000 − X + Y ± phần chung | — |
| Lan xem | snapshot máy Lan | "Quỹ bí mật" hiện; Period card gồm Thu/Chi riêng | — |
| Hộ không có Quỹ riêng | snapshot chỉ sổ chung | chú thích vẫn hiện | — |
| Minh xuất CSV/Excel | snapshot Minh | phía Quỹ = "Quỹ riêng", không tên, không gì khác của Quỹ | — |
| Minh xuất JSON | snapshot Minh | phía Quỹ `pf:1`; không account `private`; `default_receiving_fund_id: null` | — |
| Lan xuất | snapshot Lan | đủ Quỹ, Thu/Chi, Mẫu, Lịch sử sửa riêng; `default_receiving_fund_id` = ID Quỹ | — |
| Đọc JSON cũ | thiếu `default_receiving_fund_id` | đọc được, không có `privateZone` | sai kiểu: `InvalidDataFailure` |

</intent-contract>

## Code Map

- **Fixture/harness:**
  - `test/domain/transactions/private_transfer_pins_test.dart`: `_Device` (47-78), `_Env` (~80-140), `pinner()` — khuôn hai máy trên `MemoryLedgerServer`.
  - `test/support/ledger_seed.dart`: `seedAccount` 37, `testMembershipId` 53, `seedPrivateAccount` 57, `seedPrivateZone` 75, `seedCategory` 107, `seedTransaction` 124 (chỉ sổ chung; `pf:` cho phía Chuyển khoản), `seedTemplate` 204. Không có helper ghi Thu/Chi vùng riêng: ghi qua use case trên máy Lan.
  - `test/support/ledger_fixtures.dart` (`account`, `category`, `vnd`, …); `test/support/fake_members_repository.dart` (`testOwnerMember`, `lanMembershipId`, `testMembers`); `test/support/fake_household_repository.dart` (`testHouseholdId`).
  - `test/support/book_harness.dart`: `TestLedger` (162), `pumpBook` (204; `role`, `size`, `members`, `fileSharer`), `bookRow`, `homeRecentRow`, `scrollBookTo`. `test/support/shell_harness.dart` `pumpShell` (69).
  - Use case: `lib/domain/transactions/transaction_use_cases.dart` (`TransactionUseCases`, `membershipId`), `transfer_use_cases.dart` (`RecordTransfer`, `TransferDraft.to`), `private_transfer_pins.dart` (`PinIncomingPrivateTransfers`), `lib/domain/templates/template_use_cases.dart`.
- **Đọc (chỉ đọc, để biết vì sao đã kín):** `lib/data/memory/memory_ledger_source.dart` (18; chỉ nghe `channelPath(scope, …)` 86-90); `lib/domain/ledger/ledger_store.dart` (`LedgerChannel` 20-80, ghép 554-572, `_pinned` 582); `lib/domain/ledger/ledger_rules.dart` (`LedgerSnapshot` 20, `privateZone` 64, `ledgerVisibility` 159, `balanceContribution` 194, `_balanceKey` 233).
- **Bề mặt:**
  - Home `lib/presentation/home/home_body.dart` (126, `PeriodCard` 205); `period_card.dart` (chú thích 179-180).
  - Sổ `lib/presentation/book/book_screen.dart` (PeriodCard 172/182, `_accountCard` 290); `book_table.dart` (`BookResultsStrip` 477, chú thích 564-565); `book_filter_bar.dart` (lựa chọn Tài khoản tiền 321/401 từ `liveAccountsInOrder`); `lib/domain/reports/book_filter.dart` (`accountMatches` 175-180, tìm theo ghi chú 191); `book_labels.dart` (`accountName`, `showsMemberFundBadge` 222); `transaction_row.dart` (249); `transaction_detail.dart`; `edit_history_section.dart` (195-205).
  - Báo cáo `lib/presentation/reports/reports_screen.dart` (PeriodCard 297, tên dòng 171); `lib/domain/reports/report_breakdowns.dart` (`accountBreakdown` 135, `fundFlows` 305); `income_expense_totals.dart`.
  - S24 `lib/presentation/accounts/money_accounts_screen.dart` (188), `account_card.dart` (badge 78/93); `lib/domain/accounts/account_layout.dart` (`_totalInMainCurrency` 252). S26 `account_detail_screen.dart` (368), `lib/domain/reports/account_detail.dart` (`accountFlowOf` 40).
  - ARB: `homePeriodScopePrivateFunds` (app_vi 815), `bookPrivateFundOf` 2603, `exportPrivateFund` 4428, `privateFundBadge` 4918.
- **Xuất:**
  - `lib/domain/import_export/ledger_export.dart`: `ledgerExportTables` 226, `_TransactionCells._side` 363-368 (`PrivateFundOf` → `labels.privateFund`), `_accountsTable` 394.
  - `lib/domain/import_export/ledger_json.dart`: `encodeLedgerJson` 154 (`side()` 161-166, `accounts` ~236-252), `_Reader.read` ~362-392, `_InvalidJson`/`_invalid`, các helper `_stringOrNull`.
  - `lib/domain/import_export/export_files.dart` (`buildExportFiles` 37), `export_labels.dart` (25); `lib/domain/accounts/private_zone.dart` (`PrivateZone`).
  - Test: `test/domain/import_export/ledger_export_test.dart` (302, 374), `ledger_json_test.dart` (nhóm 235/303/556/621).
- **e2e:** `integration_test/app_test.dart`: `_funds` (977), bước 6.3 3213-3281 (`lanMembership`, `sharedFundId`, `zonePath`), screenshot `18f` 3280, Lan bị xoá 3282; `_lanUid`/`_lanName` 7613/7616, `_addSyncMember` 7625 (khuôn REST với `_ownerHeaders`), `_readLedgerDocs`; `_export` (~5950, JSON giải mã ~6084).

## Tasks & Acceptance

**Execution:**
- `lib/domain/import_export/ledger_json.dart` -- thêm `default_receiving_fund_id` ở ghi và đọc như Boundaries -- CR-3: file của chủ Quỹ có đủ dữ liệu Quỹ riêng.
- `test/domain/import_export/ledger_json_test.dart` -- test round trip, file thiếu key, sai kiểu; sửa test layout bị ảnh hưởng -- chứng minh thay đổi JSON.
- `test/support/private_fund_household.dart` -- fixture hai máy như Boundaries -- nền chung cho mọi test hai Người dùng.
- `test/domain/import_export/private_fund_export_test.dart` -- test file xuất của Minh và của Lan -- AC xuất (D-3, CR-3).
- `test/presentation/privacy/private_fund_surfaces_test.dart` -- test bề mặt cho Minh và Lan, và Hộ không có Quỹ riêng -- AC hai Người dùng trên mọi bề mặt.
- `lib/**` (chỉ khi cần) -- vá chỗ hở mà các test trên lộ ra -- riêng tư phải thật, không chỉ trên giấy.
- `integration_test/app_test.dart` -- bước `18g-private-fund-sealed` và kiểm "Quỹ riêng" trong `_export` -- automation test cho tính năng đã xong (deferred chạy).

**Acceptance Criteria:**
- Given fixture hai máy, when chạy test bề mặt của Minh, then mọi bề mặt liệt kê ở Boundaries qua hàm kiểm "không lộ", chú thích luôn hiện, và Chuyển khoản vào/ra hiện "Quỹ riêng của Lan" kèm badge và tính vào Số dư Techcombank.
- Given cùng fixture, when chạy test bề mặt của Lan, then tổng Period card và Báo cáo của Lan khác của Minh đúng bằng Thu/Chi riêng.
- Given hai snapshot, when xuất Excel, CSV và JSON, then file của Minh chỉ có "Quỹ riêng" (không tên, không gì khác của Quỹ) và file của Lan có toàn bộ dữ liệu Quỹ riêng của Lan, gồm `default_receiving_fund_id`.
- Given thay đổi đã xong, when chạy `flutter analyze` và các test đã đổi, then không lỗi và tất cả qua.

## Spec Change Log

## Review Triage Log

### 2026-12-05 — Review pass
- verdicts: 24 findings — high 0, medium 3, low 19, false 2, maybe-false 0
- Vá (P1–P6) qua subagent triển khai được gọi lại; xác minh lại sau vá: format, analyze, check_imports, 138 test qua.
- findings:
  - **Blind:**
    - `[low]` `[patch]` (P1) Hàm kiểm "không lộ" chỉ cấm số tiền riêng gốc; một tổng có cộng tiền của Lan (Sổ tuần/tháng/lịch, dòng Báo cáo, dải S14, tổng S24) vẫn qua — đã thêm `combinedAmounts` (11.321.000, 1.484.000, 9.837.000, 10.837.000) vào danh sách cấm phía Minh.
    - `[medium]` `[patch]` (P2) AC liệt kê Mẫu và gợi ý ghi chú nhưng Mẫu chỉ kiểm trên Home, gợi ý ghi chú không kiểm; S29 chưa mở — đã thêm test S31 (Mẫu), S29 (Quỹ) phía Minh và test `harvestNoteSuggestions` trên hai snapshot. Trash, chi tiết Thành viên và bộ chọn S11 không thuộc danh sách AC; bộ chọn Đích đã có test ở 6.3.
    - `[low]` `[reject]` Bước e2e `18g` chỉ kiểm vắng mặt và có `delayed(2s)` — commit REST trả 200 xác nhận ghi đúng đường dẫn AD-3, bước Sổ đã có kiểm dương `lanRowTitle`; khoảng chờ cho một chỗ hở thời gian hiện ra. Đọc ngược REST là thêm độ phức tạp cho một test chưa chạy.
    - `[low]` `[patch]` (P3) `_export` chỉ kiểm có key `default_receiving_fund_id` — đã đổi thành `isNull` (Quỹ riêng duy nhất đã xoá ở bước 18, `zoneEmptied`).
    - `[low]` `[reject]` JSON ghi `default_receiving_fund_id` thô (có thể là Quỹ đã xoá/lưu trữ), bộ đọc nhận `""`, ID tài khoản chung hay ID không có — giá trị thô đúng như document đã lưu; app luôn đọc qua `receivingFundOf`; khôi phục là P2. Thêm kiểm là thêm nhánh cho ca không gặp (app chỉ ghi ID hợp lệ).
    - `[low]` `[patch]` (P4) Test Báo cáo bỏ qua im lặng khi khoá `reports-kind-*` đổi tên, chưa bấm nút biểu đồ/bảng — đã bắt buộc có nút Thu/Chi ở mọi tab trừ tab Quỹ và chạy kiểm "không lộ" thêm một lần ở dạng bảng.
    - `[low]` `[patch]` (P5) Hai test không gọi `ensureSemantics()`, nên phần cây semantics của hàm gom chữ rỗng (kể cả test đối chứng S24 của Lan) — đã thêm.
    - `[low]` `[reject]` Khoản đến chưa ghim của chính Lan chưa có test — Design Notes chủ ý không đổi; nhãn "Quỹ riêng" cho mọi `PrivateFundOf` đã có test từ 5.1 (`ledger_export_test` ~302), và trạng thái này chỉ kéo dài vài giây.
    - `[low]` `[reject]` Lỗ test JSON (round trip đầy đủ có zone, zone `null` đọc về không có zone, khoảng ngày và nhãn en) — nhóm test mới đã round trip cùng account; zone không có mặc định tương đương không có zone về hành vi; nhãn và khoảng ngày không đổi trong story này.
    - `[low]` `[patch]` (P6) Doc `LedgerJson.snapshot` sai về membership của zone; doc `_writeLanPrivateExpense` tự mâu thuẫn — đã sửa câu chữ. Phần `bookPrivateFundOf('').trim()` "dễ gãy" bị bác: với chuỗi ARB hiện tại phần cố định vẫn là chuỗi con đúng; chỉ là suy đoán về ARB tương lai.
  - **Edge:**
    - `[low]` `[reject]` `default_receiving_fund_id: ""` — cùng gốc với dòng Blind về giá trị thô; không gặp trong app.
    - `[low]` `[reject]` ID chung hoặc không có trong file — cùng gốc; khôi phục là P2.
    - `[low]` `[reject]` Kiểm vắng mặt sau sleep cố định trong e2e — cùng lý do dòng Blind tương ứng.
    - `[low]` `[reject]` `pumpLan` dùng danh tính của Minh — Design Notes đã nêu; snapshot của Lan đã giải phía Quỹ thành `Owned`, danh tính chỉ ảnh hưởng tên Người tạo, không được kiểm.
    - `[low]` `[patch]` (P5) Thiếu `ensureSemantics()` — cùng gốc Blind P5; đã vá.
    - `[low]` `[reject]` `toMemberFunds` phụ thuộc khoảng xuất (Kỳ hiện tại), có thể rỗng nếu lượt e2e vượt mốc đầu Kỳ — cần chạy qua nửa đêm ngày đầu Kỳ; các kiểm `_export` có sẵn cũng dựa vào điều này.
  - **Verification gap:** không có phát hiện.
  - **Intent:**
    - `[low]` `[reject]` Không test thực thi ở máy chủ (đọc bị từ chối) với hai danh tính thật — Rules test của 6.1 (`test/rules/ledger.test.ts`) đã chứng minh Chủ hộ đọc vùng riêng của người khác bị từ chối; e2e `18g` chạy với adapter Firestore thật.
    - `[medium]` `[patch]` (P2) Gợi ý ghi chú không được test — cùng gốc Blind P2; đã vá.
    - `[medium]` `[patch]` (P2) Mẫu chỉ kiểm ở Home — cùng gốc Blind P2; đã vá.
    - `[false]` `[reject]` Chú thích không được kiểm trên S24/S26/S12 — EXPERIENCE (summary-card, bảng bề mặt) chỉ yêu cầu chú thích trên các thẻ tổng (Period card, tổng Sổ, Báo cáo, Ngân sách, widget tổng), không trên S24/S26/S12.
    - `[low]` `[patch]` (P1) Tổng chỉ kiểm bằng số trên Period card — cùng gốc Blind P1; đã vá.
    - `[low]` `[reject]` Phía Lan chỉ kiểm một phần — AC thứ hai chỉ nêu Period card, tổng Sổ và Báo cáo của chủ Quỹ; cả ba đã kiểm.
    - `[low]` `[reject]` Test xuất ở mức domain, không qua màn xuất — test đọc lại đúng byte của `buildExportFiles`/`encodeLedgerJson` mà màn xuất chia sẻ; đường giao diện có ở e2e `_export`.
    - `[false]` `[reject]` JSON ghi `pf:1` thay vì "Quỹ riêng" — `account_id` của JSON là giá trị kỹ thuật (AD-15); PRD FR-49 đọc bí danh này thành "Quỹ riêng" khi khôi phục; file không có tên hay ID.

## Design Notes

- **Vì sao gần như không cần sửa mã:** dữ liệu vùng riêng của người khác không bao giờ vào `LedgerSnapshot` của máy này (Rules chặn ở máy chủ, adapter chỉ nghe vùng của mình). Mọi bề mặt đọc từ snapshot đó, nên kín theo cấu trúc. Story này biến điều đó thành test hai Người dùng, đúng chữ AC ("bộ test hai Người dùng").
- **Nhãn file xuất:** PRD D-3/§FR-31 ("Quỹ riêng", không tên) thắng bảng UX ("Quỹ riêng của Lan"), theo thứ tự ưu tiên ở AGENTS.md. Mã hiện tại đã đúng; test khoá lại.
- **Khoản đến chưa ghim của chính mình** (`PrivateFundOf(của mình)`, chỉ vài giây trước khi ghim) vẫn ghi "Quỹ riêng"/`pf:<n>` trong file: Quỹ thật chưa được chọn, nên không đoán. Không đổi.
- **Lan pump trong shell của người dùng test:** shell luôn đăng nhập `test-uid` ("Minh"). Với snapshot của Lan, chỉ kiểm tên Quỹ và tổng (không kiểm tên Người tạo), vì phía Quỹ của Lan đã giải thành `Owned`.

## Verification

**Commands:**
- `dart run build_runner build` -- expected: không lỗi (chỉ khi đổi file có codegen)
- `dart format --output=none --set-exit-if-changed <các file .dart đã đổi>` -- expected: không đổi file
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: OK
- `flutter test test/domain/import_export test/presentation/privacy` cộng mọi file test khác đã đổi -- expected: qua
- `flutter test --update-goldens <file golden đã đổi>` -- chỉ golden Windows, chỉ khi giao diện đổi
- `flutter test` (full), `npm --prefix functions test`, `npm --prefix test/rules test` -- deferred: script batch chạy ngay sau phiên
- `flutter test integration_test --flavor dev` (Android) -- deferred to epic QA (batch mode: chỉ kiểm bằng `flutter analyze`)

## Auto Run Result

Status: done

**Tóm tắt:**
- **JSON:** `encodeLedgerJson` có key cấp cao `default_receiving_fund_id` (luôn có, ngay sau `accounts`, `null` khi không có Quỹ nhận mặc định). `decodeLedgerJson` đọc chuỗi thành `LedgerSnapshot.privateZone` của người đọc; vắng key hoặc `null` thì không có `privateZone` (file cũ vẫn đọc được); sai kiểu là `InvalidDataFailure`. `ledgerJsonSchemaVersion` giữ 1.
- **Fixture hai máy** (`test/support/private_fund_household.dart`): Minh (Chủ hộ) và Lan (chủ "Quỹ bí mật") trên một `MemoryLedgerServer`. Mọi lần ghi đi qua use case và `LedgerWriter` thật: Thu/Chi riêng (Chi sửa một lần), Mẫu riêng, Chuyển khoản ra Quỹ; Minh chuyển vào `PrivateFundOf(lan)` (sửa một lần), Lan ghim bằng `PinIncomingPrivateTransfers`.
- **Test bề mặt phía Minh:**
  - Home, Sổ (ngày, tuần, tháng, tổng kết, lịch), tìm theo ghi chú riêng, bộ lọc Tài khoản tiền, S14 có/không lọc, S12 hai Chuyển khoản kèm Lịch sử sửa, S24, S26, S29, S31, Báo cáo mọi tab, Thu/Chi và dạng bảng đều qua hàm kiểm "không lộ". Hàm này đọc Text, RichText, EditableText, Semantics và cây semantics, và cấm tên, ghi chú, số tiền riêng cùng các tổng có cộng tiền riêng.
  - Chuyển khoản vào/ra hiện "Quỹ riêng của Lan" kèm badge và tính vào Số dư Techcombank.
  - Chú thích "Không gồm Quỹ riêng của người khác" có trên Home, Sổ, Báo cáo, S14 có lọc, và cả ở Hộ không có Quỹ riêng.
  - Gợi ý ghi chú của Minh không lấy ghi chú riêng.
- **Phía Lan:** tên Quỹ hiện. Period card ở Home, Sổ, Báo cáo gồm Thu/Chi riêng (khác Minh đúng bằng phần riêng). Có test đối chứng: hàm gom chữ tìm thấy tên Quỹ và Số dư trên S24 của Lan.
- **Test file xuất:** CSV, Excel (giải nén XML) và JSON của Minh chỉ có "Quỹ riêng"/`pf:1`, không tên, ghi chú, số tiền riêng hay membership. File của Lan đủ Quỹ, Thu/Chi, Mẫu, Lịch sử sửa và `default_receiving_fund_id`.
- **Không có chỗ hở:** mọi test qua mà không cần sửa mã sản phẩm ngoài JSON.

**File đã đổi:**
- `lib/domain/import_export/ledger_json.dart`: ghi và đọc `default_receiving_fund_id`.
- `test/domain/import_export/ledger_json_test.dart`: thứ tự key cấp cao, nhóm "the default receiving fund (Story 6.4)".
- `test/support/private_fund_household.dart` (mới): fixture hai máy và các hằng số riêng/chung.
- `test/domain/import_export/private_fund_export_test.dart` (mới): file xuất của Minh và Lan.
- `test/presentation/privacy/private_fund_surfaces_test.dart` (mới): test bề mặt hai Người dùng.
- `integration_test/app_test.dart`: bước `18g-private-fund-sealed` trong `_funds` (seed REST vào vùng riêng của Lan), và kiểm "Quỹ riêng", `pf:`, `default_receiving_fund_id: null` trong `_export`.

**Review:** 24 phát hiện: 0 high, 3 medium (cùng một gốc), 19 low, 2 false.
- **Đã vá:** 6 nhóm.
  - 1 nhóm medium: P2 (S29, S31, gợi ý ghi chú).
  - 5 nhóm low: P1 tổng có cộng tiền riêng, P3 e2e `isNull`, P4 Báo cáo bắt buộc có nút và kiểm dạng bảng, P5 `ensureSemantics`, P6 câu chữ doc.
- **Hoãn:** 0.
- **Bác bỏ:** 13 low và 2 false, lý do từng dòng ở triage log. Gồm: giá trị thô của `default_receiving_fund_id` (khôi phục là P2), kiểm vắng mặt ở e2e, khoản đến chưa ghim (Design Notes), danh tính shell của Lan, phụ thuộc khoảng xuất, thực thi máy chủ (đã có Rules test 6.1), chú thích ngoài thẻ tổng (UX không yêu cầu), JSON dùng bí danh `pf:` (AD-15, FR-49).

**Đề xuất review tiếp:** `false` (lượt đầu; vá theo mức: 0 high, 1 nhóm medium, 5 nhóm low).

**Kiểm chứng (sau vá):**
- `dart format --set-exit-if-changed` trên 6 file đã đổi: 0 file đổi.
- `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test test/domain/import_export test/presentation/privacy test/presentation/import_export`: 138 qua.
- Không đổi codegen, ARB hay giao diện: không chạy `build_runner`, không có golden.
- Matrix audit: mọi dòng của bảng I/O có test đã chạy và qua (`private_fund_surfaces_test`, `private_fund_export_test`, `ledger_json_test`).
- Deferred: full `flutter test`, `npm --prefix functions test`, `npm --prefix test/rules test` (script batch chạy sau phiên); `flutter test integration_test --flavor dev` (deferred to epic QA).

**Rủi ro còn lại:**
- Bước e2e `18g` và các kiểm mới ở `_export` mới chỉ qua `flutter analyze`; bước QA của epic chạy chúng. Kiểm `_export` giả định Chuyển khoản tới Lan (6.3) nằm trong Kỳ hiện tại của lượt chạy.
- Phía Lan được pump trong shell đăng nhập `test-uid`, nên hành vi phụ thuộc danh tính (tên Người tạo) không được kiểm ở phía đó.
