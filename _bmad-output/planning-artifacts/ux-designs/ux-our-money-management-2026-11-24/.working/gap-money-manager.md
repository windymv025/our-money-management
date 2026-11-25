# So sánh tính năng: Money Manager (Realbyte, Android 4.13.3) và PRD OurMoney

Ngày: 2026-11-25. Nguồn:
- Mô tả trên Google Play: https://play.google.com/store/apps/details?id=com.realbyteapps.moneymanagerfree
- Help center, Android User Guide (70 bài, đọc đầy đủ các bài chính): https://help.realbyteapps.com/hc/en-us/categories/360003093993-Android-User-Guide
- So với `prds/prd-our-money-management-2026-11-24/prd.md` (FR-1…FR-49)

Chú thích: ✅ PRD đã có ở P1 · 🕒 PRD có nhưng để P2/P3 · ❌ PRD chưa có · ➖ cố ý không làm / đã có cách khác

## 1. Tài khoản tiền (Accounts)

| Tính năng Money Manager | PRD | Ghi chú |
|---|---|---|
| Tạo / sửa / ẩn / xoá tài khoản, số dư ban đầu | ✅ FR-7 | PRD chỉ "ẩn", chưa có "xoá" và "khôi phục tài khoản đã xoá" |
| **Nhóm tài khoản** (Account group), thu gọn / mở rộng nhóm | ❌ | MM nhóm theo Tiền mặt / Ngân hàng / Thẻ / Tiết kiệm… |
| **Sắp xếp thứ tự tài khoản** | ❌ | |
| **Không tính số dư vào tổng** (Include in totals), ví dụ tiền gửi kỳ hạn | ❌ | |
| Thẻ tín dụng: ngày chốt sao kê, ngày thanh toán, tài khoản trả, nút "Pay", dư nợ / số phải trả | 🕒 FR-9 (P2) | Nếu gia đình đang dùng thẻ tín dụng thì đây là thiếu hụt ở P1 |
| Thẻ ghi nợ gắn với tài khoản ngân hàng (tự trừ) | ❌ | Có thể coi là ví / tài khoản ngân hàng |
| Tiết kiệm, đầu tư, bảo hiểm, khoản vay, thấu chi, bất động sản (kế toán kép) | 🕒 FR-10 (P2) | PRD chỉ có vay, tiết kiệm, cho mượn / đi mượn; thiếu **đầu tư, bảo hiểm, bất động sản** |
| **"Chuyển khoản tính như chi"** (Transfer-as-expense) cho tiết kiệm / bảo hiểm / đầu tư / vay | ❌ | Mâu thuẫn với nguyên tắc "chuyển khoản nội bộ không bao giờ là Thu/Chi"; cần PM quyết |
| Xem chi tiết tài khoản theo Ngày / Tháng / Năm | ❌ | |
| Biểu đồ xu hướng tài sản (Asset graphs) | 🕒 FR-10 (P2) | |

## 2. Ghi giao dịch

| Tính năng Money Manager | PRD | Ghi chú |
|---|---|---|
| Thu / Chi / Chuyển khoản, ghi chú, ngày giờ | ✅ FR-14 | |
| **Phí chuyển khoản** (Fees): ghi kèm transfer, tính là chi từ tài khoản nguồn | ❌ | Rất hay gặp ở VN (phí rút tiền, phí liên ngân hàng) |
| **Số tiền âm trong khoản chi** (hoàn tiền, người khác trả lại phần của họ, cashback) | ❌ | MM khuyên ghi −25 vào cùng Danh mục |
| Đổi chiều From ⇄ To khi ghi chuyển khoản | ❌ | Chi tiết UX, sẽ đưa vào EXPERIENCE.md |
| Máy tính trong ô số tiền | ✅ FR-16 | |
| Bookmark (giao dịch hay dùng) | ✅ FR-16 Mẫu giao dịch | |
| **Sao chép giao dịch** (giữ ngày gốc hoặc lấy ngày hôm nay) | ❌ | |
| **Tự hoàn thành ghi chú** (Autocomplete), xoá được lịch sử | ❌ | |
| **Sửa hàng loạt**: chọn nhiều / chọn tất cả kết quả tìm kiếm, sửa ngày / ghi chú cùng lúc | ❌ | |
| Lặp định kỳ (Repeat) | ✅ FR-17 | Người dùng MM phàn nàn chỉ có chu kỳ cố định; PRD nên ghi rõ "mỗi N ngày/tuần/tháng" |
| Lặp: chọn hiện vào đúng ngày hay ngày 1 của tháng; xem trước các lần lặp sắp tới | ❌ | |
| **Trả góp** cho một khoản chi (n tháng, đã trả x/n, còn lại) | 🕒 FR-9 (P2, chỉ nhắc trả góp thẻ) | |
| Ảnh hoá đơn, nhiều ảnh, lưu ảnh | 🕒 FR-19 (P2) | |
| Tag, tìm theo Tag | ✅ FR-14, FR-25 | |
| Tiền tệ phụ, tỷ giá từng giao dịch | 🕒 FR-11 (P3) | |
| Nhập bằng bàn phím ngoài, màn ngang tablet | ➖ | Bản web trên máy tính đã thay thế |

## 3. Xem sổ và báo cáo

| Tính năng Money Manager | PRD | Ghi chú |
|---|---|---|
| Lịch tháng có Thu / Chi / Còn lại từng ngày | ✅ FR-25 | |
| **Xem theo Ngày / Tuần / Tháng / Tổng kết (Summary)**; tổng theo tuần; so sánh các tháng | ❌ | PRD chỉ có danh sách và lịch |
| **Ghi chú theo ngày (Memo / Note tab)**: ghi chú không phải giao dịch, tìm được, gán màu | ❌ | |
| Chọn màn mở đầu (Ngày hay Lịch) | ❌ | Nhỏ |
| **Carry-over**: số dư cuối tháng chuyển sang tháng sau trên màn giao dịch | ❌ | |
| Thống kê theo Danh mục (biểu đồ tròn), Thu và Chi | ✅ FR-24 | |
| **Thống kê dạng Xu hướng (Trend) nhiều tháng**, đổi loại khoảng thời gian (tuần / tháng / năm / tuỳ chọn) | 🕒 FR-27 (P3, có thể trả phí) | MM có miễn phí; nếu đang dùng thì là thiếu hụt |
| Kỳ tuỳ chỉnh: ngày bắt đầu tháng | ✅ FR-23 | |
| Kỳ tuỳ chỉnh: **ngày bắt đầu tuần** | ❌ | |
| Bộ lọc nhiều điều kiện, tìm kiếm | ✅ FR-25 | |
| Ngân sách theo Danh mục mỗi tháng, biểu đồ so thực chi | 🕒 FR-26 (P2) | MM có miễn phí |

## 4. Cài đặt, sao lưu, khác

| Tính năng Money Manager | PRD | Ghi chú |
|---|---|---|
| Mật mã (Passcode) | ✅ FR-2 | |
| **Nhắc ghi sổ hằng ngày** (Alarm) | ❌ | PRD chỉ nhắc Giao dịch định kỳ (FR-28, P2) |
| Đổi màu Thu / Chi; giao diện sáng / tối | ✅ sáng/tối (FR-25); ❌ đổi màu | Nhỏ |
| Ngôn ngữ | ✅ FR-43 | |
| Bật / tắt Danh mục con | ❌ | PRD luôn hai cấp |
| Chữ số thập phân cho tiền tệ | ➖ | VND không cần; xem lại khi có FR-11 |
| Sao lưu Google Drive tự động, sao lưu trên máy, gửi email, khôi phục | ➖ / 🕒 | OurMoney sao lưu ở máy chủ (NFR-9); xuất JSON (FR-31, P1); khôi phục FR-49 (P2) |
| **Xuất / xem file Excel** | 🕒 | P1 chỉ có CSV/JSON (FR-31); Excel ở FR-27 (P3) |
| **Nhập hàng loạt từ file Excel theo mẫu** (không chỉ file của MM) | ❌ | FR-30 chỉ nhập file xuất của Money Manager |
| Chuyển dữ liệu sang máy mới | ➖ | Đăng nhập là có dữ liệu |
| PC Manager qua Wi-Fi | ➖ FR-21 | Bản web làm tốt hơn |
| Widget ghi nhanh (3 kiểu), tuỳ chỉnh giao diện / độ trong suốt | 🕒 FR-22 (P2) | |
| Đồng bộ nhiều thiết bị | ➖ | MM **không có**; đây là lợi thế chính của OurMoney |

## 5. Tóm tắt

- **PRD chưa có ở giai đoạn nào (❌), mức ảnh hưởng cao:** phí chuyển khoản; số tiền âm để ghi hoàn tiền; nhóm tài khoản và loại khỏi tổng; sao chép giao dịch; xem theo Ngày / Tuần / Tháng / Tổng kết; ghi chú theo ngày; carry-over; nhắc ghi sổ hằng ngày; nhập Excel theo mẫu; "chuyển khoản tính như chi"; tài khoản đầu tư / bảo hiểm.
- **PRD chưa có, mức ảnh hưởng thấp hoặc chỉ là chi tiết UX:** autocomplete, sửa hàng loạt, đổi chiều From ⇄ To, lặp mỗi N, ngày bắt đầu tuần, bật / tắt Danh mục con, màu Thu / Chi, màn mở đầu.
- **PRD có nhưng để muộn hơn P1 (🕒), trong khi MM có miễn phí:** thẻ tín dụng, trả góp, ảnh hoá đơn, ngân sách, thống kê xu hướng, xuất Excel, widget, tài khoản tiết kiệm / vay. Chúng chỉ chặn SM-1 ("cả nhà bỏ hẳn MM sau 4 tuần") nếu gia đình đang thực sự dùng.
