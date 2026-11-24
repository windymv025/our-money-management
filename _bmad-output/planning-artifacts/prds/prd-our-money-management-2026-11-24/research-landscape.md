# Bối cảnh thị trường & pháp lý — Research digest

_Ngày: 2026-11-24. Nguồn chủ yếu là trang App Store VN, trang giá chính thức, bài phân tích của EY/KPMG/ITIF và blog nhà cung cấp. Giá App Store thay đổi theo thời điểm, cần kiểm lại trước khi chốt. Bài so sánh của MoMo do chính MoMo viết, nên có thể thiên vị._

## 1. Đối thủ

### Tại Việt Nam

| App | Định vị | Chia sẻ / hộ gia đình | Tự động nhập | Giá (VND) | Quảng cáo |
|---|---|---|---|---|---|
| **Money Lover** | Sổ thu chi cá nhân lâu năm, đa quốc gia, ~27N đánh giá iOS VN (4.7★) | Nhiều ví theo mục đích; bài so sánh của MoMo ghi có "ví chung" nhưng hạn chế về nhóm | **Ví liên kết** đồng bộ ngân hàng (VCB, TCB, ACB…) bán theo thuê bao; **v8.93.0 (11/2026): "Thêm giao dịch từ thông báo biến động số dư… ngân hàng, ví điện tử"**; AI chat/voice (8.90, 8.88) | Premium trọn đời 599.000đ (giảm còn 299.000đ); Ví liên kết 39–49k/tháng, 349–449k/năm; Budget Plus 59k/tháng | Có quảng cáo, Premium bỏ quảng cáo |
| **Sổ Thu Chi MISA** (MoneyKeeper) | Sổ thu chi gia đình, thương hiệu kế toán | **Nhiều người cùng ghi vào một sổ**, "chia sẻ không giới hạn" | Liên kết ngân hàng; gói **"Biến động số dư ngân hàng" 49.000đ** bán riêng; quét hoá đơn, AI phân loại | Premium 49k/tháng, **215k/năm**, 799k trọn đời; theme 199k | **Mới thêm quảng cáo cho người dùng free** (v96.2) |
| **MoMo – Quản lý chi tiêu + Quỹ** | Tiện ích miễn phí trong siêu app ví | **Quỹ**: chủ quỹ + tối đa 3 phó quỹ (chi ≤5tr/tháng), thành viên xin rút phải được duyệt, người ngoài MoMo vẫn góp được | Tự ghi + AI phân loại **chỉ giao dịch MoMo**; giao dịch ngoài phải nhập tay | Miễn phí | Hệ sinh thái MoMo |
| **Timo** (và các ngân hàng số) | Theo dõi chi tiêu gắn với tài khoản ngân hàng | Không | Tự động, nhưng chỉ trong ngân hàng đó | Miễn phí (cần tài khoản) | — |
| **Money Manager (Realbyte)** | Sổ kế toán kép, nhập tay, mạnh về báo cáo | Không thấy tính năng chia sẻ | Không; có sửa dữ liệu trên PC qua Wi‑Fi | Bản Classic 149–199k (mua một lần); gỡ quảng cáo 39k; Sync ~19,99 USD/năm | Có quảng cáo ở bản free |
| **Money Tracker** (indie, Android) | Sổ thu chi, chỉ lưu bản nháp | — | "Smart Notification Entry" (Premium, chỉ Android): thông báo → nháp → người dùng xác nhận; không đăng nhập ngân hàng | Premium | — |

### Quốc tế (đối chiếu)

| App | Chia sẻ hộ gia đình | Tự động nhập | Giá |
|---|---|---|---|
| **Spendee** | **Ví chia sẻ** có từ gói Plus | Kết nối ngân hàng (~9.000 ngân hàng) + ví điện tử ở gói Premium | Plus 3,99 USD/tháng – 27,99 USD/năm; Premium 7,99 USD/tháng – 44,99 USD/năm (giá thay đổi theo quốc gia) |
| **Monarch** | Thêm partner không tốn thêm phí, mỗi người có login riêng, chung một dashboard | Aggregator (Plaid…) | Core 99,99 USD/năm hoặc 14,99 USD/tháng; Plus 199,99 USD/năm |
| **YNAB** | Một gói dùng chung cho tối đa 5–6 người, tuỳ nguồn | Kết nối ngân hàng | 109 USD/năm hoặc 14,99 USD/tháng |
| **Honeydue** | Dành cho cặp đôi; có thể chia sẻ số dư nhưng giấu từng giao dịch | Kết nối ngân hàng | Miễn phí, premium tuỳ chọn |

**Nhận xét:** Ở VN, chia sẻ sổ đã có (MISA, Money Lover, Quỹ MoMo). Cái còn thiếu là **phân quyền thành viên rõ ràng, đồng bộ thời gian thực và chuyển khoản nội bộ giữa ngân hàng và ví** trong một app độc lập với ngân hàng. MoMo có phân quyền nhưng chỉ cho tiền nằm trong MoMo. Monarch và YNAB cho thấy mô hình **"một gói cho cả hộ, partner miễn phí"** là chuẩn quốc tế.

## 2. Đọc thông báo biến động số dư và chính sách nền tảng

**Đối thủ ở VN đang làm gì**
- Money Lover: ví liên kết trả phí (API/aggregator) và từ 11/2026 thêm tạo giao dịch từ thông báo biến động số dư → **tính năng khác biệt này không còn độc quyền**.
- MISA: bán "Biến động số dư ngân hàng" như add‑on 49k.
- Money Tracker: đọc thông báo bằng NotificationListener, nguyên tắc "không ghi sổ trước khi người dùng xác nhận", có blacklist theo app. Trên iOS không có cách tương đương (chỉ nhập tay, giọng nói hoặc ảnh hoá đơn).

**Ràng buộc kỹ thuật và chính sách**
- **Google Play:** trong các bài chính sách hiện hành và bản preview về "Permissions and APIs that Access Sensitive Information" (thay đổi 2027 cho Location, Contacts, Local Network, AppFunctions), tôi **không thấy form khai báo riêng cho NotificationListenerService**. Tuy vậy **User Data policy** vẫn áp dụng:
  - Khi thu thập dữ liệu ngoài kỳ vọng của người dùng (chạy nền) phải có **Prominent Disclosure** hiển thị trong app, không chỉ nằm trong privacy policy.
  - **Đồng ý bằng hành động chủ động** ngay sau disclosure; thoát màn hình hoặc bấm back không tính là đồng ý.
  - Không được công khai dữ liệu tài chính.
  - Mục Data safety phải chính xác.
  - Nên chuẩn bị video minh hoạ disclosure, phòng khi bị review.
- **Android 15+:** thông báo bị coi là nhạy cảm (OTP/2FA) sẽ bị **ẩn nội dung** với listener bên thứ ba ("Sensitive notification content hidden"). Quyền `RECEIVE_SENSITIVE_NOTIFICATIONS` chỉ cấp cho app hệ thống hoặc app có role. Thông báo biến động số dư thường không chứa OTP, nhưng **nếu ngân hàng gộp OTP vào cùng thông báo thì sẽ mất dữ liệu**. Parser cần chịu được trường hợp này.
- **Định dạng thông báo đổi liên tục** theo từng ngân hàng hoặc ví → cần bộ parser cập nhật từ xa và cơ chế người dùng báo lỗi.

## 3. Pháp lý: dữ liệu cá nhân tại Việt Nam

**Khung pháp lý hiện hành:**
- Luật Bảo vệ dữ liệu cá nhân **số 91/2025/QH15**: thông qua 26/6/2025, **hiệu lực 01/01/2026**.
- **Nghị định 356/2025/NĐ-CP**: ban hành 31/12/2025, hiệu lực 01/01/2026, **thay thế Nghị định 13/2023/NĐ-CP**.
- Nghị định xử phạt 330: các nguồn nhắc đến, cần kiểm lại số hiệu và năm.

**Nghĩa vụ chính với app tiêu dùng như OurMoney:**
1. **Dữ liệu nhạy cảm:** NĐ 356 **bổ sung rõ "thông tin tài khoản ngân hàng, thẻ ngân hàng, lịch sử giao dịch tài chính"**, cùng với dữ liệu theo dõi hành vi và dữ liệu sử dụng dịch vụ trực tuyến. Nghĩa là phần lớn dữ liệu cốt lõi của app là **dữ liệu nhạy cảm**.
2. **Đồng ý:**
   - Phải rõ ràng, kiểm chứng được và **lưu bằng chứng** (thời điểm, nội dung đã đồng ý).
   - **Cấm ô tích sẵn** và cấm câu chữ gây hiểu nhầm.
   - Được phép lấy đồng ý qua cơ chế kỹ thuật trong app.
   - Thu thập dữ liệu của thành viên hộ gia đình (người được mời) cần có đồng ý của chính người đó.
3. **Quyền của chủ thể dữ liệu, kèm SLA:**
   - Mọi yêu cầu: phản hồi trong 2 ngày làm việc.
   - Rút hoặc phản đối: hoàn tất trong 15 ngày.
   - Truy cập hoặc sao chép: 10 ngày.
   - **Xoá: 20 ngày** (30 ngày nếu có bên thứ ba).
   - → Cần tính năng xuất dữ liệu và xoá tài khoản ngay trong sản phẩm.
4. **Đánh giá tác động (DPIA) và đánh giá chuyển dữ liệu ra nước ngoài (CTIA):**
   - Mẫu 09/10, phải có sơ đồ luồng dữ liệu theo vai trò (controller hay processor).
   - **A05 (Bộ Công an) thẩm định trong 15 ngày**, sau đó doanh nghiệp có 30 ngày để khắc phục.
   - Cập nhật 6 tháng một lần khi có mục đích xử lý hoặc bên nhận mới.
5. **Chuyển dữ liệu xuyên biên giới:**
   - Dùng Firebase/GCP đặt ngoài VN được coi là chuyển ra nước ngoài → cần CTIA.
   - Cần **hợp đồng với bên nhận**.
   - **Mã hoá hoặc ẩn danh khi truyền** dữ liệu nhạy cảm.
6. **Miễn trừ:**
   - Doanh nghiệp nhỏ và startup được miễn 5 năm kể từ 01/01/2026; hộ kinh doanh và doanh nghiệp siêu nhỏ được miễn hẳn.
   - **Không được miễn nếu trực tiếp xử lý dữ liệu nhạy cảm, hoặc đạt từ 100.000 chủ thể dữ liệu trở lên.** OurMoney xử lý dữ liệu nhạy cảm nên **gần như chắc chắn không được miễn**.
7. **DPO:** cần nhân sự nội bộ đạt chuẩn (cao đẳng trở lên, 2 năm kinh nghiệm, có đào tạo) hoặc thuê ngoài.
8. **Mức phạt:**
   - Tối đa **5% doanh thu năm trước** với vi phạm chuyển dữ liệu xuyên biên giới.
   - **10 lần khoản thu bất hợp pháp** với mua bán dữ liệu.
   - Tối đa 3 tỷ đồng với vi phạm khác.
   - → **Không chia sẻ dữ liệu giao dịch cho mạng quảng cáo để nhắm mục tiêu.**

## 4. Mặt bằng giá thuê bao ở VN

| Gói | Mức thường gặp |
|---|---|
| Thuê bao tháng | **39.000–59.000đ** (Money Lover 39–49k, MISA 49k, Budget Plus 59k) |
| Thuê bao năm | **149.000–449.000đ** (MISA 215k, trước đây 149k; Ví liên kết Money Lover 349–449k) |
| Trọn đời | **599.000–799.000đ** (Money Lover 599k, thường giảm còn 299k; MISA 799k) |
| Add‑on lẻ | 49–59k (biến động số dư, ngân sách); theme 59–199k |
| Đối chiếu quốc tế | Spendee 28–45 USD/năm; Monarch/YNAB ~100–110 USD/năm (gấp khoảng 5–10 lần mặt bằng VN) |

**Gợi ý:** Premium theo hộ khoảng **49–59k/tháng hoặc 299–449k/năm** cho cả nhà (chia theo đầu người thì rẻ hơn MISA hay Money Lover), có ưu đãi năm đầu. Cân nhắc **không bán gói trọn đời**, vì chi phí server cho đồng bộ thời gian thực là chi phí định kỳ.

## Nguồn
- Money Lover App Store VN: https://apps.apple.com/vn/app/money-lover-s%E1%BB%95-thu-chi/id486312413?l=vi
- Sổ Thu Chi MISA App Store VN: https://apps.apple.com/vn/app/s%E1%BB%95-thu-chi-misa-qu%E1%BA%A3n-l%C3%BD-ti%E1%BB%81n/id865818973?l=vi
- MISA help (Premium): https://helpmoneykeeper.misa.vn/en/what-is-the-difference-between-the-premium-and-free-version/frequently-asked-questions/
- MoMo so sánh app 2026: https://www.momo.vn/tai-chinh/blog/app-quan-ly-chi-tieu-5166
- MoMo Quỹ / chi tiêu gia đình: https://www.momo.vn/tai-chinh/blog/app-chi-tieu-gia-dinh-nao-tot-5299
- MoMo Quản lý chi tiêu: https://www.momo.vn/quan-ly-chi-tieu
- Money Manager Classic (VN): https://apps.apple.com/vn/app/id395153197?l=vi ; Appfigures VN: https://app.appfigures.com/top-apps/ios-app-store/vietnam/iphone/finance
- Viblo, NotificationListener / Money Tracker: https://viblo.asia/p/ranh-gioi-notificationlistener-tren-android-doc-thong-bao-thanh-toan-nhung-khong-ghi-so-truoc-khi-ban-xac-nhan-OXLA0WYYJGr
- Spendee pricing: https://www.spendee.com/premium
- Monarch pricing: https://www.monarch.com/pricing ; YNAB/Honeydue roundup: https://www.nerdwallet.com/finance/learn/best-budget-apps , https://www.moneycrashers.com/honeydue-review/
- Google Play User Data / Prominent Disclosure: https://support.google.com/googleplay/android-developer/answer/10144311
- Google Play policy preview (sensitive permissions): https://support.google.com/googleplay/android-developer/answer/16909972
- Android 15 sensitive notifications: https://www.androidauthority.com/android-15-sensitive-notifications-3416414 ; https://bugs.kde.org/show_bug.cgi?id=497676
- Luật 91/2025/QH15: https://thuvienphapluat.vn/van-ban/Bo-may-hanh-chinh/Luat-Bao-ve-du-lieu-ca-nhan-2025-so-91-2025-QH15-625628.aspx
- NĐ 356/2025/NĐ-CP (EY): https://www.ey.com/vi_vn/technical/tax/tax-and-law-updates/nghi-dinh-so-356-2025-nd-cp-quy-dinh-chi-tiet-mot-so-dieu-va-bien-phap-thi-hanh-luat-bao-ve-du-lieu-ca-nhan ; toàn văn: https://thuvienphapluat.vn/van-ban/Quyen-dan-su/Nghi-dinh-356-2025-ND-CP-huong-dan-Luat-Bao-ve-du-lieu-ca-nhan-687428.aspx
- Mức phạt: https://itif.org/publications/2025/03/07/vietnam-data-localization-regulation/ ; https://lsvn.vn/mua-ban-du-lieu-ca-nhan-trai-phep-co-the-bi-phat-toi-10-lan-doanh-thu-a160473.html
