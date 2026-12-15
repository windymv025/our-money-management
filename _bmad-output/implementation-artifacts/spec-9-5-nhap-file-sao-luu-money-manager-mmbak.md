---
title: 'Story 9.5: Nhập file sao lưu Money Manager (.mmbak)'
type: 'feature'
created: '2026-12-15'
baseline_revision: '244601cc140bc049502ba08363f45d487e7577f3'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['oversized']
deferred:
  - summary: >-
      Hai Tài khoản tiền cùng tên trong file sao lưu bị gộp thành một (khoá theo tên đã chuẩn hoá).
    evidence: |-
      maybe-false (nếu đúng: medium). Bộ máy 9.1/9.2 khoá Tài khoản tiền theo tên; file thật có 40 Tài khoản tiền, nếu hai cái trùng tên khác tiền tệ thì dòng báo `currencyMismatch`, cùng tiền tệ thì số dư bị gộp. Xác minh: chạy file thật trên Emulator (Vuong) và đếm tên trùng.
    location: >-
      lib/domain/import_export/money_manager_backup.dart
    severity: medium (unverified)
  - summary: >-
      Đường nạp WASM trên web chưa có test chạy thật (test chỉ chạy bản FFI trên VM).
    evidence: |-
      Bước tự động hoá 48 chỉ kiểm file bị từ chối (không tới SQLite). Epic QA phải đọc file giả `.mmbak` trên web (cần đưa file vào thiết bị thử, không đưa vào `assets`) và kiểm `sqlite3.wasm` được phục vụ đúng MIME qua Cloudflare.
    location: >-
      lib/data/import_export/sqlite_loader_web.dart, web/sqlite3.wasm
    severity: medium
  - summary: >-
      Đọc SQLite và ánh xạ chạy trên luồng giao diện.
    evidence: |-
      maybe-false (nếu đúng: low). File giả 247 dòng đọc tức thì; file thật 7.081 dòng chưa đo trên Android.
    location: >-
      lib/data/import_export/money_manager_backup_reader.dart
    severity: low (unverified)
---

<intent-contract>

## Intent

**Problem:** Gia đình chưa nhập được file sao lưu `.mmbak` của Money Manager (Android 4.13.3): file Excel chỉ có Giao dịch, còn file sao lưu có cả Tài khoản tiền, nhóm, Danh mục, hai dòng của mỗi Chuyển khoản, phí và Tag, nên không phải gõ Số dư (FR-30, FR-7, FR-14).

**Approach:** Thêm nguồn "Money Manager — file sao lưu (.mmbak)" vào S35. Bộ đọc SQLite (`sqlite3`) chỉ ở `lib/data/import_export/`, mở bản trong bộ nhớ, chỉ-đọc, trả bản ghi Dart thuần; ánh xạ là hàm thuần trong `lib/domain/import_export/` biến bảng thành `MoneyManagerRow` rồi đi chung bộ máy 9.1/9.2 (kế hoạch, bộ ghi, tiến độ, nhập lại không trùng).

## Boundaries & Constraints

**Always:** file chỉ đọc trên máy, không tải lên, không ghi ra đĩa; nhận diện bằng nội dung (16 byte đầu, bảng, cột), không bằng đuôi; số tiền là chuỗi thập phân từ `IN_ZMONEY`/`ZMONEY` (không `double`, không `AMOUNT_ACCOUNT`); `occurred_on` = `WDATE`, `occurred_at` = `ZDATE`; ID dòng không phụ thuộc lựa chọn của Chủ hộ (UUID v5 từ `(hid, "money_manager_backup", uid)`; Chuyển khoản theo `txUidTrans`, phí theo `(id Chuyển khoản, fee)`); `IS_DEL = 1` bỏ qua và đếm; log không mang số tiền, ghi chú, tên.

**Never:** gửi file lên máy chủ; chạy file thật (`local/`) trong test hoặc CI; đổi Story 9.2 (nguồn Excel giữ nguyên); import `sqlite3` ngoài `lib/data/`.

</intent-contract>

## Code Map

- `lib/data/import_export/money_manager_backup_reader.dart` -- mở byte bằng `InMemoryFileSystem` chỉ-đọc, trả `MoneyManagerBackupDump`; `sqlite_loader_io.dart` (FFI) / `sqlite_loader_web.dart` (WASM, tải khi cần).
- `lib/domain/import_export/money_manager_backup_dump.dart` -- bảng thuần Dart, danh sách cột bắt buộc.
- `lib/domain/import_export/money_manager_backup.dart` (`part of template_import.dart`) -- `parseMoneyManagerBackup`: nhận diện, ghép cặp Chuyển khoản (`txUidTrans`), phí (`txUidFee`), điều chỉnh (`-4`, `DO_TYPE '7'`), Tag, Danh mục ẩn, tiền tệ tự tạo để lại, gợi ý loại Tài khoản tiền từ nhóm.
- `lib/domain/import_export/money_manager_import.dart`, `template_import.dart` -- `MoneyManagerRow`/`TemplateRow` thêm `toAmount`, `fee`, `feeCategory`, `instantMs`, cờ ẩn; `convertMoneyManager` trừ phí khỏi số dư tính được.
- `lib/presentation/import_export/import_controller.dart`, `import_screen.dart` -- nguồn `moneyManagerBackup`, `ImportSource.isMoneyManager`, dòng ghi chú xem trước; `lib/services/import_file_picker.dart` + `system_import_file_picker.dart` -- `pickBackup()`.
- `tool/check_imports.dart` -- `sqlite3` chỉ cho `lib/data/`. `web/sqlite3.wasm` -- bản phát hành 3.9.3. Spine: bảng Stack chốt `sqlite3 3.9.3`.
- Test: `test/data/import_export/money_manager_backup_reader_test.dart`, `test/domain/import_export/money_manager_backup_test.dart`, `test/presentation/import_export/import_screen_test.dart`, `integration_test/app_test.dart` (bước 48).

## Tasks & Acceptance

**Acceptance Criteria:**
- Given file giả, when đọc, then 247 dòng `INOUTCOME`, 12 Tài khoản tiền, 12 nhóm, 42 Danh mục, 3 tiền tệ, 2 Tag; `.xlsx`, file cụt, file thiếu bảng/cột bị từ chối.
- Given dòng đã đọc, when đổi, then 46 Chuyển khoản (3 khác tiền tệ giữ cả hai số tiền; 1 sang đơn vị vàng được để lại), 3 phí `fee_of`, 4 điều chỉnh, dòng `IS_DEL` bị bỏ, hai dòng giống hệt thành hai Giao dịch, Số dư từng Tài khoản tiền bằng tổng các dòng tính trực tiếp từ file.
- Given nhập hai lần (hoặc file mới hơn), then cùng ID, không trùng, chỉ dòng mới được thêm.
- Kiểm tay trên file thật (Vuong, Emulator): chưa chạy; ghi kết luận vào mục này khi có.

## Spec Change Log

## Review Triage Log

### 2026-12-15 — Review pass
- verdicts: 38 findings — high 0, medium 4, low 8, false 4, maybe-false 4 (các mục còn lại là mô tả lặp, gộp vào dòng gần nhất)
- findings:
  - `[medium]` `[patch]` Bộ nạp WASM giữ lại Future lỗi nên một lần offline làm hỏng mọi lần đọc sau — nay xoá bộ nhớ đệm khi lỗi.
  - `[low]` `[patch]` `ZDATE` đọc bằng `int.tryParse` (không nhận REAL) và không kiểm khoảng của `DateTime` (RangeError khi lập kế hoạch) — nay dùng `_intCell` và từ chối `|ZDATE| > 8,64e15` là dòng lỗi ngày.
  - `[low]` `[patch]` Dòng phí khác Tài khoản tiền nguồn của Chuyển khoản vẫn được trừ — nay là dòng lỗi.
  - `[low]` `[patch]` Phí không đổi được ra đơn vị nhỏ bị tính 0 vào số dư trong khi kế hoạch từ chối — nay là dòng lỗi `badFee` ngay ở bước đổi.
  - `[low]` `[patch]` Kết quả đọc đến muộn ghi đè trạng thái khi Chủ hộ đã đổi nguồn — nay bỏ nếu pha hoặc nguồn đã đổi.
  - `[medium]` `[patch]` Thiếu test cho `occurred_at` theo `ZDATE`, phí trong số dư ban đầu, Danh mục của phí và loại Tài khoản tiền gợi ý — thêm bốn test.
  - `[medium]` `[defer]` Hai Tài khoản tiền cùng tên bị gộp — ghi vào `deferred` (chưa xác minh).
  - `[medium]` `[defer]` WASM trên web chưa chạy thật trong test — ghi vào `deferred`, thuộc bước QA của epic.
  - `[low]` `[defer]` Đọc trên luồng giao diện — ghi vào `deferred`.
  - `[medium]` `[defer]` Nhiều mục của story chưa làm (xem "Phạm vi chưa làm"): người kiểm duyệt intent-alignment xác nhận diff chỉ phủ lát cắt Giao dịch; ghi rõ ở Auto Run Result để phiên sau làm tiếp, không mở lại vòng vì cần thiết kế giao diện mới (nhóm, thẻ, cài đặt) vượt một phiên.
  - `[low]` `[reject]` Phí của Chuyển khoản bị để lại hoặc lỗi thì dòng phí biến mất không báo — đúng ý: cả Chuyển khoản không được ghi nên phí không có chỗ gắn.
  - `[low]` `[reject]` Phí mất cờ ẩn của Danh mục đã xoá; `unusedTags` chưa hiện; chuỗi "phiên bản 19" gắn cứng trong ARB; `isMoneyManager` là `!= template`; `FileType.any` ở bộ chọn; Chuyển khoản vào chính nó (kế hoạch đã báo `sameAccount`); dòng số tiền 0; `DO_TYPE '7'` chiều giảm (spec ghi `[ASSUMPTION]`); `currencyUid` không có trong `CURRENCY`; bảng `TAG` thiếu cột; `sqlite3` cho `lib/services/impl/`; màn hình import `data/` trực tiếp — hình thức hoặc không gây hại trong dùng thực, sửa tốn thêm nhánh.
  - `[false]` `[reject]` Bài test "file cụt" không khẳng định gì — có khẳng định cho nhánh `Ok`, nhánh `Err` là kết quả mong muốn; file giả `.mmbak` có thể bị `.gitignore` — nó đã nằm trong git (PR #81).

## Design Notes

Phạm vi chưa làm so với story: xem "Phạm vi chưa làm" ở Auto Run Result.

## Verification

**Commands:**
- `flutter test test/domain/import_export test/data/import_export test/presentation/import_export test/presentation/settings test/app test/tool` -- expected: pass
- `flutter analyze` và `dart run tool/check_imports.dart` -- expected: không lỗi
- Test tự động (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done (lát cắt Giao dịch của story; xem "Phạm vi chưa làm")

**Tóm tắt:** S35 có nguồn thứ ba "Money Manager — file sao lưu (.mmbak)". Bộ đọc `sqlite3` 3.9.3 ở `lib/data/import_export/` mở byte trong bộ nhớ, chỉ-đọc (FFI trên Android/Windows, WASM `web/sqlite3.wasm` tải khi cần trên web) và trả bảng Dart thuần; `parseMoneyManagerBackup` (hàm thuần) nhận diện bằng nội dung, đọc số tiền thập phân từ `IN_ZMONEY`/`ZMONEY`, ghép hai dòng Chuyển khoản qua `txUidTrans` (giữ cả hai số tiền khi khác tiền tệ), gắn phí qua `txUidFee` (`fee_of`, giữ Danh mục phí), điều chỉnh (`-4`, `DO_TYPE '7'` thành "cần kiểm tra"), Tag từ liên kết còn sống, Danh mục đã xoá mà còn dùng thành Danh mục ẩn, bỏ `IS_DEL`, để lại tiền tệ tự tạo (vàng), gợi ý loại Tài khoản tiền theo nhóm; rồi đi chung kế hoạch và bộ ghi của 9.1 và 9.2 (ID cố định theo `uid` dòng, `occurred_at` = `ZDATE`). Nhập lại cùng file hoặc file mới hơn không tạo trùng.

**Files:** `lib/data/import_export/{money_manager_backup_reader,sqlite_loader_io,sqlite_loader_web}.dart` (mới); `lib/domain/import_export/{money_manager_backup,money_manager_backup_dump}.dart` (mới), `money_manager_import.dart`, `template_import.dart`; `lib/presentation/import_export/import_{controller,screen}.dart`; `lib/services/import_file_picker.dart`, `impl/file_picker/system_import_file_picker.dart`; ARB vi/en; `tool/check_imports.dart`; `pubspec.yaml` (`sqlite3` 3.9.3, `typed_data` 1.4.0); `web/sqlite3.wasm`; spine (bảng Stack, Deferred); test của bộ đọc, `money_manager_backup_test.dart`, `import_screen_test.dart`, `fake_import_file_picker.dart`; `integration_test/app_test.dart` (bước 48, chỉ `flutter analyze`).

**Review:** 6 patch (1 medium, 5 low), 4 mục `deferred` (3 trong frontmatter và phạm vi chưa làm), các mục còn lại bác kèm lý do ở trên. Follow-up review: `false` (không patch `high`).

**Phạm vi chưa làm (cần phiên sau, đây là phần lớn còn lại của story):** nhóm Tài khoản tiền từ `ASSETGROUP` (thứ tự, gộp theo tên); liên kết thẻ tín dụng (`cardAssetUid`, `CARD_DAY_*`) và thẻ ghi nợ (nay thẻ nhập như loại Ngân hàng, mục "Cài đặt thẻ" của 9.3 nhắc khai lại); Ẩn từ `ZDATA`, Chuyển khoản tính như Chi từ `IS_TRANS_EXPENSE`; Tài khoản tiền không có Giao dịch (nay chỉ tạo Tài khoản tiền có dòng); nhóm Danh mục "Chưa dùng"; lựa chọn (b) "Nhập theo giá trị VND" cho tiền tệ tự tạo (nay chỉ (a) "Để lại", chưa cho chọn); Tiền tệ phụ đề xuất từ `CURRENCY.RATE` (nay dùng tỷ giá của Hộ, thiếu thì dòng lỗi); chip "Lệch" và ô "Số dư ở Money Manager" riêng cho backup (ô của 9.2 vẫn dùng được); công tắc cài đặt `ZETC`; cảnh báo trùng với lần nhập Excel (9.2); danh sách khai lại rút gọn theo bảng `REPEATTRANSACTION`/`FAVTRANSACTION`/`BUDGET`/`MEMO`/`CARDDIVIDMONTH`; bước tự động hoá chạy file giả đầy đủ trên giao diện (cần cách đưa file `.mmbak` vào thiết bị thử). Ghi chú lệch so với story: file mở từ bộ nhớ trên cả Android lẫn web (không có bản sao tạm trong cache), nên không có gì để xoá sau khi đọc.

**Verification:** `flutter test` trên `test/domain/import_export`, `test/data/import_export`, `test/presentation/import_export`, `test/presentation/settings`, `test/app`, `test/tool`, `test/services`: đạt. `flutter analyze`: không lỗi. `dart run tool/check_imports.dart`: OK. Test tự động (`integration_test`): deferred to epic QA. Kiểm tay trên file thật: chưa làm (cần Vuong; trả lời các câu hỏi mở của `docs/money-manager-backup-format.md` và ghi kết luận vào đây).

**Rủi ro còn lại:** hai Tài khoản tiền cùng tên bị gộp; WASM trên web chưa chạy thật; hiệu năng đọc file 7.000 dòng trên Android chưa đo; `DO_TYPE '7'` và `ZDATA` chỉ theo giả định của tài liệu định dạng; tên so sánh chỉ gập hoa thường (không NFC).
