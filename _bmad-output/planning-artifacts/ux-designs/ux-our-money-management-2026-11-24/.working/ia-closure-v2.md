# IA closure v2 — P1 (theo PRD cập nhật 2026-11-25)

Thay cho `.working/ia-closure.md` (bản 29 dòng, trước khi PRD thêm ngang bằng Money Manager).

**Nguồn:** `prds/prd-our-money-management-2026-11-24/prd.md` (final, 2026-11-25), `addendum.md` §10–§11, `.memlog.md`.
**Phạm vi P1 (§9.1):** FR-1…FR-17, FR-19, FR-20, FR-21, FR-22 (Android), FR-23…FR-26, FR-30, FR-31, FR-36, FR-43…FR-45, FR-50…FR-57; CR-1, CR-2 (tối thiểu), CR-3, CR-10. Ý "(áp dụng từ P2/P3)" bên trong một FR bị loại (ví dụ đánh dấu Thành viên trẻ em ở FR-4, giới hạn Gói ở FR-4/FR-6/FR-13).

**Khung nav đã chốt:**
- Mobile (Android + web điện thoại): bottom nav Home · Book · [+] · Reports · Household. Household tab = hub: Members & invites, Money accounts, Funds, Categories, Templates, Recurring, Trash, Settings (security/PIN, language, light/dark, Import, Export JSON, sign out, delete account). Export CSV ở Reports và Book.
- Desktop web: sidebar Home, Book, Reports, Money accounts, Funds, Categories, Household & members, Settings; Templates, Recurring, Trash nằm dưới Settings **hoặc** Household & members (chưa chốt bên nào). Household switcher ở đầu sidebar / header mobile.
- Home: Period card, nút ghi nhanh (Chi/Thu/Chuyển khoản nội bộ), hàng Mẫu giao dịch, Số dư Tài khoản tiền + tổng, Giao dịch gần đây, dòng "N Giao dịch chờ đồng bộ".

**Ký hiệu:**
- Vị trí: `M:` mobile, `D:` desktop; không ghi tiền tố khi giống nhau. `? cần quyết` = khung nav chưa cho chỗ hiển nhiên (xem §2). `(mục mới)` = thêm một dòng vào màn đã có chỗ trong khung (ví dụ thêm một cài đặt vào Settings).
- Hành trình: UJ-x = hành trình P1 đã kể; (a) điều chỉnh số dư FR-8, phần mở rộng UJ-3; (b) Lan tạo Quỹ riêng; (c) phần mở rộng UJ-1: Minh khai Tài khoản tiền/Quỹ/Mẫu giao dịch sau khi nhập; (d) Thành viên rời Hộ / chuyển quyền Chủ hộ / xoá tài khoản; `—` = không hành trình nào.
- Mock: mock-01 Home, mock-02 Quick add, mock-03 Book mobile, mock-04 Period report, mock-05 Book table desktop. `mock cần sửa` = mock có màn này nhưng trái PRD mới (chi tiết ở §4). `chưa` = chưa có mock.

## 1. Bảng khả năng P1

### 1.1 Đăng nhập, khoá app, pháp lý

| # | Nhu cầu (FR) | Bề mặt | Vị trí trong nav | Hành trình | Mock? |
|---|---|---|---|---|---|
| 1 | Đăng nhập Google hoặc email/mật khẩu; nhiều thiết bị cùng dữ liệu (FR-1) | Màn đăng nhập | lối vào (trước khung) | UJ-1 (Minh; Lan qua link mời) | chưa |
| 2 | Đồng ý xử lý dữ liệu lần đầu, nêu dữ liệu nhạy cảm, lưu bằng chứng (CR-1) | Màn đồng ý | lối vào, sau đăng nhập | UJ-1 | chưa |
| 3 | Link chính sách bảo mật tối thiểu tiếng Việt (CR-2) | Link trên màn đồng ý + chỗ xem lại trong app | màn đồng ý; chỗ xem lại: ? cần quyết | UJ-1 (chỉ màn đồng ý) | chưa |
| 4 | Rút lại đồng ý = yêu cầu xoá tài khoản, cùng màn xác nhận hai bước (CR-1, FR-31) | Lối vào luồng xoá tài khoản | ? cần quyết (cạnh Delete account hay mục riêng) | — | chưa |
| 5 | Đăng xuất; cảnh báo số Giao dịch chưa đồng bộ, chọn đồng bộ xong rồi đăng xuất hoặc huỷ (FR-1) | Hộp thoại đăng xuất | M: Household › Settings › Sign out; D: Settings | — | chưa |
| 6 | Bật khoá PIN / vân tay (web: PIN, WebAuthn nếu có), chọn thời gian hỏi lại (FR-2, FR-21) | Cài đặt bảo mật | M: Household › Settings › Security; D: Settings | — | chưa |
| 7 | Màn khoá: mở bằng PIN/sinh trắc; quên PIN → đăng nhập lại, giữ dữ liệu chưa đồng bộ (FR-2) | Màn khoá | hệ thống, phủ lên mọi màn | UJ-2 (mở khoá) | chưa |
| 8 | Ẩn nội dung tài chính ở màn đa nhiệm khi khoá bật (FR-2) | hành vi hệ thống | — | — | — |
| 9 | Màn bắt buộc cập nhật khi dưới phiên bản tối thiểu, không cho ghi (FR-36) | Màn chặn cập nhật | hệ thống | — | chưa |
| 10 | Trang xoá tài khoản công khai trên web, không cần cài app, khai báo ở Data safety (FR-31, CR-10) | Trang web công khai (đăng nhập → xoá) | ngoài khung app (URL công khai) | — | chưa |

### 1.2 Hộ và Thành viên

| # | Nhu cầu (FR) | Bề mặt | Vị trí trong nav | Hành trình | Mock? |
|---|---|---|---|---|---|
| 11 | Tạo Hộ: tên, ngày bắt đầu Kỳ, Tiền chính; Danh mục mặc định theo ngôn ngữ (FR-3, FR-11, FR-23, FR-44) | Luồng tạo Hộ | lối vào (lần đầu); tạo Hộ thứ hai: từ Household switcher | UJ-1 | chưa |
| 12 | Thuộc nhiều Hộ, chuyển Hộ, mỗi lúc xem một Hộ (FR-3) | Household switcher | M: header; D: đầu sidebar | — | có nút trên header mock-01…05, chưa có danh sách |
| 13 | Tạo Lời mời link/mã với Vai trò, gửi qua kênh bất kỳ, hạn 7 ngày, thu hồi Lời mời chưa dùng (FR-4) | Members & invites + tạo Lời mời | M: Household › Members & invites; D: Household & members | UJ-1 | chưa |
| 14 | Nhận Lời mời: link mở bản web, đăng nhập, vào Hộ, thấy Số dư ngay (FR-4, FR-21) | Màn nhận Lời mời | lối vào (deep link) | UJ-1 (cao trào) | chưa |
| 15 | Hướng dẫn "Thêm vào màn hình chính" cho bản web trên iPhone (addendum §10; điều kiện nhận nhắc FR-56) | Gợi ý cài PWA | ? cần quyết | UJ-1 (kết thúc: Lan ghim bản web) | chưa |
| 16 | Giao diện theo Vai trò: Người xem không có nút ghi; Người ghi không thấy nút quản lý Tài khoản tiền, Quỹ chung, Danh mục, Thành viên (FR-5) | xuyên suốt (ẩn nút, chip Vai trò) | mọi màn | UJ-1 (Lan là Người ghi) | chip Vai trò ở mock-01/02/04/05 |
| 17 | Đổi Vai trò, xoá Thành viên (FR-6) | Chi tiết Thành viên | M: Household › Members & invites › Thành viên; D: Household & members | (d) | chưa |
| 18 | Chuyển quyền Chủ hộ (FR-6) | Chi tiết Thành viên hoặc cài đặt Hộ | ? cần quyết | (d) | chưa |
| 19 | Rời Hộ; Chủ hộ phải chuyển quyền trước; còn 1 người thì rời = xoá Hộ (FR-6) | Hành động rời Hộ | ? cần quyết | (d) | chưa |
| 20 | Chủ hộ xoá cả Hộ (FR-31) | Hành động xoá Hộ | ? cần quyết | (d) một phần | chưa |

### 1.3 Tài khoản tiền (gồm Quỹ, thẻ, vay nợ, tài sản)

| # | Nhu cầu (FR) | Bề mặt | Vị trí trong nav | Hành trình | Mock? |
|---|---|---|---|---|---|
| 21 | Danh sách Tài khoản tiền theo nhóm, Số dư, tổng; mỗi người thu gọn/mở nhóm (FR-7) | Màn Money accounts | M: Household › Money accounts; D: Money accounts | UJ-1 (Lan thấy Số dư), (c) | chưa |
| 22 | Số dư Tài khoản tiền + tổng trên Home; tổng chỉ gồm Tài khoản tiền "Tính vào tổng", không gồm Quỹ riêng của người khác (FR-7, FR-10, FR-13) | Khối Money accounts trên Home | Home | UJ-2 (Số dư Quỹ cập nhật) | mock cần sửa (mock-01) |
| 23 | Tạo/sửa Tài khoản tiền: loại (tiền mặt, ngân hàng, thẻ ghi nợ, ví, Quỹ, thẻ tín dụng, thấu chi, vay, tiết kiệm, đầu tư, bảo hiểm, bất động sản, cho mượn/đi mượn), tiền tệ, số dư ban đầu, nhóm, Tính vào tổng (FR-7, FR-10, FR-11) | Form Tài khoản tiền | từ màn Money accounts | (c) | chưa |
| 24 | Thẻ ghi nợ gắn tài khoản ngân hàng liên kết (FR-7) | trường trong form Tài khoản tiền | từ màn Money accounts | — | chưa |
| 25 | Tạo, đổi tên nhóm; chuyển Tài khoản tiền giữa nhóm; sắp thứ tự Tài khoản tiền và nhóm (FR-7) | Chế độ sắp xếp / quản lý nhóm | trên màn Money accounts | — | chưa |
| 26 | Ẩn Tài khoản tiền (không hiện khi ghi mới) (FR-7) | hành động trong form | từ màn Money accounts | — | chưa |
| 27 | Xoá Tài khoản tiền: xác nhận nêu số Giao dịch bị ảnh hưởng và Tài khoản tiền có Chuyển khoản với nó (FR-7) | Hộp thoại xoá | từ form Tài khoản tiền | — | chưa |
| 28 | Danh sách "Tài khoản tiền đã xoá", khôi phục (FR-7) | Danh sách khôi phục | ? cần quyết | — | chưa |
| 29 | Chi tiết Tài khoản tiền theo ngày/tháng/năm: Giao dịch, tổng vào, tổng ra, Số dư cuối mỗi khoảng (FR-7) | Màn chi tiết Tài khoản tiền | từ Money accounts hoặc chạm Số dư trên Home | UJ-3 (mở thẻ tín dụng) | chưa (mock-05 là Book lọc theo Tài khoản tiền, không phải màn này) |
| 30 | Điều chỉnh số dư: nhập số dư thực tế → Giao dịch điều chỉnh bằng chênh lệch (FR-8); cũng dùng cập nhật giá trị bất động sản, đầu tư (FR-10) | Hành động trên chi tiết Tài khoản tiền | chi tiết Tài khoản tiền | (a) | chưa |
| 31 | Giao dịch điều chỉnh có nhãn riêng trong sổ; báo cáo có công tắc loại khỏi Thu/Chi (mặc định tắt) (FR-8) | Nhãn dòng trong Book; công tắc trong Reports | Book; Reports | (a); UJ-3 | công tắc có ở mock-04; nhãn dòng chưa |
| 32 | Cài đặt thẻ tín dụng: Tài khoản tiền thanh toán, ngày chốt sao kê, ngày thanh toán (FR-9) | trường trong form Tài khoản tiền (loại thẻ tín dụng) | từ màn Money accounts | (c) (phải khai lại sau khi nhập, FR-30) | chưa |
| 33 | Chi tiết thẻ: Dư nợ và Số phải trả của chu kỳ sao kê đã chốt gần nhất, gồm phần Trả góp đến hạn (FR-9, FR-53) | Chi tiết thẻ tín dụng | chi tiết Tài khoản tiền | UJ-3 | chưa |
| 34 | Nút Trả → Chuyển khoản nội bộ từ Tài khoản tiền thanh toán, điền sẵn số phải trả, sửa được; trả một phần, nhiều lần (FR-9) | Nút trên chi tiết thẻ → form Chuyển khoản | chi tiết thẻ | UJ-3 | chưa |
| 35 | Bật "Chuyển khoản tính như Chi" cho tiết kiệm, bảo hiểm, đầu tư, khoản vay (FR-50, FR-10) | công tắc trong form Tài khoản tiền | từ màn Money accounts | — (UJ-3 chỉ thấy kết quả trong báo cáo) | chưa |
| 36 | Biểu đồ tài sản ròng theo Kỳ: tài sản ròng, tổng tài sản, tổng nợ; theo quyền xem (FR-10, FR-13) | Biểu đồ tài sản ròng | ? cần quyết | — | chưa |
| 37 | Thêm Tiền tệ phụ, tỷ giá hiện hành, cập nhật mọi tỷ giá một lần (tự động/tay) (FR-11) | Cài đặt tiền tệ của Hộ | ? cần quyết | — | chưa |

### 1.4 Quỹ và Danh mục

| # | Nhu cầu (FR) | Bề mặt | Vị trí trong nav | Hành trình | Mock? |
|---|---|---|---|---|---|
| 38 | Danh sách Quỹ: Quỹ chung + Quỹ riêng của chính mình, Số dư (FR-13) | Màn Funds (= Tài khoản tiền loại Quỹ) | M: Household › Funds; D: Funds — theo khung cũ; PRD nay coi Quỹ là loại Tài khoản tiền nên có/không mục riêng: ? cần quyết (§2-B) | (c), (b) | chưa |
| 39 | Tạo, sửa Quỹ chung (Chủ hộ) (FR-13, FR-7) | Form Tài khoản tiền, loại Quỹ, phạm vi Chung | từ Funds hoặc Money accounts | (c) | chưa |
| 40 | Tạo, sửa Quỹ riêng của mình (Chủ hộ, Người ghi) (FR-13) | Form Tài khoản tiền, loại Quỹ, phạm vi Riêng | từ Funds hoặc Money accounts | (b) | chưa |
| 41 | Lưu trữ / bỏ lưu trữ Quỹ (FR-13) | hành động trong form Quỹ | từ Funds | — | chưa |
| 42 | Nạp, rút, chuyển giữa Quỹ = Chuyển khoản nội bộ (FR-13, FR-14) | form Chuyển khoản nội bộ | [+] / nút Chuyển khoản trên Home | UJ-3 (nạp 5 triệu vào "Quỹ chi tiêu nhà") | chưa |
| 43 | Ghi Chuyển khoản vào Quỹ riêng của người khác: đích hiện "Quỹ riêng" của người đó, không tên, không Số dư (FR-13) | bộ chọn Tài khoản tiền đích | form Chuyển khoản | — | chưa |
| 44 | Riêng tư Quỹ riêng ở mọi nơi: người khác chỉ thấy Chuyển khoản vào/ra mang nhãn "Quỹ riêng"; Thu/Chi bên trong bị ẩn hoàn toàn (FR-13) | xuyên suốt (Book, Reports, Home, export, Lịch sử sửa, widget) | mọi màn | (b) | mock cần sửa (mock-03, mock-05) |
| 45 | Ghi chú trên báo cáo/tổng: con số không gồm Quỹ riêng của người khác (FR-13, §11 rủi ro) | dòng chú thích | Reports; tổng của Book; Period card Home | UJ-3 | mock cần sửa (mock-04) |
| 46 | Danh mục Thu/Chi hai cấp: tạo, sửa, ẩn, sắp xếp (FR-12) | Màn Categories | M: Household › Categories; D: Categories | — (UJ-1 chỉ ánh xạ khi nhập) | chưa |
| 47 | Bật/tắt Danh mục con, cài đặt của Hộ (FR-12) | công tắc | ? cần quyết | — | chưa |

### 1.5 Ghi Giao dịch

| # | Nhu cầu (FR) | Bề mặt | Vị trí trong nav | Hành trình | Mock? |
|---|---|---|---|---|---|
| 48 | Form Thu/Chi: số tiền, ngày giờ, Tài khoản tiền (có thể là Quỹ), Danh mục, ghi chú, Tag; không có trường Quỹ (FR-14, FR-13) | Form Giao dịch | [+]; nút Chi/Thu trên Home | UJ-2 (qua Mẫu), UJ-3 | mock cần sửa (mock-02, biến thể từ Mẫu) |
| 49 | Ô số tiền tự tính `+ − × ÷`, đơn vị đồng, hiện số đã hiểu trước khi lưu, dấu phân cách theo ngôn ngữ, số chữ số theo tiền tệ (FR-16, FR-45, FR-11) | ô số tiền + bàn phím | form Giao dịch | UJ-2 | mock-02 |
| 50 | Số tiền âm cho hoàn tiền/cashback, cùng Danh mục (FR-14) | ô số tiền | form Giao dịch | — | mock cần sửa (mock-02 không gõ được dấu âm đầu) |
| 51 | Form Chuyển khoản nội bộ: nguồn, đích, số tiền, phí tuỳ chọn, ghi chú, Tag, ngày giờ, đổi chiều ⇄ một chạm, không Danh mục (FR-14) | Form Giao dịch, tab Chuyển khoản | [+]; nút Chuyển khoản trên Home | UJ-3 (phí 3.300đ) | mock cần sửa (mock-02 có tab nhưng không phí, không ⇄) |
| 52 | Chuyển khoản khác tiền tệ: số tiền nguồn, tỷ giá, số tiền đích, sửa một cái thì cái kia tính lại (FR-11) | trường điều kiện trong form Chuyển khoản | form Giao dịch | — | chưa |
| 53 | Thu/Chi bằng Tiền tệ phụ: tỷ giá điền sẵn, sửa được cho riêng Giao dịch (FR-11) | trường điều kiện trong form | form Giao dịch | — | chưa |
| 54 | Trả góp n tháng khi Chi bằng thẻ tín dụng (FR-53) | trường điều kiện trong form (Tài khoản tiền = thẻ tín dụng) | form Giao dịch | — | chưa |
| 55 | Theo dõi Trả góp: đã trả x/n, còn lại, tổng (FR-53) | khối trên chi tiết thẻ / chi tiết Giao dịch | chi tiết thẻ; chi tiết Giao dịch | UJ-3 (tủ lạnh 3/6) | chưa |
| 56 | Sửa hoặc dừng Trả góp (tất toán sớm) (FR-53) | hành động | ? cần quyết | — | chưa |
| 57 | Đính kèm nhiều ảnh (chụp/chọn), xem, lưu ảnh về máy; ảnh offline tải lên sau (FR-19) | trường ảnh trong form; trình xem ảnh | form + chi tiết Giao dịch | — | chưa |
| 58 | Chi tiết Giao dịch; sửa, xoá (xoá mềm) (FR-14) | Màn chi tiết Giao dịch | chạm dòng ở Book / Home | UJ-2 (ngoại lệ: cùng sửa) | chưa |
| 59 | Lịch sử sửa: ai, lúc nào, trước/sau; giữ bản thua khi xung đột offline (FR-15) | mục Lịch sử trong chi tiết Giao dịch | chi tiết Giao dịch | UJ-2 (ngoại lệ) | chưa |
| 60 | Sao chép Giao dịch, giữ ngày gốc hoặc lấy hôm nay, mở form để sửa (FR-51) | hành động trên chi tiết Giao dịch | chi tiết Giao dịch | — | chưa |
| 61 | Sửa hàng loạt: chọn nhiều hoặc chọn tất cả kết quả lọc; đổi ngày, ghi chú, Tài khoản tiền, Danh mục, Tag, hoặc xoá; xác nhận nêu số đổi/bỏ qua (FR-52) | Chế độ chọn trong Book | Book (mobile + bảng desktop) | — | chưa |
| 62 | Thùng rác: Giao dịch đã xoá, khôi phục trong 30 ngày (FR-14) | Màn Trash | M: Household › Trash; D: Settings hoặc Household & members (chưa chốt) | — | chưa |
| 63 | Quản lý Mẫu giao dịch Thu/Chi/Chuyển khoản: tạo, sửa, xoá (FR-16) | Màn Templates + form Mẫu | M: Household › Templates (và "Edit" ở hàng Mẫu trên Home); D: Settings hoặc Household & members (chưa chốt) | (c) | chưa |
| 64 | Ghi từ Mẫu ≤ 3 thao tác từ lúc mở app, cả Android lẫn web điện thoại (FR-16, FR-21) | Hàng Mẫu trên Home → Quick add | Home | UJ-2 | mock cần sửa (mock-01, mock-02) |
| 65 | Tự hoàn thành ghi chú từ ghi chú đã dùng (FR-16) | gợi ý dưới ô ghi chú | form Giao dịch | — | chưa |
| 66 | Xoá lịch sử gợi ý ghi chú, theo từng Người dùng (FR-16) | một dòng cài đặt | M: Household › Settings (mục mới); D: Settings | — | chưa |
| 67 | Giao dịch định kỳ Thu/Chi/Chuyển khoản, mỗi N ngày/tuần/tháng/năm, chọn hiện đúng ngày hay từ đầu Kỳ (FR-17) | Màn Recurring + form | M: Household › Recurring; D: Settings hoặc Household & members (chưa chốt) | UJ-5 | chưa |
| 68 | Sửa hoặc bỏ qua một lần lặp, không đổi cả chuỗi (FR-17) | hành động trên lần lặp | Recurring (và/hoặc dòng tương lai trong Book) | UJ-5 (bỏ tháng 6) | chưa |
| 69 | Danh sách các lần lặp sắp tới (FR-17) | danh sách | Recurring | UJ-5 (gián tiếp) | chưa |

### 1.6 Đồng bộ, đa nền tảng, widget

| # | Nhu cầu (FR) | Bề mặt | Vị trí trong nav | Hành trình | Mock? |
|---|---|---|---|---|---|
| 70 | Ghi offline; dải báo "Offline · sẽ đồng bộ" (FR-20) | dải trạng thái | mọi màn | UJ-2 | mock-02 |
| 71 | Dấu "chờ đồng bộ" từng Giao dịch (chỉ trên máy người ghi); dòng "N Giao dịch chờ đồng bộ" trên Home; D: trạng thái đồng bộ cuối sidebar (FR-20) | nhãn dòng + dòng tóm tắt | Home; Book; sidebar desktop | UJ-2 | mock-01, mock-03, mock-05 |
| 72 | Cảnh báo khi còn Giao dịch chưa đồng bộ lâu trên web iPhone (Safari có thể xoá dữ liệu sau 7 ngày) (addendum §10) | mức cảnh báo nâng cao của dòng chờ đồng bộ | ? cần quyết | — | chưa |
| 73 | Bản web desktop: Book dạng bảng, lọc nhiều điều kiện, đối chiếu (FR-21) | Book table | D: Book | UJ-3 | mock cần sửa (mock-05) |
| 74 | Bản web điện thoại một cột, cài PWA, dùng offline sau lần mở đầu (FR-21) | toàn bộ khung mobile | mọi màn | UJ-1, UJ-2 | mock-01…04 |
| 75 | Widget ghi nhanh Android: nút Thu, Chi, Chuyển khoản mở thẳng form; tuỳ chọn hiện Mẫu (FR-22) | Widget màn hình chính Android | ngoài app (launcher) | — | chưa |
| 76 | Widget tổng: Thu, Chi, Còn lại Kỳ hiện tại; ẩn số khi khoá app bật; theo Vai trò và Quỹ riêng (FR-22) | Widget màn hình chính Android | ngoài app (launcher) | — | chưa |
| 77 | Chỉnh độ trong suốt widget (FR-22) | cài đặt widget | ? cần quyết | — | chưa |

### 1.7 Xem sổ, báo cáo, Ngân sách

| # | Nhu cầu (FR) | Bề mặt | Vị trí trong nav | Hành trình | Mock? |
|---|---|---|---|---|---|
| 78 | Period card: Kỳ, ngày N/M, Thu, Chi, Còn lại (FR-23, FR-25) | Period card | Home | UJ-2 (mở app) | mock cần sửa (mock-01) |
| 79 | Ngày bắt đầu Kỳ (1–28) và ngày đầu tuần, cài đặt của Hộ; đổi thì tính lại mọi Kỳ (FR-23) | cài đặt Hộ | lúc tạo Hộ: luồng tạo Hộ; đổi sau: ? cần quyết | UJ-1 (chọn ngày 5 lúc tạo Hộ) | chưa |
| 80 | Cách xem Ngày: nhóm theo ngày, Thu/Chi mỗi ngày (FR-25) | Book › Ngày | Book | UJ-3 (mobile tương đương) | mock-03 ("List") |
| 81 | Cách xem Lịch: Thu, Chi, Còn lại từng ngày (FR-25) | Book › Lịch | Book | — | mock-03 chỉ có nút chuyển, chưa có màn |
| 82 | Cách xem Tuần, Tháng (mỗi "tháng" = một Kỳ), Tổng kết (Thu/Chi/Còn lại, chi theo Tài khoản tiền, tình hình Ngân sách) (FR-25) | Book › Tuần / Tháng / Tổng kết | Book | — | mock cần sửa (mock-03 chỉ có List/Calendar) |
| 83 | Tổng Thu, Chi, Còn lại của khoảng đang xem; Chuyển khoản không tính trừ ngoại lệ FR-50; quy về Tiền chính (FR-25, FR-11) | dòng tổng | Book (mọi cách xem) | UJ-3 | mock cần sửa (mock-03, mock-05) |
| 84 | Tìm theo ghi chú (cả Ghi chú theo ngày); lọc nhiều điều kiện: Tài khoản tiền (nhiều, hoặc theo loại — mọi Quỹ), Danh mục, Người tạo, Tag, khoảng thời gian; tổng của kết quả (FR-25) | thanh tìm + chip lọc | Book (mobile + bảng desktop) | UJ-3 | mock cần sửa (mock-03, mock-05: còn chip Fund, thiếu Tag) |
| 85 | Màn mở đầu của sổ (Ngày hoặc Lịch), theo Người dùng (FR-25) | cài đặt hiển thị | ? cần quyết | — | chưa |
| 86 | Giao diện sáng/tối (FR-25) | cài đặt | M: Household › Settings; D: Settings | — | chưa |
| 87 | Màu Thu và Chi theo Người dùng (FR-25) | cài đặt hiển thị | M: Household › Settings (mục mới, cạnh sáng/tối); D: Settings | — | chưa |
| 88 | Carry-over: cài đặt của Hộ, mặc định tắt (FR-54) | công tắc cài đặt Hộ | ? cần quyết | — | chưa |
| 89 | Dòng chuyển số dư đầu Kỳ ở cách xem Ngày, Lịch, Tổng kết khi bật (FR-54) | dòng đặc biệt đầu Kỳ | Book | — | chưa |
| 90 | Ghi chú theo ngày: tạo, sửa, xoá, màu; hiện ở Ngày và Lịch (FR-55) | dòng ghi chú trong ngày + form | Book (Ngày, Lịch) | — | chưa |
| 91 | Danh sách riêng các Ghi chú theo ngày (FR-55) | danh sách | ? cần quyết | — | chưa |
| 92 | Báo cáo theo Kỳ: Thu, Chi, chênh lệch theo Danh mục, Tài khoản tiền, Quỹ, Người tạo (FR-24) | Period report | Reports | UJ-3, UJ-5 (tháng 6 không có học phí) | mock cần sửa (mock-04) |
| 93 | Loại khoảng: tuần, tháng (Kỳ), năm, tuỳ chọn (FR-24) | bộ chọn khoảng | Reports | — | mock cần sửa (mock-04 chỉ có Kỳ) |
| 94 | Xu hướng nhiều khoảng: Thu, Chi qua nhiều khoảng; chạm Danh mục → xu hướng của Danh mục đó (FR-24) | biểu đồ xu hướng | Reports (màn con hay tab: chưa rõ) | — | chưa |
| 95 | Chuyển khoản tính như Chi hiện thành dòng riêng mang tên Tài khoản tiền đích trong báo cáo theo Danh mục, thuộc Tài khoản tiền nguồn trong báo cáo theo Tài khoản tiền (FR-50, FR-24) | dòng trong breakdown | Reports | UJ-3 (bảo hiểm) | mock cần sửa (mock-04) |
| 96 | Báo cáo theo Quỹ: Thu, Chi từng Quỹ + tiền nạp, rút (FR-24, FR-13) | tab Fund | Reports | UJ-3 | mock cần sửa (mock-04, tab Fund theo mô hình cũ) |
| 97 | Đặt Ngân sách theo Danh mục mỗi Kỳ, sao từ Kỳ trước (FR-26) | màn đặt Ngân sách | ? cần quyết | — | chưa |
| 98 | Biểu đồ Ngân sách so với thực chi, theo quyền xem (FR-26) | biểu đồ | Reports (theo UJ-3) và Book › Tổng kết (theo FR-25); chỗ trong Reports: ? cần quyết | UJ-3 | chưa |
| 99 | Nhắc ghi sổ hằng ngày: bật, giờ, theo thiết bị; web cần quyền thông báo; chạm mở form ghi (FR-56) | cài đặt nhắc + thông báo | M: Household › Settings (mục mới); D: Settings | — | chưa |

### 1.8 Nhập, xuất, xoá tài khoản, ngôn ngữ

| # | Nhu cầu (FR) | Bề mặt | Vị trí trong nav | Hành trình | Mock? |
|---|---|---|---|---|---|
| 100 | Nhập file Money Manager: xem trước, số dòng hợp lệ, dòng lỗi kèm lý do, ánh xạ Danh mục/Tài khoản tiền (kể cả thành Quỹ chung), chống trùng (FR-30) | Trình nhập | M: Household › Settings › Import; D: Settings | UJ-1 | chưa |
| 101 | Danh sách việc cần khai lại sau khi nhập (thẻ, Tính vào tổng, Chuyển khoản tính như Chi, Trả góp, định kỳ, Ngân sách, Ghi chú theo ngày, ảnh, Mẫu) (FR-30) | màn kết thúc nhập (+ chỗ xem lại sau: chưa rõ) | cuối trình nhập | UJ-1 → (c) | chưa |
| 102 | Tải file Excel mẫu, nhập hàng loạt có xem trước, ánh xạ, chống trùng (FR-57) | Trình nhập, nguồn "Excel theo mẫu" | M: Household › Settings › Import; D: Settings | — | chưa |
| 103 | Xuất CSV, toàn bộ hoặc khoảng thời gian, theo quyền xem (FR-31) | Export | Reports; Book | UJ-3 (xuất CSV) | mock-04 (nút), mock-05 (nút) |
| 104 | Xuất Excel cùng bộ cột với file mẫu nhập (FR-31, FR-57) | Export | ? cần quyết | — | chưa |
| 105 | Xuất JSON (tên trường cố định, có phiên bản) (FR-31, CR-3) | Export | M: Household › Settings › Export JSON; D: Settings | — | chưa |
| 106 | Xoá tài khoản trong app ≤ 3 chạm từ màn chính, hai bước, nêu dữ liệu giữ lại và thời hạn, chọn Chủ hộ mới (FR-31, CR-10) | Luồng xoá tài khoản | M: Household › Settings › Delete account (3 chạm); D: Settings | (d) | chưa |
| 107 | Chọn Ngôn ngữ giao diện; mặc định theo thiết bị; đồng bộ theo Người dùng (FR-43) | cài đặt | M: Household › Settings › Language; D: Settings | — | chưa |
| 108 | Dữ liệu người dùng không dịch; định dạng số tiền, ngày theo ngôn ngữ (FR-44, FR-45) | quy tắc hiển thị | mọi màn | — | — |

## 2. Vị trí chưa quyết

Mỗi nhóm nêu 2–3 chỗ đặt có thể, lấy từ cách PRD mô tả. Không khuyến nghị.

**A. Cài đặt của Hộ** — ngày bắt đầu Kỳ và ngày đầu tuần (FR-23, #79), Carry-over (FR-54, #88), bật/tắt Danh mục con (FR-12, #47), Tiền tệ phụ và tỷ giá (FR-11, #37). PRD gọi chung là "cài đặt của Hộ" (FR-12, FR-23, FR-54; addendum §11), khác cài đặt theo Người dùng. Settings trong khung hiện chỉ chứa cài đặt theo Người dùng.
1. Một mục "Household settings" riêng trong hub Household / Household & members.
2. Một phần "Hộ" bên trong Settings, tách khỏi phần cá nhân.
3. Đặt theo ngữ cảnh: Kỳ và tuần ở bộ chọn Kỳ của Reports, Danh mục con ở Categories, tiền tệ ở Money accounts, Carry-over ở Book.

**B. Funds tách riêng hay nằm trong Money accounts** (#38–#41). PRD: Quỹ là một loại Tài khoản tiền, mặc định thuộc nhóm "Quỹ" (FR-13), có mọi tính năng của Tài khoản tiền; báo cáo vẫn có breakdown "theo Quỹ" (FR-24); lọc "mọi Quỹ" là lọc theo loại Tài khoản tiền (FR-25).
1. Giữ mục Funds riêng (mobile hub + sidebar) như một cách xem lọc các Tài khoản tiền loại Quỹ.
2. Bỏ mục Funds; Quỹ là nhóm "Quỹ" trong màn Money accounts.
3. Money accounts có phân đoạn (Tất cả / Quỹ) thay cho mục riêng.

**C. Biểu đồ tài sản ròng** (FR-10, #36).
1. Phần đầu hoặc tab của màn Money accounts (gần Số dư và tổng).
2. Một loại báo cáo trong Reports.
3. Thẻ trên Home.

**D. Ngân sách: chỗ đặt và chỗ xem chính** (FR-26, #97–#98). PRD: Chủ hộ đặt theo Danh mục mỗi Kỳ; UJ-3 so Ngân sách trong báo cáo; FR-25 đặt "tình hình Ngân sách" trong cách xem Tổng kết.
1. Trong Reports (một tab hoặc màn con Ngân sách, đặt và xem cùng chỗ).
2. Book › Tổng kết để xem, và một màn đặt Ngân sách mở từ đó.
3. Mục "Budgets" mới trong hub Household / sidebar, hoặc hạn mức đặt ngay trên từng Danh mục ở Categories.

**E. Danh sách riêng của Ghi chú theo ngày** (FR-55, #91).
1. Thêm một cách xem "Ghi chú" trong bộ chuyển cách xem của Book.
2. Lối vào từ menu phụ của Book.
3. Một mục trong hub Household.

**F. Xuất Excel** (FR-31, #104). Khung đã chốt CSV ở Reports và Book, JSON ở Settings; Excel chưa có chỗ.
1. Cạnh CSV ở Reports và Book (một nút Export chọn định dạng và khoảng thời gian).
2. Cạnh Export JSON trong Settings.
3. Cả hai chỗ.

**G. Danh sách "Tài khoản tiền đã xoá"** (FR-7, #28). Khôi phục không giới hạn thời gian, khác Trash của Giao dịch (30 ngày).
1. Lối vào ở cuối màn Money accounts.
2. Một mục trong Trash, cạnh Giao dịch đã xoá.
3. Một mục trong Settings.

**H. Vòng đời Hộ và Thành viên** — chuyển quyền Chủ hộ (#18), rời Hộ (#19), xoá Hộ (#20) (FR-6, FR-31).
1. Members & invites: chuyển quyền trên chi tiết Thành viên; "Rời Hộ" và "Xoá Hộ" cuối màn.
2. Settings, cạnh Sign out và Delete account.
3. Màn cài đặt Hộ (nếu nhóm A chọn phương án 1).

**I. Cài đặt hiển thị theo Người dùng chưa có chỗ** — màn mở đầu của sổ (FR-25, #85), độ trong suốt widget (FR-22, #77). (Màu Thu/Chi, xoá gợi ý ghi chú, nhắc ghi sổ đã xếp vào Settings là mục mới.)
1. Settings, cạnh sáng/tối.
2. Tại chỗ: Book nhớ cách xem chọn gần nhất làm màn mở đầu; độ trong suốt chỉnh trong màn cấu hình widget của Android lúc đặt widget.

**J. Pháp lý trong app** — chỗ xem lại chính sách bảo mật (CR-2, #3), rút lại đồng ý (CR-1, #4).
1. Settings › mục "Giới thiệu / Pháp lý".
2. Settings › Account, cạnh Delete account (vì rút đồng ý dùng cùng luồng xoá).
3. Chỉ trên màn đồng ý và website công khai, không có chỗ riêng trong app.

**K. Bản web trên iPhone** — hướng dẫn "Thêm vào màn hình chính" (#15) và cảnh báo dữ liệu chưa đồng bộ lâu (#72) (addendum §10; FR-32 làm quen là P2).
1. Gợi ý một lần ngay sau khi nhận Lời mời / đăng nhập trên Safari iPhone.
2. Dải nhắc trên Home cho tới khi đã cài; cảnh báo nâng cấp từ dòng "chờ đồng bộ" của Home.
3. Trong Settings, gắn với cài đặt nhắc ghi sổ (vì trên iPhone nhắc chỉ chạy khi đã thêm vào màn hình chính).

**L. Desktop: Templates, Recurring, Trash** (#62, #63, #67). Khung đã ghi "dưới Settings hoặc Household & members".
1. Dưới Settings.
2. Dưới Household & members.
3. Thành mục sidebar riêng (như hub mobile).

**M. Sửa / dừng Trả góp** (FR-53, #56). UJ-3 xem Trả góp trên chi tiết thẻ.
1. Trên chi tiết thẻ tín dụng (danh sách Trả góp đang chạy).
2. Trên chi tiết Giao dịch Chi gốc.
3. Cả hai, cùng một hành động.

## 3. Bề mặt P1 không hành trình nào tới

Cách chia: "luồng chính" là khả năng PRD nêu trong danh sách ngang bằng Money Manager ở §9.1 (trừ các "tính năng nhỏ" §9.1 tự gọi tên), trong danh sách "Validates" của SM-1, hoặc là cổng phát hành Google Play (CR-10). Còn lại là "kiểu cài đặt".

### 3.1 Có lẽ ổn khi chỉ ghi trong spine (kiểu cài đặt)
- Đăng xuất + cảnh báo chưa đồng bộ (#5); cài đặt khoá app (#6); ẩn ở màn đa nhiệm (#8); màn bắt buộc cập nhật (#9).
- Chỗ xem lại chính sách bảo mật, rút lại đồng ý (#3, #4).
- Household switcher (#12).
- Sắp xếp, nhóm, ẩn, xoá, khôi phục Tài khoản tiền (#25–#28) — các mục này có ở addendum §11 nhưng không có trong danh sách §9.1.
- Lưu trữ Quỹ (#41).
- Quản lý Danh mục, bật/tắt Danh mục con (#46, #47); ngày đầu tuần (#79, phần đổi sau khi tạo Hộ).
- Thùng rác (#62).
- Tính năng nhỏ §9.1 gọi tên: màu Thu/Chi (#87), màn mở đầu (#85), độ trong suốt widget (#77), xoá gợi ý ghi chú (#66). Cùng nhóm: sáng/tối (#86), ngôn ngữ (#107), Xuất JSON (#105).
- Hướng dẫn cài PWA và cảnh báo chưa đồng bộ lâu (#15 một phần, #72) — có rủi ro ở §11 (người dùng iPhone) nhưng PRD xếp là gợi ý.

### 3.2 Luồng chính chưa có hành trình
- **Trả góp — ghi khoản mua trả góp** (#54) và sửa/dừng (#56): SM-1 validates FR-53; UJ-3 chỉ thấy khoản đã có (3/6).
- **Nhập Excel theo mẫu** (#102): SM-1 validates FR-57; §9.1 "nhập/xuất Excel".
- **Xuất Excel** (#104): §9.1.
- **Bật Chuyển khoản tính như Chi** (#35): SM-1 validates FR-50; UJ-3 chỉ thấy kết quả. (Hành trình (c) có thể phủ nếu mở rộng, vì FR-30 liệt kê nó trong việc phải khai lại.)
- **Đa tiền tệ**: Tiền tệ phụ và tỷ giá (#37), Thu/Chi bằng Tiền tệ phụ (#53), Chuyển khoản khác tiền tệ (#52): §9.1; rủi ro §11 (FR-11 chưa kiểm tra trên MM).
- **Số tiền âm / hoàn tiền** (#50): §9.1; SM-1 validates FR-14.
- **Sao chép** (#60) và **sửa hàng loạt** (#61): §9.1.
- **Cách xem Lịch, Tuần, Tháng, Tổng kết** (#81, #82): §9.1; rủi ro §11 (FR-25).
- **Carry-over** (#88, #89): §9.1; rủi ro §11 (FR-54).
- **Ghi chú theo ngày** (#90, #91): §9.1.
- **Xu hướng nhiều khoảng** và loại khoảng tuần/năm/tuỳ chọn (#93, #94): §9.1.
- **Đặt Ngân sách** (#97): §9.1 (UJ-3 chỉ xem so sánh).
- **Ảnh hoá đơn** (#57): §9.1.
- **Nhắc ghi sổ hằng ngày** (#99): §9.1; rủi ro §11 (iPhone).
- **Widget Android** ghi nhanh và tổng (#75, #76): §9.1; SM-6 validates FR-22.
- **Vay nợ, tài sản, thấu chi, bất động sản, đầu tư, bảo hiểm** (#23 phần FR-10) và **biểu đồ tài sản ròng** (#36): §9.1; rủi ro §11 (FR-10).
- **Thẻ ghi nợ gắn tài khoản liên kết** (#24) và **Tính vào tổng** (#23 phần FR-7): §9.1; rủi ro §11 (FR-7).
- **Tự hoàn thành ghi chú** (#65): có trong addendum §11; không nằm trong "tính năng nhỏ" §9.1 (chỉ phần xoá gợi ý nằm ở đó).
- **Ghi Chuyển khoản vào Quỹ riêng của người khác** (#43): quyết định chủ sản phẩm giải Q15; rủi ro §11 về báo cáo khác nhau theo người xem. (Hành trình (b) có thể phủ nếu Minh nạp vào Quỹ riêng của Lan.)
- **Trang xoá tài khoản công khai trên web** (#10): cổng phát hành Google Play (CR-10, §9.1). (d) chỉ phủ đường trong app.

Chú thích: cài đặt thẻ tín dụng (#32), Mẫu giao dịch (#63), Quỹ chung (#39) và Quỹ riêng (#40) chỉ có hành trình đang chờ (c)/(b); điều chỉnh số dư (#30) chờ (a); vòng đời Thành viên (#17–#20) và xoá tài khoản (#106) chờ (d). Chúng không nằm ở danh sách trên vì đã có hành trình được yêu cầu.

## 4. Mỗi mock phải đổi gì

**mock-01 Home (mobile)** — 4 thay đổi
- Khối Money accounts: thêm Quỹ như Tài khoản tiền (ví dụ Quỹ chung "Household spending" = "Quỹ chi tiêu nhà"; Quỹ riêng của Lan chỉ khi người xem là Lan), hiện theo nhóm (FR-7); tổng chỉ cộng Tài khoản tiền "Tính vào tổng", thẻ tín dụng/khoản nợ tính âm, không gồm Quỹ riêng của người khác (FR-7, FR-10, FR-13).
- Hàng Mẫu: Mẫu "Groceries" điền sẵn Tài khoản tiền "Household spending" (UJ-2), không phải MoMo; dòng phụ của Mẫu không còn khái niệm Quỹ riêng biệt.
- Period card: "Net" → "Còn lại" (FR-25); chú thích "Internal transfers excluded" thêm ngoại lệ Chuyển khoản tính như Chi (FR-50); khi Carry-over bật thì Còn lại gồm phần chuyển sang (FR-54).
- Thêm chú thích tổng không gồm Quỹ riêng của người khác (FR-13), cùng cách ghi với Reports.

**mock-02 Quick add from Template (mobile)** — 6 thay đổi
- Bỏ trường "Fund"; Tài khoản tiền = "Household spending" (Quỹ chung) thay cho MoMo (UJ-2, FR-13, FR-16). Bộ chọn Tài khoản tiền liệt kê Quỹ cùng các Tài khoản tiền khác, theo nhóm.
- Bàn phím và bộ tính phải cho gõ số âm (dấu − ở đầu) để ghi hoàn tiền; hiện rõ số âm đã hiểu (FR-14). Bộ tính hiện trả 0 khi biểu thức bắt đầu bằng toán tử.
- Thêm ô ảnh (nhiều ảnh, thu gọn như Tag) (FR-19).
- Ô ghi chú có gợi ý tự hoàn thành (FR-16).
- Tab Internal transfer cần trạng thái riêng: nguồn, đích, nút đổi chiều ⇄, phí tuỳ chọn, không Danh mục; khi khác tiền tệ thêm tỷ giá và số tiền đích (FR-14, FR-11).
- Trường điều kiện: Trả góp n tháng khi Tài khoản tiền là thẻ tín dụng (FR-53); tỷ giá khi Tài khoản tiền là Tiền tệ phụ (FR-11). Giữ thu gọn để không làm dài luồng ghi (SM-6, nguyên tắc 5).

**mock-03 Book (mobile)** — 8 thay đổi
- Bỏ chip "Fund: All"; chip Tài khoản tiền chọn được nhiều Tài khoản tiền hoặc theo loại (ví dụ mọi Quỹ) (FR-25, FR-13).
- Thêm lọc Tag và khoảng thời gian (FR-25).
- Bỏ dòng "Personal care › Wellness · Private fund · Monthly yoga pass · Created by Lan" trên Techcombank: Thu/Chi trong Quỹ riêng của người khác bị ẩn hoàn toàn, và một Giao dịch không thể vừa thuộc Techcombank vừa thuộc Quỹ riêng. Nếu cần minh hoạ, thay bằng Chuyển khoản Techcombank → "Quỹ riêng" (không tên) (FR-13).
- Bỏ nhãn "Household spending" trên dòng học phí (nhãn Quỹ kiểu cũ); dòng thuộc Techcombank thì Tài khoản tiền là Techcombank (FR-13).
- Bộ chuyển cách xem: List/Calendar → Ngày, Lịch, Tuần, Tháng, Tổng kết (FR-25).
- Ở cách xem Ngày/Lịch: chỗ cho Ghi chú theo ngày (FR-55) và dòng Carry-over đầu Kỳ khi Hộ bật (FR-54).
- Dòng tổng: "Net change" → "Còn lại"; chú thích thêm ngoại lệ FR-50 và "không gồm Quỹ riêng của người khác" (FR-13).
- Thêm chế độ chọn nhiều / chọn tất cả kết quả để sửa hàng loạt (FR-52), và nút Export (khung đã chốt Export CSV ở Book; mock chưa có).

**mock-04 Period report (mobile)** — 7 thay đổi
- Tab Fund: là breakdown các Tài khoản tiền loại Quỹ — Thu, Chi từng Quỹ và tiền nạp, rút (không tính Thu/Chi) (FR-24, FR-13). Bỏ dòng gộp "Private fund" theo quyết định cũ trong memlog: nay Thu/Chi trong Quỹ riêng của người khác bị ẩn hoàn toàn khỏi báo cáo.
- Breakdown theo Danh mục: thêm dòng riêng cho Chuyển khoản tính như Chi, mang tên Tài khoản tiền đích (ví dụ bảo hiểm) (FR-50); chú thích "Internal transfers are not counted" thêm ngoại lệ này.
- Thêm chú thích con số không gồm Quỹ riêng của người khác (FR-13).
- Bộ chọn khoảng: thêm tuần, năm, tuỳ chọn bên cạnh Kỳ (FR-24).
- Thêm xu hướng nhiều khoảng và lối vào xu hướng của một Danh mục khi chạm Danh mục (FR-24).
- Thêm Ngân sách so với thực chi (UJ-3, FR-26), tuỳ kết quả nhóm D.
- Export: CSV → chọn định dạng (Excel/CSV) và khoảng thời gian (FR-31), tuỳ kết quả nhóm F.

**mock-05 Book table (desktop, UJ-3)** — 7 thay đổi
- Bỏ cột "Fund" và chip lọc "Fund"; chip Tài khoản tiền chọn nhiều/theo loại (FR-13, FR-25).
- Bỏ dòng Thu "Client milestone payment" mang nhãn "Private fund" trên Techcombank (trái FR-13 như mock-03); nếu cần, thay bằng Chuyển khoản vào/ra "Quỹ riêng".
- Bỏ nhãn "Emergency fund" và "Household spending" trên các dòng Thu/Chi của Techcombank (nhãn Quỹ kiểu cũ).
- Chuyển khoản 2.000.000đ vừa ghi phải có phí 3.300đ (UJ-3, FR-14): phí là một khoản Chi của Techcombank gắn với Chuyển khoản; tính lại thẻ tóm tắt (Expense, Closing balance) và dòng tổng.
- Thẻ tóm tắt và dòng tổng: thêm ngoại lệ Chuyển khoản tính như Chi (FR-50); "Net" → "Còn lại".
- Thêm cột chọn / chọn tất cả kết quả để sửa hàng loạt (FR-52), lọc Tag và khoảng thời gian (FR-25); Export CSV → chọn định dạng (FR-31, nhóm F).
- Sidebar: mục "Funds" tuỳ kết quả nhóm B; Templates, Recurring, Trash tuỳ nhóm L.

Ngoài các thay đổi trên, UJ-3 còn các bước chưa có mock nào: chi tiết thẻ tín dụng + nút Trả (#33, #34), nạp Quỹ (#42), Ngân sách so với thực chi (#98), và hành trình (a) điều chỉnh số dư (#30).
