# Trích xuất: docs/tong-quan-ky-thuat.md → đầu vào PRD

Nguồn: `docs/tong-quan-ky-thuat.md` ("Ứng dụng quản lý chi tiêu gia đình — Tài liệu kỹ thuật tổng quan", Nov 24, 2026, @Vuong PHAM Minh).
Mục đích tài liệu gốc: "chốt kiến trúc giai đoạn 1: app quản lý chi tiêu cho gia đình, xây bằng Flutter + Firebase + Cloudflare, kiếm tiền bằng quảng cáo và gói Premium, và viết theo hướng đổi được backend về sau mà người dùng không bị ảnh hưởng."

Quy ước: `[Suy luận]` = nhận định của người trích, không có trong nguồn. Mọi nội dung khác lấy từ nguồn (giữ câu chữ khi chính xác).

---

## A. Cấp PRD (năng lực và ràng buộc sản phẩm)

### A1. Vấn đề, bối cảnh, người dùng

**Người dùng ban đầu:** gia đình tác giả, hiện dùng Money Manager (Realbyte). Có nhắc tới việc "sau này thêm con" → thành viên dạng viewer (ví dụ con).

**Nỗi đau hiện tại (bảng mục 1, nguyên văn):**

| Vấn đề hiện tại | Hệ quả | Nhu cầu |
| --- | --- | --- |
| Mỗi người ghi trên máy riêng, không đồng bộ | Quỹ chung phải ghi 2 lần trên 2 thiết bị | Một sổ chung cho cả hộ, đồng bộ tức thì giữa các thành viên |
| Không có khái niệm hộ gia đình | Sau này không thêm được con | Mời thành viên vào hộ, phân quyền (chủ hộ, người ghi, người chỉ xem) |
| Giao dịch rải ở nhiều tài khoản ngân hàng, ví MoMo, ZaloPay | Ghi chép tốn công, dễ sót, khó đối chiếu chuyển khoản nội bộ | Quản lý nhiều tài khoản, chuyển khoản nội bộ là 1 bản ghi; về sau tự lấy giao dịch |
| Chỉ dùng tốt trên điện thoại | Đối chiếu nhiều tài khoản trên màn hình nhỏ rất bất tiện | Bản web dùng trên máy tính |
| Có quảng cáo | Trải nghiệm kém | Bản miễn phí có quảng cáo vừa phải, có gói trả phí để bỏ |

**Bối cảnh thương mại:** "Ngoài nhu cầu của gia đình, sản phẩm hướng tới thương mại hoá. Vì vậy cần chi phí vận hành thấp, lưu trữ linh hoạt và bảo mật dữ liệu tài chính đúng luật."

**Phàn nàn của người dùng app gốc (mục 15):** không đồng bộ được giữa các máy; không tách được một hoá đơn ra nhiều danh mục; sao lưu và khôi phục khó hiểu; khó làm quen, không có hướng dẫn; chế độ quản lý trên PC hạn chế và khoá điện thoại trong lúc dùng.

`[Suy luận]` Thị trường mục tiêu là người dùng Việt Nam (VND, MoMo/ZaloPay, ngân hàng VN, luật VN, câu hỏi đặt Firestore ở Singapore "cho độ trễ thấp với người dùng Việt Nam").

### A2. Mục tiêu và tín hiệu thành công

**Mục tiêu (nguyên văn):**
- Gia đình tác giả bỏ hẳn app cũ, ghi chép chung trên một sổ duy nhất.
- Có bản Android, iOS và web từ cùng một bộ code.
- Có nguồn thu từ quảng cáo (AdMob) và gói Premium theo hộ gia đình.
- Backend thay được (Supabase, Cloudflare hoặc tự host) mà người dùng không phải đăng nhập lại hay mất dữ liệu.

**Định hướng giai đoạn 1:** "ưu tiên ra mắt nhanh để thử thị trường, với chi phí gần như bằng 0, nhưng không đánh đổi khả năng chuyển nền tảng về sau."

**Con số đo được có trong nguồn (đều là mục tiêu kỹ thuật/chi phí, không phải KPI sản phẩm):**
- Đồng bộ: thay đổi hiện trên máy thành viên khác "trong vài giây" khi cả hai online.
- Chi phí: 0 USD vận hành ở giai đoạn gia đình; hạ tầng gần như 0 USD tới khoảng 1.000 người dùng mỗi ngày.
- Mở rộng: phục vụ "hàng nghìn hộ" mà không phải sửa kiến trúc.
- Chuyển backend: rollout đọc theo nhóm hộ 5% → 50% → 100%.

Không có KPI sản phẩm (số hộ, retention, tỷ lệ chuyển đổi Premium, doanh thu mục tiêu...).

### A3. Phạm vi

**Trong phạm vi giai đoạn 1 (nguyên văn):**
- Đăng nhập, hộ gia đình, mời thành viên và phân quyền.
- Tài khoản, quỹ, danh mục, giao dịch thu, chi, chuyển khoản nội bộ.
- Báo cáo cơ bản, xuất dữ liệu.
- Đọc thông báo biến động số dư trên Android (ngân hàng, MoMo, ZaloPay) để gợi ý giao dịch.
- Quảng cáo và gói Premium.

**Ngoài phạm vi giai đoạn 1 (nguyên văn):**
- Đồng bộ trực tiếp với ngân hàng qua Casso/SePay (để dành cho Premium ở giai đoạn ra mắt).
- Mã hoá đầu-cuối, bản desktop native, tính năng AI phân loại giao dịch.

**Mức ưu tiên:** P1 = bản MVP cho gia đình, P2 = bản beta công khai, P3 = ra mắt thương mại.

`[Lưu ý mâu thuẫn]` "Giai đoạn 1" ở danh sách phạm vi bao gồm F10 (P2), quảng cáo (P2), Premium (P3), trong khi F13 (P3) bị loại. Nghĩa là "giai đoạn 1" ở đây có vẻ bao trùm cả P1–P3 trừ Casso/SePay, nhưng F13 lại được xếp P3/Premium trong bảng chức năng và "để dành cho Premium ở giai đoạn ra mắt". Cần làm rõ trong PRD.

### A4. Yêu cầu chức năng (theo nhóm)

Bảng gốc F01–F27 (Mã · Chức năng · Mô tả · Ưu tiên · Gói). F15–F27 "bổ sung sau khi đối chiếu với Money Manager (Realbyte)".

**Định danh, hộ gia đình, phân quyền**
- F01 Đăng nhập — Google, email; trên iOS thêm Sign in with Apple. P1, Miễn phí.
- F02 Hộ gia đình — Tạo hộ, mời thành viên bằng link/mã, vai trò owner/editor/viewer. P1, Miễn phí.
- F18 Khoá app — Mã PIN hoặc vân tay/Face ID; hỏi lại sau khoảng thời gian tuỳ chỉnh. P1, Miễn phí.

Ma trận quyền (mục 9, nguyên văn):

| Vai trò | Đọc | Ghi giao dịch | Quản lý tài khoản, quỹ | Mời, xoá thành viên | Mua Premium |
| --- | --- | --- | --- | --- | --- |
| owner | Có | Có | Có | Có | Có |
| editor | Có | Có | Không | Không | Có |
| viewer (ví dụ con) | Có | Không | Không | Không | Không |

Quy tắc: "Mỗi hộ là một vùng dữ liệu khép kín: chỉ thành viên có bản ghi trong `members` mới đọc được, và quyền ghi tuỳ vai trò."

**Tài khoản, quỹ, danh mục**
- F03 Tài khoản — Tiền mặt, ngân hàng, ví điện tử, thẻ tín dụng; số dư đầu kỳ. P1, Miễn phí.
- F04 Quỹ — Quỹ chung và quỹ riêng, giới hạn số quỹ ở bản miễn phí. P1, Miễn phí / Premium.
- Danh mục: có `kind` (income/expense) và `parent_id` → danh mục cha/con (từ mô hình dữ liệu).
- F22 Thẻ tín dụng — Ngày sao kê, hạn thanh toán, dư nợ, số phải trả kỳ này; trả góp. P2, Miễn phí.
- F23 Vay nợ và tài sản — Khoản vay, tiết kiệm, cho mượn/đi mượn; biểu đồ tài sản ròng theo thời gian. P2, Miễn phí.
- F27 Đa tiền tệ — Tài khoản và giao dịch bằng ngoại tệ, quy đổi về tiền chính của hộ. P3, Premium.

**Giao dịch**
- F05 Giao dịch — Thu, chi, chuyển khoản nội bộ (1 bản ghi), danh mục, ghi chú, người ghi. P1, Miễn phí.
- F16 Giao dịch định kỳ — Thu, chi, chuyển khoản lặp theo ngày/tuần/tháng/năm (tiền nhà, điện, internet, học phí); sửa hoặc bỏ một lần mà không đổi cả chuỗi. P1, Miễn phí.
- F17 Nhập nhanh — Mẫu giao dịch cho các khoản hay lặp; máy tính ngay trong ô nhập số tiền. P1, Miễn phí.
- F21 Tách giao dịch — Một hoá đơn chia thành nhiều dòng, mỗi dòng một danh mục/quỹ. P2, Miễn phí.
- F25 Ảnh hoá đơn — Đính kèm ảnh vào giao dịch; giới hạn dung lượng ở bản miễn phí. P2, Miễn phí / Premium.
- Quy tắc chuyển khoản: "Chuyển khoản nội bộ là một bản ghi `kind = transfer` có cả `account_id` và `to_account_id`."
- Quy tắc số dư: "số dư tính từ giao dịch, không lưu cứng."
- Xoá: xoá mềm (`deleted_at`).
- Xung đột offline: "Bản ghi cuối thắng theo `updated_at`; hiện lịch sử sửa" (từ bảng rủi ro).

**Nguồn giao dịch tự động (hàng chờ)**
- F10 Đọc thông báo — Android: bắt thông báo biến động số dư, đưa vào hàng chờ xác nhận. P2, Miễn phí. Nguồn: ngân hàng, MoMo, ZaloPay.
- F13 Đồng bộ ngân hàng — Webhook Casso/SePay tạo giao dịch chờ xác nhận. P3, Premium.
- Quy tắc: "Mọi giao dịch đến từ nguồn tự động (F10, F13) đều vào hàng chờ để người dùng xác nhận và gán quỹ, không ghi thẳng vào sổ."
- Mẫu parse thông báo cập nhật qua Remote Config.
- `source` của giao dịch: manual/notification/bank.

**Đồng bộ, nền tảng**
- F06 Đồng bộ — Ghi offline, tự đồng bộ khi có mạng, thành viên khác thấy ngay. P1, Miễn phí.
- F09 Bản web — Cùng code Flutter, cài được như PWA. P1, Miễn phí.
- F26 Widget — Widget nhập nhanh và tổng thu chi trên màn hình chính (Android, iOS). P2, Miễn phí.

**Báo cáo, ngân sách, tìm kiếm**
- F07 Báo cáo cơ bản — Thu chi theo tháng, theo danh mục, theo quỹ. P1, Miễn phí.
- F19 Tìm kiếm và hiển thị — Tìm, lọc theo tài khoản/danh mục/quỹ/người ghi/khoảng thời gian; tag; xem dạng lịch; giao diện sáng/tối. P1, Miễn phí.
- F20 Ngày bắt đầu tháng — Hộ chọn ngày bắt đầu kỳ (ví dụ ngày nhận lương); báo cáo và ngân sách tính theo kỳ này. P1, Miễn phí.
- F24 Ngân sách cơ bản — Ngân sách theo danh mục theo kỳ, biểu đồ ngân sách so với thực chi. P2, Miễn phí.
- F14 Báo cáo nâng cao — Xu hướng, ngân sách nâng cao, so sánh kỳ, xuất PDF/Excel (ngân sách cơ bản xem F24). P3, Premium.

**Xuất / nhập dữ liệu**
- F08 Xuất dữ liệu — CSV/JSON toàn bộ dữ liệu của hộ. P1, Miễn phí.
- F15 Nhập dữ liệu từ app cũ — Nhập file xuất Excel/CSV của Money Manager (Realbyte): tài khoản, danh mục, giao dịch; xem trước và báo dòng lỗi trước khi ghi. P1, Miễn phí.
- Pháp lý yêu cầu thêm: "Chức năng xuất và xoá toàn bộ dữ liệu của người dùng hoặc cả hộ."

**Quảng cáo và Premium** (chi tiết ở A6)
- F11 Quảng cáo — AdMob không cá nhân hoá, chỉ với bản miễn phí. P2, Miễn phí.
- F12 Premium — Mua trong app qua Google Play / App Store, áp dụng cho cả hộ. P3, Premium.

**Vận hành/quản trị (suy ra từ NFR và kỹ thuật)**
- Bật/tắt tính năng, tần suất quảng cáo, phiên bản app tối thiểu (bắt buộc cập nhật) điều khiển từ xa qua Remote Config.

### A5. Yêu cầu phi chức năng (mục 4, nguyên văn + bổ sung từ mục khác)

| Nhóm | Yêu cầu |
| --- | --- |
| Offline | Ghi, sửa, xem được khi mất mạng; tự đồng bộ khi có mạng lại |
| Đồng bộ | Thay đổi của một thành viên hiện trên máy thành viên khác trong vài giây khi cả hai online |
| Đa nền tảng | Android, iOS, web (PWA) từ một bộ code |
| Chi phí | 0 USD vận hành ở giai đoạn gia đình; chi phí tăng theo số người dùng, có cảnh báo ngân sách |
| Mở rộng | Phục vụ hàng nghìn hộ mà không phải sửa kiến trúc |
| Bảo mật | Mã hoá khi truyền và khi lưu; mỗi hộ chỉ đọc được dữ liệu của mình; không lưu mật khẩu ngân hàng |
| Pháp lý | Tuân thủ Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15 và Nghị định 356/2025/NĐ-CP |
| Khả năng chuyển đổi | Đổi backend không bắt người dùng đăng nhập lại, không mất dữ liệu, có thể quay lại ngay khi lỗi |
| Quan sát | Ghi nhận lỗi (Crashlytics), số liệu sử dụng (Analytics), cảnh báo chi phí |

**Quyền riêng tư:**
- Analytics không gửi số tiền, ghi chú hay tên tài khoản.
- Quảng cáo không cá nhân hoá; không chia sẻ dữ liệu chi tiêu cho mạng quảng cáo.
- Không lưu mật khẩu ngân hàng; token Casso/SePay chỉ ở Secret Manager.

**Pháp lý:** Luật 91/2025/QH15 có hiệu lực từ 01/01/2026, kèm Nghị định 356/2025/NĐ-CP **thay Nghị định 13** (tức NĐ 13/2023 không còn là căn cứ chính). "Dữ liệu tài chính nhiều khả năng thuộc nhóm nhạy cảm." Checklist (chưa làm, nguyên văn):
- [ ] Màn hình đồng ý xử lý dữ liệu khi đăng ký, rút lại được
- [ ] Chính sách bảo mật công khai trên trang web (cũng bắt buộc với Google Play, App Store, AdMob)
- [ ] Chức năng xuất và xoá toàn bộ dữ liệu của người dùng hoặc cả hộ
- [ ] Quảng cáo không cá nhân hoá; không chia sẻ dữ liệu chi tiêu cho mạng quảng cáo
- [ ] Ghi nhật ký thao tác quản trị và có quy trình xử lý khi lộ lọt dữ liệu

**Tính khả dụng/hiệu năng:** không có SLA, uptime hay thời gian phản hồi cụ thể ngoài "vài giây" cho đồng bộ. Thời gian: lưu UTC ISO 8601, hiển thị theo múi giờ thiết bị.

**Ràng buộc store:** chính sách quyền đọc thông báo, mua trong app, Sign in with Apple có thể làm chậm duyệt. Tài khoản Google Play cá nhân mới có thể phải qua bước thử nghiệm kín trước khi phát hành công khai.

### A6. Mô hình kiếm tiền

"Hai nguồn thu: quảng cáo ở bản miễn phí và gói Premium tính theo hộ, một người mua là cả nhà dùng."

|  | Miễn phí | Premium (theo hộ) |
| --- | --- | --- |
| Ghi chép chung, đồng bộ, bản web | Có | Có |
| Số quỹ | Giới hạn | Không giới hạn |
| Quảng cáo | Có (app mobile) | Không |
| Đọc thông báo trên Android | Có | Có |
| Đồng bộ ngân hàng (Casso/SePay) | Không | Có |
| Báo cáo nâng cao, ngân sách, xuất PDF/Excel | Không | Có |

Gói khác suy từ bảng chức năng: ảnh hoá đơn (F25) giới hạn dung lượng ở bản miễn phí; đa tiền tệ (F27) chỉ Premium.

`[Lưu ý mâu thuẫn]` Bảng kiếm tiền ghi "ngân sách" thuộc Premium, nhưng F24 Ngân sách cơ bản là Miễn phí (F14 tách "ngân sách nâng cao" sang Premium).

**Quy tắc quảng cáo (nguyên văn):**
- AdMob, loại không cá nhân hoá, không đặt chắn luồng ghi giao dịch.
- Vị trí và tần suất chỉnh bằng Remote Config, không cần phát hành lại app.
- File `app-ads.txt` đặt ở gốc tên miền, trùng với developer website trên store.
- Bản web giai đoạn 1 không có quảng cáo.
- Định dạng: banner/interstitial (từ `AdsService`); tự tắt khi `isPremium`.

**Premium:**
- Mua qua Google Play Billing / App Store IAP (qua RevenueCat); áp dụng cho cả hộ.
- Chỉ owner và editor được mua (viewer không).
- Các bước: app gọi mua → RevenueCat xác minh biên lai, gửi webhook → Cloud Function ghi `plan = premium` và `premium_until` vào hộ của người mua → mọi máy trong hộ nhận thay đổi, quảng cáo tự tắt.
- "Quyền Premium luôn do server quyết định; app chỉ đọc." Có chức năng khôi phục mua.
- **"Giá gói và chu kỳ (tháng, năm) chưa chốt."** Giới hạn số quỹ ở bản miễn phí chưa chốt.

**Tham chiếu giá đối thủ:** Money Manager miễn phí có quảng cáo, bản lite giới hạn 10 tài khoản; bản bỏ quảng cáo 5,99 USD trả một lần; đồng bộ thu riêng 2,49 USD/tháng hoặc 19,99 USD/năm.

### A7. Lộ trình / mốc

- 3 giai đoạn theo ưu tiên: P1 MVP cho gia đình → P2 beta công khai → P3 ra mắt thương mại.
- Mục 13 có sơ đồ nhúng "lộ trình · 3 giai đoạn, cổng qua giai đoạn" **không đọc được trong file markdown** (embedded content) → nội dung các "cổng" không có trong nguồn.
- "Chưa gắn ngày cụ thể: mỗi giai đoạn kết thúc khi đạt cổng của nó."
- "Tài khoản Google Play cá nhân mới có thể phải qua bước thử nghiệm kín trước khi phát hành công khai, nên cần rủ người thử từ sớm."
- Mốc ngày duy nhất: tài liệu ngày 24/11/2026; đối chiếu Money Manager ngày 24/11/2026; luật có hiệu lực 01/01/2026.

### A8. Rủi ro và câu hỏi mở (nguyên văn)

| Rủi ro | Ảnh hưởng | Cách giảm |
| --- | --- | --- |
| Chi phí Firestore tăng theo lượt đọc | Hóa đơn tăng nhanh khi query kém | `monthly_summaries`, phân trang, cảnh báo ngân sách |
| Khoá vào Firebase | Chuyển đi tốn công | Repository, quy ước dữ liệu, quy trình mục 11 |
| Firestore là NoSQL | Báo cáo phức tạp khó làm | Tính trên máy, bảng tổng hợp, BigQuery khi lớn |
| Xung đột khi hai người sửa cùng giao dịch offline | Mất chỉnh sửa | Bản ghi cuối thắng theo `updated_at`; hiện lịch sử sửa |
| Plugin đọc thông báo Android kém ổn định, mẫu thông báo ngân hàng thay đổi | Nhận sai hoặc sót giao dịch | Hàng chờ xác nhận; mẫu parse cập nhật qua Remote Config |
| Chính sách store (quyền đọc thông báo, mua trong app, Sign in with Apple) | Chậm duyệt | Đọc chính sách trước khi làm F10, F12 |
| Pháp lý dữ liệu tài chính | Phạt, mất uy tín | Checklist mục 9 |

**Câu hỏi mở**
- [ ] Giá và chu kỳ gói Premium (tháng, năm)?
- [ ] Giới hạn số quỹ ở bản miễn phí là bao nhiêu?
- [ ] Tên app và tên miền?
- [ ] Mức phí hiện tại của RevenueCat và Casso/SePay cho tài khoản cá nhân?
- [ ] Đặt Firestore ở vùng nào (Singapore cho độ trễ thấp với người dùng Việt Nam)?

**Câu hỏi mở về mô hình dữ liệu (phát sinh từ F15–F27, cần chốt trước kiến trúc)**
- [ ] Ngày bắt đầu kỳ tuỳ chỉnh (F20): `monthly_summaries/{yyyy-mm}` đang tính theo tháng dương lịch, sẽ sai khi hộ chọn kỳ bắt đầu từ ngày khác ngày 1. Khoá tổng hợp theo kỳ của hộ hay tính lại trên máy?
- [ ] Tách giao dịch (F21): giao dịch hiện chỉ có một `category_id`. Thêm danh sách dòng con (`splits[]`) và báo cáo tính theo dòng?
- [ ] Đa tiền tệ (F27): mục 8 quy định `amount` là số nguyên VND, nhưng tài khoản có `currency`. Chỉ dùng VND, hay lưu số tiền theo đơn vị nhỏ nhất kèm mã tiền tệ ngay từ bản đầu?
- [ ] Giao dịch định kỳ (F16) do đâu sinh ra? Cloud Function theo lịch trái nguyên tắc "không đặt nghiệp vụ trong trigger"; app tự sinh khi mở thì phải chống hai máy cùng sinh trùng (ví dụ ID xác định từ quy tắc + ngày).
- [ ] Thẻ tín dụng, vay nợ (F22, F23): thêm loại tài khoản (`loan`, `savings`, `receivable`...) và các trường ngày sao kê, hạn thanh toán, kế hoạch trả góp?
- [ ] Ảnh hoá đơn (F25): thêm Cloud Storage vào mục 5 và chi phí vào mục 12; giới hạn dung lượng bản miễn phí là bao nhiêu?
- [ ] Định dạng file xuất của Money Manager trên Android (Excel hay file backup) để làm F15: cần lấy file mẫu thật từ máy đang dùng.

### A9. Đối chiếu với Money Manager (Realbyte) — mục 15

- Nguồn đối chiếu (24/11/2026): mô tả App Store (bản miễn phí, bản bỏ quảng cáo), trang chủ Realbyte, đánh giá CHOICE. Google Play và Help Center chặn truy cập tự động → **chưa đối chiếu** tính năng chỉ có trên Android (trả góp, Google Drive, Excel).
- Mô hình giá app gốc: xem A6.
- Phàn nàn người dùng app gốc: xem A1.
- **Điểm hơn của app này (nguyên văn):** đồng bộ thời gian thực trong hộ có sẵn ở bản miễn phí (app gốc thu phí mà vẫn bị chê), hộ gia đình và phân quyền, bản web đầy đủ thay cho PC Manager, đọc thông báo biến động số dư, tách giao dịch (F21).
- Tính năng ngang bằng được thêm để đạt parity: F15–F27 (nhập dữ liệu từ app cũ, giao dịch định kỳ, nhập nhanh/máy tính, khoá app, tìm kiếm/tag/lịch/giao diện tối, ngày bắt đầu kỳ, tách giao dịch, thẻ tín dụng/trả góp, vay nợ/tài sản ròng, ngân sách, ảnh hoá đơn, widget, đa tiền tệ).
- Lưu ý: nguồn **không có bảng parity chi tiết** từng tính năng; chỉ có danh sách điểm hơn và câu "F15–F27 bổ sung sau khi đối chiếu".

---

## B. Kỹ thuật (đưa vào phụ lục kiến trúc)

**Stack và lý do:** Flutter + Firebase + Cloudflare — "ra sản phẩm nhanh nhất, có sẵn đồng bộ offline, và quảng cáo cùng hệ sinh thái Google".
- App: Flutter, Dart 3, Riverpod (một code base; FlutterFire, plugin AdMob do Google duy trì; 1 năm kinh nghiệm Flutter).
- Auth: Firebase Auth (miễn phí tới 50.000 người dùng/tháng; JWT được Supabase và Cloudflare chấp nhận).
- DB: Cloud Firestore (offline + realtime; free 1 GiB, 50.000 đọc, 20.000 ghi/ngày).
- Server: Cloud Functions (xác minh Premium, webhook ngân hàng; cần Blaze).
- Remote Config (cờ tính năng, tần suất quảng cáo, cờ backend, min app version); Crashlytics, Analytics, FCM; AdMob (chỉ mobile); RevenueCat gộp Google Play Billing + App Store IAP.
- Cloudflare: Registrar (giá gốc), Pages (host web, không giới hạn băng thông), Email Routing (về Gmail).
- Phương án loại: Supabase (+PowerSync) — free bị tạm dừng sau 7 ngày ít hoạt động, không backup, phải ghép sync; là đích ưu tiên nếu cần báo cáo mạnh. Supabase Auth + Turso — hai nhà cung cấp, Turso vừa bị Supabase mua. Cloudflare Workers + Durable Objects — rẻ nhất khi đông, nhưng tự viết sync/xung đột và auth.

**Kiến trúc tổng thể:** app/web đọc ghi thẳng Firestore qua cache offline; Cloud Functions chỉ nhận webhook (store, ngân hàng) rồi ghi quyền Premium hoặc giao dịch nháp; Cloudflare lo tên miền, landing page, bản web, email. (Sơ đồ nhúng không đọc được.)

**Kiến trúc mã Flutter:** clean architecture `presentation/ → domain/ (entities, usecases, repositories interface) → data/ (firestore, supabase sau này, memory) + services/ (+impl/) + app/ (DI chọn adapter theo feature flag)`. Quy tắc gốc: chỉ `data/` và `services/impl/` import SDK Firebase/AdMob/RevenueCat. Interfaces: Transaction/Account/Fund/HouseholdRepository, AuthService, AdsService, BillingService, AnalyticsService, FeatureFlags, NotificationReader. Quy ước: không gọi Firebase SDK trong widget; sealed class cho loại giao dịch và trạng thái đồng bộ; test nghiệp vụ trên adapter in-memory; contract test chung cho mọi adapter.

**Mô hình dữ liệu:** gom theo hộ, thiết kế như bảng SQL. Collections: `users`, `households` (plan, premium_until), `members` (role, joined_at), `accounts` (type cash/bank/ewallet/credit, currency, opening_balance), `funds` (scope shared/personal, owner_uid), `categories` (kind, parent_id), `transactions` (kind, amount, account_id, to_account_id, fund_id, category_id, occurred_at, note, source, created_by), `inbox` (nháp), `monthly_summaries/{yyyy-mm}`. Quy ước: UUID v7 do app sinh; amount số nguyên VND; UTC ISO 8601; created_at/updated_at/deleted_at/schema_version; liên kết bằng ID chuỗi, không dùng document reference.

**Bảo mật:** Security Rules chỉ kiểm tra quyền theo vai trò, không logic nghiệp vụ; `plan`/`premium_until` chỉ Functions ghi; secret trong Secret Manager; App Check cho Firestore và Functions; Analytics không chứa dữ liệu tài chính.

**Chiến lược đổi backend:** từ bản đầu phải có repository/service, quy ước dữ liệu, Remote Config `backend_provider` (theo hộ) và `min_app_version`, giữ Firebase Auth làm nguồn đăng nhập (Supabase/Workers tin JWT Firebase), backup định kỳ (Firestore backup/BigQuery). Quy trình 6 bước: dựng backend + adapter + contract test → phát hành app có cả hai adapter, nâng min_app_version → nạp dữ liệu (giữ UUID) → ghi song song, đọc Firestore, đối soát → chuyển đọc 5%/50%/100%, lỗi thì đổi cờ về `firestore` → tắt ghi Firestore, giữ backup. Cấm: nghiệp vụ trong Rules/trigger, document reference làm khoá, Firestore SDK trong widget.

**Chi phí dự kiến:** năm đầu ~135 USD nếu lên cả hai store (35,5 USD nếu chưa lên iOS); hạ tầng ~0 USD tới ~1.000 người dùng/ngày. Tên miền .com 10,46 USD/năm; Google Play 25 USD một lần; Apple 99 USD/năm; Firebase 0 USD trong hạn mức, vượt ~0,03 USD/100.000 lượt đọc; Cloudflare 0 USD; RevenueCat và Casso/SePay chưa kiểm tra. Ước tính 50–200 lượt đọc/người/ngày; 10.000 DAU × 200 đọc ≈ 20 USD/tháng. Đặt cảnh báo ngân sách ngay khi chuyển Blaze.

---

## C. Khoảng trống (PRD cần mà nguồn chưa nêu)

1. **KPI/tiêu chí thành công sản phẩm:** không có mục tiêu số hộ, DAU/MAU, retention, tỷ lệ chuyển đổi Premium, doanh thu, ARPU; chỉ có mục tiêu định tính ("gia đình bỏ hẳn app cũ").
2. **Giá Premium:** giá, chu kỳ tháng/năm, dùng thử, khôi phục/huỷ, ưu đãi chuyển từ app cũ — chưa chốt. Giới hạn số quỹ miễn phí, giới hạn dung lượng ảnh miễn phí — chưa chốt.
3. **Thị trường/đối tượng:** không có quy mô thị trường, chân dung người dùng (persona) ngoài gia đình tác giả, phân khúc mục tiêu khi thương mại hoá, ngôn ngữ hỗ trợ (`[Suy luận]` tiếng Việt trước, chưa nêu i18n).
4. **Cổng giai đoạn/lộ trình:** sơ đồ lộ trình không đọc được; không có tiêu chí cổng P1→P2→P3, không có ngày.
5. **Hành trình người dùng & onboarding:** không mô tả luồng đăng ký → tạo hộ → mời thành viên → nhập dữ liệu cũ → ghi giao dịch đầu tiên; không có hướng dẫn làm quen (dù đây là điểm bị chê ở app gốc); không có luồng hàng chờ xác nhận chi tiết.
6. **Edge case & vòng đời hộ/thành viên:** một người ở nhiều hộ? (có `default_household_id` gợi ý có), chuyển quyền owner, owner rời hộ, xoá hộ, thành viên bị xoá thì giao dịch của họ ra sao, hết hạn Premium khi đã có nhiều quỹ hơn giới hạn, quỹ riêng có ai xem được (viewer có thấy quỹ riêng người khác?), link mời hết hạn.
7. **Quy tắc nghiệp vụ còn mở:** quan hệ quỹ ↔ tài khoản (quỹ là phân bổ ảo hay gắn tài khoản?), danh mục mặc định, xử lý giao dịch trùng giữa F10 và nhập tay/F13, logic chống trùng giao dịch định kỳ, chuyển khoản có cần danh mục/quỹ không.
8. **Mâu thuẫn cần giải quyết:** "ngân sách" trong bảng kiếm tiền (Premium) vs F24 (Miễn phí); phạm vi "giai đoạn 1" bao gồm P2/P3 nhưng ưu tiên lại tách giai đoạn; đa tiền tệ vs `amount` số nguyên VND; F20 vs `monthly_summaries` theo tháng dương lịch.
9. **NFR định lượng:** không có SLA/uptime, thời gian khởi động/phản hồi, dung lượng dữ liệu tối đa mỗi hộ, RPO/RTO backup, thời hạn lưu dữ liệu sau xoá, hỗ trợ khả năng truy cập (accessibility), phiên bản OS tối thiểu.
10. **Pháp lý chi tiết:** chưa xác định chắc dữ liệu có thuộc "nhạy cảm" không, yêu cầu đánh giá tác động/hồ sơ theo NĐ 356/2025, vị trí lưu dữ liệu (chuyển ra nước ngoài — Firestore Singapore), quyền của trẻ em (viewer là con — dữ liệu người dưới 16 tuổi?), độ tuổi tối thiểu.
11. **Hỗ trợ & vận hành:** kênh hỗ trợ khách hàng, quy trình hoàn tiền, thông báo đẩy (FCM có trong stack nhưng không có tính năng thông báo nào được định nghĩa, ví dụ nhắc nhở định kỳ/vượt ngân sách).
12. **Đối chiếu Android của Money Manager** chưa làm (trả góp, Google Drive, Excel); định dạng file xuất thật chưa có.
