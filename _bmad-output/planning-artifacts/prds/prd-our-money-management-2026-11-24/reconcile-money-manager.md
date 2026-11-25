# Đối chiếu đầu vào: gap-money-manager.md → prd.md + addendum.md

Ngày: 25/11/2026. Nguồn: [gap-money-manager.md](../../ux-designs/ux-our-money-management-2026-11-24/.working/gap-money-manager.md) (50 dòng tính năng, §1–§4). Quyết định áp dụng: `.memlog.md` từ dòng "Update run started (2026-11-25): Money Manager parity" (dòng 46–60):
- mọi tính năng Money Manager (MM) trong file gap phải có ở P1;
- khi xung đột thì theo MM;
- xu hướng nhiều khoảng và xuất Excel là Miễn phí;
- Chuyển khoản nội bộ không có Danh mục và không gắn Quỹ;
- Chuyển khoản tính như Chi là ngoại lệ có chủ đích;
- P1 phát hành một lần khi đủ (dòng 60).

Các dòng ➖ (cố ý làm khác) chỉ được tính là "có" khi PRD hoặc addendum nêu cách thay thế.

Cách xác định giai đoạn: FR không ghi giai đoạn thuộc P1 (PRD §0). Danh sách P1 ở §9.1 gồm FR-1…FR-17, FR-19…FR-26, FR-30, FR-31, FR-36, FR-43…FR-45, FR-50…FR-57.

**Tổng: 50 dòng.**

| Trạng thái | Số dòng |
| --- | --- |
| Có, đúng P1 (kể cả ➖ đã nêu cách thay thế) | 45 |
| Có nhưng sai giai đoạn | 0 |
| Có một phần | 4 |
| Thiếu | 1 |

Ngoài ra có 1 điểm PRD không khớp với quyết định trong memlog, cùng một số chỗ PRD mô tả khác MM (§6).

## 1. Tài khoản tiền

| # | Tính năng MM | Trạng thái | Vị trí PRD | Ghi chú |
| --- | --- | --- | --- | --- |
| 1.1 | Tạo / sửa / ẩn / xoá, số dư ban đầu (kể cả xoá và khôi phục) | Có — P1 | FR-7 (Ẩn; Xoá và khôi phục) | Hành vi Giao dịch của Tài khoản tiền đã xoá còn `[ASSUMPTION: kiểm tra trên máy đang dùng MM]` |
| 1.2 | Nhóm tài khoản, thu gọn / mở rộng | Có — P1 | FR-7 (Nhóm) | Thu gọn / mở rộng theo từng Người dùng |
| 1.3 | Sắp xếp thứ tự tài khoản | Có — P1 | FR-7 (Thứ tự) | |
| 1.4 | Không tính vào tổng | Có — P1 | FR-7 (Tính vào tổng), FR-10 | |
| 1.5 | Thẻ tín dụng: ngày chốt sao kê, ngày thanh toán, tài khoản trả, nút Pay, dư nợ / số phải trả | Có — P1 (trước là P2) | FR-9 | Có thêm trả sớm, trả một phần và Trả góp trên thẻ (FR-53) |
| 1.6 | Thẻ ghi nợ gắn với tài khoản ngân hàng (tự trừ) | **Thiếu** | — | Không có ở PRD hay addendum. File gap gợi ý "coi là ví / tài khoản ngân hàng", nhưng PRD không ghi cách thay thế đó. FR-7 chỉ liệt kê tiền mặt, ngân hàng, ví điện tử, thẻ tín dụng và các loại ở FR-10. Theo quyết định "mọi tính năng vào P1", PRD cần chọn một trong hai: thêm loại thẻ ghi nợ trừ thẳng vào Tài khoản tiền ngân hàng, hoặc ghi rõ ở FR-7 rằng thẻ ghi nợ được ghi như Tài khoản tiền ngân hàng của nó |
| 1.7 | Tiết kiệm, đầu tư, bảo hiểm, khoản vay, **thấu chi, bất động sản** (kế toán kép) | **Một phần** — P1 | FR-10, §3 (Tài khoản tiền), addendum §5 / §11 | Đã có: khoản vay, tiết kiệm, đầu tư, bảo hiểm, cho mượn / đi mượn. **Thiếu thấu chi và bất động sản** (hay loại "tài sản khác"). Không chỗ nào giải thích vì sao bỏ. Danh sách loại ở addendum §5 (`loan`, `savings`, `investment`, `insurance`, `receivable`) cũng không có hai loại này |
| 1.8 | Chuyển khoản tính như Chi | Có — P1 | FR-50; §3 (Chuyển khoản nội bộ); FR-14, FR-24, FR-25 | Ngoại lệ có chủ đích, khớp quyết định. Cách hiện trong báo cáo còn `[ASSUMPTION]` (khớp memlog) |
| 1.9 | Xem chi tiết tài khoản theo Ngày / Tháng / Năm | Có — P1 | FR-7 (Chi tiết Tài khoản tiền) | |
| 1.10 | Biểu đồ xu hướng tài sản | Có — P1 (trước là P2) | FR-10 | Cách tính tài sản ròng là `[ASSUMPTION]` |

## 2. Ghi giao dịch

| # | Tính năng MM | Trạng thái | Vị trí PRD | Ghi chú |
| --- | --- | --- | --- | --- |
| 2.1 | Thu / Chi / Chuyển khoản, ghi chú, ngày giờ | Có — P1 | FR-14 | |
| 2.2 | Phí chuyển khoản (là Chi từ tài khoản nguồn) | Có — P1 | FR-14 (Phí chuyển khoản), FR-7, FR-24 | Danh mục "Phí" là `[ASSUMPTION]` |
| 2.3 | Số tiền âm cho hoàn tiền / cashback | Có — P1 | FR-14, FR-24, FR-26 | |
| 2.4 | Đổi chiều From ⇄ To | Có — P1 | FR-14 | |
| 2.5 | Máy tính trong ô số tiền | Có — P1 | FR-16 | |
| 2.6 | Bookmark | Có — P1 | FR-16 (Mẫu giao dịch) | |
| 2.7 | Sao chép giao dịch (giữ ngày gốc / lấy hôm nay) | Có — P1 | FR-51 | |
| 2.8 | Tự hoàn thành ghi chú, xoá được lịch sử | Có — P1 | FR-16 | Phạm vi gợi ý và cách đặt lại là `[ASSUMPTION]` |
| 2.9 | Sửa hàng loạt: chọn nhiều / chọn tất cả kết quả tìm, sửa ngày / ghi chú | Có — P1 | FR-52, FR-25 | PRD mở rộng hơn MM (xem §6, D3) |
| 2.10 | Lặp định kỳ, mỗi N | Có — P1 | FR-17 | Mỗi N ngày / tuần / tháng / năm |
| 2.11 | Lặp: hiện đúng ngày hay từ ngày 1 của tháng; xem trước các lần sắp tới | Có — P1 | FR-17 | Cách tính vào Số dư còn `[ASSUMPTION: kiểm tra MM]` |
| 2.12 | Trả góp (n tháng, đã trả x/n, còn lại) | Có — P1 (trước là P2) | FR-53, FR-9 | Cách ghi nhận vào báo cáo còn `[ASSUMPTION: kiểm tra MM]` (xem §6, D4) |
| 2.13 | Ảnh hoá đơn, nhiều ảnh, lưu ảnh | Có — P1 (trước là P2) | FR-19 | |
| 2.14 | Tag, tìm theo Tag | Có — P1 | FR-14, FR-25 | |
| 2.15 | Tiền tệ phụ, tỷ giá từng giao dịch | Có — P1 (trước là P3), Miễn phí | FR-11, §5 | Có thêm cập nhật mọi tỷ giá cùng lúc |
| 2.16 | ➖ Bàn phím ngoài, màn ngang tablet | **Một phần** | FR-21 (bố cục màn hình rộng trên máy tính) | File gap ghi "bản web trên máy tính đã thay thế", nhưng PRD và danh sách "Không chép" ở addendum §11 không nói vậy. Chỉ cần một câu, ví dụ ở addendum §11: "nhập bằng bàn phím và màn hình rộng thay bằng bản web, FR-21". Có thể thêm phím tắt hoặc tab khi ghi trên bản web máy tính. Ưu tiên thấp |

## 3. Xem sổ và báo cáo

| # | Tính năng MM | Trạng thái | Vị trí PRD | Ghi chú |
| --- | --- | --- | --- | --- |
| 3.1 | Lịch tháng có Thu / Chi / Còn lại từng ngày | Có — P1 | FR-25 (Lịch) | |
| 3.2 | Xem theo Ngày / Tuần / Tháng / Tổng kết; tổng theo tuần; so các tháng | Có — P1 | FR-25 | |
| 3.3 | Ghi chú theo ngày: không phải giao dịch, tìm được, có màu | Có — P1 | FR-55, §3, FR-25, FR-31 | Cần kiểm tra lại cách MM làm (xem §6, D6) |
| 3.4 | Chọn màn mở đầu (Ngày hay Lịch) | Có — P1 | FR-25 | Theo từng Người dùng, `[ASSUMPTION]` |
| 3.5 | Carry-over | Có — P1 | FR-54 | Cài đặt của Hộ, mặc định tắt |
| 3.6 | Thống kê theo Danh mục (biểu đồ tròn), Thu và Chi | Có — P1 | FR-24 | PRD không ghi loại biểu đồ; để UX chốt |
| 3.7 | Xu hướng nhiều tháng, đổi loại khoảng (tuần / tháng / năm / tuỳ chọn) | Có — P1 (trước là P3), Miễn phí | FR-24, §5; FR-27 đã bỏ phần này | Khớp quyết định |
| 3.8 | Kỳ tuỳ chỉnh: ngày bắt đầu tháng | Có — P1 | FR-23 | |
| 3.9 | Ngày bắt đầu tuần | Có — P1 | FR-23, FR-45 | Là cài đặt của Hộ (xem §6, D2) |
| 3.10 | Bộ lọc nhiều điều kiện, tìm kiếm | Có — P1 | FR-25 | |
| 3.11 | Ngân sách theo Danh mục mỗi tháng, biểu đồ so với thực chi | Có — P1 (trước là P2), Miễn phí | FR-26, §5 | |

## 4. Cài đặt, sao lưu, khác

| # | Tính năng MM | Trạng thái | Vị trí PRD | Ghi chú |
| --- | --- | --- | --- | --- |
| 4.1 | Mật mã | Có — P1 | FR-2 | |
| 4.2 | Nhắc ghi sổ hằng ngày | **Một phần** — P1 trên Android | FR-56, FR-21, NFR-3, addendum §10 | Android: đủ. **Bản web (cách người lớn dùng iPhone ghi sổ ở P1): chưa chốt.** Addendum §10 ghi "Cần kiến trúc chốt có làm nhắc cho bản web ở P1 hay không". Theo SM-1 và quyết định "mọi tính năng vào P1", người dùng iPhone có thể mất tính năng đang dùng trên MM iOS. PRD cần nói rõ nhắc qua Web Push có ở P1 hay không, hay chấp nhận thiếu |
| 4.3 | Đổi màu Thu / Chi; sáng / tối | Có — P1 | FR-25 | Màu Thu / Chi theo từng Người dùng, `[ASSUMPTION]` |
| 4.4 | Ngôn ngữ | Có — P1 | FR-43 | Chỉ tiếng Việt và tiếng Anh (cố ý) |
| 4.5 | Bật / tắt Danh mục con | Có — P1 | FR-12 | Là cài đặt của Hộ (xem §6, D1) |
| 4.6 | ➖ Chữ số thập phân cho tiền tệ | **Một phần** | FR-45; addendum §3 ("đơn vị nhỏ nhất kèm mã tiền tệ") | Lý do ➖ trong file gap là "VND không cần; xem lại khi có FR-11". **FR-11 nay đã ở P1**, nên Tiền tệ phụ như USD hay EUR có phần thập phân ngay từ P1. FR-45 chỉ quy định ô nhập cho tiền **không** có phần thập phân. Không chỗ nào nói số chữ số thập phân lấy theo tiền tệ hay do người dùng chọn (MM cho chọn), cũng không nói cách nhập và hiển thị số lẻ. Nên thêm một gạch đầu dòng vào FR-11 hoặc FR-45 |
| 4.7 | ➖ Sao lưu Google Drive, trên máy, email, khôi phục | Có — đã nêu cách thay thế | §1.1 nguyên tắc 5, NFR-9, FR-31 (P1), FR-49 (P2), addendum §11 | Khôi phục từ file (FR-49) ở P2. Ở P1, khôi phục chỉ dựa vào sao lưu máy chủ (NFR-9). Chấp nhận được vì đây là dòng ➖ |
| 4.8 | Xuất / xem file Excel | Có — P1 (trước là P3), Miễn phí | FR-31, §5, FR-27 | Phần "xem file Excel trong app" của MM không có; chỉ có xuất. Ưu tiên thấp |
| 4.9 | Nhập hàng loạt từ file Excel theo mẫu | Có — P1 | FR-57, FR-43 | |
| 4.10 | ➖ Chuyển dữ liệu sang máy mới | Có — đã nêu cách thay thế | FR-1 (nhiều thiết bị thấy cùng dữ liệu), addendum §11 | |
| 4.11 | ➖ PC Manager qua Wi-Fi | Có — đã nêu cách thay thế | FR-21 ("khác PC Manager của Money Manager"), addendum §11 | |
| 4.12 | Widget ghi nhanh (3 kiểu), độ trong suốt | Có — P1 trên Android (trước là P2) | FR-22, addendum §10 | 3 kiểu widget giao UX chốt, `[ASSUMPTION]`. Bản web không có widget (đã ghi rõ); iOS từ P3 |
| 4.13 | ➖ Đồng bộ nhiều thiết bị (MM không có) | Có | §1.1 nguyên tắc 4, FR-20, NFR-2 | Không phải khoảng trống |

## 5. Khoảng trống chính, xếp theo mức ưu tiên

1. **Thẻ ghi nợ (1.6), Thiếu.** PRD không có chỗ nào nói tới. Nên sửa ở FR-7: thêm loại thẻ ghi nợ trừ vào Tài khoản tiền ngân hàng, hoặc nói rõ cách thay thế.
2. **Nhắc ghi sổ trên bản web ở P1 (4.2), Một phần.** Còn để kiến trúc chốt (addendum §10). Ảnh hưởng tới người lớn dùng iPhone và tới SM-1. Nên sửa ở FR-56, FR-21 và addendum §10.
3. **Chữ số thập phân (4.6), Một phần.** Lý do ➖ không còn đúng vì FR-11 đã lên P1. Nên sửa ở FR-11 hoặc FR-45.
4. **Thấu chi và bất động sản (1.7), Một phần.** FR-10 và addendum §5 thiếu hai loại này mà không giải thích.
5. **Bàn phím ngoài / tablet (2.16), Một phần.** Chỉ thiếu câu nêu cách thay thế. Nên thêm vào addendum §11, danh sách "Không chép".

## 6. Chỗ PRD mô tả khác Money Manager hoặc khác quyết định

- **D1. Bật / tắt Danh mục con (FR-12)** là cài đặt của Hộ; ở MM đây là cài đặt của app trên từng máy. Lệch có lý do (giữ dữ liệu Hộ nhất quán) và có gắn `[ASSUMPTION]`. Nhưng theo quy tắc MM ở §0, PRD nên ghi đây là ngoại lệ có chủ đích.
- **D2. Ngày đầu tuần (FR-23)** là cài đặt của Hộ, mặc định Thứ Hai; ở MM đây là cài đặt của app. Cũng lệch có lý do (mọi người thấy cùng tổng theo tuần). Phần lý do đã ghi; nên ghi thêm đây là lệch có chủ đích so với MM.
- **D3. Sửa hàng loạt (FR-52)** cho sửa thêm Tài khoản tiền, Danh mục, Quỹ, Tag và xoá hàng loạt. File gap chỉ nói ngày và ghi chú. Không mâu thuẫn, vì đây là phần mở rộng có `[ASSUMPTION]`. Nếu muốn bám đúng MM thì cần kiểm tra MM cho sửa những trường nào.
- **D4. Trả góp (FR-53)** áp cho mọi khoản Chi, và báo cáo chia đều khoản tiền ra n tháng. Cả hai còn `[ASSUMPTION: kiểm tra MM]`. Nếu MM ghi cả khoản vào tháng mua, hoặc chỉ cho trả góp trên thẻ tín dụng, thì FR-53 và FR-9 phải sửa. Đã nằm trong danh sách cần kiểm tra ở §11.
- **D5. Các chỗ còn chờ kiểm tra trên máy đang dùng MM:** FR-7 (Giao dịch của tài khoản đã xoá), FR-17, FR-50 (chuyển ra; cách hiện trong báo cáo), FR-53, FR-54. Đã liệt kê đủ ở §11, dòng rủi ro MM. Không lệch, chỉ chưa xác nhận.
- **D6. Ghi chú theo ngày (FR-55).** File gap mô tả là "Memo / Note tab". Chưa kiểm chứng trong lần đối chiếu này: ở MM, tab "Note" trong phần Thống kê có thể là bảng **gộp Giao dịch theo nội dung ghi chú** (tổng tiền theo từng ghi chú), khác với ghi chú tự do theo ngày. Nên kiểm tra trên máy; nếu đúng là vậy, PRD đang thiếu báo cáo gộp theo ghi chú (FR-24).
- **D7. Không khớp quyết định trong memlog.** Memlog dòng 60 chốt "P1 phát hành cho gia đình một lần khi đủ, không chia bản" và ghi rằng quyết định này thay `[ASSUMPTION]` chia nhiều bản ở §11. Nhưng PRD vẫn còn câu cũ ở hai chỗ:
  - §11, dòng rủi ro "Phạm vi P1 lớn hơn nhiều…": "Phát hành P1 thành nhiều bản trên kênh thử nghiệm… `[ASSUMPTION]`";
  - §13, mục Lộ trình: "§11 — Phát hành P1 thành nhiều bản trên kênh thử nghiệm…".

  Cần sửa cả hai chỗ: cách giảm rủi ro mới, và ghi đã chấp nhận rủi ro với nguyên tắc 1.

## 7. Đã kiểm tra, khớp

- Mọi FR đã chuyển giai đoạn theo memlog (FR-9, FR-10, FR-11, FR-19, FR-22 Android, FR-26; phần xu hướng của FR-27 sang FR-24 và phần Excel sang FR-31) đều đã bỏ nhãn P2/P3 và có trong danh sách §9.1.
- FR-27 nay chỉ còn so sánh Kỳ theo Danh mục, PDF và Ngân sách nâng cao (P3).
- Chuyển khoản nội bộ không có Danh mục và không gắn Quỹ: thống nhất ở §3, FR-13, FR-14, FR-50, FR-52 và addendum §11.
- Ngoại lệ Chuyển khoản tính như Chi đã lan tới §3, FR-14, FR-24, FR-25, FR-26.
- Bảng §5 và các gạch đầu dòng cuối §5 ghi Miễn phí cho xu hướng, Excel, Ngân sách và đa tiền tệ.
- SM-1 giữ nguyên.
- Quy tắc riêng tư Quỹ riêng (FR-13) đã mở rộng tới widget, sao chép, sửa hàng loạt, Excel và nhắc ghi sổ.
