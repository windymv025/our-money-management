# Sprint Change Proposal — Story 9.2 theo file xuất thật của Money Manager

- **Ngày:** 06/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm), "Sửa story 9.2 luôn"
- **Trạng thái:** đã duyệt; đã áp dụng vào PRD (FR-30), addendum §11 và epics.md (Story 9.2 và các ghi chú liên quan)
- **Phân loại:** Minor (sửa AC một story chưa làm; không đổi phạm vi, không thêm story, key trong `sprint-status.yaml` giữ nguyên)

## 1. Vấn đề

FR-30 và Story 9.2 được viết trước khi có file xuất thật, nên nội dung "được nhập" là giả định (`[ASSUMPTION: … cần file mẫu thật, §11]`). Ngày 06/12/2026 Vuong gửi file xuất Excel thật từ Money Manager Android 4.13.3 (6.225 dòng, 2022–2026). Định dạng và các điểm khác thường ghi ở `docs/money-manager-export-format.md`; file thật chỉ nằm trên máy dev (`local/`, không commit), bộ test dùng file giả `test/fixtures/money_manager/money_manager_export_sample.xlsx`.

File thật khác giả định ở các điểm sau:

| Giả định cũ | File thật |
|---|---|
| Có thông tin Tài khoản tiền (nhóm, tiền tệ, số dư ban đầu) | Chỉ có tên Tài khoản tiền; không có loại, nhóm, số dư ban đầu, Tính vào tổng; tiền tệ chỉ đoán được theo từng dòng |
| Chuyển khoản có dòng đi và dòng đến, cần ghép | Một dòng `Transfer-Out`, Tài khoản tiền đích ở cột Danh mục |
| Phí thành khoản Chi gắn kèm | Không có cột hay dòng phí |
| Chuyển khoản khác tiền tệ giữ số tiền hai phía | Chỉ có số tiền phía chuyển đi |
| Thu/Chi có thể âm | Mọi số tiền đều dương |
| Khoản Chi trả góp vào sổ đủ số tiền ở ngày mua | Không có dấu Trả góp |
| — | Điều chỉnh số dư xuất thành Danh mục `Modified Bal.` |

## 2. Thay đổi

- **Story 9.2:** viết lại AC theo file thật: đọc 12 cột theo vị trí và nhận diện qua dòng tiêu đề; mỗi `Transfer-Out` thành một Chuyển khoản; `Modified Bal.` thành Giao dịch điều chỉnh (FR-8); tỷ giá suy ra từ cột F ÷ cột L; bỏ yêu cầu ghép dòng, `fee_of`, số âm và Trả góp; xem trước cho Chủ hộ khai loại, nhóm, tiền tệ, Tính vào tổng của từng Tài khoản tiền và nhập Số dư đang thấy ở Money Manager để tính số dư ban đầu; dấu vân tay dòng gồm mọi cột cộng thứ tự trong nhóm dòng giống hệt; thêm bước kiểm tra tay với file thật trên máy dev.
- **FR-30 (PRD):** thay mục "Được nhập", thêm mục "File không có, khai trong bản xem trước"; cập nhật bảng rủi ro và tiêu chí chấp nhận.
- **Addendum §11, epics.md (bản sao FR-30, Q14, ghi chú kiến trúc, mục "Cần đầu vào thật", mô tả Epic 9):** ghi là đã có file mẫu thật và trỏ tới tài liệu định dạng.

## 3. Giả định mới cần xác nhận khi làm Story 9.2

- Cột Description nối vào ghi chú trên một dòng mới.
- Chuyển khoản giữa hai Tài khoản tiền khác tiền tệ lấy số tiền phía nhận theo tỷ giá suy ra và được đánh dấu "cần kiểm tra".
- Số dư ban đầu = Số dư Chủ hộ nhập từ Money Manager − Số dư tính được từ các dòng nhập; bỏ trống thì là 0.
- Dòng Thu vào Danh mục tự đặt cho tiền có sẵn (ví dụ "Tài sản có sẵn") vẫn là Thu, như ở Money Manager.
