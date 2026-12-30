# Sprint Change Proposal — Quảng cáo AdSense trên bản web

- **Ngày:** 29/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Trạng thái:** đã duyệt (Vuong, 29/12/2026: "Vẫn AdSense trong app, bỏ cam kết đi")
- **Phân loại:** Moderate. Một story mới (17.6); đổi FR-35, NFR-3, CR-4, AD-24, AD-32, chính sách bảo mật và S2. Không đổi dữ liệu sổ.

## 1. Vấn đề

Quảng cáo của Epic 17 chỉ có trên app Android. App Android chưa phát hành; sản phẩm đang dùng là bản web. Vuong muốn bản web có quảng cáo, trừ một số tài khoản.

## 2. Quyết định

1. Bản web hiện banner Google AdSense ở Gói Miễn phí.
2. Bỏ cam kết "không chia sẻ dữ liệu chi tiêu cho mạng quảng cáo" đối với bản web. Mã AdSense chạy trong trang và đọc được dữ liệu của trang; Google cấm đặt quảng cáo trong iframe nên không cách ly được. Vuong đã được báo rủi ro này và chấp nhận.
3. Người dùng đồng ý lại trước khi mã được tải (điều khoản phiên bản 2).
4. Tài khoản được miễn: tặng Premium (FR-71), áp cho cả Hộ.

Phương án đã cân nhắc và không chọn: AdSense trên trang công khai ngoài app; banner tự quản.

## 3. Giữ lại `[ASSUMPTION]`

- Hộ bật Ăn uống không tải mã quảng cáo: dữ liệu sức khoẻ của người khác, gồm trẻ em (CR-12).
- Hộ được miễn không tải mã, không chỉ ẩn banner.
- Yêu cầu quảng cáo vẫn không cá nhân hoá; công tắc `ads_web_enabled` riêng, mặc định tắt.

## 4. Còn mở

- AdSense có duyệt trang hay không: app nằm sau đăng nhập, ít nội dung công khai.
- Gộp đồng ý quảng cáo vào đồng ý bắt buộc có hợp lệ theo luật dữ liệu cá nhân hay không: cần xác nhận pháp lý trước khi bật trên `prod`.
- `is_child` (FR-47) chưa có: cổng coi mọi Thành viên là người lớn. Hộ có trẻ em dùng app phải được tặng Gói hoặc chờ FR-47.
