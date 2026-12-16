# Sprint Change Proposal — Nhập file sao lưu Money Manager (.mmbak), Story 9.5

- **Ngày:** 11/12/2026
- **Chế độ:** Batch (bmad-correct-course)
- **Người quyết định:** Vuong (chủ sản phẩm). Đã duyệt thay Vuong đúng một điểm: "thêm nhập từ file sao lưu `.mmbak` của Money Manager thành Story 9.5 trong Epic 9, dùng lại xem trước/ánh xạ của Story 9.2 và bộ máy ghi của Story 9.1; file test là một `.mmbak` giả nhỏ với dữ liệu ngẫu nhiên". Mọi điểm khác trong đề xuất này là `[ASSUMPTION]` chờ Vuong xác nhận.
- **Trạng thái:** đã áp dụng vào PRD (FR-30), EXPERIENCE.md, ARCHITECTURE-SPINE.md, epics.md (Story 9.5 và các ghi chú liên quan), `sprint-status.yaml` (key `9-5-…` = backlog); chưa commit.
- **Phân loại:** Moderate — thêm một story vào epic đang mở, thêm một phụ thuộc mới (`sqlite3`), không đổi phạm vi P1, không đổi story đã xong.

## 1. Vấn đề

Story 9.2 (đã xong) nhập file xuất Excel của Money Manager. File Excel thiếu nhiều thứ (`docs/money-manager-export-format.md`, mục "What the export does not contain"): tiền tệ tự tạo, nhóm Tài khoản tiền, cài đặt Tài khoản tiền và thẻ, Danh mục chưa dùng, phía nhận của Chuyển khoản, phí, Tag, cài đặt; và Chủ hộ phải gõ Số dư Money Manager của từng Tài khoản tiền.

Ngày 10/12/2026 Vuong có file sao lưu thật `MM(12-10-26-004512).mmbak` (chỉ trên máy dev, `local/`, không commit). Phân tích **cấu trúc** (chỉ schema, định dạng, tập giá trị enum, số đếm, phép nối; không in hay ghi dữ liệu thật) cho thấy file là cơ sở dữ liệu SQLite đầy đủ của Money Manager:

| Thiếu trong file Excel | Có trong `.mmbak` |
|---|---|
| Tiền tệ, tỷ giá, tiền tệ tự tạo (vàng) | `CURRENCY`: `RATE` cùng chiều `fx_to_main`; tiền tệ tự tạo có `INSERT_TYPE 'C'`, `ISO` rỗng |
| Nhóm, loại, thứ tự Tài khoản tiền | `ASSETGROUP.TYPE` (1 Accounts, 2 Card, 3 Debit Card, 4 Savings, 5 Loan, 7 Others, 8 Investments, 10 Insurance, 11 Cash; 6, 9 chưa chắc), `ORDERSEQ` |
| Cài đặt thẻ, Chuyển khoản tính như Chi, ẩn | `ASSETS.cardAssetUid`, `CARD_DAY_FIN/PAY`, `IS_TRANS_EXPENSE`, `ZDATA` (`'1'` = ẩn, giả định) |
| Danh mục chưa dùng, đã xoá | `ZCATEGORY` đủ 235 dòng: `TYPE` 0/1 = Thu/Chi, `STATUS` 0/2 = cha/con, `C_IS_DEL` |
| Phía nhận của Chuyển khoản | Mỗi Chuyển khoản là hai dòng `DO_TYPE '3'`/`'4'` chung `txUidTrans` (855 ↔ 855, một-một) |
| Phí Chuyển khoản | Dòng Chi chung `txUidFee` với cặp Chuyển khoản, sau 1 ms |
| Tag | `TAG`, `TX_TAG` |
| Cài đặt | `ZETC` (ngày bắt đầu Kỳ, ngày đầu tuần, Carry-over, Danh mục con, màu, màn mở đầu…) |
| ID dòng | `uid` UUID v4 mỗi dòng: nhập lại không cần dấu vân tay dòng |
| Số dư | Không bảng nào lưu Số dư: Số dư = tổng các dòng, nên số dư ban đầu 0 là khớp |

Bằng chứng: tài liệu mới `docs/money-manager-backup-format.md` (mọi điểm đánh dấu [verified] hoặc [ASSUMPTION]). Đối chiếu với file Excel thật 06/12: các dòng `DO_TYPE` 0/1/3 của file sao lưu trùng từng giây với 6.225 dòng của file Excel; 24 dòng `Modified Bal.` của file Excel là các dòng `ctgUid '-4'`; một dòng `DO_TYPE '7'` không có trong file Excel.

## 2. Phân tích ảnh hưởng (checklist)

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story gây ra | [x] | Story 9.2 (xong) — giới hạn của nguồn Excel. |
| 1.2 Loại vấn đề | [x] | Yêu cầu mới từ dữ liệu thật (nguồn nhập tốt hơn), không phải lỗi. |
| 1.3 Bằng chứng | [x] | Phân tích cấu trúc file thật; tài liệu định dạng. |
| 2.1 Epic hiện tại (9) | [x] | Thêm Story 9.5; Story 9.1–9.4 giữ nguyên, được dùng lại. |
| 2.2 Thay đổi mức epic | [x] | Mô tả Epic 9 và dòng Epic List thêm nguồn `.mmbak`. |
| 2.3 Epic khác | [!] | Epic 16 (PR #73, chưa vào main): khi có Loại vàng, Story 9.5 thêm lựa chọn "Thành Loại vàng" cho tiền tệ tự tạo — ghi chú để đưa vào Story 16.1/16.2 khi PR #73 vào main. Epic 13 (đã xong): cài đặt màu Thu/Chi và màn mở đầu Sổ là đích của cài đặt đề xuất. |
| 2.4 Epic mới / bỏ | [N/A] | Không. |
| 2.5 Thứ tự | [x] | Story 9.5 làm được ngay (Epic 7, 9, 13 đã xong); không chờ Epic 16. |
| 3.1 PRD | [x] | FR-30: thêm nguồn `.mmbak` và những gì nhập được; dòng rủi ro §11. |
| 3.2 Kiến trúc | [x] | AD-7 (dấu vân tay theo uid), AD-15 (chỉ-đọc trên máy, bản sao tạm, không tải lên), AD-25 (nơi đặt bộ đọc), Stack (`sqlite3`), bản đồ năng lực, Deferred (phiên bản `sqlite3`, WASM web). |
| 3.3 UX | [x] | EXPERIENCE: S35 chọn nguồn, phần xem trước của `.mmbak`, State "Nhập file", UJ-1 bước 4, HV-20. Không cấp số UX-DR mới (tránh trùng số với PR #73). |
| 3.4 Khác | [x] | Fixture + script sinh; `.gitattributes` (`*.mmbak binary`); `tool/check_imports.dart` thêm `sqlite3` (việc của story). |
| 4.1 Điều chỉnh trực tiếp | [x] Chọn | Thêm một story. |
| 4.2 Rollback | [N/A] | Story 9.2 giữ nguyên làm nguồn dự phòng. |
| 4.3 Xét lại MVP | [N/A] | Không đổi phạm vi P1. |
| 5.x Thành phần đề xuất | [x] | Mục 4 dưới đây. |
| 6.x Bàn giao | [!] | Chờ Vuong duyệt các `[ASSUMPTION]` (mục 6). |

## 3. Hướng đi đề xuất

**Điều chỉnh trực tiếp:** thêm Story 9.5 "Nhập file sao lưu Money Manager (.mmbak)" vào Epic 9.

- Dùng lại màn xem trước và ánh xạ của Story 9.2 (gộp/tạo mới Tài khoản tiền, Danh mục; dòng lỗi; "cần kiểm tra") và bộ máy ghi của Story 9.1 (chỉ-cho-tạo, `import_batch_id`, tiến độ, chạy tiếp); Story 9.3 và 9.4 chạy cho nguồn mới.
- Bộ đọc SQLite (`sqlite3`, FFI trên Android, WASM trên web) chỉ ở `lib/data/import_export/`; mọi ánh xạ là hàm thuần ở `domain/import_export/`.
- File mở chỉ-đọc trên máy, không bao giờ tải lên; log, Analytics, báo lỗi chỉ có số đếm và mã lỗi.
- Test dùng file giả `test/fixtures/money_manager/money_manager_backup_sample.mmbak` (schema giống hệt file thật, dữ liệu bịa, sinh bằng `tool/fixtures/make_money_manager_backup.py`). File thật chỉ để Vuong kiểm tay trên Emulator.

**Công sức:** khoảng bằng Story 9.2 (một story lớn: bộ đọc, ánh xạ, phần xem trước mới, test). **Rủi ro:** thấp–vừa: phụ thuộc mới có phần native/WASM (kích thước bản web, cấu hình `web/`); nghĩa một số cột chưa chắc (mục 6) nhưng xem trước luôn cho Chủ hộ sửa. **Lịch:** không chặn epic nào; nên làm trước khi cả nhà chuyển hẳn (SM-1) vì bỏ được bước gõ Số dư.

## 4. Thay đổi chi tiết

### 4.1 PRD — FR-30

OLD (câu đầu):
> Chủ hộ có thể nhập file xuất Excel/CSV của Money Manager (Realbyte): Tài khoản tiền, Danh mục, Giao dịch.

NEW:
> Chủ hộ có thể nhập dữ liệu Money Manager (Realbyte) từ một trong hai nguồn: file xuất Excel, hoặc file sao lưu `.mmbak` (thêm 11/12/2026, Sprint Change Proposal 11/12/2026): Tài khoản tiền, Danh mục, Giao dịch.

Thêm mục **"Nguồn file sao lưu `.mmbak`"** sau mục "Không nhập được…": đọc chỉ-đọc trên máy; nhập thêm tiền tệ (tự tạo: để lại hoặc theo giá trị Tiền chính trước Epic 16, Loại vàng sau Epic 16), nhóm, loại, ẩn, Chuyển khoản tính như Chi, thẻ; cả cây Danh mục; Chuyển khoản từ cặp dòng, phí, điều chỉnh, Tag; số dư ban đầu 0; cài đặt đề xuất không tự áp; nhập lại không trùng theo uid; danh sách khai lại ngắn lại. Bảng rủi ro §11 thêm câu về file sao lưu. Lý do: nguồn đầy đủ hơn, bỏ việc gõ Số dư. Ảnh hưởng MVP: không.

### 4.2 Kiến trúc — ARCHITECTURE-SPINE.md

- **AD-7:** dòng nhập file — với `.mmbak` dấu vân tay là `(bảng, uid của Money Manager)`; Chuyển khoản lấy `txUidTrans`.
- **AD-15:** thêm `.mmbak` vào danh sách file tạo/đọc trên máy; quy tắc mới: mở chỉ-đọc, Android dùng bản sao tạm trong cache của app và xoá ngay, web đọc từ bộ nhớ; không tải lên; không ghi đường dẫn, tên file, nội dung vào log.
- **AD-25:** bộ đọc ở `lib/data/import_export/` (chỉ nó import `sqlite3`), ánh xạ thuần ở `domain/`, phí theo AD-7 `(primary_id, fee)`.
- **Stack:** thêm `sqlite3` (phiên bản chọn và kiểm pub.dev trong Story 9.5; `sqlite3_flutter_libs` chỉ khi còn cần).
- **Capability map, Deferred:** dòng nhập/xuất nhắc `.mmbak`; Deferred thêm "phiên bản `sqlite3` và cách nạp WASM web".

Ảnh hưởng dây chuyền: `tool/check_imports.dart` thêm `sqlite3` vào danh sách gói chỉ `lib/data/` được dùng (việc của story); `web/` có thêm `sqlite3.wasm`.

### 4.3 UX — EXPERIENCE.md

- **S35 (bảng bề mặt), HV-2 "Vào nhập":** ba nguồn dạng radio có mô tả — "Money Manager — file sao lưu (.mmbak)" (đầu, "Khuyên dùng"), "Money Manager — file xuất Excel", "Excel theo mẫu"; chọn nguồn trước khi chọn file; vẫn kiểm nội dung file.
- **HV-2, hàng mới "Xem trước file sao lưu":** các phần Tóm tắt · Tiền tệ (lựa chọn cho tiền tệ tự tạo) · Nhóm và Tài khoản tiền (giá trị điền sẵn, chip Ẩn/Thẻ/Chuyển khoản tính như Chi, ô đối chiếu Số dư, chip "Lệch") · Danh mục (nhóm "Chưa dùng", nhãn "Sẽ ẩn") · Tag · Cài đặt đề xuất (công tắc mặc định tắt) · Cần kiểm tra.
- **State › Nhập file:** `.mmbak` sai định dạng không có link file mẫu mà có câu hướng dẫn tạo file sao lưu; cảnh báo trùng khi Hộ đã nhập file Excel của Money Manager, đề xuất Hoàn tác trước.
- **UJ-1 bước 4:** nguồn file sao lưu là đường chính, file Excel là đường dự phòng.
- **HV-20:** danh sách khai lại rút gọn cho nguồn `.mmbak`.

### 4.4 Stories — epics.md

- FR-30 (bản sao trong Requirements Inventory), mô tả Epic 9 (mục Epic List và đầu Epic 9), dòng **Kiến trúc** của Epic 9, ghi chú kiến trúc về nhập file: nhắc nguồn `.mmbak`, tài liệu định dạng, file giả.
- **Story 9.5 mới** (đầy đủ Given/When/Then, cùng kiểu Story 9.2). Tóm tắt AC:
  1. Đọc trên máy, chỉ-đọc; bộ đọc `sqlite3` ở `lib/data/`, ánh xạ thuần ở `domain/`; chọn phiên bản `sqlite3`.
  2. Nhận diện bằng nội dung (magic bytes + bảng + cột), từ chối `.xlsx`, zip, SQLite khác, file cụt.
  3. Số tiền từ chuỗi `IN_ZMONEY` bằng số thập phân (kể cả `E`), `fx_to_main` = `ZMONEY ÷ IN_ZMONEY`; `occurred_on` = `WDATE`, `occurred_at` = `ZDATE`; bỏ dòng `IS_DEL = 1`.
  4. Tiền tệ: Tiền chính phải trùng; Tiền tệ phụ với `RATE`; tiền tệ tự tạo (vàng): "Để lại" (mặc định) hoặc "Nhập theo giá trị VND" trước Epic 16; "Thành Loại vàng" khi Epic 16 có, nhập lại cùng file ghi phần đã để lại.
  5. Nhóm và Tài khoản tiền với loại theo `TYPE`, thứ tự, Ẩn, Chuyển khoản tính như Chi, thẻ tín dụng/ghi nợ; số dư ban đầu 0, ô đối chiếu tuỳ chọn.
  6. Cả cây Danh mục, nhóm "Chưa dùng", Danh mục đã xoá còn dùng → ẩn; `'-4'` là điều chỉnh.
  7. Thu/Chi; cặp `'3'`/`'4'` → một Chuyển khoản (hai số tiền khi khác tiền tệ); phí → `fee_of`; `'-4'` và `'7'` → điều chỉnh (`'7'` "cần kiểm tra"); Tag; dòng lỗi; không số tiền/tên ra log.
  8. Cài đặt đề xuất, công tắc mặc định tắt; cài đặt không tương ứng liệt kê "Không nhập".
  9. Ghi bằng bộ máy Story 9.1, ID UUID v5 `(hid, "money_manager_backup", bảng, uid)`; nhập lại hoặc bản sao lưu mới hơn không trùng; cảnh báo khi đã nhập từ file Excel.
  10. Story 9.3: danh sách khai lại rút gọn. Story 9.4: Hoàn tác xoá mềm mọi bản ghi của lần nhập, đề xuất xoá phần tạo mới, liệt kê cài đặt đã áp.
  11. Test trên file giả (số dòng, cặp, phí, điều chỉnh, Tag, Số dư = tổng dòng, nhập hai lần, Hoàn tác) + `integration_test` có `takeScreenshot`.
  12. Vuong kiểm tay với file thật trên Emulator (không CI, không log), không gõ Số dư mà Số dư khớp; trả lời câu hỏi mở.

**Story 9.3 rút gọn còn** (khi nguồn là `.mmbak`): Kiểm lại Tính vào tổng; Trả góp đang chạy (chỉ khi file có Trả góp); Giao dịch định kỳ, Mẫu, Ngân sách, Ghi chú theo ngày (chỉ khi bảng tương ứng có dữ liệu — trong file thật đều rỗng); ảnh; Tài khoản tiền bằng đơn vị tự tạo đã để lại (khi có). Bỏ: cài đặt thẻ, Chuyển khoản tính như Chi.

### 4.5 Sprint status

`sprint-status.yaml`: thêm `9-5-nhập-file-sao-lưu-money-manager-mmbak: backlog` sau 9-4; `epic-9` đang là `in-progress` nên giữ nguyên; `epic-9-retrospective: optional` giữ nguyên; mọi trạng thái khác giữ nguyên.

### 4.6 File mới (không phải tài liệu kế hoạch)

- `docs/money-manager-backup-format.md` — định dạng, ý nghĩa cột, ánh xạ, câu hỏi mở.
- `tool/fixtures/make_money_manager_backup.py` — sinh file giả, Python chuẩn, seed cố định, chép DDL (chỉ schema) của file thật.
- `test/fixtures/money_manager/money_manager_backup_sample.mmbak` — 247 dòng Giao dịch, 12 Tài khoản tiền, 12 nhóm, 42 Danh mục, 3 tiền tệ, 2 Tag, 5 liên kết Tag, 20 cài đặt; schema giống hệt file thật (52 mục `sqlite_master`, `user_version` 19); đã kiểm bằng script: không giá trị chữ nào trùng file thật ngoài hằng định dạng của Money Manager, không số tiền/tỷ giá nào trùng, không mốc thời gian nào trùng.
- `.gitattributes`: `*.mmbak binary`.

## 5. Bàn giao

- **Phạm vi:** Moderate → PO (Vuong) duyệt giả định; Dev làm Story 9.5 qua `bmad-build` (hoặc `run_epic.sh` khi Vuong muốn).
- **Kiến trúc:** không cần Architect riêng; các điểm spine đã ghi, phiên bản `sqlite3` chốt trong story.
- **Tiêu chí thành công:** Vuong nhập file sao lưu thật vào một Hộ trên Emulator, **không gõ Số dư**, mọi Tài khoản tiền khớp Money Manager; danh sách khai lại chỉ còn các mục ở 4.4; không có dữ liệu thật nào trong repo, log hay báo lỗi.
- **Lưu ý cho Epic 16 (PR #73):** khi vào main, thêm vào Story 16.1/16.2 lựa chọn "Thành Loại vàng" ở xem trước file sao lưu (đơn vị và hệ số đổi, ví dụ 1 đơn vị Money Manager = 0,1 chỉ), và hướng dẫn "nhập lại cùng file để ghi phần đã để lại".

## 6. Giả định cần Vuong xác nhận

1. `ASSETS.ZDATA = '1'` là **ẩn** (có thể là "đã xoá") — 13 Tài khoản tiền: 6 chưa dùng, 7 dùng lần cuối năm 2023.
2. `ASSETS.ZDATA2` (luôn `'0'`) có thể là "Tính vào tổng"; tạm mặc định bật, xem trước cho sửa, Story 9.3 giữ mục "Kiểm lại".
3. `DO_TYPE '7'` (1 dòng, Danh mục Modified Bal., không có trong file Excel) là điều chỉnh tăng; đánh dấu "cần kiểm tra". Trên file thật, tính nó là `+` thì Tài khoản tiền đó về 0, không tính thì âm đúng bằng số tiền của nó.
4. Loại nhóm `TYPE` 6 = Top-Up/Prepaid (→ Ví điện tử) và 9 = Overdrafts (→ Thấu chi): hai nhóm này đã được đổi tên trong file thật.
5. Chuyển khoản khác tiền tệ: dòng `'4'` giữ số tiền theo tiền tệ phía nhận (file thật không có Chuyển khoản khác tiền tệ).
6. `TX_TAG` (rỗng trong file thật): `txUid` → Giao dịch, `objName` = `'INOUTCOME'`.
7. Mã cài đặt: `week_start_day` 1 = Chủ nhật, 2 = Thứ Hai; bảng mã `money_color`, `main_tab_first_view`.
8. Tiền tệ tự tạo trước Epic 16: mặc định "Để lại" để sau Epic 16 nhập lại cùng file là xong; "Nhập theo giá trị VND" chỉ là lựa chọn phụ.
9. Danh mục đã xoá ở Money Manager: còn Giao dịch → nhập thành Danh mục ẩn; không còn → không nhập. Danh mục và Tài khoản tiền chưa dùng mặc định có nhập.
10. Số dư ban đầu 0 cho mọi Tài khoản tiền tạo mới; ô "Số dư ở Money Manager" chỉ để đối chiếu.
11. Cài đặt Hộ từ file: đề xuất, mặc định tắt; Hoàn tác không tự đổi lại.
12. Nhập lại bản sao lưu mới hơn: thêm dòng mới, không cập nhật dòng đã sửa ở Money Manager.
13. Dòng `IS_DEL = 1` bị bỏ (file thật không có; Money Manager xoá hẳn dòng).
14. Chọn nguồn: radio ba hàng, nguồn `.mmbak` đầu tiên và "Khuyên dùng"; câu chữ tạm.
15. Không cấp số UX-DR mới cho phần xem trước `.mmbak` (PR #73 đang dùng dải UX-DR458–465); cấp khi PR #73 đã vào main nếu cần.
